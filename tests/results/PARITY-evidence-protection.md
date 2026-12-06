# Proposed PARITY rows: protection lane

Branch `lane/protection` on Sunrise Dev 814d486. **No in-game run** (another lane owns the client); everything that
needs the game is **Untested**. Evidence: the pinned engine and SDK source (file:line below), `cargo test` (the
`protection::tests::*` unit tests of the pure rule) and `cargo sunrise-mod build` (no warnings).

These rows replace the alpha3 row "Area breaks, felling and grass conversion respect break vetoes", the alpha5 row
"Gaping Void destruction respects the thrower's break vetoes" and the alpha3 row "Breastplate: removes negative
effects". The coordinator merges them into PARITY.md.

| Area | Feature | Status | Notes |
|---|---|---|---|
| Infinity tools | Area breaks, felling, grass conversion and the bedrock breaker respect break vetoes and spawn protection | Differs (Untested in game) | Reason: protection. Java breaks and converts without asking. Here every secondary break goes through `PlayerRef::destroy_block` (player checks and `break_block` vetoes); the axe's grass swap and the bedrock breaker's single-block removal ask `PlayerRef::break_canceled` first. Vanilla spawn protection is asked before all of them (`src/protection.rs`, `DedicatedServer.isUnderSpawnProtection`): dedicated server only, ops exempt, nothing protected while the op list is empty or `spawn-protection` <= 0, a square of the radius on x/z around the world spawn in the spawn's level. Sunrise has no public ask for it (`docs/issues/spawn-protection-query.md`); the rule is rebuilt from `Host::dist`, `LevelRef::respawn_data`, and the server's own `server.properties` and `ops.json`. |
| Entities | Gaping Void destruction and collapse respect the thrower's break vetoes and spawn protection | Differs (Untested in game) | Reason: protection. Java's void breaks without asking. Each block of the periodic destruction and of the collapse blast is checked with the thrower's `break_canceled`, which now asks spawn protection first (same rule as above). A void with no thrower here breaks nothing itself; its collapse is then an ordinary explosion. |
| Infinity armour | Breastplate: removes negative effects | Same (Untested in game) | Every tick it removes each active effect whose registered category is Harmful (`EffectKey::category`, `MobEffect.getCategory`), as Java's `Potion.isBadEffect` loop, other mods' harmful effects included. The earlier fixed vanilla list is gone: the API has had the category read at this pin. |
| Engine | Spawn protection ask for a connected player | Workaround | `PlayerRef::destroy_block`/`break_canceled` skip spawn protection by design (`ref/sunrise/docs/modding/src/how-to/entities/breaking-as-a-player.md:8-10`; engine test `native_player_break.rs:229-245`); `ActionRefused::Protected` exists for fake players only (`sunrise-mod-vocab/src/backend.rs:25-28`). Workaround reads `server.properties` and `ops.json` from the dedicated server's working folder (the engine reads the same relative paths: `dedicated/mod.rs:338`, `:470`). Draft issue: `docs/issues/spawn-protection-query.md`. |
| Engine | Release of a server-started item use (bow, sword block) | Workaround | `docs/issues/server-started-use-release.md`. The 8-tick click heartbeat of `0e6e497`/`8d9105c` stays. The draft names a mod-side alternative to try in game first (no `use_item` answer, long `use_duration`). |

## Spawn protection: the rule and where it comes from

- Engine rule at the pin: `ServerGame::spawn_protection_for` + `under_spawn_protection`
  (`crates/sunrise-gameplay/src/game/network/lan_actions/packets_server.rs:1550-1568`) and `CommonGame::spawn_protects`
  (`crates/sunrise-gameplay-common/src/game/network/lan_actions/packets.rs:13-21`): dedicated only, radius > 0, ops
  list non-empty, player not an op, `max(|dx|, |dz|) <= radius`.
- One deliberate difference from the engine: the engine tests the player's dimension against `minecraft:overworld`; the
  port tests the level against the respawn data's own level, as 26.3 vanilla's `RespawnData` carries one
  (`level.dimension() != respawnData.dimension()`). The two agree unless `/setworldspawn` was run outside the Overworld.
  That vanilla line is from memory of the 1.21.9+ source, not checked against a decompile in this lane.
- Unit tests (`src/protection.rs`): the square at any height, the radius edge, no ops / op / radius 0 or negative,
  another level, no spawn yet, far coordinates without overflow, `server.properties` parsing (default 16, `=`/`:`
  separators, comments, last line wins, bad number → default), `ops.json` UUID parsing.
