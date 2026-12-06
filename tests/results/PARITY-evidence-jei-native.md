# PARITY evidence: native JEI recipe panel (lane/jei-native)

The recipe panel's reference is now the built-in JEI's own categories, not NEI's look. This file proposes the
replacement text for every "Recipe panel" row of `PARITY.md` (L307-L321 at `ff52199`) and new rows for "+"
transfer, subtypes and information pages. PARITY.md itself is not edited here.

Runs, all on build 814d486, all in the foreground:

- `tests/ingame-jei.sh`, commit 88b8ef0, offscreen. Log `tests/results/ingame-jei-88b8ef0.log`,
  `RESULT pass=33 fail=0 skip=0`. Screens are in `tests/results/screens/jei-native/`, halved to 64 colours.
- `tests/ingame-round2.sh`, commit 820c1da, windowed (it ran before the offscreen change). Log
  `tests/results/ingame-round2-820c1da.log`, `RESULT pass=86 fail=0 skip=0`.
- `tests/ingame-round3.sh`, commit 62143a1, offscreen. Log `tests/results/ingame-round3-62143a1.log`,
  `RESULT pass=130 fail=0 skip=1`. The skip is the long-standing Ender Dragon crosshair SKIP and has nothing to do
  with JEI.

Below, "jei log" means `ingame-jei-88b8ef0.log`.

## Proposed rewrites of the Recipe panel rows

