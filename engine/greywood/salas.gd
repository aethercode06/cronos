extends Node
class_name GwSalas
## Lo que está detrás de una pared no se dibuja (30 dic 2026). Medido con tests/gw_visto.tscn: en el vestíbulo el motor dibujaba 382 mallas y solo se
## veían 109; en la cocina, 379 y se veían 27. El recorte por oclusión del motor mira la caja de cada cosa en una imagen de cuarenta puntos de alto, y
## por cualquier rendija da por visible media casa.
## Aquí se sabe de verdad: desde los ojos se sigue la línea de vista de sala en sala por las puertas ABIERTAS, los arcos, los huecos de escalera y las
## ventanas (en planta, con ángulos). De cada sala sale un abanico por hueco, y solo se dibuja lo que toca alguno. Lo demás se quita en el servidor de
## dibujo, sin tocar `visible` ni las capas. Qué cae en cada abanico lo contesta el motor (`instances_cull_convex`) sobre un mundo aparte que no se
## dibuja y que solo tiene la caja de cada cosa: preguntarlo desde aquí una por una costaba más de lo que ahorraba.
## Lo que se va a ver enseguida (el paso siguiente, la puerta que se mira) se pone antes, poco a poco, para que no se note.
## GW_SIN=salas lo apaga; GW_VER_SALAS=1 dice qué salas se ven.
## La prueba: tests/gw_salas.tscn (cientos de sitios, con y sin esto: la imagen tiene que ser la misma).
const FUERA := 62                # el bit de lo de fuera
const TODO := ~0
const ALTO := 1 << 61            # se ve por encima de los tabiques del desván
const PEGADO := 0.45             # a menos de esto de un hueco se ve entera la sala de al lado
const CERRADA := 0.3             # y a menos de esto de una puerta cerrada (el ojo de la cerradura), también
const MARGEN := 0.25             # lo que se ensancha cada hueco
const PASO := 0.12               # cada cuánto se vuelve a mirar
const CRUZA := 14.0              # de una ventana a otra (por fuera) se ve hasta aquí
const TARDA := 800               # milisegundos sin verse antes de quitarlo
const TECHOS := {"-2": -4.4, "-1": 0.8, "0": 4.4, "1": 7.9, "2": 99.0}      # el suelo de la planta de encima
const DE_VEZ := 24               # cosas por fotograma de lo que no corre prisa
const NUNCA := ["Puertas", "Evan", "Damian", "Madre", "Luz", "Clima", "Niebla", "Paranormal", "Bichos", "Terror", "Entidad", "Muestrario", "Calidad", "Portada", "BosqueReal", "terreno", "veg"]

var juego: Node3D
var salas: Array = []            # [nombre, planta, polígono, y del suelo, y del techo, caja]
var pasos: Array = []            # cada paso: [sala a, sala b, A o Rect2, B, puerta (número o -1), normal, es ventana]
var _de: Array = []              # sala (o FUERA) → sus pasos
var _planos: Array = []          # sala → los seis planos de su caja
var _hojas: Array = []           # [pivote, eje x cerrada, puerta]
var _abierta := PackedByteArray()
var _nodo: Array = []            # las cosas
var _rid: Array[RID] = []
var _px: Array[RID] = []         # su caja, en el mundo aparte
var _ma := PackedInt64Array()    # en qué salas está
var _tr: Array[Transform3D] = []
var _aa: Array[AABB] = []
var _espera := PackedFloat32Array()      # > 0: se acaba de mover (o de poner): se ve siempre
var _oculta := PackedByteArray()
var _visto := PackedInt32Array() # cuándo se vio por última vez (ms)
var _afuera := PackedInt32Array()        # lo que está fuera, o asoma
var _desvan := PackedInt32Array()        # lo que se ve por encima de los tabiques del desván
var _mundo: RID
var _cubo: BoxMesh
var _mirado := 0                 # cuándo se miró por última vez desde los ojos (ms)
var _poner := PackedInt32Array()
var _i := 0
var _j := 0
var _pend: Array = []
var _ojo := Vector3(1e9, 0, 0)
var _antes_ojo := Vector3.ZERO
var _antes_ms := 0
var _gente: Array = []           # [nodo, se dibuja, estaba en la escena]
var n_ocultas := 0
var fija := false                # las pruebas la mueven a mano

static func activo() -> bool:
	return not "salas" in OS.get_environment("GW_SIN").split(",")

