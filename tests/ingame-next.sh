#!/bin/bash
# Avaritia alpha.2 to alpha.5 in game (machines, gear, entities, rendering), driven through sunrise-ctl. Same
# helpers and launch as tests/ingame.sh; launches the game itself three times, so nothing else may be using the
# socket or the game dir.
#
#   tests/ingame-next.sh       # writes tests/results/ingame-next-<short commit>.log and screenshots under
#                              # tests/results/screens/; exit status 1 on any FAIL
#
# Environment (defaults in brackets): CTL [Sunrise Dev 814d486's sunrise-ctl], SOCK
# [$XDG_RUNTIME_DIR/avaritia-next.sock], GAME_DIR [~/code/avaritia-port/run/game-next], RESOURCES [the pinned
# prepared resources], WORLD [AvaritiaNext, deleted and made afresh each run].
#
# Phase 1 (default config): Neutron Collector, Compressor feed, Matter Cluster pickup merge, Cluster Opener, the
# World Breaker's hammer, the Planet Eater's destroyer, Nature's Ruin felling (a tree and a bounded log/leaf
# checkerboard), Skullfire Sword, Sword of the Cosmos, full armour immunity, chestplate flight, the Longbow's
# barrage, Endest Pearl and Gaping Void, immortal items, screenshots. Phase 2 (relaunch, same config): compressor
# progress and the flight grant survived the save. Phase 3 (relaunch with costMultiplier = -1, every compressor
# cost 1, and endestGriefing = false): the saved progress finishes a singularity, a new material makes one per
# block, and the Gaping Void breaks nothing.
set -u
cd "$(dirname "$0")/.." || exit 2
SDK=$HOME/.local/share/sunrise-dev/814d486/sunrise-linux-x86_64
CTL=${CTL:-$SDK/sunrise-ctl}
SOCK=${SOCK:-$XDG_RUNTIME_DIR/avaritia-next.sock}
GAME_DIR=${GAME_DIR:-$HOME/code/avaritia-port/run/game-next}
RESOURCES=${RESOURCES:-$SDK/.local/sunrise-client/26.3}
# The game renders offscreen: no window, so it never takes the mouse or the focus. AVARITIA_SHOW_WINDOW=1 shows it.
WINDOW_ARGS=(--offscreen)
[ "${AVARITIA_SHOW_WINDOW:-}" = 1 ] && WINDOW_ARGS=()
WORLD=${WORLD:-AvaritiaNext}
COMMIT=$(git rev-parse --short HEAD)
[ -z "$(git status --porcelain -- src data assets)" ] || COMMIT="$COMMIT-dirty"
mkdir -p tests/results/screens
LOG=tests/results/ingame-next-$COMMIT.log
SHOTS=$PWD/tests/results/screens
GAMELOG=$GAME_DIR/../$(basename "$GAME_DIR").log
exec > >(tee "$LOG") 2>&1

