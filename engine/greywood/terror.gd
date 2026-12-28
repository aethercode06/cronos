extends Node3D
class_name GwTerror
## El miedo de GREYWOOD. Reglas de la casa: nada porque sí, pocas cosas y bien hechas, y silencio antes.
## - Cada suceso de la casa pasa UNA vez por noche (`_ultimo`), con 70-150 s entre uno y otro, y antes la casa se calla
##   unos segundos (a veces se calla y no pasa nada). Lo que sí se repite no es al azar: viene de ella (madre.gd), de su
##   presencia (entidad.gd), de la silla (silla.gd) y de lo que ven las muñecas.
## - Las muñecas son sus ojos: si una te mira un rato de cerca, ella toca la campanilla y Damian va a donde estabas. Se
##   giran contra la pared (USAR).
## - MIEDO (0-100): sube dentro de la casa con el tiempo, a oscuras, bajo tierra, con cada cosa de la historia que
##   encuentras, cuando la madre aparece o Damian te persigue; baja fuera y en las salas con luz.
## - FASES: calma (casi nada: un ruido, algo que cae) → inquietud (huellas mojadas que vienen hacia ti, escritos
##   que aparecen en la pared que no mirabas, la puerta que se cierra detrás, muñecas que te miran, una bombilla que
##   revienta, el teléfono que suena sin línea, una nana) → acecho (la linterna falla, el aliento se te congela,
##   golpes que te siguen por las paredes, algo detrás de ti al darte la vuelta) → CLÍMAX (se apaga todo, corren
##   hacia ti en la oscuridad y, cuando vuelve la luz, la tienes delante) → respiro (un rato sin nada).
## - La madre aparece más cuanto más alto está el miedo; en la calma no sale.
## - El posprocesado (zarek/post.gdshader, «miedo») tiembla, se enrojece y respira con la tensión.
## GW_SIN=terror lo quita; GW_SUCESO=<nombre> fuerza uno a los 3 s (huellas, escritura, linterna, frio, bombilla,
## telefono, nana, golpes_siguen, grifo, munecas, detras, puerta_detras, susurro, climax).

const MUNECA := "res://zarek/objetos/t_mu_polly.glb"
const TELEFONO := "res://zarek/objetos/d_telefono_viejo.glb"
const ESCRITOS := ["HAS CENADO", "SOIS CINCO", "TE VE", "ELLA NO ES ELLA", "CIEN", "SIÉNTATE"]
const SALAS_MUNECA := ["Antigua habitación de Damian", "Buhardilla", "Habitación de los padres", "Dormitorio de invitados"]
const SALAS_TELEFONO := ["Oficina del padre", "Vestíbulo y escalera principal", "Pasillo de la segunda planta"]
const SALAS_AGUA := ["Baño", "Aseo", "Cocina", "Lavadero", "Baño de los padres", "Baño principal"]
const FASE_NOMBRE := ["calma", "inquietud", "acecho", "clímax"]

var juego: Node
var miedo := 0.0
var fase := 0
var hechos: Array = []         # sucesos que han pasado, en orden
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _t_ev := 11.0     # la casa se nota desde que entras
var _respiro := 0.0
var _pico := 0.0               # golpe de miedo que se apaga solo (posprocesado)
var _ultimo := {}              # suceso → _t de la última vez
var _llevo_antes := 0
var _leidas_antes := 0
var _madre_antes := false
var _persigue_antes := false
var _forzado := ""
var _t_forzado := 3.0

# muñecas: {nodo, sala, visto (s sin ser vistas), cambio (giró sin que miraras), sitios: [Vector3]}
var munecas: Array = []
# teléfono
var telefono: Node3D = null
var _sonando := 0.0
var _t_ring := 0.0
var _contestado := false
# huellas que se acercan
var _huellas: Array = []       # {nodo, t}
var _huella_mesh: QuadMesh
var _huella_mat: StandardMaterial3D
var _cola_huellas: Array = []  # {pos, rot, t}
# escritos
var _escritos_puestos := 0
var ultimo_sitio := Vector3.INF   # dónde fue lo último (para las fotos de prueba)
# aparición al darte la vuelta
var _figura: Node3D = null
var _t_figura := 0.0
var _yaws: Array = []          # [t, yaw]
# puertas cruzadas: [puerta, t]
var _cruzada: Array = []
# aliento helado
var _vaho: GPUParticles3D = null
var _t_frio := 0.0
# golpes que te siguen
var _golpes_quedan := 0
var _t_golpe := 0.0
# nana
var _nana: AudioStreamPlayer3D = null
var _nana_caja: Node3D = null
var _t_nana := 0.0
# clímax
var _climax_t := -1.0

func construir(j: Node) -> void:
	juego = j
	_rng.randomize()
	_forzado = OS.get_environment("GW_SUCESO")
	if juego.vida:
		juego.vida.dirigido = true
	_huella_mesh = QuadMesh.new()
	_huella_mesh.size = Vector2(0.15, 0.34)
	_huella_mesh.orientation = PlaneMesh.FACE_Y
	_huella_mat = StandardMaterial3D.new()
	if ResourceLoader.exists("res://greywood/texturas/huella_barro.png"):
		_huella_mat.albedo_texture = load("res://greywood/texturas/huella_barro.png")
	# barro mojado: oscuro y con brillo (encima de las alfombras, que no chocan)
	# barro mojado (la textura ya es marrón oscura): con brillo, para que se vea venir
	_huella_mat.albedo_color = Color(0.85, 0.8, 0.75, 1.0)
	_huella_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_huella_mat.roughness = 0.2
	_huella_mat.metallic_specular = 0.8
	_huella_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_poner_munecas()
	_poner_telefono()
	_poner_cosas()
	print("GW terror: %d muñecas · teléfono %s · %d cosas nuevas" % [munecas.size(), telefono != null, cosas])
	if OS.get_environment("GW_VER_TERROR") != "":
		for m in munecas:
			print("  muñeca %s %s" % [m["sala"], (m["nodo"] as Node3D).global_position])
		if telefono:
			print("  teléfono %s %s" % [telefono.get_meta("sala"), telefono.global_position])

