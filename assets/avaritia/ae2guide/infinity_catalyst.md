---
navigation:
  title: "Infinity Catalyst and Ingot"
  parent: index.md
  position: 60
  icon: avaritia:infinity_catalyst
item_ids:
- avaritia:infinity_catalyst
- avaritia:infinity_ingot
- avaritia:infinity_block
---

# Infinity Catalyst and Infinity Ingot

<Row>
  <ItemImage id="infinity_catalyst" scale="3" />
  <ItemImage id="infinity_ingot" scale="3" />
  <BlockImage id="infinity_block" scale="3" />
</Row>

## Infinity Catalyst

A **shapeless** recipe in the [Dire Crafting Table](dire_crafting.md), one of each:

- <ItemLink id="minecraft:emerald_block" />
- the Iron, Golden, Lapis, Redstone and Nether Quartz Singularities
- <ItemLink id="ultimate_stew" />, <ItemLink id="cosmic_meatballs" /> and <ItemLink id="endest_pearl" />
- a <ItemLink id="record_fragment" /> (from a music disc; see [Getting started](getting_started.md))

and these **optional** entries, each required only when its option is on *and* its tag has members:

- the Copper, Tin, Leaden, Silver, Nickel and Enderium Singularities (`copper`, `tin`, `lead`, `silver`, `nickel`,
  `enderium`; tag `c:storage_blocks/<material>`)
- a steel block (`c:storage_blocks/steel`, option `steel`)
- a Tartarite ingot (`c:ingots/tartarite`, option `metallurgy`), a compressed iron block
  (`c:storage_blocks/compressed_iron`, option `numanuma`) and a dark steel block
  (`c:storage_blocks/dark_steel`, option `darksteel`)

On a plain install that is the ten fixed entries and the Copper Singularity; see
[the singularities](singularities.md). The recipe is gone with `craftingOnly`.

## Infinity Ingot

11 Infinity Catalysts, 10 Crystal Matrix Ingots and 24 Neutronium Ingots in a 9x5 pattern (shaped, in the
Dire table):

```
NNNNNNNNN
NCXXCXXCN
NXCCXCCXN
NCXXCXXCN
NNNNNNNNN
```

- `N` x 24: <ItemLink id="neutronium_ingot" />
- `X` x 11: <ItemLink id="infinity_catalyst" />
- `C` x 10: <ItemLink id="crystal_matrix_ingot" />

Nine ingots make an Infinity Block, and it makes nine back.

<Recipe id="infinity_block" />

<Recipe id="infinity_ingot_from_block" />

**Immortal drops.** The Infinity Catalyst, the Infinity Ingot, the four Infinity tools (World Breaker, Planet Eater,
Nature's Ruin, Sword of the Cosmos) and the four armour pieces survive fire and lava as dropped items and never
despawn. (The original also killed them only in the void; the port resists fire and lava only, a recorded
difference.)
