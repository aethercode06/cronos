extends Node
## El día de Damian: anda por la casa sin nadie a quien perseguir. Comprueba que nunca salta, ni desaparece, ni se mete
## en un muro, y apunta cuándo hace cada cosa. DIA_S = segundos (420).
var gw: Node3D

func _ready() -> void:
	seed(5)
	gw = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(gw)
	while gw.get("partida") == null or gw._carga != null or gw.partida.menu == null and not gw.partida.jugando:
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
	var pa: GwPartida = gw.partida
	pa.explorar = true
	pa._cerrar_menu()
	pa.jugando = true
	gw.player.frozen = true
	gw.player.global_position = Vector3(11.0, 8.4, -6.0)
	for p in gw.puertas.puertas:
		p["libre"] = true
	for x in [gw.paranormal, gw.terror, gw.entidad, gw.bichos, gw.vida]:
		if x:
			x.set_process(false)
			x.set_physics_process(false)
	var dm: GwDamian = gw.damian
	dm.set_meta("no_ve", true)
	dm.vivir(0)
	var t := 0.0
	var ant := dm.global_position
	var que := ""
	var saltos := 0
	var muros := 0
	var bor := 0
	var quieto := 0.0
	var esp := gw.get_world_3d().direct_space_state
	var ci := CylinderShape3D.new()
	ci.radius = 0.17
	ci.height = 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ci
	q.collision_mask = 1
	var fuera: Array[RID] = [gw.player.get_rid(), dm.get_rid()]
	for n in gw.find_children("*", "RigidBody3D", true, false):
		fuera.append((n as CollisionObject3D).get_rid())
	q.exclude = fuera
	var dur := OS.get_environment("DIA_S").to_float()
	if dur <= 0.0:
		dur = 420.0
	while t < dur:
		await get_tree().physics_frame
		var d := get_physics_process_delta_time()
		t += d
		var m := dm.global_position.distance_to(ant)
		if m > 0.12:
			saltos += 1
			print("DIA %5.1f SALTO %.2f m en %s" % [t, m, dm.global_position.snapped(Vector3.ONE * 0.1)])
		quieto = quieto + d if m < 0.002 and dm.tarea.is_empty() else 0.0
		if quieto > 6.0:
			print("DIA %5.1f PARADO en %s hacia %s estado %s" % [t, dm.global_position.snapped(Vector3.ONE * 0.1), dm._cita, GwDamian.S.keys()[dm.estado]])
			quieto = -20.0
		ant = dm.global_position
		if not dm.visible:
			bor += 1
		q.transform = Transform3D(Basis(), dm.global_position + Vector3(0, 1.05, 0))
		var h := esp.intersect_shape(q, 1)
		if not h.is_empty():
			muros += 1
			if muros % 20 == 1:
				print("DIA %5.1f DENTRO de %s en %s (%s)" % [t, (h[0]["collider"] as Node).name, dm.global_position.snapped(Vector3.ONE * 0.01), GwDamian.S.keys()[dm.estado]])
		var a: String = String(dm.tarea.get("que", "")) if not dm.tarea.is_empty() else "anda"
		a += " " + dm.planta
		if a != que:
			que = a
			print("DIA %5.1f %s en %s" % [t, que, dm.global_position.snapped(Vector3.ONE * 0.1)])
	print("DIA %s · saltos %d · dentro de algo %d fotogramas · invisible %d" % ["OK" if saltos + bor == 0 and muros < 30 else "MAL", saltos, muros, bor])
	get_tree().quit()
