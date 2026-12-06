//! `ItemArmorInfinity` with `InfinityArmorEffectHandler` (each worn piece's tick), `InfinityArmorRuntimeHandler`
//! (flight, the boots) and `LudicrousEvents`' `onGetHurt` / `onAttacked` / `onDeath` (the full set's immunity),
//! all on the defaults Java used without Draconic Evolution:
//!
//! - helmet: night vision (always on: `nightVisionLock`), full air, fed every tick;
//! - chestplate: harmful effects removed every tick; creative-style flight at twice the flying speed;
//! - leggings: fire put out;
//! - boots (with `fast`): the step assist (1 block, half while sneaking) and the forward push on the ground, flying
//!   or swimming; flying with the chestplate, holding jump or sneak speeds the climb or the fall. The jump boost
//!   (+0.8 on the jump) is the boots' `minecraft:jump_strength` modifier (data);
//! - all four, with the chestplate's damage and death immunity on: no damage and no death but the Infinity sword's.

use super::{blocking_with_sword, is_infinite, is_infinity_damage, keys, worn_item};
use crate::config;
use mod_api::*;
use std::collections::{HashMap, HashSet};
use std::ops::ControlFlow;
use std::sync::{Mutex, OnceLock};

/// `BASE_FLY_SPEED + BASE_FLY_SPEED * LEGACY_FLIGHT_SPEED_BONUS`.
const FLY_SPEED: f32 = 0.1;
/// Vanilla's flying speed (`setPlayerFlySpeed(0.05F)`).
const BASE_FLY_SPEED: f32 = 0.05;
/// `BASE_WALK_SPEED`: the boots' push.
const WALK_PUSH: f32 = 0.15;
/// `resolveVerticalAccelerationScale`.
const VERTICAL_SCALE: f64 = 1.6;
/// Java's step height without the boots (`stepHeight = 0.5F`).
const JAVA_STEP: f64 = 0.5;
/// The persistent-data key that says this mod granted the player flight (`playersWithChest`, kept across saves).
const FLIGHT_KEY: &str = "avaritia:armor_flight";
const STEP_MODIFIER: &str = "avaritia:infinity_step";

/// What the damage hooks need to know of a player, kept from their last server tick: the hit's host can't read
/// equipment.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
struct Worn {
    full_set: bool,
    blocking: bool,
}

static WORN: Mutex<Option<HashMap<u32, Worn>>> = Mutex::new(None);

fn lock<T>(m: &Mutex<T>) -> std::sync::MutexGuard<'_, T> {
    m.lock().unwrap_or_else(|e| e.into_inner())
}

/// Whether a player is flying, synced from the server to that player and the clients tracking them: a client reads
/// only its own player's abilities, and the wings of the other players need it.
static FLYING_KEY: OnceLock<AttachmentKey<bool>> = OnceLock::new();
/// The clients' copy for the render modifier (which has no `&mut` host to read attachments): the players near the
/// local player whose synced flag says flying, refreshed each local tick.
static FLYING_NEAR: Mutex<Option<HashSet<u128>>> = Mutex::new(None);
/// How far from the local player other players' flight is read.
const FLYING_RANGE: f64 = 64.0;

fn encode_flag(v: &bool, _: &CodecContext) -> Result<Option<Compound>, AttachmentError> {
    Ok(Some(Compound::from([("flying".into(), Tag::Byte(i8::from(*v)))])))
}

fn decode_flag(tag: &Compound, _: &CodecContext) -> Result<bool, AttachmentError> {
    Ok(matches!(tag.get(&"flying".into()), Some(Tag::Byte(1))))
}

pub(crate) fn register(r: &mut dyn Registrar) {
    let key = r
        .register_attachment_type(
            AttachmentDescriptor::new("avaritia:flying", || false)
                .sync(AttachmentSyncCodec::new(|v, cx, _| encode_flag(v, cx), decode_flag)),
        )
        .expect("register avaritia:flying");
    let _ = FLYING_KEY.set(key);
}

