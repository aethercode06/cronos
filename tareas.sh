printf '[threading]\n\nworker_pool/max_threads=8\nworker_pool/low_priority_thread_ratio=0.3\n' > $A/override.cfg      # con tres hilos el motor se queda parado al preparar sombreados
export MAC_SITIOS=vestibulo,cocina,segunda,porche MAC_GRANDE=1 MAC_CLASES=cocina,vestibulo
{ ls -la $A | head -30; ls $A/greywood | head; du -sh $A; } > $O/diag.txt 2>&1
bash sube.sh
export MAC_PCK=$RUNNER_TEMP/c21.pck MAC_QUE=nueva
corre nueva 1500 res://tests/mac_gpu2.tscn --rendering-method mobile --rendering-driver metal --resolution 1024x681
bash sube.sh
export MAC_PCK=$RUNNER_TEMP/c.pck MAC_QUE=publicada
corre publicada 1500 res://tests/mac_gpu2.tscn --rendering-method mobile --rendering-driver metal --resolution 1024x681
