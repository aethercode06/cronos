extends Node3D
class_name GwCaza
## Las trampas de Damian en el bosque. Las puso él y se las sabe: las rodea. Todas se ven si se mira al suelo con la
## linterna, y cada una se libra de una manera:
##   cepo         entre las hojas · te agarra el pie: hay que abrirle los dientes con el dedo
##   lazo         una cuerda en el suelo · te cuelga boca abajo: hay que subir hasta el nudo
##   hoyo         ramas demasiado juntas · se hunde: estacas, y trepar
##   ariete       un hilo a ras de tierra · un tronco cae de lado: agacharse o echarse atrás
##   campanas     una cuerda con latas · avisa: agachado se pasa por debajo
##   red          al final de las cintas falsas · te levanta en una red: hay que cortarla
##   alambre      púas entre dos árboles · agachado y despacio, o con una manta encima
##   cinta falsa  el nudo no es el de Nora

const CEPOS := [Vector2(5.0, -26.6), Vector2(33.6, -44.9), Vector2(63.6, -21.0), Vector2(-9.0, -23.6), Vector2(-29.6, -23.4), Vector2(36.6, 31.4)]
const LAZO := Vector3(28.4, 0.0, -44.6)
const CAMPANAS := [Vector3(12.4, 0.0, -34.9), 0.86]
const ARIETE := [Vector3(60.0, 0.0, -29.4), -1.18]
const RED := Vector3(57.5, 0.0, -50.6)
const ALAMBRE := [Vector3(64.0, 0.0, -19.6), -1.18]
## por dónde fue Nora (sus cintas) y por dónde quiere él que se vaya
const SENDA := [Vector2(3.4, -13.5), Vector2(1.0, -22.0), Vector2(8.0, -31.0), Vector2(17.0, -39.0), Vector2(23.0, -42.2), Vector2(33.0, -44.0), Vector2(39.5, -40.2), Vector2(51.2, -40.0), Vector2(57.0, -37.0), Vector2(61.0, -27.0), Vector2(65.6, -15.4)]
const FALSA := [Vector2(57.2, -40.6), Vector2(57.4, -45.2), Vector2(57.6, -49.4)]
const VUELTA := [Vector2(-3.0, -22.8), Vector2(-11.0, -23.4), Vector2(-19.0, -24.0), Vector2(-27.0, -24.4), Vector2(-34.0, -24.8)]

var juego: Node3D
var partida: GwPartida
var relato: GwRelato
var trampas: Array = []        # {k, p, n, armada, …}
var cogido := {}               # la que tiene a Evan
var _t := 0.0
var _t_pua := 0.0
var _rng := RandomNumberGenerator.new()
var _ariete := {}

