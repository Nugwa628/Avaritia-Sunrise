# PARITY evidence: lane ingame-round5

In game at 1fbc3fc (Sunrise Dev 814d486), game dir `run/game-r5`, socket `avaritia-r5.sock`.

| Suite | 1fbc3fc |
|---|---|
| `tests/ingame.sh` | [202/0/0](ingame-1fbc3fc.log) |
| `tests/ingame-next.sh` | [95/0/0](ingame-next-1fbc3fc.log); at 39df0d4, before the fix, 4 runs in a row: [95/0/0](ingame-next-39df0d4-run1.log), [95/0/0](ingame-next-39df0d4-run2.log), [95/0/0](ingame-next-39df0d4-run3.log), [95/0/0](ingame-next-39df0d4-run4.log) |
| `tests/ingame-coverage.sh` | [241/0/0](ingame-coverage-1fbc3fc.log) (an earlier run [238/3/0](ingame-coverage-1fbc3fc-run1.log), see below) |
| `tests/ingame-round2.sh` | [86/0/0](ingame-round2-1fbc3fc.log) |
| `tests/ingame-round3.sh` | [130/0/1](ingame-round3-1fbc3fc.log) (the dragon SKIP, as before) |
| `tests/ingame-round4.sh` | [64/0/1](ingame-round4-1fbc3fc.log) (the dragon SKIP, as before) |
| `tests/ingame-round5.sh` (new) | [33/0/0](ingame-round5-1fbc3fc.log) |

## The flaky ingame-next run at 7c24ace: found and fixed (3f61ff2)

`ingame-next-7c24ace-run1.log` failed 14 checks, starting with Nature's Ruin's checkerboard: 4934 felled (cap 4097),
the farthest 37 blocks from the origin (reach 35), and 116 cells beyond 35 gone.

**Cause.** Each axe break started a felling of its own (`tools::break_block` pushed a new `Felling`, with its own
4096-visit cap and its own 35-block reach from its own origin). `sunrise-ctl break` holds the attack until the block
breaks. With an instant-breaking tool, every extra client tick of that hold breaks the next block under the crosshair,
and each of those breaks started a second felling. The caps then held per felling but not for the whole board. A
farthest block of 37 fits a second origin 2 blocks from the first.

**Why only that run.** In run1 the Neutron Collector counted `60 -> 140 over 20 ticks`, 4 per client tick, where
every other run counts about 1 (`5 -> 25`). The server ran about 4 ticks for each client tick, so the client was
lagging. A lagging client runs ticks back to back, which turns `break`'s one-tick hold into several. The same lag
explains the cascade. Every later failure in run1 depends on real-time key timing measured against client ticks: the
double-jump taps 0.1 s apart (chestplate flight, the creative-flight check, the wings screenshot), the 0.7 s bow hold
(0 arrows; 16 of 35 sub-arrows), sword blocking while use is held, and the totem-zombie hit. None of them read
felling state. No static carried state across worlds in that run (one world per phase, relaunch between phases).
4 back-to-back runs at 39df0d4 on an idle client were 95/0, so I couldn't reproduce the lag itself.

**Reproduced deterministically** (scratch probe, 39df0d4 code, same checkerboard): one `break` gave 4097 felled,
farthest 33. The attack held 10 ticks (`mouse left down`, `wait 10`, `up`) gave **4656 felled, farthest 36**.

**Fix (3f61ff2).** A break by the same player in the same level, within a running felling's reach, joins that felling
(`Felling::join`: a forced swapper sharing the felling's reach and visit cap). A break out of reach starts its own felling as
before. Java starts another `BlockSwapper` here, but Java has no caps; the caps are the port's (f7a11d5), so they now
apply to the whole felling. A side effect: a second tree within 35 blocks of a felling still running (at most
16 ticks for the 4096 cap, a few ticks for a normal tree) is cut at 35 blocks from the first origin. Fellings still
queued when the server stops are now dropped (`forget_fellings` in `server_stopped`), so a later world in the same
process cannot inherit a `LevelRef` match. Unit test `gear::area::tests::breaks_during_a_felling_join_it`. In game after
the fix (round5): one break, a 10-tick hold and a 30-tick hold each give 4097 felled, farthest 33.

## Coverage run1 at 1fbc3fc (238/3): not reproduced

`triple_craft: and it drops itself` (diamond axe), `crystal_matrix: a diamond_pickaxe breaks it in ... ticks` (200,
want 188-198; 193 in every earlier log) and `neutronium_block: and it drops itself`. These are vanilla tools on
vanilla break timing and pickup, with no code path from this lane's change. The rerun right after passed 241/0. A
break 7 ticks slow and two missed pickups fit the same kind of client lag as above. Kept as
`ingame-coverage-1fbc3fc-run1.log`.

## lane/small3 in game (tests/ingame-round5.sh)

| Row | Proposed status | Evidence |
|---|---|---|
| Neutron Collector: breaking drops the neutrons | Same (in game) | round5 phase 1. The world is frozen (`/tick freeze`) just before the creative break and the pieces are read with `data get` right after, so they have neither moved nor merged. 64 Neutron Piles: 1 spot, pieces e.g. [16, 24, 24]; totals whole, spot inside 0.1-0.9, motion within gaussian x 0.05 across and 0.2 up, PickupDelay 10. 26.3's `Containers.dropItemStack` draws a spot per piece; one spot per slot is Java's loop. [scatter-collector.png](screens/round5/scatter-collector.png) |
| Neutronium Compressor: break drops | Same (in game) | Same checks: 64 iron blocks + 40 Iron Singularities, 2 spots for 2 slots, pieces 10-30 with one smaller remainder per slot. [scatter-compressor.png](screens/round5/scatter-compressor.png) |
| Dire Crafting Table: break drops the grid | Same (in game) | Grid slots 1, 2, 41, 81 (64 stone, 64 diamond, 17 dirt, 9 cobblestone): 4 spots, totals whole, same size, spot, motion and delay checks. [scatter-dire_table.png](screens/round5/scatter-dire_table.png) |
| Immortal Item (no row; small3's lookup change) | in game | An Infinity Ingot entity changed to a diamond (`data merge entity`) burns in lava. A diamond changed to an ingot stays. After a `/reload` that adds `minecraft:emerald` to `avaritia:immortal_items` (a world data pack), an emerald already on the ground stays in lava, the ingot stays and a diamond burns. Disabling the pack (a reload) makes the emerald burn; the ingot stays. |
| Panel config cleared on join (no row) | in game | round5 phase 2: a dedicated server (costMultiplier 1) and one JEI client with its own costModifier 4. The compressor card (iron) in a local world, on the server, in a second local world, on the server again, and in the first local world again reads 7300 / 14592 / 7300 / 14592 / 7300 (cut-out counts: local cards 0 px apart, server cards 0 px apart, local vs server 903 px). Screens `screens/round5/{local-a,server-1,local-b,server-2,local-a2}-iron{,-cost}.png`. This doesn't show which hook did the clearing (`client_identity` or the logout one); both run on this path. |
