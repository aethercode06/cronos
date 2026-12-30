extends Node3D
class_name GwAcoso
## EL MIEDO DE LAS MISIONES (el usuario: «que se sienta el terror en todas las misiones»). Hasta aquí, tener las manos en algo era lo más seguro
## del juego: nada pasaba mientras tanto. Ahora cada misión tiene lo suyo, y ninguna se repite. Todas parten de lo mismo: tienes las dos manos
## ocupadas, la vista puesta en ellas, y algo pasa detrás. MIRAR ATRÁS (gesto.gd) deja volverse sin soltarlo; lo que se hace, se para.
## Unas veces no hay nada; otras, sí; y en una, volverse es lo peor.
##
## ACTOS[misión] = [[paso, gesto de la cadena, avance 0-1, función]]: una vez por partida (`vistos`, se guarda).
## AL_ACABAR["misión_paso"] = función: al terminar ese paso, ya con las manos libres.
## Damian y la madre no aparecen de la nada delante de nadie: solo si están libres y no se les ve, y al acabar vuelven a lo suyo.

const F := GwRelato.F
const ACTOS := {
	"telefono": [[3, 3, 0.25, "timbrazo"]],
	"mapa": [[4, 0, 0.3, "gotea"]],
	"afila": [[3, 1, 0.15, "responde"]],
	"bisagras": [[3, 3, 0.12, "empujon"]],
	"desague": [[3, 2, 0.45, "dedos"]],
	"alarmas": [[-1, 0, 0.25, "tiemblan"]],
	"caja_nora": [[3, 0, 0.15, "contigo"]],
	"tronco": [[5, 0, 0.36, "sube_alguien"]],
	"compuerta": [[4, 3, 0.22, "flota"]],
	"reja": [[4, 1, 0.4, "ratas"]],
	"campanilla": [[3, 0, 0.35, "alli"], [3, 1, 0.28, "tira"], [3, 1, 0.66, "tira_otra"]],
	"cofre": [[4, 2, 0.0, "llaman"]],
	"ventana": [[2, 0, 0.3, "abajo"]],
	"capo": [[3, 3, 0.8, "claxon"]],
	"bujia": [[3, 1, 0.06, "se_acerca"]],
	"cables": [[3, 0, 0.0, "dos_sombras"]],
	"chimenea": [[4, 3, 0.42, "sopla_ella"]],
	"lampara": [[4, 1, 0.35, "respira_cerca"]],
	"bomba": [[4, 0, 0.1, "burbujas"]],
	"cose": [[3, 1, 0.12, "pomo"]],
	"antorcha": [[3, 1, 0.3, "reflejo"]],
	"estelas": [[4, 0, 0.35, "tu_nombre"]],
	"cuerdas": [[-1, 0, 0.08, "no_te_gires"]],
	"derrumbe": [[3, 0, 0.12, "techo"]],
}
const AL_ACABAR := {"telefono_4": "cuelga", "afila_3": "una_mas", "nora_3": "destapada", "tronco_5": "nadie", "radio_3": "debajo", "campanilla_3": "bajo_la_puerta",
	"montaplatos_3": "rie_abajo", "vapor_f": "en_la_nube", "lampara_4": "en_la_luz", "bomba_5": "costillas", "antorcha_3": "por_el_techo", "estelas_4": "evan"}

var ms: GwMisiones
var juego: Node3D
var partida: GwPartida
var re: GwRelato
var en_prueba := false
var vistos := {}
var _pend := {}                # lo que espera a que Evan esté donde tiene que estar: nombre → segundos que le quedan
var acto := ""                 # lo que está pasando ahora
var _tok := 0                  # cambia cuando se sueltan las manos
var _fuera := 0.0
var _tic := Callable()         # cada fotograma, mientras dure el acto
var _cosas: Array = []         # lo que hay que quitar al acabar
var _t := 0.0
var _t0 := 0.0
var _dm := {}                  # de dónde salió Damian
var _ma := {}                  # y ella
var _rng := RandomNumberGenerator.new()

func construir(m: GwMisiones) -> void:
	ms = m
	juego = m.juego
	partida = m.partida
	re = m.re
	_rng.randomize()

func estado() -> Dictionary:
	return {"v": vistos.duplicate()}
func aplicar(s: Dictionary) -> void:
	vistos = (s.get("v", {}) as Dictionary).duplicate()
	_pend.clear()
	_acaba()

# ================================================================================================== quién y cuándo
func tick(delta: float) -> void:
	_t += delta
	var ge: GwGesto = re.gesto
	if not _pend.is_empty():
		_pend_tick(delta)
	if not ge.abierto:
		_fuera += delta
		if _fuera > 0.3 and ms.haciendo != "":
			ms.haciendo = ""
			_tok += 1
			if not acto in SIGUEN:
				_acaba()
		if _tic.is_valid() and ms.haciendo == "":
			_tic.call(delta)
		return
	_fuera = 0.0
	if _tic.is_valid():
		_tic.call(delta)
	if partida.prueba and not en_prueba or acto != "" or not ACTOS.has(ms.haciendo):
		return
	if ge._t > 0.8 and ge.puede_atras():
		partida.consejo("atras", "MIRAR ATRÁS: déjalo pulsado y vuelve la cabeza sin soltar lo que haces.")
	for q in ACTOS[ms.haciendo]:
		var f: String = q[3]
		if vistos.has(f) or int(q[0]) >= 0 and int(q[0]) != ms.paso_ or int(q[1]) != ms.etapa or ge.k < float(q[2]) or ge._t < 0.7:
			continue
		if _persiguen() or not _toca(f):
			continue
		_empieza(f)
		return

## Los que no empiezan hasta que lo tiene delante.
const ESPERAN := {"en_la_nube": 180.0, "bajo_la_puerta": 26.0, "destapada": 40.0}
func _cuando(f: String) -> bool:
	var pj: Vector3 = juego.player.global_position
	match f:
		"en_la_nube":
			var p := _p_nube()
			return pj.y < -1.5 and pj.distance_to(p) < 8.5 and pj.distance_to(p) > 2.4 and _se_ve(p + Vector3(0, 1.3, 0), 0.8) and _ma_libre()
		"bajo_la_puerta":
			var d := _puerta_m()
			if d.is_empty() or d["abierta"] or re.fase >= F.INES:
				return false
			var q := _pie_puerta()
			return pj.distance_to(q) < 5.5 and _se_ve(q + Vector3(0.35, 0.12, 0), 0.74)
		"destapada":            # primero deja de mirarla; mientras no la ve, pasa; y cuando se vuelve…
			var c := _cara_nora()
			var ve := _se_ve(c, 0.55)
			if not _nora_ya:
				if not ve and pj.distance_to(c) > 2.6:
					_nora_ya = true
					ms.a._manta_nora(0.36)
					ms.a._abre_ojos()
				return false
			return pj.distance_to(c) < 11.0 and _se_ve(c, 0.86)
	return true
func _pend_tick(delta: float) -> void:
	for f: String in _pend.keys():
		_pend[f] = float(_pend[f]) - delta
		if float(_pend[f]) <= 0.0:
			_pend.erase(f)
			continue
		if f == "bajo_la_puerta" and fmod(float(_pend[f]), 3.0) < delta and float(_pend[f]) < 22.0:      # para que se vuelva a mirar
			ms.son("gw_rascar", _pie_puerta(), 4.0, 12.0, 0.75)
		if acto == "" and float(_pend[f]) < float(ESPERAN[f]) - (4.0 if f != "en_la_nube" else 0.5) and not re.ocupado() and not _persiguen() and not (partida.mision and partida.mision.en_cartel()) and _cuando(f):
			_pend.erase(f)
			_empieza(f)

## (misiones.gd) Un paso acabado.
func al_cumplir(id: String, i: int) -> void:
	if partida.prueba and not en_prueba:
		return
	for c in ["%s_%d" % [id, i]] + (["%s_f" % id] if ms.hecha(id) else []):
		var f := String(AL_ACABAR.get(c, ""))
		if f != "" and not vistos.has(f) and not _persiguen():
			if ESPERAN.has(f):
				_pend[f] = float(ESPERAN[f])
				continue
			_acaba()
			_empieza(f)

func _empieza(f: String) -> void:
	vistos[f] = 1
	acto = f
	_t0 = _t
	if partida.prueba or OS.get_environment("VER_ACOSO") != "":
		print("GW acoso: %s (%s %d·%d k %.2f)" % [f, ms.haciendo, ms.paso_, ms.etapa, re.gesto.k])
	call("_" + f)

## Los que siguen después de soltar las manos.
const SIGUEN := ["cuelga", "una_mas", "destapada", "nadie", "debajo", "bajo_la_puerta", "rie_abajo", "en_la_nube", "en_la_luz", "costillas", "por_el_techo", "evan", "claxon", "foto_prueba", "coge", "sopla_ella", "gotea", "tiemblan", "ratas", "flota", "timbrazo", "empujon", "dedos"]

func _toca(f: String) -> bool:
	match f:
		"tiemblan":           # en la segunda puerta, no en la primera
			return ms.paso_ >= 2 and range(2, (ms.lista["alarmas"]["pasos"] as Array).size()).filter(func(i): return ms.paso_hecho("alarmas", i)).size() == 1
		"empujon":
			return re._tomas != null and re._tomas.visible
		"no_te_gires":        # la última cuerda
			return ms.paso_ >= 2 and range(2, 5).filter(func(i): return ms.paso_hecho("cuerdas", i)).size() == 2
	return true

func _persiguen() -> bool:
	var dm: GwDamian = juego.damian
	if partida.preso or partida.matando or partida.fin != "" or not (partida.jugando or partida.prueba) or re.miedo.guion:
		return true
	if dm and dm.visible and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.REVISA]:
		return true
	var ma: GwMadre = juego.madre
	return ma != null and juego.partida.panico != null and partida.panico._cazando(ma)

## El acto se ha terminado (o se ha cortado): fuera lo que puso, y cada uno a lo suyo.
func _acaba() -> void:
	if acto != "" and (partida.prueba or OS.get_environment("VER_ACOSO") != ""):
		print("GW acoso:    fin de %s a los %.1f s (gesto %s, k %.2f)" % [acto, _t - _t0, "abierto" if re.gesto.abierto else "cerrado", re.gesto.k])
	acto = ""
	_tic = Callable()
	for n in _cosas:
		if is_instance_valid(n):
			(n as Node).queue_free()
	_cosas.clear()
	if re.gesto:
		re.gesto.mira_arriba = 0.0
		re.gesto.foco = Vector3.INF
	_vuelve_dm()
	_vuelve_ma()

# ================================================================================================== piezas
## Espera; false si mientras tanto ha soltado lo que tenía entre manos (o alguien le persigue).
func _d(s: float, manos := true) -> bool:
	var k := _tok
	var a := acto
	var u := 0.0
	while u < s:
		await get_tree().process_frame
		if not is_inside_tree():
			return false
		if get_tree().paused:
			continue
		u += get_process_delta_time()
		if a != acto or manos and k != _tok:
			return false
	return a == acto and (not manos or k == _tok)

func _susto(k: float) -> void:
	re.miedo._susto(k)
	if re.gesto.abierto:
		re.gesto.sacude(k * 1.3)
	else:
		juego.player.shake(k * 1.4)

func _calla(s: float) -> void:
	if juego.ambiente:
		juego.ambiente.callar(s)

func _dice(t: String) -> void:
	juego.aviso(t)

## Hacia la espalda de Evan, desde lo que está haciendo.
func _atras() -> Vector3:
	var pl: AetherPlayerFP = juego.player
	var v := pl.camera.global_basis.z
	if re.gesto.abierto and re.gesto._g.has("mira"):
		v = pl.global_position - (re.gesto._g["mira"] as Vector3)
	v.y = 0.0
	return v.normalized() if v.length() > 0.05 else Vector3.BACK
func _detras(d: float, lado := 0.0, alto := 0.0) -> Vector3:
	var v := _atras()
	return juego.player.global_position + v * d + v.cross(Vector3.UP) * lado + Vector3(0, alto, 0)

func _ojos() -> Transform3D:
	return re.gesto._cam.global_transform if re.gesto.abierto and re.gesto._cam else juego.player.camera.global_transform
func _se_ve(p: Vector3, cos_min := 0.62) -> bool:
	var t := _ojos()
	var v := p - t.origin
	return (-t.basis.z).dot(v.normalized()) > cos_min and _libre(t.origin, p)