func construir(j: Node3D, p: GwPartida, r: GwRelato) -> void:
	juego = j
	partida = p
	relato = r
	_rng.seed = 404
	var m: GwMundo = partida.lugares.mundo
	for q in CEPOS:
		var n: Node3D = partida.trampas._modelo("cepo")
		add_child(n)
		n.global_position = Vector3(q.x, 0.03, q.y)
		n.rotation.y = _rng.randf() * TAU
		_hojas(Vector3(q.x, 0.0, q.y), 0.35, 1)
		_nueva("cepo", Vector3(q.x, 0.05, q.y), n)
	var la := m.pieza("lazo", LAZO + Vector3(0, 0.01, 0), 0.7, self)
	_hojas(LAZO, 0.3, 1)
	_nueva("lazo", LAZO, la)
	# el hoyo: tierra, estacas y una tapa de ramas
	_hoyo(m)
	var ca := m.pieza("campanas", CAMPANAS[0], CAMPANAS[1], self)
	_nueva("campanas", CAMPANAS[0], ca, CAMPANAS[1])
	var hi := m.pieza("hilo", ARIETE[0], ARIETE[1], self)
	var u := Basis(Vector3.UP, ARIETE[1]) * Vector3.RIGHT
	var ar := m.pieza("tronco_ariete", ARIETE[0] + u * 0.2 + Vector3(0, 4.35, 0), ARIETE[1] + PI / 2, self)
	if ar:
		ar.rotation.x = 0.0
	_ariete = _nueva("ariete", ARIETE[0], hi, ARIETE[1])
	_ariete["tronco"] = ar
	_pon_ariete(1.25)
	# el armazón que lo aguanta: cuatro palos, dos largueros y el travesaño de las cuerdas
	var nn := Vector3(-u.z, 0, u.x)
	for s in [-1, 1]:
		for z in [-1.3, 1.3]:
			_palo(ARIETE[0] + u * (2.7 * s) + nn * z + Vector3(0, -0.2, 0), ARIETE[0] + u * (2.5 * s) + nn * z + Vector3(0, 4.45, 0), 0.075)
	for z in [-1.3, 1.3]:
		_palo(ARIETE[0] - u * 2.8 + nn * z + Vector3(0, 4.4, 0), ARIETE[0] + u * 2.8 + nn * z + Vector3(0, 4.44, 0), 0.07)
	_palo(ARIETE[0] + u * 0.2 - nn * 1.6 + Vector3(0, 4.42, 0), ARIETE[0] + u * 0.2 + nn * 1.6 + Vector3(0, 4.42, 0), 0.075)
	var uc := Basis(Vector3.UP, CAMPANAS[1]) * Vector3.RIGHT
	for s in [-1, 1]:
		_palo(CAMPANAS[0] + uc * (1.12 * s) + Vector3(0, -0.2, 0), CAMPANAS[0] + uc * (1.12 * s) + Vector3(0, 1.15, 0), 0.03)
	var re := m.pieza("red", RED, 0.4, self)
	_hojas(RED, 0.8, 3)
	_nueva("red", RED, re)
	var al := m.pieza("alambre", ALAMBRE[0], ALAMBRE[1], self)
	_nueva("alambre", ALAMBRE[0], al, ALAMBRE[1])
	var v := Basis(Vector3.UP, ALAMBRE[1]) * Vector3.RIGHT
	for s in [-1, 1]:
		m.pieza("alambre", ALAMBRE[0] + v * 3.05 * s, ALAMBRE[1] + 0.1 * s, self)
	_cintas(m)
	print("GW caza: %d trampas" % trampas.size())

func _palo(a: Vector3, b: Vector3, r: float) -> void:
	var mi := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.bottom_radius = r
	cy.top_radius = r * 0.82
	cy.height = a.distance_to(b)
	cy.radial_segments = 9
	mi.mesh = cy
	mi.material_override = juego.material("corteza")
	add_child(mi)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.y) > 0.9 else Vector3.UP).normalized()
	mi.global_transform = Transform3D(Basis(x, y, x.cross(y)), a.lerp(b, 0.5))

func _nueva(k: String, p: Vector3, n: Node3D, yaw := 0.0) -> Dictionary:
	var d := {"k": k, "p": p, "n": n, "yaw": yaw, "armada": true, "id": "%s%d" % [k, trampas.size()]}
	trampas.append(d)
	return d

## Un puñado de hojas y ramitas encima, algo más juntas de lo normal: es lo que las delata.
func _hojas(p: Vector3, r: float, n: int) -> void:
	for i in n:
		var a := _rng.randf() * TAU
		var h: Node3D = partida.lugares._pon("zarek/muebles/bark_debris_01", p + Vector3(cos(a) * r * 0.5, 0.012, sin(a) * r * 0.5), _rng.randf() * TAU, 0.0, self)
		if h:
			h.scale *= 0.6 + r * 0.5

