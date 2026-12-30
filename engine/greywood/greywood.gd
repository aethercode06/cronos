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
var telas: GwTelas          # lo que cuelga y se mueve al pasar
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
	GwArte.viste()
	var quita := GwArte.viste.bind(false)
	if not tree_exiting.is_connected(quita):
		tree_exiting.connect(quita)

var _t0 := 0

func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	autotest = OS.get_cmdline_user_args().has("--autotest") or OS.get_environment("GW_TEST") != "" or OS.get_environment("GW_BOT") != ""
	# la carga va por pasos con una pantalla delante: hecha de golpe, en el teléfono la imagen se quedaba
	# congelada en el título (Android la toma por una app colgada). Mientras carga, nada de la escena se mueve.
	_pantalla_carga()
	process_mode = Node.PROCESS_MODE_DISABLED
	get_viewport().disable_3d = true             # la casa a medio montar, detrás de la pantalla de carga, no se dibuja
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
	GwLuz.prepara()
	GwLigero.empieza()
	var sin := OS.get_environment("GW_SIN").split(",")   # para pruebas: partes que no se cargan
	bosque_viejo = OS.get_environment("GW_BOSQUE_VIEJO") == "1"
	_suelo_unico = not "suelo" in sin and ResourceLoader.exists(MASCARA_SUELO) and OS.get_environment("GW_SUELO_VIEJO") == ""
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
			telas = GwTelas.new()
			telas.name = "Telas"
			add_child(telas)
			telas.construir(self)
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
	if not "suelo" in sin:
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
			nm.shader = GwCalidad.sombreado("res://zarek/niebla.gdshader")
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
	if interior and lleno:
		orden = GwOrden.new()
		orden.rehace(self)
		_t("orden")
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
		if orden:
			orden.rehace(self)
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
		if orden:
			var fuera_ := orden.limpia(self)
			print("GW orden: %d cosas miradas · %d que se cruzaban, fuera" % [orden.cosas.size(), fuera_])
		if autotest or OS.get_environment("GW_VIVIR") != "":
			partida.jugando = true
		elif OS.get_environment("GW_FOTOS") == "":
			partida.portada()
	# la luz calculada: al final, con todo puesto (luz.gd)
	if interior and puertas and GwLuz.activa():
		luz = GwLuz.new()
		luz.name = "Luz"
		add_child(luz)
		luz.construir(self)
		if luz.hay:
			luz._mats[material("vidrio")] = null
			var nl := 0
			for q in get_children():
				if q is Node and not q in [bosque, player, luz, cuerpo, clima, coches, niebla] and not q is CanvasLayer:
					nl += luz.pasa(q)
			print("GREYWOOD luz: %d superficies pasadas · %d materiales" % [nl, luz._mats.size()])
		_t("luz")
	cal = GwCalidad.new()
	cal.name = "Calidad"
	add_child(cal)
	cal.construir(self)
	await GwLigero.haz(self, func(k: float): await _paso("Encendiendo la vela", 0.93 + 0.05 * k, 1), [bosque, player], [evan.mano.ev] if evan else [])
	_t("ligero")
	if OS.get_environment("GW_SIN_ALCANCE") != "1":
		alcance = GwAlcance.new()
		add_child(alcance)
		alcance.construir(self)
		cal.pon(cal.nivel)
	if GwSalas.activo():
		salas = GwSalas.new()
		add_child(salas)
		salas.construir(self)
	if interior:
		interior.lista_fuera()
	GwGuardado.poner()
	if GwCapas.activo():
		capas = GwCapas.new()
		add_child(capas)
		capas.construir([_carga])
	if ZarekJuego.movil():
		# el motor prepara por adelantado los sombreados para el lienzo que dice el PROYECTO, y ahí no pone que los bordes van suavizados: los preparaba
		# todos para un lienzo que no se usa, y los de verdad, al aparecer cada cosa por primera vez, con la imagen parada. (Aquí y no antes: lo que
		# prepara al cargar cada modelo es para materiales que luego se cambian, y eso ya lo tiene guardado de otras veces con el lienzo viejo)
		ProjectSettings.set_setting("rendering/anti_aliasing/quality/msaa_3d", Viewport.MSAA_2X)
		get_viewport().msaa_3d = Viewport.MSAA_2X
		GwCalienta.corcho(self)
	get_viewport().disable_3d = false
	await GwCalienta.haz(self)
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
		if OS.get_environment("GW_TEST_SOLO") == "madre":
			var pm := GwPruebaMadre.new()
			add_child(pm)
			var bien9 := await pm.correr(self)
			print("GREYWOOD MADRE " + ("OK" if bien9 else "MAL " + str(pm.mal)))
			get_tree().quit()

# ---------------------------------------------------------------- pantalla de carga
var _carga: CanvasLayer
var _carga_txt: Label
var _carga_archivo: Label
var _precarga: Array = []    # lo cargado en hilos se guarda aquí hasta que la escena lo usa
const FRASES := ["Hay un hombre en la casa. No hagas ruido.", "Correr se oye. Agacharse, casi no.", "Si te pierde de vista, escóndete y no te muevas.",
	"Las cintas rojas las ató Nora. El otro nudo, no.", "Los retratos miran. Se pueden volver contra la pared.", "Cuando la casa se calla, busca una luz.",
	"Ella no entra donde hay una lámpara encendida.", "Tres toques. Silencio. Tres toques.", "Un trueno lo tapa todo.", "Lo que se deja preparado, sigue preparado."]

