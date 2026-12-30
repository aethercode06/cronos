extends Node
class_name GwSalas
## Lo que está detrás de una pared no se dibuja (30 dic 2026). Medido con tests/gw_visto.tscn: en el vestíbulo el motor dibujaba 382 mallas y solo se
## veían 109; en la cocina, 341 y se veían 27. El recorte por oclusión del motor mira la caja de cada cosa en una imagen de cuarenta puntos de alto, y
## por cualquier rendija da por visible media casa.
## Aquí se sabe de verdad: desde los ojos se sigue la línea de vista de sala en sala por las puertas ABIERTAS, los arcos, los huecos de escalera y las
## ventanas (en planta, con ángulos), y lo de las salas que no se ven se quita en el servidor de dibujo, sin tocar `visible` ni las capas.
## Lo que se va a ver enseguida (el paso siguiente, la puerta que se mira) se pone antes, poco a poco, para que no se note.
## Si no se sabe dónde están los ojos (un túnel), no se quita nada. GW_SIN=salas lo apaga; GW_VER_SALAS=1 dice qué salas se ven.
## La prueba: tests/gw_salas.tscn (cientos de sitios, con y sin esto: la imagen tiene que ser la misma).
const FUERA := 62                # el bit de lo de fuera
const TODO := ~0
const PEGADO := 0.45             # a menos de esto de un hueco se ve entera la sala de al lado
const CERRADA := 0.3             # y a menos de esto de una puerta cerrada (el ojo de la cerradura), también
const MARGEN := 0.25             # lo que se ensancha cada hueco
const CRUZA := 14.0              # de una ventana a otra (por fuera) se ve hasta aquí
const TARDA := 0.8               # segundos sin verse antes de quitar una sala
const DE_VEZ := 24               # cosas por fotograma de lo que no corre prisa
const NUNCA := ["Puertas", "Evan", "Damian", "Madre", "Luz", "Clima", "Niebla", "Paranormal", "Bichos", "Terror", "Entidad", "Muestrario", "Calidad", "Portada", "BosqueReal", "terreno", "veg"]

var juego: Node3D
var salas: Array = []            # [nombre, planta, polígono, y del suelo, y del techo, caja]
var pasos: Array = []            # cada paso: [sala a, sala b, A o Rect2, B, puerta (número o -1), normal, es ventana]
var _de: Array = []              # sala (o FUERA) → sus pasos
var _hojas: Array = []           # [pivote, eje x cerrada, puerta]
var _abierta := PackedByteArray()
var _nodo: Array = []            # las cosas
var _rid: Array[RID] = []
var _ma := PackedInt64Array()
var _tr: Array[Transform3D] = []
var _espera := PackedFloat32Array()      # > 0: se acaba de mover (o de poner): se ve siempre
var _oculta := PackedByteArray()
var _por_sala: Array = []        # bit → las cosas que tiene
var vistas := TODO               # lo que se ve ahora
var puestas := TODO              # lo que está puesto (lo visto, lo que se va a ver y lo visto hace nada)
var _visto := PackedFloat32Array()
var _poner := PackedInt32Array()
var _quitar := PackedInt32Array()
var _i := 0
var _pend: Array = []
var _ojo := Vector3(1e9, 0, 0)
var _ojo_d := Vector3.ZERO
var _t := 0.0
var _t_antes := 0.0
var _antes := 0                  # lo que se va a ver
var _mueve := false
var n_ocultas := 0
var fija := false                # las pruebas la mueven a mano

static func activo() -> bool:
	return not "salas" in OS.get_environment("GW_SIN").split(",")

func construir(j: Node3D) -> void:
	juego = j
	name = "Salas"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 960
	for s in juego.datos["suelos"]:
		if s.get("ext", false) or s.get("lugar", false) or salas.size() >= FUERA:
			continue
		var po := PackedVector2Array()
		for q in s["p"]:
			po.append(Vector2(float(q[0]), float(q[1])))
		var ca := Rect2(po[0], Vector2.ZERO)
		for q in po:
			ca = ca.expand(q)
		var y := float(s["y"])
		salas.append([String(s["n"]), String(s["lv"]), po, y, y + 3.6, ca])
	for i in 64:
		_de.append([])
		_por_sala.append(PackedInt32Array())
	_visto.resize(64)
	_visto.fill(-9.0)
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
				var ma := (1 << int(x[0])) | (1 << int(x[1]))
				for h in juego.puertas.puertas[x[4]]["nodos"]:
					for g in (h["piv"] as Node3D).find_children("*", "GeometryInstance3D", true, false):
						_mete(g, true, ma)
	get_tree().node_added.connect(_nuevo)
	RenderingServer.frame_pre_draw.connect(_mira)
	if juego.interior:
		for k in juego.interior.plantas:      # al volver a encender una planta el motor enciende todo lo suyo
			(juego.interior.plantas[k] as Node3D).visibility_changed.connect(_otra_vez)
	print("GREYWOOD salas: %d salas · %d pasos · %d cosas" % [salas.size(), pasos.size(), _nodo.size()])

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_nuevo):
		get_tree().node_added.disconnect(_nuevo)
	if RenderingServer.frame_pre_draw.is_connected(_mira):
		RenderingServer.frame_pre_draw.disconnect(_mira)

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

