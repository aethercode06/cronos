extends Node3D
class_name GwNoche
## LA PRIMERA NOCHE. TOMÁS. El principio del juego: la misma casa y las mismas reglas, con Tomás, que ha vuelto dormido y
## descalzo y solo quiere salir. Todo lo que pasa tiene su porqué y su orden:
##   llegada → la mesa con su nombre (la puerta se cierra) → no hay salida: la de atrás da a la de delante → suena la
##   campanilla y Damian viene a servir (esconderse) → se va la luz: el sótano y la llave inglesa → el papel de una letra
##   que no conoce → robar la campanilla y llevarse a Damian arriba → la silla vacía ya no está en el comedor → la piedra
##   del oído → subir sordo a los almacenes → la foto: son cinco. Y ella, de espaldas en el rincón.
## Lo que pasa aquí lo hereda la noche de Evan (`herencia`): cómo acabó, si rompió la atadura y lo que dejó en el arcón.
## A ella no se la ve hasta el final. Nada es al azar.

enum F { NO, LLEGADA, MESA, SALIR, SUENA, SERVIR, OSCURO, PAPEL, ROBAR, LLEVAR, PIEDRA, SORDO, FOTO, ELLA, FIN }
const CLAVE := "gw_herencia"
const INICIO := Vector3(-0.5, 0.1, 21.0)
const PUERTA_INST := "-1:-4:5"
const OTRA_INST := "-1:-8.5:1"
const TRASERAS := ["0:12:-12", "0:9:-15", "0:-0.5:-9"]
const TARJETAS := [["TOMÁS", Vector3(7.5, 1.578, 5.78), 0.0], ["NORA", Vector3(6.0, 1.578, 5.2), PI], ["ABEL", Vector3(7.5, 1.578, 5.2), PI], ["EVAN", Vector3(9.0, 1.578, 5.2), PI], ["", Vector3(6.0, 1.578, 5.78), 0.0]]
## Golpear una tubería con la llave: suena por la otra punta de la casa.
const TUBOS := [[Vector3(-4.35, 1.3, -1.45), Vector3(9.9, 5.0, -0.2), "arriba"], [Vector3(-11.2, -1.5, 6.4), Vector3(-4.3, 1.2, -1.4), "en la primera planta"], [Vector3(-9.9, 4.95, -1.95), Vector3(8.5, 1.4, 1.0), "abajo"], [Vector3(5.6, 4.95, -5.35), Vector3(-9.0, 1.4, 8.0), "abajo"]]

const PASOS := {
	F.LLEGADA: ["Entra. La puerta está abierta y hay luz", "No recuerdo haber venido. Me acosté en mi cama.", "«Fuera no hay nada más que árboles».", "«Subo los escalones y entro».", "0", "Vestíbulo y escalera principal"],
	F.MESA: ["Alguien ha puesto la mesa. Mira de quién es", "Huele a cena. Llevo semanas con hambre.", "«La luz viene del comedor, a la derecha del vestíbulo».", "«Hay una tarjeta delante de cada plato».", "0", "Comedor"],
	F.SALIR: ["La puerta se ha cerrado. Busca otra salida", "Nadie la ha tocado.", "«En la parte de atrás hay un lavadero, pasada la cocina. Tiene que dar fuera».", "«Vestíbulo, antecocina, cocina, lavadero. Dos puertas que dan al patio».", "0", "Lavadero"],
	F.SUENA: ["Viene alguien. Escóndete", "Ha sonado una campanilla en el comedor vacío. Y ahora hay pasos en la escalera del sótano.", "«Un armario, una cortina, debajo de algo. Lo que tenga más cerca».", "«Hay un armario bajo la escalera del vestíbulo y otro en el guardarropa».", "0", "Guardarropa"],
	F.SERVIR: ["No hagas ruido", "Está poniendo la mesa.", "«Si no me muevo, no me ve».", "«Espero a que se vaya».", "", ""],
	F.OSCURO: ["Se ha ido la luz. El cuadro estará en el sótano", "A oscuras no voy a encontrar por dónde salir. Y arreglar cosas sé.", "«La puerta del sótano está al lado de la antecocina».", "«Abajo, pasillo a la izquierda, la sala de las máquinas. Si está cerrada, tengo la llave inglesa».", "-1", "Instalaciones"],
	F.PAPEL: ["Hay un papel clavado junto al cuadro", "Pone mi nombre.", "«Al lado de la palanca».", "«Lo leo».", "-1", "Instalaciones"],
	F.ROBAR: ["Coge la campanilla de la mesa del comedor", "El papel lo dice: él solo se aleja del sótano cuando suena.", "«En el comedor, al lado del plato de la cabecera».", "«Subo, entro en el comedor y la cojo sin que me vea».", "0", "Comedor"],
	F.LLEVAR: ["Llévalo lejos del sótano: toca la campanilla en la planta de arriba", "Está abajo, trabajando, delante de lo que tengo que tocar.", "«Subo por la escalera del vestíbulo. Cuanto más lejos, mejor».", "«Arriba, la toco y me escondo. O bajo por donde él no suba».", "1", "Pasillo de la segunda planta"],
	F.PIEDRA: ["Baja al almacén del sótano. La piedra negra", "Ahora no hay nadie abajo. Eso creo.", "«El almacén está en el pasillo del sótano, frente a la escalera».", "«Una piedra mojada, contra la pared. Pongo la mano».", "-1", "Almacén"],
	F.SORDO: ["Sube a los almacenes, en la tercera planta, y cierra por dentro", "No oigo nada. Nada. Si se acerca, lo noto en el suelo.", "«Escalera del vestíbulo, segunda planta, y la escalera estrecha del fondo».", "«Tercera planta, la puerta del este. Si vibra el suelo, me paro y miro».", "2", "Almacenes"],
	F.FOTO: ["Hay una foto encima del banco", "La cámara de Abel la sacó la noche de la cena. ¿Quién la ha dejado aquí?", "«Encima del banco de trabajo».", "«La miro».", "2", "Almacenes"],
	F.ELLA: ["", "", "", "", "", ""],
}
const PAPEL := "«Tomás: sé que esto lo vas a leer tú, porque eres el único que arreglaría la luz antes de pedir ayuda.\n\nNo sabes quién soy. Da igual.\n\nLo que vive aquí está atado al cuerpo de esa mujer por cinco cosas que ella le dio. Si otro entrega lo mismo, el nudo se suelta. La primera fue el oído. La piedra está en el almacén, aquí al lado: negra y siempre mojada. Pones la mano y no la quitas. Puedes quitarla cuando quieras.\n\nÉl trabaja aquí abajo. Solo se aleja cuando suena la campanilla de la mesa.\n\nNo comas más. Y perdóname por pedírtelo a ti. Es que tú siempre llegas.»"