func _libre(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.exclude = [juego.player.get_rid(), juego.damian.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _luz(p: Vector3, c: Color, e: float, r: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	l.shadow_enabled = false
	add_child(l)
	l.global_position = p
	_cosas.append(l)
	return l

## Un farol a lo lejos: el resplandor y su luz.
func _farol(p: Vector3, tam := 0.8) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.global_position = p
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.disable_fog = true
	m.albedo_texture = juego.interior._halo_tex()
	m.albedo_color = Color(1.0, 0.62, 0.28, 1.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.3)
	l.light_energy = 1.6
	l.omni_range = 5.0
	l.shadow_enabled = false
	n.add_child(l)
	n.set_meta("m", m)
	n.set_meta("l", l)
	_cosas.append(n)
	return n
func _apaga_farol(n: Node3D, dura := 0.4) -> void:
	var tw := create_tween().set_parallel()
	tw.tween_property(n.get_meta("m"), "albedo_color:a", 0.0, dura)
	tw.tween_property(n.get_meta("l"), "light_energy", 0.0, dura)

## Una lámina que se funde (una sombra, un reflejo, un nombre).
func _lamina(tex: String, tam: Vector2, t: Transform3D, suma := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = tam
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(tex)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if suma:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.disable_fog = true
	m.albedo_color.a = 0.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.ignore_occlusion_culling = true
	mi.set_meta("sin_luz", true)
	add_child(mi)
	mi.global_transform = t
	return mi

## Tierra, hollín o polvo que cae.
func _cae(p: Vector3, c: Color, ancho := 0.35, n := 60) -> void:
	var h := CPUParticles3D.new()
	h.amount = n
	h.lifetime = 1.3
	h.one_shot = true
	h.explosiveness = 0.7
	h.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	h.emission_box_extents = Vector3(ancho, 0.03, ancho)
	h.direction = Vector3.DOWN
	h.spread = 14.0
	h.gravity = Vector3(0, -4.0, 0)
	h.initial_velocity_min = 0.2
	h.initial_velocity_max = 0.9
	h.scale_amount_min = 0.5
	h.scale_amount_max = 1.8
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.012)
	q.material = GwFuego.mota(juego, p, c)
	h.mesh = q
	add_child(h)
	h.global_position = p
	h.emitting = true
	get_tree().create_timer(2.6, false).timeout.connect(h.queue_free)

# ---- Damian, de verdad: se le lleva a un sitio sin que se le vea, y luego vuelve a donde estaba
func _dm_libre() -> bool:
	var dm: GwDamian = juego.damian
	return dm != null and dm.vive and not dm.escena and dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] and dm._esc.is_empty() and not _se_ve(dm.global_position + Vector3(0, 1.2, 0), 0.5) \
		and dm.global_position.distance_to(juego.player.global_position) > 5.0
func _toma_dm(p: Vector3, hacia: Vector3) -> void:
	var dm: GwDamian = juego.damian
	if OS.get_environment("VER_ACOSO") != "":
		print("GW acoso:    él en %s, a %.1f m" % [p.snapped(Vector3.ONE * 0.1), p.distance_to(juego.player.global_position)])
	_dm = {"t": dm.global_transform, "v": dm.visible}
	dm.escena = true
	dm._abre = {}
	dm.velocity = Vector3.ZERO
	dm.visible = true
	dm.model.process_mode = Node.PROCESS_MODE_INHERIT
	dm.global_position = p
	var w := hacia - p
	dm.rotation.y = atan2(w.x, w.z) + PI
	dm.model.otra_vez("quieto", 0.0)
	dm.model.mira.mira(hacia)
	_foco(p)
func _vuelve_dm() -> void:
	if _dm.is_empty():
		return
	var dm: GwDamian = juego.damian
	dm.global_transform = _dm["t"]
	_dm = {}
	dm.model.mira.deja()
	dm.escena = false
	dm._cur = ""
## Se queda donde está, y desde ahí sigue.
func _queda_dm(tregua: float) -> void:
	_dm = {}
	var dm: GwDamian = juego.damian
	dm.model.mira.deja()
	dm.escena = false
	dm._cur = ""
	dm.planta = dm.planta_p(dm.global_position)
	if dm.rutas.has(dm.planta):
		dm.ruta = dm.rutas[dm.planta]
	dm.tregua = maxf(dm.tregua, tregua)
	dm._poner(GwDamian.S.VUELVE)

# ---- y ella
func _ma_libre() -> bool:
	var ma: GwMadre = juego.madre
	return ma != null and ma.vive and not ma.mansa and not ma.final_ and ma.caza == GwMadre.C.VAGA and not ma.activa and ma._ret < 0.0 and ma._mo.is_empty() and not ma.has_meta("foto") \
		and not _se_ve(ma.global_position + Vector3(0, 1.3, 0), 0.5) and ma.global_position.distance_to(juego.player.global_position) > 4.0
func _toma_ma(p: Vector3, hacia: Vector3, pose := "quieta") -> void:
	var ma: GwMadre = juego.madre
	if OS.get_environment("VER_ACOSO") != "":
		print("GW acoso:    ella en %s, a %.1f m" % [p.snapped(Vector3.ONE * 0.1), p.distance_to(juego.player.global_position)])
	_ma = {"t": ma.global_transform, "pl": ma._planta}
	ma._corta_retro()
	ma.set_meta("foto", true)
	ma.activa = true
	ma.visible = true
	ma._endereza()
	ma.model.process_mode = Node.PROCESS_MODE_INHERIT
	_mueve_ma(p, hacia)
	ma.model.haz(pose, 0.0)
## Al mirar atrás, la cabeza va hacia lo que hay ahí, no a media vuelta exacta (y no lo veía).
func _foco(p: Vector3) -> void:
	if re.gesto.abierto and (p - juego.player.global_position).normalized().dot(_atras()) > 0.2:
		re.gesto.foco = p + Vector3(0, 1.35, 0)
func _mueve_ma(p: Vector3, hacia: Vector3) -> void:
	var ma: GwMadre = juego.madre
	_foco(p)
	ma.global_position = p
	var w := hacia - p
	ma.rotation.y = atan2(w.x, w.z)
func _vuelve_ma() -> void:
	if _ma.is_empty():
		return
	var ma: GwMadre = juego.madre
	ma._corta_retro()
	if not partida.matando:
		ma.global_transform = _ma["t"]
		ma._planta = _ma["pl"]
	_ma = {}
	ma.remove_meta("foto")
	ma._poner(GwMadre.C.VAGA)
	ma.model.haz("quieta", 0.0)
	ma.t_proxima = maxf(ma.t_proxima, 50.0)
	ma._t_cita = maxf(ma._t_cita, 60.0)
## Se va sin dejar de mirar: dos pasos atrás y algo tira de ella hacia lo oscuro.
func _se_retira() -> void:
	var ma: GwMadre = juego.madre
	ma.model.mira.deja() if ma.model.get("mira") else null
	ma._retrocede(func():
		if acto != "":
			_acaba()
		else:
			_vuelve_ma())

## Un sitio donde quepa de pie, a la vista en línea recta desde Evan, hacia esa dirección (de más lejos a más cerca).
func _sitio(dir: Vector3, lejos: float, cerca: float, giros := [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05]) -> Vector3:
	var ma: GwMadre = juego.madre
	var pj: Vector3 = juego.player.global_position
	var mejor := Vector3.INF
	var md := 0.0
	for g: float in giros:
		var u := dir.rotated(Vector3.UP, g)
		var d := lejos
		while d >= cerca:
			var p := pj + u * d
			if ma._pisa(p) and _libre(pj + Vector3(0, 0.45, 0), p + Vector3(0, 0.45, 0)) and _libre(pj + Vector3(0, 1.5, 0), p + Vector3(0, 1.5, 0)):
				if d - absf(g) * 1.2 > md:
					md = d - absf(g) * 1.2
					mejor = ma._ok
				break
			d -= 0.4
	return mejor

## Le ha dejado llegar: le coge. Con las reglas de siempre (la primera vez se puede soltar; con la quemadura ardiendo, no).
func _coge_ella() -> void:
	var ma: GwMadre = juego.madre
	acto = "coge"
	_tic = Callable()
	re.gesto.cerrar()
	_ma = {}
	ma.remove_meta("foto")
	var w: Vector3 = ma.global_position - juego.player.global_position
	juego.player.set_look(atan2(-w.x, -w.z), 0.0)
	ma._poner(GwMadre.C.ATACA)
	partida.la_toca()
	_acaba()

func _pasos(n: String, de: Vector3, a: Vector3, cuantos: int, cada: float, db: float, tono: float, manos := true, por_paso := Callable()) -> bool:
	for i in cuantos:
		var p := de.lerp(a, float(i) / maxi(1, cuantos - 1))
		ms.son(n, p, db, 32.0, tono)
		if por_paso.is_valid():
			por_paso.call(i)
		if not await _d(cada, manos):
			return false
	return true

# ================================================================================================== parte 1 y 2
## Un timbrazo, uno solo, con los cables en la mano.
func _timbrazo() -> void:
	var t := GwRelato.TELEFONO + Vector3(0, 0.95, 0)
	_calla(6.0)
	if not await _d(1.3, false):
		return
	var a: AudioStreamPlayer3D = ms.son("telefono", t, 12.0, 60.0)
	_susto(1.7)
	partida.vibrar(500, 1.0)
	get_tree().create_timer(1.3, false).timeout.connect(func():
		if is_instance_valid(a):
			a.queue_free())
	await _d(1.9, false)
	_dice("¡Ha sonado! Un timbrazo, y ha colgado. Alguien probaba si ya había línea.")
	juego.damian.oir(t, 16.0)
	await _d(3.0, false)
	_acaba()

## Colgado: y el que respiraba, baja.
func _cuelga() -> void:
	var arr := Vector3(2.35, 5.4, 8.2)
	if not await _d(3.6, false):
		return
	ms.son("gw_clac", GwRelato.TELEFONO + Vector3(0, 0.95, 0), 4.0, 10.0, 0.7)
	_dice("Ha colgado.")
	_calla(7.0)
	if not await _d(2.2, false):
		return
	partida.mision.urgente("¡ESCÓNDETE!", "Estaba al otro aparato. Baja a ver quién era", Vector3.INF, 16.0)
	if not await _pasos("damian_paso", arr, Vector3(-1.5, 4.5, 6.0), 7, 0.55, 8.0, 0.85, false, func(_i): partida.vibrar(40, 0.5)):
		return
	var dm: GwDamian = juego.damian
	if dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE]:
		dm.llamar(GwRelato.TELEFONO + Vector3(-1.0, 0, 0.4))
	_acaba()

## Agachado sobre el plano: cae una gota. Y otra. De arriba.
func _gotea() -> void:
	var o := GwMisA.MAPA_P
	var l := [[Vector2(0.06, -0.02), 0.05], [Vector2(-0.07, 0.05), 0.065], [Vector2(0.01, 0.01), 0.12]]
	for i in 3:
		ms.son("goteo", o, -2.0, 8.0, 0.7 - i * 0.06)
		var q := _lamina("res://greywood/misiones/gota_%d.png" % (i % 2), Vector2.ONE * float(l[i][1]), Transform3D(Basis(Vector3.RIGHT, -PI / 2), o + Vector3((l[i][0] as Vector2).x, 0.009 + i * 0.001, (l[i][0] as Vector2).y)))
		var m := q.material_override as StandardMaterial3D
		m.albedo_color = Color.WHITE
		m.roughness = 0.12
		q.scale = Vector3.ONE * 0.35
		create_tween().tween_property(q, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		re.gesto.sacude(0.35 + 0.2 * i)
		partida.vibrar(30 + 30 * i, 0.6)
		if i == 0:
			_dice("Ha caído algo en el plano. Está caliente.")
		if not await _d([2.6, 1.9, 1.6][i], false):
			return
	_calla(8.0)
	var arr := o + Vector3(0, 3.7, 0)
	ms.son("gw_crujido_casa", arr, 8.0, 20.0, 0.7)
	_susto(0.9)
	re.gesto.mira_arriba = 0.75
	if not await _d(1.8, false):
		return
	_dice("Gotea del piso de arriba. Y hay alguien de pie justo encima.")
	if not await _d(2.4, false):
		return
	await _pasos("damian_paso", arr, arr + Vector3(-1.0, 0, -5.0), 6, 0.8, 2.0, 0.75, false)
	_acaba()

## Evan pasa la hoja por la piedra, y en otra parte de la casa alguien pasa la suya. Cada vez más cerca.
func _responde() -> void:
	var st := {"s": 0.0, "cola": [], "quieto": 0.0, "solo": 0, "n": 0}
	_tic = func(delta: float):
		var ge: GwGesto = re.gesto
		if not ge.abierto:
			return
		var p := clampf((float(ms.etapa) - 1.0 + ge.k) / 2.0, 0.0, 1.0)
		var x: float = ge._ma.x
		if absf(x) > 0.045 and signf(x) != float(st["s"]) and ge.atr < 0.1:
			st["s"] = signf(x)
			(st["cola"] as Array).append(0.46)
			st["quieto"] = 0.0
			st["solo"] = 0
		st["quieto"] = float(st["quieto"]) + delta
		if float(st["quieto"]) > 1.5 and int(st["solo"]) == 0 and int(st["n"]) > 2:      # Evan para; el otro da una más
			st["solo"] = 1
			(st["cola"] as Array).append(0.0)
			if not vistos.has("responde2"):
				vistos["responde2"] = 1
				ms.luego(0.9, func(): _dice("He parado. Y alguien, en otra parte, ha dado una pasada más."))
		var c: Array = st["cola"]
		for i in range(c.size() - 1, -1, -1):
			c[i] = float(c[i]) - delta
			if float(c[i]) <= 0.0:
				c.remove_at(i)
				if ge.vuelto():
					continue
				st["n"] = int(st["n"]) + 1
				ms.son("gw_rascar", _detras(lerpf(10.0, 2.4, p), 1.4 * (1.0 - p), 1.0), lerpf(-6.0, 1.0, p), 30.0, 0.62)

func _una_mas() -> void:
	if not vistos.has("responde"):
		_acaba()
		return
	if not await _d(3.0, false):
		return
	ms.son("gw_rascar", _detras(1.9, 0.3, 1.1), 5.0, 20.0, 0.55)
	_susto(1.3)
	if not await _d(1.7, false):
		return
	_dice("Yo ya había terminado.")
	_acaba()

## La puerta del taller va y viene. Dentro, cada vez que se abre, Tomás está un poco más vuelto. Y a la quinta, la empujan.
func _empujon() -> void:
	var d: Dictionary = juego.puertas.por_id(GwRelato.P_TALLER)
	var c: Vector3 = juego.puertas.centro(d)
	var g := re._tomas.global_position
	var de := re._tomas.rotation.y
	var a := atan2(c.x - g.x, c.z - g.z)
	var st := {"ya": false}
	_tic = func(_delta: float):
		var ge: GwGesto = re.gesto
		if not ge.abierto and _fuera > 0.3 and not st["ya"]:
			_acaba()
			return
		if not ge.abierto or ms.etapa != 3:
			return
		re.mira_tomas = lerp_angle(de, a, smoothstep(0.12, 0.6, ge.k))
		if ge.k > 0.62 and ge._vv > 0.35 and not st["ya"]:
			st["ya"] = true
			_empuja(c)

func _empuja(c: Vector3) -> void:
	var ge: GwGesto = re.gesto
	ge.traba = 2.6
	ms.son("golpe_madera", c, 12.0, 40.0, 0.62)
	ms.son("portazo", c, 4.0, 40.0, 0.8)
	var de := ge._vv
	var pos: Callable = ge._g["pos"]
	var tw := create_tween()
	tw.tween_method(func(x: float):
		ge._vv = x
		if ge.abierto:
			pos.call(x), de, -1.0, 0.13)
	_susto(1.9)
	partida.vibrar(420, 1.0)
	_calla(9.0)
	_tic = Callable()
	if not await _d(2.0, false):
		return
	_dice("La han empujado. Desde dentro.")
	if not await _d(4.4, false):
		return
	_dice("Ahí dentro solo está Tomás.")
	_acaba()

## Entre los barrotes de la rejilla, junto al alambre: dedos.
func _dedos() -> void:
	var c := GwMisA.DESAG
	var ge: GwGesto = re.gesto
	var h := _atras()
	var fo := MeshInstance3D.new()          # debajo de la rejilla, lo hondo (se veía el suelo)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.17
	cm.bottom_radius = 0.17
	cm.height = 0.002
	fo.mesh = cm
	var mn := StandardMaterial3D.new()
	mn.albedo_color = Color(0.004, 0.004, 0.004)
	mn.roughness = 1.0
	mn.metallic_specular = 0.0
	fo.material_override = mn
	fo.set_meta("sin_luz", true)
	add_child(fo)
	fo.global_position = c + Vector3(0, -0.009, 0)
	var n := GwManoElla.new(0.85)
	add_child(n)
	_cosas.append(n)
	var b := Basis(Vector3.UP, atan2(-h.x, -h.z) + 0.5)
	var o := c - h * 0.045 + h.cross(Vector3.UP) * 0.035
	n.global_transform = Transform3D(b, o + Vector3(0, -0.36, 0))
	n.cierra = 0.05
	n.tiembla = 1.0
	_calla(8.0)
	var tw := create_tween()
	tw.tween_property(n, "global_position:y", c.y - 0.018, 1.5).set_trans(Tween.TRANS_SINE)
	_tic = func(_delta: float):
		if is_instance_valid(n):
			for i in 4:
				n.uno[i] = 0.16 + 0.16 * sin(_t * 2.6 + i * 1.3)
	if not await _d(2.3, false):
		return
	ms.son("gw_rascar", c, -6.0, 8.0, 1.2)
	if not await _d(0.7, false):
		return
	# lo agarra y tira
	_tic = Callable()
	n.uno = [0.0, 0.0, 0.0, 0.0, 0.0]
	create_tween().tween_property(n, "cierra", 0.85, 0.12)
	ge.traba = 1.5
	ms.son("impacto_metal", c, 6.0, 24.0, 1.3)
	_susto(1.9)
	partida.vibrar(400, 1.0)
	create_tween().tween_method(func(x: float): ge._hecho = x, ge._hecho, ge._hecho * 0.35, 0.3)
	if not await _d(0.35, false):
		return
	create_tween().tween_property(n, "global_position:y", c.y - 0.5, 0.22)
	_dice("¡Dedos! ¡Ahí abajo hay dedos!")
	if not await _d(1.8, false):
		return
	for i in 4:
		ms.son("gw_arrastre", c + Vector3(-1.5 * i, -0.6, 1.0 * i), 2.0 - i * 4.0, 26.0, 0.8)
		if not await _d(0.6, false):
			return
	_dice("Se va por la tubería. Se la oye arrastrarse.")
	_acaba()

## Arriba, alguien muy pesado cruza la habitación. Las latas lo cuentan.
func _tiemblan() -> void:
	var i := ms.paso_ - 2
	if i < 0 or i >= ms.a._al.size() or ms.a._al[i]["nodo"] == null:
		_acaba()
		return
	var q: Dictionary = ms.a._al[i]
	var n: Node3D = q["nodo"]
	var u: Vector3 = q["u"]
	var c: Vector3 = q["p"]
	_calla(9.0)
	var mueve := func(k: float):
		var x0: Variant = ms.a._al[i]["nodo"] if i < ms.a._al.size() else null
		if is_instance_valid(x0):
			var tw := create_tween()
			for x in [0.05, -0.04, 0.03, -0.015, 0.0]:
				tw.tween_property(x0, "rotation:x", x * k, 0.07)
		ms.son("tintineo", c + Vector3(0, 0.8, 0), -20.0 + 7.0 * k, 9.0, 1.25)
		re.gesto.sacude(0.35 * k)
		partida.vibrar(45, 0.4 + 0.3 * k)
	if not await _pasos("damian_paso", Vector3(c.x, 0.9, c.z) - u * 4.6, Vector3(c.x, 0.9, c.z), 7, 0.78, 7.0, 0.72, false, func(j): mueve.call(0.5 + j * 0.11)):
		return
	_cae(_ojos().origin + Vector3(0, 0.75, 0) - _atras() * 0.35, Color(0.5, 0.47, 0.42), 0.3, 50)
	if not await _d(2.0, false):
		return
	_dice("Se ha parado. Justo encima de mí. Que no se mueva ni una lata.")
	if not await _d(3.6, false):
		return
	ms.son("damian_gruñe", Vector3(c.x, 1.8, c.z), 0.0, 20.0, 0.8)
	if not await _d(1.4, false):
		return
	await _pasos("damian_paso", Vector3(c.x, 0.9, c.z), Vector3(c.x, 0.9, c.z) + u * 4.0, 5, 0.78, 5.0, 0.72, false, func(j): mueve.call(0.8 - j * 0.15))
	_acaba()

# ================================================================================================== parte 3: el bosque
## Mientras cava, algo anda. Cuando para, se para. Si se vuelve, a lo lejos se apaga una luz.
func _contigo() -> void:
	var st := {"t": 0.6, "debe": 0, "visto": false, "rama": false}
	_calla(20.0)
	_tic = func(delta: float):
		var ge: GwGesto = re.gesto
		if not ge.abierto:
			return
		var p := clampf((ms.etapa + ge.k) / 2.6, 0.0, 1.0)
		st["t"] = float(st["t"]) - delta
		if ge.vuelto():
			if not st["visto"] and p > 0.25:
				st["visto"] = true
				_luz_lejos()
			return
		if ge.v > 0.22 and ge.atr < 0.1:
			st["debe"] = 1
			if float(st["t"]) <= 0.0:
				st["t"] = 0.62
				ms.son("paso_hierba", _detras(lerpf(10.0, 2.3, p), sin(_t * 0.7) * 1.2, 0.1), lerpf(0.0, 6.0, p), 26.0, 0.68)
		elif int(st["debe"]) > 0 and float(st["t"]) <= -0.15:
			st["debe"] = 0
			ms.son("paso_hierba", _detras(lerpf(10.0, 2.3, p), sin(_t * 0.7) * 1.2, 0.1), lerpf(2.0, 8.0, p), 26.0, 0.62)
			partida.vibrar(40, 0.5)
			if not vistos.has("contigo2") and p > 0.2:
				vistos["contigo2"] = 1
				ms.luego(0.8, func(): _dice("Cuando paro, para. Un paso más tarde que yo."))
		if ms.etapa >= 2 and ge.k > 0.35 and not st["rama"]:
			st["rama"] = true
			ms.son("gw_rama", _detras(1.3, 0.4, 0.2), 12.0, 30.0, 0.75)
			_susto(1.7)

func _luz_lejos() -> void:
	var t := _ojos()
	var f := -t.basis.z
	f.y = 0.0
	var p: Vector3 = juego.player.global_position + f.normalized() * 19.0 + Vector3(0, 1.25, 0)
	var n := _farol(p, 0.7)
	if not await _d(1.0):
		return
	_apaga_farol(n, 0.35)
	ms.son("gw_clic", p, 6.0, 40.0, 0.7)
	_susto(1.0)
	if not await _d(1.4):
		return
	_dice("Había una luz entre los árboles. La ha apagado al volverme.")

## La ha tapado y le ha cerrado los ojos. Se vuelve un momento… y la manta está en el suelo, y los ojos, abiertos.
var _nora_ya := false
func _cara_nora() -> Vector3:
	return re.nora_p + Basis(Vector3.UP, atan2(re.nora_d.x, re.nora_d.z)) * Vector3(0, 0.62, 0.02)
func _destapada() -> void:
	_calla(12.0)
	if not await _d(0.5, false):
		return
	ms.son("gw_ella_lejos", juego.player.camera.global_position, 0.0, 20.0)
	_susto(1.7)
	partida.vibrar(450, 1.0)
	if not await _d(1.4, false):
		return
	_dice("La manta. Se la he subido hasta el cuello.")
	if not await _d(3.6, false):
		return
	_dice("Y los ojos. Se los he cerrado. Se los he cerrado yo.")
	_acaba()

## A mitad del tronco, alguien más se sube.
func _sube_alguien() -> void:
	var st := {"t": 1.1, "n": 0}
	var ge: GwGesto = re.gesto
	ms.son("gw_rama", ge._cam.global_position + ge._cam.global_basis.z * 3.0 - Vector3(0, 1.3, 0), 10.0, 30.0, 0.6)
	ms.son("paso_madera", ge._cam.global_position + ge._cam.global_basis.z * 3.0 - Vector3(0, 1.3, 0), 10.0, 30.0, 0.55)
	if absf(ge.th) < 0.5:
		ge._vth += 0.35 * (1.0 if _rng.randf() < 0.5 else -1.0)
	_susto(1.4)
	partida.vibrar(260, 1.0)
	ms.luego(1.0, func(): _dice("Alguien se ha subido al tronco. Detrás de mí. No mires. Sigue."))
	_tic = func(delta: float):
		if not ge.abierto or ge.k > 0.9:
			return
		st["t"] = float(st["t"]) - delta
		if float(st["t"]) <= 0.0:
			st["t"] = 1.15
			st["n"] = int(st["n"]) + 1
			ms.son("paso_madera", ge._cam.global_position + ge._cam.global_basis.z * maxf(1.1, 2.8 - int(st["n"]) * 0.2) - Vector3(0, 1.35, 0), 6.0, 24.0, 0.58)
			partida.vibrar(60, 0.7)
			if absf(ge.th) < 0.4:
				ge._vth += (0.10 + 0.05 * partida.dif) * (1.0 if int(st["n"]) % 2 == 0 else -1.0)

func _nadie() -> void:
	if not vistos.has("sube_alguien"):
		_acaba()
		return
	if not await _d(1.6, false):
		return
	ms.son("gw_rama", GwMundo.PUENTE + Vector3(0, 0.3, 0), 4.0, 30.0, 0.7)
	if not await _d(2.2, false):
		return
	_dice("No hay nadie. Pero el tronco todavía se mueve.")
	_acaba()

## La respiración de la emisora trae otra cosa: el ruido de la mía. Está aquí debajo.
func _debajo() -> void:
	if not await _d(9.5, false):
		return
	var pl: AetherPlayerFP = juego.player
	if pl.global_position.distance_to(GwMundo.TORRE + Vector3(0, 5.0, 0)) > 4.0:
		_acaba()
		return
	_calla(16.0)
	ms.son("estatica", ms.a._ra["p"], -10.0, 8.0, 1.0)
	_dice("Por el altavoz se oye un chasquido. Es el de mi radio. La tiene al lado.")
	var o := GwMundo.TORRE + Vector3(3.3, 0.0, 3.1)
	var hay: bool = _dm_libre() and juego.damian.planta == "ext"
	if hay:
		_toma_dm(o, pl.camera.global_position)
	if not await _d(3.0, false):
		return
	if not await _pasos("paso_hierba", GwMundo.TORRE + Vector3(7.0, 0.1, 6.0), o, 5, 0.8, 9.0, 0.66, false, func(_i): partida.vibrar(40, 0.5)):
		return
	ms.son("damian_resp", o + Vector3(0, 1.6, 0), 8.0, 24.0, 0.8)
	_susto(1.2)
	_dice("Está abajo. Al pie del puesto. No te asomes.")
	if hay:
		var fa := _farol(o + Vector3(0.0, 0.95, 0.0) + (pl.global_position - o).normalized() * 0.35, 0.55)
		var u := 0.0
		while u < 9.0:
			if not await _d(0.2, false):
				return
			u += 0.2
			juego.damian.model.mira.mira(pl.camera.global_position)
			if pl.global_position.y < 3.0 or pl.global_position.distance_to(o) < 4.5:
				break
		_apaga_farol(fa, 0.3)
		_queda_dm(12.0)
		juego.damian._t_sordo = 10.0
	else:
		if not await _d(6.0, false):
			return
	if pl.global_position.y > 3.0:
		_dice("Se aleja. Despacio. Como si le diera igual.")
	_acaba()

## (mis_a.gd) Los tres toques no salen de la emisora: son en la pared.
func llaman_pared() -> void:
	if partida.prueba and not en_prueba or vistos.has("llaman_pared") or partida.lugares.vecinos == null:
		return
	vistos["llaman_pared"] = 1
	var ve: GwVecinos = partida.lugares.vecinos
	var p := ve._en(0.2, GwVecinos.S + 1.5, -2.8)
	for i in 3:
		ms.luego(i * 0.62, func():
			ms.son("golpe_madera", p, 13.0, 40.0, 0.7)
			partida.vibrar(130, 1.0)
			juego.player.shake(1.0)
			_cae(p + Vector3(0, 0.9, 0) + (juego.player.global_position - p).normalized() * 0.4, Color(0.5, 0.46, 0.4), 0.5, 24))
	_susto(1.6)

# ================================================================================================== parte 3: el agua
## Con el agua al cuello, algo largo sale a flote y le roza la cara.
func _flota() -> void:
	var ge: GwGesto = re.gesto
	var ag: MeshInstance3D = ms.a._co["ag"]
	var n: Node3D = re._pon("zarek/kit/bulto_envuelto", ag.global_position, 0.0, Vector3.ZERO, self)
	if n == null:
		_acaba()
		return
	_cosas.append(n)
	var tela := juego._pbr("lino", 0.35, Color(0.74, 0.71, 0.6), 0.5, 0.0) as StandardMaterial3D      # la sábana, empapada
	tela.uv1_world_triplanar = false
	tela.normal_scale = 1.6
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.ignore_occlusion_culling = true
		mi.set_surface_override_material(0, tela)
	var br := GwManoElla.new(0.74)         # un brazo se le ha soltado de la sábana y va rozándolo todo
	add_child(br)
	_cosas.append(br)
	br.cierra = 0.3
	var lz := OmniLight3D.new()
	lz.light_color = Color(0.8, 0.95, 0.9)
	lz.light_energy = 0.35
	lz.omni_range = 1.6
	add_child(lz)
	_cosas.append(lz)
	var ej: Transform3D = ge._cam.global_transform
	lz.global_position = ej.origin + Vector3(0, 0.05, 0)
	var x := Vector3(ej.basis.x.x, 0, ej.basis.x.z).normalized()
	var f := Vector3.UP.cross(x).normalized()
	if f.dot(-ej.basis.z) < 0.0:
		f = -f
	_calla(9.0)
	ms.son("chapoteo", ej.origin - x * 1.6, 4.0, 14.0, 0.55)
	var u := 0.0
	var toco := false
	while u < 1.0:
		if not await _d(0.016, false):
			return
		u += get_process_delta_time() / 6.4
		var s := u + 0.06 * sin(u * TAU)
		n.global_transform = Transform3D(Basis(Vector3.UP, 0.22 * sin(u * 4.0)) * Basis(Vector3(-f.x, 0, -f.z), -x, Vector3.UP).orthonormalized() * Basis(Vector3.UP, 0.25 * sin(_t * 1.1)), \
			Vector3(ej.origin.x, ag.global_position.y - 0.02 + 0.012 * sin(_t * 2.0), ej.origin.z) + x * lerpf(-2.6, 2.9, s) + f * 0.52)
		var by := (Vector3.DOWN - x * (0.35 + 0.12 * sin(_t * 1.7)) + f * 0.1).normalized()
		br.global_transform = Transform3D(Basis(x, by, x.cross(by)).orthonormalized(), n.global_position - f * 0.24 - x * 0.35 + Vector3(0, -0.16, 0) + by * 0.12)
		if not toco and s > 0.38:
			toco = true
			_susto(2.0)
			partida.vibrar(500, 1.0)
			ms.son("impacto_tela", ej.origin + f * 0.3, 6.0, 10.0, 0.6)
			ms.son("aliento", ej.origin, 0.0, 5.0, 1.3)
			_dice("¡Hay alguien en el agua! ¡Hay alguien en el agua conmigo!")
	if not await _d(1.2, false):
		return
	_dice("Está envuelto en una sábana. Se lo lleva la corriente.")
	_acaba()

## Por el hueco de la reja salen ratas. Todas a la vez, y todas hacia aquí.
func _ratas() -> void:
	var b: Basis = ms.a._re["b"]
	var o := GwMisA.REJA
	for i in 13:
		ms.son("gw_raton", o + b * Vector3(randf_range(-0.4, 0.4), 1.0, -1.5), 4.0, 14.0, randf_range(0.8, 1.2))
		var r: Node3D = juego.vida.rata_suelta() if juego.vida else null
		if r:
			add_child(r)
			_cosas.append(r)
			var cam: Vector3 = re.gesto._cam.global_position
			var ha := (cam - o).normalized()
			if i % 3 == 0:            # a la cara, de un salto, entre los hierros
				var lx := [-0.13, 0.12, -0.05][int(i / 3.0) % 3] as float
				var a := o + b * Vector3(lx, 0.75, -0.7)
				var z := cam - ha * 0.10 + b * Vector3(lx * 2.4, -0.16, 0.25)
				r.global_position = a
				r.look_at(z, Vector3.UP, true)
				r.rotate_object_local(Vector3.RIGHT, -0.5)
				create_tween().tween_method(func(x: float):
					if is_instance_valid(r):
						r.global_position = a.lerp(z, x) + Vector3(0, 0.75 * x * (1.0 - x), 0)
						r.rotate_object_local(Vector3.RIGHT, 0.03)
						r.visible = x < 0.99, 0.0, 1.0, 0.42)
			else:                     # las demás, por el suelo, entre los hierros y sus pies
				var lx2 := -0.42 + 0.11 * i
				var a2 := o + b * Vector3(lx2 * 0.7, 0.02, -2.2)
				var z2 := o + b * Vector3(lx2 * 1.6, 0.02, 2.4)
				r.global_position = a2
				r.look_at(z2, Vector3.UP, true)
				create_tween().tween_property(r, "global_position", z2, 1.0 + 0.05 * i)
		if i == 0:
			_susto(1.5)
			partida.vibrar(700, 0.9)
		re.gesto.sacude(0.6)
		if not await _d(0.13, false):
			return
	if not await _d(1.6, false):
		return
	_dice("Ratas. Salían de dentro. Todas corriendo hacia aquí.")
	_calla(10.0)
	if not await _d(4.2, false):
		return
	ms.son("impacto_mueble", o + b * Vector3(0, 0.5, -16.0), 14.0, 70.0, 0.42)
	partida.vibrar(200, 0.6)
	if not await _d(1.6, false):
		return
	_dice("Las ratas no huían de mí.")
	_acaba()

# ================================================================================================== parte 4: la casa de noche
func _puerta_m() -> Dictionary:
	return juego.puertas.por_id(GwMadre.PUERTA_M)

## Junto a su puerta. Unos pies descalzos cruzan el cuarto y se paran al otro lado.
func _alli() -> void:
	var c: Vector3 = juego.puertas.centro(_puerta_m())
	var y := c.y - 1.05
	_calla(14.0)
	if not await _pasos("paso_madera", Vector3(-10.5, y, 8.0), Vector3(c.x - 0.7, y, c.z), 8, 0.62, 2.0, 1.12):
		return
	ms.son("madre_gime", c + Vector3(-0.4, 0.2, 0), -10.0, 10.0, 0.7)
	partida.vibrar(80, 0.5)
	if not await _d(1.4):
		return
	_dice("Se ha parado detrás de la puerta. Me está oyendo respirar.")
	_acaba()

func _tira() -> void:
	await _tiron_cordon("¡Está tirando del cordón! QUIETO")
func _tira_otra() -> void:
	await _tiron_cordon("Otra vez. NO MUEVAS LA MANO")

## Tira del cordón con la campanilla en la mano de Evan: quieto, o suena.
func _tiron_cordon(txt: String) -> void:
	var ge: GwGesto = re.gesto
	var n: Node3D = ms.b._cp["n"]
	var c: Vector3 = ms.b._cp["c"]
	var antes: String = ge._lbl.text
	ge._lbl.text = txt
	ms.son("gw_cuerda", c, 2.0, 14.0, 0.7)
	_susto(1.0)
	partida.vibrar(200, 0.9)
	ge.traba = 1.2                       # tiempo de soltar el dedo
	var u := 0.0
	var falla := false
	while u < 3.6:
		if not await _d(0.05):
			n.rotation.z = 0.0
			return
		u += 0.05
		n.rotation.z = 0.05 * sin(_t * 21.0) * (1.0 - u / 4.2)
		if int(u * 3.0) != int((u - 0.05) * 3.0):
			partida.vibrar(24, 0.5)
		if u > 1.25 and ge.v > 0.13:
			falla = true
			break
	n.rotation.z = 0.0
	ge._lbl.text = antes
	if falla:
		_acaba()
		ge._llama("brusco")
		_susto(1.5)
		return
	if not await _d(0.9):
		return
	_dice("Ha soltado. Cree que ha sonado.")
	_acaba()

## Por debajo de la puerta, despacio: su mano. Tantea el suelo hasta donde llega.
func _pie_puerta() -> Vector3:
	var c: Vector3 = juego.puertas.centro(_puerta_m())
	return Vector3(c.x, 4.4, c.z)
func _bajo_la_puerta() -> void:
	var pie := _pie_puerta()
	var s := juego.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pie + Vector3(0.6, 1.0, 0), pie + Vector3(0.6, -1.0, 0), 1))
	if not s.is_empty():
		pie.y = float(s["position"].y)
	_calla(12.0)
	ms.son("gw_rascar", pie, 6.0, 12.0, 0.8)
	var n := GwManoElla.new(0.95)
	add_child(n)
	_cosas.append(n)
	# los dedos hacia el pasillo (+x), la palma hacia el suelo
	var by := Vector3(1, 0, 0)
	var bz := Vector3(0, -1, 0)
	n.global_basis = Basis(by.cross(bz), by, bz)
	n.global_position = pie + Vector3(-0.32, 0.017, 0.05)
	n.cierra = 0.0
	n.tiembla = 0.6
	var tw := create_tween()
	tw.tween_property(n, "global_position:x", pie.x + 0.27, 2.6).set_trans(Tween.TRANS_SINE)
	_tic = func(_delta: float):
		if is_instance_valid(n):
			for i in 4:
				n.uno[i] = maxf(0.0, 0.18 * sin(_t * 3.1 - i * 0.7))
	partida.vibrar(150, 0.6)
	if not await _d(1.4, false):
		return
	_susto(1.3)
	if not await _d(2.6, false):
		return
	# clava las uñas y se la lleva
	_tic = Callable()
	n.uno = [0.0, 0.0, 0.0, 0.0, 0.0]
	create_tween().tween_property(n, "cierra", 0.55, 0.3)
	ms.son("gw_rascar", pie, 8.0, 14.0, 0.6)
	create_tween().tween_property(n, "global_position:x", pie.x - 0.5, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if not await _d(1.1, false):
		return
	_dice("Buscaba mis pies.")
	_acaba()

func _rie_abajo() -> void:
	if not await _d(8.5, false):
		return
	var c: Vector3 = ms.b._mo["c"]
	_calla(8.0)
	ms.son("damian_risa", c - Vector3(0, 3.6, 0), 9.0, 26.0, 0.72)
	partida.vibrar(120, 0.5)
	_susto(0.9)
	if not await _d(3.2, false):
		return
	_dice("Al fondo del hueco, alguien se ríe. Era él. Jugaba conmigo.")
	_acaba()

## (mis_b.gd) La foto de prueba. Sale lo que Evan tiene a la espalda.
func foto_prueba() -> bool:
	if partida.prueba and not en_prueba or vistos.has("foto_prueba"):
		return false
	# para la foto basta con que no esté detrás de Evan de verdad: se le toma prestado un instante, esté donde esté
	var dm: GwDamian = juego.damian
	if not _dm_libre() and (not dm.vive or dm.escena or _persiguen() or dm.estado in [GwDamian.S.INVESTIGA, GwDamian.S.ACECHA] or dm.global_position.distance_to(juego.player.global_position) < 6.0):
		if OS.get_environment("VER_ACOSO") != "":
			print("GW acoso:    foto no: él ", juego.damian.estado, " en ", juego.damian.global_position)
		return false
	var p := _sitio(_atras(), 3.2, 1.1, [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05, 1.5, -1.5])
	if OS.get_environment("VER_ACOSO") != "":
		print("GW acoso:    foto en ", p)
	if p == Vector3.INF:
		return false
	_acaba()
	vistos["foto_prueba"] = 1
	acto = "foto_prueba"
	_t0 = _t
	_hace_foto(p)
	return true

## Un cuerpo como sale en una foto con flash: de frente, plano y claro, y todo lo demás a oscuras.
func _fogonazo(n: Node) -> Array:
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded, cull_disabled, fog_disabled;\nuniform sampler2D t : source_color, hint_default_white, filter_linear_mipmap;\nuniform float corte = 0.0;\nvoid fragment() {\n\tvec4 c = texture(t, UV);\n\tif (c.a < corte) discard;\n\tfloat f = abs(dot(normalize(NORMAL), normalize(VIEW)));\n\tALBEDO = c.rgb * vec3(0.95, 1.0, 1.02) * (0.12 + 0.95 * pow(f, 0.9)) * 6.5 / max(3.0, dot(VERTEX, VERTEX));\n}\n"
	var r := []
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			var tx: Texture2D = null
			var co := 0.0
			if m is BaseMaterial3D:
				tx = (m as BaseMaterial3D).albedo_texture
				if (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					co = 0.4
			elif m is ShaderMaterial:
				for k in ["t_color", "tex"]:
					var v: Variant = (m as ShaderMaterial).get_shader_parameter(k)
					if v is Texture2D:
						tx = v
						co = 0.4 if k == "tex" or String((m as ShaderMaterial).shader.code).contains("ALPHA = al") else 0.0
						break
			if tx == null:
				continue
			var f := ShaderMaterial.new()
			f.shader = sh
			f.set_shader_parameter("t", tx)
			f.set_shader_parameter("corte", co)
			r.append([mi, i, mi.get_surface_override_material(i)])
			mi.set_surface_override_material(i, f)
	return r

func _hace_foto(p: Vector3) -> void:
	var ej: Vector3 = juego.player.camera.global_position
	_toma_dm(p, ej)
	var tex: Texture2D = null
	var dm_p: Vector3 = juego.damian.global_position
	if DisplayServer.get_name() != "headless":
		var vp := SubViewport.new()
		vp.size = Vector2i(472, 400)
		vp.world_3d = juego.get_viewport().world_3d
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.positional_shadow_atlas_size = 1024
		# el mismo lienzo que la pantalla (bordes, HDR y no a tamaño entero): con otro, el motor prepararía todos los sombreados de la casa también para él,
		# y el fogonazo sería un parón
		vp.use_hdr_2d = juego.get_viewport().use_hdr_2d
		vp.msaa_3d = juego.get_viewport().msaa_3d
		vp.scaling_3d_scale = 0.98
		juego.add_child(vp)
		var c := Camera3D.new()
		c.fov = 58.0
		c.cull_mask = juego.player.camera.cull_mask & ~(1 << 19)
		vp.add_child(c)
		var en := juego.env.duplicate() as Environment      # el fogonazo: sin niebla y con luz por igual
		en.fog_enabled = false
		en.volumetric_fog_enabled = false
		en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		en.ambient_light_color = Color(0.92, 0.96, 1.0)
		en.ambient_light_energy = 0.25
		en.tonemap_exposure = 1.0
		en.adjustment_enabled = false
		c.environment = en
		c.near = 0.3                          # lo que tiene en las manos no sale
		var o := ej + (p - ej).slide(Vector3.UP).normalized() * 0.45 + Vector3(0, -0.12, 0)
		c.global_transform = Transform3D(Basis(), o).looking_at(p + Vector3(0, 1.35, 0) + _atras().cross(Vector3.UP) * 0.28, Vector3.UP)
		c.rotate_object_local(Vector3.BACK, 0.07)
		var antes := _fogonazo(juego.damian.model)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		for q in antes:
			(q[0] as MeshInstance3D).set_surface_override_material(q[1], q[2])
		vp.queue_free()
		if img:
			img.convert(Image.FORMAT_RGB8)
			if RenderingServer.get_rendering_device() != null and juego.get_viewport().use_hdr_2d:
				img.linear_to_srgb()
			# como revela el papel: lo más claro que dio el flash, casi blanco
			var ch := img.duplicate() as Image
			ch.resize(48, 40, Image.INTERPOLATE_BILINEAR)
			var lu := []
			for y in 40:
				for x in range(12, 36):
					lu.append(ch.get_pixel(x, y).get_luminance())
			lu.sort()
			var g := clampf(0.78 / maxf(0.02, float(lu[int(lu.size() * 0.97)])), 1.0, 2.6)
			img.adjust_bcs(g, 1.0, 0.62)
			if OS.get_environment("RE_FOTOS") != "":
				print("GW acoso:    polaroid, luz x%.1f, él en %s" % [g, dm_p])
				img.save_jpg(OS.get_environment("RE_FOTOS") + "/99_polaroid_prueba.jpg", 0.9)
			tex = ImageTexture.create_from_image(img)
	else:
		await get_tree().process_frame
	_vuelve_dm()
	if not await _d(1.0, false):
		return
	if tex:
		partida.foto.papel(tex)
	_calla(12.0)
	if not await _d(3.2, false):
		return
	_dice("Funciona. Ha salido lo que tengo a la espalda. La pared. La puerta. Y…")
	partida.foto.acerca = true
	if not await _d(2.4, false):
		return
	_susto(1.8)
	partida.vibrar(400, 1.0)
	ms.son("susto", juego.player.camera.global_position, 0.0, 20.0, 0.75)
	var b := _detras(2.5)
	await _pasos("damian_paso", b, b + _atras() * 3.0 - Vector3(0, 2.6, 0), 7, 0.5, 6.0, 0.85, false)
	_dice("Ha estado ahí todo el rato. Mirando cómo la arreglaba.")
	await _d(2.0, false)
	_acaba()

## Con el tercer disco en la mano: tres golpes. Desde dentro del cofre.
func _llaman() -> void:
	var p: Vector3 = re.gesto._g["mira"]
	_calla(9.0)
	re.gesto.traba = 3.4
	if not await _d(1.4):
		return
	for i in 3:
		ms.son("impacto_madera", p - Vector3(0, 0.1, 0), 6.0, 12.0, 0.72)
		re.gesto.sacude(0.7)
		partida.vibrar(90, 0.9)
		if i == 0:
			_susto(1.3)
		if not await _d(0.58):
			return
	if not await _d(1.4):
		return
	_dice("Han llamado. Desde dentro.")
	if not await _d(4.0):
		return
	_dice("Es una caja de palmo y medio. No cabe nadie.")
	_acaba()

## Dónde ponerse ahí abajo para que se le vea desde la torre: entre las tablas clavadas por fuera, los travesaños y las copas de los árboles.
func _hueco_tablas(o: Vector3, c: Vector3, n: Vector3) -> Vector3:
	var ma := []
	for nom in ["casa_L2_tabla", "casa_L2_moldura", "casa_L2_muroExt", "casa_L1_tabla", "casa_L1_moldura", "casa_L1_pizarra", "casa_L2_pizarra"]:
		var mi := juego.find_child(nom, true, false) as MeshInstance3D
		if mi and mi.mesh:
			ma.append([mi.mesh.generate_triangle_mesh(), mi.global_transform.affine_inverse()])
	var ar := re.caza._choques_bosque().filter(func(q): return Vector2(float(q[0]) - o.x, float(q[1]) - o.z).length() < 34.0) if re.caza else []
	var mejor := c - n * 18.0
	var mm := -1.0
	for d in [14.0, 16.0, 18.0, 20.0, 22.0, 25.0]:
		for k in 15:
			var p: Vector3 = c - n.rotated(Vector3.UP, (k - 7) * 0.06) * float(d)
			p.y = 0.0
			var q := p + Vector3(0, 1.3, 0)
			var ven := 0
			for j in [Vector3.ZERO, Vector3(0.3, 0.45, 0), Vector3(-0.3, -0.6, 0), Vector3(-0.3, 0.5, 0)]:
				var tapa := false
				for t in ma:
					if t[0] and not (t[0] as TriangleMesh).intersect_segment(t[1] * o, t[1] * (q + j)).is_empty():
						tapa = true
				if not tapa:
					ven += 1
				elif j == Vector3.ZERO:
					break
			if ven == 0:
				continue
			var s := 3.0
			var a2 := Vector2(o.x, o.z)
			var b2 := Vector2(q.x, q.z)
			for r in ar:
				var w := Vector2(float(r[0]), float(r[1]))
				s = minf(s, w.distance_to(Geometry2D.get_closest_point_to_segment(w, a2, b2)))
			s += ven * 0.4
			if s > mm + 0.15:
				mm = s
				mejor = p
	if OS.get_environment("VER_ACOSO") != "":
		print("GW acoso:    hueco a %.1f m, despejado %.1f" % [mejor.distance_to(Vector3(o.x, 0, o.z)), mm])
	mejor.y = 0.0
	return mejor

## Una racha le arranca la hoja de las manos. Fuera, muy abajo, hay un farol. Y quien lo lleva mira hacia aquí.
func _abajo() -> void:
	var ge: GwGesto = re.gesto
	var c: Vector3 = ms.b._ve["c"]
	var n: Vector3 = ms.b._ve["n"]
	ge.traba = 4.4
	ms.son("gw_racha", c - n * 2.0, 8.0, 40.0, 0.9)
	ms.son("golpe_madera", c, 8.0, 40.0, 0.7)
	_susto(1.2)
	create_tween().tween_method(func(x: float): ge._hecho = x, ge._hecho, 0.0, 0.3)
	var ov := c - n * 0.15 - (ms.b._ve["u"] as Vector3) * 0.17 + Vector3(0, 0.2, 0)
	var p := _hueco_tablas(ov, c, n)
	var fa := _farol(p + Vector3(0.25, 1.1, 0) + n * 0.4, 2.0)
	for l: OmniLight3D in fa.find_children("*", "OmniLight3D", true, false):
		l.light_energy = 5.0
		l.omni_range = 9.0
	if _dm_libre():
		_toma_dm(p, c)
	# la racha le lleva la cara al cristal: por el hueco que dejan las tablas de fuera
	var g0: Dictionary = ge._g
	var ojo: Vector3 = g0["ojo"]
	var mira: Vector3 = g0["mira"]
	var o1 := ov
	var alc0 := float(g0.get("alcance", 0.6))
	var m1 := o1 + (p + Vector3(0, -0.2, 0) - o1).normalized() * 1.0
	var st := {"u": 0.0, "va": 1.0}
	_tic = func(delta: float):
		if not ge.abierto:
			return
		st["u"] = clampf(float(st["u"]) + delta * (0.8 if float(st["va"]) > 0.0 else -1.6), 0.0, 1.0)
		var e := smoothstep(0.0, 1.0, float(st["u"]))
		g0["ojo"] = ojo.lerp(o1, e)
		g0["mira"] = mira.lerp(m1, e)
		g0["alcance"] = lerpf(alc0, 3.0, e)      # la vista está en el hueco, no va detrás de la mano
	juego._t_rayo = 0.0
	if not await _d(1.7):
		return
	_dice("Abajo, entre los árboles. Un farol.")
	if not await _d(2.2):
		return
	partida.vibrar(200, 0.7)
	_apaga_farol(fa, 0.25)
	_dice("Lo ha apagado. Me ha visto.")
	st["va"] = -1.0
	if not await _d(1.6):
		return
	_acaba()

# ================================================================================================== parte 5: con ella suelta
## El último tirón cruza dos cables: el claxon y los faros. Y en la luz de los faros hay alguien.
func _claxon() -> void:
	var ge: GwGesto = re.gesto
	var o: Vector3 = ge._g["mira"]
	var d := _atras()
	ge.traba = 0.8
	ms.son("gw_claxon", o, 14.0, 120.0)
	_susto(2.2)
	partida.vibrar(1400, 1.0)
	var fo := []
	for s in [-0.55, 0.55]:
		var l := SpotLight3D.new()
		l.light_color = Color(1.0, 0.83, 0.55)
		l.light_energy = 9.0
		l.spot_range = 34.0
		l.spot_angle = 26.0
		l.shadow_enabled = false
		add_child(l)
		l.global_transform = Transform3D(Basis(), o + d * 0.25 + d.cross(Vector3.UP) * s - Vector3(0, 0.25, 0)).looking_at(o + d * 12.0 + Vector3(0, 0.4, 0) + d.cross(Vector3.UP) * s, Vector3.UP)
		_cosas.append(l)
		fo.append(l)
	var hay: bool = _dm_libre() and juego.damian.planta == "ext"
	var p: Vector3 = juego.player.global_position + d * 12.0
	p.y = 0.05
	var ella := not hay and _ma_libre()      # él está en la casa: en la luz, quien está es ella
	if ella:
		p = juego.player.global_position + d * 9.0
		p.y = 0.05
		_toma_ma(p, o)
		juego.madre.model.gesto("sonrisa", 3)
	elif hay:
		_toma_dm(p, o)
	_tic = func(_delta: float):
		for l in fo:
			if is_instance_valid(l):
				(l as SpotLight3D).light_energy = 9.0 * clampf(1.0 - (_t - t0_claxon - 1.6) / 1.6, 0.0, 1.0) * (0.75 + 0.25 * signf(sin(_t * 23.0) + 0.6))
	t0_claxon = _t
	if not await _d(1.0, false):
		return
	_dice("¡El claxon! ¡Los faros! ¡Se oye en todo el bosque!")
	if hay or ella:                # algo respira detrás, en plena luz: hasta que se vuelve
		var u := 0.0
		var visto := false
		while u < 6.0 and not visto:
			if roundi(u * 10.0) == 9:
				ms.son("damian_resp" if hay else "madre_gime", _detras(2.2, 0, 1.6), 8.0, 24.0, 0.8)
			if roundi(u * 10.0) == 14:
				_dice("Hay alguien detrás de mí, en la luz.")
			if not await _d(0.1, false):
				return
			u += 0.1
			visto = _se_ve(p + Vector3(0, 1.4, 0), 0.8)
			t0_claxon = maxf(t0_claxon, _t - 1.5)
		if visto:
			_susto(2.2)
			partida.vibrar(500, 1.0)
			ms.son("gw_ella_lejos", _ojos().origin, 0.0, 20.0)
	if not await _d(1.4, false):
		return
	_tic = Callable()
	for l in fo:
		(l as SpotLight3D).visible = false
	if hay:
		_queda_dm(0.0)
	juego.damian.oir(o, 60.0)
	if juego.damian.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE, GwDamian.S.INVESTIGA]:
		juego.damian.llamar(o)
	partida.mision.urgente("¡ESCÓNDETE!", "Viene derecho al coche", Vector3.INF, 16.0)
	_dice("Se han apagado. Y viene derecho." if hay else ("Se han apagado. Ya no está ahí. Y él lo ha oído todo." if ella else "Viene. Viene seguro."))
	_acaba()
var t0_claxon := 0.0

## Mientras cepilla la bujía, ella cruza el sótano. Solo anda cuando no se la mira.
func _se_acerca() -> void:
	var pl: AetherPlayerFP = juego.player
	var p := _sitio(_atras(), 8.0, 3.4) if _ma_libre() else Vector3.INF
	_calla(30.0)
	if p == Vector3.INF:                     # no puede ser ella: solo su respiración, cada vez más cerca
		for i in 5:
			ms.son("aliento", _detras(4.5 - i * 0.9, 0.5 - 0.2 * i, 1.5), -6.0 + i * 2.0, 10.0, 0.62)
			if not await _d(3.4):
				return
		_acaba()
		return
	_toma_ma(p, pl.global_position)
	var ma: GwMadre = juego.madre
	var v: float = [0.18, 0.25, 0.32, 0.4][partida.dif]
	var st := {"t": 0.4, "veces": 0, "mira": false, "pose": 0, "n": 0}
	ms.son("huesos", p + Vector3(0, 1.2, 0), 2.0, 22.0, 0.75)
	ms.luego(1.6, func(): _dice("Hay alguien en la sala. A mi espalda."))
	_tic = func(delta: float):
		var ge: GwGesto = re.gesto
		if not ge.abierto or _ma.is_empty():
			return
		var q: Vector3 = ma.global_position
		var w := pl.global_position - q
		w.y = 0.0
		var ve := ge.atr > 0.35 and _se_ve(q + Vector3(0, 1.3, 0), 0.5)
		if ve and ge.vuelto() and not st["mira"]:
			st["mira"] = true
			st["veces"] = int(st["veces"]) + 1
			ma.model.mira.mira(_ojos().origin) if ma.model.get("mira") else null
			ms.son("gw_ella" if int(st["veces"]) == 1 else "gw_ella_lejos", _ojos().origin, -2.0 if int(st["veces"]) == 1 else -4.0, 30.0)
			_susto(2.0 if int(st["veces"]) == 1 else 1.3)
			partida.vibrar(350, 1.0)
			ms.luego(1.2, func(): _dice(["¡Está ahí! Quieta. Mirándome.", "Está más cerca. Solo anda cuando no la miro.", "Acaba. ¡Acaba ya!"][mini(int(st["veces"]) - 1, 2)]))
		if not ve and ge.atr < 0.1:
			if st["mira"]:
				st["mira"] = false
				st["pose"] = (int(st["pose"]) + 1) % 4
				ma.model.haz(["ladea", "quieta2", "manos", "quieta"][int(st["pose"])], 0.0)
			if w.length() > 0.02:
				q += w.normalized() * minf(w.length(), v * delta)
				_mueve_ma(q, pl.global_position)
			st["t"] = float(st["t"]) - delta * v / 0.36
			if float(st["t"]) <= 0.0:
				st["t"] = 1.5
				st["n"] = int(st["n"]) + 1
				ms.son("paso_baldosa" if int(st["n"]) % 3 else "huesos", q + Vector3(0, 0.2, 0), 0.0, 18.0, 0.8)
				partida.vibrar(26, 0.4)
		if w.length() < 0.95:
			_coge_ella()
	# hasta que acaba (o suelta): la chispa la echa
	var k := _tok
	while acto == "se_acerca" and k == _tok:
		await get_tree().process_frame
		if not is_inside_tree():
			return

## (tick) Deja las manos con ella ahí: si la tiene delante, se retira; si no, ya no está.
func _exit_tree() -> void:
	_cosas.clear()

## Se disipa el vapor y dentro había alguien.
func _p_nube() -> Vector3:
	var pu: Vector3 = juego.puertas.centro(juego.puertas.por_id(GwInes.HIERRO))
	return Vector3(pu.x - 0.1, -2.6, pu.z - 1.25)
func _en_la_nube() -> void:
	var va: Dictionary = ms.b._va
	var pl: AetherPlayerFP = juego.player
	var p := _p_nube()
	if not juego.madre._pisa(p):
		_acaba()
		return
	var ch: CPUParticles3D = ms.b._chorro(va["p"], Vector3(-0.7, -0.6, -0.5).normalized())
	ch.amount = 80
	ch.preprocess = 1.0
	ch.visible = true
	ch.emitting = true
	_cosas.append(ch)
	var nu := CPUParticles3D.new()          # la nube que la tapa
	nu.amount = 44
	nu.lifetime = 1.5
	nu.preprocess = 1.5
	nu.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	nu.emission_box_extents = Vector3(0.45, 0.85, 0.45)
	nu.direction = Vector3.UP
	nu.spread = 40.0
	nu.gravity = Vector3(0, 0.25, 0)
	nu.initial_velocity_min = 0.1
	nu.initial_velocity_max = 0.4
	nu.scale_amount_min = 0.7
	nu.scale_amount_max = 1.5
	var rm := Gradient.new()
	rm.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
	rm.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.7), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)])
	nu.color_ramp = rm
	var qn := QuadMesh.new()
	qn.size = Vector2(0.9, 0.9)
	var mn := StandardMaterial3D.new()
	mn.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mn.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mn.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mn.vertex_color_use_as_albedo = true
	var gr := Gradient.new()                # un copo blando
	gr.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gr.colors = PackedColorArray([Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0)])
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	mn.albedo_texture = gt
	mn.albedo_color = Color(0.36, 0.37, 0.38, 1.0)
	mn.disable_fog = true
	qn.material = mn
	nu.mesh = qn
	nu.set_meta("sin_luz", true)
	add_child(nu)
	_cosas.append(nu)
	nu.global_position = p + Vector3(0, 1.0, 0) + (pl.global_position - p).normalized() * 0.45
	var s: AudioStreamPlayer3D = ms.son("gw_tetera", va["p"], 0.0, 22.0, 0.6)
	_toma_ma(p, pl.global_position)
	if not await _d(1.1, false):
		return
	ch.emitting = false
	nu.emitting = false
	if is_instance_valid(s):
		create_tween().tween_property(s, "volume_db", -40.0, 1.0)
	_calla(8.0)
	if not await _d(0.55, false):
		return
	juego.madre.model.gesto("sonrisa", 3)
	ms.son("gw_ella", pl.camera.global_position, -1.0, 30.0)
	_susto(2.0)
	partida.vibrar(420, 1.0)
	_dice("¡Estaba dentro del vapor!")
	if not await _d(1.3, false):
		return
	_se_retira()

