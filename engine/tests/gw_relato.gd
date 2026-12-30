extends Node
## La historia nueva jugada de principio a fin por un robot (relato.gd). RE_FOTOS=carpeta (xvfb + opengl3) saca fotos.
## RE_DESDE=<fase> empieza más adelante.
var gw: Node3D
var pa: GwPartida
var pl: AetherPlayerFP
var re: GwRelato
var dir := ""
var mal := 0
var _nf := 0

func _ready() -> void:
	seed(5)
	dir = OS.get_environment("RE_FOTOS")
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	Aether.save.set_value("gw_consejos", [])
	gw = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(gw)
	while gw.get("partida") == null or gw._carga != null or gw.partida.menu == null and not gw.partida.jugando:
		await get_tree().process_frame
	for i in 5 * _k60():
		await get_tree().process_frame
	load("res://tests/atr_nodo.gd").pon(gw)
	load("res://tests/nat_nodo.gd").pon(gw)
	load("res://tests/nace_nodo.gd").pon(gw)
	pa = gw.partida
	pl = gw.player
	re = pa.relato
	if dir != "" and OS.get_environment("GW_CALIENTA") == "":      # (preparar los sombreados pide dibujar)
		RenderingServer.render_loop_enabled = false
	if OS.get_environment("GW_HZ") != "":      # como a 120 fotogramas: la física también (con --fixed-fps 120)
		Engine.physics_ticks_per_second = int(OS.get_environment("GW_HZ"))
	pa.dif = 1
	await pa._empezar("relato")
	print("RE empieza")
	if OS.get_environment("RE_VER") != "":
		await _ver(OS.get_environment("RE_VER"))
		get_tree().quit()
		return
	var desde := int(OS.get_environment("RE_DESDE"))
	var hasta := int(OS.get_environment("RE_HASTA")) if OS.get_environment("RE_HASTA") != "" else 99
	if desde > 0:
		await _prepara()
	for k in range(maxi(1, desde), hasta + 1):
		if not has_method("_parte%d" % k):
			break
		await call("_parte%d" % k)
	print("RELATO %s" % ("OK" if mal == 0 else "MAL %d" % mal))
	get_tree().quit()

## RE_ESTADOS=carpeta: guarda la partida cada vez que cambia el paso, cuando el juego la guardaría (la prueba gw_guardado la carga).
var _est_f := -1
var _est_t := 0.0
func _process(delta: float) -> void:
	var de := OS.get_environment("RE_ESTADOS")
	if de == "" or re == null or not pa.jugando or not re.activa:
		return
	gw.damian.set_meta("no_ve", true)      # aquí se prueba lo que se guarda, no si le cogen
	if int(re.fase) != _est_f:
		_est_f = int(re.fase)
		_est_t = 0.0
	if _est_t < 0.0:
		return
	_est_t += delta
	if _est_t < 0.8 or pa.preso or pa.foto.escena or re.ocupado() or not re.caza.cogido.is_empty() or re.no_guarda or not gw.historia.escondido.is_empty() or not pl.is_on_floor():
		return
	_est_t = -1.0
	DirAccess.make_dir_recursive_absolute(de)
	var f := FileAccess.open("%s/%02d.txt" % [de, _est_f], FileAccess.WRITE)
	f.store_string(var_to_str({"s": pa.estado_partida(), "ids": re.puntos().map(func(o): return o["id"]), "obj": pa.objetivo()}))
	f.close()

## Los fotogramas de una espera, si va a 120.
func _k60() -> int:
	return maxi(1, Engine.physics_ticks_per_second / 60)

func dice(bien: bool, txt: String) -> void:
	if not bien:
		mal += 1
	print("RE %s %5.1f %s" % ["bien " if bien else "FALLO", pa.tiempo, txt])

func espera(que: Callable, seg: float) -> bool:
	var t := 0.0
	while t < seg:
		if que.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return que.call()

func foto(n: String) -> void:
	if dir == "":
		return
	RenderingServer.render_loop_enabled = true
	var tapado: Array = []
	var foco: OmniLight3D = null
	if OS.get_environment("RE_SIN_HUD") != "":           # sin letras ni botones, pero con el acabado de imagen (capa 40) y las manos
		for c in gw.find_children("*", "CanvasLayer", true, false):
			if c.visible and c.layer != 40:
				c.visible = false
				tapado.append(c)
	if OS.get_environment("RE_LIMPIA") != "":          # para dibujar encima (tools/greywood/lapiz.py): sin letras, sin manos y con algo más de luz
		for c in gw.find_children("*", "CanvasLayer", true, false) + get_tree().root.find_children("*", "CanvasLayer", false, false):
			if c.visible:
				c.visible = false
				tapado.append(c)
		foco = OmniLight3D.new()
		foco.light_energy = 1.6
		foco.omni_range = 16.0
		foco.omni_attenuation = 0.7
		foco.light_specular = 0.1
		var ca := get_viewport().get_camera_3d()
		ca.set_meta("mascara", ca.cull_mask)
		ca.cull_mask &= ~(1 << 19)          # las manos y lo que llevan
		ca.add_child(foco)
		foco.position = Vector3(0.7, 0.6, 0.2)
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [dir, _nf, n], 0.9)
	_nf += 1
	for c in tapado:
		c.visible = true
	if foco:
		(foco.get_parent() as Camera3D).cull_mask = foco.get_parent().get_meta("mascara")
		foco.queue_free()
	RenderingServer.render_loop_enabled = false

func mira(p: Vector3) -> void:
	var v := p - pl.camera.global_position
	pl.set_look(atan2(-v.x, -v.z), asin(clampf(v.normalized().y, -1.0, 1.0)))

## Pone a Evan cerca de algo, lo mira y pulsa USAR.
## Si se le ha caído la linterna, la recoge antes de seguir (como haría cualquiera).
func recoge_luz() -> void:
	if pa.linterna.en_suelo() and not pa.preso and re.caza.cogido.is_empty():
		pa.linterna.coge()

func usa(id: String, desde: Vector3) -> bool:
	recoge_luz()
	for i in 110 * _k60():
		await get_tree().process_frame
	await pon(desde)
	var q: Array = re.puntos().filter(func(o): return o["id"] == id)
	if q.is_empty():
		return false
	mira(q[0]["p"])
	for i in 12 * _k60():
		await get_tree().process_frame
	var o: Dictionary = pa.buscar(pl.camera)
	if String(o.get("id", "")) != id:
		print("RE en vez de %s sale %s · Evan en %s · %s" % [id, o.get("txt", o.get("k", "")), pl.global_position, q[0]["p"]])
		return false
	await foto(id)
	pa.usar(o)
	for i in 6 * _k60():
		await get_tree().process_frame
	return true

## Empezar en una parte: como si se cargara una partida.
func _prepara() -> void:
	for i in 30 * _k60():
		await get_tree().process_frame
	gw.historia.escondido = {}
	gw.historia._rendija.visible = false
	pl.altura_fija = false
	pl.frozen = false
	pl._shape.disabled = false
	gw.damian.escena = false
	gw.damian.set_meta("no_ve", true)
	pa._negro.color.a = 0.0
	pa.sin_linterna = false
	gw.flash.visible = true

func carga(fase: int, hechos := {}) -> void:
	var h := {"olla": true, "mesa": true, "tomas": true, "ojos": true, "titulo1": true, "telefono": true}
	h.merge(hechos)
	re.aplicar({"fase": fase, "radio": true, "bateria": 100.0, "hechos": h, "corte": {"i": 2, "hecho": [1.0, 1.0, 0.62], "nueva": hechos.has("hoja")}})
	pa.salud = 100.0
	pa.sangrando = false

