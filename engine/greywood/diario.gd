extends CanvasLayer
class_name GwDiario
## El diario de Evan (botón DIARIO, tecla TAB): para que nunca te sientas perdido. Para el juego mientras se mira.
## - MISIÓN: qué hay que hacer ahora y por qué, lo que ya está hecho y las pistas que ya se le han ocurrido;
## - MAPA: se dibuja solo al pisar las salas, planta por planta, con las puertas cerradas en rojo y, cuando Evan ya
##   ha caído en la cuenta, la sala a la que hay que ir;
## - NOTAS: todo lo leído;  - TRAMPAS: lo que se te ha ocurrido (o te han enseñado), dibujado, con la pieza que falta;
## - COSAS: lo que llevas y para qué sirve.
## Las pistas: si un paso se atasca, Evan piensa en voz baja una; si sigue atascado, otra que ya lo dice claro.

const PLANTAS := [["2", "3.ª planta"], ["1", "2.ª planta"], ["0", "1.ª planta"], ["-1", "Sótano"], ["-2", "Cámaras"], ["ext", "Bosque"]]
const CORTO := {"Vestíbulo y escalera principal": "Vestíbulo", "Pasillo de la segunda planta": "Pasillo", "Pasillo de la tercera planta": "Pasillo", "Antigua habitación de Damian": "Cuarto de Damian",
	"Habitación cerrada de la torre": "Torre", "Dormitorio de invitados": "Dormitorio de invitados", "Habitación de los padres": "Cuarto de los padres", "Cámara central del sello": "El sello",
	"Galería de las guardianas": "Galería", "Cámara de las ofrendas": "Ofrendas", "Cámara de los nombres": "Nombres", "Túnel de las guardianas": "Túnel", "Zona de mantenimiento": "Mantenimiento",
	"Zona de contención": "Contención", "Taller de Damian": "Taller", "Acceso al sótano": "Bajada", "Baño de los padres": "Baño", "Pasillo del sótano": "Pasillo", "Escalera antigua": "Escalera", "Pasadizo oculto": "Pasadizo"}

## Los pasos, con su porqué y sus pistas, los lleva relato.gd (PASOS).
const PARA_QUE := {"fusible de 10": "para el cuadro del sótano", "fusible de 15": "para el cuadro del sótano", "cámara de Abel": "guarda pruebas; el flash ciega a Damian y echa a la madre",
	"llave del cobertizo": "abre el cobertizo de Damian, al este de la casa", "llave de la torre": "abre la torre, en la tercera planta", "zapato de Inés": "es suyo. Se lo voy a devolver", "anillo de Tomás": "era para Nora. El domingo"}

var juego: Node3D
var partida: GwPartida
var abierto := false
var visitadas := {}         # "lv|sala" -> true
var paso := ""
var t_paso := 0.0
var pistas := {}            # paso -> cuántas se le han ocurrido (0-2)
var pestana := "mision"
var planta := "0"
var nota := ""
var _raiz: Control
var _cuerpo: Control
var _mapa: Control
var _t := 0.0
var _t_rev := 0.0
var _boton: Button

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	layer = 65
	process_mode = Node.PROCESS_MODE_ALWAYS
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	_raiz.visible = false
	add_child(_raiz)
	_boton = Button.new()
	_boton.text = "DIARIO"
	_boton.add_theme_font_size_override("font_size", 27)
	for e in ["normal", "hover", "pressed", "focus"]:
		_boton.add_theme_stylebox_override(e, GwArte.papelito("etiqueta", Vector2(14, 6), 0.72))
	for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_boton.add_theme_color_override(e, TINTA)
	_boton.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_boton.offset_left = -222
	_boton.offset_right = -96
	_boton.offset_top = 16
	_boton.offset_bottom = 70
	_boton.modulate.a = 0.95
	_boton.visible = false
	_boton.pressed.connect(abrir)
	add_child(_boton)

# ================================================================================================== el paso y sus pistas
## Lo llama partida.gd cada 0,3 s con el paso en el que está.
func revisar(id: String, dt: float) -> void:
	var sala: String = juego.lbl_sala.text.get_slice(" · ", 0)
	for s in juego.datos.get("suelos", []):
		if String(s["n"]) == sala:
			visitadas["%s|%s" % [String(s["lv"]), sala]] = true
	_anda_fuera()
	if id != paso:
		paso = id
		t_paso = 0.0
		return
	var dm: GwDamian = juego.damian
	if dm and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.ROMPE] or partida.preso or not juego.historia.escondido.is_empty():
		return
	t_paso += dt
	var n := int(pistas.get(id, 0))
	var k: float = [0.75, 1.0, 1.4, 1.8][partida.dif]
	if n == 0 and t_paso > 80.0 * k or n == 1 and t_paso > 190.0 * k:
		dar_pista(id)

func dar_pista(id: String) -> void:
	if not hay(id) or String(datos(id)[2]) == "":
		return
	var n := int(pistas.get(id, 0))
	if n >= 2:
		return
	pistas[id] = n + 1
	juego.aviso(String(datos(id)[2 + n]))
	if n == 1:
		_boton.modulate = Color(1.0, 0.85, 0.5, 1.0)     # el mapa ya marca la sala
	partida.consejo("diario", "En el DIARIO está todo: la misión, el mapa que vas dibujando y lo que se te va ocurriendo.")

func frase(id: String) -> String:
	return String(datos(id)[0]) if hay(id) else ""

## El paso con su porqué, sus pistas y su sitio.
func hay(id: String) -> bool:
	return id.begins_with("r0")

func datos(id: String) -> Array:
	return partida.relato.info()

# ================================================================================================== abrir y cerrar
func boton(v: bool) -> void:
	_boton.visible = v and not abierto and not partida.prueba and not partida.explorar     # abierto, taparía CERRAR

func abrir() -> void:
	if abierto or not partida.jugando or partida.menu != null or partida.foto.escena or get_tree().paused:
		return
	abierto = true
	layer = 126     # por encima de todos los avisos
	get_tree().paused = true
	_boton.modulate = Color(1, 1, 1, 0.95)
	_boton.visible = false
	planta = _planta_de_evan()
	nota = ""
	_raiz.visible = true
	juego.touch.visible = false
	juego.ui.visible = false      # el nombre de la sala asomaba entre las pestañas
	ZarekSonido.en(juego, "pagina", juego.player.camera.global_position, -10.0, 5.0)
	_pasa = 2
	mostrar("preguntas" if _llama else "mision")
	_llama = false

## Cómo entra la página: 2 = el cuaderno sube desde abajo; 1 / -1 = se pasa la hoja hacia un lado; 0 = quieta (algo cambió en ella).
var _pasa := 0
const ORDEN_P := ["mision", "mapa", "preguntas", "notas", "trampas", "fotos", "ellos", "cosas"]

