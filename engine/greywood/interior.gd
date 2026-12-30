## Lo de dentro de la casa de GREYWOOD: los muebles y objetos de verdad (los modelos de Zarek que ya van en el
## APK), sus choques, las luces de cada sala y los sonidos que tienen un sitio (el reloj, el goteo, el zumbido de
## una bombilla). Lo coloca tools/greywood/amueblar.py en greywood/amueblado.json.
##
## Luces: hay pocas y con sentido (la chimenea encendida, una vela, una bombilla que falla...); el resto de la casa
## está a oscuras. En el teléfono solo se encienden las más cercanas (cada malla admite 8 luces) y solo las dos más
## cercanas dan sombra. Los muebles de las plantas que no se ven se esconden.
class_name GwInterior
extends Node3D

const PLANTAS := ["-2", "-1", "0", "1", "2"]
var plantas := {}          # lv -> Node3D con sus piezas
var luces: Array = []      # {luz, d, halo, nucleo, base, fase, apagada, pivote, bombilla}
var llamas: Array[Node3D] = []
var pendulos: Array = []   # {nodo, fase}
var sonidos: Array = []    # {p, lv, d}
var ambiente := {}
var max_luces := 8
var _t := 0.0
var _t_sel := 0.0
var _mats_kit := {}
var _tex_halo: Texture2D
var _cuerpo: StaticBody3D
var movil := false
var n_piezas := 0
## piezas pequeñas que se repiten mucho (telarañas, velas, llamas, cubiertos): una MultiMesh por planta
## Los muebles van en su propia capa: la luna no los dibuja en su mapa de sombras (dentro de casa apenas se notaría
## y cuesta muchas llamadas); la linterna y las lámparas sí.
const CAPA_MUEBLES := 1 << 9
## Las lámparas (arañas, colgantes, pantallas) en su capa: las luces de la casa no las dibujan en su sombra (la luz
## va dentro de la lámpara y, aunque la malla no dé sombra, el sombreado del renderizador la dejaba a oscuras).
const CAPA_LAMPARAS := 1 << 10
## Lo que dibuja sombra con la linterna y los focos de las lámparas: la casa, las puertas y los que viven en ella (capa 1)
## y los muebles de más de medio metro. Lo pequeño no (cientos de llamadas para sombras que apenas se ven).
const CAPA_SOMBRA := 1 << 11
## Lo pequeño (copas, libros, marcos, botellas): solo da sombra con la linterna, que es la que la alarga al moverse.
const CAPA_SOMBRA_FINA := 1 << 13
## Lo que está a mano (la pone GwAlcance): lo único que dibuja su sombra con la linterna. Más lejos no se nota (la luz sale de al lado de los ojos: la
## sombra queda detrás de la cosa) y en la cocina eran 640 llamadas de dibujo.
const CAPA_CERCA := 1 << 15
## Lo que da sombra bajo una lámpara encendida: lo de su sala y su planta (también GwAlcance). El foco llega a trece metros: sin esto dibujaba también
## los muebles del sótano y los de cuatro salas más allá, medio millón de triángulos por fotograma.
const CAPA_FOCO := 1 << 16
const CAPA_CRISTAL := 1 << 12   # los cristales, solo para la sombra de la luna
const MASCARA_SOMBRA := 1 | CAPA_SOMBRA
## cuánto más fuertes que en amueblado.json van las luces eléctricas
const LUZ_K := 2.2
const EN_GRUPO := ["tela", "cirio", "llama", "mesa_puesta"]
var _llamas_mm: Array = []   # {mm, base: Array[Transform3D]}
## electricidad (GwElectricidad): qué circuitos tienen la luz dada y si hay corriente
var circ_on := {}
var corriente := true
var _piezas_luz := {}        # índice de luz -> [nodos de su lámpara]
var _sala_jugador := ""
## piezas con etiqueta (mecedoras, radio, visillos…) y nodo de cada pieza con etiqueta por su índice (GwVida)
var nodos_tag := {}
var pieza_nodo := {}
var _mats_alfombra := {}
var polvo: GPUParticles3D
## Focos con sombra bajo las lámparas de techo más cercanas (el teléfono no da para la sombra de una luz que alumbra a
## todos lados —seis pasadas—, pero sí para un cono hacia abajo —una, y Godot la guarda mientras nada se mueva—):
## los muebles, las barandillas y las puertas dibujan su sombra y la sala deja de verse plana.
const FOCO_ANG := 74.0
var focos: Array = []          # {sp, e}
var max_focos := 3
## lo que hace la entidad con las luces (GwEntidad): recibe la posición de la luz y devuelve cuánto queda (0-1)
var atenua := Callable()
var piezas_nodos: Array = []   # [nodo, datos] de cada pieza puesta suelta (fisica.gd elige las que se mueven)

func construir(datos: Dictionary, raiz: Node) -> void:
	_raiz = raiz
	movil = ZarekJuego.movil()
	max_luces = 5 if movil else 8   # con la tele, el rebote de la linterna y el farol de Damian no pasan de 8 por malla
	ambiente = datos.get("ambiente", {})
	for lv in PLANTAS:
		var n := Node3D.new()
		n.name = "Planta_" + lv
		add_child(n)
		plantas[lv] = n
	# los modelos (ya cargados uno a uno por la pantalla de carga de greywood.gd, así que aquí salen de la caché).
	# Sin hilos: en el teléfono la carga en hilos se quedaba parada y la pantalla congelada.
	_sin_caja = datos.get("sin_caja", [])
	var rutas := {}
	for p in datos.get("piezas", []):
		rutas["res://%s.glb" % String(p["m"])] = true
	var escenas := {}
	for r in rutas:
		escenas[r] = load(r) if ResourceLoader.exists(r) else null
	var grupos := {}
	var idx := -1
	for p in datos.get("piezas", []):
		idx += 1
		var ps: PackedScene = escenas.get("res://%s.glb" % String(p["m"]))
		if ps == null or p.has("quitar") or "tumba" in String(p["m"]):   # nada de lápidas en ningún sitio · quitar: lo que cambia lleno.json (los lavabos y váteres de antes)
			continue
		# lo que quedaba en el pie, el hueco o el rellano de la escalera nueva de la tercera planta (un baúl tapaba
		# la salida del rellano)
		var pp0: Array = p["p"]
		if GwEscaleras.reservado(Vector3(float(pp0[0]), float(pp0[1]), float(pp0[2]))):
			continue
		var tag0 := String(p.get("t", ""))
		if tag0 in EN_GRUPO:
			var clave := "%s|%s|%s" % [String(p["m"]), String(p["lv"]), tag0]
			if not grupos.has(clave):
				grupos[clave] = []
			var pa0: Array = p["p"]
			var b := Basis(Vector3.UP, float(p["r"]))
			if p.has("s"):
				var s0: Array = p["s"]
				b = b * Basis.from_scale(Vector3(float(s0[0]), float(s0[1]), float(s0[2])))
			grupos[clave].append(Transform3D(b, Vector3(float(pa0[0]), float(pa0[1]), float(pa0[2]))))
			n_piezas += 1
			continue
		var n: Node3D = ps.instantiate()
		var pa: Array = p["p"]
		n.position = Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
		n.rotation.y = float(p["r"])
		if p.has("s"):
			var s: Array = p["s"]
			n.scale = Vector3(float(s[0]), float(s[1]), float(s[2]))
		var padre: Node3D = plantas.get(String(p["lv"]), self)
		padre.add_child(n)
		n_piezas += 1
		piezas_nodos.append([n, p])
		n.set_meta("pieza_i", idx)
		var tag := String(p.get("t", ""))
		if tag == "plano":
			_plano.append([n, String(p["lv"])])
		var es_kit := String(p["m"]).begins_with("zarek/kit/")
		_preparar(n, es_kit, tag)
		if p.has("tex"):
			_alfombra(n, String(p["tex"]))
		if tag != "":
			if not nodos_tag.has(tag):
				nodos_tag[tag] = []
			nodos_tag[tag].append(n)
			pieza_nodo[idx] = n
		if p.has("li"):
			var li := int(p["li"])
			if not _piezas_luz.has(li):
				_piezas_luz[li] = []
			_piezas_luz[li].append(n)
		if tag == "llama":
			llamas.append(n)
		elif tag == "bombilla_pendulo" or tag == "cable":
			pendulos.append({"nodo": n, "base": n.position, "b0": n.basis})
	for clave in grupos:
		var partes := String(clave).split("|")
		_en_grupo(escenas["res://%s.glb" % partes[0]], grupos[clave], partes[1], partes[0].begins_with("zarek/kit/"), partes[2])
	_techos(datos.get("techos", {}), raiz)
	_choques(datos.get("choques", []))
	_choques_plano()
	if OS.get_environment("GW_SIN_OCLUSORES") == "":
		_oclusores(datos.get("oclusores", {}))
	for l in datos.get("luces", []):
		_luz(l)
	for li in _piezas_luz:
		if li < luces.size():
			_brillos(luces[li], _piezas_luz[li])
		for n in _piezas_luz[li]:
			for mi in (n as Node).find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).layers = CAPA_LAMPARAS
		if li < luces.size():
			_balanceo(luces[li], _piezas_luz[li])
	_crear_focos()
	_ensuciar_todo()
	if OS.get_environment("GW_SIN_LAMPARAS") != "":
		for li in _piezas_luz:
			for n in _piezas_luz[li]:
				(n as Node3D).visible = false
	for s in datos.get("sonidos", []):
		_sonido(s)
	print("GREYWOOD interior: %d piezas · %d choques · %d luces · %d sonidos" % [n_piezas, _cuerpo.get_child_count(), luces.size(), sonidos.size()])