func construir(j: Node3D) -> void:
	juego = j
	name = "Salas"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 960
	_mundo = RenderingServer.scenario_create()
	_cubo = BoxMesh.new()
	for s in juego.datos["suelos"]:
		if s.get("ext", false) or s.get("lugar", false) or salas.size() >= 60:
			continue
		var po := PackedVector2Array()
		for q in s["p"]:
			po.append(Vector2(float(q[0]), float(q[1])))
		var ca := Rect2(po[0], Vector2.ZERO)
		for q in po:
			ca = ca.expand(q)
		var y := float(s["y"])
		salas.append([String(s["n"]), String(s["lv"]), po, y, TECHOS[String(s["lv"])], ca])
		var g := ca.grow(0.15)
		var pl: Array[Plane] = [Plane(Vector3.RIGHT, g.end.x), Plane(Vector3.LEFT, -g.position.x), Plane(Vector3.UP, minf(float(TECHOS[String(s["lv"])]), 16.0)), Plane(Vector3.DOWN, -y + 0.3), Plane(Vector3.BACK, g.end.y), Plane(Vector3.FORWARD, -g.position.y)]
		_planos.append(pl)
	for i in 64:
		_de.append([])
	_pasos()
	for h in juego.get_children():
		if not String(h.name) in NUNCA and h != juego.player and not h is CanvasLayer:
			if h is GeometryInstance3D:
				_mete(h, true)
			for g in h.find_children("*", "GeometryInstance3D", true, false):
				_mete(g, true)
	if juego.puertas:                        # la hoja de una puerta es de las dos salas que separa, esté como esté
		for x in pasos:
			if int(x[4]) >= 0:
				var d: Dictionary = juego.puertas.puertas[x[4]]
				var r := float(d["w"]) + 0.15
				var ab := AABB(Vector3(float(d["m"][0]) - r, float(d["y0"]), float(d["m"][1]) - r), Vector3(r * 2.0, float(d["alto"]) + 0.3, r * 2.0))
				for h in d["nodos"]:
					for g in (h["piv"] as Node3D).find_children("*", "GeometryInstance3D", true, false):
						_mete(g, true, (1 << int(x[0])) | (1 << int(x[1])), ab)
	_tapones()
	for q in [juego.get("damian"), juego.get("madre")]:
		if q is Node3D:
			_gente.append([q, true, true])
	get_tree().node_added.connect(_nuevo)
	RenderingServer.frame_pre_draw.connect(_mira)
	if juego.interior:
		for k in juego.interior.plantas:      # al volver a encender una planta el motor enciende todo lo suyo
			(juego.interior.plantas[k] as Node3D).visibility_changed.connect(_otra_vez)
	print("GREYWOOD salas: %d salas · %d pasos · %d cosas" % [salas.size(), pasos.size(), _nodo.size()])

## Entre la hoja de una puerta cerrada y su marco queda una ranura, y por ella se veía la sala de al lado (o, si no se dibuja, la noche). Una lámina
## oscura por el medio de la hoja, un poco más grande: solo asoma por las ranuras. Con la puerta abierta no está.
var _tapon := {}
func _tapones() -> void:
	if juego.puertas == null:
		return
	var ma := StandardMaterial3D.new()
	ma.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ma.albedo_color = Color(0.012, 0.01, 0.008)
	ma.cull_mode = BaseMaterial3D.CULL_DISABLED
	ma.disable_fog = true
	for x in pasos:
		var k := int(x[4])
		if k < 0 or _tapon.has(k):
			continue
		var d: Dictionary = juego.puertas.puertas[k]
		if String(d["k"]) == "secreta":
			continue
		var q := QuadMesh.new()
		q.size = Vector2(float(d["w"]) + 0.14, float(d["alto"]) + 0.07)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = ma
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 28.0
		mi.set_meta("sin_salas", true)
		mi.visible = false
		add_child(mi)
		var u := Vector3(float(d["u"][0]), 0, float(d["u"][1]))
		mi.global_transform = Transform3D(Basis(u, Vector3.UP, u.cross(Vector3.UP)), Vector3(float(d["m"][0]), float(d["y0"]) + q.size.y * 0.5, float(d["m"][1])))
		_tapon[k] = [mi, int(x[0]), int(x[1])]

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_nuevo):
		get_tree().node_added.disconnect(_nuevo)
	if RenderingServer.frame_pre_draw.is_connected(_mira):
		RenderingServer.frame_pre_draw.disconnect(_mira)
	for r in _px:
		if r.is_valid():
			RenderingServer.free_rid(r)
	_px.clear()
	if _mundo.is_valid():
		RenderingServer.free_rid(_mundo)
		_mundo = RID()

# ---------------------------------------------------------------- el plano
func sala_en(x: float, z: float, y: float) -> int:
	var p := Vector2(x, z)
	for i in salas.size():
		var s: Array = salas[i]
		if y >= float(s[3]) - 0.25 and y < float(s[4]) - 0.25 and (s[5] as Rect2).has_point(p) and Geometry2D.is_point_in_polygon(p, s[2]):
			return i
	return -1

