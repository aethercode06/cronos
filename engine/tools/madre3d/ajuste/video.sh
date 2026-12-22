cd /home/claude/cronos/engine; mkdir -p $1
MV="seria@0;sonrisa@1.6;tic!@5.0;sonrisa@5.8;grito!@7.35" MV_ANIM=${3:-presenta} MV_CAM="$2" MV_FIN=9.9 MV_VIDEO=$1 xvfb-run -a -s "-screen 0 1280x1280x24" godot --path . --rendering-driver opengl3 --resolution 720x960 --fixed-fps 30 res://tests/madre_vista.tscn > /tmp/mm/vid.log 2>&1
ffmpeg -y -framerate 30 -i $1/f_%04d.jpg -c:v libx264 -crf 19 -preset veryfast -pix_fmt yuv420p -movflags +faststart $1/madre.mp4 > /dev/null 2>&1
echo FIN > $1/fin
