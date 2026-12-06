# GTNH compressor costs (optional data pack)

Written by `tools/make_content.py`; do not edit by hand.

Avaritia for Sunrise ships standalone Avaritia's Neutronium Compressor counts (SpitefulFox Avaritia 1.13). This data
pack swaps in the larger counts of the GTNH fork (GTNH Avaritia 1.100) for a server that wants that grind. It replaces
the ten recipes below at the same ids, with the same ingredients and config conditions, so the material switches,
`craftingOnly` and the `[balance]` options in `config/avaritia.toml` apply on top of it as usual. Enderium is not in
the pack: both builds use 608.

| Recipe | Default (standalone) | This pack (GTNH) |
| --- | ---: | ---: |
| `avaritia:compressor/iron_singularity` | 400 | 7296 |
| `avaritia:compressor/gold_singularity` | 200 | 1215 |
| `avaritia:compressor/lapis_singularity` | 400 | 1215 |
| `avaritia:compressor/redstone_singularity` | 500 | 7296 |
| `avaritia:compressor/quartz_singularity` | 300 | 1215 |
| `avaritia:compressor/copper_singularity` | 400 | 3648 |
| `avaritia:compressor/tin_singularity` | 400 | 3648 |
| `avaritia:compressor/lead_singularity` | 300 | 3648 |
| `avaritia:compressor/silver_singularity` | 300 | 7296 |
| `avaritia:compressor/nickel_singularity` | 400 | 3648 |

## Install

Copy the `gtnh-costs` folder into the world's `datapacks/` folder (`<world>/datapacks/gtnh-costs/`), then run
`/reload` or restart the server. `/datapack list` shows it as `file/gtnh-costs`; `/datapack disable "file/gtnh-costs"`
goes back to the default counts.

A compressor that is part-way through a singularity keeps its saved count. If the count is already at or above the
new target when the pack is turned off, the compressor finishes that singularity on its next tick (more than one if
the count covers several) and keeps the remainder.
