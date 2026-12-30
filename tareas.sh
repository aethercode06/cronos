printf '[application]\n\nrun/flush_stdout_on_print=true\n\n[threading]\n\nworker_pool/max_threads=8\nworker_pool/low_priority_thread_ratio=0.3\n' > $A/override.cfg      # con tres hilos el motor se queda parado al preparar sombreados
caffeinate -dimsu & 
export GW_CALIENTA=1
bash sube.sh
for v in a b; do
rm -rf "$HOME/Library/Application Support/Godot/app_userdata"/*/vulkan "$HOME/Library/Application Support/Godot/app_userdata"/*/shader_cache
MAC_PCK=$RUNNER_TEMP/c21.pck MAC_QUE=nueva_$v corre nueva_$v 1200 res://tests/mac_carga.tscn --rendering-method mobile --rendering-driver metal --resolution 1024x681
done
