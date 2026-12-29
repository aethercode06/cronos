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
  vk) # como dibuja el teléfono (Vulkan móvil, por software). Con pocos hilos el motor se queda parado al compilar sombreados: se le dan ocho.
    # La casa entera pide unos 15 GB: lo que falta, en el disco
    [ -n "$CI" ] && { sudo fallocate -l 28G /mnt/mas && sudo chmod 600 /mnt/mas && sudo mkswap /mnt/mas && sudo swapon /mnt/mas; } > /dev/null 2>&1; free -g > "$O/memoria.txt"
    E=$1; shift; printf '[threading]\n\nworker_pool/max_threads=8\nworker_pool/low_priority_thread_ratio=0.3\n' > override.cfg
    env "$@" RE_FOTOS="$O" VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json timeout 8400 xvfb-run -a -s '-screen 0 1280x720x24' godot --path . --rendering-driver vulkan --rendering-method mobile --disable-vsync --resolution ${RES:-780x360} --fixed-fps 60 res://tests/$E.tscn > "$L" 2>&1; rm -f override.cfg;;
  seco) E=$1; shift; env "$@" timeout 6000 godot --headless --path . --fixed-fps 60 res://$E.tscn > "$L" 2>&1;;
esac
grep -E "^PE|^GG|^VK|^TR|^RE |PERSONA|RELATO|^ATR|^ANI|SCRIPT ERROR|Parse Error|GREYWOOD|Killed" "$L" > "$O/resumen.txt"; tail -5 "$L" >> "$O/resumen.txt"
[ -f tools/ojo/hoja.py ] || true
