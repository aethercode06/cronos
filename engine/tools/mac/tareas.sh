printf '[application]\n\nrun/flush_stdout_on_print=true\n\n[threading]\n\nworker_pool/max_threads=8\nworker_pool/low_priority_thread_ratio=0.3\n' > $A/override.cfg      # con tres hilos el motor se queda parado al preparar sombreados
caffeinate -dimsu &
export GW_CALIENTA=1
bash sube.sh
D="$HOME/Library/Application Support/Godot/app_userdata"; C=$(getconf DARWIN_USER_CACHE_DIR)
limpia() { # todo lo preparado, fuera: lo del juego y lo que guarda el sistema
  find "$C" -maxdepth 3 -iname '*metal*' > $O/caches_$1.txt 2>/dev/null
  rm -rf "$D"/*/vulkan "$D"/*/shader_cache; find "$C" -maxdepth 3 -iname '*metal*' -prune -exec rm -rf {} + 2>/dev/null
}
avisos() { # lo que dice el sistema de la gráfica
  (log show --last 25m --style compact --predicate 'process == "Godot"' 2>/dev/null | grep -iE "gpu|command buffer|metal" | grep -iE "error|timeout|abort|hang|ignor|restart" | cut -c1-240 | sed -E 's/^[0-9-]+ [0-9:.]+ //' | sort | uniq -c | sort -rn | head -60) > $O/avisos_$1.txt
}
mira() { # nombre paquete segundos: cada fotograma por dentro, sin subir nada mientras
  limpia $1; bash sube.sh
  CALLA=1 MAC_PCK=$2 MAC_QUE=$1 RE_HASTA=99 PE_HASTA=150 PE_SEMILLA=5 PE_DIF=1 corre $1 $3 res://tests/mac_tiron.tscn --rendering-method mobile --rendering-driver metal --resolution 1560x720
  avisos $1; bash sube.sh
}
(while :; do :; done) & H=$!      # un núcleo siempre despierto: ¿la física espera a que se despierten los otros?
nice -n 10 yes > /dev/null & H2=$!
mira despierto_21 $RUNNER_TEMP/c21.pck 900
kill $H $H2
mira dormido_21 $RUNNER_TEMP/c21.pck 900
