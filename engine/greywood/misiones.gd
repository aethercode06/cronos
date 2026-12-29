extends Node3D
class_name GwMisiones
## LAS TREINTA MISIONES que se hacen con las manos. Cada una: se descubre, se buscan sus cosas, se prepara, se hace (gesto.gd: con el dedo, con el
## ratón o con el teclado) y algo cambia. Unas cierran el paso de la historia (`frena`), otras son aparte y dan una ventaja; las de aparte se
## siguen tocándolas en el DIARIO. Lo que hace cada una está en mis_a.gd (partes 1-3) y mis_b.gd (4-6); aquí, lo común.
##
## lista[id] = {n: nombre, por: por qué, de: fase, a: fase, frena: bool, da: lo que se gana, pasos: [paso…], [fin: Callable]}
## paso = {g: grupo (los del mismo grupo, en cualquier orden), k: "mira" | "coge" | "hace" | "ve", t: qué hay que hacer, d: dónde, txt: botón,
##   p: Vector3 o Callable, sala: (coge) en qué sala sale, m: modelo, alto: metros, dice: [frases], al: Callable al acabar, abre: Callable (hace),
##   r: alcance, si: Callable → bool (si no, no se ofrece todavía)}

const F := GwRelato.F
var juego: Node3D
var partida: GwPartida
var re: GwRelato
var lista := {}
var orden: Array = []
var hecho_ := {}               # id → [bool…]
var sitios := {}               # "id_i" → Vector3 (dónde salió lo que hay que coger)
var sigue := ""                # la misión de aparte que se está siguiendo
var nodos := {}                # "id_i" → lo que se coge
var a: GwMisA
var b: GwMisB
var c: GwMisC
var ac: GwAcoso
var haciendo := ""             # la misión que se está haciendo con las manos, qué paso y por qué gesto de la cadena va (acoso.gd)
var paso_ := -1
var etapa := -1
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _montado := false

func construir(j: Node3D, p: GwPartida, r: GwRelato) -> void:
	juego = j
	partida = p
	re = r
	_rng.randomize()
	a = GwMisA.new()
	a.name = "A"
	add_child(a)
	a.construir(self)
	b = GwMisB.new()
	b.name = "B"
	add_child(b)
	b.construir(self)
	c = GwMisC.new()
	c.name = "C"
	add_child(c)
	c.construir(self)
	ac = GwAcoso.new()
	ac.name = "Acoso"
	add_child(ac)
	ac.construir(self)
	for id in lista:
		orden.append(id)
		var l := []
		for q in lista[id]["pasos"]:
			l.append(false)
		hecho_[id] = l
	orden.sort_custom(func(x, y): return int(lista[x]["de"]) < int(lista[y]["de"]))
	print("GW misiones: %d · %d pasos" % [lista.size(), orden.reduce(func(s, id): return s + (lista[id]["pasos"] as Array).size(), 0)])

# ================================================================================================== en qué va cada una
func hecha(id: String) -> bool:
	return not hecho_.has(id) or not false in hecho_[id]
func empezada(id: String) -> bool:
	return hecho_.has(id) and true in hecho_[id]
func paso_hecho(id: String, i: int) -> bool:
	return bool(hecho_[id][i])

## Se puede hacer ahora.
func viva(id: String) -> bool:
	var m: Dictionary = lista[id]
	if hecha(id) or re.fase < int(m["de"]) or re.fase > int(m["a"]):
		return false
	return not m.has("si") or bool((m["si"] as Callable).call())

## Lo que falta del grupo en el que va.
func activos(id: String) -> Array:
	var l: Array = lista[id]["pasos"]
	var g := 1 << 20
	for i in l.size():
		if not hecho_[id][i]:
			g = mini(g, int(l[i]["g"]))
	var r := []
	for i in l.size():
		if not hecho_[id][i] and int(l[i]["g"]) == g:
			r.append(i)
	return r

