//! World cosmic shader pipeline (`avaritia:universium`): ports GTNHLib's `UniversiumShader`
//! (LGPL-3.0 GLSL in `shaders/universium.{vsh,fsh}`) as a Sunrise core `RenderPipeline`.
//!
//! Because Sunrise at pin `814d486` does not yet honour `RenderSetup.pipeline` or custom
//! textures/uniforms on GUI/hand item draws or posed entity layers (see `docs/engine-checks.md`
//! section 1 and `docs/issues/render-pipeline-items.md`), GUI/hand items and worn armour use
//! animated masked sprites while this live GLSL pipeline runs on world draws — specifically
//! camera-facing cosmic overlays on dropped cosmic Avaritia items in `submit_custom_geometry`.

use mod_api::*;
use std::ops::ControlFlow;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Mutex;
use std::time::{SystemTime, UNIX_EPOCH};

pub(crate) const PIPELINE_ID: &str = "avaritia:universium";
const SHADER_ID: &str = "avaritia:core/universium";
const COSMIC_STARS_ID: &str = "avaritia:misc/cosmic_stars";
const ITEM_ENTITY_KIND: &str = "minecraft:item";
/// Vertical offset from an item entity's feet to the visual centre of its bobbing 0.5-block sprite.
const DROP_CENTER_Y: f64 = 0.35;
/// Camera-ward depth nudge so the translucent cosmic mask sits cleanly in front of the spinning 3D item
/// without z-fighting, while remaining depth-tested against world blocks.
const DROP_CAMERA_NUDGE: f32 = 0.22;

/// Std140 uniform block matching `UniversiumParams` in `shaders/universium.fsh` (5 x vec4 = 80 bytes).
#[derive(Clone, Copy, Debug)]
pub(crate) struct UniversiumParams {
    pub light_level: [f32; 3],
    pub time: f32,
    pub yaw: f32,
    pub pitch: f32,
    pub external_scale: f32,
    pub lightmix: f32,
    pub star_color_mul: [f32; 3],
    pub opacity: f32,
    pub star_color_base: [f32; 3],
    pub bg_color: [f32; 3],
}

impl UniversiumParams {
    pub(crate) const BYTE_LEN: u32 = 80;

    /// Build frame parameters matching `UniversiumShader.java:112-164`.
    pub(crate) fn for_world_frame(sys_ms: u128, yaw_deg: f32, pitch_deg: f32) -> Self {
        let time = ((sys_ms % 600_000) as f32) / 50.0;
        let pulse = ((sys_ms % 20_000) as f32) / 20_000.0;
        let angle = pulse * std::f32::consts::TAU;
        Self {
            light_level: [1.0, 1.0, 1.0],
            time,
            yaw: yaw_deg.to_radians(),
            pitch: -pitch_deg.to_radians(),
            external_scale: 1.0,
            lightmix: 0.2,
            star_color_mul: [0.3, 0.4, 0.3],
            opacity: 1.0,
            star_color_base: [0.4, 0.6, 0.7],
            bg_color: [
                0.1,
                angle.sin() * 0.075 + 0.225,
                angle.cos() * 0.05 + 0.3,
            ],
        }
    }

    pub(crate) fn to_bytes(&self) -> [u8; 80] {
        let floats: [f32; 20] = [
            self.light_level[0],
            self.light_level[1],
            self.light_level[2],
            self.time,
            self.yaw,
            self.pitch,
            self.external_scale,
            self.lightmix,
            self.star_color_mul[0],
            self.star_color_mul[1],
            self.star_color_mul[2],
            self.opacity,
            self.star_color_base[0],
            self.star_color_base[1],
            self.star_color_base[2],
            0.0,
            self.bg_color[0],
            self.bg_color[1],
            self.bg_color[2],
            0.0,
        ];
        let mut out = [0u8; 80];
        for (i, f) in floats.iter().enumerate() {
            out[i * 4..(i + 1) * 4].copy_from_slice(&f.to_le_bytes());
        }
        out
    }
}

