extends RefCounted
class_name GwCamino
## Por dónde puede andar Damian en cada planta (y fuera), rodeando muebles y muros. Antes iba en línea recta de un punto
## a otro de su ruta y se quedaba atascado contra una pared: en el sótano y fuera, casi siempre.
## El mapa se calcula una vez en el ordenador con los choques de verdad (GW_CAMINO=1 → greywood/camino.res) y el juego
## solo lo carga. Hay que rehacerlo si cambian los muros, los muebles o las puertas.

const RUTA := "res://greywood/camino.res"
const PASO := 0.25
const RADIO := 0.29
const CAJAS := {"-2": Rect2(-12, -46, 24, 30), "-1": Rect2(-14, -10, 28, 20), "0": Rect2(-16, -16, 30, 28), "1": Rect2(-16, -10, 30, 22), "2": Rect2(-16, -10, 30, 22), "ext": Rect2(-60, -90, 140, 150)}

var _rejas := {}       # planta -> AStarGrid2D
var _altos := {}       # planta -> PackedFloat32Array
var _puertas: Array = []
var hay := false

# ================================================================== hacerlo (solo en el ordenador)
static func hornear(juego: Node3D) -> void:
	var esp: PhysicsDirectSpaceState3D = juego.get_world_3d().direct_space_state
	var fuera: Array[RID] = [juego.player.get_rid()]
	for n in juego.puertas.find_children("*", "CollisionObject3D", true, false):
		fuera.append((n as CollisionObject3D).get_rid())
	for n in juego.find_children("*", "RigidBody3D", true, false):
		fuera.append((n as CollisionObject3D).get_rid())
	if juego.damian:
		fuera.append(juego.damian.get_rid())
	var datos := {}
	for lv in CAJAS:
		var r: Rect2 = CAJAS[lv]
		var nx := int(r.size.x / PASO)
		var nz := int(r.size.y / PASO)
		var y0 := 0.0 if lv == "ext" else float(juego.datos["niveles"][lv]["y"])
		var alto := PackedFloat32Array()
		var cuesta := PackedByteArray()      # 0 no se pasa, 1 bien, 2 pegado a algo
		alto.resize(nx * nz)
		cuesta.resize(nx * nz)
		var ci := CylinderShape3D.new()
		ci.height = 1.3
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = ci
		q.collision_mask = 1
		q.exclude = fuera
		var libres := 0
		for i in nx:
			for k in nz:
				var id := i * nz + k
				var x := r.position.x + (i + 0.5) * PASO
				var z := r.position.y + (k + 0.5) * PASO
				var arriba := y0 + (1.7 if lv == "ext" else 1.1)
				var rq := PhysicsRayQueryParameters3D.create(Vector3(x, arriba, z), Vector3(x, y0 - 0.5, z), 1, fuera)
				var h := esp.intersect_ray(rq)
				if h.is_empty() or (h["normal"] as Vector3).y < 0.6:
					continue
				var y: float = (h["position"] as Vector3).y
				if lv != "ext" and absf(y - y0) > 0.12:
					continue
				if lv == "ext" and y > 1.0:
					continue
				alto[id] = y
				q.transform = Transform3D(Basis(), Vector3(x, y + 0.42 + 0.65, z))
				ci.radius = RADIO
				if not esp.intersect_shape(q, 1).is_empty():
					continue
				ci.radius = 0.5
				cuesta[id] = 1 if esp.intersect_shape(q, 1).is_empty() else 2
				libres += 1
		# escalones grandes (el borde del porche): no se sube ni se baja por ahí
		for i in nx:
			for k in nz:
				var id := i * nz + k
				if cuesta[id] == 0:
					continue
				for v in [[1, 0], [0, 1]]:
					var a: int = i + v[0]
					var b: int = k + v[1]
					if a < nx and b < nz and cuesta[a * nz + b] > 0 and absf(alto[a * nz + b] - alto[id]) > 0.3:
						cuesta[a * nz + b if alto[a * nz + b] > alto[id] else id] = 0
		datos[lv] = {"nx": nx, "nz": nz, "alto": alto, "cuesta": cuesta}
		print("GW camino %s: %d de %d casillas" % [lv, libres, nx * nz])
	var res := Resource.new()
	res.set_meta("datos", datos)
	print("GW camino guardado: %d" % ResourceSaver.save(res, RUTA, ResourceSaver.FLAG_COMPRESS))

