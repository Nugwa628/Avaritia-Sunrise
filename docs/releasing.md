# Releasing Avaritia on the Sunrise mod registry

Prepared on `lane/release-ready`. **Nothing here has been run that publishes**: no tag, no release, no registry
pull request. Each step below that does is marked **[Fitz]**.

## What is already in the repo

- `.github/workflows/sunrise-release.yml`: the caller workflow, written by `cargo sunrise-mod release setup` (it only
  writes this file and removes old release files; it neither tags nor pushes). It runs on `v*` tags and calls
  `sunrise-org/sunrise-mods/.github/workflows/release.yml@release-v1` with `path: .`.
- `page.toml` (summary, description, categories `equipment`, `game-mechanics`, `technology`) and `icon.png`
  (`tools/make_icon.py`: the original's Infinity Catalyst texture, 256x256, nearest-neighbour).
- `[package] exclude` in `Cargo.toml`: the `.smod` carries only `src/`, `Cargo.toml`, `Cargo.lock`, `config/`,
  `assets/`, `data/`, `shaders/`, `sunrise-mod.toml`, `LICENSE*`, `NOTICE`, `README.md`, `CHANGELOG.md` and the packer's
  `uses.json`. `orig/`, `tools/`, `tests/`, `docs/`, `extras/`, `ref/`, `PARITY.md` and `MAPPING.md` stay in the repo only.
  The packaged source builds on its own (`cargo sunrise-mod build` in an unpacked copy).
- Licence: `license = "MIT AND LGPL-3.0-only"`, `license_url` to `NOTICE` (which has the per-file table), `credits`.

## Still to do before a release

1. **Screenshots: done** (`lane/page-shots`). Eight PNGs under `page/` (1600x900, taken offscreen at 6d66789 on Dev
   814d486, losslessly compressed, 119-1107 KB each), listed with captions in `page.toml`; `avaritia.page.tar` is 3.4 MiB.
   `cargo sunrise-mod check` no longer prints a "needed before release" note. How they were taken:
   `tests/results/PARITY-evidence-page-shots.md`.
2. **The version.** The manifest says `1.100.0-alpha.3`, but alpha-4 is in progress. `cargo sunrise-mod release <version>`
   rewrites `sunrise-mod.toml` (and the Cargo version) itself and tags `v<version>`, so decide the number first
   (e.g. `1.100.0-alpha.4`; a pre-release SemVer is accepted). The tag must not already exist.
3. **Merge** `lane/release-ready` (and the alpha-4 work) into the branch you release from, and keep that branch clean and
   pushed: `release` wants a clean tree, up to date with its upstream.

## Steps **[Fitz]**

1. Decide the version and which commit to release (above). The default branch is `main`; if it takes only pull
   requests, use `--pull-request` below.
2. Make sure GitHub Actions are enabled on `Nugwa628/Avaritia-Sunrise` (Settings, Actions) and that the repo is public
   (it is). The repository ID is its own: `1484943818` (`gh api repos/Nugwa628/Avaritia-Sunrise --jq .id`).
3. **Register once.** Either open a "Register a repository" issue on `sunrise-org/sunrise-mods`:

   ```sh
   gh issue create -R sunrise-org/sunrise-mods --title "Register Nugwa628/Avaritia-Sunrise" \
     --body "### Repository

   https://github.com/Nugwa628/Avaritia-Sunrise"
   ```

   or use <https://playsunrise.net/mods/submit>. The registry opens a registration PR and answers on the issue. Wait
   for it to merge. If you open a registry PR by hand, every commit needs `Signed-off-by` (`git commit -s`), or the `dco` check fails.
4. **Dry run:** `cargo sunrise-mod release 1.100.0-alpha.4 --check` (changes nothing).
5. **Release:** `cargo sunrise-mod release 1.100.0-alpha.4` (or with `--pull-request`). It refreshes the caller, commits the
   version bump signed off, pushes the branch, then pushes the tag `v1.100.0-alpha.4`. The shared workflow builds the
   `.smod` and the page bundle, attests them and publishes a GitHub release.
6. The registry bot (every 10 minutes) opens one release PR for the newest published release; it checks hashes,
   attestations, a scan and a build against the pinned SDK, then a reviewer approves. After the merge the mod appears
   in Discover.

## Rules that will matter

- The repository ID is the repo's own (a fork gets another); the watcher follows the ID.
- Actions must be on, the repo public, and the tag new (`v<version>` at the root).
- The first release proposed is the newest one; one release PR per project at a time.
- Stable, Nightly and Dev releases are listed; a Nightly or Dev release names an **exact build**
  (`dev-2026-12-02-814d486`), not a branch. This mod is pinned to Dev `814d486` (`[native] sunrise`), so it fits that
  build only; moving the pin is `cargo sunrise-mod pin <build>`, which also needs the JEI dependency change noted in
  `sunrise-mod.toml`.
- Native mods ship source and `Cargo.lock`; the launcher builds them on the player's computer.
- The registry scanner (sunrise-org/sunrise-mods `scanner/scan.py`) fails a release whose manifests have a path
  dependency under `.sunrise/sdk` other than `.sunrise/sdk/api/crates/sunrise-mod-api`. That is why the built-in JEI
  is not linked from alpha.5 (`docs/jei-sunrise.md`, "The built-in JEI is not linked"): never release with
  `jei = { path = ".sunrise/sdk/api/builtin/jei" }` uncommented. Run the scanner locally on the unpacked `.smod`
  first (`python3 -I scanner/scan.py <unpacked> --output summary.md`, with `semgrep`, `cargo-deny` 0.22.0, cargo
  1.99.1 on PATH and the repo's `bot/ci/build_release.py` beside `scanner/`); "Hard failures: None." is the bar.
- Mod policy: no Minecraft files or assets, and no tables or values generated from them. Audited below.

## Mod policy audit (what was checked)

- `src/fractured.rs` `ore_tint_rgb` held a table of "representative" colours for vanilla ores. Vanilla ores draw with
  their own live block textures (`models/item/fractured_ore/*.json` name `minecraft:block/<ore>` by id), so the table was
  removed: the tint source now returns the hash colour of the ore id for every ore (the fallback model only).
- `avaritia:music_discs` lists the 22 vanilla disc item **ids** (names, not values read from the game). Judgement call
  for Fitz: kept, as a data-pack-extendable tag.
- `tools/make_content.py`, `make_cosmic.py`, `make_guide.py` read only `orig/` (Avaritia's files). The cosmic sprites and
  star atlas are generated from the original's masks.
- `tests/results` holds in-game screenshots that show Minecraft's textures; they are in the repo, **not** in the package.
  If the repo should carry no such images, that is Fitz's call (they are evidence for PARITY.md).

## Registry policy check (2026-12-06)

MOD-POLICY.md asks that a project contain no Minecraft game files or assets and no tables or values generated from them.

- Every tracked file, and every blob over 100 bytes in the repository's whole git history (1609), was hashed (SHA-256)
  and compared with the 25 846 asset, data and shader files of the Sunrise 26.3 client resources at 814d486. No match,
  except five tiny `.mcmeta` settings (`{"animation":{"frametime":2}}`, `{"texture":{"blur":true}}` and the like, 21-44
  bytes) that Avaritia's own textures use and that happen to equal vanilla ones byte for byte. These are settings, not assets.
- The generators read only `orig/` (Avaritia's MIT assets); the vanilla ore colour table was removed (`e928087`).
- `data/minecraft/` holds only tags that list Avaritia's own blocks (beacon base, mineable, tool tiers, dragon and
  wither immunity, armour-bypassing damage).
- `avaritia:music_discs` lists vanilla item ids (references, not assets), so the Record Fragment recipe accepts any disc.
- Screenshots under `tests/results/` and `page/` are pictures of the game running, as the registry's own page format
  expects; they are excluded from the `.smod`.
- Licences: MIT (Avaritia, this port), LGPL-3.0-only (the universium shader ported from GTNHLib); per-file table in `NOTICE`.

The page screenshots are in `page/` (`lane/page-shots`); left before release: the version and the steps marked [Fitz].
