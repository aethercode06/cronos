extends Node3D
class_name GwBosque
## El bosque de Greywood con árboles y plantas de verdad: pinos, árboles muertos y algún árbol de hoja (Ez-Tree,
## los mismos de Zarek), y el sotobosque de Poly Haven (helechos, matas, troncos caídos, tocones, corteza, ramas
## secas, raíces, musgo, piedras, setas y hierba seca). Dónde va cada cosa lo decide tools/greywood/bosque.py
## (greywood/bosque.json). Cada «capa» es una malla con sus sitios y el anillo de distancias donde se dibuja
## ([desde, hasta) metros alrededor del jugador): árbol entero cerca, aligerado a media distancia e impostor lejos;
## plantas enteras cerca y con su nivel de detalle reducido más lejos. Cada capa tiene 4 cuartos alrededor del
## jugador (lo que queda detrás de la cámara no se dibuja) y se rehace al moverse (MultiMesh con el búfer entero):
## pocos nodos y la distancia exacta de cada planta.

signal listo
enum {ENTERO, MEDIO, FOTO, SOMBRA}
## Desde dentro de la casa, en el teléfono, de noche y por una ventana: el árbol aligerado hasta 12 m y su foto hasta 70 (enteros eran 300.000
## triángulos para cuatro ramas que se adivinan).
const DE_DENTRO := {ENTERO: [0.0, 0.0], MEDIO: [0.0, 12.0], FOTO: [12.0, 70.0], SOMBRA: [0.0, 0.0]}
const CELDA := 16.0
const JUNTOS := 1500             # triángulos
var movil := false
var _shader: Shader
var _shader_tronco: Shader
var _cache: Dictionary = {}
var _imp_pend: Dictionary = {}    # especie -> malla para la foto del impostor
var _imp_cache: Dictionary = {}
static var _pos_puesta := false
var arboles_n := 0
var plantas_n := 0
var capas: Array = []             # {g, malla, desde, hasta, mmi: [4]}
var _grupos: Dictionary = {}      # grupo -> {pos: PackedVector2Array, xf: PackedFloat32Array (12 por sitio), celdas}
var _ult := Vector3(INF, 0, INF)
var _t := 0.0
var cerca := 22.0
var corte := 34.0
var fin := 150.0

## Color de terror de cada tipo: tinte y saturación de las hojas; la corteza, gris y con el pie oscuro.
const TONO_HOJAS := {"pino": [Color(0.5, 0.56, 0.5), 0.55], "roble": [Color(0.5, 0.5, 0.4), 0.45], "fresno": [Color(0.5, 0.5, 0.42), 0.45],
	"alamo": [Color(0.55, 0.52, 0.4), 0.4], "arbusto": [Color(0.52, 0.55, 0.46), 0.5]}
const TONO_CORTEZA := [Color(0.46, 0.46, 0.45), 0.4]

