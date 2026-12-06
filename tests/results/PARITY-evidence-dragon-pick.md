# Evidence: hitting the Ender Dragon with the Sword of the Cosmos (lane/dragon-pick)

Code-reading lane. The game was **not** launched; nothing here is an in-game result, so every behavioural statement is
**Untested** until a game lane runs the recipe in section 5. Engine source is Sunrise Dev `814d486a` (`ref/sunrise`, HEAD
`814d486a Merge pull request #7966`); all paths below are relative to `ref/sunrise/crates/`.

## 1. Conclusion

**Not Engine-blocked at 814d486 for picking or for landing a melee hit. The three round-4 symptoms are explained by the
diagnostic commands being blind to the dragon, not by the client being unable to pick it.** One real engine gap does sit behind
the PARITY row, but it is about the *execution*, not the pick:

| Symptom (round 4, `ingame-round4-7c24ace.log` L51-L55) | Explanation from the source | Verdict |
|---|---|---|
| `looking-at` gives `kind: none` at 7 pitches from 3 spots | `looking_at` only asks `mob_hit()`, which only searches `entities.mobs`; the dragon is `entities.dragon`, never in `mobs` | Instrument blind. Says nothing about the crosshair |
| `attack 263` gives `no entity 263` | `attack ID` (and `look-at-entity ID`) only search `entities.mobs` | Instrument blind. A part id would fail the same way |
| 3 real left clicks leave it at 200.0 | The client does pick dragon parts and sends them (section 2), and the server accepts a part's wire id (section 3). Why those three clicks did not land is **not determined by reading**: the geometry was marginal (section 4), and no instrument could tell a miss from a refusal | Unexplained. Needs the recipe's discriminators |
| (not seen yet) | Even a landed hit would not execute: `hurt_enemy`, where the port's sword kills, fires for mobs only (section 3.3) | **Engine gap**, separate from the pick; has a port-side workaround to try |

So: **Testable**, with a recipe (section 5) that does not use any id, aims at the body part from directly below, and reads the
dragon's health from the server's `status.fight`. The assertion "takes the dragon to 0 health" will probably **fail** even if
the click lands, for the section 3.3 reason; the recipe separates "click landed" (health drops by a small amount) from
"execution" (health 0). The PARITY row's "Not claimed Engine-blocked" stays right. Do not edit it from this lane.

## 2. How the client picks entities for the crosshair (question 1)

Yes, the multipart parts are included, and the main body (part 2) works like the others.

- `sunrise-client-gameplay/src/game/entities/pick_entity.rs:71` `crosshair_entity_hit` -> `compute_crosshair_decision` ->
  `collect_pick_candidates_within` (it sweeps the camera box along the ray, then calls `for_each_pickable_in_bounds`).
- `sunrise-client-gameplay/src/game/entities/pick_sections.rs:1472` `for_each_pickable_in_bounds` visits ordinary entities from
  the section storage, then **appends the live dragon's eight `EnderDragonPart` boxes** (`:1509`
  `d.part_geometry(i).1`), each with id `dragon_part_id(d.id, i)` = `dragon.id + 1 + i` (a wire id;
  `sunrise-gameplay-common/src/game/mobs/dragon_common.rs:266`). Without a wire id (`d.id == 0`, no remote) it falls back to
  `SPECIAL + i` (`dragon_common.rs:275`).
- Part boxes: `PART_SIZES` (`dragon_common.rs:278`: head 1x1, neck 3x3, **body 5x3**, three tail 2x2, wings 4x2) and
  `part_box` (`:761`): `x,z` +-`w/2` about the part, `y` from the part's `y` up by `h`. `place_dragon_parts` (`:101`) puts the body
  at the dragon's position +0.5 along its heading, so with the dragon at `(X, Y, Z)` the body box spans `y` in `[Y, Y+3]` and
  `x,z` within 2.5 of `(X,Z)` (+-0.5 for heading). The main entity box (`body_bounds`, 16x8) is **not** a pick target, only the parts.
- Client parts exist even with `NoAI`: `spawn_remote_dragon` places them at the spawn position
  (`sunrise-client-gameplay/src/game/mobs/dragon_client.rs:848`); the `NoAI` early-return in `tick_remote_dragon` only stops them
  from being re-placed (`:758-762`). The server does the same (`sunrise-gameplay/src/game/mobs/dragon.rs:3057`; `:2867` says
  `updateDragon` is skipped with NoAI).
