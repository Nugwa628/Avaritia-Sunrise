//! Avaritia (SpitefulFox; GT: New Horizons' 1.7.10 fork, 1.100, MIT) for Sunrise's mod API.
//!
//! - `crafting.rs`: `ExtremeCraftingManager` and its recipe classes, the 9x9 matching (pure; `cargo test`);
//! - `dire.rs`: `BlockDireCrafting` / `TileEntityDireCrafting` / `ContainerExtremeCrafting`, the Dire Crafting Table;
//! - `screen.rs`: `GUIExtremeCrafting`;
//! - `machines.rs`: the machine blocks' facing (their work comes with alpha.2);
//! - `items.rs`: resource, Clay Singularity, and Infinity Boots tooltips;
//! - `text.rs`: `LudicrousText` (animated rainbow / SANIC text) and COSMIC red item names;
//! - `render/`: alpha.4 rendering (`universium` world pipeline, halo + pulse special item renderer,
//!   posed Infinity armour + wings entity layer);
//! - `config.rs`: `Config`, as `config/avaritia.toml`.
//!
//! Recipe types: `avaritia:extreme_crafting` (serializers `avaritia:extreme_shaped`, `avaritia:extreme_shapeless`)
//! and `avaritia:compressor` (serializer `avaritia:compressor`, used by the Neutronium Compressor in alpha.2).

mod config;
mod crafting;
mod dire;
mod items;
mod machines;
mod render;
mod screen;
mod text;

use mod_api::*;
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;

#[derive(Default)]
struct Mod {
    universium: render::universium::UniversiumState,
    fast_boots: AtomicBool,
}

/// `{"type": "avaritia:config", "option": "endStone", "value": true}`: the recipe loads only while the option has
/// that value (the Java mod registered the recipe, or its other form, from `Config`).
struct ConfigCondition(PathBuf);

impl LoadCondition for ConfigCondition {
    fn test(&self, args: &mod_api::serde_json::Value) -> Result<bool, ConditionError> {
        let cfg = config::load_at(&self.0);
        let option = args.get("option").and_then(|v| v.as_str()).ok_or_else(|| ConditionError::new("avaritia:config needs `option`"))?;
        let value = args.get("value").and_then(|v| v.as_bool()).ok_or_else(|| ConditionError::new("avaritia:config needs a true/false `value`"))?;
        let now = cfg.option(option).ok_or_else(|| ConditionError::new(format!("avaritia:config has no option `{option}`")))?;
        Ok(now == value)
    }
}

/// The Dire Crafting Table: block, block entity and menu.
pub(crate) struct DireTable;

/// The machines' blocks.
pub(crate) struct Machine;

#[mod_api::sunrise_mod]
impl Hooks for Mod {
    fn register(&self, r: &mut dyn Registrar, cx: &RegistrationContext) {
        let dir = cx.instance_dir().and_then(|d| d.to_path_buf()).unwrap_or_else(|| PathBuf::from("."));
        let cfg = config::load_at(&dir);
        render::halo::set_flashy_animations(cfg.flashy_animations);
        self.fast_boots.store(cfg.fast, Ordering::Relaxed);
        r.register_load_condition("avaritia:config", ConfigCondition(dir));

        // ExtremeCraftingManager's recipes and CompressorManager's: Avaritia's own types, read by this mod.
        r.register_recipe_type(dire::RECIPE_TYPE);
        r.register_raw_recipe_serializer("avaritia:extreme_shaped", dire::RECIPE_TYPE);
        r.register_raw_recipe_serializer("avaritia:extreme_shapeless", dire::RECIPE_TYPE);
        r.register_recipe_type("avaritia:compressor");
        r.register_raw_recipe_serializer("avaritia:compressor", "avaritia:compressor");

        let kind = r.block_entity_type("dire_crafting").blocks(&[dire::BLOCK]).build();
        r.block_entity_part(&kind, DireTable).expect("avaritia:dire_crafting is a native block entity type");
        let block = r.block_key(dire::BLOCK);
        r.block_container(&block, dire::container());
        r.menu_part(dire::MENU, DireTable);
        let _ = r.register_menu_screen(dire::MENU, Arc::new(screen::create));

        for id in machines::MACHINES {
            let key = r.block_key(id);
            r.block_part(key, Machine);
        }

        // COSMIC rarity items get EnumChatFormatting.RED names (LudicrousItems.cosmic).
        for &(id, lang_key) in &text::COSMIC_ITEMS {
            let key = r.item_key(id);
            r.item_part(key, text::CosmicItemName(lang_key));
        }
    }

