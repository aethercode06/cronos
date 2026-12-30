class_name GwArte
extends RefCounted
## La mano de los menús (el usuario: «algo más artístico, que no se vea como que lo hizo una máquina»). Tres letras con dueño:
## - `letra()`: IM Fell, imprenta de plomo de hace trescientos años con sus golpes y borrones: la casa y el juego;
## - `mano()`: la de Evan (Covered By Your Grace): las misiones y su cuaderno;
## - `ines()`: la de Inés (Nothing You Could Do): sus papeles.
## Lo demás es papel de verdad y pincel seco pintado con tools/greywood/tinta.py: la tinta va en blanco y se tiñe aquí.
const D := "res://greywood/arte/"
const HUESO := Color(0.90, 0.85, 0.74)
const APAGADO := Color(0.66, 0.61, 0.52)
const SANGRE := Color(0.62, 0.09, 0.06)
const TINTA := Color(0.13, 0.095, 0.07)
const TINTA_ROJA := Color(0.50, 0.05, 0.035)
static var _c := {}
static var _antes: Font

static func tex(n: String) -> Texture2D:
	if not _c.has(n):
		_c[n] = load(D + n + (".jpg" if n == "cuaderno" else ".png"))
	return _c[n]

static func _f(n: String) -> Font:
	if not _c.has(n):
		var f: FontFile = load(D + n + ".ttf")
		# lo que no traiga la letra vieja (una flecha, un tick) sale de la de siempre
		if f and f.fallbacks.is_empty():
			f.fallbacks = [_antes if _antes else ThemeDB.fallback_font]
		_c[n] = f
	return _c[n]
static func letra() -> Font: return _f("IMFeENrm28P")
static func mano() -> Font: return _f("CoveredByYourGrace")
static func ines() -> Font: return _f("NothingYouCouldDo")

## La letra normal, para lo que lleva muchos números (en la de la casa un 1 parece una I y un 0 una o).
static func numeros() -> Font: return _antes if _antes else ThemeDB.fallback_font

## Todo lo que no diga otra cosa sale con la letra de imprenta. Al salir del juego se devuelve la de antes (el APK de Zarek lleva los dos).
static func viste(si := true) -> void:
	var t := ThemeDB.get_default_theme()
	if si:
		if _antes == null:
			_antes = ThemeDB.fallback_font
		ThemeDB.fallback_font = letra()
		t.default_font = letra()
		barras()
	elif _antes:
		ThemeDB.fallback_font = _antes
		t.default_font = _antes
		barras(false)

static func pinta(n: String, col: Color, en: Control) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(n)
	r.modulate = col
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en.add_child(r)
	return r

## Fondo de una frase: una pasada de tinta aguada, a su medida.
static func mancha(margen := Vector2(44, 14), a := 0.82) -> StyleBoxTexture:
	return _caja("mancha", margen, Color(0.012, 0.012, 0.016, a))
static func papelito(n: String, margen: Vector2, luz := 0.86) -> StyleBoxTexture:
	return _caja(n, margen, Color(luz, luz, luz))
static func _caja(n: String, m: Vector2, col: Color) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = tex(n)
	s.modulate_color = col
	s.content_margin_left = m.x
	s.content_margin_right = m.x
	s.content_margin_top = m.y
	s.content_margin_bottom = m.y
	return s

## Un botón sin caja: solo la palabra. Al tocarla, el pincel la subraya en rojo. `sub`, debajo, con la letra de Evan.
static var _n := 0
static func boton(b: Button, sub := "", tam := 36) -> void:
	_n += 1
	for e in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		var v := StyleBoxEmpty.new()
		v.content_margin_left = 6
		v.content_margin_right = 26
		v.content_margin_bottom = 30 if sub != "" else 6
		b.add_theme_stylebox_override(e, v)
	b.add_theme_font_override("font", letra())
	b.add_theme_font_size_override("font_size", tam)
	b.add_theme_color_override("font_color", HUESO)
	for e in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(e, Color(1.0, 0.95, 0.85))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	b.add_theme_constant_override("outline_size", 5)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var an := letra().get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	# el trazo se pinta de izquierda a derecha: un hueco que se ensancha
	var h := Control.new()
	h.clip_contents = true
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.show_behind_parent = true
	b.add_child(h)
	var tr := pinta("trazo_%d" % (_n % 4), Color(0.70, 0.10, 0.07), h)
	tr.size = Vector2(an + 60.0, clampf(tam * 0.95, 22.0, 40.0))
	h.size = Vector2(0, tr.size.y)
	var coloca := func(): h.position = Vector2(-12, (b.size.y - (30 if sub != "" else 6)) * 0.5 + tam * 0.16)
	b.resized.connect(coloca)
	coloca.call()
	var anda := func(a: float, t: float):
		if h.is_inside_tree():
			var w := h.create_tween()
			w.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
			w.tween_property(h, "size:x", tr.size.x * a, t).set_trans(Tween.TRANS_SINE)
	b.button_down.connect(anda.bind(1.0, 0.13))
	b.button_up.connect(anda.bind(0.0, 0.25))
	b.mouse_entered.connect(anda.bind(1.0, 0.18))
	b.mouse_exited.connect(anda.bind(0.0, 0.25))
	b.focus_entered.connect(anda.bind(1.0, 0.18))
	b.focus_exited.connect(anda.bind(0.0, 0.25))
	if sub != "":
		var l := Label.new()
		l.text = sub
		l.add_theme_font_override("font", mano())
		l.add_theme_font_size_override("font_size", int(tam * 0.68))
		l.add_theme_color_override("font_color", APAGADO)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
		l.add_theme_constant_override("outline_size", 4)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		l.offset_left = 8
		l.offset_top = -33
		l.offset_right = 700
		l.offset_bottom = 0
		b.add_child(l)