func construir(datos_bosque: Dictionary, cuerpo_padre: Node3D) -> void:
	if not _pos_puesta:      # la maleza se aparta de sus piernas
		_pos_puesta = true
		RenderingServer.global_shader_parameter_add("evan_pos", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, -99, 0, 0.7))
	movil = OS.get_name() == "Android" or OS.get_environment("ZAREK_MOVIL") == "1"
	_shader = load("res://greywood/vegetacion.gdshader")
	# los troncos y las ramas gordas no dejan ver nada: con el mismo sombreado que las hojas (que recorta), la gráfica no podía quitarse de encima lo que
	# tapan antes de pintarlo
	_shader_tronco = Shader.new()
	_shader_tronco.code = _shader.code.replace("render_mode cull_disabled;", "render_mode cull_disabled;\n#define OPACA")
	var t0 := Time.get_ticks_msec()
	if movil:
		cerca = 16.0
		corte = 26.0
		fin = 120.0
	var arboles: Dictionary = datos_bosque.get("arboles", {})
	for esp in arboles:
		var malla := _malla_glb("res://zarek/arboles/%s.glb" % esp)
		if malla == null:
			continue
		var muerto := String(esp).begins_with("muerto")
		var fx := 0.012 if muerto else (0.025 if String(esp).begins_with("pino") else 0.035)
		var tb := 0.0 if muerto else 0.03
		var g := _grupo(esp, arboles[esp], 1.0)
		var medio := _con_viento(_arbol_medio(malla), fx, tb, esp)
		_capa(g, _con_viento(malla, fx, tb, esp), 0.0, cerca, not movil)["clase"] = ENTERO
		_capa(g, medio, cerca, 70.0 if movil else 90.0, false)["clase"] = MEDIO
		if movil:      # la sombra la da el árbol aligerado: en el suelo no se distingue y es un tercio de lo que hay que dibujar
			var so := _capa(g, medio, 0.0, cerca, true)
			so["clase"] = SOMBRA
			for q in so.mmi:
				(q as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_imp_pend[esp] = malla
		arboles_n += (arboles[esp] as Array).size()
	var plantas: Dictionary = datos_bosque.get("plantas", {})
	var cerca_p := 4.5 if movil else 10.0
	for nombre in plantas:
		var path := ""
		for base in ["res://zarek/muebles/%s.glb", "res://zarek/objetos/%s.glb", "res://zarek/arboles/%s.glb"]:
			if ResourceLoader.exists(base % nombre):
				path = base % nombre
				break
		if path == "":
			continue
		var hasta := _alcance(nombre) * (0.8 if movil else 1.0)
		var sombra: bool = (nombre in ["boulder_01", "rock_moss_set_01", "rock_moss_set_02", "dead_tree_trunk", "dead_tree_trunk_02", "tree_stump_01", "tree_stump_02"]) and not movil
		# en el teléfono, menos hojarasca menuda (no se nota y pesa)
		var dens := 0.65 if movil and nombre in ["bark_debris_01", "dry_branches_medium_01", "moss_01", "grass_medium_02", "pine_roots"] else 1.0
		for pt in _partes(path, nombre):
			var g := _grupo("%s_%d" % [nombre, int(pt[2])], plantas[nombre], dens, pt[1])
			var lod: Mesh = pt[3]
			var lejos: Mesh = pt[4]
			g["planta"] = true
			if lod != null and hasta > cerca_p + 2.0:
				_capa(g, pt[0], 0.0, cerca_p, sombra)
				_capa(g, lod, cerca_p, 11.0 if lejos and hasta > 14.0 else hasta, false)
				if lejos and hasta > 14.0:
					_capa(g, lejos, 11.0, hasta, false)
			else:
				_capa(g, pt[0], 0.0, hasta, sombra)
		plantas_n += (plantas[nombre] as Array).size()
	# choques de troncos y rocas (en un cuerpo aparte, montado antes de meterlo en la escena)
	var sb := StaticBody3D.new()
	sb.name = "ChoquesBosque"
	for c in datos_bosque.get("choques", []):
		var r := float(c[2])
		if r < 0.08:
			continue
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = r
		sh.height = 4.0
		cs.shape = sh
		cs.position = Vector3(float(c[0]), 2.0, float(c[1]))
		sb.add_child(cs)
	cuerpo_padre.add_child(sb)
	print("GW bosque: %d árboles, %d plantas, %d capas, %d nodos en %d ms" % [arboles_n, plantas_n, capas.size(), get_child_count(), Time.get_ticks_msec() - t0])

## Sitios de un grupo: transformaciones en un búfer de 12 floats por sitio y una rejilla de celdas de 16 m.
func _grupo(nombre: String, lista: Array, dens: float, xf_parte := Transform3D.IDENTITY) -> Dictionary:
	if _grupos.has(nombre):
		return _grupos[nombre]
	var pos := PackedVector2Array()
	var xf := PackedFloat32Array()
	var celdas := {}
	var i := 0
	for it in lista:
		i += 1
		if dens < 1.0 and float((i * 7919) % 100) / 100.0 >= dens:
			continue
		var x := float(it[0])
		var z := float(it[1])
		var sc := float(it[2])
		var t := Transform3D(Basis(Vector3.UP, float(it[3])).scaled(Vector3(sc, sc, sc)), Vector3(x, 0.0, z)) * xf_parte
		var k := Vector2i(floori(x / CELDA), floori(z / CELDA))
		if not celdas.has(k):
			celdas[k] = PackedInt32Array()
		var lista_k: PackedInt32Array = celdas[k]
		lista_k.append(pos.size())
		celdas[k] = lista_k
		pos.append(Vector2(x, z))
		var b := t.basis
		xf.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z]))
	var g := {"id": nombre, "pos": pos, "xf": xf, "celdas": celdas}
	_grupos[nombre] = g
	return g

