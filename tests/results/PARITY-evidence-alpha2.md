# Proposed PARITY rows: alpha.2 (machines)

Branch `lane/alpha-2-machines`, Sunrise Dev 814d486. **No in-game run was made** (this lane does not own the
game), so nothing below is Same on in-game evidence. Rows whose logic is pure and unit-tested say so; their
in-game status stays Untested until a run confirms the glue. Copy these into PARITY.md when they are verified.

Original: GTNH Avaritia 1.100 (`8e87ad1e`): `TileEntityNeutron`, `TileEntityCompressor`, `TileMatterClusterOpener`,
`ContainerNeutron`, `ContainerCompressor`, `GUINeutron`, `GUICompressor`, `CompressorManager`, `CompressorRecipe`,
`Gregorizer`, `ItemMatterCluster`, `LudicrousEvents.clusterClustererererer`, `Config`.

| Area | Feature | Status | Notes |
|---|---|---|---|
| Neutron Collector | One Neutron Pile every 7111 ticks, stacking to 64, the count restarting even when full | Untested | Pure logic unit-tested (`collector::tests::a_pile_every_7111_ticks`, `piles_stack_to_64_and_nothing_else_grows`). Count saved as `Progress`. |
| Neutron Collector | Output slot: nothing goes in, hoppers/pipes take from every side | Untested | Container declaration unit-tested (`hoppers_take_from_every_side_and_put_nothing`). Needs a hopper under it in game. |
| Neutron Collector | Menu: slot at (80, 35), inventory from (8, 84), centred title, "Inventory" at (8, 72), `neutron_collector_gui.png` | Untested | Layout unit-tested. The Java screen has no progress bar; none is drawn. |
| Neutron Collector | Breaking drops the neutrons | Untested | Left to the container's default drops (Java scatters 10–30 per entity; 26.3's `Containers.dropContents` splits differently). |
| Neutronium Compressor | Input poured into the recipe's count each tick; a full count makes the singularity if the output has room; leftovers stay in the input | Untested | Pure state machine unit-tested (7 cases in `compressor::tests`, including start-and-finish in one tick, a full output holding the count, a second material waiting). |
| Neutronium Compressor | Progress kept across saves (`Processing`, `Progress`, `Ingredient`); progress whose recipe is gone is dropped on load | Untested | Code check against `readCustomNBT`. Needs a save/reload in game. |
| Neutronium Compressor | Hoppers: top face feeds the input (anything while idle, then only the material in progress); other faces drain the output; nothing drains through the top | Untested | Face map and `accepts` unit-tested; `can_place_item` reads a recipe table shared from the tick. |
| Neutronium Compressor | Menu: input (56, 27), output (116, 27) take-only, arrow at (79, 26) from (176, 14) growing `progress*24/target + 1`, "p / t" at (41, 49), ingredient name at (41, 60) | Untested | Layout, arrow width and the data-slot split (15-bit halves, block menus send shorts) unit-tested. Ingredient name comes from the block entity's update tag. |
| Neutronium Compressor | Shift-click from the inventory | Differs | Sunrise's default quick move sends any stack to the input slot; Java sends only stacks with a recipe there and moves others between inventory and hotbar. |
| Neutronium Compressor | Recipes: iron 7296, gold 1215, lapis 1215, redstone 7296, quartz 1215, copper/tin/lead/nickel 3648, silver 7296, enderium 608 (11) | Same (data) | `data/avaritia/recipe/compressor/*.json` from `tools/make_content.py`; material ones behind their `Config` switch and only when the `c:storage_blocks/<m>` tag has members. Recipe JSON reading unit-tested. |
| Neutronium Compressor | Clay singularity has no compressor recipe | Same | Avaritia 1.100 adds none (only GTNH's pack scripts do); `Config.ultimateBalance` ("Clay") is read but never used in Java, so it is not ported. |
| Neutronium Compressor | Cost balance (`Gregorizer.balanceCost`): `(cost + max(Cost Modifier, 0)) * max(1 + Cost Multiplier, 0)` | Differs | GTNH set the base multiplier to 0, which makes every recipe cost 0 (a free singularity per tick) outside the pack; the port keeps upstream's base of 1 and floors the cost at 1. Options `costModifier`/`costMultiplier` in `[balance]`. Unit-tested (`config::tests::compressor_costs_follow_the_balance_options`). |
| Neutronium Compressor | Breaking drops input and output; progress is lost | Untested | Container default drops, as `breakBlock`. |
| Matter Cluster | Contents in `minecraft:custom_data` under Java's names (`clusteritems` / `items` / `item` / `count` / `total`) | Untested | Read/write round trip unit-tested. Item stacks inside are 26.3 stack NBT. |
| Matter Cluster | Picking one up pours it into clusters in the main inventory (slots 0–35, in order), up to 16384, once the pickup delay is over; a full one is not merged; an emptied one goes | Untested | `merge` unit-tested (fills to capacity, small donor used up, full clusters refuse). Hook: `item_picked_up` with `pickup_delay == 0`, writes in one transaction. |
| Matter Cluster | Right click spills the contents; tooltip (counter, contents on shift); `.full` / `.veryfull` names; cosmic icon | Missing | Not in this lane (clusters come from the tools, a later alpha). |
| Cluster Opener | Takes one Matter Cluster (any side, menu slot only clusters, limit 1); each tick with the output empty, the first kind comes out | Untested | `take_first` unit-tested. |
| Cluster Opener | Output size | Differs | Java puts a kind's whole count in the output as one oversized stack; 26.3 slots refuse counts above the maximum, so a stack at a time comes out and the rest stays in the cluster. |
| Cluster Opener | Output reachable by hoppers | Differs | Java exposes the output only through GTNHLib's `ItemSource` (GT/AE), and vanilla hoppers could pull clusters back out of the input. 26.3 has one `ITEMS` capability: every side drains the output, none drains the input. |
| Cluster Opener | Fluid drops become fluid (AE2 Fluid Crafting) | Missing | No 26.3 counterpart. |
| Cluster Opener | Menu: ModularUI panel 178×152, slots at (63, 38) and (99, 38), cluster slot background | Untested | Positions derived from ModularUI's layout; drawn as a vanilla panel, not ModularUI's theme. |
| Cluster Opener | Breaking drops the cluster and the output | Differs | Java wraps the output back into a cluster; here the output (never oversized) drops as is. |
| Machines | Front faces the placer; using the block opens its menu | Untested | Facing unit-tested since alpha.1; opening shares the Dire table's `open`. |
| Config | `Gotta Go Fast` is the Infinity Boots' speed, not the machines' | Same | alpha.1's comment said otherwise; corrected. |

## What needs a check in game

1. A collector fills its slot over 7111 ticks (`/tick rate` or `/tick sprint`), a hopper below empties it.
2. A compressor with 64 iron blocks shows `64 / 7296`, the arrow, and "Block of Iron"; the count survives a save and
   reload; a hopper on top feeds it, one below drains singularities, one above cannot drain.
3. With `costModifier`/`costMultiplier` set, the target in the screen changes after a restart.
4. A cluster (made with `/give` and custom data) dropped and picked up merges into one in the inventory; an opener
   empties it a stack at a time into a hopper.
5. Shift-click in each menu; breaking each machine drops its contents.
