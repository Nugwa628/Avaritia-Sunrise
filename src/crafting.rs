//! `ExtremeCraftingManager`, `ExtremeShapedRecipe`, `ExtremeShapedOreRecipe`, `ExtremeShapelessRecipe` and the
//! `ShapelessOreRecipe`s Avaritia adds to the 9x9 table: the matching, kept free of the game so `cargo test` runs it.
//!
//! The recipes themselves are data (`data/avaritia/recipe/extreme/*.json`, written by `tools/make_content.py`):
//! - `avaritia:extreme_shaped`: `pattern` (up to 9 rows of up to 9 cells, all one width), `key`, `result`;
//! - `avaritia:extreme_shapeless`: `ingredients`, each `{"ingredient": ...}` and optionally
//!   `"only_if_tag_has_members": "<tag>"` (Grinder adds a singularity to the catalyst only when its ore name has
//!   members), and `result`.
//!
//! `src/dire.rs` compiles them against the game (`Host::recipe_ingredient`, `Host::recipe_result`) and matches the
//! table's grid with [`find`].

use mod_api::serde_json::Value;

/// The grid's side: `InventoryDireCrafting` is 9 by 9.
pub const SIDE: usize = 9;
/// Its cells, row-major (`getStackInRowAndColumn(col, row)` is cell `col + row * 9`).
pub const CELLS: usize = SIDE * SIDE;

/// A recipe's shape, its ingredients as indices into the recipe's own ingredient list.
#[derive(Clone, Debug, PartialEq)]
pub enum Shape {
    /// `ExtremeShapedRecipe`: `width` x `height` cells, row-major, `None` for an empty cell.
    Shaped { width: usize, height: usize, cells: Vec<Option<usize>> },
    /// `ExtremeShapelessRecipe` / `ShapelessOreRecipe`: each ingredient once, any cells.
    Shapeless(Vec<usize>),
}

/// A recipe file read into its shape and the JSON of each of its ingredients, before the game resolves them.
#[derive(Clone, Debug, PartialEq)]
pub struct RecipeData {
    pub shape: Shape,
    /// Each ingredient's JSON (`"minecraft:iron_block"`, `"#minecraft:logs"`, a list), in index order.
    pub ingredients: Vec<Value>,
    /// For shapeless entries: the tag that must have members for the entry to count, by ingredient index.
    pub only_if: Vec<Option<String>>,
    pub result: Value,
}

/// Why a recipe file was refused.
#[derive(Debug, PartialEq)]
pub struct BadRecipe(pub String);

fn bad(s: impl Into<String>) -> BadRecipe {
    BadRecipe(s.into())
}

