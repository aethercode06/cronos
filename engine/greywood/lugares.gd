extends Node3D
class_name GwLugares
## Sitios nuevos a los que se puede ir: dentro del cobertizo de Damian (con su foso debajo), el pozo del bosque (se baja
## con una cuerda) y el desagüe por el que hay que salir cuando alguien sube la cuerda, el campamento, las tumbas y el
## cuarto escondido detrás del armario de los padres.
## Las salas se levantan por celdas (`_sala`): suelo, techo y paredes con los materiales de la casa y sus choques, y se
## añaden a datos.suelos (con «ext»: no salen en el mapa) para que el juego sepa cómo se llaman.
## Los pasos entre sitios (`PASOS`) son un fundido corto. Entre los árboles, cintas rojas marcan las sendas y hay cepos.

const COB := Vector3(27.0, 0.02, -8.0)
const FOSO := Vector3(27.0, -3.6, -8.0)
const POZO := Vector3(-39.0, 0.0, -25.0)
const CIST := Vector3(-39.0, -8.6, -25.0)
const SALIDA := Vector3(-41.0, 0.0, -13.0)
const CAMPA := Vector3(40.0, 0.0, 34.0)
const TUMBAS := Vector3(-48.0, 0.0, 16.0)
const CUARTO := Vector3(41.0, -8.6, -21.0)
const C := 1.3
const NOMBRES := ["Cobertizo", "Foso del cobertizo", "Fondo del pozo", "Desagüe", "Cuarto escondido"]
const SENDAS := [[Vector2(-19, -9), Vector2(-39, -25)], [Vector2(-19, 8), Vector2(-48, 16)], [Vector2(32, 29), Vector2(40, 34)], [Vector2(-41, -13), Vector2(-48, 16)]]
const CEPOS := [Vector2(-29.6, -17.0), Vector2(-33.0, 12.4), Vector2(-44.6, 2.2), Vector2(36.6, 31.4)]

var juego: Node3D
var partida: GwPartida
var salas := {}              # nombre -> Node3D
var cepos: Array = []        # {p, n}
var cuerda_puesta := false
var cuerda_quitada := false  # alguien la ha subido
var yendo := false
var _negro: ColorRect
var _cuerda_n: Node3D
var _cuerda_dentro: Node3D
var _tapa_n: Node3D
var _luz_pozo: SpotLight3D
var _algo := -1.0            # metros que le lleva Evan a lo del desagüe (-1 = no hay nada)
var _t_algo := 0.0
var _ojos: Node3D
var _t_paso := 0.0
var mundo: GwMundo
var vecinos: GwVecinos
var _t_gota := 3.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()

static func es(sala: String) -> bool:
	return sala in NOMBRES or sala in GwMundo.nombres

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	_rng.randomize()
	var capa := CanvasLayer.new()
	capa.layer = 66
	add_child(capa)
	_negro = ColorRect.new()
	_negro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_negro.color = Color(0, 0, 0, 0)
	_negro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_negro)
	_quitar_puntos_viejos()
	_cobertizo()
	_campamento()
	mundo = GwMundo.new()
	mundo.name = "Mundo"
	add_child(mundo)
	partida.lugares = self
	mundo.salas["Cobertizo"] = salas["Cobertizo"]
	mundo.construir(juego)
	vecinos = GwVecinos.new()
	vecinos.name = "Vecinos"
	add_child(vecinos)
	vecinos.construir(juego, partida, mundo)
	if juego.telas:
		juego.telas.telaranas(mundo.estrechos)
	for s in salas:
		(salas[s] as Node3D).visible = false

## Lo que el plano ponía por fuera del cobertizo ya no hace falta: ahora se entra.
func _quitar_puntos_viejos() -> void:
	var h: GwHistoria = juego.historia
	h.puntos = h.puntos.filter(func(q): return String(q["t"]) != "Cobertizo de Damian")
	h.escondites = h.escondites.filter(func(q): return String(q["t"]) != "Dentro del cobertizo")

