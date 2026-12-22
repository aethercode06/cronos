#!/bin/bash
# Toda la madre: bash hacer.sh [desde]   desde = piel | vestido | ropa | pelo | montar (por defecto, piel). Antes: ajuste/preparar.sh
T=/home/claude/cronos/engine/tools/madre3d; G=/home/claude/cronos/engine; D=${1:-piel}; cd $T; n=0; for p in piel vestido ropa pelo montar; do n=$((n+1)); [ $p = $D ] && d=$n; done
[ $d -le 1 ] && python3 piel.py /tmp/mm/b4.blend /tmp/mm /tmp/mm/cara_ref.png /tmp/mm/piel4 2>&1 | grep "OK\|Err\|line"
[ $d -le 2 ] && python3 vestido.py /tmp/mm/b4.blend /tmp/mm/v4b.blend 2>&1 | grep "OK\|Err\|line"
[ $d -le 3 ] && python3 ropa.py /tmp/mm/v4b.blend /tmp/mm/v4r.blend /tmp/mm/tex2 2>&1 | grep "OK\|Err\|line"
[ $d -le 4 ] && python3 ajuste/junta.py /tmp/mm/piel4/piel.blend /tmp/mm/v5.blend /tmp/mm/v4r.blend:vestido > /dev/null 2>&1
[ $d -le 4 ] && python3 pelo.py /tmp/mm/v5.blend /tmp/mm/v6.blend /tmp/mm/tex 2>&1 | grep "OK\|Err\|line\|tiras"
python3 montar.py /tmp/mm/v6.blend /tmp/mm/m7.blend 2>&1 | grep "OK\|Err\|line\|tri"
python3 animar.py /tmp/mm/m7.blend /tmp/mm/m8.blend 2>&1 | grep "OK\|Err\|line"
mkdir -p $G/greywood/madre; python3 exporta.py /tmp/mm/m8.blend $G/greywood/madre/madre.glb 2>&1 | grep "OK\|Err\|line"
python3 ajuste/texturas.py $G/greywood/madre; echo HECHO
