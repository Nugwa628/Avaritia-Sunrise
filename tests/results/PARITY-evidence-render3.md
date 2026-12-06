# Round-3 Rendering — PARITY Evidence & In-Game Check Plan

**Branch:** `lane/render3` (based on `alpha-3` `66373c7`)
**Sunrise pin:** Dev `814d486a73389a36d02a4e5b1e04e43edd13a439`
**In-game status:** **Untested** (this lane does not launch the game; all visual items below await the game-owning lane).

## Root Causes & Fixes

1. **Gaping Void core and halo (`src/gaping_void.rs`, `shaders/void_{core,halo}.{vsh,fsh}`):**
   - Previously drawn as a flat 32-segment camera-facing atlas disk (`BlockEntityDrawContext::quad` with `avaritia:entity/void` and `avaritia:entity/voidhalo`).
   - Replaced with real 3D world geometry drawn through `WorldDrawContext::draw_vertices` in `submit_custom_geometry`:
     - `avaritia:gaping_void_halo` (`PipelineBlend::Translucent`, `WorldDepth::Tested`, `depth_write(false)`, `cull(false)`): fullbright camera-oriented equatorial billboard sampling `TextureSource::StandaloneTexture("avaritia:entity/voidhalo")` with Java's exact close-range quartic scale `0.58 * scale * (1 + 1.5 * close^4)` (`RenderGapingVoid.java:43-56`).
     - `avaritia:gaping_void_core` (`PipelineBlend::Opaque`, `WorldDepth::Tested`, `depth_write(true)`, `cull(false)`): fullbright 16×24 tessellated 3D sphere of radius `0.5 * void_scale(age)` tinted by `void_glow(age)` (white at birth `life < 1/30` and collapse `life > 0.95`, pitch black in between).
     - `gaping_void::Renderer` is retained only for entity discovery (`note_drawn(id, age)`), removing the atlas-disk approximation completely and preventing entity-frustum culling when the 0.1-block centre leaves the screen.
   - Unit-tested in `gaping_void::tests`: `unit_sphere_has_radius_half_and_valid_triangle_indices`, `halo_radius_matches_java_close_quartic_curve`, `void_basis_is_orthonormal_and_perpendicular_to_camera_ray`, `vertex_packers_emit_expected_strides_and_scaled_positions`.

2. **Universium shader on dropped cosmic items (`src/render/universium.rs`):**
   - **Root cause:** `submit_world_drops` called `host.item_entity(entity)`, which unconditionally returns `None` on the client at Sunrise pin `814d486` (`ref/sunrise/crates/sunrise-client-gameplay/src/game/modding/native_entity_refs_client.rs:72-77`). As a result, `drops` was always empty and `draw_vertices` was never invoked.
   - **Fix:** Filter `visit_entities_in` candidates by `entity.kind(host) == "minecraft:item"`, read `entity.client_nbt(host)` (which encodes `Target::Item` via `item_entity_to_nbt` on the client), parse `Item.id` and `Item.components["minecraft:custom_data"].clusteritems.total` via `parse_dropped_item_nbt`, orient the billboard with `event.view.camera_left()` / `camera_up()`, nudge `0.22` blocks toward the camera (`dropped_billboard_center`) so it clears the spinning 3D item without z-fighting while staying depth-tested against world blocks, and pack per-item `opacity` into `UniversiumParams`.
   - Unit-tested in `render::universium::tests`: `universium_params_pack_to_80_std140_bytes` (all 20 std140 floats), `parse_dropped_item_nbt_reads_cosmic_items_and_cluster_totals`, `dropped_billboard_center_nudges_toward_camera_without_overshooting`.

