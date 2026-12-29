extends Node3D
class_name GwGuaridas
## Dónde se esconde Evan y qué hace dentro (`partida.guaridas`).
## - Se puede meter debajo de todas las camas y mesas de la casa y dentro de los armarios altos, no solo en los dieciséis sitios del plano.
## - Cada sitio tiene lo suyo, sin botón de respirar (se le corta el aliento solo cuando los tiene encima):
##     debajo de algo: se arrastra con el mando; si Damian se agacha a mirar, hay que irse al otro lado (`lejos_de`)
##     en un armario: si tira de la puerta, se sujeta (aguanta.gd). Mientras escucha, moverse suena (`ruido`)
## - AGACHADO vale para algo: a oscuras y quieto casi no se le ve (`sombra`), y detrás de un mueble tampoco. El ojo de abajo lo dice.
const BAJO := {"old_bed_frame": "Bajo la cama", "gothicbed_01": "Bajo la cama", "dining_table": "Bajo la mesa",
	"painted_wooden_table": "Bajo la mesa", "vict_antique_desk": "Bajo el escritorio"}
const ALTO := ["vict_antique_wardrobe", "vict_antique_wardrobe_free", "s_armario_alto"]
const MARGEN := 0.32            # del canto del mueble al centro de Evan
const REPTA := 0.8
const UMBRAL := 0.85            # luz por debajo de la que es sombra

var juego: Node3D
var partida: GwPartida
var ruido := 0.0                # 0-1: lo que se le oye dentro mientras escuchan; a 1, le han oído
var sombra := false
var ojo := 0                    # 0 oculto, 1 a la vista, 2 te está mirando
var _yaw := 0.0
var _pit := 0.0
var _off := Vector3.ZERO
var _t_tela := 0.0
var _t_luz := 0.0
var _avisado := false
var _id := ""
var _k_ojo := 0.0
var _abre := 1.0
var _ui: Control

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	var n0: int = juego.historia.escondites.size()
	for par in juego.interior.piezas_nodos:
		var n: Node3D = par[0]
		if not is_instance_valid(n):
			continue
		var m := String(par[1]["m"]).get_file().to_lower()
		if BAJO.has(m):
			_debajo(n, String(BAJO[m]), par[1])
		elif m in ALTO:
			_armario(n, par[1])
	print("GW escondites: %d del plano y %d más" % [n0, juego.historia.escondites.size() - n0])
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.draw.connect(_dibuja)
	partida.capa.add_child(_ui)

func _sala(d: Dictionary) -> String:
	return String(d.get("sala", ""))

## Debajo de una cama o una mesa: la caja en la que se puede arrastrar. Los del plano que ya estaban ahí se quedan con ella.
func _debajo(n: Node3D, t: String, d: Dictionary) -> void:
	var loc: AABB = partida.bloqueos._caja_local(n, n)
	var gb := n.global_basis
	var c := n.global_transform * loc.get_center()
	var y0: float = float((d["p"] as Array)[1])
	var caja := {"c": Vector3(c.x, y0, c.z), "x": gb.x.normalized(), "z": gb.z.normalized(),
		"hx": maxf(0.25, loc.size.x * gb.x.length() * 0.5 - MARGEN), "hz": maxf(0.25, loc.size.z * gb.z.length() * 0.5 - MARGEN)}
	var ojo := _hueco(n, loc)
	if t == "Bajo la cama" and ojo > 0.21:      # la de los padres llega casi al suelo: se mira pegado al borde
		caja["hx"] += MARGEN + 0.03
		caja["hz"] += MARGEN + 0.03
	for e: Dictionary in juego.historia.escondites:
		var q: Vector3 = e["pos"]
		if absf(q.y - y0) < 0.8 and Vector2(q.x - c.x, q.z - c.z).length() < 1.7:
			if String(e["tipo"]) == "cama" and not e.has("caja"):
				e["caja"] = caja
				e["ojo"] = ojo
				if String(e["t"]) != "Bajo la mesa":
					e["pos"] = Vector3(c.x, q.y, c.z)
			return
	juego.historia.escondites.append({"t": t, "s": _sala(d), "pos": Vector3(c.x, y0, c.z), "tipo": "cama", "ext": false, "caja": caja, "ojo": ojo})

