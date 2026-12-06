# In-game round 4 (lane/ingame-round4)

Base alpha-3 `69ee6f7`; Sunrise Dev `814d486`. One mod fix: `7c24ace` (Heaven Arrow Punch on players). All suites were
run on `69ee6f7` first, then on `7c24ace`. Game dir `~/code/avaritia-port/run/game-r4`, socket `avaritia-r4.sock`
(second client `avaritia-r4b.sock`, server dir `game-r4-server`, port 25598). Screenshots: `screens/round4/`.

## Suites

| Suite | 69ee6f7 | 7c24ace |
| --- | --- | --- |
| `tests/ingame.sh` | [202/0/0](ingame-69ee6f7.log) | [202/0/0](ingame-7c24ace.log) |
| `tests/ingame-next.sh` | [95/0/0](ingame-next-69ee6f7.log) | [95/0/0](ingame-next-7c24ace.log) (first run [81/14/0](ingame-next-7c24ace-run1.log), see below) |
| `tests/ingame-coverage.sh` | [241/0/0](ingame-coverage-69ee6f7.log) | [241/0/0](ingame-coverage-7c24ace.log) |
| `tests/ingame-round2.sh` | [86/0/0](ingame-round2-69ee6f7.log) | [86/0/0](ingame-round2-7c24ace.log) |
| `tests/ingame-round3.sh` | [130/0/1](ingame-round3-69ee6f7.log) | [130/0/1](ingame-round3-7c24ace.log) |
| `tests/ingame-round4.sh` (new) | — | [64/0/1](ingame-round4-7c24ace.log) |

No regression from 69ee6f7's merges: the bow (ingame-next L77-L82: one primary on a 14-tick hold, 35 sub-arrows,
nothing after release; round3's pull-frame shots), the Cluster Opener (ingame-next's hopper drain) and the Gaping
Void (ingame-next, round2, round3) all pass. The round3 SKIP is the same dragon SKIP as before.

The first `ingame-next.sh` run at 7c24ace failed 14 checks starting at Nature's Ruin's checkerboard (4934 felled, over
the 4097 cap, as if the felling ran twice), then the sword, armour flight and bow checks in the same world. None of
those paths touch the fix (`heaven::PunchHits::damage_post`); a rerun right after passed 95/0, as did the run at
69ee6f7. Kept as `ingame-next-7c24ace-run1.log`; not reproduced.

## Bug found and fixed

**Heaven Arrow Punch never pushed a player** (`7c24ace`). On a dedicated server, a Punch II heaven arrow moved a remote
player 0.98 blocks, the same as no Punch. Debug output showed that Sunrise 814d486's `LivingDamagePostEvent` gives
`source.direct = 0` for an arrow hitting a server player (mobs get the arrow's id), so the hit recorded at impact was
never matched. The fix matches the pending hit by its victim when `direct` is 0. After the fix: no Punch 0.986, Punch
II 8.278 blocks, seen on the shot player's own client (L143-L145). The engine side (no direct entity for a player
victim) is worth an upstream report; `entity/health.rs` documents `direct` as the arrow for projectile damage.

## Rows

Line numbers are `ingame-round4-7c24ace.log`'s.

