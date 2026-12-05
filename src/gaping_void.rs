use crate::config;
use mod_api::*;
use std::cell::Cell;
use std::f64::consts::TAU;
use std::ops::ControlFlow;

pub(crate) const PEARL: &str = "avaritia:endest_pearl";
pub(crate) const VOID: &str = "avaritia:gaping_void";
const LIFETIME: i32 = 186;
const COLLAPSE: f64 = 0.95;
const PULL_RANGE: f64 = 20.0;
const BLAST_RADIUS: f32 = 6.0;

pub(crate) fn register(r: &mut dyn Registrar) -> AttachmentKey<i32> {
    r.declare_general_entity(
        "gaping_void",
        GeneralEntityCategory::Misc,
        0.1,
        0.1,
        None,
        GeneralSavePolicy::Save,
        false,
        false,
        true,
        Some(PushReaction::IgnoreEntity),
        8,
        1,
        1,
        &[],
    )
    .expect("register Gaping Void");

    let age = r
        .register_attachment_type(
            AttachmentDescriptor::new("avaritia:gaping_void_age", || 0)
                .serialize(AttachmentCodec::new(encode_age, decode_age))
                .sync(AttachmentSyncCodec::new(
                    |age, cx, _| encode_age(age, cx),
                    decode_age,
                )),
        )
        .expect("register Gaping Void age");
    let portal = ParticleOptions::simple(r.particle_key("minecraft:portal"));
    r.entity_part(
        VOID,
        GapingVoid {
            age: age.clone(),
            portal,
        },
    );
    age
}

fn encode_age(age: &i32, _: &CodecContext) -> Result<Option<Compound>, AttachmentError> {
    Ok(Some(Compound::from([("age".into(), Tag::Int(*age))])))
}

fn decode_age(tag: &Compound, _: &CodecContext) -> Result<i32, AttachmentError> {
    Ok(match tag.get(&"age".into()) {
        Some(Tag::Int(age)) => (*age).clamp(0, LIFETIME),
        _ => 0,
    })
}

pub(crate) fn impact(
    host: &mut dyn ServerHost,
    event: &mut ProjectileImpactEvent<'_>,
    portal: &ParticleOptions,
) {
    let (Some(level), Some(pearl)) = (host.level(event.dimension), host.entity(event.projectile))
    else {
        return;
    };
    // Offset block contacts toward the struck face, as in EntityEndestPearl.
    let center = if event.entity.is_some() {
        event.at
    } else {
        std::array::from_fn(|axis| event.at[axis] + f64::from(event.face[axis]) * 0.25)
    };
    let mut spawn = EntitySpawn::new(SpawnBody::General);
    spawn.owner = host
        .entity(event.owner)
        .filter(|owner| owner.level(host) == Some(level));
    level.spawn_entity(host, VOID, center, &spawn);
    if let Some(target) = event.entity.and_then(|id| host.entity(id)) {
        target.hurt(host, "minecraft:thrown", 0.0, Some(pearl), spawn.owner);
    }
    level.send_particles(host, portal, None, event.at, [0.0; 3], 3.0, 100);
    event.cancelled = true;
    pearl.discard(host);
}

struct GapingVoid {
    age: AttachmentKey<i32>,
    portal: ParticleOptions,
}

#[mod_api::sunrise_part]
impl EntityPart for GapingVoid {
    fn general_entity_tick(&self, event: &mut GeneralEntityTickEvent<'_>) {
        let Some((entity, center)) = event
            .subject
            .with_view(|view| (view.handle(), view.position()))
        else {
            return;
        };
        let host = event.subject.host();
        let Some(level) = entity.level(host) else {
            return;
        };
        let holder = Holder::Entity(entity.id());
        let Ok(age) = self.age.get(host, holder, |age| *age) else {
            return;
        };
        let (next_age, breaks_blocks) = advance(age);
        let cfg = config::current();

        if let Some(next_age) = next_age {
            if self.age.set(host, holder, next_age).is_err() {
                return;
            }
            if age == 0 {
                level.play_sound(
                    host,
                    "avaritia:gaping_void",
                    center,
                    SoundSource::Hostile,
                    8.0,
                    1.0,
                    None,
                );
            }
        } else {
            collapse(host, level, entity, center, &cfg);
            entity.discard(host);
            return;
        }

        let radius = void_scale(f64::from(age)) * 0.5;
        portal_particles(host, level, center, radius - 0.2, &self.portal);
        pull_entities(host, level, entity, center, radius);
        if cfg.endest_griefing && breaks_blocks {
            break_blocks(
                host,
                level,
                entity,
                center,
                radius * COLLAPSE,
                cfg.endest_tile_griefing,
            );
        }
    }
}

