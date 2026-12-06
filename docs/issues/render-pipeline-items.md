# Draft Sunrise Engine Issue: Honour `RenderSetup.pipeline`, custom textures, and per-draw uniforms on special item renderers and posed entity layers

> **Status (2026-12-06):** not filed as its own issue. Posted as a use case on sunrise#5992: https://github.com/sunrise-org/sunrise/issues/5992#issuecomment-7456638013 (see also sunrise#5786; #7109 did the lightmap, outline and glint parts but not the pipeline).

> **Status:** Draft only (not filed). Prepared during the Avaritia 1.100 port (`alpha.4` rendering) against Sunrise Dev `814d486a73389a36d02a4e5b1e04e43edd13a439`.

## Summary

Mods can register custom GLSL 330 core `RenderPipeline`s with set-1 inline std140 uniforms and named combined image samplers and submit them in world space via `WorldDrawContext::draw_vertices` / `draw_mesh` / `pipeline_quads`. However, custom pipelines cannot yet shade:

1. **Special item models** submitted through `SpecialModelCollector::submit_model` in GUI slots, first-person hands, third-person hands, or dropped items; and
2. **Posed entity layers** submitted through `EntityRenderLayer::submit` (`BlockEntityDrawContext`), such as custom armour overlays and wings.

As a result, shader-driven item and armour effects (such as Avaritia's `universium` parallax starfield overlay masked per-item and per-armour-piece) must currently fall back to pre-baked animated sprite strips in GUI/hand/armour passes while running the live shader only on world quads.

## Observed Behaviour at Pin `814d486`

- **Special item models (`SpecialModelCollector`):**
  - `SpecialModelSubmitOptions::with_render_type(SpecialModelRenderType::Custom(RenderTypeRef))` resolves the `RenderTypeRef`, applies `layering`, `texture_transform` (`Offset` / glint), `use_lightmap`, and `OutlineProperty`, and pushes a `LayerRender` (`crates/sunrise-client/src/item_render/registered_special.rs:448-493`).
  - `RenderSetup.pipeline` (`mod_pipeline_slot`) and additional texture bindings on the `RenderSetup` are ignored during item quad collection (`crates/sunrise-client/src/item_render/glint_tests.rs:2609-2626`; documented in `docs/modding/src/how-to/client/special-item-renderers.md:150-160`: *"The setup's other texture bindings and its `pipeline` are not used by item draws yet: the quads sample the item atlas with the item shaders."*).
  - There is no per-submission `DrawBindings` parameter on `SpecialModelCollector::submit_model` to supply inline std140 uniforms (e.g., time, camera yaw/pitch, opacity, background pulse, light level) or a pair of named samplers (mask texture + starfield texture).
- **Posed entity layers (`EntityRenderLayer`):**
  - `EntityRenderLayer::submit` receives `&mut dyn BlockEntityDrawContext`, which exposes `quad`, `textured_quad`, `cube`, `model`, and `model_part` (`sunrise-mod-vocab/src/host/draw.rs:335-731`).
  - Custom pipeline drawing (`pipeline_quads`, `draw_mesh`, `draw_vertices`) is only exposed on `WorldDrawContext` (`draw.rs:787-835`) and `RenderPassDrawContext` (`draw.rs:1005-1047`), not on `BlockEntityDrawContext`, so posed `ModelPart` geometry in an `EntityRenderLayer` cannot bind a mod `RenderPipeline`, custom textures, or per-draw uniform bytes.

## Requested Capability

1. **Honour `RenderSetup.pipeline` and its texture bindings on `SpecialModelCollector::submit_model`** across all `ItemDisplayContext` passes (GUI slots, first-person left/right hand, third-person hands, ground/dropped items, item frames, fixed).
2. **Allow per-draw `DrawBindings` (inline std140 uniforms and named `TextureSource` bindings) on `SpecialModelSubmitOptions`** (or an overload of `submit_model`), together with access to the active draw's packed light.
3. **Support custom `RenderPipeline` + `DrawBindings` on `BlockEntityDrawContext::model_part`** (or a `model_part_with_pipeline` method) so posed `EntityRenderLayer` submissions in third-person and the inventory player preview can run the same core shader as world geometry.

## Minimal Repro

1. Register a GLSL 330 core `RenderPipeline` (`avaritia:universium` in this repository, `shaders/universium.{vsh,fsh}`) with:
   - `BindGroupLayout`: one 80-byte std140 uniform buffer (`UniversiumParams`) and two `sampler2D` bindings (`maskTexture`, `cosmicTexture`).
2. Create a `RenderType` via `RenderSetup::new(id, pipeline_id)` binding `maskTexture` and `cosmicTexture`.
3. Submit a world quad in `submit_custom_geometry` using `event.draw.draw_vertices(pipeline, ..., &bindings)`:
   - **Result:** The shader runs, sampling both textures and animating with camera yaw/pitch and time.
4. Submit a `SpecialModelGeometry` in `SpecialModelRenderer::submit` with `SpecialModelSubmitOptions::default().with_render_type(SpecialModelRenderType::Custom(render_type))`:
   - **Result:** The quad renders with the built-in item shader sampling the item atlas; `RenderSetup.pipeline` and custom texture bindings are ignored, and no per-draw uniform bytes can be attached.
5. In `EntityRenderLayer::submit` on `LayerTarget::Player(PlayerModel::Wide)`:
   - **Result:** `draw.model_part(&part, sprite, tint)` has no parameter to bind `RenderPipelineRef` or `DrawBindings`.

## Current Workaround

- GUI/hand items: pre-generated animated masked overlay sprites (`tools/make_cosmic.py`) layered in `assets/avaritia/models/item/*.json`.
- Worn Infinity armour and wings: 8 pre-generated masked entity textures cycled by `draw.game_time()` in `InfinityArmorLayer::submit`.
- World drops: live `avaritia:universium` GLSL pipeline drawn in `submit_custom_geometry` over dropped cosmic items.