# ================================================================================================== levantar salas
## celdas: {Vector2i: alto}. o = el centro de la celda (0, 0), a la altura del suelo.
func _sala(nombre: String, lv: String, o: Vector3, celdas: Dictionary, m_pared: String, m_suelo: String, m_techo: String, vecinas := {}, sin_suelo := []) -> Node3D:
	var raiz: Node3D = salas.get(nombre)
	if raiz == null:
		raiz = Node3D.new()
		raiz.name = nombre.validate_node_name()
		add_child(raiz)
		salas[nombre] = raiz
	var st := {}
	for k in [m_pared, m_suelo, m_techo]:
		if not st.has(k):
			var t := SurfaceTool.new()
			t.begin(Mesh.PRIMITIVE_TRIANGLES)
			st[k] = t
	var h := C * 0.5
	for c in celdas:
		var x: float = o.x + c.x * C
		var z: float = o.z + c.y * C
		var al := float(celdas[c])
		var y := o.y
		if not c in sin_suelo:
			_cara(st[m_suelo], Vector3(x - h, y, z - h), Vector3(x + h, y, z - h), Vector3(x + h, y, z + h), Vector3(x - h, y, z + h), Vector3.UP)
		_cara(st[m_techo], Vector3(x - h, y + al, z + h), Vector3(x + h, y + al, z + h), Vector3(x + h, y + al, z - h), Vector3(x - h, y + al, z - h), Vector3.DOWN)
		if not c in sin_suelo:
			juego._caja(Vector3(x, y - 0.15, z), Vector3(C, 0.3, C), Basis.IDENTITY, true)
		juego._caja(Vector3(x, y + al + 0.15, z), Vector3(C, 0.3, C), Basis.IDENTITY, true)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var v: Vector2i = c + d
			var otro := float(celdas.get(v, vecinas.get(v, 0.0)))
			if otro >= al:
				continue
			var n := Vector3(-d.x, 0, -d.y)
			var lado := Vector3(d.y, 0, -d.x) * h          # para que la cara mire hacia dentro
			var m := Vector3(x, 0, z) + Vector3(d.x, 0, d.y) * h
			var y0 := y + otro
			var y1 := y + al
			_cara(st[m_pared], m - lado + Vector3(0, y1, 0), m + lado + Vector3(0, y1, 0), m + lado + Vector3(0, y0, 0), m - lado + Vector3(0, y0, 0), n)
			juego._caja(m + Vector3(d.x, 0, d.y) * 0.15 + Vector3(0, (y0 + y1) * 0.5, 0), Vector3(0.3 if d.x != 0 else C, y1 - y0, 0.3 if d.y != 0 else C), Basis.IDENTITY, true)
	for k in st:
		var mi := MeshInstance3D.new()
		mi.mesh = (st[k] as SurfaceTool).commit()
		mi.material_override = juego.material(k)
		mi.ignore_occlusion_culling = true
		raiz.add_child(mi)
	# para saber dónde está Evan: un polígono por fila de celdas
	for c in celdas:
		var x: float = o.x + c.x * C
		var z: float = o.z + c.y * C
		juego.datos["suelos"].append({"lv": lv, "n": nombre, "y": o.y, "ext": true, "lugar": true, "p": [[x - h, z - h], [x + h, z - h], [x + h, z + h], [x - h, z + h]]})
	return raiz

