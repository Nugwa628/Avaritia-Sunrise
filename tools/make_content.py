"""Writes Avaritia's content (data/ and assets/) from the GTNH 1.7.10 mod's resources in orig/.

Run from anywhere: python3 tools/make_content.py          (writes)
                   python3 tools/make_content.py --check  (writes nothing; fails if the committed files differ or a
                                                           self-check fails)

What it mirrors from the Java mod (GTNH Avaritia 1.100, commit 8e87ad1e):
- LudicrousBlocks / LudicrousItems: every block and item the mod registers outside its compat modules, one 26.3 id
  per 1.7 id:meta (see MAPPING.md, written from the same tables);
- BlockResource, BlockDireCrafting, BlockDoubleCraft, BlockTripleCraft, BlockCrystalMatrix, BlockNeutronCollector,
  BlockCompressor, BlockMatterClusterOpener: material, hardness, resistance, sound, harvest level, faces;
- ItemResource / ItemSingularity: names, rarities, the singularities' two tint colours (colors2 under, colors over);
- Grinder.artsAndCrafts: the vanilla-grid recipes, the 9x9 extreme recipes and the compressor recipes;
- Mincer.countThoseCalories: the Ultimate Stew and Cosmic Meatballs, worked out for the crops and meats a plain
  install has (see FOOD below);
- Achievements: the ones about Avaritia's own items, as advancements;
- the four language files, converted to 26.3's JSON keys.

The extreme recipes are `avaritia:extreme_shaped` / `avaritia:extreme_shapeless` files (recipe type
`avaritia:extreme_crafting`), the compressor ones `avaritia:compressor` (type `avaritia:compressor`); the Rust in
src/crafting.rs reads them.
"""

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from itertools import groupby

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_cosmic
import make_guide

ID = "avaritia"
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# orig/avaritia: the original mod's src/main/resources/assets/avaritia (not shipped).
ORIG = os.path.join(HERE, "orig", "avaritia")
OUT_DIRS = ["assets", "data", "extras/datapacks/gtnh-costs"]

# ---------------------------------------------------------------------------------------------------------------
# Blocks: (26.3 id, 1.7 registry name, meta, 1.7 unlocalized name, template, sounds, hardness, resistance (the
# 1.7 setResistance value), tool, harvest level, faces, extra tags)
# faces: "all" texture | ("bottom_top", top, side, bottom) | ("machine", top, side, front)
# 1.7's setResistance stores resistance * 3 and getExplosionResistance returns that / 5, so 26.3's explosion
# resistance is resistance * 3 / 5 (2000 -> 1200, obsidian's); setHardness alone leaves it at hardness * 5 / 5.
BLOCKS = [
    ("double_craft", "Double_Craft", 0, "compressed_workbench", "minecraft:crafting_table", "minecraft:oak_planks", 4.0, None,
     "axe", 0, "double_craft", []),
    ("triple_craft", "Triple_Craft", 0, "very_compressed_workbench", "minecraft:crafting_table", "minecraft:oak_planks", 8.0,
     None, "axe", 0, "triple_craft", []),
    ("dire_crafting", "Dire_Crafting", 0, "dire_crafting", "minecraft:iron_block", "minecraft:glass", 50.0, 2000.0,
     "pickaxe", 3, ("bottom_top", "dire_crafting_top", "dire_crafting_side", "block_crystal_matrix"), []),
    ("crystal_matrix", "Crystal_Matrix", 0, "block_crystal_matrix", "minecraft:iron_block", "minecraft:glass", 50.0,
     2000.0, "pickaxe", 3, "block_crystal_matrix", ["beacon", "immune"]),
    ("neutronium_block", "Resource_Block", 0, "block_neutronium", "minecraft:iron_block", "minecraft:stone", 50.0,
     2000.0, "pickaxe", 3, "block_neutronium", ["beacon", "immune"]),
    ("infinity_block", "Resource_Block", 1, "block_infinity", "minecraft:iron_block", "minecraft:stone", 50.0, 2000.0,
     "pickaxe", 3, "block_infinity", ["beacon", "immune"]),
    ("neutron_collector", "Neutron_Collector", 0, "neutron_collector", "minecraft:iron_block", "minecraft:stone", 20.0,
     None, "pickaxe", 3, ("machine", "collector_top", "collector_side", "collector_front"), []),
    ("neutronium_compressor", "Neutronium_Compressor", 0, "neutronium_compressor", "minecraft:iron_block",
     "minecraft:stone", 20.0, None, "pickaxe", 3, ("machine", "compressor_top", "compressor_side", "compressor_front"),
     []),
    ("cluster_opener", "cluster_opener", 0, "cluster_opener", "minecraft:iron_block", "minecraft:stone", 20.0, None,
     "pickaxe", 3, ("machine", "cluster_opener/top", "cluster_opener/side", "cluster_opener/front"), []),
]
BLOCK_IDS = [b[0] for b in BLOCKS]
# Blocks whose Rust gives them a front facing the placer (the machines' TileEntity facing).
FACING_BLOCKS = [b[0] for b in BLOCKS if isinstance(b[10], tuple) and b[10][0] == "machine"]

# ItemResource.types, in meta order: (26.3 id, rarity, tooltip key or None)
RESOURCES = [
    ("diamond_lattice", "uncommon", None),
    ("crystal_matrix_ingot", "rare", "tooltip.crystal_matrix_ingot.desc"),
    ("neutron_pile", "uncommon", "tooltip.neutron_pile.desc"),
    ("neutron_nugget", "uncommon", "tooltip.neutron_nugget.desc"),
    ("neutronium_ingot", "rare", "tooltip.neutronium_ingot.desc"),
    ("infinity_catalyst", "epic", "tooltip.infinity_catalyst.desc"),
    ("infinity_ingot", "cosmic", "tooltip.infinity_ingot.desc"),
    ("record_fragment", "common", "tooltip.record_fragment.desc"),
    ("starfuel", "rare", "tooltip.starfuel.desc"),
    ("neutronium_gear", "rare", None),
]

# ItemSingularity.types / colors / colors2, in meta order. Copper to enderium are made from c: storage-block tags
# (Grinder's addOreRecipe), only when the tag has members; clay has no compressor recipe in Avaritia itself.
SINGULARITIES = [
    ("iron", 0xBFBFBF, 0x7F7F7F),
    ("gold", 0xE8EF23, 0xDBA213),
    ("lapis", 0x5A82E2, 0x224BAF),
    ("redstone", 0xDF0000, 0x900000),
    ("quartz", 0xEEEBE6, 0x94867D),
    ("copper", 0xE47200, 0x89511A),
    ("tin", 0xA5C7DE, 0x9BA9B2),
    ("lead", 0x444072, 0x3E3D4E),
    ("silver", 0xF9F9F9, 0xD5D5D5),
    ("nickel", 0xDEE187, 0xC4C698),
    ("enderium", 0x47736D, 0x1A3732),
    ("clay", 0x8890AD, 0x666B7F),
]

# 1.7 rarity -> 26.3 rarity component. COSMIC (red name) has no 26.3 rarity: it is epic until the rainbow/cosmic
# names come with the rendering alpha.
RARITY = {"common": "common", "uncommon": "uncommon", "rare": "rare", "epic": "epic", "cosmic": "epic"}


def food(nutrition, sat_mod, effect):
    """ItemFood(heal, saturationModifier, false).setPotionEffect(id, seconds, amplifier, 1.0): 1.7 saturation is
    heal * modifier * 2."""
    eid, seconds, amp = effect
    return {
        "minecraft:food": {"nutrition": nutrition, "saturation": nutrition * sat_mod * 2.0},
        "minecraft:consumable": {
            "consume_seconds": 1.6,
            "on_consume_effects": [
                {"type": "minecraft:apply_effects", "effects": [{"id": eid, "duration": seconds * 20, "amplifier": amp}]}
            ],
        },
    }


def armor(points, slot):
    return {
        "minecraft:attribute_modifiers": [
            {"type": "minecraft:armor", "id": f"avaritia:armor.{slot}", "amount": float(points),
             "operation": "add_value", "slot": slot}
        ],
        "!minecraft:max_damage": {},
        "!minecraft:damage": {},
    }


TOOL = {"!minecraft:max_damage": {}, "!minecraft:damage": {}}


def weapon(damage, speed, comps=None):
    """1.7's tool attack damage (ItemSword 4 + material damage; ItemTool pickaxe 2, spade 1, axe 3 + material
    damage) as the `base_attack_damage` modifier over the player's 1. 1.7 has no attack speed; the modifier keeps
    the template's (`speed`)."""
    c = dict(comps or {})
    c["minecraft:attribute_modifiers"] = [
        {"type": "minecraft:attack_damage", "id": "minecraft:base_attack_damage", "amount": float(damage),
         "operation": "add_value", "slot": "mainhand"},
        {"type": "minecraft:attack_speed", "id": "minecraft:base_attack_speed", "amount": speed,
         "operation": "add_value", "slot": "mainhand"},
    ]
    return c


def boots():
    """The boots: their armour, and InfinityArmorRuntimeHandler.jumpBoost's `motionY += 0.4 + 0.4` on each jump as
    a jump strength modifier (26.3's jump velocity is the jump strength)."""
    c = armor(6, "feet")
    c["minecraft:attribute_modifiers"].append(
        {"type": "minecraft:jump_strength", "id": f"{ID}:infinity_jump", "amount": 0.8, "operation": "add_value",
         "slot": "feet"})
    return c