| Area | Behaviour | Status | Evidence (proposed) |
|---|---|---|---|
| Recipe panel | Extreme Crafting category: the 9x9 grid and the result | Same (JEI look) | `src/panel.rs` is a category of the built-in JEI 26.3.0. The card is 162 x 184 GUI px: 81 JEI slots at 18 px with the arrow (44, 167) and the result (72, 166) under the grid. It is that size because the built-in JEI's ingredient list covers cards wider than about 180 px (see API gaps). JEI draws the slot backgrounds, the hover and the highlight; `draw` adds only the arrow. Unit tests `panel::tests::the_extreme_card_is_the_grid_with_the_arrow_and_result_under_it`, `the_extreme_card_clears_the_ingredient_list` (screen widths 427-960), `nothing_drawn_or_slotted_overlaps_on_the_extreme_card` (the "+" button included), `an_extreme_card_has_a_slot_for_every_grid_cell` and `a_shaped_pattern_starts_at_the_top_left_and_skips_empty_cells`. In game, R on the Sword of the Cosmos opens Xtreme Crafting [in game: jei log L9; `screens/jei-native/sword-r.png`]. The card has none of the NEI texture's grey (alpha-4's card had 3051 px of it). An empty cell is lighter than the card margin (JEI's slot fill, 44 against 31). The slot frame brightens from 52 to 154 under the mouse (JEI's hover) [in game: jei log L25-L27; `look-hover.png`]. |
| Recipe panel | Compressor category: input x cost to singularity, the arrow filling over 48 ticks | Same (JEI look) | The card is 82 x 36: input slot (0, 4), output slot (60, 4), and the arrow (27, 5) filling over 48 ticks. The cost text "x7296" sits under the arrow in grey; it is not the input's count. Unit tests `the_compressor_card_holds_its_cost`, `the_compressor_arrow_fills_over_48_ticks` and `nothing_drawn_or_slotted_overlaps_on_the_compressor_card` (6-digit costs included). In game, R on the Iron Singularity shows Block of Iron, the arrow, x7296 and the singularity [in game: jei log L13; `iron-singularity-r.png`]. |
| Recipe panel | Shaped and shapeless as two categories ("Xtreme Crafting", "Xtreme Shapeless") | Same | `avaritia:extreme_crafting` and `avaritia:extreme_shapeless`, titled `crafting.extreme` and `crafting.extreme.shapeless`. The shapeless entries fill rows of nine (`shapeless_entries_fill_rows_of_nine`). R on the Infinity Catalyst opens Xtreme Shapeless [in game: jei log L11; `catalyst-r.png`; `ingame-round2-820c1da.log` L147]. The built-in JEI draws no shapeless marker (see API gaps). |
| Recipe panel | The Dire Crafting Table is the extreme categories' workstation; its screen's arrow opens them | Same | Catalyst `avaritia:dire_crafting`. Click area (171, 85, 24, 18) (`click_areas_are_nei_transfer_rects_moved_onto_the_screens`). U on the Dire Crafting Table opens its categories, and clicking the arrow of an open Dire screen opens the recipe screen [in game: jei log L17, L29-L31; `dire-u.png`, `dire-click.png`; `ingame-round2-820c1da.log` L153]. |
| Recipe panel | The compressor is the category's workstation; its screen's area opens it | Same | Catalyst `avaritia:neutronium_compressor`. Click area (79, 34, 24, 18). U on the compressor opens its category, and clicking GUI 79-102 x 34-51 of an open compressor opens it too [in game: jei log L19, L33; `compressor-u.png`, `compressor-click.png`; `ingame-round2-820c1da.log` L155]. |
| Recipe panel | R on a singularity shows its compressor recipe; R on a result shows its extreme recipe | Same | JEI's own lookup over the slots' stacks; a tag slot holds every member (`a_tag_ingredient_slot_holds_every_member`). R on the sword, the catalyst and the Iron Singularity [in game: jei log L9-L13; `ingame-round2-820c1da.log` L147-L151]. |
| Recipe panel | U on an ingredient shows the extreme and compressor recipes that use it | Same | U on a Block of Iron opens a recipe screen whose tabs include the compressor's [in game: jei log L15; `iron-block-u.png`; `ingame-round3-62143a1.log` L212]. U on the Neutronium Ingot also opens it [in game: `ingame-round2-820c1da.log` L159]. |
| Recipe panel | The catalyst's optional entries: a singularity shows only when its material is on and its tag has members | Same | Unchanged rule (`a_kept_out_catalyst_entry_leaves_no_slot`). With `copper = false`, the catalyst card has no Copper Singularity and R on the Copper Singularity finds no recipe [in game: `ingame-round3-62143a1.log` L218-L220; `screens/round3/jei-catalyst-r-nocopper.png`]. |
| Recipe panel | Only loaded recipes are shown (config-gated: `craftingOnly`, `endStone`, `boringFood`) | Same | Unchanged; the recipes come from `recipes_of_type`. Checks: `endStone = false`, `boringFood = true`, and `craftingOnly = true` (the compressor and non-table extreme recipes are gone, and the Dire table's own card stays) [in game: `ingame-round3-62143a1.log` L222-L234; `screens/round3/jei-*-r-*.png`]. |
| Recipe panel | A recipe with an ingredient nothing fills is left out | Same | Unit test `an_ingredient_nothing_fills_leaves_the_recipe_out`. |
| Recipe panel | "+" moves a recipe from the inventory into the Dire Crafting Table | Differs (added) | NEI had no overlay for these handlers. Now each extreme card has JEI's "+", whose `RecipeTransferHandler` sends `avaritia:dire_transfer`. The server checks the player reaches the table they last opened. It puts the grid back into the inventory, then fills the pattern from the inventory, and reopens the table (`src/dire.rs` `transfer_request`; the plan is `src/transfer.rs`). Shift moves whole sets while every ingredient lasts, up to the stack limit. With too few items, nothing moves. The same plan answers the menu's `menu_transfer` part, which reports the missing cells. Unit tests `transfer::tests::*` (8: targets, one set, the grid goes back first, missing, no room, shift sets and the limit, blocked slots), `panel::tests::missing_cells_map_onto_the_cards_slots` and `dire::tests::reach_is_eight_blocks_from_the_blocks_centre`. In game, inside the open table, R on the Neutron Collector then "+" fills 58 cells with the result shown, and one set leaves the inventory. Shift-"+" makes three sets (iron 64 = 3 x 21). With 5 iron blocks, nothing moves and the screen comes back [in game: jei log L38-L49; `plus-card.png`, `plus-after.png`, `plus-shift-after.png`, `plus-missing-after.png`]. The compressor has no "+": it has one input slot fed by hoppers and hand, so a transfer adds nothing. |
| Recipe panel | On a dedicated server, the compressor costs and the catalyst's optional entries come from the server's config | Same | Unchanged (`d2b0d77`, `f70f18b`); the panel reads the same synced values. Round 2's phase 4 dedicated server now runs with JEI loaded (required): `content from 3 mod(s)`, and both clients joined and passed [in game: `ingame-round2-820c1da.log` L167-L193]. The round-4 cost checks were not re-run in this lane. |
| Recipe panel | The input cycles once a second | Differs | Unchanged: the built-in JEI turns every multi-stack slot once a second; NEI turned the compressor's input every 48 ticks. |
| Recipe panel | JEI's slot highlight; cards per page | Same (JEI) | Replaces the old "No JEI slot highlight" row: the NEI texture is gone, so JEI's slot fills, hover and highlight show [in game: jei log L25-L27]. The page holds as many cards as fit (JEI's `RecipeGuiLayout`): one extreme card at most scales, several compressor cards. |
| Recipe panel | JEI loads with Avaritia | Differs (changed) | Replaces "JEI is off until switched on". `sunrise-mod.toml` makes `jei = "^26.3"` a required dependency, so JEI loads with Avaritia (the built-in is `default_enabled = false`). In a fresh game dir with no `mod.jei` line, the enabled-mods list has `"jei":"both"` and no line gets written [in game: jei log L3-L6]. An explicit `mod.jei:false` is overridden: JEI loads, R works, and `sunrise-mods.txt` keeps the player's line [in game: jei log L65-L68; `ingame-round2-820c1da.log` L4]. A dedicated server loads it too (row above). |

## New rows

| Area | Behaviour | Status | Evidence (proposed) |
|---|---|---|---|
| JEI subtypes | Fractured Ore: one ingredient-list entry per stored ore | Differs (added) | `FracturedSubtypes`, the custom data `ore`, applies only in JEI's Ingredient context, so R/U still match the smelting recipes, which take any Fractured Ore. The extra stacks are one per `#c:ores` item that `is_fracturable_ore_id` accepts. Unit test `fractured_ore_subtypes_are_the_stored_ore`. In game, the search "fractured" lists 20 entries, one per ore; the control "neutron collector" lists 1 [in game: jei log L52-L53; `search-fractured.png`]. The bare "Unknown Fractured Ore" stays listed (no hide API). |
| JEI subtypes | Singularities, Matter Clusters, the Infinity Catalyst | Same | No subtypes needed. Each singularity is its own item id. A cluster's contents are a load, not a kind. The catalyst is one item. |
| JEI information | Short information pages | Differs (added) | Pages under `recipe_types::INFORMATION` for the Neutron Collector, Matter Cluster, Endest Pearl (Gaping Void) and Cluster Opener, with keys `jei.avaritia.info.*` (`information_pages_have_their_keys`). In game, U on each opens its page [in game: jei log L56-L62; `info-*.png`]. Each page is one line in dark grey, as the built-in draws it (see API gaps). |

## JEI API gaps (built-in JEI 26.3.0, `.sunrise/sdk/api/builtin/jei/src`)

1. **The ingredient list covers wide cards.** `gui.rs:490-497` `compute_layouts` lays out the overlay with a fixed
   140 x 64 card (176-wide panel), whatever the open category's size, so the list starts at `(W + 176) / 2 + 2` and covers
   any card wider than about 180 px. The extreme card is turned (162 x 184, the result under the grid) to fit.
2. **Category hooks the GUI never reads.** `api/recipe.rs:159/227` `draw_background`, `recipe.rs:250, 280-291`
   `set_shapeless`/`transfer_button_pos`, `recipe.rs:407` `needs_recipe_border` and `api/transfer.rs:31` `check_transfer`
   are never read or called. `gui.rs:1092` calls `draw` after the slot fills, and `gui.rs:1102` fixes "+" at
   (right - 15, bottom - 15, 13 x 13). So shapeless cards carry no marker and missing inputs are not marked on the card.
3. **The host's transfer refuses while the recipe screen is open.** `gui.rs:1716-1724` runs the handler while JEI's
   own screen has replaced the container screen. `RecipesClientHost::transfer_recipe_id`
   (`ref/sunrise/crates/sunrise-mod-vocab/src/host/recipes.rs:140-144`) answers `NotIntoMenu` with no container
   screen open, so the vanilla "+" (`vanilla.rs:365`) moves nothing at this pin. Avaritia sends its own payload
   (`avaritia:dire_transfer`) and reopens the table itself.
4. **No way to hide an ingredient.** `api/registration.rs` (`add_extra_ingredients` L72, `add_extra_item_stacks`
   L80) can add stacks but not remove any, so the bare Fractured Ore stays listed.
5. **Information pages are one dark line.** `vanilla.rs:1100-1115` draws the note as one unwrapped line at
   `0xFF404040` on the dark card, so it is hard to read. That is why the notes are kept short.
6. **Required wins over the player's switch.** `ref/sunrise/crates/sunrise-mod-host/src/loading.rs:58-67`: a built-in in
   `required_enabled` loads even when `disabled` holds it, so a player cannot keep JEI off while Avaritia is on.

## Assertions changed in round2/round3 and why

- `tests/ingame-round2.sh` phase 1 used to say `nocheck "JEI is off by default (default_enabled = false …)" … '"jei"'`.
  It is now `check "JEI loads with Avaritia, over mod.jei:false (a required dependency …)" … '"jei":"both"'`.
  Why: Avaritia requires JEI, and a required built-in loads over the `mod.jei:false` this phase writes.
- `tests/ingame-round2.sh` phase 4: the comment "the server runs without JEI; a client with it on is refused" was
  wrong now and was rewritten. A diagnostic echo of the server's content line was added (`content from 3 mod(s)`).
  No assertion changed; all of phase 4 passes with JEI on everywhere.
- `tests/ingame-round3.sh`: only phase 1's heading changed ("JEI off" became "mod.jei:false (JEI still loads …)").
  No assertion changed.
- No round2/round3 assertion checked the NEI look; their JEI checks are "opens the recipe screen" checks and still
  pass. Their `jei-*` screenshots now show the native cards.
- All three scripts launch offscreen (`WINDOW_ARGS`, as in 544b7cd).