## Todo lo de dentro, sucio (mugre.gdshader). Cada material importado se cambia una sola vez por su versión sucia; no
## se tocan los que brillan, los transparentes ni las lámparas. GW_SIN_MUGRE=1 lo quita.
var _sucios := {}
func _ensuciar_todo() -> void:
	if OS.get_environment("GW_SIN_MUGRE") == "1":
		return
	var n := 0
	for lv in plantas:
		for mi in (plantas[lv] as Node).find_children("*", "GeometryInstance3D", true, false):
			var g := mi as GeometryInstance3D
			if g.layers & CAPA_LAMPARAS or g.material_override != null:
				continue
			if g is MeshInstance3D and (g as MeshInstance3D).mesh:
				var m3 := g as MeshInstance3D
				for i in m3.mesh.get_surface_count():
					var ma := m3.get_active_material(i)
					# las alfombras, menos: que se les vea el dibujo
					var s := sucio(ma, 0.5 if ma in _mats_alfombra.values() else 1.0)
					if s:
						m3.set_surface_override_material(i, s)
						n += 1
			elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
				var mal: Mesh = (g as MultiMeshInstance3D).multimesh.mesh
				if mal and mal.get_surface_count() == 1:
					var s2 := sucio(mal.surface_get_material(0))
					if s2:
						g.material_override = s2
	print("GREYWOOD mugre: %d superficies con %d materiales" % [n, _sucios.size()])

## La versión sucia de un material (o null si ese no se toca).
func sucio(m: Material, k := 1.0) -> Material:
	var b := m as BaseMaterial3D
	if b == null or b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.emission_enabled or b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return null
	if b.uv1_triplanar or b.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		return null
	if _sucios.has(b):
		return _sucios[b]
	var r := ShaderMaterial.new()
	r.resource_name = b.resource_name
	var sh: Shader = GwCalidad.sombreado("res://greywood/mugre.gdshader")
	if b.cull_mode == BaseMaterial3D.CULL_DISABLED:
		if _sh_doble == null:
			_sh_doble = Shader.new()
			_sh_doble.code = sh.code.replace("render_mode cull_back;", "render_mode cull_disabled;")
		sh = _sh_doble
	r.shader = sh
	r.set_shader_parameter("color", b.albedo_color)
	if b.albedo_texture:
		r.set_shader_parameter("t_color", b.albedo_texture)
	if b.normal_enabled and b.normal_texture:
		r.set_shader_parameter("t_normal", b.normal_texture)
		r.set_shader_parameter("normal_k", b.normal_scale)
	else:
		r.set_shader_parameter("normal_k", 0.0)
	var orm: Texture2D = null
	if b is ORMMaterial3D:
		orm = (b as ORMMaterial3D).orm_texture
	else:
		orm = b.roughness_texture if b.roughness_texture else b.metallic_texture
	if orm:
		r.set_shader_parameter("t_orm", orm)
	r.set_shader_parameter("rugoso", b.roughness)
	# sin textura de metal propia, el canal azul es blanco: vale lo que diga el material
	r.set_shader_parameter("metal", b.metallic if (b.metallic_texture or not orm) else 0.0)
	r.set_shader_parameter("uv_esc", b.uv1_scale)
	r.set_shader_parameter("uv_mov", b.uv1_offset)
	r.set_shader_parameter("usa_vertice", b.vertex_color_use_as_albedo)
	r.set_shader_parameter("ruido", load("res://greywood/texturas/ruido.png"))
	r.set_shader_parameter("suciedad", k)
	_sucios[b] = r
	return r
var _sh_doble: Shader

func _crear_focos() -> void:
	if OS.get_environment("GW_SIN_FOCOS") != "":
		return
	for k in (2 if movil else 3):
		var sp := SpotLight3D.new()
		sp.rotation.x = -PI * 0.5
		sp.spot_angle = FOCO_ANG
		sp.spot_angle_attenuation = 1.3 if GwLuz.activa() else 0.55
		sp.shadow_enabled = true
		sp.shadow_bias = 0.04
		sp.shadow_normal_bias = 1.6
		sp.shadow_blur = 2.4       # la lámpara es grande: el borde de la sombra se deshace
		sp.light_specular = 0.35
		sp.shadow_caster_mask = MASCARA_SOMBRA
		sp.visible = false
		add_child(sp)
		focos.append({"sp": sp, "e": {}})

## Las lámparas que cuelgan se pueden balancear (una corriente, un portazo, la entidad al pasar): su luz y las
## sombras de toda la sala se mueven con ellas.
func _balanceo(e: Dictionary, nodos: Array) -> void:
	if e.has("pivote") or not e["elec"]:
		return
	var o: OmniLight3D = e["luz"]
	var lista: Array = []
	var alto := -INF
	for n in nodos:
		var nd := n as Node3D
		for mi in nd.find_children("*", "MeshInstance3D", true, false):
			var ab: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			alto = maxf(alto, ab.end.y)
		lista.append({"nodo": nd, "p": nd.position, "b": nd.basis})
	# solo las que cuelgan: la luz bien por debajo de donde se sujetan y lejos de la pared (los apliques no)
	if alto - o.position.y < 0.12 or alto - o.position.y > 2.2 or e.get("de_pared", false):
		return
	var n0: Node3D = nodos[0]
	if Vector2(n0.position.x - o.position.x, n0.position.z - o.position.z).length() > 0.3:
		return
	e["cuelga"] = {"piv": Vector3(o.position.x, alto, o.position.z), "nodos": lista, "amp": 0.0, "fase": randf() * TAU,
		"eje": Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized(), "largo": alto - o.position.y}
	e["pos0"] = o.position