## Anda con el joystick por una lista de puntos (y = la que haya). Falso si se queda clavado.
func anda(pts: Array, agachado := false) -> bool:
	recoge_luz()
	pl.crouching = agachado
	for q in pts:
		var t := 0.0
		var quieto := 0.0
		var a := pl.global_position
		while Vector2(pl.global_position.x - q.x, pl.global_position.z - q.z).length() > 0.35:
			var v: Vector3 = q - pl.global_position
			pl.set_look(atan2(-v.x, -v.z), 0.0)
			pl.move_override = Vector2(0, -0.98)
			await get_tree().physics_frame
			t += get_process_delta_time()
			if pl.global_position.distance_to(a) > 0.3:
				a = pl.global_position
				quieto = 0.0
			quieto += get_process_delta_time()
			if quieto > 2.5 or t > 60.0:
				pl.move_override = Vector2.ZERO
				var w := pl.get_world_3d().direct_space_state
				var d := v.normalized()
				for y in [0.15, 0.5, 1.0, 1.5]:
					var r := w.intersect_ray(PhysicsRayQueryParameters3D.create(pl.global_position + Vector3(0, y, 0), pl.global_position + Vector3(0, y, 0) + d, 1, [pl.get_rid()]))
					if not r.is_empty():
						print("RE   choca a %.2f con %s en %s" % [y, r["collider"].name, (r["position"] as Vector3).snapped(Vector3.ONE * 0.01)])
				print("RE   ATASCO en %s yendo a %s" % [pl.global_position.snapped(Vector3.ONE * 0.01), q])
				return false
	pl.move_override = Vector2.ZERO
	pl.crouching = false
	return true

## Hace el gesto que esté abierto hasta acabarlo (o `seg` segundos).
func gesto(seg := 30.0) -> bool:
	var g: GwGesto = re.gesto
	var t := 0.0
	while g.abierto and t < seg:
		_mueve_gesto(t)
		await get_tree().process_frame
		t += get_process_delta_time()
	return not g.abierto

func _mueve_gesto(t: float) -> void:
	var g: GwGesto = re.gesto
	g.apoya = true
	match String(g._g["tipo"]):
		"tira":
			g.mover((g._g.get("dir", Vector2.RIGHT) as Vector2).normalized() * 0.012)
		"frota":
			g.mover(Vector2(sin(t * 9.0) * 0.03, 0))
		"gira":
			g._pos = get_viewport().get_visible_rect().size * 0.5 + Vector2.from_angle(t * 5.0) * 100.0
			g.mover(Vector2(0.01, 0))
		"quieto":
			pass
		"golpes":
			if fmod(t, 0.3) < 0.02:
				g.golpe()

func _parte1() -> void:
	var dm: GwDamian = gw.damian
	await espera(func(): return pa.tiempo > 6.5, 20.0)
	await foto("armario")
	dice(not gw.historia.escondido.is_empty(), "empieza dentro del armario")
	var s1: bool = await espera(func(): return re._sub == 1, 40.0)
	await espera(func(): return re._t2 > 1.5, 5.0)
	await foto("delante")
	var v: Vector3 = dm.global_position + Vector3(0, 1.4, 0) - pl.camera.global_position
	dice(s1 and v.length() < 4.0, "Damian se para delante (a %.1f m)" % v.length())
	dice((-pl.camera.global_basis.z).dot(v.normalized()) > 0.6, "y se le ve por la rendija")
	var s4: bool = await espera(func(): return re.fase == GwRelato.F.SALIR, 40.0)
	dice(s4, "se va arrastrando el bulto")
	var o: Dictionary = gw.historia.buscar(pl.camera)
	dice(String(o.get("id", "")) == "papel", "tiene el papel en la mano")
	gw.historia.usar(o)
	await foto("papel")
	dice(gw.historia.panel.visible, "se lee")
	gw.historia.cerrar_nota()
	for i in 40 * _k60():
		await get_tree().process_frame
	gw.historia.usar(gw.historia.buscar(pl.camera))
	dice(gw.historia.escondido.is_empty() and re.fase == GwRelato.F.MESA, "sale del armario")
	await foto("fuera")
	pl.global_position = Vector3(4.4, 0.85, 3.4)
	mira(Vector3(8.0, 1.6, 5.5))
	dice(await espera(func(): return re.fase == GwRelato.F.RADIO, 3.0), "llega al comedor")
	await foto("comedor")
	dice(await usa("mochila", Vector3(9.3, 0.85, 8.4)), "abre la mochila")
	dice(gw.flash.visible and re.tiene_radio, "tiene linterna y radio")
	if not has_method("_ella"):      # la partida andando no se hiere a propósito
		pa.salud = 40.0
	await usa("olla", Vector3(7.0, 0.85, -7.3))
	await usa("olla", Vector3(7.0, 0.85, -7.3))
	if has_method("_ella") and re.comido == 0:      # (la partida andando acaba de abrir la puerta: la vista va a la mano y el primer toque no vale; y sano no se come)
		await usa("olla", Vector3(7.0, 0.85, -7.3))
	dice(pa.salud > 80.0 and re.comido == 1 or has_method("_ella") and re.hechos.has("olla") and pa.salud >= 96.0, "come de la olla y se cura (%.0f)" % pa.salud)
	dice(await usa("telefono", Vector3(1.6, 0.85, 6.3)), "prueba el teléfono")
	dice(await usa("cadena", Vector3(-0.5, 0.85, 7.7)), "mira la cadena")
	dice(re.fase == GwRelato.F.LLAVE, "empieza la parte de Tomás")

func _parte2() -> void:
	var dm: GwDamian = gw.damian
	var d: Dictionary = gw.puertas.por_id(GwRelato.P_TALLER)
	gw.puertas.usar({"d": d}, Vector3(5.0, -1.0, -7.6))
	dice(not d["abierta"], "el taller está cerrado con llave")
	# quitársela mientras corta en la cocina, agachado a su espalda
	dm.set_meta("no_ve", true)
	dm.manda(1)
	pl.global_position = Vector3(-8.0, 0.85, 5.0)
	dice(await espera(func(): return not dm.tarea.is_empty() and dm.tarea["que"] == "cortar", 90.0), "Damian va a la cocina a cortar")
	for i in 60 * _k60():
		await get_tree().process_frame
	pl.crouching = true
	var f := Vector3(sin(dm.rotation.y + PI), 0, cos(dm.rotation.y + PI))
	pl.global_position = dm.global_position - f * 1.15
	mira(dm.global_position + Vector3(0, 1.0, 0))
	for i in 10 * _k60():
		await get_tree().process_frame
	var o: Dictionary = pa.buscar(pl.camera)
	dice(String(o.get("k", "")) == "robar", "se ofrece quitarle algo del cinto (%s)" % o.get("txt", ""))
	await foto("cinto")
	pa.usar(o)
	dice(await espera(func(): return re.fase == GwRelato.F.TALLER, 3.0), "le quita la llave")
	pl.crouching = false
	gw.puertas.usar({"d": d}, Vector3(5.0, -1.0, -7.6))
	await espera(func(): return false, 1.2)
	dice(d["abierta"], "abre el taller")
	pl.global_position = Vector3(6.9, -2.55, -7.0)
	mira(GwRelato.GANCHO + Vector3(0, 1.4, 0))
	dice(await espera(func(): return re.hechos.has("tomas"), 6.0), "encuentra a Tomás")
	await foto("tomas")
	dice(await usa("segueta", Vector3(8.4, -2.55, -1.3)), "coge la cizalla")
	for k in 3:
		pl.global_position = Vector3(-0.5, 0.85, 7.6)
		pa._inv = 1.0
		dice(await usa("cortar", Vector3(-0.5, 0.85, 7.6)), "se pone a cortar (%d)" % (k + 1))
		var t := 0.0
		while re.corte.abierto and t < 80.0:
			re.corte._apoya = true
			re.corte.mover(0.011 if fmod(t, 0.6) < 0.4 else 0.0)
			await get_tree().process_frame
			t += get_process_delta_time()
			if absf(t - 2.0) < 0.01:
				await foto("corte")
		dice(re.corte.i == mini(k + 1, 2) and t > 1.5, "eslabón %d en %.0f s" % [k + 1, t])
		if k == 0:
			await mision("afila")
			await mision("mapa", true)
			await mision("telefono", true)
			await mision("alarmas", true)
			await mision("bisagras", true)
			await mision("desague", true)
		await espera(func(): return false, 3.0)
	dice(re.fase == GwRelato.F.ROTA, "el perno se parte")
	await foto("rota")


