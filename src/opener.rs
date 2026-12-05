//! `BlockMatterClusterOpener` and `TileMatterClusterOpener`: the Matter Cluster Decompressor.
//!
//! - Slot 0 takes one Matter Cluster, from any side; slot 1 holds what comes out of it, taken from any side (Java
//!   offers it through GTNHLib's `ItemSource`, which on 26.3 is the block's `ITEMS` capability, hoppers included).
//! - Each tick with slot 1 empty, the cluster's first kind that still exists comes out (`cluster::take_first`), at
//!   most a stack (by that stack's own limit) at a time; a used-up cluster goes. Kinds whose item no longer exists
//!   are dropped, as Java's `getClusterData` skips them.
//! - The fluid side (AE2 Fluid Crafting's fluid drops) has no 26.3 counterpart and is left out.
//! - Breaking it drops both slots (Java wraps the output back into a cluster because it could be oversized; here
//!   it never is).

use crate::cluster::{self, Contents};
use mod_api::*;
use std::sync::OnceLock;

pub(crate) const BLOCK: &str = "avaritia:cluster_opener";
pub(crate) const MENU: &str = "avaritia:cluster_opener";
pub(crate) const INPUT: usize = 0;
pub(crate) const OUTPUT: usize = 1;

/// The Matter Cluster's key, for `can_place_item` (which has no Host).
pub(crate) static CLUSTER: OnceLock<ItemKey> = OnceLock::new();

pub(crate) fn container() -> ModContainer {
    ModContainer {
        slots: 2,
        faces: std::array::from_fn(|_| vec![INPUT, OUTPUT]),
        inputs: vec![INPUT],
        outputs: vec![OUTPUT],
        // `getInventoryStackLimit` 1: one cluster at a time.
        insert_rules: vec![ModContainerInsertRule::OnlyWhenEmpty],
        menu: Some(MENU.to_owned()),
    }
}

/// `isItemValidForSlot(0, ...)`: only Matter Clusters go in.
pub(crate) fn can_place(event: &mut CanPlaceItemEvent<'_>) -> Option<bool> {
    if event.slot != INPUT {
        return Some(false);
    }
    Some(CLUSTER.get().is_some_and(|k| event.stack.item() == *k) && event.entity.items.get(INPUT).is_none_or(Option::is_none))
}

/// The menu's cluster slot takes only Matter Clusters, one at a time (ModularUI's slot asks
/// `isItemValidForSlot`; `getInventoryStackLimit` is 1).
pub(crate) fn slot_rules(event: &mut MenuSlotRulesEvent<'_>) {
    if event.menu == MENU && event.container == MenuContainer::Main && event.slot == INPUT {
        event.may_place &= CLUSTER.get().is_some_and(|k| event.stack.item() == *k);
        event.max_stack = event.max_stack.min(1);
    }
}

/// `updateEntity`. The cluster's remainder and the output are written in one transaction: if either slot refuses
/// its stack, neither changes.
pub(crate) fn tick(event: &mut BlockEntityTickEvent<'_>) {
    let Some((input, output_empty, handle)) = event
        .subject
        .with_view(|view| (view.item_slot(INPUT as u32).and_then(|s| s.to_owned()), view.item_slot(OUTPUT as u32).is_none(), view.handle()))
    else {
        return;
    };
    let Some(input) = input else { return };
    if !output_empty {
        return;
    }
    let mut contents = Contents::read(cluster::custom_data(&input).as_ref());
    let host = event.subject.host();
    let limit_of = |kind: &Compound| {
        let stack = ItemStack::from_nbt(&*host, kind)?;
        Some(cluster::stack_limit(&*host, &stack) as i32)
    };
    let Some((kind, n)) = cluster::take_first(&mut contents, limit_of) else { return };
    let mut out = kind.clone();
    out.insert("count".into(), Tag::Int(n));
    let Some(out) = ItemStack::from_nbt(&*host, &out) else { return };
    let rest = if contents.entries.is_empty() {
        None
    } else {
        let Some(rest) = cluster::with_contents(&input, &contents) else { return };
        Some(rest)
    };
    let done = event.subject.transaction(|scope, _| -> Result<(), ()> {
        scope
            .with_view(|mut view| -> Result<(), ()> {
                view.set_item_slot(OUTPUT as u32, Some(out)).map_err(|_| ())?;
                view.set_item_slot(INPUT as u32, rest).map_err(|_| ())?;
                Ok(())
            })
            .ok_or(())?
    });
    if done.is_ok() {
        let _ = handle.set_changed(event.subject.host());
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn every_side_feeds_clusters_and_takes_the_output() {
        let c = container();
        assert!(c.faces.iter().all(|f| f == &vec![INPUT, OUTPUT]));
        assert_eq!(c.inputs, vec![INPUT]);
        assert_eq!(c.outputs, vec![OUTPUT]);
        assert_eq!(c.insert_rules[INPUT], ModContainerInsertRule::OnlyWhenEmpty);
    }
}
