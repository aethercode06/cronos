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
export MAC_PCK=$RUNNER_TEMP/c21.pck MAC_QUE=mapa2
for v in 1 2 3; do      # (la gráfica virtual del Mac a veces se cae sola al empezar)
  MM_SITIOS="9.8,0.82,-14.2,152;-9.7,4.42,-1.1,273;-21.7,0.1,-1.5,263;9.3,0.1,20.2,56;16.0,0.1,10.7,97;-10.3,0.1,-11.1,355;8.1,0.82,-13.5,342;7.9,0.82,-3.5,348;3.8,4.42,-6.3,-78;-0.3,0.82,-1.5,181;-6.6,0.82,7.7,351;-2.0,-2.58,-5.5,-133;0.6,7.92,-7.8,186;6.8,0.82,6.4,-126;-12.2,0.82,1.3,322" corre mapa2 2400 res://tests/mac_mapa2.tscn --rendering-method mobile --rendering-driver metal --resolution 1560x720
  bash sube.sh
  grep -q "MAC FIN" $O/mapa2.txt && break
done
bash sube.sh
