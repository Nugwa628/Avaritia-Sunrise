//! Unlimited lifetime and the damage policy of Java's EntityImmortalItem.

use mod_api::*;
use std::collections::HashSet;
use std::sync::{Mutex, OnceLock};

pub(crate) const ITEM: &str = "minecraft:item";
const IMMORTAL_TAG: &str = "avaritia:immortal_items";

#[derive(Default)]
pub(crate) struct ImmortalDrops {
    tag: OnceLock<TagKey<ItemKey>>,
    // The damage hook only receives the entity ID. Sunrise allocates IDs from one
    // counter across the server's levels and does not reuse them within a session.
    protected: Mutex<HashSet<u32>>,
}

impl ImmortalDrops {
    pub(crate) fn register(&self, registrar: &mut dyn Registrar) {
        let _ = self.tag.set(registrar.tag_key(IMMORTAL_TAG).typed());
        registrar.item_part_tag(IMMORTAL_TAG, Immortal);
    }

    pub(crate) fn refresh(&self, host: &dyn ServerHost, entity: EntityRef) {
        let (Some(tag), Some(item)) = (self.tag.get(), host.item_entity(entity)) else { return };
        let Some(Some(protect)) = item.with_stack(host, |stack| stack.item().is_in_tag(host.tags(), *tag)) else { return };
        if protect {
            self.protected.lock().unwrap().insert(entity.id());
        } else {
            self.leave(entity.id());
        }
    }

    pub(crate) fn leave(&self, entity: u32) {
        self.protected.lock().unwrap().remove(&entity);
    }

    pub(crate) fn clear(&self) {
        self.protected.lock().unwrap().clear();
    }

    pub(crate) fn blocks_damage(&self, entity: u32, damage_type: &str) -> bool {
        damage_type != "minecraft:out_of_world" && self.protected.lock().unwrap().contains(&entity)
    }
}


pub(crate) struct Immortal;

#[mod_api::sunrise_part]
impl ItemPart for Immortal {
    fn on_entity_item_update(&self, event: &mut OnEntityItemUpdateEvent<'_>) -> Flow {
        let first_update = event
            .subject
            .with_view(|view| (view.age() != ItemDrop::UNLIMITED_LIFETIME).then(|| view.entity()));
        if let Some(Some(entity)) = first_update {
            // The item NBT loader keeps the live row and restores only the designated age.
            let age = Tag::Short(ItemDrop::UNLIMITED_LIFETIME as i16);
            entity.merge_nbt(event.subject.host(), Compound::from([("Age".into(), age)]));
        }
        Flow::Continue
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_tracked_drops_block_non_void_damage() {
        let drops = ImmortalDrops::default();
        drops.protected.lock().unwrap().insert(12);
        for source in ["minecraft:explosion", "minecraft:cactus", "minecraft:generic_kill", "example:custom"] {
            assert!(drops.blocks_damage(12, source));
            assert!(!drops.blocks_damage(13, source));
        }
        assert!(!drops.blocks_damage(12, "minecraft:out_of_world"));
        drops.leave(12);
        assert!(!drops.blocks_damage(12, "minecraft:explosion"));
    }
}