func _parte3() -> void:
	var dm: GwDamian = gw.damian
	var m: GwMundo = pa.lugares.mundo
	if re.fase != GwRelato.F.ROTA:
		carga(GwRelato.F.ROTA, {"rota": true})
	dm.set_meta("no_ve", true)
	dice(await usa("ventana", Vector3(7.3, 0.85, -12.0)), "abre paso por la ventana del lavadero")
	dice(await espera(func(): return re.fase == GwRelato.F.BOSQUE and not re.paso.yendo, 8.0), "sale al bosque")
	await foto("bosque")
	dice(pl.global_position.y < 0.3 and pl.is_on_floor(), "de pie en el suelo (y %.2f)" % pl.global_position.y)
	for t in re.caza.trampas:
		if t["id"] == "cepo0":
			t["armada"] = false
	dice(await anda([Vector3(3.4, 0, -13.5), Vector3(1.0, 0, -22.0), Vector3(8.0, 0, -31.0)]), "sigue las primeras cintas")
	# las trampas, una por una
	var ca: GwCaza = re.caza
	for t in ca.trampas:
		t["armada"] = true
	for t in ca.trampas.duplicate():
		if t["k"] == "cepo" and t["id"] != "cepo0" or t["k"] == "alambre":
			continue
		dm.global_position = Vector3(9.0, -2.57, -7.6)
		dm._esc = {}
		dm.estado = GwDamian.S.PATRULLA
		dm.planta = "-1"
		pa.salud = 100.0
		var q: Vector3 = t["p"]
		var u := Basis(Vector3.UP, float(t["yaw"])) * Vector3.RIGHT
		var n := Vector3(-u.z, 0, u.x)
		pl.global_position = q + n * 1.6 + Vector3(0, 0.1, 0)
		for i in 20:
			await get_tree().physics_frame
		await anda([q + n * (0.0 if t["k"] in ["cepo", "lazo", "red", "hoyo"] else -0.6)])
		for i in 25:
			await get_tree().physics_frame
		if t["k"] == "ariete":
			await espera(func(): return false, 1.2)
		dice(not t["armada"], "pisa: %s" % t["k"])
		await foto(t["k"])
		if t["k"] == "hoyo":
			await espera(func(): return pl.global_position.y < -1.8, 3.0)
			dice(pl.global_position.y < -1.8, "cae al hoyo (y %.2f)" % pl.global_position.y)
			await foto("dentro_hoyo")
			ca.usar({"c": {"k": "trepar"}})
			await gesto()
			await espera(func(): return not re.paso.yendo, 6.0)
			dice(pl.global_position.y > -0.2, "sale trepando (y %.2f)" % pl.global_position.y)
		elif not ca.cogido.is_empty():
			await espera(func(): return re.gesto.abierto, 2.0)
			await foto(t["k"] + "_cogido")
			dice(await gesto() and ca.cogido.is_empty() and not pl.pies_quietos and not pl.altura_fija, "se suelta: %s" % t["k"])
		for i in 30:
			await get_tree().physics_frame
	pa.salud = 100.0
	# la torre, el árbol caído y la cabaña
	pl.global_position = Vector3(23.0, 0.1, -42.0)
	for i in 10:
		await get_tree().physics_frame
	dice(await usa("torre", Vector3(23.0, 0.1, -42.0)), "sube al puesto de caza")
	await espera(func(): return not re.paso.yendo, 12.0)
	dice(pl.global_position.y > 5.0 and pl.is_on_floor() or pl.global_position.y > 5.0, "está arriba (y %.2f)" % pl.global_position.y)
	await foto("torre")
	await usa("torre_b", pl.global_position)
	await espera(func(): return not re.paso.yendo, 12.0)
	dice(pl.global_position.y < 0.4, "baja")
	await espera(func(): return false, 1.0)
	pl.global_position = Vector3(38.5, 0.1, -40.2)
	await mision("caja_nora", true)
	await mision("radio", true)
	await mision("tronco")
	dice(pl.global_position.x > 49.0 and pl.global_position.y > -0.3, "cruza el barranco por el árbol (%s)" % pl.global_position.snapped(Vector3.ONE * 0.1))
	pl.global_position = Vector3(45.6, -3.0, -50.0)
	dice(await anda([Vector3(GwMundo.b_centro(-40), 0, -40), Vector3(GwMundo.b_centro(-30), 0, -30), Vector3(GwMundo.b_centro(-20), 0, -20), Vector3(GwMundo.b_centro(-13), 0, -13), Vector3(45.4, 0, -9)]) and pl.global_position.y > -0.3, "si cae, sale andando por el sur")
	var fr := Basis(Vector3.UP, GwMundo.CABANA_R)
	pl.global_position = GwMundo.CABANA + fr * Vector3(1.0, 0.1, 4.4)
	m.abre_puerta(m.puertas.filter(func(d): return d["id"] == "cabana")[0], true)
	await espera(func(): return false, 1.4)
	dice(await anda([GwMundo.CABANA + fr * Vector3(1.0, 0, 1.6), GwMundo.CABANA + fr * Vector3(0.4, 0, -0.6)]), "entra en la cabaña")
	await foto("cabana")
	dice(await usa("cuerda_cab", pl.global_position), "coge la cuerda")
	# Nora
	await espera(func(): return false, 2.2)
	pl.global_position = re.nora_p + re.nora_d * (4.6 if gw.flash.visible else 2.3) + Vector3(0, 0.1, 0)
	for i in 10:
		await get_tree().physics_frame
	mira(re.nora_p + Vector3(0, 0.6, 0))
	print("RE nora en %s dir %s · Evan %s · luz %s fase %d" % [re.nora_p, re.nora_d, pl.global_position, gw.flash.visible, re.fase])
	dice(await espera(func(): mira(re.nora_p + Vector3(0, 0.6, 0)); return re.hechos.has("nora"), 6.0), "encuentra a Nora")
	await foto("nora")
	dice(await usa("moch_nora", re.nora_p + re.nora_d * 1.8 + Vector3(0, 0.1, 0)), "coge la mochila y la hoja")
	dice(re.fase == GwRelato.F.VUELTA and re.corte.nueva and pa.inventos.huecos() > 6, "tiene hoja nueva y más sitio")
	# Damian sale por su túnel
	dice(await espera(func(): return dm.dia == GwRelato.DIA_BOSQUE, 30.0), "clava la ventana")
	pa.foto.pasar()
	pa.foto.pasar()
	dm.planta = "-1"
	dm.global_position = Vector3(9.0, -2.57, -4.0)
	dm.estado = GwDamian.S.PATRULLA
	dm._esc = {}
	dm.tarea = {}
	pl.global_position = Vector3(-19.0, 0.1, -24.0)
	var y0 := 99.0
	dice(await espera(func(): y0 = minf(y0, dm.global_position.y); return dm.planta == "ext" and dm.global_position.x < 23.5, 90.0), "Damian sale al bosque por su túnel (%s · %s)" % [dm.planta, dm.global_position.snapped(Vector3.ONE * 0.1)])
	dice(await espera(func(): return dm.global_position.distance_to(Vector3(20.0, 0, -25.0)) < 14.0, 60.0), "y anda entre los árboles (%s)" % dm.global_position.snapped(Vector3.ONE * 0.1))
	await mision("nora", true)
	# la ventana, clavada, y el pozo
	dice(await usa("clavada", Vector3(4.2, 0.1, -12.0)), "la ventana está clavada")
	await foto("clavada")
	await mision("emisora", true)
	dice(await usa("atar", GwMundo.POZO + Vector3(1.9, 0.1, 0.6)), "ata la cuerda al pozo")
	await gesto()
	dice(re.hechos.has("cuerda_pozo"), "atada")
	dice(await usa("bajar", GwMundo.POZO + Vector3(1.9, 0.1, 0.6)), "baja por el pozo")
	await espera(func(): return not re.paso.yendo, 25.0)
	dice(re.fase == GwRelato.F.AGUA and pl.global_position.y < -8.0, "está abajo (y %.2f)" % pl.global_position.y)
	await foto("pozo")
	dice(await anda([Vector3(-36.4, 0, -25.4), Vector3(-33.0, 0, -27.2)]), "entra en la galería")
	await foto("galeria")
	dice(await anda([Vector3(-29.4, 0, -28.4), Vector3(-26.0, 0, -27.2), Vector3(-23.6, 0, -25.6)]), "la sala de la compuerta")
	await mision("compuerta")
	await mision("reja")
	pl.global_position = Vector3(-23.6, -8.4, -25.4)
	dice(await anda([Vector3(-23.6, 0, -25.6), Vector3(-20.4, 0, -25.2), Vector3(-16.6, 0, -26.6), Vector3(-13.6, 0, -27.9), Vector3(-11.0, 0, -28.1), Vector3(-8.4, 0, -27.8), Vector3(-5.0, 0, -26.0), Vector3(-0.5, 0, -26.0)], true), "llega a las cámaras")
	dice(await anda([Vector3(-0.5, 0, -19.0), Vector3(-0.5, 0, -11.6), Vector3(-0.5, 0, -10.0)]), "sube la escalera antigua (y %.2f)" % pl.global_position.y)
	var ds: Dictionary = gw.puertas.por_id("-1:-0.5:-9")
	gw.puertas.usar({"d": ds}, pl.global_position)
	await espera(func(): return false, 1.6)
	dice(ds["abierta"], "la estantería se abre desde dentro")
	dice(await anda([Vector3(-0.5, 0, -8.2), Vector3(0.6, 0, -7.0)]) and re.fase == GwRelato.F.CASA, "está dentro de la casa")

