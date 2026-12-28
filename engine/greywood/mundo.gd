extends Node3D
class_name GwMundo
## Lo de fuera de la casa y lo de debajo, todo unido y a pie, sin fundidos:
##   taller ─ túnel de Damian ─ cobertizo ─ bosque · pozo ─ galería del agua ─ cámara de las ofrendas
##   túnel de las guardianas ─ derrumbe ─ cueva ─ bosque (la salida del final)
##   bosque: torre, barranco con un pino caído, cabaña de Damian, trampas
## Se levanta con tubos (galerías de sección irregular) y zanjas; los huecos del suelo y de los muros se abren antes de
## poner los choques (`abrir_muros`, `HUECOS`, `losas`).

const POZO := Vector3(-39.0, 0.0, -25.0)
const CIST := Vector3(-39.0, -8.6, -25.0)
const COB := Vector3(27.0, 0.02, -8.0)
const TORRE := Vector3(23.0, 0.0, -45.0)
const CABANA := Vector3(66.0, 0.0, -47.0)
const CABANA_R := 0.35
const PUENTE := Vector3(45.6, -0.06, -40.0)
const HOYO := Vector3(54.3, 0.0, -38.6)
const BOCA := Vector3(17.6, 0.0, -66.0)
## por dónde se entra y se sale de cada muro: [planta, eje fijo ('x'|'z'), valor, desde, hasta, alto]
const MUROS := [["-1", "x", 13.0, -2.72, -1.48, 2.1], ["-2", "x", -11.0, -28.72, -27.48, 2.1]]
## huecos del suelo de fuera (x0, z0, x1, z1)
const HUECOS := [[25.7, -9.95, 29.6, -8.65], [-39.72, -25.72, -38.28, -24.28], [13.2, -66.75, 17.5, -65.25], [53.4, -39.5, 55.2, -37.7]]

var juego: Node3D
var salas := {}                # nombre -> Node3D
var derrumbe: Node3D
var derrumbe_col: CollisionShape3D
var puertas: Array = []        # {id, n, p, abierta, llave, yaw0, col, k}
var _rng := RandomNumberGenerator.new()
var _t_ver := 0.0
static var nombres: Array = []

# ================================================================================================== barranco
const BZ0 := -66.0
const BZ1 := -12.0
static func b_centro(z: float) -> float:
	return 45.4 + sin(z * 0.21) * 1.1 + sin(z * 0.53 + 1.0) * 0.45
static func b_medio(z: float) -> float:
	return (3.0 + sin(z * 0.37 + 2.0) * 0.45) * smoothstep(BZ1 + 0.2, BZ1 - 6.0, z) + 1.0
static func b_hondo(z: float) -> float:
	return 3.5 * smoothstep(BZ1, BZ1 - 10.0, z) * smoothstep(BZ0, BZ0 + 2.4, z)

# ================================================================================================== huecos en lo que ya había
## Parte los muros del plano donde pasa una galería. Antes de los choques.
static func abrir_muros(datos: Dictionary) -> void:
	var r := []
	for m in datos.get("muros", []):
		var partido := false
		for h in MUROS:
			if String(m[0]) != h[0]:
				continue
			var ex: bool = h[1] == "x"
			var f0 := float(m[1] if ex else m[2])
			var f1 := float(m[3] if ex else m[4])
			if absf(f0 - h[2]) > 0.2 or absf(f1 - h[2]) > 0.2:
				continue
			var a := float(m[2] if ex else m[1])
			var b := float(m[4] if ex else m[3])
			if minf(a, b) > h[3] or maxf(a, b) < h[4]:
				continue
			var lo: float = h[3]
			var hi: float = h[4]
			for tr in [[a, lo if a < b else hi], [hi if a < b else lo, b]]:
				var q: Array = (m as Array).duplicate()
				q[2 if ex else 1] = tr[0]
				q[4 if ex else 3] = tr[1]
				r.append(q)
			# el dintel
			var d: Array = (m as Array).duplicate()
			d[2 if ex else 1] = lo
			d[4 if ex else 3] = hi
			d[6] = float(m[6]) + h[5]
			d[7] = float(m[7]) - h[5]
			r.append(d)
			partido = true
			break
		if not partido:
			r.append(m)
	datos["muros"] = r

## Encima de la rampa del túnel de Damian la losa de medio metro bajaba más que el techo: de pie se daba con la cabeza y no se pasaba.
const FINA := [29.6, -10.9, 32.4, -8.4]
static func huecos() -> Array:
	var r := HUECOS.duplicate()
	var z := BZ0
	while z < BZ1 - 0.01:
		var c := b_centro(z + 1.0)
		var w := b_medio(z + 1.0)
		if b_hondo(z + 1.0) > 0.015:
			r.append([c - w, z, c + w, z + 2.0])
		z += 2.0
	return r

## Losas del suelo de fuera sin los huecos: [x0, z0, x1, z1] → trozos.
static func losas(lista: Array) -> Array:
	var r := lista
	for h in huecos() + [FINA]:
		var s := []
		for q in r:
			if h[0] >= q[2] or h[2] <= q[0] or h[1] >= q[3] or h[3] <= q[1]:
				s.append(q)
				continue
			if q[1] < h[1]:
				s.append([q[0], q[1], q[2], h[1]])
			if q[3] > h[3]:
				s.append([q[0], h[3], q[2], q[3]])
			var z0 := maxf(q[1], h[1])
			var z1 := minf(q[3], h[3])
			if q[0] < h[0]:
				s.append([q[0], z0, h[0], z1])
			if q[2] > h[2]:
				s.append([h[2], z0, q[2], z1])
		r = s
	return r

## Los mismos huecos como polígonos, para la malla del suelo.
static func poligonos() -> Array[PackedVector2Array]:
	var r: Array[PackedVector2Array] = []
	for i in HUECOS.size():
		var h: Array = HUECOS[i]
		if i == 1:
			var c := PackedVector2Array()
			for k in 16:
				c.append(Vector2(POZO.x, POZO.z) + Vector2.from_angle(TAU * k / 16.0) * 0.72)
			r.append(c)
		else:
			r.append(PackedVector2Array([Vector2(h[0], h[1]), Vector2(h[2], h[1]), Vector2(h[2], h[3]), Vector2(h[0], h[3])]))
	# el barranco, por trozos (un polígono largo y torcido recortaría mal)
	var z := BZ0
	while z < BZ1 - 0.01:
		var a := z
		var b := z + 1.0
		if b_hondo(a) > 0.02 or b_hondo(b) > 0.02:
			r.append(PackedVector2Array([Vector2(b_centro(a) - b_medio(a), a), Vector2(b_centro(a) + b_medio(a), a), Vector2(b_centro(b) + b_medio(b), b), Vector2(b_centro(b) - b_medio(b), b)]))
		z += 1.0
	return r

