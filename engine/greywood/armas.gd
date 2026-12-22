extends Node3D
class_name GwArmas
## Con qué se defiende Evan: el hacha (fuerte y lenta), el machete (más rápido) y el revólver del padre, con muy pocas
## balas. Una de mano y el revólver a la vez. Golpear cansa (gasta aguante). Nada mata a Damian: le para, le tira y,
## con bastantes heridas, le hace retirarse un rato. A la madre las armas no le hacen nada.
## Lo que se lanza con fuerza y le da también le aturde un momento.

const TIPOS := {
	"hacha": {"m": "res://zarek/armas/w_hacha_vieja.glb", "txt": "Un hacha de partir leña. Pesa: pega fuerte, pero cansa.", "dano": 1.25, "aturde": 2.1, "vel": 0.95, "llega": 1.95, "cansa": 2.3, "largo": 0.62},
	"machete": {"m": "res://greywood/objetos/w_machete.glb", "txt": "Un machete de desbrozar. Ligero y rápido.", "dano": 0.8, "aturde": 1.35, "vel": 1.5, "llega": 1.8, "cansa": 1.4, "largo": 0.58},
	"revolver": {"m": "res://greywood/objetos/w_revolver.glb", "txt": "El revólver del padre. Se oye en toda la casa: úsalo cuando no quede otra.", "largo": 0.27},
}
const BALAS := "res://greywood/objetos/w_balas.glb"
const SITIOS := {"hacha": ["Lavadero", "Despensa"], "machete": ["Taller de Damian", "Almacén"], "revolver": ["Oficina del padre"]}

var juego: Node3D
var partida: GwPartida
var cuerpo := ""             # "", hacha, machete
var revolver := false
var balas := 0
var saca := ""               # lo que lleva en la mano ahora
var cosas: Array = []        # lo que hay por la casa: {k, nodo, p, n}
var golpes := 0
var dados := 0
var _t_golpe := -1.0
var _t_recarga := 0.0
var _nodo_rev: Node3D
var _retro := 0.0
var _sube := 0.0
var _destello: MeshInstance3D
var _luz: OmniLight3D
var _t_destello := 0.0
var _rng := RandomNumberGenerator.new()

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	_rng.randomize()
	for k in SITIOS:
		for sala in SITIOS[k]:
			if poner_en(k, sala):
				break
	for sala in ["Habitación de los padres", "Archivo"]:
		poner_en("balas", sala)
	print("GW armas: %d por la casa (%s)" % [cosas.size(), ", ".join(PackedStringArray(cosas.map(func(c): return "%s en %s" % [c["k"], c["sala"]])))])

static func modelo(k: String) -> Node3D:
	var ruta: String = BALAS if k == "balas" else String(TIPOS[k]["m"])
	if not ResourceLoader.exists(ruta):
		return null
	var n: Node3D = (load(ruta) as PackedScene).instantiate()
	ZarekMateriales.arreglar(n)
	var c := GwPuertas._caja(n)
	var quiero: float = 0.11 if k == "balas" else float(TIPOS[k]["largo"])
	var e := quiero / maxf(0.001, maxf(c.size.x, maxf(c.size.y, c.size.z)))
	n.scale *= e
	return n

## Encima de un mueble de la sala y, si no hay sitio, en el suelo junto a la pared.
func sitio(sala: String) -> Vector3:
	var t: GwTerror = juego.terror
	if t == null:
		return Vector3.INF
	# varios intentos: tiene que poder cogerse de pie, sin nada delante, y no encima de otra cosa que se coja
	for k in 16:
		var p := t._encima_de_algo(sala)
		if p == Vector3.INF:
			break
		if alcanzable(p, sala):
			_usados.append(p)
			return p
	for k in 24:
		var p := suelo(sala)
		if p != Vector3.INF and alcanzable(p, sala):
			_usados.append(p)
			return p
	print("GW sitio: nada bueno en ", sala)
	return suelo(sala)