func mecer(e: Dictionary, amp: float) -> void:
	if e.has("cuelga"):
		e["cuelga"]["amp"] = maxf(float(e["cuelga"]["amp"]), amp)

## Todas las que cuelgan a menos de r metros.
func mecer_cerca(p: Vector3, r: float, amp: float) -> void:
	for e in luces:
		if e.has("cuelga"):
			var d: float = (e["pos0"] as Vector3).distance_to(p)
			if d < r:
				mecer(e, amp * (1.0 - d / r * 0.6))

func _mecer_tick(e: Dictionary, delta: float) -> void:
	var c: Dictionary = e["cuelga"]
	var amp := float(c["amp"])
	if amp <= 0.0:
		return
	amp = maxf(0.0, amp * (1.0 - delta * 0.16) - delta * 0.002)
	c["amp"] = amp
	c["fase"] = float(c["fase"]) + delta * TAU / (2.0 * sqrt(maxf(0.25, float(c["largo"]) + 0.3)))
	var f := float(c["fase"])
	var eje: Vector3 = c["eje"]
	var b := Basis(eje, sin(f) * amp) * Basis(Vector3(eje.z, 0, -eje.x), sin(f * 0.93 + 0.8) * amp * 0.35)
	var piv: Vector3 = c["piv"]
	for q in c["nodos"]:
		var nd: Node3D = q["nodo"]
		if not is_instance_valid(nd):
			continue
		nd.position = piv + b * ((q["p"] as Vector3) - piv)
		nd.basis = b * (q["b"] as Basis)
	var o: OmniLight3D = e["luz"]
	o.position = piv + b * ((e["pos0"] as Vector3) - piv)
	for k in ["halo", "nucleo"]:
		if e.has(k):
			(e[k] as Node3D).position = o.position

## Materiales del kit (llama, cera, mantel...), sombras y distancia de dibujo según el tamaño de cada malla.
func _preparar(n: Node3D, es_kit: bool, tag: String) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null:
			continue
		var ab := g.get_aabb()
		var esc := n.scale
		if GwLlama.es(g.mesh):
			g.mesh = GwLlama.malla(g.mesh)
		var tam := maxf(ab.size.x * esc.x, maxf(ab.size.y * esc.y, ab.size.z * esc.z))
		if es_kit:
			for i in g.mesh.get_surface_count():
				var mm := g.mesh.surface_get_material(i)
				var nom := mm.resource_name if mm and not mm is ShaderMaterial else ""
				var km := _mat_kit(nom)
				if km:
					g.set_surface_override_material(i, km)
		g.layers = CAPA_MUEBLES | (CAPA_SOMBRA if tam > 0.55 else (CAPA_SOMBRA_FINA if tam > 0.14 else 0))
		var lejos := 7.0 if tam < 0.35 else (13.0 if tam < 1.0 else 24.0)
		if not movil:
			lejos *= 1.35
		g.visibility_range_end = lejos
		g.visibility_range_end_margin = 1.0
		# las lámparas no dan sombra (con la luz dentro de la pantalla, la sombra del borde dibujaba un anillo)
		if tam < 0.14 or tag in ["llama", "tela", "cable", "mantel", "encima", "arana", "techo", "lampara_fallo", "bombilla", "bombilla_pendulo", "farol", "aplique", "lampara"]:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if tag == "llama":
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Alfombra: su textura de verdad (alfombras escaneadas de Zarek), algo desvaída por los años.
## También los cuadros (marco_cuadro): la pintura o la foto va en su material «lienzo» (greywood/texturas o
## zarek/terror, .jpg o .png).
func _alfombra(n: Node3D, tex: String) -> void:
	var cuadro := String(n.scene_file_path).ends_with("marco_cuadro.glb") or String(n.scene_file_path).ends_with("sello_piedra.glb")
	if not _mats_alfombra.has(tex):
		var ruta := "res://zarek/texturas/alfombras/%s.jpg" % tex
		if cuadro:
			ruta = ""
			for r in ["res://greywood/texturas/%s.jpg", "res://greywood/texturas/%s.png", "res://zarek/terror/%s.jpg", "res://zarek/terror/%s.png"]:
				if ResourceLoader.exists(r % tex):
					ruta = r % tex
					break
		var m := StandardMaterial3D.new()
		if ruta != "" and ResourceLoader.exists(ruta):
			m.albedo_texture = load(ruta)
		m.albedo_color = Color(0.42, 0.4, 0.37) if cuadro else Color(0.72, 0.68, 0.64)
		m.roughness = 0.92 if cuadro else 1.0
		if String(n.scene_file_path).ends_with("sello_piedra.glb"):
			# los signos pintados sobre la piedra (lo transparente deja ver la losa de debajo)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.75, 0.68, 0.62)
		_mats_alfombra[tex] = m
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		for i in g.mesh.get_surface_count():
			var mm := g.mesh.surface_get_material(i)
			if mm and mm.resource_name == ("lienzo" if cuadro else "alfombra"):
				g.set_surface_override_material(i, _mats_alfombra[tex])
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Techo de roca de las cámaras (bajo el jardín no había nada encima y se veía el cielo).
func _techos(d: Dictionary, raiz: Node) -> void:
	var lista: Array = d.get("v", [])
	if lista.is_empty():
		return
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	for i in range(0, lista.size(), 3):
		v.append(Vector3(float(lista[i]), float(lista[i + 1]), float(lista[i + 2])))
		nrm.append(Vector3.DOWN)
	var idx := PackedInt32Array()
	for i in d["i"]:
		idx.append(int(i))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "TechoCamaras"
	mi.mesh = am
	if raiz.has_method("material"):
		mi.material_override = raiz.material("roca")
	add_child(mi)

## Las copias de un mismo modelo pequeño en una planta, juntas en una MultiMesh (una llamada de dibujo por malla).
func _en_grupo(ps: PackedScene, trs: Array, lv: String, es_kit: bool, tag: String) -> void:
	var raiz := ps.instantiate()
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null:
			continue
		var local := g.transform
		var nd := g.get_parent()
		while nd != raiz and nd is Node3D:
			local = (nd as Node3D).transform * local
			nd = nd.get_parent()
		var malla: Mesh = GwLlama.malla(g.mesh) if GwLlama.es(g.mesh) else g.mesh
		if es_kit and malla == g.mesh:
			malla = g.mesh.duplicate()
			for i in malla.get_surface_count():
				var mm0 := malla.surface_get_material(i)
				var km := _mat_kit(mm0.resource_name if mm0 else "")
				if km:
					malla.surface_set_material(i, km)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malla
		mm.instance_count = trs.size()
		var base: Array = []
		for k in trs.size():
			var t: Transform3D = trs[k] * local
			mm.set_instance_transform(k, t)
			base.append(t)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.layers = CAPA_MUEBLES
		mmi.name = "Grupo_" + tag
		(plantas.get(lv, self) as Node3D).add_child(mmi)
		if tag == "cirio":
			_cirios_mm.append({"mm": mm, "base": base})
		if tag == "llama":
			_llamas_mm.append({"mm": mm, "base": base, "orig": base.duplicate()})
	raiz.free()