func cumple(id: String, i: int) -> void:
	if hecho_[id][i]:
		return
	var antes := activos(id)
	hecho_[id][i] = true
	var q: Dictionary = lista[id]["pasos"][i]
	if q.has("al"):
		(q["al"] as Callable).call()
	if q.has("dice"):
		dice(q["dice"])
	ac.al_cumplir(id, i)
	if hecha(id):
		partida.vibrar(90, 0.8)
		if not lista[id].get("frena", false):
			ZarekSonido.en(juego, "gw_saber", juego.player.camera.global_position, -9.0, 8.0)
		if lista[id].has("fin"):
			(lista[id]["fin"] as Callable).call()
		if sigue == id:
			sigue = ""
		if not lista[id].get("frena", false) and String(lista[id].get("da", "")) != "":
			get_tree().create_timer(5.0, false).timeout.connect(func(): partida.renglon("%s · %s" % [lista[id]["n"], lista[id]["da"]], 5.0))
	elif antes.size() <= 1 and not lista[id].get("frena", false) and i == 0:
		sigue = id
		partida.consejo("misiones", "Misión de aparte. En el DIARIO eliges cuál seguir; la flecha te lleva.")
	partida._obj = "-"
	partida.guardar()

## Todo dado por hecho, sin contarlo (las pruebas, y las partidas de antes de que existieran).
func salta(id: String) -> void:
	for i in (hecho_[id] as Array).size():
		hecho_[id][i] = true
	_quita(id)
	if lista[id].has("salta"):
		(lista[id]["salta"] as Callable).call()

## La que ahora mismo cierra el paso de la historia.
func frena() -> String:
	for id in orden:
		if lista[id].get("frena", false) and viva(id) and (empezada(id) or not lista[id].has("calla")):
			return id
	return ""

## (mision.gd) Lo que toca, si manda una misión: {t, d, p}.
func meta() -> Dictionary:
	var id := frena()
	if id == "":
		if sigue == "" or not viva(sigue):
			sigue = ""
			return {}
		id = sigue
	var l := activos(id)
	if l.is_empty():
		return {}
	# lo más cercano de lo que falta
	var pl: Vector3 = juego.player.global_position
	var m: int = l[0]
	var bd := INF
	for i in l:
		var p := donde(id, i)
		var d := pl.distance_to(p) + absf(pl.y - p.y) * 4.0 if p != Vector3.INF else 1e6
		if d < bd:
			bd = d
			m = i
	var q: Dictionary = lista[id]["pasos"][m]
	var t := String(q["t"])
	if l.size() > 1:
		t += " · faltan %d" % l.size()
	return {"t": t, "d": String(q.get("d", "")), "p": donde(id, m)}

func donde(id: String, i: int) -> Vector3:
	var q: Dictionary = lista[id]["pasos"][i]
	if q["k"] == "coge" and nodos.has("%s_%d" % [id, i]):
		return (nodos["%s_%d" % [id, i]] as Node3D).global_position
	var p: Variant = q.get("p", Vector3.INF)
	return (p as Callable).call() if p is Callable else p

## Las de aparte que se pueden seguir, para el diario.
func abiertas() -> Array:
	return orden.filter(func(id): return viva(id) and empezada(id) and not lista[id].get("frena", false))
func acabadas() -> Array:
	return orden.filter(func(id): return hecha(id) and not _saltadas.has(id))
var _saltadas := {}

# ================================================================================================== lo que se toca
func puntos() -> Array:
	var r := []
	var o: Vector3 = juego.player.camera.global_position
	for id in orden:
		if not viva(id):
			continue
		for i in activos(id):
			var q: Dictionary = lista[id]["pasos"][i]
			if q["k"] == "ve" or q.has("si") and not bool((q["si"] as Callable).call()):
				continue
			var p := donde(id, i)
			if p == Vector3.INF or p.distance_to(o) > 4.5:
				continue
			r.append({"k": "relato", "id": "mis_%s_%d" % [id, i], "p": p + Vector3(0, 0.04 if q["k"] == "coge" else 0.0, 0), "txt": String(q["txt"]), "r": float(q.get("r", 2.2)), "peso": float(q.get("peso", 0.35))})
	return r + a.puntos() + b.puntos()

func usar(o: Dictionary) -> bool:
	var s := String(o["id"])
	if not s.begins_with("mis_"):
		return a.usar(o) or b.usar(o)
	s = s.trim_prefix("mis_")
	var c := s.rfind("_")
	var id := s.left(c)
	var i := int(s.substr(c + 1))
	var q: Dictionary = lista[id]["pasos"][i]
	match String(q["k"]):
		"mira":
			if juego.evan and not q.get("sin_mano", false):
				juego.evan.mano.toca(o["p"], 1.4)
			if q.has("snd"):
				ZarekSonido.en(juego, String(q["snd"]), o["p"], -8.0, 8.0)
			cumple(id, i)
		"coge":
			var n: Node3D = nodos.get("%s_%d" % [id, i])
			if n:
				if juego.evan:
					juego.evan.mano.coger(n)
				n.queue_free()
				nodos.erase("%s_%d" % [id, i])
			ZarekSonido.en(juego, String(q.get("snd", "impacto_tela")), o["p"], -12.0, 7.0, 1.1)
			partida.nota("coge")
			cumple(id, i)
		"hace":
			haciendo = id
			paso_ = i
			etapa = -1
			(q["abre"] as Callable).call(func(): cumple(id, i))
	return true

