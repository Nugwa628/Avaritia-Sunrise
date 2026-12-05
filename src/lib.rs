//! Avaritia (SpitefulFox; GT: New Horizons' 1.7.10 fork, 1.100, MIT) for Sunrise's mod API.
//!
//! alpha.1: the content and the crafting core. Every block and item is data (`tools/make_content.py` writes
//! `data/` and `assets/` from `orig/`); the Rust here is what the Java classes did beyond that:
//!
//! - `crafting.rs`: `ExtremeCraftingManager` and its recipe classes, the 9x9 matching (pure; `cargo test`);
//! - `dire.rs`: `BlockDireCrafting` / `TileEntityDireCrafting` / `ContainerExtremeCrafting`, the Dire Crafting Table;
//! - `screen.rs`: `GUIExtremeCrafting`;
//! - `machines.rs`: the machine blocks' facing (their work comes with alpha.2);
//! - `items.rs`: the resources' tooltips;
//! - `config.rs`: `Config`, as `config/avaritia.toml`.
//!
//! Recipe types: `avaritia:extreme_crafting` (serializers `avaritia:extreme_shaped`, `avaritia:extreme_shapeless`)
//! and `avaritia:compressor` (serializer `avaritia:compressor`, used by the Neutronium Compressor in alpha.2).

mod config;
mod crafting;
mod dire;
mod gaping_void;
pub mod heaven;
mod immortal;
mod items;
mod machines;
mod screen;

use mod_api::*;
use std::path::PathBuf;
use std::sync::{Arc, Mutex};

#[derive(Default)]
struct Mod {
    void_renderer: Mutex<Option<AttachmentKey<i32>>>,
    portal: Mutex<Option<ParticleOptions>>,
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
        let _ = config::load_at(&dir);
        r.register_load_condition("avaritia:config", ConfigCondition(dir));
        *self.void_renderer.lock().unwrap() = Some(gaping_void::register(r));
        *self.portal.lock().unwrap() = Some(ParticleOptions::simple(r.particle_key("minecraft:portal")));
        r.item_part_tag("avaritia:immortal_items", immortal::Immortal);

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
    }

    fn item_tooltip(&self, host: &dyn ClientHost, event: &mut ItemTooltipEvent<'_>) {
        items::tooltip(host, event);
    }

    fn projectile_impact(&self, host: &mut dyn ServerHost, event: &mut ProjectileImpactEvent<'_>) -> Flow {
        if event.kind == gaping_void::PEARL {
            let portal = self.portal.lock().unwrap().clone();
            if let Some(portal) = portal {
                gaping_void::impact(host, event, &portal);
            }
        }
        Flow::Continue
    }

    fn explosion_detonate(&self, host: &mut dyn ServerHost, event: &mut ExplosionDetonateEvent<'_>) {
        gaping_void::filter_collapse(host, event);
    }

    fn entity_tick_post(&self, side: HostSide<'_>, event: &mut EntityTickPostEvent<'_>) {
        if let HostSide::Server(host) = side {
            heaven::tick(host, event);
        }
    }

    fn register_entity_renderers(&self, _: &RegistrationContext, event: &mut RegisterEntityRenderersEvent<'_>) {
        let age = self.void_renderer.lock().unwrap().clone();
        if let Some(age) = age {
            event.renderers.register(gaping_void::VOID.into(), Arc::new(gaping_void::Renderer(age)));
        }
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
