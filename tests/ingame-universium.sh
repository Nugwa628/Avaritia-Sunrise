#!/bin/bash
# Avaritia in game: the cosmic shader (universium) on dropped cosmic items, drawn on the item's own pixels in vanilla
# 26.3's ItemEntity bob/spin transform (6c97b62). Launches the game itself four times, so nothing else may be using
# the socket or the game dir.
#
#   tests/ingame-universium.sh   # writes tests/results/ingame-universium-<short commit>.log and halved 64-colour
#                                # screenshots under tests/results/screens/universium/; exit status 1 on any FAIL
#
# Environment (defaults in brackets): CTL [Sunrise Dev 814d486's sunrise-ctl], SOCK [$XDG_RUNTIME_DIR/avaritia-uc.sock],
# GAME_DIR [~/code/avaritia-port/run/game-uc], RESOURCES [the pinned prepared resources], WORLD [AvaritiaUniversium,
# deleted and made afresh each run].
#
# Method and criteria: tests/results/PARITY-evidence-universium2.md. The same camera pose and world state in every
# launch: spectator at a fixed /tp pose, the world frozen (/tick freeze) before the items are summoned (so their client
# age stays 0), the items held in place (NoGravity, no motion). Items, left to right on screen: a full
# Matter Cluster (full: 16384 items, so its mask at full opacity), Longbow of the Heavens, Sword of the Cosmos (the
# camera faces south, so screen left is +X).
#   L1 SUNRISE_STILL=1 AVARITIA_DISABLE_UNIVERSIUM=1: empty, off
#   L2 SUNRISE_STILL=1: empty (control: the same as L1's), on; a stone column between the camera and the sword: with
#      and without the items
#   L3 SUNRISE_STILL unset: empty, two shots 0.5 s apart with the world frozen
#   L4 SUNRISE_STILL unset, AVARITIA_DISABLE_UNIVERSIUM=1: two shots 0.5 s apart (control: what changes without it)
# Masks (the top quarter, sky and drifting clouds, left out): sil = max_rgb(|off - empty|) > 10, dilated 1 px;
# ov = max_rgb(|on - off|) > 12. Pass: ov >= 50 px on the sword and the cluster, ov over 5 >= 10 px on the bow (its
# mask is the string at alpha 38/255 at most); ov & sil >= 98% of ov per item and over the screen; behind a stone
# column in front of the sword only, no pixel of the sword's box differs (> 3) with and without the items; frozen without SUNRISE_STILL, >= 20 px change (> 10) on the sword
# between the two shots, >= 98% of all changed pixels inside that launch's silhouette (|shot - empty| > 10, dilated).
set -u
cd "$(dirname "$0")/.." || exit 2
SDK=$HOME/.local/share/sunrise-dev/814d486/sunrise-linux-x86_64
CTL=${CTL:-$SDK/sunrise-ctl}
SOCK=${SOCK:-$XDG_RUNTIME_DIR/avaritia-uc.sock}
GAME_DIR=${GAME_DIR:-$HOME/code/avaritia-port/run/game-uc}
RESOURCES=${RESOURCES:-$SDK/.local/sunrise-client/26.3}
# The game renders offscreen: no window, so it never takes the mouse or the focus. AVARITIA_SHOW_WINDOW=1 shows it.
WINDOW_ARGS=(--offscreen)
[ "${AVARITIA_SHOW_WINDOW:-}" = 1 ] && WINDOW_ARGS=()
WORLD=${WORLD:-AvaritiaUniversium}
PY=${PY:-$HOME/code/avaritia-port/.venv/bin/python}
COMMIT=$(git rev-parse --short HEAD)
[ -z "$(git status --porcelain -- src data assets shaders)" ] || COMMIT="$COMMIT-dirty"
SHOTS=$PWD/tests/results/screens/universium
RAW=$GAME_DIR/uc-raw
mkdir -p "$SHOTS" "$RAW"
LOG=tests/results/ingame-universium-$COMMIT.log
GAMELOG=$GAME_DIR/../$(basename "$GAME_DIR").log
exec > >(tee "$LOG") 2>&1

