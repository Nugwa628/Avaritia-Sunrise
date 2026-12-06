//! `compat/nei`: `ExtremeShapedRecipeHandler`, `ExtremeShapelessRecipeHandler`, `CompressionHandler` and
//! `NEIAvaritiaConfig`, as categories of the built-in JEI this Sunrise build ships (`.sunrise/sdk/api/builtin/jei`,
//! mod id `jei`, 26.3.0, off until the player switches it on).
//!
//! - Xtreme Crafting (`crafting.extreme`) and Xtreme Shapeless (`crafting.extreme.shapeless`), NEI's two handlers:
//!   the 9x9 grid and the result where NEI puts them, on `extreme_nei.png` as NEI draws it. The Dire Crafting Table
//!   is their workstation, and the screen's arrow (NEI's transfer rect, (166, 74, 24, 18) on the card) opens both.
//! - Neutronium Compressor (`crafting.extreme_compression`): the input with the cost as its count, the arrow filling
//!   over 48 ticks and the singularity, on `compressor.png`'s region NEI draws. The compressor is its workstation, and
//!   its screen's arrow area opens it.
//!
//! The recipes are the ones in force (`recipes_of_type`: load conditions held, so a config-gated recipe shows only
//! when it loaded; the server sends its own, see `datapack_sync` in `lib.rs`). The catalyst's optional entries are
//! kept as the table keeps them (`RecipeData::keep_entries`), and a recipe with an ingredient nothing fills (an
//! empty tag, NEI's "ore handler, no ores") is left out, as NEI leaves it out. R on a result finds its recipes, U on
//! an ingredient the recipes that use it, U on the table or the compressor its categories (JEI's own lookups over
//! the slots set here).
//!
//! The positions are worked out without the game below, for `cargo test`.

use crate::crafting::{RecipeData, Shape, SIDE};
use mod_api::serde_json::Value;

/// JEI category ids. NEI's handlers had none; these are the recipe types' own where there is one.
pub(crate) const EXTREME: &str = "avaritia:extreme_crafting";
pub(crate) const EXTREME_SHAPELESS: &str = "avaritia:extreme_shapeless";
pub(crate) const COMPRESSION: &str = "avaritia:compressor";

/// NEI's `PositionedStack` is an item's corner; JEI's slot is the 18-pixel frame around it.
pub(crate) const fn frame(item: [i32; 2]) -> [i32; 2] {
    [item[0] - 1, item[1] - 1]
}

// ---- Xtreme Crafting.

/// `drawBackground`: `extreme_nei.png`'s 256 by 208 drawn at (-9, -20) of NEI's card. The JEI card starts at the
/// texture's corner, so every NEI position moves by this much.
pub(crate) const EXTREME_SHIFT: [i32; 2] = [9, 20];
pub(crate) const EXTREME_SIZE: [i32; 2] = [256, 208];
pub(crate) const EXTREME_TEXTURE: &str = "avaritia:gui/extreme_nei";
/// `new PositionedStack(out, 201, 75)`.
pub(crate) const EXTREME_RESULT: [i32; 2] = [201 + EXTREME_SHIFT[0], 75 + EXTREME_SHIFT[1]];

/// `new PositionedStack(item, 3 + x * 18, 3 + y * 18)`, on the JEI card.
pub(crate) const fn extreme_cell(col: usize, row: usize) -> [i32; 2] {
    [3 + col as i32 * 18 + EXTREME_SHIFT[0], 3 + row as i32 * 18 + EXTREME_SHIFT[1]]
}

