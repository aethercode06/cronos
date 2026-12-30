extends "res://tests/gw_relato.gd"
## Lo que cuesta un fotograma entero al procesador (sin dibujar) y cuánto baja al parar cada cosa: los guiones, las animaciones, la física, el sonido.
## Sin pantalla y con --fixed-fps 60 (corre todo lo deprisa que puede). FO_SITIOS=cocina,segunda FO_MIN=40 (µs)
const DONDE := {"cocina": [14, Vector3(8.0, 0.85, -7.0)], "segunda": [19, Vector3(0, 4.45, 2)], "sotano": [24, Vector3(1.0, -2.55, 2.0)], "bosque": [10, Vector3(24, 0.1, -30)], "vestibulo": [14, Vector3(0.0, 0.85, 3.2)]}
var _base := 0.0

func _f(n := 50, tandas := 5) -> float:
	for i in 6: await get_tree().process_frame
	var m := 1e9
	for k in tandas:
		var t0 := Time.get_ticks_usec()
		for i in n: await get_tree().process_frame
		m = minf(m, (Time.get_ticks_usec() - t0) / float(n))
	return m

func _sin(n: String, pon: Callable, quita: Callable, l: Array) -> void:
	pon.call()
	var t := await _f()
	quita.call()
	var b := await _f()
	l.append([(_base + b) * 0.5 - t, n])
	_base = b

func _parte1() -> void:
	await _prepara()
	var minimo := float(OS.get_environment("FO_MIN")) if OS.get_environment("FO_MIN") != "" else 40.0
	for s in (OS.get_environment("FO_SITIOS") if OS.get_environment("FO_SITIOS") != "" else "cocina,bosque").split(",", false):
		var q: Array = DONDE[s]
		carga(q[0], {"nora": true, "hoja": true, "abel": true})
		pa.recuerda = q[0] >= 22
		re.recolocar()
		pl.global_position = q[1]
		for i in 200: await get_tree().process_frame
		_base = await _f()
		var l := []
		var e0 := _base
		var para := func(o: Node):
			var pm := o.process_mode
			return [func(): if is_instance_valid(o): o.process_mode = Node.PROCESS_MODE_DISABLED, func(): if is_instance_valid(o): o.process_mode = pm]
		for h in gw.get_children():
			if not is_instance_valid(h) or h.get_child_count() == 0 and not (h.is_processing() or h.is_physics_processing()): continue
			var p: Array = para.call(h)
			await _sin("nodo " + String(h.name), p[0], p[1], l)
		for h in pa.get_children() + re.get_children():
			if not is_instance_valid(h) or h.get_child_count() == 0 and not (h.is_processing() or h.is_physics_processing()): continue
			var p: Array = para.call(h)
			await _sin("  partida/" + String(h.name), p[0], p[1], l)
		for x in [["Damian", gw.damian], ["ella", gw.madre], ["manos", pl]]:
			var o: Node = x[1]
			var ap: Array = o.find_children("*", "AnimationPlayer", true, false).filter(func(a): return a.active)
			var mo: Array = o.find_children("*", "SkeletonModifier3D", true, false).filter(func(a): return a.active)
			await _sin("%s: animaciones (%d)" % [x[0], ap.size()], func(): for a in ap: a.active = false, func(): for a in ap: a.active = true, l)
			await _sin("%s: modificadores (%d)" % [x[0], mo.size()], func(): for a in mo: a.active = false, func(): for a in mo: a.active = true, l)
			for a in mo:
				await _sin("     %s %s" % [a.get_class(), a.name], func(): a.active = false, func(): a.active = true, l)
		var otros: Array = gw.find_children("*", "AnimationPlayer", true, false).filter(func(a): return a.active and a.is_playing() and not gw.damian.is_ancestor_of(a) and not gw.madre.is_ancestor_of(a) and not pl.is_ancestor_of(a))
		await _sin("las otras animaciones (%d)" % otros.size(), func(): for a in otros: a.active = false, func(): for a in otros: a.active = true, l)
		await _sin("física del motor", func(): PhysicsServer3D.set_active(false), func(): PhysicsServer3D.set_active(true), l)
		var rb: Array = gw.find_children("*", "RigidBody3D", true, false)
		var de: int = rb.filter(func(r): return not r.sleeping and not r.freeze).size()
		var so: Array = gw.find_children("*", "AudioStreamPlayer3D", true, false) + gw.find_children("*", "AudioStreamPlayer", true, false)
		var su: Array = so.filter(func(a): return a.playing)
		await _sin("sonidos parados (%d de %d)" % [su.size(), so.size()], func(): for a in su: a.stream_paused = true, func(): for a in su: a.stream_paused = false, l)
		var pr: int = 0
		for n in gw.find_children("*", "", true, false):
			if n.is_processing() or n.is_physics_processing() or n.is_processing_internal() or n.is_physics_processing_internal(): pr += 1
		await _sin("TODO el juego", func(): gw.process_mode = Node.PROCESS_MODE_DISABLED, func(): gw.process_mode = Node.PROCESS_MODE_INHERIT, l)
		l.sort_custom(func(a, b): return a[0] > b[0])
		printerr("FO %s: fotograma entero %.0f → %.0f µs · nodos que procesan %d · cuerpos sueltos %d (%d despiertos)" % [s, e0, _base, pr, rb.size(), de])
		for x in l:
			if x[0] >= minimo: printerr("FO   %6.0f µs  %s" % x)
	get_tree().quit()