## Una vela en su palmatoria: se gasta según se va cargando. La casa sale de lo negro cuando se acaba.
var _carga_vela: NinePatchRect
var _carga_llama: Control
var _carga_halo: TextureRect
var _carga_frase: Label
var _t_cero := Time.get_ticks_msec()
var _carga_f := 0.0
var _carga_parte := 1.0      # lo que se gasta la vela con la carga; si después toca preparar la casa (GwCalienta), la mitad: la otra es para eso
var _carga_i := 0
var _carga_t := 0
const VELA_ALTO := 250.0
func _pantalla_carga() -> void:
	_carga_parte = 0.5 if GwCalienta.falta() else 1.0
	_carga = CanvasLayer.new()
	_carga.layer = 120
	add_child(_carga)
	var fondo := ColorRect.new()
	fondo.color = Color(0.012, 0.011, 0.012)
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_carga.add_child(fondo)
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.56, 0.24, 0.34))
	gr.set_color(1, Color(0.5, 0.16, 0.05, 0.0))
	gr.add_point(0.35, Color(0.8, 0.34, 0.12, 0.12))
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 256
	gt.height = 256
	_carga_halo = TextureRect.new()
	_carga_halo.texture = gt
	_carga_halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_carga_halo.pivot_offset = Vector2(430, 430)
	fondo.add_child(_carga_halo)
	var t := GwArte.pinta("titulo", Color(0.86, 0.79, 0.66), fondo)
	_centrado(t, -300, -330, 600, 226)
	_carga_vela = NinePatchRect.new()
	_carga_vela.texture = GwArte.tex("vela")
	_carga_vela.patch_margin_top = 120
	_carga_vela.patch_margin_bottom = 8
	_carga_vela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carga_vela.scale = Vector2(0.62, 0.62)
	fondo.add_child(_carga_vela)
	var pm := GwArte.pinta("palmatoria", Color.WHITE, fondo)
	_centrado(pm, -102, 134, 225, 82)
	_carga_llama = Control.new()
	fondo.add_child(_carga_llama)
	var ll := ColorRect.new()
	ll.position = Vector2(-26, -78)
	ll.size = Vector2(52, 84)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = GwArte.SH_LLAMA
	m.set_shader_parameter("lineal", GwArte.lineal(self))
	ll.material = m
	_carga_llama.add_child(ll)
	_carga_llama.set_meta("mat", m)
	_carga_i = randi() % FRASES.size()
	_carga_frase = Label.new()
	_carga_frase.text = FRASES[_carga_i]
	_carga_frase.add_theme_font_override("font", GwArte.mano())
	_carga_frase.add_theme_font_size_override("font_size", 36)
	_carga_frase.add_theme_color_override("font_color", Color(0.82, 0.76, 0.65))
	_carga_frase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centrado(_carga_frase, -560, 236, 1120, 48)
	fondo.add_child(_carga_frase)
	_carga_txt = Label.new()
	_carga_txt.add_theme_font_size_override("font_size", 20)
	_carga_txt.add_theme_color_override("font_color", Color(0.45, 0.42, 0.38))
	_carga_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centrado(_carga_txt, -300, 292, 600, 30)
	fondo.add_child(_carga_txt)
	_carga_archivo = Label.new()
	_carga_archivo.add_theme_font_size_override("font_size", 14)
	_carga_archivo.add_theme_color_override("font_color", Color(0.26, 0.25, 0.24))
	_carga_archivo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_centrado(_carga_archivo, -300, 320, 600, 22)
	fondo.add_child(_carga_archivo)
	_carga_t = Time.get_ticks_msec()
	get_tree().process_frame.connect(_carga_pinta)
	_carga_pinta()

## La vela, tal como va. La llama se mueve con el reloj de verdad: la carga da pocos fotogramas y muy desiguales.
func _carga_pinta() -> void:
	if _carga_vela == null or not is_instance_valid(_carga_vela):
		return
	var c := get_viewport().get_visible_rect().size * 0.5
	var s := Time.get_ticks_msec() / 1000.0
	var al := lerpf(VELA_ALTO, 46.0, clampf(_carga_f, 0.0, 1.0))
	_carga_vela.size = Vector2(104, maxf(al / 0.62, 74.0))
	_carga_vela.patch_margin_top = int(minf(120.0, _carga_vela.size.y - 12.0))
	_carga_vela.position = Vector2(c.x - 32.0, c.y + 158.0 - _carga_vela.size.y * 0.62)
	var arriba := _carga_vela.position + Vector2(31.0, 15.0)
	_carga_llama.position = arriba
	_carga_llama.scale = Vector2(1.0, 0.95 + 0.07 * sin(s * 6.3) + 0.04 * sin(s * 11.0))
	(_carga_llama.get_meta("mat") as ShaderMaterial).set_shader_parameter("s", fmod(s, 600.0))
	_carga_halo.size = Vector2(860, 860)
	_carga_halo.position = arriba + Vector2(-430, -470)
	_carga_halo.scale = Vector2.ONE * (1.0 + 0.03 * sin(s * 5.1) + 0.02 * sin(s * 8.7))
	# cada seis segundos, otra frase
	var q := float(Time.get_ticks_msec() - _carga_t) / 1000.0
	if q > 6.0:
		_carga_t = Time.get_ticks_msec()
		q = 0.0
		_carga_i = (_carga_i + 1 + randi() % 3) % FRASES.size()
		_carga_frase.text = FRASES[_carga_i]
	_carga_frase.modulate.a = minf(clampf(q / 0.6, 0.0, 1.0), clampf((6.0 - q) / 0.5, 0.0, 1.0))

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
		_carga_f = maxf(_carga_f, f * _carga_parte if f < 1.0 else 1.0)
		_carga_pinta()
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
	for r: String in BRILLAN_SOLOS:
		lista.append(r)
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
			if r in BRILLAN_SOLOS:
				_apaga(res)
		if OS.get_environment("GW_TIEMPOS") != "":
			print("GW carga %d/%d %s %d ms" % [i + 1, n, r.get_file(), Time.get_ticks_msec() - t0])
	if _carga_archivo:
		_carga_archivo.text = "sonidos"
	await _paso("Abriendo el camino", 0.49, 1)
	var t1 := Time.get_ticks_msec()
	print("GW sonidos: %d en %d ms" % [ZarekSonido.lee_todos(), Time.get_ticks_msec() - t1])
	if _carga_archivo:
		_carga_archivo.text = ""

