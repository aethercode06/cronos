extends Node3D
class_name GwDetalle
## Las cosas de la gente que vive (y vivió) en la casa: encima de las mesas, cómodas, escritorios y bancos, y por
## el suelo junto a las paredes, según lo que es cada sala (la cocina con su pan, su cuchillo y sus tarros; la
## biblioteca con libros apilados y pergaminos; el dormitorio con perfumes, joyeros y zapatos tirados; el
## taller con palas y sacos…). Son modelos reales de Zarek (ya van en el juego). Lo ligero tiene física
## (se coge, se lanza, se examina, se cae, se patea).
## GW_SIN=detalle lo quita; GW_VER_DETALLE=1 imprime cuántas cosas van en cada sala.

const O := "res://zarek/objetos/%s.glb"
# palabra del nombre de la sala → [lo que va encima, lo que va en el suelo]
const SALAS := [
	[["Cocina", "Antecocina", "Despensa"], ["coci_basic_bowl", "coci_old_spoon", "coci_old_teapot", "coci_sliced_bread", "coci_vintage_kettle", "coci_wooden_cutting_board", "obj_jar", "obj_garlic", "obj_cup_and_plate", "obj_wooden_plate", "obj_wooden_rolling_pin", "obj_classic_coffee_grinder", "obj_meat_cleaver", "obj_cereal_bread", "obj_brocal_quadra_jar", "obj_teapot_weathered_metal_teapo"], ["obj_sack_v1", "obj_sack_v2", "obj_ancient_clay_pots", "obj_dry_firewood"]],
	[["Comedor"], ["obj_candlestick", "obj_old_candelabra", "obj_tea_set", "obj_antique_silver_goblets_type__2", "obj_floral_vase", "obj_cup_and_plate", "obj_old_brass_candle_holder"], []],
	[["Salón", "Sala ", "Estar"], ["obj_book_stack", "obj_old_book", "obj_antique_clock", "obj_floral_vase", "obj_cracked_porcelain_vase", "obj_candle_holder", "ropa_folded_newspaper", "obj_cup_and_plate", "obj_old_pocket_watch", "obj_sheet_music", "obj_tea_set"], ["ropa_couch_pillow", "obj_firewood", "ropa_folded_newspaper"]],
	[["Biblioteca", "Archivo"], ["obj_old_books", "obj_stack_of_old_books", "obj_old_book_2", "obj_old_book_3", "obj_scroll", "obj_scroll_2", "obj_quill", "obj_inkwell_from_bell_rock_light", "obj_globe", "obj_hourglass", "obj_old_map_3d_model", "obj_museums_old_book_1767"], ["obj_stack_of_old_books", "obj_book_stack", "obj_old_books"]],
	[["Oficina", "Despacho"], ["obj_victorian_typewriter", "obj_fountain_pens", "obj_envelope", "obj_seal_and_letter", "obj_quill", "obj_old_book_4", "obj_hour_glass", "obj_pocket_watch", "obj_scroll"], ["obj_stack_of_old_books"]],
	[["habitación de Damian", "Habitación de Damian"], ["obj_wooden_toy_train", "obj_pecking_chicken_wooden_toy", "obj_teddy_bear_2", "obj_old_book_5", "obj_candlestick_2"], ["obj_wooden_toy_train", "ropa_old_shoes", "obj_teddy_bear_2"]],
	[["Habitación", "Dormitorio", "Cuarto"], ["obj_perfume_bottle", "obj_porcelain_perfume_bottle", "obj_oriental_perfume_bottle", "obj_jewelry_box_2", "obj_old_jewelry_box", "obj_kerosene_lamp", "obj_candlestick_2", "obj_old_bible", "obj_pocket_watch_model", "ropa_ladies_handbag_vol_1", "ropa_sunday_hat", "ropa_worn_leather_glove"], ["ropa_old_shoes", "ropa_boots", "ropa_shoes", "ropa_dress_shoe_left", "ropa_leather_bag"]],
	[["Guardarropa", "Ropero", "Vestidor"], ["ropa_sunday_hat", "ropa_bowler_hat", "ropa_worn_leather_glove", "ropa_ladies_handbag_vol_1", "ropa_leather_belt"], ["ropa_boots", "ropa_old_shoes", "ropa_dress_shoe_left", "ropa_hanger_pile", "ropa_leather_bag"]],
	[["Baño", "Aseo", "Lavadero"], ["obj_perfume_bottle", "obj_porcelain_perfume_bottle", "ropa_towel", "obj_jar"], ["ropa_towel"]],
	[["Buhardilla", "Almacén", "Trastero", "Desván"], ["obj_old_lantern", "obj_jar", "obj_birdcage_2", "obj_old_violin"], ["obj_sack_v1", "obj_sack_v2", "obj_ancient_clay_pots", "obj_birdcage", "obj_old_lantern", "ropa_hanger_pile", "obj_book_stack", "obj_dry_firewood", "obj_old_violin"]],
	[["Taller", "Instalaciones", "Sótano", "sótano", "mantenimiento"], ["obj_old_lantern", "obj_miners_oil_lamp", "obj_jar"], ["obj_old_shovel", "obj_pickaxe", "obj_dirty_shovel", "obj_sack_v1", "obj_dry_firewood", "ropa_old_dirty_boots"]],
	[["Pasillo", "Vestíbulo", "Recibidor"], ["obj_kerosene_lamp", "obj_candle_holder", "obj_flower_vase", "ropa_folded_newspaper"], ["s_paraguero", "ropa_boots", "ropa_old_dirty_boots"]],
]

