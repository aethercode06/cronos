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
var cogido_pie := {}         # el cepo que tienes en la pierna: {n, toques}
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
var _t_gota := 3.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()

static func es(sala: String) -> bool:
	return sala in NOMBRES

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
	_pozo()
	_campamento()
	_tumbas()
	_cuarto()
	_cintas()
	for q in CEPOS:
		var n: Node3D = partida.trampas._modelo("cepo")
		add_child(n)
		n.global_position = Vector3(q.x, 0.03, q.y)
		n.rotation.y = _rng.randf() * TAU
		var ho := _pon("zarek/muebles/bark_debris_01", Vector3(q.x + 0.1, 0.01, q.y), 1.0, 0.0)
		if ho:
			ho.scale *= 0.7
		cepos.append({"p": Vector3(q.x, 0.05, q.y), "n": n})
	for s in salas:
		(salas[s] as Node3D).visible = false
	print("GW lugares: %d salas · %d cepos en el bosque" % [salas.size(), cepos.size()])

## Lo que el plano ponía por fuera del cobertizo ya no hace falta: ahora se entra.
func _quitar_puntos_viejos() -> void:
	var h: GwHistoria = juego.historia
	h.puntos = h.puntos.filter(func(q): return String(q["t"]) != "Cobertizo de Damian")
	h.escondites = h.escondites.filter(func(q): return String(q["t"]) != "Dentro del cobertizo")

# ================================================================================================== levantar salas
## celdas: {Vector2i: alto}. o = el centro de la celda (0, 0), a la altura del suelo.
func _sala(nombre: String, lv: String, o: Vector3, celdas: Dictionary, m_pared: String, m_suelo: String, m_techo: String, vecinas := {}) -> Node3D:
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
		_cara(st[m_suelo], Vector3(x - h, y, z - h), Vector3(x + h, y, z - h), Vector3(x + h, y, z + h), Vector3(x - h, y, z + h), Vector3.UP)
		_cara(st[m_techo], Vector3(x - h, y + al, z + h), Vector3(x + h, y + al, z + h), Vector3(x + h, y + al, z - h), Vector3(x - h, y + al, z - h), Vector3.DOWN)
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
	var s := _sala("Cobertizo", "ext", o, cel, "madera", "suelo_porche", "madera")
	# la puerta, por fuera (oeste) y por dentro
	for q in [[Vector3(23.93, 0.02, -8.0), PI / 2, self], [Vector3(24.44, 0.02, -8.0), PI / 2, s]]:
		_pon("zarek/objetos/p_podrida", q[0], q[1], 2.02, q[2])
	var ca := _pon("zarek/objetos/candado_viejo", Vector3(23.86, 1.02, -7.62), PI / 2, 0.13)
	if ca:
		ca.name = "CandadoCob"
	# dentro: su sitio de trabajo de fuera. Todo colocado, demasiado limpio
	_apagar(_pon("zarek/muebles/wooden_table_02", Vector3(28.9, 0.02, -8.7), -PI / 2, 0.86, s, true), Color(0.45, 0.42, 0.4))
	_pon("greywood/hogar/panel_herramientas", Vector3(27.2, 1.05, -9.86), 0.0, 0.0, s)
	_pon("zarek/muebles/wooden_crate_01", Vector3(25.2, 0.02, -9.3), 0.2, 0.0, s, true)
	_pon("zarek/muebles/wooden_barrels_01", Vector3(28.95, 0.02, -6.4), 0.4, 0.95, s, true)
	_pon("zarek/objetos/obj_dirty_shovel", Vector3(24.9, 0.02, -6.4), 0.3, 1.25, s)
	_pon("greywood/hogar/cuerda_rollo", Vector3(28.7, 0.9, -8.3), 0.0, 0.0, s)
	_pon("greywood/hogar/ropa2", Vector3(25.7, 0.02, -6.45), 1.0, 0.0, s)
	_pon("greywood/hogar/ropa1", Vector3(26.3, 0.02, -6.35), 2.2, 0.0, s)
	var fa := _pon("zarek/muebles/wooden_lantern_01", Vector3(28.95, 0.9, -9.1), 0.0, 0.3, s)
	if fa:
		_luz(Vector3(28.6, 1.5, -8.7), 1.5, 5.5, s)
	# zapatos en fila, por parejas: los que no volvieron
	for i in 5:
		_pon("zarek/objetos/ropa_old_dirty_boots" if i % 2 == 0 else "zarek/objetos/ropa_boots", Vector3(26.2 + i * 0.42, 0.02, -9.55), PI, 0.24, s)
	# la trampilla del foso
	_tapa_n = _pon("zarek/kit/tarima", Vector3(27.1, 0.03, -7.5), 0.0, 0.0, s, false, juego.material("madera"))
	if _tapa_n:
		var ct := GwPuertas._caja(_tapa_n)
		_tapa_n.scale = Vector3(1.0 / maxf(0.1, ct.size.x), 0.06 / maxf(0.01, ct.size.y), 1.0 / maxf(0.1, ct.size.z))
	_pon("zarek/kit/argolla", Vector3(27.1, 0.1, -7.15), 0.0, 0.0, s, false, partida.trampas._oxido)
	# el foso: tierra, una jaula vacía y lo que queda del cartero
	var cf := {}
	for i in range(-1, 2):
		for k in range(-1, 2):
			cf[Vector2i(i, k)] = 2.1
	cf[Vector2i(2, 0)] = 1.7
	cf[Vector2i(3, 0)] = 1.7
	var f := _sala("Foso del cobertizo", "ext", FOSO, cf, "roca", "suelo_tunel", "madera")
	var es := _pon("zarek/muebles/wooden_ladder", FOSO + Vector3(-1.55, 0, 0.0), PI / 2, 2.3, f)
	if es:
		es.rotation.z = 0.12
	_pon("greywood/hogar/cubo_fregona", FOSO + Vector3(-1.2, 0, -1.4), 0.7, 0.0, f)
	_pon("zarek/objetos/x_tortura_rusted_chain_shackles", FOSO + Vector3(1.3, 0.0, 1.5), 0.0, 0.0, f)
	var bu := _pon("zarek/kit/bulto_envuelto", FOSO + Vector3(3.6, 0, 0), 0.0, 0.0, f)
	if bu:
		for mi in bu.find_children("*", "MeshInstance3D", true, false):
			var mm := StandardMaterial3D.new()
			mm.albedo_color = Color(0.4, 0.37, 0.31)
			mm.roughness = 0.8
			(mi as MeshInstance3D).material_override = mm
		_tumbar(bu, Vector3(0, 0, PI / 2), FOSO + Vector3(3.5, 0.0, 0.0))
	_cirio(FOSO + Vector3(1.4, 0, -1.4), f, 0.09, 0.55)