# ================================================================================================== cada fotograma
func tick(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.4
		var pl: Vector3 = juego.player.global_position
		for id in orden:
			if not viva(id):
				if not _saltadas.has(id) and re.fase > int(lista[id]["a"]):
					_quita(id)
				continue
			for i in activos(id):
				var q: Dictionary = lista[id]["pasos"][i]
				if q["k"] == "coge":
					_saca(id, i)
				elif q["k"] == "ve":
					var p := donde(id, i)
					if p != Vector3.INF and pl.distance_to(p) < float(q.get("r", 2.0)):
						cumple(id, i)
						return
	a.tick(delta)
	b.tick(delta)
	ac.tick(delta)

static func v3(x) -> Vector3:
	if x is Vector3:
		return x
	if x is String and (x as String).begins_with("("):
		var v = str_to_var("Vector3" + x)
		return v if v is Vector3 else Vector3.INF
	return Vector3.INF

## Dónde va a salir cada cosa que hay que coger, buscado de antemano en la pantalla de carga: buscar un sitio donde se llegue y se vea cuesta
## una o dos décimas de segundo, y hecho al tocarle era un tirón de los grandes. Las piezas, también leídas ya.
var _previos := {}
var _piezas: Array = []
func adelanta(paso: Callable) -> void:
	for f in ResourceLoader.list_directory("res://greywood/misiones/"):
		if f.ends_with(".glb"):
			_piezas.append(load("res://greywood/misiones/" + f))
	for f: String in [GwBichos.GATO, GwBichos.MURCI, "res://greywood/texturas/huella_barro.png", "res://greywood/misiones/sombra_ella_1.png", "res://zarek/objetos/linterna_retro.glb", "res://greywood/texturas/foto_cena.jpg"]:
		if ResourceLoader.exists(f):
			_piezas.append(load(f))
	await paso.call(0.0)
	var l := []
	for id in orden:
		for i in (lista[id]["pasos"] as Array).size():
			var q: Dictionary = lista[id]["pasos"][i]
			if q["k"] == "coge" and q.has("sala"):
				l.append(["%s_%d" % [id, i], func(): return partida.armas.sitio(String(q["sala"]))])
	for id in re.alma.COSAS:
		if String(re.alma.COSAS[id][3]) != "":
			l.append(["al_" + id, re.alma.busca_sitio.bind(id)])
	var t0 := Time.get_ticks_msec()
	for n in l.size():
		if not sitios.has(l[n][0]):
			var p: Vector3 = (l[n][1] as Callable).call()
			if p != Vector3.INF:
				sitios[l[n][0]] = p
		if Time.get_ticks_msec() - t0 > 120:      # (que la barra siga moviéndose)
			await paso.call(float(n) / l.size())
			t0 = Time.get_ticks_msec()
	_previos = sitios.duplicate()

## Pone lo que hay que coger la primera vez que hace falta (y siempre en el mismo sitio si se carga la partida).
func _saca(id: String, i: int) -> void:
	var k := "%s_%d" % [id, i]
	if nodos.has(k):
		return
	var q: Dictionary = lista[id]["pasos"][i]
	var p := Vector3.INF
	if sitios.has(k):
		p = sitios[k]
	elif q.has("sala"):
		p = partida.armas.sitio(String(q["sala"]))
	else:
		p = donde(id, i)
	if p == Vector3.INF:
		push_warning("GwMisiones: sin sitio para %s" % k)
		return
	sitios[k] = p
	var n := pon(String(q["m"]), p, float(q.get("yaw", _rng.randf() * TAU)), self)
	if n == null:
		return
	if q.has("alto") or q.has("largo"):
		var c := GwPuertas._caja(n)
		n.scale *= (float(q["alto"]) / c.size.y if q.has("alto") else float(q["largo"]) / maxf(c.size.x, maxf(c.size.y, c.size.z)))
	if q.has("tumba"):
		n.basis = n.basis * Basis.from_euler(q["tumba"])
		n.global_position.y += p.y - (juego.terror._caja_mundo(n) as AABB).position.y
	nodos[k] = n

func _quita(id: String) -> void:
	_saltadas[id] = true
	for i in (lista[id]["pasos"] as Array).size():
		var k := "%s_%d" % [id, i]
		if nodos.has(k):
			(nodos[k] as Node3D).queue_free()
			nodos.erase(k)

func estado() -> Dictionary:
	return {"h": hecho_.duplicate(true), "s": sitios.duplicate(), "sigue": sigue, "a": a.estado(), "b": b.estado(), "ac": ac.estado()}

func aplicar(s: Dictionary) -> void:
	if s.is_empty():
		# una partida de antes: lo que ya quedó atrás, dado por hecho
		for id in orden:
			if re.fase > int(lista[id]["de"]):
				salta(id)
				_saltadas[id] = true
		return
	for id in s.get("h", {}):
		if hecho_.has(id) and (s["h"][id] as Array).size() == (hecho_[id] as Array).size():
			hecho_[id] = (s["h"][id] as Array).duplicate()
	# en el archivo los puntos se guardan como texto: sin devolverlos a puntos, lo que ya tenía sitio no volvía a salir al abrir el juego otro día
	sitios = {}
	for k in s.get("s", {}):
		var v := v3(s["s"][k])
		if v != Vector3.INF:
			sitios[k] = v
	for k in _previos:
		if not sitios.has(k) and not sitios.values().any(func(q): return (q as Vector3).distance_to(_previos[k]) < 0.45):
			sitios[k] = _previos[k]
	sigue = String(s.get("sigue", ""))
	a.aplicar(s.get("a", {}))
	b.aplicar(s.get("b", {}))
	ac.aplicar(s.get("ac", {}))
	for id in orden:
		if hecha(id) and lista[id].has("salta"):
			(lista[id]["salta"] as Callable).call()

# ================================================================================================== herramientas
func dice(l: Array, espera := 0.0) -> void:
	for i in l.size():
		var t := espera + i * 4.3
		if t <= 0.0:
			juego.aviso(l[i])
		else:
			get_tree().create_timer(t, false).timeout.connect(func(): juego.aviso(l[i]))

func luego(t: float, f: Callable) -> void:
	get_tree().create_timer(t, false).timeout.connect(f)

func son(n: String, p: Vector3, db := -6.0, lejos := 14.0, tono := 1.0) -> Node:
	return ZarekSonido.en(juego, n, p, db, lejos, tono)

## Un modelo: «misiones/x» (con sus materiales por nombre) o cualquier otro del juego.
func pon(m: String, p: Vector3, yaw := 0.0, padre: Node3D = self) -> Node3D:
	if m.contains("/"):
		return re._pon(m, p, yaw, Vector3.ZERO, padre)
	var ruta := "res://greywood/misiones/%s.glb" % m
	if not ResourceLoader.exists(ruta):
		push_warning("GwMisiones: falta %s" % m)
		return null
	if not ResourceLoader.has_cached(ruta):
		GwTirones.nota("abre " + m)
	var n: Node3D = (load(ruta) as PackedScene).instantiate()
	padre.add_child(n)
	n.global_position = p
	n.rotation.y = yaw
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		g.lod_bias = 4.0
		for i in g.mesh.get_surface_count():
			var mm := g.mesh.surface_get_material(i)
			g.set_surface_override_material(i, mat(mm.resource_name if mm else "metal"))
	return n

## El mazo en el puño: `cabeza` = dónde está al dar, `hacia` = hacia dónde pega, `mano` = hacia dónde queda el puño, `u` = 0 al dar, 1 levantado.
func mazo(n: Node3D, cabeza: Vector3, hacia: Vector3, mano: Vector3, u: float) -> void:
	var x := -mano.normalized()
	var z := (hacia - x * hacia.dot(x)).normalized()
	var y := z.cross(x)
	n.global_transform = Transform3D(Basis(y, u * 0.95) * Basis(x, y, z), cabeza - x * 0.2 - z * 0.06 * u + Vector3(0, 0.03 * u, 0))

const COLOR := {"laton": [Color(0.42, 0.3, 0.12), 0.42, 0.75], "piedra_f": [Color(0.23, 0.24, 0.26), 0.7, 0.0], "negro": [Color(0.015, 0.015, 0.015), 0.6, 0.0], "negro_h": [Color(0.022, 0.021, 0.02), 0.75, 0.0], "rojo_v": [Color(0.33, 0.03, 0.022), 0.55, 0.0],
	"pan": [Color(0.36, 0.24, 0.12), 0.95, 0.0], "pizarra_l": [Color(0.045, 0.05, 0.056), 0.55, 0.0], "piloto": [Color(0.07, 0.05, 0.03), 0.2, 0.0], "rojo_o": [Color(0.25, 0.05, 0.03), 0.72, 0.2], "lana": [Color(0.32, 0.27, 0.22), 1.0, 0.0], "baquelita": [Color(0.032, 0.02, 0.015), 0.38, 0.0], "gris_e": [Color(0.19, 0.21, 0.2), 0.62, 0.3], "esfera": [Color(0.52, 0.48, 0.36), 0.6, 0.0], "goma": [Color(0.035, 0.034, 0.03), 0.85, 0.0],
	"loza_b": [Color(0.55, 0.53, 0.48), 0.35, 0.0], "lata_v": [Color(0.075, 0.15, 0.12), 0.5, 0.35], "verde_m": [Color(0.085, 0.11, 0.06), 0.66, 0.15], "grasa": [Color(0.07, 0.05, 0.015), 0.3, 0.0], "papel": [Color(0.3, 0.28, 0.22), 0.95, 0.0], "brea": [Color(0.008, 0.007, 0.006), 0.28, 0.0], "vidrio_c": [Color(0.4, 0.5, 0.55, 0.5), 0.08, 0.1], "obsidiana": [Color(0.02, 0.02, 0.025), 0.12, 0.2],
	"trapo_s": [Color(0.2, 0.085, 0.06), 1.0, 0.0], "tierra_m": [Color(0.055, 0.04, 0.028), 1.0, 0.0], "cobre": [Color(0.45, 0.19, 0.09), 0.35, 0.8], "azul_v": [Color(0.03, 0.06, 0.25), 0.55, 0.0], "ama_v": [Color(0.42, 0.3, 0.03), 0.55, 0.0], "verde_v": [Color(0.03, 0.17, 0.05), 0.55, 0.0], "hilo": [Color(0.05, 0.05, 0.06), 0.8, 0.0]}
## Lo pintado, la tela, la tierra y la madera: con su textura (los colores lisos parecen de plástico). [textura, metros que ocupa, tinte, rugosidad]
const TEX := {"lata_v": ["PaintedPlaster015", 0.45, Color(0.33, 0.5, 0.44), 0.75], "gris_e": ["PaintedPlaster015", 0.6, Color(0.6, 0.64, 0.62), 0.8], "verde_m": ["PaintedPlaster015", 0.5, Color(0.38, 0.45, 0.29), 0.85],
	"rojo_o": ["PaintedPlaster015", 0.4, Color(0.66, 0.2, 0.15), 0.85], "piedra_f": ["Concrete047A", 0.4, Color(0.6, 0.7, 0.88), 0.9], "lana": ["lino", 0.12, Color(0.62, 0.54, 0.45), 1.0], "manta_v": ["Fabric028", 0.42, Color(0.3, 0.2, 0.16), 1.0], "cuerda": ["lino", 0.035, Color(0.42, 0.31, 0.19), 1.0], "trapo_c": ["lino", 0.12, Color(0.62, 0.52, 0.38), 1.0], "trapo_s": ["lino", 0.2, Color(0.34, 0.23, 0.18), 1.0],
	"tierra_m": ["Ground085", 0.55, Color(0.5, 0.48, 0.5), 1.0], "corteza": ["Bark016", 0.5, Color(0.68, 0.56, 0.7), 1.0], "madera": ["Planks037A", 0.7, Color(0.95, 0.9, 0.85), 0.95], "hollin": ["Concrete047A", 0.6, Color(0.055, 0.05, 0.048), 1.0], "roca": ["Rock030", 0.5, Color(0.9, 0.88, 0.84), 1.0],
	"esfera": ["PaintedPlaster015", 0.5, Color(0.95, 0.9, 0.72), 0.7]}
var _mats := {}
func mat(k: String) -> Material:
	if _mats.has(k):
		return _mats[k]
	var m: Material
	if k == "metal":
		m = _hierro(juego._pbr("Metal063", 0.5, Color(0.78, 0.76, 0.72), 0.8, 0.5))
	elif k == "oxido":              # hierro viejo: casi negro, con el óxido asomando (tal cual, la textura es naranja viva)
		m = _hierro(juego._pbr("Rust009", 0.7, Color(0.42, 0.5, 0.66), 1.0, 0.2))
	elif TEX.has(k):
		var t: Array = TEX[k]
		var s := juego._pbr(t[0], t[1], t[2], t[3], 0.0) as StandardMaterial3D
		if k in ["lana", "manta_v", "trapo_c", "trapo_s", "cuerda", "tierra_m", "corteza", "madera"]:      # la tela y la tierra no brillan (parecía cuero)
			s.metallic_specular = 0.06
			s.normal_scale = 1.3
		m = _hierro(s)
	elif k == "cifras":
		var s := StandardMaterial3D.new()
		s.albedo_texture = load("res://greywood/misiones/cifras.jpg")
		s.roughness = 0.5
		m = s
	elif COLOR.has(k):
		var s := StandardMaterial3D.new()
		var c: Array = COLOR[k]
		s.albedo_color = c[0]
		s.roughness = c[1]
		s.metallic = c[2]
		if (c[0] as Color).a < 1.0:
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m = _hierro(s)
	else:
		m = partida.lugares.mundo.mat(k)
	_mats[k] = m
	return m

## Pegado a la pieza (al girar una rueda, la textura gira con ella) y con la luz de la casa.
func _hierro(m: StandardMaterial3D) -> Material:
	m.uv1_world_triplanar = false
	var l: Variant = juego.luz.con_luz(m) if juego.get("luz") != null and juego.luz else null
	if l is ShaderMaterial:
		l.set_shader_parameter("fuera_k", 0.42)
	return l if l is Material else m

## Un cable o una cuerda por esos puntos (en el mundo). Con `mi`, se rehace la misma.
func cable(pts: Array, r: float, m: String, mi: MeshInstance3D = null) -> MeshInstance3D:
	if mi == null:
		mi = MeshInstance3D.new()
		mi.top_level = true
		add_child(mi)
		mi.material_override = mat(m)
		mi.ignore_occlusion_culling = true
	mi.global_transform = Transform3D.IDENTITY
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 7
	var ref := Vector3.UP
	var an := []
	for i in pts.size():
		var d: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3))
		d = d.normalized() if d.length() > 1e-6 else Vector3.RIGHT
		if i == 0 and absf(d.y) > 0.9:
			ref = Vector3.RIGHT
		var u := (ref - d * ref.dot(d)).normalized()
		ref = u
		var w := d.cross(u)
		var l := []
		for k in n:
			var t := TAU * k / n
			l.append([(pts[i] as Vector3) + (u * cos(t) + w * sin(t)) * r, u * cos(t) + w * sin(t)])
		an.append(l)
	for i in an.size() - 1:
		for k in n:
			var q := (k + 1) % n
			for v in [an[i][k], an[i + 1][k], an[i + 1][q], an[i][k], an[i + 1][q], an[i][q]]:      # (al revés se veía la cara de dentro: todo cable salía negro)
				st.set_normal(v[1])
				st.add_vertex(v[0])
	mi.mesh = st.commit()
	return mi

