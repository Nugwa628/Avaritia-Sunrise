"""Writes Avaritia's W guide (GuideME's page format) into assets/avaritia/ae2guide.

    python3 tools/make_guide.py            writes the guide
    python3 tools/make_guide.py --check    writes nothing; fails if the committed files differ

tools/make_content.py imports `generate_files` and writes the same files (so its own --check covers the guide and
a rewrite of assets/ keeps it). The pages are English; GuideME reads translations from `_<lang>/<same path>`, none
is shipped yet.

The guide is files only: GuideME (the optional `guideme` dependency in sunrise-mod.toml) reads
`assets/<namespace>/ae2guide/` itself. W over an Avaritia item in a container screen opens its page; `/guideme
avaritia` opens the start page. Nothing in Cargo.toml, no Rust.

The recipes quoted on the pages (the extreme grids, the compressor's counts) come from the tables in
make_content.py, so a page cannot disagree with the data. The behaviour quoted is what src/ does, and the rows of
PARITY.md for the places where the port differs from the original.
"""

import json
import os
import sys

ID = "avaritia"
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GUIDE = f"assets/{ID}/ae2guide"

# Every item the guide has a page for (W over it opens that page), by page. Block items share their block's id.
SINGULARITY_NAMES = {
    "iron": "Iron", "gold": "Golden", "lapis": "Lapis", "redstone": "Redstone", "quartz": "Nether Quartz",
    "copper": "Copper", "tin": "Tin", "lead": "Leaden", "silver": "Silver", "nickel": "Nickel",
    "enderium": "Enderium", "clay": "Clay",
}


def link(item):
    """`<ItemLink>` of one id: Avaritia's own without a namespace, others with theirs."""
    return f'<ItemLink id="{item}" />'


def ing(x):
    """An ingredient as a legend line: an item link, or a tag in code."""
    if x.startswith("#"):
        return f"`{x}` (any item of the tag)"
    return link(x[len(ID) + 1:] if x.startswith(f"{ID}:") else x)


def grid(extreme, name, key_order=None):
    """A recipe's 9x9 pattern in a code block (`.` for an empty cell), its legend with counts, and the total."""
    pattern, key = extreme[name]
    rows = [r.replace(" ", ".") for r in pattern]
    counts = {k: sum(r.count(k) for r in pattern) for k in key}
    lines = ["```", *rows, "```", ""]
    for k in sorted(key, key=lambda c: (-counts[c], c)):
        lines.append(f"- `{k}` x {counts[k]}: {ing(key[k])}")
    return "\n".join(lines) + "\n"


def counts(extreme, name):
    """How many cells of a shaped recipe each ingredient takes, by ingredient id."""
    pattern, key = extreme[name]
    return {key[k]: sum(r.count(k) for r in pattern) for k in key}