# cosas que cuentan quién vive aquí: [modelo, sala, encima|suelo, sonido, rompible, kg]
const COSAS := [
	["o_cuchillo_sangre", "Cocina", "encima", "impacto_metal", false, 0.3],
	["o_cenicero", "Oficina del padre", "encima", "impacto_metal", false, 0.6],
	["o_llave_vieja", "Habitación de los padres", "encima", "impacto_metal", false, 0.05],
	["o_botiquin", "Baño principal", "encima", "impacto_metal", false, 1.2],
	["o_caja_herramientas", "Taller de Damian", "encima", "impacto_metal", false, 7.0],
	["o_llave_ruedas", "Taller de Damian", "encima", "impacto_metal", false, 2.5],
	["o_bidon", "Taller de Damian", "suelo", "impacto_metal", false, 6.0],
	["o_bidon", "Instalaciones", "suelo", "impacto_metal", false, 6.0],
	["o_cenicero", "Salón", "encima", "impacto_metal", false, 0.6],
	["o_vaso_cafe", "Cocina", "encima", "impacto_tela", false, 0.1],
]
var cosas := 0

func _poner_cosas() -> void:
	for c0 in COSAS:
		for intento in 12:
			if _pon_cosa(c0):
				break

func _pon_cosa(c: Array) -> bool:
	var ruta := "res://greywood/objetos/%s.glb" % String(c[0])
	if not ResourceLoader.exists(ruta):
		return false
	var sitio := Vector3.INF
	if c[2] == "encima":
		sitio = _encima_de_algo(String(c[1]))
	if sitio == Vector3.INF:
		var s := _suelo_de(String(c[1]))
		if s.is_empty():
			return false
		var ps := _sitios_pared(s, 0.35)
		if ps.is_empty():
			return false
		sitio = ps[_rng.randi_range(0, ps.size() - 1)][0]
	if GwEscaleras.reservado(sitio):
		return false
	var n: Node3D = (load(ruta) as PackedScene).instantiate()
	juego.add_child(n)
	n.global_position = sitio + Vector3(0, 0.004, 0)
	# que no se meta en un muro ni en una puerta (como lo de GwDetalle)
	var bien := false
	for g in [_rng.randf_range(-PI, PI), 0.0, PI * 0.5, PI, PI * 1.5]:
		n.rotation.y = g
		if not GwDetalle.choca(n) and (juego.orden == null or juego.orden.cabe(GwOrden.de_nodo(n))):
			bien = true
			break
	if not bien:
		n.queue_free()
		return false
	if OS.get_environment("GW_VER_TERROR") != "":
		print("  cosa %s %s %s" % [c[0], c[1], n.global_position])
	if juego.fisica:
		juego.fisica.hacer_suelto(n, String(c[3]), bool(c[4]), float(c[5]))
	n.set_meta("azar", true)
	if n.get_parent() is RigidBody3D:
		n.get_parent().set_meta("azar", true)
	if juego.orden:
		juego.orden.mete(n)
	cosas += 1
	return true

## Un sitio libre encima de una mesa, cómoda, escritorio o banco de trabajo de esa sala.
func _encima_de_algo(sala: String) -> Vector3:
	if juego.interior == null:
		return Vector3.INF
	var esp := get_world_3d().direct_space_state
	var cands: Array = []
	for par in juego.interior.piezas_nodos:
		if not is_instance_valid(par[0]):
			continue
		var n: Node3D = par[0]
		if not is_instance_valid(n) or String(par[1].get("sala", "")) != sala:
			continue
		var m := String(par[1]["m"]).get_file().to_lower()
		for k in ["table", "desk", "commode", "nightstand", "counter", "workbench", "bench", "kitchen", "cabinet", "dresser", "mesa", "banco"]:
			if k in m:
				cands.append(n)
				break
	cands.shuffle()
	for n in cands:
		var ab := _caja_mundo(n)
		if ab.size.y < 0.4 or ab.size.y > 1.25 or sala == "Comedor" and "dining_table" in String(n.name).to_lower() + String(n.scene_file_path):      # la mesa de la cena ya está puesta: lo de más se metía entre los platos
			continue
		for k in 10:
			var p := ab.get_center() + Vector3(_rng.randf_range(-0.35, 0.35) * ab.size.x, 0.0, _rng.randf_range(-0.35, 0.35) * ab.size.z)
			p.y = ab.end.y + 0.4
			var h := _ray(p, p - Vector3(0, 0.7, 0), 1 | 8)
			if h.is_empty():
				continue
			var y: float = (h["position"] as Vector3).y
			if y < ab.end.y - 0.12 or y > ab.end.y + 0.05:
				continue
			# que no haya nada encima ya
			var sh := SphereShape3D.new()
			sh.radius = 0.07
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = sh
			q.transform = Transform3D(Basis(), (h["position"] as Vector3) + Vector3(0, 0.1, 0))
			q.collision_mask = 1 | 8
			if not esp.intersect_shape(q, 1).is_empty():
				continue
			if juego.lleno and juego.lleno.ocupado(h["position"]) or (h["position"] as Vector3).distance_to(GwRelato.MESA_SEG) < 0.75:      # ahí va la cizalla
				continue
			if juego.orden and not juego.orden.hueco((h["position"] as Vector3), 0.09, 0.16):
				continue
			return h["position"]
	return Vector3.INF

# ================================================================== montaje
func _salas() -> Array:
	return juego.datos.get("suelos", [])

func _suelo_de(nombre: String) -> Dictionary:
	for s in _salas():
		if String(s["n"]) == nombre:
			return s
	return {}

func _centro(s: Dictionary) -> Vector3:
	var c := Vector3.ZERO
	for q in s["p"]:
		c += Vector3(float(q[0]), 0.0, float(q[1]))
	c /= float((s["p"] as Array).size())
	c.y = float(s["y"])
	return c

func _ray(a: Vector3, b: Vector3, mask := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask)
	if juego.player:
		q.exclude = [juego.player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)

