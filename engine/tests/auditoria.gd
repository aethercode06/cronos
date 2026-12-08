extends Node
## Auditoría completa de la casa (con ZFIGHT=1 para tener las cajas de los muros):
## objetos flotando, hundidos, metidos en muros, dentro de otros muebles, fuera de la casa,
## objetos de la historia inalcanzables o tapados, e interruptores/escondites bloqueados.
var g: ZarekJuego
var m: ZarekMansion
var muros: Array = []      # AABB de muros (cajas altas y finas)
var cajas_codigo: Array = []  # AABB de todas las cajas de código (suelos, mesas por código…)
var props: Array = []      # [nombre, AABB, nodo]

func _ready() -> void:
	g = load("res://zarek/zarek.tscn").instantiate()
	g.autotest = true
	add_child(g)
	var t0 := Time.get_ticks_msec()
	while (g.mansion == null or g.player == null or not g.mansion.nav_ready) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	m = g.mansion
	# que la física asiente lo suelto
	for k in 240:
		await get_tree().physics_frame
	NavigationServer3D.map_force_update(m.get_world_3d().navigation_map)
	for c in m.zf_cajas:
		var t: Transform3D = c[0]
		var sz: Vector3 = c[1]
		var ab := t * AABB(-sz * 0.5, sz)
		cajas_codigo.append(ab)
		if ab.size.y >= 2.0 and minf(ab.size.x, ab.size.z) <= 0.45 and maxf(ab.size.x, ab.size.z) >= 0.5:
			muros.append(ab)
	for n in m.find_children("*", "Node3D", true, false):
		var nd := n as Node3D
		if not nd.scene_file_path.ends_with(".glb") or not nd.is_visible_in_tree():
			continue
		var ab := _caja(nd)
		if ab.size == Vector3.ZERO:
			continue
		props.append([nd.scene_file_path.get_file().get_basename(), ab, nd])
	print("AUD props: ", props.size(), "  muros: ", muros.size())
	var informe := {"flotando": [], "hundido": [], "en_muro": [], "dentro_de_otro": [], "fuera": []}
	for i in props.size():
		var nombre: String = props[i][0]
		var ab: AABB = props[i][1]
		var c := ab.get_center()
		# la sala cuyo suelo es el más alto por debajo del objeto (room_at parte las plantas por la mitad)
		var id := -1
		var mejor := -9999.0
		for rr in m.rooms:
			if (rr.rect as Rect2).grow(0.15).has_point(Vector2(c.x, c.z)) and float(rr.y) <= ab.position.y + 0.15 and float(rr.y) > mejor:
				mejor = float(rr.y)
				id = int(rr.id)
		if id < 0:
			if m.inside_house(c):
				informe.fuera.append("%s @%s" % [nombre, _p(c)])
			continue
		var r: Dictionary = m.rooms[id]
		var suelo := float(r.y)
		var sala := String(r.name)
		# hundido
		if ab.position.y < suelo - 0.06 and ab.end.y < suelo + 0.5:
			informe.hundido.append("%s en %s (%.2f m bajo el suelo) @%s" % [nombre, sala, suelo - ab.position.y, _p(c)])
		# flotando: por encima del suelo, sin nada debajo y sin pared al lado (cuadros, trofeos y apliques sí cuelgan)
		var alto := ab.position.y - suelo
		# lo que cuelga a propósito (lámparas de techo con su cadena, la carne de los ganchos, candados de puertas)
		var cuelga := (props[i][2] as Node).has_meta("colgado")
		for kk in ["chandelier", "colgante", "bombilla", "lantern", "candado", "carcass", "aplique"]:
			if nombre.contains(kk):
				cuelga = true
		if alto > 0.06 and not cuelga and not _colgado(ab) and not _apoyado(ab, i) and not _techo(ab, r):
			informe.flotando.append("%s en %s (%.2f m en el aire) @%s" % [nombre, sala, alto, _p(c)])
		# metido en un muro
		var pen := _penetra_muro(ab)
		if pen > 0.14:
			informe.en_muro.append("%s en %s (%.2f m dentro del muro) @%s caja %s muro %s" % [nombre, sala, pen, _p(c), str(ab), str(_muro_que(ab))])
	# muebles grandes metidos unos en otros
	for i in props.size():
		var a: AABB = props[i][1]
		if a.get_volume() < 0.06:
			continue
		for j in range(i + 1, props.size()):
			var b: AABB = props[j][1]
			if b.get_volume() < 0.06 or not a.intersects(b):
				continue
			var inter := a.intersection(b)
			var menor := minf(a.get_volume(), b.get_volume())
			# una cosa encima de otra es normal (sus cajas se tocan): se mira solo lo que se cruza de verdad
			if inter.size.y < 0.12:
				continue
			# el envoltorio y su modelo (un nodo dentro del otro) son la misma pieza
			var na: Node = props[i][2]
			var nb: Node = props[j][2]
			if na.is_ancestor_of(nb) or nb.is_ancestor_of(na):
				continue
			# la ropa colgada dentro de un armario-escondite se toca entre sí (va en la misma barra)
			if m._en_armario(na) and m._en_armario(nb):
				continue
			# la caja de una hoja de puerta abierta (girada) es mucho más grande que la hoja: eso lo mira _hoja_choca
			if String(props[i][0]).begins_with("p_") or String(props[j][0]).begins_with("p_"):
				continue
			if props[i][0] == props[j][0] and inter.get_volume() > menor * 0.9:
				print("AUD DUP ", props[i][0], "  A=", (props[i][2] as Node).get_path(), " pos ", (props[i][2] as Node3D).global_position, "  B=", (props[j][2] as Node).get_path(), " pos ", (props[j][2] as Node3D).global_position, " pA=", (props[i][2] as Node).get_parent().get_class(), " pB=", (props[j][2] as Node).get_parent().get_class())
			if inter.get_volume() > menor * 0.35:
				informe.dentro_de_otro.append("%s ↔ %s (%.0f %%) @%s" % [props[i][0], props[j][0], inter.get_volume() / menor * 100.0, _p(inter.get_center())])
	_codigo_flotando(informe)
	for k in informe:
		print("AUD %s: %d" % [k, informe[k].size()])
		for linea in (informe[k] as Array).slice(0, 60):
			print("AUD   ", k, " | ", linea)
	_objetos_historia()
	_interruptores_y_escondites()
	_logica()
	print("AUD FIN")
	get_tree().quit()

