#!/bin/bash
# Avaritia in game: the standalone defaults (lane standalone-defaults, tests/results/PARITY-evidence-standalone-defaults.md,
# "In-game checks for a later game lane" 1-7), driven through sunrise-ctl. Launches the game itself (and in phase 3 a
# dedicated server and a client), so nothing else may be using the socket or the game dir.
#
#   tests/ingame-standalone.sh   # writes tests/results/ingame-standalone-<short commit>.log and halved 64-colour
#                                # screenshots under tests/results/screens/standalone/; exit status 1 on any FAIL
#
# Environment (defaults in brackets): CTL [Sunrise Dev 814d486's sunrise-ctl], SOCK [$XDG_RUNTIME_DIR/avaritia-std.sock],
# GAME_DIR [~/code/avaritia-port/run/game-std], SERVER_DIR [GAME_DIR-server], PORT [25597], RESOURCES [the pinned
# prepared resources], WORLD [AvaritiaStandalone, deleted and made afresh each run], PHASES [1 2 3].
#
# Phase 1 (defaults, creative unless said): (1) the 11 compressor targets, Progress set to cost - 2 and one block at a
# time, with a data pack giving the empty material tags a stand-in member; the JEI compressor cards' cost text, read off
# the screenshot glyph by glyph (tests/ingame-card-cost.py); (6) a compressor saved at Progress 5000 above the 400
# target; (3) a music disc makes 8 Record Fragments (vanilla and Double Compressed tables), two discs nothing; (4) the
# Infinity Catalyst needs the Record Fragment; (7) extras/datapacks/gtnh-costs restores GTNH's counts (machine and card)
# and, disabled again, the standalone ones. Phase 2 (craftingOnly = true, survival): (5) 160 diamonds, 16 Nether Stars
# and 81 crafting tables, and nothing else, become a Dire Crafting Table that places and opens; the gated recipes stay
# gone. Phase 3: (2) a dedicated server with costMultiplier = 1 and a client whose own config is costModifier = 4: the
# server's compressor makes the Iron Singularity at 800, the client's card shows x800 there and x404 in its own world.
set -u
cd "$(dirname "$0")/.." || exit 2
SDK=$HOME/.local/share/sunrise-dev/814d486/sunrise-linux-x86_64
CTL=${CTL:-$SDK/sunrise-ctl}
SOCK=${SOCK:-$XDG_RUNTIME_DIR/avaritia-std.sock}
GAME_DIR=${GAME_DIR:-$HOME/code/avaritia-port/run/game-std}
SERVER_DIR=${SERVER_DIR:-$GAME_DIR-server}
PORT=${PORT:-25597}
RESOURCES=${RESOURCES:-$SDK/.local/sunrise-client/26.3}
# The game renders offscreen: no window, so it never takes the mouse or the focus. AVARITIA_SHOW_WINDOW=1 shows it.
WINDOW_ARGS=(--offscreen)
[ "${AVARITIA_SHOW_WINDOW:-}" = 1 ] && WINDOW_ARGS=()
WORLD=${WORLD:-AvaritiaStandalone}
PHASES=${PHASES:-1 2 3}
PY=${PY:-$HOME/code/avaritia-port/.venv/bin/python}
COMMIT=$(git rev-parse --short HEAD)
[ -z "$(git status --porcelain -- src data assets extras)" ] || COMMIT="$COMMIT-dirty"
SUFFIX=""; [ "$PHASES" = "1 2 3" ] || SUFFIX="-phase$(echo "$PHASES" | tr -d " ")"
SHOTS=$PWD/tests/results/screens/standalone
LOG=tests/results/ingame-standalone-$COMMIT$SUFFIX.log
GAMELOG=$GAME_DIR/../$(basename "$GAME_DIR").log
RAW=$GAME_DIR/std-raw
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
cmd(){ c command "$*" >/dev/null; }
say(){ c command "$*"; }
txt(){ c command "$*" | python3 -c 'import json, sys; print("\n".join(json.load(sys.stdin).get("chat", [])))'; } # the reply's text
w(){ c --timeout 900 wait "$1" >/dev/null; }
tpp(){ cmd "tp @s $*"; w 3; } # /tp: sunrise-ctl's own tp moves only a creative player
raw(){ c screenshot "$RAW/$1.png" >/dev/null; }
# Halve a raw screenshot into SHOTS as a 64-colour PNG, so the logs stay small.
small(){ "$PY" -c 'import sys; from PIL import Image; a = Image.open(sys.argv[1]).convert("RGB"); a.resize((a.width // 2, a.height // 2)).quantize(64).save(sys.argv[2], optimize=True)' "$RAW/$1.png" "$SHOTS/$1.png" && echo "  screenshot tests/results/screens/standalone/$1.png"; }
shot(){ raw "$1" && small "$1"; }
screen_kind(){ c screen | python3 -c 'import json, sys; print(json.load(sys.stdin).get("screen") or "")'; }
screen_title(){ c screen | python3 -c 'import json, sys; print("".join(t.get("text", "") for t in (json.load(sys.stdin).get("title") or [])))'; }
gui(){ c ui | python3 -c 'import json, sys; print(*(int(v) for v in json.load(sys.stdin)["gui_size"]))'; }
close2(){ c close >/dev/null; w 5; c close >/dev/null; w 3; }
counts(){ c inventory | python3 -c 'import json, sys; d = json.load(sys.stdin).get("counts") or {}; print(" ".join(sorted("%s=%s" % (k.split(":")[1], d[k]) for k in d)))'; } # by item name