## Escaneos que venían «sin luz» (se veían igual a oscuras: una estatua blanca y la carne encendidas en una sala negra).
const BRILLAN_SOLOS := ["res://greywood/objetos/g_ruina_pickup.glb", "res://greywood/objetos/g_ruina_plymouth.glb", "res://zarek/objetos/s_jamon.glb",
	"res://zarek/objetos/t_angel_reza.glb", "res://zarek/objetos/terr_creepy_lady_bust_statue_scan.glb", "res://zarek/objetos/x_carne_meat.glb"]
func _apaga(esc: PackedScene) -> void:
	var n := esc.instantiate()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(i) as BaseMaterial3D
			if m:
				m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
				m.roughness = 0.75 if not esc.resource_path.contains("carne") else 0.4
	n.free()

func _fin_carga() -> void:
	await _paso("Ya", 1.0)
	if get_tree().process_frame.is_connected(_carga_pinta):
		get_tree().process_frame.disconnect(_carga_pinta)
	if _carga and (autotest or OS.get_environment("GW_FOTOS") != ""):
		_carga.queue_free()
		_carga = null
	if _carga:
		# la vela se acaba: se apaga la llama y, detrás, está la mesa
		var tw := create_tween()
		_carga_frase.visible = false
		_carga_txt.visible = false
		tw.tween_property(_carga_llama, "scale", Vector2(0.3, 0.0), 0.28)
		tw.parallel().tween_property(_carga_halo, "modulate:a", 0.0, 0.3)
		tw.tween_property(_carga.get_child(0), "modulate:a", 0.0, 0.7)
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
	m.shader = GwCalidad.sombreado("res://greywood/desgaste.gdshader")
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
	m.shader = GwCalidad.sombreado(D + "paredes.gdshader")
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
		"piedra_cripta":
			m = _desgaste("Rock064", 1.4, Color(0.62, 0.58, 0.53), {"saturacion": 0.45, "relieve": 1.4,
				"suciedad": 0.8, "humedad": 0.3, "chorreones": 0.5, "musgo": 0.0, "cavidad": 0.7})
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
			m = _pbr("Rust009", 1.2, Color(0.4, 0.42, 0.45), 0.95, 0.25)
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
			# sangre seca pasada con la mano: a trozos, no una cinta lisa
			var sm := ShaderMaterial.new()
			sm.shader = load(D + "sangre_piedra.gdshader")
			sm.set_shader_parameter("ruido", load(D + "texturas/ruido.png"))
			m = sm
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
		# en las cámaras, las columnas y los pedestales son de piedra (la pintura de las molduras de la casa salía verdosa)
		if partes[1] == "Lm2" and clave == "moldura":
			clave = "piedra_cripta"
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
		# los tres recipientes de los pedestales eran botes de chapa hechos con cilindros: relato.gd pone cuencos de verdad
		if String(mi.name) == "muebles_Lm2_metal":
			GwEscaleras.recortar(mi as MeshInstance3D, [AABB(Vector3(-4.2, -7.0, -38.95), Vector3(0.85, 0.5, 0.9)), AABB(Vector3(2.4, -7.0, -38.95), Vector3(0.8, 0.5, 0.9)), AABB(Vector3(-0.95, -7.0, -33.25), Vector3(0.9, 0.5, 0.9))])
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
	if grupo == "casa":
		if ResourceLoader.exists(D + "modelos/cascara.glb") and not "cascara" in OS.get_environment("GW_SIN").split(","):
			_cascara(raiz)
		elif OS.get_environment("GW_RENDIJAS") == "":
			_rendijas(raiz)

## Paredes, suelos y techos de dentro, partidos por la sala a la que miran (tools/greywood/cascara.py): en el plano, las paredes de una planta son una
## sola malla, y mirando a un muro se pintaban también las de detrás. La malla entera se queda solo para dar sombra.
func _cascara(raiz: Node) -> void:
	var q := (load(D + "modelos/cascara.glb") as PackedScene).instantiate()
	var enteras := {}
	for mi: MeshInstance3D in q.find_children("*", "MeshInstance3D", true, false):
		var par := String(mi.name).split("__")
		var de := raiz.find_child(par[0], true, false) as MeshInstance3D
		if de == null or not de.visible or de.material_override == null:
			continue
		enteras[de] = true
		mi.get_parent().remove_child(mi)
		mi.owner = null
		mi.name = "S" + par[1] + "_" + par[0]
		mi.material_override = de.material_override
		mi.layers = de.layers
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := 0                           # de qué salas es (los cantos de una puerta, de las dos)
		for k in par[1].split("_"):
			if k.is_valid_int():
				m |= 1 << int(k)
			elif k == "f":
				m |= 1 << GwSalas.FUERA
		mi.set_meta("salas", m)
		de.add_child(mi)
	q.free()
	for de: MeshInstance3D in enteras:
		if de.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			de.set_meta("capas_enteras", de.layers)
			de.layers = 0
		else:
			de.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

