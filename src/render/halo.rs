//! `FancyHaloRenderer.java` (`IHaloRenderItem`): draws the tinted halo behind items in GUI slots
//! and, when enabled (`pulse` && `Config.flashyAnimations`), a subtle pulsing overlay before the
//! item's own model. Outside GUI slots it submits the base item model unchanged.

use mod_api::*;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;
use std::time::{SystemTime, UNIX_EPOCH};

pub(crate) const SPECIAL_TYPE_ID: &str = "avaritia:halo_item";

/// Cached `Config.flashyAnimations` flag read at registration (default: true).
static FLASHY_ANIMATIONS: AtomicBool = AtomicBool::new(true);

pub(crate) fn set_flashy_animations(enabled: bool) {
    FLASHY_ANIMATIONS.store(enabled, Ordering::Relaxed);
}

struct HaloConfig {
    model: String,
    halo_sprite: String,
    halo_size: f32,
    halo_color: u32,
    pulse: bool,
    tints: Option<Arc<[u32]>>,
}

impl HaloConfig {
    fn from_value(v: mod_api::serde_json::Value) -> Result<Self, String> {
        let obj = v.as_object().ok_or("halo_item config must be a JSON object")?;
        let model = obj
            .get("model")
            .and_then(|x| x.as_str())
            .ok_or("halo_item requires string `model`")?
            .to_string();
        let halo_sprite = obj
            .get("halo_sprite")
            .and_then(|x| x.as_str())
            .ok_or("halo_item requires string `halo_sprite`")?
            .to_string();
        let halo_size = obj
            .get("halo_size")
            .and_then(|x| x.as_f64())
            .ok_or("halo_item requires number `halo_size`")? as f32;
        let halo_color = obj
            .get("halo_color")
            .and_then(|x| x.as_u64())
            .ok_or("halo_item requires integer `halo_color`")? as u32;
        let pulse = obj.get("pulse").and_then(|x| x.as_bool()).unwrap_or(false);
        let tints = match obj.get("tints") {
            None => None,
            Some(arr) => {
                let list = arr.as_array().ok_or("`tints` must be an array")?;
                let mut out = Vec::with_capacity(list.len());
                for item in list {
                    let c = item.as_u64().ok_or("tint entry must be an integer")? as u32;
                    out.push(c);
                }
                Some(Arc::from(out))
            }
        };
        Ok(Self {
            model,
            halo_sprite,
            halo_size,
            halo_color,
            pulse,
            tints,
        })
    }
}

struct HaloItemRenderer {
    base: SpecialModelGeometry,
    halo: SpecialModelGeometry,
    halo_color: u32,
    pulse: bool,
    tints: Option<Arc<[u32]>>,
}

#[derive(Clone, Copy)]
struct HaloDrawArg {
    in_gui: bool,
    pulse_scale: Option<f32>,
}

/// Deterministic pulse scale around 0.95 (mirroring `FancyHaloRenderer.java:91`:
/// `xs = rand.nextGaussian() * 0.15 + 0.95`, clamped so the pulse stays within the slot).
pub(crate) fn compute_pulse_scale(time_secs: f64) -> f32 {
    let s = (time_secs * 14.0).sin() * 0.06 + (time_secs * 23.3).cos() * 0.04;
    (0.95 + s as f32).clamp(0.82, 1.08)
}

impl SpecialModelRenderer for HaloItemRenderer {
    type Argument = HaloDrawArg;

    fn extract_argument(
        &self,
        _host: &dyn ClientHost,
        _stack: &SpecialModelStack<'_>,
        context: &SpecialModelContext,
    ) -> HaloDrawArg {
        let in_gui = context.display == ItemDisplayContext::Gui;
        let pulse_scale = if in_gui && self.pulse && FLASHY_ANIMATIONS.load(Ordering::Relaxed) {
            let secs = match context.game_time {
                Some(t) => (t as f64 + context.partial_tick as f64) / 20.0,
                None => SystemTime::now()
                    .duration_since(UNIX_EPOCH)
                    .map(|d| d.as_secs_f64())
                    .unwrap_or(0.0),
            };
            Some(compute_pulse_scale(secs))
        } else {
            None
        };
        HaloDrawArg {
            in_gui,
            pulse_scale,
        }
    }

    fn submit(
        &self,
        arg: &HaloDrawArg,
        _context: &SpecialModelContext,
        collector: &mut SpecialModelCollector<'_>,
    ) -> Result<(), String> {
        let base_tints = match &self.tints {
            Some(palette) => SpecialModelTints::Indexed(palette.clone()),
            None => SpecialModelTints::Untinted,
        };

        if arg.in_gui {
            let halo_opts = SpecialModelSubmitOptions::default()
                .with_render_type(SpecialModelRenderType::ItemTranslucent)
                .with_lighting(SpecialModelLighting::LightmapOnly);
            collector.submit_model(
                &self.halo,
                SpecialModelTints::Uniform(self.halo_color),
                halo_opts,
            )?;

            if let Some(s) = arg.pulse_scale {
                let offset = (1.0 - s) * 0.5;
                let pose = [
                    s, 0.0, 0.0, offset,
                    0.0, s, 0.0, offset,
                    0.0, 0.0, 1.0, 0.01,
                ];
                let pulse_opts = SpecialModelSubmitOptions::default()
                    .with_render_type(SpecialModelRenderType::ItemTranslucent)
                    .with_lighting(SpecialModelLighting::LightmapOnly);
                collector.with_pose(pose, |child| {
                    child.submit_model(&self.base, SpecialModelTints::Uniform(0x99_FFFFFF), pulse_opts)
                })?;
            }
        }

        collector.submit_model(&self.base, base_tints, SpecialModelSubmitOptions::default())
    }
}

pub(crate) fn register(event: &mut RegisterSpecialModelRendererEvent<'_>) {
    let Ok(id) = Identifier::parse(SPECIAL_TYPE_ID) else { return };
    event.renderers.register(
        id,
        SpecialModelFactory::new(
            |fields| {
                let v = fields.decode::<mod_api::serde_json::Value>()?;
                HaloConfig::from_value(v)
            },
            |cfg, bake| {
                let base = bake.bake_model(&cfg.model)?;
                let spread = cfg.halo_size / 16.0;
                let lo = -spread;
                let hi = 1.0 + spread;
                let z = 0.44;
                let mut quad = SpecialModelQuad::new(
                    [[lo, hi, z], [lo, lo, z], [hi, lo, z], [hi, hi, z]],
                    [[0.0, 0.0], [0.0, 1.0], [1.0, 1.0], [1.0, 0.0]],
                    cfg.halo_sprite,
                );
                quad.force_translucent = true;
                quad.light_emission = 15;
                let halo = bake.bake_geometry(&[quad])?;
                Ok(HaloItemRenderer {
                    base,
                    halo,
                    halo_color: cfg.halo_color,
                    pulse: cfg.pulse,
                    tints: cfg.tints,
                })
            },
        ),
    );
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pulse_scale_stays_within_slot_bounds() {
        for i in 0..100 {
            let s = compute_pulse_scale(i as f64 * 0.07);
            assert!((0.82..=1.08).contains(&s), "out of bounds: {s}");
        }
    }
}