# ================================================================================================== el pozo
func _pozo() -> void:
	# un palmo hundido: el faldón de obra negra del modelo queda bajo tierra; y la piedra, vieja y mojada
	var po := _pon("zarek/objetos/t_pozo_viejo", POZO + Vector3(0, -0.42, 0), 0.5, 3.6, null)
	_apagar(po, Color(0.42, 0.42, 0.38))
	juego._caja(POZO + Vector3(0, 0.5, 0), Vector3(2.0, 1.0, 2.0), Basis(Vector3.UP, 0.5))
	juego._caja(POZO + Vector3(0, 0.5, 0), Vector3(2.0, 1.0, 2.0), Basis(Vector3.UP, 0.5 + PI / 4))
	_cuerda_n = Node3D.new()
	add_child(_cuerda_n)
	partida.trampas._cable(_cuerda_n, POZO + Vector3(0.1, 1.75, 0.1), POZO + Vector3(0.1, 0.05, 0.1), Color(0.5, 0.42, 0.3))
	_cuerda_n.visible = false
	# el fondo: una cisterna redonda con un palmo de agua
	var cel := {}
	for i in range(-2, 3):
		for k in range(-2, 3):
			if absi(i) + absi(k) < 4:
				cel[Vector2i(i, k)] = 4.4
	var tu := {}
	for q in [[0, 3], [0, 4], [0, 5], [-1, 5], [-2, 5], [-3, 5], [-3, 6], [-3, 7], [-3, 8], [-2, 8], [-2, 9]]:
		tu[Vector2i(q[0], q[1])] = 1.32
	tu[Vector2i(-2, 9)] = 3.4
	var s := _sala("Fondo del pozo", "ext", CIST, cel, "piedra", "suelo_tunel", "roca", tu)
	var t := _sala("Desagüe", "ext", CIST, tu, "piedra", "suelo_tunel", "piedra", cel)
	for q in [[s, Vector3(0, 0.13, 0), Vector2(6.4, 6.4)], [t, Vector3(0, 0.06, 5.2), Vector2(1.3, 3.9)], [t, Vector3(-1.95, 0.06, 6.5), Vector2(5.2, 1.3)], [t, Vector3(-3.9, 0.06, 9.1), Vector2(1.3, 3.9)]]:
		var mi := MeshInstance3D.new()
		var qm := PlaneMesh.new()
		qm.size = q[2]
		mi.mesh = qm
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.015, 0.02, 0.02, 0.86)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		m.metallic_specular = 0.8
		mi.material_override = m
		(q[0] as Node3D).add_child(mi)
		mi.global_position = CIST + q[1]
	# la boca, arriba: un redondel de noche, y su luz
	_luz_pozo = SpotLight3D.new()
	_luz_pozo.light_color = Color(0.55, 0.68, 0.9)
	_luz_pozo.light_energy = 5.0
	_luz_pozo.spot_range = 7.0
	_luz_pozo.spot_angle = 24.0
	s.add_child(_luz_pozo)
	_luz_pozo.global_position = CIST + Vector3(0, 4.3, 0)
	_luz_pozo.rotation.x = -PI / 2
	var boca := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.62
	cy.bottom_radius = 0.62
	cy.height = 0.02
	boca.mesh = cy
	var mb := StandardMaterial3D.new()
	mb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mb.albedo_color = Color(0.06, 0.085, 0.12)
	mb.disable_fog = true
	boca.material_override = mb
	s.add_child(boca)
	boca.global_position = CIST + Vector3(0, 4.38, 0)
	_cuerda_dentro = Node3D.new()
	s.add_child(_cuerda_dentro)
	partida.trampas._cable(_cuerda_dentro, CIST + Vector3(0.1, 4.38, 0.1), CIST + Vector3(0.1, 0.5, 0.1), Color(0.5, 0.42, 0.3))
	# quien se quedó aquí abajo, sentado contra la pared
	var e := _pon("zarek/objetos/x_huesos_skeleton", CIST, 0.0, 0.0, s)
	_tumbar(e, Vector3(-PI / 2, 1.25, 0), CIST + Vector3(0.15, 0.0, -2.0))
	_apagar(e, Color(0.55, 0.5, 0.4))
	_pon("greywood/hogar/ropa3", CIST + Vector3(1.15, 0.05, -2.35), 0.5, 0.0, s)
	_pon("zarek/muebles/wooden_bucket_02", CIST + Vector3(-1.9, 0.03, -0.9), 0.8, 0.0, s)
	# los barrotes de subida al final del desagüe
	var fin := CIST + Vector3(-2 * C, 0, 9 * C)
	for k in 9:
		var tr := _pon("zarek/kit/travesano_hierro", fin + Vector3(0.0, 0.35 + 0.33 * k, 0.55), 0.0, 0.0, t, false, partida.trampas._oxido)
		if tr:
			var c := GwPuertas._caja(tr)
			tr.scale = Vector3.ONE * (0.42 / maxf(0.01, maxf(c.size.x, maxf(c.size.y, c.size.z))))
			if c.size.y > c.size.x:
				tr.rotation.z = PI / 2
	_luz(fin + Vector3(0, 2.9, 0), 0.9, 4.5, t, Color(0.55, 0.68, 0.9))
	# por fuera, la reja por la que se sale
	var re := _pon("zarek/kit/desague", SALIDA + Vector3(0, 0.02, 0), 0.0, 0.0, null, false, partida.trampas._oxido)
	if re:
		var c := GwPuertas._caja(re)
		re.scale = Vector3.ONE * (0.95 / maxf(0.01, maxf(c.size.x, c.size.z)))
	_ojos = Node3D.new()
	add_child(_ojos)
	for x in [-0.035, 0.035]:
		var b := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.009
		sp.height = 0.018
		sp.radial_segments = 8
		sp.rings = 4
		b.mesh = sp
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(0.85, 0.9, 0.75)
		m.disable_fog = true
		b.material_override = m
		b.position.x = x
		_ojos.add_child(b)
	_ojos.visible = false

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

