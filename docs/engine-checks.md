# Sunrise engine checks for Avaritia

Scope is plan section 5 at **Sunrise Dev `814d486a73389a36d02a4e5b1e04e43edd13a439`**. The manifest, SDK check and Sunrise source checkout agree on the pin. Verdicts describe the engine interfaces. The gameplay checks below are pending.

Paths under `docs/modding/src/` and `crates/` refer to `ref/sunrise/`. References beginning with `vocab/` abbreviate `.sunrise/sdk/api/crates/sunrise-mod-vocab/`. References beginning with `Avaritia/` abbreviate `ref/Avaritia/src/main/java/fox/spiteful/avaritia/`.

## 1. Cosmic shader on items and armour

**Partial.** World draws can bind a rewritten `universium` core shader. Special item models submit geometry in GUI slots and first person. The custom pipeline is **Not available** through those item draws. The worn armour model and wings are **Available** through entity layers. The custom shader on those layers is **Not available** through the layer collector.

- `docs/modding/src/how-to/client/render-pipelines.md:3–8,39–50` says “submit quads through a `WorldDrawContext`” and lists the vanilla inputs Sunrise binds. GTNHLib uses legacy vertex inputs such as `gl_ModelViewMatrix` and `ftransform()` and takes two textures and an array of cosmic atlas UVs. Keep the shader math and rewrite its entry points and bindings for core GLSL. `ref/GTNHLib/src/main/resources/assets/gtnhlib/shaders/avaritia/universium.vert:8–13` and `universium.frag:9–27,50–51,165` in the same directory.
- `docs/modding/src/how-to/client/special-item-renderers.md:132–160` gives the special renderer a display context, optional level time, partial tick and optional holder. The collector accepts `Custom(RenderTypeRef)`, but “the setup's other texture bindings and its `pipeline` are not used by item draws yet”. The item path can apply layering, atlas UV offset or glint, lightmap use and outline handling. GUI slots resolve `DisplayContext::Gui`; hands resolve the respective first-person context and call `submit_item_world`. See `crates/sunrise-client-gameplay/src/game/interface/item_draw.rs:866–889`, `frame_geometry.rs:421–449` in the same directory, and `crates/sunrise-client/src/item_render/registered_special.rs:447–485` for render-type resolution and quad collection.
- `docs/modding/src/how-to/client/entity-layers.md:3–16,45–56,169–180` exposes the posed living model, extracted render data, and a `BlockEntityDrawContext` with time and entity light. It draws on the player in third person and the inventory preview. The stock armour redraw covers base, glint and trim (lines 136–167). The layer collector offers atlas/texture, item and model draws (`vocab/src/host/draw.rs:335–606`). Custom pipeline draws live on separate contexts (`vocab/src/host/draw.rs:787–820,1005–1043`). The first-person `render_hand` hook also uses a collector built on `BlockEntityDrawContext` (`vocab/src/client/first_person.rs:5–13`).

| Input | Custom world draw | GUI/hand special model and worn armour layer |
|---|---|---|
| Time | Shared `Globals.GameTime` or mod-supplied time in a uniform block. GTNHLib uses a looping client clock. | Special models read optional level time and partial tick. Worn layers read draw time. Use them to select geometry or a texture frame. |
| Yaw/pitch | Read the client camera or player orientation and pack the angles into a mod uniform block. Camera angles are degrees. GTNHLib converts player yaw and negated pitch to radians and uses zero angles for the inventory effect. | Special extraction can read the camera through `ClientHost`. Worn layers receive body yaw and head pitch and can receive additional extracted data. These values can drive pose or UV selection. |
| Light | Use vertex `Color` or send a `lightlevel` vector in the uniform block. | Special models inherit or override packed light and can choose lightmap-only shading. Layers receive packed entity light and can control lighting through the draw context. |
| Mask and cosmic atlas | `.textured(...)` gives the built-in atlas binding. For separate mask and star textures, declare named samplers and bind them on a direct draw. Send cosmic atlas UVs in the uniform block or compute them from the atlas layout. | The item mask can be the alpha of a baked overlay sprite using the normal item atlas. Worn geometry can use a masked texture. The collectors have no per-draw GLSL uniforms or pair of mod shader samplers. |