var _usados: Array = []
## ¿Se puede coger lo que haya en p? Hace falta un hueco de pie a menos de 1,2 m, al que se llegue andando desde una
## puerta de la sala, y verlo desde los ojos.
func alcanzable(p: Vector3, sala: String) -> bool:
	for q in _usados:
		if p.distance_to(q) < 0.45:
			return false
	for ob in juego.historia.objetos:
		if p.distance_to(ob["pos"]) < 0.5:
			return false
	var y0 := INF
	var lv := ""
	for x in juego.datos.get("suelos", []):
		if String(x["n"]) == sala:
			y0 = float(x["y"])
			lv = String(x["lv"])
	if y0 == INF:
		return true
	var esp := get_world_3d().direct_space_state
	var cam: GwCamino = juego.damian.camino if juego.damian else null
	var puerta := Vector3.INF
	for d in juego.puertas.puertas:
		if String(d["lv"]) == lv and sala in [String(d["lado_n"]), String(d["lado_menos_n"])] and (d["cerrojo"] as Dictionary).is_empty():
			puerta = Vector3(float(d["m"][0]), y0, float(d["m"][1]))
	var cs := CapsuleShape3D.new()
	cs.radius = 0.27
	cs.height = 1.5
	var qs := PhysicsShapeQueryParameters3D.new()
	qs.shape = cs
	qs.collision_mask = 1
	qs.exclude = [juego.player.get_rid()]
	for r in [0.7, 0.95, 1.15]:
		for k in 12:
			var o := Vector3(p.x + cos(k * TAU / 12.0) * r, y0, p.z + sin(k * TAU / 12.0) * r)
			qs.transform = Transform3D(Basis(), o + Vector3(0, 0.98, 0))
			if not esp.intersect_shape(qs, 1).is_empty():
				continue
			var ojos := o + Vector3(0, 1.6, 0)
			var hasta := p + Vector3(0, 0.06, 0)
			if not esp.intersect_ray(PhysicsRayQueryParameters3D.create(ojos, hasta, 1 | 8)).is_empty():
				continue
			if cam and cam.hay and puerta != Vector3.INF:
				var ru := cam.ruta(lv, puerta, o)
				if ru.is_empty() or ru[ru.size() - 1].distance_to(Vector2(o.x, o.z)) > 0.45:
					continue
			return true
	return false

func suelo(sala: String) -> Vector3:
	var s := {}
	for x in juego.datos.get("suelos", []):
		if String(x["n"]) == sala:
			s = x
	if s.is_empty():
		return Vector3.INF
	var l: Array = juego.terror._sitios_pared(s, 0.4)
	return l[_rng.randi() % l.size()][0] if not l.is_empty() else Vector3.INF

func poner_en(k: String, sala: String) -> bool:
	var p := sitio(sala)
	if p == Vector3.INF:
		return false
	return _dejar(k, p, sala)

## Tumbado donde se diga.
func _dejar(k: String, p: Vector3, sala := "", n := 0) -> bool:
	var m := modelo(k)
	if m == null:
		return false
	var raiz := Node3D.new()
	add_child(raiz)
	raiz.add_child(m)
	# el lado más fino, hacia arriba
	var c := GwPuertas._caja(raiz)
	var t := c.size
	if k != "balas":
		if t.x <= t.y and t.x <= t.z:
			m.rotation.z = PI / 2
		elif t.z <= t.y:
			m.rotation.x = PI / 2
	c = GwPuertas._caja(raiz)
	m.position -= Vector3(c.get_center().x, c.position.y, c.get_center().z)
	raiz.global_position = p + Vector3(0, 0.004, 0)
	raiz.rotation.y = _rng.randf() * TAU
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visibility_range_end = 16.0
	cosas.append({"k": k, "nodo": raiz, "p": p + Vector3(0, 0.05, 0), "sala": sala, "n": n})
	return true

# ================================================================================================== coger y cambiar
func puntos() -> Array:
	return cosas.map(func(c): return {"k": "arma", "c": c, "p": c["p"], "r": 2.1, "peso": 0.6, "txt": {"hacha": "COGER EL HACHA", "machete": "COGER EL MACHETE", "revolver": "COGER EL REVÓLVER", "balas": "COGER LAS BALAS"}[c["k"]]})

func coger(c: Dictionary) -> void:
	var k := String(c["k"])
	cosas.erase(c)
	(c["nodo"] as Node3D).queue_free()
	ZarekSonido.en(juego, "impacto_metal", c["p"], -10.0, 8.0, 1.3)
	match k:
		"balas":
			balas += 2
			juego.aviso("Dos balas.")
		"revolver":
			revolver = true
			balas += int(c["n"]) if int(c["n"]) > 0 else 2
			juego.aviso(String(TIPOS[k]["txt"]))
			empunar("revolver")
		_:
			if cuerpo != "":
				_dejar(cuerpo, (c["p"] as Vector3) - Vector3(0, 0.05, 0), String(c["sala"]))   # se cambia una por otra
			cuerpo = k
			juego.aviso(String(TIPOS[k]["txt"]))
			empunar(k)
	partida.consejo("armas", "Con ATACAR golpeas o disparas lo que tengas delante. No lo matas: lo paras. Tres heridas y se retira un rato.")
	partida.guardar()