func _tumbas() -> void:
	# tres montones de tierra con su cruz. El último, sin nadie todavía
	for i in 3:
		var p := TUMBAS + Vector3(-1.9 + 1.9 * i, 0.0, 0.0)
		var m := _pon("greywood/objetos/monticulo", p + Vector3(0, -0.02, 0), 0.0, 0.0, null, false, juego.material("camino"))
		if m and i == 2:
			m.scale.y = 0.35
		_pon("zarek/objetos/obj_empty_cross", p + Vector3(0, 0.0, -1.15), 0.0, 0.95, null)
		var l := Label3D.new()
		l.text = ["NORA", "TOMÁS", "EVAN"][i]
		l.font_size = 64
		l.pixel_size = 0.0022
		l.modulate = Color(0.12, 0.09, 0.07)
		l.outline_size = 0
		l.shaded = true
		l.position = p + Vector3(0, 0.67, -1.09)
		l.visibility_range_end = 14.0
		add_child(l)
	# la de Damian, algo apartada, entre los árboles: una piedra pequeña y la tierra sin tocar
	var td := GwPartida.TUMBA
	var pe := _pon("greywood/objetos/g_menhir", td + Vector3(0, -0.12, -0.75), 0.15, 0.78, null, true)
	if pe:
		_apagar(pe, Color(0.55, 0.54, 0.5))
	var mo := _pon("greywood/objetos/monticulo", td + Vector3(0, -0.03, 0.1), 0.0, 0.0, null, false, juego.material("camino"))
	if mo:
		mo.scale = Vector3(0.55, 0.4, 0.5)
	var ld := Label3D.new()
	ld.text = "DAMIAN\n14 · 7 · 24\n14 · 7 · 24"
	ld.font_size = 40
	ld.pixel_size = 0.0021
	ld.modulate = Color(0.07, 0.065, 0.06)
	ld.outline_size = 0
	ld.shaded = true
	ld.position = td + Vector3(0, 0.38, -0.55)
	ld.visibility_range_end = 9.0
	add_child(ld)
	_pon("zarek/objetos/obj_old_shovel", TUMBAS + Vector3(3.0, 0.0, 0.5), 0.5, 0.045)