Uniform and sampler evidence is `vocab/src/client/render_pipeline.rs:466–489,3287–3304` (“inline std140 uniform” and “combined image sampler”), `vocab/src/host/client_view.rs:85–90`, `vocab/src/client/types.rs:315–341`, `vocab/src/host/draw.rs:380–430`, and GTNHLib's `UniversiumShader.java:113–137` under `ref/GTNHLib/src/main/java/com/gtnewhorizon/gtnhlib/client/renderer/postprocessing/shaders/`.

**Workaround and issue proposal.** Ship an animated masked item sprite using the normal item renderer. Draw wings and a textured mask in a posed player layer. File a render API issue to honor `RenderSetup.pipeline` and its textures on special model submissions in the GUI and hand passes, with per-draw uniform bindings and packed light. Request the same pipeline and binding support for posed entity layer submissions. A camera-relative world quad can prototype the GLSL.

**Minimal game test.** Register a test shader with unmistakable output and a time-, camera- and mask-dependent result. Use the same handle for a world quad and a special item model. Compare an inventory slot and each first-person hand in daylight and darkness, then check the wing and mask geometry in third person and the inventory player preview.

## 2. Infinity armour flight

**Available.** Read `PlayerRef::abilities(host)`, edit `may_fly` and, on revocation, clear `flying` if flight permission is being removed. Write the resulting `PlayerAbilities` through `PlayerRef::set_abilities(&mut dyn ServerHost, abilities)`. Granting `may_fly` lets the player use the normal flight toggle.

- `vocab/generated/mod_api_generated_host.rs:6599,6613` exposes the getter and setter. `vocab/src/entity/types.rs:1695–1709` defines the ability fields. `vocab/src/host/player_modes.rs:49–74` says the setter “Stores a server player's `Abilities` and tells their client”. It also says abilities are saved and game-mode changes rewrite them. The setter implementation writes both flags to the authoritative body in `crates/sunrise-gameplay/src/game/modding/native_server_server.rs:898–932`. The network turn sends an abilities packet when the stored flags change (`crates/sunrise-gameplay/src/game/network/lan_actions/turns_server.rs:834–845`).
- `docs/modding/src/concepts/native-route/2-mixins.md:3–7,46–56` describes a supported escape hatch at this pin. A helper can see the target module's private fields, and a bridge can expose a field or method outside that scope. The public setter provides the write and sync for this feature.
- Joeypc6's AdventureBackpack copter and jetpack apply client-side thrust/hover via `set_delta_movement` and reset fall distance for their own flight mechanics. Those examples preserve the packs' powered movement and use synced equipment data. See `ref/AdventureBackpack-Sunrise/src/flight/copter.rs:188–235` and `ref/AdventureBackpack-Sunrise/src/flight/jetpack.rs:273–291` at `35bb05e`. The checked Backpack, IronChests, GuideME and JEI manifests and Rust sources offered no creative-flight setter or mixin example.

**Implementation.** Reconcile on equipment and player lifecycle changes. Preserve unrelated abilities and track when the armour grants permission so revocation preserves creative/spectator or pre-existing flight. Account for save/rejoin while the grant is active and mode changes that reset abilities.

**Minimal game test.** On a survival client connected to the server, equip the required armour, double-tap jump and remove a piece while airborne. Confirm the client and server agree on the grant and revocation. Repeat the removal in creative and rejoin after saving with the armour grant active.

## 3. Endest Pearl, Gaping Void and Heaven arrows

### Endest Pearl and Gaping Void

**Available** for the thrown item and authoritative stationary effect. The public API supports the effect directly as a general entity.