# The other items (LudicrousItems.grind): (26.3 id, 1.7 registry name, 1.7 unlocalized key, template, rarity,
# max stack, texture, extra components). Their behaviour (tools, armour, pearl, clusters) comes in later alphas;
# alpha.1 registers them with their names, textures, rarities and stack sizes.
ITEMS = [
    ("ultimate_stew", "Ultimate_Stew", "item.avaritia_stew.name", "minecraft:bread", "common", 64, "stew",
     food(20, 20.0, ("minecraft:regeneration", 15, 1))),
    ("cosmic_meatballs", "Cosmic_Meatballs", "item.avaritia_meatballs.name", "minecraft:bread", "common", 64,
     "meatballs", food(20, 20.0, ("minecraft:strength", 15, 1))),
    ("endest_pearl", "Endest_Pearl", "item.avaritia_endest_pearl.name", "minecraft:diamond", "rare", 16, "endestpearl",
     {}),
    ("matter_cluster", "Matter_Cluster", "item.avaritia_mattercluster.name", "minecraft:diamond", "cosmic", 1,
     "mattercluster", {}),
    ("skull_sword", "Skull_Sword", "item.skullfire_sword.name", "minecraft:diamond_sword", "epic", 1, "skull_sword",
     weapon(4 + 3, -2.4)),  # ToolMaterial.EMERALD
    ("infinity_pickaxe", "Infinity_Pickaxe", "item.infinity_pickaxe.name", "minecraft:netherite_pickaxe", "cosmic", 1,
     "infinity_pickaxe", weapon(2 + 6, -2.8, TOOL)),
    ("infinity_sword", "Infinity_Sword", "item.infinity_sword.name", "minecraft:netherite_sword", "cosmic", 1,
     "infinity_sword", weapon(4 - 3, -2.4, TOOL)),
    ("infinity_shovel", "Infinity_Shovel", "item.infinity_shovel.name", "minecraft:netherite_shovel", "cosmic", 1,
     "infinity_shovel", weapon(1 + 7, -3.0, TOOL)),
    ("infinity_axe", "Infinity_Axe", "item.infinity_axe.name", "minecraft:netherite_axe", "cosmic", 1, "infinity_axe",
     weapon(3 + 20, -3.0, TOOL)),
    ("infinity_bow", "Infinity_Bow", "item.infinity_bow.name", "minecraft:bow", "cosmic", 1, "infinity_bow_standby",
     TOOL),
    # ItemArmorInfinity: ArmorMaterial "infinity" (9999, {6, 16, 12, 6}, 1000).
    ("infinity_helm", "Infinity_Helm", "item.infinity_armor_0.name", "minecraft:netherite_helmet", "cosmic", 1,
     "infinity_armor_0", armor(6, "head")),
    ("infinity_chest", "Infinity_Chest", "item.infinity_armor_1.name", "minecraft:netherite_chestplate", "cosmic", 1,
     "infinity_armor_1", armor(16, "chest")),
    ("infinity_pants", "Infinity_Pants", "item.infinity_armor_2.name", "minecraft:netherite_leggings", "cosmic", 1,
     "infinity_armor_2", armor(12, "legs")),
    ("infinity_shoes", "Infinity_Shoes", "item.infinity_armor_3.name", "minecraft:netherite_boots", "cosmic", 1,
     "infinity_armor_3", boots()),
    ("fractured_ore", "Fractured_Ore", "item.avaritia_fracturedore.name", "minecraft:diamond", "common", 64,
     "fracturedore", {}),
]
# ItemFracturedOre.getSubItems is empty in Java so fractured ores don't clutter the creative tab.
CREATIVE_TAB_EXCLUDE = {"fractured_ore"}

# Vanilla 26.3 ores for fractured item models, c:ores/* tags and ItemFracturedOre smelting/blasting recipes:
# (material_tag, ore_id, smelting_result, experience)
VANILLA_ORES = [
    ("coal", "minecraft:coal_ore", "minecraft:coal", 0.1),
    ("coal", "minecraft:deepslate_coal_ore", "minecraft:coal", 0.1),
    ("iron", "minecraft:iron_ore", "minecraft:iron_ingot", 0.7),
    ("iron", "minecraft:deepslate_iron_ore", "minecraft:iron_ingot", 0.7),
    ("copper", "minecraft:copper_ore", "minecraft:copper_ingot", 0.7),
    ("copper", "minecraft:deepslate_copper_ore", "minecraft:copper_ingot", 0.7),
    ("gold", "minecraft:gold_ore", "minecraft:gold_ingot", 1.0),
    ("gold", "minecraft:deepslate_gold_ore", "minecraft:gold_ingot", 1.0),
    ("gold", "minecraft:nether_gold_ore", "minecraft:gold_ingot", 1.0),
    ("redstone", "minecraft:redstone_ore", "minecraft:redstone", 0.7),
    ("redstone", "minecraft:deepslate_redstone_ore", "minecraft:redstone", 0.7),
    ("emerald", "minecraft:emerald_ore", "minecraft:emerald", 1.0),
    ("emerald", "minecraft:deepslate_emerald_ore", "minecraft:emerald", 1.0),
    ("lapis", "minecraft:lapis_ore", "minecraft:lapis_lazuli", 0.2),
    ("lapis", "minecraft:deepslate_lapis_ore", "minecraft:lapis_lazuli", 0.2),
    ("diamond", "minecraft:diamond_ore", "minecraft:diamond", 1.0),
    ("diamond", "minecraft:deepslate_diamond_ore", "minecraft:diamond", 1.0),
    ("quartz", "minecraft:nether_quartz_ore", "minecraft:quartz", 0.2),
    ("netherite_scrap", "minecraft:ancient_debris", "minecraft:netherite_scrap", 2.0),
]
HANDHELD = {"skull_sword", "infinity_pickaxe", "infinity_sword", "infinity_shovel", "infinity_axe"}
# Java's createEntity overrides and the two ItemResource variants it protects.
IMMORTAL_ITEMS = {
    "infinity_catalyst", "infinity_ingot", "infinity_axe", "infinity_pickaxe",
    "infinity_shovel", "infinity_sword", "infinity_helm", "infinity_chest",
    "infinity_pants", "infinity_shoes",
}

# ---------------------------------------------------------------------------------------------------------------
# Ingredients. 1.7 items to 26.3 ones; Avaritia's metadata items by their 26.3 ids.
V = {
    "diamond": "minecraft:diamond", "nether_star": "minecraft:nether_star", "crafting_table": "minecraft:crafting_table",
    "iron_block": "minecraft:iron_block", "quartz_block": "minecraft:quartz_block",
    "redstone_block": "minecraft:redstone_block", "emerald_block": "minecraft:emerald_block", "stick": "minecraft:stick",
    "white_wool": "minecraft:white_wool", "ender_pearl": "minecraft:ender_pearl", "end_stone": "minecraft:end_stone",
    "blaze_powder": "minecraft:blaze_powder", "bone": "minecraft:bone", "hopper": "minecraft:hopper",
    "iron_ingot": "minecraft:iron_ingot", "gold_block": "minecraft:gold_block", "lapis_block": "minecraft:lapis_block",
    # Forge's logWood: every log.
    "logWood": "#minecraft:logs",
}


def a(name):
    return f"{ID}:{name}"


# c: tags the port ships, with their vanilla members (Forge's ore dictionary had them; 26.3 has no c: tags of its
# own). Avaritia's own OreDictionary.registerOre entries are here too.
C_TAGS = {
    "storage_blocks/copper": ["minecraft:copper_block"],
    "storage_blocks/tin": [], "storage_blocks/lead": [], "storage_blocks/silver": [], "storage_blocks/nickel": [],
    "storage_blocks/enderium": [], "storage_blocks/steel": [], "storage_blocks/dark_steel": [],
    "storage_blocks/compressed_iron": [], "ingots/tartarite": [],
    "storage_blocks/crystal_matrix": [a("crystal_matrix")],
    "storage_blocks/cosmic_neutronium": [a("neutronium_block")],
    "storage_blocks/infinity": [a("infinity_block")],
    "ingots/crystal_matrix": [a("crystal_matrix_ingot")],
    "ingots/cosmic_neutronium": [a("neutronium_ingot")],
    "ingots/infinity": [a("infinity_ingot")],
    # Mincer's sacred crops with vanilla items (cropCactus and the mushrooms are Avaritia's own registrations).
    "crops/wheat": ["minecraft:wheat"], "crops/carrot": ["minecraft:carrot"], "crops/potato": ["minecraft:potato"],
    "crops/apple": ["minecraft:apple"], "crops/melon": ["minecraft:melon_slice"], "crops/pumpkin": ["minecraft:pumpkin"],
    "crops/cactus": ["minecraft:cactus"], "crops/red_mushroom": ["minecraft:red_mushroom"],
    "crops/brown_mushroom": ["minecraft:brown_mushroom"],
}

# Grinder: the vanilla crafting-grid recipes. (name, result, count, pattern, key)
GRID = [
    ("diamond_lattice", a("diamond_lattice"), 1, ["X X", " X ", "X X"], {"X": V["diamond"]}),
    ("crystal_matrix_ingot", a("crystal_matrix_ingot"), 1, ["DSD", "DSD"],
     {"D": a("diamond_lattice"), "S": V["nether_star"]}),
    ("double_craft", a("double_craft"), 1, ["CCC", "CCC", "CCC"], {"C": V["crafting_table"]}),
    ("triple_craft", a("triple_craft"), 1, ["CCC", "CCC", "CCC"], {"C": a("double_craft")}),
    ("crafting_table_from_double_craft", V["crafting_table"], 9, ["C"], {"C": a("double_craft")}),
    ("double_craft_from_triple_craft", a("double_craft"), 9, ["C"], {"C": a("triple_craft")}),
    ("dire_crafting", a("dire_crafting"), 1, ["CCC", "CXC", "CCC"],
     {"C": a("crystal_matrix_ingot"), "X": a("triple_craft")}),
    ("crystal_matrix", a("crystal_matrix"), 1, ["CCC", "CCC", "CCC"], {"C": a("crystal_matrix_ingot")}),
    ("crystal_matrix_ingot_from_block", a("crystal_matrix_ingot"), 9, ["C"], {"C": a("crystal_matrix")}),
    ("neutron_nugget", a("neutron_nugget"), 1, ["CCC", "CCC", "CCC"], {"C": a("neutron_pile")}),
    ("neutronium_ingot", a("neutronium_ingot"), 1, ["CCC", "CCC", "CCC"], {"C": a("neutron_nugget")}),
    ("neutron_nugget_from_ingot", a("neutron_nugget"), 9, ["C"], {"C": a("neutronium_ingot")}),
    ("neutron_pile_from_nugget", a("neutron_pile"), 9, ["C"], {"C": a("neutron_nugget")}),
    ("neutronium_block", a("neutronium_block"), 1, ["CCC", "CCC", "CCC"], {"C": a("neutronium_ingot")}),
    ("neutronium_ingot_from_block", a("neutronium_ingot"), 9, ["C"], {"C": a("neutronium_block")}),
    ("infinity_block", a("infinity_block"), 1, ["CCC", "CCC", "CCC"], {"C": a("infinity_ingot")}),
    ("infinity_ingot_from_block", a("infinity_ingot"), 9, ["C"], {"C": a("infinity_block")}),
    ("neutronium_gear", a("neutronium_gear"), 1, [" I ", "ISI", " I "],
     {"I": a("neutronium_ingot"), "S": V["stick"]}),
]