func _hoyo(m: GwMundo) -> void:
	var c := GwMundo.HOYO
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var tri := PackedVector3Array()
	var pt := func(k: int, y: float) -> Vector3:
		var a := TAU * k / 16.0
		var q := Vector2(cos(a), sin(a))
		var l := 0.9 / maxf(absf(q.x), absf(q.y))
		var r := minf(l, 1.12) * lerpf(0.86, 1.0, clampf(-y, 0.0, 1.0) if y < -0.05 else 1.06)
		var p := c + Vector3(q.x * r, y, q.y * r)
		return p + Vector3(m._val(p, 2.0), 0, m._val(p + Vector3(3, 0, 1), 2.0)) * (0.07 if y < -0.1 else 0.0)
	var ys := [0.0, -0.5, -1.1, -1.7, -2.3]
	for j in ys.size() - 1:
		for k in 16:
			var a: Vector3 = pt.call(k, ys[j])
			var b: Vector3 = pt.call((k + 1) % 16, ys[j])
			var d: Vector3 = pt.call((k + 1) % 16, ys[j + 1])
			var e: Vector3 = pt.call(k, ys[j + 1])
			for v in [a, d, b, a, e, d]:
				st.add_vertex(v)
				tri.append(v)
	for k in 16:
		for v in [c + Vector3(0, -2.32, 0), pt.call((k + 1) % 16, -2.3), pt.call(k, -2.3)]:
			st.add_vertex(v)
			tri.append(v)
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = juego.material("camino")
	var mt: Material = juego.material("roca")
	mi.material_override = mt
	add_child(mi)
	m._choque(tri)
	m.pieza("estacas", c + Vector3(0, -2.3, 0), 0.0, self)
	var ta := m.pieza("tapa_hoyo", c + Vector3(0, 0.0, 0), 0.3, self)
	# por debajo de las ramas, oscuro: no se ve el fondo hasta que cede
	var os := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.84, 1.84)
	os.mesh = pm
	var so := StandardMaterial3D.new()
	so.albedo_texture = load("res://zarek/texturas/ScatteredLeaves009/color.jpg")
	so.albedo_color = Color(0.32, 0.29, 0.24)
	so.uv1_scale = Vector3(1.4, 1.4, 1.4)
	so.roughness = 1.0
	os.material_override = so
	ta.add_child(os)
	os.position.y = 0.012
	_hojas(c, 1.1, 4)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(1.86, 0.1, 1.86)
	cs.shape = bx
	cs.position = c + Vector3(0, -0.04, 0)
	juego.cuerpo.add_child(cs)
	var d := _nueva("hoyo", c, ta)
	d["tapa"] = cs

## El tronco, levantado hacia un lado (ángulo) y sujeto: cae al tirar del hilo.
func _pon_ariete(a: float) -> void:
	var n: Node3D = _ariete.get("tronco")
	if n == null:
		return
	n.basis = Basis(Vector3.UP, float(ARIETE[1])) * Basis(Vector3.BACK, a) * Basis(Vector3.UP, 0.0)

# ================================================================================================== cintas
func _arbol(q: Vector2, usados: Array, lejos := 3.6) -> Array:
	var mejor := []
	var md := lejos
	for c in _choques_bosque():
		var d := Vector2(float(c[0]), float(c[1])).distance_to(q)
		if d < md and float(c[2]) > 0.09 and not c in usados:
			md = d
			mejor = c
	return mejor
var _cb: Array = []
func _choques_bosque() -> Array:
	if _cb.is_empty():
		_cb = JSON.parse_string(FileAccess.get_file_as_string("res://greywood/bosque.json"))["choques"]
	return _cb

func _cintas(m: GwMundo) -> void:
	var us: Array = []
	for g in [[SENDA, "cinta_nora"], [FALSA, "cinta_falsa"], [VUELTA, "cinta_nora"]]:
		var pts: Array = g[0]
		for i in pts.size() - 1:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var n := maxi(1, int(a.distance_to(b) / 5.5))
			for k in n:
				var q := a.lerp(b, float(k) / n)
				var t := _arbol(q, us)
				if t.is_empty():
					continue
				us.append(t)
				_cinta(m, t, q - (b - a).normalized() * 2.5, g[1])

func _cinta(m: GwMundo, t: Array, desde: Vector2, cual: String) -> void:
	var c := Vector2(float(t[0]), float(t[1]))
	var r := float(t[2]) + 0.02
	var d := (desde - c).normalized()
	var raiz := Node3D.new()
	add_child(raiz)
	raiz.global_position = Vector3(c.x, 1.4 + _rng.randf_range(-0.12, 0.12), c.y)
	raiz.rotation.y = atan2(d.x, d.y)
	var an := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = r
	cy.bottom_radius = r
	cy.height = 0.045
	cy.cap_top = false
	cy.cap_bottom = false
	cy.radial_segments = 14
	an.mesh = cy
	an.material_override = m.mat("cinta")
	raiz.add_child(an)
	var n := m.pieza(cual, raiz.global_position, 0.0, raiz)
	if n:
		n.position = Vector3(0, 0, r)
		n.rotation = Vector3.ZERO
	for g in raiz.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = 45.0

