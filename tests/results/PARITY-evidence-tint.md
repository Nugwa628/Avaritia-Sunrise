# PARITY evidence: singularity tints (lane/singularity-tint)

Base: alpha-2 fc0ce8b. In-game status: **Untested** (this lane does not own the game). The rows
below are backed by source reading, unit tests and a pixel analysis of the existing alpha-2
screenshot. They become in-game evidence only after the check at the end is run.

## Symptom (alpha-2, tests/results/screens/inventory-slot.png)

Hotbar slots 6 (Iron) and 7 (Clay Singularity) show the same near-black swirl. Pixel analysis of
the two slots: Iron's swirl is (29..40) grey, and Clay's is (24, 25, 30). Clay's blue/red ratio is
1.25 there, against 1.27 for Java's `0x8890AD`. **The tints arrive at the draw, but at about a
fifth of the expected brightness.** The expected tinted composite of `singularity2` × `colors2`
under `singularity` × `colors` is bright, with clearly distinct colours for all 12.

## Root cause

The tints are not dropped. `tools/make_content.py:631-654` (`item_files`, tints at :648, singularities at :678) writes the pair into the halo special
node (`tints: [0xFF<colors2>, 0xFF<colors>]`). `src/render/halo.rs` passes it as
`SpecialModelTints::Indexed`, and Sunrise applies it by quad tint index
(`sunrise-client/src/item_render.rs:349-362`, `LayerTints::at`; `item/generated` layer *i* has tint
index *i*, `sunrise-assets/src/item_bake.rs:195-229`). A 26.3 `minecraft:special` node has no
`tints` list of its own; the palette in the renderer config is the only route, and it works.

The darkening is draw order in GUI slots:

- `src/render/halo.rs:134-142` (alpha-2) submitted the halo with
  `SpecialModelRenderType::ItemTranslucent`, and the item itself with the default (baked) render
  type (`halo.rs:159`).
- Sunrise's GUI item path sorts faces back to front. When any quad carries an explicit render
  type, though, it then moves every translucent face after every opaque face
  (`ref/sunrise/crates/sunrise-client/src/item_render/gui.rs:1412-1416`, `ordered_gui_faces`).
- The singularity sprites have only fully opaque or fully transparent pixels, so they count as
  opaque. The black halo (`halo.png` centre alpha 255, colour `0xFF000000`) was therefore
  painted *over* the singularity, which darkened all 12 towards black.
- Java paints halo, then pulse, then the item with the depth test off
  (`FancyHaloRenderer.java:69-112`), so the item is always on top.
- Pulse items (Catalyst, Infinity Ingot, Endest Pearl) hid this, because the white 60% pulse copy
  was also drawn over the item. That was wrong too: in Java the pulse sits behind the item.

## Fix (src/render/halo.rs)

- In GUI slots, the halo, the pulse copy and the item are all submitted as `ItemTranslucent`. All
  faces are then in one translucency class, and Sunrise's depth sort alone decides the order.
- The three planes are placed to match Java's paint order:
  - halo at z 0.44 (`GUI_HALO_Z`);
  - pulse front face at 8.5/16 − 0.075 = 0.456 (`GUI_PULSE_DZ`, previously +0.01, which put it in
    front of the item);
  - item back face 0.469 and front face 0.531.
- Outside GUI slots (in hand, dropped, item frame), nothing changed: the item is submitted with the
  default options and the indexed palette, and no halo or pulse is drawn, as in Java (`ENTITY`
  and `EQUIPPED` do nothing in `FancyHaloRenderer`).
- `flashyAnimations` only switches the pulse. Singularities have `drawPulseEffect = false`, so
  they look the same with it on and off.

Unit tests (cargo test, `render::halo::tests`):
- `singularity_tints_match_java_colour_table`: all 12 Java `(colors, colors2)` pairs are copied
  from `ItemSingularity.java`. The test parses each generated `assets/avaritia/items/*_singularity.json`
  through the renderer's own config decoder and checks:
  - the palette is `[0xFF<colors2>, 0xFF<colors>]`;
  - the halo size is 4, or 8 for enderium;
  - the halo colour is `0xFF000000`;
  - there is no pulse;
  - the model's `layer0` = `singularity2`, `layer1` = `singularity`;
  - the 12 pairs are distinct.
- `gui_planes_follow_java_paint_order`: halo < pulse front < item back face.

## Rows (for PARITY.md; the coordinator merges them)

| Feature | Java | Status | Evidence |
|---|---|---|---|
| Singularity two-tint colours (12 materials, `colors`/`colors2` on `singularity`/`singularity2`) | ItemSingularity.getColorFromItemStack | Untested in game (unit-tested) | `singularity_tints_match_java_colour_table`; root cause and fix above |
| Halo behind the item in slots (not over it) | FancyHaloRenderer INVENTORY | Untested in game | `gui_planes_follow_java_paint_order`; alpha-2 inventory-slot.png shows the old wrong order |
| Pulse copy behind the item (flashyAnimations) | FancyHaloRenderer renderPulse | Untested in game | as above |

## In-game check (for the lane that owns the game)

Run it after the merge, with the same harness helpers as `tests/ingame-next.sh` (`cmd`, `c`, `w`,
`shot`):

```sh
c options-set chatVisibility 2 >/dev/null
cmd "kill @e[type=item]"; cmd "clear @s"; cmd "gamemode survival"; cmd "time set day"
i=0
for s in iron gold lapis redstone quartz copper tin lead silver; do
  cmd "item replace entity @s hotbar.$i with avaritia:${s}_singularity"; i=$((i+1)); done
i=9
for s in nickel enderium clay; do
  cmd "item replace entity @s inventory.$((i-9)) with avaritia:${s}_singularity"; i=$((i+1)); done
cmd "item replace entity @s inventory.3 with avaritia:infinity_catalyst"   # pulse item, for the order check
w 10; c open-inventory >/dev/null; w 20; shot singularities-slots; c close >/dev/null; w 5
c select 4 >/dev/null; w 20; shot singularity-in-hand            # a coloured singularity (Lapis or Redstone, by the select index base) in the main hand
cmd "summon item ~ ~1 ~3 {Item:{id:\"avaritia:lapis_singularity\",count:1},PickupDelay:32767}"
w 20; shot singularity-dropped
```

Then set `flashyAnimations = false` in `config/avaritia.toml`, restart, and take
`singularities-slots-noflashy` the same way.

Pass criteria:
- In `singularities-slots`, the 9 hotbar slots show, left to right: grey, yellow-gold, blue, red,
  off-white/taupe, orange, pale blue, dark indigo and white swirls. The first 3 main-inventory
  slots show pale yellow-green, dark teal and slate blue, each with a dark halo *around* it, not
  over it. Each swirl's mid-tone pixels should be close to the tint × texture grey, for example
  Redstone's arms near (0xDF·0.8, 0, 0), not below 60 in the red channel.
- The Catalyst's white pulse is visible only at its edges, with the item drawn over it.
- In hand and dropped, the singularity has the same colours and no halo (Java draws the halo in
  GUI slots only).
- With `flashyAnimations = false`, the 12 singularities look the same as before, and the Catalyst
  has no pulse.
