cp sonda.gd $A/
for drv in metal vulkan; do
  $G --path $A --rendering-method mobile --rendering-driver $drv --resolution 1024x681 -s sonda.gd > $O/sonda_$drv.txt 2>&1 &
  P=$!; for i in $(seq 40); do kill -0 $P 2>/dev/null || break; sleep 1; done; kill -9 $P 2>/dev/null
done
bash sube.sh
export MAC_SITIOS=vestibulo,cocina,segunda,bosque
corre metal 1300 res://tests/mac_perf.tscn --rendering-method mobile --rendering-driver metal --resolution 1024x681 --print-fps