3. **Infinity Bow pull frames and Halo/Pulse (`src/gear/bow.rs`, `src/gear/mod.rs`, `src/render/halo.rs`):**
   - **Bow root cause:** `InfinityBow::use_item` returned `Some(InteractionResult::Consume)` on the client, which short-circuited `remote_use_item` before `start_mod_use` (`ref/sunrise/crates/sunrise-client-gameplay/src/game/network/remote/use_item_client.rs:137-143`). The client therefore never entered `using_item`, so `minecraft:using_item` stayed `false` and none of the 3 pulling frames or `UseAnimation::Bow` played.
   - **Bow fix:** Removed `ItemPart::use_item` override and the server-only `use_still_held` workaround so Sunrise's built-in `start_mod_use` runs on both client and server (`use_duration = 13`), keeping client and server in lockstep across the 13-tick rapid-fire draw and sending `ReleaseUseItem` cleanly on release. Verified `assets/avaritia/items/infinity_bow.json` thresholds (`1`, `5`, `9`, fallback standby) against `ItemBowInfinity.getIcon` / `getDrawFrame` across all elapsed ticks `0..=13` (`bow_item_model_thresholds_match_java_get_icon_and_draw_frame`).
   - **Pulse root cause:** `render::halo::compute_pulse_scale` used `0.95 + 0.06*sin + 0.04*cos` (max `1.05`, < 0.4 px overhang), so the pulse copy drawn behind the opaque item was almost completely hidden on every frame.
   - **Pulse fix:** Replaced with a deterministic 60 Hz Box-Muller Gaussian matching `FancyHaloRenderer.java:91` (`N(0.95, 0.15^2)`, clamped to `[0.65, 1.25]`) with `PULSE_COLOR = 0x99_FFFFFF` (`alpha = 0.6`, `FancyHaloRenderer.java:100`), so ~37% of frames exceed `1.0` and visibly peek past the 16 px icon. Unit-tested in `pulse_scale_matches_java_gaussian_distribution_and_alpha`.

## Proposed `PARITY.md` Rows

| Area | Feature | Proposed Status (pre-game) | Target Status (post-game) | Notes |
|---|---|---|---|---|
| Rendering | Gaping Void core and halo | Untested | Same | Real 3D 16×24 tessellated sphere (`avaritia:gaping_void_core`, opaque depth-writing fullbright) + equatorial halo billboard (`avaritia:gaping_void_halo`, translucent `voidhalo.png`, close-range quartic scale) via `WorldDrawContext::draw_vertices`; atlas-disk approximation removed. |
| Rendering | Cosmic shader (`universium`) on dropped items | Untested | Same | Fixed client dropped-item discovery via `entity.nbt(host)` (`client_item_entity` is `None` at pin `814d486`), true camera-facing billboard basis, camera-ward depth nudge, and per-item `UniversiumParams.opacity`. |
| Rendering | Infinity bow pull frames | Untested | Same | Removed client `use_item` short-circuit so `start_mod_use` drives `minecraft:using_item` + `minecraft:use_duration` (thresholds `1`, `5`, `9` matching `ItemBowInfinity.getIcon`/`getDrawFrame`) and `UseAnimation::Bow`. |
| Rendering | Halo and pulse on resources, singularities, and Endest Pearl (`flashyAnimations`) | Untested | Same | `compute_pulse_scale` now matches `FancyHaloRenderer.java:91` (`N(0.95, 0.15^2)` clamped `[0.65, 1.25]`, alpha `0.6`) so pulse visibly extends past the icon silhouette. |

## Exact In-Game Screenshot Checks & Concrete Pass Criteria (for Game-Owning Lane)

