extends SceneTree
func _initialize():
	printerr("SONDA ", RenderingServer.get_video_adapter_name(), " · ", RenderingServer.get_video_adapter_api_version(), " · pantalla ", DisplayServer.screen_get_size(), " ventana ", DisplayServer.window_get_size())
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	for i in 30: await process_frame
	var t := Time.get_ticks_usec()
	for i in 200: await process_frame
	printerr("SONDA vacío: ", (Time.get_ticks_usec() - t) / 200000.0, " ms por fotograma · ", root.size)
	quit()