## ¿Hay maleza alta (hasta la cintura o más) a menos de r de p?
func maleza(p: Vector3, r: float) -> bool:
	var k := Vector2i(floori(p.x / CELDA), floori(p.z / CELDA))
	for n in ["shrub_02_0", "arbusto_1_0", "arbusto_2_0", "arbusto_3_0"]:
		if not _grupos.has(n):
			continue
		var g: Dictionary = _grupos[n]
		if not (g.celdas as Dictionary).has(k):
			continue
		for i in g.celdas[k]:
			if (g.pos[i] as Vector2).distance_to(Vector2(p.x, p.z)) < r:
				return true
	return false

func _capa(g: Dictionary, malla: Mesh, desde: float, hasta: float, sombra: bool) -> Dictionary:
	var c := {"g": g, "malla": malla, "desde": desde, "hasta": hasta, "mmi": [], "n": [0, 0, 0, 0], "tri": GwLigero.triangulos(malla as ArrayMesh) if malla is ArrayMesh else 0}
	for q in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = malla
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if sombra else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		(c.mmi as Array).append(mmi)
	capas.append(c)
	return c

## `actualizar` rehace las capas alrededor de «p» si el jugador se ha movido 2,5 m; con «de_golpe», todo en el mismo fotograma (fotos, pruebas).
## Qué hace falta dibujar: FUERA todo; DENTRO (sin una puerta a la calle abierta cerca) solo los árboles que se ven por las ventanas; ABAJO nada.
## Antes las 900 mallas del bosque se pedían también en la cocina y en el sótano.
enum {FUERA, DENTRO, ABAJO}
var modo := FUERA
func pon_modo(m: int) -> void:
	if m == modo:
		return
	var antes := modo
	modo = m
	visible = m != ABAJO
	if antes == DENTRO or antes == ABAJO or movil:
		_ult = Vector3(INF, 0, INF)      # lo que no se rehacía, al sitio de ahora
	for c in capas:
		_ve(c)

func _ve(c: Dictionary) -> void:
	var si: bool = modo == FUERA or (modo == DENTRO and not c.g.has("planta"))
	for q in 4:
		(c.mmi[q] as MultiMeshInstance3D).visible = si and int(c.n[q]) > 0

