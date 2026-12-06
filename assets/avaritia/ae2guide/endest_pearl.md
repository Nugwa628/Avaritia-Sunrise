---
navigation:
  title: "Endest Pearl and Gaping Void"
  parent: index.md
  position: 100
  icon: avaritia:endest_pearl
item_ids:
- avaritia:endest_pearl
---

# Endest Pearl and Gaping Void

<ItemImage id="endest_pearl" scale="4" />

The <ItemLink id="endest_pearl" /> stacks to 16 and is thrown like a snowball. **It does not teleport you.** Where it
lands it makes a **Gaping Void**.

## Gaping Void

A black sphere that grows, then collapses, over **186 ticks**:

- It **pulls** every entity within 20 blocks toward its centre (a creative player who is flying is left alone),
  and **hurts** the living things inside it, creative players excepted (up to 3 damage of the out-of-world kind).
- It **breaks blocks** in its reach as it grows: option `endestGriefing` (on) for blocks, `endestTileGriefing` (on)
  for blocks with block entities (chests and the like). Each block is checked against the thrower's break
  permissions and other mods' vetoes; a void whose thrower has gone breaks nothing itself. (The original asked no one.)
- At age 186 it **collapses** in a fiery radius-6 explosion.
- Near one, the screen fades to white and to black as the original's did, and it plays the original's sound with its
  particles.

## Recipe

The Endest Pearl is a shaped recipe in the [Dire Crafting Table](dire_crafting.md): ender pearls, Neutronium Ingots
and one Nether Star, with end stone around them.

```
...EEE...
.EEPPPEE.
.EPPPPPE.
EPPPNPPPE
EPPNSNPPE
EPPPNPPPE
.EPPPPPE.
.EEPPPEE.
...EEE...
```

- `P` x 32: <ItemLink id="minecraft:ender_pearl" />
- `E` x 24: <ItemLink id="minecraft:end_stone" />
- `N` x 4: <ItemLink id="neutronium_ingot" />
- `S` x 1: <ItemLink id="minecraft:nether_star" />

With the option `endStone` off (a relaunch), it is the same pattern without the end stone:

```
.........
...PPP...
..PPPPP..
.PPPNPPP.
.PPNSNPP.
.PPPNPPP.
..PPPPP..
...PPP...
.........
```
