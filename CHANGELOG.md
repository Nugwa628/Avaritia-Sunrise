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
