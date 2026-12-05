//! `ItemMatterCluster.makeClusters` / `makeCluster` / `setClusterData` and `ToolHelper.collateMatterCluster`: the
//! hammer's, destroyer's and axe clearing's drops packed into Matter Clusters of at most 64 × 256 items.
//!
//! The cluster keeps Java's NBT layout in its `minecraft:custom_data`: `clusteritems: {items: [{item: <stack>,
//! count: int}], total: int}`, each `item` the stack as `ItemStack.to_nbt` writes it (count 1). Opening a cluster
//! (right click, the Cluster Opener) and merging on pickup belong to the machines alpha and read the same layout.

use mod_api::*;

/// `MAX_NORMAL_CAPACITY`: the most a cluster made by the tools holds.
pub(crate) const MAX_NORMAL_CAPACITY: u32 = 64 * 256;

/// `collateMatterCluster`: equal stacks (`ItemStackWrapper.equals`: item, damage and tag, here item and components)
/// summed, in the order each first came.
pub(crate) fn collate<K: Clone>(input: impl IntoIterator<Item = (K, u32)>, same: impl Fn(&K, &K) -> bool) -> Vec<(K, u32)> {
    let mut out: Vec<(K, u32)> = Vec::new();
    for (k, n) in input {
        match out.iter_mut().find(|(o, _)| same(o, &k)) {
            Some((_, total)) => *total = total.saturating_add(n),
            None => out.push((k, n)),
        }
    }
    out
}

/// `makeClusters`: fill a cluster to `MAX_NORMAL_CAPACITY`, start the next; a part-full last one too.
pub(crate) fn make_clusters<K: Clone>(collated: Vec<(K, u32)>, same: impl Fn(&K, &K) -> bool) -> Vec<Vec<(K, u32)>> {
    let mut clusters = Vec::new();
    let mut current: Vec<(K, u32)> = Vec::new();
    let mut total = 0u32;
    for (k, mut left) in collated {
        while left > 0 {
            let n = (MAX_NORMAL_CAPACITY - total).min(left);
            match current.iter_mut().find(|(o, _)| same(o, &k)) {
                Some((_, c)) => *c += n,
                None => current.push((k.clone(), n)),
            }
            total += n;
            left -= n;
            if total == MAX_NORMAL_CAPACITY {
                clusters.push(std::mem::take(&mut current));
                total = 0;
            }
        }
    }
    if total > 0 {
        clusters.push(current);
    }
    clusters
}

fn java(s: &str) -> JavaString {
    JavaString::from(s)
}

/// `makeCluster` + `setClusterData`: a Matter Cluster holding `contents`.
pub(crate) fn cluster_stack(host: &dyn Host, cluster: ItemKey, contents: &[(ItemStack, u32)]) -> ItemStack {
    let mut list = Vec::new();
    let mut total = 0u32;
    for (stack, count) in contents {
        let mut one = stack.clone();
        let _ = one.set_count(1);
        let Some(nbt) = one.to_nbt(host) else { continue };
        let mut entry = Compound::new();
        entry.insert(java("item"), Tag::Compound(nbt));
        entry.insert(java("count"), Tag::Int(*count as i32));
        list.push(Tag::Compound(entry));
        total += count;
    }
    let mut tag = Compound::new();
    tag.insert(java("items"), Tag::List(list));
    tag.insert(java("total"), Tag::Int(total as i32));
    let mut data = Compound::new();
    data.insert(java("clusteritems"), Tag::Compound(tag));
    let mut stack = ItemStack::of(cluster);
    let _ = stack.set(&super::CustomData, data);
    stack
}

/// The drops kept during an area break, packed into clusters.
pub(crate) fn clusters_of(host: &dyn Host, cluster: ItemKey, drops: Vec<ItemStack>) -> Vec<ItemStack> {
    let same = |a: &ItemStack, b: &ItemStack| a.same_item(b) && a.same_components(b);
    let collated = collate(drops.into_iter().map(|s| {
        let n = s.count();
        (s, n)
    }), same);
    make_clusters(collated, same).iter().map(|c| cluster_stack(host, cluster, c)).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn eq(a: &&str, b: &&str) -> bool {
        a == b
    }

    #[test]
    fn collates_in_first_seen_order() {
        let c = collate([("cobble", 1), ("dirt", 2), ("cobble", 3)], eq);
        assert_eq!(c, vec![("cobble", 4), ("dirt", 2)]);
    }

    #[test]
    fn one_cluster_when_it_fits() {
        let cl = make_clusters(vec![("cobble", 100), ("dirt", 50)], eq);
        assert_eq!(cl, vec![vec![("cobble", 100), ("dirt", 50)]]);
    }

    #[test]
    fn splits_at_the_capacity() {
        let cl = make_clusters(vec![("cobble", MAX_NORMAL_CAPACITY - 10), ("dirt", 30)], eq);
        assert_eq!(cl.len(), 2);
        assert_eq!(cl[0], vec![("cobble", MAX_NORMAL_CAPACITY - 10), ("dirt", 10)]);
        assert_eq!(cl[1], vec![("dirt", 20)]);
        let big = make_clusters(vec![("stone", MAX_NORMAL_CAPACITY * 2)], eq);
        assert_eq!(big, vec![vec![("stone", MAX_NORMAL_CAPACITY)], vec![("stone", MAX_NORMAL_CAPACITY)]]);
        assert!(make_clusters::<&str>(vec![], eq).is_empty());
    }

    #[test]
    fn a_full_hammer_area_fits_in_one_cluster() {
        // The biggest hammer area is 16 × 16 × 16 = 4096 blocks; with fortune it may drop more.
        let cl = make_clusters(vec![("stone", 4096)], eq);
        assert_eq!(cl.len(), 1);
    }
}