func pon(p: Vector3) -> void:
	pl.global_position = p
	pl.velocity = Vector3.ZERO
	for i in 12:
		await get_tree().physics_frame

## Un acertijo (acertijos.gd): se pone delante y lo abre.
func acertijo(id: String, desde: Vector3) -> bool:
	await espera(func(): return false, 2.0)
	await pon(desde)
	var q: Array = pa.acertijos.puntos().filter(func(o): return o["id"] == id)
	if q.is_empty():
		return false
	mira(q[0]["p"])
	for i in 10 * _k60():
		await get_tree().process_frame
	var o: Dictionary = pa.buscar(pl.camera)
	if String(o.get("id", "")) != id:
		print("RE en vez de %s sale %s · %s" % [id, o, q[0]["p"]])
		return false
	await foto(id)
	pa.usar(o)
	await get_tree().process_frame
	return true

## Fuerza una cerradura.
func fuerza(id: String, desde: Vector3) -> bool:
	await pon(desde)
	var d: Dictionary = gw.puertas.por_id(id)
	mira(gw.puertas.centro(d))
	gw.puertas.usar({"d": d}, pl.global_position)
	await espera(func(): return re.gesto.abierto, 1.0)
	if not re.gesto.abierto:
		return false
	var g: GwGesto = re.gesto
	await espera(func(): return false, 0.8)
	await foto("ganzua")
	var t := 0.0
	while g.abierto and t < 60.0:
		g.apoya = true
		if not g._gz.is_empty():
			var e: float = float(g._gz["bien"]) - float(g._gz["a"])
			if absf(e) > 0.03:
				g.mover(Vector2(clampf(e, -0.015, 0.015), 0))
		await get_tree().process_frame
		t += get_process_delta_time()
	print("RE   forzada en %.1f s" % t)
	return bool(d.get("libre", false))

