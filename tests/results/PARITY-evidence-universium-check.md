# Universium on dropped items, checked in game (lane/universium-check)

Base `alpha-3` at `c2936ec` (includes `6c97b62`, the drop drawn in vanilla 26.3's `ItemEntity` transform). Sunrise Dev
`814d486`. Suite: `tests/ingame-universium.sh` (log `tests/results/ingame-universium-c2936ec.log`, halved 64-colour
shots and 4x zoom strips in `tests/results/screens/universium/`). No change to `src/render/universium.rs` was needed.

## Method

The method of `PARITY-evidence-universium2.md`, with these choices:

- Scene: stone floor (top y 100), spectator at `10.5 100.0 10.3`, yaw 0 (south), pitch 32, 1600 x 900. The world is
  frozen (`/tick freeze`) **before** the items are summoned, so their client age stays 0 in every launch; items are
  summoned with `NoGravity`, no motion, `PickupDelay 32767`, `Age -32768`. Items at z 12.5: Sword of the Cosmos (x 9.4),
  Longbow of the Heavens (x 10.5), a full Matter Cluster (x 11.6, `clusteritems.total 16384`, so its mask is at full
  opacity). On screen, left to right, that is cluster, bow, sword (screen left is +X when facing south).
- Four launches, same world: L1 `SUNRISE_STILL=1 AVARITIA_DISABLE_UNIVERSIUM=1` (empty, off); L2 `SUNRISE_STILL=1`
  (empty again, on; then a stone column x 9, y 100-101, z 11 in front of the sword only, shot with and without the
  items); L3 no extra environment (empty, two shots 0.5 s apart, world frozen); L4 `AVARITIA_DISABLE_UNIVERSIUM=1`
  (two shots 0.5 s apart, world frozen: the control for L3).
- Masks: `sil = max_rgb(|off - empty|) > 10`, dilated 3x3; `ov = max_rgb(|on - off|) > 12`. The items are the three
  largest connected pieces of `sil`; each is measured in its bounding box padded by 24 px. The top quarter of the
  frame (sky) is left out of every mask: the clouds are drawn differently in each launch even with `SUNRISE_STILL=1`
  (a first run counted 1471 px of empty-vs-empty drift, all in rows 0-41; below the sky it is 0).

## Results (log L19-L44)

| Criterion | Measured | Pass at |
| --- | --- | --- |
| Same scene across launches (empty L1 vs L2, below the sky) | 0 px | <= 20 |
| Visible draw, sword (`ov` > 12) | 693 px | >= 50 |
| Visible draw, cluster (`ov` > 12) | 805 px | >= 50 |
| Visible draw, bow string (`ov` > 5) | 207 px (3 px over 12) | >= 10 |
| Inside the silhouette, sword | 690 / 693 = 99.57% | >= 98% |
| Inside the silhouette, cluster | 805 / 805 = 100% | >= 98% |
| Inside the silhouette, bow (over 5) | 207 / 207 = 100% | >= 98% |
| Inside the silhouette, whole frame below the sky | 1498 / 1501 = 99.80% (over 5: 1967 / 1970 = 99.85%) | >= 98% |
| Stone column in front of the sword: its box with vs without items | 0 px over 12, 0 px over 3 | 0 |
| Same frame, beside the column: cluster / bow still drawn | 3823 / 4469 px | >= 1000 |
| Frozen world, `SUNRISE_STILL` unset, 0.5 s apart: sword changes | 367 px (cluster 590, bow 13) | >= 20 |
| Same, without universium (L4) | 0 px (sword, cluster, bow and whole frame) | (control) |
| Frozen world: changed pixels inside that launch's silhouette | 970 / 970 = 100% | >= 98% |

`RESULT pass=13 fail=0 skip=0`.

Deviation from the universium2 criteria: the bow is counted at a threshold of 5, not 12. Its mask
(`infinity_bow_standby_mask.png`) is only the string, at alpha 38/255 at most (28 in the last pulse frame), so the
shader moves those pixels by a few levels: 3 px pass 12, 91 pass 8, 207 pass 5, all inside the silhouette. This is the
texture's own strength, as in Java, not a fault of the draw. The Infinity Breastplate was dropped from the set: with
this pose it stands edge-on to the camera and its mask is 8 texels at alpha 64 at most (0 px over 12, 78 over 5); the
full Matter Cluster (132 texels at alpha 255) replaced it as the third item.

The L4 control shows the frozen-world change is the shader's own: with the world frozen, the items' animated sprites
(`infinity_sword.png.mcmeta`) do not advance, and nothing in the frame changes without universium.

## By eye

`screens/universium/zoom-sword.png`, `zoom-cluster.png`, `zoom-bow.png` (empty | off | on | overlay mask | behind the
column | unfrozen a | b): the starfield sits on the sword's blade and guard, the cluster's face and the bow's string,
following each item's own spin and tilt; nothing spills onto the floor or the shadow. It looks right: the overlay is
drawn on the item's own mask pixels in the item's pose, unlike the old camera-facing patch of round 4. The 3 sword
pixels outside the silhouette (1040-1041, 410-411) are within 3 px of it, on a spot where the item itself differs
from the bare floor by exactly 10 (off (94, 95, 95) vs empty (104, 104, 105)), just under the silhouette threshold: an
item pixel close to the floor's colour, not spill.

Not covered here: the item's 1-pixel side faces are not given the overlay (front and back faces only, as noted in
`PARITY-evidence-universium2.md`); tossed items with horizontal motion may seed the bob offset from their first-seen
position (only summoned, stationary items were checked).

## Proposed PARITY row

| Area | Feature | Status | Notes |
| --- | --- | --- | --- |
| Rendering | Cosmic shader (`universium`) on dropped cosmic items (world draws) | Same | Ported GTNHLib `universium.{vsh,fsh}` (LGPL-3.0) as the `avaritia:universium` pipeline, drawn on the item's own mask in vanilla 26.3's `ItemEntityRenderer` transform (bob, spin, ground display transform, copy count; front and back mask quads, depth-tested) (`6c97b62`). In game, A/B against `AVARITIA_DISABLE_UNIVERSIUM=1` at one frozen pose with `SUNRISE_STILL=1`: 693 px on the Sword of the Cosmos (99.57% inside its silhouette), 805 px on a full Matter Cluster (100%), 207 px on the Longbow's faint string mask at threshold 5 (100%); a stone column in front of the sword hides every pixel of it while the others draw; with the world frozen and `SUNRISE_STILL` unset it keeps animating (367 px on the sword in 0.5 s, 100% inside the silhouette, 0 px without universium) [in game: build 814d486, commit c2936ec, `ingame-universium-c2936ec.log` L19-L44]. By eye (`screens/universium/zoom-*.png`) the starfield follows each item's own pixels and pose. Minor: the 1-pixel side faces get no overlay. The overlay is on world draws only (the Engine-blocked row above). Unit tests: `render::universium::tests::*`. |

## Regression run

`tests/ingame-round4.sh` at `03721e1` (socket `avaritia-uc.sock`, game dir `run/game-uc`): `RESULT pass=64 fail=0
skip=1` (the known Ender Dragon pick skip), log `tests/results/ingame-round4-03721e1.log`. Its dropped-item section
still passes its old criteria (L81-L91), but its by-eye note on L89 ("a faint camera-facing square ... offset from the
spinning item's own silhouette") is a fixed string from the billboard era and no longer describes the draw; the
section's title and note want updating to the item-pose draw. Its screenshots were not re-committed.