/// The server's copy of the flag: written only when it changes, so a sync goes out only then.
fn sync_flying(host: &mut dyn ServerHost, player: PlayerRef) {
    let Some(key) = FLYING_KEY.get() else { return };
    let flying = player.abilities(&*host).is_some_and(|a| a.flying);
    let holder = Holder::Player(player.uuid());
    let host: &mut dyn Host = host;
    if key.get_existing(host, holder, |v| v.copied().unwrap_or(false)).ok() != Some(flying) {
        let _ = key.set(host, holder, flying);
    }
}

/// The local client's tick: which players near it fly, by their synced flag.
pub(crate) fn refresh_flying_near(host: &mut dyn ClientHost, player: PlayerRef) {
    let Some(key) = FLYING_KEY.get() else { return };
    let h: &dyn Host = &*host;
    let (Some(level), Some(at)) = (player.level(h), player.entity().position(h)) else { return };
    let mut near = Vec::new();
    let _ = level.visit_entities_in(h, at.map(|p| p - FLYING_RANGE), at.map(|p| p + FLYING_RANGE), &mut |e| {
        if let Some(p) = h.living(e).and_then(|l| l.player(h))
            && p.uuid() != player.uuid()
        {
            near.push(p.uuid());
        }
        ControlFlow::Continue(())
    });
    let host: &mut dyn Host = host;
    let flying: HashSet<u128> = near
        .into_iter()
        .filter(|&uuid| key.get_existing(host, Holder::Player(uuid), |v| v.copied().unwrap_or(false)).unwrap_or(false))
        .collect();
    *lock(&FLYING_NEAR) = Some(flying);
}

/// Whether another player (not the local one) flies, as last synced.
pub(crate) fn remote_flying(uuid: u128) -> bool {
    lock(&FLYING_NEAR).as_ref().is_some_and(|s| s.contains(&uuid))
}

/// The server half of the player tick: each piece's effects, flight, step height, the damage hooks' copy.
pub(crate) fn server_tick(host: &mut dyn ServerHost, player: PlayerRef) {
    let Some(k) = keys() else { return };
    let living = LivingRef::new(player.entity());
    let head = worn_item(&*host, living, EquipmentSlot::Head) == Some(k.helm);
    let chest = worn_item(&*host, living, EquipmentSlot::Chest) == Some(k.chest);
    let legs = worn_item(&*host, living, EquipmentSlot::Legs) == Some(k.pants);
    let feet = worn_item(&*host, living, EquipmentSlot::Feet) == Some(k.shoes);

    let worn = Worn { full_set: is_infinite(&*host, living), blocking: blocking_with_sword(&*host, living) };
    {
        let mut map = lock(&WORN);
        let map = map.get_or_insert_with(HashMap::new);
        if worn == Worn::default() {
            map.remove(&living.id());
        } else {
            map.insert(living.id(), worn);
        }
    }

    if head {
        helmet_tick(host, player);
    }
    if chest {
        chest_tick(host, living);
    }
    if legs && player.entity().is_on_fire(&*host).unwrap_or(false) {
        let _ = player.entity().extinguish_fire(host);
    }
    update_flight(host, player, chest);
    update_step(host, player, feet);
    sync_flying(host, player);
}

/// `handleHelmetTick`: night vision 419 ticks (ambient), air 300, `addStats(20, 20F)`.
fn helmet_tick(host: &mut dyn ServerHost, player: PlayerRef) {
    if let Some(nv) = host.effect_key("minecraft:night_vision") {
        let effect = ActiveEffect::new(nv, 419, 0, true, true, true);
        let _ = LivingRef::new(player.entity()).add_effect(host, &effect);
    }
    let _ = player.entity().set_air_supply(host, 300);
    let _ = player.feed(host, 20, 20.0);
}

