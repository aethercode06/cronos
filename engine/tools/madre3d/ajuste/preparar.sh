#!/bin/bash
# Prepara todo en una máquina nueva: MakeHuman (MPFB2), MediaPipe, el ajuste de la cara a referencia.jpg y el cuerpo.
# bash preparar.sh  → /tmp/mm/{b2,b4}.blend, arkit/corr/ident/base.npz, cara_ref.png…  (~10 min)
set -x
R=/home/claude/cronos; T=$R/engine/tools/madre3d; A=$T/ajuste; mkdir -p /tmp/mm /tmp/mh/zips /tmp/mh/rec /tmp/mh2; cd $R
git fetch -q origin aether-elena:refs/remotes/origin/aether-elena aether-mh:refs/remotes/origin/aether-mh
git show origin/aether-elena:elena/elena_mh_export.blend > /tmp/mm/e.blend
for z in makehuman_system_assets_cc0 skins01_cc0; do for p in aa ab ac; do git show origin/aether-mh:$z.zip.part_$p 2>/dev/null; done > /tmp/mh/zips/$z.zip; unzip -qo /tmp/mh/zips/$z.zip -d /tmp/mh/rec; done
cd /tmp/mh2; [ -d mpfb2 ] || git clone -q --depth 1 https://github.com/makehumancommunity/mpfb2.git; (cd mpfb2/src && zip -qr /tmp/mh2/mpfb.zip mpfb)
python3 $R/engine/tools/elena_mh/instalar_mpfb.py /tmp/mh2/mpfb.zip /tmp/mh/rec 2>&1 | tail -2 | cut -c1-300
cd /tmp/mm; [ -d mp ] || { uv venv -q -p 3.11 mp; uv pip install -q -p mp/bin/python "mediapipe==0.10.21" numpy opencv-python-headless pillow; }
cp $A/*.py .; cp $T/referencia.jpg /tmp/mm/referencia.jpg; python3 endereza.py; mp/bin/python lm.py cara_ref.png:/tmp/mm/ref2 2>&1 | grep ok
if [ ! -s $T/cara_ajuste.json ]; then
  echo '{"w":{},"cam":[0,0,0,0,1,0,0]}' > $T/cara_ajuste.json
  python3 $T/cuerpo.py /tmp/mm/b1.blend 2>&1 | tail -2
  python3 datos.py 2>&1 | grep -v INFO | tail -3
  xvfb-run -a python3 ini.py > /dev/null 2>&1; mp/bin/python lm.py ini.png:/tmp/mm/ini_lm 2>&1 | grep "ok\|sin"
  python3 ajusta.py 2>&1 | tail -6 | cut -c1-600; cp ajuste.json $T/cara_ajuste.json
fi
python3 $T/cuerpo.py /tmp/mm/b2.blend 2>&1 | grep "no existe\|Error"
python3 $T/cara.py /tmp/mm/b2.blend /tmp/mm /tmp/mm/b4.blend 2>&1 | grep "OK\|Err\|resid\|corregir"
python3 $T/dientes.py /tmp/mh/rec/teeth/teeth_base/teeth.png /tmp/mm/dientes.png
echo PREPARADO