/// Where each ingredient goes, as (item corner, ingredient index):
/// - shaped (`CachedExtremeRecipe.setIngredients`): the pattern from the grid's top left, as written (not mirrored),
///   empty cells left out;
/// - shapeless (`CachedExtremeShapelessRecipe.setIngredients`): the entries in order, nine to a row.
pub(crate) fn extreme_cells(shape: &Shape) -> Vec<([i32; 2], usize)> {
    match shape {
        Shape::Shaped { width, height, cells } => {
            let mut out = Vec::new();
            for row in 0..*height {
                for col in 0..*width {
                    if let Some(Some(i)) = cells.get(col + row * width) {
                        out.push((extreme_cell(col, row), *i));
                    }
                }
            }
            out
        }
        Shape::Shapeless(order) => {
            order.iter().take(SIDE * SIDE).enumerate().map(|(n, &i)| (extreme_cell(n % SIDE, n / SIDE), i)).collect()
        }
    }
}

// ---- Neutronium Compressor.

/// `TemplateRecipeHandler.drawBackground`: the GUI texture's (5, 11, 166, 65) at the card's corner.
pub(crate) const COMPRESSOR_UV: [i32; 4] = [5, 11, 166, 65];
pub(crate) const COMPRESSOR_SIZE: [i32; 2] = [COMPRESSOR_UV[2], COMPRESSOR_UV[3]];
pub(crate) const COMPRESSOR_TEXTURE: &str = "avaritia:gui/compressor";
/// `new PositionedStack(ingredient, 51, 16)` and `(output, 111, 16)`.
pub(crate) const COMPRESSOR_INPUT: [i32; 2] = [51, 16];
pub(crate) const COMPRESSOR_OUTPUT: [i32; 2] = [111, 16];
/// `drawProgressBar(74, 15, 176, 14, 24, 16, 48, 0)`: at (74, 15), from the texture's (176, 14), 24 by 16, filling
/// left to right over 48 ticks.
pub(crate) const COMPRESSOR_ARROW: [i32; 2] = [74, 15];
pub(crate) const COMPRESSOR_ARROW_UV: [i32; 4] = [176, 14, 24, 16];
pub(crate) const COMPRESSOR_ARROW_TICKS: i64 = 48;

/// The arrow's width `ticks` into the cycle: `(int) (w * ((cycleticks % ticks) / (float) ticks))`.
pub(crate) fn compressor_arrow_width(ticks: i64) -> i32 {
    let w = i64::from(COMPRESSOR_ARROW_UV[2]);
    (w * ticks.rem_euclid(COMPRESSOR_ARROW_TICKS) / COMPRESSOR_ARROW_TICKS) as i32
}

// ---- The screens' areas that open the categories.

/// NEI offsets a handler's transfer rects by the GUI's recipe offset, (5, 11) unless a mod registers another (Avaritia
/// registers none): card (x, y) is GUI (x + 5, y + 11).
pub(crate) const GUI_OFFSET: [i32; 2] = [5, 11];

/// `new Rectangle(166, 74, 24, 18)` in both extreme handlers, on `GUIExtremeCrafting`.
pub(crate) const DIRE_CLICK: [i32; 4] = [166 + GUI_OFFSET[0], 74 + GUI_OFFSET[1], 24, 18];
/// `new Rectangle(74, 23, 24, 18)` in `CompressionHandler`, on `GUICompressor`.
pub(crate) const COMPRESSOR_CLICK: [i32; 4] = [74 + GUI_OFFSET[0], 23 + GUI_OFFSET[1], 24, 18];

// ---- What a card holds, built without the game.

/// One recipe card: each input slot's item corner and the stacks it cycles through, and the result.
#[derive(Clone, Debug, PartialEq)]
pub(crate) struct Card<S> {
    pub shapeless: bool,
    pub inputs: Vec<([i32; 2], Vec<S>)>,
    pub output: ([i32; 2], S),
}