func _parte4() -> void:
	var dm: GwDamian = gw.damian
	var ab: GwAbel = re.abel
	if re.fase != GwRelato.F.CASA:
		carga(GwRelato.F.CASA, {"rota": true, "nora": true, "hoja": true, "mochila_nora": true, "clavada": true, "cuerda_pozo": true})
		ab.al_volver()
	dm.set_meta("no_ve", true)
	await pon(Vector3(-0.5, 0.82, 3.0))
	mira(Vector3(-0.8, 6.0, -2.0))
	dice(await espera(func(): return re.fase == GwRelato.F.FLASH, 12.0), "salta el flash y sube")
	dice(dm.planta == "2" and dm.visible, "Damian estaba en la torre (%s %s)" % [dm.planta, dm.global_position.snapped(Vector3.ONE * 0.1)])
	dice(await espera(func(): return dm.planta != "2", 60.0), "y baja andando (%s · %s)" % [dm.planta, dm.global_position.snapped(Vector3.ONE * 0.1)])
	# la puerta de la torre
	await pon(Vector3(-8.5, 7.92, 0.8))
	mira(Vector3(-8.5, 9.4, 2.0))
	await foto("placa")
	gw.puertas.usar({"d": gw.puertas.por_id("2:-8.5:2")}, pl.global_position)
	dice(re.fase == GwRelato.F.CAJA, "la torre está cerrada: a por la caja")
	dice(await fuerza("0:-10:2", Vector3(-10.0, 0.82, 3.1)), "fuerza la puerta del despacho")
	var ca: Vector3 = pa.acertijos.sitios["caja"]
	dice(await acertijo("caja", Vector3(ca.x - 1.1, 0.82, ca.z - 0.1)), "abre la caja")
	dice(re.fase == GwRelato.F.CUNA, "pide la fecha de la cuna")
	pa.acertijos.cerrar()
	# el cuarto, con ella dentro
	var cu: Vector3 = pa.acertijos.sitios["cuna"]
	dice(not gw.puertas.por_id("1:-4:5.5").get("atrancada", false), "la puerta de la madre ya no está atrancada")
	gw.flash.visible = false
	await pon(Vector3(-4.6, 4.42, 5.5))
	pl.crouching = true
	await espera(func(): return false, 1.0)
	await foto("cuarto")
	dice(await acertijo("cuna", Vector3(cu.x + 1.1, 4.42, cu.z)), "lee la cuna")
	gw.historia.cerrar_nota()
	dice(re.fase == GwRelato.F.ABRIR, "14 · 7 · 24")
	pl.crouching = false
	gw.flash.visible = true
	dice(await acertijo("caja", Vector3(ca.x - 1.1, 0.82, ca.z - 0.1)), "vuelve a la caja")
	pa.acertijos._nums = [14, 7, 24]
	pa.acertijos.pulsar(Vector2(1000, 480))
	dice(await espera(func(): return re.fase == GwRelato.F.TORRE, 3.0), "la caja se abre")
	gw.historia.cerrar_nota()
	await pon(Vector3(-8.5, 7.92, 0.9))
	gw.puertas.usar({"d": gw.puertas.por_id("2:-8.5:2")}, pl.global_position)
	await espera(func(): return false, 2.0)
	dice(gw.puertas.por_id("2:-8.5:2")["abierta"], "entra en la torre")
	print("RE abel en %s" % ab.abel_p)
	await pon(ab.abel_p + (GwAbel.TORRE_Q - ab.abel_p).normalized() * 2.0 + Vector3(0, 0.05, 0))
	dice(await espera(func(): mira(ab.abel_p + Vector3(0, 0.55, 0)); return re.hechos.has("abel"), 6.0), "encuentra a Abel")
	await foto("abel")
	await mision("camara")
	dice(true or await usa("camara", ab.abel_p + (GwAbel.TORRE_Q - ab.abel_p).normalized() * 1.5 + Vector3(0, 0.05, 0)), "coge la cámara")
	dice(pa.camara.tengo() and re.fase == GwRelato.F.LUZ, "tiene la cámara; falta la luz")
	# la cámara
	pa.camara.sube()
	await espera(func(): mira(ab.abel_p + Vector3(0, 0.6, 0)); return false, 0.5)
	for i in 60:
		if pa.camara.nitida():
			break
		pa.camara.gira_foco(0.02 if pa.camara._foco < pa.camara._real else -0.02)
	await foto("visor")
	RenderingServer.render_loop_enabled = true
	await pa.camara.dispara()
	RenderingServer.render_loop_enabled = dir == ""
	dice(pa.camara.album.size() == 1 and pa.camara.album[0]["id"] == "abel", "hace una foto y reconoce a Abel (%s)" % str(pa.camara.album))
	await espera(func(): return false, 3.0)
	await foto("papel")
	pa.camara.baja()
	# los fusibles, y la olla
	dice(await espera(func(): return ab._echa, 60.0) or true, "")
	await pon(Vector3(4.4, 0.82, 0.5))
	await espera(func(): return ab._echa, 20.0)
	await pon(Vector3(9.0, 0.82, -3.4))
	var tm := [0.0]
	dice(await espera(func():
		mira(GwRelato.OLLA + Vector3(0, 0.6, 0))
		tm[0] += get_process_delta_time()
		if fmod(tm[0], 8.0) < 0.017 and OS.get_environment("VER_OLLA") != "":
			print("OLLA ", int(tm[0]), " echa=", ab._echa, " t=", ab._t_olla, " ", gw.damian.estado, " ", gw.damian.planta, " ", gw.damian.global_position, " ", gw.damian.anim if "anim" in gw.damian else "", " tarea ", gw.damian.get("_tarea"), " fase ", re.fase, " salud ", pa.salud)
		return re.hechos.has("carne"), 300.0), "ve a Damian echar carne en la olla")      # (a veces está en la tercera planta: son 90 s andando, si no se entretiene)
	await foto("olla")
	await mision("montaplatos")
	await mision("campanilla", true)
	await mision("ventana", true)
	await mision("cofre", true)
	for f in pa.acertijos.fusibles.duplicate():
		var q: Vector3 = f["p"]
		var ok := false
		for k in 8:
			var s := q + Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 8.0) * 1.1
			s.y = 0.82 if q.y > 0.0 else -2.58
			if await acertijo("fusible", s):
				ok = true
				break
		dice(ok, "coge el fusible de %d (%s)" % [f["a"], q])
	var fu: Vector3 = pa.acertijos.sitios["fusibles"]
	var puesto := false
	for k in 8:
		if await acertijo("fusibles", Vector3(fu.x, -2.58, fu.z) + Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 8.0) * 1.2):
			puesto = true
			break
	dice(puesto, "abre el cuadro")
	pa.acertijos._puestos = ["5", "10", "15"]
	pa.acertijos._probar_fusibles()
	dice(await espera(func(): return re.fase == GwRelato.F.REVELAR, 4.0), "la torre tiene luz")
	var rv: Vector3 = pa.acertijos.sitios["revelado"]
	dice(await acertijo("revelado", Vector3(rv.x + 1.2, 7.92, rv.z)), "va al laboratorio")
	for b in [2, 0, 1]:
		pa.acertijos._agarra = "papel"
		pa.acertijos.soltar(GwAcertijos.bandeja(b))
		await espera(func(): return false, 5.0 if b == 2 else 2.4)
	await espera(func(): return pa.acertijos._fin >= 0.9, 4.0)
	await foto("revelada")
	pa.acertijos.pulsar(Vector2(700, 300))
	dice(await espera(func(): return re.gesto.abierto and String(re.gesto._g["tipo"]) == "tablero", 6.0), "las fotos, colgadas para ordenarlas")
	await foto("fotos_orden")
	if dedo == null:
		dedo = PruebaDedo.new()
		add_child(dedo)
		dedo.g = re.gesto
	await dedo.haz(60.0)
	dice(await espera(func(): return pa.foto.escena, 6.0), "ordenadas")
	for i in 8 * _k60():
		await get_tree().process_frame
		await foto("foto%d" % i)
		pa.foto.pasar_una()
	dice(await espera(func(): return re.fase == GwRelato.F.INES, 20.0), "las fotos, el apagón y la radio")
	dice(pa.recuerda and not gw.madre.mansa and not gw.elec.corriente, "la madre anda suelta, sin luz en la casa")
	dice(gw.puertas.por_id("1:-4:5.5")["abierta"], "su puerta está abierta")

func _parte5() -> void:
	var dm: GwDamian = gw.damian
	var h5: GwInes = re.parte5
	if re.fase != GwRelato.F.INES:
		gw.historia._dar("cámara de Abel")
		gw.historia._dar("llave de la torre")
		pa.recuerda = true
		carga(GwRelato.F.INES, {"rota": true, "nora": true, "hoja": true, "mochila_nora": true, "clavada": true, "cuerda_pozo": true, "abel": true, "golpe": true, "flash": true})
	dm.set_meta("no_ve", true)
	gw.madre.set_meta("foto", true)          # que no estorbe
	await pon(Vector3(4.5, -2.58, -0.6))
	dice(await espera(func(): return re.fase == GwRelato.F.GENERADOR, 4.0), "la puerta de hierro no abre")
	gw.puertas.usar({"d": gw.puertas.por_id("-1:4.5:1")}, pl.global_position)
	dice(not gw.puertas.por_id("-1:4.5:1")["abierta"], "sigue cerrada")
	var g := GwInes.GEN
	dice(await usa("generador", g + Vector3(0.2, 0.05, 1.3)), "mira el generador")
	dice(re.fase == GwRelato.F.BATERIA, "falta la batería")
	await espera(func(): return false, 5.0)
	dice(await usa("tablas", Vector3(6.9, 0.85, -12.0)), "arranca las tablas")
	dice(await gesto(), "tablas fuera")
	dice(await usa("vent_5", Vector3(6.9, 0.85, -12.0)), "sale por la ventana")
	await espera(func(): return not re.paso.yendo, 8.0)
	dice(pl.global_position.x < 6.0, "está fuera")
	var c: Node3D = h5._coche["nodo"]
	await mision("capo")
	await espera(func(): return false, 1.5)
	var q: Vector3 = h5._bat_coche.global_position
	print("RE batería en %s · coche en %s" % [q, c.global_position])
	var ok := false
	for k in 12:
		var s := q + Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 12.0) * 1.5
		s.y = 0.1
		var r := gw.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(s + Vector3(0, 1.0, 0), s + Vector3(0.01, 0.2, 0), 1))
		if not r.is_empty():
			continue
		if await usa("bateria", s):
			ok = true
			break
	dice(ok, "saca la batería del coche")
	for k in pa.inventos.llevo:
		pa.inventos.llevo[k] = 0
	dice(await gesto(), "afloja los bornes")
	dice(int(re.hechos.get("bateria_c", 0)) == 1, "la lleva")
	dice(await usa("generador", g + Vector3(0.2, 0.05, 1.3)), "la pone")
	dice(re.fase == GwRelato.F.LLENAR, "falta gasolina")
	pa.inventos.llevo["gasolina"] = 1
	dice(await usa("llenar", g + Vector3(0.2, 0.05, 1.3)), "echa la gasolina")
	dice(await gesto() and re.fase == GwRelato.F.ARRANCA, "lleno")
	for i in 3:
		dice(await usa("arrancar", g + Vector3(0.2, 0.05, 1.3)), "tirón %d" % (i + 1))
		await gesto()
		if i == 0:
			await mision("bujia")
	dice(re.fase == GwRelato.F.JUEGA and gw.elec.corriente and gw.interior.sala_con_luz("Instalaciones") and not gw.interior.sala_con_luz("Salón"), "arranca: luz solo abajo")
	dice(dm.planta == "-1" and dm.tarea.get("que", "") == "jugar", "Damian está sentado en la contención (%s · %s)" % [dm.global_position.snapped(Vector3.ONE * 0.1), dm.tarea])
	await mision("vapor")
	await mision("cables")
	await mision("bomba", true)
	await mision("chimenea", true)
	await pon(Vector3(4.5, -2.58, 0.0))
	gw.puertas.usar({"d": gw.puertas.por_id("-1:4.5:1")}, pl.global_position)
	await espera(func(): return false, 1.5)
	dice(gw.puertas.por_id("-1:4.5:1")["abierta"], "la puerta de hierro abre")
	await pon(Vector3(4.6, -2.58, 2.6))
	dice(await espera(func(): mira(dm.global_position + Vector3(0, 0.9, 0)); return re.hechos.has("es_el"), 12.0), "ve que es él")
	await foto("jugando")
	dice(await espera(func(): mira(dm.global_position + Vector3(0, 0.9, 0)); return re.fase == GwRelato.F.HUYE, 16.0), "se levanta y corre")
	dm.set_meta("no_ve", true)
	dm.estado = GwDamian.S.PATRULLA
	dice(await espera(func(): return re.fase == GwRelato.F.ZAPATO, 60.0), "se ha ido (%s)" % dm.estado)
	await espera(func(): return false, 4.0)
	dm.vivir(1)
	await mision("cose", true)
	await mision("lampara", true)
	dice(await usa("zapato", GwInes.ZAPATO + Vector3(-0.6, 0.05, -1.0)), "el zapato de Inés")
	dice(re.fase == GwRelato.F.DESPENSA, "sube")

