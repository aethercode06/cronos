extends Node3D
## GREYWOOD: The Hollow House — recorrido de la casa y del terreno (primera fase: sin enemigos).
## La casa sale del plano 3D aprobado (greywood_plano_3d.html): sus mallas se exportan a modelos/*.glb y los datos
## (muros, suelos, rampas de las escaleras, muebles, barandillas, columnas, árboles…) a datos.json. Aquí se le ponen
## materiales de verdad (revoque gris envejecido, pizarra, piedra, madera vieja), los choques, el bosque por trozos,
## la niebla, la luz de anochecer y la linterna.

const D := "res://greywood/"
const TX := "res://zarek/texturas/"

var datos: Dictionary = {}
var player: AetherPlayerFP
var touch: AetherTouchFP
var flash: SpotLight3D
var cuerpo: StaticBody3D
var mats := {}
var ui: CanvasLayer
var lbl_sala: Label
var lbl_info: Label
var _t_sala := 0.0
var autotest := false

func _ready() -> void:
	autotest = OS.get_cmdline_user_args().has("--autotest") or OS.get_environment("GW_TEST") != ""
	_inputs()
	datos = JSON.parse_string(FileAccess.get_file_as_string(D + "datos.json"))
	_entorno()
	cuerpo = StaticBody3D.new()
	cuerpo.name = "Choques"
	add_child(cuerpo)
	for g in ["casa", "muebles", "terreno", "veg"]:
		_cargar(g)
	_suelo_bosque()
	_hiedra()
	_instancias()
	_choques()
	_jugador()
	_ui()
	if OS.get_environment("GW_FOTOS") != "":
		_fotos(OS.get_environment("GW_FOTOS"))
		return
	if autotest:
		print("GREYWOOD cargada · choques %d · instancias %d" % [cuerpo.get_child_count(), _n_inst])
		_prueba()

## Prueba sin pantalla: pone al jugador en varios sitios (fuera, cada planta, el sótano, las cámaras) y mira que se
## quede de pie en el suelo y que la sala sea la esperada; luego le hace subir la escalera principal andando.
func _prueba() -> void:
	var sitios := [["fuera", Vector3(2, 0.3, 49), 0.0], ["vestíbulo", Vector3(-0.5, 1.2, 7.0), 0.8], ["salón", Vector3(-7.5, 1.2, 5.0), 0.8],
		["segunda planta", Vector3(2.2, 4.8, 6.0), 4.4], ["tercera planta", Vector3(2.2, 8.3, -3.0), 7.9], ["sótano", Vector3(-0.5, -2.2, -3.0), -2.6],
		["cámaras", Vector3(-0.5, -7.6, -20.0), -8.0], ["porche", Vector3(8, 1.2, 10.5), 0.8]]
	for s in sitios:
		player.global_position = s[1]
		player.velocity = Vector3.ZERO
		for i in 40:
			await get_tree().physics_frame
		var y := player.global_position.y
		print("GW sitio %s: y %.2f (esperada %.2f) · %s %s" % [s[0], y, s[2], _donde(player.global_position), "OK" if absf(y - float(s[2])) < 0.3 else "MAL"])
	# subir la escalera principal: del vestíbulo al pie del primer tramo y por los dos tramos hasta arriba
	player.global_position = Vector3(-2.6, 1.0, 3.2)
	for i in 20:
		await get_tree().physics_frame
	var ruta := [Vector3(-3.1, 0, 1.4), Vector3(-3.1, 0, -3.6), Vector3(-2.0, 0, -4.15), Vector3(2.4, 0, -4.0), Vector3(2.4, 0, 0.0)]
	for obj in ruta:
		for i in 260:
			var d: Vector3 = obj - player.global_position
			d.y = 0
			if d.length() < 0.3:
				break
			var dir := d.normalized()
			player.set_look(atan2(-dir.x, -dir.z), 0.0)
			player.move_override = Vector2(0, -1)
			await get_tree().physics_frame
		print("GW escalera: llega a %s · y %.2f" % [str(player.global_position.snapped(Vector3.ONE * 0.1)), player.global_position.y])
	player.move_override = Vector2.ZERO
	var arriba := player.global_position.y > 4.2
	# bajar al sótano, cruzar el pasadizo de la estantería y bajar la escalera antigua hasta el sello
	player.global_position = Vector3(4.5, 1.0, -0.5)
	for i in 20:
		await get_tree().physics_frame
	var abajo := await _andar([Vector3(4.5, 0, -6.9), Vector3(1.0, 0, -7.6), Vector3(-0.5, 0, -8.6), Vector3(-0.5, 0, -11.0), Vector3(-0.5, 0, -18.6), Vector3(-0.5, 0, -26.0), Vector3(-0.5, 0, -33.5)])
	var ok_sello := player.global_position.y < -7.5 and player.global_position.z < -31.0
	print("GREYWOOD OK" if arriba and ok_sello else "GREYWOOD MAL: escalera %s · sello %s" % [arriba, ok_sello])
	get_tree().quit()