/// Mask standalone texture id and frame count for dropped cosmic items.
pub(crate) fn cosmic_world_mask(item_id: &str, cluster_total: i32) -> Option<(&'static str, u32)> {
    match item_id {
        "avaritia:infinity_sword" => Some(("avaritia:item/infinity_sword_mask", 9)),
        "avaritia:infinity_bow" => Some(("avaritia:item/infinity_bow_standby_mask", 9)),
        "avaritia:infinity_helm" => Some(("avaritia:item/infinity_armor_0_mask", 1)),
        "avaritia:infinity_chest" => Some(("avaritia:item/infinity_armor_1_mask", 9)),
        "avaritia:infinity_pants" => Some(("avaritia:item/infinity_armor_2_mask", 9)),
        "avaritia:infinity_shoes" => Some(("avaritia:item/infinity_armor_3_mask", 1)),
        crate::cluster::ITEM if cluster_total >= crate::cluster::MAX_NORMAL_CAPACITY => {
            Some(("avaritia:item/mattercluster_full_mask", 1))
        }
        crate::cluster::ITEM => Some(("avaritia:item/mattercluster_mask", 1)),
        _ => None,
    }
}

/// Extracts `(item_id, cluster_total)` from a client-side `minecraft:item` entity's NBT compound.
///
/// Sunrise at pin `814d486` returns `None` from `ClientHost::item_entity(entity)` (`client_item_entity`),
/// whereas `EntityRef::client_nbt(host)` encodes `Target::Item` via `item_entity_to_nbt`, exposing `Item.id`
/// and `Item.components["minecraft:custom_data"].clusteritems.total`.
pub(crate) fn parse_dropped_item_nbt(entity_nbt: &Compound) -> Option<(String, i32)> {
    let Tag::Compound(item) = entity_nbt.get(&JavaString::from("Item"))? else {
        return None;
    };
    let Tag::String(id_raw) = item.get(&JavaString::from("id"))? else {
        return None;
    };
    let id = id_raw.to_string().ok()?;
    let cluster_total = if id == crate::cluster::ITEM {
        item.get(&JavaString::from("components"))
            .and_then(|t| match t {
                Tag::Compound(c) => c.get(&JavaString::from(crate::cluster::CUSTOM_DATA)),
                _ => None,
            })
            .and_then(|t| match t {
                Tag::Compound(c) => c.get(&JavaString::from(crate::cluster::MAINTAG)),
                _ => None,
            })
            .and_then(|t| match t {
                Tag::Compound(c) => c.get(&JavaString::from(crate::cluster::MAINCOUNTTAG)),
                _ => None,
            })
            .and_then(|t| match t {
                Tag::Int(n) => Some(*n),
                _ => None,
            })
            .unwrap_or(0)
    } else {
        0
    };
    Some((id, cluster_total))
}

/// Camera-relative centre of a dropped cosmic item's billboard, nudged slightly toward the camera
/// so it clears the spinning 3D item mesh while staying depth-tested against world geometry.
pub(crate) fn dropped_billboard_center(
    entity_pos: [f64; 3],
    cam_pos: [f64; 3],
    cam_forward: [f32; 3],
) -> [f32; 3] {
    let rel = [
        (entity_pos[0] - cam_pos[0]) as f32,
        (entity_pos[1] + DROP_CENTER_Y - cam_pos[1]) as f32,
        (entity_pos[2] - cam_pos[2]) as f32,
    ];
    let dist = (rel[0] * rel[0] + rel[1] * rel[1] + rel[2] * rel[2]).sqrt();
    let nudge = (dist * 0.5).min(DROP_CAMERA_NUDGE);
    [
        rel[0] - cam_forward[0] * nudge,
        rel[1] - cam_forward[1] * nudge,
        rel[2] - cam_forward[2] * nudge,
    ]
}

pub(crate) struct UniversiumState {
    pipeline: Mutex<Option<RenderPipelineRef>>,
    warned_draw_err: AtomicBool,
}