var _llama := false
## Ya hay con qué contestar una pregunta: el botón se enciende, y al abrirlo sale esa página.
func llama() -> void:
	_llama = true
	_boton.modulate = Color(1.0, 0.8, 0.45, 1.0)

var trampa := ""
func cerrar() -> void:
	if not abierto:
		return
	abierto = false
	layer = 65
	_raiz.visible = false
	get_tree().paused = false
	juego.touch.visible = true
	juego.ui.visible = true

func _planta_de_evan() -> String:
	return juego.damian.planta_p(juego.player.global_position) if juego.damian else "0"

func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev as InputEventKey).keycode in [KEY_TAB, KEY_M]:
		if abierto:
			cerrar()
		else:
			abrir()
		get_viewport().set_input_as_handled()

const PAPEL := Color(0.8, 0.75, 0.63)
const TINTA := Color(0.14, 0.1, 0.07)
const ROJO := Color(0.55, 0.1, 0.07)

func mostrar(p: String) -> void:
	pestana = p
	for c in _raiz.get_children():
		c.queue_free()
	_mapa = null
	var f := ColorRect.new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.color = Color(0, 0, 0, 0.82)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(f)
	var papel := TextureRect.new()
	papel.texture = GwArte.tex("cuaderno")
	papel.modulate = Color(0.93, 0.93, 0.93)
	papel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	papel.set_anchors_preset(Control.PRESET_FULL_RECT)
	papel.offset_left = 60
	papel.offset_right = -60
	papel.offset_top = 74
	papel.offset_bottom = -22
	papel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(papel)
	var fila := HBoxContainer.new()
	fila.set_anchors_preset(Control.PRESET_TOP_WIDE)
	fila.offset_left = 60
	fila.offset_right = -60
	fila.offset_top = 14
	fila.offset_bottom = 68
	fila.add_theme_constant_override("separation", 8)
	_raiz.add_child(fila)
	for q in [["mision", "MISIÓN"], ["mapa", "MAPA"], ["preguntas", "PREGUNTAS"], ["notas", "NOTAS"], ["trampas", "TRAMPAS"], ["fotos", "FOTOS"], ["ellos", "ELLOS"], ["cosas", "COSAS"]]:
		var b := _pest(q[1], q[0] == p, 24 if get_viewport().get_visible_rect().size.x > 1330.0 else 20)
		b.pressed.connect(func():
			nota = ""
			trampa = ""
			foto = null
			if q[0] != pestana:
				_pasa = signi(ORDEN_P.find(q[0]) - ORDEN_P.find(pestana))
				ZarekSonido.en(juego, "pagina", juego.player.camera.global_position, -12.0, 5.0)
			mostrar(q[0]))
		fila.add_child(b)
	var hueco := Control.new()
	hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(hueco)
	var x := _pest("CERRAR", false)
	x.pressed.connect(cerrar)
	fila.add_child(x)
	_cuerpo = Control.new()
	_cuerpo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cuerpo.offset_left = 78
	_cuerpo.offset_right = -28
	_cuerpo.offset_top = 18
	_cuerpo.offset_bottom = -14
	_cuerpo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	papel.add_child(_cuerpo)
	match p:
		"mision":
			_mision()
		"mapa":
			_pon_mapa()
		"preguntas":
			_preguntas()
		"notas":
			_notas()
		"trampas":
			_trampas()
		"fotos":
			_fotos()
		"ellos":
			_ellos()
		"cosas":
			_cosas()
	var modo := _pasa
	_pasa = 0
	if modo == 0 or partida.prueba and not partida.viva_en_prueba:
		return
	if modo == 2:
		_raiz.modulate.a = 0.0
		var w := GwArte._tw(_raiz)
		w.tween_property(_raiz, "modulate:a", 1.0, 0.16)
		for c: Control in [papel, fila]:
			var y := c.offset_top
			var y2 := c.offset_bottom
			c.offset_top = y + 90.0
			c.offset_bottom = y2 + 90.0
			var q := GwArte._tw(c).set_parallel()
			q.tween_property(c, "offset_top", y, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			q.tween_property(c, "offset_bottom", y2, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		return
	# la hoja que pasa: una sombra que cruza el papel y lo escrito que llega detrás
	_cuerpo.modulate.a = 0.0
	var x0 := _cuerpo.offset_left
	var x1 := _cuerpo.offset_right
	_cuerpo.offset_left = x0 + 60.0 * modo
	_cuerpo.offset_right = x1 + 60.0 * modo
	var t := GwArte._tw(_cuerpo).set_parallel()
	t.tween_property(_cuerpo, "offset_left", x0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_cuerpo, "offset_right", x1, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_cuerpo, "modulate:a", 1.0, 0.2)

func _pest(t: String, activa: bool, tam := 24) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", tam)
	b.custom_minimum_size = Vector2(124 if tam >= 24 or tam < 20 else 92, 54)
	b.add_theme_font_override("font", GwArte.letra())
	b.add_theme_font_size_override("font_size", tam + 2)
	for e in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(e, GwArte.papelito("etiqueta", Vector2(16, 8), 1.0 if activa else 0.62))
	for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(e, ROJO if activa else Color(0.08, 0.055, 0.04))
	return b

## Un renglón del cuaderno que se toca: escrito a mano, con su raya de tinta debajo.
func _renglon(t: String) -> Button:
	var b := Button.new()
	b.text = "—  " + t
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 52
	b.add_theme_font_override("font", GwArte.mano())
	b.add_theme_font_size_override("font_size", 33)
	for e in ["normal", "hover", "pressed", "focus"]:
		var v := StyleBoxFlat.new()
		v.bg_color = Color(0.35, 0.2, 0.1, 0.16 if e == "pressed" else 0.0)
		v.border_color = Color(0.2, 0.13, 0.08, 0.28)
		v.border_width_bottom = 1
		b.add_theme_stylebox_override(e, v)
	for e in ["font_color", "font_focus_color", "font_hover_color"]:
		b.add_theme_color_override(e, TINTA)
	b.add_theme_color_override("font_pressed_color", ROJO)
	return b

func _lista() -> VBoxContainer:
	var s := ScrollContainer.new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cuerpo.add_child(s)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 7)
	s.add_child(v)
	return v

func _txt(v: Control, t: String, tam := 19, col := TINTA) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_override("font", GwArte.mano())
	l.add_theme_font_size_override("font_size", int(tam * 1.5))
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(l)
	return l

# ================================================================================================== las páginas
## Lo que Evan va dibujando (greywood/dibujos/*.jpg, escenas del juego pasadas a lápiz con tools/greywood/lapiz.py): [desde qué paso, dibujo, qué escribe debajo].
const F := GwRelato.F
const DIBUJOS := [
	[F.SALIR, "delante", "Se paró delante del armario. Lo oía respirar."],
	[F.PUERTA, "olla", "La olla sigue caliente. Alguien la remueve."],
	[F.PUERTA, "cara", "Se agachó a mirar. No respiré.", "m0"],
	[F.LLAVE, "escalera", "Estaba en la escalera, mirándome.", "mv"],
	[F.CORTAR, "tomas", "Tomás."],
	[F.ROTA, "cadena", "Dos eslabones. Falta uno."],
	[F.VUELTA, "cinta", "Las cintas de Nora. Para que la siguiéramos."],
	[F.POZO, "nora", "Nora. Aún tenía una en la mano."],
	[F.CASA, "pozo", "Hay un camino por debajo de la casa."],
	[F.ABRIR, "cuna", "Una cuna. Con una fecha grabada."],
	[F.LUZ, "abel", "Abel. No soltó la cámara."],
	[F.GENERADOR, "ella", "Ya no está encerrada."],
	[F.GENERADOR, "techo", "Anda por el techo.", "+techo"],
	[F.HUYE, "generador", "Hace tanto ruido que no oí nada más."],
	[F.DESPENSA, "zapato", "El zapato de Inés."],
	[F.ESLABON, "despensa", "La despensa. No voy a escribirlo."],
	[F.HOGUERA, "arde", "No podía salir del círculo. Me miraba."],
]
var dib := -1               # el que se ve (-1 = el último)

func dibujos() -> Array:
	return DIBUJOS.filter(func(x): return partida.relato.fase >= int(x[0]) and (x.size() < 4 or _paso_esto(String(x[3]))) and ResourceLoader.exists("res://greywood/dibujos/%s.jpg" % x[1]))

func _paso_esto(q: String) -> bool:
	return int(juego.madre._cuenta.get(q.substr(1), 0)) > 0 if q.begins_with("+") else partida.relato.miedo.hechos.has(q)

func _pon_dibujo() -> void:
	var l := dibujos()
	if l.is_empty():
		return
	var i := clampi(l.size() - 1 if dib < 0 else dib, 0, l.size() - 1)
	var hoja := Control.new()
	hoja.set_anchors_preset(Control.PRESET_FULL_RECT)
	hoja.anchor_left = 0.5
	hoja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cuerpo.add_child(hoja)
	var r := TextureRect.new()
	r.texture = load("res://greywood/dibujos/%s.jpg" % l[i][1])
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.offset_bottom = -76
	var sh := Shader.new()       # lápiz sobre el papel: multiplica, y el blanco del dibujo no se ve
	sh.code = "shader_type canvas_item; render_mode blend_mul, unshaded; void fragment() { COLOR = vec4(min(texture(TEXTURE, UV).rgb * 1.09, vec3(1.0)), 1.0); }"
	var mu := ShaderMaterial.new()
	mu.shader = sh
	r.material = mu
	r.rotation = [-0.012, 0.009, -0.006][i % 3]
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hoja.add_child(r)
	var c := _txt(hoja, String(l[i][2]), 21)
	c.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	c.offset_top = -72
	c.offset_bottom = -8
	c.offset_left = 74
	c.offset_right = -74
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for q in [[-1, "‹", Control.PRESET_BOTTOM_LEFT, 0.0], [1, "›", Control.PRESET_BOTTOM_RIGHT, -70.0]]:
		var j: int = i + int(q[0])
		if j < 0 or j >= l.size():
			continue
		var b := Button.new()
		b.text = q[1]
		b.flat = true
		b.add_theme_font_override("font", GwArte.mano())
		b.add_theme_font_size_override("font_size", 64)
		for e in ["font_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(e, TINTA)
		b.add_theme_color_override("font_pressed_color", ROJO)
		b.set_anchors_preset(q[2])
		b.offset_left = q[3]
		b.offset_right = float(q[3]) + 70.0
		b.offset_top = -78
		b.offset_bottom = -4
		b.pressed.connect(func():
			dib = j
			ZarekSonido.en(juego, "pagina", juego.player.camera.global_position, -8.0, 4.0)
			mostrar("mision"))
		hoja.add_child(b)

func _mision() -> void:
	var v := _lista()
	if not dibujos().is_empty():
		(v.get_parent() as Control).anchor_right = 0.49
		_pon_dibujo()
	_txt(v, partida.relato.motivo(), 21, ROJO)
	_txt(v, "", 6)
	if hay(paso):
		var me: Dictionary = partida.mision.meta()
		_txt(v, String(me.get("t", datos(paso)[0])), 30)
		if String(me.get("d", "")) != "":
			_txt(v, "Dónde: " + String(me["d"]), 22, ROJO)
		_txt(v, String(datos(paso)[1]), 19, Color(0.25, 0.19, 0.13))
		var n := int(pistas.get(paso, 0))
		for i in n:
			_txt(v, String(datos(paso)[2 + i]), 19, ROJO)
		if n < 2:
			var b := _pest("PENSAR UNA PISTA", false, 18)
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			b.pressed.connect(func(): dar_pista(paso); mostrar("mision"))
			v.add_child(b)
		elif String(datos(paso)[4]) != "":
			_txt(v, "Está marcado en el mapa.", 17, Color(0.27, 0.18, 0.11))
	var mis: GwMisiones = partida.relato.mis
	if mis and not mis.abiertas().is_empty():
		_txt(v, "", 8)
		_txt(v, "Otras cosas que tengo a medias (toca una para seguirla)", 17, Color(0.27, 0.18, 0.11))
		for id in mis.abiertas():
			var q: Dictionary = mis.lista[id]
			var bo := _pest(("▸ " if mis.sigue == id else "") + String(q["n"]), mis.sigue == id, 20)
			bo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			bo.pressed.connect(func():
				mis.sigue = "" if mis.sigue == id else String(id)
				partida._obj = "-"
				mostrar("mision"))
			v.add_child(bo)
			_txt(v, String(q["por"]), 17, Color(0.25, 0.19, 0.13))
	var l: Array = partida.relato.hecho_ya()
	if mis:
		l = l + mis.acabadas().map(func(id): return String(mis.lista[id]["n"]))
	if not l.is_empty():
		_txt(v, "", 8)
		_txt(v, "Hecho", 16, Color(0.27, 0.18, 0.11))
		_txt(v, "\n".join(PackedStringArray(l.map(func(x): return "✓ " + String(x)))), 18, Color(0.24, 0.17, 0.11))

## Lo que Evan no entiende. A la izquierda, las preguntas; a la derecha, lo que sabe de cada una y, con dos pruebas, las respuestas. Elige quien juega.
var preg := ""
var _dicho_mal := ""
func _preguntas() -> void:
	var pr: GwPreguntas = partida.relato.preguntas
	if pr == null:
		return
	var ab := pr.abiertas()
	var ya := GwPreguntas.LISTA.keys().filter(func(id): return pr.sabe(id))
	var todas := ab + ya
	var v := _lista()
	(v.get_parent() as Control).anchor_right = 0.44
	if todas.is_empty():
		_txt(v, "Todavía no sé ni qué preguntarme.", 21)
		return
	if not preg in todas:
		var pu := ab.filter(func(id): return pr.puede(id))
		preg = pu[0] if not pu.is_empty() else (ab[0] if not ab.is_empty() else todas[0])
	_txt(v, "Lo que no entiendo", 18, ROJO)
	for id in todas:
		var b := _renglon(String(GwPreguntas.LISTA[id][0]))
		b.text = String(GwPreguntas.LISTA[id][0])
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 27)
		var sa: bool = pr.sabe(id)
		b.add_theme_color_override("font_color", ROJO if id == preg else (Color(TINTA, 0.5) if sa else TINTA))
		b.pressed.connect(func(): preg = id; _dicho_mal = ""; mostrar("preguntas"))
		v.add_child(b)
		if not sa:
			var n := pr.pruebas(id).size()
			_txt(v, "ya puedo contestarla" if pr.puede(id) else ("sin pruebas todavía" if n == 0 else "%d de %d pruebas" % [n, (GwPreguntas.LISTA[id][2] as Array).size()]), 13, ROJO if pr.puede(id) else Color(0.3, 0.22, 0.15))
	var falta := GwPreguntas.LISTA.size() - todas.size()
	if falta > 0:
		_txt(v, "Y aún no sé lo que no sé.", 14, Color(0.3, 0.22, 0.15))
	# la que has tocado
	var x: Array = GwPreguntas.LISTA[preg]
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.anchor_left = 0.49
	sc.offset_right = -30
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cuerpo.add_child(sc)
	var d := VBoxContainer.new()
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d.add_theme_constant_override("separation", 7)
	sc.add_child(d)
	_txt(d, String(x[0]), 24, ROJO)
	for q in x[2]:
		if pr._tiene(q[0]):
			_txt(d, "· " + String(q[1]), 18)
		elif not pr.sabe(preg):
			_txt(d, "· …", 18, Color(TINTA, 0.4))
	_txt(d, "", 5)
	if pr.sabe(preg):
		_txt(d, String(x[5]), 20, ROJO)
		_txt(d, String(x[6]) + ".", 15, Color(0.25, 0.19, 0.13))
		return
	if _dicho_mal != "":
		_txt(d, _dicho_mal, 18, ROJO)
	if pr.pruebas(preg).size() < 2:
		_txt(d, "Necesito dos cosas que encajen para estar seguro.", 16, Color(0.3, 0.22, 0.15))
		return
	if pr.espera(preg) > 0.0:
		_txt(d, "Tengo que pensarlo más. O encontrar otra cosa.", 16, Color(0.3, 0.22, 0.15))
		return
	_txt(d, "Yo creo que…", 16, Color(0.3, 0.22, 0.15))
	for i in (x[3] as Array).size():
		var b := _pest(String(x[3][i]), true, 20)
		for e in ["font_color", "font_hover_color", "font_focus_color"]:
			b.add_theme_color_override(e, Color(0.1, 0.07, 0.05))
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(0, 58)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func():
			_dicho_mal = "" if pr.contesta(preg, i) else "No. " + String(x[7])
			mostrar("preguntas"))
		d.add_child(b)

