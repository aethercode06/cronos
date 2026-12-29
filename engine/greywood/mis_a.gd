extends Node3D
class_name GwMisA
## Las misiones de las partes 1, 2 y 3 (misiones.gd): el teléfono, el mapa roto, la hoja mellada, las bisagras, el desagüe, las alarmas del
## sótano, la caja de Nora, Nora, el tronco, la emisora del puesto, la de los Mora, la compuerta y la reja.

const F := GwRelato.F
var ms: GwMisiones
var juego: Node3D
var partida: GwPartida
var re: GwRelato
var mu: GwMundo

func construir(m: GwMisiones) -> void:
	ms = m
	juego = m.juego
	partida = m.partida
	re = m.re
	mu = partida.lugares.mundo
	_telefono()
	_mapa()
	_afila()
	_bisagras()
	_desague()
	_alarmas()
	_caja_nora()
	_nora()
	_tronco()
	_radio()
	_emisora()
	_compuerta()
	_reja()

func puntos() -> Array:
	var r := []
	if ms.hecha("telefono") and partida.tiempo - _t_marca > 150.0:
		r.append(re._pt("mia_marcar", GwRelato.TELEFONO + Vector3(0, 0.95, 0), "MARCAR", 1.9))
	if ms.hecha("tronco"):
		for s in [-1.0, 1.0]:
			r.append(re._pt("mia_cruza_%d" % int(s), GwMundo.PUENTE + Vector3(4.6 * s, 0.35, 0), "CRUZAR EL TRONCO", 2.4, 0.4))
	return r

func usar(o: Dictionary) -> bool:
	var id := String(o["id"])
	if id == "mia_marcar":
		_marca()
	elif id.begins_with("mia_cruza"):
		_cruza(func(): pass)
	else:
		return false
	return true

func estado() -> Dictionary:
	return {}
func aplicar(_s: Dictionary) -> void:
	pass

func tick(delta: float) -> void:
	_alarmas_tick(delta)
	_radio_tick(delta)

# ================================================================================================== 1 · el teléfono
var _t_marca := -999.0
var _hilos: Array = []
var _tel := {}
func _telefono() -> void:
	var t := GwRelato.TELEFONO + Vector3(0, 0.95, 0)
	var w := juego.get_world_3d().direct_space_state
	var h := w.intersect_ray(PhysicsRayQueryParameters3D.create(t + Vector3(-0.5, 0.05, 0.42), t + Vector3(2.0, 0.05, 0.42), GwOido.CAPA))
	var q: Vector3 = h["position"] if not h.is_empty() else t + Vector3(0.36, 0.05, 0.42)
	ms.pon("roseta_tel", q, -PI / 2)
	var de := t + Vector3(0.08, -0.05, 0.12)
	_tel = {"de": [de, de + Vector3(0, -0.01, 0.012)], "pa": [q + Vector3(-0.02, -0.01, -0.018), q + Vector3(-0.02, -0.01, 0.018)]}
	# los cuatro cabos: dos que salen del aparato y dos de la pared
	_tel["a"] = [q + Vector3(-0.16, -0.10, -0.17), q + Vector3(-0.19, -0.13, -0.13)]
	_tel["b"] = [q + Vector3(-0.10, -0.09, -0.05), q + Vector3(-0.11, -0.12, -0.01)]
	for i in 2:
		_hilos.append([ms.cable(ms.comba(_tel["de"][i], _tel["a"][i], 0.05, 8), 0.0028, ["rojo_v", "negro_h"][i]), ms.cable(ms.comba(_tel["pa"][i], _tel["b"][i], 0.02, 6), 0.0028, ["rojo_v", "negro_h"][i])])
	ms.lista["telefono"] = {"n": "El teléfono", "por": "Si el teléfono da línea, puedo hacer que suene en otra parte de la casa.", "de": F.MESA, "a": F.CASA, "da": "MARCAR hace sonar el teléfono de arriba: Damian va a ver", "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR EL CABLE", "t": "Mira el cable del teléfono", "d": "Vestíbulo", "p": q + Vector3(-0.1, -0.08, -0.08), "si": func(): return re.hechos.has("telefono"),
			"dice": ["No está cortado: está arrancado de un tirón. Los dos cabos siguen aquí.", "Con algo para pelarlos y cinta, se puede empalmar."]},
		{"g": 1, "k": "coge", "txt": "COGER LOS ALICATES", "t": "Busca con qué pelar el cable", "d": "Antecocina: ahí guardan las herramientas pequeñas", "sala": "Antecocina", "m": "alicates", "snd": "impacto_metal"},
		{"g": 1, "k": "coge", "txt": "COGER LA CINTA", "t": "Busca cinta aislante", "d": "Lavadero", "sala": "Lavadero", "m": "cinta_aislante"},
		{"g": 2, "k": "hace", "txt": "EMPALMAR EL CABLE", "t": "Empalma el cable del teléfono", "d": "Vestíbulo", "p": q + Vector3(-0.1, -0.08, -0.08), "abre": _empalma},
		{"g": 3, "k": "hace", "txt": "DESCOLGAR", "t": "Descuelga el teléfono", "d": "Vestíbulo", "p": t, "abre": _descuelga}],
		"salta": func(): _pon_hilos(1.0, 1.0)}

func _pon_hilos(a: float, c: float) -> void:
	for i in 2:
		var u: float = [a, c][i]
		var fin: Vector3 = (_tel["a"][i] as Vector3).lerp(_tel["b"][i], u)
		ms.cable(ms.comba(_tel["de"][i], fin, 0.05, 8), 0.0028, "", _hilos[i][0])

func _empalma(fin: Callable) -> void:
	var c: Vector3 = ((_tel["a"][0] as Vector3) + (_tel["b"][1] as Vector3)) * 0.5
	var ojo := c + Vector3(-0.40, 0.17, -0.15)
	var cabos := []
	var ac := ms.pon("alicates", c, 0.0)
	ac.visible = false
	var ro := ms.pon("cinta_aislante", c, 0.0)
	ro.visible = false
	ro.scale = Vector3.ONE * 0.75
	var ta := [null]
	for i in 2:
		var n := Node3D.new()
		ms.add_child(n)
		n.global_position = _tel["a"][i]
		cabos.append(n)
	var pela := func(i: int) -> Dictionary:
		return {"id": "empalma", "luz": 2.4, "tipo": "tira", "dir": Vector2.LEFT if i == 0 else Vector2.RIGHT, "meta": 0.55, "vuelve": 0.4, "ojo": ojo, "mira": _tel["a" if i == 0 else "b"][i], "txt": ["Pela el primer cabo: aprieta y tira", "Ahora el otro"][i], "snd": "gw_clic", "cada": 0.16, "vol": -8.0,
			"al": func(k: float):              # la boca en el cabo; al tirar, resbala hacia la punta
				ac.visible = true
				var f := (Vector3(c.x, ojo.y, ojo.z) - ojo).normalized()
				var lz := (Vector3(0, 0.62, 0) + f.cross(Vector3.UP).normalized() * 0.72 - f * 0.35).normalized()
				var q: Vector3 = _tel["a" if i == 0 else "b"][i]
				ac.global_transform = Transform3D(Basis.looking_at(-lz, -f), q + lz * 0.05 + Vector3(0, 0, (-0.02 if i == 0 else 0.02) * k)),
			"asas": func() -> Array: return [[ac.to_global(Vector3(0, 0.008, 0.085)), ac.global_basis.z], [(_tel["a" if i == 0 else "b"][i] as Vector3) + Vector3(0, -0.03, -0.075 if i == 0 else -0.05), Vector3.ZERO]],
			"fin": func():
				ac.visible = false
				ms.son("gw_clac", c, -14.0, 6.0, 1.8)}
	ms.cadena([pela.bind(0), pela.bind(1),
		{"id": "empalma", "luz": 2.4, "tipo": "arrastra", "meta": 2.0, "radio": 0.022, "ojo": ojo, "mira": c, "txt": "Rojo con rojo, negro con negro",
			"piezas": [{"n": cabos[0], "a": _tel["b"][0], "mal": [_tel["b"][1]]}, {"n": cabos[1], "a": _tel["b"][1], "mal": [_tel["b"][0]]}],
			"mueve": func(i: int, n: Node3D): ms.cable(ms.comba(_tel["de"][i], n.global_position, 0.05, 8), 0.0028, "", _hilos[i][0]),
			"puesta": func(_i: int): ms.son("gw_clic", c, -6.0, 6.0, 1.4),
			"mal": func(i: int):
				ms.cable(ms.comba(_tel["de"][i], _tel["a"][i], 0.05, 8), 0.0028, "", _hilos[i][0])
				ms.son("telefono", c, -12.0, 16.0, 0.5)
				juego.damian.oir(c, 9.0)
				juego.aviso("Ha chispeado. Esos dos no van juntos.")},
		{"id": "envuelve", "luz": 2.4, "tipo": "gira", "meta": 5.0, "ojo": ojo, "mira": _tel["b"][0], "txt": "Cinta: dale vueltas, bien apretada", "snd": "gw_cuerda", "cada": 0.7, "vol": -14.0,
			"asas": func() -> Array: return [[ro.global_position + Vector3(0, 0.022, 0), Vector3.ZERO]],
			"al": func(k: float):              # el rollo va dando vueltas al empalme y lo negro engorda
				ro.visible = true
				var j: Vector3 = _tel["b"][0]
				var a := k * 5.0 * TAU
				var u := (ojo - j).slide(Vector3.BACK).normalized()
				var r := u * cos(a) + u.cross(Vector3.BACK) * sin(a)
				ro.global_transform = Transform3D(Basis(Vector3.BACK.cross(r), Vector3.BACK, r).scaled(Vector3.ONE * 0.75), j + r * 0.042 + Vector3(0, 0, lerpf(-0.02, 0.02, k)))
				ta[0] = ms.cable([j - Vector3(0, 0, 0.024), j + Vector3(0, 0, lerpf(-0.022, 0.026, k))], 0.0034 + 0.0016 * k, "negro_h", ta[0])
				ta[0].scale = Vector3.ONE}],
		func():
			_pon_hilos(1.0, 1.0)
			juego.aviso("Hecho. Feo, pero hecho.")
			fin.call(),
		func():
			ac.queue_free()
			ro.queue_free()
			for n in cabos:
				(n as Node3D).queue_free()
			if not ms.paso_hecho("telefono", 3):
				_pon_hilos(0.0, 0.0))

func _descuelga(fin: Callable) -> void:
	var t := GwRelato.TELEFONO + Vector3(0, 0.95, 0)
	if juego.evan:
		juego.evan.mano.toca(t, 1.2)
	ms.son("gw_clic", t, -4.0)
	if juego.ambiente:
		juego.ambiente.callar(16.0)
	ms.luego(1.2, func(): juego.aviso("Hay tono. ¡Hay tono! Marco el número de emergencias."))
	ms.luego(6.0, func():
		ms.son("estatica", t, -14.0, 6.0, 0.8)
		juego.aviso("Descuelgan. No dicen nada. Se oye una habitación. Una olla hirviendo."))
	ms.luego(11.0, func():
		ms.son("damian_resp", t, -8.0, 6.0, 0.75)
		partida.vibrar(120, 0.7)
		juego.aviso("Alguien respira. La línea no sale de la casa: solo va al otro aparato."))
	ms.luego(16.0, func():
		juego.aviso("Al otro. Arriba, en el pasillo. Entonces puedo hacer que suene.")
		_t_marca = -999.0
		fin.call())

func _marca() -> void:
	_t_marca = partida.tiempo
	var t := GwRelato.TELEFONO + Vector3(0, 0.95, 0)
	var arr := Vector3(2.35, 5.4, 8.2)
	if juego.evan:
		juego.evan.mano.toca(t, 1.4)
	ms.son("gw_clic", t, -6.0)
	juego.aviso("Tengo unos segundos hasta que suene arriba.")
	for i in 5:
		ms.luego(9.0 + i * 3.4, func(): ms.son("telefono", arr, 8.0, 60.0))
	ms.luego(12.0, func(): juego.damian.llamar(arr - Vector3(0.6, 1.0, 0.6)))

# ================================================================================================== 2 · el mapa roto
const CORTES := [[Vector2(0, 0), Vector2(0.33, 0), Vector2(0.37, 0.18), Vector2(0.31, 0.32), Vector2(0.36, 0.49), Vector2(0.17, 0.53), Vector2(0, 0.47)],
	[Vector2(0.33, 0), Vector2(0.68, 0), Vector2(0.63, 0.21), Vector2(0.69, 0.34), Vector2(0.65, 0.52), Vector2(0.51, 0.46), Vector2(0.36, 0.49), Vector2(0.31, 0.32), Vector2(0.37, 0.18)],
	[Vector2(0.68, 0), Vector2(1, 0), Vector2(1, 0.55), Vector2(0.84, 0.5), Vector2(0.65, 0.52), Vector2(0.69, 0.34), Vector2(0.63, 0.21)],
	[Vector2(0, 0.47), Vector2(0.17, 0.53), Vector2(0.36, 0.49), Vector2(0.32, 0.7), Vector2(0.38, 0.84), Vector2(0.34, 1), Vector2(0, 1)],
	[Vector2(0.36, 0.49), Vector2(0.51, 0.46), Vector2(0.65, 0.52), Vector2(0.7, 0.68), Vector2(0.64, 0.83), Vector2(0.69, 1), Vector2(0.34, 1), Vector2(0.38, 0.84), Vector2(0.32, 0.7)],
	[Vector2(0.65, 0.52), Vector2(0.84, 0.5), Vector2(1, 0.55), Vector2(1, 1), Vector2(0.69, 1), Vector2(0.64, 0.83), Vector2(0.7, 0.68)]]
