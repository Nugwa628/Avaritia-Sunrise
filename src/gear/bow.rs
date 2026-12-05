//! `ItemBowInfinity` (Longbow of the Heavens) without Draconic Evolution: rapid fire. Drawing it fires an arrow
//! every 13 ticks for as long as use is held, needing no arrows; letting go fires nothing.
//!
//! Each shot is an `EntityHeavenArrow` (`crate::heaven`): 60 damage, Power, Punch and Flame from the bow, sword
//! rain on (without Draconic Evolution `isBowSwordRainEnabled` is always true), creative-only pickup.

use mod_api::*;

pub(crate) struct InfinityBow;

/// `RAPID_FIRE_USE_DURATION`.
const RAPID_FIRE: i32 = 13;

/// `getDrawProgress(stack, useRemaining)` with rapid fire on.
pub(crate) fn draw_progress(use_remaining: i32) -> i32 {
    (RAPID_FIRE - use_remaining).clamp(0, RAPID_FIRE)
}

/// `fire`'s arguments for `heaven::fire`: the draw so far (`getDrawProgress`), sword rain (always on without
/// Draconic Evolution) and the bow's Power, Punch and Flame levels. Whether it is drawn far enough (`f < 0.1`) and
/// the damage (`60 + power + 1`) are `heaven::fire`'s.
pub(crate) fn shot(use_remaining: i32, power: i32, punch: i32, flame: i32) -> crate::heaven::Shot {
    let level = |l: i32| l.clamp(0, i32::from(u8::MAX)) as u8;
    crate::heaven::Shot {
        draw_ticks: draw_progress(use_remaining) as u32,
        sword_rain: true,
        power: level(power),
        punch: level(punch),
        flame: flame > 0,
    }
}

#[mod_api::sunrise_part]
impl ItemPart for InfinityBow {
    /// `onItemRightClick`: `setItemInUse` (no arrows needed).
    fn use_item(&self, host: HostSide, event: &mut UseItemEvent<'_>) -> Option<InteractionResult> {
        if let HostSide::Server(h) = host
            && let Some(e) = h.entity(event.player_entity_id as u32)
        {
            super::note_use_click(event.player_entity_id as u32);
            let _ = LivingRef::new(e).start_using_item(h, event.hand);
        }
        Some(InteractionResult::Consume)
    }

    fn use_duration(&self, _host: &dyn Host, event: &mut UseDurationEvent<'_>) {
        event.duration = RAPID_FIRE;
    }

    fn use_animation(&self, _host: &dyn Host, event: &mut UseAnimationEvent<'_>) {
        *event.animation = UseAnimation::Bow;
    }

    /// `onUsingTick`: on the last tick of a draw, fire and draw again.
    fn on_use_tick(&self, host: HostSide, event: &mut OnUseTickEvent<'_>) {
        let HostSide::Server(h) = host else { return };
        let Some(id) = event.entity else { return };
        let Some(e) = h.entity(id as u32) else { return };
        // The client doesn't know of this use (only the server starts it), so it never sends the release: the use
        // ends here once its clicks stop. Without this the bow fired on until the hotbar slot changed.
        if !super::use_still_held(id as u32) {
            let _ = LivingRef::new(e).release_using_item(h);
            return;
        }
        if event.remaining != 1 {
            return;
        }
        fire(h, e, event.stack, event.remaining);
        let _ = LivingRef::new(e).set_item_use_remaining(h, RAPID_FIRE);
    }
}

/// The vanilla bow's own release (`BowItem.releaseUsing`) must not fire as well: Java's `onPlayerStoppedUsing`
/// fires only with rapid fire off.
pub(crate) fn use_item_stop(event: &mut LivingEntityUseItemStopEvent<'_>) -> Flow {
    match super::keys() {
        Some(k) if event.stack.item() == k.bow => Flow::Cancel,
        _ => Flow::Continue,
    }
}

/// `fire`: one heaven arrow (which plays the bow sound itself).
fn fire(host: &mut dyn ServerHost, shooter: EntityRef, stack: &ItemStack, use_remaining: i32) {
    let level = |id| super::enchantment_level(stack, id);
    let shot = shot(use_remaining, level("minecraft:power"), level("minecraft:punch"), level("minecraft:flame"));
    let _ = crate::heaven::fire(host, LivingRef::new(shooter), shot);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rapid_fire_shot_maps_the_bow_onto_heaven_arrows() {
        // Fired at `count == 1`: 12 of 13 drawn, never a full (critical) draw.
        let s = shot(1, 0, 0, 0);
        assert_eq!(s.draw_ticks, 12);
        assert!(s.sword_rain);
        assert_eq!((s.power, s.punch, s.flame), (0, 0, false));
        let f = crate::heaven::draw_strength(s.draw_ticks).unwrap();
        assert!((f - 0.8994).abs() < 1e-3, "{f}");
        assert_eq!(shot(13, 0, 0, 0).draw_ticks, 0, "not drawn");
        assert_eq!(crate::heaven::draw_strength(shot(13, 0, 0, 0).draw_ticks), None);
        assert_eq!(shot(0, 0, 0, 0).draw_ticks, 13);
    }

    #[test]
    fn a_use_counts_as_let_go_after_eight_silent_ticks() {
        // Clicks come every 4 ticks while the button is down.
        assert!(super::super::held_after(4));
        assert!(super::super::held_after(super::super::HELD_USE_SILENCE));
        assert!(!super::super::held_after(super::super::HELD_USE_SILENCE + 1));
    }

    #[test]
    fn enchantments_carry_over() {
        let s = shot(1, 5, 2, 1);
        assert_eq!((s.power, s.punch, s.flame), (5, 2, true));
        assert_eq!(crate::heaven::arrow_damage(s.power), 66.0);
        assert_eq!(crate::heaven::arrow_damage(0), 60.0);
        let s = shot(1, 1000, -3, 0);
        assert_eq!((s.power, s.punch, s.flame), (255, 0, false));
    }
}
