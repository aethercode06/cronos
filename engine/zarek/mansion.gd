class_name ZarekMansion
extends Node3D
## La Mansión Varela (victoriana) y el bosque que la rodea, construidos a partir
## del plano de arquitecto (res://zarek/plano/plano.json). 1 celda = 3 m.
## Plantas: sótano (-1), baja (0), primer piso (1), ático (2).

const CELL := 2.4
const LEVEL_H := 4.2
const WALL_H := 4.0
## Cara de abajo del techo de las plantas baja y primera (la losa del techo va de 3,89 a 3,99 m sobre el suelo):
## lo que cuelga o se pega al techo empieza aquí; a WALL_H queda escondido dentro de la losa.
const TECHO_VISIBLE := WALL_H - 0.11
const WT := 0.25
const PLAN := "res://zarek/plano/plano.json"

## Capas de dibujo por planta (solo lo de dentro de la casa): la sombra de la linterna y de las lámparas solo
## calcula lo de su planta (con los muebles de las otras plantas el teléfono dibujaba ~20 % más cada fotograma).
## Estructura (muros, suelos, techos fusionados): bit 10 + planta + 1. Muebles y objetos: bit 14 + planta + 1
## (la luna no los usa: el tejado ya los tapa).
const CAPA_ESTRUCTURA := 10
const CAPA_MUEBLES := 14
const PLANTAS_TODAS := 0xFF << 10
const MUEBLES_TODAS := 0xF << 14

## Planta de una altura: el suelo de cada planta (su caja va 0,1 m por debajo) ya es de esa planta y el techo de
## la de abajo (a 3,94 m) sigue siendo de la de abajo.
static func planta_de(y: float) -> int:
	return clampi(floori((y + 0.15) / LEVEL_H), -1, 2)

## Capas de una pieza según lo que ocupa en altura: una chimenea que sube por tres plantas es de las tres.
static func capas_altura(y0: float, y1: float, muebles: bool) -> int:
	var lo := planta_de(y0 + 0.3)
	var hi := planta_de(y1 - 0.3)
	if hi < lo:
		lo = planta_de((y0 + y1) * 0.5)
		hi = lo
	var c := 0
	for pl in range(lo, hi + 1):
		c |= capa_muebles(pl) if muebles else capa_estructura(pl)
	return c

static func capa_estructura(planta: int) -> int:
	return 1 << (CAPA_ESTRUCTURA + clampi(planta, -1, 2) + 1)

static func capa_muebles(planta: int) -> int:
	return 1 << (CAPA_MUEBLES + clampi(planta, -1, 2) + 1)

## Lo que proyecta sombra para una luz de dentro de la casa en esa planta (y las de al lado si está junto a
## una escalera): todo lo que no es de otra planta ni de fuera.
static func mascara_planta(planta: int, vecinas := false) -> int:
	var m := (0xFFFFF & ~4) & ~PLANTAS_TODAS
	for pl in ([planta - 1, planta, planta + 1] if vecinas else [planta]):
		if pl >= -1 and pl <= 2:
			m |= capa_estructura(pl) | capa_muebles(pl)
	return m

var plan := {}
var quality := 2
var rooms: Array = []      # {name, type, level, rect(Rect2 en metros, xz), y, id}
var lamps: Array = []      # {node, light, bulb, pos, room, on, broken, base, flicker}
var doors: Array = []      # {pivot, shape, pos, open, locked, ang, target, base, snd}
var wardrobes: Array = []  # {pos, inside, yaw, tipo ('' armario, 'cama')}
var cristales: Array = []  # cristales rotos en el suelo (crujen al pisar)
var charcos: Array = []  # charcos (chapotean)
var seals: Array = []      # {node, pos, taken}
## Semilla de la partida: 0 = sitios fijos del plano (pruebas); otra = los objetos de la trampa, las pilas,
## las bengalas y los tablones cambian de sitio en cada partida.
var partida_seed := 0
var _sello_marcas: Array[Vector3] = []
var pickups: Array = []    # {node, pos, kind, taken, item}
var portals: Array = []    # {pos, to, text}
var fires: Array = []
var start_pos := Vector3.ZERO
var start_yaw := 0.0
var circle_pos := Vector3.ZERO
var radio_pos := Vector3.ZERO
var musicbox_pos := Vector3.ZERO
var front_door := Vector3.ZERO
var house_rect := Rect2()
var grounds_rect := Rect2()
var epicentro_room := -1
var swing: Node3D
var nav_region: NavigationRegion3D
var nav_ready := false
var _rng := RandomNumberGenerator.new()
## Botellas que se sustituyen por botellas de vidrio con física (cuántas hay en cada modelo).
const BOTELLAS := {"coti_wine_bottle": 1, "coti_glass_bottle": 1, "coti_small_bottle": 1, "coti_basic_bottle": 1, "wine_bottles_01": 4}
## Objetos sueltos con física y su masa en kg.
const FISICOS := {"vict_antique_chair": 7.0, "painted_wooden_chair_01": 6.0, "painted_wooden_chair_02": 7.0, "dining_chair_02": 7.0, "WoodenChair_01": 6.0,
	"folding_wooden_stool": 3.0, "painted_wooden_stool": 3.0, "wooden_stool_01": 3.0, "wooden_stool_02": 1.0, "pian_piano_stool_3d_scan": 6.0, "Rockingchair_01": 9.0,
	"side_table_01": 6.0, "side_table_tall_01": 5.0, "small_wooden_table_01": 8.0, "painted_wooden_nightstand": 10.0, "vict_small_antique_table_asset": 8.0,
	"wooden_bucket_01": 3.0, "wooden_bucket_02": 4.0, "wicker_basket_01": 1.0, "wicker_basket_02": 1.0, "wooden_crate_01": 6.0, "wooden_crate_02": 8.0,
	"vintage_suitcase": 6.0, "Ottoman_01": 9.0, "brass_pot_01": 2.0, "brass_pot_02": 1.5, "brass_pan_01": 1.0, "pot_enamel_01": 1.0, "jug_01": 1.0, "metal_jug": 1.0,
	"wooden_bowl_01": 0.5, "wooden_candlestick": 0.6, "vintage_oil_lamp": 1.5, "coti_simple_bookstack": 3.0, "vict_old_books___free_download": 2.5, "coti_12_old_books": 2.0,
	"book_encyclopedia_set_01": 4.0, "coti_bread_in_basket": 0.6, "wooden_cutting_board": 0.8, "carved_wooden_plate": 0.4, "brass_goblets": 0.6,
	"brass_vase_01": 1.0, "brass_vase_02": 1.0, "brass_vase_03": 1.0, "ceramic_vase_01": 1.5, "ceramic_vase_02": 1.5, "ceramic_vase_03": 1.5, "antique_ceramic_vase_01": 1.5,
	"tea_set_01": 2.0, "wine_barrel_01": 45.0, "jugu_rocking_horse": 6.0, "jugu_music_box_prop": 0.8, "marble_bust_01": 12.0, "coti_celestial_globe": 4.0,
	"coci_samovar": 4.0, "watering_can_metal_01": 1.0, "wooden_lantern_01": 1.2, "Lantern_01": 0.6, "food_apple_01": 0.15, "yellow_onion": 0.12, "lemon": 0.1,
	"sweet_potato": 0.15, "wooden_spoon": 0.1, "round_spectacles": 0.05, "coti_pocket_watch": 0.1, "vintage_pocket_watch": 0.1, "magnifying_glass_01": 0.2,
	"vict_cup___saucer": 0.3, "coti_typewriter": 9.0, "coti_three_candles_and_a_golden_c": 0.8, "brass_candleholders": 2.0, "mousetrap": 0.1}
## Modelos de Objaverse que vienen mirando de lado: giro para que miren a +Z como los demás.
## Plantas que mueve el viento: nombre → [flex, temblor].
const VEG_VIENTO := {"veg_3d_fern_01": [0.15, 0.02], "veg_cattail": [0.25, 0.01], "veg_cattail_plant": [0.25, 0.01],"fern_02": [0.15, 0.02], "shrub_02": [0.1, 0.02], "shrub_03": [0.1, 0.02], "shrub_04": [0.1, 0.02], "grass_medium_01": [0.3, 0.01],
	"grass_medium_02": [0.3, 0.01], "nettle_plant": [0.22, 0.015], "dandelion_01": [0.25, 0.01], "celandine_01": [0.22, 0.01]}
const GIRO := {"obj_pendulum_clock": -PI * 0.5, "obj_withered_wooden_crucifix": -PI * 0.5, "obj_wooden_cuckoo_clock": -PI * 0.5,
	"obj_teddy_bear_2": -PI * 0.5, "obj_old_violin": -PI * 0.5, "obj_biblical_scene_from_nurember": PI * 0.5, "obj_candle_wall_lamp": PI * 0.5, "ropa_towel_rail": -PI * 0.5}
## Objetos de pared o fijos: nunca sueltos con física.
const FIJOS := ["wall_clock", "cuckoo", "grandfather", "telescope", "floor_globe", "harp", "bible_on_stand", "brass_oil_lamp", "coat_rack", "pendulum", "note_stand", "ropa_hanger", "ropa_towel", "ropa_frosted", "ropa_wooden_tool", "frame", "crucifix", "cross", "deerhead", "cuckoo", "wall_lamp", "portrait", "biblical", "torment", "painting"]
const METAL_PAL := ["lamp", "candle", "kettle", "teapot", "anvil", "goblet", "lantern", "watch", "candelabra", "pickaxe", "shovel", "cleaver", "grinder", "samovar", "cutlery", "scoop", "pens", "inkwell", "hourglass", "hour_glass", "sphere"]

## Masa (kg) si el objeto va suelto con física; 0 si es fijo. Los objetos pequeños nuevos (obj_*) se calculan por tamaño.
func _masa_fisica(nombre: String) -> float:
	if FISICOS.has(nombre):
		return float(FISICOS[nombre])
	if not (nombre.begins_with("obj_") or nombre.begins_with("ropa_")) or not _props_info.has(nombre):
		return 0.0
	for f in FIJOS:
		if nombre.contains(f):
			return 0.0
	var t: Array = _props_info[nombre].tam
	var mx := maxf(float(t[0]), maxf(float(t[1]), float(t[2])))
	if mx > 0.62:
		return 0.0
	return clampf(float(t[0]) * float(t[1]) * float(t[2]) * 350.0, 0.15, 8.0)

func _es_metal(nombre: String) -> bool:
	if nombre in METALICOS:
		return true
	for k in METAL_PAL:
		if nombre.contains(k):
			return true
	return false

const METALICOS := ["brass_pot_01", "brass_pot_02", "brass_pan_01", "pot_enamel_01", "metal_jug", "brass_goblets", "brass_vase_01", "brass_vase_02", "brass_vase_03",
	"coci_samovar", "watering_can_metal_01", "brass_candleholders", "coti_typewriter", "Lantern_01"]

## Salas montadas a mano en ZarekDecorado: el decorado genérico no les añade nada al azar.
const SALAS_A_MANO := ["Salón con chimenea", "Comedor formal", "Cocina", "Vestíbulo y gran escalera", "Biblioteca", "Estudio del padre", "Dormitorio de los padres", "Cuarto de Damián", "Cuarto de niños", "Sala de música", "Salón de baile",
	"Sala de fumar y billar", "Sala de las mañanas", "Tocador de la madre", "Cuarto del hermano", "Baño", "Cuarto de huéspedes azul", "Sala de costura", "Cuarto de la institutriz", "Galería de retratos", "Cuarto de huéspedes", "Cuarto de lectura", "Pasillo principal", "Pasillo",
	"Despensa", "Antecocina", "Guardarropa", "Cuarto de servicio", "Cuarto de plancha",
	"Pasillo del sótano", "Galería de servicio", "Archivo", "Sala de calderas", "Cava de vinos", "Capilla de la madre",
	"Ático (vigas, baúles, muñecos tapados)", "Escondite de Damián niño", "Torre", "Mirador de la torre"]
var _house: Node3D
var _mat := {}
var _hole := {}

# ---------------- coordenadas ----------------
func lvl_y(level: int) -> float:
	return level * LEVEL_H

func cell_to_world(key: String, cx: float, cy: float) -> Vector3:
	var p: Dictionary = plan[key]
	var o: Array = p.get("origen", [0, 0])
	return Vector3((float(o[0]) + cx) * CELL, lvl_y(int(p.get("nivel", 0))), (float(o[1]) + cy) * CELL)

func level_of(y: float) -> int:
	return int(round(y / LEVEL_H))

func room_at(p: Vector3) -> int:
	var lv := level_of(p.y + 0.5)
	# una sala dentro de otra (el escondite de Damián niño dentro del ático): manda la más pequeña
	var mejor := -1
	var area := INF
	for r in rooms:
		if r.level == lv and r.type != "jardin" and (r.rect as Rect2).has_point(Vector2(p.x, p.z)):
			var a: float = (r.rect as Rect2).get_area()
			if a < area:
				area = a
				mejor = r.id
	return mejor

func room_name(p: Vector3) -> String:
	var id := room_at(p)
	if id < 0:
		if grounds_rect.has_point(Vector2(p.x, p.z)):
			return "los jardines"
		return "el bosque"
	return str(rooms[id].name).to_lower()

func inside_house(p: Vector3) -> bool:
	return room_at(p) >= 0

# ---------------- construcción ----------------
func build(q := 2) -> void:
	for paso in _pasos_build(q):
		(paso as Callable).call()

## Igual que build() pero cediendo un fotograma entre paso y paso: la pantalla de carga sigue viva (Android
## destruye la superficie si el juego se queda un minuto sin dibujar, como pasaba en el emulador).
## `progreso` recibe un número de 0 a 1.
func build_por_pasos(q := 2, progreso: Callable = Callable()) -> void:
	var pasos := _pasos_build(q)
	# la física se pausa mientras se construye: así la casa sale igual que construida de una vez (las consultas
	# de colisión del decorado no ven aún los cuerpos recién creados) y no se gasta tiempo moviéndolos
	PhysicsServer3D.set_active(false)
	for k in pasos.size():
		(pasos[k] as Callable).call()
		if progreso.is_valid():
			progreso.call(float(k + 1) / pasos.size())
		await get_tree().process_frame
	PhysicsServer3D.set_active(true)

func _pasos_build(q: int) -> Array:
	var t0 := Time.get_ticks_msec()
	return [
		func():
			quality = q
			_rng.seed = 1874
			var f := FileAccess.open(PLAN, FileAccess.READ)
			plan = JSON.parse_string(f.get_as_text())
			_materials()
			_tiempo("materiales", t0)
			nav_region = NavigationRegion3D.new()
			add_child(nav_region)
			_house = Node3D.new()
			nav_region.add_child(_house)
			_stairs_plan()
			_pasos_plan(),
		func(): _level("sotano"),
		func(): _level("baja"),
		func(): _level("alta"),
		func(): _level("atico"),
		func():
			_build_stairs()
			_roof()
			_portico()
			_decoracion_victoriana()
			_tablas_rotas()
			_miradores()
			_techo_rico()
			_frente_balcon()
			_ornatos_fachada()
			_abandono_exterior()
			_tiempo("casa", t0),
		func():
			_exterior()
			_entorno_casa()
			_tiempo("exterior", t0),
		func():
			_markers()
			if OS.get_environment("SIN_LUCES") == "": _iluminar_salas()
			_portals(),
		func():
			_decorate()
			_tiempo("decorado", t0),
		func(): _merge_static(),
		func():
			_optimizar()
			_tiempo("fusion", t0),
	]

func _tiempo(paso: String, t0: int) -> void:
	print("ZAREK paso %s hasta %d ms" % [paso, Time.get_ticks_msec() - t0])

func _optimizar() -> void:
	_oclusores()
	if ZarekJuego.movil():
		_rugosidad_minima()
	# los muebles y objetos de dentro van en la capa 2: la luna no calcula su sombra (el tejado ya la tapa);
	# la linterna y las lámparas sí
	var dentro := house_rect.grow(0.5)
	var por_planta := OS.get_environment("SIN_CAPAS_PLANTA") == ""
	for g in find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		var en_casa := dentro.has_point(Vector2(gi.global_position.x, gi.global_position.z)) or gi.global_position.y < -1.0
		# piezas sueltas hechas por código (platos, cubiertos, libros, botellas...): alcance según tamaño
		if gi.visibility_range_end <= 0.0 and gi.get_parent() is RigidBody3D:
			var lado := gi.get_aabb().size.length() * gi.global_transform.basis.get_scale().x
			gi.visibility_range_end = 8.0 if lado < 0.4 else (14.0 if lado < 1.0 else 24.0)
			gi.visibility_range_end_margin = 1.5
			if en_casa:
				gi.layers = capa_muebles(planta_de((gi.get_parent() as Node3D).global_position.y)) if por_planta else 2
			continue
		# muebles y objetos importados: según su tamaño, dejan de dibujarse de lejos (y los pequeños no dan sombra:
		# la sombra de una taza no se ve y cuesta lo mismo que la de un armario)
		if gi.owner != null and gi.visibility_range_end <= 0.0 and OS.get_environment("SIN_ALCANCE") == "":
			var raiz := gi.owner as Node3D
			if raiz and raiz.scene_file_path != "":
				var t := _prop_size(raiz.scene_file_path.get_file().get_basename()) * raiz.scale.abs().x
				var lado := maxf(t.x, maxf(t.y, t.z))
				if lado > 0.0 and lado < 2.2:
					gi.visibility_range_end = 9.0 if lado < 0.35 else (16.0 if lado < 0.9 else 26.0)
					gi.visibility_range_end_margin = 1.5
				if lado > 0.0 and lado < 0.3:
					gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if gi.owner != null and en_casa:
			gi.layers = capa_muebles(planta_de((gi.owner as Node3D).global_position.y if gi.owner is Node3D else gi.global_position.y)) if por_planta else 2
		elif not en_casa and (gi.owner != null or gi is MultiMeshInstance3D):
			gi.layers = 4
	# cada lámpara de dentro solo alumbra y solo calcula la sombra de lo de su planta (antes la luz de abajo
	# atravesaba el suelo y alumbraba por debajo los muebles del piso de arriba; y cada mueble sumaba luces de
	# otras plantas, que en el teléfono cuestan en cada píxel). Lo que queda en la capa 1 (puertas, Damián,
	# objetos sueltos) lo alumbran todas, como antes.
	if por_planta:
		for l in lamps:
			if int(l.room) < 0 or String(rooms[int(l.room)].type) == "jardin":
				continue
			var mascara := mascara_planta(int(rooms[int(l.room)].level), _sobre_escalera(l.pos, 3.0))
			for li in [l.light, l.get("relleno")]:
				if li is Light3D:
					(li as Light3D).shadow_caster_mask = mascara
					(li as Light3D).light_cull_mask = mascara
	for l in find_children("*", "Light3D", true, false):
		if not (l is DirectionalLight3D):
			(l as Light3D).distance_fade_enabled = true
			# las bombillas pequeñas se apagan antes con la distancia (menos luces por objeto en el móvil)
			(l as Light3D).distance_fade_begin = 14.0 if (l is OmniLight3D and ((l as OmniLight3D).omni_range < 8.0 or l.has_meta("relleno"))) else 22.0
			(l as Light3D).distance_fade_length = 6.0
			(l as Light3D).distance_fade_shadow = 12.0

# ---------------- materiales ----------------
func _plain(col: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m

func _tex_mat(img: Image, col: Color, rough: float, scale: float, normal := 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	img.generate_mipmaps()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = col
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(scale, scale, scale)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if normal > 0.0:
		var n: Image = img.duplicate()
		n.clear_mipmaps()
		n.convert(Image.FORMAT_RGBA8)
		n.bump_map_to_normal_map(3.0)
		n.generate_mipmaps()
		m.normal_enabled = true
		m.normal_texture = ImageTexture.create_from_image(n)
		m.normal_scale = normal
	return m

func _noise(freq: float, seed_v: int, oct := 4) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = freq
	n.fractal_octaves = oct
	return n

## Papel tapiz victoriano (damasco).
func _damask(base: Color, motif: Color, seed_v: int) -> Image:
	var s := 256
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var st := _noise(0.015, seed_v, 4)
	for y in s:
		for x in s:
			var u := float(x) / s * TAU * 2.0
			var v := float(y) / s * TAU * 2.0
			var d := sin(u) * sin(v * 0.5 + sin(u) * 0.8)
			var flower := smoothstep(0.55, 0.75, absf(d)) * 0.8 + smoothstep(0.9, 1.0, absf(cos(u * 0.5) * cos(v * 0.25))) * 0.4
			var c := base.lerp(motif, clampf(flower, 0.0, 1.0))
			if x % 128 < 2:
				c = c.lerp(motif, 0.5)
			var k := 0.78 + 0.32 * (st.get_noise_2d(x, y) * 0.5 + 0.5)
			img.set_pixel(x, y, Color(c.r * k, c.g * k, c.b * k))
	return img

func _planks(base: Color, w := 32) -> Image:
	var s := 256
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var g := _noise(0.02, 3)
	for y in s:
		var plank := y / w
		var off := (plank * 97) % s
		for x in s:
			var gx := float((x + off) % s)
			var gr := g.get_noise_2d(gx * 0.12, y * 3.0) * 0.5 + 0.5
			var k := (0.75 + 0.35 * gr) * (0.85 + 0.15 * float((plank * 37) % 5) / 4.0)
			if y % w < 1 or (x + off) % 128 < 1:
				k *= 0.4
			img.set_pixel(x, y, Color(base.r * k, base.g * k, base.b * k))
	return img

func _noise_img(base: Color, freq: float, amp: float, seed_v: int, sz := 128) -> Image:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var n := _noise(freq, seed_v, 5)
	for y in sz:
		for x in sz:
			var k := 1.0 + amp * n.get_noise_2d(x, y)
			img.set_pixel(x, y, Color(base.r * k, base.g * k, base.b * k))
	return img

func _siding(base: Color) -> Image:
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var n := _noise(0.05, 8)
	for y in s:
		for x in s:
			var k := 0.85 + 0.15 * n.get_noise_2d(x, y)
			if y % 16 >= 14:
				k *= 0.55
			img.set_pixel(x, y, Color(base.r * k, base.g * k, base.b * k))
	return img

func _checker() -> Image:
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var n := _noise(0.08, 5)
	for y in s:
		for x in s:
			var c := Color(0.75, 0.72, 0.66) if ((x / 32) + (y / 32)) % 2 == 0 else Color(0.12, 0.11, 0.11)
			var k := 0.9 + 0.12 * n.get_noise_2d(x, y)
			if x % 32 < 1 or y % 32 < 1:
				k *= 0.6
			img.set_pixel(x, y, Color(c.r * k, c.g * k, c.b * k))
	return img

func _stone(base: Color) -> Image:
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var n := _noise(0.09, 6)
	for y in s:
		var row := y / 24
		for x in s:
			var off := 20 if row % 2 else 0
			var k := 0.8 + 0.25 * n.get_noise_2d(x, y)
			if y % 24 < 2 or (x + off) % 40 < 2:
				k *= 0.45
			img.set_pixel(x, y, Color(base.r * k, base.g * k, base.b * k))
	return img

func _shingles() -> Image:
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var n := _noise(0.1, 9)
	for y in s:
		var row := y / 12
		for x in s:
			var off := 8 if row % 2 else 0
			var k := 0.75 + 0.25 * n.get_noise_2d(x, y)
			var fx := float((x + off) % 16) / 16.0
			if y % 12 > 9:
				k *= 0.5
			k *= 0.85 + 0.15 * sin(fx * PI)
			img.set_pixel(x, y, Color(0.2 * k, 0.17 * k, 0.2 * k))
	return img

## Material PBR con texturas fotográficas CC0 (ambientCG) de res://zarek/texturas/<id>/.
## escala = repeticiones por metro (proyección triplanar en coordenadas del mundo).
## Material de fachada (fachada.gdshader): sillería con churretes, base húmeda y manchas.
func _fachada_mat(id: String, escala: float, tinte: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://zarek/fachada.gdshader")
	var base := "res://zarek/texturas/%s/" % id
	m.set_shader_parameter("c_tex", load(base + "color.jpg"))
	m.set_shader_parameter("n_tex", load(base + "normal.jpg"))
	m.set_shader_parameter("r_tex", load(base + "rough.jpg"))
	if ResourceLoader.exists(base + "ao.jpg"):
		m.set_shader_parameter("ao_tex", load(base + "ao.jpg"))
	var nt := NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.seamless = true
	nt.generate_mipmaps = true
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.03
	fn.fractal_octaves = 4
	nt.noise = fn
	m.set_shader_parameter("ruido", nt)
	m.set_shader_parameter("escala", escala)
	m.set_shader_parameter("tinte", Vector3(tinte.r, tinte.g, tinte.b))
	return m

var _ruido_suelo: NoiseTexture2D
## Suelo exterior sin repetición visible (ver suelo.gdshader): base, manchas de una segunda capa y de una tercera.
func _suelo(a: String, b: String, c: String, escala: float, t1: Color, t2: Color, t3: Color, k2: float, k3: float) -> ShaderMaterial:
	if _ruido_suelo == null:
		_ruido_suelo = NoiseTexture2D.new()
		_ruido_suelo.width = 512
		_ruido_suelo.height = 512
		_ruido_suelo.seamless = true
		_ruido_suelo.generate_mipmaps = true
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.008
		fn.fractal_octaves = 5
		_ruido_suelo.noise = fn
	var m := ShaderMaterial.new()
	m.shader = load("res://zarek/suelo.gdshader")
	var capas := [[a, "1"], [b, "2"], [c, "3"]]
	for cp in capas:
		var base := "res://zarek/texturas/%s/" % cp[0]
		m.set_shader_parameter("c" + cp[1], load(base + "color.jpg"))
		if ResourceLoader.exists(base + "normal.jpg"):
			m.set_shader_parameter("n" + cp[1], load(base + "normal.jpg"))
		if ResourceLoader.exists(base + "height.jpg"):
			m.set_shader_parameter("h" + cp[1], load(base + "height.jpg"))
			if cp[1] == "1":
				m.set_shader_parameter("con_alturas", true)
				if ZarekJuego.movil():
					m.set_shader_parameter("max_pasos", 4.0)
					m.set_shader_parameter("dist_relieve", 7.0)
		if cp[1] == "1" and ResourceLoader.exists(base + "ao.jpg"):
			m.set_shader_parameter("a1", load(base + "ao.jpg"))
	if ResourceLoader.exists("res://zarek/texturas/%s/rough.jpg" % a):
		m.set_shader_parameter("r1", load("res://zarek/texturas/%s/rough.jpg" % a))
	m.set_shader_parameter("ruido", _ruido_suelo)
	m.set_shader_parameter("escala", escala)
	m.set_shader_parameter("tinte1", Vector3(t1.r, t1.g, t1.b))
	m.set_shader_parameter("tinte2", Vector3(t2.r, t2.g, t2.b))
	m.set_shader_parameter("tinte3", Vector3(t3.r, t3.g, t3.b))
	m.set_shader_parameter("cantidad2", k2)
	m.set_shader_parameter("cantidad3", k3)
	return m

func _pbr(id: String, escala: float, tinte := Color(1, 1, 1), rough_mul := 1.0, normal := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var base := "res://zarek/texturas/%s/" % id
	if ResourceLoader.exists(base + "color.jpg"):
		m.albedo_texture = load(base + "color.jpg")
	m.albedo_color = tinte
	if ResourceLoader.exists(base + "rough.jpg"):
		m.roughness_texture = load(base + "rough.jpg")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.roughness = rough_mul
	else:
		m.roughness = 0.8 * rough_mul
	if normal > 0.0 and ResourceLoader.exists(base + "normal.jpg"):
		m.normal_enabled = true
		m.normal_texture = load(base + "normal.jpg")
		m.normal_scale = normal
	if ResourceLoader.exists(base + "ao.jpg"):
		m.ao_enabled = true
		m.ao_texture = load(base + "ao.jpg")
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		m.ao_light_affect = 0.35
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3(escala, escala, escala)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

## Papel tapiz victoriano de rayas tono sobre tono con filete dorado.
func _rayas(base: Color, seed_v: int) -> Image:
	var sz := 512
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var nz := _noise(0.02, seed_v, 3)
	var fino := _noise(0.4, seed_v + 7, 1)
	var oro := Color(0.55, 0.45, 0.25)
	for y in sz:
		for x in sz:
			var t := x % 64
			var c := base
			if t >= 40:
				c = base.darkened(0.22)
			if t == 39 or t == 40 or t == 63 or t == 0:
				c = base.lerp(oro, 0.45)
			elif t == 51 or t == 52:
				c = base.lerp(oro, 0.2)
			var k := 1.0 + nz.get_noise_2d(x, y) * 0.12 + fino.get_noise_2d(x, y) * 0.05
			img.set_pixel(x, y, Color(c.r * k, c.g * k, c.b * k))
	return img

## Papel tapiz: rayas + desconchones y suciedad fotográficos encima (ambientCG Wallpaper001C).
func _papel(img: Image, tinte: Color) -> StandardMaterial3D:
	var m := _tex_mat(img, tinte, 0.9, 0.42, 0.0)
	var base := "res://zarek/texturas/Wallpaper001C/"
	if ResourceLoader.exists(base + "color.jpg"):
		m.detail_enabled = true
		m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		m.detail_albedo = load(base + "color.jpg")
		m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
		m.normal_enabled = true
		m.normal_texture = load(base + "normal.jpg")
		m.normal_scale = 1.0
		m.roughness_texture = load(base + "rough.jpg")
	return m

func _materials() -> void:
	var papers := [Color(0.27, 0.29, 0.25), Color(0.17, 0.24, 0.2), Color(0.2, 0.22, 0.28), Color(0.44, 0.38, 0.28)]
	for i in papers.size():
		_mat["papel%d" % i] = _papel(_rayas(papers[i], 30 + i), Color(1.15, 1.15, 1.15))
	# papeles propios de cada sala (tools/papeles/papeles.py): la textura ya viene envejecida
	for nom in ZarekHistoria.PAPEL.values():
		var ruta := "res://zarek/texturas/papeles/%s.jpg" % nom
		if not _mat.has("p_" + nom) and ResourceLoader.exists(ruta):
			var pm := _papel(Image.create(4, 4, false, Image.FORMAT_RGB8), Color(1.05, 1.05, 1.05))
			pm.albedo_texture = load(ruta)
			pm.normal_scale = 0.6
			pm.uv1_scale = Vector3(0.5, 0.5, 0.5)
			_mat["p_" + nom] = pm
	_mat["cortina"] = _pbr("Fabric085", 1.6, Color(0.16, 0.22, 0.2), 1.0, 1.4)
	_mat["cortina"].cull_mode = BaseMaterial3D.CULL_DISABLED
	var cristal := _plain(Color(0.2, 0.2, 0.17, 0.5), 0.35, 0.2)
	cristal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat["cristal"] = cristal
	var persa := StandardMaterial3D.new()
	if ResourceLoader.exists("res://zarek/texturas/alfombra_persa.jpg"):
		persa.albedo_texture = load("res://zarek/texturas/alfombra_persa.jpg")
	persa.albedo_color = Color(0.9, 0.85, 0.8)
	persa.roughness = 1.0
	_mat["persa"] = persa
	for nom in ["verde", "azul", "oro"]:
		var ruta := "res://zarek/texturas/alfombra_%s.jpg" % nom
		if ResourceLoader.exists(ruta):
			var am: StandardMaterial3D = persa.duplicate()
			am.albedo_texture = load(ruta)
			_mat["persa_" + nom] = am
	_mat["revestimiento"] = _pbr("Wood094", 0.6, Color(0.42, 0.4, 0.4), 0.7)
	_mat["parquet"] = _pbr("WoodFloor070", 0.45, Color(0.6, 0.66, 0.95), 0.8)
	_mat["baldosa"] = _pbr("Tiles140", 0.5, Color(1, 1, 1), 0.9)
	# suelos propios (ambientCG, CC0): damero de mármol, baldosa hidráulica, baldosa de piedra gastada, tablones viejos
	_mat["s_damero"] = _pbr("Tiles074", 0.4, Color(0.85, 0.85, 0.85), 0.6)
	_mat["s_hidraulica"] = _pbr("Tiles081", 0.5, Color(0.8, 0.8, 0.78), 0.8)
	_mat["s_cocina"] = _pbr("Tiles141", 0.45, Color(0.85, 0.84, 0.8), 0.9)
	_mat["s_tablones"] = _pbr("Wood080", 0.4, Color(0.75, 0.72, 0.68), 1.0)
	_mat["piedra"] = _pbr("Bricks108A", 0.4, Color(0.8, 0.78, 0.75), 1.0, 1.2)
	_mat["yeso"] = _pbr("Plaster007", 0.35, Color(0.85, 0.8, 0.72), 1.0)
	_mat["techo"] = _pbr("PaintedPlaster017", 0.3, Color(0.86, 0.8, 0.68), 1.0, 0.8)
	var laton := StandardMaterial3D.new()
	laton.albedo_color = Color(0.62, 0.48, 0.24)
	laton.metallic = 0.9
	laton.roughness = 0.38
	laton.metallic_specular = 0.6
	_mat["laton_viejo"] = laton
	_mat["fachada"] = _fachada_mat("TablasPintadas", 1.0 / 3.0, Color(1.0, 1.0, 1.0))
	_mat["fachada"].set_shader_parameter("suciedad", 1.5)
	_mat["fachada"].set_shader_parameter("alto_base", 2.6)
	var torre := ShaderMaterial.new()
	torre.shader = load("res://zarek/torre.gdshader")
	torre.set_shader_parameter("albedo_tex", load("res://zarek/texturas/TablasPintadas/color.jpg"))
	torre.set_shader_parameter("normal_tex", load("res://zarek/texturas/TablasPintadas/normal.jpg"))
	torre.set_shader_parameter("rough_tex", load("res://zarek/texturas/TablasPintadas/rough.jpg"))
	torre.set_shader_parameter("color", Vector3(0.7, 0.7, 0.7))
	_mat["fachada_torre"] = torre
	# molduras exteriores (marcos, cornisas, esquineras, pórtico): madera pintada de crema, sucia y gastada
	_mat["piedra_clara"] = _fachada_mat("Plaster007", 0.5, Color(0.5, 0.48, 0.44))
	_mat["piedra_clara"].set_shader_parameter("suciedad", 1.6)
	_mat["contraventana"] = _pbr("Wood049", 0.8, Color(0.16, 0.2, 0.17), 0.7)
	_mat["tejado"] = _fachada_mat("RoofingTiles013A", 0.5, Color(0.62, 0.64, 0.66))
	_mat["tejado"].set_shader_parameter("suciedad", 1.6)
	_mat["tejado"].set_shader_parameter("rugosidad_min", 0.82)
	_mat["tejado"].set_shader_parameter("especular", 0.15)
	_mat["cesped"] = _suelo("Ground037", "ScatteredLeaves009", "Ground110", 0.25, Color(0.5, 0.52, 0.42), Color(0.66, 0.62, 0.56), Color(0.75, 0.72, 0.68), 0.3, 0.2)
	_mat["bosque"] = _suelo("ScatteredLeaves009", "Ground085", "Ground037", 0.25, Color(0.7, 0.68, 0.62), Color(0.55, 0.5, 0.45), Color(0.48, 0.52, 0.4), 0.32, 0.28)
	_mat["tierra"] = _suelo("Ground110", "Ground085", "ScatteredLeaves009", 0.35, Color(0.85, 0.82, 0.78), Color(0.62, 0.56, 0.5), Color(0.66, 0.62, 0.56), 0.35, 0.15)
	_mat["agua"] = _plain(Color(0.03, 0.05, 0.07), 0.05, 0.3)
	_mat["barro"] = _pbr("Ground085", 0.35, Color(0.35, 0.3, 0.26), 0.6)
	_mat["ladrillo"] = _pbr("Bricks094", 0.55, Color(0.5, 0.4, 0.37), 1.0)
	_mat["terracota"] = _plain(Color(0.42, 0.22, 0.15), 0.9)
	_mat["madera_vieja"] = _pbr("Wood049", 0.5, Color(0.62, 0.57, 0.52), 0.9, 1.2)
	_mat["madera"] = _pbr("Wood066", 0.55, Color(0.66, 0.74, 1.0), 0.75)
	_mat["madera_clara"] = _pbr("WoodFloor043", 0.4, Color(0.9, 0.85, 0.8), 0.9)
	_mat["moldura"] = _pbr("Plaster007", 0.8, Color(0.78, 0.73, 0.64), 0.7)
	_mat["cimiento"] = _pbr("Bricks106A", 0.4, Color(0.46, 0.43, 0.39), 1.0)
	_mat["marco_ventana"] = _pbr("Plaster007", 0.8, Color(0.4, 0.38, 0.34), 1.0, 0.6)
	# sótano: muros de sillería ennegrecida, suelo de losas, túneles en roca viva, hierro oxidado
	_mat["muro_sotano"] = _pbr("Bricks106A", 0.42, Color(0.5, 0.46, 0.42), 1.0, 1.3)
	_mat["losa"] = _pbr("Rock030", 0.3, Color(0.75, 0.72, 0.68), 1.0, 1.2)
	_mat["roca"] = _pbr("Rock030", 0.35, Color(0.78, 0.74, 0.68), 1.0, 1.3)  # sin vetas horizontales: en los túneles largos hacían rayas en perspectiva
	_mat["hierro"] = _pbr("Metal063", 0.6, Color(0.42, 0.33, 0.27), 1.0, 1.0)
	_mat["hierro"].metallic = 0.6
	_mat["tablas"] = _pbr("Planks037A", 0.45, Color(1, 1, 1), 0.95)
	_mat["oscuro"] = _plain(Color(0.05, 0.04, 0.04), 0.8)
	_mat["tela_roja"] = _pbr("Fabric028", 1.2, Color(0.75, 0.2, 0.2), 1.0)
	_mat["tela_verde"] = _pbr("Fabric028", 1.2, Color(0.25, 0.5, 0.32), 1.0)
	_mat["sabana"] = _pbr("Fabric028", 1.5, Color(0.95, 0.92, 0.85), 1.0, 1.5)
	_mat["alfombra"] = _pbr("Fabric028", 0.8, Color(0.45, 0.3, 0.55), 1.0, 1.2)
	_mat["metal"] = _plain(Color(0.4, 0.36, 0.3), 0.35, 0.85)
	_mat["oro"] = _plain(Color(0.9, 0.66, 0.25), 0.3, 1.0)
	_mat["marmol"] = _pbr("Marble012", 0.4, Color(0.95, 0.93, 0.9), 0.5)
	_mat["vidrio"] = _plain(Color(0.07, 0.09, 0.12), 0.05, 0.6)
	var lit := _plain(Color(1.0, 0.75, 0.4), 0.4)
	lit.emission_enabled = true
	lit.emission = Color(1.0, 0.62, 0.28)
	lit.emission_energy_multiplier = 1.4
	_mat["ventana_luz"] = lit
	var vela_m := _plain(Color(0.25, 0.12, 0.05), 0.4)
	vela_m.emission_enabled = true
	vela_m.emission = Color(1.0, 0.5, 0.18)
	vela_m.emission_energy_multiplier = 0.45
	_mat["vela"] = vela_m
	var gold := _plain(Color(0.95, 0.7, 0.25), 0.3, 0.9)
	gold.emission_enabled = true
	gold.emission = Color(1.0, 0.65, 0.2)
	gold.emission_energy_multiplier = 1.6
	_mat["sello"] = gold
	var salt := _plain(Color(0.92, 0.92, 0.88), 0.9)
	salt.emission_enabled = true
	salt.emission = Color(0.6, 0.6, 0.58)
	salt.emission_energy_multiplier = 0.35
	_mat["sal"] = salt
	var fire := _plain(Color(1, 0.5, 0.15), 1.0)
	fire.emission_enabled = true
	fire.emission = Color(1.0, 0.45, 0.1)
	fire.emission_energy_multiplier = 3.5
	_mat["fuego"] = fire
	_mat["seto"] = _tex_mat(_noise_img(Color(0.09, 0.18, 0.08), 0.12, 0.45, 21), Color(1, 1, 1), 1.0, 0.5, 0.8)
	_mat["corteza"] = _pbr("Bark016", 0.8, Color(0.8, 0.75, 0.7), 1.0)
	_mat["pino"] = _plain(Color(0.07, 0.15, 0.09), 0.95)

# ---------------- primitivas ----------------
## Detector de superficies superpuestas (parpadeos): con ZFIGHT=1 se guardan todas las cajas que se crean.
var ZF_ON := OS.get_environment("ZFIGHT") != ""
var zf_cajas: Array = []
## (ZFIGHT=1) piezas de código que se fusionaron: ya no existen como nodo, pero siguen donde se pusieron
var zf_fusionadas := {}
var zf_idx := {}   # id de la pieza → su sitio en zf_cajas

## Censo de lo hecho por código (CENSO_CODIGO=1): quién pone cada caja o cilindro y cuánta superficie se ve. Sirve
## para ir cambiando por modelos de verdad lo que más se ve (el usuario: «nada hecho con código si se puede modelar»).
static var CENSO := OS.get_environment("CENSO_CODIGO") != ""
var censo := {}
func _censar(area: float, mi: Node3D) -> void:
	var st := get_stack()
	var quien := "?"
	for k in range(2, mini(st.size(), 6)):
		var f := String(st[k].function)
		if f in ["box", "cyl", "_panel_v", "_censar"]:
			continue
		quien = String(st[k].source).get_file().get_basename() + ":" + f
		break
	var dentro := house_rect.grow(1.0).has_point(Vector2(mi.global_position.x, mi.global_position.z)) if mi.is_inside_tree() else false
	var k2 := quien + (" [casa]" if dentro else " [fuera]")
	if not censo.has(k2):
		censo[k2] = [0, 0.0]
	censo[k2][0] += 1
	censo[k2][1] += area

func box(size: Vector3, pos: Vector3, mat: Material, collide := true, parent: Node3D = null, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else _house).add_child(mi)
	if CENSO:
		_censar(2.0 * (size.x * size.y + size.y * size.z + size.x * size.z), mi)
	if ZF_ON and mi.is_inside_tree():
		zf_idx[mi.get_instance_id()] = zf_cajas.size()
		zf_cajas.append([mi.global_transform, size, mat, mi, mi.get_instance_id()])
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

# ---------------- kit de la casa modelado en Blender (zarek/kit, hecho con tools/kit/kit_casa.py) ----------------
# El usuario: «nada hecho con código si se puede modelar». Las molduras, los marcos de las puertas y el armario-
# escondite son modelos de Blender; el código solo los coloca (y los estira a lo largo cuando son perfiles).
var _kit_cache := {}
func _kit_malla(nombre: String) -> Mesh:
	if _kit_cache.has(nombre):
		return _kit_cache[nombre]
	var m: Mesh = null
	var ruta := "res://zarek/kit/%s.glb" % nombre
	if ResourceLoader.exists(ruta):
		var n: Node = (load(ruta) as PackedScene).instantiate()
		for c in n.find_children("*", "MeshInstance3D", true, false):
			m = (c as MeshInstance3D).mesh
			break
		n.free()
	_kit_cache[nombre] = m
	return m

## Pone una pieza del kit con sus ejes en el mundo: ex = a lo largo (se estira con escala.x), ey = arriba de su
## perfil, ez = hacia fuera. mats: nombre del material del modelo → material de la casa ("*" = cualquiera).
## Si los ejes no forman una base diestra, se recorre X desde el otro extremo (la pieza no se ve del revés): el
## modelo ocupa en X de x0 a x1 (su caja) y al darle la vuelta sigue ocupando el mismo tramo (antes se suponía que
## todos medían de 0 a 1: los módulos de 0,8 m del arrimadero salían corridos un cuarto y las rosetas y plintos,
## que van centrados, casi un metro fuera de su sitio en las caras que salían al revés).
## Con `padre`, origen y ejes son relativos a ese nodo.
func kit(nombre: String, origen: Vector3, ex: Vector3, ey: Vector3, ez: Vector3, escala: Vector3, mats: Dictionary, sombra := false, padre: Node3D = null) -> MeshInstance3D:
	var malla := _kit_malla(nombre)
	if malla == null:
		return null
	var x := ex
	var o := origen
	if ex.dot(ey.cross(ez)) < 0.0:
		var ab := malla.get_aabb()
		x = -ex
		o = origen + ex * (escala.x * (ab.position.x + ab.end.x))
	var mi := MeshInstance3D.new()
	mi.mesh = malla
	for i in malla.get_surface_count():
		var mm := malla.surface_get_material(i)
		var nom := mm.resource_name if mm else ""
		if mats.has(nom):
			mi.set_surface_override_material(i, mats[nom])
		elif mats.has("*"):
			mi.set_surface_override_material(i, mats["*"])
	if not sombra:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if padre:
		padre.add_child(mi)
		mi.transform = Transform3D(Basis(x * escala.x, ey * escala.y, ez * escala.z), o)
	else:
		_house.add_child(mi)
		mi.global_transform = Transform3D(Basis(x * escala.x, ey * escala.y, ez * escala.z), o)
	return mi

## Pieza del kit derecha (sin girar) dentro de `padre`, con escala uniforme.
func kit_en(nombre: String, padre: Node3D, pos: Vector3, mats: Dictionary, escala := 1.0, sombra := false) -> MeshInstance3D:
	return kit(nombre, pos, Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.ONE * escala, mats, sombra, padre)

func cyl(r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, parent: Node3D = null, seg := 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = h
	cm.radial_segments = seg
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	(parent if parent else _house).add_child(mi)
	if CENSO:
		_censar(PI * (r_top + r_bot) * h + PI * (r_top * r_top + r_bot * r_bot), mi)
	if ZF_ON and mi.is_inside_tree():
		var dia := maxf(r_top, r_bot) * 2.0
		zf_idx[mi.get_instance_id()] = zf_cajas.size()
		zf_cajas.append([mi.global_transform, Vector3(dia, h, dia), mat, mi, mi.get_instance_id()])
	return mi

# ---------------- escaleras ----------------
## (casa a tamaño real, dic 2026) gran escalera en medio del vestíbulo: se ve al entrar desde el recibidor y sube
## hacia el norte; la de servicio va pegada al muro este de su sala y arranca junto a la puerta del pasillo de
## servicio; la del sótano baja hacia el sur, pegada al mismo muro, y llega a la cava.
var stairs_spec := [
	# 3 m de ancho (antes 4,8: una escalera de palacio en una casa de tamaño real); debajo, cerrada con tableros y
	# una puertecita: la alacena de la escalera, que es un escondite
	{"key": "baja", "r": [6.375, 5.6, 7.625, 8.0], "low": "s", "from": 0, "to": 1, "cerrar_debajo": true, "alacena": true},
	{"key": "baja", "r": [13.0, 4.8, 14.0, 7.2], "low": "n", "from": 0, "to": 1, "encajonada": true},
	{"key": "baja", "r": [13.0, 8.9, 14.0, 11.0], "low": "s", "from": -1, "to": 0, "cerrar_debajo": true},
]

## Escalera de la torre: de madera, de tramos rectos pegados a los muros oeste y sur (en L, con descansillo en la
## esquina), la misma en cada planta y una encima de otra, como en las torres de verdad. Se sube andando (sin USAR) y
## Damián también (la navegación la cruza). Debajo de la de la planta baja hay un hueco cerrado con puertecita: escondite.
## (antes eran dos escaleras de caracol que se subían con USAR: no encajaban con la casa y daban problemas)
const TORRE := {"key": "baja", "celdas": [0.0, 8.0, 3.0, 11.0], "plantas": [0, 1]}
const ESC_ANCHO := 1.7   # (con menos, la navegación —que deja 0,5 m a cada lado— no cabía y Damián no la usaba)
const ESC_HUELLA := 0.26   # (con 0,28 el rellano de llegada arriba quedaba tan estrecho que la navegación no pasaba)
const ESC_CONTRAHUELLA := 0.19
## Capa de choque de las paredes invisibles de los bordes de las escaleras (fuera de la navegación).
const CAPA_BORDE := 64
## Por escalera en L: {abajo, arriba, y0, ym, y1, t1, t2, rellano, hueco, xw, zs, run1, run2}. t1 y t2 son los
## tramos: {ini, fin} en el centro del ancho (ini abajo, fin arriba), «muro» (hacia dónde queda la pared) y n (peldaños).
## El primer tramo es corto (8 peldaños) para que al subirlo quede bien de alto bajo el techo; el segundo, largo,
## va entero bajo el hueco.
var escaleras_l: Array = []

func _plan_escaleras_l() -> void:
	escaleras_l.clear()
	var c: Array = TORRE.celdas
	var a := cell_to_world(TORRE.key, float(c[0]), float(c[1]))
	var b := cell_to_world(TORRE.key, float(c[2]), float(c[3]))
	var xw := a.x + 0.225   # cara de dentro del muro oeste (exterior, de 0,45 m)
	var zs := b.z - 0.225   # cara de dentro del muro sur (exterior)
	var w := ESC_ANCHO
	for nv in TORRE.plantas:
		var y0 := lvl_y(int(nv))
		var y1 := lvl_y(int(nv) + 1)
		var nt := int(round((y1 - y0) / ESC_CONTRAHUELLA))
		var n1 := int(round(nt * 0.36))
		var n2 := nt - n1
		var ym := y0 + (y1 - y0) * n1 / nt
		var run1 := n1 * ESC_HUELLA
		var run2 := n2 * ESC_HUELLA
		escaleras_l.append({
			"abajo": int(nv), "arriba": int(nv) + 1, "y0": y0, "ym": ym, "y1": y1, "xw": xw, "zs": zs, "run1": run1, "run2": run2,
			# tramo 1: junto al muro sur, sube hacia el oeste hasta el descansillo de la esquina
			"t1": {"ini": Vector3(xw + w + run1, y0, zs - w * 0.5), "fin": Vector3(xw + w, ym, zs - w * 0.5), "muro": Vector3(0, 0, 1), "n": n1},
			# tramo 2: junto al muro oeste, sube hacia el norte hasta la planta de arriba
			"t2": {"ini": Vector3(xw + w * 0.5, ym, zs - w), "fin": Vector3(xw + w * 0.5, y1, zs - w - run2), "muro": Vector3(-1, 0, 0), "n": n2},
			"rellano": Rect2(xw, zs - w, w, w),
			# hueco en el suelo de arriba: encima del tramo 2 y del descansillo (hasta el eje de los muros)
			"hueco": Rect2(a.x, zs - w - run2, xw + w - a.x, b.z - (zs - w - run2)),
		})

## Tramos de pared por donde pasa una escalera en L o su hueco en esta planta: [desde, hasta (m a lo largo del muro
## desde a), franja de alturas al principio (mín, máx) y al final (mín, máx), sobre el suelo de la planta; la franja
## sigue la inclinación del tramo]. Ahí no van el arrimadero ni las molduras horizontales que cortarían los peldaños
## o quedarían colgando sobre el hueco, ni ventanas.
func _cortes_escalera(a: Vector3, horiz: bool, level: int, para_ventana := false) -> Array:
	var out: Array = []
	if escaleras_l.is_empty() and stairs_spec.is_empty():
		return out
	var yl := lvl_y(level)
	# [horizontal, línea del muro, desde, hasta, altura del peldaño al principio, al final, bajo, sobre, lado de la
	# escalera (hacia dónde queda, visto desde el muro)]
	var segs: Array = []
	for e in escaleras_l:
		var xw: float = e.xw
		var zs: float = e.zs
		var w := ESC_ANCHO
		var run1: float = e.run1
		var run2: float = e.run2
		var h0: float = float(e.y0) - yl
		var hm: float = float(e.ym) - yl
		var h1: float = float(e.y1) - yl
		var z_sur := zs + 0.225     # eje del muro sur
		var x_oeste := xw - 0.225   # eje del muro oeste
		var al_n := Vector3(0, 0, -1)
		var al_e := Vector3(1, 0, 0)
		if int(e.abajo) == level:
			segs.append([true, z_sur, xw + w, xw + w + run1, hm, h0, 0.5, 1.25, al_n])
			segs.append([false, x_oeste, zs - w - run2, zs - w, h1, hm, 0.5, 1.25, al_e])
			segs.append([true, z_sur, x_oeste, xw + w, hm, hm, 0.35, 1.25, al_n])
			segs.append([false, x_oeste, zs - w, z_sur, hm, hm, 0.35, 1.25, al_e])
			# bajo el hueco del techo (la caja de la escalera) no hay cornisa ni riel de cuadros
			if not para_ventana:
				segs.append([true, z_sur, x_oeste, xw + w, WALL_H - 0.75, WALL_H - 0.75, 0.0, 1.75, al_n])
				segs.append([false, x_oeste, zs - w - run2, z_sur, WALL_H - 0.75, WALL_H - 0.75, 0.0, 1.75, al_e])
		if int(e.arriba) == level and not para_ventana:
			# sobre el hueco no hay suelo: nada pegado al suelo
			segs.append([true, z_sur, x_oeste, xw + w, 0.0, 0.0, 1.0, 1.4, al_n])
			segs.append([false, x_oeste, zs - w - run2, z_sur, 0.0, 0.0, 1.0, 1.4, al_e])
	# escaleras rectas: a lo largo del muro que tengan al lado y de los bordes del hueco que den a un muro
	for i in stairs_spec.size():
		var st: Dictionary = stairs_spec[i]
		if int(st.from) != level and int(st.to) != level:
			continue
		var ea := cell_to_world(st.key, st.r[0], st.r[1])
		var eb := cell_to_world(st.key, st.r[2], st.r[3])
		var low_south: bool = st.low == "s"
		var lo_z := eb.z if low_south else ea.z
		var hl := lvl_y(int(st.to)) - yl
		var za := minf(lo_z, ea.z if low_south else eb.z)
		var zb := maxf(lo_z, ea.z if low_south else eb.z)
		var ha := 0.0 if za == lo_z else hl
		var hb := hl if za == lo_z else 0.0
		if int(st.from) == level:
			var ma := _muros_abajo(i)
			for lado in [[float(ma.m_o), ea.x, Vector3(1, 0, 0)], [float(ma.m_e), eb.x, Vector3(-1, 0, 0)]]:
				if float(lado[0]) <= 0.0:
					continue
				segs.append([false, float(lado[1]), za, zb, ha, hb, 0.5, 1.25, lado[2]])
				if not para_ventana:
					segs.append([false, float(lado[1]), za, zb, WALL_H - 0.75, WALL_H - 0.75, 0.0, 1.75, lado[2]])
		if int(st.to) == level and not para_ventana:
			var mr := _muros_arriba(i)
			if mr.h_o:
				segs.append([false, ea.x, ea.z, eb.z, 0.0, 0.0, 1.0, 1.4, Vector3(1, 0, 0)])
			if mr.h_e:
				segs.append([false, eb.x, ea.z, eb.z, 0.0, 0.0, 1.0, 1.4, Vector3(-1, 0, 0)])
			if mr.h_f:
				segs.append([true, lo_z, ea.x, eb.x, 0.0, 0.0, 1.0, 1.4, Vector3(0, 0, -1) if low_south else Vector3(0, 0, 1)])
	for sg in segs:
		if bool(sg[0]) != horiz:
			continue
		if absf((a.z if horiz else a.x) - float(sg[1])) > 0.05:
			continue
		var base := a.x if horiz else a.z
		var d0 := float(sg[2]) - base
		var d1 := float(sg[3]) - base
		var u0 := maxf(d0, 0.0)
		var u1 := minf(d1, CELL)
		if u1 <= u0 + 0.01:
			continue
		var hu := func(u: float) -> float: return lerpf(float(sg[4]), float(sg[5]), (u - d0) / (d1 - d0))
		out.append([u0, u1, float(hu.call(u0)) - float(sg[6]), float(hu.call(u0)) + float(sg[7]), float(hu.call(u1)) - float(sg[6]), float(hu.call(u1)) + float(sg[7]), sg[8]])
	return out

## Grosor del muro que hay a lo largo de la línea p0-p1 en la planta `nivel` («fuera»: hacia dónde queda el otro
## lado), o 0 si no hay (la misma sala a los dos lados): se mira en tres puntos.
func _muro_lado(p0: Vector3, p1: Vector3, fuera: Vector3, nivel: int) -> float:
	var y := lvl_y(nivel) + 0.5
	var ext := false
	for k in [0.25, 0.5, 0.75]:
		var q := p0.lerp(p1, k)
		q.y = y
		var dentro := room_at(q - fuera * 0.35)
		var otra := room_at(q + fuera * 0.35)
		if dentro < 0 or otra == dentro:
			return 0.0
		if otra < 0 or String(rooms[otra].type) == "jardin":
			ext = true
	return 0.225 if ext else 0.125

## Muros a los lados de una escalera recta en su planta de abajo: {m_o, m_e} (grosor o 0). Se guarda la primera vez
## (cuando ya están hechas las salas de esa planta).
var _esc_abajo := {}
func _muros_abajo(i: int) -> Dictionary:
	if not _esc_abajo.has(i):
		var st: Dictionary = stairs_spec[i]
		var a := cell_to_world(st.key, st.r[0], st.r[1])
		var b := cell_to_world(st.key, st.r[2], st.r[3])
		_esc_abajo[i] = {"m_o": _muro_lado(Vector3(a.x, 0, a.z), Vector3(a.x, 0, b.z), Vector3(-1, 0, 0), int(st.from)),
			"m_e": _muro_lado(Vector3(b.x, 0, a.z), Vector3(b.x, 0, b.z), Vector3(1, 0, 0), int(st.from))}
	return _esc_abajo[i]

## ¿Qué bordes del hueco de una escalera recta dan a un muro en la planta de arriba? {h_o, h_e, h_f (el del fondo)}.
var _esc_arriba := {}
func _muros_arriba(i: int) -> Dictionary:
	if not _esc_arriba.has(i):
		var st: Dictionary = stairs_spec[i]
		var a := cell_to_world(st.key, st.r[0], st.r[1])
		var b := cell_to_world(st.key, st.r[2], st.r[3])
		var low_south: bool = st.low == "s"
		var lo_z := b.z if low_south else a.z
		_esc_arriba[i] = {"h_o": _muro_lado(Vector3(a.x, 0, a.z), Vector3(a.x, 0, b.z), Vector3(-1, 0, 0), int(st.to)) > 0.0,
			"h_e": _muro_lado(Vector3(b.x, 0, a.z), Vector3(b.x, 0, b.z), Vector3(1, 0, 0), int(st.to)) > 0.0,
			"h_f": _muro_lado(Vector3(a.x, 0, lo_z), Vector3(b.x, 0, lo_z), Vector3(0, 0, 1 if low_south else -1), int(st.to)) > 0.0}
	return _esc_arriba[i]

## Parte de [u0, u1] donde la función lineal (f0 en u0, f1 en u1) es menor que c (o mayor, si `mayor`).
func _donde_lineal(u0: float, u1: float, f0: float, f1: float, c: float, mayor: bool) -> Vector2:
	var g0 := (f0 - c) * (-1.0 if mayor else 1.0)
	var g1 := (f1 - c) * (-1.0 if mayor else 1.0)
	if g0 < 0.0 and g1 < 0.0:
		return Vector2(u0, u1)
	if g0 >= 0.0 and g1 >= 0.0:
		return Vector2(1.0, 0.0)
	var uc := u0 + (u1 - u0) * g0 / (g0 - g1)
	return Vector2(u0, uc) if g0 < 0.0 else Vector2(uc, u1)

## Lo que queda libre de [0, largo] quitando los cortes cuya franja pisa las alturas [hb, ht].
func _segs_libres(cortes: Array, hb: float, ht: float, largo: float) -> Array:
	var libres: Array = [[0.0, largo]]
	for c in cortes:
		# donde la franja del corte va de hmin(u) a hmax(u): pisa [hb, ht] si hmin < ht y hmax > hb
		var i1 := _donde_lineal(float(c[0]), float(c[1]), float(c[2]), float(c[4]), ht, false)
		var i2 := _donde_lineal(float(c[0]), float(c[1]), float(c[3]), float(c[5]), hb, true)
		var c0 := maxf(i1.x, i2.x)
		var c1 := minf(i1.y, i2.y)
		if c1 <= c0:
			continue
		var nx: Array = []
		for sg in libres:
			var u0: float = sg[0]
			var u1: float = sg[1]
			if c1 <= u0 or c0 >= u1:
				nx.append(sg)
				continue
			if c0 > u0 + 0.02:
				nx.append([u0, c0])
			if c1 < u1 - 0.02:
				nx.append([c1, u1])
		libres = nx
	return libres

## ¿Hay una escalera en esta sala? (para el mapa del diario)
func sala_con_escalera(r: Dictionary) -> bool:
	var rc: Rect2 = r.rect
	for e in escaleras_l:
		if int(r.level) in [int(e.abajo), int(e.arriba)] and rc.intersects(e.hueco):
			return true
	for st in stairs_spec:
		var a := cell_to_world(st.key, st.r[0], st.r[1])
		var b := cell_to_world(st.key, st.r[2], st.r[3])
		if int(r.level) in [int(st.from), int(st.to)] and rc.intersects(Rect2(a.x, a.z, b.x - a.x, b.z - a.z)):
			return true
	return false

func _stairs_plan() -> void:
	_plan_escaleras_l()
	for e in escaleras_l:
		var nivel: int = e.arriba
		if not _hole.has(nivel):
			_hole[nivel] = []
		_hole[nivel].append(e.hueco)
	for s in stairs_spec:
		var a := cell_to_world(s.key, s.r[0], s.r[1])
		var b := cell_to_world(s.key, s.r[2], s.r[3])
		var top_level: int = s.to
		if not _hole.has(top_level):
			_hole[top_level] = []
		_hole[top_level].append(Rect2(a.x, a.z, b.x - a.x, b.z - a.z))

## Zonas de escalera (con rellano a cada lado) donde no se puede poner nada.
func stair_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for st in stairs_spec:
		var a := cell_to_world(st.key, st.r[0], st.r[1])
		var b := cell_to_world(st.key, st.r[2], st.r[3])
		# la escalera y un rellano de 1,4 m en cada extremo (a lo largo de la escalera)
		out.append(Rect2(a.x - 0.3, a.z - 1.4, b.x - a.x + 0.6, b.z - a.z + 2.8))
	# escaleras en L de la torre: los dos tramos, el descansillo y 1,3 m libres al pie y al llegar arriba
	for e in escaleras_l:
		var xw: float = e.xw
		var zs: float = e.zs
		out.append(Rect2(xw, zs - ESC_ANCHO, ESC_ANCHO + float(e.run1) + 1.3, ESC_ANCHO))
		out.append(Rect2(xw, zs - ESC_ANCHO - float(e.run2) - 1.3, ESC_ANCHO, float(e.run2) + 1.3 + ESC_ANCHO))
	return out

# ---- escalera en L (torre) ----
func _sz(en_x: bool, largo: float, alto: float, ancho: float) -> Vector3:
	return Vector3(largo, alto, ancho) if en_x else Vector3(ancho, alto, largo)

## Base con el eje z a lo largo de `eje` (que puede ir inclinado) y el y hacia arriba, perpendicular a él.
func _base_eje(eje: Vector3) -> Basis:
	var z := eje.normalized()
	var x := Vector3.UP.cross(z).normalized()
	return Basis(x, z.cross(x), z)

## Caja alargada a lo largo de `eje` (size.z es el largo).
func _caja_eje(size: Vector3, pos: Vector3, eje: Vector3, mat: Material, collide := false, shadow := true) -> MeshInstance3D:
	var mi := box(size, pos, mat, collide, null, shadow)
	mi.basis = _base_eje(eje)
	return mi

## Cilindro de `a` a `b`.
func _cyl_eje(r: float, a: Vector3, b: Vector3, mat: Material, seg := 8) -> MeshInstance3D:
	var mi := cyl(r, r, a.distance_to(b), (a + b) * 0.5, mat, null, seg)
	var y := (b - a).normalized()
	var x := y.cross(Vector3.UP)
	x = (x if x.length() > 0.01 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x, y, x.cross(y))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## Triángulo con la cara de delante hacia `fuera` (en Godot la de delante es la que se ve en sentido horario).
func _tri_n(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, fuera: Vector3) -> void:
	if (b - a).cross(c - a).dot(fuera) > 0.0:
		st.add_vertex(a)
		st.add_vertex(c)
		st.add_vertex(b)
	else:
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)

func _quad_n(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, fuera: Vector3) -> void:
	_tri_n(st, a, b, c, fuera)
	_tri_n(st, a, c, d, fuera)

## Panel vertical de `grosor` entre p0 y p1 (en planta) que va de b0 a t0 (alturas) en p0 y de b1 a t1 en p1: los
## tabiques que cierran el hueco bajo un tramo y el arrimadero inclinado que acompaña a los peldaños.
func _panel_v(p0: Vector3, p1: Vector3, b0: float, t0: float, b1: float, t1: float, grosor: float, mat: Material, choca: bool) -> MeshInstance3D:
	var along := Vector3(p1.x - p0.x, 0, p1.z - p0.z).normalized()
	var nrm := Vector3(-along.z, 0, along.x)
	var h := nrm * (grosor * 0.5)
	var q := [Vector3(p0.x, b0, p0.z), Vector3(p1.x, b1, p1.z), Vector3(p1.x, t1, p1.z), Vector3(p0.x, t0, p0.z)]
	var f: Array[Vector3] = []
	var t: Array[Vector3] = []
	for v in q:
		f.append(v + h)
		t.append(v - h)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	_quad_n(st, f[0], f[1], f[2], f[3], nrm)
	_quad_n(st, t[0], t[1], t[2], t[3], -nrm)
	_quad_n(st, f[3], f[2], t[2], t[3], Vector3.UP)
	_quad_n(st, f[0], f[1], t[1], t[0], Vector3.DOWN)
	_quad_n(st, f[0], f[3], t[3], t[0], -along)
	_quad_n(st, f[1], f[2], t[2], t[1], along)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	_house.add_child(mi)
	if choca:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		if OS.get_environment("PANEL_CONVEXO") != "":
			var cp := ConvexPolygonShape3D.new()
			cp.points = PackedVector3Array(f + t)
			cs.shape = cp
		else:
			cs.shape = mi.mesh.create_trimesh_shape()
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

## Tabique de debajo de una escalera con la forma de `_panel_v` (mismos argumentos): el choque es el panel, que no se
## ve; lo que se ve son tablas machihembradas del kit por las dos caras, con la parte de arriba siguiendo la escalera.
func _panel_tablas(p0: Vector3, p1: Vector3, b0: float, t0: float, b1: float, t1: float, grosor: float) -> void:
	var mi := _panel_v(p0, p1, b0, t0, b1, t1, grosor, _mat.revestimiento, true)
	mi.visible = false
	mi.set_meta("dyn", true)
	var hz := Vector3(p1.x - p0.x, 0, p1.z - p0.z)
	var largo := hz.length()
	if largo < 0.05:
		return
	var d := hz / largo
	var nrm := Vector3(-d.z, 0, d.x)
	for sg: float in [-1.0, 1.0]:
		var cara := nrm * sg
		_enjuta(Vector3(p0.x, b0, p0.z) + cara * (grosor * 0.5), d, largo, t0 - b0, t1 - b1, cara)

## Tablas machihembradas (modelos del kit) en una cara vertical: de `p0` (abajo, al principio) a lo largo de `d`
## `largo` metros, con la parte de arriba a `h0` sobre p0 al principio y a `h1` al final; `fuera` = hacia dónde mira.
## Por columnas de 0,6 m: un rectángulo de tablas hasta la más baja de sus dos alturas y encima un triángulo.
func _enjuta(p0: Vector3, d: Vector3, largo: float, h0: float, h1: float, fuera: Vector3) -> void:
	var tablas := {"revestimiento": _mat.revestimiento}
	# base diestra (si no, kit() recorrería el modelo del revés): se va desde el otro extremo
	var al_derecho := d.dot(Vector3.UP.cross(fuera)) > 0.0
	var ex := d if al_derecho else -d
	var o0 := p0 if al_derecho else p0 + d * largo
	var ha := h0 if al_derecho else h1
	var hb := h1 if al_derecho else h0
	var n := maxi(1, int(ceil(largo / 0.6 - 0.05)))
	var wcol := largo / n
	for i in n:
		var hl := lerpf(ha, hb, float(i) / n)
		var hr := lerpf(ha, hb, float(i + 1) / n)
		var o := o0 + ex * (wcol * i)
		var bajo := minf(hl, hr)
		if bajo > 0.01:
			kit("tablas_machihembradas", o, ex, Vector3.UP, fuera, Vector3(wcol / 0.6, bajo, 1), tablas)
		var dif := absf(hr - hl)
		if dif > 0.005:
			kit("tablas_triangulo" if hr > hl else "tablas_triangulo_b", o + Vector3.UP * maxf(bajo, 0.0), ex, Vector3.UP, fuera, Vector3(wcol / 0.6, dif, 1), tablas)

## Un tramo recto: peldaños macizos con huella de madera clara que vuela un poco, alfombra con varillas de latón,
## zanca y balaustres torneados por cada lado abierto, pasamanos, techo inclinado por debajo, la rampa invisible por
## la que se anda y una pared invisible por cada lado abierto para no caerse. Contra la pared («muro», hacia dónde
## queda; Vector3.ZERO si los dos lados están abiertos): zanca, arrimadero y guardasilla inclinados.
## t: {ini, fin (centro del ancho, abajo y arriba), muro, ancho (opcional)}.
func _tramo_l(t: Dictionary, n: int) -> void:
	var ini: Vector3 = t.ini
	var fin: Vector3 = t.fin
	var muro: Vector3 = t.muro
	var hz := Vector3(fin.x - ini.x, 0, fin.z - ini.z)
	var run := hz.length()
	var d := hz / run
	var en_x := absf(d.x) > 0.5
	var lat := Vector3(-d.z, 0, d.x)
	var muro2: Vector3 = t.get("muro2", Vector3.ZERO)
	var abiertos: Array = [-muro] if muro != Vector3.ZERO else [lat, -lat]
	if muro2 != Vector3.ZERO:
		abiertos = []
	var w: float = float(t.get("ancho", ESC_ANCHO))
	var alto := fin.y - ini.y
	var rise := alto / n
	var dep := run / n
	var rail := func(s: float) -> float: return ini.y + 0.95 + alto * clampf(s / run, 0.0, 1.0)
	# peldaños, alfombra con su varilla de latón y balaustres: modelos del kit (tools/kit/kit_casa.py), estirados a
	# la huella, la tabica y el ancho de cada escalera (antes eran cajas y cilindros por código)
	var mad := {"madera": _mat.madera, "madera_clara": _mat.madera_clara, "*": _mat.madera}
	var alfm := {"alfombra": _mat.cortina, "laton": _mat.oro}
	var alf := minf(w * 0.58, 1.3)
	for i in n:
		var frente := ini + d * dep * i
		var y := ini.y + rise * (i + 1)
		kit("peldano", frente - lat * ((w - 0.06) * 0.5) + Vector3(0, y - rise - frente.y, 0), lat, Vector3.UP, -d, Vector3(w - 0.06, rise / 0.19, dep / 0.26), mad, true)
		kit("alfombra_peldano", frente - lat * (alf * 0.5) + Vector3(0, y - rise - frente.y, 0), lat, Vector3.UP, -d, Vector3(alf, rise / 0.19, dep / 0.26), alfm)
		# dos balaustres torneados por peldaño y lado abierto
		for ab in abiertos:
			for fx in [0.27, 0.73]:
				var sb: float = dep * (i + float(fx))
				var bp := ini + d * sb + (ab as Vector3) * (w * 0.5 - 0.06)
				var alto_b: float = float(rail.call(sb)) - y
				kit("balaustre", Vector3(bp.x, y, bp.z), d, Vector3.UP, d.cross(Vector3.UP), Vector3(1, alto_b, 1), mad, true)
	var dir3 := (fin - ini).normalized()
	var largo := ini.distance_to(fin)
	var mid := (ini + fin) * 0.5
	var bs := _base_eje(dir3)
	# techo inclinado por debajo
	_caja_eje(Vector3(w, 0.05, largo), mid + Vector3(0, -0.38, 0), dir3, _mat.revestimiento)
	# rampa invisible (por ella se anda y la cruza la navegación)
	var rampa := StaticBody3D.new()
	rampa.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(w, 0.1, largo)
	cs.shape = bx
	rampa.add_child(cs)
	_house.add_child(rampa)
	rampa.transform = Transform3D(bs, mid - bs.y * 0.05)
	for ab in abiertos:
		var av := ab as Vector3
		# zanca del lado abierto (los peldaños se apoyan en ella) y pasamanos de seta (modelos del kit)
		var z0 := mid - dir3 * ((largo + 0.2) * 0.5) + av * (w * 0.5 - 0.07) + Vector3(0, -0.13, 0) - bs.y * 0.2
		kit("zanca", z0, dir3, bs.y, av, Vector3(largo + 0.2, 1, 1), mad)
		var pa := av * (w * 0.5 - 0.06) + Vector3(0, 0.98, 0)
		kit("pasamanos", ini + pa - bs.y * 0.035, dir3, bs.y, av, Vector3(largo, 1, 1), mad, true)
		# pared invisible (con los extremos verticales: una caja inclinada asomaba por encima del descansillo y
		# cortaba el paso)
		# (en cajas rectas a tramos de 0,6 m: con un panel inclinado la navegación unía la planta de abajo con la de
		# arriba junto a la escalera de servicio)
		# Cuenta para la navegación (sin ella, mandaba a subir por el costado del primer peldaño). Con «bordes_nav»
		# falso, el primer metro va sin pared y el resto en su propia capa de choque (CAPA_BORDE), que la navegación
		# no mira: hizo falta con la partición de cuencas, que unía las plantas junto a la escalera de servicio.
		var bordes_nav: bool = t.get("bordes_nav", true)
		var pi_ := av * (w * 0.5 - 0.04)
		var nseg := maxi(1, int(ceil(run / 0.6)))
		for k in nseg:
			var s0 := run * k / nseg
			var s1 := run * (k + 1) / nseg
			var ya := ini.y + alto * s0 / run + 0.06
			var yb := ini.y + alto * s1 / run + 1.2
			if not bordes_nav and alto * s1 / run <= 1.0:
				continue
			var cpos := ini + d * ((s0 + s1) * 0.5) + pi_
			var mi_inv := box(_sz(en_x, s1 - s0 + 0.02, yb - ya, 0.08), Vector3(cpos.x, (ya + yb) * 0.5, cpos.z), _mat.madera, true)
			mi_inv.visible = false
			mi_inv.set_meta("dyn", true)
			if not bordes_nav:
				for c in mi_inv.get_children():
					if c is StaticBody3D:
						(c as StaticBody3D).collision_layer = CAPA_BORDE
	for mv in [muro, muro2]:
		var mu := mv as Vector3
		if mu == Vector3.ZERO:
			continue
		# zanca contra la pared (modelo), arrimadero inclinado (sigue al de la sala) y su guardasilla (perfil del kit)
		var zp := mid - dir3 * ((largo + 0.1) * 0.5) + mu * (w * 0.5) + Vector3(0, 0.12, 0) - bs.y * 0.15
		kit("zanca", zp, dir3, bs.y, -mu, Vector3(largo + 0.1, 0.75, 0.5), mad)
		_arrimadero_rampa(ini + mu * (w * 0.5) + Vector3(0, 0.2, 0), d, run, alto, -mu)
		kit("guardasilla", ini + mu * (w * 0.5 - 0.002) + Vector3(0, 1.075, 0), dir3, Vector3.UP, -mu, Vector3(largo, 1, 1), mad)

## Arrimadero inclinado de cuarterones de la pared de una escalera (modelo del kit: módulos de dos peldaños con los
## montantes verticales y los travesaños siguiendo la escalera). p0 = cara de la pared a la altura de la línea de los
## peldaños + 0,2; sube `alto` en `run` metros de planta a lo largo de `d`; `fuera` = hacia la escalera.
func _arrimadero_rampa(p0: Vector3, d: Vector3, run: float, alto: float, fuera: Vector3) -> void:
	const R := 0.52
	const H := 0.38
	var nmod := maxi(1, int(round(run / R)))
	var run_m := run / nmod
	var rise_m := alto / nmod
	var sx := run_m / R
	var mats := {"madera": _mat.madera, "revestimiento": _mat.revestimiento, "*": _mat.madera}
	# los ejes del modelo tienen que formar una base diestra (si no, kit() lo recorre del revés y la pendiente
	# saldría al contrario): con la pared a la otra mano se usa el módulo que baja, puesto desde arriba
	var sube := d.dot(Vector3.UP.cross(fuera)) > 0.0
	for k in nmod:
		if sube:
			var o := p0 + d * (run_m * k) + Vector3(0, rise_m * k, 0)
			kit("arrimadero_rampa", o, d + Vector3.UP * ((rise_m - H) / R / sx), Vector3.UP, fuera, Vector3(sx, 1, 1), mats)
		else:
			var o := p0 + d * (run_m * (nmod - k)) + Vector3(0, rise_m * (nmod - k), 0)
			kit("arrimadero_rampa_b", o, -d + Vector3.UP * ((H - rise_m) / R / sx), Vector3.UP, fuera, Vector3(sx, 1, 1), mats)

## Poste de arranque, de esquina o de llegada: cuadrado, con moldura y bola arriba (y una perilla colgando si
## baja de la planta).
func _poste_l(p: Vector3, y_pie: float, y_alto: float, colgante := false) -> void:
	# fuste con chaflanes y cuarterones, sombrerete y bola torneada (modelos del kit)
	var h := y_alto - y_pie
	var mad := {"*": _mat.madera}
	kit("poste_fuste", Vector3(p.x, y_pie, p.z), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(1, h, 1), mad, true)
	kit("poste_remate", Vector3(p.x, y_alto, p.z), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.ONE, mad, true)
	if colgante:
		kit("poste_colgante", Vector3(p.x, y_pie, p.z), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.ONE, mad)

## Barandilla recta de p0 a p1 en el borde del hueco (pasamano, zócalo, balaustres y pared invisible).
func _barandilla_l(p0: Vector3, p1: Vector3) -> void:
	var lg := p0.distance_to(p1)
	if lg < 0.1:
		return
	var md := (p0 + p1) * 0.5
	var eje := p1 - p0
	var en := eje.normalized()
	var mad := {"*": _mat.madera}
	# pasamanos de seta, larguero de abajo y balaustres torneados (modelos del kit)
	kit("pasamanos", p0 + Vector3(0, 0.945, 0), en, Vector3.UP, en.cross(Vector3.UP), Vector3(lg, 1, 1), mad, true)
	kit("zocalo_barandilla", p0, en, Vector3.UP, en.cross(Vector3.UP), Vector3(lg, 1, 1), mad)
	var nb := maxi(1, int(lg / 0.2))
	for i in nb:
		var bp := p0.lerp(p1, (i + 0.5) / nb)
		kit("balaustre", bp + Vector3(0, 0.06, 0), en, Vector3.UP, en.cross(Vector3.UP), Vector3(1, 0.885, 1), mad, true)
	var col := _caja_eje(Vector3(0.1, 1.1, lg), md + Vector3(0, 0.55, 0), eje, _mat.madera, true)
	col.visible = false
	col.set_meta("dyn", true)

func _build_escaleras_l() -> void:
	var w := ESC_ANCHO
	for e in escaleras_l:
		var t1: Dictionary = e.t1
		var t2: Dictionary = e.t2
		var xw: float = e.xw
		var zs: float = e.zs
		var y0: float = e.y0
		var ym: float = e.ym
		var y1: float = e.y1
		var ini1: Vector3 = t1.ini
		var fin2: Vector3 = t2.fin
		var encima := false   # ¿sale de un piso al que llega otra escalera en L? (entonces debajo está su hueco)
		var otra_arriba := false   # ¿sale otra escalera en L del piso al que llega esta?
		for o in escaleras_l:
			if int(o.arriba) == int(e.abajo):
				encima = true
			if int(o.abajo) == int(e.arriba):
				otra_arriba = true
		_tramo_l(t1, int(t1.n))
		_tramo_l(t2, int(t2.n))
		# descansillo de la esquina: plataforma maciza con huella y la alfombra que gira
		var rl: Rect2 = e.rellano
		var rc := rl.get_center()
		box(Vector3(rl.size.x, 0.3, rl.size.y), Vector3(rc.x, ym - 0.15, rc.y), _mat.madera, true)
		box(Vector3(rl.size.x - 0.01, 0.035, rl.size.y - 0.01), Vector3(rc.x, ym - 0.0175, rc.y), _mat.madera_clara, false, null, false)
		var ca := w * 0.29
		box(Vector3(xw + w - (rc.x - ca), 0.012, ca * 2.0), Vector3((rc.x - ca + xw + w) * 0.5, ym + 0.006, rc.y), _mat.cortina, false, null, false)
		box(Vector3(ca * 2.0, 0.012, (rc.y - ca) - (zs - w)), Vector3(rc.x, ym + 0.006, (zs - w + rc.y - ca) * 0.5), _mat.cortina, false, null, false)
		# arrimadero de cuarterones, zócalo y guardasilla del kit también en las dos paredes del descansillo
		var mad_l := {"madera": _mat.madera, "revestimiento": _mat.revestimiento, "*": _mat.madera}
		for par in [[Vector3(xw, ym, zs), Vector3(1, 0, 0), Vector3(0, 0, -1)], [Vector3(xw, ym, zs - w), Vector3(0, 0, 1), Vector3(1, 0, 0)]]:
			var base: Vector3 = par[0]
			var dir: Vector3 = par[1]
			var fuera: Vector3 = par[2]
			var nmod := maxi(1, int(round(w / 0.8)))
			for k in nmod:
				kit("arrimadero_110", base + dir * (w * k / nmod), dir, Vector3.UP, fuera, Vector3(w / nmod / 0.8, 1, 1), mad_l)
			kit("zocalo", base, dir, Vector3.UP, fuera, Vector3(w, 1, 1), mad_l)
			kit("guardasilla", base + Vector3(0, 1.095, 0), dir, Vector3.UP, fuera, Vector3(w, 1, 1), mad_l)
		# postes: de arranque, de la esquina del descansillo y de llegada (en la esquina del hueco)
		_poste_l(Vector3(ini1.x - 0.08, 0, zs - w + 0.06), y0, y0 + 1.2)
		_poste_l(Vector3(xw + w - 0.06, 0, zs - w + 0.06), ym - 0.45, ym + 1.2, true)
		_poste_l(Vector3(xw + w - 0.02, 0, fin2.z + 0.02), y1 - 0.4, y1 + 1.2, true)
		# barandilla en la planta de arriba a lo largo del hueco (hasta la otra escalera o hasta el muro)
		var z_fin := (zs - w) if otra_arriba else zs
		_barandilla_l(Vector3(xw + w + 0.05, y1, fin2.z + 0.1), Vector3(xw + w + 0.05, y1, z_fin - 0.02))
		# canto del suelo de arriba a lo largo del hueco
		box(Vector3(0.05, 0.22, z_fin - fin2.z), Vector3(xw + w - 0.03, y1 - 0.1, (fin2.z + z_fin) * 0.5), _mat.madera, false, null, false)
		# hueco cerrado bajo el primer tramo (tabiques de madera hasta la cara de abajo de la escalera)
		var s0: float = 0.3 * float(e.run1) / (ym - y0)
		_panel_tablas(Vector3(xw + w, 0, zs - w), Vector3(ini1.x - s0, 0, zs - w), y0, ym - 0.3, y0, y0 + 0.02, 0.05)
		if encima:
			# en el piso de arriba, bajo el primer tramo queda un hueco cerrado; el descansillo y el segundo
			# tramo van sobre el hueco de la escalera de abajo
			_panel_tablas(Vector3(xw + w, 0, zs), Vector3(xw + w, 0, zs - w), y0, ym - 0.3, y0, ym - 0.3, 0.05)
			continue
		# el frente del hueco, 0,75 m por dentro de la llegada (ahí el tramo ya pasa a más de 3 m: debajo queda un
		# rincón abierto junto a la ventana)
		var z_al := fin2.z + 0.75
		var alto_al := y1 - (z_al - fin2.z) * (y1 - ym) / float(e.run2) - 0.38
		_panel_tablas(Vector3(xw + w, 0, zs - w), Vector3(xw + w, 0, z_al), y0, ym - 0.3, y0, alto_al, 0.05)
		_alacena_escalera(xw, w, z_al, y0, alto_al)

## Frente del hueco bajo la escalera de la torre con una puertecita: escondite («en el hueco de la escalera»).
func _alacena_escalera(xw: float, w: float, z: float, y0: float, techo: float) -> void:
	var pw := 0.7
	var ph := 1.85
	var lado := (w - pw) * 0.5
	# el choque, en bloques invisibles; lo que se ve son tablas machihembradas, el marco y la puertecita de
	# cuarterones modelados en Blender (zarek/kit; antes eran cajas por código)
	var tabique: Array = []
	for k in [0, 1]:
		var cx := xw + lado * 0.5 if k == 0 else xw + w - lado * 0.5
		tabique.append(box(Vector3(lado, techo - y0, 0.06), Vector3(cx, y0 + (techo - y0) * 0.5, z), _mat.revestimiento, true))
	tabique.append(box(Vector3(pw, techo - y0 - ph, 0.06), Vector3(xw + w * 0.5, y0 + ph + (techo - y0 - ph) * 0.5, z), _mat.revestimiento, true))
	tabique.append(box(Vector3(pw - 0.02, ph - 0.02, 0.04), Vector3(xw + w * 0.5, y0 + ph * 0.5, z), _mat.madera, true))
	for b in tabique:
		(b as MeshInstance3D).visible = false
		(b as MeshInstance3D).set_meta("dyn", true)
	var tablas := {"revestimiento": _mat.revestimiento}
	for cara: float in [-1.0, 1.0]:
		for tramo in [[xw, lado, y0, techo - y0], [xw + w - lado, lado, y0, techo - y0], [xw + lado, pw, y0 + ph, techo - y0 - ph]]:
			var ancho: float = tramo[1]
			var alto: float = tramo[3]
			if ancho < 0.05 or alto < 0.05:
				continue
			var nmod := maxi(1, int(round(ancho / 0.6)))
			for k in nmod:
				var o := Vector3(float(tramo[0]) + ancho * k / nmod, float(tramo[2]), z + cara * 0.03)
				kit("tablas_machihembradas", o, Vector3.RIGHT, Vector3.UP, Vector3(0, 0, cara), Vector3(ancho / nmod / 0.6, alto, 1), tablas)
	_marco_puerta(Vector3(xw + w * 0.5, y0, z), true, pw, ph, 0.06, false)
	# la puertecita gira sobre su bisagra (en el canto de +X; vista desde la sala, a la izquierda) al meterse o
	# salir, como los armarios: cerrada con el giro a 0, se abre hacia la sala (−Z) con giro negativo («_izq»)
	var bis := Node3D.new()
	bis.name = "alacena_izq"
	bis.position = Vector3(xw + w * 0.5 + pw * 0.5 - 0.005, y0 + 0.004, z)
	bis.set_meta("dyn", true)
	_house.add_child(bis)
	kit("puerta_alacena", Vector3.ZERO, Vector3.LEFT, Vector3.UP, Vector3.FORWARD, Vector3((pw - 0.01) / 0.7, (ph - 0.01) / 1.85, 1),
		{"madera": _mat.madera, "revestimiento": _mat.revestimiento, "laton": _mat.oro, "negro": _mat.oscuro}, true, bis)
	wardrobes.append({"pos": Vector3(xw + w * 0.5, y0, z - 0.8), "inside": Vector3(xw + w * 0.5, y0, z + 0.5), "yaw": 0.0, "tipo": "escalera", "puertas": [bis]})

func _build_stairs() -> void:
	_build_escaleras_l()
	# escaleras rectas (la gran escalera del vestíbulo, la de servicio y la bajada al sótano): las mismas piezas que
	# la de la torre; contra un muro no llevan balaustres ni pasamanos por ese lado (antes se metían en la pared)
	for i in stairs_spec.size():
		var s: Dictionary = stairs_spec[i]
		var a := cell_to_world(s.key, s.r[0], s.r[1])
		var b := cell_to_world(s.key, s.r[2], s.r[3])
		var y0 := lvl_y(s.from)
		var y1 := lvl_y(s.to)
		var low_south: bool = s.low == "s"
		var lo_z := b.z if low_south else a.z
		var hi_z := a.z if low_south else b.z
		var sube := -1.0 if low_south else 1.0   # hacia dónde sube (en z)
		var steps := int((b.z - a.z) / 0.3)
		var ma := _muros_abajo(i)
		var mr := _muros_arriba(i)
		var x0 := a.x + float(ma.m_o)
		var x1 := b.x - float(ma.m_e)
		var muro := Vector3.ZERO
		if float(ma.m_o) > 0.0 and float(ma.m_e) <= 0.0:
			muro = Vector3(-1, 0, 0)
		elif float(ma.m_e) > 0.0 and float(ma.m_o) <= 0.0:
			muro = Vector3(1, 0, 0)
		var muro2 := Vector3.ZERO
		if s.get("encajonada", false) and muro != Vector3.ZERO:
			# escalera de servicio encajonada: un tabique de 12 cm por el lado abierto, del suelo al de arriba (como
			# las de verdad; con barandilla de balaustres, la navegación unía las dos plantas junto a ella)
			var xt := x1 - 0.06 if muro.x < 0.0 else x0 + 0.06
			var sala := room_at(Vector3(xt + (0.4 if muro.x < 0.0 else -0.4), y0 + 0.5, (lo_z + hi_z) * 0.5))
			var papel: Material = _mat[rooms[sala].paper] if sala >= 0 else _mat.yeso
			_panel_v(Vector3(xt, 0, lo_z), Vector3(xt, 0, hi_z), y0, y1 - 0.2, y0, y1 - 0.2, 0.12, papel, true)
			var fuera := 1.0 if muro.x < 0.0 else -1.0
			box(Vector3(0.03, 0.2, absf(hi_z - lo_z)), Vector3(xt + fuera * 0.075, y0 + 0.1, (lo_z + hi_z) * 0.5), _mat.madera, false, null, false)
			box(Vector3(0.04, 0.05, absf(hi_z - lo_z)), Vector3(xt + fuera * 0.08, y0 + 1.13, (lo_z + hi_z) * 0.5), _mat.madera, false, null, false)
			if muro.x < 0.0:
				x1 = xt - 0.06
			else:
				x0 = xt + 0.06
			muro2 = -muro
		var cx := (x0 + x1) * 0.5
		_tramo_l({"ini": Vector3(cx, y0, lo_z), "fin": Vector3(cx, y1, hi_z), "muro": muro, "muro2": muro2, "ancho": x1 - x0}, steps)
		if s.get("cerrar_debajo", false):
			# el hueco de debajo, cerrado con tableros como en las casas de verdad: abierto, desde la parte alta se veía
			# la tripa de la escalera como una vela oscura colgada del techo, y por debajo parecía que se podía pasar
			var techo_d := y1 - 0.45
			for lado in [[float(ma.m_o), x0 + 0.03], [float(ma.m_e), x1 - 0.03]]:
				if float(lado[0]) <= 0.0:
					_panel_tablas(Vector3(float(lado[1]), 0, lo_z), Vector3(float(lado[1]), 0, hi_z), y0, y0 + 0.05, y0, techo_d, 0.06)
			if s.get("alacena", false) and low_south:
				_alacena_escalera(x0, x1 - x0, hi_z + 0.03, y0, techo_d)
			else:
				_panel_tablas(Vector3(x0, 0, hi_z - sube * 0.03), Vector3(x1, 0, hi_z - sube * 0.03), y0, techo_d, y0, techo_d, 0.06)
		# postes de arranque en cada lado abierto
		for lado in [[float(ma.m_o), x0 + 0.06], [float(ma.m_e), x1 - 0.06]]:
			if float(lado[0]) <= 0.0 and muro2 == Vector3.ZERO:
				_poste_l(Vector3(float(lado[1]), 0, lo_z + sube * 0.08), y0, y0 + 1.2)
		# barandilla en la planta de arriba alrededor del hueco, salvo donde el borde da a un muro
		var fuera_f := Vector3(0, 0, -sube)
		var z_ar := hi_z - sube * 0.1
		var z_fondo := lo_z + fuera_f.z * 0.05
		if not mr.h_o:
			_barandilla_l(Vector3(a.x - 0.05, y1, z_ar), Vector3(a.x - 0.05, y1, z_fondo))
			_poste_l(Vector3(a.x, 0, hi_z - sube * 0.02), y1 - 0.4, y1 + 1.2, true)
		if not mr.h_e:
			_barandilla_l(Vector3(b.x + 0.05, y1, z_ar), Vector3(b.x + 0.05, y1, z_fondo))
			_poste_l(Vector3(b.x, 0, hi_z - sube * 0.02), y1 - 0.4, y1 + 1.2, true)
		if not mr.h_f:
			_barandilla_l(Vector3(a.x - 0.05, y1, z_fondo), Vector3(b.x + 0.05, y1, z_fondo))
			for xq in [a.x - 0.05, b.x + 0.05]:
				_poste_l(Vector3(xq, 0, z_fondo), y1, y1 + 1.2)

# ---------------- plantas ----------------
func _level(key: String) -> void:
	var p: Dictionary = plan[key]
	var level := int(p.nivel)
	var y := lvl_y(level)
	var o: Array = p.origen
	var zl: Array = p.zonas
	var edges := {}
	var paper_i := 0
	for z in zl:
		var name: String = z[0]
		var t: String = z[1]
		var r := Rect2((float(o[0]) + float(z[2])) * CELL, (float(o[1]) + float(z[3])) * CELL, float(z[4]) * CELL, float(z[5]) * CELL)
		var id := rooms.size()
		var paper := "papel%d" % (paper_i % 4)
		paper_i += 1
		if t == "servicio":
			paper = "yeso"
		if t in ["sotano", "agua"]:
			paper = "muro_sotano"
		if t in ["tunel", "roca"]:
			paper = "roca"
		if t == "epicentro":
			paper = "papel0"
		if level == 2 and t in ["servicio", "epicentro"]:
			paper = "tablas"
		if ZarekHistoria.PAPEL.has(name) and _mat.has("p_" + String(ZarekHistoria.PAPEL[name])):
			paper = "p_" + String(ZarekHistoria.PAPEL[name])
		rooms.append({"name": name, "type": t, "level": level, "rect": r, "y": y, "id": id, "paper": paper})
		if t == "epicentro" and level == 1:
			epicentro_room = id
		if level == 0 and t != "jardin":
			house_rect = r if house_rect.size == Vector2.ZERO else house_rect.merge(r)
		var fmat: Material = _mat.parquet
		if t in ["servicio", "pasillo"]:
			fmat = _mat.baldosa if level >= 0 else _mat.piedra
		if t in ["sotano", "agua"]:
			fmat = _mat.losa
		if t in ["tunel", "roca"]:
			fmat = _mat.roca
		if t == "jardin":
			fmat = _mat.madera_clara
		if level == 2 and t != "jardin":
			fmat = _mat.s_tablones
		if ZarekHistoria.SUELO.has(name):
			fmat = _mat[ZarekHistoria.SUELO[name]]
		for fr in _split_holes(r, _hole.get(level, [])):
			box(Vector3(fr.size.x, 0.2, fr.size.y), Vector3(fr.position.x + fr.size.x * 0.5, y - 0.1, fr.position.y + fr.size.y * 0.5), fmat, true, null, false)
		if t != "jardin" and level < 2:
			var ceil_mat: Material = _mat.techo if level >= 0 else (_mat.tablas if t in ["sotano", "agua"] else _mat.roca)
			for fr in _split_holes(r, _hole.get(level + 1, [])):
				box(Vector3(fr.size.x, 0.1, fr.size.y), Vector3(fr.position.x + fr.size.x * 0.5, y + WALL_H - 0.06, fr.position.y + fr.size.y * 0.5), ceil_mat, false, null, true)
		elif level == 2:
			box(Vector3(r.size.x, 0.15, r.size.y), Vector3(r.get_center().x, y + 3.3, r.get_center().y), _mat.tablas, false)
		if t == "jardin":
			continue
		for i in int(z[4]):
			for side in [0, int(z[5])]:
				var k := "h:%d:%d" % [int(z[2]) + i, int(z[3]) + side]
				edges[k] = edges.get(k, []) + [id]
		for j in int(z[5]):
			for side in [0, int(z[4])]:
				var k := "v:%d:%d" % [int(z[2]) + side, int(z[3]) + j]
				edges[k] = edges.get(k, []) + [id]
	var door_set := {}
	var cerrojo_de := {}
	for d in p.get("puertas", []):
		door_set["%s:%d:%d" % [d[0], int(d[1]), int(d[2])]] = true
		if (d as Array).size() > 3:
			cerrojo_de["%s:%d:%d" % [d[0], int(d[1]), int(d[2])]] = String(d[3])
	var gatera_set := {}
	for d in p.get("gateras", []):
		gatera_set["%s:%d:%d" % [d[0], int(d[1]), int(d[2])]] = true
	# las celdas de balcón también abren hueco
	var wall_h := WALL_H if level < 2 else 3.3
	# ventanas: hueco cada cuatro celdas de muro exterior (antes cada dos); las salas que se quedarían sin
	# ninguna recuperan la del centro de sus candidatas
	var ventana_ok := {}
	var cand_sala := {}
	# ni detrás de una chimenea (salía una ventana tapiada asomando por encima de la repisa)
	var chim: Array[Vector2] = []
	for mk in p.get("marcas", []):
		if String(mk[0]) == "chimenea":
			chim.append(Vector2(float(mk[1]), float(mk[2])))
	for k in edges:
		var pk: PackedStringArray = k.split(":")
		var ids0: Array = edges[k]
		var cen_k := Vector2(int(pk[1]) + 0.5, int(pk[2])) if pk[0] == "h" else Vector2(int(pk[1]), int(pk[2]) + 0.5)
		var junto_chimenea := false
		for cc in chim:
			if cen_k.distance_to(cc) < 1.05:
				junto_chimenea = true
		if junto_chimenea:
			continue
		var ak := Vector3((float(o[0]) + int(pk[1])) * CELL, y, (float(o[1]) + int(pk[2])) * CELL)
		var libre_v := _segs_libres(_cortes_escalera(ak, pk[0] == "h", level, true), 0.8, 3.0, CELL)
		var ventana_libre := false
		for sg in libre_v:
			if float(sg[0]) <= 0.3 and float(sg[1]) >= CELL - 0.3:
				ventana_libre = true
		if not ventana_libre:
			continue   # por ahí pasa la escalera: sin ventana
		if _unique(ids0).size() == 1 and level >= 0 and level < 2 and not door_set.has(k) and (int(pk[1]) + int(pk[2])) % 2 == 1 and rooms[ids0[0]].type != "tunel":
			cand_sala[ids0[0]] = cand_sala.get(ids0[0], []) + [k]
			if (int(pk[1]) + int(pk[2])) % 4 == 1:
				ventana_ok[k] = true
	for sala in cand_sala:
		var cs: Array = cand_sala[sala]
		var alguna := false
		for k in cs:
			if ventana_ok.has(k):
				alguna = true
		if not alguna:
			cs.sort()
			ventana_ok[cs[cs.size() / 2]] = true
	for k in edges:
		var parts: PackedStringArray = k.split(":")
		var horiz := parts[0] == "h"
		var cx := int(parts[1])
		var cy := int(parts[2])
		var ids: Array = edges[k]
		var a := Vector3((float(o[0]) + cx) * CELL, y, (float(o[1]) + cy) * CELL)
		var exterior := _unique(ids).size() == 1
		var room_a: Dictionary = rooms[ids[0]]
		var is_door := door_set.has(k)
		var window: bool = ventana_ok.has(k) and not gatera_set.has(k)
		var nd := doors.size()
		_con_cerrojo = cerrojo_de.has(k)
		_wall_unit(a, horiz, wall_h, _mat[room_a.paper], exterior, is_door, window, level, _unique(ids), gatera_set.has(k) and not is_door)
		if is_door and cerrojo_de.has(k) and doors.size() > nd:
			_cerrojo(doors[doors.size() - 1], String(cerrojo_de[k]))

func _unique(a: Array) -> Array:
	var out: Array = []
	for v in a:
		if not v in out:
			out.append(v)
	return out

func _split_holes(r: Rect2, holes: Array) -> Array:
	var out: Array = [r]
	for h in holes:
		var hr: Rect2 = h
		var nxt: Array = []
		for q in out:
			var qr: Rect2 = q
			if not qr.intersects(hr):
				nxt.append(qr)
				continue
			var i := qr.intersection(hr)
			if i.position.y > qr.position.y:
				nxt.append(Rect2(qr.position.x, qr.position.y, qr.size.x, i.position.y - qr.position.y))
			if i.end.y < qr.end.y:
				nxt.append(Rect2(qr.position.x, i.end.y, qr.size.x, qr.end.y - i.end.y))
			if i.position.x > qr.position.x:
				nxt.append(Rect2(qr.position.x, i.position.y, i.position.x - qr.position.x, i.size.y))
			if i.end.x < qr.end.x:
				nxt.append(Rect2(i.end.x, i.position.y, qr.end.x - i.end.x, i.size.y))
		out = nxt
	return out

func _wall_unit(a: Vector3, horiz: bool, h: float, mat: Material, exterior: bool, is_door: bool, window: bool, level: int, ids: Array, gatera := false) -> void:
	var len := CELL
	var center := a + (Vector3(len * 0.5, 0, 0) if horiz else Vector3(0, 0, len * 0.5))
	var along := Vector3(1, 0, 0) if horiz else Vector3(0, 0, 1)
	var thick := WT if not exterior else 0.45
	var pieces: Array = []
	if is_door:
		var gap := 1.5
		var dintel := 2.5
		if exterior and level == 0 and _es_entrada(center):
			gap = 2.1
			dintel = h
		pieces = [[0.0, (len - gap) * 0.5, 0.0, h], [(len + gap) * 0.5, len, 0.0, h], [(len - gap) * 0.5, (len + gap) * 0.5, dintel, h]]
	elif gatera:
		# gatera: hueco bajo de 0,8 × 1,25 m (agachada pasa Sofía; Damián, de 1,9 m, no cabe)
		pieces = [[0.0, (len - GATERA_W) * 0.5, 0.0, h], [(len + GATERA_W) * 0.5, len, 0.0, h], [(len - GATERA_W) * 0.5, (len + GATERA_W) * 0.5, GATERA_H, h]]
	elif window:
		# hueco de 1,6 × 2,0 m: exactamente el del cristal y el marco (sin franjas de muro dentro del recerco)
		pieces = [[0.0, 0.4, 0.0, h], [len - 0.4, len, 0.0, h], [0.4, len - 0.4, 0.0, 0.9], [0.4, len - 0.4, 2.9, h]]
	else:
		pieces = [[0.0, len, 0.0, h]]
	var inward := Vector3.ZERO
	if exterior:
		var r0: Dictionary = rooms[ids[0]]
		var rc: Vector2 = (r0.rect as Rect2).get_center()
		inward = Vector3(0, 0, signf(rc.y - a.z)) if horiz else Vector3(signf(rc.x - a.x), 0, 0)
	for pc in pieces:
		var l: float = pc[1] - pc[0]
		var hh: float = pc[3] - pc[2]
		if hh <= 0.01:
			continue
		var pos: Vector3 = a + along * (pc[0] + l * 0.5) + Vector3(0, pc[2] + hh * 0.5, 0)
		if exterior and level >= 0:
			var half := Vector3(l, hh, thick * 0.5) if horiz else Vector3(thick * 0.5, hh, l)
			box(half, pos + inward * thick * 0.25, mat, true)
			box(half, pos - inward * thick * 0.25, _mat.fachada, false)
			var fuera: Vector3 = a + along * (pc[0] + l * 0.5) - inward * (thick * 0.5 + 0.05)
			if level == 0 and pc[2] < 0.01:
				var zs := Vector3(l, 1.0, 0.12) if horiz else Vector3(0.12, 1.0, l)
				box(zs, fuera + Vector3(0, 0.3, 0), _mat.cimiento, false, null, false)
			if pc[2] < 0.01:
				var im := Vector3(l, 0.22, 0.1) if horiz else Vector3(0.1, 0.22, l)
				box(im, fuera + Vector3(0, -0.05 if level > 0 else 0.86, 0), _mat.piedra_clara, false, null, false)
		elif _unique(ids).size() >= 2:
			# muro entre dos salas: cada cara con el papel de su propia sala (antes las dos caras llevaban el de
			# una sola, y en la otra sala aparecía el papel de la vecina)
			var u := _unique(ids)
			var r0: Dictionary = rooms[u[0]]
			var r1: Dictionary = rooms[u[1]]
			var c0: Vector2 = (r0.rect as Rect2).get_center()
			var n0 := Vector3(0, 0, signf(c0.y - center.z)) if horiz else Vector3(signf(c0.x - center.x), 0, 0)
			var half := Vector3(l, hh, thick * 0.5) if horiz else Vector3(thick * 0.5, hh, l)
			box(half, pos + n0 * thick * 0.25, _mat[r0.paper], true)
			box(half, pos - n0 * thick * 0.25, _mat[r1.paper], false)
		else:
			box(Vector3(l, hh, thick) if horiz else Vector3(thick, hh, l), pos, mat, true)
	if gatera:
		_gatera(center, horiz, thick, level)
	# las celdas con puerta o gatera también llevan zócalo, arrimadero y molduras, cortados alrededor del hueco y su
	# marco (antes no llevaban nada y el zócalo se cortaba de golpe a medio metro de cada puerta)
	var corte_hueco: Array = []
	if is_door:
		var gap_p := 2.1 if (exterior and level == 0 and _es_entrada(center)) else 1.5
		var alto_p := h + 1.0 if (exterior and level == 0 and _es_entrada(center)) else 2.5 + 0.135
		var m0 := (len - gap_p) * 0.5 - MARCO_ANCHO - (0.2 if gap_p > 2.0 else 0.0)
		corte_hueco = [m0, len - m0, -1.0, alto_p, -1.0, alto_p, Vector3.ZERO]
	elif gatera:
		var m1 := (len - GATERA_W) * 0.5 - 0.03
		corte_hueco = [m1, len - m1, -1.0, GATERA_H + 0.03, -1.0, GATERA_H + 0.03, Vector3.ZERO]
	if level >= 0 and level < 2:
		# revestimiento interior: en los muros exteriores solo por la cara de dentro (antes atravesaba el muro y
		# asomaba por la fachada como una barandilla y una cornisa claras). Donde pasa una escalera o su hueco se
		# corta (ver _cortes_escalera); en un muro entre dos salas, solo por la cara de la escalera.
		var cortes := _cortes_escalera(a, horiz, level)
		if not corte_hueco.is_empty():
			cortes.append(corte_hueco)
		var por_caras := false
		for c in cortes:
			if (c[6] as Vector3) != Vector3.ZERO:
				por_caras = true
		if exterior:
			_molduras(a, horiz, h, window, thick, inward, cortes)
		elif not por_caras:
			_molduras(a, horiz, h, window, thick, Vector3.ZERO, cortes)
		else:
			var nc := Vector3(0, 0, 1) if horiz else Vector3(1, 0, 0)
			for cara in [nc, -nc]:
				var mis: Array = []
				for c in cortes:
					if (c[6] as Vector3) == Vector3.ZERO or (c[6] as Vector3).dot(cara) > 0.0:
						mis.append(c)
				_molduras(a, horiz, h, window, thick, cara, mis)
	if is_door:
		_door(center, horiz, level, ids, thick)
	if window:
		_window(center, horiz, thick, inward)

## Arrimadero con sus paneles, zócalo, guardasilla, riel de cuadros y cornisa de una celda de muro. `cara`: la cara
## donde van (Vector3.ZERO = las dos caras de un muro entre salas, de una pieza). Sin los tramos de `cortes`.
func _molduras(a: Vector3, horiz: bool, h: float, window: bool, thick: float, cara: Vector3, cortes: Array) -> void:
	var len := CELL
	var along := Vector3(1, 0, 0) if horiz else Vector3(0, 0, 1)
	var nrm := Vector3(0, 0, 1) if horiz else Vector3(1, 0, 0)
	var caras: Array = [cara] if cara != Vector3.ZERO else [nrm, -nrm]
	var rev_h := 1.1 if not window else 0.86
	var mad := {"madera": _mat.madera, "revestimiento": _mat.revestimiento, "*": _mat.madera}
	var yeso := {"*": _mat.moldura}
	for f: Vector3 in caras:
		# la pieza va pegada a la cara del muro (su trasera, en la cara; se ve solo por delante)
		var en_cara := a + f * (thick * 0.5)
		# arrimadero de cuarterones: módulos de unos 0,8 m que llenan cada tramo libre
		for sg in _segs_libres(cortes, 0.0, rev_h, len):
			var l2: float = float(sg[1]) - float(sg[0])
			if l2 < 0.12:
				continue
			var n := maxi(1, int(round(l2 / 0.8)))
			for k in n:
				# (el módulo mide 0,8 m: se estira a l2/n)
				kit("arrimadero_110" if not window else "arrimadero_086", en_cara + along * (float(sg[0]) + l2 * k / n), along, Vector3.UP, f, Vector3(l2 / n / 0.8, 1, 1), mad)
		# molduras corridas: [pieza, base, alto]; bajo una ventana no van la guardasilla (la tapa el alféizar)
		var corridas := [["zocalo", 0.0, 0.212], ["riel", h - 0.6425, 0.045]]
		if not window:
			corridas.append(["guardasilla", rev_h - 0.005, 0.07])
		for mol in corridas:
			for sg in _segs_libres(cortes, float(mol[1]), float(mol[1]) + float(mol[2]), len):
				var l2: float = float(sg[1]) - float(sg[0])
				if l2 > 0.04:
					kit(String(mol[0]), en_cara + along * float(sg[0]) + Vector3(0, float(mol[1]), 0), along, Vector3.UP, f, Vector3(l2, 1, 1), mad)
		# cornisa de yeso bajo el techo (el perfil cuelga de su origen, arriba): pegada a la cara de abajo de la losa
		# del techo (h − 0,11); más arriba quedaba medio perfil escondido dentro de la losa
		var tc := h - (WALL_H - TECHO_VISIBLE) - 0.002
		for sg in _segs_libres(cortes, tc - 0.26, tc, len):
			var l2: float = float(sg[1]) - float(sg[0])
			if l2 > 0.04:
				kit("cornisa", en_cara + along * float(sg[0]) + Vector3(0, tc, 0), along, Vector3.UP, f, Vector3(l2, 1, 1), yeso)

## Marco de una puerta o de un paso abierto, con piezas modeladas: tablas que forran los cantos del muro y el
## dintel (antes se veía el canto de la pared con su papel pintado), umbral, y por cada cara plintos abajo, molduras
## acanaladas a los lados y arriba, y rosetas en las esquinas. c = centro del hueco a ras de suelo.
const MARCO_ANCHO := 0.105
func _marco_puerta(c: Vector3, horiz: bool, gap: float, alto: float, grosor: float, umbral := true) -> void:
	var along := Vector3(1, 0, 0) if horiz else Vector3(0, 0, 1)
	var nrm := Vector3(0, 0, 1) if horiz else Vector3(1, 0, 0)
	var mad := {"*": _mat.madera}
	var fondo := grosor + 0.012
	for s: float in [-1.0, 1.0]:
		# jamba: su cara queda 4 mm por delante del canto del muro (la hoja de la puerta empieza 2 cm más allá)
		var o := c + along * (s * (gap * 0.5 + 0.014)) - nrm * (fondo * 0.5)
		kit("marco_tabla", o, Vector3.UP, nrm, -along * s, Vector3(alto, fondo, 1), mad)
	# dintel por debajo y umbral en el suelo
	kit("marco_tabla", c + Vector3(0, alto + 0.014, 0) - along * (gap * 0.5) - nrm * (fondo * 0.5), along, nrm, Vector3.DOWN, Vector3(gap, fondo, 1), mad)
	if umbral:
		kit("marco_tabla", c + Vector3(0, 0.002, 0) - along * (gap * 0.5 + 0.05) - nrm * (fondo * 0.5 + 0.06), along, nrm, Vector3.UP, Vector3(gap + 0.1, fondo + 0.12, 1), mad)
	for f: Vector3 in [nrm, -nrm]:
		var cara := c + f * (grosor * 0.5)
		for s: float in [-1.0, 1.0]:
			var fuera := along * s
			kit("marco_plinto", cara + fuera * (gap * 0.5 - 0.005), fuera, Vector3.UP, f, Vector3.ONE, mad)
			kit("marco_moldura", cara + fuera * (gap * 0.5) + Vector3(0, 0.255, 0), Vector3.UP, fuera, f, Vector3(alto - 0.265, 1, 1), mad)
			kit("marco_roseta", cara + fuera * (gap * 0.5 - 0.01) + Vector3(0, alto - 0.01, 0), fuera, Vector3.UP, f, Vector3.ONE, mad)
		kit("marco_moldura", cara - along * (gap * 0.5 - 0.01) + Vector3(0, alto + 0.005, 0), along, Vector3.UP, f, Vector3(gap - 0.02, 1, 1), mad)

const GATERA_W := 0.8
const GATERA_H := 1.25
var gateras: Array = []   # {pos, horiz}

## Marco de tablas rotas alrededor del hueco de una gatera y unos ladrillos sueltos en el suelo.
func _gatera(c: Vector3, horiz: bool, thick: float, level: int) -> void:
	var along := Vector3(1, 0, 0) if horiz else Vector3(0, 0, 1)
	var nrm := Vector3(0, 0, 1) if horiz else Vector3(1, 0, 0)
	var fondo := thick + 0.012
	var vieja := {"*": _mat.madera_vieja}
	for sg in [-1.0, 1.0]:
		kit("marco_tabla", c + along * (sg * (GATERA_W * 0.5 + 0.014)) - nrm * (fondo * 0.5), Vector3.UP, nrm, -along * sg, Vector3(GATERA_H, fondo, 1), vieja)
	kit("marco_tabla", c + Vector3(0, GATERA_H + 0.014, 0) - along * (GATERA_W * 0.5) - nrm * (fondo * 0.5), along, nrm, Vector3.DOWN, Vector3(GATERA_W, fondo, 1), vieja)
	# cascotes a los lados (sin choque: no estorban al pasar)
	var fuera := Vector3(0, 0, 1) if horiz else Vector3(1, 0, 0)
	for k in 3:
		var q := c + along * _rng.randf_range(-0.9, 0.9) + fuera * (_rng.randf_range(0.25, 0.6) * (1.0 if k % 2 == 0 else -1.0))
		if absf((q - c).dot(along)) < GATERA_W * 0.5 + 0.1:
			q += along * signf((q - c).dot(along) + 0.01) * 0.5
		var lad := box(Vector3(0.2, 0.06, 0.1), q + Vector3(0, 0.03, 0), _mat.piedra_clara, false, null, false)
		lad.rotation.y = _rng.randf() * TAU
	gateras.append({"pos": c, "horiz": horiz, "level": level})
	despejar.append(c)

var despejar: Array[Vector3] = []
var pasos_libres: Array = []   # [Rect2, y]: los caminos entre puertas que dejó libres el decorado

## ¿Cae un objeto de radio r en p sobre algún camino que tiene que quedar libre?
func en_paso(p: Vector3, r: float) -> bool:
	var a := Rect2(p.x - r, p.z - r, r * 2.0, r * 2.0)
	for c in pasos_libres:
		if absf(float(c[1]) - p.y) < 1.5 and (c[0] as Rect2).intersects(a):
			return true
	return false   # sitios que tienen que quedar libres de muebles (gateras, caída del conducto)

## ¿Hay a menos de dist algún sitio que debe quedar libre (gatera, caída del conducto)?
func despejado_cerca(p: Vector3, dist := 1.3) -> bool:
	for q in despejar:
		if absf(p.y - q.y) < 1.6 and Vector2(p.x - q.x, p.z - q.z).length() < dist:
			return true
	return false

func gatera_near(p: Vector3, dist := 1.3) -> Dictionary:
	for g in gateras:
		if absf(p.y - (g.pos as Vector3).y) < 1.6 and Vector2(p.x - g.pos.x, p.z - g.pos.z).length() < dist:
			return g
	return {}

## Puerta con cerrojo echado por un lado (N, S, E, O): desde ese lado se descorre y queda un atajo para siempre;
## desde el otro no se abre. Damián la revienta si llega por el lado malo.
func _cerrojo(d: Dictionary, lado: String) -> void:
	var n := Vector3.ZERO
	match lado:
		"N": n = Vector3(0, 0, -1)
		"S": n = Vector3(0, 0, 1)
		"E": n = Vector3(1, 0, 0)
		_: n = Vector3(-1, 0, 0)
	d["cerrojo"] = n
	d["echado"] = true
	if d.open:
		d.open = false
		d.ang = 0.0
		d.target = 0.0
		(d.shape as CollisionShape3D).disabled = false
		(d.pivot as Node3D).rotation.y = d.base
	# el cerrojo de hierro, en la cara del lado bueno, junto al tirador
	var gap: float = d.gap
	var cara := 1.0
	var local_n: Vector3 = (d.pivot as Node3D).global_transform.basis.inverse() * n
	if local_n.z < 0.0:
		cara = -1.0
	var b := box(Vector3(0.22, 0.05, 0.03), Vector3(gap - 0.2, 1.32, 0.055 * cara), _mat.metal, false, d.pivot, false)
	b.set_meta("dyn", true)
	var guia := box(Vector3(0.06, 0.09, 0.04), Vector3(gap - 0.05, 1.32, 0.06 * cara), _mat.metal, false, d.pivot, false)
	guia.set_meta("dyn", true)
	d["cerrojo_nodo"] = b

## ¿Está p en el lado del cerrojo de la puerta d?
func lado_cerrojo(d: Dictionary, p: Vector3) -> bool:
	var n: Vector3 = d.get("cerrojo", Vector3.ZERO)
	return (p - (d.pos as Vector3)).dot(n) > 0.0

func descorrer(d: Dictionary) -> void:
	d["echado"] = false
	if d.has("cerrojo_nodo") and is_instance_valid(d.cerrojo_nodo):
		(d.cerrojo_nodo as Node3D).position.x -= 0.12

## Dirección de la luz de la luna (debe coincidir con la DirectionalLight del juego: rotación -38°, -55°).
const LUNA := Vector3(0.645, -0.616, -0.452)
const LUNA_H := Vector3(0.819, 0, -0.574)
var _mat_haz: StandardMaterial3D
var _mat_mancha: StandardMaterial3D

## Luz de luna que entra por una ventana: mancha con la forma de los cristales en el suelo y un haz tenue en el aire.
## Son mallas sin sombreado con mezcla aditiva: se ven igual en todos los móviles y no gastan luces.
func _haz_luna(c: Vector3, horiz: bool, inward: Vector3) -> void:
	if _mat_mancha == null:
		var img := Image.create(64, 96, false, Image.FORMAT_RGBA8)
		for y in 96:
			for x in 64:
				var u := x / 63.0
				var v := y / 95.0
				var marco := absf(u - 0.5) < 0.035 or absf(v - 0.35) < 0.03 or u < 0.05 or u > 0.95 or v < 0.04 or v > 0.96
				var borde := minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
				var a := 0.0 if marco else clampf(borde * 9.0, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		img.generate_mipmaps()
		_mat_mancha = StandardMaterial3D.new()
		_mat_mancha.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_mancha.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_mancha.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat_mancha.albedo_texture = ImageTexture.create_from_image(img)
		_mat_mancha.albedo_color = Color(0.3, 0.36, 0.5, 0.32)
		_mat_mancha.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_haz = StandardMaterial3D.new()
		_mat_haz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_haz.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_haz.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat_haz.vertex_color_use_as_albedo = true
		_mat_haz.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_haz.disable_receive_shadows = true
	var eje: Vector3 = Vector3(1, 0, 0) if horiz else Vector3(0, 0, 1)
	var suelo := c.y + 0.015
	var esq := func(lado: float, h: float) -> Vector3:
		return c + eje * lado * 0.78 + inward * 0.05 + Vector3(0, h, 0)
	var al_suelo := func(p: Vector3) -> Vector3:
		var t := (p.y - suelo) / -LUNA.y
		return p + LUNA * t
	var w0: Vector3 = esq.call(-1.0, 0.92)
	var w1: Vector3 = esq.call(1.0, 0.92)
	var w2: Vector3 = esq.call(1.0, 2.88)
	var w3: Vector3 = esq.call(-1.0, 2.88)
	var f0: Vector3 = al_suelo.call(w0)
	var f1: Vector3 = al_suelo.call(w1)
	var f2: Vector3 = al_suelo.call(w2)
	var f3: Vector3 = al_suelo.call(w3)
	# mancha en el suelo (v = 0 abajo de la ventana)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q := [f0, f1, f2, f3]
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uv[i])
		st.set_normal(Vector3.UP)
		st.add_vertex(q[i])
	var mm := MeshInstance3D.new()
	mm.mesh = st.commit()
	mm.material_override = _mat_mancha
	mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mm.set_meta("dyn", true)
	_house.add_child(mm)
	# haz: cuatro caras de la ventana a la mancha, que se apagan hacia el suelo
	var sh := SurfaceTool.new()
	sh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cw := Color(0.16, 0.2, 0.32, 1.0) * 0.32
	var cf := Color(0, 0, 0, 0)
	for cara in [[w0, w1, f1, f0], [w3, w2, f2, f3], [w0, w3, f3, f0], [w1, w2, f2, f1]]:
		var cs := [cw, cw, cf, cf]
		for i in [0, 1, 2, 0, 2, 3]:
			sh.set_color(cs[i])
			sh.add_vertex(cara[i])
	var hm := MeshInstance3D.new()
	hm.mesh = sh.commit()
	hm.material_override = _mat_haz
	hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hm.set_meta("dyn", true)
	_house.add_child(hm)

## Centros de todas las ventanas (para que cuadros y muebles altos no las tapen).
var ventanas: Array[Vector3] = []

func ventana_cerca(p: Vector3, radio: float) -> bool:
	for v in ventanas:
		if absf(v.y - p.y) < 2.0 and Vector2(v.x - p.x, v.z - p.z).length() < radio:
			return true
	return false

var crujidos: Array = []      # tablones rotos que crujen al pisarlos (ZarekTerror)
var montaplatos: Array = []
var montaplatos_dir: Array = []
var munecas: Array = []        # muñecas de porcelana (ZarekAstucia: los ojos de la madre)
var velas_capilla: Array = []
var ventanas_info: Array = []  # {c, horiz, inward}: para tapiar algunas con tablas
func _window(c: Vector3, horiz: bool, thick: float, inward: Vector3) -> void:
	ventanas.append(c)
	ventanas_info.append({"c": c, "horiz": horiz, "inward": inward, "thick": thick})
	if level_of(c.y + 0.3) >= 0 and Vector3(LUNA_H.x, 0, LUNA_H.z).dot(inward) > 0.25:
		_haz_luna(c, horiz, inward)
	var lit := _rng.randf() < 0.04
	var glass := Vector3(1.6, 2.0, 0.04) if horiz else Vector3(0.04, 2.0, 1.6)
	# el cristal choca (un bloque invisible); lo que se ve es la ventana modelada en Blender (zarek/kit): cerco,
	# vierteaguas y dos hojas de guillotina de seis cristales; por dentro, jambas, repisa y marco como el de las
	# puertas; por fuera, el recerco de piedra con su dintel, clave, alféizar y ménsulas, el frontón o la cornisa,
	# las contraventanas de lamas y, en las tapiadas, tablas viejas clavadas (antes, todo cajas por código)
	var vidrio := box(glass, c + Vector3(0, 1.9, 0), _mat.cristal, true, null, false)
	vidrio.visible = false
	vidrio.set_meta("dyn", true)
	var ej: Vector3 = Vector3(1, 0, 0) if horiz else Vector3(0, 0, 1)
	var hueco := c + Vector3(0, 0.9, 0)
	kit("ventana_hojas", hueco, ej, Vector3.UP, inward, Vector3.ONE, {"marco": _mat.marco_ventana, "cristal": _mat.ventana_luz if lit else _mat.cristal})
	var mad := {"*": _mat.madera}
	var dentro_cara := c + inward * (thick * 0.5)
	var fondo := thick * 0.5 - 0.06
	# jambas y dintel del hueco por dentro (desde el cerco hasta la cara del muro)
	for sj: float in [-1.0, 1.0]:
		kit("marco_tabla", hueco + ej * (sj * 0.814) + inward * 0.06, Vector3.UP, inward, -ej * sj, Vector3(2.0, fondo + 0.004, 1), mad)
	kit("marco_tabla", hueco + Vector3(0, 2.014, 0) - ej * 0.8 + inward * 0.06, ej, inward, Vector3.DOWN, Vector3(1.6, fondo + 0.004, 1), mad)
	# repisa con su moldura, y marco con plintos… no: con rosetas arriba y las molduras apoyadas en la repisa
	kit("alfeizar_dentro", dentro_cara + Vector3(0, 0.9, 0) - ej * 0.95, ej, Vector3.UP, inward, Vector3(1.9, 1, 1), mad)
	for sj: float in [-1.0, 1.0]:
		var fu := ej * sj
		kit("marco_moldura", dentro_cara + fu * 0.8 + Vector3(0, 0.9, 0), Vector3.UP, fu, inward, Vector3(1.99, 1, 1), mad)
		kit("marco_roseta", dentro_cara + fu * 0.79 + Vector3(0, 2.89, 0), fu, Vector3.UP, inward, Vector3.ONE, mad)
	kit("marco_moldura", dentro_cara - ej * 0.79 + Vector3(0, 2.905, 0), ej, Vector3.UP, inward, Vector3(1.58, 1, 1), mad)
	# por fuera: el recerco de piedra en la cara de la fachada
	var nivel := level_of(c.y + 0.3)
	var pc: Material = _mat.piedra_clara
	var en_fachada := c - inward * (thick * 0.5)
	kit("ventana_piedra_baja" if nivel == 0 else "ventana_piedra_alta", en_fachada + Vector3(0, 0.9, 0), ej, Vector3.UP, -inward, Vector3.ONE, {"*": pc})
	var fuera := -inward * (thick * 0.5 + 0.03)
	# abandono: algunas ventanas tapiadas con tablas clavadas
	if _rng.randf() < 0.22:
		for k in 3:
			var giro_t := _rng.randf_range(-0.35, 0.35)
			kit("tabla_vieja", c + fuera - inward * 0.02 + Vector3(0, 1.3 + k * 0.6, 0), ej.rotated(-inward, giro_t), Vector3.UP.rotated(-inward, giro_t), -inward, Vector3.ONE, {"madera_vieja": _mat.madera_vieja, "hierro": _mat.hierro})
	for sj: float in [-1.0, 1.0]:
		var estado := _rng.randf()
		if estado < 0.12:
			continue  # contraventana que se perdió
		var pos_cv := c + ej * sj * 1.5 + fuera + Vector3(0, 1.9, 0)
		var giro_c := 0.0
		if estado < 0.3:
			# descolgada de un gozne: torcida y caída
			giro_c = sj * _rng.randf_range(0.2, 0.45)
			pos_cv.y -= 0.25
		kit("contraventana", pos_cv, ej.rotated(-inward, giro_c), Vector3.UP.rotated(-inward, giro_c), -inward, Vector3.ONE, {"*": _mat.contraventana})
	# cortinas pesadas con pliegues, barra y galería
	var eje: Vector3 = Vector3(1, 0, 0) if horiz else Vector3(0, 0, 1)
	var dentro: Vector3 = c + inward * (thick * 0.5 + 0.13)
	# cortinas reales con pliegues (Objaverse, CC-BY): pesadas de terciopelo del color de la sala, o de tela
	# floral vieja en algunos dormitorios, y a veces un visillo de tul detrás que tamiza la luz de la luna
	var sala := room_at(dentro + Vector3(0, 0.5, 0))
	var nombre_sala := String(rooms[sala].name) if sala >= 0 else ""
	var t_sala := String(rooms[sala].type) if sala >= 0 else ""
	var giro := 0.0 if horiz else PI * 0.5
	var floral := t_sala == "dormitorio" and (sala % 3) == 0
	var hecho := false
	# sitio libre a cada lado de la ventana hasta la pared de la esquina (en las salas pequeñas a tamaño real, una
	# cortina de 2,6 m junto a una esquina se metía en la otra pared: lo vio la auditoría en la ropa blanca)
	var media_libre := 99.0
	if sala >= 0:
		var rsl: Rect2 = rooms[sala].rect
		if horiz:
			media_libre = minf(dentro.x - rsl.position.x, rsl.end.x - dentro.x) - 0.28
		else:
			media_libre = minf(dentro.z - rsl.position.y, rsl.end.y - dentro.z) - 0.28
	var ancho_k := clampf(media_libre / 1.3, 0.0, 1.0)
	# una ventana junto al hueco de una escalera no lleva cortinas (colgarían dentro del hueco, sobre los peldaños)
	var franja := Rect2(dentro.x - 1.3, dentro.z - 0.3, 2.6, 0.6) if horiz else Rect2(dentro.x - 0.3, dentro.z - 1.3, 0.6, 2.6)
	for hr in _hole.get(level_of(c.y + 0.5), []):
		if (hr as Rect2).intersects(franja):
			hecho = true
	if ancho_k < 0.62:
		hecho = true  # no cabe una cortina: la ventana se queda sin ella
	if hecho:
		pass
	elif floral:
		for s2 in [-1.0, 1.0]:
			var pf := _prop("cortina_floral", dentro + eje * s2 * 0.8 * ancho_k, giro, 1.0, false)
			if pf:
				pf.scale = Vector3(0.3 * ancho_k, 1.07, 0.6)
				hecho = true
		if hecho:
			box(Vector3(2.5 * ancho_k, 0.035, 0.035) if horiz else Vector3(0.035, 0.035, 2.5 * ancho_k), dentro + Vector3(0, 3.12, 0), _mat.laton_viejo, false, null, false)
	else:
		var pg := _prop("cortina_gris", dentro, giro, 1.0, false)
		if pg:
			pg.scale = Vector3(0.78 * ancho_k, 1.07, 0.6)
			var tela := _tela_cortina(String(ZarekHistoria.CORTINA.get(nombre_sala, ["salvia", "botella", "marino", "mostaza", "gris", "crema"][(sala if sala >= 0 else 0) % 6])))
			for g in pg.find_children("*", "MeshInstance3D", true, false):
				(g as MeshInstance3D).material_override = tela
			hecho = true
	# (los visillos de tul rotos se veían como papel recortado: quitados)
	if false and (sala % 2) == 0:
		var tul := _prop("cortina_tul", dentro - inward * 0.07, giro, 1.0, false)
		if tul:
			tul.scale = Vector3(1.6, 1.07, 1.0)
			if not _mat.has("tul"):
				var mt := _plain(Color(0.9, 0.88, 0.82, 0.38), 0.9)
				mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mt.cull_mode = BaseMaterial3D.CULL_DISABLED
				_mat["tul"] = mt
			for g in tul.find_children("*", "MeshInstance3D", true, false):
				(g as MeshInstance3D).material_override = _mat.tul
				(g as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not hecho:
		for s3 in [-1.0, 1.0]:
			var mi := MeshInstance3D.new()
			mi.mesh = _cortina_mesh(int(s3))
			mi.material_override = _mat.cortina
			mi.position = dentro + eje * s3 * 0.82 + Vector3(0, 0.03, 0)
			mi.rotation.y = giro
			_house.add_child(mi)

## Terciopelo de cortina de un color (tela con relieve, sin depender de las UV del modelo).
const COLOR_CORTINA := {"salvia": Color(0.170, 0.200, 0.160), "botella": Color(0.060, 0.110, 0.080), "marino": Color(0.060, 0.075, 0.130),
	"mostaza": Color(0.250, 0.200, 0.090), "gris": Color(0.160, 0.160, 0.165), "crema": Color(0.310, 0.285, 0.230), "granate": Color(0.160, 0.040, 0.045)}
func _tela_cortina(nombre: String) -> StandardMaterial3D:
	if not _mat.has("cort_" + nombre):
		var m: StandardMaterial3D = (_mat.cortina as StandardMaterial3D).duplicate()
		# la textura de terciopelo original es roja: se queda solo su relieve y el color lo pone la sala
		m.albedo_texture = null
		m.roughness = 0.85
		m.albedo_color = COLOR_CORTINA.get(nombre, COLOR_CORTINA.gris)
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(1.6, 1.6, 1.6)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat["cort_" + nombre] = m
	return _mat["cort_" + nombre]

var _cortinas: Dictionary = {}
## Malla de una cortina recogida (0,7 m × 3,1 m) con pliegues; lado -1 o 1 cambia hacia dónde se recoge.
func _cortina_mesh(lado: int) -> ArrayMesh:
	if _cortinas.has(lado):
		return _cortinas[lado]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 28
	var ny := 10
	var alto := 3.1
	var pts: Array = []
	for j in ny + 1:
		var v := float(j) / ny
		var fila: Array = []
		# recogida con un lazo a 1,15 m: se estrecha ahí y cae abierta abajo
		var hy := v * alto
		var est: float = 1.0 - 0.45 * exp(-pow((hy - 1.15) / 0.45, 2.0))
		for i in nx + 1:
			var u := float(i) / nx
			var x: float = (u - 0.5) * 0.7 * est + float(lado) * (1.0 - est) * 0.3
			var z: float = sin(u * TAU * 4.5 + v * 1.3) * 0.05 * (0.55 + 0.45 * (1.0 - v)) + sin(u * 23.0) * 0.012
			fila.append(Vector3(x, hy, z))
		pts.append(fila)
	for j in ny:
		for i in nx:
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][i + 1]
			var cc: Vector3 = pts[j + 1][i]
			var d: Vector3 = pts[j + 1][i + 1]
			for vtx in [a, cc, b, b, cc, d]:
				st.set_smooth_group(0)
				st.add_vertex(vtx)
	st.generate_normals()
	var am := st.commit()
	_cortinas[lado] = am
	return am

var _entrada_cache := Vector3.INF
## ¿Este punto es la puerta principal? (marca «Entrada principal» del plano exterior)
func _es_entrada(c: Vector3) -> bool:
	if _entrada_cache == Vector3.INF:
		_entrada_cache = Vector3(1e9, 0, 1e9)
		for m in plan.exterior.get("marcas", []):
			if m[0] == "puerta" and str(m[3]).begins_with("Entrada"):
				_entrada_cache = cell_to_world("exterior", float(m[1]), float(m[2]))
	return Vector2(c.x - _entrada_cache.x, c.z - _entrada_cache.z).length() < 2.6

var _con_cerrojo := false
var arcos := 0
## Entre salas «públicas» (pasillos, salones, comedor, cocina, vestíbulo, galería, biblioteca) no hay hoja de
## puerta, solo el hueco con su marco: la casa respira, se ve de una sala a otra y se puede correr por ella. Las
## puertas quedan donde tienen sentido (dormitorios, baños, cuartos de servicio, sótano, el cuarto de Damián) y en
## los atajos con cerrojo.
const PUBLICAS := ["pasillo", "galería", "vestíbulo", "recibidor", "salón", "sala de", "salita", "comedor", "antecomedor",
	"cocina", "antecocina", "biblioteca", "torre", "rellano", "escalera", "bajada"]
func _es_arco(ids: Array) -> bool:
	if _con_cerrojo or OS.get_environment("SIN_ARCOS") != "":
		return false
	var u := _unique(ids)
	if u.size() < 2:
		return false
	for id in u:
		var r: Dictionary = rooms[id]
		if int(r.level) < 0 or r.type in ["epicentro", "dormitorio", "sotano", "tunel"]:
			return false
		var n := String(r.name).to_lower()
		if "damián" in n or "huéspedes" in n:
			return false
		var publica: bool = r.type == "pasillo"
		for w in PUBLICAS:
			if n.begins_with(w) or (" " + w) in n:
				publica = true
		if not publica:
			return false
	return true

## Hojas de puerta de verdad (Objaverse, CC-BY; créditos en creditos.json): de cuarterones (KurtSteiner), de arco
## oscuro (michaelroe) y una podrida (venik42) para el sótano y las cerradas. Preparadas en Blender: solo la hoja,
## 2,1 m de alto, bisagra en x = 0. `espejo`: el tirador pintado del modelo cae del lado de la bisagra.
const HOJAS_PUERTA := {
	"cuarterones": {"ruta": "res://zarek/objetos/p_cuarterones.glb", "espejo": true},
	"arco": {"ruta": "res://zarek/objetos/p_arco.glb", "espejo": false},
	"podrida": {"ruta": "res://zarek/objetos/p_podrida.glb", "espejo": false},
}
## Matices de madera vieja (multiplican la textura del modelo: casi blancos para no ensuciarla).
const TINTES_PUERTA := [Color(1, 1, 1), Color(0.86, 0.8, 0.74), Color(0.93, 0.9, 0.84), Color(0.75, 0.7, 0.66)]
var _mats_puerta := {}
var _escenas_puerta := {}
func _hoja_real(pivot: Node3D, gap: float, oscura: bool, level := 0, alto := 2.45, grosor := 0.065, tipo_fijo := "") -> bool:
	if OS.get_environment("SIN_PUERTA_REAL") != "":
		return false
	var tipo := "podrida" if oscura or (level < 0 and _rng.randf() < 0.7) else ("cuarterones" if _rng.randf() < 0.6 else "arco")
	if tipo_fijo != "":
		tipo = tipo_fijo
	var info: Dictionary = HOJAS_PUERTA[tipo]
	if not ResourceLoader.exists(info.ruta):
		return false
	if not _escenas_puerta.has(tipo):
		_escenas_puerta[tipo] = load(info.ruta)
	var n: Node3D = (_escenas_puerta[tipo] as PackedScene).instantiate()
	var caja := AABB()
	var pri := true
	var mallas := n.find_children("*", "MeshInstance3D", true, false)
	for mi in mallas:
		var b := ZarekDefensa._transform_rel(n, mi as MeshInstance3D) * (mi as MeshInstance3D).get_aabb()
		caja = b if pri else caja.merge(b)
		pri = false
	if pri:
		n.free()
		return false
	var hold := Node3D.new()
	hold.set_meta("no_fusionar", true)
	pivot.add_child(hold)
	hold.add_child(n)
	# el relieve va en la textura de normales: se puede dejar a 6,5 cm de grosor
	var quiero := Vector3(gap - 0.04, alto, grosor)
	var esc := quiero / caja.size
	if info.espejo:
		esc.x = -esc.x
	n.scale = esc
	n.position = Vector3(-caja.position.x * esc.x + (quiero.x if info.espejo else 0.0), -caja.position.y * esc.y, -(caja.position.z + caja.size.z * 0.5) * esc.z)
	hold.position = Vector3(0.02, 0.0, 0.0)
	var k := _rng.randi_range(0, TINTES_PUERTA.size() - 1) if tipo_fijo == "" else 0
	for mi in mallas:
		var m3 := mi as MeshInstance3D
		for i in m3.mesh.get_surface_count():
			var clave := "%s_%d_%d" % [tipo, k, i]
			if not _mats_puerta.has(clave):
				var base := m3.mesh.surface_get_material(i) as StandardMaterial3D
				var mt: StandardMaterial3D = base.duplicate() if base else StandardMaterial3D.new()
				mt.albedo_color = TINTES_PUERTA[k]
				mt.cull_mode = BaseMaterial3D.CULL_DISABLED   # el espejo da la vuelta a las caras
				mt.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				_mats_puerta[clave] = mt
			m3.set_surface_override_material(i, _mats_puerta[clave])
	return true

func _door(c: Vector3, horiz: bool, level: int, ids: Array, grosor := WT) -> void:
	if level == 0 and _es_entrada(c):
		_puerta_principal(c, horiz, ids)
		return
	var gap := 1.5
	# marco modelado (jambas, dintel, umbral, plintos, molduras y rosetas): el umbral tapa la ranura entre los
	# suelos de las dos salas (la puerta parecía flotar) y las jambas el canto del muro
	_marco_puerta(c, horiz, gap, 2.5, grosor)
	if _es_arco(ids):
		# hueco abierto con su marco, sin hoja
		arcos += 1
		# sigue en la lista de puertas (el decorado deja libre su paso, las trampas y los interruptores la usan),
		# pero siempre abierta y sin nada que abrir o cerrar
		var piv := Node3D.new()
		_house.add_child(piv)
		var snd0 := AudioStreamPlayer3D.new()
		piv.add_child(snd0)
		var cs0 := CollisionShape3D.new()
		cs0.disabled = true
		piv.add_child(cs0)
		doors.append({"pivot": piv, "shape": cs0, "pos": c, "open": true, "locked": false, "ang": 1.6, "target": 1.6,
			"base": 0.0, "snd": snd0, "level": level, "horiz": horiz, "ids": ids, "gap": gap, "arco": true})
		return
	var locked := false
	for id in ids:
		if rooms[id].type == "epicentro" and rooms[id].level == 1:
			locked = true
	var pivot := Node3D.new()
	pivot.set_meta("dyn", true)
	_house.add_child(pivot)
	if horiz:
		pivot.position = c + Vector3(-gap * 0.5, 0, 0)
	else:
		pivot.position = c + Vector3(0, 0, -gap * 0.5)
		pivot.rotation.y = -PI * 0.5
	var mat: Material = _mat.madera if not locked else _mat.oscuro
	# hoja de verdad: puerta de seis cuarterones («Interior Wooden Door», joshtmc, CC-BY), pintada de colores de
	# casa vieja; si falta el modelo, la de tablas por código
	if not _hoja_real(pivot, gap, locked, level):
		box(Vector3(gap - 0.04, 2.45, 0.07), Vector3(gap * 0.5, 1.225, 0), mat, false, pivot)
		for py in [0.65, 1.75]:
			box(Vector3(gap * 0.32, 0.8, 0.09), Vector3(gap * 0.27, py, 0), mat, false, pivot)
			box(Vector3(gap * 0.32, 0.8, 0.09), Vector3(gap * 0.73, py, 0), mat, false, pivot)
	# herrajes de latón de verdad a las dos caras: picaporte o pomo (según la puerta) y bocallave debajo
	var con_pomo := _rng.randf() < 0.45
	for cara in [1.0, -1.0]:
		var giro: float = 0.0 if cara > 0.0 else PI
		var z: float = 0.036 * cara
		var tirador := _prop("pomo_laton" if con_pomo else "picaporte_laton", Vector3(gap - 0.105, 1.02, z), giro, 1.45, false, pivot)
		if tirador and con_pomo:
			tirador.rotation = Vector3(PI * 0.5 * cara, 0.0, 0.0)
			tirador.position = Vector3(gap - 0.105, 1.05, z)
		var boca := _prop("bocallave_laton", Vector3(gap - 0.105, 0.86, z), giro, 1.45, false, pivot)
		# el ojo de la cerradura es un hueco oscuro hacia dentro de la puerta (no se ve la madera); la placa se aplana
		# a 4 mm (el modelo era muy grueso y el agujero parecía un túnel)
		if boca:
			boca.scale = Vector3(boca.scale.x, boca.scale.y, boca.scale.z * 0.3)
			boca.position.z = 0.0365 * cara
			if _mat_hueco == null:
				_mat_hueco = StandardMaterial3D.new()
				_mat_hueco.albedo_color = Color(0.0, 0.0, 0.0)
				_mat_hueco.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			# centro real de la placa (el origen del modelo no está en su centro)
			var cb := Vector3.ZERO
			var nb := 0
			for mi in boca.find_children("*", "MeshInstance3D", true, false):
				var t3: Transform3D = Transform3D.IDENTITY
				var q: Node = mi
				while q and q != boca.get_parent():
					t3 = (q as Node3D).transform * t3
					q = q.get_parent()
				cb += t3 * (mi as MeshInstance3D).get_aabb().get_center()
				nb += 1
			if nb > 0:
				cb /= nb
			var hueco := box(Vector3(0.042, 0.075, 0.004), Vector3(cb.x, cb.y, 0.0356 * cara), _mat_hueco, false, pivot, false)
			hueco.set_meta("dyn", true)
		for pieza in [tirador, boca]:
			if pieza:
				for mi in (pieza as Node3D).find_children("*", "MeshInstance3D", true, false):
					(mi as MeshInstance3D).material_override = _mat.laton_viejo
	var cadenas: Node3D = null
	if locked:
		# cerrada con dos cadenas en aspa pegadas a la hoja y un candado viejo; se quitan al abrirla
		# (antes eran dos barras de 12 cm de grueso que, con la puerta abierta, parecían tablones en el aire)
		cadenas = Node3D.new()
		cadenas.set_meta("no_fusionar", true)
		pivot.add_child(cadenas)
		for lado in [1.0, -1.0]:
			for k in 2:
				var b := box(Vector3(gap * 0.95, 0.022, 0.022), Vector3(gap * 0.5, 1.33, 0.045 * lado), _mat.metal, false, cadenas, false)
				b.rotation.z = 0.22 if k == 0 else -0.22
		_prop("candado_viejo", Vector3(gap * 0.5, 1.2, 0.07), 0.0, 1.4, false, cadenas)
	# toda la hoja (madera, paneles, herrajes) en una malla por material: de ~12 llamadas de dibujo a 3
	_fusionar_hijos(pivot)
	# la hoja cerrada tapa lo que hay al otro lado: el teléfono no dibuja la sala de detrás
	var oc := OccluderInstance3D.new()
	var bo := BoxOccluder3D.new()
	bo.size = Vector3(gap - 0.1, 2.35, 0.04)
	oc.occluder = bo
	oc.position = Vector3(gap * 0.5, 1.2, 0)
	pivot.add_child(oc)
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 2  # capa de puertas: no cuenta para la navegación de Elena (las abre ella)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(gap, 2.45, 0.12)
	cs.shape = bs
	cs.position = Vector3(gap * 0.5, 1.225, 0)
	body.add_child(cs)
	pivot.add_child(body)
	var snd := AudioStreamPlayer3D.new()
	snd.unit_size = 4.0
	snd.max_distance = 30.0
	pivot.add_child(snd)
	var start_open := (not locked) and _rng.randf() < 0.65
	var d := {"pivot": pivot, "shape": cs, "pos": c, "open": start_open, "locked": locked, "ang": 0.0, "target": 0.0,
		"base": pivot.rotation.y, "snd": snd, "level": level, "horiz": horiz, "ids": ids, "gap": gap}
	if cadenas:
		d["cadenas"] = cadenas
	if start_open:
		d.ang = 1.6
		d.target = 1.6
		pivot.rotation.y = d.base + d.ang
	doors.append(d)

## Junta todas las mallas de un nodo (y de sus modelos) en una malla por material, en el espacio del nodo.
## Para piezas que se mueven juntas (la hoja de una puerta con sus herrajes).
func _fusionar_hijos(raiz: Node3D) -> void:
	var grupos := {}
	var quitar: Array = []
	for c in raiz.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		# (la hoja de verdad no se fusiona: su malla viene comprimida y al copiarla salía invisible)
		var sin_f := false
		var pp: Node = mi
		while pp and pp != raiz:
			if pp.has_meta("no_fusionar"):
				sin_f = true
			pp = pp.get_parent()
		if sin_f:
			continue
		var t := Transform3D.IDENTITY
		var q: Node = mi
		while q and q != raiz:
			t = (q as Node3D).transform * t
			q = q.get_parent()
		for si in mi.mesh.get_surface_count():
			var mat: Material = mi.material_override if mi.material_override else mi.get_active_material(si)
			if mat == null:
				continue
			if not grupos.has(mat):
				var st := SurfaceTool.new()
				grupos[mat] = st
			(grupos[mat] as SurfaceTool).append_from(mi.mesh, si, t)
		# se quita el modelo entero (su raíz es hija directa de la puerta) o la pieza suelta
		var r: Node = mi
		while r.get_parent() != raiz:
			r = r.get_parent()
		if not r in quitar:
			quitar.append(r)
	for r in quitar:
		raiz.remove_child(r)
		r.free()
	for mat in grupos:
		var nm := MeshInstance3D.new()
		nm.mesh = (grupos[mat] as SurfaceTool).commit()
		nm.material_override = mat
		raiz.add_child(nm)

## Atranca una puerta cerrada con tablones clavados por los dos lados: aguanta `fuerza` segundos de golpes.
func atrancar(d: Dictionary, fuerza := 6.0) -> void:
	if d.is_empty() or d.open:
		return
	d["barricada"] = fuerza
	var n := Node3D.new()
	n.position = d.pos
	n.rotation.y = float(d.base)
	_house.add_child(n)
	for lado in [-1.0, 1.0]:
		for k in 3:
			var t := box(Vector3(1.45, 0.13, 0.035), Vector3(0, 0.6 + k * 0.55, lado * 0.11), _mat.madera_vieja, false, n, false)
			t.rotation.z = (0.18 if k % 2 == 0 else -0.14) * lado
	d["tablas"] = n

func desatrancar(d: Dictionary) -> void:
	d["barricada"] = 0.0
	if d.has("mueble"):
		# el mueble que Sofía empujó contra la puerta sale despedido
		var rb := d.mueble as RigidBody3D
		if is_instance_valid(rb):
			rb.freeze = false
			rb.apply_central_impulse(Vector3(randf_range(-1, 1), 1.0, randf_range(-1, 1)) * rb.mass * 2.0)
		d.erase("mueble")
	if d.has("tablas") and is_instance_valid(d.tablas):
		(d.tablas as Node3D).queue_free()
	d.erase("tablas")

## `solo_puertas`: para lo que se abre, cierra o atranca (los pasos abiertos sin hoja no cuentan); sin él, para
## dejar libre el sitio delante de cualquier paso al colocar cosas.
func door_near(p: Vector3, dist := 2.3, solo_puertas := false) -> Dictionary:
	var best := {}
	var bd := dist
	for d in doors:
		if absf(p.y - d.pos.y) > 1.6 or (solo_puertas and d.get("arco", false)):
			continue
		var dd: float = Vector2(p.x - d.pos.x, p.z - d.pos.z).length()
		if dd < bd:
			bd = dd
			best = d
	return best

## Puertas con peso: no giran a velocidad fija, se mueven como un muelle amortiguado (arrancan despacio,
## llegan con un leve rebote y se asientan). `force` = de una patada: muy rápida y rebota contra la pared.
## Entreabierta (0,45 rad) sigue teniendo colisión: deja una rendija para asomarse, no para pasar.
const PUERTA_RENDIJA := 0.45
## Abierta del todo: unos 163°, con la bisagra en la cara de la pared del lado al que abre: la hoja queda echada
## contra la pared (su canto a ~40 cm) y no sale perpendicular a media sala (antes, a 90° y con la bisagra en medio
## del muro, la hoja abierta cortaba el paso junto a la puerta y se quedaba uno atascado entre ella y la pared).
const PUERTA_ABIERTA := 2.85
## `desde`: quién la abre. La hoja gira siempre hacia el lado contrario (antes giraba siempre hacia el mismo lado y,
## la mitad de las veces, la puerta atravesaba a Sofía o a Damián al abrirse). Sin `desde`, se aparta de Sofía si
## está cerca; si no, gira hacia donde giró la última vez.
func set_door(d: Dictionary, open: bool, force := false, desde := Vector3.INF) -> void:
	if d.is_empty() or d.get("arco", false) or (d.locked and open) or (open and float(d.get("barricada", 0.0)) > 0.0):
		return
	if open and d.get("echado", false):
		descorrer(d)  # quien la abre (Damián, la madre) se lleva el cerrojo por delante
	var lado := _lado_apertura(d, desde) if open else float(d.get("lado", 1.0))
	if open and absf(float(d.ang)) > 0.05:
		lado = signf(float(d.ang))   # ya entreabierta: sigue abriéndose hacia el mismo lado
		d["lado"] = lado
	d.open = open
	d["entre"] = false
	if open and absf(float(d.ang)) < 0.05:
		_bisagra_al_lado(d, lado)
	d.target = (float(d.get("abre", PUERTA_ABIERTA)) * lado if open else 0.0)
	# la hoja abierta sigue siendo sólida (pegada a la pared): antes se apagaba su colisión y Sofía y Damián
	# la atravesaban al pasar rozando
	d.shape.disabled = false
	d["speed"] = 9.0 if force else 3.2
	d["rigidez"] = 70.0 if force else 9.0
	d["freno"] = 7.0 if force else 5.2
	if force:
		d["vel"] = 7.0 * (lado if open else -signf(float(d.ang)) if absf(float(d.ang)) > 0.01 else 1.0)

## +1 o −1: el sentido en que la hoja se aleja de `desde` (con ángulo positivo la hoja barre el lado −Z de la
## puerta, en sus ejes de cerrada).
func _lado_apertura(d: Dictionary, desde: Vector3) -> float:
	if desde == Vector3.INF:
		var pl = Aether.get("player")
		if pl is Node3D and is_instance_valid(pl) and (pl as Node3D).global_position.distance_to(d.pos) < 3.5:
			desde = (pl as Node3D).global_position
	var lado := float(d.get("lado", 1.0))
	var por_quien := false
	if desde != Vector3.INF:
		var piv := d.pivot as Node3D
		var lp := (desde - piv.global_position).rotated(Vector3.UP, -float(d.base))
		if absf(lp.z) > 0.05:
			lado = 1.0 if lp.z > 0.0 else -1.0
			por_quien = true
	# Entre un pasillo y una sala, siempre hacia la sala, la abra quien la abra (como en una casa de verdad: si se
	# abría hacia el pasillo, la hoja abierta asomaba medio metro y se chocaba con ella al pasar). Entre dos salas,
	# hacia el lado contrario a quien la abre; si nadie la abre, hacia el lado más hondo.
	if d.has("principal"):
		# como en una casa de verdad, la puerta de la calle se abre hacia dentro, y solo hasta quedar a escuadra (las
		# hojas giran en medio del muro: más allá se metían en la pared)
		var hacia_dentro: Vector3 = d.get("dentro", Vector3.ZERO)
		var lpd := hacia_dentro.rotated(Vector3.UP, -float(d.base))
		lado = 1.0 if lpd.z < 0.0 else -1.0
		d["abre"] = 1.62
		d["lado"] = lado
		return lado
	var paso := _lado_paso(d)
	# (salvo si quien la abre está en la sala, a menos de lo que mide la hoja: se le echaría encima y lo dejaría
	# atrapado contra la pared detrás de la puerta)
	var cerca_sala := false
	if por_quien and paso != 0.0:
		var lpq := (desde - (d.pivot as Node3D).global_position).rotated(Vector3.UP, -float(d.base))
		cerca_sala = signf(lpq.z) == -paso and Vector2(lpq.x, lpq.z).length() < float(d.get("gap", 1.5)) + 0.4
	if paso != 0.0 and not cerca_sala:
		lado = paso   # (con lado +1 la hoja barre el lado −Z): se abre hacia el lado contrario al pasillo
	elif por_quien:
		pass
	else:
		var fondo := _fondo_lados(d)
		if fondo.x < 3.0 and fondo.y > fondo.x + 1.0:
			lado = -1.0   # lado −Z (local) más estrecho: se abre hacia +Z
		elif fondo.y < 3.0 and fondo.x > fondo.y + 1.0:
			lado = 1.0
	# Si por ese lado la hoja chocaría con una pared o un mueble antes de abrirse del todo, se abre solo hasta
	# donde puede: con 80° o más el hueco ya queda libre (antes se abría hacia el otro lado, el pasillo, y la hoja
	# estorbaba al pasar). Solo si no llega a 80° se abre hacia el otro lado, si allí cabe más.
	# entre dos salas también cuentan los muebles sin choque para elegir el lado (una máquina de coser junto a la
	# puerta dejaba un paso de medio metro entre ella y la hoja)
	var con_m := not _huellas.is_empty() and paso == 0.0
	var a_lado := _angulo_libre(d, lado, con_m)
	# hacia el pasillo nunca por un mueble de la sala: la hoja taparía el paso (mejor que roce el mueble)
	if a_lado < 1.4 and not (paso != 0.0 and lado == paso):
		var a_otro := _angulo_libre(d, -lado, con_m)
		if a_otro > a_lado:
			lado = -lado
			a_lado = a_otro
	# los muebles sin choque (una mesilla, un aplique) solo frenan la hoja antes, nunca le cambian el lado: si la
	# puerta se abriera hacia el pasillo por un mueble de la sala, la hoja taparía el paso
	if not _huellas.is_empty():
		a_lado = minf(a_lado, _angulo_libre(d, lado, true))
	d["abre"] = maxf(a_lado, 1.4)
	d["lado"] = lado
	return lado

## Hasta qué ángulo puede girar la hoja hacia `lado` sin chocar (0,7 rad si ni eso).
func _angulo_libre(d: Dictionary, lado: float, con_muebles := false) -> float:
	var res := 0.7
	for a in [1.4, 2.1, 2.5, PUERTA_ABIERTA]:
		if not _barrido_hasta(d, lado, float(a), con_muebles):
			break
		res = float(a)
	return res

## Las puertas que empiezan abiertas se colocan hacia el lado bueno (hacia la sala y no hacia el pasillo, y sin
## atravesar paredes ni muebles): al construir la casa aún no había física para mirarlo.
func orientar_puertas_abiertas() -> int:
	var n := 0
	for d in doors:
		if d.get("arco", false) or not d.open or d.has("pivot2"):
			continue
		var lado := _lado_apertura(d, Vector3.INF)
		if OS.get_environment("VER_PUERTAS") != "":
			print("PUERTA_ABIERTA ", d.pos, " fondo ", _fondo_lados(d), " lado ", lado, " libre+ ", _barrido_libre(d, 1.0), " libre- ", _barrido_libre(d, -1.0), " base ", d.base)
		if signf(float(d.ang)) != lado:
			n += 1
		_bisagra_al_lado(d, lado)
		d.ang = float(d.get("abre", PUERTA_ABIERTA)) * lado
		d.target = d.ang
		d["vel"] = 0.0
		(d.pivot as Node3D).rotation.y = float(d.base) + float(d.ang)
	return n

## Si a un lado de la puerta hay un pasillo, una escalera o un rellano: +1 si está en el lado +Z local de la puerta,
## −1 si en el −Z, 0 si no hay pasillo (o lo hay a los dos lados).
const PASOS_ESTRECHOS := ["pasillo", "galería", "escalera", "rellano", "bajada", "recibidor", "antecomedor", "antecocina"]
func _lado_paso(d: Dictionary) -> float:
	if d.has("lado_paso"):
		return float(d.lado_paso)
	var res := 0.0
	var n := Vector3(0, 0, 1).rotated(Vector3.UP, float(d.base))
	var cuenta := 0
	for k in [-1.0, 1.0]:
		var p: Vector3 = (d.pos as Vector3) + n * k * 1.0 + Vector3(0, 0.5, 0)
		var ri := room_at(p)
		if ri < 0:
			continue
		var nom := String(rooms[ri].name).to_lower()
		var es := String(rooms[ri].type) == "pasillo"
		for w in PASOS_ESTRECHOS:
			if nom.begins_with(w):
				es = true
		if es:
			res = k
			cuenta += 1
	if cuenta != 1:
		res = 0.0
	d["lado_paso"] = res
	return res

## Pone la bisagra en la cara de la pared del lado hacia el que se abre la hoja (`lado` +1 barre el lado −Z local).
func _bisagra_al_lado(d: Dictionary, lado: float) -> void:
	if d.has("pivot2"):
		return
	var piv := d.pivot as Node3D
	if not d.has("piv0"):
		d["piv0"] = piv.position
	var n := Vector3(0, 0, -1).rotated(Vector3.UP, float(d.base)) * lado
	piv.position = (d.piv0 as Vector3) + n * (WT * 0.5 - 0.035)

## Cuánto sitio libre hay delante de la puerta a cada lado (x: lado −Z local, y: lado +Z), hasta 4 m.
func _fondo_lados(d: Dictionary) -> Vector2:
	if not is_inside_tree():
		return Vector2(4, 4)
	if d.has("fondo"):
		return d.fondo
	var esp := get_world_3d().direct_space_state
	var n := Vector3(0, 0, 1).rotated(Vector3.UP, float(d.base))
	var o: Vector3 = (d.pos as Vector3) + Vector3(0, 1.0, 0)
	var res := Vector2(4, 4)
	for k in 2:
		var dir := n * (-1.0 if k == 0 else 1.0)
		var q := PhysicsRayQueryParameters3D.create(o + dir * 0.2, o + dir * 4.0, 1)
		var h := esp.intersect_ray(q)
		var fd := 4.0 if h.is_empty() else (h.position as Vector3).distance_to(o)
		if k == 0:
			res.x = fd
		else:
			res.y = fd
	d["fondo"] = res
	return res

## Mientras una hoja se mueve, aparta a Sofía y a quien la persiga si les va a pasar por encima (antes la puerta
## les atravesaba el cuerpo al abrirse hacia ellos).
func _empujar_con_hojas(d: Dictionary, v: float) -> bool:
	var aplasta := false
	var piv := d.pivot as Node3D
	var h := piv.global_position
	var eje := Vector3(1, 0, 0).rotated(Vector3.UP, float(d.base) + float(d.ang))
	var barre := Vector3(0, 0, -1).rotated(Vector3.UP, float(d.base) + float(d.ang)) * signf(v)
	var quienes: Array = get_tree().get_nodes_in_group("zarek_cazador")
	var pl = Aether.get("player")
	if pl is Node3D:
		quienes.append(pl)
	for q in quienes:
		var n := q as Node3D
		if not is_instance_valid(n) or absf(n.global_position.y - h.y) > 1.5:
			continue
		var rel := n.global_position - h
		rel.y = 0.0
		var t := clampf(rel.dot(eje), 0.0, float(d.get("gap", 1.5)))
		if t < 0.15:
			continue
		var c := eje * t
		var fuera := rel - c
		var dist := fuera.length()
		if dist < 0.42 and fuera.dot(barre) > -0.05:
			var mov := barre * (0.43 - dist)
			# nunca contra una pared: si el empujón lo mete en un muro, se le aparta a lo largo de la hoja
			var esp := get_world_3d().direct_space_state
			var o := n.global_position + Vector3(0, 1.0, 0)
			var rq := PhysicsRayQueryParameters3D.create(o, o + mov.normalized() * (mov.length() + 0.35), 1)
			if not esp.intersect_ray(rq).is_empty():
				mov = Vector3.ZERO
				aplasta = true   # entre la hoja y la pared: la puerta se para contra él (no lo mete en el muro)
			n.global_position += mov
	return aplasta

## ¿Puede la hoja girar hasta abierta del todo hacia `lado` sin atravesar nada sólido? (rayos desde la bisagra a
## 30°, 60° y 90°, a dos alturas)
func _barrido_libre(d: Dictionary, lado: float) -> bool:
	return _barrido_hasta(d, lado, PUERTA_ABIERTA)

## ¿Puede girar la hoja hacia `lado` hasta el ángulo `hasta` sin chocar? (rayos desde la bisagra cada 0,7 rad)
func _barrido_hasta(d: Dictionary, lado: float, hasta: float, con_muebles := false) -> bool:
	if not is_inside_tree():
		return true
	var piv := d.pivot as Node3D
	var esp := get_world_3d().direct_space_state
	var largo := float(d.get("gap", 1.5)) - 0.1
	var n := Vector3(0, 0, -1).rotated(Vector3.UP, float(d.base)) * lado
	var p0: Vector3 = d.get("piv0", piv.position)
	var bisagra: Vector3 = (piv.get_parent() as Node3D).global_transform * p0 + n * (WT * 0.5 + 0.03)
	for a in [0.7, 1.4, 2.1, 2.5, PUERTA_ABIERTA]:
		if float(a) > hasta + 0.01:
			break
		var dir := Vector3(1, 0, 0).rotated(Vector3.UP, float(d.base) + a * lado)
		for alto in [0.4, 1.6]:
			var o := bisagra + Vector3(0, alto, 0) + dir * 0.15
			var q := PhysicsRayQueryParameters3D.create(o, o + dir * (largo - 0.15), 1)
			if not esp.intersect_ray(q).is_empty():
				return false
		if con_muebles and not _huellas.is_empty() and _hoja_choca(bisagra, dir, largo):
			return false
	return true

## Cajas de los modelos (muebles, apliques, lámparas de pie…) para que la hoja no los atraviese al abrirse: muchos
## no tienen choque (una máquina de coser, una mesilla, un aplique de pared) y los rayos de antes no los veían.
var _huellas: Array = []   # [Rect2 en xz, y0, y1]
func preparar_huellas() -> void:
	_huellas.clear()
	for e in _raices_glb(true):
		var nombre: String = e[2]
		if nombre.begins_with("p_") or nombre.begins_with("pomo") or nombre.begins_with("picaporte"):
			continue
		var ab: AABB = e[1]
		if ab.size.y < 0.05:
			continue
		_huellas.append([Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z), ab.position.y, ab.end.y])

func _hoja_choca(b: Vector3, dir: Vector3, largo: float) -> bool:
	for h in _huellas:
		if float(h[2]) < b.y + 0.08 or float(h[1]) > b.y + 2.0:
			continue
		# (con el grosor de la hoja: lo que está pegado a la pared —un aplique, un espejo, una mesilla— es muy fino y la
		# hoja abierta del todo, casi contra la pared, lo atravesaba; lo vio la auditoría)
		var r: Rect2 = (h[0] as Rect2).grow(0.07)
		if absf(r.get_center().x - b.x) > 4.0 or absf(r.get_center().y - b.z) > 4.0:
			continue
		var t := 0.25
		while t <= largo:
			var p := b + dir * t
			if r.has_point(Vector2(p.x, p.z)):
				return true
			t += 0.08
	return false

## Abre una rendija (despacio, con el crujido de las bisagras).
func entreabrir(d: Dictionary, desde := Vector3.INF) -> void:
	if d.is_empty() or d.get("arco", false) or d.locked or float(d.get("barricada", 0.0)) > 0.0:
		return
	d.open = false
	d["entre"] = true
	var lr := _lado_apertura(d, desde)
	if absf(float(d.ang)) < 0.05:
		_bisagra_al_lado(d, lr)
	d.target = PUERTA_RENDIJA * lr
	d.shape.disabled = false
	d["rigidez"] = 4.5
	d["freno"] = 4.2

## Detalles que hacen que la casa parezca una mansión: esquinas con sillares alternos (cadenas de esquina),
## cornisa grande con ménsulas bajo el tejado e impostas entre pisos, todo en piedra clara.
func _ornatos_fachada() -> void:
	var r := house_rect
	var pc: Material = _mat.piedra_clara
	var cara := 0.26
	var alto_total := lvl_y(2) + 3.4
	var esquinas := [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)], [r.end, Vector2(-1, -1)]]
	# esquineras: tablas verticales pintadas que cubren cada esquina
	for e in esquinas:
		var p: Vector2 = e[0]
		var d: Vector2 = e[1]
		box(Vector3(0.32, alto_total - 0.5, 0.07), Vector3(p.x + d.x * (0.16 - cara), 0.5 + (alto_total - 0.5) * 0.5, p.y - d.y * (cara + 0.035)), pc, false, self, false)
		box(Vector3(0.07, alto_total - 0.5, 0.32), Vector3(p.x - d.x * (cara + 0.035), 0.5 + (alto_total - 0.5) * 0.5, p.y + d.y * (0.16 - cara)), pc, false, self, false)
	# cornisa con ménsulas bajo el alero
	var yc := lvl_y(2) + 3.2
	for lado in 4:
		var horiz := lado < 2
		var l := r.size.x if horiz else r.size.y
		var cpos := Vector3(r.get_center().x, yc, (r.position.y if lado == 0 else r.end.y)) if horiz else Vector3((r.position.x if lado == 2 else r.end.x), yc, r.get_center().y)
		var fuera := Vector3(0, 0, -1 if lado == 0 else 1) if horiz else Vector3(-1 if lado == 2 else 1, 0, 0)
		var banda := Vector3(l + 0.9, 0.22, 0.5) if horiz else Vector3(0.5, 0.22, l + 0.9)
		box(banda, cpos + fuera * 0.4 + Vector3(0, 0.12, 0), pc, false, self, false)
		var friso := Vector3(l + 0.6, 0.35, 0.2) if horiz else Vector3(0.2, 0.35, l + 0.6)
		box(friso, cpos + fuera * 0.3 + Vector3(0, -0.15, 0), pc, false, self, false)
		var n := int(l / 0.9)
		for k in n:
			var t := -l * 0.5 + 0.45 + k * (l - 0.9) / maxf(n - 1, 1)
			var mpos := cpos + (Vector3(t, 0, 0) if horiz else Vector3(0, 0, t)) + fuera * 0.42 + Vector3(0, -0.12, 0)
			var men := Vector3(0.14, 0.32, 0.34) if horiz else Vector3(0.34, 0.32, 0.14)
			box(men, mpos, pc, false, self, false)
		# impostas entre pisos (bandas de piedra que marcan cada planta)
		for lv in [1, 2]:
			var imp := Vector3(l + 0.5, 0.2, 0.16) if horiz else Vector3(0.16, 0.2, l + 0.5)
			box(imp, Vector3(cpos.x, lvl_y(lv) - 0.05, cpos.z) + fuera * 0.3, pc, false, self, false)

## Puerta principal de la mansión: dos hojas de nogal tallado de 3,2 m con cuarterones en relieve, aldabón de
## león, pomos y placas de latón; montante de abanico acristalado encima; portada de piedra con pilastras,
## capiteles, entablamento y frontón partido con clave; escalinata de piedra y dos faroles a los lados.
## Se abre como las demás (las dos hojas a la vez).
func _puerta_principal(c: Vector3, horiz: bool, ids: Array) -> void:
	_portada = c
	var gap := 2.1
	var alto := 3.2
	var ej := Vector3(1, 0, 0) if horiz else Vector3(0, 0, 1)
	var r0: Dictionary = rooms[ids[0]]
	var rc: Vector2 = (r0.rect as Rect2).get_center()
	var dentro := Vector3(0, 0, signf(rc.y - c.z)) if horiz else Vector3(signf(rc.x - c.x), 0, 0)
	var fuera := -dentro
	var cara := fuera * 0.3
	var yaw := atan2(fuera.x, fuera.z)
	var pc: Material = _mat.piedra_clara
	var nogal: Material = _mat.madera
	var p0 := c + cara
	# --- portada de piedra ---
	for s2 in [-1.0, 1.0]:
		var pil := box(Vector3(0.42, alto + 0.35, 0.22), Vector3.ZERO, pc, false, self, false)
		pil.position = p0 + ej * s2 * (gap * 0.5 + 0.3) + Vector3(0, (alto + 0.35) * 0.5, 0)
		pil.rotation.y = yaw
		for k in 3:
			var est := box(Vector3(0.05, alto - 0.4, 0.05), Vector3.ZERO, _mat.moldura, false, self, false)
			est.position = p0 + ej * s2 * (gap * 0.5 + 0.3 + (k - 1) * 0.11) + fuera * 0.115 + Vector3(0, alto * 0.5 + 0.1, 0)
			est.rotation.y = yaw
		var base := box(Vector3(0.55, 0.45, 0.3), Vector3.ZERO, pc, false, self, false)
		base.position = p0 + ej * s2 * (gap * 0.5 + 0.3) + Vector3(0, 0.225, 0)
		base.rotation.y = yaw
		var cap := box(Vector3(0.6, 0.25, 0.32), Vector3.ZERO, pc, false, self, false)
		cap.position = p0 + ej * s2 * (gap * 0.5 + 0.3) + Vector3(0, alto + 0.42, 0)
		cap.rotation.y = yaw
	var arq := box(Vector3(gap + 1.6, 0.4, 0.34), Vector3.ZERO, pc, false, self, false)
	arq.position = p0 + fuera * 0.03 + Vector3(0, alto + 0.75, 0)
	arq.rotation.y = yaw
	var cor := box(Vector3(gap + 1.9, 0.14, 0.5), Vector3.ZERO, pc, false, self, false)
	cor.position = p0 + fuera * 0.08 + Vector3(0, alto + 1.0, 0)
	cor.rotation.y = yaw
	for s2 in [-1.0, 1.0]:
		var fr := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(1.2, 0.7, 0.36)
		pm.left_to_right = 1.0 if s2 < 0 else 0.0
		fr.mesh = pm
		fr.material_override = pc
		fr.position = p0 + ej * s2 * (gap * 0.5 + 0.35) + fuera * 0.05 + Vector3(0, alto + 1.42, 0)
		fr.rotation.y = yaw
		add_child(fr)
	var urna := cyl(0.12, 0.2, 0.55, p0 + fuera * 0.05 + Vector3(0, alto + 1.36, 0), pc, self, 12)
	cyl(0.1, 0.1, 0.18, urna.position + Vector3(0, 0.36, 0), pc, self, 10)
	# montante de abanico: medio óvalo acristalado con radios de madera, sobre un tablero que cierra el hueco
	var tablero := box(Vector3(gap, WALL_H - alto, 0.08), Vector3.ZERO, nogal, false, self, false)
	tablero.position = c + dentro * 0.1 + Vector3(0, (WALL_H + alto) * 0.5, 0)
	tablero.rotation.y = yaw
	# medio óvalo de verdad (antes era un disco entero: su mitad de abajo colgaba en el hueco de la puerta y, con el
	# cristal iluminado, desde el recibidor parecía una lámpara flotando; lo vio el usuario). Cristal oscuro: es de noche.
	var semi := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 24
	for k in seg:
		var a0 := PI * float(k) / seg
		var a1 := PI * float(k + 1) / seg
		for v in [Vector3.ZERO, Vector3(cos(a1) * gap * 0.5, sin(a1) * gap * 0.36, 0), Vector3(cos(a0) * gap * 0.5, sin(a0) * gap * 0.36, 0)]:
			st.set_normal(Vector3(0, 0, 1))
			st.set_uv(Vector2((v as Vector3).x / gap + 0.5, 1.0 - (v as Vector3).y / gap))
			st.add_vertex(v)
	semi.mesh = st.commit()
	var mcr := (_mat.cristal as StandardMaterial3D).duplicate() as StandardMaterial3D
	mcr.cull_mode = BaseMaterial3D.CULL_DISABLED
	semi.material_override = mcr
	semi.basis = Basis(Vector3.UP, yaw)
	semi.position = c + fuera * 0.02 + Vector3(0, alto, 0)
	add_child(semi)
	for k in 7:
		var a := PI * (k + 0.5) / 7.0
		var radio := box(Vector3(0.035, gap * 0.36, 0.05), Vector3.ZERO, nogal, false, self, false)
		radio.basis = Basis(fuera, -(a - PI * 0.5)) * Basis(Vector3.UP, yaw)
		radio.position = c + fuera * 0.05 + Vector3(0, alto, 0) + (ej * cos(a) + Vector3(0, sin(a) * 0.72, 0)) * gap * 0.25
	var aro := box(Vector3(gap + 0.1, 0.1, 0.12), Vector3.ZERO, nogal, false, self, false)
	aro.position = c + fuera * 0.05 + Vector3(0, alto, 0)
	aro.rotation.y = yaw
	# muro de piedra que cierra encima del montante (el hueco del muro es más alto que la puerta)
	# --- escalinata ---
	for k in 3:
		var esc := box(Vector3(gap + 2.0 + k * 0.4, 0.16, 0.42 + k * 0.38), Vector3.ZERO, pc, true, self, false)
		esc.position = c + fuera * (0.45 + k * 0.19) + Vector3(0, 0.25 - k * 0.08 - 0.08, 0)
		esc.rotation.y = yaw
	# --- faroles ---
	for s2 in [-1.0, 1.0]:
		_prop("Lantern_01", p0 + ej * s2 * (gap * 0.5 + 0.95) + fuera * 0.25 + Vector3(0, 2.0, 0), yaw, 1.6, false, self)
		var brazo := box(Vector3(0.05, 0.05, 0.35), Vector3.ZERO, _mat.metal, false, self, false)
		brazo.position = p0 + ej * s2 * (gap * 0.5 + 0.95) + fuera * 0.1 + Vector3(0, 2.55, 0)
		brazo.rotation.y = yaw
		var lz := OmniLight3D.new()
		lz.light_color = Color(1.0, 0.68, 0.38)
		lz.light_energy = 0.7
		lz.omni_range = 5.0
		lz.position = p0 + ej * s2 * (gap * 0.5 + 0.95) + fuera * 0.4 + Vector3(0, 2.4, 0)
		add_child(lz)
	# --- las dos hojas (cada una en su gozne) ---
	var hojas: Array = []
	for s2 in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.set_meta("dyn", true)
		_house.add_child(piv)
		piv.position = c + ej * s2 * gap * 0.5
		var hacia: Vector3 = -s2 * ej
		piv.rotation.y = atan2(-hacia.z, hacia.x)
		var w := gap * 0.5 - 0.02
		var lado := 1.0
		# la hoja: el mismo modelo de puerta de cuarterones de verdad que las de dentro, a la medida de la portada
		# (antes eran cajas con la madera teñida de azul: se veían grises y planas)
		if not _hoja_real(piv, w + 0.04, false, 0, alto - 0.05, 0.09, "cuarterones"):
			box(Vector3(w, alto - 0.05, 0.09), Vector3(-s2 * 0 + w * 0.5 * lado * (1.0), alto * 0.5, 0), nogal, false, piv)
			# cuarterones en relieve: alto arriba, mediano en medio y bajo abajo, con molduras
			for pz in [[0.45, 0.55], [1.25, 0.75], [2.35, 1.2]]:
				box(Vector3(w - 0.22, float(pz[1]), 0.13), Vector3(w * 0.5, float(pz[0]), 0), nogal, false, piv)
				box(Vector3(w - 0.32, float(pz[1]) - 0.1, 0.15), Vector3(w * 0.5, float(pz[0]), 0), nogal, false, piv)
		box(Vector3(w, 0.18, 0.12), Vector3(w * 0.5, 0.09, 0), _mat.oro, false, piv)
		box(Vector3(0.06, 0.22, 0.15), Vector3(w - 0.12, 1.15, 0), _mat.oro, false, piv)
		for zz in [0.08, -0.08]:
			cyl(0.045, 0.045, 0.08, Vector3(w - 0.12, 1.05, zz), _mat.oro, piv, 10).rotation.x = PI * 0.5
		hojas.append(piv)
	# arañazos profundos en la madera, como de garras, a la altura de una persona
	var marcas := _tex_aranazos()
	var mar := StandardMaterial3D.new()
	mar.albedo_texture = marcas
	mar.albedo_color = Color(0.1, 0.05, 0.03)
	mar.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mar.roughness = 0.9
	for hj in hojas:
		var piv3: Node3D = hj
		var zf2 := signf((piv3.basis.inverse() * fuera).z)
		var qm := QuadMesh.new()
		qm.size = Vector2(0.5, 1.1)
		var ar := MeshInstance3D.new()
		ar.mesh = qm
		ar.material_override = mar
		ar.position = Vector3((gap * 0.5 - 0.02) * 0.5 + randf_range(-0.1, 0.1), 1.25, 0.081 * zf2)
		ar.rotation.y = 0.0 if zf2 > 0 else PI
		ar.rotation.z = randf_range(-0.25, 0.25)
		piv3.add_child(ar)
	# aldabones de león en cada hoja (van con la hoja al abrir)
	for hj in hojas:
		var piv2: Node3D = hj
		var zf := signf((piv2.basis.inverse() * fuera).z)
		var w2 := gap * 0.5 - 0.02
		_prop("vict_lion_door_knocker", Vector3(w2 * 0.5, 1.55, 0.08 * zf), PI if zf < 0 else 0.0, 1.0, false, piv2)
	# cada hoja lleva su propio choque y se mueve con ella. Antes había UN bloque fijo en medio del hueco: desde que
	# las hojas abiertas siguen siendo sólidas (no se apaga su choque al abrir), ese bloque quedaba en medio de la
	# puerta abierta y no se podía salir (lo vio el usuario)
	var formas: Array = []
	for hj in hojas:
		var piv4: Node3D = hj
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = 2
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(gap * 0.5 - 0.04, alto, 0.12)
		cs.shape = bs
		cs.position = Vector3((gap * 0.5 - 0.02) * 0.5, alto * 0.5, 0)
		body.add_child(cs)
		piv4.add_child(body)
		formas.append(cs)
	var cuerpo := Node3D.new()
	cuerpo.set_meta("dyn", true)
	cuerpo.position = c
	cuerpo.rotation.y = yaw
	_house.add_child(cuerpo)
	var cs := formas[0] as CollisionShape3D
	var snd := AudioStreamPlayer3D.new()
	snd.unit_size = 4.0
	snd.max_distance = 30.0
	cuerpo.add_child(snd)
	var d := {"pivot": hojas[0], "pivot2": hojas[1], "shape": cs, "shape2": formas[1], "dentro": dentro, "pos": c, "open": false, "locked": false, "ang": 0.0, "target": 0.0,
		"base": hojas[0].rotation.y, "base2": hojas[1].rotation.y, "snd": snd, "level": 0, "principal": true,
		"gap": gap, "horiz": absf(sin(yaw)) < 0.5, "ids": []}
	doors.append(d)

## Un siglo de abandono por fuera: hiedra trepando por las esquinas y la torre, ventanas tapiadas con tablas,
## contraventanas descolgadas o perdidas, arañazos en la puerta principal y una luz roja que tiembla en el ático.
var ventanas_ext: Array = []
var _luz_atico: OmniLight3D
func _abandono_exterior() -> void:
	var r := house_rect
	var rng := RandomNumberGenerator.new()
	rng.seed = 666
	# --- hiedra: tallos que suben con quiebros y se ramifican, cubiertos de hojas ---
	var mh := StandardMaterial3D.new()
	mh.albedo_texture = load("res://zarek/texturas/hiedra.png")
	mh.albedo_color = Color(0.22, 0.3, 0.18)
	mh.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mh.alpha_scissor_threshold = 0.4
	mh.cull_mode = BaseMaterial3D.CULL_DISABLED
	mh.roughness = 0.7
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.7)
	q.material = mh
	var hojas: Array[Transform3D] = []
	var arranques: Array = []
	for e in [[r.position, Vector3(-1, 0, -1)], [Vector2(r.end.x, r.position.y), Vector3(1, 0, -1)], [Vector2(r.position.x, r.end.y), Vector3(-1, 0, 1)], [r.end, Vector3(1, 0, 1)]]:
		var p2: Vector2 = e[0]
		var d: Vector3 = e[1]
		for k in 3:
			var sobre_x := k % 2 == 0
			var off := rng.randf_range(0.3, 3.5)
			var pos := Vector3(p2.x - d.x * (off if sobre_x else -0.27), 0, p2.y - d.z * (-0.27 if sobre_x else off))
			arranques.append([pos, Vector3(0, 0, d.z) if sobre_x else Vector3(d.x, 0, 0)])
	for k in 10:
		var lado := rng.randi_range(0, 3)
		var horiz := lado < 2
		var u := rng.randf_range(2.0, (r.size.x if horiz else r.size.y) - 2.0)
		var n := Vector3(0, 0, -1 if lado == 0 else 1) if horiz else Vector3(-1 if lado == 2 else 1, 0, 0)
		var pos := Vector3(r.position.x + u, 0, (r.position.y - 0.27) if lado == 0 else (r.end.y + 0.27)) if horiz else Vector3((r.position.x - 0.27) if lado == 2 else (r.end.x + 0.27), 0, r.position.y + u)
		arranques.append([pos, n])
	for a in arranques:
		_tallo(a[0], a[1], rng.randf_range(5.0, lvl_y(2) + 3.0), 0, rng, hojas)
	_mm_trozos(q, hojas, quality >= 2, 50.0, 0.0, true)
	# --- luz roja temblorosa en una ventana del ático ---
	_luz_atico = OmniLight3D.new()
	_luz_atico.light_color = Color(1.0, 0.55, 0.25)
	_luz_atico.light_energy = 1.2
	_luz_atico.omni_range = 4.0
	_luz_atico.position = Vector3(r.get_center().x - r.size.x * 0.22 + 0.85, lvl_y(2) + 3.45 + 2.0, r.end.y + 1.5)
	add_child(_luz_atico)

## Textura de arañazos: cuatro surcos paralelos que bajan torciéndose, con astillas en los bordes.
func _tex_aranazos() -> ImageTexture:
	var img := Image.create(128, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for g in 2:
		var x0 := rng.randf_range(20, 70) + g * 30
		for k in 4:
			var x := x0 + k * 9.0
			for y in range(rng.randi_range(10, 40), rng.randi_range(190, 250)):
				x += sin(y * 0.05 + k) * 0.25 + rng.randf_range(-0.3, 0.3)
				var ancho := 1.5 + sin(PI * y / 256.0) * 1.8
				for dx in range(-3, 4):
					var xi := int(x) + dx
					if xi >= 0 and xi < 128 and absf(dx) <= ancho:
						var a := 1.0 - absf(dx) / (ancho + 0.5)
						var vieja := img.get_pixel(xi, y)
						img.set_pixel(xi, y, Color(0.6, 0.5, 0.4, maxf(vieja.a, a)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## Un tallo de hiedra pegado al muro (normal n): sube haciendo eses, a veces se abre en dos, y deja hojas.
func _tallo(p: Vector3, n: Vector3, alto: float, prof: int, rng: RandomNumberGenerator, hojas: Array[Transform3D]) -> void:
	var lado := Vector3(-n.z, 0, n.x)
	var y := p.y
	var x := 0.0
	while y < alto:
		y += rng.randf_range(0.12, 0.22)
		x += rng.randf_range(-0.14, 0.14)
		var c := p + lado * x + Vector3(0, y - p.y, 0) + n * rng.randf_range(0.0, 0.08)
		for k in 2:
			var b := Basis.looking_at(-n, Vector3.UP).rotated(n, rng.randf() * TAU)
			b = b.rotated(lado, rng.randf_range(-0.5, 0.5))
			var s := rng.randf_range(0.6, 1.2) * (1.0 - float(prof) * 0.15)
			hojas.append(Transform3D(b.scaled(Vector3(s, s, s)), c + lado * rng.randf_range(-0.25, 0.25) + Vector3(0, rng.randf_range(-0.15, 0.15), 0)))
		if prof < 2 and rng.randf() < 0.05:
			_tallo(c, n, minf(alto, y + rng.randf_range(1.0, 3.5)), prof + 1, rng, hojas)
			x += rng.randf_range(-0.6, 0.6)

# ---------------- tejado y torre ----------------
func _roof() -> void:
	var r := house_rect
	var y := lvl_y(2) + 3.45
	var c := r.get_center()
	var main := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(r.size.y + 1.5, 12.5, r.size.x + 1.5)
	main.mesh = pm
	main.material_override = _mat.tejado
	main.position = Vector3(c.x, y + 6.25, c.y)
	main.rotation.y = PI * 0.5
	add_child(main)
	var cross := MeshInstance3D.new()
	var pm2 := PrismMesh.new()
	pm2.size = Vector3(14.0, 9.0, r.size.y + 3.0)   # (casa de 34 m: antes 18 m de ancho a 6 m del centro)
	cross.mesh = pm2
	cross.material_override = _mat.tejado
	cross.rotation.y = 0.0
	cross.position = Vector3(c.x + 4.7, y + 4.5, c.y)
	cross.rotation.y = PI * 0.5
	add_child(cross)
	box(Vector3(r.size.x + 1.5, 0.3, r.size.y + 1.5), Vector3(c.x, y + 0.15, c.y), _mat.tejado, false, self)
	box(Vector3(r.size.x + 1.5, 0.3, 0.3), Vector3(c.x, y + 12.5, c.y), _mat.metal, false, self)
	# crestería de hierro sobre la cumbrera
	var nb := int(r.size.x / 0.3)
	for k in nb:
		var alto_b := 0.55 if k % 3 == 0 else 0.38
		box(Vector3(0.025, alto_b, 0.025), Vector3(r.position.x + 0.15 + k * 0.3, y + 12.65 + alto_b * 0.5, c.y), _mat.metal, false, self, false)
	for hy in [12.72, 13.0]:
		box(Vector3(r.size.x, 0.035, 0.035), Vector3(c.x, y + hy, c.y), _mat.metal, false, self, false)
	for ex in [r.position.x - 0.6, r.end.x + 0.6]:
		cyl(0.03, 0.06, 1.6, Vector3(ex, y + 13.45, c.y), _mat.metal, self, 6)
		cyl(0.1, 0.1, 0.16, Vector3(ex, y + 13.6, c.y), _mat.metal, self, 8)
	# muro del ático (fachada entre el primer piso y el tejado)
	for s in [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), r.end], [r.position, Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), r.end]]:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var l := a.distance_to(b)
		var m := (a + b) * 0.5
		box(Vector3(l, 3.5, 0.4) if absf(a.y - b.y) < 0.01 else Vector3(0.4, 3.5, l), Vector3(m.x, lvl_y(2) + 1.7, m.y), _mat.fachada, false, self)
	# hastiales delanteros con ventana redonda
	# a los dos lados del cuerpo central (que ocupa 4,8 m a cada lado del centro), sin pisarlo
	for sx in [-9.8, 9.8]:
		var g := MeshInstance3D.new()
		var gp := PrismMesh.new()
		gp.size = Vector3(9.0, 7.0, 4.0)
		g.mesh = gp
		g.material_override = _mat.fachada
		g.position = Vector3(c.x + sx, y + 3.5, r.end.y - 1.0)
		add_child(g)
		var gr := MeshInstance3D.new()
		var gr_m := PrismMesh.new()
		gr_m.size = Vector3(10.4, 7.8, 5.0)
		gr.mesh = gr_m
		gr.material_override = _mat.tejado
		gr.position = Vector3(c.x + sx, y + 3.9, r.end.y - 1.6)
		add_child(gr)
		var roja := StandardMaterial3D.new()
		roja.albedo_color = Color(0.05, 0.0, 0.0)
		roja.emission_enabled = true
		roja.emission = Color(0.7, 0.06, 0.02)
		roja.emission_energy_multiplier = 0.8
		# dos ventanas de guillotina del ático (antes un óculo redondo, que hacía parecer la casa una iglesia)
		for vx in [-0.85, 0.85]:
			var wp := Vector3(c.x + sx + vx, y + 1.2, r.end.y + 1.04)
			var vela: bool = sx < 0 and vx > 0  # en una ventana del ático tiembla la luz de una vela
			box(Vector3(0.95, 1.55, 0.04), wp + Vector3(0, 0.78, 0), _mat.vela if vela else _mat.vidrio, false, self, false)
			box(Vector3(0.04, 1.55, 0.06), wp + Vector3(0, 0.78, 0.03), _mat.marco_ventana, false, self, false)
			box(Vector3(0.95, 0.04, 0.06), wp + Vector3(0, 0.95, 0.03), _mat.marco_ventana, false, self, false)
			for s2 in [-1.0, 1.0]:
				box(Vector3(0.12, 1.75, 0.08), wp + Vector3(s2 * 0.53, 0.78, 0.05), _mat.piedra_clara, false, self, false)
			box(Vector3(1.25, 0.1, 0.18), wp + Vector3(0, -0.04, 0.08), _mat.piedra_clara, false, self, false)
			box(Vector3(1.3, 0.16, 0.14), wp + Vector3(0, 1.66, 0.07), _mat.piedra_clara, false, self, false)
	for cp in [Vector2(c.x + 9, c.y + 3)]:  # una sola chimenea, en el faldón delantero
		box(Vector3(1.6, 10.6, 1.1), Vector3(cp.x, y + 7.3, cp.y), _mat.ladrillo, false, self)
		box(Vector3(1.8, 0.16, 1.3), Vector3(cp.x, y + 11.9, cp.y), _mat.cimiento, false, self, false)
		box(Vector3(1.9, 0.28, 1.4), Vector3(cp.x, y + 12.7, cp.y), _mat.cimiento, false, self, false)
		for k in 3:
			cyl(0.13, 0.17, 0.5, Vector3(cp.x - 0.48 + k * 0.48, y + 13.09, cp.y), _mat.terracota, self, 8)
	# torre redonda con techo cónico (esquina delantera oeste)
	var t0 := cell_to_world("baja", 0, 8)
	# tambor de la torre: toca la pared de la sala de música sin entrar en ella y sobresale hacia el oeste y el sur
	var rt := 4.2
	var tc := t0 + Vector3(3.0, 0, 5.0)
	var th := lvl_y(3) + 1.0
	# tambor de la torre: mapeado por UV (no triplanar: en una superficie curva el triplanar hace bandas)
	(_mat.fachada_torre as ShaderMaterial).set_shader_parameter("casa", Vector4(house_rect.position.x, house_rect.position.y, house_rect.size.x, house_rect.size.y))
	var tambor := cyl(rt, rt, th, tc + Vector3(0, th * 0.5 - 0.02, 0), _mat.fachada_torre, self, 48)
	tambor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cyl(0.0, rt + 1.0, 9.0, tc + Vector3(0, th + 4.5, 0), _mat.tejado, self, 24)
	cyl(0.04, 0.06, 0.9, tc + Vector3(0, th + 9.2, 0), _mat.metal, self, 6)
	for lv in 3:
		for k in 6:
			var a := TAU * k / 6.0 + 0.3
			var wp := tc + Vector3(cos(a) * (rt + 0.05), lvl_y(lv) + 1.9, sin(a) * (rt + 0.05))
			if house_rect.grow(-0.12).has_point(Vector2(wp.x, wp.z)):
				continue  # ventana que caería dentro de una sala
			var nd := Node3D.new()
			nd.position = wp
			nd.rotation.y = -a
			add_child(nd)
			box(Vector3(0.1, 2.0, 1.1), Vector3.ZERO, _mat.vela if (k == 2 and lv == 2) else _mat.vidrio, false, nd, false)
			box(Vector3(0.12, 2.0, 0.04), Vector3(0.02, 0, 0), _mat.marco_ventana, false, nd, false)
			box(Vector3(0.12, 0.04, 1.1), Vector3(0.02, 0.25, 0), _mat.marco_ventana, false, nd, false)
			for s2 in [-1.0, 1.0]:
				box(Vector3(0.14, 2.25, 0.12), Vector3(0.04, 0, s2 * 0.61), _mat.piedra_clara, false, nd, false)
			box(Vector3(0.26, 0.1, 1.45), Vector3(0.08, -1.05, 0), _mat.piedra_clara, false, nd, false)
			box(Vector3(0.26, 0.16, 1.5), Vector3(0.08, 1.15, 0), _mat.piedra_clara, false, nd, false)
			for s2 in [-1.0, 1.0]:
				box(Vector3(0.16, 0.22, 0.08), Vector3(0.08, 1.0, s2 * 0.66), _mat.piedra_clara, false, nd, false)

## Decoración victoriana de madera tallada («gingerbread»): hastiales con tejas en escama, tablas de alero
## caladas con colgantes, cercha decorativa y pináculo en cada vértice, aro en los óculos; friso de
## dentículos bajo la cornisa; en la torre, banda de escamas, ménsulas bajo el alero y remate con bola; en
## el pórtico, friso de husillos y ménsulas curvas. Todo sin colisión.
func _decoracion_victoriana() -> void:
	var r := house_rect
	var c := r.get_center()
	var y := lvl_y(2) + 3.45
	var tr: Material = _mat.piedra_clara
	var escamas := _fachada_mat("Escamas", 0.5, Color(0.95, 0.95, 0.95))
	escamas.set_shader_parameter("suciedad", 0.9)
	# --- hastiales delanteros ---
	for sx in [-r.size.x * 0.22, r.size.x * 0.2]:
		var gx: float = c.x + sx
		var zf := r.end.y + 1.0
		# tejas en escama en la parte alta del hastial (la de abajo sigue de tablas)
		var h := 5.2
		var esc := MeshInstance3D.new()
		var em := PrismMesh.new()
		em.size = Vector3(13.0 * h / 7.0, h, 0.04)
		esc.mesh = em
		esc.material_override = escamas
		esc.position = Vector3(gx, y + 7.0 - h * 0.5, zf + 0.03)
		esc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(esc)
		# moldura horizontal donde empiezan las escamas
		box(Vector3(13.0 * h / 7.0 + 0.3, 0.16, 0.12), Vector3(gx, y + 7.0 - h, zf + 0.07), tr, false, self, false)
		# tablas de alero caladas a lo largo de los dos faldones, con colgantes torneados
		var ang := atan2(7.8, 7.25)
		var largo := sqrt(7.8 * 7.8 + 7.25 * 7.25)
		for lado in [-1.0, 1.0]:
			var mid := Vector3(gx + lado * 7.25 * 0.5, y + 3.9 - 0.32, r.end.y + 1.12)
			var tabla := box(Vector3(largo, 0.42, 0.07), mid, tr, false, self, false)
			tabla.rotation.z = -lado * ang
			var n := int(largo / 0.55)
			for k in range(1, n):
				var t := float(k) / n
				var p := Vector3(gx + lado * 7.25 * (1.0 - t), y + 7.8 * t - 0.6, r.end.y + 1.12)
				cyl(0.035, 0.05, 0.3, p, tr, self, 6)
				cyl(0.06, 0.06, 0.07, p + Vector3(0, -0.17, 0), tr, self, 8)
			# remate tallado en el pie del faldón
			box(Vector3(0.35, 0.8, 0.1), Vector3(gx + lado * 7.1, y - 0.2, r.end.y + 1.12), tr, false, self, false)
		# cercha decorativa en el vértice: pendolón, tirante, tornapuntas y abanico de listones
		var ap := Vector3(gx, y + 7.8 - 0.35, r.end.y + 1.14)
		box(Vector3(0.16, 2.0, 0.12), ap + Vector3(0, -1.0, 0), tr, false, self, false)
		cyl(0.09, 0.05, 0.4, ap + Vector3(0, -2.2, 0), tr, self, 8)
		var ancho_t := 2.0 * 2.0 * 7.25 / 7.8
		box(Vector3(ancho_t, 0.14, 0.12), ap + Vector3(0, -1.85, 0), tr, false, self, false)
		# pináculo con aguja sobre el vértice
		var cima := Vector3(gx, y + 7.8 + 0.05, r.end.y + 0.9)
		box(Vector3(0.18, 0.4, 0.18), cima + Vector3(0, 0.2, 0), tr, false, self, false)
	# --- friso de dentículos bajo la cornisa de toda la casa ---
	var yd := lvl_y(2) + 3.2 - 0.4
	for lado in 4:
		var horiz := lado < 2
		var l := r.size.x if horiz else r.size.y
		var n := int(l / 0.32)
		for k in n:
			var t := -l * 0.5 + 0.16 + k * 0.32
			var p := Vector3(c.x + t, yd, (r.position.y - 0.33) if lado == 0 else (r.end.y + 0.33)) if horiz else Vector3((r.position.x - 0.33) if lado == 2 else (r.end.x + 0.33), yd, c.y + t)
			box(Vector3(0.14, 0.16, 0.12) if horiz else Vector3(0.12, 0.16, 0.14), p, tr, false, self, false)
	# --- torre: banda de escamas en lo alto, moldura, ménsulas bajo el alero y remate con bola ---
	var t0 := cell_to_world("baja", 0, 8)
	var tc := t0 + Vector3(3.0, 0, 5.0)
	var rt := 4.2
	var th := lvl_y(3) + 1.0
	var esc_t := ShaderMaterial.new()
	esc_t.shader = load("res://zarek/torre.gdshader")
	esc_t.set_shader_parameter("albedo_tex", load("res://zarek/texturas/Escamas/color.jpg"))
	esc_t.set_shader_parameter("normal_tex", load("res://zarek/texturas/Escamas/normal.jpg"))
	esc_t.set_shader_parameter("rough_tex", load("res://zarek/texturas/Escamas/rough.jpg"))
	esc_t.set_shader_parameter("color", Vector3(0.85, 0.85, 0.85))
	esc_t.set_shader_parameter("uv_escala", Vector2(TAU * rt / 2.0, 1.8 / 1.25))
	esc_t.set_shader_parameter("casa", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
	var banda := cyl(rt + 0.04, rt + 0.04, 1.8, tc + Vector3(0, th - 0.9, 0), esc_t, self, 48)
	banda.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for hy in [th - 1.85, th - 0.05]:
		var mold := cyl(rt + 0.13, rt + 0.13, 0.16, tc + Vector3(0, hy, 0), tr, self, 48)
		mold.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in 20:
		var a := TAU * k / 20.0
		var p := tc + Vector3(cos(a) * (rt + 0.35), th - 0.3, sin(a) * (rt + 0.35))
		if r.grow(-0.3).has_point(Vector2(p.x, p.z)):
			continue
		var men := box(Vector3(0.62, 0.42, 0.12), p, tr, false, self, false)
		men.rotation.y = -a
	cyl(0.22, 0.22, 0.4, tc + Vector3(0, th + 9.0 + 0.1, 0), _mat.metal, self, 10).scale = Vector3(1, 1.1, 1)

## Tablas arrancadas y colgando en la fachada: huecos negros donde faltan tablas y alguna tabla suelta,
## torcida y medio caída, lejos de las ventanas. Solo decorado.
func _tablas_rotas() -> void:
	var r := house_rect
	var rng := RandomNumberGenerator.new()
	rng.seed = 1987
	var fach: Material = _mat.fachada
	var torre := Rect2(r.position.x - 1.5, cell_to_world("baja", 0, 8).z - 1.5, 3 * CELL + 3.0, 3 * CELL + 4.5)
	for lado in 4:
		var horiz := lado < 2
		var l := r.size.x if horiz else r.size.y
		var fuera := Vector3(0, 0, -1 if lado == 0 else 1) if horiz else Vector3(-1 if lado == 2 else 1, 0, 0)
		var ej := Vector3(1, 0, 0) if horiz else Vector3(0, 0, 1)
		var origen := Vector3(r.position.x, 0, r.position.y if lado == 0 else r.end.y) if horiz else Vector3(r.position.x if lado == 2 else r.end.x, 0, r.position.y)
		var puestos := 0
		var intentos := 0
		while puestos < int(l / 2.6) and intentos < 300:
			intentos += 1
			var u := rng.randf_range(1.0, l - 1.0)
			var yy := rng.randf_range(0.9, lvl_y(2) - 0.6)
			var p := origen + ej * u + Vector3(0, yy, 0)
			if torre.has_point(Vector2(p.x, p.z)):
				continue
			var mal := false
			for w in ventanas_info:
				var cw: Vector3 = w.c
				if absf(cw.y - lvl_y(level_of(yy))) < 0.5 and Vector2(cw.x - p.x, cw.z - p.z).length() < 1.6:
					mal = true
			if absf(yy - lvl_y(1)) < 0.5:
				mal = true  # impostas
			if mal:
				continue
			puestos += 1
			var ancho := rng.randf_range(0.8, 2.2)
			var alto := 0.19 * rng.randi_range(1, 4)
			var cara := p + fuera * 0.14
			var hueco := box(Vector3(ancho, alto, 0.02) if horiz else Vector3(0.02, alto, ancho), cara, _mat.oscuro, false, self, false)
			hueco.set_meta("rota", true)
			# trozos de las tablas que faltan: una colgando torcida, a veces otra astillada en el borde
			var tabla := box(Vector3(ancho * rng.randf_range(0.6, 1.1), 0.18, 0.035) if horiz else Vector3(0.035, 0.18, ancho * rng.randf_range(0.6, 1.1)), cara + fuera * 0.05 - Vector3(0, alto * 0.5 + 0.12, 0) + ej * rng.randf_range(-0.2, 0.2), fach, false, self, false)
			var giro := rng.randf_range(0.25, 0.7) * (1 if rng.randf() < 0.5 else -1)
			if horiz:
				tabla.rotation.z = giro
			else:
				tabla.rotation.x = giro
			if rng.randf() < 0.5:
				box(Vector3(0.25, 0.18, 0.04) if horiz else Vector3(0.04, 0.18, 0.25), cara + fuera * 0.03 + ej * (ancho * 0.5 + 0.1) + Vector3(0, alto * 0.5 - 0.09, 0), fach, false, self, false)

## Prisma vertical de planta poligonal (lista de puntos xz en orden, sentido horario visto desde arriba):
## caras laterales hacia fuera y, si se pide, tapa arriba y abajo.
func _prisma(pts: Array, y0: float, y1: float, mat: Material, tapas := true) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in pts.size() - 1:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var a0 := Vector3(a.x, y0, a.y); var b0 := Vector3(b.x, y0, b.y)
		var a1 := Vector3(a.x, y1, a.y); var b1 := Vector3(b.x, y1, b.y)
		for v in [a0, b0, b1, a0, b1, a1]:
			st.set_uv(Vector2(v.x + v.z, v.y))
			st.add_vertex(v)
	if tapas:
		for k in range(1, pts.size() - 2):
			var p0: Vector2 = pts[0]; var p1: Vector2 = pts[k]; var p2: Vector2 = pts[k + 1]
			for v in [Vector3(p0.x, y1, p0.y), Vector3(p1.x, y1, p1.y), Vector3(p2.x, y1, p2.y)]:
				st.set_uv(Vector2(v.x + v.z, v.y))
				st.add_vertex(v)
			for v in [Vector3(p0.x, y0, p0.y), Vector3(p2.x, y0, p2.y), Vector3(p1.x, y0, p1.y)]:
				st.set_uv(Vector2(v.x + v.z, v.y))
				st.add_vertex(v)
	st.generate_normals()
	st.generate_tangents()  # mismo formato que las cajas: así la fusión de mallas las junta bien
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	return mi

## Mirador saliente de tres caras bajo cada hastial (estilo Reina Ana): nace sobre el tejadillo de la veranda
## con ménsulas talladas y colgantes; columnillas torneadas en los cantos; paneles en relieve bajo cada
## ventana; ventanas altas con montante superior y guardapolvo con ménsulas; banda de escamas entre plantas;
## cornisa con dentículos y ménsulas; y un tejadillo de pizarra en faldones con crestería de hierro.
func _mirador_en(p0: Vector3, yaw: float, y0: float, mensulas: bool) -> void:
	var antes := get_child_count()
	var tr: Material = _mat.piedra_clara
	var esc := _fachada_mat("Escamas", 0.5, Color(0.95, 0.95, 0.95))
	var panel := _pbr("Wood049", 0.8, Color(0.22, 0.21, 0.2), 1.0, 0.8)
	var zf := 0.12
	var y1 := lvl_y(2) + 2.55      # cornisa del mirador; encima va su tejadillo, bajo el hastial
	var ab := 2.3                  # medio ancho junto al muro
	var af := 1.35                 # medio ancho del frente
	var sal := 1.0                 # cuánto sale
	var ang_l := atan2(-(ab - af), sal)
	var gx := 0.0
	var pts := [Vector2(gx - ab, zf), Vector2(gx - af, zf + sal), Vector2(gx + af, zf + sal), Vector2(gx + ab, zf)]
	var crece := func(g: float) -> Array:
		return [Vector2(gx - ab - g, zf), Vector2(gx - af - g * 0.6, zf + sal + g), Vector2(gx + af + g * 0.6, zf + sal + g), Vector2(gx + ab + g, zf)]
	_prisma(_al_reves(pts), y0, y1, _mat.fachada)
	# zócalo moldurado, banda de escamas entre plantas y cornisa en tres escalones
	_prisma(_al_reves(crece.call(0.14)), y0 - 0.12, y0 + 0.2, tr)
	_prisma(_al_reves(crece.call(0.06)), y0 + 0.2, y0 + 0.3, tr)
	_prisma(_al_reves(crece.call(0.1)), lvl_y(2) - 0.4, lvl_y(2) - 0.28, tr)
	_prisma(_al_reves(crece.call(0.03)), lvl_y(2) - 0.28, lvl_y(2) + 0.22, esc)
	_prisma(_al_reves(crece.call(0.1)), lvl_y(2) + 0.22, lvl_y(2) + 0.34, tr)
	_prisma(_al_reves(crece.call(0.05)), y1 - 0.45, y1 - 0.3, tr)
	_prisma(_al_reves(crece.call(0.14)), y1 - 0.12, y1, tr)
	_prisma(_al_reves(crece.call(0.26)), y1, y1 + 0.12, tr)
	# dentículos y ménsulas bajo la cornisa, a lo largo de las tres caras
	for k in 3:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var l := a.distance_to(b)
		var giro: float = [ang_l, 0.0, -ang_l][k]
		var fuera := Vector2(-(b.y - a.y), b.x - a.x).normalized()
		var nd := int(l / 0.2)
		for j in nd:
			var q := a.lerp(b, (j + 0.5) / nd) + fuera * 0.08
			var d := box(Vector3(0.08, 0.1, 0.12), Vector3(q.x, y1 - 0.2, q.y), tr, false, self, false)
			d.rotation.y = giro
		for j in 3:
			var q := a.lerp(b, (j + 0.5) / 3.0) + fuera * 0.14
			var m := box(Vector3(0.1, 0.32, 0.22), Vector3(q.x, y1 - 0.2, q.y), tr, false, self, false)
			m.rotation.y = giro
	# ménsulas talladas con colgante bajo el mirador (si nace en alto)
	for k in (4 if mensulas else 0):
		var u := lerpf(-af + 0.15, af - 0.15, k / 3.0)
		var men := box(Vector3(0.16, 0.7, 0.85), Vector3(gx + u, y0 - 0.38, zf + sal - 0.42), tr, false, self, false)
		men.rotation.x = -0.32
		box(Vector3(0.2, 0.12, 0.2), Vector3(gx + u, y0 - 0.12, zf + sal - 0.05), tr, false, self, false)
		cyl(0.07, 0.03, 0.32, Vector3(gx + u, y0 - 0.34, zf + sal - 0.05), tr, self, 8)
	# columnillas torneadas en los cuatro cantos, con basa y capitel
	for p in pts:
		var pp: Vector2 = p
		var cp := Vector3(pp.x, 0, pp.y + 0.03)
		for tramo in [[y0 + 0.3, lvl_y(2) - 0.4], [lvl_y(2) + 0.34, y1 - 0.45]]:
			var ya: float = tramo[0]
			var yb: float = tramo[1]
			cyl(0.06, 0.07, yb - ya - 0.3, cp + Vector3(0, (ya + yb) * 0.5, 0), tr, self, 8)
			cyl(0.1, 0.1, 0.15, cp + Vector3(0, ya + 0.08, 0), tr, self, 8)
			cyl(0.11, 0.07, 0.15, cp + Vector3(0, yb - 0.08, 0), tr, self, 8)
			cyl(0.09, 0.09, 0.06, cp + Vector3(0, (ya + yb) * 0.5, 0), tr, self, 8)
	# ventanas: frente y caras inclinadas, en el primer piso y en el ático
	var caras := [[Vector2(gx, zf + sal), 0.0, 1.05], [(pts[0] + pts[1]) * 0.5, ang_l, 0.62], [(pts[2] + pts[3]) * 0.5, -ang_l, 0.62]]
	var niveles := [0, 1, 2] if y0 < 1.0 else [1, 2]
	for lv in niveles:
		var yv := lvl_y(lv) + (1.0 if lv == 1 else 0.7)
		var hv := 2.3 if lv == 1 else 1.35
		for cf in caras:
			var p2: Vector2 = cf[0]
			var nd2 := Node3D.new()
			nd2.position = Vector3(p2.x, yv, p2.y)
			nd2.rotation.y = cf[1]
			add_child(nd2)
			var w: float = cf[2]
			# panel en relieve bajo la ventana
			if lv == niveles[0]:
				box(Vector3(w, 0.55, 0.03), Vector3(0, -0.42, 0.02), panel, false, nd2, false)
				box(Vector3(w + 0.1, 0.06, 0.06), Vector3(0, -0.13, 0.04), tr, false, nd2, false)
				box(Vector3(w + 0.1, 0.06, 0.06), Vector3(0, -0.72, 0.04), tr, false, nd2, false)
				box(Vector3(w * 0.6, 0.25, 0.04), Vector3(0, -0.42, 0.04), tr, false, nd2, false)
			# cristal con montante arriba (vidrios pequeños) y guillotina
			box(Vector3(w, hv, 0.04), Vector3(0, hv * 0.5, 0.02), _mat.vidrio, false, nd2, false)
			box(Vector3(0.035, hv * 0.78, 0.06), Vector3(0, hv * 0.39, 0.04), _mat.marco_ventana, false, nd2, false)
			for hy in [hv * 0.42, hv * 0.78]:
				box(Vector3(w, 0.04, 0.06), Vector3(0, hy, 0.04), _mat.marco_ventana, false, nd2, false)
			for k in 3:
				box(Vector3(0.025, hv * 0.22, 0.06), Vector3(lerpf(-w * 0.5, w * 0.5, (k + 1) / 4.0), hv * 0.89, 0.04), _mat.marco_ventana, false, nd2, false)
			for s in [-1.0, 1.0]:
				box(Vector3(0.09, hv + 0.1, 0.08), Vector3(s * (w * 0.5 + 0.045), hv * 0.5, 0.05), tr, false, nd2, false)
			box(Vector3(w + 0.26, 0.08, 0.16), Vector3(0, -0.04, 0.08), tr, false, nd2, false)
			# guardapolvo con ménsulas
			box(Vector3(w + 0.34, 0.12, 0.22), Vector3(0, hv + 0.14, 0.1), tr, false, nd2, false)
			box(Vector3(w + 0.2, 0.08, 0.12), Vector3(0, hv + 0.04, 0.06), tr, false, nd2, false)
			for s in [-1.0, 1.0]:
				box(Vector3(0.07, 0.2, 0.14), Vector3(s * (w * 0.5 + 0.1), hv + 0.0, 0.08), tr, false, nd2, false)
	# tejadillo de pizarra en faldones contra la fachada, con crestería
	var base: Array = crece.call(0.3)
	var tope := [Vector2(gx - ab + 0.3, zf), Vector2(gx - af + 0.35, zf + 0.35), Vector2(gx + af - 0.35, zf + 0.35), Vector2(gx + ab - 0.3, zf)]
	_tejadillo(_al_reves(base), _al_reves(tope), y1 + 0.12, y1 + 1.05)
	for k in 3:
		var a: Vector2 = tope[k]
		var b: Vector2 = tope[k + 1]
		var l := a.distance_to(b)
		var n := maxi(int(l / 0.18), 1)
		for j in n + 1:
			var q := a.lerp(b, float(j) / n)
			box(Vector3(0.02, 0.3 if j % 2 == 0 else 0.2, 0.02), Vector3(q.x, y1 + 1.2, q.y), _mat.metal, false, self, false)
		var mm := (a + b) * 0.5
		var rail := box(Vector3(l, 0.025, 0.025), Vector3(mm.x, y1 + 1.33, mm.y), _mat.metal, false, self, false)
		rail.rotation.y = -atan2(b.y - a.y, b.x - a.x)
	if not mensulas:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(ab * 2.0, y1, sal + 0.12)
		cs.shape = bs
		sb.add_child(cs)
		sb.position = Vector3(0, y1 * 0.5, (sal + 0.12) * 0.5)
		add_child(sb)
	# todo lo construido (en el origen, mirando a +z) se lleva a la fachada que toque: se aplica la colocación a
	# cada pieza directamente (sin nodo intermedio, para que la fusión de mallas las junte bien)
	var colocar := Transform3D(Basis(Vector3.UP, yaw), p0)
	for k in range(antes, get_child_count()):
		var n := get_child(k)
		if n is Node3D:
			(n as Node3D).transform = colocar * (n as Node3D).transform
		# las mallas hechas a mano (cuerpo, bandas, tejadillo) no entran en la fusión: giradas salían invisibles
		if n is MeshInstance3D and (n as MeshInstance3D).mesh is ArrayMesh:
			n.set_meta("dyn", true)
	var fuera := Vector3(sin(yaw), 0, cos(yaw))
	var lat := Vector3(cos(yaw), 0, -sin(yaw))
	var ctr := p0 + fuera * 0.7
	huellas_miradores.append(Rect2(Vector2(ctr.x, ctr.z) - Vector2(absf(lat.x) * 2.6 + absf(fuera.x) * 0.9, absf(lat.z) * 2.6 + absf(fuera.z) * 0.9), Vector2(absf(lat.x) * 5.2 + absf(fuera.x) * 1.8, absf(lat.z) * 5.2 + absf(fuera.z) * 1.8)))

var huellas_miradores: Array[Rect2] = []

## Miradores: dos en el frente (sobre la veranda, bajo los hastiales), dos detrás y uno en cada costado
## (estos nacen del suelo).
func _miradores() -> void:
	var r := house_rect
	var c := r.get_center()
	for sx in [-r.size.x * 0.22, r.size.x * 0.2]:
		_mirador_en(Vector3(c.x + sx, 0, r.end.y), 0.0, lvl_y(1) - 0.15, true)
		_mirador_en(Vector3(c.x + sx, 0, r.position.y), PI, 0.3, false)
	_mirador_en(Vector3(r.position.x, 0, r.position.y + 9.0), -PI * 0.5, 0.3, false)
	_mirador_en(Vector3(r.end.x, 0, r.position.y + 10.0), PI * 0.5, 0.3, false)

func _al_reves(a: Array) -> Array:
	var b := a.duplicate()
	b.reverse()
	return b

## Faldones de un tejadillo entre un contorno abajo y otro arriba (mismo número de puntos), abierto por detrás.
func _tejadillo(abajo: Array, arriba: Array, y0: float, y1: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in abajo.size() - 1:
		var a0 := Vector3(abajo[k].x, y0, abajo[k].y)
		var b0 := Vector3(abajo[k + 1].x, y0, abajo[k + 1].y)
		var a1 := Vector3(arriba[k].x, y1, arriba[k].y)
		var b1 := Vector3(arriba[k + 1].x, y1, arriba[k + 1].y)
		for v in [a0, b0, b1, a0, b1, a1]:
			st.set_uv(Vector2(v.x + v.z, v.y))
			st.add_vertex(v)
	# remate plano arriba
	for k in range(1, arriba.size() - 2):
		for v in [Vector3(arriba[0].x, y1, arriba[0].y), Vector3(arriba[k + 1].x, y1, arriba[k + 1].y), Vector3(arriba[k].x, y1, arriba[k].y)]:
			st.set_uv(Vector2(v.x + v.z, v.y))
			st.add_vertex(v)
	st.generate_normals()
	st.generate_tangents()  # mismo formato que las cajas: así la fusión de mallas las junta bien
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat.tejado
	add_child(mi)

## Chimeneas exteriores de ladrillo pegadas a los muros de los dos extremos: suben desde el suelo y pasan por
## encima del tejado, con pecho escalonado y remate de piedra.
func _chimeneas_laterales() -> void:
	var r := house_rect
	var c := r.get_center()
	var cima := lvl_y(2) + 3.45 + 13.6
	for lado in [-1.0, 1.0]:
		var x: float = (r.position.x - 0.55) if lado < 0 else (r.end.x + 0.55)
		var z := c.y - 4.5
		box(Vector3(1.1, 7.0, 2.6), Vector3(x, 3.5, z), _mat.ladrillo, true, self)
		var pecho := box(Vector3(1.1, 1.2, 2.6), Vector3(x - lado * 0.0, 7.4, z), _mat.ladrillo, false, self)
		pecho.scale = Vector3(1, 1, 0.8)
		box(Vector3(1.0, cima - 7.6, 1.5), Vector3(x, 7.6 + (cima - 7.6) * 0.5, z), _mat.ladrillo, false, self)
		for hy in [lvl_y(1), lvl_y(2), cima - 1.0]:
			box(Vector3(1.2, 0.16, 1.7), Vector3(x, hy, z), _mat.cimiento, false, self, false)
		box(Vector3(1.3, 0.28, 1.8), Vector3(x, cima + 0.1, z), _mat.cimiento, false, self, false)
		for k in 3:
			cyl(0.13, 0.17, 0.55, Vector3(x, cima + 0.5, z - 0.45 + k * 0.45), _mat.terracota, self, 8)

## Cuerpo central que sobresale sobre la entrada: balcón volado sobre la veranda con arquería de madera
## tallada y barandilla; encima, un cuerpo saliente con ventana palladiana (arco de medio punto entre dos
## ventanas estrechas) y un gran hastial propio, más alto que los otros dos, con escamas, tablas caladas y
## cercha; y en lo alto del tejado, un mirador cuadrado acristalado con tejado a cuatro aguas y crestería.
func _frente_balcon() -> void:
	var r := house_rect
	var c := r.get_center()
	var tr: Material = _mat.piedra_clara
	var esc := _fachada_mat("Escamas", 0.5, Color(0.95, 0.95, 0.95))
	var x7 := cell_to_world("alta", 5, 0).x     # el cuerpo central abarca el recibidor (antes celdas 7-11)
	var x11 := cell_to_world("alta", 9, 0).x
	var cx := (x7 + x11) * 0.5
	var sal := 2.1                       # cuánto sobresale el cuerpo central
	var zf := r.end.y + sal
	var yb := lvl_y(1)                   # suelo del balcón
	var alto := 3.0
	var ye := yb + alto + 0.45           # arranque del cuerpo de arriba
	var y_alero := lvl_y(2) + 3.45
	# --- suelo del balcón volado (sobre la veranda), con canto moldurado y ménsulas debajo ---
	box(Vector3(x11 - x7 + 0.4, 0.22, sal + 0.1), Vector3(cx, yb - 0.11, r.end.y + sal * 0.5), _mat.madera_vieja, true, self, false)
	box(Vector3(x11 - x7 + 0.6, 0.14, 0.2), Vector3(cx, yb - 0.08, zf + 0.05), tr, false, self, false)
	for k in 6:
		var x := lerpf(x7 + 0.3, x11 - 0.3, k / 5.0)
		var m := box(Vector3(0.14, 0.45, 0.7), Vector3(x, yb - 0.4, zf - 0.35), tr, false, self, false)
		m.rotation.x = -0.4
	# --- arquería: cuatro columnas torneadas en el borde, arcos rebajados y friso calado ---
	var xs: Array[float] = []
	for k in 4:
		xs.append(lerpf(x7 + 0.15, x11 - 0.15, k / 3.0))
	var zc := zf - 0.15
	for x in xs:
		box(Vector3(0.36, 0.25, 0.36), Vector3(x, yb + 0.12, zc), tr, false, self, false)
		cyl(0.11, 0.13, alto - 0.6, Vector3(x, yb + 0.25 + (alto - 0.6) * 0.5, zc), tr, self, 10)
		for hy in [1.0, 2.0]:
			cyl(0.16, 0.16, 0.1, Vector3(x, yb + hy, zc), tr, self, 10)
		cyl(0.21, 0.13, 0.16, Vector3(x, yb + alto - 0.28, zc), tr, self, 10)
		box(Vector3(0.34, 0.12, 0.34), Vector3(x, yb + alto - 0.14, zc), tr, false, self, false)
		_static_cyl(0.15, alto, Vector3(x, yb + alto * 0.5, zc))
	for k in 3:
		var a: float = xs[k] + 0.2
		var b: float = xs[k + 1] - 0.2
		var m := (a + b) * 0.5
		var semi := (b - a) * 0.5
		for j in 10:
			var t0 := PI * j / 10.0
			var t1 := PI * (j + 1) / 10.0
			var p0 := Vector2(m - cos(t0) * semi, yb + alto - 0.1 + sin(t0) * 0.38)
			var p1 := Vector2(m - cos(t1) * semi, yb + alto - 0.1 + sin(t1) * 0.38)
			var seg := box(Vector3(p0.distance_to(p1) + 0.03, 0.12, 0.12), Vector3((p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5, zc), tr, false, self, false)
			seg.rotation.z = atan2(p1.y - p0.y, p1.x - p0.x)
		var nh := int((b - a) / 0.13)
		for j in nh:
			var x := lerpf(a, b, (j + 0.5) / nh)
			var ay := yb + alto - 0.1 + sin(acos(clampf((x - m) / semi, -1, 1))) * 0.38
			var top := ye - 0.05
			if top - ay > 0.08:
				cyl(0.016, 0.016, top - ay, Vector3(x, (top + ay) * 0.5, zc), tr, self, 4)
	# --- barandilla del balcón: frente y costados ---
	var tramos := []
	for k in 3:
		tramos.append([Vector3(xs[k] + 0.2, yb, zc), Vector3(xs[k + 1] - 0.2, yb, zc)])
	tramos.append([Vector3(x7 + 0.15, yb, r.end.y + 0.15), Vector3(x7 + 0.15, yb, zc - 0.2)])
	tramos.append([Vector3(x11 - 0.15, yb, r.end.y + 0.15), Vector3(x11 - 0.15, yb, zc - 0.2)])
	for t in tramos:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var l := a.distance_to(b)
		var m := (a + b) * 0.5
		var horiz := absf(a.z - b.z) < 0.01
		box(Vector3(l, 0.08, 0.12) if horiz else Vector3(0.12, 0.08, l), m + Vector3(0, 0.95, 0), tr, false, self, false)
		box(Vector3(l, 0.07, 0.1) if horiz else Vector3(0.1, 0.07, l), m + Vector3(0, 0.2, 0), tr, false, self, false)
		var nb := int(l / 0.15)
		for k in nb:
			var q := a.lerp(b, (k + 0.5) / nb)
			cyl(0.025, 0.04, 0.72, q + Vector3(0, 0.57, 0), tr, self, 6)
		_choque(Vector3(l, 1.4, 0.15) if horiz else Vector3(0.15, 1.4, l), m + Vector3(0, 0.7, 0))
	# --- cuerpo saliente de arriba, sobre la arquería, con ventana palladiana ---
	var ancho := x11 - x7 + 0.3
	box(Vector3(ancho, y_alero - ye, sal), Vector3(cx, (ye + y_alero) * 0.5, r.end.y + sal * 0.5), _mat.fachada, false, self)
	box(Vector3(ancho + 0.3, 0.26, sal + 0.15), Vector3(cx, ye - 0.05, r.end.y + sal * 0.5 + 0.05), tr, false, self, false)
	box(Vector3(ancho + 0.3, 0.2, sal + 0.15), Vector3(cx, y_alero - 0.1, r.end.y + sal * 0.5 + 0.05), tr, false, self, false)
	for s in [-1.0, 1.0]:
		box(Vector3(0.22, y_alero - ye, 0.22), Vector3(cx + s * ancho * 0.5, (ye + y_alero) * 0.5, zf), tr, false, self, false)
	var yv := ye + 0.75
	var hv := 2.2
	var vf := zf + 0.02
	# ventana central de medio punto
	box(Vector3(1.5, hv, 0.04), Vector3(cx, yv + hv * 0.5, vf), _mat.vidrio, false, self, false)
	var arco_v := cyl(0.75, 0.75, 0.04, Vector3(cx, yv + hv, vf), _mat.vidrio, self, 20)
	arco_v.rotation.x = PI * 0.5
	for j in 12:
		var t0 := PI * j / 12.0
		var t1 := PI * (j + 1) / 12.0
		var p0 := Vector2(cx - cos(t0) * 0.85, yv + hv + sin(t0) * 0.85)
		var p1 := Vector2(cx - cos(t1) * 0.85, yv + hv + sin(t1) * 0.85)
		var seg := box(Vector3(p0.distance_to(p1) + 0.03, 0.16, 0.12), Vector3((p0.x + p1.x) * 0.5, (p0.y + p1.y) * 0.5, vf + 0.04), tr, false, self, false)
		seg.rotation.z = atan2(p1.y - p0.y, p1.x - p0.x)
	box(Vector3(0.22, 0.32, 0.14), Vector3(cx, yv + hv + 0.88, vf + 0.06), tr, false, self, false)  # clave
	box(Vector3(0.04, hv + 0.7, 0.06), Vector3(cx, yv + (hv + 0.7) * 0.5, vf + 0.03), _mat.marco_ventana, false, self, false)
	box(Vector3(1.5, 0.04, 0.06), Vector3(cx, yv + hv * 0.55, vf + 0.03), _mat.marco_ventana, false, self, false)
	box(Vector3(1.5, 0.05, 0.06), Vector3(cx, yv + hv, vf + 0.03), _mat.marco_ventana, false, self, false)
	# ventanas estrechas a los lados y pilastras
	for s in [-1.0, 1.0]:
		var vx: float = cx + s * 1.55
		box(Vector3(0.65, hv * 0.85, 0.04), Vector3(vx, yv + hv * 0.425, vf), _mat.vidrio, false, self, false)
		box(Vector3(0.65, 0.04, 0.06), Vector3(vx, yv + hv * 0.5, vf + 0.03), _mat.marco_ventana, false, self, false)
		box(Vector3(0.95, 0.14, 0.18), Vector3(vx, yv + hv * 0.85 + 0.07, vf + 0.06), tr, false, self, false)
		for p in [-1.0, 1.0]:
			box(Vector3(0.14, hv + 0.2, 0.12), Vector3(cx + s * (0.83 + (0.0 if p * s < 0 else 1.13)), yv + (hv + 0.2) * 0.5 - 0.1, vf + 0.05), tr, false, self, false)
	box(Vector3(3.9, 0.12, 0.24), Vector3(cx, yv - 0.08, vf + 0.1), tr, false, self, false)
	# --- gran hastial central, más alto y adelantado ---
	var gw := 7.4
	var gh := 6.6
	var gz := zf - 1.6
	var hast := MeshInstance3D.new()
	var hm := PrismMesh.new()
	hm.size = Vector3(gw, gh, 3.2)
	hast.mesh = hm
	hast.material_override = _mat.fachada
	hast.position = Vector3(cx, y_alero + gh * 0.5, gz)
	add_child(hast)
	var es := MeshInstance3D.new()
	var em := PrismMesh.new()
	em.size = Vector3(gw * 0.75, gh * 0.75, 0.04)
	es.mesh = em
	es.material_override = esc
	es.position = Vector3(cx, y_alero + gh - gh * 0.375, gz + 1.62)
	add_child(es)
	box(Vector3(gw * 0.75 + 0.3, 0.16, 0.12), Vector3(cx, y_alero + gh * 0.25, gz + 1.66), tr, false, self, false)
	var tj := MeshInstance3D.new()
	var tm := PrismMesh.new()
	tm.size = Vector3(gw + 1.1, gh + 0.55, 3.7)
	tj.mesh = tm
	tj.material_override = _mat.tejado
	tj.position = Vector3(cx, y_alero + (gh + 0.55) * 0.5 - 0.05, gz - 0.35)
	add_child(tj)
	var ang := atan2(gh + 0.55, (gw + 1.1) * 0.5)
	var largo := sqrt(pow(gh + 0.55, 2) + pow((gw + 1.1) * 0.5, 2))
	for s in [-1.0, 1.0]:
		var tb := box(Vector3(largo, 0.4, 0.07), Vector3(cx + s * (gw + 1.1) * 0.25, y_alero + (gh + 0.55) * 0.5 - 0.3, gz + 1.7), tr, false, self, false)
		tb.rotation.z = -s * ang
		var n := int(largo / 0.5)
		for k in range(1, n):
			var t := float(k) / n
			var p := Vector3(cx + s * (gw + 1.1) * 0.5 * (1.0 - t), y_alero + (gh + 0.55) * t - 0.6, gz + 1.7)
			cyl(0.035, 0.05, 0.28, p, tr, self, 6)
	# ventana del ático en el hastial y cercha en el vértice
	var wy := y_alero + 1.6
	box(Vector3(1.0, 1.5, 0.04), Vector3(cx, wy + 0.75, gz + 1.63), _mat.vidrio, false, self, false)
	box(Vector3(0.04, 1.5, 0.06), Vector3(cx, wy + 0.75, gz + 1.66), _mat.marco_ventana, false, self, false)
	for s in [-1.0, 1.0]:
		box(Vector3(0.13, 1.7, 0.08), Vector3(cx + s * 0.57, wy + 0.75, gz + 1.68), tr, false, self, false)
	box(Vector3(1.35, 0.1, 0.18), Vector3(cx, wy - 0.05, gz + 1.7), tr, false, self, false)
	box(Vector3(1.4, 0.16, 0.14), Vector3(cx, wy + 1.62, gz + 1.69), tr, false, self, false)
	var ap := Vector3(cx, y_alero + gh + 0.2, gz + 1.72)
	box(Vector3(0.16, 1.8, 0.12), ap + Vector3(0, -0.9, 0), tr, false, self, false)
	box(Vector3(1.9, 0.14, 0.12), ap + Vector3(0, -1.65, 0), tr, false, self, false)
	cyl(0.09, 0.05, 0.35, ap + Vector3(0, -1.95, 0), tr, self, 8)
	box(Vector3(0.2, 0.45, 0.2), Vector3(cx, y_alero + gh + 0.8, gz + 1.5), tr, false, self, false)
	# --- mirador cuadrado en lo alto del tejado (sobre la cumbrera) ---
	var ycum := lvl_y(2) + 3.45 + 12.5
	var mc := Vector3(cx, ycum - 0.3, c.y)
	var lado := 3.4
	var hm2 := 2.6
	box(Vector3(lado, hm2, lado), mc + Vector3(0, hm2 * 0.5, 0), _mat.fachada, false, self)
	box(Vector3(lado + 0.3, 0.25, lado + 0.3), mc + Vector3(0, 0.1, 0), tr, false, self, false)
	box(Vector3(lado + 0.45, 0.22, lado + 0.45), mc + Vector3(0, hm2 + 0.05, 0), tr, false, self, false)
	for k in 4:
		var giro := PI * 0.5 * k
		var fuera := Vector3(sin(giro), 0, cos(giro))
		var lat := Vector3(cos(giro), 0, -sin(giro))
		for s in [-0.75, 0.75]:
			var p: Vector3 = mc + fuera * (lado * 0.5 + 0.02) + lat * s + Vector3(0, 1.35, 0)
			var v := box(Vector3(0.6, 1.5, 0.04), p, _mat.vidrio, false, self, false)
			v.rotation.y = giro
			var f := box(Vector3(0.6, 0.04, 0.06), p + Vector3(0, 0.15, 0) + fuera * 0.02, _mat.marco_ventana, false, self, false)
			f.rotation.y = giro
		for s in [-1.0, 0.0, 1.0]:
			var pp := box(Vector3(0.14, hm2 - 0.3, 0.1), mc + fuera * (lado * 0.5 + 0.04) + lat * s * 1.55 + Vector3(0, hm2 * 0.5, 0), tr, false, self, false)
			pp.rotation.y = giro
	cyl(0.0, lado * 0.82, 2.4, mc + Vector3(0, hm2 + 1.35, 0), _mat.tejado, self, 4).rotation.y = PI * 0.25
	cyl(0.08, 0.08, 0.2, mc + Vector3(0, hm2 + 2.6, 0), _mat.metal, self, 8)
	cyl(0.02, 0.04, 0.6, mc + Vector3(0, hm2 + 2.95, 0), _mat.metal, self, 6)

## Alrededores de la casa: arbustos crecidos, ortigas y helechos pegados a los cimientos y delante de la
## veranda, hierba alta y matojos por el jardín abandonado, árboles muertos, tocones, farolas de gas a los
## lados del camino de entrada (solo una encendida, temblando), dos estatuas y un banco viejo.
func _entorno_casa() -> void:
	var r := house_rect
	var rng := RandomNumberGenerator.new()
	rng.seed = 1888
	var cx := _portada.x if _portada != Vector3.INF else r.get_center().x
	var veranda := Rect2(cell_to_world("baja", 3, 0).x + 0.6, r.end.y, r.end.x - 3.1 - cell_to_world("baja", 3, 0).x - 0.6, 2.8)
	var torre := Rect2(r.position.x - 1.3, cell_to_world("baja", 0, 8).z - 1.3, 3 * CELL + 2.6, 3 * CELL + 2.6)
	# zonas que no se tocan: caminos, agua, edificios y la propia casa
	var evitar: Array[Rect2] = [r.grow(0.35), veranda.grow(0.3), Rect2(cx - 2.6, r.end.y, 5.2, 40.0)]
	for z in plan.exterior.zonas:
		var t: String = z[1]
		var nm: String = z[0]
		if nm.begins_with("Bosque") or nm.begins_with("Terrenos"):
			continue
		if t in ["camino", "agua", "edificio"] or nm.begins_with("Fuente") or nm.begins_with("Pozo"):
			evitar.append(Rect2(float(z[2]) * CELL, float(z[3]) * CELL, float(z[4]) * CELL, float(z[5]) * CELL).grow(0.6))
	var libre := func(p: Vector2) -> bool:
		if not grounds_rect.grow(-1.0).has_point(p):
			return false
		for e in evitar:
			if e.has_point(p):
				return false
		return true
	var plantas := {"shrub_01": [], "shrub_02": [], "shrub_03": [], "shrub_04": [], "nettle_plant": [], "fern_02": [], "grass_medium_01": [], "dry_branches_medium_01": []}
	var pon := func(nm: String, p: Vector2, s0: float, s1: float) -> void:
		# nada que asome por dentro de la casa: las matas grandes pegadas a los cimientos atravesaban los muros y
		# parecían plantas creciendo en las salas
		# (se mide hasta la casa y hasta la torre, que sobresale: antes solo contaba la casa y por la torre asomaban
		# helechos dentro)
		var dentro_m := _dist_edificio(p)
		var radio_max := 0.45 * s1 if nm.begins_with("shrub") or nm == "fern_02" or nm == "nettle_plant" else 0.3 * s1
		if r.has_point(p) or dentro_m < radio_max:
			return
		var sc := rng.randf_range(s0, minf(s1, maxf(s0, dentro_m / 0.45)))
		plantas[nm].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(p.x, -0.02, p.y)))
	var arbustos := ["shrub_01", "shrub_02", "shrub_03", "shrub_04"]
	# 1) franja pegada a los cimientos, en los cuatro lados (y delante de la veranda)
	var franjas := [[Vector2(r.position.x, r.position.y - 1.6), Vector2(r.end.x, r.position.y - 1.6)],
		[Vector2(r.position.x - 1.6, r.position.y), Vector2(r.position.x - 1.6, r.end.y)],
		[Vector2(r.end.x + 1.6, r.position.y), Vector2(r.end.x + 1.6, r.end.y)],
		[Vector2(veranda.position.x, veranda.end.y + 1.0), Vector2(veranda.end.x, veranda.end.y + 1.0)]]
	for f in franjas:
		var a: Vector2 = f[0]
		var b: Vector2 = f[1]
		var l := a.distance_to(b)
		var u := 0.6
		while u < l:
			var p := a.lerp(b, u / l) + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4))
			u += rng.randf_range(1.0, 2.2)
			if absf(p.x - cx) < 2.6 and (p.y > r.end.y or p.y < r.position.y):
				continue  # la entrada y la puerta trasera
			if torre.has_point(p):
				continue
			var en_mirador := false
			for hm in huellas_miradores:
				if hm.grow(0.2).has_point(p):
					en_mirador = true
			if en_mirador:
				continue
			var cual := rng.randf()
			if cual < 0.55:
				pon.call(arbustos[rng.randi_range(0, 3)], p, 1.7, 2.8)
			elif cual < 0.75:
				pon.call("nettle_plant", p, 1.5, 2.3)
			else:
				pon.call("fern_02", p, 1.6, 2.5)
			for k in 2:
				pon.call("grass_medium_01", p + Vector2(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.8, 0.8)), 1.5, 2.6)
	# alrededor de la torre: arbustos siguiendo el círculo
	var tc := cell_to_world("baja", 0, 8) + Vector3(3.0, 0, 5.0)
	for k in 9:
		var ang := PI * 0.35 + PI * 1.1 * k / 8.0
		var p := Vector2(tc.x, tc.z) + Vector2(cos(ang), sin(ang)) * rng.randf_range(5.0, 5.6)
		if not r.grow(0.3).has_point(p):
			pon.call(arbustos[rng.randi_range(0, 3)], p, 1.8, 2.8)
	# 2) jardín abandonado: matas de hierba alta, ortigas y ramas secas por todo el terreno
	var n := 0
	var intentos := 0
	var total := 520 if quality >= 2 else 320
	while n < total and intentos < total * 6:
		intentos += 1
		var p := Vector2(rng.randf_range(grounds_rect.position.x, grounds_rect.end.x), rng.randf_range(grounds_rect.position.y, grounds_rect.end.y))
		if not libre.call(p):
			continue
		n += 1
		var cual := rng.randf()
		if cual < 0.7:
			pon.call("grass_medium_01", p, 1.5, 2.8)
		elif cual < 0.85:
			pon.call("nettle_plant", p, 1.4, 2.2)
		elif cual < 0.93:
			pon.call(arbustos[rng.randi_range(0, 3)], p, 1.4, 2.4)
		else:
			pon.call("dry_branches_medium_01", p, 0.8, 1.3)
	for nm in plantas:
		_multi_planta(nm, plantas[nm])
	# 3) árboles muertos y tocones cerca de la casa
	var muertos := ["muerto_roble", "muerto_fresno", "muerto_roble_2", "muerto_alamo"]
	var sitios := [Vector2(r.position.x - 7.0, r.end.y + 9.0), Vector2(r.end.x + 7.5, r.end.y + 7.0), Vector2(r.position.x - 6.0, r.position.y + 6.0), Vector2(cx + 13.0, r.end.y + 16.0), Vector2(r.end.x + 6.0, r.position.y + 4.0)]
	for k in sitios.size():
		var p: Vector2 = sitios[k]
		if not libre.call(p):
			continue
		var malla := _malla_glb("res://zarek/arboles/%s.glb" % muertos[k % muertos.size()])
		if malla == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = malla
		var sc := rng.randf_range(1.1, 1.5)
		mi.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(p.x, -0.05, p.y))
		add_child(mi)
		_static_cyl(0.4, 4.0, Vector3(p.x, 2.0, p.y))
	for p in [Vector2(cx - 9.0, r.end.y + 12.0), Vector2(cx + 8.0, r.end.y + 5.5), Vector2(r.position.x - 3.5, r.end.y + 4.0)]:
		if libre.call(p):
			_prop("tree_stump_0%d" % rng.randi_range(1, 2), Vector3(p.x, 0, p.y), rng.randf() * TAU, 1.2)
	# 4) farolas de gas a los dos lados del camino de entrada; solo una sigue encendida
	var enc := 0
	for k in 3:
		for s in [-1.0, 1.0]:
			var p := Vector3(cx + s * 3.3, 0, r.end.y + 6.0 + k * 8.0)
			if not grounds_rect.has_point(Vector2(p.x, p.z)):
				continue
			var f := _prop("street_lamp_01", p, (PI * 0.5) * -s, 1.0)
			if f != null and enc == 0 and k == 1 and s > 0:
				enc += 1
				var luz := OmniLight3D.new()
				luz.light_color = Color(1.0, 0.68, 0.35)
				luz.light_energy = 1.1
				luz.omni_range = 7.0
				luz.position = p + Vector3(0, 3.0, 0)
				add_child(luz)
				_luz_farola = luz
	# 5) dos estatuas a los lados del camino y un banco viejo junto a la torre
	for s in [-1.0, 1.0]:
		var p := Vector3(cx + s * 5.5, 0, r.end.y + 12.0)
		if libre.call(Vector2(p.x, p.z)):
			_prop("gothic_statue", p, 0.0, 1.0)
	var pb := Vector2(tc.x - 2.0, tc.z + 7.0)
	if libre.call(pb):
		_prop("painted_wooden_bench", Vector3(pb.x, 0, pb.y), PI * 0.15, 1.0)

var _luz_farola: OmniLight3D

## Tejado más rico: dos hastiales también en la fachada de atrás (iguales a los de delante), hastiales
## acabados en los dos extremos del tejado (pared con escamas, ventanas, tablas caladas y cercha) y bandas
## de pizarra en escama a lo largo de los faldones, como en los tejados victorianos de pizarra de colores.
func _techo_rico() -> void:
	var r := house_rect
	var c := r.get_center()
	var y := lvl_y(2) + 3.45
	var tr: Material = _mat.piedra_clara
	var esc := _fachada_mat("Escamas", 0.5, Color(0.95, 0.95, 0.95))
	var esc_tejado := _fachada_mat("Escamas", 0.45, Color(0.6, 0.62, 0.68))
	esc_tejado.set_shader_parameter("suciedad", 1.3)
	esc_tejado.set_shader_parameter("rugosidad_min", 0.85)
	esc_tejado.set_shader_parameter("especular", 0.15)
	# --- hastiales de atrás ---
	var zb := r.position.y
	for sx in [-r.size.x * 0.22, r.size.x * 0.2]:
		var gx: float = c.x + sx
		var g := MeshInstance3D.new()
		var gp := PrismMesh.new()
		gp.size = Vector3(13.0, 7.0, 4.0)
		g.mesh = gp
		g.material_override = _mat.fachada
		g.position = Vector3(gx, y + 3.5, zb + 1.0)
		add_child(g)
		var gr := MeshInstance3D.new()
		var grm := PrismMesh.new()
		grm.size = Vector3(14.5, 7.8, 5.0)
		gr.mesh = grm
		gr.material_override = _mat.tejado
		gr.position = Vector3(gx, y + 3.9, zb + 1.6)
		add_child(gr)
		_adorno_hastial(Vector3(gx, y, zb - 1.0), PI, 13.0, 7.0, 7.25, 7.8, esc)
	# --- hastiales en los dos extremos del tejado principal ---
	var ancho := r.size.y + 1.5
	for lado in [-1.0, 1.0]:
		var x: float = (r.position.x - 0.78) if lado < 0 else (r.end.x + 0.78)
		var w := MeshInstance3D.new()
		var wm := PrismMesh.new()
		wm.size = Vector3(ancho - 2.4, 12.5 - 1.4, 0.08)
		w.mesh = wm
		w.material_override = _mat.fachada
		w.position = Vector3(x, y + (12.5 - 1.4) * 0.5 + 0.05, c.y)
		w.rotation.y = PI * 0.5
		add_child(w)
		_adorno_hastial(Vector3(x, y, c.y), lado * PI * 0.5, ancho - 2.4, 12.5 - 1.4, ancho * 0.5, 12.5, esc, true)
	# --- bandas de pizarra en escama en los dos faldones largos ---
	var mitad := r.size.y * 0.5 + 0.75
	var ang := atan2(12.5, mitad)
	var largo := sqrt(mitad * mitad + 12.5 * 12.5)
	for frente in [1.0, -1.0]:
		for t in [0.22, 0.5, 0.74]:
			var zc: float = c.y + frente * mitad * (1.0 - t)
			var yc: float = y + 12.5 * t
			var nrm := Vector3(0, cos(ang), frente * sin(ang))
			var banda := box(Vector3(r.size.x + 1.4, 0.02, largo * 0.09), Vector3(c.x, yc, zc) + nrm * 0.04, esc_tejado, false, self, false)
			banda.rotation.x = frente * ang

## Adornos de un hastial: escamas en la parte alta, moldura, dos ventanas del ático, tablas de alero caladas
## con colgantes, cercha en el vértice y remate. `p`: centro de la base del hastial en su cara exterior;
## `giro`: hacia dónde mira (0 = +z); `w`/`h`: triángulo de pared; `semi`/`alto`: faldones del tejado.
func _adorno_hastial(p: Vector3, giro: float, w: float, h: float, semi: float, alto: float, esc: Material, grande := false) -> void:
	var tr: Material = _mat.piedra_clara
	var nd := Node3D.new()
	nd.position = p
	nd.rotation.y = giro
	add_child(nd)
	var he := h * 0.72
	var es := MeshInstance3D.new()
	var em := PrismMesh.new()
	em.size = Vector3(w * he / h, he, 0.04)
	es.mesh = em
	es.material_override = esc
	es.position = Vector3(0, h - he * 0.5, 0.05)
	nd.add_child(es)
	box(Vector3(w * he / h + 0.3, 0.16, 0.12), Vector3(0, h - he, 0.08), tr, false, nd, false)
	# ventanas del ático
	var wy := 1.3 if not grande else 1.8
	for vx in ([-0.85, 0.85] if not grande else [-2.2, -0.75, 0.75, 2.2]):
		var c := Vector3(vx, wy, 0.06)
		box(Vector3(0.95, 1.55, 0.04), c + Vector3(0, 0.78, 0), _mat.vidrio, false, nd, false)
		box(Vector3(0.04, 1.55, 0.06), c + Vector3(0, 0.78, 0.03), _mat.marco_ventana, false, nd, false)
		box(Vector3(0.95, 0.04, 0.06), c + Vector3(0, 0.95, 0.03), _mat.marco_ventana, false, nd, false)
		for s in [-1.0, 1.0]:
			box(Vector3(0.12, 1.75, 0.08), c + Vector3(s * 0.53, 0.78, 0.05), tr, false, nd, false)
		box(Vector3(1.25, 0.1, 0.18), c + Vector3(0, -0.04, 0.08), tr, false, nd, false)
		box(Vector3(1.3, 0.16, 0.14), c + Vector3(0, 1.66, 0.07), tr, false, nd, false)
	# tablas de alero caladas con colgantes
	var ang := atan2(alto, semi)
	var largo := sqrt(alto * alto + semi * semi)
	for s in [-1.0, 1.0]:
		var tb := box(Vector3(largo, 0.42, 0.07), Vector3(s * semi * 0.5, alto * 0.5 - 0.32, 0.14), tr, false, nd, false)
		tb.rotation.z = -s * ang
		var n := int(largo / 0.55)
		for k in range(1, n):
			var t := float(k) / n
			cyl(0.035, 0.05, 0.3, Vector3(s * semi * (1.0 - t), alto * t - 0.6, 0.14), tr, nd, 6)
		box(Vector3(0.35, 0.8, 0.1), Vector3(s * (semi - 0.15), -0.2, 0.14), tr, false, nd, false)
	# cercha en el vértice y remate
	var ap := Vector3(0, alto - 0.35, 0.16)
	box(Vector3(0.16, 2.0, 0.12), ap + Vector3(0, -1.0, 0), tr, false, nd, false)
	box(Vector3(2.0 * 2.0 * semi / alto, 0.14, 0.12), ap + Vector3(0, -1.85, 0), tr, false, nd, false)
	cyl(0.09, 0.05, 0.4, ap + Vector3(0, -2.2, 0), tr, nd, 8)
	box(Vector3(0.18, 0.4, 0.18), Vector3(0, alto + 0.25, -0.1), tr, false, nd, false)

var _portada := Vector3.INF  # centro de la puerta principal (lo fija _puerta_principal)

## Material con el shader de la torre (mapeado por UV y recortado dentro de la casa) para piezas curvas que
## se meten en las esquinas de la casa sin asomar en las salas.
func _mat_curvo(carpeta: String, color: Vector3, uv: Vector2) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://zarek/torre.gdshader")
	var base := "res://zarek/texturas/%s/" % carpeta
	m.set_shader_parameter("albedo_tex", load(base + "color.jpg"))
	m.set_shader_parameter("normal_tex", load(base + "normal.jpg"))
	m.set_shader_parameter("rough_tex", load(base + "rough.jpg"))
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("uv_escala", uv)
	m.set_shader_parameter("casa", Vector4(house_rect.position.x, house_rect.position.y, house_rect.size.x, house_rect.size.y))
	return m

## Pared invisible de colisión (barandillas por las que no se debe saltar).
func _choque(size: Vector3, pos: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	sb.position = pos
	add_child(sb)

## Veranda victoriana a lo largo de la fachada principal (de la torre al torreón): suelo de tablas, columnas
## torneadas con ménsulas caladas, friso de husillos, tejadillo de pizarra, barandilla de balaustres y, sobre la
## escalinata de la entrada, un frontón con escamas y pináculo. Columnas y barandilla tienen colisión.
func _portico() -> void:
	var r := house_rect
	var tr: Material = _mat.piedra_clara
	var cx := _portada.x if _portada != Vector3.INF else r.get_center().x
	var x0 := cell_to_world("baja", 3, 0).x + 0.6     # justo después de la torre
	var x1 := r.end.x - 3.1                            # antes del torreón de la esquina
	var fondo := 2.8
	var z0 := r.end.y
	var z1 := r.end.y + fondo
	var zc := z1 - 0.25
	var alto := 3.35
	# suelo de tablas sobre un zócalo de piedra
	box(Vector3(x1 - x0, 0.12, fondo), Vector3((x0 + x1) * 0.5, 0.06, (z0 + z1) * 0.5), _mat.madera_vieja, true, self, false)
	box(Vector3(x1 - x0 + 0.1, 0.1, 0.14), Vector3((x0 + x1) * 0.5, 0.05, z1 + 0.02), _mat.cimiento, false, self, false)
	# escalones anchos delante de la entrada
	for k in 2:
		box(Vector3(4.2 - k * 0.4, 0.06, 0.4), Vector3(cx, 0.03 + k * 0.0, z1 + 0.25 + (1 - k) * 0.35), _mat.cimiento, true, self, false)
	# columnas: cada 2,4 m, dejando libre el paso de la entrada
	var xs: Array[float] = []
	var n := int((x1 - x0) / 2.4)
	for k in n + 1:
		var x := lerpf(x0 + 0.2, x1 - 0.2, float(k) / n)
		if absf(x - cx) < 2.7:
			continue  # la entrada lleva su propio par de columnas
		xs.append(x)
	for x in xs:
		box(Vector3(0.36, 0.3, 0.36), Vector3(x, 0.27, zc), tr, false, self, false)
		cyl(0.11, 0.13, alto - 0.75, Vector3(x, 0.42 + (alto - 0.75) * 0.5, zc), tr, self, 10)
		for hy in [1.1, 2.3]:
			cyl(0.16, 0.16, 0.12, Vector3(x, hy, zc), tr, self, 10)
		cyl(0.2, 0.13, 0.16, Vector3(x, alto - 0.24, zc), tr, self, 10)
		box(Vector3(0.34, 0.12, 0.34), Vector3(x, alto - 0.1, zc), tr, false, self, false)
		_static_cyl(0.15, alto, Vector3(x, alto * 0.5, zc))
		# ménsulas caladas a los dos lados del capitel
		for s in [-1.0, 1.0]:
			var m1 := box(Vector3(0.62, 0.08, 0.06), Vector3(x + s * 0.24, alto - 0.42, zc), tr, false, self, false)
			m1.rotation.z = s * 0.7
			box(Vector3(0.06, 0.4, 0.06), Vector3(x + s * 0.42, alto - 0.26, zc), tr, false, self, false)
	# vigas, friso de husillos y tejadillo
	box(Vector3(x1 - x0 + 0.3, 0.24, 0.2), Vector3((x0 + x1) * 0.5, alto + 0.08, zc), tr, false, self, false)
	box(Vector3(x1 - x0, 0.06, 0.08), Vector3((x0 + x1) * 0.5, alto - 0.5, zc), tr, false, self, false)
	var nh := int((x1 - x0) / 0.14)
	for k in nh:
		var x := lerpf(x0, x1, (k + 0.5) / nh)
		var hus := cyl(0.018, 0.018, 0.42, Vector3(x, alto - 0.26, zc), tr, self, 5)
		hus.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var techo := box(Vector3(x1 - x0 + 0.6, 0.14, fondo + 0.7), Vector3((x0 + x1) * 0.5, alto + 0.45, (z0 + z1) * 0.5 + 0.2), _mat.tejado, false, self)
	techo.rotation.x = 0.16
	var cielo := box(Vector3(x1 - x0, 0.04, fondo), Vector3((x0 + x1) * 0.5, alto + 0.22, (z0 + z1) * 0.5), _mat.madera_clara, false, self, false)
	cielo.rotation.x = 0.16
	box(Vector3(x1 - x0 + 0.6, 0.22, 0.06), Vector3((x0 + x1) * 0.5, alto + 0.04, z1 + 0.6), tr, false, self, false)
	# barandilla de balaustres entre columnas (con hueco en la entrada) y por los dos costados
	var tramos: Array = []
	var bordes: Array[float] = [x0]
	bordes.append_array(xs)
	bordes.append(x1)
	for k in bordes.size() - 1:
		var a: float = bordes[k]
		var b: float = bordes[k + 1]
		if a < cx and b > cx:
			continue  # la entrada
		tramos.append([Vector3(a + 0.18, 0, zc), Vector3(b - 0.18, 0, zc)])
	tramos.append([Vector3(x0, 0, z0 + 0.2), Vector3(x0, 0, zc)])
	tramos.append([Vector3(x1, 0, z0 + 0.2), Vector3(x1, 0, zc)])
	for t in tramos:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var l := a.distance_to(b)
		if l < 0.3:
			continue
		var m := (a + b) * 0.5
		var horiz := absf(a.z - b.z) < 0.01
		box(Vector3(l, 0.07, 0.1) if horiz else Vector3(0.1, 0.07, l), m + Vector3(0, 0.95, 0), tr, false, self, false)
		box(Vector3(l, 0.06, 0.08) if horiz else Vector3(0.08, 0.06, l), m + Vector3(0, 0.25, 0), tr, false, self, false)
		var nb := int(l / 0.16)
		for k in nb:
			var q := a.lerp(b, (k + 0.5) / nb)
			var bal := cyl(0.025, 0.035, 0.68, q + Vector3(0, 0.6, 0), tr, self, 6)
			bal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_choque(Vector3(l, 1.4, 0.15) if horiz else Vector3(0.15, 1.4, l), m + Vector3(0, 0.7, 0))
	for s in [-1.0, 1.0]:
		var x: float = cx + s * 1.5
		box(Vector3(0.4, 0.3, 0.4), Vector3(x, 0.27, zc), tr, false, self, false)
		cyl(0.13, 0.15, alto - 0.75, Vector3(x, 0.42 + (alto - 0.75) * 0.5, zc), tr, self, 10)
		cyl(0.22, 0.15, 0.16, Vector3(x, alto - 0.24, zc), tr, self, 10)
		_static_cyl(0.16, alto, Vector3(x, alto * 0.5, zc))
	# farolillo colgado sobre la entrada
	cyl(0.012, 0.012, 0.5, Vector3(cx, alto - 0.15, z1 - 0.9), _mat.metal, self, 4)
	cyl(0.1, 0.14, 0.3, Vector3(cx, alto - 0.55, z1 - 0.9), _mat.ventana_luz, self, 6)
	_torreon()

## Torreón de esquina (este): torre redonda volada desde el primer piso sobre una ménsula de piedra, con
## ventanas altas, banda de escamas y un chapitel cónico muy esbelto con pináculo.
func _torreon() -> void:
	var r := house_rect
	var tr: Material = _mat.piedra_clara
	var rc := 2.3
	var cen := Vector3(r.end.x + 0.5, 0, r.end.y + 0.5)
	var y0 := lvl_y(1) - 0.2
	var y1 := lvl_y(2) + 3.45 + 1.2
	var tablas := _mat_curvo("TablasPintadas", Vector3(0.7, 0.7, 0.7), Vector2(TAU * rc / 3.0, (y1 - y0) / 3.0))
	var moldura := _mat_curvo("Plaster007", Vector3(0.46, 0.44, 0.4), Vector2(4.0, 1.0))
	var esc := _mat_curvo("Escamas", Vector3(0.85, 0.85, 0.85), Vector2(TAU * rc / 2.0, 2.2 / 1.25))
	var cuerpo := cyl(rc, rc, y1 - y0, cen + Vector3(0, (y0 + y1) * 0.5, 0), tablas, self, 32)
	cuerpo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# ménsula: cono invertido con anillos que lo sostiene sobre la planta baja
	# ménsula escalonada: anillos que se estrechan hacia abajo y acaban en un colgante torneado
	var radios := [rc + 0.15, rc - 0.25, rc - 0.75, rc - 1.3, rc - 1.75]
	for k in radios.size():
		var rk: float = radios[k]
		cyl(rk, rk, 0.2, cen + Vector3(0, y0 - 0.1 - k * 0.32, 0), moldura, self, 32)
		if k < radios.size() - 1:
			cyl(rk - 0.05, float(radios[k + 1]), 0.12, cen + Vector3(0, y0 - 0.26 - k * 0.32, 0), moldura, self, 32)
	cyl(0.22, 0.32, 0.25, cen + Vector3(0, y0 - 1.75, 0), moldura, self, 12)
	cyl(0.04, 0.2, 0.45, cen + Vector3(0, y0 - 2.08, 0), moldura, self, 12)
	# banda de escamas arriba, molduras y ménsulas bajo el alero
	cyl(rc + 0.04, rc + 0.04, 2.2, cen + Vector3(0, y1 - 1.1, 0), esc, self, 32)
	for hy in [lvl_y(2) - 0.05, y1 - 2.25, y1 - 0.05]:
		cyl(rc + 0.12, rc + 0.12, 0.16, cen + Vector3(0, hy, 0), moldura, self, 32)
	# ventanas en la parte que mira afuera (primer piso y ático)
	for lv in [1, 2]:
		for k in 8:
			var a := TAU * k / 8.0 + PI / 8.0
			var p := cen + Vector3(cos(a) * (rc + 0.03), lvl_y(lv) + 1.75, sin(a) * (rc + 0.03))
			if r.grow(0.2).has_point(Vector2(p.x, p.z)):
				continue
			var nd := Node3D.new()
			nd.position = p
			nd.rotation.y = -a + PI * 0.5
			add_child(nd)
			box(Vector3(0.7, 1.7 if lv == 1 else 1.3, 0.05), Vector3.ZERO, _mat.vidrio, false, nd, false)
			box(Vector3(0.04, 1.7 if lv == 1 else 1.3, 0.07), Vector3(0, 0, 0.02), _mat.moldura, false, nd, false)
			for s in [-1.0, 1.0]:
				box(Vector3(0.1, 1.95 if lv == 1 else 1.5, 0.1), Vector3(s * 0.4, 0, 0.04), tr, false, nd, false)
			box(Vector3(0.95, 0.12, 0.16), Vector3(0, (1.0 if lv == 1 else 0.8), 0.06), tr, false, nd, false)
			box(Vector3(0.9, 0.08, 0.18), Vector3(0, -(0.9 if lv == 1 else 0.7), 0.08), tr, false, nd, false)
	# chapitel cónico con ménsulas, remate y aguja
	for k in 14:
		var a := TAU * k / 14.0
		var p := cen + Vector3(cos(a) * (rc + 0.25), y1 - 0.25, sin(a) * (rc + 0.25))
		if r.grow(-0.2).has_point(Vector2(p.x, p.z)):
			continue
		var men := box(Vector3(0.45, 0.3, 0.1), p, tr, false, self, false)
		men.rotation.y = -a
	cyl(0.0, rc + 0.6, 5.0, cen + Vector3(0, y1 + 2.5, 0), _mat.tejado, self, 28)
	cyl(0.1, 0.1, 0.22, cen + Vector3(0, y1 + 5.0, 0), _mat.metal, self, 10)

# ---------------- exterior ----------------
func _exterior() -> void:
	var ex: Dictionary = plan.exterior
	var W := float(ex.w) * CELL
	var H := float(ex.h) * CELL
	# el bosque se extiende 86 m por cada lado (unas 3 veces la superficie del plano) y el arroyo lo cruza entero
	var E := 36.0 * CELL
	bosque_rect = Rect2(-E, -E, W + 2.0 * E, H + 2.0 * E)
	if not ex.has("_ampliado"):
		ex["_ampliado"] = true
		for z in ex.zonas:
			if String(z[0]).begins_with("Bosque"):
				z[2] = -36; z[3] = -36; z[4] = int(ex.w) + 72; z[5] = int(ex.h) + 72
			elif String(z[0]) == "Arroyo":
				z[2] = -36; z[4] = int(ex.w) + 72
	# el suelo del bosque no pasa por debajo de la casa (si no, tapa la escalera del sótano)
	# cauces de agua: el suelo no pasa por encima (el agua tiene fondo y orillas de verdad)
	var cauces: Array = [house_rect]
	for z in ex.zonas:
		if String(z[0]) in ["Arroyo", "Estanque"]:
			cauces.append(Rect2(float(z[2]) * CELL, float(z[3]) * CELL, float(z[4]) * CELL, float(z[5]) * CELL).grow(1.2))
	# encima de las salas del sótano que quedan fuera de la casa (el aljibe del pozo, los túneles, la capilla) el
	# suelo es una losa fina: la gruesa de 40 cm bajaba más que su techo y desde abajo se veía el suelo del bosque
	# en vez del techo (lo vio Claude en el aljibe)
	var bajo_tierra: Array = []
	for r0 in rooms:
		if int(r0.level) == -1 and not house_rect.encloses(r0.rect as Rect2):
			bajo_tierra.append((r0.rect as Rect2).grow(0.3))
	var sin_losa_gruesa := cauces.duplicate()
	sin_losa_gruesa.append_array(bajo_tierra)
	for gr in _split_holes(bosque_rect, sin_losa_gruesa):
		var grr: Rect2 = gr
		var ground := box(Vector3(grr.size.x, 0.4, grr.size.y), Vector3(grr.get_center().x, -0.2, grr.get_center().y), _mat.bosque, true, self, false)
		ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# (trozos que no se pisan entre sí: dos cajas en el mismo plano parpadeaban)
	var ya_puestas: Array = cauces.duplicate()
	# (con el hueco del pozo y el de la trampilla del túnel: desde abajo se ve el pozo negro, no la losa)
	for k in ["pozo", "tunel"]:
		if pasos_info.has(k):
			ya_puestas.append(pasos_info[k].hueco)
	for bt in bajo_tierra:
		for gr in _split_holes(bt as Rect2, ya_puestas):
			var grr: Rect2 = gr
			var losa := box(Vector3(grr.size.x, 0.1, grr.size.y), Vector3(grr.get_center().x, -0.05, grr.get_center().y), _mat.bosque, true, self, false)
			losa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ya_puestas.append(bt)
	for z in ex.zonas:
		var name: String = z[0]
		var t: String = z[1]
		var r := Rect2(float(z[2]) * CELL, float(z[3]) * CELL, float(z[4]) * CELL, float(z[5]) * CELL)
		if name.begins_with("Terrenos"):
			grounds_rect = r
			for q in _split_holes(r, cauces):  # sin tapar la casa ni el estanque
				var qr: Rect2 = q
				box(Vector3(qr.size.x, 0.05, qr.size.y), Vector3(qr.get_center().x, 0.01, qr.get_center().y), _mat.cesped, false, self, false)
			_stone_wall(r)
		elif t == "camino":
			if name.begins_with("Huerto"):
				_huerto(r)
			for q in _split_holes(r, cauces):
				var qr: Rect2 = q
				box(Vector3(qr.size.x, 0.05, qr.size.y), Vector3(qr.get_center().x, 0.03, qr.get_center().y), _mat.tierra, false, self, false)
		elif t == "agua":
			if name.begins_with("Fuente"):
				_fountain(r)
			elif name.begins_with("Pozo"):
				_well(r)
			else:
				var es_rio := name == "Arroyo"
				var sup := MeshInstance3D.new()
				var pl := PlaneMesh.new()
				# el río: la superficie es más ancha que el cauce; la orilla irregular la corta el propio terreno
				pl.size = Vector2(r.size.x, r.size.y + (2.0 if es_rio else 0.0))
				pl.subdivide_width = int(r.size.x / 2.0)
				pl.subdivide_depth = 4
				sup.mesh = pl
				sup.material_override = _mat_agua(es_rio)
				sup.position = Vector3(r.get_center().x, -0.28, r.get_center().y)
				sup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				sup.set_meta("dyn", true)
				add_child(sup)
				if es_rio:
					_cauce_natural(r.grow(1.2))
					_hojas_rio(r)
					_vida_rio(r)
					_orillas_rio(r.grow(1.2))
					(sup.material_override as ShaderMaterial).set_shader_parameter("borde", 0.32)
				else:
					_cauce(r.grow(1.2), es_rio)
					_orillas(r.grow(1.2), es_rio)
				_sonidos_agua(r, "rio" if es_rio else "rio", 18.0 if es_rio else 12.0, -10.0)
				if es_rio:
					_stream_banks(r)
		elif name == "Laberinto de setos":
			_maze(r)
		elif t == "edificio":
			if name.begins_with("MANSIÓN") or name == "Torre":
				continue
			_shed(name, r)
		elif name == "Porche":
			_porch(r)
	_fronteras()
	var tz := Time.get_ticks_msec()
	_trees(W, H)
	print("ZAREK   bosque %d ms" % (Time.get_ticks_msec() - tz))

func _zone(name: String) -> Rect2:
	for z in plan.exterior.zonas:
		if z[0] == name:
			return Rect2(float(z[2]) * CELL, float(z[3]) * CELL, float(z[4]) * CELL, float(z[5]) * CELL)
	return Rect2()

## El portón de la finca: sus dos hojas (ZarekHuida las cierra con una cadena al entrar en la casa).
var porton_hojas: Array = []
var porton_pos := Vector3.ZERO
var porton_ancho := 6.0
func _stone_wall(r: Rect2) -> void:
	var gz := _zone("Portón")
	var gate_x0 := gz.position.x
	var gate_x1 := gz.end.x
	var hgt := 2.4
	var segs := [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), r.end],
		[r.position, Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), r.end]]
	for s in segs:
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		if absf(a.y - b.y) < 0.01 and absf(a.y - r.end.y) < 0.01:
			_wall_seg(a, Vector2(gate_x0, a.y), hgt)
			_wall_seg(Vector2(gate_x1, a.y), b, hgt)
			for gx in [gate_x0, gate_x1]:
				box(Vector3(1.0, 3.6, 1.0), Vector3(gx, 1.8, a.y), _mat.piedra, true, self)
				cyl(0.0, 0.5, 0.9, Vector3(gx, 4.05, a.y), _mat.piedra, self, 8)
			porton_pos = Vector3((gate_x0 + gate_x1) * 0.5, 0, a.y)
			porton_ancho = gate_x1 - gate_x0
			for side in [-1.0, 1.0]:
				var gp := Node3D.new()
				add_child(gp)
				gp.position = Vector3(gate_x0 if side < 0 else gate_x1, 0, a.y)
				gp.rotation.y = side * 1.9
				gp.set_meta("abierta", side * 1.9)
				porton_hojas.append(gp)
				for k in 9:
					box(Vector3(0.06, 2.8, 0.06), Vector3(-side * (0.3 + k * 0.95), 1.4, 0), _mat.metal, false, gp)
				box(Vector3(8.6, 0.08, 0.08), Vector3(-side * 4.2, 2.6, 0), _mat.metal, false, gp)
				box(Vector3(8.6, 0.08, 0.08), Vector3(-side * 4.2, 0.4, 0), _mat.metal, false, gp)
		else:
			_wall_seg(a, b, hgt)

func _wall_seg(a: Vector2, b: Vector2, hgt: float) -> void:
	var l := a.distance_to(b)
	if l < 0.1:
		return
	var c := (a + b) * 0.5
	var horiz := absf(a.y - b.y) < 0.01
	box(Vector3(l, hgt, 0.6) if horiz else Vector3(0.6, hgt, l), Vector3(c.x, hgt * 0.5, c.y), _mat.piedra, true, self)
	box(Vector3(l, 0.15, 0.8) if horiz else Vector3(0.8, 0.15, l), Vector3(c.x, hgt + 0.07, c.y), _mat.piedra, false, self)

func _static_cyl(r: float, h: float, pos: Vector3) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = r
	sh.height = h
	cs.shape = sh
	sb.add_child(cs)
	sb.position = pos
	add_child(sb)

## Fuente del jardín delantero: fuente de mármol de tres tazas con pila festoneada (modelo real, CC-BY),
## con agua de verdad en cada taza, láminas de agua cayendo de una a otra, el surtidor de arriba, salpicaduras
## y el sonido del agua.
func _fountain(r: Rect2) -> void:
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	var f := _prop("fuente_festoneada", c, 0.0, 1.0, false)
	if f == null:
		cyl(6.0, 6.3, 0.8, c + Vector3(0, 0.4, 0), _mat.marmol, self, 24)
		_static_cyl(6.3, 0.8, c + Vector3(0, 0.4, 0))
		return
	_static_cyl(3.2, 0.9, c + Vector3(0, 0.45, 0))
	_static_cyl(0.7, 4.0, c + Vector3(0, 2.0, 0))
	var agua := _mat_agua(false)
	agua.set_shader_parameter("espuma_orilla", 0.06)
	agua.set_shader_parameter("claridad", 0.8)
	agua.set_shader_parameter("color_cerca", Color(0.06, 0.08, 0.075))
	var niveles: Dictionary = {}
	for mi in f.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		for si in m3.mesh.get_surface_count():
			var mat := m3.mesh.surface_get_material(si)
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_color.a < 0.95:
				m3.set_surface_override_material(si, agua)
				m3.set_meta("dyn", true)
				# alturas y radios de cada taza (para colocar las cascadas)
				var vs: PackedVector3Array = m3.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
				for v in vs:
					var w := m3.transform * v
					var k := int(round(w.y * 10.0))
					var rr := Vector2(w.x, w.z).length()
					niveles[k] = maxf(float(niveles.get(k, 0.0)), rr)
	var ks: Array = niveles.keys()
	ks.sort()
	if _ruido_chorro == null:
		_ruido_chorro = NoiseTexture2D.new()
		_ruido_chorro.width = 256
		_ruido_chorro.height = 256
		_ruido_chorro.seamless = true
		var fn := FastNoiseLite.new()
		fn.frequency = 0.04
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_ruido_chorro.noise = fn
	var mch := ShaderMaterial.new()
	mch.shader = load("res://zarek/chorro.gdshader")
	mch.set_shader_parameter("ruido", _ruido_chorro)
	# de cada taza (salvo la pila de abajo) cae una cortina de agua hasta el nivel de la siguiente; el agua de abajo
	# hace anillos y espuma donde cae
	var radios_caida: Array = []
	for i in range(ks.size() - 1, 0, -1):
		if float(niveles[ks[i]]) <= 2.8 and (float(ks[i]) - float(ks[i - 1])) / 10.0 >= 0.3:
			radios_caida.append(float(niveles[ks[i]]) + 0.2)
	while radios_caida.size() < 4:
		radios_caida.append(0.0)
	agua.set_shader_parameter("ondas_centro", Vector2(c.x, c.z))
	agua.set_shader_parameter("ondas_radios", Vector4(radios_caida[0], radios_caida[1], radios_caida[2], radios_caida[3]))
	for i in range(ks.size() - 1, 0, -1):
		var y_arriba := float(ks[i]) / 10.0
		var y_abajo := float(ks[i - 1]) / 10.0
		var rad: float = niveles[ks[i]]
		if rad > 2.8 or y_arriba - y_abajo < 0.3:
			continue
		var alto := y_arriba - y_abajo + 0.02
		var cm := CylinderMesh.new()
		cm.top_radius = rad + 0.06
		cm.bottom_radius = rad + 0.22
		cm.height = alto
		cm.cap_top = false
		cm.cap_bottom = false
		cm.radial_segments = 40
		var cortina := MeshInstance3D.new()
		cortina.mesh = cm
		cortina.material_override = mch
		cortina.position = c + Vector3(0, y_abajo + alto * 0.5, 0)
		cortina.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cortina.set_meta("dyn", true)
		add_child(cortina)
		# salpicaduras donde cae
		var sp := CPUParticles3D.new()
		sp.amount = 40
		sp.lifetime = 0.7
		sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		sp.emission_ring_axis = Vector3.UP
		sp.emission_ring_radius = rad + 0.22
		sp.emission_ring_inner_radius = rad + 0.1
		sp.emission_ring_height = 0.02
		sp.direction = Vector3.UP
		sp.spread = 35.0
		sp.initial_velocity_min = 0.3
		sp.initial_velocity_max = 0.8
		sp.gravity = Vector3(0, -4.0, 0)
		sp.scale_amount_min = 0.5
		sp.scale_amount_max = 1.2
		sp.mesh = _gota_mesh()
		sp.position = c + Vector3(0, y_abajo + 0.03, 0)
		add_child(sp)
	# surtidor de arriba
	if ks.size() > 0:
		var top := float(ks[ks.size() - 1]) / 10.0
		var ch := CPUParticles3D.new()
		ch.amount = 90
		ch.lifetime = 0.9
		ch.direction = Vector3.UP
		ch.spread = 6.0
		ch.initial_velocity_min = 2.4
		ch.initial_velocity_max = 2.8
		ch.gravity = Vector3(0, -9.8, 0)
		ch.scale_amount_min = 0.6
		ch.scale_amount_max = 1.0
		ch.mesh = _gota_mesh()
		ch.position = c + Vector3(0, top + 0.45, 0)
		add_child(ch)
	var son := AudioStreamPlayer3D.new()
	son.stream = AetherSynth.make("fuente")
	son.unit_size = 3.0
	son.max_distance = 22.0
	son.volume_db = -6.0
	son.autoplay = true
	son.position = c + Vector3(0, 1.5, 0)
	add_child(son)

var _ruido_chorro: NoiseTexture2D
var _gota: Mesh
func _gota_mesh() -> Mesh:
	if _gota == null:
		var q := QuadMesh.new()
		q.size = Vector2(0.035, 0.07)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.75, 0.82, 0.88, 0.55)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.roughness = 0.3
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		q.material = m
		_gota = q
	return _gota

## Cauce hundido: fondo de barro y piedras a -0,9 m y orillas en pendiente (se puede salir andando).
# ---------------- río natural ----------------
var _rio_nz: Array = []
## Centro y medio ancho del agua del río en una x (orillas que serpentean y cambian de ancho).
func _rio_forma(r: Rect2, x: float) -> Vector2:
	if _rio_nz.is_empty():
		for k in 3:
			var n := FastNoiseLite.new()
			n.seed = 300 + k
			n.frequency = 0.035 + k * 0.02
			_rio_nz.append(n)
	var c: float = r.get_center().y + (_rio_nz[0] as FastNoiseLite).get_noise_1d(x) * 0.9
	var hw: float = r.size.y * 0.5 - 1.7 + (_rio_nz[1] as FastNoiseLite).get_noise_1d(x) * 0.7
	return Vector2(c, hw)

## Cauce de río natural: una sola malla de terreno con orillas redondeadas que serpentean, fondo hondo en el
## centro y bancos de barro; el agua (a −0,28) la corta el terreno, así la orilla no es una línea recta.
func _cauce_natural(r: Rect2) -> void:
	var fondo := -0.95
	var paso := 1.0
	var nx := int(r.size.x / paso) + 1
	var nz := 18
	var ruido := FastNoiseLite.new()
	ruido.seed = 77
	ruido.frequency = 0.4
	var pts := []
	for ix in nx + 1:
		var x := r.position.x + minf(ix * paso, r.size.x)
		var f := _rio_forma(r, x)
		var fila := []
		for iz in nz + 1:
			var v := float(iz) / nz
			var z := lerpf(r.position.y, r.end.y, v)
			var y := 0.0
			if iz > 0 and iz < nz:
				# distancia al centro relativa al ancho del agua + talud de 1,3 m
				var t := absf(z - f.x) / (f.y + 1.3)
				var perfil := 1.0 - smoothstep(0.55, 1.0, t)
				y = fondo * pow(perfil, 0.7) + ruido.get_noise_2d(x, z) * 0.06 * perfil
				# al borde del hueco del suelo vuelve a 0 sin escalón
				var borde := minf(z - r.position.y, r.end.y - z)
				y *= smoothstep(0.0, 0.6, borde)
			fila.append(Vector3(x, y, z))
		pts.append(fila)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ix in nx:
		for iz in nz:
			var a: Vector3 = pts[ix][iz]
			var b: Vector3 = pts[ix + 1][iz]
			var c: Vector3 = pts[ix][iz + 1]
			var d: Vector3 = pts[ix + 1][iz + 1]
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
			st.add_vertex(b); st.add_vertex(d); st.add_vertex(c)
	st.generate_normals()
	var malla := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = malla
	mi.material_override = _mat.barro
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("dyn", true)
	add_child(mi)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = malla.create_trimesh_shape()
	sb.add_child(cs)
	add_child(sb)
	# cantos rodados en el fondo
	for k in int(r.size.x / 3.0):
		var x := _rng.randf_range(r.position.x, r.end.x)
		var f := _rio_forma(r, x)
		var z := f.x + _rng.randf_range(-f.y, f.y) * 0.8
		_prop("boulder_01", Vector3(x, fondo - 0.08, z), _rng.randf() * TAU, _rng.randf_range(0.15, 0.4), false)

## Orillas del río: vegetación espesa siguiendo la orilla irregular (juncos y hierba en el agua somera, helechos,
## ortigas y arbustos arriba) y rocas medio hundidas en la línea del agua.
func _orillas_rio(r: Rect2) -> void:
	var cerca := {"veg_cattail_plant": [], "grass_medium_01": [], "grass_medium_02": []}
	var arriba := {"fern_02": [], "veg_3d_fern_01": [], "nettle_plant": [], "shrub_03": [], "grass_medium_01": [], "dandelion_01": [], "celandine_01": []}
	var rocas: Array = []
	var musgo: Array = []
	var x := r.position.x
	var puente_x := _zone("Puente viejo").get_center().x
	while x < r.end.x:
		var f := _rio_forma(r, x)
		if absf(x - puente_x) < 2.8:
			x += 0.55
			continue
		for lado in [-1.0, 1.0]:
			# en el agua somera y la misma orilla: juncos y hierba
			for k in 2:
				var d := f.y + _rng.randf_range(-0.15, 0.6)
				var nm: String = (cerca.keys() as Array)[_rng.randi_range(0, cerca.size() - 1)]
				var sc := _rng.randf_range(0.8, 1.4)
				var yy := -0.3 if d < f.y + 0.2 else -0.15
				(cerca[nm] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(x + _rng.randf_range(-0.3, 0.3), yy, f.x + lado * d)))
			# arriba del talud
			for k in 2:
				var d2 := f.y + _rng.randf_range(1.2, 3.2)
				var nm2: String = (arriba.keys() as Array)[_rng.randi_range(0, arriba.size() - 1)]
				var sc2 := _rng.randf_range(0.8, 1.5)
				(arriba[nm2] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc2, sc2, sc2)), Vector3(x + _rng.randf_range(-0.3, 0.3), -0.02, f.x + lado * d2)))
			if _rng.randf() < 0.35:
				var sr := _rng.randf_range(0.35, 1.0)
				rocas.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sr, sr * _rng.randf_range(0.6, 1.0), sr)), Vector3(x, -0.55, f.x + lado * (f.y + _rng.randf_range(-0.4, 0.4)))))
			if _rng.randf() < 0.08:
				var sm := _rng.randf_range(0.25, 0.4)
				musgo.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sm, sm, sm)), Vector3(x, -0.4, f.x + lado * (f.y + 0.6))))
		x += 0.55
	for nm in cerca:
		_multi_planta(nm, cerca[nm])
	for nm in arriba:
		_multi_planta(nm, arriba[nm])
	_multi_planta("boulder_01", rocas)
	_multi_planta("rock_moss_set_02", musgo)

func _cauce(r: Rect2, es_rio: bool) -> void:
	var fondo := -0.95
	var talud := 1.4
	var largo_x := r.size.x >= r.size.y
	var interior := r.grow(-talud)
	box(Vector3(maxf(interior.size.x, 0.5), 0.3, maxf(interior.size.y, 0.5)), Vector3(r.get_center().x, fondo - 0.15, r.get_center().y), _mat.barro, true, self, false)
	# cuatro taludes (o dos en el río largo, con los extremos fuera del mapa)
	var ang := atan2(-fondo, talud)
	var lt := sqrt(talud * talud + fondo * fondo)
	for lado in 4:
		var horiz := lado < 2
		if es_rio and largo_x and not horiz:
			continue
		var l := r.size.x if horiz else r.size.y
		var t := box(Vector3(l if horiz else lt, 0.12, lt if horiz else l), Vector3.ZERO, _mat.bosque, true, self, false)
		var sgn := -1.0 if lado % 2 == 0 else 1.0
		if horiz:
			t.position = Vector3(r.get_center().x, fondo * 0.5, (r.position.y + talud * 0.5) if sgn < 0 else (r.end.y - talud * 0.5))
			t.rotation.x = ang * (1.0 if sgn < 0 else -1.0)
		else:
			t.position = Vector3((r.position.x + talud * 0.5) if sgn < 0 else (r.end.x - talud * 0.5), fondo * 0.5, r.get_center().y)
			t.rotation.z = ang * (-1.0 if sgn < 0 else 1.0)
	# cantos rodados en el fondo
	var n := int(r.size.x * r.size.y / 16.0)
	for k in n:
		var pc := Vector3(_rng.randf_range(interior.position.x, interior.end.x), fondo - 0.1, _rng.randf_range(interior.position.y, interior.end.y))
		_prop("boulder_01", pc, _rng.randf() * TAU, _rng.randf_range(0.15, 0.4), false)
	# algunas piedras grandes con musgo asomando en las orillas
	for k in int(maxf(r.size.x, r.size.y) / 25.0):
		var u := _rng.randf()
		var lado2 := -1.0 if _rng.randf() < 0.5 else 1.0
		var pr := Vector3(lerpf(r.position.x, r.end.x, u), -0.5, r.get_center().y + lado2 * (r.size.y * 0.5 - 0.6)) if es_rio else Vector3(r.get_center().x + lado2 * r.size.x * 0.4, -0.5, lerpf(r.position.y, r.end.y, u))
		_prop("rock_moss_set_02", pr, _rng.randf() * TAU, _rng.randf_range(0.25, 0.4), false)

## Plantas de un GLB repartidas con MultiMesh (con viento si es vegetación).
## Reparte instancias en trozos de 16 m: cada trozo se recorta fuera de cámara, elige su nivel de detalle (LOD)
## según su distancia y desaparece más allá de «hasta» metros (la niebla lo tapa). Un solo MultiMesh gigante
## obligaba a dibujar todo el bosque con el detalle máximo.
## Distancia en planta desde `p` hasta la sala de la planta baja más cercana (0 si cae dentro de una).
func _dist_edificio(p: Vector2) -> float:
	var dmin := INF
	for r in rooms:
		if int(r.level) != 0 or r.type == "jardin":
			continue
		var rc: Rect2 = r.rect
		var dx := maxf(maxf(rc.position.x - p.x, p.x - rc.end.x), 0.0)
		var dz := maxf(maxf(rc.position.y - p.y, p.y - rc.end.y), 0.0)
		dmin = minf(dmin, Vector2(dx, dz).length())
	return dmin

## ¿Cae este punto dentro de una sala de la casa o de la torre (planta baja o más arriba)? La vegetación del
## bosque y del jardín no se pone ahí (antes salían helechos dentro de la torre, que sobresale de la casa).
func _en_edificio(o: Vector3, margen := -0.2) -> bool:
	for r in rooms:
		if int(r.level) >= 0 and r.type != "jardin" and o.y > float(r.y) - 0.5 and o.y < float(r.y) + WALL_H + 0.3 and (r.rect as Rect2).grow(margen).has_point(Vector2(o.x, o.z)):
			return true
	return false

func _mm_trozos(malla: Mesh, xs: Array, sombra: bool, hasta: float, desde := 0.0, pegado_ok := false) -> void:
	var trozos := {}
	var mab := malla.get_aabb()
	for x in xs:
		var o: Vector3 = (x as Transform3D).origin
		# (la hiedra va pegada a la cara de fuera de los muros, a más de 22 cm del eje: lo que quede más cerca está
		# dentro de una sala)
		if _en_edificio(o, 0.12 if pegado_ok else -0.2):
			continue
		# las matas pegadas a la casa o a la torre asomaban por dentro a través del muro
		if not pegado_ok and o.y < 1.5:
			# (con lo que mide de verdad la malla: algunos arbustos tienen más de 2 m de ancho)
			var caja := (x as Transform3D) * mab
			var cerca := false
			for r in rooms:
				if int(r.level) == 0 and r.type != "jardin" and (r.rect as Rect2).grow(0.25).intersects(Rect2(caja.position.x, caja.position.z, caja.size.x, caja.size.z)):
					cerca = true
					break
			if cerca:
				continue
		var k := Vector2i(floori(o.x / 28.0), floori(o.z / 28.0))
		if not trozos.has(k):
			trozos[k] = []
		(trozos[k] as Array).append(x)
	for k in trozos:
		var lista: Array = trozos[k]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malla
		mm.instance_count = lista.size()
		for i in lista.size():
			mm.set_instance_transform(i, lista[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_begin = desde
		mmi.visibility_range_begin_margin = 4.0 if desde > 0.0 else 0.0
		mmi.visibility_range_end = hasta
		mmi.visibility_range_end_margin = 4.0
		add_child(mmi)

var bosque_rect := Rect2()
## Cuánto más grande es el bosque que el plano original (para repartir la misma densidad de árboles y plantas).
func _escala_bosque() -> float:
	var W := float(plan.exterior.w) * CELL
	var H := float(plan.exterior.h) * CELL
	return clampf(bosque_rect.get_area() / (W * H), 1.0, 4.0) if bosque_rect.get_area() > 0.0 else 1.0

## Los límites del mundo tienen sentido: al norte y al oeste montañas de roca demasiado empinadas para subir,
## al este un acantilado, y al sur un barranco sin fondo (caer es mortal). Arriba de todo, árboles gigantes.
func _fronteras() -> void:
	var F := bosque_rect
	var roca := _pbr("Rock022", 0.12, Color(0.55, 0.56, 0.5))
	var roca2 := _pbr("Rock030", 0.1, Color(0.5, 0.5, 0.48))
	roca.cull_mode = BaseMaterial3D.CULL_DISABLED
	roca2.cull_mode = BaseMaterial3D.CULL_DISABLED
	# norte: montaña
	_ladera(Vector3(F.position.x - 30, 0, F.position.y), Vector3(F.end.x + 30, 0, F.position.y), Vector3(0, 0, -1), 42.0, 58.0, roca, 11)
	# oeste: montaña
	_ladera(Vector3(F.position.x, 0, F.end.y + 30), Vector3(F.position.x, 0, F.position.y - 30), Vector3(-1, 0, 0), 38.0, 56.0, roca, 12)
	# este: acantilado casi vertical
	_ladera(Vector3(F.end.x, 0, F.position.y - 30), Vector3(F.end.x, 0, F.end.y + 30), Vector3(1, 0, 0), 34.0, 74.0, roca2, 13)
	# sur: barranco de 34 m de ancho y 60 de hondo; la otra orilla es otro bosque inalcanzable
	var z0 := F.end.y
	var ancho := F.size.x + 60.0
	var cx := F.get_center().x
	_ladera(Vector3(F.end.x + 30, -60, z0), Vector3(F.position.x - 30, -60, z0), Vector3(0, 0, 1), 60.0, 84.0, roca2, 14, true)
	_ladera(Vector3(F.position.x - 30, -60, z0 + 34.0), Vector3(F.end.x + 30, -60, z0 + 34.0), Vector3(0, 0, 1), 60.0, 82.0, roca, 15)
	var otra := box(Vector3(ancho, 0.4, 60.0), Vector3(cx, -0.2, z0 + 34.0 + 32.0), _mat.bosque, false, self, false)
	otra.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fondo := StandardMaterial3D.new()
	fondo.albedo_color = Color(0.01, 0.012, 0.012)
	fondo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	box(Vector3(ancho, 1.0, 50.0), Vector3(cx, -61.0, z0 + 17.0), fondo, true, self, false)
	# rocas sueltas al pie de las montañas
	var rocas: Array = []
	for ld in [[Vector2(F.position.x, F.position.y), Vector2(F.end.x, F.position.y), Vector2(0, 1)],
			[Vector2(F.position.x, F.end.y), Vector2(F.end.x, F.end.y), Vector2(0, -1)],
			[Vector2(F.position.x, F.position.y), Vector2(F.position.x, F.end.y), Vector2(1, 0)],
			[Vector2(F.end.x, F.position.y), Vector2(F.end.x, F.end.y), Vector2(-1, 0)]]:
		var a0: Vector2 = ld[0]
		var a1: Vector2 = ld[1]
		var largo := a0.distance_to(a1)
		var u := 0.0
		while u < largo:
			var q: Vector2 = a0.lerp(a1, u / largo) + (ld[2] as Vector2) * _rng.randf_range(-1.0, 2.5)
			var sc := _rng.randf_range(1.2, 3.2)
			rocas.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc * _rng.randf_range(0.7, 1.3), sc)), Vector3(q.x, -0.3, q.y)))
			u += _rng.randf_range(2.5, 6.0)
	_multi_planta("boulder_01", rocas)

## Ladera de roca entre a y b que sube hacia «afuera»: alto en metros y pendiente en grados (más de 45 no se
## puede subir). Malla con ruido para que parezca roca natural y colisión exacta. «hacia_abajo» la invierte (pared
## que baja desde el suelo, para el barranco).
func _ladera(a: Vector3, b: Vector3, afuera: Vector3, alto: float, grados: float, mat: Material, semilla: int, hacia_abajo := false) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = semilla
	nz.frequency = 0.06
	nz.fractal_octaves = 4
	var largo := a.distance_to(b)
	var nu := int(largo / 3.0) + 1
	var nv := 14
	var fondo_h := alto / tan(deg_to_rad(grados))
	var pts := []
	for iv in nv + 1:
		var fila := []
		var v := float(iv) / nv
		for iu in nu + 1:
			var p0 := a.lerp(b, float(iu) / nu)
			var p := p0 + afuera * (v * fondo_h) + Vector3.UP * (v * alto)
			if hacia_abajo:
				p = p0 + afuera * (-v * fondo_h * 0.2) + Vector3.UP * (v * alto)
			var amp := 1.6 * sin(v * PI) + (0.0 if iv == 0 else 0.4)
			p += afuera * nz.get_noise_2d(p0.x + p0.z, v * 40.0) * amp * 2.0
			p.y += nz.get_noise_2d(p0.x - p0.z + 500.0, v * 40.0) * amp
			if iv == nv and not hacia_abajo:
				p.y += absf(nz.get_noise_1d(p0.x + p0.z)) * 8.0
			fila.append(p)
		pts.append(fila)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iv in nv:
		for iu in nu:
			var q00: Vector3 = pts[iv][iu]
			var q10: Vector3 = pts[iv][iu + 1]
			var q01: Vector3 = pts[iv + 1][iu]
			var q11: Vector3 = pts[iv + 1][iu + 1]
			st.add_vertex(q00); st.add_vertex(q01); st.add_vertex(q10)
			st.add_vertex(q10); st.add_vertex(q01); st.add_vertex(q11)
	st.generate_normals()
	var malla := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = malla
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("dyn", true)
	add_child(mi)
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var forma := malla.create_trimesh_shape()
	(forma as ConcavePolygonShape3D).backface_collision = true
	cs.shape = forma
	sb.add_child(cs)
	add_child(sb)

## Distancia a la que deja de dibujarse una planta u objeto disperso, según su tamaño.
func _alcance(nombre: String) -> float:
	if nombre.begins_with("veg_") and not nombre.contains("fern") and not nombre.contains("cattail"):
		return 14.0
	if nombre.begins_with("grass") or nombre in ["dandelion_01", "celandine_01", "bark_debris_01", "dry_branches_medium_01", "moss_01", "nettle_plant"]:
		return 22.0
	if nombre.contains("fern") or nombre.contains("shrub") or nombre.contains("cattail") or nombre.contains("root"):
		return 30.0
	return 45.0

func _multi_planta(nombre: String, xs: Array) -> void:
	var path := "res://zarek/muebles/%s.glb" % nombre
	if not ResourceLoader.exists(path):
		path = "res://zarek/objetos/%s.glb" % nombre
	if xs.is_empty() or not ResourceLoader.exists(path):
		return
	var raiz: Node3D = (load(path) as PackedScene).instantiate()
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		var xf := _xf_rel(m3, raiz)
		var malla: Mesh = _con_viento(m3.mesh, float(VEG_VIENTO[nombre][0]), float(VEG_VIENTO[nombre][1])) if VEG_VIENTO.has(nombre) else m3.mesh
		var xs2: Array = []
		for x in xs:
			xs2.append((x as Transform3D) * xf)
		_mm_trozos(malla, xs2, false, _alcance(nombre))
	raiz.free()

## Orillas con vida: helechos, hierba alta y ortigas en lo alto del talud, y piedras medio hundidas en el agua.
func _orillas(r: Rect2, es_rio: bool) -> void:
	var plantas := {"fern_02": [], "grass_medium_01": [], "grass_medium_02": [], "nettle_plant": [], "shrub_03": [], "veg_cattail": [], "veg_cattail_plant": [], "veg_3d_fern_01": []}
	var claves: Array = plantas.keys()
	var largo := maxf(r.size.x, r.size.y)
	var paso := 0.7
	var k := 0.0
	while k < largo:
		for lado in [-1.0, 1.0]:
			var u := k + _rng.randf_range(0.0, paso)
			var off := _rng.randf_range(-0.2, 0.8)
			var p: Vector3
			if r.size.x >= r.size.y:
				p = Vector3(r.position.x + u, 0.0, (r.position.y - off) if lado < 0 else (r.end.y + off))
			else:
				p = Vector3((r.position.x - off) if lado < 0 else (r.end.x + off), 0.0, r.position.y + u)
			var nm: String = claves[_rng.randi_range(0, claves.size() - 1)]
			var sc := _rng.randf_range(0.8, 1.5)
			(plantas[nm] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), p))
		k += paso
	for nm in plantas:
		_multi_planta(nm, plantas[nm])
	# piedras en la línea del agua
	var np := int(largo / 3.0)
	for i in np:
		var u := _rng.randf()
		var lado := -1.0 if _rng.randf() < 0.5 else 1.0
		var hund := _rng.randf_range(0.2, 0.9)
		var p: Vector3
		if r.size.x >= r.size.y:
			p = Vector3(lerpf(r.position.x, r.end.x, u), -0.75, r.get_center().y + lado * (r.size.y * 0.5 - hund))
		else:
			p = Vector3(r.get_center().x + lado * (r.size.x * 0.5 - hund), -0.75, lerpf(r.position.y, r.end.y, u))
		_prop("boulder_01", p, _rng.randf() * TAU, _rng.randf_range(0.45, 1.1), false)

var _tex_olas: Array = []
## Material de agua (agua.gdshader) con olas de ruido: río con corriente o agua quieta (pilas, estanque).
func _mat_agua(es_rio: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://zarek/agua.gdshader")
	m.set_shader_parameter("olas", load("res://zarek/texturas/agua/water1_normal_bump.png"))
	m.set_shader_parameter("espuma_ruido", load("res://zarek/texturas/agua/foam_noise.png"))
	if es_rio:
		m.set_shader_parameter("corriente", Vector2(1.0, 0.0))
		m.set_shader_parameter("fuerza", 1.4)
		m.set_shader_parameter("fuerza", 1.1)
		m.set_shader_parameter("velocidad", 0.55)
		m.set_shader_parameter("escala", 0.32)
		m.set_shader_parameter("relieve", 1.8)
		m.set_shader_parameter("espuma", 1.2)
	else:
		m.set_shader_parameter("corriente", Vector2(0.6, 0.4))
		m.set_shader_parameter("fuerza", 0.12)
		m.set_shader_parameter("velocidad", 0.12)
		m.set_shader_parameter("escala", 0.3)
		m.set_shader_parameter("espuma", 0.8)
		m.set_shader_parameter("relieve", 0.5)
	return m

var rio_rect := Rect2()
## Vida en el río: ranas que croan en las orillas y luciérnagas sobre el agua.
func _vida_rio(r: Rect2) -> void:
	rio_rect = r
	var x := r.position.x + 6.0
	while x < r.end.x:
		var f := _rio_forma(r.grow(1.2), x)
		var son := AudioStreamPlayer3D.new()
		son.stream = AetherSynth._frog()
		son.unit_size = 3.0
		son.max_distance = 26.0
		son.volume_db = -8.0
		son.pitch_scale = _rng.randf_range(0.85, 1.2)
		son.autoplay = true
		son.position = Vector3(x, 0.0, f.x + (f.y + 0.5) * (-1.0 if _rng.randf() < 0.5 else 1.0))
		add_child(son)
		x += _rng.randf_range(14.0, 24.0)
	var lu := CPUParticles3D.new()
	lu.amount = 90
	lu.lifetime = 6.0
	lu.preprocess = 6.0
	lu.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	lu.emission_box_extents = Vector3(r.size.x * 0.5, 0.6, r.size.y * 0.5 + 2.0)
	lu.gravity = Vector3(0, 0.02, 0)
	lu.direction = Vector3(1, 0, 0)
	lu.spread = 180.0
	lu.initial_velocity_min = 0.05
	lu.initial_velocity_max = 0.25
	lu.scale_amount_min = 0.6
	lu.scale_amount_max = 1.2
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.set_color(1, Color(1, 1, 1, 0.0))
	g.add_point(0.25, Color(1, 1, 1, 1.0))
	g.add_point(0.5, Color(1, 1, 1, 0.2))
	g.add_point(0.75, Color(1, 1, 1, 1.0))
	lu.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.85, 1.0, 0.4)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var tx := GradientTexture2D.new()
	var g2 := Gradient.new()
	g2.set_color(0, Color(1, 1, 1, 1)); g2.set_color(1, Color(1, 1, 1, 0))
	tx.gradient = g2
	tx.fill = GradientTexture2D.FILL_RADIAL
	tx.fill_from = Vector2(0.5, 0.5); tx.fill_to = Vector2(0.5, 0.0)
	mat.albedo_texture = tx
	q.material = mat
	lu.mesh = q
	lu.position = Vector3(r.get_center().x, 0.7, r.get_center().y)
	lu.visibility_aabb = AABB(Vector3(-r.size.x * 0.5, -1, -r.size.y), Vector3(r.size.x, 3, r.size.y * 2))
	add_child(lu)

## Un pez salta en el río cerca de «cerca»: gotas, anillo que se abre en el agua y chapoteo.
func salto_pez(cerca: Vector3) -> void:
	if rio_rect.size == Vector2.ZERO:
		return
	var x := clampf(cerca.x + _rng.randf_range(-9.0, 9.0), rio_rect.position.x + 2.0, rio_rect.end.x - 2.0)
	var f := _rio_forma(rio_rect.grow(1.2), x)
	var p := Vector3(x, -0.27, f.x + _rng.randf_range(-f.y, f.y) * 0.6)
	var gotas := CPUParticles3D.new()
	gotas.one_shot = true
	gotas.emitting = true
	gotas.amount = 24
	gotas.lifetime = 0.8
	gotas.explosiveness = 0.95
	gotas.direction = Vector3.UP
	gotas.spread = 40.0
	gotas.initial_velocity_min = 1.0
	gotas.initial_velocity_max = 2.2
	gotas.gravity = Vector3(0, -9.8, 0)
	gotas.scale_amount_min = 0.6
	gotas.scale_amount_max = 1.2
	gotas.mesh = _gota_mesh()
	gotas.position = p
	add_child(gotas)
	var anillo := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1, 1)
	anillo.mesh = pm
	var sm := ShaderMaterial.new()
	sm.shader = _shader_anillo()
	anillo.material_override = sm
	anillo.position = p + Vector3(0, 0.01, 0)
	anillo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(anillo)
	var son := AudioStreamPlayer3D.new()
	son.stream = AetherSynth.make("chapoteo")
	son.unit_size = 4.0
	son.max_distance = 30.0
	son.position = p
	add_child(son)
	son.play()
	var tw := create_tween()
	tw.tween_method(func(v: float): sm.set_shader_parameter("t", v); anillo.scale = Vector3.ONE * (0.3 + v * 3.2), 0.0, 1.0, 2.4)
	tw.tween_callback(func(): anillo.queue_free(); gotas.queue_free(); son.queue_free())

var _sh_anillo: Shader
func _shader_anillo() -> Shader:
	if _sh_anillo == null:
		_sh_anillo = Shader.new()
		_sh_anillo.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform float t = 0.0;
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float aro = exp(-pow((d - 0.8) * 9.0, 2.0)) + 0.5 * exp(-pow((d - 0.55) * 12.0, 2.0));
	ALBEDO = vec3(0.55, 0.62, 0.7);
	ALPHA = aro * (1.0 - t) * 0.6;
}
"""
	return _sh_anillo

## Hojas secas y ramitas que bajan flotando por el río (se ve la corriente y el agua deja de parecer un suelo).
func _hojas_rio(r: Rect2) -> void:
	var tramos := int(r.size.x / 30.0) + 1
	for i in tramos:
		var p := CPUParticles3D.new()
		p.amount = 26
		p.lifetime = 30.0
		p.preprocess = 30.0
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(15.0, 0.0, r.size.y * 0.42)
		p.direction = Vector3(1, 0, 0)
		p.spread = 6.0
		p.gravity = Vector3.ZERO
		p.initial_velocity_min = 0.35
		p.initial_velocity_max = 0.7
		p.angle_min = 0.0
		p.angle_max = 360.0
		p.angular_velocity_min = -12.0
		p.angular_velocity_max = 12.0
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.3
		p.particle_flag_rotate_y = true
		p.local_coords = false
		var q := PlaneMesh.new()
		q.size = Vector2(0.09, 0.06)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = _textura_hoja_rio()
		mat.albedo_color = Color(0.5, 0.36, 0.22)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.4
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.6
		q.material = mat
		p.mesh = q
		p.position = Vector3(r.position.x + 15.0 + i * 30.0, -0.26, r.get_center().y)
		p.visibility_aabb = AABB(Vector3(-30, -1, -r.size.y), Vector3(60, 2, r.size.y * 2))
		add_child(p)

var _hoja_rio_tex: ImageTexture
func _textura_hoja_rio() -> ImageTexture:
	if _hoja_rio_tex:
		return _hoja_rio_tex
	var img := Image.create(32, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 32:
			var u := (x - 16.0) / 15.0
			var v := (y - 12.0) / 10.0
			var dentro := u * u + v * v * (1.0 + absf(u) * 0.8) < 1.0
			var tono := 0.8 + 0.2 * sin(x * 0.9) * cos(y * 0.7)
			img.set_pixel(x, y, Color(tono, tono * 0.85, tono * 0.6, 1.0 if dentro else 0.0))
	img.generate_mipmaps()
	_hoja_rio_tex = ImageTexture.create_from_image(img)
	return _hoja_rio_tex

## Rumor de agua repartido a lo largo de una zona (varios emisores 3D en bucle).
func _sonidos_agua(r: Rect2, tipo: String, cada: float, db: float) -> void:
	var largo := maxf(r.size.x, r.size.y)
	var n := maxi(1, int(largo / cada))
	for k in n:
		var sp := AudioStreamPlayer3D.new()
		sp.stream = AetherSynth.make(tipo)
		sp.unit_size = 3.0
		sp.max_distance = cada * 1.2
		sp.volume_db = db
		sp.autoplay = true
		var u := (k + 0.5) / n
		sp.position = Vector3(lerpf(r.position.x, r.end.x, u) if r.size.x >= r.size.y else r.get_center().x, 0.3, r.get_center().y if r.size.x >= r.size.y else lerpf(r.position.y, r.end.y, u))
		add_child(sp)

func _well(r: Rect2) -> void:
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	# el pozo de piedra de verdad (Objaverse, CC-BY); si no está, el de siempre hecho con cajas
	if _prop("t_pozo_piedra", c, 0.6, 1.0, false, self) != null:
		_static_cyl(1.5, 1.0, c + Vector3(0, 0.5, 0))
		return
	cyl(1.6, 1.7, 1.0, c + Vector3(0, 0.5, 0), _mat.piedra, self, 14)
	cyl(1.3, 1.3, 0.05, c + Vector3(0, 0.98, 0), _mat.oscuro, self, 14)
	for s in [-1.0, 1.0]:
		box(Vector3(0.18, 2.6, 0.18), c + Vector3(s * 1.5, 1.3, 0), _mat.madera_vieja, false, self)
	box(Vector3(3.4, 0.15, 0.15), c + Vector3(0, 2.6, 0), _mat.madera_vieja, false, self)
	var p := PrismMesh.new()
	p.size = Vector3(4.0, 1.2, 3.4)
	var roof := MeshInstance3D.new()
	roof.mesh = p
	roof.material_override = _mat.tejado
	roof.position = c + Vector3(0, 3.3, 0)
	add_child(roof)
	_static_cyl(1.7, 1.0, c + Vector3(0, 0.5, 0))

func _stream_banks(r: Rect2) -> void:
	var bx := _zone("Puente viejo").get_center().x
	var bz := r.get_center().y
	var largo := r.size.y + 6.0
	var mv: Material = _mat.madera_vieja
	# vigas maestras sobre las que van las tablas, apoyadas en postes metidos en las orillas
	for s2 in [-1.4, 1.4]:
		box(Vector3(0.22, 0.3, largo), Vector3(bx + s2, 0.12, bz), mv, false, self)
	for zz in [bz - largo * 0.5 + 0.3, bz + largo * 0.5 - 0.3, bz - r.size.y * 0.5 - 0.2, bz + r.size.y * 0.5 + 0.2]:
		for s2 in [-1.4, 1.4]:
			cyl(0.13, 0.15, 1.2, Vector3(bx + s2, -0.35, zz), mv, self, 8)
	# tablas sueltas, gastadas, alguna torcida o rota y una que falta
	var nt := int(largo / 0.27)
	for k in nt:
		var z := bz - largo * 0.5 + 0.135 + k * 0.27
		if k == int(nt * 0.43):
			continue
		var tabla := box(Vector3(3.6 + _rng.randf_range(-0.15, 0.1), 0.055, 0.245), Vector3(bx + _rng.randf_range(-0.06, 0.06), 0.3 + _rng.randf_range(-0.01, 0.015), z), mv, false, self)
		tabla.rotation = Vector3(_rng.randf_range(-0.02, 0.02), _rng.randf_range(-0.03, 0.03), _rng.randf_range(-0.015, 0.015))
		if k == int(nt * 0.7):
			tabla.scale.x = 0.55
			tabla.position.x -= 0.8
			tabla.rotation.z = 0.12
	# suelo transitable del puente (una sola caja invisible)
	var piso := box(Vector3(3.6, 0.1, largo), Vector3(bx, 0.28, bz), mv, true, self)
	piso.visible = false
	piso.set_meta("dyn", true)
	# rampas en las dos puntas: el piso del puente está a 0,33 m y el jugador no sube escalones así
	var alto := 0.33
	var lr := 1.7
	var ang := atan2(alto, lr)
	for lado in ([] if OS.get_environment("SIN_RAMPAS") != "" else [-1.0, 1.0]):
		var z_fin: float = bz + lado * largo * 0.5
		var centro := Vector3(bx, alto * 0.5, z_fin + lado * lr * 0.5)
		var b := Basis(Vector3(1, 0, 0), ang * lado)
		var normal := b * Vector3.UP
		var rampa := box(Vector3(3.6, 0.1, lr / cos(ang) + 0.1), centro - normal * 0.05, mv, true, self)
		rampa.visible = false
		rampa.set_meta("dyn", true)
		rampa.transform = Transform3D(b, centro - normal * 0.05)
		# a la vista: dos tablones inclinados que bajan a la orilla
		for s2 in [-0.9, 0.9]:
			var t := box(Vector3(1.6, 0.05, lr / cos(ang) + 0.1), Vector3.ZERO, mv, false, self)
			t.transform = Transform3D(b, centro + Vector3(s2, 0.0, 0.0) + normal * 0.005)
	# barandillas: postes, pasamanos y tornapuntas en diagonal
	for s2 in [-1.0, 1.0]:
		box(Vector3(0.1, 0.12, largo), Vector3(bx + s2 * 1.75, 1.25, bz), mv, false, self)
		box(Vector3(0.08, 0.08, largo), Vector3(bx + s2 * 1.75, 0.75, bz), mv, false, self)
		for k in 6:
			var zp := bz - largo * 0.5 + 0.2 + k * (largo - 0.4) / 5.0
			box(Vector3(0.13, 1.1, 0.13), Vector3(bx + s2 * 1.75, 0.82, zp), mv, false, self)
			if k < 5:
				var tp := box(Vector3(0.06, 0.06, (largo - 0.4) / 5.0 * 1.05), Vector3(bx + s2 * 1.75, 0.95, zp + (largo - 0.4) / 10.0), mv, false, self)
				tp.rotation.x = 0.32 * (1.0 if k % 2 == 0 else -1.0)

func _maze(r: Rect2) -> void:
	var h := 2.6
	for k in 5:
		var inset := 2.0 + k * 3.2
		var rr := r.grow(-inset)
		if rr.size.x < 2 or rr.size.y < 2:
			break
		var gapx := rr.position.x + rr.size.x * (0.2 + 0.6 * float(k % 2))
		var sides := [[rr.position, Vector2(rr.end.x, rr.position.y)], [Vector2(rr.position.x, rr.end.y), rr.end],
			[rr.position, Vector2(rr.position.x, rr.end.y)], [Vector2(rr.end.x, rr.position.y), rr.end]]
		for i in 4:
			var a: Vector2 = sides[i][0]
			var b: Vector2 = sides[i][1]
			if i == (k % 2):
				_hedge(a, Vector2(gapx - 1.2, a.y), h)
				_hedge(Vector2(gapx + 1.2, a.y), b, h)
			else:
				_hedge(a, b, h)

func _hedge(a: Vector2, b: Vector2, h: float) -> void:
	var l := a.distance_to(b)
	if l < 0.3:
		return
	var c := (a + b) * 0.5
	box(Vector3(l, h, 1.0) if absf(a.y - b.y) < 0.01 else Vector3(1.0, h, l), Vector3(c.x, h * 0.5, c.y), _mat.seto, true, self)

## Tamaño de verdad de las casetas del jardín: las zonas del plano miden 10-19 m y eran naves vacías sin sentido
## (lo vio el usuario). Cada una se levanta a su medida en medio de su zona y se amuebla según para qué sirve.
const CASETAS := {"Caseta del jardinero": Vector2(6.0, 4.4), "Cabaña del cazador": Vector2(7.6, 5.6), "Salida del túnel": Vector2(3.6, 3.0)}
func _shed(name: String, r: Rect2) -> void:
	if name == "Invernadero":
		_invernadero(r)
		return
	if CASETAS.has(name):
		var tr0: Vector2 = CASETAS[name]
		r = Rect2(r.get_center() - tr0 * 0.5, tr0)
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	var hh := 3.2 if name != "Cochera" else 3.8
	if CASETAS.has(name):
		hh = 2.7
	var wm: Material = _mat.fachada
	if name == "Caseta del jardinero":
		wm = _mat.tablas
	elif name == "Cabaña del cazador":
		wm = _mat.madera_vieja
	elif name == "Salida del túnel":
		wm = _mat.piedra
	var tr: Material = _mat.piedra_clara
	var thick := 0.3
	var largo_x := r.size.x >= r.size.y   # la cumbrera va a lo largo del lado más largo
	# zócalo de piedra
	for k in 4:
		var horiz := k < 2
		var l := r.size.x if horiz else r.size.y
		var p := Vector3(c.x, 0.3, r.position.y if k == 0 else r.end.y) if horiz else Vector3(r.position.x if k == 2 else r.end.x, 0.3, c.z)
		box(Vector3(l + 0.2, 0.6, thick + 0.1) if horiz else Vector3(thick + 0.1, 0.6, l + 0.2), p, _mat.cimiento, false, self, false)
	# muros: la puerta en el lado sur (hacia la casa o el camino); ventanas en los lados largos
	var sides := [[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y)],
		[Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y)]]
	var open_side := 1
	var gap := 2.0 if name != "Cochera" else 3.6
	for i in 4:
		var a: Vector2 = sides[i][0]
		var b: Vector2 = sides[i][1]
		var horiz := absf(a.y - b.y) < 0.01
		var l := a.distance_to(b)
		var mid := (a + b) * 0.5
		var ej := Vector2(1, 0) if horiz else Vector2(0, 1)
		var fuera := Vector3(0, 0, -1 if i == 0 else 1) if horiz else Vector3(-1 if i == 2 else 1, 0, 0)
		if i == open_side:
			var part := (l - gap) * 0.5
			for s in [-1.0, 1.0]:
				var pc: Vector2 = mid + ej * s * (gap * 0.5 + part * 0.5)
				box(Vector3(part, hh, thick) if horiz else Vector3(thick, hh, part), Vector3(pc.x, hh * 0.5, pc.y), wm, true, self)
			box(Vector3(gap, hh - 2.5, thick) if horiz else Vector3(thick, hh - 2.5, gap), Vector3(mid.x, 2.5 + (hh - 2.5) * 0.5, mid.y), wm, false, self)
			# marco de la puerta y una hoja medio abierta, colgando de una bisagra
			var m3 := Vector3(mid.x, 0, mid.y)
			for s in [-1.0, 1.0]:
				box(Vector3(0.16, 2.6, 0.12) if horiz else Vector3(0.12, 2.6, 0.16), m3 + Vector3(ej.x, 0, ej.y) * s * (gap * 0.5 + 0.08) + fuera * (thick * 0.5 + 0.04) + Vector3(0, 1.3, 0), tr, false, self, false)
			box(Vector3(gap + 0.4, 0.18, 0.14) if horiz else Vector3(0.14, 0.18, gap + 0.4), m3 + fuera * (thick * 0.5 + 0.05) + Vector3(0, 2.6, 0), tr, false, self, false)
			var hoja := box(Vector3(gap * 0.5 - 0.05, 2.4, 0.06) if horiz else Vector3(0.06, 2.4, gap * 0.5 - 0.05), Vector3.ZERO, _mat.tablas, false, self, false)
			var bis := m3 + Vector3(ej.x, 0, ej.y) * (-gap * 0.5) + fuera * (thick * 0.5 + 0.1)
			var giro := 1.1
			var dirh := (Vector3(ej.x, 0, ej.y) * cos(giro) + fuera * sin(giro)).normalized()
			hoja.position = bis + dirh * (gap * 0.25) + Vector3(0, 1.25, 0)
			hoja.rotation.y = atan2(-dirh.z, dirh.x) if horiz else atan2(-dirh.z, dirh.x) - PI * 0.5
			if gap > 3.0:
				var hoja2 := box(Vector3(gap * 0.5 - 0.05, 2.4, 0.06) if horiz else Vector3(0.06, 2.4, gap * 0.5 - 0.05), m3 + Vector3(ej.x, 0, ej.y) * (gap * 0.25) + Vector3(0, 1.25, 0), _mat.tablas, true, self, false)
				hoja2.rotation.z = 0.04
			continue
		box(Vector3(l, hh, thick) if horiz else Vector3(thick, hh, l), Vector3(mid.x, hh * 0.5, mid.y), wm, true, self)
		# ventanas pequeñas con marco y cristal sucio (una por cada 4 m), alguna tapiada
		var nv := int(l / 4.0)
		for k in nv:
			var t := (k + 0.5) / nv
			var wp := a.lerp(b, t)
			var cw := Vector3(wp.x, 1.7, wp.y) + fuera * (thick * 0.5 + 0.02)
			var tapiada := _rng.randf() < 0.35
			box(Vector3(1.0, 0.9, 0.04) if horiz else Vector3(0.04, 0.9, 1.0), cw, _mat.oscuro if tapiada else _mat.vidrio, false, self, false)
			for s in [-1.0, 1.0]:
				box(Vector3(0.1, 1.1, 0.08) if horiz else Vector3(0.08, 1.1, 0.1), cw + Vector3(ej.x, 0, ej.y) * s * 0.55, tr, false, self, false)
			box(Vector3(1.25, 0.1, 0.16) if horiz else Vector3(0.16, 0.1, 1.25), cw + Vector3(0, -0.5, 0) + fuera * 0.05, tr, false, self, false)
			box(Vector3(1.25, 0.12, 0.12) if horiz else Vector3(0.12, 0.12, 1.25), cw + Vector3(0, 0.52, 0), tr, false, self, false)
			if tapiada:
				for tb in 3:
					var t2 := box(Vector3(1.3, 0.16, 0.04) if horiz else Vector3(0.04, 0.16, 1.3), cw + fuera * 0.04 + Vector3(0, -0.3 + tb * 0.3, 0), _mat.tablas, false, self, false)
					t2.rotation.z = (tb - 1) * 0.12 if horiz else 0.0
					t2.rotation.x = 0.0 if horiz else (tb - 1) * 0.12
	# esquineras
	for q in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		box(Vector3(0.36, hh, 0.36), Vector3(q.x, hh * 0.5, q.y), tr, false, self, false)
	# tejado a dos aguas con hastiales de tablas, alero y tabla de remate
	var lx := r.size.x if largo_x else r.size.y
	var ly := r.size.y if largo_x else r.size.x
	var alto_t := ly * 0.42
	var hast := MeshInstance3D.new()
	var hm := PrismMesh.new()
	hm.size = Vector3(ly, alto_t, lx)
	hast.mesh = hm
	hast.material_override = wm
	hast.position = c + Vector3(0, hh + alto_t * 0.5, 0)
	hast.rotation.y = PI * 0.5 if largo_x else 0.0
	add_child(hast)
	var semi := ly * 0.5 + 0.5
	var ang := atan2(alto_t + 0.25, semi)
	var faldon := sqrt(semi * semi + pow(alto_t + 0.25, 2))
	for s in [-1.0, 1.0]:
		var f := box(Vector3(lx + 0.9, 0.12, faldon), Vector3.ZERO, _mat.tejado, false, self)
		var dir_c := Vector3(0, 0, 1) if largo_x else Vector3(1, 0, 0)
		f.position = c + Vector3(0, hh + (alto_t + 0.25) * 0.5 - 0.1, 0) + dir_c * s * (semi * 0.5)
		if largo_x:
			f.rotation.x = s * ang
		else:
			f.rotation.z = -s * ang
		f.position += Vector3(0, 0.06, 0)
	for s in [-1.0, 1.0]:
		var ext: Vector3 = c + (Vector3(1, 0, 0) if largo_x else Vector3(0, 0, 1)) * s * (lx * 0.5 + 0.35)
		for k in [-1.0, 1.0]:
			var tb := box(Vector3(0.06, 0.28, faldon) if largo_x else Vector3(faldon, 0.28, 0.06), Vector3.ZERO, tr, false, self, false)
			var dir_c2 := Vector3(0, 0, 1) if largo_x else Vector3(1, 0, 0)
			tb.position = ext + Vector3(0, hh + (alto_t + 0.25) * 0.5 - 0.15, 0) + dir_c2 * k * (semi * 0.5)
			if largo_x:
				tb.rotation.x = k * ang
			else:
				tb.rotation.z = -k * ang
	box(Vector3(lx + 1.0, 0.14, 0.14) if largo_x else Vector3(0.14, 0.14, lx + 1.0), c + Vector3(0, hh + alto_t + 0.3, 0), _mat.metal, false, self, false)
	# suelo de tablas (en la salida del túnel, con el hueco de la trampilla)
	var huecos_suelo: Array = []
	if name == "Salida del túnel" and pasos_info.has("tunel"):
		huecos_suelo.append(pasos_info.tunel.hueco)
	for fr in _split_holes(r, huecos_suelo):
		# (con choque: se anda sobre las tablas, no 10 cm por debajo de ellas)
		box(Vector3(fr.size.x, 0.1, fr.size.y), Vector3(fr.get_center().x, 0.05, fr.get_center().y), _mat.madera_vieja, true, self, false)
	if name == "Cochera":
		box(Vector3(2.0, 1.2, 4.6), c + Vector3(0, 0.6, 0), _mat.sabana, true, self)
	_amueblar_caseta(name, r)
	var l := OmniLight3D.new()
	l.light_color = Color(0.6, 0.7, 1.0)
	l.light_energy = 0.25
	l.omni_range = 7.0
	l.position = c + Vector3(0, 2.5, 0)
	add_child(l)

## Lo que hay dentro de cada caseta, contra sus paredes (la puerta da al sur): herramientas del jardinero, la cabaña
## de caza de Damián, y cajas y herramientas de cavar en la salida del túnel.
## [nombre, rectángulo de verdad] de la caseta del jardín en cuya zona cae `p`, o [] si no es de ninguna.
func _caseta_de(p: Vector3) -> Array:
	for z in plan.exterior.zonas:
		if not CASETAS.has(String(z[0])):
			continue
		var r := Rect2(float(z[2]) * CELL, float(z[3]) * CELL, float(z[4]) * CELL, float(z[5]) * CELL)
		if r.has_point(Vector2(p.x, p.z)):
			var t: Vector2 = CASETAS[String(z[0])]
			return [String(z[0]), Rect2(r.get_center() - t * 0.5, t)]
	return []

func _amueblar_caseta(name: String, r: Rect2) -> void:
	var x0 := r.position.x + 0.32
	var x1 := r.end.x - 0.32
	var z0 := r.position.y + 0.32
	var z1 := r.end.y - 0.32
	var fx0 := r.position.x + 0.15   # caras de dentro de las paredes (0,3 m de grueso)
	var fx1 := r.end.x - 0.15
	var fz0 := r.position.y + 0.15
	var zm := (z0 + z1) * 0.5
	var xm := (x0 + x1) * 0.5
	match name:
		"Caseta del jardinero":
			_caseta_pon("WoodenTable_03", Vector3(x0 + 1.0, 0.1, z0 + 0.3), 0.0, 1.0, true)
			_caseta_pon("obj_ancient_clay_pots", Vector3(x0 + 0.65, 0.93, z0 + 0.3), 0.4, 1.0, false)
			_caseta_pon("watering_can_metal_01", Vector3(x0 + 1.25, 0.93, z0 + 0.28), 1.2, 1.0, false)
			_caseta_pon("obj_old_lantern", Vector3(x0 + 1.55, 0.93, z0 + 0.35), 0.3, 1.0, false)
			_caseta_pon("painted_wooden_shelves", Vector3(x0 + 2.5, 0.1, fz0 + 0.19), 0.0, 1.0, true)
			_caseta_pon("obj_ancient_clay_pots", Vector3(x0 + 2.5, 1.225, fz0 + 0.19), 1.1, 0.8, false)
			# (la pared oeste es para el armario viejo de las herramientas, que es un escondite)
			_caseta_colgar("ropa_wooden_tool_hanger", Vector3(fx1 - 0.03, 1.55, zm), -PI * 0.5)
			_caseta_apoyar("rusted_spade_01", Vector3(fx1 - 0.1, 0.1, zm - 0.35), -PI * 0.5, Vector3(1, 0, 0))
			_caseta_apoyar("wooden_broom", Vector3(fx1 - 0.12, 0.1, zm + 0.4), -PI * 0.5, Vector3(1, 0, 0))
			_caseta_pon("obj_sack_v1", Vector3(x1 - 0.35, 0.1, z0 + 0.3), 0.3, 1.0, true)
			_caseta_pon("obj_sack_v1", Vector3(x1 - 0.95, 0.1, z0 + 0.25), -0.4, 0.9, true)
			_caseta_pon("wooden_crate_02", Vector3(x1 - 0.3, 0.1, z1 - 0.65), PI * 0.5, 1.0, true)
			_caseta_pon("wooden_bucket_01", Vector3(x0 + 0.4, 0.1, z1 - 0.35), 0.0, 1.0, true)
			_caseta_pon("wicker_basket_01", Vector3(x0 + 1.0, 0.1, z1 - 0.3), 0.6, 1.0, false)
		"Cabaña del cazador":
			_caseta_pon("old_bed_frame", Vector3(x0 + 0.5, 0.1, z0 + 1.05), 0.0, 1.0, true)
			_caseta_pon("ropa_old_dirty_boots", Vector3(x0 + 1.15, 0.1, z0 + 1.9), 0.4, 1.0, false)
			_caseta_pon("s_estufa", Vector3(xm + 0.4, 0.1, z0 + 0.38), 0.0, 1.0, true)
			_caseta_pon("pot_enamel_01", Vector3(xm + 0.4, 1.1, z0 + 0.38), 0.0, 1.0, false)
			_caseta_pon("obj_dry_firewood", Vector3(xm + 1.25, 0.1, z0 + 0.3), 0.2, 1.0, false)
			_caseta_pon("wooden_table_02", Vector3(x1 - 1.4, 0.1, zm + 0.3), PI * 0.5, 1.0, true)
			_caseta_pon("obj_kerosene_lamp", Vector3(x1 - 1.4, 0.9, zm + 0.0), 0.2, 1.0, false)
			_caseta_pon("s_mosquete", Vector3(x1 - 1.45, 0.905, zm + 0.45), 0.25, 1.0, false)
			_caseta_pon("wooden_stool_01", Vector3(x1 - 2.2, 0.1, zm + 0.3), 0.0, 1.0, true)
			_caseta_pon("s_cepo", Vector3(x1 - 0.4, 0.1, z1 - 0.4), 0.3, 1.0, false)
			_caseta_pon("s_cepo", Vector3(x1 - 0.9, 0.1, z1 - 0.3), 1.9, 1.0, false)
			_caseta_pon("wooden_crate_01", Vector3(x1 - 0.45, 0.1, z0 + 0.3), 0.0, 1.0, true)
			_caseta_pon("obj_sack_v2", Vector3(x1 - 0.4, 0.1, z0 + 0.95), 0.6, 1.0, true)
			_caseta_colgar("s_cabeza_ciervo", Vector3(xm - 0.9, 1.75, fz0 + 0.29), 0.0)
			_caseta_colgar("s_craneo_ciervo", Vector3(fx1 - 0.11, 1.85, zm - 0.6), -PI * 0.5)
			ZarekTerror._calco(self, "sangre_arrastre_1", Vector3(x1 - 1.9, 0.106, zm + 0.8), Vector3.UP, Vector2(0.7, 1.6), 0.4)
			# una luz de queroseno temblando sobre la mesa: alguien ha estado aquí hace poco
			var lq := OmniLight3D.new()
			lq.light_color = Color(1.0, 0.62, 0.32)
			lq.light_energy = 0.6
			lq.omni_range = 4.5
			lq.position = Vector3(x1 - 1.4, 1.25, zm)
			add_child(lq)
		"Salida del túnel":
			_caseta_pon("wooden_crate_01", Vector3(x0 + 0.45, 0.1, z0 + 0.25), 0.0, 1.0, true)
			_caseta_pon("wooden_crate_02", Vector3(x0 + 0.3, 0.1, z0 + 0.95), PI * 0.5, 1.0, true)
			_caseta_pon("wooden_lantern_01", Vector3(x0 + 0.45, 0.45, z0 + 0.25), 0.4, 1.0, false)
			_caseta_pon("obj_sack_v1", Vector3(x0 + 1.25, 0.1, z0 + 0.25), 0.2, 0.9, true)
			_caseta_apoyar("obj_dirty_shovel", Vector3(fx0 + 0.1, 0.1, z1 - 0.5), PI * 0.5, Vector3(-1, 0, 0))
		"Cochera":
			_caseta_pon("WoodenTable_03", Vector3(x1 - 0.32, 0.1, z0 + 2.6), -PI * 0.5, 1.0, true)
			_caseta_pon("hatchet", Vector3(x1 - 0.3, 0.93, z0 + 2.35), 0.4, 1.0, false)
			_caseta_pon("obj_old_lantern", Vector3(x1 - 0.32, 0.93, z0 + 2.95), 0.0, 1.0, false)
			_caseta_pon("Shelf_01", Vector3(fx1 - 0.14, 0.1, z0 + 4.6), -PI * 0.5, 1.0, true)
			_caseta_pon("Barrel_01", Vector3(x0 + 0.4, 0.1, z0 + 0.4), 0.0, 1.0, true)
			_caseta_pon("Barrel_01", Vector3(x0 + 1.0, 0.1, z0 + 0.4), 0.5, 1.0, true)
			_caseta_pon("wooden_crate_01", Vector3(x0 + 0.45, 0.1, z0 + 1.2), PI * 0.5, 1.0, true)
			_caseta_pon("cardboard_box_01", Vector3(x0 + 0.4, 0.45, z0 + 1.2), 0.3, 1.0, false)
			_caseta_pon("obj_sack_v2", Vector3(x1 - 0.4, 0.1, z1 - 0.5), 0.8, 1.0, true)

func _caseta_pon(nombre: String, p: Vector3, yaw: float, esc: float, choca: bool) -> Node3D:
	var n := _prop(nombre, p, yaw, esc, choca, self)
	if n:
		n.set_meta("caseta", true)
	return n

## Algo colgado de la pared de una caseta (trofeos, el colgador de herramientas).
func _caseta_colgar(nombre: String, p: Vector3, yaw: float) -> void:
	var n := _prop(nombre, p, yaw, 1.0, false, self)
	if n:
		n.set_meta("colgado", true)

## Herramienta de pie apoyada en la pared, un poco inclinada hacia ella.
func _caseta_apoyar(nombre: String, p: Vector3, yaw: float, hacia_pared: Vector3) -> void:
	var n := _prop(nombre, p, yaw, 1.0, false, self)
	if n:
		n.set_meta("caseta", true)
		n.rotate(Vector3(hacia_pared.z, 0, -hacia_pared.x).normalized(), 0.16)

## Invernadero victoriano en ruinas: zócalo de ladrillo, estructura de hierro, paneles de cristal sucio (alguno
## roto), tejado de cristal a dos aguas con crestería, mesas de cultivo y plantas secas.
func _invernadero(r: Rect2) -> void:
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	var hh := 3.0
	var hierro: Material = _mat.hierro
	var cristal := _plain(Color(0.35, 0.4, 0.38, 0.35), 0.25, 0.1)
	cristal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cristal.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lados := [[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y)],
		[Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y)]]
	for i in 4:
		var a: Vector2 = lados[i][0]
		var b: Vector2 = lados[i][1]
		var horiz := absf(a.y - b.y) < 0.01
		var l := a.distance_to(b)
		var mid := (a + b) * 0.5
		var puerta := i == 2
		# zócalo de ladrillo (con el hueco de la puerta)
		if puerta:
			for s in [-1.0, 1.0]:
				var pc: Vector2 = mid + Vector2(0, 1) * s * (l * 0.25 + 0.6)
				box(Vector3(0.3, 0.8, l * 0.5 - 1.2), Vector3(pc.x, 0.4, pc.y), _mat.ladrillo, true, self)
		else:
			box(Vector3(l, 0.8, 0.3) if horiz else Vector3(0.3, 0.8, l), Vector3(mid.x, 0.4, mid.y), _mat.ladrillo, true, self)
		# montantes de hierro y paneles de cristal
		var n := int(l / 1.2)
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			box(Vector3(0.07, hh, 0.07), Vector3(p.x, hh * 0.5, p.y), hierro, false, self, false)
			if k < n:
				var q := a.lerp(b, (k + 0.5) / n)
				if puerta and absf((q - mid).length()) < 1.0:
					continue
				if _rng.randf() > 0.18:  # algunos cristales rotos
					box(Vector3(l / n - 0.08, hh - 0.85, 0.02) if horiz else Vector3(0.02, hh - 0.85, l / n - 0.08), Vector3(q.x, 0.8 + (hh - 0.8) * 0.5, q.y), cristal, false, self, false)
		box(Vector3(l, 0.08, 0.08) if horiz else Vector3(0.08, 0.08, l), Vector3(mid.x, hh, mid.y), hierro, false, self, false)
		box(Vector3(l, 0.06, 0.06) if horiz else Vector3(0.06, 0.06, l), Vector3(mid.x, 1.9, mid.y), hierro, false, self, false)
		# los cristales no detienen al jugador del todo: una pared invisible por encima del zócalo
		if not puerta:
			_choque(Vector3(l, hh, 0.2) if horiz else Vector3(0.2, hh, l), Vector3(mid.x, hh * 0.5, mid.y))
		else:
			for s in [-1.0, 1.0]:
				var pc: Vector2 = mid + Vector2(0, 1) * s * (l * 0.25 + 0.6)
				_choque(Vector3(0.2, hh, l * 0.5 - 1.2), Vector3(pc.x, hh * 0.5, pc.y))
	# tejado de cristal a dos aguas (cumbrera a lo largo de x)
	var semi := r.size.y * 0.5
	var alto := 2.2
	var ang := atan2(alto, semi)
	var faldon := sqrt(semi * semi + alto * alto)
	for s in [-1.0, 1.0]:
		var f := box(Vector3(r.size.x, 0.03, faldon), c + Vector3(0, hh + alto * 0.5, s * semi * 0.5), cristal, false, self, false)
		f.rotation.x = s * ang
		var nc := int(r.size.x / 1.2)
		for k in nc + 1:
			var x := r.position.x + r.size.x * float(k) / nc
			var cab := box(Vector3(0.06, 0.06, faldon), Vector3(x, hh + alto * 0.5, c.z + s * semi * 0.5), hierro, false, self, false)
			cab.rotation.x = s * ang
	# hastiales de cristal y cumbrera con crestería
	for s in [-1.0, 1.0]:
		var g := MeshInstance3D.new()
		var gm := PrismMesh.new()
		gm.size = Vector3(r.size.y, alto, 0.02)
		g.mesh = gm
		g.material_override = cristal
		g.position = Vector3(r.position.x if s < 0 else r.end.x, hh + alto * 0.5, c.z)
		g.rotation.y = PI * 0.5
		add_child(g)
	box(Vector3(r.size.x + 0.2, 0.1, 0.1), c + Vector3(0, hh + alto, 0), hierro, false, self, false)
	for k in int(r.size.x / 0.3):
		box(Vector3(0.02, 0.35, 0.02), Vector3(r.position.x + 0.15 + k * 0.3, hh + alto + 0.2, c.z), hierro, false, self, false)
	# suelo de baldosa, mesas de cultivo con macetas y plantas secas
	box(Vector3(r.size.x, 0.08, r.size.y), c + Vector3(0, 0.04, 0), _mat.s_hidraulica, false, self, false)
	for s in [-1.0, 1.0]:
		var mz: float = c.z + s * (semi - 1.2)
		box(Vector3(r.size.x - 3.0, 0.08, 1.2), Vector3(c.x + 0.6, 0.9, mz), _mat.madera_vieja, true, self)
		for k in 4:
			box(Vector3(0.1, 0.9, 0.1), Vector3(c.x + 0.6 + (k - 1.5) * (r.size.x - 3.2) / 3.0, 0.45, mz), _mat.madera_vieja, false, self, false)
		var nm := int((r.size.x - 3.5) / 0.7)
		for k in nm:
			var mp := Vector3(r.position.x + 2.3 + k * 0.7, 1.05, mz + _rng.randf_range(-0.3, 0.3))
			if _rng.randf() < 0.15:
				var caida := cyl(0.14, 0.1, 0.22, mp + Vector3(0, -0.9, 0.7 * s), _mat.terracota, self, 8)
				caida.rotation.z = PI * 0.5
				continue
			cyl(0.14, 0.1, 0.22, mp, _mat.terracota, self, 8)
	var secos: Array = []
	for k in 30:
		var p := Vector2(_rng.randf_range(r.position.x + 1.5, r.end.x - 1.0), _rng.randf_range(r.position.y + 1.0, r.end.y - 1.0))
		var sc := _rng.randf_range(0.6, 1.1)
		secos.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(p.x, 0.08, p.y)))
	_multi_planta("dry_branches_medium_01", secos)

## Huerto abandonado: surcos de tierra con plantas secas, valla de estacas medio caída y un espantapájaros.
func _huerto(r: Rect2) -> void:
	var nf := int(r.size.y / 1.4)
	var secos: Array = []
	var hierba: Array = []
	for k in nf:
		var z := r.position.y + 0.9 + k * 1.4
		var surco := box(Vector3(r.size.x - 1.6, 0.22, 0.55), Vector3(r.get_center().x, 0.06, z), _mat.barro, false, self, false)
		surco.rotation.y = _rng.randf_range(-0.02, 0.02)
		var n := int((r.size.x - 2.0) / 0.6)
		for j in n:
			if _rng.randf() < 0.35:
				continue
			var p := Vector3(r.position.x + 1.2 + j * 0.6 + _rng.randf_range(-0.15, 0.15), 0.15, z)
			var sc := _rng.randf_range(0.4, 0.8)
			secos.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), p))
			if _rng.randf() < 0.3:
				hierba.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc * 1.6, sc * 1.6, sc * 1.6)), p + Vector3(0, -0.1, 0.5)))
	_multi_planta("dry_branches_medium_01", secos)
	_multi_planta("grass_medium_01", hierba)
	# valla de estacas
	var lados := [[Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y)], [Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y)],
		[Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y)], [Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y)]]
	for ld in lados:
		var a: Vector2 = ld[0]
		var b: Vector2 = ld[1]
		var l := a.distance_to(b)
		var n := int(l / 0.35)
		for k in n:
			if _rng.randf() < 0.12:
				continue
			var p := a.lerp(b, (k + 0.5) / n)
			var e := box(Vector3(0.08, 1.0, 0.04), Vector3(p.x, 0.5, p.y), _mat.madera_vieja, false, self, false)
			e.rotation = Vector3(_rng.randf_range(-0.15, 0.15), atan2(b.y - a.y, b.x - a.x) * -1.0, _rng.randf_range(-0.15, 0.15))
		var m := (a + b) * 0.5
		var rail := box(Vector3(l, 0.06, 0.04), Vector3(m.x, 0.75, m.y), _mat.madera_vieja, false, self, false)
		rail.rotation.y = -atan2(b.y - a.y, b.x - a.x)
	# espantapájaros: cruz de madera, saco por cabeza, abrigo raído
	var ec := Vector3(r.get_center().x + 1.5, 0, r.get_center().y)
	box(Vector3(0.1, 2.4, 0.1), ec + Vector3(0, 1.2, 0), _mat.madera_vieja, true, self)
	box(Vector3(1.6, 0.08, 0.08), ec + Vector3(0, 1.85, 0), _mat.madera_vieja, false, self, false)
	box(Vector3(0.7, 0.9, 0.3), ec + Vector3(0, 1.55, 0), _mat.tela_roja if false else _pbr("Fabric028", 1.2, Color(0.25, 0.22, 0.18), 1.0), false, self, false)
	for s in [-1.0, 1.0]:
		var manga := box(Vector3(0.6, 0.2, 0.22), ec + Vector3(s * 0.6, 1.82, 0), _pbr("Fabric028", 1.2, Color(0.25, 0.22, 0.18), 1.0), false, self, false)
		manga.rotation.z = s * -0.1
	var cabeza := cyl(0.2, 0.22, 0.42, ec + Vector3(0, 2.25, 0), _mat.sabana, self, 10)
	cabeza.rotation.z = 0.15
	cyl(0.36, 0.36, 0.04, ec + Vector3(0.03, 2.47, 0), _mat.madera_vieja, self, 12)
	cyl(0.18, 0.2, 0.22, ec + Vector3(0.03, 2.58, 0), _mat.madera_vieja, self, 10)

func _porch(r: Rect2) -> void:
	var c := Vector3(r.get_center().x, 0, r.get_center().y)
	box(Vector3(r.size.x, 0.2, r.size.y), c + Vector3(0, 0.0, 0), _mat.madera, true, self, false)
	box(Vector3(r.size.x + 0.6, 0.25, r.size.y + 0.6), c + Vector3(0, 3.7, 0), _mat.tejado, false, self)
	var n := int(r.size.x / 3.0)
	for k in n + 1:
		var px := r.position.x + k * 3.0
		cyl(0.16, 0.18, 3.6, Vector3(px, 1.8, r.end.y - 0.2), _mat.moldura, self, 10)
		if k < n:
			box(Vector3(2.8, 0.25, 0.08), Vector3(px + 1.5, 3.45, r.end.y - 0.2), _mat.moldura, false, self)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.7, 0.4)
	l.light_energy = 1.6
	l.omni_range = 10.0
	l.position = Vector3(c.x, 3.2, r.position.y + 0.8)
	add_child(l)
	cyl(0.12, 0.12, 0.35, l.position, _mat.ventana_luz, self, 8)
	# colgado del techo del porche con una varilla (antes quedaba a 20 cm del techo, en el aire)
	cyl(0.015, 0.015, 0.22, l.position + Vector3(0, 0.285, 0), _mat.metal, self, 6)
	cyl(0.14, 0.12, 0.05, l.position + Vector3(0, 0.2, 0), _mat.metal, self, 10)

func _trees(W: float, H: float) -> void:
	var avoid: Array = []
	for z in plan.exterior.zonas:
		var name: String = z[0]
		if name.begins_with("Bosque"):
			continue
		var r := Rect2(float(z[2]) * CELL, float(z[3]) * CELL, float(z[4]) * CELL, float(z[5]) * CELL)
		avoid.append(r.grow(1.0 if name.begins_with("Terrenos") else 2.5))
	var xforms: Array[Transform3D] = []
	var count := int((2200 if quality >= 2 else (1400 if quality == 1 else 800)) * _escala_bosque())
	var tries := 0
	while xforms.size() < count and tries < count * 8:
		tries += 1
		var p := Vector2(_rng.randf_range(bosque_rect.position.x + 4.0, bosque_rect.end.x - 4.0), _rng.randf_range(bosque_rect.position.y + 4.0, bosque_rect.end.y - 4.0))
		var bad := false
		for r in avoid:
			if (r as Rect2).has_point(p):
				bad = true
				break
		if bad:
			continue
		var s := _rng.randf_range(0.8, 1.45)
		xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.9, 1.3), s)), Vector3(p.x, 0, p.y)))
	# árboles gigantes muy juntos a lo largo del borde: el bosque se cierra (no se ve el final del mapa)
	var F := bosque_rect
	var lados := [[Vector2(F.position.x, F.position.y), Vector2(F.end.x, F.position.y), Vector2(0, 1)],
		[Vector2(F.position.x, F.end.y), Vector2(F.end.x, F.end.y), Vector2(0, -1)],
		[Vector2(F.position.x, F.position.y), Vector2(F.position.x, F.end.y), Vector2(1, 0)],
		[Vector2(F.end.x, F.position.y), Vector2(F.end.x, F.end.y), Vector2(-1, 0)]]
	for ld in lados:
		var a0: Vector2 = ld[0]
		var a1: Vector2 = ld[1]
		var dentro: Vector2 = ld[2]
		var largo := a0.distance_to(a1)
		var u := 0.0
		while u < largo:
			for fila in 2:
				var q := a0.lerp(a1, u / largo) + dentro * _rng.randf_range(2.0 + fila * 5.0, 6.0 + fila * 6.0)
				var sg := _rng.randf_range(1.6, 2.5)
				xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sg, sg * _rng.randf_range(0.95, 1.2), sg)), Vector3(q.x, 0, q.y)))
			u += _rng.randf_range(3.0, 5.5)
	# el bosque sigue al otro lado del barranco (no se puede llegar)
	for k in int(260 * _escala_bosque() / 3.0):
		var q := Vector2(_rng.randf_range(F.position.x, F.end.x), _rng.randf_range(F.end.y + 38.0, F.end.y + 90.0))
		var sg := _rng.randf_range(1.0, 2.0)
		xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sg, sg, sg)), Vector3(q.x, 0, q.y)))
	# árboles realistas (Ez-Tree) cerca y abetos sencillos a lo lejos, repartidos en parcelas de 24 m para que
	# solo se dibuje con detalle el bosque que rodea al jugador (la niebla tapa el resto)
	var pinos := ["pino_grande_1", "pino_grande_2", "pino_grande_3", "pino_mediano_1", "pino_mediano_2", "pino_joven", "muerto_roble", "muerto_fresno", "muerto_roble_2",
		"fresno_joven", "alamo_joven", "roble_joven", "roble_mediano", "fresno_mediano", "muerto_alamo", "muerto_joven"]
	var peso := [14, 14, 14, 12, 12, 9, 4, 4, 5, 6, 4, 6, 6, 6, 3, 4]
	var mallas: Array = []
	var t_ar := Time.get_ticks_msec()
	var medios: Array = []
	for nm in pinos:
		mallas.append(_malla_glb("res://zarek/arboles/%s.glb" % nm))
		medios.append(_arbol_medio(mallas[-1]) if mallas[-1] != null else null)
	print("ZAREK     mallas de arboles %d ms" % (Time.get_ticks_msec() - t_ar))
	var lejos: Array = []
	for v in 3:
		lejos.append(_abeto_mesh(100 + v, 0.85 + v * 0.12))
	var PARC := 16.0
	var parcelas: Dictionary = {}
	var total_peso := 0
	for w in peso:
		total_peso += w
	for i in xforms.size():
		var t: Transform3D = xforms[i]
		var tira := _rng.randi_range(0, total_peso - 1)
		var v := 0
		while tira >= int(peso[v]):
			tira -= int(peso[v])
			v += 1
		var s := _rng.randf_range(0.85, 1.12)
		var tt := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.95, 1.08), s)), t.origin)
		var clave := Vector2i(int(t.origin.x / PARC), int(t.origin.z / PARC))
		if not parcelas.has(clave):
			parcelas[clave] = {}
		var pc: Dictionary = parcelas[clave]
		if not pc.has(v):
			pc[v] = []
		pc[v].append(tt)
	for clave in parcelas:
		var pc: Dictionary = parcelas[clave]
		var lejos_xs: Array = [[], [], []]
		for v in pc:
			var lista: Array = pc[v]
			if mallas[v] != null:
				var muerto: bool = String(pinos[v]).begins_with("muerto")
				var fx := 0.012 if muerto else (0.025 if v < 6 else 0.035)
				var tb := 0.0 if muerto else 0.035
				_multi_arbol(_con_viento(mallas[v], fx, tb), lista, 0.0, 22.0 if quality >= 2 else 16.0, true)
				# media distancia: árbol aligerado; más lejos, impostor (imagen del árbol en dos planos cruzados) que se
				# crea al terminar de cargar. Si no se puede crear (sin pantalla), el árbol aligerado llega hasta el final.
				var mm_medio := _multi_arbol(_con_viento(medios[v], fx, tb), lista, 20.0 if quality >= 2 else 14.0, 68.0 if quality >= 2 else 46.0, quality >= 2)
				_imp_pendientes.append({"v": v, "malla": mallas[v], "xs": lista, "medio": mm_medio})
			if v < 6:
				for k in lista.size():
					lejos_xs[k % 3].append(lista[k])
		for k in 3:
			if lejos_xs[k].size() > 0:
				_multi_arbol(_con_viento(lejos[k], 0.02, 0.0), lejos_xs[k], 60.0 if quality >= 2 else 40.0, 0.0, false)
	# setas al pie de los árboles (en corros de 2-6) y helechos grandes entre los troncos
	var setas := ["veg_boletus_edulis_mushroom", "veg_chanterelle", "veg_tricholoma_murrillianum_", "veg_shaggy_parasol_mushroom_", "veg_mushroom", "veg_mushroom_on_tree_baked_l"]
	var por_seta: Dictionary = {}
	for k in int(260 * (1.0 if quality >= 2 else 0.6) * _escala_bosque()):
		var base: Transform3D = xforms[_rng.randi_range(0, xforms.size() - 1)]
		var sn: String = setas[_rng.randi_range(0, setas.size() - 1)]
		if not por_seta.has(sn):
			por_seta[sn] = []
		var a := _rng.randf() * TAU
		var c0 := base.origin + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.6, 1.4)
		for j in (1 if sn.contains("tree") or sn == "veg_mushroom" else _rng.randi_range(2, 6)):
			var sc := _rng.randf_range(0.7, 1.3)
			(por_seta[sn] as Array).append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), c0 + Vector3(_rng.randf_range(-0.25, 0.25), -0.01, _rng.randf_range(-0.25, 0.25))))
	for sn in por_seta:
		_multi_planta(sn, por_seta[sn])
	var helechos: Array = []
	for k in int(700 * (1.0 if quality >= 2 else 0.6) * _escala_bosque()):
		var p := Vector2(_rng.randf_range(bosque_rect.position.x + 4.0, bosque_rect.end.x - 4.0), _rng.randf_range(bosque_rect.position.y + 4.0, bosque_rect.end.y - 4.0))
		var mal := false
		for r in avoid:
			if (r as Rect2).has_point(p):
				mal = true
				break
		if not mal:
			var sc := _rng.randf_range(0.7, 1.4)
			helechos.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(p.x, -0.03, p.y)))
	_multi_planta("veg_3d_fern_01", helechos)
	# arbustos bajo los árboles
	var arb := [_malla_glb("res://zarek/arboles/arbusto_1.glb"), _malla_glb("res://zarek/arboles/arbusto_2.glb"), _malla_glb("res://zarek/arboles/arbusto_3.glb")]
	var arb_xs: Array = [[], [], []]
	var na := int(900 * (1.0 if quality >= 2 else 0.6) * _escala_bosque())
	var intentos := 0
	while arb_xs[0].size() + arb_xs[1].size() + arb_xs[2].size() < na and intentos < na * 6:
		intentos += 1
		var p := Vector2(_rng.randf_range(bosque_rect.position.x + 4.0, bosque_rect.end.x - 4.0), _rng.randf_range(bosque_rect.position.y + 4.0, bosque_rect.end.y - 4.0))
		var mal := false
		for r in avoid:
			if (r as Rect2).has_point(p):
				mal = true
				break
		if mal:
			continue
		var sa := _rng.randf_range(0.7, 1.3)
		arb_xs[_rng.randi_range(0, 2)].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sa, sa, sa)), Vector3(p.x, -0.05, p.y)))
	for k in 3:
		if arb[k] != null:
			var porp: Dictionary = {}
			for t in arb_xs[k]:
				var cl := Vector2i(int(t.origin.x / PARC), int(t.origin.z / PARC))
				if not porp.has(cl):
					porp[cl] = []
				porp[cl].append(t)
			for cl in porp:
				_multi_arbol(_con_viento(arb[k], 0.12, 0.03), porp[cl], 0.0, 45.0, false)
	print("ZAREK     arboles+setas+helechos listos")
	var t1 := Time.get_ticks_msec()
	_sotobosque(W, H, avoid)
	print("ZAREK     sotobosque %d ms" % (Time.get_ticks_msec() - t1))
	t1 = Time.get_ticks_msec()
	_jardin_salvaje()
	print("ZAREK     jardin %d ms" % (Time.get_ticks_msec() - t1))
	# colisión de troncos con un solo cuerpo
	# (las formas se añaden antes de meter el cuerpo en la escena: añadirlas una a una con el cuerpo ya dentro
	# rehace el cuerpo entero cada vez y tardaba segundos)
	var sb := StaticBody3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.45
	sh.height = 4.0
	for t in xforms:
		var cs := CollisionShape3D.new()
		cs.shape = sh
		cs.position = t.origin + Vector3(0, 2.0, 0)
		sb.add_child(cs)
	add_child(sb)
	for z in plan.exterior.zonas:
		var name: String = z[0]
		if name.begins_with("Árbol") or name.begins_with("Claro del columpio"):
			var c := Vector3((float(z[2]) + float(z[4]) * 0.5) * CELL, 0, (float(z[3]) + float(z[5]) * 0.5) * CELL)
			_dead_tree(c, name.begins_with("Claro"))

## Un GLB de árbol en una sola malla (ramas + hojas como superficies), con las hojas en recorte alfa
## (sin transparencia real: barato en móvil y sin problemas de orden).
func _malla_glb(path: String) -> ArrayMesh:
	if not ResourceLoader.exists(path):
		return null
	var ps: PackedScene = load(path)
	if ps == null:
		return null
	var raiz: Node3D = ps.instantiate()
	var am := ArrayMesh.new()
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		var xf := _xf_rel(m3, raiz)
		for si in m3.mesh.get_surface_count():
			var arr: Array = m3.mesh.surface_get_arrays(si)
			if xf != Transform3D.IDENTITY:
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for k in vs.size():
					vs[k] = xf * vs[k]
				arr[Mesh.ARRAY_VERTEX] = vs
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			# guarda un nivel de detalle reducido de la malla original (para el árbol de media distancia)
			var sd: Dictionary = RenderingServer.mesh_get_surface(m3.mesh.get_rid(), si)
			var lods: Array = sd.get("lods", [])
			var n_ix: int = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if arr[Mesh.ARRAY_INDEX] != null else 0
			var mejor := PackedInt32Array()
			for l in lods:
				var bytes: PackedByteArray = l.get("index_data", PackedByteArray())
				var ancho := 2 if (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() <= 65535 else 4
				var cnt := bytes.size() / ancho
				if cnt >= n_ix / 5 and (mejor.is_empty() or cnt < mejor.size()):
					mejor = PackedInt32Array()
					mejor.resize(cnt)
					for q in cnt:
						mejor[q] = bytes.decode_u16(q * 2) if ancho == 2 else bytes.decode_u32(q * 4)
			if not mejor.is_empty():
				am.set_meta("lod_%d" % (am.get_surface_count() - 1), mejor)
			var mat := m3.mesh.surface_get_material(si)
			if mat is BaseMaterial3D:
				var bm: BaseMaterial3D = (mat as BaseMaterial3D).duplicate()
				if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or bm.albedo_texture != null and String(bm.resource_name).begins_with("hojas"):
					bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					bm.alpha_scissor_threshold = 0.35
					bm.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
					bm.cull_mode = BaseMaterial3D.CULL_DISABLED
					bm.backlight_enabled = true
					bm.backlight = Color(0.1, 0.16, 0.08)
				am.surface_set_material(am.get_surface_count() - 1, bm)
	raiz.free()
	return am

## Árbol para media distancia: un 30 % de las tarjetas de hojas (más grandes, para tapar lo mismo) y la
## corteza con su nivel de detalle reducido. De ~10.000 triángulos pasa a ~3.000.
func _arbol_medio(am: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for si in am.get_surface_count():
		var arr: Array = am.surface_get_arrays(si)
		var mat := am.surface_get_material(si)
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var hojas := mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
		if hojas and ix.size() % 6 == 0 and ix.size() > 0:
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var nix := PackedInt32Array()
			for g in range(0, ix.size(), 6):
				if rng.randf() > 0.3:
					continue
				var c := Vector3.ZERO
				var us: Array = []
				for k in 6:
					if not (ix[g + k] in us):
						us.append(ix[g + k])
				for u in us:
					c += vs[u]
				c /= float(us.size())
				for u in us:
					vs[u] = c + (vs[u] - c) * 1.6
				for k in 6:
					nix.append(ix[g + k])
			arr[Mesh.ARRAY_VERTEX] = vs
			arr[Mesh.ARRAY_INDEX] = nix
		elif am.has_meta("lod_%d" % si):
			arr[Mesh.ARRAY_INDEX] = am.get_meta("lod_%d" % si)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(si, mat)
	return out

var _shader_veg: Shader
var _cache_viento: Dictionary = {}
## Copia de una malla de planta con sus materiales cambiados por el de viento (vegetacion.gdshader).
## flex: cuánto se dobla la punta (fracción de la altura); temblor: vibración de hojas en metros.
func _con_viento(malla: Mesh, flex: float, temblor: float) -> Mesh:
	if malla == null:
		return null
	var clave := "%d_%.3f_%.3f" % [malla.get_instance_id(), flex, temblor]
	if _cache_viento.has(clave):
		return _cache_viento[clave]
	if _shader_veg == null:
		_shader_veg = load("res://zarek/vegetacion.gdshader")
	var copia: Mesh = malla.duplicate()
	var alto := maxf(malla.get_aabb().end.y, 0.05)
	for si in copia.get_surface_count():
		var orig := malla.surface_get_material(si)
		var sm := ShaderMaterial.new()
		sm.shader = _shader_veg
		sm.set_shader_parameter("altura", alto)
		var es_tronco := false
		if orig is BaseMaterial3D:
			var bm := orig as BaseMaterial3D
			sm.set_shader_parameter("color", bm.albedo_color)
			if bm.albedo_texture:
				sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
				sm.set_shader_parameter("usa_albedo", true)
			if bm.normal_enabled and bm.normal_texture:
				sm.set_shader_parameter("normal_tex", bm.normal_texture)
				sm.set_shader_parameter("usa_normal", true)
			if bm.roughness_texture:
				sm.set_shader_parameter("rough_tex", bm.roughness_texture)
				sm.set_shader_parameter("usa_rough", true)
			sm.set_shader_parameter("rugosidad", bm.roughness)
			if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				sm.set_shader_parameter("corte", maxf(bm.alpha_scissor_threshold, 0.3))
			else:
				es_tronco = String(bm.resource_name).contains("corteza") or String(bm.resource_name).contains("bark") or String(bm.resource_name).contains("trunk")
			if bm.backlight_enabled:
				sm.set_shader_parameter("trasluz", Vector3(bm.backlight.r, bm.backlight.g, bm.backlight.b))
			elif bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				sm.set_shader_parameter("trasluz", Vector3(0.08, 0.12, 0.06))
		sm.set_shader_parameter("flex", flex)
		sm.set_shader_parameter("temblor", 0.0 if es_tronco else temblor)
		copia.surface_set_material(si, sm)
	_cache_viento[clave] = copia
	return copia

func _multi_arbol(malla: Mesh, xs: Array, desde: float, hasta: float, sombra: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = malla
	mm.instance_count = xs.size()
	for i in xs.size():
		mm.set_instance_transform(i, xs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_begin = desde
	mmi.visibility_range_end = hasta
	mmi.visibility_range_begin_margin = 6.0 if desde > 0.0 else 0.0
	mmi.visibility_range_end_margin = 6.0 if hasta > 0.0 else 0.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	add_child(mmi)
	return mmi

var _imp_pendientes: Array = []
var _imp_cache: Dictionary = {}
## Impostores de los árboles lejanos: cada tipo de árbol se fotografía de frente y de lado (cámara ortográfica,
## fondo transparente, luz plana) y lejos se dibuja con esas dos imágenes en dos planos cruzados. Un árbol de
## ~10.000 triángulos y hojas superpuestas pasa a 4 triángulos: es lo que más pesaba en el bosque del teléfono.
func crear_impostores() -> void:
	if _imp_pendientes.is_empty() or DisplayServer.get_name() == "headless":
		return
	var t0 := Time.get_ticks_msec()
	var corte := 30.0 if quality >= 2 else 26.0
	for pend in _imp_pendientes:
		var v: int = pend.v
		if not _imp_cache.has(v):
			_imp_cache[v] = await _foto_impostor(pend.malla)
		var imp: Mesh = _imp_cache[v]
		if imp == null:
			continue
		var medio: MultiMeshInstance3D = pend.medio
		var fin := medio.visibility_range_end
		medio.visibility_range_end = corte
		medio.visibility_range_end_margin = 3.0
		var mmi := _multi_arbol(imp, pend.xs, corte - 2.0, fin, false)
		mmi.visibility_range_begin_margin = 3.0
	print("ZAREK impostores: %d tipos en %d ms" % [_imp_cache.size(), Time.get_ticks_msec() - t0])

func _foto_impostor(malla: Mesh) -> Mesh:
	if malla == null:
		return null
	var ab := malla.get_aabb()
	var alto := ab.size.y
	var ancho := maxf(ab.size.x, ab.size.z)
	var res := Vector2i(256, int(clampf(256.0 * alto / maxf(ancho, 0.1), 256.0, 512.0)))
	var imagenes: Array[Image] = []
	for lado in 2:
		var sv := SubViewport.new()
		sv.size = res
		sv.transparent_bg = true
		sv.own_world_3d = true
		sv.render_target_update_mode = SubViewport.UPDATE_ONCE
		add_child(sv)
		var mi := MeshInstance3D.new()
		mi.mesh = malla
		mi.rotation.y = lado * PI * 0.5
		sv.add_child(mi)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = alto * 1.02
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.position = Vector3(0, ab.position.y + alto * 0.5, 50.0)
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(1, 1, 1)
		env.ambient_light_energy = 1.0
		cam.environment = env
		sv.add_child(cam)
		var luz := DirectionalLight3D.new()
		luz.rotation_degrees = Vector3(-35, 20, 0)
		luz.light_energy = 0.4
		sv.add_child(luz)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := sv.get_texture().get_image()
		sv.queue_free()
		if img == null or img.is_empty():
			return null
		img.convert(Image.FORMAT_RGBA8)
		if OS.get_environment("GUARDAR_IMPOSTORES") != "":
			img.save_png("%s/imp_%d_%d.png" % [OS.get_environment("GUARDAR_IMPOSTORES"), malla.get_instance_id() % 1000, lado])
		img.generate_mipmaps()
		imagenes.append(img)
	# dos planos cruzados con su foto cada uno
	var st := SurfaceTool.new()
	var am := ArrayMesh.new()
	var w := alto * float(res.x) / float(res.y) * 0.5
	for lado in 2:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var eje := Vector3(1, 0, 0) if lado == 0 else Vector3(0, 0, -1)
		var y0 := ab.position.y
		var y1 := ab.position.y + alto
		var q := [eje * -w + Vector3(0, y0, 0), eje * w + Vector3(0, y0, 0), eje * w + Vector3(0, y1, 0), eje * -w + Vector3(0, y1, 0)]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		st.set_normal(Vector3.UP.lerp(eje.cross(Vector3.UP), 0.5).normalized())
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uv[k])
			st.add_vertex(q[k])
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = ImageTexture.create_from_image(imagenes[lado])
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.45
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.95
		mat.albedo_color = Color(0.82, 0.86, 0.8)
		st.set_material(mat)
		st.commit(am)
	return am

var _mat_rama: StandardMaterial3D
## Abeto de unos 12 m: tronco con corteza real y verticilos de ramas (tarjetas con textura de rama y alfa).
func _abeto_mesh(semilla: int, caida: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	if _mat_rama == null:
		_mat_rama = StandardMaterial3D.new()
		_mat_rama.albedo_texture = load("res://zarek/texturas/abeto/rama.png")
		_mat_rama.albedo_color = Color(0.78, 0.86, 0.8)
		_mat_rama.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		_mat_rama.alpha_scissor_threshold = 0.5
		_mat_rama.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE_AND_TO_ONE
		_mat_rama.alpha_antialiasing_edge = 0.3
		_mat_rama.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_rama.roughness = 0.92
		_mat_rama.backlight_enabled = true
		_mat_rama.backlight = Color(0.12, 0.2, 0.1)
		_mat_rama.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var mesh := ArrayMesh.new()
	# tronco
	var cm := CylinderMesh.new()
	cm.top_radius = 0.04
	cm.bottom_radius = 0.3
	cm.height = 12.0
	cm.radial_segments = 8
	cm.rings = 2
	var arr := cm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		verts[i].y += 6.0
	arr[Mesh.ARRAY_VERTEX] = verts
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh.surface_set_material(0, _mat.corteza)
	# ramas
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var up := Vector3.UP
	var y := 1.9 + rng.randf() * 0.4
	var giro := rng.randf() * TAU
	while y < 11.4:
		var t := y / 12.0
		var n := 4 if t < 0.8 else 3
		giro += 0.9 + rng.randf() * 0.5
		for k in n:
			var th := giro + TAU * k / n + rng.randf_range(-0.25, 0.25)
			var d := Vector3(cos(th), 0, sin(th))
			var largo := (pow(1.0 - t, 0.85) * 3.4 + 0.5) * rng.randf_range(0.85, 1.12)
			var ancho := largo * 0.62
			var phi := deg_to_rad(lerpf(30.0, 8.0, t) * caida + rng.randf_range(-6.0, 6.0))
			var eje := (d * cos(phi) - up * sin(phi)).normalized()
			var lado := up.cross(d).normalized()
			var r0 := lerpf(0.26, 0.05, t)
			var base := Vector3(0, y, 0) + d * (r0 * 0.5)
			for capa in 2:
				var w := lado.rotated(eje, 0.0 if capa == 0 else 1.25)
				var nrm := (d * 0.6 + up * 0.8).normalized()
				var q := [base - w * ancho * 0.5, base + w * ancho * 0.5, base + eje * largo + w * ancho * 0.5, base + eje * largo - w * ancho * 0.5]
				var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
				for idx in [0, 1, 2, 0, 2, 3]:
					st.set_normal(nrm)
					st.set_uv(uv[idx])
					st.add_vertex(q[idx])
		y += rng.randf_range(0.42, 0.55)
	# punta: tres tarjetas verticales cruzadas
	for k in 3:
		var a := TAU * k / 6.0
		var w := Vector3(cos(a), 0, sin(a))
		var q := [Vector3(0, 10.3, 0) - w * 0.55, Vector3(0, 10.3, 0) + w * 0.55, Vector3(0, 12.3, 0) + w * 0.55, Vector3(0, 12.3, 0) - w * 0.55]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal((w.cross(up)).normalized() * 0.3 + up * 0.7)
			st.set_uv(uv[idx])
			st.add_vertex(q[idx])
	var ramas := st.commit()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ramas.surface_get_arrays(0))
	mesh.surface_set_material(1, _mat_rama)
	return mesh

## Suelo del bosque: helechos, rocas con musgo, troncos caídos, tocones, corteza, raíces y matorral (Poly Haven, CC0).
func _sotobosque(W: float, H: float, avoid: Array) -> void:
	var cuantos := 1.0 if quality >= 2 else (0.6 if quality == 1 else 0.35)
	var lista := [["fern_02", 700, 0.8, 1.5], ["shrub_03", 260, 0.7, 1.3], ["shrub_04", 200, 0.7, 1.2], ["rock_moss_set_02", 60, 0.35, 0.7],
		["boulder_01", 45, 0.8, 2.0], ["dead_tree_trunk", 30, 0.9, 1.3], ["dead_tree_trunk_02", 30, 0.9, 1.3], ["tree_stump_02", 70, 0.8, 1.4],
		["bark_debris_01", 220, 0.8, 1.6], ["root_cluster_02", 30, 0.6, 1.0], ["dry_branches_medium_01", 180, 0.8, 1.4], ["moss_01", 160, 0.8, 1.6]]
	for it in lista:
		var nombre: String = it[0]
		var path := "res://zarek/muebles/%s.glb" % nombre
		if not ResourceLoader.exists(path):
			continue
		var ps: PackedScene = load(path)
		if ps == null:
			continue
		var raiz: Node3D = ps.instantiate()
		var partes: Array = []
		for mi in raiz.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			partes.append([m3.mesh, _xf_rel(m3, raiz)])
		raiz.free()
		var xs: Array[Transform3D] = []
		var n := int(float(it[1]) * cuantos * _escala_bosque())
		var intentos := 0
		while xs.size() < n and intentos < n * 6:
			intentos += 1
			var p := Vector2(_rng.randf_range(bosque_rect.position.x + 4.0, bosque_rect.end.x - 4.0), _rng.randf_range(bosque_rect.position.y + 4.0, bosque_rect.end.y - 4.0))
			var mal := false
			for r in avoid:
				if (r as Rect2).has_point(p):
					mal = true
					break
			if mal:
				continue
			var sc := _rng.randf_range(float(it[2]), float(it[3]))
			xs.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(p.x, -0.02, p.y)))
		for pt in partes:
			var malla: Mesh = _con_viento(pt[0], float(VEG_VIENTO[nombre][0]), float(VEG_VIENTO[nombre][1])) if VEG_VIENTO.has(nombre) else pt[0]
			var xs2: Array = []
			for x in xs:
				xs2.append(x * (pt[1] as Transform3D))
			_mm_trozos(malla, xs2, nombre in ["boulder_01", "dead_tree_trunk", "dead_tree_trunk_02", "tree_stump_02"], _alcance(nombre))

## Los jardines de la mansión llevan años sin cuidar: hierba alta, matorral, ortigas y flores silvestres.
func _jardin_salvaje() -> void:
	var zonas: Array = []
	var fuera: Array = []
	for z in plan.exterior.zonas:
		var r := Rect2(float(z[2]) * CELL, float(z[3]) * CELL, float(z[4]) * CELL, float(z[5]) * CELL)
		if z[1] == "jardin":
			zonas.append(r)
		elif z[1] in ["edificio", "agua", "camino"]:
			fuera.append(r.grow(0.8))
	var cuantos := 1.0 if quality >= 2 else (0.6 if quality == 1 else 0.35)
	var lista := [["grass_medium_01", 1400, 0.9, 1.6], ["grass_medium_02", 1200, 0.9, 1.6], ["shrub_02", 160, 0.7, 1.2], ["nettle_plant", 300, 0.8, 1.3],
		["dandelion_01", 260, 0.9, 1.3], ["celandine_01", 200, 0.9, 1.3], ["fern_02", 120, 0.7, 1.1], ["dry_branches_medium_01", 90, 0.8, 1.3], ["bark_debris_01", 60, 0.8, 1.2]]
	for it in lista:
		var nombre: String = it[0]
		var path := "res://zarek/muebles/%s.glb" % nombre
		if not ResourceLoader.exists(path):
			continue
		var ps: PackedScene = load(path)
		if ps == null:
			continue
		var raiz: Node3D = ps.instantiate()
		var partes: Array = []
		for mi in raiz.find_children("*", "MeshInstance3D", true, false):
			partes.append([(mi as MeshInstance3D).mesh, _xf_rel(mi, raiz)])
		raiz.free()
		var xs: Array[Transform3D] = []
		var n := int(float(it[1]) * cuantos)
		var intentos := 0
		while xs.size() < n and intentos < n * 8:
			intentos += 1
			var zr: Rect2 = zonas[_rng.randi_range(0, zonas.size() - 1)]
			var p := Vector2(_rng.randf_range(zr.position.x, zr.end.x), _rng.randf_range(zr.position.y, zr.end.y))
			var mal := house_rect.grow(0.3).has_point(p)
			for r in fuera:
				if mal:
					break
				mal = (r as Rect2).has_point(p)
			if mal:
				continue
			var sc := _rng.randf_range(float(it[2]), float(it[3]))
			xs.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), Vector3(p.x, 0.0, p.y)))
		for pt in partes:
			var malla: Mesh = _con_viento(pt[0], float(VEG_VIENTO[nombre][0]), float(VEG_VIENTO[nombre][1])) if VEG_VIENTO.has(nombre) else pt[0]
			var xs2: Array = []
			for x in xs:
				xs2.append(x * (pt[1] as Transform3D))
			_mm_trozos(malla, xs2, false, _alcance(nombre))

## Transformación de un nodo relativa a un antecesor (sin estar en el árbol de escena).
func _xf_rel(n: Node3D, raiz: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var q: Node = n
	while q and q != raiz:
		if q is Node3D:
			t = (q as Node3D).transform * t
		q = q.get_parent()
	return t

func _dead_tree(c: Vector3, with_swing: bool) -> void:
	# roble muerto de verdad (antes un tronco hecho con cilindros); el columpio cuelga de una rama horizontal
	var malla := _malla_glb("res://zarek/arboles/%s.glb" % ("muerto_roble" if with_swing else "muerto_roble_2"))
	if malla != null:
		var mi := MeshInstance3D.new()
		mi.mesh = malla
		mi.transform = Transform3D(Basis(Vector3.UP, 0.4).scaled(Vector3(2.0, 2.0, 2.0)), c)
		add_child(mi)
	else:
		cyl(0.35, 0.6, 7.0, c + Vector3(0, 3.5, 0), _mat.corteza, self, 8)
	_static_cyl(0.6, 4.0, c + Vector3(0, 2.0, 0))
	if with_swing:
		var rama := cyl(0.1, 0.16, 3.2, c + Vector3(1.4, 5.5, 0), _mat.corteza, self, 8)
		rama.rotation.z = PI * 0.5 - 0.08
	if with_swing:
		swing = Node3D.new()
		swing.set_meta("dyn", true)
		swing.position = c + Vector3(1.6, 5.4, 0)
		add_child(swing)
		for s in [-0.35, 0.35]:
			box(Vector3(0.03, 4.3, 0.03), Vector3(s, -2.15, 0), _mat.metal, false, swing)
		box(Vector3(0.9, 0.06, 0.35), Vector3(0, -4.3, 0), _mat.madera, false, swing)

# ---------------- marcas del plano ----------------
func _markers() -> void:
	for key in ["exterior", "sotano", "baja", "alta", "atico"]:
		var p: Dictionary = plan[key]
		for m in p.get("marcas", []):
			var k: String = m[0]
			var pos := cell_to_world(key, float(m[1]), float(m[2]))
			match k:
				"inicio":
					start_pos = pos + Vector3(0, 0, -2.0)
					_car(pos + Vector3(3.0, 0, 1.0))
				"sello":
					_sello_marcas.append(pos)
				"armario":
					# en las casetas de fuera, contra su pared oeste y de cara a la caseta (antes quedaba en medio, a
					# veces tapando la puerta)
					var cas := _caseta_de(pos)
					if not cas.is_empty():
						var rc: Rect2 = cas[1]
						var zz := rc.get_center().y if String(cas[0]) != "Cabaña del cazador" else rc.position.y + rc.size.y * 0.74
						_wardrobe(Vector3(rc.position.x + 0.15 + 0.44, 0.0, zz), Vector3(-1, 0, 0))
					else:
						_wardrobe(pos)
				"lampara":
					_lamp(pos)
				"chimenea":
					_fireplace(pos)
				"radio":
					# contra la pared más alejada de las puertas (antes quedaba en medio de la sala, entre la
					# mesa y el sofá, y sin contar para la navegación: Damián y Sofía chocaban con él)
					var sitio := _pared_para(pos, 0.5)
					radio_pos = (sitio[0] as Vector3) + Vector3(0, 1.0, 0)
					_fonografo(sitio[0], float(sitio[1]))
					despejar.append(sitio[0] as Vector3)
				"caja":
					musicbox_pos = pos + Vector3(0, 1.0, 0)
					if _prop("painted_wooden_nightstand", pos, 0.3, 1.2) != null:
						_prop("jugu_music_box_prop", pos + Vector3(0, 0.616 * 1.2, 0), 0.3, 1.6, false)
					else:
						box(Vector3(0.8, 0.8, 0.5), pos + Vector3(0, 0.4, 0), _mat.madera)
						box(Vector3(0.35, 0.2, 0.25), pos + Vector3(0, 0.9, 0), _mat.oro, false)
				"circulo":
					circle_pos = pos
					_salt_circle(pos)
				"piano":
					_piano(pos)
				"puerta":
					if str(m[3]).begins_with("Entrada"):
						front_door = pos
	var azar := RandomNumberGenerator.new()
	azar.seed = partida_seed
	var spots := [["baja", 2.0, 2.6, "pila"], ["baja", 10.4, 10.4, "sal"], ["alta", 10.5, 10.4, "pila"], ["sotano", 10.5, 10.5, "pila"],
		["exterior", 26.0, 43.0, "sal"], ["exterior", 26.5, 17.5, "pila"], ["atico", 10.0, 6.0, "sal"], ["alta", 1.5, 6.5, "sal"]]
	if partida_seed != 0:
		# cada partida reparte de otra forma pilas y bengalas entre los mismos sitios
		var tipos := spots.map(func(x): return x[3])
		for i in range(tipos.size() - 1, 0, -1):
			var j := azar.randi_range(0, i)
			var t0: String = tipos[i]
			tipos[i] = tipos[j]
			tipos[j] = t0
		for i in spots.size():
			spots[i][3] = tipos[i]
	for s in spots:
		_pickup(cell_to_world(s[0], s[1], s[2]), s[3])

var car_pos := Vector3.ZERO
var electricidad: ZarekElectricidad
func _car(p: Vector3) -> void:
	car_pos = p
	var n := Node3D.new()
	n.set_meta("dyn", true)
	n.position = p
	n.rotation.y = 0.35
	add_child(n)
	var body := _plain(Color(0.2, 0.24, 0.22), 0.4, 0.6)
	box(Vector3(1.8, 0.8, 4.4), Vector3(0, 0.75, 0), body, true, n)
	box(Vector3(1.6, 0.7, 2.2), Vector3(0, 1.45, 0.2), body, false, n)
	box(Vector3(1.55, 0.55, 0.05), Vector3(0, 1.45, -0.9), _mat.vidrio, false, n)
	for w in [Vector3(-0.9, 0.35, 1.4), Vector3(0.9, 0.35, 1.4), Vector3(-0.9, 0.35, -1.4), Vector3(0.9, 0.35, -1.4)]:
		var wh := cyl(0.36, 0.36, 0.25, w, _mat.oscuro, n, 12)
		wh.rotation.z = PI * 0.5
	var hood := box(Vector3(1.7, 0.05, 1.3), Vector3(0, 1.35, -1.6), body, false, n)
	hood.rotation.x = -0.9
	var lights := Node3D.new()
	lights.name = "intermitentes"
	n.add_child(lights)
	for s in [-0.7, 0.7]:
		var ol := OmniLight3D.new()
		ol.light_color = Color(1.0, 0.55, 0.1)
		ol.light_energy = 1.4
		ol.omni_range = 8.0
		ol.position = Vector3(s, 0.9, -2.3)
		lights.add_child(ol)
	var head := SpotLight3D.new()
	head.light_color = Color(1.0, 0.95, 0.8)
	head.light_energy = 3.0
	head.spot_range = 22.0
	head.spot_angle = 28.0
	head.position = Vector3(0, 0.8, -2.3)
	n.add_child(head)
	set_meta("car", n)

## Los objetos de la noche (ZarekHuida.objetos): lo que piden las salidas abiertas (llave del cuarto de Damián y
## gasolina para su camioneta; cizalla para el portón, rueda y gato para tu coche; cuerda con garfio para el muro).
const NOMBRE_OBJETO := {"cizalla": "la cizalla", "gasolina": "la lata de gasolina", "llave": "la llave del cuarto de Damián",
	"rueda": "la rueda de repuesto", "gato": "el gato del coche", "cuerda": "la cuerda", "garfio": "el garfio de hierro",
	"bateria": "la batería de la camioneta", "manta": "la manta de lana"}
var objetos_noche: Array = []

## Dónde tiene sentido cada objeto: la gasolina y la cizalla con las herramientas; la llave de repuesto de su
## cuarto en el llavero de la familia; tu rueda y tu gato (los robó de tu maletero) donde Damián guarda lo que les
## quita a sus víctimas; la cuerda con garfio en el desván o con los aperos.
const SITIOS_POR_OBJETO := {
	"gasolina": ["Sala de calderas", "Salida a la cochera", "Galería de servicio", "Cuarto de servicio"],
	"cizalla": ["Sala de calderas", "Galería de servicio", "Salida a la cochera", "Cava de vinos", "Cuarto de servicio"],
	"llave": ["Dormitorio de los padres", "Estudio del padre", "Tocador de la madre", "Cuarto de servicio", "Guardarropa"],
	"rueda": ["Salida a la cochera", "Galería de servicio", "Ático (vigas, baúles, muñecos tapados)", "Guardarropa"],
	"gato": ["Salida a la cochera", "Galería de servicio", "Ático (vigas, baúles, muñecos tapados)", "Cuarto de servicio", "Despensa"],
	# (el muro solo pide dos cosas: las dos lejos de la celda —ático o sótano—; con la cuerda en el cuarto de plancha
	# y el garfio en el cuarto de servicio el bot escapaba en dos minutos y medio)
	"cuerda": ["Ático (vigas, baúles, muñecos tapados)", "Galería de servicio"],
	"garfio": ["Sala de calderas", "Cava de vinos", "Salida a la cochera"],
	# la manta, en un cuarto con camas o mantas guardadas (lejos de la celda del principio)
	"manta": ["Cuarto de la ropa blanca", "Cuarto de las criadas", "Cuarto de la doncella", "Trastero de los muebles"],
	"bateria": ["Salida a la cochera", "Sala de calderas", "Galería de servicio"]}
## Salas de reserva (y para los tablones).
const SITIOS_OBJETOS := ["Cocina", "Biblioteca", "Estudio del padre", "Sala de calderas", "Cuarto del hermano", "Despensa",
	"Cuarto de huéspedes", "Sala de música", "Comedor formal", "Cava de vinos", "Dormitorio de los padres", "Salón con chimenea"]
func _repartir_objetos() -> void:
	var azar := RandomNumberGenerator.new()
	azar.seed = partida_seed
	var sitios: Array[Vector3] = []
	sitios.append_array(_sello_marcas)
	ZarekTerror._rng.seed = partida_seed + 5
	for nombre in SITIOS_OBJETOS:
		var r := _sala_por_nombre(nombre)
		if r.is_empty():
			continue
		var p := ZarekTerror._sitio_libre(self, r, 0.7)
		if p != Vector3.INF:
			sitios.append(p)
	if partida_seed != 0:
		for i in range(sitios.size() - 1, 0, -1):
			var j := azar.randi_range(0, i)
			var t0 := sitios[i]
			sitios[i] = sitios[j]
			sitios[j] = t0
	objetos_noche = ZarekHuida.objetos(partida_seed)
	# cada objeto en un sitio que tenga sentido (cambia de sala cada noche, nunca dos en la misma)
	var usados: Array[int] = []
	ZarekTerror._rng.seed = partida_seed + 11
	for tipo in objetos_noche:
		var salas: Array = (SITIOS_POR_OBJETO.get(tipo, []) as Array).duplicate()
		if partida_seed != 0:
			for i in range(salas.size() - 1, 0, -1):
				var k := azar.randi_range(0, i)
				var t1 = salas[i]
				salas[i] = salas[k]
				salas[k] = t1
		var puesto := false
		for nombre in salas:
			var r := _sala_por_nombre(nombre)
			if r.is_empty() or int(r.id) in usados:
				continue
			var p := ZarekTerror._sitio_libre(self, r, 0.7)
			if p == Vector3.INF:
				continue
			usados.append(int(r.id))
			_seal(p, tipo)
			puesto = true
			break
		if not puesto:
			# todas sus salas ya tienen otro objeto: se repite sala antes que ponerlo donde no tiene sentido
			for nombre in salas:
				var r2 := _sala_por_nombre(nombre)
				if r2.is_empty():
					continue
				var p2 := ZarekTerror._sitio_libre(self, r2, 0.7)
				if p2 != Vector3.INF:
					_seal(p2, tipo)
					puesto = true
					break
		if not puesto:
			for p in sitios:
				if not room_at(p) in usados:
					usados.append(room_at(p))
					_seal(p, tipo)
					break
	# las llaves de su camioneta: en su cuarto, entre los trofeos (si esa salida está abierta esta noche)
	var rd := _sala_por_nombre("Trofeos de Damián")
	if rd.is_empty():
		rd = _sala_por_nombre("Cuarto de Damián")
	if not rd.is_empty() and ZarekHuida.salida_bloqueada(partida_seed) != "camioneta":
		ZarekTerror._rng.seed = partida_seed + 77
		var pl := Vector3.INF
		for intento in 12:
			var q := ZarekTerror._sitio_libre(self, rd, 0.5)
			if q != Vector3.INF and q.distance_to(circle_pos) > 2.2:
				pl = q
				break
		if pl == Vector3.INF:
			var rc: Rect2 = rd.rect
			pl = Vector3(rc.position.x + 0.8, float(rd.y), rc.position.y + 0.8)
		_pickup(pl, "llaves")
	# tablones con clavos para atrancar puertas (los que sobran)
	var n_tab := 0
	for p in sitios:
		if n_tab >= 3:
			break
		var libre := true
		for sl in seals:
			if (sl.pos as Vector3).distance_to(p) < 2.0:
				libre = false
		if libre:
			_pickup(p, "tablon")
			n_tab += 1

# giro para tumbar cada objeto de la huida tal como estaría dejado en la realidad
const REAL_HUIDA := {"cizalla": Vector3(PI * 0.5, 0, 0), "rueda": Vector3(0, 0, PI * 0.5), "cuerda": Vector3(PI * 0.5, 0, 0),
	"garfio": Vector3.ZERO, "bateria": Vector3.ZERO, "gato": Vector3.ZERO, "gasolina": Vector3.ZERO}
# los objetos grandes y pesados están en el suelo, no encima de una mesita
const EN_EL_SUELO := ["rueda", "gasolina", "bateria", "gato"]

func _seal(pos: Vector3, tipo: String) -> void:
	var alto := 0.0
	if not (tipo in EN_EL_SUELO and REAL_HUIDA.has(tipo) and ResourceLoader.exists("res://zarek/objetos/s_%s.glb" % tipo)):
		alto = 0.9
		# (sin física: empujada, el objeto se quedaba flotando donde estaba la mesita)
		var mesa := _prop("side_table_tall_01", pos, 0.4, 1.15, true, _house)
		if mesa:
			alto = 0.761 * 1.15
		else:
			box(Vector3(0.8, 0.9, 0.6), pos + Vector3(0, 0.45, 0), _mat.madera)
	var n := Node3D.new()
	n.set_meta("dyn", true)
	n.position = pos + Vector3(-0.05, alto, 0)
	add_child(n)
	var real: Node3D = null
	if REAL_HUIDA.has(tipo):
		var nom := "s_" + tipo
		if tipo == "gasolina" and _rng.randf() < 0.5:
			nom = "s_gasolina2"
		real = objeto_real(nom, n, REAL_HUIDA[tipo], _rng.randf() * TAU)
	if real == null:
		_seal_codigo(n, tipo, alto)
	seals.append({"node": n, "pos": pos, "taken": false, "tipo": tipo})

func _seal_codigo(n: Node3D, tipo: String, alto: float) -> void:
	match tipo:
		"manta":
			# manta de lana doblada (el modelo de sábanas dobladas, teñido de lana parda; o por código)
			var lana := Color(0.42, 0.22, 0.16)
			var mr := objeto_real("ropa_frosted_sheets", n, Vector3.ZERO, _rng.randf() * TAU)
			if mr:
				mr.scale = Vector3(0.85, 1.4, 0.85)
				_tenir(mr, lana)
			else:
				var mt := _plain(lana, 0.95)
				for k in 4:
					var cap := box(Vector3(0.62, 0.05, 0.44), Vector3(0.0, 0.025 + k * 0.05, 0.0), mt, false, n, false)
					cap.rotation.y = 0.05 * k
		"cizalla":
			# cizalla grande: dos mangos largos de hierro con puños de goma y las mandíbulas cortas
			var goma := _plain(Color(0.45, 0.08, 0.05), 0.7)
			for s2 in [-1.0, 1.0]:
				var mango := box(Vector3(0.62, 0.025, 0.025), Vector3(0.05, 0.02, s2 * 0.035), _mat.hierro, false, n, false)
				mango.rotation.y = s2 * 0.08
				box(Vector3(0.2, 0.035, 0.035), Vector3(0.28, 0.02, s2 * 0.06), goma, false, n, false)
				var boca := box(Vector3(0.12, 0.03, 0.04), Vector3(-0.31, 0.02, s2 * 0.012), _mat.metal, false, n, false)
				boca.rotation.y = -s2 * 0.2
			cyl(0.02, 0.02, 0.05, Vector3(-0.24, 0.02, 0), _mat.metal, n, 8)
		"rueda":
			# rueda de repuesto apoyada contra la mesa (en el suelo, de canto)
			var neu := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.2
			tm.outer_radius = 0.33
			tm.rings = 20
			tm.ring_segments = 10
			neu.mesh = tm
			neu.material_override = _plain(Color(0.05, 0.05, 0.05), 0.9)
			neu.position = Vector3(0, -alto + 0.34, 0.45)
			neu.rotation.x = PI * 0.5 - 0.15
			n.add_child(neu)
			var llanta := cyl(0.2, 0.2, 0.16, Vector3.ZERO, _mat.metal, neu, 16)
			llanta.rotation.x = 0.0
		"cuerda":
			# rollo de cuerda gruesa con un garfio de hierro de tres puntas
			var cuerda_m := _plain(Color(0.42, 0.34, 0.22), 0.95)
			for k in 4:
				var anillo := MeshInstance3D.new()
				var tm2 := TorusMesh.new()
				tm2.inner_radius = 0.1 + k * 0.012
				tm2.outer_radius = 0.125 + k * 0.012
				tm2.rings = 14
				tm2.ring_segments = 5
				anillo.mesh = tm2
				anillo.material_override = cuerda_m
				anillo.position = Vector3(0, 0.02 + k * 0.02, 0)
				n.add_child(anillo)
		"garfio":
			# garfio de hierro forjado de tres puntas, oxidado
			var vara2 := cyl(0.014, 0.014, 0.3, Vector3(0, 0.03, 0), _mat.hierro, n, 6)
			vara2.rotation.z = PI * 0.5
			for k in 3:
				var una2 := box(Vector3(0.12, 0.018, 0.018), Vector3(0.17, 0.03, 0), _mat.hierro, false, n, false)
				una2.rotation.y = (k - 1) * 0.9
				una2.rotation.z = 0.6
			cyl(0.025, 0.025, 0.01, Vector3(-0.16, 0.03, 0), _mat.hierro, n, 8).rotation.z = PI * 0.5
		"bateria":
			# batería de coche: caja negra, tapa gris, dos bornes
			box(Vector3(0.26, 0.19, 0.17), Vector3(0, 0.095, 0), _plain(Color(0.06, 0.06, 0.06), 0.5), false, n, false)
			box(Vector3(0.27, 0.025, 0.18), Vector3(0, 0.2, 0), _plain(Color(0.3, 0.3, 0.28), 0.6), false, n, false)
			cyl(0.015, 0.015, 0.03, Vector3(-0.08, 0.225, 0.04), _plain(Color(0.6, 0.1, 0.05), 0.4), n, 8)
			cyl(0.015, 0.015, 0.03, Vector3(0.08, 0.225, 0.04), _mat.oscuro, n, 8)
		"gato":
			# gato de tijera: base, brazos en rombo y el husillo
			box(Vector3(0.3, 0.02, 0.09), Vector3(0, 0.01, 0), _mat.hierro, false, n, false)
			for s2 in [-1.0, 1.0]:
				for s3 in [-1.0, 1.0]:
					var br := box(Vector3(0.13, 0.015, 0.05), Vector3(s2 * 0.06, 0.06 + (s3 + 1.0) * 0.035, 0), _mat.hierro, false, n, false)
					br.rotation.z = s2 * s3 * 0.6
			box(Vector3(0.12, 0.02, 0.08), Vector3(0, 0.17, 0), _mat.hierro, false, n, false)
			var hus := cyl(0.008, 0.008, 0.36, Vector3(0, 0.095, 0), _mat.metal, n, 6)
			hus.rotation.z = PI * 0.5
		"gasolina":
			# lata de gasolina roja, abollada y oxidada, con asa y boquilla
			var roja := _plain(Color(0.45, 0.06, 0.04), 0.5, 0.6)
			box(Vector3(0.3, 0.38, 0.16), Vector3(0, 0.19, 0), roja, false, n, false)
			for s2 in [-1.0, 1.0]:
				box(Vector3(0.03, 0.03, 0.12), Vector3(s2 * 0.07, 0.4, 0), roja, false, n, false)
			box(Vector3(0.17, 0.03, 0.03), Vector3(0, 0.42, 0), roja, false, n, false)
			var boq := cyl(0.02, 0.025, 0.08, Vector3(0.12, 0.42, 0), _mat.metal, n, 8)
			boq.rotation.z = -0.5
		"llave":
			var ll := _prop("llave_antigua", Vector3.ZERO, 0.3, 1.6, false, n)
			if ll == null:
				box(Vector3(0.14, 0.01, 0.03), Vector3(0, 0.01, 0), _mat.oro, false, n, false)
			# etiqueta de cartón atada con cordel: «CUARTO D.»
			box(Vector3(0.06, 0.003, 0.04), Vector3(0.1, 0.005, 0.03), _mat.sabana, false, n, false)

func _wall_dir(pos: Vector3) -> Vector3:
	var best := Vector3(0, 0, -1)
	var bd := 1e9
	var id := room_at(pos)
	if id >= 0:
		var r: Rect2 = rooms[id].rect
		var ds := {Vector3(-1, 0, 0): pos.x - r.position.x, Vector3(1, 0, 0): r.end.x - pos.x, Vector3(0, 0, -1): pos.z - r.position.y, Vector3(0, 0, 1): r.end.y - pos.z}
		for k in ds:
			if ds[k] < bd:
				bd = ds[k]
				best = k
	return best

func _snap_to_wall(pos: Vector3, depth: float) -> Array:
	var back := _wall_dir(pos)
	var id := room_at(pos)
	var p := pos
	if id >= 0:
		var r: Rect2 = rooms[id].rect
		if back.x != 0:
			p.x = (r.position.x + depth) if back.x < 0 else (r.end.x - depth)
		else:
			p.z = (r.position.y + depth) if back.z < 0 else (r.end.y - depth)
	return [p, back]

func _wardrobe(pos: Vector3, back_fijo := Vector3.ZERO) -> void:
	var sw := _snap_to_wall(pos, 0.6)
	var wpos: Vector3 = sw[0]
	var back: Vector3 = sw[1]
	if room_at(pos) < 0:
		wpos = pos
	if back_fijo != Vector3.ZERO:
		wpos = pos
		back = back_fijo
	var n := Node3D.new()
	n.position = wpos
	n.rotation.y = atan2(-back.x, -back.z)
	# lo de dentro (ropa, perchas, zapatos) es parte del armario: la limpieza no lo mueve ni lo quita suelto (al
	# sacar una prenda de un muro, el sitio del escondite se movía con ella y quedaba dentro del mueble)
	n.set_meta("armario", true)
	add_child(n)
	# el choque sigue siendo un bloque invisible; lo que se ve es el armario modelado en Blender (zarek/kit):
	# cuerpo hueco con su barra y su balda, cornisa y copete, patas de bollo, y dos puertas de cuarterones con
	# bisagras, pomos y la cerradura de latón (antes eran cajas por código con dos tiradores de caja)
	var macizo := box(Vector3(1.6, 2.5, 0.85), Vector3(0, 1.25, 0), _mat.madera, true, n)
	macizo.visible = false
	macizo.set_meta("dyn", true)
	var puertas: Array = []
	var arm := _armario_modelo()
	if arm:
		n.add_child(arm)
		for c in arm.find_children("*", "MeshInstance3D", true, false):
			if String(c.name).begins_with("puerta"):
				puertas.append(c)
	else:
		box(Vector3(1.6, 2.5, 0.85), Vector3(0, 1.25, 0), _mat.madera, false, n)
	_ropa_armario(n)
	var front := -back
	wardrobes.append({"pos": wpos + front * 1.05, "inside": wpos + front * 0.05, "yaw": atan2(-front.x, -front.z), "puertas": puertas})

## El armario-escondite modelado (zarek/kit/armario_escondite.glb) con la madera de la casa. Las puertas llevan la
## textura pegada a ellas (no al mundo): al abrirse no «resbala» la veta.
var _mat_armario: Array = []
func _armario_modelo() -> Node3D:
	var ruta := "res://zarek/kit/armario_escondite.glb"
	if not ResourceLoader.exists(ruta):
		return null
	if _mat_armario.is_empty():
		var mad: StandardMaterial3D = _pbr("Wood066", 1.6, Color(0.5, 0.36, 0.27), 1.0)
		mad.uv1_world_triplanar = false
		var dentro: StandardMaterial3D = _pbr("Wood049", 1.6, Color(0.3, 0.23, 0.18), 0.9)
		dentro.uv1_world_triplanar = false
		_mat_armario = [mad, dentro]
	var n: Node3D = (load(ruta) as PackedScene).instantiate()
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var mm := mi.mesh.surface_get_material(i)
			match mm.resource_name if mm else "":
				"madera":
					mi.set_surface_override_material(i, _mat_armario[0])
				"interior":
					mi.set_surface_override_material(i, _mat_armario[1])
				"laton":
					mi.set_surface_override_material(i, _mat.oro)
	return n

## Dentro del armario: barra con perchas y prendas colgadas a los lados (deja el centro libre para esconderse),
## una sombrerera o sombrero en la balda y zapatos en el suelo.
const ROPA_COLGADA := ["ropa_robe", "ropa_black_dress", "ropa_dress_plain2", "ropa_1830s_frock_coat_unbuttoned", "ropa_a_fashionable_waistcoat", "ropa_gray_sweater", "ropa_heavy_worn_jacket", "ropa_victorian_vampire"]
func _ropa_armario(n: Node3D) -> void:
	_load_props_info()
	var xs := [-0.66, -0.52, -0.38, 0.38, 0.52, 0.66]
	for x in xs:
		if _rng.randf() < 0.18:
			continue
		var nombre: String = ROPA_COLGADA[_rng.randi_range(0, ROPA_COLGADA.size() - 1)]
		if not _props_info.has(nombre):
			continue
		var t := _prop_size(nombre)
		var esc := minf(1.0, 1.45 / maxf(t.y, 0.1))
		# la prenda girada: su ancho va hacia el fondo del armario y su grosor hacia los lados; las dos medidas se
		# limitan para que no se salga por las paredes (antes asomaba una tela blanca por el costado)
		var ancho := minf(1.0, 0.56 / maxf(t.x * esc, 0.1))
		var grosor := minf(0.6, 2.0 * (0.72 - absf(x)) / maxf(t.z * esc, 0.05))
		var pr := _prop(nombre, Vector3(x, 1.96 - t.y * esc, 0.07), PI * 0.5, esc, false, n)
		if pr:
			pr.scale = Vector3(esc * ancho, esc, esc * grosor)
		var pe := _prop("ropa_wood_clothes_hanger", Vector3(x, 1.86, 0.0), PI * 0.5, 0.9, false, n)
	for k in 2:
		if _rng.randf() < 0.6:
			var zap: String = ["ropa_old_shoes", "ropa_old_dirty_boots", "ropa_kirza_boots", "ropa_worn_rieker_women_leather_sh", "ropa_old_oxford_shoe"][_rng.randi_range(0, 4)]
			_prop(zap, Vector3(-0.5 + k * 1.0, 0.06, -0.1), _rng.randf_range(-0.3, 0.3), 1.0, false, n)
	var arriba: String = ["ropa_bowler_hat", "obj_top_hat_2", "ropa_sunday_hat", "ropa_frosted_sheets"][_rng.randi_range(0, 3)]
	if _props_info.has(arriba):
		var ta := _prop_size(arriba)
		_prop(arriba, Vector3(_rng.randf_range(-0.4, 0.4), 2.165, -0.09), _rng.randf() * TAU, minf(1.0, 0.45 / maxf(ta.x, ta.z)), false, n)

func wardrobe_near(p: Vector3, dist := 1.6) -> Dictionary:
	for wd in wardrobes:
		if absf(p.y - wd.pos.y) < 1.5 and Vector2(p.x - wd.pos.x, p.z - wd.pos.z).length() < dist:
			return wd
	return {}

func _lamp(pos: Vector3) -> void:
	var id := room_at(pos)
	var top := pos.y + (TECHO_VISIBLE if level_of(pos.y) < 2 else 3.225)
	var n := Node3D.new()
	n.position = Vector3(pos.x, top, pos.z)
	add_child(n)
	var bm := _plain(Color(1, 0.9, 0.7), 0.4)
	bm.emission_enabled = true
	bm.emission = Color(1, 0.7, 0.4)
	bm.emission_energy_multiplier = 0.0
	var sotano := level_of(pos.y + 0.3) < 0
	var real: Node3D = null
	if sotano:
		# en el sótano: farol de aceite colgado de una cadena (cadena, llama y rosetón modelados en Blender:
		# tools/kit/kit_casa.py)
		kit_en("cadena", n, Vector3.ZERO, {"hierro": _mat.hierro})
		real = _prop("wooden_lantern_01", Vector3(0, -1.5, 0), 0.0, 1.0, false, n)
		if real:
			real.set_meta("dyn", true)
		var llama := kit_en("llama", n, Vector3(0, -1.28, 0), {"llama": bm})
		if llama:
			llama.set_meta("dyn", true)   # suelta: si se fusionara, la llama no se encendería con la lámpara
	else:
		real = _prop("pian_medieval_chandelier", Vector3(0, -1.75, 0), 0.0, 1.25, false, n)
	if sotano:
		pass
	elif real:
		real.set_meta("dyn", true)
		for mi in real.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kit_en("cadena", n, Vector3(0, -0.004, 0), {"hierro": _mat.metal}, 0.7)
		kit_en("roseton_techo", n, Vector3(0, -0.002, 0), {"moldura": _mat.moldura})
		var llamas := kit_en("llamas_8", n, Vector3.ZERO, {"llama": bm})
		if llamas:
			llamas.set_meta("dyn", true)
	else:
		kit_en("cadena", n, Vector3(0, -0.004, 0), {"hierro": _mat.metal}, 0.8)
		kit_en("roseton_techo", n, Vector3(0, -0.002, 0), {"moldura": _mat.moldura})
	var light := OmniLight3D.new()
	light.position.y = -1.15
	light.light_color = Color(1.0, 0.8, 0.56)
	var r: Rect2 = rooms[id].rect if id >= 0 else Rect2(pos.x - 6, pos.z - 6, 12, 12)
	light.omni_range = clampf(maxf(r.size.x, r.size.y) * 0.8, 8.0, 18.0)
	light.omni_attenuation = 1.7
	light.light_energy = 2.6
	light.visible = false
	n.add_child(light)
	var l := {"node": n, "light": light, "bulb": bm, "pos": pos, "room": id, "on": false, "broken": false, "base": 2.4, "flicker": 0.0, "modo": "fija", "e": 1.0, "obj": 1.0, "t": 0.0, "rafaga": 0}
	lamps.append(l)
	if id >= 0:
		rooms[id]["lamps"] = rooms[id].get("lamps", []) + [l]

# ---------------- luz eléctrica: bombillas de filamento, apliques y lámparas colgantes ----------------
## Bombillas de filamento de carbón de principios de siglo (unos 2700 K). Cada sala o tramo de pasillo tiene un
## modo: «fija» (luz estable), «parpadea» (la mayoría: caídas breves, ráfagas y apagones con el zumbido de la
## corriente) o «apagada» (bombillas fundidas: salas y tramos oscuros).
## Bombilla incandescente vieja (~2400 K): luz naranja cálida, no blanca.
const COLOR_BOMBILLA := Color(1.0, 0.72, 0.44)
static var _tex_halo: ImageTexture
## Bombilla Edison real (modelo con cristal, casquillo y filamento) colgando boca abajo en `pos`. Devuelve el
## nodo y añade a `mats` los materiales que brillan (filamento y cristal) para encenderlos con la corriente.
func _bombilla_real(padre: Node3D, pos: Vector3, mats: Array) -> Node3D:
	const RUTA := "res://zarek/objetos/e_bombilla_edison.glb"
	if not ResourceLoader.exists(RUTA):
		return null
	var b: Node3D = (load(RUTA) as PackedScene).instantiate()
	b.rotation.x = PI
	b.position = pos
	b.set_meta("dyn", true)
	padre.add_child(b)
	for mi in b.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		m3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in m3.get_surface_override_material_count():
			var mt := m3.mesh.surface_get_material(k)
			if not (mt is StandardMaterial3D):
				continue
			var nm := String(mt.resource_name).to_lower()
			var c := (mt as StandardMaterial3D).duplicate() as StandardMaterial3D
			if nm.begins_with("glow"):
				c.emission_enabled = true
				c.emission = Color(1.0, 0.55, 0.2)
				c.emission_energy_multiplier = 0.0
				c.set_meta("brillo", 9.0)
			elif nm.begins_with("glass"):
				c.emission_enabled = true
				c.emission = Color(1.0, 0.7, 0.4)
				c.emission_energy_multiplier = 0.0
				c.set_meta("brillo", 0.7)
			else:
				continue
			m3.set_surface_override_material(k, c)
			mats.append(c)
	return b

## Brillo del filamento y del cristal de las bombillas reales de una lámpara (0 apagada, 1 encendida).
func _brillo(l: Dictionary, e: float) -> void:
	if l.has("relleno"):
		var rl: OmniLight3D = l.relleno
		rl.light_energy = float(rl.get_meta("e")) * e
	for c in l.get("cristales", []):
		(c as StandardMaterial3D).emission_energy_multiplier = float((c as StandardMaterial3D).get_meta("brillo", 1.0)) * e * e
## Halo alrededor de una bombilla encendida (se ve brillar aunque el móvil no tenga resplandor).
func _halo(padre: Node3D, pos: Vector3, tam: float) -> MeshInstance3D:
	if _tex_halo == null:
		var s := 64
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		for y in s:
			for x in s:
				var d := Vector2(x - s * 0.5 + 0.5, y - s * 0.5 + 0.5).length() / (s * 0.5)
				var a := clampf(1.0 - d, 0.0, 1.0)
				a = a * a * (0.35 + 0.65 * a * a)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		_tex_halo = ImageTexture.create_from_image(img)
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = _tex_halo
	m.albedo_color = Color(1.0, 0.68, 0.38, 0.75)
	m.no_depth_test = false
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.visible = false
	mi.set_meta("dyn", true)
	padre.add_child(mi)
	return mi
var _malla_bombilla: Mesh
var _malla_filamento: Mesh
var _mat_vidrio_bombilla: StandardMaterial3D
var _mat_esmalte: StandardMaterial3D
var _mat_tulipa: StandardMaterial3D

## Monta un modelo de lámpara (objetos/luz_*.glb) dentro de n y devuelve su caja en el espacio de n. Si es de
## pared, se gira para que su lado plano quede contra la pared (local −Z) y se apoya en ella.
const LUZ_PARED := {"aplique_antiguo": 0.0, "aplique_brazo": PI, "aplique_cristal": PI * 0.5, "aplique_doble": PI, "aplique_retro": PI * 0.5}
func _modelo_luz(nombre: String, n: Node3D, pared: bool) -> AABB:
	var real := _prop("luz_" + nombre, Vector3.ZERO, float(LUZ_PARED.get(nombre, 0.0)), 1.8 if nombre == "colgante_esmalte" else 1.0, false, n)
	if real == null:
		return AABB(Vector3(-0.1, -0.2, 0), Vector3(0.2, 0.2, 0.2))
	var ab := AABB()
	var primero := true
	var inv := n.global_transform.affine_inverse()
	for mi in real.find_children("*", "MeshInstance3D", true, false):
		var g := (mi as MeshInstance3D)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var caja: AABB = (inv * g.global_transform) * g.get_aabb()
		ab = caja if primero else ab.merge(caja)
		primero = false
	# de pared: el centro a la altura del nodo y el fondo tocando la pared; colgante: la parte de arriba en el cable
	var mover := Vector3(-ab.get_center().x, -ab.get_center().y, -ab.position.z) if pared else Vector3(-ab.get_center().x, -ab.end.y, -ab.get_center().z)
	real.position += mover
	ab.position += mover
	return ab

func _bombilla(padre: Node3D, pos: Vector3, compartido: StandardMaterial3D = null, solo_nucleo := false) -> StandardMaterial3D:
	if _malla_bombilla == null:
		var sm := SphereMesh.new()
		sm.radius = 0.034
		sm.height = 0.085
		sm.radial_segments = 12
		sm.rings = 6
		_malla_bombilla = sm
		var fm := CylinderMesh.new()
		fm.top_radius = 0.004
		fm.bottom_radius = 0.004
		fm.height = 0.045
		fm.radial_segments = 4
		_malla_filamento = fm
		_mat_vidrio_bombilla = _plain(Color(1.0, 0.92, 0.8, 0.35), 0.1)
		_mat_vidrio_bombilla.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_esmalte = _plain(Color(0.16, 0.22, 0.18), 0.35, 0.2)
		_mat_tulipa = _plain(Color(0.95, 0.88, 0.75, 0.82), 0.3)
		_mat_tulipa.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat_tulipa.cull_mode = BaseMaterial3D.CULL_DISABLED
	if solo_nucleo:
		# solo el resplandor del filamento dentro de una pantalla o tulipa del modelo
		var fil0 := compartido
		if fil0 == null:
			fil0 = _plain(Color(1, 0.8, 0.5), 0.5)
			fil0.emission_enabled = true
			fil0.emission = Color(1.0, 0.6, 0.25)
			fil0.emission_energy_multiplier = 0.0
		var nucleo := MeshInstance3D.new()
		nucleo.mesh = _malla_bombilla
		nucleo.scale = Vector3(0.5, 0.65, 0.5)
		nucleo.material_override = fil0
		nucleo.position = pos
		nucleo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nucleo.set_meta("dyn", true)
		padre.add_child(nucleo)
		return fil0
	# casquillo de latón, ampolla de cristal y el filamento incandescente (su brillo sigue a la luz)
	cyl(0.016, 0.016, 0.035, pos + Vector3(0, 0.055, 0), _mat.laton_viejo if _mat.has("laton_viejo") else _mat.oro, padre, 8)
	var vidrio := MeshInstance3D.new()
	vidrio.mesh = _malla_bombilla
	vidrio.material_override = _mat_vidrio_bombilla
	vidrio.position = pos
	vidrio.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(vidrio)
	var fil := _plain(Color(1, 0.8, 0.5), 0.5)
	fil.emission_enabled = true
	fil.emission = Color(1.0, 0.6, 0.25)
	fil.emission_energy_multiplier = 0.0
	# halo: la ampolla entera brilla un poco
	var halo := MeshInstance3D.new()
	halo.mesh = _malla_bombilla
	halo.scale = Vector3(0.45, 0.6, 0.45)
	halo.material_override = fil
	halo.position = pos
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	padre.add_child(halo)
	halo.set_meta("dyn", true)
	return fil

## Crea una luz eléctrica. tipo: "colgante" (pantalla de esmalte), "desnuda" (bombilla colgando del cable),
## "aplique" (brazo de latón y tulipa en la pared; dir = hacia dónde mira, fuera de la pared).
func _luz_electrica(pos: Vector3, tipo: String, dir := Vector3.ZERO, alcance := 7.0) -> Dictionary:
	var id := room_at(pos + Vector3(0, 0.3, 0))
	var n := Node3D.new()
	var centro_luz := Vector3.ZERO
	var fil: StandardMaterial3D
	var modelo := String(ZarekHistoria.LAMPARA.get(String(rooms[id].name) if id >= 0 else "", ""))
	var t_sala := String(rooms[id].type) if id >= 0 else ""
	if tipo == "aplique":
		n.position = Vector3(pos.x, pos.y + 2.0, pos.z)
		n.rotation.y = atan2(dir.x, dir.z)
		add_child(n)
		if modelo == "" or not modelo.begins_with("aplique"):
			if t_sala in ["dormitorio", "epicentro"]:
				modelo = ["aplique_doble", "aplique_antiguo"][_rng.randi() % 2]
			elif t_sala in ["servicio", "sotano"]:
				modelo = ["aplique_cristal", "aplique_retro"][_rng.randi() % 2]
			else:
				modelo = ["aplique_antiguo", "aplique_brazo", "aplique_retro"][_rng.randi() % 3]
		var ab := _modelo_luz(modelo, n, true)
		var c := ab.get_center()
		if modelo == "aplique_doble":
			fil = _bombilla(n, Vector3(-ab.size.x * 0.33, c.y + 0.02, c.z + 0.05), null, true)
			_bombilla(n, Vector3(ab.size.x * 0.33, c.y + 0.02, c.z + 0.05), fil, true)
		else:
			fil = _bombilla(n, Vector3(0, c.y + 0.03, c.z + 0.02), null, true)
		centro_luz = Vector3(0, c.y + 0.05, ab.end.z + 0.08)
	else:
		var techo := pos.y + (TECHO_VISIBLE if level_of(pos.y + 0.3) < 2 else 3.225)
		var cable := 0.5 + _rng.randf() * 0.5 if tipo == "colgante" else 0.8 + _rng.randf() * 0.6
		n.position = Vector3(pos.x, techo, pos.z)
		add_child(n)
		# florón de baquelita (con un rosetón de yeso en las salas buenas) y cable de tela trenzado, modelados en
		# Blender (tools/kit/kit_casa.py). Con el cable de 8 mm de antes no se veía nada y la bombilla parecía
		# flotar en el aire (lo vio el usuario): el trenzado mide unos 2 cm.
		if t_sala not in ["servicio", "sotano", "pasillo"] and level_of(pos.y + 0.3) < 2 and level_of(pos.y + 0.3) >= 0:
			kit_en("roseton_pequeno", n, Vector3(0, -0.002, 0), {"moldura": _mat.moldura})
			kit_en("floron", n, Vector3(0, -0.02, 0), {"baquelita": _mat_baquelita(), "laton": _mat.oro})
			kit("cable", Vector3(0, -0.07, 0), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(1.4, cable - 0.07, 1.4), {"cable": _mat_cable()}, false, n)
		else:
			kit_en("floron", n, Vector3(0, -0.002, 0), {"baquelita": _mat_baquelita(), "laton": _mat.oro})
			kit("cable", Vector3(0, -0.05, 0), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(1.4, cable - 0.05, 1.4), {"cable": _mat_cable()}, false, n)
		if tipo == "colgante":
			if modelo == "" or not modelo.begins_with("colgante"):
				modelo = "colgante_jaula" if t_sala in ["servicio", "sotano"] or int(rooms[id].level if id >= 0 else 0) >= 2 else "colgante_industrial"
			var cuelga := Node3D.new()
			cuelga.position = Vector3(0, -cable, 0)
			n.add_child(cuelga)
			var ab := _modelo_luz(modelo, cuelga, false)
			fil = _bombilla(cuelga, Vector3(0, ab.position.y + ab.size.y * (0.22 if modelo == "colgante_jaula" else 0.12), 0), null, true)
			centro_luz = Vector3(0, -cable + ab.position.y + ab.size.y * 0.1, 0)
		else:
			# bombilla Edison de verdad colgando del cable: casquillo, cristal y filamento que se pone al rojo
			var cristales: Array = []
			var b := _bombilla_real(n, Vector3(0, -cable, 0), cristales)
			if b == null:
				b = _prop("luz_bombilla_edison", Vector3(0, -cable - 0.135, 0), 0.0, 1.1, false, n)
				if b:
					b.rotation.x = PI
					b.position.y = -cable
			fil = _bombilla(n, Vector3(0, -cable - 0.09, 0), null, true)
			centro_luz = Vector3(0, -cable - 0.1, 0)
			n.set_meta("cristales", cristales)
	var light := OmniLight3D.new()
	light.position = centro_luz
	light.light_color = COLOR_BOMBILLA
	# caída física (casi cuadrática): charco de luz cerca de la lámpara y penumbra en los rincones
	light.omni_range = alcance * 1.3
	light.omni_attenuation = 1.9
	light.light_energy = 2.6 if tipo == "aplique" else (3.4 if tipo == "colgante" else 2.8)
	light.light_size = 0.05
	light.light_specular = 0.45
	var halo := _halo(n, centro_luz, 0.55 if tipo == "aplique" else 0.75)
	light.visible = false
	n.add_child(light)
	var l := {"node": n, "light": light, "bulb": fil, "pos": pos, "room": id, "on": false, "broken": false, "halo": halo, "tipo": tipo,
		"cristales": n.get_meta("cristales", []),
		"base": light.light_energy, "flicker": 0.0, "modo": "fija", "e": 1.0, "obj": 1.0, "t": _rng.randf() * 4.0, "rafaga": 0}
	lamps.append(l)
	if id >= 0:
		rooms[id]["lamps"] = rooms[id].get("lamps", []) + [l]
	return l

var _m_ceniza: StandardMaterial3D
func _mat_ceniza() -> StandardMaterial3D:
	if _m_ceniza == null:
		_m_ceniza = _plain(Color(0.22, 0.21, 0.2), 1.0)
	return _m_ceniza

var _m_baquelita: StandardMaterial3D
func _mat_baquelita() -> StandardMaterial3D:
	if _m_baquelita == null:
		_m_baquelita = _plain(Color(0.09, 0.06, 0.045), 0.35)
	return _m_baquelita

var _m_cable: StandardMaterial3D
func _mat_cable() -> StandardMaterial3D:
	if _m_cable == null:
		_m_cable = _plain(Color(0.2, 0.16, 0.12), 0.8)
	return _m_cable

## ¿Hay pared en ese borde de la sala (no puerta, ni hueco hacia la misma sala)?
func _sep_pared(p: Vector3, fuera: Vector3) -> float:
	return (WT * 0.5 + 0.04) if room_at(p + fuera * 0.4 + Vector3(0, 0.5, 0)) >= 0 else 0.27

func _pared_libre(r: Dictionary, p: Vector3, fuera: Vector3) -> bool:
	# ni junto a una puerta o un arco: según lo ancho que sea el hueco (en el borde de un arco ancho el aplique
	# quedaba colgando en el aire, en medio del hueco)
	for d in doors:
		var dp: Vector3 = d.pos
		# (y donde se apoya la hoja abierta: se comía el aplique; un arco no tiene hoja)
		var radio := float(d.get("gap", 1.2)) * (0.5 if d.get("arco", false) else 1.5) + (0.6 if d.get("arco", false) else 0.35)
		if absf(p.y - dp.y) < 1.6 and Vector2(p.x - dp.x, p.z - dp.z).length() < radio:
			return false
	# ni en las paredes por donde sube una escalera (los peldaños y el pasamanos cortarían lo colgado)
	if _sobre_escalera(p, 0.3):
		return false
	var otra := room_at(p + fuera * 0.4 + Vector3(0, 0.5, 0))
	return otra != int(r.id)

func sotano_sala(r: Dictionary) -> bool:
	return int(r.level) < 0

func _iluminar_salas() -> void:
	for r in rooms:
		var t := String(r.type)
		if t in ["jardin", "tunel", "roca", "agua", "camino", "edificio"] or int(r.level) < -1:
			continue
		var nombre := String(r.name)
		if nombre.begins_with("MANSI") or nombre.begins_with("Terrenos"):
			continue
		var rc: Rect2 = r.rect
		var y := float(r.y)
		var nuevas: Array = []
		var es_pasillo := t == "pasillo" or nombre.begins_with("Pasillo") or nombre.begins_with("Galería")
		if es_pasillo:
			# apliques alternando paredes cada ~5,5 m a lo largo del pasillo
			var largo_x := rc.size.x >= rc.size.y
			var largo := rc.size.x if largo_x else rc.size.y
			var n := maxi(2, int(largo / 5.5))
			for i in n:
				var f := (i + 0.5) / n
				var lado := i % 2
				var p: Vector3
				var fuera: Vector3
				if largo_x:
					p = Vector3(rc.position.x + rc.size.x * f, y, rc.position.y if lado == 0 else rc.end.y)
					fuera = Vector3(0, 0, -1 if lado == 0 else 1)
				else:
					p = Vector3(rc.position.x if lado == 0 else rc.end.x, y, rc.position.y + rc.size.y * f)
					fuera = Vector3(-1 if lado == 0 else 1, 0, 0)
				var hecho := false
				for desliza in [0.0, 0.9, -0.9, 1.8, -1.8]:
					var q := p + (Vector3(desliza, 0, 0) if largo_x else Vector3(0, 0, desliza))
					for intento in 2:
						var qq := q
						var ff := fuera
						if intento == 1:
							ff = -fuera
							qq = q - fuera * (rc.size.y if largo_x else rc.size.x)
						if _pared_libre(r, qq, ff):
							nuevas.append(_luz_electrica(qq - ff * _sep_pared(qq, ff), "aplique", -ff, 6.5))
							hecho = true
							break
					if hecho:
						break
		elif r.get("lamps", []).is_empty():
			var c := rc.get_center()
			var tipo := "colgante"
			if t in ["servicio", "sotano", "bano", "cocina"] or int(r.level) >= 2:
				tipo = "desnuda" if _rng.randf() < 0.8 else "colgante"
			elif _rng.randf() < 0.3:
				tipo = "desnuda"
			var alc := clampf(maxf(rc.size.x, rc.size.y) * 0.75, 5.5, 10.0)
			if t == "dormitorio" or t == "epicentro":
				# dos apliques a los lados del centro de la pared más larga
				var largo_x := rc.size.x >= rc.size.y
				for k in [-1, 1]:
					var p := Vector3(c.x + (k * rc.size.x * 0.22 if largo_x else 0.0), y, c.y + (0.0 if largo_x else k * rc.size.y * 0.22))
					var fuera := Vector3(0, 0, -1) if largo_x else Vector3(-1, 0, 0)
					var q := Vector3(p.x if largo_x else rc.position.x, y, rc.position.y if largo_x else p.z)
					if _pared_libre(r, q, fuera):
						nuevas.append(_luz_electrica(q - fuera * _sep_pared(q, fuera), "aplique", -fuera, alc * 0.8))
			if nuevas.is_empty():
				nuevas.append(_luz_electrica(Vector3(c.x + 0.3, y, c.y + 0.3), tipo, Vector3.ZERO, alc))
		# cada sala es CLARA, en PENUMBRA u OSCURA (el usuario: «no toda la casa con la misma luz; partes claras y
		# partes oscuras para alumbrar con la linterna»). Lo fija la historia o el azar de la partida:
		# clara 45 % (todas las luces fijas y una luz de relleno que llena la sala), penumbra 25 % (parpadean, relleno
		# débil) y oscura 30 % (bombillas fundidas: solo la linterna)
		var modo_sala := String(ZarekHistoria.LUZ_MODO.get(nombre, ""))
		var zona := "clara"
		if modo_sala == "apagada":
			zona = "oscura"
		elif modo_sala == "fija":
			zona = "clara"
		elif modo_sala == "parpadea":
			zona = "penumbra" if _rng.randf() < 0.7 else "clara"
		else:
			var dz := _rng.randf()
			zona = "clara" if dz < 0.45 else ("penumbra" if dz < 0.7 else "oscura")
		if sotano_sala(r):
			# el sótano es más oscuro: allí manda la linterna
			zona = "oscura" if _rng.randf() < 0.5 else zona
			# la sala de calderas (el cuadro eléctrico) y el pasillo siempre tienen luz: los fusibles la apagan
			if nombre.begins_with("Sala de calderas") or nombre.begins_with("Pasillo del sótano"):
				zona = "clara"
		r["zona_luz"] = zona
		if OS.get_environment("VER_ZONAS") != "":
			print("ZONA ", nombre, " | ", zona, " | ", rc.get_center(), " y=", y)
		var todas: Array = r.get("lamps", [])
		if not todas.is_empty() and zona != "oscura":
			var l0: Dictionary = todas[0]
			var rel := OmniLight3D.new()
			rel.position = Vector3(rc.get_center().x, y + 2.0, rc.get_center().y)
			rel.omni_range = clampf(rc.size.length() * 0.95, 6.0, 18.0)
			rel.omni_attenuation = 0.9
			rel.light_energy = 1.3 if zona == "clara" else 0.4
			rel.light_color = Color(1.0, 0.86, 0.66)
			rel.light_specular = 0.0
			rel.shadow_enabled = false
			rel.visible = false
			rel.set_meta("e", rel.light_energy)
			rel.set_meta("relleno", true)
			add_child(rel)
			l0["relleno"] = rel
		for i in todas.size():
			var l: Dictionary = todas[i]
			var modo := "fija" if zona == "clara" else ("parpadea" if zona == "penumbra" else "apagada")
			if modo_sala == "tramos":
				modo = ["fija", "fija", "parpadea", "apagada"][int(i / 2) % 4]
			elif zona == "clara" and _rng.randf() < 0.12:
				modo = "parpadea"
			l.modo = modo
			if modo == "apagada":
				l.broken = true
			if ZarekHistoria.LUZ.has(nombre):
				(l.light as OmniLight3D).light_color = ZarekHistoria.LUZ[nombre]
			if modo == "parpadea":
				var zum := AudioStreamPlayer3D.new()
				zum.stream = AetherSynth.make("zumbido")
				zum.volume_db = -26.0
				zum.unit_size = 1.2
				zum.max_distance = 7.0
				zum.autoplay = true
				zum.position = (l.light as OmniLight3D).position
				(l.node as Node3D).add_child(zum)
				l["zumbido"] = zum

## Parpadeo realista de una bombilla vieja: casi siempre encendida, con caídas breves, ráfagas de cortes y algún
## apagón de un par de segundos; el filamento tarda unas centésimas en enfriarse y calentarse.
func _parpadeo(l: Dictionary, delta: float) -> void:
	l.t -= delta
	if l.t <= 0.0:
		if l.rafaga > 0:
			l.rafaga -= 1
			l.obj = 0.05 if l.obj > 0.5 else 1.0
			l.t = randf_range(0.03, 0.12)
		else:
			var dado := randf()
			if l.obj < 0.5:
				l.obj = 1.0
				l.t = randf_range(1.5, 7.0)
			elif dado < 0.45:
				l.obj = randf_range(0.2, 0.6)
				l.t = randf_range(0.05, 0.25)
			elif dado < 0.85:
				l.rafaga = randi_range(3, 9)
				l.t = 0.0
			else:
				l.obj = 0.0
				l.t = randf_range(0.6, 2.5)
	var tau := 0.035 if l.obj < l.e else 0.06
	l.e = lerpf(float(l.e), float(l.obj), 1.0 - exp(-delta / tau))
	var e: float = l.e
	(l.light as OmniLight3D).light_energy = float(l.base) * e
	(l.bulb as StandardMaterial3D).emission_energy_multiplier = 4.0 * e * e
	_brillo(l, e)
	if l.has("halo") and is_instance_valid(l.halo):
		(l.halo as MeshInstance3D).visible = e > 0.08
		((l.halo as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.75 * e
	if l.has("zumbido"):
		(l.zumbido as AudioStreamPlayer3D).volume_db = -26.0 + 10.0 * (1.0 - e) * float(e > 0.05)

func lamp_near(p: Vector3, dist := 2.2) -> Dictionary:
	for l in lamps:
		if absf(p.y - l.pos.y) < 1.5 and Vector2(p.x - l.pos.x, p.z - l.pos.z).length() < dist:
			return l
	return {}

func set_lamp(l: Dictionary, on: bool) -> void:
	if l.is_empty() or l.broken:
		return
	l.on = on
	l.light.visible = on
	if l.has("relleno"):
		(l.relleno as OmniLight3D).visible = on
	l.bulb.emission_energy_multiplier = 3.5 if on else 0.0
	_brillo(l, 1.0 if on else 0.0)
	if l.has("halo") and is_instance_valid(l.halo):
		(l.halo as MeshInstance3D).visible = on
	if l.has("zumbido"):
		(l.zumbido as AudioStreamPlayer3D).playing = on

func break_lamp(l: Dictionary) -> void:
	set_lamp(l, false)
	l.broken = true

func flicker_lamp(l: Dictionary, sec: float) -> void:
	if l.on and not l.broken:
		l.flicker = sec

func is_lit(p: Vector3) -> bool:
	var id := room_at(p)
	if id < 0:
		return false
	for l in rooms[id].get("lamps", []):
		if l.on and not l.broken:
			return true
	return false

func _fireplace(pos: Vector3) -> void:
	var sw := _snap_to_wall(pos, 0.45)
	var fpos: Vector3 = sw[0]
	var back: Vector3 = sw[1]
	var n := Node3D.new()
	n.position = fpos
	n.rotation.y = atan2(-back.x, -back.z)
	add_child(n)
	chimeneas.append({"pos": fpos, "back": back})
	var real := _prop("pian_victorian_fire_place__free", Vector3(0, 0, -0.1), 0.0, 1.1, true, n)
	_tenir(real, Color(0.72, 0.66, 0.62))
	if real == null:
		box(Vector3(2.2, 1.4, 0.7), Vector3(0, 0.7, 0), _mat.marmol, true, n)
		box(Vector3(1.2, 0.9, 0.72), Vector3(0, 0.5, 0.02), _mat.oscuro, false, n)
		box(Vector3(2.5, 0.12, 0.85), Vector3(0, 1.45, 0.05), _mat.marmol, false, n)
	# retrato grande sobre la chimenea
	if _prop("fancy_picture_frame_02", Vector3(0, 2.35, -0.19), 0.0, 1.7, false, n) == null:
		box(Vector3(1.0, 1.2, 0.06), Vector3(0, 2.3, -0.3), _mat.oro, false, n)
	# cesta de hierro con tres leños a medio quemar, brasas y ceniza (modelada en Blender: tools/kit/kit_casa.py)
	kit_en("fuego_hogar", n, Vector3(0, 0, 0.12), {"hierro": _mat.hierro, "corteza": _mat.corteza,
		"corte": _mat.madera_vieja, "brasas": _mat.fuego, "ceniza": _mat_ceniza()}, 1.0, true)
	n.add_child(_llamas())
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.45, 0.15)
	l.omni_range = 8.0
	l.light_energy = 1.3
	l.position = Vector3(0, 0.6, 0.9)
	l.set_meta("e", 1.3)
	n.add_child(l)
	fires.append(l)

## Llamas de chimenea con partículas aditivas.
func _llamas() -> CPUParticles3D:
	var ps := CPUParticles3D.new()
	ps.amount = 70
	ps.lifetime = 0.7
	ps.position = Vector3(0, 0.14, 0.12)
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ps.emission_box_extents = Vector3(0.24, 0.02, 0.08)
	ps.direction = Vector3(0, 1, 0)
	ps.spread = 12.0
	ps.gravity = Vector3(0, 0.6, 0)
	ps.initial_velocity_min = 0.25
	ps.initial_velocity_max = 0.55
	ps.scale_amount_min = 0.6
	ps.scale_amount_max = 1.2
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.5)); cv.add_point(Vector2(0.3, 1.0)); cv.add_point(Vector2(1, 0.0))
	ps.scale_amount_curve = cv
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.85, 0.4, 1.0))
	gr.set_color(1, Color(0.8, 0.15, 0.02, 0.0))
	ps.color_ramp = gr
	var qm := QuadMesh.new()
	qm.size = Vector2(0.16, 0.22)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	fm.vertex_color_use_as_albedo = true
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var tex := GradientTexture2D.new()
	var g2 := Gradient.new()
	g2.set_color(0, Color(1, 1, 1, 1)); g2.set_color(1, Color(1, 1, 1, 0))
	tex.gradient = g2
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.6); tex.fill_to = Vector2(0.5, 0.05)
	fm.albedo_texture = tex
	qm.material = fm
	ps.mesh = qm
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return ps

## Donde duerme Damián (antes el círculo de sal): un colchón asqueroso en el suelo, una manta, un cubo y
## velas. Aquí se prepara la trampa; el centro (radio 1,9) queda libre para moverse.
func _salt_circle(pos: Vector3) -> void:
	var tela := StandardMaterial3D.new()
	tela.albedo_texture = load("res://zarek/terror/tela_sangre.png")
	tela.roughness = 0.95
	var lado := _plain(Color(0.2, 0.15, 0.11), 0.95)
	var base := box(Vector3(1.04, 0.15, 2.04), pos + Vector3(0, 0.075, 0), lado, false, self, false)
	base.rotation.y = 0.15
	var colchon := box(Vector3(0.98, 0.04, 1.98), pos + Vector3(0, 0.165, 0), _pbr("Fabric028", 1.0, Color(0.62, 0.56, 0.46), 1.0), false, self, false)
	colchon.rotation.y = 0.15
	var mancha := ZarekTerror._calco(self, "sangre_charco_2", pos + Vector3(0.1, 0.186, -0.3), Vector3.UP, Vector2(0.9, 0.9), 0.7)
	mancha.set_meta("dyn", true)
	ZarekTerror._calco(self, "sangre_salpicadura_1", pos + Vector3(-0.2, 0.186, 0.5), Vector3.UP, Vector2(0.6, 0.6), 2.0).set_meta("dyn", true)
	var manta := box(Vector3(0.9, 0.05, 1.0), pos + Vector3(0.05, 0.2, 0.4), _pbr("Fabric028", 1.0, Color(0.25, 0.22, 0.18), 1.0), false, self, false)
	manta.rotation = Vector3(0.0, 0.4, 0.05)
	box(Vector3(0.45, 0.14, 0.3), pos + Vector3(-0.05, 0.25, -0.75), _mat.sabana, false, self, false)  # almohada
	for i in 6:
		var a := TAU * i / 6.0 + 0.4
		var cp := pos + Vector3(cos(a) * 2.4, 0, sin(a) * 2.4)
		cyl(0.04, 0.05, 0.22, cp + Vector3(0, 0.11, 0), _mat.moldura, self, 6)
		cyl(0.0, 0.025, 0.07, cp + Vector3(0, 0.26, 0), _mat.fuego, self, 6)
	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, 0.6, 0)
	l.light_color = Color(1, 0.5, 0.25)
	l.omni_range = 6.0
	l.light_energy = 0.6
	l.set_meta("e", 0.6)
	add_child(l)
	fires.append(l)

## Un sitio contra la pared de la sala de `pos`, lo más lejos posible de sus puertas y de las esquinas:
## [posición a `dentro` m del eje del muro, giro para mirar hacia la sala].
func _pared_para(pos: Vector3, dentro: float) -> Array:
	var ri := room_at(pos + Vector3(0, 0.5, 0))
	if ri < 0:
		return [pos, 0.0]
	var rc: Rect2 = rooms[ri].rect
	var mejor: Array = [pos, 0.0]
	var mejor_d := -1.0
	for lado in 4:
		for f in [0.3, 0.5, 0.7]:
			var q: Vector3
			var giro := 0.0
			match lado:
				0:
					q = Vector3(rc.position.x + rc.size.x * f, pos.y, rc.position.y + dentro)
					giro = 0.0
				1:
					q = Vector3(rc.position.x + rc.size.x * f, pos.y, rc.end.y - dentro)
					giro = PI
				2:
					q = Vector3(rc.position.x + dentro, pos.y, rc.position.y + rc.size.y * f)
					giro = PI * 0.5
				_:
					q = Vector3(rc.end.x - dentro, pos.y, rc.position.y + rc.size.y * f)
					giro = -PI * 0.5
			if _sobre_escalera(q, 0.6):
				continue
			var dmin := 99.0
			for d in doors:
				if absf((d.pos as Vector3).y - pos.y) < 1.0:
					dmin = minf(dmin, Vector2((d.pos as Vector3).x - q.x, (d.pos as Vector3).z - q.z).length())
			for vi in ventanas_info:
				var wv: Vector3 = vi.c
				if absf(wv.y - pos.y) < 1.0 and Vector2(wv.x - q.x, wv.z - q.z).length() < 1.0:
					dmin -= 1.5   # mejor no bajo una ventana
			if dmin > mejor_d:
				mejor_d = dmin
				mejor = [q, giro]
	return mejor

## Fonógrafo de bocina sobre un aparador (hacia 1900): es la «radio» que se enciende sola.
func _fonografo(pos: Vector3, giro := 0.0) -> void:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = giro
	add_child(n)
	# su hueco también para la navegación (va fuera de la casa fusionada)
	var hueco := box(Vector3(0.95, 1.0, 0.55), pos + Vector3(0, 0.5, 0), _mat.madera, true)
	hueco.basis = Basis(Vector3.UP, giro)
	hueco.visible = false
	hueco.set_meta("dyn", true)
	var mueble := _prop("painted_wooden_cabinet", Vector3.ZERO, 0.0, 0.85, true, n)
	_tenir(mueble, Color(0.42, 0.3, 0.22))
	var top := 1.0 if mueble else 0.8
	if mueble == null:
		box(Vector3(1.0, 0.8, 0.55), Vector3(0, 0.4, 0), _mat.madera, true, n)
	# gramófono de manivela modelado en Blender (tools/kit/kit_casa.py): caja con manivela, plato con fieltro y
	# disco, brazo con la caja acústica y bocina de latón en flor (antes, una caja, un cilindro y un cono)
	var laton := _plain(Color(0.5, 0.36, 0.17), 0.45, 0.9)
	kit_en("fonografo", n, Vector3(0, top, 0), {"madera": _mat.madera, "laton": laton,
		"negro": _plain(Color(0.015, 0.015, 0.015), 0.3), "fieltro": _plain(Color(0.09, 0.15, 0.08), 1.0),
		"etiqueta": _plain(Color(0.5, 0.07, 0.05), 0.7)}, 1.0, true)

## Piano de cola real con su banqueta (el teclado mira al sur) y partituras por el suelo.
func _piano(pos: Vector3) -> void:
	if _prop("pian_old_wooden_grand_piano", pos, 0.0, 1.05) == null:
		box(Vector3(1.5, 1.0, 2.0), pos + Vector3(0, 0.5, 0), _mat.oscuro)
		return
	_prop("pian_piano_stool_3d_scan", pos + Vector3(0.1, 0, 1.55), 0.3, 0.9)
	_prop("pian_candelabra", pos + Vector3(-0.45, 1.05, -0.3), 0.0, 0.3, false)

func _pickup(pos: Vector3, kind: String) -> void:
	var n := Node3D.new()
	n.set_meta("dyn", true)
	n.position = pos
	add_child(n)
	var alto := 0.8
	if kind == "tablon":
		alto = 0.0  # los tablones están en el suelo, apilados, no encima de una mesita
	elif _prop("side_table_01", Vector3.ZERO, _rng.randf() * TAU, 1.0, true, n) != null:
		alto = 0.551
	else:
		box(Vector3(0.6, 0.8, 0.45), Vector3(0, 0.4, 0), _mat.madera, true, n)
	var mi: Node3D
	# objetos reales (Objaverse) encima de la mesita; si falta el modelo, la pieza hecha por código
	var real := {"pila": [["s_pila", Vector3.ZERO, Vector3.ZERO]],
		"llaves": [["s_llaves_coche", Vector3.ZERO, Vector3.ZERO]],
		"tablon": [["t_tablas_podridas", Vector3.ZERO, Vector3.ZERO], ["s_martillo_clavos", Vector3(PI * 0.5, 0, 0), Vector3(0.1, 0.035, 0.05)]],
		"bengala": [["s_bengala", Vector3.ZERO, Vector3.ZERO], ["s_bengala2", Vector3.ZERO, Vector3(0.02, 0.0, 0.06)]]}
	var clave := kind if real.has(kind) else "bengala"
	if ResourceLoader.exists("res://zarek/objetos/%s.glb" % String(real[clave][0][0])):
		mi = Node3D.new()
		mi.position = Vector3(0, alto, 0)
		n.add_child(mi)
		for r in real[clave]:
			var o := objeto_real(String(r[0]), mi, r[1], _rng.randf() * TAU, r[2])
			if o and String(r[0]) == "t_tablas_podridas":
				o.scale = Vector3.ONE * 0.75
		pickups.append({"node": n, "pos": pos, "kind": kind, "taken": false, "item": mi})
		return
	if kind == "pila":
		# pila de la linterna del jugador: cuerpo negro con etiqueta verde apagada y polo de cobre
		var m := _plain(Color(0.06, 0.07, 0.06), 0.35, 0.3)
		m.emission_enabled = true
		m.emission = Color(0.1, 0.35, 0.15)
		m.emission_energy_multiplier = 0.25
		mi = cyl(0.017, 0.017, 0.06, Vector3(0, alto + 0.018, 0), m, n, 12)
		mi.rotation.z = PI * 0.5
		var polo := cyl(0.006, 0.006, 0.006, Vector3(0.033, 0, 0), _mat.oro, mi, 8)
		polo.rotation.z = 0.0
		for k in 2:
			var otra := cyl(0.017, 0.017, 0.06, Vector3(0.05 + k * 0.04, alto + 0.03, 0.06), m, n, 12)
			otra.rotation.x = PI * 0.5 * float(k == 0)
	elif kind == "llaves":
		# llavero del coche alquilado con su etiqueta
		mi = box(Vector3(0.05, 0.008, 0.025), Vector3(0, alto + 0.005, 0), _mat.metal, false, n, false)
		cyl(0.018, 0.018, 0.006, Vector3(0.04, 0.0, 0.0), _mat.laton_viejo, mi, 12)
		box(Vector3(0.07, 0.004, 0.035), Vector3(0.09, 0.0, 0.01), _plain(Color(0.75, 0.7, 0.55), 0.8), false, mi, false)
	elif kind == "tablon":
		# tablones de madera con clavos y un martillo
		mi = box(Vector3(0.9, 0.03, 0.14), Vector3(0, alto + 0.016, 0), _mat.madera_vieja, false, n, false)
		box(Vector3(0.85, 0.03, 0.13), Vector3(0.02, 0.03, 0.03), _mat.madera_vieja, false, mi, false).rotation.y = 0.2
		box(Vector3(0.03, 0.03, 0.28), Vector3(-0.2, 0.06, 0.1), _mat.madera, false, mi, false)
		box(Vector3(0.1, 0.035, 0.035), Vector3(-0.2, 0.06, 0.24), _mat.hierro, false, mi, false)
	else:
		# bengalas de carretera (las que llevaban las víctimas): dos tubos rojos con capuchón
		var rojo := _plain(Color(0.6, 0.05, 0.03), 0.5)
		mi = cyl(0.018, 0.018, 0.24, Vector3(0, alto + 0.018, 0), rojo, n, 10)
		mi.rotation.z = PI * 0.5
		cyl(0.02, 0.02, 0.04, Vector3(0.13, alto + 0.018, 0), _mat.oscuro, mi if false else n, 10).rotation.z = PI * 0.5
		var otra := cyl(0.018, 0.018, 0.24, Vector3(0.02, alto + 0.018, 0.05), rojo, n, 10)
		otra.rotation = Vector3(0, 0.3, PI * 0.5)
	pickups.append({"node": n, "pos": pos, "kind": kind, "taken": false, "item": mi})

# ---------------- pasos especiales ----------------
## Dónde van los pasos con escalera de mano (el ático, el pozo y la trampilla del túnel). Se calcula antes de
## levantar las plantas: el hueco de cada trampilla se corta de verdad en el suelo y en el techo (`_hole`).
var pasos_info := {}
func _pasos_plan() -> void:
	# --- trampilla del ático: en el rellano de la escalera de servicio, contra el muro este ---
	var wx := cell_to_world("alta", 14.0, 4.35).x          # muro este de la casa (exterior)
	var zc := cell_to_world("alta", 13.75, 4.35).z
	var cara_muro := wx - 0.25
	var at := {"pared": Vector3(1, 0, 0), "rail": Vector3(cara_muro - 0.12, 0, zc), "linea": Vector3(cara_muro - 0.55, 0, zc),
		"hueco": Rect2(cara_muro - 1.0, zc - 0.5, 1.0, 1.0), "y0": lvl_y(1), "y1": lvl_y(2)}
	pasos_info["atico"] = at
	if not _hole.has(2):
		_hole[2] = []
	_hole[2].append(at.hueco)
	# --- el pozo: del brocal, en el jardín, al aljibe del sótano, justo debajo ---
	var zp := _zone("Pozo (aljibe)")
	if zp.size != Vector2.ZERO:
		var w := Vector3(zp.get_center().x, 0, zp.get_center().y)
		var e := Vector3(1, 0, 0)   # los peldaños, en la pared del pozo que da a la casa
		var po := {"centro": w, "pared": e, "rail": w + e * 0.72, "linea": w + e * 0.32, "hueco": Rect2(w.x - 0.8, w.z - 0.8, 1.6, 1.6),
			"y0": lvl_y(-1), "y1": 0.0}
		pasos_info["pozo"] = po
		if not _hole.has(0):
			_hole[0] = []
		_hole[0].append(po.hueco)
	# --- trampilla del túnel: dentro de la caseta de la salida del túnel, encima del túnel ---
	var zt := _zone("Salida del túnel")
	if zt.size != Vector2.ZERO:
		var t := Vector3(zt.get_center().x + 0.55, 0, zt.get_center().y - 0.1)
		var tu := {"centro": t, "pared": Vector3(1, 0, 0), "rail": t + Vector3(0.4, 0, 0), "linea": t + Vector3(-0.02, 0, 0),
			"hueco": Rect2(t.x - 0.5, t.z - 0.45, 1.0, 0.9), "y0": lvl_y(-1), "y1": 0.1}
		pasos_info["tunel"] = tu
		if not _hole.has(0):
			_hole[0] = []
		_hole[0].append(tu.hueco)

## Pasos especiales. Cada uno lleva su camino («camino»): la vista sube de verdad por la escalera de mano y por el
## hueco de la trampilla, se descuelga por el pozo o se mete por el pasadizo. Antes: fundido a negro y aparecías
## al otro lado, con escaleras de mano contra la pared que no llevaban a ningún hueco (lo vio el usuario).
func _portals() -> void:
	print("ZAREK pasos abiertos sin puerta: %d de %d" % [arcos, doors.size()])
	# conducto de la ropa: de la ropa blanca (arriba) al cuarto de servicio (abajo); solo de bajada y solo Sofía
	var ca := cell_to_world("alta", 13.3, 0.1)
	var cb := cell_to_world("baja", 13.0, 1.2)
	_conducto(ca, cb)
	despejar.append(cb)
	despejar.append(ca + Vector3(0, 0, 0.7))
	portals.append({"pos": ca + Vector3(0, 0, 0.75), "to": cb, "text": "tirarte por el conducto de la ropa (solo de bajada)", "solo_sofia": true, "conducto": true,
		"camino": {"modo": "conducto", "boca": ca + Vector3(0, 0, 0.3), "cae": cb}})
	_paso_atico()
	_paso_pozo()
	_paso_tunel()
	_paso_pasadizo()

var _mat_negro: StandardMaterial3D
## Negro sin luz: el fondo de un hueco (el pozo, la trampilla del túnel, el pasadizo) parece no tener fin.
func _negro_hueco() -> StandardMaterial3D:
	if _mat_negro == null:
		_mat_negro = StandardMaterial3D.new()
		_mat_negro.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat_negro.albedo_color = Color(0, 0, 0)
	return _mat_negro

## Escalera de mano vertical: dos largueros y peldaños cada 30 cm. `rail` = centro (al pie), `lado` = a lo largo
## de los peldaños. De hierro (el pozo) o de madera vieja.
func _escalera_vertical(rail: Vector3, lado: Vector3, y0: float, y1: float, hierro := false) -> void:
	var mat: Material = _mat.hierro if hierro else _mat.madera_vieja
	var alto := y1 - y0
	for s2: float in [-0.24, 0.24]:
		var q := Vector3(rail.x, y0 + alto * 0.5, rail.z) + lado * s2
		if hierro:
			cyl(0.018, 0.018, alto, q, mat, self, 6)
		else:
			box(Vector3(0.07, alto, 0.07), q, mat, false, self)
	var k := 0
	var y := y0 + 0.28
	while y < y1 - 0.05:
		var pel: MeshInstance3D
		if hierro:
			pel = cyl(0.014, 0.014, 0.5, Vector3(rail.x, y, rail.z), mat, self, 6)
			pel.rotation = Vector3(0, 0, PI * 0.5) if absf(lado.x) > 0.5 else Vector3(PI * 0.5, 0, 0)
		else:
			pel = box(Vector3(0.5, 0.045, 0.05) if absf(lado.x) > 0.5 else Vector3(0.05, 0.045, 0.5), Vector3(rail.x, y, rail.z), mat, false, self)
		y += 0.3
		k += 1

## Paredes invisibles (que no cuentan para la navegación) alrededor de un hueco del suelo: nadie se cae por él.
func _barrera_hueco(h: Rect2, y: float, abierto: Vector3 = Vector3.ZERO) -> void:
	var lados := [[Vector3(h.get_center().x, 0, h.position.y), Vector3(h.size.x, 0, 0.06), Vector3(0, 0, -1)],
		[Vector3(h.get_center().x, 0, h.end.y), Vector3(h.size.x, 0, 0.06), Vector3(0, 0, 1)],
		[Vector3(h.position.x, 0, h.get_center().y), Vector3(0.06, 0, h.size.y), Vector3(-1, 0, 0)],
		[Vector3(h.end.x, 0, h.get_center().y), Vector3(0.06, 0, h.size.y), Vector3(1, 0, 0)]]
	for l in lados:
		if (l[2] as Vector3).dot(abierto) > 0.5:
			continue
		var sb := StaticBody3D.new()
		sb.collision_layer = CAPA_BORDE
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = (l[1] as Vector3) + Vector3(0.0, 1.1, 0.0)
		cs.shape = bs
		sb.add_child(cs)
		sb.position = (l[0] as Vector3) + Vector3(0, y + 0.55, 0)
		add_child(sb)

## Marco de tablas alrededor de un hueco del suelo (arriba) o del techo (abajo).
func _marco_hueco(h: Rect2, y: float, mat: Material, alto := 0.06) -> void:
	box(Vector3(h.size.x + 0.16, alto, 0.08), Vector3(h.get_center().x, y + alto * 0.5, h.position.y - 0.04), mat, false, self)
	box(Vector3(h.size.x + 0.16, alto, 0.08), Vector3(h.get_center().x, y + alto * 0.5, h.end.y + 0.04), mat, false, self)
	box(Vector3(0.08, alto, h.size.y), Vector3(h.position.x - 0.04, y + alto * 0.5, h.get_center().y), mat, false, self)
	box(Vector3(0.08, alto, h.size.y), Vector3(h.end.x + 0.04, y + alto * 0.5, h.get_center().y), mat, false, self)

## Del rellano de la escalera de servicio al ático: escalera de mano de madera que sube por una trampilla abierta.
func _paso_atico() -> void:
	var at: Dictionary = pasos_info.get("atico", {})
	if at.is_empty():
		return
	var h: Rect2 = at.hueco
	var y0: float = at.y0
	var y1: float = at.y1
	var lado := Vector3(0, 0, 1)
	_escalera_vertical(at.rail, lado, y0, y1 + 1.05)
	# en el techo del rellano, el canto del hueco; arriba, el marco y la tapa abierta contra la pared norte
	_marco_hueco(h, y0 + WALL_H - 0.1, _mat.madera_vieja, 0.1)
	_marco_hueco(h, y1, _mat.madera_vieja, 0.05)
	var tapa := Node3D.new()
	add_child(tapa)
	tapa.position = Vector3(h.get_center().x, y1 + 0.05, h.position.y)
	box(Vector3(h.size.x - 0.04, 0.04, h.size.y - 0.04), Vector3(0, 0.02, (h.size.y - 0.04) * 0.5), _mat.tablas, false, tapa)
	for zz in [0.2, h.size.y - 0.25]:
		box(Vector3(h.size.x - 0.1, 0.05, 0.08), Vector3(0, 0.045, zz), _mat.madera_vieja, false, tapa)
	tapa.rotation.x = -PI * 0.56
	_barrera_hueco(h, y1)
	var linea: Vector3 = at.linea
	var abajo := Vector3(linea.x - 0.45, y0, linea.z)
	var arriba := Vector3(h.position.x - 0.75, y1, h.get_center().y)
	despejar.append(abajo)
	despejar.append(arriba)
	var cam := {"modo": "escalera", "linea": linea, "y0": y0, "y1": y1, "cara": at.pared, "abajo": abajo,
		"arriba": [Vector3(linea.x, y1 + 0.02, linea.z) - Vector3(at.pared) * 0.05, arriba], "son": "paso_escalera"}
	portals.append({"pos": abajo, "to": arriba, "text": "subir al ático por la escalera de mano", "camino": cam, "sube": true})
	portals.append({"pos": arriba, "to": abajo, "text": "bajar por la trampilla", "camino": cam, "sube": false})

## El pozo del jardín baja al aljibe del sótano: peldaños de hierro en la pared del pozo y, abajo, una escalera de
## hierro que sale de un hueco redondo del techo.
func _paso_pozo() -> void:
	var po: Dictionary = pasos_info.get("pozo", {})
	if po.is_empty():
		return
	var w: Vector3 = po.centro
	var e: Vector3 = po.pared
	var lado := Vector3(0, 0, 1)
	var y0: float = po.y0
	var h: Rect2 = po.hueco
	# dentro del brocal, negro: el pozo parece hondo (antes se veía la hierba a un metro, como un macetero)
	var fondo := cyl(1.0, 1.0, 0.02, w + Vector3(0, 0.06, 0), _negro_hueco(), self, 24)
	fondo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# arriba: grapas de hierro clavadas en la pared del pozo (se ven al asomarse)
	var y := 0.75
	while y > -0.6:
		var g := cyl(0.013, 0.013, 0.42, w + e * 0.8 + Vector3(0, y, 0), _mat.hierro, self, 6)
		g.rotation.x = PI * 0.5
		y -= 0.32
	# abajo: el hueco del techo forrado de piedra, negro por dentro, y la escalera hasta el suelo del aljibe
	var techo := y0 + WALL_H
	for l in [[Vector3(h.get_center().x, 0, h.position.y + 0.05), Vector3(h.size.x, 0, 0.1)], [Vector3(h.get_center().x, 0, h.end.y - 0.05), Vector3(h.size.x, 0, 0.1)],
			[Vector3(h.position.x + 0.05, 0, h.get_center().y), Vector3(0.1, 0, h.size.y)], [Vector3(h.end.x - 0.05, 0, h.get_center().y), Vector3(0.1, 0, h.size.y)]]:
		box((l[1] as Vector3) + Vector3(0, 0.36, 0), (l[0] as Vector3) + Vector3(0, techo - 0.1, 0), _mat.piedra, false, self)
	box(Vector3(h.size.x, 0.03, h.size.y), Vector3(h.get_center().x, techo + 0.06, h.get_center().y), _negro_hueco(), false, self, false)
	_escalera_vertical(po.rail, lado, y0, techo + 0.05, true)
	var linea: Vector3 = po.linea
	var abajo := Vector3(linea.x - 0.45, y0, linea.z)
	var fuera := w + e * 2.05
	despejar.append(abajo)
	var cam := {"modo": "escalera", "linea": linea, "y0": y0, "y1": 0.95, "cara": e, "abajo": abajo,
		"arriba": [w + e * 1.25 + Vector3(0, 1.0, 0), fuera], "oscuro": Vector2(y0 + 1.7, -0.9), "son": "impacto_metal", "vol": -14.0,
		"brocal": true}
	portals.append({"pos": fuera, "to": abajo, "text": "bajar por el pozo", "camino": cam, "sube": false})
	portals.append({"pos": abajo, "to": fuera, "text": "subir por la escalera del pozo", "camino": cam, "sube": true})

## La trampilla de la caseta de la salida del túnel: abierta en el suelo, con la escalera asomando, y abajo el
## hueco del techo del túnel por donde baja la escalera.
func _paso_tunel() -> void:
	var tu: Dictionary = pasos_info.get("tunel", {})
	if tu.is_empty():
		return
	var h: Rect2 = tu.hueco
	var y0: float = tu.y0
	var lado := Vector3(0, 0, 1)
	var techo := y0 + WALL_H
	# forro de tablas del hueco entre el techo del túnel y el suelo de la caseta, negro por dentro
	for l in [[Vector3(h.get_center().x, 0, h.position.y + 0.03), Vector3(h.size.x, 0, 0.06)], [Vector3(h.get_center().x, 0, h.end.y - 0.03), Vector3(h.size.x, 0, 0.06)],
			[Vector3(h.position.x + 0.03, 0, h.get_center().y), Vector3(0.06, 0, h.size.y)], [Vector3(h.end.x - 0.03, 0, h.get_center().y), Vector3(0.06, 0, h.size.y)]]:
		box((l[1] as Vector3) + Vector3(0, 0.32, 0), (l[0] as Vector3) + Vector3(0, techo - 0.12, 0), _mat.tablas, false, self)
	box(Vector3(h.size.x, 0.03, h.size.y), Vector3(h.get_center().x, 0.035, h.get_center().y), _negro_hueco(), false, self, false)
	_escalera_vertical(tu.rail, lado, y0, 1.05)
	# marco y tapa abierta, tumbada en el suelo al oeste del hueco
	_marco_hueco(h, 0.06, _mat.madera_vieja, 0.05)
	var tapa := Node3D.new()
	add_child(tapa)
	tapa.position = Vector3(h.position.x, 0.1, h.get_center().y)
	box(Vector3(h.size.x - 0.04, 0.04, h.size.y - 0.04), Vector3(-(h.size.x - 0.04) * 0.5, 0.02, 0), _mat.tablas, false, tapa)
	for xx in [0.18, h.size.x - 0.22]:
		box(Vector3(0.06, 0.012, h.size.y - 0.08), Vector3(-xx, 0.046, 0), _mat.hierro, false, tapa)
	_barrera_hueco(h, 0.0, Vector3.ZERO)
	var linea: Vector3 = tu.linea
	var abajo := Vector3(linea.x - 0.45, y0, linea.z)
	var arriba := Vector3(h.position.x - 0.55, 0.1, h.get_center().y)   # (sobre las tablas de la caseta)
	despejar.append(abajo)
	var cam := {"modo": "escalera", "linea": linea, "y0": y0, "y1": 0.1, "cara": tu.pared, "abajo": abajo,
		"arriba": [Vector3(linea.x - 0.1, 0.12, linea.z), arriba], "oscuro": Vector2(y0 + 1.6, -0.95), "son": "paso_escalera"}
	portals.append({"pos": arriba, "to": abajo, "text": "bajar al túnel por la trampilla", "camino": cam, "sube": false})
	portals.append({"pos": abajo, "to": arriba, "text": "subir a la superficie", "camino": cam, "sube": true})

## El pasadizo: tras el librero del estudio, unos escalones de piedra bajan a oscuras por dentro del muro y salen
## por un hueco de la pared de la galería de servicio, en el sótano.
func _paso_pasadizo() -> void:
	var pa := _sitio_librero(cell_to_world("baja", 4.6, 2.5))
	var pb := cell_to_world("sotano", 11.5, 3.5)
	var lib := _librero_secreto(pa)
	var sw := _snap_to_wall(pa, 0.2)
	var atras_a: Vector3 = sw[1]
	despejar.append(lib)
	var boca := _boca_pasadizo(pb)
	var atras_b: Vector3 = boca[1]
	var frente_a := lib - atras_a * 0.95
	var frente_b: Vector3 = (boca[0] as Vector3) - atras_b * 1.0
	despejar.append(frente_b)
	var cam_a := {"modo": "pasadizo", "dentro": lib - atras_a * 0.22, "sale_dentro": (boca[0] as Vector3) - atras_b * 0.1, "sale": frente_b, "baja": true}
	var cam_b := {"modo": "pasadizo", "dentro": (boca[0] as Vector3) - atras_b * 0.2, "sale_dentro": lib - atras_a * 0.25, "sale": frente_a, "baja": false}
	portals.append({"pos": frente_a, "to": frente_b, "text": "empujar el librero (pasadizo)", "camino": cam_a})
	portals.append({"pos": frente_b, "to": frente_a, "text": "volver por el pasadizo", "camino": cam_b})

## Sitio para el librero del pasadizo: el trozo de pared de la sala más cercano a `p` que quede lejos de las
## puertas (que la hoja al abrirse no lo tape: estaba al lado de la puerta del este y la hoja abierta lo cubría) y de
## las ventanas.
func _sitio_librero(p: Vector3) -> Vector3:
	var id := room_at(p + Vector3(0, 0.3, 0))
	if id < 0:
		return p
	var rc: Rect2 = rooms[id].rect
	var nivel := int(rooms[id].level)
	var mejor := p
	var bd := INF
	var lados := [[Vector2(rc.position.x, rc.position.y), Vector2(rc.end.x, rc.position.y)], [Vector2(rc.position.x, rc.end.y), Vector2(rc.end.x, rc.end.y)],
		[Vector2(rc.position.x, rc.position.y), Vector2(rc.position.x, rc.end.y)], [Vector2(rc.end.x, rc.position.y), Vector2(rc.end.x, rc.end.y)]]
	var adentro := [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]
	for il in lados.size():
		var l: Array = lados[il]
		var a: Vector2 = l[0]
		var b: Vector2 = l[1]
		var largo := a.distance_to(b)
		var t := 0.9
		while t < largo - 0.9:
			var q2 := a.lerp(b, t / largo)
			# (un poco dentro de la sala: en la raya justa de la pared room_at podía dar la sala de al lado)
			var q := Vector3(q2.x, p.y, q2.y) + (adentro[il] as Vector3) * 0.35
			t += 0.3
			var lejos := true
			for d in doors:
				if int(d.get("level", 0)) != nivel:
					continue
				var dp: Vector3 = d.pos
				if Vector2(dp.x - q.x, dp.z - q.z).length() < float(d.get("gap", 1.2)) * 1.5 + 0.7:
					lejos = false
					break
			if not lejos or ventana_cerca(q, 1.3) or _sobre_escalera(q, 0.8):
				continue
			var dd := Vector2(q.x - p.x, q.z - p.z).length()
			if dd < bd:
				bd = dd
				mejor = q
	return mejor

## Boca del pasadizo en un muro del sótano: hueco negro con jambas y dintel de piedra y un umbral gastado.
## Devuelve [punto en la cara del muro, hacia el muro].
func _boca_pasadizo(p: Vector3) -> Array:
	var sw := _snap_to_wall(p, 0.0)
	var q: Vector3 = sw[0]
	var atras: Vector3 = sw[1]
	var id := room_at(p + Vector3(0, 0.3, 0))
	var cara := 0.155
	if id >= 0 and room_at(q + atras * 0.6 + Vector3(0, 0.3, 0)) < 0:
		cara = 0.25
	var c := q - atras * cara
	var ej := Vector3(-atras.z, 0, atras.x)
	var yaw := atan2(atras.x, atras.z)
	var hueco := box(Vector3(1.0, 2.05, 0.02), c - atras * 0.012 + Vector3(0, 1.025, 0), _negro_hueco(), false, self, false)
	hueco.rotation.y = yaw
	for s2 in [-1.0, 1.0]:
		var j := box(Vector3(0.2, 2.25, 0.14), c + ej * s2 * 0.6 - atras * 0.05 + Vector3(0, 1.125, 0), _mat.piedra, false, self)
		j.rotation.y = yaw
	var din := box(Vector3(1.45, 0.24, 0.16), c - atras * 0.06 + Vector3(0, 2.17, 0), _mat.piedra, false, self)
	din.rotation.y = yaw
	var umbral := box(Vector3(1.05, 0.06, 0.34), c - atras * 0.15 + Vector3(0, 0.03, 0), _mat.piedra, false, self, false)
	umbral.rotation.y = yaw
	return [c, atras]

## La boca del conducto de la ropa (trampilla de madera en la pared) y donde cae, abajo, un montón de sábanas.
func _conducto(arriba: Vector3, abajo: Vector3) -> void:
	box(Vector3(0.75, 0.75, 0.12), arriba + Vector3(0, 0.75, -0.0), _mat.oscuro, false, null, false)
	box(Vector3(0.85, 0.08, 0.16), arriba + Vector3(0, 1.16, 0.0), _mat.madera, false, null, false)
	box(Vector3(0.85, 0.08, 0.16), arriba + Vector3(0, 0.34, 0.0), _mat.madera, false, null, false)
	var tapa := box(Vector3(0.7, 0.7, 0.04), arriba + Vector3(0, 0.75, 0.32), _mat.madera, false, null, false)
	tapa.rotation.x = -0.9
	if _prop("ropa_frosted_sheets", abajo + Vector3(0.3, 0.0, 0.2), 0.4, 1.3, false) == null:
		box(Vector3(1.0, 0.3, 0.8), abajo + Vector3(0, 0.15, 0), _mat.tela if _mat.has("tela") else _mat.madera, false, null, false)

var _mat_hueco: StandardMaterial3D
var chimeneas: Array = []

## Escalera de mano contra la pared (pozo, túnel, salida del pasadizo).
func _escalera_mano(p: Vector3) -> Vector3:
	var sw := _snap_to_wall(p, 0.25)
	var base: Vector3 = sw[0]
	var back: Vector3 = sw[1]
	var lado := Vector3(-back.z, 0, back.x)
	for s in [-0.25, 0.25]:
		box(Vector3(0.06, 3.4, 0.06), base + lado * s + Vector3(0, 1.7, 0), _mat.madera, false, self)
	for k in 10:
		var pel := box(Vector3(0.5, 0.04, 0.04), base + Vector3(0, 0.3 + k * 0.32, 0), _mat.madera, false, self)
		pel.rotation.y = atan2(lado.x, lado.z) + PI * 0.5
	return base

## La estantería que gira: entreabierta, deja ver la oscuridad del pasadizo detrás.
func _librero_secreto(p: Vector3) -> Vector3:
	var sw := _snap_to_wall(p, 0.2)
	var pos: Vector3 = sw[0]
	var back: Vector3 = sw[1]
	var yaw := atan2(-back.x, -back.z)
	box(Vector3(1.2, 2.3, 0.05) if absf(back.z) > 0.5 else Vector3(0.05, 2.3, 1.2), pos + back * 0.16 + Vector3(0, 1.15, 0), _mat.oscuro, false, self, false)
	var lib := _prop("vict_antique_wooden_bookcase___ga", pos - back * 0.05, yaw + 0.35, 0.8, false, self)
	if lib == null:
		box(Vector3(1.4, 2.1, 0.32), pos + Vector3(0, 1.05, 0), _mat.madera, false, self)
	return pos

func portal_near(p: Vector3, dist := 1.7) -> Dictionary:
	for pt in portals:
		if absf(p.y - pt.pos.y) < 1.6 and Vector2(p.x - pt.pos.x, p.z - pt.pos.z).length() < dist:
			return pt
	return {}

# ---------------- decorado victoriano ----------------
func _decorate() -> void:
	var deco := ZarekDecorado.new(self)
	for r in rooms:
		deco.vestir(r)
	ZarekEscondites.aplicar(self, deco)
	_pinturas_distintas()
	_identidad_salas()
	ZarekAbandono.aplicar(self)
	ZarekTerror.aplicar(self)
	ZarekGore.aplicar(self)
	_repartir_objetos()
	if OS.get_environment("SIN_RUINA") == "":
		ZarekRuina.aplicar(self)
	if OS.get_environment("CON_DIVISIONES") != "":  # las divisiones se quitaron: la casa tiene ya salas de tamaño real
		ZarekDivisiones.aplicar(self)
	electricidad = ZarekElectricidad.new()
	electricidad.instalar(self)
	for r in rooms:
		var t: String = r.type
		var rect: Rect2 = r.rect
		var y: float = r.y
		var name: String = r.name
		var c := Vector3(rect.get_center().x, y, rect.get_center().y)
		if t in ["jardin", "agua"]:
			continue
		if t in ["tunel", "roca"]:
			_tunnel_props(r)
			continue
		if name == "Salón con chimenea":
			# sala de muestra: alfombra bajo los sofás y retratos; el resto lo pone ZarekDecorado
			_alfombra(Vector3(rect.position.x + 3.6, y, rect.position.y + 3.6), 3.4, 4.4, 0.0)
			pass  # el rincón del piano ya no cabe en el salón de tamaño real
			_artesonado(r)
			_polvo(r)
			_oclusion(r)
			continue
		if t in ["sala", "dormitorio", "epicentro"] and rect.size.x > 6 and rect.size.y > 6 and not name.begins_with("Vestíbulo"):
			var ax := minf(rect.size.x * 0.55, 6.0)
			var az := minf(rect.size.y * 0.55, 8.0)
			if ax > az:
				_alfombra(c, az, ax, PI * 0.5)
			else:
				_alfombra(c, ax, az, 0.0)
		# acabado común de todas las salas interiores: esquinas en sombra, polvo en el aire y vigas en las grandes
		if t != "jardin" and t != "agua":
			_manchas(r)
		if level_of(y) >= 0 and t != "jardin":
			_oclusion(r)
			_polvo(r, 60 if t in ["pasillo", "servicio"] else 110)
			if t == "sala" and rect.size.x >= 9 and rect.size.y >= 9 and not ("vestíbulo" in name.to_lower()) and level_of(y) < 2:
				_artesonado(r)
		var lname := name.to_lower()
		# dentro de la casa amuebla ZarekDecorado (también las salas nuevas del plano de medidas reales)
		if name in SALAS_A_MANO or int(r.level) >= 0:
			pass
		elif "baile" in lname:
			for k in 6:
				_chair_real(c + Vector3((-0.35 + (k % 3) * 0.35) * rect.size.x, 0, (-0.35 + (k / 3) * 0.7) * rect.size.y), _rng.randf() * TAU, "ArmChair_01" if k % 2 == 0 else "Rockingchair_01")
			_prop("vintage_grandfather_clock_01", Vector3(rect.position.x + 0.6, y, rect.position.y + 0.5), 0.0)
			_prop("gothic_statue", Vector3(rect.end.x - 2.0, y, rect.position.y + 2.0), -PI * 0.75, 0.9)
		elif "biblioteca" in lname and name != "Biblioteca":
			_shelves_around(r, 0.6)
		elif "comedor" in lname and name != "Comedor formal":
			if _prop("dining_table", c + Vector3(0, 0, -1.2), PI * 0.5) != null:
				_prop("dining_table", c + Vector3(0, 0, 1.2), PI * 0.5)
				for k in 4:
					_prop("dining_chair_02", c + Vector3(-1.05, 0, -2.4 + k * 1.6), PI * 0.5)
					_prop("dining_chair_02", c + Vector3(1.05, 0, -2.4 + k * 1.6), -PI * 0.5)
				_prop("brass_candleholders", c + Vector3(0, 0.88, 0), PI * 0.5, 0.8, false)
				_prop("GothicCabinet_01", Vector3(rect.position.x + 0.7, y, c.z), PI * 0.5)
			else:
				box(Vector3(2.0, 0.08, 9.0), c + Vector3(0, 0.82, 0), _mat.madera, true)
				box(Vector3(1.6, 0.78, 8.6), c + Vector3(0, 0.39, 0), _mat.madera, false)
		elif lname == "cocina":
			pass  # la monta ZarekDecorado._cocina
		elif t == "dormitorio":
			var cama := "GothicBed_01" if ("padres" in lname or "principal" in lname) else "old_bed_frame"
			var bp := Vector3(rect.position.x + 1.2, y, c.z)
			if _prop(cama, bp, PI * 0.5) != null:
				_prop("ClassicNightstand_01", bp + Vector3(-0.85, 0, -1.4), PI * 0.5)
				_prop("vintage_oil_lamp", bp + Vector3(-0.85, 0.7, -1.4), 0.0, 0.6, false)
				_prop("GothicCommode_01", Vector3(rect.end.x - 0.4, y, c.z + 1.5), -PI * 0.5)
				_prop("ornate_mirror_01", Vector3(rect.end.x - 0.05, y + 1.6, c.z + 1.5), -PI * 0.5, 1.0, false)
				_prop("vintage_suitcase", Vector3(rect.end.x - 1.2, y, rect.position.y + 1.0), 0.3)
			else:
				_bed(Vector3(rect.position.x + 2.4, y, c.z), 0.0)
			_shelves_around(r, 0.12)
		elif "estudio" in lname:
			if _prop("WoodenTable_01", c, 0.0) != null:
				_prop("book_encyclopedia_set_01", c + Vector3(-0.4, 0.55, 0), 0.2, 1.0, false)
				_prop("vintage_oil_lamp", c + Vector3(0.6, 0.55, 0.1), 0.0, 0.6, false)
				_prop("Rockingchair_01", c + Vector3(0, 0, 1.3), PI)
			else:
				box(Vector3(2.2, 0.08, 1.1), c + Vector3(0, 0.8, 0), _mat.madera, true)
			_shelves_around(r, 0.35)
		elif "billar" in lname:
			box(Vector3(2.6, 0.85, 4.6), c + Vector3(0, 0.42, 0), _mat.madera, true)
			box(Vector3(2.3, 0.04, 4.3), c + Vector3(0, 0.87, 0), _mat.tela_verde, false)
		elif t == "sotano" or "ático" in lname:
			_crates(r)
			if "ático" in lname:
				for k in 6:
					var sp := Vector3(_rng.randf_range(rect.position.x + 2, rect.end.x - 2), y, _rng.randf_range(rect.position.y + 2, rect.end.y - 2))
					box(Vector3(0.8, 1.6, 0.8), sp + Vector3(0, 0.8, 0), _mat.sabana, true)
		if t == "sala" and not ("baile" in lname or "comedor" in lname or "biblioteca" in lname or "billar" in lname) and rect.size.x > 7 and rect.size.y > 7 and not (name in SALAS_A_MANO) and int(r.level) < 0:
			var cc := c + Vector3(0, 0, 1.0)
			if _prop("Sofa_01", cc + Vector3(0, 0, 1.6), PI) != null:
				_prop("ArmChair_01", cc + Vector3(-1.9, 0, 0), PI * 0.5)
				_prop("ArmChair_01", cc + Vector3(1.9, 0, 0), -PI * 0.5)
				_prop("gothic_coffee_table", cc, 0.0, 0.6)
				_prop("chess_set", cc + Vector3(0, 0.34, 0), 0.4, 0.8, false)
				_prop("side_table_01", Vector3(rect.end.x - 0.6, y, rect.position.y + 0.6), 0.0)
				_prop("marble_bust_01", Vector3(rect.end.x - 0.6, y + 0.55, rect.position.y + 0.6), PI * 0.8, 1.0, false)
		if t in ["sala", "dormitorio", "pasillo"] and level_of(y) >= 0 and not (name in SALAS_A_MANO):
			_portraits(r)
		if t in ["sala", "dormitorio"] and rect.size.x > 6 and not ("baile" in lname) and not ("vestíbulo" in lname) and not (name in SALAS_A_MANO):
			for k in 2:
				var sp := Vector3(_rng.randf_range(rect.position.x + 2, rect.end.x - 2), y, _rng.randf_range(rect.position.y + 2, rect.end.y - 2))
				if door_near(sp, 3.6).is_empty() and portal_near(sp, 2.5).is_empty() and not _sobre_escalera(sp, 1.2) and sp.distance_to(cell_to_world("baja", 7.5, 10.2)) > 3.0:
					var cubierto := _prop(["ArmChair_01", "Sofa_01", "GothicCommode_01"][_rng.randi_range(0, 2)], sp, _rng.randf() * TAU)
					if cubierto:
						# sábana polvorienta encima del mueble
						for mi in cubierto.find_children("*", "MeshInstance3D", true, false):
							(mi as MeshInstance3D).material_override = _mat.sabana
		# aplique tenue en salas sin lámpara (nunca negro total)
		if not r.has("lamps"):
			var lp := OmniLight3D.new()
			lp.light_color = Color(1.0, 0.6, 0.32)
			lp.omni_range = clampf(maxf(rect.size.x, rect.size.y) * 0.65, 6.0, 12.0)
			lp.light_energy = 0.6 if t != "sotano" else 0.4
			lp.position = Vector3(rect.position.x + 0.5, y + 2.4, c.z)
			_house.add_child(lp)
			# (sin pieza que brille: era un cilindro luminoso a medio metro de la pared, sin nada que lo sujetara: la
			# «bombilla flotando en el aire» del usuario)

# ---------------- muebles reales (Poly Haven, CC0) ----------------
var _props := {}
var _props_info := {}
## Coloca un mueble de res://zarek/muebles/<nombre>.glb (origen en la base, frente hacia +Z).
## Distancia de dibujo de un objeto según su tamaño: una taza no se ve a 20 m, un armario sí.
func _alcance_prop(nombre: String, escala: float) -> float:
	if not _props_info.has(nombre):
		return 30.0
	var t: Array = _props_info[nombre].tam
	var lado := maxf(float(t[0]), maxf(float(t[1]), float(t[2]))) * escala
	if lado < 0.35:
		return 9.0
	if lado < 0.9:
		return 16.0
	if lado < 2.0:
		return 28.0
	return 60.0

## En la GPU del móvil (media precisión) un material casi espejo desborda el brillo especular: manchas blancas
## con puntos negros. Se sube la rugosidad mínima a 0,15 en todos los materiales.
func _rugosidad_minima() -> void:
	var vistos := {}
	for g in find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		var mats: Array = []
		if gi.material_override:
			mats.append(gi.material_override)
		var malla: Mesh = null
		if gi is MeshInstance3D:
			malla = (gi as MeshInstance3D).mesh
			for si in (gi as MeshInstance3D).get_surface_override_material_count():
				mats.append((gi as MeshInstance3D).get_surface_override_material(si))
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
			malla = (gi as MultiMeshInstance3D).multimesh.mesh
		elif gi is CPUParticles3D:
			malla = (gi as CPUParticles3D).mesh
		if malla:
			for si in malla.get_surface_count():
				mats.append(malla.surface_get_material(si))
		for mt in mats:
			if mt is StandardMaterial3D and not vistos.has(mt):
				vistos[mt] = true
				var sm := mt as StandardMaterial3D
				if sm.roughness < 0.15 and sm.roughness_texture == null:
					sm.roughness = 0.15
				if sm.clearcoat_enabled:
					sm.clearcoat_roughness = maxf(sm.clearcoat_roughness, 0.15)

## Oclusores: cada muro, suelo y techo macizo tapa lo que hay detrás, así desde fuera no se dibujan las
## habitaciones y desde una habitación no se dibuja el resto de la casa.
func _oclusores() -> void:
	var n := 0
	for c in _house.find_children("*", "CollisionShape3D", true, false):
		var cs := c as CollisionShape3D
		if not (cs.shape is BoxShape3D) or cs.disabled:
			continue
		var cuerpo := cs.get_parent()
		if not (cuerpo is StaticBody3D) or _is_dyn(cuerpo):
			continue
		var sz: Vector3 = (cs.shape as BoxShape3D).size
		var g: Vector3 = cs.global_transform.basis.get_scale()
		sz = sz * g.abs()
		var dims := [sz.x, sz.y, sz.z]
		dims.sort()
		if dims[0] > 0.7 or dims[1] < 1.6 or dims[2] < 1.6:
			continue
		var oc := OccluderInstance3D.new()
		var bo := BoxOccluder3D.new()
		bo.size = (cs.shape as BoxShape3D).size * 0.97
		oc.occluder = bo
		cs.add_child(oc)
		n += 1
	print("ZAREK oclusores: ", n)

var _puestos := {}
var duplicados_evitados := 0

var _ver_quien := OS.get_environment("VER_QUIEN") != ""
## El rincón de verdad más cercano a `p` para una telaraña: [posición, giro], o [] si no hay ninguno cerca (a 1,3 m)
## o si en ese rincón hay una puerta, un arco, una gatera o el hueco de una escalera. Pegada al techo de la sala.
var _telas_puestas: Array[Vector3] = []
func _telarana_en_esquina(p: Vector3) -> Array:
	var id := room_at(p + Vector3(0, 0.3, 0))
	if id < 0:
		id = room_at(Vector3(p.x, float(level_of(p.y + 0.3)) * 4.2 + 0.3, p.z))
	if id < 0:
		return []
	var r: Dictionary = rooms[id]
	if String(r.type) in ["tunel", "roca", "jardin", "agua", "camino", "edificio"]:
		return []
	var rc: Rect2 = r.rect
	var nivel := int(r.level)
	var mejor := Vector2.INF
	var bd := 1.3
	for q in [rc.position, Vector2(rc.end.x, rc.position.y), Vector2(rc.position.x, rc.end.y), rc.end]:
		var d := Vector2(p.x, p.z).distance_to(q)
		if d < bd:
			bd = d
			mejor = q
	if mejor == Vector2.INF or not esquina_real(mejor, nivel):
		return []
	var cen := rc.get_center()
	var hacia := Vector2(signf(cen.x - mejor.x), signf(cen.y - mejor.y))
	var techo := float(r.y) + (3.3 if nivel == 2 else WALL_H) - 0.25
	var pos := Vector3(mejor.x + hacia.x * 0.32, techo, mejor.y + hacia.y * 0.32)
	if _sobre_escalera(pos, 0.3):
		return []
	# una por rincón
	for t in _telas_puestas:
		if t.distance_to(pos) < 0.5:
			return []
	_telas_puestas.append(pos)
	return [pos, atan2(hacia.x, hacia.y)]

## ¿En este rincón de la sala se juntan dos paredes de verdad? (ni puertas, ni arcos, ni gateras cerca)
func esquina_real(q: Vector2, nivel: int) -> bool:
	for d in doors:
		if int(d.get("level", 0)) != nivel:
			continue
		var dp: Vector3 = d.pos
		if Vector2(dp.x, dp.z).distance_to(q) < float(d.get("gap", 1.2)) * 0.5 + 0.85:
			return false
	for g in gateras:
		var gp: Vector3 = g.pos
		if int(g.get("level", 0)) == nivel and Vector2(gp.x, gp.z).distance_to(q) < 1.3:
			return false
	return true

func _prop(nombre: String, p: Vector3, yaw := 0.0, escala := 1.0, choca := true, parent: Node3D = null) -> Node3D:
	_load_props_info()
	# las telarañas van en un rincón de verdad (dos paredes), pegadas al techo: las de los montajes y las de la
	# ruina caían a veces en el hueco de una puerta o de un arco, o a media altura, y flotaban (lo vio el usuario)
	if nombre == "terr_cobwebs" and parent == null and OS.get_environment("SIN_TELARANAS_ESQUINA") == "":
		var aj := _telarana_en_esquina(p)
		if aj.is_empty():
			return null
		p = aj[0]
		yaw = aj[1]
	var path := "res://zarek/muebles/%s.glb" % nombre
	if not ResourceLoader.exists(path):
		path = "res://zarek/objetos/%s.glb" % nombre
	if not _props.has(nombre):
		_props[nombre] = load(path) if ResourceLoader.exists(path) else null
	var ps: PackedScene = _props[nombre]
	if ps == null:
		return null
	# el mismo mueble dos veces en el mismo sitio (lo ponían dos sistemas distintos) parpadea: se pone una vez
	if parent == null:
		var ya: Array = _puestos.get(nombre, [])
		for q in ya:
			var qv: Vector3 = q
			if absf(qv.y - p.y) < 0.3 and Vector2(qv.x - p.x, qv.z - p.z).length() < 0.3:
				duplicados_evitados += 1
				return null
		ya.append(p)
		_puestos[nombre] = ya
	# nada que choque puede quedar sobre una escalera o su rellano (bloquearía el paso)
	if choca and _huella_en_escalera(p, _prop_size(nombre) * escala, yaw):
		return null
	# botellas: de vidrio de verdad, con física y rompibles (una fila de botellas da varias sueltas)
	if parent == null and BOTELLAS.has(nombre):
		var cuantas: int = BOTELLAS[nombre]
		var primera: Node3D = null
		for k in cuantas:
			var b := ZarekBotella.azar(_rng)
			var off := Vector3((k - (cuantas - 1) * 0.5) * 0.105, 0, 0).rotated(Vector3.UP, yaw)
			b.position = p + off + Vector3(0, 0.002, 0)
			b.rotation.y = _rng.randf() * TAU
			_house.add_child(b)
			b.sleeping = true
			if primera == null:
				primera = b
		return primera
	var n: Node3D = ps.instantiate()
	# VER_QUIEN=1: cada modelo guarda quién lo puso (archivo y línea), para las pruebas que buscan qué estorba
	if _ver_quien:
		var pila := get_stack()
		var q := ""
		for k in range(1, mini(pila.size(), 4)):
			q += "%s:%d " % [String(pila[k].source).get_file(), int(pila[k].line)]
		n.set_meta("quien", q)
	if GIRO.has(nombre):
		var w := Node3D.new()
		n.rotation.y = GIRO[nombre]
		w.add_child(n)
		n = w
	n.position = p
	n.rotation.y = yaw
	n.scale = Vector3.ONE * escala
	if TINTE_MUEBLE.has(nombre):
		_tenir(n, TINTE_MUEBLE[nombre])
	# objetos sueltos con física: se empujan, se vuelcan y suenan
	var masa := _masa_fisica(nombre) if parent == null else 0.0
	if masa > 0.0 and _props_info.has(nombre):
		var rb := ZarekObjetoFisico.new()
		rb.mass = maxf(0.1, masa * escala)
		for clave in ["vase", "porcelain", "teapot", "tea_set", "cup", "plate", "jar", "perfume", "jug", "bowl", "ceramic", "goblet", "wine_glass", "clock"]:
			if nombre.contains(clave) and not nombre.contains("brass") and not nombre.contains("metal") and not nombre.contains("wooden"):
				rb.rompible = true
		if _es_metal(nombre):
			rb.sonido = "impacto_metal" if ZarekSonido.hay("impacto_metal") else "tintineo"
		elif rb.rompible:
			rb.sonido = "impacto_ceramica" if ZarekSonido.hay("impacto_ceramica") else "tintineo"
		elif nombre.contains("book") or nombre.contains("bible") or nombre.contains("paper") or nombre.contains("letter") or nombre.contains("scroll") or nombre.contains("map"):
			rb.sonido = "impacto_libro" if ZarekSonido.hay("impacto_libro") else "golpe_madera"
		elif nombre.contains("teddy") or nombre.contains("pillow") or nombre.contains("shawl") or nombre.contains("sack") or nombre.contains("dress") or nombre.contains("hat") or nombre.contains("towel") or nombre.contains("glove"):
			rb.sonido = "impacto_tela" if ZarekSonido.hay("impacto_tela") else "golpe_madera"
		rb.position = p
		rb.rotation.y = yaw
		n.position = Vector3.ZERO
		n.rotation = Vector3.ZERO
		rb.add_child(n)
		var tt: Array = _props_info[nombre].tam
		var rcs := CollisionShape3D.new()
		var rbs := BoxShape3D.new()
		rbs.size = Vector3(maxf(float(tt[0]), 0.04), maxf(float(tt[1]), 0.03), maxf(float(tt[2]), 0.04)) * escala
		rcs.shape = rbs
		rcs.position.y = rbs.size.y * 0.5
		# la caja, donde está de verdad la malla (algunos modelos no tienen el origen en su base: las mecedoras
		# quedaban flotando 8 cm sobre su caja)
		var loc := _caja_local(n)
		if loc.size.length() > 0.02:
			rbs.size = Vector3(maxf(loc.size.x, 0.04), maxf(loc.size.y, 0.03), maxf(loc.size.z, 0.04)) * escala
			rcs.position = loc.get_center() * escala   # (el modelo va sin giro dentro del cuerpo: el giro lo lleva el cuerpo)
			# y la malla apoyada en p (no su origen): empieza dormido y no cae hasta que lo tocan
			if absf(loc.position.y) > 0.005:
				rb.position.y -= loc.position.y * escala
		rb.add_child(rcs)
		if lvl_y(level_of(p.y + 0.3)) + 0.3 > p.y:
			var so := _sombra(Vector2(float(tt[0]), float(tt[2])) * 1.35 * escala)
			rb.add_child(so)
			if loc.size.length() > 0.02:
				(so as Node3D).position.y += loc.position.y * escala   # (en el suelo, bajo la malla)
		_house.add_child(rb)
		rb.sleeping = true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if rb.mass > 2.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(mi as MeshInstance3D).visibility_range_end = _alcance_prop(nombre, escala)
			(mi as MeshInstance3D).visibility_range_end_margin = 2.0
		return rb
	(parent if parent else _house).add_child(n)
	var alcance := _alcance_prop(nombre, escala)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if alcance > 20.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(mi as MeshInstance3D).visibility_range_end = alcance
		(mi as MeshInstance3D).visibility_range_end_margin = 2.0
	if choca and _props_info.has(nombre) and lvl_y(level_of(p.y + 0.3)) + 0.3 > p.y:
		var tt: Array = _props_info[nombre].tam
		n.add_child(_sombra(Vector2(float(tt[0]), float(tt[2])) * 1.35))
	if choca and _props_info.has(nombre):
		var t: Array = _props_info[nombre].tam
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(float(t[0]), float(t[1]), float(t[2])) * escala
		cs.shape = bs
		cs.position.y = float(t[1]) * escala * 0.5
		sb.add_child(cs)
		n.add_child(sb)
	return n

## Objeto real (modelo de Objaverse, s_*) apoyado en el suelo del padre: se gira con «rot», se baja/sube para que la
## base quede en y=0 y se centra. Devuelve null si el modelo no está (entonces se usa la pieza hecha por código).
# muebles de madera clara que desentonan en la casa: se oscurecen como madera vieja barnizada
const TINTE_MUEBLE := {"side_table_01": Color(0.42, 0.3, 0.22), "side_table_tall_01": Color(0.42, 0.3, 0.22),
	"small_wooden_table_01": Color(0.5, 0.36, 0.26), "wooden_display_shelves_01": Color(0.38, 0.27, 0.2), "WoodenTable_02": Color(0.5, 0.38, 0.3), "WoodenTable_03": Color(0.5, 0.38, 0.3)}
func objeto_real(nombre: String, parent: Node3D, rot := Vector3.ZERO, yaw := 0.0, desp := Vector3.ZERO) -> Node3D:
	var w := Node3D.new()
	parent.add_child(w)
	var n := _prop(nombre, Vector3.ZERO, 0.0, 1.0, false, w)
	if n == null:
		w.queue_free()
		return null
	n.rotation = rot
	var caja := AABB()
	var primera := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		var t := Transform3D.IDENTITY
		var x: Node = m3
		while x != null and x != w:
			t = (x as Node3D).transform * t
			x = x.get_parent()
		var b := t * m3.get_aabb()
		caja = b if primera else caja.merge(b)
		primera = false
		m3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not primera:
		n.position -= Vector3(caja.get_center().x, caja.position.y, caja.get_center().z)
	w.rotation.y = yaw
	w.position = desp
	w.set_meta("dyn", true)
	return w

func _load_props_info() -> void:
	if not _props_info.is_empty():
		return
	for f in ["res://zarek/muebles/muebles.json", "res://zarek/objetos/objetos.json"]:
		if FileAccess.file_exists(f):
			var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(f))
			_props_info.merge(d)

var _stairs_cache: Array[Rect2] = []
func _sobre_escalera(p: Vector3, radio := 0.5) -> bool:
	if _stairs_cache.is_empty():
		_stairs_cache = stair_rects()
	for sr in _stairs_cache:
		if sr.grow(radio).has_point(Vector2(p.x, p.z)):
			return true
	return false

## ¿La huella rectangular del mueble (girado) pisa una escalera o su rellano?
func _huella_en_escalera(p: Vector3, t: Vector3, yaw: float) -> bool:
	if _stairs_cache.is_empty():
		_stairs_cache = stair_rects()
	var c := absf(cos(yaw))
	var sn := absf(sin(yaw))
	var ex := t.x * c + t.z * sn
	var ez := t.x * sn + t.z * c
	var h := Rect2(p.x - ex * 0.5, p.z - ez * 0.5, ex, ez)
	for sr in _stairs_cache:
		if sr.intersects(h):
			return true
	return false

func _prop_size(nombre: String) -> Vector3:
	_load_props_info()
	if not _props_info.has(nombre):
		return Vector3.ONE
	var t: Array = _props_info[nombre].tam
	return Vector3(float(t[0]), float(t[1]), float(t[2]))

func _chair_real(p: Vector3, yaw: float, tipo := "") -> void:
	var opciones := ["dining_chair_02", "ArmChair_01", "Rockingchair_01"]
	if tipo == "":
		tipo = opciones[_rng.randi_range(0, opciones.size() - 1)]
	if _prop(tipo, p, yaw) == null:
		_chair(p, yaw)

func _chair(p: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = yaw
	_house.add_child(n)
	box(Vector3(0.5, 0.07, 0.5), Vector3(0, 0.48, 0), _mat.tela_roja, false, n)
	box(Vector3(0.5, 0.7, 0.06), Vector3(0, 0.85, 0.22), _mat.madera, false, n)
	for lx in [-0.2, 0.2]:
		for lz in [-0.2, 0.2]:
			box(Vector3(0.05, 0.46, 0.05), Vector3(lx, 0.23, lz), _mat.madera, false, n)

func _bed(p: Vector3, yaw: float) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = yaw
	_house.add_child(n)
	box(Vector3(2.2, 0.55, 2.0), Vector3(0, 0.3, 0), _mat.madera, true, n)
	box(Vector3(2.1, 0.2, 1.9), Vector3(0, 0.65, 0), _mat.sabana, false, n)
	box(Vector3(0.12, 1.8, 2.0), Vector3(-1.1, 0.9, 0), _mat.madera, false, n)
	for cz in [-0.95, 0.95]:
		cyl(0.05, 0.05, 2.4, Vector3(1.05, 1.2, cz), _mat.madera, n, 6)
		cyl(0.05, 0.05, 2.4, Vector3(-1.05, 1.2, cz), _mat.madera, n, 6)
	box(Vector3(2.2, 0.06, 2.0), Vector3(0, 2.4, 0), _mat.tela_roja, false, n)

func _shelves_around(r: Dictionary, density: float) -> void:
	var rect: Rect2 = r.rect
	var y: float = r.y
	for side in 4:
		var along := rect.size.x if side < 2 else rect.size.y
		var k := 1.5
		while k < along - 1.5:
			if _rng.randf() < density:
				var p: Vector3
				var yaw := 0.0
				match side:
					0:
						p = Vector3(rect.position.x + k, y, rect.position.y + 0.4)
						yaw = 0.0
					1:
						p = Vector3(rect.position.x + k, y, rect.end.y - 0.4)
						yaw = PI
					2:
						p = Vector3(rect.position.x + 0.4, y, rect.position.y + k)
						yaw = -PI * 0.5
					_:
						p = Vector3(rect.end.x - 0.4, y, rect.position.y + k)
						yaw = PI * 0.5
				if door_near(p, 2.2).is_empty() and wardrobe_near(p, 2.0).is_empty() and portal_near(p, 2.2).is_empty() and lamp_near(p, 0.1).is_empty():
					_bookshelf(p, yaw)
			k += 1.8

func _bookshelf(p: Vector3, yaw: float) -> void:
	if _prop("wooden_bookshelf_worn", p - Vector3(0, 0, 0), yaw) != null:
		return
	var n := Node3D.new()
	n.position = p
	n.rotation.y = yaw
	_house.add_child(n)
	box(Vector3(1.6, 2.6, 0.45), Vector3(0, 1.3, 0), _mat.madera, true, n)
	var colors := [Color(0.4, 0.1, 0.08), Color(0.12, 0.2, 0.12), Color(0.15, 0.12, 0.3), Color(0.45, 0.32, 0.15), Color(0.2, 0.1, 0.06)]
	for sy in 5:
		var x := -0.7
		while x < 0.66:
			var bw := _rng.randf_range(0.08, 0.16)
			var bh := _rng.randf_range(0.26, 0.4)
			var col: Color = colors[_rng.randi_range(0, colors.size() - 1)]
			box(Vector3(bw, bh, 0.3), Vector3(x + bw * 0.5, 0.25 + sy * 0.5 + bh * 0.5, 0.12), _book_mat(col), false, n, false)
			x += bw + 0.01

var _books := {}
func _book_mat(c: Color) -> Material:
	var k := c.to_html()
	if not _books.has(k):
		_books[k] = _plain(c, 0.85)
	return _books[k]

func _portraits(r: Dictionary) -> void:
	var rect: Rect2 = r.rect
	var y: float = r.y
	var face := _plain(Color(0.16, 0.12, 0.1), 0.9)
	for k in 3:
		var side := _rng.randi_range(0, 3)
		var t := _rng.randf_range(0.2, 0.8)
		var p: Vector3
		var size := Vector3(1.0, 1.3, 0.06)
		match side:
			0: p = Vector3(rect.position.x + rect.size.x * t, y + 2.3, rect.position.y + 0.27)
			1: p = Vector3(rect.position.x + rect.size.x * t, y + 2.3, rect.end.y - 0.27)
			2:
				p = Vector3(rect.position.x + 0.27, y + 2.3, rect.position.y + rect.size.y * t)
				size = Vector3(0.06, 1.3, 1.0)
			_:
				p = Vector3(rect.end.x - 0.27, y + 2.3, rect.position.y + rect.size.y * t)
				size = Vector3(0.06, 1.3, 1.0)
		if not door_near(p - Vector3(0, 2.3, 0), 1.9).is_empty() or ventana_cerca(p - Vector3(0, 2.3, 0), 1.3):
			continue
		var yaw: float = [0.0, PI, PI * 0.5, -PI * 0.5][side]
		var marcos := ["fancy_picture_frame_01", "fancy_picture_frame_02", "fancy_picture_frame_01", "ornate_mirror_01"]
		var mk: String = marcos[_rng.randi_range(0, marcos.size() - 1)]
		var off := Vector3.ZERO
		if _prop(mk, p - Vector3(0, 0.5, 0) + off, yaw, 1.6 if mk != "ornate_mirror_01" else 1.3, false) == null:
			box(size, p, _mat.oro, false, null, false)
			var inner := size * (Vector3(0.82, 0.85, 1.4) if size.x > 0.5 else Vector3(1.4, 0.85, 0.82))
			box(inner, p, face, false, null, false)

var _tex_mancha: Array[Texture2D] = []
## Manchas de humedad con cerco, moho y suciedad: texturas propias que se multiplican sobre paredes, techo y suelo.
func _mancha_tex(tipo: int) -> Texture2D:
	if _tex_mancha.is_empty():
		for k in 3:
			var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
			var nz := FastNoiseLite.new()
			nz.seed = 70 + k
			nz.frequency = 0.035
			nz.fractal_octaves = 5
			var fino := FastNoiseLite.new()
			fino.seed = 90 + k
			fino.frequency = 0.15
			var tinte: Color = [Color(0.62, 0.52, 0.36), Color(0.42, 0.46, 0.36), Color(0.5, 0.45, 0.4)][k]
			for y in 128:
				for x in 128:
					var d := Vector2(x - 64, (y - 64) * (1.4 if k == 0 else 1.0)).length() / 64.0
					var forma := nz.get_noise_2d(x, y) * 0.55 + 0.62 - d
					var m := clampf(forma * 4.0, 0.0, 1.0)
					var cerco := clampf(1.0 - absf(forma) * 18.0, 0.0, 1.0) * 0.6 if k == 0 else 0.0
					var v := m * (0.55 + fino.get_noise_2d(x, y) * 0.35) + cerco
					img.set_pixel(x, y, Color(1, 1, 1).lerp(tinte, clampf(v, 0.0, 1.0)))
			img.generate_mipmaps()
			_tex_mancha.append(ImageTexture.create_from_image(img))
	return _tex_mancha[tipo]

var _mat_suciedad: Dictionary = {}
func _mancha(pos: Vector3, normal: Vector3, tam: Vector2, tipo: int) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = tam
	mi.mesh = qm
	if not _mat_suciedad.has(tipo):
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_MUL
		mat.albedo_texture = _mancha_tex(tipo)
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat_suciedad[tipo] = mat
	mi.material_override = _mat_suciedad[tipo]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_house.add_child(mi)
	mi.position = pos + normal * 0.012
	if absf(normal.y) > 0.9:
		mi.rotation = Vector3(-PI * 0.5 * signf(normal.y), _rng.randf() * TAU, 0)
	else:
		mi.look_at_from_position(mi.position, mi.position - normal, Vector3.UP)
		mi.rotate_object_local(Vector3.FORWARD, _rng.randf_range(-0.3, 0.3))

## Humedad que baja del techo por las paredes, moho en las esquinas y suciedad en el suelo.
func _manchas(r: Dictionary) -> void:
	var rect: Rect2 = r.rect
	var y := float(r.y)
	var alto := WALL_H if level_of(y + 0.3) < 2 else 3.3
	var caras := [[Vector3(rect.position.x + 0.14, 0, 0), Vector3(1, 0, 0), true], [Vector3(rect.end.x - 0.14, 0, 0), Vector3(-1, 0, 0), true],
		[Vector3(0, 0, rect.position.y + 0.14), Vector3(0, 0, 1), false], [Vector3(0, 0, rect.end.y - 0.14), Vector3(0, 0, -1), false]]
	var n := clampi(int(rect.size.x * rect.size.y / 18.0), 2, 9)
	for k in n:
		var c: Array = caras[_rng.randi_range(0, 3)]
		var base: Vector3 = c[0]
		var t := _rng.randf()
		var p := Vector3(base.x if c[2] else lerpf(rect.position.x + 0.8, rect.end.x - 0.8, t), 0, base.z if not c[2] else lerpf(rect.position.y + 0.8, rect.end.y - 0.8, t))
		var arriba := _rng.randf() < 0.65
		var h := _rng.randf_range(0.7, 1.6)
		p.y = y + (alto - h * 0.5 - 0.15 if arriba else h * 0.5 + 0.05)
		if not door_near(Vector3(p.x, y, p.z), 1.2).is_empty() or ventana_cerca(Vector3(p.x, y, p.z), 1.1):
			continue
		_mancha(p, c[1], Vector2(_rng.randf_range(0.8, 2.0), h), 0 if arriba else 1)
	# techo y suelo
	for k in clampi(n / 2, 1, 4):
		var p := Vector3(_rng.randf_range(rect.position.x + 1, rect.end.x - 1), y + alto - 0.125, _rng.randf_range(rect.position.y + 1, rect.end.y - 1))
		var sz := _rng.randf_range(0.9, 2.4)
		_mancha(p, Vector3.DOWN, Vector2(sz, sz * _rng.randf_range(0.6, 1.0)), 0)
	for k in clampi(n / 2, 1, 4):
		var p := Vector3(_rng.randf_range(rect.position.x + 0.6, rect.end.x - 0.6), y + 0.004, _rng.randf_range(rect.position.y + 0.6, rect.end.y - 0.6))
		var sz := _rng.randf_range(0.8, 2.0)
		_mancha(p, Vector3.UP, Vector2(sz, sz), 2)

## Alfombra persa (plano con textura) de sx × sz metros.
func _alfombra_mat(nombre: String) -> bool:
	if _mat.has("alf_" + nombre):
		return true
	var ruta := "res://zarek/texturas/alfombras/%s.jpg" % nombre
	if not ResourceLoader.exists(ruta):
		return false
	var m: StandardMaterial3D = _mat.persa.duplicate()
	m.albedo_texture = load(ruta)
	m.albedo_color = Color(0.92, 0.9, 0.88)
	m.uv1_scale = Vector3(3, 2, 1)
	m.uv1_offset = Vector3.ZERO
	m.uv1_triplanar = false
	_mat["alf_" + nombre] = m
	return true

func _alfombra(c: Vector3, sx: float, sz: float, yaw: float) -> void:
	var ex := sz if absf(sin(yaw)) > 0.7 else sx
	var ez := sx if absf(sin(yaw)) > 0.7 else sz
	var huella := Rect2(c.x - ex * 0.5, c.z - ez * 0.5, ex, ez)
	for h in _hole.get(level_of(c.y + 0.3), []):
		if (h as Rect2).grow(0.3).intersects(huella):
			# se recorta la alfombra al lado más grande que queda libre del hueco
			var hr: Rect2 = h
			var trozos := [Rect2(huella.position, Vector2(hr.position.x - 0.3 - huella.position.x, huella.size.y)),
				Rect2(Vector2(hr.end.x + 0.3, huella.position.y), Vector2(huella.end.x - hr.end.x - 0.3, huella.size.y)),
				Rect2(huella.position, Vector2(huella.size.x, hr.position.y - 0.3 - huella.position.y)),
				Rect2(Vector2(huella.position.x, hr.end.y + 0.3), Vector2(huella.size.x, huella.end.y - hr.end.y - 0.3))]
			var mejor := Rect2()
			for tr in trozos:
				if tr.size.x > 1.0 and tr.size.y > 1.0 and tr.get_area() > mejor.get_area():
					mejor = tr
			if mejor.get_area() < 2.0:
				return
			_alfombra(Vector3(mejor.get_center().x, c.y, mejor.get_center().y), mejor.size.x, mejor.size.y, 0.0)
			return
	var mi := MeshInstance3D.new()
	mi.material_override = _mat.persa
	var sala := room_at(c + Vector3(0, 0.3, 0))
	var aspecto := 1.0
	if sala >= 0:
		var var_a := String(ZarekHistoria.ALFOMBRA.get(String(rooms[sala].name), ["azul", "oro", "", "verde"][sala % 4]))
		# alfombras reales escaneadas (Objaverse, CC-BY): azul = persa azul marino, oro = medallón beige,
		# "" = persa descolorida y gastada; verde = la persa de siempre teñida
		var real := {"azul": "cuatro_c", "oro": "nana", "": "gastada", "verde": "nana", "rojo": "cuatro_d", "granate": "cuatro_b"}
		if real.has(var_a) and _alfombra_mat(real[var_a]):
			mi.material_override = _mat["alf_" + String(real[var_a])]
			var tx: Texture2D = (mi.material_override as StandardMaterial3D).albedo_texture
			aspecto = float(tx.get_width()) / float(tx.get_height())
		elif _mat.has("persa_" + var_a):
			mi.material_override = _mat["persa_" + var_a]
	# el lado largo de la foto va con el lado largo de la alfombra; un poco de grosor y bordes
	var girar := (sx > sz) != (aspecto > 1.0) and absf(aspecto - 1.0) > 0.15
	var bm := BoxMesh.new()
	bm.size = Vector3(sz, 0.012, sx) if girar else Vector3(sx, 0.012, sz)
	mi.mesh = bm
	if girar:
		yaw += PI * 0.5
	mi.position = c + Vector3(0, 0.012, 0)
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_house.add_child(mi)

## Techo artesonado: vigas de madera oscura en retícula y rosetón de yeso sobre la araña.
func _artesonado(r: Dictionary) -> void:
	var rect: Rect2 = r.rect
	var top: float = float(r.y) + WALL_H - 0.11
	var nx := int(round(rect.size.x / 2.4))
	var nz := int(round(rect.size.y / 2.4))
	# vigas molduradas (modelo del kit, estirado a lo largo): las maestras de 20 cm y las de través de 16 cm
	var mad := {"madera": _mat.madera}
	for i in range(1, nx):
		kit("viga_artesonado", Vector3(rect.position.x + rect.size.x * i / nx, top, rect.position.y + 0.15), Vector3.BACK, Vector3.UP, Vector3.LEFT, Vector3(rect.size.y - 0.3, 1, 1), mad)
	for j in range(1, nz):
		kit("viga_artesonado", Vector3(rect.position.x + 0.15, top, rect.position.y + rect.size.y * j / nz), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(rect.size.x - 0.3, 0.8, 0.8), mad)

## Polvo en suspensión que se ve al cruzar la luz.
func _polvo(r: Dictionary, cuanto := 220) -> void:
	var rect: Rect2 = r.rect
	var ps := CPUParticles3D.new()
	ps.amount = cuanto
	ps.lifetime = 14.0
	ps.preprocess = 14.0
	ps.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	ps.emission_box_extents = Vector3(rect.size.x * 0.5 - 0.3, 1.5, rect.size.y * 0.5 - 0.3)
	ps.gravity = Vector3(0, -0.004, 0)
	ps.direction = Vector3(1, 0.2, 0.3)
	ps.spread = 180.0
	ps.initial_velocity_min = 0.01
	ps.initial_velocity_max = 0.05
	var qm := QuadMesh.new()
	qm.size = Vector2(0.009, 0.009)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.albedo_color = Color(1.0, 0.95, 0.85, 0.3)
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.roughness = 1.0
	qm.material = pmat
	ps.mesh = qm
	ps.position = Vector3(rect.get_center().x, float(r.y) + 1.7, rect.get_center().y)
	ps.set_meta("dyn", true)
	_house.add_child(ps)

var _sombra_mat: StandardMaterial3D
## Mancha de sombra suave en el suelo (oclusión de contacto barata, sirve en móvil).
func _sombra(tam: Vector2) -> MeshInstance3D:
	if _sombra_mat == null:
		_sombra_mat = StandardMaterial3D.new()
		_sombra_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_sombra_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_sombra_mat.albedo_color = Color(0, 0, 0, 0.72)
		var tex := GradientTexture2D.new()
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.45, Color(1, 1, 1, 0.75))
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5); tex.fill_to = Vector2(0.5, 0.0)
		_sombra_mat.albedo_texture = tex
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = tam
	mi.mesh = pm
	mi.material_override = _sombra_mat
	mi.position.y = 0.018
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 14.0
	mi.set_meta("dyn", true)
	return mi

## Oscurece las uniones pared-suelo y pared-techo (las esquinas reciben menos luz en la vida real).
func _oclusion(r: Dictionary) -> void:
	var rect: Rect2 = r.rect
	var y := float(r.y)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0, 0); tex.fill_to = Vector2(0, 1)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0, 0, 0, 0.55)
	mat.albedo_texture = tex
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lados := [[Vector2(rect.position.x, rect.get_center().y), rect.size.y, -PI * 0.5], [Vector2(rect.end.x, rect.get_center().y), rect.size.y, PI * 0.5],
		[Vector2(rect.get_center().x, rect.position.y), rect.size.x, 0.0], [Vector2(rect.get_center().x, rect.end.y), rect.size.x, PI]]
	for l in lados:
		for alto in [[0.02, 0.7, false], [WALL_H - 0.13, 0.9, true]]:
			var mi := MeshInstance3D.new()
			var pm := PlaneMesh.new()
			pm.size = Vector2(float(l[1]), float(alto[1]))
			pm.flip_faces = alto[2]
			mi.mesh = pm
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var c: Vector2 = l[0]
			var dir := Vector2(0, 1).rotated(-float(l[2]))
			var pos := c + dir * (0.15 + float(alto[1]) * 0.5)
			mi.position = Vector3(pos.x, y + float(alto[0]), pos.y)
			mi.rotation.y = float(l[2])
			_house.add_child(mi)

## Haz de luz de luna que entra por una ventana (solo en las salas de muestra: cada luz cuesta en móvil).
func _luz_luna(p: Vector3, dentro: Vector3) -> void:
	var sl := SpotLight3D.new()
	sl.light_color = Color(0.55, 0.66, 1.0)
	sl.light_energy = 3.0
	sl.spot_range = 10.0
	sl.spot_angle = 24.0
	sl.spot_attenuation = 0.6
	sl.shadow_enabled = true
	_house.add_child(sl)
	sl.look_at_from_position(p - dentro * 1.4 + Vector3(0, 2.75, 0), p + dentro * 2.6, Vector3.UP)

func _tenir(n: Node3D, tinte: Color) -> void:
	if n == null:
		return
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var mm: Mesh = (mi as MeshInstance3D).mesh
		for si in mm.get_surface_count():
			var mat := mm.surface_get_material(si)
			if mat is BaseMaterial3D:
				var d: BaseMaterial3D = mat.duplicate()
				d.albedo_color = d.albedo_color * tinte
				(mi as MeshInstance3D).set_surface_override_material(si, d)

func _crates(r: Dictionary) -> void:
	var rect: Rect2 = r.rect
	var y: float = r.y
	for k in int(rect.size.x * rect.size.y / 45.0):
		var p := Vector3(_rng.randf_range(rect.position.x + 1, rect.end.x - 1), y, _rng.randf_range(rect.position.y + 1, rect.end.y - 1))
		if not door_near(p, 2.5).is_empty() or not portal_near(p, 2.5).is_empty():
			continue
		var en_escalera := false
		for sr in stair_rects():
			if sr.has_point(Vector2(p.x, p.z)):
				en_escalera = true
		if en_escalera:
			continue
		var cosas := ["terr_old_and_dusty_multi_crate_st", "vintage_suitcase", "treasure_chest", "terr_old_and_dusty_multi_crate_st"]
		if "cava" in String(r.name).to_lower():
			cosas = ["terr_old_and_dusty_multi_crate_st"]
		if _prop(cosas[_rng.randi_range(0, cosas.size() - 1)], p, _rng.randf() * TAU) == null:
			var s := _rng.randf_range(0.5, 1.0)
			var b := box(Vector3(s, s, s), p + Vector3(0, s * 0.5, 0), _mat.madera, true)
			b.rotation.y = _rng.randf() * TAU

func _tunnel_props(r: Dictionary) -> void:
	var rect: Rect2 = r.rect
	var y: float = r.y
	var vertical := rect.size.y > rect.size.x
	var n := maxi(1, int(maxf(rect.size.x, rect.size.y) / 6.0))
	for k in n:
		var t := (k + 0.5) / n
		var p := Vector3(rect.position.x + rect.size.x * (0.5 if vertical else t), y, rect.position.y + rect.size.y * (t if vertical else 0.5))
		if vertical:
			box(Vector3(rect.size.x, 0.3, 0.3), p + Vector3(0, 3.7, 0), _mat.madera, false)
		else:
			box(Vector3(0.3, 0.3, rect.size.y), p + Vector3(0, 3.7, 0), _mat.madera, false)
		if k % 2 == 0:
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.55, 0.25)
			l.light_energy = 0.45
			l.omni_range = 7.0
			l.position = p + Vector3(0, 2.5, 0)
			l.set_meta("e", 0.45)
			_house.add_child(l)
			fires.append(l)

# ---------------- unir la geometría estática (menos llamadas de dibujo) ----------------
func _dentro_de_modelo(n: Node) -> bool:
	var q := n.get_parent()
	while q and q != self and q != _house:
		if (q as Node).scene_file_path != "":
			return true
		q = q.get_parent()
	return false

func _is_dyn(n: Node) -> bool:
	var q := n
	while q and q != self:
		if q.has_meta("dyn"):
			return true
		q = q.get_parent()
	return false

## Materiales iguales creados por separado (p. ej. uno por ventana) se cuentan como uno solo, para que la
## fusión junte sus piezas en una sola llamada de dibujo.
var _canon: Dictionary = {}
func _canon_mat(mat: Material) -> Material:
	if not (mat is StandardMaterial3D):
		return mat
	var m := mat as StandardMaterial3D
	var firma := [m.albedo_color, m.albedo_texture, m.normal_enabled, m.normal_texture, m.normal_scale, m.roughness, m.roughness_texture, m.metallic,
		m.transparency, m.shading_mode, m.blend_mode, m.cull_mode, m.uv1_scale, m.uv1_offset, m.uv1_triplanar, m.uv1_world_triplanar,
		m.emission_enabled, m.emission, m.emission_energy_multiplier, m.vertex_color_use_as_albedo, m.alpha_scissor_threshold,
		m.texture_filter, m.render_priority, m.no_depth_test, m.disable_receive_shadows, m.depth_draw_mode, m.ao_enabled, m.ao_texture,
		m.heightmap_enabled, m.rim_enabled, m.clearcoat_enabled, m.backlight_enabled, m.specular_mode, m.diffuse_mode, m.billboard_mode]
	var h := str(firma).hash()
	if not _canon.has(h):
		_canon[h] = mat
	return _canon[h]

## Modelos pequeños y repetidos que se pueden fusionar por material como las piezas hechas por código
## (telarañas, perchas, libros…): cientos de llamadas de dibujo menos.
## (solo los que no hace falta asentar después de la física: los de encima de mesas y estantes se quedan sueltos)
const FUSIONABLES := ["terr_cobwebs", "ropa_wood_clothes_hanger"]
func _merge_static() -> void:
	if OS.get_environment("SIN_FUSION") != "":
		return
	var groups := {}
	var nodes: Array = []
	# se fusionan todas las piezas hechas por código que no se mueven (muros, molduras, marcos, contraventanas,
	# tablas, telarañas...): por material, planta y celda de 24 m. Los modelos importados no (tienen LOD propio).
	for mi in find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var fusionable := m.owner != null and (m.owner as Node).scene_file_path.get_file().get_basename() in FUSIONABLES
		if _is_dyn(m) or m.mesh == null or (m.owner != null and not fusionable) or (m.visibility_range_end > 0.0 and not fusionable):
			continue
		# lo hecho por código encima de un modelo (la tela de un espejo, las grietas): se queda con él. Fusionado,
		# si después la limpieza quitaba el mueble, la tela seguía colgando en el aire (lo vio el usuario)
		if not fusionable and _dentro_de_modelo(m):
			continue
		if m.has_meta("calco_alto"):
			m.visibility_range_end = 18.0
			continue
		if m.has_meta("calco_pared"):
			# las manchas de pared no se fusionan: al terminar de cargar se comprueba que tengan pared detrás
			# (quitar_calcos_al_aire) y se quitan las que caen sobre un hueco; se dejan de dibujar de lejos
			m.visibility_range_end = 22.0
			continue
		if not (m.mesh is PrimitiveMesh or m.mesh is ArrayMesh) or (m.mesh is ArrayMesh and (m.mesh as ArrayMesh).get_blend_shape_count() > 0) or m.skeleton != NodePath("") and m.get_node_or_null(m.skeleton) is Skeleton3D:
			continue
		var movil := false
		var q: Node = m.get_parent()
		while q and q != self:
			if q is RigidBody3D or q is AnimatableBody3D or q is CharacterBody3D or q is VehicleBody3D or q.get_script() != null:
				movil = true
				break
			q = q.get_parent()
		if movil:
			continue
		var gp := m.global_position
		var sup: Array = []
		for si in m.mesh.get_surface_count():
			var mat: Material = m.material_override if m.material_override else m.get_active_material(si)
			if mat == null or (m.mesh is ArrayMesh and (m.mesh as ArrayMesh).surface_get_primitive_type(si) != Mesh.PRIMITIVE_TRIANGLES):
				sup.clear()
				break
			sup.append([si, mat])
		if sup.is_empty():
			continue
		for par in sup:
			var mat: Material = _canon_mat(par[1])
			# celdas más pequeñas dentro de la casa y una por planta: cada malla fusionada recibe solo las luces
			# cercanas (el renderizador móvil admite 8 por objeto)
			var dentro_casa := house_rect.grow(2.0).has_point(Vector2(gp.x, gp.z))
			var tam := 28.0 if dentro_casa else 40.0
			# lo de bajo tierra (sótano y túneles, aunque salgan de la casa) también va por plantas
			dentro_casa = dentro_casa or gp.y < -1.0
			var planta := planta_de(gp.y)
			var key := "%d|%d|%d|%d" % [mat.get_instance_id(), int(floor(gp.x / tam)) * 4 + planta + 1, int(floor(gp.z / tam)), m.cast_shadow]
			# (prueba: por sala; resultó peor que por celdas, se deja apagado)
			if OS.get_environment("FUSION_SALA") != "":
				var sala := room_at(gp + Vector3(0, 0.3, 0)) if (m.mesh.get_aabb().size * m.global_transform.basis.get_scale().abs()).length() < 6.0 else -1
				if sala >= 0:
					key = "%d|s%d|%d" % [mat.get_instance_id(), sala, m.cast_shadow]
			if fusionable:
				key += "|f"
			if not groups.has(key):
				groups[key] = {"mat": mat, "items": [], "shadow": m.cast_shadow, "capa": 2 if fusionable else 1,
					"plantas": dentro_casa and OS.get_environment("SIN_CAPAS_PLANTA") == "", "bits": 0}
			groups[key].items.append([m, par[0]])
			if groups[key].plantas:
				var ab := m.global_transform * m.mesh.get_aabb()
				groups[key].bits = int(groups[key].bits) | capas_altura(ab.position.y, ab.end.y, fusionable)
		nodes.append(m)
	if OS.get_environment("DEBUG_FUSION") != "":
		var pm := {}
		for key in groups:
			var mt: Material = groups[key].mat
			var nm := "%s" % [mt.resource_name if mt.resource_name != "" else (str(mt.albedo_color) if mt is StandardMaterial3D else mt.get_class())]
			pm[nm] = pm.get(nm, 0) + 1
		var kk := pm.keys()
		kk.sort_custom(func(a, b): return pm[a] > pm[b])
		print("FUSION grupos=", groups.size(), " materiales=", pm.size())
		var ids := {}
		var celdas := {}
		for key in groups:
			ids[key.get_slice("|", 0)] = 1
			celdas[key.get_slice("|", 1) + "|" + key.get_slice("|", 2) + "|" + key.get_slice("|", 3) + "|" + key.get_slice("|", 4)] = 1
		print("FUSION ids_material=", ids.size(), " celdas=", celdas.size(), " ", celdas.keys().slice(0, 40))
		for k in kk.slice(0, 25):
			print("FUSION ", k, " ", pm[k])
	for key in groups:
		var g: Dictionary = groups[key]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for it in g.items:
			st.append_from(it[0].mesh, it[1], it[0].global_transform)
		var am := st.commit()
		var out := MeshInstance3D.new()
		out.mesh = am
		out.material_override = g.mat
		out.cast_shadow = g.shadow
		out.layers = int(g.bits) if bool(g.plantas) and int(g.bits) != 0 else int(g.capa)
		_house.add_child(out)
	var fusionados := {}
	for m in nodes:
		fusionados[m] = true
		if ZF_ON:
			# se guarda dónde quedó de verdad (algunas piezas se giran después de crearlas: barras, brazos)
			var idf := (m as Node).get_instance_id()
			zf_fusionadas[idf] = true
			if zf_idx.has(idf):
				zf_cajas[zf_idx[idf]][0] = (m as Node3D).global_transform
	for m in nodes:
		var mi := m as MeshInstance3D
		for c in mi.get_children():
			if fusionados.has(c):
				continue
			if c is Node3D:
				var xf: Transform3D = c.global_transform
				mi.remove_child(c)
				_house.add_child(c)
				c.global_transform = xf
			else:
				mi.remove_child(c)
				_house.add_child(c)
		mi.queue_free()

# ---------------- identidad de cada sala e historia ----------------
var notas: Array = []
func _sala_por_nombre(nombre: String) -> Dictionary:
	for r in rooms:
		if String(r.name) == nombre:
			return r
	return {}

## Luz propia de cada sala, su sonido de fondo y las notas de la historia (hojas sueltas en el suelo, cerca del
## centro y lejos de muebles grandes y puertas).
func _identidad_salas() -> void:
	for r in rooms:
		var nombre := String(r.name)
		if ZarekHistoria.LUZ.has(nombre):
			for l in r.get("lamps", []):
				(l.light as OmniLight3D).light_color = ZarekHistoria.LUZ[nombre]
		if ZarekHistoria.SONIDO.has(nombre):
			var cfg: Array = ZarekHistoria.SONIDO[nombre]
			var son := AudioStreamPlayer3D.new()
			# grabación real si la hay (reloj, latido, viento, nana); si no, el sonido hecho por código
			if ZarekSonido.variantes(cfg[0]).size() == 1 and ZarekSonido.uno(cfg[0]) is AudioStreamOggVorbis:
				var og := (ZarekSonido.uno(cfg[0]) as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
				og.loop = true
				son.stream = og
			else:
				son.stream = (AetherSynth.make(cfg[0]) as AudioStreamWAV).duplicate()
			if son.stream is AudioStreamWAV:
				(son.stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
				(son.stream as AudioStreamWAV).loop_end = (son.stream as AudioStreamWAV).data.size() / 2
			son.volume_db = float(cfg[1])
			son.unit_size = 3.0
			son.max_distance = maxf((r.rect as Rect2).size.length() * 0.7, 8.0)
			son.autoplay = true
			var rc: Rect2 = r.rect
			son.position = Vector3(rc.get_center().x, float(r.y) + 2.0, rc.get_center().y)
			_house.add_child(son)
	for nt in ZarekHistoria.NOTAS:
		var r := _sala_por_nombre(nt[0])
		if r.is_empty():
			continue
		var rc: Rect2 = r.rect
		var p := Vector3.ZERO
		var hecho := false
		for intento in 30:
			p = Vector3(_rng.randf_range(rc.position.x + 0.8, rc.end.x - 0.8), float(r.y), _rng.randf_range(rc.position.y + 0.8, rc.end.y - 0.8))
			if door_near(p, 1.4).is_empty() and not _huella_en_escalera(p, Vector3(0.6, 0.1, 0.6), 0.0):
				hecho = true
				break
		if not hecho:
			p = Vector3(rc.get_center().x, float(r.y), rc.get_center().y)
		var hoja := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.21, 0.29)
		hoja.mesh = pm
		hoja.material_override = _mat_papel()
		hoja.position = p + Vector3(0, 0.012, 0)
		hoja.rotation.y = _rng.randf() * TAU
		hoja.set_meta("dyn", true)
		_house.add_child(hoja)
		# un brillo tenue para encontrarla con la linterna
		notas.append({"pos": p, "titulo": nt[1], "texto": nt[2], "nodo": hoja, "leida": false, "sala": nt[0]})

var _hoja_mat: StandardMaterial3D
func _mat_papel() -> StandardMaterial3D:
	if _hoja_mat == null:
		_hoja_mat = StandardMaterial3D.new()
		var img := Image.create(64, 88, false, Image.FORMAT_RGB8)
		var nz := FastNoiseLite.new()
		nz.frequency = 0.08
		for y in 88:
			for x in 64:
				var v := 0.78 + nz.get_noise_2d(x, y) * 0.08
				var linea := (y > 10 and y < 80 and (y % 6) == 0 and x > 6 and x < 58 - (y * 7) % 13)
				img.set_pixel(x, y, Color(v * 0.95, v * 0.88, v * 0.72) * (0.55 if linea else 1.0))
		img.generate_mipmaps()
		_hoja_mat.albedo_texture = ImageTexture.create_from_image(img)
		_hoja_mat.roughness = 0.9
		_hoja_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_hoja_mat.emission_enabled = true
		_hoja_mat.emission = Color(0.08, 0.07, 0.05)
	return _hoja_mat

func nota_cerca(p: Vector3, dist := 1.3) -> Dictionary:
	for n in notas:
		if absf(p.y - (n.pos as Vector3).y) < 1.5 and Vector2(p.x - n.pos.x, p.z - n.pos.z).length() < dist:
			return n
	return {}

# ---------------- pinturas ----------------
## Cada cuadro lleva una pintura distinta (retratos, paisajes, bodegones… de los siglos XVII-XIX, dominio público;
## zarek/pinturas/creditos.json), elegida con la misma orientación que el lienzo y recortada para llenarlo, con
## el barniz amarillento de los cuadros viejos.
func _pinturas_distintas() -> void:
	var lista: Array = JSON.parse_string(FileAccess.open("res://zarek/pinturas/creditos.json", FileAccess.READ).get_as_text())
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var orden: Array = range(lista.size())
	for i in range(orden.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = orden[i]; orden[i] = orden[j]; orden[j] = t
	var usadas := {}
	var cache := {}
	var k := 0
	for c in find_children("*", "Node3D", true, false):
		var n := c as Node3D
		if not n.scene_file_path.contains("picture_frame") and not n.scene_file_path.contains("portrait") and not n.scene_file_path.contains("biblical"):
			continue
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			for si in m3.mesh.get_surface_count():
				var arr := m3.mesh.surface_get_arrays(si)
				var ix = arr[Mesh.ARRAY_INDEX]
				var ntri: int = (ix.size() / 3) if ix != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
				var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var ab := AABB(vs[0], Vector3.ZERO)
				for v in vs:
					ab = ab.expand(v)
				var dims := [ab.size.x, ab.size.y, ab.size.z]
				dims.sort()
				if ntri > 4 or dims[0] > 0.005 or dims[1] < 0.15:
					continue
				# aspecto del lienzo (ancho/alto) y de las pinturas: se elige la siguiente con la misma orientación
				var ancho := maxf(ab.size.x, ab.size.z)
				var aspecto := ancho / maxf(ab.size.y, 0.01)
				var elegida := -1
				for intento in orden.size():
					var idx: int = orden[(k + intento) % orden.size()]
					var p: Dictionary = lista[idx]
					var asp := float(p.ancho) / float(p.alto)
					if (asp > 1.0) == (aspecto > 1.0) and not usadas.has(idx):
						elegida = idx
						break
				if elegida < 0:
					elegida = orden[k % orden.size()]
				usadas[elegida] = true
				if usadas.size() >= lista.size():
					usadas.clear()
				k += 1
				var pd: Dictionary = lista[elegida]
				var tex: Texture2D = cache.get(pd.archivo, null)
				if tex == null:
					tex = load("res://zarek/pinturas/" + String(pd.archivo))
					cache[pd.archivo] = tex
				var mat := StandardMaterial3D.new()
				mat.albedo_texture = tex
				mat.albedo_color = Color(0.82, 0.76, 0.64)
				mat.roughness = 0.5
				var orig := m3.mesh.surface_get_material(si)
				if orig is BaseMaterial3D and (orig as BaseMaterial3D).normal_texture:
					mat.normal_enabled = true
					mat.normal_texture = (orig as BaseMaterial3D).normal_texture
					mat.normal_scale = 0.5
				# recorte centrado para llenar el lienzo sin deformar
				var asp_img := float(pd.ancho) / float(pd.alto)
				if asp_img > aspecto:
					var f := aspecto / asp_img
					mat.uv1_scale = Vector3(f, 1, 1)
					mat.uv1_offset = Vector3((1.0 - f) * 0.5, 0, 0)
				else:
					var f2 := asp_img / aspecto
					mat.uv1_scale = Vector3(1, f2, 1)
					mat.uv1_offset = Vector3(0, (1.0 - f2) * 0.5, 0)
				m3.set_surface_override_material(si, mat)
	print("ZAREK pinturas: %d lienzos con %d pinturas" % [k, lista.size()])

# ---------------- asentar objetos (después de la primera vuelta de física) ----------------
const COLGADOS := ["chandelier", "lamp", "lantern", "curtain", "cortina", "frame", "picture", "mirror", "head", "clock", "towel", "hanger",
	"rail", "cobweb", "shelf", "shelves", "percha", "crucifix", "sconce", "bell", "cage", "ropa_", "hanging", "wall", "biblical", "portrait",
	"knocker", "bed", "torment", "painting", "icon", "candado", "pomo", "picaporte", "bocallave", "cadena", "chain", "gancho", "hook"]

## Muebles metidos unos en otros (un cuadro detrás de un armario, dos sillas en el mismo sitio, una cama sobre un
## sofá): de cada pareja que se cruza de verdad (más del 30 % del pequeño y más de 12 cm de alto en común) se quita
## uno. Nunca lo importante (cortinas, luces, interruptores, objetos de la historia, gore, muñecas, escondites, lo
## que va dentro de otro); entre dos normales se va el más pequeño. Se hace antes de hornear la navegación.
const NO_QUITAR_EMPIEZA := ["cortina", "luz_", "e_", "s_", "x_", "t_", "pomo", "picaporte", "w_", "objetos_", "p_"]
const NO_QUITAR_CONTIENE := ["cortina"]
## Lo que define una sala y es un escondite que se crea después de la limpieza (la bañera): nunca se quita. Antes, en
## el baño a tamaño real la cortina de la ventana cruzaba la bañera y salía la bañera (y con ella el escondite).
const SIEMPRE_FIJOS := ["bathtub", "bathtube"]
var cruces_quitados := 0
## Los muros de fuera miden 0,45 m (los de dentro, menos) y el decorado colocaba lo pegado a la pared como si
## fueran finos: armarios, camas, chimeneas y sillas de las salas del borde de la casa quedaban 23 cm metidos en
## el muro. Se empujan hacia dentro hasta la cara del muro.
var sacados_muro := 0
func sacar_de_muros() -> void:
	var lista := _raices_glb(false)
	var dentro := house_rect.grow(-0.235)
	var fijos := _sitios_historia(false)
	for i in lista.size():
		var ab: AABB = lista[i][1]
		if ab.size == Vector3.ZERO or ab.size.x > dentro.size.x * 0.5 or _cerca_de(fijos, ab.get_center(), 0.8):
			continue
		var d := _empuje_dentro(Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z), dentro)
		if d != Vector2.ZERO and d.length() < 0.5:
			_mover_escondite(ab, Vector3(d.x, 0, d.y))
			_mover_con_jinetes(lista, i, Vector3(d.x, 0, d.y), fijos)
			sacados_muro += 1
	print("ZAREK sacados del muro: ", sacados_muro)

func _es_escondite(ab: AABB) -> bool:
	var caja := ab.grow(0.25)
	for w in wardrobes:
		if caja.has_point(w.inside) or caja.has_point((w.inside as Vector3) + Vector3(0, 0.4, 0)):
			return true
	return false

## Lo que nunca se quita por su nombre (objetos de la historia, luces, cortinas, puertas…).
func _fijo_por_nombre(nombre: String) -> bool:
	for k in NO_QUITAR_EMPIEZA:
		if nombre.begins_with(k):
			return true
	for k in NO_QUITAR_CONTIENE + SIEMPRE_FIJOS:
		if nombre.to_lower().contains(k):
			return true
	return false

## Huellas en planta de los armarios-escondite (el mueble de código y el sitio de delante para entrar) a la altura y,
## para no poner nada encima: el decorado solo miraba la distancia al sitio de entrar (1 m delante del mueble) y
## dejaba relojes, estanterías y otros armarios metidos en el cuerpo del armario.
func huellas_armarios(y: float, delante := 1.3) -> Array:
	var r := []
	for w in wardrobes:
		if w.has("tipo"):
			continue   # cortinas, camas, bañeras…: son otra cosa
		var pos: Vector3 = w.pos
		var ins: Vector3 = w.inside
		if absf(pos.y - y) > 1.5:
			continue
		var f := Vector3(pos.x - ins.x, 0, pos.z - ins.z)
		if f.length() < 0.01:
			continue
		f = f.normalized()
		var wpos := ins - f * 0.05
		var largo := 0.425 + delante
		var c := wpos + f * (delante - 0.425) * 0.5
		if absf(f.x) > 0.5:
			r.append(Rect2(c.x - largo * 0.5, c.z - 0.85, largo, 1.7))
		else:
			r.append(Rect2(c.x - 0.85, c.z - largo * 0.5, 1.7, largo))
	return r

## ¿Va dentro de un armario-escondite (la ropa colgada de su barra, los zapatos)?
func _en_armario(n: Node) -> bool:
	var q := n.get_parent()
	while q and q != self:
		if q.has_meta("armario"):
			return true
		q = q.get_parent()
	return false

## Si el mueble que se mueve es un escondite (armario, cama…), su sitio apuntado se mueve con él.
func _mover_escondite(ab: AABB, d: Vector3) -> void:
	var caja := ab.grow(0.25)
	for w in wardrobes:
		if caja.has_point(w.inside) or caja.has_point((w.inside as Vector3) + Vector3(0, 0.4, 0)):
			w.pos = (w.pos as Vector3) + d
			w.inside = (w.inside as Vector3) + d

## Los modelos sueltos de dentro de la casa (no los que van dentro de otro modelo): [nodo, caja, nombre, fijo].
## fijo = lo que no se quita nunca (historia, gore, luces, cortinas, puertas, escondites).
func _raices_glb(solo_visibles := true) -> Array:
	var lista := []
	for c in find_children("*", "Node3D", true, false):
		var n := c as Node3D
		if not n.scene_file_path.ends_with(".glb") or (solo_visibles and not n.visible) or not inside_house(n.global_position):
			continue
		var dueño := n.get_parent()
		var anidado := false
		while dueño and dueño != self:
			if (dueño is Node3D and (dueño as Node3D).scene_file_path.ends_with(".glb")) or dueño.has_meta("armario"):
				anidado = true
				break
			dueño = dueño.get_parent()
		if anidado:
			continue
		var ab := _caja_mallas(n)
		if ab.size == Vector3.ZERO:
			continue
		var nombre := n.scene_file_path.get_file().get_basename()
		var fijo := false
		for k in NO_QUITAR_EMPIEZA:
			if nombre.begins_with(k):
				fijo = true
		for k in NO_QUITAR_CONTIENE + SIEMPRE_FIJOS:
			if nombre.to_lower().contains(k):
				fijo = true
		# (el mueble que ES el escondite: cama, bañera… no unas botas que quedan al lado de la cama)
		if not fijo and ab.size.y > 0.3 and ab.size.x * ab.size.z > 0.35 and _es_escondite(ab):
			fijo = true
		lista.append([n, ab, nombre, fijo])
	return lista

## Sitios de la historia (objetos de la huida, recogibles, notas, escondites): lo que hay cerca no se mueve (sus
## posiciones están apuntadas y el juego las usa).
func _sitios_historia(con_escondites := true) -> Array:
	var r := []
	for s0 in seals:
		r.append(s0.pos)
	for k in pickups:
		r.append(k.pos)
	for nt in notas:
		r.append(nt.pos)
	if con_escondites:
		for w in wardrobes:
			r.append(w.pos)
	return r

func _cerca_de(sitios: Array, p: Vector3, d: float) -> bool:
	for q in sitios:
		if absf((q as Vector3).y - p.y) < 2.5 and Vector2(q.x - p.x, q.z - p.z).length() < d:
			return true
	return false

## Lo que está apoyado encima (una vela en una mesa, las fotos en una cómoda): base a la altura de su techo y su
## centro dentro de su huella. Con lo de encima de lo de encima.
func _jinetes(lista: Array, i: int) -> Array:
	var res := []
	var pila := [i]
	var vistos := {i: true}
	while not pila.is_empty():
		var k: int = pila.pop_back()
		var ab: AABB = lista[k][1]
		var fp := Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z).grow(0.03)
		for j in lista.size():
			if vistos.has(j):
				continue
			var b: AABB = lista[j][1]
			if b.position.y < ab.end.y - 0.25 or b.position.y > ab.end.y + 0.12 or b.size.x * b.size.z > ab.size.x * ab.size.z:
				continue
			var cb := b.get_center()
			if fp.has_point(Vector2(cb.x, cb.z)):
				vistos[j] = true
				res.append(j)
				pila.append(j)
	return res

func _mover_raiz(n: Node3D, d: Vector3) -> void:
	var mover: Node3D = n.get_parent() as Node3D if n.get_parent() is RigidBody3D else n
	mover.global_position += d

## Mueve un modelo y lo que lleva encima (salvo lo de la historia) y apunta sus cajas nuevas.
func _mover_con_jinetes(lista: Array, i: int, d: Vector3, fijos: Array) -> void:
	for j in [i] + _jinetes(lista, i):
		var ab: AABB = lista[j][1]
		if j != i and _cerca_de(fijos, ab.get_center(), 0.5):
			continue
		_mover_raiz(lista[j][0], d)
		lista[j][1] = AABB(ab.position + d, ab.size)

static func _empuje_dentro(fp: Rect2, dentro: Rect2) -> Vector2:
	var d := Vector2.ZERO
	if fp.position.x < dentro.position.x:
		d.x = dentro.position.x - fp.position.x
	elif fp.end.x > dentro.end.x:
		d.x = dentro.end.x - fp.end.x
	if fp.position.y < dentro.position.y:
		d.y = dentro.position.y - fp.position.y
	elif fp.end.y > dentro.end.y:
		d.y = dentro.end.y - fp.end.y
	return d

## Lo mínimo para sacar una huella de un rectángulo (por el lado más cercano).
static func _empuje_fuera(fp: Rect2, r: Rect2) -> Vector2:
	var op := [Vector2(r.position.x - fp.end.x, 0), Vector2(r.end.x - fp.position.x, 0), Vector2(0, r.position.y - fp.end.y), Vector2(0, r.end.y - fp.position.y)]
	var mejor: Vector2 = op[0]
	for o in op:
		if (o as Vector2).length() < mejor.length():
			mejor = o
	return mejor

## Los muebles de pie que asoman por un muro entre salas (un armario del ático que salía al otro lado, cajas del
## archivo, cuadros apoyados) se meten en su sala, y fuera de las salas metidas dentro de otra (el escondite de
## Damián niño, dentro del ático); con lo que llevan encima. Si no caben, se quitan (con lo de encima). Se hace antes
## de hornear la navegación. SIN_SACAR_SALAS=1 lo desactiva.
var sacados_sala := 0
var quitados_sala := 0
func sacar_de_salas() -> void:
	if OS.get_environment("SIN_SACAR_SALAS") != "":
		return
	var lista := _raices_glb(false)
	var fijos := _sitios_historia(false)
	var casa := house_rect.grow(-0.235)
	var quitar := {}
	for i in lista.size():
		if quitar.has(i):
			continue
		var ab: AABB = lista[i][1]
		var nombre: String = lista[i][2]
		if nombre.begins_with("p_") or nombre.begins_with("x_") or nombre.begins_with("luz_") or nombre.begins_with("e_") or nombre.to_lower().contains("cortina") or nombre.begins_with("pomo"):
			continue
		var pl := planta_de(ab.position.y + 0.05)
		var suelo := lvl_y(pl)
		# solo lo que está de pie en el suelo (lo de encima va con su mueble; lo colgado tiene su propia limpieza)
		if ab.position.y > suelo + 0.35 or ab.size.y < 0.04 or _cerca_de(fijos, ab.get_center(), 0.8):
			continue
		var c := ab.get_center()
		var rid := room_at(Vector3(c.x, suelo + 0.3, c.z))
		if rid < 0 or String(rooms[rid].type) == "jardin":
			continue
		var sala_r: Rect2 = rooms[rid].rect
		var dentro := sala_r.grow(-0.13)
		if casa.encloses(sala_r.grow(-0.3)):
			dentro = dentro.intersection(casa) if dentro.intersects(casa) else dentro
		var fp := Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z)
		var d := Vector2.ZERO
		var cabe := fp.size.x <= dentro.size.x and fp.size.y <= dentro.size.y
		if cabe:
			d = _empuje_dentro(fp, dentro)
			var fp2 := Rect2(fp.position + d, fp.size)
			for r2 in rooms:
				if int(r2.id) == rid or int(r2.level) != int(rooms[rid].level):
					continue
				var rr2: Rect2 = r2.rect
				if not sala_r.grow(0.01).encloses(rr2):
					continue
				var muro := rr2.grow(0.13)
				if fp2.intersects(muro):
					var e := _empuje_fuera(fp2, muro)
					d += e
					fp2.position += e
			cabe = dentro.grow(0.01).encloses(Rect2(fp.position + d, fp.size))
		if cabe and d.length() < 0.03:
			continue
		# que al meterlo en su sala no quede delante de una puerta ni en un camino entre puertas
		if cabe:
			var rad := maxf(ab.size.x, ab.size.z) * 0.5
			var c0 := Vector3(c.x, suelo, c.z)
			var c1 := Vector3(c.x + d.x, suelo, c.z + d.y)
			var pu0 := door_near(c0, 4.0)
			var pu1 := door_near(c1, rad + 0.7)
			if not pu1.is_empty():
				var d1 := Vector2((pu1.pos as Vector3).x - c1.x, (pu1.pos as Vector3).z - c1.z).length()
				var d0 := Vector2((pu1.pos as Vector3).x - c0.x, (pu1.pos as Vector3).z - c0.z).length()
				if d1 < d0 - 0.05:
					cabe = false
			if cabe and en_paso(c1, rad * 0.6) and not en_paso(c0, rad * 0.6):
				cabe = false
			# ni sobre una escalera (o su rellano) ni al pie de una escalera de mano o un pasadizo
			var tam := Vector3(ab.size.x, ab.size.y, ab.size.z)
			if cabe and _huella_en_escalera(c1, tam, 0.0) and not _huella_en_escalera(c0, tam, 0.0):
				cabe = false
			if cabe and not portal_near(c1, rad + 1.0).is_empty() and portal_near(c0, rad + 1.0).is_empty():
				cabe = false
		# (un escondite, que no se puede quitar, se mete aunque haya que moverlo más)
		if not cabe or d.length() > (1.2 if _es_escondite(ab) else 0.8):
			if bool(lista[i][3]):
				continue
			quitar[i] = true
			for j in _jinetes(lista, i):
				if not bool(lista[j][3]):
					quitar[j] = true
			continue
		_mover_escondite(ab, Vector3(d.x, 0, d.y))
		_mover_con_jinetes(lista, i, Vector3(d.x, 0, d.y), fijos)
		sacados_sala += 1
	for i in quitar:
		var n: Node3D = lista[i][0]
		(n.get_parent() if n.get_parent() is RigidBody3D else n).queue_free()
		quitados_sala += 1
	print("ZAREK fuera de los muros entre salas: %d metidos en su sala, %d quitados" % [sacados_sala, quitados_sala])

## Todo mueble u objeto de pie que no tenía choque (cajas, sacos, barriles, una estantería, la máquina de coser,
## piedras de la cueva…) se atravesaba: Sofía pasaba por dentro y Damián también (no estaba en la navegación).
## Se le pone una caja de choque a su medida (un poco más estrecha, para poder arrimarse). Se hace antes de hornear
## la navegación, así Damián los rodea. No a las hojas de las puertas, cortinas, luces, ni a lo de la historia
## (objetos que se cogen, notas, escondites). SIN_DAR_CHOQUE=1 lo desactiva.
var choques_dados := 0
func dar_choque() -> void:
	if OS.get_environment("SIN_DAR_CHOQUE") != "":
		return
	var fijos := _sitios_historia()
	# (los que ya se han hecho sólidos en esta pasada todavía no están en la física: se miran aparte)
	var nuevos: Array[Rect2] = []
	for e in _raices_glb(true):
		var n: Node3D = e[0]
		var ab: AABB = e[1]
		var nombre: String = e[2]
		if n.get_parent() is RigidBody3D or nombre.begins_with("p_") or nombre.begins_with("pomo") or nombre.begins_with("picaporte") \
				or nombre.begins_with("luz_") or nombre.to_lower().contains("cortina") or nombre.contains("cobweb") or n.has_meta("colgado"):
			continue
		var pl := planta_de(ab.position.y + 0.05)
		# (lo muy bajo y pequeño —velas, botas— se puede pisar por encima: no estorba)
		if ab.position.y > lvl_y(pl) + 0.35 or ab.size.y < 0.25 or ab.size.x * ab.size.z < 0.05 or (ab.size.y < 0.45 and ab.size.x * ab.size.z < 0.25):
			continue
		if not n.find_children("*", "CollisionObject3D", true, false).is_empty():
			continue
		# en los túneles y la cueva (paredes de roca que no son rectas: un choque fijo podía cerrar el paso) lo suelto
		# pasa a tener física: Sofía lo empuja y Damián lo aparta de una patada, pero ya no se atraviesa
		var rid0 := room_at(Vector3(ab.get_center().x, lvl_y(pl) + 0.3, ab.get_center().z))
		if rid0 >= 0 and String(rooms[rid0].type) in ["tunel", "roca", "agua"]:
			if not bool(e[3]) and _con_fisica(n):
				fisicos_dados += 1
			continue
		# lo que se coge (o una nota) dentro de la caja: sin choque, para poder cogerlo
		var tapa := false
		var caja := ab.grow(0.15)
		for q in fijos:
			if caja.has_point(q) or caja.has_point((q as Vector3) + Vector3(0, 0.3, 0)):
				tapa = true
				break
		if tapa:
			continue
		# si con choque taparía el paso (en un túnel, en el anillo del ático, en un pasillo: menos de 0,9 m libres
		# a los dos lados) se quita en vez de hacerlo sólido; si es de la historia, se deja como estaba
		var c := ab.get_center()
		var rid := room_at(Vector3(c.x, lvl_y(pl) + 0.3, c.z))
		var fp := Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z)
		if rid >= 0 and String(rooms[rid].type) != "jardin" and (_tapa_paso(rid, fp, nuevos) or _tapa_paso_rayos(Vector3(c.x, lvl_y(pl), c.z), fp, nuevos)):
			if not bool(e[3]):
				(n.get_parent() if n.get_parent() is RigidBody3D else n).queue_free()
				quitados_paso += 1
			continue
		# caja en el espacio del propio modelo (con su giro y su escala)
		var inv := n.global_transform.affine_inverse()
		var loc := AABB()
		var primero := true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			# (sin el mantel ni los platos: con ellos la caja de la mesa llegaba a la altura de las copas y lo que se
			# ponía encima quedaba flotando 15 cm por encima del mantel)
			if mi.has_meta("vestido"):
				continue
			var b: AABB = (inv * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
			loc = b if primero else loc.merge(b)
			primero = false
		if primero or loc.size.length() < 0.01:
			continue
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		var esc := n.global_transform.basis.get_scale().abs()
		var hueco := Vector3(0.08 / maxf(esc.x, 0.01), 0.0, 0.08 / maxf(esc.z, 0.01))
		bx.size = (loc.size - hueco).max(loc.size * 0.6)
		cs.shape = bx
		cs.position = loc.get_center()
		sb.add_child(cs)
		n.add_child(sb)
		choques_dados += 1
		nuevos.append(fp)
		if OS.get_environment("VER_CHOQUES") != "":
			print("CHOQUE_DADO %s %s %s %s" % [nombre, str(ab.get_center().snapped(Vector3.ONE * 0.1)), str(ab.size.snapped(Vector3.ONE * 0.01)), rooms[rid].name if rid >= 0 else "-"])
	print("ZAREK choque dado a %d muebles y objetos que se atravesaban (%d quitados por tapar el paso, %d con física en los túneles)" % [choques_dados, quitados_paso, fisicos_dados])

var quitados_paso := 0
var fisicos_dados := 0
## Mete el modelo en un cuerpo con física (caja a su medida, masa según su tamaño), dormido hasta que lo toquen.
func _con_fisica(n: Node3D) -> bool:
	var inv := n.global_transform.affine_inverse()
	var loc := AABB()
	var primero := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (inv * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
		loc = b if primero else loc.merge(b)
		primero = false
	if primero:
		return false
	var esc := n.global_transform.basis.get_scale().abs()
	var vol := loc.size.x * esc.x * loc.size.y * esc.y * loc.size.z * esc.z
	var rb := ZarekObjetoFisico.new()
	rb.mass = clampf(vol * 260.0, 4.0, 45.0)
	var nombre := n.scene_file_path.get_file().get_basename()
	if nombre.contains("barrel") or nombre.contains("Barrel") or nombre.contains("crate") or nombre.contains("box"):
		rb.sonido = "impacto_madera" if ZarekSonido.hay("impacto_madera") else "golpe_madera"
	var xf := n.global_transform
	var padre := n.get_parent()
	padre.remove_child(n)
	rb.global_transform = Transform3D(Basis(), xf.origin)
	_house.add_child(rb)
	rb.global_transform = Transform3D(Basis(), xf.origin)
	rb.add_child(n)
	n.global_transform = xf
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = (loc.size * esc).max(Vector3.ONE * 0.05)
	cs.shape = bx
	# la caja, girada como el modelo
	cs.transform = Transform3D(xf.basis.orthonormalized(), xf.basis * loc.get_center())
	rb.add_child(cs)
	rb.sleeping = true
	return true

## Lo mismo mirando con rayos a 0,5 m del suelo hasta lo que ya choca (las paredes de roca de los túneles, que no
## son rectas, y los muebles que ya había).
func _tapa_paso_rayos(base: Vector3, f: Rect2, nuevos: Array[Rect2]) -> bool:
	if not is_inside_tree():
		return false
	var esp := get_world_3d().direct_space_state
	var o := base + Vector3(0, 0.5, 0)
	var g := {}
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var q := PhysicsRayQueryParameters3D.create(o, o + d * 3.0, 1)
		var h := esp.intersect_ray(q)
		var dist := 3.0 if h.is_empty() else o.distance_to(h.position)
		var gap := dist - (f.size.x * 0.5 if absf(d.x) > 0.5 else f.size.y * 0.5)
		# y hasta lo que se acaba de hacer sólido
		for r in nuevos:
			if absf(d.x) > 0.5:
				if r.position.y < f.end.y and r.end.y > f.position.y:
					gap = minf(gap, (r.position.x - f.end.x) if d.x > 0.0 and r.position.x >= f.end.x - 0.01 else (f.position.x - r.end.x if d.x < 0.0 and r.end.x <= f.position.x + 0.01 else gap))
			else:
				if r.position.x < f.end.x and r.end.x > f.position.x:
					gap = minf(gap, (r.position.y - f.end.y) if d.z > 0.0 and r.position.y >= f.end.y - 0.01 else (f.position.y - r.end.y if d.z < 0.0 and r.end.y <= f.position.y + 0.01 else gap))
		g[d] = gap
	var hueco := 0.9
	return (g[Vector3(1, 0, 0)] < hueco and g[Vector3(-1, 0, 0)] < hueco) or (g[Vector3(0, 0, 1)] < hueco and g[Vector3(0, 0, -1)] < hueco)

## ¿Deja menos de 0,9 m a los dos lados (en x o en z) hasta los muros de su sala o de una sala metida en ella?
func _tapa_paso(rid: int, f: Rect2, nuevos: Array[Rect2] = []) -> bool:
	var r: Dictionary = rooms[rid]
	var dentro: Rect2 = (r.rect as Rect2).grow(-0.13)
	var obst: Array[Rect2] = nuevos.duplicate()
	for r2 in rooms:
		if int(r2.id) != rid and int(r2.level) == int(r.level) and (r.rect as Rect2).grow(0.01).encloses(r2.rect):
			obst.append((r2.rect as Rect2).grow(0.13))
	var izq := dentro.position.x
	var der := dentro.end.x
	var arr := dentro.position.y
	var aba := dentro.end.y
	for o in obst:
		if o.position.y < f.end.y and o.end.y > f.position.y:
			if o.end.x <= f.position.x:
				izq = maxf(izq, o.end.x)
			elif o.position.x >= f.end.x:
				der = minf(der, o.position.x)
		if o.position.x < f.end.x and o.end.x > f.position.x:
			if o.end.y <= f.position.y:
				arr = maxf(arr, o.end.y)
			elif o.position.y >= f.end.y:
				aba = minf(aba, o.position.y)
	var hueco := 0.9
	return (f.position.x - izq < hueco and der - f.end.x < hueco) or (f.position.y - arr < hueco and aba - f.end.y < hueco)

## Lo que va colgado de una pared (cuadros, espejos, relojes, trofeos, toalleros, perchas y lo que cuelga de ellas)
## tiene que tener una pared detrás: si quedó en el aire (en un paso abierto, delante de un mueble, o se quitó la
## percha de la que colgaba) se quita. Devuelve cuántos se quitaron.
const COLGABLES := ["frame", "portrait", "painting", "mirror", "wall_clock", "cuckoo", "crucifix", "cross", "deer", "lion_head",
	"mosquete", "towel", "ropa_robe", "ropa_apron", "ropa_wooden_tool", "hanger", "biblical", "icon", "torment",
	"craneo", "cabeza_ciervo", "wall_lamp", "plaque", "calendar", "map"]
var colgados_quitados := 0
## Las calcomanías de pared (sangre, escritos, arañazos, humedad…) que no tienen pared detrás en toda su
## superficie (caen sobre un hueco de puerta, una gatera, una ventana o el borde de un muro) se quitan: si no,
## la mancha queda flotando en el aire. Se mira con rayos en una rejilla de 5 × 4 puntos de la calcomanía.
func quitar_calcos_al_aire() -> int:
	var esp := get_world_3d().direct_space_state
	var n_q := 0
	for c in find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.has_meta("calco_alto") and mi.is_inside_tree():
			# la mancha de encima de un mueble: algo sólido justo debajo en el centro o en alguna esquina interior
			var ta: Vector2 = mi.get_meta("calco_alto")
			var To := mi.global_transform
			var apoyo := false
			for off: Vector2 in [Vector2.ZERO, Vector2(0.3, 0.3), Vector2(-0.3, 0.3), Vector2(0.3, -0.3), Vector2(-0.3, -0.3)]:
				var pq: Vector3 = To.origin + To.basis.x.normalized() * ta.x * off.x + To.basis.y.normalized() * ta.y * off.y
				var qa := PhysicsRayQueryParameters3D.create(pq + Vector3(0, 0.06, 0), pq - Vector3(0, 0.14, 0))
				qa.collision_mask = 1 | 8
				if not esp.intersect_ray(qa).is_empty():
					apoyo = true
					break
			if not apoyo:
				if OS.get_environment("VER_CALCOS") != "":
					print("CALCO_ALTO_AIRE ", To.origin, " sala ", rooms[room_at(To.origin)].name if room_at(To.origin) >= 0 else "-")
				mi.queue_free()
				n_q += 1
			continue
		if not mi.has_meta("calco_pared") or not mi.is_inside_tree():
			continue
		var tam: Vector2 = mi.get_meta("calco_pared")
		var T := mi.global_transform
		var z := T.basis.z.normalized()
		var mal := false
		for iy in 4:
			for ix in 5:
				var lp := Vector3((ix / 4.0 - 0.5) * tam.x * 0.92, (iy / 3.0 - 0.5) * tam.y * 0.92, 0.0)
				var p := T.origin + T.basis.x.normalized() * lp.x + T.basis.y.normalized() * lp.y
				var q := PhysicsRayQueryParameters3D.create(p + z * 0.25, p - z * 0.3)
				q.collision_mask = 1
				var h := esp.intersect_ray(q)
				if h.is_empty():
					mal = true
					break
				var d := ((h.position as Vector3) - p).dot(z)
				# (los muros entre salas solo tienen colisión en una de sus dos mitades: por la otra cara el
				# choque llega a 12,5 cm de la superficie; más allá de 20 cm ya es un hueco)
				if d < -0.2:
					mal = true   # la pared está muy por detrás: hueco
					break
			if mal:
				break
		if mal:
			if OS.get_environment("VER_CALCOS") != "":
				var tx: Texture2D = (mi.material_override as StandardMaterial3D).albedo_texture if mi.material_override is StandardMaterial3D else null
				print("CALCO_AIRE ", tx.resource_path.get_file() if tx else "?", " ", T.origin, " normal ", z, " sala ", rooms[room_at(T.origin)].name if room_at(T.origin) >= 0 else "-")
			mi.queue_free()
			n_q += 1
	return n_q

func quitar_colgados_al_aire() -> int:
	if OS.get_environment("SIN_COLGADOS") != "":
		return 0
	var esp := get_world_3d().direct_space_state
	var n_q := 0
	for c in find_children("*", "Node3D", true, false):
		var n := c as Node3D
		if not is_instance_valid(n) or not n.scene_file_path.ends_with(".glb") or not n.visible:
			continue
		var nombre := n.scene_file_path.get_file().get_basename().to_lower()
		var es := false
		for k in COLGABLES:
			if nombre.contains(k):
				es = true
				break
		if not es or nombre.contains("grandfather") or nombre.contains("floor") or nombre.contains("stand"):
			continue
		if not inside_house(n.global_position) or _en_armario(n):
			continue
		var ab := _caja_mallas(n)
		if ab.size == Vector3.ZERO:
			continue
		var cen := ab.get_center()
		var suelo_y := _suelo_bajo(cen)
		if ab.position.y - suelo_y < 0.35:
			continue   # está en el suelo (o casi): no cuelga
		# delante de un hueco de puerta no hay pared que valga (la hoja abierta no es una pared)
		var dpu := door_near(cen, 1.6)
		if not dpu.is_empty():
			var hor: bool = dpu.horiz
			var dp: Vector3 = dpu.pos
			var a_lo_largo := absf(cen.x - dp.x) if hor else absf(cen.z - dp.z)
			var de_frente := absf(cen.z - dp.z) if hor else absf(cen.x - dp.x)
			# (con su ancho: un cuadro medio encima del hueco también cuelga del aire)
			var media_l := (ab.size.x if hor else ab.size.z) * 0.5
			if a_lo_largo - media_l < float(dpu.gap) * 0.5 + 0.05 and de_frente < 0.6:
				n.queue_free()
				n_q += 1
				continue
		# ¿algo debajo que lo sostenga (cómoda, repisa)?
		var qd := PhysicsRayQueryParameters3D.create(Vector3(cen.x, ab.position.y + 0.02, cen.z), Vector3(cen.x, ab.position.y - 0.08, cen.z))
		qd.collision_mask = 1
		# (la ropa no se sostiene de pie sobre un mueble: tiene que colgar de algo)
		if not (nombre.contains("ropa") or nombre.contains("towel")) and not esp.intersect_ray(qd).is_empty():
			continue
		# una pared detrás: rayos a los cuatro lados desde el centro (el lado fino es el que da a la pared)
		var pegado := false
		for dir in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var media: float = (ab.size.x if dir.x != 0.0 else ab.size.z) * 0.5
			var q := PhysicsRayQueryParameters3D.create(cen, cen + dir * (media + 0.18))
			q.collision_mask = 1
			var h := esp.intersect_ray(q)
			if not h.is_empty() and absf((h.normal as Vector3).y) < 0.3:
				pegado = true
				break
		if not pegado:
			n.queue_free()
			n_q += 1
	colgados_quitados = n_q
	return n_q

func _suelo_bajo(p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3(0, -6, 0))
	q.collision_mask = 1
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	return float(h.position.y) if not h.is_empty() else p.y - 3.0

func resolver_cruces() -> void:
	if OS.get_environment("SIN_CRUCES") != "":
		return
	if sacados_muro == 0:
		sacar_de_muros()
		sacar_de_salas()
	# (el modelo de dentro de otro —envoltorio, pieza de un mueble— va con su dueño)
	var todos := _raices_glb(true)
	var lista := []
	for e in todos:
		if (e[1] as AABB).get_volume() >= 0.01:
			lista.append([e[0], e[1], e[3], e[2]])
	# los armarios-escondite de código (no son modelos): fijos, y lo que se les mete dentro sale (un reloj de pie,
	# una estantería u otro armario dentro del cuerpo del armario)
	for c in find_children("*", "Node3D", true, false):
		if c.has_meta("armario") and (c as Node3D).is_visible_in_tree():
			var abw: AABB = (c as Node3D).global_transform * AABB(Vector3(-0.8, 0.0, -0.425), Vector3(1.6, 2.5, 0.85))
			lista.append([c, abw, true, "armario_escondite"])
	# rejilla de 2 m para no comparar todo con todo; en altura, todas las franjas de 3 m que ocupa la caja (antes
	# solo la de la base: un mueble que empezaba 1 mm bajo el suelo caía en otra franja y nunca se comparaba con
	# lo que empezaba en el suelo: un armario delante de la chimenea del comedor, un globo dentro de la de la
	# biblioteca o un cofre atravesando una cortina seguían ahí)
	var rej := {}
	for i in lista.size():
		var ab: AABB = lista[i][1]
		var gy0 := int(floor((ab.position.y + 0.05) / 3.0))
		var gy1 := maxi(gy0, int(floor((ab.end.y - 0.05) / 3.0)))
		for gx in range(int(floor(ab.position.x / 2.0)), int(floor(ab.end.x / 2.0)) + 1):
			for gz in range(int(floor(ab.position.z / 2.0)), int(floor(ab.end.z / 2.0)) + 1):
				for gy in range(gy0, gy1 + 1):
					var k := Vector3i(gx, gy, gz)
					if not rej.has(k):
						rej[k] = []
					rej[k].append(i)
	# lo que sostiene algo de la historia (una nota, un objeto que se coge, algo fijo encima) no se quita
	var sitios := _sitios_historia(false)
	var protegido := {}
	var sostiene_historia := func(i: int) -> bool:
		if String(lista[i][3]) == "armario_escondite":
			return true
		if not protegido.has(i):
			var ab: AABB = lista[i][1]
			var caja := ab.grow(0.15)
			var p := false
			for st in sitios:
				var sp: Vector3 = st
				if caja.has_point(sp) or caja.has_point(sp - Vector3(0, 0.3, 0)):
					p = true
					break
			if not p:
				var idx := -1
				for t in todos.size():
					if todos[t][0] == lista[i][0]:
						idx = t
						break
				if idx >= 0:
					for jn in _jinetes(todos, idx):
						if bool(todos[jn][3]):
							p = true
							break
			protegido[i] = p
		return protegido[i]
	var es_protegido := func(i: int) -> bool:
		return bool(lista[i][2]) or sostiene_historia.call(i)
	var ver := OS.get_environment("VER_CRUCES") != ""
	var fuera := {}
	var vistos := {}
	for k in rej:
		var celda: Array = rej[k]
		for a_i in celda.size():
			for b_i in range(a_i + 1, celda.size()):
				var i: int = celda[a_i]
				var j: int = celda[b_i]
				var par := Vector2i(mini(i, j), maxi(i, j))
				if vistos.has(par) or fuera.has(i) or fuera.has(j):
					continue
				vistos[par] = true
				var a: AABB = lista[i][1]
				var b: AABB = lista[j][1]
				if not a.intersects(b):
					continue
				var inter := a.intersection(b)
				if inter.size.y < 0.12:
					continue
				# con un armario-escondite basta con que se meta un poco: sale lo otro, salvo lo que es de la
				# historia por su nombre o sostiene algo de la historia (y dos armarios no se tocan)
				var wa := String(lista[i][3]) == "armario_escondite"
				var wb := String(lista[j][3]) == "armario_escondite"
				if wa != wb:
					var otro := j if wa else i
					if wa and wb:
						continue
					if inter.size.x < 0.06 or inter.size.z < 0.06 or inter.size.y < 0.25:
						continue
					var nom_o := String(lista[otro][3])
					if not nom_o.contains("cortina") and (_fijo_por_nombre(nom_o) or sostiene_historia.call(otro)):
						if ver:
							print("CRUCE con armario sin quitar: ", nom_o, " @", inter.get_center())
						continue
					if ver:
						print("CRUCE quitado ", nom_o, " (dentro de un armario-escondite) @", inter.get_center())
					fuera[otro] = true
					continue
				elif wa and wb:
					continue
				var menor := minf(a.get_volume(), b.get_volume())
				if inter.get_volume() < menor * 0.3:
					continue
				# una banqueta o una silla metida bajo el piano, la mesa o el escritorio no es un cruce
				if _asiento_bajo_mesa(String(lista[i][3]), String(lista[j][3])) or _asiento_bajo_mesa(String(lista[j][3]), String(lista[i][3])):
					continue
				var fa: bool = es_protegido.call(i)
				var fb: bool = es_protegido.call(j)
				# una cortina de ventana que atraviesa algo que no se puede quitar (un lavabo con cosas encima): fuera
				# la cortina (las que sirven de escondite se eligen después, en salones y dormitorios)
				var ca := String(lista[i][3]).contains("cortina")
				var cb := String(lista[j][3]).contains("cortina")
				if fa and fb and ca != cb:
					fa = not ca
					fb = not cb
				if fa and fb:
					if ver:
						print("CRUCE sin quitar (los dos fijos): ", lista[i][3], " ↔ ", lista[j][3], " @", a.intersection(b).get_center())
					continue
				var quita := j if fa else (i if fb else (i if a.get_volume() < b.get_volume() else j))
				if ver:
					print("CRUCE quitado ", lista[quita][3], " (", lista[i][3], " ↔ ", lista[j][3], ") @", a.intersection(b).get_center())
				fuera[quita] = true
	# con lo que llevaba encima (si no, las fotos o las velas de un mueble quitado quedaban flotando)
	var jin := 0
	var quitar_nodos := {}
	for i in fuera:
		quitar_nodos[lista[i][0]] = true
		var idx := -1
		for t in todos.size():
			if todos[t][0] == lista[i][0]:
				idx = t
				break
		if idx >= 0:
			for j in _jinetes(todos, idx):
				if not bool(todos[j][3]) and not quitar_nodos.has(todos[j][0]):
					quitar_nodos[todos[j][0]] = true
					jin += 1
	for nd in quitar_nodos:
		var n: Node3D = nd
		if not is_instance_valid(n):
			continue
		var raiz: Node = n
		if n.get_parent() is RigidBody3D:
			raiz = n.get_parent()
		raiz.queue_free()
	cruces_quitados += fuera.size()
	print("ZAREK cruces resueltos: %d muebles quitados (y %d cosas que tenían encima)" % [cruces_quitados, jin])

static func _asiento_bajo_mesa(asiento: String, mesa: String) -> bool:
	var a := asiento.to_lower()
	var b := mesa.to_lower()
	var es_asiento := a.contains("stool") or a.contains("chair") or a.contains("bench") or a.contains("banqueta")
	var es_mesa := b.contains("piano") or b.contains("table") or b.contains("desk") or b.contains("escritorio") or b.contains("secreter") or b.contains("tocador")
	return es_asiento and es_mesa and not b.contains("chair")

## Lo que tiene física y quedó dentro de algo sólido (objetos en las baldas de un mueble macizo, cosas a las que
## `dar_choque` dejó dentro de una caja nueva): al despertarse salían disparados a 20-25 m/s, se rompían y el
## ruido enfurecía a la madre nada más empezar la partida. Se quedan quietos en su sitio, como adorno.
var encajados := 0
func congelar_encajados() -> int:
	var esp := get_world_3d().direct_space_state
	var q := PhysicsPointQueryParameters3D.new()
	q.collision_mask = 1
	var n := 0
	for c in find_children("*", "RigidBody3D", true, false):
		var rb := c as RigidBody3D
		if rb.freeze or not (rb is ZarekObjetoFisico or rb is ZarekBotella):
			continue
		var centro := rb.global_position
		for cs in rb.get_children():
			if cs is CollisionShape3D:
				centro = (cs as CollisionShape3D).global_position
				break
		q.position = centro
		q.exclude = [rb.get_rid()]
		for h in esp.intersect_point(q, 4):
			if h.collider is StaticBody3D:
				rb.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
				rb.freeze = true
				n += 1
				break
	encajados += n
	return n

## Las cajas de los muebles que guarda ZarekTerror._cajas_muebles (para buscar sitios libres) se calcularon antes
## de sacar muebles de los muros y quitar los cruzados: se vuelven a calcular la próxima vez que se pidan.
func olvidar_cajas() -> void:
	for k in ["cajas_muebles", "cajas_vistos"]:
		if has_meta(k):
			remove_meta(k)

## Caja de las mallas de un modelo en su propio espacio (sin contar su transformación), aunque no esté en el árbol.
func _caja_local(n: Node3D) -> AABB:
	var ab := AABB()
	var primero := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		var t := Transform3D.IDENTITY
		var q: Node = m3
		while q and q != n:
			t = (q as Node3D).transform * t
			q = q.get_parent()
		var b := t * m3.get_aabb()
		ab = b if primero else ab.merge(b)
		primero = false
	return ab

func _caja_mallas(n: Node3D) -> AABB:
	var ab := AABB()
	var primero := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if _sombra_mat != null and (mi as MeshInstance3D).material_override == _sombra_mat:
			continue
		# lo que se ha puesto encima de una mesa (mantel, platos, copas) no cuenta: la caja es la de la mesa
		if mi.has_meta("vestido"):
			continue
		var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		ab = b if primero else ab.merge(b)
		primero = false
	return ab

## Las mesitas con objetos que se cogen (pilas, llaves, tablones, bengalas) se eligieron antes del decorado: si
## quedaron metidas en una cama, un escritorio o un armario, se mueven al hueco libre más cercano de la misma sala.
func recolocar_mesitas() -> void:
	var cajas := ZarekTerror._cajas_muebles(self)
	var movidas := 0
	for pk in pickups:
		var n := pk.node as Node3D
		if n == null or not is_instance_valid(n):
			continue
		var ex: Array[RID] = []
		for co in n.find_children("*", "CollisionObject3D", true, false):
			ex.append((co as CollisionObject3D).get_rid())
		var p0 := n.global_position
		var sala := room_at(p0 + Vector3(0, 0.5, 0))
		var libre := func(p: Vector3) -> bool:
			if room_at(p + Vector3(0, 0.5, 0)) != sala:
				return false
			var hu := Rect2(p.x - 0.42, p.z - 0.42, 0.84, 0.84)
			for c in cajas:
				var b: AABB = c
				if b.end.y < p.y + 0.06 or b.position.y > p.y + 1.3:
					continue
				if hu.intersects(Rect2(b.position.x, b.position.z, b.size.x, b.size.z)):
					return false
			# nunca en medio de un camino entre puertas (la jugadora se atascaba con ellas)
			if en_paso(p, 0.32):
				return false
			return not ZarekTerror._choca_caja(self, p, 0.6, ex)
		if libre.call(p0):
			cajas.append(AABB(p0 - Vector3(0.3, 0, 0.3), Vector3(0.6, 0.9, 0.6)))
			continue
		var nuevo := Vector3.INF
		for paso in range(1, 21):
			var rr := paso * 0.25
			for k in 16:
				var a := TAU * k / 16.0 + paso * 0.4
				var q := p0 + Vector3(cos(a) * rr, 0, sin(a) * rr)
				if door_near(q, 1.2).is_empty() and not _huella_en_escalera(q, Vector3(1.2, 0.2, 1.2), 0.0) and libre.call(q):
					nuevo = q
					break
			if nuevo != Vector3.INF:
				break
		if nuevo != Vector3.INF:
			n.global_position = nuevo
			pk.pos = nuevo
			cajas.append(AABB(nuevo - Vector3(0.3, 0, 0.3), Vector3(0.6, 0.9, 0.6)))
			movidas += 1
	print("ZAREK mesitas recolocadas: ", movidas, " de ", pickups.size())

## Baja hasta su apoyo los objetos que quedaron flotando (p. ej. cosas de una mesa que no se pudo poner) y pega a la
## pared los cuadros y espejos separados; quita los cuadros que no tienen pared detrás. Devuelve cuántos tocó.
func asentar(fase := 0) -> Dictionary:
	var esp := get_world_3d().direct_space_state
	var hr := house_rect.grow(1.0)
	var bajados := 0
	var pegados := 0
	var quitados := 0
	for c in find_children("*", "Node3D", true, false):
		var n := c as Node3D
		if not is_instance_valid(n) or n.is_queued_for_deletion():
			continue
		var es_glb := n.scene_file_path != ""
		var es_rb := n is RigidBody3D
		if not (es_glb or es_rb) or (es_glb and n.get_parent() is RigidBody3D):
			continue
		# fase 1: primero los muebles con física; fase 2: lo de encima, ya con la física al día
		if (fase == 1 and not es_rb) or (fase == 2 and es_rb):
			continue
		# (las salas del sótano —calderas, cava, capilla— salen fuera de la planta de la casa: ahí solo se saca lo
		# hundido en el suelo; lo que cuelga, como los candados de las cadenas de la madre, se deja como está)
		var fuera_planta := not hr.has_point(Vector2(n.global_position.x, n.global_position.z))
		if fuera_planta and not (n.global_position.y < -1.0 and inside_house(n.global_position + Vector3(0, 0.6, 0))):
			continue
		# lo que cuelga a propósito (canales y cuerpos de los ganchos del matadero y la despensa) no se baja al suelo
		if n.has_meta("colgado"):
			continue
		var nombre := n.scene_file_path.get_file().to_lower()
		if es_rb and n.get_child_count() > 0:
			nombre = n.get_child(0).scene_file_path.get_file().to_lower()
		var ab := _caja_mallas(n)
		if ab.size == Vector3.ZERO:
			continue
		var ex: Array[RID] = []
		for co in n.find_children("*", "CollisionObject3D", true, false):
			ex.append((co as CollisionObject3D).get_rid())
		if es_rb:
			ex.append((n as RigidBody3D).get_rid())
		var colgado := false
		for k in COLGADOS:
			if nombre.contains(k):
				colgado = true
		# ropa «colgada» que no tiene ni pared ni percha al lado: estaba flotando, cae
		if colgado and nombre.begins_with("ropa_") and not _pegado_a_pared(ab, ex, esp) and _caja_cerca_percha(ab) == false:
			colgado = false
		if colgado:
			if fuera_planta or not (nombre.contains("frame") or nombre.contains("picture") or nombre.contains("mirror") or nombre.contains("portrait") or nombre.contains("biblical")):
				continue
			if nombre.contains("bed"):
				continue
			# el cuadro mira hacia su +Z: detrás (−Z) tiene que estar la pared
			var centro := ab.get_center()
			var mejor := 99.0
			var dir_mejor := Vector3.ZERO
			for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
				var q := PhysicsRayQueryParameters3D.create(centro, centro + d * 1.3)
				q.exclude = ex
				q.collision_mask = 1
				var h := esp.intersect_ray(q)
				if h and centro.distance_to(h.position) < mejor:
					mejor = centro.distance_to(h.position)
					dir_mejor = d
			var grosor := (ab.size.x if absf(dir_mejor.x) > 0.5 else ab.size.z) * 0.5
			if mejor > 1.25:
				n.queue_free()
				quitados += 1
			elif mejor - grosor > 0.035:
				n.global_position += dir_mejor * (mejor - grosor - 0.012)
				pegados += 1
			continue
		# objetos apoyados: lo de debajo tiene que estar a menos de 3 cm
		var hueco := 99.0
		for pt in [ab.get_center(), ab.position + Vector3(ab.size.x * 0.3, 0, ab.size.z * 0.3), ab.position + Vector3(ab.size.x * 0.7, 0, ab.size.z * 0.7)]:
			var desde := Vector3(pt.x, ab.position.y + 0.04, pt.z)
			var q := PhysicsRayQueryParameters3D.create(desde, desde - Vector3(0, 2.7, 0))
			q.exclude = ex
			var h := esp.intersect_ray(q)
			if h:
				hueco = minf(hueco, ab.position.y - h.position.y)
		# más de 95 cm sin nada debajo: si está pegado a una pared es un aplique o una repisa (se deja);
		# si no, se quedó flotando (el mueble que lo sostenía no cupo) y baja a lo que haya debajo
		var de_pared := false
		for k2 in ["aplique", "sconce", "clock", "shel", "frame", "picture", "mirror", "head", "trophy", "mosquete", "rifle", "sword", "hanger", "rack", "hook", "gancho", "cortina", "curtain", "lamp", "luz_", "bombilla", "chandelier", "candle_wall", "wall"]:
			if nombre.contains(k2):
				de_pared = true
		if fuera_planta and hueco != 99.0:
			continue
		if hueco >= 0.95 and hueco < 2.6 and not (de_pared and _pegado_a_pared(ab, ex, esp)):
			n.global_position.y -= hueco - 0.003
			bajados += 1
		elif hueco > 0.03 and hueco < 0.95:
			n.global_position.y -= hueco - 0.003
			bajados += 1
		elif hueco == 99.0:
			# hundido en el suelo: el rayo empezaba por debajo; se mira desde más arriba
			var desde2 := Vector3(ab.get_center().x, ab.position.y + 0.45, ab.get_center().z)
			var q2 := PhysicsRayQueryParameters3D.create(desde2, desde2 - Vector3(0, 0.6, 0))
			q2.exclude = ex
			q2.collision_mask = 1
			var h2 := esp.intersect_ray(q2)
			if h2 and h2.position.y > ab.position.y + 0.02 and h2.position.y - ab.position.y < 0.3:
				n.global_position.y += h2.position.y - ab.position.y + 0.002
				bajados += 1
			else:
				# muy hundido (la pala de la sala de calderas tiene el origen en medio del mango y quedaba medio
				# metro bajo el suelo): se busca el suelo de la sala desde más arriba y se sube si lo hundido es
				# menos de dos tercios de lo que mide
				var id_s := room_at(Vector3(ab.get_center().x, ab.position.y + minf(ab.size.y, 1.2), ab.get_center().z))
				if id_s >= 0 and not (String(rooms[id_s].type) in ["agua", "tunel", "roca"]):
					var suelo := float(rooms[id_s].y)
					var hundido := suelo - ab.position.y
					if hundido > 0.04 and hundido < ab.size.y * 0.66:
						var desde3 := Vector3(ab.get_center().x, suelo + 0.5, ab.get_center().z)
						var q3 := PhysicsRayQueryParameters3D.create(desde3, desde3 - Vector3(0, 0.7, 0))
						q3.exclude = ex
						q3.collision_mask = 1
						var h3 := esp.intersect_ray(q3)
						if h3 and absf(h3.position.y - suelo) < 0.12:
							n.global_position.y += h3.position.y - ab.position.y + 0.002
							bajados += 1
	print("ZAREK asentar: bajados %d, cuadros pegados %d, quitados %d" % [bajados, pegados, quitados])
	return {"bajados": bajados, "pegados": pegados, "quitados": quitados}

## ¿Tiene una pared justo detrás (a menos de 25 cm de su caja) en alguna de las cuatro direcciones?
func _pegado_a_pared(ab: AABB, ex: Array[RID], esp: PhysicsDirectSpaceState3D) -> bool:
	var c := ab.get_center()
	for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var medio := (ab.size.x if absf(d.x) > 0.5 else ab.size.z) * 0.5
		var q := PhysicsRayQueryParameters3D.create(c, c + d * (medio + 0.25))
		q.exclude = ex
		q.collision_mask = 1
		if esp.intersect_ray(q):
			return true
	return false

## ¿Hay una percha, un perchero o un gancho justo encima o al lado?
func _caja_cerca_percha(ab: AABB) -> bool:
	for c in find_children("*", "Node3D", true, false):
		var n := c as Node3D
		var f := n.scene_file_path.get_file().to_lower()
		if f == "" or not (f.contains("rack") or f.contains("hanger") or f.contains("hook") or f.contains("percha") or f.contains("wardrobe")):
			continue
		if ab.grow(0.35).has_point(n.global_position) or ab.grow(0.35).intersects(_caja_mallas(n)):
			return true
	return false

## Al final, con todo ya quieto: lo que se haya hundido en el suelo por la física vuelve a la superficie.
## Las mesas pequeñas, mesitas y mesillas dejan de tener física y pasan a ser muebles quietos (con su choque, que les
## da dar_choque, y en los caminos de Damián). Con física, al pasar Sofía las empujaba (o la madre las lanzaba) y lo
## que tenían encima —velas, teles, fotos, el objeto de la noche— se quedaba flotando donde estaba la mesa.
func mesas_quietas() -> int:
	var n_q := 0
	for c in _house.get_children():
		var rb := c as RigidBody3D
		if rb == null or not (rb is ZarekObjetoFisico):
			continue
		# el modelo (a veces dentro de un envoltorio que lo endereza: antes esos no se encontraban y seguían con física)
		var glb: Node3D = null
		var nm := ""
		for h in rb.get_children():
			if not (h is Node3D) or h is CollisionShape3D:
				continue
			var hn := h as Node3D
			var ruta := hn.scene_file_path
			if not ruta.ends_with(".glb"):
				for dd in hn.find_children("*", "Node3D", true, false):
					if (dd as Node3D).scene_file_path.ends_with(".glb"):
						ruta = (dd as Node3D).scene_file_path
						break
			if ruta.ends_with(".glb"):
				glb = hn
				nm = ruta.get_file().get_basename().to_lower()
				break
		if glb == null:
			continue
		if not (nm.contains("table") or nm.contains("nightstand")):
			continue
		var xf := glb.global_transform
		rb.remove_child(glb)
		_house.add_child(glb)
		glb.global_transform = xf
		rb.queue_free()
		n_q += 1
	return n_q

func sacar_hundidos() -> int:
	var esp := get_world_3d().direct_space_state
	var n_out := 0
	for c in find_children("*", "RigidBody3D", true, false):
		var rb := c as RigidBody3D
		var ab := _caja_mallas(rb)
		if ab.size == Vector3.ZERO:
			continue
		var desde := Vector3(ab.get_center().x, ab.position.y + 0.45, ab.get_center().z)
		var q := PhysicsRayQueryParameters3D.create(desde, desde - Vector3(0, 0.6, 0))
		q.exclude = [rb.get_rid()]
		q.collision_mask = 1
		var h := esp.intersect_ray(q)
		if h and h.position.y > ab.position.y + 0.025 and h.position.y - ab.position.y < 0.3:
			rb.global_position.y += h.position.y - ab.position.y + 0.003
			rb.linear_velocity = Vector3.ZERO
			rb.sleeping = true
			n_out += 1
	return n_out

# ---------------- navegación de Elena ----------------
func bake_nav() -> void:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nm.cell_size = 0.25
	nm.cell_height = 0.25
	nm.agent_height = 1.7
	nm.agent_radius = 0.4
	nm.agent_max_climb = 0.3  # lo mismo que sube Sofía (0,36): antes 0,5 y la ruta pasaba por encima de camas y laterales de escaleras
	nm.geometry_collision_mask = 1
	nm.agent_max_slope = 45.0
	# partición monótona: con la de cuencas (la de Godot por defecto), junto a la escalera de servicio salían
	# polígonos que unían la planta baja con la de arriba por el aire (Damián cruzaba el hueco y el jugador de
	# pruebas se quedaba atascado); la de capas daba aún más. NAV_PARTICION=cuencas|capas para comparar
	# (tests/nav_img.tscn y /tmp/mixtos.py de la sesión los cuentan).
	nm.sample_partition_type = NavigationMesh.SAMPLE_PARTITION_MONOTONE
	if OS.get_environment("NAV_PARTICION") == "capas":
		nm.sample_partition_type = NavigationMesh.SAMPLE_PARTITION_LAYERS
	elif OS.get_environment("NAV_PARTICION") == "cuencas":
		nm.sample_partition_type = NavigationMesh.SAMPLE_PARTITION_WATERSHED
	nm.filter_baking_aabb = AABB(Vector3(house_rect.position.x - 32, lvl_y(-1) - 1.0, house_rect.position.y - 6),
		Vector3(house_rect.size.x + 64, lvl_y(2) + 4.0 - (lvl_y(-1) - 1.0), house_rect.size.y + 34))  # hasta el ático incluido
	nav_region.navigation_mesh = nm
	# escaleras de mano, trampillas y pasadizos son «pasos» para Sofía: Damián también los usa (enlaces de navegación)
	for pt in portals:
		if pt.get("solo_sofia", false):
			continue
		var lk := NavigationLink3D.new()
		lk.bidirectional = false
		lk.start_position = pt.pos
		lk.end_position = pt.to
		add_child(lk)
	nav_region.bake_finished.connect(func():
		nav_ready = true
		NavigationServer3D.map_force_update(get_world_3d().navigation_map)
		print("ZAREK: navmesh polígonos ", nav_region.navigation_mesh.get_polygon_count()))
	nav_region.bake_navigation_mesh(true)

## Otra vez la misma navmesh (sin volver a poner los enlaces de las escaleras de mano y pasadizos).
func rehornear() -> void:
	nav_ready = false
	nav_region.bake_navigation_mesh(true)

## Tras hornear: si una sala con puerta se ha quedado sin camino desde el vestíbulo (algo puesto al azar —una
## silla tirada, una caja apilada— tapa el paso de su puerta: pasaba con el escondite de Damián niño, en el
## ático, una de cada tres casas), se quita lo suelto que estorba delante de sus puertas. Devuelve si quitó algo
## (entonces hay que volver a hornear). SIN_CURAR=1 lo desactiva.
var caminos_curados := 0
func curar_caminos() -> bool:
	if OS.get_environment("SIN_CURAR") != "":
		return false
	var mapa := get_world_3d().navigation_map
	var ref := _ref_caminos(mapa)
	var raices := _raices_glb(true)
	var sitios := _sitios_historia(false)
	var quitar := {}
	for r in rooms:
		if String(r.type) in ["jardin", "tunel", "roca", "agua"]:
			continue
		var rc: Rect2 = r.rect
		var puertas := []
		for d in doors:
			var dp: Vector3 = d.pos
			if absf(dp.y - float(r.y)) < 1.0 and rc.grow(0.6).has_point(Vector2(dp.x, dp.z)):
				puertas.append(d)
		if puertas.is_empty():
			continue
		# la sala tiene camino si se llega a alguno de sus puntos andables (una bolsa junto al hueco de una
		# escalera no cuenta como sala sin camino)
		var puntos := _puntos_andables(mapa, r)
		if puntos.is_empty():
			continue
		var llega := false
		for c in puntos:
			var ruta := _ruta(mapa, ref, c)
			if ruta.size() > 0 and ruta[ruta.size() - 1].distance_to(c) <= 1.5:
				llega = true
				break
		if OS.get_environment("VER_CURAR") != "":
			print("CURAR ", r.name, " puntos ", puntos.size(), " llega ", llega)
		if llega:
			continue
		for d in puertas:
			var dp: Vector3 = d.pos
			var media := float(d.get("gap", 1.2)) * 0.5 + 0.45
			var zona := Rect2(dp.x - media, dp.z - 1.5, media * 2.0, 3.0) if bool(d.get("horiz", true)) else Rect2(dp.x - 1.5, dp.z - media, 3.0, media * 2.0)
			for e in raices:
				var ab: AABB = e[1]
				if bool(e[3]) or ab.position.y > dp.y + 1.2 or ab.end.y < dp.y + 0.2:
					continue
				if not zona.intersects(Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z)):
					continue
				var lleva_historia := false
				for st in sitios:
					if ab.grow(0.15).has_point(st):
						lleva_historia = true
						break
				if not lleva_historia:
					quitar[e[0]] = String(r.name)
	for nd in quitar:
		var n: Node3D = nd
		if not is_instance_valid(n):
			continue
		print("ZAREK camino curado: quitado ", n.scene_file_path.get_file(), " delante de la puerta de ", quitar[nd])
		(n.get_parent() if n.get_parent() is RigidBody3D else n).queue_free()
	caminos_curados += quitar.size()
	return not quitar.is_empty()

## Punto de partida para la cura de caminos: el punto andable de la entrada desde el que se llega a más salas.
## (Con la casa a tamaño real, el centro del vestíbulo cae debajo de la gran escalera, dentro de la alacena cerrada:
## desde ahí no se llegaba a ninguna sala y la cura quitaba muebles delante de las puertas de casi toda la casa —el
## piano del salón, la cocina económica, el escritorio del estudio—.)
var caminos_ref_salas := Vector2i.ZERO
func _ref_caminos(mapa: RID) -> Vector3:
	var cands: Array[Vector3] = []
	for nombre in ["Recibidor", "Vestíbulo y gran escalera", "Pasillo principal", "Galería de retratos"]:
		var s := _sala_por_nombre(nombre)
		if s.is_empty():
			continue
		var pts := _puntos_andables(mapa, s)
		for k in mini(pts.size(), 4):
			cands.append(pts[k])
	if cands.is_empty():
		return NavigationServer3D.map_get_closest_point(mapa, start_pos)
	var objetivos: Array[Vector3] = []
	for r in rooms:
		if String(r.type) in ["jardin", "tunel", "roca", "agua"]:
			continue
		var q := _punto_andable(mapa, r)
		if q != Vector3.INF:
			objetivos.append(q)
	var mejor: Vector3 = cands[0]
	var mejor_n := -1
	for c in cands:
		var n := 0
		for o in objetivos:
			var ruta := _ruta(mapa, c, o)
			if ruta.size() > 0 and ruta[ruta.size() - 1].distance_to(o) <= 1.5:
				n += 1
		if n > mejor_n:
			mejor_n = n
			mejor = c
		if n >= objetivos.size():
			break
	caminos_ref_salas = Vector2i(mejor_n, objetivos.size())
	print("ZAREK cura de caminos: desde la entrada se llega a %d de %d salas" % [mejor_n, objetivos.size()])
	return mejor

## Los puntos andables de la sala (de una rejilla de 3 × 3), sin repetir.
func _puntos_andables(mapa: RID, r: Dictionary) -> Array[Vector3]:
	var rc: Rect2 = r.rect
	var y := float(r.y)
	var out: Array[Vector3] = []
	for fx in [0.5, 0.25, 0.75]:
		for fz in [0.5, 0.25, 0.75]:
			var c := NavigationServer3D.map_get_closest_point(mapa, Vector3(rc.position.x + rc.size.x * fx, y, rc.position.y + rc.size.y * fz))
			if absf(c.y - y) < 0.7 and rc.grow(0.2).has_point(Vector2(c.x, c.z)) and room_at(c + Vector3(0, 0.5, 0)) == int(r.id):
				var nuevo := true
				for o in out:
					if o.distance_to(c) < 0.5:
						nuevo = false
				if nuevo:
					out.append(c)
	return out

## El servidor de navegación ya tiene la casa: un punto andable del vestíbulo cae en el vestíbulo.
func mapa_listo() -> bool:
	var vest := _sala_por_nombre("Vestíbulo y gran escalera")
	if vest.is_empty():
		return true
	return _punto_andable(get_world_3d().navigation_map, vest) != Vector3.INF

## Un punto andable dentro de la sala (el más cercano a su centro, o a otros puntos si el centro tiene un mueble).
func _punto_andable(mapa: RID, r: Dictionary) -> Vector3:
	var rc: Rect2 = r.rect
	var y := float(r.y)
	for fx in [0.5, 0.3, 0.7]:
		for fz in [0.5, 0.3, 0.7]:
			var q := Vector3(rc.position.x + rc.size.x * fx, y, rc.position.y + rc.size.y * fz)
			var c := NavigationServer3D.map_get_closest_point(mapa, q)
			if absf(c.y - y) < 0.7 and rc.grow(0.2).has_point(Vector2(c.x, c.z)) and room_at(c + Vector3(0, 0.5, 0)) == int(r.id):
				return c
	return Vector3.INF

var _nav_forzado := false
var _q_ruta: NavigationPathQueryParameters3D
var _r_ruta: NavigationPathQueryResult3D

## Ruta por la navmesh sin el tope de 4096 polígonos de Godot (con él, las rutas que cruzan media casa —al
## ático, al ala de servicio— se cortaban según cómo quedaran los muebles).
func _ruta(map: RID, from: Vector3, to: Vector3) -> PackedVector3Array:
	if _q_ruta == null:
		_q_ruta = NavigationPathQueryParameters3D.new()
		_r_ruta = NavigationPathQueryResult3D.new()
		_q_ruta.path_search_max_polygons = 0
		_q_ruta.path_postprocessing = NavigationPathQueryParameters3D.PATH_POSTPROCESSING_CORRIDORFUNNEL
	_q_ruta.map = map
	_q_ruta.start_position = from
	_q_ruta.target_position = to
	NavigationServer3D.query_path(_q_ruta, _r_ruta)
	return _r_ruta.path
func path(from: Vector3, to: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if not nav_ready:
		out.append(to)
		return out
	var map := get_world_3d().navigation_map
	var pts := _ruta(map, from, to)
	if pts.is_empty() and not _nav_forzado:
		# el mapa aún no tenía los polígonos (se montan en otro hilo): se fuerza una vez
		_nav_forzado = true
		NavigationServer3D.map_force_update(map)
		pts = _ruta(map, from, to)
	for p in pts:
		out.append(p)
	if out.size() > 0:
		out.remove_at(0)
	return out

func random_floor(far_from := Vector3(-9999, 0, -9999), min_dist := 0.0, exclude_room := -1, level := -99) -> Vector3:
	for i in 300:
		var r: Dictionary = rooms[_rng.randi_range(0, rooms.size() - 1)]
		if r.type in ["jardin", "agua", "roca"] or r.id == exclude_room:
			continue
		if level != -99 and r.level != level:
			continue
		var rect: Rect2 = r.rect
		var p := Vector3(_rng.randf_range(rect.position.x + 1.0, rect.end.x - 1.0), r.y, _rng.randf_range(rect.position.y + 1.0, rect.end.y - 1.0))
		if p.distance_to(far_from) >= min_dist:
			if nav_ready and i < 250:
				# que sea suelo pisable de esa planta (no el hueco de dentro de un mueble: el camino acabaría en otra)
				var q := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, p + Vector3(0, 0.3, 0))
				if q == Vector3.ZERO or absf(q.y - p.y) > 0.8 or Vector2(q.x - p.x, q.z - p.z).length() > 1.2:
					continue
				return Vector3(q.x, p.y, q.z)
			return p
	return front_door + Vector3(0, 0, -4)

func _process(delta: float) -> void:
	if _luz_atico:
		var tt := Time.get_ticks_msec() / 1000.0
		_luz_atico.light_energy = 0.9 + 0.5 * sin(tt * 7.3) * sin(tt * 2.1) + (0.6 if fmod(tt, 9.0) < 0.15 else 0.0)
	if _luz_farola:
		var tf := Time.get_ticks_msec() / 1000.0
		_luz_farola.light_energy = 1.0 + 0.25 * sin(tf * 11.0) * sin(tf * 3.7) - (0.9 if fmod(tf, 6.3) < 0.12 else 0.0)
	for d in doors:
		if absf(d.ang - d.target) > 0.001 or absf(float(d.get("vel", 0.0))) > 0.001:
			# muelle amortiguado: la hoja pesa, arranca despacio y se asienta con un leve vaivén
			var k: float = float(d.get("rigidez", 9.0))
			var fr: float = float(d.get("freno", 5.2))
			var v: float = float(d.get("vel", 0.0))
			v += ((d.target - d.ang) * k - v * fr) * delta
			v = clampf(v, -8.0, 8.0)
			d["vel"] = v
			d.ang += v * delta
			d.ang = clampf(d.ang, -PUERTA_ABIERTA - 0.15, PUERTA_ABIERTA + 0.15)
			# casi abierta del todo y alguien entre la hoja y la pared: se para contra él (antes lo metía en el muro).
			# Antes de eso no se para (si alguien abre hacia sí con un mueble detrás, la puerta quedaba a medias
			# tapando el paso).
			if absf(v) > 0.05 and _empujar_con_hojas(d, v) and absf(float(d.ang)) > 1.9 and absf(float(d.target)) > absf(float(d.ang)):
				d.target = d.ang
				d["vel"] = 0.0
				v = 0.0
			if absf(d.ang - d.target) < 0.002 and absf(v) < 0.01:
				d.ang = d.target
				d["vel"] = 0.0
			d.pivot.rotation.y = d.base + d.ang
			if d.has("cadenas") and is_instance_valid(d.cadenas):
				# abierta (con la llave o por Damián): las cadenas ya no están
				if not d.locked or absf(d.ang) > 0.15:
					(d.cadenas as Node3D).queue_free()
					d.erase("cadenas")
			if d.has("pivot2"):
				d.pivot2.rotation.y = d.base2 - d.ang
	var t := Time.get_ticks_msec() / 1000.0
	for s in seals:
		if not s.taken:
			s.node.rotation.y = t * 0.8
	for i in fires.size():
		var l: OmniLight3D = fires[i]
		l.light_energy = l.get_meta("e") * (0.8 + 0.2 * sin(t * 11.0 + i * 1.7) * sin(t * 6.3 + i))
	for l in lamps:
		if l.on and not l.broken and l.modo == "parpadea" and l.flicker <= 0.0:
			_parpadeo(l, delta)
			continue
		if l.on and not l.broken and l.flicker > 0.0:
			l.flicker -= delta
			var k := 0.15 if randf() < 0.5 else 1.0
			l.light.light_energy = l.base * k
			_brillo(l, k)
			if l.has("halo") and is_instance_valid(l.halo):
				(l.halo as MeshInstance3D).visible = k > 0.5
			if l.flicker <= 0.0:
				l.light.light_energy = l.base
	if swing:
		swing.rotation.x = sin(t * 1.3) * 0.35
	if has_meta("car"):
		var car: Node3D = get_meta("car")
		car.get_node("intermitentes").visible = fmod(t, 1.0) < 0.5
