#!/bin/bash
# Avaritia in game, round 5: the felling fix (a break during a running felling joins it) and what lane/small3 changed
# at cb4709d, driven through sunrise-ctl. Launches the game itself (and in phase 2 a dedicated server and a client),
# so nothing else may be using the socket or the game dir.
#
#   tests/ingame-round5.sh   # writes tests/results/ingame-round5-<short commit>.log and screenshots under
#                            # tests/results/screens/round5/; exit status 1 on any FAIL
#
# Environment (defaults in brackets): CTL [Sunrise Dev 814d486's sunrise-ctl], SOCK [$XDG_RUNTIME_DIR/avaritia-r5.sock],
# GAME_DIR [~/code/avaritia-port/run/game-r5], SERVER_DIR [GAME_DIR-server], PORT [25599], RESOURCES [the pinned
# prepared resources], WORLD [AvaritiaRound5, deleted and made afresh each run], PHASES [1 2: which phases run].
#
# Phase 1 (defaults, JEI off): Nature's Ruin with the attack held (the 64 x 2 x 64 checkerboard keeps one felling's
# 4097 / 35 caps), the Neutron Collector's, Neutronium Compressor's and Dire Crafting Table's break drops (Java's
# scatter: pieces of 10-30, one spot per slot, read with the world frozen right after the break), the Immortal Item
# when an item entity's stack changes item (both ways) and across /reload with a data pack that adds to and then
# drops from avaritia:immortal_items. Phase 2: a dedicated server (costMultiplier 1, JEI on) and one JEI client whose
# own config is costModifier 4: the compressor card in a local world, on the server, in another local world, on the
# server again and in a local world again (the client's own value each time it is not on the server).
set -u
cd "$(dirname "$0")/.." || exit 2
SDK=$HOME/.local/share/sunrise-dev/814d486/sunrise-linux-x86_64
CTL=${CTL:-$SDK/sunrise-ctl}
SOCK=${SOCK:-$XDG_RUNTIME_DIR/avaritia-r5.sock}
GAME_DIR=${GAME_DIR:-$HOME/code/avaritia-port/run/game-r5}
SERVER_DIR=${SERVER_DIR:-$GAME_DIR-server}
PORT=${PORT:-25599}
RESOURCES=${RESOURCES:-$SDK/.local/sunrise-client/26.3}
# The game renders offscreen: no window, so it never takes the mouse or the focus. AVARITIA_SHOW_WINDOW=1 shows it.
WINDOW_ARGS=(--offscreen)
[ "${AVARITIA_SHOW_WINDOW:-}" = 1 ] && WINDOW_ARGS=()
WORLD=${WORLD:-AvaritiaRound5}
PHASES=${PHASES:-1 2}
PY=${PY:-$HOME/code/avaritia-port/.venv/bin/python}
COMMIT=$(git rev-parse --short HEAD)
[ -z "$(git status --porcelain -- src data assets)" ] || COMMIT="$COMMIT-dirty"
SHOTS=$PWD/tests/results/screens/round5
mkdir -p "$SHOTS"
LOG=tests/results/ingame-round5-$COMMIT.log
GAMELOG=$GAME_DIR/../$(basename "$GAME_DIR").log
exec > >(tee "$LOG") 2>&1