fn pull_entities(
    host: &mut dyn ServerHost,
    level: LevelRef,
    void: EntityRef,
    center: [f64; 3],
    radius: f64,
) {
    let mut nearby = Vec::new();
    let _ = level.visit_entities_in(
        host,
        center.map(|p| p - PULL_RANGE),
        center.map(|p| p + PULL_RANGE),
        &mut |entity| {
            if entity != void {
                nearby.push(entity);
            }
            ControlFlow::Continue(())
        },
    );

    for entity in nearby {
        let Some(pos) = entity.position(host) else {
            continue;
        };
        let offset = std::array::from_fn(|axis| center[axis] - pos[axis]);
        let distance = length(offset);
        let living = host.living(entity);
        let player = living.and_then(|living| living.player(host));
        let creative =
            player.is_some_and(|player| player.game_mode(host) == Some(GameMode::Creative));
        let creative_flight = creative
            && player
                .and_then(|player| player.abilities(host))
                .is_some_and(|abilities| abilities.flying);
        if !creative_flight && let Some(pull) = pull_vector(offset, radius) {
            if entity.push(host, pull).is_ok() && player.is_some() {
                let _ = entity.sync_velocity(host);
            }
        }
        let damage = void_damage(distance, radius);
        if living.is_some() && !creative && damage > 0.0 {
            entity.hurt(host, "minecraft:out_of_world", damage, None, None);
        }
    }
}

/// The player who threw the pearl (the Void's owner, as `impact` spawned it), if they are here in the Void's level.
fn thrower(host: &dyn Host, void: EntityRef) -> Option<PlayerRef> {
    host.living(void.owner(host)?)?.player(host)
}

/// The Void's destruction asks the thrower's break checks and the server's `break_block` vetoes (protection) for
/// each block, as the thrower breaking it would. Java breaks without asking; a Void with no thrower here (gone,
/// in another level, or none) breaks nothing.
fn break_blocks(
    host: &mut dyn ServerHost,
    level: LevelRef,
    void: EntityRef,
    center: [f64; 3],
    reach: f64,
    tile_griefing: bool,
) {
    let Some(thrower) = thrower(&*host, void) else {
        return;
    };
    let origin = center.map(|p| p.floor() as i32);
    let range = reach.round() as i32;
    for y in -range..=range {
        for z in -range..=range {
            for x in -range..=range {
                if f64::from(x * x + y * y + z * z) > reach * reach {
                    continue;
                }
                let pos = [origin[0] + x, origin[1] + y, origin[2] + z];
                let Some(state) = level.block_state(host, pos) else {
                    continue;
                };
                if host.block_states().is_air(state) != Some(false)
                    || !block_can_break(host, level, pos, state, tile_griefing)
                {
                    continue;
                }
                let resistance = level.explosion_resistance(
                    host,
                    pos,
                    Some(void),
                    center,
                    BLAST_RADIUS,
                    true,
                    ExplosionInteraction::Block,
                );
                if !matches!(resistance, Some(ExplosionResistance::Resists(value)) if value <= 10.0)
                {
                    continue;
                }
                if crate::gear::tools::break_refused(host, thrower, pos) {
                    continue;
                }
                let drop = level
                    .with_random(host, |rng| rng.next_float() < 0.9)
                    .unwrap_or(false);
                let _ = level.destroy_block(host, pos, drop, None, None, false);
            }
        }
    }
}

fn block_can_break(
    host: &dyn Host,
    level: LevelRef,
    pos: [i32; 3],
    state: BlockState,
    tile_griefing: bool,
) -> bool {
    host.block_states()
        .destroy_speed(state)
        .is_some_and(|hardness| hardness >= 0.0)
        && (tile_griefing || host.block_entity(level, pos).is_none())
}

struct Collapse {
    level: LevelRef,
    center: [f64; 3],
    tile_griefing: bool,
    thrower: Option<PlayerRef>,
}