func empunar(k: String) -> void:
	saca = k
	var mano = juego.evan.mano if juego.evan else null
	if mano == null:
		return
	if _nodo_rev:
		_nodo_rev.visible = k == "revolver"
	if k == "" or k == "revolver":
		mano.poner_arma("", null)
		if k == "revolver" and _nodo_rev == null:
			_montar_revolver(mano)
		_sube = 1.0
	else:
		mano.poner_arma(k, modelo(k))

func cambiar() -> void:
	var l := []
	if cuerpo != "":
		l.append(cuerpo)
	if revolver:
		l.append("revolver")
	l.append("")
	empunar(String(l[(l.find(saca) + 1) % l.size()]))
	ZarekSonido.en(juego, "impacto_tela", juego.player.camera.global_position, -14.0, 5.0, 1.3)

## Damian te las quita al capturarte: quedan en su taller.
func quitar_todo(p: Vector3) -> void:
	var i := 0
	for k in [cuerpo, "revolver" if revolver else ""]:
		if k == "":
			continue
		_dejar(k, p + Vector3(0.0, 0.0, 0.35 + 0.35 * i), "Taller de Damian", maxi(1, balas))
		i += 1
	if revolver:
		balas = 0
	cuerpo = ""
	revolver = false
	empunar("")

# ================================================================================================== atacar
func listo() -> bool:
	return saca != "" and _t_golpe < 0.0 and _t_recarga <= 0.0

func atacar() -> void:
	if not listo():
		return
	if saca == "revolver":
		_disparar()
		return
	var t: Dictionary = TIPOS[saca]
	var pl: AetherPlayerFP = juego.player
	if pl.stamina < float(t["cansa"]) * 0.6:
		juego.aviso("Sin aliento. No puedes levantar los brazos.")
		_t_recarga = 0.8
		return
	pl.stamina = maxf(0.0, pl.stamina - float(t["cansa"]))
	golpes += 1
	_t_golpe = 0.0
	_dado = false
	juego.evan.mano.accion("golpe", float(t["vel"]))
	ZarekSonido.en(juego, "gw_racha", pl.camera.global_position, -16.0, 5.0, 2.2)
var _dado := false

func _golpe_tick(delta: float) -> void:
	if _t_golpe < 0.0:
		return
	var t: Dictionary = TIPOS.get(saca, {})
	if t.is_empty() or saca == "revolver":
		_t_golpe = -1.0
		return
	_t_golpe += delta * 2.2 * float(t["vel"])     # el mismo reloj que la animación (en_mano.gd)
	if _t_golpe >= 0.46 and not _dado:
		_dado = true
		_impacto(t)
	if _t_golpe >= 1.0:
		_t_golpe = -1.0
		_t_recarga = 0.12

func _impacto(t: Dictionary) -> void:
	var cam: Camera3D = juego.player.camera
	var f := -cam.global_transform.basis.z
	var dm: GwDamian = juego.damian
	if dm and dm.visible and _al_alcance(dm.global_position, f, float(t["llega"])):
		if dm.herir("golpe", float(t["aturde"]), float(t["dano"])):
			dados += 1
			_sangre(dm.global_position + Vector3(0, 1.3, 0))
			ZarekSonido.en(juego, "carne", dm.global_position + Vector3(0, 1.3, 0), 2.0, 20.0, 0.85)
			juego.evan.mano.impacto()
			juego.player.shake(1.6)
			partida.vibrar(110, 0.8)
			return
	var ma: GwMadre = juego.madre
	if ma and ma.visible and _al_alcance(ma.global_position, f, float(t["llega"])):
		ZarekSonido.en(juego, "aliento", ma.global_position + Vector3(0, 1.4, 0), 0.0, 14.0, 0.6)
		partida.consejo("humo", "La hoja la atraviesa como si fuera humo. Con ella esto no sirve: luz.")
		return
	# la pared, un mueble, algo suelto
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + f * float(t["llega"]), 1 | GwFisica.CAPA)
	q.exclude = [juego.player.get_rid()]
	var h: Dictionary = juego.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty():
		return
	juego.evan.mano.impacto()
	partida.vibrar(60, 0.5)
	ZarekSonido.en(juego, "golpe_madera", h["position"], -2.0, 20.0, 1.2)
	if h["collider"] is RigidBody3D:
		(h["collider"] as RigidBody3D).apply_impulse(f * 4.0, h["position"] - (h["collider"] as Node3D).global_position)
	if dm:
		dm.oir(h["position"], 9.0)

