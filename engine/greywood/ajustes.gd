class_name GwAjustes
extends Node
## Los ajustes de GREYWOOD: controles (sensibilidad, botones, zurdos, vibración), imagen (brillo, calidad, destellos), sonido
## (volumen, música, subtítulos de lo que se oye) y letra. Se abren desde la portada y desde la pausa, y se guardan en «gw_aj».
## Aquí viven también los subtítulos de sonidos y la calidad gráfica.
const CLAVE := "gw_aj"
const BASE := {"pasos": true, "sens": 1.0, "invertir": false, "zurdo": false, "botones": 1.0, "vibra": true, "vib_k": 1.0, "brillo": 1.0, "calidad": 0, "fluidez": 0, "destellos": true, "fps": true,
	"vol": 1.0, "musica": 1.0, "subt": false, "letra": 1.0, "mantener": false, "guia": 1}
const CALIDAD := ["AUTOMÁTICA", "BAJA", "MEDIA", "ALTA"]

var juego: Node3D
var partida: GwPartida
var v := {}
var _volver := Callable()

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	process_mode = Node.PROCESS_MODE_ALWAYS
	v = BASE.duplicate()
	v["sens"] = float(Aether.save.get_value("zarek_sens", 1.0))
	v["vibra"] = bool(Aether.save.get_value("gw_vibra", true))
	var g: Dictionary = Aether.save.get_value(CLAVE, {})
	for k in g:
		if v.has(k):
			v[k] = g[k]
	_subt_ui()
	aplicar()

func aplicar() -> void:
	juego.player.sens_mult = float(v["sens"])
	juego.player.invertir_y = bool(v["invertir"])
	partida.vibracion = bool(v["vibra"])
	partida.vib_k = float(v["vib_k"])
	if partida.mision:
		partida.mision.guia = int(v["guia"])
	if juego.post_mat:
		juego.post_mat.set_shader_parameter("brillo", 1.06 * float(v["brillo"]))
	juego.lbl_fps.visible = bool(v["fps"])
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, float(v["vol"]))))
	if juego.musica:
		juego.musica.vol = float(v["musica"])
	var to: AetherTouchFP = juego.touch
	if to.zurdo != bool(v["zurdo"]) or not is_equal_approx(to.escala, float(v["botones"])):
		to.zurdo = bool(v["zurdo"])
		to.escala = float(v["botones"])
		to.rehacer()
	for l in [juego.elec.lbl if juego.elec else null, juego.lbl_usar, juego.lbl_sala, partida._lbl_obj, partida._lbl_guia, _sub] + (partida.mision.letras() if partida.mision else []):
		if l:
			if not l.has_meta("letra"):
				l.set_meta("letra", l.get_theme_font_size("font_size"))
			l.add_theme_font_size_override("font_size", int(round(float(l.get_meta("letra")) * float(v["letra"]))))
	_calidad()
	if not partida.prueba:
		Aether.save.set_value(CLAVE, v)
		Aether.save.set_value("zarek_sens", v["sens"])

# ================================================================================================== calidad
## Automática: el juego sube y baja solo la resolución y las sombras (calidad.gd). Las otras fijan el techo.
func _calidad() -> void:
	var q := int(v["calidad"])
	juego.calidad = q
	if not ZarekJuego.movil():
		return
	if juego.interior:
		juego.interior.max_luces = [5, 3, 4, 6][q]
	if juego.cal:
		juego.cal.elige(q)

# ================================================================================================== el menú
## Una sola pantalla: a la izquierda las secciones; a la derecha, lo que hay en cada una, con todo a la vista (los números se
## arrastran, lo demás se elige tocándolo). No hay que ir pasando valores a ciegas ni entrar y salir de páginas.
const SECCIONES := [["CONTROLES", "Controles"], ["IMAGEN", "Imagen"], ["SONIDO", "Sonido y texto"], ["LOGROS", "Logros"], ["CRÉDITOS", "Créditos"]]
var seccion := ""
var _lado: Control              # lo de la derecha
var _bot := {}
var _raya: TextureRect
var _fondo_im: Control

