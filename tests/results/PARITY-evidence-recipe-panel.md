# Recipe panel evidence (lane/recipe-panel)

NEI's handlers (`compat/nei`: `ExtremeShapedRecipeHandler`, `ExtremeShapelessRecipeHandler`, `CompressionHandler`,
`NEIAvaritiaConfig`) as categories of the JEI built into Sunrise Dev `814d486` (`src/panel.rs`). PARITY.md is not
changed here; the statuses below are proposals for the two "Recipe panel" rows and new rows under them.

**Nothing here has been run in game.** This lane does not own the game. Rows that need the game are marked
Untested and list the check that would settle them (see "In-game checks" below). Pure logic rests on unit tests
(`cargo test`, `panel::tests`).

## Which API, and why

- **Sunrise's own recipe page** (`RecipesClientHost::panel_recipes`, `how-to/items/panel-recipes.md`) cannot hold
  these cards. Its `Grid` layout is at most 3 x 3 and a recipe at most 27 input slots (`RecipeView::MAX_SLOTS`), and
  the 9 x 9 grid needs 81. The docs also say "a machine mod with its own recipe types supplies its pages through the
  viewer's published integration; the engine has no hook between the two".
- **JEI-Sunrise** (`jei = "^0.5"`, `jei::api::CategoryDef`/`RecipeDef`, or `assets/<ns>/jei/` files) is meant for
  Sunrise builds after sunrise#7998. Its README and `docs/MIGRATION.md` say Dev `814d486` and older ship their own
  `jei`, and the game refuses two mods with that id. At this pin, `cargo sunrise-mod` also refuses `jei ^0.5`: the
  SDK ships built-in library `jei 26.3.0` (`dev/libraries.rs`: "requires built-in library jei ^0.5, but this SDK
  ships jei 26.3.0").
- **The built-in JEI 26.3.0** (`.sunrise/sdk/api/builtin/jei`, `builtin = true`, `library = true`,
  `default_enabled = false`) is what players on this pin have. Its plugin API is `JeiPlugin` + `RecipeCategory` +
  `GuiHandlerRegistration::add_recipe_click_area`, discovered through the client mod event
  `jei::RegisterJeiPluginsEvent`. The port uses this API: `Cargo.toml` names the SDK path
  (`jei = { path = ".sunrise/sdk/api/builtin/jei" }`) and `sunrise-mod.toml` declares
  `jei = { version = "^26.3", optional = true }`. That is the same pattern as Joeypc6's ports, which declare an
  optional dependency (`guideme`) in `sunrise-mod.toml`. The build links `libjei.so` from the SDK slices and passes
  no `jei` feature flag, so the code is not `cfg`-gated. JEI posts the event only while the player has JEI switched
  on, so with JEI off nothing runs.
- When the pin moves past sunrise#7998, the built-in API is gone. `src/panel.rs` then moves to JEI-Sunrise's
  `jei::api` (`register_category`, `register_recipes`, `add_catalyst`), and the click areas move to its screen
  areas. The layout constants and `Card` building carry over unchanged.

## Rows (proposed)

| Area | Row | Status | Evidence |
|---|---|---|---|
| Recipe panel | Extreme Crafting category: 9x9 grid and result where NEI draws them | Untested | Unit tests `panel::tests::the_grid_and_result_sit_where_nei_draws_them_on_the_texture`, `a_shaped_pattern_starts_at_the_top_left_and_skips_empty_cells` and `shapeless_entries_fill_rows_of_nine`. NEI's (3 + 18x, 3 + 18y) and (201, 75) are moved by the texture's (-9, -20) onto a 256 x 208 card that draws all of `extreme_nei.png`. Needs screenshot 1. |
| Recipe panel | Shaped and shapeless as NEI's two handlers ("Xtreme Crafting", "Xtreme Shapeless") | Untested | Two categories, `avaritia:extreme_crafting` and `avaritia:extreme_shapeless`, titled with the original's `crafting.extreme` / `crafting.extreme.shapeless`. Needs screenshots 1 and 2. |
| Recipe panel | Catalyst's optional entries: a singularity shows only when its material is on and its tag has members | Untested | Same rule as the table (`RecipeData::keep_entries` with `config::material_enabled` and `dire::has_members`). Unit test `a_kept_out_catalyst_entry_leaves_no_slot`. Needs check 2. |
| Recipe panel | Only loaded recipes (config-gated: `craftingOnly`, `endStone`, `boringFood`) | Untested | The cards come from `recipes_of_type`, which holds load conditions. `datapack_sync` sends the server's `avaritia:extreme_crafting` and `avaritia:compressor` recipes to the client, so on a dedicated server the client shows the server's set. Needs check 3. |
| Recipe panel | On a dedicated server, compressor costs and the catalyst's optional entries | Differs | The recipes come from the server (`datapack_sync`), but the cost (`costModifier`/`costMultiplier`) and the material and compat switches that decide the catalyst's optional entries are read from the client's own `config/avaritia.toml` (`src/panel.rs`). A server with different values shows the client's counts and entries in the panel; crafting itself follows the server. Found in review of e4f2e87. |
| Recipe panel | A recipe with an ingredient nothing fills is left out (NEI's "ore handler, no ores") | Same | Unit test `an_ingredient_nothing_fills_leaves_the_recipe_out`. |
| Recipe panel | Dire Crafting Table is the extreme categories' workstation | Untested | `register_recipe_catalysts`. Needs check 4. |
| Recipe panel | Dire screen's arrow opens the extreme categories | Untested | NEI's transfer rect (166, 74, 24, 18) + the default GUI offset (5, 11) = (171, 85, 24, 18) on `avaritia:dire_crafting`, opening both categories, as both NEI handlers share the id `extreme`. Unit test `click_areas_are_nei_transfer_rects_moved_onto_the_screens`. Needs check 5. |
| Recipe panel | Compressor category: input x cost -> singularity, arrow filling over 48 ticks | Untested | Card = `compressor.png` region (5, 11, 166, 65), the input at (51, 16) with the cost (after `costModifier`/`costMultiplier`) as its count, the output at (111, 16), and the arrow (176, 14, 24, 16) at (74, 15). Unit tests `the_compressor_card_is_the_gui_region_nei_draws` and `the_compressor_arrow_fills_over_48_ticks`. Needs screenshot 6. |
| Recipe panel | Compressor is the category's workstation; its screen's area opens it | Untested | Catalyst `avaritia:neutronium_compressor`. Click area (79, 34, 24, 18), which is NEI's (74, 23, 24, 18) + (5, 11). As on 1.7.10, it covers the lower half of the drawn arrow at (79, 26). Needs check 7. |
| Recipe panel | R on a singularity shows its compressor recipe; U on an ingredient shows the extreme recipes using it | Untested | JEI's own lookups over the slots' stacks: every stack a tag stands for is an input. Needs checks 8 and 9. |
| Recipe panel | "+" / NEI overlay | Same | NEI showed no overlay for these handlers (`hasOverlay` asks `RecipeInfo.hasDefaultOverlay(gui, "extreme")`, and Avaritia registers no overlay). No transfer handler is registered. |

### Differs (proposed rows)

| Area | Row | Status | Note |
|---|---|---|---|
| Recipe panel | Compressor input cycles once a second | Differs | NEI turned the compressor's input every 48 ticks (`cycleticks / 48`). The built-in JEI turns every slot once a second, and the card draws the same choice. Only tag inputs (`c:storage_blocks/*`) with several members show it. |
| Recipe panel | No slot highlight from JEI | Differs | The built-in JEI draws `RecipeCategory::draw` after its slots, so the NEI background is drawn over them and the items are drawn again with vanilla's white hover highlight. JEI's own slot squares and hover are hidden under the texture. |
| Recipe panel | Recipes per page | Differs | NEI showed one extreme recipe per page (`recipiesPerPage() = 1`). JEI fits as many 208-high cards as the screen allows (one at most GUI scales). |
| Recipe panel | JEI is off until switched on | Differs | The built-in JEI is `default_enabled = false` at this pin. NEI was a separate mod too. |

## In-game checks for the game-owning lane

Run with JEI switched on (Options > Mods > Just Enough Items, or `sunrise-mods.txt`) in creative, on build 814d486
with this branch. Screenshots go to `tests/results/screens/`.

1. Open the item panel, look up the Infinity Catalyst with R. The **Xtreme Shapeless** tab should show the
   catalyst's card on the `extreme_nei` background, entries in rows of nine from the top left, and the result in
   the big slot right of the arrow. Screenshot. Hover a grid item: its tooltip and a white highlight.
2. R on the Infinity Sword (shaped). The **Xtreme Crafting** tab should show the pattern from the grid's top-left
   cell. Screenshot. With `copper = false` in `config/avaritia.toml` (relaunch), the catalyst card has one entry
   fewer (no Copper Singularity). Entries whose tag is empty on plain Sunrise (tin, lead, silver, nickel,
   enderium...) never show.
3. With `endStone = false` (relaunch), R on the Endest Pearl shows only the `endest_pearl_without_end_stone` card
   (no End Stone). With `craftingOnly = true`, the compressor category has no recipes and its tab is gone.
4. U on the Dire Crafting Table: both extreme categories, with the table in the catalyst column.
5. Place and open a Dire Crafting Table; left-click the arrow between the grid and the result (GUI pixels 171-194 by
   85-102). JEI opens on the extreme categories.
6. R on the Iron Singularity: the **Neutronium Compressor** card with Block of Iron x 7296 (default costs), the
   arrow filling over 2.4 s, and the singularity. Screenshot.
7. U on the Neutronium Compressor: the compressor category. Open a compressor and click the area under its arrow
   (GUI 79-102 by 34-51): JEI opens on the compressor category.
8. U on Block of Iron: the Iron Singularity's compressor card. U on a Neutronium Ingot: the extreme recipes using it
   (Infinity Ingot, the Infinity tools and armour, both Endest Pearl forms, the Neutronium Compressor).
9. On a dedicated server whose config differs (for example `endStone = false` on the server only), the client's
   panel follows the server (`datapack_sync`).

## Gate (at this lane's head)

- `cargo sunrise-mod build`: no warnings. It links `libjei.so` from the SDK and builds `target/sunrise-mod/avaritia.smod`.
- `cargo test`: 103 passed, 0 failed (10 new in `panel::tests`).
- `tools/make_content.py --check`: 449 generated files match. `tools/make_cosmic.py --check`: 39 match.
