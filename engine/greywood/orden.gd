class_name GwOrden
## Que nada atraviese a nada ni quede en el aire. Junta todas las cosas sueltas de la casa con su caja girada (lo del
## amueblado, lo de lleno.json —va fundido en mallas grandes: se mira su lista—, lo de detalle, terror, inventos…),
## busca cuáles se cruzan y cuáles no se apoyan en nada. Lo usan la prueba tests/gw_auditoria y el propio juego al cargar.

var cosas: Array = []
var celdas := {}            # Vector3i (1 m, y cada 1,5 m) → números de cosas

## Vuelve a mirar todo lo que hay (al cargar; ~0,1 s).
func rehace(gw: Node, ocultos := false) -> void:
	cosas.clear()
	celdas.clear()
	for o in recoge(gw, 7.0, ocultos):
		var z: Vector3 = (o["c"] as AABB).size
		if z.y > 0.012 and not (z.y < 0.05 and ("alfombra" in o["nom"] or "fleco" in o["nom"] or "papel" in o["nom"] or "ropa1" in o["nom"])):      # alfombras y papeles: se pisan
			_apunta(o)

func _apunta(o: Dictionary) -> void:
	cosas.append(o)
	for k in _claves(o["m"]):
		if not celdas.has(k):
			celdas[k] = []
		celdas[k].append(cosas.size() - 1)

static func _claves(b: AABB) -> Array:
	var r: Array = []
	for x in range(int(floor(b.position.x)), int(floor(b.end.x)) + 1):
		for y in range(int(floor(b.position.y / 1.5)), int(floor(b.end.y / 1.5)) + 1):
			for z in range(int(floor(b.position.z)), int(floor(b.end.z)) + 1):
				r.append(Vector3i(x, y, z))
	return r

## Una cosa puesta después: que las siguientes la tengan en cuenta.
func mete(n: Node3D, nom := "") -> void:
	var o := de_nodo(n, nom)
	if not o.is_empty():
		_apunta(o)

static func de_nodo(n: Node3D, nom := "") -> Dictionary:
	var c := AABB()
	for x in n.find_children("*", "MeshInstance3D", true, false):
		var g := x as MeshInstance3D
		if g.mesh:
			var a: AABB = n.global_transform.affine_inverse() * g.global_transform * g.mesh.get_aabb()
			c = a if c.size == Vector3.ZERO else c.merge(a)
	var r: Array = []
	_mete(r, nom, "", n.global_transform, c, n, -1, 99.0)
	return r[0] if not r.is_empty() else {}

## ¿Cabe aquí sin meterse en nada? («hasta» = cuánto puede entrar una caja en otra: las cajas son algo más grandes que las cosas)
func cabe(o: Dictionary, hasta := 0.012) -> bool:
	return o.is_empty() or choca_con(o, hasta).is_empty()

func choca_con(o: Dictionary, hasta := 0.012, sin_azar := false) -> Dictionary:
	for k in _claves(o["m"]):
		for i in celdas.get(k, []):
			var q: Dictionary = cosas[i]
			if q["nodo"] != null and (not is_instance_valid(q["nodo"]) or q["nodo"] == o["nodo"]):
				continue
			if sin_azar and q["nodo"] != null and q["nodo"].has_meta("azar"):
				continue
			if (q["m"] as AABB).intersects(o["m"]) and hondo(q, o) > hasta:
				return q
	return {}

## Un hueco redondo de radio r y alto h justo encima de p (para lo que se pone en un sitio al azar).
func hueco(p: Vector3, r := 0.13, h := 0.2) -> bool:
	var c := AABB(Vector3(-r, 0.015, -r), Vector3(r * 2.0, h, r * 2.0))
	var t := Transform3D(Basis(), p)
	return cabe({"t": t, "c": c, "m": t * c, "nodo": self})

## Con la partida ya montada: lo repartido al azar (meta «azar») que se cruce con algo de la historia o de otro reparto, fuera.
func limpia(gw: Node) -> int:
	rehace(gw, true)       # también lo que la historia enseña más tarde
	var n := 0
	for o in cosas:
		var x = o["nodo"]
		if x != null and is_instance_valid(x) and x.has_meta("azar") and not choca_con(o, 0.025).is_empty():
			x.visible = false
			if x is RigidBody3D and gw.fisica:
				gw.fisica.cuerpos.erase(x)
			o["m"] = AABB(Vector3(0, -900, 0), Vector3.ONE * 0.01)
			x.queue_free()
			n += 1
	return n