const MAPA_T := Vector2(0.46, 0.33)
const MAPA_P := Vector3(-1.75, 0.815, 7.55)
func _trozo(i: int) -> Node3D:
	var c := Vector2.ZERO
	for q in CORTES[i]:
		c += q / float((CORTES[i] as Array).size())
	var n := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pol := PackedVector2Array(CORTES[i])
	var tr := Geometry2D.triangulate_polygon(pol)
	for k in range(0, tr.size(), 3):
		for v in ([tr[k], tr[k + 1], tr[k + 2]]):
			st.set_normal(Vector3.UP)
			st.set_uv(pol[v])
			st.add_vertex(Vector3((pol[v].x - c.x) * MAPA_T.x, 0, (pol[v].y - c.y) * MAPA_T.y))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://greywood/misiones/mapa_tomas.jpg")
	m.albedo_color = Color(0.72, 0.69, 0.62)
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	n.add_child(mi)
	n.set_meta("c", Vector3((c.x - 0.5) * MAPA_T.x, 0, (c.y - 0.5) * MAPA_T.y))
	return n

func _mapa() -> void:
	var p := MAPA_P + Vector3(-0.35, 0, 0.55)
	ms.pon("greywood/hogar/papeles_suelo", p, 0.6)
	ms.lista["mapa"] = {"n": "El plano de Tomás", "por": "Tomás dibujó la casa nada más llegar. Alguien lo ha roto en pedazos.", "de": F.LLAVE, "a": F.REVELAR, "da": "La casa entera, dibujada en el mapa del diario", "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LOS PAPELES", "t": "Mira los papeles rotos junto a la puerta", "d": "Vestíbulo", "p": p + Vector3(0, 0.06, 0), "snd": "gw_papeles",
			"dice": ["La letra de Tomás. Es el plano de la casa: lo hizo al llegar, por si acaso. Está roto.", "Hay tres trozos. Los otros los ha ido tirando por ahí, según andaba."]},
		{"g": 1, "k": "coge", "txt": "COGER EL TROZO DE PLANO", "t": "Busca los trozos del plano", "d": "Pasillo trasero", "sala": "Pasillo trasero", "m": "greywood/hogar/carta_abierta", "snd": "pagina"},
		{"g": 1, "k": "coge", "txt": "COGER EL TROZO DE PLANO", "t": "Busca los trozos del plano", "d": "Salón", "sala": "Salón", "m": "greywood/hogar/carta_abierta", "snd": "pagina"},
		{"g": 1, "k": "coge", "txt": "COGER EL TROZO DE PLANO", "t": "Busca los trozos del plano", "d": "Biblioteca", "sala": "Biblioteca", "m": "greywood/hogar/carta_abierta", "snd": "pagina"},
		{"g": 2, "k": "hace", "txt": "RECOMPONER EL PLANO", "t": "Junta los trozos del plano", "d": "En el suelo, junto a la puerta principal", "p": MAPA_P + Vector3(0, 0.05, 0), "r": 2.4, "abre": _recompone}],
		"salta": _plano_visto}

func _plano_visto() -> void:
	for s in juego.datos["suelos"]:
		if String(s["lv"]) in ["-1", "0", "1", "2"] and not s.get("lugar", false):
			partida.diario.visitadas["%s|%s" % [String(s["lv"]), String(s["n"])]] = true

func _recompone(fin: Callable) -> void:
	var l := []
	var orden := [4, 0, 5, 2, 1, 3]
	for i in 6:
		var n := _trozo(i)
		ms.add_child(n)
		var c: Vector3 = n.get_meta("c")
		var k: int = orden[i]
		var a := TAU * k / 6.0 + 0.4
		n.global_position = MAPA_P + Vector3(cos(a) * 0.37, 0.002 * i, sin(a) * 0.2)
		n.rotation.y = 0.0
		l.append({"n": n, "a": MAPA_P + c + Vector3(0, 0.001 * i, 0)})
	re.gesto.abrir({"id": "mapa", "tipo": "arrastra", "meta": 6.0, "radio": 0.03, "tino": 0.2, "sin_pista": true, "piezas": l, "ojo": MAPA_P + Vector3(0, 0.62, 0.2), "mira": MAPA_P + Vector3(0, 0, 0.02), "cara": Vector3.UP, "txt": "Pon cada trozo en su sitio",
		"coge": func(_i: int): ms.son("pagina", MAPA_P, -12.0, 6.0, 1.2), "puesta": func(_i: int): ms.son("gw_papeles", MAPA_P, -10.0, 6.0, 1.3),
		"fin": func():
			for q in l:
				ms.luego(1.2, (q["n"] as Node3D).queue_free)
			_plano_visto()
			ms.dice(["Ya está. Todas las salas, con su letra. Y dos cruces: «por aquí se baja».", "Le pondría una nota de sobresaliente, si estuviera vivo."] if re.hechos.has("tomas") else ["Ya está. Todas las salas, con su letra. Y dos cruces: «por aquí se baja»."])
			fin.call(),
		"deja": func():
			for q in l:
				(q["n"] as Node3D).queue_free()})

# ================================================================================================== 3 · la hoja mellada
const MESA_C := Vector3(9.25, 0.8, -5.2)
func _afila() -> void:
	ms.lista["afila"] = {"n": "La hoja mellada", "por": "El primer eslabón se ha llevado el filo. Así, el siguiente tardaría una hora.", "de": F.CORTAR, "a": F.CORTAR, "frena": true, "si": func(): return re.corte.i >= 1, "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LA HOJA", "t": "Mira qué le pasa a la cizalla", "d": "Junto a la cadena", "p": GwRelato.CADENA, "r": 2.5, "peso": 0.12, "sin_mano": true, "snd": "gw_clic",
			"dice": ["La hoja está mellada. Mira qué dientes. Así resbala.", "Una lima para quitarle los dientes y una piedra para el filo. Él tiene que tener: afila todo lo que toca."]},
		{"g": 1, "k": "coge", "txt": "COGER LA LIMA", "t": "Busca una lima", "d": "Taller de Damian", "sala": "Taller de Damian", "m": "lima", "snd": "impacto_metal"},
		{"g": 1, "k": "coge", "txt": "COGER LA PIEDRA", "t": "Busca una piedra de afilar", "d": "Cocina, donde los cuchillos", "sala": "Cocina", "m": "piedra_afilar", "snd": "gw_piedra"},
		{"g": 2, "k": "hace", "txt": "AFILAR LA CIZALLA", "t": "Afila la cizalla en la mesa", "d": "Mesa de la cocina. Se oye: mira antes si está cerca", "p": func(): return ms.tapa(MESA_C) + Vector3(0, 0.05, 0), "r": 2.4, "abre": _afila_abre}]}

## La cizalla, tumbada en la mesa con la boca abierta hacia la luz y sujeta con la izquierda; la derecha trabaja con la lima y luego con la piedra,
## una pasada por cada vuelta del dedo. (Antes se movía la cizalla entera sobre la piedra y la lima no salía por ningún lado.)
func _afila_abre(fin: Callable) -> void:
	var p0 := ms.tapa(MESA_C)
	var h0 := ms.ante(p0, 1.0, 0.0) - p0
	var x0 := Vector3.UP.cross(h0).normalized()
	var p := ms.libre(p0, 0.15, [h0 * 0.22 - x0 * 0.16, h0 * 0.22 + x0 * 0.16, h0 * 0.36 - x0 * 0.2, h0 * 0.36 + x0 * 0.2])
	var h := ms.ante(p, 1.0, 0.0) - p
	var bas := Basis(Vector3.UP, atan2(h.x, h.z))      # x: a la derecha; z: hacia Evan
	var ci := ms.pon("greywood/objetos/cizalla", p, 0.0)
	var li := ms.pon("lima", p, 0.0)
	var pi := ms.pon("piedra_afilar", p, 0.0)
	pi.scale = Vector3.ONE * 0.62
	var ata := func(n: String) -> Node3D: return ci.find_child(n, true, false)
	for q in [["boca_a", -0.2], ["boca_b", 0.2]]:      # la boca, abierta: el filo que se afila queda al aire
		var n: Node3D = ata.call(q[0])
		if n:
			n.rotation.y = float(q[1])
	var cara := [0.0]
	var pone := func():
		# los mangos hacia la izquierda y hacia Evan; la boca, a la derecha y un poco levantada
		ci.global_transform = Transform3D(bas * Basis(Vector3.UP, -PI * 0.5 + 0.45) * Basis(Vector3.BACK, PI * float(cara[0])) * Basis(Vector3.RIGHT, 0.10), p + bas * Vector3(-0.03, 0.05 + 0.04 * sin(PI * float(cara[0])), 0.02))
	pone.call()
	var ojo := p + bas * Vector3(0.02, 0.36, 0.36)
	var x := [0.0]
	var filo := func() -> Vector3: return ci.to_global(Vector3(-0.012, 0.004, -0.004) if float(cara[0]) < 0.5 else Vector3(0.012, -0.004, -0.004))
	var pasada := func(txt: String, meta: float, lo: float, hi: float, snd: String, tono: float, con_lima: bool, vuelta: float) -> Dictionary:
		li.visible = con_lima
		pi.visible = not con_lima
		var t: Node3D = li if con_lima else pi
		return {"id": "afila", "tipo": "frota", "despeja": 0.2, "meta": meta, "minv": lo, "maxv": hi, "pierde": 0.5, "ojo": ojo, "mira": p + bas * Vector3(0.05, 0.05, 0.0), "txt": txt, "snd": snd, "cada": 0.34, "vol": -5.0, "tono": tono, "oye": 12.0,
			"codo_de": {"Right": Vector2(0.7, 0.9)},
			"asas": func() -> Array:
				var iz: Vector3 = ci.to_global(Vector3(0, 0, 0.24))
				return [[li.to_global(Vector3(-0.118, 0.014, 0)) if con_lima else pi.to_global(Vector3(0.075, 0.05, 0)), t.global_basis.x.normalized()], [iz, ci.global_basis.z]],
			"al": func(_k: float):
				if absf(float(cara[0]) - vuelta) > 0.001:
					cara[0] = move_toward(float(cara[0]), vuelta, 0.03)      # le da la vuelta
				pone.call()
				x[0] = lerpf(float(x[0]), clampf(re.gesto._ma.x / 0.09, -1.0, 1.0), 0.3)
				var f: Vector3 = filo.call()
				# la herramienta va cruzada sobre el filo, algo caída hacia él, y corre a lo largo de sí misma
				var ex := (bas * Vector3(-0.93, 0.0, -0.36)).normalized()
				var ey := (Vector3.UP - ex * ex.y).normalized().rotated(ex, 0.32 if con_lima else 0.22)
				var bt := Basis(ex, ey, ex.cross(ey))
				if con_lima:
					li.global_transform = Transform3D(bt, f + ey * 0.0 - ex * (0.045 + float(x[0]) * 0.055) - ey * 0.006)
				else:
					var bp := Basis(-ex, ey, -ex.cross(ey))
					pi.global_transform = Transform3D(bp * Basis.from_scale(Vector3.ONE * 0.62), f - ex * (0.045 + float(x[0]) * 0.03) + ey * 0.002),
			"brusco": func():
				ms.son("impacto_metal", p, 2.0, 26.0, 1.7)
				juego.damian.oir(p, 17.0)
				juego.aviso("Ha chirriado. Más despacio.")}
	ms.cadena([pasada.bind("La lima, sin prisa: quítale los dientes", 7.0, 0.12, 1.15, "segueta", 1.5, true, 0.0), pasada.bind("La piedra. Pasadas largas y parejas", 9.0, 0.25, 0.95, "gw_rascar", 1.3, false, 0.0), pasada.bind("Y la otra cara", 7.0, 0.25, 0.95, "gw_rascar", 1.4, false, 1.0)],
		func():
			ms.dice(["Corta. Con mirarla, corta.", "A por el segundo eslabón."])
			fin.call(),
		func():
			pi.queue_free()
			li.queue_free()
			ci.queue_free())

# ================================================================================================== 4 · las bisagras
func _bisagras() -> void:
	var d: Dictionary = juego.puertas.por_id(GwRelato.P_TALLER)
	var piv: Node3D = d["nodos"][0]["piv"]
	var b := Vector3(piv.global_position.x - 0.1, -2.6, piv.global_position.z)
	var hz := signf(float((d["nodos"][0]["dir"] as Vector3).z))
	var cerrada: Transform3D = (piv.get_parent() as Node3D).global_transform * Transform3D(d["nodos"][0]["base"] as Basis, piv.position)
	var cx := piv.global_position.x - 0.1          # la cara del marco que da al pasillo (el marco sobresale de la hoja)
	_bisx = cx
	_bisz = piv.global_position.z + 0.04 * hz
	for y in [1.8, 1.05, 0.3]:            # la pala del marco, quieta; la de la hoja, con la puerta
		var o := Vector3(cx, -2.6 + y, piv.global_position.z + 0.04 * hz)
		var t := Transform3D(Basis(Vector3(0, 0, hz), Vector3(0, hz, 0), Vector3(-1, 0, 0)), o)          # la pala de la hoja, plana en ella
		var m0 := ms.pon("bisagra", o, 0.0)
		var m1 := ms.pon("bisagra_hoja", o, 0.0)
		m0.global_transform = t
		m1.reparent(piv, false)
		m1.transform = cerrada.affine_inverse() * t
	ms.lista["bisagras"] = {"n": "Las bisagras", "por": "Cada puerta de aquí abajo chilla como un animal. Él las oye.", "de": F.TALLER, "a": F.HUYE, "da": "Las puertas del sótano ya no suenan", "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LAS BISAGRAS", "t": "Mira las bisagras del taller", "d": "Pasillo del sótano", "p": b + Vector3(0, 1.15, 0), "snd": "puerta_crujido",
			"dice": ["Secas. Llevan años sin una gota. Por eso me oye cada vez.", "Un poco de aceite de máquina y ni se enteraría."]},
		{"g": 1, "k": "coge", "txt": "COGER LA ACEITERA", "t": "Busca una aceitera", "d": "Instalaciones, donde la caldera", "sala": "Instalaciones", "m": "aceitera", "snd": "impacto_metal"},
		{"g": 1, "k": "coge", "txt": "COGER EL TRAPO", "t": "Busca un trapo", "d": "Almacén del sótano", "sala": "Almacén", "m": "greywood/hogar/trapo"},
		{"g": 2, "k": "hace", "txt": "ACEITAR LAS BISAGRAS", "t": "Aceita las bisagras del taller", "d": "Pasillo del sótano", "p": b + Vector3(0, 1.15, 0), "abre": _aceita}],
		"salta": func(): juego.puertas.set_meta("mudas", ["-1"])}