## Una curva que cuelga entre dos puntos.
func comba(p: Vector3, q: Vector3, baja: float, n := 14) -> Array:
	var r := []
	for i in n + 1:
		var u := float(i) / n
		r.append(p.lerp(q, u) - Vector3(0, sin(u * PI) * baja, 0))
	return r

## Desde dónde se mira p: `d` metros hacia Evan y `h` por encima.
func ante(p: Vector3, d: float, h: float) -> Vector3:
	var v: Vector3 = juego.player.global_position - p
	v.y = 0.0
	return p + (v.normalized() if v.length() > 0.05 else Vector3.BACK) * d + Vector3(0, h, 0)

## Un gesto detrás de otro. Si se deja a medias, `limpia`.
func cadena(l: Array, fin: Callable, limpia := Callable()) -> void:
	_eslabon(l, 0, fin, limpia)

func _eslabon(l: Array, i: int, fin: Callable, limpia: Callable) -> void:
	if i >= l.size():
		if limpia.is_valid():
			limpia.call()
		fin.call()
		return
	var g: Dictionary = (l[i] as Callable).call() if l[i] is Callable else l[i]
	g = g.duplicate()
	var f: Variant = g.get("fin")
	var d: Variant = g.get("deja")
	g["fin"] = func():
		if f is Callable:
			f.call()
		_eslabon.call_deferred(l, i + 1, fin, limpia)
	g["deja"] = func():
		if d is Callable:
			d.call()
		if limpia.is_valid():
			limpia.call()
	re.gesto.abrir(g)

