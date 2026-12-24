extends Node
## Damian recorre cada escalera y el túnel en los dos sentidos: cuánto se separa de su línea y qué atraviesa (ATR).
func _ready() -> void:
	var g: Node = load("res://greywood/greywood.tscn").instantiate()
	add_child(g)
	while g.get("_carga") != null and is_instance_valid(g.get("_carga")):
		await get_tree().process_frame
	for i in 60:
		await get_tree().process_frame
	var dm: GwDamian = g.damian
	var atr = load("res://tests/atraviesa.gd").new()
	g.player.global_position = Vector3(-60, 0.1, 40)
	dm.visible = true
	dm.set_physics_process(false)
	dm.set_process(false)
	for k in GwDamian.ESCALERAS.size():
		for dir in [1.0, -1.0]:
			for caza in [false, true]:
				var l := float(dm.tramo(k)["l"])
				var e: Dictionary = GwDamian.ESCALERAS[k]
				dm.planta = e["a"] if dir > 0.0 else e["b"]
				dm.global_position = dm.punto(k, 0.0 if dir > 0.0 else l)
				dm._esc = {"k": k, "s": 0.0 if dir > 0.0 else l, "dir": dir, "tras": GwDamian.S.PERSIGUE if caza else GwDamian.S.PATRULLA}
				dm.estado = GwDamian.S.ESCALERA
				var peor := 0.0
				var n := 0
				while not dm._esc.is_empty() and n < 4000:
					await get_tree().physics_frame
					n += 1
					dm._escalera_tick(1.0 / 60.0, Vector3(-60, 0, 40), false)
					if dm._esc.is_empty():
						break
					var q: Vector3 = dm.punto(k, float(dm._esc["s"]))
					peor = maxf(peor, Vector2(q.x - dm.global_position.x, q.z - dm.global_position.z).length())
					if n % 6 == 0:
						dm.model.choque.lejos = false
						atr.mira("Damian", dm.model.esqueleto, [dm.get_rid(), g.player.get_rid()] as Array[RID], "%s · esc%d" % [dm.model.anim.current_animation, k], dm.model._nodo_arma, 0.55)
				print("ESC %d %s %s · %d fotogramas · se separa %.2f · acaba en %s" % [k, "sube" if dir > 0.0 else "baja", "caza" if caza else "", n, peor, dm.global_position])
	atr.dice()
	get_tree().quit()
