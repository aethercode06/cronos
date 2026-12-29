extends Node3D
class_name GwLleno
## La casa llena: tarros, latas y platos en las estanterías, los baños de verdad, la ropa por el suelo, las cajas con
## el nombre de cada una, los muebles tapados… Las piezas (greywood/hogar/*.glb, tools/greywood/hogar.py) comparten un
## atlas y un solo material (el acabado va en el alfa de cada vértice), y aquí se juntan todas las de un trozo de sala en una sola malla: miles de cosas por unas
## pocas llamadas de dibujo. El reparto lo hace tools/greywood/llenar.py (lleno.json).
## También la tele del salón, encendida sin que nadie la mire. GW_SIN=lleno lo quita; GW_VER_LLENO=1 cuenta.

const RUTA := "res://greywood/lleno.json"
const H := "res://greywood/hogar/%s.glb"
const CELDA := 6.0
const TELE := """shader_type spatial;
render_mode unshaded, cull_disabled;
uniform float fuerza = 1.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	float t = floor(TIME * 24.0);
	vec2 q = floor(UV * vec2(190.0, 150.0));
	float n = h(q + vec2(mod(t, 61.0) * 3.1, mod(t, 47.0) * 7.7));
	float banda = smoothstep(0.0, 0.12, abs(fract(UV.y * 0.8 + TIME * 0.13) - 0.5));
	vec2 c = UV - 0.5;
	ALBEDO = vec3(0.62, 0.74, 0.9) * (0.12 + 0.75 * n * n) * (0.55 + 0.45 * banda) * (1.0 - 1.1 * dot(c, c)) * fuerza;
}"""

var juego: Node3D
var datos := {}
var n_cosas := 0
var _sitios: Array = []        # [Vector3, radio]
var _tele_luz: OmniLight3D
var _tele_mat: ShaderMaterial
var _tele_snd: AudioStreamPlayer3D
var _t := 0.0

static func leer() -> Dictionary:
	if "lleno" in OS.get_environment("GW_SIN").split(",") or not FileAccess.file_exists(RUTA):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string(RUTA))

## Lo que cambia en amueblado.json antes de montar el interior: los modelos de más, sus choques y los que se van.
static func mezclar(amu: Dictionary, lleno: Dictionary) -> void:
	if lleno.is_empty():
		return
	for i in lleno["quitar"]:
		amu["piezas"][int(i)]["quitar"] = true
	(amu["piezas"] as Array).append_array(lleno["modelos"])
	var fuera := {}
	for i in lleno.get("quitar_choques", []):
		fuera[int(i)] = true
	var quedan: Array = []
	for i in (amu["choques"] as Array).size():
		if not fuera.has(i):
			quedan.append(amu["choques"][i])
	amu["choques"] = quedan
	amu["sin_caja"] = []
	for i in lleno["quitar"]:
		if String(amu["piezas"][int(i)].get("t", "")) == "plano":
			amu["sin_caja"].append(amu["piezas"][int(i)]["p"])
	(amu["choques"] as Array).append_array((lleno["choques"] as Array).filter(func(c): return not GwRefugio.hueco(Vector3(float(c[0]), float(c[1]) - float(c[4]) * 0.5 + 0.05, float(c[2])))))

var _mallas := {}
func malla_de(n: String) -> Mesh:
	return _mallas.get(n)
var puestos: Array = []     # [nombre, sitio, caja, sala] de cada cosa, en el orden de lleno.json (lo mira GwOrden)