## A qué altura van los ojos para ver por debajo del larguero (hay camas que lo tienen a un palmo del suelo).
func _hueco(n: Node3D, loc: AABB) -> float:
	var baja := 9.0
	var inv := n.global_transform.affine_inverse()
	var c := loc.get_center()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		var t := inv * mi.global_transform
		var f := mi.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var a := t * f[i]
			var b := t * f[i + 1]
			var d := t * f[i + 2]
			var x0 := minf(a.x, minf(b.x, d.x))
			var x1 := maxf(a.x, maxf(b.x, d.x))
			var z0 := minf(a.z, minf(b.z, d.z))
			var z1 := maxf(a.z, maxf(b.z, d.z))
			# lo que cruza por el medio de cualquiera de los lados (las patas, no)
			if x0 < c.x and x1 > c.x - 0.02 or z0 < c.z and z1 > c.z - 0.02:
				baja = minf(baja, minf(a.y, minf(b.y, d.y)))
	var h := (baja - loc.position.y) * n.global_basis.y.length()
	if OS.get_environment("GW_VER_GUARIDAS") != "":
		print("GW hueco de %s: %.3f" % [n.name, h])
	return 0.22 if h < 0.12 else clampf(h - 0.05, 0.1, 0.22)      # (un travesaño a ras de suelo se mira por encima)

## Dentro de un armario alto: los ojos, en la rendija de las puertas; el frente es el lado que da a la sala.
func _armario(n: Node3D, d: Dictionary) -> void:
	var ab: AABB = juego.terror._caja_mundo(n)
	if ab.size.y < 1.5:
		return
	var c := ab.get_center()
	var y0: float = float((d["p"] as Array)[1])
	var del := {}
	for e: Dictionary in juego.historia.escondites:
		var q: Vector3 = e["pos"]
		if absf(q.y - y0) < 0.8 and Vector2(q.x - c.x, q.z - c.z).length() < 1.35:
			if String(e["tipo"]) != "armario" or not ab.has_point(Vector3(q.x, y0 + 1.0, q.z)):
				return
			del = e           # el del plano, con los ojos metidos en la madera: a la rendija
	var loc: AABB = partida.bloqueos._caja_local(n, n)
	var f := Vector3.BACK if loc.size.z < loc.size.x * 1.2 else Vector3.RIGHT
	f = (Basis(Vector3.UP, n.global_rotation.y) * f).normalized()
	var sp := get_world_3d().direct_space_state
	var libre: Array = []
	var fondo := absf(f.x) * ab.size.x * 0.5 + absf(f.z) * ab.size.z * 0.5
	for sg: float in [1.0, -1.0]:
		var o := Vector3(c.x, y0 + 0.9, c.z) + f * sg * (fondo + 0.05)
		if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(c.x, y0 + 1.2, c.z), Vector3(c.x, y0 + 1.2, c.z) + f * sg * (fondo + 0.6), GwOido.CAPA)).is_empty():
			libre.append(0.0)          # por ahí está la pared, aunque al otro lado haya sitio
			continue
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + f * sg * 3.0, 1))
		libre.append(3.0 if h.is_empty() else o.distance_to(h["position"]))
	if libre[1] > libre[0]:
		f = -f
	if maxf(libre[0], libre[1]) < 0.95:
		return
	var sal := Vector3(c.x, y0, c.z) + f * (fondo + 0.62)
	if not del.is_empty():
		del["pos"] = Vector3(c.x, y0, c.z) + f * (fondo + 0.02)
		del["frente"] = sal
		return
	var arm := {}
	for a: Dictionary in partida.inventos.armarios:
		if a["n"] == n:
			arm = a
	juego.historia.escondites.append({"t": "Armario", "s": _sala(d), "pos": Vector3(c.x, y0, c.z) + f * (fondo + 0.02), "tipo": "armario", "ext": false, "frente": sal, "arm": arm})

## Un armario atado con una cuerda o ya caído no sirve.
static func vale(e: Dictionary) -> bool:
	var a: Dictionary = e.get("arm", {})
	return a.is_empty() or not a["caido"] and not a["atado"]

# ================================================================================================== lo que tiene a mano al agacharse
## La cama o la mesa bajo la que se metería ahora mismo ({} = ninguna).
func a_mano() -> Dictionary:
	var pl: AetherPlayerFP = juego.player
	var f := -pl.global_basis.z
	var mejor := {}
	var bd := 0.95
	for e: Dictionary in juego.historia.escondites:
		if String(e["tipo"]) != "cama" or not e.has("caja") or absf((e["pos"] as Vector3).y - pl.global_position.y) > 0.6:
			continue
		var v: Vector3 = (e["pos"] as Vector3) - pl.global_position
		v.y = 0.0
		if v.length() > 2.6 or v.normalized().dot(f) < 0.35:
			continue
		var q := _dentro(e["caja"], pl.global_position)
		var d := Vector2(q.x - pl.global_position.x, q.z - pl.global_position.z).length() - MARGEN
		if d < bd and _paso_libre(pl.global_position, q):
			bd = d
			mejor = e
	return mejor

func _paso_libre(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a + Vector3(0, 1.3, 0), Vector3(b.x, a.y + 1.3, b.z), GwOido.CAPA)).is_empty()

