extends Node
## Se cuelga del juego en cualquier prueba (NACE=1) y dice qué sombreados se tiran y se vuelven a hacer jugando. Los materiales corrientes iguales
## comparten el suyo, pero cuando se va el último (o cambia de clase: encender un brillo, volverse transparente) el motor lo tira, y el siguiente lo
## prepara otra vez entero: es un tirón. NACE_CADA=segundos entre una mirada y otra a todo lo que hay (0,5).
var gw: Node
var _usan := {}         # clase → cuántos materiales vivos
var _de := {}           # material → [WeakRef, clase]
var _n := {}            # clase → [veces, dónde]
var _t := 0.0
var _t2 := 0.0
var _cada := 0.5
var _jugando := false
var _ult: Array = []    # lo último que ha nacido (lo lee gw_super.gd)

static func pon(de: Node) -> Node:
	if OS.get_environment("NACE") == "":
		return null
	var n = load("res://tests/nace_nodo.gd").new()
	n.gw = de
	de.add_child(n)
	return n

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_environment("NACE_CADA") != "":
		_cada = float(OS.get_environment("NACE_CADA"))
	_todo()
	print("NACE al empezar: %d clases, %d materiales" % [_usan.size(), _de.size()])
	_jugando = true
	get_tree().node_added.connect(func(x: Node):
		if x is GeometryInstance3D:
			_mira.call_deferred(x))

func _process(delta: float) -> void:
	_t += delta
	_t2 += delta
	if _t2 >= 0.05:
		_t2 = 0.0
		_revisa()
	if _t >= _cada:
		_t = 0.0
		_todo()

func _todo() -> void:
	for g in gw.find_children("*", "GeometryInstance3D", true, false):
		_mira(g)

func _clase(ma: Material) -> String:
	if ma is ShaderMaterial:
		var s := (ma as ShaderMaterial).shader
		return "propio %d · %d" % [s.code.hash(), s.get_instance_id()] if s else "nada"
	return GwCalienta._firma(ma) + ("|%d|%d" % [(ma as BaseMaterial3D).emission_operator, int((ma as BaseMaterial3D).no_depth_test)] if ma is BaseMaterial3D else "")

## Los que se han ido y los que han cambiado de clase.
func _revisa() -> void:
	for id in _de.keys():
		var x: Array = _de[id]
		var ma: Material = (x[0] as WeakRef).get_ref()
		if ma == null:
			_usan[x[1]] -= 1
			_de.erase(id)
			continue
		var c := _clase(ma)
		if c != x[1]:
			_usan[x[1]] -= 1
			x[1] = c
			_entra(c, "CAMBIA de clase %s %s" % [ma.resource_name, ma.resource_path.get_file()])

func _entra(c: String, de: String) -> void:
	if int(_usan.get(c, 0)) <= 0 and _jugando:
		var k := c.get_slice(" · ", 0)
		if not _n.has(k):
			_n[k] = [0, de]
		_n[k][0] += 1
		_ult.append([Engine.get_process_frames(), k.left(90) + " · " + de])
		if _ult.size() > 40:
			_ult.pop_front()
		if int(_n[k][0]) <= 3:
			print("NACE %s · %s" % [k.left(100), de])
	_usan[c] = int(_usan.get(c, 0)) + 1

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

func _mira(g: Variant) -> void:
	if not is_instance_valid(g):
		return
	for ma: Material in _mats(g):
		var id := ma.get_instance_id()
		if _de.has(id):
			continue
		var c := _clase(ma)
		_de[id] = [weakref(ma), c]
		var de := ""
		if int(_usan.get(c, 0)) <= 0 and _jugando:
			var p: Node = (g as Node).get_parent()
			while p and p.get_script() == null:
				p = p.get_parent()
			de = "%s/%s · %s" % [String((p.get_script() as Script).resource_path).get_file() if p else "?", (g as Node).name.left(24), (g as Node).get_class()]
			if ma is ShaderMaterial and (ma as ShaderMaterial).shader:
				de += " · " + (ma as ShaderMaterial).shader.code.substr(0, 90).replace("\n", " ")
		_entra(c, de)

func _notification(que: int) -> void:
	if que == NOTIFICATION_EXIT_TREE:
		var ks := _n.keys()
		ks.sort_custom(func(a, b): return _n[a][0] > _n[b][0])
		var t := 0
		for k in ks:
			t += int(_n[k][0])
		print("NACE en total %d, de %d clases" % [t, ks.size()])
		for k in ks:
			print("NACE %4d × %s · %s" % [_n[k][0], String(k).left(100), _n[k][1]])
