extends RefCounted
class_name GwLigero
## La geometría, a dieta (29 dic 2026). En el teléfono el vestíbulo pedía 1.150.000 triángulos para 576.000 puntos de imagen: dos por punto. Ahí la
## gráfica se ahoga aunque se baje la resolución. La causa: todo lo que se junta por código (tarros, molduras, escaleras, la casa recortada) perdía las
## versiones ligeras que hace el motor al importar, y las piezas que ocupan la casa entera se dibujan siempre enteras y con todo su detalle.
## Aquí, al acabar de montar la casa:
##  · lo muy grande se parte en trozos: cada uno se quita si no se ve y se aligera con la distancia;
##  · a todo lo que no lleva versiones ligeras se le hacen (ImporterMesh, las mismas del importador), en varios hilos;
##  · la de cerca también se afina: lo que se desvía menos de un milímetro y pico no se nota ni con la cara pegada;
##  · los vértices, comprimidos: la mitad de memoria que leer;
##  · los modelos importados que más pesan se cambian por su copia de greywood/ligeros/ (tools/greywood/ligeros: LEEME.md). Las versiones que les hace el
##    importador no pueden tocar los bordes ni las costuras: un armario seguía con sus ocho mil triángulos a diez metros.
## Cada mando de aquí se puede quitar: GW_SIN=ligero. GW_VER_LIGERO=1 lista lo que cambia.
const MINIMO := 260              # triángulos: por debajo no compensa
const TOPE := 4500               # triángulos por trozo…
const CORTO := 1.5               # …o hasta que mida esto (metros)
const ERROR := 0.0013            # metros
const ERROR_PIEL := 0.0009       # los brazos de Evan, a medio metro de los ojos: punto y medio de pantalla
const ERROR_SOMBRA := 0.02      # la sombra de cada cosa la hace una versión que se desvía hasta 2 cm: en el suelo no se distingue y es la cuarta parte
static var PALMO := float(OS.get_environment("GW_PALMO")) if OS.get_environment("GW_PALMO") != "" else 0.14
const MIOS := (7 << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (7 << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (7 << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT) | (7 << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT) | Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS

class Obra:
	var arrs: Array = []         # una por superficie
	var modos: Array = []
	var mats: Array = []
	var nombres: Array = []
	var datos: Array = []        # los formatos de lo que lleve cada vértice aparte (ARRAY_CUSTOM)
	var bases: PackedFloat32Array
	var hechas: Array = []       # [arrays, lods, [arrays, lods] de la sombra] ya aligerados
	var partir := false
	var trozos: Array = []       # [[superficie, arrays, lods], …] si se parte

## Pedirle una malla de vuelta a la gráfica del teléfono es pararla del todo, y hay miles: solo se piden las que hacen falta. Las hechas por código se
## apuntan aquí al hacerlas; de los modelos, greywood/sin_ligeras.json dice cuáles vienen sin versiones ligeras (tests/gw_sin_ligeras.tscn).
static var _cpu := {}
static var _acabo := false
static var _lista := {}
static var pedidas := 0
static var _hechas := {}         # clave de la malla → archivo de greywood/ligeros/
static var _cambio := {}         # la del importador → la nuestra
const LIGEROS := "res://greywood/ligeros/"

static func empieza() -> void:
	_acabo = false
	_cpu.clear()
	_cambio.clear()
	pedidas = 0
	if _hechas.is_empty() and activo() and FileAccess.file_exists(LIGEROS + "lista.json") and not "ligeros" in OS.get_environment("GW_SIN").split(","):
		_hechas = JSON.parse_string(FileAccess.get_file_as_string(LIGEROS + "lista.json"))

## La copia ligera de un modelo importado (null si no la hay).
static func _la_nuestra(m: ArrayMesh) -> ArrayMesh:
	if _cambio.has(m):
		return _cambio[m]
	if m.resource_path == "" or _hechas.is_empty():
		return null
	var k := clave(m)
	if not _hechas.has(k):
		return null
	var n := ResourceLoader.load(LIGEROS + String(_hechas[k]), "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if n == null or n.get_surface_count() != m.get_surface_count() or n.get_blend_shape_count() != m.get_blend_shape_count():
		_hechas.erase(k)
		return null
	for i in n.get_surface_count():
		n.surface_set_material(i, m.surface_get_material(i))
	_cambio[m] = n
	return n

## Lo que sale después de cargar (una pieza de una misión, algo que se cae): si su modelo ya se cambió, también.
static func cambia(g: MeshInstance3D) -> void:
	if g.mesh is ArrayMesh and _cambio.has(g.mesh):
		_pon(g, _cambio[g.mesh])

static func _pon(g: GeometryInstance3D, nueva: ArrayMesh) -> void:
	if g is MultiMeshInstance3D:
		(g as MultiMeshInstance3D).multimesh.mesh = nueva
		return
	var mi := g as MeshInstance3D
	var ov := []
	for i in mi.get_surface_override_material_count():
		ov.append(mi.get_surface_override_material(i))
	mi.mesh = nueva
	for i in mini(ov.size(), nueva.get_surface_count()):
		mi.set_surface_override_material(i, ov[i])

static func apunta(m: ArrayMesh, arrs: Array) -> void:
	if not _acabo and m != null and activo():
		_cpu[m] = arrs

static func _arrays(m: ArrayMesh) -> Array:
	if _cpu.has(m) and (_cpu[m] as Array).size() == m.get_surface_count():
		return _cpu[m]
	var r := []
	for i in m.get_surface_count():
		r.append(m.surface_get_arrays(i))
	pedidas += 1
	if OS.get_environment("GW_VER_LIGERO") != "":
		print("LIGERO pedida %6d %s" % [triangulos(m), m.resource_path])
	return r

## Con qué se reconoce la malla de un modelo (el nombre interno que le pone el importador cambia cada vez que se importa).
static func clave(m: ArrayMesh) -> String:
	var v := PackedStringArray()
	for i in m.get_surface_count():
		v.append(str(m.surface_get_array_len(i)))
	return "%s|%s|%s" % [m.resource_path.get_slice("::", 0), m.resource_name, ",".join(v)]

static func activo() -> bool:
	return not "ligero" in OS.get_environment("GW_SIN").split(",") and (ZarekJuego.movil() or OS.get_environment("GW_LIGERO") != "")

static func tiene_ligeras(m: Mesh) -> bool:
	for i in m.get_surface_count():
		if not (RenderingServer.mesh_get_surface(m.get_rid(), i).get("lods", []) as Array).is_empty():
			return true
	return false

static func triangulos(m: ArrayMesh) -> int:
	var t := 0
	for i in m.get_surface_count():
		var n := m.surface_get_array_index_len(i)
		t += (n if n > 0 else m.surface_get_array_len(i)) / 3
	return t

## Todo lo que cuelga de `raiz`. `paso` = lo que deja respirar a la pantalla de carga.
static func haz(raiz: Node, paso: Callable, salta: Array = [], pieles: Array = []) -> void:
	if not activo():
		return
	var t0 := Time.get_ticks_msec()
	var vp := raiz.get_viewport()
	vp.disable_3d = true         # detrás de la pantalla de carga no hace falta ir dibujando la casa
	await _haz(raiz, paso, salta, pieles, t0)
	if is_instance_valid(vp):
		vp.disable_3d = false

static func _haz(raiz: Node, paso: Callable, salta: Array, pieles: Array, t0: int) -> void:
	var usan := {}               # malla → [nodos]
	var cambiadas := 0
	var t00 := Time.get_ticks_msec()
	for q0 in raiz.find_children("*", "GeometryInstance3D", true, false):
		if not is_instance_valid(q0):      # (entre fotograma y fotograma alguno se va)
			continue
		var g := q0 as GeometryInstance3D
		var m: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
		if m is ArrayMesh and m.resource_path != "" and not g.has_meta("sin_aligerar") and not salta.any(func(q): return q != null and (q as Node).is_ancestor_of(g)):
			var ya := _cambio.has(m)
			var n := _la_nuestra(m)
			if n != null:
				_pon(g, n)
				if not ya:
					cambiadas += 1
					if cambiadas % 10 == 0:
						await paso.call(0.3 * cambiadas / maxf(1.0, _hechas.size()))
				continue
		m = null
		if pieles.any(func(q): return q != null and (q as Node).is_ancestor_of(g)) and g is MeshInstance3D and (g as MeshInstance3D).skin != null and (g as MeshInstance3D).mesh is ArrayMesh:
			if (g as MeshInstance3D).mesh.get_blend_shape_count() == 0:
				usan[(g as MeshInstance3D).mesh] = [g]
			continue
		if g is MeshInstance3D:
			if (g as MeshInstance3D).skin != null or (g as MeshInstance3D).skeleton != NodePath("") and (g as MeshInstance3D).get_node_or_null((g as MeshInstance3D).skeleton) is Skeleton3D:
				continue
			m = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			m = (g as MultiMeshInstance3D).multimesh.mesh
		if not m is ArrayMesh or (m as ArrayMesh).get_blend_shape_count() > 0 or g.has_meta("sin_aligerar"):
			continue
		var fuera := false
		for s in salta:
			fuera = fuera or s != null and (s as Node).is_ancestor_of(g)
		if fuera:
			continue
		if not usan.has(m):
			usan[m] = []
		usan[m].append(g)
	if cambiadas > 0:
		print("GREYWOOD ligero: %d modelos cambiados por su copia ligera en %d ms" % [cambiadas, Time.get_ticks_msec() - t00])
	if _lista.is_empty():
		for r in JSON.parse_string(FileAccess.get_file_as_string("res://greywood/sin_ligeras.json")):
			_lista[r] = true
	var obras: Array = []        # [malla, Obra]
	var antes := 0
	var k := 0
	for m: ArrayMesh in usan:
		var t := triangulos(m)
		if t < MINIMO:
			continue
		var nodos: Array = (usan[m] as Array).filter(func(n): return is_instance_valid(n) and n.is_inside_tree())
		usan[m] = nodos
		if nodos.is_empty():
			continue
		var g: Node3D = nodos[0]
		var tam := (g.global_transform.basis.get_scale().abs() * m.get_aabb().size)
		var largo := maxf(tam.x, tam.z)
		var piel: bool = g is MeshInstance3D and (g as MeshInstance3D).skin != null
		var partir: bool = not piel and nodos.size() == 1 and g is MeshInstance3D and largo > CORTO * 1.4 and largo < 90.0 and t > TOPE * 1.5
		if not partir and not piel and m.resource_path != "" and not _lista.has(m.resource_path.get_slice("::", 0)):
			continue
		var o := Obra.new()
		o.partir = partir
		var esc := maxf(tam.x / maxf(1e-4, m.get_aabb().size.x), 1e-4) if m.get_aabb().size.x > 1e-4 else 1.0
		var suyas := _arrays(m)
		for i in m.get_surface_count():
			o.arrs.append(suyas[i])
			o.modos.append(m.surface_get_primitive_type(i))
			o.mats.append(m.surface_get_material(i))
			o.nombres.append(m.surface_get_name(i))
			o.datos.append(int(m.surface_get_format(i)) & MIOS)
			o.bases.append(ERROR_PIEL if piel else ERROR / esc)
		obras.append([m, o])
		antes += t
		k += 1
		if k % 12 == 0:
			await paso.call(0.4 * k / maxf(1.0, usan.size()))
	if obras.is_empty():
		_cpu.clear()
		_acabo = true
		return
	var t1 := Time.get_ticks_msec()
	var grupo := WorkerThreadPool.add_group_task(func(i: int): _trabaja(obras[i][1]), obras.size(), -1, true)
	while not WorkerThreadPool.is_group_task_completed(grupo):
		await paso.call(0.4 + 0.5 * WorkerThreadPool.get_group_processed_element_count(grupo) / obras.size())
	WorkerThreadPool.wait_for_group_task_completion(grupo)
	var t2 := Time.get_ticks_msec()
	var despues := 0
	var n_trozos := 0
	var ver := OS.get_environment("GW_VER_LIGERO") != ""
	for x in obras:
		var m: ArrayMesh = x[0]
		var o: Obra = x[1]
		var d := 0
		usan[m] = (usan[m] as Array).filter(func(n): return is_instance_valid(n))
		if (usan[m] as Array).is_empty():
			continue
		if o.partir:
			n_trozos += o.trozos.size()
			d = _pon_trozos(usan[m][0], o)
		else:
			var nueva := ArrayMesh.new()
			nueva.resource_name = m.resource_name
			for i in o.arrs.size():
				_mete(nueva, o.modos[i], o.hechas[i], o.mats[i], o.nombres[i], o.datos[i])
			_pon_sombra(nueva, o.modos, o.hechas)
			d = triangulos(nueva)
			for g in usan[m]:
				_pon(g, nueva)
		despues += d
		if ver:
			print("LIGERO %6d → %6d %s%s" % [triangulos(m), d, (usan[m][0] as Node).get_path().get_concatenated_names().right(70), "  en %d trozos" % o.trozos.size() if o.partir else ""])
		if n_trozos % 8 == 0:
			await paso.call(0.95)
	_cpu.clear()
	_acabo = true
	print("GREYWOOD ligero: %d mallas (%d pedidas a la gráfica) · de cerca %dk → %dk triángulos · %d trozos · leer %d ms, aligerar %d ms, poner %d ms" % [obras.size(), pedidas, antes / 1000, despues / 1000, n_trozos, t1 - t0, t2 - t1, Time.get_ticks_msec() - t2])

static func _mete(m: ArrayMesh, modo: int, h: Array, mat: Material, nombre: String, datos := 0) -> void:
	var a: Array = h[0]
	var fl := datos
	if a[Mesh.ARRAY_NORMAL] != null and not (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).is_empty() and a[Mesh.ARRAY_BONES] == null:      # (con esqueleto no se puede: la malla se quedaba sin huesos)
		fl |= Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
	m.add_surface_from_arrays(modo, a, [], h[1], fl)
	m.surface_set_material(m.get_surface_count() - 1, mat)
	if nombre != "":
		m.surface_set_name(m.get_surface_count() - 1, nombre)

static func _pon_sombra(m: ArrayMesh, modos: Array, hs: Array) -> void:
	if not hs.any(func(h): return not (h[2] as Array).is_empty()) or OS.get_environment("GW_SIN_MALLA_SOMBRA") != "":
		return
	var s := ArrayMesh.new()
	for i in hs.size():
		var h: Array = hs[i][2]
		if h.is_empty():             # esa se queda como está
			var b := []
			b.resize(Mesh.ARRAY_MAX)
			b[Mesh.ARRAY_VERTEX] = hs[i][0][Mesh.ARRAY_VERTEX]
			b[Mesh.ARRAY_INDEX] = hs[i][0][Mesh.ARRAY_INDEX]
			h = [b, hs[i][1]]
		s.add_surface_from_arrays(modos[i], h[0], [], h[1], Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	m.shadow_mesh = s

static func _pon_trozos(g: MeshInstance3D, o: Obra) -> int:
	var t := 0
	for x in o.trozos:
		var n := MeshInstance3D.new()
		n.name = "T%d_%s" % [g.get_child_count(), g.name]      # (hay código que mira cómo acaba el nombre: «_moldura» no da sombra)
		var am := ArrayMesh.new()
		var i: int = x[0]
		_mete(am, o.modos[i], [x[1], x[2]], o.mats[i], o.nombres[i], o.datos[i])
		_pon_sombra(am, [o.modos[i]], [[x[1], x[2], x[3]]])
		n.mesh = am
		n.layers = g.layers
		n.cast_shadow = g.cast_shadow
		n.material_override = g.material_override
		if i < g.get_surface_override_material_count() and g.get_surface_override_material(i):
			n.set_surface_override_material(0, g.get_surface_override_material(i))
		n.visibility_range_end = g.visibility_range_end
		n.visibility_range_end_margin = g.visibility_range_end_margin
		n.gi_mode = g.gi_mode
		for me in g.get_meta_list():
			n.set_meta(me, g.get_meta(me))
		g.add_child(n)
		t += triangulos(am)
	g.set_meta("capas_enteras", g.layers)
	g.layers = 0                 # la pieza entera se queda (hay código que mira su forma), pero no se dibuja
	return t

# ------------------------------------------------------------------ en los hilos
static func _trabaja(o: Obra) -> void:
	for i in o.arrs.size():
		var a: Array = o.arrs[i]
		if int(o.modos[i]) != Mesh.PRIMITIVE_TRIANGLES:
			o.hechas.append([a, {}, []])
			if o.partir:
				o.trozos.append([i, a, {}, []])
			continue
		_con_indices(a)
		if o.partir:
			for b in _parte(a, ERROR / o.bases[i]):
				var h := _aligera(b, o.bases[i])
				o.trozos.append([i, h[0], h[1], _sombra(h, o.bases[i] * ERROR_SOMBRA / ERROR)])
		else:
			var h := _aligera(a, o.bases[i])
			o.hechas.append([h[0], h[1], _sombra(h, o.bases[i] * ERROR_SOMBRA / ERROR)])

static func _con_indices(a: Array) -> void:
	if a[Mesh.ARRAY_INDEX] == null or (a[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
		var n := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		var ix := PackedInt32Array()
		ix.resize(n)
		for k in n:
			ix[k] = k
		a[Mesh.ARRAY_INDEX] = ix

## La superficie, partida por la mitad (en x o en z, por donde sea más larga) hasta que cada trozo tenga pocos triángulos o sea corto. `lado` = metros
## del mundo por unidad de la malla.
static func _parte(a: Array, lado: float) -> Array:
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var cx := PackedFloat32Array()
	var cz := PackedFloat32Array()
	var nt := ix.size() / 3
	cx.resize(nt)
	cz.resize(nt)
	var todos := PackedInt32Array()
	todos.resize(nt)
	for t in nt:
		var c := vs[ix[t * 3]] + vs[ix[t * 3 + 1]] + vs[ix[t * 3 + 2]]
		cx[t] = c.x / 3.0
		cz[t] = c.z / 3.0
		todos[t] = t
	var cola: Array = [todos]
	var sale := []
	while not cola.is_empty():
		var l: PackedInt32Array = cola.pop_back()
		var x0 := INF
		var x1 := -INF
		var z0 := INF
		var z1 := -INF
		for t in l:
			x0 = minf(x0, cx[t])
			x1 = maxf(x1, cx[t])
			z0 = minf(z0, cz[t])
			z1 = maxf(z1, cz[t])
		if l.size() <= TOPE or maxf(x1 - x0, z1 - z0) * lado <= CORTO:
			var nx := PackedInt32Array()
			nx.resize(l.size() * 3)
			for k in l.size():
				nx[k * 3] = ix[l[k] * 3]
				nx[k * 3 + 1] = ix[l[k] * 3 + 1]
				nx[k * 3 + 2] = ix[l[k] * 3 + 2]
			sale.append(_solo_usados(a, nx, {}, [])[0])
			continue
		var por_x := x1 - x0 >= z1 - z0
		var va := cx if por_x else cz
		var orden := PackedFloat32Array()
		for t in l:
			orden.append(va[t])
		orden.sort()
		var corte := orden[orden.size() / 2]
		if corte <= orden[0] or corte >= orden[-1]:
			corte = (x0 + x1) * 0.5 if por_x else (z0 + z1) * 0.5
		var a1 := PackedInt32Array()
		var a2 := PackedInt32Array()
		for t in l:
			if va[t] < corte:
				a1.append(t)
			else:
				a2.append(t)
		if a1.is_empty() or a2.is_empty():
			a1 = l.slice(0, l.size() / 2)
			a2 = l.slice(l.size() / 2)
		cola.append(a1)
		cola.append(a2)
	return sale

## [arrays con la versión de cerca (error < `base`), {error: índices}]
static func _aligera(a: Array, base: float) -> Array:
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	if ix.size() / 3 < 40:
		return [a, {}]
	# el motor mide el error de las normales y del color como si la pieza midiera un metro: en un trozo de sala con cien tarros, cualquier cosa le
	# parecía un error de medio metro y no aligeraba nada. Aquí pesan como si fueran cosas de un palmo; el de la forma va en metros de verdad.
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var caja := AABB(vs[ix[0]], Vector3.ZERO)
	for k in range(0, ix.size(), 3):
		caja = caja.expand(vs[ix[k]])
	var peso := clampf(PALMO / maxf(0.01, caja.get_longest_axis_size()), 0.012, 1.0)
	var c := a.duplicate()
	if a[Mesh.ARRAY_NORMAL] != null:
		c[Mesh.ARRAY_NORMAL] = Transform3D(Basis.from_scale(Vector3.ONE * peso), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	if a[Mesh.ARRAY_COLOR] != null and not (a[Mesh.ARRAY_COLOR] as PackedColorArray).is_empty():
		var co: PackedColorArray = (a[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
		for k in co.size():
			co[k] = co[k] * peso
		c[Mesh.ARRAY_COLOR] = co
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, c)
	im.generate_lods(rad_to_deg(acos(peso * peso * cos(deg_to_rad(25.0)))), 60.0, [])
	var n := im.get_surface_lod_count(0)
	var elegida := -1
	for i in n:
		if im.get_surface_lod_size(0, i) <= base:
			elegida = i
	var lods := {}
	for i in range(elegida + 1, n):
		lods[im.get_surface_lod_size(0, i)] = im.get_surface_lod_indices(0, i)
	if elegida < 0:
		return [a, lods]
	var r := _solo_usados(a, im.get_surface_lod_indices(0, elegida), lods, lods.keys())
	return r

## La malla que hace la sombra: solo los sitios de los vértices, y de cerca ya la versión que se desvía hasta `error`. Se aligera aparte: las costuras de
## la textura y de las normales, que en la buena no se pueden tocar, aquí dan igual (un armario de 8.000 triángulos se queda en 200).
## Tiene que llevar tantas versiones como la buena: el motor usa en la sombra el mismo número de versión que ha elegido para dibujar la cosa.
static func _sombra(h: Array, error: float) -> Array:
	var a: Array = h[0]
	var lods: Dictionary = h[1]
	if a[Mesh.ARRAY_BONES] != null or (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() < 240:
		return []
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_VERTEX] = a[Mesh.ARRAY_VERTEX]
	b[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
	var c := b.duplicate()
	var no := PackedVector3Array()
	no.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	no.fill(Vector3.UP)          # (todas iguales: así solo cuenta la forma)
	c[Mesh.ARRAY_NORMAL] = no
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, c)
	im.generate_lods(180.0, 60.0, [])
	var ks := []                 # [error, índices]
	for i in im.get_surface_lod_count(0):
		ks.append([im.get_surface_lod_size(0, i), im.get_surface_lod_indices(0, i)])
	var cual := func(e: float) -> PackedInt32Array:
		var r: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for x in ks:
			if float(x[0]) <= e and (x[1] as PackedInt32Array).size() >= 12:
				r = x[1]
		return r
	var claves := lods.keys()
	var l := {}
	for k in claves:
		l[k] = cual.call(maxf(error, float(k) * 1.5))
	# (el motor descarta una versión que no tenga MENOS triángulos que la primera, y entonces no cuadrarían: a la primera se le añade uno vacío)
	var ix: PackedInt32Array = (cual.call(error) as PackedInt32Array).duplicate()
	ix.append_array(PackedInt32Array([ix[0], ix[0], ix[0]]))
	return _solo_usados(b, ix, l, claves)

## Deja en la malla solo los vértices que usa `ix` (las versiones más ligeras usan un subconjunto de los mismos).
static func _solo_usados(a: Array, ix: PackedInt32Array, lods: Dictionary, claves: Array) -> Array:
	var nv := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var de := PackedInt32Array()
	de.resize(nv)
	de.fill(-1)
	var orden := PackedInt32Array()
	var nx := PackedInt32Array()
	nx.resize(ix.size())
	for k in ix.size():
		var v := ix[k]
		if de[v] < 0:
			de[v] = orden.size()
			orden.append(v)
		nx[k] = de[v]
	var l2 := {}
	for c in claves:
		var li: PackedInt32Array = lods[c]
		var lo := PackedInt32Array()
		lo.resize(li.size())
		for k in li.size():
			var v := li[k]
			if de[v] < 0:
				de[v] = orden.size()
				orden.append(v)
			lo[k] = de[v]
		l2[c] = lo
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	var n := orden.size()
	for i in Mesh.ARRAY_MAX:
		var x: Variant = a[i]
		if x == null or i == Mesh.ARRAY_INDEX:
			continue
		if x is PackedVector3Array and not (x as PackedVector3Array).is_empty():
			var y := PackedVector3Array()
			y.resize(n)
			for k in n:
				y[k] = x[orden[k]]
			b[i] = y
		elif x is PackedVector2Array and not (x as PackedVector2Array).is_empty():
			var y := PackedVector2Array()
			y.resize(n)
			for k in n:
				y[k] = x[orden[k]]
			b[i] = y
		elif x is PackedColorArray and not (x as PackedColorArray).is_empty():
			var y := PackedColorArray()
			y.resize(n)
			for k in n:
				y[k] = x[orden[k]]
			b[i] = y
		elif x is PackedFloat32Array and not (x as PackedFloat32Array).is_empty():
			var w: int = (x as PackedFloat32Array).size() / nv
			var y := PackedFloat32Array()
			y.resize(n * w)
			for k in n:
				for q in w:
					y[k * w + q] = x[orden[k] * w + q]
			b[i] = y
		elif x is PackedInt32Array and not (x as PackedInt32Array).is_empty():
			var w: int = (x as PackedInt32Array).size() / nv
			var y := PackedInt32Array()
			y.resize(n * w)
			for k in n:
				for q in w:
					y[k * w + q] = x[orden[k] * w + q]
			b[i] = y
		elif x is PackedByteArray and not (x as PackedByteArray).is_empty():
			var w: int = (x as PackedByteArray).size() / nv
			var y := PackedByteArray()
			y.resize(n * w)
			for k in n:
				for q in w:
					y[k * w + q] = x[orden[k] * w + q]
			b[i] = y
	b[Mesh.ARRAY_INDEX] = nx
	return [b, l2]