## Quién queda en cada capa se calcula en otro hilo (son 8 ms de procesador: hechos aquí, cada dos metros y medio andados había un tirón) y luego
## se va poniendo a ratos, un grupo entero cada vez.
var _hilo := -1
var _hecho: Array = []           # lo deja listo el hilo: [[capa, búferes, cuántos], …] por grupo
func actualizar(p: Vector3, delta: float, de_golpe := false) -> void:
	_t -= delta
	RenderingServer.global_shader_parameter_set("evan_pos", Vector4(p.x, p.y, p.z, 0.75))
	if modo == ABAJO:
		return
	if _hilo >= 0:
		if not de_golpe and not WorkerThreadPool.is_task_completed(_hilo):
			return
		WorkerThreadPool.wait_for_task_completion(_hilo)
		_hilo = -1
	if not _hecho.is_empty():
		var t0 := Time.get_ticks_usec()
		while not _hecho.is_empty():
			for x in _hecho.pop_back():
				_llena(x)
			if not de_golpe and Time.get_ticks_usec() - t0 > 600:
				return
	var d := Vector2(p.x - _ult.x, p.z - _ult.z).length()
	if d >= (2.5 if modo == FUERA else 6.0) and (de_golpe or _t <= 0.0):
		_t = 0.25
		_ult = p
		var grupos := {}
		for c in capas:
			if modo == FUERA or not c.g.has("planta"):
				if not grupos.has(c.g.id):
					grupos[c.g.id] = []
				(grupos[c.g.id] as Array).append(c)
		var centro := Vector2(p.x, p.z)
		if de_golpe:
			_calcula(grupos.values(), centro)
			while not _hecho.is_empty():
				for x in _hecho.pop_back():
					_llena(x)
			if OS.get_environment("GW_T_BOSQUE") == "1":
				_informe(Time.get_ticks_usec(), 0)
		else:
			# (con prisa: sin ella espera detrás de los sombreados que el motor esté preparando: el bosque no seguía a Evan, y al cambiar de
			# modo el juego se paraba a esperarlo)
			_hilo = WorkerThreadPool.add_task(_calcula.bind(grupos.values(), centro), true)

func _exit_tree() -> void:
	_espera_hilo()

func _espera_hilo() -> void:
	if _hilo >= 0:
		WorkerThreadPool.wait_for_task_completion(_hilo)
		_hilo = -1

## (En el hilo: aquí solo se lee.)
func _calcula(grupos: Array, centro: Vector2) -> void:
	var sale := []
	for l: Array in grupos:
		var q := []
		for c in l:
			q.append(_rehacer(c, centro))
		sale.append(q)
	_hecho = sale

func _rehacer(c: Dictionary, centro: Vector2) -> Array:
	var g: Dictionary = c.g
	var r0: float = c.desde
	var r1: float = c.hasta
	if movil and modo == DENTRO and c.has("clase") and not _imp_cache.is_empty():
		r0 = DE_DENTRO[c["clase"]][0]
		r1 = DE_DENTRO[c["clase"]][1]
	var r0q := r0 * r0
	var r1q := r1 * r1
	# (los Packed*Array son valores: guardados en un Array, append_array cambiaría una copia)
	var b0 := PackedFloat32Array()
	var b1 := PackedFloat32Array()
	var b2 := PackedFloat32Array()
	var b3 := PackedFloat32Array()
	var pos: PackedVector2Array = g.pos
	var xf: PackedFloat32Array = g.xf
	var celdas: Dictionary = g.celdas
	var k0 := Vector2i(floori((centro.x - r1) / CELDA), floori((centro.y - r1) / CELDA))
	var k1 := Vector2i(floori((centro.x + r1) / CELDA), floori((centro.y + r1) / CELDA))
	for kx in range(k0.x, k1.x + 1):
		for kz in range(k0.y, k1.y + 1):
			var k := Vector2i(kx, kz)
			if not celdas.has(k):
				continue
			for i in celdas[k]:
				var v: Vector2 = pos[i] - centro
				var dq := v.length_squared()
				if dq < r0q or dq >= r1q:
					continue
				var tr := xf.slice(i * 12, i * 12 + 12)
				if v.x < 0.0:
					if v.y < 0.0:
						b0.append_array(tr)
					else:
						b2.append_array(tr)
				elif v.y < 0.0:
					b1.append_array(tr)
				else:
					b3.append_array(tr)
	# si todo lo de alrededor pesa poco, los cuatro cuartos en una malla: cuesta más dar cuatro órdenes que calcular lo que queda a la espalda
	if (b0.size() + b1.size() + b2.size() + b3.size()) / 12 * int(c.tri) < JUNTOS:
		b0.append_array(b1)
		b0.append_array(b2)
		b0.append_array(b3)
		b1 = PackedFloat32Array()
		b2 = PackedFloat32Array()
		b3 = PackedFloat32Array()
	var bufs := [b0, b1, b2, b3]
	var ns := []
	for q in 4:
		var b: PackedFloat32Array = bufs[q]
		var n := b.size() / 12
		ns.append(n)
		if n == 0:
			continue
		# el sitio va por tramos: así casi nunca hay que pedirle memoria nueva a la gráfica. Lo que sobra repite la última (y no se dibuja)
		var cabe := 8
		while cabe < n:
			cabe = cabe * 3 / 2
		var ult := b.slice((n - 1) * 12)
		for i in cabe - n:
			b.append_array(ult)
		bufs[q] = b
	return [c, bufs, ns]

