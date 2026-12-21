extends Node3D
class_name GwBichos
## Animales que viven en la casa:
## - un GATO (el de Zarek, gato_real.glb, oscurecido): aparece sentado donde no mirabas, te observa, ronronea si
##   te acercas despacio y sale corriendo si te echas encima; luego desaparece y vuelve a salir en otro sitio.
## - MURCIÉLAGOS en la buhardilla: al entrar salen volando del techo, revolotean alrededor y se van.
## GW_SIN=bichos lo quita; GW_BICHO=gato|murcis lo fuerza a los 3 s.

const GATO := "res://zarek/fauna/gato_real.glb"
const MURCI := "res://zarek/animales/ave_bat_flying.glb"

var juego: Node
var gato: Node3D = null
var _anim: AnimationPlayer = null
var _anims := {}
var g_estado := "fuera"
var _t_gato := 45.0
var _t := 0.0
var _g_dir := Vector3.ZERO
var _ronroneo: AudioStreamPlayer3D = null
var visto := 0          # veces que el gato se ha dejado ver (para las pruebas)
var murcis: Array = []  # {nodo, c, r, fase, vel, alto}
var _t_murcis := 0.0
var _murcis_t := -1.0
var _rng := RandomNumberGenerator.new()
var _forzado := ""

func construir(j: Node) -> void:
	juego = j
	_rng.randomize()
	_forzado = OS.get_environment("GW_BICHO")
	if ResourceLoader.exists(GATO):
		gato = (load(GATO) as PackedScene).instantiate()
		add_child(gato)
		gato.visible = false
		# 0,62 m de largo, como en Zarek, y oscuro
		var ab := AABB()
		var pri := true
		for mi in gato.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			if g.mesh == null:
				continue
			ab = g.mesh.get_aabb() if pri else ab.merge(g.mesh.get_aabb())
			pri = false
			for i in g.mesh.get_surface_count():
				var m := g.get_active_material(i)
				if m is StandardMaterial3D:
					var m2 := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
					m2.albedo_color = m2.albedo_color * Color(0.32, 0.3, 0.3)
					g.set_surface_override_material(i, m2)
		var largo := maxf(ab.size.x, ab.size.z)
		if largo > 0.0:
			gato.scale = Vector3.ONE * (0.62 / largo)
		for ap in gato.find_children("*", "AnimationPlayer", true, false):
			_anim = ap
		if _anim:
			for nm in _anim.get_animation_list():
				for clave in ["Sit_idle_1", "Walk_F_IP", "Run_F_IP", "Idle_1", "Agression_loop"]:
					if clave in String(nm):
						_anims[clave] = nm
						_anim.get_animation(nm).loop_mode = Animation.LOOP_LINEAR
	print("GW bichos: gato %s (%d animaciones) · murciélagos %s" % [gato != null, _anims.size(), ResourceLoader.exists(MURCI)])

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.exclude = [juego.player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)

func _visible(p: Vector3, cam: Camera3D) -> bool:
	return cam.is_position_in_frustum(p) and _ray(cam.global_position, p).is_empty()

func _anim_play(clave: String, vel := 1.0) -> void:
	if _anim and _anims.has(clave) and _anim.current_animation != _anims[clave]:
		_anim.play(_anims[clave], 0.25)
	if _anim:
		_anim.speed_scale = vel

func tick(delta: float, dentro: bool, sala: String) -> void:
	_t += delta
	var cam: Camera3D = juego.player.camera
	if _forzado != "" and _t > 3.0:
		var f := _forzado
		_forzado = ""
		print("GW bicho forzado: %s %s" % [f, salir_gato(cam) if f == "gato" else murcis_salen(cam)])
	_gato_tick(delta, cam, dentro)
	_murcis_tick(delta, cam, sala)

# ------------------------------------------------------------------ gato
func salir_gato(cam: Camera3D) -> bool:
	if gato == null or g_estado != "fuera":
		return false
	var o: Vector3 = juego.player.global_position
	var f := -cam.global_transform.basis.z
	f.y = 0.0
	f = f.normalized()
	# detrás o a un lado, a 3,5-8 m, en suelo libre y fuera de la vista: cuando te gires, estará ahí mirándote
	for k in 40:
		var ang := _rng.randf_range(PI * 0.45, PI * 1.55)
		var d := f.rotated(Vector3.UP, ang) * _rng.randf_range(2.5, 9.0)
		var p := o + Vector3(d.x, 0.35, d.z)
		if not _ray(o + Vector3(0, 0.35, 0), p).is_empty():
			continue
		var h := _ray(p + Vector3(0, 0.5, 0), p - Vector3(0, 1.2, 0))
		if h.is_empty() or absf((h["position"] as Vector3).y - o.y) > 0.5:
			continue
		var pos: Vector3 = h["position"]
		if _visible(pos + Vector3(0, 0.2, 0), cam):
			continue
		gato.global_position = pos
		var hacia := o - pos
		gato.rotation.y = atan2(hacia.x, hacia.z)
		gato.visible = true
		g_estado = "sentado"
		_g_dir = Vector3.ZERO
		_anim_play("Sit_idle_1")
		_t_gato = _rng.randf_range(25.0, 40.0)
		return true
	return false

