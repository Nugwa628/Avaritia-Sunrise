#!/bin/bash
# Avaritia in game: the Fractured Ore look (8b7adb7): vanilla ores show their own block texture inside the fracture
# silhouette (select avaritia:fractured_ore_type), modded ids keep a tint, untagged stacks keep the question mark.
# Launches the game itself once, so nothing else may be using the socket or the game dir.
#
#   tests/ingame-fractured-look.sh   # writes tests/results/ingame-fractured-look-<short commit>.log and halved 64-colour
#                                    # screenshots under tests/results/screens/fractured-look/; exit status 1 on any FAIL
#
# Environment (defaults in brackets): CTL [Sunrise Dev 814d486's sunrise-ctl], SOCK [$XDG_RUNTIME_DIR/avaritia-fc.sock],
# GAME_DIR [~/code/avaritia-port/run/game-fc], RESOURCES [the pinned prepared resources], WORLD [AvaritiaFractured,
# deleted and made afresh each run].
#
# Criteria: tests/results/PARITY-evidence-fractured-look.md; method and numbers: PARITY-evidence-fractured-check.md.
# Stacks, in hotbar slots 1-5: Fractured Ancient Debris, Fractured Iron Ore, Fractured Diamond Ore (all tagged with their
# vanilla id), an untagged one, and one tagged foo:bar_ore. The maths is in tests/ingame-fractured-look.py:
#   slots: the inventory with the five stacks vs the same inventory emptied (mouse off the slots). A slot pixel is item
#     where max_rgb(|stack - empty|) > 8. (a) debris/iron/diamond: chroma spread (std of r and b over r+g+b, item
#     pixels) >= 0.02 where a single tint gives ~0.002, mean colour differs between each pair (meandiff >= 20 per pixel
#     of the union); (b) the 2x2 GUI-pixel patch in each slot corner is unchanged (0 px differ by > 3) and 30-60% of
#     the slot is item; (c) the untagged stack has >= 60 yellow question-mark pixels, no other stack has any;
#     (d) the modded stack: spread < 0.01 (one tint), mean saturation >= 0.25, its mean colour the hash colour of
#     foo:bar_ore (chromaticity within 0.02), same silhouette as the debris (IoU >= 0.9).
#   drop: on a flat white floor, tick frozen, SUNRISE_STILL: each stack summoned alone (NoGravity; the spin offset is
#     random, so up to 16 tries until the piece is at least 0.6 as wide as tall) against the same scene empty. Piece =
#     pixels differing by > 10 that are not the soft shadow. Per stack: fill (piece px / bounding box) between 0.3 and
#     0.85 (a stray box fills ~1.0); no magenta (r,b > 200, g < 70) below the sky band in any frame nor in a frame with all
#     five; debris/iron/diamond pieces differ pairwise by a mean per-pixel difference >= 20 and are not one tint (spread >= 0.02, modded < 0.01).
set -u
cd "$(dirname "$0")/.." || exit 2
SDK=$HOME/.local/share/sunrise-dev/814d486/sunrise-linux-x86_64
CTL=${CTL:-$SDK/sunrise-ctl}
SOCK=${SOCK:-$XDG_RUNTIME_DIR/avaritia-fc.sock}
GAME_DIR=${GAME_DIR:-$HOME/code/avaritia-port/run/game-fc}
RESOURCES=${RESOURCES:-$SDK/.local/sunrise-client/26.3}
# The game renders offscreen: no window, so it never takes the mouse or the focus. AVARITIA_SHOW_WINDOW=1 shows it.
WINDOW_ARGS=(--offscreen)
[ "${AVARITIA_SHOW_WINDOW:-}" = 1 ] && WINDOW_ARGS=()
WORLD=${WORLD:-AvaritiaFractured}
PY=${PY:-$HOME/code/avaritia-port/.venv/bin/python}
COMMIT=$(git rev-parse --short HEAD)
[ -z "$(git status --porcelain -- src data assets)" ] || COMMIT="$COMMIT-dirty"
SHOTS=$PWD/tests/results/screens/fractured-look
RAW=$GAME_DIR/fc-raw
MATHS=$PWD/tests/ingame-fractured-look.py
mkdir -p "$SHOTS" "$RAW"
LOG=tests/results/ingame-fractured-look-$COMMIT.log
GAMELOG=$GAME_DIR/../$(basename "$GAME_DIR").log
exec > >(tee "$LOG") 2>&1