## Los tabiques del plano acaban a diez centímetros del eje de la pared a la que llegan (veinticinco si es de las de fuera): en cada rincón quedaba una
## rendija de arriba abajo, de tres a nueve centímetros, por la que se veía la sala de al lado. Aquí cada tabique llega hasta esa pared.
func _rendijas(raiz: Node) -> void:
	for lv in ["-1", "0", "1", "2"]:
		var mi := raiz.find_child("casa_L%s_%s" % [lv.replace("-", "m"), "muroSot" if lv == "-1" else "muroInt"], true, false) as MeshInstance3D
		if mi == null:
			continue
		var mu: Array = datos["muros"].filter(func(m): return String(m[0]) == lv)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n := 0
		for m in mu:
			var a := Vector2(float(m[1]), float(m[2]))
			var b := Vector2(float(m[3]), float(m[4]))
			for par in [[a, b], [b, a]]:
				var e: Vector2 = par[0]
				var u: Vector2 = (e - (par[1] as Vector2)).normalized()
				var largo := 9.0
				for o in mu:
					if is_same(o, m):
						continue
					var c := Vector2(float(o[1]), float(o[2]))
					var d := Vector2(float(o[3]), float(o[4]))
					var q := Geometry2D.get_closest_point_to_segment(e, c, d) - e
					var l := q.dot(u)
					if q.length() < 0.3 and absf(q.cross(u)) < 0.12 and l > 0.02 and l < largo:
						largo = l
				if largo > 0.3:
					continue
				n += 1
				var g := Vector2(-u.y, u.x) * float(m[5]) * 0.5
				var y0 := float(m[6])
				var y1 := y0 + float(m[7])
				for s: float in [1.0, -1.0]:
					var p := e + g * s - u * 0.01
					var r := e + g * s + u * largo
					var v := [Vector3(p.x, y0, p.y), Vector3(r.x, y0, r.y), Vector3(r.x, y1, r.y), Vector3(p.x, y1, p.y)]
					st.set_normal(Vector3(g.x, 0, g.y).normalized() * s)
					for k in ([0, 1, 2, 0, 2, 3] if s > 0.0 else [0, 2, 1, 0, 3, 2]):
						st.add_vertex(v[k])
		if n == 0:
			continue
		var x := MeshInstance3D.new()
		x.name = "Rendijas"
		x.mesh = st.commit()
		x.material_override = mi.material_override
		x.layers = mi.layers
		x.cast_shadow = mi.cast_shadow
		mi.add_child(x)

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
	m.shader = GwCalidad.sombreado(D + "suelo_mezcla.gdshader")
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
	var fi: Array = GwMundo.FINA
	_caja(Vector3((fi[0] + fi[2]) / 2.0, -0.03, (fi[1] + fi[3]) / 2.0), Vector3(fi[2] - fi[0], 0.06, fi[3] - fi[1]), Basis.IDENTITY, true)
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
	if ZarekJuego.movil():      # bordes sin sierra: en la gráfica de un teléfono cuesta muy poco
		get_viewport().msaa_3d = Viewport.MSAA_2X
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
	pm.shader = GwCalidad.sombreado(D + "post.gdshader")
	post_mat = pm
	# en el teléfono (Vulkan con HDR 2D) la imagen llega en lineal; en opengl3, en sRGB (ver post.gdshader)
	pm.set_shader_parameter("lineal", RenderingServer.get_current_rendering_method() != "gl_compatibility" and get_viewport().use_hdr_2d)
	pm.set_shader_parameter("brillo", 1.06)
	cr.material = pm
	cl.add_child(cr)
	if GwCalidad.movil() and OS.get_environment("GW_POST_VIEJO") == "":
		var ti := GwTinte.new()
		ti.name = "Tinte"
		add_child(ti)
		if ti.monta(pm, env):
			get_viewport().use_hdr_2d = false      # la pantalla, en 8 bits: la mitad de memoria que mover en cada fotograma
			get_viewport().use_debanding = true
			ti.borde = ShaderMaterial.new()
			ti.borde.shader = load(D + "luz/borde.gdshader")
			cr.material = ti.borde
		else:
			ti.queue_free()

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
var alcance: GwAlcance
var salas: GwSalas
var capas: GwCapas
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
		_cielo("brillo", snappedf(lerpf(0.08, 0.75, alba), 0.01))
		cielo_mat.set_shader_parameter("tinte", Color(0.6, 0.7, 0.85).lerp(Color(1.0, 0.86, 0.76), alba))
		_cielo("saturacion", snappedf(lerpf(0.3, 0.75, alba), 0.01))
		_cielo("fuerza_luna", snappedf(lerpf(5.0, 0.4, alba), 0.01))
	if clima:
		clima.para = true

