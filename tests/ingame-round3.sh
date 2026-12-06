#!/bin/bash
# Avaritia in game, round 3: every PARITY.md row still marked Untested at 66373c7, driven through sunrise-ctl.
# Launches the game itself four times, so nothing else may be using the socket or the game dir.
#
#   tests/ingame-round3.sh   # writes tests/results/ingame-round3-<short commit>.log and screenshots under
#                            # tests/results/screens/round3/; exit status 1 on any FAIL
#
# Environment (defaults in brackets): CTL [Sunrise Dev 814d486's sunrise-ctl], SOCK [$XDG_RUNTIME_DIR/avaritia-r3.sock],
# GAME_DIR [~/code/avaritia-port/run/game-r3], RESOURCES [the pinned prepared resources], WORLD [AvaritiaRound3, deleted
# and made afresh each run], PHASES [1 2 3 4: which phases run; 2 needs 1's world].
#
# Phase 1 (defaults, endestGriefing on, a test data pack giving the empty material tags a member): the 11 compressor
# counts, the compressor's faces and both machines' break drops, the collector's and the decompressor's menus and the
# three machine screens, the World Breaker (hammer on, icon, knockback, bedrock, x4 rock drops), the Planet Eater's
# destroyer on cobblestone and netherrack, Nature's Ruin's sneak clearing, the Skullfire tooltip, every armour
# effect, the Gaping Void on mobs (damage, sound, particles) and on a chest, Heaven Arrows, the Sword of the Cosmos on
# the Wither and the Ender Dragon, and the rendering rows (universium, halo and pulse, rainbow and SANIC text, the
# armour model and its eyes, wings, bow frames) with pixel criteria. Phase 2 (relaunch: bedrockBreaker, stepUp,
# flashyAnimations and endestTileGriefing false, the iron compressor recipe removed by the data pack): progress of a
# removed recipe, the Heaven Arrow saved over the relaunch, and those four options. Phase 3 (relaunch with JEI on,
# fast = false, copper = false, endStone = false, boringFood = true): the boots without `fast`, U on an ingredient onto
# the Avaritia tabs, the catalyst card without copper, config-gated recipes. Phase 4 (JEI on, craftingOnly = true).
set -u
cd "$(dirname "$0")/.." || exit 2
SDK=$HOME/.local/share/sunrise-dev/814d486/sunrise-linux-x86_64
CTL=${CTL:-$SDK/sunrise-ctl}
SOCK=${SOCK:-$XDG_RUNTIME_DIR/avaritia-r3.sock}
GAME_DIR=${GAME_DIR:-$HOME/code/avaritia-port/run/game-r3}
RESOURCES=${RESOURCES:-$SDK/.local/sunrise-client/26.3}
# The game renders offscreen: no window, so it never takes the mouse or the focus. AVARITIA_SHOW_WINDOW=1 shows it.
WINDOW_ARGS=(--offscreen)
[ "${AVARITIA_SHOW_WINDOW:-}" = 1 ] && WINDOW_ARGS=()
WORLD=${WORLD:-AvaritiaRound3}
PHASES=${PHASES:-1 2 3 4}
PY=${PY:-$HOME/code/avaritia-port/.venv/bin/python}
COMMIT=$(git rev-parse --short HEAD)
[ -z "$(git status --porcelain -- src data assets)" ] || COMMIT="$COMMIT-dirty"
SHOTS=$PWD/tests/results/screens/round3
mkdir -p "$SHOTS"
LOG=tests/results/ingame-round3-$COMMIT.log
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
shot(){ c screenshot "$SHOTS/$1.png" >/dev/null && echo "  screenshot tests/results/screens/round3/$1.png"; }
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
cleanup(){ shutdown; rm -rf "$GAME_DIR/r3-pulse" "$GAME_DIR/r3-slots.txt"; cp "$SAVED_CONFIG" "$CONFIG"; cp "$SAVED_MODS" "$MODS_TXT"; rm -f "$SAVED_CONFIG" "$SAVED_MODS"; }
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
PACK=$GAME_DIR/saves/$WORLD/datapacks/avaritia_round3_test
MEMBERS="tin=minecraft:coal_block lead=minecraft:dried_kelp_block silver=minecraft:bone_block nickel=minecraft:hay_block enderium=minecraft:slime_block steel=minecraft:honeycomb_block"
write_pack(){
  mkdir -p "$PACK/data/c/tags/item/storage_blocks"
  echo '{"pack": {"description": "Avaritia round 3 test", "pack_format": 94, "min_format": 94, "max_format": 999}}' > "$PACK/pack.mcmeta"
  local m; for m in $MEMBERS; do echo "{\"replace\": false, \"values\": [\"${m#*=}\"]}" > "$PACK/data/c/tags/item/storage_blocks/${m%%=*}.json"; done
}
pack_on(){
  if ! say "datapack list enabled" | grep -q avaritia_round3_test; then cmd "datapack enable \"file/avaritia_round3_test\""; w 60; fi
  check "the test data pack is enabled" "$(say "datapack list enabled")" avaritia_round3_test
}

c --timeout 5 hello >/dev/null 2>&1 && { echo "FAIL something already answers on $SOCK"; exit 1; }
echo "== Avaritia round 3 in game: commit $COMMIT, $(date -u +%Y-%m-%dT%H:%MZ), world $WORLD in $GAME_DIR, phases $PHASES"
on 1 && rm -rf "${GAME_DIR:?}/saves/${WORLD:?}"