## En la pared, delante, hay dos sombras.
func _dos_sombras() -> void:
	var p: Vector3 = ms.b._cb["p"]
	var b: Basis = ms.b._cb["b"]
	var de := p + b * Vector3(0.02, -0.45, 0.07)
	var q := _lamina("res://greywood/misiones/sombra_ella_0.png", Vector2(0.52, 0.52), Transform3D(b, de))
	_cosas.append(q)
	var m := q.material_override as StandardMaterial3D
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0, 0, 0, 0)
	var lz := OmniLight3D.new()          # la bombilla del pasillo, a su espalda, que se enciende sola: la sombra la hace ella
	lz.light_color = Color(1.0, 0.74, 0.42)
	lz.light_energy = 0.0
	lz.omni_range = 5.0
	lz.shadow_enabled = false
	add_child(lz)
	_cosas.append(lz)
	lz.global_position = p + b * Vector3(0.35, 0.75, 1.9)
	var st := {"a": 0.0, "u": 0.0, "dicho": false, "brazo": false, "fin": false}
	_calla(14.0)
	_tic = func(delta: float):
		var ge: GwGesto = re.gesto
		if not ge.abierto or st["fin"]:
			return
		st["u"] = clampf(float(st["u"]) + (delta / 3.6 if ge.atr < 0.05 else 0.0), 0.0, 1.0)
		var u := smoothstep(0.0, 1.0, float(st["u"]))
		if ge.k > 0.6 and _t - _t0 < 6.5:          # el último cable, después de verla
			ge.traba = maxf(ge.traba, 0.12)
		st["a"] = move_toward(float(st["a"]), 0.0 if ge.atr > 0.05 else 0.78, delta * (3.0 if ge.atr > 0.05 else 0.5))
		lz.light_energy = 1.5 * minf(1.0, _t * 2.0) * (0.92 + 0.08 * sin(_t * 31.0) * sin(_t * 7.3))
		m.albedo_color.a = float(st["a"])
		q.global_position = de + b * Vector3(0.012 * sin(_t * 0.9) - (0.11 if st["brazo"] else 0.0), 0.34 * u + 0.004 * sin(_t * 1.3), 0)
		q.scale = Vector3.ONE * (1.0 + 0.22 * u)
		if u > 0.6 and not st["dicho"]:
			st["dicho"] = true
			_dice("Esa sombra… no es la mía.")
			partida.vibrar(120, 0.6)
		if u > 0.97 and not st["brazo"]:
			st["brazo"] = true
			m.albedo_texture = load("res://greywood/misiones/sombra_ella_1.png")
			ms.son("aliento", _detras(0.7, -0.3, 1.5), 2.0, 6.0, 0.6)
			_susto(1.4)
		if ge.vuelto():
			st["fin"] = true
			juego.interior.parpadear("Pasillo del sótano", 1.0)
			ms.son("gw_sabana", _detras(3.0, 0.8, 1.0), 4.0, 16.0, 0.8)
			ms.luego(1.2, func(): _dice("Nadie. Y la sombra tampoco está."))
			ms.luego(1.5, _acaba)

