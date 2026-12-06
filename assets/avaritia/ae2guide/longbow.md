---
navigation:
  title: "Longbow of the Heavens"
  parent: infinity_tools.md
  position: 50
  icon: avaritia:infinity_bow
item_ids:
- avaritia:infinity_bow
---

# Longbow of the Heavens

<ItemImage id="infinity_bow" scale="4" />

- **Hold the use button to fire**: a **heaven arrow** leaves the bow every 13 ticks for as long as you hold, with no
  arrows in your inventory. Letting go fires nothing. As with the sword, the end of a hold is noticed 8 ticks after
  the last use click.
- A heaven arrow does **60 damage** (Power adds the level plus one), never crits, can be picked up only by a creative
  player, and Flame carries over. **Punch is not applied** (the pinned engine reads knockback from the arrow's weapon,
  which these arrows do not have).
- When a heaven arrow **lodges in a block**, it rains a barrage of 35 more arrows from the sky above the spot, owned by
  the shooter. It rains once; a hit on a mob does not rain.
- The heaven arrow is a **vanilla arrow carrying a tag**, because Sunrise has no arrow template at this pin: it looks
  and picks up as a vanilla arrow. The bow itself draws three pull frames.

```
...II
..I.W
.I..W
I...W
X...W
I...W
.I..W
..I.W
...II
```

- `I` x 10: <ItemLink id="infinity_ingot" />
- `W` x 7: <ItemLink id="minecraft:white_wool" />
- `X` x 1: <ItemLink id="crystal_matrix" />