# Grinder / Mincer: the 9x9 extreme recipes. Shaped: (name, result, pattern, key, components); every row of a
# pattern keeps its width, as the Java recipe's does (a 5-wide axe stays 5 wide).
EXTREME_SHAPED = [
    ("neutron_collector", a("neutron_collector"),
     ["IIQQQQQII", "I QQQQQ I", "I  RRR  I", "X RRRRR X", "I RRXRR I", "X RRRRR X", "I  RRR  I", "I       I",
      "IIIXIXIII"],
     {"X": a("crystal_matrix_ingot"), "I": V["iron_block"], "Q": V["quartz_block"], "R": V["redstone_block"]}, None),
    ("infinity_ingot", a("infinity_ingot"),
     ["NNNNNNNNN", "NCXXCXXCN", "NXCCXCCXN", "NCXXCXXCN", "NNNNNNNNN"],
     {"C": a("crystal_matrix_ingot"), "N": a("neutronium_ingot"), "X": a("infinity_catalyst")}, None),
    ("infinity_pickaxe", a("infinity_pickaxe"),
     [" IIIIIII ", "IIIICIIII", "II  N  II", "    N    ", "    N    ", "    N    ", "    N    ", "    N    ",
      "    N    "],
     {"I": a("infinity_ingot"), "C": a("crystal_matrix"), "N": a("neutronium_ingot")},
     # result.addEnchantment(Enchantment.fortune, 10)
     {"minecraft:enchantments": {"minecraft:fortune": 10}}),
    ("infinity_sword", a("infinity_sword"),
     ["       II", "      III", "     III ", "    III  ", " C III   ", "  CII    ", "  NC     ", " N  C    ",
      "X        "],
     {"I": a("infinity_ingot"), "X": a("infinity_catalyst"), "C": a("crystal_matrix_ingot"),
      "N": a("neutronium_ingot")}, None),
    ("infinity_shovel", a("infinity_shovel"),
     ["      III", "     IIXI", "      III", "     N I ", "    N    ", "   N     ", "  N      ", " N       ",
      "N        "],
     {"I": a("infinity_ingot"), "X": a("infinity_block"), "N": a("neutronium_ingot")}, None),
    ("infinity_axe", a("infinity_axe"),
     [" I   ", "IIIII", "IIII ", " IN  ", "  N  ", "  N  ", "  N  ", "  N  ", "  N  "],
     {"I": a("infinity_ingot"), "N": a("neutronium_ingot")}, None),
    ("infinity_bow", a("infinity_bow"),
     ["   II", "  I W", " I  W", "I   W", "X   W", "I   W", " I  W", "  I W", "   II"],
     {"I": a("infinity_ingot"), "X": a("crystal_matrix"), "W": V["white_wool"]}, None),
    ("infinity_chest", a("infinity_chest"),
     [" NN   NN ", "NNN   NNN", "NNN   NNN", " NIIIIIN ", " NIIXIIN ", " NIIIIIN ", " NIIIIIN ", " NIIIIIN ",
      "  NNNNN  "],
     {"I": a("infinity_ingot"), "X": a("crystal_matrix"), "N": a("neutronium_ingot")}, None),
    ("infinity_helm", a("infinity_helm"),
     ["  NNNNN  ", " NIIIIIN ", " N XIX N ", " NIIIIIN ", " NIIIIIN ", " NI I IN "],
     {"I": a("infinity_ingot"), "X": a("infinity_catalyst"), "N": a("neutronium_ingot")}, None),
    ("infinity_pants", a("infinity_pants"),
     ["NNNNNNNNN", "NIIIXIIIN", "NINNXNNIN", "NIN   NIN", "NCN   NCN", "NIN   NIN", "NIN   NIN", "NIN   NIN",
      "NNN   NNN"],
     {"I": a("infinity_ingot"), "X": a("infinity_catalyst"), "C": a("crystal_matrix"), "N": a("neutronium_ingot")},
     None),
    ("infinity_shoes", a("infinity_shoes"),
     [" NNN NNN ", " NIN NIN ", " NIN NIN ", "NNIN NINN", "NIIN NIIN", "NNNN NNNN"],
     {"I": a("infinity_ingot"), "N": a("neutronium_ingot")}, None),
    ("skull_sword", a("skull_sword"),
     ["       IX", "      IXI", "     IXI ", "    IXI  ", " B IXI   ", "  BXI    ", "  WB     ", " W  B    ",
      "D        "],
     {"I": a("crystal_matrix_ingot"), "X": V["blaze_powder"], "B": V["bone"], "D": V["nether_star"],
      "W": V["logWood"]}, None),
    # Config.endStone (default on); with it off the E cells are empty (see the endstone condition).
    ("endest_pearl", a("endest_pearl"),
     ["   EEE   ", " EEPPPEE ", " EPPPPPE ", "EPPPNPPPE", "EPPNSNPPE", "EPPPNPPPE", " EPPPPPE ", " EEPPPEE ",
      "   EEE   "],
     {"E": V["end_stone"], "P": V["ender_pearl"], "S": V["nether_star"], "N": a("neutronium_ingot")}, None),
    ("neutronium_compressor", a("neutronium_compressor"),
     ["IIIHHHIII", "X N   N X", "I N   N I", "X N   N X", "RNN O NNR", "X N   N X", "I N   N I", "X N   N X",
      "IIIXIXIII"],
     {"X": a("crystal_matrix_ingot"), "N": a("neutronium_ingot"), "I": V["iron_block"], "H": V["hopper"],
      "R": V["redstone_block"], "O": a("neutronium_block")}, None),
    ("cluster_opener", a("cluster_opener"),
     ["BBBIBIBBB", "I       I", "E   X   E", "IIIIXIIII", "E   X   E", "I       I", "E IXXXI E", "I I   I I",
      "BBBHHHBBB"],
     {"X": a("crystal_matrix_ingot"), "B": V["iron_block"], "I": V["iron_ingot"], "H": V["hopper"],
      "E": V["emerald_block"]}, None),
]

# The Infinity Catalyst (Grinder's `catalyst`, a ShapelessOreRecipe): its fixed inputs, then the singularities whose
# compressor recipe exists (Config on and the ore name has members) and the other mods' blocks the Java recipe adds
# when their ore names have members. Optional entries are kept only while their tag has members.
CATALYST_FIXED = ["minecraft:emerald_block"] + [a(f"{s}_singularity") for s in
                                                ["iron", "gold", "lapis", "redstone", "quartz"]] + [
    a("ultimate_stew"), a("cosmic_meatballs"), a("endest_pearl"),
    # Standalone Avaritia's Grinder.lastMinuteChanges adds a Record Fragment (without MineFactory Reloaded); the GTNH
    # fork dropped it. Restored by the owner's choice: see tools/compare_extreme.py's STANDALONE baseline.
    a("record_fragment")]
CATALYST_OPTIONAL = [(a(f"{s}_singularity"), f"c:storage_blocks/{s}") for s in
                     ["copper", "tin", "lead", "silver", "nickel", "enderium"]] + [
    ("#c:storage_blocks/steel", "c:storage_blocks/steel"),
    ("#c:ingots/tartarite", "c:ingots/tartarite"),
    ("#c:storage_blocks/compressed_iron", "c:storage_blocks/compressed_iron"),
    ("#c:storage_blocks/dark_steel", "c:storage_blocks/dark_steel"),
]

# Mincer.countThoseCalories with Config.boringFood off (the default). The Java recipe is built from the ore
# dictionary: every `crop*` name (the ten sacred ones first), the meats it knows plus `ingotMeatRaw`/`dustMeat`/
# `rawMutton`. A plain install has the sacred crops below (cropCherry has no 26.3 item) and the four known meats;
# with N kinds the recipe repeats each until there are at least 8 inputs and makes round(N * repeat / 9) of the
# food, plus one Pile of Neutrons.
FOOD = {
    "ultimate_stew": [f"#c:crops/{c}" for c in
                      ["wheat", "carrot", "potato", "apple", "melon", "pumpkin", "cactus", "red_mushroom",
                       "brown_mushroom"]],
    "cosmic_meatballs": ["minecraft:beef", "minecraft:chicken", "minecraft:porkchop", "minecraft:cod"],
}

# Mincer.countThoseCalories with Config.boringFood on: fixed vanilla items, no Pile of Neutrons, one of each food
# (Items.melon is the slice, Items.fish the raw cod).
BORING_FOOD = {
    "ultimate_stew": ["minecraft:wheat", "minecraft:carrot", "minecraft:potato", "minecraft:apple",
                      "minecraft:melon_slice", "minecraft:pumpkin", "minecraft:cactus", "minecraft:red_mushroom",
                      "minecraft:brown_mushroom"],
    "cosmic_meatballs": ["minecraft:beef", "minecraft:beef", "minecraft:chicken", "minecraft:chicken",
                         "minecraft:porkchop", "minecraft:porkchop", "minecraft:cod", "minecraft:cod"],
}


def food_recipe(kinds):
    repeat = 1
    while len(kinds) * repeat < 8:
        repeat += 1
    makes = int((len(kinds) * repeat / 9.0) + 0.5)  # Math.round
    inputs = [a("neutron_pile")]
    for k in kinds:
        inputs += [k] * repeat
    return makes, inputs


# CompressorManager.addRecipe / addOreRecipe in Grinder: (singularity, cost, input, config option). The counts are
# standalone Avaritia's (SpitefulFox 1.13, Grinder.java L227-231 and L295-313), the owner's choice for this standalone
# mod; Enderium keeps the GTNH fork's 608 (SpitefulFox has no Enderium Singularity). `[balance]` in
# config/avaritia.toml scales all of them; GTNH_COSTS ships as an optional data pack.
COMPRESSOR = [
    ("iron", 400, "minecraft:iron_block", None),
    ("gold", 200, "minecraft:gold_block", None),
    ("lapis", 400, "minecraft:lapis_block", None),
    ("redstone", 500, "minecraft:redstone_block", None),
    ("quartz", 300, "minecraft:quartz_block", None),
    ("copper", 400, "#c:storage_blocks/copper", "copper"),
    ("tin", 400, "#c:storage_blocks/tin", "tin"),
    ("lead", 300, "#c:storage_blocks/lead", "lead"),
    ("silver", 300, "#c:storage_blocks/silver", "silver"),
    ("nickel", 400, "#c:storage_blocks/nickel", "nickel"),
    ("enderium", 608, "#c:storage_blocks/enderium", "enderium"),
]

# GTNH Avaritia 1.100's counts (its Grinder.java L370-410; GTNH commit 0b43180 tuned them for the pack's automation).
# Written as extras/datapacks/gtnh-costs: the same recipe ids, so a world that enables the pack gets these instead.
GTNH_COSTS = {"iron": 7296, "gold": 1215, "lapis": 1215, "redstone": 7296, "quartz": 1215, "copper": 3648,
              "tin": 3648, "lead": 3648, "silver": 7296, "nickel": 3648}
GTNH_PACK = "extras/datapacks/gtnh-costs"

# The music discs the Record Fragment recipe takes (Forge's `record` ore name): every 26.3 disc, as a tag that data
# packs can extend with other mods' discs.
MUSIC_DISCS = [f"minecraft:music_disc_{d}" for d in [
    "13", "cat", "blocks", "chirp", "far", "mall", "mellohi", "stal", "strad", "ward", "11", "wait", "otherside",
    "5", "pigstep", "relic", "creator", "creator_music_box", "precipice", "tears", "lava_chicken", "bounce"]]

# Achievements about Avaritia content. The catalyst is awarded by the crafting paths.
ADVANCEMENTS = [
    # (name, icon item, parent, trigger items)
    ("crystal_matrix", a("crystal_matrix_ingot"), None, [a("crystal_matrix_ingot")]),
    ("dire_crafting", a("dire_crafting"), "crystal_matrix", [a("dire_crafting")]),
    ("collector", a("neutron_collector"), "dire_crafting", [a("neutron_collector")]),
    ("neutronium", a("neutronium_ingot"), "collector", [a("neutronium_ingot")]),
    ("singularity", a("iron_singularity"), "dire_crafting", "#avaritia:singularities"),
    ("catalyst", a("infinity_catalyst"), "singularity", [a("infinity_catalyst")]),
    ("infinity", a("infinity_ingot"), "catalyst", [a("infinity_ingot")]),
]