# ---------------------------------------------------------------- materiales
func _pbr(carpeta: String, escala: float, tinte: Color, rough := 1.0, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var base := TX + carpeta + "/"
	if ResourceLoader.exists(base + "color.jpg"):
		m.albedo_texture = load(base + "color.jpg")
	if ResourceLoader.exists(base + "normal.jpg"):
		m.normal_enabled = true
		m.normal_texture = load(base + "normal.jpg")
		m.normal_scale = 0.8
	if ResourceLoader.exists(base + "rough.jpg"):
		m.roughness_texture = load(base + "rough.jpg")
	m.albedo_color = tinte
	m.roughness = rough
	m.metallic = metal
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / escala
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _liso(c: Color, rough := 1.0, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _recorte(tex: String, tinte: Color, corte := 0.45) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(tex)
	m.albedo_color = tinte
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = corte
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	return m

func material(clave: String) -> Material:
	if mats.has(clave):
		return mats[clave]
	var gris_muro := Color(0.52, 0.52, 0.5)
	var m: Material
	match clave:
		"muroExt", "muroEsc", "muroGab":
			m = _pbr("Plaster007", 3.0, Color(0.4, 0.4, 0.39))
		"muroInt":
			m = _pbr("Plaster007", 2.6, Color(0.6, 0.58, 0.54))
		"muroSot":
			m = _pbr("Rock022", 2.4, Color(0.62, 0.62, 0.6))
		"roca":
			m = _pbr("Rock030", 3.0, Color(0.62, 0.6, 0.58))
		"hormigon":
			m = _pbr("Plaster007", 2.5, Color(0.42, 0.42, 0.41))
		"piedra", "ladrillo":
			m = _pbr("Rock022", 1.8, Color(0.55, 0.55, 0.54))
		"moldura", "balaustre":
			m = _pbr("Plaster007", 1.4, Color(0.66, 0.66, 0.63))
		"techo":
			m = _pbr("RoofingTiles013A", 2.2, Color(0.78, 0.78, 0.8), 0.9)
		"madera", "tabla", "contraventana":
			m = _pbr("Planks037A", 1.6, Color(0.5, 0.5, 0.49))
		"escalera", "mueble":
			m = _pbr("Wood066", 1.2, Color(0.5, 0.47, 0.44), 0.8)
		"suelo_porche":
			m = _pbr("Planks037A", 1.8, Color(0.52, 0.51, 0.49))
		"suelo_cocina", "suelo_bano", "suelo_servicio":
			m = _pbr("Tiles074", 1.6, Color(0.6, 0.6, 0.58), 0.7)
		"suelo_tecnico", "suelo_almacen", "suelo_taller", "suelo_contencion":
			m = _pbr("Plaster007", 2.5, Color(0.36, 0.36, 0.35))
		"suelo_tunel", "suelo_ritual", "suelo_sello", "suelo_secreto_sot":
			m = _pbr("Rock030", 2.5, Color(0.5, 0.48, 0.46))
		"camino":
			m = _pbr("Ground085", 3.0, Color(0.6, 0.57, 0.52))
		"hierba":
			m = _pbr("Ground037", 3.5, Color(0.45, 0.47, 0.4))
		"corteza":
			m = _pbr("Bark016", 1.6, Color(0.5, 0.5, 0.47))
		"hojas":
			m = _recorte(TX + "hiedra.png", Color(0.5, 0.56, 0.48), 0.5)
		"arbol":
			m = null
		"hiedra":
			m = _recorte(D + "texturas/hiedra.png", Color(0.78, 0.84, 0.74))
		"pasto":
			m = _recorte(D + "texturas/pasto.png", Color(0.85, 0.83, 0.72), 0.35)
		"vidrio":
			var v := _liso(Color(0.07, 0.09, 0.1, 0.78), 0.12, 0.3)
			v.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m = v
		"vitral":
			m = _liso(Color(0.12, 0.13, 0.14), 0.25)
		"negro":
			var n := _liso(Color(0.02, 0.02, 0.02))
			n.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m = n
		"metal":
			m = _pbr("Metal063", 1.0, Color(0.32, 0.32, 0.32), 0.55, 0.6)
		"oxido":
			m = _pbr("Metal063", 1.0, Color(0.42, 0.28, 0.18), 0.85, 0.3)
		"oro":
			m = _liso(Color(0.5, 0.42, 0.24), 0.35, 0.8)
		"marmol":
			m = _pbr("Marble012", 1.5, Color(0.78, 0.77, 0.74), 0.3)
		"marmol_osc":
			m = _pbr("Marble012", 1.5, Color(0.2, 0.2, 0.2), 0.3)
		"alfombra":
			m = _liso(Color(0.26, 0.09, 0.09))
		"tela":
			m = _pbr("Fabric028", 1.0, Color(0.36, 0.28, 0.27))
		"lienzo":
			m = _liso(Color(0.17, 0.14, 0.11))
		"hueso":
			m = _liso(Color(0.66, 0.63, 0.55))
		"sangre":
			m = _liso(Color(0.22, 0.03, 0.02), 0.35)
		"luz":
			var l := _liso(Color(0.4, 0.37, 0.32))
			l.emission_enabled = true
			l.emission = Color(1.0, 0.75, 0.45)
			l.emission_energy_multiplier = 0.25
			m = l
		"naranja", "naranja_suelo", "rojo", "morado", "morado_borde":
			m = null
		_:
			if clave.begins_with("suelo_"):
				m = _pbr("WoodFloor051", 2.2, Color(0.5, 0.47, 0.44), 0.8)
			else:
				m = _liso(Color(0.45, 0.45, 0.44))
	mats[clave] = m
	return m

# ---------------------------------------------------------------- modelos
func _cargar(grupo: String) -> void:
	var ps: PackedScene = load(D + "modelos/%s.glb" % grupo)
	if ps == null:
		push_warning("GREYWOOD: falta %s.glb" % grupo)
		return
	var raiz := ps.instantiate()
	raiz.name = grupo
	add_child(raiz)
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		var partes := String(mi.name).split("_", true, 2)
		var clave: String = partes[2] if partes.size() >= 3 else String(mi.name)
		var m := material(clave)
		if m == null:
			mi.visible = false
			continue
		if clave == "hiedra":
			mi.visible = false
			continue
		mi.material_override = m
		var es_veg := grupo == "veg" or clave in ["hojas", "pasto", "hiedra", "luz", "vidrio", "negro"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if es_veg else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# choques: los suelos (con sus huecos de escalera), el porche y las piezas de fuera
		if clave.begins_with("suelo_"):
			var sh: Shape3D = (mi as MeshInstance3D).mesh.create_trimesh_shape()
			if sh:
				var cs := CollisionShape3D.new()
				cs.shape = sh
				cuerpo.add_child(cs)

## Hiedra: muchas ramas con hojas pegadas a cada muro de fuera, desde el suelo hasta una altura que cambia
## (más densa abajo, rota y estrecha arriba); en la chimenea del salón también.
func _hiedra() -> void:
	var c0: Array = datos["contorno"]["0"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1974
	var tr: Array[Transform3D] = []
	var alto_de := func(m: Vector2) -> float:
		for lv in ["2", "1"]:
			var c: Array = datos["contorno"][lv]
			for i in c.size():
				var a := _v2(c[i])
				var b := _v2(c[(i + 1) % c.size()])
				if Geometry2D.get_closest_point_to_segment(m, a, b).distance_to(m) < 0.06:
					return 10.9 if lv == "2" else 7.9
		return 4.4
	var parches := []
	for i in c0.size():
		var a := _v2(c0[i])
		var b := _v2(c0[(i + 1) % c0.size()])
		var L := a.distance_to(b)
		if L < 0.6:
			continue
		var hmax: float = alto_de.call((a + b) / 2)
		var n := maxi(1, roundi(L / 2.4))
		for k in n:
			if rng.randf() < 0.12:
				continue
			var w := minf(L + 0.3, rng.randf_range(2.2, 5.6))
			var c := L * (k + 0.5) / n + rng.randf_range(-0.6, 0.6)
			var m := a + (b - a) / L * c
			if m.distance_to(Vector2(-0.5, 9.0)) < 2.4:      # la puerta principal queda libre
				continue
			parches.append([a, b, L, c - w / 2, c + w / 2, hmax * rng.randf_range(0.55, 1.0)])
	parches.append([Vector2(-14.12, 4.0), Vector2(-14.12, 5.2), 1.2, 0.0, 1.2, 11.0])   # chimenea del salón
	for pz in parches:
		var a: Vector2 = pz[0]
		var b: Vector2 = pz[1]
		var L: float = pz[2]
		var u2 := (b - a) / L
		var u := Vector3(u2.x, 0, u2.y)
		var nn := Vector3(u2.y, 0, -u2.x)           # hacia fuera
		var s0: float = maxf(-0.15, pz[3])
		var s1: float = minf(L + 0.15, pz[4])
		var h: float = pz[5]
		var w := s1 - s0
		var cuantas := int(w * h * 3.2)
		for k in cuantas:
			var fy := pow(rng.randf(), 1.5)
			var fx := rng.randf()
			if absf(fx - 0.5) * 2.0 > 1.0 - fy * rng.randf() * 0.75:
				continue
			var p2 := a + u2 * (s0 + w * fx)
			var p := Vector3(p2.x, h * fy + 0.05, p2.y) + nn * rng.randf_range(0.2, 0.42)
			var esc := rng.randf_range(0.5, 0.95)
			var bas := Basis(-u, Vector3.UP, nn).rotated(nn, rng.randf_range(-0.7, 0.7)).scaled(Vector3.ONE * esc)
			tr.append(Transform3D(bas, p))
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = tr.size()
	for i in tr.size():
		mm.set_instance_transform(i, tr[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Hiedra"
	mmi.multimesh = mm
	mmi.material_override = _recorte(TX + "hiedra.png", Color(0.5, 0.56, 0.46), 0.5)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_n_inst += tr.size()

## Matorral hecho de ramas con hojas cruzadas (se ve a través, no como una bola).
func _malla_matorral() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in 16:
		var c := Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0.25, 1.0), rng.randf_range(-0.8, 0.8))
		var n := (c - Vector3(0, 0.2, 0)).normalized()
		var a := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var b := n.cross(a).normalized()
		a = a.rotated(n, rng.randf() * TAU)
		b = n.cross(a)
		var r := rng.randf_range(0.55, 0.8)
		var pts := [c - a * r - b * r, c + a * r - b * r, c + a * r + b * r, c - a * r + b * r]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(uvs[i])
			st.add_vertex(pts[i])
	return st.commit()

func _suelo_bosque() -> void:
	var p := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(440, 440)
	p.mesh = pm
	p.position.y = -0.01
	p.material_override = _pbr("ScatteredLeaves009", 4.0, Color(0.42, 0.4, 0.36))
	add_child(p)

# ---------------------------------------------------------------- bosque, matorrales y hierba por trozos
var _n_inst := 0
var _matorral: ArrayMesh
func _instancias() -> void:
	var ps: PackedScene = load(D + "modelos/instancias.glb")
	if ps == null:
		return
	var raiz := ps.instantiate()
	var mallas := {}
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		mallas[String(mi.name)] = (mi as MeshInstance3D).mesh
	raiz.free()
	var cont := Node3D.new()
	cont.name = "Bosque"
	add_child(cont)
	for e in datos.get("inst", []):
		var nombre: String = e["nombre"]
		var mesh: Mesh = mallas.get(nombre)
		if mesh == null:
			continue
		var clave: String = e["clave"]
		if clave == "hojas":
			if String(e["grupo"]) == "bosque":
				continue        # árboles secos y retorcidos, sin copas
			if _matorral == null:
				_matorral = _malla_matorral()
			mesh = _matorral
		var alto := mesh.get_aabb().size.y
		var lado := 30.0 if clave == "pasto" else 70.0
		var vis := 45.0 if clave == "pasto" else (70.0 if alto < 4.0 else 110.0)
		var trozos := {}
		for it in e["items"]:
			var k := Vector2i(floori(float(it[0]) / lado), floori(float(it[2]) / lado))
			if not trozos.has(k):
				trozos[k] = []
			trozos[k].append(it)
		for k in trozos:
			var lista: Array = trozos[k]
			var c := Vector3((k.x + 0.5) * lado, 0, (k.y + 0.5) * lado)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = lista.size()
			for i in lista.size():
				var it: Array = lista[i]
				var esc := float(it[3]) * (0.5 if clave == "pasto" else 1.0)
				var b := Basis(Vector3.UP, float(it[4])).scaled(Vector3.ONE * esc)
				mm.set_instance_transform(i, Transform3D(b, Vector3(float(it[0]), float(it[1]), float(it[2])) - c))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.position = c
			mmi.material_override = material(clave)
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = vis
			mmi.visibility_range_end_margin = 8.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			cont.add_child(mmi)
			_n_inst += lista.size()
		# troncos que chocan (solo los árboles grandes cerca de la casa y de los caminos)
		if clave == "corteza" and alto > 8.0:
			for it in e["items"]:
				var x := float(it[0])
				var z := float(it[2])
				if Vector2(x, z).length() > 110.0:
					continue
				var cs := CollisionShape3D.new()
				var cy := CylinderShape3D.new()
				cy.radius = 0.42 * float(it[3])
				cy.height = 6.0
				cs.shape = cy
				cs.position = Vector3(x, 3.0, z)
				cuerpo.add_child(cs)

# ---------------------------------------------------------------- choques
func _caja(centro: Vector3, tam: Vector3, b := Basis.IDENTITY) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = tam
	cs.shape = bx
	cs.transform = Transform3D(b, centro)
	cuerpo.add_child(cs)

func _muro(p: Vector2, q: Vector2, y0: float, y1: float, t: float) -> void:
	var d := q - p
	var L := d.length()
	if L < 0.05:
		return
	var b := Basis(Vector3.UP, -atan2(d.y, d.x))
	_caja(Vector3((p.x + q.x) / 2, (y0 + y1) / 2, (p.y + q.y) / 2), Vector3(L, y1 - y0, maxf(t, 0.12)), b)

func _rampa(a: Vector2, b: Vector2, ancho: float, ya: float, yb: float) -> void:
	var d := b - a
	var L := d.length()
	if L < 0.1:
		return
	var u := d / L
	var s := Vector3(d.x, yb - ya, d.y).normalized()
	var l := Vector3(-u.y, 0, u.x)
	var n := l.cross(s)
	if n.y < 0:
		l = -l
		n = -n
	var bas := Basis(s, n, l)
	var c := Vector3((a.x + b.x) / 2, (ya + yb) / 2, (a.y + b.y) / 2) - n * 0.06
	_caja(c, Vector3(Vector2(L, yb - ya).length() + 0.3, 0.12, ancho), bas)

func _v2(a) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))

func _choques() -> void:
	# el suelo de fuera y los límites del mapa
	# (en losas: bajo la casa está el sótano y al oeste sale la trampilla, así que ahí el terreno tiene huecos)
	for r in [[-210, -210, 210, -9.6], [-210, 9.6, 210, 210], [-210, -9.6, -17.0, 9.6], [13.6, -9.6, 210, 9.6], [-17.0, -9.6, -13.6, -6.8], [-17.0, -5.2, -13.6, 9.6]]:
		_caja(Vector3((r[0] + r[2]) / 2.0, -0.25, (r[1] + r[3]) / 2.0), Vector3(r[2] - r[0], 0.5, r[3] - r[1]))
	for s in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		_caja(s * 205.0 + Vector3(0, 5, 0), Vector3(2 if s.x != 0 else 420, 10, 2 if s.z != 0 else 420))
	# muros de cada planta (ya con los huecos de las puertas)
	for m in datos.get("muros", []):
		_muro(Vector2(m[1], m[2]), Vector2(m[3], m[4]), float(m[6]), float(m[6]) + float(m[7]), float(m[5]))
	# escaleras como rampas, rellanos, escalones de fuera
	for r in datos.get("rampas", []):
		_rampa(_v2(r["a"]), _v2(r["b"]), float(r["ancho"]), float(r["yA"]), float(r["yB"]))
	for r in datos.get("rellanos", []):
		var a := _v2(r["a"])
		var b := _v2(r["b"])
		var y := float(r["y"])
		_caja(Vector3((a.x + b.x) / 2, y - 0.1, (a.y + b.y) / 2), Vector3(absf(b.x - a.x), 0.2, absf(b.y - a.y)))
	_rampa(Vector2(-0.5, 13.85), Vector2(-0.5, 12.0), 3.2, 0.0, 0.8)     # escalinata de la entrada
	_rampa(Vector2(17.85, 0.0), Vector2(16.0, 0.0), 1.8, 0.0, 0.8)        # escalones del porche este
	_rampa(Vector2(-0.5, -13.35), Vector2(-0.5, -11.5), 2.2, 0.0, 0.8)    # porche trasero
	_rampa(Vector2(15.0, 14.75), Vector2(15.0, 13.5), 1.6, 0.0, 0.8)      # glorieta
	var gz := CollisionShape3D.new()
	var gc := CylinderShape3D.new()
	gc.radius = 2.35
	gc.height = 0.8
	gz.shape = gc
	gz.position = Vector3(15.0, 0.4, 11.2)
	cuerpo.add_child(gz)
	# verja del jardín, cobertizo y coches
	for seg in [[-24, 46, -3.05, 46], [2.05, 46, 24, 46], [-24, 46, -24, 24], [24, 46, 24, 24]]:
		_muro(Vector2(seg[0], seg[1]), Vector2(seg[2], seg[3]), 0.0, 2.1, 0.1)
	for seg in [[24, -10.25, 30, -10.25], [30, -10.25, 30, -5.75], [30, -5.75, 24, -5.75], [24, -5.75, 24, -7.4], [24, -8.6, 24, -10.25]]:
		_muro(Vector2(seg[0], seg[1]), Vector2(seg[2], seg[3]), 0.0, 2.6, 0.12)
	for c in [[5.5, 53.5, 0.25], [28, 17, 0.4], [33.5, 22, 2.0], [35, 14.5, -1.1]]:
		_caja(Vector3(c[0], 0.75, c[1]), Vector3(4.4, 1.5, 1.8), Basis(Vector3.UP, -float(c[2])))
	# muebles
	for m in datos.get("muebles", []):
		var y := float(m[1])
		var x0 := float(m[2])
		var z0 := float(m[3])
		var x1 := float(m[4])
		var z1 := float(m[5])
		var h := float(m[6])
		if String(m[7]) in ["cortina", "alfombra", "lapidas"] or h < 0.25:
			continue
		_caja(Vector3((x0 + x1) / 2, y + h / 2, (z0 + z1) / 2), Vector3(maxf(absf(x1 - x0), 0.1), h, maxf(absf(z1 - z0), 0.1)))
	# barandillas (porche, balcones, huecos de escalera)
	for r in datos.get("barandas", []):
		var pts: Array = r["pts"]
		var y := float(r["y"])
		for i in pts.size() - 1:
			_muro(_v2(pts[i]), _v2(pts[i + 1]), y, y + 1.05, 0.14)
	for c in datos.get("columnas", []):
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = maxf(0.12, float(c["r"]) * 1.2)
		cy.height = float(c["y1"]) - float(c["y0"])
		cs.shape = cy
		cs.position = Vector3(float(c["x"]), (float(c["y0"]) + float(c["y1"])) / 2, float(c["z"]))
		cuerpo.add_child(cs)

# ---------------------------------------------------------------- luz, niebla y cielo de anochecer nublado
func _entorno() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.09, 0.1, 0.12)
	sm.sky_horizon_color = Color(0.22, 0.23, 0.26)
	sm.ground_bottom_color = Color(0.08, 0.08, 0.08)
	sm.ground_horizon_color = Color(0.18, 0.19, 0.2)
	sm.sun_angle_max = 0.0
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.53, 0.57)
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color(0.23, 0.25, 0.28)
	env.fog_density = 0.022
	env.fog_sky_affect = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sol := DirectionalLight3D.new()
	sol.light_color = Color(0.72, 0.77, 0.85)
	sol.light_energy = 0.5
	sol.rotation_degrees = Vector3(-38, 35, 0)
	sol.shadow_enabled = true
	sol.directional_shadow_max_distance = 45.0
	add_child(sol)

