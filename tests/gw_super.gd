extends "res://tests/gw_relato.gd"
## ¿Qué hace que el motor prepare sombreados con la partida ya en marcha? Pasea por las salas y, en cuanto sube la cuenta, dice qué nodos acaban de salir y
## qué parejas [sombreado, malla] son nuevas. Solo con Vulkan (en local, con poco: GW_SIN=bosque,veg,hiedra,lleno,detalle; en el banco, «vk gw_super»).
## SU_MANO=1 (la linterna y lo que coge: → «SU MANO OK») · SU_VUELTAS=n · SU_QUIETO=segundos (en vez del paseo, un rato en cada sitio: lo que pasa solo)
var _cu := [0, 0, 0, 0, 0]
var _nuevos := []          # [fotograma, nodo, de quién]
var _yas := {}
var _mira_ya := false

func _cuenta() -> Array:
	return GwCalienta._clases()

func _de(n: Node) -> String:
	var p := n.get_parent()
	while p and p.get_script() == null:
		p = p.get_parent()
	return "%s/%s" % [String((p.get_script() as Script).resource_path).get_file() if p else "?", n.name]

## Los nodos que ya estaban y a los que les cambian la malla o el material (cada tres fotogramas, todo lo que hay).
var _hu := {}
var _cambios := []
func _huella(g: GeometryInstance3D) -> int:
	var l := [g.material_override, g.material_overlay]
	if g is MeshInstance3D:
		var m := (g as MeshInstance3D).mesh
		l.append(m)
		for i in (g as MeshInstance3D).get_surface_override_material_count():
			l.append((g as MeshInstance3D).get_surface_override_material(i))
		if m is ArrayMesh:
			for i in m.get_surface_count():
				l.append(m.surface_get_material(i))
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
		l.append_array([(g as MultiMeshInstance3D).multimesh, (g as MultiMeshInstance3D).multimesh.mesh])
	elif g is CPUParticles3D:
		l.append((g as CPUParticles3D).mesh)
	elif g is GPUParticles3D:
		l.append((g as GPUParticles3D).draw_pass_1)
	return l.map(func(x): return x.get_instance_id() if x else 0).hash()
func _mira_cambios() -> void:
	for g in gw.find_children("*", "GeometryInstance3D", true, false):
		var h := _huella(g)
		var id: int = g.get_instance_id()
		if _hu.has(id) and _hu[id] != h:
			_cambios.append([Engine.get_process_frames(), "%s %s" % [g.get_class(), _de(g)]])
		_hu[id] = h

func _process(delta: float) -> void:
	super(delta)
	if not _mira_ya:
		return
	if Engine.get_process_frames() % 3 == 0:
		_mira_cambios()
		_cambios = _cambios.filter(func(q): return Engine.get_process_frames() - int(q[0]) <= 30)
	var c := _cuenta()
	var f := Engine.get_process_frames()
	if c[2] != _cu[2] or c[3] != _cu[3] or c[1] != _cu[1] or OS.get_environment("SU_PRUEBA") != "" and f % 200 == 0:      # (SU_PRUEBA: sin gráfica, para ver que esto no falla)
		var l := GwCalienta._parejas(gw, _yas)
		print("SU %.1f s · %s → %s · Evan en %s · Damian en %s (%s)" % [pa.tiempo, _cu, c, pl.global_position.snapped(Vector3.ONE * 0.1), gw.damian.global_position.snapped(Vector3.ONE * 0.1), gw.damian.anim if "anim" in gw.damian else gw.damian.estado])
		for x in _nuevos.filter(func(q): return f - int(q[0]) <= 16):
			print("SU     sale hace %d: %s" % [f - int(x[0]), x[1]])
		for x in _cambios.filter(func(q): return f - int(q[0]) <= 16):
			print("SU     cambia hace %d: %s" % [f - int(x[0]), x[1]])
		var na := gw.get_children().filter(func(q): return q.get_script() != null and String((q.get_script() as Script).resource_path).ends_with("nace_nodo.gd"))
		if not na.is_empty():
			for x in na[0]._ult.filter(func(q): return f - int(q[0]) <= 16):
				print("SU     nace hace %d: %s" % [f - int(x[0]), x[1]])
		for x in l:
			var ma: Material = (x[0] as GeometryInstance3D).material_override
			if ma == null and x[0] is MeshInstance3D and (x[1] as Mesh).get_surface_count() > 0:
				ma = (x[0] as MeshInstance3D).get_active_material(0)
			print("SU     pareja: %s · %s · formato %s · %s" % [_de(x[0]), x[2], (x[1] as ArrayMesh).surface_get_format(0) if x[1] is ArrayMesh and (x[1] as ArrayMesh).get_surface_count() > 0 else (x[1] as Mesh).get_class(), ((ma as ShaderMaterial).shader.code.left(60).replace("\n", " ") if ma is ShaderMaterial else GwCalienta._firma(ma)) if ma else "-"])
	_cu = c
	_nuevos = _nuevos.filter(func(q): return f - int(q[0]) <= 30)

