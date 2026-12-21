extends CharacterBody3D
class_name GwDamian
## Damian en GREYWOOD: el modelo de Zarek (damian.glb, con el hacha y sus animaciones) recorriendo las rutas de
## patrulla del plano (marcas «pat»: planta baja, sótano y fuera), con su farol al cinto. Ve a Evan (cono, distancia
## según la linterna y si va agachado, y un rayo que no atraviesa muros ni puertas), le oye correr y oye las puertas.
## Persigue corriendo, abre las puertas que encuentra (de una patada si persigue), busca donde le perdió y vuelve a
## su ruta. Si atrapa a Evan, fundido a negro y Evan despierta fuera, junto a su coche (no se pierde nada).
## En los escondites no le ve, salvo si le vio meterse.

enum S { DORMIDO, PATRULLA, INVESTIGA, PERSIGUE, VUELVE }

const ANDA := 1.55
const INVESTIGA_V := 2.3
const CORRE := 4.3
const VE_LEJOS := 15.0

var juego: Node
var estado := S.DORMIDO
var rutas := {}            # planta -> [Vector3]
var planta := "0"
var ruta: Array = []
var i_ruta := 0
var dir_ruta := 1
var objetivo := Vector3.ZERO
var visto := Vector3.ZERO
var t_estado := 0.0
var t_sin_ver := 0.0
var t_atasco := 0.0
var t_activo := 0.0
var t_paso := 0.0
var t_gruñido := 6.0
var t_cambio := 0.0
var le_ve := false
var vio_esconderse := false
var atrapadas := 0
var model: Node3D
var anim: AnimationPlayer
var _cur := ""
var farol: OmniLight3D
var musica: AudioStreamPlayer
var _musica_obj := -60.0
var _negro: ColorRect
var _rng := RandomNumberGenerator.new()

func construir(datos: Dictionary, j: Node) -> void:
	juego = j
	_rng.randomize()
	add_to_group("zarek_oyentes")
	collision_layer = 0
	collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.9
	cs.shape = cap
	cs.position.y = 0.95
	add_child(cs)
	for m in datos.get("marcas", []):
		if String(m.get("k", "")) != "pat" or not m.has("ruta"):
			continue
		var lv := String(m["lv"])
		var y := 0.0 if lv == "ext" else float(datos.get("niveles", {}).get(lv, {}).get("y", 0.0))
		var pts: Array = []
		for q in m["ruta"]:
			pts.append(Vector3(float(q[0]), y, float(q[1])))
		rutas[lv] = pts
	var ps: PackedScene = load("res://zarek/modelos/damian.glb")
	model = ps.instantiate()
	model.rotation.y = PI
	model.scale = Vector3.ONE * 1.08
	add_child(model)
	ZarekMateriales.arreglar(model, true)
	var found := model.find_children("*", "AnimationPlayer", true, false)
	if found.size() > 0:
		anim = found[0]
		for n in ["hacha_guardia", "hacha_caminar", "hacha_correr", "hacha_buscar"]:
			if anim.has_animation(n):
				anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	# el farol al cinto: su luz se ve venir por los pasillos y por debajo de las puertas
	farol = OmniLight3D.new()
	farol.light_color = Color(1.0, 0.62, 0.3)
	farol.light_energy = 1.6
	farol.omni_range = 6.5
	farol.omni_attenuation = 1.3
	farol.shadow_enabled = false
	farol.position = Vector3(-0.27, 1.0, 0.0)
	add_child(farol)
	musica = AudioStreamPlayer.new()
	musica.volume_db = -60.0
	add_child(musica)
	# el fundido cuando te atrapa
	var capa := CanvasLayer.new()
	capa.layer = 70
	add_child(capa)
	_negro = ColorRect.new()
	_negro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_negro.color = Color(0, 0, 0, 0)
	_negro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_negro)
	_dormir()
	# para fotos: GW_DAMIAN_EN="x,y,z,giro" (quieto, de guardia)
	var en := OS.get_environment("GW_DAMIAN_EN")
	if en != "":
		var v := en.split(",")
		global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
		rotation.y = float(v[3])
		visible = true
		estado = S.PATRULLA
		_animar("idle")
		set_physics_process(false)
		set_meta("foto", true)

