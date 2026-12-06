# Evidence: lane/page-shots (alpha-4 head in game, registry page screenshots)

Base `alpha-4` at `6d66789`, Sunrise Dev 814d486, every launch `--offscreen` (no window), socket
`$XDG_RUNTIME_DIR/avaritia-ps.sock`, game dirs `~/code/avaritia-port/run/game-ps*`.

## Part 1: the alpha-4 head in game

Since the last full run (`4c04ae0`) alpha-4 gained JEI-Sunrise support (`jei = ">=0.5"` in place of `^26.3`), the
package `exclude` list, the removal of the vanilla ore colour table and the icon and page.

| Suite | RESULT | Log |
|---|---|---|
| `tests/ingame-jei.sh` | pass=33 fail=0 skip=0 | `ingame-jei-6d66789.log` |
| `tests/ingame-fractured-look.sh` | pass=31 fail=0 skip=0 | `ingame-fractured-look-6d66789.log` |
| `tests/ingame-round2.sh` (phase 4: dedicated server, two clients) | pass=86 fail=0 skip=0 | `ingame-round2-6d66789.log` |
| `tests/ingame.sh` | pass=202 fail=0 skip=0 | `ingame-6d66789.log` |

- JEI with `jei = ">=0.5"`: a fresh game dir has no `mod.jei` line, and none is written; `sunrise-enabled-mods.json` has
  `"jei":"both"` beside `"avaritia":"both"` (log L3-L6). At this pin the only JEI is the built-in one
  (`sunrise-native-mods/jei`, version 26.3.0), so that is what loads. The categories open from R, U and the screens'
  areas, and "+" transfers (L9-L62). An explicit `mod.jei:false` is still overridden while Avaritia requires JEI (L63-L68).
- `cargo sunrise-mod run` builds from the trimmed package without trouble in all four suites.
- Fractured Ore after the colour table's removal: vanilla ores keep their own textures ((a) chroma spread
  0.063/0.046/0.102), and the modded id `foo:bar_ore` takes the FNV-1a hash colour. A new check (d) compares the slot's mean
  colour (77,60,100) with the hash colour (139,109,181) by chromaticity: 0.0009 off, against a limit of 0.02.
- No mod bug found.

## Part 2: page screenshots

The session was launched with `cargo sunrise-mod run --with ref/GuideME-Sunrise` (GuideME 0.1.6, the same pin) at the
default 1280x720 window. Display scale 1.25 makes that 1600x900 captures; `--width 1600 --height 900` gives 2000x1125.
World `AvaritiaPage`, seed 12345, creative, render distance 12, noon, time and weather frozen, peaceful, no mob spawns,
chat hidden, `hideGui` (F1) for the world shots. The stage is a smooth-stone pad on a levelled meadow at (487, 112, 553),
with grass terraces cut into the hill and snowy peaks to the west.

| File | Subject and how |
|---|---|
| `infinity-gear.png` | The four Infinity pieces worn with the Sword of the Cosmos in hand, flying (wings out), third-person front view (F5 twice), FOV 70, player yaw 300 and pitch -10. World Breaker, Nature's Ruin, Planet Eater and the Longbow lie as dropped items (`PickupDelay` 32767). One frame from a burst of eight, picked for the eye colour and the tools' rainbow frames. |
| `extreme-crafting-table.png` | The Dire Crafting Table opened, the 11 Infinity Catalyst ingredients laid out symmetrically (shapeless recipe; Copper Singularity included because copper blocks exist), result Infinity Catalyst (menu slot 0 read back), JEI list filtered to `@avaritia`, mouse on the result. |
| `jei-extreme-recipe.png` | R on the Sword of the Cosmos in JEI's list from the open table: the Xtreme Crafting card with the catalyst tab and "+". |
| `cosmic-items.png` | A full Matter Cluster (16384 stone), the Sword of the Cosmos and the Infinity Breastplate as dropped items (`NoGravity`), spectator camera 2.2 blocks away at FOV 30, one frame from a burst of ten. The starfield shows on the cluster and the blade. |
| `gaping-void.png` | As in round 4: an Endest Pearl thrown down onto a barrier 11 blocks above the meadow, the world frozen and stepped to age 130 (`tick step`), spectator camera 16 blocks east. The void was then removed with `/kill` before it collapsed. |
| `neutronium-compressor.png` | The compressor with `Progress` set to 262 and 38 more Blocks of Iron fed in (300/400), opened, mouse off the screen. |
| `jei-compressor-recipes.png` | The compressor screen's arrow clicked: the Neutronium Compressor category (page 1 of 2). |
| `guide.png` | `/guideme avaritia`: the start page with its 3D scene of the mod's blocks. |

Each was checked by eye at full size. Rejected: daylight shots of small dropped items (the universium did not read at
that scale), the gear from a yaw where one wing is edge-on, a guide content page (text only), and a JEI frame caught
mid-pulse. Compression: Pillow `optimize`, `compress_level=9`, opaque RGBA stored as RGB (every alpha was 255), and
each file read back pixel for pixel identical to the capture.

Found on the way, not mod bugs: `/summon avaritia:gaping_void` is refused (as round 4 noted). A pearl thrown at the
ground from a standing player landed short on the pad, and the collapse blast set fire there. With JEI's search field
focused, R goes to the field (reopening the screen clears the focus).
