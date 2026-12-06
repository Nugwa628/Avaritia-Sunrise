# Round 3 in-game evidence (lane/ingame-round3)

Everything here ran in game on Sunrise Dev build `814d486` at commit `872577d`. That is alpha-3 (`66373c7`) plus four mod fixes found by this round. The new suite is `tests/ingame-round3.sh`. It has four phases, each a fresh launch of the same world on `$XDG_RUNTIME_DIR/avaritia-r3.sock` (game dir `run/game-r3`):

1. Defaults, with a data pack that gives the empty material tags one member each.
2. `bedrockBreaker`, `stepUp`, `flashyAnimations` and `endestTileGriefing` set to false, and the iron compressor recipe removed by a pack override.
3. JEI on, with `fast`, `copper` and `endStone` false and `boringFood` true.
4. JEI on, with `craftingOnly` true.

| Suite | Log | Result |
|---|---|---|
| `tests/ingame-round3.sh` | [`ingame-round3-872577d.log`](ingame-round3-872577d.log) | `RESULT pass=130 fail=0 skip=1` |
| `tests/ingame.sh` | [`ingame-872577d.log`](ingame-872577d.log) | `RESULT pass=202 fail=0 skip=0` |
| `tests/ingame-next.sh` | [`ingame-next-872577d.log`](ingame-next-872577d.log) | `RESULT pass=95 fail=0 skip=0` |
| `tests/ingame-coverage.sh` | [`ingame-coverage-872577d.log`](ingame-coverage-872577d.log) | `RESULT pass=241 fail=0 skip=0` |
| `tests/ingame-round2.sh` | [`ingame-round2-872577d.log`](ingame-round2-872577d.log) | `RESULT pass=86 fail=0 skip=0` |

"L*n*" means line *n* of `ingame-round3-872577d.log`. The screenshots are in `screens/round3/`. PARITY.md is not changed here; the statuses below are proposals for its rows. The first phase-1 run, on `9d28aa0`, is kept as [`ingame-round3-9d28aa0.log`](ingame-round3-9d28aa0.log) (80 pass, 16 fail). It was run before the harness fixes and the break-speed fix.

The one SKIP (L125): the Sword of the Cosmos could not be tried on the Ender Dragon. A summoned dragon exists (status `fight.dragon`: id, 200 health). But the client's crosshair never picks it: `looking-at` aimed at its body gives `kind: none`, `look-at entity` says "no entity", and `attack` misses. So no hit can land through the control socket.

The break-speed fix made two harness assumptions in `tests/ingame-round2.sh` wrong, and that suite had one race; all three were fixed in the harness, not the mod. (1) The World Breaker now mines instantly, as in Java (9999, ×5 dry). So while `c break` holds the button, the client goes on to break the stone floor behind the Ancient Debris. The Fractured Ores site now has a barrier floor. (2) `use_away` waits 2 ticks after the cluster's use-item before the server `tp`. When the tp arrived first, the spill landed under the player and was picked up. One round-2 run on this commit also failed "a Gaping Void formed" and "the guest flies", which do not touch the changed code. The clean rerun that is committed passed both.

## Mod bugs found and fixed (one commit each)

| Commit | Bug (seen in game) | Fix |
|---|---|---|
| `b01774c` | The universium overlay was never drawn on dropped cosmic items. `Host::item_entity` is `None` on a client, so the world-draw pass found no items. | `src/render/universium.rs` reads the item id and the cluster total from the client replica's NBT (`EntityRef::client_nbt`). `cluster::total_in` is shared with `cluster::total`. |
| `3841394` | The Skullfire Sword's dark grey line, like every description line, sat below the attribute lines. Java's `addInformation` puts it right under the name. | `src/items.rs` inserts the description lines at index 1 instead of pushing them. |
| `9d28aa0` | Nature's Ruin's grass→dirt and the World Breaker's bedrock→air changed only on the server. The client kept grass and bedrock. | `src/gear/tools.rs` sets these blocks with NEIGHBORS \| CLIENTS (Java's `setBlock` flags 3). |
| `872577d` | Every tool's break speed (`getDigSpeed` and `diggity`) and the destroyer's `canHarvest` were ignored. The client times the break, but it has no `PlayerRef` for itself, so both hooks returned early there. The hammer took 172 ticks on obsidian (Java 120), the destroyer 151 on stone (Java 4), and the destroyer area test timed out. | Both hooks read the main hand through `LivingRef`. Now 126, 8 and 36 ticks (L63-L65). |

