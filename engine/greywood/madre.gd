extends Node3D
class_name GwMadre
## La madre: el cuerpo de Adela con Azmoreth dentro. Mientras Evan no recuerda a Inés no persigue: en sus zonas del plano
## (marcas «zona») a veces está ahí, al fondo, quieta, mirándolo, y se va en cuanto se la alumbra. Después caza.
## Mata de un toque, y siempre avisa, en este orden: la casa se calla (GwAmbiente.callar), las llamas se inclinan
## apartándose de ella y la linterna se vuelve amarilla y corta. Se la para con luz y con fuego:
## - no entra en una sala con la lámpara encendida: se queda en el borde, esperando, y al rato se va;
## - no se acerca a una llama (vela, chimenea, cerilla en la mano, algo ardiendo);
## - el flash y una botella de fuego la echan al momento;
## - escondido no te encuentra.
## La linterna no la para. A veces viene por el techo.

var juego: Node
var zonas: Array = []          # {lv, c: Vector3, r}
var model: Node3D
var anim: AnimationPlayer
var activa := false
var t := 0.0
var t_espera := 25.0
var t_mirada := 0.0
var apariciones := 0
var _rng := RandomNumberGenerator.new()

enum C { FUERA, AVISO, VIENE, ATACA, HUYE, QUIETA }
const LLEGA := 1.45
var partida: GwPartida
var suelta := false
var _oye := false          # está escuchando la nana
var final_ := false
var rabia := 0
var caza := C.FUERA
var t_caza := 0.0
var t_proxima := 40.0
var cazas := 0
var _t_borde := 0.0        # cuánto rato lleva esperando en el borde de la luz
var clavada := 0.0         # en el sello, el flash la deja quieta estos segundos
var _techo := 0.0          # 0 en el suelo, 1 andando por el techo
var _alto_techo := 3.0
var _sin_ver := 0.0
var _dado := false
var _camino: PackedVector2Array = []
var _cam_i := 0
var _t_cam := 0.0
var _planta := ""
var _humo: CPUParticles3D
var _t_paso := 0.0

func construir(datos: Dictionary, j: Node) -> void:
	juego = j
	_rng.randomize()
	for m in datos.get("marcas", []):
		if String(m.get("k", "")) != "zona" or not m.has("a"):
			continue
		var lv := String(m["lv"])
		var y := float(datos.get("niveles", {}).get(lv, {}).get("y", 0.0))
		var a: Array = m["a"]
		zonas.append({"lv": lv, "c": Vector3(float(a[0]), y, float(a[1])), "r": float(m.get("r", 2.6))})
	var ps: PackedScene = load("res://zarek/modelos/elena.glb")
	model = ps.instantiate()
	add_child(model)
	ZarekMateriales.arreglar(model, true)
	var found := model.find_children("*", "AnimationPlayer", true, false)
	if found.size() > 0:
		anim = found[0]
		if anim.has_animation("idle"):
			anim.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
	visible = false
	_humo_crear()
	# para fotos: GW_MADRE_EN="x,y,z,giro"
	var en := OS.get_environment("GW_MADRE_EN")
	if en != "":
		var v := en.split(",")
		global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
		rotation.y = float(v[3])
		visible = true
		if anim and anim.has_animation("idle"):
			anim.play("idle")
		set_meta("foto", true)

func _zona_de(p: Vector3) -> Dictionary:
	for z in zonas:
		var c: Vector3 = z["c"]
		if absf(p.y - c.y) < 2.0 and Vector2(p.x - c.x, p.z - c.z).length() < float(z["r"]) + 3.5:
			return z
	return {}