func _notas() -> void:
	var h: GwHistoria = juego.historia
	if nota != "":
		var n: Array = h.NOTAS[nota] if h.NOTAS.has(nota) else h.extra_notas.get(nota, [])
		var v := _lista()
		var b := _pest("‹ TODAS", false, 17)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func(): nota = ""; mostrar("notas"))
		v.add_child(b)
		if not n.is_empty():
			_txt(v, String(n[0]), 25)
			_txt(v, String(n[1]), 19)
		return
	var v := _lista()
	if h.leidas.is_empty():
		_txt(v, "Todavía no has leído nada.", 19)
	for id in h.leidas:
		var n: Array = h.NOTAS[id] if h.NOTAS.has(id) else h.extra_notas.get(id, [])
		if n.is_empty():
			continue
		var b := _renglon(String(n[0]))
		b.pressed.connect(func(): nota = String(id); mostrar("notas"))
		v.add_child(b)

## Para qué sirve cada cosa (todas, para dos cosas al menos).
const USOS := {
	"aceite": "Resbala en una escalera; en la cizalla, cuesta menos y suena menos.",
	"cuerda": "Para bajar, para atar, para tirar un armario.",
	"clavos": "En una puerta abierta, para que cojee. O para tapar una ventana.",
	"alcohol": "Arde. Y limpia una herida.",
	"cerillas": "Luz que ella no soporta. Y prenden lo que haga falta.",
	"cadena": "Para que una puerta no se abra.",
	"vela": "Una llama que se queda donde la dejas. Ella no se acerca.",
	"manta": "Abriga. Con ropa encima engaña de lejos.",
	"pastillas": "Las mismas que él nos dio.",
	"tela": "Venda, y tapa cosas que miran.",
	"pilas": "Para la linterna o para la radio.",
	"gasolina": "Para el generador. Y arde todo.",
	"coctel": "Se lanza y arde.",
	"senuelo": "De lejos, soy yo.",
}