## Quita de una malla lo que cae dentro de una caja, cortando los triángulos por el borde.
static func corta(mi: MeshInstance3D, caja: AABB) -> void:
	var am := mi.mesh as ArrayMesh
	if am == null or not (mi.global_transform * mi.get_aabb()).intersects(caja):
		return
	var t := mi.global_transform
	var inv := t.affine_inverse()
	var nueva := ArrayMesh.new()
	var planos := []
	for e in 3:
		var n := Vector3.ZERO
		n[e] = 1.0
		planos.append(Plane(n, caja.end[e]))
		planos.append(Plane(-n, -caja.position[e]))
	for s in am.get_surface_count():
		var st := SurfaceTool.new()
		st.create_from(am, s)
		var arr := st.commit_to_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var no: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var sale := SurfaceTool.new()
		sale.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in range(0, idx.size(), 3):
			var p := [t * v[idx[k]], t * v[idx[k + 1]], t * v[idx[k + 2]]]
			var n: Vector3 = no[idx[k]]
			var bb := AABB(p[0], Vector3.ZERO).expand(p[1]).expand(p[2])
			if not bb.grow(0.001).intersects(caja):
				for q in p:
					sale.set_normal(n)
					sale.add_vertex(inv * q)
				continue
			var dentro := PackedVector3Array(p)
			for pl in planos:
				if dentro.size() < 3:
					break
				var fuera := _medio(dentro, pl, true)
				dentro = _medio(dentro, pl, false)
				for i in range(1, fuera.size() - 1):
					for q in [fuera[0], fuera[i], fuera[i + 1]]:
						sale.set_normal(n)
						sale.add_vertex(inv * q)
		var m := am.surface_get_material(s)
		sale.commit(nueva)
		nueva.surface_set_material(nueva.get_surface_count() - 1, m)
	mi.mesh = nueva

## La parte de un polígono a un lado de un plano.
static func _medio(p: PackedVector3Array, pl: Plane, fuera: bool) -> PackedVector3Array:
	var r := PackedVector3Array()
	var s := 1.0 if fuera else -1.0
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		var da := pl.distance_to(a) * s
		var db := pl.distance_to(b) * s
		if da >= 0.0:
			r.append(a)
		if da > 0.0 and db < 0.0 or da < 0.0 and db > 0.0:
			r.append(a.lerp(b, da / (da - db)))
	return r

# ================================================================================================== construir
func construir(j: Node3D) -> void:
	juego = j
	_rng.seed = 77
	var casa: Node = juego.get_node_or_null("casa")
	if casa:
		for mi in casa.find_children("*", "MeshInstance3D", true, false):
			corta(mi, AABB(Vector3(12.6, -2.62, -2.72), Vector3(0.9, 2.12, 1.24)))
			corta(mi, AABB(Vector3(-11.5, -8.02, -28.72), Vector3(1.0, 2.12, 1.24)))
	_tunel_damian()
	_galeria()
	_cueva()
	_barranco()
	_cabana()
	_torre()
	for s in salas:
		(salas[s] as Node3D).visible = false
	print("GW mundo: %d sitios · %d puertas" % [salas.size(), puertas.size()])

func _raiz(nombre: String) -> Node3D:
	if not salas.has(nombre):
		var n := Node3D.new()
		n.name = nombre.validate_node_name()
		add_child(n)
		salas[nombre] = n
		if not nombre in nombres:
			nombres.append(nombre)
	return salas[nombre]

func _val(p: Vector3, s: float) -> float:
	return sin(p.x * 1.7 * s + 1.3) * cos(p.z * 1.9 * s + p.y * 1.1 * s) * 0.55 + sin(p.x * 4.1 * s + p.y * 3.7 * s + 0.4) * sin(p.z * 4.7 * s) * 0.45