## Sopla para que prenda. Y desde dentro del tiro, soplan.
func _sopla_ella() -> void:
	var ge: GwGesto = re.gesto
	var h: Vector3 = ms.b._ch["p"]
	ge.traba = 3.2
	_calla(8.0)
	ms.son("aliento", h + Vector3(0, 0.9, 0), 10.0, 14.0, 0.5)
	create_tween().tween_method(func(x: float): ge._hecho = x, ge._hecho, ge._hecho * 0.25, 0.5)
	_cae(h + Vector3(0.1, 0.75, 0), Color(0.03, 0.028, 0.026), 0.22, 110)
	_susto(1.4)
	partida.vibrar(260, 0.9)
	if not await _d(1.1):
		if acto == "sopla_ella":
			_acaba()
		return
	_dice("Han soplado. Desde dentro de la chimenea.")
	# su mano baja por el tiro y tantea la leña
	var n := GwManoElla.new(0.5)
	add_child(n)
	_cosas.append(n)
	var by := Vector3(0.12, -1.0, 0.0).normalized()
	var bz := Vector3(0, 0, 1)
	n.global_basis = Basis(by.cross(bz), by, bz)
	var a := h + Vector3(0.10, 1.05, -0.12)
	n.global_position = a
	n.cierra = 0.12
	n.tiembla = 1.0
	create_tween().tween_property(n, "global_position", h + Vector3(0.12, 0.47, -0.10), 1.5).set_trans(Tween.TRANS_SINE)
	if not await _d(2.0):
		if acto == "sopla_ella":
			_sube_por_el_tiro(n, h)
		return
	_susto(1.5)
	var st := {"ya": false}
	_tic = func(_delta: float):
		if not is_instance_valid(n) or st["ya"]:
			return
		for i in 4:
			n.uno[i] = 0.2 + 0.2 * sin(_t * 3.4 + i)
		if ge.k > 0.72 or not ge.abierto:         # el fuego la alcanza
			st["ya"] = true
			_sube_por_el_tiro(n, h)