func _por_nombre(n: String, lv: String) -> int:
	for i in salas.size():
		if salas[i][0] == n and salas[i][1] == lv:
			return i
	return FUERA

func _paso(a: int, b: int, p: Vector2, q: Vector2, puerta := -1, n := Vector2.ZERO, ventana := false) -> void:
	if a == b:
		return
	var u := (q - p).normalized() * MARGEN
	var x := [a, b, p - u, q + u, puerta, n, ventana]
	pasos.append(x)
	_de[a].append(x)
	_de[b].append(x)

func _pasos() -> void:
	var hechas := {}
	if juego.puertas:
		var k := 0
		for d in juego.puertas.puertas:
			var m := Vector2(float(d["m"][0]), float(d["m"][1]))
			var u := Vector2(float(d["u"][0]), float(d["u"][1])) * float(d["w"]) * 0.5
			var n := Vector2(float(d["n"][0]), float(d["n"][1]))
			var y := float(d["y0"]) + 1.0
			var a := sala_en(m.x - n.x * 0.5, m.y - n.y * 0.5, y)
			var b := sala_en(m.x + n.x * 0.5, m.y + n.y * 0.5, y)
			_paso(a if a >= 0 else FUERA, b if b >= 0 else FUERA, m - u, m + u, k, n)
			hechas["%s|%.1f|%.1f" % [d["lv"], m.x, m.y]] = true
			for h in d["nodos"]:             # (la estantería que gira no tapa del todo su hueco: esa sala se ve siempre)
				_hojas.append([null if String(d["k"]) == "secreta" else h["piv"], (h["base"] as Basis).x, k])
			_abierta.append(1)
			k += 1
	for p in juego.datos["puertas"]:      # los arcos, sin hoja
		var m := Vector2(float(p["a"][0]), float(p["a"][1]))
		if hechas.has("%s|%.1f|%.1f" % [p["lv"], m.x, m.y]):
			continue
		var y := float(p["y"]) + 1.0
		for n: Vector2 in [Vector2(1, 0), Vector2(0, 1)]:
			var a := sala_en(m.x - n.x * 0.5, m.y - n.y * 0.5, y)
			var b := sala_en(m.x + n.x * 0.5, m.y + n.y * 0.5, y)
			if a != b and (a >= 0 or b >= 0):
				var u := Vector2(-n.y, n.x) * float(p["w"]) * 0.5
				_paso(a if a >= 0 else FUERA, b if b >= 0 else FUERA, m - u, m + u, -1, n)
				break
	if FileAccess.file_exists("res://greywood/ventanas.json"):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://greywood/ventanas.json"))
		for w in (v if v is Array else v.get("ventanas", [])):
			var c := Vector2(float(w["c"][0]), float(w["c"][2]))
			var n := Vector2(float(w["n"][0]), float(w["n"][1]))      # hacia dentro
			var u := Vector2(-n.y, n.x) * (float(w["w"]) * 0.5 + 0.1)
			var a := sala_en(c.x + n.x * 0.5, c.y + n.y * 0.5, float(w["c"][1]))
			if a < 0:
				a = _por_nombre(String(w["sala"]), String(w["lv"]))
			_paso(a, FUERA, c - u, c + u, -1, -n, true)
	# las escaleras: por el hueco se ve la planta de arriba y la de abajo
	for s in juego.datos["suelos"]:
		for hu in s.get("hue", []):
			if (hu as Array).size() == 4 and not hu[0] is Array:
				_hueco(Rect2(minf(hu[0], hu[2]), minf(hu[1], hu[3]), absf(float(hu[2]) - float(hu[0])), absf(float(hu[3]) - float(hu[1]))), float(s["y"]) + 1.0, float(s["y"]) - 1.2)
	for r0 in juego.datos["rampas"]:
		var a := Vector2(float(r0["a"][0]), float(r0["a"][1]))
		var b := Vector2(float(r0["b"][0]), float(r0["b"][1]))
		_hueco(Rect2(a, Vector2.ZERO).expand(b).grow(float(r0["ancho"]) * 0.5), maxf(float(r0["yA"]), float(r0["yB"])) + 1.0, minf(float(r0["yA"]), float(r0["yB"])) + 1.0, a, b)

