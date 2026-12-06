//! `Config.configurate`: the Java mod's options that matter on Sunrise, in `config/avaritia.toml` (the Java
//! `Avaritia.cfg` keys, in camelCase). Read once; a missing file is written with the defaults. The compat
//! section's switches belong to modules this port leaves out.
//!
//! alpha.1 reads the recipe options (`endStone`, and the material switches the compressor recipes and the
//! Infinity Catalyst follow); alpha.2 the compressor's cost balance (`costModifier`, `costMultiplier`); the others
//! are kept for the alphas that use them.

use std::path::Path;
use std::sync::OnceLock;

#[derive(Clone, Debug, PartialEq)]
pub(crate) struct Config {
    /// `craftingOnly`: only the crafting tables and their recipes. The port registers everything (registries
    /// can't depend on a config file); with this on, the other recipes are not loaded.
    pub crafting_only: bool,
    /// `endStone`: end stone in the Endest Pearl recipe.
    pub end_stone: bool,
    pub bedrock_breaker: bool,
    pub boring_food: bool,
    pub endest_griefing: bool,
    pub endest_tile_griefing: bool,
    /// `Fractured Ores` (off by default, as in Java).
    pub fractured: bool,
    pub fast: bool,
    pub step_up: bool,
    pub flashy_animations: bool,
    /// `Cost Modifier` (`balance!`): added to every compressor recipe's count before the multiplier.
    pub cost_modifier: i32,
    /// `Cost Multiplier` (`balance!`): added to the compressor's cost multiplier.
    pub cost_multiplier: i32,
    /// The materials' singularities (`copper` ... `enderium`).
    pub copper: bool,
    pub tin: bool,
    pub silver: bool,
    pub lead: bool,
    pub steel: bool,
    pub nickel: bool,
    pub enderium: bool,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            crafting_only: false,
            end_stone: true,
            bedrock_breaker: true,
            boring_food: false,
            endest_griefing: true,
            endest_tile_griefing: true,
            fractured: false,
            fast: true,
            step_up: true,
            flashy_animations: true,
            cost_modifier: 0,
            cost_multiplier: 0,
            copper: true,
            tin: true,
            silver: true,
            lead: true,
            steel: true,
            nickel: true,
            enderium: true,
        }
    }
}

const FILE: &str = "avaritia.toml";

pub(crate) const DEFAULT: &str = "\
# Avaritia's options, as the Java mod's Avaritia.cfg.
[general]
# Only the compressed crafting tables and the Dire Crafting Table's own recipes.
craftingOnly = false
# End stone in the Endest Pearl recipe.
endStone = true
# The World Breaker can break bedrock.
bedrockBreaker = true
# Plain Ultimate Stew and Cosmic Meatballs recipes.
boringFood = false
# The Gaping Void breaks blocks.
endestGriefing = true
# The Gaping Void breaks blocks with block entities.
endestTileGriefing = true
# World Breaker turns self-dropping ores into Fractured Ores (off by default, as in Java).
fractured = false
# The Infinity Boots' speed boost.
fast = true
# The Infinity Boots' step assist.
stepUp = true
# Flashy item animations.
flashyAnimations = true

[balance]
# Added to each Neutronium Compressor recipe's count (never below 0).
costModifier = 0
# Added to the compressor's cost multiplier of 1 (never below 0; a cost of 0 counts as 1).
costMultiplier = 0

[materials]
copper = true
tin = true
silver = true
lead = true
steel = true
nickel = true
enderium = true
";

static CONFIG: OnceLock<Config> = OnceLock::new();

/// The options from `dir/config/avaritia.toml`, read once (load conditions run before any host exists). A missing
/// file is written with the defaults.
pub(crate) fn load_at(dir: &Path) -> &'static Config {
    CONFIG.get_or_init(|| {
        let path = dir.join("config").join(FILE);
        match std::fs::read_to_string(&path) {
            Ok(text) => parse(&text),
            Err(_) => {
                let _ = std::fs::create_dir_all(dir.join("config"));
                let _ = std::fs::write(&path, DEFAULT);
                Config::default()
            }
        }
    })
}

/// The options once read, else the defaults.
pub(crate) fn current() -> Config {
    CONFIG.get().cloned().unwrap_or_default()
}

/// Grinder adds a material's singularity (or block) to the Infinity Catalyst only with its switch on
/// (`Config.copper && !getOres("blockCopper").isEmpty()`): the switch for a `c:storage_blocks/<material>` tag.
pub(crate) fn material_enabled(cfg: &Config, tag: &str) -> bool {
    tag.strip_prefix("c:storage_blocks/").and_then(|m| cfg.option(m)).unwrap_or(true)
}

