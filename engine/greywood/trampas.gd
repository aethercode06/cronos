extends Node3D
class_name GwTrampas
## Lo que Evan prepara contra Damian:
## - cepos: se encuentran, se ponen en el suelo y le agarran el pie;
## - latas con cordel: se atan en el hueco de una puerta y avisan (suenan en toda la casa) cuando alguien cruza;
## - agua y corriente: en la cocina y en el pasillo del sótano se abre el grifo y se tira un cable pelado al charco;
##   con luz en la casa, el que pisa se electrocuta y salta el general;
## - las lámparas de techo: su cuerda baja hasta la pared; al soltarla, caen encima de quien esté debajo;
## - las radios: se ponen, tardan un rato en sonar y Damian va a apagarlas.
## Las trampas también le hacen daño a Evan si se descuida.

const CEPO := "res://zarek/objetos/s_cepo.glb"
const LATAS := "res://zarek/objetos/s_latas.glb"
const CABLE := "res://zarek/kit/cable.glb"
const MAX := {"cepo": 2, "latas": 2}
const REPARTO := [["cepo", "Almacén"], ["cepo", "Lavadero"], ["cepo", "Almacenes"], ["cepo", "Taller de Damian"], ["cepo", "Zona de mantenimiento"],
	["latas", "Despensa"], ["latas", "Cocina"], ["latas", "Buhardilla"], ["latas", "Ropero"]]
const LAMPARAS := [["Vestíbulo y escalera principal", Vector2(-0.5, 5.0)], ["Pasillo trasero", Vector2(-0.5, -7.0)], ["Pasillo de la segunda planta", Vector2(-0.5, 4.5)]]
const AGUA := [["0", Vector3(10.4, 0.8, -2.8), "la cocina"], ["-1", Vector3(1.0, -2.6, 3.2), "el sótano"]]

var juego: Node3D
var partida: GwPartida
var llevo := {"cepo": 0, "latas": 0}
var cosas: Array = []       # por coger: {k, nodo, p, sala}
var puestas: Array = []     # {k, nodo, p, yaw, armada, id}
var lamparas: Array = []    # {nodo, li, p, suelo, cuerda, caida}
var aguas: Array = []       # {p, r, grifo, cable, abierto, tirado, nivel, charco, luz, ...}
var radios: Array = []      # {p, t, nodo}
var cazados := 0            # veces que ha caído en un cepo (aprende a verlos)
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _t_evan := 0.0
var _oxido: StandardMaterial3D

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	_rng.randomize()
	_oxido = StandardMaterial3D.new()
	_oxido.albedo_texture = load("res://greywood/texturas/pbr/Rust009/color.jpg")
	_oxido.albedo_color = Color(0.3, 0.27, 0.25)
	_oxido.uv1_triplanar = true
	_oxido.uv1_scale = Vector3.ONE * 2.6
	_oxido.metallic = 0.35
	_oxido.roughness = 0.75
	for r in REPARTO:
		_repartir(String(r[0]), String(r[1]))
	for l in LAMPARAS:
		_lampara(String(l[0]), l[1])
	for a in AGUA:
		_agua(String(a[0]), a[1], String(a[2]))
	for n in juego.interior.nodos_tag.get("radio", []):
		radios.append({"p": GwHistoria._centro(n as Node3D), "t": -1.0, "nodo": n})
	for sala in ["Dormitorio", "Almacén", "Archivo"]:
		_radio(sala)
	print("GW trampas: %d por coger · %d lámparas con cuerda · %d charcos · %d radios" % [cosas.size(), lamparas.size(), aguas.size(), radios.size()])

# ================================================================================================== montaje
func _modelo(k: String) -> Node3D:
	var n: Node3D = (load(CEPO if k == "cepo" else LATAS) as PackedScene).instantiate()
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if k == "cepo":
			g.material_override = _oxido
		g.visibility_range_end = 14.0
	return n

func _repartir(k: String, sala: String) -> bool:
	var ar: GwArmas = partida.armas
	var p := ar.en_suelo(sala) if k == "cepo" else ar.sitio(sala)
	if p == Vector3.INF:
		return false
	var n := _modelo(k)
	add_child(n)
	n.global_position = p + Vector3(0, 0.005, 0)
	n.rotation.y = _rng.randf() * TAU
	cosas.append({"k": k, "nodo": n, "p": p + Vector3(0, 0.06, 0), "sala": sala})
	return true

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))

