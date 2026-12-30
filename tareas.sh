printf '[threading]\n\nworker_pool/max_threads=8\nworker_pool/low_priority_thread_ratio=0.3\n' > $A/override.cfg      # con tres hilos el motor se queda parado al preparar sombreados
export MAC_GRANDE=1 MAC_SITIOS=cocina,vestibulo,porche,segunda
bash sube.sh
export MAC_PCK=$RUNNER_TEMP/c21.pck MAC_QUE=nueva MAC_CLASES=cocina,vestibulo,porche
corre nueva 2700 res://tests/mac_gpu4.tscn --rendering-method mobile --rendering-driver metal --resolution 1024x681
export MAC_PCK=$RUNNER_TEMP/c.pck MAC_QUE=publicada MAC_CLASES=
corre publicada 1300 res://tests/mac_gpu4.tscn --rendering-method mobile --rendering-driver metal --resolution 1024x681
