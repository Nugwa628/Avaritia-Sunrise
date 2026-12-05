//! The first resident tick gives Java's immortal drops unlimited lifetime.

use mod_api::*;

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
