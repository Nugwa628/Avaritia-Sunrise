# PARITY evidence: shipping without the built-in JEI link (lane no-builtin-jei-link, for 1.100.0-alpha.5)

A proposal for the coordinator. PARITY.md is not edited here.

## Why the rows change

Release 1.100.0-alpha.4 failed the sunrise-mods registry scan (sunrise-org/sunrise-mods PR #845, run 47998732541):

    non-crates-io: Cargo.toml: jei references the generated SDK outside its mod API crate

The rule is `scanner/scan.py` `source_policy` (sunrise-mods `2a4fa46`, around line 129): a path dependency that
resolves under `.sunrise/sdk` is a hard failure unless it is exactly `.sunrise/sdk/api/crates/sunrise-mod-api`. So
`jei = { path = ".sunrise/sdk/api/builtin/jei" }` cannot ship. From alpha.5 it is commented out and all built-in-JEI
code compiles only under `cfg(avaritia_builtin_jei)` (off by default; `docs/jei-sunrise.md`).

Checked locally with the registry's own scanner (scan.py, rules/rust.yml, deny.toml and bot/ci/build_release.py
fetched with `gh api`; semgrep 1.186.0, cargo-deny 0.22.0, cargo 1.99.1, the signed SDK fetched by `prepare-sdk`):

- the unpacked `.smod` of this branch: `### Hard failures` `None.`, exit 0 (flags only: dependencies listed as new,
  non-Rust files, the existing environment and filesystem flags);
- control, the same package with alpha.4's `Cargo.toml` and `Cargo.lock`: exit 1, the same hard failure as PR #845.

The game still loads JEI with Avaritia (`jei = ">=0.5"` stays required in `sunrise-mod.toml`) and JEI's ingredient
list shows Avaritia's items. Avaritia registers nothing with it.

## Proposed row changes

Status proposed: **Engine-blocked**, the reason being the registry rule above, not the engine itself. If the
tracker would rather keep Engine-blocked for engine gaps, a "Registry-blocked" note in the row text with the
Engine-blocked status keeps the counts the same. Each row keeps its alpha.4 evidence as history ("Same at
`4c04ae0` with the link; dormant without it").

| Row (PARITY.md line at `fcd2624`) | Now | Proposed | Note |
|---|---|---|---|
| 253 Extreme Crafting category: the 9x9 grid and the result | Same | Engine-blocked | No category without the link. |
| 254 Compressor category: input, cost, singularity, arrow | Same | Engine-blocked | Same. |
| 255 Shaped and shapeless as two categories | Same | Engine-blocked | Same. |
| 256 Dire table as workstation; its screen's arrow opens them | Same | Engine-blocked | No catalysts or click areas. |
| 257 Compressor as workstation; its screen's area opens it | Same | Engine-blocked | Same. |
| 258 R on a singularity / result | Same | Engine-blocked | R finds no Avaritia recipe. |
| 259 U on an ingredient | Same | Engine-blocked | Same. |
| 260 Catalyst's optional entries | Same | Engine-blocked | The rule still drives the Dire table itself (unchanged, its own rows). |
| 261 Only loaded recipes | Same | Engine-blocked | |
| 262 A recipe with an ingredient nothing fills is left out | Same | Engine-blocked | Its unit test still runs (shared card layout, also JEI-Sunrise's). |
| 263 "+" into the Dire Crafting Table | Same | Engine-blocked | The client half (`dire::send_transfer`) is compiled out; the server half of `avaritia:dire_transfer` and the table's `menu_transfer` stay registered. |
| 264 Dedicated server: costs and catalyst entries from the server | Same | Engine-blocked | `avaritia:panel_config` is still sent and stored; nothing reads it without a JEI route. |
| 265 The input cycles once a second | Same | Engine-blocked | |
| 266 JEI's slot highlight; cards per page (and the 81-cell frames, `8ad614c`) | Same | Engine-blocked | The frames are part of the plugin, dormant. |
| 267 JEI loads with Avaritia (required) | Differs | Differs (unchanged) | Still true; checked again in game (below). |
| 268 Fractured Ore: one entry per stored ore | Differs | Engine-blocked | No subtype interpreter or extra stacks; JEI lists the bare item. |
| 269 Singularities, clusters, catalyst need no subtypes | Same | Same (unchanged) | Still true of the items; nothing registers subtypes either way. |
| 270 Information pages | Differs | Engine-blocked | |
| 271, 272 JEI-Sunrise route | Engine-blocked | unchanged | Route untouched. |

Counts at `fcd2624`: Same 181, Differs 13, Missing 3, Untested 1, Engine-blocked 6 (204 rows, 89%). With the
proposal: Same 167, Differs 11, Missing 3, Untested 1, Engine-blocked 22 (204 rows, **82%**).

Other PARITY.md text to touch when applying: the header's "native-JEI recipe panel", the unit-test line ("runs 178":
171 now, 180 with the cfg on; the nine compiled out are listed below), and the suite list (`ingame-jei.sh` now
skips its two phases without the link).

## Unit tests

`cargo test`: 171 pass. Compiled out with the built-in plugin (all `panel::tests`):
`click_areas_are_nei_transfer_rects_moved_onto_the_screens`,
`every_one_of_the_81_cells_is_framed_whether_or_not_it_holds_an_ingredient`, `fractured_ore_subtypes_are_the_stored_ore`,
`missing_cells_map_onto_the_cards_slots`, `nothing_drawn_or_slotted_overlaps_on_the_compressor_card`,
`nothing_drawn_or_slotted_overlaps_on_the_extreme_card`, `the_arrow_is_24_by_16`,
`the_compressor_arrow_fills_over_48_ticks`, `the_frame_under_the_mouse_is_left_to_jeis_hover`; and one assert
(`EXTREME_ARROW`) inside `the_extreme_card_is_the_grid_with_the_arrow_and_result_under_it`. With the link restored
(dependency line + cfg, in a scratch copy) all 180 pass.

## In game

Offscreen (`--offscreen`), Sunrise Dev 814d486, source at `6b6d703` (no link), socket `avaritia-nj.sock`:

- `tests/ingame.sh` (game dir `run/game-nj`): `RESULT pass=202 fail=0 skip=0`, log `tests/results/ingame-6b6d703.log`.
  The Dire Crafting Table, the compressor, the menus and the rest of the core suite are unaffected.
- `tests/ingame-jei.sh` (game dir `run/game-nj-jei`): `RESULT pass=3 fail=0 skip=2`, log
  `tests/results/ingame-jei-6b6d703.log`. Phases 1 and 2 SKIP with the reason "no built-in JEI link in this build";
  JEI loads with Avaritia (row 267 still holds), and JEI's search "neutron collector" finds the one Neutron Collector
  (screenshot `tests/results/screens/jei-native/nolink-search-one.png`). The first attempt failed that check (9
  cells: searched straight after the join, before JEI's search index was ready and while the tutorial toast was
  sliding in); the script now waits 600 ticks first, in the commit after `6b6d703`. The log is from the second run.
- Not run: `ingame-round2.sh`, `-round3.sh`, `-round4.sh`, `-round5.sh` and `-standalone.sh` still hold recipe-panel
  checks that need the link and will FAIL on a no-link build until they get the same skip.