# A compressor's state from `data get block`: "<Progress or -> <output item or -> <output count> <input count>" (an
# idle compressor has no Progress: it is cleared when a singularity is made).
bstate(){ txt "data get block $*" | python3 -c '
import re, sys
t = sys.stdin.read()
p = re.search(r"Progress: (-?\d+)", t)
slots = {}
for e in re.findall(r"\{[^{}]*Slot: \d+b[^{}]*\}", t):
    n = re.search(r"count: (\d+)", e)
    slots[int(re.search(r"Slot: (\d+)b", e).group(1))] = (re.search(r"id: \"([^\"]+)\"", e).group(1), int(n.group(1)) if n else 1)
o, i = slots.get(1, ("-", 0)), slots.get(0, ("-", 0))
print(p.group(1) if p else "-", o[0], o[1], i[1])'; }
# Count COST at compressor X Y Z for MATERIAL fed with BLOCK: Progress set to cost - 2 after one block, then one block
# at a time. Echoes "<state at cost - 1> | <state at cost>"; a right count gives "<cost - 1> - 0 0 | - <singularity> 1 0".
count_at(){ # X Y Z BLOCK COST
  local b="$1 $2 $3"
  cmd "setblock $b minecraft:air"; cmd "setblock $b avaritia:neutronium_compressor"; w 2
  cmd "item replace block $b container.0 with $4 1"; w 4
  cmd "data merge block $b {Progress:$(($5 - 2))}"; w 2
  cmd "item replace block $b container.0 with $4 1"; w 4
  local k1; k1=$(bstate "$b")
  cmd "item replace block $b container.0 with $4 1"; w 4
  echo "$k1 | $(bstate "$b")"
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
  for k in "time set day" "gamerule advance_time false" "weather clear" "difficulty peaceful" "gamerule spawn_mobs false"; do cmd "$k"; done
  c options-set lang en_us >/dev/null; c options-set tutorialStep none >/dev/null; c options-set chatVisibility 2 >/dev/null
  cmd "forceload add -16 -16 64 64"; tpp 10.5 101 10.5; w 40
}
site(){ cmd "fill -16 99 -16 64 99 64 minecraft:stone"; cmd "fill -16 100 -16 64 115 64 minecraft:air"; w 10; }
shutdown(){
  [ -n "$GAME_PID" ] || return 0
  c quit >/dev/null 2>&1
  for _ in $(seq 1 60); do pgrep -f -- "--control-socket $SOCK" >/dev/null || break; sleep 1; done
  pkill -f -- "--control-socket $SOCK" 2>/dev/null
  wait "$GAME_PID" 2>/dev/null; GAME_PID=
}
CLIENT_PID=""; SERVER_PID=""; NAME=StdPlayer
stop_multiplayer(){
  [ -n "$CLIENT_PID$SERVER_PID" ] || return 0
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
cleanup(){ shutdown; stop_multiplayer; cp "$SAVED_CONFIG" "$CONFIG"; cp "$SAVED_MODS" "$MODS_TXT"; rm -f "$SAVED_CONFIG" "$SAVED_MODS"; }
trap cleanup EXIT
set_config(){ # key value ...: the shipped defaults with these replaced
  local text k v
  text=$(printf '[general]\ncraftingOnly = false\nendStone = true\nboringFood = false\nendestGriefing = false\nfractured = false\n[balance]\ncostModifier = 0\ncostMultiplier = 0\n[materials]\ncopper = true\ntin = true\nsilver = true\nlead = true\nsteel = true\nnickel = true\nenderium = true\n')
  while [ $# -ge 2 ]; do k=$1; v=$2; shift 2; text=$(echo "$text" | sed -E "s/^$k *=.*/$k = $v/"); done
  mkdir -p "$(dirname "$CONFIG")"; echo "$text" > "$CONFIG"; echo "  config: $(echo "$text" | grep -v '^\[' | tr '\n' ' ')"
}
on(){ case " $PHASES " in *" $1 "*) return 0;; esac; return 1; }

# ---- Menus. The open screen's slot SLOT as `<item> <count>` (`- 0` when empty), and the cursor's.
slot_of(){ c screen | python3 -c '
import json, sys
d = json.load(sys.stdin); want = sys.argv[1]
st = d.get("carried") if want == "carried" else next((s for s in d.get("slots", []) if s["slot"] == int(want)), None)
print(st["item"], st["count"]) if st and st.get("item") else print("-", 0)' "$1"; }
# Wait (up to 40 ticks) until the open screen's SLOT holds ITEM ("-" for empty): an `item replace` reaches the
# client's open menu a few ticks later.
wait_slot(){ local _; for _ in $(seq 1 20); do [ "$(slot_of "$1" | cut -d' ' -f1)" = "$2" ] && return 0; w 2; done; return 1; }
# One of each `<cell> <item>` line's item into grid slot BASE + cell (tests/ingame-coverage.sh's click_fill): as many
# of the item as it has cells in the last inventory slot (35), picked up, right-clicked into each cell. A click sent
# right after a server-side `item replace` now and then does not land (the client's menu is resynced), so the cells
# are read back afterwards and any still without the item are filled again, up to three times.
click_fill(){ # BASE < lines
  local base=$1 lines it cell n missing _
  lines=$(cat)
  for it in $(echo "$lines" | awk '{print $2}' | sort -u); do
    for _ in 1 2 3; do
      missing=""
      for cell in $(echo "$lines" | awk -v i="$it" '$2 == i {print $1}'); do
        [ "$(slot_of $((base + cell)) | cut -d' ' -f1)" = "$it" ] || missing="$missing $cell"
      done
      [ -n "$missing" ] || break
      n=$(echo "$missing" | wc -w)
      cmd "item replace entity @s inventory.26 with $it $n"
      wait_slot 35 "$it" || echo "  (click_fill: $it never showed in inventory slot 35: $(slot_of 35), inventory $(counts))"; w 2
      { echo "$it: 35 before: $(slot_of 35)"; echo "  35: $(c click-slot 35)"
        for cell in $missing; do echo "  $((base + cell)) right: $(c click-slot $((base + cell)) right)"; done
        echo "  35: $(c click-slot 35)"; echo "  after: 35 $(slot_of 35), cursor $(slot_of carried), first cell $(slot_of $((base + $(echo "$missing" | awk '{print $1}'))))"; } >> "$RAW/clicks.txt"; cmd "item replace entity @s inventory.26 with minecraft:air"; wait_slot 35 -; w 2
    done
  done
  w 3
}
# Clear the open 3x3 grid (BASE..BASE+8) into nothing: each filled cell shift-clicked to the inventory, then /clear.
clear_grid(){ local i; for i in 0 1 2 3 4 5 6 7 8; do c click-slot $(($1 + i)) shift >/dev/null; done; w 3; cmd "clear @s"; w 3; }
# The open 3x3 grid (100-108) as `<item>:<count>` or `-` per cell.
grid(){ c screen | python3 -c '
import json, sys
s = {x["slot"]: x for x in json.load(sys.stdin)["slots"]}
print(" ".join("%s:%s" % (s[i]["item"].split(":")[1], s[i]["count"]) if s.get(i, {}).get("item") else "-" for i in range(100, 109)))'; }
# Open the block's menu from 2 south of it. Any screen still open first is closed (an earlier close can be lost under
# load, and the interaction does nothing while a screen is open); then wait for the menu's screen.
open_at(){ # X Y Z
  local _ k
  for _ in 1 2 3 4; do [ -z "$(screen_kind)" ] && break; c close >/dev/null; w 5; done
  tpp "$1.5" "$2" "$(($3 + 2)).5" 180 30; c look-at block "$1" "$2" "$3" >/dev/null; c interact "$1" "$2" "$3" >/dev/null; w 10
  for _ in 1 2 3 4 5; do k=$(screen_kind); [ -n "$k" ] && return 0; w 10; done
  echo "  (open_at $*: no screen opened: $(c screen | head -c 200))"
}
craft_size(){ c screen | python3 -c 'import json, sys; print(json.load(sys.stdin).get("craft_size"))'; }
# The extreme recipe NAME as `<result> -` then `<Dire grid slot> <item>` lines (tests/ingame-coverage.sh's layout):
# tags as their first shipped member, the catalyst's optional entries as the config and shipped tags have them.
# Options: skip=ITEM drops that item's cell.
layout(){
  python3 - "$CONFIG" "$@" <<'PY'
import json, re, sys
config, name, *opts = sys.argv[1:]
cfg = dict(re.findall(r"^(\w+)\s*=\s*(true|false)", open(config).read(), re.M))
on = lambda k: cfg.get(k, "true") == "true"
r = json.load(open(f"data/avaritia/recipe/extreme/{name}.json"))
vals = lambda tag: json.load(open("data/%s/tags/item/%s.json" % tuple(tag.split(":"))))["values"]
def member(ing):
    if not ing.startswith("#"):
        return ing
    return "minecraft:oak_log" if ing == "#minecraft:logs" else vals(ing[1:])[0]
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
print(r["result"]["id"], "-")
for s, it in cells:
    print(s, it)
PY
}
fill(){ # TABLE_POS < lines: one of each into the Dire table's grid by commands
  local pos=$1 nbt="" first="" s it
  while read -r s it; do
    if [ -z "$first" ]; then first="$s $it"; continue; fi
    nbt="$nbt${nbt:+,}{Slot:${s}b,id:\"$it\",count:1}"
  done
  cmd "data merge block $pos {Items:[$nbt]}"
  [ -n "$first" ] && cmd "item replace block $pos container.${first%% *} with ${first#* } 1"
  w 3
}
dire_result(){ c menu | python3 -c '
import json, sys
d = json.load(sys.stdin)
print(next((s["stack"]["item"] for s in d.get("slots", []) if s["slot"] == 100000 and s.get("stack")), "-"))'; }
dire_try(){ # LABEL WANT RECIPE [layout options]: the open Dire table at DT, one of each, the result WANT ("-" none)
  local label=$1 want=$2; shift 2
  cmd "data merge block $DT {Items:[]}"; cmd "item replace block $DT container.1 with minecraft:air"; w 2
  layout "$@" | tail -n +2 | fill "$DT"
  w 5; same "$label" "$(dire_result)" "$want"
}

# ---- JEI. R on ITEM in hotbar slot 1 of the open inventory; the screen kind is echoed, the screenshot kept as NAME
# (raw in RAW, halved in SHOTS) and the GUI size saved as RAW/NAME.gui for card_cost.
lookup(){ # ITEM NAME
  cmd "item replace entity @s hotbar.0 with $1"; w 3; c select 1 >/dev/null
  c open-inventory >/dev/null; w 10
  read -r gx gy sx sy <<< "$(c ui | python3 -c '
import json, sys
d = json.load(sys.stdin); W, H = d["gui_size"]
s = next(x for x in d["widgets"] if x.get("id") == "slot-0")
print(int(W / 2), int(H - 4), int(s["bounds"][0] + 8), int(s["bounds"][1] + 8))')"
  c drag-at "$gx" "$gy" "$sx" "$sy" >/dev/null; w 20; c key r tap >/dev/null; w 30
  gui > "$RAW/$2.gui"; shot "$2" >&2
  screen_kind; close2
}
# The compressor card's cost text on screenshot NAME (`x400`; `?` when unreadable).
card_cost(){ # shellcheck disable=SC2046
  "$PY" tests/ingame-card-cost.py "$RAW/$1.png" $(cat "$RAW/$1.gui") 2>&1 | tail -1; }
card(){ # ITEM NAME: R on ITEM, echo the card's cost text
  local k; k=$(lookup "$1" "$2"); [ "$k" = mod ] || { echo "no recipe screen ($k)"; return; }
  card_cost "$2"
}

# The data pack giving the material tags vanilla leaves empty a stand-in member (tests/ingame-round3.sh's).
PACK=$GAME_DIR/saves/$WORLD/datapacks/avaritia_standalone_test
MEMBERS="tin=minecraft:coal_block lead=minecraft:dried_kelp_block silver=minecraft:bone_block nickel=minecraft:hay_block enderium=minecraft:slime_block"
write_pack(){
  mkdir -p "$PACK/data/c/tags/item/storage_blocks"
  echo '{"pack": {"description": "Avaritia standalone test", "pack_format": 94, "min_format": 94, "max_format": 999}}' > "$PACK/pack.mcmeta"
  local m; for m in $MEMBERS; do echo "{\"replace\": false, \"values\": [\"${m#*=}\"]}" > "$PACK/data/c/tags/item/storage_blocks/${m%%=*}.json"; done
}
packs(){ txt "datapack list enabled"; }

c --timeout 5 hello >/dev/null 2>&1 && { echo "FAIL something already answers on $SOCK"; exit 1; }
echo "== Avaritia standalone defaults in game: commit $COMMIT, $(date -u +%Y-%m-%dT%H:%MZ), world $WORLD in $GAME_DIR, phases $PHASES"
grep -v '^mod\.jei:' "$SAVED_MODS" > "$MODS_TXT" 2>/dev/null; echo "mod.jei:true" >> "$MODS_TXT"

# ======================================================================================================== phase 1
phase1(){
echo "== phase 1: defaults"
rm -rf "${GAME_DIR:?}/saves/${WORLD:?}"
set_config
launch; site
write_pack; cmd "reload"; w 60 # /reload finds the new folder (and enables it); enable it if it did not
packs | grep -q avaritia_standalone_test || { cmd "datapack enable \"file/avaritia_standalone_test\""; w 60; }
check "the stand-in tag pack is enabled" "$(packs)" avaritia_standalone_test

echo "== (1) Neutronium Compressor targets per material (Progress cost - 2, then one block at a time)"
X=0
for p in "iron minecraft:iron_block 400" "gold minecraft:gold_block 200" "lapis minecraft:lapis_block 400" \
         "redstone minecraft:redstone_block 500" "quartz minecraft:quartz_block 300" "copper minecraft:copper_block 400" \
         "tin minecraft:coal_block 400" "lead minecraft:dried_kelp_block 300" "silver minecraft:bone_block 300" \
         "nickel minecraft:hay_block 400" "enderium minecraft:slime_block 608"; do
  read -r m blk cost <<< "$p"
  r=$(count_at "$X" 100 20 "$blk" "$cost")
  same "$m: $((cost - 1)) blocks leave the output empty, block $cost makes the singularity ($blk)" "$r" \
    "$((cost - 1)) - 0 0 | - avaritia:${m}_singularity 1 0"
  X=$((X + 2))
done
cmd "setblock 0 100 24 avaritia:neutronium_compressor"; cmd "item replace block 0 100 24 container.0 with minecraft:iron_block 1"; w 5
same "  one iron block into an empty compressor: Progress 1 toward the Iron Singularity" "$(bstate 0 100 24)" "1 - 0 0"
open_at 0 100 24; shot compressor-screen-iron; echo "  (by eye: compressor-screen-iron shows 1 / 400)"; c close >/dev/null; w 3
echo "-- the JEI compressor cards' cost text (read glyph by glyph off the screenshot)"
for p in "iron 400" "gold 200" "lapis 400" "redstone 500" "quartz 300" "copper 400"; do
  read -r m cost <<< "$p"
  same "the ${m} card shows x$cost (not GTNH's count)" "$(card "avaritia:${m}_singularity" "card-$m")" "x$cost"
done

# The stand-in members would add their singularities to the catalyst's optional entries (check 4): off again.
cmd "datapack disable \"file/avaritia_standalone_test\""; w 60
nocheck "the stand-in tag pack disabled again" "$(packs)" avaritia_standalone_test

echo "== (6) a compressor saved above the lowered target (Progress 5000, target 400)"
S6="20 100 24"
cmd "setblock $S6 avaritia:neutronium_compressor"; w 2
cmd "data merge block $S6 {Processing:\"avaritia:iron_singularity\",Progress:5000,Ingredient:\"minecraft:iron_block\"}"; w 20
same "after 20 ticks: 12 Iron Singularities out, Progress 200 (5000 - 12 x 400)" "$(bstate "$S6")" "200 avaritia:iron_singularity 12 0"
cmd "item replace block $S6 container.0 with minecraft:iron_block 64"; w 10
same "  the next 64 iron blocks bring it to 264" "$(bstate "$S6")" "264 avaritia:iron_singularity 12 0"
S6B="22 100 24"
cmd "setblock $S6B avaritia:neutronium_compressor"; cmd "item replace block $S6B container.1 with avaritia:iron_singularity 64"; w 2
cmd "data merge block $S6B {Processing:\"avaritia:iron_singularity\",Progress:5000,Ingredient:\"minecraft:iron_block\"}"; w 20
same "with the output full (64) it waits at 5000" "$(bstate "$S6B")" "5000 avaritia:iron_singularity 64 0"
cmd "item replace block $S6B container.1 with avaritia:iron_singularity 63"; w 10
same "  one taken: it makes one more and continues (4600)" "$(bstate "$S6B")" "4600 avaritia:iron_singularity 64 0"

echo "== (3) a music disc makes 8 Record Fragments"
cmd "setblock 10 100 2 minecraft:crafting_table"; cmd "setblock 6 100 2 avaritia:triple_craft"; w 3
cmd "gamemode survival"; cmd "clear @s"
open_at 10 100 2
same "the crafting table opens (a 3x3 grid)" "$(screen_kind) $(craft_size)" "inventory 3"
for d in 13 pigstep lava_chicken; do
  printf '0 minecraft:music_disc_%s\n' "$d" | click_fill 100
  r=$(grid); same "music_disc_$d alone in a crafting table: 8 Record Fragments" "$r | $(slot_of 200)" "music_disc_$d:1 - - - - - - - - | avaritia:record_fragment 8"
  if [ "${r%% *}" != "music_disc_$d:1" ]; then # what the screen was when the clicks did not land
    shot "disc-$d-missed"; echo "  screen: $(c screen | python3 -c 'import json, sys; d = json.load(sys.stdin); print({k: d.get(k) for k in ("screen", "craft_size", "recipe_book", "container", "carried")})')"
    echo "  the last clicks' replies:"; tail -n 12 "$RAW/clicks.txt" | cut -c1-600
    echo "  the last agent input:"; c input-log --limit 40 | python3 -c 'import json, sys; [print("   ", e["tick"], e.get("line") or e) for e in json.load(sys.stdin)["events"]]' 
  fi
  c click-slot 200 shift >/dev/null; w 3
  check "  shift-taken: 8 fragments in the inventory, the disc used" "$(counts)" "^record_fragment=8$"
  cmd "clear @s"; w 3
done
printf '0 minecraft:music_disc_13\n1 minecraft:music_disc_cat\n' | click_fill 100
same "two discs in the grid make nothing (one ingredient)" "$(grid) | $(slot_of 200)" "music_disc_13:1 music_disc_cat:1 - - - - - - - | - 0"
clear_grid 100
c close >/dev/null; w 3
open_at 6 100 2
printf '0 minecraft:music_disc_13\n' | click_fill 100000
same "a disc in the Double Compressed Crafting Table: 8 Record Fragments" "$(slot_of 100009)" "avaritia:record_fragment 8"
c close >/dev/null; w 3; cmd "clear @s"; cmd "gamemode creative"
same "R on the Record Fragment opens the recipe screen (by eye: the Crafting card with the disc)" "$(lookup avaritia:record_fragment fragment-r)" mod

echo "== (4) the Infinity Catalyst needs the Record Fragment"
DT="14 100 2"; cmd "setblock $DT avaritia:dire_crafting"; w 3
open_at 14 100 2
same "the Dire Crafting Table opens" "$(screen_title)" "Dire Crafting Table"
n=$(layout infinity_catalyst | tail -n +2 | wc -l)
echo "  the plain-install layout: $n inputs ($(layout infinity_catalyst | tail -n +2 | awk '{print $2}' | sed 's/^[a-z]*://' | xargs))"
check "  the Record Fragment is one of them" "$(layout infinity_catalyst)" "avaritia:record_fragment"
dire_try "the full layout without the Record Fragment makes nothing" - infinity_catalyst skip=avaritia:record_fragment
dire_try "with it: the Infinity Catalyst" avaritia:infinity_catalyst infinity_catalyst
c close >/dev/null; w 3
same "R on the Infinity Catalyst opens the recipe screen (by eye: the fragment among the inputs)" "$(lookup avaritia:infinity_catalyst catalyst-r)" mod

echo "== (7) extras/datapacks/gtnh-costs: GTNH's counts, then the standalone ones again"
rm -rf "$GAME_DIR/saves/$WORLD/datapacks/gtnh-costs"; cp -a extras/datapacks/gtnh-costs "$GAME_DIR/saves/$WORLD/datapacks/gtnh-costs"
cmd "reload"; w 60
if packs | grep -q 'file/gtnh-costs'; then ok "/reload picks up and enables the copied pack (datapack list: file/gtnh-costs)"
else no "/reload enables the copied pack" "$(packs)"; cmd "datapack enable \"file/gtnh-costs\""; w 60; fi
check "  datapack list enabled shows file/gtnh-costs" "$(packs)" "file/gtnh-costs"
same "iron: 7295 blocks leave the output empty, block 7296 makes it" "$(count_at 0 100 28 minecraft:iron_block 7296)" "7295 - 0 0 | - avaritia:iron_singularity 1 0"
same "gold: 1214 blocks leave the output empty, block 1215 makes it" "$(count_at 2 100 28 minecraft:gold_block 1215)" "1214 - 0 0 | - avaritia:gold_singularity 1 0"
same "the JEI iron card shows x7296" "$(card avaritia:iron_singularity card-iron-gtnh)" x7296
same "the JEI gold card shows x1215" "$(card avaritia:gold_singularity card-gold-gtnh)" x1215
S7="4 100 28"
cmd "setblock $S7 avaritia:neutronium_compressor"; w 2
cmd "data merge block $S7 {Processing:\"avaritia:iron_singularity\",Progress:5000,Ingredient:\"minecraft:iron_block\"}"; w 20
same "a compressor at Progress 5000 under the pack makes nothing (5000 < 7296)" "$(bstate "$S7")" "5000 - 0 0"
cmd "datapack disable \"file/gtnh-costs\""; w 60
nocheck "the pack disabled" "$(packs)" "file/gtnh-costs"
same "  that compressor completes against 400: 12 Iron Singularities, Progress 200" "$(bstate "$S7")" "200 avaritia:iron_singularity 12 0"
same "  iron counts 400 again" "$(count_at 0 100 28 minecraft:iron_block 400)" "399 - 0 0 | - avaritia:iron_singularity 1 0"
same "  the JEI iron card shows x400 again" "$(card avaritia:iron_singularity card-iron-after)" x400
c options-set chatVisibility 0 >/dev/null; c save >/dev/null; w 10
shutdown
}

# ======================================================================================================== phase 2
phase2(){
echo "== phase 2: craftingOnly = true, survival, from 160 diamonds, 16 Nether Stars and 81 crafting tables"
set_config craftingOnly true
launch
cmd "setblock 10 100 2 minecraft:crafting_table"; cmd "setblock 20 100 2 minecraft:air"; w 3
cmd "gamemode survival"; cmd "clear @s"
for g in "minecraft:diamond 160" "minecraft:nether_star 16" "minecraft:crafting_table 81"; do cmd "give @s $g"; done; w 5
same "the inventory: only those" "$(counts)" "crafting_table=81 diamond=160 nether_star=16"
open_at 10 100 2
# Move N of ITEM from the inventory into grid cell CELL (100 + cell), one right-click per item.
inv_slot(){ c screen | python3 -c '
import json, sys
s = [x for x in json.load(sys.stdin)["slots"] if x["slot"] < 36 and x.get("item") == sys.argv[1]]
if s: b = max(s, key=lambda x: x["count"]); print(b["slot"], b["count"])' "$1"; }
put(){ # ITEM CELL N
  local item=$1 cell=$2 n=$3 src have k i
  while [ "$n" -gt 0 ]; do
    read -r src have <<< "$(inv_slot "$item")"
    [ -n "$src" ] || { echo "  (no $item left for cell $cell)"; return 1; }
    k=$(( n < have ? n : have ))
    c click-slot "$src" >/dev/null
    for ((i = 0; i < k; i++)); do c click-slot $((100 + cell)) right >/dev/null; done
    c click-slot "$src" >/dev/null; n=$((n - k)); w 3
  done
}
craft(){ # NAME WANT-COUNTS: shift-click the result, check the inventory
  same "$1: the result" "$(slot_of 200 | cut -d' ' -f1)" "$2"
  c click-slot 200 shift >/dev/null; w 5
  same "  shift-crafted: the inventory" "$(counts)" "$3"
  same "  the grid is empty" "$(grid)" "- - - - - - - - -"
}
for cell in 0 2 4 6 8; do put minecraft:diamond "$cell" 32; done
same "5 x 32 diamonds in an X" "$(grid)" "diamond:32 - diamond:32 - diamond:32 - diamond:32 - diamond:32"
craft "Diamond Lattice" avaritia:diamond_lattice "crafting_table=81 diamond_lattice=32 nether_star=16"
for cell in 0 2 3 5; do put avaritia:diamond_lattice "$cell" 8; done; for cell in 1 4; do put minecraft:nether_star "$cell" 8; done
same "DSD / DSD, 8 each" "$(grid)" "diamond_lattice:8 nether_star:8 diamond_lattice:8 diamond_lattice:8 nether_star:8 diamond_lattice:8 - - -"
craft "Crystal Matrix Ingot" avaritia:crystal_matrix_ingot "crafting_table=81 crystal_matrix_ingot=8"
for cell in 0 1 2 3 4 5 6 7 8; do put minecraft:crafting_table "$cell" 9; done
craft "Compressed Crafting Table" avaritia:double_craft "crystal_matrix_ingot=8 double_craft=9"
for cell in 0 1 2 3 4 5 6 7 8; do put avaritia:double_craft "$cell" 1; done
craft "Double Compressed Crafting Table" avaritia:triple_craft "crystal_matrix_ingot=8 triple_craft=1"
for cell in 0 1 2 3 5 6 7 8; do put avaritia:crystal_matrix_ingot "$cell" 1; done; put avaritia:triple_craft 4 1
craft "Dire Crafting Table" avaritia:dire_crafting "dire_crafting=1"
c close >/dev/null; w 3
tpp 20.5 101 4.5 180 30
r=$(c place 20 100 2 --item avaritia:dire_crafting); w 3
check "the Dire Crafting Table places" "$(c block 20 100 2)" "avaritia:dire_crafting"
open_at 20 100 2
same "  and opens" "$(screen_title)" "Dire Crafting Table"
same "  with its 9x9 grid and result (82 menu slots)" "$(c screen | python3 -c 'import json, sys; print(len([s for s in json.load(sys.stdin).get("slots", []) if s["slot"] >= 100000]))')" 82
DT="20 100 2"
dire_try "still gone: an extreme recipe (the Infinity Catalyst)" - infinity_catalyst
dire_try "still gone: an extreme recipe (the Neutron Collector)" - neutron_collector
c close >/dev/null; w 3; cmd "clear @s"
open_at 10 100 2
printf '0 minecraft:music_disc_13\n' | click_fill 100
same "still gone: a disc makes no Record Fragment" "$(slot_of 200)" "- 0"
clear_grid 100
for cell in 0 1 2 3 4 5 6 7 8; do echo "$cell avaritia:crystal_matrix_ingot"; done | click_fill 100
same "still gone: nine Crystal Matrix Ingots make no Crystal Matrix block" "$(slot_of 200)" "- 0"
clear_grid 100
c close >/dev/null; w 3
cmd "setblock 24 100 2 avaritia:neutronium_compressor"; cmd "item replace block 24 100 2 container.0 with minecraft:iron_block 1"; w 10
same "still gone: the compressor takes no iron (no recipe)" "$(bstate 24 100 2)" "- - 0 1"
cmd "gamemode creative"; c options-set chatVisibility 0 >/dev/null
shutdown
}

# ======================================================================================================== phase 3
con(){ echo "$*" >&7; sleep 1; }
con_reply(){ local n; n=$(wc -l < "$SERVER_DIR/server.out"); echo "$*" >&7; sleep 2; tail -n +"$((n + 1))" "$SERVER_DIR/server.out"; }
phase3(){
echo "== phase 3: a dedicated server (costMultiplier 1) and a JEI client whose own config is costModifier 4"
APP=$SERVER_DIR/app
set_config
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
  -e 's/^view-distance=.*/view-distance=4/' -e 's/^simulation-distance=.*/simulation-distance=4/' -e 's/^level-name=.*/level-name=standalone/' "$SERVER_DIR/server.properties"
printf '[general]\nendestGriefing = false\n[balance]\ncostModifier = 0\ncostMultiplier = 1\n' > "$SERVER_DIR/config/avaritia.toml"
echo "mod.jei:true" > "$SERVER_DIR/sunrise-mods.txt"
rm -f "$SERVER_DIR/console.fifo"; mkfifo "$SERVER_DIR/console.fifo"
( cd "$SERVER_DIR" && exec "$APP/sunrise-client" --dedicated --resources "$RESOURCES" --port "$PORT" --nogui < console.fifo > server.out 2>&1 ) &
SERVER_PID=$!
exec 7> "$SERVER_DIR/console.fifo"
for _ in $(seq 1 120); do grep -q 'Done (' "$SERVER_DIR/server.out" 2>/dev/null && break; sleep 2; done
if ! grep -q 'Done (' "$SERVER_DIR/server.out"; then
  skip "phase 3: the dedicated server did not start: $(tail -3 "$SERVER_DIR/server.out" | tr '\n' ' ' | head -c 300)"; return
fi
CL=$GAME_DIR/client-std
rm -rf "${CL:?}/saves"; mkdir -p "$CL/config" "$GAME_DIR/players/$NAME"
echo "mod.jei:true" > "$CL/sunrise-mods.txt"; cp "$GAME_DIR/options.txt" "$CL/" 2>/dev/null
printf '[general]\nendestGriefing = false\n[balance]\ncostModifier = 4\ncostMultiplier = 0\n' > "$CL/config/avaritia.toml"
"$APP/sunrise-client" --resources "$RESOURCES" --control "${WINDOW_ARGS[@]}" --control-socket "$SOCK" --game-dir "$CL" \
  --player-dir "$GAME_DIR/players/$NAME" --name "$NAME" --world StdLocal --creative --test-terrain --render-distance 4 \
  > "$GAME_DIR/../$(basename "$GAME_DIR")-$NAME.log" 2>&1 &
CLIENT_PID=$!
for _ in $(seq 1 150); do c hello >/dev/null 2>&1 && break; sleep 2; done
c --timeout 240 wait-ready >/dev/null || { skip "phase 3: the client did not start"; return; }
c options-set tutorialStep none >/dev/null; c options-set chatVisibility 2 >/dev/null; cmd "gamemode creative"; w 20
same "the client's own world: its card shows its own cost, (400 + 4) x 1" "$(card avaritia:iron_singularity std-local-iron)" x404
c disconnect >/dev/null 2>&1; sleep 3
c connect "127.0.0.1:$PORT" >/dev/null; c --timeout 240 wait-ready >/dev/null; w 40
con "gamemode creative $NAME"; c options-set chatVisibility 2 >/dev/null
check "the client joined the server" "$(grep -c "$NAME joined the game" "$SERVER_DIR/server.out")" '[1-9]'
cmd(){ con "execute as $NAME at @s run $*"; }
same "on the server the card shows the server's cost, (400 + 0) x 2" "$(card avaritia:iron_singularity std-server-iron)" x800
con "forceload add 0 0 40 40"; con "setblock 30 -60 30 avaritia:neutronium_compressor"; con "item replace block 30 -60 30 container.0 with minecraft:iron_block 1"
con "data merge block 30 -60 30 {Progress:798}"; con "item replace block 30 -60 30 container.0 with minecraft:iron_block 1"; sleep 1
k1=$(con_reply "data get block 30 -60 30"); con "item replace block 30 -60 30 container.0 with minecraft:iron_block 1"; sleep 1; k2=$(con_reply "data get block 30 -60 30")
if echo "$k1" | grep -q "Progress: 799" && ! echo "$k1" | grep -q "Slot: 1b" && echo "$k2" | grep -q 'Slot: 1b, id: "avaritia:iron_singularity"\|id: "avaritia:iron_singularity".*Slot: 1b'; then
  ok "the server's compressor makes the Iron Singularity at 800 blocks, not at 799"
else no "the server's compressor costs 800" "at 799: $(echo "$k1" | grep -o 'Progress: [0-9]*\|iron_singularity' | xargs) | at 800: $(echo "$k2" | grep -o 'Progress: [0-9]*\|iron_singularity' | xargs)"; fi
c options-set chatVisibility 0 >/dev/null
stop_multiplayer
}

on 1 && phase1
on 2 && phase2
on 3 && phase3
echo "RESULT pass=$pass fail=$fail skip=$skips"
[ "$fail" = 0 ]
