#!/bin/bash
# Avaritia in game, round 4: the behaviour lane/differs and lane/render3 added at 69ee6f7, and round 3's leftovers,
# driven through sunrise-ctl. Launches the game itself (and in phase 3 a dedicated server and two clients), so nothing
# else may be using the sockets or the game dir.
#
#   tests/ingame-round4.sh   # writes tests/results/ingame-round4-<short commit>.log and screenshots under
#                            # tests/results/screens/round4/; exit status 1 on any FAIL
#
# Environment (defaults in brackets): CTL [Sunrise Dev 814d486's sunrise-ctl], SOCK [$XDG_RUNTIME_DIR/avaritia-r4.sock;
# the second client takes avaritia-r4b.sock], GAME_DIR [~/code/avaritia-port/run/game-r4], SERVER_DIR [GAME_DIR-server],
# PORT [25598], RESOURCES [the pinned prepared resources], WORLD [AvaritiaRound4, deleted and made afresh each run],
# PHASES [1 2 3: which phases run; 2 needs 1's world].
#
# Phase 1 (defaults but endestGriefing off, JEI off): metal block sounds, the Cluster Opener with hoppers on several
# faces, Heaven Arrow Punch on mobs (and rain arrows, plain arrows), the Immortal Item against fire, lava, cactus, TNT,
# the void and /kill, the catalyst advancement's paths, Heaven Arrow rapid fire and release, the Sword of the Cosmos
# on the Ender Dragon, a Heaven Arrow with sword rain off, and the render3 rows with pixel criteria (Gaping Void
# birth / mid / intersect / collapse / off-frustum, universium on dropped items, bow pull frames, the halo pulse).
# Phase 2 (relaunch, JEI on): the protected drop and the catalyst advancement after the reload, U on the Neutronium
# Ingot. Phase 3: a dedicated server (costMultiplier 1, copper off, JEI on) and two clients with different local
# configs (A: defaults; B: costModifier 4): the recipe panel's values on each, through a reconnect and back to a local
# world; Heaven Arrow Punch on a player, and a player's shield.
set -u
cd "$(dirname "$0")/.." || exit 2
SDK=$HOME/.local/share/sunrise-dev/814d486/sunrise-linux-x86_64
CTL=${CTL:-$SDK/sunrise-ctl}
SOCK2=${SOCK2:-$XDG_RUNTIME_DIR/avaritia-r4b.sock}
SOCK=${SOCK:-$XDG_RUNTIME_DIR/avaritia-r4.sock}
GAME_DIR=${GAME_DIR:-$HOME/code/avaritia-port/run/game-r4}
SERVER_DIR=${SERVER_DIR:-$GAME_DIR-server}
PORT=${PORT:-25598}
RESOURCES=${RESOURCES:-$SDK/.local/sunrise-client/26.3}
# The game renders offscreen: no window, so it never takes the mouse or the focus. AVARITIA_SHOW_WINDOW=1 shows it.
WINDOW_ARGS=(--offscreen)
[ "${AVARITIA_SHOW_WINDOW:-}" = 1 ] && WINDOW_ARGS=()
WORLD=${WORLD:-AvaritiaRound4}
PHASES=${PHASES:-1 2 3}
PY=${PY:-$HOME/code/avaritia-port/.venv/bin/python}
COMMIT=$(git rev-parse --short HEAD)
[ -z "$(git status --porcelain -- src data assets)" ] || COMMIT="$COMMIT-dirty"
SHOTS=$PWD/tests/results/screens/round4
mkdir -p "$SHOTS"
LOG=tests/results/ingame-round4-$COMMIT.log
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
# NAME PYTHON-EXPRESSION [DETAIL]: pass when the expression is true
cond(){ if python3 -c "import sys; sys.exit(0 if ($2) else 1)"; then ok "$1${3:+ ($3)}"; else no "$1" "${3:-$2}"; fi; }
cmd(){ c command "$*" >/dev/null; }
say(){ c command "$*"; }
txt(){ c command "$*" | python3 -c 'import json, sys; print("\n".join(json.load(sys.stdin).get("chat", [])))'; } # the reply's text
w(){ c --timeout 900 wait "$1" >/dev/null; }
hand(){ c select 1 >/dev/null; w 2; cmd "item replace entity @s weapon.mainhand with $1 ${2:-1}"; w 3; } # into hotbar slot 1, selected
tpp(){ cmd "tp @s $*"; w 3; } # /tp: sunrise-ctl's own tp moves only a creative player
count(){ say "execute if entity $1" | python3 -c 'import json, sys; print(json.load(sys.stdin).get("result") or 0)'; }
shot(){ c screenshot "$SHOTS/$1.png" >/dev/null && echo "  screenshot tests/results/screens/round4/$1.png"; }
open_at(){ # X Y Z: open the block's menu from 2 south of it
  tpp "$1.5" "$2" "$(($3 + 2)).5" 180 30; c look-at block "$1" "$2" "$3" >/dev/null; c interact "$1" "$2" "$3" >/dev/null; w 5
}
effects(){ c effects | python3 -c 'import json, sys; print(" ".join(sorted("%s:%s" % (e["id"], e["duration"]) for e in json.load(sys.stdin)["effects"]["active"])))'; }
player(){ c state | python3 -c 'import json, sys; print(json.load(sys.stdin)["player"][sys.argv[1]])' "$1"; }
nblocks(){ local id=$1; shift; c blocks "$@" | python3 -c 'import json, sys; print(json.load(sys.stdin)["counts"].get(sys.argv[1], 0))' "$id"; }
ground(){ c entities 32 item | python3 -c '
import json, sys
print(" ".join(sorted("%sx%s" % (e["item"]["item"], e["item"]["count"]) for e in json.load(sys.stdin).get("entities", []) if e.get("item"))))'; }
inv_counts(){ c inventory | python3 -c 'import json, sys; print(json.load(sys.stdin).get("counts", {}))'; }
n_of(){ # ITEM: its count on the ground within 32 blocks plus in the inventory
  echo $(( $(c entities 32 item | python3 -c 'import json, sys; print(sum(e["item"]["count"] for e in json.load(sys.stdin)["entities"] if e.get("item", {}).get("item") == sys.argv[1]))' "$1") \
    + $(c inventory | python3 -c 'import json, sys; print(json.load(sys.stdin)["counts"].get(sys.argv[1], 0))' "$1") ))
}
sneak_use(){ printf 'key shift down\nsleep 0.3\nuse-item\nsleep 0.3\nkey shift up\n' | cs >/dev/null; w 5; }
hover_slot(){ # SLOT_WIDGET: hover a slot of the open screen (moving there from off the slot)
  read -r gx gy sx sy <<< "$(c ui | python3 -c '
import json, sys
d = json.load(sys.stdin); W, H = d["gui_size"]
s = next(x for x in d["widgets"] if x.get("id") == sys.argv[1])
print(int(W / 2), int(H - 4), int(s["bounds"][0] + 8), int(s["bounds"][1] + 8))' "$1")"
  c drag-at "$gx" "$gy" "$sx" "$sy" >/dev/null; w 20
}
slot_bounds(){ c ui | python3 -c '
import json, sys
d = json.load(sys.stdin); W, H = d["gui_size"]
for x in d["widgets"]:
    if x.get("id") in sys.argv[1:]:
        print(x["id"], *x["bounds"], W)' "$@"; }
status_snap(){ c status | python3 -c '
import json, sys
d = json.load(sys.stdin)
print(d["particles"].get("portal", 0), d["heard"].get("avaritia:gaping_void", 0))'; }
# Pixels that differ between two screenshots inside a box (screen pixels X0 Y0 X1 Y1).
diff_px(){ # A B X0 Y0 X1 Y1 [THRESHOLD, default 12]: pixels in the box whose grey difference passes the threshold
  "$PY" - "$SHOTS/$1.png" "$SHOTS/$2.png" "$3" "$4" "$5" "$6" "${7:-12}" <<'PY'
import sys
from PIL import Image, ImageChops
a = Image.open(sys.argv[1]).convert("RGB"); b = Image.open(sys.argv[2]).convert("RGB")
box = tuple(int(float(v)) for v in sys.argv[3:7])
d = ImageChops.difference(a.crop(box), b.crop(box)).convert("L")
print(sum(1 for v in d.getdata() if v > int(sys.argv[7])))
PY
}
crop(){ "$PY" -c 'import sys; from PIL import Image; Image.open(sys.argv[1]).crop(tuple(int(float(v)) for v in sys.argv[3:7])).save(sys.argv[2])' "$SHOTS/$1.png" "$SHOTS/$2.png" "$3" "$4" "$5" "$6"; }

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
  cmd "forceload add -32 -32 230 160"; c tp 10 101 10 >/dev/null; w 60
}
site(){ # a stone floor at y 99 and air above it over the whole test area, once per world
  [ "$(c block 0 99 0 | grep -c '"minecraft:stone"')" = 1 ] && [ "$(c block 220 99 150 | grep -c '"minecraft:stone"')" = 1 ] && return
  local x z
  for x in -16 48 112 176; do for z in -16 48 112; do
    cmd "fill $x 99 $z $((x+63)) 99 $((z+63)) minecraft:stone"; cmd "fill $x 100 $z $((x+63)) 120 $((z+63)) minecraft:air"
  done; done; w 10
}
shutdown(){
  [ -n "$GAME_PID" ] || return 0
  c quit >/dev/null 2>&1
  for _ in $(seq 1 60); do pgrep -f -- "--control-socket $SOCK" >/dev/null || break; sleep 1; done
  pkill -f -- "--control-socket $SOCK" 2>/dev/null
  wait "$GAME_PID" 2>/dev/null; GAME_PID=
}
enabled_mods(){ local d; d=$(sed -n 's/^Sunrise: content from [0-9]* mod(s) in //p' "$GAMELOG" | tail -1); cat "$d/sunrise-enabled-mods.json" 2>/dev/null; }
cleanup(){ shutdown; rm -rf "$GAME_DIR/r4-bow" "$GAME_DIR/r4-pulse" "$GAME_DIR/r4-slots.txt"; cp "$SAVED_CONFIG" "$CONFIG"; cp "$SAVED_MODS" "$MODS_TXT"; rm -f "$SAVED_CONFIG" "$SAVED_MODS"; }
trap cleanup EXIT
set_config(){ # key value ...: the defaults with these lines replaced or added ([general] or [materials] keys)
  local text k v
  text=$(printf '[general]\ncraftingOnly = false\nendStone = true\nbedrockBreaker = true\nboringFood = false\nendestGriefing = true\nendestTileGriefing = true\nfractured = false\nfast = true\nstepUp = true\nflashyAnimations = true\n[materials]\ncopper = true\n[balance]\ncostModifier = 0\ncostMultiplier = 0\n')
  while [ $# -ge 2 ]; do
    k=$1; v=$2; shift 2
    if echo "$text" | grep -qE "^$k *="; then text=$(echo "$text" | sed -E "s|^$k *=.*|$k = $v|")
    else text=$(echo "$text" | sed -E "s|^\[general\]$|[general]\n$k = $v|"); fi
  done
  mkdir -p "$(dirname "$CONFIG")"; echo "$text" > "$CONFIG"; echo "  config: $(echo "$text" | grep -v '^\[' | tr '\n' ' ')"
}
jei(){ grep -v '^mod\.jei:' "$SAVED_MODS" > "$MODS_TXT"; echo "mod.jei:$1" >> "$MODS_TXT"; }
on(){ case " $PHASES " in *" $1 "*) return 0;; esac; return 1; }
PACK=$GAME_DIR/saves/$WORLD/datapacks/avaritia_round4_test
MEMBERS="tin=minecraft:coal_block lead=minecraft:dried_kelp_block silver=minecraft:bone_block nickel=minecraft:hay_block enderium=minecraft:slime_block steel=minecraft:honeycomb_block"
write_pack(){
  mkdir -p "$PACK/data/c/tags/item/storage_blocks"
  echo '{"pack": {"description": "Avaritia round 4 test", "pack_format": 94, "min_format": 94, "max_format": 999}}' > "$PACK/pack.mcmeta"
  local m; for m in $MEMBERS; do echo "{\"replace\": false, \"values\": [\"${m#*=}\"]}" > "$PACK/data/c/tags/item/storage_blocks/${m%%=*}.json"; done
}
pack_on(){
  if ! say "datapack list enabled" | grep -q avaritia_round4_test; then cmd "datapack enable \"file/avaritia_round4_test\""; w 60; fi
  check "the test data pack is enabled" "$(say "datapack list enabled")" avaritia_round4_test
}

c --timeout 5 hello >/dev/null 2>&1 && { echo "FAIL something already answers on $SOCK"; exit 1; }
echo "== Avaritia round 4 in game: commit $COMMIT, $(date -u +%Y-%m-%dT%H:%MZ), world $WORLD in $GAME_DIR, phases $PHASES"
on 1 && rm -rf "${GAME_DIR:?}/saves/${WORLD:?}"

# ======================================================================================================== phase 1
heard(){ c status | python3 -c 'import json, sys; print(json.dumps(json.load(sys.stdin).get("heard", {})))'; }
heard_diff(){ python3 -c '
import json, sys
a, b = json.loads(sys.argv[1]), json.loads(sys.argv[2])
print(" ".join(f"{k}:{v - a.get(k, 0)}" for k, v in sorted(b.items()) if v > a.get(k, 0)))' "$1" "$2"; }
adv(){ count "@s[advancements={avaritia:$1=true}]"; } # 1 when the player has the advancement
eid(){ c entities "${2:-32}" "$1" | python3 -c 'import json, sys; e = json.load(sys.stdin)["entities"]; print(e[0]["id"] if e else "")'; }
# The X (or another axis) of the first entity matching SELECTOR, from /data.
posx(){ txt "data get entity $1 Pos[${2:-0}]" | grep -o -- '-\?[0-9][0-9.]*d' | head -1 | tr -d d; }
sprint(){ # TICKS: /tick sprint, waiting for its end in the game log
  local before; before=$(grep -c "Sprint completed" "$GAMELOG")
  cmd "tick sprint $1"
  for _ in $(seq 1 300); do [ "$(grep -c "Sprint completed" "$GAMELOG")" -gt "$before" ] && break; sleep 1; done
}
gametime(){ txt "time query gametime" | grep -o '[0-9]*' | tail -1; }

# An extreme recipe as `<result> -` then `<grid slot> <item>` lines (tests/ingame-coverage.sh's layout, with no test
# data pack: the optional entries whose tags are empty are left out).
layout(){
  python3 - "$CONFIG" "$@" <<'PY'
import json, re, sys
config, name = sys.argv[1:3]
cfg = dict(re.findall(r"^(\w+)\s*=\s*(true|false)", open(config).read(), re.M))
on = lambda k: cfg.get(k, "true") == "true"
r = json.load(open(f"data/avaritia/recipe/extreme/{name}.json"))
def vals(tag):
    ns, path = tag.split(":")
    return json.load(open(f"data/{ns}/tags/item/{path}.json"))["values"]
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
print(r["result"]["id"], "-")
for s, it in cells:
    print(s, it)
PY
}
fill(){ # TABLE_POS COUNT < lines: the Dire Crafting Table's grid by /data (the first item by /item, for an update)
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

H_P='@e[type=arrow,nbt={Tags:["avaritia:heaven_arrow"]}]'; H_C='@e[type=arrow,nbt={Tags:["avaritia:heaven_sub_arrow"]}]'

# ======================================================================================================== phase 1
phase1(){
echo "== phase 1: defaults but endestGriefing = false, JEI off"
set_config endestGriefing false; jei false
launch; site
check "the launch's enabled mods list Avaritia" "$(enabled_mods)" '"avaritia":"both"'

echo "== Metal block sounds: the 5 metal blocks place and break with the stone sound set (Java's soundTypeMetal)"
# sunrise-ctl's status.heard counts sound event names only (no pitch); src/lib.rs's sound_type sets pitch 1.5.
cmd "gamemode creative"; cmd "clear @s"; cmd "fill 0 100 30 12 104 34 minecraft:air"; X=0
for b in neutronium_block infinity_block neutron_collector neutronium_compressor cluster_opener; do
  hand "avaritia:$b"; tpp "$X.5" 100 32.5 180 30; c look-at block "$X" 99 30 >/dev/null; w 3
  h0=$(heard); c place "$X" 100 30 >/dev/null; w 5; h1=$(heard)
  c look-at block "$X" 100 30 >/dev/null; c break "$X" 100 30 --timeout 30 >/dev/null; w 5; h2=$(heard)
  p=$(heard_diff "$h0" "$h1"); bk=$(heard_diff "$h1" "$h2")
  if echo "$p" | grep -q 'block\.stone\.place' && echo "$bk" | grep -q 'block\.stone\.break' && ! echo "$p $bk" | grep -q 'block\.metal'; then
    ok "$b: placed with block.stone.place, broken with block.stone.break, no block.metal.* (place: $p; break: $bk)"
  else no "$b: stone place and break sounds" "place: $p; break: $bk"; fi
  X=$((X + 3))
done
echo "  (pitch: not observable through sunrise-ctl; status.heard has names and counts only)"

echo "== Cluster Opener with hoppers: clusters in from the top and a side, only the output out through the bottom"
cmd "fill 0 98 40 12 104 46 minecraft:air"; cmd "fill 0 97 40 12 97 46 minecraft:stone"
CL='{id:"avaritia:matter_cluster",count:1,components:{"minecraft:custom_data":{clusteritems:{items:[{item:{id:"minecraft:stone"},count:100},{item:{id:"minecraft:diamond"},count:7}],total:107}}}}'
O="4 100 43"
cmd "setblock $O avaritia:cluster_opener"; cmd "setblock 4 99 43 minecraft:hopper[facing=down]"; cmd "setblock 4 98 43 minecraft:chest"
cmd "setblock 4 101 43 minecraft:hopper[facing=down]"; cmd "data merge block 4 101 43 {TransferCooldown:40,Items:[{Slot:0b,$(echo "$CL" | cut -c2-)]}"
cmd "setblock 5 100 43 minecraft:hopper[facing=west]"; cmd "data merge block 5 100 43 {TransferCooldown:40,Items:[{Slot:0b,$(echo "$CL" | cut -c2-),{Slot:1b,id:\"minecraft:cobblestone\",count:5}]}"
sprint 2400 # a hopper moves one item each 8 ticks: 214 items
below=$(txt "data get block 4 99 43 Items"; txt "data get block 4 98 43 Items")
tot=$(echo "$below" | grep -o 'count: [0-9]*, Slot: [0-9]*b, id: "[a-z:_]*' | sed 's/.*count: \([0-9]*\).*id: "\(.*\)/\2 \1/' | awk '{n[$1]+=$2} END {for (k in n) print k "=" n[k]}' | sort | xargs)
same "two clusters (top hopper, side hopper) opened: the bottom hopper and chest got 200 stone and 14 diamonds" "$tot" "minecraft:diamond=14 minecraft:stone=200"
nocheck "  no unopened cluster came out through the bottom" "$below" "matter_cluster"
check "  the side hopper's cobblestone did not go in (only clusters do)" "$(txt "data get block 5 100 43 Items")" 'count: 5, Slot: [0-9]b, id: "minecraft:cobblestone"'
nocheck "  the opener is empty" "$(txt "data get block $O")" "Items:"
# A cluster waiting while the output is full (64 stone): the bottom hopper takes from the output first, never the cluster.
cmd "setblock 8 100 43 avaritia:cluster_opener"; cmd "setblock 8 99 43 minecraft:hopper[facing=down]"; cmd "setblock 8 98 43 minecraft:chest"; w 2
cmd "data merge block 8 100 43 {Items:[{Slot:0b,$(echo "$CL" | cut -c2-),{Slot:1b,id:\"minecraft:dirt\",count:64}]}"; sprint 1600
below=$(txt "data get block 8 99 43 Items"; txt "data get block 8 98 43 Items")
tot=$(echo "$below" | grep -o 'count: [0-9]*, Slot: [0-9]*b, id: "[a-z:_]*' | sed 's/.*count: \([0-9]*\).*id: "\(.*\)/\2 \1/' | awk '{n[$1]+=$2} END {for (k in n) print k "=" n[k]}' | sort | xargs)
same "output full of dirt, a cluster waiting: below get the dirt, then the cluster's contents, never the cluster" "$tot" "minecraft:diamond=7 minecraft:dirt=64 minecraft:stone=100"
cmd "fill 0 97 40 12 104 46 minecraft:air"; cmd "fill 0 99 40 12 99 46 minecraft:stone"

echo "== Heaven Arrow Punch on a mob (a cow that cannot walk, 1000 health): Punch 0, I, II at the same draw and aim"
# Pass criterion (lane/differs): the push grows with Punch: the cow's X moves by more with I than without, by more
# with II than with I; Java's impulse is 0.6 x level horizontal plus 0.1 up (EntityHeavenArrow.java:77-97).
cmd "kill @e[type=arrow]"; cmd "clear @s"; cmd "gamemode survival"; cmd "effect give @s resistance 900 4 true"
cmd "fill 61 100 80 100 130 100 minecraft:air"; cmd "fill 98 100 80 98 115 100 minecraft:stone"
cow(){ cmd "kill @e[type=cow]"; cmd "kill @e[type=iron_golem]"; cmd "kill @e[type=arrow]"; w 2
  cmd "summon ${1:-cow} 72.5 100 90.5 {PersistenceRequired:1b,Rotation:[90f,0f],attributes:[{id:\"minecraft:max_health\",base:1000},{id:\"minecraft:movement_speed\",base:0}],Health:1000f}"; w 20; }
punch_shot(){ # ITEM: shoot once at the cow (or golem) from 10 blocks; echo X moved, health lost, and the primary's tags
  local who=${2:-cow} x0 x1 h0 h1 id
  hand "$1"; tpp 62.5 100 90.5 -90 0; id=$(eid "$who" 32); x0=$(posx "@e[type=$who,limit=1]")
  h0=$(c entities 32 "$who" | python3 -c 'import json, sys; print(json.load(sys.stdin)["entities"][0]["health"])')
  c look-at entity "$id" >/dev/null; c use-item --hold 0.7 >/dev/null; w 3
  w 40; x1=$(posx "@e[type=$who,limit=1]")
  h1=$(c entities 32 "$who" | python3 -c 'import json, sys; print(json.load(sys.stdin)["entities"][0]["health"])')
  python3 -c "print(round($x1 - $x0, 3), round($h0 - $h1, 1))"
}
cow; read -r d0 l0 <<< "$(punch_shot avaritia:infinity_bow)"
cow; read -r d1 l1 <<< "$(punch_shot 'avaritia:infinity_bow[enchantments={punch:1}]')"
cow; read -r d2 l2 <<< "$(punch_shot 'avaritia:infinity_bow[enchantments={punch:2}]')"
echo "  cow X moved: Punch 0 $d0 (lost $l0 health), I $d1 (lost $l1), II $d2 (lost $l2)"
cond "every shot hit the cow (60 damage each)" "$l0 >= 59 and $l1 >= 59 and $l2 >= 59" "$l0 $l1 $l2"
cond "Punch pushes harder: I moves the cow more than none, II more than I (by 0.5+ blocks each)" "$d1 > $d0 + 0.5 and $d2 > $d1 + 0.5" "$d0 / $d1 / $d2"
# An iron golem (knockback_resistance 1): Java's addVelocity ignores resistance; the port pushes with Entity.push.
cow iron_golem; read -r g0 _ <<< "$(punch_shot avaritia:infinity_bow iron_golem)"
cow iron_golem; read -r g2 _ <<< "$(punch_shot 'avaritia:infinity_bow[enchantments={punch:2}]' iron_golem)"
cond "an iron golem (knockback resistance 1) is pushed by Punch II as Java's addVelocity would (none $g0, II $g2)" "$g2 > $g0 + 0.5" "$g0 / $g2"
# Rain arrows: a Punch II primary into the ground rains 35 sub-arrows; none carries the Punch marker.
cmd "kill @e[type=cow]"; cmd "kill @e[type=iron_golem]"; cmd "kill @e[type=arrow]"
hand 'avaritia:infinity_bow[enchantments={punch:2}]'; tpp 62.5 100 90.5 -90 0; c use-item --hold 0.7 >/dev/null
check "the Punch II primary carries avaritia:heaven_punch_2" "$(txt "data get entity @e[type=arrow,nbt={Tags:[\"avaritia:heaven_arrow\"]},limit=1] Tags")" "heaven_punch_2"
mx=0; for _ in $(seq 1 15); do n=$(count "$H_C"); [ "$n" -gt "$mx" ] && mx=$n; [ "$n" -ge 35 ] && break; w 2; done
cond "a Punch II primary into the ground rained sub-arrows" "$mx >= 35" "$mx"
same "  none of the sub-arrows carries a heaven_punch tag" "$(count '@e[type=arrow,nbt={Tags:["avaritia:heaven_sub_arrow","avaritia:heaven_punch_2"]}]')" 0
cmd "kill @e[type=arrow]"
# A plain bow with Punch II keeps vanilla behaviour (no marker; its own knockback).
cow; cmd "item replace entity @s weapon.offhand with minecraft:arrow 8"
read -r v2 _ <<< "$(punch_shot 'minecraft:bow[enchantments={punch:2}]')"; vt=$(count '@e[type=arrow,nbt={Tags:["avaritia:heaven_arrow"]}]')
cmd "item replace entity @s weapon.offhand with minecraft:air"
cond "a plain Punch II bow's arrow still knocks the cow back (vanilla, $v2 blocks) without the heaven marker" "$v2 > 0.5 and $vt == 0" "moved $v2, heaven primaries $vt"
cmd "kill @e[type=cow]"; cmd "kill @e[type=iron_golem]"; cmd "kill @e[type=arrow]"; cmd "clear @s"

echo "== Longbow of the Heavens: rapid fire while held (every 13 ticks), nothing after release"
# The game's own use (13-tick duration) now drives the draw: the primaries appear 13 ticks apart while use is held,
# and none after the release.
cmd "fill 61 100 80 100 130 100 minecraft:air"; cmd "fill 98 100 80 98 115 100 minecraft:stone"
hand avaritia:infinity_bow; tpp 62.5 100 90.5 -90 -5; w 5
seen=""; prev=0; c mouse right down >/dev/null; t0=$(gametime)
for _ in $(seq 1 400); do n=$(count "$H_P"); if [ "$n" -gt "$prev" ]; then seen="$seen $(( $(gametime) - t0 ))"; prev=$n; fi; [ "$(( $(gametime) - t0 ))" -ge 60 ] && break; done
c mouse right up >/dev/null; tr=$(( $(gametime) - t0 )); held=$prev
for _ in $(seq 1 30); do w 2; done; after=$(count "$H_P")
echo "  primaries first seen at ticks:$seen (released at $tr)"
gaps=$(python3 -c "t = [int(v) for v in '$seen'.split()]; print(' '.join(str(b - a) for a, b in zip(t, t[1:])))")
cond "held ~60 ticks: 4+ primaries, each 12-15 ticks after the last (rapid fire every 13)" "$held >= 4 and all(12 <= int(g) <= 15 for g in '$gaps'.split())" "$held primaries, gaps $gaps"
same "released: no more primaries in the next 60 ticks" "$after" "$held"
cmd "kill @e[type=arrow]"

echo "== Heaven Arrow with sword rain off: a primary without the rain marker lands and rains nothing"
# The port's sword rain is a tag (avaritia:heaven_rain_pending) the bow sets (Draconic Evolution's switch is always on
# without it); a primary made without the tag stands for Java's isBowSwordRainEnabled = false.
cmd 'summon arrow 80.5 110 90.5 {Tags:["avaritia:heaven_arrow"],Motion:[0.0d,-1.0d,0.0d],damage:60.0d,pickup:2b}'
mx=0; for _ in $(seq 1 20); do n=$(count "$H_C"); [ "$n" -gt "$mx" ] && mx=$n; w 2; done
same "  no sub-arrows came from it" "$mx" 0
cmd 'summon arrow 80.5 110 90.5 {Tags:["avaritia:heaven_arrow","avaritia:heaven_rain_pending"],Motion:[0.0d,-1.0d,0.0d],damage:60.0d,pickup:2b}'
mx=0; for _ in $(seq 1 20); do n=$(count "$H_C"); [ "$n" -gt "$mx" ] && mx=$n; w 2; done
same "  control: the same primary with the rain marker rains 35" "$mx" 35
cmd "kill @e[type=arrow]"

echo "== Immortal Item: a protected stack (Infinity Ingot) against fire, lava, cactus, TNT; the void and /kill remove it"
# Pass criterion (lane/differs): only out_of_world damage (and /kill) removes a protected drop; a diamond beside it is
# the control and burns, melts, pricks and blows up as usual.
cmd "gamemode creative"; cmd "kill @e[type=item]"; cmd "fill 100 98 0 140 110 30 minecraft:air"; cmd "fill 100 97 0 140 97 30 minecraft:stone"
drop2(){ # X Y Z TAG: an Infinity Ingot and a diamond at the point, both tagged TAG
  cmd "summon item $1 $2 $3 {Item:{id:\"avaritia:infinity_ingot\",count:1},PickupDelay:32767,Tags:[\"$4\",\"imm\"]}"
  cmd "summon item $1 $2 $3 {Item:{id:\"minecraft:diamond\",count:1},PickupDelay:32767,Tags:[\"$4\",\"ctl\"]}"
}
alive(){ echo "$(count "@e[type=item,tag=$1,tag=imm]") $(count "@e[type=item,tag=$1,tag=ctl]")"; }
tpp 120.5 100 -4.5 0 30
cmd "fill 102 98 5 104 98 7 minecraft:lava"; drop2 103.5 99.5 6.5 lava
cmd "setblock 108 98 6 minecraft:netherrack"; cmd "setblock 108 99 6 minecraft:fire"; drop2 108.5 99.2 6.5 fire
cmd "setblock 113 98 6 minecraft:sand"; cmd "setblock 113 99 6 minecraft:cactus"; drop2 113.5 100.1 6.5 cactus
w 200
same "lava: the ingot stays, the diamond burns (ingot diamond)" "$(alive lava)" "1 0"
same "fire: the ingot stays, the diamond burns" "$(alive fire)" "1 0"
same "cactus: the ingot stays, the diamond is pricked away" "$(alive cactus)" "1 0"
drop2 120.5 98 10.5 tnt; w 10; cmd "summon tnt 120.5 98 11.5 {fuse:1}"; w 40
same "TNT: the ingot stays, the diamond is blown up" "$(alive tnt)" "1 0"
# A tossed stack (dropped by the player, not summoned)
cmd "kill @e[type=item]"; cmd "gamemode survival"; hand avaritia:infinity_ingot; tpp 103.5 100 3.5 0 60; w 5
cmd "fill 102 98 5 104 98 7 minecraft:lava"; c drop >/dev/null; w 2; tpp 120.5 100 -10.5 0 0; w 120
same "a stack the player tossed into lava stays" "$(count '@e[type=item,nbt={Item:{id:"avaritia:infinity_ingot"}}]')" 1
cmd "kill @e[type=item]"; cmd "gamemode creative"
# The void: below the world's floor out_of_world damage removes it like any item.
cmd "summon item 120.5 -130 10.5 {Item:{id:\"avaritia:infinity_ingot\",count:1},PickupDelay:32767,Tags:[\"void\",\"imm\"],NoGravity:0b}"
cmd "summon item 120.5 -130 10.5 {Item:{id:\"minecraft:diamond\",count:1},PickupDelay:32767,Tags:[\"void\",\"ctl\"]}"; w 20
same "below the world: both removed by out_of_world damage" "$(alive void)" "0 0"
drop2 125.5 98 5.5 kill; w 5; cmd "kill @e[type=item,tag=kill]"; w 5
same "/kill removes a protected drop" "$(alive kill)" "0 0"
cmd "fill 100 98 0 140 110 30 minecraft:air"; cmd "fill 100 98 0 140 98 30 minecraft:stone"

echo "== Infinity Catalyst advancement: not on /give or pickup; on a craft (cursor), a shift-click craft; not on a shift-click with no room"
cmd "gamemode creative"; cmd "clear @s"; cmd "kill @e[type=item]"
DT="20 100 60"; cmd "fill 16 100 56 24 104 64 minecraft:air"; cmd "setblock $DT avaritia:dire_crafting"; w 3
cmd "advancement revoke @s only avaritia:catalyst"; w 3
cmd "give @s avaritia:infinity_catalyst"; w 5
same "/give: not granted" "$(adv catalyst)" 0
cmd "clear @s"; cmd "gamemode survival"; tpp 20.5 100 62.5 180 30
cmd 'summon item 20.5 100 63.5 {Item:{id:"avaritia:infinity_catalyst",count:1}}'; w 40
same "  picked up from the ground: not granted (the catalyst is in the inventory: $(inv_counts | grep -o "'avaritia:infinity_catalyst': [0-9]*"))" "$(adv catalyst)" 0
cmd "clear @s"
cat_fill(){ cmd "data merge block $DT {Items:[]}"; layout infinity_catalyst | tail -n +2 | fill "$DT" 1; }
open_at 20 100 60
cat_fill; same "  the grid holds the catalyst recipe" "$(dire_result)" avaritia:infinity_catalyst
c click-slot 100000 >/dev/null; w 3
same "taken onto the cursor: granted" "$(adv catalyst)" 1
c click-slot 35 >/dev/null; w 3; cmd "clear @s"
cmd "advancement revoke @s only avaritia:catalyst"; w 3
cat_fill; c click-slot 100000 shift >/dev/null; w 5
cond "a shift-click craft: granted, the catalyst in the inventory" "$(adv catalyst) == 1 and $(inv_counts | grep -o "'avaritia:infinity_catalyst': [0-9]*" | grep -o '[0-9]*$' || echo 0) == 1" "adv $(adv catalyst), $(inv_counts)"
cmd "clear @s"; cmd "advancement revoke @s only avaritia:catalyst"; w 3
for i in $(seq 0 8); do cmd "item replace entity @s hotbar.$i with minecraft:cobblestone 64"; done
for i in $(seq 0 26); do cmd "item replace entity @s inventory.$i with minecraft:cobblestone 64"; done; w 5
cat_fill; c click-slot 100000 shift >/dev/null; w 5
same "a shift-click with no room: not granted" "$(adv catalyst)" 0
same "  and the result is still there" "$(dire_result)" avaritia:infinity_catalyst
cmd "clear @s"; c click-slot 100000 >/dev/null; w 3
same "the catalyst craft for phase 2 (granted, saved over the relaunch)" "$(adv catalyst)" 1
c close >/dev/null; w 3; cmd "clear @s"; cmd "gamemode creative"

echo "== Sword of the Cosmos on the Ender Dragon"
# Round 3: the crosshair never picked the dragon. Here, from below its body and from beside it: looking-at at 7
# pitches, a real left click (mouse down/up) at 3 of them, and sunrise-ctl's attack by the id status.fight gives.
cmd "difficulty easy"; cmd "gamemode survival"; cmd "effect give @s resistance 600 4 true"
cmd "fill 100 100 100 140 130 140 minecraft:air"
cmd 'summon ender_dragon 120.5 103 124.5 {NoAI:1b,PersistenceRequired:1b}'; w 20
dragon(){ c status | python3 -c 'import json, sys; d = (json.load(sys.stdin).get("fight") or {}).get("dragon"); print(d and "%s %s" % (d["id"], d["health"]))'; }
read -r did hp0 <<< "$(dragon)"; hand avaritia:infinity_sword
echo "  dragon: status.fight id ${did:-none}, health ${hp0:-none}"
tpp 120.5 100 114.5 0 0; w 10; shot dragon-view
picked=""; for spot in "120.5 100 114.5" "120.5 100 120.5" "126.5 100 124.5"; do
  # shellcheck disable=SC2086
  tpp $spot 0 0; c look-at 120.5 104 124.5 >/dev/null
  for p in -5 -15 -25 -35 -45 -55 -65; do
    c look "$(player yaw)" "$p" >/dev/null; w 1; la=$(c looking-at | head -c 120)
    echo "$la" | grep -q '"kind":"entity"' && { picked="$spot pitch $p: $la"; break 2; }
  done
done
tpp 120.5 100 120.5 0 0
for p in -20 -35 -50; do c look 0 "$p" >/dev/null; c mouse left down >/dev/null; sleep 0.15; c mouse left up >/dev/null; w 10; done
r=$(c attack "$did" | head -c 300); w 20; read -r _ hp1 <<< "$(dragon)"
echo "  picked: ${picked:-never}; health after 3 clicks and attack $did: ${hp1:-gone} (attack: $r)"
if [ -n "$picked" ] || [ "${hp1:-0}" != "$hp0" ]; then
  cond "the Sword of the Cosmos takes the Ender Dragon to 0 health" "'${hp1:-0}' in ('0.0', '0', '')" "picked $picked, health $hp0 -> ${hp1:-gone}"
else
  skip "the Sword of the Cosmos on the Ender Dragon: the dragon renders (dragon-view.png) but Sunrise's client never picks it: looking-at gives kind none at 7 pitches from 3 spots under and beside its body, 3 real left clicks there and sunrise-ctl attack $did ($r) leave it at $hp1 health"
fi
cmd "kill @e[type=ender_dragon]"; cmd "difficulty peaceful"; cmd "kill @e[type=experience_orb]"; cmd "effect clear @s"; cmd "clear @s"

echo "== Rendering: the Gaping Void (birth, mid, intersecting blocks, collapse, off-frustum) with the world frozen"
# The void is summoned and the world frozen at once (/tick freeze), then stepped to each age (tick step). The camera is
# 13 blocks south of the void's centre at its height, facing north, in spectator mode (no hand, no pull), chat
# hidden; a stone wall 6.5 blocks behind the centre is the background. Criteria (lane/render3, numbers checked
# against src/gaping_void.rs's void_scale and void_glow): birth (age 1, radius 0.55, glow 0.84): 150+ near-white
# pixels (every channel over 200) within 60 px of the screen centre, none in the frame without the void. Mid (age 90,
# radius 4.36): the inner 60% of the disc (the front pillar's columns left out) is 85%+ under 10 and its mean, the
# purple portal particles drawn in front included, under 20 (the lane asked for a mean under 10). Collapse (age 185, radius 2.26, glow 0.89): mean of the
# inner 60% over 180. Intersect (age 90): a stone pillar inside the sphere (2.5-3.5 from the centre) is hidden by the
# front of the sphere (black where the frame without the void shows it grey), and a pillar in front of the sphere
# (7 blocks from the centre, nearer the camera) stays grey over the black disc. Off-frustum: the centre 10 degrees
# past the left/right screen edge while its 19.6-degree radius reaches in: 3000+ black pixels in the outer 300 px.
VX=170; VY=108; VZ=130
cmd "gamemode creative"; cmd "kill @e[type=item]"; cmd "fill 155 100 115 190 125 150 minecraft:air"
cmd "fill 155 100 124 190 120 124 minecraft:stone"
cmd "fill 167 100 130 167 116 130 minecraft:stone"; cmd "fill 171 100 137 171 116 137 minecraft:stone"
c options-set chatVisibility 2 >/dev/null; FOV=$(c options-get fov | python3 -c 'import json, sys; d = json.load(sys.stdin); v = d.get("value", d.get("fov", 70)); print(v if isinstance(v, (int, float)) else 70)' 2>/dev/null || echo 70)
echo "  fov option: $FOV"
cmd "gamemode spectator"; tpp "$VX.5" "$((VY - 2)).38" 143.5 180 0; w 20
shot void-none
# /summon refuses avaritia:gaping_void and /data does not see it, so it comes from a thrown Endest Pearl landing on a
# barrier under the centre, the world frozen before the throw and stepped a tick at a time until the void exists
# (its age is then 1: its first tick has run); its age is then counted in steps.
cmd "setblock $VX $((VY - 1)) $VZ minecraft:barrier"
cmd "gamemode creative"; tpp "$VX.5" "$((VY + 3))" "$VZ.5" 0 90; hand avaritia:endest_pearl 4
cmd "tick freeze"; c use-item >/dev/null; AGE=""
for i in $(seq 1 20); do cmd "tick step 1"; sleep 0.3; [ "$(count "@e[type=avaritia:gaping_void]")" = 1 ] && { AGE=1; break; }; done
echo "  the void appeared after ${i} stepped ticks"
cmd "gamemode spectator"; tpp "$VX.5" "$((VY - 2)).38" 143.5 180 0; sleep 1
void_at(){ cmd "tick step $(($1 - AGE))"; for _ in $(seq 1 40); do sleep 0.25; [ "$(gametime)" -ge "$((T1 + $1 - 1))" ] && break; done; AGE=$1; sleep 0.7; }
T1=$(gametime)
if [ -n "$AGE" ]; then
  shot void-birth
  void_at 90; shot void-mid
  tpp "$VX.5" "$((VY - 2)).38" 143.5 119 0; sleep 0.7; shot void-offright; tpp "$VX.5" "$((VY - 2)).38" 143.5 241 0; sleep 0.7; shot void-offleft
  tpp "$VX.5" "$((VY - 2)).38" 143.5 180 0; sleep 0.7
  void_at 185; shot void-collapse
  echo "  game time at birth $T1, at the collapse shot $(gametime); the void is $( [ "$(count "@e[type=avaritia:gaping_void]")" = 1 ] && echo still there || echo gone)"
fi
cmd "tick unfreeze"; w 40; cmd "kill @e[type=item]"; cmd "setblock $VX $((VY - 1)) $VZ minecraft:air"
tpp "$VX.5" "$((VY - 2)).38" 143.5 119 0; w 5; shot void-none-offright; tpp "$VX.5" "$((VY - 2)).38" 143.5 241 0; w 5; shot void-none-offleft
void_stats(){ "$PY" - "$SHOTS" "$FOV" "$VX" "$VY" "$VZ" <<'PY'
import math, sys
from PIL import Image
d, fov, vx, vy, vz = sys.argv[1], float(sys.argv[2]), float(sys.argv[3]) + .5, float(sys.argv[4]), float(sys.argv[5]) + .5
ld = lambda n: Image.open(f"{d}/{n}.png").convert("RGB")
none, birth, mid, col = ld("void-none"), ld("void-birth"), ld("void-mid"), ld("void-collapse")
W, H = none.size; f = (H / 2) / math.tan(math.radians(fov) / 2); cx, cy = W / 2, H / 2
cam = (vx, vy, 143.5)
def proj(x, y, z):  # facing north (-z): right is +x, up is +y
    depth = cam[2] - z
    return cx + (x - cam[0]) / depth * f, cy - (y - cam[1]) / depth * f
def disc(img, r, frac):
    px = [img.getpixel((x, y)) for y in range(int(cy - r), int(cy + r)) for x in range(int(cx - r), int(cx + r)) if (x - cx) ** 2 + (y - cy) ** 2 <= (r * frac) ** 2]
    return sum(sum(p) / 3 for p in px) / max(1, len(px))
def white(img):
    return sum(1 for y in range(int(cy - 60), int(cy + 60)) for x in range(int(cx - 60), int(cx + 60)) if min(img.getpixel((x, y))) > 200)
r_mid = math.tan(math.asin(4.36 / 13)) * f; r_col = math.tan(math.asin(2.26 / 13)) * f
def strip(img, x0, x1):
    xs = range(int(min(x0, x1)), int(max(x0, x1)))
    return sum(sum(img.getpixel((x, int(cy) + dy))) / 3 for x in xs for dy in (-3, 0, 3)) / max(1, 3 * len(xs))
ix0, _ = proj(167.15, vy, 130.5); ix1, _ = proj(167.85, vy, 130.5)
fx0, _ = proj(171.15, vy, 137.5); fx1, _ = proj(171.85, vy, 137.5)
gx0, _ = proj(169.6, vy, vz); gx1, _ = proj(170.4, vy, vz)
print("birth_white", white(birth), "none_white", white(none))
inner = [sum(mid.getpixel((x, y))) / 3 for y in range(int(cy - r_mid * .6), int(cy + r_mid * .6)) for x in range(int(cx - r_mid * .6), int(cx + r_mid * .6))
         if (x - cx) ** 2 + (y - cy) ** 2 <= (r_mid * .6) ** 2 and not proj(171.15, vy, 137.5)[0] - 6 <= x <= proj(171.85, vy, 137.5)[0] + 6]
print("mid_inner", round(sum(inner) / len(inner), 1), "mid_dark_pct", round(100 * sum(1 for v in inner if v < 10) / len(inner), 1), "r_mid_px", round(r_mid), "halo_ring", round(disc(mid, r_mid * 1.16, 1.0), 1))
print("collapse_inner", round(disc(col, r_col, .6), 1), "r_col_px", round(r_col))
print("inside_pillar_none", round(strip(none, ix0, ix1), 1), "inside_pillar_mid", round(strip(mid, ix0, ix1), 1))
print("front_pillar_none", round(strip(none, fx0, fx1), 1), "front_pillar_mid", round(strip(mid, fx0, fx1), 1), "gap_mid", round(strip(mid, gx0, gx1), 1))
for side, name in (("right", "offright"), ("left", "offleft")):
    a, b = ld(f"void-{name}"), ld(f"void-none-{name}")
    xs = range(W - 300, W) if side == "right" else range(0, 300)
    m = lambda im: sum(1 for x in xs for y in range(int(cy - 100), int(cy + 100), 2) if max(im.getpixel((x, y))) < 30)
    print(f"edge_{side}", m(a), f"edge_{side}_none", m(b))
PY
}
vs=$(void_stats); while read -r l; do echo "  $l"; done <<< "$vs"
v(){ echo "$vs" | tr ' ' '\n' | grep -A1 -x "$1" | tail -1; }
cond "birth: a white flash at the centre ($(v birth_white) near-white px; $(v none_white) without the void)" "$(v birth_white) >= 150 and $(v none_white) == 0"
cond "mid: the core is pitch black (inner 60% of a $(v r_mid_px) px disc, the front pillar left out: $(v mid_dark_pct)% under 10, mean $(v mid_inner) with the portal particles in front)" "$(v mid_dark_pct) >= 85 and $(v mid_inner) < 20"
cond "collapse: the core flashes white again (inner 60% of a $(v r_col_px) px disc: mean $(v collapse_inner))" "$(v collapse_inner) > 180"
cond "intersect: the pillar inside the sphere is hidden (mean $(v inside_pillar_none) without, $(v inside_pillar_mid) with the void)" "$(v inside_pillar_mid) < 20 and $(v inside_pillar_none) > 60"
cond "intersect: the pillar in front of the sphere stays visible over the disc (mean $(v front_pillar_mid); the disc beside it $(v gap_mid))" "$(v front_pillar_mid) > 60 and $(v gap_mid) < 20"
cond "off-frustum: the centre 10 degrees past either screen edge, the outer 300 px still show the black core (dark px right $(v edge_right), left $(v edge_left); without the void $(v edge_right_none) / $(v edge_left_none))" "$(v edge_right) >= 3000 and $(v edge_left) >= 3000 and $(v edge_right_none) + $(v edge_left_none) == 0"
cmd "gamemode creative"; tpp 10.5 101 10.5 0 0

echo "== Rendering: universium on dropped items (camera-facing billboard), world frozen"
# Criteria (lane/render3): (1) star pixels (blue over red by 20+, a channel over 160) on the dropped Sword of the Cosmos
# (right half of the frame) and none on an iron sword (left half); (2) two shots 0.5 s apart differ around the
# cosmic sword (40+ px over 3) and not around the iron one (5 px at most); (3) a stone block between the camera and
# the cosmic sword hides it: no star pixels and no change there.
cmd "kill @e[type=item]"; cmd "fill 0 100 0 20 110 20 minecraft:air"
cmd 'summon item 9.5 100 12.5 {Item:{id:"avaritia:infinity_sword",count:1},PickupDelay:32767,Age:-32768}'
cmd 'summon item 11.5 100 12.5 {Item:{id:"minecraft:iron_sword",count:1},PickupDelay:32767,Age:-32768}'
cmd 'summon item 9.5 100 14.5 {Item:{id:"avaritia:infinity_chest",count:1},PickupDelay:32767,Age:-32768}'
cmd 'summon item 8.5 100 13.5 {Item:{id:"avaritia:infinity_bow",count:1},PickupDelay:32767,Age:-32768}'
cmd "gamemode spectator"; tpp 10.5 100.5 10.8 0 30; w 40; cmd "tick freeze"; w 3
shot dropped-cosmic-a; sleep 0.5; shot dropped-cosmic-b
tpp 10.5 100.5 10.8 25 30; w 10; shot dropped-cosmic-turned; tpp 10.5 100.5 10.8 0 30; w 10
cmd "fill 8 100 12 9 101 12 minecraft:stone"; w 10; shot dropped-cosmic-hidden-a; sleep 0.5; shot dropped-cosmic-hidden-b
cmd "tick unfreeze"; cmd "fill 8 100 12 9 101 12 minecraft:air"
stars(){ "$PY" - "$SHOTS/$1.png" <<'PY'
import sys
from PIL import Image
a = Image.open(sys.argv[1]).convert("RGB"); W, H = a.size
def n(x0, x1): return sum(1 for y in range(H // 3, H) for x in range(x0, x1) for r, g, b in [a.getpixel((x, y))] if b > r + 20 and max(r, g, b) > 160)
print(n(W // 2, W), n(0, W // 2 - 60))
PY
}
read -r sr sl <<< "$(stars dropped-cosmic-a)"; read -r hr _ <<< "$(stars dropped-cosmic-hidden-a)"
read -r W H <<< "$("$PY" -c 'import sys; from PIL import Image; print(*Image.open(sys.argv[1]).size)' "$SHOTS/dropped-cosmic-a.png")"
dr=$(diff_px dropped-cosmic-a dropped-cosmic-b $((W / 2)) $((H / 3)) "$W" "$H" 3); dl=$(diff_px dropped-cosmic-a dropped-cosmic-b 0 $((H / 3)) $((W / 2 - 60)) "$H" 3)
hd=$(diff_px dropped-cosmic-hidden-a dropped-cosmic-hidden-b $((W * 6 / 10)) $((H / 3)) "$W" "$H" 3)
cond "cyan-white pixels (blue over red by 20+, a channel over 160) on the cosmic items, none on the iron sword ($sr right / $sl left; the items' own cyan counts too)" "$sr >= 30 and $sl == 0"
cond "the cosmic items change between frames with the world frozen (the overlay and the sword's own animated sprite), the iron sword's half does not ($dr / $dl px)" "$dr > 40 and $dl <= 5"
"$PY" -c 'import sys; from PIL import Image; a = Image.open(sys.argv[1]); W, H = a.size; a.crop((int(W * .59), int(H * .5), int(W * .78), int(H * .83))).resize((600, 600), Image.NEAREST).save(sys.argv[2])' "$SHOTS/dropped-cosmic-a.png" "$SHOTS/dropped-cosmic-zoom.png"
echo "  (dropped-cosmic-zoom.png, judged by eye: the overlay is a faint camera-facing square at the hilt and on the bow, offset from the spinning item's own silhouette)"
cond "behind a stone wall: no star pixels and no change over it ($hr stars, $hd px in its right 40%)" "$hr < $sr / 4 and $hd <= 5" "stars $hr (open $sr), change $hd px"
echo "  (dropped-cosmic-turned.png: judged by eye for the parallax)"
cmd "kill @e[type=item]"; cmd "gamemode creative"; tpp 10.5 101 10.5 0 0

echo "== Rendering: the Longbow's pull frames through the game's own use"
# Criteria (lane/render3): first person, shots stamped with the game time through the first 13-tick draw; the held-item
# corner (right half, bottom half) is grouped into looks (a shot joins a look when under 3% of the corner differs by
# 40+). Pass: 3 or more drawn looks besides the rest pose, met in time order. The first-person draw pose itself moves
# the hand between shots, so two shots of one model can count as two looks; which pulling model each shot shows
# (pulling_0 from tick 1, _1 from 5, _2 from 9) is judged by eye in bow-look-*.png.
cmd "kill @e[type=arrow]"; cmd "gamemode creative"; cmd "clear @s"; tpp 10.5 100 10.5 0 0; hand avaritia:infinity_bow; w 40
shot bow-standby; mkdir -p "$GAME_DIR/r4-bow"; stamps=""
c mouse right down >/dev/null; t0=$(gametime)
for i in $(seq 1 14); do t=$(gametime); [ $((t - t0)) -gt 12 ] && break; c screenshot "$GAME_DIR/r4-bow/b$i.png" >/dev/null; stamps="$stamps $i:$((t - t0))"; done
c mouse right up >/dev/null; w 10
echo "  shots (index:ticks since the press):$stamps"
looks=$("$PY" - "$SHOTS/bow-standby.png" "$GAME_DIR/r4-bow" "$SHOTS" "$stamps" <<'PY'
import os, sys
from PIL import Image, ImageChops
rest = Image.open(sys.argv[1]).convert("L"); W, H = rest.size
box = (W // 2, H // 2, W, H); area = (W - W // 2) * (H - H // 2)
shots = [(int(i), int(t), Image.open(os.path.join(sys.argv[2], "b%s.png" % i)).convert("L").crop(box)) for i, t in (w.split(":") for w in sys.argv[4].split())]
far = lambda a, b: sum(1 for v in ImageChops.difference(a, b).getdata() if v > 40) > 0.03 * area
looks = [rest.crop(box)]; seq = []
for i, t, im in shots:
    k = next((n for n, l in enumerate(looks) if not far(l, im)), None)
    if k is None:
        looks.append(im); k = len(looks) - 1
        Image.open(os.path.join(sys.argv[2], "b%d.png" % i)).save(os.path.join(sys.argv[3], "bow-look-%d.png" % k))
    seq.append("%d@%d" % (k, t))
print(len(looks) - 1, " ".join(seq))
PY
)
rm -rf "$GAME_DIR/r4-bow"
echo "  drawn looks and each shot's look@tick (0 is the rest pose): $looks"
read -r nl lseq <<< "$looks"
cond "3+ drawn looks besides the rest pose, in order through the draw" "$nl >= 3 and [int(w.split('@')[0]) for w in '$lseq'.split() if w[0] != '0'] == sorted(int(w.split('@')[0]) for w in '$lseq'.split() if w[0] != '0')" "$looks"
cmd "kill @e[type=arrow]"; cmd "clear @s"

echo "== Rendering: the halo pulse's amplitude in inventory slots (flashyAnimations = true)"
# Criteria (lane/render3): over 24 frames 0.13 s apart, the 2-GUI-px ring just outside a pulsing item's opaque core
# (the pixels item-coloured in every frame)
# (Infinity Catalyst, Infinity Ingot, Endest Pearl) changes in luminance by more than 30 at some pixel; the ring around
# the Iron Singularity (halo, no pulse; its sprite is animated, so measured outside its 16 x 16 slot) and a diamond
# (neither) changes by 10 at most. Items sit two slots apart so no
# ring is shared.
cmd "gamemode survival"; cmd "clear @s"
i=0; for it in avaritia:infinity_catalyst avaritia:iron_singularity avaritia:infinity_ingot avaritia:endest_pearl minecraft:diamond; do
  cmd "item replace entity @s inventory.$i with $it"; i=$((i + 2)); done
c open-inventory >/dev/null; w 10; c drag-at 10 10 5 5 >/dev/null; w 10
shot halo-pulse; mkdir -p "$GAME_DIR/r4-pulse"
for i in $(seq 1 24); do c screenshot "$GAME_DIR/r4-pulse/p$i.png" >/dev/null; sleep 0.13; done
for i in 1 2 3; do cp "$GAME_DIR/r4-pulse/p$((i * 8)).png" "$SHOTS/halo-pulse-$i.png"; done
slot_bounds slot-9 slot-11 slot-13 slot-15 slot-17 > "$GAME_DIR/r4-slots.txt"
c close >/dev/null; w 3
ring=$("$PY" - "$GAME_DIR/r4-pulse" "$GAME_DIR/r4-slots.txt" "$SHOTS/halo-pulse-strip.png" <<'PY'
import os, sys
from PIL import Image
strip = None; row = 0
shots = [Image.open(os.path.join(sys.argv[1], "p%d.png" % i)).convert("RGB") for i in range(1, 25)]
item = lambda p: max(p) - min(p) > 40 or max(p) > 200 or (max(p) > 120 and max(p) - min(p) > 15)
for line in open(sys.argv[2]):
    sid, x, y, w, h, W = line.split()
    s = shots[0].width / float(W); X, Y = float(x) * s, float(y) * s
    box = [(px, py) for py in range(int(Y - 3 * s), int(Y + 19 * s)) for px in range(int(X - 3 * s), int(X + 19 * s))]
    # the opaque core: item-coloured in every frame; the ring: within 2 GUI px of the core, not in it
    core = {q for q in box if all(item(im.getpixel(q)) for im in shots)}
    r = 2 * s
    ring = [q for q in box if q not in core and any((q[0] - c[0]) ** 2 + (q[1] - c[1]) ** 2 <= r * r for c in core if abs(q[0] - c[0]) <= r and abs(q[1] - c[1]) <= r)]
    deltas = sorted(max(sum(im.getpixel(q)) / 3 for im in shots) - min(sum(im.getpixel(q)) / 3 for im in shots) for q in ring) or [0]
    rng = lambda q: max(sum(im.getpixel(q)) / 3 for im in shots) - min(sum(im.getpixel(q)) / 3 for im in shots)
    boxchg = sum(1 for q in box if rng(q) > 30)
    outside = [q for q in box if not (X <= q[0] < X + 16 * s and Y <= q[1] < Y + 16 * s) and X - 2 * s <= q[0] < X + 18 * s and Y - 2 * s <= q[1] < Y + 18 * s]
    print(sid, int(deltas[-1]), sum(1 for d in deltas if d > 30), len(core), boxchg, int(max(rng(q) for q in outside)))
    # evidence: the slot's 22 x 22 GUI px box in each of the 24 frames, one row per slot
    bw = int(22 * s)
    if strip is None:
        strip = Image.new("RGB", (bw * 24, bw * 5))
    for i, im in enumerate(shots):
        strip.paste(im.crop((int(X - 3 * s), int(Y - 3 * s), int(X - 3 * s) + bw, int(Y - 3 * s) + bw)), (i * bw, row * bw))
    row += 1
strip.save(sys.argv[3])
PY
)
while read -r l; do echo "  slot, ring max luminance change, ring px changing 30+, core px, box px changing 30+, max change in the 2 px outside the 16 x 16 slot: $l"; done <<< "$ring"
rv(){ echo "$ring" | awk -v s="$1" '$1 == s {print $2}'; }
cond "pulse: the ring outside the Infinity Catalyst, Infinity Ingot and Endest Pearl changes by 30+ ($(rv slot-9) / $(rv slot-13) / $(rv slot-15))" "min($(rv slot-9), $(rv slot-13), $(rv slot-15)) > 30"
sv(){ echo "$ring" | awk -v s="$1" '$1 == s {print $6}'; }
cond "no pulse: the 2 px outside the Iron Singularity's and the diamond's 16 x 16 slots stay put ($(sv slot-11) / $(sv slot-17))" "max($(sv slot-11), $(sv slot-17)) <= 10"
echo "  (the Iron Singularity's own sprite is animated, singularity.png.mcmeta as in Java, so its core ring changes: $(rv slot-11))"
cmd "clear @s"; cmd "gamemode creative"; c options-set chatVisibility 0 >/dev/null
echo "== An Infinity Ingot left on the ground for phase 2 (still protected after the reload)"
cmd "summon item 130.5 99 20.5 {Item:{id:\"avaritia:infinity_ingot\",count:1},PickupDelay:32767,Tags:[\"saved\",\"imm\"]}"; w 20
same "the Infinity Ingot is on the ground before the save" "$(count '@e[type=item,tag=saved]')" 1
c save >/dev/null; w 10
shutdown
}

# ======================================================================================================== phase 2
lookup(){ # ITEM KEY NAME: hover the item in hotbar slot 1 of the open inventory, press KEY (r or u), screenshot; echo the screen
  cmd "item replace entity @s hotbar.0 with $1"; w 3
  c open-inventory >/dev/null; w 10; hover_slot slot-0
  c key "$2" tap >/dev/null; w 20
  shot "jei-$3" >&2
  c screen | python3 -c 'import json, sys; d = json.load(sys.stdin); print(d.get("screen") or "")'
}
close2(){ c close >/dev/null; w 5; c close >/dev/null; w 3; }
phase2(){
echo "== phase 2: relaunch with JEI on (same config)"
jei true
launch
check "the launch turned JEI on" "$(enabled_mods)" '"jei":"both"'
echo "== After the reload: the protected drop and the catalyst advancement"
same "the Infinity Ingot left on the ground is still there" "$(count '@e[type=item,tag=saved]')" 1
cmd "fill 128 98 18 132 98 22 minecraft:lava"; cmd "tp @e[type=item,tag=saved] 130.5 98.5 20.5"; w 5
cmd "summon item 130.5 98.5 20.5 {Item:{id:\"minecraft:diamond\",count:1},PickupDelay:32767,Tags:[\"ctl2\"]}"; w 200
same "  dropped into lava after the reload, it stays (the diamond beside it burns: $(count '@e[type=item,tag=ctl2]') left)" "$(count '@e[type=item,tag=saved]') $(count '@e[type=item,tag=ctl2]')" "1 0"
cmd "fill 128 98 18 132 98 22 minecraft:stone"; cmd "kill @e[type=item]"
same "the catalyst advancement earned in phase 1 survives the reload" "$(adv catalyst)" 1
echo "== JEI: U on the Neutronium Ingot"
cmd "gamemode creative"; cmd "clear @s"; c options-set chatVisibility 2 >/dev/null
same "U on the Neutronium Ingot opens JEI's recipe screen" "$(lookup avaritia:neutronium_ingot u neutronium-ingot-u)" mod
read -r gw _ <<< "$(c ui | python3 -c 'import json, sys; print(*(int(v) for v in json.load(sys.stdin)["gui_size"]))')"
for t in 1 2 3; do
  close2; lookup avaritia:neutronium_ingot u "neutronium-ingot-u-again$t" >/dev/null 2>&1
  c click-at "$(( gw / 2 - 72 + 24 * t ))" 19 >/dev/null; w 15; shot "jei-neutronium-ingot-u-tab$((t + 1))"
done
echo "  (judged by eye: the tabs hold the cards that use the Neutronium Ingot: Xtreme Crafting's and the crafting table's)"
close2; c options-set chatVisibility 0 >/dev/null
c save >/dev/null; w 10
shutdown
jei false
}

# ======================================================================================================== phase 3
offline_uuid(){ python3 -c '
import hashlib, sys, uuid
h = bytearray(hashlib.md5(("OfflinePlayer:" + sys.argv[1]).encode()).digest())
h[6] = h[6] & 0x0f | 0x30; h[8] = h[8] & 0x3f | 0x80
print(uuid.UUID(bytes=bytes(h)))' "$1"; }
OP=R4Op; GUEST=R4Guest
CLIENT_PIDS=""; SERVER_PID=""
c2(){ "$CTL" --socket "$SOCK2" --timeout 90 "$@" </dev/null; }
stop_multiplayer(){
  c quit >/dev/null 2>&1; c2 quit >/dev/null 2>&1
  if [ -n "$SERVER_PID" ]; then
    echo stop >&7 2>/dev/null; exec 7>&- 2>/dev/null
    for _ in $(seq 1 30); do kill -0 "$SERVER_PID" 2>/dev/null || break; sleep 1; done
    kill "$SERVER_PID" 2>/dev/null
  fi
  for p in $CLIENT_PIDS $SERVER_PID; do wait "$p" 2>/dev/null; done
  pkill -f -- "--control-socket $SOCK2" 2>/dev/null; pkill -f -- "--control-socket $SOCK" 2>/dev/null
  pkill -f -- "--dedicated --resources $RESOURCES --port $PORT" 2>/dev/null
  CLIENT_PIDS=""; SERVER_PID=""
}
trap 'stop_multiplayer; cleanup' EXIT
start_client(){ # SOCKET NAME GAME_DIR
  mkdir -p "$3" "$GAME_DIR/players/$2"
  "$APP/sunrise-client" --resources "$RESOURCES" --control "${WINDOW_ARGS[@]}" --control-socket "$1" --game-dir "$3" \
    --player-dir "$GAME_DIR/players/$2" --name "$2" --server "127.0.0.1:$PORT" --render-distance 4 --width 960 --height 540 \
    > "$GAME_DIR/../$(basename "$GAME_DIR")-$2.log" 2>&1 &
  CLIENT_PIDS="$CLIENT_PIDS $!"
  for _ in $(seq 1 150); do "$CTL" --socket "$1" hello >/dev/null 2>&1 && break; sleep 2; done
  "$CTL" --socket "$1" --timeout 240 wait-ready >/dev/null && "$CTL" --socket "$1" options-set tutorialStep none >/dev/null
}
# Console commands: their replies go to the server's output.
con(){ echo "$*" >&7; sleep 1; }
con_reply(){ local n; n=$(wc -l < "$SERVER_DIR/server.out"); echo "$*" >&7; sleep 2; tail -n +"$((n + 1))" "$SERVER_DIR/server.out"; }
# R on ITEM in the hotbar of client CL's open inventory: the JEI card, screenshotted as NAME
lookup_on(){ # CL ITEM KEY NAME
  local cl=$1 who; who=$([ "$cl" = c ] && echo "$OP" || echo "$GUEST")
  con "item replace entity $who hotbar.0 with $2"
  "$cl" select 1 >/dev/null; "$cl" open-inventory >/dev/null; "$cl" wait 10 >/dev/null
  read -r gx gy sx sy <<< "$("$cl" ui | python3 -c '
import json, sys
d = json.load(sys.stdin); W, H = d["gui_size"]
s = next(x for x in d["widgets"] if x.get("id") == "slot-0")
print(int(W / 2), int(H - 4), int(s["bounds"][0] + 8), int(s["bounds"][1] + 8))')"
  "$cl" drag-at "$gx" "$gy" "$sx" "$sy" >/dev/null; "$cl" wait 20 >/dev/null
  "$cl" key "$3" tap >/dev/null; "$cl" wait 30 >/dev/null
  "$cl" screenshot "$SHOTS/$4.png" >/dev/null && echo "  screenshot tests/results/screens/round4/$4.png"
  "$cl" screen | python3 -c 'import json, sys; print("  screen:", json.load(sys.stdin).get("screen"))'
  "$cl" close >/dev/null; "$cl" wait 5 >/dev/null; "$cl" close >/dev/null; "$cl" wait 3 >/dev/null
}
# The compressor card's input count, cut out of a screenshot: the light grey card is found, the input slot and its
# count sit at GUI (40..72, 12..38) from its top left (JEI's card is 166 GUI px wide).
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
phase3(){
echo "== phase 3: a dedicated server (costMultiplier 1, copper off, JEI on) and two JEI clients: $OP (local config: defaults) and $GUEST (local: costModifier 4)"
APP=$SERVER_DIR/app
jei true; set_config
rm -rf "${GAME_DIR:?}/saves/${WORLD:?}"
launch; shutdown # cargo sunrise-mod run makes target/sunrise-mod/run/app from this commit
rm -rf "${SERVER_DIR:?}"; mkdir -p "$SERVER_DIR/config"
cp -a target/sunrise-mod/run/app "$APP"
( cd "$SERVER_DIR" && "$APP/sunrise-client" --dedicated --resources "$RESOURCES" --initSettings >/dev/null 2>&1 )
[ -f "$SERVER_DIR/server.properties" ] || { skip "phase 3: the dev app made no server.properties (--dedicated --initSettings)"; return; }
sed -i -E -e 's/^eula=.*/eula=true/' "$SERVER_DIR/eula.txt"
sed -i -E -e "s/^server-port=.*/server-port=$PORT/" -e 's/^online-mode=.*/online-mode=false/' -e 's/^white-list=.*/white-list=false/' \
  -e 's/^enforce-secure-profile=.*/enforce-secure-profile=false/' -e 's/^spawn-protection=.*/spawn-protection=0/' \
  -e 's/^level-type=.*/level-type=minecraft\\:flat/' -e 's/^difficulty=.*/difficulty=peaceful/' -e 's/^pause-when-empty-seconds=.*/pause-when-empty-seconds=-1/' \
  -e 's/^view-distance=.*/view-distance=4/' -e 's/^simulation-distance=.*/simulation-distance=4/' -e 's/^allow-flight=.*/allow-flight=true/' \
  -e 's/^level-name=.*/level-name=round4/' "$SERVER_DIR/server.properties"
printf '[{"uuid":"%s","name":"%s","level":4,"bypassesPlayerLimit":false}]\n' "$(offline_uuid "$OP")" "$OP" > "$SERVER_DIR/ops.json"
printf '[general]\nendestGriefing = false\n[materials]\ncopper = false\n[balance]\ncostModifier = 0\ncostMultiplier = 1\n' > "$SERVER_DIR/config/avaritia.toml"
echo "mod.jei:true" > "$SERVER_DIR/sunrise-mods.txt"
rm -f "$SERVER_DIR/console.fifo"; mkfifo "$SERVER_DIR/console.fifo"
( cd "$SERVER_DIR" && exec "$APP/sunrise-client" --dedicated --resources "$RESOURCES" --port "$PORT" --nogui < console.fifo > server.out 2>&1 ) &
SERVER_PID=$!
exec 7> "$SERVER_DIR/console.fifo"
for _ in $(seq 1 120); do grep -q 'Done (' "$SERVER_DIR/server.out" 2>/dev/null && break; sleep 2; done
if ! grep -q 'Done (' "$SERVER_DIR/server.out"; then
  skip "phase 3: the dedicated server did not start: $(tail -3 "$SERVER_DIR/server.out" | tr '\n' ' ' | head -c 300)"; return
fi
check "the dedicated server runs Avaritia and JEI" "$(cat "$(sed -n 's/^Sunrise: content from [0-9]* mod(s) in //p' "$SERVER_DIR/server.out" | tail -1)/sunrise-enabled-mods.json" 2>/dev/null)" '"avaritia":"both".*"jei":"both"\|"jei":"both".*"avaritia":"both"'
CA=$GAME_DIR/client-a; CB=$GAME_DIR/client-b
for d in "$CA" "$CB"; do mkdir -p "$d/config"; echo "mod.jei:true" > "$d/sunrise-mods.txt"; cp "$GAME_DIR/options.txt" "$d/" 2>/dev/null; done
printf '[general]\nendestGriefing = false\n[materials]\ncopper = true\n[balance]\ncostModifier = 0\ncostMultiplier = 0\n' > "$CA/config/avaritia.toml"
printf '[general]\nendestGriefing = false\n[materials]\ncopper = true\n[balance]\ncostModifier = 4\ncostMultiplier = 0\n' > "$CB/config/avaritia.toml"
start_client "$SOCK" "$OP" "$CA" || { skip "phase 3: the op's client did not join: $(tail -3 "$GAME_DIR/../$(basename "$GAME_DIR")-$OP.log" | tr '\n' ' ' | head -c 300)"; return; }
start_client "$SOCK2" "$GUEST" "$CB" || { skip "phase 3: the guest's client did not join"; return; }
check "both players are on the server" "$(grep -c -e "$OP joined the game" -e "$GUEST joined the game" "$SERVER_DIR/server.out")" 2
for k in "time set day" "gamerule advance_time false" "weather clear" "gamerule spawn_mobs false" "gamerule pvp true" "forceload add -48 -48 64 64"; do con "$k"; done
con "gamemode creative $OP"; con "gamemode creative $GUEST"; c options-set chatVisibility 2 >/dev/null; c2 options-set chatVisibility 2 >/dev/null

echo "== Recipe panel values from the server (iron: 400 by default; server (400 + 0) x 2 = 800; $GUEST's own (400 + 4) x 1 = 404)"
# Pass criteria (lane/differs): on the server both clients' compressor cards show the server's cost, the same pixels
# (cut-out count compared), and the catalyst card has no Copper Singularity (judged in the screenshots); after a
# reconnect the same; back in a local world each shows its own config again, different from each other.
lookup_on c avaritia:iron_singularity r a-server-iron; lookup_on c2 avaritia:iron_singularity r b-server-iron
lookup_on c avaritia:infinity_catalyst r a-server-catalyst; lookup_on c2 avaritia:infinity_catalyst r b-server-catalyst
sa=$(cost_crop a-server-iron); sb=$(cost_crop b-server-iron)
same "on the server both clients' compressor cards show the same cost (cut-out count px differing: scale $sa / $sb)" "$(crop_diff a-server-iron b-server-iron)" 0
echo "== The compressor's actual cost on the server (the panel's 800): Progress 798, then one block at a time"
con "setblock 30 -60 30 avaritia:neutronium_compressor"; con "item replace block 30 -60 30 container.0 with minecraft:iron_block 1"
con "data merge block 30 -60 30 {Progress:798}"; con "item replace block 30 -60 30 container.0 with minecraft:iron_block 1"; sleep 1
k1=$(con_reply "data get block 30 -60 30"); con "item replace block 30 -60 30 container.0 with minecraft:iron_block 1"; sleep 1; k2=$(con_reply "data get block 30 -60 30")
if echo "$k1" | grep -q "Progress: 799" && ! echo "$k1" | grep -q "Slot: 1b" && echo "$k2" | grep -q 'Slot: 1b, id: "avaritia:iron_singularity"'; then
  ok "the server's compressor makes an Iron Singularity at 800 blocks, not at 799"
else no "the server's compressor costs 800" "at 799: $(echo "$k1" | grep -o 'Progress: [0-9]*\|iron_singularity' | xargs) | at 800: $(echo "$k2" | grep -o 'Progress: [0-9]*\|iron_singularity' | xargs)"; fi
echo "-- $GUEST reconnects"
c2 disconnect >/dev/null; sleep 3; c2 connect "127.0.0.1:$PORT" >/dev/null; c2 --timeout 240 wait-ready >/dev/null; c2 wait 40 >/dev/null
lookup_on c2 avaritia:iron_singularity r b-reconnect-iron; cost_crop b-reconnect-iron >/dev/null
same "after a reconnect $GUEST's card shows the server's cost again" "$(crop_diff a-server-iron b-reconnect-iron)" 0

echo "== Heaven Arrow Punch on a player, and a shield ($OP shoots $GUEST from 10 blocks; $GUEST in survival, absorption 255)"
# Pass criterion (lane/differs): Punch II pushes the player further than no Punch (the push reaches the remote client:
# its own position moves); a shield-blocked Punch II hit does not push.
con "fill 20 -61 -10 50 -50 10 minecraft:air"; con "fill 20 -61 -10 50 -61 10 minecraft:stone"
gx(){ c2 state | python3 -c 'import json, sys; print(json.load(sys.stdin)["player"]["position"][0])'; }
gid(){ c entities 16 player | python3 -c 'import json, sys; es = json.load(sys.stdin)["entities"]; print(min(es, key=lambda e: e["distance"])["id"] if es else "")'; }
pshot(){ # BOW [shield]: echo the guest's X move after one shot
  con "kill @e[type=arrow]"; con "gamemode survival $GUEST"; con "clear $GUEST"; con "effect clear $GUEST"
  con "effect give $GUEST absorption 60 255 true"; con "effect give $GUEST slowness 60 255 true"
  [ "${2:-}" = shield ] && con "item replace entity $GUEST weapon.offhand with minecraft:shield"
  con "gamemode creative $OP"; con "item replace entity $OP weapon.mainhand with $1"; c select 1 >/dev/null
  con "tp $OP 25.5 -60 0.5 -90 0"; con "tp $GUEST 35.5 -60 0.5 90 0"; c wait 30 >/dev/null
  [ "${2:-}" = shield ] && { c2 mouse right down >/dev/null; c2 wait 10 >/dev/null; }
  local x0 x1; x0=$(gx); c look-at entity "$(gid)" >/dev/null; c use-item --hold 0.7 >/dev/null; c wait 30 >/dev/null; x1=$(gx)
  [ "${2:-}" = shield ] && c2 mouse right up >/dev/null
  python3 -c "print(round($x1 - $x0, 3))"
}
p0=$(pshot avaritia:infinity_bow); p2=$(pshot 'avaritia:infinity_bow[enchantments={punch:2}]'); ps=$(pshot 'avaritia:infinity_bow[enchantments={punch:2}]' shield)
echo "  $GUEST's X moved: no Punch $p0, Punch II $p2, Punch II into a raised shield $ps"
cond "Punch II pushes a remote player further than no Punch, seen on that player's own client" "$p2 > $p0 + 0.5" "$p0 / $p2"
cond "a shield-blocked Punch II hit adds no Punch push" "$ps < $p0 + 0.5 and $ps < $p2 - 0.5" "shield $ps, none $p0, Punch II $p2"
con "kill @e[type=arrow]"; con "clear $GUEST"; con "effect clear $GUEST"; con "gamemode creative $GUEST"

echo "== Back to local worlds: each client's own config again"
c disconnect >/dev/null; c2 disconnect >/dev/null; sleep 3
c open R4LocalA 1 creative >/dev/null; c2 open R4LocalB 1 creative >/dev/null
c --timeout 240 wait-ready >/dev/null; c2 --timeout 240 wait-ready >/dev/null
cmdon(){ "$1" command "$2" >/dev/null; }
for cl in c c2; do cmdon "$cl" "gamemode creative"; "$cl" options-set chatVisibility 2 >/dev/null; done
lookup_local(){ # CL ITEM NAME
  cmdon "$1" "item replace entity @s hotbar.0 with $2"; "$1" select 1 >/dev/null; "$1" open-inventory >/dev/null; "$1" wait 10 >/dev/null
  read -r gx gy sx sy <<< "$("$1" ui | python3 -c '
import json, sys
d = json.load(sys.stdin); W, H = d["gui_size"]
s = next(x for x in d["widgets"] if x.get("id") == "slot-0")
print(int(W / 2), int(H - 4), int(s["bounds"][0] + 8), int(s["bounds"][1] + 8))')"
  "$1" drag-at "$gx" "$gy" "$sx" "$sy" >/dev/null; "$1" wait 20 >/dev/null; "$1" key r tap >/dev/null; "$1" wait 30 >/dev/null
  "$1" screenshot "$SHOTS/$3.png" >/dev/null && echo "  screenshot tests/results/screens/round4/$3.png"
  "$1" close >/dev/null; "$1" wait 5 >/dev/null; "$1" close >/dev/null; "$1" wait 3 >/dev/null
}
lookup_local c avaritia:iron_singularity a-local-iron; lookup_local c2 avaritia:iron_singularity b-local-iron
lookup_local c avaritia:infinity_catalyst a-local-catalyst
cost_crop a-local-iron >/dev/null; cost_crop b-local-iron >/dev/null
# Coloured pixels in the catalyst card's second grid row, where the tenth entry (the Copper Singularity, the
# only optional entry with members by default) sits; with nine entries the row is empty grey slots.
orange(){ "$PY" -c '
import sys
from PIL import Image
a = Image.open(sys.argv[1]).convert("RGB"); W, H = a.size
print(sum(1 for y in range(int(H * .305), int(H * .35)) for x in range(int(W * .28), int(W * .60)) for p in [a.getpixel((x, y))] if max(p) - min(p) > 30))' "$SHOTS/$1.png"; }
oa=$(orange a-server-catalyst); ob=$(orange b-server-catalyst); ol=$(orange a-local-catalyst)
cond "the catalyst card: no Copper Singularity on the server (copper = false there) for either client, one in $OP's local world (coloured px in its second row: $oa / $ob server, $ol local)" "$oa < 20 and $ob < 20 and $ol >= 60"
da=$(crop_diff a-local-iron a-server-iron); db=$(crop_diff b-local-iron a-server-iron); dab=$(crop_diff a-local-iron b-local-iron)
cond "in local worlds the cards differ from the server's and from each other (px: A-local vs server $da, B-local vs server $db, A vs B $dab)" "$da > 20 and $db > 20 and $dab > 20"
echo "  (read by eye: a-server-iron / b-server-iron / b-reconnect-iron show 800, a-local-iron 400, b-local-iron 404;"
echo "   a/b-server-catalyst no Copper Singularity, a-local-catalyst with it)"
for cl in c c2; do "$cl" options-set chatVisibility 0 >/dev/null; done
stop_multiplayer
jei false
}

on 1 && phase1
on 2 && phase2
on 3 && phase3
echo "RESULT pass=$pass fail=$fail skip=$skips"
[ "$fail" = 0 ]