func _llena(x: Array) -> void:
	var c: Dictionary = x[0]
	for q in 4:
		var n: int = x[2][q]
		c.n[q] = n
		if n == 0:
			continue
		var mm: MultiMesh = (c.mmi[q] as MultiMeshInstance3D).multimesh
		var cabe: int = (x[1][q] as PackedFloat32Array).size() / 12
		if mm.instance_count != cabe:
			mm.instance_count = cabe
		mm.visible_instance_count = n
		mm.buffer = x[1][q]
	_ve(c)

func _informe(t0: int, n_total: int) -> void:
	print("GW bosque rehecho: %d sitios en %.1f ms" % [n_total, (Time.get_ticks_usec() - t0) / 1000.0])
	var top: Array = []
	for c in capas:
		var n := 0
		for m in c.mmi:
			n += maxi(0, (m as MultiMeshInstance3D).multimesh.visible_instance_count)
		var tri := 0
		var me: Mesh = c.malla
		for si in me.get_surface_count():
			tri += (me as ArrayMesh).surface_get_array_index_len(si) / 3 if me is ArrayMesh else 0
		var nombre := ""
		for k in _grupos:
			if k == c.g.id:
				nombre = k
		top.append([n * tri, nombre, n, tri, c.desde, c.hasta])
	top.sort_custom(func(a, b): return a[0] > b[0])
	for t in top.slice(0, 14):
		print("   %8d tri  %-28s %4d × %5d  [%.0f-%.0f m]" % t)

func _alcance(nombre: String) -> float:
	if nombre.begins_with("veg_"):
		return 16.0
	if nombre.begins_with("grass") or nombre in ["bark_debris_01", "dry_branches_medium_01", "moss_01", "nettle_plant", "pine_roots"]:
		return 24.0
	if nombre.contains("fern") or nombre.contains("shrub") or nombre.contains("root") or nombre.begins_with("arbusto"):
		return 34.0
	return 55.0