## Escribir en el cielo, aunque sea lo mismo que tenía, obliga al motor a recalcular su reflejo entero (seis caras y sus niveles): se hacía en
## cada fotograma.
var _cielo_v := {}
func _cielo(k: String, v: float) -> void:
	if cielo_mat and absf(float(_cielo_v.get(k, -9.0)) - v) > 0.004:
		_cielo_v[k] = v
		cielo_mat.set_shader_parameter(k, v)

## ¿Hay un papel o una foto a pantalla completa?
func foto_o_nota() -> bool:
	return historia != null and historia.panel.visible or partida != null and partida.foto.escena

## El bosque entero solo fuera (o con una puerta a la calle a mano): ver GwBosque.pon_modo.
func _modo_bosque() -> int:
	var p := player.global_position
	if p.y < -1.2:
		return GwBosque.ABAJO
	if not _dentro or _k_dentro < 0.6 or puertas == null:
		return GwBosque.FUERA
	for d in puertas.puertas:
		if not d.get("exterior", false) or absf(float(d["y0"]) - p.y) > 2.5:
			continue
		for h in d["nodos"]:
			var r: float = p.distance_to((h["piv"] as Node3D).global_position)
			if r < 2.6:
				return GwBosque.FUERA
			if absf(float(h["ang"])) > 0.03 and r < 16.0:      # abierta: si se ve la calle por ella
				if r < 4.5:
					return GwBosque.FUERA
				var c := (h["piv"] as Node3D).global_position + (h["base"] as Basis).x * float(h["ancho"]) * 0.5
				c.y = p.y + 1.3
				if player.camera.is_position_in_frustum(c):
					var q := PhysicsRayQueryParameters3D.create(player.camera.global_position, c, GwOido.CAPA)
					var hit := get_world_3d().direct_space_state.intersect_ray(q)
					if hit.is_empty() or (hit["position"] as Vector3).distance_to(c) < 0.5:
						return GwBosque.FUERA
	return GwBosque.DENTRO

