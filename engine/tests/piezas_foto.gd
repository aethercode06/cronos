extends Node3D
## Una foto de cada cosa que se lleva encima, sola y con luz de estudio, para pasarla a lápiz (tools/greywood/lapiz.py): PZ_SALE=carpeta.
## [modelo, giro, cabeceo]
const Q := {"aceite": ["zarek/objetos/s_gasolina2", 0.6, 0.25], "cuerda": ["zarek/objetos/s_cuerda", 0.5, 0.8], "clavos": ["zarek/kit/tabla_vieja", 0.5, 0.7], "alcohol": ["zarek/objetos/s_botella", 0.4, 0.2],
	"cerillas": ["zarek/objetos/s_cerillas", 0.7, 0.7], "cadena": ["zarek/objetos/s_cadena", 0.5, 0.9], "vela": ["zarek/objetos/s_vela", 0.4, 0.25], "manta": ["greywood/hogar/sabanas_dobladas", 0.6, 0.5],
	"pastillas": ["greywood/hogar/pastillas", 0.5, 0.4], "tela": ["greywood/hogar/trapo", 0.5, 0.9], "pilas": ["zarek/objetos/s_pila", 0.7, 0.6], "gasolina": ["zarek/objetos/s_gasolina", 0.6, 0.25],
	"coctel": ["zarek/objetos/s_botella", 0.4, 0.2], "senuelo": ["zarek/objetos/t_maniqui_1900", 0.3, 0.05], "cepo": ["zarek/objetos/s_cepo", 0.6, 0.7], "latas": ["zarek/objetos/s_latas", 0.5, 0.4],
	"camara": ["greywood/objetos/o_camara", 0.35, 0.3], "llave": ["greywood/objetos/o_llave_vieja", 0.5, 1.2], "fusible": ["zarek/objetos/s_fusible", 0.6, 0.6], "zapato": ["greywood/objetos/zapato_ines", 0.9, 0.35],
	"radio": ["greywood/hogar/radio_mano", 0.4, 0.2], "bateria": ["zarek/objetos/s_bateria", 0.6, 0.4], "cizalla": ["greywood/objetos/cizalla", 0.4, 1.1]}
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.WHITE
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.75
	we.environment = e
	add_child(we)
	var l := DirectionalLight3D.new()
	l.rotation = Vector3(-0.8, 0.9, 0)
	l.light_energy = 1.7
	add_child(l)
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.near = 0.01
	add_child(c)
	for k in Q:
		var r := "res://%s.glb" % Q[k][0]
		if not ResourceLoader.exists(r):
			print("falta ", r)
			continue
		var n: Node3D = (load(r) as PackedScene).instantiate()
		add_child(n)
		if k in ["cepo", "manta", "pastillas", "tela", "radio"]:      # vienen blancos: su color lo pone el juego
			var g := StandardMaterial3D.new()
			g.albedo_color = Color(0.42, 0.40, 0.38) if not k in ["cepo", "radio"] else Color(0.2, 0.18, 0.16)
			for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
				m.material_override = g
		var caja := AABB()
		var ya := false
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			var b := m.global_transform * m.get_aabb()
			caja = caja.merge(b) if ya else b
			ya = true
		var ce := caja.get_center()
		var ra := caja.size.length() * 0.5
		var d := Basis(Vector3.UP, Q[k][1]) * Basis(Vector3.RIGHT, -Q[k][2]) * Vector3(0, 0, 1)
		c.global_position = ce + d * ra * 4.0
		c.look_at(ce, Vector3.UP if absf(d.y) < 0.98 else Vector3.FORWARD)
		c.far = ra * 9.0
		# lo que ocupa en pantalla
		var mx := 0.0
		for i in 8:
			var q := c.global_transform.affine_inverse() * caja.get_endpoint(i)
			mx = maxf(mx, maxf(absf(q.x), absf(q.y)))
		c.size = mx * 2.25
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("PZ_SALE") + "/%s.png" % k)
		RenderingServer.render_loop_enabled = false
		n.queue_free()
		await get_tree().process_frame
	get_tree().quit()
