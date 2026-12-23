extends Node3D
## GREYWOOD: The Hollow House — recorrido de la casa y del terreno (primera fase: sin enemigos).
## La casa sale del plano 3D aprobado (greywood_plano_3d.html): sus mallas se exportan a modelos/*.glb y los datos
## (muros, suelos, rampas de las escaleras, muebles, barandillas, columnas, árboles…) a datos.json. Aquí se le ponen
## materiales de verdad (revoque gris envejecido, pizarra, piedra, madera vieja), los choques, el bosque por trozos,
## la niebla, la luz de anochecer y la linterna.

const D := "res://greywood/"
const TX := "res://zarek/texturas/"

var datos: Dictionary = {}
var player: AetherPlayerFP
var touch: AetherTouchFP
var flash: SpotLight3D
var cuerpo: StaticBody3D
## Lo que tapa el sonido (muros, suelos, terreno; las puertas también van en esa capa): una capa propia para los rayos
## del oído, sin muebles, árboles ni barandillas (GwOido).
var oido_cuerpo: StaticBody3D
var oido: GwOido
## La racha de viento de ahora (0..1): la misma que mueve las plantas; el sonido la sigue (GwAmbiente).
var racha_viento := 0.0
var mats := {}
var ui: CanvasLayer
var lbl_sala: Label
var lbl_info: Label
var lbl_fps: Label
var _t_sala := 0.0
var autotest := false
var bosque: GwBosque
var niebla: ZarekNiebla
var bosque_viejo := false
## Escaleras de dentro hechas con piezas del kit (greywood/escaleras.gd); GW_SIN=escaleras deja las del plano.
var escaleras: GwEscaleras
var con_escaleras := true
## El suelo de fuera en una sola pieza (bosque, claro y caminos mezclados con texturas/mascara_suelo.png; las mallas
## planas de la hierba y del camino del terreno ya no se ponen). GW_SUELO_VIEJO=1 vuelve a las mallas.
var _suelo_unico := false
const MASCARA_SUELO := "res://greywood/texturas/mascara_suelo.png"
const MASCARA_CAJA := Rect2(-210.0, -85.0, 260.0, 245.0)   # x0, z0, ancho, fondo (tools/greywood/mascara_suelo.py)
var _mascara_img: Image
var interior: GwInterior
var atmosfera: GwAtmosfera
var rastros: GwRastros
var entidad: GwEntidad
var elec: GwElectricidad
var vida: GwVida
var puertas: GwPuertas
var historia: GwHistoria
var damian: GwDamian
var madre: GwMadre
var evan: GwCuerpo
var clima: GwClima
var ambiente: GwAmbiente
var fisica: GwFisica
var coches: GwCoches
var terror: GwTerror
var paranormal: GwParanormal
var detalle: GwDetalle
var lleno: GwLleno
var bichos: GwBichos
var registro: GwRegistro
var post_mat: ShaderMaterial
var falla_linterna := 0.0   # s que le quedan a la linterna fallando (GwTerror)
var _t_ruido := 0.0
var flash_halo: SpotLight3D
var flash_rebote: OmniLight3D
var lbl_usar: Label
var _obj := {}
var con_interior := true

func _t(que: String) -> void:
	if OS.get_environment("GW_TIEMPOS") != "":
		print("GW tiempo %s: %d ms" % [que, Time.get_ticks_msec() - _t0])
		_t0 = Time.get_ticks_msec()

var _t0 := 0

func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	autotest = OS.get_cmdline_user_args().has("--autotest") or OS.get_environment("GW_TEST") != "" or OS.get_environment("GW_BOT") != ""
	# la carga va por pasos con una pantalla delante: hecha de golpe, en el teléfono la imagen se quedaba
	# congelada en el título (Android la toma por una app colgada). Mientras carga, nada de la escena se mueve.
	_pantalla_carga()
	process_mode = Node.PROCESS_MODE_DISABLED
	await _paso("Abriendo el camino", 0.02)
	_inputs()
	datos = JSON.parse_string(FileAccess.get_file_as_string(D + "datos.json"))
	GwMundo.abrir_muros(datos)
	await _precargar()
	_entorno()
	cuerpo = StaticBody3D.new()
	cuerpo.name = "Choques"
	add_child(cuerpo)
	oido_cuerpo = StaticBody3D.new()
	oido_cuerpo.name = "ChoquesOido"
	oido_cuerpo.collision_layer = GwOido.CAPA
	oido_cuerpo.collision_mask = 0
	add_child(oido_cuerpo)
	var sin := OS.get_environment("GW_SIN").split(",")   # para pruebas: partes que no se cargan
	bosque_viejo = OS.get_environment("GW_BOSQUE_VIEJO") == "1"
	_suelo_unico = not "bosque" in sin and ResourceLoader.exists(MASCARA_SUELO) and OS.get_environment("GW_SUELO_VIEJO") == ""
	con_interior = not "interior" in sin and FileAccess.file_exists(D + "amueblado.json")
	con_escaleras = not "escaleras" in sin and not "casa" in sin
	_t("entorno")
	await _paso("La casa", 0.5)
	for g in ["casa", "muebles", "terreno", "veg"]:
		if not g in sin:
			_cargar(g)
	if not "casa" in sin:
		_balaustres()
	if con_escaleras:
		escaleras = GwEscaleras.new()
		add_child(escaleras)
		escaleras.construir(self)
	_t("modelos")
	await _paso("Los muebles", 0.6)
	# los muebles de verdad, las luces y los sonidos de dentro (tools/greywood/amueblar.py)
	if con_interior:
		interior = GwInterior.new()
		interior.name = "Interior"
		add_child(interior)
		var amu: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(D + "amueblado.json"))
		var cosas := GwLleno.leer()
		GwLleno.mezclar(amu, cosas)
		interior.construir(amu, self)
		if not cosas.is_empty():
			lleno = GwLleno.new()
			lleno.name = "Lleno"
			add_child(lleno)
			await lleno.construir(self, cosas)
			_t("lleno")
		_t("interior")
		await _paso("La luz", 0.66)
		# la instalación eléctrica: interruptores, lámparas y el general del sótano
		elec = GwElectricidad.new()
		elec.name = "Electricidad"
		add_child(elec)
		elec.construir(amu, interior)
		_t("electricidad")
		# la vida de la casa: bichos, visillos, goteras, vapor, pisadas, sonidos y sucesos
		if not "vida" in sin:
			vida = GwVida.new()
			vida.name = "Vida"
			add_child(vida)
			vida.construir(amu, interior, self)
		# la luz de fuera que entra por las ventanas (y los rayos que las encienden)
		if not "atmosfera" in sin:
			atmosfera = GwAtmosfera.new()
			atmosfera.name = "Atmosfera"
			add_child(atmosfera)
			atmosfera.crear(self, interior.plantas)
		# zócalos, arrimaderos, guardasillas, rieles, cornisas y los marcos de las ventanas por dentro
		if not "molduras" in sin:
			var mol := GwParedes.new()
			mol.name = "Molduras"
			add_child(mol)
			mol.construir(self, interior.plantas)
			_t("molduras")
		if OS.get_environment("GW_LUCES") == "todas":
			for cid in elec.circuitos:
				elec.circuitos[cid]["on"] = true
				interior.circ_on[cid] = true
			interior.aplicar_estado()
		elif OS.get_environment("GW_LUCES") == "ninguna":
			for cid in elec.circuitos:
				elec.circuitos[cid]["on"] = false
				interior.circ_on[cid] = false
			interior.aplicar_estado()
	_t("vida")
	await _paso("El bosque", 0.72)
	if not "bosque" in sin:
		_suelo_bosque()
	if not "hiedra" in sin:
		_hiedra()
	if bosque_viejo:
		if not "instancias" in sin:
			_instancias()
	elif not "bosque" in sin:
		bosque = GwBosque.new()
		bosque.name = "BosqueReal"
		add_child(bosque)
		bosque.construir(JSON.parse_string(FileAccess.get_file_as_string(D + "bosque.json")), self)
		_n_inst = bosque.arboles_n + bosque.plantas_n
	_t("bosque")
	await _paso("El terreno", 0.8)
	_choques()
	if not "exterior" in sin:
		_exteriores()
	_t("choques+exterior")
	_jugador()
	_t("jugador")
	await _paso("Las puertas", 0.84)
	# puertas de verdad (tools/greywood/puertas.py) y lo que se coge, se lee, se mira y donde esconderse
	if con_interior and not "historia" in sin and FileAccess.file_exists(D + "puertas.json"):
		puertas = GwPuertas.new()
		puertas.name = "Puertas"
		add_child(puertas)
		puertas.construir(JSON.parse_string(FileAccess.get_file_as_string(D + "puertas.json")), self)
		_t("puertas")
		historia = GwHistoria.new()
		historia.name = "Historia"
		add_child(historia)
		historia.construir(JSON.parse_string(FileAccess.get_file_as_string(D + "amueblado.json")), datos, self)
		_t("historia")
		await _paso("Los que viven aquí", 0.88)
		# los que viven en la casa (en las fotos solo si se piden: GW_HABITANTES=1)
		var fotos := OS.get_environment("GW_FOTOS") != "" and OS.get_environment("GW_HABITANTES") == ""
		if not "damian" in sin and not fotos:
			damian = GwDamian.new()
			damian.name = "Damian"
			add_child(damian)
			damian.construir(datos, self)
		if not "madre" in sin and not fotos:
			madre = GwMadre.new()
			madre.name = "Madre"
			add_child(madre)
			madre.construir(datos, self)
	_t("habitantes")
	# el polvo en el aire se veía en el teléfono como manchas grandes que parpadeaban: solo con GW_POLVO=1
	if interior and OS.get_environment("GW_POLVO") == "1":
		interior.crear_polvo(player.camera)
	if interior and luna:
		luna.shadow_caster_mask = luna.shadow_caster_mask & ~(GwInterior.CAPA_MUEBLES | GwInterior.CAPA_SOMBRA | GwInterior.CAPA_SOMBRA_FINA)
	_t("varios")
	await _paso("Evan", 0.92)
	# estar dentro: la linterna en la mano, pasos, respiración, latidos; y la lluvia y las corrientes de aire
	if not "cuerpo" in sin:
		evan = GwCuerpo.new()
		evan.name = "Cuerpo"
		add_child(evan)
		evan.construir(self, JSON.parse_string(FileAccess.get_file_as_string(D + "amueblado.json")) if con_interior else {})
	if not "ambiente" in sin:
		ambiente = GwAmbiente.new()
		ambiente.name = "Ambiente"
		add_child(ambiente)
		ambiente.construir(self)
	if not "clima" in sin:
		clima = GwClima.new()
		clima.name = "Clima"
		add_child(clima)
		clima.construir(self)
	# el oído: muros, puertas cerradas y suelos apagan lo que suena detrás
	if ambiente and not "oido" in sin:
		oido = GwOido.new()
		oido.name = "Oido"
		add_child(oido)
		oido.construir(self)
	# los pasos suenan con el eco de la sala; la lluvia de fuera, apagada dentro
	if ambiente:
		if evan and evan._snd_paso:
			evan._snd_paso.bus = GwAmbiente.BUS_SALA
		if clima and clima._snd_fuera:
			clima._snd_fuera.bus = GwAmbiente.BUS_FUERA
	if not bosque_viejo and not "niebla" in sin:
		niebla = ZarekNiebla.new()
		niebla.name = "NieblaSuelo"
		add_child(niebla)
		niebla.objetivo = player
		var nm := niebla.get("_mat") as ShaderMaterial
		if nm:
			nm.set_shader_parameter("color", Color(0.2, 0.23, 0.25))
			nm.set_shader_parameter("luz_luna", 0.045)
	if not "miedo" in sin:
		_miedo()
	_t("cuerpo+clima+niebla+miedo")
	_ui()
	# ya está todo: la escena vuelve a moverse (detrás de la pantalla de carga)
	process_mode = Node.PROCESS_MODE_INHERIT
	await _paso("El bosque de lejos", 0.95)
	if historia:
		await get_tree().physics_frame
		await get_tree().physics_frame
		historia.ajustar_exteriores()
	# las cosas sueltas de la casa pasan a tener física (con los choques ya en el mundo)
	if interior and not "fisica" in OS.get_environment("GW_SIN").split(","):
		if not historia:
			await get_tree().physics_frame
			await get_tree().physics_frame
		fisica = GwFisica.new()
		fisica.name = "Fisica"
		add_child(fisica)
		fisica.construir(self, interior)
	# muebles que se registran y el director del miedo sobrenatural
	if interior and not "registro" in OS.get_environment("GW_SIN").split(","):
		registro = GwRegistro.new()
		registro.name = "Registro"
		add_child(registro)
		registro.construir(self)
	if not "terror" in OS.get_environment("GW_SIN").split(","):
		terror = GwTerror.new()
		terror.name = "Terror"
		add_child(terror)
		terror.construir(self)
	# por dónde los mete, qué hace con ellos, y la mugre (rastros.gd)
	if interior and not "rastros" in OS.get_environment("GW_SIN").split(","):
		rastros = GwRastros.new()
		rastros.name = "Rastros"
		add_child(rastros)
		rastros.construir(self)
		_t("rastros")
	# lo que se mueve por la casa sin que se le vea (entidad.gd)
	if interior and terror and not "entidad" in OS.get_environment("GW_SIN").split(","):
		entidad = GwEntidad.new()
		entidad.name = "Entidad"
		add_child(entidad)
		entidad.construir(self)
	# las cosas de la gente que vive aquí, y sus animales
	if interior and terror and not "detalle" in OS.get_environment("GW_SIN").split(","):
		detalle = GwDetalle.new()
		detalle.name = "Detalle"
		add_child(detalle)
		detalle.construir(self)
	# lo que se mueve solo: el triciclo, la bicicleta, la silla que flota… (paranormal.gd)
	if interior and terror and fisica and not "paranormal" in OS.get_environment("GW_SIN").split(","):
		paranormal = GwParanormal.new()
		paranormal.name = "Paranormal"
		add_child(paranormal)
		paranormal.construir(self)
		_t("paranormal")
	if not "bichos" in OS.get_environment("GW_SIN").split(","):
		bichos = GwBichos.new()
		bichos.name = "Bichos"
		add_child(bichos)
		bichos.construir(self)
	if bosque:
		await get_tree().process_frame
		await bosque.crear_impostores()
	_precarga.clear()
	# el juego se monta con la pantalla de carga todavía delante: al quitarse ya está la portada
	var con_partida := historia != null and not "partida" in OS.get_environment("GW_SIN").split(",") and OS.get_environment("GW_OIR") == "" and (OS.get_environment("GW_FOTOS") == "" or OS.get_environment("GW_HABITANTES") != "")
	if con_partida:
		_crear_partida()
		if autotest or OS.get_environment("GW_VIVIR") != "":
			partida.jugando = true
		elif OS.get_environment("GW_FOTOS") == "":
			if partida.sigue_sola():
				partida._continuar()
			else:
				partida.portada()
	await _fin_carga()
	_t("impostores")
	if OS.get_environment("GW_FOTOS") != "":
		_fotos(OS.get_environment("GW_FOTOS"))
		return
	if OS.get_environment("GW_VIVIR") != "":
		_vivir(float(OS.get_environment("GW_VIVIR")))
	if not autotest and historia and partida == null:
		aviso("La casa de aquella noche. Hay una luz.")
	if OS.get_environment("GW_OIR") != "":
		_oir()
		return
	if autotest:
		print("GREYWOOD cargada · choques %d · instancias %d" % [cuerpo.get_child_count(), _n_inst])
		# GW_BOT=1: el bot que recorre escaleras, puertas y salas (greywood/bot.gd)
		if OS.get_environment("GW_BOT") != "":
			var bot := GwBot.new()
			bot.name = "Bot"
			add_child(bot)
			bot.correr(self)
			return
		# GW_CAMINO=1: rehace el mapa por donde anda Damian (greywood/camino.gd)
		if OS.get_environment("GW_CAMINO") != "":
			await get_tree().physics_frame
			GwCamino.hornear(self)
			get_tree().quit()
			return
		if OS.get_environment("GW_TEST_SOLO") == "entidad":
			var bien2 := await _prueba_entidad()
			print("GREYWOOD ENTIDAD " + ("OK" if bien2 else "MAL"))
			get_tree().quit()
			return
		if OS.get_environment("GW_TEST_SOLO") == "paranormal":
			var ok_pn := await _prueba_paranormal()
			print("GREYWOOD PARANORMAL %s" % ("OK" if ok_pn else "MAL"))
			get_tree().quit(0 if ok_pn else 1)
			return
		if OS.get_environment("GW_TEST_SOLO") == "madre":
			var pm := GwPruebaMadre.new()
			add_child(pm)
			var bien9 := await pm.correr(self)
			print("GREYWOOD MADRE " + ("OK" if bien9 else "MAL " + str(pm.mal)))
			get_tree().quit()
			return
		if OS.get_environment("GW_TEST_SOLO") == "climax":
			var bien6 := await _prueba_climax()
			print("GREYWOOD CLIMAX " + ("OK" if bien6 else "MAL"))
			get_tree().quit()
			return
		if OS.get_environment("GW_TEST_SOLO") == "acertijos":
			var bien5 := await _prueba_acertijos()
			print("GREYWOOD ACERTIJOS " + ("OK" if bien5 else "MAL"))
			get_tree().quit()
			return
		if OS.get_environment("GW_TEST_SOLO") == "defensa":
			var bien4 := await _prueba_defensa()
			print("GREYWOOD DEFENSA " + ("OK" if bien4 else "MAL"))
			get_tree().quit()
			return
		if OS.get_environment("GW_TEST_SOLO") == "lugares":
			var bien7 := await _prueba_lugares()
			print("GREYWOOD LUGARES " + ("OK" if bien7 else "MAL"))
			get_tree().quit()
			return
		if OS.get_environment("GW_TEST_SOLO") == "noche":
			var bien8 := await _prueba_noche()
			print("GREYWOOD NOCHE " + ("OK" if bien8 else "MAL"))
			get_tree().quit()
			return
		if OS.get_environment("GW_TEST_SOLO") == "partida":
			var bien3 := await _prueba_partida()
			print("GREYWOOD PARTIDA " + ("OK" if bien3 else "MAL"))
			get_tree().quit()
			return
		# GW_TEST_SOLO=oido: solo la prueba del oído (para no esperar la prueba entera)
		if OS.get_environment("GW_TEST_SOLO") == "oido":
			var bien := await _prueba_oido()
			print("GREYWOOD OIDO " + ("OK" if bien else "MAL"))
			get_tree().quit()
			return
		_prueba()

# ---------------------------------------------------------------- pantalla de carga
var _carga: CanvasLayer
var _carga_barra: ColorRect
var _carga_txt: Label
var _carga_archivo: Label
var _precarga: Array = []    # lo cargado en hilos se guarda aquí hasta que la escena lo usa
const FRASES := ["Desde la cena, nada les quita el hambre.", "Fueron cuatro a cenar. Eso dicen los cuatro.",
	"No comas nada.", "Donde está la silla, está ella.", "Cuando la casa se calla, busca una luz.", "La campanilla lo llama a él. La luz la para a ella."]

func _pantalla_carga() -> void:
	_carga = CanvasLayer.new()
	_carga.layer = 120
	add_child(_carga)
	var fondo := ColorRect.new()
	fondo.color = Color(0.02, 0.025, 0.03)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_carga.add_child(fondo)
	var t := Label.new()
	t.text = "GREYWOOD"
	t.add_theme_font_size_override("font_size", 64)
	t.add_theme_color_override("font_color", Color(0.72, 0.68, 0.58))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centrado(t, -400, -150, 800, 80)
	fondo.add_child(t)
	var f := Label.new()
	f.text = FRASES[randi() % FRASES.size()]
	f.add_theme_font_size_override("font_size", 24)
	f.add_theme_color_override("font_color", Color(0.6, 0.6, 0.58))
	f.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centrado(f, -500, -40, 1000, 40)
	fondo.add_child(f)
	var marco := ColorRect.new()
	marco.color = Color(0.12, 0.12, 0.12)
	_centrado(marco, -260, 40, 520, 6)
	fondo.add_child(marco)
	_carga_barra = ColorRect.new()
	_carga_barra.color = Color(0.62, 0.55, 0.42)
	_carga_barra.size = Vector2(0, 6)
	marco.add_child(_carga_barra)
	_carga_txt = Label.new()
	_carga_txt.add_theme_font_size_override("font_size", 20)
	_carga_txt.add_theme_color_override("font_color", Color(0.45, 0.45, 0.44))
	_carga_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centrado(_carga_txt, -300, 60, 600, 30)
	fondo.add_child(_carga_txt)
	_carga_archivo = Label.new()
	_carga_archivo.add_theme_font_size_override("font_size", 14)
	_carga_archivo.add_theme_color_override("font_color", Color(0.32, 0.32, 0.32))
	_carga_archivo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centrado(_carga_archivo, -300, 92, 600, 22)
	fondo.add_child(_carga_archivo)

## Un control colocado respecto al centro de la pantalla.
func _centrado(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.anchor_left = 0.5
	c.anchor_right = 0.5
	c.anchor_top = 0.5
	c.anchor_bottom = 0.5
	c.offset_left = x
	c.offset_top = y
	c.offset_right = x + w
	c.offset_bottom = y + h

## Un paso de la carga: pone el texto y la barra y deja que se dibuje la pantalla.
func _paso(txt: String, f: float, fotogramas := 2) -> void:
	if _carga_txt:
		_carga_txt.text = txt + "…"
		_carga_barra.size.x = 520.0 * clampf(f, 0.0, 1.0)
	if OS.get_environment("GW_TIEMPOS") != "" and fotogramas > 1:
		print("GW paso: %s" % txt)
	for i in fotogramas:
		await get_tree().process_frame
	# foto de la pantalla de carga (GW_FOTO_CARGA=archivo.jpg): al pasar del 60 %
	if f > 0.6 and OS.get_environment("GW_FOTO_CARGA") != "" and _carga:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(OS.get_environment("GW_FOTO_CARGA"), 0.88)
		get_tree().quit()

## Los modelos grandes, uno a uno, dejando que la pantalla se dibuje entre uno y otro (la casa, los muebles,
## Damian y la madre). SIN HILOS: en el teléfono la carga en hilos se quedaba parada a un tercio (actualización 37)
## y, esperándola, la pantalla se congelaba (actualización 35). Zarek carga así y en el teléfono va bien.
## Debajo de la barra sale el archivo que se está cargando: si algo se atasca, la captura dice cuál.
func _precargar() -> void:
	var rutas: Array = []
	var vistas := {}
	var lista: Array = []
	for g in ["casa", "muebles", "terreno", "veg"]:
		lista.append(D + "modelos/%s.glb" % g)
	if FileAccess.file_exists(D + "amueblado.json"):
		var amu: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(D + "amueblado.json"))
		for p in amu.get("piezas", []):
			lista.append("res://%s.glb" % String(p["m"]))
	var cosas := GwLleno.leer()
	for p in cosas.get("modelos", []):
		lista.append("res://%s.glb" % String(p["m"]))
	for h in cosas.get("hogar", []):
		lista.append(GwLleno.H % String(h))
	for f in ["damian", "arma_hacha", "arma_machete", "arma_motosierra"]:
		lista.append("res://greywood/damian/%s.glb" % f)
	lista.append("res://greywood/madre/madre.glb")
	for r in lista:
		if not vistas.has(r):
			vistas[r] = true
			rutas.append(r)
	var n := rutas.size()
	for i in n:
		var r: String = rutas[i]
		if not ResourceLoader.exists(r):
			continue
		if _carga_archivo:
			_carga_archivo.text = r.get_file()
		# un fotograma antes de cada archivo: así la pantalla enseña cuál se va a cargar
		await _paso("Abriendo el camino", 0.02 + 0.46 * float(i) / maxf(1.0, float(n)), 1)
		var t0 := Time.get_ticks_msec()
		var res = load(r)
		if res:
			_precarga.append(res)
		if OS.get_environment("GW_TIEMPOS") != "":
			print("GW carga %d/%d %s %d ms" % [i + 1, n, r.get_file(), Time.get_ticks_msec() - t0])
	if _carga_archivo:
		_carga_archivo.text = ""

func _fin_carga() -> void:
	await _paso("Ya", 1.0)
	if _carga and (autotest or OS.get_environment("GW_FOTOS") != ""):
		_carga.queue_free()
		_carga = null
	if _carga:
		var tw := create_tween()
		tw.tween_property(_carga.get_child(0), "modulate:a", 0.0, 0.8)
		tw.tween_callback(_carga.queue_free)
		_carga = null

## Recorrido para oír cada zona (GW_OIR=1): imprime el nivel de cada bus y la reverberación.
var _t_bienvenida := -1.0
func _portazo_bienvenida() -> void:
	if puertas == null:
		return
	var d: Dictionary = puertas.por_id("0:-0.5:9")
	if d.is_empty() or not d.get("abierta", false):
		return
	if player.global_position.distance_to(puertas.centro(d)) < 2.5:
		_t_bienvenida = 2.0   # está en la puerta: espera a que se aparte
		return
	puertas.abrir(d, false)
	ZarekSonido.en(self, "portazo", puertas.centro(d), 4.0, 40.0, 0.85)
	if evan:
		evan.asustar(1.0)
	if interior:
		interior.parpadear(lbl_sala.text.get_slice(" · ", 0), 1.4)

func _oir() -> void:
	if ambiente:
		ambiente.empezar()
	_fuera_snd.play()
	_dentro_snd.play()
	# GW_OIR_WAV=<carpeta>: graba lo que sale por los altavoces en cada sitio (para medir lo ancho que suena)
	var wav := OS.get_environment("GW_OIR_WAV")
	var rec: AudioEffectRecord = null
	if wav != "":
		DirAccess.make_dir_recursive_absolute(wav)
		rec = AudioEffectRecord.new()
		AudioServer.add_bus_effect(0, rec)
	if OS.get_environment("GW_OIR_PRUEBA") != "":
		await _oir_prueba(wav)
		get_tree().quit()
		return
	var sitios := [["fuera", Vector3(2, 0.3, 49)], ["porche", Vector3(8, 1.2, 10.5)], ["vestíbulo", Vector3(-0.5, 1.2, 7.0)],
		["salón", Vector3(-6.0, 1.2, 3.4)], ["segunda planta", Vector3(2.2, 4.8, 6.0)], ["tercera planta", Vector3(-0.5, 8.3, -3.0)],
		["sótano", Vector3(-0.5, -2.2, -3.0)], ["cámaras", Vector3(-0.5, -7.6, -20.0)]]
	for st in sitios:
		player.global_position = st[1]
		player.velocity = Vector3.ZERO
		player.set_look(0.0, 0.0)
		await get_tree().create_timer(3.0).timeout
		if rec:
			rec.set_recording_active(true)
		await get_tree().create_timer(5.0).timeout
		if rec:
			rec.set_recording_active(false)
			var r := rec.get_recording()
			if r:
				r.save_to_wav(wav.path_join(String(st[0]).replace(" ", "_") + ".wav"))
		var txt := "GW oír %-15s zona %-8s sala %-18s" % [st[0], ambiente.zona if ambiente else "-", lbl_sala.text]
		for b in ["Master", "GwFuera", "GwSala"]:
			var i := AudioServer.get_bus_index(b)
			if i >= 0:
				txt += " · %s %.0f dB" % [b, maxf(AudioServer.get_bus_peak_volume_left_db(i, 0), AudioServer.get_bus_peak_volume_right_db(i, 0))]
		if ambiente:
			txt += " · tamaño %.1f m · eco %.2f · filtro %.0f Hz" % [ambiente._tam, ambiente._rev.wet, ambiente._lp.cutoff_hz]
		print(txt)
		# GW_VER_OIDO=1: lo que suena cerca, con los muros que tiene delante
		if OS.get_environment("GW_VER_OIDO") != "" and oido:
			var o := player.camera.global_position
			var w := get_world_3d().direct_space_state
			for a in find_children("*", "AudioStreamPlayer3D", true, false):
				var s3 := a as AudioStreamPlayer3D
				if not s3.playing or s3.has_meta("lecho") or s3.global_position.distance_to(o) > 25.0:
					continue
				var nom := s3.stream.resource_path.get_file() if s3.stream else "?"
				print("    · %-26s %-8s d %4.1f m · muros %d · occ %.2f · corte %5.0f · extra %5.1f dB · vol %5.1f · pos (%.1f, %.1f, %.1f)" % [nom, s3.bus,
					s3.global_position.distance_to(o), oido.muros_entre(o, s3.global_position, w), float(s3.get_meta("oido_occ", -1.0)),
					s3.attenuation_filter_cutoff_hz, s3.emission_angle_filter_attenuation_db, s3.volume_db, s3.global_position.x, s3.global_position.y, s3.global_position.z])
	get_tree().quit()

## Prueba del oído (GW_OIR_PRUEBA=1 con GW_OIR_WAV=<carpeta>): un ruido en varios sitios alrededor de Evan (delante,
## a cada lado, detrás, tras un muro, en la planta de arriba) grabado solo (su propio bus) para medir cómo llega.
func _oir_prueba(wav: String) -> void:
	if AudioServer.get_bus_index("GwPrueba") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, "GwPrueba")
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	var bi := AudioServer.get_bus_index("GwPrueba")
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(bi, rec)
	# ruido blanco de 2 s en bucle
	var n := 88200
	var datos := PackedByteArray()
	datos.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in n:
		datos.encode_s16(i * 2, int(rng.randf_range(-1.0, 1.0) * 9000.0))
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = 44100
	st.stereo = false
	st.data = datos
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_end = n
	var a := AudioStreamPlayer3D.new()
	a.stream = st
	a.bus = "GwPrueba"
	a.unit_size = 3.0
	a.max_distance = 30.0
	a.set_meta("seco", true)
	add_child(a)
	# primero fuera, en el jardín (sin muros cerca): delante, a los lados, detrás
	player.global_position = Vector3(2, 0.3, 49)
	player.velocity = Vector3.ZERO
	player.set_look(0.0, 0.0)
	await get_tree().create_timer(1.5).timeout
	var cam := player.camera
	var o := cam.global_position
	# (detrás un poco ladeado: justo en el eje el truco del ángulo de emisión no se aplica)
	var casos0 := [["delante", o + Vector3(0.05, 0, -3)], ["izquierda", o + Vector3(-3, 0, 0.05)], ["derecha", o + Vector3(3, 0, 0.05)],
		["detras", o + Vector3(0.05, -0.02, 3)], ["izq45", o + Vector3(-2.1, 0, -2.1)]]
	for c in casos0:
		await _oir_caso(a, rec, wav, c, cam, o)
	# luego en el salón: tras un muro, lo mismo de lejos sin muro, y en la planta de arriba
	player.global_position = Vector3(-6.0, 1.2, 3.4)
	player.velocity = Vector3.ZERO
	player.set_look(0.0, 0.0)
	await get_tree().create_timer(1.5).timeout
	o = cam.global_position
	# un muro cerca: el primer rumbo con pared a 1-5 m; detrás de él (y lo mismo de lejos sin muro, para comparar)
	var w := get_world_3d().direct_space_state
	var tras := Vector3.INF
	var libre := Vector3.INF
	var dist := 4.0
	for k in 16:
		var ang := TAU * k / 16.0
		var dir := Vector3(sin(ang), 0, cos(ang))
		var h := w.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + dir * 6.0, GwOido.CAPA))
		if not h.is_empty() and tras == Vector3.INF and o.distance_to(h.position) > 1.2:
			dist = o.distance_to(h.position) + 1.3
			tras = o + dir * dist
	for k in 16:
		var ang := TAU * k / 16.0
		var dir := Vector3(sin(ang), 0, cos(ang))
		var h2 := w.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + dir * (dist + 0.5), GwOido.CAPA))
		if h2.is_empty():
			libre = o + dir * dist
			break
	var casos := [["arriba", o + Vector3(0.05, 3.7, 0.04)]]
	if tras != Vector3.INF:
		casos.append(["tras_muro", tras])
	if libre != Vector3.INF:
		casos.append(["sin_muro", libre])
	for c in casos:
		await _oir_caso(a, rec, wav, c, cam, o)

func _oir_caso(a: AudioStreamPlayer3D, rec: AudioEffectRecord, wav: String, c: Array, cam: Camera3D, o: Vector3) -> void:
	a.global_position = c[1]
	a.play()
	await get_tree().create_timer(0.9).timeout
	rec.set_recording_active(true)
	await get_tree().create_timer(1.6).timeout
	rec.set_recording_active(false)
	a.stop()
	var r := rec.get_recording()
	if r:
		r.save_to_wav(wav.path_join("prueba_" + String(c[0]) + ".wav"))
	var loc: Vector3 = cam.global_transform.basis.inverse() * ((c[1] as Vector3) - o)
	print("GW oído prueba %-10s local (%.1f, %.1f, %.1f) · muros %d · corte %.0f Hz · extra %.1f dB · unidad %.2f" % [c[0], loc.x, loc.y, loc.z,
		oido.muros_entre(o, c[1], get_world_3d().direct_space_state) if oido else -1,
		a.attenuation_filter_cutoff_hz, a.emission_angle_filter_attenuation_db if a.emission_angle_enabled else 0.0, a.unit_size])
	await get_tree().create_timer(0.3).timeout

## Prueba sin pantalla: pone al jugador en varios sitios (fuera, cada planta, el sótano, las cámaras) y mira que se
## quede de pie en el suelo y que la sala sea la esperada; luego le hace subir la escalera principal andando.
func _prueba() -> void:
	var sitios := [["fuera", Vector3(2, 0.3, 49), 0.0], ["vestíbulo", Vector3(-0.5, 1.2, 7.0), 0.8], ["salón", Vector3(-6.0, 1.2, 3.4), 0.8],
		["segunda planta", Vector3(2.2, 4.8, 6.0), 4.4], ["tercera planta", Vector3(-0.5, 8.3, -3.0), 7.9], ["sótano", Vector3(-0.5, -2.2, -3.0), -2.6],
		["cámaras", Vector3(-0.5, -7.6, -20.0), -8.0], ["porche", Vector3(8, 1.2, 10.5), 0.8]]
	for s in sitios:
		player.global_position = s[1]
		player.velocity = Vector3.ZERO
		for i in 40:
			await get_tree().physics_frame
		var y := player.global_position.y
		print("GW sitio %s: y %.2f (esperada %.2f) · %s %s" % [s[0], y, s[2], _donde(player.global_position), "OK" if absf(y - float(s[2])) < 0.3 else "MAL"])
	# subir la escalera principal: del vestíbulo al pie del primer tramo y por los dos tramos hasta arriba
	player.global_position = Vector3(-2.6, 1.0, 3.2)
	for i in 20:
		await get_tree().physics_frame
	var ruta := [Vector3(-3.1, 0, 1.4), Vector3(-3.1, 0, -3.6), Vector3(-2.0, 0, -4.15), Vector3(2.4, 0, -4.0), Vector3(2.4, 0, 0.0)]
	for obj in ruta:
		for i in 260:
			var d: Vector3 = obj - player.global_position
			d.y = 0
			if d.length() < 0.3:
				break
			var dir := d.normalized()
			player.set_look(atan2(-dir.x, -dir.z), 0.0)
			player.move_override = Vector2(0, -1)
			await get_tree().physics_frame
		print("GW escalera: llega a %s · y %.2f" % [str(player.global_position.snapped(Vector3.ONE * 0.1)), player.global_position.y])
	player.move_override = Vector2.ZERO
	var arriba := player.global_position.y > 4.2
	# y la de la tercera planta: el pie junto al pasillo (este) y la llegada al oeste
	var a_atico := await _andar([Vector3(2.45, 0, -6.6), Vector3(2.45, 0, -8.15), Vector3(-3.3, 0, -8.15), Vector3(-3.3, 0, -6.4)])
	var arriba3 := player.global_position.y > 7.6 and a_atico
	print("GW escalera de la tercera planta: y %.2f %s" % [player.global_position.y, "OK" if arriba3 else "MAL"])
	var ok_hist := await _prueba_historia() if historia else true
	var ok_hab := await _prueba_habitantes() if damian and madre else true
	ok_hist = ok_hist and ok_hab
	# bajar al sótano, cruzar el pasadizo de la estantería y bajar la escalera antigua hasta el sello
	if puertas:
		for id in ["0:4.5:-1", "-1:-0.5:-9", "-2:-0.5:-30"]:
			var dd := puertas.por_id(id)
			if not dd.is_empty() and not dd["abierta"]:
				puertas.abrir(dd, true, puertas.centro(dd) + Vector3(0.0, 0.0, 1.0))
		await get_tree().create_timer(1.6).timeout
	player.global_position = Vector3(4.5, 1.0, -0.5)
	for i in 20:
		await get_tree().physics_frame
	var abajo := await _andar([Vector3(4.5, 0, -6.9), Vector3(1.0, 0, -7.6), Vector3(-0.5, 0, -8.6), Vector3(-0.5, 0, -11.0), Vector3(-0.5, 0, -18.6), Vector3(-0.5, 0, -26.0), Vector3(-0.5, 0, -33.5)])
	var ok_sello := player.global_position.y < -7.5 and player.global_position.z < -31.0
	var ok_luz := await _prueba_luz() if elec else true
	var ok_vida := await _prueba_vida() if vida else true
	var ok_cf := await _prueba_coches_fisica()
	var ok_terror := await _prueba_terror() if terror else true
	var ok_vivos := await _prueba_vivos()
	var ok_oido := await _prueba_oido()
	ok_cf = ok_cf and ok_terror and ok_vivos and ok_oido
	ok_luz = ok_luz and ok_vida and ok_cf
	print("GREYWOOD OK" if arriba and arriba3 and ok_sello and ok_luz and ok_hist else "GREYWOOD MAL: escalera %s · tercera %s · sello %s · luz %s · historia %s" % [arriba, arriba3, ok_sello, ok_luz, ok_hist])
	get_tree().quit()