c(){ "$CTL" --socket "$SOCK" --timeout 90 "$@" </dev/null; }
pass=0; fail=0; skips=0
ok(){ pass=$((pass+1)); echo "PASS $1"; }
no(){ fail=$((fail+1)); echo "FAIL $1: $(echo "$2" | head -c 400)"; }
same(){ if [ "$2" = "$3" ]; then ok "$1"; else no "$1" "got [$2], want [$3]"; fi; }
# NAME PYTHON-EXPRESSION [DETAIL]: pass when the expression is true
cond(){ if python3 -c "import sys; sys.exit(0 if ($2) else 1)"; then ok "$1${3:+ ($3)}"; else no "$1" "${3:-$2}"; fi; }
cmd(){ c command "$*" >/dev/null; }
txt(){ c command "$*" | python3 -c 'import json, sys; print("\n".join(json.load(sys.stdin).get("chat", [])))'; }
w(){ c --timeout 900 wait "$1" >/dev/null; }
tpp(){ cmd "tp @s $*"; w 3; }
raw(){ c screenshot "$RAW/$1.png" >/dev/null && echo "  screenshot $1"; }
# Halve a raw screenshot into SHOTS as a 64-colour PNG, so the logs stay small.
small(){ "$PY" -c 'import sys; from PIL import Image; a = Image.open(sys.argv[1]).convert("RGB"); a.resize((a.width // 2, a.height // 2)).quantize(64).save(sys.argv[2], optimize=True)' "$RAW/$1.png" "$SHOTS/$1.png"; }
# Hover a hotbar slot of the open inventory (moving there from off the slot); the tooltip is drawn.
hover(){
  read -r gx gy sx sy <<< "$(c ui | python3 -c '
import json, sys
d = json.load(sys.stdin); W, H = d["gui_size"]
s = next(x for x in d["widgets"] if x.get("id") == sys.argv[1])
print(int(W / 2), int(H - 4), int(s["bounds"][0] + 8), int(s["bounds"][1] + 8))' "$1")"
  c drag-at "$gx" "$gy" "$sx" "$sy" >/dev/null; w 30
}
away(){ c drag-at 5 5 6 6 >/dev/null; w 10; } # the mouse far from every slot (no hover highlight)

GAME_PID=
shutdown(){
  [ -n "$GAME_PID" ] || return 0
  cmd "tick unfreeze"; c quit >/dev/null 2>&1
  for _ in $(seq 1 60); do pgrep -f -- "--control-socket $SOCK" >/dev/null || break; sleep 1; done
  pkill -f -- "--control-socket $SOCK" 2>/dev/null
  wait "$GAME_PID" 2>/dev/null; GAME_PID=
}
trap shutdown EXIT