c(){ "$CTL" --socket "$SOCK" --timeout 90 "$@" </dev/null; }
pass=0; fail=0; skips=0
ok(){ pass=$((pass+1)); echo "PASS $1"; }
no(){ fail=$((fail+1)); echo "FAIL $1: $(echo "$2" | head -c 400)"; }
skip(){ skips=$((skips + 1)); echo "SKIP $1"; }
check(){ if echo "$2" | grep -q -- "$3"; then ok "$1"; else no "$1" "$2"; fi; }
same(){ if [ "$2" = "$3" ]; then ok "$1"; else no "$1" "got [$2], want [$3]"; fi; }
# NAME PYTHON-EXPRESSION [DETAIL]: pass when the expression is true
cond(){ if python3 -c "import sys; sys.exit(0 if ($2) else 1)"; then ok "$1${3:+ ($3)}"; else no "$1" "${3:-$2}"; fi; }
cmd(){ c command "$*" >/dev/null; }
say(){ c command "$*"; }
txt(){ c command "$*" | python3 -c 'import json, sys; print("\n".join(json.load(sys.stdin).get("chat", [])))'; } # the reply's text
w(){ c --timeout 900 wait "$1" >/dev/null; }
hand(){ c select 1 >/dev/null; w 2; cmd "item replace entity @s weapon.mainhand with $1 ${2:-1}"; w 3; } # into hotbar slot 1, selected
tpp(){ cmd "tp @s $*"; w 3; } # /tp: sunrise-ctl's own tp moves only a creative player
count(){ say "execute if entity $1" | python3 -c 'import json, sys; print(json.load(sys.stdin).get("result") or 0)'; }
# Halve a screenshot and keep it as a 64-colour PNG (after anything that reads its pixels), so the logs stay small.
small(){ "$PY" -c 'import sys; from PIL import Image; a = Image.open(sys.argv[1]).convert("RGB"); a.resize((a.width // 2, a.height // 2)).quantize(64).save(sys.argv[1], optimize=True)' "$SHOTS/$1.png"; }
nblocks(){ local id=$1; shift; c blocks "$@" | python3 -c 'import json, sys; print(json.load(sys.stdin)["counts"].get(sys.argv[1], 0))' "$id"; }

# ---- The game.
CONFIG=$GAME_DIR/config/avaritia.toml
MODS_TXT=$GAME_DIR/sunrise-mods.txt
SAVED_CONFIG=$(mktemp); SAVED_MODS=$(mktemp)
cp "$CONFIG" "$SAVED_CONFIG" 2>/dev/null || : > "$SAVED_CONFIG"
cp "$MODS_TXT" "$SAVED_MODS" 2>/dev/null || : > "$SAVED_MODS"
GAME_PID=
launch(){
  cargo sunrise-mod run --resources "$RESOURCES" -- --control "${WINDOW_ARGS[@]}" --control-socket "$SOCK" --game-dir "$GAME_DIR" \
    --world "$WORLD" --creative --test-terrain --render-distance 4 > "$GAMELOG" 2>&1 &
  GAME_PID=$!
  for _ in $(seq 1 150); do c hello >/dev/null 2>&1 && break; sleep 2; done
  c --timeout 180 wait-ready >/dev/null || { echo "FAIL the game did not start; see $GAMELOG"; exit 1; }
  for k in "time set day" "gamerule advance_time false" "weather clear" "difficulty peaceful" "gamerule spawn_mobs false" "gamerule block_drops true"; do cmd "$k"; done
  c options-set lang en_us >/dev/null; c options-set tutorialStep none >/dev/null; c options-set chatVisibility 0 >/dev/null
  cmd "forceload add -48 -48 112 112"; c tp 10 101 10 >/dev/null; w 60
  cmd "fill -48 99 -16 111 99 111 minecraft:stone"; w 10
}
shutdown(){
  [ -n "$GAME_PID" ] || return 0
  c quit >/dev/null 2>&1
  for _ in $(seq 1 60); do pgrep -f -- "--control-socket $SOCK" >/dev/null || break; sleep 1; done
  pkill -f -- "--control-socket $SOCK" 2>/dev/null
  wait "$GAME_PID" 2>/dev/null; GAME_PID=
}
cleanup(){ shutdown; cp "$SAVED_CONFIG" "$CONFIG"; cp "$SAVED_MODS" "$MODS_TXT"; rm -f "$SAVED_CONFIG" "$SAVED_MODS"; }
trap cleanup EXIT
set_config(){ # key value ...: the defaults with these lines replaced
  local text k v
  text=$(printf '[general]\ncraftingOnly = false\nendStone = true\nbedrockBreaker = true\nboringFood = false\nendestGriefing = false\nendestTileGriefing = true\nfractured = false\nfast = true\nstepUp = true\nflashyAnimations = true\n[materials]\ncopper = true\n[balance]\ncostModifier = 0\ncostMultiplier = 0\n')
  while [ $# -ge 2 ]; do
    k=$1; v=$2; shift 2
    text=$(echo "$text" | sed -E "s|^$k *=.*|$k = $v|")
  done
  mkdir -p "$(dirname "$CONFIG")"; echo "$text" > "$CONFIG"
}
jei(){ grep -v '^mod\.jei:' "$SAVED_MODS" > "$MODS_TXT"; echo "mod.jei:$1" >> "$MODS_TXT"; }
on(){ case " $PHASES " in *" $1 "*) return 0;; esac; return 1; }