func _cuarto() -> void:
	var cel := {}
	for i in range(-1, 2):
		for k in range(-1, 2):
			cel[Vector2i(i, k)] = 2.3
	var s := _sala("Cuarto escondido", "1", CUARTO, cel, "ladrillo", "suelo_porche", "madera")
	_pon("zarek/muebles/old_bed_frame", CUARTO + Vector3(1.3, 0, 0.55), 0.0, 1.2, s, true)
	var jn := _pon("zarek/kit/jergon", CUARTO + Vector3(1.3, 0.42, 0.55), 0.0, 0.0, s)
	if jn:
		jn.scale = Vector3(0.84, 1.0, 0.98)
		_apagar(jn, Color(0.45, 0.4, 0.3))
	_pon("zarek/muebles/small_wooden_table_01", CUARTO + Vector3(-1.45, 0, -1.4), 0.0, 0.62, s, true)
	_pon("greywood/hogar/frasco1", CUARTO + Vector3(-1.5, 0.62, -1.45), 0.0, 0.0, s)
	_pon("greywood/hogar/frasco3", CUARTO + Vector3(-1.3, 0.62, -1.35), 0.0, 0.0, s)
	_pon("greywood/hogar/pastillas", CUARTO + Vector3(-1.55, 0.62, -1.25), 0.0, 0.0, s)
	_pon("greywood/hogar/cubo_fregona", CUARTO + Vector3(-1.4, 0, 1.3), 0.0, 0.0, s)
	# Inés, sentada en la cama con la espalda en la pared, como dormida
	var e := _pon("greywood/objetos/ines", CUARTO + Vector3(1.42, 0.52, 0.7), -PI / 2, 0.0, s)
	if e:
		_apagar(e, Color(0.62, 0.6, 0.6))
	_cirio(CUARTO + Vector3(-1.4, 0.62, -1.6), s, 0.1, 0.9)
	# palotes: los días que aguantó
	var lam := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.5, 1.0)
	lam.mesh = qm
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = load("res://zarek/terror/esc_palotes.png")
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_color = Color(0.85, 0.82, 0.78)
	lam.material_override = mt
	s.add_child(lam)
	lam.global_position = CUARTO + Vector3(0.0, 1.35, -1.5 * C + 0.02)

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

