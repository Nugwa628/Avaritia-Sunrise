# Avaritia for Sunrise

The tree holds **1.100.0-alpha.2** (unreleased: no release is published). It targets Sunrise Dev
`dev-2026-12-02-814d486` on Minecraft 26.3.

> **This is an early alpha.** Parity with the original is **67%**: 133 of the 199 rows of the [parity audit](PARITY.md)
> are Same (checked in game or by unit test), 20 Differ on purpose, 39 are Untested, 3 are Missing (not portable: they
> need mods Sunrise does not have) and 4 are Engine-blocked. In game, at commit `36157ce`, all four suites pass
> (202, 95, 241 and 86 checks, none failed or skipped). Not yet checked or not written: the three machine screens'
> drawing, the helmet's, pants' and boots' effects, the halo, the armour model and the bow's pull frames, and the cosmic
> shader on inventory, hand and worn items (Engine-blocked at this pin). Nothing is released.

End-game crafting for [Sunrise](https://playsunrise.net) (Minecraft Java 26.3): the 9×9 Extreme Crafting Table,
neutronium, singularities, the Infinity Catalyst and Infinity gear.

A port of [Avaritia](https://github.com/GTNewHorizons/Avaritia) by SpitefulFox and TTFTCUTS, in the fork GT: New
Horizons maintains (1.7.10, version 1.100), licensed MIT like the original. See `LICENSE` and `NOTICE`.

## What exists in alpha.1

- The nine blocks, with the original's hardness, resistance, sounds and pickaxe level.
- The ten resources and the twelve singularities, with the original's textures and language files (English, German,
  Russian, Chinese).
- Ultimate Stew, Cosmic Meatballs, the Endest Pearl, the Matter Cluster, the five Infinity tools, the Skullfire
  Sword and the four Infinity armour pieces, as items with their recipes.
- The Dire Crafting Table: a 9×9 grid and its screen, with the original's 9×9 shaped and shapeless matching
  (anywhere in the grid, mirrored, optional catalyst entries). Its recipes are `avaritia:extreme_shaped` and
  `avaritia:extreme_shapeless` files.
- The Compressed and Double Compressed Crafting Tables, the Neutron Collector, the Neutronium Compressor and the
  Matter Cluster Decompressor as blocks (the three machines face the player who placed them).
- The `avaritia:compressor` recipe type and the eleven compressor recipes, as data.
- Seven advancements.
- Options in `config/avaritia.toml`: `craftingOnly`, `endStone`, `bedrockBreaker`, `boringFood`, `endestGriefing`,
  `endestTileGriefing`, `fast`, `stepUp`, `flashyAnimations` and the material switches `copper`, `tin`, `silver`,
  `lead`, `steel`, `nickel`, `enderium`. `craftingOnly`, `endStone` and the material switches choose which recipes
  load.

## Added in alpha.2

- **Machines.** The Neutron Collector makes a pile every 7111 ticks. The Neutronium Compressor accumulates blocks into
  a singularity (the eleven `avaritia:compressor` recipes, hoppers feeding the top, progress saved). The Matter
  Cluster Decompressor opens a cluster a stack at a time. Matter Clusters merge on pickup up to 16384. Their three
  menus and screens are written (not yet opened in game).
- **Infinity tools.** The World Breaker's hammer mode (sneak-use toggles it; a 16x15x16 area from a side face; drops
  packed into Matter Clusters; bedrock breaking), the Planet Eater's destroyer mode, Nature's Ruin's tree felling and
  area clearing, the Sword of the Cosmos (kills through totems, blocks while held), the Longbow of the Heavens (rapid
  fire, heaven arrows, a 35-arrow barrage) and the Skullfire Sword's wither skull drops.
- **Infinity armour.** Full-set damage and death immunity, night vision, water breathing and feeding, extinguishing,
  the breastplate's flight and effect removal, the boots' speed, jump and step.
- **Entities.** The Endest Pearl and the Gaping Void (pull, damage, block breaking, collapse), heaven-arrow rain, and
  immortal item drops.
- **Rendering.** The `universium` cosmic shader on dropped items, animated cosmic overlays on items and armour (the
  shader itself cannot run on inventory and hand items at this pin), halo and pulse, two-tint singularities,
  rainbow and SANIC text, the Infinity armour model with wings and the bow's pull frames.
- **Matter Cluster.** Right-click spills the contents in normal stacks; the tooltip shows the counter and, with shift,
  the contents; the names and the icon change at 16384.
- **Recipe panel.** NEI's Xtreme Crafting, Xtreme Shapeless and Neutronium Compressor handlers as categories of the
  built-in JEI (switch JEI on first; it is off by default at this pin), with the Dire Crafting Table and the compressor
  as workstations and click areas on their screens.