## Galería por una lista de puntos {p: suelo, w: ancho, h: alto, k: "" | "recta" | "zanja"}. Sección de 16 puntos: suelo (5),
## pared derecha (3), bóveda (5), pared izquierda (3).
var _bocas: Array = []
var estrechos: Array = []
var ejes := {}                 # túnel → puntos por el medio (tests/gw_tuneles.gd los anda)
func tubo(nombre: String, lv: String, nodos: Array, m_pared := "roca", m_suelo := "suelo_tunel", ruido := 0.12) -> void:
	var an: Array = []           # anillos: {c, t, w, h, k}
	for i in nodos.size() - 1:
		var a: Dictionary = nodos[i]
		var b: Dictionary = nodos[i + 1]
		var ka := String(a.get("k", ""))
		var kb := String(b.get("k", ""))
		var L := (a["p"] as Vector3).distance_to(b["p"])
		var n := maxi(1, int(ceil(L / 0.75))) if L > 0.05 else 1
		var p0: Vector3 = nodos[i - 1]["p"] if i > 0 and ka == "" else a["p"] * 2.0 - b["p"]
		var p3: Vector3 = nodos[i + 2]["p"] if i + 2 < nodos.size() and kb == "" else b["p"] * 2.0 - a["p"]
		for q in n + (1 if i == nodos.size() - 2 else 0):
			var u := float(q) / n
			var c: Vector3 = (a["p"] as Vector3).cubic_interpolate(b["p"], p0, p3, u) if ka == "" and kb == "" else (a["p"] as Vector3).lerp(b["p"], u)
			an.append({"c": c, "w": lerpf(a["w"], b["w"], smoothstep(0.0, 1.0, u)), "h": lerpf(a["h"], b["h"], smoothstep(0.0, 1.0, u)), "k": ka if q == 0 or ka == kb else ("" if ka == "recta" else ka)})
	var ar: Array = []
	for i in an.size():
		var a: Dictionary = an[i]
		var d: Vector3 = an[mini(i + 1, an.size() - 1)]["c"] - an[maxi(i - 1, 0)]["c"]
		d.y = 0.0
		if d.length() < 0.05:
			d = an[mini(i + 2, an.size() - 1)]["c"] - an[maxi(i - 2, 0)]["c"]
			d.y = 0.0
		d = d.normalized()
		# las que van contra un muro, rectas a él
		if a["k"] == "recta":
			d = Vector3(signf(d.x), 0, 0) if absf(d.x) > absf(d.z) else Vector3(0, 0, signf(d.z))
		var der := d.cross(Vector3.UP)
		ar.append(_anillo(a, der, ruido))
	# donde acaba un túnel y empieza otro, el mismo anillo: cada uno hacía el suyo, girado a su manera, y quedaba una raja negra alrededor de la boca
	for e in [0, ar.size() - 1]:
		for bo in _bocas:
			if (bo["c"] as Vector3).distance_to(an[e]["c"]) < 0.03 and absf(bo["w"] - an[e]["w"]) < 0.05 and absf(bo["h"] - an[e]["h"]) < 0.05 and (bo["a"][0] as Vector3).distance_to(ar[e][0]) < 0.6:
				ar[e] = bo["a"]
				break
		_bocas.append({"c": an[e]["c"], "w": an[e]["w"], "h": an[e]["h"], "a": ar[e]})
	var st := {}
	for m in [m_pared, m_suelo]:
		if not st.has(m):
			var s := SurfaceTool.new()
			s.begin(Mesh.PRIMITIVE_TRIANGLES)
			s.set_smooth_group(0)
			st[m] = s
	var tri := PackedVector3Array()
	for i in ar.size() - 1:
		var a: Array = ar[i]
		var b: Array = ar[i + 1]
		var zanja: bool = an[i]["k"] == "zanja" and an[i + 1]["k"] == "zanja"
		for k in 16:
			if zanja and k >= 7 and k <= 12:
				continue
			var q := (k + 1) % 16
			var s: SurfaceTool = st[m_suelo if k < 4 else m_pared]
			for v in [a[k], b[k], b[q], a[k], b[q], a[q]]:
				s.add_vertex(v)
				tri.append(v)
	for e in [0, ar.size() - 1]:
		if String((nodos[0] if e == 0 else nodos[-1]).get("fin", "")) == "ciego":
			var c := Vector3.ZERO
			for v in ar[e]:
				c += v / 16.0
			for k in 16:
				var x: Vector3 = ar[e][k]
				var y: Vector3 = ar[e][(k + 1) % 16]
				for v in ([c, x, y] if e != 0 else [c, y, x]):
					(st[m_pared] as SurfaceTool).add_vertex(v)
					tri.append(v)
	ejes[nombre] = an.map(func(q): return q["c"])
	# los pasos estrechos, para las telarañas (GwTelas)
	for i in range(2, an.size() - 2):
		if float(an[i]["w"]) < 1.75 and String(an[i]["k"]) == "" and float(an[i]["h"]) > 1.8 and (estrechos.is_empty() or (estrechos[-1]["p"] as Vector3).distance_to(an[i]["c"]) > 9.0):
			estrechos.append({"s": nombre, "p": an[i]["c"], "d": (an[i + 1]["c"] as Vector3) - (an[i - 1]["c"] as Vector3), "w": an[i]["w"], "h": an[i]["h"]})
	var raiz := _raiz(nombre)
	for m in st:
		var s: SurfaceTool = st[m]
		s.index()
		s.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = s.commit()
		mi.material_override = juego.material(m)
		mi.ignore_occlusion_culling = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		raiz.add_child(mi)
	_choque(tri)
	for i in an.size() - 1:
		var a: Array = ar[i]
		var b: Array = ar[i + 1]
		var pol := []
		for v in [a[15], b[15], b[5], a[5]]:
			pol.append([(v as Vector3).x, (v as Vector3).z])
		juego.datos["suelos"].append({"lv": lv, "n": nombre, "y": minf(an[i]["c"].y, an[i + 1]["c"].y), "ext": true, "lugar": true, "p": pol})

func _choque(tri: PackedVector3Array) -> void:
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(tri)
	var cs := CollisionShape3D.new()
	cs.shape = sh
	juego.cuerpo.add_child(cs)
	if juego.oido_cuerpo:
		var co := CollisionShape3D.new()
		co.shape = sh
		juego.oido_cuerpo.add_child(co)

func _anillo(a: Dictionary, der: Vector3, ruido: float) -> Array:
	var c: Vector3 = a["c"]
	var w := float(a["w"]) * 0.5
	var h := float(a["h"])
	var r := []
	var k := String(a["k"])
	if k != "":
		if k == "zanja":
			h = maxf(0.03, -c.y + 0.02)
		for i in 5:
			r.append(Vector2(-w + w * i * 0.5, 0))
		for i in 3:
			r.append(Vector2(w, h * (i + 1) * 0.25 if k == "recta" else h * (i + 1) / 3.0))
		for i in 5:
			r.append(Vector2(w - w * i * 0.5, h))
		for i in 3:
			r.append(Vector2(-w, h * (3 - i) * 0.25 if k == "recta" else h * (3 - i) / 3.0))
	else:
		for i in 5:
			r.append(Vector2(-w + w * i * 0.5, 0))
		for q in [[1.05, 0.2], [1.08, 0.44], [1.0, 0.66]]:
			r.append(Vector2(w * q[0], h * q[1]))
		for i in 5:
			var an := deg_to_rad(28.0 + 31.0 * i)
			r.append(Vector2(w * cos(an) * 0.98, h * (0.62 + 0.38 * sin(an))))
		for q in [[1.0, 0.66], [1.08, 0.44], [1.05, 0.2]]:
			r.append(Vector2(-w * q[0], h * q[1]))
	var s := []
	for i in 16:
		var p := c + der * (r[i] as Vector2).x + Vector3(0, (r[i] as Vector2).y, 0)
		if k == "":
			var n := _val(p, 1.0)
			if i < 5:
				p.y += n * 0.045
			else:
				var o := (der * (r[i] as Vector2).x + Vector3(0, (r[i] as Vector2).y - h * 0.45, 0)).normalized()
				p += o * (n * ruido + ruido * 0.3)
		s.append(p)
	return s

func _p(x: float, y: float, z: float, w := 1.5, h := 2.1, k := "", fin := "") -> Dictionary:
	return {"p": Vector3(x, y, z), "w": w, "h": h, "k": k, "fin": fin}

## Un modelo del bosque: cada superficie, con el material de su nombre.
func pieza(m: String, p: Vector3, yaw := 0.0, padre: Node3D = self) -> Node3D:
	var ruta := "res://greywood/bosque/%s.glb" % m
	if not ResourceLoader.exists(ruta):
		push_warning("GwMundo: falta %s" % m)
		return null
	var n: Node3D = (load(ruta) as PackedScene).instantiate()
	padre.add_child(n)
	n.global_position = p
	n.rotation.y = yaw
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		for i in g.mesh.get_surface_count():
			var mm := g.mesh.surface_get_material(i)
			g.set_surface_override_material(i, mat(mm.resource_name if mm else "madera"))
	return n