var juego: Node3D
var partida: GwPartida
var activa := false
var fase: int = F.NO
var t := 0.0
var vueltas := 0
var leidas := 0
var _leidas_t := {}
var fin := ""                # libre | atrapado | mesa
var rito: GwRito
var foto_n: Node3D
var _papel_n: Node3D
var _tarjetas: Array = []
var _tuerca := -1.0
var _llave: Node3D
var _t_golpe := 0.0
var _sub := 0
var _t_vuelta := 0.0
var _t_fuera := 0.0
var _fig_t := -1.0
var _cuello := 0.0
var _hueso := -1
var _esq: Skeleton3D
var _t_tubo := 0.0
var _rng := RandomNumberGenerator.new()

static func herencia() -> Dictionary:
	var d: Dictionary = Aether.save.get_value(CLAVE, {})
	# partidas de antes de esta historia: Tomás cumplió
	return d if not d.is_empty() else {"fin": "libre", "oido": true, "cosas": {}, "campanilla": false, "vieja": true}

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	if not GwPartida.VIEJA:
		return
	_rng.randomize()
	rito = GwRito.new()
	add_child(rito)
	rito.construir(j, p, "oido", Vector3(-10.6, -2.6, 0.05), 0.4)
	rito.acabado.connect(_rito_acaba)
	rito.al_pasar = func(k: float): partida.oye = 1.0 - smoothstep(0.45, 0.97, k)
	for x in TARJETAS:
		_tarjetas.append(_tarjeta(String(x[0]), x[1], float(x[2])))
	_mostrar(false)

func _tarjeta(txt: String, p: Vector3, yaw: float) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.global_position = p
	n.rotation.y = yaw
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.66, 0.6, 0.48)
	m.roughness = 0.95
	for s in [1.0, -1.0]:
		var h := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.13, 0.062, 0.0016)
		h.mesh = b
		h.material_override = m
		h.position = Vector3(0, 0.028, 0.013 * s)
		h.rotation.x = -0.42 * s
		h.visibility_range_end = 12.0
		n.add_child(h)
	if txt != "":
		var l := Label3D.new()
		l.text = txt
		l.font_size = 48
		l.pixel_size = 0.00062
		l.modulate = Color(0.2, 0.07, 0.05)
		l.outline_size = 0
		l.shaded = true
		l.position = Vector3(0, 0.028, 0.0152)
		l.rotation.x = -0.42
		l.visibility_range_end = 5.0
		n.add_child(l)
	return n

func _mostrar(si: bool) -> void:
	for n in _tarjetas:
		(n as Node3D).visible = si
	if rito == null:
		return
	rito.visible = si
	for c in rito.find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).disabled = not si

