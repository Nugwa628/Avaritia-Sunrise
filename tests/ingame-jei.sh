#!/bin/bash
# Avaritia in game: the native JEI integration (src/panel.rs, src/transfer.rs) with the JEI built into Sunrise Dev
# 814d486. Launches the game itself twice, so nothing else may be using the socket or the game dir.
#
#   tests/ingame-jei.sh   # writes tests/results/ingame-jei-<short commit>.log and halved 64-colour screenshots under
#                         # tests/results/screens/jei-native/; exit status 1 on any FAIL
#
# Environment (defaults in brackets): CTL [Sunrise Dev 814d486's sunrise-ctl], SOCK [$XDG_RUNTIME_DIR/avaritia-jei.sock],
# GAME_DIR [~/code/avaritia-port/run/game-jei; made afresh for phase 1, so it must not exist or must be this script's,
# marked by .avaritia-jei-test], RESOURCES [the pinned prepared resources], WORLD [AvaritiaJei], PHASES [1 2].
#
# Phase 1, a fresh game dir (no sunrise-mods.txt, so no mod.jei line): JEI loads with Avaritia (its required
# dependency); R and U open the Xtreme Crafting, Xtreme Shapeless and Neutronium Compressor categories; the Dire table's
# and the compressor's screen areas open them; the cards' look against the NEI look of tests/results/screens/round2
# (pixel checks below); "+" moves a recipe from the inventory into an open Dire table's grid, Shift-"+" whole sets, and
# with nothing to move it moves nothing; Fractured Ore is one entry per ore in the ingredient list; the information
# pages. Phase 2: a game dir whose sunrise-mods.txt switches JEI off (mod.jei:false): what loads is recorded.
#
# Release builds from 1.100.0-alpha.5 do not link the built-in JEI (the registry scanner refuses the path dependency;
# docs/jei-sunrise.md). Then phases 1 and 2 have nothing to test and are SKIPped with that reason, and one launch checks
# only that JEI still loads with Avaritia and its ingredient list finds an Avaritia item. The link counts as on when
# Cargo.toml's `jei = { path = ".sunrise/sdk/api/builtin/jei" }` is uncommented and src/lib.rs no longer carries
# `#[cfg(avaritia_builtin_jei)]` (the source switch of docs/jei-sunrise.md); JEI_LINK=1 or 0 overrides.
#
# Look checks, on R of the Neutron Collector (an Xtreme Crafting card, its place worked out from the built-in JEI's
# RecipeGuiLayout for a 162 x 184 card): (a) no pixel of the card is the NEI texture's grey (198, 198, 198), where the
# old card (tests/results/screens/round2/jei-sword-r.png) has thousands; (b) JEI's slot background: an empty grid cell
# is lighter than the card's margin under the grid by at least 8 per channel; (c) JEI's hover: the left frame column of
# a filled slot (no item pixel there) brightens by at least 60 when the mouse is on the slot.
set -u
cd "$(dirname "$0")/.." || exit 2
SDK=$HOME/.local/share/sunrise-dev/814d486/sunrise-linux-x86_64
CTL=${CTL:-$SDK/sunrise-ctl}
SOCK=${SOCK:-$XDG_RUNTIME_DIR/avaritia-jei.sock}
GAME_DIR=${GAME_DIR:-$HOME/code/avaritia-port/run/game-jei}
RESOURCES=${RESOURCES:-$SDK/.local/sunrise-client/26.3}
WINDOW_ARGS=(--offscreen)
[ "${AVARITIA_SHOW_WINDOW:-}" = 1 ] && WINDOW_ARGS=()
WORLD=${WORLD:-AvaritiaJei}
PHASES=${PHASES:-1 2}
PY=${PY:-$HOME/code/avaritia-port/.venv/bin/python}
COMMIT=$(git rev-parse --short HEAD)
[ -z "$(git status --porcelain -- src data assets)" ] || COMMIT="$COMMIT-dirty"
SHOTS=$PWD/tests/results/screens/jei-native
SUFFIX=""; [ "$PHASES" = "1 2" ] || SUFFIX="-phase$(echo "$PHASES" | tr -d " ")"
LOG=tests/results/ingame-jei-$COMMIT$SUFFIX.log
GAMELOG=$(dirname "$GAME_DIR")/$(basename "$GAME_DIR").log
RAW=$(dirname "$GAME_DIR")/$(basename "$GAME_DIR")-raw
mkdir -p "$SHOTS" "$RAW"
exec > >(tee "$LOG") 2>&1