## Puntos de pared alrededor de p (a la altura h), sin mueble delante, del más cercano al más lejano: [punto, normal].
func _paredes(p: Vector3, h: float, lejos: float) -> Array:
	var r := []
	for k in 24:
		var d := Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0))
		var a := _ray(p + Vector3(0, h, 0), p + Vector3(0, h, 0) + d * lejos)
		var b := _ray(p + Vector3(0, 0.35, 0), p + Vector3(0, 0.35, 0) + d * lejos)
		if a.is_empty() or b.is_empty() or absf((a["normal"] as Vector3).y) > 0.1:
			continue
		var q: Vector3 = a["position"]
		# abajo también es pared (nada de muebles delante), y no una hoja de puerta
		if Vector2(q.x - b["position"].x, q.z - b["position"].z).length() > 0.25 or a["collider"] is AnimatableBody3D:
			continue
		if juego.lleno and juego.lleno.ocupado(q, 0.25):
			continue
		var n: Vector3 = a["normal"]
		# que la pared siga a los lados (ni una esquina ni el canto de un hueco)
		var lado := n.cross(Vector3.UP).normalized()
		var bien := true
		for s in [-0.3, 0.3]:
			var c := _ray(q + n * 0.3 + lado * s, q - n * 0.2 + lado * s)
			if c.is_empty() or absf((c["position"] - q).dot(n)) > 0.06:
				bien = false
		if bien:
			r.append([q, n, p.distance_to(q)])
	r.sort_custom(func(x, y): return x[2] < y[2])
	return r

## Un trozo de cable del kit de a a b.
func _cable(padre: Node3D, a: Vector3, b: Vector3, color := Color(0.3, 0.25, 0.18)) -> Node3D:
	var n: Node3D = (load(CABLE) as PackedScene).instantiate()
	padre.add_child(n)
	var d := b - a
	var y := -d.normalized()          # el cable cuelga hacia −Y desde su origen
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	n.global_transform = Transform3D(Basis(x, y * d.length(), x.cross(y)), a)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.95
		(mi as MeshInstance3D).material_override = m
		(mi as MeshInstance3D).visibility_range_end = 16.0
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func _lampara(sala: String, q: Vector2) -> void:
	var nodo: Node3D = null
	var li := -1
	for par in juego.interior.piezas_nodos:
		var n: Node3D = par[0]
		var p: Dictionary = par[1]
		if is_instance_valid(n) and "handelier" in String(p["m"]) and String(p.get("sala", "")) == sala and Vector2(float(p["p"][0]) - q.x, float(p["p"][2]) - q.y).length() < 0.6:
			nodo = n
			li = int(p.get("li", -1))
	if nodo == null:
		print("GW trampas: no está la lámpara de ", sala)
		return
	var arriba := GwHistoria._centro(nodo)
	var s := _ray(arriba - Vector3(0, 0.9, 0), arriba - Vector3(0, 5.0, 0))
	if s.is_empty():
		return
	var pie: Vector3 = s["position"]
	var ps := _paredes(pie, 1.25, 5.0)
	ps = ps.filter(func(x): return x[2] > 2.0)
	if ps.is_empty():
		print("GW trampas: sin pared para la cuerda de ", sala)
		return
	var w: Vector3 = ps[0][0]
	var n: Vector3 = ps[0][1]
	var techo := _ray(w + n * 0.06, w + n * 0.06 + Vector3(0, 4.0, 0))
	var yt: float = float(techo["position"].y) - 0.03 if not techo.is_empty() else w.y + 2.2
	var raiz := Node3D.new()
	add_child(raiz)
	var nudo := w + n * 0.05
	var esquina := Vector3(nudo.x, yt, nudo.z)
	_cable(raiz, esquina, nudo)
	_cable(raiz, Vector3(arriba.x, yt, arriba.z), esquina)
	# el nudo: el rollo de cuerda en un gancho
	var ro: Node3D = (load("res://zarek/objetos/s_cuerda.glb") as PackedScene).instantiate()
	raiz.add_child(ro)
	ro.global_position = nudo + Vector3(0, -0.36, 0)
	ro.rotation.y = atan2(n.x, n.z)
	var ga: Node3D = (load("res://zarek/kit/argolla.glb") as PackedScene).instantiate()
	raiz.add_child(ga)
	ga.global_position = w
	ga.rotation.y = atan2(n.x, n.z)
	for mi in ga.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _oxido
	lamparas.append({"nodo": nodo, "li": li, "p": nudo, "suelo": pie, "cuerda": raiz, "caida": false, "sala": sala})

