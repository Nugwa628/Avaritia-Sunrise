# PARITY evidence: in-game run of alpha-4 (lane `ingame-alpha4`)

Branch `lane/ingame-alpha4`, based on `alpha-4` at `4c04ae0` (standalone defaults, Fractured Ore look, native JEI).
Build: Sunrise Dev 814d486, `cargo sunrise-mod run`. Every launch was offscreen (`WINDOW_ARGS=(--offscreen)`), one suite
at a time in the foreground, socket `$XDG_RUNTIME_DIR/avaritia-a4.sock`, each suite in its own game dir under
`~/code/avaritia-port/run/game-a4/<suite>`. The logs are named after `4c04ae0`, the commit the mod was built from. The
suites' own changes on this branch are test-only (`tests/`), so the names carry no `-dirty`.

The file is named `-ingame-alpha4` because `tests/results/PARITY-evidence-alpha4.md` already exists. It is the
alpha-4 rendering lane's evidence, and this lane leaves it as it is. PARITY.md is not edited here.

## RESULT table

| Suite | Log | RESULT | Notes |
|---|---|---|---|
| `tests/ingame.sh` | `ingame-4c04ae0.log` | pass=202 fail=0 skip=0 | |
| `tests/ingame-next.sh` | `ingame-next-4c04ae0.log` | pass=95 fail=0 skip=0 | |
| `tests/ingame-coverage.sh` | `ingame-coverage-4c04ae0.log` | pass=254 fail=0 skip=0 | First run `-run1`: 245/9/0, a test bug (fixed below). |
| `tests/ingame-round2.sh` | `ingame-round2-4c04ae0.log` | pass=86 fail=0 skip=0 | Includes the dedicated server with two clients. |
| `tests/ingame-round3.sh` | `ingame-round3-4c04ae0.log` | pass=130 fail=0 skip=1 | The usual Ender Dragon crosshair SKIP. |
| `tests/ingame-round4.sh` | `ingame-round4-4c04ae0.log` | pass=64 fail=0 skip=1 | `-run1` 63/1/1 (the catalyst-cell check), `-run2` 64/0/1 with vacuous cost checks (see below). The same dragon SKIP. |
| `tests/ingame-round5.sh` | `ingame-round5-4c04ae0.log` | pass=34 fail=0 skip=0 | `-run1` 33/0/0 with vacuous cost checks (see below). |
| `tests/ingame-universium.sh` | `ingame-universium-4c04ae0.log` | pass=13 fail=0 skip=0 | |
| `tests/ingame-fractured-look.sh` | `ingame-fractured-look-4c04ae0.log` | pass=30 fail=0 skip=0 | |
| `tests/ingame-jei.sh` | `ingame-jei-4c04ae0.log` | pass=33 fail=0 skip=0 | Same lines as `ingame-jei-88b8ef0.log`, so the jei-native line citations still hold. |
| `tests/ingame-standalone.sh` (new) | `ingame-standalone-4c04ae0.log` | pass=80 fail=0 skip=0 | `-run1`..`-run5` failed in the disc section, `-run6` 80/0/0; see "Flakes". |

## Test fixes on this branch (no change to `src/` or `tools/`)

1. **`ingame-coverage.sh` `click_fill`.** It gave each item as `item replace … <item> 64`. A music disc stacks to 1,
   so that command failed and the grid stayed empty. Six "Record Fragment" checks failed (`-run1` L87-L89,
   L151-L153), and phase 2's "record_fragment is gone" passed for the wrong reason. The fill now gives as many as
   the item has cells. Second cause: phase 2's "dire_crafting still crafts" failed (`-run1` L234-L236) with nine
   ingots in the grid and no Double Compressed table in the centre. A trace showed that an `item replace` reaches
   the client's open menu a few ticks late. Under load, the 2-tick wait was not enough, so a click moved the
   previous item. The fill now waits until slot 35 shows the item, and shows it empty again, before going on.
   With waits the table crafted at once, and the rerun is 254/0/0.