# ================================================================================================== lo que se toca
func puntos() -> Array:
	var r := []
	if not cogido.is_empty():
		return r
	var o: Vector3 = juego.player.global_position
	for t in trampas:
		if not t["armada"] or (t["p"] as Vector3).distance_to(o) > 3.2:
			continue
		match String(t["k"]):
			"cepo":
				r.append({"k": "caza", "c": t, "p": t["p"], "r": 2.0, "peso": 0.6, "txt": "DESARMAR EL CEPO"})
			"ariete":
				r.append({"k": "caza", "c": t, "p": (t["p"] as Vector3) + Vector3(0, 0.16, 0), "r": 2.0, "peso": 0.7, "txt": "SOLTAR EL HILO"})
			"lazo":
				r.append({"k": "caza", "c": t, "p": (t["p"] as Vector3) + Vector3(0, 0.05, 0), "r": 1.9, "peso": 0.7, "txt": "COGER LA CUERDA"})
			"alambre":
				if int(partida.inventos.llevo["manta"]) > 0:
					r.append({"k": "caza", "c": t, "p": (t["p"] as Vector3) + Vector3(0, 0.9, 0), "r": 2.2, "peso": 0.7, "txt": "ECHAR LA MANTA"})
	if o.distance_to(GwMundo.HOYO + Vector3(0, -2.3, 0)) < 1.6:
		r.append({"k": "caza", "c": {"k": "trepar"}, "p": GwMundo.HOYO + Vector3(0, -0.5, -0.8), "r": 3.0, "peso": 0.2, "txt": "TREPAR"})
	return r

func usar(o: Dictionary) -> void:
	var t: Dictionary = o["c"]
	var p: Vector3 = t.get("p", Vector3.ZERO)
	match String(t["k"]):
		"cepo":
			relato.gesto.abrir({"id": "cepo", "tipo": "quieto", "meta": 2.4, "ojo": p + _atras(0.55) + Vector3(0, 0.62, 0), "mira": p, "txt": "Aprieta el muelle. Dedo quieto",
				"tiembla": func():
					if _rng.randf() < 0.2:
						relato.gesto.cerrar()
						_salta_solo(t),
				"fin": func():
					t["armada"] = false
					(t["n"] as Node3D).queue_free()
					if int(partida.trampas.llevo["cepo"]) < 2 and partida.inventos.ocupa() < partida.inventos.huecos():
						partida.trampas.llevo["cepo"] += 1
						juego.aviso("Desarmado. Me lo llevo: a él también le puede agarrar.")
					else:
						juego.aviso("Desarmado.")
					partida.guardar()})
		"ariete":
			relato.gesto.abrir({"id": "hilo", "tipo": "quieto", "meta": 2.0, "ojo": p + _atras(0.7) + Vector3(0, 0.75, 0), "mira": p + Vector3(0, 0.16, 0), "txt": "Suelta el hilo sin tirar. Dedo quieto",
				"tiembla": func():
					if _rng.randf() < 0.2:
						relato.gesto.cerrar()
						_cae_ariete(t),
				"fin": func():
					t["armada"] = false
					(t["n"] as Node3D).visible = false
					juego.aviso("El hilo sube hasta un tronco. Ya no lo sujeta nadie.")})
		"lazo":
			if not partida.inventos.cabe("cuerda") or int(partida.inventos.llevo["cuerda"]) >= partida.inventos.tope("cuerda"):
				juego.aviso("Una cuerda buena. No me cabe.")
				return
			t["armada"] = false
			(t["n"] as Node3D).visible = false
			partida.inventos.llevo["cuerda"] += 1
			relato.hechos["cuerda_vista"] = true
			ZarekSonido.en(juego, "gw_cuerda", p, -8.0, 10.0)
			juego.aviso("La corto por la estaca y me la llevo. Una cuerda larga.")
			partida.guardar()
		"alambre":
			partida.inventos.llevo["manta"] -= 1
			t["armada"] = false
			var ma: Node3D = partida.lugares._pon("zarek/kit/manta", p + Vector3(0, 1.0, 0), float(t["yaw"]) + PI / 2, 0.0, self)
			if ma:
				ma.scale = Vector3(0.8, 1.0, 0.5)
				ma.rotation.x = 0.1
			ZarekSonido.en(juego, "impacto_tela", p, -6.0, 10.0)
			juego.aviso("La manta tapa las púas. Por aquí se pasa.")
		"trepar":
			relato.gesto.abrir({"id": "trepar", "tipo": "tira", "dir": Vector2.DOWN, "meta": 2.6, "vuelve": 0.16, "ojo": GwMundo.HOYO + Vector3(0, -0.95, 0.35), "mira": GwMundo.HOYO + Vector3(0, -0.1, -0.9), "txt": "Tira de las raíces, una y otra vez", "snd": "gw_piedra", "cada": 0.5, "oye": 10.0,
				"fin": func():
					relato.paso.recorre([
						{"p": GwMundo.HOYO + Vector3(0, -1.0, -0.4), "yaw": 0.0, "pitch": 0.3, "ojo": 1.2, "t": 0.9, "suave": true, "son": "gw_piedra", "cada": 0.4},
						{"p": GwMundo.HOYO + Vector3(0, 0.0, -1.5), "yaw": 0.0, "pitch": -0.1, "ojo": 0.6, "t": 1.1, "suave": true, "fin": "paso_hierba"},
						{"p": GwMundo.HOYO + Vector3(0, 0.0, -1.7), "yaw": 0.0, "pitch": 0.0, "ojo": 1.62, "t": 0.6, "suave": true}])})

