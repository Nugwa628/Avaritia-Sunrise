//! `ItemMatterCluster`: the Matter Cluster's contents, the merge on pickup (`LudicrousEvents.clusterClustererererer`)
//! and the opener's step (`TileMatterClusterOpener.updateEntity`).
//!
//! The Java NBT moves into the stack's `minecraft:custom_data`, keeping its names:
//! `{clusteritems: {items: [{item: <stack>, count: <int>}], total: <int>}}`. An entry's `item` is the 26.3 stack
//! NBT (`id`, `components`) without its count; two entries are the same kind when those are equal
//! (`ItemStackWrapper.equals`: item, damage and tag).

use mod_api::*;

pub(crate) const ITEM: &str = "avaritia:matter_cluster";
pub(crate) const CUSTOM_DATA: &str = "minecraft:custom_data";
pub(crate) const MAINTAG: &str = "clusteritems";
pub(crate) const LISTTAG: &str = "items";
pub(crate) const ITEMTAG: &str = "item";
pub(crate) const COUNTTAG: &str = "count";
pub(crate) const MAINCOUNTTAG: &str = "total";
/// `MAX_NORMAL_CAPACITY`: 64 * 256.
pub(crate) const MAX_NORMAL_CAPACITY: i32 = 64 * 256;

/// A cluster's contents: each kind (its stack NBT without the count) and how many, in saved order.
#[derive(Clone, Debug, Default, PartialEq)]
pub(crate) struct Contents {
    pub entries: Vec<(Compound, i32)>,
    pub total: i32,
}

fn k(s: &str) -> JavaString {
    s.into()
}

/// A stack's NBT as a kind: without its count.
pub(crate) fn kind(stack_nbt: &Compound) -> Compound {
    let mut c = stack_nbt.clone();
    c.remove(&k("count"));
    c
}

impl Contents {
    /// `getClusterData` and `getClusterSize`, from the stack's custom data. Entries without an `item` compound are
    /// skipped (Java skips items that no longer exist).
    pub(crate) fn read(custom: Option<&Compound>) -> Contents {
        let Some(Tag::Compound(main)) = custom.and_then(|c| c.get(&k(MAINTAG))) else {
            return Contents::default();
        };
        let total = match main.get(&k(MAINCOUNTTAG)) {
            Some(Tag::Int(v)) => *v,
            _ => 0,
        };
        let mut entries: Vec<(Compound, i32)> = Vec::new();
        if let Some(Tag::List(list)) = main.get(&k(LISTTAG)) {
            for e in list.iter() {
                let Tag::Compound(e) = e else { continue };
                let Some(Tag::Compound(item)) = e.get(&k(ITEMTAG)) else { continue };
                let count = match e.get(&k(COUNTTAG)) {
                    Some(Tag::Int(v)) => *v,
                    _ => 0,
                };
                let item = kind(item);
                // A map keeps one entry per kind (the last read wins, as `HashMap.put`).
                match entries.iter_mut().find(|(i, _)| *i == item) {
                    Some(slot) => slot.1 = count,
                    None => entries.push((item, count)),
                }
            }
        }
        Contents { entries, total }
    }

    /// `setClusterData`: the `clusteritems` compound to put in the custom data.
    pub(crate) fn write(&self) -> Compound {
        let list: Vec<Tag> = self
            .entries
            .iter()
            .map(|(item, count)| {
                let mut item = item.clone();
                item.insert(k("count"), Tag::Int(1));
                let mut e = Compound::new();
                e.insert(k(ITEMTAG), Tag::Compound(item));
                e.insert(k(COUNTTAG), Tag::Int(*count));
                Tag::Compound(e)
            })
            .collect();
        let mut main = Compound::new();
        main.insert(k(LISTTAG), Tag::List(list.into()));
        main.insert(k(MAINCOUNTTAG), Tag::Int(self.total));
        main
    }

    /// `isClusterFull`.
    pub(crate) fn is_full(&self) -> bool {
        self.total >= MAX_NORMAL_CAPACITY
    }

    fn add(&mut self, item: &Compound, count: i32) {
        match self.entries.iter_mut().find(|(i, _)| i == item) {
            Some(e) => e.1 += count,
            None => self.entries.push((item.clone(), count)),
        }
    }
}

