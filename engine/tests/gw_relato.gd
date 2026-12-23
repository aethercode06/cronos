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
	for i in 5:
		await get_tree().process_frame
	pa = gw.partida
	pl = gw.player
	re = pa.relato
	if dir != "":
		RenderingServer.render_loop_enabled = false
	pa.dif = 1
	pa._empezar("relato")
	print("RE empieza")
	if OS.get_environment("RE_VER") != "":
		await _ver(OS.get_environment("RE_VER"))
		get_tree().quit()
		return
	await _parte1()
	await _parte2()
	print("RELATO %s" % ("OK" if mal == 0 else "MAL %d" % mal))
	get_tree().quit()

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
		t += 1.0 / 60.0
	return que.call()

func foto(n: String) -> void:
	if dir == "":
		return
	RenderingServer.render_loop_enabled = true
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%02d_%s.jpg" % [dir, _nf, n], 0.9)
	_nf += 1
	RenderingServer.render_loop_enabled = false

func mira(p: Vector3) -> void:
	var v := p - pl.camera.global_position
	pl.set_look(atan2(-v.x, -v.z), asin(clampf(v.normalized().y, -1.0, 1.0)))

## Pone a Evan cerca de algo, lo mira y pulsa USAR.
func usa(id: String, desde: Vector3) -> bool:
	for i in 110:
		await get_tree().process_frame
	pl.global_position = desde
	pl.velocity = Vector3.ZERO
	for i in 12:
		await get_tree().process_frame
	var q: Array = re.puntos().filter(func(o): return o["id"] == id)
	if q.is_empty():
		return false
	mira(q[0]["p"])
	for i in 12:
		await get_tree().process_frame
	var o: Dictionary = pa.buscar(pl.camera)
	if String(o.get("id", "")) != id:
		print("RE en vez de %s sale %s · Evan en %s · %s" % [id, o.get("txt", o.get("k", "")), pl.global_position, q[0]["p"]])
		return false
	await foto(id)
	pa.usar(o)
	for i in 6:
		await get_tree().process_frame
	return true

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
	for i in 40:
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
	pa.salud = 40.0
	await usa("olla", Vector3(7.0, 0.85, -7.3))
	await usa("olla", Vector3(7.0, 0.85, -7.3))
	dice(pa.salud > 80.0 and re.comido == 1, "come de la olla y se cura (%.0f)" % pa.salud)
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
	for i in 60:
		await get_tree().process_frame
	pl.crouching = true
	var f := Vector3(sin(dm.rotation.y + PI), 0, cos(dm.rotation.y + PI))
	pl.global_position = dm.global_position - f * 1.15
	mira(dm.global_position + Vector3(0, 1.0, 0))
	for i in 10:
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
	dice(await usa("segueta", Vector3(8.4, -2.55, -1.3)), "coge la segueta")
	for k in 3:
		pl.global_position = Vector3(-0.5, 0.85, 7.6)
		pa._inv = 1.0
		dice(await usa("cortar", Vector3(-0.5, 0.85, 7.6)), "se pone a cortar (%d)" % (k + 1))
		var t := 0.0
		while re.corte.abierto and t < 80.0:
			re.corte.mover(sin(t * 4.2) * 0.03)
			await get_tree().process_frame
			t += 1.0 / 60.0
			if absf(t - 3.0) < 0.01:
				await foto("corte")
		dice(re.corte.i == mini(k + 1, 2) and t > 6.0, "eslabón %d en %.0f s" % [k + 1, t])
		await espera(func(): return false, 3.0)
	dice(re.fase == GwRelato.F.ROTA, "la hoja se parte")
	await foto("rota")


## RE_VER="nombre|fase|x,y,z|mx,my,mz[|codigo];…": fotos sueltas en un momento de la historia (la linterna encendida). El
## código es una expresión con `re`, `pa`, `gw`, `pl` (p. ej. re.ojos.lista[0].k = …).
func _ver(que: String) -> void:
	for i in 30:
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