## El centro de una pieza alargada a esa altura (en sus ejes): por dónde se agarra un palo que no es recto.
static func medio(n: Node3D, y: float) -> Vector3:
	var s := Vector3.ZERO
	var c := 0.0
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var t := n.global_transform.affine_inverse() * mi.global_transform
		for v in mi.mesh.get_faces():
			var p := t * v
			var w := exp(-absf(p.y - y) * 40.0)
			s += p * w
			c += w
	return Vector3(s.x / c, y, s.z / c) if c > 0.0 else Vector3(0, y, 0)

func suelo_y(sala: String) -> float:
	for s in juego.datos["suelos"]:
		if String(s["n"]) == sala:
			return float(s["y"])
	return 0.0

## Lo que hay debajo de p (la tapa de una mesa).
func tapa(p: Vector3, desde := 1.7, baja := 2.2) -> Vector3:
	var h := juego.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, desde, 0), p + Vector3(0, desde - baja, 0), 1))
	return h["position"] if not h.is_empty() else p

## Un hueco sin trastos en esa mesa, lo más cerca posible de quien mira (la mano tiene que apoyarse en algo). `r` = medio lado del hueco.
## `brazos` = por dónde pasan los antebrazos, respecto al hueco: ahí tampoco puede haber nada.
func libre(c: Vector3, r := 0.13, brazos := []) -> Vector3:
	for k in [1.0, 0.8]:
		var p := _libre(c, r * k, brazos)
		if p != Vector3.INF:
			return p
	for k in [1.0, 0.8, 0.6]:            # con la mesa llena, un hueco más pequeño (lo que estorbe se aparta: gesto «despeja»)
		var p := _libre(c, r * k)
		if p != Vector3.INF:
			return p
	return c