# ================================================================================================== empezar y continuar
## Lo que hace distinta la casa la primera noche.
func montar() -> void:
	activa = true
	partida.actor = "TOMÁS"
	_mostrar(true)
	var h: GwHistoria = juego.historia
	for ob in h.objetos:
		(ob["nodo"] as Node3D).visible = false
	if juego.get("_figura") != null and juego._figura:
		juego._figura.visible = false
		juego._luz_figura.visible = false
		juego._t_figura = 99999.0
	for id in [PUERTA_INST]:
		var d: Dictionary = juego.puertas.por_id(id)
		if not d.is_empty():
			if d["abierta"]:
				juego.puertas._poner(d, 0.0)
				d["abierta"] = false
			d["tuerca"] = true
	var o: Dictionary = juego.puertas.por_id(OTRA_INST)
	if not o.is_empty():
		juego.puertas._poner(o, 0.0)
		o["abierta"] = false
		o["atrancada"] = true
	# el papel de Inés, junto al cuadro
	if not juego.elec.cuadro.is_empty():
		var cp: Vector3 = juego.elec.cuadro["pos"]
		if is_instance_valid(_papel_n):
			_papel_n.queue_free()
		_papel_n = partida.lugares._pon("greywood/hogar/carta_abierta", cp + Vector3(0, 0, 0), 0.0, 0.0, self)
		_papel_n.visible = false
	if juego.madre:
		juego.madre.visible = false
	# solo la luz que lleva a la mesa
	for cid in juego.elec.circuitos:
		var si: bool = String(cid) in ["0|Vestíbulo y escalera principal", "0|Comedor", "0|Antecocina"]
		juego.elec.circuitos[cid]["on"] = si
		juego.interior.circ_on[cid] = si
	for it in juego.elec.interruptores:
		juego.elec._poner_palanca(it, false)
	juego.interior.aplicar_estado()
	partida.silla.fija = true
	if juego.damian:
		juego.damian.descansar(99999.0)
		juego.damian.planta_fija = ""

func empezar() -> void:
	montar()
	partida.hambre.h = 34.0
	var d: Dictionary = juego.puertas.por_id("0:-0.5:9")
	if not d["abierta"]:
		juego.puertas.abrir(d, true, Vector3(-0.5, 1, 14))
	juego._t_bienvenida = 0.0       # el portazo lo lleva esta noche
	juego.flash.visible = false
	var pl: AetherPlayerFP = juego.player
	pl.global_position = INICIO
	pl.set_look(0.0, 0.04)
	partida._punto = {}
	_a(F.LLEGADA)
	juego.aviso("Llueve. Estás de pie, descalzo, delante de una casa. Te acostaste en tu cama.")
	partida.titulo("LA PRIMERA NOCHE", "TOMÁS")

func _a(f: int) -> void:
	fase = f
	t = 0.0
	_sub = partida.campanilla.toques if f == F.LLEVAR else 0
	partida._obj = "-"
	partida.guardar()

func frase() -> String:
	return String(info()[0])

func info() -> Array:
	if fase == F.SORDO and not rito.roto:
		return ["Sube a los almacenes, en la tercera planta, y cierra por dentro", "He quitado la mano. Lo sabe, y ya vuelve.", "«Escalera del vestíbulo, segunda planta, y la escalera estrecha del fondo».", "«Tercera planta, la puerta del este».", "2", "Almacenes"]
	return PASOS.get(fase, ["", "", "", "", "", ""])

# ================================================================================================== lo que se toca
func puntos() -> Array:
	if not activa:
		return []
	var r := []
	if fase <= F.ROBAR:
		for i in TARJETAS.size():
			r.append({"k": "tarjeta", "i": i, "p": (TARJETAS[i][1] as Vector3) + Vector3(0, 0.05, 0), "r": 2.4, "peso": 0.62 if _leidas_t.has(i) else 0.36, "txt": "LEER LA TARJETA"})
	if fase == F.PAPEL and _papel_n:
		r.append({"k": "papel_ines", "p": _papel_n.global_position, "r": 2.0, "peso": 0.3, "txt": "LEER"})
	if fase >= F.ROBAR and fase < F.SORDO:
		r += rito.puntos()
	if fase == F.FOTO and foto_n and foto_n.visible:
		r.append({"k": "foto_tomas", "p": foto_n.global_position + Vector3(0, 0.04, 0), "r": 2.0, "peso": 0.3, "txt": "MIRAR LA FOTO"})
	if fase in [F.PAPEL, F.ROBAR, F.LLEVAR, F.PIEDRA] and _t_tubo <= 0.0:
		for x in TUBOS:
			r.append({"k": "tubo", "x": x, "p": x[0], "r": 1.7, "peso": 0.9, "txt": "GOLPEAR LA TUBERÍA"})
	return r

func usar(o: Dictionary) -> void:
	match String(o["k"]):
		"tarjeta":
			leidas += 1
			_leidas_t[int(o["i"])] = true
			var i := int(o["i"])
			juego.aviso(["TOMÁS. Es mi plato. Está caliente.", "NORA.", "ABEL.", "EVAN.", "En esta no pone nada. Pero la silla está arrimada, y el plato, servido."][i])
			ZarekSonido.en(juego, "pagina", o["p"], -10.0, 6.0)
			if i == 0 and fase == F.MESA:
				_sub = 1
		"papel_ines":
			juego.historia.nota_extra("papel_ines", "Una letra que no conozco", PAPEL)
			partida.campanilla.consejo_robar()
			_a(F.ROBAR)
		"foto_tomas":
			foto_n.visible = false
			partida.foto.ver(load(GwFoto.CENA) if ResourceLoader.exists(GwFoto.CENA) else null, [
				"La noche de la tormenta. Nora, Abel, Evan, yo…",
				"Uno, dos, tres, cuatro.",
				"Cinco.",
				"Me estoy riendo de algo que ha dicho ella. A esa chica no la conozco."], func(): _a(F.ELLA))
		"tubo":
			var x: Array = o["x"]
			_t_tubo = 14.0
			ZarekSonido.en(juego, "impacto_metal", x[0], -2.0, 14.0, 1.2)
			partida.vibrar(60, 0.5)
			get_tree().create_timer(0.35, false).timeout.connect(func():
				for k in 3:
					get_tree().create_timer(k * 0.4, false).timeout.connect(func(): ZarekSonido.en(juego, "impacto_metal", x[1], 4.0, 40.0, 0.8))
				if juego.damian and juego.damian.visible:
					juego.damian.atraer(x[1]))
			partida.consejo("tubo", "El golpe viaja por la tubería y suena %s. Si te ha oído, irá allí." % x[2])

