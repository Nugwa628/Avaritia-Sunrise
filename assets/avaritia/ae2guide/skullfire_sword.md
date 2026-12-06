---
navigation:
  title: "Skullfire Sword"
  parent: infinity_tools.md
  position: 60
  icon: avaritia:skull_sword
item_ids:
- avaritia:skull_sword
---

# Skullfire Sword

<ItemImage id="skull_sword" scale="4" />

A sword (attack damage 8) with one trick: a **skeleton killed by a player holding it drops a wither skeleton skull**
(its own skeleton skulls become wither skulls; if it had none, one is added). The skeleton list is the option
`skeletonTypes`: the exact entity ids (`minecraft:skeleton` and `minecraft:wither_skeleton` by default). Despite
its tooltip ("beheads skeletons and scorches them black") the sword has no fire effect of its own: the original had
none either.

```
.......IX
......IXI
.....IXI.
....IXI..
.B.IXI...
..BXI....
..WB.....
.W..B....
D........
```

- `I` x 10: <ItemLink id="crystal_matrix_ingot" />
- `X` x 6: <ItemLink id="minecraft:blaze_powder" />
- `B` x 4: <ItemLink id="minecraft:bone" />
- `W` x 2: `#minecraft:logs` (any item of the tag)
- `D` x 1: <ItemLink id="minecraft:nether_star" />
