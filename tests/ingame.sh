#!/bin/bash
# Avaritia alpha.1 in game, driven through sunrise-ctl. Launches the game itself (twice: the second launch checks
# what the first saved), so nothing else may be using the socket or the game dir.
#
#   tests/ingame.sh            # writes tests/results/ingame-<short commit>.log; exit status 1 on any FAIL
#
# Environment (defaults in brackets): CTL [Sunrise Dev 814d486's sunrise-ctl], SOCK
# [$XDG_RUNTIME_DIR/avaritia-a1.sock], GAME_DIR [~/code/avaritia-port/run/game-a1], RESOURCES [the pinned prepared
# resources], WORLD [AvaritiaIngame, deleted and made afresh each run].
#
# Phase 1 (default config): every block placed by the player, every item given, the 18 loaded extreme recipes
# crafted in the open Dire Crafting Table and taken, one crafted by clicks alone, the Infinity Catalyst's optional
# entries, breaking a table. Phase 2 (relaunch with copper = false and endStone = false): what phase 1 placed and
# left in a table is still there, and the config-dependent recipes follow the new config.
set -u
cd "$(dirname "$0")/.." || exit 2
SDK=$HOME/.local/share/sunrise-dev/814d486/sunrise-linux-x86_64
CTL=${CTL:-$SDK/sunrise-ctl}
SOCK=${SOCK:-$XDG_RUNTIME_DIR/avaritia-a1.sock}
GAME_DIR=${GAME_DIR:-$HOME/code/avaritia-port/run/game-a1}
RESOURCES=${RESOURCES:-$SDK/.local/sunrise-client/26.3}
WORLD=${WORLD:-AvaritiaIngame}
COMMIT=$(git rev-parse --short HEAD)
[ -z "$(git status --porcelain -- src data assets)" ] || COMMIT="$COMMIT-dirty"
mkdir -p tests/results
LOG=tests/results/ingame-$COMMIT.log
GAMELOG=$GAME_DIR/../$(basename "$GAME_DIR").log
exec > >(tee "$LOG") 2>&1

c(){ "$CTL" --socket "$SOCK" --timeout 90 "$@" </dev/null; }
pass=0; fail=0
ok(){ pass=$((pass+1)); echo "PASS $1"; }
no(){ fail=$((fail+1)); echo "FAIL $1: $(echo "$2" | head -c 400)"; }
check(){ if echo "$2" | grep -q -- "$3"; then ok "$1"; else no "$1" "$2"; fi; }
nocheck(){ if echo "$2" | grep -q -- "$3"; then no "$1" "$2"; else ok "$1"; fi; }
same(){ if [ "$2" = "$3" ]; then ok "$1"; else no "$1" "got [$2], want [$3]"; fi; }
cmd(){ c command "$*" >/dev/null; }
say(){ c command "$*"; }
w(){ c wait "$1" >/dev/null; }
hand(){ cmd "item replace entity @s weapon.mainhand with $1 ${2:-1}"; w 3; c select 1 >/dev/null; }