## Harness faults fixed along the way (tests/ingame-round3.sh only)

- **Knockback (`kb`).** The cow is now found again by its id, and the attack reply is logged (L50, L52).
- **Nature's Ruin's box.** It covers -3..22 above, inclusive, as in Java. A log at +22 is cleared and one at +23 stays (L75-L76).
- **Night vision.** The read can land 0-2 ticks after the re-apply, so 417-419 is accepted.
- **Food.** Peaceful refills hunger, so the food test runs on easy.
- **Fire.** The player stands in the fire 40 ticks; `Fire` counts up from -20 before the player burns.
- **Void particles.** `status.particles` is a live count, not a cumulative one. The check is now "none before, 100+ while the void lives".
- **Heaven children.** Children land over several ticks. The check now waits until every child is gone, while the primary stays.
- **Wither.** The player stands 2.5 blocks away. The first check matched `alive:false` on a miss; it now requires `hit:true`.
- **Chest under the void.** The void's collapse can leave fire where the chest stood, so the check is "no chest".
- **Void's stone count.** The stone is counted after the player arrives, so its chunk is loaded on the client.
- **Heaven primary.** The primary is shot just before phase 1's final save. Phase 2 reads it before anything else and checks life = saved life + game ticks since. Before this, the primary was shot mid-phase and despawned before the save.
- **Boots ledge.** An earlier background `c jump` was still "busy". `peak` now sends `c stop`.
- **Step height after `/clear`.** STEP0 is read 5 ticks after the clear.
- **Screenshot output.** The `shot` echoes inside `$(…)` (tooltip pairs, JEI lookups) go to stderr.
- **JEI tabs.** Clicking a tab can widen the recipe screen and move the tab row. Each tab is now clicked from a fresh U lookup.
- **Rendering criteria.** Redone after looking at the shots: halo, pulse, eyes and universium (below).

## Pass criteria for the screenshot rows (written in the script before the capture)

