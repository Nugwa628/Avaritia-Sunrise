#!/bin/bash
# Avaritia in game, round 2: the features merged after tests/ingame-coverage.sh (Matter Cluster use, tooltip, names
# and icons; Compressor shift-click; Cluster Opener break; the Sword of the Cosmos' death messages and tooltip line;
# Skullfire's skeletonTypes; Fractured Ores; the Gaping Void's fade; the Breastplate's cure; the singularity tint;
# the recipe panel in the built-in JEI) and the checks that need a dedicated server or two players (spawn
# protection, the sword on a creative player, a player in full Infinity, other players' wings), driven through
# sunrise-ctl. Launches the game itself several times, and a dedicated server with two clients, so nothing else may
# be using the sockets, the game dirs or the server port.
#
#   tests/ingame-round2.sh   # writes tests/results/ingame-round2-<short commit>.log and screenshots under
#                            # tests/results/screens/round2/; exit status 1 on any FAIL
#
# Environment (defaults in brackets): CTL [Sunrise Dev 814d486's sunrise-ctl], SOCK [$XDG_RUNTIME_DIR/avaritia-r2.sock;
# the second client takes avaritia-r2b.sock], GAME_DIR [~/code/avaritia-port/run/game-r2], SERVER_DIR [GAME_DIR-server],
# PORT [25599], RESOURCES [the pinned prepared resources], WORLD [AvaritiaRound2, deleted and made afresh each run],
# PHASES [1 2 3 4: which phases run].
#
# Phase 1 (default config): Matter Cluster right-click spill (every item counted before and after), names, tooltip
# and fill icon screenshots; a super-critical cluster stays; Compressor shift-click routes; a Cluster Opener broken
# with a cluster in it and its output full drops both as clusters (reopened: totals kept); Infinity sword death
# messages (a named tamed wolf's death is told to its owner) and its tooltip; the Breastplate's cure; the Gaping
# Void's fade (screenshots); the 12 singularities' tint (screenshots); Fractured Ores off. Phase 2 (relaunch with
# skeletonTypes = ["minecraft:stray"], fractured = true, flashyAnimations = false): Skullfire on a stray and a
# skeleton, Fractured Ores on, the tint without flashy animations. Phase 3 (relaunch with JEI switched on in
# sunrise-mods.txt): the recipe panel's categories, R and U lookups and the click areas (screenshots). Phase 4 (a
# dedicated server built from the same dev app, an op and a non-op client): spawn protection against the hammer, the
# sword on a creative player and the creative-kill advancement, a player in full Infinity hit by the sword, the
# other player's wings (screenshot).
set -u
cd "$(dirname "$0")/.." || exit 2
SDK=$HOME/.local/share/sunrise-dev/814d486/sunrise-linux-x86_64
CTL=${CTL:-$SDK/sunrise-ctl}
SOCK=${SOCK:-$XDG_RUNTIME_DIR/avaritia-r2.sock}
SOCK2=${SOCK2:-$XDG_RUNTIME_DIR/avaritia-r2b.sock}
GAME_DIR=${GAME_DIR:-$HOME/code/avaritia-port/run/game-r2}
SERVER_DIR=${SERVER_DIR:-$GAME_DIR-server}
PORT=${PORT:-25599}
RESOURCES=${RESOURCES:-$SDK/.local/sunrise-client/26.3}
# The game renders offscreen: no window, so it never takes the mouse or the focus. AVARITIA_SHOW_WINDOW=1 shows it.
WINDOW_ARGS=(--offscreen)
[ "${AVARITIA_SHOW_WINDOW:-}" = 1 ] && WINDOW_ARGS=()
WORLD=${WORLD:-AvaritiaRound2}
PHASES=${PHASES:-1 2 3 4}
COMMIT=$(git rev-parse --short HEAD)
[ -z "$(git status --porcelain -- src data assets)" ] || COMMIT="$COMMIT-dirty"
SHOTS=$PWD/tests/results/screens/round2
mkdir -p "$SHOTS"
LOG=tests/results/ingame-round2-$COMMIT.log
GAMELOG=$GAME_DIR/../$(basename "$GAME_DIR").log
exec > >(tee "$LOG") 2>&1