## Las velas se gastan: cada una a esta fracción de su alto, con su llama encima.
var _cirios_mm: Array = []
func gasta_velas(k: float) -> void:
	for g in _cirios_mm:
		for i in (g["base"] as Array).size():
			var t: Transform3D = g["base"][i]
			(g["mm"] as MultiMesh).set_instance_transform(i, Transform3D(t.basis * Basis.from_scale(Vector3(1.0 + (1.0 - k) * 0.12, k, 1.0 + (1.0 - k) * 0.12)), t.origin))
	for g in _llamas_mm:
		for i in (g["orig"] as Array).size():
			var t: Transform3D = g["orig"][i]
			for c in _cirios_mm:
				for b: Transform3D in c["base"]:
					var d := t.origin - b.origin
					if Vector2(d.x, d.z).length() < 0.05 and d.y > 0.0 and d.y < 0.45:
						g["base"][i] = Transform3D(t.basis, b.origin + Vector3(d.x, d.y * k, d.z))

## Polvo que flota en el aire: solo se ve donde le da la linterna (o una lámpara).
func crear_polvo(camara: Camera3D) -> void:
	polvo = GPUParticles3D.new()
	polvo.amount = 140 if movil else 220
	polvo.lifetime = 9.0
	polvo.preprocess = 9.0
	polvo.local_coords = false
	polvo.visibility_aabb = AABB(Vector3(-3, -2, -6), Vector3(6, 4, 7))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(2.2, 1.3, 2.6)
	pm.direction = Vector3(0, 0.2, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.005
	pm.initial_velocity_max = 0.04
	pm.gravity = Vector3(0, -0.004, 0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	pm.turbulence_noise_speed = Vector3(0.05, 0.02, 0.05)
	pm.turbulence_influence_min = 0.02
	pm.turbulence_influence_max = 0.06
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	polvo.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.009, 0.009)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _halo_tex()
	m.albedo_color = Color(0.85, 0.82, 0.75, 0.75)
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	q.material = m
	polvo.draw_pass_1 = q
	polvo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	polvo.position = Vector3(0, 0, -2.8)
	camara.add_child(polvo)
	polvo.emitting = false

func _mat_kit(nom: String) -> Material:
	if _mats_kit.has(nom):
		return _mats_kit[nom]
	var m := StandardMaterial3D.new()
	match nom:
		"llama":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color(1.0, 0.7, 0.32)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.55, 0.18)
			m.emission_energy_multiplier = 4.0
		"cera":
			m.albedo_color = Color(0.78, 0.73, 0.6)
			m.roughness = 0.55
			# la cera se enciende por dentro con su propia llama
			m.emission_enabled = true
			m.emission = Color(0.85, 0.42, 0.16)
			m.emission_energy_multiplier = 0.35
		"negro", "oscuro":
			m.albedo_color = Color(0.05, 0.045, 0.04)
		"tela":
			m.albedo_color = Color(0.4, 0.37, 0.32)
			m.roughness = 1.0
		"oro", "laton", "oro_viejo":
			m.albedo_color = Color(0.45, 0.35, 0.18)
			m.metallic = 0.75
			m.roughness = 0.5
		"porcelana":
			m.albedo_color = Color(0.72, 0.7, 0.65)
			m.roughness = 0.3
		"plata", "metal":
			m.albedo_color = Color(0.42, 0.42, 0.4)
			m.metallic = 0.8
			m.roughness = 0.45
		"cristal":
			m.albedo_color = Color(0.75, 0.8, 0.8, 0.25)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.05
		"hierro", "oxido":
			m.albedo_color = Color(0.13, 0.11, 0.1)
			m.metallic = 0.5
			m.roughness = 0.8
		"brasas":
			m.albedo_color = Color(0.2, 0.05, 0.02)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.32, 0.06)
			m.emission_energy_multiplier = 2.6
		"cimiento", "ceniza":
			m.albedo_color = Color(0.25, 0.24, 0.23)
			m.roughness = 1.0
		"esfera":
			m.albedo_color = Color(0.7, 0.68, 0.6)
		"corteza":
			m.albedo_color = Color(0.2, 0.15, 0.11)
			m.roughness = 1.0
		"corte":
			m.albedo_color = Color(0.45, 0.35, 0.24)
		"carbon":
			m.albedo_color = Color(0.04, 0.04, 0.04)
			m.roughness = 0.75
		"moldura":
			m.albedo_color = Color(0.55, 0.53, 0.5)
		"baquelita":
			m.albedo_color = Color(0.07, 0.05, 0.04)
			m.roughness = 0.4
		"cable":
			m.albedo_color = Color(0.1, 0.08, 0.07)
			m.roughness = 0.85
		"paja":
			m.albedo_color = Color(0.45, 0.38, 0.22)
			m.roughness = 1.0
		"fleco":
			m.albedo_color = Color(0.48, 0.43, 0.34)
			m.roughness = 1.0
		"alfombra_borde":
			m.albedo_color = Color(0.1, 0.07, 0.05)
			m.roughness = 1.0
		_:
			m = null
	_mats_kit[nom] = m
	return m

## Los muebles del plano chocan con la caja de su modelo. Antes chocaban con la caja del plano, que no siempre era la
## del modelo que la sustituye (no se estiran tanto): una estantería del plano de 3,2 m a lo largo de la pared de la
## despensa cerraba la puerta de la cocina con una pared invisible, y medio sofá del salón se atravesaba.
var _raiz: Node
var _plano: Array = []          # [nodo, planta] de cada mueble del plano
var plano_cajas: Array = []     # {c: centro, lv, base} de cada uno: greywood.gd ya no pone la caja del plano
func _choques_plano() -> void:
	var niveles: Dictionary = _raiz.datos.get("niveles", {}) if _raiz and "datos" in _raiz else {}
	for e in _plano:
		var n: Node3D = e[0]
		var lv := String(e[1])
		var giro := n.global_rotation.y
		var inv := Basis(Vector3.UP, -giro)
		var o := n.global_position
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh == null:
				continue
			var ab := m.mesh.get_aabb()
			var t := m.global_transform
			for k in 8:
				var q := inv * (t * ab.get_endpoint(k) - o)
				lo = Vector3(minf(lo.x, q.x), minf(lo.y, q.y), minf(lo.z, q.z))
				hi = Vector3(maxf(hi.x, q.x), maxf(hi.y, q.y), maxf(hi.z, q.z))
		if lo.x == INF:
			continue
		var centro := o + Basis(Vector3.UP, giro) * ((lo + hi) * 0.5)
		var tam := hi - lo
		var suelo := float(niveles.get(lv, {}).get("y", o.y))
		plano_cajas.append({"c": centro, "lv": lv, "base": o.y + lo.y})
		# lo que cuelga alto (ganchos del techo) o es muy bajo no choca
		if tam.y < 0.25 or o.y + lo.y > suelo + 1.0:
			continue
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(maxf(0.05, tam.x * 0.96), tam.y, maxf(0.05, tam.z * 0.96))
		cs.shape = b
		cs.transform = Transform3D(Basis(Vector3.UP, giro), centro)
		_cuerpo.add_child(cs)