/// The 26.3 effects in the harmful category (`isBadEffect`). The API has no public read of an effect's category,
/// so other mods' harmful effects are not seen (PARITY names this).
const HARMFUL: [&str; 16] = [
    "minecraft:slowness",
    "minecraft:mining_fatigue",
    "minecraft:instant_damage",
    "minecraft:nausea",
    "minecraft:blindness",
    "minecraft:hunger",
    "minecraft:weakness",
    "minecraft:poison",
    "minecraft:wither",
    "minecraft:levitation",
    "minecraft:unluck",
    "minecraft:darkness",
    "minecraft:wind_charged",
    "minecraft:weaving",
    "minecraft:oozing",
    "minecraft:infested",
];

/// `handleChestTick`: every harmful effect removed.
fn chest_tick(host: &mut dyn ServerHost, living: LivingRef) {
    let bad: Vec<EffectKey> = HARMFUL.iter().filter_map(|id| host.effect_key(id)).collect();
    for id in bad {
        if living.effect(&*host, id).is_some() {
            let _ = living.remove_effect(host, id);
        }
    }
}

/// `updateFlight`: with the chestplate the player may fly, at twice the speed; taking it off ends that (not in
/// creative or spectator).
fn update_flight(host: &mut dyn ServerHost, player: PlayerRef, chest: bool) {
    let Some(mut ab) = player.abilities(&*host) else { return };
    let granted = player
        .persistent_data(&*host)
        .is_some_and(|d| matches!(d.get(&super::java(FLIGHT_KEY)), Some(Tag::Byte(1))));
    if chest {
        let mut want = ab;
        want.may_fly = true;
        want.fly_speed = FLY_SPEED;
        if want != ab {
            let _ = player.set_abilities(host, want);
        }
        if !granted {
            let _ = player.set_persistent_data_key(host, &super::java(FLIGHT_KEY), Some(&Tag::Byte(1)));
        }
        return;
    }
    if !granted {
        return;
    }
    let _ = player.set_persistent_data_key(host, &super::java(FLIGHT_KEY), None);
    let keeps = player.is_creative(&*host).unwrap_or(false) || player.is_spectator(&*host).unwrap_or(false);
    if !keeps {
        ab.may_fly = false;
        ab.flying = false;
    }
    ab.fly_speed = BASE_FLY_SPEED;
    let _ = player.set_abilities(host, ab);
}

/// `updateFootAbilities` / `updateStepHeight`: with `fast` and the boots, on the ground, flying or swimming, the
/// step height is 1.001 (0.501 sneaking). Taking the boots off sets it back only with `stepUp` on (as in Java).
fn update_step(host: &mut dyn ServerHost, player: PlayerRef, feet: bool) {
    let cfg = config::current();
    let living = LivingRef::new(player.entity());
    let Ok(id) = Identifier::parse(STEP_MODIFIER) else { return };
    if !(cfg.fast && feet) {
        if cfg.step_up {
            let _ = living.remove_attribute_modifier(host, "minecraft:step_height", &id);
        }
        return;
    }
    let e = player.entity();
    let flying = player.abilities(&*host).is_some_and(|a| a.flying);
    let swimming = e.is_in_water(&*host).unwrap_or(false);
    if !(e.on_ground(&*host).unwrap_or(false) || flying || swimming) {
        return;
    }
    let target = if e.is_shift_key_down(&*host).unwrap_or(false) { 0.501 } else { 1.001 };
    if living.attribute_value(&*host, "minecraft:step_height").is_some_and(|v| (v - target).abs() < 1e-6) {
        return;
    }
    let base = living.attribute_base(&*host, "minecraft:step_height").unwrap_or(JAVA_STEP);
    let m = AttributeModifier::new(id, target - base, AttributeOperation::AddValue);
    let _ = living.replace_attribute_modifier(host, "minecraft:step_height", m, ModifierLifetime::Transient);
}

