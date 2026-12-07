#!/bin/bash
# Los 15 bots de pruebas de La Sombra de Zarek. Cada uno hace una tarea distinta; uso: bot.sh <n> <carpeta_salida>
# (los lanza .github/workflows/zarek_bots.yml, uno por máquina; también sirven en local de uno en uno).
N=$1; OUT=$2; mkdir -p "$OUT"
G="godot --path engine --fixed-fps 60"
H="timeout 5400 $G --headless"
vista() { timeout 6600 xvfb-run -a -s "-screen 0 1280x720x24" godot --path engine --fixed-fps 60 --rendering-driver opengl3 --resolution 1170x540 "$@"; }
case $N in
  0)  echo "Recorre todas las salas sin Damián (casa A): atascos, caídas, salas sin camino" > "$OUT/tarea.txt"
      QA_SIN_DAMIAN=1 QA_SALAS=200 QA_LIMITE=6000 $H res://tests/zarek_qa.tscn > "$OUT/log.txt" 2>&1 ;;
  1)  echo "Recorre todas las salas sin Damián en otra casa (semilla 222) y otro orden" > "$OUT/tarea.txt"
      ZAREK_SEMILLA=222 QA_SEMILLA=3 QA_SIN_DAMIAN=1 QA_SALAS=200 QA_LIMITE=6000 $H res://tests/zarek_qa.tscn > "$OUT/log.txt" 2>&1 ;;
  2)  echo "Recorre la casa con Damián cazando: si atraviesa paredes o puertas, si aparece de golpe a la vista" > "$OUT/tarea.txt"
      ZAREK_SEMILLA=333 QA_SALAS=200 QA_LIMITE=3000 $H res://tests/zarek_qa.tscn > "$OUT/log.txt" 2>&1 ;;
  3)  echo "Lo mismo con Damián en otra casa (semilla 444)" > "$OUT/tarea.txt"
      ZAREK_SEMILLA=444 QA_SEMILLA=9 QA_SALAS=200 QA_LIMITE=3000 $H res://tests/zarek_qa.tscn > "$OUT/log.txt" 2>&1 ;;
  4|5|6|7|8)
      case $N in 4) P=0; PT=0/2;; 5) P=0; PT=1/2;; 6) P=1; PT=0/2;; 7) P=1; PT=1/2;; 8) P=2,-1; PT=0/1;; esac
      echo "Mira cada sala de la planta $P (parte $PT) con la imagen real: fotos y parpadeos (cámara movida 3 mm)" > "$OUT/tarea.txt"
      QA_FOTOS="$OUT/fotos" OJO_PLANTA=$P OJO_PARTE=$PT OJO_VISTAS=3 vista res://tests/zarek_qa.tscn > "$OUT/log.txt" 2>&1
      python3 engine/tools/ojo/parpadeo.py "$OUT/fotos" > "$OUT/parpadeo.txt" 2>&1
      python3 engine/tools/ojo/hoja.py "$OUT/fotos" 6 >> "$OUT/parpadeo.txt" 2>&1 ;;
  9)  echo "Juega con la imagen real y Damián activo: fotos cada 12 s y cada vez que Damián está a la vista" > "$OUT/tarea.txt"
      QA_FOTOS="$OUT/fotos" OJO_CADA=12 OJO_MAX=60 QA_SALAS=40 QA_LIMITE=900 ZAREK_SEMILLA=555 vista res://tests/zarek_qa.tscn > "$OUT/log.txt" 2>&1
      python3 engine/tools/ojo/hoja.py "$OUT/fotos" 6 > /dev/null 2>&1 ;;
  10) echo "Auditoría de objetos: flotando, hundidos, en muros, duplicados, cruzados, lógica (lo colgado cuelga)" > "$OUT/tarea.txt"
      ZFIGHT=1 $H res://tests/auditoria.tscn > "$OUT/log.txt" 2>&1 ;;
  11) echo "Navegación: salas sin camino y puertas que no se cruzan" > "$OUT/tarea.txt"
      $H res://tests/nav_check.tscn > "$OUT/log.txt" 2>&1
      $H res://tests/nav_puertas.tscn >> "$OUT/log.txt" 2>&1 ;;
  12) echo "Reglas del juego (prueba completa) y la mano/linterna" > "$OUT/tarea.txt"
      $H res://zarek/prueba.tscn > "$OUT/log.txt" 2>&1
      $H res://tests/mano_lag.tscn >> "$OUT/log.txt" 2>&1 ;;
  13) echo "Partidas completas de principio a fin (normal y difícil)" > "$OUT/tarea.txt"
      $H res://tests/zarek_bot.tscn -- partidas=3 dif=1 escala=4 limite=1200 > "$OUT/log.txt" 2>&1
      $H res://tests/zarek_bot.tscn -- partidas=2 dif=2 escala=4 limite=1200 >> "$OUT/log.txt" 2>&1 ;;
  14) echo "Escaleras (rectas y en L de la torre) y pasos especiales: subir, bajar y llegar a suelo libre" > "$OUT/tarea.txt"
      QA_FOTOS="$OUT/fotos" QA_PASOS=1 vista res://tests/zarek_qa.tscn > "$OUT/log.txt" 2>&1 ;;
esac
grep -E "^(QA|AUD|NAV|BOT|PASO|LAG|OJO|FALLO)|ZAREK OK|SCRIPT ERROR|Parse Error|handle_crash" "$OUT/log.txt" > "$OUT/resumen.txt" 2>/dev/null
echo "bot $N terminado"