## ¿Esta caja de mueble del plano la sustituye un modelo? (entonces choca el modelo, no la caja)
var _sin_caja: Array = []
func reemplaza_caja(x0: float, z0: float, x1: float, z1: float, y: float) -> bool:
	for q in _sin_caja:      # muebles del plano que ya no se ponen (lleno.json): tampoco su choque
		if absf(float(q[1]) - y) < 1.0 and float(q[0]) > x0 - 0.15 and float(q[0]) < x1 + 0.15 and float(q[2]) > z0 - 0.15 and float(q[2]) < z1 + 0.15:
			return true
	var r := Rect2(Vector2(minf(x0, x1), minf(z0, z1)), Vector2(absf(x1 - x0), absf(z1 - z0))).grow(0.2)
	for c in plano_cajas:
		var p: Vector3 = c["c"]
		if absf(float(c["base"]) - y) < 0.5 and r.has_point(Vector2(p.x, p.z)):
			return true
	return false

func _choques(lista: Array) -> void:
	_cuerpo = StaticBody3D.new()
	_cuerpo.name = "ChoquesInterior"
	add_child(_cuerpo)
	for c in lista:
		# el mueble que ya no se pone (estaba en una escalera o en su paso) tampoco choca
		if GwEscaleras.reservado(Vector3(float(c[0]), float(c[1]) - float(c[4]) * 0.5 + 0.05, float(c[2]))):
			continue
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(maxf(0.05, float(c[3])), maxf(0.05, float(c[4])), maxf(0.05, float(c[5])))
		cs.shape = b
		cs.position = Vector3(float(c[0]), float(c[1]), float(c[2]))
		cs.rotation.y = float(c[6])
		_cuerpo.add_child(cs)

## Muros y suelos como oclusores: lo que queda detrás de una pared o bajo el suelo no se dibuja (por las ventanas
## sí se ve: los muros llevan sus huecos).
func _oclusores(por_planta: Dictionary) -> void:
	for lv in por_planta:
		var d: Dictionary = por_planta[lv]
		var v := PackedVector3Array()
		var lista: Array = d["v"]
		for i in range(0, lista.size(), 3):
			v.append(Vector3(float(lista[i]), float(lista[i + 1]), float(lista[i + 2])))
		var idx := PackedInt32Array()
		for i in d["i"]:
			idx.append(int(i))
		var ao := ArrayOccluder3D.new()
		ao.set_arrays(v, idx)
		var oi := OccluderInstance3D.new()
		oi.name = "Oclusor_" + String(lv)
		oi.occluder = ao
		add_child(oi)

func _halo_tex() -> Texture2D:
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
	return _tex_halo

func _luz(l: Dictionary) -> void:
	var o := OmniLight3D.new()
	var p: Array = l["p"]
	var c: Array = l["c"]
	o.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
	o.light_color = Color(float(c[0]), float(c[1]), float(c[2]))
	if l.has("circ"):
		o.light_color = o.light_color.lerp(Color(1.0, 0.95, 0.86), 0.38)   # bombilla vieja, no naranja: se distinguen los colores
	o.light_energy = float(l["e"])
	o.omni_range = float(l["r"])
	o.omni_attenuation = float(l.get("at", 1.6))
	if l.has("circ"):
		# las eléctricas: fuertes cerca y cayendo con la distancia (charcos de luz con los rincones en penumbra;
		# antes alumbraban la sala entera igual y se veía plana)
		o.light_energy *= LUZ_K
		o.omni_range *= 1.1
		o.omni_attenuation = 1.5
	o.shadow_enabled = false
	o.shadow_bias = 0.06
	o.shadow_normal_bias = 1.5
	o.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID if movil and RenderingServer.get_current_rendering_method() != "gl_compatibility" else OmniLight3D.SHADOW_CUBE
	o.light_specular = 0.35
	o.shadow_caster_mask = 0xFFFFFFFF & ~(CAPA_LAMPARAS | CAPA_CRISTAL | CAPA_SOMBRA_FINA)
	o.visible = false
	add_child(o)
	var e := {"luz": o, "base": o.light_energy, "tipo": String(l["tipo"]), "lv": String(l["lv"]), "sombra": int(l.get("sombra", 0)),
		"fase": randf() * 100.0, "corte": 0.0, "k": 0.0, "sala": String(l.get("sala", "")),
		"elec": l.has("circ"), "circ": String(l.get("circ", "")), "fundida": bool(l.get("fundida", false)), "on": true}
	var halo := float(l.get("halo", 0.0))
	if halo > 0.0:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(halo * 2.0, halo * 2.0)
		mi.mesh = q
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		# sin niebla: a lo que se suma a la imagen, la niebla le pinta su cuadro entero de gris
		m.disable_fog = true
		m.albedo_texture = _halo_tex()
		m.albedo_color = Color(o.light_color.r, o.light_color.g * 0.95, o.light_color.b * 0.85, 0.6)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = o.position
		mi.visibility_range_end = 30.0
		add_child(mi)
		e["halo"] = mi
		# el filamento: un punto que brilla dentro de la bombilla
		var nu := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.018
		sm.height = 0.036
		sm.radial_segments = 8
		sm.rings = 4
		nu.mesh = sm
		var nm := StandardMaterial3D.new()
		nm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		nm.albedo_color = Color(1.0, 0.8, 0.5)
		nm.emission_enabled = true
		nm.emission = Color(1.0, 0.7, 0.35)
		nm.emission_energy_multiplier = 3.0
		nu.material_override = nm
		nu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		nu.position = o.position
		if String(l["tipo"]) in ["vela", "fuego", "brasas"]:
			nu.visible = false
		add_child(nu)
		e["nucleo"] = nu
	if l.has("pivote"):
		var pv: Array = l["pivote"]
		e["pivote"] = Vector3(float(pv[0]), float(pv[1]), float(pv[2]))
		e["pos0"] = o.position
	luces.append(e)

## Las partes que brillan de una lámpara (bombillas, tulipas, la pantalla de tela): con la luz dada, emisivas.
const BRILLAN := ["glow", "lamp", "bulb", "licht", "bombilla", "pantalla", "light_mat_1002", "glass"]
func _brillos(e: Dictionary, nodos: Array) -> void:
	var lista: Array = []
	for n in nodos:
		for mi in (n as Node).find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			if g.mesh == null:
				continue
			for i in g.mesh.get_surface_count():
				var m0: Material = g.get_surface_override_material(i)
				if m0 == null:
					m0 = g.mesh.surface_get_material(i)
				var nom := (m0.resource_name if m0 else "").to_lower()
				var brilla := false
				for b in BRILLAN:
					if nom.contains(b):
						brilla = true
				if not brilla or not (m0 is BaseMaterial3D):
					continue
				var on := (m0 as BaseMaterial3D).duplicate() as BaseMaterial3D
				on.emission_enabled = true
				var pantalla := nom.contains("pantalla")
				on.emission = Color(1.0, 0.62, 0.32) if pantalla else Color(1.0, 0.72, 0.45)
				on.emission_energy_multiplier = 0.9 if pantalla else 2.2
				if on.emission_texture == null and on.albedo_texture and not pantalla:
					on.emission_texture = on.albedo_texture
				lista.append([g, i, m0, on])
	e["brillos"] = lista

## ¿Está encendida esta luz? (las velas y el fuego siempre; las eléctricas según su circuito y la corriente)
var solo_lv := ""      # con el generador, solo hay corriente en el sótano
func encendida(e: Dictionary) -> bool:
	if not e["elec"]:
		return not e.get("apagada", false)
	return corriente and (solo_lv == "" or String(e["lv"]) == solo_lv) and bool(circ_on.get(e["circ"], false)) and not e["fundida"]