## Todas las cosas de menos de «tope» metros: {nom, quien, t (giro y sitio, sin escala), c (caja en su espacio, en metros), m (caja en el mundo), nodo, i}
static func recoge(gw: Node, tope := 1.3, ocultos := false) -> Array:
	var r: Array = []
	if gw.lleno:
		for i in gw.lleno.puestos.size():
			var e: Array = gw.lleno.puestos[i]
			if e.is_empty():
				continue
			_mete(r, e[0], "lleno", e[1], e[2], null, i, tope)
	var raices := {}
	var quita: Array = []
	for n in ["bosque", "puertas", "damian", "madre", "evan", "player", "vida", "clima", "atmosfera", "niebla", "escaleras", "electricidad", "elec", "bichos"]:
		var x = gw.get(n)
		if x is Node:
			quita.append(x)
	var piezas := {}
	for e in gw.interior.piezas_nodos:
		if is_instance_valid(e[0]):
			piezas[e[0]] = e[1]
	_baja(gw, gw, piezas, quita, raices, null, ocultos)
	for n in raices:
		var info: Array = raices[n]
		var c: AABB = info[0]
		var i := int(n.get_meta("pieza_i", -1))
		if n is RigidBody3D:
			for h in n.get_children():
				if h.has_meta("pieza_i"):
					i = int(h.get_meta("pieza_i"))
		_mete(r, info[1], info[2] + ("/azar" if n.has_meta("azar") else ""), (n as Node3D).global_transform, c, n, i, tope)
	return r

static func _mete(r: Array, nom: String, quien: String, t: Transform3D, c: AABB, nodo, i: int, tope: float) -> void:
	var e := t.basis.get_scale()
	var caja := AABB(c.position * e, c.size * e).abs()
	if maxf(caja.size.x, maxf(caja.size.y, caja.size.z)) > tope or caja.size.length() < 0.03:
		return
	var tt := Transform3D(t.basis.orthonormalized(), t.origin)
	r.append({"nom": nom, "quien": quien, "t": tt, "c": caja, "m": tt * caja, "nodo": nodo, "i": i})

static func _baja(n: Node, gw: Node, piezas: Dictionary, quita: Array, raices: Dictionary, raiz, ocultos := false) -> void:
	if n in quita or (n is Node3D and not (n as Node3D).visible and not ocultos) or n is CanvasLayer:
		return
	if raiz == null and n != gw and n is Node3D:
		if piezas.has(n):
			raiz = n
			raices[n] = [AABB(), String(piezas[n]["m"]).get_file(), "amueblado" + ("/" + String(piezas[n]["t"]) if piezas[n].has("t") else "")]
		elif n is RigidBody3D or (n.scene_file_path != "" and n.scene_file_path.ends_with(".glb")):
			raiz = n
			var nom := n.scene_file_path.get_file().get_basename()
			if nom == "":
				nom = String(n.get_meta("modelo", n.name))
				for h in n.find_children("*", "Node3D", true, false):
					if h.scene_file_path != "":
						nom = h.scene_file_path.get_file().get_basename()
						break
			raices[n] = [AABB(), nom, "física" if n is RigidBody3D else String(n.get_parent().name)]
	if raiz != null and n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var c: AABB = (raiz as Node3D).global_transform.affine_inverse() * (n as MeshInstance3D).global_transform * (n as MeshInstance3D).mesh.get_aabb()
		var a: AABB = raices[raiz][0]
		raices[raiz][0] = c if a.size == Vector3.ZERO else a.merge(c)
	for h in n.get_children():
		_baja(h, gw, piezas, quita, raices, raiz, ocultos)

## Cuánto se meten una en otra las dos cajas giradas (metros; 0 si no se tocan).
static func hondo(a: Dictionary, b: Dictionary) -> float:
	var ta: Transform3D = a["t"]
	var tb: Transform3D = b["t"]
	var ha: Vector3 = (a["c"] as AABB).size * 0.5
	var hb: Vector3 = (b["c"] as AABB).size * 0.5
	var d: Vector3 = tb * (b["c"] as AABB).get_center() - ta * (a["c"] as AABB).get_center()
	var ejes: Array = [ta.basis.x, ta.basis.y, ta.basis.z, tb.basis.x, tb.basis.y, tb.basis.z]
	for i in 3:
		for j in 3:
			var c: Vector3 = (ejes[i] as Vector3).cross(ejes[3 + j])
			if c.length_squared() > 0.001:
				ejes.append(c.normalized())
	var m := INF
	for e: Vector3 in ejes:
		var ra := absf(e.dot(ta.basis.x)) * ha.x + absf(e.dot(ta.basis.y)) * ha.y + absf(e.dot(ta.basis.z)) * ha.z
		var rb := absf(e.dot(tb.basis.x)) * hb.x + absf(e.dot(tb.basis.y)) * hb.y + absf(e.dot(tb.basis.z)) * hb.z
		var s := ra + rb - absf(d.dot(e))
		if s <= 0.0:
			return 0.0
		m = minf(m, s)
	return m