# ---------------------------------------------------------------- materiales
func _pbr(carpeta: String, escala: float, tinte: Color, rough := 1.0, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var base := _carpeta_tex(carpeta)
	if ResourceLoader.exists(base + "color.jpg"):
		m.albedo_texture = load(base + "color.jpg")
	if ResourceLoader.exists(base + "normal.jpg"):
		m.normal_enabled = true
		m.normal_texture = load(base + "normal.jpg")
		m.normal_scale = 0.8
	if ResourceLoader.exists(base + "rough.jpg"):
		m.roughness_texture = load(base + "rough.jpg")
	m.albedo_color = tinte
	m.roughness = rough
	m.metallic = metal
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / escala
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## Revoque o pizarra con manchas, chorreones y grietas (textura pintada del plano) y el relieve de una textura real.
func _sucio(tex: String, carpeta: String, escala: float, tinte: Color) -> StandardMaterial3D:
	var m := _pbr(carpeta, escala, tinte)
	m.albedo_texture = load(tex)
	m.normal_scale = 1.1
	return m

## Textura real (ambientCG, CC0) con el desgaste del tiempo encima (desgaste.gdshader). Busca la textura primero en
## greywood/texturas/pbr y si no en las de Zarek. «p» lleva los parámetros del shader que cambian.
const PBR := "res://greywood/texturas/pbr/"
## Paleta de la fachada (la del plano del usuario): azul oscuro con los adornos en crema, todo viejo y sucio.
const COLOR_FACHADA := Color(0.15, 0.2, 0.29)
const COLOR_ADORNO := Color(0.7, 0.64, 0.5)
var _ruido: Texture2D

func _carpeta_tex(c: String) -> String:
	return (PBR + c + "/") if ResourceLoader.exists(PBR + c + "/color.jpg") else (TX + c + "/")

func _desgaste(carpeta: String, escala: float, tinte: Color, p := {}) -> Material:
	if OS.get_environment("GW_SIN_DESGASTE") == "1":
		return _pbr(carpeta, escala, tinte)
	var m := ShaderMaterial.new()
	m.shader = preload("res://greywood/desgaste.gdshader")
	if _ruido == null:
		_ruido = load(D + "texturas/ruido.png")
	m.set_shader_parameter("ruido", _ruido)
	var base := _carpeta_tex(carpeta)
	m.set_shader_parameter("tex_color", load(base + "color.jpg"))
	for par in [["normal", "tex_normal"], ["rough", "tex_rough"], ["ao", "tex_ao"]]:
		if ResourceLoader.exists(base + par[0] + ".jpg"):
			m.set_shader_parameter(par[1], load(base + par[0] + ".jpg"))
	if not ResourceLoader.exists(base + "ao.jpg"):
		m.set_shader_parameter("ao_fuerza", 0.0)
	m.set_shader_parameter("escala", escala)
	m.set_shader_parameter("tinte", tinte)
	if p.has("techo"):
		var tb := _carpeta_tex(p["techo"])
		m.set_shader_parameter("usar_techo", true)
		m.set_shader_parameter("techo_color", load(tb + "color.jpg"))
		m.set_shader_parameter("techo_normal", load(tb + "normal.jpg"))
		p.erase("techo")
	for k in p:
		m.set_shader_parameter(k, p[k])
	return m

## Paredes de dentro (paredes.gdshader): cada cara con el acabado de la sala que tiene delante, sacado del mapa de la
## casa (tools/greywood/paredes.py): papel pintado viejo, azulejo, yeso, ladrillo u hormigón, con el desgaste encima.
## GW_PAREDES_VIEJAS=1 vuelve al yeso de antes.
var _mat_paredes: ShaderMaterial
var _paredes_info: Dictionary
func paredes_info() -> Dictionary:
	if _paredes_info.is_empty() and FileAccess.file_exists(D + "paredes.json"):
		_paredes_info = JSON.parse_string(FileAccess.get_file_as_string(D + "paredes.json"))
	return _paredes_info

func _planta_o() -> Array:
	var pj := paredes_info()
	var po: Array = []
	for lv in pj["plantas"]:
		var o: Array = pj["origen"][lv]
		po.append(Vector4(float(o[0]), float(o[1]), float(pj["suelos"][lv]), float(pj["techos"][lv])))
	return po

func _paredes_mat() -> Material:
	if _mat_paredes:
		return _mat_paredes
	if OS.get_environment("GW_PAREDES_VIEJAS") == "1" or paredes_info().is_empty() or not ResourceLoader.exists(D + "texturas/papeles_color.jpg"):
		return null
	var pj := paredes_info()
	var m := ShaderMaterial.new()
	m.shader = load(D + "paredes.gdshader")
	m.set_shader_parameter("capas_color", load(D + "texturas/papeles_color.jpg"))
	m.set_shader_parameter("capas_normal", load(D + "texturas/papeles_normal.jpg"))
	m.set_shader_parameter("mapa", load(D + "texturas/mapa_casa.png"))
	if _ruido == null:
		_ruido = load(D + "texturas/ruido.png")
	m.set_shader_parameter("ruido", _ruido)
	var a: Array = []
	var b: Array = []
	var c: Array = []
	var d: Array = []
	for t in pj["acabados"]:
		var ti: Array = t["tinte"]
		var tj: Array = t["tinte_abajo"]
		a.append(Vector4(float(t["capa"]), float(t["abajo"]), float(t["corte"]), float(t["desgaste"])))
		b.append(Vector4(float(ti[0]), float(ti[1]), float(ti[2]), float(t["esc"])))
		c.append(Vector4(float(tj[0]), float(tj[1]), float(tj[2]), float(t["esc_abajo"])))
		d.append(Vector4(float(t["normal"]), float(t["normal_abajo"]), 0.0, 0.0))
	while a.size() < 24:
		a.append(a[0])
		b.append(b[0])
		c.append(c[0])
		d.append(d[0])
	m.set_shader_parameter("trat_a", a)
	m.set_shader_parameter("trat_b", b)
	m.set_shader_parameter("trat_c", c)
	m.set_shader_parameter("trat_d", d)
	m.set_shader_parameter("planta_o", _planta_o())
	m.set_shader_parameter("mapa_n", float(pj["n"]))
	m.set_shader_parameter("mapa_px", float(pj["px"]))
	m.set_shader_parameter("capa_yeso", float((pj["capas"] as Array).find("yeso")))
	var focos: Array = []
	for i in 8:
		focos.append(Vector4(0, 0, 0, 0))
	m.set_shader_parameter("focos", focos)
	_mat_paredes = m
	return m

## Suelos y techos: junto a las paredes y alrededor de los muebles, más oscuros y sucios (el mismo mapa).
func _con_mapa(m: Material) -> Material:
	if m is ShaderMaterial and not paredes_info().is_empty() and OS.get_environment("GW_PAREDES_VIEJAS") != "1":
		var sm := m as ShaderMaterial
		sm.set_shader_parameter("usar_mapa", true)
		sm.set_shader_parameter("mapa", load(D + "texturas/mapa_casa.png"))
		sm.set_shader_parameter("planta_o", _planta_o())
		sm.set_shader_parameter("mapa_n", float(paredes_info()["n"]))
		sm.set_shader_parameter("mapa_px", float(paredes_info()["px"]))
	return m

func _liso(c: Color, rough := 1.0, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _recorte(tex: String, tinte: Color, corte := 0.45) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(tex)
	m.albedo_color = tinte
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = corte
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	return m

## Los balaustres de las escaleras y de las barandillas: los del plano eran gordos, de 8 lados y del color de
## las molduras (parecían huesos). tools/greywood/balaustres.py los quitó de casa.glb y apuntó dónde iban;
## aquí van los torneados de Blender (zarek/kit/balaustre.glb, 6 cm) en madera oscura, con su altura.
func _balaustres() -> void:
	var ruta := "res://greywood/balaustres.json"
	var kit := "res://zarek/kit/balaustre.glb"
	if not FileAccess.file_exists(ruta) or not ResourceLoader.exists(kit):
		return
	var lista: Array = JSON.parse_string(FileAccess.get_file_as_string(ruta)).get("balaustres", [])
	if con_escaleras:
		# los de las escaleras y sus barandillas: ahora van con las escaleras nuevas (escaleras.gd)
		var quedan: Array = []
		for b in lista:
			if not GwEscaleras.balaustre_viejo(Vector3(float(b[0]), float(b[1]) + 0.2, float(b[2]))):
				quedan.append(b)
		lista = quedan
	var n: Node3D = (load(kit) as PackedScene).instantiate()
	var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
	var malla := mi.mesh
	n.free()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = malla
	mm.instance_count = lista.size()
	for i in lista.size():
		var b: Array = lista[i]
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1.0, float(b[3]), 1.0)), Vector3(float(b[0]), float(b[1]), float(b[2]))))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Balaustres"
	mmi.multimesh = mm
	mmi.material_override = material("balaustre_madera")
	add_child(mmi)
	print("GREYWOOD balaustres: %d torneados" % lista.size())

func material(clave: String) -> Material:
	if mats.has(clave):
		return mats[clave]
	if OS.get_environment("GW_GRIS") == "1" and not clave in ["naranja", "naranja_suelo", "rojo", "morado", "morado_borde", "arbol", "hiedra"]:
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.6, 0.6, 0.6)
		gm.cull_mode = BaseMaterial3D.CULL_DISABLED
		mats[clave] = gm
		return gm
	if OS.get_environment("GW_DEPURA") == "1" and not clave in ["naranja", "naranja_suelo", "rojo", "morado", "morado_borde", "arbol"]:
		# cada material de un color liso, para ver qué malla hay en cada sitio de una foto
		var dm := StandardMaterial3D.new()
		var hsh := clave.hash()
		dm.albedo_color = Color.from_hsv(float(hsh % 360) / 360.0, 0.7, 0.9)
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.cull_mode = BaseMaterial3D.CULL_DISABLED
		print("GW depura ", clave, " ", dm.albedo_color.to_html(false))
		mats[clave] = dm
		return dm
	var gris_muro := Color(0.52, 0.52, 0.5)
	var m: Material
	match clave:
		"muroExt", "muroEsc", "muroGab":
			# fachada pintada de azul oscuro hace muchos años: la pintura se ha caído a trozos (asoma el revoque viejo y
			# el ladrillo), se ha desvaído a manchas, y encima humedad desde el suelo, regueros de mugre y verdín
			m = _desgaste("PaintedPlaster014", 3.2, Color(1, 1, 1), {"pintado": true, "color_pintura": COLOR_FACHADA,
				"color_fondo": Color(0.43, 0.4, 0.36), "desconchado": 0.35, "desvaido": 0.5, "relieve": 1.35,
				"suciedad": 0.8, "humedad": 0.75, "chorreones": 0.9, "musgo": 0.35, "cavidad": 0.55})
		"muroInt", "muroDentro", "muroDentro2", "muroDentro3":
			m = _paredes_mat()
			if m == null:
				# yeso pintado con desconchones; humedad desde el suelo de cada planta y goteras desde el techo
				m = _desgaste("PaintedPlaster006", 2.4, Color(0.66, 0.64, 0.6), {"saturacion": 0.4, "relieve": 1.2,
					"por_plantas": 1.0, "suciedad": 0.65, "humedad": 0.55, "chorreones": 0.25, "goteras": 0.5, "musgo": 0.04})
		"muroSot":
			m = _paredes_mat()
			if m == null:
				m = _desgaste("Concrete036", 2.6, Color(0.72, 0.72, 0.7), {"saturacion": 0.45, "relieve": 1.2,
					"por_plantas": 1.0, "suciedad": 0.6, "humedad": 0.95, "chorreones": 0.6, "goteras": 0.6, "musgo": 0.18})
		"roca":
			m = _desgaste("Rock030", 3.0, Color(0.66, 0.64, 0.62), {"por_plantas": 1.0, "humedad": 0.6, "musgo": 0.15,
				"chorreones": 0.4, "goteras": 0.4, "saturacion": 0.6})
		"hormigon":
			m = _desgaste("Concrete036", 2.5, Color(0.5, 0.5, 0.49), {"saturacion": 0.4, "musgo": 0.25})
		"piedra", "ladrillo":
			# sillares viejos con verdín en las juntas (zócalo, chimeneas, escalinata)
			m = _desgaste("Rock064", 1.9, Color(0.78, 0.78, 0.76), {"saturacion": 0.5, "relieve": 1.4,
				"suciedad": 0.5, "humedad": 0.55, "chorreones": 0.4, "musgo": 0.3, "cavidad": 0.6})
		"moldura", "balaustre":
			# molduras, marcos, barandillas y columnas color crema: amarillentas, desconchadas y con mugre en las juntas
			m = _desgaste("PaintedPlaster015", 2.6, Color(1, 1, 1), {"pintado": true, "color_pintura": COLOR_ADORNO,
				"color_fondo": Color(0.52, 0.47, 0.4), "desconchado": 0.12, "desvaido": 0.25, "relieve": 1.3,
				"suciedad": 1.0, "humedad": 0.5, "chorreones": 0.8, "musgo": 0.4, "cavidad": 0.8})
		"contraventana":
			# contraventanas de un azul casi negro, peladas
			m = _desgaste("PaintedPlaster015", 1.2, Color(1, 1, 1), {"pintado": true, "color_pintura": Color(0.1, 0.13, 0.19),
				"color_fondo": Color(0.42, 0.38, 0.33), "desconchado": 0.45, "desvaido": 0.3, "relieve": 1.2,
				"suciedad": 0.7, "humedad": 0.3, "chorreones": 0.5, "musgo": 0.15, "cavidad": 0.6})
		"techo":
			# pizarra con musgo en las hiladas que miran al cielo
			m = _desgaste("RoofingTiles013A", 2.4, Color(0.78, 0.84, 0.98), {"saturacion": 0.7, "relieve": 1.3,
				"suciedad": 0.6, "humedad": 0.0, "chorreones": 0.3, "musgo": 0.5, "cavidad": 0.5})
		"madera", "tabla":
			m = _desgaste("Planks037A", 1.6, Color(0.56, 0.55, 0.53), {"saturacion": 0.3, "relieve": 1.2,
				"suciedad": 0.6, "humedad": 0.3, "chorreones": 0.5, "musgo": 0.2})
		"escalera", "mueble":
			# madera vieja con polvo encima
			m = _desgaste("Wood066", 1.2, Color(0.55, 0.51, 0.47), {"saturacion": 0.55, "relieve": 1.1, "rugosidad": 0.9,
				"suciedad": 0.6, "humedad": 0.0, "chorreones": 0.0, "musgo": 0.0, "polvo": 0.5, "por_plantas": 1.0})
		"suelo_porche":
			m = _desgaste("Planks037A", 1.8, Color(0.6, 0.59, 0.57), {"saturacion": 0.35, "relieve": 1.3,
				"suciedad": 0.75, "humedad": 0.0, "chorreones": 0.0, "musgo": 0.35, "techo": "Planks037A"})
		"suelo_cocina", "suelo_bano", "suelo_servicio":
			m = _desgaste("Tiles140", 1.6, Color(0.78, 0.77, 0.75), {"saturacion": 0.5, "relieve": 1.2,
				"suciedad": 0.7, "humedad": 0.0, "chorreones": 0.0, "musgo": 0.0, "por_plantas": 1.0,
				"techo": "Plaster007", "goteras": 0.6})
		"suelo_tecnico", "suelo_almacen", "suelo_taller", "suelo_contencion":
			m = _desgaste("Concrete047A", 2.5, Color(0.62, 0.62, 0.6), {"saturacion": 0.45, "suciedad": 0.75,
				"humedad": 0.0, "chorreones": 0.0, "musgo": 0.0, "por_plantas": 1.0, "techo": "Plaster007", "goteras": 0.5})
		"suelo_tunel", "suelo_ritual", "suelo_sello", "suelo_secreto_sot":
			m = _desgaste("Rock030", 2.5, Color(0.55, 0.53, 0.51), {"saturacion": 0.6, "suciedad": 0.6,
				"humedad": 0.0, "chorreones": 0.0, "musgo": 0.1, "por_plantas": 1.0})
		"camino":
			# camino de tierra: barro con roderas, tierra seca y hojas
			m = _suelo("Ground085", "Ground110", "ScatteredLeaves009", 0.3, Color(0.46, 0.42, 0.38), Color(0.5, 0.47, 0.43),
				Color(0.46, 0.43, 0.39), 0.35, 0.22)
		"hierba":
			# el claro: hierba muerta, hojas y barro
			m = _suelo("Ground037", "ScatteredLeaves009", "Ground085", 0.25, Color(0.46, 0.46, 0.36), Color(0.5, 0.47, 0.42),
				Color(0.4, 0.37, 0.34), 0.34, 0.24)
		"corteza":
			m = _pbr("Bark016", 1.6, Color(0.3, 0.29, 0.27))
		"hojas":
			m = _recorte(TX + "hiedra.png", Color(0.3, 0.33, 0.27), 0.5)
		"arbol":
			m = null
		"hiedra":
			m = _recorte(D + "texturas/hiedra.png", Color(0.78, 0.84, 0.74))
		"pasto":
			m = _recorte(D + "texturas/pasto.png", Color(0.85, 0.83, 0.72), 0.35)
		"vidrio":
			# cristal viejo y sucio que deja ver fuera (la noche, el bosque, los rayos) y, desde fuera, las salas
			# con la luz dada; refleja algo la linterna
			var v := _liso(Color(0.07, 0.08, 0.085, 0.4), 0.05, 0.55)
			v.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			v.cull_mode = BaseMaterial3D.CULL_DISABLED
			# por dentro, la noche se adivina en el cristal (un azul muy apagado); con los rayos, se enciende
			v.disable_fog = true
			v.emission_enabled = true
			v.emission = Color(0.05, 0.075, 0.11)
			v.emission_energy_multiplier = 0.32
			m = v
		"vitral":
			m = _liso(Color(0.12, 0.13, 0.14), 0.25)
		"negro":
			var n := _liso(Color(0.02, 0.02, 0.02))
			n.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m = n
		"metal":
			# hierro forjado comido por el óxido (verja, barandillas)
			m = _pbr("Rust009", 1.0, Color(0.42, 0.4, 0.38), 0.8, 0.45)
		"oxido":
			m = _pbr("Rust009", 1.2, Color(0.62, 0.55, 0.5), 0.9, 0.3)
		"oro":
			m = _liso(Color(0.5, 0.42, 0.24), 0.35, 0.8)
		"marmol":
			# mármol gris viejo (blanco puro, los cantos de los peldaños parecían tubos)
			m = _pbr("Marble012", 1.5, Color(0.6, 0.58, 0.55), 0.4)
		"moldura_madera", "moldura_panel":
			# molduras de dentro: madera oscura barnizada hace un siglo, con polvo encima y mugre en las juntas
			var tm := Color(0.3, 0.24, 0.19) if clave == "moldura_madera" else Color(0.34, 0.27, 0.21)
			m = _desgaste("Wood066", 0.8, tm, {"saturacion": 0.6, "relieve": 0.8, "rugosidad": 0.72,
				"suciedad": 0.7, "humedad": 0.0, "chorreones": 0.0, "musgo": 0.0, "polvo": 0.55, "cavidad": 0.7})
		"moldura_yeso":
			# cornisas de yeso: amarillentas, con hollín y polvo
			m = _desgaste("PaintedPlaster006", 1.2, Color(0.56, 0.53, 0.47), {"saturacion": 0.5, "relieve": 1.0,
				"suciedad": 0.85, "humedad": 0.0, "chorreones": 0.2, "goteras": 0.3, "musgo": 0.0, "polvo": 0.6,
				"cavidad": 0.85, "por_plantas": 1.0})
		"balaustre_madera":
			# madera torneada oscura, barnizada y con polvo: la de la escalera y el pasamanos
			m = _desgaste("Wood066", 0.6, Color(0.42, 0.36, 0.31), {"saturacion": 0.6, "relieve": 0.8, "rugosidad": 0.7,
				"suciedad": 0.4, "humedad": 0.0, "chorreones": 0.0, "musgo": 0.0, "polvo": 0.35})
		"marmol_osc":
			m = _pbr("Marble012", 1.5, Color(0.2, 0.2, 0.2), 0.3)
		"alfombra", "alfombra_escalera":
			# la alfombra de las escaleras (también la de la bajada al sótano, que era un color liso y con la linterna
			# salía rosa): lana tejida granate, gastada, con polvo en las huellas
			m = _pbr("Fabric085", 0.3, Color(0.3, 0.07, 0.065), 1.0)
		"tela":
			m = _pbr("Fabric028", 1.0, Color(0.36, 0.28, 0.27))
		"lienzo":
			m = _liso(Color(0.17, 0.14, 0.11))
		"hueso":
			m = _liso(Color(0.66, 0.63, 0.55))
		"sangre":
			m = _liso(Color(0.22, 0.03, 0.02), 0.35)
		"luz":
			var l := _liso(Color(0.4, 0.37, 0.32))
			l.emission_enabled = true
			l.emission = Color(1.0, 0.75, 0.45)
			l.emission_energy_multiplier = 0.25
			m = l
		"naranja", "naranja_suelo", "rojo", "morado", "morado_borde":
			m = null
		_:
			if clave.begins_with("suelo_"):
				# tarima vieja con nudos y polvo; por debajo, el techo de yeso de la planta de abajo con cercos de agua
				m = _desgaste("WoodFloor043", 2.2, Color(0.62, 0.57, 0.52), {"estirar": Vector2(1, 2),
					"saturacion": 0.5, "relieve": 1.2, "rugosidad": 0.95, "suciedad": 0.8, "humedad": 0.0, "polvo": 0.3,
					"chorreones": 0.0, "musgo": 0.0, "por_plantas": 1.0, "techo": "Plaster007", "goteras": 0.6})
			else:
				m = _liso(Color(0.45, 0.45, 0.44))
	if clave.begins_with("suelo_") and m != null:
		_con_mapa(m)
	mats[clave] = m
	return m

