# PARITY evidence: lane small3

Code checks and unit tests only. Nothing here was run in game (this lane did not launch it).

## Neutron Collector: breaking drops the neutrons (and the compressor's and Dire table's)

| Row | Proposed status | Evidence |
|---|---|---|
| Neutron Collector: breaking drops the neutrons | Same (code and unit tests; in game Untested) | `BlockNeutronCollector.java:95-137` scatters the slot per stack: a spot of three `nextFloat() * 0.8F + 0.1F`, then entities of `nextInt(21) + 10` items (the last the remainder), each with `nextGaussian() * 0.05F` on x and z and `+ 0.2F` on y, and the default 10-tick pickup delay. `src/scatter.rs` draws exactly that from the level random and spawns each piece through the removal sink (`spawn_item` with the explicit motion). `BlockCompressor.java:95-140` (slots 0 and 1) and `BlockDireCrafting.java:66-111` (slots 1 to 81) hold the same loop and now use the same helper. 26.3's own `Containers.dropItemStack` also splits 10-30, but with triangular motion and a different spot, which is what the port used before. `BlockMatterClusterOpener.breakBlock` calls `dropContents` instead (one entity per item, at the block centre, no scatter), which `opener.rs` already matched. Tests: `scatter::tests` (10-30 pieces with the remainder last, the spot inside the block, Java's draw order). Caveat for an in-game run: pieces at one spot merge again as item entities do (1.7.10's `combineItems` as well), so the ground a few seconds later can still show one stack; compare right after the break. |