static var _tex_charco: ImageTexture
static func _charco_tex() -> ImageTexture:
	if _tex_charco:
		return _tex_charco
	var n := 128
	var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var ru := FastNoiseLite.new()
	ru.seed = 41
	ru.frequency = 0.02
	for y in n:
		for x in n:
			var d := Vector2(x - n * 0.5, y - n * 0.5)
			var a := d.angle()
			var r := d.length() / (n * 0.5)
			var borde := 0.78 + 0.2 * ru.get_noise_2d(cos(a) * 40.0, sin(a) * 40.0)
			im.set_pixel(x, y, Color(1, 1, 1, clampf((borde - r) * 14.0, 0.0, 1.0)))
	_tex_charco = ImageTexture.create_from_image(im)
	return _tex_charco

func _agua(lv: String, p0: Vector3, donde: String) -> void:
	var s := _ray(p0 + Vector3(0, 0.8, 0), p0 - Vector3(0, 0.5, 0))
	if s.is_empty():
		return
	var p: Vector3 = s["position"]
	var ps := _paredes(p, 0.95, 5.5)
	if ps.size() < 2:
		print("GW trampas: sin paredes para el agua de ", donde)
		return
	var g: Array = ps[0]
	var c: Array = []
	for x in ps:
		if (x[0] as Vector3).distance_to(g[0]) > 1.2:
			c = x
			break
	if c.is_empty():
		return
	var raiz := Node3D.new()
	add_child(raiz)
	# el grifo: una tubería que baja por la pared con su llave
	var gn: Vector3 = g[1]
	var gp: Vector3 = g[0] + gn * 0.05
	var tubo: Node3D = (load("res://zarek/kit/tubo.glb") as PackedScene).instantiate()
	raiz.add_child(tubo)
	var pie_g := Vector3(gp.x, p.y, gp.z)
	tubo.global_transform = Transform3D(Basis(Vector3(0, gp.y - p.y, 0), gn * 0.36, Vector3.UP.cross(gn) * 0.36), pie_g)
	for mi in tubo.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _oxido
	var llave: Node3D = null
	if ResourceLoader.exists("res://greywood/objetos/o_grifo.glb"):
		llave = (load("res://greywood/objetos/o_grifo.glb") as PackedScene).instantiate()
	if llave:
		raiz.add_child(llave)
		var cg := GwPuertas._caja(llave)
		llave.rotation.y = atan2(gn.x, gn.z)
		llave.global_position = gp + gn * (cg.size.z * 0.5) - Vector3(0, cg.size.y * 0.3, 0)
	# el cable pelado: baja del techo por la pared y termina enrollado en un gancho
	var cn: Vector3 = c[1]
	var cp: Vector3 = c[0] + cn * 0.04 + Vector3(0, 0.35, 0)
	var te := _ray(cp, cp + Vector3(0, 4.0, 0))
	var yt: float = float(te["position"].y) - 0.02 if not te.is_empty() else cp.y + 1.6
	_cable(raiz, Vector3(cp.x, yt, cp.z), cp, Color(0.09, 0.08, 0.075))
	var suelto := Node3D.new()
	raiz.add_child(suelto)
	_cable(suelto, cp, cp + cn * 0.1 + Vector3(0.0, -0.38, 0.0), Color(0.09, 0.08, 0.075))
	_cable(suelto, cp + cn * 0.1 + Vector3(0, -0.38, 0), cp + cn * 0.12 + Vector3(0, -0.47, 0), Color(0.75, 0.42, 0.2))
	# el charco (crece al abrir el grifo)
	var ch := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.7, 2.7)
	ch.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = _charco_tex()
	m.albedo_color = Color(0.05, 0.06, 0.065, 0.72)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.04
	m.metallic_specular = 0.9
	ch.material_override = m
	ch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ch.rotation.x = -PI / 2
	raiz.add_child(ch)
	ch.global_position = p + Vector3(0, 0.02, 0)
	ch.visible = false
	var luz := OmniLight3D.new()
	luz.light_color = Color(0.55, 0.75, 1.0)
	luz.omni_range = 3.2
	luz.shadow_enabled = false
	luz.visible = false
	raiz.add_child(luz)
	luz.global_position = p + Vector3(0, 0.25, 0)
	aguas.append({"lv": lv, "p": p, "donde": donde, "pg": gp, "pc": cp - Vector3(0, 0.25, 0), "abierto": false, "tirado": false, "nivel": 0.0,
		"charco": ch, "luz": luz, "raiz": raiz, "suelto": suelto, "t": 0.0, "snd": null})

func _radio(sala: String) -> void:
	var p := partida.armas.sitio(sala)
	if p == Vector3.INF or not ResourceLoader.exists("res://zarek/objetos/d_radio_capilla.glb"):
		return
	var n: Node3D = (load("res://zarek/objetos/d_radio_capilla.glb") as PackedScene).instantiate()
	add_child(n)
	n.global_position = p
	var c: Vector3 = juego.terror._centro(juego.terror._suelo_de(sala))
	n.rotation.y = atan2(c.x - p.x, c.z - p.z)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visibility_range_end = 16.0
	radios.append({"p": p + Vector3(0, 0.2, 0), "t": -1.0, "nodo": n})