## Cuánto aire tiene debajo (metros; 3 si no hay nada): cinco rayos desde un poco por encima de su base.
static func apoyo(o: Dictionary, w: PhysicsDirectSpaceState3D) -> float:
	var b: AABB = o["m"]
	var c := b.get_center()
	var menos := 3.0
	var fuera: Array[RID] = []
	if o["nodo"] is CollisionObject3D:
		fuera.append((o["nodo"] as CollisionObject3D).get_rid())
	for p in [Vector2.ZERO, Vector2(0.35, 0.35), Vector2(-0.35, 0.35), Vector2(0.35, -0.35), Vector2(-0.35, -0.35)]:
		var d := Vector3(c.x + p.x * b.size.x, b.position.y + minf(0.12, b.size.y * 0.5), c.z + p.y * b.size.z)
		var q := PhysicsRayQueryParameters3D.create(d, d - Vector3(0, 3, 0), 1 | 8 | GwOido.CAPA)
		q.exclude = fuera
		q.hit_from_inside = true
		var h := w.intersect_ray(q)
		if not h.is_empty():
			menos = minf(menos, maxf(0.0, b.position.y - (h["position"] as Vector3).y))
	return menos

## ¿Está colgado de una pared o del techo? (algo sólido a menos de 6 cm por un costado o por arriba)
static func colgado(o: Dictionary, w: PhysicsDirectSpaceState3D) -> bool:
	var b: AABB = o["m"]
	var bx := BoxShape3D.new()
	bx.size = b.size + Vector3(0.12, 0.12, 0.12)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = bx
	q.transform = Transform3D(Basis(), b.get_center() + Vector3(0, 0.05, 0))
	q.collision_mask = 1 | GwOido.CAPA
	if o["nodo"] is CollisionObject3D:
		q.exclude = [(o["nodo"] as CollisionObject3D).get_rid()]
	return not w.intersect_shape(q, 1).is_empty()

## Cruce de verdad, triángulo a triángulo: las aristas de una que atraviesan la otra (y al revés). Devuelve el tamaño de lo que se cruza (m).
## Lento (solo para las pruebas). «mallas» = [[TriangleMesh, Transform3D], …] de cada cosa.
static func cruce(ma: Array, mb: Array) -> float:
	var pts: Array = []
	_aristas(ma, mb, pts)
	_aristas(mb, ma, pts)
	if pts.is_empty():
		return 0.0
	var c := AABB(pts[0], Vector3.ZERO)
	for p in pts:
		c = c.expand(p)
	return c.size.length()

static func _aristas(ma: Array, mb: Array, pts: Array) -> void:
	for b in mb:
		var bm: TriangleMesh = b[0]
		var ib: Transform3D = (b[1] as Transform3D).affine_inverse()
		var fb: PackedVector3Array = bm.get_faces()
		if fb.is_empty():
			continue
		var cb := AABB(fb[0], Vector3.ZERO)
		for v in fb:
			cb = cb.expand(v)
		for a in ma:
			var t: Transform3D = ib * (a[1] as Transform3D)
			var f: PackedVector3Array = t * (a[0] as TriangleMesh).get_faces()
			for i in range(0, f.size(), 3):
				for k in 3:
					var p := f[i + k]
					var q := f[i + (k + 1) % 3]
					if not cb.intersects_segment(p, q):
						continue
					var h := bm.intersect_segment(p, q)
					if not h.is_empty():
						pts.append((b[1] as Transform3D) * (h["position"] as Vector3))
						if pts.size() > 400:
							return

static func mallas(o: Dictionary, gw: Node) -> Array:
	var r: Array = []
	if o["nodo"] == null:
		var m: Mesh = gw.lleno.malla_de(o["nom"])
		r.append([m.generate_triangle_mesh(), gw.lleno.puestos[o["i"]][1]])
	else:
		var l: Array = (o["nodo"] as Node).find_children("*", "MeshInstance3D", true, false)
		if o["nodo"] is MeshInstance3D:
			l.append(o["nodo"])
		for x in l:
			if x.mesh and x.is_visible_in_tree():
				var tm: TriangleMesh = x.mesh.generate_triangle_mesh()
				if tm:
					r.append([tm, x.global_transform])
	return r