- `docs/modding/src/reference/porting-from-1.7.10.md:58` maps entity registration to content entity types and Parts, with vanilla AI parameterised. `docs/modding/src/how-to/content-mods.md:973–1003` documents a custom `minecraft:snowball` template, item rendering and configurable damage, plus explicit spawn or owner-based launch. `vocab/generated/mod_api_generated.rs:4785,16884–16898` exposes `projectile_impact` with projectile, owner, contact point and target. The hook contract says “Cancellation alone leaves the projectile alive” and documents `EntityRef::discard` to consume it. See `vocab/src/hooks/interaction_key_mapping_triggered.rs:4–26`.
- `docs/modding/src/how-to/world/spawning.md:507–526` says a code-declared `SpawnBody::General` keeps its owner and state attachments. `vocab/src/hooks/general_entity_tick.rs:4–34` says “Nothing applies gravity or moves the row” and tells the owner Part each server tick in entity-ticking chunks. `vocab/generated/mod_api_generated.rs:12466` exposes the Part callback. `LevelRef::visit_entities_in`, velocity changes, `EntityRef::hurt`, `LevelRef::destroy_block` and `EntityRef::discard` provide the effect operations (`vocab/src/host/level_entities.rs:75–94`, `vocab/src/entity/move_write_error.rs:129–150`, `vocab/generated/mod_api_generated_host.rs:950,1342,2484`).
- A vanilla `minecraft:marker` or display can also be summoned via `LevelRef::summon`; marker residency is handled explicitly, and the SDK documents `minecraft:item_display` as a summon example. These use vanilla families, so pair one with a server tick and stored state if used. A general row owns its own tick and can have a custom entity renderer. See `crates/sunrise-gameplay/src/game/entities/resident_walk.rs:418–421`, `vocab/src/host/level_spawning.rs:208–231` and `docs/modding/src/how-to/client/entity-renderers.md`.

**Implementation.** Spawn the void at the Endest Pearl contact point and consume the shot. Keep lifetime and owner state on the void. Tick the original pull, damage and block rules. When the age reaches 186, use the explosion host call for the collapse and discard the entity (`Avaritia/entity/EntityGapingVoid.java:20,39–53`, `vocab/src/host/level_effects.rs:184–210`). A general row ticks only in entity-ticking chunks.

**Minimal game test.** Throw into a wall and then directly at a mob. Confirm one void per throw, centred at contact with no player teleport, and check pull, damage and block removal against eligible and protected targets. Confirm the collapse and removal when its age reaches 186 ticks.

### Heaven arrows

**Partial.** A separate mod arrow type with vanilla arrow behavior is **Not available**. The pin can launch vanilla arrows with chosen velocity through the NBT summon route. `SpawnBody::Arrow` is absent.

