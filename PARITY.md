# Parity audit: Avaritia

**Parity: 23%** (27 of 116 rows are Same). Audited 2026-12-06 against the in-game run of commit `3c3d96c` (build 814d486, 201 checks, 0 failed) and the 23 unit tests; rows from the Java source.

Same 27 · Differs 1 · Missing 43 · Untested 42 · Engine-blocked 3

Original: [GTNH Avaritia](https://github.com/GTNewHorizons/Avaritia) 1.100 (Minecraft 1.7.10, commit `8e87ad1e`),
outside the GTNH pack's own recipes (NewHorizonsCoreMod). Port: Sunrise Dev 814d486.

Status is one of Same / Differs / Missing / Untested / Engine-blocked. Parity = Same ÷ all rows; Untested counts
against it. Evidence is an in-game run (named build and commit), a unit test for pure logic, or a code check where
stated.

## Evidence

- Build: Sunrise Dev `dev-2026-12-02-814d486` (the pin in `sunrise-mod.toml`), version `1.100.0-alpha.1`.
- In-game run: `tests/ingame.sh` at commit `3c3d96c`, log `tests/results/ingame-3c3d96c.log`, last line
  `RESULT pass=201 fail=0 skip=0`. It launches the game twice (the second time with `copper = false` and
  `endStone = false`), in creative mode on a test-terrain world, and drives it through that build's `sunrise-ctl`.
  Rows that rest on it say "In game: build 814d486, commit 3c3d96c" and name the log.
- The run covers: every `avaritia:` texture loading; the nine blocks placed and persisting, with the machines'
  facing; all 36 items given; the Dire Crafting Table (menu, all 19 extreme recipes, using up the grid, the repair
  rule, crafting remainders, shift-click, no free craft, breaking it, saving its grid); the Infinity Catalyst's
  optional entries; `endStone` and `copper`. Crafting remainders are tested through a test data pack the run adds to
  its world, because no shipped extreme recipe has a container.
- Unit tests: `cargo test` runs 23, all passing (matching, repair, shift-click and remainder logic, menu slot ranges,
  the screen's slot layout, the machines' facing, the options file, the tooltip table). Six Same rows rest on them
  alone (the 9x9 and smaller shaped matching, shapeless matching, first match wins, the options file, the screen's
  slot layout); each names its test.
- Not run in game: survival mining and drops (the run is creative), the Compressed and Double Compressed Crafting
  Tables as 3x3 stations, the language files, advancements and tooltips, `craftingOnly`, `boringFood` and the six
  other material switches, and wearing or using any item.
- Machines (Neutron Collector, Neutronium Compressor, Matter Cluster Decompressor), the Infinity tools' and armour's
  behaviour, entities and rendering are on a later branch: they are Missing in this build (no code in `src/`; checked,
  not tried and failed), except two rendering rows and the Heaven Arrow entity type, which are Engine-blocked.
- Engine-blocked rows rest on `docs/engine-checks.md` (a read of the pinned SDK and engine source, with probes
  that compiled); no game test of those interfaces has run. That file's other findings (flight, Gaping Void, Immortal
  Item, the Infinity Sword's damage type) are noted on their Missing rows: available, not yet written.
- Differs means the behaviour was run and differs from the original on purpose.
- Not audited: the original's compatibility modules (Thaumcraft, Blood Magic, Forestry, Botania, Tinkers' Construct,
  Draconic Evolution, MineTweaker) and the Fractured Ore block, which this port leaves out; see `MAPPING.md`.