func _sube_por_el_tiro(n: GwManoElla, h: Vector3) -> void:
	n.cierra = 0.8
	create_tween().tween_property(n, "global_position:y", h.y + 1.6, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	ms.son("madre_gime", h + Vector3(0, 1.6, 0), 10.0, 40.0, 1.15)
	_susto(1.6)
	partida.vibrar(350, 1.0)
	for i in 8:
		ms.son("gw_rascar", h + Vector3(0, 1.8 + i * 0.7, 0), 8.0 - i, 40.0, 0.7 + 0.04 * i)
		if i == 2:
			_cae(h + Vector3(0.1, 0.75, 0), Color(0.03, 0.028, 0.026), 0.22, 80)
		if not await _d(0.24, false):
			return
	_dice("Estaba metida en el tiro. Sube. Se la oye por dentro de la pared.")
	_acaba()

## A oscuras, enroscando la bombilla. Alguien respira a la altura de su cara.
func _respira_cerca() -> void:
	_calla(10.0)
	for i in 4:
		ms.son("aliento", re.gesto._cam.global_position + re.gesto._cam.global_basis.x * (0.55 if i % 2 else -0.55), -7.0 + i * 2.5, 5.0, 0.6)
		partida.vibrar(40 + 20 * i, 0.4 + 0.1 * i)
		if i == 1:
			_dice("No soy yo el que respira así.")
		if not await _d(2.0):
			return
	_acaba()

## La bombilla se enciende. Y ella estaba ahí, a dos pasos.
func _en_la_luz() -> void:
	var pl: AetherPlayerFP = juego.player
	if not _ma_libre() or juego.damian.global_position.distance_to(pl.global_position) < 6.0:      # los dos a la vez, no
		_acaba()
		return
	var f := -pl.camera.global_basis.z
	f.y = 0.0
	var p := _sitio(f.normalized(), 2.6, 1.5, [0.3, -0.3, 0.5, -0.5, 0.0, 0.8, -0.8])
	if p == Vector3.INF:
		p = _sitio(_atras(), 2.4, 1.4)
		if p == Vector3.INF:
			_acaba()
			return
	_toma_ma(p, pl.global_position)
	var ma: GwMadre = juego.madre
	ma.model.gesto("sonrisa", 60)
	var w := ma.cara() - pl.camera.global_position
	create_tween().tween_method(func(_x: float): pl.set_look(lerp_angle(pl.rotation.y, atan2(-w.x, -w.z), 0.16), lerpf(pl.head.rotation.x, 0.0, 0.12)), 0.0, 1.0, 0.7)
	ms.son("gw_ella", pl.camera.global_position, 1.0, 30.0)
	_susto(2.4)
	partida.vibrar(600, 1.0)
	partida.panico.golpes += 1
	if not await _d(0.95, false):
		return
	# la bombilla se va un instante; cuando vuelve, en la puerta ya no hay nadie
	ms.son("madre_gime", p + Vector3(0, 1.5, 0), 6.0, 30.0, 1.25)
	juego.interior.parpadear(re.miedo._sala(), 0.9)
	ma._ret_fin = func(): _acaba() if acto != "" else _vuelve_ma()
	ma._apagon()

## Bombea. Y del fondo de la pileta sube aire, a ratos, como de alguien que respira.
func _burbujas() -> void:
	var po: Vector3 = ms.b._bo["po"]
	var ag: MeshInstance3D = ms.b._bo["ag"]
	var bu := CPUParticles3D.new()
	bu.amount = 26
	bu.lifetime = 0.55
	bu.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	bu.emission_sphere_radius = 0.07
	bu.gravity = Vector3.ZERO
	bu.initial_velocity_min = 0.0
	bu.initial_velocity_max = 0.03
	bu.scale_amount_min = 0.4
	bu.scale_amount_max = 1.5
	var cu := Curve.new()
	cu.add_point(Vector2(0, 0.2))
	cu.add_point(Vector2(0.85, 1.0))
	cu.add_point(Vector2(1, 0.0))
	bu.scale_amount_curve = cu
	var es := SphereMesh.new()
	es.radius = 0.013
	es.height = 0.018
	es.radial_segments = 10
	es.rings = 5
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.10, 0.085, 0.06, 0.8)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.04
	m.metallic_specular = 0.9
	es.material = m
	bu.mesh = es
	bu.emitting = false
	add_child(bu)
	_cosas.append(bu)
	var st := {"c": 0.0, "n": 0, "on": false}
	_calla(14.0)
	_tic = func(delta: float):
		var ge: GwGesto = re.gesto
		if not ge.abierto or not is_instance_valid(bu):
			return
		bu.global_position = Vector3(po.x + 0.12, ag.global_position.y + 0.004, po.z + 0.05)
		st["c"] = float(st["c"]) + delta / lerpf(3.6, 1.7, ge.k)              # cuanta menos agua, más deprisa
		if float(st["c"]) >= 1.0:
			st["c"] = 0.0
			st["n"] = int(st["n"]) + 1
			if ge.k < 0.88:
				ms.son("chapoteo", bu.global_position, -13.0 + 9.0 * ge.k, 9.0, 0.5)
			if int(st["n"]) == 2:
				_dice("Salen burbujas. Paran. Y vuelven a salir.")
			elif int(st["n"]) == 6:
				_dice("Como si alguien respirara ahí abajo. Cada vez más deprisa.")
				_susto(0.8)
		bu.emitting = float(st["c"]) < 0.38 and ge.k < 0.88

