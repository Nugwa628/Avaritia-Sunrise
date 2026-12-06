# Fractured Ore renderer

## Proposed PARITY row

| Area | Feature | Status | Evidence |
| --- | --- | --- | --- |
| Rendering | Fractured ore renderer | Differs | Sunrise selects an item model from the saved ore ID. For the 19 vanilla ores, its geometry clips the live block texture to the Fractured Ore silhouette and shades the cracks from the original sprite. Other tagged ores use the deterministic tint fallback. Untagged stacks use the question-mark overlay. Java draws the ore's block item using depth masking and two blend passes (`FracturedOreRenderer.java:72-175`). Inventory and dropped visuals on Sunrise 814d486 are untested. |

## Implementation

`tools/make_content.py` generates one shared thin cuboid model from the original
`fracturedore.png` alpha and grayscale. The geometry exposes the ore texture
only at opaque sprite pixels, including the thin edge visible when a dropped
stack turns. Four grayscale tints approximate the crack and border shading
without Java's depth and blend passes. Each child model binds its vanilla block
sprite, with `ancient_debris_side` for Ancient Debris. This uses the active
resource pack's textures and keeps the generator independent of extracted
vanilla PNGs. A plain generated model with an opaque ore sprite as its first
layer would fill the transparent corners of the fracture.

The registered `avaritia:fractured_ore_type` select reads the existing
`minecraft:custom_data.ore` value with the same extractor used for names and
ingredients. Both a flat ore ID and a Java-style `{ore:{name:"..."}}` compound
select the same model. The existing tint and question-mark condition handle
stacks outside the generated cases. The unit test
`fractured::tests::model_cases_match_stored_ore_ids` covers the case decoder and
both stored formats.

## In-game acceptance on Sunrise 814d486

Untested. In a world with commands enabled, give one of each stack:

```mcfunction
/give @s avaritia:fractured_ore[custom_data={ore:"minecraft:ancient_debris"}]
/give @s avaritia:fractured_ore[custom_data={ore:"minecraft:iron_ore"}]
/give @s avaritia:fractured_ore
```

1. Put the three stacks in adjacent inventory slots and capture a screenshot.
   Hover each stack to confirm its name matches the table. The two tagged
   icons should have transparent corners and a visible fracture. Compare the
   texture details to ordinary Ancient Debris and Iron Ore in the same pack.
2. Drop each stack separately onto a contrasting floor and capture a
   screenshot of each item entity with its broad face visible. Confirm the
   same texture and silhouette distinctions as in the slots. Observe a full
   turn of each drop to check the back and thin edge for holes, flicker and
   missing textures.

| Stack name | Inventory and dropped appearance |
| --- | --- |
| Fractured Ancient Debris | Brown, banded Ancient Debris side texture visible inside the fracture silhouette. |
| Fractured Iron Ore | Grey stone and pale iron flecks visible inside the same silhouette. |
| Unknown Fractured Ore | Grey fracture sprite with the question-mark overlay. |