def make_pages(extreme, compressor):
    pages = []  # (file, title, parent, position, icon, items, body)

    def page(f, title, parent, position, icon, items, body):
        pages.append((f, title, parent, position, icon, list(items), body.strip() + "\n"))

    singularities = [f"{ID}:{s}_singularity" for s in SINGULARITY_NAMES]

    # ------------------------------------------------------------------------------------------------ start
    page("index.md", "Avaritia", None, 0, f"{ID}:infinity_catalyst", [], f"""
# Avaritia

End-game crafting: a 9x9 crafting table, neutronium, singularities, the Infinity Catalyst and the gear that comes of
it. This is a Sunrise port of GT: New Horizons' Avaritia 1.100 (SpitefulFox and TTFTCUTS, MIT). It is an alpha: where
the port does something differently from the original, the page says so.

<GameScene zoom="4" interactive={{true}}>
  <ImportStructure src="scenes/blocks.snbt" />
</GameScene>

Hold the mouse over any Avaritia item in a container screen and press **W** to open its page.

- [Getting started](getting_started.md): from a diamond to the first Neutronium Ingot
- [The Dire Crafting Table](dire_crafting.md): the 9x9 table, and what its recipes are
- [Neutron Collector](neutron_collector.md): where neutronium comes from
- [Neutronium Compressor](compressor.md) and [the twelve singularities](singularities.md)
- [Infinity Catalyst and Infinity Ingot](infinity_catalyst.md)
- [Ultimate Stew and Cosmic Meatballs](food.md)
- [Infinity tools](infinity_tools.md) and [Infinity armour](infinity_armor.md)
- [Endest Pearl and Gaping Void](endest_pearl.md)
- [Matter Cluster and Decompressor](matter_cluster.md)
- [Fractured Ores](fractured_ores.md) (off by default)
- [Options](config.md): `config/avaritia.toml`

<SubPages />
""")

    page("getting_started.md", "Getting started", "index.md", 10, f"{ID}:neutronium_ingot",
         [f"{ID}:diamond_lattice", f"{ID}:crystal_matrix_ingot", f"{ID}:crystal_matrix", f"{ID}:neutron_pile",
          f"{ID}:neutron_nugget", f"{ID}:neutronium_ingot", f"{ID}:neutronium_block", f"{ID}:neutronium_gear",
          f"{ID}:record_fragment", f"{ID}:starfuel"], """
# Getting started

Everything here needs a **Dire Crafting Table**, and that needs a Crystal Matrix. The order:

## 1. Diamond Lattice

Five diamonds in an X, in a crafting table.

<Recipe id="diamond_lattice" />

## 2. Crystal Matrix Ingot

Two columns of lattice with a Nether Star between them (four lattices and two Nether Stars a craft). Nine ingots make a
**Crystal Matrix** block, and it makes nine back.

<Recipe id="crystal_matrix_ingot" />

## 3. Compressed Crafting Tables

Nine crafting tables make a **Compressed Crafting Table**; nine of those a **Double Compressed Crafting Table**. Both
open a 3x3 crafting menu, and a shaped craft of either gives back nine of the table below it.

<Recipe id="double_craft" />

<Recipe id="triple_craft" />

## 4. Dire Crafting Table

A Double Compressed Crafting Table inside a ring of eight Crystal Matrix Ingots. See
[the Dire Crafting Table](dire_crafting.md).

<Recipe id="dire_crafting" />

## 5. Neutronium

Craft a **Neutron Collector** in the Dire table ([how it works](neutron_collector.md)). It makes a **Pile of Cosmic
Neutrons** now and then. Nine piles make a **Cosmic Neutronium Nugget**, nine nuggets an **Ingot**, nine ingots a
**Block**, and each steps back down the same way.

<Recipe id="neutron_nugget" />

<Recipe id="neutronium_ingot" />

<Recipe id="neutronium_block" />

A **Neutronium Gear** is four Neutronium Ingots around a stick, in a plain crafting table.

<Recipe id="neutronium_gear" />

From there:

- make singularities with the [Neutronium Compressor](compressor.md), also made in the Dire table;
- the [Infinity Catalyst](infinity_catalyst.md) takes the Ultimate Stew, Cosmic Meatballs, the Endest Pearl and
  singularities, and the Infinity Ingot (made from catalysts) is what the Infinity tools and armour are made of.

A **Record Fragment** comes from smashing a music disc: any disc (the `avaritia:music_discs` tag, every vanilla disc;
a data pack can add others) in a crafting table makes eight. The Infinity Catalyst takes one.

<Recipe id="record_fragment" />

**Star Fuel** exists for packs, but nothing in the port makes or burns it (standalone Avaritia had its recipe
commented out). The Neutronium Gear above is optional content too: no standard recipe needs it.

The Dire Crafting Table, the Crystal Matrix, the Neutronium and Infinity Blocks and the three machines need a pickaxe
of harvest level 3 (diamond or better) to drop themselves; an iron pickaxe breaks them and drops nothing. The two
compressed crafting tables need no tool, as with wood. The Neutronium Block, the Infinity Block, the Crystal Matrix
and the Dire Crafting Table withstand explosions as obsidian does.
""")

    # ------------------------------------------------------------------------------------------------ Dire table
    page("dire_crafting.md", "The Dire Crafting Table", "index.md", 20, f"{ID}:dire_crafting",
         [f"{ID}:dire_crafting", f"{ID}:double_craft", f"{ID}:triple_craft"], """
# The Dire Crafting Table

<BlockImage id="dire_crafting" scale="4" />

A crafting table with a **9x9 grid**: 81 cells and the result on the right. Right-click it to open it. Its recipes are
the *extreme* recipes, shaped or shapeless:

- **Shaped**: the pattern can sit anywhere in the grid and may be mirrored; anything else in the grid, or an extra
  stack, and nothing is made.
- **Shapeless**: each ingredient once, any cells.
- Some entries are **optional**: they are needed only when something is a member of their tag (see the
  [Infinity Catalyst](infinity_catalyst.md)).

Taking the result uses one of each cell. In the original's manner:

- **Two of one damageable item, alone in the grid, repair each other** into one, adding what is left in each and a
  further 5% of the maximum (capped at the item's full durability).
- A **container** (a bucket, a bottle) goes into your inventory, not back in its cell. With a full inventory it stays
  in its emptied cell.
- **Shift-click on the result** crafts again while the result fits, filling your hotbar from the right. With the
  inventory too full for the whole result it crafts nothing (the original lost the overflow; the port never
  destroys items, a recorded difference).
- Shift-click on a grid cell or in your inventory moves the stack as the original's table did; nothing goes into the
  grid by shift-click.
- **Breaking the table drops its grid** but not the result. The grid is saved with the world.

Its recipes, and the config options that choose them (`craftingOnly` leaves only the lattice, the Crystal Matrix
Ingot, the compressed tables' and the Dire table's own; `endStone` picks the Endest Pearl's; the materials decide the catalyst's), are the pages of the things
they make. The ones listed here need the table:

| Recipe | Page |
|---|---|
| <ItemLink id="neutron_collector" /> | [Neutron Collector](neutron_collector.md) |
| <ItemLink id="neutronium_compressor" /> | [Neutronium Compressor](compressor.md) |
| <ItemLink id="cluster_opener" /> | [Matter Cluster](matter_cluster.md) |
| <ItemLink id="infinity_catalyst" /> and <ItemLink id="infinity_ingot" /> | [Infinity Catalyst](infinity_catalyst.md) |
| <ItemLink id="ultimate_stew" />, <ItemLink id="cosmic_meatballs" /> | [Food](food.md) |
| <ItemLink id="endest_pearl" /> | [Endest Pearl](endest_pearl.md) |
| the five tools, the Skullfire Sword | [Infinity tools](infinity_tools.md) |
| the four armour pieces | [Infinity armour](infinity_armor.md) |

Sunrise's built-in JEI, which Avaritia turns on, lists the recipes as the categories Xtreme Crafting, Xtreme
Shapeless and Neutronium Compressor, and the table and the compressor are the workstations that open them. With a
Dire Crafting Table open, the "+" on an Xtreme card moves the recipe's items from your inventory into the grid.

## The compressed tables

The <ItemLink id="double_craft" /> and <ItemLink id="triple_craft" /> are ordinary 3x3 crafting tables made from
crafting tables. Closing their menu gives the grid back to you.
""")

    # ------------------------------------------------------------------------------------------------ Collector
    page("neutron_collector.md", "Neutron Collector", "index.md", 30, f"{ID}:neutron_collector",
         [f"{ID}:neutron_collector"], f"""
# Neutron Collector

<BlockImage id="neutron_collector" scale="4" />

Every **7111 ticks** it makes one <ItemLink id="neutron_pile" />, in its single slot. It works only while its chunk is
loaded (the advancement says "get ready to chunkload"). The count is saved with the block and restarts after each pile.

- Piles stack to 64. A full slot does not stop the count: it restarts and the pile is lost.
- **Nothing can be put in.** Hoppers and pipes take from it on every side.
- Breaking it drops what is in the slot. It faces the player who placed it.

Made in the Dire Crafting Table:

{grid(extreme, "neutron_collector")}
""")

    # ------------------------------------------------------------------------------------------------ Compressor
    rows = []
    for s, count, ingredient, option in compressor:
        item = f"{s}_singularity"
        rows.append(f"| <ItemLink id=\"{item}\" /> | {count} | {ing(ingredient)} | {'`' + option + '`' if option else ''} |")
    page("compressor.md", "Neutronium Compressor", "index.md", 40, f"{ID}:neutronium_compressor",
         [f"{ID}:neutronium_compressor"], f"""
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
{chr(10).join(rows)}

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

{grid(extreme, "neutronium_compressor")}
""")

    # ------------------------------------------------------------------------------------------------ Singularities
    srows = "\n".join(
        f"| <ItemLink id=\"{s}_singularity\" /> | {SINGULARITY_NAMES[s]} |" for s in SINGULARITY_NAMES)
    page("singularities.md", "Singularities", "index.md", 50, f"{ID}:iron_singularity", singularities, f"""
# The twelve singularities

Iron, Golden, Lapis, Redstone, Nether Quartz, Copper, Tin, Leaden, Silver, Nickel, Enderium and Clay.
A singularity is a compressed block of one material, made by the [Neutronium Compressor](compressor.md) from
hundreds of that material's blocks. Each is drawn in two tints; the Clay Singularity's tooltip is in rainbow text.

<Row>
  <ItemImage id="iron_singularity" scale="2" />
  <ItemImage id="gold_singularity" scale="2" />
  <ItemImage id="lapis_singularity" scale="2" />
  <ItemImage id="redstone_singularity" scale="2" />
  <ItemImage id="quartz_singularity" scale="2" />
  <ItemImage id="copper_singularity" scale="2" />
</Row>
<Row>
  <ItemImage id="tin_singularity" scale="2" />
  <ItemImage id="lead_singularity" scale="2" />
  <ItemImage id="silver_singularity" scale="2" />
  <ItemImage id="nickel_singularity" scale="2" />
  <ItemImage id="enderium_singularity" scale="2" />
  <ItemImage id="clay_singularity" scale="2" />
</Row>

| Singularity | Name |
|---|---|
{srows}

## Singularities with no source item on a plain install

Avaritia's recipes take other mods' metal blocks. As in the other Sunrise ports they became `c:` tags, and a tag
works only where something is a member of it. On a plain Sunrise install:

| Singularity | Input | Source on plain Sunrise |
|---|---|---|
| Iron, Golden, Lapis, Redstone, Nether Quartz | the vanilla block | yes |
| Copper | `c:storage_blocks/copper` | yes (the vanilla copper block) |
| Tin | `c:storage_blocks/tin` | **none** |
| Leaden | `c:storage_blocks/lead` | **none** |
| Silver | `c:storage_blocks/silver` | **none** |
| Nickel | `c:storage_blocks/nickel` | **none** |
| Enderium | `c:storage_blocks/enderium` | **none** |
| Clay | | no recipe in the original either |

The catalyst takes each material's singularity only when its tag has members, so on a plain install it needs the
five vanilla singularities and the Copper Singularity. The recipes for the others work as soon as another mod or a
data pack adds a block to the tag. Steel, dark steel and compressed iron (the catalyst's other optional entries) have
empty tags too. The original's GregTech recipes wait for a GregTech port; GT:NH's own extreme recipes (added by its
core mod) are not Avaritia's and are not included.

The material options (`copper`, `tin`, `silver`, `lead`, `steel`, `nickel`, `enderium`) switch a material's
compressor recipe and its catalyst entry off even where the tag has members; see [Options](config.md).
""")

    # ------------------------------------------------------------------------------------------------ Catalyst
    ic = counts(extreme, "infinity_ingot")
    page("infinity_catalyst.md", "Infinity Catalyst and Ingot", "index.md", 60, f"{ID}:infinity_catalyst",
         [f"{ID}:infinity_catalyst", f"{ID}:infinity_ingot", f"{ID}:infinity_block"], f"""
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

{ic[f"{ID}:infinity_catalyst"]} Infinity Catalysts, {ic[f"{ID}:crystal_matrix_ingot"]} Crystal Matrix Ingots and {ic[f"{ID}:neutronium_ingot"]} Neutronium Ingots in a 9x5 pattern (shaped, in the
Dire table):

{grid(extreme, "infinity_ingot")}
Nine ingots make an Infinity Block, and it makes nine back.

<Recipe id="infinity_block" />

<Recipe id="infinity_ingot_from_block" />

**Immortal drops.** The Infinity Catalyst, the Infinity Ingot, the four Infinity tools (World Breaker, Planet Eater,
Nature's Ruin, Sword of the Cosmos) and the four armour pieces survive fire and lava as dropped items and never
despawn. (The original also killed them only in the void; the port resists fire and lava only, a recorded
difference.)
""")

    # ------------------------------------------------------------------------------------------------ Food
    page("food.md", "Ultimate Stew and Cosmic Meatballs", "index.md", 70, f"{ID}:ultimate_stew",
         [f"{ID}:ultimate_stew", f"{ID}:cosmic_meatballs"], """
# Ultimate Stew and Cosmic Meatballs

<Row>
  <ItemImage id="ultimate_stew" scale="3" />
  <ItemImage id="cosmic_meatballs" scale="3" />
</Row>

Two foods, and two of the Infinity Catalyst's inputs. Each restores 20 hunger, with the original's saturation, and
takes 1.6 seconds to eat:

- <ItemLink id="ultimate_stew" />: Regeneration II for 15 seconds.
- <ItemLink id="cosmic_meatballs" />: Strength II for 15 seconds.

Both are shapeless recipes in the [Dire Crafting Table](dire_crafting.md):

- **Stew**: a Pile of Cosmic Neutrons, wheat, a carrot, a potato, an apple, a melon slice, a pumpkin, a cactus, a
  red mushroom and a brown mushroom (the crop tags, so other mods' crops count).
- **Meatballs**: a Pile of Cosmic Neutrons, two of each of beef, chicken, porkchop and cod.

With the option `boringFood` the recipes are the plain forms: the same foods without the Pile of Cosmic Neutrons.
""")

    # ------------------------------------------------------------------------------------------------ Tools
    page("infinity_tools.md", "Infinity tools", "index.md", 80, f"{ID}:infinity_pickaxe", [], f"""
# Infinity tools

<Row>
  <ItemImage id="infinity_pickaxe" scale="3" />
  <ItemImage id="infinity_shovel" scale="3" />
  <ItemImage id="infinity_axe" scale="3" />
  <ItemImage id="infinity_sword" scale="3" />
  <ItemImage id="infinity_bow" scale="3" />
  <ItemImage id="skull_sword" scale="3" />
</Row>

All six are made in the [Dire Crafting Table](dire_crafting.md). The five Infinity tools never wear out (the
Skullfire Sword, a diamond-sword template, does). Their attack damage is the original's (1.7.10's): Sword of the Cosmos 2, World Breaker 9, Planet
Eater 9, Nature's Ruin 24, Skullfire Sword 8.

- [World Breaker](world_breaker.md): the pickaxe, with a hammer mode
- [Planet Eater](planet_eater.md): the shovel, with a destroyer mode
- [Nature's Ruin](natures_ruin.md): the axe, which fells trees and clears plants
- [Sword of the Cosmos](sword_of_the_cosmos.md)
- [Longbow of the Heavens](longbow.md)
- [Skullfire Sword](skullfire_sword.md)

The pickaxe, shovel and axe turn what an **area break** drops into [Matter Clusters](matter_cluster.md). Other mods'
protection is respected: every block an area break, a felling or the axe's grass-to-dirt swap takes asks the player's
break checks and other mods' vetoes first (the original did not ask). Spawn protection is checked for these breaks too.
""")

    page("world_breaker.md", "World Breaker", "infinity_tools.md", 10, f"{ID}:infinity_pickaxe",
         [f"{ID}:infinity_pickaxe"], f"""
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

{grid(extreme, "infinity_pickaxe")}
""")

    page("planet_eater.md", "Planet Eater", "infinity_tools.md", 20, f"{ID}:infinity_shovel",
         [f"{ID}:infinity_shovel"], f"""
# Planet Eater

<ItemImage id="infinity_shovel" scale="4" />

The Infinity shovel. It digs at once. **Sneak and use** toggles **destroyer mode**: it breaks the same area as the
[World Breaker's hammer](world_breaker.md) (16 wide, 15 high from a side face; a 16-block cube from the top or bottom)
and **throws away the trash**: dirt, sand, gravel, cobblestone and netherrack (the item tag
`avaritia:destroyer_trash`). What is left of the drops comes out as [Matter Clusters](matter_cluster.md).

In destroyer mode it harvests stone, cobblestone and netherrack, which a shovel normally does not, and it is slower
than in normal mode.

{grid(extreme, "infinity_shovel")}
""")

    page("natures_ruin.md", "Nature's Ruin", "infinity_tools.md", 30, f"{ID}:infinity_axe",
         [f"{ID}:infinity_axe"], f"""
# Nature's Ruin

<ItemImage id="infinity_axe" scale="4" />

The Infinity axe.

- **Felling.** Chop a log and the tree falls with it: the logs and the leaves near them break, level by level over
  the next ticks. It does not run while you sneak. The felling is bounded where the original's could run on without
  end: at most 256 blocks per level per tick, 35 blocks (taxicab) from the log you hit and 4096 queued blocks.
- **Clearing.** **Sneak and use** clears the plants, leaves and wood around you, 13 blocks out in every direction
  across and from three blocks below your feet to 22 above. Grass becomes dirt. The drops come out as
  [Matter Clusters](matter_cluster.md).
- It fells and clears at once (a 9999 tool).

{grid(extreme, "infinity_axe")}
""")

    page("sword_of_the_cosmos.md", "Sword of the Cosmos", "infinity_tools.md", 40, f"{ID}:infinity_sword",
         [f"{ID}:infinity_sword"], f"""
# Sword of the Cosmos

<ItemImage id="infinity_sword" scale="4" />

- **Anything it hits dies**, whatever the armour, the totem of undying or the shield; only a target that cannot be
  hurt at all (invulnerable) survives. A player in the full [Infinity armour](infinity_armor.md) is hurt for 4 through
  their armour instead. A creative player is killed on the first blow (and the hidden advancement "Even Gods Can
  Bleed" is awarded).
- **Right-click and hold to block**: while you hold the button you take no damage. The block ends a few ticks after
  you let go: the engine sends no release for a use the server began, so the port counts a use as let go 8 ticks after
  the last use click. A real release lags by up to 8 ticks (a recorded difference).
- Its tooltip shows a rainbow attack damage line.
- The death message is one of several of the original's variants.

{grid(extreme, "infinity_sword")}
""")

    page("longbow.md", "Longbow of the Heavens", "infinity_tools.md", 50, f"{ID}:infinity_bow",
         [f"{ID}:infinity_bow"], f"""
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

{grid(extreme, "infinity_bow")}
""")

    page("skullfire_sword.md", "Skullfire Sword", "infinity_tools.md", 60, f"{ID}:skull_sword",
         [f"{ID}:skull_sword"], f"""
# Skullfire Sword

<ItemImage id="skull_sword" scale="4" />

A sword (attack damage 8) with one trick: a **skeleton killed by a player holding it drops a wither skeleton skull**
(its own skeleton skulls become wither skulls; if it had none, one is added). The skeleton list is the option
`skeletonTypes`: the exact entity ids (`minecraft:skeleton` and `minecraft:wither_skeleton` by default). Despite
its tooltip ("beheads skeletons and scorches them black") the sword has no fire effect of its own: the original had
none either.

{grid(extreme, "skull_sword")}
""")

    # ------------------------------------------------------------------------------------------------ Armour
    page("infinity_armor.md", "Infinity armour", "index.md", 90, f"{ID}:infinity_chest",
         [f"{ID}:infinity_helm", f"{ID}:infinity_chest", f"{ID}:infinity_pants", f"{ID}:infinity_shoes"], f"""
# Infinity armour

<Row>
  <ItemImage id="infinity_helm" scale="3" />
  <ItemImage id="infinity_chest" scale="3" />
  <ItemImage id="infinity_pants" scale="3" />
  <ItemImage id="infinity_shoes" scale="3" />
</Row>

Four pieces, made in the [Dire Crafting Table](dire_crafting.md). Armour points 6, 16, 12 and 6 (40 together; the
game shows 30 once the leggings are on, its cap for the attribute). They do not wear out. Wearing the set is also
visible: a model with pulsing gems, and wings while you fly.

| Piece | Effect |
|---|---|
| <ItemLink id="infinity_helm" /> | night vision at all times; full air under water; hunger and saturation filled every tick |
| <ItemLink id="infinity_chest" /> | flight (a survival double-jump flies, at twice vanilla's speed; taking the piece off ends it); removes every harmful effect, every tick |
| <ItemLink id="infinity_pants" /> | puts out fire while you burn |
| <ItemLink id="infinity_shoes" /> | speed (with `fast`), a step height of one block (with `stepUp`), a bigger jump (+0.8 jump strength) |

**The full set**: immune to damage and to death. Fall, lava, the void and the rest are refused; the only thing that
hurts is the [Sword of the Cosmos](sword_of_the_cosmos.md), for 4 through the armour. Take one piece off and
you are as vulnerable as before.

**Boots.** With `fast` on, the boots add the original's forward push on the ground, flying or swimming
(sneaking slows it). Flying with the breastplate, hold jump to climb or sneak to descend faster (1.6 times). Taking the
boots off puts the step height back only with `stepUp` on, as in the original. The jump boost does not depend on `fast`.

**Flight.** The breastplate grants creative-style flight in survival. Creative players keep their own flight when it
comes off. The grant is saved, so flight survives a relaunch.

{grid(extreme, "infinity_helm")}
{grid(extreme, "infinity_chest")}
{grid(extreme, "infinity_pants")}
{grid(extreme, "infinity_shoes")}
""")

    # ------------------------------------------------------------------------------------------------ Pearl and void
    nostone = [r.replace("E", " ") for r in extreme["endest_pearl"][0]]
    nostone_grid = "\n".join(["```", *[r.replace(" ", ".") for r in nostone], "```"])
    page("endest_pearl.md", "Endest Pearl and Gaping Void", "index.md", 100, f"{ID}:endest_pearl",
         [f"{ID}:endest_pearl"], f"""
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

{grid(extreme, "endest_pearl")}
With the option `endStone` off (a relaunch), it is the same pattern without the end stone:

{nostone_grid}
""")

    # ------------------------------------------------------------------------------------------------ Cluster
    page("matter_cluster.md", "Matter Cluster and Decompressor", "index.md", 110, f"{ID}:matter_cluster",
         [f"{ID}:matter_cluster", f"{ID}:cluster_opener"], f"""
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

{grid(extreme, "cluster_opener")}
""")

    # ------------------------------------------------------------------------------------------------ Fractured
    page("fractured_ores.md", "Fractured Ores", "index.md", 120, f"{ID}:fractured_ore", [f"{ID}:fractured_ore"], """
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
""")

    # ------------------------------------------------------------------------------------------------ Options
    page("config.md", "Options", "index.md", 130, "minecraft:writable_book", [], """
# Options

`config/avaritia.toml`, the Java mod's options. The file is made on first start, is read once at startup, and ignores
keys it does not know (relaunch after editing). A client with its own file shows recipe costs and catalyst entries by
its own copy in the recipe panel.

## `[general]`

| Option | Default | What it does |
|---|---|---|
| `craftingOnly` | false | table-only mode: only the Diamond Lattice, Crystal Matrix Ingot, compressed tables' and Dire Crafting Table's recipes load (so the Dire table can still be made in survival); no other ingots, nuggets, gear, blocks, Record Fragments, extreme recipes, food or compressor recipes, for packs that add their own |
| `endStone` | true | end stone in the Endest Pearl's recipe; off gives the pattern without it |
| `bedrockBreaker` | true | the World Breaker breaks bedrock |
| `boringFood` | false | the plain Ultimate Stew and Cosmic Meatballs recipes, without the Pile of Cosmic Neutrons |
| `endestGriefing` | true | the Gaping Void breaks blocks |
| `endestTileGriefing` | true | ...and blocks with block entities |
| `fractured` | false | the World Breaker makes [Fractured Ores](fractured_ores.md) |
| `fast` | true | the Infinity Boots' speed |
| `stepUp` | true | the Infinity Boots' step assist |
| `flashyAnimations` | true | the pulse on resources and singularities |
| `skeletonTypes` | `["minecraft:skeleton", "minecraft:wither_skeleton"]` | the exact entity ids that drop wither skulls to the Skullfire Sword (the original matched the 1.7.10 skeleton class, which both shared; a stray or a modded skeleton needs its id added) |

`endestGriefing` and `endestTileGriefing` are the server's controls for the Endest Pearl's Gaping Void; both default
on, as in the original. Turning `endestTileGriefing` off keeps chests, machines and other block entities safe while
the void still breaks plain blocks. Spawn protection and other break vetoes are respected either way.

## `[balance]`

| Option | Default | What it does |
|---|---|---|
| `costModifier` | 0 | added to each compressor recipe's count (never below 0) |
| `costMultiplier` | 0 | added to the cost multiplier of 1 (never below 0; a cost of 0 counts as 1): `-1` makes every cost 1, `2` triples every cost, `17` puts iron and redstone near the GT:NH fork's counts |

The defaults are standalone Avaritia's counts ([the table](compressor.md)). The GT:NH fork's exact counts ship as an
optional data pack in the mod's repository (`extras/datapacks/gtnh-costs`).

## `[materials]`

`copper`, `tin`, `silver`, `lead`, `steel`, `nickel` and `enderium` (all true): a material's singularity recipe and the
catalyst's entry for it. Off, the material is left out of both. On, each still needs a member in its tag:
`c:storage_blocks/<material>` (`c:storage_blocks/steel` for steel). Only copper has one on a plain install (the
vanilla copper block); another mod or a data pack fills the others.

## `[compatibility]`

`metallurgy` (Tartarite ingot), `numanuma` (compressed iron block) and `darksteel` (dark steel block), all true: the
catalyst's optional entries, still only where their tags have members.
""")
    return pages