# ---------------------------------------------------------------- qué se ve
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
	return true

## Desde un punto: los bits de las salas que se ven (y el FUERA). `ademas` = una puerta que se da por abierta.
func desde(ojo: Vector3, ademas := -1) -> int:
	var i := sala_en(ojo.x, ojo.z, ojo.y - 0.05)
	if i < 0:
		if ojo.y < -0.4 or ojo.y > 14.0:
			return TODO
		i = FUERA
	var v := {}
	_abre(i, Vector2(ojo.x, ojo.z), false, 0.0, PI, v, 0, null, ademas)
	var r := 0
	for k in v:
		r |= 1 << int(k)
	return r

## Entra en la sala `s` con lo que se ve entre los ángulos medio ± mitad.
func _abre(s: int, e: Vector2, abanico: bool, medio: float, mitad: float, v: Dictionary, prof: int, viene: Variant, ademas: int) -> void:
	if v.has(s):
		for q: Vector2 in v[s]:                  # por aquí ya se había mirado lo mismo o más
			if q.y >= PI or (abanico and absf(wrapf(medio - q.x, -PI, PI)) + mitad <= q.y + 0.001):
				return
		(v[s] as Array).append(Vector2(medio, mitad))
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
				v[otra] = [Vector2(0, 0)]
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

func _mete(g: GeometryInstance3D, quieto: bool, fijo := 0) -> void:
	if g is GPUParticles3D or g is CPUParticles3D or g is Label3D or not g.is_inside_tree() or g.has_meta("sin_salas") or g.get_world_3d() != juego.get_world_3d():
		return
	if g is MeshInstance3D and (g as MeshInstance3D).skin != null:
		return
	var k := _nodo.size()
	var ma := fijo if fijo else (mascara(g) if quieto else TODO)
	_nodo.append(g)
	_rid.append(g.get_instance())
	_ma.append(ma)
	_tr.append(g.global_transform)
	_espera.append(-1.0 if fijo else (0.0 if quieto else 1.5))
	_oculta.append(0)
	_apunta(k, ma)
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

var _cuerpos := {}
func _despierta(p: RigidBody3D) -> void:
	for k in _cuerpos.get(p, PackedInt32Array()):
		if _ma[k] != TODO:
			_borra(k, _ma[k])
			_ma[k] = TODO
		_espera[k] = 1.5
		if _oculta[k]:
			_enseña(k)

func _apunta(k: int, ma: int) -> void:
	if ma == TODO:
		return
	for b in FUERA + 1:
		if ma & (1 << b):
			var l: PackedInt32Array = _por_sala[b]
			l.append(k)
			_por_sala[b] = l

func _borra(k: int, ma: int) -> void:
	if ma == TODO:
		return
	for b in FUERA + 1:
		if ma & (1 << b):
			var l: PackedInt32Array = _por_sala[b]
			var i := l.find(k)
			if i >= 0:
				l.remove_at(i)
				_por_sala[b] = l

## En qué salas está una cosa (las líneas del plano van por el medio de los muros).
func mascara(g: GeometryInstance3D) -> int:
	var a: AABB = g.global_transform * g.get_aabb()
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
		if y1 < float(s[3]) - 0.45 or y0 > float(s[4]) + 0.35 or not (s[5] as Rect2).intersects(r):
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
	if y1 > 10.75 and y0 > 7.0:              # en el desván los tabiques no llegan al tejado: lo que cuelga de arriba se ve por encima
		for i in salas.size():
			if salas[i][1] == "2":
				ma |= 1 << i
	return ma if ma != 0 else TODO

func _process(delta: float) -> void:
	_t += delta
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
		if _oculta[k] and (_ma[k] == TODO or _ma[k] & puestas):
			_enseña(k)
			n -= 1
	while n > 0 and not _quitar.is_empty():
		var k := _quitar[-1]
		_quitar.resize(_quitar.size() - 1)
		if not _oculta[k] and _ma[k] != TODO and not (_ma[k] & puestas):
			_quita(k)
			n -= 1