func _dormir() -> void:
	estado = S.DORMIDO
	visible = false
	global_position = Vector3(0, -40, 0)
	set_physics_process(false)

## Aparece en la ruta de una planta, en el punto más lejos de Evan que no vea.
func aparecer(lv: String) -> void:
	if not rutas.has(lv):
		return
	planta = lv
	ruta = rutas[lv]
	var pj: Vector3 = juego.player.global_position
	var mejor := 0
	var md := -1.0
	for k in ruta.size():
		var d: float = (ruta[k] as Vector3).distance_to(pj)
		if d > md and not _ve_punto(ruta[k] + Vector3(0, 1.6, 0), pj + Vector3(0, 1.5, 0)):
			md = d
			mejor = k
	i_ruta = mejor
	global_position = ruta[mejor] + Vector3(0, 0.05, 0)
	visible = true
	set_physics_process(true)
	_poner(S.PATRULLA)

func _poner(e: S) -> void:
	estado = e
	t_estado = 0.0
	t_atasco = 0.0
	match e:
		S.PERSIGUE:
			_musica_obj = -6.0
			if not musica.playing:
				musica.stream = ZarekSonido.uno("persecucion")
				musica.play()
			ZarekSonido.en(self, "damian_rugido", global_position + Vector3(0, 1.7, 0), 2.0, 30.0)
		S.PATRULLA, S.VUELVE:
			_musica_obj = -60.0

## Lo llama greywood cada fotograma.
func tick(delta: float, dentro: bool, sala: String) -> void:
	if has_meta("foto"):
		return
	musica.volume_db = move_toward(musica.volume_db, _musica_obj, delta * (40.0 if _musica_obj > musica.volume_db else 8.0))
	if musica.volume_db <= -59.0 and musica.playing and _musica_obj < -50.0:
		musica.stop()
	if estado == S.DORMIDO:
		# despierta cuando Evan lleva un rato dentro de la casa
		if dentro:
			t_activo += delta
		if t_activo > 55.0:
			var lv := _planta_de(juego.player.global_position.y)
			aparecer(lv if rutas.has(lv) else "0")
		return
	# cambia de planta (sin que se le vea) si Evan lleva un rato en otra con ruta
	if estado in [S.PATRULLA, S.VUELVE]:
		var lvj := _planta_de(juego.player.global_position.y)
		if not dentro:
			lvj = "ext"
		if lvj != planta and rutas.has(lvj):
			t_cambio += delta
			if t_cambio > 40.0 and not _me_ve_evan():
				t_cambio = 0.0
				aparecer(lvj)
		else:
			t_cambio = 0.0