### 1. Gaping Void 3D Sphere & Halo (`void-birth.png`, `void-mid.png`, `void-intersect.png`, `void-collapse.png`)
- **Setup:** Flat stone wall at `z = +6` blocks from player; throw `avaritia:endest_pearl` to spawn a Gaping Void at `(0, y+2, 6)` so the growing sphere intersects nearby stone blocks.
- **Captures & Pass Criteria:**
  - `void-birth.png` (tick `0..4`, `life < 1/30`): bright white glowing sphere + halo (`max(R,G,B) > 220` in the void's projected disc, brighter than surrounding lit stone).
  - `void-mid.png` (tick `60..150`): pitch-black circular 3D core (`mean(R,G,B) < 10` across the inner 60% of the disc radius, unaffected by sunlight/torchlight) surrounded by a smooth dark-translucent halo ring extending to `~1.16×` the core radius (`0.58 / 0.50`).
  - `void-intersect.png` (mid-life, camera looking at a stone pillar standing 2 blocks closer to the void centre than the void's `0.5 * scale` radius): the 3D sphere's front hemisphere must visibly **occlude** the stone blocks inside its 3D radius while blocks outside the sphere (closer to camera than the sphere surface) cleanly occlude the sphere — proving real 3D depth-tested geometry rather than a flat billboard.
  - `void-collapse.png` (tick `178..185`, `life > 0.95`): core and halo flash bright white again (`mean(R,G,B) > 180`) while shrinking rapidly before the explosion.
  - **Off-frustum check:** Turn camera so the void's centre is ~10° past the viewport edge while its 5-block radius still overlaps the screen edge — the black sphere arc and halo must remain visible (not frustum-culled).

### 2. Universium Shader on Dropped Cosmic Items (`dropped-cosmic-a.png`, `dropped-cosmic-b.png`, `dropped-cosmic-turned.png`)
- **Setup:** Drop `avaritia:infinity_sword`, `avaritia:infinity_bow`, `avaritia:infinity_chest`, and a non-empty `avaritia:matter_cluster` (plus a vanilla `minecraft:iron_sword` control) on a flat stone floor ~2.5 blocks in front of the player.
- **Captures & Pass Criteria:**
  - `dropped-cosmic-a.png` and `dropped-cosmic-b.png` (taken ~0.5 s apart without moving the camera):
    - On the dropped cosmic items' bounding boxes, the `universium` shader overlay must show bright cyan/blue-white star sparkles (`B > R + 20` and bright star pixels with `max(R,G,B) > 160`) strictly inside the item's mask silhouette, clearly distinct from the flat grey stone floor and the vanilla `iron_sword` control.
    - Comparing `a` vs `b` inside the dropped cosmic sword's bounding box must show non-zero pixel delta (moving starfield + animated mask frames), whereas a static region of stone has zero delta.
  - `dropped-cosmic-turned.png` (camera yaw rotated ~30° keeping the dropped sword in frame):
    - The star pattern inside the sword's mask shifts parallax with camera yaw/pitch (not locked to UV space), confirming the live `universium` GLSL ray-rotation shader is active.
  - **Occlusion check:** Place a solid stone block between the camera and the dropped item — the universium billboard must be completely occluded (`WorldDepth::Tested`), with zero bleed through the block.

### 3. Infinity Bow Pull Frames (`bow-standby.png`, `bow-pull-early.png`, `bow-pull-mid.png`, `bow-pull-full.png`)
- **Setup:** Hold `avaritia:infinity_bow` in main hand in first-person view (and optionally a second check in third-person).
- **Captures & Pass Criteria:**
  - `bow-standby.png` (not holding right-click): standby bow pose and `infinity_bow_standby` sprite.
  - Hold right-click (`use-item --hold`) and capture at ~2 ticks (`bow-pull-early.png`), ~6 ticks (`bow-pull-mid.png`), and ~10 ticks (`bow-pull-full.png`):
    - First-person hand model must visibly shift into the bow draw pose (`UseAnimation::Bow`) and cycle through all 3 distinct pulling sprites (`pulling_0` -> `pulling_1` -> `pulling_2`), with measurable pixel-region differences between `standby`, `early`, `mid`, and `full` inside the right-hand viewport quadrant (> 5% of bow silhouette pixels differing between consecutive stages as the bowstring draws back).
  - Existing `tests/ingame-next.sh` bow assertions (1 heaven arrow + 35 sub-arrows on a 0.7 s hold, 0 arrows after release) must continue to pass.

### 4. Halo & Pulse in Inventory (`halo-pulse-a.png`, `halo-pulse-b.png`, `halo-pulse-c.png`)
- **Setup:** Put `avaritia:infinity_catalyst`, `avaritia:infinity_ingot`, `avaritia:endest_pearl` (pulse = true) and `avaritia:iron_singularity`, `avaritia:neutron_pile` (pulse = false) in adjacent hotbar/inventory slots; ensure `flashy_animations = true` in `config/avaritia.toml`.
- **Captures & Pass Criteria:**
  - Capture 5–10 frames ~0.05 s apart (`halo-pulse-*.png`):
    - Around `infinity_catalyst`, `infinity_ingot`, and `endest_pearl`, the 1–3 px border immediately outside the 16×16 icon silhouette (inside the black halo) must visibly brighten on frames where `pulse_scale > 1.0` (max pixel luminance delta `> 30` across the captured frames in the 2 px ring outside the item's opaque core).
    - Around `iron_singularity` (pulse = false), the black halo remains steady with zero pulse-driven luminance flicker outside its icon silhouette.
    - All 12 singularities retain their distinct two-tint colours and remain drawn on top of the black halo (not darkened by it).