func _atras(m: float) -> Vector3:
	var f: Vector3 = juego.player.forward()
	return -Vector3(f.x, 0, f.z).normalized() * m

func _salta_solo(t: Dictionary) -> void:
	t["armada"] = false
	(t["n"] as Node3D).queue_free()
	ZarekSonido.en(juego, "cepo_salta", t["p"], 6.0, 60.0)
	juego.player.shake(1.5)
	partida.vibrar(200, 1.0)
	juego.aviso("¡Se ha cerrado en el aire! Casi me lleva los dedos.")
	_avisa(t["p"], 40.0)

## Lo ha oído él: viene, esté donde esté.
func _avisa(p: Vector3, espera := 0.0) -> void:
	var dm: GwDamian = juego.damian
	if dm == null or dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.FUERA]:
		return
	if espera > 0.0 and dm.global_position.distance_to(p) > espera:
		return
	dm.llamar(Vector3(p.x, 0.0, p.z))
	dm._t_invest = 130.0

func texto() -> String:
	return {"cepo": "ABRIR EL CEPO", "lazo": "SUBIR AL NUDO", "red": "CORTAR LA RED"}.get(String(cogido.get("k", "")), "SOLTARME")

# ================================================================================================== pisarlas
func tick(delta: float) -> void:
	_t += delta
	var pl: AetherPlayerFP = juego.player
	var p := pl.global_position
	if not cogido.is_empty():
		if partida.preso:
			_libera(false)
		return
	if p.y > 0.7 or p.y < -0.6 or partida.preso or relato.ocupado():
		return
	for t in trampas:
		if not t["armada"]:
			continue
		var q: Vector3 = t["p"]
		var d := Vector2(p.x - q.x, p.z - q.z)
		if d.length() > 4.0:
			t["l0"] = INF
			continue
		match String(t["k"]):
			"cepo":
				if d.length() < 0.31:
					_pisa_cepo(t)
			"lazo":
				if d.length() < 0.36:
					_pisa_lazo(t)
			"hoyo":
				if maxf(absf(d.x), absf(d.y)) < 0.78:
					_cede(t)
			"red":
				if d.length() < 0.95:
					_pisa_red(t)
			_:
				# las que se cruzan: el lado en el que está respecto a la cuerda
				var u := Basis(Vector3.UP, float(t["yaw"])) * Vector3.RIGHT
				var n := Vector2(-u.z, u.x)
				var l := d.dot(n)
				var s := absf(d.dot(Vector2(u.x, u.z)))
				var l0: float = t.get("l0", INF)
				t["l0"] = l
				if t["k"] == "alambre":
					if absf(l) < 0.42 and s < 4.6:
						_puas(delta, pl)
				elif l0 != INF and signf(l0) != signf(l) and s < 1.05:
					if t["k"] == "campanas" and not pl.crouching:
						_suenan(t)
					elif t["k"] == "ariete":
						_cae_ariete(t)