## Al sacar la caja, algo sale de entre las costillas.
func _costillas() -> void:
	var po: Vector3 = ms.b._bo["po"]
	var b: Basis = ms.b._bo["b"]
	var r: Node3D = juego.vida.rata_suelta() if juego.vida else null
	if not await _d(0.5, false):
		return
	ms.son("gw_raton", po, 8.0, 14.0, 0.8)
	ms.son("huesos", po, 4.0, 14.0, 1.2)
	_susto(1.5)
	if r:
		add_child(r)
		_cosas.append(r)
		var a := po + Vector3(0, 0.3, 0)
		var z := po + b * Vector3(-0.2, 0.0, 1.3)
		z.y = juego.player.global_position.y + 0.02
		r.global_position = a
		r.rotation.y = atan2((z - a).x, (z - a).z)
		var tw := create_tween()
		tw.tween_method(func(x: float):
			if is_instance_valid(r):
				r.global_position = a.lerp(z, x) + Vector3(0, 1.3 * x * (1.0 - x), 0), 0.0, 1.0, 0.5)
		tw.tween_property(r, "global_position", z + b * Vector3(-1.5, 0, 4.0), 1.1)
	if not await _d(6.0, false):
		return
	if vistos.has("burbujas"):
		_dice("Huesos. Llevan años ahí. Entonces, ¿quién respiraba?")
	_acaba()