var _mats := {}
func mat(k: String) -> Material:
	if _mats.has(k):
		return _mats[k]
	var m: Material
	match k:
		"cinta":
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(0.3, 0.018, 0.016)
			s.roughness = 0.9
			s.cull_mode = BaseMaterial3D.CULL_DISABLED
			m = s
		"cuerda":
			var s := StandardMaterial3D.new()
			s.albedo_texture = load("res://zarek/texturas/Fabric023/color.jpg") if ResourceLoader.exists("res://zarek/texturas/Fabric023/color.jpg") else null
			s.albedo_color = Color(0.24, 0.19, 0.125)
			s.uv1_triplanar = true
			s.uv1_scale = Vector3.ONE * 9.0
			s.roughness = 1.0
			m = s
		"tabla_fuera":
			# la tabla solapada, pintada de blanco hace sesenta años
			m = juego._desgaste("PaintedPlaster015", 1.5, Color(1, 1, 1), {"pintado": true, "color_pintura": Color(0.27, 0.28, 0.25), "color_fondo": Color(0.17, 0.15, 0.13),
				"desconchado": 0.6, "desvaido": 0.4, "relieve": 1.2, "suciedad": 1.0, "humedad": 0.8, "chorreones": 1.0, "musgo": 0.5, "cavidad": 0.7})
		"moldura_vieja":
			m = juego._desgaste("PaintedPlaster015", 1.1, Color(1, 1, 1), {"pintado": true, "color_pintura": Color(0.34, 0.33, 0.28), "color_fondo": Color(0.22, 0.19, 0.16),
				"desconchado": 0.45, "desvaido": 0.3, "relieve": 1.1, "suciedad": 1.0, "humedad": 0.5, "chorreones": 0.7, "musgo": 0.25, "cavidad": 0.7})
		"puerta_pintada":
			m = juego._desgaste("PaintedPlaster015", 0.9, Color(1, 1, 1), {"pintado": true, "color_pintura": Color(0.17, 0.25, 0.22), "color_fondo": Color(0.25, 0.2, 0.16),
				"desconchado": 0.5, "desvaido": 0.35, "relieve": 1.1, "suciedad": 0.9, "humedad": 0.4, "chorreones": 0.6, "musgo": 0.1, "cavidad": 0.6})
		"empapelado":
			m = juego._desgaste("Wallpaper001C", 1.3, Color(0.52, 0.56, 0.42), {"saturacion": 0.55, "relieve": 1.1, "suciedad": 1.0, "humedad": 1.0, "chorreones": 0.8, "goteras": 0.9, "musgo": 0.12, "cavidad": 0.6})
		"suelo_tablas":
			m = juego._desgaste("Planks037A", 1.9, Color(0.5, 0.42, 0.35), {"saturacion": 0.5, "relieve": 1.2, "suciedad": 0.9, "humedad": 0.0, "chorreones": 0.0, "musgo": 0.05, "polvo": 0.5})
		"cielo_raso":
			m = juego._desgaste("Plaster007", 1.8, Color(0.56, 0.53, 0.46), {"saturacion": 0.5, "relieve": 1.1, "suciedad": 1.0, "humedad": 0.0, "chorreones": 0.0, "goteras": 1.0, "musgo": 0.0})
		"letras":
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(0.62, 0.6, 0.52)
			s.roughness = 0.95
			m = s
		"entramado", "teja":
			m = juego.material("madera")
		"deposito":
			var s := StandardMaterial3D.new()
			s.albedo_color = Color(0.17, 0.045, 0.03)
			s.roughness = 0.6
			m = s
		_:
			m = juego.material(k)
	_mats[k] = m
	return m

func _pon(m: String, p: Vector3, yaw := 0.0, alto := 0.0, padre: Node3D = null, choque := false, mt: Material = null) -> Node3D:
	return juego.partida.lugares._pon(m, p, yaw, alto, padre if padre else self, choque, mt)

func _luz(p: Vector3, e: float, r: float, padre: Node3D, col := Color(1.0, 0.62, 0.3)) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = e
	l.omni_range = r
	l.omni_attenuation = 1.2
	l.shadow_enabled = false
	padre.add_child(l)
	l.global_position = p
	return l

func _escombros(p: Vector3, r: float, n: int, padre: Node3D) -> void:
	for i in n:
		var a := _rng.randf() * TAU
		var d := sqrt(_rng.randf()) * r
		var q := p + Vector3(cos(a) * d, -0.1, sin(a) * d)
		_pon(["zarek/muebles/boulder_01", "zarek/muebles/rock_moss_set_01", "zarek/muebles/rock_moss_set_02"][i % 3], q, _rng.randf() * TAU, _rng.randf_range(0.18, 0.55), padre)

# ================================================================================================== el túnel de Damian
func _tunel_damian() -> void:
	var N := "Túnel de Damian"
	tubo(N, "ext", [_p(12.98, -2.6, -2.1, 1.24, 2.1, "recta"), _p(13.36, -2.6, -2.1, 1.24, 2.1, "recta"), _p(13.4, -2.62, -2.1, 1.7, 2.3), _p(16.2, -2.68, -3.0, 1.6, 2.1),
		_p(19.0, -2.72, -6.4, 1.7, 2.15), _p(20.6, -2.72, -9.0, 3.4, 2.4), _p(22.6, -2.74, -11.0, 3.2, 2.35), _p(25.2, -2.7, -12.2, 1.6, 2.1), _p(28.6, -2.62, -12.6, 1.5, 2.05), _p(31.2, -2.5, -11.6, 1.5, 2.05),
		_p(31.4, -2.35, -9.9, 1.45, 2.05), _p(30.3, -2.15, -9.3, 1.35, 2.1), _p(29.62, -2.06, -9.3, 1.3, 2.06, "recta"), _p(29.58, -2.04, -9.3, 1.3, 2.05, "zanja"), _p(25.72, 0.0, -9.3, 1.3, 0.05, "zanja")])
	var s: Node3D = salas[N]
	# puntales y tablas: lo cavó él, a su manera
	for q in [[14.6, -2.35, 0.35], [17.6, -4.6, 0.95], [26.9, -12.45, 0.1], [31.35, -10.8, 1.55]]:
		var y := -2.66
		var b := Basis(Vector3.UP, -q[2])
		for sx in [-0.62, 0.62]:
			_viga(Vector3(q[0], y + 0.95, q[1]) + b * Vector3(0, 0, sx), Vector3(0.12, 1.95, 0.12), b, s)
		_viga(Vector3(q[0], y + 1.93, q[1]), Vector3(0.14, 0.13, 1.5), b, s)
	# lo ancho: donde deja lo que no quiere arriba
	_pon("zarek/kit/jaula", Vector3(22.7, -2.74, -9.7), 0.8, 0.0, s, false, juego.material("oxido"))
	_pon("zarek/objetos/x_tortura_rusted_chain_shackles", Vector3(21.0, -2.7, -10.6), 0.3, 0.0, s)
	_pon("zarek/objetos/x_huesos_skeleton", Vector3(22.75, -2.7, -9.75), 0.3, 0.0, s)
	_pon("greywood/hogar/ropa2", Vector3(19.7, -2.72, -9.5), 0.7, 0.0, s)
	_pon("greywood/hogar/ropa3", Vector3(20.2, -2.72, -10.2), 2.2, 0.0, s)
	_pon("greywood/hogar/cubo_fregona", Vector3(21.7, -2.72, -12.1), 0.0, 0.0, s)
	for i in 4:
		_pon("zarek/objetos/ropa_old_dirty_boots" if i % 2 == 0 else "zarek/objetos/ropa_boots", Vector3(20.1 + i * 0.36, -2.72, -7.55 + i * 0.12), PI, 0.24, s)
	var f := _pon("zarek/muebles/wooden_lantern_01", Vector3(23.6, -2.74, -10.2), 0.0, 0.3, s)
	if f:
		_luz(Vector3(23.4, -2.2, -10.4), 1.1, 4.6, s)

