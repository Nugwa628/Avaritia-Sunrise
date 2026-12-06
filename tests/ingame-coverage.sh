#!/bin/bash
# Avaritia in game: the rows tests/ingame.sh and tests/ingame-next.sh leave Untested (blocks, resources,
# singularities, tool and armour attributes, config switches, languages, advancements), driven through sunrise-ctl.
# Launches the game itself four times, so nothing else may be using the socket or the game dir.
#
#   tests/ingame-coverage.sh   # writes tests/results/ingame-coverage-<short commit>.log and screenshots under
#                              # tests/results/screens/coverage-*.png; exit status 1 on any FAIL
#
# Environment (defaults in brackets): CTL [Sunrise Dev 814d486's sunrise-ctl], SOCK
# [$XDG_RUNTIME_DIR/avaritia-cov.sock], GAME_DIR [~/code/avaritia-port/run/game-cov], RESOURCES [the pinned
# prepared resources], WORLD [AvaritiaCoverage, deleted and made afresh each run].
#
# Phase 1 (default config): the 9 blocks mined in survival with the right and the wrong tool (time, drop, sound),
# a big explosion beside the blast-proof ones, the compressed tables as 3x3 crafting tables, every vanilla-grid
# recipe in a crafting table, Star Fuel in a furnace, the Infinity tools' durability and every gear attribute, the
# 12 singularities on screen, item names and tooltips in de_de / ru_ru / zh_cn, and the advancements on their
# triggers. Phase 2 (craftingOnly = true): only the lattice, ingot and tables' recipes load. Phase 3 (costMultiplier = -1, boringFood =
# true, a test data pack giving the tin, lead, silver, nickel, enderium and steel tags a vanilla member): every
# compressor recipe makes its singularity, the plain foods, the catalyst with every material. Phase 4 (the six
# material switches off): their recipes and catalyst entries are gone.
set -u
cd "$(dirname "$0")/.." || exit 2
SDK=$HOME/.local/share/sunrise-dev/814d486/sunrise-linux-x86_64
CTL=${CTL:-$SDK/sunrise-ctl}
SOCK=${SOCK:-$XDG_RUNTIME_DIR/avaritia-cov.sock}
GAME_DIR=${GAME_DIR:-$HOME/code/avaritia-port/run/game-cov}
RESOURCES=${RESOURCES:-$SDK/.local/sunrise-client/26.3}
# The game renders offscreen: no window, so it never takes the mouse or the focus. AVARITIA_SHOW_WINDOW=1 shows it.
WINDOW_ARGS=(--offscreen)
[ "${AVARITIA_SHOW_WINDOW:-}" = 1 ] && WINDOW_ARGS=()
WORLD=${WORLD:-AvaritiaCoverage}
COMMIT=$(git rev-parse --short HEAD)
[ -z "$(git status --porcelain -- src data assets)" ] || COMMIT="$COMMIT-dirty"
mkdir -p tests/results/screens
LOG=tests/results/ingame-coverage-$COMMIT.log
SHOTS=$PWD/tests/results/screens
GAMELOG=$GAME_DIR/../$(basename "$GAME_DIR").log
exec > >(tee "$LOG") 2>&1