func _gato_tick(delta: float, cam: Camera3D, dentro: bool) -> void:
	if gato == null:
		return
	match g_estado:
		"fuera":
			if not dentro:
				return
			_t_gato -= delta
			if _t_gato <= 0.0:
				if not salir_gato(cam):
					_t_gato = 8.0
		"sentado":
			_t_gato -= delta
			var p := gato.global_position + Vector3(0, 0.2, 0)
			var d := p.distance_to(juego.player.global_position)
			var ve := _visible(p, cam)
			if ve and gato.get_meta("visto", false) == false:
				gato.set_meta("visto", true)
				visto += 1
			# siempre te mira
			var hacia: Vector3 = juego.player.global_position - gato.global_position
			gato.rotation.y = lerp_angle(gato.rotation.y, atan2(hacia.x, hacia.z), minf(1.0, delta * 2.0))
			if d < 3.2 and ve:
				if juego.player.running or d < 1.6:
					_huir()
				elif _ronroneo == null:
					_ronroneo = ZarekSonido.en(self, "ronroneo", p, -12.0, 4.0)
			if _t_gato <= 0.0 and not ve:
				_ocultar()
		"huye":
			_t_gato -= delta
			var paso := _g_dir * 3.4 * delta
			var a := gato.global_position + Vector3(0, 0.25, 0)
			if not _ray(a, a + _g_dir * 0.45).is_empty():
				_g_dir = _g_dir.rotated(Vector3.UP, PI * 0.5 * (1.0 if _rng.randf() < 0.5 else -1.0))
			else:
				gato.global_position += paso
				var h := _ray(gato.global_position + Vector3(0, 0.5, 0), gato.global_position - Vector3(0, 1.0, 0))
				if not h.is_empty():
					gato.global_position.y = (h["position"] as Vector3).y
				gato.rotation.y = atan2(_g_dir.x, _g_dir.z)
			if _t_gato <= 0.0 or (not _visible(gato.global_position + Vector3(0, 0.2, 0), cam) and _t_gato < 1.2):
				_ocultar()

func _huir() -> void:
	g_estado = "huye"
	_t_gato = 2.2
	var lejos: Vector3 = gato.global_position - juego.player.global_position
	lejos.y = 0.0
	_g_dir = lejos.normalized() if lejos.length() > 0.1 else Vector3.FORWARD
	_anim_play("Run_F_IP", 1.2)
	if _ronroneo and is_instance_valid(_ronroneo):
		_ronroneo.stop()
	_ronroneo = null
	ZarekSonido.en(self, "impacto_tela", gato.global_position, -14.0, 8.0, 1.6)
	if juego.get("terror"):
		juego.terror._susto(0.5)

func _ocultar() -> void:
	gato.visible = false
	gato.set_meta("visto", false)
	g_estado = "fuera"
	_t_gato = _rng.randf_range(60.0, 120.0)
	if _ronroneo and is_instance_valid(_ronroneo):
		_ronroneo.stop()
	_ronroneo = null

# ------------------------------------------------------------------ murciélagos de la buhardilla
func murcis_salen(cam: Camera3D) -> bool:
	if not murcis.is_empty() or not ResourceLoader.exists(MURCI):
		return false
	var o: Vector3 = juego.player.global_position
	var techo := _ray(o + Vector3(0, 1.0, 0), o + Vector3(0, 6.0, 0))
	var alto: float = ((techo["position"] as Vector3).y - 0.5) if not techo.is_empty() else o.y + 2.4
	var f := -cam.global_transform.basis.z
	f.y = 0.0
	f = f.normalized()
	var c := o + f * 2.5
	c.y = alto
	var ps := load(MURCI) as PackedScene
	for i in 6:
		var n: Node3D = ps.instantiate()
		add_child(n)
		n.scale = Vector3.ONE * (0.34 / 31.42)
		for ap in n.find_children("*", "AnimationPlayer", true, false):
			var a := ap as AnimationPlayer
			if a.has_animation("Flying"):
				a.get_animation("Flying").loop_mode = Animation.LOOP_LINEAR
				a.play("Flying")
				a.speed_scale = _rng.randf_range(1.6, 2.4)
		murcis.append({"nodo": n, "c": c, "r": _rng.randf_range(0.8, 2.2), "fase": _rng.randf() * TAU,
			"vel": _rng.randf_range(2.6, 4.0) * (1.0 if i % 2 == 0 else -1.0), "alto": alto - _rng.randf_range(0.0, 0.9)})
	_murcis_t = 0.0
	_t_murcis = 150.0
	ZarekSonido.en(self, "aleteo", c, 0.0, 14.0)
	if juego.get("terror"):
		juego.terror._susto(0.8)
	return true

func _murcis_tick(delta: float, cam: Camera3D, sala: String) -> void:
	if murcis.is_empty():
		_t_murcis -= delta
		if sala == "Buhardilla" and _t_murcis <= 0.0 and juego.flash.visible:
			if murcis_salen(cam):
				_t_murcis = 150.0
		return
	_murcis_t += delta
	var fuga := maxf(0.0, _murcis_t - 3.5)
	for m in murcis:
		m["fase"] = float(m["fase"]) + float(m["vel"]) * delta / maxf(0.5, float(m["r"]))
		var c: Vector3 = m["c"]
		var r: float = float(m["r"]) + fuga * 3.0
		var p := c + Vector3(cos(m["fase"]) * r, sin(float(m["fase"]) * 2.3) * 0.25 - fuga * 0.2, sin(m["fase"]) * r)
		p.y = float(m["alto"]) + sin(float(m["fase"]) * 2.3) * 0.25
		var n: Node3D = m["nodo"]
		var antes := n.global_position
		n.global_position = p
		var v := p - antes
		if v.length() > 0.001:
			n.rotation.y = atan2(v.x, v.z)
	if _murcis_t > 6.0:
		for m in murcis:
			(m["nodo"] as Node3D).queue_free()
		murcis.clear()