/// `key = true|false` and `key = <integer>` lines; anything else (sections, comments, unknown keys) is left alone.
pub(crate) fn parse(text: &str) -> Config {
    let mut c = Config::default();
    for line in text.lines() {
        let line = line.split('#').next().unwrap_or("").trim();
        let Some((k, v)) = line.split_once('=') else { continue };
        if let Some(field) = c.number_mut(k.trim()) {
            if let Ok(n) = v.trim().parse() {
                *field = n;
            }
            continue;
        }
        let v = match v.trim() {
            "true" => true,
            "false" => false,
            _ => continue,
        };
        if let Some(field) = c.option_mut(k.trim()) {
            *field = v;
        }
    }
    c
}

impl Config {
    fn number_mut(&mut self, name: &str) -> Option<&mut i32> {
        Some(match name {
            "costModifier" => &mut self.cost_modifier,
            "costMultiplier" => &mut self.cost_multiplier,
            _ => return None,
        })
    }

    /// `Gregorizer.balanceCost`: `(cost + modifier) * multiplier`, with `Gregorizer.balance`'s
    /// `max(modifier + Config.modifier, 0)` and `max(multiplier + Config.multiplier, 0)`. The multiplier starts at
    /// SpitefulFox's 1, not GTNH's 0: GTNH zeroed it because its pack never uses these recipes (`isDreamCraftLoaded`
    /// drops them), and a 0 would make every singularity free. A cost below 1 counts as 1 for the same reason.
    pub(crate) fn compressor_cost(&self, cost: i32) -> i32 {
        let modifier = self.cost_modifier.max(0);
        let multiplier = (1 + self.cost_multiplier).max(0);
        cost.saturating_add(modifier).saturating_mul(multiplier).max(1)
    }

    /// An option by its Java name.
    pub(crate) fn option(&self, name: &str) -> Option<bool> {
        let mut c = self.clone();
        c.option_mut(name).map(|v| *v)
    }

    fn option_mut(&mut self, name: &str) -> Option<&mut bool> {
        Some(match name {
            "craftingOnly" => &mut self.crafting_only,
            "endStone" => &mut self.end_stone,
            "bedrockBreaker" => &mut self.bedrock_breaker,
            "boringFood" => &mut self.boring_food,
            "endestGriefing" => &mut self.endest_griefing,
            "endestTileGriefing" => &mut self.endest_tile_griefing,
            "fractured" => &mut self.fractured,
            "fast" => &mut self.fast,
            "stepUp" => &mut self.step_up,
            "flashyAnimations" => &mut self.flashy_animations,
            "copper" => &mut self.copper,
            "tin" => &mut self.tin,
            "silver" => &mut self.silver,
            "lead" => &mut self.lead,
            "steel" => &mut self.steel,
            "nickel" => &mut self.nickel,
            "enderium" => &mut self.enderium,
            _ => return None,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_default_file_reads_as_the_defaults() {
        assert_eq!(parse(DEFAULT), Config::default());
    }

    #[test]
    fn reads_overrides_and_ignores_the_rest() {
        let c = parse("[general]\nendStone = false # no end stone\nfractured = true\nnope = false\ncopper=false\nfast = maybe\n");
        assert!(!c.end_stone);
        assert!(c.fractured);
        assert!(!Config::default().fractured);
        assert_eq!(c.option("fractured"), Some(true));
        assert!(!c.copper);
        assert!(c.fast);
        assert_eq!(c.option("endStone"), Some(false));
        assert_eq!(c.option("nope"), None);
        assert!(!material_enabled(&c, "c:storage_blocks/copper"));
        assert!(material_enabled(&c, "c:storage_blocks/tin"));
        assert!(material_enabled(&c, "c:ingots/tartarite"));
    }

    #[test]
    fn compressor_costs_follow_the_balance_options() {
        let c = Config::default();
        assert_eq!(c.compressor_cost(7296), 7296);
        let c = parse("costModifier = 4\ncostMultiplier = 1\n");
        assert_eq!((c.cost_modifier, c.cost_multiplier), (4, 1));
        assert_eq!(c.compressor_cost(608), (608 + 4) * 2);
        // Negative modifiers are floored at 0, a zero multiplier still costs 1.
        let c = parse("costModifier = -50\ncostMultiplier = -1\n");
        assert_eq!(c.compressor_cost(608), 1);
        let c = parse("costMultiplier = -5\n");
        assert_eq!(c.compressor_cost(1215), 1);
    }
}