- **Fractured Ores** (`fractured = false` by default), **spawn protection and break vetoes** for the tools' secondary
  breaks and the Gaping Void (on a dedicated server), the **Compressed and Double Compressed Crafting Tables as 3x3
  stations**, the Sword of the Cosmos on other players, and other players' wings.
- Options now read and used: `bedrockBreaker`, `endestGriefing`, `endestTileGriefing`, `fast`, `stepUp`,
  `flashyAnimations`, `boringFood`, `skeletonTypes`, `fractured`, and the compressor's `costModifier` and `costMultiplier` (under `[balance]`).

The Differs that matter most: the compressor's cost base is 1, not GTNH's 0 (which made every singularity free);
the Longbow treats a use as let go 8 ticks after the last use click, because the engine sends no release for a use
the server began (the sword uses the game's own use and needs no workaround); heaven arrows are vanilla arrows
carrying a tag, because Sunrise has no arrow template; and spawn protection is rebuilt from the dedicated server's own
files, because the engine has no ask for it. See [PARITY.md](PARITY.md).

## What the in-game suites cover

The four suites launch the real game client (so they need the GPU the game does; the last also starts a dedicated
server with two clients), drive it through the pinned build's `sunrise-ctl`, and write a log under `tests/results/`.
At commit `36157ce` on Sunrise Dev `814d486` all four passed, with none failed or skipped.

**`tests/ingame.sh`** (alpha.1 content): 202 checks (`tests/results/ingame-36157ce.log`). It runs in creative mode on a
test-terrain world and checks:

- that every `avaritia:` texture loads, the nine blocks place from the player's hand and the three machines face the
  placer, all 37 items can be given;
- the Dire Crafting Table: it opens its 9x9 menu; all 19 extreme recipes craft their result (the Endest Pearl without
  end stone after a relaunch with `endStone = false`); a recipe one cell short gives nothing; a grid filled by clicks
  crafts; the Infinity Catalyst's optional entries follow the `copper` switch and tag members;
- the grid rules of the original's table: repair, remainders, shift-click and no free craft (see PARITY.md);
- that the blocks, their facing and a table's grid survive a save, quit and relaunch.

**`tests/ingame-next.sh`** (machines, gear, entities, rendering): 95 checks (`tests/results/ingame-next-36157ce.log`).
It runs mostly in survival and checks the collector, the compressor (including progress across a relaunch and a
relaunch with `costMultiplier = -1`), Matter Cluster merging, the opener, the hammer, the destroyer, tree felling, the
Skullfire Sword, the Sword of the Cosmos, the armour's immunity and flight, the Longbow's barrage, the Endest Pearl
and Gaping Void (and `endestGriefing = false`), and immortal items. It also takes screenshots
(`tests/results/screens/`).

**`tests/ingame-coverage.sh`** (the rows the two above leave open): 241 checks (`tests/results/ingame-coverage-36157ce.log`).
The nine blocks mined in survival with the right and the wrong tool (time, drop, sound), explosion resistance, the
Compressed Crafting Tables as 3x3 stations, every vanilla-grid recipe, Star Fuel, the Infinity tools' durability and
every gear attribute, the twelve singularities, the item names and tooltips in four languages, the advancements, and
`craftingOnly`, `boringFood` and the material switches (four launches).

**`tests/ingame-round2.sh`** (the round-2 features, four phases): 86 checks (`tests/results/ingame-round2-36157ce.log`).
The Matter Cluster's spill, names and tooltip, the compressor's shift-click, a broken opener, the sword's death
messages and tooltip, the breastplate's cure, the Gaping Void's fullscreen fade, the singularity tint, `skeletonTypes`,
Fractured Ores, the recipe panel with JEI switched on, and, on a dedicated server with an op and a non-op client, spawn
protection against the hammer, the sword on a creative player and on a player in full Infinity, and other players'
wings. Screenshots go to `tests/results/screens/round2/`.

Screenshots are observations; `PARITY.md` counts one as a pass only where the evidence file states what the shot must
show (and says `by eye`). Notes for each suite are in `tests/results/PARITY-evidence-*.md`.

To run them, with nothing else using the game directory, the control socket or (for the last) the server port:

```sh
tests/ingame.sh            # writes tests/results/ingame-<short commit>.log; exit status 1 on any FAIL
tests/ingame-next.sh       # writes tests/results/ingame-next-<short commit>.log and tests/results/screens/*.png
tests/ingame-coverage.sh   # writes tests/results/ingame-coverage-<short commit>.log and screens/coverage-*.png
tests/ingame-round2.sh     # writes tests/results/ingame-round2-<short commit>.log and screens/round2/*.png
PHASES="1 2" tests/ingame-round2.sh   # round 2 can run some of its phases only (default: 1 2 3 4)
```

Each launches the game itself (`ingame.sh` twice, `ingame-next.sh` three times, `ingame-coverage.sh` four times,
`ingame-round2.sh` three times and a dedicated server): the later launches check what the earlier one saved, with a
changed config. All use the `sunrise-ctl` of the pinned Sunrise Dev build. The environment variables `CTL`, `SOCK`,
`GAME_DIR`, `RESOURCES` and `WORLD` override their defaults (each suite has its own default socket, game directory
and world, and the world is deleted and made afresh each run; `ingame-round2.sh` also takes `SOCK2`, `SERVER_DIR`,
`PORT` and `PHASES`). Run one at a time. `python3 tools/parity_counts.py` counts the rows of `PARITY.md` by status.

## The W guide

With the optional GuideME library installed (mod id `guideme`, `^0.1`), hold
the mouse over any Avaritia item in a container screen and press **W** to open its page; `/guideme avaritia` opens the
guide's start page, and the main menu of `/guideme` lists it among the installed guides. The guide is files only
(`assets/avaritia/ae2guide/`, written by `tools/make_guide.py`, with no Rust link and nothing in `Cargo.toml`) and is
English. It covers getting started, the Dire Crafting Table and the extreme recipes, the compressor and the twelve
singularities, the Infinity Catalyst and Ingot, every tool and armour piece, the Endest Pearl and Gaping Void, the
Matter Cluster and its decompressor, Fractured Ores and the options. It is an addition of this port and is not counted
in the parity rows. Its drawing in game is not yet checked (no suite opens it); `tools/make_guide.py --check` is one of
the build gates below.

## What does not exist yet

- Not portable, so Missing in `PARITY.md`: the Thaumcraft, Botania and GregTech compatibility of the armour, the other
  compatibility switches, and AE2 fluid drops from the Matter Cluster Decompressor.
- The cosmic shader on inventory and hand items and on worn armour (Engine-blocked at this pin: the workaround is
  animated overlay sprites, whose look has not been confirmed), and distinct Heaven Arrow entities (Engine-blocked:
  vanilla arrows carry a tag instead).
- Checks still to run (Untested rows): the three machine screens' drawing, the collector's and decompressor's menus,
  the armour's night vision, water breathing, extinguishing, death immunity and boots, hammer knockback, the bedrock
  breaker and the clearing sneak-use, the halo and pulse, the armour model and the bow's pull frames, the sword on
  bosses, `endestTileGriefing`, and the recipe panel with a changed option.
- Deliberately different (Differs): see PARITY.md for each, among them the compressor's cost base, the opener's one
  stack at a time, spawn protection rebuilt from the server's files, the Longbow's 8-tick release, and the recipe panel
  reading the client's config on a dedicated server.

## Singularities with no source item on a plain Sunrise install

Avaritia's recipes take other mods' metal blocks. As in the other Sunrise ports, those become `c:` tags, and a tag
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

The Infinity Catalyst's recipe takes each material's singularity only when its tag has members, as the original did
for the materials it found. Steel, dark steel and compressed iron have empty tags too. The `Gregorizer` recipes (the
original's GregTech mode) wait for a GregTech port. GTNH's own extreme recipes, which NewHorizonsCoreMod adds, are not
Avaritia's and are not included.

## Differences

Differences from the original are listed in [PARITY.md](PARITY.md), changes in the [changelog](CHANGELOG.md), and old
ids in [MAPPING.md](MAPPING.md). The compatibility modules (Thaumcraft, Blood Magic, Forestry, Botania, Tinkers'
Construct, Draconic Evolution, MineTweaker) are left out until those mods exist on Sunrise. Fractured Ores are in, off
by default (`fractured = false`).

## Layout

- `orig/`: the original's resources (not shipped); `tools/make_content.py` writes `assets/` and `data/` from them.
- `ref/`: local reference clones (not committed; see `ref/README.md`).
- `src/`: the Rust, mirroring the Java class by class: `crafting.rs` (9×9 matching), `dire.rs` (the table's block
  entity and menu), `screen.rs`, `machines.rs`, `collector.rs`, `compressor.rs`, `cluster.rs`, `opener.rs`,
  `machine_screens.rs`, `gear/` (tools, sword, bow, armour, area shapes), `heaven.rs`, `gaping_void.rs`,
  `immortal.rs`, `fractured.rs`, `protection.rs`, `panel.rs` (NEI's handlers as JEI categories), `compressed.rs`, `render/`
  (universium, halo, armour layer), `text.rs`, `items.rs`, `config.rs`.
- `tests/`: `ingame.sh`, `ingame-next.sh`, `ingame-coverage.sh` and `ingame-round2.sh`, the in-game suites driven through
  `sunrise-ctl`, and their logs, screenshots and evidence notes in `tests/results/`.
- `docs/`: `engine-checks.md` (what the pinned engine can and cannot do) and `issues/` (draft engine issues).

## Build

```sh
cargo sunrise-mod build
cargo test    # 126 unit tests
python3 tools/make_content.py --check
python3 tools/make_cosmic.py --check
python3 tools/make_guide.py --check
```