| Area | Feature | Status | Notes |
|---|---|---|---|
| Assets | Every `avaritia:` texture loads (no missing-texture sprites) | Same | No `missing texture for avaritia:` line in the game log at load. Needed the strict-JSON `.mcmeta` fix. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Blocks | Cosmic Neutronium Block | Untested | Data only: hardness 50, resistance 2000, metal sound, pickaxe level 3 (`BlockResource` meta 0). Placement, drop and mining time not run. Placed by a player and still there after a relaunch; hardness and mining not run. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Blocks | Infinity Block | Untested | Data only: as the neutronium block (`BlockResource` meta 1). Placed by a player and still there after a relaunch; hardness and mining not run. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Blocks | Crystal Matrix | Untested | Data only: hardness 50, resistance 2000, glass sound, pickaxe level 3. Placed by a player and still there after a relaunch; hardness and mining not run. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Blocks | Compressed Crafting Table | Untested | Data only: hardness 4, wood sound; its 3x3 table menu (`BlockDoubleCraft`) is not checked, and the block was only placed. Placed by a player and still there after a relaunch. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Blocks | Double Compressed Crafting Table | Untested | Data only: hardness 8, wood sound; its 3x3 table menu (`BlockTripleCraft`) is not checked, and the block was only placed. Placed by a player and still there after a relaunch. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Blocks | Dire Crafting Table | Untested | Hardness 50, resistance 2000, glass sound, pickaxe level 3 as data; the table itself is under Machines. Placed by a player and still there after a relaunch; hardness and mining not run. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Blocks | Neutron Collector | Untested | Data only: hardness 20, metal sound, pickaxe level 3; front faces the placer (see Machines). Placed by a player and still there after a relaunch; hardness and mining not run. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. Faces south when placed by a player standing south (see Machines). Its extreme recipe crafts in game. |
| Blocks | Neutronium Compressor | Untested | Data only: as the collector. Placed by a player and still there after a relaunch; hardness and mining not run. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. Faces south when placed by a player standing south (see Machines). Its extreme recipe crafts in game. |
| Blocks | Matter Cluster Decompressor | Untested | Data only: as the collector (`BlockMatterClusterOpener`). Placed by a player and still there after a relaunch; hardness and mining not run. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. Faces south when placed by a player standing south (see Machines). Its extreme recipe crafts in game. |
| Blocks | All 9 blocks place from the player's hand | Same | `cluster_opener`, `crystal_matrix`, `dire_crafting`, `double_craft`, `infinity_block`, `neutron_collector`, `neutronium_block`, `neutronium_compressor` and `triple_craft`, each placed with `place` and read back with `block`. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Blocks | Placed blocks and machine facing persist through save and relaunch | Same | All 9 blocks are still there after a save, quit and relaunch, and the three machines still face south. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Resources | Diamond Lattice | Untested | Item and its vanilla-grid recipe are data; no recipe run in game. |
| Resources | Crystal Matrix Ingot | Untested | Item, tooltip line and its recipes (from the lattice; from and to the block) are data. |
| Resources | Pile of Cosmic Neutrons | Untested | Item and tooltip line are data; 1 nugget back into 9 piles. The Neutron Collector that makes them is Missing. |
| Resources | Cosmic Neutronium Nugget | Untested | Item, tooltip line and its recipe (9 piles in a 3x3) are data. |
| Resources | Cosmic Neutronium Ingot | Untested | Item, tooltip line and its recipes (9 nuggets in a 3x3; from and to the block) are data. |
| Resources | Infinity Catalyst | Untested | Item, tooltip line and the 9x9 shapeless recipe, whose optional entries follow tag members, are data; the extreme table (Machines) is Untested. The 9x9 recipe crafts in game, its optional entries following the config and tag members (see Machines); the tooltip is not read in game. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Resources | Infinity Ingot | Untested | Item, tooltip line and the 9x9 recipe are data. The 9x9 recipe crafts in game; the tooltip is not read in game. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Resources | Record Fragment | Untested | Item and tooltip line are data. No recipe in the port. |
| Resources | Star Fuel | Untested | Item and tooltip line are data. No recipe in the port. |
| Resources | Neutronium Gear | Untested | Item and its vanilla-grid recipe are data. |
| Items | All 36 items (besides the block items) exist and can be given | Same | `/give @s avaritia:<id>` succeeds and the item shows in the inventory, for each of the 36 (10 resources, 12 singularities, Ultimate Stew, Cosmic Meatballs, Endest Pearl, Matter Cluster, 5 tools, Skullfire Sword, 4 armour pieces). Their behaviour is a separate matter, covered by the rows of the other Areas. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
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
| Machines | Dire Crafting Table opens its 9x9 menu | Same | Right-click (`interact`) opens a container screen with the result at slot 0 and the 81 grid cells. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: result is taken and the grid is used up | Same | For each of the 18 default-config recipes at 2 per cell: taking the result onto the cursor leaves exactly 1 in each of its cells, touches no other cell, and the result is shown again for the second craft. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: contents drop when the block is broken | Same | A grid holding the Infinity Boots recipe at 3 per cell, broken with `/setblock ... air destroy`: 3x each Infinity and Neutronium Ingot cell drops, the table drops, the boots in the result slot do not. Survival mining of the block (tool tier, time) is not covered. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: a grid filled by clicks crafts | Same | Cosmic Meatballs: nine right-clicks put one of each ingredient in; the result shows, is taken, the grid empties and the leftovers stay in the inventory. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Extreme recipes: every recipe file crafts its result | Same | The 18 files loaded by the default config, each laid out from its JSON, give their result (with its enchantments where the result has some); the 19th, the Endest Pearl without end stone, does so after a relaunch with `endStone = false` (see Config). Includes the Ultimate Stew, Cosmic Meatballs and the six Infinity tools' and four armour pieces' recipes. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Extreme recipes: a recipe one cell short gives nothing | Same | The Infinity Axe's pattern without its last cell: no result. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: repair rule (two of one damageable item alone in the grid) | Same | Two iron pickaxes at damage 200 and 180 give one pickaxe at damage 118 = 250 - ((250-200) + (250-180) + 250*5/100) in Java int math; at 10 and 20 the sum passes the maximum and the result is undamaged (0). Taking it consumes both. Three pickaxes, or a pickaxe and a shovel, give nothing. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: crafting remainders (containers) go to the inventory | Same | No shipped extreme recipe takes an item with a remainder, so the run adds a test data pack (`avaritia_ingame_test:milk_cake`: milk bucket + diamond block gives a cake, `avaritia:extreme_shapeless`) and `/reload`s. Taking the cake puts the empty bucket in the inventory's first slot (hotbar 1) and empties the milk cell, as in 1.7 (26.3's own table keeps remainders in the cell). With all 36 slots full the bucket stays in its emptied cell. The case where that cell is not empty (1.7 dropped the container) is covered by a unit test only. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: shift-click on the result crafts repeatedly while it fits | Same | 3 per cell of the Infinity Shovel, empty inventory: three shovels land in hotbar 9, 8, 7 (right end first), the grid is used up, the result slot empties, the cursor stays empty. Cosmic Meatballs x3 merge into one stack of 3 in hotbar 9. With only hotbar 9 and the main inventory's last slot free: two crafts (hotbar first, then the main inventory from its end), one of each cell left, the result still shown. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: shift-click whose result does not wholly fit is not crafted | Differs | With the inventory full, a shift-click on the result crafts nothing: the result stays in its slot and the grid is untouched. In 1.7 the stack merged as far as it fitted, the grid was used up and the overflow was lost when the next match overwrote the result. Deliberate: the port never destroys items. `crafting::craft_all`. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: no free craft after a shift-click | Same | After a shift-click, a plain take of a new grid uses one of each cell; after the partial shift-click above, a plain take uses the last of each cell and the result slot empties; two shift-clicks on a 2-per-cell grid make exactly two items. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: shift-click on a grid cell and in the player inventory | Same | Grid to inventory tops up the main inventory's first matching stack (60 + 10 gives 64, 6 to the next empty slot), then the first empty main-inventory slot; main inventory to hotbar 1; hotbar to the main inventory's first empty slot; nothing goes into the grid (`transferStackInSlot`, ContainerExtremeCrafting.java:90-130). In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: grid persists through save and relaunch | Same | 5 Neutronium Ingots, 7 Crystal Matrix Ingots and 9 Nether Stars in cells 1, 41 and 81 are there after save, quit and relaunch, in the block data and in the reopened menu. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Extreme shaped recipe: 9x9 pattern matches in place | Same | Unit test `crafting::tests::a_full_9x9_pattern_matches_only_in_place`. |
| Machines | Extreme shaped recipe: smaller pattern matches anywhere and mirrored | Same | Unit test `crafting::tests::shaped_matches_anywhere_and_mirrored`; an extra stack or a gap does not match. |
| Machines | Extreme shapeless recipe: each ingredient used once | Same | Unit test `crafting::tests::shapeless_uses_each_ingredient_once`. |
| Machines | Extreme recipes: first match wins, an empty grid gives nothing | Same | Unit test `crafting::tests::find_takes_the_first_match_and_nothing_for_an_empty_grid`. |
| Machines | Extreme recipes: optional entries follow tag members | Same | Unit test `crafting::tests::optional_catalyst_entries_follow_their_tags` (the Infinity Catalyst's material entries). In game (the Infinity Catalyst, default config): without the Copper Singularity, nothing; with a Tin Singularity added (no tin blocks exist), nothing; with the Copper Singularity, the catalyst. After a relaunch with `copper = false`: the catalyst without it, nothing with it. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Extreme recipe set equals the Java list | Untested | 19 recipe files, each of which reads and matches its own layout (unit test `crafting::tests::the_shipped_recipes_read_and_match_themselves`); the list has not been compared with `Grinder` one by one in game. In game all 19 files craft their own result (rows above and Config); the comparison with `Grinder` is still not done. |
| Machines | Neutron Collector makes a pile of neutrons every 7111 ticks, up to 64 | Missing | No tick or inventory code yet (`machines.rs` only sets the facing). |
| Machines | Neutronium Compressor accumulates input into a singularity | Missing | No block entity yet; the `avaritia:compressor` recipe type is registered and its recipes are data. |
| Machines | Neutronium Compressor: hoppers insert on top and extract below | Missing | No `ITEMS` capability yet. |
| Machines | Matter Cluster Decompressor opens a cluster stack by stack | Missing | No block entity yet. |
| Machines | Matter Clusters merge on pickup up to their capacity | Missing | The item is registered (a diamond template, no stored contents); no merge or capacity code. |
| Machines | Machine front faces the placer | Same | Unit test `machines::tests::the_front_faces_the_placer` covers the yaw to facing mapping. In game, the Neutron Collector, Neutronium Compressor and Matter Cluster Decompressor (`cluster_opener`), placed by a player standing south of them, read `facing=south` and still do after a relaunch. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Infinity tools | World Breaker (pickaxe): mining level and speed | Missing | Registered as an item; no tool behaviour yet. |
| Infinity tools | World Breaker: hammer mode, 7x7 area break, toggled by sneak-use | Missing | No code. |
| Infinity tools | World Breaker: breaks unbreakable blocks (`bedrockBreaker`) | Missing | No code. |
| Infinity tools | World Breaker: fortune-like drop multiplier on stone | Missing | No code (`LudicrousEvents.extraLuck`). |
| Infinity tools | Planet Eater (shovel): destroyer mode, discards trash drops | Missing | No code. |
| Infinity tools | Nature's Ruin (axe): tree felling | Missing | No code. |
| Infinity tools | Sword of the Cosmos: damage and kills creative players and bosses | Missing | No code; needs the `infinity` damage source. Engine: a damage type in `minecraft:bypasses_invulnerability` plus the early `on_left_click_entity` hook is available (docs/engine-checks.md section 4); boss and protected targets untested. |
| Infinity tools | Sword of the Cosmos: blocks damage while in use | Missing | No code. |
| Infinity tools | Sword of the Cosmos: tooltip shows an infinite attack damage line | Missing | No code. |
| Infinity tools | Longbow of the Heavens: shoots heaven arrows | Missing | No code. |
| Infinity tools | Skullfire Sword: skeleton kills drop a wither skull | Missing | No code. |
| Infinity tools | Skullfire Sword: skeleton types option | Missing | No code; `Skeleton Types` is not in the options file. |
| Infinity tools | Infinity tools do not lose durability | Untested | The item data removes max damage and damage (26.3 has no unbreakable component); not checked in game. |
| Infinity tools | Infinity tool recipes (extreme table) | Same | The 9x9 recipes for the Infinity Pickaxe, Shovel, Axe, Sword and Bow and the Skullfire Sword each craft their result in the open Dire Crafting Table. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Infinity armour | Infinity Helmet, Breastplate, Pants and Boots exist and equip | Untested | Items registered with their recipes as data; not worn in game. Their extreme recipes craft in game and the items can be given; equipping and wearing are not run. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Infinity armour | Armour protection values | Untested | The helmet's armour attribute is data (6.0); not compared with Java in game. |
| Infinity armour | Full set: immune to damage except the infinity source | Missing | No code (`onGetHurt`, `onAttacked`). |
| Infinity armour | Full set: death immunity | Missing | No code (`onDeath`). |
| Infinity armour | Helmet: night vision | Missing | No code. |
| Infinity armour | Helmet: water breathing and auto feed | Missing | No code. |
| Infinity armour | Breastplate: removes negative effects; creative flight | Missing | No code. Flight needs a player-abilities call or mixin, undecided. Engine: `PlayerRef::abilities` / `set_abilities` can grant `may_fly` and sync it (docs/engine-checks.md section 2), so this is not engine-blocked; reconcile on equip and remove, untested. |
| Infinity armour | Pants: extinguish fire | Missing | No code. |
| Infinity armour | Boots: speed boost (`fast`) and jump boost | Missing | No code. |
| Infinity armour | Boots: step height (`stepUp`) | Missing | No code. |
| Entities | Endest Pearl thrown | Untested | Item is registered with its extreme recipe (and the no-end-stone form) as data; not thrown in game. Its extreme recipe (with end stone, and without under `endStone = false`) crafts in game; throwing is not run. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Entities | Endest Pearl creates a Gaping Void on impact | Missing | No entity code. Engine: the snowball template, `projectile_impact` and a ticking general entity are enough (docs/engine-checks.md section 3); the game test is pending. |
| Entities | Gaping Void pulls, damages and breaks blocks, with its sound (`endestGriefing`, `endestTileGriefing`) | Missing | No entity code; the sound and textures are shipped. |
| Entities | Heaven Arrow splits into sub-arrows that rain down | Missing | No entity code. Engine: a distinct arrow type is not available, so the rain would mark a vanilla arrow and summon vanilla children (see the row below); docs/engine-checks.md section 3. |
| Entities | Heaven Arrow as its own entity type with its own rendering and pickup | Engine-blocked | Sunrise has no arrow content template at this pin ([sunrise#6131](https://github.com/sunrise-org/sunrise/issues/6131)). Workaround planned: the Longbow fires a vanilla arrow that carries a marker; the rain's children are vanilla arrows. They render and pick up as vanilla arrows. docs/engine-checks.md section 3. |
| Entities | Immortal Item: no despawn, fire immune, killed only by the void | Missing | No code. Engine: `damage_resistant` (fire) and the `Age` sentinel (unlimited lifetime) are available (docs/engine-checks.md section 4); the game test is pending. |
| Rendering | Cosmic overlay on items in the inventory, hand and world | Engine-blocked | The cosmic shader cannot run on GUI-slot or first-person hand items at this pin: special item models ignore a custom pipeline and its extra textures (docs/engine-checks.md section 1). World draws can bind the shader. Workaround: an animated masked item sprite through the normal item renderer, written in a later alpha; render API issue to be filed. |
| Rendering | Cosmic overlay on armour | Engine-blocked | The entity-layer collector has no custom pipeline or per-draw bindings (docs/engine-checks.md section 1). Workaround: a textured mask layer on the worn model. |
| Rendering | Halo and pulse on resources and singularities (`flashyAnimations`) | Missing | No code. |
| Rendering | Singularity two-tint rendering | Missing | The item model uses its textures plain. |
| Rendering | Rainbow text for names and tooltips | Missing | No code; the Clay Singularity line is plain. |
| Rendering | Infinity armour model and wings | Missing | No code. Engine: posed player layers can draw it in the world and in the inventory preview (docs/engine-checks.md section 1); not written. |
| Rendering | Infinity bow pull frames | Missing | No code. |
| Rendering | Gaping Void renderer | Missing | No code. |
| Rendering | Heaven Arrow renderer | Missing | No code. Depends on the Heaven Arrow entity type, which is Engine-blocked (Entities). |
| Rendering | Fractured ore renderer | Missing | Not planned: fractured ores need other mods' ores and are off by default in Java. |
| Screens | Extreme (9x9) crafting screen: slot layout | Same | Unit test `screen::tests::every_slot_has_its_java_place`: 82 slots, the result at (210, 80), the grid from (12, 8) in 18-pixel steps. In game the menu has the result at slot 0 and 81 grid cells (see Machines); the drawn positions are not checked in game. |
| Screens | Neutron Collector screen | Missing | No menu yet. |
| Screens | Neutronium Compressor screen | Missing | No menu yet. |
| Recipe panel | Extreme Crafting category | Missing | No recipe-panel code yet. |
| Recipe panel | Compressor category | Missing | No recipe-panel code yet. |
| Config | Options file `config/avaritia.toml`: defaults, overrides, unknown keys ignored | Same | Unit tests `config::tests::the_default_file_reads_as_the_defaults` and `config::tests::reads_overrides_and_ignores_the_rest`. A TOML file rather than `Avaritia.cfg`. |
| Config | `craftingOnly` chooses which recipes load | Untested | Load condition `avaritia:config` and the recipe files that use it; the run changed `endStone` and `copper` only, so this switch was not run in game. |
| Config | `endStone` chooses the Endest Pearl recipe | Same | `endStone = true`: the pattern without end stone gives nothing. Relaunched with `endStone = false`: that pattern gives the pearl and the end-stone one gives nothing. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Config | Material switches `tin`, `silver`, `lead`, `steel`, `nickel`, `enderium` gate recipes | Untested | Same load condition and the catalyst's optional entries; these six were not run in game (`copper` was, see the row below). |
| Config | Material switch `copper` gates the catalyst's Copper Singularity | Same | Default config: the catalyst needs the Copper Singularity (copper blocks are members of the tag). After a relaunch with `copper = false`: the catalyst without it, nothing with it. In game: build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Config | `bedrockBreaker`, `endestGriefing`, `endestTileGriefing`, `fast`, `stepUp`, `flashyAnimations` take effect | Missing | Read from the file; nothing consumes them yet. |
| Config | `boringFood` plain Ultimate Stew and Cosmic Meatballs recipes | Untested | Read from the file; the stew and meatballs recipes are generated for a plain install (see `tools/make_content.py`), and the option is not wired to them. |
| Config | `Fractured Ores`, `Skeleton Types`, cost modifier and multiplier, compatibility switches | Missing | Not read. The compatibility switches belong to modules this port leaves out. |
| Language | Language files (en_us, de_de, ru_ru, zh_cn) | Untested | Converted from the original's `.lang` by `tools/make_content.py`; not read in game. |
| Language | Tooltips: resource lines and the Clay Singularity line | Untested | `items.rs`; a unit test checks the lookup table only (`items::tests::diamond_lattice_and_gear_have_no_line`). |
| Language | Advancements (7) in place of the 1.7.10 achievements | Untested | Data only: catalyst, collector, crystal matrix, dire crafting, infinity, neutronium and singularity; not earned in game. |