## El punto de la caja más cercano a p.
func _dentro(k: Dictionary, p: Vector3) -> Vector3:
	var v: Vector3 = p - (k["c"] as Vector3)
	return (k["c"] as Vector3) + (k["x"] as Vector3) * clampf(v.dot(k["x"]), -float(k["hx"]), float(k["hx"])) + (k["z"] as Vector3) * clampf(v.dot(k["z"]), -float(k["hz"]), float(k["hz"]))

# ================================================================================================== dentro
func _caja(e: Dictionary) -> Dictionary:
	if e.has("caja"):
		return e["caja"]
	return {"c": e["pos"], "x": Vector3.RIGHT, "z": Vector3.BACK, "hx": 0.4, "hz": 0.4}

## ¿Está apartado de `quien`, en el lado contrario de la cama o la mesa?
func lejos_de(quien: Vector3) -> bool:
	var e: Dictionary = juego.historia.escondido
	if e.is_empty() or String(e["tipo"]) != "cama":
		return true
	var k := _caja(e)
	# cuánto más lejos está que el borde por el que asoma él: a un brazo de distancia, no le llega
	var q := Vector3(quien.x, (k["c"] as Vector3).y, quien.z)
	var p: Vector3 = juego.player.global_position
	p.y = q.y
	return p.distance_to(q) - _dentro(k, q).distance_to(q) > minf(0.45, 1.2 * minf(float(k["hx"]), float(k["hz"])))

func _repta(delta: float, e: Dictionary) -> void:
	var pl: AetherPlayerFP = juego.player
	var i := pl.move_override
	if i == Vector2.ZERO:
		i = Vector2(Input.get_axis("left", "right"), Input.get_axis("up", "down"))
	if pl.frozen or i.length() < 0.15:
		return
	var k := _caja(e)
	var v := pl.global_basis * Vector3(i.x, 0, i.y).limit_length(1.0)
	var a := pl.global_position
	var q := _dentro(k, a + v * REPTA * delta)
	q.y = a.y
	pl.global_position = q
	_t_tela -= a.distance_to(q)
	if _t_tela <= 0.0:
		_t_tela = 0.34
		ZarekSonido.en(juego, "impacto_tela", q + Vector3(0, 0.1, 0), -13.0, 5.0, randf_range(0.8, 0.95))
		partida.vibrar(16, 0.35)

func tick(delta: float) -> void:
	var e: Dictionary = juego.historia.escondido
	var pl: AetherPlayerFP = juego.player
	var dm: GwDamian = juego.damian
	if e.is_empty() or partida.preso or partida.matando:
		_id = ""
		ruido = 0.0
	else:
		var id := "%s%s" % [e["t"], e["pos"]]
		if id != _id:
			_id = id
			ruido = 0.0
			_avisado = false
			_yaw = pl._yaw
			_pit = pl._pitch
		if String(e["tipo"]) == "cama":
			_repta(delta, e)
		# mientras escucha pegado a la puerta, moverse suena
		var mueve := absf(wrapf(pl._yaw - _yaw, -PI, PI)) + absf(pl._pitch - _pit)
		_yaw = pl._yaw
		_pit = pl._pitch
		if dm and dm.estado == GwDamian.S.REVISA and dm.escuchando() and String(e["tipo"]) != "cama":
			ruido = maxf(0.0, ruido - delta * 0.16)
			ruido = minf(1.0, ruido + mueve * [0.45, 0.6, 0.8, 1.0][partida.dif] + pl.move_override.length() * delta * 0.5)
			if ruido > 0.45 and not _avisado:
				_avisado = true
				ZarekSonido.en(juego, "crujido", pl.camera.global_position, -2.0, 9.0, 1.1)
				partida.vibrar(110, 0.9)
				pl.shake(0.5)
				partida.consejo("quieto", "La madera ha crujido. No muevas la vista mientras escucha: otro ruido y abre.")
		else:
			ruido = 0.0
			_avisado = false
	# ---- la sombra
	_t_luz -= delta
	if _t_luz <= 0.0:
		_t_luz = 0.2           # luz_en espera la altura de los ojos de pie: con menos, cree que es la planta de abajo
		sombra = not juego.flash.visible and partida._t_cerilla <= 0.0 and juego.interior.luz_en(pl.global_position + Vector3(0, 1.6, 0)) < UMBRAL
	if juego.historia.escondites.size() != _n_esc:
		_junta()
	_ojo_tick(delta, e.is_empty() and pl.crouching, dm)