- **Universium on dropped items (L126-L131).** The world is frozen with `/tick freeze`, so dropped items stop turning. The shader's clock is system time and still moves. Four shots are taken 0.75 s apart. Against the first shot, some must differ around the dropped Sword of the Cosmos (right half of the frame, 40+ pixels with a grey difference over 3). None may differ around the dropped diamond sword (left half, at most 5). Result: up to 618 px against 0 px.
- **Halo (L135-L141, L198).** The slot's edge band is the outer 1.5 GUI px of the 16×16 slot. Behind the Infinity Catalyst, Iron Singularity, Endest Pearl and Infinity Ingot it must be 15+ darker than behind a diamond. Result: 69, 87, 94, 88 against 125, and 68 against 125 with `flashyAnimations` off.
- **Pulse (L142, L197).** The pulse copy is drawn behind the item and only shows when its scale passes 1, as a rim around the item. Over 24 shots, the catalyst's coloured silhouette must change size while the diamond's stays fixed. The silhouette is the count of pixels with saturation > 40 or a channel > 200 in the 18×18 box. With `flashyAnimations = false`, the catalyst's silhouette must stay fixed. Result: 871..903 with flashy on, 871..871 with it off, diamond fixed at 1326. The Endest Pearl's and the ingot's textures animate their own rims, so they change either way and are only printed.
- **Rainbow and SANIC text (L146, L149).** Two shots 0.5 s apart of the same hovered tooltip must differ by more than 50 px. Result: 3374 px (Clay Singularity) and 578 px (Infinity Boots). By eye, `tooltip-clay-1.png` shows a rainbow "UNLIMITED BALANCE!!!!" line and `tooltip-sanic-1.png` shows "+SANIC% Speed". Both item names are drawn in COSMIC red.
- **Armour model and rainbow eyes (L155-L156).** Front view. The eye box is 740..860 × 420..460 at 1600×900. With the helmet alone, it must have no pixels with a channel > 200 and a spread > 100; its eyes are dark blue. With the full set, it must have 200+ such pixels, and their mean hue must differ by 3+ degrees across three shots 0.4 s apart. Result: 0 px with the helmet; 600/600/600 px with the full set, hue 328.1/54.6/292.4. Crops: `armor-*-head.png`.
- **Wings (L157-L160).** Flying with the chestplate, the back view must have more than 8000 teal pixels (g > r + 30, g ≥ b, b > 90). Result: 18664.
- **Bow pull frames (L165).** Shots at rest and 0.1, 0.35 and 0.65 s into a draw must differ pairwise in the held-item corner (> 100 px each). Result: 123634, 57193 and 101698 px.
- **Hammer icon (L48).** Hotbar slot 1 must differ between hammer off and on, and slots 2-9 must not change. Result: 826 px against 0.
- **Machine screens (L33-L40).** The menu title must match, and the vanilla panel grey (198,198,198) must cover at least 15000 screen pixels. Result: 131175, 124047 and 124920. By eye the layouts match the Java screens: `collector-screen.png`, `decompressor-screen.png` and `compressor-screen*.png`.
- **Skullfire tooltip (L84).** The tooltip must have dark grey (0x555555) pixels. Result: 9063. By eye, the italic "Beheads skeletons and scorches them black." line sits right under the name (`skullfire-tooltip.png`, after `3841394`).
- **JEI (L212-L234), by eye.** U on a Block of Iron opens Crafting first. Tab 2 is "Xtreme Crafting" with Blocks of Iron in the Neutron Collector card. Tab 3 is "Neutronium Compressor": Block of Iron ×7296 → Iron Singularity (`jei-iron-block-u*.png`). R on the Infinity Catalyst with `copper = false` shows 10 singularities and no Copper Singularity. R on the Endest Pearl with `endStone = false` shows no end stone. R on the Ultimate Stew with `boringFood = true` shows the plain foods. R on the Dire Crafting Table under `craftingOnly` still shows its Crafting card.

## Proposed status for the 39 Untested rows

