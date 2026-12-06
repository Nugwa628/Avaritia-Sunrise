# Fractured Ores & Gaping Void Fullscreen Fade (`lane/fractured-void`)

> Note: This lane does not launch the game (another lane owns the GPU/socket). All pure logic is covered by `cargo test` and build/content gates; in-game behaviour is marked **Untested** below until the in-game lane verifies it. `PARITY.md` is left untouched; the rows below are proposals.

## Proposed `PARITY.md` rows

| Area | Feature | Proposed Status | Evidence / Notes |
|---|---|---|---|
| Items | Fractured Ore (`avaritia:fractured_ore`, `ItemFracturedOre.java`) | Differs (Untested in game) | Ported in `src/fractured.rs` and `tools/make_content.py`. Registered unconditionally (registries cannot depend on config on Sunrise) and excluded from the creative tab (`ItemFracturedOre.getSubItems` is empty). Carries `minecraft:custom_data: {"ore": "<item_id>"}`, displays `"Fractured <Ore Name>"` via `ItemPart::item_name` (or `"Unknown Fractured Ore"` when untagged), and ships `c:ores` / `c:ores/*` tags plus `minecraft:smelting` and `minecraft:blasting` recipes for all 19 vanilla ore blocks using the `avaritia:fractured_ore` custom ingredient kind (gated on `fractured = true`, `craftingOnly = false`). **26.3 difference:** Java's `LudicrousEvents.extraLuck` (`LudicrousEvents.java:136`) only fractures drops where `drop == block_item` (skipping non-block drops, which get ×4 instead). In 26.3, vanilla iron/gold/copper ores drop raw ores (`raw_iron`, etc., already multiplied ×4), so `try_fracture` triggers on `minecraft:ancient_debris`, silk-touched vanilla ores, and any modded `#c:ores` block that drops itself (producing `min(count * 5, max_stack)` fractured ores). |
| Rendering | Fractured ore renderer (`FracturedOreRenderer.java`) | Differs (Untested in game) | Replaced Java's GL depth-masked block-texture overlay (`FracturedOreRenderer.java:72-175`) with a Sunrise item tint source (`avaritia:fractured_ore`, `Hooks::register_item_tint_sources`) tinting `fracturedore.png` by each vanilla ore's representative RGB colour (with a deterministic FNV-1a fallback for modded `#c:ores`), and an item model condition (`avaritia:fractured_ore_known`, `Hooks::item_model_property`) that switches untagged stacks to `fracturedore.png` + `unknown.png`. |
| Config | `Fractured Ores` (`Config.java:19, 110-116`) | Ported (Untested in game) | Added `fractured = false` (off by default, as in Java) under `[general]` in `config/avaritia.toml` (`src/config.rs`). Gates both `fractured::try_fracture` in `gear::tools::block_drops` and the fractured ore smelting/blasting recipes via `avaritia:config`. |
| Rendering | Gaping Void fullscreen fade (`RenderGapingVoid.java:40-41, 104-132, 145-150`) | Ported (Untested in game) | Ported in `src/gaping_void.rs` using `Hooks::register_gui_layers` (`avaritia:gaping_void_fade` at `GuiLayerPlacement::BelowAll`, drawing above the 3D world and below the HUD, and still dispatching under F1). Each world frame (`submit_custom_geometry`), `gaping_void::update_fade` evaluates `fade_argb(age + partial_tick, camera_distance)` against all nearby voids sampled in `client_tick` using Java's exact smoothstep (`fullfadedist = 0.6 * scale`, `fadedist = fullfadedist + 1.5`, `t^2 * (3 - 2t)`) and `void_glow` white birth/collapse flash, compositing multiple voids with source-over blending. Computing from `view.camera_position()` avoids frustum culling when looking away from a void. |

## Unit tests added

- `src/config.rs`: `fractured` defaults to `false`, parses `fractured = true`, and resolves via `Config::option("fractured")`.
- `src/fractured.rs`:
  - `fractured_count_matches_java_extra_luck_formula` (`count * (mult + 1)` clamped to `max_stack`)
  - `custom_data_round_trips_and_accepts_java_namestack` (flat `{"ore": ...}` and Java-style `{"ore": {"name": ...}}`)
  - `ore_translation_key_formats_block_keys`
  - `oreberry_is_excluded`
  - `tints_are_opaque_and_distinct` (vanilla ore colours + deterministic modded fallback + `0xFFFF_FFFF` for unknown)
  - `ingredient_matches_exact_source_ore_only`
- `src/gaping_void.rs`:
  - `fullscreen_fade_follows_java_smoothstep_and_glow_curve` (`fade_distances`, `fade_alpha` at 0 / full / midpoint / edge / outside / zero scale, `void_glow` at birth / mid-life / collapse, `fade_argb`, and `combine_fades`).

## In-game checks needed

1. **Fractured Ores off by default:** With default `config/avaritia.toml` (`fractured = false`), mining `minecraft:ancient_debris` with the World Breaker drops `minecraft:ancient_debris` (not `avaritia:fractured_ore`), and fractured ore smelting recipes are not loaded.
2. **Fractured Ores enabled:** Relaunch with `fractured = true`:
   - Mining `minecraft:ancient_debris` with the World Breaker drops 5× `avaritia:fractured_ore` with `minecraft:custom_data: {ore: "minecraft:ancient_debris"}`, named `"Fractured Ancient Debris"`, tinted brownish-grey.
   - Smelting or blasting that fractured ancient debris produces `minecraft:netherite_scrap` (and does not match a different ore's smelting recipe).
   - `/give @s avaritia:fractured_ore` (no `ore` tag) shows `"Unknown Fractured Ore"` with the `unknown.png` overlay.
   - `/give @s avaritia:fractured_ore[minecraft:custom_data={ore:"minecraft:iron_ore"}]` shows `"Fractured Iron Ore"`, tinted iron-tan, and smelts/blasts into `minecraft:iron_ingot`.
3. **Gaping Void fullscreen fade:** Throw an Endest Pearl and stand within `fadedist` (`0.6 * scale + 1.5`, up to 7.5 blocks at peak scale 10):
   - Screen flashes white briefly on birth (`age < 6`), fades smoothly to pitch black as the camera approaches `fullfadedist` (6.0 blocks at peak), flashes white again on collapse (`age > 176`), and immediately clears to normal once the void collapses or the player moves past `fadedist`.
   - Fade remains active even when turning the camera away from the void (no frustum-cull pop-out) and under F1.