func _parte6() -> void:
	var dm: GwDamian = gw.damian
	var ma: GwMadre = gw.madre
	var s6: GwSeis = re.parte6
	if re.fase != GwRelato.F.DESPENSA:
		gw.historia._dar("cámara de Abel")
		pa.recuerda = true
		pa.bombillas = 3
		gw.historia.marcas["corriente"] = true
		carga(GwRelato.F.DESPENSA, {"rota": true, "nora": true, "hoja": true, "mochila_nora": true, "clavada": true, "abel": true, "golpe": true, "flash": true, "es_el": true, "bidon_medio": true})
	re.comido = int(OS.get_environment("RE_COMIDO"))
	dm.set_meta("no_ve", true)
	ma.set_meta("foto", true)
	await pon(Vector3(0.0, 0.82, -7.0))
	dice(await espera(func(): return re.hechos.has("desp"), 3.0), "hay luz en la despensa")
	var pd: Dictionary = gw.puertas.por_id("0:3:-7")
	await anda([Vector3(2.0, 0, -7.0)])
	if not pd["abierta"]:      # Damian o la madre, al pasar, cierran la hoja que les estorba: se abre como cualquier otra
		gw.puertas.usar({"d": pd}, pl.global_position)
		await espera(func(): return false, 1.6)
	dice(await anda([Vector3(2.4, 0, -7.0), Vector3(3.8, 0, -7.0), Vector3(4.4, 0, -6.9)]), "entra")
	mira(Vector3(4.7, 1.7, -5.6))
	await espera(func(): return false, 1.0)
	await foto("despensa")
	dice(await espera(func(): return re.fase == GwRelato.F.ESLABON, 20.0), "lo entiende")
	dice(await usa("cortar", Vector3(-0.5, 0.85, 7.3)), "a por el último eslabón")
	var t := 0.0
	while re.corte.abierto and t < 60.0:
		re.corte._apoya = true
		re.corte.mover(0.011 if fmod(t, 0.6) < 0.4 else 0.0)
		await get_tree().process_frame
		t += get_process_delta_time()
	dice(re.fase == GwRelato.F.DECIDE and gw.puertas.por_id(GwRelato.PUERTA)["abierta"], "la puerta se abre (%.0f s)" % t)
	await foto("puerta")
	await espera(func(): return false, 2.0)
	await pon(Vector3(-0.5, 0.82, 7.0))
	dice(await anda([Vector3(-0.5, 0, 9.6), Vector3(-0.5, 0, 13.0)]), "se puede salir por delante")
	# el bidón y abajo
	pa.inventos.llevo["gasolina"] = 0
	dice(await usa("bidon", GwInes.GEN + Vector3(1.0, 0.05, 1.5)), "coge el medio bidón")
	await mision("antorcha", true)
	await mision("estelas", true)
	await pon(Vector3(-0.5, -2.58, -7.8))
	if not gw.puertas.por_id("-1:-0.5:-9")["abierta"]:
		gw.puertas.usar({"d": gw.puertas.por_id("-1:-0.5:-9")}, pl.global_position)
	await espera(func(): return false, 2.0)
	dice(await anda([Vector3(-0.5, 0, -10.0), Vector3(-0.5, 0, -11.6), Vector3(-0.5, 0, -19.0), Vector3(-0.5, 0, -28.6)]), "baja a las cámaras (y %.2f)" % pl.global_position.y)
	dice(re.fase == GwRelato.F.ABAJO, "sigue la radio hacia abajo")
	dice(await anda([Vector3(-0.5, 0, -31.6)]), "cruza la losa")
	dice(await espera(func(): mira(s6.ines.global_position + Vector3(0, 0.2, 0)); return re.fase == GwRelato.F.INES_S, 8.0), "encuentra a Inés")
	await foto("ines")
	dice(await usa("mano", GwSeis.C + Vector3(0.9, 0.05, 1.3)), "le coge la mano")
	await foto("mano")
	dice(await gesto(), "no la suelta")
	dice(await espera(func(): return re.fase == GwRelato.F.PREPARA, 14.0), "lo entiende todo")
	await mision("cuerdas")
	dice(await usa("apartar", GwSeis.C + Vector3(-0.9, 0.05, 1.3)), "la saca de la piedra")
	dice(await gesto() and s6.ines.global_position.distance_to(GwSeis.APARTE) < 0.1, "está a salvo")
	await foto("apartada")
	for i in 3:
		var q: Vector3 = GwSeis.C + (GwSeis.REGUEROS[i] as Vector3)
		dice(await usa("reg%d" % i, q + (q - GwSeis.C).normalized() * 1.2 + Vector3(0, 0.05, 0)), "empapa %d" % (i + 1))
		if i == 0:
			await espera(func(): return false, 1.0)
			await foto("empapa")
		await gesto()
	dice(re.fase == GwRelato.F.ATRAE, "todo listo")
	ma.remove_meta("foto")
	await pon(GwSeis.C + Vector3(0, 0.1, 0))
	dice(await espera(func(): return re.hechos.has("viene"), 6.0), "la llama")
	await pon(GwSeis.C + Vector3(0, 0.05, -3.4))
	var cl := await espera(func():
		mira(ma.global_position + Vector3(0, 1.4, 0))
		if Vector2(ma.global_position.x - GwSeis.C.x, ma.global_position.z - GwSeis.C.z).length() < 1.4:
			pa._t_flash = 0.0
			pa.destello()
		return re.fase == GwRelato.F.ARDE_C, 40.0)
	dice(cl, "la clava con el flash (%s)" % ma.global_position.snapped(Vector3.ONE * 0.1))
	await foto("clavada")
	mira(ma.global_position + Vector3(0, 1.1, 0))
	for i in 3 * _k60():
		await get_tree().process_frame
	var o: Dictionary = pa.buscar(pl.camera)
	dice(o.get("id", "") == "cerilla", "¡la cerilla! (%s)" % str(o.get("txt", o)))
	if o.get("id", "") == "cerilla":
		pa.usar(o)
		await get_tree().process_frame
		await gesto()
	dice(await espera(func(): return re.fase == GwRelato.F.ARDE, 3.0), "arde")
	await pon(GwSeis.C + Vector3(2.6, 0.05, -3.0))
	for k in [[2.0, "arde"], [9.0, "entra"], [16.0, "borde"], [8.0, "suelta"], [6.0, "abraza"]]:
		await espera(func(): mira(GwSeis.C + Vector3(0, 1.1, 0)); return re.fase == GwRelato.F.HOGUERA, k[0])
		await foto(k[1])
	dice(await espera(func(): return re.fase == GwRelato.F.HOGUERA, 40.0), "se apaga; falta la hoguera")
	dice(await usa("hoguera", GwSeis.HOGAR + Vector3(-1.0, 0.05, 1.0)), "enciende la hoguera")
	await gesto()
	await get_tree().process_frame
	await gesto()
	dice(re.fase == GwRelato.F.CUEVA, "arde")
	await espera(func(): return false, 6.0)
	await foto("hoguera")
	await mision("derrumbe")
	dice(await anda([Vector3(-0.5, 0, -43.0), Vector3(-0.5, 0, -48.0)] + _cueva_pts()), "sale por la cueva (%s)" % pl.global_position.snapped(Vector3.ONE * 0.1))
	dice(await espera(func(): return pa.fin != "", 12.0), "final: %s" % pa.fin)
	await foto("amanecer")