func _miedo_tick(delta: float) -> void:
	if amanece:
		_alba_tick(delta)
	# la luz del cielo, fuera; dentro de la casa casi nada (con transición al cruzar la puerta)
	var cubierto := _dentro and not lbl_sala.text.begins_with("Porche")
	if niebla:
		niebla.fuerza = move_toward(niebla.fuerza, 0.0 if _dentro else 1.0, delta * 1.5)
	var amb_dentro := AMB_DENTRO
	if luz and luz.hay:
		amb_dentro = 0.12      # la luz de dentro está calculada; esto es para lo poco que no la lleva
	elif interior:
		amb_dentro *= interior.ambiente_de(lbl_sala.text.get_slice(" · ", 0))
	_amb = move_toward(_amb, (amb_dentro * (1.0 + 0.9 * alba)) if cubierto else AMB_E * (1.0 + 1.3 * alba), delta * (4.0 if absf(_amb - amb_dentro) > 0.5 else 0.6))
	# dentro, el ojo se acostumbra: la exposición sube y las lámparas y la linterna se ven de verdad
	# y como un ojo de verdad: a oscuras se abre despacio (se van adivinando las cosas) y con luz se cierra deprisa
	var ojo := EXP_FUERA
	if cubierto:
		var de_ojos := player.camera.global_position if player else Vector3.ZERO
		if partida and partida.relato and partida.relato.gesto and partida.relato.gesto.abierto and partida.relato.gesto.atr < 0.35 and not partida.relato.gesto._g.is_empty():
			de_ojos = partida.relato.gesto._g["mira"] + Vector3(0, 0.25, 0)
		var luz := (interior.luz_en(de_ojos) if interior and player else 1.0) + (1.2 if flash and flash.visible else 0.0)
		ojo = EXP_DENTRO * lerpf(1.85 if self.luz and self.luz.hay else 1.45, 0.92, smoothstep(0.0, 1.0, luz / 2.4))
		if partida and partida.relato and partida.relato.gesto and partida.relato.gesto.abierto and partida.relato.gesto.atr < 0.35:      # la cara a un palmo de una mesa debajo de la lámpara
			ojo *= lerpf(1.0, 0.6, smoothstep(1.1, 2.1, luz - (1.2 if flash and flash.visible else 0.0)))
	if partida and partida.relato and partida.relato.gesto and partida.relato.gesto.abierto:
		ojo = minf(ojo, 1.75)          # con las manos en algo hay luz de trabajo: sin esto, la mesa clara salía quemada
	env.tonemap_exposure = move_toward(env.tonemap_exposure, ojo, delta * (0.22 if ojo > env.tonemap_exposure else 1.1))
	if OS.get_environment("GW_FOTOS") != "":
		env.tonemap_exposure = ojo
	if OS.get_environment("GW_FOTOS") != "":
		_amb = amb_dentro if cubierto else AMB_E
	_k_dentro = (1.0 if cubierto else 0.0) if OS.get_environment("GW_FOTOS") != "" else move_toward(_k_dentro, 1.0 if cubierto else 0.0, delta * 0.9)
	var niebla_c := NIEBLA_C.lerp(Color(0.42, 0.39, 0.37), alba).lerp(NIEBLA_DENTRO, _k_dentro)
	env.fog_density = lerpf(0.024, 0.032, _k_dentro)
	# (casi cero, pero nunca cero mientras haya luna: al llegar a cero el motor cambia de sombreado en TODO lo que se ve, y mientras prepara los nuevos la
	# gráfica del teléfono tarda el doble. Pasaba cada vez que Evan cruzaba la puerta)
	env.fog_height_density = lerpf(0.26, 0.0003, _k_dentro)
	env.fog_sun_scatter = lerpf(0.012, 0.0015, _k_dentro)
	var t := Time.get_ticks_msec() / 1000.0
	_vela.visible = not _dentro or (player != null and player.global_position.distance_to(_vela.global_position) < 9.0)
	_vela.light_energy = 1.4 + 0.35 * sin(t * 7.3) + 0.15 * sin(t * 13.1) + (randf() * 0.2 if randf() < 0.1 else 0.0)
	# rayos: un fogonazo doble, la casa se ve un instante y luego el trueno
	_t_rayo -= delta
	if _t_rayo <= 0.0:
		_t_rayo = randf_range(14.0, 34.0) * (1.0 - 0.45 * (clima.fuerza if clima else 0.0))
		if partida and partida.relato and partida.relato.corte and partida.relato.corte.abierto:      # con la cizalla en la cadena se puede esperar al trueno
			_t_rayo = randf_range(9.0, 15.0)
		_rayo = 0.45
		var cerca := randf() < 0.3
		get_tree().create_timer(randf_range(0.35, 0.8) if cerca else randf_range(0.8, 2.6)).timeout.connect(func():
			if cerca and fisica:
				fisica.trueno()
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
			k = destellos()
		luna.light_energy = lerpf(LUNA_E, 4.5, k)
		if luz:
			luz.rayo = k
		env.ambient_light_energy = lerpf(_amb, _amb * (1.5 if cubierto else 3.0), k)
		if atmosfera:
			atmosfera.actualizar(k)
		env.fog_light_color = niebla_c.lerp(Color(0.24, 0.27, 0.32) * lerpf(1.0, 0.15, _k_dentro), k)
		if cielo_mat:
			_cielo("rayo", k)
	else:
		luna.light_energy = LUNA_E * (1.0 + 0.9 * alba)
		if luz:
			luz.rayo = 0.0
		# en las cámaras no hay luna; y en el teléfono, dentro de la casa, la que entra por las ventanas ya va en la luz calculada: su mapa de
		# sombras (la casa entera, dos veces por fotograma) sobra
		var baja := GwCalidad.movil() and luz != null and luz.hay
		if baja:
			luna.light_energy *= 1.0 - _k_dentro
		luna.visible = (player == null or player.global_position.y > -3.6) and (not baja or _k_dentro < 0.98)
		env.ambient_light_energy = _amb
		env.fog_light_color = niebla_c
		if atmosfera:
			atmosfera.actualizar(0.0)
		if cielo_mat:
			_cielo("rayo", 0.0)
	# sin luna (dentro, en el teléfono), tampoco la niebla a ras de suelo ni su resplandor: cada punto se ahorra dos exponenciales. Son otros sombreados,
	# así que se quitan en el mismo fotograma que la luna: un solo cambio y no tres
	if not luna.visible:
		env.fog_height_density = 0.0
		env.fog_sun_scatter = 0.0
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
	var map := {"linterna": [KEY_F], "pausa": [KEY_ESCAPE, KEY_P], "agachar": [KEY_C, KEY_CTRL], "usar": [KEY_E], "lanzar": [KEY_Q], "examinar": [KEY_R], "aliento": [KEY_SPACE], "curar": [KEY_H], "flash": [KEY_V], "extra": [KEY_X], "poner": [KEY_T], "cambiar": [KEY_1], "campanilla": [KEY_G], "cerilla": [KEY_B], "proteger": [KEY_B], "foto": [KEY_N], "empujar": [KEY_Z], "quemar": [KEY_K], "atras": [KEY_Q]}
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
	player.al_compas = true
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
	flash.spot_angle = 35.0
	flash.spot_angle_attenuation = 1.9      # (el motor usa 1/esto como exponente: más alto = borde más blando)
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
	flash_halo.spot_angle = 66.0
	flash_halo.spot_angle_attenuation = 1.7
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
	touch.pinta = GwArte.redondo
	touch.al_tocar = func(a: String):
		if partida:
			partida.boton_tocado(a)
	touch.letra = GwArte.letra()
	touch.icono = GwArte.icono
	touch.buttons = [["linterna", "LUZ", Vector2(-150, -175), 80.0], ["agachar", "AGACHAR", Vector2(-120, -330), 58.0],
		["usar", "USAR", Vector2(-320, -150), 70.0], ["lanzar", "LANZAR", Vector2(-320, -300), 58.0],
		["examinar", "EXAMINAR", Vector2(-470, -300), 58.0], ["aliento", "SUJETAR", Vector2(-320, -300), 74.0],
		["curar", "VENDAR", Vector2(-250, -420), 46.0], ["flash", "FLASH", Vector2(-120, -455), 46.0], 
		["extra", "BLOQUEAR", Vector2(-320, -300), 60.0], ["poner", "PONER", Vector2(-470, -290), 54.0], ["cambiar", "OTRA", Vector2(-370, -430), 44.0],
		["campanilla", "CAMPANILLA", Vector2(-250, -540), 46.0], ["cerilla", "CERILLA", Vector2(-120, -585), 46.0], ["proteger", "PROTEGER", Vector2(-485, -160), 68.0], ["foto", "FOTO", Vector2(-380, -560), 40.0], ["empujar", "EMPUJAR", Vector2(-330, -160), 84.0], ["quemar", "QUEMAR LA MARCA", Vector2(-540, -310), 62.0], ["atras", "MIRAR ATRÁS", Vector2(170, -190), 74.0]]
	add_child(touch)
	touch.set_visible_button("usar", false)
	touch.set_visible_button("lanzar", false)
	touch.set_visible_button("examinar", false)
	for b in ["aliento", "curar", "flash", "extra", "poner", "cambiar", "campanilla", "cerilla", "proteger", "foto", "empujar", "quemar", "atras"]:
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
	lbl_sala.set_anchors_preset(Control.PRESET_TOP_WIDE)
	lbl_sala.offset_top = 20
	lbl_sala.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_sala.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl_sala.add_theme_font_size_override("font_size", 20)
	lbl_sala.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	lbl_sala.add_theme_constant_override("outline_size", 6)
	lbl_sala.add_theme_color_override("font_color", Color(0.75, 0.8, 0.85))
	ui.add_child(lbl_sala)
	# lo que se puede tocar (interruptor, lámpara, el general) y los avisos («la bombilla está fundida»)
	lbl_usar = Label.new()
	lbl_usar.set_anchors_preset(Control.PRESET_CENTER)
	lbl_usar.offset_left = -380
	lbl_usar.offset_right = 380
	lbl_usar.offset_top = 26
	lbl_usar.offset_bottom = 70
	lbl_usar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_usar.add_theme_font_size_override("font_size", 24)
	lbl_usar.add_theme_color_override("font_color", Color(0.95, 0.88, 0.7))
	lbl_usar.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	lbl_usar.add_theme_constant_override("outline_size", 6)
	ui.add_child(lbl_usar)
	if elec:
		var av := Label.new()
		av.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		av.offset_left = -390
		av.offset_right = 390
		av.offset_top = -80
		av.offset_bottom = -26
		av.grow_vertical = Control.GROW_DIRECTION_BEGIN
		av.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av.add_theme_stylebox_override("normal", GwArte.mancha(Vector2(42, 9)))
		av.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		av.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		av.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		av.add_theme_font_size_override("font_size", 23)
		av.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88))
		av.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		av.add_theme_constant_override("outline_size", 6)
		av.modulate.a = 0.0
		# por encima de la rendija del escondite: lo que Evan piensa dentro del armario no se leía
		var cav := CanvasLayer.new()
		cav.layer = 62
		add_child(cav)
		cav.add_child(av)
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
	b.visible = historia == null and not OS.has_feature("greywood")    # con partida, se sale desde la pausa