func _libre(c: Vector3, r: float, brazos := []) -> Vector3:
	var o: GwOrden = juego.orden
	var w := juego.get_world_3d().direct_space_state
	var mejor := Vector3.INF
	var md := INF
	var a := ante(c, 0.25, 0.0)
	for i in range(-8, 9):
		for j in range(-8, 9):
			var q := c + Vector3(i * 0.07, 0, j * 0.07)
			var d := q.distance_to(a)
			if d >= md:
				continue
			var ok := true
			for x in [-r, 0.0, r]:
				for z in [-r, 0.0, r]:
					var h := w.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(x, 0.5, z), q + Vector3(x, -0.2, z), 1 | 8))      # (8: lo suelto con física)
					if h.is_empty() or absf(float(h["position"].y) - c.y) > 0.02:
						ok = false
			if ok and (o == null or o.hueco(q, r + 0.01, 0.2) and brazos.all(func(b): return o.hueco(q + b, 0.07, 0.25))):
				md = d
				mejor = q
	return mejor

## El primer hueco de pared entre varias salas: [punto, yaw, sala].
func pared_en(salas: Array, ancho: float, prof: float, alto: float) -> Array:
	for si in [true, false]:
		for q in salas:
			var r := pared(q, ancho, prof, alto, Vector3.INF, si, not si)
			if not r.is_empty():
				return r + [q]
	return []

