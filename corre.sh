G=$RUNNER_TEMP/Godot.app/Contents/MacOS/Godot; A=$RUNNER_TEMP/juego/assets; O=$RUNNER_TEMP/out
cp -R tests $A/tests
$G --version
cat > $A/sonda.gd <<'P'
extends SceneTree
func _initialize():
	print("SONDA ", RenderingServer.get_video_adapter_name(), " · ", RenderingServer.get_video_adapter_vendor(), " · ", RenderingServer.get_video_adapter_api_version(), " · pantalla ", DisplayServer.screen_get_size(), " ", DisplayServer.screen_get_refresh_rate(), " ventana ", DisplayServer.window_get_size())
	for i in 30: await process_frame
	print("SONDA ventana ", DisplayServer.window_get_size(), " ", root.size)
	quit()
P
for drv in metal vulkan; do
  $G --path $A --rendering-method mobile --rendering-driver $drv --resolution 2316x1080 -s sonda.gd > $O/sonda_$drv.txt 2>&1 &
  P=$!; for i in $(seq 90); do kill -0 $P 2>/dev/null || break; sleep 1; done; kill -9 $P 2>/dev/null; tail -5 $O/sonda_$drv.txt
done