var _bisx := 0.0
var _bisz := 0.0
func _aceita(fin: Callable) -> void:
	var d: Dictionary = juego.puertas.por_id(GwRelato.P_TALLER)
	var h0: Dictionary = d["nodos"][0]
	var piv: Node3D = h0["piv"]
	var b := Vector3(piv.global_position.x, -2.6, piv.global_position.z)
	var lado := -1.0            # las bisagras dan al pasillo
	var ac := ms.pon("aceitera", b, 0.0)
	var gota := func(y: float, n: String) -> Dictionary:
		var c := Vector3(_bisx - 0.006, b.y + y + 0.062, _bisz)
		var oj := c + Vector3(0.62 * lado, 0.14, 0.3)
		var de := (c - oj).cross(Vector3.UP).normalized()              # la derecha de quien mira: el pico va hacia la bisagra y el asa queda a este lado
		var ti := Transform3D(Basis(-de, Vector3.UP, (-de).cross(Vector3.UP)), c + de * 0.092 + Vector3(0, -0.185, 0) + (oj - c).normalized() * 0.03)
		var asa := Vector3(-0.036, 0.042, 0.03)      # la mano, rodeando la panza
		var pico := Vector3(0.092, 0.222, 0)
		var fin_ := Vector3(0, 0.02, 0) + (oj - c).normalized() * 0.012 + de * 0.004      # al verterla, la punta queda encima de la bisagra
		var o1 := c + fin_ - ti.basis * (asa + Basis(Vector3.BACK, -0.62) * (pico - asa))
		return {"id": "gotas", "tipo": "quieto", "meta": 2.6, "ojo": oj, "mira": c + de * 0.05, "txt": n, "snd": "goteo", "codo_de": {"Right": Vector2(0.9, 0.8)}, "asas": func() -> Array: return [[ac.to_global(Vector3(-0.036, 0.042, 0.03)), ac.global_basis.y]],
			"al": func(k: float):
				var u := smoothstep(0.0, 0.22, k)
				var r := Basis(Vector3.BACK, -0.22 - 0.4 * u)      # se inclina girando la muñeca, con la mano quieta en el asa
				ac.global_transform = Transform3D(ti.basis * r, o1 + ti.basis * (asa - r * asa) + (Vector3(0, 0.012, 0) + (oj - c).normalized() * 0.045) * (1.0 - u))
				if int(k * 5.0) != int(_ult_gota):
					_ult_gota = k * 5.0
					ms.son("goteo", c, -14.0, 5.0, 1.5)}
	var ang0 := float(h0["ang"])
	var base: Basis = h0["base"]
	var s := -1.0 if lado < 0.0 else 1.0
	# un punto de la hoja a la altura del pecho, cerca del canto (en los ejes del pivote)
	var hc := GwPuertas._caja(piv)
	var lej := hc.position.z if absf(hc.position.z) > absf(hc.end.z) else hc.end.z
	var _hoja_d := Vector3(hc.get_center().x, 1.2 - (piv.global_position.y + 2.6), lej * 0.68)
	var _hoja_n := Vector3(1, 0, 0)
	if hc.size.x > hc.size.z:
		lej = hc.position.x if absf(hc.position.x) > absf(hc.end.x) else hc.end.x
		_hoja_d = Vector3(lej * 0.68, _hoja_d.y, hc.get_center().z)
		_hoja_n = Vector3(0, 0, 1)
	var mece := {"id": "bisagra", "tipo": "vaiven", "dir": Vector2.RIGHT, "meta": 9.0, "ojo": b + Vector3(1.6 * lado, 1.5, 0.6), "mira": b + Vector3(0, 1.2, -0.45 if float((h0["dir"] as Vector3).z) < 0.0 else 0.45), "txt": "Muévela despacio, que entre el aceite", "asas": func() -> Array:
			var g: GwGesto = re.gesto
			var m: Vector3 = piv.global_position + piv.global_basis * _hoja_d
			var u := (g._cam.global_position - m)
			u.y = 0.0
			return [[m, piv.global_basis * (_hoja_n * signf((piv.global_basis * _hoja_n).dot(u)))]],
		"pos": func(x: float): piv.basis = Basis(Vector3.UP, (ang0 if d["abierta"] else 0.0) + (x + 1.0) * 0.14 * s) * base, "snd": "puerta_crujido", "vol": -13.0, "oye": 5.0,
		"fin": func(): piv.basis = Basis(Vector3.UP, ang0) * base, "deja": func(): piv.basis = Basis(Vector3.UP, ang0) * base}
	ms.cadena([gota.bind(1.8, "La de arriba. Tres gotas, sin temblar"), gota.bind(1.05, "La del medio"), gota.bind(0.3, "Y la de abajo"), mece],
		func():
			juego.puertas.set_meta("mudas", ["-1"])
			ms.dice(["Nada. Ni un quejido.", "Queda aceite para las demás de aquí abajo. Las voy haciendo según paso."])
			fin.call(),
		func(): ac.queue_free())
var _ult_gota := 0.0

# ================================================================================================== 5 · el desagüe
const DESAG := Vector3(9.9, -2.588, -3.4)      # el de siempre (rastros.gd)
func _desague() -> void:
	if not juego.rastros:
		ms.pon("zarek/kit/desague", DESAG, 0.0)
	var b := OmniLight3D.new()
	b.light_color = Color(1.0, 0.8, 0.45)
	b.light_energy = 0.25
	b.omni_range = 0.5
	ms.add_child(b)
	b.global_position = DESAG + Vector3(0, 0.12, 0)
	b.name = "BrilloDesague"
	ms.lista["desague"] = {"n": "Lo que hay en el desagüe", "por": "Algo brilla debajo de la rejilla. A Tomás lo tuvieron aquí mismo.", "de": F.TALLER, "a": F.HUYE, "da": "El mechero de Tomás: seis llamas", "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR EL DESAGÜE", "t": "Mira qué brilla en el desagüe", "d": "Taller de Damian", "p": DESAG + Vector3(0, 0.05, 0), "snd": "goteo",
			"dice": ["Hay algo ahí abajo. Brilla. La rejilla no sale y la mano no me cabe.", "Con un alambre largo. Una percha de las de antes. Y un imán, si es de hierro."]},
		{"g": 1, "k": "coge", "txt": "COGER LA PERCHA", "t": "Busca una percha de alambre", "d": "Guardarropa", "sala": "Guardarropa", "m": "percha", "snd": "tintineo"},
		{"g": 1, "k": "coge", "txt": "COGER EL IMÁN", "t": "Busca un imán", "d": "Almacén del sótano", "sala": "Almacén", "m": "iman", "snd": "impacto_metal"},
		{"g": 2, "k": "hace", "txt": "PESCAR EN EL DESAGÜE", "t": "Pesca lo que hay en el desagüe", "d": "Taller de Damian", "p": DESAG + Vector3(0, 0.05, 0), "abre": _pesca}],
		"salta": func(): if is_instance_valid(b): b.queue_free()}
	ms.lista["desague"]["fin"] = func(): if is_instance_valid(b): b.queue_free()

func _pesca(fin: Callable) -> void:
	var c := DESAG
	var h := ms.ante(c, 1.0, 0.0) - c
	var ojo := c + h * 0.3 + Vector3(0, 0.62, 0)
	var ga := ms.pon("percha", c + Vector3(0, 0.3, 0), atan2(h.x, h.z))
	var al := ms.pon("gancho_alambre", c, atan2(h.x, h.z))
	al.visible = false
	var co := {"n": null, "w": 0.0}
	var sube := func(txt: String, meta: float, hi: float) -> Dictionary:
		return {"id": "pesca", "tipo": "tira", "dir": Vector2.UP, "meta": meta, "maxv": hi, "pierde": meta * 0.45, "ojo": ojo, "mira": c + Vector3(0, 0.05, 0), "txt": txt, "snd": "gw_rascar", "cada": 0.3, "vol": -16.0, "oye": 4.0, "codo_de": {"Right": Vector3(0.75, 0.8, 1.25)}, "asas": func() -> Array: return [[al.global_position + Vector3(0, 0.45, 0), Vector3.ZERO]],
			"al": func(k: float):
				co["w"] = float(co["w"]) + 0.05
				al.global_position = c + Vector3(sin(co["w"]) * 0.006, -0.34 + k * 0.4, cos(co["w"] * 0.7) * 0.004)
				if co["n"]:
					(co["n"] as Node3D).global_position = al.global_position + Vector3(0, -0.02, 0),
			"brusco": func():
				ms.son("tintineo", c, -4.0, 14.0, 1.5)
				juego.damian.oir(c, 10.0)
				juego.aviso("Se ha soltado. Otra vez, con más cuidado.")}
	ms.cadena([
		{"id": "borne", "tipo": "gira", "meta": 3.0, "ojo": ojo, "mira": c + Vector3(0, 0.16, 0), "txt": "Deshaz la percha: da vueltas al gancho", "snd": "gw_clic", "cada": 0.4, "vol": -14.0,
			"asas": func() -> Array: return [[ga.to_global(Vector3(0, 0.13, 0)), Vector3.ZERO], [ga.to_global(Vector3(0, 0.004, 0)), ga.global_basis.x.normalized()]],
			"al": func(k: float):              # plana delante de los ojos, con el gancho hacia la derecha; se va estirando
				var z := (ojo - (c + Vector3(0, 0.16, 0))).normalized()
				var y: Vector3 = re.gesto._cam.global_basis.x
				y = (y - z * y.dot(z)).normalized()
				ga.global_transform = Transform3D(Basis(y.cross(z) * (1.0 - k * 0.6), y * (1.0 + k * 0.8), z), c + Vector3(0, 0.16, 0) - y * (0.07 + k * 0.06)),
			"fin": func():
				ga.visible = false
				al.visible = true
				co["n"] = ms.pon("anillo", c, 0.0)},
		sube.bind("Engánchalo y sube. Muy despacio", 1.5, 0.34),
		func() -> Dictionary:
			(co["n"] as Node3D).queue_free()
			co["n"] = ms.pon("mechero", c, 0.4)
			juego.aviso("Un anillo. De mujer. No es de ninguno de nosotros. Y debajo hay algo más.")
			partida.vibrar(120, 0.6)
			return sube.call("Queda algo más hondo. Pesa", 2.2, 0.28)],
		func():
			if juego.evan:
				juego.evan.mano.coger(co["n"])
			partida.inventos.llevo["cerillas"] = 6
			ms.dice(["El mechero de Tomás. Lo tiró él: para que no se lo quitaran.", "Funciona. Seis chispas, siete. Ella no soporta el fuego." if partida.recuerda else "Funciona. Le queda gas para unas cuantas veces."])
			fin.call(),
		func():
			for n in [ga, al, co["n"]]:
				if n and is_instance_valid(n):
					(n as Node3D).queue_free())

# ================================================================================================== 6 · las alarmas del sótano
## Cuerdas con latas en tres puertas de abajo: de pie, suenan y viene. Agachado se pasa. Con unos alicates se quitan para siempre.
var _al: Array = []
var _t_suena := 0.0
func _alarmas() -> void:
	var ids := [GwRelato.P_TALLER]
	for d in juego.puertas.puertas:
		if String(d["lv"]) == "-1" and ids.size() < 3 and not String(d["id"]) in ids and String(d["k"]) != "secreta" and "Pasillo del sótano" in [String(d["lado_n"]), String(d["lado_menos_n"])] and ("Instalaciones" in [String(d["lado_n"]), String(d["lado_menos_n"])] or "Almacén" in [String(d["lado_n"]), String(d["lado_menos_n"])]):
			ids.append(String(d["id"]))
	for id in ids:
		var d: Dictionary = juego.puertas.por_id(id)
		var n := Vector3(float(d["n"][0]), 0, float(d["n"][1])).normalized()
		var dentro: bool = String(d["lado_n"]) != "Pasillo del sótano"
		var c: Vector3 = juego.puertas.centro(d)
		c.y = -2.6
		c += n * (0.62 if dentro else -0.62)
		var q := {"id": id, "p": c, "n": n, "u": n.cross(Vector3.UP).normalized(), "w": float(d["w"]) + 0.3, "antes": 0.0}
		q["nodo"] = _ristra(q)
		_al.append(q)
	var p0: Vector3 = (_al[0]["p"] as Vector3) + Vector3(0, 0.75, 0) if not _al.is_empty() else Vector3.INF
	var pasos := [{"g": 0, "k": "mira", "txt": "MIRAR LAS LATAS", "t": "Mira la cuerda con latas", "d": "Puerta del taller", "p": p0, "sin_mano": true,
			"dice": ["Latas en una cuerda, a la altura del pecho. Su timbre. Agachado se pasa por debajo.", "Con algo que corte alambre las quitaba. Una a una, y sujetándolas: si se cae una, suenan todas."]},
		{"g": 1, "k": "coge", "txt": "COGER LOS CORTAALAMBRES", "t": "Busca unos cortaalambres", "d": "Zona de contención no: antes, en el Almacén", "sala": "Almacén", "m": "cortaalambres", "snd": "impacto_metal"}]
	for i in _al.size():
		pasos.append({"g": 2, "k": "hace", "txt": "DESMONTAR LA ALARMA", "t": "Desmonta las alarmas del sótano", "d": "Una en cada puerta", "p": (_al[i]["p"] as Vector3) + Vector3(0, 0.75, 0), "abre": _desmonta.bind(i)})
	pasos[1]["d"] = "Almacén del sótano"
	ms.lista["alarmas"] = {"n": "Las alarmas", "por": "Ha puesto cuerdas con latas en las puertas de abajo. Si las rozo, viene.", "de": F.LLAVE, "a": F.HUYE, "da": "Sin alarmas abajo, y dos ristras de latas para ti", "pasos": pasos,
		"salta": func():
			for q in _al:
				if q["nodo"]:
					(q["nodo"] as Node3D).queue_free()
			_al.clear()}

