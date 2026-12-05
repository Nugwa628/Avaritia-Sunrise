# Parity audit: Avaritia

**Parity: 8%** (8 of 99 rows are Same). Audited 2026-12-06 (first pass, rows from the Java source; no in-game run).

Same 8 · Differs 0 · Missing 45 · Untested 46 · Engine-blocked 0

Original: [GTNH Avaritia](https://github.com/GTNewHorizons/Avaritia) 1.100 (Minecraft 1.7.10, commit `8e87ad1e`),
outside the GTNH pack's own recipes (NewHorizonsCoreMod). Port: Sunrise Dev 814d486.

Status is one of Same / Differs / Missing / Untested / Engine-blocked. Parity = Same ÷ all rows; Untested counts
against it. Evidence is an in-game run (named build and commit), a unit test for pure logic, or a code check where
stated.

## Evidence

- Build: Sunrise Dev `dev-2026-12-02-814d486` (the pin in `sunrise-mod.toml`), version `1.100.0-alpha.1`.
- Same rows rest on `cargo test` unit tests only (8 rows; each names its test). The suite ran 13 tests, all passing.
- No row rests on an in-game run. Rows about blocks, items, recipes, menus and screens await `tests/ingame.sh`, which does not exist yet; until it runs they stay Untested.
- Missing means the port has no code for the feature yet (checked in `src/` and `data/`), not that it was tried and failed.
- Not audited: the original's compatibility modules (Thaumcraft, Blood Magic, Forestry, Botania, Tinkers' Construct, Draconic Evolution, MineTweaker) and the Fractured Ore block, which this port leaves out; see `MAPPING.md`.

