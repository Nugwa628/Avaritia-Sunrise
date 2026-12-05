# Proposed PARITY rows from the alpha.1 in-game run

These are proposals for the coordinator to fold into `PARITY.md` (not edited here). Each row rests on one in-game run:

- Build: Sunrise Dev `814d486` (the pin in `sunrise-mod.toml`), driven through that build's `sunrise-ctl`.
- Commit: `3c3d96c` on `lane/a1-ingame-2` (the suite ran against a clean tree at that commit; `src/`, `data/` and
  `assets/` are the same as at `4522b17`, its parent, which only changes `tests/ingame.sh`).
- Log: `tests/results/ingame-3c3d96c.log`, summary line `RESULT pass=201 fail=0 skip=0`.
- How: `tests/ingame.sh` launches the game itself (`--creative --test-terrain`, a new world `AvaritiaIngame`),
  places, gives, fills the Dire Crafting Table's grid with `/data merge` and `/item replace`, clicks menu slots as a
  player does, then saves, quits and relaunches with a changed config.

Run in creative mode throughout: survival-only behaviour (mining times, tool tiers, block drops on mining) is not
covered by these rows.

| Area | Feature | Status | Notes |
|---|---|---|---|
| Assets | Every `avaritia:` texture loads (no missing-texture sprites) | Same | No `missing texture for avaritia:` line in the game log at load. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Blocks | All 9 blocks place from the player's hand | Same | cluster_opener, crystal_matrix, dire_crafting, double_craft, infinity_block, neutron_collector, neutronium_block, neutronium_compressor, triple_craft each placed with `place` and read back with `block`. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Machine front faces the player who placed it | Same | Neutron Collector, Neutronium Compressor and Matter Cluster Decompressor (`cluster_opener`), placed by a player standing south of them, read `facing=south`. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Items | All 36 items (besides the block items) exist and can be given | Same | `/give @s avaritia:<id>` succeeds and the item shows in the inventory for each of the 36. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table opens its 9x9 menu | Same | Right-click (`interact`) opens a container screen with the result at slot 0 and the 81 grid cells. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Extreme recipe set: all 18 default-config recipes craft | Same | Every file in `data/avaritia/recipe/extreme/` but `endest_pearl_without_end_stone` (18), laid out from its JSON, gives its result (with its enchantments where the result has some). Includes Ultimate Stew and Cosmic Meatballs. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: result is taken and the grid is used up | Same | For each of the 18 recipes at 2 per cell: taking the result onto the cursor leaves exactly 1 in each of its cells, touches no other cell, and the result is shown again for the second craft. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: a grid filled by clicks crafts | Same | Cosmic Meatballs: nine right-clicks put one of each ingredient in; the result shows, is taken, the grid empties and the leftovers stay in the inventory. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Extreme recipes: a recipe one cell short gives nothing | Same | Infinity Axe without its last cell: no result. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Infinity Catalyst: optional singularity entries follow config and tag members | Same | Default config: without the Copper Singularity, nothing; with a Tin Singularity added (no tin blocks), nothing; with the Copper Singularity, the catalyst. After a relaunch with `copper = false`: the catalyst without it, nothing with it. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Config | `endStone` chooses the Endest Pearl recipe | Same | `endStone = true`: the pattern without end stone gives nothing. Relaunched with `endStone = false`: that pattern gives the pearl and the end-stone one gives nothing. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Config | Material switch `copper` gates the catalyst's Copper Singularity | Same | As the catalyst row; the other six switches were not exercised in game. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: repair rule (two of one damageable item alone in the grid) | Same | Two iron pickaxes at damage 200 and 180 give one pickaxe at damage 118 = 250 − ((250−200) + (250−180) + 250·5/100) in Java int math; at 10 and 20 the sum passes the maximum and the result is undamaged (0). Taking it consumes both. Three pickaxes, or a pickaxe and a shovel, give nothing. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: crafting remainders (containers) | Same | No shipped extreme recipe takes an item with a remainder, so the run adds a test data pack to the world (`avaritia_ingame_test:milk_cake`: milk bucket + diamond block → cake, `avaritia:extreme_shapeless`) and `/reload`s. Taking the cake puts the empty bucket in the inventory's first slot (hotbar 1) and empties the milk cell; with all 36 slots full, the bucket stays in its emptied cell. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: shift-click on the result crafts repeatedly while it fits | Same | 3 per cell of the Infinity Shovel, empty inventory: three shovels land in hotbar 9, 8, 7 (right end first), the grid is used up, the result slot empties, the cursor stays empty. Cosmic Meatballs ×3 merge into one stack of 3 in hotbar 9. With only hotbar 9 and the main inventory's last slot free: two crafts (hotbar first, then main inventory from its end), one of each cell left, the result still shown. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: no free craft after a shift-click | Same | After a shift-click, a plain take of a new grid uses one of each cell; after a partial shift-click, a plain take uses the last of each cell and the result slot empties; two shift-clicks on a 2-per-cell grid make exactly two items. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: shift-click on a grid cell and in the player inventory | Same | Grid → inventory tops up the main inventory's first matching stack (60 + 10 → 64, 6 to the next empty slot), then the first empty main-inventory slot; main inventory → hotbar 1; hotbar → the main inventory's first empty slot; nothing goes into the grid (`transferStackInSlot`, ContainerExtremeCrafting.java:90-130). Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: contents drop when the block is broken | Same | A grid holding the Infinity Boots recipe at 3 per cell, broken with `/setblock … air destroy`: 3× each Infinity and Neutronium Ingot cell drops, the table drops, the boots in the result slot do not. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Machines | Dire Crafting Table: grid persists through save and relaunch | Same | 5 Neutronium Ingots, 7 Crystal Matrix Ingots and 9 Nether Stars in cells 1, 41 and 81 are there after save, quit and relaunch, in the block data and in the reopened menu. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |
| Blocks | Placed blocks and machine facing persist through save and relaunch | Same | All 9 blocks are still there after the relaunch, the three machines still facing south. Build 814d486, commit 3c3d96c, `ingame-3c3d96c.log`. |

## Not covered by this run

- Compressed and double compressed crafting tables as 3x3 crafting stations (placed only).
- Neutron Collector, Neutronium Compressor, Matter Cluster Decompressor behaviour (no block entities yet; see PARITY.md's Missing rows).
- Item behaviour (tools, armour, bow, food effects, the Gaping Void) beyond existing and being given.
- Survival-mode mining, drops on mining and the remaining six material switches, `craftingOnly`, `boringFood`.
