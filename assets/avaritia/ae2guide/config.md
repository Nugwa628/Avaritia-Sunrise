---
navigation:
  title: "Options"
  parent: index.md
  position: 130
  icon: minecraft:writable_book
---

# Options

`config/avaritia.toml`, the Java mod's options. The file is made on first start, is read once at startup, and ignores
keys it does not know (relaunch after editing). A client with its own file shows recipe costs and catalyst entries by
its own copy in the recipe panel.

## `[general]`

| Option | Default | What it does |
|---|---|---|
| `craftingOnly` | false | table-only mode: only the Diamond Lattice, Crystal Matrix Ingot, compressed tables' and Dire Crafting Table's recipes load (so the Dire table can still be made in survival); no other ingots, nuggets, gear, blocks, Record Fragments, extreme recipes, food or compressor recipes, for packs that add their own |
| `endStone` | true | end stone in the Endest Pearl's recipe; off gives the pattern without it |
| `bedrockBreaker` | true | the World Breaker breaks bedrock |
| `boringFood` | false | the plain Ultimate Stew and Cosmic Meatballs recipes, without the Pile of Cosmic Neutrons |
| `endestGriefing` | true | the Gaping Void breaks blocks |
| `endestTileGriefing` | true | ...and blocks with block entities |
| `fractured` | false | the World Breaker makes [Fractured Ores](fractured_ores.md) |
| `fast` | true | the Infinity Boots' speed |
| `stepUp` | true | the Infinity Boots' step assist |
| `flashyAnimations` | true | the pulse on resources and singularities |
| `skeletonTypes` | `["minecraft:skeleton", "minecraft:wither_skeleton"]` | the exact entity ids that drop wither skulls to the Skullfire Sword (the original matched the 1.7.10 skeleton class, which both shared; a stray or a modded skeleton needs its id added) |

`endestGriefing` and `endestTileGriefing` are the server's controls for the Endest Pearl's Gaping Void; both default
on, as in the original. Turning `endestTileGriefing` off keeps chests, machines and other block entities safe while
the void still breaks plain blocks. Spawn protection and other break vetoes are respected either way.

## `[balance]`

| Option | Default | What it does |
|---|---|---|
| `costModifier` | 0 | added to each compressor recipe's count (never below 0) |
| `costMultiplier` | 0 | added to the cost multiplier of 1 (never below 0; a cost of 0 counts as 1): `-1` makes every cost 1, `2` triples every cost, `17` puts iron and redstone near the GT:NH fork's counts |

The defaults are standalone Avaritia's counts ([the table](compressor.md)). The GT:NH fork's exact counts ship as an
optional data pack in the mod's repository (`extras/datapacks/gtnh-costs`).

## `[materials]`

`copper`, `tin`, `silver`, `lead`, `steel`, `nickel` and `enderium` (all true): a material's singularity recipe and the
catalyst's entry for it. Off, the material is left out of both. On, each still needs a member in its tag:
`c:storage_blocks/<material>` (`c:storage_blocks/steel` for steel). Only copper has one on a plain install (the
vanilla copper block); another mod or a data pack fills the others.

## `[compatibility]`

`metallurgy` (Tartarite ingot), `numanuma` (compressed iron block) and `darksteel` (dark steel block), all true: the
catalyst's optional entries, still only where their tags have members.