/// `mergeClusters(donor, recipient)`: moves what fits from `donor` into `recipient`, up to the normal capacity.
/// Returns whether anything moved. A donor left with nothing is emptied (Java sets its stack size to 0).
pub(crate) fn merge(donor: &mut Contents, recipient: &mut Contents) -> bool {
    let (mut donorcount, mut recipientcount) = (donor.total, recipient.total);
    if donorcount == 0 || donorcount >= MAX_NORMAL_CAPACITY || recipientcount >= MAX_NORMAL_CAPACITY {
        return false;
    }
    while recipientcount < MAX_NORMAL_CAPACITY && donorcount > 0 {
        let Some((item, wrapcount)) = donor.entries.first().cloned() else { break };
        let count = (MAX_NORMAL_CAPACITY - recipientcount).min(wrapcount);
        recipient.add(&item, count);
        donorcount -= count;
        recipientcount += count;
        if wrapcount - count > 0 {
            donor.entries[0].1 = wrapcount - count;
        } else {
            donor.entries.remove(0);
        }
    }
    recipient.total = recipientcount;
    donor.total = donorcount;
    if donorcount <= 0 {
        donor.entries.clear();
    }
    true
}

/// `TileMatterClusterOpener.updateEntity`'s step. `limit_of` resolves a kind to the most of it one stack holds, or
/// `None` for an item that no longer exists (a removed mod): Java's `getClusterData` skips those, and its
/// `setClusterData` then writes the cluster back without them, so they are dropped here too, once a kind that
/// resolves comes out. With none that resolves, nothing comes out and the cluster is left as it was.
///
/// Java hands out the whole count as one oversized stack; 26.3 slots refuse counts above the stack's maximum, so
/// at most that much comes out and the rest stays in the cluster for the next step. Returns the kind and the count
/// taken; `cluster` keeps the rest (empty: the cluster is used up).
pub(crate) fn take_first(cluster: &mut Contents, limit_of: impl Fn(&Compound) -> Option<i32>) -> Option<(Compound, i32)> {
    let resolved: Vec<(Compound, i32, i32)> = cluster
        .entries
        .iter()
        .filter_map(|(item, count)| Some((item.clone(), *count, limit_of(item)?)))
        .collect();
    let (item, count, limit) = resolved.first().cloned()?;
    cluster.entries = resolved.into_iter().map(|(item, count, _)| (item, count)).collect();
    let n = count.min(limit.max(1));
    if n >= count {
        cluster.entries.remove(0);
    } else {
        cluster.entries[0].1 = count - n;
    }
    // `setClusterData(clusterInput, contents, sum of the counts)`.
    cluster.total = cluster.entries.iter().map(|(_, c)| *c).sum();
    Some((item, n))
}

/// The most of `stack` one slot holds: its `minecraft:max_stack_size` component as patched on this stack, else the
/// item's default.
pub(crate) fn stack_limit(host: &dyn Host, stack: &ItemStack) -> u32 {
    let limit = ComponentId::new("minecraft:max_stack_size")
        .and_then(|id| match ItemResource::of(stack).value(host, &id) {
            Some(Tag::Int(size)) => u32::try_from(size).ok().filter(|&n| n > 0),
            _ => None,
        });
    limit.or_else(|| host.max_stack_size(stack.item())).unwrap_or(64)
}

/// The stack's custom data, if any.
pub(crate) fn custom_data(stack: &ItemStack) -> Option<Compound> {
    match stack.components()?.as_nbt().get(&k(CUSTOM_DATA)) {
        Some(Tag::Compound(c)) => Some(c.clone()),
        _ => None,
    }
}

/// The stack with `contents` as its cluster data (other custom data kept).
pub(crate) fn with_contents(stack: &ItemStack, contents: &Contents) -> Option<ItemStack> {
    let mut patch = stack.components().map(|c| c.as_nbt().clone()).unwrap_or_default();
    let mut custom = match patch.get(&k(CUSTOM_DATA)) {
        Some(Tag::Compound(c)) => c.clone(),
        _ => Compound::new(),
    };
    custom.insert(k(MAINTAG), Tag::Compound(contents.write()));
    patch.insert(k(CUSTOM_DATA), Tag::Compound(custom));
    let mut out = stack.clone();
    out.set_components(patch).ok()?;
    Some(out)
}

