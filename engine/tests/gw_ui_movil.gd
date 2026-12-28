extends Control
## Los sombreados de los menús (título, llama de la carga, deslizador) en el dibujo del teléfono: SALE=foto.png, con Vulkan móvil o con opengl3.
func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	GwArte.viste()
	var f := ColorRect.new()
	f.color = Color(0.012, 0.011, 0.012)
	f.set_anchors_preset(PRESET_FULL_RECT)
	add_child(f)
	for i in 2:
		var t := GwArte.pinta("titulo", Color(0.9, 0.85, 0.74), self)
		t.position = Vector2(40 + 620 * i, 30)
		t.size = Vector2(580, 218)
		var m := GwArte.revela(t, 0.0)
		m.set_shader_parameter("k", 0.45 + 0.55 * i)
	var v := GwArte.pinta("vela", Color.WHITE, self)
	v.position = Vector2(300, 420)
	v.size = Vector2(64, 200)
	var ll := ColorRect.new()
	ll.position = Vector2(305, 350)
	ll.size = Vector2(52, 84)
	var m2 := ShaderMaterial.new()
	m2.shader = Shader.new()
	m2.shader.code = GwArte.SH_LLAMA
	m2.set_shader_parameter("lineal", GwArte.lineal(self))
	ll.material = m2
	add_child(ll)
	var d := GwDeslizador.crea(0, 1, 0.05, 0.6, func(x: float): return str(int(x * 100)))
	d.position = Vector2(560, 400)
	d.size = Vector2(560, 60)
	add_child(d)
	for q in 4:
		var ic := GwArte.pinta("ico_" + ["linterna", "agachar", "usar", "cerilla"][q], Color(0.95, 0.9, 0.8), self)
		ic.position = Vector2(560 + 130 * q, 520)
		ic.size = Vector2(90, 90)
	for i in 6:
		await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	if GwArte.lineal(self) > 0.5:
		im.convert(Image.FORMAT_RGBAF)
		im.linear_to_srgb() if im.get_format() == Image.FORMAT_RGBA8 else null
		for y in im.get_height():
			for x in im.get_width():
				im.set_pixel(x, y, im.get_pixel(x, y).linear_to_srgb())
		im.convert(Image.FORMAT_RGBA8)
	im.save_png(OS.get_environment("SALE"))
	get_tree().quit()