func _al_alcance(p: Vector3, f: Vector3, lejos: float) -> bool:
	var o: Vector3 = juego.player.global_position
	var v := Vector3(p.x - o.x, 0, p.z - o.z)
	if v.length() > lejos or absf(p.y - o.y) > 1.3:
		return false
	var fh := Vector3(f.x, 0, f.z).normalized()
	return v.length() < 0.5 or fh.dot(v.normalized()) > 0.62

func _disparar() -> void:
	var cam: Camera3D = juego.player.camera
	if balas <= 0:
		ZarekSonido.en(juego, "pomo_cerrado", cam.global_position, -8.0, 6.0, 2.0)
		juego.aviso("Clic. No quedan balas.")
		_t_recarga = 0.7
		return
	balas -= 1
	golpes += 1
	_t_recarga = 1.0
	_retro = 1.0
	_t_destello = 0.08
	partida.vibrar(200, 1.0)
	juego.player.shake(2.4)
	ZarekSonido.en(juego, "disparo", cam.global_position - cam.global_transform.basis.z * 0.4, 6.0, 90.0, 1.12)
	var f := -cam.global_transform.basis.z
	if _nodo_rev and juego.evan:
		var pt := _nodo_rev.to_global(_boca)
		for k in 4:
			juego.evan.mano._humo(juego, pt + f * 0.05 * k, f * 0.6 + Vector3(0, 0.25, 0), 0.09 + 0.03 * k)
	var dm: GwDamian = juego.damian
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + f * 40.0, 1)
	q.exclude = [juego.player.get_rid()]
	var h: Dictionary = juego.get_world_3d().direct_space_state.intersect_ray(q)
	var tope := 40.0 if h.is_empty() else cam.global_position.distance_to(h["position"])
	if dm and dm.visible:
		# distancia de la línea de tiro al cuerpo (de los pies a la cabeza)
		var a := cam.global_position
		var pts := Geometry3D.get_closest_points_between_segments(a, a + f * tope, dm.global_position + Vector3(0, 0.3, 0), dm.global_position + Vector3(0, 1.85, 0))
		if (pts[0] as Vector3).distance_to(pts[1]) < 0.36:
			if dm.herir("caido", 5.0, 2.0):
				dados += 1
				_sangre(pts[1])
			return
	var ma: GwMadre = juego.madre
	if ma and ma.visible and _al_alcance(ma.global_position, f, 9.0):
		ma.fogonazo()      # el fogonazo sí la echa
	if not h.is_empty():
		ZarekSonido.en(juego, "impacto_metal", h["position"], 0.0, 24.0, 1.4)
	# lo oye todo el mundo
	if dm:
		dm.oir(juego.player.global_position, 60.0)

func _sangre(p: Vector3) -> void:
	var dm: GwDamian = juego.damian
	for i in 3:
		partida._mancha(dm.global_position + Vector3(_rng.randf_range(-0.5, 0.5), 0.2, _rng.randf_range(-0.5, 0.5)))
	var ps := CPUParticles3D.new()
	ps.one_shot = true
	ps.amount = 14
	ps.lifetime = 0.55
	ps.explosiveness = 0.95
	ps.direction = (juego.player.camera.global_position - p).normalized() + Vector3(0, 0.6, 0)
	ps.spread = 45.0
	ps.initial_velocity_min = 1.0
	ps.initial_velocity_max = 2.6
	ps.scale_amount_min = 0.5
	ps.scale_amount_max = 1.4
	var qm := QuadMesh.new()
	qm.size = Vector2(0.025, 0.025)
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.32, 0.015, 0.01)
	mt.roughness = 0.4
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qm.material = mt
	ps.mesh = qm
	juego.add_child(ps)
	ps.global_position = p
	ps.emitting = true
	get_tree().create_timer(1.2, false).timeout.connect(ps.queue_free)