## Lo llama greywood cada fotograma.
func tick(delta: float, sala: String) -> void:
	if has_meta("foto"):
		return
	if suelta:
		_cazar(delta, sala)
		return
	var pl: AetherPlayerFP = juego.player
	if activa:
		t += delta
		# se va si la alumbras de frente un momento, o al rato
		var cam := pl.camera
		var v := (model.global_position + Vector3(0, 1.4, 0)) - cam.global_position
		var de_frente := (-cam.global_transform.basis.z).dot(v.normalized()) > 0.93
		if de_frente and juego.flash.visible:
			t_mirada += delta
		if t_mirada > 0.7 and not _oye or t > (6.5 if _oye else 4.5) or v.length() < 2.2:
			_irse(sala)
		else:
			# siempre mirándote
			var d := pl.global_position - global_position
			rotation.y = atan2(d.x, d.z)
		return
	t_espera -= delta
	if t_espera > 0.0:
		return
	var z := _zona_de(pl.global_position)
	if z.is_empty():
		t_espera = _rng.randf_range(8.0, 15.0)
		# fuera de sus zonas, a veces solo su respiración detrás
		if _rng.randf() < 0.25:
			var atras := pl.global_position + pl.camera.global_transform.basis.z * 1.6 + Vector3(0, 1.5, 0)
			ZarekSonido.en(self, "aliento", atras, -10.0, 6.0, 0.85)
		return
	if _aparecer(z, sala):
		t_espera = _rng.randf_range(110.0, 180.0)
	else:
		t_espera = 6.0

## Busca un sitio a 4-9 m delante de Evan (en la dirección en que mira, con algo de lado), con suelo y sin muro en
## medio, y la pone ahí mirándole.
func _aparecer(z: Dictionary, sala: String) -> bool:
	var pl: AetherPlayerFP = juego.player
	var cam := pl.camera
	var sp := get_world_3d().direct_space_state
	var f := -cam.global_transform.basis.z
	f.y = 0.0
	f = f.normalized()
	for intento in 10:
		var ang := _rng.randf_range(-0.5, 0.5)
		var dist := _rng.randf_range(4.0, 9.0)
		var dir := f.rotated(Vector3.UP, ang)
		var p := pl.global_position + dir * dist
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, p + Vector3(0, 1.4, 0), 1)
		if not sp.intersect_ray(q).is_empty():
			continue
		var abajo := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -1.5, 0), 1)
		var r := sp.intersect_ray(abajo)
		if r.is_empty():
			continue
		global_position = r["position"]
		var d := pl.global_position - global_position
		rotation.y = atan2(d.x, d.z)
		visible = true
		activa = true
		t = 0.0
		t_mirada = 0.0
		apariciones += 1
		if anim and anim.has_animation("idle"):
			anim.play("idle")
		ZarekSonido.en(self, "madre_gime", global_position + Vector3(0, 1.5, 0), -4.0, 16.0, 0.85)
		if juego.get("evan") != null:
			juego.evan.asustar(1.0)
		if juego.interior and sala != "":
			juego.interior.parpadear(sala, 4.0)
		return true
	return false

func _irse(sala: String) -> void:
	activa = false
	ZarekSonido.en(self, "susto" if t_mirada > 0.7 else "aliento", global_position + Vector3(0, 1.5, 0), -6.0, 12.0)
	if juego.interior and sala != "":
		juego.interior.parpadear(sala, 0.6)
	var tw := create_tween()
	tw.tween_interval(0.12)
	tw.tween_callback(func(): visible = false)


# ================================================================================================== suelta
func soltar(t: float) -> void:
	suelta = true
	activa = false
	visible = false
	caza = C.FUERA
	t_proxima = t

func calmar(t: float) -> void:
	if not suelta:
		return
	_poner(C.FUERA)
	t_proxima = t

func final_empieza() -> void:
	suelta = true
	final_ = true
	rabia = 0
	_poner(C.FUERA)
	t_proxima = 3.0

func final_acaba() -> void:
	final_ = false
	rabia = 0
	calmar(50.0)

## La nana: aparece lejos del piano, quieta, escuchando. No ataca. Al rato ya no está, y tarda en volver.
var nanas := 0
func escuchar(_p: Vector3) -> void:
	nanas += 1
	calmar([150.0, 95.0, 55.0, 25.0][mini(nanas - 1, 3)])
	t_espera = 60.0
	var pl: AetherPlayerFP = juego.player
	await get_tree().create_timer(3.4).timeout
	if caza != C.FUERA or partida and partida.preso:
		return
	var era := suelta
	suelta = false
	pl.camera.force_update_transform()
	if not _aparecer({}, ""):
		suelta = era
		return
	_anim("idle", 0.5)
	_oye = true
	partida.consejo("nana_madre", "Está ahí, quieta. No escucha ella: escucha lo que lleva dentro. Le han cantado eso durante trescientos años.")
	await get_tree().create_timer(6.0).timeout
	suelta = era
	_oye = false
	activa = false
	visible = false
	ZarekSonido.en(self, "aliento", global_position + Vector3(0, 1.5, 0), -8.0, 12.0, 0.8)

