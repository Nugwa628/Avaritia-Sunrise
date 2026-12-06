# Universium on dropped items (lane/universium2)

Base `alpha-3` (`2118953`); Sunrise Dev `814d486`. Code-only lane (game not launched here); in-game status is **Untested** until verified in a game lane.

## What changed

- `src/render/universium.rs`, `src/lib.rs`, `shaders/universium.fsh`:
  - Replaced the camera-facing billboard (`DROP_CENTER_Y = 0.35`, `DROP_CAMERA_NUDGE = 0.22`) with front (`+Z`, South) and back (`-Z`, North) mask quads in the exact vanilla 26.3 `ItemEntityRenderer` transform (`ref/sunrise/crates/sunrise-client-gameplay/src/game/interface/item_draw.rs:1332-1362`, `item_render.rs:2398-2487`, `item_bake.rs:104-123,298-318`):
    - Quantized `Mth.sin` bob: `mth_sin(age / 10.0 + bob_offset) * 0.1 + 0.1`.
    - Spin around `+Y`: `age / 20.0 + bob_offset` radians.
    - Ground offset `min_offset_y = -lo.y + 0.0625 = 0.1875` and `minecraft:item/generated` `display.ground` transform (`translation: [0, 2, 0]`, `scale: [0.5, 0.5, 0.5]`, extruded `z` in `[7.5/16, 8.5/16]`).
    - Multi-copy stack layout (`rendered_amount` 1..5, `cluster_copy_offsets` with `depth * 1.5 = 0.046875` Z spacing).
  - Pipeline updated to `.cull(true).depth_bias(4, 1.0)` with `WorldDepth::Tested` and `PipelineBlend::Translucent`, plus early `discard` on transparent mask pixels (`alpha <= 0.001`) in `shaders/universium.fsh`, so the mask sits flush on the item's front/back faces without z-fighting and remains occluded by blocks in front.
  - Mask frame selection uses the 30-entry pulse table from `*_mask.png.mcmeta` driven by `event.view.animation_time`.
  - Registered an `EntityRenderStateModifier` on `LayerTarget::Entity("minecraft:item")` to capture each drawn item's exact interpolated `position` and `age` (`item.age + partial`) for the frame, falling back to `entity.position(host)` and `Age + event.view.partial_tick` from `client_nbt`.
  - Reconstructed client `bob_offset` using Sunrise's `entity_random(id, spawn_pos)` (`SUNRISE_STILL=1` uses `id = 0`), cached per entity id on first sight.
  - Added debug env toggle `AVARITIA_DISABLE_UNIVERSIUM=1` to disable dropped-item universium draws for exact A/B screenshot diffing.

## Fidelity vs Java / Sunrise 26.3

- **Stationary/summoned items, chunk-loaded resting items, and items seen before their first horizontal move tick**: exact match for position, age, bob, spin, ground transform, and `bob_offset`.
- **Tossed items with horizontal motion** whose first client tick runs before the first frame/modifier sees them: `bob_offset` is seeded from the first-seen position rather than the spawn packet's initial position, which can shift the initial bob/spin phase.
- **Stacked items (`count > 1`)**: Avaritia's cosmic items have max stack size 1; if summoned with `count > 1`, copy count and Z spacing match vanilla, while copies 2..5's `±0.075` XY jitter uses `seed = damage` (the client host does not expose the numeric registry id `item_number`).
- **Thin 1-pixel side edges**: front and back faces are drawn; the 1/16-block perimeter side faces are not extruded.

## In-game verification procedure (numeric criteria)

Run with `/tick freeze` and `SUNRISE_STILL=1` on a flat stone floor, looking at a summoned `avaritia:infinity_sword` and `avaritia:infinity_bow` (at ~2–3 blocks distance, zoomed crop around each item):

1. Capture three frames at the **exact same** camera pose and world state:
   - `empty.png`: no items present.
   - `off.png`: items present, launched with `AVARITIA_DISABLE_UNIVERSIUM=1`.
   - `on.png`: items present, default (universium enabled).
2. Compute masks over each item's crop:
   - Item silhouette: `sil(p) = max_rgb(|off(p) - empty(p)|) > 10`, dilated by 1 px (3×3 box) for subpixel edge rounding.
   - Universium overlay pixels: `ov(p) = max_rgb(|on(p) - off(p)|) > 12`.
3. **Pass criteria**:
   - **Visible draw**: `count(ov) >= 50` pixels on the sword (and `>= 10` on the bow's thinner string mask).
   - **Silhouette containment**: `count(ov & sil) / count(ov) >= 0.98` (at least 98% of shader-modified pixels lie inside the item's silhouette; `< 2%` spill).
   - **Wall occlusion**: place a stone wall between camera and items; `count(ov) == 0`.
   - **Frozen-world animation**: with `SUNRISE_STILL` unset and `/tick freeze` on, two shots 0.5 s apart (`on_t0.png`, `on_t1.png`) have `count(max_rgb(|on_t1 - on_t0|) > 10) >= 20`, with `>= 98%` of those changing pixels inside `sil`.

## Proposed PARITY.md row

| Area | Feature | Status | Notes |
| --- | --- | --- | --- |
| Rendering | Universium on dropped cosmic items | Untested | Rewritten to match vanilla 26.3 `ItemEntityRenderer` transform (bob, spin, ground display transform, multi-copy count, front/back mask quads with `cull(true)` + `depth_bias(4, 1.0)`). Unit-tested; pending in-game A/B silhouette check (`AVARITIA_DISABLE_UNIVERSIUM=1`). |
