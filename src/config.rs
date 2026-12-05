//! `Config.configurate`: the Java mod's options that matter on Sunrise, in `config/avaritia.toml` (the Java
//! `Avaritia.cfg` keys, in camelCase). Read once; a missing file is written with the defaults. The compat
//! section's switches belong to modules this port leaves out.
//!
//! alpha.1 reads the recipe options (`endStone`, and the material switches the compressor recipes and the
//! Infinity Catalyst follow); the others are kept for the alphas that use them.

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
    pub fast: bool,
    pub step_up: bool,
    pub flashy_animations: bool,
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
            fast: true,
            step_up: true,
            flashy_animations: true,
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
# The Neutron Collector and Compressor run fast.
fast = true
# The Infinity Boots' step assist.
stepUp = true
# Flashy item animations.
flashyAnimations = true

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

/// `key = true|false` lines; anything else (sections, comments, unknown keys) is left alone.
pub(crate) fn parse(text: &str) -> Config {
    let mut c = Config::default();
    for line in text.lines() {
        let line = line.split('#').next().unwrap_or("").trim();
        let Some((k, v)) = line.split_once('=') else { continue };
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
        let c = parse("[general]\nendStone = false # no end stone\nnope = false\ncopper=false\nfast = maybe\n");
        assert!(!c.end_stone);
        assert!(!c.copper);
        assert!(c.fast);
        assert_eq!(c.option("endStone"), Some(false));
        assert_eq!(c.option("nope"), None);
        assert!(!material_enabled(&c, "c:storage_blocks/copper"));
        assert!(material_enabled(&c, "c:storage_blocks/tin"));
        assert!(material_enabled(&c, "c:ingots/tartarite"));
    }
}