## La puerta de las máquinas tiene un cierre de tuerca (puertas.gd).
func desmontar(d: Dictionary) -> void:
	if _tuerca >= 0.0:
		return
	_tuerca = 0.0
	_t_golpe = 0.0
	juego.aviso("Dos tuercas y sale. Hará ruido.")

# ================================================================================================== cada fotograma
func tick(delta: float) -> void:
	if not activa or fase in [F.NO, F.FIN]:
		return
	t += delta
	_t_tubo = maxf(0.0, _t_tubo - delta)
	_t_vuelta = maxf(0.0, _t_vuelta - delta)
	if OS.get_environment("GW_VER_NOCHE") != "" and int(t * 2.0) != int((t - delta) * 2.0) and juego.damian:
		var dq: GwDamian = juego.damian
		print("  noche %s %.1f sub %d · Damian %s en %s tarea %s" % [F.keys()[fase], t, _sub, GwDamian.S.keys()[dq.estado], dq.global_position.snapped(Vector3.ONE * 0.1), dq.tarea])
	var pl: AetherPlayerFP = juego.player
	var p := pl.global_position
	var dm: GwDamian = juego.damian
	var sala: String = juego.lbl_sala.text.get_slice(" · ", 0)
	_bucle(pl, sala)
	_tuerca_tick(delta, p)
	match fase:
		F.LLEGADA:
			if juego._dentro and not sala.begins_with("Porche") and p.z < 8.2:
				_a(F.MESA)
		F.MESA:
			# al leer su nombre, al comer o tras un rato mirando la mesa, la puerta se cierra
			if sala == "Comedor":
				_t_fuera += delta
			if _sub == 1 or partida.hambre.comido > 0 or _t_fuera > 22.0:
				_sub = 2
				if t < 900.0:
					t = 1000.0
			if _sub == 2 and t > 1003.0:
				_cerrar_principal()
				_a(F.SALIR)
		F.SALIR:
			# después de dar la vuelta (o al rato de probar), la campanilla
			if (vueltas >= 1 and _t_vuelta < 24.0 and _t_vuelta > 0.0) or t > 100.0:
				if sala != "Comedor" and not partida.preso:
					partida.campanilla.suena_sin_nadie()
					partida.vibrar(120, 0.6)
					_a(F.SUENA)
		F.SUENA:
			if _sub == 0 and t > 2.6 and dm:
				_sub = 1
				dm._t_descanso = 0.0
				dm.aparecer("-1")
				dm.global_position = dm.punto(2, 0.0) if juego.player.global_position.distance_to(dm.punto(2, 0.0)) > 5.0 else dm.global_position
				dm.planta_fija = "0"
				dm.llamar(GwCampanilla.MESA + Vector3(0.2, -0.77, 1.65))
			if _sub == 1 and dm and (not dm.tarea.is_empty() or t > 45.0):
				_a(F.SERVIR)
		F.SERVIR:
			# termina de poner la mesa y se queda quieto, mirando hacia donde estás
			if dm and not dm.tarea.is_empty() and String(dm.tarea["que"]) == "servir" and float(dm.tarea["t"]) < 7.0:
				if _sub == 0:
					_sub = 1
					if juego.ambiente:
						juego.ambiente.callar(6.5)
				dm.mira_a = p
				dm.tarea["golpe"] = 2.0
				dm._animar("idle", 0.5)
			elif _sub >= 1 or t > 60.0:
				if dm:
					dm.mira_a = Vector3.INF
				if _sub != 2:
					_sub = 2
					t = 0.0
				elif t > 11.0:
					_apagon()
					_a(F.OSCURO)
		F.OSCURO:
			if juego.elec.corriente and t > 1.0:
				_poner_papel()
				_a(F.PAPEL)
		F.ROBAR:
			if partida.campanilla.mia:
				if dm:
					dm.planta_fija = "-1"
					if dm.estado == GwDamian.S.DORMIDO:
						dm.descansar(0.0)
						dm.aparecer("-1")
					elif dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE]:
						dm.atraer(Vector3(-6.5, -2.55, -4.0))
				_a(F.LLEVAR)
		F.LLEVAR:
			if dm and dm.estado == GwDamian.S.DORMIDO and dm._t_descanso <= 0.0:
				dm.aparecer("-1")
			if partida.campanilla.toques > _sub and p.y > 3.6:
				if dm:
					dm.planta_fija = "1"
				_a(F.PIEDRA)
			elif partida.campanilla.toques > _sub:
				_sub = partida.campanilla.toques
				juego.aviso("Aquí no basta: vuelve abajo enseguida. Tiene que ser en la planta de arriba.")
		F.PIEDRA:
			_silla_tick(p)
			# no quiso (o no pudo) y se va: tampoco pasa nada. Eso es lo malo
			if int(rito.get_meta("no", 0)) > 0 and p.distance_to(rito.p) > 7.0 and not rito.activo:
				_empieza_sordo(dm)
		F.SORDO:
			_sordo_tick(p, dm)
		F.FOTO:
			if t > 2.0 and dm and dm.visible and not partida.preso and dm.estado != GwDamian.S.PERSIGUE:
				dm.descansar(9999.0)
		F.ELLA:
			_ella_tick(delta, pl)