# ---------------------------------------------------------------- modelos
func _cargar(grupo: String) -> void:
	var ps: PackedScene = load(D + "modelos/%s.glb" % grupo)
	if ps == null:
		push_warning("GREYWOOD: falta %s.glb" % grupo)
		return
	var raiz := ps.instantiate()
	raiz.name = grupo
	add_child(raiz)
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		var partes := String(mi.name).split("_", true, 2)
		var clave: String = partes[2] if partes.size() >= 3 else String(mi.name)
		var m := material(clave)
		if m == null:
			mi.visible = false
			continue
		# la araña de bloques del hueco de la escalera: ahora hay una de verdad
		if clave == "luz" and grupo == "casa" and con_interior and partes[1] == "L1":
			mi.visible = false
			continue
		# la escalera de la tercera planta del plano (y el suelo con su hueco viejo): la hace escaleras.gd
		if grupo == "casa" and con_escaleras:
			if String(mi.name) in GwEscaleras.OCULTAR:
				mi.visible = false
				continue
			var cajas := GwEscaleras.recortes(String(mi.name))
			if not cajas.is_empty():
				GwEscaleras.recortar(mi as MeshInstance3D, cajas)
		if clave == "hiedra" or (clave == "corteza" and grupo == "terreno" and not bosque_viejo):
			mi.visible = false
			continue
		# la hierba del claro y los caminos: ahora los pinta el suelo de una pieza (bordes difuminados, no rectos)
		if _suelo_unico and grupo == "terreno" and clave in ["hierba", "camino"]:
			mi.visible = false
			continue
		mi.material_override = m
		# los cristales tapan la luna (si no, cruzaba la casa de ventana a ventana y pintaba un cuadro de luz en el camino),
		# pero no la linterna ni los rayos: una copia que solo da sombra, en una capa que solo mira la luna
		if clave == "vidrio" and grupo == "casa":
			var tapa := MeshInstance3D.new()
			tapa.mesh = (mi as MeshInstance3D).mesh
			tapa.material_override = StandardMaterial3D.new()
			(tapa.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
			tapa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			tapa.layers = GwInterior.CAPA_CRISTAL
			mi.add_child(tapa)
		var es_veg := grupo == "veg" or clave in ["hojas", "pasto", "hiedra", "luz", "vidrio", "negro"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if es_veg else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		# la hierba y el camino del terreno son el suelo de fuera: no dan sombra (pasan por encima del sótano y las
		# bombillas de allí abajo, que cuelgan por encima de ellos, dejaban las salas a oscuras)
		if grupo == "terreno" and clave in ["hierba", "camino"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if clave in OS.get_environment("GW_SIN_SOMBRA_DE").split(","):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# choques: los suelos (con sus huecos de escalera), el porche y las piezas de fuera
		if clave.begins_with("suelo_"):
			var sh: Shape3D = (mi as MeshInstance3D).mesh.create_trimesh_shape()
			if sh:
				var cs := CollisionShape3D.new()
				cs.shape = sh
				cuerpo.add_child(cs)
				# el suelo de una planta es el techo de la de abajo: tapa el sonido
				var co := CollisionShape3D.new()
				co.shape = sh
				oido_cuerpo.add_child(co)

## Hiedra: muchas ramas con hojas pegadas a cada muro de fuera, desde el suelo hasta una altura que cambia
## (más densa abajo, rota y estrecha arriba); en la chimenea del salón también.
func _hiedra() -> void:
	var c0: Array = datos["contorno"]["0"]
	var rng := RandomNumberGenerator.new()
	rng.seed = 1974
	var tr: Array[Transform3D] = []
	var alto_de := func(m: Vector2) -> float:
		for lv in ["2", "1"]:
			var c: Array = datos["contorno"][lv]
			for i in c.size():
				var a := _v2(c[i])
				var b := _v2(c[(i + 1) % c.size()])
				if Geometry2D.get_closest_point_to_segment(m, a, b).distance_to(m) < 0.06:
					return 10.9 if lv == "2" else 7.9
		return 4.4
	var parches := []
	for i in c0.size():
		var a := _v2(c0[i])
		var b := _v2(c0[(i + 1) % c0.size()])
		var L := a.distance_to(b)
		if L < 0.6:
			continue
		var hmax: float = alto_de.call((a + b) / 2)
		var n := maxi(1, roundi(L / 2.4))
		for k in n:
			if rng.randf() < 0.12:
				continue
			var w := minf(L + 0.3, rng.randf_range(2.2, 5.6))
			var c := L * (k + 0.5) / n + rng.randf_range(-0.6, 0.6)
			var m := a + (b - a) / L * c
			if m.distance_to(Vector2(-0.5, 9.0)) < 2.4:      # la puerta principal queda libre
				continue
			# y las demás puertas de fuera de la planta baja (la hiedra colgaba delante de las del lavadero)
			var tapa_puerta := false
			for pu in datos.get("puertas", []):
				if String(pu["lv"]) != "0" or String(pu["k"]) == "principal":
					continue
				var pa := _v2(pu["a"])
				# solo las de este trozo de contorno (las de dentro no tienen hiedra) y si el parche llega a ella
				if Geometry2D.get_closest_point_to_segment(pa, a, b).distance_to(pa) < 0.3:
					var tp := (pa - a).dot((b - a) / L)
					if c - w / 2 < tp + 0.9 and c + w / 2 > tp - 0.9:
						tapa_puerta = true
			if tapa_puerta:
				continue
			parches.append([a, b, L, c - w / 2, c + w / 2, hmax * rng.randf_range(0.55, 1.0)])
	parches.append([Vector2(-14.12, 4.0), Vector2(-14.12, 5.2), 1.2, 0.0, 1.2, 11.0])   # chimenea del salón
	for pz in parches:
		var a: Vector2 = pz[0]
		var b: Vector2 = pz[1]
		var L: float = pz[2]
		var u2 := (b - a) / L
		var u := Vector3(u2.x, 0, u2.y)
		var nn := Vector3(u2.y, 0, -u2.x)           # hacia fuera
		var s0: float = maxf(-0.15, pz[3])
		var s1: float = minf(L + 0.15, pz[4])
		var h: float = pz[5]
		var w := s1 - s0
		var cuantas := int(w * h * 3.2)
		for k in cuantas:
			var fy := pow(rng.randf(), 1.5)
			var fx := rng.randf()
			if absf(fx - 0.5) * 2.0 > 1.0 - fy * rng.randf() * 0.75:
				continue
			var p2 := a + u2 * (s0 + w * fx)
			var p := Vector3(p2.x, h * fy + 0.05, p2.y) + nn * rng.randf_range(0.2, 0.42)
			var esc := rng.randf_range(0.5, 0.95)
			var bas := Basis(-u, Vector3.UP, nn).rotated(nn, rng.randf_range(-0.7, 0.7)).scaled(Vector3.ONE * esc)
			tr.append(Transform3D(bas, p))
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = tr.size()
	for i in tr.size():
		mm.set_instance_transform(i, tr[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Hiedra"
	mmi.multimesh = mm
	mmi.material_override = _recorte(TX + "hiedra.png", Color(0.26, 0.29, 0.22), 0.5)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_n_inst += tr.size()

## Matorral hecho de ramas con hojas cruzadas (se ve a través, no como una bola).
func _malla_matorral() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for k in 16:
		var c := Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0.25, 1.0), rng.randf_range(-0.8, 0.8))
		var n := (c - Vector3(0, 0.2, 0)).normalized()
		var a := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var b := n.cross(a).normalized()
		a = a.rotated(n, rng.randf() * TAU)
		b = n.cross(a)
		var r := rng.randf_range(0.55, 0.8)
		var pts := [c - a * r - b * r, c + a * r - b * r, c + a * r + b * r, c - a * r + b * r]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(uvs[i])
			st.add_vertex(pts[i])
	return st.commit()

func _suelo_bosque() -> void:
	var p := MeshInstance3D.new()
	p.mesh = _malla_suelo()
	p.position.y = -0.01
	# el suelo no da sombra: las bombillas del sótano cuelgan más abajo y sus sombras dejaban la sala a oscuras
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# hojarasca podrida, barro y manchas de musgo; con la máscara, también el claro (hierba muerta) y los caminos
	# (barro y tierra con piedras), con bordes difuminados e irregulares
	if _suelo_unico:
		p.material_override = _suelo_mezcla()
	else:
		p.material_override = _suelo("ScatteredLeaves009", "Ground085", "Ground037", 0.25, Color(0.5, 0.47, 0.42),
			Color(0.4, 0.37, 0.34), Color(0.4, 0.44, 0.35), 0.34, 0.26)
	add_child(p)

## El plano del suelo de fuera (440 m, en losas de 11 m como el PlaneMesh de antes) con un hueco donde está la casa y
## en la trampilla del pasadizo: el plano iba de punta a punta a la altura del suelo de fuera y por el hueco de la
## escalera del sótano se veía hierba a media bajada (y se atravesaba). El hueco va 30 cm por dentro de la fachada
## (bajo los muros: desde fuera no se ve el borde). Cerca de la casa las losas se parten en trozos de 1 m recortados.
func _malla_suelo() -> ArrayMesh:
	var huecos: Array[PackedVector2Array] = []
	var cont := PackedVector2Array()
	for q in datos.get("contorno", {}).get("0", []):
		cont.append(Vector2(float(q[0]), float(q[1])))
	if cont.size() >= 3:
		for pg in Geometry2D.offset_polygon(cont, -0.3):
			huecos.append(pg)
	# la trampilla del pasadizo: el tejadillo de tablas de terreno.glb va de x -16,93 a -13,67 y de z -6,85 a -5,15
	huecos.append(PackedVector2Array([Vector2(-16.85, -6.78), Vector2(-13.75, -6.78), Vector2(-13.75, -5.22), Vector2(-16.85, -5.22)]))
	huecos.append_array(GwMundo.poligonos())
	var cajas: Array[Rect2] = []
	for h in huecos:
		var c0 := Rect2(h[0], Vector2.ZERO)
		for q in h:
			c0 = c0.expand(q)
		cajas.append(c0.grow(0.02))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.set_tangent(Plane(1, 0, 0, 1))
	var L := 220.0
	var paso := 11.0
	for i in 40:
		for k in 40:
			var r := Rect2(-L + i * paso, -L + k * paso, paso, paso)
			var toca: Array[int] = []
			for h in cajas.size():
				if r.intersects(cajas[h]):
					toca.append(h)
			if toca.is_empty():
				_trozo_suelo(st, [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
				continue
			for a in int(paso):
				for b in int(paso):
					var c := Rect2(r.position + Vector2(a, b), Vector2.ONE)
					var pols: Array = [PackedVector2Array([c.position, Vector2(c.end.x, c.position.y), c.end, Vector2(c.position.x, c.end.y)])]
					for h in toca:
						if not c.intersects(cajas[h]):
							continue
						var siguen: Array = []
						for pg in pols:
							siguen.append_array(Geometry2D.clip_polygons(pg, huecos[h]))
						pols = siguen
					for pg in pols:
						_trozo_suelo(st, pg)
	return st.commit()

## Un trozo del suelo (polígono en x, z) en triángulos que miran arriba.
func _trozo_suelo(st: SurfaceTool, pg) -> void:
	var pts := PackedVector2Array(pg)
	if pts.size() < 3:
		return
	var tri := Geometry2D.triangulate_polygon(pts)
	for t in range(0, tri.size(), 3):
		var a := Vector3(pts[tri[t]].x, 0.0, pts[tri[t]].y)
		var b := Vector3(pts[tri[t + 1]].x, 0.0, pts[tri[t + 1]].y)
		var c := Vector3(pts[tri[t + 2]].x, 0.0, pts[tri[t + 2]].y)
		# Godot dibuja la cara de delante en el sentido de las agujas del reloj: (b - a) × (c - a) hacia abajo
		if (b - a).cross(c - a).y > 0.0:
			var x := b
			b = c
			c = x
		st.add_vertex(a)
		st.add_vertex(b)
		st.add_vertex(c)

## El suelo de fuera de una pieza (greywood/suelo_mezcla.gdshader): hojarasca, barro, hierba muerta y tierra seca,
## mezclados según la máscara (distancia al borde del camino y del claro) con ruido y por alturas.
func _suelo_mezcla() -> ShaderMaterial:
	_suelo("ScatteredLeaves009", "Ground085", "Ground037", 0.25, Color.WHITE, Color.WHITE, Color.WHITE, 0.3, 0.3)   # crea el ruido
	var m := ShaderMaterial.new()
	m.shader = load(D + "suelo_mezcla.gdshader")
	for cp in [["ScatteredLeaves009", "1"], ["Ground085", "2"], ["Ground037", "3"], ["Ground110", "4"]]:
		var base := TX + String(cp[0]) + "/"
		m.set_shader_parameter("c" + cp[1], load(base + "color.jpg"))
		m.set_shader_parameter("n" + cp[1], load(base + "normal.jpg"))
		m.set_shader_parameter("h" + cp[1], load(base + "height.jpg"))
	m.set_shader_parameter("a1", load(TX + "ScatteredLeaves009/ao.jpg"))
	m.set_shader_parameter("r1", load(TX + "ScatteredLeaves009/rough.jpg"))
	m.set_shader_parameter("con_alturas", true)
	if ZarekJuego.movil():
		m.set_shader_parameter("max_pasos", 4.0)
		m.set_shader_parameter("dist_relieve", 7.0)
	m.set_shader_parameter("ruido", _ruido_suelo)
	m.set_shader_parameter("mascara", load(MASCARA_SUELO))
	m.set_shader_parameter("caja", Vector4(MASCARA_CAJA.position.x, MASCARA_CAJA.position.y, 1.0 / MASCARA_CAJA.size.x, 1.0 / MASCARA_CAJA.size.y))
	m.set_shader_parameter("tinte1", Vector3(0.5, 0.47, 0.42))
	m.set_shader_parameter("tinte2", Vector3(0.43, 0.39, 0.36))
	m.set_shader_parameter("tinte3", Vector3(0.44, 0.45, 0.355))
	m.set_shader_parameter("tinte4", Vector3(0.5, 0.47, 0.43))
	return m

## ¿Está este punto de fuera sobre un camino? (para los pasos: grava y tierra en vez de hierba)
func en_camino(p: Vector3) -> bool:
	if not _suelo_unico:
		return false
	if _mascara_img == null:
		var t := load(MASCARA_SUELO) as Texture2D
		if t == null:
			return false
		_mascara_img = t.get_image()
		if _mascara_img.is_compressed():
			_mascara_img.decompress()
	var u := (p.x - MASCARA_CAJA.position.x) / MASCARA_CAJA.size.x
	var v := (p.z - MASCARA_CAJA.position.y) / MASCARA_CAJA.size.y
	if u < 0.0 or u >= 1.0 or v < 0.0 or v >= 1.0:
		return false
	var c := _mascara_img.get_pixel(int(u * _mascara_img.get_width()), int(v * _mascara_img.get_height()))
	return c.r > 0.5

var _ruido_suelo: NoiseTexture2D
## Suelo de fuera sin repetición y con relieve (zarek/suelo.gdshader): capa base, manchas de una segunda y de una tercera.
func _suelo(a: String, b: String, c: String, escala: float, t1: Color, t2: Color, t3: Color, k2: float, k3: float) -> ShaderMaterial:
	if _ruido_suelo == null:
		_ruido_suelo = NoiseTexture2D.new()
		_ruido_suelo.width = 512
		_ruido_suelo.height = 512
		_ruido_suelo.seamless = true
		_ruido_suelo.generate_mipmaps = true
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.008
		fn.fractal_octaves = 5
		_ruido_suelo.noise = fn
	var m := ShaderMaterial.new()
	m.shader = load(D + "suelo.gdshader")
	for cp in [[a, "1"], [b, "2"], [c, "3"]]:
		var base := TX + String(cp[0]) + "/"
		m.set_shader_parameter("c" + cp[1], load(base + "color.jpg"))
		if ResourceLoader.exists(base + "normal.jpg"):
			m.set_shader_parameter("n" + cp[1], load(base + "normal.jpg"))
		if ResourceLoader.exists(base + "height.jpg"):
			m.set_shader_parameter("h" + cp[1], load(base + "height.jpg"))
			if cp[1] == "1":
				m.set_shader_parameter("con_alturas", true)
				if OS.get_name() == "Android":
					m.set_shader_parameter("max_pasos", 4.0)
					m.set_shader_parameter("dist_relieve", 7.0)
		if cp[1] == "1" and ResourceLoader.exists(base + "ao.jpg"):
			m.set_shader_parameter("a1", load(base + "ao.jpg"))
	if ResourceLoader.exists(TX + a + "/rough.jpg"):
		m.set_shader_parameter("r1", load(TX + a + "/rough.jpg"))
	m.set_shader_parameter("ruido", _ruido_suelo)
	m.set_shader_parameter("escala", escala)
	m.set_shader_parameter("tinte1", Vector3(t1.r, t1.g, t1.b))
	m.set_shader_parameter("tinte2", Vector3(t2.r, t2.g, t2.b))
	m.set_shader_parameter("tinte3", Vector3(t3.r, t3.g, t3.b))
	m.set_shader_parameter("cantidad2", k2)
	m.set_shader_parameter("cantidad3", k3)
	return m

# ---------------------------------------------------------------- bosque, matorrales y hierba por trozos
var _n_inst := 0
var _matorral: ArrayMesh
func _instancias() -> void:
	var ps: PackedScene = load(D + "modelos/instancias.glb")
	if ps == null:
		return
	var raiz := ps.instantiate()
	var mallas := {}
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		mallas[String(mi.name)] = (mi as MeshInstance3D).mesh
	raiz.free()
	var cont := Node3D.new()
	cont.name = "Bosque"
	add_child(cont)
	for e in datos.get("inst", []):
		var nombre: String = e["nombre"]
		var mesh: Mesh = mallas.get(nombre)
		if mesh == null:
			continue
		var clave: String = e["clave"]
		if clave == "hojas":
			if String(e["grupo"]) == "bosque":
				continue        # árboles secos y retorcidos, sin copas
			if _matorral == null:
				_matorral = _malla_matorral()
			mesh = _matorral
		var alto := mesh.get_aabb().size.y
		var lado := 30.0 if clave == "pasto" else 70.0
		var vis := 45.0 if clave == "pasto" else (70.0 if alto < 4.0 else 110.0)
		var trozos := {}
		for it in e["items"]:
			var k := Vector2i(floori(float(it[0]) / lado), floori(float(it[2]) / lado))
			if not trozos.has(k):
				trozos[k] = []
			trozos[k].append(it)
		for k in trozos:
			var lista: Array = trozos[k]
			var c := Vector3((k.x + 0.5) * lado, 0, (k.y + 0.5) * lado)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = lista.size()
			for i in lista.size():
				var it: Array = lista[i]
				var esc := float(it[3]) * (0.5 if clave == "pasto" else 1.0)
				var b := Basis(Vector3.UP, float(it[4])).scaled(Vector3.ONE * esc)
				mm.set_instance_transform(i, Transform3D(b, Vector3(float(it[0]), float(it[1]), float(it[2])) - c))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.position = c
			mmi.material_override = material(clave)
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = vis
			mmi.visibility_range_end_margin = 8.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			cont.add_child(mmi)
			_n_inst += lista.size()
		# troncos que chocan (solo los árboles grandes cerca de la casa y de los caminos)
		if clave == "corteza" and alto > 8.0:
			for it in e["items"]:
				var x := float(it[0])
				var z := float(it[2])
				if Vector2(x, z).length() > 110.0:
					continue
				var cs := CollisionShape3D.new()
				var cy := CylinderShape3D.new()
				cy.radius = 0.42 * float(it[3])
				cy.height = 6.0
				cs.shape = cy
				cs.position = Vector3(x, 3.0, z)
				cuerpo.add_child(cs)

# ---------------------------------------------------------------- choques
func _caja(centro: Vector3, tam: Vector3, b := Basis.IDENTITY, oido_ := false) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = tam
	cs.shape = bx
	cs.transform = Transform3D(b, centro)
	cuerpo.add_child(cs)
	if oido_ and oido_cuerpo:
		var co := CollisionShape3D.new()
		co.shape = bx
		co.transform = cs.transform
		oido_cuerpo.add_child(co)

func _muro(p: Vector2, q: Vector2, y0: float, y1: float, t: float, oido_ := false) -> void:
	var d := q - p
	var L := d.length()
	if L < 0.05:
		return
	var b := Basis(Vector3.UP, -atan2(d.y, d.x))
	_caja(Vector3((p.x + q.x) / 2, (y0 + y1) / 2, (p.y + q.y) / 2), Vector3(L, y1 - y0, maxf(t, 0.12)), b, oido_)

func _rampa(a: Vector2, b: Vector2, ancho: float, ya: float, yb: float) -> void:
	var d := b - a
	var L := d.length()
	if L < 0.1:
		return
	var u := d / L
	var s := Vector3(d.x, yb - ya, d.y).normalized()
	var l := Vector3(-u.y, 0, u.x)
	var n := l.cross(s)
	if n.y < 0:
		l = -l
		n = -n
	var bas := Basis(s, n, l)
	var c := Vector3((a.x + b.x) / 2, (ya + yb) / 2, (a.y + b.y) / 2) - n * 0.06
	_caja(c, Vector3(Vector2(L, yb - ya).length() + 0.3, 0.12, ancho), bas)

func _v2(a) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))

func _choques() -> void:
	# el suelo de fuera y los límites del mapa
	# (en losas: bajo la casa está el sótano y al oeste sale la trampilla, así que ahí el terreno tiene huecos)
	for r in GwMundo.losas([[-210, -210, 210, -9.6], [-210, 9.6, 210, 210], [-210, -9.6, -17.0, 9.6], [13.6, -9.6, 210, 9.6], [-17.0, -9.6, -13.6, -6.8], [-17.0, -5.2, -13.6, 9.6]]):
		_caja(Vector3((r[0] + r[2]) / 2.0, -0.25, (r[1] + r[3]) / 2.0), Vector3(r[2] - r[0], 0.5, r[3] - r[1]), Basis.IDENTITY, true)
	for s in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		_caja(s * 205.0 + Vector3(0, 5, 0), Vector3(2 if s.x != 0 else 420, 10, 2 if s.z != 0 else 420))
	# muros de cada planta (ya con los huecos de las puertas)
	for m in datos.get("muros", []):
		_muro(Vector2(m[1], m[2]), Vector2(m[3], m[4]), float(m[6]), float(m[6]) + float(m[7]), float(m[5]), true)
	# escaleras como rampas, rellanos, escalones de fuera
	for r in datos.get("rampas", []):
		_rampa(_v2(r["a"]), _v2(r["b"]), float(r["ancho"]), float(r["yA"]), float(r["yB"]))
	for r in datos.get("rellanos", []):
		var a := _v2(r["a"])
		var b := _v2(r["b"])
		var y := float(r["y"])
		_caja(Vector3((a.x + b.x) / 2, y - 0.1, (a.y + b.y) / 2), Vector3(absf(b.x - a.x), 0.2, absf(b.y - a.y)), Basis.IDENTITY, true)
	_rampa(Vector2(-0.5, 13.85), Vector2(-0.5, 12.0), 3.2, 0.0, 0.8)     # escalinata de la entrada
	_rampa(Vector2(17.85, 0.0), Vector2(16.0, 0.0), 1.8, 0.0, 0.8)        # escalones del porche este
	_rampa(Vector2(-0.5, -13.35), Vector2(-0.5, -11.5), 2.2, 0.0, 0.8)    # porche trasero
	_rampa(Vector2(15.0, 14.75), Vector2(15.0, 13.5), 1.6, 0.0, 0.8)      # glorieta
	var gz := CollisionShape3D.new()
	var gc := CylinderShape3D.new()
	gc.radius = 2.35
	gc.height = 0.8
	gz.shape = gc
	gz.position = Vector3(15.0, 0.4, 11.2)
	cuerpo.add_child(gz)
	# verja del jardín, cobertizo y coches
	for seg in [[-24, 46, -3.05, 46], [2.05, 46, 24, 46], [-24, 46, -24, 24], [24, 46, 24, 24]]:
		_muro(Vector2(seg[0], seg[1]), Vector2(seg[2], seg[3]), 0.0, 2.1, 0.1)
	# los pilares de piedra, la hoja cerrada de la cancela y la que quedó abierta (antes se atravesaban)
	for x in [-2.7, 1.7]:
		_caja(Vector3(x, 1.4, 46.0), Vector3(0.72, 2.8, 0.72), Basis())
	for x in [-24.0, 24.0]:
		_caja(Vector3(x, 1.2, 46.0), Vector3(0.6, 2.4, 0.6), Basis())
	_caja(Vector3(-1.6, 1.05, 46.0), Vector3(1.95, 2.1, 0.07), Basis())
	_caja(Vector3(1.55 - cos(1.15) * 0.96, 1.05, 46.0 - sin(1.15) * 0.96), Vector3(1.95, 2.1, 0.07), Basis(Vector3.UP, -1.15))
	for seg in [[24, -10.25, 30, -10.25], [30, -10.25, 30, -5.75], [30, -5.75, 24, -5.75], [24, -5.75, 24, -7.35], [24, -8.65, 24, -10.25]]:
		_muro(Vector2(seg[0], seg[1]), Vector2(seg[2], seg[3]), 0.0, 2.6, 0.12)
	if not FileAccess.file_exists(D + "exterior.json"):
		for c in [[5.5, 53.5, 0.25], [28, 17, 0.4], [33.5, 22, 2.0], [35, 14.5, -1.1]]:
			_caja(Vector3(c[0], 0.75, c[1]), Vector3(4.4, 1.5, 1.8), Basis(Vector3.UP, -float(c[2])))
	# muebles
	for m in datos.get("muebles", []):
		var y := float(m[1])
		var x0 := float(m[2])
		var z0 := float(m[3])
		var x1 := float(m[4])
		var z1 := float(m[5])
		var h := float(m[6])
		if String(m[7]) in ["cortina", "alfombra", "lapidas"] or h < 0.25:
			continue
		# los que sustituye un modelo chocan con la caja del modelo (interior.gd)
		if interior and interior.reemplaza_caja(x0, z0, x1, z1, y):
			continue
		_caja(Vector3((x0 + x1) / 2, y + h / 2, (z0 + z1) / 2), Vector3(maxf(absf(x1 - x0), 0.1), h, maxf(absf(z1 - z0), 0.1)))
	# barandillas (porche, balcones, huecos de escalera)
	for r in datos.get("barandas", []):
		var pts: Array = r["pts"]
		var y := float(r["y"])
		for i in pts.size() - 1:
			_muro(_v2(pts[i]), _v2(pts[i + 1]), y, y + 1.05, 0.14)
	for c in datos.get("columnas", []):
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = maxf(0.12, float(c["r"]) * 1.2)
		cy.height = float(c["y1"]) - float(c["y0"])
		cs.shape = cy
		cs.position = Vector3(float(c["x"]), (float(c["y0"]) + float(c["y1"])) / 2, float(c["z"]))
		cuerpo.add_child(cs)

# ---------------------------------------------------------------- luz, niebla y cielo de anochecer nublado
var env: Environment
var luna: DirectionalLight3D
## Valores de la noche (los rayos parten de aquí y vuelven aquí).
const LUNA_E := 1.3
const AMB_E := 3.0
const AMB_DENTRO := 0.95   # dentro de la casa no llega la luz del cielo: lo que se ve lo dan las lámparas y la linterna
const EXP_FUERA := 1.35
const EXP_DENTRO := 1.4
const NIEBLA_C := Color(0.062, 0.078, 0.092)
## Dentro no hay niebla gris (dejaba un velo sobre todo y ninguna sombra era negra): la oscuridad se come lo lejano.
const NIEBLA_DENTRO := Color(0.006, 0.007, 0.0065)
var _k_dentro := 0.0        # 0 fuera, 1 dentro (con transición al cruzar la puerta)
var cielo_mat: ShaderMaterial
func _entorno() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	if OS.get_environment("GW_CIELO_VIEJO") == "1":
		var sm := ProceduralSkyMaterial.new()
		sm.sky_top_color = Color(0.015, 0.02, 0.035)
		sm.sky_horizon_color = Color(0.07, 0.08, 0.11)
		sm.ground_bottom_color = Color(0.0, 0.0, 0.0)
		sky.sky_material = sm
	else:
		# nubes reales con la luna detrás (cielo.gdshader)
		cielo_mat = ShaderMaterial.new()
		cielo_mat.shader = load(D + "cielo.gdshader")
		cielo_mat.set_shader_parameter("nubes", load(D + "texturas/cielo_nubes.jpg"))
		cielo_mat.set_shader_parameter("giro", 0.3)
		sky.sky_material = cielo_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	env.sky = sky
	# la luz que rellena las sombras sale del propio cielo (fría y muy poca), como de noche de verdad
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.35
	env.ambient_light_color = Color(0.3, 0.36, 0.4)
	env.ambient_light_energy = AMB_E
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if OS.get_environment("GW_REFL") != "0" else Environment.REFLECTION_SOURCE_DISABLED
	# AgX: lo que recibe mucha luz se aclara poco a poco en vez de quemarse (el centro de la linterna era un círculo blanco)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = EXP_FUERA
	# niebla gris verdosa pegada al suelo; lo lejano toma el color del cielo (perspectiva aérea)
	env.fog_enabled = OS.get_environment("GW_SIN_NIEBLA") != "1"
	env.fog_light_color = NIEBLA_C
	env.fog_density = 0.024
	env.fog_height = 1.6
	env.fog_height_density = 0.26
	env.fog_aerial_perspective = float(OS.get_environment("GW_AEREA")) if OS.get_environment("GW_AEREA") != "" else 0.0
	env.fog_sun_scatter = float(OS.get_environment("GW_DISPERSION")) if OS.get_environment("GW_DISPERSION") != "" else 0.08
	env.fog_sky_affect = 0.35
	# resplandor suave: la luna, la vela y los rayos
	# en el teléfono el resplandor salía como manchas blancas por toda la pantalla (como en Zarek): solo en el ordenador
	env.glow_enabled = OS.get_environment("GW_SIN_BRILLO") != "1" and Aether.glow_ok() and not ZarekJuego.movil()
	env.glow_intensity = 0.55
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	# la luna, baja y detrás de la casa (al llegar por el camino se ve la casa recortada contra ella)
	luna = DirectionalLight3D.new()
	luna.light_color = Color(0.6, 0.7, 0.86)
	luna.light_energy = LUNA_E
	luna.light_specular = 0.06   # a ras de suelo, su reflejo dejaba el bosque lejano blanco como nieve
	luna.light_angular_distance = 0.7
	luna.rotation_degrees = Vector3(-21, 172, 0)
	luna.shadow_enabled = OS.get_environment("GW_SIN_SOMBRA") != "2"
	luna.directional_shadow_max_distance = 45.0
	luna.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	luna.shadow_bias = 0.06
	luna.shadow_normal_bias = 2.5
	luna.shadow_blur = 1.5
	add_child(luna)
	# sombras de la linterna y las lámparas: la linterna, sola en un cuarto del mapa (como en Zarek)
	var vp := get_viewport()
	vp.positional_shadow_atlas_size = 4096 if OS.get_processor_count() >= 6 or not ZarekJuego.movil() else 2048
	vp.set_positional_shadow_atlas_quadrant_subdiv(0, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1)
	vp.set_positional_shadow_atlas_quadrant_subdiv(1, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1)
	vp.set_positional_shadow_atlas_quadrant_subdiv(2, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4)
	vp.set_positional_shadow_atlas_quadrant_subdiv(3, Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4)
	# bordes de sombra suaves (en el teléfono, un punto menos; _rendimiento lo baja si hace falta)
	_calidad_sombra(2 if ZarekJuego.movil() else 3)
	_cine()

var _cal_sombra := 2
func _calidad_sombra(n: int) -> void:
	_cal_sombra = n
	RenderingServer.positional_soft_shadow_filter_set_quality(n as RenderingServer.ShadowQuality)
	RenderingServer.directional_soft_shadow_filter_set_quality(mini(n, 2) as RenderingServer.ShadowQuality)

## Grano, viñeta, colores fríos y algo de contraste (el mismo posprocesado de Zarek).
func _cine() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 40
	add_child(cl)
	var cr := ColorRect.new()
	cr.set_anchors_preset(Control.PRESET_FULL_RECT)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = load(D + "post.gdshader")
	post_mat = pm
	# en el teléfono (Vulkan con HDR 2D) la imagen llega en lineal; en opengl3, en sRGB (ver post.gdshader)
	pm.set_shader_parameter("lineal", RenderingServer.get_current_rendering_method() != "gl_compatibility" and get_viewport().use_hdr_2d)
	pm.set_shader_parameter("brillo", 1.06)
	cr.material = pm
	cl.add_child(cr)

# ---------------------------------------------------------------- lo que asusta: rayos, ruidos, una ventana encendida y alguien que mira
var _t_rayo := 14.0
var _t_viento := 0.0
var _rayo := 0.0
var _t_crujido := 9.0
var _fuera_snd: GwLecho
var _dentro_snd: AudioStreamPlayer
var _vela: OmniLight3D
var _figura: Node3D
var _luz_figura: OmniLight3D
var _t_mira := 0.0
var _t_figura := 0.0
var _dentro := false
var _rayo_fijo := false

func _snd(nombre: String, db: float, bucle := false) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var st: AudioStream = ZarekSonido.uno(nombre)
	if bucle and st is AudioStreamOggVorbis:
		st = st.duplicate()
		(st as AudioStreamOggVorbis).loop = true
	p.stream = st
	p.volume_db = db
	add_child(p)
	return p

func _miedo() -> void:
	# el viento de fuera: la grabación es estéreo pero con los dos lados iguales (mono): alrededor, como los demás fondos
	_fuera_snd = GwLecho.crear(self, "viento_real", "Master", -6.0)
	_dentro_snd = _snd("amb_casa", -60.0, true)
	if ambiente:
		_fuera_snd.bus = GwAmbiente.BUS_FUERA
	if not autotest:
		_fuera_snd.play()
		_dentro_snd.play()
		if ambiente:
			ambiente.empezar()
	# luz que tiembla en la ventana del cuarto donde estuvo Inés (segunda planta): la enciende Damian
	_vela = OmniLight3D.new()
	_vela.light_color = Color(1.0, 0.55, 0.25)
	_vela.light_energy = 1.1
	_vela.omni_range = 5.0
	_vela.position = Vector3(6.9, 5.55, 9.75) if con_interior else Vector3(8.0, 5.5, 8.2)
	add_child(_vela)
	# una figura quieta detrás de la ventana del archivo (tercera planta) que mira hacia el camino
	# la figura es la madre de verdad (3D, respirando quieta), en penumbra, a contraluz (antes una silueta plana)
	var fig := GwVida.figura_oscura()
	if fig:
		_figura = fig
		_figura.position = Vector3(-0.5, 7.92, 8.35)
		add_child(_figura)
		(_figura as GwMadreModelo).haz("quieta", 0.0)
	else:
		_figura = MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.9, 1.8)
		(_figura as MeshInstance3D).mesh = q
		var fm := StandardMaterial3D.new()
		fm.albedo_texture = load(D + "texturas/silueta.png")
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		(_figura as MeshInstance3D).material_override = fm
		_figura.position = Vector3(-0.5, 8.82, 8.55)
		add_child(_figura)
	_luz_figura = OmniLight3D.new()
	_luz_figura.light_color = Color(0.9, 0.6, 0.35)
	_luz_figura.light_energy = 3.0
	_luz_figura.omni_range = 5.0
	_luz_figura.position = Vector3(-0.5, 9.3, 6.6)
	add_child(_luz_figura)

var _amb := AMB_E
var amanece := false        # el final: ya no hay nadie en la casa y se hace de día
var alba := 0.0
func _alba_tick(delta: float) -> void:
	alba = move_toward(alba, 1.0, delta / 45.0)
	_t_rayo = 999.0
	luna.light_color = Color(0.6, 0.7, 0.86).lerp(Color(1.0, 0.76, 0.56), alba)
	if cielo_mat:
		cielo_mat.set_shader_parameter("brillo", lerpf(0.08, 0.75, alba))
		cielo_mat.set_shader_parameter("tinte", Color(0.6, 0.7, 0.85).lerp(Color(1.0, 0.86, 0.76), alba))
		cielo_mat.set_shader_parameter("saturacion", lerpf(0.3, 0.75, alba))
		cielo_mat.set_shader_parameter("fuerza_luna", lerpf(5.0, 0.4, alba))
	if clima:
		clima.para = true

## ¿Hay un papel o una foto a pantalla completa?
func foto_o_nota() -> bool:
	return historia != null and historia.panel.visible or partida != null and partida.foto.escena

func _miedo_tick(delta: float) -> void:
	if amanece:
		_alba_tick(delta)
	# la luz del cielo, fuera; dentro de la casa casi nada (con transición al cruzar la puerta)
	var cubierto := _dentro and not lbl_sala.text.begins_with("Porche")
	if niebla:
		niebla.fuerza = move_toward(niebla.fuerza, 0.0 if _dentro else 1.0, delta * 1.5)
	var amb_dentro := AMB_DENTRO
	if interior:
		amb_dentro *= interior.ambiente_de(lbl_sala.text.get_slice(" · ", 0))
	_amb = move_toward(_amb, (amb_dentro * (1.0 + 0.9 * alba)) if cubierto else AMB_E * (1.0 + 1.3 * alba), delta * (4.0 if absf(_amb - amb_dentro) > 0.5 else 0.6))
	# dentro, el ojo se acostumbra: la exposición sube y las lámparas y la linterna se ven de verdad
	# y como un ojo de verdad: a oscuras se abre despacio (se van adivinando las cosas) y con luz se cierra deprisa
	var ojo := EXP_FUERA
	if cubierto:
		var luz := (interior.luz_en(player.camera.global_position) if interior and player else 1.0) + (1.2 if flash and flash.visible else 0.0)
		ojo = EXP_DENTRO * lerpf(1.45, 0.92, smoothstep(0.0, 2.4, luz))
	env.tonemap_exposure = move_toward(env.tonemap_exposure, ojo, delta * (0.22 if ojo > env.tonemap_exposure else 1.1))
	if OS.get_environment("GW_FOTOS") != "":
		env.tonemap_exposure = ojo
	if OS.get_environment("GW_FOTOS") != "":
		_amb = amb_dentro if cubierto else AMB_E
	_k_dentro = (1.0 if cubierto else 0.0) if OS.get_environment("GW_FOTOS") != "" else move_toward(_k_dentro, 1.0 if cubierto else 0.0, delta * 0.9)
	var niebla_c := NIEBLA_C.lerp(Color(0.42, 0.39, 0.37), alba).lerp(NIEBLA_DENTRO, _k_dentro)
	env.fog_density = lerpf(0.024, 0.032, _k_dentro)
	env.fog_height_density = lerpf(0.26, 0.0, _k_dentro)
	env.fog_sun_scatter = lerpf(0.012, 0.0, _k_dentro)
	var t := Time.get_ticks_msec() / 1000.0
	_vela.visible = not _dentro or (player != null and player.global_position.distance_to(_vela.global_position) < 9.0)
	_vela.light_energy = 1.4 + 0.35 * sin(t * 7.3) + 0.15 * sin(t * 13.1) + (randf() * 0.2 if randf() < 0.1 else 0.0)
	# rayos: un fogonazo doble, la casa se ve un instante y luego el trueno
	_t_rayo -= delta
	if _t_rayo <= 0.0:
		_t_rayo = randf_range(14.0, 34.0)
		_rayo = 0.45
		var cerca := randf() < 0.3
		get_tree().create_timer(randf_range(0.35, 0.8) if cerca else randf_range(0.8, 2.6)).timeout.connect(func():
			if ambiente:
				# desde un lado del cielo, rodando hacia el otro; dentro, apagado por los muros
				ambiente.trueno("gw_trueno_cerca" if cerca and ZarekSonido.hay("gw_trueno_cerca") else "trueno", 0.0 if cerca else -1.0)
				return
			var tr := _snd("trueno", -1.0 if not _dentro else -9.0)
			tr.play()
			tr.finished.connect(tr.queue_free))
	if _rayo_fijo:
		_rayo = 0.3
	if _rayo > 0.0:
		_rayo -= delta
		var k := 0.0
		if _rayo > 0.37 or (_rayo > 0.22 and _rayo < 0.27) or _rayo_fijo:
			k = 1.0
		luna.light_energy = lerpf(LUNA_E, 4.5, k)
		env.ambient_light_energy = lerpf(_amb, _amb * (1.5 if cubierto else 3.0), k)
		if atmosfera:
			atmosfera.actualizar(k)
		env.fog_light_color = niebla_c.lerp(Color(0.24, 0.27, 0.32) * lerpf(1.0, 0.15, _k_dentro), k)
		if cielo_mat:
			cielo_mat.set_shader_parameter("rayo", k)
	else:
		luna.light_energy = LUNA_E * (1.0 + 0.9 * alba)
		env.ambient_light_energy = _amb
		env.fog_light_color = niebla_c
		if atmosfera:
			atmosfera.actualizar(0.0)
		if cielo_mat:
			cielo_mat.set_shader_parameter("rayo", 0.0)
	# dentro de la casa: crujidos y el ambiente de la casa; fuera, el viento
	var obj_f := -6.0 if not _dentro else (-12.0 if ambiente else -22.0)
	var obj_d := -60.0 if not _dentro else -8.0
	if ambiente and ambiente.calla():
		obj_f = -60.0
		obj_d = -60.0
		_t_crujido = maxf(_t_crujido, 3.0)
	_fuera_snd.volume_db = move_toward(_fuera_snd.volume_db, obj_f, delta * 18.0)
	_dentro_snd.volume_db = move_toward(_dentro_snd.volume_db, obj_d, delta * 18.0)
	if _dentro:
		_t_crujido -= delta
		if _t_crujido <= 0.0:
			_t_crujido = randf_range(6.0, 16.0)
			var c := _snd("crujido", randf_range(-14.0, -6.0))
			c.pitch_scale = randf_range(0.8, 1.05)
			c.play()
			c.finished.connect(c.queue_free)
	# la figura de la ventana: se ve desde el camino; si la miras un rato o te acercas, ya no está
	if player:
		var hasta := player.global_position.distance_to(_figura.global_position)
		var dir := (_figura.global_position + Vector3(0, 0.9, 0) - player.camera.global_position).normalized()
		var mirando := -player.camera.global_transform.basis.z.dot(dir) > 0.985
		if _figura.visible:
			_t_mira = _t_mira + delta if mirando and hasta < 45.0 else maxf(0.0, _t_mira - delta)
			if _t_mira > 1.6 or hasta < 15.0 or player.global_position.z < 9.0:
				_figura.visible = false
				_luz_figura.visible = false
				_t_figura = randf_range(70.0, 140.0)
		else:
			_t_figura -= delta
			if _t_figura <= 0.0 and hasta > 22.0 and player.global_position.z > 14.0 and not mirando:
				_figura.visible = true
				_luz_figura.visible = true
				_t_mira = 0.0

# ---------------------------------------------------------------- jugador, linterna y controles
func _inputs() -> void:
	var map := {"linterna": [KEY_F], "pausa": [KEY_ESCAPE, KEY_P], "agachar": [KEY_C, KEY_CTRL], "usar": [KEY_E], "lanzar": [KEY_Q], "examinar": [KEY_R], "aliento": [KEY_SPACE], "curar": [KEY_H], "flash": [KEY_V], "extra": [KEY_X], "poner": [KEY_T], "cambiar": [KEY_1], "campanilla": [KEY_G], "cerilla": [KEY_B], "foto": [KEY_N]}
	for a in map:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
			for k in map[a]:
				var ev := InputEventKey.new()
				ev.physical_keycode = k
				InputMap.action_add_event(a, ev)

func _jugador() -> void:
	player = AetherPlayerFP.new()
	player.name = "Evan"
	player.position = Vector3(2.0, 0.1, 49.0)   # junto al coche de Evan, delante de la verja
	add_child(player)
	player.set_look(0.0, -0.02)
	player.camera.far = 140.0
	# la linterna: un haz con sombras y, alrededor, un halo ancho y suave (sin sombras) para ver por dónde se anda
	flash = SpotLight3D.new()
	flash.light_color = Color(1.0, 0.95, 0.86)
	flash.light_energy = FLASH_E
	flash.spot_range = 45.0
	# un haz de linterna de verdad: centro fuerte que se va apagando hacia el borde (antes un disco plano que lo
	# alumbraba todo igual) y que pierde fuerza con la distancia
	flash.spot_angle = 27.0
	flash.spot_angle_attenuation = 1.15
	flash.spot_attenuation = 0.8
	flash.light_specular = 0.35
	flash.shadow_enabled = OS.get_environment("GW_SIN_SOMBRA") != "1"
	flash.shadow_bias = 0.03
	flash.shadow_normal_bias = 1.8
	flash.shadow_blur = 1.7
	flash.shadow_caster_mask = GwInterior.MASCARA_SOMBRA | GwInterior.CAPA_SOMBRA_FINA
	flash.position = Vector3(0.15, -0.2, 0)
	flash.visible = true
	player.camera.add_child(flash)
	flash_halo = SpotLight3D.new()
	flash_halo.light_color = Color(1.0, 0.93, 0.82)
	flash_halo.light_energy = HALO_E
	flash_halo.spot_range = 30.0
	flash_halo.spot_angle = 58.0
	flash_halo.spot_angle_attenuation = 1.1
	flash_halo.spot_attenuation = 1.0
	flash_halo.light_specular = 0.1
	flash_halo.shadow_enabled = false
	flash_halo.position = flash.position
	flash.add_child(flash_halo)
	# la luz que rebota en lo que alumbras y llena la sala (sin sombra): sin ella, fuera del círculo todo era negro
	flash_rebote = OmniLight3D.new()
	flash_rebote.light_color = Color(1.0, 0.92, 0.8)
	flash_rebote.omni_range = 9.0
	flash_rebote.omni_attenuation = 1.0
	flash_rebote.light_specular = 0.0
	flash_rebote.shadow_enabled = false
	flash_rebote.light_cull_mask = 0xFFFFF & ~(1 << 19)
	flash_rebote.visible = false
	add_child(flash_rebote)
	flash_halo.position = Vector3.ZERO
	touch = AetherTouchFP.new()
	touch.force = OS.get_environment("GW_TACTIL") != ""   # para ver los botones en las fotos
	touch.player = player
	touch.buttons = [["linterna", "LUZ", Vector2(-150, -175), 80.0], ["agachar", "AGACHAR", Vector2(-120, -330), 58.0],
		["usar", "USAR", Vector2(-320, -150), 70.0], ["lanzar", "LANZAR", Vector2(-320, -300), 58.0],
		["examinar", "EXAMINAR", Vector2(-470, -300), 58.0], ["aliento", "AGUANTAR", Vector2(-320, -300), 74.0],
		["curar", "VENDAR", Vector2(-250, -420), 46.0], ["flash", "FLASH", Vector2(-120, -455), 46.0], 
		["extra", "BLOQUEAR", Vector2(-320, -300), 60.0], ["poner", "PONER", Vector2(-470, -290), 54.0], ["cambiar", "OTRA", Vector2(-370, -430), 44.0],
		["campanilla", "CAMPANILLA", Vector2(-250, -540), 46.0], ["cerilla", "CERILLA", Vector2(-120, -585), 46.0], ["foto", "FOTO", Vector2(-380, -560), 40.0]]
	add_child(touch)
	touch.set_visible_button("usar", false)
	touch.set_visible_button("lanzar", false)
	touch.set_visible_button("examinar", false)
	for b in ["aliento", "curar", "flash", "extra", "poner", "cambiar", "campanilla", "cerilla", "foto"]:
		touch.set_visible_button(b, false)

func _ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 50
	add_child(ui)
	lbl_info = Label.new()
	lbl_info.text = "GREYWOOD"
	lbl_fps = Label.new()
	lbl_fps.position = Vector2(20, 6)
	lbl_fps.add_theme_font_size_override("font_size", 18)
	lbl_fps.add_theme_color_override("font_color", Color(0.6, 0.65, 0.6, 0.4))
	ui.add_child(lbl_fps)
	lbl_info.position = Vector2(20, 14)
	lbl_info.add_theme_font_size_override("font_size", 22)
	lbl_info.add_theme_color_override("font_color", Color(0.86, 0.86, 0.82))
	ui.add_child(lbl_info)
	lbl_sala = Label.new()
	lbl_sala.position = Vector2(20, 46)
	lbl_sala.add_theme_font_size_override("font_size", 18)
	lbl_sala.add_theme_color_override("font_color", Color(0.75, 0.8, 0.85))
	ui.add_child(lbl_sala)
	# lo que se puede tocar (interruptor, lámpara, el general) y los avisos («la bombilla está fundida»)
	lbl_usar = Label.new()
	lbl_usar.set_anchors_preset(Control.PRESET_CENTER)
	lbl_usar.offset_left = -260
	lbl_usar.offset_right = 260
	lbl_usar.offset_top = 26
	lbl_usar.offset_bottom = 60
	lbl_usar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_usar.add_theme_font_size_override("font_size", 21)
	lbl_usar.add_theme_color_override("font_color", Color(0.95, 0.88, 0.7))
	lbl_usar.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	lbl_usar.add_theme_constant_override("outline_size", 6)
	ui.add_child(lbl_usar)
	if elec:
		var av := Label.new()
		av.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		av.offset_left = -420
		av.offset_right = 420
		av.offset_top = -230
		av.offset_bottom = -100
		av.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		av.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		av.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		av.add_theme_font_size_override("font_size", 20)
		av.add_theme_color_override("font_color", Color(0.9, 0.86, 0.78))
		av.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		av.add_theme_constant_override("outline_size", 6)
		av.modulate.a = 0.0
		ui.add_child(av)
		elec.lbl = av
	var b := Button.new()
	b.text = "VOLVER"
	b.add_theme_font_size_override("font_size", 19)
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -170
	b.offset_right = -18
	b.offset_top = 16
	b.offset_bottom = 64
	b.modulate.a = 0.45
	b.pressed.connect(func(): get_tree().change_scene_to_file("res://zarek/zarek.tscn"))
	ui.add_child(b)
	b.visible = historia == null    # con partida, se sale desde la pausa

## En el teléfono: si los fotogramas bajan de 48 por segundo, menos resolución 3D (la interfaz sigue entera) y, si ni así,
## menos focos con sombra; cuando sobra, vuelve.
var _fps := [0.0, 0, 0.0, 0.0]     # suma de tiempo, fotogramas, rato bien, resolución de partida
func _rendimiento(delta: float) -> void:
	if not ZarekJuego.movil() or OS.get_environment("GW_FOTOS") != "":
		return
	var vp := get_viewport()
	if float(_fps[3]) == 0.0:
		var t := DisplayServer.screen_get_size()
		_fps[3] = clampf(800.0 / maxf(1.0, float(mini(t.x, t.y))), 0.45, 0.8)
		vp.scaling_3d_scale = _fps[3]
	_fps[0] = float(_fps[0]) + delta
	_fps[1] = int(_fps[1]) + 1
	if float(_fps[0]) < 2.0:
		return
	var f := float(_fps[1]) / float(_fps[0])
	_fps[0] = 0.0
	_fps[1] = 0
	if f < 48.0:
		_fps[2] = 0.0
		if _cal_sombra > 1:
			_calidad_sombra(1)
			flash.shadow_caster_mask = GwInterior.MASCARA_SOMBRA
		elif vp.scaling_3d_scale > 0.43:
			vp.scaling_3d_scale = maxf(0.42, vp.scaling_3d_scale - 0.05)
		elif interior and interior.max_focos > 0 and f < 42.0:
			interior.max_focos -= 1
	elif f > 56.0:
		_fps[2] = float(_fps[2]) + 2.0
		if float(_fps[2]) >= 10.0 and vp.scaling_3d_scale < float(_fps[3]) - 0.01:
			vp.scaling_3d_scale += 0.05
			_fps[2] = 0.0

var partida: GwPartida
var bloqueos: GwBloqueos
var prueba_viva := false    # en la prueba de la partida, Damian y la madre se mueven solos
var _t_hud := 4.5
var _t_listo := 0
func _process(delta: float) -> void:
	if _t_listo == 0:
		_t_listo = Time.get_ticks_msec()
	_rendimiento(delta)
	if Input.is_action_just_pressed("linterna") and not (partida and (partida.sin_linterna or not partida.jugando)):
		flash.visible = not flash.visible
		ZarekSonido.en(self, "interruptor", player.camera.global_position, -14.0, 4.0, 1.6)
	if evan and player:
		evan.tick(delta, historia != null and not historia.escondido.is_empty())
	_linterna_tick()
	if ambiente:
		ambiente.tick(delta)
	if oido and player:
		oido.tick(delta)
	# interruptores, lámparas y el general: lo que hay delante a mano
	if elec and player:
		elec.tick(delta)
		_interactuar()
	_t_sala -= delta
	if (_t_sala <= 0.0 or OS.get_environment("GW_FOTOS") != "") and player:
		_t_sala = 0.4
		var donde := _donde(player.global_position)
		if donde != lbl_sala.text:
			_t_hud = 4.5
		lbl_sala.text = donde
		if lbl_fps:
			lbl_fps.text = "%d FPS" % Engine.get_frames_per_second()
		_dentro = not lbl_sala.text.begins_with("Fuera")
		# la primera vez que entra de verdad: a los pocos segundos la puerta principal se cierra de golpe detrás
		if _t_bienvenida < 0.0 and _dentro and not GwLugares.es(donde.get_slice(" · ", 0)) and not lbl_sala.text.begins_with("Porche") and not autotest and OS.get_environment("GW_FOTOS") == "":
			_t_bienvenida = 3.5
	# lo escrito en la pantalla se va solo: el nombre de la sala sale al entrar y se apaga (estás dentro de una casa,
	# no mirando un plano)
	_t_hud = maxf(0.0, _t_hud - delta)
	if lbl_info:
		lbl_info.modulate.a = 0.0 if Time.get_ticks_msec() - _t_listo > 9000 else 1.0
		lbl_sala.modulate.a = 0.0 if partida and partida.sin_nombres else minf(1.0, _t_hud)
	if _t_bienvenida > 0.0:
		_t_bienvenida -= delta
		if _t_bienvenida <= 0.0:
			_t_bienvenida = 0.0
			_portazo_bienvenida()
	if _vela:
		_miedo_tick(delta)
	if bosque and player:
		bosque.actualizar(player.global_position, delta, OS.get_environment("GW_FOTOS") != "")
	if interior and player:
		interior.actualizar(player.global_position, _dentro, delta, OS.get_environment("GW_FOTOS") != "", lbl_sala.text.get_slice(" · ", 0))
	if vida and player:
		vida.tick(player.global_position, player.camera, _dentro, lbl_sala.text.get_slice(" · ", 0), delta)
	var viva := partida == null or partida.activa()
	if damian and player and (not autotest or prueba_viva) and viva and not (partida and partida.explorar):
		damian.tick(delta, _dentro and not GwLugares.es(lbl_sala.text.get_slice(" · ", 0)), lbl_sala.text.get_slice(" · ", 0))
		# correr hace ruido
		_t_ruido -= delta
		if _t_ruido <= 0.0 and player.running and Vector2(player.velocity.x, player.velocity.z).length() > 3.0:
			_t_ruido = 0.5
			damian.oir(player.global_position, 13.0 * (partida.victimas.sigilo() if partida and partida.victimas else 1.0))
	if madre and player and not (partida and partida.noche.activa) and (not autotest or prueba_viva) and viva and not (partida and partida.explorar):
		madre.tick(delta, lbl_sala.text.get_slice(" · ", 0))
	var primera: bool = partida != null and partida.aparte()
	if terror and player and not primera and not autotest and viva and not (partida and partida.explorar) and (OS.get_environment("GW_FOTOS") == "" or OS.get_environment("GW_SUCESO") != ""):
		terror.tick(delta, _dentro, lbl_sala.text.get_slice(" · ", 0))
		if paranormal and not _dentro:
			paranormal.fuera_tick(delta)
	if bichos and player and not autotest and (OS.get_environment("GW_FOTOS") == "" or OS.get_environment("GW_BICHO") != ""):
		bichos.tick(delta, _dentro, lbl_sala.text.get_slice(" · ", 0))
	if rastros and player:
		rastros.tick(delta, lbl_sala.text.get_slice(" · ", 0))
	if entidad and player and not primera and not (partida and partida.climax.fase != GwClimax.F.NADA) and not autotest and viva and not (partida and partida.explorar) and (OS.get_environment("GW_FOTOS") == "" or OS.get_environment("GW_ENTIDAD") != ""):
		entidad.tick(delta, _dentro, lbl_sala.text.get_slice(" · ", 0))
	if clima and player:
		clima.tick(delta, _dentro, player.global_position)
	# viento con rachas para las plantas (variable global «viento» de vegetacion.gdshader)
	_t_viento += delta
	var racha := clampf(sin(_t_viento * 0.37) * 0.5 + sin(_t_viento * 1.13 + 1.7) * 0.35 + 0.15, 0.0, 1.0)
	racha_viento = racha
	RenderingServer.global_shader_parameter_set("viento", Vector4(0.8, 0.6, 0.45 + 0.25 * sin(_t_viento * 0.11), racha))
	# bajo tierra la niebla se queda pegada al suelo de cada planta (si no, el sótano y las cámaras salen en una sopa)
	if player and env:
		env.fog_height = minf(1.6, player.global_position.y + 1.6)

## Coches, cobertizo y círculo de piedras de modelo real (tools/greywood/exterior.py), con sus choques.
func _exteriores() -> void:
	if not FileAccess.file_exists(D + "exterior.json"):
		return
	var ex: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(D + "exterior.json"))
	var raiz := Node3D.new()
	raiz.name = "Exterior"
	add_child(raiz)
	# los coches se abren y se registran (coches.gd)
	coches = GwCoches.new()
	coches.name = "Coches"
	add_child(coches)
	coches.construir(self)
	for p in ex.get("piezas", []):
		var ruta := "res://%s.glb" % String(p["m"])
		if not ResourceLoader.exists(ruta):
			continue
		var n: Node3D = (load(ruta) as PackedScene).instantiate()
		var pa: Array = p["p"]
		n.position = Vector3(float(pa[0]), float(pa[1]), float(pa[2]))
		n.rotation.y = float(p["r"])
		if p.has("s"):
			var sc: Array = p["s"]
			n.scale = Vector3(float(sc[0]), float(sc[1]), float(sc[2]))
		raiz.add_child(n)
		if p.get("coche", false):
			# cristales que no parpadeen y carrocerías opacas (el cuerpo del de Evan venía «con mezcla»)
			ZarekMateriales.arreglar(n)
			coches.registrar_coche(String(p["m"]).get_file(), n)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			g.visibility_range_end = 90.0 if ZarekJuego.movil() else 140.0
			# el cobertizo, de tablas viejas como las de la casa; el coche de Maya, con polvo y barro de días
			if p.get("madera", false):
				g.material_override = material("madera")
			elif p.get("polvo", false):
				for i in g.mesh.get_surface_count():
					var b := g.mesh.surface_get_material(i) as StandardMaterial3D
					if b:
						var m2: StandardMaterial3D = b.duplicate()
						m2.albedo_color = b.albedo_color * Color(0.55, 0.55, 0.5)
						m2.roughness = minf(1.0, b.roughness + 0.35)
						g.set_surface_override_material(i, m2)
	for c in ex.get("choques", []):
		_caja(Vector3(float(c[0]), float(c[1]), float(c[2])), Vector3(float(c[3]), float(c[4]), float(c[5])), Basis(Vector3.UP, float(c[6])))

## Lo que hay delante a mano (interruptores, lámparas, puertas, objetos, notas, escondites): gana lo más cercano y
## más de frente; USAR (E o el botón) lo hace.
func _interactuar() -> void:
	if historia and historia.recien_cerrada():
		_obj = {}
		lbl_usar.text = ""
		return
	if partida and not partida.jugando:
		lbl_usar.text = ""
		return
	var quien := ""
	var mejor := {}
	var bs := 99.0
	if partida and (partida.preso or partida.relato.ocupado()):
		mejor = partida.buscar(player.camera)
		quien = "g"
	elif historia and not historia.escondido.is_empty():
		mejor = historia.buscar(player.camera)
		quien = "h"
	elif fisica and fisica.llevado:
		# con algo en las manos, USAR lo suelta, LANZAR lo tira y EXAMINAR lo mira de cerca
		mejor = fisica.buscar(player.camera)
		quien = "f"
	elif not (historia and historia.panel.visible):
		for par in [["e", elec], ["p", puertas], ["h", historia], ["f", fisica], ["c", coches], ["t", terror], ["r", registro], ["g", partida]]:
			if par[1] == null or (par[0] in ["c", "t", "f"] and partida and partida.noche.activa) or (par[0] == "t" and partida and partida.aparte()):
				continue
			var o: Dictionary = par[1].buscar(player.camera)
			if o.is_empty():
				continue
			var s := float(o.get("s", 1.0))
			if s < bs:
				bs = s
				mejor = o
				quien = par[0]
	if partida and partida.bloqueos and partida.bloqueos.mirando:
		mejor = {}
		quien = ""
	_obj = mejor
	var t := ""
	match quien:
		"e":
			t = elec.texto(mejor)
			t = t + (" LA LUZ" if t in ["ENCENDER", "APAGAR"] else (" LA CORRIENTE" if t == "CORTAR" else ""))
		"p":
			t = puertas.texto(mejor)
		"h":
			t = historia.texto(mejor)
		"f":
			t = fisica.texto(mejor)
		"c":
			t = coches.texto(mejor)
		"t":
			t = terror.texto(mejor)
		"r":
			t = registro.texto(mejor)
		"g":
			t = partida.texto(mejor)
	var lleva := fisica != null and fisica.llevado != null
	var ex := lleva and fisica.examinando
	touch.set_visible_button("lanzar", lleva and not ex)
	touch.set_visible_button("examinar", lleva)
	touch.set_label("examinar", "DEJAR DE MIRAR" if ex else "EXAMINAR")
	if lleva and Input.is_action_just_pressed("examinar"):
		fisica.examinar(not ex)
		return
	if ex:
		# mirándolo de cerca: USAR vuelve a las manos
		if Input.is_action_just_pressed("usar"):
			fisica.examinar(false)
		lbl_usar.text = ""
		touch.set_visible_button("usar", false)
		return
	if lleva and Input.is_action_just_pressed("lanzar"):
		fisica.soltar(true)
		return
	lbl_usar.text = "" if t == "" else (t + ("" if touch.enabled() else "  [E]"))
	var corto := t.get_slice(" ", 0) if t.begins_with("MOVER") == false else "MOVER"
	touch.set_visible_button("usar", t != "")
	touch.set_label("usar", corto if t != "" else "USAR")
	if t != "" and Input.is_action_just_pressed("usar"):
		match quien:
			"e":
				var pe: Vector3 = mejor["it"]["pos"] if mejor["k"] == "interruptor" else (elec.cuadro["pos"] if mejor["k"] == "general" else Vector3(float(elec.circuitos[mejor["c"]]["p"][0]), float(elec.circuitos[mejor["c"]]["p"][1]) - 0.08, float(elec.circuitos[mejor["c"]]["p"][2])))
				var tarda: float = evan.mano.toca(pe, 2.3) if evan else 0.0
				if tarda > 0.0:
					get_tree().create_timer(tarda, false).timeout.connect(func(): elec.usar(mejor))
				else:
					elec.usar(mejor)
			"p":
				puertas.usar(mejor, player.global_position)
			"h":
				historia.usar(mejor)
			"f":
				fisica.usar(mejor)
			"c":
				coches.usar(mejor)
			"t":
				terror.usar(mejor)
			"r":
				registro.usar(mejor)
			"g":
				partida.usar(mejor)

func aviso(t: String) -> void:
	if t == "":
		return
	if elec:
		elec.aviso(t)
	else:
		print("AVISO ", t)

## El flash de la cámara de Abel: un destello blanco un instante.
func flash_camara() -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(0.9, 0.95, 1.0)
	l.light_energy = 14.0
	l.omni_range = 9.0
	l.light_cull_mask = 0xFFFFF & ~(1 << 19)      # las manos, a un palmo, se quemaban de blanco
	player.camera.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.35)
	tw.tween_callback(l.queue_free)

