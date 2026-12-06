# 1.100.0-alpha.2

Unreleased (the manifest is still stamped `1.100.0-alpha.1`). Targets Sunrise Dev `dev-2026-12-02-814d486`. Parity is
34% (60 of 174 rows Same, 16 Differs, 82 Untested, 12 Missing, 4 Engine-blocked; see `PARITY.md`).

In game: `tests/ingame.sh` passes 201/0/0 and the new `tests/ingame-next.sh` passes 95 checks with 0 failed and 2
skipped (a second player is needed), both at commit `235bdac` on `814d486` (`tests/results/ingame-235bdac.log`,
`tests/results/ingame-next-235bdac.log`; screenshots in `tests/results/screens/`, described by eye in
`tests/results/PARITY-evidence-next.md`).

What alpha.2 adds:

- Machines: the Neutron Collector (a pile every 7111 ticks, hopper output), the Neutronium Compressor (accumulating
  input, one material at a time, progress saved, hopper feed on top), the Matter Cluster Decompressor (a stack at a
  time, hopper output), Matter Cluster merging on pickup (up to 16384), their menus and screens, and the
  `costModifier` and `costMultiplier` options (`[balance]`).
- Infinity tools: the World Breaker's hammer mode, area break (16x15x16 from a side face, 16^3 from the top or
  bottom), cluster-packed drops, knockback and bedrock breaking; the Planet Eater's destroyer mode; Nature's Ruin's
  felling and clearing; the Sword of the Cosmos (execution through totems, creative players, blocking, death messages);
  the Longbow of the Heavens (13-tick rapid fire, no arrows needed); the Skullfire Sword's wither skulls.
- Infinity armour: full-set immunity and death immunity, night vision, water breathing and feeding, extinguishing,
  the breastplate's flight and effect removal, the boots' speed, jump boost and step height.
- Entities: the Endest Pearl and Gaping Void, heaven-arrow rain, immortal item drops.
- Rendering: the `universium` shader on dropped cosmic items (ported from GTNHLib, LGPL-3.0; `LICENSE-LGPL-3.0`),
  animated cosmic overlays on items and armour, halo and pulse, two-tint singularities, rainbow and SANIC text, the
  Infinity armour model with wings (other players' wings from a synced flying flag), and the bow's pull frames.
- `tests/ingame-next.sh`: the in-game suite for the above (three launches: default config, a relaunch, and a relaunch
  with `costMultiplier = -1` and `endestGriefing = false`), with screenshots.
- `docs/engine-checks.md` and `docs/issues/render-pipeline-items.md`: what the pinned engine can and cannot do, and a
  draft issue for the render-pipeline gap.
- The W guide: an English GuideME guide (`assets/avaritia/ae2guide/`, 20 pages and a scene, written by
  `tools/make_guide.py`; the optional `guideme` dependency in `sunrise-mod.toml`, no Rust link). W over an Avaritia item
  opens its page, `/guideme avaritia` the start page. A port addition, not a parity row; its in-game drawing is not yet
  checked.
- 70 more unit tests (93 in all) and `tools/make_cosmic.py` (the cosmic overlay frames; `--check` is a gate).

Differs from the original on purpose (see `PARITY.md` for each): the compressor's cost base is 1, not GTNH's 0, with a
floor of 1; the cluster opener puts out one stack at a time, every side drains its output, and breaking it drops the
output; the compressor's shift-click sends any stack to the input; the Longbow and the sword treat a use as let go 8
ticks after the last use click (the engine sends no release); heaven arrows are vanilla arrows carrying a tag, and the
Longbow does not apply Punch; the sword's death message is one variant; the breastplate removes a fixed list of vanilla
harmful effects; the Skullfire Sword's skeleton list is fixed; the area breaks, the felling, the axe's grass swap and
the Gaping Void honour other mods' break vetoes (spawn protection cannot be checked at this pin); felling is bounded
(256 blocks per level per tick, 35 blocks from the origin, 4096 queued); immortal items are resisted against fire and
lava only; the Gaping Void renderer omits the close-camera fullscreen fade.

Corrections to the earlier rows: the hammer's area is not 7x7 (range 8 gives 16x15x16 from a side face, 16^3 from the
top or bottom); the boots' jump boost does not depend on `fast`; Java's `stepUp` does not turn the step assist off.

Fixed since the first alpha.2 builds, from review:

- A pickup merge vetoes the pickup, so the captured stack is not inserted a second time.
- Break vetoes are asked before the axe's grass swap and for each block of the Gaping Void's destruction.
- The Cluster Opener skips kinds that no longer exist, uses each stack's own limit and writes both slots atomically.
- The Compressor takes room from the output stack's own limit, and writes its slots and progress atomically.
- The axe's felling has a per-tick block budget, a reach and a visit cap, so a log/leaf checkerboard cannot run on
  without end.
- The Gaping Void's orbit particles are spawned by each client from the synced age.
- Other players' Infinity wings render, from a flying flag the server syncs.