- A dragon part is a valid attack target on the client: `crosshair_entity_hit` returns the part's wire id, `pickable` is false for
  it (no Pick Block), and `remote_start_attack_inner` attacks it anyway (`.../network/remote/interaction_actions_client.rs:440-444`):
  `attack_hit_distance(hit.point)` then `remote_attack_entity` -> `self.send(S::Attack(Attack { id }))`
  (`.../network/remote/attack_target_client.rs:36`).
- Reach: `entity_reach` is `entity_interaction_range`, default **3.0 in survival** (5.0 creative)
  (`sunrise-gameplay-common/src/game/items/held_items.rs:130`, `game.rs:3497`). The same value gates the pick, so the box
  must be within 3 blocks of the eye.
- The engine has crosshair fixtures for the parts (`sunrise-client/src/cut_layout/game/entities/crosshair_pick_tests.rs:399`,
  `dragon_parts`), so picking is covered by parity tests at the pin.
- Not in the way: the port registers no `client_attack_target` hook (`grep -rn ClientAttackTarget src` is empty), so
  `mod_attack_targets` (`interaction_actions_client.rs:435`) is a no-op and does not swallow the click.

## 3. What `sunrise-ctl attack` and `looking-at` look up (question 2) and the server path

### 3.1 Client-side ids: mobs only

- `looking-at`: `sunrise-client-gameplay/src/game/runtime/agent/mod.rs:540` `looking_at` reads the block hit and
  `self.mob_hit()` (`:551`). `mob_hit` is `client_mob_hit` (`player_client.rs:304`), which resolves the stored pick's id to an
  index in `self.common.entities.mobs` and returns `None` for anything else. The dragon (`entities.dragon`), crystals, boats,
  carts, frames and paintings are all invisible to it. Result: `kind: none` whatever the crosshair is on.
  `state.looking_at` is the same function (`:637`).
- `attack ID`: `agent/mod.rs:1478`: `entities.mobs.iter().find(|m| m.core.id == id).ok_or_else(|| format!("no entity {id}"))`
  (`:1488`). Same for `look-at-entity ID` (`:1436-1444`). So the server id 263, the client dragon id (the same number: the
  client dragon is created with `d.id = id as u32`, `dragon_client.rs:841`) and the part wire ids 264..271 all give
  `no entity N`. The ids are not the problem (client and server mob ids are the same numbers); the lookup table is.
- `entities` (`:785`) lists mobs, dropped items and orbs only. No dragon there either.
- The bare form `attack` (no id, `:1500-1510`) does a real left click (`agent_mouse` down/up) and then reports on `mob_hit()`
  (blind to the dragon), so use it, or `mouse left down/up`, for the swing and read the damage from the server.
- The only client-side readout of a dragon pick: the F3 overlay's "Targeted Entity" line, which does ask `dragon_hit()`
  (`sunrise-client-gameplay/src/game/interface/debug_lines_client.rs:34-70`, `:223`). `status.debug.overlay` reports whether
  F3 is on; the line itself is only in the screenshot, not in any JSON.

### 3.2 The server accepts a part's wire id

`Attack{id}` -> `guest_attack` (`sunrise-gameplay/src/game/network/lan_actions/interaction_server.rs:178`; single player's window
joins the integrated server "as a player through memory", `sunrise-gameplay/src/game/world/integrated.rs:1-4`, so this is its
path too):

1. `guest_target_box` (`:527`) resolves a dragon part id through `tracked_special_box` (`:553`;
   `dragon_common.rs:213`) for the border and attack-range checks (3.0).
2. `look_at_entity(gi, id, None)` (`:374`) re-aims the guest at the **centre of the part's box** (`:962-973`, "A dragon part or
   an end crystal"), so the server swing no longer depends on the client's exact aim.
3. `native_attack_entity` and the item's `on_left_click_entity` run first (`:236-237`), with the part's type,
   `minecraft:ender_dragon` (`modding/native_entity_base_server.rs:30`).
4. `g.attack()` (`:395`) -> `melee.rs:125` `attack_dragon` (`items/special_attacks.rs:22`): `server_dragon_hit`
   (`player_server.rs:599`) casts the re-aimed ray against `special_targets()` (`dragon_common.rs:36`; the **live** dragon's
   parts only) and calls `hit_special(id, amount, true, DamageKind::PlayerAttack, None)` (`:45`), `mobs/dragon.rs:1542`.

### 3.3 The execution does not reach the dragon (engine gap)