# ================================================================== usarlo
func cargar(juego: Node3D) -> void:
	if not ResourceLoader.exists(RUTA):
		return
	var datos: Dictionary = (load(RUTA) as Resource).get_meta("datos", {})
	for lv in datos:
		var d: Dictionary = datos[lv]
		var r: Rect2 = CAJAS[lv]
		var g := AStarGrid2D.new()
		g.region = Rect2i(0, 0, int(d["nx"]), int(d["nz"]))
		g.cell_size = Vector2(PASO, PASO)
		g.offset = r.position + Vector2(PASO, PASO) * 0.5
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.update()
		var c: PackedByteArray = d["cuesta"]
		var nz := int(d["nz"])
		for id in c.size():
			if c[id] == 0:
				g.set_point_solid(Vector2i(id / nz, id % nz), true)
			elif c[id] == 2:
				g.set_point_weight_scale(Vector2i(id / nz, id % nz), 2.4)
		if lv != "ext":
			_sin_bolsas(g)
		_rejas[lv] = g
		_altos[lv] = [nz, d["alto"]]
	# las puertas con llave, atrancadas o con cadena cierran el paso mientras no se abran (las de la despensa no llevan cerrojo: él las cruzaba cerradas)
	if juego.puertas:
		for p in juego.puertas.puertas:
			if String(p["k"]) == "secreta" and (p["cerrojo"] as Dictionary).is_empty() or not _rejas.has(String(p["lv"])):
				continue
			var cs: Array = []
			var g: AStarGrid2D = _rejas[String(p["lv"])]
			var m := Vector2(float(p["m"][0]), float(p["m"][1]))
			var u := Vector2(float(p["u"][0]), float(p["u"][1]))
			for s in range(-4, 5):
				for t in range(-1, 2):
					var id := _casilla(g, m + u * (s * 0.2) + Vector2(-u.y, u.x) * (t * 0.2))
					if g.region.has_point(id) and not g.is_point_solid(id) and not id in cs:
						cs.append(id)
			_puertas.append({"p": p, "g": g, "c": cs, "cerrada": false})
	hay = not _rejas.is_empty()

## Huecos entre muebles sin salida (hasta metro y medio cuadrado): fuera del mapa. Si un empujón los metía ahí, no había camino a ninguna parte y se
## quedaban para siempre (la madre, en uno del vestíbulo).
func _sin_bolsas(g: AStarGrid2D) -> void:
	var visto := {}
	for i in range(g.region.position.x, g.region.end.x):
		for k in range(g.region.position.y, g.region.end.y):
			var id := Vector2i(i, k)
			if visto.has(id) or g.is_point_solid(id):
				continue
			var cola: Array[Vector2i] = [id]
			visto[id] = true
			var c := 0
			while c < cola.size():
				var u := cola[c]
				c += 1
				for d: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]:
					var n := u + d
					if g.region.has_point(n) and not visto.has(n) and not g.is_point_solid(n):
						visto[n] = true
						cola.append(n)
			if cola.size() <= 24:
				for u in cola:
					g.set_point_solid(u, true)

## Algo que se pone durante la partida y por donde no se pasa.
func tapa(lv: String, r: Rect2) -> void:
	if not _rejas.has(lv):
		return
	var g: AStarGrid2D = _rejas[lv]
	var a := _casilla(g, r.position - Vector2.ONE * RADIO)
	var b := _casilla(g, r.end + Vector2.ONE * RADIO)
	for i in range(a.x, b.x + 1):
		for k in range(a.y, b.y + 1):
			if g.region.has_point(Vector2i(i, k)):
				g.set_point_solid(Vector2i(i, k), true)