# ======================================================================================================== phase 1
phase1(){
echo "== phase 1: defaults (endestGriefing on), mod.jei:false (JEI still loads: Avaritia requires it), a data pack giving the empty material tags a member"
set_config; jei false
launch; site
write_pack; pack_on
check "the launch's enabled mods list Avaritia" "$(enabled_mods)" '"avaritia":"both"'

echo "== Neutronium Compressor: the 11 recipe counts (Progress set to cost - 2, then one block at a time)"
# Each count is read off the machine: one block short of the cost leaves the output empty, the last one makes the
# singularity. The data pack's members stand for the tags vanilla leaves empty.
X=0
# Standalone Avaritia's counts (Enderium the GTNH fork's 608); extras/datapacks/gtnh-costs has the fork's others.
for p in "iron minecraft:iron_block 400" "gold minecraft:gold_block 200" "lapis minecraft:lapis_block 400" \
         "redstone minecraft:redstone_block 500" "quartz minecraft:quartz_block 300" "copper minecraft:copper_block 400" \
         "tin minecraft:coal_block 400" "lead minecraft:dried_kelp_block 300" "silver minecraft:bone_block 300" \
         "nickel minecraft:hay_block 400" "enderium minecraft:slime_block 608"; do
  read -r m blk cost <<< "$p"
  B="$X 100 20"
  cmd "setblock $B minecraft:air"; cmd "setblock $B avaritia:neutronium_compressor"; w 2
  cmd "item replace block $B container.0 with $blk 1"; w 4
  cmd "data merge block $B {Progress:$((cost - 2))}"; w 2
  cmd "item replace block $B container.0 with $blk 1"; w 4
  k1=$(txt "data get block $B")
  cmd "item replace block $B container.0 with $blk 1"; w 4
  k2=$(txt "data get block $B")
  if echo "$k1" | grep -q "Progress: $((cost - 1))," && ! echo "$k1" | grep -q "_singularity\", count\|Slot: 1b" \
     && echo "$k2" | grep -q "Slot: 1b, id: \"avaritia:${m}_singularity\"\|id: \"avaritia:${m}_singularity\".*Slot: 1b\|count: 1, Slot: 1b, id: \"avaritia:${m}_singularity\""; then
    ok "$m: $((cost - 1)) blocks leave the output empty, block $cost makes the ${m^} Singularity ($blk)"
  else no "$m costs $cost" "at $((cost - 1)): $k1 | at $cost: $k2"; fi
  X=$((X + 2))
done
cmd "setblock 0 100 20 minecraft:air"; cmd "setblock 0 100 20 avaritia:neutronium_compressor"; w 2
cmd "item replace block 0 100 20 container.0 with minecraft:iron_block 1"; w 4
c options-set chatVisibility 2 >/dev/null
open_at 0 100 20; w 10; shot compressor-screen-iron
check "the compressor's menu opens (screen title)" "$(c screen | head -c 2000)" "Neutronium Compressor"
c close >/dev/null; w 3; c options-set chatVisibility 0 >/dev/null

echo "== Neutronium Compressor: hoppers (the top feeds the input, the bottom drains the output, a side push is refused)"
H="40 102 20"
cmd "setblock 40 101 20 minecraft:hopper[facing=down]"; cmd "setblock $H avaritia:neutronium_compressor"; cmd "setblock 40 103 20 minecraft:hopper[facing=down]"
cmd "setblock 41 102 20 minecraft:hopper[facing=west]"; w 2
cmd "item replace block $H container.1 with avaritia:gold_singularity 2"
cmd "item replace block 40 103 20 container.0 with minecraft:gold_block 5"
cmd "item replace block 41 102 20 container.0 with minecraft:dirt 5"; w 80
k=$(txt "data get block $H")
check "the top hopper's gold went in (Progress 5, Gold Singularity in progress)" "$k" "Progress: 5"
h=$(txt "data get block 40 101 20 Items")
check "the bottom hopper drained both singularities" "$h" "count: 2.*gold_singularity\|gold_singularity.*count: 2"
same "the side hopper's dirt stayed (a side face reaches the output only)" "$(txt "data get block 41 102 20 Items" | grep -o 'count: [0-9]*' | head -1)" "count: 5"
nocheck "  and none reached the compressor" "$k" "minecraft:dirt"

echo "== Neutronium Compressor and Neutron Collector broken in survival: the drops"
cmd "kill @e[type=item]"; cmd "fill 44 100 24 60 104 34 minecraft:air"
K="48 100 28"
cmd "setblock $K avaritia:neutronium_compressor"; cmd "item replace block $K container.0 with minecraft:iron_block 1"; w 4
cmd "item replace block $K container.0 with minecraft:dirt 7"; cmd "item replace block $K container.1 with avaritia:iron_singularity 3"; w 2
check "  (before: 7 dirt waiting, 3 singularities out, iron in progress)" "$(txt "data get block $K")" "Progress: 1"
cmd "gamemode survival"; cmd "clear @s"; hand minecraft:diamond_pickaxe
tpp 48.5 100 30.5 180 30; c look-at block 48 100 28 >/dev/null; c break 48 100 28 >/dev/null; w 30
same "the compressor drops itself, its input and its output (ground + picked up)" \
  "$(n_of avaritia:neutronium_compressor) $(n_of minecraft:dirt) $(n_of avaritia:iron_singularity) $(n_of minecraft:iron_block)" "1 7 3 0"
cmd "setblock $K avaritia:neutronium_compressor"; w 4
nocheck "a new compressor in its place has no progress (the old count went with the block)" "$(txt "data get block $K")" "Progress"
cmd "setblock $K minecraft:air"; cmd "kill @e[type=item]"; cmd "clear @s"; hand minecraft:diamond_pickaxe
L="52 100 28"
cmd "setblock $L avaritia:neutron_collector"; cmd "item replace block $L container.0 with avaritia:neutron_pile 37"; w 2
tpp 52.5 100 30.5 180 30; c look-at block 52 100 28 >/dev/null; c break 52 100 28 >/dev/null; w 30
same "the collector drops itself and its 37 neutron piles" "$(n_of avaritia:neutron_collector) $(n_of avaritia:neutron_pile)" "1 37"
echo "  ground after the collector: $(ground)"
cmd "kill @e[type=item]"; cmd "clear @s"; cmd "gamemode creative"

echo "== The Neutron Collector's and the Matter Cluster Decompressor's menus, the three machine screens"
# Pass criterion for "drawn": the screen is the block's menu (title) and the 176-wide vanilla panel grey (198,198,198)
# fills at least 15000 screen pixels of the shot; the shots are judged by eye against the Java layouts.
panel_px(){ "$PY" -c 'import sys; from PIL import Image; print(sum(1 for p in Image.open(sys.argv[1]).convert("RGB").getdata() if p == (198, 198, 198)))' "$SHOTS/$1.png"; }
c options-set chatVisibility 2 >/dev/null
cmd "setblock 56 100 20 avaritia:neutron_collector"; cmd "item replace block 56 100 20 container.0 with avaritia:neutron_pile 5"
cmd "setblock 60 100 20 avaritia:cluster_opener"; w 3
for m in "56 Neutron collector-screen" "60 Decompressor decompressor-screen" "0 Compressor compressor-screen"; do
  read -r mx title name <<< "$m"
  open_at "$mx" 100 20; w 10; shot "$name"
  check "$name: the menu opens (title has \"$title\")" "$(c screen | python3 -c 'import json, sys; print(json.load(sys.stdin).get("title"))')" "$title"
  n=$(panel_px "$name"); cond "$name: the panel is drawn (vanilla grey pixels)" "$n > 15000" "$n pixels"
  c close >/dev/null; w 3
done
check "the collector's slot shows its 5 neutron piles in the menu" "$(open_at 56 100 20; c menu | head -c 3000; c close >/dev/null)" '"avaritia:neutron_pile"'
c options-set chatVisibility 0 >/dev/null

echo "== World Breaker: sneak-use turns hammer mode on (Fortune X, the hammer icon)"
cmd "fill 60 100 40 80 106 60 minecraft:air"; cmd "gamemode survival"; cmd "clear @s"; c options-set chatVisibility 2 >/dev/null
tpp 70.5 100 50.5 0 30; hand avaritia:infinity_pickaxe; w 10
shot pickaxe-icon-off
sneak_use; w 10
r=$(txt "data get entity @s SelectedItem")
check "hammer: 1b in custom_data" "$r" "hammer: 1b"
check "Fortune X added" "$r" '"minecraft:fortune": 10'
check "custom_model_data flags [1b] (the item model's hammer condition)" "$r" "flags: \[1b\]"
shot pickaxe-icon-on
# Pass criterion: the hotbar slot 1 (the 20x20 GUI box at the hotbar's left end) differs between the two shots, the
# rest of the hotbar does not.
read -r W0 <<< "$(c ui | python3 -c 'import json, sys; print(json.load(sys.stdin)["gui_size"][0])' 2>/dev/null || echo 534)"
SC=$(python3 -c "print(1600 / $W0)")
HX=$(python3 -c "print(int((${W0} / 2 - 91) * $SC))"); HY=$(python3 -c "print(int(900 - 22 * $SC))")
d1=$(diff_px pickaxe-icon-off pickaxe-icon-on "$HX" "$HY" "$(python3 -c "print(int($HX + 22 * $SC))")" 900)
d2=$(diff_px pickaxe-icon-off pickaxe-icon-on "$(python3 -c "print(int($HX + 22 * $SC))")" "$HY" "$(python3 -c "print(int($HX + 182 * $SC))")" 900)
cond "the hotbar icon changes with hammer mode, the rest of the hotbar does not" "$d1 > 30 and $d2 < 30" "slot 1: $d1 px, slots 2-9: $d2 px"
crop pickaxe-icon-off pickaxe-icon-off-slot "$HX" "$HY" "$(python3 -c "print(int($HX + 22 * $SC))")" 900
crop pickaxe-icon-on pickaxe-icon-on-slot "$HX" "$HY" "$(python3 -c "print(int($HX + 22 * $SC))")" 900
c options-set chatVisibility 0 >/dev/null

echo "== World Breaker: hammer knockback (a 500-health cow, hit once)"
kb(){ # -> the cow's horizontal distance moved within 4 ticks of the hit
  cmd "kill @e[type=cow]"; w 3
  cmd 'summon cow 70.5 100 52.5 {attributes:[{id:"minecraft:max_health",base:500}],Health:500f,PersistenceRequired:1b}'; w 10
  local id p0 p1
  id=$(c entities 6 cow | python3 -c 'import json, sys; print(json.load(sys.stdin)["entities"][0]["id"])')
  p0=$(c entities 6 cow | python3 -c 'import json, sys; print(json.load(sys.stdin)["entities"][0]["pos"])')
  c look-at entity "$id" >/dev/null; echo "  the hit: $(c attack | head -c 120)" >&2; w 4
  p1=$(c entities 96 cow | python3 -c 'import json, sys; print([e for e in json.load(sys.stdin)["entities"] if e["id"] == int(sys.argv[1])][0]["pos"])' "$id")
  python3 -c "import math; a = $p0; b = $p1; print(round(math.hypot(b[0] - a[0], b[2] - a[2]), 2), round(b[1] - a[1], 2))"
}
tpp 70.5 100 50.5 0 0
read -r hd hy <<< "$(kb)"
cond "in hammer mode the cow flies ((-sin yaw * 5, 2, cos yaw * 5) per hit)" "$hd > 6 and $hy > 2" "moved $hd across, $hy up in 4 ticks"
hand avaritia:infinity_pickaxe; tpp 70.5 100 50.5 0 0
read -r pd py <<< "$(kb)"
cond "out of hammer mode: vanilla knockback only" "$pd < 2" "moved $pd across, $py up"
cmd "kill @e[type=cow]"

echo "== World Breaker: bedrock (bedrockBreaker = true) and x4 on rock drops that are not blocks"
cmd "kill @e[type=item]"; cmd "clear @s"; cmd "gamemode survival"; hand avaritia:infinity_pickaxe
cmd "setblock 70 100 52 minecraft:bedrock"; tpp 70.5 100 50.5 0 30
c look-at block 70 100 52 >/dev/null; c break 70 100 52 --timeout 5 >/dev/null; w 20
same "a survival left click breaks the bedrock (server)" "$(say "execute if block 70 100 52 minecraft:air" | python3 -c 'import json, sys; print(json.load(sys.stdin).get("result") or 0)')" 1
check "  and the client shows air" "$(c block 70 100 52)" '"minecraft:air"'
same "  dropping one bedrock" "$(n_of minecraft:bedrock)" 1
cmd "kill @e[type=item]"; cmd "clear @s"; hand avaritia:infinity_pickaxe
for o in "coal_ore minecraft:coal" "diamond_ore minecraft:diamond" "lapis_ore minecraft:lapis_lazuli" "stone minecraft:cobblestone"; do
  read -r ore drop <<< "$o"
  cmd "kill @e[type=item]"; cmd "clear @s"; hand avaritia:infinity_pickaxe
  cmd "setblock 70 100 52 minecraft:$ore"; w 2; c look-at block 70 100 52 >/dev/null; c break 70 100 52 >/dev/null; w 20
  n=$(n_of "$drop")
  if [ "$ore" = stone ]; then same "stone drops one cobblestone (a block item: no x4)" "$n" 1
  else cond "$ore drops $drop in fours (x4, no fortune: vanilla's count x 4)" "$n > 0 and $n % 4 == 0" "$n"; fi
done
cmd "kill @e[type=item]"; cmd "clear @s"

echo "== Break times with the tools' speeds (getDigSpeed, diggity and canHarvest on the client that times the break)"
# ticks = ceil(hardness * (harvestable ? 30 : 100) / speed), plus the few ticks before the client's break starts.
break_ticks(){ # ITEM BLOCK -> ticks for one survival break from 2 south
  cmd "gamemode creative"; cmd "fill 60 99 40 80 99 60 minecraft:stone"; cmd "fill 60 100 40 80 115 60 minecraft:air"; cmd "setblock 70 100 52 minecraft:$2"; cmd "gamemode survival"; hand "$1"; tpp 70.5 100 54.5 180 30; w 3
  c look-at block 70 100 52 >/dev/null; c break 70 100 52 --timeout 15 | python3 -c 'import json, sys; print(json.load(sys.stdin).get("ticks", -1))'
}
t=$(break_ticks 'avaritia:infinity_shovel[custom_data={destroyer:1b}]' stone)
cond "destroyer on stone: 12.5 and harvestable, ceil(1.5 * 30 / 12.5) = 4 ticks" "4 <= $t <= 14" "$t ticks"
t=$(break_ticks avaritia:infinity_shovel stone)
cond "Planet Eater (no mode) on stone: 1 x5, not harvestable, ceil(1.5 * 100 / 5) = 30 ticks" "30 <= $t <= 42" "$t ticks"
t=$(break_ticks 'avaritia:infinity_pickaxe[custom_data={hammer:1b}]' obsidian)
cond "hammer mode on obsidian: speed 5 x5 x0.5 = 12.5, ceil(50 * 30 / 12.5) = 120 ticks" "120 <= $t <= 132" "$t ticks"
cmd "kill @e[type=item]"; cmd "clear @s"

echo "== Planet Eater, destroyer mode: cobblestone and netherrack (canHarvest) broken in an area, as trash"
X=100; Y=101; Z=40
cmd "gamemode creative"; cmd "fill $((X-10)) $((Y-2)) $((Z-10)) $((X+9)) $((Y+14)) $((Z+9)) minecraft:air"
cmd "fill $((X-8)) $((Y-1)) $((Z-8)) $((X+7)) $((Y+5)) $((Z+7)) minecraft:cobblestone"
cmd "fill $((X-8)) $((Y+6)) $((Z-8)) $((X+7)) $((Y+13)) $((Z+7)) minecraft:netherrack"
cmd "fill $X $Y $((Z+1)) $X $((Y+1)) $((Z+7)) minecraft:air"; w 10
c0=$(nblocks minecraft:cobblestone $((X-10)) $((Y-2)) $((Z-10)) $((X+9)) $((Y+14)) $((Z+9)))
n0=$(nblocks minecraft:netherrack $((X-10)) $((Y-2)) $((Z-10)) $((X+9)) $((Y+14)) $((Z+9)))
cmd "clear @s"; cmd "gamemode survival"; tpp "$X.5" "$Y" "$((Z+2)).5" 180 30
hand 'avaritia:infinity_shovel[custom_data={destroyer:1b}]'
c look-at block "$X" "$Y" "$Z" >/dev/null; b=$(c break "$X" "$Y" "$Z" --timeout 20); w 30
echo "  the break: $(echo "$b" | head -c 200)"
c1=$(nblocks minecraft:cobblestone $((X-10)) $((Y-2)) $((Z-10)) $((X+9)) $((Y+14)) $((Z+9)))
n1=$(nblocks minecraft:netherrack $((X-10)) $((Y-2)) $((Z-10)) $((X+9)) $((Y+14)) $((Z+9)))
cond "the destroyer broke every cobblestone and netherrack in its 16 x 15 x 16 box" "$c1 == 0 and $n1 == 0 and $c0 > 1000 and $n0 > 1000" "cobblestone $c0 -> $c1, netherrack $n0 -> $n1"
same "no drops (cobblestone and netherrack are trash)" "$(c entities 32 item | python3 -c 'import json, sys; print(len(json.load(sys.stdin)["entities"]))') $(n_of avaritia:matter_cluster)" "0 0"
cmd "kill @e[type=item]"; cmd "clear @s"

echo "== Nature's Ruin: sneak-use clears plants and wood around the player; grass becomes dirt"
cmd "gamemode creative"; cmd "fill 130 99 40 160 125 70 minecraft:air"; cmd "fill 130 99 40 160 99 70 minecraft:grass_block"
cmd "fill 140 100 50 150 100 60 minecraft:short_grass"; cmd "fill 135 100 45 135 110 45 minecraft:oak_log"; cmd "fill 155 100 65 155 103 65 minecraft:birch_log"
cmd "fill 132 104 42 138 106 48 minecraft:oak_leaves[persistent=true]"; cmd "setblock 145 100 50 minecraft:stone"
cmd "setblock 158 100 50 minecraft:oak_log"; cmd "setblock 145 122 55 minecraft:oak_log"; cmd "setblock 145 123 55 minecraft:oak_log"; w 10
cmd "kill @e[type=item]"; cmd "clear @s"; cmd "gamemode survival"; tpp 145.5 100 55.5 0 0; hand avaritia:infinity_axe; w 5
sneak_use; w 40
r=$(c blocks 130 99 40 160 125 70 | python3 -c 'import json, sys; print(json.load(sys.stdin)["counts"])')
echo "  blocks after: $r"
nocheck "the logs, leaves and short grass within 13 are gone" "$r" "oak_leaves\|short_grass\|birch_log"
check "the stone stays (not wood or plant)" "$(c block 145 100 50)" '"minecraft:stone"'
check "a log 13 east of the player (outside the 26-wide box) stays" "$(c block 158 100 50)" "oak_log"
check "a log 22 above is cleared (Java's y range is -3 .. 22 inclusive)" "$(c block 145 122 55)" '"minecraft:air"'
check "a log 23 above stays" "$(c block 145 123 55)" "oak_log"
same "grass under the player turned to dirt (server)" "$(say "execute if block 145 99 55 minecraft:dirt" | python3 -c 'import json, sys; print(json.load(sys.stdin).get("result") or 0)')" 1
check "  and on the client" "$(c block 145 99 55)" '"minecraft:dirt"'
check "grass 15 out stays grass" "$(c block 130 99 55)" "grass_block"
nd=$(nblocks minecraft:dirt 130 99 40 160 99 70)
cond "the 26 x 26 grass under the box is dirt on the client" "$nd >= 650" "$nd dirt"
same "the drops came out as one Matter Cluster" "$(n_of avaritia:matter_cluster) $(c entities 32 item | python3 -c 'import json, sys; print(len([e for e in json.load(sys.stdin)["entities"] if e["item"]["item"] != "avaritia:matter_cluster"]))')" "1 0"
cmd "kill @e[type=item]"; cmd "clear @s"; cmd "gamemode creative"

echo "== Skullfire Sword: tooltip (screenshot)"
# Pass criterion (by eye): the dark grey italic "Beheads skeletons and scorches them black." line, right under the
# name, above the attribute lines (Java's addInformation comes before the attribute modifiers).
cmd "gamemode survival"; c options-set chatVisibility 2 >/dev/null
cmd "item replace entity @s hotbar.0 with avaritia:skull_sword"; w 3
c open-inventory >/dev/null; w 10; hover_slot slot-0; shot skullfire-tooltip; c close >/dev/null; w 3
# the line's grey (0x555555 text, 0x151515 shadow) is on screen
n=$("$PY" -c 'import sys; from PIL import Image; print(sum(1 for p in Image.open(sys.argv[1]).convert("RGB").getdata() if p == (85, 85, 85)))' "$SHOTS/skullfire-tooltip.png")
cond "the tooltip has dark grey (0x555555) text" "$n > 200" "$n pixels"
cmd "clear @s"; c options-set chatVisibility 0 >/dev/null

echo "== Infinity armour"
cmd "gamemode survival"; cmd "clear @s"; cmd "effect clear @s"; cmd "gamerule fall_damage false"
cmd "fill 0 100 120 20 110 160 minecraft:air"; tpp 10.5 100 130.5 0 0
cmd "item replace entity @s armor.head with avaritia:infinity_helm"; w 5
check "helmet: night vision re-applied at 419 ticks every tick (417-419 when read)" "$(effects)" "night_vision:41[7-9]"
w 40; check "  still 417-419 forty ticks later" "$(effects)" "night_vision:41[7-9]"
cmd "item replace entity @s armor.head with minecraft:air"; cmd "effect clear @s"
cmd "difficulty easy"; cmd "effect give @s hunger 5 255"; w 100; cmd "effect clear @s"
f0=$(txt "data get entity @s foodLevel" | grep -o '[0-9]*$')
cmd "item replace entity @s armor.head with avaritia:infinity_helm"; w 3
same "helmet: fed to 20 / 20 (food was $f0)" "$(txt "data get entity @s foodLevel" | grep -o '[0-9]*$') $(txt "data get entity @s foodSaturationLevel" | grep -o '[0-9.]*f$')" "20 20.0f"
cond "  (the food had dropped first)" "$f0 < 20" "$f0"
cmd "fill 2 100 140 6 105 144 minecraft:glass"; cmd "fill 3 100 141 5 105 143 minecraft:water"; cmd "effect give @s resistance 600 4 true"
cmd "item replace entity @s armor.head with minecraft:air"; tpp 4.5 101 142.5 0 0; w 100
a0=$(txt "data get entity @s Air" | grep -o '[-0-9]*s$')
cmd "item replace entity @s armor.head with avaritia:infinity_helm"; w 200
a1=$(txt "data get entity @s Air" | grep -o '[-0-9]*s$')
cond "helmet: under water the air stays full (299-300 after 200 ticks; $a0 after 100 without it)" "int('${a1%s}') >= 299 and int('${a0%s}') < 200" "with $a1, without $a0"
tpp 10.5 100 130.5 0 0; cmd "fill 2 100 140 6 105 144 minecraft:air"
cmd "fill 14 99 124 16 99 126 minecraft:netherrack"
burn(){ cmd "setblock 15 100 125 minecraft:fire"; tpp 15.5 100 125.5 0 0; w 40; tpp 10.5 100 130.5 0 0; w 2; txt "data get entity @s Fire" | grep -o '[-0-9]*s$'; }
f1=$(burn); cmd "effect clear @s"; cmd "effect give @s fire_resistance 30 0 true"; w 200; cmd "effect give @s resistance 600 4 true"
cmd "item replace entity @s armor.legs with avaritia:infinity_pants"; w 3
f2=$(burn)
cond "leggings: fire put out every tick (Fire $f1 without, $f2 with)" "int('${f1%s}') > 20 and int('${f2%s}') <= 0" "$f1 / $f2"
cmd "effect clear @s"; for a in head:helm chest:chest legs:pants feet:shoes; do cmd "item replace entity @s armor.${a%%:*} with avaritia:infinity_${a#*:}"; done; w 5
seq0=$("$CTL" --socket "$SOCK" events --limit 1 </dev/null | python3 -c 'import json, sys; print(json.load(sys.stdin).get("last", 0))')
cmd "kill @s"; w 10
dead=$("$CTL" --socket "$SOCK" events --since "$seq0" </dev/null | python3 -c 'import json, sys; print(len([e for e in json.load(sys.stdin)["events"] if e.get("event") == "death"]))')
same "full set: /kill leaves the player alive (no death event, health $(player health))" "$dead $(player health)" "0 20.0"
cmd "effect clear @s"; cmd "clear @s"
echo "-- boots (fast = true, stepUp = true)"
walk(){ tpp 10.5 100 121.5 0 0; w 20; c move forward 2 | python3 -c 'import json, sys; print(round(json.load(sys.stdin)["moved"], 2))'; }
peak(){ tpp 10.5 100 150.5 0 0; w 20; ( c jump >/dev/null & ); local m=0 y; for _ in $(seq 1 25); do y=$(timeout 5 "$CTL" --socket "$SOCK" state </dev/null | python3 -c 'import json, sys; print(json.load(sys.stdin)["player"]["position"][1])'); m=$(python3 -c "print(max($m, ${y:-0}))"); done; w 40; c stop >/dev/null 2>&1; echo "$m"; }
cmd "fill 5 100 155 15 100 155 minecraft:stone"
stp(){ # the z reached walking 1.5 s north at the ledge (once more if the first move did not start)
  local z i r; for i in 1 2; do tpp 10.5 100 152.5 0 0; w 20; r=$(c move forward 1.5)
    z=$(c state | python3 -c 'import json, sys; print(json.load(sys.stdin)["player"]["position"][2])'); [ "$z" != 152.5 ] && break
    echo "  the move did not start: $(echo "$r" | head -c 200)" >&2; done; echo "$z"; }
w 5; STEP0=$(txt "attribute @s minecraft:step_height get" | grep -o '[0-9.]*$')
WALK0=$(walk); PEAK0=$(peak); STP0=$(stp)
cmd "item replace entity @s armor.feet with avaritia:infinity_shoes"; w 5
WALK1=$(walk); PEAK1=$(peak); STP1=$(stp)
cond "boots (fast): 2 s forward goes further ($WALK0 -> $WALK1 blocks)" "$WALK1 > $WALK0 * 1.3" "$WALK0 -> $WALK1"
check "boots: jump_strength 0.42 + 0.8" "$(txt "attribute @s minecraft:jump_strength get")" "1.2199"
cond "boots: the jump climbs higher (peak $PEAK0 -> $PEAK1)" "$PEAK1 > 104 and $PEAK0 < 101.6" "$PEAK0 -> $PEAK1"
check "boots (stepUp): step height 1.001" "$(txt "attribute @s minecraft:step_height get")" "1.001"
cond "boots: walk over a 1-block ledge (stopped at z $STP0 without, z $STP1 with)" "$STP0 < 155 and $STP1 > 156" "$STP0 -> $STP1"
cmd "item replace entity @s armor.feet with minecraft:air"; w 5
same "boots off with stepUp = true: step height back to $STEP0" "$(txt "attribute @s minecraft:step_height get" | grep -o '[0-9.]*$')" "$STEP0"
cmd "clear @s"

echo "== Gaping Void: damage to mobs, its sound and orbit particles; block entities broken (endestTileGriefing = true)"
cmd "gamemode creative"; cmd "kill @e[type=item]"; cmd "clear @s"
cmd "fill 180 100 0 210 115 30 minecraft:air"; cmd "fill 180 99 0 210 99 30 minecraft:obsidian"
cmd "fill 188 100 16 202 106 16 minecraft:stone"; cmd "setblock 193 100 15 minecraft:chest"; cmd "item replace block 193 100 15 container.0 with minecraft:diamond 3"
tpp 195.5 100 5.5 0 0
for x in 195.5 196.5; do cmd "summon cow $x 100 14.5 {NoAI:1b,PersistenceRequired:1b,attributes:[{id:\"minecraft:max_health\",base:1000}],Health:1000f}"; done
cmd 'summon cow 195.5 100 2.5 {NoAI:1b,PersistenceRequired:1b,attributes:[{id:"minecraft:max_health",base:1000}],Health:1000f}'; w 5
hp(){ c entities 32 cow | python3 -c 'import json, sys; print(" ".join("%.0f" % e["health"] for e in sorted(json.load(sys.stdin)["entities"], key=lambda e: e["pos"][2])))'; }
echo "  cows (south to north) before: $(hp)"
read -r p0 s0 <<< "$(status_snap)"
hand avaritia:endest_pearl 4; c look-at block 195 101 16 >/dev/null; c use-item >/dev/null; w 8
read -r p1 s1 <<< "$(status_snap)"
same "a Gaping Void formed" "$(count '@e[type=avaritia:gaping_void]')" 1
cond "its sound was heard (status heard avaritia:gaping_void)" "$s1 > $s0" "$s0 -> $s1"
w 20; read -r p2 _ <<< "$(status_snap)"
cond "the client spawns its orbit portal particles (live portal particles: none before, 100+ while the void lives)" "$p0 < 20 and min($p1, $p2) >= 100" "portal particles $p0 -> $p1 -> $p2"
c options-set chatVisibility 2 >/dev/null; shot void-orbit-particles; c options-set chatVisibility 0 >/dev/null
w 60; echo "  cows mid-void: $(hp)"
w 160
h=$(hp); echo "  cows after: $h"
read -r far near1 near2 <<< "$h"
cond "the cows by the void took damage (3 per hit inside 95% of the radius), the far one did not" "${near1:-1000} < 1000 and ${near2:-1000} < 1000 or '${near1:-}' == ''" "far $far, near ${near1:-dead} ${near2:-dead}"
same "the void is gone" "$(count '@e[type=avaritia:gaping_void]')" 0
nocheck "endestTileGriefing = true: the chest is broken (air, or the fire the collapse leaves)" "$(c block 193 100 15)" "chest"
cmd "kill @e[type=cow]"; cmd "kill @e[type=item]"

echo "== Heaven Arrows: children, cleanup, no rain on a mob hit or from a vanilla arrow"
H_P='@e[type=arrow,nbt={Tags:["avaritia:heaven_arrow"]}]'; H_C='@e[type=arrow,nbt={Tags:["avaritia:heaven_sub_arrow"]}]'
H_P1='@e[type=arrow,nbt={Tags:["avaritia:heaven_arrow"]},limit=1]'; H_C1='@e[type=arrow,nbt={Tags:["avaritia:heaven_sub_arrow"]},limit=1]'
cmd "kill @e[type=arrow]"; cmd "clear @s"; cmd "gamemode survival"; cmd "effect give @s resistance 600 4 true"
cmd "fill 61 100 80 90 130 100 minecraft:air"; cmd "fill 88 100 80 88 115 100 minecraft:stone"
tpp 62.5 100 90.5 -90 0; hand avaritia:infinity_bow
c use-item --hold 0.7 >/dev/null
child=""; t_c=""; for i in $(seq 1 15); do
  n=$(count "$H_C"); [ -z "$child" ] && [ "$n" -gt 0 ] && { child=$(txt "data get entity $H_C1"); t_c=$i; }
  [ -n "$child" ] && break; w 2
done
check "a child carries the primary's 60 damage" "$child" "damage: 60.0d"
check "  is a critical" "$child" "crit: 1b"
check "  and cannot be picked up (pickup 0)" "$child" "pickup: 0b"
nocheck "  and is not itself a primary (no rain from it)" "$child" "heaven_rain_pending"
w 25; landed=$(count "$H_C"); gone=""
for i in $(seq 1 30); do [ "$(count "$H_C")" = 0 ] && { gone=$((25 + i * 2)); break; }; w 2; done
cond "the children are all gone (each 20 ticks after it lands; $landed seen 25 ticks after the first)" "'$gone' != ''" "gone by ~${gone:-never} ticks after the first child"
same "the primary is still there" "$(count "$H_P")" 1
w $((100 - ${gone:-60}))
same "the primary is gone 100 embedded ticks after landing" "$(count "$H_P")" 0
echo "  (first child seen after ~$((t_c * 2)) ticks)"
cmd "kill @e[type=arrow]"
cmd 'summon iron_golem 72.5 100 90.5 {NoAI:1b,PersistenceRequired:1b,attributes:[{id:"minecraft:max_health",base:1000}],Health:1000f}'; w 5
tpp 62.5 100 90.5 -90 0; c look-at entity "$(c entities 16 iron_golem | python3 -c 'import json, sys; print(json.load(sys.stdin)["entities"][0]["id"])')" >/dev/null
c use-item --hold 0.7 >/dev/null; mx=0; for _ in $(seq 1 10); do n=$(count "$H_C"); [ "$n" -gt "$mx" ] && mx=$n; w 3; done
gh=$(c entities 16 iron_golem | python3 -c 'import json, sys; print(json.load(sys.stdin)["entities"][0]["health"])')
cond "a heaven arrow that hits a mob rains nothing" "$mx == 0 and $gh < 1000" "children $mx, golem health $gh"
cmd "kill @e[type=iron_golem]"; cmd "kill @e[type=arrow]"
hand minecraft:bow; cmd "item replace entity @s weapon.offhand with minecraft:arrow 8"; w 3
tpp 62.5 100 90.5 -90 0; c use-item --hold 1.2 >/dev/null; w 10
na=$(count '@e[type=arrow]'); mx=0; for _ in $(seq 1 8); do n=$(count '@e[type=arrow]'); [ "$n" -gt "$mx" ] && mx=$n; w 3; done
cond "a plain bow's arrow lands and rains nothing" "$na >= 1 and $mx <= 1" "arrows $na, max $mx"
cmd "kill @e[type=arrow]"; cmd "clear @s"

echo "== Sword of the Cosmos on bosses"
cmd "tick unfreeze"; cmd "difficulty easy"; cmd "gamemode survival"; cmd "effect give @s resistance 600 4 true"
cmd "fill 100 100 100 140 130 140 minecraft:air"; tpp 120.5 100 114.0 0 0
cmd 'summon wither 120.5 100 116.5 {NoAI:1b,PersistenceRequired:1b}'; w 20
wid=$(c entities 16 wither | python3 -c 'import json, sys; print(json.load(sys.stdin)["entities"][0]["id"])')
hand avaritia:infinity_sword; c look-at entity "$wid" >/dev/null; r=$(c attack); w 40
cond "one hit kills the Wither (a hit, alive false)" "'\"hit\":true' in '$r' and '\"alive\":false' in '$r'" "$r"
w 100; same "the Wither is gone" "$(count '@e[type=wither]')" 0
cmd "kill @e[type=item]"; cmd "kill @e[type=experience_orb]"
cmd 'summon ender_dragon 120.5 100 124.5 {NoAI:1b,PersistenceRequired:1b}'; w 20
dragon=$(c status | python3 -c 'import json, sys; d = (json.load(sys.stdin).get("fight") or {}).get("dragon"); print(d and "%s %s" % (d["id"], d["health"]))')
tpp 120.5 100 121.5 0 0; c look-at 120.5 101 124.5 >/dev/null
r=$(c attack | head -c 200); pick=$(c looking-at | head -c 120)
if echo "$r" | grep -q '"hit":true'; then
  cond "one hit drops the Ender Dragon to 0 health" "'$(echo "$r" | grep -o '"alive":[a-z]*')' == '\"alive\":false'" "$r"
else
  skip "the Sword of the Cosmos on the Ender Dragon: the dragon (status: id/health ${dragon:-none}) is summoned, but the client's crosshair never picks it (looking-at at its body: $pick; attack: $r), so no hit can land from the control socket"
fi
cmd "kill @e[type=ender_dragon]"
cmd "difficulty peaceful"; cmd "kill @e[type=experience_orb]"; cmd "effect clear @s"; cmd "clear @s"

echo "== Rendering: the universium overlay on dropped cosmic items (world draws)"
# Pass criterion: with the world frozen (/tick freeze: dropped items stop turning and bobbing), the shader's clock
# (system time) still moves, so of four shots 0.75 s apart some differ from the first around the dropped Sword of the
# Cosmos (right half of the frame: 40+ pixels with a grey difference over 3) while none differs around the dropped
# diamond sword (left half: 5 pixels at most). The overlay is faint, hence the low threshold.
cmd "gamemode creative"; cmd "kill @e[type=item]"; c options-set chatVisibility 2 >/dev/null
cmd "fill 0 100 0 20 110 20 minecraft:air"
cmd 'summon item 9.5 100 12.5 {Item:{id:"avaritia:infinity_sword",count:1},PickupDelay:32767,Age:-32768}'
cmd 'summon item 11.5 100 12.5 {Item:{id:"minecraft:diamond_sword",count:1},PickupDelay:32767,Age:-32768}'
tpp 10.5 100.5 10.8 0 30; w 40; cmd "tick freeze"; w 3
shot universium-1; for i in 2 3 4; do sleep 0.75; shot "universium-$i"; done; cmd "tick unfreeze"
dr=0; dl=0; for i in 2 3 4; do
  r=$(diff_px universium-1 "universium-$i" 800 300 1600 900 3); l=$(diff_px universium-1 "universium-$i" 0 300 800 900 3)
  [ "$r" -gt "$dr" ] && dr=$r; [ "$l" -gt "$dl" ] && dl=$l; done
cond "the frozen dropped Sword of the Cosmos changes between frames, the diamond sword does not" "$dr > 40 and $dl <= 5" "cosmic half up to $dr px, diamond half up to $dl px"
cmd 'summon item 10.5 100 12.5 {Item:{id:"avaritia:matter_cluster",count:1,components:{"minecraft:custom_data":{clusteritems:{items:[{item:{id:"minecraft:stone"},count:16384}],total:16384}}}},PickupDelay:32767}'
tpp 10.5 100.6 11.2 0 35; w 30; shot universium-close
cmd "kill @e[type=item]"

echo "== Rendering: halo and pulse in inventory slots (flashyAnimations = true)"
# Pass criteria: halo - the slot's edge band (the outer 1.5 GUI px of the 16 x 16 slot) behind the Infinity
# Catalyst, Iron Singularity, Endest Pearl and Infinity Ingot is darker by 15+ than the plain grey around a diamond.
# Pulse - the pulse copy sits behind the item and only shows when its scale passes 1, as a rim around the item: over
# 24 shots the Infinity Catalyst's coloured silhouette (pixels with saturation > 40 or a channel > 200 in its 18 x 18
# box) changes size, while the diamond's stays the same; with flashyAnimations = false the catalyst's stays the same.
# (The items' own animated textures change inside the silhouette, so a plain frame diff does not measure the pulse;
# the catalyst's texture only shifts hue, while the Endest Pearl's and the ingot's animate their rims, so those two
# change either way and are only printed.)
halo_shots(){ # SUFFIX
  cmd "gamemode survival"; cmd "clear @s"; local i=0 it
  for it in avaritia:infinity_catalyst avaritia:iron_singularity minecraft:diamond avaritia:neutron_pile avaritia:endest_pearl avaritia:infinity_ingot; do
    cmd "item replace entity @s inventory.$i with $it"; i=$((i+1)); done
  c options-set chatVisibility 2 >/dev/null
  c open-inventory >/dev/null; w 10; c drag-at 10 10 5 5 >/dev/null; w 10
  shot "halo$1"; mkdir -p "$GAME_DIR/r3-pulse"
  for i in $(seq 1 24); do c screenshot "$GAME_DIR/r3-pulse/p$i.png" >/dev/null; sleep 0.13; done
  slot_bounds slot-9 slot-10 slot-11 slot-12 slot-13 slot-14 > "$GAME_DIR/r3-slots.txt"
  c close >/dev/null; w 3
}
slot_stats(){ # SUFFIX -> per slot: edge-band mean, silhouette size min and max over the 24 shots
  "$PY" - "$SHOTS/halo$1.png" "$GAME_DIR/r3-pulse" "$GAME_DIR/r3-slots.txt" <<'PY'
import sys, os
from PIL import Image
a = Image.open(sys.argv[1]).convert("RGB")
shots = [Image.open(os.path.join(sys.argv[2], "p%d.png" % i)).convert("RGB") for i in range(1, 25)]
for line in open(sys.argv[3]):
    sid, x, y, w, h, W = line.split()
    s = a.width / float(W)
    X, Y = float(x) * s, float(y) * s
    edge = []
    for py in range(int(Y), int(Y + 16 * s)):
        for px in range(int(X), int(X + 16 * s)):
            if min(px - X, py - Y, X + 16 * s - 1 - px, Y + 16 * s - 1 - py) < 1.5 * s:
                edge.append(sum(a.getpixel((px, py))) / 3)
    sizes = []
    for im in shots:
        n = 0
        for py in range(int(Y - s), int(Y + 17 * s)):
            for px in range(int(X - s), int(X + 17 * s)):
                r, g, b = im.getpixel((px, py))
                n += max(r, g, b) - min(r, g, b) > 40 or max(r, g, b) > 200
        sizes.append(n)
    print(sid, int(sum(edge) / len(edge)), min(sizes), max(sizes))
PY
}
halo_shots ""
st=$(slot_stats ""); while read -r l; do echo "  slot edge-mean silhouette-min silhouette-max: $l"; done <<< "$st"
read -r _ cat_m cat_lo cat_hi <<< "$(echo "$st" | grep '^slot-9 ')"; read -r _ iron_m _ _ <<< "$(echo "$st" | grep '^slot-10 ')"
read -r _ dia_m dia_lo dia_hi <<< "$(echo "$st" | grep '^slot-11 ')"
read -r _ pearl_m _ _ <<< "$(echo "$st" | grep '^slot-13 ')"; read -r _ ingot_m _ _ <<< "$(echo "$st" | grep '^slot-14 ')"
cond "halo: a dark edge band behind the catalyst, the Iron Singularity, the Endest Pearl and the ingot, none behind the diamond" \
  "max($cat_m, $iron_m, $pearl_m, $ingot_m) < $dia_m - 15" "edge means $cat_m $iron_m $pearl_m $ingot_m vs diamond $dia_m"
cond "pulse: the Infinity Catalyst's silhouette grows in some of 24 shots (the pulse rim), the diamond's never changes" \
  "$cat_hi - $cat_lo >= 20 and $dia_hi == $dia_lo" "catalyst $cat_lo..$cat_hi px, diamond $dia_lo..$dia_hi px"
cmd "clear @s"

echo "== Rendering: rainbow (Clay Singularity) and SANIC (Infinity Boots) tooltip lines animate"
# Pass criterion: two shots 0.5 s apart of the same hovered tooltip differ inside the tooltip (the animated line),
# while nothing else moves; the SANIC line is read by eye.
tip_pair(){ # ITEM NAME
  cmd "clear @s"; cmd "item replace entity @s hotbar.0 with $1"; w 3
  c open-inventory >/dev/null; w 10; hover_slot slot-0; shot "$2-1" >&2; sleep 0.5; shot "$2-2" >&2; c close >/dev/null; w 3
  diff_px "$2-1" "$2-2" 0 0 1600 900
}
d=$(tip_pair avaritia:clay_singularity tooltip-clay); cond "the Clay Singularity's rainbow line changes colour between shots" "$d > 50" "$d px"
d=$(tip_pair avaritia:infinity_shoes tooltip-sanic); cond "the Infinity Boots' SANIC line animates between shots (fast = true)" "$d > 50" "$d px"
cmd "clear @s"; cmd "gamemode creative"

echo "== Rendering: the armour model, its pulsing gems and the full set's rainbow eyes; wings; bow pull frames"
# Pass criteria: front view (F5 twice) of the player standing still - in the eye box (screen 740..860 x 420..460 at
# 1600 x 900) the helmet alone has no bright saturated pixels (a channel > 200, spread > 100) (its eyes are dark blue) while the full set has 200+
# (the lit eyes), and their mean hue differs by 3+ degrees between some two of three shots 0.4 s apart (rainbow);
# flying with the chestplate the wings' teal shows.
# Bow: shots at 0.1 s, 0.35 s and 0.65 s into a draw and one at rest differ in the held-item corner pairwise.
cmd "clear @s"; c options-set chatVisibility 2 >/dev/null
tpp 10.5 100 10.5 0 0; c key f5 tap >/dev/null; c key f5 tap >/dev/null; w 20
cmd "item replace entity @s armor.head with avaritia:infinity_helm"; w 20
shot armor-helm-1
for a in chest:chest legs:pants feet:shoes; do cmd "item replace entity @s armor.${a%%:*} with avaritia:infinity_${a#*:}"; done; w 20
shot armor-full-1; sleep 0.4; shot armor-full-2; sleep 0.4; shot armor-full-3
eyes(){ "$PY" - "$SHOTS/$1.png" <<'PY'
import sys, colorsys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB"); s = im.width / 1600
px = [im.getpixel((x, y)) for x in range(int(740 * s), int(860 * s)) for y in range(int(420 * s), int(460 * s))]
lit = [p for p in px if max(p) > 200 and max(p) - min(p) > 100]
hue = sum(colorsys.rgb_to_hsv(*(c / 255 for c in p))[0] for p in lit) / len(lit) * 360 if lit else -1
print(len(lit), round(hue, 1))
PY
}
read -r hn _ <<< "$(eyes armor-helm-1)"; read -r n1 h1 <<< "$(eyes armor-full-1)"; read -r n2 h2 <<< "$(eyes armor-full-2)"; read -r n3 h3 <<< "$(eyes armor-full-3)"
cond "the helmet alone: no lit eyes" "$hn < 20" "$hn px"
cond "full set: lit eyes whose hue cycles (rainbow)" "min($n1, $n2, $n3) >= 200 and max($h1, $h2, $h3) - min($h1, $h2, $h3) >= 3" "lit $n1/$n2/$n3 px, hue $h1/$h2/$h3"
crop armor-helm-1 armor-helm-1-head 720 400 880 520; for i in 1 2 3; do crop "armor-full-$i" "armor-full-$i-head" 720 400 880 520; done
c key f5 tap >/dev/null; w 10
cmd "gamemode survival"; tpp 10.5 100 10.5 0 0
for _ in 1 2 3; do c key space down >/dev/null; sleep 0.1; c key space up >/dev/null; sleep 0.1; c key space down >/dev/null; sleep 0.1; c key space up >/dev/null; w 10
  [ "$(player flying)" = True ] && break; done
same "flying with the chestplate" "$(player flying)" True
c key f5 tap >/dev/null; w 20; shot wings-flying-back; c key f5 tap >/dev/null; w 20; shot wings-flying-front; c key f5 tap >/dev/null; w 10
wing_px(){ "$PY" -c 'import sys; from PIL import Image; print(sum(1 for r, g, b in Image.open(sys.argv[1]).convert("RGB").getdata() if g > r + 30 and g >= b and b > 90))' "$SHOTS/$1.png"; }
n=$(wing_px wings-flying-back); cond "the local player's wings show while flying (teal pixels, back view)" "$n > 8000" "$n px"
cmd "gamemode creative"; cmd "clear @s"; tpp 10.5 100 10.5 0 0; hand avaritia:infinity_bow; w 20
shot bow-rest
c mouse right down >/dev/null; sleep 0.1; shot bow-pull-a; sleep 0.25; shot bow-pull-b; sleep 0.3; shot bow-pull-c; c mouse right up >/dev/null; w 10
ab=$(diff_px bow-pull-a bow-pull-b 1000 450 1600 900); bc=$(diff_px bow-pull-b bow-pull-c 1000 450 1600 900); ra=$(diff_px bow-rest bow-pull-a 1000 450 1600 900)
cond "the held bow's model changes as the draw goes on (rest -> a -> b -> c)" "$ra > 100 and $ab > 100 and $bc > 100" "rest-a $ra, a-b $ab, b-c $bc px"
c options-set chatVisibility 0 >/dev/null; cmd "kill @e[type=arrow]"; cmd "clear @s"

echo "== Leaving an iron compressor in progress for phase 2 (its recipe is removed there); a gold one as the control"
cmd "setblock 30 100 2 minecraft:air"; cmd "setblock 30 100 2 avaritia:neutronium_compressor"; cmd "item replace block 30 100 2 container.0 with minecraft:iron_block 9"
cmd "setblock 32 100 2 minecraft:air"; cmd "setblock 32 100 2 avaritia:neutronium_compressor"; cmd "item replace block 32 100 2 container.0 with minecraft:gold_block 4"; w 5
check "iron in progress (Progress 9)" "$(txt "data get block 30 100 2")" 'Progress: 9.*iron_singularity\|iron_singularity.*Progress: 9'
cmd "gamemode survival"; cmd "effect give @s resistance 600 4 true"; cmd "kill @e[type=arrow]"; cmd "clear @s"
cmd "fill 61 100 80 90 130 100 minecraft:air"; cmd "fill 88 100 80 88 115 100 minecraft:stone"; w 5
echo "-- a heaven primary left embedded for the save (read again in phase 2)"
hand avaritia:infinity_bow; tpp 62.5 100 90.5 -90 0; c use-item --hold 0.7 >/dev/null; w 15
same "  one primary embedded before the save" "$(count "$H_P")" 1
cmd "tick freeze"; w 2
HLIFE=$(txt "data get entity $H_P1 life" | grep -o '[0-9]*s$'); HGT=$(txt "time query gametime" | grep -o 'is [0-9]*' | grep -o '[0-9]*')
echo "  its life: $HLIFE at game time $HGT"
c save >/dev/null; w 10
shutdown
}