## Sitios contra la pared de una sala: rayos desde el centro hacia fuera; delante de la pared, mirando al centro.
func _sitios_pared(s: Dictionary, separa := 0.28) -> Array:
	var c := _centro(s) + Vector3(0, 0.3, 0)
	var res: Array = []
	for k in 12:
		var dir := Vector3(cos(k * TAU / 12.0), 0.0, sin(k * TAU / 12.0))
		var h := _ray(c, c + dir * 9.0)
		if h.is_empty():
			continue
		var p: Vector3 = h["position"] - dir * separa
		if p.distance_to(c) < 0.8:
			continue
		# libre (sin muebles) a la altura de una muñeca sentada
		var hueco := _ray(p + Vector3(0, 0.15, 0) - dir * 0.25, p + Vector3(0, 0.15, 0) + dir * 0.2, 1 | 8)
		if not hueco.is_empty() and (hueco["position"] as Vector3).distance_to(h["position"]) > 0.12:
			continue
		var abajo := _ray(p + Vector3(0, 0.4, 0), p - Vector3(0, 0.6, 0))
		if abajo.is_empty() or GwEscaleras.reservado(abajo["position"]):
			continue
		if juego.lleno and juego.lleno.ocupado(abajo["position"], 0.2):
			continue
		res.append([abajo["position"], atan2(-dir.x, -dir.z)])
	return res

func _poner_munecas() -> void:
	if not ResourceLoader.exists(MUNECA):
		return
	var ps := load(MUNECA) as PackedScene
	for nombre in SALAS_MUNECA:
		var s := _suelo_de(nombre)
		if s.is_empty():
			continue
		var sitios := _sitios_pared(s)
		if sitios.is_empty():
			continue
		sitios.shuffle()
		var n: Node3D = ps.instantiate()
		add_child(n)
		ZarekMateriales.arreglar(n)
		n.global_position = sitios[0][0]
		n.rotation.y = float(sitios[0][1])
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).visibility_range_end = 22.0
		munecas.append({"nodo": n, "sala": nombre, "oculta": 0.0, "cambio": false, "sitios": sitios, "t_ult": -99.0})

func _poner_telefono() -> void:
	if not ResourceLoader.exists(TELEFONO) or juego.interior == null:
		return
	# encima de una mesa, cómoda o escritorio de una de esas salas
	for nombre in SALAS_TELEFONO:
		for par in juego.interior.piezas_nodos:
			var n: Node3D = par[0]
			var p: Dictionary = par[1]
			if String(p.get("sala", "")) != nombre or not is_instance_valid(n):
				continue
			var m := String(p["m"]).get_file().to_lower()
			if not ("desk" in m or "table" in m or "commode" in m or "nightstand" in m or "cabinet" in m):
				continue
			var ab := _caja_mundo(n)
			if ab.size.y < 0.55 or ab.size.y > 1.2:
				continue
			for k in 16:
				var off := Vector3(_rng.randf_range(-0.3, 0.3) * ab.size.x, 0, _rng.randf_range(-0.3, 0.3) * ab.size.z)
				var arriba := ab.get_center() + off + Vector3(0, ab.size.y * 0.5 + 0.4, 0)
				var h := _ray(arriba, arriba - Vector3(0, 0.6, 0), 1 | 8)
				if h.is_empty() or absf((h["position"] as Vector3).y - ab.end.y) > 0.08 or (juego.orden and not juego.orden.hueco(h["position"], 0.15, 0.22)):
					continue
				telefono = (load(TELEFONO) as PackedScene).instantiate()
				add_child(telefono)
				telefono.global_position = h["position"]
				var d: Vector3 = _centro(_suelo_de(nombre)) - telefono.global_position
				telefono.rotation.y = atan2(d.x, d.z) + _rng.randf_range(-0.4, 0.4)
				telefono.set_meta("sala", nombre)
				return

func _caja_mundo(n: Node3D) -> AABB:
	var ab := AABB()
	var primero := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null:
			continue
		var b := g.global_transform * g.mesh.get_aabb()
		ab = b if primero else ab.merge(b)
		primero = false
	return ab

# ================================================================== cada fotograma
func tick(delta: float, dentro: bool, sala: String) -> void:
	_t += delta
	var pl: AetherPlayerFP = juego.player
	var cam := pl.camera
	_medir(delta, dentro, sala)
	_munecas_tick(delta, cam)
	_telefono_tick(delta)
	_huellas_tick(delta)
	_figura_tick(delta)
	_frio_tick(delta)
	_golpes_tick(delta)
	_nana_tick(delta)
	_climax_tick(delta)
	_vueltas(cam)
	_puertas_tick(pl.global_position)
	# posprocesado: respira con el miedo y salta con los sustos
	_pico = maxf(0.0, _pico - delta * 0.35)
	if juego.post_mat:
		var ent: float = juego.entidad.cerca * 0.22 if juego.entidad else 0.0
		juego.post_mat.set_shader_parameter("miedo", clampf(miedo / 100.0 * 0.32 + _pico + ent, 0.0, 0.85))
	# la madre: en la calma no sale; en el acecho, antes
	if juego.madre and not juego.madre.activa:
		if miedo < 12.0:
			juego.madre.t_espera = maxf(juego.madre.t_espera, 12.0)
		elif fase >= 2 and juego.madre.t_espera > 35.0:
			juego.madre.t_espera = 35.0
	# sucesos
	if _forzado != "":
		_t_forzado -= delta
		if _t_forzado <= 0.0:
			var f := _forzado
			_forzado = ""
			print("GW terror forzado: %s %s" % [f, hacer(f)])
		return
	if not dentro or _climax_t >= 0.0:
		return
	if _respiro > 0.0:
		_respiro -= delta
		return
	_t_ev -= delta
	if _t_ev > 0.0:
		return
	if en_historia():
		# en la historia lo que asusta son ellos dos, que están de verdad en algún sitio: la casa sola hace pocas cosas, una vez
		# cada una y nunca imita sus pasos ni su figura
		if _calmo():
			_t_ev = 20.0
			return
		var li: Array = ["triciclo", "mecedora", "pelota", "silla", "cajones", "platos", "cuadros", "bicicleta", "silla_ruedas", "grifo", "caer", "huellas"].filter(func(x): return not hechos.has(x))
		var va := li.slice(0, 4)
		va.shuffle()
		for s in va:
			if hacer(s):
				break
		_t_ev = _rng.randf_range(210.0, 330.0)
		return
	if fase >= 3:
		hacer("climax")
		return
	# silencio antes. Una de cada cuatro veces, solo el silencio
	if not _callando:
		_callando = true
		_t_ev = _rng.randf_range(4.0, 6.5)
		if juego.ambiente and not _calmo():
			juego.ambiente.callar(_t_ev + 1.0)
		return
	_callando = false
	if _rng.randf() < 0.25 and hechos.size() > 1:
		_t_ev = _rng.randf_range(35.0, 60.0)
		return
	var lista := _lista()
	lista.shuffle()
	# una de cada dos veces, algo de la casa se mueve solo (paranormal.gd); lo primero que pasa, el triciclo
	if juego.paranormal and not (juego.damian and juego.damian.estado == GwDamian.S.PERSIGUE):
		var solos: Array = (GwParanormal.SUAVES if fase == 0 else GwParanormal.ACTOS).duplicate()
		solos.shuffle()
		if juego.paranormal.hechos.is_empty():
			solos.push_front("triciclo")
		_toca_solo = not _toca_solo
		lista = solos + lista if _toca_solo else lista + solos
	for s in lista:
		if _ultimo.has(s) or _calmo():
			continue
		if hacer(s):
			break
	_t_ev = [_rng.randf_range(70.0, 110.0), _rng.randf_range(80.0, 130.0), _rng.randf_range(65.0, 110.0)][mini(fase, 2)]