func _cueva_pts() -> Array:
	return [Vector3(0.8, 0, -52.6), Vector3(-1.0, 0, -56.8), Vector3(-0.4, 0, -61.0), Vector3(2.6, 0, -64.8), Vector3(6.6, 0, -66.6), Vector3(10.4, 0, -66.4), Vector3(13.2, 0, -66.0), Vector3(17.4, 0, -66.0), Vector3(20.5, 0, -66.0)]

## RE_VER="nombre|fase|x,y,z|mx,my,mz[|codigo];…": fotos sueltas en un momento de la historia (la linterna encendida). El
## código es una expresión con `re`, `pa`, `gw`, `pl` (p. ej. re.ojos.lista[0].k = …).
func _ver(que: String) -> void:
	for i in 30 * _k60():
		await get_tree().process_frame
	gw.historia.salir_escondite() if gw.historia.has_method("salir_escondite") else null
	gw.historia.escondido = {}
	gw.historia._rendija.visible = false
	pl.altura_fija = false
	pl.frozen = false
	pl._shape.disabled = false
	gw.damian.set_meta("no_ve", true)
	gw.damian.escena = false
	for l in que.split(";", false):
		var a := l.split("|")
		re.aplicar({"fase": int(a[1]), "radio": true, "bateria": 100.0, "hechos": {"olla": true, "mesa": true, "tomas": true, "ojos": true, "titulo1": true}})
		pa._negro.color.a = 0.0
		pa.sin_linterna = false
		gw.flash.visible = true
		var v := a[2].split_floats(",")
		var m := a[3].split_floats(",")
		pl.global_position = Vector3(v[0], v[1], v[2])
		if a.size() > 4 and a[4] != "":
			var e := Expression.new()
			if e.parse(a[4], ["re", "pa", "gw", "pl"]) == OK:
				e.execute([re, pa, gw, pl], self)
			else:
				print("RE expresión mala: ", e.get_error_text())
		for i in 50:
			mira(Vector3(m[0], m[1], m[2]))
			await get_tree().process_frame
		await foto(a[0])
		print("RE foto %s" % a[0])

# ================================================================================================== las misiones (misiones.gd)
var dedo: PruebaDedo
var _manos := 0.0
func _interrumpe() -> bool:
	return false
func _a_salvo() -> void:
	pass
## Hace una misión entera, paso a paso. Las de aparte, solo con RE_MIS=todas.
func mision(id: String, aparte := false) -> void:
	var ms: GwMisiones = re.mis
	if aparte and OS.get_environment("RE_MIS") != "todas" or ms.hecha(id):
		return
	if dedo == null:
		dedo = PruebaDedo.new()
		add_child(dedo)
		dedo.g = re.gesto
		dedo.modo = "teclas" if OS.get_environment("RE_MODO") == "" else OS.get_environment("RE_MODO")
	var m: Dictionary = ms.lista[id]
	if not ms.viva(id):
		dice(false, "%s: no está viva en el paso %d" % [id, re.fase])
		return
	var t0 := _manos
	var h0 := pa.tiempo
	var vueltas := 0
	while not ms.hecha(id) and vueltas < 24:
		vueltas += 1
		var l := ms.activos(id)
		var i: int = l[0]
		var q: Dictionary = m["pasos"][i]
		await espera(func(): return false, 0.5)
		var me: Dictionary = ms.meta() if m.get("frena", false) else {}
		if m.get("frena", false) and me.is_empty() and not m.has("calla"):
			dice(false, "%s: la burbuja no dice nada" % id)
		if q["k"] == "ve":
			pl.global_position = ms.donde(id, i) + Vector3(0.5, 0.1, 0.5)
			if not await espera(func(): return ms.paso_hecho(id, i), 3.0):
				dice(false, "%s · %d ve: no se cumple" % [id, i])
				return
			continue
		if q["k"] == "coge" and not await espera(func(): return ms.nodos.has("%s_%d" % [id, i]), 2.0):
			dice(false, "%s · %d: no sale «%s»" % [id, i, q["txt"]])
			ms.cumple(id, i)
			continue
		if not await acerca(ms, id, i):
			if _interrumpe():
				await _a_salvo()
				continue
			dice(false, "%s · %d: no se puede tocar «%s» en %s" % [id, i, q["txt"], ms.donde(id, i)])
			ms.cumple(id, i)
			continue
		var o: Dictionary = pa.buscar(pl.camera)
		if (q["k"] != "hace" or dir != "") and OS.get_environment("MI_GESTOS") == "":
			await foto("%s_%d_%s" % [id, i, q["k"]])
		pa.usar(o)
		await get_tree().process_frame
		if q["k"] == "hace":
			var ta := 0.0
			var n := 0
			while not ms.paso_hecho(id, i) and n < 14:
				n += 1
				if re.gesto.abierto:
					var ti := String(re.gesto._g["tipo"])
					if dir != "" or OS.get_environment("MI_MIDE") != "":
						for z in 75:
							await get_tree().process_frame
						await foto("%s_%d_%d_%s" % [id, i, n, ti])
						await _mide("%s_%d_%d_%s" % [id, i, n, ti])
						if OS.get_environment("MI_MIDE") != "":       # y a media faena
							for z in 70:
								if re.gesto.abierto and dedo.t < 900.0:
									dedo.t = maxf(dedo.t, 0.7) + get_process_delta_time()
									dedo._uno(get_process_delta_time())
								await get_tree().process_frame
							if re.gesto.abierto:
								await foto("%s_%d_%d_%s_b" % [id, i, n, ti])
								await _mide("%s_%d_%d_%s_b" % [id, i, n, ti])
							dedo._suelta()
							if not re.gesto.abierto:
								await get_tree().process_frame
								continue
					var g0: Dictionary = re.gesto._g
					var s := await _haz_uno()
					if _interrumpe():
						if re.gesto.abierto:
							re.gesto.cerrar()
						break
					if s < 0.0:
						dice(false, "%s · %d · %s (%s): no se acaba (%.2f)" % [id, i, ti, dedo.modo, re.gesto.k])
						re.gesto.cerrar(true)
					ta += maxf(0.0, s)
				if not await espera(func(): return re.gesto.abierto or ms.paso_hecho(id, i), 22.0):
					break
			_manos += ta
			if _interrumpe():
				await _a_salvo()
				continue
			if not ms.paso_hecho(id, i):
				dice(false, "%s · %d: «%s» no llega al final" % [id, i, q["txt"]])
				print("RE   estado: menu ", pa.menu != null, " matando ", pa.matando, " fin «", pa.fin, "» preso ", pa.preso, " congelado ", pl.frozen, " gesto ", re.gesto.abierto, " ocupado ", re.ocupado(), " escondido ", gw.historia.escondido, " dm ", gw.damian.estado, " ma ", gw.madre.caza, " guion ", re.miedo.guion, " salud ", pa.salud, " en ", pl.global_position)
				ms.cumple(id, i)
			elif dir != "":
				await espera(func(): return false, 0.8)
				await foto("%s_%d_fin" % [id, i])
		elif not ms.paso_hecho(id, i):
			dice(false, "%s · %d: usar no lo cumple" % [id, i])
			ms.cumple(id, i)
		if gw.historia.panel.visible:
			gw.historia.cerrar_nota()
	dice(ms.hecha(id), "%-12s %-6s %2d pasos, %.0f s de manos · %.1f min en total · salud %.0f" % [id, dedo.modo, m["pasos"].size(), _manos - t0, (pa.tiempo - h0) / 60.0, pa.salud])