func _cara(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	# el orden de los vértices que toque para que se vea desde el lado de la normal
	var q := [a, b, c, a, c, d]
	if (b - a).cross(c - a).dot(n) > 0.0:
		q = [a, c, b, a, d, c]
	for v in q:
		st.set_normal(n)
		st.set_tangent(Plane(1, 0, 0, 1) if absf(n.x) < 0.5 else Plane(0, 0, 1, 1))
		st.add_vertex(v)

## Un modelo en el suelo (o donde se diga), del alto que se pida (0 = tal cual), con su choque si hace falta.
func _pon(m: String, p: Vector3, yaw := 0.0, alto := 0.0, padre: Node3D = null, choque := false, mat: Material = null) -> Node3D:
	var ruta := "res://%s.glb" % m
	if not ResourceLoader.exists(ruta):
		print("GW lugares: falta ", m)
		return null
	var raiz := Node3D.new()
	(padre if padre else self).add_child(raiz)
	var n: Node3D = (load(ruta) as PackedScene).instantiate()
	raiz.add_child(n)
	ZarekMateriales.arreglar(n)
	if "greywood/hogar" in m and juego.lleno:
		mat = juego.lleno._material()
	var c := GwPuertas._caja(raiz)
	if alto > 0.0:
		n.scale *= alto / maxf(0.01, c.size.y)
		c = GwPuertas._caja(raiz)
	n.position -= Vector3(c.get_center().x, c.position.y, c.get_center().z)
	raiz.global_position = p
	raiz.rotation.y = yaw
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		if mat:
			(mi as MeshInstance3D).material_override = mat
		(mi as MeshInstance3D).visibility_range_end = 60.0 if c.size.y > 1.5 else 22.0
	if choque:
		juego._caja(p + Vector3(0, c.size.y * 0.5, 0), c.size * Vector3(0.92, 1.0, 0.92), Basis(Vector3.UP, yaw))
	return raiz

## Baja el color de un modelo que viene demasiado limpio.
func _apagar(n: Node3D, col: Color) -> void:
	if n == null:
		return
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for i in (mi as MeshInstance3D).mesh.get_surface_count():
			var m := (mi as MeshInstance3D).get_active_material(i)
			if m is BaseMaterial3D:
				var c := m.duplicate() as BaseMaterial3D
				c.albedo_color *= col
				c.roughness = maxf(c.roughness, 0.8)
				(mi as MeshInstance3D).set_surface_override_material(i, c)

## Tumba un modelo: el eje que se diga, y lo apoya otra vez en el suelo.
func _tumbar(n: Node3D, giro: Vector3, p: Vector3) -> void:
	if n == null:
		return
	n.rotation = giro
	var c: AABB = juego.terror._caja_mundo(n)
	n.global_position += p - Vector3(c.get_center().x, c.position.y, c.get_center().z)

func _luz(p: Vector3, e: float, r: float, padre: Node3D, col := Color(1.0, 0.62, 0.3)) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = e
	l.omni_range = r
	l.shadow_enabled = false
	padre.add_child(l)
	l.global_position = p
	return l

func _cirio(p: Vector3, padre: Node3D, alto := 0.18, luz := 0.9) -> Node3D:
	var n := _pon("zarek/kit/cirio", p, 0.0, alto, padre)
	if n == null:
		return null
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.62, 0.57, 0.46)
		m.roughness = 0.7
		(mi as MeshInstance3D).material_override = m
	var ll: Node3D = (load("res://zarek/kit/llama.glb") as PackedScene).instantiate()
	GwLlama.pon(ll)
	n.add_child(ll)
	ll.position.y = alto
	_luz(p + Vector3(0, alto + 0.12, 0), luz, 4.2, n)
	return n