func _cerrar_principal() -> void:
	var d: Dictionary = juego.puertas.por_id("0:-0.5:9")
	if d["abierta"]:
		juego.puertas.abrir(d, false)
	d["atrancada"] = true
	var c: Vector3 = juego.puertas.centro(d)
	ZarekSonido.en(juego, "portazo", c, 6.0, 50.0, 0.85)
	partida.vibrar(220, 0.8)
	juego.player.shake(1.5)
	if juego.ambiente:
		juego.ambiente.callar(4.0)

## Salir por detrás es entrar por delante. Y alejarse por el bosque, volver al camino.
func _bucle(pl: AetherPlayerFP, sala: String) -> void:
	var p := pl.global_position
	if fase == F.LLEGADA:
		if p.z > 42.0 or absf(p.x) > 26.0 or p.z < -4.0:
			_salta(INICIO, 0.0)
			juego.aviso("El camino gira solo. Otra vez la casa." if vueltas == 0 else "Otra vez.")
		return
	if fase < F.SALIR or fase >= F.SORDO or partida.preso:
		return
	var fuera: bool = p.y > -0.6 and p.y < 3.0 and (p.z < -9.75 and p.x < 5.8 or p.z < -15.5 or p.x > 12.5 and p.z < -9.2 or p.x > 13.7 or p.x < -15.8 or p.z > 11.9)
	if fuera:
		vueltas += 1
		_salta(Vector3(-0.5, 0.82, 7.7), 0.0)
		_t_vuelta = 30.0
		juego.aviso(["He salido por detrás. Y he entrado por delante.", "Otra vez el vestíbulo.", "No hay fuera."][mini(vueltas - 1, 2)])

func _salta(q: Vector3, yaw: float) -> void:
	var pl: AetherPlayerFP = juego.player
	var n: ColorRect = partida._negro
	n.color.a = 1.0
	pl.global_position = q
	pl.set_look(yaw, pl.head.rotation.x)
	create_tween().tween_property(n, "color:a", 0.0, 0.55)
	if fase != F.LLEGADA:
		ZarekSonido.en(juego, "puerta_cerrar", q + Vector3(0, 1.0, 1.4), 0.0, 20.0, 0.8)

func _tuerca_tick(delta: float, p: Vector3) -> void:
	if _tuerca < 0.0:
		return
	var d: Dictionary = juego.puertas.por_id(PUERTA_INST)
	var c: Vector3 = juego.puertas.centro(d)
	if Vector2(p.x - c.x, p.z - c.z).length() > 2.3:
		_tuerca = -1.0
		if _llave:
			_llave.visible = false
		juego.aviso("Lo dejas a medias.")
		return
	_tuerca += delta
	_t_golpe -= delta
	if _t_golpe <= 0.0:
		_t_golpe = 0.85
		if _llave == null and ResourceLoader.exists("res://greywood/objetos/llave_inglesa.glb"):
			_llave = (load("res://greywood/objetos/llave_inglesa.glb") as PackedScene).instantiate()
			add_child(_llave)
		if _llave:
			# en la tuerca del cierre, de tu lado
			var nn := Vector3(float(d["n"][0]), 0, float(d["n"][1]))
			var lado := 1.0 if (p - c).dot(nn) > 0.0 else -1.0
			var u := Vector3(float(d["u"][0]), 0, float(d["u"][1]))
			_llave.visible = true
			_llave.global_basis = Basis(u, Vector3.UP, u.cross(Vector3.UP)).rotated(nn, 0.9)
			_llave.global_position = c + nn * lado * 0.09 + u * float(d["w"]) * 0.36 + Vector3(0, -0.05, 0)
			var b0 := _llave.global_basis
			create_tween().tween_method(func(a: float): _llave.global_basis = b0.rotated(nn, a), 0.0, -0.95 * lado, 0.7).set_trans(Tween.TRANS_SINE)
		ZarekSonido.en(juego, "gw_clac", c, -2.0, 18.0, _rng.randf_range(0.6, 0.8))
		partida.vibrar(40, 0.4)
		if juego.damian:
			juego.damian.oir(c, 9.0)
	if _tuerca > 4.4:
		_tuerca = -1.0
		if _llave:
			_llave.visible = false
		d.erase("tuerca")
		ZarekSonido.en(juego, "impacto_metal", c - Vector3(0, 1.0, 0), 0.0, 18.0)
		juego.puertas.abrir(d, true, p)