c(){ "$CTL" --socket "$SOCK" --timeout 90 "$@" </dev/null; }
cs(){ "$CTL" --socket "$SOCK" --timeout 90 script; } # commands on stdin, one per line
pass=0; fail=0; skips=0
ok(){ pass=$((pass+1)); echo "PASS $1"; }
no(){ fail=$((fail+1)); echo "FAIL $1: $(echo "$2" | head -c 400)"; }
skip(){ skips=$((skips + 1)); echo "SKIP $1"; }
check(){ if echo "$2" | grep -q -- "$3"; then ok "$1"; else no "$1" "$2"; fi; }
nocheck(){ if echo "$2" | grep -q -- "$3"; then no "$1" "$2"; else ok "$1"; fi; }
same(){ if [ "$2" = "$3" ]; then ok "$1"; else no "$1" "got [$2], want [$3]"; fi; }
cmd(){ c command "$*" >/dev/null; }
say(){ c command "$*"; }
txt(){ c command "$*" | python3 -c 'import json, sys; print("\n".join(json.load(sys.stdin).get("chat", [])))'; } # the reply's text
w(){ c --timeout 900 wait "$1" >/dev/null; } # a sprint can take longer than the usual 90 s
# /tick sprint N, then wait for the game log's "Sprint completed" (sunrise-ctl's wait counts client ticks, which
# don't sprint).
sprint(){
  local before; before=$(grep -c "Sprint completed" "$GAMELOG")
  cmd "tick sprint $1"
  for _ in $(seq 1 300); do [ "$(grep -c "Sprint completed" "$GAMELOG")" -gt "$before" ] && break; sleep 1; done
  w 5
}
tick_now(){ c wait 1 | python3 -c 'import json, sys; print(json.load(sys.stdin)["ticks"])'; }
hand(){ cmd "item replace entity @s weapon.mainhand with $1 ${2:-1}"; w 3; c select 1 >/dev/null; }
tpp(){ cmd "tp @s $*"; w 3; } # /tp: sunrise-ctl's own tp moves only a creative player
# `execute if entity SELECTOR`'s count (0 for none).
count(){ say "execute if entity $1" | python3 -c 'import json, sys; print(json.load(sys.stdin).get("result") or 0)'; }
# The `counts` of `blocks X1 Y1 Z1 X2 Y2 Z2` for ITEM (0 when none).
nblocks(){ local id=$1; shift; c blocks "$@" | python3 -c 'import json, sys; print(json.load(sys.stdin)["counts"].get(sys.argv[1], 0))' "$id"; }
# Every Matter Cluster's `total` within 32 blocks, on the ground and in the inventory, as `<on the ground> <held>`.
cluster_totals(){
  local g i
  g=$(c entities 32 item | python3 -c '
import json, re, sys
d = json.load(sys.stdin)
print(sum(int(m) for e in d.get("entities", []) if e.get("item", {}).get("item") == "avaritia:matter_cluster"
          for m in re.findall(r"total:(\d+)", e["item"].get("components") or "")))')
  i=$(say "data get entity @s Inventory" | python3 -c '
import json, re, sys
print(sum(int(m) for m in re.findall(r"total: (\d+)", json.load(sys.stdin)["chat"][0])))')
  echo "$g $i"
}
flying(){ c state | python3 -c 'import json, sys; print(json.load(sys.stdin)["player"]["flying"])'; }
# A double tap of space, one key command at a time (a `script` of the same taps left the player on the ground);
# tried up to three times while the player is not yet flying.
double_jump(){
  local i
  for i in 1 2 3; do
    c key space down >/dev/null; sleep 0.1; c key space up >/dev/null; sleep 0.1
    c key space down >/dev/null; sleep 0.1; c key space up >/dev/null; w 10
    [ "$(flying)" = True ] && return
  done
}
health(){ c state | python3 -c 'import json, sys; print(json.load(sys.stdin)["player"]["health"])'; }
wear_set(){ local s; for s in head:helm chest:chest legs:pants feet:shoes; do cmd "item replace entity @s armor.${s%%:*} with avaritia:infinity_${s#*:}"; done; w 3; }
shot(){ c screenshot "$SHOTS/$1.png" >/dev/null && echo "  screenshot tests/results/screens/$1.png"; }

# ---- The game.
CONFIG=$GAME_DIR/config/avaritia.toml
SAVED_CONFIG=$(mktemp)
cp "$CONFIG" "$SAVED_CONFIG" 2>/dev/null || : > "$SAVED_CONFIG"
GAME_PID=
launch(){
  cargo sunrise-mod run --resources "$RESOURCES" -- --control "${WINDOW_ARGS[@]}" --control-socket "$SOCK" --game-dir "$GAME_DIR" \
    --world "$WORLD" --creative --test-terrain --render-distance 4 > "$GAMELOG" 2>&1 &
  GAME_PID=$!
  for _ in $(seq 1 150); do c hello >/dev/null 2>&1 && break; sleep 2; done
  c --timeout 180 wait-ready >/dev/null || { echo "FAIL the game did not start; see $GAMELOG"; exit 1; }
  for k in "time set day" "gamerule advance_time false" "weather clear" "difficulty peaceful" "gamerule spawn_mobs false" "gamerule do_tile_drops true"; do cmd "$k"; done
}
shutdown(){
  [ -n "$GAME_PID" ] || return 0
  c quit >/dev/null 2>&1
  for _ in $(seq 1 60); do pgrep -f -- "--control-socket $SOCK" >/dev/null || break; sleep 1; done
  pkill -f -- "--control-socket $SOCK" 2>/dev/null
  wait "$GAME_PID" 2>/dev/null; GAME_PID=
}
cleanup(){ shutdown; cp "$SAVED_CONFIG" "$CONFIG"; rm -f "$SAVED_CONFIG"; }
trap cleanup EXIT
set_config(){ # key value ...: the saved config (or the defaults) with these lines replaced or added
  local text k v; text=$(cat "$SAVED_CONFIG")
  [ -n "$text" ] || text=$(printf '[general]\ncraftingOnly = false\nendStone = true\nendestGriefing = true\n[materials]\ncopper = true\n[balance]\ncostModifier = 0\ncostMultiplier = 0\n')
  while [ $# -ge 2 ]; do
    k=$1; v=$2; shift 2
    if echo "$text" | grep -qE "^$k *="; then text=$(echo "$text" | sed -E "s/^$k *=.*/$k = $v/"); else text=$(printf '%s\n%s = %s\n' "$text" "$k" "$v"); fi
  done
  mkdir -p "$(dirname "$CONFIG")"; echo "$text" > "$CONFIG"
}

c --timeout 5 hello >/dev/null 2>&1 && { echo "FAIL something already answers on $SOCK"; exit 1; }
echo "== Avaritia alpha.2-5 in game: commit $COMMIT, $(date -u +%Y-%m-%dT%H:%MZ), world $WORLD in $GAME_DIR"
rm -rf "${GAME_DIR:?}/saves/${WORLD:?}"
set_config costModifier 0 costMultiplier 0 endestGriefing true endestTileGriefing true
launch
cmd "forceload add -48 -48 112 112"; c tp 10 101 10 >/dev/null; w 60
cmd "fill -10 99 -14 100 99 100 minecraft:stone"; w 10
nocheck "no missing textures for avaritia: at load" "$(grep "missing texture for avaritia:" "$GAMELOG")" "avaritia:"

echo "== Neutron Collector (a pile every 7111 ticks, a hopper below takes it)"
N="0 100 0"
cmd "fill -2 100 -2 12 104 4 minecraft:air"; cmd "setblock $N avaritia:neutron_collector"; w 5
p1=$(say "data get block $N Progress" | python3 -c 'import json, sys; print(json.load(sys.stdin).get("result") or 0)'); w 20
p2=$(say "data get block $N Progress" | python3 -c 'import json, sys; print(json.load(sys.stdin).get("result") or 0)')
if [ "$p2" -gt "$p1" ]; then ok "its Progress counts up ($p1 -> $p2 over 20 ticks)"; else no "its Progress counts up" "$p1 -> $p2"; fi
cmd "setblock 0 99 0 minecraft:hopper"; cmd "data merge block $N {Progress:0}"; w 2
sprint 7200
check "after 7200 sprinted ticks the hopper below holds one Neutron Pile" "$(txt "data get block 0 99 0 Items")" 'count: 1, Slot: 0b, id: "avaritia:neutron_pile"'
p3=$(say "data get block $N Progress" | python3 -c 'import json, sys; print(json.load(sys.stdin).get("result") or 0)')
if [ "$p3" -lt 7111 ] && [ "$p3" -lt 400 ]; then ok "the count restarted after the pile (Progress $p3)"; else no "the count restarted after the pile" "Progress $p3"; fi
nocheck "the collector holds no Items" "$(txt "data get block $N")" "Items:"

echo "== Neutronium Compressor (default cost 400 for iron; the count is saved; another material waits)"
K="3 100 0"
cmd "setblock $K avaritia:neutronium_compressor"; w 2
cmd "item replace block $K container.0 with minecraft:iron_block 64"; w 10
cmd "setblock 3 101 0 minecraft:hopper[facing=down]"; cmd "item replace block 3 101 0 container.0 with minecraft:iron_block 2"; w 40
k=$(txt "data get block $K")
check "64 iron blocks poured in, then 2 from a hopper on top: Progress 66" "$k" "Progress: 66"
check "processing the Iron Singularity" "$k" 'Processing: "avaritia:iron_singularity"'
check "ingredient Block of Iron" "$k" 'Ingredient: "minecraft:iron_block"'
nocheck "the input is used up" "$k" "Items:"
cmd "item replace block $K container.0 with minecraft:gold_block 5"; w 10
k=$(txt "data get block $K")
check "5 gold blocks wait in the input while iron is in progress" "$k" 'count: 5, Slot: 0b, id: "minecraft:gold_block"'
check "Progress stays 66" "$k" "Progress: 66"

echo "== Matter Cluster pickup merge (no duplication: the totals are conserved)"
cmd "clear @s"; cmd "gamemode survival"; tpp 0.5 100 8.5; w 5
cmd 'give @s avaritia:matter_cluster[custom_data={clusteritems:{items:[{item:{id:"minecraft:stone"},count:1000}],total:1000}}]'
cmd 'summon item 0.5 100.2 9.5 {PickupDelay:0s,Item:{id:"avaritia:matter_cluster",count:1,components:{"minecraft:custom_data":{clusteritems:{items:[{item:{id:"minecraft:dirt"},count:300},{item:{id:"minecraft:stone"},count:50}],total:350}}}}}'
w 30
inv=$(txt "data get entity @s Inventory")
same "one cluster in the inventory" "$(echo "$inv" | grep -o 'avaritia:matter_cluster' | wc -l | tr -d ' ')" 1
check "it holds 1000 + 350 = 1350" "$inv" "total: 1350"
check "1050 stone in it" "$inv" 'id: "minecraft:stone"}, count: 1050'
check "300 dirt in it" "$inv" 'id: "minecraft:dirt"}, count: 300'
same "nothing left on the ground, nothing extra held (ground, held)" "$(cluster_totals)" "0 1350"
cmd "clear @s"
cmd 'give @s avaritia:matter_cluster[custom_data={clusteritems:{items:[{item:{id:"minecraft:stone"},count:16000}],total:16000}}]'
cmd 'summon item 0.5 100.2 9.5 {PickupDelay:0s,Item:{id:"avaritia:matter_cluster",count:1,components:{"minecraft:custom_data":{clusteritems:{items:[{item:{id:"minecraft:dirt"},count:1000}],total:1000}}}}}'
w 40
inv=$(txt "data get entity @s Inventory")
check "a near-full cluster is filled to 16384" "$inv" "total: 16384"
check "the rest (616) is picked up as a second cluster" "$inv" "total: 616"
same "17000 in all, nothing on the ground (ground, held)" "$(cluster_totals)" "0 17000"
cmd "clear @s"

echo "== Cluster Opener (a stack at a time; nothing lost while the output is full; a hopper empties it)"
O="6 100 0"
cmd "setblock $O avaritia:cluster_opener"; w 2
cmd "data merge block $O {Items:[{Slot:0b,id:\"avaritia:matter_cluster\",count:1,components:{\"minecraft:custom_data\":{clusteritems:{items:[{item:{id:\"minecraft:stone\"},count:100},{item:{id:\"minecraft:diamond\"},count:7}],total:107}}}}]}"
w 20
o=$(txt "data get block $O Items")
check "one stack of stone came out" "$o" 'count: 64, Slot: 1b, id: "minecraft:stone"'
check "the cluster keeps the rest (43)" "$o" "total: 43"
w 40
same "the output still full: nothing more taken, 64 + 43 = 107 kept" "$(txt "data get block $O Items" | grep -o 'total: 43\|count: 64, Slot: 1b' | xargs)" "total: 43 count: 64, Slot: 1b"
cmd "setblock 6 99 0 minecraft:hopper"; sprint 1200
h=$(txt "data get block 6 99 0 Items")
same "the hopper took all 100 stone and 7 diamonds" "$(echo "$h" | grep -o 'count: [0-9]*, Slot: [0-9]b, id: "minecraft:[a-z]*' | sed 's/.*count: \([0-9]*\).*minecraft:\(.*\)/\2 \1/' | sort | awk '{n[$1]+=$2} END {for (k in n) printf "%s=%s ", k, n[k]}' | xargs)" "diamond=7 stone=100"
nocheck "the opener is empty (the used-up cluster went)" "$(txt "data get block $O")" "Items:"

echo "== World Breaker, hammer mode, in survival: 16 x 15 x 16 from a side face, drops as one cluster"
X=20; Y=106; Z=24
area_site(){ # the hammer's box around (X, Y, Z) hit from the south, all stone but a 2-high tunnel to the face
  cmd "gamemode creative"; cmd "kill @e[type=item]"
  cmd "fill $((X-10)) $((Y-2)) $((Z-10)) $((X+9)) $((Y+14)) $((Z+9)) minecraft:air"
  cmd "fill $((X-8)) $((Y-1)) $((Z-8)) $((X+7)) $((Y+13)) $((Z+7)) minecraft:stone"
  cmd "fill $X $Y $((Z+1)) $X $((Y+1)) $((Z+7)) minecraft:air"; w 10
}
area_site
same "the box holds 3840 - 14 = 3826 stone" "$(nblocks minecraft:stone $((X-10)) $((Y-2)) $((Z-10)) $((X+9)) $((Y+14)) $((Z+9)))" 3826
cmd "clear @s"; cmd "gamemode survival"; tpp "$X.5" "$Y" "$((Z+2)).5" 180 30
hand 'avaritia:infinity_pickaxe[custom_data={hammer:1b}]'
c look-at block "$X" "$Y" "$Z" >/dev/null; w 3
b=$(c break "$X" "$Y" "$Z"); w 30
check "the block hit breaks" "$b" '"block":"minecraft:air"'
same "every stone of the box is gone" "$(nblocks minecraft:stone $((X-10)) $((Y-2)) $((Z-10)) $((X+9)) $((Y+14)) $((Z+9)))" 0
t=$(cluster_totals); same "the clusters hold 3826 cobblestone, one per block (ground + held)" "$(( ${t% *} + ${t#* } ))" 3826
nocheck "no loose cobblestone dropped" "$(c entities 32 item)" '"item":"minecraft:cobblestone"'
r=$(txt "data get entity @s SelectedItem")
check "sneak-use toggles hammer mode off" "$(printf 'key shift down\nsleep 0.3\nuse-item\nsleep 0.3\nkey shift up\n' | cs >/dev/null; w 5; txt "data get entity @s SelectedItem")" "hammer: 0b"
check "  (it was on before: $(echo "$r" | grep -o 'hammer: [01]b'))" "$r" "hammer: 1b"

echo "== Planet Eater, destroyer mode: the same area, dirt and cobblestone (trash) discarded, iron ore kept"
X=56; area_site
cmd "fill $((X-8)) $((Y+5)) $((Z-8)) $((X+7)) $((Y+6)) $((Z+7)) minecraft:dirt"
cmd "fill $((X-8)) $((Y+7)) $((Z-8)) $((X+7)) $((Y+7)) $((Z+7)) minecraft:iron_ore"; w 10
cmd "clear @s"; cmd "gamemode survival"; tpp "$X.5" "$Y" "$((Z+2)).5" 180 30
hand 'avaritia:infinity_shovel[custom_data={destroyer:1b}]'
c look-at block "$X" "$Y" "$Z" >/dev/null; w 3
c break "$X" "$Y" "$Z" --timeout 20 >/dev/null; w 30
same "stone and dirt gone" "$(nblocks minecraft:stone $((X-10)) $((Y-2)) $((Z-10)) $((X+9)) $((Y+14)) $((Z+9)))/$(nblocks minecraft:dirt $((X-10)) $((Y-2)) $((Z-10)) $((X+9)) $((Y+14)) $((Z+9)))" 0/0
same "the 256 iron ore stay (a shovel can't harvest them)" "$(nblocks minecraft:iron_ore $((X-10)) $((Y-2)) $((Z-10)) $((X+9)) $((Y+14)) $((Z+9)))" 256
same "no drops at all (cobblestone and dirt are trash)" "$(c entities 32 item | python3 -c 'import json, sys; print(len(json.load(sys.stdin)["entities"]))') $(cluster_totals)" "0 0 0"

echo "== Nature's Ruin: felling a tree"
cmd "gamemode creative"; cmd "kill @e[type=item]"; cmd "clear @s"
TX=0; TY=100; TZ=34
cmd "fill $((TX-4)) $TY $((TZ-4)) $((TX+14)) $((TY+8)) $((TZ+4)) minecraft:air"
cmd "fill $((TX-3)) $((TY+3)) $((TZ-3)) $((TX+3)) $((TY+6)) $((TZ+3)) minecraft:oak_leaves[persistent=true]"
cmd "fill $TX $TY $TZ $TX $((TY+5)) $TZ minecraft:oak_log"
cmd "fill $((TX+4)) $((TY+5)) $TZ $((TX+12)) $((TY+5)) $TZ minecraft:oak_leaves[persistent=true]"; w 10
leaves0=$(nblocks minecraft:oak_leaves $((TX-4)) $TY $((TZ-4)) $((TX+14)) $((TY+8)) $((TZ+4)))
cmd "gamemode survival"; tpp "$TX.5" "$TY" "$((TZ+2)).5" 180 30
hand avaritia:infinity_axe
c look-at block "$TX" "$TY" "$TZ" >/dev/null; w 3
c break "$TX" "$TY" "$TZ" >/dev/null; w 80
same "all 6 logs felled" "$(nblocks minecraft:oak_log $((TX-4)) $TY $((TZ-4)) $((TX+14)) $((TY+8)) $((TZ+4)))" 0
leaves1=$(nblocks minecraft:oak_leaves $((TX-4)) $TY $((TZ-4)) $((TX+14)) $((TY+8)) $((TZ+4)))
if [ "$leaves1" -lt "$leaves0" ]; then ok "leaves near the logs felled ($leaves0 -> $leaves1)"; else no "leaves near the logs felled" "$leaves0 -> $leaves1"; fi
check "a leaf 12 out along the branch stays (the step budget)" "$(c block $((TX+12)) $((TY+5)) "$TZ")" "oak_leaves"
check "a crown leaf next to the trunk is gone" "$(c block $((TX+1)) $((TY+5)) "$TZ")" '"minecraft:air"'

echo "== Nature's Ruin: a 64 x 2 x 64 log/leaf checkerboard stops at 35 blocks (taxicab) and 4097 blocks"
cmd "gamemode creative"; cmd "kill @e[type=item]"; cmd "clear @s"
X0=-40; CY=101; Z0=42
cmd "fill $X0 $CY $Z0 $((X0+63)) $((CY+4)) $((Z0+63)) minecraft:air"
for dx in 0 1; do for dy in 0 1; do for dz in 0 1; do
  if [ $(((dx + dy + dz) % 2)) = 0 ]; then b=minecraft:oak_log; else b="minecraft:oak_leaves[persistent=true]"; fi
  cmd "setblock $((X0+dx)) $((CY+dy)) $((Z0+dz)) $b"
done; done; done
s=2; while [ $s -lt 64 ]; do cmd "clone $X0 $CY $Z0 $((X0+s-1)) $((CY+1)) $((Z0+1)) $((X0+s)) $CY $Z0"; s=$((s * 2)); done
s=2; while [ $s -lt 64 ]; do cmd "clone $X0 $CY $Z0 $((X0+63)) $((CY+1)) $((Z0+s-1)) $X0 $CY $((Z0+s))"; s=$((s * 2)); done
w 20
same "8192 blocks laid" "$(( $(nblocks minecraft:oak_log $X0 $CY $Z0 $((X0+63)) $((CY+1)) $((Z0+63))) + $(nblocks minecraft:oak_leaves $X0 $CY $Z0 $((X0+63)) $((CY+1)) $((Z0+63))) ))" 8192
OX=$((X0+32)); OY=$((CY+1)); OZ=$((Z0+33))
cmd "gamemode survival"; tpp "$OX.5" $((CY+2)) "$((OZ+2)).5" 180 50
hand avaritia:infinity_axe
c look-at block "$OX" "$OY" "$OZ" >/dev/null; w 3
c break "$OX" "$OY" "$OZ" >/dev/null; w 120
c blocks $X0 $CY $Z0 $((X0+63)) $((CY+1)) $((Z0+63)) > "$GAME_DIR/cb1.json"; w 100
c blocks $X0 $CY $Z0 $((X0+63)) $((CY+1)) $((Z0+63)) > "$GAME_DIR/cb2.json"
r=$(python3 - "$GAME_DIR/cb1.json" "$GAME_DIR/cb2.json" $OX $OY $OZ $X0 $CY $Z0 <<'PY'
import json, sys
a = json.load(open(sys.argv[1])); b = json.load(open(sys.argv[2]))
ox, oy, oz, x0, y0, z0 = map(int, sys.argv[3:])
left = {tuple(p[:3]) for p in b["blocks"]}
cells = {(x, y, z) for x in range(x0, x0 + 64) for y in (y0, y0 + 1) for z in range(z0, z0 + 64)}
broken = cells - left
d = lambda p: abs(p[0] - ox) + abs(p[1] - oy) + abs(p[2] - oz)
far = [p for p in cells if d(p) > 35]
print(len(broken), max(map(d, broken)) if broken else -1, len(far), len([p for p in far if p in left]), int(a["counts"] == b["counts"]))
PY
)
read -r nb maxd nfar farleft stable <<< "$r"
if [ "$nb" -gt 0 ] && [ "$nb" -le 4097 ]; then ok "$nb blocks felled, at most 4097 (the visit cap + the origin)"; else no "felled count within the cap" "$r"; fi
if [ "$maxd" -le 35 ]; then ok "the farthest felled block is $maxd blocks (taxicab) from the origin, within 35"; else no "felled within 35" "$r"; fi
same "all $nfar cells beyond 35 blocks are still there" "$farleft" "$nfar"
same "the felling has finished (the same blocks 100 ticks later)" "$stable" 1
cmd "kill @e[type=item]"; cmd "clear @s"

echo "== Skullfire Sword: a skeleton killed with it drops a wither skull"
cmd "gamemode survival"; cmd "difficulty easy"; cmd "effect give @s resistance 600 4 true"
cmd "fill 76 100 16 86 104 26 minecraft:air"
tpp 80.5 100 20.5 0 0
hand avaritia:skull_sword
cmd 'summon skeleton 80.5 100 23.5 {NoAI:1b,PersistenceRequired:1b,equipment:{head:{id:"minecraft:leather_helmet",count:1}}}'; w 5
id=$(c entities 8 skeleton | python3 -c 'import json, sys; print(next((e["id"] for e in json.load(sys.stdin)["entities"] if e["health"] > 0), ""))')
h=$(c hunt "$id"); w 20
check "the skeleton died" "$h" '"gone":true'
check "a wither skull was picked up from its drops" "$(txt "data get entity @s Inventory")" "minecraft:wither_skeleton_skull"
cmd "clear @s"

echo "== Sword of the Cosmos"
cmd "kill @e[type=zombie]"; w 30
hand avaritia:infinity_sword
hit_zombie(){ # NBT: summon a NoAI zombie with NBT in front, hit it once; echo the attack reply
  cmd "kill @e[type=zombie]"; w 30
  cmd "summon zombie 80.5 100 23.5 $1"; w 5
  local zid; zid=$(c entities 8 zombie | python3 -c 'import json, sys; print(next((e["id"] for e in json.load(sys.stdin)["entities"] if e["health"] > 0), ""))')
  c look-at entity "$zid" >/dev/null; c attack; w 20
}
a=$(hit_zombie '{NoAI:1b,PersistenceRequired:1b,equipment:{head:{id:"minecraft:leather_helmet",count:1},offhand:{id:"minecraft:totem_of_undying",count:1}}}')
check "one hit kills a zombie holding a totem of undying" "$a" '"alive":false'
same "no zombie is left (the totem did not save it)" "$(count '@e[type=zombie,distance=..8]')" 0
a=$(hit_zombie '{NoAI:1b,PersistenceRequired:1b,Invulnerable:1b,equipment:{head:{id:"minecraft:leather_helmet",count:1}}}')
check "an Invulnerable zombie is not hurt (as in Java: hitEntity runs only after attackEntityFrom succeeded)" "$a" '"alive":true'
cmd "kill @e[type=zombie]"; cmd "difficulty peaceful"
echo "  (the sword on a creative player, its creative-kill advancement and a player in full Infinity: two clients on a dedicated server, tests/ingame-round2.sh phase 4)"
( c use-item --hold 1.0 >/dev/null ) & up=$!; sleep 0.5
check "blocking with the sword (use held): /damage refused" "$(say "damage @s 2 minecraft:generic")" "invulnerable"
wait "$up"; w 30
check "let go: the block ends, /damage applies" "$(say "damage @s 2 minecraft:generic")" "Applied 2.0 damage"
cmd "effect clear @s"; cmd "effect give @s instant_health 1 5 true"; w 5

echo "== Infinity armour: full set immunity, chestplate flight"
cmd "clear @s"; cmd "gamemode survival"; wear_set
for t in generic lava out_of_world fall; do
  check "full set: /damage 30 $t refused" "$(say "damage @s 30 minecraft:$t")" "invulnerable"
done
same "health still 20" "$(health)" 20.0
cmd "item replace entity @s armor.head with minecraft:air"; w 30   # past the hurt cooldown of the refused hits
check "without the helmet: /damage 8 generic applies" "$(say "damage @s 8 minecraft:generic")" "Applied 8.0 damage"
hp=$(health); [ "$hp" = 20.0 ] && { w 2; hp=$(health); }; if python3 -c "import sys; sys.exit(0 if float('$hp') < 20 else 1)"; then ok "health went down ($hp)"; else no "health went down" "$hp"; fi
cmd "effect give @s instant_health 1 5 true"; w 5
tpp 0.5 100 -10.5 0 0
cmd "clear @s"; cmd "item replace entity @s armor.chest with avaritia:infinity_chest"; w 10
check "the chestplate grant is recorded (avaritia:armor_flight)" "$(txt "data get entity @s NeoForgeData")" "avaritia:armor_flight\": 1b"
double_jump
same "with the chestplate (survival) a double jump flies" "$(flying)" True
cmd "item replace entity @s armor.chest with minecraft:air"; w 10
same "taking it off ends the flight" "$(flying)" False
double_jump
same "without it a double jump does not fly" "$(flying)" False
nocheck "the grant record is gone" "$(txt "data get entity @s NeoForgeData")" "armor_flight"
cmd "gamemode creative"; cmd "item replace entity @s armor.chest with avaritia:infinity_chest"; w 10
cmd "item replace entity @s armor.chest with minecraft:air"; w 10; double_jump
same "creative keeps its own flight when the chestplate comes off" "$(flying)" True
cmd "gamemode survival"; w 5

echo "== Longbow of the Heavens: heaven arrows, a 35-arrow barrage per embedded shot, stops on release"
cmd "kill @e[type=arrow]"; cmd "clear @s"; wear_set
cmd "fill 61 100 80 90 130 100 minecraft:air"; cmd "fill 88 100 80 88 115 100 minecraft:stone"
tpp 62.5 100 90.5 -90 0
hand avaritia:infinity_bow
c use-item --hold 0.7 >/dev/null
maxsub=0; owner=""
for _ in $(seq 1 12); do
  n=$(count '@e[type=arrow,nbt={Tags:["avaritia:heaven_sub_arrow"]}]'); [ "$n" -gt "$maxsub" ] && maxsub=$n
  [ -z "$owner" ] && [ "$n" -gt 0 ] && owner=$(txt 'data get entity @e[type=arrow,nbt={Tags:["avaritia:heaven_sub_arrow"]},limit=1] Owner' | grep -o '\[I;[^]]*\]')
  w 3
done
prim=$(count '@e[type=arrow,nbt={Tags:["avaritia:heaven_arrow"]}]')
same "a 0.7 s hold (14 ticks) fires one heaven arrow (on the 13th tick)" "$prim" 1
same "the embedded primary rained one barrage of 35 sub-arrows" "$maxsub" 35
same "the sub-arrows' owner is the shooter" "$owner" "$(txt "data get entity @s UUID" | grep -o '\[I;[^]]*\]')"
check "the primaries carry 60 damage and creative-only pickup" "$(txt 'data get entity @e[type=arrow,nbt={Tags:["avaritia:heaven_arrow"]},limit=1]')" "damage: 60.0d.*pickup: 2b"
w 60; cmd "kill @e[type=arrow]"; w 60
same "let go: no more arrows come" "$(count '@e[type=arrow]')" 0

echo "== Endest Pearl and the Gaping Void"
cmd "kill @e[type=item]"; cmd "clear @s"; cmd "gamemode survival"; wear_set
cmd "fill 61 100 50 80 110 70 minecraft:air"; cmd "fill 70 100 55 72 104 65 minecraft:stone"; w 5
stone0=$(nblocks minecraft:stone 69 100 54 73 105 66)
tpp 60.5 100 60.5 -90 0
hand avaritia:endest_pearl 4
cmd 'summon item 64.5 100.2 66.5 {Item:{id:"minecraft:diamond",count:1},PickupDelay:32767,Tags:["pulled"]}'; w 5
d0=$(txt 'data get entity @e[type=item,tag=pulled,limit=1] Pos' | grep -o '\[[^]]*\]')
t0=$(tick_now); c use-item >/dev/null; w 5
check "the player was not teleported to the impact" "$(c state | python3 -c 'import json, sys; print(round(json.load(sys.stdin)["player"]["position"][0]))')" "^6[01]$"
w 15
same "one pearl thrown (4 -> 3 in survival)" "$(txt "data get entity @s SelectedItem" | grep -o 'count: [0-9]*')" "count: 3"
same "one Gaping Void" "$(count '@e[type=avaritia:gaping_void]')" 1
w 40
d1=$(txt 'data get entity @e[type=item,tag=pulled,limit=1] Pos' | grep -o '\[[^]]*\]')
vp=$(txt 'data get entity @e[type=avaritia:gaping_void,limit=1] Pos' | grep -o '\[[^]]*\]')
[ -n "$vp" ] || vp="[69.75d, 101.0d, 60.5d]"   # where the pearl meets the wall's face, if the void's Pos can't be read
moved=$(python3 -c '
import sys
p = lambda s: [float(v.rstrip("d")) for v in s.strip("[]").split(", ")] if s else None
a, b, v = p(sys.argv[1]), p(sys.argv[2]), p(sys.argv[3])
dist = lambda q: sum((q[i] - v[i]) ** 2 for i in range(3)) ** 0.5
print("gone" if b is None else ("closer" if dist(b) < dist(a) - 0.5 else "same"))' "$d0" "$d1" "$vp")
check "the void pulls a dropped item toward it ($d0 -> ${d1:-gone})" "$moved" "closer\|gone"
stone1=$(nblocks minecraft:stone 69 100 54 73 105 66)
if [ "$stone1" -lt "$stone0" ]; then ok "it breaks blocks ($stone0 -> $stone1 stone)"; else no "it breaks blocks" "$stone0 -> $stone1"; fi
gone=""
for _ in $(seq 1 40); do w 10; [ "$(count '@e[type=avaritia:gaping_void]')" = 0 ] && { gone=$(tick_now); break; }; done
if [ -n "$gone" ] && [ $((gone - t0)) -ge 186 ] && [ $((gone - t0)) -le 240 ]; then ok "it collapses and goes $((gone - t0)) ticks after the throw (age 186 + the flight)"; else no "it collapses at age 186" "throw at $t0, gone at ${gone:-never}"; fi

echo "== Immortal items: an Infinity Ingot survives lava and never despawns; a diamond burns"
cmd "kill @e[type=item]"; cmd "gamemode creative"
cmd "fill 40 99 60 44 99 64 minecraft:lava"; cmd "fill 39 98 59 45 98 65 minecraft:stone"; w 5
cmd 'summon item 41.5 100.2 61.5 {Item:{id:"avaritia:infinity_ingot",count:1},PickupDelay:32767,Tags:["imm"]}'
cmd 'summon item 43.5 100.2 63.5 {Item:{id:"minecraft:diamond",count:1},PickupDelay:32767,Tags:["ctl"]}'
cmd 'summon item 30.5 100.2 61.5 {Item:{id:"minecraft:diamond",count:1},PickupDelay:32767,Tags:["old"]}'
w 60
same "the ingot is still there after 60 ticks in lava" "$(count '@e[type=item,tag=imm]')" 1
same "the diamond in lava burned" "$(count '@e[type=item,tag=ctl]')" 0
check "the ingot's Age is the never-despawn sentinel" "$(txt 'data get entity @e[type=item,tag=imm,limit=1] Age')" "-32768s"
sprint 6100
same "after 6100 more ticks the ingot is still there" "$(count '@e[type=item,tag=imm]')" 1
same "an ordinary diamond on the ground despawned" "$(count '@e[type=item,tag=old]')" 0

echo "== Rendering: screenshots (described in tests/results/PARITY-evidence-next.md)"
c options-set chatVisibility 2 >/dev/null
cmd "kill @e[type=item]"; cmd "clear @s"; cmd "gamemode survival"; tpp 0.5 100 -10.5 0 0
for it in infinity_sword infinity_bow infinity_catalyst infinity_ingot neutron_pile iron_singularity clay_singularity endest_pearl infinity_shoes matter_cluster infinity_pickaxe; do cmd "give @s avaritia:$it"; done
w 10; c open-inventory >/dev/null; w 20; shot inventory-slot; c close >/dev/null; w 5
cmd "item replace entity @s weapon.offhand with avaritia:infinity_bow"; c select 1 >/dev/null; w 20
shot both-hands
cmd "time set midnight"; w 20; shot both-hands-night; cmd "time set day"; w 5
cmd "item replace entity @s weapon.offhand with minecraft:air"
cmd "summon item 0.5 100.2 -7.5 {Item:{id:\"avaritia:infinity_sword\",count:1},PickupDelay:32767}"
cmd "summon item 1.5 100.2 -7.5 {Item:{id:\"avaritia:infinity_chest\",count:1},PickupDelay:32767}"
tpp 0.5 101 -10.5 0 30; w 30; shot dropped-item
c look 30 30 >/dev/null; w 10; shot dropped-item-turned
nocheck "no universium pipeline or shader errors in the game log" "$(grep -i "universium" "$GAMELOG" | grep -i "error\|fail\|stale")" "."
cmd "kill @e[type=item]"; cmd "clear @s"; wear_set; tpp 0.5 100 -10.5 0 0
c key f5 tap >/dev/null; w 20; shot third-person-armor
double_jump; w 10; same "flying for the wings screenshots" "$(flying)" True; shot third-person-flying-wings
c key f5 tap >/dev/null; w 20; shot front-flying-wings
c key f5 tap >/dev/null; w 5
c options-set chatVisibility 0 >/dev/null

echo "== left for phase 2: the chestplate on, flying granted"
cmd "clear @s"; cmd "gamemode survival"; cmd "item replace entity @s armor.chest with avaritia:infinity_chest"; w 10
check "compressor before the restart: Progress 66, gold waiting" "$(txt "data get block $K")" "Progress: 66"
cmd "setblock 3 101 0 minecraft:air"
c save >/dev/null; w 10
shutdown

echo "== phase 2: relaunched, same config"
launch
tpp 0.5 100 -10.5 0 0; w 40
k=$(txt "data get block $K")
check "after the restart: the compressor's Progress is still 66" "$k" "Progress: 66"
check "after the restart: still processing the Iron Singularity" "$k" 'Processing: "avaritia:iron_singularity"'
check "after the restart: the chestplate grant is still recorded" "$(txt "data get entity @s NeoForgeData")" "avaritia:armor_flight\": 1b"
double_jump
same "after the restart: the chestplate still lets a survival player fly" "$(flying)" True
cmd "item replace entity @s armor.chest with minecraft:air"; w 10
same "after the restart: taking it off still ends the flight" "$(flying)" False
c save >/dev/null; w 10
shutdown

echo "== phase 3: relaunched with costMultiplier = -1 (every compressor cost 1) and endestGriefing = false"
set_config costModifier 0 costMultiplier -1 endestGriefing false endestTileGriefing true
launch
tpp 0.5 100 -10.5 0 0; w 100
k=$(txt "data get block $K")
check "the saved count (66) at the new target (1): one Iron Singularity a tick, the output full at 64 (Java's progress -= target)" "$k" 'count: 64, Slot: 1b, id: "avaritia:iron_singularity"'
check "the other 2 stay counted (64 made + 2 = 66)" "$k" "Progress: 2"
check "the gold still waits (the output holds iron)" "$k" 'count: 5, Slot: 0b, id: "minecraft:gold_block"'
cmd "item replace block $K container.1 with minecraft:air"; w 20
k=$(txt "data get block $K")
check "the output emptied: the last 2 Iron Singularities" "$k" 'count: 2, Slot: 1b, id: "avaritia:iron_singularity"'
nocheck "and the iron is done" "$k" "Processing"
cmd "item replace block $K container.1 with minecraft:air"; w 40
check "5 gold blocks at cost 1: 5 Gold Singularities" "$(txt "data get block $K Items")" 'count: 5, Slot: 1b, id: "avaritia:gold_singularity"'
cmd "clear @s"; cmd "gamemode survival"; wear_set
cmd "fill 61 100 50 80 110 70 minecraft:air"; cmd "fill 70 100 55 72 104 65 minecraft:stone"; w 5
stone0=$(nblocks minecraft:stone 69 100 54 73 105 66)
tpp 60.5 100 60.5 -90 0
hand avaritia:endest_pearl 4
c use-item >/dev/null; w 40
same "endestGriefing = false: a void appears" "$(count '@e[type=avaritia:gaping_void]')" 1
w 100
same "endestGriefing = false: no block broken ($stone0 stone)" "$(nblocks minecraft:stone 69 100 54 73 105 66)" "$stone0"
shutdown

echo "RESULT pass=$pass fail=$fail skip=$skips"
[ "$fail" -eq 0 ]