c(){ "$CTL" --socket "$SOCK" --timeout 90 "$@" </dev/null; }
pass=0; fail=0; skips=0
ok(){ pass=$((pass+1)); echo "PASS $1"; }
no(){ fail=$((fail+1)); echo "FAIL $1: $(echo "$2" | head -c 400)"; }
skip(){ skips=$((skips + 1)); echo "SKIP $1"; }
check(){ if echo "$2" | grep -q -- "$3"; then ok "$1"; else no "$1" "$2"; fi; }
nocheck(){ if echo "$2" | grep -q -- "$3"; then no "$1" "$2"; else ok "$1"; fi; }
same(){ if [ "$2" = "$3" ]; then ok "$1"; else no "$1" "got [$2], want [$3]"; fi; }
cond(){ if python3 -c "import sys; sys.exit(0 if ($2) else 1)"; then ok "$1${3:+ ($3)}"; else no "$1" "${3:-$2}"; fi; }
cmd(){ c command "$*" >/dev/null; }
w(){ c --timeout 900 wait "$1" >/dev/null; }
tpp(){ cmd "tp @s $*"; w 3; }
raw(){ c screenshot "$RAW/$1.png" >/dev/null; }
# Halve a raw screenshot into SHOTS as a 64-colour PNG, so the logs stay small.
small(){ "$PY" -c 'import sys; from PIL import Image; a = Image.open(sys.argv[1]).convert("RGB"); a.resize((a.width // 2, a.height // 2)).quantize(64).save(sys.argv[2], optimize=True)' "$RAW/$1.png" "$SHOTS/$1.png" && echo "  screenshot tests/results/screens/jei-native/$1.png"; }
shot(){ raw "$1" && small "$1"; }
screen_kind(){ c screen | python3 -c 'import json, sys; print(json.load(sys.stdin).get("screen") or "")'; }
screen_title(){ c screen | python3 -c 'import json, sys; print("".join(t.get("text", "") for t in (json.load(sys.stdin).get("title") or [])))'; }
gui(){ c ui | python3 -c 'import json, sys; print(*(int(v) for v in json.load(sys.stdin)["gui_size"]))'; }
close2(){ c close >/dev/null; w 5; c close >/dev/null; w 3; }
hover_slot(){ # SLOT_WIDGET: hover a slot of the open screen (moving there from off the slot)
  read -r gx gy sx sy <<< "$(c ui | python3 -c '
import json, sys
d = json.load(sys.stdin); W, H = d["gui_size"]
s = next(x for x in d["widgets"] if x.get("id") == sys.argv[1])
print(int(W / 2), int(H - 4), int(s["bounds"][0] + 8), int(s["bounds"][1] + 8))' "$1")"
  c drag-at "$gx" "$gy" "$sx" "$sy" >/dev/null; w 20
}
# The top-left corner (GUI pixels) of the first card of a CARD_W x CARD_H category on a GW x GH screen, as the built-in
# JEI's RecipeGuiLayout::compute places it (layout.rs).
card_at(){ python3 -c '
import sys
w, h, W, H = map(int, sys.argv[1:5])
panel_w = max(w + 24, 176); max_panel_h = max(H - 48, 120)
avail = max(max_panel_h - (24 + 22 + 12), h); stride = h + 8
per_page = min(max(avail // stride, 1), 4); panel_h = 24 + 22 + per_page * stride + 8
px = (W - panel_w) // 2; py = (H - panel_h) // 2
print(px + (panel_w - w) // 2, py + 24 + 4)' "$@"; }
lookup(){ # ITEM KEY NAME: the item in hotbar slot 1 of the open inventory, KEY (r or u) on it, screenshot; echo the screen
  cmd "item replace entity @s hotbar.0 with $1"; w 3
  c open-inventory >/dev/null; w 10; hover_slot slot-0
  c key "$2" tap >/dev/null; w 20
  shot "$3" >&2
  screen_kind
}
# The game logs no mod names; the content it prepared for this launch lists the mods it turned on.
enabled_mods(){ local d; d=$(sed -n 's/^Sunrise: content from [0-9]* mod(s) in //p' "$GAMELOG" | tail -1); cat "$d/sunrise-enabled-mods.json" 2>/dev/null; }
open_at(){ # X Y Z: open the block's menu from 2 south of it
  tpp "$1.5" "$2" "$(($3 + 2)).5" 180 30; c look-at block "$1" "$2" "$3" >/dev/null; c interact "$1" "$2" "$3" >/dev/null; w 10
}
counts(){ c inventory | python3 -c 'import json, sys; d = json.load(sys.stdin).get("counts") or {}; print(" ".join("%s=%s" % (k.split(":")[1], d[k]) for k in sorted(d)))'; }
grid_state(){ # X Y Z: "<filled grid cells> <result item or ->"
  c container "$1" "$2" "$3" | python3 -c '
import json, sys
s = json.load(sys.stdin)["slots"]
print(sum(1 for x in s[1:82] if x), (s[0] or {}).get("item", "-"))'; }

search(){ # TEXT NAME: type TEXT into JEI's search box on the open inventory screen, screenshot
  # Click the field's right end (the caret goes to the end of the text), then backspace it empty; ui does not
  # report this field's text, the screenshots show it.
  local f; f=$(c ui | python3 -c 'import json, sys; d = json.load(sys.stdin); b = next(x for x in d["widgets"] if x["kind"] == "field")["bounds"]; r = b[2] if b[2] > b[0] else b[0] + b[2]; print(int(r - 3), int(b[1] + 6))')
  # shellcheck disable=SC2086
  c click-at $f >/dev/null; w 3
  for _ in $(seq 1 40); do c key backspace tap >/dev/null; done; w 3
  c type "$1" >/dev/null; w 20; raw "$2"
}
# Occupied cells of the ingredient list against the empty search, the cells placed as the built-in JEI's
# OverlayLayout::compute_ingredient_list places them beside the 176-wide survival inventory (layout.rs).
cells(){ "$PY" - "$RAW/search-empty.png" "$RAW/$1.png" "$gw" "$gh" <<'PY'
import sys
from PIL import Image
base, img = (Image.open(p).convert("RGB") for p in sys.argv[1:3])
gw, gh = int(sys.argv[3]), int(sys.argv[4]); s = img.width / gw
left = (gw - 176) // 2 + 176 + 2; width = gw - left - 2; list_h = gh - 4 - 22
grid_top = 2 + 20 + 2; grid_h = 2 + list_h - grid_top
cols = min(width // 18, 9); rows = grid_h // 18; block_w = max(cols * 18, 80)
x0 = left + width - block_w + max((block_w - cols * 18) // 2, 0); y0 = grid_top + (grid_h - rows * 18) // 2
n = 0
for r in range(rows):
    for c in range(cols):
        gx, gy = x0 + c * 18, y0 + r * 18
        if any(sum(abs(i - j) for i, j in zip(img.getpixel((int((gx + 1 + dx) * s), int((gy + 1 + dy) * s))), base.getpixel((int((gx + 1 + dx) * s), int((gy + 1 + dy) * s))))) > 40
               for dx in range(1, 15) for dy in range(1, 15)):
            n += 1
print(n)
PY
}

GAME_PID=
launch(){
  cargo sunrise-mod run --resources "$RESOURCES" -- --control "${WINDOW_ARGS[@]}" --control-socket "$SOCK" --game-dir "$GAME_DIR" \
    --world "$WORLD" --creative --test-terrain --render-distance 4 > "$GAMELOG" 2>&1 &
  GAME_PID=$!
  for _ in $(seq 1 150); do c hello >/dev/null 2>&1 && break; sleep 2; done
  c --timeout 180 wait-ready >/dev/null || { echo "FAIL the game did not start; see $GAMELOG"; exit 1; }
  for k in "time set day" "gamerule advance_time false" "weather clear" "difficulty peaceful" "gamerule spawn_mobs false"; do cmd "$k"; done
  c options-set lang en_us >/dev/null; c options-set tutorialStep none >/dev/null; c options-set chatVisibility 2 >/dev/null
}
shutdown(){
  [ -n "$GAME_PID" ] || return 0
  c quit >/dev/null 2>&1
  for _ in $(seq 1 60); do pgrep -f -- "--control-socket $SOCK" >/dev/null || break; sleep 1; done
  pkill -f -- "--control-socket $SOCK" 2>/dev/null
  wait "$GAME_PID" 2>/dev/null; GAME_PID=
}
trap shutdown EXIT
linked(){
  case "${JEI_LINK:-}" in 1) return 0;; 0) return 1;; esac
  grep -Eq '^jei *= *\{ *path *= *"\.sunrise/sdk/api/builtin/jei"' Cargo.toml && ! grep -q '#\[cfg(avaritia_builtin_jei)\]' src/lib.rs
}
on(){ case " $PHASES " in *" $1 "*) return 0;; esac; return 1; }

c --timeout 5 hello >/dev/null 2>&1 && { echo "FAIL something already answers on $SOCK"; exit 1; }
if [ -e "$GAME_DIR" ] && [ ! -e "$GAME_DIR/.avaritia-jei-test" ]; then
  echo "FAIL $GAME_DIR exists and is not this script's (no .avaritia-jei-test); pick another GAME_DIR"; exit 1
fi
echo "== Avaritia native JEI in game: commit $COMMIT, $(date -u +%Y-%m-%dT%H:%MZ), world $WORLD in $GAME_DIR, phases $PHASES"

# ======================================================================================================== phase 1
phase1(){
echo "== phase 1: a fresh game dir, no sunrise-mods.txt"
rm -rf "${GAME_DIR:?}"; mkdir -p "$GAME_DIR"; touch "$GAME_DIR/.avaritia-jei-test"
nocheck "the game dir has no mod.jei line" "$(cat "$GAME_DIR/sunrise-mods.txt" 2>/dev/null)" "mod.jei"
launch
check "JEI loads with Avaritia (sunrise-enabled-mods.json)" "$(enabled_mods)" '"jei":"both"'
check "  and Avaritia" "$(enabled_mods)" '"avaritia":"both"'
nocheck "  with still no mod.jei line written" "$(cat "$GAME_DIR/sunrise-mods.txt" 2>/dev/null)" "mod.jei:true"
cmd "forceload add -16 -16 16 16"; tpp 0.5 101 4.5; w 40
cmd "fill -8 99 -8 8 99 8 minecraft:stone"; cmd "fill -8 100 -8 8 104 8 minecraft:air"; w 5
cmd "gamemode creative"; cmd "clear @s"

echo "-- R and U open the categories"
same "R on the Sword of the Cosmos (Xtreme Crafting)" "$(lookup avaritia:infinity_sword r sword-r)" mod; close2
same "R on the Infinity Catalyst (Xtreme Shapeless)" "$(lookup avaritia:infinity_catalyst r catalyst-r)" mod; close2
same "R on the Iron Singularity (Neutronium Compressor, the cost under the arrow)" "$(lookup avaritia:iron_singularity r iron-singularity-r)" mod; close2
same "U on a Block of Iron (its tabs include the compressor's)" "$(lookup minecraft:iron_block u iron-block-u)" mod; close2
same "U on the Dire Crafting Table (its categories)" "$(lookup avaritia:dire_crafting u dire-u)" mod; close2
same "U on the Neutronium Compressor (its category)" "$(lookup avaritia:neutronium_compressor u compressor-u)" mod; close2

echo "-- the cards' look (Neutron Collector, Xtreme Crafting, 162 x 184)"
same "R on the Neutron Collector" "$(lookup avaritia:neutron_collector r look-collector-r)" mod
read -r gw gh <<< "$(gui)"; read -r cx cy <<< "$(card_at 162 184 "$gw" "$gh")"
echo "  GUI $gw x $gh, card at ($cx, $cy)"
c drag-at "$((cx + 4))" "$((cy + 180))" "$((cx + 4))" "$((cy + 176))" >/dev/null; w 10; raw look-off
c drag-at "$((cx + 4))" "$((cy + 176))" "$((cx + 9))" "$((cy + 9))" >/dev/null; w 10; raw look-hover; small look-hover
read -r grey cell margin h0 h1 <<< "$("$PY" - "$RAW/look-off.png" "$RAW/look-hover.png" "$gw" "$cx" "$cy" <<'PY'
import sys
from PIL import Image
off, hov = (Image.open(p).convert("RGB") for p in sys.argv[1:3])
gw, cx, cy = map(int, sys.argv[3:6]); s = off.width / gw
px = lambda im, x, y: im.getpixel((int((cx + x) * s), int((cy + y) * s)))
grey = sum(1 for x in range(int(cx * s), int((cx + 162) * s)) for y in range(int(cy * s), int((cy + 184) * s)) if off.getpixel((x, y)) == (198, 198, 198))
# An empty cell of the collector's pattern ("I QQQQQ I": column 1 of row 1) against the margin left of the arrow.
cell = min(px(off, 27, 27)); margin = max(px(off, 4, 176))
# The left frame column of the filled slot (0, 0), off and hovered.
print(grey, cell, margin, min(px(off, 0.4, 9)), min(px(hov, 0.4, 9)))
PY
)"
# The old NEI-textured card from alpha-4 (ff52199): round2 now overwrites its own shot with the JEI look.
old=$(git show ff52199:tests/results/screens/round2/jei-sword-r.png 2>/dev/null | "$PY" -c 'import io, sys; from PIL import Image; print(sum(1 for p in Image.open(io.BytesIO(sys.stdin.buffer.read())).convert("RGB").getdata() if p == (198, 198, 198)))' 2>/dev/null || echo "?")
cond "(a) no NEI texture grey on the card (old NEI card: $old px of it)" "$grey == 0" "$grey px"
cond "(b) JEI's slot background: an empty cell is lighter than the card margin" "$cell >= $margin + 8" "cell $cell, margin $margin"
cond "(c) JEI's hover: the slot frame brightens under the mouse" "$h1 >= $h0 + 60" "$h0 -> $h1"
close2

echo "-- every cell framed, empty ones too (Sword of the Cosmos: a sparse diagonal, so most of the 81 cells are empty)"
same "R on the Sword of the Cosmos" "$(lookup avaritia:infinity_sword r frames-sword-r)" mod
read -r gw gh <<< "$(gui)"; read -r cx cy <<< "$(card_at 162 184 "$gw" "$gh")"
echo "  GUI $gw x $gh, card at ($cx, $cy)"
c drag-at "$((cx + 4))" "$((cy + 180))" "$((cx + 4))" "$((cy + 176))" >/dev/null; w 10; raw frames-off
c drag-at "$((cx + 4))" "$((cy + 176))" "$((cx + 9))" "$((cy + 9))" >/dev/null; w 10; raw frames-empty-hover
c drag-at "$((cx + 9))" "$((cy + 9))" "$((cx + 4))" "$((cy + 176))" >/dev/null; w 10
read -r framed items extra <<< "$("$PY" - "$RAW/frames-off.png" "$RAW/frames-empty-hover.png" "$gw" "$cx" "$cy" <<'PY'
import sys
from PIL import Image
off, hov = (Image.open(p).convert("RGB") for p in sys.argv[1:3])
gw, cx, cy = map(int, sys.argv[3:6]); s = off.width / gw
lum = lambda im, x, y: sum(im.getpixel((int((cx + x) * s), int((cy + y) * s)))) / 3
# A frame has a dark top edge (row 0 of the cell) and a lighter bottom edge (row 17): checked where no item sits, at
# the cell's middle column, on all 81 cells; the interior (row 9 of an empty cell) lies between them.
framed = sum(1 for n in range(81) if lum(off, n % 9 * 18 + 9.4, n // 9 * 18 + 17.4) >= lum(off, n % 9 * 18 + 9.4, n // 9 * 18 + 0.4) + 20)
# Cells holding an item: any pixel in the item area unlike the card margin (the sword's diagonal), as a count.
margin = off.getpixel((int((cx + 4) * s), int((cy + 174) * s)))
holds = lambda n: any(sum(abs(i - j) for i, j in zip(off.getpixel((int((cx + n % 9 * 18 + 1 + dx) * s), int((cy + n // 9 * 18 + 1 + dy) * s))), margin)) > 60 for dx in range(2, 14, 2) for dy in range(2, 14, 2))
items = sum(1 for n in range(81) if holds(n))
# The mouse on the empty cell (0, 0): the other empty cells' insides must not change (a tooltip would cover the cells beside
# the pointer; the items' own animation is left out by looking only at empty cells).
extra = sum(1 for n in range(1, 81) if not holds(n)
            for x in range(int((cx + n % 9 * 18 + 1) * s), int((cx + n % 9 * 18 + 17) * s))
            for y in range(int((cy + n // 9 * 18 + 1) * s), int((cy + n // 9 * 18 + 17) * s))
            if sum(abs(i - j) for i, j in zip(off.getpixel((x, y)), hov.getpixel((x, y)))) > 12)
print(framed, items, extra)
PY
)"
cond "  all 81 cells show the slot frame (dark top edge, light bottom edge)" "$framed == 81" "$framed of 81"
cond "  the sword's recipe fills only a few of them, the rest are the empty frames just checked" "$items == 23" "$items cells hold an item"
cond "  the mouse on an empty cell shows no tooltip and changes no other empty cell" "$extra == 0" "$extra pixels changed"
close2

echo "-- the screens' recipe areas"
cmd "setblock 0 100 0 avaritia:dire_crafting"; cmd "setblock 4 100 0 avaritia:neutronium_compressor"; w 5
open_at 0 100 0; same "the Dire Crafting Table's menu opens" "$(screen_title)" "Dire Crafting Table"
read -r gw gh <<< "$(gui)"
c click-at "$(( (gw - 238) / 2 + 182 ))" "$(( (gh - 256) / 2 + 93 ))" >/dev/null; w 20
shot dire-click; same "the Dire table's arrow (GUI 171-194 x 85-102) opens the recipe screen" "$(screen_kind)" mod
close2
open_at 4 100 0; read -r gw gh <<< "$(gui)"
c click-at "$(( (gw - 176) / 2 + 90 ))" "$(( (gh - 166) / 2 + 42 ))" >/dev/null; w 20
shot compressor-click; same "the compressor's arrow (GUI 79-102 x 34-51) opens the recipe screen" "$(screen_kind)" mod
close2

echo "-- \"+\": from the inventory into the Dire table's grid"
cmd "gamemode survival"; cmd "clear @s"
for it in "minecraft:iron_block 64" "minecraft:quartz_block 64" "minecraft:redstone_block 64" "avaritia:crystal_matrix_ingot 64" "avaritia:neutron_collector 1"; do cmd "give @s $it"; done
w 5; echo "  inventory before: $(counts)"
plus(){ # SHIFT(0/1) NAME: R on the Neutron Collector (hotbar 5) inside the open Dire table, then its card's "+"
  local b gw gh cx cy
  read -r gw gh <<< "$(gui)"
  b=$(c ui | python3 -c 'import json, sys; d = json.load(sys.stdin); s = next(x for x in d["widgets"] if x["id"] == "slot-4"); print(int(s["bounds"][0] + 8), int(s["bounds"][1] + 8))')
  # shellcheck disable=SC2086
  c drag-at "$((gw / 2))" "$((gh - 4))" $b >/dev/null; w 20; c key r tap >/dev/null; w 20
  read -r gw gh <<< "$(gui)"; read -r cx cy <<< "$(card_at 162 184 "$gw" "$gh")"
  shot "$2-card"
  [ "$1" = 1 ] && c key shift down >/dev/null
  c click-at "$((cx + 162 - 9))" "$((cy + 184 - 9))" >/dev/null; w 20
  [ "$1" = 1 ] && c key shift up >/dev/null
  shot "$2-after"
}
open_at 0 100 0
plus 0 plus
same "the table's screen is back after \"+\"" "$(screen_title)" "Dire Crafting Table"
same "  the grid holds the collector's 58 inputs and the result is a Neutron Collector" "$(grid_state 0 100 0)" "58 avaritia:neutron_collector"
same "  one set left the inventory (iron 21, quartz 10, redstone 20, crystal matrix 7)" "$(counts)" "crystal_matrix_ingot=57 neutron_collector=1 iron_block=43 quartz_block=54 redstone_block=44"
plus 1 plus-shift
same "Shift-\"+\": whole sets while every ingredient lasts (iron 64 = 3 sets of 21)" "$(grid_state 0 100 0)" "58 avaritia:neutron_collector"
same "  three sets in the grid: one iron block and four redstone blocks left" "$(counts)" "crystal_matrix_ingot=43 neutron_collector=1 iron_block=1 quartz_block=34 redstone_block=4"
c container 0 100 0 | python3 -c 'import json, sys; s = json.load(sys.stdin)["slots"]; print("  grid cell 1 (iron):", s[1])'
c close >/dev/null; w 5
cmd "clear @s"; cmd "setblock 0 100 0 minecraft:air"; cmd "kill @e[type=item]"; cmd "setblock 0 100 0 avaritia:dire_crafting"; w 5
cmd "item replace entity @s hotbar.4 with avaritia:neutron_collector"; cmd "item replace entity @s hotbar.0 with minecraft:iron_block 5"; w 3
open_at 0 100 0
plus 0 plus-missing
same "\"+\" with too few items: the table's screen is back" "$(screen_title)" "Dire Crafting Table"
same "  and nothing moved (empty grid, the five iron blocks kept)" "$(grid_state 0 100 0) $(counts)" "0 - neutron_collector=1 iron_block=5"
c close >/dev/null; w 5; cmd "clear @s"

echo "-- Fractured Ore: one ingredient-list entry per ore (survival inventory, 176 wide)"
cmd "gamemode survival"; cmd "clear @s"
c open-inventory >/dev/null; w 10
search "zzqqxxnothing" search-empty
search "fractured" search-fractured; small search-fractured
search "neutron collector" search-one
read -r gw gh <<< "$(gui)"
search "" search-cleared
nf=$(cells search-fractured); n1=$(cells search-one)
cond "the search \"fractured\" lists one entry per ore, the bare item one of them (one before subtypes)" "$nf >= 10" "$nf cells hold an icon; control \"neutron collector\": $n1"
cond "  the control search finds the one Neutron Collector" "$n1 == 1" "$n1"
close2

cmd "gamemode creative"
echo "-- information pages"
for it in neutron_collector matter_cluster endest_pearl cluster_opener; do
  same "U on avaritia:$it opens its information page" "$(lookup "avaritia:$it" u "info-$it")" mod; close2
done
c options-set chatVisibility 0 >/dev/null
c save >/dev/null; w 10
shutdown
}

# ======================================================================================================== phase 2
phase2(){
echo "== phase 2: the same game dir with JEI switched off by the player (sunrise-mods.txt mod.jei:false)"
grep -v '^mod\.jei:' "$GAME_DIR/sunrise-mods.txt" > "$GAME_DIR/sunrise-mods.txt.new" 2>/dev/null; echo "mod.jei:false" >> "$GAME_DIR/sunrise-mods.txt.new"
mv "$GAME_DIR/sunrise-mods.txt.new" "$GAME_DIR/sunrise-mods.txt"
launch
mods=$(enabled_mods); echo "  enabled mods: $mods"
check "an explicit mod.jei:false is overridden while Avaritia requires JEI (loading.rs: a required built-in loads)" "$mods" '"jei":"both"'
cmd "gamemode creative"; cmd "clear @s"
same "  R on the Sword of the Cosmos still opens the recipe screen" "$(lookup avaritia:infinity_sword r jei-off-sword-r)" mod
close2
check "  sunrise-mods.txt keeps the player's mod.jei:false" "$(cat "$GAME_DIR/sunrise-mods.txt")" "mod.jei:false"
c options-set chatVisibility 0 >/dev/null
shutdown
}

# ======================================================================================================== no link
nolink(){
echo "== no built-in JEI link in this build: JEI loads, Avaritia adds no categories (docs/jei-sunrise.md)"
rm -rf "${GAME_DIR:?}"; mkdir -p "$GAME_DIR"; touch "$GAME_DIR/.avaritia-jei-test"
launch
check "JEI loads with Avaritia (sunrise-enabled-mods.json)" "$(enabled_mods)" '"jei":"both"'
check "  and Avaritia" "$(enabled_mods)" '"avaritia":"both"'
cmd "forceload add -16 -16 16 16"; tpp 0.5 101 4.5; w 40
cmd "gamemode survival"; cmd "clear @s"
# Phase 1 searches long after the join; here JEI's search index and the tutorial toast need time to settle first.
w 600
c open-inventory >/dev/null; w 10
search "zzqqxxnothing" search-empty
search "neutron collector" nolink-search-one; small nolink-search-one
read -r gw gh <<< "$(gui)"
search "" search-cleared
n1=$(cells nolink-search-one)
cond "JEI's ingredient list finds the Neutron Collector (search \"neutron collector\")" "$n1 == 1" "$n1 cells hold an icon"
close2
c options-set chatVisibility 0 >/dev/null
shutdown
}

if linked; then
  on 1 && phase1
  on 2 && phase2
else
  why="no built-in JEI link in this build (Cargo.toml's builtin/jei line is commented out, cfg(avaritia_builtin_jei) off: the release default since 1.100.0-alpha.5; docs/jei-sunrise.md)"
  on 1 && skip "phase 1 (categories, click areas, card look, \"+\", Fractured Ore subtypes, information pages): $why"
  on 2 && skip "phase 2 (JEI switched off by the player): $why"
  nolink
fi

echo "RESULT pass=$pass fail=$fail skip=$skips"
[ "$fail" = 0 ]