## Mallas de un modelo: [malla con viento o color de terror, transformación dentro del modelo, n.º, nivel reducido].
func _partes(path: String, nombre: String) -> Array:
	var out: Array = []
	if nombre.begins_with("arbusto"):
		var am := _malla_glb(path)
		if am:
			out.append([_con_viento(am, 0.12, 0.03, nombre), Transform3D.IDENTITY, 0, _con_viento(_arbol_medio(am), 0.12, 0.03, nombre), null])
		return out
	var raiz: Node3D = (load(path) as PackedScene).instantiate()
	var viento := {"fern_02": [0.15, 0.02], "shrub_01": [0.1, 0.02], "shrub_02": [0.1, 0.02], "shrub_03": [0.1, 0.02], "shrub_04": [0.1, 0.02],
		"grass_medium_01": [0.3, 0.01], "grass_medium_02": [0.3, 0.01], "nettle_plant": [0.2, 0.015]}
	# las piezas de un modelo (los cuatro helechos, las seis ortigas) van siempre juntas en cada sitio: si comparten material son UNA malla. Eran
	# 126 mallas por cuatro cuartos, y cada una es una orden aparte para la gráfica
	var enteras := {}
	var ligeras := {}
	var hay := false
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		var lod := _lod(m3.mesh)
		hay = hay or lod != null
		var xf := _xf_rel(m3, raiz)
		for si in m3.mesh.get_surface_count():
			var mat := m3.mesh.surface_get_material(si)
			if not enteras.has(mat):
				enteras[mat] = SurfaceTool.new()
				ligeras[mat] = SurfaceTool.new()
			(enteras[mat] as SurfaceTool).append_from(m3.mesh, si, xf)
			(ligeras[mat] as SurfaceTool).append_from(lod if lod else m3.mesh, si, xf)
	var malla := _de_piezas(enteras)
	var lod_m: Mesh = _de_piezas(ligeras) if hay else null
	var lejos: Mesh = null
	if movil:      # tres escalones: a los pies, lo que se desvía menos de 2 cm; hasta 11 m, el de siempre; más allá, la mitad de ese
		var ent := malla
		malla = _aligerada(ent, 0.02, 0.0)
		if lod_m == null:
			lod_m = _aligerada(ent, 0.0, 0.3)
			if GwLigero.triangulos(lod_m) * 10 > GwLigero.triangulos(malla) * 7:
				lod_m = null
		if lod_m:
			lejos = _aligerada(ent, 0.0, 0.5 * GwLigero.triangulos(lod_m) / maxf(1.0, GwLigero.triangulos(ent)))
			if GwLigero.triangulos(lejos) * 10 > GwLigero.triangulos(lod_m) * 7:
				lejos = null
	var ms := [malla, lod_m, lejos]
	for i in 3:
		if ms[i] == null:
			continue
		if viento.has(nombre):
			var v: Array = viento[nombre]
			ms[i] = _con_viento(ms[i], float(v[0]), float(v[1]), nombre)
		else:
			ms[i] = _tenir(ms[i], nombre)
	out.append([ms[0], Transform3D.IDENTITY, 0, ms[1], ms[2]])
	raiz.free()
	return out