func en_historia() -> bool:
	return juego.partida != null and juego.partida.jugando and juego.partida.relato != null and juego.partida.relato.activa and not juego.autotest

var _toca_solo := false
var _callando := false
## Con Damian o ella encima, o a punto, la casa no añade nada.
func _calmo() -> bool:
	if juego.damian and juego.damian.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.REVISA, GwDamian.S.ROMPE]:
		return true
	if juego.madre and juego.madre.suelta and juego.madre.caza != GwMadre.C.FUERA:
		return true
	return juego.partida != null and (juego.partida.preso or juego.partida.relato.ocupado())
func _lista() -> Array:
	# lo que hace dudar primero; lo que ya no tiene explicación, después
	var l := ["pasos", "mecedora", "grifo", "puerta_detras"]
	if fase >= 1:
		l += ["huellas", "escritura", "telefono", "sombra", "caer"]
	if fase >= 2:
		l += ["golpes_siguen", "detras", "frio"]
	return l

## Cómo sube y baja el miedo.
func _medir(delta: float, dentro: bool, sala: String) -> void:
	var sube := 0.0
	if dentro:
		# hasta la inquietud se llega enseguida; de ahí en adelante, despacio
		sube += 0.5 if miedo < 28.0 else 0.24
		var bajo: bool = juego.player.global_position.y < -1.0
		if bajo:
			sube += 0.2
		var amb: float = juego.interior.ambiente_de(sala) if juego.interior else 0.5
		if amb >= 0.7:
			sube -= 0.3 if miedo > 30.0 else 0.15      # con la luz de la sala dada, se respira un poco
		elif not juego.flash.visible:
			sube += 0.25      # a oscuras y sin linterna
	else:
		sube -= 0.35
	if _respiro > 0.0:
		sube = minf(sube, -0.4)
	miedo = clampf(miedo + sube * delta, 0.0, 100.0)
	# lo que pasa en la historia
	var h = juego.historia
	if h:
		if h.llevo.size() > _llevo_antes:
			subir(6.0 * (h.llevo.size() - _llevo_antes))
		if h.leidas.size() > _leidas_antes:
			subir(4.0 * (h.leidas.size() - _leidas_antes))
		_llevo_antes = h.llevo.size()
		_leidas_antes = h.leidas.size()
	if juego.madre:
		if juego.madre.activa and not _madre_antes:
			subir(10.0)
		_madre_antes = juego.madre.activa
	if juego.damian:
		var persigue: bool = juego.damian.estado == GwDamian.S.PERSIGUE
		if persigue and not _persigue_antes:
			subir(8.0)
		_persigue_antes = persigue
	var f := 0
	if miedo >= 85.0:
		f = 3
	elif miedo >= 55.0:
		f = 2
	elif miedo >= 25.0:
		f = 1
	if f != fase:
		print("GW terror: fase %s (miedo %.0f)" % [FASE_NOMBRE[f], miedo])
		fase = f

func subir(k: float) -> void:
	miedo = clampf(miedo + k, 0.0, 100.0)

## Un susto: el cuerpo de Evan, el posprocesado y el miedo.
func _susto(k: float) -> void:
	_pico = maxf(_pico, 0.35 * k)
	subir(5.0 * k)
	if juego.evan:
		juego.evan.asustar(k)

# ================================================================== sucesos
func hacer(s: String) -> bool:
	var pl: AetherPlayerFP = juego.player
	var cam := pl.camera
	var pos := pl.global_position
	var sala: String = juego.lbl_sala.text.get_slice(" · ", 0)
	var ok := false
	match s:
		"huellas": ok = _huellas_vienen(cam)
		"escritura": ok = _escribir(cam)
		"linterna": ok = linterna(_rng.randf_range(1.6, 3.2))
		"frio": ok = _frio()
		"bombilla": ok = _bombilla(pos)
		"telefono": ok = _llamar(pos)
		"nana": ok = _nana_empieza(pos)
		"golpes_siguen": ok = _golpes_empiezan()
		"grifo": ok = _grifo(pos)
		"munecas": ok = _munecas_giran(pos)
		"detras": ok = _detras(cam, true)
		"puerta_detras": ok = _cerrar_detras(true)
		"susurro": ok = _susurro(cam)
		"climax": ok = _climax_empieza()
		_:
			if juego.paranormal and s in GwParanormal.ACTOS:
				ok = juego.paranormal.hacer(s)
			elif juego.vida:
				ok = juego.vida._suceso(s, pos, cam, sala)
	if ok:
		_ultimo[s] = _t
		hechos.append(s)
		print("GW terror: %s (%s, miedo %.0f)" % [s, sala, miedo])
		if s in ["caer", "portazo", "sombra", "luces", "mecedora"]:
			_susto(0.5)
	return ok

func _susurro(cam: Camera3D) -> bool:
	# al oído, de un lado y del otro, muy bajo
	var lado := cam.global_transform.basis.x * (1.0 if _rng.randf() < 0.5 else -1.0)
	var o := cam.global_position
	ZarekSonido.en(self, "aliento", o + lado * 0.6, -14.0, 4.0, 0.7)
	get_tree().create_timer(1.3).timeout.connect(func():
		ZarekSonido.en(self, "madre_gime", o - lado * 2.5 - cam.global_transform.basis.z * -1.5, -20.0, 8.0, 0.8))
	return true

## La linterna falla: parpadea y se apaga un momento (lo hace greywood._linterna_tick).
func linterna(t: float) -> bool:
	if not juego.flash.visible:
		return false
	juego.falla_linterna = t
	_corto("zumbido", juego.player.camera.global_position + Vector3(0, -0.2, 0), -16.0, 3.0, 1.6, t)
	_susto(0.4)
	return true