func _caja(n: Node3D) -> AABB:
	var ab := AABB()
	var primero := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var x := mi as MeshInstance3D
		if x.mesh == null or not x.is_visible_in_tree():
			continue
		# (la sombra de contacto es un 35 % más grande que el mueble: no cuenta)
		if m and m._sombra_mat != null and x.material_override == m._sombra_mat:
			continue
		var b := x.global_transform * x.get_aabb()
		ab = b if primero else ab.merge(b)
		primero = false
	return ab

func _p(v: Vector3) -> String:
	return "(%.1f, %.1f, %.1f)" % [v.x, v.y, v.z]

## Piezas hechas por código (manteles, platos, servilletas, velas, tablas…) que se han quedado en el aire: lo que
## las sostenía se movió o se quitó al limpiar la casa. Se mira dónde están AHORA (si siguen siendo nodos) o donde
## se fusionaron; las que se quitaron con su mueble ya no cuentan.
func _codigo_flotando(informe: Dictionary) -> void:
	informe["codigo_flotando"] = []
	var piezas: Array = []   # [AABB, material]
	for c in m.zf_cajas:
		var t: Transform3D = c[0]
		if (c as Array).size() > 4:
			if is_instance_valid(c[3]) and (c[3] as Node).is_inside_tree():
				if not (c[3] as Node3D).is_visible_in_tree():
					continue
				t = (c[3] as Node3D).global_transform
			elif not m.zf_fusionadas.has(c[4]):
				continue   # se quitó (con su mueble, por ejemplo)
		var sz: Vector3 = c[1]
		piezas.append([t * AABB(-sz * 0.5, sz), c[2]])
	# cada pieza se da por sujeta si toca el suelo, una pared, el techo, un mueble o algo sólido; y luego, todo lo
	# que toca algo sujeto (el aplique: placa en la pared → brazo → plato → vela). Lo que queda sin sujetar flota.
	var n := piezas.size()
	var sujeta: Array[bool] = []
	sujeta.resize(n)
	var candidatas: Array[int] = []
	for i in n:
		var ab: AABB = piezas[i][0]
		var c := ab.get_center()
		var suelo := _suelo_en(Vector3(c.x, ab.position.y, c.z))
		var r := m.room_at(c)
		# solo dentro de la casa (la fachada, el tejado y el porche tienen sus adornos pegados por fuera)
		var dentro := r >= 0 and m.inside_house(c) and not (String(m.rooms[r].type) in ["jardin", "camino", "edificio", "bosque", "exterior"])
		# el techo de la sala cuyo suelo está debajo (en el borde entre plantas, room_at da la de arriba)
		var techo_c: float = suelo + (3.3 if suelo >= 8.0 else m.WALL_H)
		if not dentro or suelo < -9000.0 or ab.size.y > 1.6 or maxf(ab.size.x, ab.size.z) > 2.6 or ab.position.y - suelo < 0.15 or _colgado(ab) \
				or ab.end.y > techo_c - 0.45 or m._sobre_escalera(c, 0.4) or _apoyado_codigo(ab):
			sujeta[i] = true
		else:
			candidatas.append(i)
	# cubetas de 1 m para no comparar cada pieza con todas (las piezas enormes —suelos, muros— no hacen falta: lo que
	# las toca ya cuenta como sujeto por estar junto al suelo o a una pared)
	var cubos := {}
	for i in n:
		var ab: AABB = (piezas[i][0] as AABB).grow(0.03)
		if ab.size.x * ab.size.z > 9.0:
			continue
		for x in range(int(floor(ab.position.x)), int(floor(ab.end.x)) + 1):
			for y in range(int(floor(ab.position.y)), int(floor(ab.end.y)) + 1):
				for z in range(int(floor(ab.position.z)), int(floor(ab.end.z)) + 1):
					var k := Vector3i(x, y, z)
					if not cubos.has(k):
						cubos[k] = []
					cubos[k].append(i)
	var cambia := true
	while cambia:
		cambia = false
		for i in candidatas:
			if sujeta[i]:
				continue
			var ab: AABB = (piezas[i][0] as AABB).grow(0.03)
			var hecho := false
			for x in range(int(floor(ab.position.x)), int(floor(ab.end.x)) + 1):
				for y in range(int(floor(ab.position.y)), int(floor(ab.end.y)) + 1):
					for z in range(int(floor(ab.position.z)), int(floor(ab.end.z)) + 1):
						for j2 in cubos.get(Vector3i(x, y, z), []):
							if j2 != i and sujeta[j2] and ab.intersects(piezas[j2][0]):
								hecho = true
								break
						if hecho:
							break
					if hecho:
						break
				if hecho:
					break
			if hecho:
				sujeta[i] = true
				cambia = true
	for i in candidatas:
		if sujeta[i]:
			continue
		var ab: AABB = piezas[i][0]
		var c := ab.get_center()
		var r := m.room_at(c)
		var sala := String(m.rooms[r].name) if r >= 0 else "?"
		informe.codigo_flotando.append("%s en %s (%.2f m en el aire, %s) @%s" % [_nombre_mat(piezas[i][1]), sala, ab.position.y - _suelo_en(Vector3(c.x, ab.position.y, c.z)), str(ab.size.snapped(Vector3.ONE * 0.01)), _p(c)])