func atacar_ya() -> void:
	if caza == C.FUERA:
		t_proxima = 0.0

## Clavada sobre el sello por la luz: grita, no puede salir del círculo. Hay que prenderle fuego antes de que se suelte.
func clavar(t: float) -> void:
	_techo = 0.0
	model.position.y = 0.0
	model.rotation.z = 0.0
	_poner(C.QUIETA)
	clavada = t
	_anim("attack", 0.5)
	_humo.emitting = true

func soltarse() -> void:
	clavada = 0.0
	_poner(C.FUERA)
	t_proxima = 1.5

func fogonazo() -> void:
	if not suelta:
		if activa:
			t_mirada = 1.0
		return
	if caza in [C.VIENE, C.ATACA]:
		ZarekSonido.en(self, "grito", global_position + Vector3(0, 1.5, 0), 2.0, 30.0, 0.9)
		_poner(C.HUYE)

## Lo cerca que está de Evan (0-1), para los avisos: la linterna, las llamas, la foto.
func cerca() -> float:
	if not suelta:
		return 0.7 if activa else 0.0
	match caza:
		C.AVISO:
			return clampf(t_caza / 3.0, 0.0, 1.0) * 0.6
		C.VIENE, C.ATACA:
			return clampf(1.15 - global_position.distance_to(juego.player.global_position) / 14.0, 0.45, 1.0)
	return 0.0

func _anim(n: String, vel := 1.0) -> void:
	if anim == null or not anim.has_animation(n):
		return
	if n in ["walk", "run", "idle"]:
		anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	anim.speed_scale = vel
	if anim.current_animation != n:
		anim.play(n, 0.2)

func _poner(e: C) -> void:
	caza = e
	t_caza = 0.0
	match e:
		C.FUERA:
			visible = false
			_humo.emitting = false
			_techo = 0.0
			model.position.y = 0.0
			model.rotation.z = 0.0
		C.VIENE:
			visible = true
			_humo.emitting = true
			_t_borde = 0.0
			_sin_ver = 0.0
			_camino = PackedVector2Array()
			_t_cam = 0.0
		C.ATACA:
			_dado = false
			if anim:
				anim.stop()
			_anim("attack", 1.5)
			ZarekSonido.en(self, "madre_gime", global_position + Vector3(0, 1.5, 0), 4.0, 20.0, 1.3)