impl Default for UniversiumState {
    fn default() -> Self {
        Self {
            pipeline: Mutex::new(None),
            warned_draw_err: AtomicBool::new(false),
        }
    }
}

impl UniversiumState {
    pub(crate) fn register_pipeline(&self, event: &mut RegisterRenderPipelinesEvent<'_>) {
        let Ok(id) = Identifier::parse(PIPELINE_ID) else { return };
        let Ok(shader) = Identifier::parse(SHADER_ID) else { return };
        let Ok(vertex_fmt) = VertexFormat::builder(VertexStepMode::Vertex)
            .attribute("Position", VertexAttributeFormat::Float32x3)
            .attribute("UV0", VertexAttributeFormat::Float32x2)
            .attribute("Color", VertexAttributeFormat::Float32x4)
            .build()
        else {
            return;
        };

        let mask_sampler = Sampler::new(SamplerFilter::Nearest, SamplerAddress::ClampToEdge);
        let star_sampler = Sampler::new(SamplerFilter::Nearest, SamplerAddress::Repeat);

        event.register(
            RenderPipeline::new(id, shader, PipelineBlend::Translucent, WorldDepth::Tested)
                .topology(PrimitiveTopology::Triangles)
                .vertex_binding(0, vertex_fmt)
                .uniform_buffer("UniversiumParams", UniversiumParams::BYTE_LEN)
                .sampler("maskTexture", mask_sampler)
                .sampler("cosmicTexture", star_sampler),
        );
    }

    pub(crate) fn resolve(&self, assets: &dyn RenderAssets) {
        let Ok(id) = Identifier::parse(PIPELINE_ID) else { return };
        let handle = assets.render_pipeline(&id).ok();
        if let Ok(mut guard) = self.pipeline.lock() {
            *guard = handle;
        }
    }

    pub(crate) fn submit_world_drops(
        &self,
        host: &dyn ClientHost,
        event: &mut SubmitCustomGeometryEvent<'_>,
    ) {
        let Some(pipeline) = self.pipeline.lock().ok().and_then(|g| *g) else { return };
        let Some(camera) = host.camera() else { return };
        let Some(player) = host.local_player() else { return };
        let Some(level) = player.entity().level(host) else { return };
        let Ok(stars_id) = Identifier::parse(COSMIC_STARS_ID) else { return };

        let cam_pos = event.view.camera_position();
        let cam_forward = event.view.camera_forward();
        let left = event.view.camera_left();
        let right = [-left[0], -left[1], -left[2]];
        let up = event.view.camera_up();
        let radius = 32.0;
        let min = [cam_pos[0] - radius, cam_pos[1] - radius, cam_pos[2] - radius];
        let max = [cam_pos[0] + radius, cam_pos[1] + radius, cam_pos[2] + radius];

        let mut drops = Vec::new();
        let _ = level.visit_entities_in(host, min, max, &mut |entity| {
            let is_item = entity
                .kind(host)
                .and_then(|k| k.id(host))
                .is_some_and(|id| id == ITEM_ENTITY_KIND);
            if !is_item {
                return ControlFlow::Continue(());
            }
            let Some(nbt) = entity.client_nbt(host) else {
                return ControlFlow::Continue(());
            };
            let Some((item_id, total)) = parse_dropped_item_nbt(&nbt) else {
                return ControlFlow::Continue(());
            };
            let opacity = if item_id == crate::cluster::ITEM {
                crate::cluster::mask_opacity(total)
            } else {
                1.0
            };
            let Some((mask_id, frames)) = cosmic_world_mask(&item_id, total) else {
                return ControlFlow::Continue(());
            };
            if opacity > 0.0
                && let Some(pos) = entity.position(host)
            {
                let center = dropped_billboard_center(pos, cam_pos, cam_forward);
                drops.push((center, mask_id, frames, opacity));
            }
            ControlFlow::Continue(())
        });

        if drops.is_empty() {
            return;
        }

        let sys_ms = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_millis())
            .unwrap_or(0);
        let base_params = UniversiumParams::for_world_frame(sys_ms, camera.yaw, camera.pitch);