## Lo que llevas, dibujado: [clave, dibujo, nombre, cuántos, para qué, se puede dejar]
func _lista_cosas() -> Array:
	var r := []
	var inv: GwInventos = partida.inventos
	for k in GwInventos.PIEZAS:
		if int(inv.llevo[k]) > 0:
			r.append([k, k, String(GwInventos.PIEZAS[k]["n"]), int(inv.llevo[k]), String(USOS.get(k, "")), true])
	var t: GwTrampas = partida.trampas
	if int(t.llevo["cepo"]) > 0:
		r.append(["cepo", "cepo", "cepo", int(t.llevo["cepo"]), "Mira al suelo por donde vaya a pisar y toca PONER.", false])
	if int(t.llevo["latas"]) > 0:
		r.append(["latas", "latas", "latas con cordel", int(t.llevo["latas"]), "Se atan en una puerta abierta. Suenan en toda la casa.", false])
	return r

func _lista_encima() -> Array:
	var r := []
	var h: GwHistoria = juego.historia
	if partida.relato.activa and partida.relato.tiene_radio:
		r.append(["radio", "radio", "mi radio", 1, "Tres toques: es Inés. Cuanto más fuerte suena, más cerca.", false])
	if partida.vendas > 0:
		r.append(["venda", "venda", "vendas", partida.vendas, "Paran la sangre y curan. Él sabe seguir las gotas.", false])
	for c in h.llevo:
		var s := String(c)
		var d := "llave"
		for q in [["cámara", "camara"], ["zapato", "zapato"], ["fusible", "fusible"], ["cizalla", "cizalla"], ["batería", "bateria"]]:
			if s.begins_with(q[0]):
				d = q[1]
		var uso := String(PARA_QUE.get(c, "algo abrirá"))
		if d == "camara":
			uso += ". Fotos en el cartucho: %d" % partida.bombillas
		r.append([s, d, s, 1, uso.left(1).to_upper() + uso.substr(1) + ("" if uso.ends_with(".") else "."), false])
	return r

