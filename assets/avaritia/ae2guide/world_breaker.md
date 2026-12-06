---
navigation:
  title: "World Breaker"
  parent: infinity_tools.md
  position: 10
  icon: avaritia:infinity_pickaxe
item_ids:
- avaritia:infinity_pickaxe
---

# World Breaker

<ItemImage id="infinity_pickaxe" scale="4" />

The Infinity pickaxe. It comes with Fortune X and mines at once (the speed of a 9999 tool).

**Hammer mode.** **Sneak and use** (right-click) toggles it. In hammer mode, mining a block breaks an area around it
(anything the pickaxe or a shovel can dig, plus ice, glass and glowstone: the item tag `avaritia:hammer_mineable`):

- from a **side face**: 16 wide, 16 deep and 15 high, from one block below the block you hit up to thirteen above;
- from the **top or bottom**: a 16x16x16 cube.

What the area drops comes out as **Matter Clusters** at the block mined, one per 16384 items, rather than as loose
drops. Hitting an entity in hammer mode knocks it back hard (a player in the full Infinity armour is not moved).
In hammer mode the tool mines much more slowly, and it switches its icon to the hammer.

**Bedrock.** With the option `bedrockBreaker` (on), a survival left click breaks bedrock and end portal frames, which
drop themselves; in hammer mode the area takes them too.

**Rock drops.** Drops that are not blocks (ore pieces, gems) from rock come four times over, up to a stack. With the
option `fractured` on, ores that drop themselves become [Fractured Ores](fractured_ores.md).

```
.IIIIIII.
IIIICIIII
II..N..II
....N....
....N....
....N....
....N....
....N....
....N....
```

- `I` x 19: <ItemLink id="infinity_ingot" />
- `N` x 7: <ItemLink id="neutronium_ingot" />
- `C` x 1: <ItemLink id="crystal_matrix" />
