printf '[application]\n\nrun/flush_stdout_on_print=true\n\n[threading]\n\nworker_pool/max_threads=8\nworker_pool/low_priority_thread_ratio=0.3\n' > $A/override.cfg      # con tres hilos el motor se queda parado al preparar sombreados
caffeinate -dimsu &
export GW_CALIENTA=1
bash sube.sh
D="$HOME/Library/Application Support/Godot/app_userdata"; C=$(getconf DARWIN_USER_CACHE_DIR)
limpia() { # todo lo preparado, fuera: lo del juego y lo que guarda el sistema
  rm -rf "$D"/*/vulkan "$D"/*/shader_cache; find "$C" -maxdepth 3 -iname '*metal*' -prune -exec rm -rf {} + 2>/dev/null
}
juega() { # nombre paquete segundos: como una persona, recién actualizado y sin límite de fotogramas
  limpia; bash sube.sh
  CALLA=1 MAC_PCK=$2 MAC_QUE=$1 RE_HASTA=99 PE_SEMILLA=5 PE_DIF=1 corre $1 $3 res://tests/mac_persona.tscn --rendering-method mobile --rendering-driver metal --resolution 1560x720
  bash sube.sh
}
limpia
export MAC_PCK=$RUNNER_TEMP/c21.pck MAC_QUE=mapa
MM_N=300 corre mapa 1500 res://tests/mac_mapa.tscn --rendering-method mobile --rendering-driver metal --resolution 1560x720
bash sube.sh
CALLA=1 GW_APRIETA=2 juega final_21 $RUNNER_TEMP/c21.pck 660
CALLA=1 juega final_20 $RUNNER_TEMP/c.pck 560