# ================================================================================================== lo que se toca
func puntos() -> Array:
	var r := []
	for c in cosas:
		r.append({"k": "trampa_coger", "c": c, "p": c["p"], "r": 2.0, "peso": 0.7, "txt": "COGER EL CEPO" if c["k"] == "cepo" else "COGER LAS LATAS"})
	for t in puestas:
		r.append({"k": "trampa_quitar", "c": t, "p": (t["p"] as Vector3) + Vector3(0, 0.1, 0), "r": 1.9, "peso": 1.0, "txt": "RECOGER EL CEPO" if t["k"] == "cepo" else "RECOGER LAS LATAS"})
	for l in lamparas:
		if not l["caida"]:
			r.append({"k": "lampara", "l": l, "p": l["p"], "r": 2.0, "peso": 0.6, "txt": "SOLTAR LA LÁMPARA"})
	for a in aguas:
		r.append({"k": "grifo", "a": a, "p": a["pg"], "r": 1.9, "peso": 0.7, "txt": "CERRAR EL GRIFO" if a["abierto"] else "ABRIR EL GRIFO"})
		if not a["tirado"]:
			r.append({"k": "cable", "a": a, "p": a["pc"], "r": 1.9, "peso": 0.7, "txt": "TIRAR EL CABLE AL AGUA"})
	for x in radios:
		if float(x["t"]) < 0.0:
			r.append({"k": "radio", "x": x, "p": x["p"], "r": 2.0, "peso": 0.8, "txt": "PONER LA RADIO"})
	return r

func usar(o: Dictionary) -> void:
	match String(o["k"]):
		"trampa_coger":
			var c: Dictionary = o["c"]
			if int(llevo[c["k"]]) >= int(MAX[c["k"]]):
				juego.aviso("No puedes con más.")
				return
			llevo[c["k"]] = int(llevo[c["k"]]) + 1
			cosas.erase(c)
			if juego.evan:
				juego.evan.mano.coger(c["nodo"])
			(c["nodo"] as Node3D).queue_free()
			ZarekSonido.en(juego, "impacto_metal", o["p"], -10.0, 8.0, 1.2)
			if c["k"] == "cepo":
				partida.consejo("cepo", "Un cepo. Mira al suelo y toca PONER donde él vaya a pisar. No lo pises tú.")
			else:
				partida.consejo("latas", "Latas con cordel. Ponlas en el hueco de una puerta: si alguien cruza, las oirás desde cualquier sitio.")
			partida.guardar()
		"trampa_quitar":
			var t: Dictionary = o["c"]
			if int(llevo[t["k"]]) >= int(MAX[t["k"]]):
				juego.aviso("No puedes con más.")
				return
			llevo[t["k"]] = int(llevo[t["k"]]) + 1
			if juego.evan and t["k"] == "cepo":
				juego.evan.mano.coger(t["nodo"])
			_quitar(t)
			ZarekSonido.en(juego, "impacto_metal", o["p"], -12.0, 7.0, 1.3)
		"lampara":
			soltar_lampara(o["l"])
		"grifo":
			var a: Dictionary = o["a"]
			a["abierto"] = not a["abierto"]
			ZarekSonido.en(juego, "pomo", a["pg"], -6.0, 10.0, 0.7)
			if a["abierto"]:
				a["snd"] = ZarekSonido.en(juego, "grifo", a["pg"], -6.0, 14.0, 0.95)
				partida.consejo("agua", "El agua se extiende por el suelo. Cerca cuelga un cable pelado…")
		"cable":
			_tirar_cable(o["a"])
		"radio":
			var x: Dictionary = o["x"]
			x["t"] = 14.0
			ZarekSonido.en(juego, "interruptor", x["p"], -8.0, 8.0, 0.8)
			juego.aviso("La radio tarda en calentarse. Unos segundos. Muévete.")

