extends Node
## El día de Damian y el de la madre: andan por la casa sin nadie a quien perseguir. Comprueba que nunca saltan, ni
## desaparecen, ni se meten en un muro o en una puerta, y apunta cuándo hace cada uno cada cosa.
## DIA_S = segundos (420) · DIA_MADRE=cuarto|arriba|abajo · DIA_CAZA=1: Evan anda por la casa y los dos le ven
var gw: Node3D
var _q := PhysicsShapeQueryParameters3D.new()
var _u := {}

func _ready() -> void:
	seed(int(OS.get_environment("DIA_SEMILLA")) if OS.get_environment("DIA_SEMILLA") != "" else 5)
	gw = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(gw)
	while gw.get("partida") == null or gw._carga != null or gw.partida.menu == null and not gw.partida.jugando:
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
	var caza := OS.get_environment("DIA_CAZA") != ""
	load("res://tests/nat_nodo.gd").pon(gw)
	var pa: GwPartida = gw.partida
	pa.explorar = not caza
	pa._cerrar_menu()
	pa.jugando = true
	gw.player.frozen = not caza
	gw.player.global_position = Vector3(11.0, 8.4, -6.0) if not caza else Vector3(-0.4, 0.9, 5.0)
	for p in gw.puertas.puertas:
		p["libre"] = true
	for x in [gw.paranormal, gw.terror, gw.entidad, gw.bichos, gw.vida]:
		if x:
			x.set_process(false)
			x.set_physics_process(false)
	var dm: GwDamian = gw.damian
	var ma: GwMadre = gw.madre
	if not caza or OS.get_environment("DIA_CAZA") == "madre":
		dm.set_meta("no_ve", true)
	dm.vivir(0)
	var dom: Array = {"arriba": GwMadre.ARRIBA, "abajo": GwMadre.ABAJO}.get(OS.get_environment("DIA_MADRE"), GwMadre.CUARTO_E)
	ma.vivir(dom)
	ma.mansa = not caza
	var ci := CylinderShape3D.new()
	ci.radius = 0.17
	ci.height = 1.0
	_q.shape = ci
	_q.collision_mask = 1
	var fuera: Array[RID] = [gw.player.get_rid(), dm.get_rid()]
	for n in gw.find_children("*", "RigidBody3D", true, false):
		fuera.append((n as CollisionObject3D).get_rid())
	_q.exclude = fuera
	var atr = load("res://tests/atraviesa.gd").new()
	var dur := OS.get_environment("DIA_S").to_float()
	if dur <= 0.0:
		dur = 420.0
	var t := 0.0
	var tm := 0.0
	var sitios := [["0", -0.4, 5.0], ["0", -9.0, 5.2], ["0", 0.8, -3.0], ["0", 7.4, -3.4], ["0", 9.5, 0.4], ["1", 0.6, 5.0], ["1", -6.2, 6.0], ["1", 2.2, 0.5], ["1", 0.6, 5.0], ["1", 2.2, -4.0], ["2", -0.3, -2.0], ["2", -6.0, -2.2], ["-1", 1.0, -5.0], ["-1", 1.0, 5.0]]
	while t < dur:
		await get_tree().physics_frame
		var d := get_physics_process_delta_time()
		t += d
		if caza:
			pa._inv = 1.0
			tm -= d
			if tm <= 0.0 and not pa.preso and not pa.matando:
				tm = 26.0
				var q: Array = sitios.pick_random()
				gw.player.global_position = Vector3(q[1], float(gw.datos["niveles"][q[0]]["y"]) + 0.1, q[2])
				gw.flash.visible = randf() < 0.6
			gw.player.set_look(t * 0.4, 0.0)
		else:
			ma.tick(d, "")
		_mira("DAMIAN", dm, t, d, dm.planta, String(dm.tarea.get("que", "")) if not dm.tarea.is_empty() else GwDamian.S.keys()[dm.estado], not dm._abre.is_empty() or dm.escena)
		atr.mira("Damian", dm.model.esqueleto, fuera, "%s · e%d" % [dm.model.anim.current_animation, dm.estado], dm.model._nodo_arma, 0.55)
		atr.mira("Madre", ma.model.esqueleto, fuera, "%s · %s" % [ma.model.anim.current_animation, GwMadre.C.keys()[ma.caza]])
		var techo: bool = ma.caza in [GwMadre.C.TECHO, GwMadre.C.CAMA]
		_mira("MADRE", ma, t, d, ma._planta, GwMadre.C.keys()[ma.caza] + ("·" + String(ma._ci.get("que", "")) if ma._t_act >= 0.0 else ""), techo)
	for k in _u:
		var u: Dictionary = _u[k]
		print("DIA %s %s · saltos %d · dentro de algo %d fotogramas · invisible %d · parado %d" % [k, "OK" if u["saltos"] + u["bor"] + u["parado"] == 0 and u["muros"] < 30 else "MAL", u["saltos"], u["muros"], u["bor"], u["parado"]])
	atr.dice()
	if caza:
		print("DIA atrapado por Damian %d · cacerías de la madre %d · tocado %d" % [dm.atrapadas, ma.cazas, pa.muertes_ella])
	get_tree().quit()

func _mira(k: String, n: Node3D, t: float, d: float, lv: String, hace: String, quieto_ok: bool) -> void:
	if not _u.has(k):
		_u[k] = {"ant": n.global_position, "que": "", "saltos": 0, "muros": 0, "bor": 0, "parado": 0, "q": 0.0}
	var u: Dictionary = _u[k]
	var p := n.global_position
	var m := p.distance_to(u["ant"])
	if m > 0.13:
		u["saltos"] += 1
		print("DIA %5.1f %s SALTO %.2f m en %s (%s)" % [t, k, m, p.snapped(Vector3.ONE * 0.1), hace])
	u["q"] = u["q"] + d if m < 0.002 and hace in ["PATRULLA", "VAGA", "ESCALERA", "VIENE", "INVESTIGA"] and not quieto_ok else 0.0
	if u["q"] > 9.0:
		u["parado"] += 1
		u["q"] = -20.0
		print("DIA %5.1f %s PARADO en %s (%s)" % [t, k, p.snapped(Vector3.ONE * 0.1), hace])
	u["ant"] = p
	if not n.visible:
		u["bor"] += 1
		if u["bor"] % 60 == 1:
			print("DIA %5.1f %s INVISIBLE (%s)" % [t, k, hace])
	_q.transform = Transform3D(Basis(), p + Vector3(0, 1.05, 0))
	var h := gw.get_world_3d().direct_space_state.intersect_shape(_q, 1)
	if not h.is_empty() and not (k == "MADRE" and quieto_ok):
		u["muros"] += 1
		if u["muros"] % 20 == 1:
			print("DIA %5.1f %s DENTRO de %s en %s (%s)" % [t, k, (h[0]["collider"] as Node).name, p.snapped(Vector3.ONE * 0.01), hace])
	var a := hace + " " + lv
	if a != u["que"]:
		u["que"] = a
		if OS.get_environment("DIA_VER") != "":
			print("DIA %5.1f %s %s en %s" % [t, k, a, p.snapped(Vector3.ONE * 0.1)])