/// `addRecipe` / `addExtremeShapedOreRecipe` / `addShapelessOreRecipe`: read one recipe file.
pub fn parse(json: &Value) -> Result<RecipeData, BadRecipe> {
    let kind = json.get("type").and_then(Value::as_str).unwrap_or_default();
    let result = json.get("result").cloned().ok_or_else(|| bad("no result"))?;
    match kind {
        "avaritia:extreme_shaped" => {
            let rows: Vec<&str> = json
                .get("pattern")
                .and_then(Value::as_array)
                .ok_or_else(|| bad("no pattern"))?
                .iter()
                .map(|r| r.as_str().ok_or_else(|| bad("a pattern row is not text")))
                .collect::<Result<_, _>>()?;
            let height = rows.len();
            let width = rows.first().map_or(0, |r| r.chars().count());
            if height == 0 || height > SIDE || width == 0 || width > SIDE {
                return Err(bad(format!("pattern is {width}x{height}, not within 9x9")));
            }
            if rows.iter().any(|r| r.chars().count() != width) {
                return Err(bad("pattern rows differ in width"));
            }
            let key = json.get("key").and_then(Value::as_object).ok_or_else(|| bad("no key"))?;
            let mut symbols: Vec<char> = Vec::new();
            let mut ingredients = Vec::new();
            for (k, v) in key {
                let mut chars = k.chars();
                let (Some(c), None) = (chars.next(), chars.next()) else { return Err(bad(format!("key `{k}` is not one character"))) };
                if c == ' ' {
                    return Err(bad("the space is the empty cell, not a key"));
                }
                symbols.push(c);
                ingredients.push(v.clone());
            }
            let mut cells = Vec::with_capacity(width * height);
            for row in &rows {
                for c in row.chars() {
                    if c == ' ' {
                        cells.push(None);
                    } else {
                        let i = symbols.iter().position(|s| *s == c).ok_or_else(|| bad(format!("`{c}` is not in the key")))?;
                        cells.push(Some(i));
                    }
                }
            }
            let only_if = vec![None; ingredients.len()];
            Ok(RecipeData { shape: Shape::Shaped { width, height, cells }, ingredients, only_if, result })
        }
        "avaritia:extreme_shapeless" => {
            let list = json.get("ingredients").and_then(Value::as_array).ok_or_else(|| bad("no ingredients"))?;
            if list.is_empty() || list.len() > CELLS {
                return Err(bad(format!("{} ingredients, not 1 to 81", list.len())));
            }
            let mut ingredients = Vec::new();
            let mut only_if = Vec::new();
            for e in list {
                let (ing, cond) = match e {
                    Value::Object(o) if o.contains_key("ingredient") => (
                        o["ingredient"].clone(),
                        o.get("only_if_tag_has_members").and_then(Value::as_str).map(str::to_owned),
                    ),
                    other => (other.clone(), None),
                };
                ingredients.push(ing);
                only_if.push(cond);
            }
            let order = (0..ingredients.len()).collect();
            Ok(RecipeData { shape: Shape::Shapeless(order), ingredients, only_if, result })
        }
        other => Err(bad(format!("`{other}` is not an extreme recipe"))),
    }
}

impl RecipeData {
    /// The shapeless entries whose condition holds (`catalyst.getInput().add(...)` only when the ore name has
    /// members); a shaped recipe is unchanged.
    pub fn keep_entries(mut self, has_members: impl Fn(&str) -> bool) -> Self {
        if let Shape::Shapeless(order) = &mut self.shape {
            order.retain(|&i| self.only_if[i].as_deref().is_none_or(&has_members));
        }
        self
    }
}

/// `ExtremeShapedRecipe.matches`: every placement of the pattern in the grid, each mirrored then as written;
/// every cell outside the pattern must be empty.
pub fn shaped_matches<S>(width: usize, height: usize, cells: &[Option<usize>], grid: &[Option<S>], test: &dyn Fn(usize, &S) -> bool) -> bool {
    for x in 0..=SIDE - width {
        for y in 0..=SIDE - height {
            if check(width, height, cells, grid, x, y, true, test) || check(width, height, cells, grid, x, y, false, test) {
                return true;
            }
        }
    }
    false
}

/// `ExtremeShapedRecipe.checkMatch`.
#[allow(clippy::too_many_arguments)]
fn check<S>(width: usize, height: usize, cells: &[Option<usize>], grid: &[Option<S>], x: usize, y: usize, mirrored: bool, test: &dyn Fn(usize, &S) -> bool) -> bool {
    for col in 0..SIDE {
        for row in 0..SIDE {
            let want = if col >= x && row >= y && col - x < width && row - y < height {
                let (i, j) = (col - x, row - y);
                if mirrored { cells[width - i - 1 + j * width] } else { cells[i + j * width] }
            } else {
                None
            };
            let have = grid.get(col + row * SIDE).and_then(Option::as_ref);
            match (want, have) {
                (None, None) => {}
                (Some(w), Some(h)) if test(w, h) => {}
                _ => return false,
            }
        }
    }
    true
}

/// `ExtremeShapelessRecipe.matches` / `ShapelessOreRecipe.matches`: each stack in the grid, row by row, takes the
/// first unused ingredient it fits (greedily, as Java does); every ingredient must be used.
pub fn shapeless_matches<S>(order: &[usize], grid: &[Option<S>], test: &dyn Fn(usize, &S) -> bool) -> bool {
    let mut left: Vec<usize> = order.to_vec();
    for stack in grid.iter().flatten() {
        match left.iter().position(|&i| test(i, stack)) {
            Some(p) => {
                left.remove(p);
            }
            None => return false,
        }
    }
    left.is_empty()
}

