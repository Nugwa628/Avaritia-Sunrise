#!/bin/bash
# Page screenshot of the built-in JEI's Xtreme Crafting card (page/jei-extreme-recipe.png), offscreen 1600x900: R on the
# Sword of the Cosmos from inside an open Dire Crafting Table, so the card shows JEI's "+" button, the ingredient list
# filtered to @avaritia. Launches the game itself, so nothing else may use the socket or the game dir.
#   tests/page-shot-jei.sh [OUT.png]
set -u
cd "$(dirname "$0")/.." || exit 2
SDK=$HOME/.local/share/sunrise-dev/814d486/sunrise-linux-x86_64
CTL=${CTL:-$SDK/sunrise-ctl}
SOCK=${SOCK:-$XDG_RUNTIME_DIR/avaritia-jei-shot.sock}
GAME_DIR=${GAME_DIR:-$HOME/code/avaritia-port/run/game-jei-shot}
RESOURCES=${RESOURCES:-$SDK/.local/sunrise-client/26.3}
WINDOW_ARGS=(--offscreen)
[ "${AVARITIA_SHOW_WINDOW:-}" = 1 ] && WINDOW_ARGS=()
WORLD=${WORLD:-AvaritiaJeiShot}
OUT=${1:-page/jei-extreme-recipe.png}
GAMELOG=$(dirname "$GAME_DIR")/$(basename "$GAME_DIR").log
c(){ "$CTL" --socket "$SOCK" --timeout 90 "$@" </dev/null; }
cmd(){ c command "$*" >/dev/null; }
w(){ c --timeout 900 wait "$1" >/dev/null; }
tpp(){ cmd "tp @s $*"; w 3; }
gui(){ c ui | python3 -c 'import json, sys; print(*(int(v) for v in json.load(sys.stdin)["gui_size"]))'; }
hover_slot(){ # SLOT_WIDGET: hover a slot of the open screen (moving there from off the slot)
  read -r gx gy sx sy <<< "$(c ui | python3 -c '
import json, sys
d = json.load(sys.stdin); W, H = d["gui_size"]
s = next(x for x in d["widgets"] if x.get("id") == sys.argv[1])
print(int(W / 2), int(H - 4), int(s["bounds"][0] + 8), int(s["bounds"][1] + 8))' "$1")"
  c drag-at "$gx" "$gy" "$sx" "$sy" >/dev/null; w 20
}
open_at(){ # X Y Z: open the block's menu from 2 south of it
  tpp "$1.5" "$2" "$(($3 + 2)).5" 180 30; c look-at block "$1" "$2" "$3" >/dev/null; c interact "$1" "$2" "$3" >/dev/null; w 10
}
GAME_PID=
launch(){
  cargo sunrise-mod run --resources "$RESOURCES" -- --control "${WINDOW_ARGS[@]}" --control-socket "$SOCK" --game-dir "$GAME_DIR" \
    --world "$WORLD" --creative --test-terrain --render-distance 4 > "$GAMELOG" 2>&1 &
  GAME_PID=$!
  for _ in $(seq 1 150); do c hello >/dev/null 2>&1 && break; sleep 2; done
  c --timeout 180 wait-ready >/dev/null || { echo "FAIL the game did not start; see $GAMELOG"; exit 1; }
  for k in "time set day" "gamerule advance_time false" "weather clear" "difficulty peaceful" "gamerule spawn_mobs false"; do cmd "$k"; done
  c options-set lang en_us >/dev/null; c options-set tutorialStep none >/dev/null; c options-set chatVisibility 2 >/dev/null
}
shutdown(){
  [ -n "$GAME_PID" ] || return 0
  c quit >/dev/null 2>&1
  for _ in $(seq 1 60); do pgrep -f -- "--control-socket $SOCK" >/dev/null || break; sleep 1; done
  pkill -f -- "--control-socket $SOCK" 2>/dev/null
  wait "$GAME_PID" 2>/dev/null; GAME_PID=
}
trap shutdown EXIT
c --timeout 5 hello >/dev/null 2>&1 && { echo "FAIL something already answers on $SOCK"; exit 1; }
if [ -e "$GAME_DIR" ] && [ ! -e "$GAME_DIR/.avaritia-jei-shot" ]; then echo "FAIL $GAME_DIR is not this script's"; exit 1; fi
rm -rf "${GAME_DIR:?}"; mkdir -p "$GAME_DIR"; touch "$GAME_DIR/.avaritia-jei-shot"
echo "tutorialStep:none" > "$GAME_DIR/options.txt"  # no movement-hint toast over the list
launch
cmd "forceload add -16 -16 16 16"; tpp 0.5 101 4.5; w 40
cmd "fill -8 99 -8 8 99 8 minecraft:stone"; cmd "fill -8 100 -8 8 104 8 minecraft:air"; w 5
cmd "gamemode survival"; cmd "clear @s"; cmd "setblock 0 100 0 avaritia:dire_crafting"; w 5
cmd "item replace entity @s hotbar.4 with avaritia:infinity_sword"; w 3
open_at 0 100 0
hover_slot slot-4
c key r tap >/dev/null; w 20
# JEI's search box: the mod's items only, as the ingredient list's first page.
f=$(c ui | python3 -c 'import json, sys; d = json.load(sys.stdin); b = next(x for x in d["widgets"] if x["kind"] == "field")["bounds"]; r = b[2] if b[2] > b[0] else b[0] + b[2]; print(int(r - 3), int(b[1] + 6))')
# shellcheck disable=SC2086
c click-at $f >/dev/null; w 3
c type "@avaritia" >/dev/null; w 20
read -r gw gh <<< "$(gui)"
c drag-at "$((gw / 2))" "$((gh - 4))" "$((gw / 2 - 40))" "$((gh - 4))" >/dev/null; w 10
c screenshot "$OUT" >/dev/null && echo "wrote $OUT"
cmd "gamemode creative"; c save >/dev/null; w 10
shutdown
