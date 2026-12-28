extends Node3D
## La luz calculada en el dibujo del teléfono (Vulkan móvil con lavapipe): suelo, techo, paredes y un cubo del pasillo de arriba, sin la casa.
class Falso extends Node3D:
	var interior
	var puertas
	var damian = null
	var madre = null
class FalsoInt:
	var luces: Array = []
	var focos: Array = []
	var _vistas := {}
class FalsoPu:
	var puertas: Array = []
func _ready() -> void:
	GwLuz.prepara()
	var j := Falso.new()
	j.interior = FalsoInt.new()
	j.puertas = FalsoPu.new()
	for i in 95:
		j.interior.luces.append({"gi": 1.0})
	add_child(j)
	var lu := GwLuz.new()
	add_child(lu)
	lu.construir(j)
	for i in 2:
		lu._t = 0.0
		lu.tick()
	var c := Camera3D.new()
	add_child(c)
	c.position = Vector3(0.8, 6.0, 7.8)
	c.look_at(Vector3(0, 5.8, -2))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	c.environment = env
	var ms: Array = []
	for r in ["mugre.gdshader", "desgaste.gdshader", "luz/material.gdshader"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://greywood/" + r)
		ms.append(m)
	ms[1].set_shader_parameter("ao_fuerza", 0.0)
	for q in [[Vector3(-0.5, 4.38, 3), Vector3(6.6, 0.04, 13), 1], [Vector3(-0.5, 7.8, 3), Vector3(6.6, 0.04, 13), 1], [Vector3(-3.8, 6.1, 3), Vector3(0.04, 3.4, 13), 2], [Vector3(2.8, 6.1, 3), Vector3(0.04, 3.4, 13), 0], [Vector3(-1.2, 4.9, 4.0), Vector3(0.8, 1.0, 0.8), 2]]:
		var g := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = q[1]
		g.mesh = b
		g.material_override = ms[q[2]]
		add_child(g)
		g.global_position = q[0]
	for i in 8:
		await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	print("LUZ ", RenderingServer.get_current_rendering_method(), " centro ", im.get_pixel(im.get_width() / 2, im.get_height() * 3 / 4), " media ", im.get_width())
	im.save_png(OS.get_environment("SALE"))
	var a := lu._sv.get_texture().get_image()
	a.convert(Image.FORMAT_RGBAF)
	print("ATLAS ", a.get_size())
	var f := FileAccess.open(OS.get_environment("SALE") + ".raw", FileAccess.WRITE)
	f.store_buffer(a.get_data())
	f.close()
	get_tree().quit()