The port's sword kills in `ItemPart::hurt_enemy` (`src/gear/sword.rs:32-50`), guarded by `host.living(victim)`. In the engine
`hurt_enemy` is documented as "a player's hit landed on the **mob** `entity`" and is fired only from
`native_hurt_enemy_event(stack, index)` with a mob index (`native_hooks/mod_server.rs:761`; its one call site is
`weapon_hit(index: mob, ..)`, `items/mace.rs:391-409`, the mob attack path `melee.rs:136` `attack_mob`). `attack_dragon` never calls it
(`special_attacks.rs:22-57`). So a landed hit on the dragon is plain `PlayerAttack` damage with the sword's own attribute damage
(`data/avaritia/sunrise/item/infinity_sword.json:12`, base 1.0 on top of the player's), scaled to a part by
`reaches_base_check` (`dragon_common.rs`: parts other than head/neck take `damage / 4 + min(damage, 1)`), i.e. a
few hit points, not 200. (Quantities are from reading; **Untested**.)

Workaround to try in the port (not done here, no game): `on_left_click_entity` is told the blow on a dragon part before any damage
(`interaction_server.rs:236-237`, kind `minecraft:ender_dragon`), and `src/gear/sword.rs:56` returns `Flow::Continue` for
anything that is not a player. A branch for that kind could `EntityRef::hurt` the dragon (`Target::Dragon`, which the `/damage`
command already routes to `command_damage_dragon`, `administration/commands/world_cmds_server.rs:904`). Whether `entity_hurt`
reaches the same function for a mod's `EntityRef` (`modding/native_entity_invulnerable.rs:285` -> `hurt_target`) and whether
`host.entity(part_id)` resolves to the dragon or to a part are **Untested**; the host doc says "every kind that has no hurt path
yet refuses" (`sunrise-mod-vocab/src/host/entity_damage.rs`).

## 4. Why the round-4 clicks may have missed (geometry)

`tests/ingame-round4.sh:417-430`: dragon summoned at `(120.5, 103, 124.5)`, clicks from `(120.5, 100, 120.5)` yaw 0 at pitch
-20/-35/-50, eye `y = 101.62`, reach 3.0. With heading 0 the body box is `x` 118..123, `z` 121.5..126.5, `y` 103..106.

- pitch -20: reaches `y = 103` at 4.0 blocks: out of reach.
- pitch -35: bottom face at `t = 2.40`, `z = 122.47`: inside, **but only 0.97 from the front edge**; a heading of 180 moves the box
  `z` to 122.5..127.5 and this ray misses it by 0.03.
- pitch -50: bottom face at `t = 1.80`, `z = 121.66`: 0.16 inside the front edge; the same heading change misses it.

Also unverified: whether `tp @s 120.5 100 ...` leaves the player at `y = 100` (`--test-terrain`'s ground height was not read here),
and the sword's attack charge (attack speed 1.6, so about 12.5 ticks to full; clicks were 15+ ticks apart, which is fine).
The recipe below removes both: it stands under the body's centre, aims straight up and measures `y` from the game.

## 5. Recipe: a real left click on the dragon's body (question 3)

No engine change needed. No dragon part id is needed either; the click goes through the real pick. Routes considered:

| Route | Verdict |
|---|---|
| `attack <id>` / `look-at-entity <id>` with the server id, a client id or a part id | **No.** mob table only (3.1) |
| Real click aimed from directly below the body, `/tp` + `look 0 -90` | **Yes.** Used below |
| `/tick freeze` so the dragon holds still | Not needed: `NoAI:1b` already holds it (spawn placement, 2). Freeze also stops the server ticking the attack, so do not freeze while clicking |
| Perched dragon on the fountain | Not needed; also needs a fight and phases to be reached |
| Mod-side `PlayPacketRequest::Attack{entity: dragon_id+1+part}` (`sunrise-sim/src/mod_packet_builders.rs:152`) | Works in principle, but needs port test code; keep as a fallback |
| `damage @e[type=ender_dragon,limit=1] <n> <type> by @s` | Not melee, but `Target::Dragon` -> `command_damage_dragon` (`world_cmds_server.rs:904`): use it to separate "the damage type kills the dragon" from "the click lands" |

Observables, in order of cheapness: the dragon's health in `status` (`fight.dragon.health`, server value, as round 4's
`dragon()` helper reads it); `c state` `swings` (the swing count rises with every click); optional F3 + screenshot for
"Targeted Entity: minecraft:ender_dragon" (`key f3 tap`, then `shot`).

```bash
echo "== Sword of the Cosmos: a real click on the Ender Dragon's body (dragon-pick recipe)"
# Stand directly under the body's centre and look straight up: the body box is 5 wide and 3 high, so this is robust to the
# dragon's heading and to a few tenths of aim, and the bottom face is 1.38 blocks from the eye (reach 3.0, survival).
cmd "difficulty easy"; cmd "gamemode survival"; cmd "effect give @s resistance 600 4 true"
cmd "fill 100 100 100 140 130 140 minecraft:air"
tpp 120.5 100 124.5 0 0; w 20                        # land first, then read the real feet height
py=$(player position | python3 -c 'import ast, sys; print(ast.literal_eval(sys.stdin.read())[1])')
dy=$(python3 -c "print($py + 3.0)")                  # the body's bottom face 3.0 above the feet, 1.38 above the eye
cmd "summon ender_dragon 120.5 $dy 124.5 {NoAI:1b,PersistenceRequired:1b}"; w 20
dragon(){ c status | python3 -c 'import json, sys; d = (json.load(sys.stdin).get("fight") or {}).get("dragon"); print(d and "%s %s" % (d["id"], d["health"]))'; }
read -r did hp0 <<< "$(dragon)"
echo "  dragon: id ${did:-none}, health ${hp0:-none}, summoned at y $dy, player feet y $py"
hand avaritia:infinity_sword; tpp 120.5 "$py" 124.5 0 -90; w 20   # a full charge (about 13 ticks) before the first swing
sw0=$(c state | python3 -c 'import json, sys; print(json.load(sys.stdin)["swings"])')
shot dragon-below
c mouse left down >/dev/null; sleep 0.15; c mouse left up >/dev/null; w 25
read -r _ hp1 <<< "$(dragon)"
sw1=$(c state | python3 -c 'import json, sys; print(json.load(sys.stdin)["swings"])')
echo "  after one real click: swings $sw0 -> $sw1, health $hp0 -> ${hp1:-gone}"
cond "a real left click lands on the dragon's body (health drops)" "float('${hp1:-0}') < float('${hp0:-0}')" "health $hp0 -> ${hp1:-gone}, swings $sw0 -> $sw1"
# The execution: this is the engine gap in 3.3 (hurt_enemy hears mobs only). Expect a small drop, not 0, until the port's
# on_left_click_entity branch lands. Record the real number either way.
c mouse left down >/dev/null; sleep 0.15; c mouse left up >/dev/null; w 25
read -r _ hp2 <<< "$(dragon)"
echo "  after a second click: health ${hp2:-gone}"
cond "the Sword of the Cosmos takes the Ender Dragon to 0 health" "'${hp2:-0}' in ('0.0', '0', '')" "health $hp0 -> $hp1 -> ${hp2:-gone}"
# Not melee, but it separates 'the damage type kills it' from 'the click lands': one /damage with the sword's own type.
# cmd "damage @e[type=ender_dragon,limit=1] 1000000 avaritia:infinity_execution by @s"   # type id: see src/gear/sword.rs
cmd "kill @e[type=ender_dragon]"; cmd "difficulty peaceful"; cmd "kill @e[type=experience_orb]"; cmd "effect clear @s"; cmd "clear @s"
```

How to read the result:

- health drops and swings rise: pick, send and the server path work; the SKIP in `ingame-round4.sh` was the geometry and the blind
  instruments. If the second `cond` fails with a small `hp2`, record it as the section 3.3 engine gap (hit lands, no execution)
  and try the `on_left_click_entity` branch.
- swings rise and health stays 200.0: the click left the client. Take a screenshot with F3 on (`key f3 tap`): if "Targeted Entity" is
  missing, the pick failed, which would contradict section 2 and is then worth an engine issue with `dragon-below.png`;
  if it names `minecraft:ender_dragon`, the server refused (`guest_attack` returns `OutOfReach`/`InvalidTarget`, section 3.2);
  check `logs`.
- swings do not rise: the click was taken as something else (screen open, miss time, item use); read `input-log`.
- `$py` read at an unexpected height: the tp or terrain is off; the script uses the measured value, so only the print changes.

The snippet uses the helpers of `tests/ingame-round4.sh` (`cmd`, `c`, `w`, `tpp`, `hand`, `shot`, `player`, `cond`) and the
`dragon()` reader it defines; paste it in place of lines 412-440's inner block.