/// Whether this touch would pick the item up, as `ItemEntity.playerTouch` decides after the hook: an earlier
/// listener's `True`/`False` wins, else the delay must be zero and the target unset or this player.
pub(crate) fn pickup_allowed(answer: TriState, delay: Option<i32>, target: Option<u128>, player: u128) -> bool {
    match answer {
        TriState::False => false,
        TriState::True => true,
        _ => delay == Some(0) && target.is_none_or(|t| t == player),
    }
}

/// `LudicrousEvents.clusterClustererererer` (Forge's `EntityItemPickupEvent`, which fires once the pickup delay is
/// over): a Matter Cluster picked up first pours what fits into the clusters in the player's main inventory, in slot
/// order; a cluster poured out entirely goes.
///
/// Sunrise inserts the stack it captured before this hook, whatever the hook leaves on the entity, so a merge that
/// moved anything vetoes this pickup: the remainder stays on the ground (with the merged-out part gone) and is
/// picked up as usual on a later touch, once no held cluster has room for it.
pub(crate) fn on_pickup(host: &mut dyn ServerHost, event: &mut ItemPickedUpEvent<'_>) {
    let item = event.item;
    let Some(cluster_key) = crate::opener::CLUSTER.get().copied() else { return };
    if !pickup_allowed(*event.can_pickup, item.pickup_delay(&*host), item.target(&*host), event.player) {
        return;
    }
    let Some(ground) = item.with_stack(&*host, |s| s.project()).flatten() else { return };
    if ground.item() != cluster_key {
        return;
    }
    let mut donor = Contents::read(custom_data(&ground).as_ref());
    if donor.is_full() {
        return;
    }
    let Some(player) = host.player(event.player) else { return };
    let held: Vec<(i32, ItemStack)> = player
        .with_inventory(&*host, |inv| {
            inv.iter()
                .take_while(|(slot, _)| *slot < 36)
                .filter(|(_, s)| s.item() == cluster_key)
                .filter_map(|(slot, s)| Some((slot as i32, s.project()?)))
                .collect()
        })
        .unwrap_or_default();
    let mut writes = Vec::new();
    for (slot, stack) in held {
        if donor.total <= 0 {
            break;
        }
        let mut recipient = Contents::read(custom_data(&stack).as_ref());
        if merge(&mut donor, &mut recipient) {
            if let Some(new) = with_contents(&stack, &recipient) {
                writes.push((slot, new));
            }
        }
    }
    if writes.is_empty() {
        return;
    }
    let rest = if donor.total <= 0 { None } else { with_contents(&ground, &donor) };
    let uuid = event.player;
    let merged = host.transaction(|host, tx| {
        for (slot, new) in &writes {
            let place = ItemPlace::PlayerSlot { player: uuid, slot: *slot };
            if place.exchange(host, tx, &ItemResource::of(new), 1) != Ok(1) {
                return Err(());
            }
        }
        item.set_stack(host, rest.clone()).map_err(|_| ())
    });
    if merged.is_ok() {
        *event.can_pickup = TriState::False;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn item(id: &str) -> Compound {
        let mut c = Compound::new();
        c.insert(k("id"), Tag::String(id.into()));
        c
    }

    fn cluster(entries: &[(&str, i32)]) -> Contents {
        let mut c = Contents::default();
        for (id, n) in entries {
            c.add(&item(id), *n);
            c.total += n;
        }
        c
    }

    #[test]
    fn contents_round_trip_through_the_custom_data() {
        let c = cluster(&[("minecraft:cobblestone", 3000), ("minecraft:dirt", 12)]);
        let mut custom = Compound::new();
        custom.insert(k(MAINTAG), Tag::Compound(c.write()));
        assert_eq!(Contents::read(Some(&custom)), c);
        assert_eq!(Contents::read(None), Contents::default());
        assert_eq!(Contents::read(Some(&Compound::new())).total, 0);
    }

    #[test]
    fn merging_fills_the_recipient_to_capacity() {
        let mut donor = cluster(&[("a", 10_000), ("b", 2_000)]);
        let mut recipient = cluster(&[("b", 6_000)]);
        assert!(merge(&mut donor, &mut recipient));
        assert_eq!(recipient.total, MAX_NORMAL_CAPACITY);
        assert_eq!(recipient.entries, vec![(item("b"), 6_384), (item("a"), 10_000)]);
        assert_eq!(donor.total, 12_000 - 10_384);
        assert_eq!(donor.entries, vec![(item("b"), 1_616)]);
    }

    #[test]
    fn a_small_donor_is_used_up() {
        let mut donor = cluster(&[("a", 5), ("c", 7)]);
        let mut recipient = cluster(&[("a", 1)]);
        assert!(merge(&mut donor, &mut recipient));
        assert_eq!(donor.total, 0);
        assert!(donor.entries.is_empty());
        assert_eq!(recipient.total, 13);
        assert_eq!(recipient.entries, vec![(item("a"), 6), (item("c"), 7)]);
    }

    #[test]
    fn full_clusters_do_not_merge() {
        let mut full = cluster(&[("a", MAX_NORMAL_CAPACITY)]);
        let mut small = cluster(&[("b", 3)]);
        assert!(!merge(&mut full, &mut small));
        assert!(!merge(&mut small, &mut full));
        let mut empty = Contents::default();
        assert!(!merge(&mut empty, &mut small));
        assert_eq!(small.total, 3);
    }

    #[test]
    fn the_opener_takes_a_stack_at_a_time() {
        let mut c = cluster(&[("a", 130), ("b", 3)]);
        let max = |_: &Compound| Some(64);
        assert_eq!(take_first(&mut c, max), Some((item("a"), 64)));
        assert_eq!(c.total, 69);
        assert_eq!(take_first(&mut c, max), Some((item("a"), 64)));
        assert_eq!(take_first(&mut c, max), Some((item("a"), 2)));
        assert_eq!(take_first(&mut c, max), Some((item("b"), 3)));
        assert_eq!(c.total, 0);
        assert_eq!(take_first(&mut c, max), None);
    }

    #[test]
    fn the_opener_drops_kinds_that_no_longer_exist() {
        let mut c = cluster(&[("gone", 10), ("a", 20), ("gone2", 5), ("b", 3)]);
        let limit = |i: &Compound| (*i == item("a") || *i == item("b")).then_some(16);
        assert_eq!(take_first(&mut c, limit), Some((item("a"), 16)));
        assert_eq!(c.entries, vec![(item("a"), 4), (item("b"), 3)]);
        assert_eq!(c.total, 7);
        let mut lost = cluster(&[("gone", 10)]);
        let before = lost.clone();
        assert_eq!(take_first(&mut lost, limit), None);
        assert_eq!(lost, before);
    }

    #[test]
    fn the_opener_uses_each_kinds_own_limit() {
        let mut c = cluster(&[("pearl", 40)]);
        assert_eq!(take_first(&mut c, |_| Some(16)), Some((item("pearl"), 16)));
        assert_eq!(take_first(&mut c, |_| Some(0)), Some((item("pearl"), 1)));
        assert_eq!(c.total, 23);
    }

    #[test]
    fn pickup_follows_the_answer_delay_and_target() {
        let me = 7u128;
        assert!(pickup_allowed(TriState::Default, Some(0), None, me));
        assert!(pickup_allowed(TriState::Default, Some(0), Some(me), me));
        assert!(!pickup_allowed(TriState::Default, Some(0), Some(8), me));
        assert!(!pickup_allowed(TriState::Default, Some(5), None, me));
        assert!(!pickup_allowed(TriState::Default, None, None, me));
        assert!(!pickup_allowed(TriState::False, Some(0), None, me));
        assert!(pickup_allowed(TriState::True, Some(5), Some(8), me));
    }

    #[test]
    fn kinds_ignore_the_count() {
        let mut a = item("x");
        a.insert(k("count"), Tag::Int(5));
        assert_eq!(kind(&a), item("x"));
    }
}