## Un sonido que se corta a los t segundos (los de Zarek duran mucho: el zumbido, 12 s; la caja de música, 30 s).
func _corto(nombre: String, p: Vector3, db: float, alcance: float, tono: float, t: float) -> void:
	var s := ZarekSonido.en(self, nombre, p, db, alcance, tono)
	var w: WeakRef = weakref(s)
	get_tree().create_timer(t).timeout.connect(func():
		var x = w.get_ref()
		if x:
			x.stop()
			x.queue_free())

# ---------------------------------------------------------------- huellas mojadas que se acercan
func _huellas_vienen(cam: Camera3D) -> bool:
	var o: Vector3 = juego.player.global_position
	var f := -cam.global_transform.basis.z
	f.y = 0.0
	if f.length() < 0.2:
		return false
	f = f.normalized()
	for d in [6.5, 5.5, 4.5]:
		var a: Vector3 = o + f * d + Vector3(0, 0.5, 0)
		if not _ray(o + Vector3(0, 0.5, 0), a).is_empty():
			continue
		var pasos := int((d - 1.3) / 0.42)
		var lado := f.cross(Vector3.UP)
		var cola: Array = []
		var ok := true
		for i in pasos:
			var c: Vector3 = o + f * (d - i * 0.42) + lado * (0.09 if i % 2 == 0 else -0.09)
			var h := _ray(c + Vector3(0, 0.5, 0), c - Vector3(0, 0.6, 0))
			if h.is_empty() or absf((h["position"] as Vector3).y - o.y) > 0.25:
				ok = false
				break
			cola.append({"pos": (h["position"] as Vector3) + Vector3(0, 0.04, 0), "rot": atan2(-f.x, -f.z) + PI, "t": 0.6 + i * 0.62, "izq": i % 2 == 0})
		if ok and cola.size() >= 5:
			_cola_huellas = cola
			return true
	return false

func _huellas_tick(delta: float) -> void:
	for c in _cola_huellas:
		c["t"] = float(c["t"]) - delta
		if float(c["t"]) <= 0.0 and not c.has("hecha"):
			c["hecha"] = true
			var mi := MeshInstance3D.new()
			mi.mesh = _huella_mesh
			mi.material_override = _huella_mat.duplicate()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# pegado al suelo: el oclusor del suelo lo escondería
			mi.ignore_occlusion_culling = true
			add_child(mi)
			mi.global_position = c["pos"]
			mi.rotation.y = float(c["rot"])
			if not c["izq"]:
				mi.scale = Vector3(-1, 1, 1)
			_huellas.append({"nodo": mi, "t": 0.0})
			if OS.get_environment("GW_VER_TERROR") != "" and _huellas.size() <= 2:
				print("  huella en %s visible %s caja %s textura %s" % [mi.global_position, mi.is_visible_in_tree(), mi.get_aabb(), (mi.material_override as StandardMaterial3D).albedo_texture])
			ZarekSonido.en(self, "paso_agua", c["pos"], -14.0, 10.0, 0.8)
	if not _cola_huellas.is_empty() and _cola_huellas.back().has("hecha"):
		_cola_huellas.clear()
		_susto(0.8)
		ZarekSonido.en(self, "aliento", juego.player.camera.global_position - juego.player.camera.global_transform.basis.z * 0.9, -6.0, 5.0, 0.8)
	for i in range(_huellas.size() - 1, -1, -1):
		var hu: Dictionary = _huellas[i]
		hu["t"] = float(hu["t"]) + delta
		if float(hu["t"]) > 22.0:
			var mi: MeshInstance3D = hu["nodo"]
			var a := 1.0 - (float(hu["t"]) - 22.0) / 6.0
			if a <= 0.0:
				mi.queue_free()
				_huellas.remove_at(i)
			else:
				(mi.material_override as StandardMaterial3D).albedo_color.a = 0.85 * a

# ---------------------------------------------------------------- escritos en la pared que no mirabas
func _escribir(cam: Camera3D) -> bool:
	if _escritos_puestos >= ESCRITOS.size():
		return false
	var o := cam.global_position
	var f := -cam.global_transform.basis.z
	f.y = 0.0
	f = f.normalized()
	# detrás o a un lado: cuando te des la vuelta, estará ahí
	for ang in [PI, PI * 0.75, -PI * 0.75, PI * 0.55, -PI * 0.55]:
		var d := f.rotated(Vector3.UP, ang)
		var h := _ray(o, o + d * 5.0)
		if h.is_empty():
			continue
		var n: Vector3 = h["normal"]
		if absf(n.y) > 0.3 or (h["position"] as Vector3).distance_to(o) < 1.4:
			continue
		var tex_ruta := "res://greywood/texturas/escrito_%d.png" % _escritos_puestos
		if not ResourceLoader.exists(tex_ruta):
			return false
		var q := QuadMesh.new()
		q.size = Vector2(1.9, 0.95)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(tex_ruta)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.6
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# pegado a la pared: el oclusor de la pared lo escondería
		mi.ignore_occlusion_culling = true
		add_child(mi)
		var sep := float(OS.get_environment("GW_ESCRITO_SEP")) if OS.get_environment("GW_ESCRITO_SEP") != "" else 0.05
		# la cara que se ve de la pared queda unos centímetros por delante de su caja de choque
		var p: Vector3 = h["position"] + n * sep
		p.y = o.y - 0.15
		# como las pintadas de la historia: +Z del cuadro = la normal de la pared
		mi.global_basis = Basis(Vector3.UP.cross(n).normalized(), Vector3.UP, n)
		mi.global_position = p
		if OS.get_environment("GW_VER_TERROR") != "":
			print("  escrito %d en %s normal %s sobre %s a %.1f m" % [_escritos_puestos, p, n, h["collider"], (h["position"] as Vector3).distance_to(o)])
		_escritos_puestos += 1
		ultimo_sitio = p
		if OS.get_environment("GW_VER_TERROR") != "":
			print("  escrito visible %s textura %s capas %d" % [mi.is_visible_in_tree(), m.albedo_texture, mi.layers])
		ZarekSonido.en(self, "crujido", p, -18.0, 6.0, 1.4)
		return true
	return false

