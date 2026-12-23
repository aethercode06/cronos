class_name GwPruebaMadre
extends Node
## Prueba de la madre dentro de la casa de verdad: cada momento especial, las escaleras, los escondites, las dos maneras de
## atraparte y cómo se va; mira que el cuerpo no quede metido en paredes ni muebles y que cada cosa acabe donde debe.
## GW_TEST=1 GW_TEST_SOLO=madre [GW_MADRE_SOLO=cama,techo] godot --headless --path engine --fixed-fps 60 res://greywood/greywood.tscn
## Con pantalla y GW_MADRE_FOTOS=<carpeta> saca una foto en cada momento (solo entonces dibuja).
var j: Node
var m: GwMadre
var p: GwPartida
var pl: AetherPlayerFP
var mal := []
var carpeta := ""
var peor := 0.0
var vistos := {}
var peor_txt := ""

func exige(b: bool, q: String) -> void:
	print("GW madre: %s %s" % ["bien ·" if b else "MAL ···", q])
	if not b:
		mal.append(q)

func pon(q: Vector3, hacia := Vector3.INF) -> void:
	pl.global_position = q
	pl.velocity = Vector3.ZERO
	pl.pies_quietos = true
	if hacia != Vector3.INF:
		mira(hacia)

func mira(q: Vector3) -> void:
	var v := q - pl.camera.global_position
	pl.set_look(atan2(-v.x, -v.z), clampf(asin(v.normalized().y), -1.2, 1.2))

func espera(s: float, mirar := false) -> void:
	var t := 0.0
	while t < s:
		await get_tree().physics_frame
		t += 1.0 / 60.0
		if mirar and m.visible:
			mira(m.model.global_position + Vector3(0, 1.2 if m.caza != GwMadre.C.TECHO else -0.2, 0))
		_mide()

## Espera a que pase algo (como mucho s segundos). Devuelve lo que ha tardado o -1.
func hasta(c: Callable, s: float, mirar := true) -> float:
	var t := 0.0
	while t < s:
		if c.call():
			return t
		await espera(1.0 / 60.0, mirar)
		t += 1.0 / 60.0
	return -1.0

## Cuánto entra el tronco en algo sólido (los tres huesos del cuerpo contra los choques).
func _mide() -> void:
	if not m.visible or m.caza in [GwMadre.C.CAMA] or m.mata.en_marcha:
		return
	var sk := m.model.esqueleto
	var sp := m.get_world_3d().direct_space_state
	for h in ["mixamorig:Hips", "mixamorig:Spine2", "mixamorig:Head"]:
		var q := (sk.global_transform * sk.get_bone_global_pose(m.model._hueso(h))).origin
		var pq := PhysicsPointQueryParameters3D.new()
		pq.position = q
		pq.collision_mask = 1
		pq.exclude = [pl.get_rid()]
		var r := sp.intersect_point(pq, 1)
		if not r.is_empty():
			peor += 1.0 / 60.0
			var x := "%s %s %s en %s" % [GwMadre.C.keys()[m.caza], m.anim.current_animation, h, q.snapped(Vector3.ONE * 0.1)]
			if not vistos.has(x.get_slice(" en ", 0)):
				vistos[x.get_slice(" en ", 0)] = true
				print("GW madre: metida · %s" % x)
			peor_txt = x

func foto(n: String) -> void:
	if carpeta == "":
		return
	RenderingServer.render_loop_enabled = true
	for i in 2:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [carpeta, n], 0.92)
	RenderingServer.render_loop_enabled = false
	print("GW foto %s" % n)

func limpia() -> void:
	if j.historia.panel.visible or p.poseido.activo or not p.activa() or p.preso:
		print("GW madre: parada por panel %s · cuerpo %s · activa %s (fin %s, foto %s, matando %s) · preso %s" % [j.historia.panel.visible, p.poseido.activo, p.activa(), p.fin, p.foto.escena, p.matando, p.preso])
		j.historia.cerrar_nota()
		p.poseido.acabar()
	await hasta(func(): return not p.matando and not pl.frozen, 9.0, false)
	m.suelta = true
	m.forzado = ""
	m._poner(GwMadre.C.FUERA)
	m.t_proxima = 9999.0
	p.matando = false
	p.salud = 100.0
	j.damian.set_meta("foto", true)
	j.damian.visible = false
	j.damian.global_position = Vector3(0, -200, 0)
	p._negro.color.a = 0.0
	if j.elec.corriente:
		j.elec.pulsar_general()
	await espera(0.3)