# ================================================================================================== poner
## Dónde quedaría lo que llevas (el suelo delante de los pies, o el hueco de una puerta).
func colocable() -> Dictionary:
	var pl: AetherPlayerFP = juego.player
	var cam := pl.camera
	var f := -cam.global_transform.basis.z
	f.y = 0.0
	f = f.normalized()
	if int(llevo["latas"]) > 0:
		for d in juego.puertas.puertas:
			if not d["abierta"] or String(d["k"]) == "secreta" or d.has("bloqueo"):
				continue
			var c: Vector3 = juego.puertas.centro(d)
			var v := Vector3(c.x - pl.global_position.x, 0, c.z - pl.global_position.z)
			if absf(c.y - pl.global_position.y - 1.1) < 1.0 and v.length() < 1.9 and f.dot(v.normalized()) > 0.6 and not _hay(Vector3(c.x, float(d["y0"]), c.z), 0.8):
				return {"k": "latas", "p": Vector3(c.x, float(d["y0"]), c.z), "u": Vector3(float(d["u"][0]), 0, float(d["u"][1])), "w": float(d["w"]), "id": String(d["id"])}
	if int(llevo["cepo"]) > 0 and cam.global_transform.basis.z.y > 0.28:
		var p := pl.global_position + f * 1.0
		var s := _ray(p + Vector3(0, 0.7, 0), p - Vector3(0, 0.5, 0))
		if not s.is_empty() and (s["normal"] as Vector3).y > 0.9 and absf(float(s["position"].y) - pl.global_position.y) < 0.12 and not _hay(s["position"], 0.7):
			return {"k": "cepo", "p": s["position"], "yaw": atan2(f.x, f.z)}
	return {}

func _hay(p: Vector3, r: float) -> bool:
	return puestas.any(func(t): return (t["p"] as Vector3).distance_to(p) < r)

func poner() -> void:
	var c := colocable()
	if c.is_empty():
		return
	llevo[c["k"]] = int(llevo[c["k"]]) - 1
	if juego.evan:
		juego.evan.mano.prepara(String(c["k"]), (c["p"] as Vector3) + Vector3(0, 0.03, 0), 1.7)
	_colocar(c)
	if juego.evan and c["k"] == "cepo":
		juego.evan.mano.esconde_hasta_poner(c["nodo"])
	partida.inventos.aprende(String(c["k"]), "hecho")
	ZarekSonido.en(juego, "impacto_metal", c["p"], -10.0, 9.0, 1.1)
	if juego.damian:
		juego.damian.oir(c["p"], 3.5)

func _colocar(c: Dictionary) -> void:
	var n := Node3D.new()
	add_child(n)
	if c["k"] == "cepo":
		var m := _modelo("cepo")
		n.add_child(m)
		n.global_position = (c["p"] as Vector3) + Vector3(0, 0.016, 0)     # que no se hunda en las alfombras
		n.rotation.y = float(c["yaw"])
	else:
		var u: Vector3 = c["u"]
		var w := float(c["w"]) * 0.5
		var a: Vector3 = (c["p"] as Vector3) + Vector3(0, 0.24, 0) - u * w
		var b: Vector3 = (c["p"] as Vector3) + Vector3(0, 0.24, 0) + u * w
		var medio := (a + b) * 0.5 - Vector3(0, 0.05, 0)
		_cable(n, a, medio)
		_cable(n, medio, b)
		for k in 4:
			var la := _modelo("latas")
			n.add_child(la)
			var q := a.lerp(b, 0.2 + 0.2 * k)
			la.global_position = Vector3(q.x, q.y - 0.17 - 0.02 * (k % 2), q.z)
			la.rotation = Vector3(0.1 * (k - 1.5), k * 1.7, 0.12 * (k - 1.5))
	c["nodo"] = n
	c["armada"] = true
	puestas.append(c)

func _quitar(t: Dictionary) -> void:
	puestas.erase(t)
	if is_instance_valid(t["nodo"]):
		(t["nodo"] as Node3D).queue_free()

func _tirar_cable(a: Dictionary) -> void:
	a["tirado"] = true
	(a["suelto"] as Node3D).visible = false
	var n := Node3D.new()
	(a["raiz"] as Node3D).add_child(n)
	a["en_agua"] = n
	var cp: Vector3 = (a["pc"] as Vector3) + Vector3(0, 0.25, 0)
	var p: Vector3 = a["p"]
	var hacia := Vector3(p.x - cp.x, 0, p.z - cp.z)
	var pie := Vector3(cp.x, p.y + 0.015, cp.z) + hacia.normalized() * 0.25
	var fin := p + Vector3(0, 0.03, 0) - hacia.normalized() * 0.5
	var neg := Color(0.09, 0.08, 0.075)
	_cable(n, cp, pie, neg)
	var ant := pie
	var lado := hacia.normalized().cross(Vector3.UP)
	for k in range(1, 6):
		var q := pie.lerp(fin, k / 5.0) + lado * sin(k * 1.9) * 0.12 * (1.0 if k < 5 else 0.0)
		_cable(n, ant, q, neg if k < 5 else Color(0.75, 0.42, 0.2))
		ant = q
	ZarekSonido.en(juego, "impacto_tela", fin, -6.0, 10.0)
	juego.aviso("El cable cae al suelo. Con agua y con la corriente dada, quien pise ahí no lo cuenta igual." if float(a["nivel"]) < 0.5 else "El agua chisporrotea. No la pises.")
	partida.inventos.aprende("agua", "hecho")
	partida.guardar()

