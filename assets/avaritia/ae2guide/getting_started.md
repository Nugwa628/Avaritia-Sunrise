---
navigation:
  title: "Getting started"
  parent: index.md
  position: 10
  icon: avaritia:neutronium_ingot
item_ids:
- avaritia:diamond_lattice
- avaritia:crystal_matrix_ingot
- avaritia:crystal_matrix
- avaritia:neutron_pile
- avaritia:neutron_nugget
- avaritia:neutronium_ingot
- avaritia:neutronium_block
- avaritia:neutronium_gear
- avaritia:record_fragment
- avaritia:starfuel
---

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