func caza_ya(cual: String) -> void:
	m.forzado = cual
	m.t_caza = 0.0
	m._poner(GwMadre.C.AVISO)
	m.t_caza = 4.4

func correr(juego: Node) -> bool:
	j = juego
	m = j.madre
	p = j.partida
	pl = j.player
	carpeta = OS.get_environment("GW_MADRE_FOTOS")
	if carpeta != "":
		DirAccess.make_dir_recursive_absolute(carpeta)
		RenderingServer.render_loop_enabled = false
	var solo := OS.get_environment("GW_MADRE_SOLO")
	var va := func(n: String) -> bool: return solo == "" or n in solo.split(",")
	j.prueba_viva = true
	j.damian.descansar(9999.0)
	p.cap = 6
	p.recuerda = true
	j.flash.visible = true
	var C := GwMadre.C
	await limpia()
	if va.call("camas"):
		for par in j.interior.piezas_nodos:
			if not String(par[1].get("m", "")).ends_with("old_bed_frame"):
				continue
			var n: Node3D = par[0]
			var c := n.global_position
			var x := n.global_basis.x.normalized()
			var z := n.global_basis.z.normalized()
			for s in [1.0, -1.0]:
				var d: Vector3 = x * s
				var o: Vector3 = Vector3(c.x, c.y, c.z) + d * (0.45 * n.global_basis.x.length() + 0.14)
				var txt := ""
				for y in [0.25, 0.9]:
					for l in [-0.8, -0.3, 0.0, 0.3, 0.8]:
						var a: Vector3 = o + z * l + Vector3(0, y, 0)
						var r := n.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + d * 3.0, 1))
						txt += " %.1f" % (3.0 if r.is_empty() else a.distance_to(r["position"]))
					txt += " |"
				print("GW madre: cama %s %s lado %s ancho %.2f:%s" % [par[1]["sala"], c.snapped(Vector3.ONE * 0.1), d.snapped(Vector3.ONE * 0.1), 0.9 * n.global_basis.x.length(), txt])
	if va.call("cama"):
		pon(Vector3(8.9, 4.45, 3.4), Vector3(11.7, 4.9, 3.1))
		await espera(0.4)
		caza_ya("cama")
		var t := await hasta(func(): return m.caza == C.CAMA, 6.0, false)
		exige(t >= 0.0, "sale de debajo de la cama (%s)" % m.global_position.snapped(Vector3.ONE * 0.1))
		if t < 0.0:
			var o := pl.camera.global_position
			var r := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, Vector3(11.72, 5.4, 3.09), 1))
			print("GW madre: %s · %s · jugador %s en %s · tapa %s · forzado %s" % [C.keys()[m.caza], m.t_caza, pl.global_position, j._donde(pl.global_position), r.get("position"), m.forzado])
		if t >= 0.0:
			var ini := m.global_position
			mira(ini + Vector3(0, 0.3, 0))
			await espera(2.2)
			await foto("cama_1")
			await espera(2.6)
			await foto("cama_2")
			t = await hasta(func(): return m.caza != C.CAMA, 8.0)
			exige(m.caza == C.VIENE and m.global_position.distance_to(ini) > 0.6, "se levanta y viene (%.1f s)" % t)
			t = await hasta(func(): return p.muertes_ella > 0, 6.0)
			exige(t >= 0.0, "y si no haces nada te toca (%.1f s)" % t)
			p.muertes_ella = 0
		await espera(0.5)
		await limpia()
	if va.call("espalda"):
		pon(Vector3(-0.5, 0.85, 6.0), Vector3(-0.5, 1.9, -4.0))
		await espera(0.4)
		caza_ya("espalda")
		var t := await hasta(func(): return m.caza == C.ESPALDA, 6.0, false)
		exige(t >= 0.0, "está de espaldas (a %.1f m)" % m.global_position.distance_to(pl.global_position))
		if t >= 0.0:
			mira(m.global_position + Vector3(0, 1.3, 0))
			await espera(0.4)
			await foto("espalda_1")
			var v := pl.global_position - m.global_position
			pon(m.global_position + v.normalized() * 3.4)
			await espera(1.2, true)
			await foto("espalda_2")
			t = await hasta(func(): return m.caza != C.ESPALDA, 6.0)
			var cara := m.global_basis.z.dot((pl.global_position - m.global_position).normalized())
			exige(m.caza == C.VIENE and cara > 0.9, "se da la vuelta y te mira (%.2f)" % cara)
		await limpia()
	if va.call("techo"):
		var hecho := false
		for q in [[Vector3(-0.5, 0.85, 6.0), Vector3(-0.5, 1.9, -4.0)], [Vector3(-9.0, 0.85, 6.0), Vector3(-9, 1.9, -2)], [Vector3(-11.0, 0.85, -2.5), Vector3(-11, 1.9, -9)], [Vector3(-3.0, 4.45, 3.0), Vector3(6, 5.4, 3)], [Vector3(9.0, 0.85, 7.0), Vector3(9, 1.9, 0)], [Vector3(0.0, 4.45, -5.0), Vector3(9, 5.4, -5)]]:
			pon(q[0], q[1])
			await espera(0.3)
			caza_ya("techo")
			var t := await hasta(func(): return m.caza == C.TECHO, 4.0, false)
			print("GW madre: techo en %s: %s %s" % [q[0], t, str(m._por)])
			if t < 0.0:
				continue
			hecho = true
			var pasos := {}
			var tt := 0.0
			while m.caza == C.TECHO and tt < 25.0:
				var h := m._hito
				if not pasos.has(h) and m.t_caza > [0.6, 0.5, 0.7, 0.9, 0.2, 0.3][h]:
					pasos[h] = true
					await foto("techo_%d" % h)
				await espera(1.0 / 60.0, true)
				tt += 1.0 / 60.0
			exige(m.caza == C.VIENE and absf(m.global_position.y - pl.global_position.y) < 0.3 and m.model.transform.is_equal_approx(Transform3D.IDENTITY) and pasos.size() >= 5, "pared, techo y al suelo de pie (%.1f s · pasos %s · dedos %s)" % [tt, pasos.keys(), str(m.model.apoyo.medida)])
			break
		exige(hecho, "encuentra una pared y un techo libres")
		await limpia()
	if va.call("escalera"):
		for k in 3:
			for sube in [true, false]:
				var e: Dictionary = GwDamian.ESCALERAS[k]
				var l := float(m._linea(k)["l"])
				var de: Vector3 = j.damian.punto(k, 0.0 if sube else l)
				var a: Vector3 = j.damian.punto(k, l if sube else 0.0)
				pon(a + Vector3(0, 0.05, 0), de)
				await espera(0.2)
				m._planta = e["a"] if sube else e["b"]
				m.global_position = de
				m._poner(C.VIENE)
				var bien := m._por_escalera(e["b"] if sube else e["a"])
				var t := await hasta(func(): return m._es.get("en", false) and absf(m.global_position.y - (de.y + a.y) * 0.5) < 0.45, 12.0)
				await foto("escalera_%d_%s" % [k, "sube" if sube else "baja"])
				var an := m.anim.current_animation
				t = await hasta(func(): return m.caza != C.ESCALERA, 20.0)
				exige(bien and m.caza in [C.VIENE, C.ATACA] and absf(m.global_position.y - a.y) < 1.3, "escalera %s-%s %s: %s, llega en %.1f s (%s, y %.1f de %.1f)" % [e["a"], e["b"], "sube" if sube else "baja", an, t, C.keys()[m.caza], m.global_position.y, a.y])
				await limpia()
	if va.call("busca"):
		for e in j.historia.escondites:
			if e.get("ext", false) or (e["pos"] as Vector3).y < -4.0:
				continue
			var sal := Vector3.INF
			for i in 8:
				var q: Vector3 = (e["pos"] as Vector3) + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * 1.3
				pl.global_position = q
				if m._pisa(q) and m._libre(q + Vector3(0, 1.0, 0), (e["pos"] as Vector3) + (q - (e["pos"] as Vector3)).normalized() * 0.75 + Vector3(0, 1.0, 0)):
					sal = m._ok
					break
			if sal == Vector3.INF:
				print("GW madre: sin salida libre en %s" % e["t"])
				continue
			pon(sal + Vector3(0, 0.05, 0))
			await espera(0.2)
			j.historia.esconderse(e)
			await espera(0.2)
			m._planta = j.damian._planta_de(sal.y)
			m.global_position = sal
			m._poner(C.VIENE)
			var t := await hasta(func(): return m.caza == C.BUSCA and m._hito == 2 and m.t_caza > 3.4, 14.0, false)
			var ca := (m.model.esqueleto.global_transform * m.model.esqueleto.get_bone_global_pose(m.model._hueso("mixamorig:Head"))).origin
			exige(t >= 0.0, "%s (%s): se para delante y mira, la cara a %.2f m de la tuya" % [e["t"], e["tipo"], ca.distance_to(pl.camera.global_position)])
			await foto("busca_%s" % String(e["t"]).replace(" ", "_"))
			t = await hasta(func(): return m.caza == C.FUERA, 14.0, false)
			exige(t >= 0.0 and p.muertes_ella == 0, "y se va (%.1f s)" % t)
			j.historia.salir()
			await limpia()
			if carpeta != "" and e["tipo"] == "armario":
				break
	if va.call("asoma"):
		m.suelta = false
		var n := 0
		for q in [[Vector3(-9.0, 0.85, 5.0)], [Vector3(9.0, 0.85, 4.0)], [Vector3(-10.0, 0.85, -5.0)], [Vector3(-9.6, 4.45, 5.0)], [Vector3(9.0, 4.45, -5.0)], [Vector3(-0.5, 0.85, 3.0)], [Vector3(0.0, 4.45, 0.5)], [Vector3(8.0, 4.45, 0.5)], [Vector3(-6.0, 7.95, 0.5)], [Vector3(6.0, 7.95, 0.5)], [Vector3(3.0, -2.5, 0.0)], [Vector3(-8.0, -2.5, 0.0)], [Vector3(11.0, 4.45, 3.4)], [Vector3(-10.0, 0.85, 4.0)]]:
			for a in 12:
				for x in j.puertas.puertas:
					if a == 0 and not x["abierta"] and (x["cerrojo"] as Dictionary).is_empty() and String(x["k"]) == "puerta" and j.puertas.centro(x).distance_to(q[0]) < 9.0:
						j.puertas._poner(x, 1.5 * (1.0 if x["id"].length() % 2 == 0 else -1.0))
						x["abierta"] = true
				pon(q[0], (q[0] as Vector3) + Vector3(0, 1.6, 5).rotated(Vector3.UP, a * TAU / 12.0))
				await get_tree().physics_frame
				m.forzado = "asoma"
				pl.camera.force_update_transform()
				if m._asoma():
					n += 1
					mira(m.global_position + Vector3(0, 1.3, 0))
					await espera(3.8)
					await foto("asoma_%d" % n)
					await espera(0.3)
					m._irse("")
					await espera(0.6)
					exige(not m.visible, "se asoma en %s y se mete (%s)" % [m.global_position.snapped(Vector3.ONE * 0.1), j._donde(pl.global_position)])
					break
			if n >= 4:
				break
		m.forzado = ""
		exige(n > 0, "encuentra una puerta por la que asomarse (%d)" % n)
		await limpia()
	if va.call("cabeza"):
		m.suelta = false
		pon(Vector3(-9.6, 4.45, 3.2), Vector3(-9.6, 5.6, 9.0))
		await espera(0.3)
		var z := m._zona_de(pl.global_position)
		m.forzado = "cabeza"
		var ok := m._aparecer(z, "Habitación de los padres")
		await espera(5.0, true)
		await foto("cabeza")
		exige(ok and m._cual == "cabeza", "en la habitación de los padres gira la cabeza")
		var t := await hasta(func(): return not m.visible, 5.0)
		exige(t >= 0.0, "y ya no está (%.1f s)" % t)
		for i in 3:
			ok = m._aparecer(z, "Habitación de los padres")
			await espera(0.9 if m._cual != "quieta2" else 2.2, true)
			await foto("aparece_%s_%d" % [m._cual, i])
			t = await hasta(func(): return not m.visible, 9.0)
			exige(ok and t >= 0.0, "aparece (%s) y se va hacia atrás %.1f m (%.1f s)" % [m._cual, m._ret_l, t])
		await limpia()
	if va.call("luz"):
		# el borde de la luz, la cerilla y el flash
		pon(Vector3(-0.5, 0.85, 1.0), Vector3(-0.5, 2.0, 8.0))
		p.poner_vela(Vector3(-0.5, 0.82, 1.9))
		await espera(0.2)
		m._planta = "0"
		m.global_position = Vector3(-0.5, 0.82, 6.5)
		m._poner(C.VIENE)
		var t := await hasta(func(): return m._t_borde > 1.6, 12.0)
		await foto("vela")
		if t < 0.0:
			print("GW madre: %s caza %s · visto hace %.1f · borde %.1f · a salvo %s · sala %s · en %s" % [m.visible, C.keys()[m.caza], m._sin_ver, m._t_borde, p.a_salvo_de_ella(), j.lbl_sala.text, m.global_position])
		exige(t >= 0.0 and m.anim.current_animation == "alcanza", "la vela la para y alarga la mano (%s, a %.1f m)" % [m.anim.current_animation, m._d2(pl.global_position)])
		m.fogonazo()
		await espera(0.5, true)
		await foto("flash_1")
		await espera(2.3, true)
		await foto("flash_2")
		t = await hasta(func(): return m.caza == C.FUERA, 8.0)
		exige(t >= 0.0, "el flash la echa hacia atrás (%.1f s más)" % t)
		for v in p._velas:
			(v["n"] as Node3D).queue_free()
		p._velas.clear()
		await limpia()
	if va.call("mata"):
		for i in 2:
			p.muertes_ella = 0
			pon(Vector3(-0.5, 0.85, 1.0), Vector3(-0.5, 2.0, 8.0))
			p._seguro = {"p": [-0.5, 0.85, 1.0], "yaw": 0.0}
			await espera(0.2)
			m._planta = "0"
			m.global_position = Vector3(-0.5, 0.82, 3.2)
			m._poner(C.VIENE)
			m.forzado = "mata"
			var t := await hasta(func(): return m.mata.en_marcha, 8.0)
			exige(t >= 0.0, "te alcanza (%.1f s)" % t)
			for k in 3:
				await espera([0.3, 0.8, 1.4][k])
				await foto("mata_%s_%d" % [m.anim.current_animation, k])
			print("GW madre: te mata con %s" % m.anim.current_animation)
			t = await hasta(func(): return not p.matando and not pl.frozen, 12.0, false)
			exige(t >= 0.0 and pl.camera.current and p.muertes_ella == 1 and not m.visible, "y despiertas con tu cámara (%.1f s)" % t)
			await limpia()
		exige(m.mata.vistas["atrapa"] == 1 and m.mata.vistas["derriba"] == 1, "se turnan (%s)" % str(m.mata.vistas))
	if va.call("ritmo"):
		# diez cacerías sin forzar en la casa: cuánto tarda, si llega
		var tiempos := []
		for q in [Vector3(-0.5, 0.85, 1.0), Vector3(-9.0, 0.85, 5.0), Vector3(9.0, 0.85, 4.0), Vector3(-10.0, 0.85, -5.0), Vector3(9.0, 4.45, -5.0), Vector3(-9.6, 4.45, 4.0), Vector3(-3.0, 7.95, 0.0), Vector3(-9.0, -2.5, 4.0)]:
			p.muertes_ella = 0
			pon(q)
			await espera(0.2)
			caza_ya("")
			m.forzado = ""
			var t := await hasta(func(): return p.muertes_ella > 0, 40.0)
			tiempos.append("%s %.1f" % [j._donde(q).get_slice(" · ", 0), t])
			await espera(0.4)
			await limpia()
		print("GW madre: tarda en alcanzarte quieto: %s" % str(tiempos))
	exige(peor < 0.6, "el cuerpo no se mete en paredes ni muebles (%.2f s · %s)" % [peor, peor_txt])
	pl.pies_quietos = false
	return mal.is_empty()
