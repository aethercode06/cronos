extends Node3D
## El color de la tabla (tinte.gd) contra el del filtro de siempre (post.gdshader), en Vulkan móvil: la misma pared de colores con los dos.
func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.025)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var c := Camera3D.new()
	add_child(c)
	c.environment = env
	c.position = Vector3(0, 0, 5)
	for i in 14:
		for j in 7:
			var m := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(0.55, 0.55)
			m.mesh = q
			var mt := StandardMaterial3D.new()
			mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mt.albedo_color = Color.from_hsv(j / 7.0, 0.0 if j == 0 else 0.7, pow((i + 0.5) / 14.0, 1.4))
			m.material_override = mt
			m.position = Vector3((i - 6.5) * 0.6, (j - 3) * 0.6, 0)
			add_child(m)
	var pm := ShaderMaterial.new()
	pm.shader = load("res://greywood/post.gdshader")
	pm.set_shader_parameter("vineta", 0.0)
	pm.set_shader_parameter("grano", 0.0)
	pm.set_shader_parameter("nitidez", 0.0)
	pm.set_shader_parameter("aberracion", 0.0)
	pm.set_shader_parameter("tinte_sombras", Vector3(0.75, 1.0, 1.2))
	pm.set_shader_parameter("saturacion", 0.7)
	var cl := CanvasLayer.new()
	add_child(cl)
	var cr := ColorRect.new()
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	cr.material = pm
	cl.add_child(cr)
	var vp := get_viewport()
	vp.use_hdr_2d = true
	pm.set_shader_parameter("lineal", true)
	var a := await _saca(true)
	cl.visible = false
	vp.use_hdr_2d = false
	var ti := GwTinte.new()
	add_child(ti)
	print("TINTE montado: ", ti.monta(pm, env))
	var b := await _saca(false)
	var md := 0.0
	var mx := 0.0
	var n := 0
	for y in range(4, a.get_height(), 9):
		for x in range(4, a.get_width(), 9):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			var d := maxf(absf(p.r - q.r), maxf(absf(p.g - q.g), absf(p.b - q.b)))
			md += d
			mx = maxf(mx, d)
			n += 1
	print("TINTE diferencia media %.4f · peor %.4f" % [md / n, mx])
	a.convert(Image.FORMAT_RGB8)
	b.convert(Image.FORMAT_RGB8)
	a.save_png("/tmp/ui/ti_a.png")
	b.save_png("/tmp/ui/ti_b.png")
	get_tree().quit()

func _saca(lin: bool) -> Image:
	for i in 6:
		await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGBAF)
	if lin:
		im.linear_to_srgb() if false else null
		for y in im.get_height():
			for x in im.get_width():
				im.set_pixel(x, y, im.get_pixel(x, y).linear_to_srgb())
	return im
