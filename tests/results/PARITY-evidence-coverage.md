# Coverage in-game evidence (lane/ingame-coverage)

All of this was run in game on Sunrise Dev build `814d486`, at commit `a8e42da` (branch `lane/ingame-coverage`, from `alpha-2` = 063a247), driven through `sunrise-ctl`:

- `tests/ingame-coverage.sh` (new): [`ingame-coverage-a8e42da.log`](ingame-coverage-a8e42da.log), `RESULT pass=241 fail=0 skip=0`.
- `tests/ingame.sh` (one line changed: it skips the new `*_boring` extreme recipes, which load only with `boringFood = true`): [`ingame-a8e42da.log`](ingame-a8e42da.log).
- `tests/ingame-next.sh` (unchanged): [`ingame-next-a8e42da.log`](ingame-next-a8e42da.log).

"L*n*" means line *n* of `ingame-coverage-a8e42da.log`. Screenshots are `screens/coverage-*.png`. PARITY.md is not changed here (another lane owns it this round); the statuses below are proposals for its Untested rows.

## Bugs found and fixed (one commit each)

| Commit | Bug | How it was seen |
|---|---|---|
| a94537b | The blast-proof blocks (neutronium, infinity, crystal matrix, Dire Crafting Table) had explosion resistance 400, not 1200. In 1.7.10, `setResistance(2000)` stores ×3 and `getExplosionResistance` returns /5, so the 26.3 value is 1200 (obsidian's). The generator divided by 5 only. | Before the fix, a power-240 blast broke all four while an obsidian beside them held. After: L64-L70. |
| d4967a1 | `boringFood` was read but did nothing. Java's Mincer then adds a plain stew (wheat, carrot, potato, apple, melon, pumpkin, cactus, red and brown mushroom) and plain meatballs (2 each of beef, chicken, porkchop and raw fish), with no Pile of Neutrons, instead of the ore-dictionary ones. Both forms are now generated, gated on the option. | L167-L168 (off), L250-L253 (on) |
| 4ca0034 | The weapons kept their templates' attack damage: netherite 8 / 6 / 6.5 / 10 and diamond 7. 1.7.10 gives sword 2, pickaxe 9, shovel 9, axe 24 and Skullfire 8 (ItemSword 4 + material, ItemTool 2/1/3 + material, over the player's 1). The attack speed stays the template's, because 1.7 has none. | Measured 8/6/6.5/10/7 before the fix; after: L176-L181 |
| 183dc43 | Right-clicking the Compressed and Double Compressed Crafting Tables opened nothing. Sunrise opens its crafting menu only for `minecraft:crafting_table`, and these used it as a template. They now get a block entity and the menu `avaritia:compressed_crafting`, which declares Sunrise's 3x3 crafting grid and is drawn as vanilla's crafting table (Java: `GuiCrafting` / `ContainerCustomWorkbench`). As in `ContainerWorkbench.onContainerClosed`, closing the menu gives the grid back to the player. | `interact` left the screen `playing` before the fix; after: L71-L89 and `screens/coverage-double-craft-menu.png` |

## Checks, by PARITY row