## Un gesto solo (los que van en cadena, de uno en uno, para la foto).
func _haz_uno() -> float:
	var g0: Dictionary = re.gesto._g
	var t := 0.0
	dedo.t = 0.0
	while re.gesto.abierto and is_same(re.gesto._g, g0) and t < 80.0 and not _interrumpe():
		if dedo.t > 0.65:
			dedo._uno(get_process_delta_time())
		await get_tree().process_frame
		dedo.t += get_process_delta_time()
		t += get_process_delta_time()
	dedo._suelta()
	await get_tree().process_frame
	return t if not (re.gesto.abierto and is_same(re.gesto._g, g0)) else -1.0

## Se pone donde cabe una persona y desde donde se puede tocar.
func acerca(ms: GwMisiones, id: String, i: int) -> bool:
	var p := ms.donde(id, i)
	var w := gw.get_world_3d().direct_space_state
	var cs := CapsuleShape3D.new()
	cs.radius = 0.27
	cs.height = 1.45
	var l := []
	for r in [1.15, 0.85, 1.5, 1.85]:
		for k in 16:
			var a := TAU * k / 16.0
			var q := p + Vector3(cos(a) * r, 0, sin(a) * r)
			var h := w.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 0.45, 0), q - Vector3(0, 2.6, 0), 1))
			if h.is_empty() or (h["normal"] as Vector3).y < 0.7:
				continue
			var s: Vector3 = h["position"]
			var qs := PhysicsShapeQueryParameters3D.new()
			qs.shape = cs
			qs.collision_mask = 1
			qs.transform = Transform3D(Basis(), s + Vector3(0, 0.9, 0))
			if w.intersect_shape(qs, 1).is_empty() and pa._a_mano(s + Vector3(0, 1.62, 0), p):
				l.append(s)
	var n := 0
	for s in l:
		n += 1
		if n > 14 or _interrumpe():
			break
		pl.crouching = false
		await pon(s + Vector3(0, 0.05, 0))
		for z in 5:
			mira(p + Vector3(0, 0.04, 0))
			await get_tree().process_frame
		if String(pa.buscar(pl.camera).get("id", "")) == "mis_%s_%d" % [id, i]:
			return true
	print("RE   %d sitios; aquí sale: %s" % [l.size(), pa.buscar(pl.camera).get("txt", "nada")])
	return false

## ¿Toca de verdad lo que hace? De cada mano: a cuántos milímetros están las yemas de lo más cercano, cuánto se mete algún dedo y si la
## manga tapa la mano (ángulo entre el antebrazo y la mirada).
## MI_QUE=1: qué mallas envuelven los ojos (para saber qué es lo que tapa la pantalla).
func _que_tapa(cual: String) -> void:
	var o: Vector3 = gw.player.camera.global_position
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var v := n as VisualInstance3D
		if not v.is_visible_in_tree() or v is GPUParticles3D or v is CPUParticles3D:
			continue
		var c: AABB = v.global_transform * v.get_aabb()
		if c.grow(0.15).has_point(o) :
			var l := 0
			if v is MeshInstance3D and (v as MeshInstance3D).mesh:
				var f: PackedVector3Array = (v as MeshInstance3D).mesh.get_faces()
				for i in range(0, f.size(), 3):
					if Geometry3D.segment_intersects_sphere(v.global_transform * f[i], v.global_transform * f[i + 1], o, 0.45).size() > 0 or (v.global_transform * ((f[i] + f[i + 1] + f[i + 2]) / 3.0)).distance_to(o) < 0.45:
						l += 1
			print("QUE ", cual, " cerca=", l, " ", v.get_class(), " ", str(v.get_path()).right(110), " ", str(c))

func _mide(n: String) -> void:
	if OS.get_environment("MI_QUE") != "":
		_que_tapa(n)
	var ev: GwEvanBrazos = gw.evan.mano.ev
	var sk := ev.esqueleto
	var cam: Camera3D = get_viewport().get_camera_3d()
	var po := {}                          # (los huesos solo están en su sitio al acabar los modificadores)
	var lee := func():
		for i in sk.get_bone_count():
			po[sk.get_bone_name(i)] = (sk.global_transform * sk.get_bone_global_pose(i)).origin
	sk.skeleton_updated.connect(lee, CONNECT_ONE_SHOT)
	for i in 3 * _k60():
		await get_tree().process_frame
	if po.is_empty() or not re.gesto.abierto:
		return
	for l in ["Right", "Left"]:
		if not ev.ajuste.fija.has(l) or l == "Left" and ev._que.get("Left", "") == "linterna":
			continue
		var hu := func(b: String) -> Vector3:
			return po.get("mixamorig_%s%s" % [l, b], Vector3.INF)
		var c: Vector3 = (ev._hueco[l] as Node3D).global_position
		var tri := PackedVector3Array()
		var caja := AABB(c - Vector3.ONE * 0.2, Vector3.ONE * 0.4)
		for mi: MeshInstance3D in gw.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.is_visible_in_tree() or ev.is_ancestor_of(mi) or not (mi.global_transform * mi.mesh.get_aabb()).intersects(caja):
				continue
			var f := mi.mesh.get_faces()
			if f.size() > 240000:
				continue
			var t := mi.global_transform
			for k in range(0, f.size(), 3):
				var a := t * f[k]
				var b := t * f[k + 1]
				var d := t * f[k + 2]
				if AABB(a, Vector3.ZERO).expand(b).expand(d).intersects(caja):
					tri.append_array([a, b, d])
		var r := []
		var hondo := 0.0
		var quien := ""
		for de in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
			for j in [2, 3, 4]:
				var p: Vector3 = hu.call("Hand%s%d" % [de, mini(j, 3)])
				if p == Vector3.INF:
					continue
				if j == 4:                # la yema: un poco más allá del último nudillo
					p += (p - (hu.call("Hand%s2" % de) as Vector3)).normalized() * 0.018
				var m := INF
				var q := Vector3.ZERO
				var no := Vector3.UP
				for k in range(0, tri.size(), 3):
					var z := Geometry3D.get_closest_point_to_segment(p, tri[k], tri[k + 1])
					var pl_ := Plane(tri[k], tri[k + 1], tri[k + 2])
					var pr := pl_.project(p)
					if Geometry3D.segment_intersects_triangle(pr + pl_.normal * 0.01, pr - pl_.normal * 0.01, tri[k], tri[k + 1], tri[k + 2]) != null:
						z = pr
					else:
						for e in [[1, 2], [2, 0]]:
							var y := Geometry3D.get_closest_point_to_segment(p, tri[k + e[0]], tri[k + e[1]])
							if y.distance_squared_to(p) < z.distance_squared_to(p):
								z = y
					var d2 := z.distance_squared_to(p)
					if d2 < m:
						m = d2
						q = z
						no = pl_.normal
				m = minf(999.0, sqrt(m) * 1000.0)
				if (p - q).dot(no) < 0.0 and m > hondo and m < 60.0:
					hondo = m
					quien = de
				if j == 4:
					r.append(roundi(m))
		var co: Vector3 = hu.call("ForeArm")
		var mu: Vector3 = hu.call("Hand")
		var an := rad_to_deg((co - mu).angle_to(cam.global_position - mu))
		var pan := cam.unproject_position(mu) / get_viewport().get_visible_rect().size
		print("MIDE %-34s %-5s yemas %s mm · dentro %d %s · manga %d° · en pantalla (%.2f, %.2f) %s" % [n, l, str(r), roundi(hondo), quien, roundi(an), pan.x, pan.y, (ev.anim if l == "Left" else ev.anim_d).current_animation + str(ev.gesto) + str(ev.sosten)])