func _viga(c: Vector3, t: Vector3, b: Basis, padre: Node3D, m := "madera") -> void:
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = t
	mi.mesh = bx
	mi.material_override = juego.material(m)
	padre.add_child(mi)
	mi.global_transform = Transform3D(b, c)

# ================================================================================================== pozo y galería del agua
func _galeria() -> void:
	var N := "Fondo del pozo"
	tubo(N, "ext", [_p(-41.7, -8.6, -25, 1.2, 1.6, "", "ciego"), _p(-41.0, -8.6, -25, 3.6, 3.4), _p(-39.9, -8.6, -25, 4.7, 4.5), _p(-38.6, -8.6, -25, 4.7, 4.5), _p(-37.4, -8.6, -25.1, 3.4, 3.2), _p(-36.4, -8.6, -25.4, 1.5, 1.95)], "piedra", "suelo_tunel", 0.1)
	# la caña del pozo: un cilindro de piedra desde la bóveda hasta el brocal
	var techo := AABB(Vector3(-39.62, -5.2, -25.62), Vector3(1.24, 2.4, 1.24))
	for mi in (salas[N] as Node3D).find_children("*", "MeshInstance3D", true, false):
		corta(mi, techo)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 18:
		var a0 := TAU * k / 18.0
		var a1 := TAU * (k + 1) / 18.0
		for y in range(0, 10):
			var ya := lerpf(-4.75, 0.62, y / 10.0)
			var yb := lerpf(-4.75, 0.62, (y + 1) / 10.0)
			var r := 0.74
			var v := [Vector3(cos(a0) * r, ya, sin(a0) * r), Vector3(cos(a1) * r, ya, sin(a1) * r), Vector3(cos(a1) * r, yb, sin(a1) * r), Vector3(cos(a0) * r, yb, sin(a0) * r)]
			for q in [0, 1, 2, 0, 2, 3]:
				st.set_normal(-Vector3(v[q].x, 0, v[q].z).normalized())
				st.add_vertex(v[q])
	var ca := MeshInstance3D.new()
	ca.mesh = st.commit()
	var mp: Material = juego.material("piedra")
	ca.material_override = mp
	ca.ignore_occlusion_culling = true
	add_child(ca)
	ca.global_position = Vector3(POZO.x, 0, POZO.z)
	_travesano()
	# el agua del fondo
	_agua(CIST + Vector3(0, 0.1, 0), Vector2(5.4, 4.6), salas[N])
	var G := "Galería del agua"
	tubo(G, "ext", [_p(-36.4, -8.6, -25.4, 1.5, 1.95), _p(-33.0, -8.62, -27.2, 1.4, 1.9), _p(-29.4, -8.6, -28.4, 1.35, 1.25), _p(-26.6, -8.55, -27.6, 1.35, 1.2), _p(-25.4, -8.53, -26.9, 2.3, 2.0), _p(-24.2, -8.5, -26.0, 4.8, 3.3), _p(-22.4, -8.46, -25.4, 4.6, 3.2), _p(-21.3, -8.43, -25.25, 1.66, 2.1), _p(-20.4, -8.4, -25.2, 1.5, 2.0),
		_p(-16.6, -8.2, -26.6, 1.45, 1.95), _p(-13.6, -8.05, -27.9, 1.5, 2.1), _p(-11.62, -8.0, -28.1, 1.6, 2.25), _p(-11.6, -8.0, -28.1, 1.24, 2.1, "recta"), _p(-10.96, -8.0, -28.1, 1.24, 2.1, "recta")], "piedra", "suelo_tunel", 0.09)
	_agua(Vector3(-32.6, -8.54, -27.1), Vector2(5.6, 1.6), salas[G], 0.35)
	_agua(Vector3(-28.0, -8.52, -28.0), Vector2(4.6, 1.7), salas[G], -0.2)
	_luz_pozo = SpotLight3D.new()
	_luz_pozo.light_color = Color(0.55, 0.68, 0.9)
	_luz_pozo.light_energy = 5.0
	_luz_pozo.spot_range = 7.0
	_luz_pozo.spot_angle = 20.0
	(salas[N] as Node3D).add_child(_luz_pozo)
	_luz_pozo.global_position = CIST + Vector3(0, 5.6, 0)
	_luz_pozo.rotation.x = -PI / 2
	var e := _pon("zarek/objetos/x_huesos_skeleton", CIST, 0.0, 0.0, salas[N])
	if e:
		juego.partida.lugares._tumbar(e, Vector3(-PI / 2, 1.25, 0), CIST + Vector3(0.15, 0.0, -1.7))
		juego.partida.lugares._apagar(e, Color(0.55, 0.5, 0.4))
	_pon("zarek/muebles/wooden_bucket_02", CIST + Vector3(-1.4, 0.03, 0.9), 0.8, 0.0, salas[N])
	# la cuerda, cuando la pongan
	cuerda = Node3D.new()
	add_child(cuerda)
	cuerda.global_position = POZO + Basis(Vector3.UP, POZO_R) * Vector3(0.1, 1.78, 0.0)
	cuerda.rotation.y = POZO_R
	for i in 3:
		var t := MeshInstance3D.new()
		var to := TorusMesh.new()
		to.inner_radius = 0.093
		to.outer_radius = 0.121
		to.rings = 20
		to.ring_segments = 8
		t.mesh = to
		t.material_override = mat("cuerda")
		cuerda.add_child(t)
		t.rotation = Vector3(0.0, 0.0, PI / 2 + 0.13)
		t.scale = Vector3(1.12, 1.0, 0.92)
		t.position = Vector3(-0.034 + i * 0.03, 0.0, 0.0)
		_vueltas.append(t)
	_cuelga = Node3D.new()
	cuerda.add_child(_cuelga)
	_cuelga.position = Vector3(0.045, 0.0, 0.098)
	var q0 := _cuelga.global_position
	var ca2: Node3D = juego.partida.trampas._cable(_cuelga, q0, Vector3(q0.x, CIST.y + 0.35, q0.z))
	for mi in ca2.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat("cuerda")
		(mi as MeshInstance3D).visibility_range_end = 26.0
		(mi as MeshInstance3D).ignore_occlusion_culling = true
	cuerda.visible = OS.get_environment("GW_VER_CUERDA") != ""

