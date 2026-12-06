---
navigation:
  title: "Neutronium Compressor"
  parent: index.md
  position: 40
  icon: avaritia:neutronium_compressor
item_ids:
- avaritia:neutronium_compressor
---

# Neutronium Compressor

<BlockImage id="neutronium_compressor" scale="4" />

It turns a large pile of one kind of block into one [singularity](singularities.md).

- **Slot 1 is the input**, slot 2 the output (take only). Put blocks in, by hand or from a **hopper above**. Every
  tick what is in the input is poured into the count, up to the recipe's cost. When the count is full, one singularity
  appears in the output, if it fits. Leftover blocks stay counted for the next.
- **One material at a time**: while a singularity is in progress, only its block goes in, and another waits in the input.
  The next one does not start while the output holds something else.
- **Hoppers** put into the input from the top only, and take the output from every other side (never through the
  top). The progress is saved with the block (and kept across a relaunch).
- The screen shows the count, the target and the progress arrow.
- Breaking it drops the input and output; the progress is lost. Shift-click from your inventory sends any stack to the
  input (the original sent only stacks that have a recipe: a recorded difference).

## What each singularity costs

The cost is the number of *blocks* the input must receive.

| Singularity | Blocks | Input | Material option |
|---|---|---|---|
| <ItemLink id="iron_singularity" /> | 400 | <ItemLink id="minecraft:iron_block" /> |  |
| <ItemLink id="gold_singularity" /> | 200 | <ItemLink id="minecraft:gold_block" /> |  |
| <ItemLink id="lapis_singularity" /> | 400 | <ItemLink id="minecraft:lapis_block" /> |  |
| <ItemLink id="redstone_singularity" /> | 500 | <ItemLink id="minecraft:redstone_block" /> |  |
| <ItemLink id="quartz_singularity" /> | 300 | <ItemLink id="minecraft:quartz_block" /> |  |
| <ItemLink id="copper_singularity" /> | 400 | `#c:storage_blocks/copper` (any item of the tag) | `copper` |
| <ItemLink id="tin_singularity" /> | 400 | `#c:storage_blocks/tin` (any item of the tag) | `tin` |
| <ItemLink id="lead_singularity" /> | 300 | `#c:storage_blocks/lead` (any item of the tag) | `lead` |
| <ItemLink id="silver_singularity" /> | 300 | `#c:storage_blocks/silver` (any item of the tag) | `silver` |
| <ItemLink id="nickel_singularity" /> | 400 | `#c:storage_blocks/nickel` (any item of the tag) | `nickel` |
| <ItemLink id="enderium_singularity" /> | 608 | `#c:storage_blocks/enderium` (any item of the tag) | `enderium` |

The Clay Singularity has no recipe, as in the original (see [the singularities](singularities.md)).

**Cost balance.** The original's Gregorizer set the cost multiplier to 0 outside GT:NH, which made every recipe cost
nothing and a singularity every tick. The port keeps the multiplier at 1 and floors a cost at 1: the cost is
`(cost + max(costModifier, 0)) * max(1 + costMultiplier, 0)`, at least 1, with `costModifier` and `costMultiplier`
under `[balance]` in the options. The default (0 and 0) is the cost in the table, standalone Avaritia's own counts.
`costMultiplier = 2` triples every cost (iron 1200); `costMultiplier = 17` multiplies by 18, which puts iron (7200)
and redstone (9000) near the GT:NH fork's counts. For the fork's exact counts, the mod's repository has an optional
data pack, `extras/datapacks/gtnh-costs` (GT:NH: iron and redstone 7296, gold, lapis and quartz 1215, copper, tin,
lead and nickel 3648, silver 7296).

<RecipeFor id="iron_singularity" />

Made in the Dire Crafting Table:

```
IIIHHHIII
X.N...N.X
I.N...N.I
X.N...N.X
RNN.O.NNR
X.N...N.X
I.N...N.I
X.N...N.X
IIIXIXIII
```

- `I` x 17: <ItemLink id="minecraft:iron_block" />
- `N` x 16: <ItemLink id="neutronium_ingot" />
- `X` x 10: <ItemLink id="crystal_matrix_ingot" />
- `H` x 3: <ItemLink id="minecraft:hopper" />
- `R` x 2: <ItemLink id="minecraft:redstone_block" />
- `O` x 1: <ItemLink id="neutronium_block" />
