# Draft Sunrise Engine Issue: Ask spawn protection (`ServerLevel.mayInteract`) for a connected player and a position

> **Status (2026-12-06):** not filed; already covered by sunrise#8009 (`PlayerRef::may_interact`, claimed). Our use case is posted there: https://github.com/sunrise-org/sunrise/issues/8009#issuecomment-7456638293

> **Status:** Draft only (not filed). Prepared during the Avaritia 1.100 port against Sunrise Dev
> `814d486a73389a36d02a4e5b1e04e43edd13a439`. No existing Sunrise issue found for this in the pin's docs
> (`docs/modding/src`, `ROADMAP.md`, `nightly-notes.md`); the only Sunrise issue this repository tracks is
> sunrise#6131 (arrow template), which is unrelated.

## Summary

A mod that changes blocks on a player's behalf (area tools, vein miners, block swappers, a thrown entity's
destruction) can ask a player's break checks and `break_block` vetoes (`PlayerRef::break_canceled`), but not vanilla's
spawn protection. `PlayerRef::destroy_block` breaks inside it by design ("This is not a dig packet: there is no check
for spawn protection, reach or mining progress", `docs/modding/src/how-to/entities/breaking-as-a-player.md:8-10`). The
engine has the rule (`DedicatedServer.isUnderSpawnProtection`) but exposes it only through a fake player's
`perform_action`, which answers `ActionRefused::Protected` for the fake, not for a real player.

## Observed at `814d486`

- The engine's rule: `ServerGame::spawn_protection_for` and `under_spawn_protection`
  (`crates/sunrise-gameplay/src/game/network/lan_actions/packets_server.rs:1550-1568`), `CommonGame::spawn_protects`
  (`crates/sunrise-gameplay-common/src/game/network/lan_actions/packets.rs:13-21`). Inputs: `hub.spawn_protection`
  (from `server.properties`, `crates/sunrise-gameplay/src/game/interface/dedicated/mod.rs:1265`), `hub.ops`, the
  world spawn, and the dedicated role.
- Public API:
  - `PlayerRef::break_canceled` / `destroy_block`: no spawn protection (doc above; engine test
    `a_direct_break_ignores_spawn_protection_range_and_mining_progress`,
    `crates/sunrise-client/src/cut_layout/game/modding/native_player_break.rs:229-245`).
  - `PlayerRef::may_use_item_at`: `Player.mayUseItemAt` (game mode and `can_place_on`), not `mayInteract`.
  - `ActionRefused::Protected` (`sunrise-mod-vocab/src/backend.rs:25-28`): fake players only, judged for the fake's own
    UUID (never an op), so it can't answer for a real player and it performs the action when not refused.
  - No read of `spawn-protection`, of the op list's emptiness, or of `getSpawnProtectionRadius`.

## Requested API

One of, in order of preference:

1. `PlayerRef::may_interact(host, pos) -> Option<bool>`: `ServerLevel.mayInteract(player, pos)` in the player's level
   (`!server.isUnderSpawnProtection(level, pos, player) && worldBorder.isWithinBounds(pos)`), None for a stale handle,
   a client, or a player not here. Or a separate `is_under_spawn_protection(host, pos)` if the border should stay out.
2. Make `PlayerRef::break_canceled` (and optionally a flag on `destroy_block`) include it, as NeoForge mods get from a
   dig packet's `mayInteract` before `fireBlockBreak`.
3. At least `ServerHost::spawn_protection_radius() -> Option<i32>` (None off a dedicated server) and
   `ServerHost::has_operators() -> bool`, so a mod can rebuild the rule from `respawn_data` and
   `profile_permission_level`.

## Minimal repro

1. Dedicated server, `spawn-protection=16`, one op (`/op SomeoneElse`), world spawn at `0 64 0`; join as a non-op in
   survival.
2. A mod's `break_block` listener calls `player.destroy_block(host, [3, 64, 3], false)` for a neighbour of the dug block,
   or `player.break_canceled(host, [3, 64, 3])`.
3. Expected (as the player's own dig there): refused / `Some(true)`. Actual: the block breaks / `Some(false)`.

## Current workaround (Avaritia, `src/protection.rs`)

The mod rebuilds `DedicatedServer.isUnderSpawnProtection` from public parts: `Host::dist() == Dist::DedicatedServer`,
`LevelRef::respawn_data` (spawn and its level), and the dedicated server's own files in its working folder, which the
in-process native mod shares: `server.properties`' `spawn-protection` (read once, as the server reads it at start) and
`ops.json` (written by the server on every `/op` and `/deop`; re-read when its modification time changes). Fragile:
it depends on the working folder and the files' format, and misses a radius changed through a management API without
a restart.