func _aprende(k: String, txt: String) -> void:
	if not relato.hechos.has("caza_" + k):
		relato.hechos["caza_" + k] = true
		partida.consejo("caza_" + k, txt)

func _pisa_cepo(t: Dictionary) -> void:
	t["armada"] = false
	cogido = t
	var pl: AetherPlayerFP = juego.player
	pl.pies_quietos = true
	ZarekSonido.en(juego, "cepo_salta", t["p"], 6.0, 60.0)
	partida.danar(14.0, "casa")
	partida.sangrando = true
	pl.shake(2.5)
	juego.aviso("¡Un cepo! Lo ha tenido que oír todo el bosque.")
	_aprende("cepo", "Mira al suelo con la linterna: las hojas demasiado juntas esconden algo.")
	_avisa(t["p"])
	_libre_en(0.9)

func _pisa_lazo(t: Dictionary) -> void:
	t["armada"] = false
	cogido = t
	(t["n"] as Node3D).visible = false
	var pl: AetherPlayerFP = juego.player
	pl.pies_quietos = true
	pl.altura_fija = true
	ZarekSonido.en(juego, "gw_cuerda", t["p"], 6.0, 40.0, 1.2)
	ZarekSonido.en(juego, "gw_rama", (t["p"] as Vector3) + Vector3(0, 3, 0), 4.0, 40.0)
	pl.shake(3.0)
	partida.vibrar(300, 1.0)
	t["cu"] = partida.lugares.mundo.pieza("lazo_colgado", (t["p"] as Vector3) + Vector3(0, 2.15, 0), 0.0, self)
	juego.aviso("¡La pierna! ¡Me ha colgado boca abajo!")
	_aprende("lazo", "Ese lazo era una cuerda en el suelo. Se puede coger y llevársela.")
	_avisa(t["p"])
	soltarse()

func _pisa_red(t: Dictionary) -> void:
	t["armada"] = false
	cogido = t
	(t["n"] as Node3D).visible = false
	var pl: AetherPlayerFP = juego.player
	pl.pies_quietos = true
	pl.altura_fija = true
	ZarekSonido.en(juego, "gw_cuerda", t["p"], 6.0, 40.0, 0.9)
	ZarekSonido.en(juego, "gw_rama", (t["p"] as Vector3) + Vector3(0, 4, 0), 6.0, 50.0, 0.8)
	pl.shake(3.0)
	partida.vibrar(300, 1.0)
	t["cu"] = partida.lugares.mundo.pieza("red_cerrada", (t["p"] as Vector3) + Vector3(0, 3.4, 0), 0.0, self)
	juego.aviso("¡Una red! El nudo de esas cintas no era el de Nora.")
	_aprende("red", "Nora ata una lazada con dos puntas. El otro nudo es de él.")
	_avisa(t["p"])
	soltarse()

func _libre_en(s: float) -> void:
	get_tree().create_timer(s, false).timeout.connect(func():
		if not cogido.is_empty() and not relato.gesto.abierto:
			soltarse())