var orden: GwOrden          # lo que hay puesto y dónde cabe algo (orden.gd)
var cal: GwCalidad          # que vaya fluido (calidad.gd)

var partida: GwPartida
var luz: GwLuz
var musica: GwMusica
var calidad := 0           # ajustes: 0 automática, 1 baja, 2 media, 3 alta
var bloqueos: GwBloqueos
var prueba_viva := false    # en la prueba de la partida, Damian y la madre se mueven solos
var _t_hud := 4.5
var _t_listo := 0
func _process(delta: float) -> void:
	if _t_listo == 0:
		_t_listo = Time.get_ticks_msec()
	if cal:
		cal.tick(delta)
	if partida == null and Input.is_action_just_pressed("linterna"):      # en la partida lo lleva GwLinterna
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
			lbl_fps.text = cal.texto() if cal else "%d FPS" % Engine.get_frames_per_second()
		_dentro = not lbl_sala.text.begins_with("Fuera")
		# la primera vez que entra de verdad: a los pocos segundos la puerta principal se cierra de golpe detrás
		if _t_bienvenida < 0.0 and _dentro and (partida == null or partida.jugando) and not GwLugares.es(donde.get_slice(" · ", 0)) and not lbl_sala.text.begins_with("Porche") and not autotest and OS.get_environment("GW_FOTOS") == "":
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
		bosque.pon_modo(_modo_bosque())
		bosque.actualizar(player.global_position, delta, OS.get_environment("GW_FOTOS") != "")
	if interior and player:
		interior.actualizar(player.global_position, _dentro, delta, OS.get_environment("GW_FOTOS") != "", lbl_sala.text.get_slice(" · ", 0))
		if luz:
			luz.tick()
		if alcance:
			alcance.tick()
	if vida and player:
		vida.tick(player.global_position, player.camera, _dentro, lbl_sala.text.get_slice(" · ", 0), delta)
	var viva := partida == null or partida.activa()
	if damian and player and (not autotest or prueba_viva) and viva and not (partida and partida.explorar):
		damian.tick(delta, _dentro and not GwLugares.es(lbl_sala.text.get_slice(" · ", 0)), lbl_sala.text.get_slice(" · ", 0))
		# correr hace ruido
		_t_ruido -= delta
		if _t_ruido <= 0.0 and player.running and Vector2(player.velocity.x, player.velocity.z).length() > 3.0:
			_t_ruido = 0.5
			damian.oir(player.global_position, 13.0)
	if madre and player and (not autotest or prueba_viva) and viva and not (partida and partida.explorar):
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
	if entidad and player and not primera and not autotest and viva and not (partida and partida.explorar) and not (terror and terror.en_historia()) and (OS.get_environment("GW_FOTOS") == "" or OS.get_environment("GW_ENTIDAD") != ""):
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
						m2.roughness = clampf(b.roughness + 0.35, 0.5, 1.0)
						if b.albedo_texture:      # el motor: grasa y hollín
							m2.albedo_color = Color(0.3, 0.27, 0.23)
						if b.albedo_texture == null:      # la pintura era metal pulido casi negro: de noche, un agujero (el capó y el hueco del motor no se veían)
							m2.metallic = 0.1
							var o := m2.albedo_color
							var su := 0.09 if o.get_luminance() < 0.1 else 0.0
							o = o * Color(0.6, 0.6, 0.62)
							m2.albedo_color = Color(maxf(o.r, su * 0.95 + o.r * 0.6), maxf(o.g, su + o.g * 0.6), maxf(o.b, su * 0.97 + o.b * 0.6), o.a)
							m2.roughness = 0.72
						g.set_surface_override_material(i, m2)
	for c in ex.get("choques", []):
		_caja(Vector3(float(c[0]), float(c[1]), float(c[2])), Vector3(float(c[3]), float(c[4]), float(c[5])), Basis(Vector3.UP, float(c[6])))