- [sunrise#6131](https://github.com/sunrise-org/sunrise/issues/6131) requests an arrow template with its own rendering, ammo and pickup logic, as well as returning thrown and fishing templates. Joeypc6 reports that the Tinkers port instead “fires a vanilla arrow carrying the tool”. The pin still lists `minecraft:snowball` and eight living templates in `crates/sunrise-mod-package/src/content.rs:1163–1176`. The SDK lists `Thrown`, `Living` and `General` in `vocab/src/world/types.rs:1181–1197`. The rotation-based projectile host call is also for thrown items (`vocab/src/host/projectiles.rs:7–40`).
- `LevelRef::summon(host, "minecraft:arrow", pos, nbt)` uses the summon loader. `crates/sunrise-gameplay/src/game/administration/commands/data.rs:992–1026` stages the supplied compound, and `data_server.rs:1442–1466,1527–1533` in the same directory resolves the spawned projectile. The arrow codec explicitly reads `Motion`, `Rotation`, `Owner`, `damage`, `crit` and `pickup` (`crates/sunrise-sim/src/entity_nbt/projectiles.rs:90–129`). `crates/sunrise-gameplay/src/game/world/persist/object_memory.rs:166–187` claims the owner and adds the arrow. `vocab/src/host/projectiles.rs:89–135` also exposes post-spawn owner, pickup and critical writes on a resolved projectile.
- The original starts the rain on the primary's first embedded tick when sword rain is enabled. The barrage makes 35 critical children, 25 blocks above the primary, with the same damage and shooter (`Avaritia/entity/EntityHeavenArrow.java:33–53,77–97`). The pin reports vanilla arrow contacts via `projectile_impact`. That hook reports contact before the game's impact handling. The server's `EntityRef::nbt` can read the saved `inGround` flag after the tick (`vocab/generated/mod_api_generated_host.rs:974`, `crates/sunrise-sim/src/entity_nbt/projectiles.rs:40–59`).

**Workaround and issue proposal.** Mark the primary vanilla arrow when Longbow of the Heavens launches it. Confirm embedding after the tick, consume the primary's marker once and summon vanilla children with downward `Motion`, shooter `Owner` and no pickup. Track children separately for cleanup. The original removes the primary after 100 embedded ticks and children after 20 (`Avaritia/entity/EntityHeavenArrow.java:51–53`, `Avaritia/entity/EntityHeavenSubArrow.java:28–35`). Use [sunrise#6131](https://github.com/sunrise-org/sunrise/issues/6131) for a distinct arrow type. Ask for a typed positioned vanilla-arrow spawn if the NBT workaround needs a public API with launch semantics.

**Minimal game test.** Fire into a solid block and confirm one barrage, downward spread, child damage and shooter credit. Verify a hit on a mob without embedding produces no barrage. Check cleanup and pickup, and fire a plain vanilla arrow as a control.

## 4. Immortal Item and Infinity sword damage

### Immortal Item

**Available.** Set fire and lava resistance through the item component. Unlimited lifetime can be set at creation or by merging the `Age` sentinel into a resident dropped item's NBT. The item handle and scope have no dedicated age setter.

- `docs/modding/src/how-to/content-mods.md:851–860` shows `minecraft:damage_resistant` with `#minecraft:is_fire`. The item damage path checks the stack including that default component (`crates/sunrise-gameplay/src/game/entities/item_hurt.rs:169–174`). Use it on the relevant Avaritia item IDs. The original also guards against non-fire damage (`Avaritia/entity/EntityImmortalItem.java:29–45`). That needs a separate scoped damage decision if included in the port.
- `vocab/src/hooks/on_entity_item_update.rs:4–20` exposes the stack and movement on each drop's pre-update. Canceling skips vanilla movement, pickup-delay countdown, merging and lifetime together. `vocab/src/host/item_entities.rs:29–41,59–79` and `vocab/src/entity/entity_scopes.rs:336–382` show the available item reads and writes. `vocab/src/hooks/item_expire.rs:4–18` says extensions “cannot exceed a total lifespan of 32766 ticks”. Pickup notice and control hooks exist in `docs/modding/src/how-to/entities/entity-hooks.md:346–370`.
- Set `ItemDrop::UNLIMITED_LIFETIME` as the starting age where the drop producer exposes it, such as prepared block and living drops (`vocab/src/item/types.rs:265–310`, `vocab/src/block/prepared_drops.rs:359–369`, `vocab/src/hooks/living_drops.rs:24–32`). A mod-controlled `LevelRef::summon` of `minecraft:item` can also set `Age` to the short sentinel `-32768`. The loader restores it, and the tick skips incrementing it (`crates/sunrise-sim/src/entity_nbt.rs:1068–1101`, `crates/sunrise-sim/src/entities.rs:664–667`). Ordinary `spawn_item` only accepts stack, position and pickup delay (`vocab/src/host/level_entities.rs:208–228`). The sentinel takes the vanilla non-merging path (`crates/sunrise-sim/src/entities.rs:765–777`).
- For a resident item, `EntityRef::merge_nbt` invokes the same merge and reload as the data command (`vocab/generated/mod_api_generated_host.rs:985`, `crates/sunrise-gameplay/src/game/modding/native_entity_data.rs:41–56`). The `Target::Item` arm decodes the merged NBT and writes it back to the existing entity slot, retaining join order, bob offset, RNG and synced fire (`crates/sunrise-gameplay/src/game/administration/commands/data_server.rs:267–281`).

**Implementation.** Use unlimited starting age when available. For existing drops, read the age and merge only `Age: -32768s` once the item is resident, for example on its first update, then let the ordinary tick run. The merge is a full saved-state reload, so verify motion, pickup, stack components and any custom attachment state in game. A dedicated live `set_unlimited_lifetime` would avoid that reload.

**Minimal game test.** Drop a tagged item into fire and lava, let it stay in an entity-ticking chunk past normal expiry, save and reload, then pick it up. Verify both a normal inventory toss and a prepared drop. Check that an ordinary item still despawns and burns.

### Infinity sword

**Available** for bypassing the creative ability and ordinary invulnerability guards with a damage type. One-hit execution parity remains **Untested** for protected targets and boss phases.

- `vocab/src/host/entity_damage.rs:106–128` says the host keeps the “exact registered `damage_type` id” and runs the normal damage path. In `crates/sunrise-world/src/player_hurt.rs:42–47`, the ability guard rejects only when `ability_invulnerable()` is true and `bypasses_invulnerability` is false. `crates/sunrise-sim/src/health/environment.rs:652–653` reads that flag from `minecraft:bypasses_invulnerability`. The Wither's spawn invulnerability also checks the tag (`crates/sunrise-sim/src/mobs/wither.rs:525`). The dragon has independent source and phase checks (`crates/sunrise-gameplay/src/game/mobs/dragon.rs:1725–1751,1787–1796`).
- `docs/modding/src/how-to/entities/refused-damage-attempts.md:3–17` explains that the invulnerability event changes the base decision and the surrounding player predicates still apply ability, PvP and other guards. The sword can use the early server `ItemPart::on_left_click_entity` hook, which runs before vanilla damage (`vocab/src/hooks/item_attack.rs:4–14`). The original separates execution and creative bypass and has exceptions for Infinity armour and actively blocking with an Infinity sword (`Avaritia/items/tools/ItemSwordInfinity.java:51–95`).

**Implementation.** Register a damage type and append it to `minecraft:bypasses_invulnerability` for the enabled bypass path. Select the armour and cooldown tags according to the attack mode. Pass the attacking player to `EntityRef::hurt` for attribution. Preserve the original toggle and target exceptions. Assess boss behavior through the named damage path before considering a dedicated execution API.

**Minimal game test.** With PvP on, hit a creative target with the bypass both enabled and disabled. Check health, death message and credit with the bypass enabled, then repeat on a target with Infinity armour and one actively blocking with the sword. Hit an `Invulnerable` mob and a Wither during its spawn phase, and verify actual health and death on a perched and a flying dragon.

## Proposed PARITY.md rows

| Area | Feature | Status | Notes |
|---|---|---|---|
| Rendering | Cosmic shader in GUI slots and first-person hands | Engine-blocked | Special models submit item geometry but ignore the custom pipeline. Use an animated masked sprite. |
| Rendering | Worn Infinity armour model and wings | Untested | Posed player layers are available. Check world and inventory preview. |
| Rendering | Worn armour cosmic shader | Engine-blocked | Entity layer collector lacks custom pipeline and draw bindings. Use a textured mask layer. |
| Armour | Infinity creative-style flight | Untested | Pinned ability read/write and sync are available. Check equip, revoke and rejoin. |
| Projectiles | Endest Pearl and Gaping Void | Untested | Snowball-template shot, impact hook and a ticking general entity. |
| Projectiles | Heaven arrow rain | Untested | Mark a primary vanilla arrow and spawn children via summon with motion and owner. |
| Projectiles | Custom Heaven arrow entity type and rendering | Engine-blocked | Vanilla-arrow workaround. Track [sunrise#6131](https://github.com/sunrise-org/sunrise/issues/6131). |
| Items | Immortal Item fire and lava resistance | Untested | `damage_resistant` with the fire damage tag. |
| Items | Immortal Item unlimited lifetime across drop paths | Untested | Use unlimited starting age for controlled drops or merge the age sentinel into a resident item. |
| Combat | Infinity sword bypass and execution | Untested | Tagged damage type and early item attack hook. Verify creative targets, exceptions and bosses. |

Temporary compile probes passed with `cargo check --test a1_engine_probe` and `cargo check --test a1_engine_nbt_probe`. They covered ability read/write, general spawn, vanilla arrow summon with motion, entity velocity and damage, live NBT read/merge, and inline uniform and texture bindings. Both probes were removed. Runtime behavior requires the game tests above.