/// An extreme recipe's card. `resolve` gives the stacks an ingredient's JSON stands for; a recipe with an ingredient
/// that gives none is left out (`forgeExtremeShapedRecipe` / `forgeExtremeShapelessRecipe` return `null` for an
/// empty ore list).
pub(crate) fn extreme_card<S: Clone>(data: &RecipeData, result: S, resolve: impl Fn(&Value) -> Option<Vec<S>>) -> Option<Card<S>> {
    let mut resolved: Vec<Option<Vec<S>>> = vec![None; data.ingredients.len()];
    let mut inputs = Vec::new();
    for (at, i) in extreme_cells(&data.shape) {
        if resolved[i].is_none() {
            resolved[i] = Some(resolve(&data.ingredients[i]).filter(|s| !s.is_empty())?);
        }
        inputs.push((at, resolved[i].clone()?));
    }
    Some(Card { shapeless: matches!(data.shape, Shape::Shapeless(_)), inputs, output: (EXTREME_RESULT, result) })
}

/// A compressor recipe's card: the input's stacks (each already `cost` items: `computeVisuals`), the singularity.
/// None when the ingredient gives no stacks (`safeOre`).
pub(crate) fn compressor_card<S>(inputs: Vec<S>, result: S) -> Option<Card<S>> {
    if inputs.is_empty() {
        return None;
    }
    Some(Card { shapeless: false, inputs: vec![(COMPRESSOR_INPUT, inputs)], output: (COMPRESSOR_OUTPUT, result) })
}

/// The stack a slot shows `gui_ticks` (twentieths of a second) in: JEI turns its slots once a second, and the card's
/// background is drawn over JEI's slots, so the items are drawn again with the same choice.
pub(crate) fn cycled<S>(stacks: &[S], gui_ticks: i32) -> Option<&S> {
    if stacks.is_empty() {
        return None;
    }
    let n = (gui_ticks.max(0) / 20) as usize;
    stacks.get(n % stacks.len())
}

/// Whether `mouse` (card pixels) is over the 16-pixel item at `item`.
pub(crate) fn over(item: [i32; 2], mouse: [f32; 2]) -> bool {
    let (x, y) = (item[0] as f32, item[1] as f32);
    mouse[0] >= x && mouse[0] < x + 16.0 && mouse[1] >= y && mouse[1] < y + 16.0
}

// ---- The JEI plugin.

mod jei_plugin {
    use super::*;
    use jei::{
        CatalystRegistration, CategoryRegistration, FocusGroup, GuiHandlerRegistration, JeiPlugin, RecipeCategory,
        RecipeLayoutBuilder, RecipeRegistration, RecipeSlot, RecipeTypeId, Rect2i, RegisteredRecipe,
    };
    use mod_api::*;
    use std::sync::Arc;

    /// The workstations, resolved when JEI asks for plugins.
    pub(crate) struct Plugin {
        pub dire: Option<ItemKey>,
        pub compressor: Option<ItemKey>,
    }

    fn key(host: &dyn Host, id: &str) -> Option<ItemKey> {
        host.item_key(&Identifier::parse(id).ok()?)
    }

    pub(crate) fn plugin(host: &dyn Host) -> Plugin {
        Plugin { dire: key(host, crate::dire::BLOCK), compressor: key(host, crate::compressor::BLOCK) }
    }

    fn stacks(host: &dyn Host, json: &Value, count: u32) -> Option<Vec<ItemStack>> {
        let keys = crate::dire::ingredient(host, json)?.item_keys(host).ok()?;
        Some(keys.iter().filter_map(|&k| ItemStack::new(k, count)).collect())
    }

    /// `ExtremeCraftingManager.getRecipeList()` as cards, by category.
    fn extreme(host: &dyn Host, cfg: &crate::config::Config) -> (Vec<RegisteredRecipe>, Vec<RegisteredRecipe>) {
        let (mut shaped, mut shapeless) = (Vec::new(), Vec::new());
        for recipe in host.recipes_of_type(crate::dire::RECIPE_TYPE).iter() {
            let Ok(data) = crate::crafting::parse(recipe.json.as_ref()) else { continue };
            let data = data.keep_entries(|tag| crate::config::material_enabled(cfg, tag) && crate::dire::has_members(host, tag));
            let Some(result) = host.recipe_result(&data.result.to_string()).ok().flatten() else { continue };
            let Some(card) = extreme_card(&data, result, |j| stacks(host, j, 1)) else { continue };
            let list = if card.shapeless { &mut shapeless } else { &mut shaped };
            list.push(RegisteredRecipe::new(Some(recipe.id.clone()), card));
        }
        (shaped, shapeless)
    }