func _apagon() -> void:
	if juego.elec.corriente:
		juego.elec.pulsar_general()
	partida.vibrar(200, 0.6)
	juego.aviso("Se va la luz. Toda.")

func _poner_papel() -> void:
	if _papel_n == null:
		return
	var c: Vector3 = juego.elec.cuadro["pos"]
	# clavado en la pared, al lado de la palanca, a la altura de los ojos
	var sp := juego.get_world_3d().direct_space_state
	var mejor := {}
	for k in 16:
		var dd := Vector3(sin(k * TAU / 16.0), 0, cos(k * TAU / 16.0))
		var o := c + dd * 0.05 + Vector3(0, 0.15, 0)
		var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(o - dd * 0.6, o + dd * 1.2, GwOido.CAPA))
		if not r.is_empty() and (mejor.is_empty() or c.distance_to(r["position"]) < c.distance_to(mejor["position"])):
			mejor = r
	if not mejor.is_empty():
		var n: Vector3 = mejor["normal"]
		var u := Vector3.UP.cross(n).normalized()
		_papel_n.global_position = (mejor["position"] as Vector3) + u * 0.55 + n * 0.03
		_papel_n.global_basis = Basis(u, n, u.cross(n))
	else:
		_papel_n.global_position = c + Vector3(0.4, 0, 0)
	_papel_n.visible = true

# ---- la silla vacía baja contigo
func _silla_tick(p: Vector3) -> void:
	var si: GwSilla = partida.silla
	if _sub == 0 and p.y < 4.0 and p.y > 2.0:
		# bajando la escalera: al pie, de cara
		var q := Vector3(-0.6, 0.8, 1.6)
		if not si.se_ve(q):
			si.poner(q, Vector3(-3.0, 0.8, 2.0))
			_sub = 1
			if juego.ambiente:
				juego.ambiente.callar(14.0)
	elif _sub <= 1 and p.y < -1.0:
		var q := Vector3(-9.4, -2.6, -4.6)
		if not si.se_ve(q):
			si.poner(q, rito.p)
			_sub = 2
			if juego.ambiente:
				juego.ambiente.callar(22.0)
	elif _sub == 2 and p.distance_to(rito.p) < 3.2 and not si.se_ve(rito.p + Vector3(1.5, 0, -1.35)) and not rito.activo:
		_sub = 3
		si.poner(rito.p + Vector3(1.5, 0, -1.35), rito.p)

func _rito_acaba(bien: bool) -> void:
	if not activa:
		return
	var dm: GwDamian = juego.damian
	if bien:
		partida.sordo = true
		juego.aviso("No duele. Es como cuando se va la nevera y te das cuenta de que sonaba.")
		get_tree().create_timer(6.0, false).timeout.connect(func():
			if fase == F.SORDO:
				juego.aviso("Hay letras nuevas en la piedra, con la misma mano: «Arriba. Almacenes, tercera planta. Cierra»."))
	else:
		partida.oye = 1.0
		juego.aviso("Quitas la mano. Sigues oyendo el agua, y ahora también algo que se ríe muy bajito. Si te vas, ya no habrá otra vez.")
		rito.set_meta("no", int(rito.get_meta("no", 0)) + 1)
		return
	_empieza_sordo(dm)

func _empieza_sordo(dm: GwDamian) -> void:
	partida.silla.volver()
	if juego.elec.corriente:
		juego.elec.pulsar_general()
		juego.elec.aviso("")
	if dm:
		dm.planta_fija = "0"
		dm._t_descanso = 0.0
		dm.fuera_modo = ""
		if dm.estado == GwDamian.S.DORMIDO or dm.planta != "0":
			dm.aparecer("0")
	_a(F.SORDO)

func _sordo_tick(p: Vector3, dm: GwDamian) -> void:
	if dm and dm.estado == GwDamian.S.DORMIDO and dm._t_descanso <= 0.0:
		dm.aparecer("0")
	# te sigue de planta en planta, sin saber dónde estás
	if dm and p.y > 3.6 and dm.planta_fija == "0" and t > 20.0:
		dm.planta_fija = "1"
	if partida.refugio.dentro():
		var d: Dictionary = juego.puertas.por_id(GwRefugio.PUERTA)
		if _sub == 0:
			_sub = 1
			t = 0.0
			_poner_foto()
		if not d["abierta"] or t > 9.0:
			if d["abierta"]:
				juego.puertas.abrir(d, false)
			d["atrancada"] = true
			partida.vibrar(80, 0.5)
			_a(F.FOTO)

