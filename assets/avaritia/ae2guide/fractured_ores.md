---
navigation:
  title: "Fractured Ores"
  parent: index.md
  position: 120
  icon: avaritia:fractured_ore
item_ids:
- avaritia:fractured_ore
---

# Fractured Ores

<ItemImage id="fractured_ore" scale="4" />

**Off by default**, as in the original: set `fractured = true` under `[general]` in `config/avaritia.toml` (the
options are read at startup; the smelting recipes load with the option too).

With it on, an ore the [World Breaker](world_breaker.md) mines whose drop is **the ore block itself** (Ancient Debris,
a vanilla ore mined with Silk Touch, or any ore of the `c:ores` tag from another mod that drops itself) comes out as
**Fractured Ore**: five times the count, up to a stack. The item remembers its ore: it is named *Fractured* plus the
ore's name (an untagged stack, from a command, is *Unknown Fractured Ore*), and drawn tinted by the ore's colour.

Smelt or blast a Fractured Ore to get what the ore itself would give: a furnace and a blast furnace take it for each of
the nineteen vanilla ores (ancient debris, coal, copper, iron, gold, lapis, redstone, diamond, emerald, nether gold and
nether quartz, with the deepslate forms). Fractured Ore is not in the creative inventory.

Differences from the original: vanilla iron, gold and copper ores drop raw ore in this version, which the World
Breaker's four-times rule already multiplies, so those are not fractured; and the original's ore renderer is replaced
by a tint. (Not yet checked in game.)