func _cazar(delta: float, sala: String) -> void:
	var pl: AetherPlayerFP = juego.player
	if (juego.historia and juego.historia.panel.visible) or (partida and (partida.preso or partida.inventos and partida.inventos.viendo or partida.poseido.activo)):
		return
	t_caza += delta
	var dif: float = float(partida.d()["madre"]) if partida else 1.0
	# cada atadura que sigue entera la hace más fuerte
	var enteras: int = 5 - partida.ataduras() if partida else 2
	var pj := pl.global_position
	match caza:
		C.QUIETA:
			if clavada > 0.0:
				clavada -= delta
				var c := GwRitual.CENTRO
				global_position = global_position.lerp(Vector3(c.x, global_position.y, c.z), minf(1.0, delta * 2.0))
				if clavada <= 0.0:
					partida.ritual.se_suelta()
		C.FUERA:
			t_proxima -= delta
			if t_proxima > 0.0:
				return
			# nunca los dos a la vez encima
			if not final_ and juego.damian and juego.damian.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.REVISA]:
				t_proxima = 12.0
				return
			if not final_ and (sala.begins_with("Fuera") or not juego.historia.escondido.is_empty()):
				t_proxima = 6.0
				return
			# con la luz dada no sale: espera a que cruces a lo oscuro
			if not final_ and partida and partida.a_salvo_de_ella():
				t_proxima = 2.5
				return
			_poner(C.AVISO)
			if juego.ambiente and not final_:
				juego.ambiente.callar(9.0)
			if juego.evan:
				juego.evan.asustar(0.6)
			if partida:
				partida.vibrar(200, 0.5)
				partida.consejo("madre", "La casa se ha callado y la linterna amarillea. Es ella. Busca una sala con luz, una llama o un escondite. El flash también la echa. Que no te toque.")
		C.AVISO:
			if t_caza > (1.4 if final_ else 4.6):
				if _salir():
					cazas += 1
					_poner(C.VIENE)
					ZarekSonido.en(self, "madre_gime", global_position + Vector3(0, 1.5, 0), 0.0, 26.0, 0.7)
					_mide_techo()
				else:
					t_caza = 0.6
		C.VIENE:
			var v := pj - global_position
			v.y = 0.0
			var esc: bool = not juego.historia.escondido.is_empty()
			var ve := not esc and absf(pj.y - global_position.y) < 2.2 and _libre(global_position + Vector3(0, 1.4, 0), pl.camera.global_position)
			_sin_ver = 0.0 if ve else _sin_ver + delta
			if not final_ and (_sin_ver > (4.0 if esc else 7.0) or t_caza > 45.0 or sala.begins_with("Fuera")):
				_se_va(dif, enteras)
				return
			# la luz y el fuego: se queda en el borde
			var salvo: bool = partida != null and (partida.a_salvo_de_ella() if not final_ else partida.llama_cerca(pj, 2.2))
			if salvo:
				if v.length() < 3.4:
					_t_borde += delta
					# de cara a ti, sin entrar
					rotation.y = lerp_angle(rotation.y, atan2(v.x, v.z), minf(1.0, delta * 6.0))
					_anim("idle")
					if v.length() < 2.6 and _libre(global_position + Vector3(0, 0.6, 0), global_position - v.normalized() * 0.7 + Vector3(0, 0.6, 0)):
						global_position -= v.normalized() * delta * 1.2
				else:
					_andar(pj, 1.7 * dif, delta)
					_anim("walk", 0.7)
				if not final_ and _t_borde > 11.0:
					_se_va(dif, enteras)
				return
			if v.length() < LLEGA and ve:
				_poner(C.ATACA)
				return
			var vel := (2.15 + 0.13 * enteras + 0.3 * rabia) * dif
			_andar(pj, vel, delta)
			_anim("run" if vel > 2.4 else "walk", clampf(vel / 2.9, 0.5, 1.4))
			_techo_tick(delta, v.length(), ve)
		C.ATACA:
			var h := atan2(pj.x - global_position.x, pj.z - global_position.z)
			_techo_tick(delta, 0.0, true)
			if t_caza < 0.4:
				rotation.y = lerp_angle(rotation.y, h, minf(1.0, delta * 8.0))
			elif not _dado:
				_dado = true
				if Vector2(pj.x - global_position.x, pj.z - global_position.z).length() < 1.75 and juego.historia.escondido.is_empty() and partida and not partida.llama_cerca(pj, 1.6):
					partida.la_toca()
					return
			elif t_caza > 1.1:
				_poner(C.HUYE)
		C.HUYE:
			# hacia atrás, deshaciéndose en humo
			var atras := (global_position - pj)
			atras.y = 0.0
			var q := global_position + atras.normalized() * delta * 3.2
			if _libre(global_position + Vector3(0, 0.6, 0), q + atras.normalized() * 0.4 + Vector3(0, 0.6, 0)):
				global_position = q
			_anim("idle")
			if t_caza > 0.55:
				_poner(C.FUERA)
				t_proxima = (_rng.randf_range(4.0, 6.5) - rabia * 0.8) / dif if final_ else _descanso(dif, enteras)
	if caza == C.VIENE:
		_t_paso -= delta
		if _t_paso <= 0.0:
			_t_paso = 3.4
			ZarekSonido.en(self, "aliento" if _techo < 0.5 else "gw_rascar", global_position + Vector3(0, 1.5 + _techo, 0), -2.0, 22.0, _rng.randf_range(0.6, 0.8))

