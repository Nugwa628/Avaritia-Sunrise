# PARITY evidence: standalone defaults (lane `standalone-defaults`)

Branch `lane/standalone-defaults`, based on `alpha-4` at `00be468`. Owner decisions from
[docs/standalone-audit.md](../../docs/standalone-audit.md): standalone compressor counts, the Record Fragment
restored, the Matter Cluster cap unchanged at 16384; plus the audit's no-decision items (table-only mode, docs, a
standalone comparison baseline).

**Nothing in this lane was run in game.** Every claim below rests on the generated data, unit tests and
`tools/compare_extreme.py`. The rows it changes are **Untested** until a game lane runs the checks in the last
section. This file proposes the PARITY.md rewrites; PARITY.md itself is not edited here.

## Baseline

PARITY.md's header names GTNH Avaritia 1.100 as the original. For the rows below, the baseline is **standalone
Avaritia (SpitefulFox 1.13, `bed50cc`) where the owner chose it**. Elsewhere it stays GTNH 1.100.
`tools/compare_extreme.py` encodes this: it still reads the GTNH Java, and its `STANDALONE` table lists the approved
differences. Each difference must appear in `data/` exactly as listed, and the tool reports it as approved. Any other
difference from the fork fails, and so does a listed difference that the data no longer has.

Proposed header sentence, after "Original: [GTNH Avaritia] 1.100 ...":