# ================================================================================================== ir de un sitio a otro
func ir(p: Vector3, yaw: float, snd: String, luego := Callable()) -> void:
	if yendo:
		return
	yendo = true
	var pl: AetherPlayerFP = juego.player
	pl.pies_quietos = true
	ZarekSonido.en(juego, snd, pl.camera.global_position, -4.0, 12.0)
	var tw := create_tween()
	tw.tween_property(_negro, "color:a", 1.0, 0.35)
	tw.tween_interval(0.35)
	tw.tween_callback(func():
		pl.global_position = p + Vector3(0, 0.06, 0)
		pl.velocity = Vector3.ZERO
		pl.crouching = false
		pl.set_look(yaw, 0.0)
		_ver_salas()
		if luego.is_valid():
			luego.call())
	tw.tween_interval(0.25)
	tw.tween_property(_negro, "color:a", 0.0, 0.7)
	tw.tween_callback(func():
		yendo = false
		if not partida.preso and cogido_pie.is_empty():
			pl.pies_quietos = false
		partida.guardar())

func donde() -> String:
	var p: Vector3 = juego.player.global_position
	for s in salas:
		var c: Vector3 = {"Cobertizo": COB, "Foso del cobertizo": FOSO, "Fondo del pozo": CIST, "Desagüe": CIST + Vector3(-2.6, 0, 7.5), "Cuarto escondido": CUARTO}[s]
		if absf(p.y - c.y) < 1.9 and Vector2(p.x - c.x, p.z - c.z).length() < 6.5:
			var n: String = juego._donde(p).get_slice(" · ", 0)
			return n if es(n) else ""
	return ""

func _ver_salas() -> void:
	var p: Vector3 = juego.player.global_position
	for s in salas:
		var c: Vector3 = {"Cobertizo": COB, "Foso del cobertizo": FOSO, "Fondo del pozo": CIST, "Desagüe": CIST + Vector3(-2.6, 0, 7.5), "Cuarto escondido": CUARTO}[s]
		(salas[s] as Node3D).visible = p.distance_to(c) < (3.6 if s == "Cobertizo" else 13.0) and absf(p.y - c.y) < 3.0
	_cuerda_n.visible = cuerda_puesta and not cuerda_quitada
	_cuerda_dentro.visible = cuerda_puesta and not cuerda_quitada

# ================================================================================================== lo que se toca
func puntos() -> Array:
	var r := []
	if yendo:
		return r
	var h: GwHistoria = juego.historia
	var d := donde()
	var pj: Vector3 = juego.player.global_position
	match d:
		"":
			if pj.y > -1.0 and pj.y < 2.0:
				r.append({"k": "lugar", "id": "cob", "p": Vector3(23.9, 1.05, -8.0), "r": 2.1, "peso": 0.8, "txt": "ENTRAR AL COBERTIZO" if abierto_cob() else ("ABRIR EL CANDADO" if h.tiene("llave del cobertizo") else "MIRAR EL COBERTIZO")})
				r.append({"k": "lugar", "id": "pozo", "p": POZO + Vector3(0, 1.0, 0), "r": 2.7, "peso": 0.8, "txt": "MIRAR EL POZO" if cuerda_quitada else ("BAJAR POR LA CUERDA" if cuerda_puesta else ("ATAR LA CUERDA" if int(partida.inventos.llevo["cuerda"]) > 0 else "MIRAR EL POZO"))})
				r.append({"k": "lugar", "id": "evan", "p": TUMBAS + Vector3(1.9, 0.55, -1.0), "r": 2.3, "peso": 1.0, "txt": "LEER LA CRUZ"})
				for c in cepos:
					r.append({"k": "lugar", "id": "cepo", "c": c, "p": c["p"], "r": 2.0, "peso": 0.6, "txt": "DESARMAR EL CEPO"})
			elif pj.y > 3.5 and pj.y < 5.5 and marcas("armario_hueco"):
				r.append({"k": "lugar", "id": "armario", "p": Vector3(-4.6, 5.4, 2.7), "r": 2.2, "peso": 0.6, "txt": "ENTRAR POR EL ARMARIO" if marcas("armario_abierto") else "EMPUJAR EL FONDO DEL ARMARIO"})
		"Cobertizo":
			r.append({"k": "lugar", "id": "cob_sale", "p": Vector3(24.35, 1.05, -8.0), "r": 1.9, "peso": 0.8, "txt": "SALIR"})
			r.append({"k": "lugar", "id": "foso", "p": Vector3(27.1, 0.12, -7.4), "r": 2.2, "peso": 0.7, "txt": "BAJAR POR LA TRAMPILLA"})
		"Foso del cobertizo":
			r.append({"k": "lugar", "id": "foso_sale", "p": FOSO + Vector3(-1.5, 1.1, 0), "r": 2.0, "peso": 0.9, "txt": "SUBIR"})
		"Fondo del pozo":
			if not cuerda_quitada:
				r.append({"k": "lugar", "id": "pozo_sale", "p": CIST + Vector3(0.1, 1.3, 0.1), "r": 2.0, "peso": 1.0, "txt": "SUBIR POR LA CUERDA"})
		"Desagüe":
			r.append({"k": "lugar", "id": "desague_sale", "p": CIST + Vector3(-2 * C, 1.1, 9 * C + 0.45), "r": 2.0, "peso": 0.5, "txt": "SUBIR"})
		"Cuarto escondido":
			r.append({"k": "lugar", "id": "armario_sale", "p": CUARTO + Vector3(-1.9, 1.1, 0.0), "r": 2.0, "peso": 0.9, "txt": "SALIR POR EL ARMARIO"})
	return r

