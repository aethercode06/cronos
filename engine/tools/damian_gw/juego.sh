#!/bin/bash
# De la cabeza al juego: bash juego.sh   (antes, hacer_base.sh y pintar.py; ver CLAUDE.md)
T=/home/claude/cronos/engine/tools/damian_gw; G=/home/claude/cronos/engine; cd /tmp/dg; f() { grep "OK\|Err\|line [0-9]\|ANIM"; }
[ -z "$1" ] && python3 $T/pintar.py b4.blend x.blend tx 2>&1 | f
[ -z "$1" ] && python3 $T/cabeza.py b4.blend b5.blend tx $T/datos/ini.npy 2>&1 | f
[ -z "$1" ] && python3 $T/correas.py b5.blend b5c.blend tx 2>&1 | f
python3 $T/pelo.py b5c.blend b6.blend tx 2>&1 | f
python3 $T/montar.py b6.blend m7.blend 2>&1 | f
python3 $T/cara_viva.py m7.blend b4.blend m7c.blend tx mascara.glb 2>&1 | f; cp m7_tiras.npz m7c_tiras.npz; cp mascara.glb $G/greywood/damian/
python3 $T/animar.py m7c.blend m8.blend 2>&1 | f
python3 $T/exporta.py m8.blend $G/greywood/damian/damian.glb 2>&1 | f
python3 $T/texturas.py tx $G/greywood/damian
cd $G; timeout 500 godot --headless --path . --import 2>&1 | grep -i "error" | head; echo HECHO
