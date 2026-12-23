extends "res://tests/evan_fotos.gd"
## Las animaciones de Evan en vídeo, dentro de la casa y con el jugador andando de verdad:
## EV_TOMA=pasos godot … --write-movie x.avi --fixed-fps 30 res://tests/evan_video.tscn · imprime «CORTE a b» = primer y último fotograma útiles.
var guion: Array = []
var _t := 0.0
var _rueda := false
var _dir := Vector2.ZERO
var _mira := Vector2.ZERO

func _prepara_jugador(p: Vector3, hacia: Vector3) -> void:
	var pl: AetherPlayerFP = gw.player
	var d := hacia - p
	_mira = Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
	pl.set_look(_mira.x, _mira.y)
	pl.global_position = Vector3(p.x, p.y - pl.eye_height, p.z)
	pl.velocity = Vector3.ZERO

func _process(delta: float) -> void:
	if ev == null:
		return
	var pl: AetherPlayerFP = gw.player
	if _rueda:
		_t += delta
		# [segundo, avance, correr, rumbo°, cabeceo°]: el rumbo y el cabeceo van suaves hacia lo pedido
		var g: Array = guion[0]
		for q in guion:
			if _t >= float(q[0]):
				g = q
		pl.move_override = Vector2(0, -float(g[1]))
		pl.run_override = bool(g[2])
		var m := Vector2(deg_to_rad(float(g[3])), deg_to_rad(float(g[4])))
		_mira.x = lerp_angle(_mira.x, m.x, 1.0 - exp(-delta * 3.2))
		_mira.y = lerpf(_mira.y, m.y, 1.0 - exp(-delta * 3.0))
		pl.set_look(_mira.x, _mira.y)
	ev.exposicion = gw.env.tonemap_exposure
	ev.tick(delta, pl)
	gw._fps[0] = 0.0      # la calidad automática mide el reloj de los fotogramas y la bajaría sola
	gw._fps[1] = 0
	get_viewport().scaling_3d_scale = 1.0
	gw.evan.mano.raiz.visible = false
	var l := ev.luz_linterna()
	gw.evan.flash_node.global_transform = l

func _foto(_k: String) -> void:
	pass

func _tras() -> void:
	var pl: AetherPlayerFP = gw.player
	pl.frozen = false
	pl.set_physics_process(true)
	pl.set_process(true)
	for c in pl.get_children():
		if c is CollisionShape3D:
			c.disabled = false
	gw.partida.sin_linterna = false
	gw.flash.visible = true
	if OS.get_environment("EV_CAMINO") != "":
		for z in range(12, 58, 2):
			var x0 := 99.0
			var x1 := -99.0
			for i in range(-60, 61):
				if gw.en_camino(Vector3(i * 0.25, 0, z)):
					x0 = minf(x0, i * 0.25)
					x1 = maxf(x1, i * 0.25)
			print("CAMINO z %d: %.1f a %.1f" % [z, x0, x1])
	match OS.get_environment("EV_TOMA"):
		"casa":
			await _toma(Vector3(-0.5, 2.45, 8.7), Vector3(-0.8, 2.25, 0.0), [[0.0, 0, false, 2, -5], [2.6, 0, false, 24, 3], [4.2, 0, false, -14, -8], [5.6, 0.9, false, 1, -5], [8.4, 0, false, -10, -3]], 11.0)
		"camino":
			await _toma(Vector3(-1.9, 1.65, 52.0), Vector3(-0.6, 1.6, 42.0), [[0.0, 0, false, -7, -3], [0.7, 0.9, false, -7, -4], [2.2, 1.0, true, -3, -3], [7.0, 0, false, -10, -4], [8.4, 0, false, 14, 3]], 10.0)
	print("EVAN VIDEO OK")
	get_tree().quit()

func _toma(p: Vector3, hacia: Vector3, g: Array, dura: float) -> void:
	RenderingServer.render_loop_enabled = false
	guion = g
	_prepara_jugador(p, hacia)
	for i in 80:
		gw.partida.sin_linterna = false
		gw.flash.visible = true
		await get_tree().process_frame
	print("EVAN sitio ", gw.lbl_sala.text, " ", gw.player.global_position)
	# EV_PARTE="2/9" EV_VIDEO=carpeta: dibuja y guarda solo su trozo (en GitHub cada máquina hace uno)
	var n := int(round(dura * 30.0))
	var parte := OS.get_environment("EV_PARTE")
	var de := 0
	var hasta := n
	if parte != "":
		var i := int(parte.get_slice("/", 0))
		var k := int(parte.get_slice("/", 1))
		de = n * i / k
		hasta = n * (i + 1) / k
	var dir := OS.get_environment("EV_VIDEO")
	var paso := maxi(1, int(OS.get_environment("EV_PASO")))
	seed(7)
	var a := Engine.get_process_frames()
	_t = 0.0
	_rueda = true
	var t0 := Time.get_unix_time_from_system()
	for f in n:
		var toca := dir != "" and f >= de and f < hasta and f % paso == 0
		RenderingServer.render_loop_enabled = toca or (dir != "" and f >= de - 3 and f < hasta and paso == 1)
		await get_tree().process_frame
		if toca:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/f%05d.jpg" % [dir, f], 0.94)
		if f % 15 == 0:
			print("EVAN f %d · %s · %.0f s reales · v %.1f · %s" % [f, ev.postura, Time.get_unix_time_from_system() - t0, Vector2(gw.player.velocity.x, gw.player.velocity.z).length(), gw.player.global_position])
	_rueda = false
	RenderingServer.render_loop_enabled = false
	print("CORTE %d %d" % [a, Engine.get_process_frames()])