Fixed from the in-game runs (one commit each):

- Skullfire Sword: it never dropped a wither skull; the killer is the blow's causing entity, not the drop event's player
  (`3d0caad`).
- Longbow of the Heavens: it kept firing after the use button was let go (`0e6e497`).
- Sword of the Cosmos: it stayed blocking after a click (`8d9105c`). Both fixes end a use 8 ticks after the last use click.
- Infinity wings: they never rendered on the local player, whose own flight was never read on the client (`93dd6c6`).

Not yet (the Missing and Untested rows of `PARITY.md`):

- The recipe-panel categories checked in game, and the W guide drawn in game.
- The Matter Cluster's right-click spill, tooltip, names and full icon; the sword's rainbow attack-damage tooltip; the
  `Skeleton Types` option; fractured ores.
- In-game checks of the machines' screens, the helmet, pants and boots, the sword on other players, most of the
  rendering, and two-client play.
- The cosmic shader on inventory, hand and worn items, and distinct Heaven Arrow entities, are Engine-blocked at this pin.

# 1.100.0-alpha.1

Unreleased. Targets Sunrise Dev `dev-2026-12-02-814d486`. Parity is 23% (27 of 116 rows Same, 1 Differs, 42 Untested,
43 Missing, 3 Engine-blocked; see `PARITY.md`).

In game: `tests/ingame.sh` drives the game through `sunrise-ctl`, and its 201 checks pass at commit `3c3d96c` on
`814d486` (`tests/results/ingame-3c3d96c.log`). It covers the textures, the nine blocks placed and persisting, all 36
items given, the Dire Crafting Table (all 19 extreme recipes, the grid rules, saving) and the `endStone` and `copper`
options. The rest is Untested or Missing in `PARITY.md`.

What exists:

- The nine blocks, ten resources, twelve singularities, Ultimate Stew, Cosmic Meatballs, Endest Pearl, Matter
  Cluster, five Infinity tools, Skullfire Sword and four Infinity armour pieces, registered with the original's
  textures and its English, German, Russian and Chinese language files. `tools/make_content.py` writes `assets/` and
  `data/` from `orig/`; `MAPPING.md` lists the 1.7.10 ids.
- The vanilla-grid recipes, nineteen 9×9 extreme recipes (`avaritia:extreme_shaped` and
  `avaritia:extreme_shapeless`), eleven compressor recipes (`avaritia:compressor`), the `c:` tags the materials use,
  loot tables and seven advancements, all as data.
- The Dire Crafting Table: block entity, 82-slot menu and screen, with the 9×9 shaped and shapeless matching in
  `src/crafting.rs`, and the original's grid rules:
  - two of one damageable item alone in the grid repair into one (durability left in each plus 5%);
  - taking the result uses one of each cell, and a container (a bucket, a bottle) goes to the inventory as in 1.7, not
    into its cell as 26.3's own table does; if the inventory is full it stays in its emptied cell;
  - shift-click on the result crafts again while the result fits, merging into the inventory from its right end, and
    gives no free craft; a shift-click whose result does not wholly fit crafts nothing (1.7 lost the overflow, so this
    one is `Differs` in `PARITY.md`);
  - shift-click on a grid cell or in the player inventory moves the stack as `transferStackInSlot` did;
  - breaking the table drops the grid but not the result, and the grid is saved with the world.
- Machine blocks that face the player who placed them. Their work is not written.
- The resources' tooltips.
- `config/avaritia.toml` with the Java options; the recipe options (`craftingOnly`, `endStone`, the material
  switches) choose which recipes load.
- Twenty-three unit tests (`cargo test`): the 9×9 matching, the extreme recipe format, the repair, remainder and
  shift-click logic, the menu's slot ranges, the screen's slot layout, the machines' facing, the options file and the
  tooltip table.
- `tests/ingame.sh`: the in-game suite above (201 checks pass). It launches the game twice, the second time with
  `copper = false` and `endStone = false`; see the script's header for usage.
- `PARITY.md`: 116 rows, of which 27 are Same (unit tests or the in-game run).

Fixed since the first alpha.1 build:

- Textures: the `.mcmeta` files are now strict JSON, so every `avaritia:` texture loads (no missing-texture sprites).
- The Dire Crafting Table keeps its compiled recipes while the loaded recipes are the same. It had recompiled all 18 on every slot change (re-resolving every ingredient and logging a line per empty tag).

Not yet:

- The Neutron Collector, Neutronium Compressor and Matter Cluster Decompressor do nothing; singularities cannot be
  made.
- The Infinity tools' and armour's behaviour, the Gaping Void, Heaven Arrows and Immortal Item.
- The cosmic shader and the other rendering (the shader on GUI and hand items is Engine-blocked at this pin; see
  `docs/engine-checks.md`); recipe-panel categories; the W guide.
- Survival-mode checks (mining, drops), the Compressed and Double Compressed Crafting Tables as 3x3 stations, and the
  options `craftingOnly`, `boringFood` and six of the seven material switches, in game.
