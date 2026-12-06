# Draft Sunrise Engine Issue: A use started by `LivingRef::start_using_item` on the server is never released by the player's client

> **Status (2026-12-06):** shelved, not filed. No PARITY row depends on it any more (the bow and sword use the game's own item use). Related but different: sunrise#7155 / PR #7831 (stop a use without releasing it).

> **Status:** Draft only (not filed). Prepared during the Avaritia 1.100 port against Sunrise Dev
> `814d486a73389a36d02a4e5b1e04e43edd13a439`. No existing Sunrise issue found for this in the pin's docs
> (`docs/modding/src`, `ROADMAP.md`, `nightly-notes.md`). Before filing, check the mod-side alternative at the end:
> it may make this a documentation issue only.

## Summary

`LivingRef::start_using_item` documents that "A player's client lets go of a use whose button isn't down, as in
vanilla (`Minecraft.handleKeybinds`), so that use lasts until its next tick, which releases it"
(`sunrise-mod-vocab/generated/mod_api_generated_host.rs:4813-4826`; engine side
`crates/sunrise-gameplay/src/game/modding/native_living_writes.rs:195-218`). In game the client never released such a
use: the server's use ran on until the hotbar slot changed, so `release_using` / `living_entity_use_item_stop` never
fired from the button.

## Observed

Single-player world (integrated server), `tests/ingame-next.sh`'s setup, Avaritia before commits `0e6e497` and
`8d9105c`:

- Longbow of the Heavens: `use_item` (server side) calls `LivingRef::new(e).start_using_item(h, hand)` and returns
  `Some(InteractionResult::Consume)` on both sides; `use_duration` answers 13; `on_use_tick` fires at `remaining == 1`
  and sets `set_item_use_remaining(13)` (rapid fire). After a 0.8 s hold arrows kept coming for minutes, until the
  hotbar slot changed.
- Sword of the Cosmos: the same `start_using_item` from `use_item` for its block; one right click left it blocking every
  hit until the hotbar slot changed.

Our reading: the client's `use_item` answered `Consume` without starting a use, so the local player has no use in
progress and `handleKeybinds` has nothing to release; the server's use flag isn't adopted as the local player's own
use (vanilla's `LivingEntity.onSyncedDataUpdated` on `DATA_LIVING_ENTITY_FLAGS` would set `useItem` from it).

## Requested

1. Make the documented contract hold: when the server starts a player's use, the player's client adopts it (vanilla's
   synced living flag, `useItem` from the hand) so `handleKeybinds` releases it when the button is up and sends
   `RELEASE_USE_ITEM`; or
2. Failing that, a server-side signal that the player's use button came up (or a `use_released` hook) for uses the
   client doesn't know of, and a doc correction on `start_using_item`.

## Minimal repro

1. An `ItemPart` with `use_duration` 72000 and `use_item` that, on `HostSide::Server`, calls
   `LivingRef::new(player).start_using_item(h, event.hand)` and returns `Some(InteractionResult::Consume)` on both
   sides; `release_using` logs.
2. In single player, hold use for 1 s and let go.
3. Expected: `release_using` logs within a tick of letting go. Actual: nothing; `living_is_using_item` stays true on the
   server until the hand's item changes.

## Current workaround (Avaritia)

`src/gear/mod.rs` (`note_use_click`, `use_still_held`, `HELD_USE_SILENCE = 8`): every use click is noted; a held client
repeats it every 4 ticks (`Minecraft.rightClickDelay`). `on_use_tick` releases the use with
`LivingRef::release_using_item` after 8 ticks without a click. A use thus ends up to 8 ticks late, and a client that
lags more than that drops a held use.

## Mod-side alternative to try first (Untested)

`use_duration`'s doc (`sunrise-mod-vocab/src/hooks/use_duration.rs:4-11`) says a mod's own item with no consumable,
`blocks_attacks` or kinetic weapon that answers above 0 "is used over time on a right click, as an `Item.use` that
calls `startUsingItem`, until it is let go", on both sides. If the bow and sword leave `use_item` unanswered (`None`) and
the bow keeps a long `use_duration` (72000, firing every 13 ticks of it in `on_use_tick` instead of resetting the
remaining time), the client predicts the use and sends the release itself; `release_using` / `on_stop_using` then end
it. If that works in game, this draft becomes a doc fix for `start_using_item` only.
