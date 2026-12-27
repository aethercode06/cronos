class_name GwAjustes
extends Node
## Los ajustes de GREYWOOD: controles (sensibilidad, botones, zurdos, vibración), imagen (brillo, calidad, destellos), sonido
## (volumen, música, subtítulos de lo que se oye) y letra. Se abren desde la portada y desde la pausa, y se guardan en «gw_aj».
## Aquí viven también los subtítulos de sonidos y la calidad gráfica.
const CLAVE := "gw_aj"
const BASE := {"pasos": true, "sens": 1.0, "invertir": false, "zurdo": false, "botones": 1.0, "vibra": true, "vib_k": 1.0, "brillo": 1.0, "calidad": 0, "destellos": true, "fps": true,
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
## Automática: el juego sube y baja solo la resolución y las sombras (greywood._rendimiento). Las otras fijan el techo.
func _calidad() -> void:
	var q := int(v["calidad"])
	juego.calidad = q
	if not ZarekJuego.movil():
		return
	juego._fps[3] = 0.0      # que vuelva a medir la pantalla
	var i: GwInterior = juego.interior
	match q:
		1:
			juego._calidad_sombra(0)
			if i:
				i.max_luces = 3
				i.max_focos = 0
		2:
			juego._calidad_sombra(1)
			if i:
				i.max_luces = 4
				i.max_focos = 1
		3:
			juego._calidad_sombra(2)
			if i:
				i.max_luces = 6
				i.max_focos = 3
		_:
			juego._calidad_sombra(2)
			if i:
				i.max_luces = 5
				i.max_focos = 3
	# el bosque se dibuja más lejos o más cerca
	get_viewport().mesh_lod_threshold = [1.5, 4.0, 2.0, 1.0][q]

# ================================================================================================== el menú
func abrir(volver: Callable) -> void:
	_volver = volver
	partida._menu_nuevo("AJUSTES", "", "", 0.78)
	partida._boton("CONTROLES", _controles)
	partida._boton("IMAGEN", _imagen)
	partida._boton("SONIDO Y TEXTO", _sonido)
	partida._boton("LOGROS", _logros, "%d de %d" % [juego.partida.logros.cuantos(), GwLogros.LISTA.size()])
	partida._boton("CRÉDITOS", _creditos)
	partida._boton("ATRÁS", func(): _volver.call())

func _pagina(t: String, filas: Array) -> void:
	partida._menu_nuevo(t, "", "", 0.6 if t == "IMAGEN" else 0.78)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 10)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	partida._col.add_child(g)
	for f in filas:
		var b: Button = partida._boton(String(f[0]), func():
			(f[1] as Callable).call()
			aplicar()
			partida._vibra(70, 0.9)
			_pagina_de(t))
		b.get_parent().remove_child(b)
		g.add_child(b)
	partida._boton("ATRÁS", func(): abrir(_volver))

func _pagina_de(t: String) -> void:
	match t:
		"CONTROLES": _controles()
		"IMAGEN": _imagen()
		_: _sonido()

func _rueda(k: String, l: Array) -> void:
	var i := 0
	for x in l.size():
		if is_equal_approx(float(l[x]), float(v[k])):
			i = x + 1
	v[k] = l[i % l.size()]

func _no(k: String) -> void:
	v[k] = not bool(v[k])

func _vibra_cambia() -> void:      # fuerte → suave → no
	if not v["vibra"]:
		v["vibra"] = true
		v["vib_k"] = 1.0
	elif float(v["vib_k"]) > 0.8:
		v["vib_k"] = 0.55
	else:
		v["vibra"] = false

func _si(k: String) -> String:
	return "SÍ" if v[k] else "NO"

func _controles() -> void:
	_pagina("CONTROLES", [
		["CÁMARA: %d %%" % int(round(float(v["sens"]) * 100.0)), _rueda.bind("sens", [0.6, 0.8, 1.0, 1.2, 1.4, 1.7, 2.0])],
		["ARRIBA Y ABAJO AL REVÉS: %s" % _si("invertir"), _no.bind("invertir")],
		["BOTONES: %s" % {0.85: "PEQUEÑOS", 1.0: "NORMALES", 1.2: "GRANDES"}.get(float(v["botones"]), "NORMALES"), _rueda.bind("botones", [0.85, 1.0, 1.2])],
		["PARA ZURDOS: %s" % _si("zurdo"), _no.bind("zurdo")],
		["VIBRACIÓN: %s" % ("NO" if not v["vibra"] else ("FUERTE" if float(v["vib_k"]) > 0.8 else "SUAVE")), _vibra_cambia],
		["PASOS EN EL BORDE: %s" % _si("pasos"), _no.bind("pasos")],
		["MARCA DEL CAMINO: %s" % ["SIEMPRE", "SI ME PIERDO", "NUNCA"][int(v["guia"])], func(): v["guia"] = (int(v["guia"]) + 1) % 3],
		["SOLTARSE: %s" % ("MANTENER PULSADO" if v["mantener"] else "TOCAR DEPRISA"), _no.bind("mantener")],
	])

func _imagen() -> void:
	_pagina("IMAGEN", [
		["BRILLO: %d %%" % int(round(float(v["brillo"]) * 100.0)), _rueda.bind("brillo", [0.85, 1.0, 1.15, 1.3, 1.5])],
		["CALIDAD: %s" % CALIDAD[int(v["calidad"])], func(): v["calidad"] = (int(v["calidad"]) + 1) % 4],
		["DESTELLOS FUERTES: %s" % _si("destellos"), _no.bind("destellos")],
		["FOTOGRAMAS A LA VISTA: %s" % _si("fps"), _no.bind("fps")],
	])

func _sonido() -> void:
	_pagina("SONIDO Y TEXTO", [
		["VOLUMEN: %d %%" % int(round(float(v["vol"]) * 100.0)), _rueda.bind("vol", [0.25, 0.5, 0.75, 1.0])],
		["MÚSICA: %s" % ("NO" if float(v["musica"]) == 0.0 else "%d %%" % int(round(float(v["musica"]) * 100.0))), _rueda.bind("musica", [0.0, 0.35, 0.7, 1.0])],
		["ESCRIBIR LOS SONIDOS: %s" % _si("subt"), _no.bind("subt")],
		["LETRA: %s" % {1.0: "NORMAL", 1.2: "GRANDE", 1.4: "MUY GRANDE"}.get(float(v["letra"]), "NORMAL"), _rueda.bind("letra", [1.0, 1.2, 1.4])],
	])

func _lista_menu(t: String) -> VBoxContainer:
	partida._menu_nuevo(t, "", "", 0.85)
	var s := ScrollContainer.new()
	s.custom_minimum_size = Vector2(820, minf(430.0, get_viewport().get_visible_rect().size.y - 230.0))
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	partida._col.add_child(s)
	var c := VBoxContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation", 6)
	s.add_child(c)
	partida._boton("ATRÁS", func(): abrir(_volver))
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

func _logros() -> void:
	var c := _lista_menu("LOGROS")
	for id in GwLogros.LISTA:
		var q: Array = GwLogros.LISTA[id]
		var si: bool = partida.logros.tiene(id)
		_linea(c, ("✓ " if si else "· ") + (String(q[0]) if si or not q[2] else "???"), 31, GwPartida.TINTA if si else Color(0.55, 0.53, 0.48))
		_linea(c, String(q[1]) if si or not q[2] else "Todavía no.", 26, Color(0.7, 0.66, 0.57) if si else Color(0.52, 0.5, 0.45), true)

func _creditos() -> void:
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