## La cuerda de lado a lado de la puerta y cinco latas, cada una de su cordel. Todo cuelga de un nodo que se balancea.
const ALTO_C := 0.93
func _ristra(q: Dictionary) -> Node3D:
	var r := Node3D.new()
	ms.add_child(r)
	var n: Vector3 = q["n"]
	var u: Vector3 = q["u"]
	r.global_position = (q["p"] as Vector3) + Vector3(0, ALTO_C, 0)
	r.rotation.y = atan2(n.x, n.z)
	var w := float(q["w"]) * 0.5 + 0.06
	var pts := ms.comba(r.global_position - u * w, r.global_position + u * w, 0.075, 18)
	var so := MeshInstance3D.new()
	r.add_child(so)
	so.material_override = ms.mat("cuerda")
	ms.cable(pts, 0.0042, "cuerda", so)
	for s in [-1.0, 1.0]:
		ms.pon("clavo_pared", r.global_position + u * w * s, r.rotation.y, r)
	var la := []
	var nu := []
	for i in 5:
		var x := (i - 2) * 0.165 * float(q["w"]) / 1.1
		var t := x / (2.0 * w) + 0.5
		var arr: Vector3 = r.global_position + u * x - Vector3(0, sin(t * PI) * 0.075, 0)
		var cae: float = [0.105, 0.085, 0.115, 0.09, 0.1][i]
		var l: Node3D = ms.pon("lata_alarma_%d" % [1, 2, 3, 2, 1][i], arr - Vector3(0, cae, 0), r.rotation.y + i * 1.9, r)
		var h := MeshInstance3D.new()
		r.add_child(h)
		h.material_override = ms.mat("cuerda")
		ms.cable([arr, arr - Vector3(0, cae * 0.5, 0), arr - Vector3(0, cae, 0)], 0.0019, "cuerda", h)
		ms.cable([arr + Vector3(0, 0.0045, 0), arr - Vector3(0, 0.006, 0)], 0.0062, "cuerda", _hijo_malla(r))
		la.append({"n": l, "h": h, "a": arr, "c": cae})
		nu.append(arr - Vector3(0, cae * 0.45, 0))
	q["latas"] = la
	q["cordeles"] = nu
	return r

func _hijo_malla(r: Node3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	r.add_child(m)
	m.material_override = ms.mat("cuerda")
	return m

## Se cortan una a una, con los cortaalambres en la derecha y la lata sujeta con la izquierda para que no suene. Lo que se corta baja con la mano y
## se queda en el suelo, sin ruido.
func _desmonta(fin: Callable, i: int) -> void:
	var q: Dictionary = _al[i]
	var c: Vector3 = (q["p"] as Vector3) + Vector3(0, ALTO_C - 0.12, 0)
	var n: Vector3 = q["n"]
	var lado := 1.0 if (juego.player.global_position - c).dot(n) >= 0.0 else -1.0
	var ha := n * lado                                    # hacia Evan
	var der := Vector3.UP.cross(ha).normalized()          # su derecha
	var la: Array = q["latas"]
	var cor: Array = (q["cordeles"] as Array).duplicate()
	var ta := ms.pon("cortaalambres_a", c, 0.0)
	var tb := ms.pon("cortaalambres_b", c, 0.0)
	var baja := {}                                        # lo que ya está bajando: índice → segundos
	var est := {"i": 0, "iz": la[0]["n"].global_position, "ojo": cor[0]}
	var quita := func():
		for x in [ta, tb]:
			if is_instance_valid(x):
				(x as Node3D).queue_free()
	var ojo := func(p: Vector3) -> Vector3: return p + ha * 0.5 + Vector3(0, 0.17, 0) + der * 0.02
	var g := {"id": "corta", "delante": true, "modo": ["puno", "palma"], "tipo": "corta", "meta": 5.0, "cortes": cor, "desde_p": cor[0] + ha * 0.1 - Vector3(0, 0.1, 0) + der * 0.08, "ojo": ojo.call(cor[0]), "mira": cor[0], "alcance": 0.75,
		"txt": "Lleva los cortaalambres al cordel marcado", "cuesta": 0.75,
		"boca": func(p: Vector3, k: float, va: float):      # la boca en el cordel, los mangos hacia la mano derecha; al cortar, un golpe seco hacia atrás
			var cej: Vector3 = re.gesto._g.get("cej", Vector3(0.35, 0.9, -0.05))
			var ej := (ha * cej.x + der * cej.y + Vector3.UP * cej.z).normalized()       # +Z del modelo (los mangos)
			var arr := (Vector3.UP * 0.8 + ha * 0.35).slide(ej).normalized()
			var bas := Basis(arr.cross(ej), arr, ej)
			var o := p + ej * (0.03 + 0.05 * sin(clampf(va, 0.0, 1.0) * PI))
			var an := lerpf(0.2, 0.0, k) if va <= 0.0 else lerpf(0.0, 0.2, 1.0 - va)
			ta.global_transform = Transform3D(bas * Basis(Vector3.UP, -an), o)
			tb.global_transform = Transform3D(bas * Basis(Vector3.UP, an), o),
		"al": func(_k: float):
			var d := get_process_delta_time()
			var s: int = re.gesto._co_sig()
			if re.gesto._co_t > 0.0 and not re.gesto._co_ya.is_empty():
				s = re.gesto._co_ya[-1]
			if s < 0:
				return
			est["i"] = s
			est["ojo"] = (est["ojo"] as Vector3).lerp(cor[s], 1.0 - exp(-d * 4.5))
			re.gesto._g["ojo"] = ojo.call(est["ojo"])
			re.gesto._g["mira"] = est["ojo"]
			for x in baja:                                # con la mano hasta abajo de la vista, y de ahí al suelo
				baja[x] = float(baja[x]) + d
				var l: Node3D = la[x]["n"]
				if is_instance_valid(l):
					var t: float = baja[x]
					var suelo: float = (q["p"] as Vector3).y + 0.13
					l.global_position.y = maxf(suelo, lerpf(la[x]["y"], suelo, smoothstep(0.0, 1.0, t / 1.1))),
		"asas": func() -> Array:
			var x: int = est["i"]
			var l: Node3D = la[x]["n"]
			var eje := ta.global_basis.z
			return [[ta.global_position + eje * 0.098, eje * float(re.gesto._g.get("sg", 1.0))], [l.global_position + Vector3(0, -0.06, 0) - der * 0.04 + ha * 0.012, (der * 0.9 - ha * 0.1).normalized()]],
		"cortado": func(x: int):
			ms.son("gw_clac", cor[x], -15.0, 5.0, 2.1)
			(la[x]["h"] as MeshInstance3D).visible = false
			var pu: Vector3 = la[x]["a"]
			ms.cable([pu, pu - Vector3(0.002, 0.018, 0), pu - Vector3(-0.003, 0.034, 0.002)], 0.0019, "cuerda", _hijo_malla(q["nodo"]))      # el cabo que queda arriba
			la[x]["y"] = (la[x]["n"] as Node3D).global_position.y
			baja[x] = 0.0,
		"roza": func():
			ms.son("tintineo", c, 4.0, 30.0, 0.9)
			juego.damian.oir(c, 15.0)
			juego.aviso("Ha sonado. Más despacio…"),
		"deja": quita,
		"fin": func():
			quita.call()
			if q["nodo"]:
				(q["nodo"] as Node3D).queue_free()
				q["nodo"] = null
			ms.son("gw_cuerda", c, -8.0, 8.0)
			if _al.all(func(x): return x["nodo"] == null):
				partida.trampas.llevo["latas"] = int(partida.trampas.llevo["latas"]) + 2
				ms.dice(["La última. Ahora las latas son mías.", "Puedo ponerlas yo: así sabré cuándo viene él."])
			else:
				juego.aviso("Fuera. Queda otra igual en otra puerta.")
			fin.call()}
	# lo que ya se cortó y se dejó a medias no vuelve a colgar
	re.gesto.abrir(g)

func _alarmas_tick(delta: float) -> void:
	_t_suena -= delta
	if _al.is_empty() or re.fase < F.LLAVE:
		return
	var pl: AetherPlayerFP = juego.player
	var p := pl.global_position
	if p.y > -0.8 or p.y < -4.0:
		return
	for q in _al:
		if q["nodo"] == null:
			continue
		var v: Vector3 = p - q["p"]
		var s := v.dot(q["n"])
		var antes: float = q["antes"]
		q["antes"] = s
		if absf(v.dot(q["u"])) > float(q["w"]) * 0.5 or absf(s) > 0.6 or signf(antes) == signf(s) or pl.crouching or _t_suena > 0.0:
			continue
		_t_suena = 4.0
		ms.son("tintineo", q["p"] + Vector3(0, 0.8, 0), 8.0, 45.0, 0.85)
		ms.son("impacto_metal", q["p"] + Vector3(0, 0.6, 0), 0.0, 30.0, 1.6)
		partida.vibrar(140, 0.9)
		juego.aviso("¡Latas! Una cuerda con latas, de lado a lado de la puerta.")
		juego.damian.oir(q["p"], 26.0)
		var n: Node3D = q["nodo"]
		var tw := create_tween()
		for i in 6:
			tw.tween_property(n, "rotation:x", 0.35 * (1.0 if i % 2 == 0 else -1.0) * (1.0 - i / 7.0), 0.16)
		tw.tween_property(n, "rotation:x", 0.0, 0.2)

# ================================================================================================== 7 · la caja de Nora
const CINTAS := [Vector2(12.6, -39.4), Vector2(7.5, -48.0), Vector2(-2.0, -52.5)]
var _montones: Array = []
func _caja_nora() -> void:
	var ar := []
	var us := []
	for q in CINTAS:
		var t: Array = re.caza._arbol(q, us, 4.5)
		if t.is_empty():
			t = [q.x, q.y, 0.2]
		us.append(t)
		ar.append(t)
	var des := [Vector2(17.0, -39.0), Vector2(12.6, -39.4), Vector2(7.5, -48.0)]
	var ps := []
	for i in 3:
		var c := Vector2(float(ar[i][0]), float(ar[i][1]))
		re.caza._cinta(mu, ar[i], des[i], "cinta_nora")
		re.caza._cinta(mu, ar[i], des[i] + Vector2(0.4, 0.2), "cinta_nora")      # dos juntas: su seña
		var d: Vector2 = (des[i] - c).normalized()
		ps.append(Vector3(c.x + d.x * (float(ar[i][2]) + 0.7), 0.0, c.y + d.y * (float(ar[i][2]) + 0.7)))
	var mo := ms.pon("tierra", ps[2] + Vector3(0, -0.02, 0), 0.5)
	mo.scale = Vector3(0.75, 0.8, 0.75)
	_montones = [mo, ps[2]]
	ms.lista["caja_nora"] = {"n": "Dos cintas juntas", "por": "Nora ponía una cinta para el camino. Dos juntas significan otra cosa.", "de": F.BOSQUE, "a": F.AGUA, "da": "Vendas, pilas y una botella de fuego", "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LAS DOS CINTAS", "t": "Mira el árbol con dos cintas", "d": "Junto al camino de Nora", "p": (ps[0] as Vector3).lerp(Vector3(float(ar[0][0]), 0, float(ar[0][1])), 0.6) + Vector3(0, 1.35, 0), "r": 2.6,
			"dice": ["Dos cintas en el mismo árbol. Eso no marca el camino: era nuestro código de pequeños. «Aquí al lado hay algo».", "Y la punta señala fuera del sendero, hacia lo hondo."]},
		{"g": 1, "k": "ve", "r": 3.0, "t": "Sigue las cintas dobles", "d": "Fuera del camino", "p": ps[1], "dice": ["Otra pareja. Y vuelve a señalar."]},
		{"g": 2, "k": "ve", "r": 3.2, "t": "Sigue las cintas dobles", "d": "Hacia lo hondo del bosque", "p": ps[2], "dice": ["La última. Al pie hay tierra removida."]},
		{"g": 3, "k": "hace", "txt": "CAVAR CON LAS MANOS", "t": "Cava donde la tierra está removida", "d": "Al pie del árbol", "p": (ps[2] as Vector3) + Vector3(0, 0.12, 0), "r": 2.5, "abre": _cava}],
		"salta": func(): mo.visible = false}

