class_name ZarekGore
## Lo que deja Damián por la casa: sangre (charcos, salpicaduras, chorretones, rastros de arrastre y pisadas
## descalzas), el matadero del sótano (ganchos con cuerpos envueltos y carne, mesa de despiece, silla con
## correas, bolsas, huesos), cuerpos tapados, la mesa del comedor servida y la bañera teñida.
## Las texturas salen de tools/gore/texturas_gore.py. Se puede apagar con SIN_GORE=1.

static var _rng := RandomNumberGenerator.new()
static var _mats := {}

static func _mat(nombre: String, rugosidad := 0.8) -> StandardMaterial3D:
	if _mats.has(nombre):
		return _mats[nombre]
	var mt := StandardMaterial3D.new()
	var ruta := "res://zarek/terror/%s.png" % nombre
	if ResourceLoader.exists(ruta):
		mt.albedo_texture = load(ruta)
	mt.roughness = rugosidad
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats[nombre] = mt
	return mt

## La sangre de las calcomanías, húmeda y con brillo (las demás calcomanías de terror son mate).
static func _preparar() -> void:
	for n in ["sangre_charco_1", "sangre_charco_2", "sangre_charco_3", "sangre_salpicadura_1", "sangre_salpicadura_2", "sangre_salpicadura_3",
			"sangre_arrastre_1", "sangre_arrastre_2", "sangre_goteo_1", "sangre_goteo_2", "sangre_pisadas"]:
		var mt := ZarekTerror._mat(n, 0.22)
		mt.metallic_specular = 0.75

static func _carne() -> StandardMaterial3D:
	var m := _mat("carne", 0.42)
	m.metallic_specular = 0.7  # húmeda
	return m

# ---------------- modelos reales (Objaverse CC-BY, zarek/objetos/x_*.glb) ----------------
## Coloca un modelo x_*; los órganos que vienen sin textura se tiñen de carne húmeda.
static func _x(m: ZarekMansion, nombre: String, p: Vector3, yaw := 0.0, escala := 1.0, choca := false) -> Node3D:
	var n := m._prop("x_" + nombre, p, yaw, escala, choca)
	if n == null:
		return null
	var tinte := {"organos_small_and_large_intestin": Color(0.55, 0.17, 0.15), "organos_human_liver": Color(0.3, 0.05, 0.04),
		"tortura_hanging_wall_chains": Color(0.25, 0.22, 0.2), "tortura_iron_shackles": Color(0.3, 0.26, 0.22)}
	if tinte.has(nombre):
		var mt := StandardMaterial3D.new()
		mt.albedo_color = tinte[nombre]
		mt.roughness = 0.3 if nombre.begins_with("organos") else 0.55
		mt.metallic = 0.0 if nombre.begins_with("organos") else 0.7
		mt.metallic_specular = 0.8
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = mt
	return n

## Víscera tumbada sobre una superficie (los modelos están de pie): base apoyada en p.
static func _organo(m: ZarekMansion, nombre: String, p: Vector3, yaw: float, escala: float) -> void:
	var w := Node3D.new()
	w.position = p
	m._house.add_child(w)
	var o := m.objeto_real("x_" + nombre, w, Vector3(-PI * 0.5, 0, 0), yaw)
	if o == null:
		w.queue_free()
		_x(m, nombre, p, yaw, escala)
		return
	o.scale = Vector3.ONE * escala
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.55, 0.17, 0.15) if nombre.contains("intestin") else (Color(0.3, 0.05, 0.04) if nombre.contains("liver") else Color(0.45, 0.08, 0.07))
	mt.roughness = 0.3
	mt.metallic_specular = 0.8
	for mi in o.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mt

## Modelo colgado de un gancho: su base queda `alto` metros por debajo de la punta.
static func _colgado(m: ZarekMansion, nombre: String, punta: Vector3, alto: float, yaw := 0.0) -> void:
	var n := _x(m, nombre, punta - Vector3(0, alto, 0), yaw)
	if n:
		n.set_meta("colgado", true)  # asentar() no lo baja al suelo (antes los canales acababan de pie en el suelo)