var cosa := ""
func _cosas() -> void:
	var l := _lista_cosas()
	var e := _lista_encima()
	var todo := l + e
	if todo.is_empty():
		var v0 := _lista()
		_txt(v0, "Nada en los bolsillos.", 24)
		return
	if not todo.any(func(x): return x[0] == cosa):
		cosa = String(todo[0][0])
	var v := _lista()
	(v.get_parent() as Control).anchor_right = 0.63
	_txt(v, "En los bolsillos: %d de %d" % [partida.inventos.ocupa(), partida.inventos.huecos()] if partida.relato.activa else "En los bolsillos", 19, ROJO)
	_casillas(v, l, maxi(0, partida.inventos.huecos() - partida.inventos.ocupa()) if partida.relato.activa else 0)
	if not e.is_empty():
		_txt(v, "Siempre encima", 19, ROJO)
		_casillas(v, e, 0)
	# a la derecha, la que has tocado
	var x: Array = todo.filter(func(q): return q[0] == cosa)[0]
	var d := VBoxContainer.new()
	d.set_anchors_preset(Control.PRESET_FULL_RECT)
	d.anchor_left = 0.66
	d.offset_right = -46
	d.offset_top = 6
	d.add_theme_constant_override("separation", 8)
	_cuerpo.add_child(d)
	var g := _dibujo_cosa(String(x[1]), 236.0)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	d.add_child(g)
	_txt(d, String(x[2]).left(1).to_upper() + String(x[2]).substr(1) + ("  ×%d" % x[3] if int(x[3]) > 1 else ""), 25)
	_txt(d, String(x[4]), 19, Color(0.25, 0.19, 0.13))
	if x[5]:
		var b := _pest("DEJARLO AQUÍ", false, 20)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func(): partida.inventos.dejar(String(x[0])); mostrar("cosas"))
		d.add_child(b)

func _dibujo_cosa(n: String, tam: float) -> TextureRect:
	var r := TextureRect.new()
	var f := "res://greywood/dibujos/cosas/%s.png" % n
	if ResourceLoader.exists(f):
		r.texture = load(f)
	r.modulate = Color(0.13, 0.09, 0.07, 0.95)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(tam, tam)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _casillas(v: Control, l: Array, vacios: int) -> void:
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 10)
	v.add_child(g)
	for i in l.size() + mini(vacios, 6):
		var hay_ := i < l.size()
		var b := Button.new()
		b.custom_minimum_size = Vector2(150, 164 if hay_ else 110)
		b.mouse_filter = Control.MOUSE_FILTER_PASS if hay_ else Control.MOUSE_FILTER_IGNORE
		b.focus_mode = Control.FOCUS_ALL if hay_ else Control.FOCUS_NONE
		var si: bool = hay_ and l[i][0] == cosa
		for e in ["normal", "hover", "pressed", "focus"]:
			var s := StyleBoxFlat.new()
			s.bg_color = Color(0.36, 0.22, 0.12, 0.17 if si else (0.06 if hay_ else 0.02))
			s.border_color = Color(ROJO, 0.9) if si else Color(0.2, 0.13, 0.08, 0.34 if hay_ else 0.18)
			s.set_border_width_all(2 if si else 1)
			s.set_corner_radius_all(3)
			b.add_theme_stylebox_override(e, s)
		g.add_child(b)
		if not hay_:
			continue
		var d := _dibujo_cosa(String(l[i][1]), 112.0)
		d.position = Vector2(19, 6)
		d.size = Vector2(112, 112)
		b.add_child(d)
		var t := Label.new()
		t.text = String(l[i][2])
		t.add_theme_font_override("font", GwArte.mano())
		var tm := 26
		while tm > 17 and GwArte.mano().get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tm).x > 142.0:
			tm -= 1
		t.add_theme_font_size_override("font_size", tm)
		t.add_theme_color_override("font_color", ROJO if si else TINTA)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.position = Vector2(0, 122)
		t.size = Vector2(150, 36)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(t)
		if int(l[i][3]) > 1:
			var c := Label.new()
			c.text = "×%d" % l[i][3]
			c.add_theme_font_override("font", GwArte.mano())
			c.add_theme_font_size_override("font_size", 30)
			c.add_theme_color_override("font_color", ROJO)
			c.position = Vector2(112, 2)
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(c)
		b.pressed.connect(func(): cosa = String(l[i][0]); mostrar("cosas"))