c(){ "$CTL" --socket "$SOCK" --timeout 90 "$@" </dev/null; }
pass=0; fail=0; skips=0
ok(){ pass=$((pass+1)); echo "PASS $1"; }
no(){ fail=$((fail+1)); echo "FAIL $1: $(echo "$2" | head -c 400)"; }
skip(){ skips=$((skips + 1)); echo "SKIP $1"; }
check(){ if echo "$2" | grep -q -- "$3"; then ok "$1"; else no "$1" "$2"; fi; }
nocheck(){ if echo "$2" | grep -q -- "$3"; then no "$1" "$2"; else ok "$1"; fi; }
same(){ if [ "$2" = "$3" ]; then ok "$1"; else no "$1" "got [$2], want [$3]"; fi; }
within(){ if [ "$2" -ge "$3" ] && [ "$2" -le "$4" ]; then ok "$1 ($2, want $3 to $4)"; else no "$1" "got $2, want $3 to $4"; fi; }
cmd(){ c command "$*" >/dev/null; }
say(){ c command "$*"; }
txt(){ c command "$*" | python3 -c 'import json, sys; print("\n".join(json.load(sys.stdin).get("chat", [])))'; } # the reply's text
w(){ c --timeout 300 wait "$1" >/dev/null; }
hand(){ cmd "item replace entity @s weapon.mainhand with $1 ${2:-1}"; w 3; c select 1 >/dev/null; }
tpp(){ cmd "tp @s $*"; w 3; } # /tp: sunrise-ctl's own tp moves only a creative player
count(){ say "execute if entity $1" | python3 -c 'import json, sys; print(json.load(sys.stdin).get("result") or 0)'; }
shot(){ c screenshot "$SHOTS/coverage-$1.png" >/dev/null && echo "  screenshot tests/results/screens/coverage-$1.png"; }
adv(){ count "@s[advancements={avaritia:$1=true}]"; } # 1 when the player has the advancement
attr(){ txt "attribute @s minecraft:$1 get" | grep -o 'is [0-9.-]*' | cut -c4-; }
heard(){ c status | python3 -c 'import json, sys; print(json.dumps(json.load(sys.stdin).get("heard", {})))'; }
# The sounds heard between two `heard` snapshots, as `name:count` words.
heard_diff(){ python3 -c '
import json, sys
a, b = json.loads(sys.argv[1]), json.loads(sys.argv[2])
print(" ".join(f"{k}:{v - a.get(k, 0)}" for k, v in sorted(b.items()) if v > a.get(k, 0)))' "$1" "$2"; }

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
  for k in "time set day" "gamerule advance_time false" "weather clear" "difficulty peaceful" "gamerule spawn_mobs false"; do cmd "$k"; done
  c options-set lang en_us >/dev/null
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
set_config(){ # key value ...: the defaults with these lines replaced
  local text k v; text=$(printf '[general]\ncraftingOnly = false\nendStone = true\nboringFood = false\nendestGriefing = true\n[balance]\ncostModifier = 0\ncostMultiplier = 0\n[materials]\ncopper = true\ntin = true\nsilver = true\nlead = true\nsteel = true\nnickel = true\nenderium = true\n')
  while [ $# -ge 2 ]; do
    k=$1; v=$2; shift 2
    text=$(echo "$text" | sed -E "s/^$k *=.*/$k = $v/")
  done
  mkdir -p "$(dirname "$CONFIG")"; echo "$text" > "$CONFIG"
}

# ---- Grids. A vanilla-grid recipe file as `<result> <count>` then `<cell 0-8> <item>` lines (the pattern from the
# top left).
grid_recipe(){
  python3 - "$1" <<'PY'
import json, sys
r = json.load(open(f"data/avaritia/recipe/{sys.argv[1]}.json"))
print(r["result"]["id"], r["result"].get("count", 1))
def member(ing):  # a tag ingredient: its first shipped member
    if not ing.startswith("#"):
        return ing
    ns, path = ing[1:].split(":")
    return json.load(open(f"data/{ns}/tags/item/{path}.json"))["values"][0]
if "pattern" in r:
    for row, line in enumerate(r["pattern"]):
        for col, ch in enumerate(line):
            if ch != " ":
                print(row * 3 + col, member(r["key"][ch]))
else:  # shapeless: the ingredients in the first cells
    for cell, ing in enumerate(r["ingredients"]):
        print(cell, member(ing))
PY
}
# An extreme recipe as tests/ingame.sh's `layout` prints it (`<result> <enchantments>`, then `<grid slot> <item>`),
# with MEMBERS (`tag=item` words) naming the members a test data pack gives tags the shipped files leave empty.
MEMBERS=""
layout(){
  python3 - "$CONFIG" "$MEMBERS" "$@" <<'PY'
import json, re, sys
config, members, name, *opts = sys.argv[1:]
extra = dict(m.split("=") for m in members.split())
cfg = dict(re.findall(r"^(\w+)\s*=\s*(true|false)", open(config).read(), re.M))
on = lambda k: cfg.get(k, "true") == "true"
r = json.load(open(f"data/avaritia/recipe/extreme/{name}.json"))
def vals(tag):
    ns, path = tag.split(":")
    shipped = json.load(open(f"data/{ns}/tags/item/{path}.json"))["values"]
    return shipped + ([extra[tag]] if tag in extra else [])
def member(ing):
    if not ing.startswith("#"):
        return ing
    if ing == "#minecraft:logs":
        return "minecraft:oak_log"
    return vals(ing[1:])[0]
cells = []
if r["type"] == "avaritia:extreme_shaped":
    for row, line in enumerate(r["pattern"]):
        cells += [(1 + row * 9 + col, member(r["key"][ch])) for col, ch in enumerate(line) if ch != " "]
else:
    items = []
    for e in r["ingredients"]:
        cond = e.get("only_if_tag_has_members")
        if cond and (not vals(cond) or not on(cond.split("/")[-1])):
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
print(res["id"], "-")
for s, it in cells:
    print(s, it)
PY
}
# The open screen's slot SLOT as `<item> <count>` (`- 0` when empty), and the cursor's.
slot_of(){ c screen | python3 -c '
import json, sys
d = json.load(sys.stdin); want = sys.argv[1]
st = d.get("carried") if want == "carried" else next((s for s in d.get("slots", []) if s["slot"] == int(want)), None)
print(st["item"], st["count"]) if st and st.get("item") else print("-", 0)' "$1"; }
# Wait (up to 40 ticks) until the open screen's SLOT holds ITEM ("-" for empty): an `item replace` reaches the
# client's open menu a few ticks later, more under load, and a click on the stale slot moves the old item.
wait_slot(){ # SLOT ITEM
  local _; for _ in $(seq 1 20); do [ "$(slot_of "$1" | cut -d' ' -f1)" = "$2" ] && return 0; w 2; done; return 1
}
# Put one of each `<cell> <item>` line's item into grid slot BASE + cell by clicks: as many of the item as it has
# cells (so a disc, which stacks to 1, works) in the last inventory slot (35), picked up, right-clicked into each
# cell, the (empty) cursor put back, the slot cleared.
click_fill(){ # BASE < lines
  local base=$1 lines it cell n
  lines=$(cat)
  for it in $(echo "$lines" | awk '{print $2}' | sort -u); do
    n=$(echo "$lines" | awk -v i="$it" '$2 == i' | wc -l)
    cmd "item replace entity @s inventory.26 with $it $n"; wait_slot 35 "$it"
    c click-slot 35 >/dev/null
    for cell in $(echo "$lines" | awk -v i="$it" '$2 == i {print $1}'); do c click-slot $((base + cell)) right >/dev/null; done
    c click-slot 35 >/dev/null; cmd "item replace entity @s inventory.26 with minecraft:air"; wait_slot 35 -
  done
  w 3
}
# Craft RECIPE in the open 3x3 grid (cells BASE..BASE+8, result RESULT): fill, check the result, take it, put it in
# the inventory (inventory slot 27, sunrise-ctl 27), check it is there.
grid_craft(){ # NAME BASE RESULT RECIPE
  local name=$1 base=$2 res=$3 lay want n
  lay=$(grid_recipe "$4"); read -r want n <<< "$(echo "$lay" | head -1)"
  echo "$lay" | tail -n +2 | click_fill "$base"
  same "$name: the result is $n $want" "$(slot_of "$res")" "$want $n"
  c click-slot "$res" >/dev/null; w 2
  same "$name: taken onto the cursor" "$(slot_of carried)" "$want $n"
  c click-slot 27 >/dev/null; w 3
  same "$name: put in the inventory" "$(slot_of 27)" "$want $n"
  cmd "item replace entity @s inventory.18 with minecraft:air"
}
# The Dire Crafting Table's grid, as tests/ingame.sh fills it.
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
dire_result(){ c menu | python3 -c '
import json, sys
d = json.load(sys.stdin)
print(next((s["stack"]["item"] for s in d.get("slots", []) if s["slot"] == 100000 and s.get("stack")), "-"))'; }
open_at(){ # X Y Z [creative]: open the block's menu from 2 south of it
  [ "${4:-}" = creative ] && cmd "gamemode creative"
  tpp "$1.5" "$2" "$(($3 + 2)).5" 180 30; c look-at block "$1" "$2" "$3" >/dev/null; c interact "$1" "$2" "$3" >/dev/null; w 5
}
# A Dire Crafting Table recipe: fill one of each, check the result is WANT ("-" for none).
dire_try(){ # LABEL WANT RECIPE [layout options]
  local label=$1 want=$2; shift 2
  cmd "data merge block $DT {Items:[]}"; cmd "item replace block $DT container.1 with minecraft:air"; w 2
  layout "$@" | tail -n +2 | fill "$DT" 1
  same "$label" "$(dire_result)" "$want"
}
# Take the Dire Crafting Table's result into the inventory (slot 35).
dire_take(){ c click-slot 100000 >/dev/null; w 2; c click-slot 35 >/dev/null; w 3; }

c --timeout 5 hello >/dev/null 2>&1 && { echo "FAIL something already answers on $SOCK"; exit 1; }
echo "== Avaritia coverage in game: commit $COMMIT, $(date -u +%Y-%m-%dT%H:%MZ), world $WORLD in $GAME_DIR"
rm -rf "${GAME_DIR:?}/saves/${WORLD:?}"
set_config
launch
cmd "forceload add -16 -16 64 64"; tpp 10.5 101 10.5; w 40
cmd "fill -16 99 -16 64 99 64 minecraft:stone"; cmd "fill -16 100 -16 64 115 64 minecraft:air"; w 10
cmd "advancement revoke @s everything"; w 5
for a in crystal_matrix dire_crafting collector neutronium singularity catalyst infinity; do same "advancement $a not yet granted in a new world" "$(adv $a)" 0; done

echo "== the 9 blocks in survival: placed (sound), mined with the right tool (time, drop, sound) and the wrong one"
# ticks = ceil(hardness * (harvestable ? 30 : 100) / speed) in 1.7.10 (getPlayerRelativeBlockHardness) and 26.3
# alike, the player on the ground; the client's break starts up to a few ticks after the command.
# block hardness tool-group sound
BLOCKS_INFO="double_craft 4 axe wood
triple_craft 8 axe wood
dire_crafting 50 pick glass
crystal_matrix 50 pick glass
neutronium_block 50 pick stone
infinity_block 50 pick stone
neutron_collector 20 pick stone
neutronium_compressor 20 pick stone
cluster_opener 20 pick stone"
ticks_for(){ python3 -c 'import math, sys; h, m, s = map(float, sys.argv[1:]); print(math.ceil(h * m / s))' "$@"; }
mine(){ # BLOCK TOOL: place BLOCK by hand at (X, 100, 12) from the south, then mine it with TOOL ("-" bare hand)
  local b=$1 tool=$2
  cmd "kill @e[type=item]"; cmd "clear @s"; cmd "gamemode survival"
  cmd "setblock $X 100 12 minecraft:air"
  hand "avaritia:$b"; tpp "$X.5" 100 14.5 180 30; c look-at block "$X" 99 12 >/dev/null; w 3
  h0=$(heard); c place "$X" 100 12 >/dev/null; w 4; h1=$(heard)
  if [ "$tool" = - ]; then cmd "item replace entity @s weapon.mainhand with minecraft:air"; else hand "$tool"; fi
  w 10; c look-at block "$X" 100 12 >/dev/null
  r=$(c break "$X" 100 12 --timeout 120); w 10; h2=$(heard)
  t=$(echo "$r" | python3 -c 'import json, sys; print(json.load(sys.stdin).get("ticks", -1))')
  d=$(echo "$r" | python3 -c 'import json, sys; print(" ".join(f"{k}:{v}" for k, v in json.load(sys.stdin).get("drops", {}).items()) or "-")')
}
X=0
while read -r b hard grp snd; do
  if [ "$grp" = axe ]; then right=minecraft:diamond_axe; wrong=-; rs=8; ws=1; wm=30; wdrop="avaritia:$b:1"
  else right=minecraft:diamond_pickaxe; wrong=minecraft:iron_pickaxe; rs=8; ws=6; wm=100; wdrop=-; fi
  mine "$b" "$right"
  check "$b: placing it plays block.$snd.place" "$(heard_diff "$h0" "$h1")" "block\.$snd\.place"
  e=$(ticks_for "$hard" 30 "$rs")
  within "$b: a ${right#minecraft:} breaks it in ceil($hard * 30 / $rs) ticks" "$t" "$e" $((e + 10))
  same "$b: and it drops itself" "$d" "avaritia:$b:1"
  check "$b: breaking plays block.$snd.break" "$(heard_diff "$h1" "$h2")" "block\.$snd\.break"
  mine "$b" "$wrong"
  e=$(ticks_for "$hard" "$wm" "$ws")
  if [ "$wrong" = - ]; then
    within "$b: by hand (any tool harvests wood) in ceil($hard * 30 / 1) ticks" "$t" "$e" $((e + 10))
    same "$b: and it still drops itself" "$d" "$wdrop"
  else
    within "$b: an iron pickaxe (below level 3) takes ceil($hard * 100 / 6) ticks" "$t" "$e" $((e + 10))
    same "$b: and it drops nothing" "$d" "$wdrop"
  fi
  X=$((X + 2))
done <<< "$BLOCKS_INFO"
cmd "kill @e[type=item]"; cmd "clear @s"

echo "== explosion resistance: a powered creeper's blast of power 240 beside each blast-proof block and an obsidian"
# A ray reaching a block loses (resistance + 0.3) * 0.3 and breaks it while any is left: power 240 rays arrive with
# about 165 to 310, so a resistance of 400 breaks and Java's 1200 (setResistance(2000) * 3 / 5, obsidian's) holds.
# Far (1000 blocks) from everything else: rays of that power run a few hundred blocks through air.
# The player stands on a block near the blast: a hostile mob more than 128 blocks from every player despawns.
cmd "gamemode creative"; cmd "forceload add 992 992 1008 1008"; w 20; cmd "setblock 1000 279 990 minecraft:glass"
tpp 1000.5 280 990.5; w 60
EX=1000; EY=300; EZ=1000
cmd "setblock $((EX+1)) $EY $EZ avaritia:neutronium_block"; cmd "setblock $((EX-1)) $EY $EZ minecraft:obsidian"
cmd "setblock $EX $EY $((EZ+1)) avaritia:crystal_matrix"; cmd "setblock $EX $EY $((EZ-1)) avaritia:infinity_block"
cmd "setblock $EX $((EY+1)) $EZ avaritia:dire_crafting"; cmd "setblock $EX $((EY-1)) $EZ avaritia:neutron_collector"; w 5
cmd "difficulty easy"
cmd "summon creeper $EX.5 $EY $EZ.5 {powered:1b,ExplosionRadius:120b,Fuse:0s,ignited:1b,NoGravity:1b,NoAI:1b}"; w 60
cmd "difficulty peaceful"
for p in "$((EX-1)) $EY $EZ obsidian" "$((EX+1)) $EY $EZ neutronium_block" "$EX $EY $((EZ+1)) crystal_matrix" "$EX $EY $((EZ-1)) infinity_block" "$EX $((EY+1)) $EZ dire_crafting"; do
  read -r -a q <<< "$p"; set -- "${q[@]}"
  check "the blast leaves $4 standing" "$(c block "$1" "$2" "$3")" "\"$4\"\\|:$4\""
done
check "it breaks the Neutron Collector (resistance 20, as Java's setHardness(20) alone)" "$(c block $EX $((EY-1)) $EZ)" '"minecraft:air"'
cmd "kill @e[type=item]"; tpp 10.5 101 10.5; w 20

echo "== the compressed crafting tables: 3x3 crafting tables (ContainerCustomWorkbench), compress and decompress"
cmd "clear @s"; cmd "gamemode survival"
cmd "setblock 2 100 2 avaritia:double_craft"; cmd "setblock 6 100 2 avaritia:triple_craft"; cmd "setblock 10 100 2 minecraft:crafting_table"; w 3
open_at 2 100 2
s=$(c screen)
check "the Compressed Crafting Table opens a container menu" "$s" '"screen":"container"'
same "  with a 3x3 grid and a result (10 slots)" "$(echo "$s" | python3 -c 'import json, sys; print(len([x for x in json.load(sys.stdin)["slots"] if x["slot"] >= 100000]))')" 10
shot double-craft-menu
grid_craft "in the Compressed Crafting Table: 9 crafting tables" 100000 100009 double_craft
grid_craft "in the Compressed Crafting Table: a Double Compressed back to 9 Compressed" 100000 100009 double_craft_from_triple_craft
cmd "item replace entity @s inventory.0 with minecraft:stick 5"; w 2
c click-slot 9 >/dev/null; c click-slot 100004 right >/dev/null; c click-slot 100008 right >/dev/null; c click-slot 9 >/dev/null; w 2
c close >/dev/null; w 5
check "closing it hands the grid back (5 sticks in the inventory)" "$(c inventory)" '"minecraft:stick":5'
nocheck "  and the table keeps nothing" "$(txt "data get block 2 100 2")" "Items"
cmd "clear @s"
open_at 6 100 2
check "the Double Compressed Crafting Table opens a container menu" "$(c screen)" '"screen":"container"'
grid_craft "in the Double Compressed Crafting Table: 9 Compressed Crafting Tables" 100000 100009 triple_craft
grid_craft "in the Double Compressed Crafting Table: a music disc makes 8 Record Fragments" 100000 100009 record_fragment
grid_craft "in the Double Compressed Crafting Table: a Compressed back to 9 crafting tables" 100000 100009 crafting_table_from_double_craft
c close >/dev/null; w 3; cmd "clear @s"

echo "== the vanilla-grid recipes in a crafting table (survival; the advancements on the first of each)"
# The blocks above were held to be placed, which grants dire_crafting and collector: start the advancements over.
cmd "advancement revoke @s everything"; w 5
open_at 10 100 2
check "the crafting table opens" "$(c screen)" '"craft_size":3'
grid_craft "crystal_matrix_ingot" 100 200 crystal_matrix_ingot
same "advancement crystal_matrix granted with the first Crystal Matrix Ingot" "$(adv crystal_matrix)" 1
same "  (dire_crafting not yet)" "$(adv dire_crafting)" 0
grid_craft "dire_crafting" 100 200 dire_crafting
same "advancement dire_crafting granted with the first Dire Crafting Table" "$(adv dire_crafting)" 1
same "  (neutronium not yet)" "$(adv neutronium)" 0
grid_craft "neutronium_ingot" 100 200 neutronium_ingot
same "advancement neutronium granted with the first Neutronium Ingot" "$(adv neutronium)" 1
n=3
for f in data/avaritia/recipe/*.json; do
  r=$(basename "$f" .json)
  case $r in crystal_matrix_ingot|dire_crafting|neutronium_ingot) continue;; esac
  grid_craft "$r" 100 200 "$r"; n=$((n + 1))
  cmd "clear @s"
done
same "every vanilla-grid recipe file ran" "$n" "$(find data/avaritia/recipe -maxdepth 1 -name '*.json' | wc -l | tr -d ' ')"
c close >/dev/null; w 3; cmd "clear @s"

echo "== Star Fuel and Record Fragment"
# Java registers no fuel handler and no recipe, loot or drop for either (ItemResource only).
cmd "setblock 14 100 2 minecraft:furnace"; cmd "item replace block 14 100 2 container.0 with minecraft:raw_iron 4"
cmd "item replace block 14 100 2 container.1 with avaritia:starfuel 1"; w 60
fz=$(txt "data get block 14 100 2")
check "Star Fuel does not burn in a furnace (lit_time_remaining 0)" "$fz" "lit_time_remaining: 0"
check "  and stays in the fuel slot" "$fz" 'count: 1, Slot: 1b, id: "avaritia:starfuel"'
same "no recipe file makes Star Fuel (none in Java)" "$(grep -rl '"avaritia:starfuel"' data/avaritia/recipe data/avaritia/loot_table | wc -l | tr -d ' ')" 0
same "the Record Fragment: one grid recipe makes it, the catalyst uses it (standalone Avaritia)" "$(grep -rl '"avaritia:record_fragment"' data/avaritia/recipe | sort | xargs)" "data/avaritia/recipe/extreme/infinity_catalyst.json data/avaritia/recipe/record_fragment.json"

echo "== the Dire Crafting Table: collector, catalyst, infinity advancements on their first craft"
DT="4 100 6"; cmd "setblock $DT avaritia:dire_crafting"; w 3
# shellcheck disable=SC2086
open_at $DT creative
for a in collector catalyst infinity; do
  case $a in collector) r=neutron_collector;; catalyst) r=infinity_catalyst;; infinity) r=infinity_ingot;; esac
  cmd "advancement revoke @s only avaritia:$a"; w 3   # the 3x3 recipes above made Infinity Ingots too
  same "advancement $a not granted before the craft" "$(adv $a)" 0
  dire_try "$r in the table" "avaritia:$r" "$r"
  dire_take
  same "advancement $a granted with the first ${r}" "$(adv $a)" 1
  cmd "clear @s"
done
cmd "advancement revoke @s only avaritia:catalyst"; w 3; cmd "give @s avaritia:infinity_catalyst"; w 5
same "a given catalyst does not grant the craft advancement" "$(adv catalyst)" 0
dire_try "boringFood = false: the plain Ultimate Stew makes nothing" - ultimate_stew_boring
dire_try "boringFood = false: the Mincer's stew does" avaritia:ultimate_stew ultimate_stew
c close >/dev/null; w 3; cmd "clear @s"

echo "== Infinity tools: no durability, the instant pick; every gear attribute against Java's"
cmd "gamemode survival"; cmd "fill 20 100 2 28 101 2 minecraft:stone"; cmd "setblock 22 100 2 minecraft:dirt"; cmd "setblock 24 100 2 minecraft:oak_log"; cmd "setblock 26 100 2 avaritia:neutronium_block"; w 5
use_tool(){ # TOOL X: break the block at (X, 100, 2) with it in survival
  hand "avaritia:$1"; tpp "$2.5" 100 4.5 180 30; c look-at block "$2" 100 2 >/dev/null
  c break "$2" 100 2 --timeout 60
}
r=$(use_tool infinity_pickaxe 20)
check "the World Breaker breaks stone" "$r" '"block":"minecraft:air"'
check "  and is not damaged (no damage, no durability)" "$(txt "data get entity @s SelectedItem")" '^[^{]*{count: 1, id: "avaritia:infinity_pickaxe"}$'
r=$(use_tool infinity_pickaxe 26)
t=$(echo "$r" | python3 -c 'import json, sys; print(json.load(sys.stdin).get("ticks", -1))')
within "the World Breaker mines Cosmic Neutronium (hardness 50) at once (efficiency 9999)" "$t" 0 3
r=$(use_tool infinity_shovel 22)
check "the Planet Eater digs dirt undamaged" "$(txt "data get entity @s SelectedItem")" '{count: 1, id: "avaritia:infinity_shovel"}$'
r=$(use_tool infinity_axe 24)
check "Nature's Ruin chops a log undamaged" "$(txt "data get entity @s SelectedItem")" '{count: 1, id: "avaritia:infinity_axe"}$'
nocheck "  (the break replies no durability for any of them)" "$r" "durability_left"
cmd "kill @e[type=item]"
# 1.7.10 attack damage over the player's 1: ItemSword 4 + material (INFINITY_SWORD -3, EMERALD 3); ItemTool
# pickaxe 2 + 6, spade 1 + 7, axe 3 + 20.
for p in "infinity_sword 2.0" "infinity_pickaxe 9.0" "infinity_shovel 9.0" "infinity_axe 24.0" "skull_sword 8.0" "infinity_bow 1.0"; do
  read -r -a q <<< "$p"; set -- "${q[@]}"; hand "avaritia:$1"; w 3
  same "attack damage with $1: $2" "$(attr attack_damage)" "$2"
done
cmd "clear @s"
# ArmorMaterial "infinity" {6, 16, 12, 6}; 26.3 caps the armour attribute at 30.
want=0
for p in "head helm 6" "chest chest 16" "legs pants 12" "feet shoes 6"; do
  read -r -a q <<< "$p"; set -- "${q[@]}"; cmd "item replace entity @s armor.$1 with avaritia:infinity_$2"; w 5
  want=$((want + $3)); cap=$want; [ $cap -gt 30 ] && cap=30
  same "armour with the set up to the $2: $want (shown $cap.0)" "$(attr armor)" "$cap.0"
done
same "no armour toughness (1.7 has none)" "$(attr armor_toughness)" "0.0"
same "no knockback resistance" "$(attr knockback_resistance)" "0.0"
cmd "clear @s"

echo "== the 12 singularities in a chest (tinted)"
cmd "gamemode survival"; cmd "setblock 30 100 2 minecraft:chest"; i=0
for s in iron gold lapis redstone quartz copper tin lead silver nickel enderium clay; do
  cmd "item replace block 30 100 2 container.$i with avaritia:${s}_singularity"; i=$((i + 1))
done
w 3; c options-set chatVisibility 2 >/dev/null
open_at 30 100 2; w 20; shot singularities-chest
same "the chest holds the 12" "$(c screen | python3 -c 'import json, sys; print(len([x for x in json.load(sys.stdin)["slots"] if x["slot"] >= 300 and (x.get("item") or "").endswith("_singularity")]))')" 12
c close >/dev/null; c options-set chatVisibility 0 >/dev/null; w 3

echo "== languages: every item's name in de_de, ru_ru and zh_cn (give's reply), tooltips on screen"
# The name each language file gives (en_us where it has none, as the game falls back), compared with what /give
# names; the screenshots show a hovered catalyst and Clay Singularity with their tooltip lines.
expect_names(){ python3 - "$1" <<'PY'
import json, os, sys
lang = sys.argv[1]
en = json.load(open("assets/avaritia/lang/en_us.json"))
own = json.load(open(f"assets/avaritia/lang/{lang}.json"))
for f in sorted(os.listdir("assets/avaritia/items")):
    i = f[:-5]
    kind = "block" if os.path.exists(f"assets/avaritia/blockstates/{i}.json") else "item"
    key = f"{kind}.avaritia.{i}"
    print(i, own.get(key, en.get(key, key)))
PY
}
hover_shot(){ # NAME: open the inventory and hover hotbar slot 1, screenshot
  c open-inventory >/dev/null; w 10
  read -r gx gy sx sy <<< "$(c ui | python3 -c '
import json, sys
d = json.load(sys.stdin); W, H = d["gui_size"]
s = next(x for x in d["widgets"] if x.get("id") == "slot-0")
print(int((W - 176) / 2 + 51), int((H - 166) / 2 + 40), int(s["bounds"][0] + 8), int(s["bounds"][1] + 8))')"
  c drag-at "$gx" "$gy" "$sx" "$sy" >/dev/null; w 20; shot "$1"; c close >/dev/null; w 3
}
for lang in en_us de_de ru_ru zh_cn; do
  c options-set lang "$lang" >/dev/null; w 60
  bad=""; n=0
  while read -r i name; do
    cmd "clear @s"; got=$(txt "give @s avaritia:$i" | sed -n 's/.*\[\(.*\)\].*/\1/p'); n=$((n + 1))
    [ "$got" = "$name" ] || bad="$bad $i=[$got]/[$name]"
  done <<< "$(expect_names "$lang")"
  same "$lang: the $n items are named as assets/avaritia/lang/$lang.json says" "${bad:-none}" none
  nocheck "$lang: no name is a raw key" "$bad" "item\.avaritia\.\|block\.avaritia\."
  cmd "clear @s"; cmd "item replace entity @s hotbar.0 with avaritia:infinity_catalyst"; hover_shot "tooltip-catalyst-$lang"
  cmd "item replace entity @s hotbar.0 with avaritia:clay_singularity"; hover_shot "tooltip-clay-$lang"
done
c options-set lang en_us >/dev/null; w 40; cmd "clear @s"
c save >/dev/null; w 10
shutdown

echo "== phase 2: craftingOnly = true (Grinder returns after the lattice, ingot and tables' recipes; no Mincer, no compressor)"
set_config craftingOnly true
launch
tpp 10.5 101 10.5; w 40
cmd "clear @s"; cmd "gamemode survival"
open_at 10 100 2
# The lattice and the Crystal Matrix Ingot come before Grinder's early return too: the Dire table stays reachable.
for r in diamond_lattice crystal_matrix_ingot double_craft triple_craft crafting_table_from_double_craft \
         double_craft_from_triple_craft dire_crafting; do
  grid_craft "craftingOnly: $r still crafts" 100 200 "$r"; cmd "clear @s"
done
for r in crystal_matrix neutron_nugget neutronium_gear infinity_block record_fragment; do
  grid_recipe "$r" | tail -n +2 | click_fill 100
  same "craftingOnly: $r is gone" "$(slot_of 200)" "- 0"
  c close >/dev/null; w 3; cmd "clear @s"; open_at 10 100 2
done
c close >/dev/null; w 3
# shellcheck disable=SC2086
open_at $DT creative
dire_try "craftingOnly: the Infinity Ingot's extreme recipe is gone" - infinity_ingot
dire_try "craftingOnly: the Mincer's stew is gone" - ultimate_stew
c close >/dev/null; w 3
K0="40 100 2"; cmd "setblock $K0 avaritia:neutronium_compressor"; cmd "item replace block $K0 container.0 with minecraft:iron_block 4"; w 20
nocheck "craftingOnly: the compressor takes no iron blocks (no recipe)" "$(txt "data get block $K0")" "Processing"
cmd "setblock $K0 minecraft:air"
c save >/dev/null; w 10
shutdown

echo "== phase 3: costMultiplier = -1, boringFood = true, a test data pack giving the empty material tags a member"
set_config costMultiplier -1 boringFood true
PACK=$GAME_DIR/saves/$WORLD/datapacks/avaritia_coverage_test
MEMBERS="c:storage_blocks/tin=minecraft:coal_block c:storage_blocks/lead=minecraft:dried_kelp_block c:storage_blocks/silver=minecraft:bone_block c:storage_blocks/nickel=minecraft:hay_block c:storage_blocks/enderium=minecraft:slime_block c:storage_blocks/steel=minecraft:honeycomb_block"
mkdir -p "$PACK/data/c/tags/item/storage_blocks"
echo '{"pack": {"description": "Avaritia coverage test: members for the material tags", "pack_format": 94, "min_format": 94, "max_format": 999}}' > "$PACK/pack.mcmeta"
for m in $MEMBERS; do t=${m%%=*}; echo "{\"replace\": false, \"values\": [\"${m#*=}\"]}" > "$PACK/data/c/tags/item/storage_blocks/${t##*/}.json"; done
launch
tpp 10.5 101 10.5; w 40
if ! say "datapack list enabled" | grep -q avaritia_coverage_test; then cmd "datapack enable \"file/avaritia_coverage_test\""; w 40; fi
check "the test data pack is enabled" "$(say "datapack list enabled")" avaritia_coverage_test
echo "-- every compressor recipe at cost 1 (one block, one singularity)"
X=0
for p in "iron minecraft:iron_block" "gold minecraft:gold_block" "lapis minecraft:lapis_block" "redstone minecraft:redstone_block" \
         "quartz minecraft:quartz_block" "copper minecraft:copper_block" "tin minecraft:coal_block" "lead minecraft:dried_kelp_block" \
         "silver minecraft:bone_block" "nickel minecraft:hay_block" "enderium minecraft:slime_block"; do
  read -r -a q <<< "$p"; set -- "${q[@]}"
  cmd "setblock $X 100 20 avaritia:neutronium_compressor"; cmd "item replace block $X 100 20 container.0 with $2 1"
  X=$((X + 2))
done
w 40; X=0
for p in iron gold lapis redstone quartz copper tin lead silver nickel enderium; do
  check "the compressor makes a $p singularity from one block" "$(txt "data get block $X 100 20 Items")" "count: 1, Slot: 1b, id: \"avaritia:${p}_singularity\""
  X=$((X + 2))
done
cmd "advancement revoke @s only avaritia:singularity"; cmd "clear @s"; cmd "gamemode survival"; w 3
same "advancement singularity revoked" "$(adv singularity)" 0
open_at 0 100 20
c click-slot 100001 shift >/dev/null; w 5
check "the Iron Singularity taken from the compressor" "$(c inventory)" '"avaritia:iron_singularity":1'
same "advancement singularity granted by it" "$(adv singularity)" 1
c close >/dev/null; w 3; cmd "clear @s"
echo "-- boringFood = true and the catalyst with every material"
# shellcheck disable=SC2086
open_at $DT creative
dire_try "boringFood: the plain Ultimate Stew (no Pile of Neutrons)" avaritia:ultimate_stew ultimate_stew_boring
dire_try "boringFood: the plain Cosmic Meatballs" avaritia:cosmic_meatballs cosmic_meatballs_boring
dire_try "boringFood: the Mincer's stew is gone" - ultimate_stew
dire_try "boringFood: the Mincer's meatballs are gone" - cosmic_meatballs
dire_try "every material on and in its tag: the catalyst takes all six singularities and a steel block" avaritia:infinity_catalyst infinity_catalyst
check "  (the layout had the Tin Singularity and the steel member)" "$(layout infinity_catalyst | tr '\n' ' ')" "tin_singularity.*honeycomb_block"
dire_try "  without the Tin Singularity: nothing" - infinity_catalyst skip=avaritia:tin_singularity
dire_try "  without the steel block: nothing" - infinity_catalyst skip=minecraft:honeycomb_block
c close >/dev/null; w 3
c save >/dev/null; w 10
shutdown

echo "== phase 4: tin, silver, lead, steel, nickel and enderium off (cost 1, the data pack still there)"
set_config costMultiplier -1 tin false silver false lead false steel false nickel false enderium false
launch
tpp 10.5 101 10.5; w 40
X=0
for p in "copper minecraft:copper_block" "tin minecraft:coal_block" "lead minecraft:dried_kelp_block" "silver minecraft:bone_block" "nickel minecraft:hay_block" "enderium minecraft:slime_block"; do
  read -r -a q <<< "$p"; set -- "${q[@]}"
  cmd "setblock $X 100 24 avaritia:neutronium_compressor"; cmd "item replace block $X 100 24 container.0 with $2 1"
  X=$((X + 2))
done
w 40; X=0
for p in copper tin lead silver nickel enderium; do
  k=$(txt "data get block $X 100 24")
  if [ $p = copper ]; then check "copper still on: a copper singularity" "$k" "avaritia:copper_singularity"
  else nocheck "$p = false: its block makes nothing" "$k" "_singularity"; fi
  X=$((X + 2))
done
# shellcheck disable=SC2086
open_at $DT creative
dire_try "the six off: the catalyst without their singularities and the steel block" avaritia:infinity_catalyst infinity_catalyst
dire_try "  with a Tin Singularity added: nothing" - infinity_catalyst add=avaritia:tin_singularity
c close >/dev/null
shutdown

echo "RESULT pass=$pass fail=$fail skip=$skips"
[ "$fail" -eq 0 ]