    /// `CompressorManager.getRecipes()` as cards, the input's count the cost the compressor asks (`getPrice`).
    fn compression(host: &dyn Host, cfg: &crate::config::Config) -> Vec<RegisteredRecipe> {
        let mut out = Vec::new();
        for recipe in host.recipes_of_type(crate::compressor::RECIPE_TYPE).iter() {
            let Some((ingredient, cost, result)) = crate::compressor::parse(recipe.json.as_ref()) else { continue };
            let cost = u32::try_from(cfg.compressor_cost(cost)).unwrap_or(1).max(1);
            let Some(result) = host.recipe_result(&result.to_string()).ok().flatten() else { continue };
            let Some(card) = compressor_card(stacks(host, ingredient, cost).unwrap_or_default(), result) else { continue };
            out.push(RegisteredRecipe::new(Some(recipe.id.clone()), card));
        }
        out
    }

    impl JeiPlugin for Plugin {
        fn plugin_uid(&self) -> String {
            "avaritia:nei".to_owned()
        }

        fn register_categories(&self, reg: &mut CategoryRegistration) {
            reg.add_category(Arc::new(Extreme { id: EXTREME, title: "crafting.extreme" }));
            reg.add_category(Arc::new(Extreme { id: EXTREME_SHAPELESS, title: "crafting.extreme.shapeless" }));
            reg.add_category(Arc::new(Compression));
        }

        fn register_recipes(&self, host: &dyn ClientHost, reg: &mut RecipeRegistration) {
            let cfg = crate::panel_sync::client_config();
            let (shaped, shapeless) = extreme(host, &cfg);
            reg.add_registered_recipes(RecipeTypeId::new(EXTREME), shaped);
            reg.add_registered_recipes(RecipeTypeId::new(EXTREME_SHAPELESS), shapeless);
            reg.add_registered_recipes(RecipeTypeId::new(COMPRESSION), compression(host, &cfg));
        }

        fn register_recipe_catalysts(&self, reg: &mut CatalystRegistration) {
            if let Some(dire) = self.dire {
                reg.add_item_catalyst(RecipeTypeId::new(EXTREME), ItemStack::of(dire));
                reg.add_item_catalyst(RecipeTypeId::new(EXTREME_SHAPELESS), ItemStack::of(dire));
            }
            if let Some(compressor) = self.compressor {
                reg.add_item_catalyst(RecipeTypeId::new(COMPRESSION), ItemStack::of(compressor));
            }
        }

        fn register_gui_handlers(&self, reg: &mut GuiHandlerRegistration) {
            let rect = |r: [i32; 4]| Rect2i::new(r[0], r[1], r[2], r[3]);
            reg.add_recipe_click_area(
                crate::dire::MENU,
                rect(DIRE_CLICK),
                vec![RecipeTypeId::new(EXTREME), RecipeTypeId::new(EXTREME_SHAPELESS)],
            );
            reg.add_recipe_click_area(crate::compressor::MENU, rect(COMPRESSOR_CLICK), vec![RecipeTypeId::new(COMPRESSION)]);
        }
    }

    fn set_card(builder: &mut RecipeLayoutBuilder, recipe: &RegisteredRecipe) {
        let Some(card) = recipe.downcast_ref::<Card<ItemStack>>() else { return };
        if card.shapeless {
            builder.set_shapeless();
        }
        for (at, stacks) in &card.inputs {
            let [x, y] = frame(*at);
            builder.add_input_slot(x, y).add_item_stacks(stacks.iter().cloned()).set_background(false);
        }
        let [x, y] = frame(card.output.0);
        builder.add_output_slot(x, y).add_item_stack(card.output.1.clone()).set_background(false);
    }