thread_local! {
    // The detonate hook runs synchronously inside explode and only supplies the level and center.
    static COLLAPSE_BLAST: Cell<Option<Collapse>> = const { Cell::new(None) };
}

fn collapse(
    host: &mut dyn ServerHost,
    level: LevelRef,
    void: EntityRef,
    center: [f64; 3],
    cfg: &config::Config,
) {
    struct RestoreBlast(Option<Collapse>);
    impl Drop for RestoreBlast {
        fn drop(&mut self) {
            COLLAPSE_BLAST.set(self.0.take());
        }
    }
    let _scope = RestoreBlast(COLLAPSE_BLAST.replace(Some(Collapse {
        level,
        center,
        tile_griefing: cfg.endest_tile_griefing,
        thrower: thrower(&*host, void),
    })));
    let interaction = if cfg.endest_griefing {
        ExplosionInteraction::Block
    } else {
        ExplosionInteraction::None
    };
    let _ = level.explode(
        host,
        Some(void),
        center,
        BLAST_RADIUS,
        true,
        interaction,
        ExplosionSettings::default(),
    );
}

pub(crate) fn filter_collapse(host: &mut dyn ServerHost, event: &mut ExplosionDetonateEvent<'_>) {
    let Some(blast) = COLLAPSE_BLAST.take() else {
        return;
    };
    if Some(blast.level) != host.level(event.dimension) || blast.center != event.center {
        COLLAPSE_BLAST.set(Some(blast));
        return;
    }
    // Keep the air cells the explosion uses to place fire. A thrower here has their break vetoes asked, as for the
    // Void's own destruction (a veto drops the block; no answer leaves the explosion's own rules); without a thrower
    // it is an ordinary explosion under the server's explosion rules.
    event.blocks.retain(|&pos| {
        let Some(state) = blast.level.block_state(host, pos) else {
            return false;
        };
        if host.block_states().is_air(state) == Some(true) {
            return true;
        }
        block_can_break(host, blast.level, pos, state, blast.tile_griefing)
            && blast
                .thrower
                .is_none_or(|p| crate::gear::tools::break_canceled(host, p, pos) != Some(true))
    });
}

fn portal_particles(
    host: &mut dyn ServerHost,
    level: LevelRef,
    center: [f64; 3],
    size: f64,
    portal: &ParticleOptions,
) {
    let Some(offsets) = level.with_random(host, |rng| {
        std::array::from_fn::<_, 50, _>(|_| {
            // The original passes these angles straight to Vec3's radian rotations.
            let (sin_y, cos_y) = (rng.next_float() * 180.0).sin_cos();
            let (sin_x, cos_x) = (rng.next_float() * 360.0).sin_cos();
            [
                f64::from(sin_y),
                f64::from(cos_y * sin_x),
                f64::from(cos_y * cos_x),
            ]
            .map(|p| p * size)
        })
    }) else {
        return;
    };
    for offset in offsets {
        let at = std::array::from_fn(|axis| center[axis] + offset[axis]);
        let distance = length(offset);
        let direction = if distance < 1e-4 {
            [0.0; 3]
        } else {
            offset.map(|p| p / distance)
        };
        level.send_particles(host, portal, None, at, direction, 4.5, 0);
    }
}

fn length(vector: [f64; 3]) -> f64 {
    vector
        .into_iter()
        .map(|value| value * value)
        .sum::<f64>()
        .sqrt()
}

fn advance(age: i32) -> (Option<i32>, bool) {
    if age >= LIFETIME {
        (None, false)
    } else {
        (Some(age + 1), age % 10 == 0)
    }
}

fn void_scale(age: f64) -> f64 {
    let life = age.clamp(0.0, f64::from(LIFETIME)) / f64::from(LIFETIME);
    let ease = |time: f64| (1.0 - (time - 1.0).powi(2)).sqrt();
    10.0 * if life < COLLAPSE {
        0.005 + ease(life / COLLAPSE) * 0.995
    } else {
        ease((1.0 - life) / (1.0 - COLLAPSE))
    }
}

fn pull_vector(offset: [f64; 3], radius: f64) -> Option<[f64; 3]> {
    let distance = length(offset);
    if distance == 0.0 || distance >= PULL_RANGE {
        return None;
    }
    let strength = (1.0 - distance / PULL_RANGE).powi(2) * 0.075 * radius;
    Some(offset.map(|delta| delta / distance * strength))
}