## Lo sostiene un mueble o algo sólido debajo (rayos hacia abajo desde su base).
func _apoyado_codigo(ab: AABB) -> bool:
	var base := ab.position.y
	var huella := Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z).grow(0.02)
	for pr in props:
		var b: AABB = pr[1]
		if b.end.y > base - 0.12 and b.position.y < base + 0.02 and Rect2(b.position.x, b.position.z, b.size.x, b.size.z).intersects(huella):
			return true
	var c := ab.get_center()
	for d in [Vector2.ZERO, Vector2(ab.size.x * 0.3, 0), Vector2(-ab.size.x * 0.3, 0), Vector2(0, ab.size.z * 0.3), Vector2(0, -ab.size.z * 0.3)]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(c.x + d.x, base + 0.03, c.z + d.y), Vector3(c.x + d.x, base - 0.15, c.z + d.y), 0xFFFFFFFF)
		if not m.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return true
	return false

func _suelo_en(p: Vector3) -> float:
	var mejor := -9999.0
	for rr in m.rooms:
		if (rr.rect as Rect2).has_point(Vector2(p.x, p.z)) and float(rr.y) <= p.y + 0.15 and float(rr.y) > mejor:
			mejor = float(rr.y)
	return mejor

func _nombre_mat(mt) -> String:
	if mt == null:
		return "?"
	var mm := mt as Material
	for k in m._mat:
		if m._mat[k] == mm:
			return String(k)
	if mm.resource_name != "":
		return mm.resource_name
	if mm is StandardMaterial3D:
		var co := (mm as StandardMaterial3D).albedo_color
		return "color (%.2f, %.2f, %.2f)" % [co.r, co.g, co.b]
	return mm.get_class()