    fn draw_stack(draw: &mut dyn DrawContext, stack: &ItemStack, at: [f32; 2]) {
        if stack.count() > 1 {
            draw.gui_draw_item_with(stack, at, Some(&stack.count().to_string()));
        } else {
            draw.item_stack(stack, at, 16.0);
        }
    }

    /// The card's items, drawn again over its background, with vanilla's highlight under the pointer.
    fn draw_items(card: &Card<ItemStack>, draw: &mut dyn DrawContext, origin: [f32; 2], mouse: [f32; 2], gui_ticks: i32) {
        let slots = card.inputs.iter().map(|(at, s)| (*at, cycled(s, gui_ticks))).chain(std::iter::once((card.output.0, Some(&card.output.1))));
        for (at, stack) in slots {
            let pos = [origin[0] + at[0] as f32, origin[1] + at[1] as f32];
            if let Some(stack) = stack {
                draw_stack(draw, stack, pos);
            }
            if over(at, mouse) {
                draw.fill([pos[0], pos[1], 16.0, 16.0], 0x80FF_FFFF);
            }
        }
    }

    fn size_f(size: [i32; 2]) -> [f32; 2] {
        [size[0] as f32, size[1] as f32]
    }

    struct Extreme {
        id: &'static str,
        title: &'static str,
    }

    impl RecipeCategory for Extreme {
        fn recipe_type(&self) -> RecipeTypeId {
            RecipeTypeId::new(self.id)
        }
        fn title(&self) -> Text {
            Text::translate(self.title, vec![])
        }
        fn width(&self) -> i32 {
            EXTREME_SIZE[0]
        }
        fn height(&self) -> i32 {
            EXTREME_SIZE[1]
        }
        fn set_recipe(&self, builder: &mut RecipeLayoutBuilder, recipe: &RegisteredRecipe, _focuses: &FocusGroup) {
            set_card(builder, recipe);
        }
        fn draw(&self, recipe: &RegisteredRecipe, _slots: &[RecipeSlot], draw: &mut dyn DrawContext, origin: [f32; 2], mouse: [f32; 2], gui_ticks: i32) {
            let Some(card) = recipe.downcast_ref::<Card<ItemStack>>() else { return };
            let [w, h] = size_f(EXTREME_SIZE);
            draw.sprite(EXTREME_TEXTURE, [0.0, 0.0, w, h], [origin[0], origin[1], w, h], None);
            draw_items(card, draw, origin, mouse, gui_ticks);
        }
    }

    struct Compression;

    impl RecipeCategory for Compression {
        fn recipe_type(&self) -> RecipeTypeId {
            RecipeTypeId::new(COMPRESSION)
        }
        fn title(&self) -> Text {
            Text::translate("crafting.extreme_compression", vec![])
        }
        fn width(&self) -> i32 {
            COMPRESSOR_SIZE[0]
        }
        fn height(&self) -> i32 {
            COMPRESSOR_SIZE[1]
        }
        fn set_recipe(&self, builder: &mut RecipeLayoutBuilder, recipe: &RegisteredRecipe, _focuses: &FocusGroup) {
            set_card(builder, recipe);
        }
        fn draw(&self, recipe: &RegisteredRecipe, _slots: &[RecipeSlot], draw: &mut dyn DrawContext, origin: [f32; 2], mouse: [f32; 2], gui_ticks: i32) {
            let Some(card) = recipe.downcast_ref::<Card<ItemStack>>() else { return };
            let [u, v, w, h] = COMPRESSOR_UV.map(|n| n as f32);
            draw.sprite(COMPRESSOR_TEXTURE, [u, v, w, h], [origin[0], origin[1], w, h], None);
            let fill = compressor_arrow_width(i64::from(gui_ticks));
            if fill > 0 {
                let [u, v, _, h] = COMPRESSOR_ARROW_UV.map(|n| n as f32);
                let at = [origin[0] + COMPRESSOR_ARROW[0] as f32, origin[1] + COMPRESSOR_ARROW[1] as f32];
                draw.sprite(COMPRESSOR_TEXTURE, [u, v, fill as f32, h], [at[0], at[1], fill as f32, h], None);
            }
            draw_items(card, draw, origin, mouse, gui_ticks);
        }
    }
}