func _cava(fin: Callable) -> void:
	var mo: Node3D = _montones[0]
	var p: Vector3 = _montones[1]
	var h := ms.ante(p, 1.0, 0.0) - p
	var yaw := atan2(h.x, h.z)
	var ca := ms.pon("caja_nora", p + Vector3(0, -0.12, 0), yaw)
	var ta := ms.pon("caja_nora_tapa", p + Vector3(0, -0.02, 0) - h * 0.095, yaw)
	var e0 := mo.scale
	var tb := ta.basis
	var monton := ms.pon("tierra", p + Basis(Vector3.UP, 1.2) * h * 0.62 + Vector3(0, -0.05, 0), 2.0)
	monton.scale = Vector3.ONE * 0.05
	var ojo := p + h * 0.55 + Vector3(0, 0.72, 0)
	ms.cadena([
		{"id": "cava", "cara": Vector3.UP, "tipo": "frota", "meta": 9.0, "juntas": false, "ojo": ojo, "mira": p, "txt": "Aparta la tierra con las dos manos", "snd": "paso_grava", "cada": 0.4, "vol": -4.0, "oye": 6.0,
			"al": func(k: float):
				mo.scale = Vector3(e0.x, e0.y * (1.0 - k * 0.7), e0.z)
				mo.position.y = p.y - 0.02 - k * 0.05
				monton.scale = Vector3.ONE * (0.05 + k * 0.45)},
		{"id": "cava", "cara": Vector3.UP, "tipo": "frota", "meta": 6.0, "juntas": false, "ojo": ojo - Vector3(0, 0.12, 0), "mira": p, "txt": "Hay algo duro. Sigue", "snd": "impacto_metal", "cada": 0.9, "vol": -14.0, "tono": 0.8, "oye": 6.0,
			"al": func(k: float):
				mo.position.y = p.y - 0.07 - k * 0.16
				ca.global_position.y = p.y - 0.12 + k * 0.05
				ta.global_position.y = p.y - 0.02 + k * 0.05},
		{"id": "capo", "tipo": "tira", "dir": Vector2.UP, "meta": 0.9, "vuelve": 0.5, "ojo": ojo - Vector3(0, 0.1, 0), "mira": p + Vector3(0, 0.05, 0), "txt": "La tapa está dura. Tira", "asas": func() -> Array:
				var x: Vector3 = re.gesto._cam.global_basis.x
				x.y = 0.0
				x = x.normalized()
				var o: Vector3 = ta.global_transform * Vector3(0, 0.012, 0.18)
				return [[o + x * 0.075, x], [o - x * 0.075, x]],
			"snd": "gw_crujido_casa", "cada": 0.3, "vol": -8.0, "tono": 1.8,
			"al": func(k: float): ta.basis = tb * Basis(Vector3.RIGHT, -1.9 * smoothstep(0.55, 1.0, k))}],
		func():
			mo.visible = false
			partida.vendas += 2
			partida.inventos.llevo["pilas"] = int(partida.inventos.llevo["pilas"]) + 1
			partida.inventos.llevo["coctel"] = int(partida.inventos.llevo["coctel"]) + 1
			ZarekSonido.en(juego, "gw_papeles", p, -8.0, 6.0)
			juego.historia.nota_extra("caja de Nora", "La letra de Nora", "Si estás leyendo esto, es que te acordabas de las dos cintas.\n\nHe enterrado la mitad de lo que llevo por si me quita la mochila. Vendas, pilas y la botella del camping: si se le prende la mecha y se tira, arde un buen rato. A él no le gusta. A ella, menos.\n\nSí. Hay una ella. La he visto en la ventana de arriba. No la mires mucho rato.\n\nVoy a intentar llegar a la carretera. Si no vuelvo, no me busquéis: id al pozo.")
			fin.call(),
		func():
			monton.queue_free()
			if not ms.hecha("caja_nora"):
				mo.scale = e0
				mo.position.y = p.y - 0.02
				ca.queue_free()
				ta.queue_free())

# ================================================================================================== 8 · no la dejes así
func _nora() -> void:
	var b := Basis(Vector3.UP, atan2(re.nora_d.x, re.nora_d.z))
	var pie: Vector3 = re.nora_p + b * Vector3(0.31, 0.12, 0.8)
	var ma := GwMundo.CABANA + Basis(Vector3.UP, GwMundo.CABANA_R) * Vector3(-1.7, 0.06, 0.5)
	ms.lista["nora"] = {"n": "No la dejes así", "por": "Le cierra la pierna uno de sus cepos. No voy a dejarla ahí, como un animal.", "de": F.VUELTA, "a": F.AGUA, "da": "Has perdido el miedo a un cepo: ahora los abres en la mitad de tiempo", "si": func(): return re.hechos.has("nora"), "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR EL CEPO", "t": "Vuelve con Nora", "d": "Donde la encontraste", "p": pie, "r": 2.5, "snd": "impacto_metal",
			"dice": ["El hierro le llega al hueso. Se arrastró hasta el árbol con esto puesto.", "Le quito esto. Y la tapo con algo. En la cabaña había una manta."]},
		{"g": 1, "k": "coge", "txt": "COGER LA MANTA", "t": "Coge una manta", "d": "Cabaña del cazador", "p": ma, "m": "greywood/hogar/sabanas_dobladas"},
		{"g": 2, "k": "hace", "txt": "ABRIR EL CEPO", "t": "Quítale el cepo a Nora", "d": "Junto a ella", "p": pie, "r": 2.5, "abre": _suelta_nora},
		{"g": 3, "k": "hace", "txt": "TAPARLA", "t": "Tapa a Nora", "d": "Junto a ella", "p": re.nora_p + Vector3(0, 0.6, 0) + re.nora_d * 0.2, "r": 2.6, "abre": _tapa_nora}],
		"salta": func(): _manta_nora(1.0); re.hechos["maña_cepo"] = true}

func _suelta_nora(fin: Callable) -> void:
	var b := Basis(Vector3.UP, atan2(re.nora_d.x, re.nora_d.z))
	var c: Vector3 = re.nora_p + b * Vector3(0.31, 0.06, 0.8)
	var ojo := c + b * Vector3(-0.1, 0.72, 0.55)
	# las palmas en los dos muelles del cepo, apretando hacia abajo
	var pal := func() -> Array:
		var x := re.gesto._cam.global_basis.x
		x.y = 0.0
		x = x.normalized()
		var h := 0.075 - 0.03 * re.gesto.k
		return [[c + x * 0.15 + Vector3(0, h, 0), Vector3.UP], [c - x * 0.15 + Vector3(0, h, 0), Vector3.UP]]
	ms.cadena([
		{"id": "dientes", "asas": pal, "tipo": "tira", "dir": Vector2.DOWN, "meta": 2.4, "vuelve": 0.9, "ojo": ojo, "mira": c, "txt": "Abre los dientes. No los sueltes", "snd": "gw_crujido_casa", "cada": 0.4, "tono": 1.8, "vol": -6.0},
		{"id": "dientes", "asas": pal, "tipo": "quieto", "meta": 3.0, "ojo": ojo, "mira": c, "txt": "Aguántalo abierto mientras sale la pierna", "snd": ""}],
		func():
			ms.son("cepo_salta", c, 0.0, 26.0, 0.9)
			juego.damian.oir(c, 16.0)
			re.hechos["maña_cepo"] = true
			juego.aviso("Fuera. Ha sonado mucho. Me da igual.")
			fin.call())

var _manta: Node3D
func _manta_nora(k: float) -> void:
	if _manta == null:
		_manta = ms.pon("manta_nora", re.nora_p, atan2(re.nora_d.x, re.nora_d.z))
		if _manta == null:
			return
		_corta_manta()
	# se ve de los pies hasta donde va; en el borde, lo que falta por subir va enrollado
	var u := clampf(k, 0.0, 1.0) * _tiras.size()
	for i in _tiras.size():
		(_tiras[i] as Node3D).visible = i <= u
	_rollo.visible = k < 0.999
	if _rollo.visible:
		var pf: PackedVector3Array = _perfil[clampi(int(u), 0, _perfil.size() - 1)]
		var l := []
		for q in pf:
			l.append(_manta.global_transform * (q + Vector3(0, 0.03, -0.01)))
		ms.cable(l, 0.042 * (1.0 - 0.45 * k), "", _rollo)

var _tiras: Array = []
var _perfil: Array = []
var _rollo: MeshInstance3D
func _borde(k: float) -> Vector3:
	var pf: PackedVector3Array = _perfil[clampi(int(k * _tiras.size()), 0, _perfil.size() - 1)]
	return _manta.global_transform * pf[pf.size() / 2]
## La manta ya caída sobre ella (tela calculada), en tiras de los pies a la cabeza.
func _corta_manta() -> void:
	var mi: MeshInstance3D = _manta.find_children("*", "MeshInstance3D", true, false)[0]
	var t := _manta.global_transform.affine_inverse() * mi.global_transform
	var f := mi.mesh.get_faces()
	for i in f.size():
		f[i] = t * f[i]
	var z0 := -INF
	var z1 := INF
	for v in f:
		z0 = maxf(z0, v.z)
		z1 = minf(z1, v.z)
	const N := 44
	var st := []
	for i in N:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		s.set_smooth_group(0)
		st.append(s)
		var pf := PackedVector3Array()
		for j in 13:
			pf.append(Vector3(0, -9, lerpf(z0, z1, (i + 0.5) / N)))
		_perfil.append(pf)
	var x0 := t * mi.mesh.get_aabb()
	# normales suaves: la media de las caras que tocan cada punto
	var no := {}
	for i in range(0, f.size(), 3):
		var n := (f[i + 2] - f[i]).cross(f[i + 1] - f[i])
		for j in 3:
			var q := f[i + j].snapped(Vector3.ONE * 0.0005)
			no[q] = no.get(q, Vector3.ZERO) + n
	for i in range(0, f.size(), 3):
		var k := clampi(int((z0 - (f[i].z + f[i + 1].z + f[i + 2].z) / 3.0) / (z0 - z1) * N), 0, N - 1)
		for j in 3:
			(st[k] as SurfaceTool).set_normal((no[f[i + j].snapped(Vector3.ONE * 0.0005)] as Vector3).normalized())
			(st[k] as SurfaceTool).add_vertex(f[i + j])
			var x := clampi(int((f[i + j].x - x0.position.x) / x0.size.x * 13.0), 0, 12)
			if f[i + j].y > _perfil[k][x].y:
				_perfil[k][x] = Vector3(f[i + j].x, f[i + j].y, _perfil[k][x].z)
	for i in N:
		var a := []
		for q in _perfil[i]:
			if q.y > -5.0:
				a.append(q)
		_perfil[i] = PackedVector3Array(a)
	mi.visible = false
	var mt: Material = ms.mat("manta_v")
	for i in N:
		var m := MeshInstance3D.new()
		m.mesh = (st[i] as SurfaceTool).commit()
		m.material_override = mt
		_manta.add_child(m)
		_tiras.append(m)
	_rollo = ms.cable([Vector3.ZERO, Vector3.RIGHT], 0.04, "manta_v")

## Los párpados: los ojos se quedan del color de la piel.
func _cierra_ojos() -> void:
	for mi: MeshInstance3D in re._nora.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).contains("high") or String(mi.get_parent().name).contains("high"):
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.4, 0.33, 0.31)
			m.roughness = 0.75
			mi.material_override = m
func _abre_ojos() -> void:
	for mi: MeshInstance3D in re._nora.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).contains("high") or String(mi.get_parent().name).contains("high"):
			mi.material_override = null

func _tapa_nora(fin: Callable) -> void:
	var b := Basis(Vector3.UP, atan2(re.nora_d.x, re.nora_d.z))
	var c: Vector3 = re.nora_p + b * Vector3(0, 0.45, 0.4)
	var ojo := re.nora_p + b * Vector3(0.12, 1.35, 1.55)
	if juego.ambiente:
		juego.ambiente.callar(14.0)
	ms.cadena([
		{"id": "parpados", "tipo": "quieto", "meta": 3.0, "ojo": re.nora_p + b * Vector3(0.1, 0.98, 0.72), "mira": re.nora_p + b * Vector3(0.01, 0.66, 0.0), "txt": "Ciérrale los ojos", "snd": "",
			"asas": func() -> Array:             # las yemas sobre los párpados, bajando despacio
				return [[re.nora_p + b * Vector3(0.014, 0.695 - 0.03 * re.gesto.k, 0.012), (b * Vector3(0, 0.25, 1)).normalized()]],
			"fin": func(): _cierra_ojos()},
		{"id": "tapa_nora", "tipo": "tira", "dir": Vector2.UP, "meta": 1.6, "maxv": 1.4, "ojo": ojo, "mira": c, "sigue": func() -> Vector3: return _borde(re.gesto.k) if _manta and not _perfil.is_empty() else c, "txt": "Súbele la manta. Despacio", "snd": "cortina", "cada": 0.7, "vol": -14.0,
			"asas": func() -> Array:             # las dos manos en el rollo que va subiendo
				var pf: PackedVector3Array = _perfil[clampi(int(re.gesto.k * _tiras.size()), 0, _perfil.size() - 1)] if not _perfil.is_empty() else PackedVector3Array([Vector3.ZERO, Vector3.ZERO])
				var a := _manta.global_transform * (pf[int(pf.size() * 0.28)] + Vector3(0, 0.055, 0))
				var z := _manta.global_transform * (pf[int(pf.size() * 0.72)] + Vector3(0, 0.055, 0))
				return [[z, Vector3.ZERO], [a, Vector3.ZERO]] if (z - a).dot(re.gesto._cam.global_basis.x) > 0.0 else [[a, Vector3.ZERO], [z, Vector3.ZERO]],
			"al": func(k: float): _manta_nora(k)}],
		func():
			_manta_nora(1.0)
			ms.dice(["Ya está, Nora. Ya no tienes frío.", "Me voy a acordar de por dónde has ido. De cada cinta."])
			fin.call(),
		func():
			if not ms.hecha("nora") and _manta:
				_rollo.queue_free()
				_tiras.clear()
				_perfil.clear()
				_manta.queue_free()
				_manta = null)