| Area | Feature | Status | Notes |
|---|---|---|---|
| Blocks | Cosmic Neutronium Block | Untested | Data only: hardness 50, resistance 2000, metal sound, pickaxe level 3 (`BlockResource` meta 0). Placement, drop and mining time not run. |
| Blocks | Infinity Block | Untested | Data only: as the neutronium block (`BlockResource` meta 1). |
| Blocks | Crystal Matrix | Untested | Data only: hardness 50, resistance 2000, glass sound, pickaxe level 3. |
| Blocks | Compressed Crafting Table | Untested | Data only: hardness 4, wood sound; its 3x3 table menu (`BlockDoubleCraft`) is not checked. |
| Blocks | Double Compressed Crafting Table | Untested | Data only: hardness 8, wood sound; its 3x3 table menu (`BlockTripleCraft`) is not checked. |
| Blocks | Dire Crafting Table | Untested | Hardness 50, resistance 2000, glass sound, pickaxe level 3 as data; the table itself is under Machines. |
| Blocks | Neutron Collector | Untested | Data only: hardness 20, metal sound, pickaxe level 3; front faces the placer (see Machines). |
| Blocks | Neutronium Compressor | Untested | Data only: as the collector. |
| Blocks | Matter Cluster Decompressor | Untested | Data only: as the collector (`BlockMatterClusterOpener`). |
| Resources | Diamond Lattice | Untested | Item and its vanilla-grid recipe are data; no recipe run in game. |
| Resources | Crystal Matrix Ingot | Untested | Item, tooltip line and its recipes (from the lattice; from and to the block) are data. |
| Resources | Pile of Cosmic Neutrons | Untested | Item and tooltip line are data; 1 nugget back into 9 piles. The Neutron Collector that makes them is Missing. |
| Resources | Cosmic Neutronium Nugget | Untested | Item, tooltip line and its recipe (9 piles in a 3x3) are data. |
| Resources | Cosmic Neutronium Ingot | Untested | Item, tooltip line and its recipes (9 nuggets in a 3x3; from and to the block) are data. |
| Resources | Infinity Catalyst | Untested | Item, tooltip line and the 9x9 shapeless recipe, whose optional entries follow tag members, are data; the extreme table (Machines) is Untested. |
| Resources | Infinity Ingot | Untested | Item, tooltip line and the 9x9 recipe are data. |
| Resources | Record Fragment | Untested | Item and tooltip line are data. No recipe in the port. |
| Resources | Star Fuel | Untested | Item and tooltip line are data. No recipe in the port. |
| Resources | Neutronium Gear | Untested | Item and its vanilla-grid recipe are data. |
| Singularities | Iron Singularity | Untested | Item and compressor recipe (7296 iron blocks) are data; two-tint halo colours not rendered yet. |
| Singularities | Golden Singularity | Untested | Item and compressor recipe (1215 gold blocks) are data. |
| Singularities | Lapis Singularity | Untested | Item and compressor recipe (1215 lapis blocks) are data. |
| Singularities | Redstone Singularity | Untested | Item and compressor recipe (7296 redstone blocks) are data. |
| Singularities | Nether Quartz Singularity | Untested | Item and compressor recipe (1215 quartz blocks) are data. |
| Singularities | Copper Singularity | Untested | Item and compressor recipe (3648 `c:storage_blocks/copper`; the vanilla copper block is a member) are data; material switch `copper`. |
| Singularities | Tin Singularity | Untested | Item and compressor recipe (3648 `c:storage_blocks/tin`) are data. Tag has no members on a plain Sunrise install. |
| Singularities | Leaden Singularity | Untested | Item and compressor recipe (3648 `c:storage_blocks/lead`) are data. Tag has no members on a plain Sunrise install. |
| Singularities | Silver Singularity | Untested | Item and compressor recipe (7296 `c:storage_blocks/silver`) are data. Tag has no members on a plain Sunrise install. |
| Singularities | Nickel Singularity | Untested | Item and compressor recipe (3648 `c:storage_blocks/nickel`) are data. Tag has no members on a plain Sunrise install. |
| Singularities | Enderium Singularity | Untested | Item and compressor recipe (608 `c:storage_blocks/enderium`) are data. Tag has no members on a plain Sunrise install. |
| Singularities | Clay Singularity | Untested | Item and its tooltip line are data; no compressor recipe in the original either. The line is plain text here (rainbow in Java, see Rendering). |
| Machines | Dire Crafting Table opens its 9x9 menu | Untested | Block entity and menu are code (`dire.rs`); never opened in game. |
| Machines | Dire Crafting Table: result is taken and the grid is used up | Untested | `dire::result_taken`; not run in game. |
| Machines | Dire Crafting Table: contents drop when the block is broken | Untested | `dire::before_removal`; not run in game. |
| Machines | Extreme shaped recipe: 9x9 pattern matches in place | Same | Unit test `crafting::tests::a_full_9x9_pattern_matches_only_in_place`. |
| Machines | Extreme shaped recipe: smaller pattern matches anywhere and mirrored | Same | Unit test `crafting::tests::shaped_matches_anywhere_and_mirrored`; an extra stack or a gap does not match. |
| Machines | Extreme shapeless recipe: each ingredient used once | Same | Unit test `crafting::tests::shapeless_uses_each_ingredient_once`. |
| Machines | Extreme recipes: first match wins, an empty grid gives nothing | Same | Unit test `crafting::tests::find_takes_the_first_match_and_nothing_for_an_empty_grid`. |
| Machines | Extreme recipes: optional entries follow tag members | Same | Unit test `crafting::tests::optional_catalyst_entries_follow_their_tags` (the Infinity Catalyst's material entries). |
| Machines | Extreme recipe set equals the Java list | Untested | 19 recipe files, each of which reads and matches its own layout (unit test `crafting::tests::the_shipped_recipes_read_and_match_themselves`); the list has not been compared with `Grinder` one by one in game. |
| Machines | Neutron Collector makes a pile of neutrons every 7111 ticks, up to 64 | Missing | No tick or inventory code yet (`machines.rs` only sets the facing). |
| Machines | Neutronium Compressor accumulates input into a singularity | Missing | No block entity yet; the `avaritia:compressor` recipe type is registered and its recipes are data. |
| Machines | Neutronium Compressor: hoppers insert on top and extract below | Missing | No `ITEMS` capability yet. |
| Machines | Matter Cluster Decompressor opens a cluster stack by stack | Missing | No block entity yet. |
| Machines | Matter Clusters merge on pickup up to their capacity | Missing | The item is registered (a diamond template, no stored contents); no merge or capacity code. |
| Machines | Machine front faces the placer | Same | Unit test `machines::tests::the_front_faces_the_placer` covers the yaw to facing mapping only; the placement hook itself is not run in game. |
| Infinity tools | World Breaker (pickaxe): mining level and speed | Missing | Registered as an item; no tool behaviour yet. |
| Infinity tools | World Breaker: hammer mode, 7x7 area break, toggled by sneak-use | Missing | No code. |
| Infinity tools | World Breaker: breaks unbreakable blocks (`bedrockBreaker`) | Missing | No code. |
| Infinity tools | World Breaker: fortune-like drop multiplier on stone | Missing | No code (`LudicrousEvents.extraLuck`). |
| Infinity tools | Planet Eater (shovel): destroyer mode, discards trash drops | Missing | No code. |
| Infinity tools | Nature's Ruin (axe): tree felling | Missing | No code. |
| Infinity tools | Sword of the Cosmos: damage and kills creative players and bosses | Missing | No code; needs the `infinity` damage source. |
| Infinity tools | Sword of the Cosmos: blocks damage while in use | Missing | No code. |
| Infinity tools | Sword of the Cosmos: tooltip shows an infinite attack damage line | Missing | No code. |
| Infinity tools | Longbow of the Heavens: shoots heaven arrows | Missing | No code. |
| Infinity tools | Skullfire Sword: skeleton kills drop a wither skull | Missing | No code. |
| Infinity tools | Skullfire Sword: skeleton types option | Missing | No code; `Skeleton Types` is not in the options file. |
| Infinity tools | Infinity tools do not lose durability | Untested | The item data removes max damage and damage (26.3 has no unbreakable component); not checked in game. |
| Infinity tools | Infinity tool recipes (extreme table) | Untested | The 9x9 recipes for the five tools and the Skullfire Sword are data; none crafted in game. |
| Infinity armour | Infinity Helmet, Breastplate, Pants and Boots exist and equip | Untested | Items registered with their recipes as data; not worn in game. |
| Infinity armour | Armour protection values | Untested | The helmet's armour attribute is data (6.0); not compared with Java in game. |
| Infinity armour | Full set: immune to damage except the infinity source | Missing | No code (`onGetHurt`, `onAttacked`). |
| Infinity armour | Full set: death immunity | Missing | No code (`onDeath`). |
| Infinity armour | Helmet: night vision | Missing | No code. |
| Infinity armour | Helmet: water breathing and auto feed | Missing | No code. |
| Infinity armour | Breastplate: removes negative effects; creative flight | Missing | No code. Flight needs a player-abilities call or mixin, undecided. |
| Infinity armour | Pants: extinguish fire | Missing | No code. |
| Infinity armour | Boots: speed boost (`fast`) and jump boost | Missing | No code. |
| Infinity armour | Boots: step height (`stepUp`) | Missing | No code. |
| Entities | Endest Pearl thrown | Untested | Item is registered with its extreme recipe (and the no-end-stone form) as data; not thrown in game. |
| Entities | Endest Pearl creates a Gaping Void on impact | Missing | No entity code. |
| Entities | Gaping Void pulls, damages and breaks blocks, with its sound (`endestGriefing`, `endestTileGriefing`) | Missing | No entity code; the sound and textures are shipped. |
| Entities | Heaven Arrow splits into sub-arrows that rain down | Missing | No entity code. |
| Entities | Immortal Item: no despawn, fire immune, killed only by the void | Missing | No code. |
| Rendering | Cosmic overlay on items in the inventory, hand and world | Missing | No render pipeline yet (planned alpha.4). |
| Rendering | Cosmic overlay on armour | Missing | No code. |
| Rendering | Halo and pulse on resources and singularities (`flashyAnimations`) | Missing | No code. |
| Rendering | Singularity two-tint rendering | Missing | The item model uses its textures plain. |
| Rendering | Rainbow text for names and tooltips | Missing | No code; the Clay Singularity line is plain. |
| Rendering | Infinity armour model and wings | Missing | No code. |
| Rendering | Infinity bow pull frames | Missing | No code. |
| Rendering | Gaping Void renderer | Missing | No code. |
| Rendering | Heaven Arrow renderer | Missing | No code. |
| Rendering | Fractured ore renderer | Missing | Not planned: fractured ores need other mods' ores and are off by default in Java. |
| Screens | Extreme (9x9) crafting screen: slot layout | Same | Unit test `screen::tests::every_slot_has_its_java_place`: 82 slots, the result at (210, 80), the grid from (12, 8) in 18-pixel steps. |
| Screens | Neutron Collector screen | Missing | No menu yet. |
| Screens | Neutronium Compressor screen | Missing | No menu yet. |
| Recipe panel | Extreme Crafting category | Missing | No recipe-panel code yet. |
| Recipe panel | Compressor category | Missing | No recipe-panel code yet. |
| Config | Options file `config/avaritia.toml`: defaults, overrides, unknown keys ignored | Same | Unit tests `config::tests::the_default_file_reads_as_the_defaults` and `config::tests::reads_overrides_and_ignores_the_rest`. A TOML file rather than `Avaritia.cfg`. |
| Config | `craftingOnly` and `endStone` choose which recipes load | Untested | Load condition `avaritia:config` and the recipe files that use it; not run in game. |
| Config | Material switches (`copper`, `tin`, `silver`, `lead`, `steel`, `nickel`, `enderium`) gate recipes | Untested | Same load condition and the catalyst's optional entries; not run in game. |
| Config | `bedrockBreaker`, `endestGriefing`, `endestTileGriefing`, `fast`, `stepUp`, `flashyAnimations` take effect | Missing | Read from the file; nothing consumes them yet. |
| Config | `boringFood` plain Ultimate Stew and Cosmic Meatballs recipes | Untested | Read from the file; the stew and meatballs recipes are generated for a plain install (see `tools/make_content.py`), and the option is not wired to them. |
| Config | `Fractured Ores`, `Skeleton Types`, cost modifier and multiplier, compatibility switches | Missing | Not read. The compatibility switches belong to modules this port leaves out. |
| Language | Language files (en_us, de_de, ru_ru, zh_cn) | Untested | Converted from the original's `.lang` by `tools/make_content.py`; not read in game. |
| Language | Tooltips: resource lines and the Clay Singularity line | Untested | `items.rs`; a unit test checks the lookup table only (`items::tests::diamond_lattice_and_gear_have_no_line`). |
| Language | Advancements (7) in place of the 1.7.10 achievements | Untested | Data only: catalyst, collector, crystal matrix, dire crafting, infinity, neutronium and singularity; not earned in game. |