func marcas(k: String) -> bool:
	return bool(juego.historia.marcas.get(k, false))

func abierto_cob() -> bool:
	return marcas("cobertizo")

func usar(o: Dictionary) -> void:
	var h: GwHistoria = juego.historia
	match String(o["id"]):
		"cob":
			if abierto_cob():
				ir(Vector3(25.1, 0.03, -8.0), -PI / 2, "puerta_crujido")
			elif h.tiene("llave del cobertizo"):
				h.marcas["cobertizo"] = true
				_quita_candado()
				ZarekSonido.en(juego, "llaves", o["p"], 0.0, 12.0)
				juego.aviso("El candado cede. Dentro huele a jabón.")
				partida.guardar()
			else:
				ZarekSonido.en(juego, "pomo_cerrado", o["p"], -4.0, 12.0)
				juego.aviso("Un candado brillante, engrasado. Por la rendija: cuerdas, ganchos y una fila de zapatos. La llave la llevará él encima.")
		"cob_sale":
			ir(Vector3(22.9, 0.03, -8.0), PI / 2, "puerta_crujido")
		"foso":
			ir(FOSO + Vector3(-0.7, 0, 0), -PI / 2, "tablon")
		"foso_sale":
			ir(Vector3(26.2, 0.03, -7.5), -PI / 2, "tablon")
		"pozo":
			if cuerda_quitada:
				juego.aviso("La cuerda está arriba, enrollada con cuidado en el torno. Yo no la dejé así.")
			elif cuerda_puesta:
				ir(CIST + Vector3(0.7, 0, 0.7), PI, "gw_cuerda", func(): ZarekSonido.en(juego, "chapoteo", CIST, 0.0, 14.0))
			elif int(partida.inventos.llevo["cuerda"]) > 0:
				partida.inventos.llevo["cuerda"] -= 1
				cuerda_puesta = true
				_ver_salas()
				ZarekSonido.en(juego, "gw_cuerda", o["p"], 0.0, 14.0)
				juego.aviso("La cuerda baja y baja. Al final, un chapoteo.")
				partida.guardar()
			else:
				ZarekSonido.en(juego, "goteo", CIST + Vector3(0, 6, 0), 0.0, 14.0)
				juego.aviso("Muy abajo, el agua se mueve. Y algo claro, contra la pared. Con una cuerda se podría bajar.")
		"pozo_sale":
			ir(POZO + Vector3(1.9, 0, 0.9), -0.8, "gw_cuerda")
		"desague_sale":
			_algo = -1.0
			_ojos.visible = false
			ir(SALIDA + Vector3(0.9, 0, 0.9), 2.6, "gw_traqueteo", func():
				if not marcas("desague"):
					h.marcas["desague"] = true
					juego.aviso("Aire. Las cintas rojas siguen hacia el oeste. Debajo de la reja, el agua se calma."))
		"evan":
			juego.aviso("EVAN. La madera está recién cortada. El hoyo, a medio hacer.")
			ZarekSonido.en(juego, "gw_rama", juego.player.global_position + Vector3(6, 1, 3), 0.0, 24.0)
			if juego.evan:
				juego.evan.asustar(0.6)
		"cepo":
			var c: Dictionary = o["c"]
			cepos.erase(c)
			(c["n"] as Node3D).queue_free()
			ZarekSonido.en(juego, "impacto_metal", c["p"], -4.0, 12.0, 1.1)
			if int(partida.trampas.llevo["cepo"]) < 2:
				partida.trampas.llevo["cepo"] += 1
				juego.aviso("Lo desarmas y te lo quedas. Ahora es tuyo.")
			else:
				juego.aviso("Saltado. Este ya no agarra a nadie.")
			partida.guardar()
		"armario":
			if not marcas("armario_abierto"):
				h.marcas["armario_abierto"] = true
				ZarekSonido.en(juego, "tablon", o["p"], 0.0, 14.0, 0.8)
				juego.aviso("La tabla se hunde hacia dentro. Detrás no hay pared.")
			else:
				ir(CUARTO + Vector3(-1.0, 0, 0), -PI / 2, "armario")
		"armario_sale":
			ir(Vector3(-5.9, 4.42, 2.7), PI / 2, "armario")