## El gesto que toca según lo que te tiene cogido.
func soltarse() -> void:
	if cogido.is_empty() or relato.gesto.abierto:
		return
	var t := cogido
	var p: Vector3 = t["p"]
	match String(t["k"]):
		"cepo":
			relato.gesto.abrir({"id": "abrir_cepo", "tipo": "tira", "dir": Vector2.DOWN, "meta": 1.5, "vuelve": 0.28, "k": t.get("va", 0.0), "ojo": p + _atras(0.34) + Vector3(0, 0.66, 0), "mira": p + Vector3(0, 0.04, 0), "txt": "Tira hacia abajo hasta que se abra. Sin parar", "snd": "impacto_metal", "cada": 0.4, "vol": -8.0, "oye": 8.0,
				"al": func(k: float): t["va"] = k * 0.6,
				"fin": func():
					(t["n"] as Node3D).queue_free()
					juego.aviso("Fuera. Sangra.")
					_libera(true)})
		"lazo":
			if partida.linterna:      # colgado de un pie, la linterna se queda abajo, dando vueltas
				partida.linterna.cae(Vector3(randf_range(-0.8, 0.8), 0.8, randf_range(-0.8, 0.8)))
			var cam := func() -> Transform3D:
				var a := sin(_t * 1.25) * 0.16
				var o := p + Vector3(sin(_t * 1.25) * 0.34, 0.92, 0)
				# boca abajo: el cielo, abajo; se ve quién viene por el camino
				var mira := Basis(Vector3.UP, juego.player.rotation.y + sin(_t * 0.5) * 0.5) * Basis(Vector3.RIGHT, 0.1 + relato.gesto.k * 1.25) * Basis(Vector3.BACK, PI + a)
				return Transform3D(mira, o)
			relato.gesto.abrir({"id": "lazo", "tipo": "tira", "dir": Vector2.UP, "meta": 2.2, "vuelve": 0.34, "camara": cam, "ojo": p, "mira": p + Vector3(0, 2.0, 0), "fijo": true, "txt": "Dóblate hasta el nudo. Sin parar", "snd": "gw_cuerda", "cada": 0.5, "vol": -6.0, "oye": 9.0,
				"fin": func():
					(t["cu"] as Node3D).queue_free()
					ZarekSonido.en(juego, "impacto_tela", p, 2.0, 16.0)
					partida.danar(9.0, "casa")
					juego.player.shake(2.5)
					juego.aviso("Suelto. Me va a estallar la cabeza.")
					_libera(true)})
		"red":
			var cam := func() -> Transform3D:
				var o := p + Vector3(sin(_t * 1.1) * 0.22, 2.75, cos(_t * 0.8) * 0.12)
				return Transform3D(Basis(Vector3.UP, juego.player.rotation.y + _t * 0.12) * Basis(Vector3.RIGHT, -0.42) * Basis(Vector3.BACK, sin(_t * 1.1) * 0.09), o)
			relato.gesto.abrir({"id": "red", "tipo": "frota", "meta": 9.0, "camara": cam, "ojo": p, "mira": p + Vector3(0, 2.6, 0), "fijo": true, "txt": "Roza la cuerda contra la hebilla, de lado a lado", "snd": "gw_rascar", "cada": 0.8, "vol": -8.0, "oye": 7.0,
				"fin": func():
					(t["cu"] as Node3D).queue_free()
					ZarekSonido.en(juego, "impacto_tela", p, 4.0, 20.0)
					partida.danar(12.0, "casa")
					juego.player.shake(3.0)
					juego.aviso("La red cede. ¡Fuera de aquí!")
					_libera(true)})

func _libera(guarda: bool) -> void:
	if cogido.has("cu") and is_instance_valid(cogido["cu"]):
		(cogido["cu"] as Node3D).queue_free()
	cogido = {}
	var pl: AetherPlayerFP = juego.player
	pl.altura_fija = false
	if not partida.preso:
		pl.pies_quietos = false
	if guarda:
		partida.guardar()

