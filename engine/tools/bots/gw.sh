#!/bin/bash
# gw.sh <salida> <tarea> [argumentos]: las tareas del banco de pruebas de GREYWOOD
O=$1; T=$2; shift 2; mkdir -p "$O"; cd "$(dirname "$0")/../.."; L="$O/log.txt"
VE="timeout 8400 xvfb-run -a -s '-screen 0 1280x720x24' godot --path . --rendering-driver opengl3 --resolution \${RES:-1170x540} --fixed-fps 60"
export ZAREK_MOVIL=1 GW_SIN_IMPOSTORES=1
case $T in
  partida) PE_SEMILLA=$1 PE_DIF=$2 PE_EXPLORA=${3:-2} timeout 8400 godot --headless --path . --fixed-fps 60 res://tests/gw_persona.tscn > "$L" 2>&1;;
  robot) RE_DESDE=${1:-0} RE_HASTA=${2:-99} timeout 5000 godot --headless --path . --fixed-fps 60 res://tests/gw_relato.tscn > "$L" 2>&1;;
  parte) D=$1; [ "$1" -le 2 ] && D=0; RE_DESDE=$D RE_HASTA=$1 RE_FOTOS="$O" GW_SIN="$2" bash -c "$VE res://tests/gw_relato.tscn" > "$L" 2>&1;;
  manos) MF_SOLO=$1 RE_HASTA=1 RE_FOTOS="$O" GW_SIN=bosque,veg bash -c "$VE res://tests/manos_fotos.tscn" > "$L" 2>&1;;
  guion) E=$1; shift; env "$@" RE_FOTOS="$O" bash -c "$VE res://tests/$E.tscn" > "$L" 2>&1;;
  video) E=$1; shift; env "$@" DM_VIDEO="$O" RES=960x540 bash -c "${VE/--fixed-fps 60/--fixed-fps 30} res://tests/$E.tscn" > "$L" 2>&1;;
  seco) E=$1; shift; env "$@" timeout 6000 godot --headless --path . --fixed-fps 60 res://$E.tscn > "$L" 2>&1;;
esac
grep -E "^PE|^RE |PERSONA|RELATO|^ATR|^ANI|SCRIPT ERROR|Parse Error|GREYWOOD|Killed" "$L" > "$O/resumen.txt"; tail -5 "$L" >> "$O/resumen.txt"
[ -f tools/ojo/hoja.py ] || true
