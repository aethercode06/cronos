T=/home/claude/cronos/engine/tools/damian_gw; cd /tmp/dg
python3 $T/postura.py b1.blend b2.blend 2>&1 | grep "OK\|Err\|line"
python3 $T/ropa.py b2.blend b3.blend 2>&1 | grep "OK\|Err\|line"
python3 $T/pesos.py b3.blend b4.blend 2>&1 | grep "OK\|Err\|line"