/// `onGetHurt` / `onAttacked`: a player blocking with the Infinity sword takes nothing; one in the full set (with
/// the chestplate's damage immunity) takes only the Infinity sword's damage.
pub(crate) fn incoming_damage(event: &LivingIncomingDamageEvent<'_>) -> Flow {
    if event.kind != "minecraft:player" {
        return Flow::Continue;
    }
    let worn = lock(&WORN).as_ref().and_then(|m| m.get(&(event.entity as u32)).copied()).unwrap_or_default();
    if worn.blocking || (worn.full_set && !is_infinity_damage(event.source.damage_type)) {
        Flow::Cancel
    } else {
        Flow::Continue
    }
}

/// `onDeath`: in the full set (death immunity on) a player doesn't die but of the Infinity sword, and is healed.
pub(crate) fn living_death(host: &mut dyn ServerHost, event: &mut LivingDeathEvent<'_>) -> Flow {
    if event.kind != "minecraft:player" || is_infinity_damage(event.source.damage_type) {
        return Flow::Continue;
    }
    let Some(living) = host.entity(event.entity).and_then(|e| host.living(e)) else { return Flow::Continue };
    if !is_infinite(&*host, living) {
        return Flow::Continue;
    }
    let max = living.max_health(&*host).unwrap_or(20.0);
    let _ = living.set_health(host, max);
    Flow::Cancel
}

// ---- The client half: the boots' push and the flight's climb, on the local player (the client moves it)

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub(crate) struct Input {
    /// `moveStrafing`: positive is left.
    pub strafe: f32,
    pub forward: f32,
    pub jump: bool,
    pub sneak: bool,
}

static INPUT: Mutex<Input> = Mutex::new(Input { strafe: 0.0, forward: 0.0, jump: false, sneak: false });

/// `movement_input_update`: the keys, for the next player tick.
pub(crate) fn movement_input(event: &MovementInputUpdateEvent<'_>) {
    let i = &event.input;
    *lock(&INPUT) =
        Input { strafe: i.move_vector[0], forward: i.move_vector[1], jump: i.key_presses.jump, sneak: i.key_presses.sneak };
}

/// `moveFlying(strafe, forward, friction)` as 1.7 wrote it: the velocity it adds, `[x, z]`.
pub(crate) fn move_flying(strafe: f32, forward: f32, friction: f32, yaw_degrees: f32) -> [f64; 2] {
    let mut len = strafe * strafe + forward * forward;
    if len < 1.0e-4 {
        return [0.0, 0.0];
    }
    len = len.sqrt().max(1.0);
    let f = friction / len;
    let (s, fw) = (strafe * f, forward * f);
    let r = yaw_degrees * std::f32::consts::PI / 180.0;
    let (sin, cos) = (r.sin(), r.cos());
    [f64::from(s * cos - fw * sin), f64::from(fw * cos + s * sin)]
}

/// `applyHorizontalMovement`: forward pushes at 0.15 (×1.1 flying, ×0.1 sneaking), backward at 0.3 of that, a side
/// at half.
pub(crate) fn boots_push(input: Input, yaw: f32, flying: bool, sneaking: bool) -> [f64; 2] {
    let mut speed = WALK_PUSH;
    if flying {
        speed *= 1.1;
    }
    if sneaking {
        speed *= 0.1;
    }
    let mut v = [0.0, 0.0];
    let mut add = |d: [f64; 2]| {
        v[0] += d[0];
        v[1] += d[1];
    };
    if input.forward > 0.0 {
        add(move_flying(0.0, 1.0, speed, yaw));
    } else if input.forward < 0.0 {
        add(move_flying(0.0, 1.0, -speed * 0.3, yaw));
    }
    if input.strafe != 0.0 {
        add(move_flying(1.0, 0.0, speed * 0.5 * input.strafe.signum(), yaw));
    }
    v
}

/// `applyFlightVerticalMovement` without Draconic Evolution: holding jump while rising, or sneak while falling,
/// speeds it up ×1.6 (up to 2 blocks a tick).
pub(crate) fn flight_vertical(vy: f64, jumping: bool, sneaking: bool) -> f64 {
    if vy == 0.0 {
        vy
    } else if jumping && vy > 0.0 && vy < 2.0 || sneaking && vy < 0.0 && vy > -2.0 {
        vy * VERTICAL_SCALE
    } else {
        vy
    }
}

