---
navigation:
  title: "The Dire Crafting Table"
  parent: index.md
  position: 20
  icon: avaritia:dire_crafting
item_ids:
- avaritia:dire_crafting
- avaritia:double_craft
- avaritia:triple_craft
---

# The Dire Crafting Table

<BlockImage id="dire_crafting" scale="4" />

A crafting table with a **9x9 grid**: 81 cells and the result on the right. Right-click it to open it. Its recipes are
the *extreme* recipes, shaped or shapeless:

- **Shaped**: the pattern can sit anywhere in the grid and may be mirrored; anything else in the grid, or an extra
  stack, and nothing is made.
- **Shapeless**: each ingredient once, any cells.
- Some entries are **optional**: they are needed only when something is a member of their tag (see the
  [Infinity Catalyst](infinity_catalyst.md)).

Taking the result uses one of each cell. In the original's manner:

- **Two of one damageable item, alone in the grid, repair each other** into one, adding what is left in each and a
  further 5% of the maximum (capped at the item's full durability).
- A **container** (a bucket, a bottle) goes into your inventory, not back in its cell. With a full inventory it stays
  in its emptied cell.
- **Shift-click on the result** crafts again while the result fits, filling your hotbar from the right. With the
  inventory too full for the whole result it crafts nothing (the original lost the overflow; the port never
  destroys items, a recorded difference).
- Shift-click on a grid cell or in your inventory moves the stack as the original's table did; nothing goes into the
  grid by shift-click.
- **Breaking the table drops its grid** but not the result. The grid is saved with the world.

Its recipes, and the config options that choose them (`craftingOnly` leaves only the lattice, the Crystal Matrix
Ingot, the compressed tables' and the Dire table's own; `endStone` picks the Endest Pearl's; the materials decide the catalyst's), are the pages of the things
they make. The ones listed here need the table:

| Recipe | Page |
|---|---|
| <ItemLink id="neutron_collector" /> | [Neutron Collector](neutron_collector.md) |
| <ItemLink id="neutronium_compressor" /> | [Neutronium Compressor](compressor.md) |
| <ItemLink id="cluster_opener" /> | [Matter Cluster](matter_cluster.md) |
| <ItemLink id="infinity_catalyst" /> and <ItemLink id="infinity_ingot" /> | [Infinity Catalyst](infinity_catalyst.md) |
| <ItemLink id="ultimate_stew" />, <ItemLink id="cosmic_meatballs" /> | [Food](food.md) |
| <ItemLink id="endest_pearl" /> | [Endest Pearl](endest_pearl.md) |
| the five tools, the Skullfire Sword | [Infinity tools](infinity_tools.md) |
| the four armour pieces | [Infinity armour](infinity_armor.md) |

Sunrise's built-in JEI, which Avaritia turns on, lists the recipes as the categories Xtreme Crafting, Xtreme
Shapeless and Neutronium Compressor, and the table and the compressor are the workstations that open them. With a
Dire Crafting Table open, the "+" on an Xtreme card moves the recipe's items from your inventory into the grid.

## The compressed tables

The <ItemLink id="double_craft" /> and <ItemLink id="triple_craft" /> are ordinary 3x3 crafting tables made from
crafting tables. Closing their menu gives the grid back to you.