c --timeout 5 hello >/dev/null 2>&1 && { echo "FAIL something already answers on $SOCK"; exit 1; }
if pgrep -x sunrise >/dev/null; then echo "FAIL a sunrise game is already running (not ours to kill): $(pgrep -ax sunrise | head -c 200)"; exit 1; fi
echo "== Avaritia Fractured Ore look in game: commit $COMMIT, $(date -u +%Y-%m-%dT%H:%MZ), world $WORLD in $GAME_DIR"
rm -rf "${GAME_DIR:?}/saves/${WORLD:?}" "${RAW:?}"/*.png "$GAME_DIR/fc-drop.txt"

SUNRISE_STILL=1 cargo sunrise-mod run --resources "$RESOURCES" -- --control "${WINDOW_ARGS[@]}" --control-socket "$SOCK" --game-dir "$GAME_DIR" \
  --world "$WORLD" --creative --test-terrain --render-distance 4 > "$GAMELOG" 2>&1 &
GAME_PID=$!
for _ in $(seq 1 150); do c hello >/dev/null 2>&1 && break; sleep 2; done
c --timeout 180 wait-ready >/dev/null || { echo "FAIL the game did not start; see $GAMELOG"; exit 1; }
cmd "tick unfreeze"
for k in "time set noon" "gamerule advance_time false" "weather clear" "gamerule advance_weather false" "difficulty peaceful" "gamerule spawn_mobs false"; do cmd "$k"; done
c options-set lang en_us >/dev/null; c options-set tutorialStep none >/dev/null; c options-set chatVisibility 2 >/dev/null
cmd "forceload add -16 -16 32 32"; c tp 10 101 10 >/dev/null; w 40
cmd "fill -16 99 -16 32 99 32 minecraft:stone"; cmd "fill -16 100 -16 32 110 32 minecraft:air"; cmd "kill @e[type=item]"

# ---- 1. The five stacks.
echo "== 1. give the stacks"
STACKS=(
  'avaritia:fractured_ore[custom_data={ore:"minecraft:ancient_debris"}]'
  'avaritia:fractured_ore[custom_data={ore:"minecraft:iron_ore"}]'
  'avaritia:fractured_ore[custom_data={ore:"minecraft:diamond_ore"}]'
  'avaritia:fractured_ore'
  'avaritia:fractured_ore[custom_data={ore:"foo:bar_ore"}]'
)
WANT=("Fractured Ancient Debris" "Fractured Iron Ore" "Fractured Diamond Ore" "Unknown Fractured Ore" "")
cmd "gamemode survival"; cmd "clear @s"
for i in 0 1 2 3 4; do
  got=$(txt "item replace entity @s hotbar.$i with ${STACKS[$i]}" | sed -n 's/.*\[\(.*\)\].*/\1/p')
  if [ -n "${WANT[$i]}" ]; then same "name of hotbar.$i: ${WANT[$i]}" "$got" "${WANT[$i]}"
  else echo "  hotbar.$i (foo:bar_ore) is named [$got]"; fi
done
w 5

# ---- 2. Inventory slots.
echo "== 2. inventory slots"
c open-inventory >/dev/null; w 10
away; raw inv; c ui > "$RAW/ui.json"
for i in 0 1 2 3 4; do hover "slot-$i"; raw "hover-$i"; done
away
cmd "clear @s"; w 5; away; raw inv-empty
c close >/dev/null; w 3
"$PY" "$MATHS" slots "$RAW" "$RAW/ui.json" > "$GAME_DIR/fc-slots.txt"
cat "$GAME_DIR/fc-slots.txt"
sv(){ awk -v n="$1" -v f="$2" '$1 == n { for (i = 2; i < NF; i++) if ($i == f) print $(i + 1) }' "$GAME_DIR/fc-slots.txt"; }
pv(){ awk -v a="$1" -v b="$2" -v f="$3" '$1 == "pair" && $2 == a && $3 == b { for (i = 4; i < NF; i++) if ($i == f) print $(i + 1) }' "$GAME_DIR/fc-slots.txt"; }
for n in debris iron diamond; do
  cond "(a) $n: not a single tint (chroma spread $(sv $n spread))" "$(sv $n spread) >= 0.02"
done
for p in "debris iron" "debris diamond" "iron diamond"; do
  read -r p1 p2 <<< "$p"
  cond "(a) $p1 and $p2 differ (mean colour distance $(pv "$p1" "$p2" meandiff) per pixel)" "$(pv "$p1" "$p2" meandiff) >= 20"
done
for n in debris iron diamond untagged modded; do
  cond "(b) $n: the slot's four corners stay the empty-slot colour ($(sv $n corner_changed) px changed), $(sv $n opaque) of $(sv $n total) px are item" \
    "$(sv $n corner_changed) == 0 and 0.3 <= $(sv $n opaque) / $(sv $n total) <= 0.6"
done
cond "(b) the three vanilla stacks share the fracture silhouette (IoU $(pv debris iron iou) / $(pv debris diamond iou) / $(pv iron diamond iou))" \
  "min($(pv debris iron iou), $(pv debris diamond iou), $(pv iron diamond iou)) >= 0.85"