fn void_damage(distance: f64, radius: f64) -> f32 {
    if distance <= radius * COLLAPSE {
        3.0
    } else {
        0.0
    }
}

pub(crate) struct Renderer(pub AttachmentKey<i32>);

impl EntityRenderer for Renderer {
    fn submit(
        &self,
        entity: &EntityRenderState,
        draw: &mut dyn BlockEntityDrawContext,
    ) -> Result<(), String> {
        let age = entity
            .attachments
            .as_ref()
            .and_then(|snapshot| snapshot.get(&self.0).ok().flatten())
            .copied()
            .unwrap_or_default();
        let age = f64::from(age) + f64::from(entity.partial);
        let scale = void_scale(age) as f32;
        let distance = entity.distance_to_camera_sq.sqrt() as f32;
        let life = age / f64::from(LIFETIME);
        let glow = ((1.0 - life * 30.0)
            .max((life - COLLAPSE) / (1.0 - COLLAPSE))
            .clamp(0.0, 1.0)
            * 255.0) as u32;
        let up = draw.view().camera_up();
        let horizontal = draw.view().camera_left();
        let point =
            |x: f32, y: f32| std::array::from_fn(|axis| horizontal[axis] * x + up[axis] * y);

        draw.unlit(true);
        if scale > 0.0 {
            let close = (1.0 - distance / (2.2 * scale)).max(0.0);
            let halo = 0.58 * scale * (1.0 + 1.5 * close.powi(4));
            draw.quad(
                "avaritia:entity/voidhalo",
                [
                    point(-halo, halo),
                    point(-halo, -halo),
                    point(halo, -halo),
                    point(halo, halo),
                ],
                [0.0, 0.0, 16.0, 16.0],
                glow * 0x010101,
            );

            // Draw the opaque core as a camera-facing disk, with the halo behind it.
            let radius = scale * 0.5;
            let forward = draw.view().camera_forward();
            let depth = (distance * 0.5).min(0.02);
            let core = |x, y| {
                let p = point(x, y);
                std::array::from_fn(|axis| p[axis] - depth * forward[axis])
            };
            for index in 0..32 {
                let rim = |i| {
                    let (y, x) = (TAU * f64::from(i) / 32.0).sin_cos();
                    core(x as f32 * radius, y as f32 * radius)
                };
                draw.quad(
                    "avaritia:entity/void",
                    [core(0.0, 0.0), rim(index), rim(index + 1), rim(index + 1)],
                    [0.0, 0.0, 16.0, 16.0],
                    glow * 0x010101,
                );
            }
        }
        Ok(())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn void_grows_and_collapses_at_the_java_ages() {
        assert_eq!(void_scale(0.0), 0.05);
        assert_eq!(void_scale(186.0 * COLLAPSE), 10.0);
        assert!(void_scale(185.0) < void_scale(177.0));
        assert_eq!(void_scale(186.0), 0.0);
        assert_eq!(advance(0), (Some(1), true));
        assert_eq!(advance(170), (Some(171), true));
        assert_eq!(advance(185), (Some(186), false));
        assert_eq!(advance(186), (None, false));
    }

    #[test]
    fn pull_is_radial_quadratic_and_zero_at_the_center_and_edge() {
        assert_eq!(pull_vector([0.0; 3], 5.0), None);
        assert_eq!(pull_vector([20.0, 0.0, 0.0], 5.0), None);
        assert_eq!(pull_vector([20.001, 0.0, 0.0], 5.0), None);
        let pull = pull_vector([0.0, 6.0, -8.0], 5.0).unwrap();
        assert!((pull[1] - 0.05625).abs() < 1e-12);
        assert!((pull[2] + 0.075).abs() < 1e-12);
        assert_eq!(pull_vector([10.0, 0.0, 0.0], 2.0).unwrap()[0], 0.0375);
    }

    #[test]
    fn damage_is_three_inside_the_age_dependent_radius() {
        let early = void_scale(0.0) * 0.5;
        let full = void_scale(186.0 * COLLAPSE) * 0.5;
        assert_eq!(void_damage(0.0, early), 3.0);
        assert_eq!(void_damage(1.0, early), 0.0);
        assert_eq!(void_damage(4.75, full), 3.0);
        assert_eq!(void_damage(4.751, full), 0.0);
    }
}