func _poner_foto() -> void:
	if foto_n:
		foto_n.visible = true
		return
	foto_n = Node3D.new()
	add_child(foto_n)
	foto_n.global_position = GwRefugio.BANCO + Vector3(0.15, 0.855, -0.12)
	var h := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.12, 0.002, 0.108)
	h.mesh = b
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.69, 0.6)
	h.material_override = m
	foto_n.add_child(h)
	if ResourceLoader.exists(GwFoto.CENA):
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.108, 0.081)
		q.mesh = qm
		var mt := StandardMaterial3D.new()
		mt.albedo_texture = load(GwFoto.CENA)
		q.material_override = mt
		q.rotation.x = -PI / 2
		q.position = Vector3(0, 0.0018, -0.007)
		foto_n.add_child(q)
	foto_n.rotation.y = PI + 0.25
	partida.lugares._pon("zarek/objetos/s_polaroid", GwRefugio.BANCO + Vector3(0.42, 0.85, 0.02), PI - 0.4, 0.13, foto_n)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.72, 0.42)
	l.light_energy = 0.9
	l.omni_range = 3.4
	l.position = Vector3(0, 0.6, 0)
	l.shadow_enabled = false
	foto_n.add_child(l)

# ---- ella: de espaldas en el rincón. Gira la cabeza sin mover el cuerpo.
func _ella_tick(delta: float, pl: AetherPlayerFP) -> void:
	var fig: Node3D = partida.foto._fig
	if _sub == 0:
		_sub = 1
		var mejor := Vector3.INF
		var md := 0.0
		for q in [Vector3(3.75, 7.92, -7.2), Vector3(4.1, 7.92, -6.6), Vector3(7.3, 7.92, -7.6), Vector3(10.4, 7.92, -7.2), Vector3(4.0, 7.92, -5.0), Vector3(12.2, 7.92, -6.4)]:
			var d := pl.global_position.distance_to(q)
			var libre := true
			for alto in [1.5, 0.9]:
				for lado in [-0.25, 0.25]:
					var w: Vector3 = (q - pl.global_position).normalized().cross(Vector3.UP) * lado
					libre = libre and juego.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pl.camera.global_position, q + w + Vector3(0, alto, 0), 1 | 8)).is_empty()
			if d > md and d > 3.0 and libre:
				md = d
				mejor = q
		if mejor == Vector3.INF:
			mejor = Vector3(4.0, 7.92, -5.0)
		fig.global_position = mejor
		# de cara a la pared
		var c := Vector3(8.0, 0, -5.5) - Vector3(mejor.x, 0, mejor.z)
		fig.rotation.y = atan2(-c.x, -c.z)
		fig.visible = true
		_esq = null
		for s in fig.find_children("*", "Skeleton3D", true, false):
			_esq = s
		_hueso = _esq.find_bone("neck") if _esq else -1
		_cuello = 0.0
		if juego.ambiente:
			juego.ambiente.callar(60.0)
		juego.falla_linterna = 0.7
	partida.ella_cerca = move_toward(partida.ella_cerca, 1.0, delta * 0.35)
	var ve: bool = partida.foto._visible_en_camara(fig.global_position + Vector3(0, 1.5, 0), 14.0)
	if ve and _fig_t < 0.0:
		_fig_t = 0.0
		if juego.evan:
			juego.evan.asustar(1.0)
		partida.vibrar(200, 0.8)
	elif _fig_t < 0.0 and t > 26.0:
		_fig_t = 0.0                  # si no se vuelve, la nota detrás
		partida.memoria.mirar(fig.global_position + Vector3(0, 1.5, 0), 2.2)
	if _fig_t < 0.0:
		return
	_fig_t += delta
	# un segundo quieta, y la cabeza empieza a girar, a tirones
	var k := clampf((_fig_t - 1.6) / 4.2, 0.0, 1.0)
	var pasos := floorf(k * 9.0) / 9.0
	var antes := _cuello
	_cuello = move_toward(_cuello, pasos * PI, delta * 3.4)
	if _cuello > antes and absf(pasos * PI - antes) > 0.05 and fmod(_fig_t, 0.46) < delta:
		partida.vibrar(45, 0.9)
		ZarekSonido.en(juego, "huesos", fig.global_position + Vector3(0, 1.5, 0), -2.0, 16.0, _rng.randf_range(1.1, 1.4))
	if _esq and _hueso >= 0:
		var g := _esq.get_bone_global_rest(_hueso)
		var h2 := _esq.find_bone("head")
		# medio giro en el cuello y medio en la cabeza
		for b in [_hueso, h2]:
			if b < 0:
				continue
			var rest := _esq.get_bone_rest(b).basis.get_rotation_quaternion()
			var pg := _esq.get_bone_global_rest(_esq.get_bone_parent(b)).basis.orthonormalized() if _esq.get_bone_parent(b) >= 0 else Basis()
			var eje := (pg.inverse() * Vector3.UP).normalized()
			_esq.set_bone_pose_rotation(b, Quaternion(eje, _cuello * 0.5) * rest)
	if _fig_t > 8.2:
		juego.flash.visible = false
		partida.vibrar(500, 1.0)
		acabar()

# ================================================================================================== el final de la noche
func puede_seguir() -> bool:
	return fase >= F.ROBAR