## La mesa del comedor son dos juntas y la historia la usa entera (relato.gd la pone al empezar): se queda con el hueco de las dos.
var _n_esc := -1
func _junta() -> void:
	var l: Array = juego.historia.escondites
	for e: Dictionary in l:
		if String(e["tipo"]) != "cama" or e.has("caja") or String(e["s"]) != "":
			continue
		var x0 := 1e9
		var x1 := -1e9
		var hz := 0.25
		var z := 0.0
		var n := 0
		for q: Dictionary in l:
			if q.has("caja") and String(q["s"]) == "Comedor" and absf(q["pos"].y - e["pos"].y) < 0.5:
				var k: Dictionary = q["caja"]
				var ax := absf((k["x"] as Vector3).x)
				var hx := float(k["hx"]) if ax > 0.7 else float(k["hz"])
				x0 = minf(x0, k["c"].x - hx)
				x1 = maxf(x1, k["c"].x + hx)
				hz = float(k["hz"]) if ax > 0.7 else float(k["hx"])
				z += k["c"].z
				n += 1
		if n > 0:
			e["caja"] = {"c": Vector3((x0 + x1) * 0.5, e["pos"].y, z / n), "x": Vector3.RIGHT, "z": Vector3.BACK, "hx": (x1 - x0) * 0.5, "hz": hz}
			juego.historia.escondites = l.filter(func(q): return not (q.has("caja") and String(q["s"]) == "Comedor" and String(q["tipo"]) == "cama"))
			break
	_n_esc = juego.historia.escondites.size()

## ¿Le tapa la oscuridad? (cazador.gd: agachado, a oscuras y sin moverse deprisa)
func tapado() -> bool:
	return sombra and juego.player.crouching and not juego.player.running

func _ojo_tick(delta: float, si: bool, dm: GwDamian) -> void:
	_k_ojo = move_toward(_k_ojo, 1.0 if si and not (partida.relato and partida.relato.gesto.abierto) and partida.jugando and partida.menu == null and not partida.diario.abierto and not partida.preso and not juego.historia.panel.visible else 0.0, delta * 5.0)
	var antes := ojo
	ojo = 0 if sombra else 1
	if si and dm and dm.visible and absf(dm.global_position.y - juego.player.global_position.y) < 2.4:
		var c: Vector3 = juego.player.camera.global_position
		var d := dm.global_position.distance_to(c)
		if dm._mirando_te or dm._sosp > 0.05 or dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]:
			ojo = 2
		elif d < 12.0:
			ojo = 0 if not dm._ve_punto(dm._ojos(), c) or tapado() and d > 2.7 else 1
	if si and ojo != antes:
		partida.vibrar(20, 0.5) if ojo != 2 else partida.vibrar(90, 0.9)
	_abre = move_toward(_abre, [0.0, 0.62, 1.0][ojo], delta * 5.0)
	if _k_ojo > 0.0 or _ui.has_meta("v"):
		_ui.queue_redraw()
		if _k_ojo > 0.0:
			_ui.set_meta("v", true)
		else:
			_ui.remove_meta("v")

## El ojo, a lápiz: cerrado = no te ve, abierto = estás a la vista, rojo = te está mirando.
func _dibuja() -> void:
	if _k_ojo <= 0.0:
		return
	var tam := _ui.size
	var c := Vector2(tam.x * 0.5, 84.0)            # arriba: abajo van los avisos
	var col: Color = [Color(0.72, 0.78, 0.74), GwArte.HUESO, Color(0.95, 0.2, 0.13)][ojo]
	col.a = 0.95 * _k_ojo
	_ui.draw_texture_rect(GwArte.tex("aguada"), Rect2(c - Vector2(130, 52), Vector2(260, 116)), false, Color(0.02, 0.02, 0.025, 0.62 * _k_ojo))
	var w := 38.0
	var h := 21.0 * _abre
	for r in 2:      # dos pasadas, como un trazo repasado
		var arr := PackedVector2Array()
		var aba := PackedVector2Array()
		for i in 17:
			var u := i / 16.0 * 2.0 - 1.0
			var y := (1.0 - u * u)
			var t := sin(i * 2.3 + r * 1.9) * 0.9
			arr.append(c + Vector2(u * w, -h * y + 7.0 * (1.0 - _abre) * y + t))
			aba.append(c + Vector2(u * w, maxf(h * 0.8, 7.0 * (1.0 - _abre)) * y + t))
		_ui.draw_polyline(arr, col, 3.0, true)
		_ui.draw_polyline(aba, col, 2.4, true)
	if _abre > 0.25:
		_ui.draw_circle(c + Vector2(0, -1), minf(10.0, h * 0.72), col)
	else:
		for i in 5:      # las pestañas del ojo cerrado
			var u := (i - 2) / 2.4
			var a := c + Vector2(u * w, 7.0 * (1.0 - u * u))
			_ui.draw_line(a, a + Vector2(u * 6.0, 8.0), col, 2.4, true)
	var f := GwArte.mano()
	var s: String = ["OCULTO", "A LA VISTA", "¡TE ESTÁ MIRANDO!"][ojo]
	var an := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	_ui.draw_string(f, c + Vector2(-an * 0.5, 48), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, col)