## Un cuaderno de dibujos: lo que sabes hacer, y huecos por llenar.
func _trampas() -> void:
	var inv: GwInventos = partida.inventos
	var v := _lista()
	if trampa != "":
		var q: Array = GwInventos.INVENTOS[trampa]
		var b := _pest("‹ TODAS", false, 17)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func(): trampa = ""; mostrar("trampas"))
		v.add_child(b)
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 22)
		v.add_child(fila)
		fila.add_child(_estampa(trampa, Vector2(480, 360)))
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_theme_constant_override("separation", 9)
		fila.add_child(c)
		_txt(c, String(q[0]), 24)
		_txt(c, "Dónde: " + String(q[2]) + ".", 18)
		_txt(c, String(q[3]), 18)
		for k in q[1]:
			var f := inv.falta(String(k))
			_txt(c, "✓ " + _nombre_pieza(String(k)) if f == "" else "✗ " + f, 17, Color(0.2, 0.32, 0.16) if f == "" else ROJO)
		var n := int(inv.usados.get(trampa, 0))
		if n > 0:
			_txt(c, "Ha caído %d %s. Cada vez se la sabe mejor." % [n, "vez" if n == 1 else "veces"], 16, Color(0.27, 0.18, 0.11))
		_txt(c, String(q[4]), 17, Color(0.27, 0.18, 0.11))
		return
	_txt(v, "No se le mata. Se le para, y se aprovecha. Él viene a por ti: el cebo eres tú.", 17, Color(0.27, 0.18, 0.11))
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 12)
	v.add_child(g)
	for id in GwInventos.ORDEN:
		var c := VBoxContainer.new()
		c.custom_minimum_size = Vector2(252, 0)
		c.add_theme_constant_override("separation", 3)
		g.add_child(c)
		if id in inv.sabe:
			var e := _estampa(id, Vector2(252, 189))
			e.pressed.connect(func(): trampa = String(id); mostrar("trampas"))
			c.add_child(e)
			var faltan := (GwInventos.INVENTOS[id][1] as Array).filter(func(k): return inv.falta(String(k)) != "")
			_txt(c, String(GwInventos.INVENTOS[id][0]), 14)
			_txt(c, "Tienes lo que hace falta" if faltan.is_empty() else "Falta: " + ", ".join(PackedStringArray(faltan.map(func(k): return _nombre_pieza(String(k))))), 12, Color(0.2, 0.32, 0.16) if faltan.is_empty() else ROJO)
		else:
			var h := Panel.new()
			h.custom_minimum_size = Vector2(252, 189)
			var st := StyleBoxFlat.new()
			st.bg_color = Color(0, 0, 0, 0.05)
			st.border_color = Color(TINTA, 0.35)
			st.set_border_width_all(2)
			h.add_theme_stylebox_override("panel", st)
			h.mouse_filter = Control.MOUSE_FILTER_PASS
			c.add_child(h)
			var l := Label.new()
			l.text = "?"
			l.set_anchors_preset(Control.PRESET_FULL_RECT)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.add_theme_font_size_override("font_size", 46)
			l.add_theme_color_override("font_color", Color(TINTA, 0.35))
			h.add_child(l)
	if inv.sabe.size() < GwInventos.ORDEN.size():
		_txt(v, "Alguien probó más cosas aquí antes que tú. Quedan sus dibujos, y lo que dejaron por el suelo.", 15, Color(0.27, 0.18, 0.11))

## Las fotos que ha hecho Evan (camara.gd) y las que reveló del carrete de Abel. Una se toca y se ve entera.
var foto: Texture2D
var foto_txt := ""
func _fotos() -> void:
	var v := _lista()
	var ca: GwCamara = partida.camara
	if foto:
		var b := _pest("‹ TODAS", false, 17)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func(): foto = null; mostrar("fotos"))
		v.add_child(b)
		var g := TextureRect.new()
		g.texture = foto
		g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		g.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		g.custom_minimum_size = Vector2(0, maxf(300.0, _cuerpo.get_viewport_rect().size.y - 330.0))
		g.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(g)
		_txt(v, foto_txt, 18).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		return
	if not juego.historia.tiene("cámara de Abel") and ca.album.is_empty():
		_txt(v, "Todavía no tengo con qué hacer fotos.", 19)
		return
	_txt(v, "Lo que podré enseñar: %d de %d. Sin fotos, nadie me va a creer." % [ca.pruebas(), GwCamara.SUJETOS.size()], 17, Color(0.27, 0.18, 0.11))
	var l := []
	for i in range(ca.album.size() - 1, -1, -1):
		var f: Dictionary = ca.album[i]
		var t := ca.textura(int(f["n"]))
		if t:
			l.append([t, String(f["que"]) if String(f["que"]) != "" else String(f["sala"]), String(f["que"]) != ""])
	_rejilla(v, l)
	if partida.relato.hechos.has("golpe"):
		_txt(v, "Del carrete de Abel", 17, Color(0.27, 0.18, 0.11))
		var a := []
		for i in 6:
			a.append([load("res://greywood/fotos/abel_%d.jpg" % (i + 1)), String(GwAbel.TEXTOS[i][0]), false])
		_rejilla(v, a)

func _rejilla(v: Control, l: Array) -> void:
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 10)
	v.add_child(g)
	for q in l:
		var c := VBoxContainer.new()
		c.custom_minimum_size = Vector2(252, 0)
		g.add_child(c)
		var t := TextureButton.new()
		t.texture_normal = q[0]
		t.ignore_texture_size = true
		t.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(252, 212)
		t.mouse_filter = Control.MOUSE_FILTER_PASS
		t.pressed.connect(func(): foto = q[0]; foto_txt = String(q[1]); mostrar("fotos"))
		c.add_child(t)
		var x := _txt(c, String(q[1]), 12, ROJO if q[2] else TINTA)
		x.max_lines_visible = 2
		x.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

## Los que estuvieron antes, el refugio y lo que sabes de Damian. Todo esto se puede seguir o no.
func _ellos() -> void:
	var cols := HBoxContainer.new()
	cols.set_anchors_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 34)
	_cuerpo.add_child(cols)
	var v := []
	for i in 2:
		var sc := ScrollContainer.new()
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.size_flags_stretch_ratio = 1.25 if i == 0 else 1.0
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		cols.add_child(sc)
		var b := VBoxContainer.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_constant_override("separation", 6)
		sc.add_child(b)
		v.append(b)
	var pardo := Color(0.27, 0.18, 0.11)
	_txt(v[0], "Los cinco", 17, pardo)
	var al: GwAlma = partida.relato.alma
	for x in partida.relato.los_cinco():
		var qu := GwAlma.GENTE.keys().filter(func(k): return GwAlma.GENTE[k] == String(x[0]))
		var rc: Array = al.de(qu[0]) if al and not qu.is_empty() else []
		_txt(v[0], String(x[0]) + ("" if rc.is_empty() else "   ·   %d de %d recuerdos" % rc), 19)
		_txt(v[0], String(x[1]), 15, x[2])
	_txt(v[1], "Tu refugio", 17, pardo)
	var re: GwRefugio = partida.refugio
	if re.sabido:
		var faltan := GwRefugio.MEJORAS.keys().filter(func(k): return not re.hecho.get(k, false))
		_txt(v[1], "Los almacenes, tercera planta. " + re.frase_sospecha(), 15)
		if not faltan.is_empty():
			_txt(v[1], "Le falta: " + ", ".join(PackedStringArray(faltan.map(func(k): return "%s (%s)" % [String(GwRefugio.MEJORAS[k][0]).to_lower(), re._coste(GwRefugio.MEJORAS[k][1])]))) + ".", 14, ROJO)
	else:
		_txt(v[1], "Haría falta un sitio donde él no mire.", 15)
	_txt(v[1], "Damian" + ("   ·   %d de %d recuerdos" % al.de("damian") if al else ""), 17, pardo)
	var ni := partida.acecho.nivel()
	for i in ni:
		_txt(v[1], "· " + GwAcecho.DATOS[i], 15)
	if ni < GwAcecho.DATOS.size():
		_txt(v[1], "Si le miro sin que me vea, aprendo algo." if ni == 0 else "Aún hay más que aprender mirándole.", 14, pardo)

	if al:
		_txt(v[1], "Adela   ·   %d de %d recuerdos" % al.de("adela"), 17, pardo)
		_txt(v[1], "La madre. Antes de que algo la llevara puesta." if partida.relato.preguntas.sabe("ella") else "La mujer de arriba.", 15)

