# Proposed PARITY rows: alpha.3, the Infinity gear

Branch `lane/alpha-3-gear` on Sunrise Dev 814d486. **No in-game run.** The game was not launched for this
lane (another lane owns the client). The rows below rest on the Java source read line by line, `cargo test`
(35 tests, all passing; the `gear::*` tests are named per row) and `cargo sunrise-mod build` (no warnings).
Anything that needs the game is **Untested**.

These rows replace PARITY.md's rows 70–93 (Infinity tools, Infinity armour) and add the rows marked *new*. The
coordinator merges them into PARITY.md.

## Corrections to the current rows

- Row 71 says "7x7 area break". The Java is much larger. Range 8 gives `-8..8` across. When a side face is hit it
  goes from 1 below to 13 above the origin (16 × 15 × 16). When the top or bottom face is hit it is a 16³ cube
  (`breakOtherBlock`, `removeBlocksInIteration`'s exclusive ends). The destroyer is the same. This is checked by
  `gear::area::tests::hammer_on_a_side_reaches_up_not_down` and `hammer_on_top_or_bottom_is_a_cube`.
- Row 92 groups the boots' speed (`fast`) and jump. The jump boost does not depend on `fast`
  (`InfinityArmorRuntimeHandler.jumpBoost`).
- Row 93's `stepUp` does not turn the step assist off in Java. It only puts the 0.5 step height back when the
  boots come off. With `stepUp` false the 1-block step stays after the boots are removed. The port keeps this.

## Rows

| Area | Feature | Status | Notes |
|---|---|---|---|
| Infinity tools | World Breaker (pickaxe): mining level and speed | Untested | `gear::tools::break_speed`: the tool's 9999 where effective, 6 elsewhere, 5 in hammer mode. Then ×5 off the ground, ×5 out of water (the Java condition), ×0.5 in hammer mode. Pure part: `gear::area::tests::dig_speeds`. |
| Infinity tools | World Breaker: hammer mode, toggled by sneak-use (Fortune X restored) | Untested | `custom_data.hammer` as Java's NBT. The `custom_model_data` flag switches to the hammer icon (`assets/avaritia/items/infinity_pickaxe.json`). Pure part: `gear::tests::sneak_use_toggles_the_mode_flag`. |
| Infinity tools | World Breaker: hammer area break (16 wide, 15 up from a side or 16³ from the top or bottom) | Untested | `gear::tools::break_block` → `area_break`. Each block is broken with `PlayerRef::destroy_block` when it is in `#avaritia:hammer_mineable` and the player can harvest it. Shape: `gear::area::tests::*hammer*`. |
| Infinity tools | Area breaks' drops come out as Matter Clusters at the mined block | Untested | *new.* `block_drops` keeps the drops during the break. `gear::cluster` packs them (64×256 a cluster) into Java's `clusteritems` layout in `custom_data`. Pure part: `gear::cluster::tests::*`. Opening clusters is alpha.2's. |
| Infinity tools | World Breaker: hammer knockback (`hitEntity`) | Untested | *new.* `Pickaxe::hurt_enemy` pushes `(-sin yaw·5, 2, cos yaw·5)` unless the victim wears full Infinity. Pure part: `gear::area::tests::luck_and_knockback`. |
| Infinity tools | World Breaker: breaks unbreakable blocks (`bedrockBreaker`) | Untested | `gear::tools::left_click_block` handles a survival left click on bedrock or an end portal frame (in the hammer tag, with no destroy progress). It drops the block's item and sets air. In hammer mode it runs the area break, and the hammer area takes bedrock too, as in 1.7. |
| Infinity tools | World Breaker: ×4 on rock drops that are not blocks (`extraLuck`) | Untested | `gear::tools::block_drops` uses `#minecraft:mineable/pickaxe` for `Material.rock`. Pure part: `gear::area::tests::luck_and_knockback`. Fractured ores (`Config.fractured`, off by default) are not ported. |
| Infinity tools | Planet Eater (shovel): destroyer mode, its area, discards trash drops | Untested | `custom_data.destroyer`, destroyer icon, the same area as the hammer and the pickaxe's material list (as Java). Trash is `#avaritia:destroyer_trash` (dirt, sand, gravel, cobblestone, netherrack). |
| Infinity tools | Planet Eater: destroyer harvests stone, cobblestone and netherrack (`canHarvest`) | Untested | *new.* `gear::tools::harvest_check` with `#avaritia:destroyer_harvestable`. |
| Infinity tools | Nature's Ruin (axe): tree felling | Untested | `break_block` starts a `Felling`. Each world tick breaks one layer of logs and leaves, with a budget of 32 steps. A leaf reached from a log gets 3. It does not run while sneaking. Bounded where Java is not: at most 256 blocks per level per tick (the rest carry over in order), 35 blocks taxicab from the origin and 4096 queued positions. Java's step rule lets an alternating log-leaf run go on without end; trees whose logs are not reached through leaves fell the same (`a_tick_budget_keeps_the_trees_shape`, `a_log_leaf_checkerboard_stops_at_the_reach`, `a_felling_queues_at_most_its_visit_cap`). Pure part: `gear::area::tests::fells_a_trunk_and_leaves_near_it`, `the_step_budget_limits_a_long_log_line`, `leaves_reached_from_leaves_lose_steps`, `felling_ignores_other_blocks`. |
| Infinity tools | Nature's Ruin: sneak-use clears plants and wood around the player | Untested | *new.* Covers ±13 across, from 3 below to 22 above (`(int)` position). Grass becomes dirt. Drops come out as clusters. `#avaritia:axe_mineable` stands for 1.7's leaves, plants, wood and vine. Shape: `gear::area::tests::axe_clearing_area`. |
| Infinity tools | Area breaks, felling and grass conversion respect break vetoes | Differs | *new.* Reason: protection. Java's `removeBlocksInIteration` and the axe's grass swap break and convert without asking. Here every secondary break goes through `PlayerRef::destroy_block`, which runs the player's break checks and every `break_block` veto (protection mods). The axe's grass-to-dirt change first asks `PlayerRef::break_canceled` (`gear::tools::break_refused`). Spawn protection is still not applied: Sunrise 814d486 has no spawn-protection ask for a connected player (`ServerLevel.mayInteract` is checked only for a fake player's actions). |
| Infinity tools | Infinity tools do not lose durability | Untested | Unchanged: data (no max damage). |
| Infinity tools | Sword of the Cosmos: kills anything (execution) | Untested | `InfinitySword::hurt_enemy` uses `EntityRef::hurt` with `avaritia:infinity` and `f32::MAX`. That damage type is tagged to bypass invulnerability, armour, shield, effects, resistance, enchantments and cooldown; bypassing invulnerability also skips the totem. Java's `setHealth(0)` + `onDeath` has no API counterpart. Bosses (dragon phases, Wither spawn) are untested (see docs/engine-checks.md §5). |
| Infinity tools | Sword of the Cosmos: kills creative players, creative-kill advancement | Untested | `on_left_click_entity` hits a live creative player not in full Infinity with the same damage and awards `avaritia:creative_kill` (data: hidden challenge, `minecraft:impossible`). |
| Infinity tools | Sword of the Cosmos: a player in full Infinity takes 4 through armour | Untested | *new.* Uses `avaritia:infinity_hit` (armour and cooldown bypass only). Java's vampire (`Belmont`) fire variant is Blood Magic compat and not ported. |
| Infinity tools | Sword of the Cosmos: blocks damage while in use | Untested | 1.7's sword block is put back for this item (use: block animation, 72000 ticks). `gear::armor::incoming_damage` cancels every hit while blocking, and the sword does nothing to a blocking player. Blocking state comes from the player's last server tick (the hit's host can't read equipment). |
| Infinity tools | Sword of the Cosmos: death messages | Differs | *new.* The damage types' `message_id` is `infinity`, so `death.attack.infinity` with victim and killer. Java picks one of five variants (`.1`–`.4`) at random; data damage types can't. |
| Infinity tools | Sword of the Cosmos: tooltip shows an infinite attack damage line | Missing | The rainbow "+Infinity Attack Damage" line belongs to the rendering alpha (rainbow text). |
| Infinity tools | Longbow of the Heavens: rapid fire, no arrows needed | Untested | `gear::bow` starts use on use, with a 13-tick draw. On the last tick it fires and draws again. Release fires nothing (vanilla's release is cancelled). Power `(f²+2f)/3` with 12/13 drawn ≈ 0.899, never critical. Pure part: `gear::bow::tests::*`. |
| Infinity tools | Longbow of the Heavens: shoots heaven arrows | Differs | For now it fires a vanilla `minecraft:arrow` with 60 damage (+ Power level + 1), creative-only pickup, Flame 100 s fire, owner set and the 1.7 spawn offset and spread. Heaven arrows (sword rain, renderer) are the entities alpha's. Punch is not applied (26.3 reads knockback from the arrow's weapon). |
| Infinity tools | Skullfire Sword: skeleton kills drop a wither skull | Untested | `gear::sword::living_drops` needs a recent player hit and the killer holding the sword. Skeleton skulls become wither skulls; with none, one is added. |
| Infinity tools | Skullfire Sword: skeleton types option | Differs | The `Skeleton Types` option is not in the options file. The list is fixed to 1.7's default `EntitySkeleton`, i.e. `minecraft:skeleton` and `minecraft:wither_skeleton` (`gear::sword::tests::skeletons_are_the_1_7_entity_skeleton`). The Java sword has no fire or wither effect of its own: "scorches them black" is flavour text. |
| Infinity tools | Skullfire Sword: tooltip | Untested | *new.* The dark grey italic `tooltip.skullfire_sword.desc` (`items::tests::diamond_lattice_and_gear_have_no_line`). |
| Infinity armour | Full set: immune to damage except the infinity source | Untested | `gear::armor::incoming_damage` cancels everything but `avaritia:infinity*` for a player whose last server tick showed all four pieces. |
| Infinity armour | Full set: death immunity | Untested | `gear::armor::living_death`: cancelled and healed to max, except by the Infinity sword. |
| Infinity armour | Helmet: night vision | Untested | 419 ticks, ambient, re-applied every tick (`nightVisionLock` default). |
| Infinity armour | Helmet: water breathing and auto feed | Untested | Air 300 and `feed(20, 20)` every tick. |
| Infinity armour | Breastplate: removes negative effects | Differs | Every tick it removes the 26.3 vanilla harmful effects (a fixed list). The API has no public read of an effect's category, so other mods' harmful effects stay. |
| Infinity armour | Breastplate: creative flight | Untested | `PlayerRef::set_abilities`: `may_fly` and fly speed 0.1 while worn. The grant is recorded in persistent data (`avaritia:armor_flight`), so revocation survives a save. Removal clears flight except in creative or spectator. Java also forced fly speed to 0.05 for everyone else every tick; the port only resets it when it revokes its own grant. |
| Infinity armour | Pants: extinguish fire | Untested | Every tick while burning. |
| Infinity armour | Boots: speed (`fast`) | Untested | The client half of the local player's tick pushes 1.7's `moveFlying` at 0.15 (×1.1 flying, ×0.1 sneaking; back ×0.3, sides ×0.5) on the ground, flying or swimming. Flying with the breastplate, jump or sneak speeds the climb or fall ×1.6. Pure part: `gear::armor::tests::*`. |
| Infinity armour | Boots: jump boost | Untested | A `minecraft:jump_strength` +0.8 modifier on the boots (data) for Java's `motionY += 0.8`. It differs only on blocks with a jump factor (honey), where Java added 0.8 after the factor. |
| Infinity armour | Boots: step height (`stepUp`) | Untested | A transient `minecraft:step_height` modifier to 1.001 (0.501 sneaking) with `fast`. It is removed when the boots come off only with `stepUp` on (as in Java). |
| Infinity armour | Thaumcraft goggles, vis discount, Botania, GT hazmat | Missing | *new.* These are compat interfaces; no such mods exist on Sunrise. |

## Code-checked, not proposed as rows

- No durability loss: unchanged from alpha.1 (data).
- Draconic Evolution's per-stack config (`IConfigurableItem`) is not ported. Every value is Java's no-DE default:
  hammer range 8, destroyer 8, axe 13, execution on, creative bypass on, rapid fire on, sword rain on, night-vision
  lock on, both immunities on.
