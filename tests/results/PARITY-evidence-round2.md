# Round 2 in-game evidence (lane/ingame-round2b)

Everything here ran in game on Sunrise Dev build `814d486` at commit `36157ce`. The branch is `lane/ingame-round2b`: `db4617f` plus `lane/ingame-round2` at `2721979`. All four suites were driven through `sunrise-ctl`, one after another, on the same commit:

| Suite | Log | Result |
|---|---|---|
| `tests/ingame.sh` | [`ingame-36157ce.log`](ingame-36157ce.log) | `RESULT pass=202 fail=0 skip=0` |
| `tests/ingame-next.sh` | [`ingame-next-36157ce.log`](ingame-next-36157ce.log) | `RESULT pass=95 fail=0 skip=0` |
| `tests/ingame-coverage.sh` | [`ingame-coverage-36157ce.log`](ingame-coverage-36157ce.log) | `RESULT pass=241 fail=0 skip=0` |
| `tests/ingame-round2.sh` | [`ingame-round2-36157ce.log`](ingame-round2-36157ce.log) | `RESULT pass=86 fail=0 skip=0` |

"L*n*" means line *n* of `ingame-round2-36157ce.log`. The screenshots are in `screens/round2/`. PARITY.md is not changed here; the statuses below are proposals for its rows.

## The run at 2721979: 2 FAILs and 1 SKIP, all three in the test harness

| Problem at 2721979 | What it was | Fix (36157ce, `tests/ingame-round2.sh`) |
|---|---|---|
| `FAIL   carrying custom_data {ore: "minecraft:ancient_debris"}: []` | **Harness.** The mod was right. The 5 Fractured Ores (`{"minecraft:custom_data":{ore:"minecraft:ancient_debris"}}`, count 5) lay on the ground 1.9 blocks from the player, which is outside the pickup reach. The check read only the hotbar. | The check now reads the ground and the inventory that `fractured_mine` saved (L132). |
| `FAIL the game log names JEI as loaded:` | **Harness.** The game never writes mod names to its log. JEI did load: `mod.jei:true` in `sunrise-mods.txt` beside `options.txt` turns it on, as the docs say in `players/installing-mods.md`. The built-in JEI's `sunrise-mod.toml` has `default_enabled = false`. | The check now reads `sunrise-enabled-mods.json` in the content the game prepared for the launch (the directory comes from the log line `Sunrise: content from N mod(s) in <dir>`). That file shows `"jei":"both"` with JEI on (L145) and no `jei` entry by default (L4). The R/U lookups became checks: each opens JEI's recipe screen (L147-L159). |
| `SKIP phase 4: the op's client did not join` | **Harness, caused by phase 3.** Phase 3's click-area step crashed: `line 529: 534.0: syntax error: invalid arithmetic operator`, because `gui_size` comes back as floats. Bash dropped the rest of `phase3`, including its `jei false`, so the clients kept JEI on while the server ran without it. Every client was refused with `Your mods don't match this server's. These mods are not on this server: jei 26.3.0` (`game-r2-R2Op.log`, `server.out`). | `gui_size` is now truncated to integers. Phase 4 switches JEI off itself and deletes the world before its build launch, because a world played with JEI stops at Sunrise's missing-mods prompt (`"mode":"missing-mods","missing":[{"mod":"jei"}]`). |

Phase 4 had never run before, and its first run showed one more harness fault. The wings check required fewer than 1000 teal pixels after the guest landed, but the landed shot holds 2010. They come from the op's sword in hand and the guest's chestplate, which are in the flying shot too, and the screenshots show no wings after landing. The check now requires the flying shot to have more than 10000 teal pixels over the landed one, with fewer than 4000 in the landed one (L180: 24381 flying, 2010 landed).

No bug in the mod was found this round.

## Checks, by PARITY row

| Row | Proposed status | Evidence |
|---|---|---|
| Matter Cluster: names by total, right-click spill, offhand/creative/empty/super-critical, tooltip and fill icon | Done (in game) | L6-L31; `cluster-*.png` |
| Neutronium Compressor shift-click routing | Done (in game) | L32-L43 |
| Cluster Opener broken with contents and a full output | Done (in game) | L44-L50 |
| Sword of the Cosmos death messages (incl. a named tamed wolf told to its owner) and tooltip | Done (in game) | L51-L89; `sword-tooltip*.png` |
| Infinity Breastplate cures harmful effects, keeps beneficial ones | Done (in game) | L90-L96 |
| Gaping Void fullscreen fade | Done (in game) | L97-L118; `void-*.png` |
| Singularity tint, `flashyAnimations` true and false | Done (in game) | L119-L122, L140-L143; `singularit*.png` |
| Skullfire `skeletonTypes` | Done (in game) | L127-L129 |
| Fractured Ores (off by default; on: 5 tagged ores from Ancient Debris, names, smelting) | Done (in game) | L123-L125, L130-L139; `fractured-ores.png` |
| Recipe panel in the built-in JEI (`src/panel.rs`): categories, R/U lookups, click areas | Done (in game, with JEI switched on) | L144-L164. The Xtreme Shapeless, Xtreme Crafting and Neutronium Compressor categories: `jei-catalyst-r.png`, `jei-dire-table-u.png`, `jei-iron-singularity-r.png`, `jei-compressor-u.png`. Clicking the Dire table's arrow opens Xtreme Crafting (`jei-dire-click.png`). Clicking the compressor's arrow opens JEI's screen (`jei-compressor-click.png`). |
| Spawn protection vs. the World Breaker hammer (op / non-op, inside / outside the radius) | Done (in game, dedicated server) | L168-L171 |
| Sword of the Cosmos on a creative player and the creative-kill advancement; a player in full Infinity takes 4 | Done (in game, two clients) | L172-L175 |
| Other players' wings (from a synced list) | Done (in game, two clients) | L176-L180; `other-player-wings.png`, `other-player-landed.png` |
| Player death messages from the sword | Done (in game, two clients) | L181- |