## Pegado a una pared (cuadros, relojes, trofeos, apliques, estantes de pared).
func _colgado(ab: AABB) -> bool:
	var g2 := ab.grow(0.12)
	for w in muros:
		if (w as AABB).intersects(g2):
			return true
	# (y si el muro no es una caja de código —muros fusionados, la hoja de la puerta para los llamadores—, un rayo)
	var esp := m.get_world_3d().direct_space_state
	var c := ab.get_center()
	for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var media: float = (ab.size.x if d.x != 0.0 else ab.size.z) * 0.5
		var q := PhysicsRayQueryParameters3D.create(c, c + d * (media + 0.15))
		q.collision_mask = 1 | 2
		if not esp.intersect_ray(q).is_empty():
			return true
	return false

## Algo debajo que lo sostiene: otro mueble, una caja de código o el choque del suelo.
func _apoyado(ab: AABB, yo: int) -> bool:
	var base := ab.position.y
	var huella := Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z).grow(-minf(ab.size.x, ab.size.z) * 0.2)
	for j in props.size():
		if j == yo:
			continue
		var b: AABB = props[j][1]
		if absf(b.end.y - base) < 0.09 or (b.end.y > base - 0.02 and b.position.y < base):
			if Rect2(b.position.x, b.position.z, b.size.x, b.size.z).intersects(huella):
				return true
	for b in cajas_codigo:
		var bb: AABB = b
		if absf(bb.end.y - base) < 0.09 and Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z).intersects(huella):
			return true
	# rayo hacia abajo en el centro
	var c := ab.get_center()
	var q := PhysicsRayQueryParameters3D.create(Vector3(c.x, base + 0.05, c.z), Vector3(c.x, base - 0.12, c.z), 0xFFFFFFFF)
	return not m.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Colgado del techo (lámparas, ganchos, jaulas).
func _techo(ab: AABB, r: Dictionary) -> bool:
	var alto_techo: float = 3.3 if m.level_of(float(r.y) + 0.5) == 2 else m.WALL_H
	return ab.end.y > float(r.y) + alto_techo - 0.45

func _muro_que(ab: AABB) -> AABB:
	for w in muros:
		if (w as AABB).intersects(ab.grow(-0.02)):
			return w
	return AABB()