2. **`ingame-round4.sh` catalyst card.** It counted coloured pixels over the whole second row of the catalyst
   card (x .28-.60 of the screenshot). With the Record Fragment as the tenth fixed entry, the row now starts with
   the fragment. The native JEI card is also narrower, so the band reached the sky beside the card. Result: 1511 /
   1558 px on the server shots (`-run1`). The check now reads only the eleventh cell (x .398-.424), where the
   Copper Singularity sits: 0 / 0 on the server and 178 locally (L150).
3. **`ingame-round4.sh` and `ingame-round5.sh` compressor-card costs: found vacuous, fixed.** `cost_crop` found
   the card by the NEI texture's grey (198, 198, 198). The native card has none of it (jei check (a)), so the
   Python raised, its error went to `/dev/null`, and `crop_diff` compared the `-cost.png` crops committed from an
   older run (file times at checkout). round4 `-run2` L141 prints `scale  / ` (empty). All of round4's three and
   round5's four card checks were therefore comparing stale files. The new `tests/ingame-card-cost.py` places the
   card as the built-in JEI's `RecipeGuiLayout` does, from the GUI size `c ui` reports when the shot is taken. It
   samples once per GUI pixel and matches each glyph against the vanilla font (`ascii.png` of the prepared
   resources), so it prints the text (`x400`). The checks now compare that text. On the existing round4 shots it
   reads x800 (A, B, B after the reconnect), x400 (A local) and x404 (B local). On jei's raw
   `iron-singularity-r.png` from this run it reads x400. The old `-cost.png` files in `screens/round4` and
   `screens/round5` are no longer written or read. They are left in place, because this lane did not create them.

## Offscreen findings

