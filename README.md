# Avaritia for Sunrise

End-game crafting for [Sunrise](https://playsunrise.net) (Minecraft Java 26.3): the 9×9 Extreme Crafting Table,
neutronium, singularities, the Infinity Catalyst and Infinity gear.

A port of [Avaritia](https://github.com/GTNewHorizons/Avaritia) by SpitefulFox and TTFTCUTS, in the fork GT: New
Horizons maintains (1.7.10, version 1.100), licensed MIT like the original. See `LICENSE` and `NOTICE`.

Work in progress; nothing is released. Known gaps are in the [parity audit](PARITY.md), changes in the
[changelog](CHANGELOG.md), and old ids in [MAPPING.md](MAPPING.md).

## Layout

- `orig/`: the original's resources (not shipped); `tools/make_content.py` writes `assets/` and `data/` from them.
- `ref/`: local reference clones (not committed; see `ref/README.md`).
- `src/`: the Rust, mirroring the Java class by class.
- `tests/`: in-game scripts driven through `sunrise-ctl`.

## Build

```sh
cargo sunrise-mod build
cargo test
python3 tools/make_content.py --check
```
