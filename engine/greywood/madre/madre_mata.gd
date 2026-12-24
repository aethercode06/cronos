class_name GwMadreMata
extends Node3D
## Cuando te alcanza: la vista pasa a esta cámara y ella te coge la cara («atrapa») o te tira de espaldas y se te sube
## encima («derriba»). Se turnan, para no morir dos veces igual. La primera vez de cada una entera; luego, corta.
## La primera vez que te coge no mata: tocando la pantalla deprisa te sueltas (libra = true; devuelve true si lo consigues).
## Dentro del armario (dentro = true) no se ve más que su cara: lo demás es negro.
## Al acabar no toca nada más: la pantalla en negro la pone partida.la_toca().

var cam: Camera3D
var luz: OmniLight3D
var luz2: OmniLight3D
var en_marcha := false
var vistas := {"atrapa": 0, "derriba": 0}
var foto := -1.0            # para las fotos: se queda parada en ese segundo

func _ready() -> void:
	top_level = true
	cam = Camera3D.new()
	cam.near = 0.02
	cam.cull_mask = 0xFFFFF & ~(1 << 19)      # sin la linterna en la mano
	add_child(cam)
	luz = OmniLight3D.new()
	luz.omni_range = 3.2
	luz.omni_attenuation = 1.4
	luz.light_color = Color(1.0, 0.93, 0.84)
	luz.light_energy = 0.0
	luz.visible = false
	add_child(luz)
	luz2 = luz.duplicate()      # relleno frío del otro lado: sin él, media cara quedaba a manchas
	luz2.light_color = Color(0.62, 0.72, 0.85)
	luz.layers = 0xFFFFF         # la cámara del armario solo ve la capa de ella: las luces también tienen que estar
	luz2.layers = 0xFFFFF
	luz2.light_specular = 0.0
	add_child(luz2)

## ¿Cabe caer de espaldas? (hacia atrás de ti y a los lados)
func cabe(md: GwMadre, pl: AetherPlayerFP, d: Vector3) -> bool:
	var sp := get_world_3d().direct_space_state
	var p := pl.global_position
	for y in [0.25, 0.9]:
		for x in [-0.3, 0.3]:
			var o: Vector3 = p + d.cross(Vector3.UP) * x + Vector3(0, y, 0)
			if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 1.35, 1, [pl.get_rid()])).is_empty():
				return false
	return absf(p.y - md.global_position.y) < 0.25

const HACEN_FALTA := [8, 11, 15, 19]
const DA := 6.0                # segundos para soltarse
var _toques := 0
var _forcejea := false
var _capa: CanvasLayer
var _lab: Label
var _aro: Control
func _input(ev: InputEvent) -> void:
	if not _forcejea:
		return
	var si := ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed
	si = si or ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and not DisplayServer.is_touchscreen_available()
	si = si or ev is InputEventKey and ev.pressed and not ev.echo or ev is InputEventJoypadButton and ev.pressed
	if si:
		toque()
		get_viewport().set_input_as_handled()

func toque() -> void:
	_toques += 1
	if _aro:
		_aro.scale = Vector2.ONE * 0.8

func _aviso(si: bool) -> void:
	if si and _capa == null:
		_capa = CanvasLayer.new()
		_capa.layer = 80
		add_child(_capa)
		_aro = Control.new()
		_aro.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_aro.position = Vector2(0, -138)
		_aro.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_aro.draw.connect(func():
			_aro.draw_circle(Vector2.ZERO, 34.0, Color(0, 0, 0, 0.45))
			_aro.draw_arc(Vector2.ZERO, 40.0, 0.0, TAU, 40, Color(0.95, 0.9, 0.84, 0.9), 4.0, true)
			_aro.draw_circle(Vector2.ZERO, 9.0, Color(0.95, 0.9, 0.84, 0.9)))
		_capa.add_child(_aro)
		_lab = Label.new()
		_lab.add_theme_font_size_override("font_size", 27)
		_lab.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		_lab.add_theme_constant_override("outline_size", 8)
		_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lab.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		_lab.offset_top = -92
		_lab.offset_bottom = -40
		_lab.text = "¡SUÉLTATE! Toca la pantalla muy deprisa" if DisplayServer.is_touchscreen_available() or ZarekJuego.movil() else "¡SUÉLTATE! Pulsa muy deprisa"
		_capa.add_child(_lab)
	if _capa:
		_capa.visible = si