c(){ "$CTL" --socket "$SOCK" --timeout 90 "$@" </dev/null; }
pass=0; fail=0; skips=0
ok(){ pass=$((pass+1)); echo "PASS $1"; }
no(){ fail=$((fail+1)); echo "FAIL $1: $(echo "$2" | head -c 400)"; }
# NAME PYTHON-EXPRESSION [DETAIL]: pass when the expression is true
cond(){ if python3 -c "import sys; sys.exit(0 if ($2) else 1)"; then ok "$1${3:+ ($3)}"; else no "$1" "${3:-$2}"; fi; }
cmd(){ c command "$*" >/dev/null; }
w(){ c --timeout 900 wait "$1" >/dev/null; }
tpp(){ cmd "tp @s $*"; w 3; } # /tp: sunrise-ctl's own tp moves only a creative player
raw(){ c screenshot "$RAW/$1.png" >/dev/null && echo "  screenshot $1"; } # full size, for the maths
# Halve a raw screenshot into SHOTS as a 64-colour PNG, so the logs stay small.
small(){ "$PY" -c 'import sys; from PIL import Image; a = Image.open(sys.argv[1]).convert("RGB"); a.resize((a.width // 2, a.height // 2)).quantize(64).save(sys.argv[2], optimize=True)' "$RAW/$1.png" "$SHOTS/$1.png"; }

# ---- The scene. Floor top at y 100, the items at z 12.5 on it, the camera 2.2 blocks north looking south and down.
ITEMS="avaritia:infinity_sword@9.4 avaritia:infinity_bow@10.5 avaritia:matter_cluster@11.6"
FULL='components:{"minecraft:custom_data":{clusteritems:{total:16384}}},' # a full cluster
POSE="10.5 100.0 10.3 0 32"
summon(){
  local it extra
  for it in $ITEMS; do
    extra=; [ "${it%@*}" = avaritia:matter_cluster ] && extra=$FULL
    cmd "summon item ${it#*@} 100.0 12.5 {Item:{id:\"${it%@*}\",${extra}count:1},PickupDelay:32767,Age:-32768,NoGravity:1b,Motion:[0d,0d,0d]}"
  done
  w 20
}
# A stone column (x 9, y 100-101, z 11) between the camera and the sword only: the bow and the cluster stay in view.
wall(){ cmd "fill 9 100 11 9 101 11 minecraft:$1"; w 20; }

GAME_PID=
launch(){ # ENV... : the game with these environment variables
  echo "== launch: ${*:-(no extra environment)}"
  env "$@" cargo sunrise-mod run --resources "$RESOURCES" -- --control "${WINDOW_ARGS[@]}" --control-socket "$SOCK" --game-dir "$GAME_DIR" \
    --world "$WORLD" --creative --test-terrain --render-distance 4 > "$GAMELOG" 2>&1 &
  GAME_PID=$!
  for _ in $(seq 1 150); do c hello >/dev/null 2>&1 && break; sleep 2; done
  c --timeout 180 wait-ready >/dev/null || { echo "FAIL the game did not start; see $GAMELOG"; exit 1; }
  cmd "tick unfreeze"
  for k in "time set noon" "gamerule advance_time false" "weather clear" "gamerule advance_weather false" "difficulty peaceful" "gamerule spawn_mobs false"; do cmd "$k"; done
  c options-set lang en_us >/dev/null; c options-set tutorialStep none >/dev/null; c options-set chatVisibility 2 >/dev/null
  c options-set hideGui true >/dev/null 2>&1
  cmd "forceload add -16 -16 32 32"; c tp 10 101 10 >/dev/null; w 40
  cmd "fill -16 99 -16 32 99 32 minecraft:stone"; cmd "fill -16 100 -16 32 110 32 minecraft:air"
  cmd "kill @e[type=item]"; cmd "gamemode spectator"; tpp "$POSE"; w 40
  cmd "tick freeze"; w 10
}
shutdown(){
  [ -n "$GAME_PID" ] || return 0
  cmd "tick unfreeze"; c quit >/dev/null 2>&1
  for _ in $(seq 1 60); do pgrep -f -- "--control-socket $SOCK" >/dev/null || break; sleep 1; done
  pkill -f -- "--control-socket $SOCK" 2>/dev/null
  wait "$GAME_PID" 2>/dev/null; GAME_PID=
}
trap shutdown EXIT

