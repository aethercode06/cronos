class_name GwAlcance
extends Node
## Lo suelto (piezas de las misiones, amigos, trampas, interruptores, cosas con física…) no llevaba ni distancia de dibujo ni planta: en el vestíbulo se
## pedían también la radio de la torre, a 54 m, y Tomás, un piso más abajo. Aquí cada pieza lleva la distancia que pide su tamaño y no se dibuja si está
## en una planta de la casa que no se ve. Nunca toca «visible» (es de quien puso la pieza): usa la distancia y las capas.

## Y la sombra de la linterna: solo la dibuja lo que está cerca (GwInterior.CAPA_CERCA).
const SIN := ["BosqueReal", "Interior", "casa", "muebles", "terreno", "veg", "Evan", "Damian", "Madre", "Escaleras", "Balaustres", "Paredes", "Niebla"]
var juego: Node
var _pend: Array = []
var _todo: Array = []        # lo suelto
var _som: Array = []         # [nodo, a cuánto da sombra, si es pequeño, caja en el mundo si no se mueve]
var _j := 0
var fina := true
var _i := 0
var n_lejos := 0

func construir(j: Node) -> void:
	juego = j
	name = "Alcance"
	for h in juego.get_children():
		if String(h.name) in SIN or h == juego.player:
			continue
		if h is GeometryInstance3D:
			_pend.append(h)
		_pend.append_array(h.find_children("*", "GeometryInstance3D", true, false))
	while not _pend.is_empty():
		_mete()
	for h in juego.get_children():
		if String(h.name) in SIN and not String(h.name) in ["Evan", "Niebla"]:
			_sombras(h, true)
	get_tree().node_added.connect(_nuevo)

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_nuevo):
		get_tree().node_added.disconnect(_nuevo)

func _nuevo(n: Node) -> void:
	if n is GeometryInstance3D:
		_pend.append(n)

func _mete() -> void:
	var g: Variant = _pend.pop_back()
	if not is_instance_valid(g) or not (g as Node).is_inside_tree() or not juego.is_ancestor_of(g):
		return
	var a: Node = g
	while a.get_parent() != juego:
		a = a.get_parent()
	if String(a.name) in SIN and a != juego.player and String(a.name) != "Evan":
		_sombra(g, false)
	if String(a.name) in SIN or a == juego.player or g is GPUParticles3D or g is CPUParticles3D:
		return
	var gi := g as GeometryInstance3D
	_sombra(gi, false)
	if gi is MeshInstance3D and (gi as MeshInstance3D).skeleton != NodePath("") and (gi as MeshInstance3D).skin != null:
		return
	var t := (gi.global_transform.basis.get_scale().abs() * gi.get_aabb().size)
	var tam := maxf(t.x, maxf(t.y, t.z))
	if tam < 0.002 or tam > 60.0:
		return
	if gi.visibility_range_end <= 0.0 and tam < 3.0:
		gi.visibility_range_end = clampf(5.0 + tam * (26.0 if ZarekJuego.movil() else 40.0), 7.0, 70.0)
		gi.visibility_range_end_margin = 0.5
		n_lejos += 1
	if tam < 6.0:
		_todo.append(gi)

func _sombras(h: Node, quieto: bool) -> void:
	if h is GeometryInstance3D:
		_sombra(h, quieto)
	for g in h.find_children("*", "GeometryInstance3D", true, false):
		_sombra(g, quieto)

func _sombra(g: GeometryInstance3D, quieto: bool) -> void:
	if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or g is GPUParticles3D or not (g.layers & (GwInterior.MASCARA_SOMBRA | GwInterior.CAPA_SOMBRA_FINA)):
		return
	if g is MultiMeshInstance3D:      # los árboles, siempre
		g.layers |= GwInterior.CAPA_CERCA
		return
	if g is MeshInstance3D and (g as MeshInstance3D).skin != null:
		_som.append([g, 13.0, false, null])
		return
	if String(g.name).ends_with("_moldura"):      # marcos y cornisas: cincuenta mil triángulos para una sombra de dos dedos
		return
	var t := g.global_transform.basis.get_scale().abs() * g.get_aabb().size
	var tam := maxf(t.x, maxf(t.y, t.z))
	_som.append([g, 4.0 if tam < 0.3 else (6.5 if tam < 0.8 else 10.0), tam < 0.55, g.global_transform * g.get_aabb() if quieto else null])

func _tick_sombras() -> void:
	if _som.is_empty():
		return
	var ojo: Vector3 = juego.player.global_position + Vector3(0, 1.4, 0)
	for k in mini(_som.size(), 80):
		_j = (_j + 1) % _som.size()
		var s: Array = _som[_j]
		if not is_instance_valid(s[0]):
			_som[_j] = _som[-1]
			_som.pop_back()
			if _som.is_empty():
				return
			continue
		var g: GeometryInstance3D = s[0]
		if g.layers == 0 or not g.is_visible_in_tree():
			continue
		var a: AABB = s[3] if s[3] != null else g.global_transform * g.get_aabb()
		var v := ojo - ojo.clamp(a.position, a.end)
		var d := Vector3(v.x, v.y * 4.0, v.z).length()      # (lo de otra planta, con el suelo por medio, no)
		var es: bool = g.layers & GwInterior.CAPA_CERCA != 0
		var si: bool = d < float(s[1]) + (0.8 if es else 0.0) and (fina or not s[2])
		if si != es:
			g.layers ^= GwInterior.CAPA_CERCA

func tick() -> void:
	_tick_sombras()
	for k in mini(_pend.size(), 25):
		_mete()
	if _todo.is_empty() or juego.interior == null:
		return
	var pl: Dictionary = juego.interior.plantas
	var ev: float = juego.player.global_position.y
	for k in mini(_todo.size(), 90):
		_i = (_i + 1) % _todo.size()
		var g: Variant = _todo[_i]
		if not is_instance_valid(g):
			_todo[_i] = _todo[-1]
			_todo.pop_back()
			if _todo.is_empty():
				return
			continue
		if not (g as Node3D).is_visible_in_tree():
			continue
		_mira(g, pl, ev)

func _mira(g: GeometryInstance3D, pl: Dictionary, ev: float) -> void:
	var c: Vector3 = g.global_transform * g.get_aabb().get_center()
	var pj: Vector3 = juego.player.global_position
	var no := false
	if c.y < -0.25:                       # bajo tierra
		if ev < -1.2:
			no = absf(c.y - ev - 1.2) > 4.5
		else:
			no = not (pl["-1"] as Node3D).visible and Vector2(c.x - pj.x, c.z - pj.z).length() > 6.0
	elif absf(c.x) > 13.8 or c.z < -14.8 or c.z > 9.8 or c.y < 0.45:      # fuera, a ras de suelo (por el pozo se ve el cielo)
		no = ev < -1.6 and Vector2(c.x - pj.x, c.z - pj.z).length() > 4.0
	else:
		no = not (pl["0" if c.y < 4.1 else ("1" if c.y < 7.6 else "2")] as Node3D).visible
	if no:
		if g.layers != 0:
			g.set_meta("capas_al", g.layers)
			g.layers = 0
	elif g.layers == 0 and g.has_meta("capas_al"):
		g.layers = int(g.get_meta("capas_al"))
		g.remove_meta("capas_al")

## Todo a la vista otra vez, al momento (fotos con otra cámara, pruebas).
func todo() -> void:
	for g in _todo:
		if is_instance_valid(g) and (g as GeometryInstance3D).layers == 0 and g.has_meta("capas_al"):
			g.layers = int(g.get_meta("capas_al"))
			g.remove_meta("capas_al")