func abrir(volver: Callable, cual := "CONTROLES") -> void:
	_volver = volver
	partida._menu_nuevo("AJUSTES", "", "", 0.70)
	var m: Control = partida.menu
	var la := m.get_child(1) as Control
	la.anchor_right = 2.3
	_bot = {}
	for q in SECCIONES:
		var b: Button = partida._boton(String(q[1]).to_upper(), func(): _pon(q[0]))
		b.custom_minimum_size = Vector2(270, 56)
		_bot[q[0]] = b
	partida._boton("ATRÁS", _atras)
	_raya = GwArte.pinta("trazo_1", Color(0.70, 0.10, 0.07), m)
	_raya.size = Vector2(20, 30)
	_raya.modulate.a = 0.0
	_lado = Control.new()
	_lado.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lado.offset_left = 452
	_lado.offset_right = -64
	_lado.offset_top = 40
	_lado.offset_bottom = -30
	_lado.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(_lado)
	_fondo_im = m
	seccion = ""
	_pon(cual)

## Cierra los menús y mide desde la vista de Evan, con el juego en marcha.
func _mide() -> void:
	(func():
		partida._seguir()
		await get_tree().create_timer(0.5).timeout
		juego.cal.medir()).call_deferred()

func _atras() -> void:
	seccion = ""
	_volver.call()

func _hay() -> bool:
	return partida.menu != null and _lado != null and is_instance_valid(_lado) and _lado.is_inside_tree() and not _lado.is_queued_for_deletion() and _fondo_im == partida.menu

func _pon(s: String) -> void:
	if s == seccion:
		return
	seccion = s
	for c in _lado.get_children():
		c.queue_free()
	# en Imagen se deja ver la mesa de detrás: es lo que cambia al mover el brillo
	partida.menu.get_child(0).color.a = 0.12 if s == "IMAGEN" else 0.50
	partida.menu.get_child(1).modulate.a = 0.80 if s == "IMAGEN" else 0.93
	_raya_a(s)
	match s:
		"CONTROLES":
			_filas([
				["Velocidad de la cámara", _desliza("sens", 0.4, 2.0, 0.05)],
				["Arriba y abajo", _elige("invertir", [[false, "normal"], [true, "al revés"]])],
				["Botones", _elige("botones", [[0.85, "pequeños"], [1.0, "normales"], [1.2, "grandes"]])],
				["Mando", _elige("zurdo", [[false, "diestro"], [true, "zurdo"]])],
				["Vibración", _elige_f([["fuerte", v["vibra"] and float(v["vib_k"]) > 0.8, func(): v["vibra"] = true; v["vib_k"] = 1.0],
					["suave", v["vibra"] and float(v["vib_k"]) <= 0.8, func(): v["vibra"] = true; v["vib_k"] = 0.55],
					["no", not v["vibra"], func(): v["vibra"] = false]])],
				["Pasos en el borde", _elige("pasos", [[true, "sí"], [false, "no"]]), "Por dónde viene Damian"],
				["Marca del camino", _elige("guia", [[0, "siempre"], [1, "si me pierdo"], [2, "nunca"]])],
				["Para soltarse", _elige("mantener", [[false, "tocar deprisa"], [true, "mantener"]])],
			])
		"IMAGEN":
			_filas([
				["Brillo", _desliza("brillo", 0.7, 1.6, 0.05), "Lo justo para adivinar las sillas del fondo"],
				["Calidad", _elige("calidad", [[0, "automática"], [1, "baja"], [2, "media"], [3, "alta"]])],
				["Fluidez", _elige("fluidez", [[0, "automática"], [60, "60"], [120, "120"]]), "A 120 solo donde tu teléfono llega; si no, 60 fijos sin bajar la imagen"],
				["Destellos fuertes", _elige("destellos", [[true, "sí"], [false, "no"]]), "Relámpagos y luces que parpadean"],
				["Fotogramas a la vista", _elige("fps", [[true, "sí"], [false, "no"]])],
				["Medir la velocidad", _elige_f([["empezar", false, _mide]]), "Medio minuto, donde estés. Al acabar, haz una captura"],
			])
		"SONIDO":
			_filas([
				["Volumen", _desliza("vol", 0.0, 1.0, 0.05)],
				["Música", _desliza("musica", 0.0, 1.0, 0.05)],
				["Escribir los sonidos", _elige("subt", [[true, "sí"], [false, "no"]]), "Lo que se oye, escrito, y de qué lado viene"],
				["Letra", _elige("letra", [[0.85, "pequeña"], [1.0, "normal"], [1.3, "grande"], [1.6, "muy grande"]])],
			])
		"LOGROS":
			_pon_logros()
		_:
			_pon_creditos()

