G=$RUNNER_TEMP/Godot.app/Contents/MacOS/Godot; A=$RUNNER_TEMP/juego/assets; O=$RUNNER_TEMP/out
cp -R tests $A/tests; mkdir -p $O/fotos
export MAC_PCK=$RUNNER_TEMP/c.pck MAC_FOTOS=$O/fotos ZAREK_MOVIL=1 RE_HASTA=1
corre() { # nombre segundos escena argumentos…
  N1=$1; T=$2; export MAC_ESCENA=$3; shift 3
  $G --path $A "$@" res://tests/mac.tscn > $O/$N1.txt 2>&1 &
  P=$!; for i in $(seq $T); do kill -0 $P 2>/dev/null || break; [ $i = 40 ] && grep -q "Parse Error" $O/$N1.txt && break; sleep 1; [ $((i % 20)) = 0 ] && echo "$i $(ps -o rss=,%cpu= -p $P)" >> $O/$N1.mem; [ $((i % 60)) = 0 ] && [ -z "$CALLA" ] && bash sube.sh; done; kill -9 $P 2>/dev/null
}
. ./tareas.sh