| PARITY row | Check | Result | Evidence | Proposed status |
|---|---|---|---|---|
| Blocks (all 9) | Placed by the player in survival. Mined with the right tool (diamond axe for the two compressed tables, diamond pickaxe for the rest): the time is `ceil(hardness × 30 / 8)`, the 1.7.10 and 26.3 formula (15, 30, 188 and 75 ticks; measured +0 to +6, which is the client's start-up), and each drops itself. | Pass | L9-L63 | Same |
| Blocks (pickaxe level 3: 7 blocks) | An iron pickaxe (level 2) takes `ceil(hardness × 100 / 6)` ticks (834 and 334) and nothing drops, as Java's harvest level 3 | Pass | L26, L32, … L62 | Same |
| Compressed / Double Compressed Crafting Table | By hand: `ceil(hardness × 30)` ticks and the block drops (Material.wood, no tool needed) | Pass | L14-L15, L20-L21 | Same |
| Blocks: sounds | Place and break sounds: wood (`block.wood.*`) for the compressed tables, glass for the crystal matrix and Dire table, and `block.iron.*` for the neutronium and infinity blocks and the three machines. Java's `soundTypeMetal` is stone sounds pitched 1.5; 26.3's iron-block sound is the modern counterpart. | Pass (observed through sunrise-ctl's `heard`) | L10, L13, L22, L25, L34, L37 … | Same (metal → iron block: Differs only in the modern sound set) |
| Blocks: resistance | A powered creeper's power-240 blast leaves obsidian, Cosmic Neutronium, Crystal Matrix, the Infinity Block and the Dire Crafting Table standing, and breaks the Neutron Collector (resistance 20) | Pass (after a94537b) | L64-L70 | Same |
| Compressed Crafting Table | Opens a 3x3 crafting menu (10 slots). It crafts 9 crafting tables into itself and a Double Compressed table back into 9 of itself; the results go onto the cursor and into the inventory. Closing it gives the grid back (5 sticks), and the table keeps nothing. | Pass (after 183dc43) | L71-L82 | Same |
| Double Compressed Crafting Table | Opens the same menu; crafts 9 Compressed into itself and a Compressed back into 9 crafting tables | Pass (after 183dc43) | L83-L89 | Same |
| Resources (Diamond Lattice, Crystal Matrix Ingot, Neutron Pile, Nugget, Neutronium Ingot, the three blocks, Neutronium Gear), and the table recipes | All 18 vanilla-grid recipe files craft in a crafting table in survival, by clicks, including the reverse ones (block → 9 ingots, ingot → 9 nuggets, nugget → 9 piles, triple → 9 double → 9 tables). Each result goes onto the cursor and into the inventory. | Pass | L90-L151 | Same |
| Star Fuel | Not furnace fuel: after 60 ticks with raw iron, `lit_time_remaining` is 0 and the Star Fuel is still in the fuel slot. Java registers no fuel handler for it. | Pass | L153-L154 | Same |
| Record Fragment, Star Fuel | No recipe or loot table makes either. Java (GTNH 1.100) has none for either: `ItemResource` only. | Pass (data, read by the suite) | L155 | Same |
| Singularities (11 with a compressor recipe) | At `costMultiplier = -1` (every cost 1), one block of each input makes its singularity: iron, gold, lapis, redstone and quartz from vanilla blocks; copper from `c:storage_blocks/copper` (the vanilla copper block is a member); tin, lead, silver, nickel and enderium from a member that a test data pack added to their tags | Pass | L234-L245 | Same |
| Singularities: tag members | On a plain install only `c:storage_blocks/copper` has a member (the shipped tag files); tin, lead, silver, nickel, enderium and steel have none, so their recipes and catalyst entries are idle until another mod or a data pack fills them, as in Java (`OreDictionary.getOres(...).isEmpty()`) | Pass (data; the data pack shows the recipes work once filled) | L234-L245 | Same |
| Singularities: rendering | All 12 in a chest, each in its own two-tint colours (`screens/coverage-singularities-chest.png`) | Pass (looked at) | L188-L190 | Same |
| Clay Singularity | Its rainbow tooltip line shows in game (`screens/coverage-tooltip-clay-*.png`) | Pass (looked at) | L191-L207 | (Rendering row) |
| Infinity tools: durability | The World Breaker breaks stone, the Planet Eater dirt and Nature's Ruin a log in survival. None is damaged: the stack has no damage component, and the break reply reports no durability. The World Breaker mines a hardness-50 block in 1 tick (Java's efficiency 9999). | Pass | L169-L175 | Same |
| Infinity / Skullfire attributes | Attack damage: Sword of the Cosmos 2, World Breaker 9, Planet Eater 9, Nature's Ruin 24, Skullfire Sword 8, Longbow 1 (none) | Pass (after 4ca0034) | L176-L181 | Same |
| Infinity armour: protection | Armour 6, then 22, 34 and 40 as the set goes on (Java's {6, 16, 12, 6}); 26.3 caps the attribute at 30, so it shows 30 from the leggings on. No toughness and no knockback resistance (1.7 has neither). | Pass | L182-L187 | Same (the 30 cap is the engine's) |
| Config `craftingOnly` | With it on, the five table recipes still craft. The lattice, ingot, nugget, gear and block recipes, the extreme recipes, the Mincer's food and the compressor recipes are gone, because Grinder and the Mincer return first. | Pass | L208-L231 | Same |
| Config material switches (`tin`, `lead`, `silver`, `nickel`, `enderium`, `steel`) | On, with tag members: each compressor recipe works, and the catalyst needs all six singularities and a steel block (missing the Tin Singularity or the steel block: nothing). Off (relaunched with all six false): copper still works, each of their blocks makes nothing, and the catalyst is made without them (adding a Tin Singularity: nothing). | Pass | L234-L245, L254-L257, L258-L266 | Same |
| Config `boringFood` | Off: the plain stew makes nothing, the Mincer's does. On: the plain stew and meatballs craft, and the Mincer's forms are gone. | Pass (after d4967a1) | L167-L168, L250-L253 | Same |
| Language files (en_us, de_de, ru_ru, zh_cn) | With the client switched to each language (`options-set lang`), the names `/give` reports for all 45 items match that language's file. Where the file has no name, it is the en_us one, as the game falls back (ru_ru lacks Star Fuel and Clay Singularity, as the original ru_RU.lang). No name is a raw key. | Pass | L191-L207 | Same |
| Tooltips: resource lines and the Clay Singularity line | Hovered in the inventory in each language, the catalyst's line and the clay's rainbow line show translated (`screens/coverage-tooltip-{catalyst,clay}-{en_us,de_de,ru_ru,zh_cn}.png`) | Pass (looked at) | L191-L207 | Same |
| Advancements (7) | None is granted in a new world. Each is granted on its trigger: crystal_matrix, dire_crafting and neutronium on their first 3x3 craft, collector, catalyst and infinity on their first Dire table craft, and singularity on taking an Iron Singularity from the compressor. | Pass | L2-L8, L90-L105, L156-L165, L246-L248 | Differs (see the next row) |
| Advancements: trigger | A given Infinity Catalyst grants `catalyst` too: 26.3's `inventory_changed` fires on any gain, while Java's `ItemCraftedEvent` needed a craft (or smelt) | Pass (recorded) | L166 | Differs |

## What sunrise-ctl could not reach

- Tooltip text is not in any sunrise-ctl reply (`ui` slots give the item and count only, and the narrator says nothing for a hovered slot). The tooltip rows rest on screenshots taken after hovering with `drag-at`.
- Sounds are counted by event name in `status`'s `heard`. Pitch is not reported, so Java's ×1.5 metal pitch can't be compared.
- The creative-kill advancement needs a second player (as in `tests/ingame-next.sh`), so it is not run here.