# ================================================================================================== el revólver en la mano
var _boca := Vector3(0, 0, -0.2)
const REV_P := Vector3(0.24, -0.2, -0.52)
func _montar_revolver(mano) -> void:
	var m := modelo("revolver")
	if m == null:
		return
	_nodo_rev = Node3D.new()
	mano.raiz.add_child(_nodo_rev)
	var giro := Node3D.new()
	_nodo_rev.add_child(giro)
	giro.add_child(m)
	# el cañón (lo más largo del modelo) hacia delante; el lado de la empuñadura, el que más baja
	var c := GwPuertas._caja(giro)
	if c.size.x >= c.size.z:
		var pts := ZarekMango._vertices(giro)
		var izq := 0.0
		var der := 0.0
		var cx := c.get_center().x
		for v in pts:
			if v.y < c.position.y + c.size.y * 0.3:
				if v.x < cx:
					izq += 1.0
				else:
					der += 1.0
		giro.rotation.y = PI / 2 if izq > der else -PI / 2      # la empuñadura, detrás (+Z)
	c = GwPuertas._caja(_nodo_rev)
	giro.position -= c.get_center()
	_boca = Vector3(0, c.size.y * 0.32, -c.size.z * 0.5)
	mano._capa(_nodo_rev)
	_destello = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.26, 0.26)
	_destello.mesh = q
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mt.albedo_texture = ZarekEnMano._textura_fogonazo()
	mt.albedo_color = Color(1.0, 0.8, 0.5)
	mt.no_depth_test = true
	mt.disable_fog = true
	_destello.material_override = mt
	_destello.layers = 1 << 19
	_destello.position = _boca + Vector3(0, 0, -0.06)
	_destello.visible = false
	_nodo_rev.add_child(_destello)
	_luz = OmniLight3D.new()
	_luz.light_color = Color(1.0, 0.72, 0.38)
	_luz.light_energy = 7.0
	_luz.omni_range = 9.0
	_luz.shadow_enabled = false
	_luz.position = _boca
	_luz.visible = false
	_nodo_rev.add_child(_luz)

## Lo llama partida.gd cada fotograma de juego.
func tick(delta: float) -> void:
	_t_recarga = maxf(0.0, _t_recarga - delta)
	_golpe_tick(delta)
	_retro = move_toward(_retro, 0.0, delta * 3.0)
	_sube = move_toward(_sube, 0.0, delta * 3.0)
	_t_destello = maxf(0.0, _t_destello - delta)
	if _nodo_rev and _nodo_rev.visible and juego.evan:
		var mano = juego.evan.mano
		var bob: Vector3 = mano._bob
		var ab := ease(_sube, 1.8)
		_nodo_rev.position = REV_P + bob + Vector3(0.04, -0.3, 0.1) * maxf(ab, mano._rk) + Vector3(0, 0.03, 0.1) * _retro
		_nodo_rev.rotation = Vector3(0.55 * _retro - 0.9 * ab, 0.05, 0.0)
		_destello.visible = _t_destello > 0.0
		_luz.visible = _t_destello > 0.0
	_lanzados()

## Algo lanzado que le da en el cuerpo.
func _lanzados() -> void:
	var fi: GwFisica = juego.fisica
	var dm: GwDamian = juego.damian
	if fi == null or dm == null or not dm.visible or fi.ultimo_lanzado == null:
		return
	if not is_instance_valid(fi.ultimo_lanzado) or Time.get_ticks_msec() - fi.t_lanzado > 1600:
		fi.ultimo_lanzado = null
		return
	var rb: RigidBody3D = fi.ultimo_lanzado
	var v := rb.global_position - dm.global_position
	if Vector2(v.x, v.z).length() < 0.62 and v.y > 0.1 and v.y < 2.0 and rb.linear_velocity.length() > 2.2:
		if dm.herir("golpe", 1.0 + minf(1.2, rb.mass * 0.15), 0.2 + minf(0.5, rb.mass * 0.06)):
			partida.vibrar(70, 0.5)
			dados += 1
		rb.linear_velocity = -rb.linear_velocity * 0.25 + Vector3(0, 0.8, 0)
		fi.ultimo_lanzado = null

# ================================================================================================== guardado
func estado() -> Dictionary:
	return {"cuerpo": cuerpo, "revolver": revolver, "balas": balas, "quedan": cosas.map(func(c): return [c["k"], c["sala"]])}

func aplicar(s: Dictionary) -> void:
	if s.is_empty():
		return
	for c in cosas:
		(c["nodo"] as Node3D).queue_free()
	cosas.clear()
	for q in s.get("quedan", []):
		if not poner_en(String(q[0]), String(q[1])):
			poner_en(String(q[0]), "Lavadero")
	cuerpo = String(s.get("cuerpo", ""))
	revolver = bool(s.get("revolver", false))
	balas = int(s.get("balas", 0))
	empunar(cuerpo if cuerpo != "" else ("revolver" if revolver else ""))