## Las luces de una sala fallan unos segundos (suceso de GwVida). Devuelve si había alguna encendida.
func parpadear(sala: String, t: float) -> bool:
	var hay := false
	for e in luces:
		if e["elec"] and e["on"] and e["sala"] == sala:
			e["susto"] = t
			hay = true
	if hay:
		for e in luces:
			if e["elec"] and e["on"] and e["sala"] == sala:
				ZarekSonido.en(self, "zumbido", (e["luz"] as OmniLight3D).global_position, -6.0, 10.0, 1.3)
				break
	return hay

func todas_fundidas(cid: String) -> bool:
	var hay := false
	for e in luces:
		if e["circ"] == cid:
			hay = true
			if not e["fundida"]:
				return false
	return hay

## Después de pulsar algo: qué brilla y qué no (las OmniLight se encienden en actualizar, con su fundido).
func aplicar_estado() -> void:
	for e in luces:
		var on := encendida(e)
		if on and not e["on"]:
			e["arranque"] = 0.35   # la bombilla tarda un poco y parpadea al encenderse
		e["on"] = on
		for b in e.get("brillos", []):
			(b[0] as MeshInstance3D).set_surface_override_material(int(b[1]), b[3] if on else b[2])
		if e.has("nucleo"):
			(e["nucleo"] as MeshInstance3D).visible = on and not (e["tipo"] in ["vela", "fuego", "brasas"])
		if e.has("halo"):
			(e["halo"] as MeshInstance3D).visible = on
	for s in sonidos:
		# el zumbido de una bombilla calla si no hay corriente o su sala tiene la luz apagada
		s["muda"] = s.get("zumbido", false) and (not corriente or (s["circ"] != "" and not bool(circ_on.get(s["circ"], false))))
	_t_sel = 0.0