## Un hueco en el suelo: une todas las salas que toca arriba y abajo.
func _hueco(r: Rect2, y1: float, y0: float, a := Vector2.INF, b := Vector2.INF) -> void:
	var pts := [r.get_center(), r.position + Vector2(0.3, 0.3), r.end - Vector2(0.3, 0.3), Vector2(r.position.x + 0.3, r.end.y - 0.3), Vector2(r.end.x - 0.3, r.position.y + 0.3)]
	if a != Vector2.INF:
		pts.append_array([a, b])
	var arriba := {}
	var abajo := {}
	for p: Vector2 in pts:
		var i := sala_en(p.x, p.y, y1)
		var j := sala_en(p.x, p.y, y0)
		if i >= 0:
			arriba[i] = true
		if j >= 0:
			abajo[j] = true
	for i in arriba:
		for j in abajo:
			if i == j:
				continue
			var x := [j, i, r.grow(0.3), Vector2.ZERO, -1, Vector2.ZERO, false]
			pasos.append(x)
			_de[i].append(x)
			_de[j].append(x)

# ---------------------------------------------------------------- qué salas se ven, y por qué abanicos
## Qué puertas están abiertas (más de dos grados). Dice si ha cambiado algo.
func _mira_puertas() -> bool:
	var ab := PackedByteArray()
	ab.resize(_abierta.size())
	for h in _hojas:
		if ab[h[2]]:
			continue
		var piv: Variant = h[0]
		if not is_instance_valid(piv) or (h[1] as Vector3).dot((piv as Node3D).basis.x) < 0.9994 or not (piv as Node3D).is_visible_in_tree():
			ab[h[2]] = 1
	if ab == _abierta:
		return false
	_abierta = ab
	_pon_tapones()
	return true

## Desde un punto: sala → sus abanicos [(medio, mitad)…]; mitad = PI es la sala entera. `ademas` = una puerta que se da por abierta.
func abanicos(ojo: Vector3, ademas := -1) -> Dictionary:
	var v := {}
	var i := sala_en(ojo.x, ojo.z, ojo.y - 0.05)
	if i < 0:
		if ojo.y < -0.4:                     # en un túnel, que no está en el plano: lo de fuera y las salas que tenga cerca
			v[FUERA] = [Vector2(0, PI)]
			for k in salas.size():
				var s: Array = salas[k]
				var r: Rect2 = s[5]
				var d := Vector3(maxf(maxf(r.position.x - ojo.x, ojo.x - r.end.x), 0.0), maxf(maxf(float(s[3]) - ojo.y, ojo.y - minf(float(s[4]), 12.0)), 0.0), maxf(maxf(r.position.y - ojo.z, ojo.z - r.end.y), 0.0))
				if d.length() < 9.0:
					v[k] = [Vector2(0, PI)]
			return v
		i = FUERA
	_abre(i, Vector2(ojo.x, ojo.z), false, 0.0, PI, v, 0, null, ademas)
	return v

func desde(ojo: Vector3) -> int:
	var r := 0
	for k in abanicos(ojo):
		r |= 1 << int(k)
	return r

## Entra en la sala `s` con lo que se ve entre los ángulos medio ± mitad.
func _abre(s: int, e: Vector2, abanico: bool, medio: float, mitad: float, v: Dictionary, prof: int, viene: Variant, ademas: int) -> void:
	if v.has(s):
		for q: Vector2 in v[s]:                  # por aquí ya se había mirado lo mismo o más
			if q.y >= PI or (abanico and absf(wrapf(medio - q.x, -PI, PI)) + mitad <= q.y + 0.001):
				return
		(v[s] as Array).append(Vector2(medio, mitad if abanico else PI))
	else:
		v[s] = [Vector2(medio, mitad if abanico else PI)]
	if prof > 9:
		return
	for x in _de[s]:
		if is_same(x, viene):
			continue
		var d: int = x[4]
		var ab := abanico
		var m2 := medio
		var h2 := mitad
		if x[2] is Rect2:                        # un hueco de escalera
			var r: Rect2 = x[2]
			if not r.has_point(e):
				var c := (r.get_center() - e).angle()
				var h := 0.0
				for q: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y)]:
					h = maxf(h, absf(wrapf((q - e).angle() - c, -PI, PI)))
				var k := _corta(abanico, medio, mitad, c, h)
				if k.is_empty():
					continue
				ab = true
				m2 = k[0]
				h2 = k[1]
		else:
			var a: Vector2 = x[2]
			var b: Vector2 = x[3]
			var lejos := e.distance_to(Geometry2D.get_closest_point_to_segment(e, a, b))
			if d >= 0 and d != ademas and _abierta[d] == 0 and lejos > CERRADA:
				continue
			if s == FUERA:
				if x[6] and (e - (a + b) * 0.5).dot(x[5]) < -0.1:      # desde fuera, las ventanas que miran para acá
					continue
				if prof > 0 and lejos > CRUZA or lejos > 45.0:
					continue
			if lejos > PEGADO:
				var aa := (a - e).angle()
				var g := wrapf((b - e).angle() - aa, -PI, PI) * 0.5
				var k := _corta(abanico, medio, mitad, aa + g, absf(g))
				if k.is_empty():
					continue
				ab = true
				m2 = k[0]
				h2 = k[1]
		var otra: int = x[1] if x[0] == s else x[0]
		if s == FUERA and prof > 0:              # de dentro afuera y otra vez adentro por otra ventana: esa sala y nada más
			if not v.has(otra):
				v[otra] = []
			(v[otra] as Array).append(Vector2(m2, h2 if ab else PI))
			continue
		_abre(otra, e, ab, m2, h2, v, prof + 1, x, ademas)