# ------------------------------------------------------------------------------------------------------ scenes

def scene(blocks):
    """Structure SNBT of `(x, y, z, id, props)` blocks, the way Iron Chests' guide writes it."""
    palette, rows = [], []
    for x, y, z, b, props in blocks:
        key = (b, tuple(sorted(props.items())))
        if key not in palette:
            palette.append(key)
        rows.append((x, y, z, palette.index(key)))
    size = [max(b[i] for b in blocks) + 1 for i in range(3)]
    pal = ",\n    ".join(
        '{Name:"%s"%s}' % (b, (",Properties:{" + ",".join(f'{k}:"{v}"' for k, v in p) + "}") if p else "")
        for b, p in palette)
    rows_s = ",\n    ".join("{pos:[%d,%d,%d],state:%d}" % r for r in rows)
    return "{\n  DataVersion: 4325,\n  size: [%d, %d, %d],\n  palette: [\n    %s\n  ],\n  blocks: [\n    %s\n  ]\n}\n" % (
        *size, pal, rows_s)


def front_matter(title, parent, position, icon, items):
    lines = ["---", "navigation:", f"  title: {json.dumps(title)}"]
    if parent:
        lines.append(f"  parent: {parent}")
    lines += [f"  position: {position}", f"  icon: {icon}"]
    if items:
        lines.append("item_ids:")
        lines += [f"- {i}" for i in items]
    lines.append("---")
    return "\n".join(lines) + "\n\n"