func _cede(t: Dictionary) -> void:
	t["armada"] = false
	(t["tapa"] as CollisionShape3D).set_deferred("disabled", true)
	var n: Node3D = t["n"]
	ZarekSonido.en(juego, "madera_rota", t["p"], 4.0, 40.0)
	ZarekSonido.en(juego, "gw_hojas", t["p"], 2.0, 20.0)
	var tw := create_tween()
	tw.tween_property(n, "position:y", n.position.y - 2.2, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(func(): n.visible = false)
	partida.vibrar(400, 1.0)
	get_tree().create_timer(0.45, false).timeout.connect(func():
		var pl: AetherPlayerFP = juego.player
		pl.shake(3.5)
		ZarekSonido.en(juego, "carne", pl.global_position, 2.0, 16.0)
		partida.danar(34.0, "casa")
		partida.sangrando = true
		juego.aviso("Estacas. Una me ha entrado en la pierna. Tengo que salir de aquí.")
		_aprende("hoyo", "Un trozo de suelo con ramas demasiado rectas. Se rodea.")
		_avisa(t["p"], 60.0))

func _suenan(t: Dictionary) -> void:
	t["armada"] = false
	for i in 5:
		get_tree().create_timer(i * 0.16, false).timeout.connect(func(): ZarekSonido.en(juego, "impacto_metal", (t["p"] as Vector3) + Vector3(0, 0.8, 0), 0.0, 50.0, _rng.randf_range(1.3, 1.8)))
	partida.vibrar(120, 0.7)
	juego.aviso("¡Latas! Una cuerda con latas.")
	_aprende("campanas", "Agachado se pasa por debajo sin tocarlas.")
	_avisa(t["p"], 70.0)
	var n: Node3D = t["n"]
	var tw := create_tween()
	for i in 6:
		tw.tween_property(n, "rotation:x", 0.35 * (1.0 if i % 2 == 0 else -1.0) * (1.0 - i / 7.0), 0.16)
	tw.tween_property(n, "rotation:x", 0.0, 0.2)

## El hilo se ha soltado: cruje arriba, y medio segundo después pasa el tronco.
func _cae_ariete(t: Dictionary) -> void:
	t["armada"] = false
	(t["n"] as Node3D).visible = false
	ZarekSonido.en(juego, "gw_rama", (t["p"] as Vector3) + Vector3(0, 4, 0), 8.0, 50.0, 0.8)
	juego.aviso("¡Arriba!")
	partida.vibrar(80, 1.0)
	var tw := create_tween()
	tw.tween_interval(0.42)
	tw.tween_method(_pon_ariete, 1.25, 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		var pl: AetherPlayerFP = juego.player
		var u := Basis(Vector3.UP, float(t["yaw"])) * Vector3.RIGHT
		var d: Vector3 = pl.global_position - (t["p"] as Vector3)
		ZarekSonido.en(juego, "gw_racha", (t["p"] as Vector3) + Vector3(0, 1.2, 0), 6.0, 30.0, 1.4)
		if absf(d.dot(Vector3(-u.z, 0, u.x))) < 1.15 and absf(d.dot(u)) < 1.5 and not pl.crouching:
			partida.danar(42.0, "casa")
			partida.sangrando = true
			pl.shake(5.0)
			pl.velocity += Vector3(-u.z, 0, u.x) * 6.0 * signf(d.dot(Vector3(-u.z, 0, u.x)) + 0.01)
			juego.aviso("Un tronco con estacas. Me ha reventado el costado.")
		else:
			juego.aviso("Ha pasado a un palmo.")
		_aprende("ariete", "Un hilo a ras de suelo. Al oír la rama, al suelo o atrás.")
		_avisa(t["p"], 60.0))
	tw.tween_method(_pon_ariete, 0.0, -0.95, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var a := 0.75
	for i in 4:
		tw.tween_method(_pon_ariete, -a if i % 2 == 0 else a, a * 0.75 if i % 2 == 0 else -a * 0.75, 1.1).set_trans(Tween.TRANS_SINE)
		a *= 0.75
	tw.tween_method(_pon_ariete, a, 0.0, 0.7).set_trans(Tween.TRANS_SINE)

func _puas(delta: float, pl: AetherPlayerFP) -> void:
	var v := Vector2(pl.velocity.x, pl.velocity.z).length()
	pl.velocity.x *= 0.8
	pl.velocity.z *= 0.8
	if pl.crouching and v < 1.7:
		_aprende("puas", "Agachado y despacio, por debajo del segundo alambre.")
		return
	_t_pua -= delta
	if _t_pua <= 0.0 and v > 0.2:
		_t_pua = 0.7
		partida.danar(7.0, "casa")
		partida.sangrando = true
		ZarekSonido.en(juego, "gw_rascar", pl.global_position + Vector3(0, 0.8, 0), -2.0, 10.0, 1.3)
		juego.aviso("Alambre de púas. Agachado se puede pasar. O con algo encima.")

# ================================================================================================== guardado
func estado() -> Dictionary:
	return {"fuera": trampas.filter(func(t): return not t["armada"]).map(func(t): return t["id"])}

func aplicar(s: Dictionary) -> void:
	for t in trampas:
		if t["id"] in s.get("fuera", []) and t["armada"]:
			t["armada"] = false
			(t["n"] as Node3D).visible = false
			if t.has("tapa"):
				(t["tapa"] as CollisionShape3D).disabled = true
			if t["k"] == "ariete":
				_pon_ariete(0.0)