func construir(j: Node3D, d: Dictionary) -> void:
	juego = j
	datos = d
	var movil := ZarekJuego.movil()
	var nombres: Array = d["hogar"]
	var mallas: Array = []
	for n in nombres:
		var ps := load(H % String(n)) as PackedScene
		var malla: Mesh = null
		if ps:
			var e := ps.instantiate()
			for mi in e.find_children("*", "MeshInstance3D", true, false):
				malla = (mi as MeshInstance3D).mesh
			e.free()
		mallas.append(malla)
	for i in nombres.size():
		_mallas[String(nombres[i])] = mallas[i]
	var mat := _material()
	var grupos := {}   # "planta|sala|cx|cz|clase" -> SurfaceTool
	var k := 0
	for c in d["cosas"]:
		puestos.append([])
		if GwRefugio.hueco(Vector3(float(c[1]), float(c[2]), float(c[3]))):
			continue
		var malla: Mesh = mallas[int(c[0])]
		if malla == null:
			continue
		var p := Vector3(float(c[1]), float(c[2]), float(c[3]))
		var esc := Vector3.ONE
		if c[5] is Array:
			esc = Vector3(float(c[5][0]), float(c[5][1]), float(c[5][2]))
		else:
			esc = Vector3.ONE * float(c[5])
		var tr := Transform3D(Basis(Vector3.UP, float(c[4])) * Basis.from_scale(esc), p)
		var ab := malla.get_aabb().size * esc
		var tam := maxf(ab.x, maxf(ab.y, ab.z))
		var clase := 0 if tam < 0.4 else 1
		var sal := String(c[7])
		if String(nombres[int(c[0])]) in GwTelas.MUEVE and juego.get("telas") != null:      # lo que cuelga va suelto: se mueve al pasar
			juego.telas.pon(String(nombres[int(c[0])]), malla, tr, mat, juego.interior.plantas[String(c[6])])
			_sitios.append([p, maxf(ab.x, ab.z) * 0.5])
			n_cosas += 1
			continue
		for s in malla.get_surface_count():
			var clave := "%s|%s|%d|%d|%d" % [String(c[6]), sal, floori(p.x / CELDA), floori(p.z / CELDA), clase]
			if not grupos.has(clave):
				var st0 := SurfaceTool.new()
				grupos[clave] = st0
			(grupos[clave] as SurfaceTool).append_from(malla, s, tr)
		_sitios.append([p, maxf(ab.x, ab.z) * 0.5])
		puestos[-1] = [String(nombres[int(c[0])]), tr, malla.get_aabb(), sal]
		n_cosas += 1
		k += 1
		if k % 400 == 0:
			await juego.get_tree().process_frame
	var tri := 0
	for clave in grupos:
		var pa := String(clave).split("|")
		var g := MeshInstance3D.new()
		g.name = ("%s_%s_%s_%s" % [pa[1].left(12), pa[2], pa[3], pa[4]]).validate_node_name()
		g.mesh = (grupos[clave] as SurfaceTool).commit()
		GwLigero.apunta(g.mesh, [(grupos[clave] as SurfaceTool).commit_to_arrays()])
		g.material_override = mat
		var grande := pa[4] == "1"
		g.layers = GwInterior.CAPA_MUEBLES | (GwInterior.CAPA_SOMBRA if grande else 0)
		if not grande:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# la distancia se mide al centro de la celda: se suma medio trozo
		g.visibility_range_end = ((11.0 if movil else 14.0) if not grande else (17.0 if movil else 24.0)) + 2.0
		g.visibility_range_end_margin = 1.0
		(juego.interior.plantas[pa[0]] as Node3D).add_child(g)
		tri += g.mesh.surface_get_array_index_len(0) / 3 if g.mesh.surface_get_array_index_len(0) > 0 else g.mesh.surface_get_array_len(0) / 3
	grupos.clear()
	_tele()
	print("GW lleno: %d cosas en %d mallas (%d mil triángulos)" % [n_cosas, _cuenta_mallas(), tri / 1000])

func _cuenta_mallas() -> int:
	var n := 0
	for lv in juego.interior.plantas:
		for h in (juego.interior.plantas[lv] as Node3D).get_children():
			if h is MeshInstance3D and (h as MeshInstance3D).material_override is ShaderMaterial:
				n += 1
	return n

func _material() -> Material:
	var m := StandardMaterial3D.new()
	m.resource_name = "hogar"
	m.albedo_texture = load("res://greywood/hogar/atlas.jpg")
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.92
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var s: ShaderMaterial = juego.interior.sucio(m, 0.65) if OS.get_environment("GW_SIN_MUGRE") == "" else null
	if s == null:
		return m
	s.set_shader_parameter("rug_vertice", true)
	return s

## ¿Hay ya algo puesto aquí? (para lo que reparten detalle.gd y terror.gd)
func ocupado(p: Vector3, r := 0.12) -> bool:
	for s in _sitios:
		var q: Vector3 = s[0]
		if absf(q.y - p.y) < 0.25 and Vector2(q.x - p.x, q.z - p.z).length() < float(s[1]) + r:
			return true
	return false