| PARITY.md row (69ee6f7 tracker text) | Proposed status | Evidence |
| --- | --- | --- |
| L102 Blocks: place and break sounds | Same (pitch not observed) | L5-L11: all 5 metal blocks place with `block.stone.place` and break with `block.stone.break`, no `block.metal.*`. Pitch 1.5 cannot be observed: sunrise-ctl's `status.heard` holds names and counts only (`sunrise-client-gameplay/.../control.rs:1767`). |
| L176 Cluster Opener: output reachable by hoppers | Differs (as the coordinator decided) | L12-L17: clusters from a hopper above and one at the side go in (a side hopper's cobblestone does not); a hopper below takes 200 stone + 14 diamonds and never a cluster, also with the output full of dirt and a cluster waiting. Every face is input-in/output-out, unlike 1.7's input-only hoppers. |
| L202 Longbow: a use ends 8 ticks after the last click | Same (the workaround is gone) | L27-L30: held, primaries come at ticks 14, 26, 39, 53 (gaps 12-14; other runs 14/14/14 and 13/14/13); released at 61, none in the next 60 ticks. ingame-next L77-L82 too. Note: by my reading of 1.7.10's `EntityPlayer.onUpdate` order (`onUsingTick` with `count == 1`, `setItemInUse(13)`, then `--itemInUseCount`) Java fires every 12 ticks after the first; I did not check that against the decompiled source. |
| L205 Longbow: rapid fire, 13-tick draw | Same | As above. |
| L207 Longbow: Punch | Same after 7c24ace | Mob: a cow (1000 health, no walking) moves 1.99 / 5.49 / 8.79 blocks with Punch 0 / I / II (L18-L21). An iron golem (knockback resistance 1) moves 0.0 without and 3.16 with Punch II, as Java's `addVelocity` ignores resistance (L22). The primary carries `avaritia:heaven_punch_2`; the 35 rain arrows carry none (L23-L25). A plain Punch II bow keeps vanilla knockback and makes no heaven primary (L26). Player on a dedicated server: 0.986 without, 8.278 with Punch II; a raised shield takes the Punch II hit with 0.0 movement (L142-L145). |
| L232 Heaven Arrow: children, cleanup, no rain with sword rain off | Same | Round 3 covered the rest. Sword rain off: a primary made without `avaritia:heaven_rain_pending` lands and rains nothing, the same arrow with it rains 35 (L31-L33). The port's sword rain is that tag; Java's switch is `isBowSwordRainEnabled`, always on without Draconic Evolution. |
| L235 Immortal Item: killed only by the void | Same | An Infinity Ingot survives lava, fire, cactus and TNT while a diamond beside it is destroyed each time; a stack the player tossed into lava survives; below the world both go (out_of_world); `/kill` removes it (L34-L41). After a save and relaunch the ingot is still there and survives lava (L107-L113). |
| L287 Language: catalyst advancement on a given catalyst | Same | Not granted on `/give` or on pickup; granted when the result is taken onto the cursor, and on a shift-click craft; a shift-click with a full inventory grants nothing and leaves the result in place; survives the relaunch (L42-L50, L114). |
| L266 Recipe panel on a dedicated server | Same | Server: costMultiplier 1, copper off, JEI on. Clients: A defaults, B costModifier 4. On the server both cards show 14592, identical in pixels (L135), and after B reconnects (L141); the server's compressor makes the singularity at 14592, not 14591 (L137). The catalyst card has no Copper Singularity on the server for either client, and has one in a local world (L150). Back in local worlds A shows 7296 and B 7300 (L151; read by eye in `*-iron-cost.png`). Not checked: a server without the sync channel (a client cannot join a server without Avaritia), rotating inputs vs hover targets. |
| L198 Sword of the Cosmos: kills bosses | Untested for the dragon (the Wither part is Same, round 3) | SKIP L51-L55. The dragon renders (`dragon-view.png`), but Sunrise's client never picks it: `looking-at` gives `kind: none` at 7 pitches from 3 spots under and beside its body; 3 real left clicks there and `attack <id>` (`no entity`: status.fight's id is the server's) leave it at 200 health. Sunrise's multipart pick is the blocker. |
| L261 Recipe panel: U on an ingredient | Same | U on the Neutronium Ingot opens JEI (L115-L121). By eye: a Crafting tab with 3 cards and an Xtreme Crafting tab with 11 cards (`jei-neutronium-ingot-u*.png`). |
| L247 Gaping Void renderer | Same (as 3D geometry) | World frozen and stepped from the void's birth, camera 13 blocks south (L56-L80). Birth (age 1): 2029 near-white px at the centre, 0 without the void. Mid (age 90): 88.8% of the inner disc under 10 (mean 10.4, with the purple portal particles drawn in front; the lane asked for mean < 10). Collapse (age 185): mean 210.4. A pillar inside the sphere is hidden (100.8 grey without, 0.0 with); a pillar in front stays grey over the black disc. Off-frustum: centre 10 degrees past either edge, the edge band stays black (29675 / 7537 dark px, 0 without). The halo ring is a soft dark edge (`void-mid.png`). |
| L237 Universium on dropped cosmic items | Differs (proposed) | Renders and animates with the world frozen; a stone wall in front hides it completely (L81-L91). By eye (`dropped-cosmic-zoom.png`): the overlay is a faint camera-facing square near the sword's hilt and along the bow, offset from the spinning 3D item, not drawn on the item's mask as Java does. The cyan-pixel and frame-diff numbers do not separate the overlay from the items' own cyan, animated sprites (`infinity_sword.png.mcmeta`, frametime 1). |
| L246 Infinity bow pull frames | Same | First person, shots stamped by game time from the press (L92-L96). By eye (`bow-standby.png`, `bow-look-1..4.png`): rest pose; tick 1 a first pull sprite; tick 4 the arrow shaft appears; ticks 7 and 9 the fletched arrow, fully drawn; at tick 12 the rest pose again (the 13-tick use ends and rapid fire restarts). The automated grouping counts 4 drawn looks because the hand moves between shots. |
| L239 Halo and pulse | Same | 24 frames (L97-L106, `halo-pulse-strip.png`, one row per slot). The ring within 2 GUI px of each item's opaque core changes by 147 (catalyst), 124 (ingot) and 92 (pearl). The 2 px outside the Iron Singularity's and the diamond's slots never change (0 / 0). The ingot's and pearl's pulse also passes their slot edge (109 / 42); the catalyst's art is small enough that its pulse stays inside the slot. The singularity's own sprite is animated (`singularity.png.mcmeta`, as in Java), so its core ring changes as well (76). |

## Notes for the next round

- `/summon avaritia:gaping_void` is refused and `/data get` does not see the void; the script throws a pearl at a
  barrier with the world frozen. In one manual try, a void spawned in a stepped tick while the camera had just been
  teleported 13 blocks away and switched to spectator never rendered, even after `/tick unfreeze`. The scripted order
  (the void exists, then the camera moves) always rendered. Not chased further.
- `c entities` does not list the Ender Dragon, and `attack <id>` uses client ids.