func _physics_process(delta: float) -> void:
	if estado == S.DORMIDO:
		return
	t_estado += delta
	var pl: AetherPlayerFP = juego.player
	var escondido: bool = juego.historia != null and not juego.historia.escondido.is_empty()
	le_ve = not escondido and _ve_a_evan()
	var pj := pl.global_position
	match estado:
		S.PATRULLA:
			if le_ve:
				visto = pj
				_poner(S.PERSIGUE)
			else:
				var p: Vector3 = ruta[i_ruta]
				if _ir(p, ANDA, delta):
					i_ruta += dir_ruta
					if i_ruta >= ruta.size() or i_ruta < 0:
						dir_ruta = -dir_ruta
						i_ruta = clampi(i_ruta + dir_ruta * 2, 0, ruta.size() - 1)
		S.INVESTIGA:
			if le_ve:
				visto = pj
				_poner(S.PERSIGUE)
			elif _ir(objetivo, INVESTIGA_V, delta) or t_estado > 14.0:
				_animar("buscar")
				velocity = Vector3(0, velocity.y, 0)
				if t_estado > 5.0 and _llego(objetivo):
					_poner(S.VUELVE)
				elif t_estado > 14.0:
					_poner(S.VUELVE)
		S.PERSIGUE:
			if le_ve:
				visto = pj
				t_sin_ver = 0.0
				vio_esconderse = false
			else:
				t_sin_ver += delta
				if escondido and pj.distance_to(global_position) < 9.0 and t_sin_ver < 0.6:
					vio_esconderse = true
			if escondido and vio_esconderse:
				# le vio meterse: va al escondite y le saca
				if _ir(juego.historia.escondido["pos"], CORRE, delta) or global_position.distance_to(juego.historia.escondido["pos"]) < 1.6:
					juego.historia.salir()
					_atrapar()
			elif not escondido and pj.distance_to(global_position) < 1.25 and absf(pj.y - global_position.y) < 1.2:
				_atrapar()
			elif t_sin_ver > 3.5:
				objetivo = visto
				_poner(S.INVESTIGA)
			else:
				_ir(visto, CORRE, delta)
		S.VUELVE:
			if le_ve:
				visto = pj
				_poner(S.PERSIGUE)
			else:
				var k := _punto_ruta_cercano()
				if _ir(ruta[k], ANDA, delta):
					i_ruta = k
					_poner(S.PATRULLA)
	# pasos y gruñidos
	var vh := Vector2(velocity.x, velocity.z).length()
	t_paso -= delta * vh
	if t_paso <= 0.0 and vh > 0.3:
		t_paso = 1.25
		ZarekSonido.en(self, "damian_paso", global_position + Vector3(0, 0.1, 0), -4.0 if estado == S.PERSIGUE else -9.0, 22.0, _rng.randf_range(0.9, 1.05))
	t_gruñido -= delta
	if t_gruñido <= 0.0:
		t_gruñido = _rng.randf_range(7.0, 15.0)
		ZarekSonido.en(self, ["damian_resp", "damian_gruñe", "damian_olfatea", "damian_risa"][_rng.randi() % 4], global_position + Vector3(0, 1.7, 0), -6.0, 18.0)
	farol.light_energy = 1.6 + sin(Time.get_ticks_msec() * 0.011) * 0.12

## Anda hacia p; true al llegar. Abre las puertas que tiene delante y, si se atasca, resbala o se rinde.
func _ir(p: Vector3, v: float, delta: float) -> bool:
	var d := p - global_position
	d.y = 0.0
	if d.length() < 0.45:
		velocity.x = 0.0
		velocity.z = 0.0
		_animar("idle")
		return true
	var dir := d.normalized()
	_abrir_puertas(dir)
	velocity.x = dir.x * v
	velocity.z = dir.z * v
	velocity.y = velocity.y - 18.0 * delta if not is_on_floor() else -0.5
	var antes := global_position
	move_and_slide()
	var movido := Vector2(global_position.x - antes.x, global_position.z - antes.z).length()
	if movido < v * delta * 0.25:
		t_atasco += delta
	else:
		t_atasco = maxf(0.0, t_atasco - delta)
	if t_atasco > 2.2:
		t_atasco = 0.0
		# atascado: vuelve a la ruta (o, si estaba en ella, al siguiente punto)
		if estado == S.PATRULLA:
			i_ruta = clampi(i_ruta + dir_ruta, 0, ruta.size() - 1)
		else:
			_poner(S.VUELVE)
	var yaw := atan2(dir.x, dir.z)
	rotation.y = lerp_angle(rotation.y, yaw + PI, minf(1.0, delta * 8.0))
	_animar("run" if v >= CORRE else "walk", 1.0 if v >= CORRE else v / ANDA * 0.9)
	return false

func _llego(p: Vector3) -> bool:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() < 0.6

func _abrir_puertas(dir: Vector3) -> void:
	if juego.puertas == null:
		return
	for dd in juego.puertas.puertas:
		if dd["abierta"] or String(dd["k"]) == "secreta":
			continue
		var c: Vector3 = juego.puertas.centro(dd)
		if absf(c.y - (global_position.y + 1.1)) > 1.2:
			continue
		var v := c - global_position
		v.y = 0.0
		if v.length() < 1.35 and v.normalized().dot(dir) > 0.3:
			dd["libre"] = true
			juego.puertas.abrir(dd, true, global_position)
			if estado == S.PERSIGUE:
				ZarekSonido.en(self, "portazo", c, 0.0, 26.0)