func _penetra_muro(ab: AABB) -> float:
	var peor := 0.0
	var a := ab.grow(-0.02)
	for w in muros:
		var wb: AABB = w
		if not wb.intersects(a):
			continue
		var it := wb.intersection(a)
		# cuánto entra en el grosor del muro, medido en el eje fino del muro
		var fino := it.size.x if wb.size.x < wb.size.z else it.size.z
		var largo := it.size.z if wb.size.x < wb.size.z else it.size.x
		if largo > 0.15 and it.size.y > 0.2:
			peor = maxf(peor, fino)
	return peor

## Los objetos de la huida, las notas y los botines tienen que poder alcanzarse.
func _objetos_historia() -> void:
	var map := m.get_world_3d().navigation_map
	var malos := []
	var lista := []
	for s in m.seals:
		lista.append(["objeto " + String(s.get("name", s.get("kind", "?"))), (s.node as Node3D).global_position if s.has("node") and is_instance_valid(s.node) else s.get("pos", Vector3.ZERO)])
	for pk in m.pickups:
		if pk.has("pos"):
			lista.append(["recogible " + String(pk.get("kind", "?")), pk.pos])
	for it in lista:
		var p: Vector3 = it[1]
		if p == Vector3.ZERO:
			continue
		var cerca := NavigationServer3D.map_get_closest_point(map, p)
		var ruta := m.path(g.respawn_pos, cerca)
		var fin: Vector3 = ruta[ruta.size() - 1] if ruta.size() > 0 else g.respawn_pos
		var d_suelo := Vector2(cerca.x - p.x, cerca.z - p.z).length()
		if fin.distance_to(cerca) > 1.5 or d_suelo > 1.6 or absf(cerca.y - p.y) > 1.8:
			malos.append("%s @%s (andable a %.1f m, ruta acaba a %.1f m)" % [it[0], _p(p), d_suelo, fin.distance_to(cerca)])
	print("AUD historia inalcanzable: %d de %d" % [malos.size(), lista.size()])
	for x in malos:
		print("AUD   historia | ", x)

func _interruptores_y_escondites() -> void:
	var space := m.get_world_3d().direct_space_state
	var malos := []
	for w in m.wardrobes:
		var p: Vector3 = w.pos
		var tipo := String(w.get("tipo", "armario"))
		if tipo in ["cama", "bañera", "montaplatos"]:
			continue
		var q := PhysicsShapeQueryParameters3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.45, 1.0, 0.45)
		q.shape = bx
		q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 0.8, 0))
		q.collision_mask = 1
		if not space.intersect_shape(q, 1).is_empty():
			malos.append("escondite %s tapado @%s" % [tipo, _p(p)])
	print("AUD escondites tapados: ", malos.size())
	for x in malos:
		print("AUD   escondite | ", x)

## Lógica de colocación: lo que debe colgar cuelga de algo; canales de carne, cuerpos y esqueletos no se quedan de pie
## en el suelo; ningún mueble a medio caer por un hueco de escalera.
func _logica() -> void:
	var malos := []
	for c in m.find_children("*", "Node3D", true, false):
		var n := c as Node3D
		var f := n.scene_file_path.get_file().to_lower()
		if f == "":
			continue
		var ab := m._caja_mallas(n)
		if ab.size == Vector3.ZERO:
			continue
		var lv := m.level_of(ab.position.y + 0.3)
		var suelo := m.lvl_y(lv)
		var colgable := f.begins_with("x_cerdo") or f.begins_with("x_restos_skeleton_gore")
		if n.has_meta("colgado"):
			if absf(ab.position.y - suelo) < 0.15:
				malos.append("colgado en el suelo: %s @%s" % [f, _p(n.global_position)])
		elif colgable and absf(ab.position.y - suelo) < 0.15 and ab.size.y > ab.size.x * 1.3 and ab.size.y > ab.size.z * 1.3:
			malos.append("de pie en el suelo (debería colgar): %s @%s" % [f, _p(n.global_position)])
	print("AUD lógica: ", malos.size())
	for x in malos:
		print("AUD   lógica | ", x)
