---
navigation:
  title: "Neutron Collector"
  parent: index.md
  position: 30
  icon: avaritia:neutron_collector
item_ids:
- avaritia:neutron_collector
---

# Neutron Collector

<BlockImage id="neutron_collector" scale="4" />

Every **7111 ticks** it makes one <ItemLink id="neutron_pile" />, in its single slot. It works only while its chunk is
loaded (the advancement says "get ready to chunkload"). The count is saved with the block and restarts after each pile.

- Piles stack to 64. A full slot does not stop the count: it restarts and the pile is lost.
- **Nothing can be put in.** Hoppers and pipes take from it on every side.
- Breaking it drops what is in the slot. It faces the player who placed it.

Made in the Dire Crafting Table:

```
IIQQQQQII
I.QQQQQ.I
I..RRR..I
X.RRRRR.X
I.RRXRR.I
X.RRRRR.X
I..RRR..I
I.......I
IIIXIXIII
```

- `I` x 21: <ItemLink id="minecraft:iron_block" />
- `R` x 20: <ItemLink id="minecraft:redstone_block" />
- `Q` x 10: <ItemLink id="minecraft:quartz_block" />
- `X` x 7: <ItemLink id="crystal_matrix_ingot" />