# ================================================================================================== el cobertizo y su foso
func _cobertizo() -> void:
	var cel := {}
	for i in range(-2, 2):
		for k in range(-1, 2):
			cel[Vector2i(i, k)] = 2.25
	var o := COB + Vector3(C * 0.5, 0, 0)
	# la puerta al oeste, a pie; y en el rincón del norte, la rampa por la que él baja a su túnel
	var s := _sala("Cobertizo", "ext", o, cel, "madera", "suelo_porche", "madera", {Vector2i(-3, 0): 2.02}, [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)])
	var ext := juego.get_node_or_null("Exterior")
	if ext:
		for mi in ext.find_children("*", "MeshInstance3D", true, false):
			GwMundo.corta(mi, AABB(Vector3(23.2, 0.0, -8.65), Vector3(1.1, 2.04, 1.3)))
	# las jambas y el dintel entre la tabla de fuera y la de dentro
	for q in [[Vector3(24.1, 1.02, -8.69), Vector3(0.62, 2.06, 0.08)], [Vector3(24.1, 1.02, -7.31), Vector3(0.62, 2.06, 0.08)], [Vector3(24.1, 2.08, -8.0), Vector3(0.62, 0.08, 1.46)], [Vector3(24.1, 0.0, -8.0), Vector3(0.62, 0.05, 1.3)]]:
		var bm := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = q[1]
		bm.mesh = bx
		bm.material_override = juego.material("madera")
		add_child(bm)
		bm.global_position = q[0]
	# dentro: su sitio de trabajo de fuera. Todo colocado, demasiado limpio
	_apagar(_pon("zarek/muebles/wooden_table_02", Vector3(28.6, 0.02, -6.55), 0.0, 0.86, s, true), Color(0.45, 0.42, 0.4))
	_pon("greywood/hogar/panel_herramientas", Vector3(28.4, 1.05, -6.12), PI, 0.0, s)
	_pon("zarek/muebles/wooden_crate_01", Vector3(26.6, 0.02, -6.6), 0.2, 0.0, s, true)
	_pon("zarek/objetos/obj_dirty_shovel", Vector3(24.7, 0.02, -6.4), 0.3, 1.25, s)
	_pon("greywood/hogar/ropa2", Vector3(25.7, 0.02, -6.45), 1.0, 0.0, s)
	var fa := _pon("zarek/muebles/wooden_lantern_01", Vector3(28.0, 0.9, -6.5), 0.0, 0.3, s)
	if fa:
		_luz(Vector3(27.9, 1.5, -6.9), 1.5, 5.5, s)
	# la barandilla de tabla junto a la rampa
	for q in [[Vector3(27.65, 0.55, -8.6), Vector3(3.8, 0.12, 0.05)], [Vector3(27.65, 0.95, -8.6), Vector3(3.8, 0.12, 0.05)], [Vector3(25.85, 0.5, -8.58), Vector3(0.09, 1.0, 0.09)], [Vector3(27.65, 0.5, -8.58), Vector3(0.09, 1.0, 0.09)], [Vector3(29.4, 0.5, -8.58), Vector3(0.09, 1.0, 0.09)]]:
		var bm := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = q[1]
		bm.mesh = bx
		bm.material_override = juego.material("madera")
		s.add_child(bm)
		bm.global_position = q[0]
	juego._caja(Vector3(27.65, 0.5, -8.6), Vector3(3.8, 1.0, 0.08))

# ================================================================================================== el pozo
# ================================================================================================== el bosque
func _campamento() -> void:
	var tela := StandardMaterial3D.new()
	tela.albedo_texture = load("res://zarek/texturas/Fabric028/color.jpg") if ResourceLoader.exists("res://zarek/texturas/Fabric028/color.jpg") else null
	tela.albedo_color = Color(0.3, 0.32, 0.22)
	tela.uv1_triplanar = true
	tela.uv1_scale = Vector3.ONE * 0.8
	tela.roughness = 1.0
	tela.cull_mode = BaseMaterial3D.CULL_DISABLED
	var t := _pon("greywood/objetos/tienda", CAMPA, -2.4, 0.0, null, false, null)
	if t:
		for mi in t.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			for i in g.mesh.get_surface_count():
				var nom := String(g.mesh.surface_get_material(i).resource_name) if g.mesh.surface_get_material(i) else ""
				g.set_surface_override_material(i, tela if nom.begins_with("lona") else juego.material("madera"))
	_pon("zarek/muebles/dead_tree_trunk", CAMPA + Vector3(-3.7, 0, -0.4), PI / 2 + 0.15, 0.36, null, true)
	_pon("zarek/kit/monton_carbon", CAMPA + Vector3(-1.9, -0.06, -0.6), 0.0, 0.16)
	_pon("greywood/hogar/olla", CAMPA + Vector3(-2.35, 0.0, -1.15), 0.4, 0.0)
	_pon("greywood/hogar/plato_comido", CAMPA + Vector3(-2.75, 0.01, -0.1), 0.4, 0.0)
	_pon("greywood/hogar/lata_abierta", CAMPA + Vector3(-1.4, 0.0, -1.3), 0.4, 0.0)
	_pon("greywood/hogar/ropa1", CAMPA + Vector3(1.2, 0.02, -1.9), 0.9, 0.0)
	_pon("zarek/objetos/obj_old_lantern", CAMPA + Vector3(-2.9, 0.0, 0.75), 0.0, 0.32)