## Lo que queda de un abanico al mirar por un hueco: [medio, mitad] o [].
static func _corta(abanico: bool, m: float, h: float, c: float, hc: float) -> Array:
	if not abanico:
		return [c, hc]
	var d := wrapf(c - m, -PI, PI)
	var a := maxf(-h, d - hc)
	var b := minf(h, d + hc)
	if a > b:
		return []
	return [m + (a + b) * 0.5, (b - a) * 0.5]

## Los que se pisan, en uno.
static func _junta(l: Array) -> Array:
	if l.size() < 2:
		return l
	var t := []
	for q: Vector2 in l:
		if q.y >= PI * 0.5:
			return [Vector2(0, PI)]
		var a := wrapf(q.x - q.y, -PI, PI)
		t.append([a, a + q.y * 2.0])
	t.sort_custom(func(m, n): return m[0] < n[0])
	var r := [t[0]]
	for i in range(1, t.size()):
		if t[i][0] <= r[-1][1] + 0.05:
			r[-1][1] = maxf(r[-1][1], t[i][1])
		else:
			r.append(t[i])
	if r.size() > 1 and r[-1][1] - TAU >= r[0][0] - 0.05:      # (el último da la vuelta y pisa al primero)
		r[0][0] = r[-1][0] - TAU
		r[0][1] = maxf(r[0][1], r[-1][1] - TAU)
		r.pop_back()
	return r.map(func(q): return Vector2((float(q[0]) + float(q[1])) * 0.5, minf((float(q[1]) - float(q[0])) * 0.5, PI)))

func nombres(v: int) -> String:
	if v == TODO:
		return "todo"
	var l := PackedStringArray()
	for i in salas.size():
		if v & (1 << i):
			l.append("%s:%s" % [salas[i][1], salas[i][0]])
	if v & (1 << FUERA):
		l.append("fuera")
	return ", ".join(l)

# ---------------------------------------------------------------- las cosas
func _nuevo(n: Node) -> void:
	if n is GeometryInstance3D:
		_pend.append(n)

func _mete(g: GeometryInstance3D, quieto: bool, fijo := 0, caja := AABB()) -> void:
	if g is GPUParticles3D or g is CPUParticles3D or g is Label3D or not g.is_inside_tree() or g.has_meta("sin_salas") or g.get_world_3d() != juego.get_world_3d():
		return
	if g is MeshInstance3D and (g as MeshInstance3D).skin != null or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return
	if g.has_meta("salas") and fijo == 0:     # una pared, un suelo o un techo: de la sala a la que mira
		if int(g.get_meta("salas")) == 0:
			return
		fijo = int(g.get_meta("salas"))
		caja = g.global_transform * g.get_aabb()
	var k := _nodo.size()
	_nodo.append(g)
	_rid.append(g.get_instance())
	_px.append(RID())
	_ma.append(TODO)
	_tr.append(g.global_transform)
	_aa.append(g.get_aabb())
	_espera.append(-1.0 if fijo else (0.0 if quieto else 1.5))
	_oculta.append(0)
	_visto.append(0)
	if fijo:
		_situa(k, fijo, caja)
	elif quieto:
		var a: AABB = g.global_transform * g.get_aabb()
		_situa(k, mascara(a), a)
	var p := g.get_parent()                  # lo que tiene física avisa al despertarse (una patada de Damian): no se espera a la vuelta
	while p and p != juego:
		if p is RigidBody3D:
			if not _cuerpos.has(p):
				_cuerpos[p] = PackedInt32Array()
				(p as RigidBody3D).sleeping_state_changed.connect(_despierta.bind(p))
			var l: PackedInt32Array = _cuerpos[p]
			l.append(k)
			_cuerpos[p] = l
			break
		p = p.get_parent()