cond "(c) untagged: question-mark overlay ($(sv untagged yellow) yellow px; the others $(sv debris yellow)/$(sv iron yellow)/$(sv diamond yellow)/$(sv modded yellow))" \
  "$(sv untagged yellow) >= 60 and $(sv debris yellow) + $(sv iron yellow) + $(sv diamond yellow) + $(sv modded yellow) == 0"
cond "(d) modded: one tint (chroma spread $(sv modded spread), mean saturation $(sv modded sat))" "$(sv modded spread) < 0.01 and $(sv modded sat) >= 0.25"
# The fallback tint is the FNV-1a hash colour of the ore id (src/fractured.rs hash_ore_rgb; e928087 removed the vanilla
# colour table, so every id takes this colour): the slot's mean colour has its chromaticity (r, g, b over r + g + b).
hash_rgb(){ python3 -c '
import sys
h = 0x811C9DC5
for b in sys.argv[1].encode(): h = ((h ^ b) * 0x01000193) & 0xFFFFFFFF
print(",".join(str(0x48 + ((h >> s) & 0xFF) % 160) for s in (0, 8, 16)))' "$1"; }
HM=$(hash_rgb foo:bar_ore)
cond "(d) modded: the hash colour of foo:bar_ore (mean $(sv modded mean), hash $HM; chromaticity within 0.02)" \
  "max(abs(a / sum(($(sv modded mean))) - b / sum(($HM))) for a, b in zip(($(sv modded mean)), ($HM))) <= 0.02"
cond "(d) modded: the same silhouette as the debris (IoU $(pv debris modded iou))" "$(pv debris modded iou) >= 0.9"
cond "(d) modded differs from the untagged stack (meandiff $(pv untagged modded meandiff))" "$(pv untagged modded meandiff) >= 20"
for s in inv inv-empty hover-0 hover-1 hover-2 hover-3 hover-4; do small "$s"; done
# the five slots, enlarged, over the empty slots (evidence strip)
"$PY" - "$RAW" "$SHOTS" <<'PY'
import json, sys
from PIL import Image
raw, shots = sys.argv[1:3]
ui = json.load(open(raw + "/ui.json")); a = Image.open(raw + "/inv.png").convert("RGB"); e = Image.open(raw + "/inv-empty.png").convert("RGB")
sx = a.width / ui["gui_size"][0]; b = {w["id"]: w["bounds"] for w in ui["widgets"] if w["kind"] == "slot"}
m = Image.new("RGB", (144 * 5, 288))
for i in range(5):
    x, y = b["slot-%d" % i][:2]; box = tuple(int(round(v * sx)) for v in (x, y, x + 16, y + 16))
    m.paste(a.crop(box).resize((144, 144), Image.NEAREST), (i * 144, 0)); m.paste(e.crop(box).resize((144, 144), Image.NEAREST), (i * 144, 144))
m.quantize(64).save(shots + "/slots-zoom.png", optimize=True)
PY
echo "  (hover-N: the tooltip of hotbar slot N+1; slots-zoom.png: the five slots over the empty ones, 3x)"

# ---- 3. Dropped on the ground, frozen. A dropped item's spin offset is random, so each stack is summoned on its own
# (up to 16 times, the world frozen, SUNRISE_STILL) until its broad face shows (piece wider than 0.6 of its height).
echo "== 3. dropped items"
c options-set hideGui true >/dev/null 2>&1
cmd "fill 6 99 8 15 99 16 minecraft:white_concrete"
cmd "gamemode spectator"; tpp "10.5 100.0 10.3 0 32"; w 40; cmd "tick freeze"; w 10
raw drop-empty
SUM=(
  'id:"avaritia:fractured_ore",components:{"minecraft:custom_data":{ore:"minecraft:ancient_debris"}},'
  'id:"avaritia:fractured_ore",components:{"minecraft:custom_data":{ore:"minecraft:iron_ore"}},'
  'id:"avaritia:fractured_ore",components:{"minecraft:custom_data":{ore:"minecraft:diamond_ore"}},'
  'id:"avaritia:fractured_ore",'
  'id:"avaritia:fractured_ore",components:{"minecraft:custom_data":{ore:"foo:bar_ore"}},'
)
NM=(debris iron diamond untagged modded)
ZOOM=()
for i in 0 1 2 3 4; do
  best=-1; bestline=; bestshot=
  for t in $(seq 1 16); do
    cmd "kill @e[type=item]"
    cmd "summon item 10.5 100.0 12.0 {Item:{${SUM[$i]}count:1},PickupDelay:32767,Age:-32768,NoGravity:1b,Motion:[0d,0d,0d]}"; w 6
    raw "drop-${NM[$i]}-$t" >/dev/null
    line=$("$PY" "$MATHS" piece "$RAW" "drop-${NM[$i]}-$t" drop-empty | tr '\n' ' ')
    ratio=$(echo "$line" | sed -n 's/.* ratio \([0-9.]*\) .*/\1/p')
    if python3 -c "import sys; sys.exit(0 if $ratio > $best else 1)"; then best=$ratio; bestline=$line; bestshot=$t; fi
    python3 -c "import sys; sys.exit(0 if $ratio >= 0.6 else 1)" && break
  done
  echo "${NM[$i]} attempt $bestshot of $t: $bestline"
  echo "${NM[$i]} $bestline" >> "$GAME_DIR/fc-drop.txt"
  cp "$RAW/drop-${NM[$i]}-$bestshot.png" "$RAW/drop-${NM[$i]}.png"
  ZOOM+=("drop-${NM[$i]}:$(echo "$bestline" | sed -n 's/.* box \([0-9,]*\).*/\1/p')")
  small "drop-${NM[$i]}"
done
"$PY" "$MATHS" zoom "$RAW" "$RAW/drop-zoom.png" "${ZOOM[@]}"
"$PY" -c 'import sys; from PIL import Image; Image.open(sys.argv[1]).convert("RGB").quantize(64).save(sys.argv[2], optimize=True)' "$RAW/drop-zoom.png" "$SHOTS/drop-zoom.png"
echo "  (drop-zoom.png: the chosen frames of debris, iron, diamond, untagged, modded cut out, 4x)"
# All five at once, whatever their spin: no magenta, nothing stray.
cmd "kill @e[type=item]"
X=(12.0 11.0 10.0 9.0 8.0)
for i in 0 1 2 3 4; do
  cmd "summon item ${X[$i]} 100.0 12.0 {Item:{${SUM[$i]}count:1},PickupDelay:32767,Age:-32768,NoGravity:1b,Motion:[0d,0d,0d]}"
done
w 20; raw drop-all; small drop-all
dv(){ awk -v n="$1" -v f="$2" '$1 == n { for (i = 2; i < NF; i++) if ($i == f) { print $(i + 1); exit } }' "$GAME_DIR/fc-drop.txt"; }
mg=$(grep -o 'magenta [0-9]*' "$GAME_DIR/fc-drop.txt" | awk '{ s += $2 } END { print s + 0 }')
mgall=$("$PY" "$MATHS" magenta "$RAW/drop-all.png" | awk '{print $2}')
cond "(4) no missing-texture magenta below the sky band (single frames $mg px, all five together $mgall px)" "$mg + $mgall == 0"
for n in debris iron diamond untagged modded; do
  cond "(4) $n: the broad face shows (w/h $(dv $n ratio)) and is not a stray filled box (fill $(dv $n fill))" "$(dv $n ratio) >= 0.6 and 0.3 <= $(dv $n fill) <= 0.85"
done
for p in "debris iron" "debris diamond" "iron diamond"; do
  read -r p1 p2 <<< "$p"
  d=$("$PY" "$MATHS" pair "$RAW" "drop-$p1" "drop-$p2" drop-empty | awk '{print $2}')
  cond "(4) dropped $p1 and $p2 differ (mean per-pixel difference $d over their pieces)" "$d >= 20"
done
cond "(4) dropped debris, iron and diamond are not one tint (chroma spread $(dv debris spread)/$(dv iron spread)/$(dv diamond spread); modded $(dv modded spread))" \
  "min($(dv debris spread), $(dv iron spread), $(dv diamond spread)) >= 0.02 and $(dv modded spread) < 0.01"
shutdown

echo "RESULT pass=$pass fail=$fail skip=$skips"
[ "$fail" = 0 ]
