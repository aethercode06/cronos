extends "res://tests/gw_relato.gd"
## ¿Qué hace que el motor prepare sombreados con la partida ya en marcha? Pasea por las salas y, en cuanto sube la cuenta, dice qué nodos acaban de salir y
## qué parejas [sombreado, malla] son nuevas. Solo con Vulkan (en local, con poco: GW_SIN=bosque,veg,hiedra,lleno,detalle; en el banco, «vk gw_super»).
## SU_VUELTAS=n · SU_QUIETO=segundos (en vez del paseo, un rato en cada sitio: lo que pasa solo)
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

func _process(delta: float) -> void:
	super(delta)
	if not _mira_ya:
		return
	var c := _cuenta()
	var f := Engine.get_process_frames()
	if c[2] != _cu[2] or c[3] != _cu[3] or c[1] != _cu[1]:
		var l := GwCalienta._parejas(gw, _yas)
		print("SU %.1f s · %s → %s · %s" % [pa.tiempo, _cu, c, gw._sala])
		for x in _nuevos.filter(func(q): return f - int(q[0]) <= 16):
			print("SU     sale hace %d: %s" % [f - int(x[0]), x[1]])
		for x in l:
			var ma: Material = (x[0] as GeometryInstance3D).material_override
			if ma == null and x[0] is MeshInstance3D and (x[1] as Mesh).get_surface_count() > 0:
				ma = (x[0] as MeshInstance3D).get_active_material(0)
			print("SU     pareja: %s · %s · %s" % [_de(x[0]), x[2], ((ma as ShaderMaterial).shader.code.left(60).replace("\n", " ") if ma is ShaderMaterial else GwCalienta._firma(ma)) if ma else "-"])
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