## El travesaño del pozo: dos pies de madera y un palo cruzado, de donde colgaba la polea. Ahí se ata la cuerda.
const POZO_R := 0.6
var _cuelga: Node3D
var _vueltas: Array = []
func _travesano() -> void:
	var b := Basis(Vector3.UP, POZO_R)
	for sx in [-1.0, 1.0]:
		# de pie: su largo (X) hacia arriba y un poco abiertos por abajo
		var arriba := Vector3(-sx * 0.05, 1.0, 0.0).normalized()
		var lado := Vector3(1.0, sx * 0.05, 0.0).normalized()
		_madero(Transform3D(b * Basis(arriba * 2.12, lado * 0.62, arriba.cross(lado) * 0.95), POZO + b * (Vector3(sx * 1.02, -0.15, 0.0) + lado * 0.07)))
		juego._caja(POZO + b * Vector3(sx * 0.97, 1.0, 0.0), Vector3(0.17, 2.0, 0.17), b)
	_madero(Transform3D(b * Basis(Vector3(2.3, 0.02, 0), Vector3(0, 0.75, 0), Vector3(0, 0, 0.95)), POZO + b * Vector3(-1.15, 1.862, 0.0)))

func _madero(t: Transform3D) -> void:
	var n: Node3D = (load("res://zarek/kit/vigueta.glb") as PackedScene).instantiate()
	var g: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	var mi := MeshInstance3D.new()
	mi.mesh = g.mesh
	mi.material_override = juego.material("tabla")
	mi.visibility_range_end = 60.0
	add_child(mi)
	mi.global_transform = t
	n.free()

## La cuerda, según se va atando: una vuelta detrás de otra, y luego lo que cae al pozo.
func ata(k: float) -> void:
	for i in _vueltas.size():
		_vueltas[i].visible = k >= float(i) / 3.0 + 0.05
	_cuelga.scale = Vector3(1, maxf(0.02, k), 1)
var _luz_pozo: SpotLight3D
var cuerda: Node3D

func _agua(p: Vector3, t: Vector2, padre: Node3D, yaw := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var qm := PlaneMesh.new()
	qm.size = t
	mi.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.015, 0.02, 0.02, 0.86)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic_specular = 0.8
	mi.material_override = m
	padre.add_child(mi)
	mi.global_position = p
	mi.rotation.y = yaw

# ================================================================================================== la cueva (la salida)
func _cueva() -> void:
	var N := "Cueva"
	tubo(N, "ext", [_p(-0.5, -8.0, -48.9, 2.0, 3.5, "recta"), _p(-0.5, -8.0, -49.05, 2.0, 3.4, "recta"), _p(-0.5, -8.0, -49.1, 2.2, 2.7), _p(0.8, -7.8, -52.6, 1.7, 2.2), _p(-1.0, -7.2, -56.8, 2.3, 2.5), _p(-0.4, -6.4, -61.0, 3.8, 3.6), _p(2.6, -5.4, -64.8, 2.6, 2.7),
		_p(6.6, -4.2, -66.6, 1.8, 2.2), _p(10.4, -3.1, -66.4, 1.7, 2.2), _p(12.6, -2.62, -66.0, 1.6, 2.1), _p(13.18, -2.55, -66.0, 1.5, 2.05, "recta"), _p(13.22, -2.54, -66.0, 1.5, 2.04, "zanja"), _p(17.48, 0.0, -66.0, 1.5, 0.05, "zanja")], "roca", "suelo_tunel", 0.2)
	_escombros(Vector3(-1.2, -6.45, -61.6), 1.2, 6, salas[N])
	_escombros(Vector3(15.4, 0.1, -64.5), 0.6, 4, self)
	_escombros(Vector3(15.0, 0.1, -67.6), 0.7, 5, self)
	_escombros(Vector3(12.4, 0.1, -66.0), 0.8, 5, self)
	# el derrumbe que cierra el paso hasta el final
	derrumbe = Node3D.new()
	add_child(derrumbe)
	# detrás, las grandes, apoyadas unas en otras hasta el techo: [x, y (base), z, altura, giro]
	for q in [[-1.15, -8.12, -49.75, 0.95, 0.4], [-0.05, -8.12, -49.85, 0.85, 1.9], [-0.6, -7.42, -49.95, 0.85, 1.2], [0.25, -7.45, -49.8, 0.75, 2.9], [-1.35, -7.3, -49.8, 0.8, 2.2],
			[-1.0, -6.75, -49.9, 0.8, 0.2], [0.0, -6.8, -49.9, 0.8, 1.5], [-0.55, -6.1, -49.95, 0.85, 2.6], [-1.3, -6.1, -49.85, 0.7, 1.0], [0.3, -6.1, -49.85, 0.7, 0.3]]:
		var g := _pon("zarek/muebles/boulder_01", Vector3(q[0], q[1], q[2]), q[4], q[3], derrumbe)
		g.set_meta("fondo", true)
	# la que hace de tapón, y delante las que se pueden coger con las manos
	_pon("zarek/muebles/boulder_01", Vector3(-0.5, -6.88, -49.35), 1.35, 0.55, derrumbe).set_meta("tapon", true)
	var i := 0
	for q in [[-0.82, -7.05, -48.98, 1, 0.3], [-0.2, -7.06, -48.96, 3, 1.1], [-0.52, -7.36, -48.84, 2, 0.1], [-1.1, -7.42, -48.9, 4, 2.0], [0.1, -7.4, -48.86, 4, 2.4], [-0.86, -7.72, -48.72, 3, 0.4], [-0.18, -7.74, -48.68, 1, 2.7],
			[-1.15, -8.02, -48.58, 1, 1.7], [-0.55, -8.02, -48.5, 2, 0.5], [0.08, -8.02, -48.56, 3, 2.0]]:
		var g := _pon("greywood/misiones/roca_%d" % q[3], Vector3(q[0], q[1], q[2]), q[4], 0.0, derrumbe)
		g.set_meta("suelta", i)
		i += 1
	derrumbe_col = CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(2.4, 3.4, 0.8)
	derrumbe_col.shape = bx
	derrumbe_col.position = Vector3(-0.5, -6.3, -49.5)
	juego.cuerpo.add_child(derrumbe_col)