## Justo antes de dibujar, con la cámara ya en su sitio.
func _mira() -> void:
	if fija:
		return
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	if cam == null:
		return
	var ojo := cam.global_position
	var puertas := _mira_puertas()
	var d2 := ojo.distance_squared_to(_ojo)
	if d2 > 0.0144 or puertas:
		if d2 > 1.0:
			_ojo_d = Vector3.ZERO
		_ojo = ojo
		vistas = desde(ojo)
		if OS.get_environment("GW_VER_SALAS") != "":
			print("SALAS %s → %s" % [ojo, nombres(vistas)])
	# lo que se va a ver: donde estará dentro de un momento, y detrás de la puerta que mira
	if _t - _t_antes > 0.12:
		var dt := _t - _t_antes
		_t_antes = _t
		var va := (ojo - _ojo_antes) / dt
		_ojo_antes = ojo
		if va.length() > 12.0:
			va = Vector3.ZERO
		_antes = 0
		if va.length() > 0.3:
			_antes = desde(ojo + va * 0.45)
		if juego.puertas:
			var o: Dictionary = juego.puertas.buscar(cam)
			if not o.is_empty() and not o["d"]["abierta"]:
				_antes |= desde(ojo, juego.puertas.puertas.find(o["d"]))
	_pone()

var _ojo_antes := Vector3.ZERO

func _pone() -> void:
	var quiero := TODO
	if vistas != TODO and _antes != TODO:
		quiero = vistas | _antes
		for b in FUERA + 1:
			if quiero & (1 << b):
				_visto[b] = _t
			elif puestas & (1 << b) and _t - _visto[b] < TARDA:
				quiero |= 1 << b
	if quiero == puestas:
		# ya estaba pedido, pero lo que se ve ahora mismo no puede esperar a la cola
		if not _poner.is_empty():
			_ya()
		return
	var antes := puestas
	puestas = quiero
	if quiero == TODO:
		for k in _nodo.size():
			if _oculta[k]:
				_enseña(k)
		_poner.clear()
		_quitar.clear()
		return
	var vistos := {}
	for b in FUERA + 1:
		var q := 1 << b
		if (quiero & q) != (antes & q):
			for k in _por_sala[b]:
				if vistos.has(k):
					continue
				vistos[k] = true
				var si: bool = (_ma[k] & quiero) != 0
				if si and _oculta[k]:
					if _ma[k] & vistas:
						_enseña(k)
					else:
						_poner.append(k)
				elif not si and not _oculta[k]:
					_quitar.append(k)
	if not _poner.is_empty():
		_ya()

## De lo que estaba en la cola, lo que ya se ve.
func _ya() -> void:
	var l := PackedInt32Array()
	for k in _poner:
		if _oculta[k]:
			if _ma[k] == TODO or _ma[k] & vistas:
				_enseña(k)
			else:
				l.append(k)
	_poner = l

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

## De vuelta en vuelta: lo que se ha movido se ve siempre hasta que se para y se sabe en qué sala está. Y lo que alguien ha vuelto a encender se quita.
func _repasa(delta: float) -> void:
	var n := _nodo.size()
	if n == 0:
		return
	for j in mini(n, 26):
		_i = (_i + 1) % n
		var g: Variant = _nodo[_i]
		if not is_instance_valid(g) or not (g as Node).is_inside_tree():
			continue
		var t := (g as Node3D).global_transform
		if _espera[_i] < 0.0:
			if _oculta[_i]:
				RenderingServer.instance_set_visible(_rid[_i], false)
		elif not t.is_equal_approx(_tr[_i]):
			_tr[_i] = t
			_espera[_i] = 1.5
			if _ma[_i] != TODO:
				_borra(_i, _ma[_i])
				_ma[_i] = TODO
			if _oculta[_i]:
				_enseña(_i)
		elif _espera[_i] > 0.0:
			_espera[_i] -= delta * n / 26.0
			if _espera[_i] <= 0.0:
				_ma[_i] = mascara(g)
				_apunta(_i, _ma[_i])
				if puestas != TODO and _ma[_i] != TODO and not (_ma[_i] & puestas):
					_quitar.append(_i)
		elif _oculta[_i]:
			RenderingServer.instance_set_visible(_rid[_i], false)

## Todo a la vista, al momento, y no se toca hasta que se diga (fotos con otra cámara, pruebas).
func todo() -> void:
	vistas = TODO
	_antes = 0
	_pone()
	_ojo = Vector3(1e9, 0, 0)

## Solo lo que se ve desde un punto, al momento.
func solo(ojo: Vector3) -> int:
	_mira_puertas()
	vistas = desde(ojo)
	puestas = vistas
	_poner.clear()
	_quitar.clear()
	for k in _nodo.size():
		var si: bool = vistas == TODO or _ma[k] == TODO or (_ma[k] & vistas) != 0
		if si and _oculta[k]:
			_enseña(k)
		elif not si and not _oculta[k]:
			_quita(k)
	return vistas
