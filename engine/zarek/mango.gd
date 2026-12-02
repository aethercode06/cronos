class_name ZarekMango
extends RefCounted
## Un objeto que se agarra (arma, linterna) preparado para la mano: el modelo con su eje largo en +X, el extremo del
## mango en −X y, medido en su propia malla, dónde está el mango (punto en el eje) y qué grosor tiene (radio).
## `nodo` es lo que se coloca en el mundo; `punto` y `radio` en su espacio local (metros).

var nodo: Node3D
var punto := Vector3.ZERO     # centro del mango en el sitio del agarre
var radio := 0.016
var largo := 0.3
var lente := Vector3.ZERO     # (linterna) el cristal, en local
var x0 := 0.0                 # el extremo del mango (x local)

## frac = dónde se agarra, desde el extremo del mango (0) hacia la punta (1)
static func crear(modelo: Node3D, frac: float, invertir := false, metros := 0.0, auto := false) -> ZarekMango:
	var m := ZarekMango.new()
	var ori: Node3D = ZarekDefensa._orientado(modelo, Vector3.LEFT if invertir else Vector3.RIGHT)
	var hold := Node3D.new()
	hold.add_child(ori)
	# a metros si se pide (la linterna viene en centímetros)
	var pts := _vertices(hold)
	if pts.is_empty():
		m.nodo = hold
		return m
	var mn := pts[0]
	var mx := pts[0]
	for p in pts:
		mn = mn.min(p)
		mx = mx.max(p)
	if metros > 0.0:
		var k := metros / maxf(0.0001, mx.x - mn.x)
		ori.scale *= k
		ori.position *= k
		for i in pts.size():
			pts[i] *= k
		mn *= k
		mx *= k
	m.largo = mx.x - mn.x
	# el mango es el extremo más fino: si el otro lo es claramente, el objeto se da la vuelta
	if auto and not invertir and frac < 0.5:
		# (se compara cerca de las puntas: la cabeza de la linterna o del hacha es lo más gordo)
		var r0 := _seccion(pts, mn.x + m.largo * 0.06, m.largo)
		var r1 := _seccion(pts, mx.x - m.largo * 0.06, m.largo)
		if r1.z * 1.2 < r0.z:
			var giro := Node3D.new()
			hold.remove_child(ori)
			hold.add_child(giro)
			giro.add_child(ori)
			giro.rotation.y = PI
			for i in pts.size():
				pts[i] = Vector3(-pts[i].x, pts[i].y, -pts[i].z)
			var mn2 := Vector3(-mx.x, mn.y, -mx.z)
			var mx2 := Vector3(-mn.x, mx.y, -mn.z)
			mn = mn2
			mx = mx2
	# el corte del mango a la altura del agarre (±2,5 cm): su centro y su radio
	var xg := mn.x + m.largo * frac
	var corte: Array[Vector3] = []
	var banda := maxf(0.02, m.largo * 0.04)
	while corte.size() < 12 and banda < m.largo * 0.3:
		corte.clear()
		for p in pts:
			if absf(p.x - xg) < banda:
				corte.append(p)
		banda *= 1.5
	if corte.size() < 4:
		corte = pts
	var c := Vector2.ZERO
	for p in corte:
		c += Vector2(p.y, p.z)
	c /= corte.size()
	var ds: Array = []
	for p in corte:
		ds.append(Vector2(p.y, p.z).distance_to(c))
	ds.sort()
	m.radio = clampf(float(ds[int(ds.size() * 0.75)]), 0.013, 0.045)   # ningún mango se agarra más fino que ~2,5 cm (los dedos no cierran más)
	m.punto = Vector3(xg, c.x, c.y)
	m.x0 = mn.x
	m.lente = Vector3(mx.x, c.x, c.y)
	m.nodo = hold
	return m

static func _vertices(raiz: Node3D) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		var mm := mi as MeshInstance3D
		if mm.mesh == null:
			continue
		var t := _rel(raiz, mm)
		for s in mm.mesh.get_surface_count():
			var arr := mm.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var paso := maxi(1, v.size() / 60000)
			for i in range(0, v.size(), paso):
				out.append(t * v[i])
	return out

static func _rel(raiz: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var q: Node = n
	while q and q != raiz:
		t = (q as Node3D).transform * t
		q = q.get_parent()
	return t

## centro (y, z) y radio del corte en x (mira una banda que crece hasta tener puntos)
static func _seccion(pts: Array[Vector3], x: float, largo: float) -> Vector3:
	var corte: Array[Vector3] = []
	var banda := maxf(0.02, largo * 0.04)
	while corte.size() < 12 and banda < largo * 0.3:
		corte.clear()
		for p in pts:
			if absf(p.x - x) < banda:
				corte.append(p)
		banda *= 1.5
	if corte.is_empty():
		return Vector3(0, 0, 1)
	var c := Vector2.ZERO
	for p in corte:
		c += Vector2(p.y, p.z)
	c /= corte.size()
	var ds: Array = []
	for p in corte:
		ds.append(Vector2(p.y, p.z).distance_to(c))
	ds.sort()
	return Vector3(c.x, c.y, float(ds[int(ds.size() * 0.75)]))