func hacer(md: GwMadre, pl: AetherPlayerFP, libra := false, dentro := false) -> bool:
	var a := pl.camera
	var d := Vector3(a.global_position.x - md.global_position.x, 0, a.global_position.z - md.global_position.z)      # de ella a ti
	d = d.normalized() if d.length() > 0.05 else md.global_basis.z
	var n := "derriba" if not libra and vistas["derriba"] < vistas["atrapa"] and cabe(md, pl, d) else "atrapa"
	var corta: bool = vistas[n] > 0 and not libra
	if not libra:
		vistas[n] += 1
	_toques = 0
	_forcejea = libra
	var lucha := 0.0          # 0-1
	var t_lucha := 0.0
	var usados := 0
	if dentro:
		if _negro == null:
			_negro = Environment.new()
			_negro.background_mode = Environment.BG_COLOR
			_negro.background_color = Color.BLACK
			_negro.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			_negro.ambient_light_color = Color.BLACK
			_negro.tonemap_mode = Environment.TONE_MAPPER_AGX
		cam.environment = _negro
		cam.cull_mask = SOLO_ELLA
		for mi in md.model.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).layers |= SOLO_ELLA
			(mi as MeshInstance3D).ignore_occlusion_culling = true      # el oclusor del armario la tapaba
	else:
		cam.environment = null
		cam.cull_mask = 0xFFFFF & ~(1 << 19)
	en_marcha = true
	var m := md.model
	var de := md.global_position
	var suelo := pl.global_position.y
	var a_ := Vector3(a.global_position.x, suelo, a.global_position.z) - d * (0.62 if n == "atrapa" else 0.66)
	var giro := atan2(d.x, d.z)
	var c0 := a.global_transform
	var f0 := a.get_camera_projection().get_fov()
	f0 = rad_to_deg(2.0 * atan(1.0 / a.get_camera_projection().y.y))
	m.position = Vector3.ZERO
	m.rotation = Vector3.ZERO
	m.haz(n, 0.1)
	m.gesto("gruñe" if n == "atrapa" else "grito", 14)
	cam.global_transform = c0
	cam.fov = f0
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.make_current()
	m.brillo_pelo(0.12)
	luz.visible = true
	luz2.visible = true
	var w := 0.0
	var fin := (1.75 if corta else 2.95) if n == "atrapa" else (2.35 if corta else 3.95)
	var hecho := {}
	var esp := func(x: Vector3) -> Vector3:      # de su espacio al mundo
		return md.global_position + Basis(Vector3.UP, giro) * x
	while w < fin:
		await get_tree().process_frame
		if not is_inside_tree():
			return false
		var dt := get_process_delta_time()
		w += dt
		if libra and w > 1.2:
			# la tiene cogida: aquí se queda el tiempo mientras forcejea
			if t_lucha <= 0.0:
				_aviso(true)
				m.gesto("gruñe", 6)
			t_lucha += dt
			w = 1.2
			m.anim.speed_scale = 0.12 + 0.1 * absf(sin(t_lucha * 9.0))
			var falta: int = HACEN_FALTA[md.partida.dif if md.partida else 1]
			while usados < _toques:
				usados += 1
				lucha += 1.0 / falta
				if usados % 3 == 0:
					ZarekSonido.en(md, "impacto_tela", cam.global_position, -8.0, 8.0, randf_range(0.9, 1.3))
				if md.partida:
					md.partida.vibrar(35, 0.7)
			lucha = maxf(0.0, lucha - dt * 0.09)
			_aro.scale = _aro.scale.lerp(Vector2.ONE * (1.0 + 0.12 * sin(t_lucha * 16.0)), minf(1.0, dt * 14.0))
			if foto >= 0.0:
				pass
			elif lucha >= 1.0:
				_aviso(false)
				_forcejea = false
				m.anim.speed_scale = 1.0
				return true
			elif t_lucha > DA:
				# no ha podido: sigue hasta el final
				_aviso(false)
				_forcejea = false
				libra = false
				vistas[n] += 1
				m.anim.speed_scale = 1.0
		if foto >= 0.0:
			w = minf(w, foto)
		var k0 := smoothstep(0.0, 0.14, w)
		md.global_position = de.lerp(a_, k0)
		md.rotation.y = lerp_angle(md.rotation.y, giro, k0)
		var cara := (m.esqueleto.global_transform * m.esqueleto.get_bone_global_pose(m._hueso("mixamorig:Head"))) * Vector3(0, 0.07, 0.0)
		var c := Vector3.ZERO
		var arriba := Vector3.UP
		var fov := 62.0
		if n == "atrapa":
			var k := smoothstep(0.42, 1.5, w)
			c = Vector3(sin(w * 47.0) * 0.003, lerpf(1.55, 1.575, k), lerpf(0.62, 0.47, k) + sin(w * 41.0) * 0.003)
			if t_lucha > 0.0 and libra:
				# se la va apartando a empujones; ella vuelve
				c += Vector3(sin(t_lucha * 23.0) * 0.012, sin(t_lucha * 31.0) * 0.008, 0.12 * lucha + sin(t_lucha * 19.0) * 0.01)
			if w > 0.4 and not hecho.has("a"):
				hecho["a"] = true
				ZarekSonido.en(md, "impacto_tela", cara, 2.0, 12.0, 0.8)
				ZarekSonido.en(md, "aliento", cara, 4.0, 10.0, 0.6)
			if w > (0.95 if corta else 1.45) and not hecho.has("b"):
				hecho["b"] = true
				m.gesto("grito", 5)
				ZarekSonido.en(md, "madre_gime", cara, 8.0, 20.0, 1.35)
			luz.light_energy = 0.8
		else:
			var k := clampf((w - 0.10) / 0.42, 0.0, 1.0)
			var g := exp(-maxf(0.0, w - 0.52) * 7.0) if w > 0.52 else 0.0
			c = Vector3(0, lerpf(1.55, 0.12, k * k) + g * 0.05 * absf(sin(w * 38.0)), lerpf(0.66, 1.31, sin(k * PI / 2)))
			arriba = Vector3.UP.lerp(Basis(Vector3.UP, giro) * Vector3(0, 0.02, 1), k).normalized()
			var r := g * 0.05 + (0.004 if w > 0.7 else 0.0)
			cara += Vector3(sin(w * 41) * r, sin(w * 53) * r, sin(w * 47) * r)
			fov = 66.0
			if w > 0.5 and not hecho.has("a"):
				hecho["a"] = true
				ZarekSonido.en(md, "impacto_mueble", esp.call(c), 6.0, 20.0, 0.6)
				if md.partida:
					md.partida.vibrar(260, 1.0)
			if w > 1.0 and not hecho.has("b"):
				hecho["b"] = true
				m.gesto("sonrisa", 2.0)
				ZarekSonido.en(md, "aliento", cara, 4.0, 10.0, 0.6)
			if w > (1.5 if corta else 2.3) and not hecho.has("c"):
				hecho["c"] = true
				m.gesto("gruñe", 2.0)
				ZarekSonido.en(md, "madre_gime", cara, 6.0, 20.0, 0.75)
			luz.light_energy = 0.72
		var mira := Transform3D(Basis.IDENTITY, esp.call(c)).looking_at(cara, arriba)
		cam.global_transform = c0.interpolate_with(mira, k0)
		cam.fov = lerpf(f0, fov, k0)
		luz.global_position = cam.global_position + cam.global_basis * Vector3(0.13, 0.15, 0.05)
		luz2.global_position = cam.global_position + cam.global_basis * Vector3(-0.3, 0.02, 0.12)
		luz2.light_energy = luz.light_energy * 0.3
	return false

const SOLO_ELLA := 1 << 18
var _negro: Environment

## Devuelve la vista a Evan (con la pantalla ya en negro).
func acaba(pl: AetherPlayerFP) -> void:
	if not en_marcha:
		return
	en_marcha = false
	_forcejea = false
	_aviso(false)
	luz.visible = false
	luz2.visible = false
	pl.camera.make_current()
	(get_parent() as GwMadre).model.brillo_pelo()