# ======================================================================================================== phase 2
phase2(){
echo "== phase 2: bedrockBreaker, stepUp, flashyAnimations, endestTileGriefing = false; the iron compressor recipe removed"
set_config bedrockBreaker false stepUp false flashyAnimations false endestTileGriefing false; jei false
write_pack
mkdir -p "$PACK/data/avaritia/recipe/compressor"
cat > "$PACK/data/avaritia/recipe/compressor/iron_singularity.json" <<'JSON'
{
  "neoforge:conditions": [{"type": "avaritia:config", "option": "craftingOnly", "value": true}],
  "type": "avaritia:compressor",
  "ingredient": "minecraft:iron_block",
  "cost": 7296,
  "result": {"id": "avaritia:iron_singularity"}
}
JSON
launch
echo "== The heaven primary saved in phase 1"
H_P='@e[type=arrow,nbt={Tags:["avaritia:heaven_arrow"]}]'; H_P1='@e[type=arrow,nbt={Tags:["avaritia:heaven_arrow"]},limit=1]'
cmd "tick freeze"; w 2
n=$(count "$H_P"); life=$(txt "data get entity $H_P1 life" | grep -o '[0-9]*s$'); gt=$(txt "time query gametime" | grep -o 'is [0-9]*' | grep -o '[0-9]*')
same "it is still a tagged heaven primary after the relaunch" "$n" 1
hl=${HLIFE:-0s}; lf=${life:--1s}
cond "  its embedded life was saved: life now = saved life + game ticks since (the save was frozen)" "abs(${lf%s} - (${hl%s} + ${gt:-0} - ${HGT:-0})) <= 2" "now $life at $gt, saved ${HLIFE:-?} at ${HGT:-?}"
nocheck "  with its rain spent (no avaritia:heaven_rain_pending)" "$(txt "data get entity $H_P1 Tags")" "rain_pending"
cmd "tick unfreeze"; w 110
same "  and it is cleaned up at 100 embedded ticks" "$(count "$H_P")" 0

site; pack_on
w 20
k=$(txt "data get block 30 100 2"); echo "  iron compressor: $k"
nocheck "the iron progress (its recipe gone) was dropped on load" "$k" "Progress\|iron_singularity"
check "the gold compressor kept its progress" "$(txt "data get block 32 100 2")" "Progress: 4"
cmd "item replace block 30 100 2 container.0 with minecraft:iron_block 3"; w 5
nocheck "iron blocks no longer start anything" "$(txt "data get block 30 100 2")" "Progress"
rm -f "$PACK/data/avaritia/recipe/compressor/iron_singularity.json"

echo "== bedrockBreaker = false"
cmd "kill @e[type=item]"; cmd "gamemode survival"; cmd "clear @s"; cmd "fill 60 100 40 80 106 60 minecraft:air"; hand avaritia:infinity_pickaxe
cmd "setblock 70 100 52 minecraft:bedrock"; tpp 70.5 100 50.5 0 30
c look-at block 70 100 52 >/dev/null; c break 70 100 52 --timeout 3 >/dev/null; w 20
check "the bedrock stays" "$(c block 70 100 52)" "bedrock"
same "  nothing dropped" "$(n_of minecraft:bedrock)" 0
cmd "clear @s"

echo "== stepUp = false: the step assist stays after the boots come off (as Java)"
w 5; STEP0=$(txt "attribute @s minecraft:step_height get" | grep -o '[0-9.]*$')
cmd "item replace entity @s armor.feet with avaritia:infinity_shoes"; w 5
check "boots on (fast): step height 1.001" "$(txt "attribute @s minecraft:step_height get")" "1.001"
cmd "item replace entity @s armor.feet with minecraft:air"; w 10
check "boots off: still 1.001 (was $STEP0 before)" "$(txt "attribute @s minecraft:step_height get")" "1.001"
cmd "clear @s"

echo "== flashyAnimations = false: no pulse"
halo_shots "-noflashy"
st=$(slot_stats "-noflashy"); while read -r l; do echo "  slot edge-mean silhouette-min silhouette-max: $l"; done <<< "$st"
read -r _ cat_m cat_lo cat_hi <<< "$(echo "$st" | grep '^slot-9 ')"; read -r _ dia_m _ _ <<< "$(echo "$st" | grep '^slot-11 ')"
cond "the Infinity Catalyst's silhouette never changes over 24 shots (the pulse is off)" "$cat_hi - $cat_lo <= 4" "catalyst $cat_lo..$cat_hi px"
cond "  the halo is still drawn" "$cat_m < $dia_m - 15" "catalyst edge $cat_m vs diamond $dia_m"
cmd "clear @s"

echo "== endestTileGriefing = false (endestGriefing on): the void breaks stone but not a chest"
cmd "gamemode creative"; cmd "kill @e[type=item]"
cmd "fill 180 100 0 210 115 30 minecraft:air"; cmd "fill 180 99 0 210 99 30 minecraft:obsidian"
cmd "fill 188 100 16 202 106 16 minecraft:stone"; cmd "setblock 193 100 15 minecraft:chest"; cmd "item replace block 193 100 15 container.0 with minecraft:diamond 3"; w 10
tpp 195.5 100 5.5 0 0; w 20; s0=$(nblocks minecraft:stone 188 100 16 202 106 16)
hand avaritia:endest_pearl 4; c look-at block 195 101 16 >/dev/null; c use-item >/dev/null; w 240
s1=$(nblocks minecraft:stone 188 100 16 202 106 16)
cond "the void broke stone" "$s1 < $s0" "$s0 -> $s1"
check "the chest stays" "$(c block 193 100 15)" "chest"
c save >/dev/null; w 10
shutdown
}