pub(crate) use jei_plugin::plugin;

#[cfg(test)]
mod tests {
    use super::*;
    use crate::crafting::parse;
    use mod_api::serde_json::json;

    #[test]
    fn the_grid_and_result_sit_where_nei_draws_them_on_the_texture() {
        // NEI's (3, 3) and (201, 75), moved by the texture's (-9, -20): the first cell's item lands at the texture's
        // (12, 23), one pixel inside the slot frame at (11, 22); the result in the big slot.
        assert_eq!(extreme_cell(0, 0), [12, 23]);
        assert_eq!(extreme_cell(8, 8), [12 + 8 * 18, 23 + 8 * 18]);
        assert_eq!(EXTREME_RESULT, [210, 95]);
        assert_eq!(frame(extreme_cell(0, 0)), [11, 22]);
        // Everything fits on the card.
        let [x, y] = extreme_cell(8, 8);
        assert!(x + 16 <= EXTREME_SIZE[0] && y + 16 <= EXTREME_SIZE[1]);
        assert!(EXTREME_RESULT[0] + 16 <= EXTREME_SIZE[0]);
    }

    #[test]
    fn a_shaped_pattern_starts_at_the_top_left_and_skips_empty_cells() {
        let shape = Shape::Shaped { width: 2, height: 2, cells: vec![Some(0), None, None, Some(1)] };
        assert_eq!(extreme_cells(&shape), vec![(extreme_cell(0, 0), 0), (extreme_cell(1, 1), 1)]);
    }

    #[test]
    fn shapeless_entries_fill_rows_of_nine() {
        let order: Vec<usize> = (0..12).collect();
        let cells = extreme_cells(&Shape::Shapeless(order));
        assert_eq!(cells.len(), 12);
        assert_eq!(cells[8], (extreme_cell(8, 0), 8));
        assert_eq!(cells[9], (extreme_cell(0, 1), 9));
        assert_eq!(cells[11], (extreme_cell(2, 1), 11));
    }

    #[test]
    fn a_kept_out_catalyst_entry_leaves_no_slot() {
        let data = parse(&json!({
            "type": "avaritia:extreme_shapeless",
            "ingredients": ["minecraft:diamond", {"ingredient": "#c:ingots/tin", "only_if_tag_has_members": "c:ingots/tin"}, "minecraft:emerald"],
            "result": {"id": "avaritia:infinity_catalyst"}
        }))
        .unwrap()
        .keep_entries(|_| false);
        let card = extreme_card(&data, "catalyst".to_owned(), |j| Some(vec![j.as_str().unwrap_or("?").to_owned()])).unwrap();
        assert!(card.shapeless);
        let shown: Vec<_> = card.inputs.iter().map(|(at, s)| (*at, s[0].as_str())).collect();
        assert_eq!(shown, vec![(extreme_cell(0, 0), "minecraft:diamond"), (extreme_cell(1, 0), "minecraft:emerald")]);
        assert_eq!(card.output, (EXTREME_RESULT, "catalyst".to_owned()));
    }

    #[test]
    fn an_ingredient_nothing_fills_leaves_the_recipe_out() {
        let data = parse(&json!({
            "type": "avaritia:extreme_shaped",
            "pattern": ["AB"],
            "key": {"A": "minecraft:stone", "B": "#c:ingots/nothing"},
            "result": {"id": "minecraft:stone"}
        }))
        .unwrap();
        let resolve = |j: &Value| match j.as_str() {
            Some(s) if s.starts_with('#') => Some(Vec::new()),
            Some(s) => Some(vec![s.to_owned()]),
            None => None,
        };
        assert_eq!(extreme_card(&data, "r".to_owned(), resolve), None);
        // A refused ingredient (None) is the same.
        assert_eq!(extreme_card(&data, "r".to_owned(), |_| None::<Vec<String>>), None);
    }