c --timeout 5 hello >/dev/null 2>&1 && { echo "FAIL something already answers on $SOCK"; exit 1; }
echo "== Avaritia round 5 in game: commit $COMMIT, $(date -u +%Y-%m-%dT%H:%MZ), world $WORLD in $GAME_DIR, phases $PHASES"

# ======================================================================================================== phase 1
# The 64 x 2 x 64 log/leaf checkerboard of tests/ingame-next.sh, with the player in survival 2 south of the origin.
board(){
  X0=-40; CY=101; Z0=42
  cmd "gamemode creative"; cmd "kill @e[type=item]"; cmd "clear @s"
  cmd "fill $X0 $CY $Z0 $((X0+63)) $((CY+4)) $((Z0+63)) minecraft:air"
  local dx dy dz b s
  for dx in 0 1; do for dy in 0 1; do for dz in 0 1; do
    if [ $(((dx + dy + dz) % 2)) = 0 ]; then b=minecraft:oak_log; else b="minecraft:oak_leaves[persistent=true]"; fi
    cmd "setblock $((X0+dx)) $((CY+dy)) $((Z0+dz)) $b"
  done; done; done
  s=2; while [ $s -lt 64 ]; do cmd "clone $X0 $CY $Z0 $((X0+s-1)) $((CY+1)) $((Z0+1)) $((X0+s)) $CY $Z0"; s=$((s * 2)); done
  s=2; while [ $s -lt 64 ]; do cmd "clone $X0 $CY $Z0 $((X0+63)) $((CY+1)) $((Z0+s-1)) $X0 $CY $((Z0+s))"; s=$((s * 2)); done
  w 20
  OX=$((X0+32)); OY=$((CY+1)); OZ=$((Z0+33))
  cmd "gamemode survival"; tpp "$OX.5" $((CY+2)) "$((OZ+2)).5" 180 50
  hand avaritia:infinity_axe
}
felled(){ # `<felled> <farthest (taxicab) from the origin>` over the board
  c blocks "$X0" "$CY" "$Z0" $((X0+63)) $((CY+1)) $((Z0+63)) > "$GAME_DIR/r5-board.json"
  python3 - "$GAME_DIR/r5-board.json" "$OX" "$OY" "$OZ" "$X0" "$CY" "$Z0" <<'PY'
import json, sys
b = json.load(open(sys.argv[1]))
ox, oy, oz, x0, y0, z0 = map(int, sys.argv[2:])
left = {tuple(p[:3]) for p in b["blocks"]}
cells = {(x, y, z) for x in range(x0, x0 + 64) for y in (y0, y0 + 1) for z in range(z0, z0 + 64)}
broken = cells - left
print(len(broken), max(abs(p[0] - ox) + abs(p[1] - oy) + abs(p[2] - oz) for p in broken) if broken else -1)
PY
}