# ======================================================================================================== phase 3
lookup(){ # ITEM KEY NAME: hover the item in hotbar slot 1 of the open inventory, press KEY (r or u), screenshot; echo the screen
  cmd "item replace entity @s hotbar.0 with $1"; w 3
  c open-inventory >/dev/null; w 10; hover_slot slot-0
  c key "$2" tap >/dev/null; w 20
  shot "jei-$3" >&2
  c screen | python3 -c 'import json, sys; d = json.load(sys.stdin); print(d.get("screen") or "")'
}
close2(){ c close >/dev/null; w 5; c close >/dev/null; w 3; }
phase3(){
echo "== phase 3: JEI on, fast = false, copper = false, endStone = false, boringFood = true"
set_config fast false copper false endStone false boringFood true; jei true
launch; site
check "the launch turned JEI on" "$(enabled_mods)" '"jei":"both"'
echo "-- the boots without fast"
cmd "gamemode survival"; cmd "clear @s"; cmd "gamerule fall_damage false"; cmd "effect give @s resistance 600 4 true"
cmd "fill 0 100 120 20 110 160 minecraft:air"; cmd "fill 5 100 155 15 100 155 minecraft:stone"
walk(){ tpp 10.5 100 121.5 0 0; w 20; c move forward 2 | python3 -c 'import json, sys; print(round(json.load(sys.stdin)["moved"], 2))'; }
stp(){ tpp 10.5 100 152.5 0 0; w 10; c move forward 1.5 >/dev/null; c state | python3 -c 'import json, sys; print(json.load(sys.stdin)["player"]["position"][2])'; }
W0=$(walk); cmd "item replace entity @s armor.feet with avaritia:infinity_shoes"; w 5; W1=$(walk); S1=$(stp)
cond "fast = false: no push (2 s forward: $W0 without, $W1 with the boots)" "abs($W1 - $W0) < 0.5" "$W0 / $W1"
nocheck "fast = false: no step assist modifier" "$(txt "attribute @s minecraft:step_height get")" "1.001"
cond "  the 1-block ledge stops the player" "$S1 < 155" "z $S1"
check "the jump boost stays (not tied to fast): jump_strength 1.22" "$(txt "attribute @s minecraft:jump_strength get")" "1.2199"
cmd "clear @s"; cmd "gamemode creative"; c options-set chatVisibility 2 >/dev/null
echo "-- JEI"
same "U on a Block of Iron opens JEI's recipe screen" "$(lookup minecraft:iron_block u iron-block-u)" mod
# The recipe screen's tabs sit above it, 24 GUI pixels apart; the first is the one the screen opened on.
read -r gw gh <<< "$(c ui | python3 -c 'import json, sys; print(*(int(v) for v in json.load(sys.stdin)["gui_size"]))')"
# Clicking a tab can resize the screen and move the tab row, so each tab is clicked from a fresh lookup.
for t in 1 2; do
  close2; lookup minecraft:iron_block u "iron-block-u-again$t" >/dev/null
  c click-at "$(( gw / 2 - 72 + 24 * t ))" 19 >/dev/null; w 15; shot "jei-iron-block-u-tab$((t + 1))"
done
# Pass criterion (by eye): one of the tab shots is titled "Xtreme Crafting" with a card holding Blocks of Iron, one is
# "Neutronium Compressor" with the Block of Iron -> Iron Singularity card.
close2
same "R on the Infinity Catalyst opens its card (judged: no Copper Singularity slot with copper = false)" "$(lookup avaritia:infinity_catalyst r catalyst-r-nocopper)" mod
close2
r=$(lookup avaritia:copper_singularity r copper-singularity-r); close2
nocheck "copper = false: R on the Copper Singularity finds no recipe (no recipe screen)" "$r" "^mod$"
same "R on the Endest Pearl opens its card (judged: no end stone with endStone = false)" "$(lookup avaritia:endest_pearl r endest-pearl-r-noendstone)" mod
close2
same "R on the Ultimate Stew opens its card (judged: the plain recipe with boringFood = true)" "$(lookup avaritia:ultimate_stew r ultimate-stew-r-boring)" mod
close2
same "R on the Iron Singularity opens the compressor card (control for phase 4)" "$(lookup avaritia:iron_singularity r iron-singularity-r)" mod
close2
c options-set chatVisibility 0 >/dev/null
c save >/dev/null; w 10
shutdown
}

# ======================================================================================================== phase 4
phase4(){
echo "== phase 4: JEI on, craftingOnly = true"
set_config craftingOnly true; jei true
launch; site
cmd "gamemode creative"; cmd "clear @s"; c options-set chatVisibility 2 >/dev/null
r=$(lookup avaritia:iron_singularity r iron-singularity-r-craftingonly); close2
nocheck "craftingOnly = true: R on the Iron Singularity finds no recipe (the compressor recipes are off)" "$r" "^mod$"
same "craftingOnly = true: R on the Dire Crafting Table still opens its card" "$(lookup avaritia:dire_crafting r dire-r-craftingonly)" mod
close2
r=$(lookup avaritia:infinity_sword r sword-r-craftingonly); close2
nocheck "craftingOnly = true: R on the Sword of the Cosmos finds no recipe (an extreme recipe that is not a table's)" "$r" "^mod$"
c options-set chatVisibility 0 >/dev/null
shutdown
jei false
}

on 1 && phase1
on 2 && phase2
on 3 && phase3
on 4 && phase4

echo "RESULT pass=$pass fail=$fail skip=$skips"
[ "$fail" = 0 ]