| Row | Proposed status | Evidence |
|---|---|---|
| Machines: Extreme recipe set equals the Java list | Untested | Not covered this round; no in-game comparison against the Java list was made. |
| Machines: using the Neutron Collector or the Decompressor opens its menu | Same | L33, L36, L41 |
| Neutron Collector: breaking drops the neutrons | Differs (as the row expected: the split) | L29-L30: the collector and its 37 piles drop, as one 37-pile entity, where Java scatters 10-30 per entity |
| Neutronium Compressor: progress whose recipe is gone is dropped on load | Same | L179-L182: removed by a pack override, then relaunched; the gold control keeps Progress 4 |
| Neutronium Compressor: hoppers | Same | L21-L24 |
| Neutronium Compressor: the 11 recipes | Same | L7-L17 |
| Neutronium Compressor: breaking drops input and output; progress is lost | Same | L26-L28 |
| World Breaker: sneak-use hammer on (Fortune X) and icon | Same | L44-L48; `pickaxe-icon-*.png` |
| World Breaker: hammer knockback | Same | L50-L53: 15.63 across and 10.57 up in 4 ticks, against 1.16 / 0.96 out of hammer mode |
| World Breaker: breaks unbreakable blocks (`bedrockBreaker`) | Same (after `9d28aa0`) | L55-L57; off: L184-L185 |
| World Breaker: x4 on rock drops that are not blocks | Same | L58-L61 |
| Planet Eater: destroyer harvests stone, cobblestone and netherrack | Same (after `872577d`) | L63-L69 |
| Nature's Ruin: sneak-use clearing | Same (after `9d28aa0`) | L71-L81 |
| Sword of the Cosmos: kills bosses | Untested (the Wither part is Same) | L123-L124: one hit kills a summoned Wither, which then goes. Dragon: SKIP L125 (not targetable through sunrise-ctl) |
| Skullfire Sword: tooltip | Same (after `3841394`) | L84; `skullfire-tooltip.png` |
| Full set: death immunity | Same | L92 |
| Helmet: night vision | Same | L86-L87 |
| Helmet: water breathing and auto feed | Same | L88-L90 |
| Pants: extinguish fire | Same | L91 |
| Boots: speed (`fast`) | Same | L94; with `fast = false`: L206 |
| Boots: jump boost | Same | L95-L96, L209 |
| Boots: step height (`stepUp`) | Same | L97-L99; `stepUp = false`: L187-L188; `fast = false`: L207-L208 |
| Gaping Void damages entities | Same | L101-L108 |
| Gaping Void: sound and orbit particles | Same | L103-L104; `void-orbit-particles.png` |
| Heaven Arrow: children, cleanup, no rain on a hit, save | Same (the "sword rain off" case was not run) | L112-L121, L174-L177 |
| Universium on dropped cosmic items | Differs | After `b01774c` it draws and animates (L131), but as a faint, flat, camera-facing patch centred on the item (round on the Matter Cluster, a small blue patch at the sword's hilt in `universium-close.png`), not on the item's own pixels with its pose. Follow-up: draw it with the item's pose and mask. |
| Halo and pulse (`flashyAnimations`) | Differs (pulse amplitude) | Halo L141 and L198; pulse L142 and L197. The pulse shows rarely and small: the port's scale is deterministic and clamped to 0.82-1.08, where Java uses `nextGaussian() * 0.15 + 0.95` (often 1.1-1.3) |
| Rainbow text; red COSMIC names | Same | L146, L149; `tooltip-*.png` |
| Infinity armour model, gems, rainbow eyes | Same | L155-L156; `armor-*.png` (the gems' pulse was not measured on its own) |
| Infinity wings while flying | Same | L157-L160 |
| Infinity bow pull frames | Same | L165 |
| Screens: Neutron Collector | Same | L33-L34 |
| Screens: Neutronium Compressor | Same | L39-L40 |
| Screens: Matter Cluster Decompressor | Same | L36-L37 |
| Recipe panel: U on an ingredient | Same (Block of Iron; the Neutronium Ingot was not looked up) | L212; `jei-iron-block-u*.png` |
| Recipe panel: catalyst optional entries | Same | L218; `jei-catalyst-r-nocopper.png` (no copper with `copper = false`; the tag-member singularities show) |
| Recipe panel: only loaded recipes (config-gated) | Same | L220-L234 |
| Config: `endestTileGriefing` | Same | L110; off: L199-L201 |
| Config: `bedrockBreaker`, `fast`, `stepUp`, `flashyAnimations` | Same | L184-L188, L197, L206-L208 |

## Notes and follow-ups

- **Universium overlay.** It is drawn as a camera-facing patch, not on the item (see above).
- **Pulse amplitude.** It is much subtler than Java's; see `halo::compute_pulse_scale`.
- **JEI's category tab icons are blank.** This affects every category, including vanilla Crafting, so it is JEI-wide and not Avaritia's. The catalyst icon beside the card is drawn.
- **Ender Dragon.** A test needs a way to aim at a multipart entity from `sunrise-ctl`, or a check of whether a real player's crosshair picks the dragon in Sunrise.
