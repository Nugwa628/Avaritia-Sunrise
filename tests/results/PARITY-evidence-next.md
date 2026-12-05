# Alpha 2-5 in-game evidence (lane/next-ingame)

All of this was run in game on Sunrise Dev build `814d486`, at commit `235bdac` (branch `lane/next-ingame`, which is origin/alpha-next with origin/alpha-1 merged), driven through `sunrise-ctl`:

- `tests/ingame.sh` (unchanged): [`ingame-235bdac.log`](ingame-235bdac.log), `RESULT pass=201 fail=0 skip=0`.
- `tests/ingame-next.sh` (new): [`ingame-next-235bdac.log`](ingame-next-235bdac.log), `RESULT pass=95 fail=0 skip=2`.

"L*n*" means line *n* of `ingame-next-235bdac.log`. PARITY.md is not changed here; the statuses below are proposals.

## Checks

| Area | Check | Result | Evidence |
|---|---|---|---|
| Load | No missing `avaritia:` textures | Pass | L2 |
| Neutron Collector | Progress counts up (5 → 25 over 20 ticks) | Pass | L4 |
| Neutron Collector | Sprinting 7200 ticks puts one Neutron Pile in the hopper below; the count restarts; the collector holds no items | Pass | L5-L7 |
| Neutronium Compressor | 64 iron blocks plus 2 from a hopper on top give Progress 66, processing the Iron Singularity from Block of Iron, with the input used up | Pass | L9-L12 |
| Neutronium Compressor | 5 gold blocks wait in the input while iron is in progress; Progress stays 66 | Pass | L13-L14 |
| Neutronium Compressor | After a relaunch, Progress is still 66 and it is still processing the Iron Singularity | Pass | L111-L112 |
| Neutronium Compressor | With a small cost (relaunched with `costMultiplier = -1`, so every cost is 1), the saved 66 at target 1 gives one singularity a tick until the output is full at 64 (Java's `progress -= target`). The other 2 stay counted. | Pass | L117-L118 |
| Neutronium Compressor | Gold waits while the output holds iron. Once the output empties, the last 2 Iron Singularities come out, then 5 Gold Singularities. | Pass | L119-L122 |
| Matter Cluster | A pickup merge conserves totals: 1000 + 350 = 1350 (1050 stone, 300 dirt), with nothing on the ground and nothing extra held | Pass | L16-L20 |
| Matter Cluster | A near-full cluster fills to 16384 and the rest (616) is picked up as a second cluster, 17000 in all | Pass | L21-L23 |
| Cluster Opener | One stack at a time comes out and the cluster keeps the rest. With the output full nothing more is taken (64 + 43 kept), so nothing is lost. A hopper then takes everything and the used-up cluster goes. | Pass | L25-L29 |
| World Breaker (hammer) | In survival, a 16 × 15 × 16 box (3826 stone) breaks from a side face into clusters holding 3826 cobblestone, with no loose drops | Pass | L31-L35 |
| World Breaker (hammer) | A sneak-use turns hammer mode off | Pass | L36-L37 |
| Planet Eater (destroyer) | Stone and dirt are removed with no drops. The 256 iron ore stay (a shovel can't harvest them). | Pass | L39-L41 |
| Nature's Ruin (axe) | Fells all 6 logs of a tree and the leaves near them. A leaf 12 blocks out along a branch stays (the step budget). | Pass | L43-L46 |
| Nature's Ruin (axe) | On a 64 × 2 × 64 log/leaf checkerboard (8192 blocks) it fells 4097 blocks (the visit cap plus the origin). The farthest felled block is at taxicab distance 33 (limit 35), all 3374 cells beyond 35 stay, and nothing changes 100 ticks later. | Pass | L48-L52 |
| Skullfire Sword | A skeleton killed with it drops a wither skull | Pass (after fix 3d0caad) | L54-L55 |
| Sword of the Cosmos | One hit kills a zombie holding a totem of undying, and the totem does not save it | Pass | L57-L58 |
| Sword of the Cosmos | An Invulnerable zombie is not hurt. This matches Java: `hitEntity` runs only after `attackEntityFrom` succeeds. | Pass | L59 |
| Sword of the Cosmos | Hitting a creative player, and its creative-kill advancement | Skip: needs a second player | L60 |
| Sword of the Cosmos | A player in full Infinity armour takes 4 through it | Skip: needs a second player | L61 |
| Sword of the Cosmos | While use is held it blocks (`/damage` refused); after letting go `/damage` applies | Pass (after fix 8d9105c) | L62-L63 |
| Infinity armour | The full set refuses `/damage 30` of generic, lava, out_of_world and fall, and health stays 20 | Pass | L65-L69 |
| Infinity armour | Without the helmet, `/damage 8` applies (health 12) | Pass | L70-L71 |
| Infinity armour | The chestplate records the grant and a survival double jump flies. Taking it off ends the flight and clears the record; without it a double jump doesn't fly. | Pass | L72-L76 |
| Infinity armour | Creative keeps its own flight when the chestplate comes off | Pass | L77 |
| Infinity armour | After a relaunch the grant is still recorded, the chestplate still allows flight, and taking it off still ends it | Pass | L113-L115 |
| Longbow of the Heavens | A 0.7 s hold fires one heaven arrow on the 13th tick. The primaries carry 60 damage and creative-only pickup. | Pass | L79, L82 |
| Longbow of the Heavens | An embedded primary rains one barrage of 35 sub-arrows, owned by the shooter | Pass | L80-L81 |
| Longbow of the Heavens | No more arrows after letting go | Pass (after fix 0e6e497) | L83 |
| Endest Pearl | One pearl is thrown (4 → 3 in survival), one Gaping Void appears, and there is no teleport | Pass | L85-L87 |
| Gaping Void | Pulls a dropped item toward it | Pass | L88 |
| Gaping Void | With default config it breaks blocks (165 → 124 stone) | Pass | L89 |
| Gaping Void | Collapses and is gone 202 ticks after the throw (age 186 plus the flight) | Pass | L90 |
| Gaping Void | With `endestGriefing = false` a void appears but breaks no block (165 stone) | Pass | L123-L124 |
| Immortal items | An Infinity Ingot survives 60 ticks in lava, while a diamond burns | Pass | L92-L93 |
| Immortal items | The ingot's Age is the never-despawn sentinel, and it is still there after 6100 more ticks, while an ordinary diamond despawned | Pass | L94-L96 |
| Rendering | No universium pipeline or shader errors in the game log | Pass | L103 |
| Rendering | Flying while the wings screenshots are taken | Pass | L105 |

The barrage, totals and distances were read with `data get` and the `blocks`/`entities` listings. The Gaping Void's position came from its entity listing; when that wasn't readable, the script falls back to the known impact point.

## Screenshots (`tests/results/screens/`, taken in this run)

Each image is described from what it shows. The script can't judge pixels, so these rows are observations, not checks.

| File | What it shows |
|---|---|
| `inventory-slot.png` | A survival inventory holding the items. In the hotbar and grid:<br>- the Sword of the Cosmos (blue blade)<br>- the Longbow<br>- a rainbow star item<br>- an ingot<br>- singularities<br>- a gem<br>- boots<br>- a rainbow pickaxe<br><br>The two singularities look like identical dark vortex discs: no distinct two-tone colouring is discernible. No cosmic starfield is discernible on the gear at this resolution. |
| `both-hands.png` | First person, with the sword in the main hand (right) and the bow in the off-hand (left). Both are drawn as held items. Collector, compressor and opener blocks are in the background. |
| `both-hands-night.png` | The same at night, under a dusk-blue sky; both held items still drawn. |
| `dropped-item.png` | A dropped Infinity chestplate, tilted, with its cyan gem and a shadow under it. Next to it is a heap of several dropped items, rainbow-coloured, that can't be told apart at this distance. |
| `dropped-item-turned.png` | The same drops from another angle. The chestplate is in 3D with its cyan gem; a hammer/axe head and rainbow-coloured items are in the heap. |
| `third-person-armor.png` | Third person from behind, standing, in the full Infinity set: dark armour with cyan stripes. No wings (on the ground). |
| `third-person-flying-wings.png` | Third person from behind, flying in the full set. Green-cyan wings spread on both sides. |
| `front-flying-wings.png` | Third person from the front, flying. The wings show on both sides, the helmet's eyes glow orange, and the chestplate has a cyan centre gem. |

Before fix `93dd6c6` the wings never showed. The flying screenshots of earlier runs showed the armour with no wings.

## Bugs found and fixed (one commit each)

| Commit | Bug | In-game proof after the fix |
|---|---|---|
| `3d0caad` | The Skullfire Sword never dropped a wither skull. `LivingDropsEvent.player` is the dying entity's own UUID, not the killer's; the killer is `source.causing`. | L54-L55 |
| `0e6e497` | The Longbow kept firing after release. The server starts the use, so the client never sends a release. The fix treats a use as let go after 8 ticks with no use click (the client re-sends clicks every 4 ticks while held). | L83 (a 1.5 s hold gave 2 shots, then none, in a manual run before the suite) |
| `8d9105c` | The Sword of the Cosmos stayed blocking after a click, for the same reason as the bow. Fixed with the same click heartbeat. | L62-L63 |
| `93dd6c6` | The Infinity wings never rendered on the local player. `LivingRef::player` gives no player for the local player's own entity on the client, so its flight was never read. | `third-person-flying-wings.png`, `front-flying-wings.png` |

## Skips

- **The sword on a creative player, and its creative-kill advancement.** Needs a second player; `sunrise-ctl` drives one client.
- **A player in full Infinity armour taking 4 through it from the sword.** Needs a second player.

## sunrise-ctl limitations met

- It drives one client, so player-versus-player checks are skipped.
- `wait` counts client ticks, which don't sprint. A sprint is waited on by the game log's "Sprint completed" line.
- The default client timeout is 90 s. A longer `wait` leaves the game "busy with wait" and breaks every later action, so the suite passes a long `--timeout`.
- `sunrise-ctl tp` moves only a creative player, so the suite uses `/tp`.
- `/data get entity @s abilities` is not live. Flight is read from `state` (`player.flying`).
- A double jump through a piped `script` didn't always register. The suite sends single `key` commands and retries.
- The Gaping Void's position isn't always readable, so there is a fallback to the known impact point.
- Screenshots can't be judged by the script; they are described above by eye.
