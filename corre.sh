G=$RUNNER_TEMP/Godot.app/Contents/MacOS/Godot; A=$RUNNER_TEMP/juego/assets; O=$RUNNER_TEMP/out
cp -R tests $A/tests; mkdir -p $O/fotos
export MAC_PCK=$RUNNER_TEMP/c.pck MAC_ESCENA=res://tests/mac_perf.tscn MAC_FOTOS=$O/fotos ZAREK_MOVIL=1 RE_HASTA=1 GW_TIEMPOS=
corre() { # nombre segundos argumentos…
  N=$1; T=$2; shift 2
  $G --path $A "$@" res://tests/mac.tscn > $O/$N.txt 2>&1 &
  P=$!; for i in $(seq $T); do kill -0 $P 2>/dev/null || break; sleep 1; [ $((i % 20)) = 0 ] && ps -o rss=,%cpu= -p $P >> $O/$N.mem; done; kill -9 $P 2>/dev/null
  grep -aE "^MAC|SCRIPT ERROR|ERROR" $O/$N.txt | head -150
}
MAC_SITIOS=vestibulo,cocina,segunda,bosque corre metal 1500 --rendering-method mobile --rendering-driver metal --resolution 1024x681
