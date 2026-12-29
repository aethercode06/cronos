export MAC_SITIOS=vestibulo,cocina,segunda,porche MAC_GRANDE=1
{ ls -la $A | head -30; ls $A/greywood | head; du -sh $A; } > $O/diag.txt 2>&1
bash sube.sh
corre metal 2400 res://tests/mac_perf.tscn --rendering-method mobile --rendering-driver metal --resolution 1024x681