    fn item_tooltip(&self, host: &dyn ClientHost, event: &mut ItemTooltipEvent<'_>) {
        items::tooltip(host, event, self.fast_boots.load(Ordering::Relaxed));
    }

    fn register_render_pipelines(&self, _cx: &RegistrationContext, event: &mut RegisterRenderPipelinesEvent<'_>) {
        self.universium.register_pipeline(event);
    }

    fn register_special_model_renderer(&self, _cx: &RegistrationContext, event: &mut RegisterSpecialModelRendererEvent<'_>) {
        render::halo::register(event);
    }

    fn register_layer_definitions(&self, _cx: &RegistrationContext, event: &mut RegisterLayerDefinitionsEvent<'_>) {
        render::armor::register_layer_definitions(event);
    }

    fn register_render_state_modifiers(&self, _cx: &RegistrationContext, event: &mut RegisterRenderStateModifiersEvent<'_>) {
        render::armor::register_state_modifiers(event);
    }

    fn register_entity_layers(&self, _cx: &RegistrationContext, event: &mut RegisterEntityLayersEvent<'_>) {
        render::armor::register_entity_layers(event);
    }

    fn client_setup(&self, context: &mut dyn ClientSetupContext, _event: &mut ClientSetupEvent) {
        self.universium.resolve(context.render_assets());
    }

    fn client_resources_reloaded(&self, context: &dyn ClientReloadHost, _event: &mut ClientResourcesReloadedEvent) {
        self.universium.resolve(context.render_assets());
    }

    fn submit_custom_geometry(&self, host: &dyn ClientHost, event: &mut SubmitCustomGeometryEvent<'_>) {
        self.universium.submit_world_drops(host, event);
    }
}

#[mod_api::sunrise_part]
impl BlockPart for DireTable {
    fn use_without_item(&self, side: HostSide<'_>, event: &mut UseWithoutItemEvent<'_>) -> Option<InteractionResult> {
        match side {
            HostSide::Server(host) => dire::open(host, event.click),
            HostSide::Client(_) => Some(InteractionResult::Success),
        }
    }

    fn use_item_on(&self, side: HostSide<'_>, event: &mut UseItemOnEvent<'_>) -> Option<InteractionResult> {
        match side {
            HostSide::Server(host) => dire::open(host, event.click),
            HostSide::Client(_) => Some(InteractionResult::Success),
        }
    }
}

#[mod_api::sunrise_part]
impl BlockEntityPart for DireTable {
    fn block_entity(&self, _level: LevelSide<'_>, _event: &mut BlockEntityEvent<'_>) -> Option<Compound> {
        Some(Compound::new())
    }

    fn pre_remove_side_effects(&self, _level: &mut dyn LevelRandomHost, event: &mut PreRemoveSideEffectsEvent<'_>) {
        dire::before_removal(event);
    }
}

#[mod_api::sunrise_part]
impl MenuPart for DireTable {
    fn menu_slot_changed(&self, host: &mut dyn ServerHost, event: &mut MenuSlotChangedEvent<'_>) {
        dire::slots_changed(host, event);
    }

    fn menu_slot_take(&self, event: &mut MenuSlotTakeEvent<'_>) {
        dire::result_taken(event);
    }
}

#[mod_api::sunrise_part]
impl BlockPart for Machine {
    fn state_for_placement(&self, level: LevelSide<'_>, event: &mut StateForPlacementEvent<'_>) -> Option<Option<BlockState>> {
        machines::state_for_placement(level, event)
    }
}