        let half = 0.25f32;
        let indices: [u16; 6] = [0, 1, 2, 0, 2, 3];
        let mut idx_bytes = [0u8; 12];
        for (i, idx) in indices.iter().enumerate() {
            idx_bytes[i * 2..(i + 1) * 2].copy_from_slice(&idx.to_le_bytes());
        }

        let tick_frame = (sys_ms / 100) as u32;
        for (center, mask_id_str, frame_count, opacity) in drops {
            let Ok(mask_id) = Identifier::parse(mask_id_str) else { continue };
            let f = if frame_count > 1 { tick_frame % frame_count } else { 0 };
            let v0 = f as f32 / frame_count as f32;
            let v1 = (f + 1) as f32 / frame_count as f32;

            let mut params = base_params;
            params.opacity = opacity;
            let uniform_bytes = params.to_bytes();

            let corners = [
                (
                    [
                        center[0] - right[0] * half - up[0] * half,
                        center[1] - right[1] * half - up[1] * half,
                        center[2] - right[2] * half - up[2] * half,
                    ],
                    [0.0f32, v1],
                ),
                (
                    [
                        center[0] + right[0] * half - up[0] * half,
                        center[1] + right[1] * half - up[1] * half,
                        center[2] + right[2] * half - up[2] * half,
                    ],
                    [1.0f32, v1],
                ),
                (
                    [
                        center[0] + right[0] * half + up[0] * half,
                        center[1] + right[1] * half + up[1] * half,
                        center[2] + right[2] * half + up[2] * half,
                    ],
                    [1.0f32, v0],
                ),
                (
                    [
                        center[0] - right[0] * half + up[0] * half,
                        center[1] - right[1] * half + up[1] * half,
                        center[2] - right[2] * half + up[2] * half,
                    ],
                    [0.0f32, v0],
                ),
            ];

            let mut vbytes = [0u8; 4 * 36];
            for (vi, (p, uv)) in corners.iter().enumerate() {
                let base = vi * 36;
                let vals: [f32; 9] = [p[0], p[1], p[2], uv[0], uv[1], 1.0, 1.0, 1.0, 1.0];
                for (fi, val) in vals.iter().enumerate() {
                    vbytes[base + fi * 4..base + (fi + 1) * 4].copy_from_slice(&val.to_le_bytes());
                }
            }

            let bindings = DrawBindings::new()
                .inline_uniform("UniversiumParams", &uniform_bytes)
                .texture("maskTexture", TextureSource::StandaloneTexture(&mask_id))
                .texture("cosmicTexture", TextureSource::StandaloneTexture(&stars_id));

            if let Err(err) = event.draw.draw_vertices(
                pipeline,
                &[&vbytes],
                Some((IndexFormat::Uint16, &idx_bytes)),
                MeshDraw::indexed(0..6, 0),
                &bindings,
            ) && !self.warned_draw_err.swap(true, Ordering::Relaxed)
            {
                eprintln!("[avaritia] universium draw_vertices failed: {err:?}");
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn universium_params_pack_to_80_std140_bytes() {
        let mut p = UniversiumParams::for_world_frame(5_000, 90.0, 45.0);
        p.opacity = 0.65;
        let bytes = p.to_bytes();
        assert_eq!(bytes.len(), UniversiumParams::BYTE_LEN as usize);
        let f = |slot: usize| f32::from_le_bytes(bytes[slot * 4..(slot + 1) * 4].try_into().unwrap());
        // vec4 lightAndTime (0..16)
        assert_eq!([f(0), f(1), f(2)], [1.0, 1.0, 1.0]);
        assert!((f(3) - 100.0).abs() < 1e-4);
        // vec4 cameraAndScale (16..32)
        assert!((f(4) - std::f32::consts::FRAC_PI_2).abs() < 1e-4);
        assert!((f(5) + std::f32::consts::FRAC_PI_4).abs() < 1e-4);
        assert!((f(6) - 1.0).abs() < 1e-6);
        assert!((f(7) - 0.2).abs() < 1e-6);
        // vec4 starColorMulAndOp (32..48)
        assert!((f(8) - 0.3).abs() < 1e-6);
        assert!((f(9) - 0.4).abs() < 1e-6);
        assert!((f(10) - 0.3).abs() < 1e-6);
        assert!((f(11) - 0.65).abs() < 1e-6);
        // vec4 starColorBase (48..64)
        assert!((f(12) - 0.4).abs() < 1e-6);
        assert!((f(13) - 0.6).abs() < 1e-6);
        assert!((f(14) - 0.7).abs() < 1e-6);
        assert_eq!(f(15), 0.0);
        // vec4 bgColor (64..80): at sys_ms = 5_000, pulse = 0.25 -> sin(pi/2) = 1, cos(pi/2) = 0
        assert!((f(16) - 0.1).abs() < 1e-6);
        assert!((f(17) - 0.3).abs() < 1e-5);
        assert!((f(18) - 0.3).abs() < 1e-5);
        assert_eq!(f(19), 0.0);
    }

    #[test]
    fn parse_dropped_item_nbt_reads_cosmic_items_and_cluster_totals() {
        let sword = Compound::from([(
            "Item".into(),
            Tag::Compound(Compound::from([(
                "id".into(),
                Tag::String("avaritia:infinity_sword".into()),
            )])),
        )]);
        assert_eq!(parse_dropped_item_nbt(&sword), Some(("avaritia:infinity_sword".into(), 0)));

        let cluster = Compound::from([(
            "Item".into(),
            Tag::Compound(Compound::from([
                ("id".into(), Tag::String(crate::cluster::ITEM.into())),
                (
                    "components".into(),
                    Tag::Compound(Compound::from([(
                        crate::cluster::CUSTOM_DATA.into(),
                        Tag::Compound(Compound::from([(
                            crate::cluster::MAINTAG.into(),
                            Tag::Compound(Compound::from([(
                                crate::cluster::MAINCOUNTTAG.into(),
                                Tag::Int(4096),
                            )])),
                        )])),
                    )])),
                ),
            ])),
        )]);
        assert_eq!(parse_dropped_item_nbt(&cluster), Some((crate::cluster::ITEM.into(), 4096)));

        assert_eq!(parse_dropped_item_nbt(&Compound::new()), None);
    }

    #[test]
    fn dropped_billboard_center_nudges_toward_camera_without_overshooting() {
        let c = dropped_billboard_center([0.0, 0.0, 5.0], [0.0, 0.35, 0.0], [0.0, 0.0, 1.0]);
        assert!((c[2] - (5.0 - DROP_CAMERA_NUDGE)).abs() < 1e-5);
        // Very close entity: clamped to half the distance so it stays in front of the camera.
        let near = dropped_billboard_center([0.0, 0.0, 0.2], [0.0, 0.35, 0.0], [0.0, 0.0, 1.0]);
        assert!((near[2] - 0.1).abs() < 1e-5);
    }

    #[test]
    fn cosmic_world_masks_cover_all_cosmic_items() {
        assert_eq!(cosmic_world_mask("avaritia:infinity_sword", 0), Some(("avaritia:item/infinity_sword_mask", 9)));
        assert_eq!(cosmic_world_mask("avaritia:infinity_bow", 0), Some(("avaritia:item/infinity_bow_standby_mask", 9)));
        assert_eq!(cosmic_world_mask("avaritia:infinity_helm", 0), Some(("avaritia:item/infinity_armor_0_mask", 1)));
        let cap = crate::cluster::MAX_NORMAL_CAPACITY;
        assert_eq!(cosmic_world_mask(crate::cluster::ITEM, cap - 1), Some(("avaritia:item/mattercluster_mask", 1)));
        assert_eq!(cosmic_world_mask(crate::cluster::ITEM, cap), Some(("avaritia:item/mattercluster_full_mask", 1)));
        assert_eq!(cosmic_world_mask("avaritia:diamond_lattice", 0), None);
    }
}