## Ya se sabe en qué salas está: su caja, al mundo aparte.
func _situa(k: int, ma: int, a: AABB) -> void:
	_ma[k] = ma
	_visto[k] = Time.get_ticks_msec()
	if ma == TODO:
		return
	if ma & (1 << FUERA):
		_afuera.append(k)
	if ma & ALTO:
		_desvan.append(k)
	if not _px[k].is_valid():
		_px[k] = RenderingServer.instance_create2(_cubo.get_rid(), _mundo)
		RenderingServer.instance_attach_object_instance_id(_px[k], k + 1)
	RenderingServer.instance_set_transform(_px[k], Transform3D(Basis.from_scale(a.size.max(Vector3(0.02, 0.02, 0.02))), a.get_center()))

## Se mueve, o no se sabe dónde está: se ve siempre.
func _suelta(k: int) -> void:
	if _ma[k] != TODO:
		if _ma[k] & (1 << FUERA):
			var i := _afuera.find(k)
			if i >= 0:
				_afuera.remove_at(i)
		if _ma[k] & ALTO:
			var i := _desvan.find(k)
			if i >= 0:
				_desvan.remove_at(i)
		_ma[k] = TODO
	_espera[k] = 1.5
	if _oculta[k]:
		_enseña(k)

var _cuerpos := {}
func _despierta(p: RigidBody3D) -> void:
	for k in _cuerpos.get(p, PackedInt32Array()):
		_suelta(k)

## En qué salas está una caja (las líneas del plano van por el medio de los muros).
func mascara(a: AABB) -> int:
	if a.size.length() < 0.0001:
		return TODO
	var r := Rect2(a.position.x, a.position.z, a.size.x, a.size.z).grow(0.05)
	var re := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var y0 := a.position.y
	var y1 := a.end.y
	var ma := 0
	var dentro := false
	for i in salas.size():
		var s: Array = salas[i]
		# lo que está en el suelo es de su sala y no de la de debajo; lo que cuelga del techo, tampoco es de la de encima
		if y0 > float(s[4]) - 0.12 or y1 < float(s[3]) - 0.05 or not (s[5] as Rect2).intersects(r):
			continue
		var po: PackedVector2Array = s[2]
		var en := 0
		for q in re:
			en += int(Geometry2D.is_point_in_polygon(q, po))
		if en == 4:
			dentro = true
		if en > 0 or not Geometry2D.intersect_polygons(re, po).is_empty():
			ma |= 1 << i
	if not dentro:
		if y1 < 0.8:                         # bajo tierra, lo que no cabe en una sala es de los túneles, que no están en el plano
			return TODO
		ma |= 1 << FUERA                     # asoma fuera (o entre dos salas: con el bit de fuera de más no pasa nada)
	if y1 > 10.75:                           # en el desván los tabiques no llegan al tejado: lo que está por encima se ve desde cualquier sala
		ma |= ALTO
	return ma if ma != 0 else TODO

func _process(delta: float) -> void:
	for k in mini(_pend.size(), 30):
		var g: Variant = _pend.pop_back()
		if is_instance_valid(g) and (g as Node).is_inside_tree() and juego.is_ancestor_of(g):
			var a: Node = g
			while a.get_parent() != juego:
				a = a.get_parent()
			if not String(a.name) in NUNCA and a != juego.player and not a is CanvasLayer:
				_mete(g, false)
	_repasa(delta)
	# lo que no corre prisa, poco a poco
	var n := DE_VEZ
	while n > 0 and not _poner.is_empty():
		var k := _poner[-1]
		_poner.resize(_poner.size() - 1)
		if _oculta[k]:
			_enseña(k)
			n -= 1

## Justo antes de dibujar, con la cámara ya en su sitio.
func _mira() -> void:
	if fija or _nodo.is_empty():
		return
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	if cam == null:
		return
	var ojo := cam.global_position
	var ms := Time.get_ticks_msec()
	if _mira_puertas() or ojo.distance_squared_to(_ojo) > PASO * PASO:
		if ojo.distance_squared_to(_ojo) > 4.0:
			_antes_ojo = ojo
		_ojo = ojo
		_ve(ojo, true)
	elif ms - _antes_ms > 120:
		# lo que se va a ver: donde estará dentro de un momento, y detrás de la puerta que mira
		var va := (ojo - _antes_ojo) / maxf(0.001, (ms - _antes_ms) / 1000.0)
		_antes_ojo = ojo
		_antes_ms = ms
		if va.length() > 0.3 and va.length() < 12.0:
			_ve(ojo + va * 0.45, false)
		elif juego.puertas:
			var o: Dictionary = juego.puertas.buscar(cam)
			if not o.is_empty() and not o["d"]["abierta"]:
				_ve(ojo, false, juego.puertas.puertas.find(o["d"]))
	_mira_gente(ojo)