## Cosiéndose la mano. Unos pasos se paran al otro lado de la puerta, y el pomo gira.
func _pomo() -> void:
	var c := Vector3(7.2, 5.4, 10.0)
	var d := {}
	var bd := 9.0
	for q in juego.puertas.puertas:
		if String(q["lv"]) == "1" and not q["abierta"] and "Dormitorio de invitados" in [String(q["lado_n"]), String(q["lado_menos_n"])]:
			var x: float = juego.puertas.centro(q).distance_to(c)
			if x < bd:
				bd = x
				d = q
	var ge: GwGesto = re.gesto
	_calla(16.0)
	_tic = func(_delta: float):          # que no acabe antes de que él llegue
		if ge.k > 0.72:
			ge.traba = maxf(ge.traba, 0.15)
	if d.is_empty():                          # la ha dejado abierta: pasa de largo por el pasillo, y se para un momento
		if not await _pasos("damian_paso", Vector3(2.0, 4.5, 4.0), Vector3(7.0, 4.5, 2.5), 7, 0.75, 6.0, 0.85):
			return
		ms.son("damian_olfatea", Vector3(7.5, 5.9, 2.5), 8.0, 24.0, 0.85)
		_susto(1.0)
		if not await _d(2.4):
			return
		_dice("La puerta está abierta. No la he cerrado. Está oliendo mi sangre.")
		await _pasos("damian_paso", Vector3(7.0, 4.5, 2.5), Vector3(2.0, 4.5, 4.0), 7, 0.75, 4.0, 0.85)
		_acaba()
		return
	var o: Vector3 = juego.puertas.centro(d)
	var n := Vector3(float(d["n"][0]), 0, float(d["n"][1])).normalized()
	if String(d["lado_n"]) == "Dormitorio de invitados":
		n = -n
	var y := Vector3(0, -1.0, 0)
	if not await _pasos("damian_paso", o + n * 5.0 + y, o + n * 0.6 + y, 6, 0.62, 5.0, 0.85, true, func(_i): partida.vibrar(30, 0.4)):
		return
	ge._lbl.text = "Está en la puerta. NO TE MUEVAS"
	ge.traba = 1.0
	ms.son("damian_olfatea", o + n * 0.5, 6.0, 18.0, 0.85)
	partida.vibrar(120, 0.7)
	if not await _d(1.5):
		return
	juego.puertas.pomo(d, "prueba")
	ms.son("pomo_cerrado", o, 8.0, 18.0, 0.85)
	_susto(1.4)
	var u := 0.0
	var antes := ge._cur
	var alto := float(get_viewport().get_visible_rect().size.y)
	while u < 3.4:
		if not await _d(0.05):
			return
		u += 0.05
		var se_mueve := ge.apoya and ge._cur.distance_to(antes) > alto * 0.012
		antes = ge._cur
		if se_mueve:
			# le ha oído
			ge._lbl.text = "¡Te ha oído!"
			ms.son("damian_rugido", o + n * 0.5, 10.0, 50.0, 0.9)
			juego.puertas.tiembla(d, 1.0)
			_susto(2.0)
			_acaba()
			juego.damian.oir(o, 60.0)
			if juego.damian.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE, GwDamian.S.INVESTIGA]:
				juego.damian.llamar(c)
			partida.mision.urgente("¡ESCÓNDETE!", "Te ha oído. Va a entrar", Vector3.INF, 14.0)
			return
		if absf(u - 1.6) < 0.03:
			juego.puertas.tiembla(d, 0.45)
			ms.son("crujido", o, 4.0, 16.0, 0.8)
	ge._lbl.text = "Sigue. Despacio"
	_tic = Callable()
	if not await _pasos("damian_paso", o + n * 0.6 + y, o + n * 6.0 + y, 6, 0.75, 3.0, 0.85):
		return
	_dice("Se va. Ha olido la sangre. Volverá.")
	_acaba()