# ---------------------------------------------------------------- una bombilla revienta
func _bombilla(pos: Vector3) -> bool:
	if juego.interior == null:
		return false
	var mejor: Dictionary = {}
	var bd := 9.0
	for e in juego.interior.luces:
		if not e["elec"] or e["fundida"] or not juego.interior.encendida(e):
			continue
		var o: OmniLight3D = e["luz"]
		var d := o.global_position.distance_to(pos)
		if d < bd and absf(o.global_position.y - pos.y) < 3.0:
			bd = d
			mejor = e
	if mejor.is_empty():
		return false
	mejor["fundida"] = true
	var lp: Vector3 = (mejor["luz"] as OmniLight3D).global_position
	ZarekSonido.en(self, "rotura_vidrio", lp, 0.0, 22.0, 1.25)
	_corto("zumbido", lp, -4.0, 10.0, 2.0, 1.2)
	# un fogonazo azulado
	var fl := OmniLight3D.new()
	fl.light_color = Color(0.8, 0.9, 1.0)
	fl.light_energy = 6.0
	fl.omni_range = 6.0
	add_child(fl)
	fl.global_position = lp
	var tw := create_tween()
	tw.tween_property(fl, "light_energy", 0.0, 0.25)
	tw.tween_callback(fl.queue_free)
	juego.interior.aplicar_estado()
	_susto(0.7)
	return true

# ---------------------------------------------------------------- el teléfono sin línea
func _llamar(pos: Vector3) -> bool:
	if telefono == null or _sonando > 0.0:
		return false
	var d := telefono.global_position.distance_to(pos)
	if d < 4.0 or d > 26.0:
		return false
	_sonando = 16.0
	_t_ring = 0.0
	_contestado = false
	return true

func _telefono_tick(delta: float) -> void:
	if _sonando <= 0.0:
		return
	_sonando -= delta
	_t_ring -= delta
	if _t_ring <= 0.0 and _sonando > 1.0:
		_t_ring = 3.2
		ZarekSonido.en(self, "telefono", telefono.global_position + Vector3(0, 0.1, 0), -2.0, 30.0)

func buscar(cam: Camera3D) -> Dictionary:
	var fr := -cam.global_transform.basis.z
	for m in munecas:
		var q := (m["nodo"] as Node3D).global_position + Vector3(0, 0.2, 0) - cam.global_position
		if q.length() < 2.1 and fr.dot(q.normalized()) > 0.82 and not m.get("ciega", false):
			return {"s": q.length() * 1.05, "k": "muneca", "m": m}
	if telefono == null:
		return {}
	var o := cam.global_position
	var p := telefono.global_position + Vector3(0, 0.08, 0)
	var d := o.distance_to(p)
	if d > 1.9:
		return {}
	var dot := (-cam.global_transform.basis.z).dot((p - o).normalized())
	if dot < 0.85:
		return {}
	return {"s": d * (2.0 - dot), "k": "telefono"}

func texto(_o: Dictionary) -> String:
	if _o.get("k", "") == "muneca":
		return "GIRAR LA MUÑECA"
	return "CONTESTAR" if _sonando > 0.0 else "MIRAR"

func usar(_o: Dictionary) -> void:
	if _o.get("k", "") == "muneca":
		var mm: Dictionary = _o["m"]
		mm["ciega"] = true
		mm["ve"] = 0.0
		var nn: Node3D = mm["nodo"]
		create_tween().tween_property(nn, "rotation:y", nn.rotation.y + PI, 0.6).set_trans(Tween.TRANS_SINE)
		ZarekSonido.en(self, "impacto_tela", nn.global_position, -10.0, 8.0, 1.3)
		juego.aviso("De cara a la pared. Ahora no ve a nadie.")
		return
	if _sonando > 0.0:
		_sonando = 0.0
		_contestado = true
		var p := telefono.global_position + Vector3(0, 0.2, 0)
		var est: WeakRef = weakref(ZarekSonido.en(self, "estatica", p, -10.0, 6.0))
		get_tree().create_timer(1.6).timeout.connect(func():
			ZarekSonido.en(self, "aliento", p, -6.0, 5.0, 0.75))
		get_tree().create_timer(4.0).timeout.connect(func():
			_corto("caja_musica", p, -16.0, 5.0, 0.9, 3.4))
		get_tree().create_timer(7.5).timeout.connect(func():
			var e = est.get_ref()
			if e:
				e.stop()
			ZarekSonido.en(self, "interruptor", p, -6.0, 6.0, 0.6))
		juego.aviso("Al otro lado no hay nadie. Solo alguien que respira muy despacio.")
		_susto(0.6)
	else:
		juego.aviso("Un teléfono de los años cincuenta. El cable está arrancado de la pared hace mucho.")

# ---------------------------------------------------------------- la nana de una caja de música
func _nana_empieza(pos: Vector3) -> bool:
	if _nana != null or juego.interior == null:
		return false
	var cajas: Array = []
	for par in juego.interior.piezas_nodos:
		var n: Node3D = par[0]
		if is_instance_valid(n) and String(par[1]["m"]).ends_with("music_box_prop"):
			var d := n.global_position.distance_to(pos)
			if d > 6.0 and d < 24.0:
				cajas.append(n)
	if cajas.is_empty():
		return false
	_nana_caja = cajas[_rng.randi_range(0, cajas.size() - 1)]
	_nana = ZarekSonido.en(self, "caja_musica", _nana_caja.global_position + Vector3(0, 0.1, 0), -6.0, 26.0, 0.92)
	_t_nana = 0.0
	return _nana != null

func _nana_tick(delta: float) -> void:
	if _nana == null:
		return
	_t_nana += delta
	var cerca := is_instance_valid(_nana_caja) and _nana_caja.global_position.distance_to(juego.player.global_position) < 2.0
	if cerca or _t_nana > 30.0 or not is_instance_valid(_nana):
		if is_instance_valid(_nana):
			_nana.stop()
			_nana.queue_free()
		if cerca:
			# se corta de golpe al llegar
			_susto(0.5)
			ZarekSonido.en(self, "aliento", juego.player.camera.global_position + juego.player.camera.global_transform.basis.z * 1.2, -8.0, 5.0, 0.8)
		_nana = null