# Every item entity within 3 blocks of the block at X Y Z, read with `data get` (the world frozen, so as spawned):
# one line per entity, `<item> <count> <x> <y> <z> <motion x> <motion y> <motion z> <pickup delay>`.
pieces(){
  txt "execute as @e[type=item,x=$1.5,y=$2.5,z=$3.5,distance=..3] run data get entity @s" | python3 -c '
import re, sys
for line in sys.stdin:
    m = re.search(r"Motion: \[([^\]]*)\]", line); p = re.search(r"Pos: \[([^\]]*)\]", line)
    i = re.search(r"Item: \{count: (\d+), id: \"([^\"]+)\"", line); d = re.search(r"PickupDelay: (-?\d+)s", line)
    if not (m and p and i):
        continue
    num = lambda s: [float(v.strip().rstrip("d")) for v in s.split(",")]
    print(i.group(2), i.group(1), *num(p.group(1)), *num(m.group(1)), d.group(1) if d else "-")'
}
# NAME X Y Z SLOTS EXPECTED: judge the pieces of a break against Java's scatter. EXPECTED is `item=count ...` (the
# totals); SLOTS the number of non-empty slots. Java draws one spot per slot and splits each stack into entities of
# nextInt(21) + 10 (the last one the remainder), each thrown with gaussian * 0.05 across and 0.2 + gaussian * 0.05 up;
# 26.3's Containers.dropItemStack (what the port used before) draws a new spot for every piece.
judge_scatter(){
  local name=$1 x=$2 y=$3 z=$4 slots=$5 want=$6 got
  got=$(pieces "$x" "$y" "$z")
  echo "$got" > "$GAME_DIR/r5-$name.txt"
  python3 - "$GAME_DIR/r5-$name.txt" "$x" "$y" "$z" "$slots" "$want" <<'PY' > "$GAME_DIR/r5-$name.verdict"
import collections, sys
rows = [l.split() for l in open(sys.argv[1]) if l.strip()]
x, y, z, slots = map(int, sys.argv[2:6])
want = dict(kv.split("=") for kv in sys.argv[6].split())
tot = collections.Counter()
spots = collections.defaultdict(list)
for r in rows:
    tot[r[0]] += int(r[1])
    spots[(r[0], r[2], r[3], r[4])].append(r)
print("totals", "ok" if {k: str(v) for k, v in tot.items()} == want else "bad", dict(tot))
print("spots", "ok" if len(spots) == slots else "bad", len(spots), "spots for", slots, "slots,", len(rows), "entities")
sizes = [sorted(int(r[1]) for r in g) for g in spots.values()]
good = all(s[-1] <= 30 and all(n >= 10 for n in s[1:]) for s in sizes)
print("sizes", "ok" if good else "bad", sizes)
inside = all(x + .1 <= float(r[2]) <= x + .9 and y + .1 <= float(r[3]) <= y + .9 and z + .1 <= float(r[4]) <= z + .9 for r in rows)
print("inside", "ok" if inside else "bad")
mot = all(abs(float(r[5])) < .25 and abs(float(r[7])) < .25 and -.05 < float(r[6]) < .45 for r in rows)
print("motion", "ok" if mot else "bad", [(r[5], r[6], r[7]) for r in rows[:4]])
print("delay", "ok" if all(r[8] == "10" for r in rows) else "bad", sorted({r[8] for r in rows}))
PY
  echo "  $name: $(tr '\n' ' ' < "$GAME_DIR/r5-$name.verdict" | head -c 600)"
  same "$name: the totals come out whole" "$(grep -c '^totals ok' "$GAME_DIR/r5-$name.verdict")" 1
  same "$name: one spot per slot ($slots slots)" "$(grep -c '^spots ok' "$GAME_DIR/r5-$name.verdict")" 1
  same "$name: pieces of 10-30, only the last of a slot smaller" "$(grep -c '^sizes ok' "$GAME_DIR/r5-$name.verdict")" 1
  same "$name: the spots inside the block (0.1-0.9), the throw small across and up" "$(grep -c -e '^inside ok' -e '^motion ok' "$GAME_DIR/r5-$name.verdict")" 2
  same "$name: a 10-tick pickup delay" "$(grep -c '^delay ok' "$GAME_DIR/r5-$name.verdict")" 1
}