func acabar(como := "") -> void:
	if fase == F.FIN:
		return
	fase = F.FIN
	fin = como
	if fin == "":
		fin = "mesa" if partida.hambre.comido >= 3 else ("libre" if rito.roto else "atrapado")
	var pl: AetherPlayerFP = juego.player
	pl.frozen = true
	partida.jugando = false
	partida.fin = "noche"
	partida.sordo = false
	partida.oye = 1.0
	partida.ella_cerca = 0.0
	partida.foto._fig.visible = false
	var cosas := {"cerillas": int(partida.inventos.llevo["cerillas"]), "vendas": partida.vendas, "vela": int(partida.inventos.llevo["vela"]), "bombillas": 0}
	var h := {"fin": fin, "oido": rito.roto, "cosas": cosas if fin != "mesa" else {}, "campanilla": partida.campanilla.mia and fin == "libre", "comido": partida.hambre.comido}
	if not partida.prueba:
		Aether.save.set_value(CLAVE, h)
		Aether.save.set_value(GwPartida.CLAVE, {"v": 2, "noche": "evan", "nueva": true, "dif": partida.dif})
	set_meta("herencia", h)
	var tw := create_tween()
	partida._negro.color.a = 1.0
	tw.tween_interval(2.4)
	tw.tween_callback(func():
		ZarekSonido.en(juego, "gw_campanilla_sola", pl.camera.global_position, -8.0, 10.0)
		var x: Array = {
			"libre": ["TOMÁS · LIBRE", "No oyó abrirse la puerta. Dejó en el arcón lo que le quedaba, por si venía otro, bajó hasta el pozo y se sentó a descansar. Allí nadie podía llamarlo.\n\nUna atadura menos. Su alma no cuenta: siguen siendo noventa y seis."],
			"atrapado": ["TOMÁS · NOVENTA Y SIETE", "La atadura del oído sigue entera, y Damian ha apuntado otro nombre en su lista.\n\nLo que llevaba encima se ha quedado en la casa."],
			"mesa": ["TOMÁS · SENTADO A LA MESA", "Ha vuelto al comedor él solo. Ha arrimado la silla. Come despacio, con mucha educación, y no ha preguntado qué es.\n\nNoventa y siete."]}[fin]
		partida._menu_nuevo(x[0], x[1] + "\n\nLa segunda noche despertó Nora. La tercera, Abel. Ninguno ha vuelto a casa.\n\nLa cuarta, Evan no esperó a que lo llamaran.")
		partida._boton("LA CUARTA NOCHE", func(): get_tree().paused = false; get_tree().reload_current_scene())
		if fin != "libre":
			partida._boton("REPETIR LA PRIMERA NOCHE", func():
				Aether.save.set_value(GwPartida.CLAVE, {"v": 2, "noche": "tomas", "nueva": true, "dif": partida.dif})
				get_tree().paused = false
				get_tree().reload_current_scene(), "Lo que ha pasado se borra")
		partida._boton("SALIR AL TÍTULO", partida._al_titulo))

## Tras caer y volver al último punto: lo que dependía de que él llegara vuelve a empezar, y no se queda nada a medias.
func reintentar() -> void:
	_tuerca = -1.0
	if _llave:
		_llave.visible = false
	var dm: GwDamian = juego.damian
	if fase == F.SERVIR:
		if dm:
			dm.tarea = {}
			dm.mira_a = Vector3.INF
		fase = F.SUENA
	if fase == F.SUENA:
		_sub = 0
		t = -6.0
	elif dm and fase >= F.OSCURO:
		dm.descansar(14.0)
	partida._obj = "-"

func estado() -> Dictionary:
	return {"f": fase, "v": vueltas, "r": rito.roto}

func aplicar(s: Dictionary) -> void:
	montar()
	vueltas = int(s.get("v", 0))
	rito.roto = bool(s.get("r", false))
	juego._t_bienvenida = 0.0
	var f := int(s.get("f", F.LLEGADA))
	var pr: Dictionary = juego.puertas.por_id("0:-0.5:9")
	if f == F.LLEGADA or f == F.MESA:
		if not pr["abierta"]:
			juego.puertas._poner(pr, GwPuertas.ABIERTA)
			pr["abierta"] = true
	else:
		juego.puertas._poner(pr, 0.0)
		pr["abierta"] = false
		pr["atrancada"] = true
	# las que dependen de que él llegue se vuelven a empezar
	if f in [F.SERVIR]:
		f = F.SUENA
	if f >= F.OSCURO:
		var d: Dictionary = juego.puertas.por_id(PUERTA_INST)
		if f > F.OSCURO:
			d.erase("tuerca")
	if f == F.OSCURO and juego.elec.corriente:
		juego.elec.pulsar_general()
	if f >= F.PAPEL:
		_poner_papel()
	var dm: GwDamian = juego.damian
	if dm and f in [F.OSCURO, F.PAPEL, F.ROBAR]:
		dm.descansar(14.0)
		dm.planta_fija = "0"
	if dm and f in [F.LLEVAR]:
		dm.descansar(4.0)
		dm.planta_fija = "-1"
	if dm and f == F.PIEDRA:
		dm.descansar(8.0)
		dm.planta_fija = "1"
	if f in [F.SORDO, F.FOTO, F.ELLA]:
		partida.sordo = rito.roto
		if juego.elec.corriente:
			juego.elec.pulsar_general()
		f = F.SORDO
		if dm:
			dm.descansar(12.0)
			dm.planta_fija = "1"
	fase = f
	t = 0.0
	_sub = 0
	partida._obj = "-"