func _punto_ruta_cercano() -> int:
	var k := 0
	var md := 1e9
	for i in ruta.size():
		var d: float = (ruta[i] as Vector3).distance_to(global_position)
		if d < md:
			md = d
			k = i
	return k

func _animar(n: String, vel := 1.0) -> void:
	if anim == null:
		return
	var real := String(ZarekElena.ANIM_DAMIAN.get(n, n))
	if not anim.has_animation(real):
		return
	anim.speed_scale = vel
	if _cur != n:
		_cur = n
		anim.play(real, 0.25)

func _ojos() -> Vector3:
	return global_position + Vector3(0, 1.75, 0)

func _ve_punto(desde: Vector3, hasta: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(desde, hasta, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r.is_empty()

func _ve_a_evan() -> bool:
	var pl: AetherPlayerFP = juego.player
	var ojo_e := pl.camera.global_position
	var v := ojo_e - _ojos()
	var dist := v.length()
	if dist < 2.2:
		return _ve_punto(_ojos(), ojo_e)
	var alcance := VE_LEJOS * (1.3 if juego.flash.visible else 0.85) * (0.6 if pl.crouching else 1.0)
	if dist > alcance:
		return false
	# el cuerpo mira a su −Z (rotation.y = rumbo + PI)
	var frente := Vector3(sin(rotation.y + PI), 0, cos(rotation.y + PI))
	var vh := Vector3(v.x, 0, v.z).normalized()
	if frente.dot(vh) < 0.34:
		return false
	return _ve_punto(_ojos(), ojo_e)

func _me_ve_evan() -> bool:
	var cam: Camera3D = juego.player.camera
	var v := (global_position + Vector3(0, 1.2, 0)) - cam.global_position
	if v.length() > 30.0:
		return false
	if (-cam.global_transform.basis.z).dot(v.normalized()) < 0.5:
		return false
	return _ve_punto(cam.global_position, global_position + Vector3(0, 1.2, 0))

## Un ruido: Evan corriendo cerca, una puerta, algo que cae.
## Lo que suena al caer, romperse o chocar (ZarekObjetoFisico y botellas llaman a todo el grupo «zarek_oyentes»).
func oir_ruido(p: Vector3, fuerza: float) -> void:
	oir(p, fuerza)

func oir(p: Vector3, fuerza: float) -> void:
	if estado in [S.DORMIDO, S.PERSIGUE]:
		return
	if absf(p.y - global_position.y) > 3.0:
		return
	if p.distance_to(global_position) < fuerza:
		objetivo = p
		_poner(S.INVESTIGA)

func _atrapar() -> void:
	set_physics_process(false)
	atrapadas += 1
	ZarekSonido.en(self, "damian_hacha", global_position + Vector3(0, 1.5, 0), 4.0, 20.0)
	_animar("attack")
	var pl: AetherPlayerFP = juego.player
	pl.frozen = true
	var tw := create_tween()
	tw.tween_property(_negro, "color:a", 1.0, 0.35)
	tw.tween_interval(1.6)
	tw.tween_callback(func():
		pl.global_position = Vector3(2.0, 0.2, 49.0)
		pl.velocity = Vector3.ZERO
		pl.set_look(0.0, -0.02)
		_musica_obj = -60.0
		_dormir()
		t_activo = 25.0   # vuelve a rondar al rato
		juego.aviso("Un golpe. Oscuridad. Te despiertas fuera, junto al coche, con la cabeza a punto de estallar. Él te ha sacado de la casa a rastras… y te ha dejado vivo. Quiere que vuelvas."))
	tw.tween_property(_negro, "color:a", 0.0, 1.2)
	tw.tween_callback(func(): pl.frozen = false)

func _planta_de(y: float) -> String:
	if y < -5.0:
		return "-2"
	if y < -0.5:
		return "-1"
	if y < 4.0:
		return "0"
	if y < 7.6:
		return "1"
	return "2"