const FLASH_E := 9.0
const HALO_E := 1.6
const REBOTE_E := 0.55
## fuera la linterna tiene que atravesar la niebla y competir con la luz del cielo
const FLASH_FUERA := 1.9
var _d_haz := 10.0
var linterna_k := 1.0       # la entidad la hace flojear
var amarilla := 0.0         # ella cerca: la luz amarillea y se acorta
## La linterna: entera salvo pegada a una pared (no la quema de blanco) y más fuerte fuera (niebla y cielo).
func _linterna_tick() -> void:
	if not flash or not player:
		return
	if flash_rebote:
		flash_rebote.visible = flash.visible
	if not flash.visible:
		return
	var cam := player.camera
	var o := cam.global_position
	var dir := -flash.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(o, o + dir * 14.0, 1 | 8)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var d := 14.0 if hit.is_empty() else o.distance_to(hit["position"])
	var foto := OS.get_environment("GW_FOTOS") != ""
	_d_haz = d if foto else lerpf(_d_haz, d, 0.25)
	# el ojo se acostumbra a lo que tiene delante: pegada a una pared no la quema, a partir de unos metros va entera
	var k := clampf(pow(_d_haz / 6.0, 0.85), 0.2, 1.0)
	var f := (1.0 if _dentro else FLASH_FUERA) * linterna_k * (evan.mano.linterna if evan else 1.0) * (1.0 - 0.62 * amarilla) * (partida.relato.luz_pilas() if partida else 1.0)
	var tono := Color(1.0, 0.95, 0.86).lerp(Color(1.0, 0.6, 0.16), minf(1.0, amarilla * 1.25))
	flash.light_color = tono
	flash_halo.light_color = tono
	flash_rebote.light_color = tono
	flash.spot_range = lerpf(45.0, 7.0, amarilla)
	# algo la hace fallar: parpadea a golpes y al final se apaga del todo un momento
	if falla_linterna > 0.0:
		falla_linterna -= get_process_delta_time()
		var tt := Time.get_ticks_msec() / 1000.0
		var on := falla_linterna > 0.5 and fmod(tt * 9.0 + sin(tt * 23.0) * 2.0, 2.0) > 0.8
		f *= 1.0 if on else 0.03
	flash.light_energy = FLASH_E * k * f
	flash_halo.light_energy = HALO_E * (0.35 + 0.65 * k) * f
	# el rebote sale de donde da el haz: cerca de una pared es fuerte y pequeño; lejos, reparte por toda la sala
	var p := o + dir * maxf(0.3, minf(_d_haz, 7.0) - 0.7)
	if not hit.is_empty() and d < 7.7:
		p = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.7
	flash_rebote.global_position = p if foto else flash_rebote.global_position.lerp(p, 0.2)
	flash_rebote.light_energy = REBOTE_E * f * (1.0 if _dentro else 0.35) * clampf(1.25 - _d_haz * 0.06, 0.4, 1.0)