> Where the owner chose standalone Avaritia (SpitefulFox 1.13, `bed50cc`) for this standalone mod, the row says so and
> that is its baseline: the compressor counts, the Record Fragment recipe and catalyst entry (see
> `docs/standalone-audit.md` and `tools/compare_extreme.py`'s `STANDALONE`).

## What changed (code and data)

| Item | Change | Checked by |
| --- | --- | --- |
| Compressor counts | `tools/make_content.py` `COMPRESSOR`: iron 400, gold 200, lapis 400, redstone 500, quartz 300, copper 400, tin 400, lead 300, silver 300, nickel 400 (SpitefulFox `Grinder.java` L227-231, L295-313). Enderium unchanged at 608. Recipe ids, ingredients and conditions are unchanged. `[balance]` and the floor at 1 are unchanged. | `config::tests::shipped_compressor_counts_are_standalone_avaritias_and_the_documented_scales_hold` reads the 11 shipped JSON costs and checks that `config/avaritia.toml` documents each one. It also checks the documented scales: ×3 gives iron 1200, ×18 gives iron 7200 and redstone 9000, and `-1` gives 1. `compare_extreme.py` checks each count against the GTNH Java (the fork's count) and the `STANDALONE` table (the standalone count). |
| GTNH counts as a data pack | `extras/datapacks/gtnh-costs/` (generated): `pack.mcmeta` (format 94..999, as the test packs use), README, and the ten recipes at the same ids, with the same ingredient and conditions and GTNH's counts. | `compare_extreme.py` checks that each pack recipe equals the GTNH Java count with the shipped ingredient and gates, and that the pack overrides nothing else. The pack has not been loaded in game. |
| Saved progress above a lowered target | No code change. `compressor::tick` restores `Progress` and takes the target from the current recipe. `step` then makes one singularity per tick while the output has room, subtracts one target each time and keeps the remainder. It takes no input until the count is below the target. Blocks already counted are therefore converted, not lost or stuck. A full output waits until there is room. | New unit test `compressor::tests::saved_progress_above_a_lowered_target_completes`: 5000 counted with a target of 400 gives 12 singularities and leaves 200, then 64 more blocks bring it to 264. Exactly at target gives one singularity and goes idle. With the output full it waits at 7000, then continues. `the_arrow_fills_24_pixels` now covers 7000/400 (a full arrow, not past it). |
| Record Fragment recipe | `data/avaritia/recipe/record_fragment.json`: `minecraft:crafting_shapeless`, `#avaritia:music_discs` makes 8 `avaritia:record_fragment`, gated on `craftingOnly = false`. New tag `data/avaritia/tags/item/music_discs.json` lists all 22 `minecraft:music_disc_*` items of 26.3 (from the pinned client's `items.json`). Data packs can extend it. | `compare_extreme.py` `STANDALONE["grid"]` checks the kind, result and count, the ingredient tag and the gate. `cargo sunrise-mod check` passes with the pinned resources. |
| Record Fragment in the catalyst | `CATALYST_FIXED` gains `avaritia:record_fragment` (one, fixed, gated like the catalyst). On a plain install the catalyst has 10 fixed entries plus the Copper Singularity. | `compare_extreme.py` `STANDALONE["extreme"]`: GTNH's fixed list plus exactly one Record Fragment. |
| Table-only mode | `CRAFTING_ONLY_RECIPES` gains `diamond_lattice` and `crystal_matrix_ingot`, so those two recipes no longer carry the `craftingOnly = false` condition. Both GTNH and SpitefulFox register them before the early return; the port had gated them, which left the Dire table unreachable in survival with the switch on. | `compare_extreme.py` now compares all 18 Grinder grid recipes (pattern and `craftingOnly` gate) with `data/avaritia/recipe/*.json`. All 18 match the fork. Before this lane, the lattice and ingot gates would have failed this check. |
| Docs | `config/avaritia.toml` comments: the cost formula, the shipped counts, how to scale them, the GTNH pack, the material switches with their tags, griefing, fractured ores, exact skeleton ids, and the optional Neutronium Gear, Star Fuel and Clay Singularity. README gains a "Standalone defaults" section. The guide (`make_guide.py`) updates its compressor, Getting started, catalyst and options pages. Defaults for Clay, griefing and fractured ores are unchanged. | `config::tests::the_default_file_reads_as_the_defaults` (the commented file parses to the defaults); `make_guide.py --check`. |
| In-game scripts | Updated for a later run, not run here. `ingame-round3.sh` uses the 11 counts. `ingame-next.sh` changes only its echo text (66 < 400 still holds). `ingame-round4.sh`/`ingame-round5.sh` expect server 800 = (400 + 0) × 2, guest 404 = (400 + 4) × 1, and Progress 798 → 799 → 800. In `ingame-coverage.sh`, `grid_recipe` reads shapeless recipes and tag ingredients (first member). Phase 1 crafts a disc into 8 Record Fragments in the Double Compressed table. The Star Fuel check no longer covers the fragment, and a new check expects exactly two files to name `avaritia:record_fragment`. Phase 2 expects the lattice and ingot to craft and `crystal_matrix` and `record_fragment` to be gone. The catalyst layouts come from the JSON, so they include the fragment automatically. | `shellcheck tests/*.sh` is clean. |

## Proposed PARITY.md rows

Statuses are what the rows should read **after** the in-game checks below pass. Until then each is Untested, because
its cited runs predate the change. `<log>` stands for the new run's log and line.

| Line | Proposed row |
| --- | --- |
| 160 | `\| Resources \| Infinity Catalyst \| Same \| Item and the 9x9 shapeless recipe. Baseline: standalone Avaritia (SpitefulFox 1.13) where the owner chose it: the fixed entries are GTNH's nine plus one Record Fragment (standalone `Grinder.lastMinuteChanges` without MineFactory Reloaded); the optional entries follow tag members and the config (see Machines). The recipe with the fragment crafts in game, and one cell short of the fragment gives nothing [in game: <log>]. Its tooltip line is under Language. \|` |
| 162 | `\| Resources \| Record Fragment \| Same \| Baseline: standalone Avaritia (SpitefulFox 1.13) where the owner chose it (GTNH 1.100 dropped both uses). Any music disc (`#avaritia:music_discs`, all 22 vanilla discs, extensible by data packs) in a 3x3 grid makes 8 (`smashysmashy`), and the Infinity Catalyst takes one; both are gated by `craftingOnly` like the catalyst. In game a disc makes 8 fragments in a crafting grid [in game: <log>]; with `craftingOnly = true` it does not [in game: <log>]. `tools/compare_extreme.py` checks the recipe against its `STANDALONE` entry. Its tooltip line is under Language. \|` |
| 168-177 | For each of the ten rows, replace the count in "Item and compressor recipe (N ...)" with the standalone one (iron 400, gold 200, lapis 400, redstone 500, quartz 300, copper 400, tin 400, lead 300, silver 300, nickel 400), and append: "Baseline: standalone Avaritia (SpitefulFox 1.13) where the owner chose it; GTNH's count (iron 7296, ...) is in `extras/datapacks/gtnh-costs`." Refresh the `costMultiplier = -1` and default-cost citations from the new run. |
| 178 | Unchanged (Enderium 608; the owner kept its current behaviour). |
| 198 | `\| Machines \| Extreme recipe set equals the Java list \| Same \| A code check. `tools/compare_extreme.py` (run by `make_content.py --check` when `ref/` exists) reads GTNH 1.100's `Grinder.java` and `Mincer.java`. It compares, item by item, every `ExtremeCraftingManager` registration with `data/avaritia/recipe/extreme/*.json`, every Grinder `GameRegistry.addShapedRecipe` (pattern and `craftingOnly` gate) with `data/avaritia/recipe/*.json`, and every `CompressorManager` recipe (count, ingredient, gates) with `recipe/compressor/*.json`. Baseline: GTNH 1.100, except where the owner chose standalone Avaritia (SpitefulFox 1.13). Those differences are a checked list in the tool (`STANDALONE`), reported as approved, and must appear exactly as listed: the catalyst's Record Fragment, the disc-to-fragment grid recipe, and ten compressor counts, with `extras/datapacks/gtnh-costs` checked to hold GTNH's. Result: extreme 21/21 (20 as the fork, 1 approved), grid 18/18 as the fork plus 1 approved, compressor 1 as the fork plus 10 approved, no differences. Mutating the lattice's gate, removing the catalyst's fragment, changing the iron count or changing a count in the pack each makes it fail. (Known notes and out-of-scope compat as before.) \|` |
| 215 | `\| Neutronium Compressor \| The 11 recipes (iron 400, gold 200, lapis 400, redstone 500, quartz 300, copper 400, tin 400, lead 300, silver 300, nickel 400, enderium 608) \| Same \| Baseline: standalone Avaritia (SpitefulFox 1.13) where the owner chose it (`Grinder.java` L227-231, L295-313); Enderium keeps the GTNH fork's 608 (SpitefulFox has no Enderium Singularity). GTNH's counts ship as the opt-in data pack `extras/datapacks/gtnh-costs`. Unit tests `compressor::tests::recipe_json_reads` and `config::tests::shipped_compressor_counts_are_standalone_avaritias_and_the_documented_scales_hold`; `compare_extreme.py` checks each count. In game, for each of the 11 with Progress set to cost - 2: cost - 1 blocks leave the output empty and the next block makes the singularity, at 399/400, 199/200, 399/400, 499/500, 299/300, 399/400 (copper, tin, nickel), 299/300 (lead, silver), 607/608 [in game: <log>]. The recipe panel shows 400 for iron [by eye: <screens>]. A compressor saved part-way under the old counts finishes on load (unit test `saved_progress_above_a_lowered_target_completes`; in game: <log>). \|` |
| 216 | Keep as Differs (base 1, not GTNH's 0). Replace "at 14592 blocks, not 14591 (7296 x 2)" with "at 800 blocks, not 799 (400 x 2)" and cite the new round 4 log. Add: "`config/avaritia.toml` documents the scale: `costMultiplier = 2` triples, `17` gives iron 7200 / redstone 9000 near GTNH's grind; unit test `config::tests::shipped_compressor_counts_are_standalone_avaritias_and_the_documented_scales_hold`." |
| 308 | Replace "Block of Iron x 7296" with "Block of Iron x 400". The new by-eye check is that the card shows 400. |
| 318 | Replace 14592 with 800, 14591 with 799, and "A shows 7296 and B 7300" with "A shows 400 and B 404", citing the new round 4 log. |
| 323 | `\| Config \| `craftingOnly` chooses which recipes load \| Same \| With it on, the seven recipes before Grinder's early return still craft: the Diamond Lattice, the Crystal Matrix Ingot, the Compressed and Double Compressed tables, their reverses and the Dire table. A survival player can therefore make the Dire Crafting Table from diamonds, Nether Stars and crafting tables. The Crystal Matrix block, nugget, gear, block and Record Fragment recipes, the extreme recipes, the Mincer's food and the compressor recipes are gone [in game: <log>]. Before this change the port also gated the lattice and ingot, which matched neither Java; `compare_extreme.py` now checks every grid gate. \|` |
| 327 | Unchanged apart from refreshed citations. The cost examples are covered by the new unit test named above. |

## In-game checks for a later game lane

Use the pinned build (Sunrise Dev 814d486) with the branch's `.smod`. The suites already contain checks 1-4 (updated
here, not yet run). Checks 5-7 are new and need a manual or scripted run.

1. **Compressor targets per material** (`tests/ingame-round3.sh`, "the 11 recipe counts"). Default config, with
   stand-in members for the empty tags as the script does. For each material set `Progress` to cost - 2 and add one
   block at a time. Expected: cost - 1 leaves the output empty, and the next block makes the singularity. Values:
   iron 400, gold 200, lapis 400, redstone 500, quartz 300, copper 400, tin 400, lead 300, silver 300, nickel 400,
   enderium 608. The screen shows `1 / 400` after one iron block is inserted into an empty compressor.
2. **Dedicated-server costs** (`tests/ingame-round4.sh`, `tests/ingame-round5.sh`). Server `costMultiplier = 1`:
   both clients' iron cards show 800. The server compressor makes the Iron Singularity at 800, not 799. Locally A
   shows 400 and B (`costModifier = 4`) shows 404.
3. **Disc to fragment** (`tests/ingame-coverage.sh` phase 1). In the Double Compressed Crafting Table's 3x3 grid, one
   `minecraft:music_disc_13` in cell 0 gives `avaritia:record_fragment` x8. Also by hand: `music_disc_pigstep` and
   `music_disc_lava_chicken` in a vanilla crafting table each give 8, and two discs in the grid give nothing
   (shapeless, one ingredient). R on the Record Fragment in JEI shows the Crafting card with the disc list cycling.
4. **Catalyst with the fragment** (`tests/ingame.sh` L214-219 and `tests/ingame-coverage.sh` L518-546). The layouts
   now include the fragment, so the existing catalyst crafts must pass. Add these by hand: with the full plain-install
   layout but no Record Fragment, the output is empty; with it, the output is one Infinity Catalyst. R on the catalyst
   in JEI shows the Record Fragment among its inputs (judged by eye, 11 inputs on a plain install).
5. **craftingOnly survival path** (`tests/ingame-coverage.sh` phase 2, plus a manual run). Set `craftingOnly = true`,
   relaunch, survival mode, empty inventory. Give 160 diamonds, 16 Nether Stars and 81 crafting tables, and nothing
   else. Expected: 5 diamonds in an X make a Diamond Lattice (32 crafts). Four lattices and two Nether Stars in
   `DSD/DSD` make a Crystal Matrix Ingot (8 crafts). 81 tables make 9 Compressed Crafting Tables, which make 1 Double
   Compressed. The ring of 8 ingots around it makes the Dire Crafting Table, which places and opens its 9x9 menu. Still gone: nine ingots do not make a Crystal Matrix block, a disc
   makes no fragment, the compressor takes no iron, and no extreme recipe gives a result.
6. **Saved progress over the new target.** Default config, a compressor with
   `{Processing:"avaritia:iron_singularity",Progress:5000,Ingredient:"minecraft:iron_block"}` set by
   `data merge block`, and an empty output. Wait 20 ticks. Expected: 12 Iron Singularities in the output,
   `Progress: 200`, and the next 64 iron blocks give `Progress: 264`. With the output pre-filled with 64 singularities
   it stays at 5000 until one is taken, then continues.
7. **GTNH costs data pack.** Copy `extras/datapacks/gtnh-costs` to `<world>/datapacks/gtnh-costs` and `/reload`.
   `/datapack list` shows `file/gtnh-costs`. The iron compressor's screen target becomes 7296 (Progress 7294 plus 2
   blocks gives the singularity at 7296, not 7295), gold becomes 1215, and the JEI card shows 7296. Disable it and
   `/reload`: back to 400. A compressor at Progress 5000 when the pack is disabled completes as in check 6.

## Panel follow-ups for the coordinator

None required. The JEI cards read costs from the loaded compressor recipes and the catalyst's fixed inputs from its
JSON, so the new counts and the fragment show up without a panel change. `src/panel.rs` and `src/panel_sync.rs` are
untouched (the `compressor_cost(608)` assertion in `panel_sync.rs` still holds, since Enderium is unchanged). The
JEI lane may want to show the Record Fragment's 3x3 recipe under JEI's own Crafting category. That category is
vanilla's and needs nothing from Avaritia's plugin.