func _descanso(dif: float, enteras: int) -> float:
	return _rng.randf_range(80.0, 130.0) * (1.15 - 0.09 * enteras) / dif

func _se_va(dif: float, enteras: int) -> void:
	_poner(C.FUERA)
	t_proxima = _descanso(dif, enteras)
	ZarekSonido.en(self, "aliento", global_position + Vector3(0, 1.5, 0), -4.0, 14.0, 0.8)

# ---- por el techo: solo si hay techo a su altura y línea recta hasta Evan sin dinteles; baja al acercarse
func _mide_techo() -> void:
	var o := global_position + Vector3(0, 1.2, 0)
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + Vector3(0, 3.2, 0), 1 | GwOido.CAPA))
	_alto_techo = 0.0 if r.is_empty() else float(r["position"].y) - global_position.y

## Las lámparas que cuelgan (sitio de cada una): por el techo no las atraviesa, baja antes de llegar.
var _lamparas: Array = []
func _hay_lampara() -> bool:
	if _lamparas.is_empty() and juego.interior:
		for par in juego.interior.piezas_nodos:
			var n: Node3D = par[0]
			var m := String(par[1].get("m", ""))
			if is_instance_valid(n) and (m.contains("handelier") or m.contains("luz_")):
				_lamparas.append(n.global_position)
		if _lamparas.is_empty():
			_lamparas.append(Vector3(0, -999, 0))
	var v: Vector3 = juego.player.global_position - global_position
	v.y = 0.0
	var dir := v.normalized()
	for l: Vector3 in _lamparas:
		if l.y < global_position.y + 1.2 or l.y > global_position.y + _alto_techo + 0.4:
			continue
		var w := Vector3(l.x - global_position.x, 0, l.z - global_position.z)
		var a := clampf(w.dot(dir), -0.6, 1.6)
		if (w - dir * a).length() < 0.95:
			return true
	return false

func _techo_tick(delta: float, lejos: float, ve: bool) -> void:
	var quiere := not final_ and cazas % 3 == 2 and _alto_techo > 2.5 and lejos > 3.6 and ve and not _hay_lampara() \
		and _libre(global_position + Vector3(0, 2.3, 0), juego.player.global_position + Vector3(0, 2.3, 0))
	var antes := _techo
	_techo = move_toward(_techo, 1.0 if quiere else 0.0, delta * 3.2)
	if antes >= 1.0 and _techo < 1.0:
		ZarekSonido.en(self, "impacto_tela", global_position + Vector3(0, 1.0, 0), 4.0, 24.0, 0.6)
		partida.vibrar(120, 0.8)
	if _techo > 0.0 or antes > 0.0:
		var k := _techo * _techo * (3.0 - 2.0 * _techo)
		model.position.y = _alto_techo * k
		model.rotation.z = PI * k

## Sale en un sitio con suelo a 7-13 m por donde se pueda llegar andando; en el sello, al otro lado.
func _salir() -> bool:
	var pj: Vector3 = juego.player.global_position
	_planta = juego.damian._planta_de(pj.y) if juego.damian else "0"
	var cam: GwCamino = juego.damian.camino if juego.damian else null
	if final_:
		var c := GwRitual.CENTRO
		var d := Vector3(c.x - pj.x, 0, c.z - pj.z)
		d = d.normalized() if d.length() > 0.5 else Vector3.FORWARD
		for giro in [0.0, 0.7, -0.7, 1.4, -1.4]:
			var p := c + d.rotated(Vector3.UP, giro) * 5.0
			if p.distance_to(pj) > 4.5:
				global_position = Vector3(p.x, c.y, p.z)
				rotation.y = atan2(pj.x - p.x, pj.z - p.z)
				return true
		return false
	var sp := get_world_3d().direct_space_state
	for intento in 24:
		var ang := _rng.randf() * TAU
		var p := pj + Vector3(cos(ang), 0, sin(ang)) * _rng.randf_range(6.5, 13.0)
		var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p - Vector3(0, 0.8, 0), 1))
		if r.is_empty() or absf(float(r["position"].y) - pj.y) > 0.3:
			continue
		p = r["position"]
		if cam and cam.hay:
			var ru := cam.ruta(_planta, p, pj)
			if ru.size() < 2 or ru[0].distance_to(Vector2(p.x, p.z)) > 0.8 or ru[ru.size() - 1].distance_to(Vector2(pj.x, pj.z)) > 1.2:
				continue
			var largo := 0.0
			for i in range(1, ru.size()):
				largo += ru[i].distance_to(ru[i - 1])
			if largo > 26.0:
				continue
		global_position = p
		rotation.y = atan2(pj.x - p.x, pj.z - p.z)
		return true
	return false