# ================================================================================================== 9 · el tronco del barranco
var _tapon: StaticBody3D
func _tronco() -> void:
	# sin calzar, no se sube (y calzado, se cruza con equilibrio): una valla que solo nota Evan
	const CAPA := 1 << 18
	_tapon = StaticBody3D.new()
	_tapon.collision_layer = CAPA
	_tapon.collision_mask = 0
	ms.add_child(_tapon)
	for s in [-1.0, 1.0]:
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.3, 2.4, 1.5)
		cs.shape = bx
		_tapon.add_child(cs)
		cs.global_position = GwMundo.PUENTE + Vector3(4.55 * s, 1.1, 0)
	juego.player.collision_mask |= CAPA
	var w := GwMundo.PUENTE + Vector3(-5.0, 0.22, 0)
	ms.lista["tronco"] = {"n": "El tronco del barranco", "por": "El árbol caído rueda en cuanto lo piso. Nora pasó corriendo; yo quiero llegar.", "de": F.BOSQUE, "a": F.POZO, "da": "El tronco ya no rueda: se puede cruzar en los dos sentidos", "pasos": [
		{"g": 0, "k": "mira", "txt": "PROBAR EL TRONCO", "t": "Cruza el barranco por el árbol caído", "d": "Las cintas siguen al otro lado", "p": w + Vector3(0.5, 0.1, 0), "r": 2.6, "sin_mano": true, "snd": "gw_rama",
			"dice": ["Rueda. Un cuarto de vuelta y me tira abajo.", "Hay que calzarlo: dos cuñas, una a cada lado, y algo para clavarlas. O bajar al barranco y dar toda la vuelta."]},
		{"g": 1, "k": "coge", "txt": "COGER LA CUÑA", "t": "Busca dos cuñas de leña", "d": "Donde alguien cortaba leña, cerca del tronco", "p": Vector3(36.4, 0.03, -36.6), "m": "cuna", "snd": "impacto_madera"},
		{"g": 1, "k": "coge", "txt": "COGER LA CUÑA", "t": "Busca dos cuñas de leña", "d": "Cerca del tronco", "p": Vector3(31.2, 0.03, -38.4), "m": "cuna", "snd": "impacto_madera"},
		{"g": 1, "k": "coge", "txt": "COGER EL MAZO", "t": "Busca un mazo para clavarlas", "d": "Cerca del tronco", "p": Vector3(38.2, 0.055, -44.0), "m": "mazo", "snd": "impacto_madera"},
		{"g": 2, "k": "hace", "txt": "CALZAR EL TRONCO", "t": "Calza el tronco por los dos lados", "d": "En la orilla", "p": w, "r": 2.6, "abre": _calza},
		{"g": 3, "k": "hace", "txt": "CRUZAR EL TRONCO", "t": "Cruza el barranco", "d": "Guarda el equilibrio", "p": w + Vector3(0.6, 0.15, 0), "r": 2.6, "abre": _cruza}],
		"salta": func(): _cunas()}

var _cu: Array = []
func _cunas(k0 := 1.0, k1 := 1.0) -> void:
	if _cu.is_empty():
		for s in [-1.0, 1.0]:
			var n := ms.pon("cuna", Vector3.ZERO, PI / 2 * s)
			_cu.append(n)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		(_cu[i] as Node3D).global_position = GwMundo.PUENTE + Vector3(-4.35, 0.07, s * lerpf(0.62, 0.42, [k0, k1][i]))
		(_cu[i] as Node3D).rotation.y = PI / 2 * s

func _calza(fin: Callable) -> void:
	var kk := [0.0, 0.0]
	_cunas(0.0, 0.0)
	var pi := ms.pon("mazo", GwMundo.PUENTE, 0.0)
	var lado := func(i: int) -> Dictionary:
		var s := -1.0 if i == 0 else 1.0
		var c := GwMundo.PUENTE + Vector3(-4.35, 0.12, s * 0.62)
		return {"id": "machaca", "tipo": "golpes", "meta": 9.0, "ojo": c + Vector3(-0.12, 0.8, s * 0.95), "mira": c + Vector3(0, 0, s * 0.1), "txt": ["Clava la cuña. Golpes secos", "Ahora la del otro lado"][i], "snd": "golpe_madera", "vol": 2.0, "oye": 11.0, "asas": func() -> Array: return [[pi.global_position, pi.global_basis.x]],
			"al": func(k: float):
				kk[i] = k
				_cunas(kk[0], kk[1])
				ms.mazo(pi, c + Vector3(0, -0.01, s * (0.155 - k * 0.2)), Vector3(0, 0, -s), Vector3(s * 0.75, 0.55, s * 0.4), 1.0 - re.gesto._pulso)}
	ms.cadena([lado.bind(0), lado.bind(1)], func():
		_cunas()
		juego.aviso("No se mueve. Ahora, los brazos abiertos y sin mirar abajo.")
		fin.call(), func():
			pi.queue_free()
			if not ms.paso_hecho("tronco", 4) and (kk[0] < 1.0 or kk[1] < 1.0):
				for n in _cu:
					(n as Node3D).queue_free()
				_cu.clear())

func _cruza(fin: Callable) -> void:
	var pl: AetherPlayerFP = juego.player
	var s := 1.0 if pl.global_position.x < GwMundo.PUENTE.x else -1.0
	var b := Basis(Vector3.UP, 0.04)
	var a0 := GwMundo.PUENTE + b * Vector3(-5.05 * s, 0.08, 0)
	var a1 := GwMundo.PUENTE + b * Vector3(5.25 * s, 0.08, 0)
	var g: GwGesto = re.gesto
	var pie := func(k: float) -> Vector3:
		return a0.lerp(a1, k) + Vector3(0, 0.2 * smoothstep(0.0, 0.06, k) * (1.0 - smoothstep(0.95, 1.0, k)), 0)
	var pasos := [0]
	g.abrir({"id": "tronco", "tipo": "equilibrio", "meta": 15.0, "dif": [0.62, 0.85, 1.05, 1.2][partida.dif], "ojo": a0, "mira": a1, "txt": "Inclínate al lado contrario del que te caes", "snd": "gw_rama",
		"camara": func() -> Transform3D:
			var p: Vector3 = pie.call(g.k)
			var paso := sin(g.k * 60.0) * 0.012
			var t := Transform3D(Basis(), p + Vector3(0, 1.6 - absf(g.th) * 0.06 + paso, g.th * 0.16 * s)).looking_at(p + Vector3(3.0 * s, 0.75, 0), Vector3.UP)
			return t * Transform3D(Basis(Vector3.BACK, -g.th * 0.42), Vector3.ZERO),
		"seg": func() -> float: return clampf(1.5 + g.th * 1.5, 0.02, 2.97),
		"manos_en": func() -> Array: return [null, null],
		"al": func(k: float):
			if int(k * 17.0) > pasos[0]:
				pasos[0] = int(k * 17.0)
				ms.son("paso_madera", g._cam.global_position - Vector3(0, 1.5, 0) if g._cam else a0, -8.0, 9.0, 0.8),
		"cae": func():
			var p: Vector3 = pie.call(g.k)
			pl.global_position = p + Vector3(0, 0.1, 0.62 * signf(g.th) * s)
			pl.velocity = Vector3(0, -0.5, 1.4 * signf(g.th) * s)
			ms.son("gw_rama", p, 4.0, 30.0, 0.7)
			ms.luego(0.8, func():
				partida.danar([8.0, 14.0, 18.0, 22.0][partida.dif], "casa")
				pl.shake(3.0)
				juego.aviso("Al fondo. No me he roto nada. Por el norte se sale, y vuelta a empezar.")),
		"fin": func():
			pl.global_position = a1 + Vector3(0.35 * s, 0.05, 0)
			pl.velocity = Vector3.ZERO
			fin.call(),
		"deja": func():
			if g.k > 0.02 and absf(g.th) < 1.0:       # lo deja a mitad: se agarra y vuelve a gatas
				pl.global_position = a0 + Vector3(-0.35 * s, 0.05, 0)})

# ================================================================================================== 10 · la emisora del puesto de caza
var _ra := {}
var _t_est := 0.0
func _radio() -> void:
	var p := GwMundo.TORRE + Vector3(0.35, 5.69, -0.82)
	var n := ms.pon("radio_puesto", p, 0.0)
	var man := ms.pon("radio_mando", p + Vector3(0, 0.07, 0.092), 0.0)
	var agu := ms.pon("aguja_mano", p + Vector3(-0.1, 0.15, 0.099), 0.0)
	agu.scale = Vector3(0.9, 0.9, 0.9)
	_ra = {"p": p, "n": n, "man": man, "agu": agu}
	ms.lista["radio"] = {"n": "La emisora del puesto", "por": "Damian tiene aquí arriba una emisora. Por algo será.", "de": F.BOSQUE, "a": F.AGUA, "da": "Tu radio chasquea cuando Damian está cerca, aunque no lo veas", "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LA EMISORA", "t": "Mira la emisora del puesto de caza", "d": "Arriba, en el puesto", "p": p + Vector3(0, 0.12, 0.05), "snd": "gw_clic",
			"dice": ["Del ejército. Le falta la antena y las pilas están sulfatadas.", "Desde aquí arriba, con una antena en condiciones, se tiene que coger algo."]},
		{"g": 1, "k": "coge", "txt": "COGER LA ANTENA", "t": "Busca la antena de la emisora", "d": "Tirada al pie del puesto, entre la hierba", "p": GwMundo.TORRE + Vector3(3.4, 0.03, 2.6), "m": "antena", "tumba": Vector3(PI / 2, 0, 0.3), "snd": "tintineo"},
		{"g": 1, "k": "coge", "txt": "COGER LAS PILAS", "t": "Busca pilas grandes", "d": "Al otro lado del puesto, en una caja", "p": GwMundo.TORRE + Vector3(-4.2, 0.03, -2.2), "m": "zarek/objetos/s_pila", "alto": 0.09, "snd": "impacto_metal"},
		{"g": 2, "k": "hace", "txt": "MONTAR LA EMISORA", "t": "Monta la antena y busca una señal", "d": "Arriba, en el puesto", "p": p + Vector3(0, 0.12, 0.05), "abre": _sintoniza}],
		"salta": func(): _antena(1.0)}

func _antena(k: float) -> void:
	if not _ra.has("ant"):
		_ra["ant"] = ms.pon("antena", Vector3.ZERO, 0.0)
	(_ra["ant"] as Node3D).global_position = (_ra["p"] as Vector3) + Vector3(0.14, 0.262 + (1.0 - k) * 0.035, -0.05)
	(_ra["ant"] as Node3D).rotation = Vector3((1.0 - k) * 0.06, -k * 9.0, (1.0 - k) * 0.05)

func _sintoniza(fin: Callable) -> void:
	var p: Vector3 = _ra["p"]
	var es := AudioStreamPlayer3D.new()
	es.stream = ZarekSonido.uno("estatica")
	es.volume_db = -14.0
	es.unit_size = 2.0
	ms.add_child(es)
	es.global_position = p
	es.finished.connect(es.play)
	_antena(0.0)
	ms.cadena([
		{"id": "bombilla", "tipo": "gira", "meta": 3.5, "ojo": p + Vector3(0.05, 0.42, 0.55), "mira": p + Vector3(0.14, 0.3, -0.05), "asas": func() -> Array: return [[(_ra["ant"] as Node3D).to_global(Vector3(0, 0.035, 0)), Vector3.ZERO]], "txt": "Enrosca la antena", "snd": "gw_clic", "cada": 0.35, "vol": -12.0,
			"al": func(k: float): _antena(k), "fin": func(): es.play()},
		{"id": "dial", "tipo": "busca", "meta": 3.0, "aguanta": 2.4, "ojo": p + Vector3(0, 0.26, 0.5), "mira": p + Vector3(0, 0.12, 0.08), "txt": "Gira el dial. Donde se limpie el ruido, espera", "mano_en": func() -> Vector3: return p + Vector3(0.02, 0.07, 0.11),
			"senal": func(q: Array):
				es.volume_db = lerpf(-10.0, -34.0, q[0])
				es.pitch_scale = 1.0 + float(q[1]) * 0.15
				(_ra["agu"] as Node3D).global_position.x = p.x + float(q[1]) * 0.1
				(_ra["man"] as Node3D).rotation.z = -float(q[1]) * 2.6,
			"paso": func(n: int): _emision(n, p)}],
		func():
			ms.dice(["Respira. Es él. Lleva una emisora encima y no la apaga nunca.", "He puesto mi radio en la suya. Cuando esté cerca, chasqueará."])
			fin.call(),
		func():
			es.queue_free()
			if not ms.hecha("radio") and _ra.has("ant"):
				(_ra["ant"] as Node3D).queue_free()
				_ra.erase("ant"))

func _emision(n: int, p: Vector3) -> void:
	if n == 1:
		ms.son("cinta_k7", p, -6.0, 8.0)
		juego.aviso("Una emisora de noticias. Dicen la fecha. Es hoy. Fuera el mundo sigue.")
	elif n == 2:
		for i in 3:
			ms.luego(i * 0.5, func(): ms.son("gw_clic", p, 2.0, 10.0, 1.3))
		juego.aviso("Tres toques. Tres toques. ¡Inés! La misma frecuencia que mi radio.")
	else:
		ms.son("damian_resp", p, 0.0, 10.0, 0.8)
		partida.vibrar(200, 0.8)
		if juego.evan:
			juego.evan.asustar(0.9)

## Con la radio en la frecuencia de Damian: chasquidos que se aprietan según se acerca.
func _radio_tick(delta: float) -> void:
	if not ms.hecha("radio") or ms._saltadas.has("radio") or re.fase >= F.JUEGA:
		return
	_t_est -= delta
	if _t_est > 0.0:
		return
	var dm: GwDamian = juego.damian
	var d := dm.global_position.distance_to(juego.player.global_position) + absf(dm.global_position.y - juego.player.global_position.y) * 2.0
	if d > 15.0 or dm.estado == GwDamian.S.PERSIGUE:
		_t_est = 0.6
		return
	_t_est = lerpf(0.35, 3.2, clampf((d - 3.0) / 12.0, 0.0, 1.0)) * randf_range(0.8, 1.2)
	ms.son("gw_clic", juego.player.camera.global_position + Vector3(0, -0.5, 0), lerpf(-10.0, -24.0, d / 15.0), 4.0, randf_range(1.5, 2.0))
	partida.vibrar(14, lerpf(0.6, 0.2, d / 15.0))

