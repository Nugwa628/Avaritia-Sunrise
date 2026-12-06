---
navigation:
  title: "Matter Cluster and Decompressor"
  parent: index.md
  position: 110
  icon: avaritia:matter_cluster
item_ids:
- avaritia:matter_cluster
- avaritia:cluster_opener
---

# Matter Cluster and Decompressor

<Row>
  <ItemImage id="matter_cluster" scale="3" />
  <BlockImage id="cluster_opener" scale="3" />
</Row>

## Matter Cluster

Holds up to **16384 items** (64 stacks of 256) of any kinds. Clusters are what the [Infinity
tools](infinity_tools.md)' area breaks drop instead of loose items: one cluster per 16384 items.

- **Merging**: picking up a cluster pours what fits into the clusters already in your main inventory (in slot order,
  up to 16384); a cluster poured out is gone. A full one is not merged into.
- **Right-click** spills the contents as dropped stacks and the cluster is gone.
- The **tooltip** shows the count and its capacity; hold **Shift** for the contents. The name changes with the
  total: Matter Cluster, **Critical** (exactly 16384) and **Super-Critical** (more).

## Matter Cluster Decompressor

<BlockImage id="cluster_opener" scale="4" />

For a cluster too big to spill by hand. Put **one cluster** in its input; it puts one stack of the first kind in the
output slot (take only) each time the output is empty, and the cluster keeps the rest until it is used up.

- Where the original handed out a kind's whole count at once, the port puts out **one stack at a time**, by the
  item's own stack limit; nothing is lost.
- **Every side** feeds it a cluster and **every side** drains the output (one capability: a hopper can't pull a
  cluster back out).
- Kinds whose item no longer exists are dropped. Breaking it drops the input and the output as they are (the
  original wrapped the output back into a cluster). The original's fluid drops (AE2 Fluid Crafting) have no
  counterpart.

```
BBBIBIBBB
I.......I
E...X...E
IIIIXIIII
E...X...E
I.......I
E.IXXXI.E
I.I...I.I
BBBHHHBBB
```

- `I` x 20: <ItemLink id="minecraft:iron_ingot" />
- `B` x 13: <ItemLink id="minecraft:iron_block" />
- `E` x 6: <ItemLink id="minecraft:emerald_block" />
- `X` x 6: <ItemLink id="crystal_matrix_ingot" />
- `H` x 3: <ItemLink id="minecraft:hopper" />
