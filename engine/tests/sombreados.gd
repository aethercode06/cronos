extends Node3D
## Compila en el dibujo del teléfono (Vulkan móvil) los sombreados que cambian: tests/sombreados.tscn con lavapipe. «SOMBREADOS OK» si no hay errores en el registro.
func _ready() -> void:
	GwLuz.prepara()
	RenderingServer.global_shader_parameter_add("evan_pos", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, -99, 0, 0.7))
	var c := Camera3D.new()
	add_child(c)
	c.position = Vector3(0, 0, 4)
	var l := OmniLight3D.new()
	add_child(l)
	l.position = Vector3(1, 1, 3)
	var ms: Array = []
	for r in ["res://greywood/evan/mano.gdshader", "res://greywood/vegetacion.gdshader", "res://greywood/mugre.gdshader", "res://greywood/pelo/pelo.gdshader", "res://greywood/paredes.gdshader", "res://greywood/desgaste.gdshader", "res://greywood/llama.gdshader", "res://greywood/suelo_mezcla.gdshader"]:
		var m := ShaderMaterial.new()
		m.shader = GwCalidad.sombreado(r)
		ms.append(m)
	(ms[0] as ShaderMaterial).set_shader_parameter("t_color", load("res://greywood/evan/mano.webp"))
	(ms[0] as ShaderMaterial).set_shader_parameter("t_sangre", load("res://greywood/evan/mano_sangre.webp"))
	(ms[0] as ShaderMaterial).set_shader_parameter("sangre", 1.0)
	var t := GwTelas.new()
	add_child(t)
	var b := ms[2] as ShaderMaterial
	var pm := PlaneMesh.new()
	pm.orientation = PlaneMesh.FACE_Z
	pm.size = Vector2(1, 1)
	pm.subdivide_width = 8
	pm.subdivide_depth = 8
	t.pon("abrigo", pm, Transform3D(Basis.IDENTITY, Vector3(-1.4, 0, 0)), b, self)
	t.telaranas([{"p": Vector3(1.4, -1, 0), "d": Vector3(0, 0, 1), "w": 1.2, "h": 1.6}])
	for i in ms.size():
		var g := MeshInstance3D.new()
		g.mesh = pm
		g.material_override = ms[i]
		g.position = Vector3(-1.35 + i * 0.7, 0.9, 0)
		add_child(g)
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/ti/somb.png")
	print("SOMBREADOS OK")
	get_tree().quit()