# ================================================================================================== 11 · la emisora de los Mora
var _em := {}
func _emisora() -> void:
	var ve: GwVecinos = partida.lugares.vecinos
	if ve == null:
		return
	for n in ve._s.find_children("*", "Node3D", false, false):
		var q := (n as Node3D).global_position
		if q.distance_to(ve._en(0.62, GwVecinos.S + 0.98, 2.0)) < 0.25 or q.distance_to(ve._en(0.58, GwVecinos.S + 0.98, 2.38)) < 0.25:
			(n as Node3D).visible = false
	var yaw := GwVecinos.YAW - PI / 2
	var p := ve._en(0.70, GwVecinos.S + 0.985, 1.98)
	var k := ve._en(0.44, GwVecinos.S + 0.985, 2.28)
	var ra := ms.pon("radio_puesto", p, yaw)
	ra.visible = true
	ms.pon("morse_base", k, yaw)
	var ll := ms.pon("morse_llave", k + Vector3(0, 0.036, 0), yaw)
	_em = {"p": p, "k": k, "ll": ll, "yaw": yaw, "b": Basis(Vector3.UP, yaw)}
	var bz := GwVecinos.BUZON
	ms.lista["emisora"] = {"n": "La emisora de los Mora", "por": "Elías Mora era radioaficionado. Si su emisora vive, alguien puede oírme.", "de": F.BOSQUE, "a": F.POZO, "da": "Damian ha oído tu mensaje: ha salido a buscarte lejos de la casa", "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LA EMISORA", "t": "Mira la emisora de los Mora", "d": "Casa de los vecinos, al oeste", "p": p + Vector3(0, 0.1, 0), "snd": "gw_clic",
			"dice": ["Una emisora con su llave de morse. Los cables de la batería cuelgan. No hay batería.", "Y el hilo de la antena está suelto: entraba por la ventana. Hay que volver a tenderlo."]},
		{"g": 1, "k": "coge", "txt": "COGER LA BATERÍA", "t": "Busca una batería que aún tenga carga", "d": "Junto al buzón, en el camino", "p": bz + Vector3(1.2, 0.02, 0.9), "m": "zarek/objetos/s_bateria", "snd": "impacto_metal"},
		{"g": 1, "k": "coge", "txt": "COGER EL ROLLO DE HILO", "t": "Busca hilo de antena", "d": "Alrededor de la casa de los Mora", "p": ve._en(-5.2, -GwVecinos.S * 0.0 + 0.03, 1.4), "m": "cable_rollo"},
		{"g": 2, "k": "hace", "txt": "CONECTAR LA EMISORA", "t": "Conecta la batería y la antena", "d": "Casa de los vecinos", "p": p + Vector3(0, 0.1, 0), "abre": _conecta},
		{"g": 3, "k": "hace", "txt": "PEDIR AYUDA EN MORSE", "t": "Pide ayuda: tres cortos, tres largos, tres cortos", "d": "Casa de los vecinos", "p": k + Vector3(0, 0.05, 0), "abre": _morse}]}

func _conecta(fin: Callable) -> void:
	var b: Basis = _em["b"]
	var p: Vector3 = _em["p"]
	var c := p + b * Vector3(-0.02, 0.02, 0.2)
	var a0 := p + b * Vector3(-0.3, 0.01, 0.05)
	var ba := ms.pon("zarek/objetos/s_bateria", a0, _em["yaw"])
	partida.lugares._apagar(ba, Color(0.55, 0.55, 0.56))
	var bornes := [p + b * Vector3(-0.09, 0.2, 0.1), p + b * Vector3(0.0, 0.2, 0.1), p + b * Vector3(0.09, 0.2, 0.1)]
	var de := [a0 + b * Vector3(-0.04, 0.17, 0.0), a0 + b * Vector3(0.05, 0.17, 0.0), p + b * Vector3(0.32, 0.45, 0.0)]
	var co := ["rojo_v", "negro_h", "cobre"]
	var l := []
	var hi := []
	for i in 3:
		var n := Node3D.new()
		ms.add_child(n)
		n.global_position = c + b * Vector3([0.13, -0.12, 0.0][i], [-0.0, 0.0, 0.03][i], [0.1, 0.08, 0.13][i])
		hi.append(ms.cable(ms.comba(de[i], n.global_position, 0.04, 8), 0.0035, co[i]))
		l.append({"n": n, "a": bornes[i], "mal": bornes.filter(func(q): return q != bornes[i])})
	re.gesto.abrir({"id": "cables", "tipo": "arrastra", "meta": 3.0, "radio": 0.026, "sin_pista": true, "ojo": p + b * Vector3(0, 0.42, 0.62), "mira": p + b * Vector3(0, 0.12, 0.08), "txt": "De izquierda a derecha: rojo, negro, antena", "piezas": l,
		"mueve": func(i: int, n: Node3D): ms.cable(ms.comba(de[i], n.global_position, 0.04, 8), 0.0035, "", hi[i]),
		"puesta": func(_i: int): ms.son("gw_clic", p, -6.0),
		"mal": func(i: int):
			ms.cable(ms.comba(de[i], l[i]["o"], 0.04, 8), 0.0035, "", hi[i])
			ms.son("estatica", p, -8.0, 9.0, 1.6)
			partida.danar(2.0, "casa")
			juego.aviso("¡Ah! Ese no va ahí."),
		"fin": func():
			ms.son("estatica", p, -10.0, 9.0)
			juego.aviso("Se enciende. La aguja se mueve. ¡Hay corriente!")
			fin.call(),
		"deja": func():
			ba.queue_free()
			for x in hi:
				(x as Node3D).queue_free()
			for q in l:
				(q["n"] as Node3D).queue_free()})

var _tono: AudioStreamPlayer
func _morse(fin: Callable) -> void:
	if _tono == null:
		_tono = AudioStreamPlayer.new()
		var w := AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = 22050
		var d := PackedByteArray()
		for i in 2205:
			var v := int(sin(TAU * 640.0 * i / 22050.0) * 7000.0)
			d.append(v & 0xFF)
			d.append((v >> 8) & 0xFF)
		w.data = d
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = 2205
		_tono.stream = w
		_tono.volume_db = -16.0
		ms.add_child(_tono)
	var b: Basis = _em["b"]
	var k: Vector3 = _em["k"]
	var ll: Node3D = _em["ll"]
	re.gesto.abrir({"id": "morse", "tipo": "ritmo", "clave": "... --- ...", "meta": 1.0, "ojo": k + b * Vector3(-0.06, 0.36, 0.3), "mira": k + b * Vector3(-0.03, 0.03, -0.05), "txt": "Toque corto, punto. Dejándolo puesto, raya",
		"mano_en": func() -> Vector3: return k + b * Vector3(0, 0.07 - (0.008 if re.gesto.apoya else 0.0), 0.066),
		"tecla": func(si: bool):
			ll.rotation = Vector3(0.05 if si else 0.0, _em["yaw"], 0)
			ms.son("gw_clic", k, -10.0, 5.0, 1.5)
			_tono.playing = si,
		"fin": func():
			_tono.playing = false
			if juego.ambiente:
				juego.ambiente.callar(16.0)
			juego.aviso("Enviado. Que haya alguien. Que haya alguien, por favor.")
			ms.luego(6.0, func():
				var t := 0.0
				for q in "...---...":
					var dura := 0.12 if q == "." else 0.36
					ms.luego(t, func(): _tono.playing = true)
					ms.luego(t + dura, func(): _tono.playing = false)
					t += dura + 0.16
				juego.aviso("¡Contestan! Es… es lo mismo. Repiten lo mismo que he mandado."))
			ms.luego(12.0, func():
				for i in 3:
					ms.luego(i * 0.5, func(): ms.son("gw_clic", k, 4.0, 12.0, 1.3))
				partida.vibrar(200, 0.9)
				ms.ac.llaman_pared()
				juego.aviso("Tres toques. No en la emisora: en la pared. Es él. Siempre ha sido él."))
			ms.luego(17.0, func():
				juego.damian.llamar(GwVecinos.SITIO + Vector3(2.0, 0, 3.5)) if juego.damian.planta == "ext" else null
				juego.aviso("Tengo que salir de aquí. Ya.")
				fin.call()),
		"deja": func(): _tono.playing = false})

# ================================================================================================== 12 · la compuerta
const COMP := Vector3(-20.95, -8.45, -25.22)
const SALA_C := Vector3(-23.2, -8.48, -25.7)
var _co := {}
func _compuerta() -> void:
	ms.pon("compuerta_marco", COMP, -PI / 2)
	var ho := ms.pon("compuerta_hoja", COMP, -PI / 2)
	var cu := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.25, 2.4, 2.2)
	cs.shape = bx
	cu.collision_layer = 1 | GwOido.CAPA
	cu.collision_mask = 0
	cu.add_child(cs)
	ms.add_child(cu)
	cu.global_position = COMP + Vector3(0, 1.1, 0)
	var w := juego.get_world_3d().direct_space_state
	var h := w.intersect_ray(PhysicsRayQueryParameters3D.create(SALA_C + Vector3(0.2, 1.1, 0), SALA_C + Vector3(0.2, 1.1, -5.0), 1))
	var pz: float = float(h["position"].z) + 0.12 if not h.is_empty() else SALA_C.z - 2.0
	var rb := Vector3(SALA_C.x + 0.2, SALA_C.y - 0.03, pz)
	ms.pon("rueda_base", rb, 0.0)
	juego._caja(rb + Vector3(0, 0.7, 0.14), Vector3(0.34, 1.4, 0.34))
	# el husillo va por el techo hasta la hoja
	ms.cable([rb + Vector3(0, 2.45, 0.14), rb + Vector3(0.05, 2.62, 0.3), COMP + Vector3(-0.1, 2.72, -0.2), COMP + Vector3(0, 2.6, 0)], 0.016, "oxido")
	var ag := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(6.4, 5.4)
	ag.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.02, 0.026, 0.024, 0.9)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.06
	m.metallic_specular = 0.8
	ag.material_override = m
	ms.add_child(ag)
	ag.global_position = Vector3(SALA_C.x, -8.5, SALA_C.z)
	_co = {"ho": ho, "cu": cu, "ag": ag, "rb": rb, "eje": rb + Vector3(0, 1.12, 0.36)}
	ms.pon("zarek/objetos/x_huesos_skeleton", SALA_C + Vector3(-0.9, 0.02, 1.5), 2.2)
	ms.lista["compuerta"] = {"n": "La compuerta", "por": "Una hoja de hierro cierra el túnel. Al otro lado se oye el agua empujar.", "de": F.AGUA, "a": F.AGUA, "frena": true, "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LA COMPUERTA", "t": "Sigue el túnel", "d": "Siempre hacia delante", "p": COMP + Vector3(-0.15, 1.2, 0), "r": 2.7, "snd": "impacto_metal",
			"dice": ["Hierro. No se mueve ni un dedo. Se sube desde ese engranaje de la pared…", "…pero le falta la rueda, y el eje es un bloque de óxido.", "La rueda no puede estar lejos. En el pozo he pisado algo redondo."]},
		{"g": 1, "k": "coge", "txt": "COGER LA RUEDA", "t": "Busca la rueda de la compuerta", "d": "En el fondo del pozo, bajo el agua", "p": GwMundo.CIST + Vector3(1.35, 0.06, 1.2), "m": "rueda_grande", "tumba": Vector3(PI / 2 - 0.12, 0, 0.1), "snd": "chapoteo", "r": 2.4},
		{"g": 1, "k": "coge", "txt": "COGER LA GRASA", "t": "Busca grasa para el eje", "d": "En un hueco de la galería, por donde has venido", "p": Vector3(-31.4, -8.58, -27.35), "m": "lata_grasa", "snd": "impacto_metal", "r": 2.4},
		{"g": 2, "k": "hace", "txt": "LIMPIAR EL EJE", "t": "Limpia y engrasa el eje", "d": "Sala de la compuerta", "p": _co["eje"], "abre": _eje},
		{"g": 3, "k": "hace", "txt": "MONTAR LA RUEDA", "t": "Monta la rueda y súbela", "d": "Sala de la compuerta. El agua va a entrar", "p": _co["eje"], "abre": _levanta}],
		"salta": func():
			_hoja(1.0)
			if _co["cu"]:
				(_co["cu"] as Node3D).queue_free()
				_co["cu"] = null}

func _hoja(k: float) -> void:
	(_co["ho"] as Node3D).global_position = COMP + Vector3(0, 2.0 * k, 0)

func _eje(fin: Callable) -> void:
	var c: Vector3 = _co["eje"]
	var ojo := c + Vector3(0.12, 0.3, 0.62)
	var li := ms.pon("lima", c, 0.0)
	ms.cadena([
		{"id": "afila", "tipo": "frota", "meta": 9.0, "ojo": ojo, "mira": c, "txt": "Con la lima: arranca el óxido del eje", "snd": "gw_rascar", "cada": 0.4, "vol": -4.0, "tono": 0.8, "oye": 0.0,
			"asas": func() -> Array: return [[li.to_global(Vector3(-0.115, 0.014, 0)), li.global_basis.x], [li.to_global(Vector3(0.12, 0.022, 0)), Vector3.ZERO]],
			"al": func(_k: float): li.global_transform = Transform3D(Basis(Vector3.UP, PI - 0.25), c + Vector3(0.02 + re.gesto._ma.x * 0.8, 0.03, 0.06)),
			"fin": func(): li.visible = false},
		{"id": "envuelve", "tipo": "gira", "meta": 4.0, "ojo": ojo, "mira": c, "txt": "Grasa por todo alrededor", "snd": "paso_agua", "cada": 0.8, "vol": -16.0}],
		func():
			ms.dice(["Ahora sí. Negro y resbaladizo, como tiene que estar."])
			fin.call(),
		func(): li.queue_free())