func viva(a: Dictionary) -> bool:
	return a["tirado"] and float(a["nivel"]) > 0.45 and juego.elec != null and juego.elec.corriente

# ================================================================================================== las lámparas
func soltar_lampara(l: Dictionary) -> void:
	if l["caida"]:
		return
	l["caida"] = true
	(l["cuerda"] as Node3D).visible = false
	var n: Node3D = l["nodo"]
	var caja := GwRegistro.new()
	var ab := caja._caja(n)
	caja.free()
	var baja := ab.position.y - float((l["suelo"] as Vector3).y) - 0.01
	ZarekSonido.en(juego, "cadenas", ab.get_center(), 2.0, 24.0, 1.4)
	if int(l["li"]) >= 0 and int(l["li"]) < juego.interior.luces.size():
		juego.interior.luces[int(l["li"])]["fundida"] = true
		(juego.interior.luces[int(l["li"])] as Dictionary).erase("cuelga")     # que el balanceo no la devuelva arriba
	var tw := create_tween()
	tw.tween_property(n, "global_position:y", n.global_position.y - baja, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_cae.bind(l))
	tw.tween_property(n, "rotation:z", n.rotation.z + 1.12, 0.42).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		var c2: AABB = juego.terror._caja_mundo(n)
		n.global_position.y += (float((l["suelo"] as Vector3).y) - c2.position.y) * 0.75)

func _cae(l: Dictionary) -> void:
	var p: Vector3 = l["suelo"]
	ZarekSonido.en(juego, "rotura_vidrio", p, 6.0, 60.0, 0.75)
	ZarekSonido.en(juego, "impacto_metal", p, 6.0, 60.0, 0.55)
	juego.interior.aplicar_estado()
	juego.player.shake(3.0)
	partida.vibrar(260, 0.9)
	var dm: GwDamian = juego.damian
	if dm and dm.visible and Vector2(dm.global_position.x - p.x, dm.global_position.z - p.z).length() < 1.3 and absf(dm.global_position.y - p.y) < 1.2:
		dm.herir("caido", 9.0, 3.0)
		partida.inventos._cayo("lampara", "Le ha caído encima. Tardará en levantarse.")
	elif dm:
		dm.atraer(p)
	var pj: Vector3 = juego.player.global_position
	if Vector2(pj.x - p.x, pj.z - p.z).length() < 0.95 and absf(pj.y - p.y) < 1.2:
		partida.danar(34.0, "casa")
	partida.guardar()

# ================================================================================================== cada fotograma
func tick(delta: float) -> void:
	_t += delta
	_t_evan = maxf(0.0, _t_evan - delta)
	var dm: GwDamian = juego.damian
	var pl: AetherPlayerFP = juego.player
	var hay_dm: bool = dm != null and dm.visible and dm.estado != GwDamian.S.FUERA
	for t in puestas.duplicate():
		var p: Vector3 = t["p"]
		if t["k"] == "cepo":
			if hay_dm and _cerca(dm.global_position, p, 0.62):
				_pisa_damian(t)
			elif _t_evan <= 0.0 and _cerca(pl.global_position, p, 0.3) and juego.historia.escondido.is_empty() and not partida.preso and float(t.get("t0", 0.0)) < _t - 1.5:
				_t_evan = 2.0
				_quitar(t)
				_salta(p)
				partida.danar(20.0, "casa")
				juego.aviso("Tu propio cepo. Se cierra en tu pierna.")
			if not t.has("t0"):
				t["t0"] = _t
		else:
			if hay_dm and _cruza(dm.global_position, t):
				_suenan(t, true)
			elif not pl.crouching and pl.running and _cruza(pl.global_position, t) and juego.historia.escondido.is_empty():
				_suenan(t, false)
	for a in aguas:
		_agua_tick(a, delta, dm, hay_dm)
	for x in radios:
		_radio_tick(x, delta, dm)

func _cerca(a: Vector3, p: Vector3, r: float) -> bool:
	return absf(a.y - p.y) < 0.6 and Vector2(a.x - p.x, a.z - p.z).length() < r

func _cruza(a: Vector3, t: Dictionary) -> bool:
	var p: Vector3 = t["p"]
	if absf(a.y - p.y) > 0.8:
		return false
	var u: Vector3 = t["u"]
	var v := Vector3(a.x - p.x, 0, a.z - p.z)
	return absf(v.dot(u)) < float(t["w"]) * 0.6 and absf(v.dot(u.cross(Vector3.UP))) < 0.32