## Tiras de tela roja en los troncos de al lado de cada senda: alguien no quería perderse.
func _cintas() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.42, 0.045, 0.04)
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bo: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://greywood/bosque.json"))
	var puestos: Array = []
	for se in SENDAS:
		var a: Vector2 = se[0]
		var b: Vector2 = se[1]
		var n := int(a.distance_to(b) / 5.0)
		for i in range(0, n + 1):
			var q := a.lerp(b, float(i) / n)
			var mejor := []
			var md := 3.4
			for c in bo["choques"]:
				var d := Vector2(float(c[0]), float(c[1])).distance_to(q)
				if d < md and not c in puestos:
					md = d
					mejor = c
			if mejor.is_empty():
				continue
			puestos.append(mejor)
			var r := float(mejor[2]) + 0.035
			var raiz := Node3D.new()
			add_child(raiz)
			raiz.position = Vector3(float(mejor[0]), 1.45, float(mejor[1]))
			raiz.rotation.y = atan2(q.x - float(mejor[0]), q.y - float(mejor[1]))
			var an := MeshInstance3D.new()
			var cy := CylinderMesh.new()
			cy.top_radius = r
			cy.bottom_radius = r
			cy.height = 0.075
			cy.cap_top = false
			cy.cap_bottom = false
			cy.radial_segments = 14
			an.mesh = cy
			an.material_override = m
			an.visibility_range_end = 40.0
			raiz.add_child(an)
			for k in 2:
				var ti := MeshInstance3D.new()
				var qm := QuadMesh.new()
				qm.size = Vector2(0.06, 0.34 - 0.1 * k)
				ti.mesh = qm
				ti.material_override = m
				ti.position = Vector3(-0.03 + 0.07 * k, -0.17 + 0.05 * k, r + 0.02)
				ti.rotation.z = 0.14 - 0.35 * k
				ti.visibility_range_end = 40.0
				raiz.add_child(ti)

# ================================================================================================== lo que se toca y lo que se pisa
func puntos() -> Array:
	var r := []
	var pj: Vector3 = juego.player.global_position
	for d in mundo.puertas:
		if (d["p"] as Vector3).distance_to(pj) < 3.5 and not d.get("echado", false):
			r.append({"k": "lugar", "id": "puerta", "d": d, "p": d["p"], "r": 2.2, "peso": 0.8, "txt": "CERRAR" if d["abierta"] else "ABRIR"})
	r += vecinos.puntos()
	return r

func marcas(k: String) -> bool:
	return bool(juego.historia.marcas.get(k, false))

func usar(o: Dictionary) -> void:
	if String(o["id"]) == "puerta":
		mundo.abre_puerta(o["d"], not o["d"]["abierta"])
	elif String(o["id"]).begins_with("vec_"):
		vecinos.usar(o)

func tick(delta: float) -> void:
	_t += delta
	mundo.tick(delta)
	vecinos.tick(delta)

func estado() -> Dictionary:
	return {"puertas": mundo.puertas.filter(func(d): return d["abierta"]).map(func(d): return d["id"]), "vecinos": vecinos.estado()}

func aplicar(s: Dictionary) -> void:
	vecinos.aplicar(s.get("vecinos", {}))
	for d in mundo.puertas:
		if d["id"] in s.get("puertas", []):
			d["abierta"] = true
			d["n"].rotation.y = float(d["yaw"]) + float(d["abre"])