const TUMBADOS := ["obj_dirty_shovel", "obj_pickaxe", "obj_old_violin", "ropa_hanger_pile", "obj_envelope"]
var juego: Node
var puestas := 0
var _rng := RandomNumberGenerator.new()
var _sitios: Array = []    # dónde ya hay algo puesto
var _cache := {}

func construir(j: Node) -> void:
	juego = j
	_rng.seed = 1977
	var vistas := {}
	var ver := OS.get_environment("GW_VER_DETALLE") != ""
	for s in juego.datos.get("suelos", []):
		var nombre := String(s["n"])
		if vistas.has(nombre) or s.get("ext", false):
			continue
		vistas[nombre] = true
		var cat := _catalogo(nombre)
		if cat.is_empty():
			continue
		var area := _area(s)
		var n_encima := clampi(int(area / 6.0), 2, 7)
		var n_suelo := clampi(int(area / 12.0), 1, 4) if not (cat[1] as Array).is_empty() else 0
		var hechas := 0
		for k in n_encima * 3:
			if hechas >= n_encima:
				break
			var p: Vector3 = juego.terror._encima_de_algo(nombre) if juego.terror else Vector3.INF
			if p == Vector3.INF or _cerca(p, 0.28):
				continue
			if _poner(String((cat[0] as Array)[_rng.randi_range(0, (cat[0] as Array).size() - 1)]), p):
				hechas += 1
		var en_suelo := 0
		if n_suelo > 0 and juego.terror:
			var ps: Array = juego.terror._sitios_pared(s, 0.3)
			ps.shuffle()
			for sp in ps:
				if en_suelo >= n_suelo:
					break
				if _cerca(sp[0], 0.6):
					continue
				if _poner(String((cat[1] as Array)[_rng.randi_range(0, (cat[1] as Array).size() - 1)]), sp[0]):
					en_suelo += 1
		if ver:
			print("  detalle %s: %d encima · %d en el suelo" % [nombre, hechas, en_suelo])
	print("GW detalle: %d cosas nuevas por la casa" % puestas)

func _catalogo(sala: String) -> Array:
	# lo más concreto primero (el cuarto de Damian antes que «Habitación»)
	for c in SALAS:
		for k in c[0]:
			if String(k) in sala:
				return [c[1], c[2]]
	return []

func _area(s: Dictionary) -> float:
	var a := 0.0
	var pts: Array = s["p"]
	for i in pts.size():
		var p: Array = pts[i]
		var q: Array = pts[(i + 1) % pts.size()]
		a += float(p[0]) * float(q[1]) - float(q[0]) * float(p[1])
	return absf(a) * 0.5

## ¿Se mete en algo que tapa (muros, suelos y techos, hojas de puerta: la capa del oído)? Con la caja del modelo
## girada como está (2-3 cm de margen, y sin tocar el suelo donde se apoya).
static func choca(n: Node3D) -> bool:
	var inv := n.global_transform.affine_inverse()
	var caja := AABB()
	var hay := false
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null:
			continue
		var c := (inv * g.global_transform) * g.mesh.get_aabb()
		caja = c if not hay else caja.merge(c)
		hay = true
	if not hay:
		return false
	var esc := n.global_transform.basis.get_scale()
	var tam := caja.size * esc - Vector3(0.05, 0.06, 0.05)
	if tam.x <= 0.0 or tam.y <= 0.0 or tam.z <= 0.0:
		return false
	var bx := BoxShape3D.new()
	bx.size = tam
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = bx
	var centro := n.global_transform * (caja.get_center() + Vector3(0, 0.015 / maxf(esc.y, 0.001), 0))
	q.transform = Transform3D(n.global_transform.basis.orthonormalized(), centro)
	q.collision_mask = GwOido.CAPA
	return not n.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## A menos de 1,1 m del centro de una puerta de la misma planta (su hueco y lo que barre la hoja).