func _quita_candado() -> void:
	var c := get_node_or_null("CandadoCob")
	if c:
		(c as Node3D).visible = false

## Alguien sube la cuerda (cuando ya tienes lo de Tomás): solo queda el desagüe.
func subir_cuerda() -> void:
	if cuerda_quitada:
		return
	cuerda_quitada = true
	var a := CIST + Vector3(0, 4.2, 0)
	ZarekSonido.en(juego, "gw_cuerda", a, 6.0, 20.0, 0.8)
	var tw := create_tween()
	tw.tween_property(_cuerda_dentro, "position:y", 4.6, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		_cuerda_dentro.position.y = 0.0
		_ver_salas()
		ZarekSonido.en(juego, "damian_risa", a, 4.0, 24.0, 0.85)
		_luz_pozo.light_energy = 0.7
		juego.aviso("La cuerda sube sola. Alguien la está recogiendo. Al sur hay un desagüe: agachado se cabe.")
		if juego.evan:
			juego.evan.asustar(1.0))
	tw.tween_interval(1.4)
	tw.tween_property(_luz_pozo, "light_energy", 3.0, 1.0)

# ================================================================================================== cada fotograma
func tick(delta: float) -> void:
	_t += delta
	_ver_salas_t -= delta
	if _ver_salas_t <= 0.0:
		_ver_salas_t = 0.4
		_ver_salas()
		_aqui = donde()
	var pl: AetherPlayerFP = juego.player
	var v := Vector2(pl.velocity.x, pl.velocity.z).length()
	if _aqui in ["Fondo del pozo", "Desagüe"]:
		_t_paso -= delta * v
		if _t_paso <= 0.0 and v > 0.2:
			_t_paso = 0.95
			ZarekSonido.en(juego, "paso_agua", pl.global_position, -6.0, 10.0, _rng.randf_range(0.9, 1.1))
		_t_gota -= delta
		if _t_gota <= 0.0:
			_t_gota = _rng.randf_range(1.2, 4.0)
			ZarekSonido.en(juego, "goteo", pl.global_position + Vector3(_rng.randf_range(-3, 3), 1.0, _rng.randf_range(-3, 3)), -6.0, 10.0)
	_desague_tick(delta, pl)
	# los cepos del bosque
	if cogido_pie.is_empty() and pl.global_position.y < 0.5 and pl.global_position.y > -0.5 and juego.historia.escondido.is_empty() and not partida.preso and not yendo:
		for c in cepos:
			if Vector2(c["p"].x - pl.global_position.x, c["p"].z - pl.global_position.z).length() < 0.32:
				_pisar(c)
				break
	if not cogido_pie.is_empty() and partida.preso:
		cogido_pie = {}
var _ver_salas_t := 0.0
var _aqui := ""

func _pisar(c: Dictionary) -> void:
	cepos.erase(c)
	cogido_pie = {"n": c["n"], "toques": 0, "p": c["p"]}
	juego.player.pies_quietos = true
	ZarekSonido.en(juego, "cepo_salta", c["p"], 6.0, 60.0)
	partida.danar(14.0, "casa")
	partida.sangrando = true
	juego.player.shake(2.5)
	juego.aviso("Un cepo entre las hojas. Toca USAR para abrirlo. Rápido: se ha oído en todo el bosque.")
	var dm: GwDamian = juego.damian
	if dm:
		dm.oir(c["p"], 60.0)

func abrir_cepo() -> void:
	if cogido_pie.is_empty():
		return
	cogido_pie["toques"] = int(cogido_pie["toques"]) + 1
	ZarekSonido.en(juego, "impacto_metal", cogido_pie["p"], -8.0, 10.0, 0.8 + 0.05 * int(cogido_pie["toques"]))
	partida.vibrar(30, 0.4)
	if int(cogido_pie["toques"]) >= 7:
		(cogido_pie["n"] as Node3D).queue_free()
		cogido_pie = {}
		juego.player.pies_quietos = false
		juego.aviso("La pierna sale. Sangra.")
		partida.guardar()