# ---------------------------------------------------------------- jugador, linterna y controles
func _inputs() -> void:
	var map := {"linterna": [KEY_F], "pausa": [KEY_ESCAPE, KEY_P], "agachar": [KEY_C, KEY_CTRL]}
	for a in map:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			for k in map[a]:
				var ev := InputEventKey.new()
				ev.physical_keycode = k
				InputMap.action_add_event(a, ev)

func _jugador() -> void:
	player = AetherPlayerFP.new()
	player.name = "Evan"
	player.position = Vector3(2.0, 0.1, 49.0)   # junto al coche de Evan, delante de la verja
	add_child(player)
	player.set_look(0.0, -0.02)
	player.camera.far = 140.0
	flash = SpotLight3D.new()
	flash.light_color = Color(1.0, 0.95, 0.85)
	flash.light_energy = 4.0
	flash.spot_range = 24.0
	flash.spot_angle = 26.0
	flash.spot_attenuation = 0.9
	flash.shadow_enabled = true
	flash.position = Vector3(0.15, -0.2, 0)
	flash.visible = false
	player.camera.add_child(flash)
	touch = AetherTouchFP.new()
	touch.player = player
	touch.buttons = [["linterna", "LUZ", Vector2(-150, -175), 80.0], ["agachar", "AGACHAR", Vector2(-120, -330), 58.0]]
	add_child(touch)

