printf '[threading]\n\nworker_pool/max_threads=8\nworker_pool/low_priority_thread_ratio=0.3\n' > $A/override.cfg      # con tres hilos el motor se queda parado al preparar sombreados
export MAC_SITIOS=cocina,vestibulo MAC_GRANDE=1
bash sube.sh
export MAC_PCK=$RUNNER_TEMP/c21.pck MAC_QUE=nueva
corre claros 1800 res://tests/mac_gpu3.tscn --rendering-method mobile --rendering-driver metal --resolution 1024x681
export MAC_SITIOS=vestibulo,cocina,segunda,porche MAC_CLASES=
corre nueva 1500 res://tests/mac_gpu2.tscn --rendering-method mobile --rendering-driver metal --resolution 1024x681