## La pincelada roja salta a la sección elegida.
func _raya_a(s: String) -> void:
	for k in _bot:
		(_bot[k] as Button).add_theme_color_override("font_color", Color(1.0, 0.95, 0.85) if k == s else GwArte.APAGADO)
	await get_tree().process_frame
	await get_tree().process_frame
	if not _hay() or seccion != s:
		return
	var b: Button = _bot[s]
	var an := GwArte.letra().get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x + 34.0
	var p := Vector2(partida._col.position.x - 10.0, partida._col.position.y + b.position.y + b.size.y - 22.0)
	if _raya.modulate.a < 0.5:
		_raya.position = p
		_raya.size = Vector2(0.0, 24)
		_raya.modulate.a = 1.0
	var w := GwArte._tw(_raya).set_parallel()
	w.tween_property(_raya, "position", p, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	w.tween_property(_raya, "size", Vector2(an, 24), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## [nombre, mando, qué es]
func _filas(l: Array) -> void:
	var c := VBoxContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_theme_constant_override("separation", 3 if l.size() > 6 else 20)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lado.add_child(c)
	for f in l:
		var h := HBoxContainer.new()
		h.custom_minimum_size.y = 62
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_theme_constant_override("separation", 16)
		c.add_child(h)
		var n := VBoxContainer.new()
		n.custom_minimum_size.x = 300
		n.alignment = BoxContainer.ALIGNMENT_CENTER
		n.add_theme_constant_override("separation", -6)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(n)
		var t := partida._etiqueta(29, GwArte.HUESO)
		t.text = f[0]
		n.add_child(t)
		if f.size() > 2:
			var d := partida._etiqueta(23, GwArte.APAGADO)
			d.add_theme_font_override("font", GwArte.mano())
			d.text = f[2]
			d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			n.add_child(d)
		var m: Control = f[1]
		m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(m)
	if not partida.prueba or partida.viva_en_prueba:
		GwArte.entra(c.get_children(), 0.03)

func _desliza(k: String, de: float, a: float, paso: float) -> Control:
	var d := GwDeslizador.crea(de, a, paso, float(v[k]), func(x: float): return str(int(round(x * 100.0))))
	d.custom_minimum_size = Vector2(300, 60)
	d.set_meta("clave", k)
	d.cambia.connect(func(x: float):
		v[k] = x
		aplicar()
		partida._vibra(18, 0.5))
	return d

func _igual(x: Variant, y: Variant) -> bool:
	return bool(x) == bool(y) if x is bool or y is bool else is_equal_approx(float(x), float(y))

func _elige(k: String, l: Array) -> Control:
	var e := _elige_f(l.map(func(q): return [q[1], _igual(v[k], q[0]), func(): v[k] = q[0]]))
	e.set_meta("clave", k)
	return e

## Las opciones, todas a la vista; la elegida, subrayada en rojo. [palabra, elegida, qué hace]
func _elige_f(l: Array) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rayas: Array = []
	for i in l.size():
		var b := Button.new()
		b.text = l[i][0]
		for e in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			var s := StyleBoxEmpty.new()
			s.content_margin_left = 13
			s.content_margin_right = 13
			b.add_theme_stylebox_override(e, s)
		b.custom_minimum_size = Vector2(74, 60)
		b.add_theme_font_size_override("font_size", 28)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
		b.add_theme_constant_override("outline_size", 5)
		var r := GwArte.pinta("trazo_%d" % (i % 4), Color(0.72, 0.10, 0.07), b)
		r.show_behind_parent = true
		r.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		r.offset_top = -25
		r.offset_bottom = -3
		rayas.append([b, r])
		var marca := func(cual: int, ya: bool):
			for j in rayas.size():
				var si := j == cual
				for e in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
					(rayas[j][0] as Button).add_theme_color_override(e, Color(1.0, 0.95, 0.85) if si else Color(0.60, 0.56, 0.48))
				var q: TextureRect = rayas[j][1]
				if ya:
					q.anchor_right = 1.0 if si else 0.0
					q.visible = si
				elif si:
					q.visible = true
					q.anchor_right = 0.0
					GwArte._tw(q).tween_property(q, "anchor_right", 1.0, 0.2).set_trans(Tween.TRANS_SINE)
				else:
					q.visible = false
		b.pressed.connect(func():
			(l[i][2] as Callable).call()
			marca.call(i, false)
			aplicar()
			partida._vibra(70, 0.9)
			ZarekSonido.en(juego, "interruptor", juego.player.camera.global_position, -18.0, 4.0, 1.1))
		h.add_child(b)
		if i == l.size() - 1:
			var ele := 0
			for j in l.size():
				if l[j][1]:
					ele = j
			marca.call(ele, true)
	return h

func _lista_menu(t: String, sub := "") -> VBoxContainer:
	var s := ScrollContainer.new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.offset_top = 18
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.set_meta("lista", t)
	_lado.add_child(s)
	var c := VBoxContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation", 5)
	s.add_child(c)
	if sub != "":
		_linea(c, sub, 31, Color(0.78, 0.18, 0.13), true)
	return c

func _linea(c: Control, t: String, tam: int, col: Color, a_mano := false) -> void:
	var l := partida._etiqueta(tam, col)
	if a_mano:
		l.add_theme_font_override("font", GwArte.mano())
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	c.add_child(l)

func _logros() -> void: abrir(_volver, "LOGROS")
func _creditos() -> void: abrir(_volver, "CRÉDITOS")
func _controles() -> void: abrir(_volver, "CONTROLES")

func _pon_logros() -> void:
	var c := _lista_menu("LOGROS", "%d de %d" % [juego.partida.logros.cuantos(), GwLogros.LISTA.size()])
	for id in GwLogros.LISTA:
		var q: Array = GwLogros.LISTA[id]
		var si: bool = partida.logros.tiene(id)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 18)
		h.mouse_filter = Control.MOUSE_FILTER_PASS
		c.add_child(h)
		var m := GwArte.pinta("aro_%d" % (hash(id) % 4), Color(0.72, 0.12, 0.08) if si else Color(0.42, 0.39, 0.34, 0.6), h)
		m.custom_minimum_size = Vector2(44, 44)
		m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if si:
			var dd := GwArte.pinta("aguada", Color(0.72, 0.12, 0.08), m)
			dd.set_anchors_preset(Control.PRESET_FULL_RECT)
			dd.offset_left = 9
			dd.offset_top = 9
			dd.offset_right = -9
			dd.offset_bottom = -9
		var t := VBoxContainer.new()
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_theme_constant_override("separation", -4)
		t.mouse_filter = Control.MOUSE_FILTER_PASS
		h.add_child(t)
		_linea(t, String(q[0]) if si or not q[2] else "???", 30, GwPartida.TINTA if si else Color(0.55, 0.53, 0.48))
		_linea(t, String(q[1]) if si or not q[2] else "Todavía no.", 25, Color(0.7, 0.66, 0.57) if si else Color(0.52, 0.5, 0.45), true)

func _pon_creditos() -> void:
	var c := _lista_menu("CRÉDITOS")
	var f := FileAccess.open("res://greywood/creditos.json", FileAccess.READ)
	if f == null:
		return
	for l: String in JSON.parse_string(f.get_as_text()):
		if l.begins_with("# "):
			_linea(c, l.substr(2), 32, GwPartida.TINTA)
		else:
			_linea(c, l, 23, Color(0.7, 0.67, 0.6))

# ================================================================================================== escribir los sonidos
## Para quien juega sin sonido o no oye bien: lo que importa, escrito, con una flecha hacia donde suena.
const QUE_SUENA := {"damian_paso": "pasos pesados", "damian_resp": "respira", "damian_gruñe": "gruñe", "damian_rugido": "ruge", "damian_olfatea": "olfatea", "damian_risa": "se ríe",
	"madre_gime": "un gemido", "gw_campanilla": "una campanilla", "gw_campanilla_sola": "una campanilla", "portazo": "un portazo", "puerta_crujido": "cruje una puerta", "puerta_abrir": "se abre una puerta",
	"puerta_cerrar": "se cierra una puerta", "pomo": "un pomo que gira", "pomo_cerrado": "un pomo que no cede", "golpes": "golpes", "golpe_madera": "golpes en madera", "carne": "corta carne", "cadenas": "cadenas",
	"gw_clic": "tres toques en la radio", "estatica": "la radio", "gw_arrastre": "algo se arrastra", "gw_motosierra": "una motosierra", "gw_motosierra_arranca": "una motosierra", "gw_motosierra_acelera": "la motosierra acelera",
	"grito": "un grito", "victima_grito": "un grito", "rotura_vidrio": "un cristal roto", "madera_rota": "madera que se parte", "cepo_salta": "salta un cepo", "campana": "una campana", "interruptor": "un interruptor",
	"telefono": "un teléfono", "gw_loza": "platos", "gw_rama": "una rama", "gw_triciclo": "un triciclo", "gw_timbre": "un timbre", "gw_pelota": "una pelota", "aliento": "un aliento"}
var _sub: Label
var _t_sub := 0.0
var _lineas: Array = []        # [texto, segundos]
func _subt_ui() -> void:
	_sub = partida._etiqueta(18, Color(0.86, 0.84, 0.76))
	_sub.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_sub.offset_left = -400
	_sub.offset_right = 400
	_sub.offset_top = -168
	_sub.offset_bottom = -104
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	partida.capa.add_child(_sub)
	ZarekSonido.oyente = _oye

func _exit_tree() -> void:
	ZarekSonido.oyente = Callable()
	AudioServer.set_bus_volume_db(0, 0.0)

func _oye(nombre: String, pos: Vector3, db: float, alcance: float) -> void:
	if juego.fisica and partida.jugando:
		juego.fisica.al_sonar(nombre, pos, db)
	if not bool(v["subt"]) or not partida.jugando or not QUE_SUENA.has(nombre):
		return
	var cam: Camera3D = juego.player.camera
	var d := pos - cam.global_position
	var l := d.length()
	if l > alcance * 0.6 or db < -13.0 and l > 5.0 or nombre in ["interruptor", "pomo", "puerta_cerrar", "gw_loza"] and l < 1.6:
		return
	var q := cam.global_basis.inverse() * d
	var fl := ""
	if l > 1.2:
		if absf(d.y) > 2.2 and absf(d.y) > Vector2(d.x, d.z).length() * 0.6:
			fl = "▲" if d.y > 0.0 else "▼"
		elif q.x < -absf(q.z) * 0.7:
			fl = "◄"
		elif q.x > absf(q.z) * 0.7:
			fl = "►"
		elif q.z > 0.0:
			fl = "↓"
	var t := String(QUE_SUENA[nombre]) + (", lejos" if l > 12.0 else "")
	t = "[" + ((fl + " ") if fl in ["◄", "▲", "▼", "↓"] else "") + t + ((" " + fl) if fl == "►" else "") + "]"
	for x in _lineas:
		if x[0] == t:
			x[1] = 1.8
			return
	_lineas.append([t, 2.4])
	if _lineas.size() > 2:
		_lineas.pop_front()

func _process(delta: float) -> void:
	if get_tree().paused or _sub == null:
		return
	for i in range(_lineas.size() - 1, -1, -1):
		_lineas[i][1] = float(_lineas[i][1]) - delta
		if float(_lineas[i][1]) <= 0.0:
			_lineas.remove_at(i)
	_sub.text = "\n".join(PackedStringArray(_lineas.map(func(x): return x[0])))