# ---------------------------------------------------------------------------------------------------------------
# Language: 1.7 key -> 26.3 key. Keys not listed (other mods' compat, bees, research, Botania) are left out.
LANGS = {"en_US": "en_us", "de_DE": "de_de", "ru_RU": "ru_ru", "zh_CN": "zh_cn"}


def lang_map():
    m = {"itemGroup.avaritia": "itemGroup.avaritia"}
    for name, *_ in RESOURCES:
        m[f"item.avaritia_resource.{name}.name"] = f"item.{ID}.{name}"
    for s, *_ in SINGULARITIES:
        m[f"item.singularity_{s}.name"] = f"item.{ID}.{s}_singularity"
    for i in ITEMS:
        m[i[2]] = f"item.{ID}.{i[0]}"
    m["item.avaritia_fracturedore.prefix"] = f"item.{ID}.fractured_ore.prefix"
    m["item.avaritia_mattercluster.full.name"] = f"item.{ID}.matter_cluster.full"
    m["item.avaritia_mattercluster.veryfull.name"] = f"item.{ID}.matter_cluster.veryfull"
    for b in BLOCKS:
        m[f"tile.{b[3]}.name"] = f"block.{ID}.{b[0]}"
    for name, *_ in ADVANCEMENTS + [("dire_uncrafting",), ("creative_kill",)]:
        m[f"achievement.avaritia:{name}"] = f"advancements.{ID}.{name}.title"
        m[f"achievement.avaritia:{name}.desc"] = f"advancements.{ID}.{name}.description"
    return m


# Keys that keep their 1.7 spelling (the Rust looks them up as they are).
KEEP_PREFIXES = ("tooltip.", "container.", "crafting.extreme", "death.attack.infinity", "tip.infinity")
DROP_TOOLTIPS = ("tooltip.armok", "tooltip.morvinabox")


def read_lang(path):
    out = {}
    with open(path, encoding="utf-8-sig") as f:
        for line in f:
            line = line.rstrip("\n").rstrip("\r")
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            out[k.strip()] = v
    return out


def convert_lang(src):
    m = lang_map()
    out = {}
    for k, v in src.items():
        if k in m:
            out[m[k]] = v
        elif k.startswith(KEEP_PREFIXES) and not k.startswith(DROP_TOOLTIPS):
            out[k] = v.replace("%,d", "%s")
    # Modern DamageSource uses the .item key if the attacker named their sword.
    # Java's infinity source ignores the sword name and uses the same text.
    for variant in range(1, 5):
        key = f"death.attack.infinity.{variant}"
        out[f"{key}.item"] = out[key]
    return dict(sorted(out.items()))


