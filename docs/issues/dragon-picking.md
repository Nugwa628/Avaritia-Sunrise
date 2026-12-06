# Draft Sunrise Engine Issue: the Ender Dragon is invisible to `sunrise-ctl` targeting and to `hurt_enemy`

> **Status (2026-12-06):** filed as https://github.com/sunrise-org/sunrise/issues/8279 (the agent-control half cross-references #7300 / #7940).

> **Status:** Draft only (not filed). Prepared during the Avaritia 1.100 port against Sunrise Dev
> `814d486a73389a36d02a4e5b1e04e43edd13a439`, from reading the source only (no game run; behaviour below is Untested in
> game). No existing Sunrise issue found for this in the pin's docs. Evidence and the test recipe:
> `tests/results/PARITY-evidence-dragon-pick.md`. The pick itself is **not** reported as broken.

## Summary

Two places treat "the entity a player hit" as "a mob", so the Ender Dragon (`entities.dragon`, eight `EnderDragonPart`s) and
End crystals are skipped, although the client's crosshair pick and the server's attack path do handle them:

1. `sunrise-ctl looking-at`, `state.looking_at`, `entities`, `attack ID` and `look-at-entity ID` only search `entities.mobs`.
   An agent facing the dragon's body reads `kind: none`, and `attack <server id>` answers `no entity <id>`.
2. The `hurt_enemy` item hook is documented as "a player's hit landed on the mob `entity`" and fires only from
   `weapon_hit(index)` for a mob. A melee hit on a dragon part reaches `attack_dragon` instead, which never tells `hurt_enemy`.
   A mod whose weapon acts in `hurt_enemy` (an execution, a lifesteal, a durability rule) is silent on the dragon.

## Observed at `814d486` (paths under `crates/`)

- `sunrise-client-gameplay/src/game/runtime/agent/mod.rs:551` (`looking_at` reads `mob_hit()`), `:785` (`entities_value`),
  `:1436-1444` (`look-at entity ID`), `:1478-1488` (`attack ID`: `entities.mobs.iter().find(..).ok_or("no entity {id}")`).
  `mob_hit` -> `client_mob_hit` (`sunrise-client-gameplay/src/game/player_client.rs:304`) keeps only ids found in `mobs`.
- The client does pick the dragon's parts: `sunrise-client-gameplay/src/game/entities/pick_sections.rs:1472-1514`; the F3
  "Targeted Entity" line asks `dragon_hit()` (`.../interface/debug_lines_client.rs:34-70`). So the agent API and the F3 overlay
  disagree about the same crosshair.
- Server: `sunrise-gameplay/src/game/items/special_attacks.rs:22-57` (`attack_dragon`) calls `hit_special` and the exhaustion
  and sweep tail but not `native_hurt_enemy_event` (`sunrise-gameplay/src/game/native_hooks/mod_server.rs:761`, called only from
  `weapon_hit`, `.../items/mace.rs:391-409`). The hook's declaration: `sunrise-mod-vocab/src/hooks/hurt_enemy.rs`.

## Requested

1. `looking-at` / `state.looking_at` also report the dragon part, a crystal, a boat, a cart, a frame, a painting or an armor
   stand under the crosshair: `{"kind": "entity", "entity": {"id": <wire id>, "type": "minecraft:ender_dragon", "part": 2, ...}}`
   (the pick already returns this: `crosshair_entity_hit`, `pick_entity.rs:71`).
2. `attack ID` and `look-at-entity ID` accept any id the pick can return, including a part's wire id (`dragon.id + 1 + i`), and
   `entities` lists the dragon, so that `attack` by the id `status.fight.dragon.id` + 1..8 works.
3. Either fire `hurt_enemy` for a landed hit on a dragon part (kind `minecraft:ender_dragon`, entity = the dragon's id), or say
   in the hook's doc that it hears mobs only and name the hook a mod should use for the rest (`on_left_click_entity` does hear
   dragon parts, `interaction_server.rs:236-237`).

## Minimal repro

1. Single player, `/difficulty easy`, survival, `/summon ender_dragon X Y Z {NoAI:1b}`, stand 1.4 blocks under its body and
   `look 0 -90`.
2. `sunrise-ctl looking-at` -> `kind: none`; the F3 overlay's "Targeted Entity" -> `minecraft:ender_dragon`.
3. `sunrise-ctl attack <status.fight.dragon.id>` -> `{"error":"no entity <id>"}`; a real click lowers the dragon's health.
4. A mod weapon with a `hurt_enemy` part: the part is never called for step 3's click, though it is for a zombie.

## Current workaround (Avaritia)

Real clicks with `mouse left down/up` and the server's `status.fight.dragon.health` as the only readout; the sword's kill on
the dragon is not implemented in `hurt_enemy`, only possible through `on_left_click_entity` (Untested).