# ---------------------------------------------------------------- el grifo se abre solo
func _grifo(pos: Vector3) -> bool:
	for nombre in SALAS_AGUA:
		var s := _suelo_de(nombre)
		if s.is_empty():
			continue
		var c := _centro(s)
		var d := c.distance_to(pos)
		if d > 3.0 and d < 15.0:
			var g: WeakRef = weakref(ZarekSonido.en(self, "grifo", c + Vector3(0, 1.0, 0), -6.0, 18.0))
			get_tree().create_timer(_rng.randf_range(6.0, 9.0)).timeout.connect(func():
				var x = g.get_ref()
				if x:
					x.stop()
				ZarekSonido.en(self, "goteo", c + Vector3(0, 1.0, 0), -12.0, 10.0))
			return true
	return false

# ---------------------------------------------------------------- golpes en la pared que te siguen
func _golpes_empiezan() -> bool:
	_golpes_quedan = 3
	_t_golpe = 0.0
	return true

func _golpes_tick(delta: float) -> void:
	if _golpes_quedan <= 0:
		return
	_t_golpe -= delta
	if _t_golpe > 0.0:
		return
	_t_golpe = _rng.randf_range(2.2, 3.4)
	var cam: Camera3D = juego.player.camera
	var o := cam.global_position
	var mejor := Vector3.INF
	var bd := 99.0
	for k in 8:
		var d := Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0))
		var h := _ray(o, o + d * 3.5)
		if not h.is_empty():
			var dd := (h["position"] as Vector3).distance_to(o)
			# cada vez más cerca
			if dd < bd and dd > 0.6:
				bd = dd
				mejor = h["position"]
	_golpes_quedan -= 1
	if mejor != Vector3.INF:
		ZarekSonido.en(self, "golpes", mejor, -2.0 - _golpes_quedan * 3.0, 14.0, 0.9)
		if _golpes_quedan == 0:
			_susto(0.6)

# ---------------------------------------------------------------- aliento helado
func _frio() -> bool:
	if _vaho == null:
		_vaho = GPUParticles3D.new()
		_vaho.amount = 14
		_vaho.lifetime = 1.6
		_vaho.one_shot = false
		_vaho.emitting = false
		_vaho.local_coords = false
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0, 0.3, -1)
		pm.spread = 18.0
		pm.initial_velocity_min = 0.25
		pm.initial_velocity_max = 0.45
		pm.gravity = Vector3(0, 0.05, 0)
		pm.scale_min = 0.6
		pm.scale_max = 1.3
		var cr := Curve.new()
		cr.add_point(Vector2(0, 0.3))
		cr.add_point(Vector2(1, 1.6))
		var ct := CurveTexture.new()
		ct.curve = cr
		pm.scale_curve = ct
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 0.22))
		gr.set_color(1, Color(1, 1, 1, 0.0))
		var gt := GradientTexture1D.new()
		gt.gradient = gr
		pm.color_ramp = gt
		_vaho.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.16, 0.16)
		var m := StandardMaterial3D.new()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		var g2 := GradientTexture2D.new()
		var gr2 := Gradient.new()
		gr2.set_color(0, Color(1, 1, 1, 0.8))
		gr2.set_color(1, Color(1, 1, 1, 0.0))
		g2.gradient = gr2
		g2.fill = GradientTexture2D.FILL_RADIAL
		g2.fill_from = Vector2(0.5, 0.5)
		g2.fill_to = Vector2(0.5, 0.0)
		m.albedo_texture = g2
		q.material = m
		_vaho.draw_pass_1 = q
		juego.player.camera.add_child(_vaho)
		_vaho.position = Vector3(0, -0.1, -0.18)
		_vaho.layers = 1
	_t_frio = 9.0
	ZarekSonido.en(self, "aliento", juego.player.camera.global_position + Vector3(0, -0.1, 0), -12.0, 4.0, 0.9)
	return true

func _frio_tick(delta: float) -> void:
	if _vaho == null:
		return
	if _t_frio > 0.0:
		_t_frio -= delta
		# vaho a cada respiración
		_vaho.emitting = fmod(_t_frio, 2.3) > 1.6
		_pico = maxf(_pico, 0.12)
	else:
		_vaho.emitting = false

# ---------------------------------------------------------------- muñecas que te miran
func _visible(p: Vector3, cam: Camera3D) -> bool:
	if not cam.is_position_in_frustum(p):
		return false
	return _ray(cam.global_position, p, 1).is_empty()

func _munecas_tick(delta: float, cam: Camera3D) -> void:
	for m in munecas:
		var n: Node3D = m["nodo"]
		var p := n.global_position + Vector3(0, 0.25, 0)
		var d := p.distance_to(cam.global_position)
		if d > 16.0:
			continue
		var libre: bool = _ray(cam.global_position, p, 1).is_empty()
		# sus ojos: si te tiene delante, cerca y con la cara hacia ti, te ve ella
		if not m.get("ciega", false) and libre and d < 5.5 and juego.historia.escondido.is_empty():
			var f := n.global_transform.basis.z
			var v := (cam.global_position - p).normalized()
			if f.dot(v) > 0.72:
				m["ve"] = float(m.get("ve", 0.0)) + delta
			if float(m.get("ve", 0.0)) > 5.0 and _t - _t_vista > 150.0 and not _calmo():
				m["ve"] = 0.0
				_t_vista = _t
				if juego.partida and not juego.partida.explorar:
					if juego.damian:
						juego.damian.llamar(cam.global_position - Vector3(0, 1.5, 0))
					juego.partida.consejo("munecas", "La muñeca te miraba. Ella ve por sus ojos, y él ya viene. Gíralas contra la pared.")
		if _visible(p, cam):
			if m["cambio"] and d < 9.0:
				# la ves después de que se moviera
				m["cambio"] = false
				_susto(0.6)
				ZarekSonido.en(self, "crujido", p, -16.0, 6.0, 1.5)
			m["oculta"] = 0.0
		else:
			m["oculta"] = float(m["oculta"]) + delta
			# se giran solas hacia ti cuando no las miras (las que has puesto contra la pared, no)
			if fase >= 1 and not m.get("ciega", false) and float(m["oculta"]) > 2.0 and not m["cambio"] and _t - float(m["t_ult"]) > 60.0 and d < 10.0:
				_girar(m, cam)
var _t_vista := -200.0