# ---- The game.
CONFIG=$GAME_DIR/config/avaritia.toml
SAVED_CONFIG=$(mktemp)
cp "$CONFIG" "$SAVED_CONFIG" 2>/dev/null || : > "$SAVED_CONFIG"
GAME_PID=
launch(){
  cargo sunrise-mod run --resources "$RESOURCES" -- --control --control-socket "$SOCK" --game-dir "$GAME_DIR" \
    --world "$WORLD" --creative --test-terrain --render-distance 4 > "$GAMELOG" 2>&1 &
  GAME_PID=$!
  for _ in $(seq 1 150); do c hello >/dev/null 2>&1 && break; sleep 2; done
  c --timeout 180 wait-ready >/dev/null || { echo "FAIL the game did not start; see $GAMELOG"; exit 1; }
  for k in "time set day" "gamerule advance_time false" "weather clear" "difficulty peaceful" "gamerule do_tile_drops true"; do cmd "$k"; done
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
set_config(){ # key value ...
  local text; text=$(cat "$SAVED_CONFIG")
  [ -n "$text" ] || text=$(printf '[general]\ncraftingOnly = false\nendStone = true\n[materials]\ncopper = true\n')
  while [ $# -ge 2 ]; do text=$(echo "$text" | sed -E "s/^$1 *=.*/$1 = $2/"); shift 2; done
  mkdir -p "$(dirname "$CONFIG")"; echo "$text" > "$CONFIG"
}

# ---- The Dire Crafting Table's grid. Slot 0 is the result, 1 to 81 the grid row by row; in the open menu they are
# menu slots 100000 to 100081 (sunrise-ctl's ids), the player's inventory 9 to 35 and the hotbar 0 to 8.
# `layout RECIPE [skip=ITEM] [add=ITEM]` prints `<result id> <enchantments>` then one `<grid slot> <item>` per cell:
# the recipe file laid out from the top left, tags as a member (the shipped c: tags, vanilla logs as oak), the
# catalyst's optional entries as the current config and shipped tags have them.
layout(){
  python3 - "$CONFIG" "$@" <<'PY'
import json, re, sys
config, name, *opts = sys.argv[1:]
cfg = dict(re.findall(r"^(\w+)\s*=\s*(true|false)", open(config).read(), re.M)) if config else {}
on = lambda k, d=True: cfg.get(k, str(d).lower()) == "true"
r = json.load(open(f"data/avaritia/recipe/extreme/{name}.json"))
def member(ing):
    if not ing.startswith("#"):
        return ing
    ns, path = ing[1:].split(":")
    if ns == "minecraft":
        return {"logs": "minecraft:oak_log"}[path]
    vals = json.load(open(f"data/{ns}/tags/item/{path}.json"))["values"]
    return vals[0] if vals else None
cells = []
if r["type"] == "avaritia:extreme_shaped":
    for row, line in enumerate(r["pattern"]):
        cells += [(1 + row * 9 + col, member(r["key"][ch])) for col, ch in enumerate(line) if ch != " "]
else:
    items = []
    for e in r["ingredients"]:
        cond = e.get("only_if_tag_has_members")
        if cond:
            ns, path = cond.split(":")
            mat = path.split("/")[-1]
            if not json.load(open(f"data/{ns}/tags/item/{path}.json"))["values"] or not on(mat):
                continue
        items.append(member(e["ingredient"]))
    cells = [(1 + i, it) for i, it in enumerate(items)]
for o in opts:
    k, v = o.split("=")
    if k == "skip":
        cells = [c for c in cells if c[1] != v]
    elif k == "add":
        cells.append((max(s for s, _ in cells) + 1, v))
res = r["result"]
ench = ",".join(f"{k}:{v}" for k, v in res.get("components", {}).get("minecraft:enchantments", {}).items())
print(res["id"], ench or "-")
for s, it in cells:
    print(s, it)
PY
}
# The open menu's slots as `<slot> <item> <count>` lines, then `carried <item> <count>`.
menu_slots(){
  c menu | python3 -c '
import json, sys
d = json.load(sys.stdin)
for s in d.get("slots", []):
    st = s.get("stack")
    if st and s["slot"] >= 100000:
        e = json.dumps(st.get("enchantments") or "-", separators=(",", ":"))
        print(s["slot"] - 100000, st["item"], st["count"], e)
car = d.get("carried")
print("carried", car["item"] if car else "-", car["count"] if car else 0)'
}
result_of(){ menu_slots | awk '$1 == 0 {print $2; f=1} END {if (!f) print "-"}'; }
# Fill the open table's grid with `<slot> <item>` lines at COUNT each: one /data merge, then the first cell by
# /item replace, which (unlike /data merge) the open menu hears. /item replace names slots container.0 to
# container.53 only (vanilla's slot names), so the cell it sets is the first one, never past the grid's sixth row.
fill(){ # TABLE_POS COUNT < lines
  local pos=$1 count=$2 nbt="" first="" s it
  while read -r s it; do
    if [ -z "$first" ]; then first="$s $it"; continue; fi
    nbt="$nbt${nbt:+,}{Slot:${s}b,id:\"$it\",count:$count}"
  done
  cmd "data merge block $pos {Items:[$nbt]}"
  [ -n "$first" ] && cmd "item replace block $pos container.${first%% *} with ${first#* } $count"
  w 3
}
open_table(){ # X Y Z
  cmd "gamemode creative"; c tp "$1.5" "$2" "$(($3 + 2)).5" >/dev/null; w 3
  c look-at block "$1" "$2" "$3" >/dev/null; c interact "$1" "$2" "$3" >/dev/null; w 4
}
stash(){ c click-slot 35 >/dev/null; w 2; cmd "clear @s"; w 2; } # put the carried stack down, then clear it

c --timeout 5 hello >/dev/null 2>&1 && { echo "FAIL something already answers on $SOCK"; exit 1; }
echo "== Avaritia in game: commit $COMMIT, $(date -u +%Y-%m-%dT%H:%MZ), world $WORLD in $GAME_DIR"
rm -rf "${GAME_DIR:?}/saves/${WORLD:?}"
set_config copper true endStone true craftingOnly false
launch
cmd "forceload add -2 -2 40 30"; c tp 10 101 10 >/dev/null; w 40
cmd "fill -2 99 -2 40 99 30 minecraft:stone"; cmd "fill -2 100 -2 40 110 30 minecraft:air"; w 10
nocheck "no missing textures for avaritia: at load" "$(grep "missing texture for avaritia:" "$GAMELOG")" "avaritia:"

echo "== the 9 blocks, placed by the player (standing south of each)"
X=0
BLOCKS=$(find assets/avaritia/blockstates -name '*.json' -printf '%f\n' | sed 's/\.json$//' | sort)
for b in $BLOCKS; do
  hand "avaritia:$b"; c tp "$X.5" 100 14.5 >/dev/null; w 3; c look-at block "$X" 99 12 >/dev/null; w 3   # the rotation reaches the server
  r=$(c place "$X" 100 12); w 2; st=$(c block "$X" 100 12)
  check "place $b" "$st" "\"avaritia:$b"
  case $b in neutron_collector|neutronium_compressor|cluster_opener) check "$b faces the player who placed it" "$st" "facing=south";; esac
  X=$((X + 2))
done
echo "  ($(echo "$BLOCKS" | wc -w) blocks)"

echo "== the 36 items, given"
n=0
for f in assets/avaritia/items/*.json; do
  i=$(basename "$f" .json); [ -f "assets/avaritia/blockstates/$i.json" ] && continue
  n=$((n + 1)); cmd "clear @s"; r=$(say "give @s avaritia:$i"); w 2
  if echo "$r" | grep -q '"success":true' && c inventory | grep -q "\"avaritia:$i\""; then ok "give $i"; else no "give $i" "$r"; fi
done
same "36 items besides the blocks" "$n" 36
cmd "clear @s"

echo "== the 18 extreme recipes in the Dire Crafting Table (2 of each ingredient; taking one craft uses one of each)"
T="4 100 5"; cmd "setblock $T avaritia:dire_crafting"; w 2
# shellcheck disable=SC2086
open_table $T
check "the table's menu opens" "$(c screen | head -c 200)" '"screen": *"container"'
craft(){ # NAME [layout options]: fill, check the result, take it, check what is left
  local name=$1 lay want ench got before after
  lay=$(layout "$@"); read -r want ench <<< "$(echo "$lay" | head -1)"
  echo "$lay" | tail -n +2 | fill "$T" 2
  before=$(menu_slots)
  got=$(echo "$before" | awk '$1 == 0')
  check "$name: the result is $want" "$got" " $want 1 "
  [ "$ench" != - ] && check "$name: the result has ${ench}" "$got" "${ench%%:*}.*${ench##*:}"
  c click-slot 100000 >/dev/null; w 3; after=$(menu_slots)
  check "$name: taking it puts $want on the cursor" "$(echo "$after" | grep '^carried')" "carried $want 1"
  local cells left; cells=$(echo "$lay" | tail -n +2 | awk '{print $1}' | sort -n | tr '\n' ' ')
  left=$(echo "$after" | awk '$1 > 0 && $1 != "carried" {print $1 "x" $3}' | sort -n | tr '\n' ' ')
  same "$name: one of each of its $(echo "$cells" | wc -w) cells used, nothing else touched" "$left" "$(for s in $cells; do printf '%sx1 ' "$s"; done)"
  check "$name: the result is there again for the second craft" "$(echo "$after" | awk '$1 == 0')" " $want 1 "
  stash
}
NAMES=""
for f in data/avaritia/recipe/extreme/*.json; do
  n=$(basename "$f" .json); [ "$n" = endest_pearl_without_end_stone ] && continue
  NAMES="$NAMES $n"; craft "$n"
done
same "18 extreme recipes loaded with the default config" "$(echo "$NAMES" | wc -w)" 18

echo "== the Infinity Catalyst's optional entries (default config; only c:storage_blocks/copper has members)"
cmd "data merge block $T {Items:[]}"
layout infinity_catalyst | tail -n +2 | grep -v copper_singularity | fill "$T" 1
same "without the Copper Singularity (copper on, copper blocks exist): nothing" "$(result_of)" -
layout infinity_catalyst add=avaritia:tin_singularity | tail -n +2 | fill "$T" 1
same "with a Tin Singularity too (no tin blocks): nothing" "$(result_of)" -
layout infinity_catalyst | tail -n +2 | fill "$T" 1
same "with the Copper Singularity: the catalyst" "$(result_of)" avaritia:infinity_catalyst
layout endest_pearl_without_end_stone | tail -n +2 | fill "$T" 1
same "endStone = true: the pearl without end stone makes nothing" "$(result_of)" -
layout infinity_axe | tail -n +2 | sed '$d' | fill "$T" 1
same "a recipe one cell short makes nothing" "$(result_of)" -

echo "== Cosmic Meatballs by clicks alone (pick up from the inventory, right-click one into each cell)"
cmd "data merge block $T {Items:[]}"; cmd "clear @s"; w 2
i=0
while read -r _ it; do cmd "item replace entity @s inventory.$i with $it 3"; i=$((i + 1)); done <<< "$(layout cosmic_meatballs | tail -n +2)"
w 4
for k in $(seq 0 $((i - 1))); do
  c click-slot $((9 + k)) >/dev/null; w 1; c click-slot $((100001 + k * 9)) right >/dev/null; w 1; c click-slot $((9 + k)) >/dev/null; w 1
done
w 3; s=$(menu_slots)
same "nine cells filled by clicks" "$(echo "$s" | awk '$1 > 0 && $1 != "carried"' | wc -l | tr -d ' ')" 9
check "the grid shows Cosmic Meatballs" "$(echo "$s" | awk '$1 == 0')" "avaritia:cosmic_meatballs"
c click-slot 100000 >/dev/null; w 3; s=$(menu_slots)
check "taken onto the cursor" "$(echo "$s" | grep ^carried)" "carried avaritia:cosmic_meatballs 1"
same "the grid is empty after the one craft" "$(echo "$s" | awk '$1 != "carried"' | wc -l | tr -d ' ')" 0
check "the leftovers are back in the inventory" "$(c inventory)" "minecraft:beef"
stash
c close >/dev/null; w 2

echo "== breaking the table drops the grid, not the result"
B="10 100 5"; cmd "setblock $B avaritia:dire_crafting"; w 2
# shellcheck disable=SC2086
open_table $B
layout infinity_shoes | tail -n +2 | fill "$B" 3
same "the shoes are in its result slot" "$(result_of)" avaritia:infinity_shoes
want_n=$(layout infinity_shoes | tail -n +2 | awk '$2 == "avaritia:neutronium_ingot"' | wc -l)
want_i=$(layout infinity_shoes | tail -n +2 | awk '$2 == "avaritia:infinity_ingot"' | wc -l)
c close >/dev/null; c tp 10.5 101 20.5 >/dev/null; w 4   # out of pickup reach
cmd "kill @e[type=item]"; w 2; cmd "setblock $B minecraft:air destroy"; w 20
cnt(){ # the total count of dropped ITEM near the player
  c entities 32 item | python3 -c '
import json, sys
d = json.load(sys.stdin)
print(sum(e["item"]["count"] for e in d.get("entities", []) if e.get("item", {}).get("item") == sys.argv[1]))' "$1"
}
ents=$(c entities 32 item)
same "Infinity Ingots dropped: $((want_i * 3))" "$(cnt avaritia:infinity_ingot)" $((want_i * 3))
same "Neutronium Ingots dropped: $((want_n * 3))" "$(cnt avaritia:neutronium_ingot)" $((want_n * 3))
nocheck "no Infinity Boots dropped" "$ents" "avaritia:infinity_shoes"
check "the table itself dropped" "$ents" "avaritia:dire_crafting"
cmd "kill @e[type=item]"

echo "== left for phase 2: a table with a part-filled grid"
P="14 100 5"; cmd "setblock $P avaritia:dire_crafting"; w 2
cmd "data merge block $P {Items:[{Slot:1b,id:\"avaritia:neutronium_ingot\",count:5},{Slot:41b,id:\"avaritia:crystal_matrix_ingot\",count:7},{Slot:81b,id:\"minecraft:nether_star\",count:9}]}"; w 2
check "its grid before the restart" "$(say "data get block $P Items")" "count: 9"
c save >/dev/null; w 10
shutdown

echo "== phase 2: relaunched with copper = false, endStone = false"
set_config copper false endStone false
launch
c tp 10 101 10 >/dev/null; w 40
X=0
for b in $BLOCKS; do
  st=$(c block "$X" 100 12)
  check "after the restart: $b is still there" "$st" "\"avaritia:$b"
  case $b in neutron_collector|neutronium_compressor|cluster_opener) check "after the restart: $b still faces south" "$st" "facing=south";; esac
  X=$((X + 2))
done
g=$(say "data get block $P Items")
check "after the restart: grid slot 1 holds 5 Neutronium Ingots" "$g" "count: 5, Slot: 1b, id: \"avaritia:neutronium_ingot\""
check "after the restart: grid slot 41 holds 7 Crystal Matrix Ingots" "$g" "count: 7, Slot: 41b, id: \"avaritia:crystal_matrix_ingot\""
check "after the restart: grid slot 81 holds 9 Nether Stars" "$g" "count: 9, Slot: 81b, id: \"minecraft:nether_star\""
# shellcheck disable=SC2086
open_table $P
s=$(menu_slots)
check "after the restart: the menu shows them" "$(echo "$s" | awk '$1 == 41')" "41 avaritia:crystal_matrix_ingot 7"
c close >/dev/null
# shellcheck disable=SC2086
open_table $T
layout infinity_catalyst | tail -n +2 | fill "$T" 1
same "copper = false: the catalyst without the Copper Singularity" "$(result_of)" avaritia:infinity_catalyst
layout infinity_catalyst add=avaritia:copper_singularity | tail -n +2 | fill "$T" 1
same "copper = false: with the Copper Singularity, nothing" "$(result_of)" -
layout endest_pearl_without_end_stone | tail -n +2 | fill "$T" 1
same "endStone = false: the Endest Pearl without end stone" "$(result_of)" avaritia:endest_pearl
layout endest_pearl | tail -n +2 | fill "$T" 1
same "endStone = false: the end-stone pattern makes nothing" "$(result_of)" -
c close >/dev/null
shutdown

echo "RESULT pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