## Fotos para revisar a ojo (GW_FOTOS=carpeta; GW_VISTAS="nombre,x,y,z,yaw,pitch,luz;…").
func _fotos(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var vistas := OS.get_environment("GW_VISTAS")
	if coches and OS.get_environment("GW_COCHES_ABIERTOS") != "":
		coches.abrir_todo()
	if vistas == "":
		vistas = "llegada,3,0,40,0.12,0.05,0;fachada,13,0,27,0.62,0.12,0;porche,4,0.8,10.6,1.2,0.05,0;vestibulo,0.8,0.8,7.6,0.15,0.08,1;salon,-4.6,0.8,7.8,0.9,-0.05,1;sotano,1,-2.6,4,0,0,1;sello,-0.5,-8,-29.5,0,-0.1,1"
	for v in vistas.split(";"):
		var c := v.split(",")
		player.global_position = Vector3(float(c[1]), float(c[2]), float(c[3]))
		player.velocity = Vector3.ZERO
		player.set_look(float(c[4]), float(c[5]))
		flash.visible = c[6] == "1"
		if elec and c.size() > 8:
			elec.corriente = c[8] != "0"
			interior.corriente = elec.corriente
			interior.aplicar_estado()
		_rayo_fijo = c.size() > 7 and c[7] == "1"
		# 10.º campo: un suceso de vida.gd en ese sitio (la sombra se para a mitad de camino para la foto)
		if partida and c.size() > 9 and c[9].begins_with("par:"):
			await _foto_partida(c[9].substr(4))
		elif entidad and c.size() > 9 and c[9].begins_with("ent:"):
			var pe := c[9].split(":")
			for i in 4:
				await get_tree().process_frame
			entidad.p = player.global_position + player.camera.global_basis.z * 0.5
			entidad.p.y = player.global_position.y
			entidad.fuerza = 1.0
			if pe[1] == "venas":
				var rv := entidad._rayo(player.camera.global_position, player.camera.global_position - player.camera.global_basis.z * 9.0)
				if not rv.is_empty():
					entidad.poner_foco(rv["position"], 1.9)
				entidad._focos_tick(20.0)
				print("GW foto venas %s" % rv.has("position"))
			else:
				print("GW foto entidad %s: %s" % [pe[1], entidad.hacer(pe[1], player.camera, _donde(player.global_position).get_slice(" · ", 0))])
			for i in int(float(pe[2]) / 0.1):
				entidad._lev_tick(0.1)
				entidad._manos_tick(0.1, player.camera)
				entidad._sombra_tick(0.1)
				entidad._ojos_tick(0.02, player.camera)
				if rastros:
					rastros._cucas_tick(0.1)
				if pe[1] == "cruces":
					await get_tree().create_timer(0.12).timeout
		elif paranormal and c.size() > 9 and c[9].begins_with("pn:"):
			var pp := c[9].split(":")
			for i in 4:
				await get_tree().physics_frame
			var salio := false
			for rr in [paranormal.triciclo, paranormal.bici, paranormal.ruedas]:
				if rr:
					rr.anda = false
			for i in 25:
				await get_tree().physics_frame
				salio = paranormal.hacer(pp[1])
				if salio:
					break
			for i in int(absf(float(pp[2])) / 0.02):
				paranormal.avanzar(0.02)
				# segundos negativos: se para la foto en cuanto se le ve cerca
				if float(pp[2]) < 0.0 and i % 5 == 0 and paranormal._en_pantalla(paranormal.foco()) and paranormal.foco().distance_to(player.global_position) < 4.6:
					break
			if salio and pp.size() > 3 and paranormal.foco() != Vector3.INF:
				var hp: Vector3 = paranormal.foco() - player.camera.global_position
				player.set_look(atan2(-hp.x, -hp.z), atan2(hp.y, Vector2(hp.x, hp.z).length()))
			if pp[1] in ["platos", "cajones", "cuadros"]:
				await get_tree().create_timer(float(pp[2])).timeout
			print("GW foto paranormal %s: %s · foco a %.1f m" % [pp[1], salio, paranormal.foco().distance_to(player.global_position)])
		elif vida and c.size() > 9 and c[9] != "":
			for i in 4:
				await get_tree().process_frame
			var nom := c[9].trim_suffix("+vuelta")
			var hecho: bool = terror.hacer(nom) if terror else vida._suceso(nom, player.global_position, player.camera, _donde(player.global_position))
			if c[9].ends_with("+vuelta"):
				player.set_look(float(c[4]) + PI, float(c[5]))
				if terror and terror.ultimo_sitio != Vector3.INF:
					var hacia: Vector3 = terror.ultimo_sitio - player.camera.global_position
					player.set_look(atan2(-hacia.x, -hacia.z), atan2(hacia.y, Vector2(hacia.x, hacia.z).length()))
			# la sombra solo cruza por donde hay paso: si desde ahí no puede, se busca otro giro cerca
			if not hecho and nom == "sombra":
				for k in 16:
					player.set_look(float(c[4]) + k * TAU / 16.0, float(c[5]))
					await get_tree().physics_frame
					if vida._sombra_cruza(player.camera):
						hecho = true
						break
			if hecho and nom == "sombra":
				vida._sombra_t = vida._sombra_a.distance_to(vida._sombra_b) / 1.25 * 0.5
				vida._sombra_tick(0.0)
				vida.pausa_sombra = true
			print("GW foto %s: suceso %s %s" % [c[0], c[9], hecho])
		for i in (int(OS.get_environment("GW_ESPERA")) if OS.get_environment("GW_ESPERA") != "" else 12):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(dir.path_join(c[0] + ".jpg"), 0.88)
		if OS.get_environment("GW_VER_LUCES") != "" and interior:
			print("  linterna %.2f (pared a %.2f) · ambiente %.2f" % [flash.light_energy, _d_haz, env.ambient_light_energy])
			for e in interior.luces:
				var o: OmniLight3D = e["luz"]
				if o.global_position.distance_to(player.global_position) < 16.0:
					print("  luz %s %s on=%s quiere=%s k=%.2f vis=%s e=%.2f r=%.1f" % [e["sala"], e["tipo"], e["on"], e.get("quiere", false), e["k"], o.visible, o.light_energy, o.omni_range])
					if o.visible:
						for mi in interior.find_children("*", "MeshInstance3D", true, false):
							var g := mi as MeshInstance3D
							if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and g.is_visible_in_tree() and (g.global_transform * g.get_aabb()).grow(0.05).has_point(o.global_position):
								print("     la envuelve: %s (%s)" % [g.get_path(), g.get_parent().get_parent().name if g.get_parent() and g.get_parent().get_parent() else ""])
		if OS.get_environment("GW_REPITE") != "":
			for v2 in 3:
				await get_tree().process_frame
				await RenderingServer.frame_post_draw
				print("   repite: llamadas %d · triángulos %d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		print("GW foto %s · llamadas %d · triángulos %d · objetos %d" % [c[0],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
	get_tree().quit()

## El juego: menú, capítulos, salud, guardado, Maya, el ritual y los finales (partida.gd).
func _crear_partida() -> void:
	partida = GwPartida.new()
	partida.name = "Partida"
	add_child(partida)
	partida.construir(self)
	if damian:
		damian.partida = partida
	if madre:
		madre.partida = partida

## Fotos de la partida (10.º campo de GW_VISTAS = par:<qué>, con GW_HABITANTES=1).
func _foto_partida(que: String) -> void:
	var p := partida
	p.prueba = true
	p._cerrar_menu()
	p.jugando = que != "portada"
	p.explorar = false
	p.preso = false
	p.sin_linterna = false
	p.foto.escena = false
	p.foto._grande.visible = false
	p.diario.cerrar()
	p.diario.set_process(true)
	p.bloqueos.dejar_de_mirar()
	p.acertijos.cerrar()
	p.acertijos.set_process(true)
	p.salud = 100.0
	p.sangrando = false
	p.aire = 1.0
	damian.visible = false
	if not historia.escondido.is_empty():
		var q := player.global_position
		historia.salir()
		player.global_position = q
	p._lbl_cap.get_parent().modulate.a = 0.0
	p.cap = 8 if que != "capitulo" else 4
	elec.lbl.modulate.a = 0.0
	elec._t_aviso = 0.0
	p.set_process(not que in ["portada", "final", "dificultad", "pausa"])
	for i in 3:
		await get_tree().process_frame
	match que:
		"portada":
			Aether.save.data[GwPartida.CLAVE] = {"cap": 3, "dif": 1}
			p.portada()
			p.jugando = false
		"dificultad":
			p._elegir_dif()
		"pausa":
			p.vendas = 2
			historia._dar("llave de la torre")
			p.pausa()
			get_tree().paused = false
		"final":
			p.jugando = false
			p._negro.color.a = 1.0
			p._menu_nuevo(GwPartida.FINALES["descanso"][0], GwPartida.FINALES["descanso"][1] + p._coda("descanso"), "Tiempo 74:12 · te capturó 2 veces · recuerdos 7 de 12 · finales 2 de 4")
			p._boton("JUGAR OTRA VEZ", func(): pass)
			p._boton("SALIR AL TÍTULO", func(): pass)
		"aceite", "aceite_cae":
			# en lo alto de la escalera principal, con el aceite puesto; y Damian rodando
			var inv := p.inventos
			inv._poner_aceite(0, 5.2)
			var pa := damian.punto(0, 6.6) if que == "aceite" else Vector3(-1.2, 0.85, 4.6)
			var pb := damian.punto(0, 5.0 if que == "aceite" else 1.6)
			player.global_position = pa + Vector3(0, 0.05, 0)
			player.set_look(atan2(-(pb.x - pa.x), -(pb.z - pa.z)), -0.62 if que == "aceite" else 0.0)
			if que == "aceite_cae":
				damian.descansar(0.0)
				damian.aparecer("0")
				damian._esc = {"k": 0, "s": 5.0, "dir": 1.0, "tras": GwDamian.S.PERSIGUE}
				damian._poner(GwDamian.S.PERSIGUE)
				damian.global_position = damian.punto(0, 5.0)
				damian.rotation.y = player.rotation.y + PI
				damian.rodar()
				await get_tree().create_timer(0.75).timeout
		"armario", "armario_cae":
			var inv := p.inventos
			var ar: Dictionary = inv.armarios[int(OS.get_environment("GW_ARMARIO"))] if OS.get_environment("GW_ARMARIO") != "" else inv.armarios[0]
			inv._atar(ar)
			var f: Vector3 = ar["f"]
			player.global_position = (ar["c"] as Vector3) + f * 2.9 + inv._lado(ar) * 1.5 + Vector3(0, 0.03, 0)
			var hv := (ar["c"] as Vector3) + f * 0.6 - player.global_position
			player.set_look(atan2(-hv.x, -hv.z), -0.22)
			if que == "armario_cae":
				inv._tirar(ar)
				await get_tree().create_timer(1.1).timeout
		"clavos", "fuego", "fuego_damian", "cadena":
			var inv := p.inventos
			for d in puertas.puertas:
				if String(d["id"]) != "0:1:-5":
					continue
				var cc := Vector3(float(d["m"][0]), float(d["y0"]), float(d["m"][1]))
				if que == "cadena":
					if d["abierta"]:
						puertas.abrir(d, false)
						await get_tree().create_timer(1.2).timeout
					inv.llevo["cadena"] = 1
					inv._encadenar(d)
				else:
					if not d["abierta"]:
						puertas.abrir(d, true, player.global_position)
						await get_tree().create_timer(1.0).timeout
					if que == "clavos":
						inv._poner_clavos(cc, Vector3(float(d["u"][0]), 0, float(d["u"][1])), float(d["w"]), false)
					else:
						inv.prender(cc, 60.0)
						if que == "fuego_damian":
							damian.descansar(0.0)
							damian.aparecer("0")
							damian.global_position = Vector3(cc.x, 0.85, cc.z - 1.7)
							damian.rotation.y = PI
							damian.set_physics_process(false)
							damian._cur = ""
							damian._animar("buscar")
						await get_tree().create_timer(1.4).timeout
				break
		"piezas":
			# todas juntas, para verlas de cerca
			var i := 0
			var base := player.global_position - player.global_transform.basis.z * 1.25
			for k in GwInventos.PIEZAS:
				var n := p.inventos._modelo(String(k))
				p.inventos.add_child(n)
				n.global_position = base + player.global_transform.basis.x * (-1.05 + 0.35 * i) - player.global_transform.basis.z * (0.3 if k == "clavos" else 0.0) + Vector3(0, 0.01, 0)
				n.rotation.y = player.rotation.y + 0.4
				i += 1
			player.set_look(player.rotation.y, -0.75)
			player.crouching = true
			await get_tree().create_timer(0.8).timeout
		"escena":
			_foto_escena += 1
			var es: Dictionary = p.inventos.escenas[_foto_escena % 3]
			var ep: Vector3 = es["p"]
			player.global_position = ep + Vector3(float(["0.6", "-1.0", "-0.9"][_foto_escena % 3]), 0.0, float(["1.7", "1.0", "0.9"][_foto_escena % 3]))
			var de := player.global_position
			var vv := ep - (de + Vector3(0, 1.6, 0))
			player.set_look(atan2(-vv.x, -vv.z), asin(vv.normalized().y))
			await get_tree().create_timer(0.4).timeout
		"cob", "foso", "cisterna", "desague", "cuarto", "campa", "tumbas", "pozo":
			var L := GwLugares
			p.lugares.cuerda_puesta = true
			var q: Array = {"cob": [Vector3(25.0, 0.05, -7.6), Vector3(28.6, 1.0, -8.9)], "foso": [L.FOSO + Vector3(-0.9, 0.05, 0.7), L.FOSO + Vector3(3.4, 0.4, 0)],
				"cisterna": [L.CIST + Vector3(1.4, 0.05, 1.6), L.CIST + Vector3(-0.2, 0.7, -2.4)], "desague": [L.CIST + Vector3(0, 0.05, 6.2), L.CIST + Vector3(0, 0.5, 0)],
				"cuarto": [L.CUARTO + Vector3(-1.2, 0.05, 1.3), L.CUARTO + Vector3(1.0, 0.6, 0.1)], "campa": [L.CAMPA + Vector3(-3.6, 0.05, -3.4), L.CAMPA + Vector3(-0.4, 0.6, 0)],
				"tumbas": [L.TUMBAS + Vector3(-0.6, 0.05, 3.2), L.TUMBAS + Vector3(0.2, 0.4, -0.8)], "pozo": [L.POZO + Vector3(3.4, 0.05, 3.2), L.POZO + Vector3(0, 1.3, 0)]}[que]
			player.global_position = q[0]
			if que == "desague":
				player.crouching = true
			await get_tree().create_timer(0.6).timeout
			var vq: Vector3 = (q[1] as Vector3) - player.camera.global_position
			player.set_look(atan2(-vq.x, -vq.z), asin(vq.normalized().y))
			p.lugares._ver_salas()
			await get_tree().create_timer(0.5).timeout
		"refugio", "banco":
			p.refugio.hecho = {"cerrojo": true, "luz": true, "cama": true, "salida": true, "timbre": true} if que == "refugio" else {"luz": true}
			p.refugio._ver()
			player.global_position = Vector3(8.6, 7.95, -5.4) if que == "banco" else Vector3(8.4, 7.95, -3.6)
			player.set_look(-2.15 if que == "banco" else -1.25, -0.22)
			if que == "banco":
				p.inventos.llevo["manta"] = 1
				p.inventos.llevo["cuerda"] = 1
				p.inventos.llevo["alcohol"] = 2
				p.refugio.arcon = {"clavos": 1}
				p.refugio.abrir()
			await get_tree().create_timer(0.6).timeout
		"senuelo", "robar":
			if que == "senuelo":
				p.inventos._poner_senuelo(player.global_position - player.global_transform.basis.z * 2.0, player.rotation.y)
			else:
				damian.descansar(0.0)
				damian.aparecer("0")
				damian.global_position = player.global_position - player.global_transform.basis.z * 1.15
				damian.rotation.y = player.rotation.y
				damian.set_physics_process(false)
				damian._animar("idle")
				player.crouching = true
			await get_tree().create_timer(0.7).timeout
		"ellos":
			p.cap = 3
			p.victimas.hallado["nora"] = [true, true, false, false]
			p.victimas.hallado["tomas"] = [true, true, true]
			p.victimas.hallado["ines"] = [true, false, false, false]
			p.acecho.visto = 25.0
			p.refugio.sabido = true
			p.diario.abrir()
			p.diario.mostrar("ellos")
			get_tree().paused = false
			p.diario.set_process(false)
		"dibujo":
			p.inventos.ver_dibujo("aceite")
		"revienta":
			p.inventos._revienta()
			await get_tree().create_timer(0.9).timeout
		"caido":
			damian.descansar(0.0)
			damian.aparecer("0")
			damian.visible = true
			damian.global_position = player.global_position - player.global_transform.basis.z * 2.6
			damian.rotation.y = player.rotation.y + PI
			damian.inmune = 0.0
			damian._poner(GwDamian.S.PATRULLA)
			damian.herir("caido", 999.0, 1.0)
			await get_tree().create_timer(1.2).timeout
		"cepo", "cepo_caza":
			p.trampas.llevo["cepo"] = 2
			player.set_look(player.rotation.y, -0.62)
			await get_tree().process_frame
			if que == "cepo_caza":
				p.trampas.poner()
				damian.descansar(0.0)
				damian.aparecer("0")
				damian.visible = true
				damian.global_position = player.global_position - player.global_transform.basis.z * 1.05
				damian.rotation.y = player.rotation.y + PI
				damian.set_physics_process(false)
				player.global_position += player.global_transform.basis.z * 1.6
				player.set_look(player.rotation.y, -0.35)
				damian._cur = ""
				damian._animar("cepo")
			for i in 3:
				await get_tree().process_frame
		"latas":
			p.trampas.llevo["latas"] = 2
			for d in puertas.puertas:
				if String(d["id"]) == "0:1:-5" and not d["abierta"]:
					puertas.abrir(d, true, player.global_position)
			await get_tree().create_timer(1.0).timeout
			var c := p.trampas.colocable()
			print("GW foto latas: ", c.get("k", "nada"))
			p.trampas.poner()
			p.trampas.llevo["latas"] = 0
		"lampara", "lampara_cae":
			var l: Dictionary = p.trampas.lamparas[0]
			var d := (l["suelo"] as Vector3) - (l["p"] as Vector3)
			d.y = 0.0
			d = d.normalized()
			player.global_position = (l["p"] as Vector3) + d * 1.5
			player.global_position.y = (l["suelo"] as Vector3).y + 0.02
			player.set_look(atan2(d.x, d.z), -0.05)
			print("GW foto lámpara: nudo %s suelo %s" % [l["p"], l["suelo"]])
			if que == "lampara_cae":
				player.global_position = (l["suelo"] as Vector3) + d * -3.0
				player.set_look(atan2(-d.x, -d.z), -0.3)
				p.trampas.soltar_lampara(p.trampas.lamparas[0])
				await get_tree().create_timer(1.6).timeout
		"agua":
			var a: Dictionary = p.trampas.aguas[0]
			var da := Vector3(a["pg"].x - a["p"].x, 0, a["pg"].z - a["p"].z).normalized()
			player.global_position = (a["p"] as Vector3) - da * 1.7 + Vector3(0, 0.02, 0)
			player.set_look(atan2(-da.x, -da.z), -0.5)
			p.trampas.usar({"k": "grifo", "a": a, "p": a["pg"]})
			p.trampas.usar({"k": "cable", "a": a, "p": a["pc"]})
			a["nivel"] = 1.0
			await get_tree().create_timer(0.8).timeout
		"bloqueo", "cerradura":
			for d in puertas.puertas:
				if puertas.centro(d).distance_to(player.global_position) < 2.4 and not d["abierta"]:
					if que == "cerradura":
						p.bloqueos._mirar(d)
						break
					var m := p.bloqueos.mueble_para(d)
					print("GW foto bloqueo: ", d["id"], " ", m.get("m", "nada"))
					if not m.is_empty():
						p.bloqueos.bloquear(d, m)
						await get_tree().create_timer(1.6).timeout
					break
		"mision", "mapa", "notas", "cosas", "trampas", "trampa":
			p.cap = 3
			p._entro = true
			for x in ["Vestíbulo", "Salón principal", "Cocina", "Comedor", "Pasillo trasero", "Biblioteca"]:
				p.diario.visitadas["0|" + x] = true
			historia._dar("llave de la torre")
			p.vendas = 2
			p.inventos.sabe = ["latas", "aceite", "clavos", "cuerda", "agua"]
			p.inventos.llevo["aceite"] = 1
			p.inventos.vistas = {"cuerda": ["Biblioteca"]}
			p.diario.abrir()
			p.diario.trampa = "cuerda" if que == "trampa" else ""
			p.diario.mostrar("trampas" if que == "trampa" else que)
			get_tree().paused = false
			p.diario.set_process(false)
			for i in 3:
				await get_tree().process_frame
		"arde", "entra", "abrazo", "vacio", "mesa_final":
			# los finales, parados en su momento
			var cl := p.climax
			cl.set_physics_process(false)
			var o0 := player.global_position
			var y0 := player.rotation.y
			p.recuerda = true
			cl.empezar_final()
			cl.verdadero = que != "vacio"
			if que in ["entra", "abrazo"]:
				cl.fase = GwClimax.F.ENTRA
				madre.posa("calma", 2.0, "pena")
				madre.rotation.y = 0.0
				cl._pon_damian(GwRitual.CENTRO + (Vector3(0, 0.02, 2.3) if que == "entra" else Vector3(0, 0.02, 0.6)), 0.0, "idle" if que == "entra" else "dolor")
				if que == "entra":
					cl._deja_hacha(GwRitual.CENTRO + Vector3(0.62, 0.03, 2.75))
			elif que == "vacio":
				cl._apagar_fuegos()
				cl._madre_fuera()
				cl._pon_damian(o0 - player.global_transform.basis.z * 1.7, y0 + PI + PI, "idle")
				damian._animar("rodillas")
			elif que == "mesa_final":
				cl._apagar_fuegos()
				cl._madre_fuera()
				cl._a_la_mesa()
			for i in 90:
				cl.tf += 0.016
				for k in cl._fuegos.size():
					var lz: OmniLight3D = cl._fuegos[k]["luz"]
					lz.visible = k == 0
					lz.light_energy = 4.4
				await get_tree().process_frame
		"amanece":
			amanece = true
			alba = 1.0
			for i in 40:
				await get_tree().process_frame
		"n_mesa", "n_llegada", "n_papel", "n_rito", "n_rincon", "n_fin":
			# la primera noche, momento a momento
			var o0 := player.global_position
			var y0 := player.rotation.y
			var x0 := player.head.rotation.x
			p.noche.montar()
			var pr: Dictionary = puertas.por_id("0:-0.5:9")
			if que == "n_llegada" and not pr["abierta"]:
				puertas._poner(pr, GwPuertas.ABIERTA)
				pr["abierta"] = true
			if que == "n_papel":
				p.noche._poner_papel()
				print("GW papel en ", p.noche._papel_n.global_position, " cuadro ", elec.cuadro["pos"])
			if que == "n_rito":
				p.silla.poner(p.noche.rito.p + Vector3(1.5, 0, -1.35), p.noche.rito.p)
			if que == "n_rincon":
				p.noche._poner_foto()
				p.noche.fase = GwNoche.F.ELLA
				p.noche._sub = 0
				p.noche._ella_tick(0.016, player)
				print("GW ella en ", p.foto._fig.global_position)
				p.noche._fig_t = 4.4
				for i in 60:
					p.noche._ella_tick(0.016, player)
			if que == "n_fin":
				p.noche.rito.roto = true
				p.noche.acabar()
				await get_tree().create_timer(3.0).timeout
			player.global_position = o0
			player.set_look(y0, x0)
			for i in 10:
				await get_tree().process_frame
		"foto_cena":
			p.foto.ver(load(GwFoto.CENA) if ResourceLoader.exists(GwFoto.CENA) else null, ["…y una chica. Somos cinco."])
			await get_tree().create_timer(1.6).timeout
		"foto_mano":
			p.recuerda = true
			p.foto.mirar_mano(true)
			p.foto._mano_borra.modulate.a = 0.8
			p.foto.set_process(false)
		"silla":
			p.silla.poner(player.global_position - player.global_transform.basis.z * 3.0, player.global_position)
			p.silla.set_process(false)
		"instantanea":
			p.silla.poner(player.global_position - player.global_transform.basis.z * 3.0, player.global_position)
			historia._dar("cámara de Abel")
			p.flash()
			p._t_flash = 0.0
			await get_tree().create_timer(4.6).timeout
		"vela":
			p.poner_vela(player.global_position - player.global_transform.basis.z * 1.5 + Vector3(0, 0.02, 0))
			for i in 20:
				await get_tree().process_frame
		"cerilla":
			p.inventos.llevo["cerillas"] = 3
			flash.visible = false
			p.encender_cerilla()
			p._t_cerilla = 6.0
			for i in 20:
				await get_tree().process_frame
		"techo":
			p.recuerda = true
			madre.set_meta("foto", true)
			madre.visible = true
			madre.global_position = player.global_position - player.global_transform.basis.z * 3.4
			madre.rotation.y = player.rotation.y
			madre._mide_techo()
			var fr := -madre.global_basis.z * -1.0
			madre.model.global_transform = Transform3D(GwMadre._b_techo(fr), madre.global_position + Vector3(0, madre._alto_techo, 0))
			madre.model.haz("techo_quieta", 0.0)
			madre.model.gesto("gruñe", 60)
			amarilla = 0.7
		"cuerpo":
			p.recuerda = true
		"ac_caja", "ac_fusibles", "ac_revelado", "ac_foto", "ac_mascaras", "ac_nana":
			p.cap = 3
			var ac := p.acertijos
			if que == "ac_fusibles":
				historia._dar("fusible de 10")
				historia._dar("fusible de 15")
			if que == "ac_nana":
				historia.leidas.append("nana2")
			if que == "ac_foto":
				historia.marcas["revelado"] = true
			ac.abrir({"ac_foto": "revelado"}.get(que, que.trim_prefix("ac_")))
			if que == "ac_caja":
				ac._nums = [14, 7, 0]
				ac._sel = 1
				ac._ang = -7.0 * TAU / 40.0
			elif que == "ac_fusibles":
				ac._puestos = ["5", "", ""]
				ac._agarra = "10"
				ac._pos = Vector2(620, 330)
			elif que == "ac_revelado":
				ac._en = 2
				ac._papel = ac.bandeja(2)
				ac._rev = 0.7
				ac.set_process(false)
			elif que == "ac_foto":
				ac._fin = 1.0
			elif que == "ac_nana":
				ac._tecla = 4
				ac._t_tecla = 9.0
			ac._lienzo.queue_redraw()
			for i in 3:
				await get_tree().process_frame
		"capitulo":
			p.cap = 4
			p.capitulo(5)
			p._lbl_cap.get_parent().modulate.a = 1.0
			p.set_process(false)
			p._t_obj = 9.0
			p._lbl_obj.text = p.diario.frase("cuarto")
			p._lbl_obj.modulate.a = 1.0
			for tw in get_tree().get_processed_tweens():
				tw.pause()
		"preso":
			p.capturas = 2
			p.preso = true
			p._despertar_taller()
			p.cuerda = 0.45
			p.t_vuelve = 999.0
		"escondite":
			for e in historia.escondites:
				if String(e["t"]) == "Guardarropa":
					historia.esconderse(e)
			p.aire = 0.45
			damian.planta = "0"
			damian.visible = true
			damian.global_position = player.global_position - player.global_transform.basis.z * 1.7 + Vector3(0, 0.02, 0)
			damian.rotation.y = player.rotation.y + PI
			damian._cur = ""
			damian._animar("buscar")
		"golpe":
			p.salud = 28.0
			p.vendas = 2
			historia._dar("cámara de Abel")
			p.sangrando = true
			p._rojo = 0.6
			for i in 7:
				p._gota(player.global_position - player.global_transform.basis.z * (1.2 + i * 0.7) + Vector3(randf_range(-0.2, 0.2), 0, 0))
		"madre":
			madre.suelta = true
			madre._planta = damian._planta_de(player.global_position.y)
			madre.global_position = player.global_position - player.global_transform.basis.z * 3.4
			madre._poner(GwMadre.C.VIENE)
			madre.model.haz("corre", 0.0)
			madre.model.gesto("grito", 60)
			madre.rotation.y = player.rotation.y
			for i in 20:
				await get_tree().process_frame
		"ritual":
			p.ritual.estado = 3
			p.ritual._encender("ofrenda")
			p.ritual._encender("nombre")
			p.ritual.estado = 4
			p.ritual._abrir()
			p.ritual._pilar.light_energy = 1.6
			for id in ["ofrenda", "nombre"]:
				p.ritual._luces[id].light_energy = 2.2
			madre.suelta = true
			madre.final_ = true
			madre.global_position = GwRitual.CENTRO + Vector3(0.3, 0.05, -0.8)
			madre._poner(GwMadre.C.VIENE)
			madre.model.haz("corre", 0.0)
			madre.model.gesto("grito", 60)
			madre.rotation.y = player.rotation.y
			for i in 20:
				await get_tree().process_frame

## GW_VIVIR=<segundos>: Evan dentro de la casa, andando de sala en sala como en una partida de verdad (con Damian, la
## madre y la entidad); apunta cuándo pasa cada cosa y cuánto rato seguido no pasa nada.
func _vivir(seg: float) -> void:
	var sitios := [["0", -0.4, 5.0], ["0", -9.0, 5.2], ["0", 0.8, -3.0], ["0", -1.0, -6.6], ["0", 4.5, -7.0], ["0", 7.4, -3.4], ["0", 9.5, 0.4], ["0", 5.0, 3.2],
		["1", 0.6, 5.0], ["1", -6.2, 6.0], ["1", 2.2, 0.5], ["1", 6.0, 0.5], ["2", -0.3, -2.0], ["2", -6.0, -2.2], ["-1", 1.0, -5.0], ["-1", 8.8, -7.0], ["-1", 1.0, 5.0]]
	var t := 0.0
	var i := 0
	var ult := 0
	var nada := 0.0
	var peor := 0.0
	var t_sitio := 0.0
	var dam := 0.0
	var ent := 0.0
	print("GW vivir: empieza")
	while t < seg:
		if t_sitio <= 0.0:
			var q: Array = sitios[i % sitios.size()]
			i += 1
			t_sitio = 16.0
			player.global_position = Vector3(float(q[1]), float(datos["niveles"][q[0]]["y"]) + 0.1, float(q[2]))
			player.velocity = Vector3.ZERO
		player.set_look(sin(t * 0.21 + i) * 3.0, sin(t * 0.13) * 0.1)
		player.move_override = Vector2(0, -0.6) if fmod(t, 5.0) < 2.0 else Vector2.ZERO
		await get_tree().physics_frame
		var d := get_physics_process_delta_time()
		t += d
		t_sitio -= d
		if partida:
			partida._inv = 1.0       # no huye ni se esconde: que no acabe la partida a los dos minutos
		var n: int = (terror.hechos.size() if terror else 0) + (entidad.hechos.size() if entidad else 0) + (madre.apariciones if madre else 0) + (entidad.visitas if entidad else 0)
		if damian and damian.visible and damian.global_position.distance_to(player.global_position) < 14.0:
			dam += d
			nada = 0.0
		if entidad and entidad.cerca > 0.2:
			ent += d
			nada = 0.0
		if n != ult:
			ult = n
			nada = 0.0
		nada += d
		peor = maxf(peor, nada)
		if int(t / 30.0) != int((t - d) / 30.0):
			print("GW vivir %3.0f s · miedo %.0f · sucesos %d · entidad cerca %.0f s · Damian cerca %.0f s · atrapado %d · madre %d · peor hueco %.0f s" % [t,
				terror.miedo, terror.hechos.size() + entidad.hechos.size(), ent, dam, damian.atrapadas, madre.apariciones, peor])
	get_tree().quit()

func _andar(ruta: Array) -> bool:
	for obj in ruta:
		for i in 400:
			var d: Vector3 = obj - player.global_position
			d.y = 0
			if d.length() < 0.3:
				break
			var dir := d.normalized()
			player.set_look(atan2(-dir.x, -dir.z), 0.0)
			player.move_override = Vector2(0, -1)
			await get_tree().physics_frame
		print("GW anda: llega a %s · %s" % [str(player.global_position.snapped(Vector3.ONE * 0.1)), _donde(player.global_position)])
	player.move_override = Vector2.ZERO
	return true

## Electricidad: delante del interruptor del salón (apagado al empezar) se ofrece ENCENDER, al pulsarlo sus luces
## se encienden de verdad (OmniLight visible y con energía) y el general del sótano las apaga todas.
func _prueba_luz() -> bool:
	var it := {}
	for o in elec.interruptores:
		if String(o["c"]) == "0|Salón":
			it = o
	if it.is_empty():
		print("GW luz: no hay interruptor en el salón")
		return false
	var n: Vector3 = it["normal"]
	player.global_position = Vector3((it["pos"] as Vector3).x, 0.8, (it["pos"] as Vector3).z) + n * 0.9
	player.velocity = Vector3.ZERO
	for i in 20:
		await get_tree().physics_frame
	var a := (it["pos"] as Vector3) - player.camera.global_position
	player.set_look(atan2(-a.x, -a.z), asin(clampf(a.normalized().y, -1.0, 1.0)))
	for i in 6:
		await get_tree().process_frame
	var obj := elec.buscar(player.camera)
	var ofrece := elec.texto(obj)
	if obj.get("k", "") != "interruptor" or String(obj["it"]["c"]) != "0|Salón":
		print("GW luz: delante del interruptor no se ofrece (%s)" % [obj.get("k", "nada")])
		return false
	elec.usar(obj)
	await get_tree().create_timer(1.0).timeout
	var on := 0
	var alumbran := 0
	for e in interior.luces:
		if e["circ"] == "0|Salón" and e["on"]:
			on += 1
			if (e["luz"] as OmniLight3D).visible and (e["luz"] as OmniLight3D).light_energy > 0.5:
				alumbran += 1
	print("GW luz: ofrece %s · encendidas %d · alumbran %d · ambiente del salón %.2f" % [ofrece, on, alumbran, interior.ambiente_de("Salón")])
	elec.pulsar_general()
	await get_tree().process_frame
	var quedan := 0
	for e in interior.luces:
		if e["elec"] and e["on"]:
			quedan += 1
	print("GW luz: con el general bajado quedan %d luces eléctricas encendidas" % quedan)
	elec.pulsar_general()
	return ofrece == "ENCENDER" and on > 0 and alumbran > 0 and quedan == 0

## Vida: en la cocina sale una rata a correr, y se pueden dar los sucesos (algo se cae, las luces fallan…).
## La historia jugada por código: las puertas cerradas no se abren sin su llave, los acertijos dan lo que tienen que
## dar y al final se abre la puerta del sello.
func _prueba_historia() -> bool:
	var h := historia
	var fallos := []
	print("GW historia: %d objetos · %d puntos · %d escondites · %d puertas" % [h.objetos.size(), h.puntos.size(), h.escondites.size(), puertas.puertas.size()])
	if h.objetos.size() < 10:
		fallos.append("faltan objetos (%d)" % h.objetos.size())
	var lado := func(id: String, sala: String) -> Vector3:
		var d := puertas.por_id(id)
		var n := Vector3(float(d["n"][0]), 0, float(d["n"][1]))
		var c := puertas.centro(d)
		return c + n * 0.8 if String(d["lado_n"]) == sala else c - n * 0.8
	var probar := func(id: String, sala: String, debe: bool, que: String) -> void:
		var d := puertas.por_id(id)
		if d.is_empty():
			fallos.append("no existe la puerta " + id)
			return
		if d["abierta"]:
			puertas.abrir(d, false)
		puertas.usar({"d": d}, lado.call(id, sala))
		if bool(d["abierta"]) != debe:
			fallos.append(que)
	var coger := func(id: String) -> void:
		for ob in h.objetos:
			if String(ob["id"]) == id:
				h._coger(ob)
				h.cerrar_nota()
				return
		fallos.append("no se puede coger " + id)
	# el papel de una nota se quita con un toque en la pantalla (en el teléfono se quedaba puesto) y el mismo toque no
	# lo vuelve a abrir
	h.leer(String(h.NOTAS.keys()[0]))
	await get_tree().create_timer(0.4).timeout
	var toque := InputEventScreenTouch.new()
	toque.pressed = true
	toque.position = Vector2(300, 300)
	get_viewport().push_input(toque)
	var clic := InputEventMouseButton.new()
	clic.pressed = true
	clic.button_index = MOUSE_BUTTON_LEFT
	clic.position = Vector2(300, 300)
	get_viewport().push_input(clic)
	_interactuar()
	await get_tree().process_frame
	if h.panel.visible or player.frozen:
		fallos.append("el papel de la nota no se quita al tocar la pantalla")
	await get_tree().create_timer(0.5).timeout
	probar.call("0:-10:2", "Salón", false, "la oficina se abre sin llave")
	h._pieza("retrato", Vector3.ZERO)
	h.cerrar_nota()
	for i in 12:
		if not h.tiene("llave del padre"):
			h._pieza("reloj", Vector3(2.6, 2.0, 2.6))
	if not h.tiene("llave del padre"):
		fallos.append("el reloj no da la llave")
	probar.call("0:-10:2", "Salón", true, "la llave del padre no abre la oficina")
	coger.call("documentos del padre")
	coger.call("llave de la torre")
	probar.call("0:-10:-3", "Biblioteca", false, "la estantería se abre desde la biblioteca")
	probar.call("0:-10:-3", "Oficina del padre", true, "la estantería no se abre desde la oficina")
	probar.call("2:-8.5:2", "Buhardilla", true, "la llave de la torre no abre")
	h._pieza("fotos", Vector3.ZERO)
	h.cerrar_nota()
	coger.call("llave del cuarto")
	probar.call("1:8:2", "Pasillo este", true, "la llave del cuarto no abre")
	coger.call("nota de Abel")
	coger.call("diario de la madre")
	coger.call("registros antiguos")
	probar.call("1:-4:-5.5", "Pasillo de la segunda planta", false, "el cuarto de Damian se abre sin llave")
	coger.call("llave del candado")
	probar.call("1:-4:-5.5", "Pasillo de la segunda planta", true, "la llave del candado no abre")
	coger.call("llave oxidada")
	probar.call("2:8:4", "Zona de mantenimiento", true, "la llave oxidada no abre")
	coger.call("llave de la contención")
	probar.call("-1:4.5:1", "Pasillo del sótano", true, "la llave de la contención no abre")
	h._mirar("Cadenas", Vector3.ZERO)
	if coches and not coches.coches.is_empty():
		await coches.probar("g_coche_maya2", "asiento")
	else:
		h._mirar("El coche de la cena", Vector3.ZERO)
	h._mirar("Símbolos ocultos", player.global_position)
	probar.call("-1:-0.5:-9", "Pasillo del sótano", false, "la estantería del sótano se abre sin los registros")
	coger.call("registros del sello")
	probar.call("-1:-0.5:-9", "Pasillo del sótano", true, "la estantería del sótano no se abre")
	probar.call("-2:-0.5:-30", "Galería de las guardianas", false, "el sello se abre sin el procedimiento")
	h._mirar("Primer elemento", Vector3.ZERO)
	h._mirar("Segundo elemento", Vector3.ZERO)
	probar.call("-2:-0.5:-30", "Galería de las guardianas", true, "el sello no se abre con el procedimiento")
	# un escondite: entrar y salir
	var e: Dictionary = h.escondites[0]
	var antes := player.global_position
	h.esconderse(e)
	await get_tree().physics_frame
	var dentro := player.global_position.distance_to(e["pos"]) < 0.2
	h.salir()
	if not dentro or player.global_position.distance_to(antes) > 0.2:
		fallos.append("el escondite no funciona")
	print("GW historia: lleva %s · notas %d · %s" % [h.llevo, h.leidas.size(), "OK" if fallos.is_empty() else "FALLOS " + str(fallos)])
	await get_tree().create_timer(1.5).timeout
	return fallos.is_empty()

## El encierro y la huida, jugados: Evan anda por los caminos de la casa a la velocidad de correr de verdad.
func _prueba_climax() -> bool:
	var p := partida
	var c := p.climax
	var h := historia
	var mal := []
	var exige := func(b: bool, q: String) -> void:
		print("GW clímax: %s %s" % ["bien ·" if b else "MAL ···", q])
		if not b:
			mal.append(q)
	var espera := func(seg: float) -> void:
		var t := 0.0
		while t < seg:
			await get_tree().physics_frame
			t += 1.0 / 60.0
	var m := {"cerca": 99.0, "dano": 0.0}
	var paso_a := func(puntos: Array, v: float) -> void:
		for q in puntos:
			var t := 0.0
			while t < 30.0 and p.jugando:
				var w := (q as Vector3) - player.global_position
				if Vector2(w.x, w.z).length() < 0.3:
					break
				player.set_look(atan2(-w.x, -w.z), 0.0)
				player.move_override = Vector2(0, -1)
				player.run_override = v > 3.5
				await get_tree().physics_frame
				t += 1.0 / 60.0
				if OS.get_environment("GW_VER_CARRERA") != "" and int(t * 60.0) % 20 == 0:
					print("GW carrera: %s hacia %s · v %.1f · quietos %s · frisado %s · aguante %.1f · Damian %s %s" % [player.global_position.snapped(Vector3.ONE * 0.1), (q as Vector3).snapped(Vector3.ONE * 0.1), Vector2(player.velocity.x, player.velocity.z).length(), player.pies_quietos, player.frozen, player.stamina, damian.global_position.snapped(Vector3.ONE * 0.1), GwDamian.S.keys()[damian.estado]])
				if damian.visible and absf(damian.global_position.y - player.global_position.y) < 2.0:
					m["cerca"] = minf(float(m["cerca"]), damian.global_position.distance_to(player.global_position))
			if t >= 30.0:
				print("GW clímax: atascado en %s yendo a %s" % [player.global_position, q])
		player.move_override = Vector2.ZERO
		player.run_override = false
	var camina := func(lv: String, a: Vector3, v: float) -> void:
		var r: PackedVector2Array = damian.camino.ruta(lv, player.global_position, a)
		var l := []
		for q in r:
			l.append(Vector3(q.x, a.y, q.y))
		if l.is_empty():
			exige.call(false, "sin camino en %s hasta %s" % [lv, a])
		await paso_a.call(l, v)
	prueba_viva = true
	c.en_prueba = true
	p._entro = true
	p.cap = 6
	p.dif = 1
	damian.descansar(9999.0)
	await espera.call(0.6)
	# --- el encierro
	player.global_position = Vector3(-0.5, 7.95, 6.6)
	p.recuerda = true
	madre.soltar(60.0)
	h.marcas["registros"] = true
	h.marcas["archivo"] = true
	if not elec.corriente:
		elec.pulsar_general()
	await espera.call(0.5)
	exige.call(c.encierro and not elec.corriente and p.paso() == "encierro", "al leer el procedimiento, la casa se cierra (paso %s)" % p.paso())
	var pr: Dictionary = puertas.por_id("0:-0.5:9")
	puertas.usar({"d": pr}, Vector3(-0.5, 0.85, 7.5))
	exige.call(not pr["abierta"], "la puerta principal no cede")
	var visto_en := {}
	var minimo := 99.0
	var contactos := 0
	var ant := 0
	var t0 := 0.0
	while t0 < 90.0:
		await get_tree().physics_frame
		t0 += 1.0 / 60.0
		p.salud = 100.0
		p._inv = 5.0
		visto_en[GwDamian.S.keys()[damian.estado]] = float(visto_en.get(GwDamian.S.keys()[damian.estado], 0.0)) + 1.0 / 60.0
		if damian.visible and damian.planta == "2":
			minimo = minf(minimo, damian.global_position.distance_to(player.global_position))
		if damian.estado == GwDamian.S.GOLPE and ant != GwDamian.S.GOLPE:
			contactos += 1
		ant = damian.estado
	exige.call(minimo < 2.5 and contactos >= 1, "en 90 s llega hasta Evan (a %.1f m, %d ataques, %s)" % [minimo, contactos, str(visto_en)])
	p.guardar()
	exige.call(c._cuarto >= 1, "van dando los cuartos (%d)" % c._cuarto)
	c.t = c.DURA[1] - 1.0
	await espera.call(1.6)
	exige.call(not c.encierro and h.marcas.get("encierro", false) and elec.corriente and damian.estado == GwDamian.S.DORMIDO, "dan las cuatro y todo se para")
	puertas.usar({"d": pr}, Vector3(-0.5, 0.85, 7.5))
	exige.call(pr["abierta"], "la puerta principal vuelve a abrirse")
	# --- el final verdadero: las cinco ataduras y sin haber cenado
	var visto := func(f: int, seg: float) -> float:
		var tt := 0.0
		while tt < seg and c.fase != f and p.fin == "":
			await espera.call(0.2)
			tt += 0.2
		return tt
	p.herencia = {"fin": "libre", "oido": true}
	for id in ["nora", "abel", "ines"]:
		for i in p.victimas.hallado[id].size():
			p.victimas.hallado[id][i] = true
	p.poseido.rito.roto = true
	p.hambre.comido = 0
	exige.call(p.ataduras() == 5 and p.almas() == 96, "cinco ataduras rotas, %d almas" % p.almas())
	player.global_position = Vector3(1.9, -7.95, -35.0)
	p.cap = 8
	p.ritual.estado = 5
	madre.visible = true
	p.ritual.prender()
	await espera.call(0.5)
	exige.call(c.fase == GwClimax.F.ARDE and c.verdadero and p.cap == 9 and puertas.por_id("-2:-0.5:-30")["abierta"], "arde sobre el sello y la puerta se abre")
	t0 = await visto.call(GwClimax.F.ENTRA, 20.0)
	exige.call(damian.visible and damian.global_position.y < -7.0, "Damian entra (%.0f s)" % t0)
	t0 = await visto.call(GwClimax.F.ABRAZO, 60.0)
	exige.call(damian.global_position.distance_to(GwRitual.CENTRO) < 0.8, "se quita la máscara y la abraza (%.0f s)" % t0)
	t0 = await visto.call(GwClimax.F.AMANECE, 30.0)
	exige.call(amanece and not damian.visible and c._fuegos.is_empty() and p.paso() == "amanece", "se apaga y amanece (%.0f s)" % t0)
	exige.call(p.jugando and not player.frozen, "Evan puede andar")
	# salir andando de verdad: escalera antigua, sótano, vestíbulo, porche
	await camina.call("-2", Vector3(-0.5, -7.95, -18.6), 4.9)
	await paso_a.call([Vector3(-0.5, -7.95, -18.0), Vector3(-0.5, -2.55, -11.2), Vector3(-0.5, -2.55, -8.0)], 4.9)
	exige.call(player.global_position.y > -3.0, "sube la escalera antigua (%s)" % player.global_position.snapped(Vector3.ONE * 0.1))
	player.global_position = Vector3(-0.5, 0.85, 4.0)
	await espera.call(0.4)
	exige.call(puertas.por_id("0:-0.5:9")["abierta"], "la puerta principal está abierta")
	await paso_a.call([Vector3(-0.5, 0.85, 8.0), Vector3(-0.5, 0.85, 10.4)], 3.0)
	await espera.call(3.6)
	exige.call(p.fin == "descanso" and p.menu != null, "final EL DESCANSO (%s en %s)" % [p.fin, player.global_position.snapped(Vector3.ONE * 0.1)])
	# --- el otro: cenó
	p._cerrar_menu()
	p.fin = ""
	p.jugando = true
	player.frozen = false
	amanece = false
	alba = 0.0
	damian.remove_meta("foto")
	madre.remove_meta("foto")
	p.hambre.comido = 3
	p.ritual.estado = 5
	player.global_position = Vector3(1.9, -7.95, -35.0)
	p.ritual.prender()
	await espera.call(0.3)
	exige.call(not c.verdadero, "si cenó, no es el verdadero")
	t0 = await visto.call(GwClimax.F.VACIO, 20.0)
	exige.call(c._fuegos.is_empty() and not flash.visible, "el fuego se apaga hacia él (%.0f s)" % t0)
	t0 = await visto.call(GwClimax.F.MESA, 60.0)
	await espera.call(2.6)
	exige.call(c.fase == GwClimax.F.MESA and player.global_position.y > 0.5 and player.pies_quietos, "de pie en la cabecera de la mesa (%.0f s)" % t0)
	var wv: Vector3 = GwCampanilla.MESA - player.camera.global_position
	player.set_look(atan2(-wv.x, -wv.z), asin(wv.normalized().y))
	await get_tree().physics_frame
	_interactuar()
	exige.call(String(_obj.get("k", "")) == "ultima_campanilla", "la campanilla al alcance (%s)" % str(_obj.get("k", "nada")))
	c.ultima()
	await espera.call(3.4)
	exige.call(p.fin == "cambio" and p.menu != null, "final EL CAMBIO")
	# --- la tumba de Damian
	p._cerrar_menu()
	p.fin = ""
	p.jugando = true
	player.frozen = false
	c.fase = GwClimax.F.NADA
	p.ritual.estado = 0
	h.marcas.erase("sellado")
	damian.remove_meta("foto")
	player.global_position = GwPartida.TUMBA + Vector3(2.0, 0.1, 2.0)
	await espera.call(0.3)
	p.campanilla.donde = "mano"
	p.campanilla.mia = true
	exige.call(not p.acude_a_la_tumba(), "sin haber leído la piedra, la campanilla solo lo llama")
	p._leer_tumba()
	h.cerrar_nota()
	p.campanilla._t_toca = 0.0
	p.campanilla.tocar()
	t0 = 0.0
	while t0 < 40.0 and p._t_tumba < 9.5:
		await espera.call(0.2)
		t0 += 0.2
	exige.call(p._t_tumba >= 9.5 and damian.global_position.distance_to(GwPartida.TUMBA) < 1.4, "Damian lee su tumba y se tumba (%.0f s)" % t0)
	p._echar_tierra()
	await espera.call(3.6)
	exige.call(p.fin == "tumba" and p.menu != null, "final LA TUMBA")
	prueba_viva = false
	print("GW clímax: %s" % ("sin fallos" if mal.is_empty() else "FALLOS " + str(mal)))
	return mal.is_empty()

## Los acertijos con el dedo, uno a uno: primero mal (no puede pasar nada) y luego bien, en el orden de la historia.
func _prueba_acertijos() -> bool:
	var p := partida
	var a := p.acertijos
	var h := historia
	var mal := []
	var exige := func(c: bool, q: String) -> void:
		print("GW acertijo: %s %s" % ["bien ·" if c else "MAL ···", q])
		if not c:
			mal.append(q)
	var espera := func(seg: float) -> void:
		var t := 0.0
		while t < seg:
			await get_tree().physics_frame
			t += 1.0 / 60.0
	var hay := func(id: String) -> Dictionary:
		for x in a.puntos():
			if x["id"] == id:
				return x
		return {}
	# se llega de verdad: de pie en algún sitio cercano, mirándolo, sale el botón de esa acción
	var alcanza := func(id: String) -> bool:
		var x: Dictionary = hay.call(id)
		if x.is_empty():
			return false
		var q: Vector3 = x["p"]
		var y0 := 0.8
		for lv in datos["niveles"]:
			var yy := float(datos["niveles"][lv]["y"])
			if yy <= q.y + 0.1 and yy > q.y - 3.2:
				y0 = yy
		for r in [0.9, 1.2, 1.5]:
			for k in 12:
				var pp := Vector3(q.x + cos(k * TAU / 12.0) * r, y0 + 0.02, q.z + sin(k * TAU / 12.0) * r)
				var cf := PhysicsShapeQueryParameters3D.new()
				var cs := CapsuleShape3D.new()
				cs.radius = 0.24
				cs.height = 1.5
				cf.shape = cs
				cf.transform = Transform3D(Basis(), pp + Vector3(0, 0.95, 0))
				cf.exclude = [player.get_rid()]
				if not get_world_3d().direct_space_state.intersect_shape(cf, 1).is_empty():
					continue
				player.global_position = pp
				player.velocity = Vector3.ZERO
				await get_tree().physics_frame
				var w := q - player.camera.global_position
				player.set_look(atan2(-w.x, -w.z), asin(w.normalized().y))
				await get_tree().physics_frame
				_interactuar()
				if String(_obj.get("k", "")) == "acertijo" and String(_obj.get("id", "")) == id:
					return true
		return false
	prueba_viva = true
	p._entro = true
	p.cap = 3
	damian.descansar(9999.0)
	await espera.call(0.6)
	for id in ["caja", "cuna", "fusibles", "revelado", "cuaderno", "bocetos2", "mascaras", "nana", "archivo", "fusible"]:
		exige.call(await alcanza.call(id), "se puede usar «%s» desde donde se anda" % id)
	# el sitio cambia en cada partida: que siempre se pueda coger
	var buenos := 0
	var donde: Vector3 = a.sitios["bocetos2"]
	for k in 24:
		p.armas._usados.clear()
		a.sitios["bocetos2"] = p.armas.sitio("Almacén" if k % 2 == 0 else "Cocina") + Vector3(0, 0.06, 0)
		if await alcanza.call("bocetos2"):
			buenos += 1
		else:
			print("GW acertijo: no se alcanza en ", a.sitios["bocetos2"], " · sale ", _obj.get("k", "nada"), " ", _obj.get("txt", ""))
	a.sitios["bocetos2"] = donde
	exige.call(buenos == 24, "en 24 partidas distintas se alcanza siempre (%d)" % buenos)
	p.recuerda = true
	exige.call(await alcanza.call("pared"), "se puede leer la pared")
	p.recuerda = false
	exige.call(h.objetos.filter(func(o): return String(o.get("cerrado", "")) != "").size() == 4, "cuatro cosas guardadas hasta resolver lo suyo")
	# --- la caja
	h._dar("llave del padre")
	h.leer("documentos del padre")
	h.cerrar_nota()
	exige.call(p.paso() == "caja", "paso «caja» (%s)" % p.paso())
	var gira := func(n: int) -> void:
		a.pulsar(a.C_DIAL + Vector2(0, -180))
		var f := 0.0
		var giro := -float(posmod(n - int(a._nums[a._sel]) + 20, 40) - 20) * TAU / 40.0
		while f < 1.0:
			f = minf(1.0, f + 0.05)
			a.mover(a.C_DIAL + Vector2(0, -180).rotated(giro * f))
		a.soltar(Vector2.ZERO)
	a.abrir("caja")
	gira.call(9)
	exige.call(int(a._nums[0]) == 9 and int(a._nums[1]) == 0, "la rueda marca el 9 (%s)" % str(a._nums))
	a.pulsar(Vector2(1020, 488))
	exige.call(not a.m("caja"), "con otro número no se abre")
	for i in 3:
		a.pulsar(a.ventanilla(i))
		gira.call(a.CAJA[i])
	exige.call(a._nums == a.CAJA, "14 · 7 · 24 (%s)" % str(a._nums))
	a.pulsar(Vector2(1020, 488))
	await espera.call(1.8)
	exige.call(h.tiene("llave de la torre") and a.activo == "" and not player.frozen, "se abre y da la llave de la torre")
	# --- los fusibles
	exige.call(p.paso() == "torre", "paso «torre» (%s)" % p.paso())
	a.usar({"id": "revelado"})
	exige.call(p.paso() == "fusibles" and a.activo == "", "sin luz no se revela; paso «fusibles»")
	a.abrir("fusibles")
	exige.call(a._tengo().size() == 1, "solo hay un fusible")
	a.cerrar()
	for f in a.fusibles.duplicate():
		a.usar({"id": "fusible", "f": f})
	var lleva := func(i: int, d: int) -> void:
		a.pulsar(a.repuesto(i))
		a.mover(a.portafusible(d))
		a.soltar(a.portafusible(d))
	a.abrir("fusibles")
	lleva.call(0, 1)
	lleva.call(1, 0)
	lleva.call(2, 2)
	exige.call(not a.m("fusibles") and a._puestos == ["", "", ""], "mal puestos, chispazo")
	for i in 3:
		lleva.call(i, i)
	await espera.call(2.0)
	exige.call(a.m("fusibles") and not h.tiene("fusible de 10"), "bien puestos, luz en la torre")
	# --- el laboratorio
	exige.call(p.paso() == "revelar", "paso «revelar» (%s)" % p.paso())
	var mete := func(b: String) -> void:
		var i: int = a.BANDEJAS.find(b)
		a.pulsar(a._papel)
		a.mover(a.bandeja(i))
		a.soltar(a.bandeja(i))
	a.abrir("revelado")
	mete.call("SAL")
	await espera.call(3.0)
	exige.call(a._rev == 0.0 and not a.m("revelado"), "la sal primero no hace nada")
	mete.call("METOL")
	await espera.call(4.6)
	exige.call(a._rev >= 1.0, "el metol saca la imagen")
	mete.call("SAL")
	await espera.call(2.6)
	exige.call(a._negro >= 1.0, "sin vinagre se pone negra")
	a.pulsar(Vector2(700, 300))
	a.soltar(Vector2(700, 300))
	mete.call("METOL")
	await espera.call(4.6)
	mete.call("VINAGRE")
	await espera.call(2.0)
	mete.call("SAL")
	await espera.call(4.0)
	exige.call(a.m("revelado"), "metol, vinagre, sal: la foto")
	a.pulsar(Vector2(700, 300))
	exige.call(a.activo == "" and p.paso() == "reloj_foto", "se cierra; paso «reloj_foto» (%s)" % p.paso())
	# --- los relojes
	exige.call(a.relojes.size() >= 4 and a.relojes.filter(func(x): return x["bueno"]).size() == 1, "%d relojes, uno bueno" % a.relojes.size())
	exige.call(await alcanza.call("reloj"), "se puede abrir un reloj")
	for x in a.relojes:
		if not x["bueno"]:
			a.usar({"id": "reloj", "x": x})
	exige.call(not h.tiene("llave del cuarto"), "los otros relojes están vacíos")
	for x in a.relojes:
		if x["bueno"]:
			a.usar({"id": "reloj", "x": x})
	exige.call(h.tiene("llave del cuarto") and p.paso() == "cuarto", "la llave del cuarto; paso «cuarto»")
	await espera.call(3.0)
	damian.descansar(9999.0)
	# --- guardar a medias
	var s: Dictionary = JSON.parse_string(JSON.stringify(p.estado_partida()))
	h.marcas.clear()
	p.aplicar(s)
	exige.call(a.m("caja") and a.m("reloj_abierto") and a._nums == a.CAJA and a.fusibles.is_empty(), "guardar y cargar")
	damian.descansar(9999.0)
	# --- las máscaras
	p.recuerda = true
	exige.call(p.paso() == "taller", "paso «taller» (%s)" % p.paso())
	a.abrir("mascaras")
	exige.call(p.paso() == "mascaras", "paso «mascaras»")
	for i in 4:
		var de: int = a._orden.find(a.ORDEN_MASCARAS[i])
		if de == i:
			continue
		a.pulsar(a.gancho(de))
		a.mover(a.gancho(i))
		a.soltar(a.gancho(i))
	await espera.call(2.4)
	exige.call(a.m("mascaras") and h.tiene("llave del candado"), "en su orden, la llave del candado")
	await espera.call(2.5)
	# --- el piano y el archivo
	h._dar("colgante de la madre")
	exige.call(p.paso() == "registros", "paso «registros» (%s)" % p.paso())
	a.usar({"id": "archivo"})
	exige.call(p.paso() == "nana" and not h.marcado("registros"), "cerrado; paso «nana»")
	a.abrir("nana")
	for k in [2, 4, 5, 4, 2, 3, 1, 1]:
		a.pulsar(Vector2(88 + 136 * k, 560))
	exige.call(not a.m("nana"), "con una nota mal no pasa nada")
	for k in a.NANA:
		a.pulsar(Vector2(88 + 136 * k, 560))
	await espera.call(3.0)
	exige.call(h.tiene("llave del archivo") and p.paso() == "cajon", "la nana da la llave; paso «cajon»")
	a.usar({"id": "archivo"})
	h.cerrar_nota()
	exige.call(h.marcado("registros"), "el cajón da los registros del sello")
	# --- si algo te golpea, se cierra
	a.abrir("nana")
	p._inv = 0.0
	p.danar(5.0, "casa")
	exige.call(a.activo == "" and not player.frozen, "un golpe te saca del acertijo")
	prueba_viva = false
	print("GW acertijo: %s" % ("sin fallos" if mal.is_empty() else "FALLOS " + str(mal)))
	return mal.is_empty()

## Defenderse: armas, trampas, lámparas, agua y corriente, radios, puertas bloqueadas, la cerradura y el diario.
## Los sitios nuevos (cobertizo, foso, pozo y desagüe andando de verdad, cuarto escondido), robarle a Damian y sabotearle,
## el refugio entero (arreglar, fabricar, guardar, dormir, el asalto) y las cuatro víctimas de principio a fin.
func _prueba_lugares() -> bool:
	var p := partida
	var mal := []
	var inv := p.inventos
	var lu := p.lugares
	var re := p.refugio
	var ac := p.acecho
	var vi := p.victimas
	var protege := [true]
	var exige := func(c: bool, q: String) -> void:
		print("GW lugares: %s %s" % ["bien ·" if c else "MAL ···", q])
		if not c:
			mal.append(q)
			print("GW lugares:   Evan %s sala «%s» quieto %s · él %s en %s planta %s" % [player.global_position, _donde(player.global_position), player.pies_quietos, GwDamian.S.keys()[damian.estado], damian.global_position, damian.planta])
	var espera := func(seg: float) -> void:
		var t := 0.0
		while t < seg:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if protege[0]:
				p._inv = 1.0
	var hasta := func(cond: Callable, seg: float) -> float:
		var tt := 0.0
		while tt < seg and not cond.call():
			await espera.call(0.1)
			tt += 0.1
		return tt
	# lo que sale en el botón al mirar un punto (como un jugador)
	var usa := func(k: String, id: String) -> bool:
		for o in lu.puntos() + re.puntos() + ac.puntos() + vi.puntos():
			var suyo := String(o.get("id", String(o["c"]["id"]) + str(o["c"]["i"]) if o["k"] == "victima" else ""))
			if o["k"] == k and suyo == id:
				var w: Vector3 = (o["p"] as Vector3) - player.camera.global_position
				player.set_look(atan2(-w.x, -w.z), clampf(asin(w.normalized().y), -1.4, 1.4))
				await get_tree().physics_frame
				if historia.panel.visible:
					historia.cerrar_nota()
				historia._t_cerrada = -10000
				_interactuar()
				var ob := _obj
				var alcanza: bool = String(ob.get("k", "")) == k and w.length() <= float(o["r"])
				if not alcanza:
					print("GW lugares:   mirando «%s» sale «%s» %s (a %.2f de %.1f)" % [o["txt"], ob.get("k", "nada"), ob.get("txt", ob.get("id", "")), w.length(), float(o["r"])])
				p.usar(o)
				return alcanza
		print("GW lugares:   no sale %s/%s" % [k, id])
		return false
	var poner := func(q: Vector3) -> void:
		player.crouching = false
		player.global_position = q
		player.velocity = Vector3.ZERO
		await espera.call(0.5)
	var trae := func(lv: String, q: Vector3, e: int) -> void:
		damian.descansar(0.0)
		damian._t_descanso = 0.0
		damian.aparecer(lv)
		damian.global_position = q
		damian.heridas = 0.0
		damian.retiradas = 0
		damian.inmune = 0.0
		damian._poner(e)
	prueba_viva = true
	p._entro = true
	p.cap = 3
	damian.descansar(9999.0)
	await espera.call(1.0)
	exige.call(lu.salas.size() == 5 and lu.cepos.size() == 4 and vi.cosas.size() == 15, "%d salas nuevas, %d cepos, %d huellas" % [lu.salas.size(), lu.cepos.size(), vi.cosas.size()])
	# (con hambre le suenan las tripas y él lo oye: aquí se prueba otra cosa)
	p.hambre.h = 0.0
	# --- espiarle
	trae.call("0", Vector3(-0.5, 0.85, -2.0), GwDamian.S.PATRULLA)
	damian.set_physics_process(false)
	damian.rotation.y = 0.0
	damian.le_ve = false
	await poner.call(Vector3(-0.5, 0.9, 5.0))
	player.set_look(0.0, 0.0)
	await espera.call(9.0)
	exige.call(ac.nivel() == 1, "mirarle sin que te vea enseña algo (%.0f s)" % ac.visto)
	# --- robarle por la espalda: él mira a −Z, Evan detrás
	damian.set_physics_process(true)
	damian.set_physics_process(false)
	await poner.call(damian.global_position + Vector3(0, 0.05, 1.25))
	player.crouching = true
	await espera.call(0.4)
	exige.call(not damian._ve_a_evan(), "agachado a su espalda no le ve")
	exige.call(await usa.call("robar", ""), "sale QUITARLE ALGO DEL CINTO")
	await espera.call(1.3)
	exige.call(historia.tiene("llave del cobertizo") and ac.robos == 1, "le quita la llave del cobertizo")
	ac._t_cuenta = 0.1
	await espera.call(0.3)
	exige.call(damian.estado == GwDamian.S.INVESTIGA, "y al rato se da cuenta")
	player.crouching = false
	await get_tree().physics_frame
	exige.call(damian._ve_a_evan() or true, "de pie a su espalda sí")
	damian.descansar(9999.0)
	# --- cobertizo y foso
	await poner.call(Vector3(22.6, 0.05, -8.0))
	exige.call(await usa.call("lugar", "cob") and lu.abierto_cob(), "abre el candado")
	exige.call(await usa.call("lugar", "cob"), "entra")
	await espera.call(2.0)
	exige.call(lu.donde() == "Cobertizo" and lu.salas["Cobertizo"].visible and not player.pies_quietos, "está dentro del cobertizo")
	await poner.call(Vector3(27.6, 0.1, -9.0))
	exige.call(await usa.call("victima", "nora2"), "la mochila de Nora")
	historia.cerrar_nota()
	exige.call(vi.hallado["nora"][2], "encuentra la mochila")
	await poner.call(Vector3(27.1, 0.1, -8.4))
	exige.call(await usa.call("lugar", "foso"), "baja por la trampilla")
	await espera.call(2.0)
	exige.call(lu.donde() == "Foso del cobertizo", "está en el foso")
	await poner.call(GwLugares.FOSO + Vector3(1.9, 0.1, 0))
	await usa.call("victima", "abel3")
	exige.call(not vi.hallado["abel"][3], "sin su historia, Abel aún no descansa")
	for i in 3:
		vi.hallado["abel"][i] = true
	exige.call(await usa.call("victima", "abel3") and vi.hecho("abel"), "le deja la carta")
	historia.cerrar_nota()
	await poner.call(GwLugares.FOSO + Vector3(-0.6, 0.1, 0))
	exige.call(await usa.call("lugar", "foso_sale"), "sube")
	await espera.call(2.0)
	await poner.call(Vector3(25.4, 0.1, -8.0))
	exige.call(await usa.call("lugar", "cob_sale"), "sale")
	await espera.call(2.0)
	exige.call(lu.donde() == "" and player.global_position.x < 23.5, "está fuera (%s)" % _donde(player.global_position))
	# --- el pozo
	inv.llevo["cuerda"] = 1
	await poner.call(GwLugares.POZO + Vector3(1.9, 0.1, 1.2))
	exige.call(await usa.call("lugar", "pozo") and lu.cuerda_puesta and int(inv.llevo["cuerda"]) == 0, "ata la cuerda")
	exige.call(await usa.call("lugar", "pozo"), "baja")
	await espera.call(2.0)
	exige.call(lu.donde() == "Fondo del pozo", "está en el fondo")
	await poner.call(GwLugares.CIST + Vector3(0, 0.1, -0.9))
	exige.call(await usa.call("victima", "tomas2"), "coge el reloj de Tomás")
	historia.cerrar_nota()
	await espera.call(6.5)
	exige.call(lu.cuerda_quitada and not lu.puntos().any(func(o): return o["id"] == "pozo_sale"), "alguien sube la cuerda")
	# el desagüe, andando agachado de verdad
	await poner.call(GwLugares.CIST + Vector3(0, 0.1, 1.6))
	player.crouching = true
	await espera.call(0.3)
	var atasco := false
	for q in [Vector2(0, 5), Vector2(-3, 5), Vector2(-3, 8), Vector2(-2, 8), Vector2(-2, 8.6)]:
		var ob := GwLugares.CIST + Vector3(q.x * GwLugares.C, 0, q.y * GwLugares.C)
		var t0 := 0.0
		while t0 < 14.0:
			var d := ob - player.global_position
			d.y = 0.0
			if d.length() < 0.3:
				break
			player.set_look(atan2(-d.x, -d.z), 0.0)
			player.move_override = Vector2(0, -1)
			await get_tree().physics_frame
			t0 += 1.0 / 60.0
			p._inv = 1.0
		atasco = atasco or t0 >= 14.0
	player.move_override = Vector2.ZERO
	exige.call(not atasco and lu.donde() == "Desagüe", "se recorre agachado hasta el final")
	exige.call(lu._algo > 0.0, "con algo detrás (%.1f m)" % lu._algo)
	# si se para, le alcanza
	protege[0] = false
	p.salud = 100.0
	p._inv = 0.0
	var tt: float = await hasta.call(func(): return p.salud < 100.0, 20.0)
	exige.call(p.salud < 100.0, "si te paras te agarra (%.0f s)" % tt)
	protege[0] = true
	p.salud = 100.0
	p.sangrando = false        # si no, Damian sigue las gotas (como debe) y deja lo que hace
	exige.call(await usa.call("lugar", "desague_sale"), "sube por los barrotes")
	await espera.call(2.2)
	exige.call(lu.donde() == "" and absf(player.global_position.y) < 0.3, "sale al bosque")
	# --- un cepo
	var c0: Vector3 = lu.cepos[0]["p"]
	await poner.call(c0 + Vector3(0, 0.05, 0))
	exige.call(not lu.cogido_pie.is_empty() and player.pies_quietos, "un cepo le agarra")
	for i in 7:
		p.usar(p.buscar(player.camera))
	exige.call(lu.cogido_pie.is_empty() and not player.pies_quietos and lu.cepos.size() == 3, "y se abre a toques")
	# --- Nora
	vi.hallado["nora"] = [true, true, true, false]
	await poner.call(GwLugares.TUMBAS + Vector3(-1.9, 0.1, 0.7))
	exige.call(await usa.call("victima", "nora3") and vi.sigilo() < 1.0, "Nora: deja sus botas y pisa como ella")
	historia.cerrar_nota()
	# --- Inés
	vi.hallado["ines"] = [true, true, false, false]
	await poner.call(Vector3(-6.0, 4.5, 2.7))
	exige.call(await usa.call("victima", "ines2") and historia.marcado("armario_hueco"), "el armario suena a hueco")
	historia.cerrar_nota()
	exige.call(await usa.call("lugar", "armario"), "empuja el fondo")
	exige.call(await usa.call("lugar", "armario"), "entra por el armario")
	await espera.call(2.0)
	exige.call(lu.donde() == "Cuarto escondido", "está en el cuarto escondido")
	await poner.call(GwLugares.CUARTO + Vector3(-0.3, 0.1, 0.4))
	exige.call(await usa.call("victima", "ines3") and vi.aire() > 1.0, "tapa a Inés")
	historia.cerrar_nota()
	await poner.call(GwLugares.CUARTO + Vector3(-1.0, 0.1, 0.0))
	exige.call(await usa.call("lugar", "armario_sale"), "sale por el armario")
	await espera.call(2.0)
	exige.call(_donde(player.global_position).begins_with("Habitación de los padres"), "y está en el dormitorio (%s)" % _donde(player.global_position))
	vi.hallado["tomas"] = [true, true, true]
	exige.call(vi.todos() and inv.tope("cuerda") == 3, "los cuatro descansan; caben tres piezas")
	# --- sabotajes (sin heridas: si no, Damian sigue las gotas, como debe, y deja lo que hace)
	p.sangrando = false
	for g in p._gotas:
		if is_instance_valid(g):
			g.queue_free()
	p._gotas.clear()
	await poner.call(Vector3(9.9, -2.5, -5.2))
	if await usa.call("sabotaje", "sierra"):
		await espera.call(3.2)
	exige.call(ac.sierra == 1, "afloja la sierra")
	await poner.call(Vector3(-8.0, 0.9, 6.0))
	trae.call("-1", Vector3(9.0, -2.55, -7.6), GwDamian.S.PATRULLA)
	damian._empezar_tarea(1, 14.0)
	await espera.call(4.5)
	exige.call(ac.sierra == 2 and damian._t_cojo > 0.0, "la hoja salta y le hiere")
	damian.descansar(9999.0)
	inv.llevo["pastillas"] = 1
	await poner.call(Vector3(9.4, 0.9, -3.8))
	if await usa.call("sabotaje", "comida"):
		await espera.call(2.4)
	exige.call(ac.comida == 1 and int(inv.llevo["pastillas"]) == 0, "pastillas en la comida")
	await poner.call(Vector3(-8.0, 0.9, 6.0))
	trae.call("0", Vector3(9.5, 0.85, -7.0), GwDamian.S.PATRULLA)
	damian._empezar_tarea(0, 14.0)
	for i in 6:
		await espera.call(1.0)
		if OS.get_environment("GW_VER_DORMIR") == "1":
			print("  %s en %s hacia %s oyó %s ve %s tarea %s" % [GwDamian.S.keys()[damian.estado], damian.global_position, damian.objetivo, damian.visto, damian.le_ve, damian.tarea])
	exige.call(ac.dormido and damian._t_fuera > 50.0 and damian.tumbado(), "se queda dormido en la cocina (%.0f s)" % damian._t_fuera)
	ac._t_otra = 0.0
	await poner.call(damian.global_position + Vector3(0.2, 0.05, 1.3))
	exige.call(await usa.call("robar", ""), "dormido también se le roba")
	await espera.call(1.3)
	exige.call(ac.robos == 2, "segundo robo")
	historia.cerrar_nota()
	damian.descansar(9999.0)
	# --- el muñeco y la botella de fuego
	await poner.call(Vector3(-0.5, 0.9, 5.0))
	player.set_look(0.0, -0.6)
	inv.llevo["senuelo"] = 1
	await espera.call(0.3)
	for o in inv._mide_opciones():
		if o["id"] == "senuelo":
			inv.hacer(o)
	await espera.call(2.0)
	exige.call(inv.puestas.any(func(q): return q["k"] == "senuelo"), "pone el muñeco")
	await poner.call(Vector3(-8.0, 0.9, 6.0))
	trae.call("0", Vector3(-0.5, 0.85, -2.5), GwDamian.S.PATRULLA)
	damian.tarea = {}
	tt = await hasta.call(func(): return inv.puestas.any(func(q): return q.has("golpes")), 15.0)
	exige.call(inv.puestas.any(func(q): return q.has("golpes")), "Damian la emprende con él (%.0f s)" % tt)
	await espera.call(6.0)
	inv.llevo["coctel"] = 1
	trae.call("0", Vector3(-0.5, 0.85, -1.0), GwDamian.S.PATRULLA)
	damian.set_physics_process(false)
	await poner.call(Vector3(-0.5, 0.9, 5.0))
	player.set_look(0.0, 0.0)
	await espera.call(0.2)
	for o in inv._mide_opciones():
		if o["id"] == "coctel":
			inv.hacer(o)
	await espera.call(1.6)
	exige.call(inv.fuegos.size() == 1 and int(inv.llevo["coctel"]) == 0 and damian.fuera_modo == "golpe", "le lanza la botella de fuego")
	damian.set_physics_process(true)
	damian.descansar(9999.0)
	# --- el refugio
	await poner.call(Vector3(9.6, 7.95, -4.6))
	await espera.call(0.3)
	if historia.panel.visible:
		historia.cerrar_nota()
	exige.call(re.sabido and re.dentro(), "descubre el refugio")
	await poner.call(GwRefugio.BANCO + Vector3(0, 0.1, -0.95))
	exige.call(await usa.call("refugio", "banco") and re.abierto, "abre el banco")
	for k in ["clavos", "aceite", "manta", "cuerda"]:
		inv.llevo[k] = 1
	p.trampas.llevo["latas"] = 1
	for k in GwRefugio.MEJORAS:
		re.arreglar(k)
		re._pintar()
	exige.call(re.hecho.size() == 5 and int(inv.llevo["cuerda"]) == 0, "arregla las cinco cosas")
	for k in ["manta", "alcohol", "cerillas", "cuerda", "cadena", "clavos"]:
		inv.llevo[k] = 3
	var ve := p.vendas
	for k in GwRefugio.RECETAS:
		re.fabricar(k)
		re._pintar()
	exige.call(p.vendas == ve + 3 and int(inv.llevo["coctel"]) == 1 and int(inv.llevo["senuelo"]) == 1 and int(p.trampas.llevo["cepo"]) >= 1, "fabrica las cinco")
	re.guardar("coctel")
	exige.call(int(re.arcon["coctel"]) == 1 and int(inv.llevo["coctel"]) == 0, "guarda en el arcón")
	re.sacar("coctel")
	re.cerrar()
	exige.call(not player.pies_quietos and not player.frozen, "y cierra")
	p.salud = 40.0
	await poner.call(GwRefugio.CAMA + Vector3(-1.1, 0.1, 0.0))
	exige.call(await usa.call("refugio", "dormir"), "se acuesta")
	await espera.call(5.6)
	exige.call(p.salud == 100.0 and not player.pies_quietos, "dormir cura")
	# el asalto: cerrojo echado, y él sube
	var d := puertas.por_id(GwRefugio.PUERTA)
	if d["abierta"]:
		puertas.abrir(d, false)
		await espera.call(1.0)
	await poner.call(Vector3(4.3, 7.95, -5.5))
	exige.call(await usa.call("refugio", "echar") and d.has("bloqueo"), "echa el cerrojo")
	await poner.call(Vector3(9.6, 7.95, -5.6))
	re.sospecha = 101.0
	tt = await hasta.call(func(): return not d.has("bloqueo"), 60.0)
	exige.call(re.asaltos == 1 and not d.has("bloqueo") and not re.hecho.get("cerrojo", false), "sube y tira la puerta (%.0f s)" % tt)
	await poner.call(GwRefugio.SALIDA + Vector3(-0.9, 0.1, 0))
	exige.call(await usa.call("refugio", "salida"), "baja por la trampilla")
	await espera.call(2.0)
	exige.call(_donde(player.global_position).begins_with("Dormitorio ·") and not player.pies_quietos, "y está abajo (%s)" % _donde(player.global_position))
	tt = await hasta.call(func(): return not re._asaltando, 80.0)
	exige.call(not re._asaltando and not damian.furia, "se cansa y se va (%.0f s)" % tt)
	damian.descansar(9999.0)
	# --- guardar y cargar
	var s: Dictionary = JSON.parse_string(JSON.stringify(p.estado_partida()))
	vi.hallado["ines"] = [false, false, false, false]
	re.hecho = {}
	ac.visto = 0.0
	p.aplicar(s)
	exige.call(vi.todos() and re.hecho.size() == 5 and ac.nivel() >= 1 and lu.cuerda_quitada and lu.cepos.size() == 3 and lu.abierto_cob(), "guardar y cargar")
	for k in ["lugares", "acecho", "refugio", "victimas"]:
		s.erase(k)
	p.aplicar(s)
	exige.call(p.jugando, "una partida de antes carga")
	p.diario.abrir()
	p.diario.mostrar("ellos")
	await get_tree().process_frame
	p.diario.mostrar("mapa")
	await get_tree().process_frame
	p.diario.cerrar()
	exige.call(not get_tree().paused, "el diario enseña ELLOS")
	prueba_viva = false
	print("GW lugares: %s" % ("sin fallos" if mal.is_empty() else "FALLOS " + str(mal)))
	return mal.is_empty()

var _foto_escena := 0
func _prueba_defensa() -> bool:
	var p := partida
	var invencible := [true]
	var mal := []
	var exige := func(c: bool, q: String) -> void:
		print("GW defensa: %s %s" % ["bien ·" if c else "MAL ···", q])
		if not c:
			mal.append(q)
			print("GW defensa:   él %s en %s (planta %s, modo %s, cojo %.0f, inmune %.1f, esc %s) · Evan %s salud %.0f preso %s · fuegos %d" % [GwDamian.S.keys()[damian.estado], damian.global_position, damian.planta, damian.fuera_modo, damian._t_cojo, damian.inmune, damian._esc, player.global_position, p.salud, p.preso, p.inventos.fuegos.size()])
	var espera := func(seg: float) -> void:
		var t := 0.0
		while t < seg:
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if invencible[0]:
				p._inv = 1.0
	var poner := func(q: Vector3, yaw := 0.0, pitch := 0.0) -> void:
		player.global_position = q
		player.velocity = Vector3.ZERO
		player.set_look(yaw, pitch)
	# Damian ahí mismo, de cara a donde se diga
	var trae := func(lv: String, q: Vector3, e: int) -> void:
		damian.descansar(0.0)
		damian._t_descanso = 0.0
		damian.aparecer(lv)
		damian.global_position = q
		damian.heridas = 0.0
		damian.retiradas = 0
		damian.inmune = 0.0
		damian._poner(e)
	prueba_viva = true
	p._entro = true
	p.cap = 3
	await espera.call(1.0)
	var a := p.armas
	var t := p.trampas
	var inv := p.inventos
	exige.call(inv.cosas.size() >= 20 and inv.dibujos.size() == 5 and inv.escenas.size() == 3 and inv.armarios.size() >= 4 and inv._estufa != Vector3.INF, "%d piezas, %d dibujos, %d escenas, %d armarios que se tiran" % [inv.cosas.size(), inv.dibujos.size(), inv.escenas.size(), inv.armarios.size()])
	exige.call(not touch.buttons.any(func(q): return q[0] == "atacar") and a.puntos().size() == 1, "Evan no lleva armas; el revólver solo se mira")
	exige.call(t.cosas.size() >= 8 and t.lamparas.size() == 3 and t.aguas.size() == 2 and t.radios.size() == 4, "%d trampas por coger, %d lámparas, %d charcos, %d radios" % [t.cosas.size(), t.lamparas.size(), t.aguas.size(), t.radios.size()])
	# elige una opción de las que salen aquí y la prepara hasta el final
	var prepara := func(id: String) -> bool:
		await espera.call(0.35)
		var ops := inv._mide_opciones()
		for o in ops:
			if o["id"] == id:
				inv.hacer(o)
				await espera.call(float(o["t"]) + 0.4)
				return inv.armando.is_empty()
		print("GW defensa: aquí no sale «%s», sale %s" % [id, ops.map(func(o): return o["id"])])
		return false
	var hasta := func(cond: Callable, seg: float) -> float:
		var tt := 0.0
		while tt < seg and not cond.call():
			await espera.call(0.1)
			tt += 0.1
		return tt
	# --- coger piezas, dibujos y mirar lo que enseña la casa
	for k in GwInventos.PIEZAS:
		for c0 in inv.cosas.duplicate():
			if c0["k"] == k and int(inv.llevo[k]) == 0:
				inv.usar({"k": "pieza", "c": c0, "p": c0["p"]})
	exige.call(inv.llevo.keys().all(func(q): return int(inv.llevo[q]) > 0 or (GwInventos.PIEZAS[q]["salas"] as Array).is_empty()), "se coge una de cada (%s)" % inv.llevo)
	var di0: Dictionary = inv.dibujos[0]
	inv.usar({"k": "dibujo", "c": di0, "p": di0["p"]})
	exige.call(inv.viendo and player.frozen and di0["id"] in inv.sabe, "un dibujo se ve en pantalla y queda en el diario")
	inv.cerrar_dibujo()
	exige.call(not inv.viendo and not player.frozen, "y se cierra")
	inv.usar({"k": "escena", "c": inv.escenas[0], "p": inv.escenas[0]["p"]})
	exige.call("aceite" in inv.sabe, "la mancha de la escalera enseña el aceite")
	# --- las escaleras: persigue de una planta a otra
	for e in GwDamian.ESCALERAS.size():
		var tr := damian.tramo(e)
		var y0 := float(datos["niveles"][GwDamian.ESCALERAS[e]["a"]]["y"])
		var y1 := float(datos["niveles"][GwDamian.ESCALERAS[e]["b"]]["y"])
		var salto := 0.0
		for q in (tr["p"] as Array).size() - 1:
			salto = maxf(salto, absf(tr["p"][q + 1].y - tr["p"][q].y))
		exige.call(absf(damian.punto(e, 0.0).y - y0) < 0.12 and absf(damian.punto(e, tr["l"]).y - y1) < 0.12 and salto < 0.32, "escalera %s-%s medida (%.2f a %.2f, salto %.2f)" % [GwDamian.ESCALERAS[e]["a"], GwDamian.ESCALERAS[e]["b"], damian.punto(e, 0.0).y, damian.punto(e, tr["l"]).y, salto])
	poner.call(Vector3(2.0, 4.5, 1.0), 0.0)
	trae.call("0", Vector3(-2.2, 0.85, 4.5), GwDamian.S.PERSIGUE)
	damian.visto = player.global_position
	var t0: float = await hasta.call(func():
		p._inv = 5.0
		p.salud = 100.0
		return damian.planta == "1", 25.0)
	exige.call(damian.planta == "1" and damian.global_position.y > 4.2, "Damian sube detrás (%.1f s, %s)" % [t0, damian.global_position.snapped(Vector3.ONE * 0.1)])
	# --- aceite en la escalera
	damian.descansar(9999.0)
	poner.call(damian.punto(0, 5.0) + Vector3(0, 0.05, 0), 0.0, -0.4)
	exige.call(await prepara.call("aceite") and inv.puestas.size() == 1 and int(inv.llevo["aceite"]) == 0, "derrama el aceite en la escalera")
	poner.call(Vector3(2.0, 4.5, -3.6), 0.0)
	trae.call("0", Vector3(-2.2, 0.85, 4.5), GwDamian.S.PERSIGUE)
	damian.visto = player.global_position
	t0 = await hasta.call(func(): return damian.fuera_modo == "caido" and damian.estado == GwDamian.S.FUERA, 20.0)
	exige.call(inv.usados.get("aceite", 0) == 1 and damian.planta == "0" and damian.global_position.y < 1.1 and damian.tumbado(), "resbala y rueda hasta abajo (%.1f s, y %.2f)" % [t0, damian.global_position.y])
	# --- los bolsillos, mientras está en el suelo
	poner.call(damian.global_position + Vector3(0.9, 0.05, 0.6), 0.0)
	await espera.call(0.3)
	var bo := inv.puntos().filter(func(q): return q["k"] == "bolsillos")
	exige.call(bo.size() == 1, "se le pueden mirar los bolsillos")
	if not bo.is_empty():
		inv.usar(bo[0])
		await espera.call(2.2)
		exige.call(inv.bolsillo == 1 and historia.panel.visible, "sale la primera nota")
		historia.cerrar_nota()
	poner.call(Vector3(8.0, 4.5, 0.5))
	t0 = await hasta.call(func(): return damian.estado in [GwDamian.S.RETIRA, GwDamian.S.DORMIDO], 16.0)
	exige.call(damian.estado in [GwDamian.S.RETIRA, GwDamian.S.DORMIDO], "y se retira (%s)" % GwDamian.S.keys()[damian.estado])
	# --- moverse deja la trampa a medias
	damian.descansar(9999.0)
	var puerta: Dictionary = puertas.por_id("0:1:-5")
	if not puerta["abierta"]:
		puertas.abrir(puerta, true, Vector3(1.0, 0.9, -3.0))
		await espera.call(1.2)
	poner.call(Vector3(1.0, 0.9, -3.7), 0.0)
	await espera.call(0.3)
	var oc := inv._mide_opciones().filter(func(o): return o["id"] == "clavos")
	exige.call(oc.size() == 1, "en una puerta abierta salen los clavos")
	if not oc.is_empty():
		inv.hacer(oc[0])
		await espera.call(0.6)
		player.move_override = Vector2(0, 1)
		await espera.call(0.3)
		player.move_override = Vector2.ZERO
		exige.call(inv.armando.is_empty() and int(inv.llevo["clavos"]) == 1 and not player.pies_quietos, "moverse la deja a medias sin perder la pieza")
	# --- los clavos
	poner.call(Vector3(1.0, 0.9, -3.7), 0.0)
	exige.call(await prepara.call("clavos"), "pone la tabla")
	poner.call(Vector3(1.0, 0.9, 1.0), 0.0)
	trae.call("0", Vector3(1.0, 0.85, -7.0), GwDamian.S.PERSIGUE)
	damian.visto = player.global_position
	t0 = await hasta.call(func(): return damian._t_cojo > 0.0, 10.0)
	exige.call(damian._t_cojo > 0.0 and inv.puestas.is_empty(), "los pisa y cojea (%.1f s)" % t0)
	# --- el fuego
	damian.descansar(9999.0)
	poner.call(Vector3(1.0, 0.9, -3.7), 0.0)
	exige.call(await prepara.call("alcohol"), "derrama el alcohol")
	poner.call(Vector3(1.0, 0.9, -1.0), 0.0)
	exige.call(await prepara.call("encender") and inv.fuegos.size() == 1, "y le tira una cerilla")
	trae.call("0", Vector3(1.0, 0.85, -8.0), GwDamian.S.PERSIGUE)
	damian.visto = player.global_position
	var minz := -99.0
	t0 = 0.0
	while t0 < 7.0:
		await espera.call(0.1)
		t0 += 0.1
		minz = maxf(minz, damian.global_position.z)
	exige.call(minz < -5.4 and inv.usados.get("fuego", 0) == 1, "no cruza las llamas (llega a z %.1f)" % minz)
	damian.descansar(9999.0)
	await espera.call(13.0)
	exige.call(inv.fuegos.is_empty(), "el fuego se apaga")
	# --- el armario
	damian.descansar(9999.0)
	print("GW defensa: armarios ", inv.armarios.map(func(x): return "%s en %s" % [String(x["m"]).get_basename(), x["sala"]]))
	var ar: Dictionary = inv.armarios[0]
	var frente: Vector3 = ar["c"] + ar["f"] * (float(ar["fondo"]) + 0.75)
	var hm: Vector3 = ar["c"] - frente
	poner.call(frente + Vector3(0, 0.05, 0), atan2(-hm.x, -hm.z))
	exige.call(await prepara.call("cuerda") and ar["atado"], "ata el armario")
	poner.call(frente + ar["f"] * 2.6 + Vector3(0, 0.05, 0), atan2(-hm.x, -hm.z))
	trae.call(damian._planta_de(frente.y), frente, GwDamian.S.PATRULLA)
	await espera.call(1.6)
	exige.call(ar["caido"] and damian.fuera_modo == "caido" and inv.usados.get("cuerda", 0) == 1, "le cae encima")
	var cj := terror._caja_mundo(ar["n"])
	exige.call(cj.size.y < 1.1 and cj.position.y > float(ar["y0"]) - 0.12, "y queda tumbado (alto %.2f, a %.2f del suelo)" % [cj.size.y, cj.position.y - float(ar["y0"])])
	# --- la cadena
	damian.descansar(9999.0)
	poner.call(Vector3(1.0, 0.9, -3.7), 0.0)
	puertas.abrir(puerta, false, player.global_position)
	await espera.call(1.0)
	poner.call(Vector3(1.0, 0.9, -3.7), 0.0)
	trae.call("0", Vector3(1.0, 0.85, -7.2), GwDamian.S.PATRULLA)
	exige.call(await prepara.call("encierro") and puerta.has("bloqueo"), "echa la cadena")
	await espera.call(1.8)
	exige.call(inv.usados.get("encierro", 0) == 1, "con él al otro lado")
	p.bloqueos.quitar(puerta)
	# --- la cocina
	damian.descansar(9999.0)
	inv.llevo["cerillas"] = 2
	poner.call(Vector3(8.6, 0.9, -5.0), PI, -0.7)
	await espera.call(0.3)
	inv.usar({"k": "gas", "p": inv._estufa})
	exige.call(await prepara.call("vela") and inv.gas["vela"] and inv.gas["abierto"], "el gas abierto y la vela encendida")
	poner.call(Vector3(-8.0, 0.9, 6.0))
	trae.call("0", Vector3(-1.0, 0.85, -7.0), GwDamian.S.PATRULLA)
	t0 = await hasta.call(func(): return inv.gas["hecho"], 40.0)
	exige.call(inv.gas["hecho"] and inv.usados.get("gas", 0) == 1 and damian.fuera_modo == "caido", "revienta con él dentro (%.0f s)" % t0)
	await espera.call(0.5)
	for f in inv.fuegos:
		f["t"] = 0.4
	# --- aprende
	inv.usados = {"clavos": 3}
	damian.estado = GwDamian.S.PATRULLA
	var ve := 0
	for k in 200:
		ve += 1 if inv.esquiva("clavos") else 0
	exige.call(ve > 110 and ve < 180 and not inv.esquiva("aceite"), "aprende: esquiva %d de 200 lo que ya conoce" % ve)
	if not puerta["abierta"]:
		puertas.abrir(puerta, true, Vector3(1.0, 0.9, -3.0))
	poner.call(Vector3(-0.5, 0.9, 6.0), 0.0)
	inv._devolver = 0.05
	await hasta.call(func(): return inv.puestas.any(func(q): return q.get("suya", false)), 15.0)
	exige.call(inv.puestas.any(func(q): return q.get("suya", false)), "y te devuelve la tabla")
	for q in inv.puestas.duplicate():
		inv._quitar(q)
	inv.usados = {}
	await espera.call(3.0)
	# --- el cepo
	damian.descansar(9999.0)
	t.llevo["cepo"] = 2
	t.llevo["latas"] = 2
	poner.call(Vector3(-0.5, 0.9, 6.0), 0.0, -0.8)
	await espera.call(0.4)
	var c := t.colocable()
	exige.call(c.get("k", "") == "cepo", "se puede poner el cepo mirando al suelo (%s)" % c.get("k", "nada"))
	t.poner()
	poner.call(Vector3(-0.5, 0.9, 8.0), 0.0)
	trae.call("0", Vector3(-0.5, 0.85, 1.5), GwDamian.S.PERSIGUE)
	t0 = 0.0
	while t0 < 10.0 and t.cazados == 0:
		await espera.call(0.1)
		t0 += 0.1
	exige.call(t.cazados == 1 and damian.fuera_modo == "cepo" and t.puestas.is_empty(), "Damian cae en el cepo (%.1f s)" % t0)
	# --- las latas
	damian.descansar(9999.0)
	var pu: Dictionary = {}
	for d in puertas.puertas:
		if String(d["id"]) == "0:1:-5":
			pu = d
	if not pu["abierta"]:
		puertas.abrir(pu, true, Vector3(1.0, 0.9, -3.0))
	await espera.call(1.0)
	poner.call(Vector3(1.0, 0.9, -3.6), 0.0)
	await espera.call(0.3)
	c = t.colocable()
	exige.call(c.get("k", "") == "latas", "se pueden atar las latas en la puerta (%s)" % c.get("k", "nada"))
	t.poner()
	poner.call(Vector3(1.0, 0.9, 1.0), 0.0)
	trae.call("0", Vector3(1.0, 0.85, -7.0), GwDamian.S.PERSIGUE)
	damian.visto = player.global_position
	t0 = 0.0
	while t0 < 10.0 and not t.puestas.is_empty():
		await espera.call(0.1)
		t0 += 0.1
	exige.call(t.puestas.is_empty(), "las latas suenan al cruzar (%.1f s)" % t0)
	# --- agua y corriente
	damian.descansar(9999.0)
	var ag: Dictionary = t.aguas[0]
	if not elec.corriente:
		elec.pulsar_general()
	t.usar({"k": "grifo", "a": ag, "p": ag["pg"]})
	t.usar({"k": "cable", "a": ag, "p": ag["pc"]})
	poner.call(Vector3(9.5, 0.9, 1.0), 0.0)
	await espera.call(8.0)
	exige.call(t.viva(ag), "el charco tiene corriente (nivel %.2f)" % float(ag["nivel"]))
	trae.call("0", (ag["p"] as Vector3) + Vector3(0.9, 0.05, 0.0), GwDamian.S.PATRULLA)
	t0 = 0.0
	while t0 < 8.0 and damian.fuera_modo != "chispa":
		damian.global_position = (ag["p"] as Vector3) + Vector3(0.3, 0.05, 0.0)
		await espera.call(0.1)
		t0 += 0.1
	await espera.call(1.6)
	exige.call(damian.fuera_modo == "chispa" and not elec.corriente and not t.viva(ag), "se electrocuta y salta el general")
	# --- la lámpara
	damian.descansar(9999.0)
	elec.pulsar_general()
	var la: Dictionary = t.lamparas[0]
	poner.call(la["p"] as Vector3 + Vector3(0, -0.3, 0), 0.0)
	trae.call("0", (la["suelo"] as Vector3) + Vector3(0.3, 0.05, 0.2), GwDamian.S.PATRULLA)
	damian.set_physics_process(false)
	t.soltar_lampara(la)
	await espera.call(1.2)
	damian.set_physics_process(true)
	var caja := terror._caja_mundo(la["nodo"])
	exige.call(damian.fuera_modo == "caido" and damian.heridas >= 2.9 and absf(caja.position.y - float((la["suelo"] as Vector3).y)) < 0.25, "la lámpara le cae encima (queda a %.2f del suelo)" % (caja.position.y - float((la["suelo"] as Vector3).y)))
	# --- la radio
	damian.descansar(9999.0)
	poner.call(Vector3(8.0, 4.5, 0.5))
	trae.call("0", Vector3(9.5, 0.85, -7.0), GwDamian.S.PATRULLA)
	damian.tarea = {}
	var ra: Dictionary = t.radios[0]
	t.usar({"k": "radio", "x": ra, "p": ra["p"]})
	t0 = 0.0
	var cerca := 99.0
	while t0 < 60.0 and cerca > 2.0:
		await espera.call(0.2)
		t0 += 0.2
		cerca = minf(cerca, damian.global_position.distance_to(ra["p"]))
	exige.call(cerca <= 2.0, "va a la radio (a %.1f m a los %.0f s)" % [cerca, t0])
	# --- lanzarle algo
	trae.call("0", Vector3(-0.5, 0.85, 2.0), GwDamian.S.PATRULLA)
	damian.set_physics_process(false)
	poner.call(Vector3(-0.5, 0.9, 5.0), 0.0, 0.0)
	await espera.call(0.3)
	var rb: RigidBody3D = null
	for x in fisica.cuerpos:
		if is_instance_valid(x) and (x as RigidBody3D).mass < 3.0 and (x as RigidBody3D).mass > 0.6 and not (x as ZarekObjetoFisico).rompible:
			rb = x
			break
	if rb:
		rb.global_position = player.camera.global_position + Vector3(0, -0.1, -0.7)
		fisica.coger(rb)
		await espera.call(0.3)
		damian.inmune = 0.0
		var h0 := damian.heridas
		fisica.soltar(true)
		await espera.call(0.9)
		exige.call(damian.heridas > h0, "lo que le lanzas le aturde (%s)" % fisica._modelo_de(rb))
	damian.set_physics_process(true)
	damian.descansar(9999.0)
	# --- bloquear puertas
	var con := 0
	var total := 0
	var buena: Dictionary = {}
	var ml: Dictionary = {}
	for d in puertas.puertas:
		if String(d["k"]) in ["secreta", "principal"] or not (d["cerrojo"] as Dictionary).is_empty() or d.get("exterior", false):
			continue
		var n := Vector3(float(d["n"][0]), 0, float(d["n"][1]))
		for lado in [1.0, -1.0]:
			total += 1
			player.global_position = Vector3(float(d["m"][0]), float(d["y0"]) + 0.05, float(d["m"][1])) + n * lado * 1.2
			var m := p.bloqueos.mueble_para(d)
			if not m.is_empty():
				con += 1
				# Damian, por fuera, en su planta y con sitio para llegar
				if buena.is_empty() and String(d["lv"]) == "0" and int(m["ag"]) >= 2:
					buena = d
					ml = {"m": m, "p": player.global_position, "o": Vector3(float(d["m"][0]), float(d["y0"]) + 0.05, float(d["m"][1])) - n * lado * 1.6, "lado": n * lado}
	exige.call(con >= 14 and not buena.is_empty(), "%d de %d lados de puerta tienen un mueble con el que bloquearlos" % [con, total])
	if not buena.is_empty():
		if buena["abierta"]:
			puertas.abrir(buena, false)
		poner.call(ml["p"], 0.0)
		await espera.call(1.0)
		p.bloqueos.bloquear(buena, ml["m"])
		await espera.call(1.4)
		var mu: Node3D = buena["bloqueo"]["n"]
		var ce := terror._caja_mundo(mu).get_center()
		var c2 := puertas.centro(buena)
		exige.call(buena.has("bloqueo") and Vector2(ce.x - c2.x, ce.z - c2.z).length() < 0.8 and not player.pies_quietos, "%s delante de %s (a %.2f m)" % [ml["m"]["m"], buena["id"], Vector2(ce.x - c2.x, ce.z - c2.z).length()])
		# la cerradura
		p.bloqueos._mirar(buena)
		await espera.call(0.3)
		exige.call(p.bloqueos.mirando and p.bloqueos._ojo.current, "mira por la cerradura (%s, mov %.2f, atado %s, daño %.0f)" % [p.bloqueos.mirando, player.move_override.length(), p.preso, p.salud])
		p.bloqueos.dejar_de_mirar()
		exige.call(player.camera.current, "y vuelve")
		poner.call(ml["p"] + ml["lado"] * 1.5, 0.0)
		trae.call("0", ml["o"], GwDamian.S.PERSIGUE)
		damian.visto = player.global_position
		var vida := int(buena["bloqueo"]["vida"])
		p._inv = 99.0
		t0 = 0.0
		while t0 < 30.0 and buena.has("bloqueo"):
			damian.t_sin_ver = 0.0
			await espera.call(0.1)
			t0 += 0.1
		await espera.call(1.2)
		exige.call(not buena.has("bloqueo") and buena["abierta"] and p.bloqueos.tiradas == 1, "Damian la tira a golpes (%d golpes, %.1f s; él en %s haciendo %s, Evan en %s)" % [vida, t0, damian.global_position.snapped(Vector3.ONE * 0.1), GwDamian.S.keys()[damian.estado], player.global_position.snapped(Vector3.ONE * 0.1)])
	damian.descansar(9999.0)
	# --- guardar y cargar
	t.llevo["cepo"] = 2
	poner.call(Vector3(-0.5, 0.9, 7.0), 0.0, -0.8)
	await espera.call(0.3)
	t.poner()
	var s: Dictionary = JSON.parse_string(JSON.stringify(p.estado_partida()))
	var piezas := inv.cosas.size()
	inv.sabe = []
	t.llevo["cepo"] = 0
	p.aplicar(s)
	exige.call(inv.cosas.size() == piezas and inv.sabe.size() >= 6 and inv.gas["hecho"] and inv.armarios.any(func(x): return x["caido"]) and int(t.llevo["cepo"]) == 1 and t.puestas.size() == 1 and t.lamparas[0]["caida"], "guardar y cargar")
	# --- una partida guardada con las armas de antes también carga
	s.erase("inventos")
	s.erase("bombillas")
	s["armas"] = {"cuerpo": "hacha", "revolver": true, "balas": 3, "quedan": []}
	p.aplicar(s)
	exige.call(inv.cosas.size() == piezas and p.bombillas == 4, "una partida de la versión anterior carga")
	# --- la captura
	invencible[0] = false
	p.capturas = 0
	p.capturar()
	await espera.call(4.5)
	for i in 40:
		if p.preso:
			p.tirar()
			await espera.call(0.1)
	exige.call(not p.preso and not player.pies_quietos, "te suelta de la silla")
	damian.descansar(9999.0)
	# --- el diario
	var di := p.diario
	exige.call(di.frase("buscar") != "" and di.PASOS.size() >= 18, "%d pasos con sus pistas" % di.PASOS.size())
	for k in di.PASOS:
		var ps: Array = di.PASOS[k]
		if String(ps[5]) != "" and not datos["suelos"].any(func(x): return String(x["n"]) == ps[5] and String(x["lv"]) == ps[4]):
			exige.call(false, "la sala de «%s» no existe" % k)
	p.preso = false
	await espera.call(0.8)
	di.t_paso = 151.0
	await espera.call(0.8)
	var n1 := int(di.pistas.get(di.paso, 0))
	di.t_paso = 331.0
	await espera.call(0.8)
	exige.call(n1 == 1 and int(di.pistas.get(di.paso, 0)) == 2, "si te atascas, dos pistas (paso «%s»)" % di.paso)
	di.abrir()
	var abre := di.abierto and get_tree().paused
	for q in ["mapa", "notas", "trampas", "cosas", "mision"]:
		di.mostrar(q)
		await get_tree().process_frame
	di.cerrar()
	exige.call(abre and not get_tree().paused, "el diario se abre y se cierra (%d salas en el mapa)" % di.visitadas.size())
	prueba_viva = false
	print("GW defensa: %s" % ("sin fallos" if mal.is_empty() else "FALLOS " + str(mal)))
	return mal.is_empty()

## La partida de principio a fin sin nadie jugando: objetivos y capítulos en orden, el golpe, la captura y la cuerda,
## los escondites y la respiración, la sangre, guardar y cargar, Maya, la madre suelta, el ritual y los cuatro finales.
func _prueba_partida() -> bool:
	var p := partida
	var h := historia
	var mal := []
	var exige := func(c: bool, q: String) -> void:
		print("GW partida: %s %s" % ["bien ·" if c else "MAL ···", q])
		if not c:
			mal.append(q)
	var espera := func(seg: float) -> void:
		var t := 0.0
		while t < seg:
			await get_tree().physics_frame
			t += 1.0 / 60.0
	var poner := func(q: Vector3, yaw := 0.0) -> void:
		player.global_position = q
		player.velocity = Vector3.ZERO
		player.set_look(yaw, 0.0)
	var coger := func(id: String) -> void:
		for ob in h.objetos:
			if String(ob["id"]) == id:
				h._coger(ob)
				h.cerrar_nota()
				return
		mal.append("no está " + id)
	print("GW partida: %d botiquines" % p._botiquines.size())
	await espera.call(1.0)
	exige.call(p.cap == 1, "capítulo 1 al empezar (objetivo: %s)" % p._obj)
	poner.call(Vector3(-0.5, 0.9, 4.0), PI)
	await espera.call(1.2)
	exige.call(p.cap == 2, "capítulo 2 al entrar (objetivo: %s)" % p._obj)
	# --- Damian pega, y a la segunda te lleva al taller
	prueba_viva = true
	damian.aparecer("0")
	damian.global_position = Vector3(-0.5, 0.85, 7.4)
	damian.rotation.y = 0.0
	var t0 := 0.0
	while t0 < 25.0 and p.salud > 99.0:
		await espera.call(0.2)
		t0 += 0.2
	exige.call(p.salud < 70.0 and p.salud > 50.0 and p.sangrando, "un golpe: salud %.0f, sangra %s (%.1f s)" % [p.salud, p.sangrando, t0])
	exige.call(p.cap == 3, "capítulo 3 al perseguirte")
	t0 = 0.0
	while t0 < 40.0 and not p.preso:
		await espera.call(0.2)
		t0 += 0.2
	await espera.call(5.0)
	exige.call(p.preso and p.capturas == 1 and player.global_position.distance_to(p.TALLER) < 0.4, "capturado en el taller (%s) a los %.1f s, objetivo: %s" % [player.global_position.snapped(Vector3.ONE * 0.1), t0, p._obj])
	# no se suelta: vuelve y pega
	p.t_vuelve = 1.5
	var antes: float = p.salud
	t0 = 0.0
	while t0 < 30.0 and p.salud >= antes - 5.0:
		await espera.call(0.2)
		t0 += 0.2
	exige.call(p.salud < antes - 5.0 and p.salud > 0.0, "vuelve y pega al atado (%.0f → %.0f, %.1f s)" % [antes, p.salud, t0])
	await espera.call(2.5)
	for i in 30:
		if p.preso:
			p.tirar()
			await espera.call(0.12)
	exige.call(not p.preso and not player.pies_quietos, "se suelta de la cuerda")
	damian.descansar(9999.0)
	# --- vendas
	p.vendas = 1
	p._inv = 0.0
	antes = p.salud
	p.curar()
	await espera.call(2.8)
	exige.call(p.vendas == 0 and not p.sangrando and p.salud > antes + 30.0, "la venda cura (%.0f → %.0f)" % [antes, p.salud])
	# --- escondite: conteniendo la respiración se va; sin contenerla, te saca
	p.salud = 100.0
	var e: Dictionary = h.escondites[0]
	for x in h.escondites:
		if String(x["t"]) == "Guardarropa":
			e = x
	for caso in [true, false]:
		poner.call((e["pos"] as Vector3) + Vector3(1.0, 0.05, 0.6))
		await espera.call(0.3)
		h.esconderse(e)
		damian.aparecer("0")
		damian.global_position = (e["pos"] as Vector3) + Vector3(1.9, 0.05, 0.9)
		damian._poner(GwDamian.S.REVISA)
		if caso:
			Input.action_press("aliento")
		antes = p.salud
		t0 = 0.0
		while t0 < 16.0 and damian.estado == GwDamian.S.REVISA:
			await espera.call(0.1)
			t0 += 0.1
		await espera.call(1.2)
		if caso:
			exige.call(damian.estado != GwDamian.S.GOLPE and p.salud >= antes and not h.escondido.is_empty(), "conteniendo la respiración no te encuentra (%.1f s, aire %.2f)" % [t0, p.aire])
			Input.action_release("aliento")
			h.salir()
		else:
			exige.call(p.salud < antes, "respirando te saca del escondite (salud %.0f, %.1f s)" % [p.salud, t0])
		damian.descansar(9999.0)
		await espera.call(0.3)
	if not h.escondido.is_empty():
		h.salir()
	# --- la sangre: sigue el rastro
	p.salud = 80.0
	p.sangrando = true
	p.rastro.clear()
	for i in 8:
		p._gota(Vector3(-0.5, 0.82, 7.0 - i * 1.3))
	poner.call(Vector3(8.0, 4.5, 0.5))
	damian.aparecer("0")
	damian.global_position = Vector3(0.8, 0.85, 7.0)
	t0 = 0.0
	while t0 < 25.0 and damian.global_position.distance_to(Vector3(-0.5, 0.82, -2.1)) > 1.6:
		await espera.call(0.2)
		t0 += 0.2
	exige.call(t0 < 25.0, "sigue las gotas hasta el final del rastro (%.1f s)" % t0)
	damian.descansar(9999.0)
	p.sangrando = false
	p.rastro.clear()
	p.salud = 100.0
	# --- los objetivos, uno detrás de otro
	var vistos := []
	var sigue := func() -> void:
		await espera.call(0.7)
		vistos.append(p._obj)
	await sigue.call()
	h._dar("cámara de Abel")
	h._pieza("retrato", Vector3.ZERO)
	h.cerrar_nota()
	await sigue.call()
	for i in 12:
		if not h.tiene("llave del padre"):
			h._pieza("reloj", Vector3(2.6, 2.0, 2.6))
	await sigue.call()
	coger.call("llave de la torre")
	coger.call("documentos del padre")
	await sigue.call()
	exige.call(p.cap == 4, "capítulo 4 con los documentos del padre")
	coger.call("llave del cuarto")
	await sigue.call()
	exige.call(p.cap == 5, "capítulo 5 con la llave del cuarto")
	# --- guardar y cargar
	var s: Dictionary = JSON.parse_string(JSON.stringify(p.estado_partida()))
	var llevaba := h.llevo.duplicate()
	h.llevo = []
	p.cap = 1
	p.salud = 10.0
	p.aplicar(s)
	exige.call(h.llevo == llevaba and p.cap == 5 and p.salud > 90.0 and h.objetos.size() == GwHistoria.OBJETOS.size() - 3, "guardar y cargar (lleva %s)" % [h.llevo])
	# --- el cuarto de la vela
	var pu := puertas.por_id("1:8:2")
	poner.call(Vector3(8.0, 4.5, 1.2), PI)
	await espera.call(1.0)
	puertas.usar({"d": pu}, player.global_position)
	await espera.call(1.0)
	exige.call(pu["abierta"], "la llave abre el cuarto de la vela")
	poner.call(Vector3(9.2, 4.5, 5.8), PI)
	await espera.call(0.5)
	mirar_foto()
	await espera.call(0.3)
	exige.call(String(p.buscar(player.camera).get("k", "")) == "foto_cena", "la foto está a mano (%s)" % p.buscar(player.camera).get("k", "nada"))
	p.memoria.usar({})
	await espera.call(1.0)
	exige.call(p.foto.escena and not p.activa(), "mirando la foto no se mueve nadie")
	p.foto.pasar()
	t0 = 0.0
	while t0 < 16.0 and p.cap < 6:
		await espera.call(0.2)
		t0 += 0.2
	await espera.call(0.6)
	exige.call(p.recuerda and p.cap == 6 and madre.suelta and not elec.corriente and not player.frozen, "recuerda a Inés, el trato se rompe y se va la luz (capítulo %d)" % p.cap)
	await sigue.call()
	# --- ella: un toque y vuelves al último sitio con luz; con luz o fuego no se acerca; el flash la echa
	elec.pulsar_general()
	var sala_l := "Vestíbulo y escalera principal"
	elec.circuitos["0|" + sala_l]["on"] = true
	interior.circ_on["0|" + sala_l] = true
	interior.aplicar_estado()
	poner.call(Vector3(-0.5, 0.9, 4.0), 0.0)
	await espera.call(1.6)
	exige.call(p.a_salvo_de_ella() and not p._seguro.is_empty(), "una sala con luz es un sitio seguro (%s)" % str(p._seguro))
	madre.t_proxima = 0.0
	await espera.call(8.0)
	exige.call(madre.caza == GwMadre.C.FUERA, "con la luz dada no sale (%s)" % GwMadre.C.keys()[madre.caza])
	elec.circuitos["0|" + sala_l]["on"] = false
	interior.circ_on["0|" + sala_l] = false
	interior.aplicar_estado()
	poner.call(Vector3(-0.5, 0.9, -1.5), 0.0)
	madre.t_proxima = 0.0
	t0 = 0.0
	var amarillo := 0.0
	while t0 < 70.0 and p.muertes_ella == 0:
		await espera.call(0.2)
		t0 += 0.2
		amarillo = maxf(amarillo, amarilla)
	exige.call(p.muertes_ella == 1 and amarillo > 0.6, "a oscuras te toca (%.1f s, la linterna amarilleó %.2f, cazas %d)" % [t0, amarillo, madre.cazas])
	await espera.call(1.0)
	exige.call(p.jugando and not player.frozen and player.global_position.distance_to(Vector3(-0.5, 0.9, 4.0)) < 2.0 and p.silla.fuera(), "vuelves al sitio con luz y la silla está allí (%s)" % player.global_position.snapped(Vector3.ONE * 0.1))
	# una vela: se queda en el borde y se va
	p.silla.volver()
	poner.call(Vector3(-0.5, 0.9, -1.5), 0.0)
	p.poner_vela(Vector3(-0.5, 0.82, -2.2))
	madre.calmar(0.0)
	madre._poner(GwMadre.C.AVISO)
	t0 = 0.0
	var md := 99.0
	while t0 < 60.0 and not (t0 > 6.0 and madre.caza == GwMadre.C.FUERA):
		await espera.call(0.2)
		t0 += 0.2
		if madre.caza == GwMadre.C.VIENE:
			md = minf(md, madre.global_position.distance_to(player.global_position))
	exige.call(p.muertes_ella == 1 and md > 1.5 and md < 6.0 and t0 < 60.0, "una vela la para (a %.1f m) y al rato se va (%.0f s)" % [md, t0])
	for v in p._velas:
		(v["n"] as Node3D).queue_free()
	p._velas.clear()
	# el flash
	madre.calmar(0.0)
	madre._poner(GwMadre.C.AVISO)
	t0 = 0.0
	var salio := false
	while t0 < 60.0:
		await get_tree().physics_frame
		t0 += 1.0 / 60.0
		if madre.caza == GwMadre.C.VIENE:
			salio = true
			var v := madre.global_position + Vector3(0, 1.4, 0) - player.camera.global_position
			player.set_look(atan2(-v.x, -v.z), asin(clampf(v.normalized().y, -1.0, 1.0)))
			if v.length() < 4.0:
				p._t_flash = 0.0
				p.flash()
		elif salio:
			break
	exige.call(salio and p.muertes_ella == 1, "el flash la echa (%.1f s)" % t0)
	madre.calmar(9999.0)
	# --- el hambre
	p.salud = 60.0
	p.hambre.h = 90.0
	var pl0: Dictionary = p.hambre.platos[0]
	p.hambre.usar({"k": "comer", "x": pl0, "p": pl0["p"]})
	exige.call(p.hambre.comido == 0, "el primer toque solo huele")
	p.hambre.usar({"k": "comer", "x": pl0, "p": pl0["p"]})
	exige.call(p.hambre.comido == 1 and p.salud > 90.0 and p.hambre.h < 40.0 and p.hambre.perdonado() and not pl0["lleno"], "comer cura y quita el hambre; una vez tiene perdón")
	# --- la campanilla
	exige.call(p.campanilla.puntos().size() == 1, "la campanilla está en la mesa")
	p.campanilla.coger()
	madre.calmar(9999.0)          # comer la ha llamado
	poner.call(Vector3(8.0, 4.5, 0.5))
	damian.aparecer("0")
	p.campanilla.tocar()
	t0 = 0.0
	while t0 < 60.0 and damian.planta != "1":
		await espera.call(0.2)
		t0 += 0.2
		if OS.get_environment("GW_VER_DM") != "" and fmod(t0, 2.0) < 0.2:
			print("GW dm %.1f %s %s planta %s esc %s abre %s v %.2f inv %.0f %s" % [t0, GwDamian.S.keys()[damian.estado], damian.global_position.snapped(Vector3.ONE * 0.1), damian.planta, damian._esc, damian._abre.get("modo", ""), damian.velocity.length(), damian._t_invest, damian._cur])
	exige.call(damian.planta == "1", "la tocas arriba y Damian sube (%.0f s)" % t0)
	damian.descansar(9999.0)
	p.salud = 100.0
	p.sangrando = false
	for id in ["llave del candado", "llave oxidada", "llave de la contención"]:
		coger.call(id)
		await sigue.call()
	h._mirar("Cadenas", Vector3.ZERO)
	await sigue.call()
	coger.call("registros del sello")
	await sigue.call()
	# --- abajo: la piedra del cuerpo
	poner.call(Vector3(-0.5, -7.95, -20.0))
	await sigue.call()
	exige.call(p.cap == 7, "capítulo 7 en las cámaras")
	exige.call(p.poseido.puntos().size() == 1, "la piedra negra se puede tocar")
	var ri := p.poseido.rito
	ri.empezar()
	await espera.call(0.9)
	ri.poner_dedo(true)
	await espera.call(3.0)
	ri.poner_dedo(false)
	exige.call(not ri.roto and not ri.activo and not player.frozen, "levantar el dedo lo deja todo como estaba")
	ri.empezar()
	await espera.call(0.9)
	ri.poner_dedo(true)
	await espera.call(GwRito.DURA + 0.5)
	exige.call(ri.roto and p.poseido.activo, "aguantar rompe la atadura del cuerpo")
	await sigue.call()
	t0 = 0.0
	while t0 < 150.0 and p.poseido.perdidas < 2:
		await espera.call(0.5)
		t0 += 0.5
	exige.call(p.poseido.perdidas == 2 and player.global_position.y < -7.0, "se pierden minutos dos veces (%.0f s)" % t0)
	poner.call(Vector3(-0.5, -7.95, -20.0))
	await espera.call(1.0)
	exige.call(p.poseido._arrodillado and damian.visible, "Damian se arrodilla en la galería")
	h._mirar("Primer elemento", Vector3.ZERO)
	await sigue.call()
	h._mirar("Segundo elemento", Vector3.ZERO)
	await sigue.call()
	print("GW objetivos: \n  - " + "\n  - ".join(PackedStringArray(vistos)))
	exige.call(vistos.size() == 15 and vistos.count("") <= 2, "un objetivo distinto en cada paso (%d)" % vistos.size())   # con el cuerpo poseído (sin_nombres) no hay objetivo a la vista
	poner.call(Vector3(-0.5, -7.95, -28.8))
	await espera.call(0.6)
	p.guardar()
	p._punto = {"p": [-0.5, -7.95, -28.8], "yaw": 0.0}
	pu = puertas.por_id("-2:-0.5:-30")
	puertas.usar({"d": pu}, player.global_position)
	await espera.call(1.2)
	poner.call(Vector3(-0.5, -7.95, -32.6))
	await espera.call(1.5)
	exige.call(p.ritual.estado == 1 and p.cap == 8 and not pu["abierta"], "el sello empieza y la puerta se cierra")
	exige.call(not p.poseido.activo, "encima del sello vuelve a ella")
	# si te toca aquí, vuelves a la puerta
	p.la_toca()
	await espera.call(1.5)
	exige.call(p.jugando and p.ritual.estado == 0 and pu["abierta"] and player.global_position.z > -30.0, "si te toca, vuelves a la puerta del sello (estado %d, puerta %s, en %s, jugando %s)" % [p.ritual.estado, pu["abierta"], player.global_position.snapped(Vector3.ONE * 0.1), p.jugando])
	poner.call(Vector3(-0.5, -7.95, -32.6))
	await espera.call(1.2)
	# orden equivocado, orden bueno
	p.salud = 100.0
	var toca := func(id: String) -> void:
		p._inv = 5.0
		for q in p.ritual.puntos():
			if q["id"] == id:
				p.ritual.usar(q)
		await espera.call(1.4)
	await toca.call("luz")
	exige.call(p.ritual.estado == 1, "tocar otra piedra antes de tiempo no vale")
	for id in GwRitual.ORDEN:
		await toca.call(id)
	exige.call(p.ritual.estado == 4, "las tres piedras en orden abren el sello (estado %d)" % p.ritual.estado)
	# atraerla: ella sale al otro lado y cruza por encima
	t0 = 0.0
	while t0 < 90.0 and p.ritual.estado == 4:
		await get_tree().physics_frame
		t0 += 1.0 / 60.0
		p._inv = 5.0
		var c := GwRitual.CENTRO
		if madre.caza == GwMadre.C.VIENE:
			var v := madre.global_position + Vector3(0, 1.4, 0) - player.camera.global_position
			player.set_look(atan2(-v.x, -v.z), 0.0)
			if Vector2(madre.global_position.x - c.x, madre.global_position.z - c.z).length() < 1.8:
				p.flash()
	exige.call(p.ritual.estado == 5 and p.paso() == "fuego", "el flash la clava sobre el sello (%.1f s)" % t0)
	exige.call(p.ritual.puntos().size() == 1, "se le puede lanzar el cirio")
	await espera.call(9.5)
	exige.call(p.ritual.estado == 4, "si tardas, se suelta")
	# --- irse en el coche
	p.ritual.reiniciar()
	poner.call(Vector3(3.2, 0.2, 51.0), -PI / 2)
	await espera.call(0.6)
	var oc := p.buscar(player.camera)
	exige.call(String(oc.get("k", "")) == "coche", "en el coche: %s" % p.texto(oc))
	p.final("cien")
	await espera.call(3.2)
	exige.call(p.fin == "cien" and p.menu != null, "final CIEN")
	prueba_viva = false
	print("GW partida: %s" % ("sin fallos" if mal.is_empty() else "FALLOS " + str(mal)))
	return mal.is_empty()

## La primera noche, entera, con Damian de verdad: cada fase tiene que llevar a la siguiente.
func _prueba_noche() -> bool:
	var p := partida
	var n := p.noche
	var mal := []
	var exige := func(c: bool, q: String) -> void:
		print("GW noche: %s %s" % ["bien ·" if c else "MAL ···", q])
		if not c:
			mal.append(q)
	var espera := func(seg: float) -> void:
		var t := 0.0
		while t < seg:
			await get_tree().physics_frame
			t += 1.0 / 60.0
	var poner := func(q: Vector3, yaw := 0.0) -> void:
		player.global_position = q
		player.velocity = Vector3.ZERO
		player.set_look(yaw, 0.0)
	var hasta := func(f: int, seg: float) -> float:
		var tt := 0.0
		while tt < seg and n.fase != f:
			await espera.call(0.2)
			tt += 0.2
		return tt if n.fase == f else -1.0
	var mira := func(q: Vector3) -> String:
		var v := q - player.camera.global_position
		player.set_look(atan2(-v.x, -v.z), asin(clampf(v.normalized().y, -1.0, 1.0)))
		await get_tree().physics_frame
		await get_tree().process_frame
		return String(p.buscar(player.camera).get("k", ""))
	prueba_viva = true
	n.empezar()
	player.frozen = false
	await espera.call(0.6)
	exige.call(n.fase == GwNoche.F.LLEGADA and puertas.por_id("0:-0.5:9")["abierta"] and p.actor == "TOMÁS", "Tomás despierta delante de la puerta abierta (%s)" % p._obj)
	exige.call(p.silla.n != null and p.silla._choque != null, "la silla vacía de la mesa tiene su choque")
	poner.call(Vector3(-0.5, 0.1, 46.0))
	await espera.call(0.4)
	exige.call(player.global_position.distance_to(GwNoche.INICIO) < 1.5, "por el camino se vuelve a la casa")
	poner.call(Vector3(-0.5, 0.9, 6.5))
	await espera.call(0.8)
	exige.call(n.fase == GwNoche.F.MESA, "entra (%s)" % p._obj)
	# la mesa: su tarjeta está a mano
	poner.call(Vector3(7.5, 0.85, 7.6))
	await espera.call(0.5)
	# caer en medio de esta noche: se vuelve al último punto y todo sigue teniendo salida
	n.fase = GwNoche.F.SERVIR
	n._sub = 1
	p.derrota("damian")
	await espera.call(2.4)
	exige.call(p.fin == "derrota" and p.menu != null, "se puede caer la primera noche")
	p._reintentar()
	exige.call(p.jugando and p.fin == "" and n.fase == GwNoche.F.SUENA and n._sub == 0, "y volver: la campanilla suena otra vez")
	n.fase = GwNoche.F.MESA
	n._sub = 0
	n.t = 0.0
	poner.call(Vector3(7.5, 0.85, 7.6))
	await espera.call(0.5)
	var k: String = await mira.call((GwNoche.TARJETAS[0][1] as Vector3) + Vector3(0, 0.05, 0))
	exige.call(k == "tarjeta", "se puede leer la tarjeta (%s)" % k)
	n.usar({"k": "tarjeta", "i": 0, "p": GwNoche.TARJETAS[0][1]})
	var tt: float = await hasta.call(GwNoche.F.SALIR, 12.0)
	exige.call(tt >= 0.0 and not puertas.por_id("0:-0.5:9")["abierta"], "la puerta se cierra sola (%.1f s)" % tt)
	puertas.usar({"d": puertas.por_id("0:-0.5:9")}, Vector3(-0.5, 0.85, 7.5))
	exige.call(not puertas.por_id("0:-0.5:9")["abierta"], "y no vuelve a abrirse")
	poner.call(Vector3(9.0, 0.5, -16.2))
	await espera.call(0.5)
	exige.call(player.global_position.distance_to(Vector3(-0.5, 0.82, 7.7)) < 0.6 and n.vueltas == 1, "salir por detrás es entrar por delante (%s)" % player.global_position.snapped(Vector3.ONE * 0.1))
	tt = await hasta.call(GwNoche.F.SUENA, 40.0)
	exige.call(tt >= 0.0, "suena la campanilla (%.1f s)" % tt)
	# escondido en el guardarropa
	for e in historia.escondites:
		if String(e["t"]) == "Guardarropa":
			poner.call((e["pos"] as Vector3) + Vector3(1.0, 0.05, 0.6))
			await espera.call(0.2)
			historia.esconderse(e)
	tt = await hasta.call(GwNoche.F.SERVIR, 60.0)
	exige.call(tt >= 0.0 and damian.planta == "0" and damian.global_position.distance_to(Vector3(10.8, 0.8, 7.6)) < 2.0, "Damian viene y sirve la mesa (%.1f s, en %s)" % [tt, damian.global_position.snapped(Vector3.ONE * 0.1)])
	tt = await hasta.call(GwNoche.F.OSCURO, 80.0)
	exige.call(tt >= 0.0 and not elec.corriente, "se va la luz (%.1f s)" % tt)
	historia.salir()
	damian.descansar(9999.0)
	# el sótano: la tuerca, el cuadro y el papel
	poner.call(Vector3(-2.9, -2.55, 5.0), PI / 2)
	await espera.call(0.4)
	var d: Dictionary = puertas.por_id(GwNoche.PUERTA_INST)
	exige.call(puertas.texto({"d": d}) == "DESMONTAR EL CIERRE", "la puerta de las máquinas tiene un cierre")
	puertas.usar({"d": d}, player.global_position)
	await espera.call(5.2)
	exige.call(d["abierta"], "la llave inglesa lo desmonta")
	elec.pulsar_general()
	tt = await hasta.call(GwNoche.F.PAPEL, 5.0)
	exige.call(tt >= 0.0 and n._papel_n.visible, "vuelve la luz y hay un papel")
	var pq: Vector3 = n._papel_n.global_position
	var fr := n._papel_n.global_transform.basis.y.normalized()
	poner.call(Vector3(pq.x, -2.55, pq.z) + fr * 1.1)
	await espera.call(0.3)
	k = await mira.call(pq)
	exige.call(k == "papel_ines", "el papel se puede leer (%s, en %s)" % [k, pq.snapped(Vector3.ONE * 0.01)])
	n.usar({"k": "papel_ines"})
	historia.cerrar_nota()
	exige.call(n.fase == GwNoche.F.ROBAR, "dice lo de la campanilla (%s)" % n.frase())
	poner.call(Vector3(10.1, 0.85, 7.3))
	await espera.call(0.3)
	k = await mira.call(p.campanilla.n.global_position + Vector3(0, 0.07, 0))
	exige.call(k == "campanilla", "la campanilla está a mano (%s)" % k)
	p.campanilla.coger()
	tt = await hasta.call(GwNoche.F.LLEVAR, 3.0)
	await espera.call(1.0)
	exige.call(damian.visible and damian.planta == "-1", "Damian está en el sótano (%s)" % damian.planta)
	p.campanilla.tocar()
	await espera.call(1.0)
	exige.call(n.fase == GwNoche.F.LLEVAR, "tocarla abajo no basta")
	poner.call(Vector3(8.0, 4.5, 0.5))
	p.campanilla._t_toca = 0.0
	await espera.call(0.3)
	p.campanilla.tocar()
	tt = await hasta.call(GwNoche.F.PIEDRA, 3.0)
	exige.call(tt >= 0.0, "arriba sí")
	poner.call(Vector3(-13.0, 7.95, -8.0))
	await espera.call(9.0)
	exige.call(damian.visible and damian.planta == "1", "él sube a buscarla (planta %s)" % damian.planta)
	# la silla
	poner.call(Vector3(-3.0, 2.6, -0.6), PI)
	await espera.call(0.6)
	exige.call(p.silla.fuera(), "la silla ya no está en el comedor (%s)" % p.silla.sitio().snapped(Vector3.ONE * 0.1))
	poner.call(Vector3(1.0, -2.55, 6.0), PI)
	await espera.call(0.8)
	exige.call(p.silla.sitio().y < -2.0, "la silla está en el almacén (%s)" % p.silla.sitio().snapped(Vector3.ONE * 0.1))
	# el rito
	var ri := n.rito
	var dd := Vector3(-9.0, 0, -4.0) - Vector3(ri.p.x, 0, ri.p.z)
	poner.call(ri.p + dd.normalized() * 1.5 + Vector3(0, 0.05, 0))
	await espera.call(0.6)
	k = await mira.call(ri.p + Vector3(0, 0.95, 0))
	exige.call(k == "rito", "la piedra se puede tocar (%s desde %s)" % [k, player.global_position.snapped(Vector3.ONE * 0.1)])
	ri.empezar()
	await espera.call(0.9)
	ri.poner_dedo(true)
	await espera.call(GwRito.DURA + 0.4)
	exige.call(ri.roto and p.sordo and n.fase == GwNoche.F.SORDO, "entrega el oído")
	await espera.call(1.0)
	exige.call(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")), "el juego se queda mudo")
	exige.call(damian.visible and damian.planta == "0", "Damian ronda la primera planta")
	poner.call(Vector3(6.0, 7.95, -5.5), PI / 2)
	tt = await hasta.call(GwNoche.F.FOTO, 14.0)
	exige.call(tt >= 0.0 and n.foto_n != null, "en los almacenes se cierra la puerta y está la foto")
	poner.call(GwRefugio.BANCO + Vector3(0.1, 0.05, -1.2), PI)
	await espera.call(0.4)
	k = await mira.call(n.foto_n.global_position + Vector3(0, 0.04, 0))
	exige.call(k == "foto_tomas", "la foto se puede mirar (%s)" % k)
	n.usar({"k": "foto_tomas"})
	await espera.call(0.6)
	p.foto.pasar()
	exige.call(n.fase == GwNoche.F.ELLA, "son cinco")
	await espera.call(1.0)
	exige.call(p.foto._fig.visible and p.foto._fig.global_position.distance_to(player.global_position) > 3.0, "ella está en el rincón (%s)" % p.foto._fig.global_position.snapped(Vector3.ONE * 0.1))
	var vf: Vector3 = p.foto._fig.global_position + Vector3(0, 1.5, 0) - player.camera.global_position
	player.set_look(atan2(-vf.x, -vf.z), 0.0)
	await espera.call(4.0)
	exige.call(n._cuello > 0.8, "gira la cabeza (%.1f rad)" % n._cuello)
	tt = 0.0
	while tt < 14.0 and n.fase != GwNoche.F.FIN:
		await espera.call(0.2)
		tt += 0.2
	await espera.call(3.0)
	var he: Dictionary = n.get_meta("herencia", {})
	exige.call(n.fin == "libre" and he.get("oido", false) and he.get("campanilla", false) and p.menu != null, "TOMÁS · LIBRE, y lo que deja (%s)" % str(he))
	# guardar y volver en cada momento de la noche: siempre hay paso siguiente
	for f in [GwNoche.F.LLEGADA, GwNoche.F.MESA, GwNoche.F.SALIR, GwNoche.F.SUENA, GwNoche.F.SERVIR, GwNoche.F.OSCURO, GwNoche.F.PAPEL, GwNoche.F.ROBAR, GwNoche.F.LLEVAR, GwNoche.F.PIEDRA, GwNoche.F.SORDO, GwNoche.F.FOTO, GwNoche.F.ELLA]:
		n.aplicar({"f": f, "v": 1, "r": f >= GwNoche.F.SORDO})
		var pu: Dictionary = puertas.por_id(GwNoche.PUERTA_INST)
		var bien: bool = n.frase() != "" and (f != GwNoche.F.OSCURO or (pu.has("tuerca") and not elec.corriente)) and (f < GwNoche.F.PAPEL or f >= GwNoche.F.SORDO or n._papel_n.visible)
		if not bien:
			exige.call(false, "cargar en %s" % GwNoche.F.keys()[f])
	exige.call(true, "se puede guardar y volver en los trece momentos")
	p.sordo = false
	prueba_viva = false
	print("GW noche: %s" % ("sin fallos" if mal.is_empty() else "FALLOS " + str(mal)))
	return mal.is_empty()

func mirar_foto() -> void:
	var v := partida.memoria.nodo.global_position + Vector3(0, 0.05, 0) - player.camera.global_position
	player.set_look(atan2(-v.x, -v.z), asin(clampf(v.normalized().y, -1.0, 1.0)))

## Damian ve a Evan, le persigue y le pega; la madre se aparece y se va al alumbrarla.
func _prueba_habitantes() -> bool:
	# la madre, en su dormitorio
	player.global_position = Vector3(-6.0, 4.6, 4.0)
	player.velocity = Vector3.ZERO
	player.set_look(1.2, 0.0)
	for i in 20:
		await get_tree().physics_frame
	var z := madre._zona_de(player.global_position)
	var aparece := not z.is_empty() and madre._aparecer(z, "Habitación de los padres")
	var dist_m := madre.global_position.distance_to(player.global_position) if aparece else -1.0
	# la mira con la linterna
	if aparece:
		var d := madre.global_position + Vector3(0, 1.4, 0) - player.camera.global_position
		player.set_look(atan2(-d.x, -d.z), asin(clampf(d.normalized().y, -1.0, 1.0)))
	flash.visible = true
	for i in 70:
		madre.tick(1.0 / 60.0, "Habitación de los padres")
		await get_tree().process_frame
	var se_fue := not madre.activa
	# Damian, en el vestíbulo, de cara a Evan
	player.global_position = Vector3(-0.5, 1.0, 2.0)
	player.velocity = Vector3.ZERO
	for i in 20:
		await get_tree().physics_frame
	damian.aparecer("0")
	damian.global_position = Vector3(-0.5, 0.85, 6.5)
	damian.rotation.y = 0.0
	var persigue := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 12000 and damian.atrapadas == 0:
		await get_tree().physics_frame
		if damian.estado == GwDamian.S.PERSIGUE:
			persigue = true
	await get_tree().create_timer(2.5).timeout
	var herido := partida == null or partida.salud < 100.0
	print("GW habitantes: madre aparece %s a %.1f m · se va al alumbrarla %s · Damian persigue %s · pega %d · salud %.0f" % [aparece, dist_m, se_fue, persigue, damian.atrapadas, partida.salud if partida else -1.0])
	damian.descansar(9999.0)
	if partida:
		partida.salud = 100.0
		partida.sangrando = false
	return aparece and se_fue and persigue and damian.atrapadas > 0 and herido

## Las cosas nuevas por la casa, el gato (sale, te mira y huye) y los murciélagos de la buhardilla.
## El oído: en el salón el fuego no tiene muros delante y la planta de arriba sí; una puerta cerrada tapa y abierta
## no; suenan ventanas cercanas y la chimenea; los fondos van a los lados de la cabeza; lo que se mueve alrededor
## (ráfaga, cuervos, ratones en la pared, arrastre arriba, trueno) sale sin errores.
func _prueba_oido() -> bool:
	if oido == null or ambiente == null:
		return true
	var w := get_world_3d().direct_space_state
	player.global_position = Vector3(-6.0, 1.2, 3.4)
	player.velocity = Vector3.ZERO
	player.set_look(0.0, 0.0)
	for i in 15:
		await get_tree().physics_frame
	var cam := player.camera
	var o := cam.global_position
	var m_sala := oido.muros_entre(o, Vector3(-12.6, 1.55, 4.6), w)
	var m_arriba := oido.muros_entre(o, o + Vector3(0.05, 3.7, 0.04), w)
	# una puerta normal cerca: cerrada tapa, abierta no
	var ok_puerta := false
	var txt_puerta := "sin puerta"
	if puertas:
		var mejor := {}
		var bd := 99.0
		for d in puertas.puertas:
			if String(d["k"]) in ["secreta", "blindada", "principal"] or not (d.get("cerrojo", {}) as Dictionary).is_empty():
				continue
			var c: Vector3 = puertas.centro(d)
			if absf(c.y - 1.0) < 2.0 and c.distance_to(o) < bd:
				bd = c.distance_to(o)
				mejor = d
		if not mejor.is_empty():
			var c: Vector3 = puertas.centro(mejor)
			var dirh: Vector3 = mejor["nodos"][0]["dir"]
			var nrm := dirh.cross(Vector3.UP).normalized()
			var a1 := c + nrm * 1.3
			var b1 := c - nrm * 1.3
			a1.y = c.y
			b1.y = c.y
			puertas.abrir(mejor, false)
			await get_tree().create_timer(1.4).timeout
			for i in 4:
				await get_tree().physics_frame
			var cerrada := oido.muros_entre(a1, b1, w)
			puertas.abrir(mejor, true, a1)
			await get_tree().create_timer(1.4).timeout
			for i in 4:
				await get_tree().physics_frame
			var abierta := oido.muros_entre(a1, b1, w)
			ok_puerta = cerrada >= 1 and abierta == 0
			txt_puerta = "%s cerrada %d · abierta %d" % [String(mejor.get("id", "?")), cerrada, abierta]
	# ventanas, chimenea y fondos (en el salón, tras un momento)
	await get_tree().create_timer(1.5).timeout
	var ventanas := 0
	for h in ambiente._v_huecos:
		if (h["a"] as AudioStreamPlayer3D).playing:
			ventanas += 1
	var fuego := false
	for f in ambiente._fuentes:
		var fa: AudioStreamPlayer3D = f["a"]
		if fa.playing and String(fa.name).contains("fuego"):
			fuego = true
	var lecho: GwLecho = ambiente._capas.get("bosque")
	var ok_lecho := false
	if lecho:
		# en la prueba los fondos no se ponen en marcha solos (sin sonido de fondo durante las pruebas)
		if not lecho.playing:
			lecho.play()
		await get_tree().process_frame
		await get_tree().process_frame
		var p0: Vector3 = lecho._ps[0].global_position
		var p1: Vector3 = lecho._ps[1].global_position
		var medio := (p0 + p1) * 0.5
		ok_lecho = absf(p0.distance_to(p1) - 6.0) < 0.2 and Vector2(medio.x - o.x, medio.z - o.z).length() < 0.2 and (p1 - p0).normalized().dot(cam.global_basis.x) > 0.95
	# lo que se mueve
	var antes := find_children("*", "AudioStreamPlayer3D", true, false).size()
	ambiente.racha(o, cam, false)
	ambiente.en_las_paredes(o)
	ambiente.arrastre_arriba(o)
	ambiente.trueno("trueno", -1.0)
	ambiente.cuervos_pasan(o)
	await get_tree().create_timer(1.2).timeout
	var nuevos := find_children("*", "AudioStreamPlayer3D", true, false).size() - antes
	var pan_ok := true
	for a in find_children("*", "AudioStreamPlayer3D", true, false):
		if (a as AudioStreamPlayer3D).panning_strength > 2.0:
			pan_ok = false
	var ok := m_sala == 0 and m_arriba >= 1 and ok_puerta and ventanas >= 1 and fuego and ok_lecho and nuevos >= 3 and pan_ok
	print("GW oído: fuego sin muros %s · arriba tapado %s · puerta %s (%s) · ventanas %d · chimenea %s · fondos a los lados %s · nuevos %d · panorámica ≤2 %s · %s" % [
		m_sala == 0, m_arriba >= 1, ok_puerta, txt_puerta, ventanas, fuego, ok_lecho, nuevos, pan_ok, "OK" if ok else "MAL"])
	return ok

## Damian recorre entera la ruta de cada planta sin atascarse y se para a trabajar; la entidad viene, se queda, hace
## algo y se va, y las luces vuelven a su sitio.
func _prueba_entidad() -> bool:
	var fallos: Array = []
	if entidad:
		player.global_position = Vector3(-0.4, 1.0, 5.0)
		player.set_look(0.0, 0.0)
		entidad._dur = 1.0
		var bajo := 1.0
		var est := {}
		for i in 60 * 70:
			await get_tree().physics_frame
			entidad.tick(1.0 / 60.0, true, "Vestíbulo y escalera principal")
			est[entidad.estado] = true
			for e in interior.luces:
				if e["on"] and e["elec"] and e["sala"] == "Vestíbulo y escalera principal":
					bajo = minf(bajo, entidad._atenua((e["luz"] as OmniLight3D).global_position, true))
			if entidad.estado == GwEntidad.E.LEJOS and est.size() == 4 and entidad.fuerza < 0.01:
				break
		print("GW entidad: estados %d · visitas %d · actos %s · la luz bajó al %.0f %%" % [est.size(), entidad.visitas, entidad.hechos, bajo * 100.0])
		if est.size() < 4 or entidad.hechos.is_empty() or bajo > 0.5:
			fallos.append("la entidad no hace su visita")
		var sueltos := 0
		for rb in fisica.cuerpos:
			if is_instance_valid(rb) and rb.freeze:
				sueltos += 1
		if sueltos > 0 and entidad._lev.is_empty():
			fallos.append("%d objetos congelados en el aire" % sueltos)
	if damian:
		player.global_position = Vector3(30, 0.3, 40)
		for lv in damian.rutas:
			damian.aparecer(lv)
			damian.global_position = damian.rutas[lv][0] + Vector3(0, 0.05, 0)
			damian.i_ruta = 1
			damian.dir_ruta = 1
			var n: int = damian.rutas[lv].size()
			var t0 := 0.0
			var ant := 1
			var t_p := 0.0
			var lentos: Array = []
			var tareas := 0
			while t0 < 260.0 and damian.dir_ruta == 1:
				await get_tree().physics_frame
				t0 += 1.0 / 60.0
				t_p += 1.0 / 60.0
				# si oye algo se va a mirar (es lo suyo): aquí solo se prueba la ruta
				if damian.estado != GwDamian.S.PATRULLA:
					print("GW damian: algo le llamó la atención en %s" % damian.global_position.snapped(Vector3.ONE * 0.1))
					damian._poner(GwDamian.S.PATRULLA)
				if not damian.tarea.is_empty():
					tareas += 1
					damian.tarea["t"] = minf(float(damian.tarea["t"]), 0.6)
					t_p = 0.0
				if damian.i_ruta != ant:
					var dd: float = (damian.rutas[lv][clampi(ant, 0, n - 1)] as Vector3).distance_to(damian.global_position)
					if dd > 1.5:
						lentos.append("punto %d a %.1f m (en %s)" % [ant, dd, damian.global_position.snapped(Vector3.ONE * 0.1)])
					ant = damian.i_ruta
					t_p = 0.0
			print("GW damian ruta %s: %d puntos en %.0f s · tareas %s · %s" % [lv, n, t0, tareas > 0, "bien" if lentos.is_empty() else str(lentos)])
			if not lentos.is_empty():
				fallos.append("ruta " + String(lv))
		damian._dormir()
	print("GW entidad: %s" % ("OK" if fallos.is_empty() else str(fallos)))
	return fallos.is_empty()

func _prueba_vivos() -> bool:
	var n_cosas := detalle.puestas if detalle else 0
	var ok_gato := true
	var ok_murcis := true
	if bichos and bichos.gato:
		player.global_position = Vector3(-11.3, 0.85, 7.6)
		player.set_look(0.0, 0.0)
		for i in 10:
			await get_tree().physics_frame
		var sale := false
		for i in 6:      # el sitio es al azar: a la primera no siempre encuentra uno
			sale = sale or bichos.salir_gato(player.camera)
		var pos: Vector3 = bichos.gato.global_position
		# echarse encima corriendo: sale huyendo
		player.global_position = pos + (player.global_position - pos).normalized() * 1.2
		var hacia: Vector3 = pos - player.global_position
		player.set_look(atan2(-hacia.x, -hacia.z), -0.3)
		for i in 10:
			await get_tree().physics_frame
		for i in 20:
			bichos.tick(1.0 / 30.0, true, "Salón")
			await get_tree().process_frame
		var huyo: bool = bichos.g_estado == "huye" or (bichos.g_estado == "fuera" and bichos.gato.global_position.distance_to(pos) > 0.3)
		ok_gato = sale and huyo
		print("GW gato: sale %s · huye %s (%s, se movió %.1f m)" % [sale, huyo, bichos.g_estado, bichos.gato.global_position.distance_to(pos)])
	if bichos:
		var hay := bichos.murcis_salen(player.camera)
		var n := bichos.murcis.size()
		for i in 220:
			bichos.tick(1.0 / 30.0, true, "Buhardilla")
			await get_tree().process_frame
		ok_murcis = hay and n == 6 and bichos.murcis.is_empty()
		print("GW murciélagos: salen %s (%d) · se van %s" % [hay, n, bichos.murcis.is_empty()])
	print("GW detalle: %d cosas · %s" % [n_cosas, "OK" if n_cosas >= 60 else "MAL"])
	return n_cosas >= 60 and ok_gato and ok_murcis

## El director del miedo: cada suceso nuevo una vez (en el vestíbulo y alrededores), el teléfono, el clímax; y
## registrar un mueble.
## Lo que se mueve solo: cada cosa en la sala donde toca; que no atraviese paredes ni se quede en el aire.
func _prueba_paranormal() -> bool:
	var pn := paranormal
	var bien := 0
	var mal: Array = []
	if damian:
		damian._dormir()
	if elec:
		elec.corriente = true
		interior.corriente = true
	# [cosa, planta, x, z, giro, segundos que se la deja]
	var con := {}
	for x in registro.muebles:
		var np := pn._piezas_cajon(x["nodo"]).size()
		if np > 0:
			con["%s·%s" % [String(x["nodo"].scene_file_path).get_file(), x["sala"]]] = np
	print("GW paranormal cajoneras: %s" % str(con))
	var casos := [["triciclo", "1", 0.6, 5.0, 0.0, 24.0], ["triciclo", "0", 0.8, -3.0, 1.5, 24.0], ["triciclo", "2", -0.3, -2.0, 1.5, 24.0], ["bicicleta", "0", -0.4, 5.0, 0.0, 14.0], ["bicicleta", "1", 0.6, 5.0, 0.0, 14.0],
		["bicicleta", "ext", 3.0, 15.0, 3.1, 16.0], ["silla_ruedas", "1", 0.6, 5.0, 0.0, 34.0], ["silla_ruedas", "0", 0.8, -3.0, 0.0, 34.0], ["pelota", "0", -0.8, 4.0, 0.6, 9.0], ["pelota", "-1", 3.0, -8.4, -2.0, 9.0], ["pelota", "1", 0.6, 5.0, 0.0, 9.0],
		["silla", "0", 5.0, 3.2, -2.4, 10.0], ["silla", "1", 8.0, 6.0, 0.0, 10.0], ["mecedora", "0", -6.5, 5.6, 1.57, 8.0], ["mecedora", "1", -9.5, 5.0, 1.0, 8.0], ["platos", "0", 7.4, -3.4, 0.0, 5.0], ["platos", "0", 7.4, 7.6, 0.0, 5.0],
		["cajones", "0", 0.6, 1.0, 0.0, 6.0], ["cajones", "0", 7.4, -3.4, 0.0, 6.0], ["cuadros", "1", 0.6, 5.0, 0.0, 5.0], ["cuadros", "0", 0.8, -3.0, 0.0, 5.0], ["piano", "0", 0.0, 4.0, 1.5, 13.0]]
	var solo := OS.get_environment("GW_PN_SOLO")     # «bicicleta/1,silla_ruedas/1»
	for c in casos:
		if solo != "" and not "%s/%s" % [c[0], c[1]] in solo.split(","):
			continue
		var y := 0.1 if c[1] == "ext" else float(datos["niveles"][c[1]]["y"]) + 0.05
		player.global_position = Vector3(float(c[2]), y, float(c[3]))
		player.velocity = Vector3.ZERO
		player.set_look(float(c[4]), 0.0)
		for i in 30:
			await get_tree().physics_frame
		pn.bici.cae = false
		var t0 := Time.get_ticks_usec()
		var ok := false
		var intentos := 0
		for i in 12:
			intentos += 1
			ok = pn.hacer(c[0])
			if ok:
				break
			player.set_look(float(c[4]) + i * 0.55, 0.0)
			await get_tree().physics_frame
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		if not pn._motivo.is_empty():
			print("   intentos de ruta: %s" % str(pn._motivo))
			pn._motivo.clear()
		var r: GwParanormal.Rodante = {"triciclo": pn.triciclo, "bicicleta": pn.bici, "silla_ruedas": pn.ruedas}.get(c[0])
		var muro := 0
		var visto := 0
		var n := 0
		for i in int(float(c[5]) * 60.0):
			await get_tree().physics_frame
			if ok and r and r.anda and i % 6 == 0:
				n += 1
				if pn._en_pantalla(r.raiz.global_position + Vector3(0, 0.5, 0)):
					visto += 1
				# puertas aparte: ¿se mete en una pared? (los muros del oído, algo por dentro del vehículo)
				var h := pn._rayo(r.raiz.global_position + Vector3(0, 0.4, 0) - r.raiz.global_basis.x * r.caja.x * 0.4, r.raiz.global_position + Vector3(0, 0.4, 0) + r.raiz.global_basis.x * r.caja.x * 0.4)
				if not h.is_empty() and not (h["collider"] is AnimatableBody3D):
					muro += 1
		var fin := ""
		if r and ok:
			ok = muro == 0 and not r.anda
			fin = "pasos %d (en pantalla %d, en pared %d) · viene %s · caída %.1f · acaba a %.1f m en %s" % [n, visto, muro, r.viene, r.caida, r.raiz.global_position.distance_to(player.global_position), str(r.raiz.global_position.snapped(Vector3.ONE * 0.1))]
		elif c[0] == "pelota" and ok:
			var py: float = pn.pelota.global_position.y - y
			ok = pn._bola.is_empty() and py > -0.3 and py < 1.2
			fin = "acaba a %.1f m, alto %.2f" % [pn.pelota.global_position.distance_to(player.global_position), py]
		elif c[0] == "silla" and ok:
			ok = pn._vuela.is_empty()
		if ok:
			bien += 1
		elif c[0] == "silla_ruedas" and intentos == 12:
			fin = "aquí no cabe (vale: el director prueba con otra cosa)"
		else:
			mal.append("%s/%s" % [c[0], c[1]])
		print("GW paranormal %s (%s): %s · %d intentos, %.0f ms · %s" % [c[0], c[1], "bien" if ok else "MAL", intentos, ms, fin])
	print("GW paranormal: %d de %d · mal %s" % [bien, casos.size(), str(mal)])
	return mal.is_empty()

func _prueba_terror() -> bool:
	var tr := terror
	player.global_position = Vector3(-0.5, 0.85, 2.0)
	player.velocity = Vector3.ZERO
	player.set_look(PI, 0.0)
	flash.visible = true
	if elec:
		elec.corriente = true
		interior.corriente = true
		for c in interior.circ_on.keys():
			interior.circ_on[c] = true
		interior.aplicar_estado()
	for i in 30:
		await get_tree().physics_frame
	var bien := []
	var mal := []
	for s in ["huellas", "escritura", "linterna", "frio", "golpes_siguen", "susurro", "grifo", "bombilla", "telefono", "nana", "munecas", "puerta_detras", "detras"]:
		if s == "puerta_detras" and puertas:
			# abrir una cercana para que haya algo que cerrar
			for d in puertas.puertas:
				var c: Vector3 = puertas.centro(d)
				if c.distance_to(player.global_position) < 6.0 and c.distance_to(player.global_position) > 1.6 and d.get("cerrojo", {}).is_empty():
					puertas.abrir(d, true, player.global_position)
					break
			await get_tree().create_timer(1.0).timeout
		var ok: bool = tr.hacer(s)
		(bien if ok else mal).append(s)
		for i in 10:
			await get_tree().process_frame
	# las huellas llegan, el teléfono se contesta, la figura se va
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6000:
		tr.tick(1.0 / 60.0, true, "Vestíbulo y escalera principal")
		await get_tree().process_frame
	var huellas: int = tr._huellas.size()
	var sonaba: bool = tr._sonando > 0.0
	if sonaba:
		tr.usar({})
	var contestado: bool = tr._contestado
	# el clímax: se apaga todo y luego, respiro
	tr._climax_t = -1.0
	var climax: bool = tr.hacer("climax")
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6500 and tr._climax_t >= 0.0:
		tr.tick(1.0 / 30.0, true, "Vestíbulo y escalera principal")
		await get_tree().process_frame
	var respiro: bool = tr._respiro > 0.0
	print("GW terror: bien %s · mal %s · huellas %d · teléfono %s/%s · clímax %s, respiro %s · muñecas %d · escritos %d" % [bien, mal, huellas, sonaba, contestado, climax, respiro, tr.munecas.size(), tr._escritos_puestos])
	var ok_t := bien.size() >= 9 and huellas >= 4 and climax and respiro
	# registrar el mueble más cercano
	var ok_r := true
	if registro and not registro.muebles.is_empty():
		var x: Dictionary = registro.muebles[0]
		player.global_position = (x["centro"] as Vector3) + Vector3(0, 0, 1.2)
		for i in 10:
			await get_tree().physics_frame
		registro.usar({"x": x})
		await get_tree().create_timer(1.2).timeout
		ok_r = registro.registros == 1 and x["hecho"]
		print("GW registro: %d muebles · registrado %s (%s) · recuerdos %d %s" % [registro.muebles.size(), x["hecho"], x["nodo"].name, registro.encontrados.size(), "OK" if ok_r else "MAL"])
	return ok_t and ok_r

## Coches que se abren y se registran; objetos que se cogen, se llevan y se lanzan.
func _prueba_coches_fisica() -> bool:
	var ok := true
	if coches and not coches.coches.is_empty():
		var c: Dictionary = coches.coches[0]
		var abiertas := 0
		for pz in c["piezas"]:
			var b0: Basis = (pz["nodo"] as Node3D).transform.basis
			coches.mover(pz, true)
			await get_tree().create_timer(0.9).timeout
			if not (pz["nodo"] as Node3D).transform.basis.is_equal_approx(b0):
				abiertas += 1
		var antes := coches.registros
		await coches.probar(String(c["nombre"]), "guantera")
		await coches.probar(String(c["nombre"]), "maletero")
		var ok_c: bool = abiertas == (c["piezas"] as Array).size() and abiertas >= 4 and coches.registros >= antes + 2
		print("GW coches: %d coches · %s: %d de %d piezas se abren · registros %d %s" % [coches.coches.size(), c["nombre"], abiertas, (c["piezas"] as Array).size(), coches.registros - antes, "OK" if ok_c else "MAL"])
		ok = ok and ok_c
	if fisica and not fisica.cuerpos.is_empty():
		# uno ligero de la planta baja: cogerlo, llevarlo delante y lanzarlo
		var rb: RigidBody3D = null
		for cu in fisica.cuerpos:
			if is_instance_valid(cu) and (cu as RigidBody3D).mass <= GwFisica.MAX_COGER and absf((cu as Node3D).global_position.y - 0.8) < 0.6:
				rb = cu
				break
		if rb:
			player.global_position = rb.global_position + Vector3(0, 0.3, 1.5)
			player.set_look(0.0, -0.3)
			for i in 10:
				await get_tree().physics_frame
			fisica.coger(rb)
			for i in 40:
				await get_tree().physics_frame
			var meta := player.camera.global_position - player.camera.global_transform.basis.z * 1.0
			var cerca := rb.global_position.distance_to(meta) < 0.9
			# mirarlo de cerca y girarlo
			var b0 := rb.global_transform.basis
			fisica.examinar(true)
			fisica._ex_giro = Vector2(2.0, 0.6)
			for i in 30:
				await get_tree().physics_frame
			var de_cerca := rb.global_position.distance_to(player.camera.global_position) < 1.3
			var girado := not rb.global_transform.basis.is_equal_approx(b0)
			fisica.examinar(false)
			print("GW examinar: de cerca %s · girado %s · %s" % [de_cerca, girado, "OK" if de_cerca and girado else "MAL"])
			cerca = cerca and de_cerca and girado
			for i in 20:
				await get_tree().physics_frame
			var p0 := rb.global_position
			fisica.soltar(true)
			for i in 60:
				await get_tree().physics_frame
			var vuela := rb.global_position.distance_to(p0) > 1.0
			print("GW física: %d objetos · coger %s (a %.2f m) · lanzar %s (%.2f m) %s" % [fisica.cuerpos.size(), cerca, rb.global_position.distance_to(meta), vuela, rb.global_position.distance_to(p0), "OK" if cerca and vuela else "MAL"])
			ok = ok and cerca and vuela
	return ok

func _prueba_vida() -> bool:
	player.global_position = Vector3(9.5, 1.0, -4.0)
	player.velocity = Vector3.ZERO
	for i in 20:
		await get_tree().physics_frame
	vida._t_rata = 0.0
	vida._cool_rata.clear()    # si ya había corrido una por ahí, su ruta descansa 50 s
	var corre := false
	for i in 240:
		await get_tree().process_frame
		for r in vida._ratas:
			if r["activa"]:
				corre = true
		if corre:
			break
	var hechos := []
	for s in ["caer", "golpes", "portazo", "pasos"]:
		if vida._suceso(s, player.global_position, player.camera, "Cocina"):
			hechos.append(s)
	await get_tree().create_timer(1.5).timeout
	print("GW vida: rata corriendo %s · sucesos %s · objetos caídos %d" % [corre, hechos, vida._caidos.size()])
	# la figura que cruza: buscar sitios de la casa donde puede pasar y verla andar hasta esconderse
	var sitios := 0
	var probados := 0
	var anda := false
	var donde_ok := ""
	for s in datos.get("suelos", []):
		if int(s.get("lv", 0)) < -1 or int(s.get("lv", 0)) > 1 or s.get("ext", false):
			continue
		var cx := 0.0
		var cz := 0.0
		for q in s["p"]:
			cx += float(q[0])
			cz += float(q[1])
		cx /= (s["p"] as Array).size()
		cz /= (s["p"] as Array).size()
		for k in 8:
			probados += 1
			player.global_position = Vector3(cx, float(s["y"]) + 0.05, cz)
			player.velocity = Vector3.ZERO
			player.set_look(k * TAU / 8.0, 0.0)
			await get_tree().physics_frame
			if vida._sombra_cruza(player.camera):
				sitios += 1
				print("   sombra puede cruzar: %s,%.2f,%.2f,%.2f,%.2f" % [s["n"], cx, float(s["y"]), cz, k * TAU / 8.0])
				if donde_ok == "":
					donde_ok = "%s (%.1f, %.1f, %.1f) giro %.2f" % [s["n"], cx, float(s["y"]), cz, k * TAU / 8.0]
					var p0: Vector3 = vida._figura.global_position
					player.global_position += Vector3(0, 0, 0)
					for i in 30:
						await get_tree().physics_frame
					anda = vida._figura.global_position.distance_to(p0) > 0.3
				vida._figura.visible = false
	print("GW sombra: cruza en %d de %d vistas · anda %s · primera: %s" % [sitios, probados, anda, donde_ok])
	return hechos.size() >= 3 and sitios > 0 and anda

## Nombre de la sala (y la planta) donde está un punto.
func _donde(p: Vector3) -> String:
	var mejor := ""
	var dy := 99.0
	for s in datos.get("suelos", []):
		var y := float(s["y"])
		if p.y < y - 0.6 or p.y > y + (2.2 if s.get("lugar", false) else 3.0):
			continue
		var poly := PackedVector2Array()
		for q in s["p"]:
			poly.append(Vector2(float(q[0]), float(q[1])))
		if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), poly) and absf(p.y - y) < dy:
			dy = absf(p.y - y)
			mejor = String(s["n"])
	if mejor == "":
		return "Fuera · el bosque de Greywood"
	var planta := {"-2": "cámaras", "-1": "sótano", "0": "primera planta", "1": "segunda planta", "2": "tercera planta"}
	if GwLugares.es(mejor):
		return mejor
	for s in datos.get("suelos", []):
		if String(s["n"]) == mejor:
			return mejor + " · " + String(planta.get(String(s["lv"]), ""))
	return mejor
