extends Node
## Se cuelga del juego en cualquier prueba (NACE=1) y dice qué sombreados se tiran y se vuelven a hacer jugando. Los materiales corrientes iguales
## comparten el suyo, pero cuando se va el último el motor lo tira: el polvo de la puerta siguiente lo prepara otra vez entero, y es un tirón.
var gw: Node
var _vivos := {}        # clase → [WeakRef, …]
var _n := {}            # clase → [veces, dónde]
var _t0 := 0.0

static func pon(de: Node) -> void:
	if OS.get_environment("NACE") == "":
		return
	var n = load("res://tests/nace_nodo.gd").new()
	n.gw = de
	de.add_child(n)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for g in gw.find_children("*", "GeometryInstance3D", true, false):
		_mira(g, false)
	print("NACE al empezar: %d clases" % _vivos.size())
	get_tree().node_added.connect(func(x: Node):
		if x is GeometryInstance3D:
			_mira.call_deferred(x, true))

func _mats(g: GeometryInstance3D) -> Array:
	var l := [g.material_override, g.material_overlay]
	var m: Mesh = null
	if g is MeshInstance3D:
		m = (g as MeshInstance3D).mesh
		for i in (g as MeshInstance3D).get_surface_override_material_count():
			l.append((g as MeshInstance3D).get_surface_override_material(i))
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
		m = (g as MultiMeshInstance3D).multimesh.mesh
	elif g is CPUParticles3D:
		m = (g as CPUParticles3D).mesh
	elif g is GPUParticles3D:
		m = (g as GPUParticles3D).draw_pass_1
	if m:
		for i in m.get_surface_count():
			l.append(m.surface_get_material(i))
	return l.filter(func(x): return x != null)

func _mira(g: Variant, jugando: bool) -> void:
	if not is_instance_valid(g):
		return
	for ma: Material in _mats(g):
		var q: Object = (ma as ShaderMaterial).shader if ma is ShaderMaterial else ma
		if q == null:
			continue
		var k := "propio %d" % (q as Shader).code.hash() if q is Shader else GwCalienta._firma(ma)
		var kv := "%d" % q.get_instance_id() if q is Shader else k      # (cada Shader es suyo, aunque el código sea el mismo)
		var l: Array = (_vivos.get(kv, []) as Array).filter(func(w): return (w as WeakRef).get_ref() != null)
		if l.is_empty() and jugando:
			var p: Node = (g as Node).get_parent()
			while p and p.get_script() == null:
				p = p.get_parent()
			var de := "%s/%s · %s" % [String((p.get_script() as Script).resource_path).get_file() if p else "?", (g as Node).name.left(24), (g as Node).get_class()]
			if q is Shader:
				de += " · " + (q as Shader).code.substr(0, 90).replace("\n", " ")
			if not _n.has(k):
				_n[k] = [0, de]
			_n[k][0] += 1
			if int(_n[k][0]) <= 2:
				print("NACE %s · %s" % [k.left(80), de])
		if not l.any(func(w): return (w as WeakRef).get_ref() == q):
			l.append(weakref(q))
		_vivos[kv] = l

func _notification(que: int) -> void:
	if que == NOTIFICATION_EXIT_TREE:
		var ks := _n.keys()
		ks.sort_custom(func(a, b): return _n[a][0] > _n[b][0])
		var t := 0
		for k in ks:
			t += int(_n[k][0])
		print("NACE en total %d, de %d clases" % [t, ks.size()])
		for k in ks:
			print("NACE %4d × %s · %s" % [_n[k][0], String(k).left(80), _n[k][1]])