func _salta(p: Vector3) -> void:
	ZarekSonido.en(juego, "cepo_salta", p + Vector3(0, 0.1, 0), 4.0, 40.0)

func _pisa_damian(t: Dictionary) -> void:
	var dm: GwDamian = juego.damian
	# ya ha caído antes: paseando, a veces lo ve y lo aparta de una patada
	if dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] and _rng.randf() < 0.2 * cazados:
		_quitar(t)
		_salta(t["p"])
		juego.aviso("Un golpe de metal, lejos. Ha visto el cepo.")
		return
	if not dm.herir("cepo", 8.0, 1.2):
		return
	cazados += 1
	_quitar(t)
	_salta(t["p"])
	var n := _modelo("cepo")
	juego.add_child(n)
	n.global_position = t["nodo"].global_position if is_instance_valid(t["nodo"]) else (t["p"] as Vector3) + Vector3(0, 0.016, 0)
	n.rotation.y = dm.rotation.y
	# el pie izquierdo, dentro (en su cuerpo, que mira a −Z, va 14 cm a la izquierda y 24 por delante)
	var pie := Basis(Vector3.UP, dm.rotation.y) * Vector3(-0.14, 0, -0.24)
	create_tween().tween_property(dm, "global_position", Vector3(n.global_position.x - pie.x, dm.global_position.y, n.global_position.z - pie.z), 0.12)
	get_tree().create_timer(8.0, false).timeout.connect(func():
		if is_instance_valid(n):
			n.queue_free())
	if juego.player.global_position.distance_to(t["p"]) > 7.0:
		juego.aviso("Un chasquido y un rugido. Ha caído en el cepo.")
	partida.vibrar(140, 0.7)

func _suenan(t: Dictionary, es_damian: bool) -> void:
	_quitar(t)
	var p: Vector3 = t["p"]
	for k in 3:
		get_tree().create_timer(0.09 * k, false).timeout.connect(func(): ZarekSonido.en(juego, "impacto_metal", p + Vector3(0.2 * k, 0.1, 0), 4.0, 70.0, 1.5 + 0.2 * k))
	if es_damian:
		var d := juego.puertas.por_id(String(t.get("id", ""))) as Dictionary
		var donde := String(d.get("lado_n", "")) if not d.is_empty() else ""
		juego.aviso("¡Las latas! Alguien ha cruzado%s." % (" junto a: " + donde.to_lower() if donde != "" else ""))
		partida.vibrar(220, 0.8)
		juego.damian.herir("golpe", 1.1, 0.0)
	elif juego.damian:
		juego.damian.oir(p, 25.0)
		juego.aviso("Te llevas por delante tus propias latas.")

func _agua_tick(a: Dictionary, delta: float, dm: GwDamian, hay_dm: bool) -> void:
	var ch: MeshInstance3D = a["charco"]
	var nv := float(a["nivel"])
	nv = minf(1.0, nv + delta / 7.0) if a["abierto"] else maxf(0.0, nv - delta / 90.0)
	a["nivel"] = nv
	ch.visible = nv > 0.03
	ch.scale = Vector3.ONE * lerpf(0.25, 1.0, sqrt(nv))
	var p: Vector3 = a["p"]
	if a["abierto"] and (a["snd"] == null or not is_instance_valid(a["snd"]) or not (a["snd"] as AudioStreamPlayer3D).playing) and juego.player.global_position.distance_to(a["pg"]) < 15.0:
		a["snd"] = ZarekSonido.en(juego, "grifo", a["pg"], -8.0, 14.0, 0.95)
	var luz: OmniLight3D = a["luz"]
	if not viva(a):
		luz.visible = false
		return
	# chispas sueltas: se ve y se oye que está vivo
	a["t"] = float(a["t"]) - delta
	if float(a["t"]) <= 0.0:
		a["t"] = _rng.randf_range(0.7, 2.6)
		a["chispa"] = 0.12
		if juego.player.global_position.distance_to(p) < 14.0:
			ZarekSonido.en(juego, "estatica", p, -12.0, 12.0, 1.8)
	a["chispa"] = maxf(0.0, float(a.get("chispa", 0.0)) - delta)
	luz.visible = float(a["chispa"]) > 0.0
	luz.light_energy = _rng.randf_range(1.0, 3.2)
	var r := 1.05 * sqrt(nv)
	if hay_dm and _cerca(dm.global_position, p, r):
		if dm.herir("chispa", 7.0, 1.6):
			_descarga(a)
			partida.inventos._cayo("agua", "")
	elif _t_evan <= 0.0 and _cerca(juego.player.global_position, p, r) and juego.historia.escondido.is_empty():
		_t_evan = 2.5
		_descarga(a)
		partida.danar(24.0, "casa")

