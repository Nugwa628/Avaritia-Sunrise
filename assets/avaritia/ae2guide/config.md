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
| `craftingOnly` | false | only the compressed tables' and the Dire Crafting Table's recipes load: no lattice, ingots, nuggets, gear, blocks, extreme recipes, food or compressor recipes |
| `endStone` | true | end stone in the Endest Pearl's recipe; off gives the pattern without it |
| `bedrockBreaker` | true | the World Breaker breaks bedrock |
| `boringFood` | false | the plain Ultimate Stew and Cosmic Meatballs recipes, without the Pile of Cosmic Neutrons |
| `endestGriefing` | true | the Gaping Void breaks blocks |
| `endestTileGriefing` | true | ...and blocks with block entities |
| `fractured` | false | the World Breaker makes [Fractured Ores](fractured_ores.md) |
| `fast` | true | the Infinity Boots' speed |
| `stepUp` | true | the Infinity Boots' step assist |
| `flashyAnimations` | true | the pulse on resources and singularities |
| `skeletonTypes` | `["minecraft:skeleton", "minecraft:wither_skeleton"]` | the entity ids that drop wither skulls to the Skullfire Sword |

## `[balance]`

| Option | Default | What it does |
|---|---|---|
| `costModifier` | 0 | added to each compressor recipe's count (never below 0) |
| `costMultiplier` | 0 | added to the cost multiplier of 1 (never below 0; a cost of 0 counts as 1): `-1` makes every cost 1 |

## `[materials]`

`copper`, `tin`, `silver`, `lead`, `steel`, `nickel` and `enderium` (all true): a material's singularity recipe and the
catalyst's entry for it. Off, the material is left out of both.

## `[compatibility]`

`metallurgy` (Tartarite ingot), `numanuma` (compressed iron block) and `darksteel` (dark steel block), all true: the
catalyst's optional entries, still only where their tags have members.