## Un trozo de pared libre en una sala: [punto en el suelo, pegado a la pared; hacia dónde mira (yaw)]. `cerca`: el más próximo a ese punto.
var _paredes: Array = []
func pared(sala: String, ancho: float, prof: float, alto: float, cerca := Vector3.INF, con_orden := true, ultima := true) -> Array:
	var s := {}
	for x in juego.datos["suelos"]:
		if String(x["n"]) == sala:
			s = x
	if s.is_empty():
		return []
	var y := float(s["y"])
	var ab := Rect2(float(s["p"][0][0]), float(s["p"][0][1]), 0, 0)
	for q in s["p"]:
		ab = ab.expand(Vector2(q[0], q[1]))
	var c := ab.get_center()
	var w := juego.get_world_3d().direct_space_state
	var bs := BoxShape3D.new()
	bs.size = Vector3(ancho, alto - 0.12, prof)
	var mejor := []
	var bd := INF
	var no := {}
	for eje in 2:
		for sg in [-1.0, 1.0]:
			var dir := Vector3(sg, 0, 0) if eje == 0 else Vector3(0, 0, sg)
			var lado := Vector3(0, 0, 1) if eje == 0 else Vector3(1, 0, 0)
			var m := (ab.size.y if eje == 0 else ab.size.x) * 0.5
			var u := -m + ancho * 0.5 + 0.1
			while u < m - ancho * 0.5 - 0.1:
				var o := Vector3(c.x, y + 1.3, c.y) + lado * u
				u += 0.22
				var ds := []
				var bien := true
				for k in [-0.5, 0.0, 0.5]:
					for h in [-1.0, 0.0, minf(0.9, alto - 1.5)]:
						var o2: Vector3 = o + lado * (k * (ancho + 0.1)) + Vector3(0, h, 0)
						var r := w.intersect_ray(PhysicsRayQueryParameters3D.create(o2, o2 + dir * 12.0, GwOido.CAPA))
						if r.is_empty() or absf((r["normal"] as Vector3).dot(dir)) < 0.97:
							bien = false
							break
						ds.append(o2.distance_to(r["position"]))
				if not bien or ds.max() - ds.min() > 0.05:
					no["pared"] = int(no.get("pared", 0)) + 1
					continue
				var p := Vector3(o.x, y, o.z) + dir * float(ds[4])
				var cen := p - dir * (prof * 0.5 + 0.04) + Vector3(0, alto * 0.5 + 0.08, 0)
				var pq := PhysicsShapeQueryParameters3D.new()
				pq.shape = bs
				pq.collision_mask = 1 | 8
				pq.transform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), cen)
				var ch := w.intersect_shape(pq, 1)
				if not ch.is_empty():
					no["choca"] = int(no.get("choca", 0)) + 1
				if not ch.is_empty() or GwEscaleras.reservado(p - dir * 0.4):
					continue
				# ni detrás de una cortina, un esqueleto o lo que sea que no choca
				var ca := AABB(-bs.size * 0.5, bs.size)
				if con_orden and juego.orden and not juego.orden.choca_con({"t": pq.transform, "c": ca, "m": pq.transform * ca, "nodo": self}, 0.03, true).is_empty():
					no["orden"] = int(no.get("orden", 0)) + 1
					continue
				if juego.lleno and juego.lleno.ocupado(p - dir * prof * 0.5, maxf(0.12, ancho * 0.4)):
					no["ocupado"] = int(no.get("ocupado", 0)) + 1
					continue
				if juego.puertas.puertas.any(func(d): return absf(float(d["m"][0]) - p.x) + absf(float(d["m"][1]) - p.z) < ancho * 0.5 + 1.0 and absf(juego.puertas.centro(d).y - y - 1.1) < 1.0):
					no["puerta"] = int(no.get("puerta", 0)) + 1
					continue
				if _ventana_en(p, ancho) or _paredes.any(func(q): return p.distance_to(q[0]) < (ancho + float(q[1])) * 0.5 + 0.3):
					continue
				var d := p.distance_to(cerca) if cerca != Vector3.INF else p.distance_to(Vector3(c.x, y, c.y)) + _rng.randf() * 0.01
				# pegado a un armario donde uno se esconde, la cámara queda contra su costado: mejor en otro sitio
				for e in juego.historia.escondites:
					var de := p.distance_to(e["pos"])
					if cerca == Vector3.INF and e.has("frente") and de < ancho * 0.5 + 1.15 and absf((e["pos"] as Vector3).y - y) < 2.2 and ab.grow(0.1).has_point(Vector2((e["pos"] as Vector3).x, (e["pos"] as Vector3).z)):
						d += 3.0 + 5.0 * (ancho * 0.5 + 1.15 - de)
				if d < bd:
					bd = d
					mejor = [p, atan2(-dir.x, -dir.z)]
	if mejor.is_empty() and con_orden and ultima:
		return pared(sala, ancho, prof, alto, cerca, false)
	if mejor.is_empty():
		push_warning("GwMisiones: sin pared libre en %s (%.1f) %s" % [sala, ancho, no])
		return []
	_paredes.append([mejor[0], ancho])
	if OS.get_environment("VER_PAREDES") != "":
		print("PARED %s %.1f en %s%s" % [sala, ancho, (mejor[0] as Vector3).snapped(Vector3.ONE * 0.01), "" if con_orden else " · con algo delante"])
	return mejor

static var _vent: Array = []
func _ventana_en(p: Vector3, ancho: float) -> bool:
	if _vent.is_empty():
		var f := FileAccess.get_file_as_string("res://greywood/ventanas.json")
		var d: Variant = JSON.parse_string(f)
		_vent = d if d is Array else (d.get("ventanas", [{}]) if d is Dictionary else [{}])
	for v in _vent:
		if not v is Dictionary or not v.has("c"):
			continue
		var q := Vector3(v["c"][0], v["c"][1], v["c"][2])
		if absf(q.y - p.y - 1.4) < 1.4 and Vector2(q.x - p.x, q.z - p.z).length() < ancho * 0.5 + 0.6:
			return true
	return false