func _levanta(fin: Callable) -> void:
	var c: Vector3 = _co["eje"]
	var ru := ms.pon("rueda_grande", c + Vector3(-0.42, -0.4, 0.12), 0.0)
	var ojo := c + Vector3(0.0, 0.42, 0.85)
	var g: GwGesto = re.gesto
	var ag: MeshInstance3D = _co["ag"]
	var total := [0.0]
	var pl: AetherPlayerFP = juego.player
	var tramo := func(i: int) -> Dictionary:
		return {"id": "rueda", "tipo": "gira", "meta": 6.0, "tope": 0.75, "ojo": ojo + Vector3(0, 0.05 * i, 0), "mira": c + Vector3(0, 0.02 * i, 0), "txt": ["Gira la rueda. Si la sueltas, baja", "El agua está helada. No pares", "¡Te llega al cuello! ¡Sigue!"][i], "snd": "gw_traqueteo", "cada": 0.32, "vol": -2.0, "tono": 0.75,
			"resiste": func(_k: float) -> float: return ([0.05, 0.10, 0.14][i] as float) * (0.3 if g.apoya else 2.2) * [0.7, 1.0, 1.15, 1.3][partida.dif],
			"asas": func() -> Array:             # cada mano acompaña un tercio de vuelta, suelta y vuelve arriba
				var a := fmod(g._hecho * TAU * 0.5, TAU / 3.0) - 0.75
				var a2 := fmod(g._hecho * TAU * 0.5 + 1.0, TAU / 3.0) - 0.75
				var u := Vector3(cos(a), -sin(a), 0)
				var w := Vector3(-cos(a2), sin(a2), 0)
				return [[c + u * 0.272, Vector3(u.y, -u.x, 0)], [c + w * 0.272, Vector3(w.y, -w.x, 0)]],
			"al": func(k: float):
				total[0] = (i + k) / 3.0
				ru.rotation.z = -(i * 6.0 + k * 6.0) * TAU * 0.5
				_hoja(total[0] * 0.9)
				ag.global_position.y = -8.5 + 1.38 * smoothstep(0.02, 0.95, total[0]) + sin(partida.tiempo * 2.0) * 0.012}
	var agua := AudioStreamPlayer3D.new()
	agua.stream = ZarekSonido.uno("cisterna")
	agua.unit_size = 5.0
	ms.add_child(agua)
	agua.global_position = COMP + Vector3(0, 0.3, 0)
	agua.finished.connect(agua.play)
	ms.cadena([
		{"id": "rueda", "tipo": "arrastra", "meta": 1.0, "radio": 0.07, "ojo": ojo + Vector3(-0.05, 0.05, 0.2), "asas": func() -> Array:
				var x := g._cam.global_basis.x
				if g._pz < 0:                # aún no la ha cogido: las manos delante, abiertas
					var q: Vector3 = g._cam.global_position - g._cam.global_basis.z * 0.5 - g._cam.global_basis.y * 0.12
					return [[q + x * 0.16, g._cam.global_basis.y], [q - x * 0.16, g._cam.global_basis.y]]
				return [[ru.global_position + x * 0.272, g._cam.global_basis.y], [ru.global_position - x * 0.272, g._cam.global_basis.y]], "mira": c + Vector3(-0.14, -0.16, 0), "alcance": 0.68, "txt": "Encaja la rueda en el eje", "piezas": [{"n": ru, "a": c, "peso": 6.0}],
			"puesta": func(_i: int): ms.son("impacto_metal", c, 4.0, 20.0, 0.7), "fin": func():
				agua.play()
				ms.son("chapoteo", COMP, 6.0, 30.0, 0.7)},
		tramo.bind(0), tramo.bind(1), tramo.bind(2)],
		func():
			_hoja(1.0)
			ms.son("impacto_metal", COMP + Vector3(0, 2, 0), 6.0, 40.0, 0.6)
			if _co["cu"]:
				(_co["cu"] as Node3D).queue_free()
				_co["cu"] = null
			pl.shake(2.0)
			var tw := create_tween()
			tw.tween_property(ag, "global_position:y", -8.47, 7.0).set_trans(Tween.TRANS_SINE)
			ms.dice(["Ha hecho tope. Se queda arriba.", "El agua baja. Se va por el túnel."])
			ms.luego(5.0, func():
				ms.son("chapoteo", COMP + Vector3(-1.5, 0, 0.8), 4.0, 14.0, 0.6)
				partida.vibrar(220, 0.9)
				if juego.evan:
					juego.evan.asustar(1.2)
				juego.aviso("Algo me ha rozado la pierna. Ha pasado con el agua. Era… grande."))
			fin.call(),
		func():
			agua.queue_free()
			if not ms.paso_hecho("compuerta", 4) and total[0] < 0.999:
				_hoja(0.0)
				ru.queue_free()
				ms.son("impacto_metal", COMP, 6.0, 30.0, 0.5)
				var tw := create_tween()
				tw.tween_property(ag, "global_position:y", -8.5, 4.0))

# ================================================================================================== 13 · la reja
const REJA := Vector3(-15.1, -8.13, -27.28)
var _re := {}
func _reja() -> void:
	var d := Vector3(3.0, 0, -1.3).normalized()
	var yaw := atan2(-d.x, -d.z)
	ms.pon("reja_marco", REJA, yaw)
	var cu := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(2.0, 2.4, 0.2)
	cs.shape = bx
	cu.collision_layer = 1
	cu.collision_mask = 0
	cu.add_child(cs)
	ms.add_child(cu)
	cu.global_transform = Transform3D(Basis(Vector3.UP, yaw), REJA + Vector3(0, 1.1, 0))
	_re = {"b": Basis(Vector3.UP, yaw), "cu": cu, "ba": [], "k": [0.0, 0.0]}
	_barrotes()
	var c: Vector3 = REJA + Vector3(0, 1.1, 0)
	ms.lista["reja"] = {"n": "La reja del túnel", "por": "Barrotes. Los pusieron para que no saliera lo que bajaban.", "de": F.AGUA, "a": F.AGUA, "frena": true, "calla": true, "si": func(): return ms.hecha("compuerta"), "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LA REJA", "t": "Sigue el túnel hasta la casa", "d": "Siempre hacia delante", "p": c, "r": 2.6, "snd": "impacto_metal",
			"dice": ["No. No, no. Una reja. Empotrada en la roca.", "Los barrotes son finos. Una cuerda dando vuelta a dos, y un palo para retorcerla: el hierro acaba por doblar.", "La cuerda del pozo se cayó conmigo. Y palos arrastraba el agua."]},
		{"g": 1, "k": "coge", "txt": "COGER LA CUERDA", "t": "Recupera la cuerda del pozo", "d": "En el fondo del pozo, donde caíste", "p": GwMundo.CIST + Vector3(0.75, 0.05, -0.9), "m": "greywood/hogar/cuerda_rollo", "snd": "chapoteo", "r": 2.4},
		{"g": 1, "k": "coge", "txt": "COGER EL PALO", "t": "Busca un palo fuerte", "d": "Sala de la compuerta", "p": SALA_C + Vector3(-0.6, 0.06, 1.0), "m": "palo", "snd": "impacto_madera", "r": 2.4},
		{"g": 2, "k": "hace", "txt": "DOBLAR LOS BARROTES", "t": "Dobla los barrotes con la cuerda y el palo", "d": "En la reja", "p": c, "r": 2.6, "abre": _dobla.bind(0)},
		{"g": 3, "k": "hace", "txt": "DOBLAR LOS DEL OTRO LADO", "t": "Dobla los barrotes del otro lado", "d": "En la reja", "p": c, "r": 2.6, "abre": _dobla.bind(1)}],
		"salta": func():
			_re["k"] = [1.0, 1.0]
			_barrotes()
			if _re["cu"]:
				(_re["cu"] as Node3D).queue_free()
				_re["cu"] = null}

const BX := [-0.55, -0.33, -0.11, 0.11, 0.33, 0.55]
func _barrote_x(i: int, y: float) -> float:
	var h := exp(-pow((y - 1.08) / 0.42, 2.0))
	var k: Array = _re["k"]
	match i:
		0: return BX[0] + 0.05 * float(k[0]) * h
		2: return BX[2] - 0.27 * float(k[0]) * h
		1: return BX[1] - 0.09 * float(k[0]) * h
		3: return BX[3] + 0.27 * float(k[1]) * h
		4: return BX[4] + 0.09 * float(k[1]) * h
		5: return BX[5] - 0.05 * float(k[1]) * h
	return 0.0
func _barrotes() -> void:
	var b: Basis = _re["b"]
	for i in 6:
		var l := []
		for j in 21:
			var y := lerpf(0.04, 1.94, j / 20.0)
			l.append(REJA + b * Vector3(_barrote_x(i, y), y, 0))
		if (_re["ba"] as Array).size() <= i:
			(_re["ba"] as Array).append(ms.cable(l, 0.0125, "oxido"))
		else:
			ms.cable(l, 0.0125, "", _re["ba"][i])

func _dobla(fin: Callable, s: int) -> void:
	var b: Basis = _re["b"]
	var ia := 0 if s == 0 else 5
	var ib := 2 if s == 0 else 3
	var Y := 1.08
	var c := REJA + b * Vector3((BX[ia] + BX[ib]) * 0.5, Y, 0.03)
	var ojo := c + b * Vector3(-0.3 if s == 0 else 0.3, 0.24, 0.72)
	var pa := ms.pon("palo", c, 0.0)
	pa.visible = false
	var so := [null, null]
	var soga := func(tuerce: float):
		var xa := _barrote_x(ia, Y)
		var xb := _barrote_x(ib, Y)
		var m := lerpf(xa, xb, 0.27)               # entre dos barrotes: en medio chocaría con el del centro
		for k in 2:
			var l := []
			for j in 25:
				var u := j / 24.0
				var x := lerpf(xa, xb, u)
				var a := (0.0 if k == 0 else PI) + tuerce * TAU * smoothstep(0.0, 1.0, u)
				var r := 0.026 * (1.0 if u < 0.12 or u > 0.88 else (1.0 - 0.62 * minf(1.0, tuerce / 3.0) * sin(clampf((u - 0.12) / 0.76, 0.0, 1.0) * PI)))
				l.append(REJA + b * Vector3(x, Y + cos(a) * r * 0.7, sin(a) * r + 0.004))
			so[k] = ms.cable(l, 0.0075, "cuerda", so[k])
		pa.global_transform = Transform3D(b * Basis(Vector3.RIGHT, 0.0) * Basis(Vector3.BACK, 0.0) * Basis(Vector3.UP, 0.0) * Basis(Vector3.RIGHT, tuerce * TAU), REJA + b * Vector3(m, Y, 0.02)) * Transform3D(Basis(Vector3.BACK, PI / 2), Vector3.ZERO)
	var pts := []
	for q in [[ib, 0.03], [ib, 0.03], [ia, 0.03], [ia, -0.03], [ib, -0.03]]:
		pts.append(REJA + b * Vector3(BX[q[0]] + (0.05 if q[0] == ib and s == 0 or q[0] == ia and s == 1 else -0.05), Y + (0.05 if pts.size() in [0, 3, 4] else -0.05), q[1]))
	var pasa := [null]
	var g: GwGesto = re.gesto
	ms.cadena([
		{"id": "hebra", "luz": 2.2, "tipo": "traza", "meta": 5.0, "puntos": pts, "tino": 0.06, "sale": 0.4, "ojo": ojo, "mira": c, "txt": "Pasa la cuerda alrededor de los dos barrotes", "mano_en": func() -> Vector3: return pts[clampi(g._i, 0, pts.size() - 1)],
			"al": func(_k: float):               # lo ya pasado, hasta la mano, y el cabo que cuelga de ella
				var l := [pts[0] + b * Vector3(0.0, -0.34, 0.05), pts[0] + b * Vector3(0.0, -0.1, 0.03)]
				for i in g._i:
					l.append(pts[i])
				var m: Vector3 = juego.evan.mano.puno("Right") if juego.evan and juego.evan.mano else pts[0]
				if g._i > 0:
					l.append(m)
					l.append(m + Vector3(0, -0.12, 0.01))
					l.append(m + Vector3(0.01, -0.3, 0.0))
				pasa[0] = ms.cable(l, 0.0075, "cuerda", pasa[0]),
			"punto": func(_i: int): ms.son("gw_cuerda", c, -10.0, 7.0, 1.2),
			"fin": func():
				if pasa[0]:
					(pasa[0] as Node3D).queue_free()
					pasa[0] = null
				soga.call(0.0)
				pa.visible = true},
		{"id": "palo", "luz": 2.0, "tipo": "gira", "meta": 7.0, "tope": 0.8, "asas": func() -> Array:
				# las dos manos en la mitad que queda a este lado de la reja; a cada media vuelta, a la otra punta
				var u := pa.global_basis.x.normalized()
				if u.dot(b.z) < -0.12 or absf(u.dot(b.z)) <= 0.12 and u.y > 0.0:
					u = -u
				var m := pa.to_global(Vector3(0, 0.02, 0))
				return [[m + u * 0.24, u], [m + u * 0.13, u]], "ojo": ojo, "mira": c, "txt": "Retuerce el palo. El hierro se queja", "snd": "gw_crujido_casa", "cada": 0.7, "vol": -2.0, "tono": 1.5, "oye": 0.0,
			"resiste": func(k: float) -> float: return (0.02 + 0.10 * k) if g.apoya else 0.9 * [0.7, 1.0, 1.2, 1.4][partida.dif],
			"al": func(k: float):
				(_re["k"] as Array)[s] = smoothstep(0.15, 1.0, k)
				_barrotes()
				soga.call(k * 4.0)}],
		func():
			(_re["k"] as Array)[s] = 1.0
			_barrotes()
			ms.son("impacto_metal", c, 4.0, 30.0, 0.8)
			partida.vibrar(160, 1.0)
			if s == 0:
				juego.aviso("Ha cedido. Medio hueco. Falta el otro lado.")
			else:
				if _re["cu"]:
					(_re["cu"] as Node3D).queue_free()
					_re["cu"] = null
				ms.dice(["Por ahí quepo. De lado y sin respirar, pero quepo."])
			fin.call(),
		func():
			pa.queue_free()
			for x in so + pasa:
				if x:
					(x as Node3D).queue_free()
			if not ms.paso_hecho("reja", 3 + s) and float((_re["k"] as Array)[s]) < 1.0:
				(_re["k"] as Array)[s] = 0.0
				_barrotes())