func _sonido(s: Dictionary) -> void:
	var a := AudioStreamPlayer3D.new()
	var st: AudioStream = ZarekSonido.uno(String(s["s"]))
	if st is AudioStreamOggVorbis:
		st = st.duplicate()
		(st as AudioStreamOggVorbis).loop = true
	elif st is AudioStreamWAV:
		st = st.duplicate()
		(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(st as AudioStreamWAV).loop_end = (st as AudioStreamWAV).data.size() / 2
	a.stream = st
	var p: Array = s["p"]
	a.position = Vector3(float(p[0]), float(p[1]), float(p[2]))
	a.volume_db = float(s["db"])
	a.max_distance = float(s["d"])
	a.unit_size = 2.0
	a.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(a)
	sonidos.append({"a": a, "lv": String(s["lv"]), "d": float(s["d"]), "zumbido": String(s["s"]) == "zumbido", "circ": String(s.get("circ", ""))})

## Cuánta luz de ambiente llega a una sala: con la luz del techo dada, casi como de día dentro de casa; con solo
## una lámpara o un aplique, algo; a oscuras, lo de siempre (la linterna hace falta).
func ambiente_de(sala: String) -> float:
	var base := float(ambiente.get(sala, 0.6))
	var mejor := 0.0
	for e in luces:
		if e["elec"] and e["sala"] == sala and e["on"]:
			mejor = maxf(mejor, 1.0 if float(e["base"]) >= 3.0 else 1.15)
	# a oscuras, un mínimo frío para adivinar las formas (el ojo hace el resto); con la lámpara dada, la da la lámpara
	return mejor if mejor > 0.0 else clampf(base * 3.2, 0.9, 1.7)

## ¿Tiene la sala una lámpara encendida de verdad (con corriente y sin fundir)? Ahí ella no entra.
func sala_con_luz(sala: String) -> bool:
	for e in luces:
		if e["elec"] and e["sala"] == sala and encendida(e) and String(e["tipo"]) != "fallo" and not e["fundida"]:
			return true
	return false

## ¿Hay una llama (vela, lámpara de aceite, chimenea) a menos de r metros?
func llama_en(p: Vector3, r: float) -> bool:
	for e in luces:
		if not e["elec"] and String(e["tipo"]) in ["fuego", "vela", "lampara"] and not e.get("apagada", false):
			var q: Vector3 = (e["luz"] as OmniLight3D).global_position
			if absf(q.y - p.y - 1.2) < 1.8 and Vector2(q.x - p.x, q.z - p.z).length() < r:
				return true
	return false

## Cuánta luz de lámparas llega a un punto (para la adaptación del ojo).
func luz_en(p: Vector3) -> float:
	var gl = get_parent().get("luz")
	if gl != null and gl.hay:
		return gl.en(p)
	var t := 0.0
	for e in luces:
		var o: OmniLight3D = e["luz"]
		if e.has("gi") and float(e["gi"]) > 0.0 and e["lv"] == planta_de(p.y - 1.5):
			var dg := o.global_position.distance_to(p)
			if dg < o.omni_range * 1.4:
				t += float(e["base"]) * float(e["gi"]) / (1.0 + dg * dg * 0.22)
			continue
		if o.visible and e["lv"] == planta_de(p.y - 1.5):
			var d := o.global_position.distance_to(p)
			if d < o.omni_range * 1.4:
				t += o.light_energy / (1.0 + d * d * 0.22)
	return t

func planta_de(y: float) -> String:
	if y < -5.3:
		return "-2"
	if y < 0.45:
		return "-1"
	if y < 4.1:
		return "0"
	if y < 7.6:
		return "1"
	return "2"

var _vistas := {}
## Desde fuera, de noche y por una ventana sucia, lo de dentro solo se adivina: a unos metros de la casa los muebles no se dibujan (desde el camino
## eran trescientas órdenes para la gráfica). Lámparas, llamas y visillos se ven siempre. La lista se hace al acabar de montar la casa.
var _ve: Array = []          # [nodo, su alcance, el de desde fuera]
var _ve_i := -1
var _ve_fuera := false
func lista_fuera() -> void:
	if not movil or OS.get_environment("GW_SIN_FUERA") != "":
		return
	var siempre := {}
	for t in nodos_tag:
		if String(t).begins_with("cortina"):
			for n in nodos_tag[t]:
				siempre[n] = true
	for lv in ["0", "1", "2"]:
		for g: GeometryInstance3D in (plantas[lv] as Node).find_children("*", "GeometryInstance3D", true, false):
			if g.layers & CAPA_LAMPARAS or g is GPUParticles3D or g is CPUParticles3D:
				continue
			var a: Node = g
			while a != plantas[lv] and not siempre.has(a):
				a = a.get_parent()
			if a != plantas[lv]:
				continue
			var t := g.global_transform.basis.get_scale().abs() * g.get_aabb().size
			var tam := maxf(t.x, maxf(t.y, t.z))
			var r := clampf(4.0 + tam * 3.0, 5.0, 13.0)
			if g is MeshInstance3D and (g as MeshInstance3D).mesh is PrimitiveMesh or g.visibility_range_end > 0.0 and g.visibility_range_end <= r:
				continue
			_ve.append([g, g.visibility_range_end, r])

func _desde_fuera(pos: Vector3, dentro: bool, de_golpe: bool) -> void:
	if _ve.is_empty():
		return
	var d := Vector2(maxf(absf(pos.x) - 13.8, 0.0), maxf(maxf(pos.z - 9.8, -14.8 - pos.z), 0.0)).length()
	var q := not dentro and d > (3.5 if _ve_fuera else 4.5)
	if q != _ve_fuera:
		_ve_fuera = q
		_ve_i = 0
	if _ve_i < 0:
		return
	for k in (_ve.size() if de_golpe else 70):
		if _ve_i >= _ve.size():
			_ve_i = -1
			return
		var x: Array = _ve[_ve_i]
		_ve_i += 1
		if is_instance_valid(x[0]):
			(x[0] as GeometryInstance3D).visibility_range_end = float(x[2] if q else x[1])

## Cada fotograma: qué plantas se ven, qué luces van encendidas (las más cercanas) y cómo tiemblan.
var _i_tapa := 0
func _tapa(e: Dictionary, ojo: Vector3, espacio: PhysicsDirectSpaceState3D) -> void:
	var lp := (e["luz"] as OmniLight3D).global_position
	e["tapada"] = false
	if ojo.distance_to(lp) > 27.0:
		return
	var hit := espacio.intersect_ray(PhysicsRayQueryParameters3D.create(ojo, lp, 1))
	e["tapada"] = not hit.is_empty() and ojo.distance_to(hit["position"]) < ojo.distance_to(lp) - 0.6

var _vez := 0
var _dt3 := [0.0, 0.0, 0.0]
func actualizar(pos: Vector3, dentro: bool, delta: float, foto := false, sala := "") -> void:
	var gi: bool = get_parent().get("luz") != null and get_parent().luz.hay
	_sala_jugador = sala
	_t += delta
	_t_sel -= delta
	_desde_fuera(pos, dentro, foto)
	# qué lámparas tapa una pared: de tres en tres, que todas a la vez se notaba
	for k in mini(3, luces.size()):
		_i_tapa = (_i_tapa + 1) % luces.size()
		if luces[_i_tapa]["on"] and _vistas.has(luces[_i_tapa]["lv"]):
			_tapa(luces[_i_tapa], pos + Vector3(0, 1.6, 0), get_world_3d().direct_space_state)
	if _t_sel <= 0.0 or foto:
		_t_sel = 0.3
		var lv := planta_de(pos.y) if dentro else "0"
		var ver := {lv: true}
		if not dentro:
			ver = {"0": true, "1": true, "2": true}
		else:
			# junto a una escalera o un hueco se ve la planta de arriba y la de abajo
			var i := PLANTAS.find(lv)
			if _cerca_escalera(pos):
				if i > 0:
					ver[PLANTAS[i - 1]] = true
				if i < PLANTAS.size() - 1:
					ver[PLANTAS[i + 1]] = true
		_vistas = ver
		for k in plantas:
			(plantas[k] as Node3D).visible = ver.has(k)
		# luces: las más cercanas de las plantas que se ven
		var cand: Array = []
		var ojo := pos + Vector3(0, 1.6, 0)
		var espacio := get_world_3d().direct_space_state
		for e in luces:
			if ver.has(e["lv"]) and e["on"]:
				var lp := (e["luz"] as OmniLight3D).global_position
				var d := pos.distance_to(lp)
				if e["lv"] != lv:
					d += 6.0
				if e["sala"] == sala and sala != "":
					d -= 4.0
				elif d < 26.0:
					# detrás de una pared cuenta mucho menos (por una puerta abierta sí se ve)
					if foto or not e.has("tapada"):
						_tapa(e, ojo, espacio)
					if e["tapada"]:
						d += 10.0
				cand.append([d, e])
		cand.sort_custom(func(a, b): return a[0] < b[0])
		var on := {}
		var sombras := 0
		for k in cand.size():
			var e: Dictionary = cand[k][1]
			if k < max_luces and float(cand[k][0]) < 34.0:
				on[e] = true
				# en el teléfono las lámparas no dan sombra: la de doble paraboloide se rompe con los muros grandes de la
				# casa (salas enteras a oscuras) y la de cubo cuesta seis pasadas
				var con_sombra: bool = sombras < (0 if movil else 2) and int(e["sombra"]) > 0 and float(cand[k][0]) < 14.0 and e["lv"] == lv and dentro
				(e["luz"] as OmniLight3D).shadow_enabled = con_sombra and OS.get_environment("GW_SIN_SOMBRA") == "" and OS.get_environment("GW_SIN_SOMBRA_LUCES") == ""
				if con_sombra:
					sombras += 1
		for e in luces:
			e["quiere"] = on.has(e)
		_elegir_focos(cand, lv, dentro)
		for s in sonidos:
			var a: AudioStreamPlayer3D = s["a"]
			var cerca: bool = ver.has(s["lv"]) and a.global_position.distance_to(pos) < float(s["d"]) + 2.0 and not s.get("muda", false)
			if cerca and not a.playing:
				a.play(randf() * 2.0)
			elif not cerca and a.playing:
				a.stop()
	# de tres en tres (son ochenta, y una llama tiembla de sobra a veinte veces por segundo), salvo las que se ven moverse
	_vez = (_vez + 1) % 3
	_dt3 = [_dt3[1], _dt3[2], delta]
	var de_uno := delta
	for i_luz in luces.size():
		var e: Dictionary = luces[i_luz]
		var siempre: bool = foto or e.has("foco_i") or e.has("pivote") or e.has("arranque") or e.has("susto") or e.has("cuelga") and float(e["cuelga"]["amp"]) > 0.001
		if not siempre and i_luz % 3 != _vez:
			continue
		delta = de_uno if siempre else float(_dt3[0]) + float(_dt3[1]) + float(_dt3[2])
		var o: OmniLight3D = e["luz"]
		var objetivo := 1.0 if e.get("quiere", false) else 0.0
		e["k"] = objetivo if foto else move_toward(float(e["k"]), objetivo, delta * (2.0 if not e["elec"] else 6.0))
		var k: float = e["k"]
		o.visible = k > 0.01 and not gi
		var f := _parpadeo(e, delta)
		if e.has("arranque"):
			# al dar la luz: un par de parpadeos y luego fija
			e["arranque"] = float(e["arranque"]) - delta
			if float(e["arranque"]) <= 0.0:
				e.erase("arranque")
			else:
				f *= 0.15 if fmod(float(e["arranque"]), 0.12) < 0.05 else 1.0
		if e.has("susto"):
			e["susto"] = float(e["susto"]) - delta
			if float(e["susto"]) <= 0.0:
				e.erase("susto")
			else:
				f *= 0.03 if randf() < 0.55 else randf_range(0.3, 1.1)
		if not e["on"]:
			f = 0.0
		if atenua.is_valid() and k > 0.01:
			f *= float(atenua.call(o.global_position, e["elec"]))
		if e.has("cuelga"):
			_mecer_tick(e, delta)
		o.light_energy = float(e["base"]) * f * k
		if gi:
			# la da la luz calculada (luz.gd); aquí, solo el foco con sombras de la que cuelga más cerca
			e["gi"] = f
			if e.has("foco_i"):
				var fg: Dictionary = focos[int(e["foco_i"])]
				fg["k"] = 1.0 if foto else move_toward(float(fg["k"]), 1.0, delta * 2.0)
				var sg: SpotLight3D = fg["sp"]
				sg.visible = f > 0.005
				_pon_foco(int(e["foco_i"]), sg, o.position + Vector3(0, 0.05, 0))
				sg.spot_attenuation = 2.0
				sg.light_energy = float(e["base"]) * (1.0 + float(e.get("con", 0.0))) * f * float(fg["k"]) * get_parent().luz.LAMPARA
		elif e.has("foco_i"):
			# con su foco debajo, la luz de alrededor baja (si no, taparía las sombras)
			var fo: Dictionary = focos[int(e["foco_i"])]
			var sp: SpotLight3D = fo["sp"]
			fo["k"] = 1.0 if foto else move_toward(float(fo["k"]), 1.0, delta * 3.0)
			sp.visible = k > 0.01 and f > 0.005
			_pon_foco(int(e["foco_i"]), sp, o.position + Vector3(0, 0.05, 0))
			sp.light_energy = o.light_energy * 1.15 * float(fo["k"])
			o.light_energy *= lerpf(1.0, 0.34, float(fo["k"]))
		if e.has("halo"):
			(e["halo"] as MeshInstance3D).visible = e["on"] and f > 0.15 and (plantas.get(e["lv"]) as Node3D).visible
			((e["halo"] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.55 * clampf(f, 0.0, 1.3)
		if e.has("nucleo"):
			var nu := e["nucleo"] as MeshInstance3D
			if e["on"] and not (e["tipo"] in ["vela", "fuego", "brasas"]) and (e.get("brillos", []) as Array).is_empty():
				nu.visible = f > 0.15 and (plantas.get(e["lv"]) as Node3D).visible
			else:
				nu.visible = false
		if e.has("pivote"):
			# la bombilla de la buhardilla se balancea despacio
			var ang := sin(_t * 1.1) * 0.09 + sin(_t * 0.37) * 0.03
			var piv: Vector3 = e["pivote"]
			var rel: Vector3 = (e["pos0"] as Vector3) - piv
			var r := Basis(Vector3(1, 0, 0.3).normalized(), ang)
			o.position = piv + r * rel
			if e.has("halo"):
				(e["halo"] as MeshInstance3D).position = o.position
			if e.has("nucleo"):
				(e["nucleo"] as MeshInstance3D).position = o.position
			for q in pendulos:
				var nd: Node3D = q["nodo"]
				nd.position = piv + r * ((q["base"] as Vector3) - piv)
				nd.basis = r * (q["b0"] as Basis)
	# las llamas tiemblan solas (llama.gdshader); aquí, solo dónde están
	delta = de_uno
	if fmod(_t, 0.3) < delta:
		for g in _llamas_mm:
			var mm: MultiMesh = g["mm"]
			var base: Array = g["base"]
			if g.get("ult") == base:
				continue
			g["ult"] = base.duplicate()
			for k in base.size():
				mm.set_instance_transform(k, base[k])
	if polvo:
		polvo.emitting = dentro

## La sombra de un foco se dibuja otra vez cada vez que se mueve (setenta mil triángulos): en el teléfono, el de una lámpara que se mece la sigue un
## fotograma sí y otro no, cada foco en el suyo. A treinta veces por segundo la sombra se mece igual.
func _pon_foco(i: int, sp: SpotLight3D, p: Vector3) -> void:
	if movil and (Engine.get_process_frames() + i) % 2 != 0 and sp.position.distance_squared_to(p) < 0.04:
		return
	sp.position = p

## Los focos con sombra, para las lámparas que cuelgan más cerca (cambian solo cuando hace falta: cada cambio obliga
## a dibujar su sombra otra vez).
func _elegir_focos(cand: Array, lv: String, dentro: bool) -> void:
	if focos.is_empty():
		return
	var quieren: Array = []
	var pegadas: Array = []          # [la que va en el foco de otra, esa otra]
	if dentro:
		for c in cand:
			var e: Dictionary = c[1]
			if not (e.get("quiere", false) and e["lv"] == lv and (e.has("cuelga") or e.has("pivote"))):
				continue
			# dos bombillas a un palmo (las de la cocina) son un solo foco con la fuerza de las dos: cada foco lleva su sombra, y cuesta
			var de := -1
			for i in quieren.size():
				if (quieren[i]["luz"] as Node3D).position.distance_squared_to((e["luz"] as Node3D).position) < 1.0:
					de = i
			if de >= 0:
				if e.has("foco_i") and not quieren[de].has("foco_i"):
					e["con"] = float(quieren[de]["base"]) / maxf(0.01, float(e["base"]))
					pegadas.append([quieren[de], e])
					quieren[de] = e
				else:
					quieren[de]["con"] = float(e["base"]) / maxf(0.01, float(quieren[de]["base"]))
					pegadas.append([e, quieren[de]])
				continue
			# en el teléfono, el segundo foco solo si está muy cerca
			if quieren.size() >= mini(focos.size(), max_focos) or float(c[0]) > (5.0 if movil and not quieren.is_empty() else 11.0):
				continue
			e["con"] = 0.0
			quieren.append(e)
	for fo in focos:
		var e: Dictionary = fo["e"]
		if not e.is_empty() and not quieren.any(func(x): return is_same(x, e)):
			e.erase("foco_i")
			fo["e"] = {}
			(fo["sp"] as SpotLight3D).visible = false
	for e in quieren:
		if e.has("foco_i"):
			continue
		for i in focos.size():
			var fo: Dictionary = focos[i]
			if (fo["e"] as Dictionary).is_empty():
				fo["e"] = e
				fo["k"] = 0.0
				# el número, no el foco: un diccionario dentro de otro que lo contiene no se puede comparar
				e["foco_i"] = i
				var sp: SpotLight3D = fo["sp"]
				var o: OmniLight3D = e["luz"]
				sp.light_color = o.light_color
				sp.spot_range = o.omni_range * 1.15
				sp.spot_attenuation = o.omni_attenuation * 0.85
				break
	for e in luces:
		if e.has("foco_de"):
			e.erase("foco_de")
	for x in pegadas:                # su luz directa la da ya ese foco: luz.gd la quita de la calculada
		if x[1].has("foco_i"):
			x[0]["foco_de"] = x[1]["foco_i"]

func _parpadeo(e: Dictionary, delta: float) -> float:
	var t: float = _t + float(e["fase"])
	match String(e["tipo"]):
		"fuego":
			return 0.78 + 0.14 * sin(t * 9.1) + 0.08 * sin(t * 17.3 + 1.2) + 0.06 * sin(t * 3.3) + randf() * 0.06
		"vela":
			return 0.9 + 0.06 * sin(t * 7.3) + 0.04 * sin(t * 13.1) + (randf() * 0.08 if randf() < 0.15 else 0.0)
		"lampara":
			return 0.95 + 0.03 * sin(t * 5.0) + 0.02 * sin(t * 11.0)
		"brasas":
			return 0.75 + 0.2 * sin(t * 0.9) + 0.06 * sin(t * 4.1)
		"fallo":
			# casi siempre encendida; de vez en cuando chisporrotea o se va un momento
			e["corte"] = float(e["corte"]) - delta
			if float(e["corte"]) <= -randf_range(3.0, 9.0):
				e["corte"] = randf_range(0.15, 1.2)
			if float(e["corte"]) > 0.0:
				return 0.05 if randf() < 0.6 else randf_range(0.3, 1.0)
			return 0.92 + 0.05 * sin(t * 50.0)
		_:
			return 0.97 + 0.03 * sin(t * 3.0)

var _escaleras: Array = []
func _cerca_escalera(pos: Vector3) -> bool:
	if _escaleras.is_empty():
		var gw := get_parent()
		for r in gw.datos.get("rampas", []):
			var a: Array = r["a"]
			var b: Array = r["b"]
			_escaleras.append([Vector2(float(a[0]), float(a[1])), Vector2(float(b[0]), float(b[1])), float(r["yA"]), float(r["yB"])])
	var p2 := Vector2(pos.x, pos.z)
	for s in _escaleras:
		var y0 := minf(s[2], s[3]) - 1.0
		var y1 := maxf(s[2], s[3]) + 2.0
		if pos.y < y0 or pos.y > y1:
			continue
		var q := Geometry2D.get_closest_point_to_segment(p2, s[0], s[1])
		if q.distance_to(p2) < 7.0:
			return true
	return false