func _nombre_pieza(k: String) -> String:
	return {"cepo": "un cepo", "latas": "latas con cordel"}.get(k, "") if k in ["cepo", "latas"] else String(GwInventos.PIEZAS[k]["n"])

func _estampa(id: String, tam: Vector2) -> TextureButton:
	var t := TextureButton.new()
	t.texture_normal = load("res://greywood/texturas/dibujo_%s.jpg" % id)
	t.ignore_texture_size = true
	t.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = tam
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	return t

# ================================================================================================== el mapa
func _pon_mapa() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	col.offset_right = 150
	col.add_theme_constant_override("separation", 6)
	_cuerpo.add_child(col)
	for p in PLANTAS:
		var alguna := visitadas.keys().any(func(k): return String(k).begins_with(String(p[0]) + "|"))
		if not alguna and _marca_lv() != String(p[0]):
			continue
		var b := _pest(String(p[1]), String(p[0]) == planta, 19)
		b.pressed.connect(func(): planta = String(p[0]); mostrar("mapa"))
		col.add_child(b)
	_txt(col, "● tú\n— puerta\n▬ cerrada\n◎ adonde ir\n⌂ refugio", 15, Color(0.24, 0.17, 0.11))
	_mapa = Control.new()
	_mapa.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mapa.offset_left = 165
	_mapa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mapa.draw.connect(_dibujar)
	_cuerpo.add_child(_mapa)

func _marca_lv() -> String:
	return String(datos(paso)[4]) if hay(paso) and int(pistas.get(paso, 0)) >= 2 else "x"

func _process(delta: float) -> void:
	_t += delta
	if abierto and _mapa and is_instance_valid(_mapa):
		_mapa.queue_redraw()

## El bosque se va dibujando con lo que se anda: la línea de tus pasos y lo que has visto de cerca.
const FUERA := [["la casa", Vector2(0, 0)], ["cobertizo", Vector2(27, -8)], ["puesto de caza", Vector2(23, -45)], ["árbol caído", Vector2(45.6, -40)], ["cabaña", Vector2(66, -47)], ["pozo", Vector2(-39, -25)],
	["coches viejos", Vector2(32, 21)], ["nuestro coche", Vector2(5.5, 53.5)], ["campamento", Vector2(40, 34)], ["piedras", Vector2(-4, -78)], ["los vecinos", Vector2(-40, 26)]]
var pasos_fuera: Array = []     # Vector2, cada 3 m
var visto_fuera := {}
func _anda_fuera() -> void:
	var p: Vector3 = juego.player.global_position
	if p.y < -1.0 or p.y > 7.0 or juego._dentro and not GwLugares.es(juego.lbl_sala.text.get_slice(" · ", 0)):
		return
	var q := Vector2(p.x, p.z)
	if pasos_fuera.is_empty() or (pasos_fuera[-1] as Vector2).distance_to(q) > 3.0:
		pasos_fuera.append(q)
		visitadas["ext|El bosque"] = true
		if pasos_fuera.size() > 700:
			pasos_fuera.pop_front()
	for f in FUERA:
		if q.distance_to(f[1]) < 11.0 or p.y > 4.0 and q.distance_to(f[1]) < 50.0:
			visto_fuera[f[0]] = true

