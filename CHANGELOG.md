# 1.100.0-alpha.1

Unreleased. Targets Sunrise Dev `dev-2026-12-02-814d486`. No in-game run has been made; the rows of `PARITY.md` that
need one are Untested.

What exists:

- The nine blocks, ten resources, twelve singularities, Ultimate Stew, Cosmic Meatballs, Endest Pearl, Matter
  Cluster, five Infinity tools, Skullfire Sword and four Infinity armour pieces, registered with the original's
  textures and its English, German, Russian and Chinese language files. `tools/make_content.py` writes `assets/` and
  `data/` from `orig/`; `MAPPING.md` lists the 1.7.10 ids.
- The vanilla-grid recipes, nineteen 9×9 extreme recipes (`avaritia:extreme_shaped` and
  `avaritia:extreme_shapeless`), eleven compressor recipes (`avaritia:compressor`), the `c:` tags the materials use,
  loot tables and seven advancements, all as data.
- The Dire Crafting Table: block entity, 82-slot menu and screen, with the 9×9 shaped and shapeless matching in
  `src/crafting.rs`.
- Machine blocks that face the player who placed them. Their work is not written.
- The resources' tooltips.
- `config/avaritia.toml` with the Java options; the recipe options (`craftingOnly`, `endStone`, the material
  switches) choose which recipes load.
- Thirteen unit tests (`cargo test`): the 9×9 matching, the extreme recipe format, the screen's slot layout, the
  machines' facing, the options file and the tooltip table.
- `PARITY.md`: the audit skeleton, 99 rows, of which 8 are Same on unit-test evidence. The rest are Untested or
  Missing.

Not yet:

- The Neutron Collector, Neutronium Compressor and Matter Cluster Decompressor do nothing; singularities cannot be
  made.
- The Infinity tools' and armour's behaviour, the Gaping Void, Heaven Arrows and Immortal Item.
- The cosmic shader and the other rendering; recipe-panel categories; the W guide.
- `tests/ingame.sh`.