## Lo que hay delante a mano (interruptores, lámparas, puertas, objetos, notas, escondites): gana lo más cercano y
## más de frente; USAR (E o el botón) lo hace.
func _interactuar() -> void:
	# mirar qué hay a mano es de lo que más cuesta: uno de cada tres fotogramas, salvo si se toca algo
	if Engine.get_process_frames() % 3 != 0 and not autotest and not (fisica and fisica.llevado) and not (partida and partida.relato.ocupado()) and not Input.is_action_just_pressed("usar"):
		return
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
			if par[1] == null or (par[0] == "t" and partida and partida.aparte()):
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
	var corto := t.get_slice(" ", 0) if not t.begins_with("¡") else GwPartida._dos_lineas(t)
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
	if t == "" or partida and partida.mision and partida.mision.oculta:      # en plena escena no se lee nada
		return
	if elec:
		elec.aviso(t)
	else:
		print("AVISO ", t)

## Con los destellos fuertes quitados en los ajustes, rayos y flash van a un tercio.
func destellos() -> float:
	return 1.0 if partida == null or partida.ajustes == null or bool(partida.ajustes.v["destellos"]) else 0.35

## El flash de la cámara de Abel: un destello blanco un instante.
func flash_camara() -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(0.9, 0.95, 1.0)
	l.light_energy = 14.0 * destellos()
	l.omni_range = 9.0
	l.light_cull_mask = 0xFFFFF & ~(1 << 19)      # las manos, a un palmo, se quemaban de blanco
	player.camera.add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.35)
	tw.tween_callback(l.queue_free)

const FLASH_E := 11.5
const HALO_E := 1.6
const REBOTE_E := 0.38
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
	var ge: GwGesto = partida.relato.gesto if partida and partida.relato else null
	if ge and ge.abierto and ge.atr < 0.35 and not ge._g.is_empty():         # las manos en algo: la luz está a dos palmos de ello
		k = clampf(pow(flash.global_position.distance_to(ge._g["mira"]) / 5.0, 1.15) * 0.72, 0.035 if ge.apoyada else 0.075, 1.0)
		if interior and _dentro:                             # con la lámpara dada, la linterna sobra
			k *= lerpf(1.0, 0.25, clampf(interior.luz_en(ge._g["mira"] + Vector3(0, 0.25, 0)) / 1.8, 0.0, 1.0))
	var f := (1.0 if _dentro else FLASH_FUERA) * linterna_k * (partida.relato.miedo.linterna_k() if partida and partida.relato.miedo else 1.0) * (evan.mano.linterna if evan else 1.0) * (1.0 - 0.62 * amarilla) * (partida.relato.luz_pilas() if partida else 1.0)
	if fisica:
		f *= lerpf(1.0, 0.1, fisica.aparta)      # con algo en la mano, delante de los ojos: la luz va a ello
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
	if OS.get_environment("VER_FLASH") != "" and ge and ge.abierto and Engine.get_process_frames() % 40 == 0:
		var haz: Vector3 = ge._g["mira"]
		print("FLASH ", ge._g.get("id"), " k ", k, " f ", f, " pos ", flash.global_position, " mira ", haz, " desvio ", rad_to_deg(dir.angle_to(haz - flash.global_position)), " d_haz ", _d_haz, " pegada ", evan.mano.pegada if evan else 0)
	var de_cerca := ge != null and ge.abierto and not ge._g.is_empty()
	flash_halo.light_energy = HALO_E * ((0.35 + 0.65 * k) if not de_cerca else 0.16) * f
	# el rebote sale de donde da el haz: cerca de una pared es fuerte y pequeño; lejos, reparte por toda la sala
	var p := o + dir * maxf(0.3, minf(_d_haz, 7.0) - 0.7)
	if not hit.is_empty() and d < 7.7:
		p = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.7
	flash_rebote.global_position = p if foto else flash_rebote.global_position.lerp(p, 0.2)
	flash_rebote.light_energy = REBOTE_E * f * (1.0 if _dentro else 0.35) * clampf(1.25 - _d_haz * 0.06, 0.4, 1.0) * (0.6 if de_cerca else 1.0)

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
			pass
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
	musica = GwMusica.new()
	musica.name = "Musica"
	add_child(musica)
	musica.construir(self)
	partida = GwPartida.new()
	partida.name = "Partida"
	add_child(partida)
	partida.construir(self)
	if damian:
		damian.partida = partida
	if madre:
		madre.partida = partida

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

var _foto_escena := 0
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