    #[test]
    fn a_shaped_card_repeats_an_ingredient_in_each_of_its_cells() {
        let data = parse(&json!({
            "type": "avaritia:extreme_shaped",
            "pattern": ["AA", " A"],
            "key": {"A": ["minecraft:stone", "minecraft:dirt"]},
            "result": {"id": "minecraft:stone"}
        }))
        .unwrap();
        let card = extreme_card(&data, 0, |j| Some((0..j.as_array().map_or(0, Vec::len)).collect())).unwrap();
        assert!(!card.shapeless);
        let at: Vec<_> = card.inputs.iter().map(|(a, s)| (*a, s.len())).collect();
        assert_eq!(at, vec![(extreme_cell(0, 0), 2), (extreme_cell(1, 0), 2), (extreme_cell(1, 1), 2)]);
    }

    #[test]
    fn the_compressor_card_is_the_gui_region_nei_draws() {
        // The card's (51, 16) and (111, 16) are the screen's slots (56, 27) and (116, 27) less the (5, 11) region
        // corner; the arrow's (74, 15) is the screen's (79, 26).
        let [u, v, ..] = COMPRESSOR_UV;
        assert_eq!([COMPRESSOR_INPUT[0] + u, COMPRESSOR_INPUT[1] + v], [56, 27]);
        assert_eq!([COMPRESSOR_OUTPUT[0] + u, COMPRESSOR_OUTPUT[1] + v], [116, 27]);
        assert_eq!([COMPRESSOR_ARROW[0] + u, COMPRESSOR_ARROW[1] + v], [79, 26]);
        assert_eq!(compressor_card(Vec::<u8>::new(), 1), None);
        let card = compressor_card(vec![7], 9).unwrap();
        assert_eq!(card.inputs, vec![(COMPRESSOR_INPUT, vec![7])]);
        assert_eq!(card.output, (COMPRESSOR_OUTPUT, 9));
    }

    #[test]
    fn the_compressor_arrow_fills_over_48_ticks() {
        assert_eq!(compressor_arrow_width(0), 0);
        assert_eq!(compressor_arrow_width(24), 12);
        assert_eq!(compressor_arrow_width(47), 23);
        assert_eq!(compressor_arrow_width(48), 0);
        assert_eq!(compressor_arrow_width(-1), 23);
    }

    #[test]
    fn click_areas_are_nei_transfer_rects_moved_onto_the_screens() {
        assert_eq!(DIRE_CLICK, [171, 85, 24, 18]);
        // The Dire screen's arrow, between the grid (ends at x 12 + 9 * 18 = 174) and the result at (210, 80).
        assert!(DIRE_CLICK[0] < 210 && DIRE_CLICK[1] <= 80 + 16 && DIRE_CLICK[1] + DIRE_CLICK[3] >= 80);
        assert_eq!(COMPRESSOR_CLICK, [79, 34, 24, 18]);
        // NEI's rect overlaps the screen's arrow (79, 26, 24, 16) by its lower half, as on 1.7.10.
        assert!(COMPRESSOR_CLICK[1] < 26 + 16);
    }

    #[test]
    fn slots_turn_once_a_second_as_jei_turns_them() {
        let s = [1, 2, 3];
        assert_eq!(cycled(&s, 0), Some(&1));
        assert_eq!(cycled(&s, 19), Some(&1));
        assert_eq!(cycled(&s, 20), Some(&2));
        assert_eq!(cycled(&s, 60), Some(&1));
        assert_eq!(cycled::<u8>(&[], 5), None);
        assert!(over([10, 10], [10.0, 25.9]));
        assert!(!over([10, 10], [26.0, 10.0]));
    }
}