## El montón cede hacia el otro lado. `ya` = sin verlo caer (partida cargada).
func abrir_cueva(ya := true) -> void:
	if ya:
		derrumbe.visible = false
	else:
		var tw := create_tween().set_parallel(true)
		for n in derrumbe.get_children():
			var q: Vector3 = (n as Node3D).position
			var t := clampf((q.y + 8.1) * 0.18, 0.0, 0.4)
			tw.tween_property(n, "position", Vector3(q.x + signf(q.x + 0.5) * 0.55, -8.75, q.z - 0.5), 0.5 + 0.2 * (q.y + 8.1)).set_delay(0.4 - t).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(n, "rotation:x", (n as Node3D).rotation.x - 1.1, 0.8).set_delay(0.4 - t)
		tw.chain().tween_callback(func(): derrumbe.visible = false)
	derrumbe_col.disabled = true

# ================================================================================================== el barranco
func _barranco() -> void:
	var perfil := [[-1.12, 0.012], [-1.0, 0.0], [-0.86, -0.32], [-0.66, -0.74], [-0.42, -0.97], [0.0, -1.0], [0.4, -0.96], [0.64, -0.8], [0.84, -0.36], [1.0, 0.0], [1.12, 0.012]]
	var ar := []
	var z := BZ0
	while z <= BZ1 + 0.01:
		var c := b_centro(z)
		var w := b_medio(z)
		var h := b_hondo(z)
		var l := []
		for i in perfil.size():
			var q: Array = perfil[i]
			var p := Vector3(c + w * q[0], h * q[1] if i > 0 and i < perfil.size() - 1 else -0.03, z)
			if i > 1 and i < perfil.size() - 2 and h > 0.3:
				var n := _val(p, 0.8)
				p.x += n * 0.32 * (0.0 if i == 5 else 1.0)
				p.y += n * (0.12 if i in [4, 5, 6] else 0.3)
			l.append(p)
		ar.append(l)
		z += 1.0
	var st := {"roca": SurfaceTool.new(), "camino": SurfaceTool.new()}
	for k in st:
		(st[k] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
		(st[k] as SurfaceTool).set_smooth_group(0)
	var tri := PackedVector3Array()
	for i in ar.size() - 1:
		for k in perfil.size() - 1:
			var a: Array = ar[i]
			var b: Array = ar[i + 1]
			var s: SurfaceTool = st["camino" if k in [4, 5] else "roca"]
			for v in [a[k], a[k + 1], b[k + 1], a[k], b[k + 1], b[k]]:
				s.add_vertex(v)
				tri.append(v)
	for k in st:
		var s: SurfaceTool = st[k]
		s.index()
		s.generate_normals()
		s.generate_tangents() if false else null
		var mi := MeshInstance3D.new()
		mi.mesh = s.commit()
		mi.material_override = juego.material(k)
		add_child(mi)
	_choque(tri)
	# el pino caído
	var pu := pieza("puente", PUENTE, 0.0)
	if pu:
		pu.rotation = Vector3(0, 0.04, 0.0)
	juego._caja(PUENTE + Vector3(0.05, 0.12, 0), Vector3(9.7, 0.24, 0.52), Basis(Vector3.UP, 0.04))
	for q in [[-4.95, 0.1], [4.95, 0.1]]:
		juego._rampa(Vector2(PUENTE.x + q[0] * 1.12, PUENTE.z), Vector2(PUENTE.x + q[0] * 0.93, PUENTE.z), 0.8, 0.0, 0.19)
	# abajo, piedras y un hilo de agua
	for i in 16:
		var zz := lerpf(-62.0, -26.0, (i + _rng.randf() * 0.6) / 16.0)
		_pon(["zarek/muebles/rock_moss_set_01", "zarek/muebles/boulder_01", "zarek/muebles/rock_moss_set_02"][i % 3], Vector3(b_centro(zz) + _rng.randf_range(-1.0, 1.0), -b_hondo(zz) - 0.1, zz), _rng.randf() * TAU, _rng.randf_range(0.2, 0.7))

# ================================================================================================== la cabaña y la torre
func _cabana() -> void:
	var N := "Cabaña del bosque"
	var b := Basis(Vector3.UP, CABANA_R)
	var c := pieza("cabana", CABANA, CABANA_R)
	if c:
		for mi in c.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).visibility_range_end = 90.0
	var W := 2.75
	var D := 2.35
	# choques: en Godot el frente (la puerta) queda hacia +Z de la pieza
	for q in [[-W, 0.0, 0.3, 2 * D], [W, 0.0, 0.3, 2 * D]]:
		juego._caja(CABANA + b * Vector3(q[0], 1.4, q[1]), Vector3(q[2], 2.8, q[3]), b, true)
	juego._caja(CABANA + b * Vector3(0, 1.4, -D), Vector3(2 * W, 2.8, 0.3), b, true)
	juego._caja(CABANA + b * Vector3((-W + 0.5) * 0.5, 1.4, D), Vector3(W + 0.5, 2.8, 0.3), b, true)
	juego._caja(CABANA + b * Vector3((W + 1.5) * 0.5, 1.4, D), Vector3(W - 1.5, 2.8, 0.3), b, true)
	juego._caja(CABANA + b * Vector3(1.0, 2.5, D), Vector3(1.1, 0.75, 0.3), b, true)
	var s := _raiz(N)
	var pol := []
	for q in [Vector3(-W, 0, -D), Vector3(W, 0, -D), Vector3(W, 0, D), Vector3(-W, 0, D)]:
		var v := CABANA + b * (q as Vector3)
		pol.append([v.x, v.z])
	juego.datos["suelos"].append({"lv": "ext", "n": N, "y": 0.02, "ext": true, "lugar": true, "p": pol})
	var en := func(x: float, y: float, z: float) -> Vector3: return CABANA + b * Vector3(x, y, z)
	_pon("zarek/muebles/old_bed_frame", en.call(-2.0, 0.02, -1.35), CABANA_R + PI / 2, 0.85, s, true)
	var jn := _pon("zarek/kit/jergon", en.call(-1.75, 0.42, -1.4), CABANA_R + PI / 2, 0.0, s)
	if jn:
		jn.scale = Vector3(0.84, 1.0, 0.9)
		GwVecinos.tela_vieja(jn, Color(0.28, 0.24, 0.18))
	juego.partida.lugares._apagar(_pon("zarek/muebles/wooden_table_02", en.call(0.6, 0.02, -1.85), CABANA_R, 0.78, s, true), Color(0.26, 0.24, 0.23))
	_pon("greywood/hogar/panel_herramientas", en.call(0.7, 1.35, -2.18), CABANA_R, 0.0, s)
	_pon("zarek/objetos/s_estufa" if ResourceLoader.exists("res://zarek/objetos/s_estufa.glb") else "zarek/muebles/wooden_barrels_01", en.call(2.2, 0.02, -1.6), CABANA_R - PI / 2, 0.95, s, true)
	_pon("greywood/hogar/lena", en.call(2.25, 0.02, -0.6), CABANA_R + 0.3, 0.0, s)
	for i in 5:
		_pon("zarek/objetos/x_huesos_deer_skull" if ResourceLoader.exists("res://zarek/objetos/x_huesos_deer_skull.glb") else "zarek/objetos/x_huesos_human_skull", en.call(-2.55, 1.95, -1.4 + i * 0.55), CABANA_R + PI / 2, 0.24, s)
	_pon("zarek/objetos/s_cepo", en.call(1.9, 0.04, 1.5), 0.6, 0.0, s)
	_pon("zarek/objetos/s_cepo", en.call(2.3, 0.04, 1.1), 1.9, 0.0, s)
	_pon("greywood/hogar/ropa1", en.call(-1.0, 0.03, 0.7), 1.0, 0.0, s)
	GwVecinos.tela_vieja(_pon("zarek/kit/manta", en.call(-1.75, 0.5, -1.4), CABANA_R + PI / 2, 0.0, s), Color(0.17, 0.15, 0.16))
	var f := _pon("zarek/muebles/wooden_lantern_01", en.call(1.15, 0.8, -1.75), 0.4, 0.3, s)
	if f:
		juego.partida.lugares._apagar(f, Color(0.4, 0.34, 0.28))
		_luz(en.call(1.0, 1.35, -1.5), 1.8, 6.0, s)
	# de lejos se ve la ventana encendida: es lo que se busca desde la torre
	var v := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.84, 0.84)
	v.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.55, 0.3, 0.12, 0.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_fog = true
	v.material_override = m
	add_child(v)
	v.global_transform = Transform3D(b * Basis(Vector3.UP, -PI / 2), en.call(-W + 0.02, 1.37, 0.0))
	v.set_meta("ventana", true)
	_puerta("cabana", "puerta_cabana", en.call(0.55, 0.06, D), CABANA_R, 0.9, "")