## Apunta lo que se ve desde un punto. `ya`: lo que falte se pone en este fotograma; si no, a la cola.
func _ve(ojo: Vector3, ya: bool, ademas := -1) -> void:
	var v := abanicos(ojo, ademas)
	var ms := Time.get_ticks_msec()
	if ya:
		_mirado = ms
		_salas_ya = v
		_pon_tapones()
		if OS.get_environment("GW_VER_SALAS") != "":
			print("SALAS %s → %s" % [ojo, nombres(desde(ojo))])
	for s: int in v:
		if s != FUERA and salas[s][1] == "2":
			_estos(_desvan, ms, ya)
			break
	for s: int in v:
		var bit := 1 << s
		for q: Vector2 in _junta(v[s]):
			if s == FUERA and q.y >= PI * 0.5:
				_estos(_afuera, ms, ya)
				continue
			var pl: Array[Plane] = []
			if s != FUERA:
				pl.assign(_planos[s])
			else:
				pl.assign([Plane(Vector3.UP, 30.0), Plane(Vector3.DOWN, 12.0), Plane(Vector3.RIGHT, 160.0), Plane(Vector3.LEFT, 160.0), Plane(Vector3.BACK, 160.0), Plane(Vector3.FORWARD, 160.0)])
			if q.y < PI * 0.5 - 0.02:
				var a := q.x - q.y
				var b := q.x + q.y
				pl.append(Plane(Vector3(sin(a), 0, -cos(a)), ojo))
				pl.append(Plane(Vector3(-sin(b), 0, cos(b)), ojo))
				pl.append(Plane(Vector3(-cos(q.x), 0, -sin(q.x)), ojo))
			for id in RenderingServer.instances_cull_convex(pl, _mundo):
				var k := id - 1
				if _ma[k] & bit:
					_visto[k] = ms
					if _oculta[k]:
						if ya:
							_enseña(k)
						else:
							_poner.append(k)

func _estos(l: PackedInt32Array, ms: int, ya: bool) -> void:
	for k in l:
		_visto[k] = ms
		if _oculta[k]:
			if ya:
				_enseña(k)
			else:
				_poner.append(k)

var _salas_ya := {}

func _pon_tapones() -> void:
	for k in _tapon:
		var t: Array = _tapon[k]
		(t[0] as Node3D).visible = _abierta[k] == 0 and (_salas_ya.is_empty() or _salas_ya.has(t[1]) or _salas_ya.has(t[2]))

## Damian y la madre: sin nadie que los vea no se dibujan (ni la gráfica les mueve la piel). Con medio metro de más, y nunca de cerca.
func _mira_gente(ojo: Vector3) -> void:
	for x in _gente:
		var n: Variant = x[0]
		if not is_instance_valid(n):
			continue
		var g := n as Node3D
		var en := g.is_visible_in_tree()
		if not en:
			x[2] = false
			continue
		var si := _alguien(g.global_position, ojo)
		if si != x[1] or not x[2]:
			x[1] = si
			for m in g.find_children("*", "GeometryInstance3D", true, false):
				if (m as Node3D).is_visible_in_tree() or not si:
					RenderingServer.instance_set_visible((m as GeometryInstance3D).get_instance(), si)
		x[2] = true
	# el farol de Damian, que no tiene sombras: solo cuando da a algo que se ve (a través de los techos y las paredes lo pagaba cada punto de la sala)
	var fa: Variant = juego.damian.get("farol") if juego.get("damian") else null
	if fa is Light3D and is_instance_valid(fa):
		if not (fa as Light3D).is_visible_in_tree():
			_farol = -1
		else:
			var da := int(ilumina((fa as Light3D).global_position, (fa as OmniLight3D).omni_range))
			if da != _farol:
				_farol = da
				RenderingServer.instance_set_visible((fa as Light3D).get_instance(), da == 1)

var _farol := -1                 # si se enciende: 1, 0 o -1 (por mirar)

## ¿Da una luz sin sombras que está en p, con alcance r, a alguna de las salas que se ven? Cuentan su planta y los huecos de escalera.
func ilumina(p: Vector3, r: float) -> bool:
	if _salas_ya.is_empty():
		return true
	var q := Vector2(p.x, p.z)
	for s: int in _salas_ya:
		if s == FUERA:
			if sala_en(p.x, p.z, p.y) < 0:
				return true
			continue
		var sa: Array = salas[s]
		if p.y > float(sa[3]) - 0.3 and p.y < float(sa[4]) + 0.3 and _a_menos(q, sa[5], r):
			return true
	for x in pasos:
		if x[2] is Rect2 and (_salas_ya.has(x[0]) or _salas_ya.has(x[1])) and _a_menos(q, x[2], r):
			if absf(p.y - maxf(float(salas[x[0]][3]), float(salas[x[1]][3]))) < r:
				return true
	return false

