//! Avaritia (SpitefulFox; GT: New Horizons' 1.7.10 fork, 1.100, MIT) for Sunrise's mod API.
//!
//! alpha.1: the content and the crafting core. Every block and item is data (`tools/make_content.py` writes
//! `data/` and `assets/` from `orig/`); the Rust here is what the Java classes did beyond that:
//!
//! - `crafting.rs`: `ExtremeCraftingManager` and its recipe classes, the 9x9 matching (pure; `cargo test`);
//! - `dire.rs`: `BlockDireCrafting` / `TileEntityDireCrafting` / `ContainerExtremeCrafting`, the Dire Crafting Table;
//! - `screen.rs`: `GUIExtremeCrafting`;
//! - `machines.rs`: the machine blocks' facing and their menus opening;
//! - `collector.rs`: `TileEntityNeutron`, the Neutron Collector;
//! - `compressor.rs`: `TileEntityCompressor` and `CompressorManager`, the Neutronium Compressor;
//! - `cluster.rs`: `ItemMatterCluster`'s contents and the merge on pickup; `opener.rs`: the cluster opener;
//! - `machine_screens.rs`: `GUINeutron`, `GUICompressor` and the opener's panel;
//! - `items.rs`: the resources' tooltips;
//! - `config.rs`: `Config`, as `config/avaritia.toml`.
//!
//! Recipe types: `avaritia:extreme_crafting` (serializers `avaritia:extreme_shaped`, `avaritia:extreme_shapeless`)
//! and `avaritia:compressor` (serializer `avaritia:compressor`, used by the Neutronium Compressor).

mod cluster;
mod collector;
mod compressor;
mod config;
mod crafting;
mod dire;
mod items;
mod machine_screens;
mod machines;
mod opener;
mod screen;

use mod_api::*;
use std::path::PathBuf;
use std::sync::Arc;

#[derive(Default)]
struct Mod;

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

/// The machines' block entities.
pub(crate) struct Collector;
pub(crate) struct Compressor;
pub(crate) struct Opener;

#[mod_api::sunrise_mod]
impl Hooks for Mod {
    fn register(&self, r: &mut dyn Registrar, cx: &RegistrationContext) {
        let dir = cx.instance_dir().and_then(|d| d.to_path_buf()).unwrap_or_else(|| PathBuf::from("."));
        let _ = config::load_at(&dir);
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
        let kind = r.block_entity_type("neutron_collector").blocks(&[collector::BLOCK]).build();
        r.block_entity_part(&kind, Collector).expect("avaritia:neutron_collector is a native block entity type");
        let kind = r.block_entity_type("neutronium_compressor").blocks(&[compressor::BLOCK]).build();
        r.block_entity_part(&kind, Compressor).expect("avaritia:neutronium_compressor is a native block entity type");
        let kind = r.block_entity_type("cluster_opener").blocks(&[opener::BLOCK]).build();
        r.block_entity_part(&kind, Opener).expect("avaritia:cluster_opener is a native block entity type");
        for (block, container) in [
            (collector::BLOCK, collector::container()),
            (compressor::BLOCK, compressor::container()),
            (opener::BLOCK, opener::container()),
        ] {
            let key = r.block_key(block);
            r.block_container(&key, container);
        }
        r.menu_part(opener::MENU, Opener);
        for menu in [collector::MENU, compressor::MENU, opener::MENU] {
            let _ = r.register_menu_screen(menu, Arc::new(machine_screens::create));
        }
        let _ = opener::CLUSTER.set(r.item_key(cluster::ITEM));
    }

    fn item_picked_up(&self, host: &mut dyn ServerHost, event: &mut ItemPickedUpEvent<'_>) {
        cluster::on_pickup(host, event);
    }

    fn item_tooltip(&self, host: &dyn ClientHost, event: &mut ItemTooltipEvent<'_>) {
        items::tooltip(host, event);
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

    fn menu_quick_move(&self, event: &mut MenuQuickMoveEvent<'_>) -> Flow {
        dire::quick_move(event)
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

    /// `onBlockActivated`: the machine's menu opens.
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
impl BlockPart for Collector {}

#[mod_api::sunrise_part]
impl BlockEntityPart for Collector {
    fn block_entity(&self, _level: LevelSide<'_>, _event: &mut BlockEntityEvent<'_>) -> Option<Compound> {
        Some(Compound::new())
    }

    fn block_entity_tick(&self, event: &mut BlockEntityTickEvent<'_>) {
        collector::tick(event);
    }
}

#[mod_api::sunrise_part]
impl BlockPart for Compressor {}

#[mod_api::sunrise_part]
impl BlockEntityPart for Compressor {
    fn block_entity(&self, _level: LevelSide<'_>, _event: &mut BlockEntityEvent<'_>) -> Option<Compound> {
        Some(Compound::new())
    }

    fn block_entity_tick(&self, event: &mut BlockEntityTickEvent<'_>) {
        compressor::tick(event);
    }

    fn block_entity_update_tag(&self, event: &mut BlockEntityUpdateTagEvent<'_>) -> Option<Compound> {
        compressor::update_tag(event)
    }

    fn can_place_item(&self, event: &mut CanPlaceItemEvent<'_>) -> Option<bool> {
        compressor::can_place(event)
    }
}

#[mod_api::sunrise_part]
impl BlockPart for Opener {}

#[mod_api::sunrise_part]
impl BlockEntityPart for Opener {
    fn block_entity(&self, _level: LevelSide<'_>, _event: &mut BlockEntityEvent<'_>) -> Option<Compound> {
        Some(Compound::new())
    }

    fn block_entity_tick(&self, event: &mut BlockEntityTickEvent<'_>) {
        opener::tick(event);
    }

    fn can_place_item(&self, event: &mut CanPlaceItemEvent<'_>) -> Option<bool> {
        opener::can_place(event)
    }
}

#[mod_api::sunrise_part]
impl MenuPart for Opener {
    fn menu_slot_rules(&self, _host: &dyn Host, event: &mut MenuSlotRulesEvent<'_>) {
        opener::slot_rules(event);
    }
}
