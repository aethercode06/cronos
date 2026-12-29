extends RefCounted
class_name GwFuego
## Un fuego de verdad: llamas dibujadas, humo, brasas y su luz. GwFuego.hacer(padre, p, con_lena) → {n, p, luz}

static var _tex: ImageTexture
static func _bola() -> ImageTexture:
	if _tex:
		return _tex
	var im := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var r := Vector2(x - 31.5, y - 31.5).length() / 31.5
			im.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - r, 0.0, 1.0), 1.7)))
	_tex = ImageTexture.create_from_image(im)
	return _tex

## Polvo y desconchones que caen: motas redondas y blandas, con la luz que haya ahí. (Eran cuadraditos opacos que daban la espalda a la linterna: en la
## pantalla, cuadros negros.)
static func mota(juego: Node, p: Vector3, col: Color) -> StandardMaterial3D:
	var l := 0.1
	if juego.get("interior") != null and juego._dentro:
		l += 0.3 * minf(2.0, float(juego.interior.luz_en(p)))
	if juego.get("flash") != null and juego.flash.visible:
		l += 0.45
	l = minf(l, 0.9)
	var m := _mat_humo(Color(col.r * l, col.g * l, col.b * l, 0.85))
	m.vertex_color_use_as_albedo = false
	return m

static func _mat_humo(col: Color, suma := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = _bola()
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.disable_fog = true
	if suma:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

static func _cuadro(m: Material) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.6, 0.6)
	q.material = m
	return q

static func hacer(padre: Node3D, p: Vector3, con_lena := true, ancho := 0.55) -> Dictionary:
	var n := Node3D.new()
	padre.add_child(n)
	n.global_position = p
	for x in [[Color(1.5, 1.4, 1.2, 1.0), 14, 0.85, 0.9, true, 2.3], [Color(0.07, 0.06, 0.055, 0.42), 12, 2.4, 1.4, false, 3.0]]:
		var c := CPUParticles3D.new()
		c.amount = x[1]
		c.lifetime = x[2]
		c.preprocess = 1.0
		c.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		c.emission_box_extents = Vector3(ancho, 0.05, ancho)
		c.direction = Vector3.UP
		c.spread = 12.0
		c.initial_velocity_min = float(x[3]) * 0.6
		c.initial_velocity_max = x[3]
		c.gravity = Vector3(0, 0.8, 0)
		c.scale_amount_min = float(x[5]) * 0.5
		c.scale_amount_max = x[5]
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.0))
		g.set_color(1, Color(0.8, 0.25, 0.1, 0.0))
		g.add_point(0.18, Color(1, 1, 0.8, 1.0))
		g.add_point(0.6, Color(1, 0.6, 0.4, 0.7))
		c.color_ramp = g
		if x[4]:
			# llamas dibujadas (4 formas), más altas que anchas y cada una distinta
			var mf := _mat_humo(x[0])
			mf.albedo_texture = load("res://greywood/texturas/llama_hoja.png")
			mf.particles_anim_h_frames = 4
			mf.particles_anim_v_frames = 1
			c.anim_offset_max = 1.0
			var q := QuadMesh.new()
			q.size = Vector2(0.52, 0.8)
			q.material = mf
			c.mesh = q
			g.set_color(1, Color(1.0, 0.5, 0.3, 0.0))
			c.position.y = 0.45
			c.angle_min = -9.0
			c.angle_max = 9.0
		else:
			c.mesh = _cuadro(_mat_humo(x[0]))
		c.visibility_range_end = 22.0
		n.add_child(c)
		if not x[4]:
			c.position.y = 1.1
	if not con_lena:
		return {"n": n, "p": p, "luz": _luz_fuego(n)}
	var le: Node3D = (load("res://zarek/kit/monton_carbon.glb") as PackedScene).instantiate()
	n.add_child(le)
	var cl := GwPuertas._caja(le)
	le.scale = Vector3.ONE * (1.15 / maxf(0.1, maxf(cl.size.x, cl.size.z)))
	le.position = -cl.get_center() * le.scale.x
	le.position.y = -0.04
	le.scale *= Vector3(0.82, 0.42, 0.82)      # un lecho de carbón, no una bola
	var brasa := StandardMaterial3D.new()
	brasa.albedo_color = Color(0.035, 0.03, 0.028)
	brasa.roughness = 1.0
	brasa.emission_enabled = true
	brasa.emission = Color(0.9, 0.2, 0.03)
	brasa.emission_energy_multiplier = 0.018
	for mi in le.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = brasa
	return {"n": n, "p": p, "luz": _luz_fuego(n)}

static func _luz_fuego(n: Node3D) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.45, 0.16)
	l.omni_range = 6.5
	l.light_energy = 2.4
	l.shadow_enabled = false
	l.position.y = 0.8
	n.add_child(l)
	return l