# ---------------------------------------------------------------------------------------------------------------
# Writing.
class Writer:
    def __init__(self, root):
        self.root = root
        self.written = set()

    def json(self, rel, obj):
        path = os.path.join(self.root, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            json.dump(obj, f, indent=2, ensure_ascii=False)
            f.write("\n")
        self.written.add(rel)

    def copy(self, src, rel):
        path = os.path.join(self.root, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        shutil.copyfile(os.path.join(ORIG, src), path)
        self.written.add(rel)

    def copy_repo(self, src_rel, rel):
        path = os.path.join(self.root, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        shutil.copyfile(os.path.join(HERE, src_rel), path)
        self.written.add(rel)

    def bytes(self, rel, data):
        path = os.path.join(self.root, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "wb") as f:
            f.write(data)
        self.written.add(rel)


def ingredient(x):
    return x


# Textures of the compat modules this port leaves out (Tinkers', Thaumcraft, Blood Magic, Botania, the costumes of
# the Infinity armour's Thaumcraft-era model); `ticoninfinitymeta.png.mcmeta` has no texture of its own.
COMPAT_TEXTURES = {
    "ticoninfinity.png", "ticoninfinitymeta.png.mcmeta", "wand_cap_crystal.png", "wand_rod_neutronium.png",
    "akashic_record.png", "orb_armok.png", "orb_armok.png.mcmeta", "orb_armok_clean.png", "big_pearl.png",
    "big_pearl.png.mcmeta", "asgardandelion.png", "soarleander.png", "infinitato.png", "block_gaia.png",
    "block_gaia.png.mcmeta", "block_gaia_clean.png", "lexiconCraftingOverlay.png", "determined.png",
    "costume_armstrong.png", "costume_egbert.png", "costume_francis.png", "costume_moon.png",
}


def read_mcmeta(src):
    """An original `.mcmeta`, rewritten as strict JSON. Several end their `frames` lists with a trailing comma, and
    `resource_infinity_ingot`'s names its keys without quotes. 1.7.10's lenient Gson took both; 26.3 rejects the
    file and leaves the sprite out of its atlas (the missing texture in its place)."""
    with open(os.path.join(ORIG, src), encoding="utf-8") as f:
        text = f.read()
    text = re.sub(r"([{,]\s*)([A-Za-z_]\w*)(\s*:)", r'\1"\2"\3', text)  # {index: 0} (unquoted keys)
    return json.loads(re.sub(r",(\s*[\]}])", r"\1", text))


def texture_files():
    """Every original texture: textures/blocks -> block, items -> item, the rest as they are; with .mcmeta."""
    out = []
    base = os.path.join(ORIG, "textures")
    for dirpath, _, files in os.walk(base):
        for name in sorted(files):
            if name in COMPAT_TEXTURES:
                continue
            src = os.path.relpath(os.path.join(dirpath, name), ORIG)
            parts = src.split(os.sep)
            sub = {"blocks": "block", "items": "item"}.get(parts[1], parts[1])
            out.append((src, "/".join(["assets", ID, "textures", sub] + parts[2:])))
    return sorted(out)


# Grinder returns after these when Config.craftingOnly is on; every other recipe carries the condition below. The
# Diamond Lattice and Crystal Matrix Ingot come before the return too, so table-only mode can still make the Dire
# Crafting Table in survival.
CRAFTING_ONLY_RECIPES = {"diamond_lattice", "crystal_matrix_ingot", "double_craft", "triple_craft", "crafting_table_from_double_craft",
                         "double_craft_from_triple_craft", "dire_crafting"}
NOT_CRAFTING_ONLY = {"type": f"{ID}:config", "option": "craftingOnly", "value": False}


def conditioned(recipe, *conds):
    conds = list(recipe.pop("neoforge:conditions", [])) + list(conds)
    return {"neoforge:conditions": conds, **recipe} if conds else recipe


def write_fractured_ore_models(w):
    def model(name, tints=None):
        result = {"type": "minecraft:model", "model": f"{ID}:item/{name}"}
        if tints is not None:
            result["tints"] = tints
        return result

    def write_model(name, **fields):
        w.json(f"assets/{ID}/models/item/{name}.json", fields)

    generated = "minecraft:item/generated"
    fracture = f"{ID}:item/fracturedore"
    write_model("fractured_ore", parent=generated, textures={"layer0": fracture})
    write_model("fractured_ore_unknown", parent=generated,
                textures={"layer0": fracture, "layer1": f"{ID}:item/unknown"})

    # The alpha defines the silhouette. Quantize the greyscale into four tints
    # so the fracture's cracks remain visible over the live block texture.
    shades = (128, 170, 213, 255)
    with Image.open(os.path.join(ORIG, "textures/items/fracturedore.png")) as sprite:
        mask = sprite.convert("RGBA")

    # Build runs that share a tint and the same exposed top and bottom edges.
    # The 7.5..8.5 depth matches an extruded item/generated sprite.
    width, height = mask.size
    rows = [[None] * width]
    for y in range(height):
        pixels = [mask.getpixel((x, y)) for x in range(width)]
        rows.append([r * len(shades) // 256 if alpha else None for r, _, _, alpha in pixels])
    rows.append([None] * width)
    elements = []
    for y, row in enumerate(rows[1:-1]):
        runs = zip(row, (p is None for p in rows[y]), (p is None for p in rows[y + 2]))
        x = 0
        for (shade, above, below), run in groupby(runs):
            end = x + sum(1 for _ in run)
            if shade is not None:
                u0, u1 = 16 * x / width, 16 * end / width
                v0, v1 = 16 * y / height, 16 * (y + 1) / height
                faces = {"south": [u0, v0, u1, v1], "north": [u1, v0, u0, v1]}
                if above:
                    faces["up"] = faces["south"]
                if below:
                    faces["down"] = faces["south"]
                if x == 0 or row[x - 1] is None:
                    faces["west"] = [u0, v0, u0 + 16 / width, v1]
                if end == width or row[end] is None:
                    faces["east"] = [u1 - 16 / width, v0, u1, v1]
                elements.append({
                    "from": [u0, 16 - v1, 7.5],
                    "to": [u1, 16 - v0, 8.5],
                    "faces": {side: {"texture": "#ore", "uv": uv, "tintindex": shade}
                              for side, uv in faces.items()},
                })
            x = end
    write_model("fractured_ore_mask", parent=generated, elements=elements)

    tints = [{"type": "minecraft:constant", "value": shade * 0x010101} for shade in shades]
    cases = []
    for _, ore_id, _, _ in VANILLA_ORES:
        namespace, ore = ore_id.split(":")
        texture = "ancient_debris_side" if ore == "ancient_debris" else ore
        name = f"fractured_ore/{ore}"
        sprite = f"{namespace}:block/{texture}"
        write_model(name, parent=f"{ID}:item/fractured_ore_mask",
                    textures={"ore": sprite, "particle": sprite})
        cases.append({"when": ore_id, "model": model(name, tints)})

    w.json(f"assets/{ID}/items/fractured_ore.json", {
        "model": {
            "type": "minecraft:select",
            "property": f"{ID}:fractured_ore_type",
            "cases": cases,
            "fallback": {
                "type": "minecraft:condition",
                "property": f"{ID}:fractured_ore_known",
                "on_true": model("fractured_ore", [{"type": f"{ID}:fractured_ore"}]),
                "on_false": model("fractured_ore_unknown"),
            },
        }
    })


def write_gtnh_pack(w):
    """extras/datapacks/gtnh-costs: GTNH Avaritia 1.100's compressor counts, as an opt-in world data pack."""
    w.json(f"{GTNH_PACK}/pack.mcmeta", {"pack": {
        "description": "Avaritia: GTNH Avaritia 1.100's Neutronium Compressor counts",
        "pack_format": 94, "min_format": 94, "max_format": 999}})
    rows = "\n".join(f"| `{ID}:compressor/{s}_singularity` | {cost} | {GTNH_COSTS[s]} |"
                     for s, cost, _, _ in COMPRESSOR if s in GTNH_COSTS)
    readme = f"""# GTNH compressor costs (optional data pack)

Written by `tools/make_content.py`; do not edit by hand.

Avaritia for Sunrise ships standalone Avaritia's Neutronium Compressor counts (SpitefulFox Avaritia 1.13). This data
pack swaps in the larger counts of the GTNH fork (GTNH Avaritia 1.100) for a server that wants that grind. It replaces
the ten recipes below at the same ids, with the same ingredients and config conditions, so the material switches,
`craftingOnly` and the `[balance]` options in `config/avaritia.toml` apply on top of it as usual. Enderium is not in
the pack: both builds use 608.

| Recipe | Default (standalone) | This pack (GTNH) |
| --- | ---: | ---: |
{rows}

## Install

Copy the `gtnh-costs` folder into the world's `datapacks/` folder (`<world>/datapacks/gtnh-costs/`), then run
`/reload` or restart the server. `/datapack list` shows it as `file/gtnh-costs`; `/datapack disable "file/gtnh-costs"`
goes back to the default counts.

A compressor that is part-way through a singularity keeps its saved count. If the count is already at or above the
new target when the pack is turned off, the compressor finishes that singularity on its next tick (more than one if
the count covers several) and keeps the remainder.
"""
    w.bytes(f"{GTNH_PACK}/README.md", readme.encode("utf-8"))


def write_all(w):
    # Textures, generated cosmic overlays, shaders, sound, language.
    for src, rel in texture_files():
        if rel.endswith(".mcmeta"):
            w.json(rel, read_mcmeta(src))
        else:
            w.copy(src, rel)
    for rel, data in make_cosmic.generate_files().items():
        w.bytes(rel, data)
    # The W guide (GuideME pages), from the recipe tables above (tools/make_guide.py).
    for rel, data in make_guide.generate_files(EXTREME_SHAPED, COMPRESSOR).items():
        w.bytes(rel, data)
    # Entity textures for posed Infinity armour + wings layer (BlockEntityDrawContext::model_part).
    for name in ["infinity_armor.png", "infinity_armor_eyes.png", "infinity_armor_wing.png", "infinity_armor_wingglow.png"]:
        w.copy(f"textures/models/{name}", f"assets/{ID}/textures/entity/{name}")
    # Ported GTNHLib universium core shaders (LGPL-3.0, header preserved).
    w.copy_repo("shaders/universium.vsh", f"assets/{ID}/shaders/core/universium.vsh")
    w.copy_repo("shaders/universium.fsh", f"assets/{ID}/shaders/core/universium.fsh")
    # Gaping Void core sphere and halo billboard shaders.
    w.copy_repo("shaders/void_core.vsh", f"assets/{ID}/shaders/core/void_core.vsh")
    w.copy_repo("shaders/void_core.fsh", f"assets/{ID}/shaders/core/void_core.fsh")
    w.copy_repo("shaders/void_halo.vsh", f"assets/{ID}/shaders/core/void_halo.vsh")
    w.copy_repo("shaders/void_halo.fsh", f"assets/{ID}/shaders/core/void_halo.fsh")
    w.copy("sounds/gapingVoid.ogg", f"assets/{ID}/sounds/gaping_void.ogg")
    w.json(f"assets/{ID}/sounds.json",
           {"gaping_void": {"category": "hostile", "sounds": [f"{ID}:gaping_void"]}})
    w.json("assets/minecraft/atlases/blocks.json",
           {"sources": [{"type": "minecraft:single", "resource": a(f"entity/{texture}")}
                        for texture in ("void", "voidhalo")]})
    w.json(f"data/{ID}/sunrise/entity_type/endest_pearl.json",
           {"template": "minecraft:snowball", "item": a("endest_pearl"), "damage": 0.0})
    for old, new in LANGS.items():
        names = convert_lang(read_lang(os.path.join(ORIG, "lang", f"{old}.lang")))
        if new == "en_us":
            names[f"entity.{ID}.endest_pearl"] = "Endest Pearl"
            names[f"entity.{ID}.gaping_void"] = "Gaping Void"
            # JEI information pages (src/panel.rs): the built-in category draws one unwrapped line in a 160-wide card, so
            # each stays within 25 characters.
            names[f"jei.{ID}.info.neutron_collector"] = "Neutron Pile every ~6 min"
            names[f"jei.{ID}.info.matter_cluster"] = "Right-click: spill items"
            names[f"jei.{ID}.info.endest_pearl"] = "Opens a Gaping Void"
            names[f"jei.{ID}.info.cluster_opener"] = "Unpacks Matter Clusters"
        w.json(f"assets/{ID}/lang/{new}.json", dict(sorted(names.items())))

    mineable = {"pickaxe": [], "axe": []}
    needs = {3: [], 2: []}
    beacon, immune = [], []
    for (bid, _, _, _, template, sounds, hardness, resistance, tool, level, faces, tags) in BLOCKS:
        res = hardness if resistance is None else resistance * 3.0 / 5.0
        props = {"hardness": hardness, "explosion_resistance": res, "sounds": sounds,
                 "requires_tool": template != "minecraft:crafting_table"}
        block = {"template": template, "properties": props}
        if bid in FACING_BLOCKS:
            block["state_properties"] = {"facing": {"type": "enum", "values": ["north", "south", "west", "east"]}}
            block["default_state"] = {"facing": "north"}
        w.json(f"data/{ID}/sunrise/block/{bid}.json", block)
        w.json(f"data/{ID}/loot_table/blocks/{bid}.json", {
            "type": "minecraft:block",
            "pools": [{"rolls": 1, "entries": [{"type": "minecraft:item", "name": a(bid)}],
                       "conditions": [{"condition": "minecraft:survives_explosion"}]}],
            "random_sequence": f"{ID}:blocks/{bid}"})
        mineable[tool].append(a(bid))
        if level >= 3:
            needs[3].append(a(bid))
        if "beacon" in tags:
            beacon.append(a(bid))
        if "immune" in tags:
            immune.append(a(bid))
        # Models.
        if isinstance(faces, str):
            model = {"parent": "minecraft:block/cube_all", "textures": {"all": f"{ID}:block/{faces}"}}
        elif faces[0] == "bottom_top":
            _, top, side, bottom = faces
            model = {"parent": "minecraft:block/cube_bottom_top",
                     "textures": {"top": f"{ID}:block/{top}", "side": f"{ID}:block/{side}",
                                  "bottom": f"{ID}:block/{bottom}"}}
        else:
            # The machines: front, sides, top; 1.7 drew the side texture on the bottom too.
            _, top, side, front = faces
            model = {"parent": "minecraft:block/orientable_with_bottom",
                     "textures": {"top": f"{ID}:block/{top}", "side": f"{ID}:block/{side}",
                                  "front": f"{ID}:block/{front}", "bottom": f"{ID}:block/{side}"}}
        w.json(f"assets/{ID}/models/block/{bid}.json", model)
        if bid in FACING_BLOCKS:
            rot = {"north": 0, "east": 90, "south": 180, "west": 270}
            variants = {f"facing={f}": ({"model": f"{ID}:block/{bid}", "y": r} if r else
                                        {"model": f"{ID}:block/{bid}"}) for f, r in rot.items()}
        else:
            variants = {"": {"model": f"{ID}:block/{bid}"}}
        w.json(f"assets/{ID}/blockstates/{bid}.json", {"variants": variants})
        w.json(f"assets/{ID}/items/{bid}.json", {"model": {"type": "minecraft:model", "model": f"{ID}:block/{bid}"}})

    w.json("data/minecraft/tags/block/mineable/pickaxe.json", {"values": mineable["pickaxe"]})
    w.json("data/minecraft/tags/block/mineable/axe.json", {"values": mineable["axe"]})
    w.json("data/minecraft/tags/block/needs_diamond_tool.json", {"values": needs[3]})
    w.json("data/minecraft/tags/block/beacon_base_blocks.json", {"values": beacon})
    # canEntityDestroy false: the wither and the dragon leave them.
    w.json("data/minecraft/tags/block/wither_immune.json", {"values": immune})
    w.json("data/minecraft/tags/block/dragon_immune.json", {"values": immune})

    # IHaloRenderItem specs: id -> (halo_sprite, spread_px, argb_color, pulse).
    # Mirrors ItemResource.java (metas 2-6, 8-9), ItemSingularity.java (all 12), ItemEndestPearl.java.
    halo_specs = {
        "neutron_pile": (f"{ID}:item/halonoise", 8, 0x33FFFFFF, False),
        "neutron_nugget": (f"{ID}:item/halonoise", 8, 0x4DFFFFFF, False),
        "neutronium_ingot": (f"{ID}:item/halonoise", 8, 0x99FFFFFF, False),
        "neutronium_gear": (f"{ID}:item/halonoise", 8, 0x99FFFFFF, False),
        "infinity_catalyst": (f"{ID}:item/halo", 10, 0xFF000000, True),
        "infinity_ingot": (f"{ID}:item/halo", 10, 0xFF000000, True),
        "starfuel": (f"{ID}:item/halo", 8, 0xFF000000, False),
        "endest_pearl": (f"{ID}:item/halo", 4, 0xFF000000, True),
    }
    for s, *_ in SINGULARITIES:
        halo_specs[f"{s}_singularity"] = (f"{ID}:item/halo", 8 if s == "enderium" else 4, 0xFF000000, False)

    # ICosmicRenderItem layered models (animated cosmic overlay sprite generated by tools/make_cosmic.py).
    cosmic_item_layers = {
        "infinity_sword": ["infinity_sword", "infinity_sword_pommel", "cosmic_infinity_sword"],
        "infinity_helm": ["infinity_armor_0", "cosmic_infinity_armor_0"],
        "infinity_chest": ["infinity_armor_1", "cosmic_infinity_armor_1"],
        "infinity_pants": ["infinity_armor_2", "cosmic_infinity_armor_2"],
        "infinity_shoes": ["infinity_armor_3", "cosmic_infinity_armor_3"],
    }

    # Items.
    def item_files(iid, texture, handheld=False, tints=None, layers=None):
        parent = "minecraft:item/handheld" if handheld else "minecraft:item/generated"
        if iid == "matter_cluster":
            def cluster_model(model, texture):
                w.json(f"assets/{ID}/models/item/{model}.json", {
                    "parent": parent, "textures": {
                        "layer0": f"{ID}:item/{texture}",
                        "layer1": {"sprite": f"{ID}:item/cosmic_{texture}", "force_translucent": True},
                    },
                })
                return {
                    "type": "minecraft:model", "model": f"{ID}:item/{model}",
                    "tints": [{"type": "minecraft:constant", "value": -1}, {"type": f"{ID}:cluster_mask"}],
                }

            w.json(f"assets/{ID}/items/{iid}.json", {"model": {
                "type": "minecraft:condition", "property": f"{ID}:cluster_full",
                "on_true": cluster_model("matter_cluster_full", "mattercluster_full"),
                "on_false": cluster_model(iid, "mattercluster"),
            }})
            return
        tex_layers = layers or cosmic_item_layers.get(iid) or [texture]
        textures = {f"layer{i}": f"{ID}:item/{t}" for i, t in enumerate(tex_layers)}
        w.json(f"assets/{ID}/models/item/{iid}.json", {"parent": parent, "textures": textures})
        if iid in halo_specs:
            halo_sprite, spread, color, pulse = halo_specs[iid]
            special = {
                "type": f"{ID}:halo_item",
                "model": f"{ID}:item/{iid}",
                "halo_sprite": halo_sprite,
                "halo_size": spread,
                "halo_color": color,
                "pulse": pulse,
            }
            if tints:
                # Pass unsigned 0xAARRGGBB values to the special renderer.
                special["tints"] = [t & 0xFFFFFFFF for t in tints]
            w.json(f"assets/{ID}/items/{iid}.json", {
                "model": {
                    "type": "minecraft:special",
                    "base": f"{ID}:item/{iid}",
                    "model": special,
                }
            })
        else:
            model = {"type": "minecraft:model", "model": f"{ID}:item/{iid}"}
            if tints:
                model["tints"] = [{"type": "minecraft:constant", "value": t} for t in tints]
            w.json(f"assets/{ID}/items/{iid}.json", {"model": model})

    def item_content(iid, template, rarity, components=None, **props):
        item = {"template": template, "rarity": RARITY[rarity], **props}
        if iid in IMMORTAL_ITEMS:
            components = {**(components or {}), "minecraft:damage_resistant": {"types": "#minecraft:is_fire"}}
        if components:
            item["components"] = components
        w.json(f"data/{ID}/sunrise/item/{iid}.json", item)

    for name, rarity, _ in RESOURCES:
        item_content(name, "minecraft:diamond", rarity)
        item_files(name, f"resource_{name}")
    for s, fg, bg in SINGULARITIES:
        rarity = "cosmic" if s == "clay" else "uncommon"
        w.json(f"data/{ID}/sunrise/item/{s}_singularity.json",
               {"template": "minecraft:diamond", "rarity": RARITY[rarity]})
        # Pass 0 is singularity2 in colors2, pass 1 singularity in colors (ItemSingularity.getColorFromItemStack).
        item_files(f"{s}_singularity", None, layers=["singularity2", "singularity"],
                   tints=[argb(bg), argb(fg)])
    for (iid, _, _, template, rarity, stack, texture, comps) in ITEMS:
        item_content(iid, template, rarity, comps, max_stack_size=stack)
        if iid == "infinity_bow":
            # Infinity Bow: standby + 3 pull frames (ItemBowInfinity.java: RAPID_FIRE_USE_DURATION = 13 ticks, gear/bow.rs),
            # each paired with its animated cosmic overlay sprite.
            bow_frames = [
                ("infinity_bow", "infinity_bow_standby", "cosmic_infinity_bow_standby"),
                ("infinity_bow_pulling_0", "infinity_bow_pulling_0", "cosmic_infinity_bow_pulling_0"),
                ("infinity_bow_pulling_1", "infinity_bow_pulling_1", "cosmic_infinity_bow_pulling_1"),
                ("infinity_bow_pulling_2", "infinity_bow_pulling_2", "cosmic_infinity_bow_pulling_2"),
            ]
            for model_name, base_tex, cosmic_tex in bow_frames:
                w.json(f"assets/{ID}/models/item/{model_name}.json", {
                    "parent": "minecraft:item/bow",
                    "textures": {
                        "layer0": f"{ID}:item/{base_tex}",
                        "layer1": f"{ID}:item/{cosmic_tex}",
                    },
                })
            w.json(f"assets/{ID}/items/infinity_bow.json", {
                "model": {
                    "type": "minecraft:condition",
                    "property": "minecraft:using_item",
                    "on_false": {"type": "minecraft:model", "model": f"{ID}:item/infinity_bow"},
                    "on_true": {
                        "type": "minecraft:range_dispatch",
                        "property": "minecraft:use_duration",
                        # ItemBowInfinity.getIcon: pull = getDrawProgress = ticks into the current 13-tick shot (the
                        # bow's on_use_tick resets the use every shot, so use_duration cycles 0..12). pull 0 is the
                        # standby icon, pull > 0 frame 0, pull > 13/3 frame 1, pull >= 26/3 frame 2.
                        "entries": [
                            {"threshold": 1, "model": {"type": "minecraft:model", "model": f"{ID}:item/infinity_bow_pulling_0"}},
                            {"threshold": 5, "model": {"type": "minecraft:model", "model": f"{ID}:item/infinity_bow_pulling_1"}},
                            {"threshold": 9, "model": {"type": "minecraft:model", "model": f"{ID}:item/infinity_bow_pulling_2"}},
                        ],
                        "fallback": {"type": "minecraft:model", "model": f"{ID}:item/infinity_bow"},
                    },
                }
            })
        elif iid == "fractured_ore":
            write_fractured_ore_models(w)
        else:
            item_files(iid, texture, handheld=iid in HANDHELD)

    w.json(f"data/{ID}/tags/item/immortal_items.json", {"values": [a(i) for i in sorted(IMMORTAL_ITEMS)]})
    w.json(f"data/{ID}/tags/item/music_discs.json", {"values": MUSIC_DISCS})
    w.json(f"data/{ID}/tags/item/singularities.json", {"values": [a(f"{s}_singularity") for s, *_ in SINGULARITIES]})
    for tag, values in C_TAGS.items():
        w.json(f"data/c/tags/item/{tag}.json", {"values": values})
    # c:ores and c:ores/<material> item & block tags for vanilla ores (used by Config.fractured).
    ores_by_mat = {}
    for mat, ore_id, _, _ in VANILLA_ORES:
        ores_by_mat.setdefault(mat, []).append(ore_id)
    for kind in ("item", "block"):
        for mat, ore_ids in sorted(ores_by_mat.items()):
            w.json(f"data/c/tags/{kind}/ores/{mat}.json", {"values": ore_ids})
        w.json(f"data/c/tags/{kind}/ores.json", {"values": [f"#c:ores/{mat}" for mat in sorted(ores_by_mat)]})

    # The creative tab (Avaritia.tab, its icon the Resource item: the Diamond Lattice), in registration order.
    tab = ([a(b) for b in ["double_craft", "triple_craft", "dire_crafting"]] + [a(r[0]) for r in RESOURCES] +
           [a(b) for b in ["crystal_matrix", "neutronium_block", "infinity_block", "neutron_collector",
                           "neutronium_compressor", "cluster_opener"]] +
           [a(f"{s}_singularity") for s, *_ in SINGULARITIES] +
           [a(i[0]) for i in ITEMS if i[0] not in CREATIVE_TAB_EXCLUDE])
    w.json(f"data/{ID}/sunrise/creative_tab/avaritia.json",
           {"title": "itemGroup.avaritia", "icon": a("diamond_lattice"), "items": tab})

    # The menu of the Dire (Extreme) Crafting Table: slot 0 the result, 1..81 the grid (TileEntityDireCrafting).
    w.json(f"data/{ID}/sunrise/menu/dire_crafting.json", {"slots": 82, "data_slots": 0, "results": [0]})
    # The compressed crafting tables' menu (ContainerCustomWorkbench, a ContainerWorkbench): 0..8 the 3x3 grid,
    # crafting as vanilla's table does, 9 the result.
    w.json(f"data/{ID}/sunrise/menu/compressed_crafting.json",
           {"slots": 10, "data_slots": 0, "crafting": {"grid": 0, "size": 3, "result": 9}})
    # The machines' menus: ContainerNeutron (slot 0 the neutrons), ContainerCompressor (0 the input, 1 the output;
    # progress and target as two 15-bit halves each) and the cluster opener's panel (0 the cluster, 1 the output).
    w.json(f"data/{ID}/sunrise/menu/neutron_collector.json", {"slots": 1, "data_slots": 0, "results": [0]})
    w.json(f"data/{ID}/sunrise/menu/neutronium_compressor.json",
           {"slots": 2, "data_slots": 4, "results": [1], "inputs": [0]})
    w.json(f"data/{ID}/sunrise/menu/cluster_opener.json", {"slots": 2, "data_slots": 0, "results": [1], "inputs": [0]})

    # Recipes.
    for name, result, count, pattern, key in GRID:
        r = {"type": "minecraft:crafting_shaped", "category": "misc", "pattern": pattern,
             "key": {k: ingredient(v) for k, v in key.items()}, "result": {"id": result}}
        if count != 1:
            r["result"]["count"] = count
        if name not in CRAFTING_ONLY_RECIPES:
            r = conditioned(r, NOT_CRAFTING_ONLY)
        w.json(f"data/{ID}/recipe/{name}.json", r)
    # Grinder.lastMinuteChanges' `smashysmashy`: any music disc makes eight Record Fragments (gated like the catalyst
    # that uses them).
    w.json(f"data/{ID}/recipe/record_fragment.json", conditioned(
        {"type": "minecraft:crafting_shapeless", "category": "misc", "ingredients": [f"#{ID}:music_discs"],
         "result": {"id": a("record_fragment"), "count": 8}}, NOT_CRAFTING_ONLY))
    for name, result, pattern, key, comps in EXTREME_SHAPED:
        res = {"id": result}
        if comps:
            res["components"] = comps
        r = {"type": f"{ID}:extreme_shaped", "pattern": pattern, "key": key, "result": res}
        if name == "endest_pearl":
            # Config.endStone off: the same pattern without its end stone.
            alt = dict(r)
            alt["key"] = {k: v for k, v in key.items() if k != "E"}
            alt["pattern"] = [row.replace("E", " ") for row in pattern]
            w.json(f"data/{ID}/recipe/extreme/{name}_without_end_stone.json", conditioned(
                alt, NOT_CRAFTING_ONLY, {"type": f"{ID}:config", "option": "endStone", "value": False}))
            r = conditioned(r, {"type": f"{ID}:config", "option": "endStone", "value": True})
        w.json(f"data/{ID}/recipe/extreme/{name}.json", conditioned(r, NOT_CRAFTING_ONLY))
    catalyst = [{"ingredient": x} for x in CATALYST_FIXED] + [
        {"ingredient": x, "only_if_tag_has_members": t} for x, t in CATALYST_OPTIONAL]
    w.json(f"data/{ID}/recipe/extreme/infinity_catalyst.json", conditioned(
        {"type": f"{ID}:extreme_shapeless", "ingredients": catalyst, "result": {"id": a("infinity_catalyst")}},
        NOT_CRAFTING_ONLY))
    for food_id, kinds in FOOD.items():
        makes, inputs = food_recipe(kinds)
        res = {"id": a(food_id)}
        if makes != 1:
            res["count"] = makes
        w.json(f"data/{ID}/recipe/extreme/{food_id}.json", conditioned(
            {"type": f"{ID}:extreme_shapeless", "ingredients": [{"ingredient": x} for x in inputs], "result": res},
            NOT_CRAFTING_ONLY, {"type": f"{ID}:config", "option": "boringFood", "value": False}))
        w.json(f"data/{ID}/recipe/extreme/{food_id}_boring.json", conditioned(
            {"type": f"{ID}:extreme_shapeless", "ingredients": [{"ingredient": x} for x in BORING_FOOD[food_id]],
             "result": {"id": a(food_id)}},
            NOT_CRAFTING_ONLY, {"type": f"{ID}:config", "option": "boringFood", "value": True}))
    for s, cost, inp, option in COMPRESSOR:
        r = {"type": f"{ID}:compressor", "ingredient": inp, "cost": cost, "result": {"id": a(f"{s}_singularity")}}
        conds = [NOT_CRAFTING_ONLY]
        if option:
            conds.append({"type": f"{ID}:config", "option": option, "value": True})
        r = conditioned(r, *conds)
        w.json(f"data/{ID}/recipe/compressor/{s}_singularity.json", r)
        if s in GTNH_COSTS:
            w.json(f"{GTNH_PACK}/data/{ID}/recipe/compressor/{s}_singularity.json", {**r, "cost": GTNH_COSTS[s]})
    write_gtnh_pack(w)
    # ItemFracturedOre smelting/blasting recipes (gated on Config.fractured and not craftingOnly).
    fractured_cond = {"type": f"{ID}:config", "option": "fractured", "value": True}
    for _, ore_id, result_id, xp in VANILLA_ORES:
        ore_path = ore_id.split(":", 1)[1]
        ing = {"type": f"{ID}:fractured_ore", "ore": ore_id}
        for kind, folder, time in [("minecraft:smelting", "smelting", 200), ("minecraft:blasting", "blasting", 100)]:
            r = conditioned({
                "type": kind,
                "category": "misc",
                "ingredient": ing,
                "result": {"id": result_id},
                "experience": xp,
                "cookingtime": time,
            }, NOT_CRAFTING_ONLY, fractured_cond)
            w.json(f"data/{ID}/recipe/{folder}/fractured_{ore_path}.json", r)

    # Advancements.
    for name, icon, parent, trigger in ADVANCEMENTS:
        items = trigger if isinstance(trigger, str) else trigger
        crit = {"items": [{"items": items if isinstance(items, str) else (items[0] if len(items) == 1 else items)}]}
        adv = {"display": {"icon": {"id": icon}, "title": {"translate": f"advancements.{ID}.{name}.title"},
                           "description": {"translate": f"advancements.{ID}.{name}.description"}},
               "criteria": {"has": {"trigger": "minecraft:inventory_changed", "conditions": crit}}}
        if name == "catalyst":
            # Keep the criterion ID so worlds with the earlier advancement retain progress.
            adv["criteria"] = {"has": {"trigger": "minecraft:impossible"}}
        if parent:
            adv["parent"] = f"{ID}:{parent}"
        else:
            adv["display"]["background"] = "minecraft:block/obsidian"
            adv["display"]["announce_to_chat"] = True
        w.json(f"data/{ID}/advancement/{name}.json", adv)


# ---------------------------------------------------------------------------------------------------------------
# alpha.3, the Infinity gear's data (the Rust is in src/gear/).

# DamageSourceInfinitySword ("infinity"): the sword's execution (setHealth(0) + onDeath: through everything) and its
# 4-damage hit on a player in full Infinity armour (setDamageBypassesArmor). isDifficultyScaled false.
DAMAGE_TYPES = {
    "infinity": ["bypasses_invulnerability", "bypasses_armor", "bypasses_shield", "bypasses_effects",
                 "bypasses_resistance", "bypasses_enchantments", "bypasses_cooldown"],
    "infinity_hit": ["bypasses_armor", "bypasses_cooldown"],
}

# Java's Materials as block tags.
GEAR_BLOCK_TAGS = {
    # ItemPickaxeInfinity.MATERIALS: rock, iron, ice, glass, piston, anvil, grass, ground, sand, snow, craftedSnow,
    # clay. Bedrock and end portal frames are rock in 1.7: the hammer breaks them.
    "hammer_mineable": ["#minecraft:mineable/pickaxe", "#minecraft:mineable/shovel", "#minecraft:ice",
                        {"id": "#c:glass_blocks", "required": False}, {"id": "#c:glass_panes", "required": False},
                        "minecraft:glowstone", "minecraft:bedrock", "minecraft:end_portal_frame"],
    # ToolHelper.materialsAxe: coral (no 1.7 block), leaves, plants, wood, vine.
    "axe_mineable": ["#minecraft:mineable/axe", "#minecraft:leaves", "#minecraft:flowers", "#minecraft:saplings",
                     "#minecraft:crops", "minecraft:short_grass", "minecraft:tall_grass", "minecraft:fern",
                     "minecraft:large_fern", "minecraft:dead_bush", "minecraft:vine", "minecraft:sugar_cane",
                     "minecraft:lily_pad", "minecraft:brown_mushroom", "minecraft:red_mushroom",
                     "minecraft:nether_wart"],
    # LudicrousEvents.isGarbageBlock: ore names cobblestone, stone, netherrack.
    "destroyer_harvestable": [{"id": "#c:cobblestones", "required": False}, {"id": "#c:stones", "required": False},
                              {"id": "#c:netherracks", "required": False}, "minecraft:cobblestone",
                              "minecraft:stone", "minecraft:netherrack"],
}
# LudicrousEvents.trash: ore names dirt, sand, gravel, cobblestone, netherrack.
GEAR_ITEM_TAGS = {
    "destroyer_trash": ["minecraft:dirt", {"id": "#c:sands", "required": False},
                        {"id": "#c:gravels", "required": False}, {"id": "#c:cobblestones", "required": False},
                        {"id": "#c:netherracks", "required": False}, "minecraft:sand", "minecraft:gravel",
                        "minecraft:cobblestone", "minecraft:netherrack"],
}

# getIcon: the hammer and destroyer icons, by the tools' custom model data flag the Rust sets with the mode.
MODE_MODELS = {"infinity_pickaxe": "infinity_hammer", "infinity_shovel": "infinity_destroyer"}


def write_gear(w):
    by_tag = {}
    for name, tags in DAMAGE_TYPES.items():
        for variant in range(5):
            suffix = f"_{variant}" if variant else ""
            message = f"infinity.{variant}" if variant else "infinity"
            w.json(f"data/{ID}/damage_type/{name}{suffix}.json",
                   {"message_id": message, "scaling": "never", "exhaustion": 0.0})
            for tag in tags:
                by_tag.setdefault(tag, []).append(a(f"{name}{suffix}"))
    for t, values in sorted(by_tag.items()):
        w.json(f"data/minecraft/tags/damage_type/{t}.json", {"values": values})
    for name, values in GEAR_BLOCK_TAGS.items():
        w.json(f"data/{ID}/tags/block/{name}.json", {"values": values})
    for name, values in GEAR_ITEM_TAGS.items():
        w.json(f"data/{ID}/tags/item/{name}.json", {"values": values})
    for tool, mode in MODE_MODELS.items():
        w.json(f"assets/{ID}/models/item/{mode}.json",
               {"parent": "minecraft:item/handheld", "textures": {"layer0": f"{ID}:item/{mode}"}})
        w.json(f"assets/{ID}/items/{tool}.json", {"model": {
            "type": "minecraft:condition", "property": "minecraft:custom_model_data", "index": 0,
            "on_true": {"type": "minecraft:model", "model": f"{ID}:item/{mode}"},
            "on_false": {"type": "minecraft:model", "model": f"{ID}:item/{tool}"}}})
    # Achievements.creative_kill (its icon the player head, skull meta 3): given by the sword in Rust.
    w.json(f"data/{ID}/advancement/creative_kill.json", {
        "parent": f"{ID}:crystal_matrix",
        "display": {"icon": {"id": "minecraft:player_head"}, "title": {"translate": f"advancements.{ID}.creative_kill.title"},
                    "description": {"translate": f"advancements.{ID}.creative_kill.description"},
                    "frame": "challenge", "hidden": True},
        "criteria": {"killed_a_creative_player": {"trigger": "minecraft:impossible"}}})


def argb(rgb):
    v = 0xFF000000 | rgb
    return v - (1 << 32)  # a signed int, as 26.3 reads it


# ---------------------------------------------------------------------------------------------------------------
# MAPPING.md: 1.7 id:meta -> 26.3 id.
def mapping_md():
    rows = []
    for b in BLOCKS:
        rows.append((f"Avaritia:{b[1]}", b[2], a(b[0]), b[3]))
    for meta, (name, *_ ) in enumerate(RESOURCES):
        rows.append(("Avaritia:Resource", meta, a(name), name))
    for meta, (s, *_ ) in enumerate(SINGULARITIES):
        rows.append(("Avaritia:Singularity", meta, a(f"{s}_singularity"), f"{s} singularity"))
    for i in ITEMS:
        rows.append((f"Avaritia:{i[1]}", 0, a(i[0]), i[0]))
    en = convert_lang(read_lang(os.path.join(ORIG, "lang", "en_US.lang")))
    out = [
        "# 1.7.10 ids to 26.3 ids",
        "",
        "Avaritia 1.7.10 registered some ids with metadata variants; 26.3 has no metadata, so each variant is its own",
        "id. There is no world conversion (old worlds are not brought over): this table is for players, guides and",
        "recipe authors. Written by `tools/make_content.py`.",
        "",
        "| 1.7.10 id | meta | 26.3 id | Name (en_us) |",
        "|---|---:|---|---|",
    ]
    for old, meta, new, _ in rows:
        path = new.split(":")[1]
        name = en.get(f"block.{ID}.{path}") or en.get(f"item.{ID}.{path}") or ""
        out.append(f"| `{old}` | {meta} | `{new}` | {name} |")
    out += [
        "",
        "Not registered by this port: `Avaritia:Akashic_Record`, `Avaritia:Orb_Armok`, the combs and `beesource`,",
        "`Avaritia:big_pearl`, `Avaritia:Infinitato` and the Botania flowers: they belong to the Thaumcraft, Blood Magic,",
        "Forestry and Botania compat modules, which wait until those mods exist on Sunrise.",
        "",
    ]
    return "\n".join(out)


# ---------------------------------------------------------------------------------------------------------------
# Self-checks.
# ---- JEI-Sunrise (Joeypc6/JEI-Sunrise, mod id `jei` 0.5.x): its data-driven API, files under assets/<ns>/jei/.
# The built-in JEI of Sunrise Dev 814d486 never reads them (src/panel.rs is that one's plugin). The categories here
# carry the tab's title, icon and catalysts only: their cards are worked out at run time (src/jei_cards.rs, with the
# server's costs and material switches), so no `slots`, and JEI-Sunrise reads no recipes from these files.
JEI_CATEGORIES = [
    # (file name, category id, title key, catalysts; the first is the tab's icon)
    ("extreme_crafting", f"{ID}:extreme_crafting", "crafting.extreme", [a("dire_crafting")]),
    ("compressor", f"{ID}:compressor", "crafting.extreme_compression", [a("neutronium_compressor")]),
]
# JEI's Information pages (src/panel.rs `INFO`): one per item, its text a translation key.
JEI_INFO = ["neutron_collector", "matter_cluster", "endest_pearl", "cluster_opener"]
# The keys JEI-Sunrise's file reader (`provider.rs`) reads; anything else would be ignored without a word.
JEI_CATEGORY_KEYS = {"id", "title", "icon", "catalysts", "recipe_type", "recipes", "size", "arrow", "shapeless",
                     "background", "slots", "fluids", "texts", "animations"}
JEI_INFO_KEYS = {"items", "text"}


def write_jei(w):
    for name, cid, title, catalysts in JEI_CATEGORIES:
        w.json(f"assets/{ID}/jei/categories/{name}.json",
               {"id": cid, "title": title, "icon": catalysts[0], "catalysts": catalysts})
    for path in JEI_INFO:
        w.json(f"assets/{ID}/jei/info/{path}.json", {"items": [a(path)], "text": [f"jei.{ID}.info.{path}"]})


def jei_file_errors(root, known_items, en):
    """The jei/ files against JEI-Sunrise 0.5.8's reader (`src/provider.rs`): a category's id, title and icon are
    strings, its catalysts a list of item ids; with no `slots`, `fluids` or `texts` it makes no cards of its own (the
    Rust API fills it). An information file names items and lines. Every item is ours, every key in en_us."""
    errors = []
    base = os.path.join(root, "assets", ID, "jei")
    ids = []
    for kind in ("categories", "info"):
        folder = os.path.join(base, kind)
        for name in sorted(os.listdir(folder)) if os.path.isdir(folder) else []:
            where = f"jei/{kind}/{name}"
            with open(os.path.join(folder, name), encoding="utf-8") as f:
                v = json.load(f)
            if not isinstance(v, dict):
                errors.append(f"{where}: not a JSON object")
                continue
            keys = JEI_CATEGORY_KEYS if kind == "categories" else JEI_INFO_KEYS
            if set(v) - keys:
                errors.append(f"{where}: keys JEI-Sunrise does not read: {sorted(set(v) - keys)}")
            items = v.get("catalysts", []) + [v["icon"]] if kind == "categories" else v.get("items", [])
            texts = [v.get("title")] if kind == "categories" else v.get("text", [])
            if not items or not all(isinstance(i, str) and i in known_items for i in items):
                errors.append(f"{where}: items {items} are not all Avaritia items")
            if not texts or not all(isinstance(t, str) and t in en for t in texts):
                errors.append(f"{where}: texts {texts} are not all en_us keys")
            if kind == "categories":
                if not isinstance(v.get("id"), str) or not re.fullmatch(r"[a-z0-9_]+:[a-z0-9_/]+", v["id"]):
                    errors.append(f"{where}: id {v.get('id')!r} is not a namespaced id")
                ids.append(v.get("id"))
                if any(k in v for k in ("slots", "fluids", "texts")):
                    errors.append(f"{where}: cards come from the Rust API (src/jei_cards.rs), not the file")
    if sorted(ids) != sorted(c[1] for c in JEI_CATEGORIES):
        errors.append(f"jei/categories: ids {ids} are not {[c[1] for c in JEI_CATEGORIES]}")
    return errors


def self_check(root):
    errors = []
    known_items = set()
    known_items |= {a(b) for b in BLOCK_IDS}
    known_items |= {a(r[0]) for r in RESOURCES}
    known_items |= {a(f"{s}_singularity") for s, *_ in SINGULARITIES}
    known_items |= {a(i[0]) for i in ITEMS}

    def check_ing(where, ing):
        if ing.startswith("#"):
            tag = ing[1:]
            if tag.startswith("c:") and tag[2:] not in C_TAGS:
                errors.append(f"{where}: c: tag {tag} is not shipped")
        elif ing.startswith(f"{ID}:") and ing not in known_items:
            errors.append(f"{where}: unknown item {ing}")
        elif ":" not in ing:
            errors.append(f"{where}: ingredient {ing} has no namespace")

    for name, result, count, pattern, key in GRID:
        if len({len(r) for r in pattern}) != 1 or len(pattern) > 3 or len(pattern[0]) > 3:
            errors.append(f"grid {name}: pattern is not a rectangle of at most 3x3")
        for k, v in key.items():
            check_ing(f"grid {name}", v)
        used = set("".join(pattern)) - {" "}
        if used != set(key):
            errors.append(f"grid {name}: keys {sorted(key)} != pattern symbols {sorted(used)}")
    for name, result, pattern, key, _ in EXTREME_SHAPED:
        if len({len(r) for r in pattern}) != 1 or len(pattern) > 9 or len(pattern[0]) > 9:
            errors.append(f"extreme {name}: pattern is not a rectangle of at most 9x9")
        used = set("".join(pattern)) - {" "}
        if used != set(key):
            errors.append(f"extreme {name}: keys {sorted(key)} != pattern symbols {sorted(used)}")
        for v in key.values():
            check_ing(f"extreme {name}", v)
        if result not in known_items:
            errors.append(f"extreme {name}: unknown result {result}")
    for x in CATALYST_FIXED + [x for x, _ in CATALYST_OPTIONAL]:
        check_ing("catalyst", x)
    if len(CATALYST_FIXED) + len(CATALYST_OPTIONAL) > 81:
        errors.append("catalyst: more inputs than the 81 cells")
    for food_id, kinds in FOOD.items():
        makes, inputs = food_recipe(kinds)
        if len(inputs) > 81:
            errors.append(f"{food_id}: {len(inputs)} inputs do not fit the 81 cells")
        for x in inputs + BORING_FOOD[food_id]:
            check_ing(food_id, x)
    # Mincer's arithmetic, against the Java for known cases.
    if food_recipe(["x"] * 9)[0] != 1 or food_recipe(["x"] * 4) != (1, [a("neutron_pile")] + ["x"] * 8):
        errors.append("food_recipe does not follow Mincer")
    if food_recipe(["x"] * 3)[0] != 1 or food_recipe(["x"] * 80)[0] != 9:
        errors.append("food_recipe rounding does not follow Math.round")

    # Every model's textures exist.
    for dirpath, _, files in os.walk(os.path.join(root, "assets", ID, "models")):
        for name in files:
            with open(os.path.join(dirpath, name), encoding="utf-8") as f:
                model = json.load(f)
            for t in model.get("textures", {}).values():
                if isinstance(t, dict):
                    t = t["sprite"]
                ns, path = t.split(":")
                png = os.path.join(root, "assets", ns, "textures", path + ".png")
                if ns == ID and not os.path.exists(png):
                    errors.append(f"model {name}: texture {t} missing")
    # Every item and block has an en_us name, a model and an items/ file.
    with open(os.path.join(root, "assets", ID, "lang", "en_us.json"), encoding="utf-8") as f:
        en = json.load(f)
    for iid in sorted(known_items):
        path = iid.split(":")[1]
        key = f"block.{ID}.{path}" if path in BLOCK_IDS else f"item.{ID}.{path}"
        if key not in en:
            errors.append(f"{iid}: no en_us name ({key})")
        if not os.path.exists(os.path.join(root, "assets", ID, "items", f"{path}.json")):
            errors.append(f"{iid}: no items/{path}.json")
    errors += jei_file_errors(root, known_items, en)
    for r in RESOURCES:
        if r[2] and r[2] not in en:
            errors.append(f"{r[0]}: tooltip {r[2]} missing from en_us")
    # Every texture with an .mcmeta has its .png beside it.
    for dirpath, _, files in os.walk(os.path.join(root, "assets", ID, "textures")):
        for name in files:
            if name.endswith(".mcmeta") and name[:-7] not in files:
                errors.append(f"{name}: no png beside it")
            elif name.endswith(".mcmeta"):
                errors += mcmeta_errors(os.path.join(dirpath, name))
    # Every lang file parses and its keys are a subset of en_us's.
    for new in LANGS.values():
        with open(os.path.join(root, "assets", ID, "lang", f"{new}.json"), encoding="utf-8") as f:
            other = json.load(f)
        extra = set(other) - set(en)
        if extra:
            errors.append(f"{new}: keys not in en_us: {sorted(extra)[:5]}")
    return errors


def png_size(path):
    """A PNG's width and height, from its IHDR chunk."""
    with open(path, "rb") as f:
        head = f.read(24)
    return int.from_bytes(head[16:20], "big"), int.from_bytes(head[20:24], "big")


def mcmeta_errors(path):
    """The `.mcmeta` is strict JSON and its animation's frames exist in the strip beside it (square frames, as
    the originals are, unless `width`/`height` say otherwise)."""
    name = os.path.basename(path)
    try:
        with open(path, encoding="utf-8") as f:
            meta = json.load(f)
    except ValueError as e:
        return [f"{name}: not strict JSON ({e})"]
    anim = meta.get("animation")
    if anim is None:
        return []
    w, h = png_size(path[:-7])
    fw, fh = anim.get("width", min(w, h)), anim.get("height", min(w, h))
    count = (w // fw) * (h // fh)
    if w % fw or h % fh:
        return [f"{name}: {w}x{h} is not a whole number of {fw}x{fh} frames"]
    bad = [i for i in (x["index"] if isinstance(x, dict) else x for x in anim.get("frames", [])) if not 0 <= i < count]
    return [f"{name}: frames {bad} past the strip's {count}"] if bad else []


def tree(root):
    out = {}
    for d in OUT_DIRS:
        for dirpath, _, files in os.walk(os.path.join(root, d)):
            for name in files:
                p = os.path.join(dirpath, name)
                with open(p, "rb") as f:
                    out[os.path.relpath(p, root)] = f.read()
    return out


def main():
    check = "--check" in sys.argv[1:]
    with tempfile.TemporaryDirectory() as tmp:
        w = Writer(tmp)
        write_all(w)
        write_gear(w)
        write_jei(w)
        mapping = mapping_md()
        errors = self_check(tmp)
        if errors:
            for e in errors:
                print("self-check:", e)
            sys.exit(1)
        new = tree(tmp)
        if check:
            old = tree(HERE)
            changed = sorted(k for k in set(new) | set(old) if new.get(k) != old.get(k))
            with open(os.path.join(HERE, "MAPPING.md"), encoding="utf-8") as f:
                if f.read() != mapping:
                    changed.append("MAPPING.md")
            if changed:
                print(f"{len(changed)} generated files differ from tools/make_content.py's output, e.g.:")
                for c in changed[:10]:
                    print("  ", c)
                sys.exit(1)
            print(f"make_content --check: {len(new)} generated files match; self-checks passed.")
            # The extreme recipes against the Java source (skips itself when ref/ is missing).
            rc = subprocess.run([sys.executable, "-I", os.path.join(HERE, "tools", "compare_extreme.py")]).returncode
            if rc:
                sys.exit(rc)
            return
        for d in OUT_DIRS:
            shutil.rmtree(os.path.join(HERE, d), ignore_errors=True)
        for rel, data in new.items():
            path = os.path.join(HERE, rel)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "wb") as f:
                f.write(data)
        with open(os.path.join(HERE, "MAPPING.md"), "w", encoding="utf-8", newline="\n") as f:
            f.write(mapping)
        print(f"make_content: wrote {len(new)} files and MAPPING.md; self-checks passed.")


if __name__ == "__main__":
    main()