PACK=$GAME_DIR/saves/$WORLD/datapacks/avaritia_round5_immortal
phase1(){
echo "== phase 1: defaults, JEI off"
rm -rf "${GAME_DIR:?}/saves/${WORLD:?}"
set_config endestGriefing false; jei false
launch

echo "== Nature's Ruin with the attack held: one felling (4097 blocks at most, 35 from the origin)"
# Pass criterion: a held attack keeps breaking the blocks the crosshair finds next; those breaks join the running
# felling, so the board's caps hold (at 39df0d4 a 10-tick hold felled 4656, the farthest 36).
for t in 0 10 30; do
  board; c look-at block "$OX" "$OY" "$OZ" >/dev/null; w 3
  if [ "$t" = 0 ]; then c break "$OX" "$OY" "$OZ" >/dev/null; else c mouse left down >/dev/null; w "$t"; c mouse left up >/dev/null; fi
  w 120; read -r nb maxd <<< "$(felled)"
  what=$([ "$t" = 0 ] && echo "one break" || echo "attack held $t ticks")
  cond "$what: $nb felled, the farthest $maxd from the origin" "0 < $nb <= 4097 and $maxd <= 35"
done
cmd "gamemode creative"; cmd "kill @e[type=item]"; cmd "clear @s"
cmd "fill -40 101 42 23 105 105 minecraft:air"

echo "== Break drops: the Neutron Collector, the Neutronium Compressor and the Dire Crafting Table scatter as Java"
# Pass criteria (lane/small3): the totals come out whole; one spot per slot; pieces of 10-30 (the last of a slot
# smaller); spots inside the block; a 10-tick pickup delay. The world is frozen from just before the break until
# the pieces are read, so they have not moved or merged.
cmd "fill 30 100 0 50 104 10 minecraft:air"; tpp 40.5 100 8.5 180 20
cmd "setblock 34 100 4 avaritia:neutron_collector"; cmd "setblock 40 100 4 avaritia:neutronium_compressor"; cmd "setblock 46 100 4 avaritia:dire_crafting"; w 5
cmd "tick freeze"; w 3; c options-set chatVisibility 2 >/dev/null
cmd "data merge block 34 100 4 {Items:[{Slot:0b,id:\"avaritia:neutron_pile\",count:64}],Progress:0}"
cmd "data merge block 40 100 4 {Items:[{Slot:0b,id:\"minecraft:iron_block\",count:64},{Slot:1b,id:\"avaritia:iron_singularity\",count:40}]}"
cmd "data merge block 46 100 4 {Items:[{Slot:1b,id:\"minecraft:stone\",count:64},{Slot:2b,id:\"minecraft:diamond\",count:64},{Slot:41b,id:\"minecraft:dirt\",count:17},{Slot:81b,id:\"minecraft:cobblestone\",count:9}]}"
w 3
check "the compressor holds both stacks before the break" "$(txt "data get block 40 100 4 Items")" 'iron_singularity'
for m in "collector 34 1 avaritia:neutron_pile=64" "compressor 40 2 minecraft:iron_block=64 avaritia:iron_singularity=40" \
         "dire_table 46 4 minecraft:stone=64 minecraft:diamond=64 minecraft:dirt=17 minecraft:cobblestone=9"; do
  read -r name mx slots want <<< "$m"
  tpp "$mx.5" 100 6.5 180 30; c look-at block "$mx" 100 4 >/dev/null; w 2
  c break "$mx" 100 4 >/dev/null; w 2
  check "$name: the block is gone" "$(c block "$mx" 100 4)" '"minecraft:air"'
  judge_scatter "$name" "$mx" 100 4 "$slots" "$want"
  c screenshot "$SHOTS/scatter-$name.png" >/dev/null && small "scatter-$name" && echo "  screenshot tests/results/screens/round5/scatter-$name.png"
done
cmd "kill @e[type=item]"; cmd "tick unfreeze"; w 5; c options-set chatVisibility 0 >/dev/null

echo "== Immortal Item: the stack's item changes (both ways), and /reload with a data pack that changes the tag"
# Pass criteria (lane/small3): the protection follows the entity's current item (an ingot turned into a diamond
# burns, a diamond turned into an ingot does not); a /reload that adds the emerald to avaritia:immortal_items protects
# an emerald already on the ground, and one that takes it out again ends that; the ingot stays protected throughout.
cmd "fill 60 98 0 80 104 20 minecraft:air"; cmd "fill 60 97 0 80 97 20 minecraft:stone"; tpp 70.5 100 -3.5 0 30
cmd "fill 62 97 5 66 97 9 minecraft:lava"; cmd "fill 62 97 12 66 97 16 minecraft:lava"
sm(){ cmd "summon item $1 98.2 $2 {Item:{id:\"$3\",count:1},PickupDelay:32767,Tags:[\"$4\"]}"; } # X Z ITEM TAG on the stone floor
sm 72.5 6.5 avaritia:infinity_ingot swap1; sm 74.5 6.5 minecraft:diamond swap2; w 20
cmd "data merge entity @e[type=item,tag=swap1,limit=1] {Item:{id:\"minecraft:diamond\",count:1}}"
cmd "data merge entity @e[type=item,tag=swap2,limit=1] {Item:{id:\"avaritia:infinity_ingot\",count:1}}"; w 5
check "  (the first is now a diamond)" "$(txt "data get entity @e[type=item,tag=swap1,limit=1] Item.id")" 'minecraft:diamond'
cmd "tp @e[type=item,tag=swap1] 64.5 97.5 7.5"; cmd "tp @e[type=item,tag=swap2] 63.5 97.5 6.5"; w 200
same "an ingot whose stack became a diamond burns in lava" "$(count '@e[type=item,tag=swap1]')" 0
same "a diamond whose stack became an Infinity Ingot stays in lava" "$(count '@e[type=item,tag=swap2]')" 1
cmd "kill @e[type=item]"
mkdir -p "$PACK/data/avaritia/tags/item"
echo '{"pack": {"description": "Avaritia round 5: the emerald is immortal", "pack_format": 94, "min_format": 94, "max_format": 999}}' > "$PACK/pack.mcmeta"
echo '{"replace": false, "values": ["minecraft:emerald"]}' > "$PACK/data/avaritia/tags/item/immortal_items.json"
sm 72.5 14.5 minecraft:emerald em; sm 74.5 14.5 avaritia:infinity_ingot ri; sm 76.5 14.5 minecraft:diamond rd; w 20
cmd "reload"; w 60
if ! say "datapack list enabled" | grep -q avaritia_round5_immortal; then cmd "datapack enable \"file/avaritia_round5_immortal\""; w 60; fi
check "the /reload picked up the data pack" "$(say "datapack list enabled")" avaritia_round5_immortal
cmd "tp @e[type=item,tag=em] 64.5 97.5 14.5"; cmd "tp @e[type=item,tag=ri] 63.5 97.5 13.5"; cmd "tp @e[type=item,tag=rd] 65.5 97.5 15.5"; w 200
same "after the /reload an emerald already on the ground is protected in lava (emerald ingot diamond)" "$(count '@e[type=item,tag=em]') $(count '@e[type=item,tag=ri]') $(count '@e[type=item,tag=rd]')" "1 1 0"
cmd "datapack disable \"file/avaritia_round5_immortal\""; w 200
same "the pack disabled (a reload): the emerald burns, the ingot stays (emerald ingot)" "$(count '@e[type=item,tag=em]') $(count '@e[type=item,tag=ri]')" "0 1"
cmd "kill @e[type=item]"; rm -rf "$PACK"
shutdown
}