## La versión ligera de una malla: la más ligera que se desvíe menos de `error` metros, o la que más se acerque a esa fracción de triángulos.
func _aligerada(m: ArrayMesh, error: float, fraccion: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for si in m.get_surface_count():
		var a := m.surface_get_arrays(si)
		var c := a.duplicate()
		var peso := 0.35
		if a[Mesh.ARRAY_NORMAL] != null:
			c[Mesh.ARRAY_NORMAL] = Transform3D(Basis.from_scale(Vector3.ONE * peso), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, c)
		im.generate_lods(rad_to_deg(acos(peso * peso * cos(deg_to_rad(25.0)))), 60.0, [])
		var nt := (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if a[Mesh.ARRAY_INDEX] != null else 0
		var mejor: PackedInt32Array = a[Mesh.ARRAY_INDEX] if nt > 0 else PackedInt32Array()
		var dif := absf(1.0 - fraccion)
		for i in im.get_surface_lod_count(0):
			var li := im.get_surface_lod_indices(0, i)
			if error > 0.0:
				if im.get_surface_lod_size(0, i) <= error:
					mejor = li
			else:
				var f := float(li.size() / 3) / maxf(1.0, nt)
				if absf(f - fraccion) < dif:
					dif = absf(f - fraccion)
					mejor = li
		var h: Array = GwLigero._solo_usados(a, mejor, {}, [])[0] if nt > 0 else a
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, h, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		out.surface_set_material(si, m.surface_get_material(si))
	return out

func _de_piezas(d: Dictionary) -> ArrayMesh:
	var m := ArrayMesh.new()
	for mat in d:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (d[mat] as SurfaceTool).commit_to_arrays(), [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		m.surface_set_material(m.get_surface_count() - 1, mat)
	return m

## Copia de una malla importada con su nivel de detalle reducido (~1/5 de los triángulos), o null si no lo tiene.
func _lod(malla: Mesh) -> Mesh:
	var out := ArrayMesh.new()
	var alguno := false
	for si in malla.get_surface_count():
		var arr: Array = malla.surface_get_arrays(si)
		var sd: Dictionary = RenderingServer.mesh_get_surface(malla.get_rid(), si)
		var n_ix: int = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if arr[Mesh.ARRAY_INDEX] != null else 0
		var mejor := PackedInt32Array()
		var ancho := 2 if (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() <= 65535 else 4
		for l in sd.get("lods", []):
			var bytes: PackedByteArray = l.get("index_data", PackedByteArray())
			var cnt := bytes.size() / ancho
			# el nivel más cercano a 1/5 de los triángulos (entre 1/20 y 1/2,5)
			if cnt >= n_ix / 20 and cnt * 5 <= n_ix * 2 and (mejor.is_empty() or absi(cnt * 5 - n_ix) < absi(mejor.size() * 5 - n_ix)):
				mejor = PackedInt32Array()
				mejor.resize(cnt)
				for q in cnt:
					mejor[q] = bytes.decode_u16(q * 2) if ancho == 2 else bytes.decode_u32(q * 4)
		if not mejor.is_empty():
			arr[Mesh.ARRAY_INDEX] = mejor
			alguno = true
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(si, malla.surface_get_material(si))
	return out if alguno else null

func _tenir(malla: Mesh, nombre: String) -> Mesh:
	var clave := "t_%d" % malla.get_instance_id()
	if _cache.has(clave):
		return _cache[clave]
	var copia: Mesh = malla.duplicate()
	var k := Color(0.62, 0.63, 0.62) if not nombre.begins_with("veg_") else Color(0.72, 0.68, 0.62)
	for si in copia.get_surface_count():
		var orig := malla.surface_get_material(si)
		if orig is BaseMaterial3D:
			var bm: BaseMaterial3D = (orig as BaseMaterial3D).duplicate()
			bm.albedo_color = bm.albedo_color * k
			copia.surface_set_material(si, bm)
	_cache[clave] = copia
	return copia

func _xf_rel(n: Node3D, raiz: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var q: Node = n
	while q and q != raiz:
		if q is Node3D:
			t = (q as Node3D).transform * t
		q = q.get_parent()
	return t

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
			# nivel de detalle reducido de la malla original (para el árbol de media distancia)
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
					bm.cull_mode = BaseMaterial3D.CULL_DISABLED
				am.surface_set_material(am.get_surface_count() - 1, bm)
	raiz.free()
	return am

## Árbol de media distancia: un 30 % de las tarjetas de hojas (más grandes) y la corteza aligerada.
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

## Copia de una malla con el material de viento y el color de terror (greywood/vegetacion.gdshader).
func _con_viento(malla: Mesh, flex: float, temblor: float, nombre: String) -> Mesh:
	var clave := "%d_%.3f_%.3f" % [malla.get_instance_id(), flex, temblor]
	if _cache.has(clave):
		return _cache[clave]
	var copia: Mesh = malla.duplicate()
	var alto := maxf(malla.get_aabb().end.y, 0.05)
	var tipo := "pino"
	for t in TONO_HOJAS:
		if nombre.contains(t):
			tipo = t
	if nombre.begins_with("grass") or nombre.begins_with("nettle"):
		tipo = "hierba"
	for si in copia.get_surface_count():
		var orig := malla.surface_get_material(si)
		var sm := ShaderMaterial.new()
		sm.shader = _shader
		sm.set_shader_parameter("altura", alto)
		var es_tronco := false
		var hoja := false
		var col := Color(1, 1, 1)
		if orig is BaseMaterial3D:
			var bm := orig as BaseMaterial3D
			col = bm.albedo_color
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
				hoja = true
			else:
				es_tronco = true
		if tipo == "hierba":
			# hierba alta seca: amarillenta, gris y sin brillo
			col = col * Color(0.78, 0.72, 0.55)
			sm.set_shader_parameter("saturacion", 0.45)
			sm.set_shader_parameter("trasluz", Vector3(0.05, 0.05, 0.03))
		elif hoja:
			var t: Array = TONO_HOJAS[tipo] if TONO_HOJAS.has(tipo) else TONO_HOJAS["pino"]
			col = col * (t[0] as Color)
			sm.set_shader_parameter("saturacion", float(t[1]))
			sm.set_shader_parameter("trasluz", Vector3(0.04, 0.06, 0.035))
		elif es_tronco:
			col = col * (TONO_CORTEZA[0] as Color)
			sm.set_shader_parameter("saturacion", float(TONO_CORTEZA[1]))
			sm.set_shader_parameter("pie_oscuro", 0.45)
		if es_tronco and tipo != "hierba":
			sm.shader = _shader_tronco
		sm.set_shader_parameter("color", col)
		sm.set_shader_parameter("flex", flex)
		sm.set_shader_parameter("temblor", 0.0 if es_tronco else temblor)
		copia.surface_set_material(si, sm)
	_cache[clave] = copia
	return copia

## Impostores de los árboles lejanos: cada especie se fotografía de frente y de lado y lejos se dibuja con esas dos imágenes en dos planos cruzados
## (4 triángulos). Al terminar emite «listo».
## Las fotos van ya hechas (greywood/impostores/, con tests/gw_impostores.tscn): hacerlas en la carga eran dos segundos en el teléfono, y algo peor: esas
## vistas sueltas llevan otro lienzo (sin bordes suaves y sin HDR), y en cuanto el motor dibuja algo en un lienzo nuevo prepara TODOS los sombreados de la casa
## también para él: tres juegos enteros que no se usaban nunca, en cada actualización.
const FOTOS := "res://greywood/impostores/%s_%d.webp"
func crear_impostores() -> void:
	if OS.get_environment("GW_SIN_IMPOSTORES") == "1":
		listo.emit()
		return
	var t0 := Time.get_ticks_msec()
	for esp in _imp_pend:
		var imp := await _foto_impostor(_imp_pend[esp], esp)
		if imp == null:
			continue
		_imp_cache[esp] = imp
		_espera_hilo()
		var g: Dictionary = _grupos[esp]
		for c in capas:
			if c.g.id == g.id and float(c.desde) > 0.0:
				c.hasta = corte
		_capa(g, imp, corte, fin, false)["clase"] = FOTO
	print("GW impostores: %d especies en %d ms" % [_imp_cache.size(), Time.get_ticks_msec() - t0])
	_espera_hilo()
	_hecho = []
	_ult = Vector3(INF, 0, INF)
	listo.emit()

func _foto_impostor(malla: Mesh, esp: String) -> Mesh:
	if malla == null:
		return null
	var ab := malla.get_aabb()
	var alto := ab.size.y
	var ancho := maxf(ab.size.x, ab.size.z)
	var res := Vector2i(256, int(clampf(256.0 * alto / maxf(ancho, 0.1), 256.0, 512.0)))
	var fotos := []
	var deja := OS.get_environment("GW_HORNEA_IMPOSTORES")
	for lado in 2:
		if deja == "" and ResourceLoader.exists(FOTOS % [esp, lado]):
			fotos.append(load(FOTOS % [esp, lado]))
			continue
		if DisplayServer.get_name() == "headless":
			return null
		var img := await _hace_foto(_con_viento(malla, 0.0, 0.0, String(esp) + "_foto"), res, lado, ab)
		if img == null or img.is_empty():
			return null
		img.convert(Image.FORMAT_RGBA8)
		if deja != "":
			img.save_png(deja.path_join("%s_%d.png" % [esp, lado]))
		img.generate_mipmaps()
		fotos.append(ImageTexture.create_from_image(img))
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
		var mat := ShaderMaterial.new()
		mat.shader = load("res://greywood/impostor.gdshader")
		mat.set_shader_parameter("foto", fotos[lado])
		st.set_material(mat)
		st.commit(am)
	return am

func _hace_foto(malla: Mesh, res: Vector2i, lado: int, ab: AABB) -> Image:
	var alto := ab.size.y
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
	return img