- The main client renders **1600 x 900** offscreen, the size the scripts assume (`round3`'s `SC = 1600 / W0` gives
  1). No check needed a geometry change for offscreen. Clients started with `--width 960 --height 540` (round2,
  round4 and round5's second clients) give 1200 x 675 shots. round4's ratio-based boxes and the new cost reader
  (scaled by the GUI size) both handle that.
- Input and screenshots both work offscreen: clicks, drags, keys and `screenshot` in every suite. No check was
  skipped for offscreen. The dragon SKIPs in round3 and round4 come from the crosshair pick, which predates
  offscreen.
- The one offscreen-adjacent failure was round4's catalyst cell, and its cause was the card layout, not the window
  (fix 2).

## Flakes and load

- Machine load during the runs: 1-minute load average 6 to 28 on 32 cores. Other heavy processes were Python jobs
  under `/d2work/…` (e.g. `art_provenance.py`, `effects_hd.py`, `effects_classic.py build`, `txt_migrate.py`,
  `objstr.py`), several at 60-660 % CPU. No second Sunrise was running (`pgrep -x sunrise-client` was empty before
  every launch).
- **coverage phase 2** (fix 1): `-run1` ran at load 10, and the rerun passed at load 6-28. The missing piece was a
  wait, shown by a step-by-step trace, so this was not a flake that happened to pass.
- **standalone (3), the disc crafts.** In `-run1`, `-run2`, `-run4` and `-run5` every disc click section came back
  with an empty grid. In `-run3`, only the first disc did. The traces show `wait_slot` saw the disc in slot 35,
  then `click-slot 35`, `click-slot 100 right` and `click-slot 35` all returned `{"ok":true}` in one tick and
  changed nothing. In `-run5`, music_disc_cat landed where music_disc_13 had not. Step by step with waits, the same
  clicks land every time, also with the stand-in tag pack on and after `/reload` (both ruled out). The final
  `click_fill` re-reads slot 35 just before the clicks and fills any cell still missing, up to three times.
  `-run6` and the final run are 80/0/0 at load 13-17. This looks like the same late-sync race as fix 1, made
  likelier by the load. The click replies are logged to `<game dir>/std-raw/clicks.txt` so a recurrence shows
  them. No mod code is involved: the crafting table and its grid are vanilla.

## `tests/ingame-standalone.sh` (new)

It covers the seven checks of `PARITY-evidence-standalone-defaults.md` "In-game checks for a later game lane", plus
the JEI card text. Offscreen (`WINDOW_ARGS`), shellcheck clean, `RESULT pass=/fail=/skip=`. Three phases: defaults;
`craftingOnly = true` in survival; a dedicated server with one client. Screens are halved to 64 colours in
`tests/results/screens/standalone/`. "std log" below means `ingame-standalone-4c04ae0.log`.

## The proposed rows against this run

### `PARITY-evidence-standalone-defaults.md`

| Line | Proposed row | Supported now? | Evidence |
|---|---|---|---|
| 160 | Infinity Catalyst: GTNH's nine fixed entries plus one Record Fragment; with the fragment it crafts, one cell short of it gives nothing | **Yes** | std log L53-L56: the plain-install layout is 11 inputs, fragment included; without it, nothing; with it, the catalyst. `ingame-4c04ae0.log` L78-L81 (one of each of its 11 cells used), L135. `ingame-coverage-4c04ae0.log` L168-L169. JEI card by eye: `screens/standalone/catalyst-r.png` shows 11 inputs, the fragment first in row 2 (std log L58). |
| 162 | Record Fragment: any disc in a 3x3 grid makes 8, the catalyst takes one, both gated by `craftingOnly` | **Yes** | std log L41-L48: music_disc_13, pigstep and lava_chicken each make 8 in a crafting table and are used up. Two discs make nothing. One disc in the Double Compressed table makes 8. `ingame-coverage-4c04ae0.log` L87-L89 and L151-L153 (taken onto the cursor and into the inventory), L162 (exactly the two files use the fragment). Gated: std log L99 and coverage L241 (with `craftingOnly = true` a disc makes nothing). R on the fragment opens vanilla's Crafting card with the disc and x8 (std log L50, `screens/standalone/fragment-r.png`, by eye). |
| 168-177 | The ten counts (iron 400 … nickel 400), GTNH's in `extras/datapacks/gtnh-costs` | **Yes** | std log L6-L15 and `ingame-round3-4c04ae0.log` L7-L16: cost - 1 leaves the output empty and the next block makes it, for all ten. Pack: std log L60-L67. The `costMultiplier = -1` refresh: `ingame-coverage-4c04ae0.log` L247-L248 (one block, one singularity). |
| 178 | Enderium 608 unchanged | **Yes** | std log L16; round3 L17. |
| 198 | `compare_extreme.py`: extreme 21/21, grid 18/18 + 1, compressor 1 + 10 approved | Code check, unchanged | `make_content.py --check`: "compare_extreme: no differences" (gate output below). No in-game claim. |
| 215 | The 11 recipes; card 400 for iron; a compressor saved under the old counts finishes on load | **Yes** | Counts: std log L6-L16, round3 L7-L17. The screen after one block: std log L17 (Progress 1, by eye `compressor-screen-iron.png`, 1 / 400). Card read glyph by glyph: std log L22-L32 (iron x400, gold x200, lapis x400, redstone x500, quartz x300, copper x400). Saved progress: std log L35-L38 (5000 gives 12 singularities and Progress 200, then +64 gives 264; with the output full it waits at 5000, and after one is taken it continues to 4600). |
| 216 | Base 1 differs: "at 800 blocks, not 799 (400 x 2)" | **Yes** | `ingame-round4-4c04ae0.log` L137; std log L109. |
| 308 | "Block of Iron x 400" on the card | **Yes** | std log L22 (read, not by eye). Also jei's `iron-singularity-r.png` from `ingame-jei-4c04ae0.log` L13, read as x400 by `tests/ingame-card-cost.py`. |
| 318 | Server 800 / 799, "A shows 400 and B 404" | **Yes** | round4 L135 (both clients x800 on the server), L137 (800, not 799), L141 (x800 after a reconnect), L151 (local A x400, B x404); round5 L48-L52 (local x404, server x800, then local x404, server x800, local x404); std log L105-L109. These replace the earlier pixel-diff citations, which this run found vacuous (fix 3). |
| 323 | `craftingOnly`: the seven table recipes still craft, survival reaches the Dire table, the rest are gone | **Yes** | std log L76-L101: from exactly 160 diamonds, 16 Nether Stars and 81 crafting tables, in survival, by clicks and shift-crafts. 32 lattices, then 8 ingots, then 9 Compressed, then 1 Double Compressed, then the Dire Crafting Table is the only item left (L91-L93). It places and opens with its 82 slots (L94-L96). The catalyst, the collector, the disc, the Crystal Matrix block and the compressor's iron are gone (L97-L101). `ingame-coverage-4c04ae0.log` L216-L244. JEI side: round3 L229-L231. |
| 327 | Unchanged apart from citations | Yes | As 215. |

Check 7, the data pack, has no row number of its own; it backs rows 168-177 and 215. The copied pack is enabled by
`/reload` with no `datapack enable` needed (std log L60-L61). Iron then makes its singularity at 7296, not 7295
(L62), and gold at 1215 (L63). The JEI cards read x7296 and x1215 (L65, L67, `card-iron-gtnh.png`). A compressor
at Progress 5000 makes nothing under the pack (L68). After `datapack disable`, the same compressor completes
against 400: 12 singularities, Progress 200 (L70). Iron counts 400 again and the card reads x400 again (L71, L73).
So the JEI card follows a data-pack change of the compressor recipes without a relog.

### `PARITY-evidence-jei-native.md`

| Proposed row | Supported now? | Evidence |
|---|---|---|
| Extreme Crafting category (162 x 184, JEI look) | Yes | `ingame-jei-4c04ae0.log` L9, L25-L27 (0 px NEI grey, cell 44 against margin 31, hover 52 to 154: the same numbers). |
| Compressor category | **Yes, with one text change**: its evidence quotes "x7296", which was the GTNH count. On alpha-4 the card reads **x400** | jei log L13 (the screen opens), std log L22-L32 (read glyph by glyph), L65 (x7296 only with the GTNH pack). |
| Shaped/shapeless categories | Yes | jei log L11; `ingame-round2-4c04ae0.log` (86/0/0). |
| Dire table and compressor as workstations; click areas | Yes | jei log L17, L19, L29-L33. |
| R / U lookups | Yes | jei log L9-L15; round3 L212. |
| Catalyst optional entries | Yes | round3 L217-L220; round4 L150 (no copper on the server, copper locally, read off the eleventh cell). |
| Only loaded recipes shown | Yes | round3 L222-L231. |
| A recipe with an ingredient nothing fills is left out | Unit test only | Not an in-game row. |
| "+" transfer | Yes | jei log L38-L49 (58 cells, three sets on Shift, nothing with too few). |
| Dedicated server: costs and catalyst entries from the server | **Yes, now with real cost checks** | That row said "the round-4 cost checks were not re-run". They are re-run here, and they read the text: round4 L135-L151, round5 L48-L52, std log L105-L109. |
| Input cycles once a second; slot highlight; cards per page | Yes (unchanged) | jei log L25-L27. |
| JEI loads with Avaritia; `mod.jei:false` overridden | Yes | jei log L3-L6, L65-L68. |
| Fractured Ore subtypes (one entry per ore) | Yes | jei log L52-L53 (20 cells; control 1). |
| Information pages | Yes | jei log L56-L62. |

### `PARITY-evidence-fractured-check.md`

| Proposed row | Supported now? | Evidence |
|---|---|---|
| Rendering, Fractured ore renderer (Differs) | **Yes** | `ingame-fractured-look-4c04ae0.log` 30/0/0 on alpha-4, offscreen: the same criteria as d749ca9's run (names, own textures in the silhouette, transparent corners, the question mark, the modded tint, the dropped pieces). |
| Its note on a round2 regression (84/2 first, then 86/0) | Not seen here | `ingame-round2-4c04ae0.log` passed 86/0/0 on its first run. |

## Gates (this branch)

`cargo sunrise-mod build`: built, no warnings in the build log. `cargo test`: 170 passed. `make_content.py
--check`: 586 files match, compare_extreme no differences. `make_cosmic.py --check`: 39 match. `make_guide.py
--check`: 23 match. `shellcheck tests/*.sh`: clean. `parity_counts.py` (PARITY.md untouched): 89% (178 of 199 Same).