func _junto_a_puerta(p: Vector3) -> bool:
	var pu = juego.get("puertas")
	if pu == null:
		return false
	for d in pu.puertas:
		var c: Vector3 = pu.centro(d)
		if absf(c.y - 1.1 - p.y) < 1.6 and Vector2(c.x - p.x, c.z - p.z).length() < 1.1:
			return true
	return false

func _cerca(p: Vector3, r: float) -> bool:
	if juego.lleno and juego.lleno.ocupado(p, r * 0.6):
		return true
	for q in _sitios:
		if (q as Vector3).distance_to(p) < r:
			return true
	return false

func _poner(modelo: String, p: Vector3) -> bool:
	var ruta := O % modelo
	if not ResourceLoader.exists(ruta):
		ruta = "res://zarek/muebles/%s.glb" % modelo
		if not ResourceLoader.exists(ruta):
			return false
	if not _cache.has(ruta):
		_cache[ruta] = load(ruta)
	# nunca en el hueco de una puerta (ni donde barre la hoja al abrirse), ni en la escalera, su pie o su rellano
	if _junto_a_puerta(p) or GwEscaleras.reservado(p):
		return false
	var n: Node3D = (_cache[ruta] as PackedScene).instantiate()
	juego.add_child(n)
	n.global_position = p + Vector3(0, 0.005, 0)
	if modelo in TUMBADOS:       # nada se tiene de pie de canto
		n.rotation.x = PI * 0.5
		var cj := GwOrden.de_nodo(n)
		if not cj.is_empty():
			n.global_position.y += p.y + 0.005 - (cj["m"] as AABB).position.y
	# que no se meta en un muro, una puerta o el techo (antes un paraguas abierto atravesaba una pared): se prueba el
	# giro al azar y, si choca, los cuatro giros a escuadra con las paredes; si ninguno vale, no se pone
	var giros := [_rng.randf_range(-PI, PI), 0.0, PI * 0.5, PI, PI * 1.5]
	var bien := false
	for g in giros:
		n.rotation.y = g
		if not choca(n) and (juego.orden == null or juego.orden.cabe(GwOrden.de_nodo(n))):
			bien = true
			break
	if not bien:
		n.queue_free()
		return false
	var tam := 0.0
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh:
			tam = maxf(tam, g.mesh.get_aabb().size.length())
		g.visibility_range_end = (9.0 if ZarekJuego.movil() else 14.0) + tam * 3.0
		g.layers = GwInterior.CAPA_MUEBLES | (GwInterior.CAPA_SOMBRA if tam > 0.7 else GwInterior.CAPA_SOMBRA_FINA)
		if tam < 0.35:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# sucio como todo lo demás (los sombreros blancos brillaban a oscuras)
		if g.mesh and OS.get_environment("GW_SIN_MUGRE") == "":
			for i in g.mesh.get_surface_count():
				var sm: Material = juego.interior.sucio(g.get_active_material(i), 1.0)
				if sm:
					g.set_surface_override_material(i, sm)
	_sitios.append(p)
	puestas += 1
	# lo que se puede coger: con física (se cae, se patea, se lanza, se examina)
	if juego.fisica and tam < 1.2:
		var m := modelo.to_lower()
		var son := "golpe_madera"
		var rompe := false
		if "book" in m or "bible" in m or "scroll" in m or "map" in m or "music" in m or "newspaper" in m or "letter" in m or "envelope" in m:
			son = "impacto_libro"
		elif "vase" in m or "perfume" in m or "jar" in m or "cup" in m or "porcelain" in m or "tea_set" in m or "goblet" in m or "pots" in m:
			son = "rotura_ceramica"
			rompe = not ("goblet" in m or "pots" in m)
		elif "lamp" in m or "lantern" in m or "candle" in m or "kettle" in m or "teapot" in m or "clock" in m or "watch" in m or "typewriter" in m or "globe" in m or "inkwell" in m or "shovel" in m or "pickaxe" in m or "cleaver" in m or "spoon" in m or "grinder" in m or "birdcage" in m or "pens" in m or "hourglass" in m or "hour_glass" in m:
			son = "impacto_metal"
		elif m.begins_with("ropa_") or "pillow" in m or "sack" in m or "teddy" in m or "towel" in m or "bread" in m or "garlic" in m:
			son = "impacto_tela"
		var kg := clampf(tam * tam * 6.0, 0.15, 9.0)
		if "typewriter" in m:
			kg = 9.0
		juego.fisica.hacer_suelto(n, son, rompe, kg)
		n.get_parent().set_meta("azar", true)
	n.set_meta("azar", true)
	if juego.orden:
		juego.orden.mete(n)
	return true