static func _a_menos(q: Vector2, c: Rect2, r: float) -> bool:
	return q.distance_squared_to(q.clamp(c.position, c.end)) < r * r

## ¿Se dibuja Damian, o la madre?
func se_ve(n: Node3D) -> bool:
	for x in _gente:
		if x[0] == n:
			return x[1]
	return true

func _alguien(p: Vector3, ojo: Vector3) -> bool:
	var d := Vector2(p.x - ojo.x, p.z - ojo.z)
	if d.length() < 3.5 or _salas_ya.is_empty():
		return true
	var ang := d.angle()
	var h := asin(minf(1.0, 1.6 / d.length()))
	for y: float in [p.y + 0.3, p.y + 1.7]:
		var s := sala_en(p.x, p.z, y)
		if s < 0:
			return true
		if _salas_ya.has(s):
			for q: Vector2 in _salas_ya[s]:
				if q.y >= PI * 0.5 or absf(wrapf(ang - q.x, -PI, PI)) < q.y + h:
					return true
	for x in pasos:                          # en una puerta es de las dos salas
		if not x[2] is Rect2 and not x[6] and absf(float(salas[x[0] if x[0] != FUERA else x[1]][3]) - p.y) < 1.5 and Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), x[2], x[3]).distance_to(Vector2(p.x, p.z)) < 1.1:
			if _salas_ya.has(x[0]) or _salas_ya.has(x[1]):
				return true
	return false

func _enseña(k: int) -> void:
	_oculta[k] = 0
	n_ocultas -= 1
	var g: Variant = _nodo[k]
	if is_instance_valid(g) and (g as Node3D).is_visible_in_tree():
		RenderingServer.instance_set_visible(_rid[k], true)

func _quita(k: int) -> void:
	if not is_instance_valid(_nodo[k]):
		return
	_oculta[k] = 1
	n_ocultas += 1
	RenderingServer.instance_set_visible(_rid[k], false)

## Alguien ha encendido una planta entera: lo quitado se vuelve a quitar.
func _otra_vez() -> void:
	for k in _nodo.size():
		if _oculta[k] and is_instance_valid(_nodo[k]):
			RenderingServer.instance_set_visible(_rid[k], false)

## De vuelta en vuelta: se quita lo que hace rato que no se ve; lo que se ha movido se ve siempre hasta que se para y se sabe en qué sala está; y lo
## que alguien ha vuelto a encender se quita otra vez.
func _repasa(delta: float) -> void:
	var n := _nodo.size()
	if n == 0 or fija:
		return
	var ms := Time.get_ticks_msec()
	var q := 0
	for j in mini(n, 70):
		_j = (_j + 1) % n
		if not _oculta[_j] and _visto[_j] < _mirado and ms - _visto[_j] > TARDA and _ma[_j] != TODO:
			_quita(_j)
			q += 1
			if q >= DE_VEZ:
				break
	for j in mini(n, 24):
		_i = (_i + 1) % n
		var g: Variant = _nodo[_i]
		if not is_instance_valid(g) or not (g as Node).is_inside_tree():
			if _px[_i].is_valid():
				RenderingServer.free_rid(_px[_i])
				_px[_i] = RID()
			continue
		var t := (g as Node3D).global_transform
		if _espera[_i] < 0.0:
			if _oculta[_i]:
				RenderingServer.instance_set_visible(_rid[_i], false)
		elif not t.is_equal_approx(_tr[_i]) or (g as GeometryInstance3D).get_aabb() != _aa[_i]:      # se ha movido, o le han cambiado la malla
			_tr[_i] = t
			_aa[_i] = (g as GeometryInstance3D).get_aabb()
			_suelta(_i)
		elif _espera[_i] > 0.0:
			_espera[_i] -= delta * n / 24.0
			if _espera[_i] <= 0.0:
				_espera[_i] = 0.0
				var a: AABB = t * (g as GeometryInstance3D).get_aabb()
				_situa(_i, mascara(a), a)
		elif _oculta[_i]:
			RenderingServer.instance_set_visible(_rid[_i], false)

## Todo a la vista, al momento (fotos con otra cámara, pruebas).
func todo() -> void:
	for k in _nodo.size():
		if _oculta[k]:
			_enseña(k)
	_poner.clear()
	_ojo = Vector3(1e9, 0, 0)
	_salas_ya = {}
	_mira_puertas()
	_pon_tapones()

## Solo lo que se ve desde un punto, al momento.
func solo(ojo: Vector3) -> int:
	_mira_puertas()
	OS.delay_msec(2)
	_ve(ojo, true)
	for k in _nodo.size():
		if not _oculta[k] and _ma[k] != TODO and _visto[k] < _mirado:
			_quita(k)
	return desde(ojo)
