T=/home/claude/cronos/engine/tools/damian_gw; cd /tmp/dg
f() { grep "OK\|Err\|line [0-9]\|tiras\|soltado\|ojos"; }
[ -z "$1" ] && bash todo.sh && python3 $T/pintar.py b4.blend x.blend /tmp/dg/tx 2>&1 | f
[ -z "$1" ] && python3 $T/cabeza.py b4.blend b5.blend /tmp/dg/tx /tmp/dg/lm/ini.npy 2>&1 | f
[ -z "$1" ] && python3 $T/correas.py b5.blend b5c.blend /tmp/dg/tx 2>&1 | f
python3 $T/pelo.py b5c.blend b6.blend /tmp/dg/tx 2>&1 | f
python3 verc.py b6.blend tx >/dev/null 2>&1
python3 ver.py _c.blend v6.jpg "0,1.9,1.70,19;40,1.9,1.70,19;-75,1.9,1.70,19" 720x860 28 2>&1 | grep "OK\|Err"
python3 ver.py _c.blend v5.jpg "0,7,0.98,17;45,7,0.98,17;180,7,.98,17;-90,7,.98,17" 560x900 2>&1 | grep "OK\|Err"