func _casilla(g: AStarGrid2D, q: Vector2) -> Vector2i:
	return Vector2i(((q - g.offset) / PASO).round())

func _libre_cerca(g: AStarGrid2D, id: Vector2i) -> Vector2i:
	if g.region.has_point(id) and not g.is_point_solid(id):
		return id
	for r in range(1, 9):
		var mejor := Vector2i(-1, -1)
		var bd := 1e9
		for a in range(-r, r + 1):
			for b in range(-r, r + 1):
				if maxi(absi(a), absi(b)) != r:
					continue
				var q := id + Vector2i(a, b)
				if g.region.has_point(q) and not g.is_point_solid(q) and a * a + b * b < bd:
					bd = a * a + b * b
					mejor = q
		if mejor.x >= 0:
			return mejor
	return Vector2i(-1, -1)

## Puntos de a hasta b en esa planta (vacío si no hay camino). Lo más cerca que se pueda llegar, si no se llega.
func ruta(lv: String, a: Vector3, b: Vector3) -> PackedVector2Array:
	if not _rejas.has(lv):
		return PackedVector2Array()
	for p in _puertas:
		var pu: Dictionary = p["p"]
		var cerrada: bool = not bool(pu["abierta"]) and (not (pu["cerrojo"] as Dictionary).is_empty() and not bool(pu.get("libre", false)) or bool(pu.get("atrancada", false)) or bool(pu.get("cadena", false)) or bool(pu.get("sellada", false)))
		if cerrada != bool(p["cerrada"]):
			p["cerrada"] = cerrada
			for id in p["c"]:
				(p["g"] as AStarGrid2D).set_point_solid(id, cerrada)
	var g: AStarGrid2D = _rejas[lv]
	var ia := _libre_cerca(g, _casilla(g, Vector2(a.x, a.z)))
	var ib := _libre_cerca(g, _casilla(g, Vector2(b.x, b.z)))
	if ia.x < 0 or ib.x < 0:
		return PackedVector2Array()
	return g.get_point_path(ia, ib, true)

## Lo mismo, pero dando un rodeo para no pasar por un sitio.
func ruta_sin(lv: String, a: Vector3, b: Vector3, evita: Vector3, r: float) -> PackedVector2Array:
	if not _rejas.has(lv):
		return PackedVector2Array()
	var g: AStarGrid2D = _rejas[lv]
	var antes := {}
	var c0 := _casilla(g, Vector2(evita.x - r, evita.z - r))
	var c1 := _casilla(g, Vector2(evita.x + r, evita.z + r))
	for i in range(c0.x, c1.x + 1):
		for k in range(c0.y, c1.y + 1):
			var id := Vector2i(i, k)
			if g.region.has_point(id) and not g.is_point_solid(id):
				antes[id] = g.get_point_weight_scale(id)
				g.set_point_weight_scale(id, 40.0)
	var ru := ruta(lv, a, b)
	for id in antes:
		g.set_point_weight_scale(id, antes[id])
	return ru

## ¿Se puede ir recto de a a b? (para no andar en zigzag de casilla en casilla)
func recto(lv: String, a: Vector2, b: Vector2) -> bool:
	var g: AStarGrid2D = _rejas[lv]
	var n := maxi(1, int(a.distance_to(b) / (PASO * 0.45)))
	for i in n + 1:
		var id := _casilla(g, a.lerp(b, float(i) / n))
		if not g.region.has_point(id) or g.is_point_solid(id) or g.get_point_weight_scale(id) > 1.5 and i > 2 and i < n - 2:
			return false
	return true

func altura(lv: String, q: Vector2, si_no: float) -> float:
	if not _rejas.has(lv):
		return si_no
	var g: AStarGrid2D = _rejas[lv]
	var id := _libre_cerca(g, _casilla(g, q))
	if id.x < 0:
		return si_no
	return (_altos[lv][1] as PackedFloat32Array)[id.x * int(_altos[lv][0]) + id.y]
