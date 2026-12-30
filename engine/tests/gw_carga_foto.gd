extends Node
## Fotos de la pantalla de carga mientras prepara la casa (la primera vez tras una actualización). Con xvfb y opengl3:
## GW_CALIENTA=1 GW_SIN=bosque,veg,hiedra,lleno,detalle CF_FOTOS=carpeta [CF_EN=5,40,90] → una por cada tanto por ciento
func _ready() -> void:
	var gw: Node3D = load("res://greywood/greywood.tscn").instantiate()
	get_tree().root.add_child.call_deferred(gw)
	var en := Array((OS.get_environment("CF_EN") if OS.get_environment("CF_EN") != "" else "5,40,90").split(",")).map(func(x): return int(x))
	while not en.is_empty():
		await get_tree().process_frame
		if not is_instance_valid(gw.get("_carga")):
			if gw.get("partida"):
				break
			continue
		var l: Label = gw._carga_txt
		if not "·" in l.text:
			continue
		var p := int(l.text.get_slice("· ", 1))
		if p >= int(en[0]):
			en.pop_front()
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg(OS.get_environment("CF_FOTOS").path_join("carga_%02d.jpg" % p), 0.9)
			print("CF ", p, " · ", l.text)
	get_tree().quit()