func _tele() -> void:
	for par in juego.interior.piezas_nodos:
		if not String(par[1]["m"]).ends_with("d_tele_patas"):
			continue
		var n: Node3D = par[0]
		var sh := Shader.new()
		sh.code = TELE
		_tele_mat = ShaderMaterial.new()
		_tele_mat.shader = sh
		var nada := Shader.new()
		nada.code = "shader_type spatial;\nrender_mode unshaded, shadows_disabled;\nvoid vertex() { VERTEX = vec3(0.0); }\nvoid fragment() { discard; }"
		var oculto := ShaderMaterial.new()
		oculto.shader = nada
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			var tr := n.global_transform.affine_inverse() * g.global_transform
			# el modelo viene como una malla con varias superficies: la pantalla es una y el mando otras dos
			for s in g.mesh.get_surface_count():
				var vs: PackedVector3Array = g.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				if vs.is_empty():
					continue
				var ab := AABB(tr * vs[0], Vector3.ZERO)
				for v in vs:
					ab = ab.expand(tr * v)
				var m := g.mesh.surface_get_material(s)
				if ab.position.x > 0.3 and ab.size.x < 0.1:
					g.set_surface_override_material(s, oculto)
				elif ab.end.x > 0.36 and ab.end.y > 0.6:
					# la caja del mando va en la misma superficie que la madera: se quitan sus triángulos
					var arr := g.mesh.surface_get_arrays(s)
					var ind: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
					var nue := PackedInt32Array()
					for t in ind.size() / 3:
						var c := tr * ((vs[ind[t * 3]] + vs[ind[t * 3 + 1]] + vs[ind[t * 3 + 2]]) / 3.0)
						if not (c.x > 0.3 and c.y > 0.45):
							nue.append_array([ind[t * 3], ind[t * 3 + 1], ind[t * 3 + 2]])
					arr[Mesh.ARRAY_INDEX] = nue
					var am := ArrayMesh.new()
					am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
					var h := MeshInstance3D.new()
					h.mesh = am
					h.material_override = g.get_active_material(s)
					h.layers = g.layers
					h.visibility_range_end = 26.0
					h.transform = g.transform
					g.get_parent().add_child(h)
					g.set_surface_override_material(s, oculto)
				elif m and "lambert3SG" in m.resource_name:
					g.set_surface_override_material(s, oculto)
					var q := MeshInstance3D.new()
					var qm := QuadMesh.new()
					qm.size = Vector2(ab.size.x, ab.size.y)
					q.mesh = qm
					q.material_override = _tele_mat
					q.position = ab.get_center() + Vector3(0, 0, ab.size.z * 0.5 + 0.004)
					q.layers = GwInterior.CAPA_MUEBLES
					q.visibility_range_end = 26.0
					n.add_child(q)
		_tele_luz = OmniLight3D.new()
		_tele_luz.light_color = Color(0.62, 0.76, 1.0)
		_tele_luz.omni_range = 5.0
		_tele_luz.light_energy = 1.4
		_tele_luz.position = Vector3(-0.1, 0.62, 0.55)
		_tele_luz.distance_fade_enabled = true
		_tele_luz.distance_fade_begin = 12.0
		_tele_luz.distance_fade_length = 4.0
		n.add_child(_tele_luz)
		_tele_snd = AudioStreamPlayer3D.new()
		_tele_snd.stream = ZarekSonido.uno("estatica")
		_tele_snd.volume_db = -19.0
		_tele_snd.max_distance = 11.0
		_tele_snd.unit_size = 2.0
		_tele_snd.finished.connect(func(): _tele_snd.play())
		n.add_child(_tele_snd)
		if DisplayServer.get_name() != "headless":
			_tele_snd.play()
		return

func _process(delta: float) -> void:
	if _tele_luz == null or juego == null or juego.player == null:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.07
	var cerca: bool = juego.player.global_position.distance_to(_tele_luz.global_position) < 16.0
	var hay: bool = juego.interior.corriente
	_tele_luz.visible = cerca and hay
	_tele_mat.set_shader_parameter("fuerza", 1.0 if hay else 0.02)
	_tele_luz.light_energy = randf_range(1.0, 1.7)
	if _tele_snd.playing and not hay:
		_tele_snd.stop()
	elif hay and not _tele_snd.playing and _tele_snd.is_inside_tree() and DisplayServer.get_name() != "headless":
		_tele_snd.play()
