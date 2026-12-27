#!/bin/bash
# Bild av PANG!-demot: shot.sh UT.png x,y,z,yaw,pitch [world.json] [fler argument]
# Exempel: demos/pang/tools/shot.sh /tmp/x.png 10,1.2,19,0,-15 prylar.json
# yaw 0 = tittar mot -z. Godot dödas 15 s efter bilden (låser sig ibland vid avslut).
# cam "-" = ingen --cam: demots egen vy (spelet ställer kameran själv). PANG_DEMO=res://... väljer ett annat demo.
cd "$(dirname "$0")/../../.." || exit 1
out=$1; cam=$2; world=${3:-prylar.json}; shift 3 2>/dev/null
log="${out%.png}.log"
timeout 300 godot4 --audio-driver Dummy --path . -- --demo "${PANG_DEMO:-res://demos/pang/demo.json}" --world "res://demos/pang/worlds/$world" --shot "$out" $( [ "$cam" != "-" ] && echo "--cam $cam" ) --fly --no-hud --wait "$@" > "$log" 2>&1 &
gp=$!
while kill -0 $gp 2>/dev/null; do if grep -q "^SHOT " "$log"; then sleep 15; kill $gp 2>/dev/null; break; fi; sleep 2; done
wait $gp 2>/dev/null
ls -la "$out" 2>/dev/null | awk '{print $5, $9}'
grep "SCRIPT ERROR\|SHADER ERROR\|Parse Error\|ERROR:" -A3 "$log" | head -12