func _parte1() -> void:
	await _prepara()
	gw.cal.midiendo = true
	RenderingServer.render_loop_enabled = true
	get_tree().node_added.connect(func(x: Node):
		if x is VisualInstance3D: _nuevos.append([Engine.get_process_frames(), "%s %s" % [x.get_class(), _de(x) if x.get_parent() else x.name]]))
	for i in 60:
		await get_tree().process_frame
	GwCalienta._parejas(gw, _yas)
	_cu = _cuenta()
	print("SU empieza · ", _cu)
	_mira_ya = true
	if OS.get_environment("SU_MANO") != "":      # guardar y sacar la linterna, y cada cosa que coge: nada de eso puede preparar nada
		RenderingServer.render_loop_enabled = false
		var n := [0]
		var pasa := func(q: int):
			for i in q:
				await get_tree().process_frame
				n[0] += 1
				if n[0] % 10 == 0:
					RenderingServer.force_draw(false)
		await pasa.call(60)
		var a0 := _cuenta()
		for k in 3:
			gw.flash.visible = false
			await pasa.call(100)
			gw.flash.visible = true
			await pasa.call(100)
			print("SU linterna %d · %s" % [k, _cuenta()])
		var ev: GwEvanBrazos = gw.evan.mano.ev
		for k: String in ev.datos.piezas:
			ev._lleva("Right", k)
			ev._cosa["Right"].visible = true
			await pasa.call(20)
			print("SU en la mano, %s · %s" % [k, _cuenta()])
		var b0 := _cuenta()
		print("SU MANO %s · %s" % ["OK" if b0[1] == a0[1] and b0[2] == a0[2] and b0[3] == a0[3] else "MAL", range(5).map(func(i): return b0[i] - a0[i])])
		get_tree().quit()
		return
	if OS.get_environment("SU_QUIETO") != "":      # segundos de juego en cada sitio, dibujando uno de cada doce fotogramas
		RenderingServer.render_loop_enabled = false
		var n := 0
		for s in GwCalienta._sitios(gw, {"0": 4, "1": 1}):
			for i in int(float(OS.get_environment("SU_QUIETO")) * 60.0):
				if i % 240 == 0:
					pl.global_position = s[1]
					pl.velocity = Vector3.ZERO
					pl.set_look(i / 240.0 * PI * 0.5, -0.1)
				await get_tree().process_frame
				n += 1
				if n % 12 == 0:
					RenderingServer.force_draw(false)
			print("SU quieto %s · %s" % [s[0], _cuenta()])
		print("SU LISTO")
		get_tree().quit()
		return
	var v := int(OS.get_environment("SU_VUELTAS")) if OS.get_environment("SU_VUELTAS") != "" else 1
	for vuelta in v:
		for s in GwCalienta._sitios(gw, {"0": 10, "1": 6, "2": 3, "-1": 5}):
			for k in 4:
				gw.flash.visible = k != 3
				for i in 10:
					pl.global_position = s[1]
					pl.velocity = Vector3.ZERO
					pl.set_look(k * PI * 0.5 + 0.02 * i, -0.1)
					await get_tree().process_frame
			print("SU vuelta %d %s · %s" % [vuelta, s[0], _cuenta()])
	print("SU LISTO")
	get_tree().quit()
