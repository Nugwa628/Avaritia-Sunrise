# 1.7.10 ids to 26.3 ids

Avaritia 1.7.10 registered some ids with metadata variants; 26.3 has no metadata, so each variant is its own
id. There is no world conversion (old worlds are not brought over): this table is for players, guides and
recipe authors. Written by `tools/make_content.py`.

| 1.7.10 id | meta | 26.3 id | Name (en_us) |
|---|---:|---|---|
| `Avaritia:Double_Craft` | 0 | `avaritia:double_craft` | Compressed Crafting Table |
| `Avaritia:Triple_Craft` | 0 | `avaritia:triple_craft` | Double Compressed Crafting Table |
| `Avaritia:Dire_Crafting` | 0 | `avaritia:dire_crafting` | Dire Crafting Table |
| `Avaritia:Crystal_Matrix` | 0 | `avaritia:crystal_matrix` | Crystal Matrix |
| `Avaritia:Resource_Block` | 0 | `avaritia:neutronium_block` | Cosmic Neutronium Block |
| `Avaritia:Resource_Block` | 1 | `avaritia:infinity_block` | Infinity Block |
| `Avaritia:Neutron_Collector` | 0 | `avaritia:neutron_collector` | Neutron Collector |
| `Avaritia:Neutronium_Compressor` | 0 | `avaritia:neutronium_compressor` | Neutronium Compressor |
| `Avaritia:cluster_opener` | 0 | `avaritia:cluster_opener` | Matter Cluster Decompressor |
| `Avaritia:Resource` | 0 | `avaritia:diamond_lattice` | Diamond Lattice |
| `Avaritia:Resource` | 1 | `avaritia:crystal_matrix_ingot` | Crystal Matrix Ingot |
| `Avaritia:Resource` | 2 | `avaritia:neutron_pile` | Pile of Cosmic Neutrons |
| `Avaritia:Resource` | 3 | `avaritia:neutron_nugget` | Cosmic Neutronium Nugget |
| `Avaritia:Resource` | 4 | `avaritia:neutronium_ingot` | Cosmic Neutronium Ingot |
| `Avaritia:Resource` | 5 | `avaritia:infinity_catalyst` | Infinity Catalyst |
| `Avaritia:Resource` | 6 | `avaritia:infinity_ingot` | Infinity Ingot |
| `Avaritia:Resource` | 7 | `avaritia:record_fragment` | Record Fragment |
| `Avaritia:Resource` | 8 | `avaritia:starfuel` | Star Fuel |
| `Avaritia:Resource` | 9 | `avaritia:neutronium_gear` | Neutronium Gear |
| `Avaritia:Singularity` | 0 | `avaritia:iron_singularity` | Iron Singularity |
| `Avaritia:Singularity` | 1 | `avaritia:gold_singularity` | Golden Singularity |
| `Avaritia:Singularity` | 2 | `avaritia:lapis_singularity` | Lapis Singularity |
| `Avaritia:Singularity` | 3 | `avaritia:redstone_singularity` | Redstone Singularity |
| `Avaritia:Singularity` | 4 | `avaritia:quartz_singularity` | Nether Quartz Singularity |
| `Avaritia:Singularity` | 5 | `avaritia:copper_singularity` | Copper Singularity |
| `Avaritia:Singularity` | 6 | `avaritia:tin_singularity` | Tin Singularity |
| `Avaritia:Singularity` | 7 | `avaritia:lead_singularity` | Leaden Singularity |
| `Avaritia:Singularity` | 8 | `avaritia:silver_singularity` | Silver Singularity |
| `Avaritia:Singularity` | 9 | `avaritia:nickel_singularity` | Nickel Singularity |
| `Avaritia:Singularity` | 10 | `avaritia:enderium_singularity` | Enderium Singularity |
| `Avaritia:Singularity` | 11 | `avaritia:clay_singularity` | Clay Singularity |
| `Avaritia:Ultimate_Stew` | 0 | `avaritia:ultimate_stew` | Ultimate Stew |
| `Avaritia:Cosmic_Meatballs` | 0 | `avaritia:cosmic_meatballs` | Cosmic Meatballs |
| `Avaritia:Endest_Pearl` | 0 | `avaritia:endest_pearl` | Endest Pearl |
| `Avaritia:Matter_Cluster` | 0 | `avaritia:matter_cluster` | Matter Cluster |
| `Avaritia:Skull_Sword` | 0 | `avaritia:skull_sword` | Skullfire Sword |
| `Avaritia:Infinity_Pickaxe` | 0 | `avaritia:infinity_pickaxe` | World Breaker |
| `Avaritia:Infinity_Sword` | 0 | `avaritia:infinity_sword` | Sword of the Cosmos |
| `Avaritia:Infinity_Shovel` | 0 | `avaritia:infinity_shovel` | Planet Eater |
| `Avaritia:Infinity_Axe` | 0 | `avaritia:infinity_axe` | Nature's Ruin |
| `Avaritia:Infinity_Bow` | 0 | `avaritia:infinity_bow` | Longbow of the Heavens |
| `Avaritia:Infinity_Helm` | 0 | `avaritia:infinity_helm` | Infinity Helmet |
| `Avaritia:Infinity_Chest` | 0 | `avaritia:infinity_chest` | Infinity Breastplate |
| `Avaritia:Infinity_Pants` | 0 | `avaritia:infinity_pants` | Infinity Pants |
| `Avaritia:Infinity_Shoes` | 0 | `avaritia:infinity_shoes` | Infinity Boots |

Not registered by this port: `Avaritia:Fractured_Ore` (off by default, `Config.fractured`; it needs other
mods' ores), `Avaritia:Akashic_Record`, `Avaritia:Orb_Armok`, the combs and `beesource`, `Avaritia:big_pearl`,
`Avaritia:Infinitato` and the Botania flowers: they belong to the Thaumcraft, Blood Magic, Forestry and Botania
compat modules, which wait until those mods exist on Sunrise.