c --timeout 5 hello >/dev/null 2>&1 && { echo "FAIL something already answers on $SOCK"; exit 1; }
echo "== Avaritia universium on dropped items in game: commit $COMMIT, $(date -u +%Y-%m-%dT%H:%MZ), world $WORLD in $GAME_DIR"
echo "   items (id@x, z 12.5, y 100): $ITEMS; camera (x y z yaw pitch): $POSE"
rm -rf "${GAME_DIR:?}/saves/${WORLD:?}" "${RAW:?}"/*.png

launch SUNRISE_STILL=1 AVARITIA_DISABLE_UNIVERSIUM=1
raw empty; summon; raw off
shutdown
launch SUNRISE_STILL=1
raw empty2; summon; raw on
wall stone; raw wall-items; cmd "kill @e[type=item]"; w 10; raw wall-empty; wall air
shutdown
launch
raw empty3; summon; raw anim-a; sleep 0.5; raw anim-b
shutdown
launch AVARITIA_DISABLE_UNIVERSIUM=1
summon; raw anim-off-a; sleep 0.5; raw anim-off-b
shutdown

echo "== the maths"
"$PY" - "$RAW" "$SHOTS" > "$GAME_DIR/uc-verdict.txt" <<'PY'
import sys
from PIL import Image, ImageChops, ImageFilter
raw, shots = sys.argv[1], sys.argv[2]
img = lambda n: Image.open("%s/%s.png" % (raw, n)).convert("RGB")
def mask(a, b, t):  # max_rgb(|a - b|) > t, as an L image of 0/255, below the sky band (the clouds drift between launches)
    r, g, bb = ImageChops.difference(img(a), img(b)).split()
    m = ImageChops.lighter(ImageChops.lighter(r, g), bb).point(lambda v: 255 if v > t else 0)
    m.paste(0, (0, 0, m.width, m.height // 4))
    return m
dil = lambda m: m.filter(ImageFilter.MaxFilter(3))
n = lambda m, box=None: (m.crop(box) if box else m).histogram()[255]
inter = lambda a, b: ImageChops.darker(a, b)
W, H = img("empty").size
print("size", W, H, "sky_rows_left_out", H // 4)
print("empty_drift", n(mask("empty", "empty2", 12)))  # L1 vs L2 with no items: the scene itself is the same
def pieces(sil):  # the three largest connected pieces of a silhouette, left to right on screen
    px = sil.load(); seen = set(); comps = []
    for y in range(H):
        for x in range(W):
            if px[x, y] and (x, y) not in seen:
                stack = [(x, y)]; seen.add((x, y)); x0 = x1 = x; y0 = y1 = y; k = 0
                while stack:
                    a, b = stack.pop(); k += 1
                    x0, x1, y0, y1 = min(x0, a), max(x1, a), min(y0, b), max(y1, b)
                    for q in ((a + 1, b), (a - 1, b), (a, b + 1), (a, b - 1)):
                        if 0 <= q[0] < W and 0 <= q[1] < H and q not in seen and px[q]:
                            seen.add(q); stack.append(q)
                comps.append((k, (x0, y0, x1 + 1, y1 + 1)))
    return sorted(sorted(comps, reverse=True)[:3], key=lambda c: c[1][0])
pad = lambda b, p: (max(0, b[0] - p), max(0, b[1] - p), min(W, b[2] + p), min(H, b[3] + p))
# The camera faces south, so screen left is +X: the cluster (x 11.6), the bow (10.5), the sword (9.4).
names = ["cluster", "bow", "sword"]
sil = dil(mask("off", "empty", 10)); ov = mask("on", "off", 12); ov5 = mask("on", "off", 5)
comps = pieces(sil)
print("pieces", len(comps), " ".join("%d@%s" % (k, ",".join(map(str, b))) for k, b in comps))
print("ov_total", n(ov), "ov_in_sil_total", n(inter(ov, sil)), "ov5_total", n(ov5), "ov5_in_sil_total", n(inter(ov5, sil)))
wall = mask("wall-items", "wall-empty", 12); wall3 = mask("wall-items", "wall-empty", 3)
print("wall_total", n(wall), "wall3_total", n(wall3))
# Without SUNRISE_STILL (another bob offset, so its own silhouette): what changes in 0.5 s, with and without the shader.
sil3 = dil(ImageChops.lighter(mask("anim-a", "empty3", 10), mask("anim-b", "empty3", 10)))
comps3 = pieces(sil3)
ch = mask("anim-a", "anim-b", 10); choff = mask("anim-off-a", "anim-off-b", 10)
print("anim_total", n(ch), "anim_in_sil_total", n(inter(ch, sil3)), "anim_off_total", n(choff), "pieces3", len(comps3))
for name, (k, b), (k3, b3) in zip(names, comps, comps3):
    box = pad(b, 24); box3 = pad(b3, 24)
    print(name, "sil", n(sil, box), "ov", n(ov, box), "ov_in_sil", n(inter(ov, sil), box), "ov5", n(ov5, box),
          "ov5_in_sil", n(inter(ov5, sil), box), "wall", n(wall, box), "wall3", n(wall3, box), "anim", n(ch, box3), "anim_in_sil", n(inter(ch, sil3), box3),
          "anim_off", n(choff, box3), "box", ",".join(map(str, box)), "box3", ",".join(map(str, box3)))
    # evidence: the item's box in empty / off / on / the overlay mask / behind the wall, then the unfrozen pair, 4x
    ovimg = Image.merge("RGB", (ov5.crop(box), ov.crop(box), sil.crop(box).point(lambda v: v // 3)))
    crops = [img(s).crop(box) for s in ("empty", "off", "on")] + [ovimg, img("wall-items").crop(box)] + [img(s).crop(box3) for s in ("anim-a", "anim-b")]
    bw = max(c.width for c in crops); bh = max(c.height for c in crops)
    strip = Image.new("RGB", (bw * len(crops), bh))
    for i, cimg in enumerate(crops):
        strip.paste(cimg, (i * bw, 0))
    s = max(1, min(4, 1800 // strip.width))
    strip.resize((strip.width * s, strip.height * s), Image.NEAREST).quantize(64).save("%s/zoom-%s.png" % (shots, name), optimize=True)
PY
cat "$GAME_DIR/uc-verdict.txt"
v(){ awk -v k="$1" -v f="$2" '$1 == k { for (i = 2; i < NF; i++) if ($i == f) print $(i + 1) }' "$GAME_DIR/uc-verdict.txt"; }
v1(){ awk -v k="$1" '$1 == k { print $2 }' "$GAME_DIR/uc-verdict.txt"; }
for s in empty off on wall-items wall-empty anim-a anim-b anim-off-a; do small "$s"; done
echo "  (halved shots, and zoom-<item>.png strips: empty | off | on | overlay mask (yellow: over 12, red: over 5 only, dim: the"
echo "   silhouette) | behind the wall | unfrozen a | unfrozen b)"
pct(){ python3 -c "print('%.2f%%' % (100.0 * $1 / max(1, $2)))"; }

cond "control: L1 and L2 draw the same empty scene below the sky ($(v1 empty_drift) px differ)" "$(v1 empty_drift) <= 20"
cond "the three items found in the silhouette" "$(v1 pieces) == 3 and $(v anim_total pieces3) == 3"
cond "sword: a visible draw ($(v sword ov) px of ov over 12)" "$(v sword ov) >= 50"
cond "cluster: a visible draw ($(v cluster ov) px of ov over 12)" "$(v cluster ov) >= 50"
# The Longbow's mask is the string at alpha 38/255 at most, so the shader moves it by a few levels: counted over 5.
cond "bow: a visible draw on the string ($(v bow ov5) px of ov over 5; $(v bow ov) over 12)" "$(v bow ov5) >= 10"
for it in sword cluster; do
  o=$(v $it ov); i=$(v $it ov_in_sil)
  cond "$it: ov inside the silhouette ($i / $o = $(pct "$i" "$o"))" "$o > 0 and $i >= 0.98 * $o"
done
o=$(v bow ov5); i=$(v bow ov5_in_sil)
cond "bow: ov (over 5) inside the silhouette ($i / $o = $(pct "$i" "$o"))" "$o > 0 and $i >= 0.98 * $o"
read -r _ ot _ oit _ o5t _ o5it <<< "$(grep '^ov_total' "$GAME_DIR/uc-verdict.txt")"
cond "whole screen below the sky: ov inside the silhouette ($oit / $ot = $(pct "$oit" "$ot"); over 5: $o5it / $o5t = $(pct "$o5it" "$o5t"))" "$ot > 0 and $oit >= 0.98 * $ot"
cond "behind a stone column: no pixel of the sword's box differs with and without the items ($(v sword wall) px over 12, $(v sword wall3) over 3)" "$(v sword wall) == 0 and $(v sword wall3) == 0"
cond "beside the column the cluster and the bow still draw in that frame ($(v cluster wall) / $(v bow wall) px)" "$(v cluster wall) >= 1000 and $(v bow wall) >= 1000"
read -r _ at _ ait _ aot _ <<< "$(grep '^anim_total' "$GAME_DIR/uc-verdict.txt")"
cond "frozen world, SUNRISE_STILL unset: the sword changes in 0.5 s ($(v sword anim) px; $(v sword anim_off) px without universium)" "$(v sword anim) >= 20"
echo "  (cluster $(v cluster anim) px / $(v cluster anim_off) without; bow $(v bow anim) / $(v bow anim_off))"
cond "frozen world: the changes inside the silhouette ($ait / $at = $(pct "$ait" "$at"); $aot px change in all without universium)" "$at > 0 and $ait >= 0.98 * $at"
echo "RESULT pass=$pass fail=$fail skip=$skips"
[ "$fail" = 0 ]