## La letra más grande que cabe en el hueco (los papeles largos no se salen de la hoja).
static func ajusta(l: Label, mayor: int, menor: int, hueco: Vector2) -> void:
	l.clip_text = true         # si no, la etiqueta crece con el texto y nunca «no cabe»
	l.size = hueco
	var t := mayor
	l.add_theme_font_size_override("font_size", t)
	while t > menor and alto(l) > hueco.y:
		t -= 1
		l.add_theme_font_size_override("font_size", t)
static func alto(l: Label) -> float:
	return l.get_line_count() * (l.get_line_height() + l.get_theme_constant("line_spacing"))

## Botones de la pantalla táctil: una aguada de tinta con su aro a mano, cada uno distinto.
## Se tiñen una vez (ocho dibujos de 144) y de ahí salen todos los tamaños.
static func redondo(r: float, k: int, tocado: bool) -> Texture2D:
	var cl := "r%d%s" % [k % 4, "t" if tocado else ""]
	const N := 144
	if not _c.has(cl):
		var o := Image.create(N, N, false, Image.FORMAT_RGBA8)
		for par in [["aguada", Color(0.42, 0.05, 0.035, 0.62) if tocado else Color(0.02, 0.02, 0.025, 0.42)], ["aro_%d" % (k % 4), Color(1.0, 0.86, 0.66, 0.95) if tocado else Color(0.93, 0.88, 0.77, 0.62)]]:
			var i := tex(par[0]).get_image()
			if i.is_compressed():
				i.decompress()
			i.clear_mipmaps()          # con ellos los datos no cuadran con el tamaño y el botón salía vacío
			i.convert(Image.FORMAT_RGBA8)
			i.resize(N, N, Image.INTERPOLATE_LANCZOS)
			var c: Color = par[1]
			var d := i.get_data()
			for q in range(0, d.size(), 4):
				d[q] = int(c.r * 255.0)
				d[q + 1] = int(c.g * 255.0)
				d[q + 2] = int(c.b * 255.0)
				d[q + 3] = int(d[q + 3] * c.a)
			o.blend_rect(Image.create_from_data(N, N, false, Image.FORMAT_RGBA8, d), Rect2i(0, 0, N, N), Vector2i.ZERO)
		_c[cl] = o
	var m: Image = _c[cl].duplicate()
	var s := maxi(8, int(r * 2.0))
	m.resize(s, s, Image.INTERPOLATE_CUBIC)
	return ImageTexture.create_from_image(m)

# ================================================================================================== que se mueva
## El título se escribe solo: la tinta sale de las letras y crece por las ramas. `k` 0-1; `luz`, lo que le da el relámpago o las velas.
const SH_TITULO := """shader_type canvas_item;
uniform sampler2D ruido : repeat_enable, filter_linear_mipmap;
uniform float k = 1.0;
uniform float luz = 1.0;
uniform float lineal = 0.0;
void fragment() {
	float n = texture(ruido, UV * vec2(2.6, 1.0)).r * 0.55 + texture(ruido, UV * vec2(9.0, 3.4)).r * 0.25;
	float m = n * 0.5 + abs(UV.y - 0.66) * 1.15 + abs(UV.x - 0.5) * 0.25;
	float f = k * 1.35;
	float a = smoothstep(m, m + 0.05, f);
	float fresca = 1.0 - smoothstep(m + 0.04, m + 0.34, f);
	vec4 c = texture(TEXTURE, UV);
	vec3 roja = vec3(0.52, 0.05, 0.035);
	roja = mix(roja, pow(roja, vec3(2.2)), lineal);
	COLOR = vec4(mix(c.rgb * COLOR.rgb * luz, roja, fresca), c.a * a * COLOR.a);
}"""
## En el teléfono (Vulkan con HDR 2D) los colores escritos en un sombreado van en lineal; en opengl3, tal cual.
static func lineal(_n: Node) -> float:
	return 1.0 if RenderingServer.get_current_rendering_method() != "gl_compatibility" and (Engine.get_main_loop() as SceneTree).root.use_hdr_2d else 0.0