func _girar(m: Dictionary, cam: Camera3D) -> void:
	var n: Node3D = m["nodo"]
	if _rng.randf() < 0.35 and (m["sitios"] as Array).size() > 1:
		# o cambia de sitio en la sala
		var s: Array = (m["sitios"] as Array)[_rng.randi_range(0, (m["sitios"] as Array).size() - 1)]
		if not _visible((s[0] as Vector3) + Vector3(0, 0.25, 0), cam):
			n.global_position = s[0]
	var dd := cam.global_position - n.global_position
	n.rotation.y = atan2(dd.x, dd.z)
	m["cambio"] = true
	m["t_ult"] = _t

func _munecas_giran(pos: Vector3) -> bool:
	var cam: Camera3D = juego.player.camera
	for m in munecas:
		var n: Node3D = m["nodo"]
		if n.global_position.distance_to(pos) < 12.0 and not _visible(n.global_position + Vector3(0, 0.25, 0), cam):
			_girar(m, cam)
			return true
	return false

# ---------------------------------------------------------------- algo detrás de ti al darte la vuelta
func _vueltas(cam: Camera3D) -> void:
	var yaw: float = juego.player.yaw if "yaw" in juego.player else cam.global_rotation.y
	_yaws.append([_t, yaw])
	while _yaws.size() > 2 and _t - float(_yaws[0][0]) > 0.55:
		_yaws.pop_front()
	if fase < 2 or _figura_visible() or _t - float(_ultimo.get("detras", -999.0)) < 75.0:
		return
	var giro := absf(wrapf(yaw - float(_yaws[0][1]), -PI, PI))
	if giro > 2.3 and _rng.randf() < 0.5:
		_yaws.clear()
		if _detras(cam, false):
			_ultimo["detras"] = _t
			hechos.append("detras")
			print("GW terror: detras (al darte la vuelta)")

func _figura_visible() -> bool:
	return _figura != null and _figura.visible

func _detras(cam: Camera3D, forzado: bool) -> bool:
	if juego.madre and juego.madre.vive:
		return false      # ella es una sola y está en su sitio
	if _figura == null:
		_figura = GwMadreModelo.figura()
		add_child(_figura)
		_figura.visible = false
	var o := cam.global_position
	var f := -cam.global_transform.basis.z
	if forzado:
		f = -f    # forzado (pruebas): detrás, como si te dieras la vuelta
	f.y = 0.0
	f = f.normalized()
	for d in [2.1, 2.6, 1.7]:
		var p: Vector3 = o + f * d
		if not _ray(o, p + Vector3(0, -0.2, 0)).is_empty():
			continue
		var h := _ray(p, p - Vector3(0, 2.6, 0))
		if h.is_empty():
			continue
		_figura.global_position = h["position"]
		var dd := o - _figura.global_position
		_figura.rotation.y = atan2(dd.x, dd.z)
		_figura.visible = true
		var mo := _figura as GwMadreModelo
		mo.haz("ataca", 0.0)
		mo.anim.seek(0.12, true)
		mo.gesto("grito", 60)
		_t_figura = 0.45
		ZarekSonido.en(self, "susto", o + f, 2.0, 12.0)
		if juego.flash.visible:
			juego.falla_linterna = 0.6
		_susto(1.6)
		return true
	return false

func _figura_tick(delta: float) -> void:
	if not _figura_visible():
		return
	_t_figura -= delta
	if _t_figura <= 0.0:
		_figura.visible = false

# ---------------------------------------------------------------- la puerta que se cierra detrás
func _puertas_tick(pos: Vector3) -> void:
	if juego.puertas == null or fmod(_t, 0.25) > get_process_delta_time():
		return
	for d in juego.puertas.puertas:
		if d.get("abierta", false) and juego.puertas.centro(d).distance_to(pos) < 1.0:
			_cruzada = [d, _t]
			return

func _cerrar_detras(forzado: bool) -> bool:
	if juego.puertas == null:
		return false
	var pos: Vector3 = juego.player.global_position
	var d: Dictionary = {}
	if not _cruzada.is_empty() and _t - float(_cruzada[1]) < 6.0:
		d = _cruzada[0]
	elif forzado:
		var bd := 6.0
		for dd in juego.puertas.puertas:
			var c: Vector3 = juego.puertas.centro(dd)
			if dd.get("abierta", false) and c.distance_to(pos) < bd and c.distance_to(pos) > 1.5:
				bd = c.distance_to(pos)
				d = dd
	if d.is_empty() or not d.get("abierta", false):
		return false
	var c2: Vector3 = juego.puertas.centro(d)
	if c2.distance_to(pos) < 1.4 or c2.distance_to(pos) > 7.0:
		return false
	juego.puertas.abrir(d, false)
	if fase >= 2:
		ZarekSonido.en(self, "portazo", c2, 2.0, 30.0)
		_susto(0.9)
	else:
		ZarekSonido.en(self, "puerta_crujido", c2, -4.0, 14.0, 0.8)
		_susto(0.4)
	_cruzada.clear()
	return true

# ---------------------------------------------------------------- clímax
func _climax_empieza() -> bool:
	if _climax_t >= 0.0:
		return false
	_climax_t = 0.0
	# se va la luz de la sala y la linterna
	var sala: String = juego.lbl_sala.text.get_slice(" · ", 0)
	if juego.interior:
		juego.interior.parpadear(sala, 5.0)
	if juego.flash.visible:
		juego.falla_linterna = 4.2
	ZarekSonido.en(self, "gw_tension", juego.player.camera.global_position, -2.0, 8.0, 0.8)
	return true

func _climax_tick(delta: float) -> void:
	if _climax_t < 0.0:
		return
	var antes := _climax_t
	_climax_t += delta
	var cam: Camera3D = juego.player.camera
	var o := cam.global_position
	var f := -cam.global_transform.basis.z
	# pasos que corren hacia ti en la oscuridad
	for k in 6:
		var tk := 0.8 + k * 0.42
		if antes < tk and _climax_t >= tk:
			ZarekSonido.en(self, "paso_madera", o + f * (6.0 - k * 0.9), -4.0 + k, 16.0, 1.1)
	# cuando vuelve la luz, la tienes delante
	if antes < 3.6 and _climax_t >= 3.6:
		var ok := _detras(cam, false)
		if not ok:
			ZarekSonido.en(self, "susto", o, 2.0, 10.0)
			_susto(1.5)
	if _climax_t > 5.0:
		_climax_t = -1.0
		miedo = 40.0
		fase = 1
		_respiro = _rng.randf_range(35.0, 50.0)
		_t_ev = 20.0
		print("GW terror: respiro tras el clímax")
