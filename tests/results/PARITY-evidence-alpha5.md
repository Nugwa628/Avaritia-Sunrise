# Alpha 5 entity parity

Source comparison uses GTNH Avaritia 1.100 and Sunrise Dev `814d486`. The Rust tests cover the void's growth, collapse, pull and damage boundaries, and the bow's draw curve, barrage spread and embedded timers. Gameplay is pending.

| Area | Feature | Proposed status | Evidence |
|---|---|---|---|
| Entities | Endest Pearl throw and impact | Untested | The snowball template launches the pearl with vanilla thrown-item consumption and sound. The impact hook consumes the shot and spawns one Gaping Void at contact, offset 0.25 blocks outward for a block face. |
| Entities | Gaping Void lifetime, pull, damage and block griefing | Untested | A saved general entity collapses at age 186 with a radius-6 fiery explosion. The void pulls within 20 blocks and attempts 3 out-of-world damage inside 95% of the current radius. Both griefing settings apply to block removal. |
| Entities | Gaping Void visuals and sound | Untested | Synced age drives the original scale and brightness curves on a camera-facing core and halo. The void plays its original sound and emits portal particles. The atlas renderer approximates the original hemisphere and omits its close-camera fullscreen fade. |
| Entities | Heaven arrow embedding, barrage and cleanup | Untested | A tagged primary arrow reads vanilla's saved embedding state after its tick. It can emit 35 critical children with inherited owner and base damage and no pickup. Primary and child cleanup run after 100 and 20 embedded ticks, respectively. The primary allows creative pickup. |
| Entities | Distinct Heaven arrow types and sword rendering | Engine-blocked | The port uses vanilla arrow simulation and rendering. [sunrise#6131](https://github.com/sunrise-org/sunrise/issues/6131) tracks the custom arrow template. |
| Entities | Immortal item fire and lava resistance | Untested | The ten IDs selected by Java's item overrides carry the fire damage resistance component. Other damage follows Sunrise's ordinary item rules. |
| Entities | Immortal item unlimited lifetime | Untested | The first resident item tick loads the unlimited-age sentinel into any protected drop. Vanilla keeps it eligible for pickup and omits it from stack merging. |

## In-game checks

1. Throw an Endest Pearl at a wall and directly at a mob in survival. Confirm one pearl is consumed and one void appears at each impact, with portal particles, sound, a growing and collapsing core and halo, and no teleport. Test pull using items and mobs, then test creative flight and confirm the void collapses at age 186. Save and reload one active void to check that its age persists.
2. Put stone, obsidian, bedrock and a chest within reach of the void. Observe the periodic destruction and the final blast with both settings enabled, with `endestTileGriefing` disabled, and with `endestGriefing` disabled. Check that protected blocks survive and that the collapse remains audible and damages nearby survival targets.
3. With the gear lane's hook wired in, fire at a solid block with at least 25 blocks of clearance. Confirm one barrage of 35 downward arrows and shooter credit, no survival pickup, and the 100/20-tick cleanup measured from embedding. Test a mob hit without embedding, sword rain switched off, and a plain vanilla arrow. Break the primary's impact block before cleanup and let it re-embed to confirm it rains only once. Verify a saved arrow retains its role and timer after reload.
4. Toss an Infinity Ingot into fire and lava. Check that it stays past 6,000 entity ticks, survives a save and reload, and remains pickable. Repeat with a loot-spawned protected item to exercise a second drop path. Use an ordinary item and the Infinity Bow as controls.