func _torre() -> void:
	pieza("torre", TORRE, 0.0)
	pieza("escala", TORRE + Vector3(0, 0, 1.62), 0.0)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			juego._caja(TORRE + Vector3(1.45 * sx, 1.5, 1.45 * sz), Vector3(0.24, 3.0, 0.24))
	juego._caja(TORRE + Vector3(0, 5.13, 0), Vector3(2.7, 0.14, 2.75), Basis.IDENTITY, true)
	for q in [[Vector3(-1.18, 5.75, 0), Vector3(0.12, 1.2, 2.4)], [Vector3(1.18, 5.75, 0), Vector3(0.12, 1.2, 2.4)], [Vector3(0, 5.75, -1.18), Vector3(2.4, 1.2, 0.12)], [Vector3(-0.8, 5.75, 1.18), Vector3(0.8, 1.2, 0.12)], [Vector3(0.8, 5.75, 1.18), Vector3(0.8, 1.2, 0.12)], [Vector3(0, 5.75, 1.25), Vector3(0.9, 1.2, 0.08)]]:
		juego._caja(TORRE + q[0], q[1])
	_pon("greywood/hogar/lata_abierta", TORRE + Vector3(-0.8, 5.21, -0.6), 0.5)
	_pon("greywood/hogar/manta_sillon" if ResourceLoader.exists("res://greywood/hogar/manta_sillon.glb") else "greywood/hogar/ropa1", TORRE + Vector3(-0.75, 5.22, 0.4), 0.9)

## Una puerta de fuera (no es del plano): hoja que gira, con su choque.
func _puerta(id: String, m: String, bis: Vector3, yaw: float, ancho: float, llave: String) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	n.global_position = bis
	n.rotation.y = yaw
	if ResourceLoader.exists("res://greywood/bosque/%s.glb" % m):
		pieza(m, bis, 0.0, n).rotation = Vector3.ZERO
	else:
		var h: Node3D = (load("res://%s.glb" % m) as PackedScene).instantiate()
		n.add_child(h)
	var cu := AnimatableBody3D.new()
	cu.sync_to_physics = false
	cu.collision_layer = 1 | GwOido.CAPA
	n.add_child(cu)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(ancho, 2.0, 0.07)
	cs.shape = bx
	cs.position = Vector3(ancho * 0.5, 1.0, 0)
	cu.add_child(cs)
	var d := {"id": id, "n": n, "p": bis + Basis(Vector3.UP, yaw) * Vector3(ancho * 0.7, 1.0, 0), "abierta": false, "llave": llave, "yaw": yaw, "abre": 1.95, "col": cu}
	puertas.append(d)
	return d

func abre_puerta(d: Dictionary, si: bool, prisa := false) -> void:
	d["abierta"] = si
	var tw := create_tween()
	tw.tween_property(d["n"], "rotation:y", float(d["yaw"]) + (float(d["abre"]) if si else 0.0), 0.35 if prisa else 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	ZarekSonido.en(juego, "portazo" if prisa else ("puerta_crujido" if si else "puerta_cerrar"), d["p"], -4.0, 24.0, 0.85)

## Se ven solo los sitios donde se está (o de los que se sale).
func tick(delta: float) -> void:
	_t_ver -= delta
	if _t_ver > 0.0:
		return
	_t_ver = 0.25
	var p: Vector3 = juego.player.global_position
	for s in salas:
		var ver := false
		match s:
			"Túnel de Damian":
				ver = p.y < 0.6 and p.x > 7.0 and p.x < 33.0 and p.z < 0.5 and p.z > -15.0 and (p.y < -1.0 or p.distance_to(COB) < 7.0)
			"Fondo del pozo", "Galería del agua":
				ver = p.y < -4.0 and p.x < -2.0 and p.z > -32.0 or Vector2(p.x - POZO.x, p.z - POZO.z).length() < 3.0
			"Cueva":
				ver = p.z < -40.0 and p.x > -8.0 and p.x < 24.0 and (p.y < -0.5 or p.distance_to(BOCA) < 14.0)
			GwVecinos.N:
				ver = p.distance_to(GwVecinos.SITIO) < 20.0
			"Cabaña del bosque":
				ver = p.distance_to(CABANA) < 16.0
			"Cobertizo":
				ver = p.distance_to(COB) < 13.0 and p.y > -3.5
		(salas[s] as Node3D).visible = ver