func _ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 50
	add_child(ui)
	lbl_info = Label.new()
	lbl_info.text = "GREYWOOD · recorrido de la casa"
	lbl_info.position = Vector2(20, 14)
	lbl_info.add_theme_font_size_override("font_size", 22)
	lbl_info.add_theme_color_override("font_color", Color(0.86, 0.86, 0.82))
	ui.add_child(lbl_info)
	lbl_sala = Label.new()
	lbl_sala.position = Vector2(20, 46)
	lbl_sala.add_theme_font_size_override("font_size", 18)
	lbl_sala.add_theme_color_override("font_color", Color(0.75, 0.8, 0.85))
	ui.add_child(lbl_sala)
	var b := Button.new()
	b.text = "VOLVER"
	b.add_theme_font_size_override("font_size", 19)
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -170
	b.offset_right = -18
	b.offset_top = 16
	b.offset_bottom = 64
	b.pressed.connect(func(): get_tree().change_scene_to_file("res://zarek/zarek.tscn"))
	ui.add_child(b)

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("linterna"):
		flash.visible = not flash.visible
	_t_sala -= delta
	if _t_sala <= 0.0 and player:
		_t_sala = 0.4
		lbl_sala.text = _donde(player.global_position)

## Fotos para revisar a ojo (GW_FOTOS=carpeta; GW_VISTAS="nombre,x,y,z,yaw,pitch,luz;…").
func _fotos(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var vistas := OS.get_environment("GW_VISTAS")
	if vistas == "":
		vistas = "llegada,3,0,40,0.12,0.05,0;fachada,13,0,27,0.62,0.12,0;porche,4,0.8,10.6,1.2,0.05,0;vestibulo,0.8,0.8,7.6,0.15,0.08,1;salon,-4.6,0.8,7.8,0.9,-0.05,1;sotano,1,-2.6,4,0,0,1;sello,-0.5,-8,-29.5,0,-0.1,1"
	for v in vistas.split(";"):
		var c := v.split(",")
		player.global_position = Vector3(float(c[1]), float(c[2]), float(c[3]))
		player.velocity = Vector3.ZERO
		player.set_look(float(c[4]), float(c[5]))
		flash.visible = c[6] == "1"
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(dir.path_join(c[0] + ".jpg"), 0.88)
		print("GW foto ", c[0])
	get_tree().quit()

func _andar(ruta: Array) -> bool:
	for obj in ruta:
		for i in 400:
			var d: Vector3 = obj - player.global_position
			d.y = 0
			if d.length() < 0.3:
				break
			var dir := d.normalized()
			player.set_look(atan2(-dir.x, -dir.z), 0.0)
			player.move_override = Vector2(0, -1)
			await get_tree().physics_frame
		print("GW anda: llega a %s · %s" % [str(player.global_position.snapped(Vector3.ONE * 0.1)), _donde(player.global_position)])
	player.move_override = Vector2.ZERO
	return true

## Nombre de la sala (y la planta) donde está un punto.
func _donde(p: Vector3) -> String:
	var mejor := ""
	var dy := 99.0
	for s in datos.get("suelos", []):
		var y := float(s["y"])
		if p.y < y - 0.6 or p.y > y + 3.0:
			continue
		var poly := PackedVector2Array()
		for q in s["p"]:
			poly.append(Vector2(float(q[0]), float(q[1])))
		if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), poly) and absf(p.y - y) < dy:
			dy = absf(p.y - y)
			mejor = String(s["n"])
	if mejor == "":
		return "Fuera · el bosque de Greywood"
	var planta := {"-2": "cámaras", "-1": "sótano", "0": "primera planta", "1": "segunda planta", "2": "tercera planta"}
	for s in datos.get("suelos", []):
		if String(s["n"]) == mejor:
			return mejor + " · " + String(planta.get(String(s["lv"]), ""))
	return mejor