c(){ "$CTL" --socket "$SOCK" --timeout 90 "$@" </dev/null; }
c2(){ "$CTL" --socket "$SOCK2" --timeout 90 "$@" </dev/null; }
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
w(){ c --timeout 900 wait "$1" >/dev/null; }
hand(){ c select 1 >/dev/null; w 2; cmd "item replace entity @s weapon.mainhand with $1 ${2:-1}"; w 3; } # into hotbar slot 1, selected
tpp(){ cmd "tp @s $*"; w 3; } # /tp: sunrise-ctl's own tp moves only a creative player
count(){ say "execute if entity $1" | python3 -c 'import json, sys; print(json.load(sys.stdin).get("result") or 0)'; }
shot(){ c screenshot "$SHOTS/$1.png" >/dev/null && echo "  screenshot tests/results/screens/round2/$1.png"; }
open_at(){ # X Y Z: open the block's menu from 2 south of it
  tpp "$1.5" "$2" "$(($3 + 2)).5" 180 30; c look-at block "$1" "$2" "$3" >/dev/null; c interact "$1" "$2" "$3" >/dev/null; w 5
}
effects(){ c effects | python3 -c 'import json, sys; print(" ".join(sorted(e["id"] for e in json.load(sys.stdin)["effects"]["active"])))'; }
held(){ c inventory | python3 -c 'import json, sys; h = json.load(sys.stdin).get("held") or {}; print(h.get("item") or "-", h.get("components") or "")'; }
offhand(){ c inventory | python3 -c 'import json, sys; h = json.load(sys.stdin).get("offhand") or {}; print(h.get("item") or "-")'; }
last_seq(){ "$CTL" --socket "${1:-$SOCK}" events --limit 1 </dev/null | python3 -c 'import json, sys; print(json.load(sys.stdin).get("last", 0))'; }
# The chat lines since SEQ that contain WORD, one per line.
chat_since(){ "$CTL" --socket "${3:-$SOCK}" events --since "$1" </dev/null | python3 -c '
import json, sys
for e in json.load(sys.stdin).get("events", []):
    if e.get("event") == "chat" and sys.argv[1] in e.get("text", ""):
        print(e["text"])' "$2"; }
# Every item within 32 blocks, on the ground and in the inventory, as sorted `<item> <count>` lines: a Matter
# Cluster's contents count as their items (`<item>` of each entry), the cluster itself not at all.
all_items(){
  c entities 32 item > "$GAME_DIR/r2-ground.json"
  c inventory > "$GAME_DIR/r2-inv.json"
  python3 - "$GAME_DIR/r2-ground.json" "$GAME_DIR/r2-inv.json" <<'PY'
import json, re, sys
from collections import Counter
n = Counter()
def add(item, count, comps):
    if item == "avaritia:matter_cluster":
        for entry in re.findall(r'\{(count:\d+,item:\{[^{}]*\}|item:\{[^{}]*\},count:\d+)\}', comps or ""):
            n[re.search(r'id:\\?"([^"\\]+)', entry).group(1)] += int(re.search(r'count:(\d+)', entry).group(1))
    else:
        n[item] += count
g = json.load(open(sys.argv[1]))
for e in g.get("entities", []):
    st = e.get("item") or {}
    if st:
        add(st.get("item"), st.get("count", 1), st.get("components"))
inv = json.load(open(sys.argv[2]))
def walk(x):
    if isinstance(x, dict):
        if "item" in x and isinstance(x["item"], str) and "count" in x:
            add(x["item"], x["count"], x.get("components"))
            return
        for v in x.values():
            walk(v)
    elif isinstance(x, list):
        for v in x:
            walk(v)
walk({k: v for k, v in inv.items() if k not in ("counts", "held")})
for k in sorted(n):
    print(k, n[k])
PY
}
# The ground's item stacks within 32 blocks as sorted `<item>x<count>` words.
ground_stacks(){ c entities 32 item | python3 -c '
import json, sys
print(" ".join(sorted("%sx%s" % (e["item"]["item"], e["item"]["count"]) for e in json.load(sys.stdin).get("entities", []) if e.get("item"))))'; }
# Right-click with the held item, then step 8 blocks east at once, before the spill's 10-tick pickup delay ends.
use_away(){ c use-item >/dev/null; w 2; cmd "tp @s ~8 ~ ~"; w 5; } # the wait: the use packet reaches the server before the tp
hover_slot(){ # SLOT_WIDGET [shift]: hover a slot of the open screen (moving there from off the slot)
  read -r gx gy sx sy <<< "$(c ui | python3 -c '
import json, sys
d = json.load(sys.stdin); W, H = d["gui_size"]
s = next(x for x in d["widgets"] if x.get("id") == sys.argv[1])
print(int(W / 2), int(H - 4), int(s["bounds"][0] + 8), int(s["bounds"][1] + 8))' "$1")"
  c drag-at "$gx" "$gy" "$sx" "$sy" >/dev/null; w 20
}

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
  c options-set lang en_us >/dev/null; c options-set tutorialStep none >/dev/null
}
shutdown(){
  [ -n "$GAME_PID" ] || return 0
  c quit >/dev/null 2>&1
  for _ in $(seq 1 60); do pgrep -f -- "--control-socket $SOCK" >/dev/null || break; sleep 1; done
  pkill -f -- "--control-socket $SOCK" 2>/dev/null
  wait "$GAME_PID" 2>/dev/null; GAME_PID=
}
# The game logs no mod names; the content it prepared for this launch lists the mods it turned on.
enabled_mods(){ local d; d=$(sed -n 's/^Sunrise: content from [0-9]* mod(s) in //p' "$GAMELOG" | tail -1); cat "$d/sunrise-enabled-mods.json" 2>/dev/null; }
CLIENT_PIDS=""; SERVER_PID=""
stop_multiplayer(){
  local p
  for s in "$SOCK" "$SOCK2"; do "$CTL" --socket "$s" --timeout 20 quit >/dev/null 2>&1; done
  sleep 3
  for s in "$SOCK" "$SOCK2"; do pkill -f -- "--control-socket $s" 2>/dev/null; done
  if [ -n "$SERVER_PID" ]; then
    { echo stop >&7; } 2>/dev/null; exec 7>&-
    for _ in $(seq 1 30); do kill -0 "$SERVER_PID" 2>/dev/null || break; sleep 1; done
    kill "$SERVER_PID" 2>/dev/null
  fi
  for p in $CLIENT_PIDS $SERVER_PID; do wait "$p" 2>/dev/null; done
  pkill -f -- "--dedicated --port $PORT" 2>/dev/null
  CLIENT_PIDS=""; SERVER_PID=""
}
cleanup(){ shutdown; stop_multiplayer; cp "$SAVED_CONFIG" "$CONFIG"; cp "$SAVED_MODS" "$MODS_TXT"; rm -f "$SAVED_CONFIG" "$SAVED_MODS"; }
trap cleanup EXIT
set_config(){ # key value ...: the defaults with these lines replaced or added ([general] keys only, before [balance])
  local text k v
  text=$(printf '[general]\ncraftingOnly = false\nendStone = true\nendestGriefing = false\nfractured = false\nflashyAnimations = true\n[materials]\ncopper = true\n[balance]\ncostModifier = 0\ncostMultiplier = 0\n')
  while [ $# -ge 2 ]; do
    k=$1; v=$2; shift 2
    if echo "$text" | grep -qE "^$k *="; then text=$(echo "$text" | sed -E "s|^$k *=.*|$k = $v|")
    else text=$(echo "$text" | sed -E "s|^\[general\]$|[general]\n$k = $v|"); fi
  done
  mkdir -p "$(dirname "$CONFIG")"; echo "$text" > "$CONFIG"
}
jei(){ # true|false: JEI switched on or off for the next launch
  grep -v '^mod\.jei:' "$SAVED_MODS" > "$MODS_TXT"; echo "mod.jei:$1" >> "$MODS_TXT"
}
on(){ case " $PHASES " in *" $1 "*) return 0;; esac; return 1; }

c --timeout 5 hello >/dev/null 2>&1 && { echo "FAIL something already answers on $SOCK"; exit 1; }
echo "== Avaritia round 2 in game: commit $COMMIT, $(date -u +%Y-%m-%dT%H:%MZ), world $WORLD in $GAME_DIR, phases $PHASES"
rm -rf "${GAME_DIR:?}/saves/${WORLD:?}"

# ======================================================================================================== phase 1
phase1(){
echo "== phase 1: default config (endestGriefing = false so the void leaves the test site alone)"
set_config; jei false
launch
cmd "forceload add -32 -32 96 96"; c tp 10 101 10 >/dev/null; w 60
cmd "fill -10 99 -10 90 99 90 minecraft:stone"; cmd "fill -10 100 -10 90 110 90 minecraft:air"; w 10
check "the launch's enabled mods list Avaritia (sunrise-enabled-mods.json)" "$(enabled_mods)" '"avaritia":"both"'
# Was: nocheck "JEI is off by default". Avaritia now requires JEI (sunrise-mod.toml), and a required built-in loads
# even over the mod.jei:false this phase writes (loading.rs select_active_builtins).
check "JEI loads with Avaritia, over mod.jei:false (a required dependency; sunrise-enabled-mods.json)" "$(enabled_mods)" '"jei":"both"'
nocheck "no missing textures for avaritia: at load" "$(grep "missing texture for avaritia:" "$GAMELOG")" "avaritia:"

echo "== Matter Cluster: names by total"
for t in "100 Matter Cluster" "16384 Critical Matter Cluster" "20000 Super-Critical Matter Cluster"; do
  n=${t%% *}; want=${t#* }; cmd "clear @s"
  got=$(txt "give @s avaritia:matter_cluster[custom_data={clusteritems:{items:[{item:{id:\"minecraft:stone\"},count:$n}],total:$n}}]" | sed -n 's/.*\[\(.*\)\].*/\1/p')
  same "total $n is named $want" "$got" "$want"
done
cmd "clear @s"
same "an untagged cluster is named Matter Cluster" "$(txt "give @s avaritia:matter_cluster" | sed -n 's/.*\[\(.*\)\].*/\1/p')" "Matter Cluster"

echo "== Matter Cluster: right-click spills the contents in normal stacks (every item counted before and after)"
cmd "gamemode survival"; cmd "clear @s"; cmd "kill @e[type=item]"; tpp 10.5 100 10.5 0 60; w 5
MIX='{clusteritems:{items:[{item:{id:"minecraft:stone"},count:1000},{item:{id:"minecraft:ender_pearl"},count:20},{item:{id:"minecraft:diamond_sword"},count:2},{item:{id:"minecraft:diamond"},count:70}],total:1092}}'
hand "avaritia:matter_cluster[custom_data=$MIX]"
before=$(all_items | tr '\n' ' ')
same "before: the cluster's contents (inventory + ground)" "$before" "minecraft:diamond 70 minecraft:diamond_sword 2 minecraft:ender_pearl 20 minecraft:stone 1000 "
use_away
same "the used cluster is gone from the hand" "$(held)" "- "
st=$(ground_stacks)
same "the ground holds stacks within each item's limit" "$(python3 -c '
import sys
from collections import Counter
c = Counter(w.rsplit("x", 1)[0] for w in sys.argv[1].split())
big = [w for w in sys.argv[1].split() if int(w.rsplit("x", 1)[1]) > {"minecraft:ender_pearl": 16, "minecraft:diamond_sword": 1}.get(w.rsplit("x", 1)[0], 64)]
print(dict(sorted(c.items())), big)' "$st")" "{'minecraft:diamond': 2, 'minecraft:diamond_sword': 2, 'minecraft:ender_pearl': 2, 'minecraft:stone': 16} []"
same "after the spill: the same totals, nothing duplicated" "$(all_items | tr '\n' ' ')" "$before"
tpp 10.5 100 10.5 0 60; c collect 8 >/dev/null; w 40
same "picked up again: the same totals" "$(all_items | tr '\n' ' ')" "$before"
inv_stone=$(c inventory | python3 -c 'import json, sys; print(json.load(sys.stdin).get("counts", {}).get("minecraft:stone", 0))')
same "  (the 1000 stone are in the inventory)" "$inv_stone" 1000
cmd "clear @s"; cmd "kill @e[type=item]"; w 5

echo "== Matter Cluster: offhand, creative, empty, super-critical"
cmd 'item replace entity @s weapon.offhand with avaritia:matter_cluster[custom_data={clusteritems:{items:[{item:{id:"minecraft:dirt"},count:130}],total:130}}]'; w 3
tpp 10.5 100 10.5 0 60; c select 1 >/dev/null; use_away
same "offhand spill: 64 + 64 + 2 dirt on the ground" "$(ground_stacks)" "minecraft:dirtx2 minecraft:dirtx64 minecraft:dirtx64"
same "offhand is empty" "$(offhand)" "-"
cmd "kill @e[type=item]"; cmd "clear @s"; cmd "gamemode creative"; tpp 10.5 100 10.5 0 60
hand 'avaritia:matter_cluster[custom_data={clusteritems:{items:[{item:{id:"minecraft:dirt"},count:10}],total:10}}]'
use_away
same "creative: the cluster spills too" "$(ground_stacks)" "minecraft:dirtx10"
check "creative: the hand is emptied (no free copy)" "$(c inventory | python3 -c 'import json, sys; print(json.load(sys.stdin).get("counts", {}))')" "^{}$"
cmd "kill @e[type=item]"; cmd "gamemode survival"
tpp 10.5 100 10.5 0 60; hand avaritia:matter_cluster
use_away
same "an untagged cluster spills nothing" "$(ground_stacks)" ""
hand 'avaritia:matter_cluster[custom_data={clusteritems:{items:[{item:{id:"minecraft:stone"},count:20000}],total:20000}}]'
c use-item >/dev/null; w 10
same "super-critical: nothing spilled" "$(ground_stacks)" ""
check "super-critical: still in the hand" "$(held)" "total:20000"
cmd "clear @s"

echo "== Matter Cluster: tooltip (plain and with shift) and the fill icon (screenshots)"
cmd "gamemode creative"; c options-set chatVisibility 2 >/dev/null
cmd 'item replace entity @s hotbar.0 with avaritia:matter_cluster[custom_data={clusteritems:{items:[{item:{id:"minecraft:diamond"},count:300},{item:{id:"avaritia:infinity_ingot"},count:4},{item:{id:"nosuchmod:gone"},count:6}],total:310}}]'
cmd 'item replace entity @s hotbar.1 with avaritia:matter_cluster[custom_data={clusteritems:{items:[{item:{id:"minecraft:stone"},count:4096}],total:4096}}]'
cmd 'item replace entity @s hotbar.2 with avaritia:matter_cluster[custom_data={clusteritems:{items:[{item:{id:"minecraft:stone"},count:12000}],total:12000}}]'
cmd 'item replace entity @s hotbar.3 with avaritia:matter_cluster[custom_data={clusteritems:{items:[{item:{id:"minecraft:stone"},count:16384}],total:16384}}]'
cmd 'item replace entity @s hotbar.4 with avaritia:matter_cluster[custom_data={clusteritems:{items:[{item:{id:"minecraft:stone"},count:20000}],total:20000}}]'
cmd "item replace entity @s hotbar.5 with avaritia:matter_cluster"; w 5
c open-inventory >/dev/null; w 10
hover_slot slot-0; shot cluster-tooltip
c key shift down >/dev/null; w 10; shot cluster-tooltip-shift; c key shift up >/dev/null
hover_slot slot-4; shot cluster-tooltip-supercritical
c close >/dev/null; w 5; c select 1 >/dev/null; w 10; shot cluster-in-hand
cmd 'summon item ~ ~1 ~2 {Item:{id:"avaritia:matter_cluster",count:1,components:{"minecraft:custom_data":{clusteritems:{items:[{item:{id:"minecraft:stone"},count:16384}],total:16384}}}},PickupDelay:32767}'
cmd 'summon item ~1 ~1 ~2 {Item:{id:"avaritia:matter_cluster",count:1,components:{"minecraft:custom_data":{clusteritems:{items:[{item:{id:"minecraft:stone"},count:100}],total:100}}}},PickupDelay:32767}'
tpp 10.5 100 10.5 0 30; w 20; shot cluster-dropped
cmd "kill @e[type=item]"; cmd "clear @s"; c options-set chatVisibility 0 >/dev/null

echo "== Neutronium Compressor shift-click routes (iron in progress, so other materials wait in the input)"
K="20 100 2"
cmd "setblock $K avaritia:neutronium_compressor"; w 2
cmd "gamemode survival"; cmd "clear @s"
cmd "item replace entity @s hotbar.0 with minecraft:iron_block 64"
cmd "item replace entity @s hotbar.1 with minecraft:dirt 10"
cmd "item replace entity @s hotbar.2 with minecraft:gold_block 64"
cmd "item replace entity @s inventory.0 with minecraft:cobblestone 5"
cmd "item replace entity @s inventory.1 with minecraft:gold_block 40"
cmd "item replace entity @s inventory.2 with minecraft:iron_block 30"; w 3
comp_slots(){ c menu | python3 -c '
import json, sys
d = json.load(sys.stdin)
print(" ".join("%s:%s:%s" % (s["slot"], s["stack"]["item"].split(":")[1], s["stack"]["count"]) for s in d.get("slots", []) if s.get("stack") and s["slot"] >= 100000))'; }
inv_line(){ c inventory | python3 -c '
import json, sys
d = json.load(sys.stdin)
out = ["%s:%s:%s" % (s["slot"], s["item"].split(":")[1], s["count"]) for k in ("hotbar", "main") for s in d.get(k, []) if s.get("item")]
print(" ".join(sorted(out, key=lambda x: int(x.split(":")[0]))))'; }
open_at 20 100 2
MENU_IN=100000   # the machine's slots in sunrise-ctl's menu numbering: input 100000, output 100001
c click-slot 0 shift >/dev/null; w 4
k=$(txt "data get block $K")
check "hotbar iron blocks (a recipe input) go into the compressor (Progress 64)" "$k" "Progress: 64"
check "  processing the Iron Singularity" "$k" 'Processing: "avaritia:iron_singularity"'
c click-slot 10 shift >/dev/null; w 4
same "main-inventory gold (another recipe) goes to the input and waits there" "$(comp_slots)" "$MENU_IN:gold_block:40"
c click-slot 2 shift >/dev/null; w 4
same "hotbar gold tops the input up to 64" "$(comp_slots)" "$MENU_IN:gold_block:64"
same "  the other 40 stay in the hotbar" "$(inv_line)" "1:dirt:10 2:gold_block:40 9:cobblestone:5 11:iron_block:30"
c click-slot 11 shift >/dev/null; w 4
same "iron with gold in the input: blocked, stays put" "$(inv_line)" "1:dirt:10 2:gold_block:40 9:cobblestone:5 11:iron_block:30"
c click-slot 1 shift >/dev/null; w 4
same "hotbar dirt (no recipe) goes to the main inventory" "$(inv_line)" "2:gold_block:40 9:cobblestone:5 10:dirt:10 11:iron_block:30"
c click-slot 9 shift >/dev/null; w 4
same "main-inventory cobblestone goes to the hotbar" "$(inv_line)" "0:cobblestone:5 2:gold_block:40 10:dirt:10 11:iron_block:30"
c close >/dev/null; w 3
cmd "item replace block $K container.1 with avaritia:iron_singularity 2"; w 3
open_at 20 100 2
c click-slot "$((MENU_IN + 1))" shift >/dev/null; w 4
same "output shift-clicked: to the hotbar's right end first (backwards)" "$(inv_line)" "0:cobblestone:5 2:gold_block:40 8:iron_singularity:2 10:dirt:10 11:iron_block:30"
c click-slot "$MENU_IN" shift >/dev/null; w 4
same "input shift-clicked: tops up the hotbar's gold, the rest to the main inventory's first empty slot (mergeItemStack)" "$(inv_line)" "0:cobblestone:5 2:gold_block:64 8:iron_singularity:2 9:gold_block:40 10:dirt:10 11:iron_block:30"
same "the menu's input and output are empty" "$(comp_slots)" ""
c close >/dev/null; w 3; cmd "clear @s"

echo "== Cluster Opener broken with a cluster in it and its output full: both drop as clusters, totals kept"
O="24 100 2"
cmd "setblock $O avaritia:cluster_opener"; w 2
cmd "data merge block $O {Items:[{Slot:0b,id:\"avaritia:matter_cluster\",count:1,components:{\"minecraft:custom_data\":{clusteritems:{items:[{item:{id:\"minecraft:stone\"},count:100},{item:{id:\"minecraft:diamond\"},count:7}],total:107}}}}]}"; w 10
o=$(txt "data get block $O")
check "the opener moved one stack (64 stone) to its output" "$o" 'count: 64, Slot: 1b, id: "minecraft:stone"'
check "the cluster in it holds 43" "$o" "total: 43"
cmd "kill @e[type=item]"; hand minecraft:diamond_pickaxe
tpp 24.5 100 4.5 180 30; c look-at block 24 100 2 >/dev/null; w 3
b=$(c break 24 100 2); w 30
check "the opener breaks" "$b" '"block":"minecraft:air"'
n_of(){ # ITEM: its count on the ground within 32 blocks plus in the inventory (a cluster's contents not counted)
  echo $(( $(c entities 32 item | python3 -c 'import json, sys; print(sum(e["item"]["count"] for e in json.load(sys.stdin)["entities"] if e.get("item", {}).get("item") == sys.argv[1]))' "$1") \
    + $(c inventory | python3 -c 'import json, sys; print(json.load(sys.stdin)["counts"].get(sys.argv[1], 0))' "$1") ))
}
same "the drops (ground + picked up): the opener, two clusters, no loose stone or diamond" "$(n_of avaritia:cluster_opener) $(n_of avaritia:matter_cluster) $(n_of minecraft:stone) $(n_of minecraft:diamond)" "1 2 0 0"
same "the clusters hold 100 stone and 7 diamonds" "$(all_items | grep -v pickaxe | tr '\n' ' ')" "avaritia:cluster_opener 1 minecraft:diamond 7 minecraft:stone 100 "
c collect 8 >/dev/null; w 40
cmd "kill @e[type=item]"
SLOTS=$(c inventory | python3 -c '
import json, sys
d = json.load(sys.stdin)
for k in ("hotbar", "main", "inventory"):
    for s in d.get(k, []) or []:
        if s.get("item") == "avaritia:matter_cluster":
            print(s["slot"])')
for s in $SLOTS; do
  if [ "$s" -lt 9 ]; then c select $((s + 1)) >/dev/null; else cmd "item replace entity @s weapon.mainhand from entity @s inventory.$((s - 9))"; cmd "item replace entity @s inventory.$((s - 9)) with minecraft:air"; w 3; fi
  use_away
done
same "reopened: 100 stone and 7 diamonds on the ground (two stacks of stone + one)" "$(ground_stacks)" "minecraft:diamondx7 minecraft:stonex36 minecraft:stonex64"
cmd "kill @e[type=item]"; cmd "clear @s"

echo "== Sword of the Cosmos: death messages (a named tamed wolf's death is told to its owner)"
cmd "gamemode survival"; cmd "difficulty easy"; cmd "gamerule show_death_messages true"; cmd "effect give @s resistance 600 4 true"
cmd "fill 30 100 10 40 104 20 minecraft:air"
tpp 35.5 100 15.5 0 0
hand avaritia:infinity_sword
UUID=$(txt "data get entity @s UUID" | grep -o '\[I;[^]]*\]')
msgs=""
seq0=$(last_seq)
for i in $(seq 1 25); do
  cmd "summon wolf 35.5 100 17.5 {NoAI:1b,Owner:$UUID,Tame:1b,CustomName:\"Rex$i\",PersistenceRequired:1b}"; w 3
  id=$(c entities 6 wolf | python3 -c 'import json, sys; print(next((e["id"] for e in json.load(sys.stdin)["entities"] if e["health"] > 0), ""))')
  for _ in 1 2 3; do
    c look-at entity "$id" >/dev/null; c attack | grep -q '"alive":false' && break; w 15
  done
  w 10; cmd "kill @e[type=wolf]"; w 3
done
msgs=$(chat_since "$seq0" Rex)
echo "$msgs" | sed 's/^/  chat: /' | head -30
for v in "was obliterated by" "was sliced to ribbons by" "was excised from existence by" "was overkilled by" "was annihilated by"; do
  check "a wolf's death reads \"$v\"" "$msgs" "$v"
done
nocheck "no plain melee death message" "$msgs" "was slain by"
c options-set chatVisibility 2 >/dev/null
c open-inventory >/dev/null; w 10; hover_slot slot-0; shot sword-tooltip; w 7; shot sword-tooltip-later; c close >/dev/null
cmd "difficulty peaceful"; cmd "effect clear @s"; c options-set chatVisibility 0 >/dev/null; cmd "clear @s"

echo "== Breastplate: clears harmful effects, keeps beneficial ones"
cmd "item replace entity @s armor.chest with avaritia:infinity_chest"; w 3
cmd "effect give @s poison 60 0"; cmd "effect give @s wither 60 0"; cmd "effect give @s slowness 60 0"; cmd "effect give @s speed 60 0"; cmd "effect give @s regeneration 60 0"; w 5
e=$(effects)
nocheck "poison removed" "$e" "poison"
nocheck "wither removed" "$e" "wither"
nocheck "slowness removed" "$e" "slowness"
check "speed kept" "$e" "speed"
check "regeneration kept" "$e" "regeneration"
cmd "item replace entity @s armor.chest with minecraft:air"; w 3
cmd "effect give @s poison 60 0"; w 5
check "without it, poison stays" "$(effects)" "poison"
cmd "effect clear @s"

echo "== Gaping Void: the fullscreen fade (screenshots at birth, growing, peak, turned away, collapse; a thrown Endest Pearl on a wall)"
cmd "gamemode creative"; cmd "kill @e[type=item]"; cmd "clear @s"; c options-set chatVisibility 2 >/dev/null
cmd "fill 40 100 40 60 110 60 minecraft:air"; cmd "fill 44 100 56 56 108 56 minecraft:stone"
tpp 50.5 100 52.5 0 -5; hand avaritia:endest_pearl 4; w 10
shot void-before
c use-item >/dev/null
for i in 1 2 3 4 5 6; do w 1; shot "void-birth-$i"; done
check "a Gaping Void formed" "$(count '@e[type=avaritia:gaping_void]')" "^1$"
w 50; shot void-growing
w 45; shot void-peak
c turn 180 0 >/dev/null; w 3; shot void-peak-turned-away; c turn 180 0 >/dev/null
w 70
for i in 1 2 3 4 5 6 7 8; do w 2; shot "void-collapse-$i"; done
w 30; shot void-after
same "the void is gone" "$(count '@e[type=avaritia:gaping_void]')" 0
c options-set chatVisibility 0 >/dev/null; cmd "clear @s"

echo "== Singularity tint (tests/results/PARITY-evidence-tint.md's check), flashyAnimations = true"
tint_shots(){ # SUFFIX
  cmd "kill @e[type=item]"; cmd "clear @s"; cmd "gamemode survival"; cmd "time set day"
  local i=0 s
  for s in iron gold lapis redstone quartz copper tin lead silver; do cmd "item replace entity @s hotbar.$i with avaritia:${s}_singularity"; i=$((i+1)); done
  i=0; for s in nickel enderium clay; do cmd "item replace entity @s inventory.$i with avaritia:${s}_singularity"; i=$((i+1)); done
  cmd "item replace entity @s inventory.3 with avaritia:infinity_catalyst"
  c options-set chatVisibility 2 >/dev/null; tpp 10.5 100 10.5 0 20
  w 10; c open-inventory >/dev/null; w 20; shot "singularities-slots$1"; c close >/dev/null; w 5
  c select 4 >/dev/null; w 20; shot "singularity-in-hand$1"
  cmd "summon item ~ ~1 ~3 {Item:{id:\"avaritia:lapis_singularity\",count:1},PickupDelay:32767}"
  w 20; shot "singularity-dropped$1"
  cmd "kill @e[type=item]"; cmd "clear @s"; c options-set chatVisibility 0 >/dev/null
}
tint_shots ""

echo "== Fractured Ores off (default): the World Breaker on Ancient Debris drops Ancient Debris"
fractured_mine(){ # the drops of one ancient debris mined with the World Breaker in survival
  cmd "gamemode creative"; cmd "kill @e[type=item]"; cmd "clear @s"
  # A barrier floor: the World Breaker mines instantly (getDigSpeed 9999, x5 dry), so while the break is held the
  # client goes on into the blocks behind the debris; barriers are unbreakable and outside the bedrock breaker's tag.
  cmd "fill 60 100 10 66 104 16 minecraft:air"; cmd "fill 60 99 10 66 99 16 minecraft:barrier"; cmd "setblock 63 100 13 minecraft:ancient_debris"; w 3
  cmd "gamemode survival"; tpp 63.5 100 15.5 180 30
  hand avaritia:infinity_pickaxe
  c look-at block 63 100 13 >/dev/null; w 3
  c break 63 100 13 >/dev/null; w 20
  all_items | grep -v 'avaritia:infinity_pickaxe' | tr '\n' ' '
}
same "drops one Ancient Debris" "$(fractured_mine)" "minecraft:ancient_debris 1 "
furnace(){ # ITEM_WITH_COMPONENTS: smelt it in a furnace (sprinted) and print the output slot
  cmd "setblock 60 100 20 minecraft:air"; cmd "setblock 60 100 20 minecraft:furnace"; w 2
  cmd "item replace block 60 100 20 container.0 with $1"
  cmd "item replace block 60 100 20 container.1 with minecraft:coal 4"; w 2
  local before; before=$(grep -c "Sprint completed" "$GAMELOG")
  cmd "tick sprint 260"
  for _ in $(seq 1 120); do [ "$(grep -c "Sprint completed" "$GAMELOG")" -gt "$before" ] && break; sleep 1; done
  w 5
  txt "data get block 60 100 20 Items" | grep -o 'Slot: 2b, id: "[^"]*"\|id: "[^"]*", count: [0-9]*, Slot: 2b\|count: [0-9]*, Slot: 2b, id: "[^"]*"' || echo none
}
same "fractured = false: a fractured iron ore does not smelt (its recipes are off)" "$(furnace 'avaritia:fractured_ore[custom_data={ore:"minecraft:iron_ore"}]')" none
cmd "kill @e[type=item]"; cmd "clear @s"

c save >/dev/null; w 10
shutdown
}

# ======================================================================================================== phase 2
phase2(){
echo "== phase 2: relaunched with skeletonTypes = [\"minecraft:stray\"], fractured = true, flashyAnimations = false"
set_config fractured true flashyAnimations false 'skeletonTypes' '["minecraft:stray"]'
jei false
launch
cmd "forceload add -32 -32 96 96"; c tp 10 101 10 >/dev/null; w 60
[ "$(c block 0 99 0 | grep -c stone)" = 1 ] || { cmd "fill -10 99 -10 90 99 90 minecraft:stone"; cmd "fill -10 100 -10 90 110 90 minecraft:air"; w 10; }

echo "== Skullfire Sword with skeletonTypes = [\"minecraft:stray\"]"
skull_kill(){ # MOB: kill it with the Skullfire Sword, echo the wither skulls picked up
  cmd "kill @e[type=item]"; cmd "clear @s"; cmd "gamemode survival"; cmd "difficulty easy"; cmd "effect give @s resistance 600 4 true"
  cmd "fill 76 100 16 86 104 26 minecraft:air"; tpp 80.5 100 20.5 0 0
  hand avaritia:skull_sword
  cmd "summon $1 80.5 100 23.5 {NoAI:1b,PersistenceRequired:1b,equipment:{head:{id:\"minecraft:leather_helmet\",count:1}}}"; w 5
  local id; id=$(c entities 8 "${1#minecraft:}" | python3 -c 'import json, sys; print(next((e["id"] for e in json.load(sys.stdin)["entities"] if e["health"] > 0), ""))')
  c hunt "$id" >/dev/null; w 20
  c inventory | python3 -c 'import json, sys; print(json.load(sys.stdin).get("counts", {}).get("minecraft:wither_skeleton_skull", 0))'
}
same "a stray killed with it drops a wither skull" "$(skull_kill minecraft:stray)" 1
same "a skeleton (no longer listed) drops none" "$(skull_kill minecraft:skeleton)" 0
cmd "difficulty peaceful"; cmd "effect clear @s"; cmd "clear @s"

echo "== Fractured Ores on"
same "the World Breaker on Ancient Debris drops 5 Fractured Ores" "$(fractured_mine)" "avaritia:fractured_ore 5 "
# The drop lands 1.9 blocks from the player, outside the pickup reach, so read it from the ground and the inventory
# fractured_mine's all_items saved.
check "  carrying custom_data {ore: \"minecraft:ancient_debris\"}" "$(python3 - "$GAME_DIR/r2-ground.json" "$GAME_DIR/r2-inv.json" <<'PY'
import json, sys
found = []
def walk(x):
    if isinstance(x, dict):
        if x.get("item") == "avaritia:fractured_ore":
            found.append(x.get("components"))
        for v in x.values():
            walk(v)
    elif isinstance(x, list):
        for v in x:
            walk(v)
for f in sys.argv[1:]:
    walk(json.load(open(f)))
print(str(found).replace("\\\\", ""))
PY
)" 'ore:"minecraft:ancient_debris"'
cmd "clear @s"
same "give: Fractured Ancient Debris" "$(txt 'give @s avaritia:fractured_ore[custom_data={ore:"minecraft:ancient_debris"}]' | sed -n 's/.*\[\(.*\)\].*/\1/p')" "Fractured Ancient Debris"
same "give: Fractured Iron Ore" "$(txt 'give @s avaritia:fractured_ore[custom_data={ore:"minecraft:iron_ore"}]' | sed -n 's/.*\[\(.*\)\].*/\1/p')" "Fractured Iron Ore"
same "give without an ore: Unknown Fractured Ore" "$(txt 'give @s avaritia:fractured_ore' | sed -n 's/.*\[\(.*\)\].*/\1/p')" "Unknown Fractured Ore"
check "Fractured Ancient Debris smelts to netherite scrap" "$(furnace 'avaritia:fractured_ore[custom_data={ore:"minecraft:ancient_debris"}]')" "minecraft:netherite_scrap"
check "Fractured Iron Ore smelts to an iron ingot" "$(furnace 'avaritia:fractured_ore[custom_data={ore:"minecraft:iron_ore"}]')" "minecraft:iron_ingot"
same "an unknown Fractured Ore does not smelt" "$(furnace avaritia:fractured_ore)" none
c options-set chatVisibility 2 >/dev/null; cmd "clear @s"; cmd "gamemode creative"
cmd 'item replace entity @s hotbar.0 with avaritia:fractured_ore[custom_data={ore:"minecraft:ancient_debris"}]'
cmd 'item replace entity @s hotbar.1 with avaritia:fractured_ore[custom_data={ore:"minecraft:iron_ore"}]'
cmd 'item replace entity @s hotbar.2 with avaritia:fractured_ore'; w 5
c open-inventory >/dev/null; w 10; hover_slot slot-0; shot fractured-ores; c close >/dev/null; w 3
cmd "clear @s"; c options-set chatVisibility 0 >/dev/null

echo "== Singularity tint, flashyAnimations = false"
tint_shots "-noflashy"
c save >/dev/null; w 10
shutdown
}

# ======================================================================================================== phase 3
phase3(){
echo "== phase 3: relaunched with JEI switched on (sunrise-mods.txt mod.jei:true), default config"
set_config; jei true
launch
cmd "forceload add -32 -32 96 96"; c tp 10 101 10 >/dev/null; w 60
[ "$(c block 0 99 0 | grep -c stone)" = 1 ] || { cmd "fill -10 99 -10 90 99 90 minecraft:stone"; cmd "fill -10 100 -10 90 110 90 minecraft:air"; w 10; }
check "the launch turned JEI on (sunrise-enabled-mods.json of the prepared content)" "$(enabled_mods)" '"jei":"both"'
cmd "gamemode creative"; cmd "clear @s"; c options-set chatVisibility 2 >/dev/null
lookup(){ # ITEM KEY NAME: hover the item in hotbar slot 1 of the open inventory, press KEY (r or u), screenshot
  cmd "item replace entity @s hotbar.0 with $1"; w 3
  c open-inventory >/dev/null; w 10; hover_slot slot-0
  c key "$2" tap >/dev/null; w 20
  local title; title=$(c screen | python3 -c 'import json, sys; d = json.load(sys.stdin); print(d.get("screen") or d.get("title") or d.get("kind") or "")')
  shot "jei-$3"; same "$2 on $1 opens JEI's recipe screen" "$title" mod
  c close >/dev/null; w 5; c close >/dev/null; w 3
}
lookup avaritia:infinity_catalyst r catalyst-r
lookup avaritia:infinity_sword r sword-r
lookup avaritia:iron_singularity r iron-singularity-r
lookup avaritia:dire_crafting u dire-table-u
lookup avaritia:neutronium_compressor u compressor-u
lookup minecraft:iron_block u iron-block-u
lookup avaritia:neutronium_ingot u neutronium-ingot-u
echo "== JEI click areas: the Dire Crafting Table's arrow (171-194 x 85-102) and the compressor's (79-102 x 34-51)"
click_area(){ # X Y Z IMAGE_W IMAGE_H AX AY NAME
  cmd "setblock $1 $2 $3 minecraft:air"
  open_at "$1" "$2" "$3"
  read -r gw gh <<< "$(c ui | python3 -c 'import json, sys; print(*(int(v) for v in json.load(sys.stdin)["gui_size"]))')"
  c click-at "$(( (gw - $4) / 2 + $6 ))" "$(( (gh - $5) / 2 + $7 ))" >/dev/null; w 20
  shot "jei-$8"; echo "  screen after the click: $(c screen | python3 -c 'import json, sys; d = json.load(sys.stdin); print(d.get("screen") or d.get("title") or "")')"
  c close >/dev/null; w 5; c close >/dev/null; w 3
}
cmd "setblock 30 100 30 avaritia:dire_crafting"; w 3
open_at 30 100 30; read -r gw gh <<< "$(c ui | python3 -c 'import json, sys; print(*(int(v) for v in json.load(sys.stdin)["gui_size"]))')"
c click-at "$(( (gw - 238) / 2 + 182 ))" "$(( (gh - 256) / 2 + 93 ))" >/dev/null; w 20
shot jei-dire-click; echo "  screen after the Dire table's arrow: $(c screen | head -c 300)"
c close >/dev/null; w 5; c close >/dev/null; w 3
cmd "setblock 34 100 30 avaritia:neutronium_compressor"; w 3
open_at 34 100 30; read -r gw gh <<< "$(c ui | python3 -c 'import json, sys; print(*(int(v) for v in json.load(sys.stdin)["gui_size"]))')"
c click-at "$(( (gw - 176) / 2 + 90 ))" "$(( (gh - 166) / 2 + 42 ))" >/dev/null; w 20
shot jei-compressor-click; echo "  screen after the compressor's arrow: $(c screen | head -c 300)"
c close >/dev/null; w 5; c close >/dev/null; w 3
c options-set chatVisibility 0 >/dev/null
c save >/dev/null; w 10
shutdown
jei false
}

# ======================================================================================================== phase 4
# The offline-mode UUID of a player NAME (UUID.nameUUIDFromBytes("OfflinePlayer:" + NAME)), dashed.
offline_uuid(){ python3 -c '
import hashlib, sys, uuid
h = bytearray(hashlib.md5(("OfflinePlayer:" + sys.argv[1]).encode()).digest())
h[6] = h[6] & 0x0f | 0x30; h[8] = h[8] & 0x3f | 0x80
print(uuid.UUID(bytes=bytes(h)))' "$1"; }
OP=R2Op; GUEST=R2Guest
c1(){ c "$@"; }                       # the op's client
cg(){ c2 "$@"; }                      # the guest's client
gsay(){ c2 command "$*"; }
gtxt(){ c2 command "$*" | python3 -c 'import json, sys; print("\n".join(json.load(sys.stdin).get("chat", [])))'; }
ghealth(){ c2 state | python3 -c 'import json, sys; print(json.load(sys.stdin)["player"]["health"])'; }
start_client(){ # SOCKET NAME
  mkdir -p "$GAME_DIR/players/$2"
  "$APP/sunrise-client" --resources "$RESOURCES" --control "${WINDOW_ARGS[@]}" --control-socket "$1" --game-dir "$GAME_DIR" \
    --player-dir "$GAME_DIR/players/$2" --name "$2" --server "127.0.0.1:$PORT" --render-distance 4 --width 960 --height 540 \
    > "$GAME_DIR/../$(basename "$GAME_DIR")-$2.log" 2>&1 &
  CLIENT_PIDS="$CLIENT_PIDS $!"
  for _ in $(seq 1 150); do "$CTL" --socket "$1" hello >/dev/null 2>&1 && break; sleep 2; done
  "$CTL" --socket "$1" --timeout 240 wait-ready >/dev/null && "$CTL" --socket "$1" options-set tutorialStep none >/dev/null
}
phase4(){
echo "== phase 4: a dedicated server (the dev app's sunrise-client --dedicated) with an op ($OP) and a non-op ($GUEST) client"
APP=$SERVER_DIR/app
jei false # JEI is required by Avaritia, so the server and both clients load it whatever mod.jei says
# start afresh (phase 3's world is not needed here)
rm -rf "${GAME_DIR:?}/saves/${WORLD:?}"
launch; shutdown # cargo sunrise-mod run makes target/sunrise-mod/run/app from this commit
rm -rf "${SERVER_DIR:?}"; mkdir -p "$SERVER_DIR/config"
cp -a target/sunrise-mod/run/app "$APP"
( cd "$SERVER_DIR" && "$APP/sunrise-client" --dedicated --resources "$RESOURCES" --initSettings >/dev/null 2>&1 )
[ -f "$SERVER_DIR/server.properties" ] || { skip "phase 4: the dev app made no server.properties (--dedicated --initSettings)"; return; }
sed -i -E -e 's/^eula=.*/eula=true/' "$SERVER_DIR/eula.txt"
sed -i -E -e "s/^server-port=.*/server-port=$PORT/" -e 's/^online-mode=.*/online-mode=false/' -e 's/^white-list=.*/white-list=false/' \
  -e 's/^enforce-secure-profile=.*/enforce-secure-profile=false/' -e 's/^spawn-protection=.*/spawn-protection=16/' \
  -e 's/^level-type=.*/level-type=minecraft\\:flat/' -e 's/^difficulty=.*/difficulty=peaceful/' -e 's/^pause-when-empty-seconds=.*/pause-when-empty-seconds=-1/' \
  -e 's/^view-distance=.*/view-distance=4/' -e 's/^simulation-distance=.*/simulation-distance=4/' -e 's/^allow-flight=.*/allow-flight=true/' \
  -e 's/^level-name=.*/level-name=round2/' "$SERVER_DIR/server.properties"
printf '[{"uuid":"%s","name":"%s","level":4,"bypassesPlayerLimit":false}]\n' "$(offline_uuid "$OP")" "$OP" > "$SERVER_DIR/ops.json"
printf '[general]\nendestGriefing = false\n' > "$SERVER_DIR/config/avaritia.toml"
rm -f "$SERVER_DIR/console.fifo"; mkfifo "$SERVER_DIR/console.fifo"
( cd "$SERVER_DIR" && exec "$APP/sunrise-client" --dedicated --resources "$RESOURCES" --port "$PORT" --nogui < console.fifo > server.out 2>&1 ) &
SERVER_PID=$!
exec 7> "$SERVER_DIR/console.fifo"
for _ in $(seq 1 120); do grep -q 'Done (' "$SERVER_DIR/server.out" 2>/dev/null && break; sleep 2; done
if ! grep -q 'Done (' "$SERVER_DIR/server.out"; then
  skip "phase 4: the dedicated server did not start: $(tail -3 "$SERVER_DIR/server.out" | tr '\n' ' ' | head -c 300)"; return
fi
check "the dedicated server loaded Avaritia" "$(grep -i 'avaritia' "$SERVER_DIR/server.out" | head -3; grep -c 'Compiled native mods cannot' "$SERVER_DIR/server.out")" "avaritia"
echo "  the dedicated server's JEI lines: $(grep -i 'jei' "$SERVER_DIR/server.out" | head -3 | tr '\n' ' ' | head -c 400)"
start_client "$SOCK" "$OP" || { skip "phase 4: the op's client did not join"; return; }
start_client "$SOCK2" "$GUEST" || { skip "phase 4: the guest's client did not join (two clients on one machine)"; return; }
check "both players are on the server" "$(grep -c -e "$OP joined the game" -e "$GUEST joined the game" "$SERVER_DIR/server.out")" 2
for k in "time set day" "gamerule advance_time false" "weather clear" "gamerule spawn_mobs false" "gamerule block_drops true" "gamerule pvp true"; do cmd "$k"; done
cmd "setworldspawn 0 -60 0"; cmd "forceload add -48 -48 48 48"; w 20

echo "== spawn protection (radius 16, ops.json names $OP): the hammer near spawn"
box(){ # X Z: a 5 x 5 x 5 stone box on the ground at (X, -60, Z), its centre's south face open to the player
  cmd "fill $(($1 - 2)) -60 $(($2 - 2)) $(($1 + 2)) -56 $(($2 + 2)) minecraft:stone"
}
stones(){ c blocks $(($1 - 9)) -61 $(($2 - 9)) $(($1 + 9)) -45 $(($2 + 9)) | python3 -c 'import json, sys; print(json.load(sys.stdin)["counts"].get("minecraft:stone", 0))'; }
hammer(){ # CLIENT X Z: that client, in survival with the hammer, mines the box's centre from the south
  local cl=$1 x=$2 z=$3 who; who=$([ "$cl" = c1 ] && echo "$OP" || echo "$GUEST")
  "$cl" select 1 >/dev/null; cmd "gamemode survival $who"; cmd "clear $who"; w 5
  cmd "item replace entity $who weapon.mainhand with avaritia:infinity_pickaxe[custom_data={hammer:1b}]"
  cmd "tp $who $x.5 -60 $((z + 3)).5 180 20"; w 20
  "$cl" look-at block "$x" -58 "$((z + 2))" >/dev/null; "$cl" wait 5 >/dev/null
  "$cl" break "$x" -58 "$((z + 2))" --timeout 15 >/dev/null; w 40
}
box 5 5; box -6 -6; box 40 40; w 10
s0=$(stones 5 5)
hammer cg 5 5
same "non-op inside the radius: the hammer breaks nothing ($s0 stone)" "$(stones 5 5)" "$s0"
s1=$(stones 40 40)
hammer cg 40 40
if [ "$(stones 40 40)" -lt "$((s1 - 50))" ]; then ok "non-op outside the radius: the hammer breaks the box ($s1 -> $(stones 40 40))"; else no "non-op outside: the hammer breaks" "$s1 -> $(stones 40 40)"; fi
s2=$(stones -6 -6)
hammer c1 -6 -6
if [ "$(stones -6 -6)" -lt "$((s2 - 50))" ]; then ok "op inside the radius: the hammer breaks the box ($s2 -> $(stones -6 -6))"; else no "op inside: the hammer breaks" "$s2 -> $(stones -6 -6)"; fi
cmd "kill @e[type=item]"; cmd "clear $OP"; cmd "clear $GUEST"

echo "== the Sword of the Cosmos on another player"
cmd "fill 20 -60 -10 30 -50 0 minecraft:air"
c1 select 1 >/dev/null; w 2; cmd "gamemode survival $OP"; cmd "item replace entity $OP weapon.mainhand with avaritia:infinity_sword"; cmd "effect give $OP resistance 600 4 true"
cmd "tp $OP 25.5 -60 -6.5 0 0"; cmd "tp $GUEST 25.5 -60 -4.5 180 0"; w 20
# The guest's entity id as the op's client knows it: the nearest other player (the list carries no names).
gid(){ c entities 8 player | python3 -c 'import json, sys; es = json.load(sys.stdin)["entities"]; print(min(es, key=lambda e: e["distance"])["id"] if es else "")'; }
# The server's system chat lines since line N of its output that contain WORD.
server_chat(){ tail -n +"$(($1 + 1))" "$SERVER_DIR/server.out" | grep -o "System chat: .*$2.*" | sed 's/^System chat: //'; }
# Whether the op has ADVANCEMENT done, from the server's saved advancements (command replies don't reach a client).
op_has(){ echo save-all >&7; sleep 5; python3 -c '
import json, sys
try: d = json.load(open(sys.argv[1]))
except OSError: d = {}
print(1 if d.get(sys.argv[2], {}).get("done") else 0)' "$SERVER_DIR/round2/players/advancements/$(offline_uuid "$OP").json" "$1"; }
hit_guest(){ c look-at entity "$(gid)" >/dev/null; c attack >/dev/null; w 10; }
cmd "gamemode creative $GUEST"; w 10
s=$(last_seq "$SOCK2")
hit_guest
check "a creative player dies at the first blow" "$(c2 events --since "$s")" '"event":"death"'
same "the attacker gets avaritia:creative_kill" "$(op_has avaritia:creative_kill)" 1
c2 respawn >/dev/null; w 20
cmd "gamemode survival $GUEST"; cmd "clear $GUEST"
for a in head:helm chest:chest legs:pants feet:shoes; do cmd "item replace entity $GUEST armor.${a%%:*} with avaritia:infinity_${a#*:}"; done
cmd "tp $GUEST 25.5 -60 -4.5 180 0"; cmd "effect give $GUEST instant_health 1 5 true"; w 30
cmd "gamerule natural_health_regeneration false"; w 5 # peaceful and the helmet's saturation would heal it back at once
h0=$(ghealth); hit_guest; h1=$(ghealth)
cmd "gamerule natural_health_regeneration true"
same "a player in full Infinity takes 4 from the sword ($h0 -> $h1)" "$(python3 -c "print(round(float('$h0') - float('$h1'), 1))")" 4.0
echo "== the other player's wings (screenshots from the op's client)"
# Pixels of the wings' teal and mint (green over red, at least as much green as blue, some blue): none in the sky,
# the grass or the armour.
wing_pixels(){ python3 -c '
import sys
from PIL import Image
print(sum(1 for r, g, b in Image.open(sys.argv[1]).convert("RGB").getdata() if g > r + 30 and g >= b and b > 90))' "$SHOTS/$1.png"; }
guest_shot(){ # NAME: the op looks at the guest (its back) and takes a screenshot, chat hidden for it
  c options-set chatVisibility 2 >/dev/null; c look-at entity "$(gid)" >/dev/null; w 20; shot "$1"
  c options-set chatVisibility 0 >/dev/null; w 5 # a client with its chat hidden sends no commands
}
cmd "effect clear $GUEST"; cmd "tp $GUEST 25.5 -58 -2.5 0 0"; w 10
c2 key space down >/dev/null; sleep 0.1; c2 key space up >/dev/null; sleep 0.1; c2 key space down >/dev/null; sleep 0.1; c2 key space up >/dev/null; w 10
cmd "tp $GUEST 25.5 -59 -3.5 0 0"; w 20 # the double jump climbs; back down, facing away from the op
check "the guest flies (the chestplate's flight)" "$(c2 state | python3 -c 'import json, sys; print(json.load(sys.stdin)["player"]["flying"])')" True
guest_shot other-player-wings; flying_px=$(wing_pixels other-player-wings)
c2 key space down >/dev/null; sleep 0.1; c2 key space up >/dev/null; sleep 0.1; c2 key space down >/dev/null; sleep 0.1; c2 key space up >/dev/null; w 40
guest_shot other-player-landed; landed_px=$(wing_pixels other-player-landed)
# Both shots hold the same teal of the op's sword in hand and the guest's chestplate (about 2000 pixels at 1200 x 675),
# so the wings are what the flying shot has over the landed one.
if [ "$flying_px" -gt $((landed_px + 10000)) ] && [ "$landed_px" -lt 4000 ]; then ok "another player's wings show while it flies ($flying_px wing pixels) and not after it lands ($landed_px)"
else no "another player's wings show only while it flies" "$flying_px wing pixels flying, $landed_px landed"; fi
echo "== death messages over repeated kills of a player"
for a in head chest legs feet; do cmd "item replace entity $GUEST armor.$a with minecraft:air"; done
cmd "gamemode survival $GUEST"; s=$(wc -l < "$SERVER_DIR/server.out")
for _ in $(seq 1 20); do
  cmd "tp $GUEST 25.5 -60 -4.5 180 0"; w 10; hit_guest; c2 respawn >/dev/null; w 10
done
msgs=$(server_chat "$s" "$GUEST was")
echo "$msgs" | sort | uniq -c | sed 's/^/  chat: /'
for v in "was obliterated by" "was sliced to ribbons by" "was excised from existence by" "was overkilled by" "was annihilated by"; do
  check "a player's death reads \"$v $OP\"" "$msgs" "$v $OP"
done
stop_multiplayer
}

on 1 && phase1
on 2 && phase2
on 3 && phase3
on 4 && phase4
echo "RESULT pass=$pass fail=$fail skip=$skips"
[ "$fail" = 0 ]
