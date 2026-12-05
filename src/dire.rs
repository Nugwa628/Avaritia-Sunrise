//! `BlockDireCrafting`, `TileEntityDireCrafting`, `ContainerExtremeCrafting` and `InventoryDireCrafting`: the Dire
//! (Extreme) Crafting Table, on the server.
//!
//! - Its slots are the block entity's own (`block_container`), as in Java: slot 0 the result, 1 to 81 the 9x9 grid
//!   (row-major). They are saved with the block; hoppers reach none of them (`getAccessibleSlotsFromSide` is empty).
//! - The menu (`avaritia:dire_crafting`) shows them; `menu_slot_changed` sets the result from the grid
//!   (`onCraftMatrixChanged`), `menu_slot_take` uses one of each grid stack per craft taken (`SlotCrafting`).
//! - Breaking it drops the grid but not the result (`breakBlock` drops slots 1 to 81).

use crate::crafting::{self, CELLS, RecipeData, Shape};
use mod_api::serde_json::Value;
use mod_api::*;
use std::cell::RefCell;
use std::sync::Arc;

pub(crate) const BLOCK: &str = "avaritia:dire_crafting";
pub(crate) const MENU: &str = "avaritia:dire_crafting";
/// The recipe type of the `avaritia:extreme_shaped` / `avaritia:extreme_shapeless` serializers.
pub(crate) const RECIPE_TYPE: &str = "avaritia:extreme_crafting";
pub(crate) const RESULT: usize = 0;
pub(crate) const SLOTS: usize = 1 + CELLS;

/// `TileEntityDireCrafting`'s inventory: 82 slots, none reachable from a side.
pub(crate) fn container() -> ModContainer {
    ModContainer {
        slots: SLOTS,
        faces: std::array::from_fn(|_| Vec::new()),
        inputs: Vec::new(),
        outputs: Vec::new(),
        insert_rules: Vec::new(),
        menu: Some(MENU.to_owned()),
        ..Default::default()
    }
}

// ---- The recipes, resolved against the game once per load of the recipe table.

struct Compiled {
    shape: Shape,
    ingredients: Vec<Option<Ingredient>>,
    result: ItemStack,
}

struct Table {
    /// The recipe list these were compiled from (compared by content: see [`same_recipes`]).
    source: Arc<[Recipe]>,
    recipes: Vec<Compiled>,
}

thread_local! {
    /// The server thread's compiled recipes.
    static TABLE: RefCell<Option<Table>> = const { RefCell::new(None) };
}

fn ingredient(host: &dyn Host, json: &Value) -> Option<Ingredient> {
    host.recipe_ingredient(&json.to_string()).ok().flatten()
}

fn has_members(host: &dyn Host, tag: &str) -> bool {
    ingredient(host, &Value::String(format!("#{tag}")))
        .and_then(|i| i.item_keys(host).ok())
        .is_some_and(|k| !k.is_empty())
}

fn compile(host: &dyn Host, recipe: &Recipe) -> Option<Compiled> {
    let cfg = crate::config::current();
    let data: RecipeData = crafting::parse(recipe.json.as_ref())
        .ok()?
        .keep_entries(|tag| crate::config::material_enabled(&cfg, tag) && has_members(host, tag));
    let result = host.recipe_result(&data.result.to_string()).ok().flatten()?;
    let ingredients = data.ingredients.iter().map(|j| ingredient(host, j)).collect();
    Some(Compiled { shape: data.shape, ingredients, result })
}

/// Whether two listings hold the same recipes. `recipes_of_type` hands out a new `Arc` on every call, so the
/// pointer alone would recompile the table (and re-resolve every ingredient) on each slot change.
fn same_recipes(a: &Arc<[Recipe]>, b: &Arc<[Recipe]>) -> bool {
    Arc::ptr_eq(a, b)
        || (a.len() == b.len() && a.iter().zip(b.iter()).all(|(a, b)| a.id == b.id && (Arc::ptr_eq(&a.json, &b.json) || a.json == b.json)))
}

/// `ExtremeCraftingManager.findMatchingRecipe` for the grid's stacks.
pub(crate) fn find(host: &dyn Host, grid: &[Option<ItemStack>]) -> Option<ItemStack> {
    if grid.iter().all(Option::is_none) {
        return None;
    }
    let source = host.recipes_of_type(RECIPE_TYPE);
    TABLE.with(|t| {
        let mut t = t.borrow_mut();
        if t.as_ref().is_none_or(|t| !same_recipes(&t.source, &source)) {
            let recipes = source.iter().filter_map(|r| compile(host, r)).collect();
            *t = Some(Table { source: source.clone(), recipes });
        }
        let table = t.as_ref()?;
        let hit = crafting::find(&table.recipes, grid, |r| &r.shape, |r, i, s| {
            r.ingredients.get(i).and_then(Option::as_ref).is_some_and(|ing| ing.test(host, s))
        })?;
        Some(hit.result.clone())
    })
}

// ---- The menu.

/// `onCraftMatrixChanged`: the result follows the grid.
pub(crate) fn slots_changed(host: &mut dyn ServerHost, event: &mut MenuSlotChangedEvent<'_>) {
    if event.menu != MENU {
        return;
    }
    let grid: Vec<Option<ItemStack>> = (1..SLOTS).map(|i| event.context.slot(MenuContainer::Main, i)).collect();
    let result = find(&*host, &grid);
    if event.context.slot(MenuContainer::Main, RESULT) != result {
        event.outputs.push(MenuSlotWrite::new(MenuContainer::Main, RESULT, result));
    }
}

/// `SlotCrafting.onPickupFromSlot` with `InventoryDireCrafting.decrStackSize`: each craft taken uses one of every
/// grid stack.
pub(crate) fn result_taken(event: &mut MenuSlotTakeEvent<'_>) {
    if event.menu != MENU || event.slot != RESULT {
        return;
    }
    let _ = event.subject.with_view(|mut entity| {
        for slot in 1..SLOTS as u32 {
            if let Some(stack) = entity.item_slot(slot).and_then(|s| s.to_owned()) {
                let _ = entity.set_item_slot(slot, stack.shrink(1));
            }
        }
    });
}

/// `onBlockActivated`: the table's menu opens.
pub(crate) fn open(host: &mut dyn ServerHost, click: &BlockClick<'_>) -> Option<InteractionResult> {
    let level = host.level(host.dimension())?;
    let player = host.player(click.player)?;
    let entity = host.block_entity(level, click.pos)?;
    let _ = player.open_menu(host, entity);
    Some(InteractionResult::SuccessServer)
}

/// `breakBlock`: the grid scatters, the result does not.
pub(crate) fn before_removal(event: &mut PreRemoveSideEffectsEvent<'_>) {
    event.effects.set_keep_contents(true);
    for slot in 1..SLOTS as u32 {
        let _ = event.effects.drop_slot(event.entity.copy_item_slot(slot));
    }
}