func _descarga(a: Dictionary) -> void:
	var p: Vector3 = a["p"]
	a["chispa"] = 1.2
	ZarekSonido.en(juego, "zumbido", p + Vector3(0, 0.3, 0), 10.0, 40.0, 1.3)
	ZarekSonido.en(juego, "estatica", p, 6.0, 40.0, 1.2)
	juego.player.shake(1.5)
	partida.vibrar(400, 0.9)
	# salta el general de toda la casa
	get_tree().create_timer(1.1, false).timeout.connect(func():
		if juego.elec.corriente:
			juego.elec.pulsar_general()
			juego.aviso("Salta el general: toda la casa a oscuras. Está en el sótano, en Instalaciones."))

func _radio_tick(x: Dictionary, delta: float, dm: GwDamian) -> void:
	if float(x["t"]) < 0.0:
		return
	var antes := float(x["t"])
	x["t"] = antes - delta
	var p: Vector3 = x["p"]
	if antes > 0.0 and float(x["t"]) <= 0.0:
		x["suena"] = 24.0
		x["t"] = 0.0
		ZarekSonido.en(juego, "estatica", p, 4.0, 60.0)
		x["snd"] = ZarekSonido.en(juego, "titulo", p, 2.0, 60.0, 0.94)
		if dm:
			dm.atraer(p)
	if x.has("suena"):
		x["t"] = 0.0
		x["suena"] = float(x["suena"]) - delta
		var llega: bool = dm != null and dm.visible and dm.global_position.distance_to(p) < 1.9
		if float(x["suena"]) <= 0.0 or llega:
			x.erase("suena")
			x["t"] = -1.0
			var s = x.get("snd")
			if s != null and is_instance_valid(s):
				(s as Node).queue_free()
			ZarekSonido.en(juego, "interruptor", p, 0.0, 20.0, 0.7)
			if llega:
				ZarekSonido.en(juego, "damian_gruñe", p, 0.0, 22.0)

# ================================================================================================== guardado
func estado() -> Dictionary:
	return {"llevo": llevo.duplicate(), "quedan": cosas.map(func(c): return [c["k"], c["sala"]]), "cazados": cazados,
		"puestas": puestas.map(func(t): return {"k": t["k"], "p": [t["p"].x, t["p"].y, t["p"].z], "yaw": float(t.get("yaw", 0.0)), "w": float(t.get("w", 1.0)), "id": String(t.get("id", "")),
			"u": [t["u"].x, t["u"].z] if t.has("u") else [1.0, 0.0]}),
		"lamparas": lamparas.map(func(l): return l["caida"]), "aguas": aguas.map(func(a): return [a["abierto"], a["tirado"], a["nivel"]])}

func aplicar(s: Dictionary) -> void:
	if s.is_empty():
		return
	for c in cosas:
		(c["nodo"] as Node3D).queue_free()
	cosas.clear()
	for q in s.get("quedan", []):
		if not _repartir(String(q[0]), String(q[1])):
			_repartir(String(q[0]), "Lavadero")
	for k in llevo:
		llevo[k] = int(s.get("llevo", {}).get(k, 0))
	cazados = int(s.get("cazados", 0))
	for t in puestas.duplicate():
		_quitar(t)
	for t in s.get("puestas", []):
		var c := {"k": String(t["k"]), "p": Vector3(float(t["p"][0]), float(t["p"][1]), float(t["p"][2])), "yaw": float(t["yaw"]), "id": String(t["id"])}
		if c["k"] == "latas":
			c["u"] = Vector3(float(t["u"][0]), 0, float(t["u"][1]))
			c["w"] = float(t["w"])
		_colocar(c)
	var la: Array = s.get("lamparas", [])
	for i in mini(la.size(), lamparas.size()):
		if bool(la[i]):
			# ya caída: en el suelo desde el principio
			var l: Dictionary = lamparas[i]
			l["caida"] = true
			(l["cuerda"] as Node3D).visible = false
			(l["nodo"] as Node3D).visible = false
			if int(l["li"]) >= 0 and int(l["li"]) < juego.interior.luces.size():
				juego.interior.luces[int(l["li"])]["fundida"] = true
	juego.interior.aplicar_estado()
	var ag: Array = s.get("aguas", [])
	for i in mini(ag.size(), aguas.size()):
		aguas[i]["abierto"] = bool(ag[i][0])
		aguas[i]["nivel"] = float(ag[i][2])
		if bool(ag[i][1]) and not aguas[i]["tirado"]:
			_tirar_cable(aguas[i])
