printf '[application]\n\nrun/flush_stdout_on_print=true\n\n[threading]\n\nworker_pool/max_threads=8\nworker_pool/low_priority_thread_ratio=0.3\n' > $A/override.cfg      # con tres hilos el motor se queda parado al preparar sombreados
export GW_CALIENTA=1 GW_TIEMPOS=1
bash sube.sh
MAC_PCK=$RUNNER_TEMP/c21.pck MAC_QUE=nueva corre nueva 1500 res://tests/mac_carga.tscn --rendering-method mobile --rendering-driver metal --resolution 1024x681
rm -rf "$HOME/Library/Application Support/Godot/app_userdata"/*/vulkan "$HOME/Library/Application Support/Godot/app_userdata"/*/shader_cache
export GW_CALIENTA=1
MAC_PCK=$RUNNER_TEMP/c.pck MAC_QUE=publicada corre publicada 1500 res://tests/mac_carga.tscn --rendering-method mobile --rendering-driver metal --resolution 1024x681