/// The local player's tick: with `fast` and the boots, on the ground, flying or swimming, the push; flying with the
/// chestplate too, the climb.
pub(crate) fn client_tick(host: &mut dyn ClientHost, player: PlayerRef) {
    if host.local_player().is_none_or(|p| p.uuid() != player.uuid()) {
        return;
    }
    let Some(k) = keys() else { return };
    if !config::current().fast {
        return;
    }
    let h: &dyn Host = &*host;
    let living = LivingRef::new(player.entity());
    if worn_item(h, living, EquipmentSlot::Feet) != Some(k.shoes) {
        return;
    }
    let e = player.entity();
    let flying = player.abilities(h).is_some_and(|a| a.flying);
    let on_ground = e.on_ground(h).unwrap_or(false);
    let swimming = e.is_in_water(h).unwrap_or(false);
    if !(on_ground || flying || swimming) {
        return;
    }
    let input = *lock(&INPUT);
    let sneaking = e.is_shift_key_down(h).unwrap_or(input.sneak);
    let yaw = e.rotation(h).map_or(0.0, |r| r[0]);
    let chest = worn_item(h, living, EquipmentSlot::Chest) == Some(k.chest);
    let Some(old) = e.delta_movement(h) else { return };
    let push = boots_push(input, yaw, flying, sneaking);
    let mut v = [old[0] + push[0], old[1], old[2] + push[1]];
    if flying && chest && !on_ground {
        v[1] = flight_vertical(v[1], input.jump, sneaking);
    }
    if v != old {
        let _ = e.set_delta_movement(host, v);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn move_flying_matches_1_7() {
        // Facing south (yaw 0): forward is +z.
        let v = move_flying(0.0, 1.0, 0.15, 0.0);
        assert!(v[0].abs() < 1e-6 && (v[1] - 0.15).abs() < 1e-6);
        // Facing west (yaw 90): forward is -x.
        let v = move_flying(0.0, 1.0, 0.15, 90.0);
        assert!((v[0] + 0.15).abs() < 1e-6 && v[1].abs() < 1e-6);
        // Strafe left (positive) facing south is +x.
        let v = move_flying(1.0, 0.0, 0.1, 0.0);
        assert!((v[0] - 0.1).abs() < 1e-6);
        assert_eq!(move_flying(0.0, 0.0, 1.0, 0.0), [0.0, 0.0]);
    }

    #[test]
    fn boots_push_by_input() {
        let fwd = Input { forward: 1.0, ..Default::default() };
        assert!((boots_push(fwd, 0.0, false, false)[1] - 0.15).abs() < 1e-6);
        assert!((boots_push(fwd, 0.0, true, false)[1] - 0.165).abs() < 1e-6);
        assert!((boots_push(fwd, 0.0, false, true)[1] - 0.015).abs() < 1e-6);
        let back = Input { forward: -1.0, ..Default::default() };
        assert!((boots_push(back, 0.0, false, false)[1] + 0.045).abs() < 1e-6);
        let side = Input { strafe: -1.0, ..Default::default() };
        assert!((boots_push(side, 0.0, false, false)[0] + 0.075).abs() < 1e-6);
        assert_eq!(boots_push(Input::default(), 0.0, false, false), [0.0, 0.0]);
    }

    #[test]
    fn flight_climb() {
        assert!((flight_vertical(0.5, true, false) - 0.8).abs() < 1e-9);
        assert_eq!(flight_vertical(2.5, true, false), 2.5);
        assert!((flight_vertical(-0.5, false, true) + 0.8).abs() < 1e-9);
        assert_eq!(flight_vertical(-0.5, true, false), -0.5);
        assert_eq!(flight_vertical(0.0, true, true), 0.0);
    }
}