func _dibujar_fuera() -> void:
	var lo := Vector2(-48, -84)
	var hi := Vector2(76, 60)
	var e := minf(_mapa.size.x / (hi.x - lo.x), _mapa.size.y / (hi.y - lo.y))
	var o := (_mapa.size - (hi - lo) * e) * 0.5 - lo * e
	var fuente := _mapa.get_theme_default_font()
	var casa := PackedVector2Array()
	for q in juego.datos.get("contorno", {}).get("0", []):
		casa.append(o + Vector2(float(q[0]), float(q[1])) * e)
	if casa.size() > 2:
		_mapa.draw_colored_polygon(casa, Color(0.66, 0.58, 0.44, 0.75))
		casa.append(casa[0])
		_mapa.draw_polyline(casa, TINTA, 2.5, true)
	for i in range(1, pasos_fuera.size()):
		if (pasos_fuera[i] as Vector2).distance_to(pasos_fuera[i - 1]) < 6.0:
			_mapa.draw_dashed_line(o + pasos_fuera[i - 1] * e, o + pasos_fuera[i] * e, Color(ROJO, 0.55), 2.0, 5.0)
	if visto_fuera.has("árbol caído"):
		var ba := PackedVector2Array()
		for z in range(-64, -14, 3):
			ba.append(o + Vector2(GwMundo.b_centro(z), z) * e)
		_mapa.draw_polyline(ba, Color(TINTA, 0.35), 7.0, true)
	for f in FUERA:
		if f[0] == "la casa" or not visto_fuera.has(f[0]) and not partida.relato.sabe_de(String(f[0])):
			continue
		var c := o + (f[1] as Vector2) * e
		_mapa.draw_circle(c, 4.0, TINTA)
		_mapa.draw_string(fuente, c + Vector2(8, 5), String(f[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, TINTA)
	# las trampas que apuntó Elías Mora
	if partida.lugares.vecinos and "plano" in partida.lugares.vecinos.hechos:
		for t in partida.relato.caza.trampas:
			var q := o + Vector2((t["p"] as Vector3).x, (t["p"] as Vector3).z) * e
			for s in [-1, 1]:
				_mapa.draw_line(q + Vector2(-4, -4 * s), q + Vector2(4, 4 * s), Color(ROJO, 0.8), 2.0, true)
	if _marca_lv() == "ext":
		var m: Vector2 = partida.relato.meta_fuera()
		if m != Vector2.INF:
			_mapa.draw_arc(o + m * e, 14.0 + 4.0 * sin(_t * 3.0), 0, TAU, 32, ROJO, 3.0, true)
	var pj: Vector3 = juego.player.global_position
	if _planta_de_evan() == "ext":
		var c := o + Vector2(pj.x, pj.z) * e
		var yaw: float = juego.player.rotation.y
		var f := Vector2(-sin(yaw), -cos(yaw))
		_mapa.draw_colored_polygon(PackedVector2Array([c + f * 17.0, c + f.orthogonal() * 7.0, c - f.orthogonal() * 7.0]), Color(ROJO, 0.55))
		_mapa.draw_circle(c, 6.0, ROJO)

func _dibujar() -> void:
	if planta == "ext":
		_dibujar_fuera()
		return
	var salas: Array = []
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for s in juego.datos.get("suelos", []):
		if String(s["lv"]) != planta or bool(s.get("ext", false)):
			continue
		var pg := PackedVector2Array()
		for q in s["p"]:
			var v := Vector2(float(q[0]), float(q[1]))
			pg.append(v)
			lo = lo.min(v)
			hi = hi.max(v)
		salas.append([String(s["n"]), pg])
	if salas.is_empty():
		return
	# el norte arriba (−z)
	var tam := hi - lo
	var e := minf(_mapa.size.x / tam.x, _mapa.size.y / tam.y) * 0.97
	var o := (_mapa.size - tam * e) * 0.5 - lo * e
	var fuente := _mapa.get_theme_default_font()
	var ida := _marca_lv() == planta
	var meta := Vector2.INF
	for s in salas:
		var vista: bool = visitadas.has("%s|%s" % [planta, s[0]])
		var pg := PackedVector2Array()
		var c := Vector2.ZERO
		var a := Vector2(INF, INF)
		var b := Vector2(-INF, -INF)
		for v in s[1]:
			var q: Vector2 = o + v * e
			pg.append(q)
			c += q
			a = a.min(q)
			b = b.max(q)
		c /= pg.size()
		if ida and s[0] == String(datos(paso)[5]):
			meta = c
		var cierra := pg.duplicate()
		cierra.append(pg[0])
		if vista:
			_mapa.draw_colored_polygon(pg, Color(0.66, 0.58, 0.44, 0.75))
			_mapa.draw_polyline(cierra, TINTA, 2.5, true)
			var nom := String(CORTO.get(s[0], s[0]))
			var ancho := b.x - a.x - 6.0
			var ts := 15
			while ts > 9 and fuente.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x > ancho * 1.7:
				ts -= 1
			_mapa.draw_multiline_string(fuente, Vector2(a.x + 3.0, c.y - (4.0 if fuente.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x > ancho else -4.0)), nom, HORIZONTAL_ALIGNMENT_CENTER, ancho, ts, 3, TINTA)
		else:
			_mapa.draw_polyline(cierra, Color(TINTA, 0.32), 1.5, true)
			_mapa.draw_string(fuente, c + Vector2(-4, 5), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(TINTA, 0.45))
	# puertas de lo que ya conoces
	for d in juego.puertas.puertas:
		if String(d["lv"]) != planta:
			continue
		if not visitadas.has("%s|%s" % [planta, d["lado_n"]]) and not visitadas.has("%s|%s" % [planta, d["lado_menos_n"]]):
			continue
		var cerrada: bool = not (d["cerrojo"] as Dictionary).is_empty() and not bool(d.get("libre", false))
		if String(d["k"]) == "secreta" and cerrada:
			continue     # una estantería es una estantería
		var m := o + Vector2(float(d["m"][0]), float(d["m"][1])) * e
		var u := Vector2(float(d["u"][0]), float(d["u"][1])) * float(d["w"]) * 0.5 * e
		_mapa.draw_line(m - u, m + u, PAPEL, 7.0)
		_mapa.draw_line(m - u, m + u, ROJO if cerrada else Color(0.45, 0.33, 0.2), 6.0 if cerrada else 2.5)
	# tus trampas
	for t in partida.trampas.puestas + partida.inventos.puestas.filter(func(x): return not x.get("suya", false)):
		var tp: Vector3 = t["p"]
		if juego.damian and juego.damian._planta_de(tp.y + 0.3) == planta:
			_mapa.draw_string(fuente, o + Vector2(tp.x, tp.z) * e + Vector2(-5, 6), "×", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ROJO)
	# lo que sabes de él: su recorrido y, cuando hace ruido, dónde está
	var dm: GwDamian = juego.damian
	if dm and partida.acecho.nivel() >= 2 and dm.rutas.has(planta):
		var ru: Array = dm.rutas[planta]
		for i in ru.size() - 1:
			_mapa.draw_dashed_line(o + Vector2(ru[i].x, ru[i].z) * e, o + Vector2(ru[i + 1].x, ru[i + 1].z) * e, Color(ROJO, 0.4), 2.0, 7.0)
	if dm and dm.visible and dm.planta == planta and (partida.acecho.nivel() >= 3 and not dm.tarea.is_empty() or dm._t_cojo > 0.0 or partida.acecho.dormido):
		var pd := o + Vector2(dm.global_position.x, dm.global_position.z) * e
		_mapa.draw_circle(pd, 8.0, ROJO)
		_mapa.draw_string(fuente, pd + Vector2(11, 6), "ÉL", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ROJO)
	if partida.refugio.sabido and planta == "2":
		_mapa.draw_string(fuente, o + Vector2(8.0, -3.0) * e, "⌂", HORIZONTAL_ALIGNMENT_CENTER, -1, 24, Color(0.2, 0.32, 0.16))
	if meta != Vector2.INF:
		var r := 15.0 + 4.0 * sin(_t * 3.0)
		_mapa.draw_arc(meta, r, 0, TAU, 32, ROJO, 3.0, true)
		_mapa.draw_circle(meta, 4.0, ROJO)
	if _planta_de_evan() == planta and not partida.sin_nombres:
		var pj: Vector3 = juego.player.global_position
		var c := o + Vector2(pj.x, pj.z) * e
		var yaw: float = juego.player.rotation.y
		var f := Vector2(-sin(yaw), -cos(yaw))
		_mapa.draw_colored_polygon(PackedVector2Array([c + f * 17.0, c + f.orthogonal() * 7.0, c - f.orthogonal() * 7.0]), Color(ROJO, 0.55))
		_mapa.draw_circle(c, 6.5, ROJO)

# ================================================================================================== guardado
func estado() -> Dictionary:
	return {"vis": visitadas.keys(), "pistas": pistas.duplicate(), "t": t_paso, "paso": paso, "fuera": pasos_fuera.map(func(q): return [snappedf(q.x, 0.1), snappedf(q.y, 0.1)]), "sitios": visto_fuera.keys()}

func aplicar(s: Dictionary) -> void:
	visitadas.clear()
	for k in s.get("vis", []):
		visitadas[String(k)] = true
	pistas = s.get("pistas", {})
	pasos_fuera = Array(s.get("fuera", [])).map(func(q): return Vector2(float(q[0]), float(q[1])))
	visto_fuera = {}
	for k in s.get("sitios", []):
		visto_fuera[k] = true
	paso = String(s.get("paso", ""))
	t_paso = float(s.get("t", 0.0))
