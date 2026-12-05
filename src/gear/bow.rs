//! `ItemBowInfinity` (Longbow of the Heavens) without Draconic Evolution: rapid fire. Drawing it fires an arrow
//! every 13 ticks for as long as use is held, needing no arrows; letting go fires nothing.
//!
//! Java fires an `EntityHeavenArrow` (its sword rain, its own renderer). Those are the entities alpha's; until then
//! the bow fires a vanilla arrow with the heaven arrow's base numbers (60 damage, creative-only pickup), so the bow
//! works. The swap to the heaven arrow happens in `spawn_arrow` alone.

use mod_api::*;

pub(crate) struct InfinityBow;

/// `RAPID_FIRE_USE_DURATION`.
const RAPID_FIRE: i32 = 13;

/// `getDrawProgress(stack, useRemaining)` with rapid fire on.
pub(crate) fn draw_progress(use_remaining: i32) -> i32 {
    (RAPID_FIRE - use_remaining).clamp(0, RAPID_FIRE)
}

/// `fire`'s power: `f = j / 13; f = (f² + 2f) / 3`, at most 1; below 0.1 nothing is fired.
pub(crate) fn power(use_remaining: i32) -> Option<f32> {
    let f = draw_progress(use_remaining) as f32 / RAPID_FIRE as f32;
    let f = (f * f + f * 2.0) / 3.0;
    (f >= 0.1).then_some(f.min(1.0))
}

/// The arrow's damage: 60, and with Power `+ level + 1` (Avaritia's own sum, not vanilla's half steps).
pub(crate) fn arrow_damage(power_level: i32) -> f64 {
    if power_level > 0 { 60.0 + f64::from(power_level) + 1.0 } else { 60.0 }
}

#[mod_api::sunrise_part]
impl ItemPart for InfinityBow {
    /// `onItemRightClick`: `setItemInUse` (no arrows needed).
    fn use_item(&self, host: HostSide, event: &mut UseItemEvent<'_>) -> Option<InteractionResult> {
        if let HostSide::Server(h) = host
            && let Some(e) = h.entity(event.player_entity_id as u32)
        {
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
        if event.remaining != 1 {
            return;
        }
        let Some(e) = event.entity.and_then(|id| h.entity(id as u32)) else { return };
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

/// `fire`.
fn fire(host: &mut dyn ServerHost, shooter: EntityRef, stack: &ItemStack, use_remaining: i32) {
    let Some(f) = power(use_remaining) else { return };
    let damage = arrow_damage(super::enchantment_level(stack, "minecraft:power"));
    let flame = super::enchantment_level(stack, "minecraft:flame") > 0;
    spawn_arrow(host, shooter, f * 2.0, damage, f >= 1.0, flame);
    let Some(level) = shooter.level(&*host) else { return };
    let r = level.with_random(&mut *host, |rng| rng.next_float()).unwrap_or(0.5);
    let pitch = 1.0 / (r * 0.4 + 1.2) + f * 0.5;
    let _ = shooter.play_sound(host, "minecraft:entity.arrow.shoot", 1.0, pitch);
}

/// `new EntityArrow(world, player, speed)`: from the eyes, 0.16 to the side, along the look at `speed * 1.5`.
fn spawn_arrow(host: &mut dyn ServerHost, shooter: EntityRef, speed: f32, damage: f64, crit: bool, flame: bool) {
    let Some(level) = shooter.level(&*host) else { return };
    let (Some(eye), Some(rot)) = (shooter.eye_position(&*host), shooter.rotation(&*host)) else { return };
    let (yaw, pitch) = (rot[0].to_radians(), rot[1].to_radians());
    let pos = [
        eye[0] - f64::from(yaw.cos() * 0.16),
        eye[1] - 0.1,
        eye[2] - f64::from(yaw.sin() * 0.16),
    ];
    let dir = [
        f64::from(-yaw.sin() * pitch.cos()),
        f64::from(-pitch.sin()),
        f64::from(yaw.cos() * pitch.cos()),
    ];
    let v = f64::from(speed * 1.5);
    let jitter = level
        .with_random(&mut *host, |rng| [0; 3].map(|_| rng.next_gaussian() * 0.0075))
        .unwrap_or([0.0; 3]);
    let motion: Vec<Tag> = (0..3).map(|i| Tag::Double(((dir[i] + jitter[i]) * v).to_bits())).collect();
    let mut nbt = Compound::new();
    nbt.insert(super::java("Motion"), Tag::List(motion));
    nbt.insert(super::java("damage"), Tag::Double(damage.to_bits()));
    nbt.insert(super::java("crit"), Tag::Byte(i8::from(crit)));
    // `canBePickedUp = 2`: creative players only.
    nbt.insert(super::java("pickup"), Tag::Byte(2));
    if flame {
        // `setFire(100)`: 100 seconds.
        nbt.insert(super::java("Fire"), Tag::Short(2000));
    }
    if let Some(uuid) = shooter.uuid(host) {
        let ints = [(uuid >> 96) as i32, (uuid >> 64) as i32, (uuid >> 32) as i32, uuid as i32];
        nbt.insert(super::java("Owner"), Tag::IntArray(ints.to_vec()));
    }
    let _ = level.summon(host, "minecraft:arrow", pos, nbt);
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rapid_fire_never_reaches_full_power() {
        // Fired at `count == 1`: 12 of 13 drawn.
        let f = power(1).unwrap();
        assert!((f - 0.8994).abs() < 1e-3, "{f}");
        assert!(f < 1.0, "no critical arrows in rapid fire");
        assert_eq!(power(13), None, "not drawn");
        assert_eq!(power(0), Some(1.0));
    }

    #[test]
    fn damage_with_power() {
        assert_eq!(arrow_damage(0), 60.0);
        assert_eq!(arrow_damage(5), 66.0);
    }
}
