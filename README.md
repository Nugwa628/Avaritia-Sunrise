# Avaritia for Sunrise

**1.100.0-alpha.1** targets Sunrise Dev `dev-2026-12-02-814d486` on Minecraft 26.3.

> **This is an early alpha.** Parity with the original is **23%**: 27 of the 116 rows of the [parity audit](PARITY.md)
> are Same (checked in game or by unit test), 1 Differs, 42 are Untested, 43 are Missing and 3 are Engine-blocked.
> What an in-game run has checked works: the textures load, the blocks place, the items can be given, and the Dire
> Crafting Table crafts all 19 extreme recipes with the original's grid rules. The machines, the Infinity gear's
> behaviour, the entities and the cosmic rendering are not written yet. Nothing is released.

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
  Matter Cluster Decompressor as blocks (the three machines face the player who placed them, and do nothing else yet).
- The `avaritia:compressor` recipe type and the eleven compressor recipes, as data.
- Seven advancements.
- Options in `config/avaritia.toml`: `craftingOnly`, `endStone`, `bedrockBreaker`, `boringFood`, `endestGriefing`,
  `endestTileGriefing`, `fast`, `stepUp`, `flashyAnimations` and the material switches `copper`, `tin`, `silver`,
  `lead`, `steel`, `nickel`, `enderium`. Only `craftingOnly`, `endStone` and the material switches change anything so
  far (they choose which recipes load).

## What the in-game suite covers

`tests/ingame.sh` (201 checks, all passing at commit `3c3d96c` on Sunrise Dev `814d486`; log in
`tests/results/ingame-3c3d96c.log`) launches the game, in creative mode on a test-terrain world, and drives it through
`sunrise-ctl`. It checks:

- that every `avaritia:` texture loads, the nine blocks place from the player's hand and the three machines face the
  placer, all 36 items can be given;
- the Dire Crafting Table: it opens its 9×9 menu; all 19 extreme recipes craft their result (the Endest Pearl without
  end stone after a relaunch with `endStone = false`); a recipe one cell short gives nothing; a grid filled by clicks
  crafts; the Infinity Catalyst's optional entries follow the `copper` switch and tag members;
- the grid rules of the original's table: two of one damageable item repair into one; a container left by a recipe
  goes to the inventory, not into its cell as in 26.3 (tested with a test data pack the script adds to its world);
  shift-click on the result crafts again while it fits and gives no free craft; shift-click on a grid cell and in the
  inventory moves stacks as the original did; breaking the table drops its grid, not its result;
- that the blocks, their facing and a table's grid survive a save, quit and relaunch.

It does not cover survival mining and drops, the Compressed and Double Compressed Crafting Tables as 3x3 stations,
the language files, advancements, `craftingOnly`, `boringFood` or the six other material switches, or using any item.
One behaviour differs from the original on purpose: a shift-click on the result that does not wholly fit crafts
nothing, where 1.7 lost the overflow.

To run it, with nothing else using the game directory or the control socket:

```sh
tests/ingame.sh    # writes tests/results/ingame-<short commit>.log; exit status 1 on any FAIL
```

It launches the game itself (twice: the second launch checks what the first saved), using the `sunrise-ctl` of the
pinned Sunrise Dev build. The environment variables `CTL`, `SOCK`, `GAME_DIR`, `RESOURCES` and `WORLD` override its
defaults; the world is deleted and made afresh each run. It runs the real game client, so it needs the same GPU the game does.

## What does not exist yet

- The Neutron Collector, the Neutronium Compressor and the Matter Cluster Decompressor do not work: they have no
  inventory, no ticking and no screens. The singularities cannot be made yet, so the compressor recipes are only data.
- The Infinity tools and armour have no modes, no area breaking, no flight, no immunities and no effects: they are
  items.
- No Endest Pearl impact, Gaping Void, Heaven Arrows or Immortal Item.
- No cosmic shader, halo, pulse, rainbow text, armour model or wings.
- No W guide. The recipe-panel categories (Xtreme Crafting, Xtreme Shapeless, Neutronium Compressor) need the
  built-in JEI switched on and are not yet checked in game.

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
Construct, Draconic Evolution, MineTweaker) and the fractured ores are left out until those mods exist on Sunrise.

## Layout

- `orig/`: the original's resources (not shipped); `tools/make_content.py` writes `assets/` and `data/` from them.
- `ref/`: local reference clones (not committed; see `ref/README.md`).
- `src/`: the Rust, mirroring the Java class by class: `crafting.rs` (9×9 matching), `dire.rs` (the table's block
  entity and menu), `screen.rs`, `machines.rs`, `items.rs`, `config.rs`, `panel.rs` (NEI's handlers as JEI categories).
- `tests/`: `ingame.sh`, the in-game suite driven through `sunrise-ctl`, and its logs in `tests/results/`.

## Build

```sh
cargo sunrise-mod build
cargo test    # 23 unit tests
python3 tools/make_content.py --check
```