/// Whether `shape` matches the grid, its ingredients tested by `test(index, stack)`.
pub fn matches<S>(shape: &Shape, grid: &[Option<S>], test: &dyn Fn(usize, &S) -> bool) -> bool {
    match shape {
        Shape::Shaped { width, height, cells } => shaped_matches(*width, *height, cells, grid, test),
        Shape::Shapeless(order) => shapeless_matches(order, grid, test),
    }
}

/// `ExtremeCraftingManager.findMatchingRecipe`: the first recipe, in order, that matches.
pub fn find<'r, R, S>(recipes: &'r [R], grid: &[Option<S>], shape: impl Fn(&R) -> &Shape, test: impl Fn(&R, usize, &S) -> bool) -> Option<&'r R> {
    if grid.iter().all(Option::is_none) {
        return None;
    }
    recipes.iter().find(|r| matches(shape(r), grid, &|i, s| test(r, i, s)))
}

#[cfg(test)]
mod tests {
    use super::*;
    use mod_api::serde_json::{self, json};

    fn grid(cells: &[(usize, usize, &'static str)]) -> Vec<Option<&'static str>> {
        let mut g = vec![None; CELLS];
        for &(col, row, s) in cells {
            g[col + row * SIDE] = Some(s);
        }
        g
    }

    fn by_name(r: &RecipeData) -> impl Fn(usize, &&str) -> bool + '_ {
        move |i, s| r.ingredients[i].as_str() == Some(*s)
    }

    #[test]
    fn reads_a_shaped_recipe() {
        let r = parse(&json!({"type": "avaritia:extreme_shaped", "pattern": ["AB", " A"], "key": {"A": "a", "B": "b"}, "result": {"id": "x"}})).unwrap();
        let Shape::Shaped { width, height, cells } = &r.shape else { panic!() };
        assert_eq!((*width, *height), (2, 2));
        let names: Vec<_> = cells.iter().map(|c| c.map(|i| r.ingredients[i].as_str().unwrap())).collect();
        assert_eq!(names, [Some("a"), Some("b"), None, Some("a")]);
    }

    #[test]
    fn refuses_bad_patterns() {
        assert!(parse(&json!({"type": "avaritia:extreme_shaped", "pattern": ["AAAAAAAAAA"], "key": {"A": "a"}, "result": {}})).is_err());
        assert!(parse(&json!({"type": "avaritia:extreme_shaped", "pattern": ["AA", "A"], "key": {"A": "a"}, "result": {}})).is_err());
        assert!(parse(&json!({"type": "avaritia:extreme_shaped", "pattern": ["AC"], "key": {"A": "a"}, "result": {}})).is_err());
        assert!(parse(&json!({"type": "minecraft:crafting_shaped", "result": {}})).is_err());
    }

    #[test]
    fn shaped_matches_anywhere_and_mirrored() {
        let r = parse(&json!({"type": "avaritia:extreme_shaped", "pattern": ["AB"], "key": {"A": "a", "B": "b"}, "result": {}})).unwrap();
        let t = by_name(&r);
        assert!(matches(&r.shape, &grid(&[(0, 0, "a"), (1, 0, "b")]), &t));
        assert!(matches(&r.shape, &grid(&[(7, 8, "a"), (8, 8, "b")]), &t));
        // Mirrored: B A.
        assert!(matches(&r.shape, &grid(&[(3, 4, "b"), (4, 4, "a")]), &t));
        // An extra stack outside the pattern.
        assert!(!matches(&r.shape, &grid(&[(0, 0, "a"), (1, 0, "b"), (5, 5, "a")]), &t));
        // A gap.
        assert!(!matches(&r.shape, &grid(&[(0, 0, "a"), (2, 0, "b")]), &t));
    }

    #[test]
    fn a_full_9x9_pattern_matches_only_in_place() {
        let rows: Vec<String> = (0..9).map(|r| if r == 4 { "IIIINIIII".into() } else { "IIIIIIIII".into() }).collect();
        let r = parse(&json!({"type": "avaritia:extreme_shaped", "pattern": rows, "key": {"I": "i", "N": "n"}, "result": {}})).unwrap();
        let mut g = vec![Some("i"); CELLS];
        g[4 + 4 * 9] = Some("n");
        assert!(matches(&r.shape, &g, &by_name(&r)));
        g[0] = None;
        assert!(!matches(&r.shape, &g, &by_name(&r)));
    }

    #[test]
    fn shapeless_uses_each_ingredient_once() {
        let r = parse(&json!({"type": "avaritia:extreme_shapeless", "ingredients": [{"ingredient": "a"}, {"ingredient": "a"}, {"ingredient": "b"}], "result": {}})).unwrap();
        let t = by_name(&r);
        assert!(matches(&r.shape, &grid(&[(8, 8, "a"), (0, 0, "b"), (4, 2, "a")]), &t));
        assert!(!matches(&r.shape, &grid(&[(0, 0, "a"), (1, 0, "b")]), &t));
        assert!(!matches(&r.shape, &grid(&[(0, 0, "a"), (1, 0, "b"), (2, 0, "a"), (3, 0, "a")]), &t));
    }

    #[test]
    fn optional_catalyst_entries_follow_their_tags() {
        let r = parse(&json!({"type": "avaritia:extreme_shapeless", "ingredients": [
            {"ingredient": "a"},
            {"ingredient": "tin", "only_if_tag_has_members": "c:storage_blocks/tin"},
            {"ingredient": "copper", "only_if_tag_has_members": "c:storage_blocks/copper"}], "result": {}})).unwrap();
        let r = r.keep_entries(|tag| tag == "c:storage_blocks/copper");
        let t = by_name(&r);
        assert!(matches(&r.shape, &grid(&[(0, 0, "a"), (1, 0, "copper")]), &t));
        assert!(!matches(&r.shape, &grid(&[(0, 0, "a"), (1, 0, "copper"), (2, 0, "tin")]), &t));
    }

    #[test]
    fn find_takes_the_first_match_and_nothing_for_an_empty_grid() {
        let a = parse(&json!({"type": "avaritia:extreme_shapeless", "ingredients": ["a"], "result": {"id": "first"}})).unwrap();
        let b = parse(&json!({"type": "avaritia:extreme_shaped", "pattern": ["A"], "key": {"A": "a"}, "result": {"id": "second"}})).unwrap();
        let recipes = [a, b];
        let g = grid(&[(2, 2, "a")]);
        let hit = find(&recipes, &g, |r| &r.shape, |r, i, s| r.ingredients[i].as_str() == Some(*s)).unwrap();
        assert_eq!(hit.result["id"], "first");
        let empty: Vec<Option<&str>> = vec![None; CELLS];
        assert!(find(&recipes, &empty, |r| &r.shape, |r, i, s| r.ingredients[i].as_str() == Some(*s)).is_none());
    }

    /// Every extreme recipe the generator writes reads, fits 9x9, and its own pattern matches itself.
    #[test]
    fn the_shipped_recipes_read_and_match_themselves() {
        let dir = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("data/avaritia/recipe/extreme");
        let mut n = 0;
        for entry in std::fs::read_dir(&dir).expect("data/avaritia/recipe/extreme (run tools/make_content.py)") {
            let path = entry.unwrap().path();
            let json: Value = serde_json::from_str(&std::fs::read_to_string(&path).unwrap()).unwrap();
            let r = parse(&json).unwrap_or_else(|e| panic!("{}: {}", path.display(), e.0)).keep_entries(|_| true);
            // Lay the recipe in the grid, its ingredients by index.
            let mut g: Vec<Option<usize>> = vec![None; CELLS];
            match &r.shape {
                Shape::Shaped { width, cells, .. } => {
                    for (k, c) in cells.iter().enumerate() {
                        g[k % width + (k / width) * SIDE] = *c;
                    }
                }
                Shape::Shapeless(order) => {
                    for (k, i) in order.iter().enumerate() {
                        g[k] = Some(*i);
                    }
                }
            }
            assert!(matches(&r.shape, &g, &|i, s| i == *s), "{} does not match its own layout", path.display());
            n += 1;
        }
        assert!(n >= 18, "only {n} extreme recipes");
    }
}
