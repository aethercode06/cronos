# uso: gd.sh carpeta tiempos gestos [cam] [anim] [res]
cd /home/claude/cronos/engine; mkdir -p $1; MV="$3" MV_ANIM=${5:-presenta} MV_CAM="$4" MV_FOTO=$1 MV_T="$2" timeout 500 xvfb-run -a -s "-screen 0 1280x1280x24" godot --path . --rendering-driver opengl3 --resolution ${6:-720x960} --fixed-fps 30 res://tests/madre_vista.tscn 2>&1 | grep -i "shader\|script\|error:" | grep -v ALSA | head -5
python3 -c "
from PIL import Image; import sys
f=[sys.argv[1]+'/m_%.1f.jpg'%float(x) for x in sys.argv[2].split(',')]; s=[Image.open(x) for x in f]; o=Image.new('RGB',(sum(i.width for i in s),s[0].height)); x=0
for i in s: o.paste(i,(x,0)); x+=i.width
o.save(sys.argv[1]+'/hoja.jpg',quality=90)" $1 $2