# ---------------- piezas ----------------
## Capsula (cuerpo envuelto, trozo de carne...) tumbada a lo largo de `dir` o colgando si dir es vertical.
static func _capsula(m: ZarekMansion, c: Vector3, radio: float, largo: float, dir: Vector3, mat: Material, escala := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = radio
	cm.height = largo
	cm.radial_segments = 12
	cm.rings = 4
	mi.mesh = cm
	mi.material_override = mat
	var y := dir.normalized()
	var x := (Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).cross(y).normalized()
	var z := x.cross(y).normalized()
	mi.transform = Transform3D(Basis(x * escala.x, y * escala.y, z * escala.z), c)
	m._house.add_child(mi)
	return mi

## Cuerpo envuelto en una sábana ensangrentada o en plástico, atado con cuerdas.
## Modelado en Blender (forma de cuerpo, cabeza en −dir, pies en +dir con el lazo de los tobillos; grueso 0,27):
## tumbado, el centro va 0,135 m sobre el suelo.
static func _envuelto(m: ZarekMansion, c: Vector3, dir: Vector3, mat: Material, largo := 1.75) -> void:
	var y := dir.normalized()
	var x := (Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).cross(y).normalized()
	var z := x.cross(y).normalized()
	m.kit("bulto_envuelto", c, x, y, z, Vector3.ONE * (largo / 1.75), {"plastico": mat, "cuerda": m._mat.madera_vieja}, true)

## Pieza de carne colgada o sobre una mesa, con el hueso asomando.
static func _trozo(m: ZarekMansion, c: Vector3, dir: Vector3, tam := 1.0) -> void:
	_capsula(m, c, 0.18 * tam, 0.75 * tam, dir, _carne(), Vector3(1.15, 1.0, 0.7))
	var d := dir.normalized()
	var h := m.cyl(0.035 * tam, 0.045 * tam, 0.25 * tam, c + d * 0.42 * tam, _mat("hueso", 0.6), m._house, 8)
	var x := (Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT).cross(d).normalized()
	h.basis = Basis(x, d, x.cross(d))
	var punta := m.cyl(0.06 * tam, 0.06 * tam, 0.05 * tam, c + d * 0.56 * tam, _mat("hueso", 0.6), m._house, 8)
	punta.basis = h.basis

## Gancho de carnicero colgando de una barra a la altura `y`.
static func _gancho(m: ZarekMansion, p: Vector3, y: float, largo_cadena := 0.5) -> Vector3:
	# varilla del riel al ojal y gancho de carnicero en S con la punta afilada (modelados en Blender; antes un
	# cilindro y un aro)
	var hierro := {"hierro": m._mat.hierro, "oscuro": m._mat.oscuro}
	m.kit("tubo", Vector3(p.x, y - largo_cadena + 0.02, p.z), Vector3.UP, Vector3.LEFT, Vector3.BACK, Vector3(largo_cadena - 0.02, 0.17, 0.17), hierro)
	var g := _rng.randf() * TAU
	var ex := Vector3(cos(g), 0, -sin(g))
	m.kit("gancho_s", Vector3(p.x, y - largo_cadena, p.z), ex, Vector3.UP, ex.cross(Vector3.UP), Vector3.ONE, hierro)
	return Vector3(p.x, y - largo_cadena - 0.12, p.z)

## Hueso tirado en el suelo: fémur o costilla modelados en Blender (tools/kit/kit_casa.py; antes un cilindro con dos
## discos en las puntas, como un hueso de dibujos animados).
static func _hueso(m: ZarekMansion, c: Vector3, largo: float, giro: float) -> void:
	var ex := Vector3(cos(giro), 0, -sin(giro))
	var mat := {"hueso": _mat("hueso", 0.6)}
	if largo < 0.3 and _rng.randf() < 0.5:
		m.kit("costilla", c, ex, Vector3.UP, ex.cross(Vector3.UP), Vector3.ONE * (largo / 0.3), mat)
	else:
		m.kit("hueso_largo", c, ex, Vector3.UP, ex.cross(Vector3.UP), Vector3.ONE * (largo / 0.45), mat)

static func _cubo_sangre(m: ZarekMansion, c: Vector3) -> void:
	var cubo := m._prop("wooden_bucket_01", c, _rng.randf() * TAU, 1.0, false)
	if cubo == null:
		return
	# la sangre va dentro del cubo (hija suya, sin fusionarse): si la limpieza quita o mueve el cubo, se va con él
	# (antes quedaba un disco de sangre flotando a 25 cm del suelo)
	cubo.set_meta("dyn", true)
	var s := m.cyl(0.13, 0.13, 0.01, Vector3(0, 0.25, 0), _sangre_liquida(), cubo, 16)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _sangre_liquida() -> StandardMaterial3D:
	if _mats.has("_liq"):
		return _mats["_liq"]
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(0.22, 0.01, 0.01)
	mt.roughness = 0.06
	mt.metallic_specular = 0.9
	_mats["_liq"] = mt
	return mt

static func _charco(m: ZarekMansion, c: Vector3, tam: float) -> void:
	ZarekTerror._en_suelo(m, "sangre_charco_%d" % _rng.randi_range(1, 3), c, tam, _rng.randf() * TAU)

static func _salpicadura(m: ZarekMansion, c: Vector3, tam: float) -> void:
	ZarekTerror._en_suelo(m, "sangre_salpicadura_%d" % _rng.randi_range(1, 3), c, tam, _rng.randf() * TAU)

## Rastro de arrastre de `a` a `b` por el suelo (varias calcomanías encadenadas).
static func _rastro(m: ZarekMansion, a: Vector3, b: Vector3, ancho := 0.75, nombre := "") -> void:
	var l := a.distance_to(b)
	var tramo := ancho * 3.6
	var n := maxi(int(ceil(l / tramo)), 1)
	var d := (b - a).normalized()
	var giro := atan2(d.x, d.z)
	for k in n:
		var c := a + d * (l * (k + 0.5) / n) + Vector3(_rng.randf_range(-0.08, 0.08), 0.004 + k * 0.0004, 0)
		var nm := nombre if nombre != "" else "sangre_arrastre_%d" % (k % 2 + 1)
		ZarekTerror._calco(m, nm, c, Vector3.UP, Vector2(ancho, l / n * 1.15), giro + PI)

# ---------------- todo ----------------
static func aplicar(m: ZarekMansion) -> void:
	if OS.get_environment("SIN_GORE") != "":
		return
	var t0 := Time.get_ticks_msec()
	_preparar()
	_rng.seed = 1988
	_sangre_por_salas(m)
	_rastros(m)
	_comedor(m)
	_banera_sangre(m)
	_cuerpos(m)
	_despensa(m)
	_capilla(m)
	_senuelos(m)
	print("ZAREK gore: %d ms" % (Time.get_ticks_msec() - t0))

## Cepo para osos en el suelo (abierto, o cerrado sobre una bota con sangre).
static func cepo(m: ZarekMansion, p: Vector3, cerrado := false, yaw := 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = yaw
	m._house.add_child(n)
	m.cyl(0.05, 0.05, 0.02, Vector3(0, 0.01, 0), m._mat.hierro, n, 10)
	for s2 in [-1.0, 1.0]:
		var mand := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.17
		tm.outer_radius = 0.19
		tm.rings = 16
		tm.ring_segments = 4
		mand.mesh = tm
		mand.material_override = m._mat.hierro
		var giro := (PI * 0.5 - 0.15) if cerrado else 0.25
		mand.transform = Transform3D(Basis(Vector3(1, 0, 0), s2 * giro).scaled(Vector3(1, 1, 0.55)), Vector3(0, 0.03 + (0.09 if cerrado else 0.0), s2 * (0.01 if cerrado else 0.08)))
		n.add_child(mand)
	for s2 in [-1.0, 1.0]:
		m.box(Vector3(0.12, 0.025, 0.03), Vector3(s2 * 0.22, 0.015, 0), m._mat.hierro, false, n, false)
	for k in 6:
		var e := m.cyl(0.012, 0.012, 0.05, Vector3(0.28 + k * 0.045, 0.01, 0.02 * (k % 2)), m._mat.hierro, n, 5)
		e.rotation.z = PI * 0.5
	if cerrado:
		m._prop("ropa_kirza_boots", p + Vector3(0, 0.0, 0), yaw + 1.2, 1.0, false)
		_charco(m, p, 1.0)
	return n

## Los señuelos de Damián en el camino del bosque: el letrero falso del refugio, linternas colgadas de los
## árboles que llevan a la casa, mochilas abandonadas con sangre y cepos para osos (uno con una bota dentro).
static func _senuelos(m: ZarekMansion) -> void:
	var cam := []
	for z in m.plan.exterior.zonas:
		if String(z[0]) == "Camino del bosque":
			cam.append(Rect2(float(z[2]) * ZarekMansion.CELL, float(z[3]) * ZarekMansion.CELL, float(z[4]) * ZarekMansion.CELL, float(z[5]) * ZarekMansion.CELL))
	if cam.is_empty():
		return
	# letrero en el primer cruce, clavado en un poste
	var c0: Rect2 = cam[cam.size() - 1]
	var lp := Vector3(c0.position.x - 0.9, 0, c0.position.y + 6.0)
	m.box(Vector3(0.12, 2.2, 0.12), lp + Vector3(0, 1.1, 0), m._mat.madera_vieja, true, m._house)
	var cartel := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.4, 0.52, 0.04)
	cartel.mesh = bm
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = load("res://zarek/terror/letrero_refugio.png")
	mt.roughness = 0.9
	cartel.material_override = mt
	cartel.position = lp + Vector3(0.0, 1.85, 0.08)
	cartel.rotation = Vector3(0, PI * 0.5, 0.04)
	m._house.add_child(cartel)
	# linternas colgadas a lo largo de los caminos, cada vez más cerca de la casa (dos encendidas de verdad)
	var encendidas := 0
	for i in cam.size():
		var rc: Rect2 = cam[i]
		var largo := maxf(rc.size.x, rc.size.y)
		var vertical := rc.size.y > rc.size.x
		var k := 0.0
		while k < largo:
			var p := Vector3(rc.position.x + (rc.size.x + 0.8 if vertical else k), 0, rc.position.y + (k if vertical else -0.8))
			m.box(Vector3(0.1, 2.6, 0.1), p + Vector3(0, 1.3, 0), m._mat.madera_vieja, false, m._house)
			m.box(Vector3(0.5, 0.06, 0.06), p + Vector3(-0.2 if vertical else 0, 2.55, 0 if vertical else 0.2), m._mat.madera_vieja, false, m._house)
			var lpos := p + Vector3(-0.4 if vertical else 0, 2.2, 0 if vertical else 0.4)
			m._prop("Lantern_01", lpos, 0.0, 0.6, false)
			m.cyl(0.05, 0.05, 0.12, lpos + Vector3(0, 0.12, 0), m._mat.ventana_luz, m._house, 6)
			if encendidas < 2 and _rng.randf() < 0.35:
				var l := OmniLight3D.new()
				l.light_color = Color(1.0, 0.65, 0.3)
				l.light_energy = 0.8
				l.omni_range = 6.0
				l.position = lpos + Vector3(0, 0.1, 0)
				m._house.add_child(l)
				encendidas += 1
			k += 14.0
	# mochilas tiradas con sangre y cepos junto a los caminos
	for i in 4:
		var rc: Rect2 = cam[_rng.randi_range(0, cam.size() - 1)]
		var p := Vector3(_rng.randf_range(rc.position.x, rc.end.x), 0, _rng.randf_range(rc.position.y, rc.end.y))
		m._prop("obj_sack_v1" if i % 2 == 0 else "ropa_leather_bag", p + Vector3(1.8, 0, 0), _rng.randf() * TAU, 1.0, false)
		_charco(m, p + Vector3(1.8, 0, 0.3), 1.2)
		cepo(m, p + Vector3(-1.4 + _rng.randf_range(-0.3, 0.3), 0.02, _rng.randf_range(-1.0, 1.0)), i == 1, _rng.randf() * TAU)

## Charcos y salpicaduras en el suelo y chorretones y salpicaduras en las paredes de las salas por donde caza.
const SALAS := {
	"Pasillo principal": [2, 2, 1], "Vestíbulo y gran escalera": [2, 2, 1], "Comedor formal": [2, 1, 1], "Cocina": [3, 2, 2],
	"Antecocina": [1, 1, 1], "Despensa": [2, 1, 1], "Pasillo del sótano": [3, 2, 2], "Sala de calderas": [2, 1, 1],
	"Cuarto de huéspedes": [1, 1, 1], "Baño": [1, 1, 1], "Pasillo": [1, 1, 1], "Capilla de la madre": [3, 2, 1],
	"Cava de vinos": [1, 1, 0], "Cuarto de Damián": [2, 2, 1], "Galería de retratos": [1, 0, 1], "Salón de baile": [1, 1, 0], "Cuarto del hermano": [1, 0, 1],
}

static func _sangre_por_salas(m: ZarekMansion) -> void:
	for nombre in SALAS:
		var r := m._sala_por_nombre(nombre)
		if r.is_empty():
			continue
		var cfg: Array = SALAS[nombre]
		for k in int(cfg[0]):
			var p := ZarekTerror._sitio_libre(m, r, 0.6)
			if p != Vector3.INF:
				_charco(m, p, _rng.randf_range(0.9, 1.7))
		for k in int(cfg[1]):
			var p := ZarekTerror._sitio_libre(m, r, 0.4)
			if p != Vector3.INF:
				_salpicadura(m, p, _rng.randf_range(0.8, 1.5))
		for k in int(cfg[2]):
			if _rng.randf() < 0.5:
				ZarekTerror._en_pared(m, r, "sangre_goteo_%d" % _rng.randi_range(1, 2), Vector2(0.9, 1.8), 1.3)
			else:
				ZarekTerror._en_pared(m, r, "sangre_salpicadura_%d" % _rng.randi_range(1, 3), Vector2(1.3, 1.3), 1.4)

## Rastros: algo arrastrado por el pasillo del sótano hasta el matadero, y las pisadas descalzas de Damián
## de la cocina al pasillo principal.
static func _rastros(m: ZarekMansion) -> void:
	var ps := m._sala_por_nombre("Pasillo del sótano")
	if not ps.is_empty():
		var rc: Rect2 = ps.rect
		var y := float(ps.y)
		var z := rc.get_center().y + 0.4
		_rastro(m, Vector3(rc.position.x + 2.0, y, z), Vector3(rc.position.x + 12.0, y, z - 0.3))
		_rastro(m, Vector3(rc.position.x + 12.0, y, z - 0.3), Vector3(rc.position.x + 11.5, y, rc.position.y + 0.3))
	var pp := m._sala_por_nombre("Pasillo principal")
	if not pp.is_empty():
		var rc: Rect2 = pp.rect
		var y := float(pp.y)
		var z := rc.get_center().y - 0.3
		var x := rc.end.x - 4.0
		while x > rc.end.x - 22.0:
			ZarekTerror._calco(m, "sangre_pisadas", Vector3(x, y + 0.005, z), Vector3.UP, Vector2(0.5, 2.0), -PI * 0.5)
			x -= 2.1
		_rastro(m, Vector3(rc.position.x + 6.0, y, rc.get_center().y + 0.2), Vector3(rc.position.x + 14.0, y, rc.get_center().y), 0.6)

## La mesa del comedor servida: platos con carne cruda, un charco sobre el mantel y sangre goteando al suelo.
static func _comedor(m: ZarekMansion) -> void:
	var r := m._sala_por_nombre("Comedor formal")
	if r.is_empty():
		return
	var mesa: Node3D = null
	for n in m._house.get_children():
		if n is Node3D and String((n as Node3D).scene_file_path).get_file().contains("dining_table") and (r.rect as Rect2).has_point(Vector2(n.global_position.x, n.global_position.z)):
			mesa = n
			break
	if mesa == null:
		return
	var ab := m._caja_mallas(mesa)
	var y := ab.end.y
	var largo_x := ab.size.x > ab.size.z
	var c := ab.get_center()
	var eje := Vector3(1, 0, 0) if largo_x else Vector3(0, 0, 1)
	var lado := Vector3(0, 0, 1) if largo_x else Vector3(1, 0, 0)
	var l := maxf(ab.size.x, ab.size.z)
	var w := minf(ab.size.x, ab.size.z)
	# (y = la tabla de la mesa: el mantel tiene 6 mm; los platos apoyados en él, no 4 cm por encima)
	ZarekTerror._calco(m, "sangre_charco_2", Vector3(c.x, y + 0.009, c.z), Vector3.UP, Vector2(w * 0.9, w * 0.9), 0.3)
	for k in 3:
		var p := Vector3(c.x, y + 0.0195, c.z) + eje * (l * (k - 1) * 0.28) + lado * _rng.randf_range(-0.1, 0.1)
		var plato := m.cyl(0.22, 0.2, 0.025, p, m._mat.marmol, m._house, 20)
		plato.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var plato_de: String = ["carne_cote_de_boeuf", "organos_human_heart", "carne_eataly_steak_scanned_wit"][k]
		if plato_de.begins_with("organos"):
			_organo(m, plato_de, p + Vector3(0, 0.015, 0), _rng.randf() * TAU, 1.0)
		else:
			_x(m, plato_de, p + Vector3(0, 0.015, 0), _rng.randf() * TAU)
	# chorro que cae por el borde y charco en el suelo
	var borde := Vector3(c.x, float(r.y), c.z) + lado * (w * 0.5 + 0.25)
	_charco(m, borde, 1.1)
	ZarekTerror._calco(m, "sangre_goteo_1", Vector3(c.x, y - 0.2, c.z) + lado * (w * 0.5 + 0.04), lado, Vector2(0.45, 0.4))

static func _banera_sangre(m: ZarekMansion) -> void:
	for n in m._house.get_children():
		var nd := n as Node3D
		if nd == null or not String(nd.scene_file_path).get_file().contains("bathtub"):
			continue
		for h in nd.get_children():
			if h is MeshInstance3D and (h as MeshInstance3D).mesh is CylinderMesh:
				var mt := ((h as MeshInstance3D).material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
				mt.albedo_color = Color(0.45, 0.04, 0.03)
				(h as MeshInstance3D).material_override = mt
		var ab := m._caja_mallas(nd)
		ZarekTerror._calco(m, "sangre_goteo_2", Vector3(ab.get_center().x, ab.end.y - 0.3, ab.end.z + 0.005), Vector3(0, 0, 1), Vector2(0.6, 0.8))
		_charco(m, Vector3(ab.get_center().x, ab.position.y, ab.end.z + 0.5), 1.0)
		_x(m, "restos_severed_hand", Vector3(ab.get_center().x + 0.4, ab.position.y + 0.01, ab.end.z + 0.45), 2.2)

## Cuerpos: uno tapado con una sábana empapada en el cuarto de huéspedes, otro envuelto en plástico a medio
## arrastrar en el pasillo del sótano, y uno bajo la escalera de servicio.
static func _cuerpos(m: ZarekMansion) -> void:
	var tela := _mat("tela_sangre", 0.95)
	var plast := _mat("plastico", 0.35)
	var lista := [["Cuarto de huéspedes", tela], ["Pasillo del sótano", plast], ["Escalera de servicio", tela], ["Sala de calderas", plast], ["Cuarto de servicio", tela]]
	for it in lista:
		var r := m._sala_por_nombre(it[0])
		if r.is_empty():
			continue
		var p := ZarekTerror._sitio_libre(m, r, 1.0)
		if p == Vector3.INF:
			continue
		var giro := _rng.randf() * TAU
		var dir := Vector3(1, 0, 0).rotated(Vector3.UP, giro)
		if it[1] == tela:
			_x(m, "cadaver_murder_scene_cloth_body", p + Vector3(0, 0.015, 0), giro)
			# el charco al lado, no debajo: bajo la sábana, a ras de suelo, las dos superficies parpadeaban
			_charco(m, p + dir.rotated(Vector3.UP, PI * 0.5) * 1.0, 1.1)
		else:
			_envuelto(m, p + Vector3(0, 0.135, 0), dir, it[1])
			_charco(m, p + dir * 0.2, 1.8)

## Despensa: carne colgada de ganchos en una barra del techo.
static func _despensa(m: ZarekMansion) -> void:
	for nombre in ["Despensa", "Despensa de la carne"]:
		var r := m._sala_por_nombre(nombre)
		if r.is_empty():
			continue
		var rc: Rect2 = r.rect
		var y := float(r.y) + 3.3
		# el riel va a lo largo de la sala, por el centro
		var a := Vector3(rc.position.x + 1.2, y, rc.get_center().y)
		var b := Vector3(rc.end.x - 1.2, y, rc.get_center().y)
		if rc.size.y > rc.size.x:
			a = Vector3(rc.get_center().x, y, rc.position.y + 1.2)
			b = Vector3(rc.get_center().x, y, rc.end.y - 1.2)
		# la lámpara del techo cuelga en el centro de la sala: el riel va a un lado (antes las canales colgaban a
		# través de la lámpara) y no se cuelga nada a menos de 0,8 m de una lámpara
		var lamparas: Array[Vector3] = []
		for l in m.lamps:
			if int(l.room) == int(r.id):
				lamparas.append(l.pos)
		var ancho_sala: float = rc.size.y if rc.size.x >= rc.size.y else rc.size.x
		if ancho_sala >= 3.6 and not lamparas.is_empty():
			var lado := Vector3(0, 0, 1) if rc.size.x >= rc.size.y else Vector3(1, 0, 0)
			a += lado * 0.9
			b += lado * 0.9
		# riel de doble T colgado del techo con dos colgadores (modelados, como el del matadero; antes una barra suelta
		# en el aire, sin nada que la sujetara)
		var dirb := (b - a).normalized()
		var ox := {"oxido": m._mat.hierro}
		m.kit("riel_carne", a, dirb, Vector3.UP, dirb.cross(Vector3.UP), Vector3(a.distance_to(b), 1, 1), ox, true)
		var k_c := (float(r.y) + ZarekMansion.TECHO_VISIBLE + 0.01 - y) / 0.6
		for s2 in [a + dirb * 0.12, b - dirb * 0.12]:
			m.kit("colgador_riel", s2, dirb, Vector3.UP, dirb.cross(Vector3.UP), Vector3(1, k_c, 1), ox, true)
		var n := 4 if nombre == "Despensa" else 3
		# ningún gancho delante de un armario-escondite ni encima de él (un cordero colgaba dentro del armario)
		var huellas := m.huellas_armarios(float(r.y), 0.9)
		for k in n:
			var p := a.lerp(b, (k + 0.5) / float(n))
			var junto_armario := false
			for h in huellas:
				if (h as Rect2).grow(0.4).has_point(Vector2(p.x, p.z)):
					junto_armario = true
			for lp in lamparas:
				if Vector2(lp.x - p.x, lp.z - p.z).length() < 0.8:
					junto_armario = true
			if junto_armario:
				continue
			var punta := _gancho(m, p, y, 0.2)
			if k % 2 == 0:
				_colgado(m, "cerdo_lamb_in_carcass", punta + Vector3(0, 0.1, 0), 1.2, _rng.randf_range(-0.4, 0.4))
			else:
				_colgado(m, "cerdo_pig_carcass", punta + Vector3(0, 0.15, 0), 1.6, _rng.randf_range(-0.4, 0.4))
			_charco(m, Vector3(p.x, float(r.y), p.z), 0.9)

## Capilla: huesos roídos alrededor de donde comía la madre.
static func _capilla(m: ZarekMansion) -> void:
	var r := m._sala_por_nombre("Capilla de la madre")
	if r.is_empty():
		return
	for k in 14:
		var p := ZarekTerror._sitio_libre(m, r, 0.2)
		if p != Vector3.INF:
			_hueso(m, p, _rng.randf_range(0.25, 0.5), _rng.randf() * TAU)
	for k in 4:
		var p := ZarekTerror._sitio_libre(m, r, 0.3)
		if p != Vector3.INF:
			_x(m, "huesos_human_skull" if k < 3 else "huesos_skeleton_hand", p, _rng.randf() * TAU)

## La celda de la madre al fondo de la capilla: una reja de hierro de pared a pared, del suelo al techo, con
## una puerta cerrada con cuatro candados. Detrás, a oscuras: argollas y cadenas en la pared, un colchón
## podrido, platos con restos, huesos roídos y sangre. Delante, las velas y la comida que le baja Damián.
static func celda_madre(m: ZarekMansion, r: Dictionary) -> void:
	_preparar()
	var rc: Rect2 = r.rect
	var y := float(r.y)
	var D := rc.size.y
	var W := rc.size.x
	var L := func(x: float, z: float, alto := 0.0) -> Vector3: return Vector3(rc.position.x + x, y + alto, rc.position.y + z)
	var zr := D - 4.2
	var hierro: Material = m._mat.hierro
	var alto := ZarekMansion.WALL_H
	# barrotes, travesaños y pared invisible que no deja pasar
	var n := int(W / 0.16)
	var oxido := {"oxido": m._mat.get("oxido", hierro)}
	if not m._mat.has("oxido"):
		var ox := StandardMaterial3D.new()
		ox.albedo_color = Color(0.32, 0.17, 0.09)
		ox.roughness = 0.85
		ox.metallic = 0.6
		m._mat["oxido"] = ox
		oxido = {"oxido": ox}
	# barrotes forjados del suelo al techo y pletinas remachadas (modelados en Blender)
	for k in n + 1:
		var x := W * float(k) / n
		var puerta := absf(x - W * 0.5) < 0.6
		var pb: Vector3 = L.call(x, zr + (0.06 if puerta else 0.0), 0.0)
		m.kit("barrote", pb, Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(1, alto / 4.0, 1), oxido, k % 3 == 0)
	var nt := maxi(1, int(round(W)))
	for hy in [0.12, 1.1, 2.2, alto - 0.1]:
		for k in nt:
			m.kit("travesano_reja", L.call(W * k / nt, zr, hy), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(W / nt, 1, 1), oxido)
	m._choque(Vector3(W, alto, 0.25), L.call(W * 0.5, zr, alto * 0.5))
	# puerta: marco, bisagras y cuatro candados en la cadena que la cierra
	for s2 in [-1.0, 1.0]:
		m.kit("poste_reja", L.call(W * 0.5 + s2 * 0.62, zr + 0.06, 0.0), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.ONE, oxido, true)
	for k in 4:
		var cp: Vector3 = L.call(W * 0.5 + 0.55, zr + 0.14, 0.75 + k * 0.22)
		m._prop("candado_viejo", cp, 0.0, 1.6, false)
		# un trozo de la cadena que cierra la puerta, de candado a candado
		var cad := m.kit("cadena", cp + Vector3(-0.05, 0.2, 0), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.ONE * 0.25, {"hierro": hierro})
		if cad:
			cad.rotation.z = 0.6
	# detrás: argollas y cadenas que salen de la pared y se pierden en la oscuridad del suelo
	for k in 4:
		var ax := W * 0.5 + (k - 1.5) * 1.1
		m.kit("argolla", L.call(ax, D, 1.4), Vector3.LEFT, Vector3.UP, Vector3.FORWARD, Vector3.ONE * 1.3, oxido, true)
		var cad := _x(m, "tortura_rusty_chains", L.call(ax, D - 1.6), PI * 0.5 + (k - 1.5) * 0.3)
		if cad:
			cad.rotation.z = 0.0
	_x(m, "tortura_hanging_wall_chains", L.call(W * 0.5 - 2.4, D - 0.1, 0.9), PI)
	_x(m, "tortura_iron_shackles", L.call(W * 0.5 + 1.6, D - 0.1, 1.2), PI)
	var tela := _mat("tela_sangre", 0.95)
	# el jergón de paja donde duerme (modelado: bultos, costuras hundidas, esquinas caídas)
	m.kit("jergon", L.call(W * 0.5 - 0.4, D - 1.4, 0.0), Vector3.RIGHT.rotated(Vector3.UP, 0.2), Vector3.UP, Vector3.BACK.rotated(Vector3.UP, 0.2), Vector3.ONE, {"paja": tela}, true)
	for k in 18:
		_hueso(m, L.call(_rng.randf_range(1.0, W - 1.0), _rng.randf_range(zr + 0.4, D - 0.4)), _rng.randf_range(0.2, 0.55), _rng.randf() * TAU)
	for q in [[2.0, D - 1.0], [W - 2.2, D - 1.6], [W * 0.5 + 1.8, D - 2.6]]:
		_x(m, "huesos_human_skull", L.call(q[0], q[1]), _rng.randf() * TAU)
	_x(m, "restos_severed_hand", L.call(W * 0.5 + 0.9, D - 2.2), 1.0)
	_x(m, "huesos_skeleton_hand", L.call(W * 0.5 - 1.6, D - 2.8), 2.3)
	for k in 5:
		_charco(m, L.call(_rng.randf_range(1.5, W - 1.5), _rng.randf_range(zr + 0.6, D - 0.6)), _rng.randf_range(1.2, 2.2))
	for k in 3:
		var pp: Vector3 = L.call(W * 0.5 + (k - 1) * 1.4, zr + 0.8)
		m.kit("plato_lata", pp, Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.ONE, {"metal": m._mat.metal})
		if k != 1:
			if k == 0:
				_x(m, "carne_cote_de_boeuf", pp + Vector3(0, 0.025, 0), _rng.randf() * TAU, 0.8)
			else:
				_organo(m, "organos_human_liver", pp + Vector3(0, 0.025, 0), _rng.randf() * TAU, 0.8)
	for k in 6:
		ZarekTerror._calco(m, "aranazos_%d" % (k % 2 + 1), L.call(1.0 + k * (W - 2.0) / 5.0, D - 0.005, 0.6 + (k % 3) * 0.35), Vector3(0, 0, -1), Vector2(0.4, 0.8))
	# las manos de sangre van en la pared del fondo de la celda: antes estaban delante de los barrotes, en el aire
	# (solo había detrás la pared invisible que no deja pasar), y se veían flotando (lo vio el usuario)
	ZarekTerror._calco(m, "manos_sangre", L.call(W * 0.5 + 0.55, D - 0.005, 1.55), Vector3(0, 0, -1), Vector2(0.9, 0.9))
	# delante de la reja: lo que le baja Damián (un cubo, una bandeja con carne) y velas: la única luz
	_cubo_sangre(m, L.call(W * 0.5 - 1.2, zr - 0.6))
	var bandeja: Vector3 = L.call(W * 0.5 + 1.3, zr - 0.55)
	m.kit("bandeja", bandeja, Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.ONE, {"metal": m._mat.metal})
	_x(m, "carne_meat", bandeja + Vector3(0, 0.03, 0), 0.6, 0.9)
	_rastro(m, L.call(W * 0.5, 0.6), L.call(W * 0.5 + 0.3, zr - 0.8), 0.6)
	for k in 5:
		var vp: Vector3 = L.call(W * 0.5 + (k - 2) * 1.1, zr - 1.2 - (k % 2) * 0.3)
		m._prop(["t_velas_4", "t_velas_dos", "t_velas_cuenco"][k % 3], vp, k * 1.3, 1.0, false)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.3)
	l.light_energy = 1.3
	l.omni_range = 7.5
	l.position = L.call(W * 0.5, zr - 1.4, 0.6)
	l.set_meta("vela", true)
	l.set_meta("e", 1.3)
	m._house.add_child(l)
	m.fires.append(l)

## El matadero (antes la galería de servicio): lo llama ZarekDecorado en lugar del taller.
static func matadero(m: ZarekMansion, r: Dictionary) -> void:
	_rng.seed = 1666
	_preparar()
	var rc: Rect2 = r.rect
	var y := float(r.y)
	var L := func(x: float, z: float, alto := 0.0) -> Vector3: return Vector3(rc.position.x + x, y + alto, rc.position.y + z)
	var plast := _mat("plastico", 0.35)
	# barra con ganchos: un cuerpo desollado, canales de cerdo y cordero, uno envuelto en plástico y un gancho vacío
	var ya := y + 3.3
	var a: Vector3 = L.call(7.0, 2.6, 3.3)
	var b: Vector3 = L.call(13.8, 2.6, 3.3)
	# riel de doble T con sus colgadores al techo (modelados en Blender)
	var ox := {"oxido": m._mat.hierro}
	m.kit("riel_carne", a, (b - a).normalized(), Vector3.UP, (b - a).normalized().cross(Vector3.UP), Vector3(a.distance_to(b), 1, 1), ox, true)
	for s in [a + (b - a).normalized() * 0.12, b - (b - a).normalized() * 0.12]:
		m.kit("colgador_riel", s, (b - a).normalized(), Vector3.UP, (b - a).normalized().cross(Vector3.UP), Vector3.ONE, ox, true)
	var cuelgan := ["cerdo", "desollado", "cordero", "plastico", "vacio", "cerdo"]
	for k in cuelgan.size():
		var p := a.lerp(b, (k + 0.5) / cuelgan.size())
		var punta := _gancho(m, p, ya, 0.3)
		var giro := _rng.randf_range(-0.5, 0.5)
		match cuelgan[k]:
			"cerdo":
				_colgado(m, "cerdo_pig_carcass", punta + Vector3(0, 0.15, 0), 1.6, giro)
			"cordero":
				_colgado(m, "cerdo_lamb_in_carcass", punta + Vector3(0, 0.1, 0), 1.2, giro)
			"desollado":
				_colgado(m, "restos_skeleton_gore_model", punta + Vector3(0, 0.05, 0), 1.75, giro)
			"plastico":
				_envuelto(m, punta - Vector3(0, 0.9, 0), Vector3.UP, plast)
		if cuelgan[k] != "vacio":
			_charco(m, Vector3(p.x, y, p.z), _rng.randf_range(0.9, 1.4))
	# mesa de despiece: tablón manchado con vísceras, una mano cortada, cuchillas y el hacha
	var mc: Vector3 = L.call(10.0, 7.2)
	m.set_meta("mesa_matadero", mc)
	# la mesa de despiece modelada (tablero gastado con marcas de cuchilla, patas y travesaños); su choque, el tablero
	var tab := m.box(Vector3(2.4, 0.12, 1.0), mc + Vector3(0, 0.88, 0), m._mat.madera_vieja, true)
	tab.visible = false
	tab.set_meta("dyn", true)
	m.kit("mesa_carnicero", mc, Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.ONE, {"madera_vieja": m._mat.madera_vieja}, true)
	var top := mc + Vector3(0, 0.94, 0)
	ZarekTerror._calco(m, "sangre_charco_1", top + Vector3(0, 0.005, 0), Vector3.UP, Vector2(1.7, 1.0), 0.0)
	# las vísceras vienen de pie (postura anatómica): se tumban sobre la mesa
	_organo(m, "organos_small_and_large_intestin", top + Vector3(-0.55, 0, 0.05), 0.4, 0.8)
	_organo(m, "organos_human_liver", top + Vector3(-0.1, 0, -0.2), 1.1, 0.9)
	_organo(m, "organos_human_heart", top + Vector3(0.15, 0, 0.18), 2.0, 1.0)
	_x(m, "restos_severed_hand", top + Vector3(0.5, 0, -0.1), 0.7)
	_x(m, "carnicero_cleaver___butcher_s_best", top + Vector3(0.85, 0, 0.25), 1.6)
	_x(m, "carnicero_knife_collection", top + Vector3(0.75, 0, -0.32), 0.1, 0.8)
	_cubo_sangre(m, mc + Vector3(0.4, 0, 0.75))
	_charco(m, mc, 2.4)
	# gancho de sacrificio (viga con gancho ensangrentado) en la esquina
	_x(m, "carnicero_sacrificial_hook", L.call(1.3, 1.3), PI * 0.25, 1.0, true)
	# silla de bruja con púas y correas, el aplastacabezas y cadenas colgando de la pared
	_x(m, "tortura_witch_s_chair", L.call(2.6, 9.4), PI * 0.15, 1.0, true)
	_charco(m, L.call(2.6, 9.4), 2.0)
	_x(m, "tortura_rusty_chains", L.call(3.4, 8.4), 0.6)
	_x(m, "tortura_head_crusher", L.call(5.6, 11.4), PI, 1.0, true)
	# (en el centro de la pared oeste está la boca del pasadizo: antes las cadenas colgaban delante del hueco)
	_x(m, "tortura_hanging_wall_chains", L.call(0.12, 9.6, 1.0), PI * 0.5)
	_x(m, "tortura_iron_shackles", L.call(0.15, 4.2, 1.2), PI * 0.5)
	_x(m, "tortura_rusted_chain_shackles", L.call(1.0, 5.0), 0.8)
	# jaula colgada con un esqueleto dentro
	var jc: Vector3 = L.call(5.0, 6.5)
	_x(m, "tortura_medieval_asset_19__cage", jc, 0.3, 1.0, true)
	_x(m, "huesos_skeleton", jc + Vector3(0, 0.12, 0), 0.3, 0.85)
	# cama ensangrentada donde los ata, y cuerpo bajo una sábana empapada
	var pc: Vector3 = L.call(12.2, 10.2)
	# si cae en el camino entre puertas, no estorba (se puede pasar por encima)
	_x(m, "cadaver_dead_body", pc, PI * 0.5, 1.0, not m.en_paso(pc, 0.9))
	ZarekTerror._calco(m, "sangre_charco_3", L.call(12.2, 10.0, 0.9), Vector3.UP, Vector2(0.7, 0.7), 0.4)
	ZarekTerror._calco(m, "sangre_salpicadura_2", L.call(12.2, 10.7, 0.88), Vector3.UP, Vector2(0.6, 0.6), 1.3)
	_charco(m, L.call(12.2, 10.2), 1.6)
	_x(m, "cadaver_murder_scene_cloth_body", L.call(8.2, 9.6, 0.015), 1.9)
	_charco(m, L.call(9.2, 9.6), 1.1)
	# calaveras, huesos y frascos con restos en una repisa: tablón basto sobre tres escuadras de hierro (modelado),
	# con la cara de atrás contra la pared
	var cara_n := 0.155 if m.room_at(Vector3(rc.get_center().x, y + 0.3, rc.position.y - 0.6)) >= 0 else 0.25
	var rep := Vector3(rc.position.x + 9.0, y + 1.45, rc.position.y + cara_n + 0.15)
	m.kit("repisa_larga", Vector3(rep.x, y + 1.48, rc.position.y + cara_n + 0.002), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.ONE,
		{"madera_vieja": m._mat.madera_vieja, "hierro": m._mat.hierro}, true)
	# el choque del tablón, que no se ve: sin él, al asentar la casa las calaveras y los frascos caían al suelo
	var rep_c := m.box(Vector3(2.6, 0.05, 0.3), Vector3(rep.x, y + 1.455, rc.position.y + cara_n + 0.152), m._mat.madera_vieja, true)
	rep_c.visible = false
	rep_c.set_meta("dyn", true)
	_x(m, "huesos_human_skull", rep + Vector3(-0.9, 0.03, 0.02), PI)
	_x(m, "organos_brain_in_a_jar", rep + Vector3(-0.3, 0.03, 0.0), PI)
	_x(m, "restos_formaldehyde_jar_asset_p", rep + Vector3(0.45, 0.03, 0.0), PI)
	_x(m, "huesos_human_skull", rep + Vector3(1.0, 0.03, 0.02), PI * 0.8)
	for k in 10:
		_hueso(m, L.call(_rng.randf_range(4.0, 6.5), _rng.randf_range(10.4, 11.4)), _rng.randf_range(0.2, 0.5), _rng.randf() * TAU)
	_x(m, "huesos_human_skull", L.call(4.6, 11.0), 0.7)
	_x(m, "huesos_skeleton_hand", L.call(5.6, 10.6), 2.0)
	_x(m, "restos_bloody_axe", L.call(13.9, 6.8, 0.0), -PI * 0.5)
	_cubo_sangre(m, L.call(8.2, 11.2))
	_cubo_sangre(m, L.call(6.6, 3.0))
	# desagüe en el centro con sangre acumulada y el rastro desde la puerta
	var dc: Vector3 = L.call(7.8, 6.4)
	# rejilla de hierro fundido con el pozo negro debajo (modelada)
	m.kit("desague", dc + Vector3(0, 0.012, 0), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.ONE,
		{"hierro": m._mat.hierro, "hueco": ZarekAbandono._negro_hueco()})
	_charco(m, dc + Vector3(0.6, 0, 0), 2.6)
	_rastro(m, L.call(7.2, 0.4), dc, 0.7)
	for k in 4:
		ZarekTerror._en_pared(m, r, "sangre_salpicadura_%d" % _rng.randi_range(1, 3), Vector2(1.5, 1.5), 1.3)
	for k in 2:
		ZarekTerror._en_pared(m, r, "sangre_goteo_%d" % _rng.randi_range(1, 2), Vector2(1.0, 2.0), 1.4)
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.35, 0.25)
	luz.light_energy = 0.7
	luz.omni_range = 9.0
	luz.position = L.call(9.5, 6.0, 3.2)
	m._house.add_child(luz)
	# bombilla Edison de verdad colgando de su cable trenzado desde un florón de baquelita (como las lámparas de la
	# casa); siempre encendida: aquí trabaja Damián
	var techo_m: float = float(r.y) + ZarekMansion.TECHO_VISIBLE
	var nb := Node3D.new()
	nb.position = Vector3(luz.position.x, techo_m, luz.position.z)
	m._house.add_child(nb)
	var largo_c: float = techo_m - luz.position.y
	m.kit_en("floron", nb, Vector3(0, -0.002, 0), {"baquelita": m._mat_baquelita(), "laton": m._mat.oro})
	m.kit("cable", Vector3(0, -0.05, 0), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(1.4, largo_c - 0.05, 1.4), {"cable": m._mat_cable()}, false, nb)
	var cristales: Array = []
	if m._bombilla_real(nb, Vector3(0, -largo_c, 0), cristales) == null:
		m.cyl(0.06, 0.06, 0.12, luz.position, m._mat.ventana_luz, m._house, 8)
	for c in cristales:
		(c as StandardMaterial3D).emission_energy_multiplier = float((c as StandardMaterial3D).get_meta("brillo", 1.0))
	luz.position.y -= 0.12