# ======================================================================================================== phase 2
CLIENT_PID=""; SERVER_PID=""; NAME=R5Player
stop_multiplayer(){
  c quit >/dev/null 2>&1
  if [ -n "$SERVER_PID" ]; then
    echo stop >&7 2>/dev/null; exec 7>&- 2>/dev/null
    for _ in $(seq 1 30); do kill -0 "$SERVER_PID" 2>/dev/null || break; sleep 1; done
    kill "$SERVER_PID" 2>/dev/null
  fi
  for p in $CLIENT_PID $SERVER_PID; do wait "$p" 2>/dev/null; done
  pkill -f -- "--control-socket $SOCK" 2>/dev/null
  pkill -f -- "--dedicated --resources $RESOURCES --port $PORT" 2>/dev/null
  CLIENT_PID=""; SERVER_PID=""
}
trap 'stop_multiplayer; cleanup' EXIT
con(){ echo "$*" >&7; sleep 1; }
# R on ITEM in hotbar slot 1 of the open inventory: the JEI card, screenshotted as NAME. GIVE is how the item gets
# there (a console command on the server, the client's own command in a local world).
card(){ # ITEM NAME server|local
  if [ "$3" = server ]; then con "item replace entity $NAME hotbar.0 with $1"; else cmd "item replace entity @s hotbar.0 with $1"; fi
  c select 1 >/dev/null; c open-inventory >/dev/null; w 10
  read -r gx gy sx sy <<< "$(c ui | python3 -c '
import json, sys
d = json.load(sys.stdin); W, H = d["gui_size"]
s = next(x for x in d["widgets"] if x.get("id") == "slot-0")
print(int(W / 2), int(H - 4), int(s["bounds"][0] + 8), int(s["bounds"][1] + 8))')"
  c drag-at "$gx" "$gy" "$sx" "$sy" >/dev/null; w 20; c key r tap >/dev/null; w 30
  c screenshot "$SHOTS/$2.png" >/dev/null && echo "  screenshot tests/results/screens/round5/$2.png"
  c close >/dev/null; w 5; c close >/dev/null; w 3
}
# The compressor card's input count cut out of a screenshot (tests/ingame-round4.sh's cost_crop).
cost_crop(){ # NAME
  "$PY" - "$SHOTS/$1.png" "$SHOTS/$1-cost.png" <<'PY'
import sys
from PIL import Image
a = Image.open(sys.argv[1]).convert("RGB"); W, H = a.size
pts = [(x, y) for y in range(0, H, 2) for x in range(0, W, 2) if all(abs(c - 198) <= 2 for c in a.getpixel((x, y)))]
xs = sorted(p[0] for p in pts); ys = sorted(p[1] for p in pts)
x0, x1 = xs[len(xs) // 100], xs[-len(xs) // 100 - 1]; y0 = ys[len(ys) // 100]
s = (x1 - x0) / 166.0
a.crop((int(x0 + 40 * s), int(y0 + 12 * s), int(x0 + 72 * s), int(y0 + 38 * s))).resize((96, 78), Image.NEAREST).save(sys.argv[2])
print(round(s, 2))
PY
}
crop_diff(){ "$PY" -c '
import sys
from PIL import Image, ImageChops
a, b = (Image.open(p).convert("L") for p in sys.argv[1:3])
print(sum(1 for v in ImageChops.difference(a, b).getdata() if v > 40))' "$SHOTS/$1-cost.png" "$SHOTS/$2-cost.png"; }
local_world(){ # WORLD: leave whatever the client is in and open (or make) a local creative world
  c disconnect >/dev/null 2>&1; sleep 3
  c open "$1" 1 creative >/dev/null; c --timeout 240 wait-ready >/dev/null; w 20
  cmd "gamemode creative"; c options-set chatVisibility 2 >/dev/null
}
join(){
  c disconnect >/dev/null 2>&1; sleep 3
  c connect "127.0.0.1:$PORT" >/dev/null; c --timeout 240 wait-ready >/dev/null; w 40
  con "gamemode creative $NAME"; c options-set chatVisibility 2 >/dev/null
}
phase2(){
echo "== phase 2: a dedicated server (costMultiplier 1, JEI on) and a JEI client whose own config is costModifier 4"
APP=$SERVER_DIR/app
jei true; set_config endestGriefing false
rm -rf "${GAME_DIR:?}/saves/${WORLD:?}"
launch; shutdown # cargo sunrise-mod run makes target/sunrise-mod/run/app from this commit
rm -rf "${SERVER_DIR:?}"; mkdir -p "$SERVER_DIR/config"
cp -a target/sunrise-mod/run/app "$APP"
( cd "$SERVER_DIR" && "$APP/sunrise-client" --dedicated --resources "$RESOURCES" --initSettings >/dev/null 2>&1 )
[ -f "$SERVER_DIR/server.properties" ] || { skip "phase 2: the dev app made no server.properties (--dedicated --initSettings)"; return; }
sed -i -E -e 's/^eula=.*/eula=true/' "$SERVER_DIR/eula.txt"
sed -i -E -e "s/^server-port=.*/server-port=$PORT/" -e 's/^online-mode=.*/online-mode=false/' -e 's/^white-list=.*/white-list=false/' \
  -e 's/^enforce-secure-profile=.*/enforce-secure-profile=false/' -e 's/^spawn-protection=.*/spawn-protection=0/' \
  -e 's/^level-type=.*/level-type=minecraft\\:flat/' -e 's/^difficulty=.*/difficulty=peaceful/' -e 's/^pause-when-empty-seconds=.*/pause-when-empty-seconds=-1/' \
  -e 's/^view-distance=.*/view-distance=4/' -e 's/^simulation-distance=.*/simulation-distance=4/' -e 's/^level-name=.*/level-name=round5/' "$SERVER_DIR/server.properties"
printf '[general]\nendestGriefing = false\n[balance]\ncostModifier = 0\ncostMultiplier = 1\n' > "$SERVER_DIR/config/avaritia.toml"
echo "mod.jei:true" > "$SERVER_DIR/sunrise-mods.txt"
rm -f "$SERVER_DIR/console.fifo"; mkfifo "$SERVER_DIR/console.fifo"
( cd "$SERVER_DIR" && exec "$APP/sunrise-client" --dedicated --resources "$RESOURCES" --port "$PORT" --nogui < console.fifo > server.out 2>&1 ) &
SERVER_PID=$!
exec 7> "$SERVER_DIR/console.fifo"
for _ in $(seq 1 120); do grep -q 'Done (' "$SERVER_DIR/server.out" 2>/dev/null && break; sleep 2; done
if ! grep -q 'Done (' "$SERVER_DIR/server.out"; then
  skip "phase 2: the dedicated server did not start: $(tail -3 "$SERVER_DIR/server.out" | tr '\n' ' ' | head -c 300)"; return
fi
CL=$GAME_DIR/client-r5
rm -rf "${CL:?}/saves"; mkdir -p "$CL/config" "$GAME_DIR/players/$NAME"
echo "mod.jei:true" > "$CL/sunrise-mods.txt"; cp "$GAME_DIR/options.txt" "$CL/" 2>/dev/null
printf '[general]\nendestGriefing = false\n[balance]\ncostModifier = 4\ncostMultiplier = 0\n' > "$CL/config/avaritia.toml"
"$APP/sunrise-client" --resources "$RESOURCES" --control "${WINDOW_ARGS[@]}" --control-socket "$SOCK" --game-dir "$CL" \
  --player-dir "$GAME_DIR/players/$NAME" --name "$NAME" --world R5LocalA --creative --test-terrain --render-distance 4 \
  --width 960 --height 540 > "$GAME_DIR/../$(basename "$GAME_DIR")-$NAME.log" 2>&1 &
CLIENT_PID=$!
for _ in $(seq 1 150); do c hello >/dev/null 2>&1 && break; sleep 2; done
c --timeout 240 wait-ready >/dev/null || { skip "phase 2: the client did not start: $(tail -3 "$GAME_DIR/../$(basename "$GAME_DIR")-$NAME.log" | tr '\n' ' ' | head -c 300)"; return; }
c options-set tutorialStep none >/dev/null; c options-set chatVisibility 2 >/dev/null; cmd "gamemode creative"; w 20

echo "== The compressor card (iron): own config (400 + 4) x 1 = 404; the server's (400 + 0) x 2 = 800"
# Pass criteria (lane/small3, lane/differs): on the server the card differs from the client's own; every local world
# after a server shows exactly the first local world's card (cut-out count, 0 px differing); the server's card is
# the same on both joins.
card avaritia:iron_singularity local-a-iron local; cost_crop local-a-iron >/dev/null
join; card avaritia:iron_singularity server-1-iron server; cost_crop server-1-iron >/dev/null
check "the client joined the server" "$(grep -c "$NAME joined the game" "$SERVER_DIR/server.out")" '[1-9]'
local_world R5LocalB; card avaritia:iron_singularity local-b-iron local; cost_crop local-b-iron >/dev/null
join; card avaritia:iron_singularity server-2-iron server; cost_crop server-2-iron >/dev/null
local_world R5LocalA; card avaritia:iron_singularity local-a2-iron local; cost_crop local-a2-iron >/dev/null
d1=$(crop_diff local-a-iron server-1-iron); d2=$(crop_diff local-a-iron local-b-iron); d3=$(crop_diff server-1-iron server-2-iron); d4=$(crop_diff local-a-iron local-a2-iron)
cond "on the server the card shows the server's cost, not the client's own (px differing from the local card: $d1)" "$d1 > 20"
same "after the server, a new local world shows the client's own cost again (px differing from the first local card)" "$d2" 0
same "joining again shows the server's cost again (px differing from the first join)" "$d3" 0
same "after the second join, a local world shows the client's own cost again" "$d4" 0
for n in local-a-iron server-1-iron local-b-iron server-2-iron local-a2-iron; do small "$n"; done
echo "  (read by eye: local-a-iron / local-b-iron / local-a2-iron show 404, server-1-iron / server-2-iron 800)"
c options-set chatVisibility 0 >/dev/null
stop_multiplayer
jei false
}

on 1 && phase1
on 2 && phase2
echo "RESULT pass=$pass fail=$fail skip=$skips"
[ "$fail" = 0 ]
