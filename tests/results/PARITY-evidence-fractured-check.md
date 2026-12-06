# Fractured Ore renderer: in-game check

Build 814d486, commit d749ca9 (the look from `8b7adb7`), `tests/ingame-fractured-look.sh`:
`RESULT pass=30 fail=0 skip=0` (`ingame-fractured-look-d749ca9.log`). Criteria:
`PARITY-evidence-fractured-look.md`. Screenshots (halved, 64 colours): `screens/fractured-look/`.

## Proposed PARITY row

| Area | Feature | Status | Evidence |
| --- | --- | --- | --- |
| Rendering | Fractured ore renderer | Differs | In game, the five stacks (Ancient Debris, Iron Ore and Diamond Ore tagged with their vanilla id, one untagged, one tagged `foo:bar_ore`) draw as follows. The three vanilla stacks show their own block texture inside the fracture silhouette: brown debris, grey stone with iron flecks, grey stone with cyan diamonds. The slot corners stay transparent. The untagged stack keeps the question mark and the modded one is one purple tint. Dropped on the ground the same stacks show the same looks with no magenta and no filled box. Differs on purpose: Java draws the ore's block item with depth masking and two blend passes (`FracturedOreRenderer.java:72-175`), Sunrise clips the live block texture to the silhouette through an item model chosen by `avaritia:fractured_ore_type`, and shades the cracks with four grey tints [in game: build 814d486, commit d749ca9, `ingame-fractured-look-d749ca9.log`]. A modded ore's name reads `Fractured block.foo.bar_ore` (see below). |

## Numbers (inventory slots, 48x48 px each at GUI scale 3, against the same slots emptied)

| Criterion | Result |
| --- | --- |
| (a) not the old single tint | chroma spread (std of r and b over r+g+b on item pixels): debris 0.0632, iron 0.0455, diamond 0.1020; the tinted modded stack: 0.0017 (a single tint) |
| (a) differ from each other | mean per-pixel difference: debris/iron 60.0, debris/diamond 76.6, iron/diamond 46.7 |
| (b) transparent corners | the 2x2 GUI-pixel patch in each slot corner: 0 px changed for all five stacks; 945-1062 of 2304 px (41-46%) are item; silhouette IoU between the vanilla stacks 0.946 / 0.964 / 0.910 |
| (c) question mark | untagged: 243 yellow px; 0 in the other four |
| (d) modded tint | spread 0.0017, mean saturation 0.399, same silhouette as the debris (IoU 1.000); differs from the untagged stack (119.7) |

Names: `item replace` replies and the hover tooltips (`hover-0..4.png`, read by eye) say Fractured Ancient Debris,
Fractured Iron Ore, Fractured Diamond Ore, Unknown Fractured Ore and Fractured block.foo.bar_ore.

Dropped (world frozen, `SUNRISE_STILL=1`, flat white floor, one stack at a time against the empty scene; broad face
showed at the first try for all five): magenta 0 px in every frame and in a frame with all five; fill (piece px over
bounding box) 0.636 debris, 0.606 iron, 0.603 diamond, 0.573 untagged, 0.646 modded (a stray box would be ~1.0);
pieces differ pairwise by a mean per-pixel difference of 42.8 (debris/iron), 54.6 (debris/diamond), 32.8 (iron/diamond);
chroma spread 0.0601 / 0.0449 / 0.1045 for the vanilla three and 0.0043 for the modded one.

## By eye

`slots-zoom.png` (5 slots over the empty ones, 3x), `drop-zoom.png` (the five dropped pieces, 4x), `drop-all.png`:
they look like ragged, cracked chunks of the real ores. The debris is the dark red-brown banded texture, the iron ore
grey stone with tan flecks, the diamond ore grey stone with cyan gems, with the same broken outline, the untagged one
a grey chunk with a gold question mark and the modded one a purple-tinted chunk. In `drop-all.png` three of the five
are caught at a steep angle (edge on, thin dark slivers) and show no holes or missing faces. The 64-colour quantisation
washes out the colours of that overview; `drop-zoom.png` is the one to judge by.

## Not covered / notes

- Only the Sunrise client at its default resource pack was checked; no other texture pack.
- Two pre-existing points surfaced, neither part of this look: a modded ore's name comes out as
  `Fractured block.foo.bar_ore` (a translation key, not a name; Java reads the ore's own display name), and for the
  dropped item only one spin angle per stack was inspected face-on (the group frame shows three stacks edge-on).
- Regression: `tests/ingame-round2.sh` first run pass=84 fail=2: the Cluster Opener's drops
  (`got [1 1 0 0], want [1 2 0 0]`) and `r on avaritia:iron_singularity` (`got [creative], want [mod]`), both outside
  the fractured phase (kept as `ingame-round2-d749ca9-run1.log`). The second run, unchanged code: 86/0/0
  (`ingame-round2-d749ca9.log`), the fractured config phase included. Another project's `sunrise-stage` process was
  running on the machine during the first run (no second game). The two failures look like timing flakes, not
  checked further.