func _libre(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()

func _andar(p: Vector3, v: float, delta: float) -> void:
	var cam: GwCamino = juego.damian.camino if juego.damian else null
	var aqui := Vector2(global_position.x, global_position.z)
	_t_cam -= delta
	if _t_cam <= 0.0:
		_t_cam = 0.4
		_camino = cam.ruta(_planta, global_position, p) if cam and cam.hay else PackedVector2Array([aqui, Vector2(p.x, p.z)])
		if _camino.size() < 2:
			_camino = PackedVector2Array([aqui, Vector2(p.x, p.z)]) if _libre(global_position + Vector3(0, 0.7, 0), p + Vector3(0, 0.7, 0)) else PackedVector2Array()
		_cam_i = 1
	if _camino.size() < 2:
		return
	while _cam_i < _camino.size() - 1 and aqui.distance_to(_camino[_cam_i]) < 0.25:
		_cam_i += 1
	var d := _camino[_cam_i] - aqui
	if d.length() < 0.03:
		return
	var dir := d.normalized()
	rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.y), minf(1.0, delta * 7.0))
	var q := aqui + dir * minf(v * delta, d.length())
	var y := cam.altura(_planta, q, global_position.y) if cam and cam.hay else global_position.y
	global_position = Vector3(q.x, move_toward(global_position.y, y, delta * 3.0), q.y)
	# las puertas se abren solas delante de ella
	if juego.puertas:
		for dd in juego.puertas.puertas:
			if dd["abierta"] or dd.get("sellada", false) or String(dd["k"]) == "secreta":
				continue
			if not (dd["cerrojo"] as Dictionary).is_empty() and not bool(dd.get("libre", false)):
				continue
			var c: Vector3 = juego.puertas.centro(dd)
			if absf(c.y - global_position.y - 1.1) < 1.2 and Vector2(c.x - q.x, c.z - q.y).length() < 1.3:
				if dd.has("bloqueo") and juego.get("bloqueos") != null:
					juego.bloqueos.porrazo(dd, 99)     # a ella un mueble no la para
					continue
				juego.puertas.abrir(dd, true, global_position)

func _humo_crear() -> void:
	_humo = CPUParticles3D.new()
	_humo.amount = 26
	_humo.lifetime = 1.7
	_humo.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_humo.emission_box_extents = Vector3(0.22, 0.75, 0.18)
	_humo.position.y = 0.95
	_humo.direction = Vector3(0, 1, 0)
	_humo.spread = 40.0
	_humo.gravity = Vector3(0, 0.35, 0)
	_humo.initial_velocity_min = 0.1
	_humo.initial_velocity_max = 0.45
	_humo.scale_amount_min = 0.6
	_humo.scale_amount_max = 1.5
	_humo.local_coords = false
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.02, 0.02, 0.025, 0.0), Color(0.02, 0.02, 0.025, 0.5), Color(0.03, 0.03, 0.035, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	_humo.color_ramp = g
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	gt.width = 64
	gt.height = 64
	var gg := Gradient.new()
	gg.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.0)])
	gg.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	gt.gradient = gg
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.vertex_color_use_as_albedo = true
	mt.albedo_texture = gt
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mt.disable_fog = true
	var qm := QuadMesh.new()
	qm.size = Vector2(0.55, 0.55)
	qm.material = mt
	_humo.mesh = qm
	_humo.emitting = false
	add_child(_humo)