## El desagüe: algo viene detrás por el agua. Mientras te muevas, no te alcanza.
func _desague_tick(delta: float, pl: AetherPlayerFP) -> void:
	if _aqui != "Desagüe" or yendo or partida.preso or partida.explorar:
		if _aqui != "Desagüe":
			_algo = -1.0
			_ojos.visible = false
		return
	if not cuerda_quitada or marcas("desague"):
		return
	if _algo < 0.0:
		_algo = 7.0
		_t_algo = 1.6
	var v := Vector2(pl.velocity.x, pl.velocity.z).length()
	_algo = minf(9.0, _algo + (v * 0.95 - 0.78) * delta)
	_t_algo -= delta
	var atras := _punto_atras(_algo)
	if _t_algo <= 0.0:
		_t_algo = lerpf(0.45, 1.5, clampf(_algo / 8.0, 0.0, 1.0))
		ZarekSonido.en(juego, "chapoteo" if _rng.randf() < 0.3 else "paso_agua", atras, lerpf(4.0, -6.0, _algo / 9.0), 16.0, _rng.randf_range(0.6, 0.8))
		if _rng.randf() < 0.16:
			ZarekSonido.en(juego, "madre_gime", atras + Vector3(0, 0.6, 0), -2.0, 16.0, 0.7)
		juego.falla_linterna = maxf(juego.falla_linterna, 0.18 if _algo < 4.0 else 0.0)
	# si miras atrás, dos puntos que devuelven la luz. Se apagan
	var cam := pl.camera
	var ha := (atras + Vector3(0, 0.62, 0)) - cam.global_position
	var mira := (-cam.global_transform.basis.z).dot(ha.normalized()) > 0.9
	_ojos.visible = mira and juego.flash.visible and fmod(_t, 2.3) < 1.7 and ha.length() > 1.5
	if _ojos.visible:
		_ojos.global_position = atras + Vector3(0, 0.62, 0)
		_ojos.look_at(cam.global_position, Vector3.UP)
	if _algo < 0.7:
		_algo = 6.0
		ZarekSonido.en(juego, "grito", pl.camera.global_position, 4.0, 20.0, 0.75)
		partida.danar(26.0, "casa")
		pl.shake(3.0)
		juego.aviso("Una mano fría en el tobillo. ¡No te pares!")
		if juego.evan:
			juego.evan.asustar(1.0)

## El punto del desagüe que queda `m` metros por detrás de Evan (siguiendo el túnel).
func _punto_atras(m: float) -> Vector3:
	var pts := [Vector2(0, 2), Vector2(0, 5), Vector2(-3, 5), Vector2(-3, 8), Vector2(-2, 8), Vector2(-2, 9)]
	var pj := Vector2((juego.player.global_position.x - CIST.x) / C, (juego.player.global_position.z - CIST.z) / C)
	var mejor := 0
	var md := 99.0
	var en := pj
	for i in pts.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(pj, pts[i], pts[i + 1])
		if q.distance_to(pj) < md:
			md = q.distance_to(pj)
			mejor = i
			en = q
	var falta := m / C
	var i := mejor
	while i >= 0:
		var d: float = en.distance_to(pts[i])
		if d >= falta:
			en = en.move_toward(pts[i], falta)
			break
		falta -= d
		en = pts[i]
		i -= 1
	return CIST + Vector3(en.x * C, 0.05, en.y * C)

# ================================================================================================== guardado
func estado() -> Dictionary:
	return {"cuerda": cuerda_puesta, "quitada": cuerda_quitada, "cepos": cepos.map(func(c): return [c["p"].x, c["p"].z])}

func aplicar(s: Dictionary) -> void:
	cuerda_puesta = bool(s.get("cuerda", false))
	cuerda_quitada = bool(s.get("quitada", false))
	if s.has("cepos"):
		for c in cepos.duplicate():
			if not s["cepos"].any(func(q): return absf(float(q[0]) - c["p"].x) < 0.1 and absf(float(q[1]) - c["p"].z) < 0.1):
				(c["n"] as Node3D).queue_free()
				cepos.erase(c)
	if abierto_cob():
		_quita_candado()
	_ver_salas()