def generate_files(extreme_shaped=None, compressor=None):
    """The guide's files as {repo-relative path: bytes}. The tables are make_content.py's (EXTREME_SHAPED rows of
    (name, result, pattern, key, components) and COMPRESSOR rows of (singularity, count, ingredient, option))."""
    if extreme_shaped is None or compressor is None:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        import make_content  # imports this module for its own use; nothing runs at import
        extreme_shaped = make_content.EXTREME_SHAPED
        compressor = make_content.COMPRESSOR
    extreme = {name: (pattern, key) for name, _result, pattern, key, _c in extreme_shaped}
    files = {}
    index = {"items": {}, "titles": {}, "parents": {}, "positions": {}, "icons": {}, "categories": {}, "requires": {}}
    for f, title, parent, position, icon, items, body in make_pages(extreme, compressor):
        files[f"{GUIDE}/{f}"] = (front_matter(title, parent, position, icon, items) + body).encode("utf-8")
        for i in items:
            index["items"][i] = f
        index["titles"][f] = title
        if parent:
            index["parents"][f] = parent
        index["positions"][f] = str(position)
        index["icons"][f] = icon
    # An item may be named by several pages' item_ids only once: the first page wins in index.json too.
    files[f"{GUIDE}/index.json"] = (json.dumps(index, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
    files[f"{GUIDE}/guide.json"] = (json.dumps(
        {"title": "Avaritia", "start": "index.md", "recipe_types": [f"{ID}:compressor"]}, indent=1) + "\n").encode("utf-8")
    files[f"{GUIDE}/scenes/blocks.snbt"] = scene(
        [(0, 0, 0, f"{ID}:double_craft", {}), (1, 0, 0, f"{ID}:triple_craft", {}), (2, 0, 0, f"{ID}:dire_crafting", {}),
         (3, 0, 0, f"{ID}:crystal_matrix", {}), (4, 0, 0, f"{ID}:neutronium_block", {}),
         (5, 0, 0, f"{ID}:infinity_block", {}), (6, 0, 0, f"{ID}:neutron_collector", {"facing": "south"}),
         (7, 0, 0, f"{ID}:neutronium_compressor", {"facing": "south"}),
         (8, 0, 0, f"{ID}:cluster_opener", {"facing": "south"})]).encode("utf-8")
    return files


def main():
    check = "--check" in sys.argv[1:]
    generated = generate_files()
    if check:
        changed = []
        for rel, data in sorted(generated.items()):
            path = os.path.join(HERE, rel)
            if not os.path.exists(path):
                changed.append(rel)
                continue
            with open(path, "rb") as f:
                if f.read() != data:
                    changed.append(rel)
        if changed:
            print(f"make_guide --check: {len(changed)} files differ, e.g. {changed[:5]}")
            sys.exit(1)
        print(f"make_guide --check: {len(generated)} guide files match.")
        return
    for rel, data in sorted(generated.items()):
        path = os.path.join(HERE, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(data)
    print(f"make_guide: wrote {len(generated)} guide files.")


if __name__ == "__main__":
    main()