static func revela(r: TextureRect, dura := 2.6) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GwCalidad.de_codigo(SH_TITULO)
	m.set_shader_parameter("lineal", lineal(r))
	m.set_shader_parameter("ruido", load("res://greywood/texturas/ruido.png"))
	r.material = m
	if dura > 0.0:
		m.set_shader_parameter("k", 0.0)
		var w := _tw(r)
		w.tween_method(func(v: float): m.set_shader_parameter("k", v), 0.0, 1.0, dura).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return m

static func _tw(n: Node) -> Tween:
	var w := n.create_tween()
	w.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	return w

## Lo que hay en una columna entra uno detrás de otro, desde la izquierda.
static func entra(l: Array, paso := 0.05, antes := 0.0, lejos := 34.0) -> void:
	var i := 0
	for c: Control in l:
		c.modulate.a = 0.0
		var t := antes + paso * i
		i += 1
		var w := _tw(c)
		w.tween_interval(t + 0.001)
		w.tween_callback(func():
			var x := c.position.x
			c.position.x = x - lejos
			var q := _tw(c).set_parallel()
			q.tween_property(c, "position:x", x, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			q.tween_property(c, "modulate:a", 1.0, 0.26))

# ================================================================================================== dibujos de los botones
const ICONOS := ["linterna", "agachar", "levantar", "usar", "lanzar", "examinar", "aliento", "curar", "flash", "extra", "poner", "cambiar", "campanilla", "cerilla", "proteger", "foto", "empujar", "quemar", "atras"]
static func icono(accion: String, texto: String) -> Texture2D:
	var n := accion
	if accion == "agachar" and texto == "LEVANTAR":
		n = "levantar"
	elif accion == "extra" and not texto.begins_with("BLOQUEAR"):
		n = "examinar" if texto.begins_with("MIRAR") or texto.begins_with("DEJAR") else "usar"
	return tex("ico_" + n) if n in ICONOS else null

## La barra de desplazamiento: una raya de tinta fina, no la gris de fábrica.
static func barras(si := true) -> void:
	var t := ThemeDB.get_default_theme()
	for e in ["scroll", "scroll_focus", "grabber", "grabber_highlight", "grabber_pressed"]:
		if not si:
			if _c.has("sb_" + e):
				t.set_stylebox(e, "VScrollBar", _c["sb_" + e])
			continue
		if not _c.has("sb_" + e) and t.has_stylebox(e, "VScrollBar"):
			_c["sb_" + e] = t.get_stylebox(e, "VScrollBar")
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(4)
		s.content_margin_left = 4
		s.content_margin_right = 4
		s.bg_color = Color(0.3, 0.2, 0.12, 0.14) if e.begins_with("scroll") else (Color(0.5, 0.09, 0.06, 0.95) if e == "grabber_pressed" else Color(0.38, 0.27, 0.18, 0.7))
		t.set_stylebox(e, "VScrollBar", s)

## La llama de la vela de la carga.
const SH_LLAMA := """shader_type canvas_item;
uniform float s = 0.0;
uniform float lineal = 0.0;
void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y);
	p.x += (sin(p.y * 4.0 + s * 5.3) * 0.10 + sin(p.y * 9.0 - s * 8.1) * 0.05) * p.y;
	float an = 0.56 * pow(max(p.y, 0.0), 0.42) * pow(max(1.0 - p.y, 0.0), 0.75) * 1.5;
	float d = abs(p.x) / max(an, 0.001);
	float a = (1.0 - smoothstep(0.55, 1.0, d)) * smoothstep(0.0, 0.07, p.y);
	float n = 1.0 - smoothstep(0.0, 0.75, d + abs(p.y - 0.34) * 0.9);
	vec3 c = mix(vec3(0.95, 0.32, 0.07), vec3(1.0, 0.93, 0.68), n);
	c = mix(vec3(0.16, 0.22, 0.6), c, smoothstep(0.03, 0.2, p.y));
	c = mix(c, pow(c, vec3(2.2)), lineal);
	COLOR = vec4(c, a * mix(0.55, 1.0, smoothstep(0.05, 0.25, p.y)));
}"""