## La brea, negra y quieta, hace de espejo. Encima de su cara hay otra. Boca abajo.
func _reflejo() -> void:
	var ge: GwGesto = re.gesto
	var c: Vector3 = ms.b._caldero + Vector3(0, -0.026, 0)
	var h := _atras()
	var q := _lamina("res://greywood/misiones/reflejo_ella.jpg", Vector2(0.25, 0.25), Transform3D(Basis(Vector3.UP, atan2(h.x, h.z)) * Basis(Vector3.RIGHT, -PI / 2), c + h * 0.034), true)
	_cosas.append(q)
	var m := q.material_override as StandardMaterial3D
	var y0 := q.global_position
	# levanta la antorcha para que escurra y se asoma al cubo: la brea quieta es un espejo
	var g0: Dictionary = ge._g
	var ojo: Vector3 = g0["ojo"]
	var mira: Vector3 = g0["mira"]
	_calla(12.0)
	ge.traba = 6.4
	var st := {"a": 0.0, "u": 0.0, "va": 1.0}
	_tic = func(delta: float):
		if not ge.abierto or not is_instance_valid(q):
			ms.b._alza = 0.0
			return
		st["u"] = clampf(float(st["u"]) + delta * (0.75 if float(st["va"]) > 0.0 else -1.8), 0.0, 1.0)
		var e := smoothstep(0.0, 1.0, float(st["u"]))
		ms.b._alza = e
		g0["ojo"] = ojo.lerp(c + h * 0.24 + Vector3(0, 0.37, 0), e)
		g0["mira"] = mira.lerp(c, e)
		var on := float(st["va"]) > 0.0 and e > 0.8 and ge.atr < 0.05
		st["a"] = move_toward(float(st["a"]), 1.0 if on else 0.0, delta * (0.42 if on else 5.0))
		var onda := 0.012 + 0.03 * (1.0 - float(st["a"]))
		q.scale = Vector3(1.0 + onda * sin(_t * 5.0), 1.0 + onda * cos(_t * 4.3), 1.0)
		q.global_position = y0 + Vector3(sin(_t * 1.1) * 0.003, 0, cos(_t * 0.9) * 0.003)
		var v := float(st["a"]) * (0.95 + 0.1 * sin(_t * 5.0))
		m.albedo_color = Color(v, v, v, 1.0)
	if not await _d(1.5):
		return
	_dice("Se ve mi cara, ahí dentro.")
	if not await _d(2.0):
		return
	ms.son("gw_ella", _ojos().origin, 0.0, 20.0)
	_susto(2.0)
	partida.vibrar(450, 1.0)
	_dice("Esa cara no es la mía. Está encima.")
	if not await _d(1.7):
		return
	st["va"] = -1.0
	if not await _d(1.0):
		return
	g0["ojo"] = ojo
	g0["mira"] = mira
	ms.b._alza = 0.0
	_acaba()

func _por_el_techo() -> void:
	if not vistos.has("reflejo"):
		_acaba()
		return
	if not await _d(2.4, false):
		return
	var o: Vector3 = juego.player.global_position + Vector3(0, 2.2, 0)
	ms.son("madre_gime", o, 10.0, 30.0, 1.3)
	_cae(o - Vector3(0, 0.15, 0), Color(0.45, 0.42, 0.38), 0.5, 70)
	_susto(1.9)
	partida.vibrar(500, 1.0)
	var f := _atras()
	for i in 9:
		ms.son("gw_rascar", o + f * (0.4 + i * 0.95), 9.0 - i * 0.8, 30.0, 0.8 + 0.05 * (i % 3))
		ms.son("paso_madera", o + f * (0.4 + i * 0.95), 2.0 - i, 30.0, 1.5)
		if not await _d(0.15, false):
			return
	if not await _d(1.0, false):
		return
	_dice("¡En el techo! Ha estado encima de mí desde el principio.")
	_acaba()

# ================================================================================================== parte 6: abajo
## Debajo de los nombres de las guardianas, con los cortes todavía blancos: el suyo.
func _tu_nombre() -> void:
	var q: Dictionary = ms.b._es[2]
	var b: Basis = q["b"]
	var l := _lamina("res://greywood/misiones/evan_grabado.png", Vector2(0.40, 0.133), Transform3D(b * Basis(Vector3.BACK, 0.05), (q["p"] as Vector3) + b * Vector3(0.0, 0.39, 0.121)))
	l.set_meta("evan", true)
	var m := l.material_override as StandardMaterial3D
	_tic = func(_delta: float):
		if re.gesto.abierto and is_instance_valid(l):
			m.albedo_color.a = smoothstep(0.35, 0.95, re.gesto.k)
			if re.gesto.k > 0.9:
				_tic = Callable()

func _evan() -> void:
	if not await _d(6.0, false):
		return
	_calla(12.0)
	_dice("Debajo hay otro nombre. Es más nuevo: todavía hay polvo en los cortes.")
	if not await _d(4.6, false):
		return
	ms.son("gw_ella_lejos", juego.player.camera.global_position, -3.0, 20.0)
	_susto(1.3)
	partida.vibrar(400, 0.7)
	_dice("«EVAN».")
	_acaba()

## La última cuerda. Dos manos, por los lados, hacia su cara. Volverse es lo peor que puede hacer.
func _no_te_gires() -> void:
	var ge: GwGesto = re.gesto
	var pl: AetherPlayerFP = juego.player
	ge.no_gira = 3.6                 # primero, el aviso; luego, que decida
	ge.atr = 0.0
	var p := _sitio(_atras(), 1.3, 0.8) if _ma_libre() else Vector3.INF
	if p != Vector3.INF:
		_toma_ma(p, pl.global_position)
		juego.madre.model.gesto("sonrisa", 60)
	_calla(20.0)
	ms.son("huesos", _detras(1.4, 0, 1.3), 4.0, 14.0, 0.7)
	partida.vibrar(150, 0.7)
	if not await _d(1.2):
		return
	_dice("Está detrás. No te gires. Pase lo que pase, no te gires.")
	var ma2 := []
	for s in [-1.0, 1.0]:
		var n := GwManoElla.new(0.8)
		add_child(n)
		_cosas.append(n)
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			mi.layers = 1 << 19              # tan cerca de los ojos la alumbra la luz de los brazos, no la de la casa
		n.cierra = 0.1
		n.tiembla = 1.0
		ma2.append(n)
	var st := {"u": 0.0, "va": 1.0, "t": 0.0, "lado": 1.0}
	_tic = func(delta: float):
		if not ge.abierto:
			return
		st["u"] = clampf(float(st["u"]) + delta * 0.24 * float(st["va"]), 0.0, 1.0)
		st["t"] = float(st["t"]) - delta
		if float(st["t"]) <= 0.0:
			st["t"] = 2.2
			st["lado"] = -float(st["lado"])
			ms.son("aliento", ge._cam.global_transform * Vector3(0.22 * float(st["lado"]), 0.02, 0.12), 0.0, 4.0, 0.55)
			partida.vibrar(60, 0.5)
		var e := smoothstep(0.0, 1.0, float(st["u"]))
		for i in 2:
			var n: Node3D = ma2[i]
			if not is_instance_valid(n):
				continue
			var s := -1.0 if i == 0 else 1.0
			# los dedos hacia delante y hacia dentro, la palma hacia su mejilla
			var by := Vector3(-0.34 * s, 0.16, -1.0).normalized()
			var bz := Vector3(-s, 0.0, 0.25)
			bz = (bz - by * bz.dot(by)).normalized()
			var bx := by.cross(bz)
			if s < 0.0:                       # la otra mano: del espejo
				bx = -bx
			var o := Vector3(s * lerpf(0.52, 0.20, e), lerpf(-0.10, 0.045, e) + 0.004 * sin(_t * 2.1 + i), lerpf(0.10, -0.27, e))
			n.global_transform = ge._cam.global_transform * Transform3D(Basis(bx, by, bz), o)
			(n as GwManoElla).cierra = lerpf(0.05, 0.32, e)
			n.visible = ge.atr < 0.05
		if ge.vuelto():
			if _ma.is_empty():
				_acaba()
				_dice("No hay nadie. Pero algo me ha tocado el pelo.")
			else:
				ms.son("gw_ella", ge._cam.global_position, 2.0, 20.0)
				_coge_ella()
	var u := 0.0
	while u < 7.5:
		if not await _d(0.05):
			return
		u += 0.05
		if ge.k > 0.86:                  # las últimas hebras no se dejan
			ge.traba = maxf(ge.traba, 0.12)
	ge.traba = 1.2
	st["va"] = -2.4
	if not await _d(1.4):
		return
	ms.son("gw_arrastre", _detras(3.0, 0, 0.3), 4.0, 24.0, 1.3)
	_dice("Se ha ido. No me ha tocado. Solo quería que la mirase.")
	_acaba()

## Cada piedra que quita la nota el techo.
func _techo() -> void:
	var st := {"t": 1.5, "n": 0}
	_tic = func(delta: float):
		var ge: GwGesto = re.gesto
		if not ge.abierto:
			return
		st["t"] = float(st["t"]) - delta
		if float(st["t"]) > 0.0:
			return
		st["n"] = int(st["n"]) + 1
		st["t"] = maxf(2.2, 6.0 - int(st["n"]) * 0.7)
		var n := int(st["n"])
		var o := _ojos().origin
		_cae(o + Vector3(0, 0.6, 0) - _atras() * 0.35, Color(0.34, 0.31, 0.28), 0.35, 60)
		ms.son("gw_piedra", _detras(1.6 + randf(), randf_range(-0.6, 0.6), 1.8), minf(10.0, 2.0 + n * 1.6), 30.0, 0.6)
		ge.sacude(minf(1.6, 0.6 + n * 0.18))
		partida.vibrar(140 + n * 30, minf(1.0, 0.5 + n * 0.1))
		if n == 1:
			_dice("El techo. Cada piedra que quito, se queja.")
		elif n == 4:
			ms.son("impacto_mueble", _detras(2.6, 0, 0.3), 14.0, 40.0, 0.5)
			_susto(2.0)
			_dice("¡Se ha caído detrás! ¡Ya no hay vuelta atrás!")
