extends CanvasLayer
class_name GwGesto
## Las cosas que se hacen con el dedo: la vista se acerca y el dedo hace el gesto de verdad (tirar, frotar, dar vueltas,
## aguantar quieto, golpear). Lo que avanza depende de cuánto se mueve; el ruido, de lo deprisa. El juego no se para.
## El control está aparte: `mover(v)` (dedo, ratón o palanca), `golpe()` y `apoya` (dedo puesto).
##
## abrir({tipo, ojo, mira, meta, al, fin, …}):
##   tipo: "tira" (hacia `dir`, en pantalla) · "frota" (en cualquier sentido) · "gira" (en redondo) · "quieto" (dedo
##         puesto sin moverlo, `meta` segundos) · "golpes" (`meta` toques) · "ganzua" (`meta` dientes: se mueve a los
##         lados hasta donde más vibra y suena, y ahí se aguanta; `ang`: Callable(-1..1) mueve la horquilla)
##   meta: alturas de pantalla que hay que recorrer (o segundos, o toques) · al: Callable(k 0..1) cada fotograma
##   fin: Callable() al acabar · deja: Callable() si se suelta a medias · vuelve: cuánto retrocede por segundo al soltar
##   snd / cada: sonido y cada cuánto recorrido · oye: metros a los que se oye a toda prisa (0 = nada) · txt: qué hacer

## La mano que lo hace: [postura, desplazamiento respecto a `mira` (derecha, arriba, hacia los ojos), metros que recorre, lo que lleva]
const MANO := {
	"cepo": ["m_palma", Vector3(0.02, 0.05, 0.02), 0.0], "hilo": ["m_pinza", Vector3(0.01, 0.0, 0.02), 0.0], "trepar": ["m_puno", Vector3(0.05, 0.12, 0.04), 0.24],
	"abrir_cepo": ["m_palma", Vector3(0.06, 0.12, 0.02), 0.12], "lazo": ["m_puno", Vector3(0.08, -0.05, -0.5), 0.22], "red": ["m_puno", Vector3(0.08, -0.02, -0.5), 0.12],
	"tablas": ["m_palma", Vector3(0.08, 0.14, 0.05), 0.2], "borne": ["m_pinza", Vector3(0.0, 0.0, 0.02), 0.028], "llenar": ["m_puno", Vector3(0.05, 0.12, 0.12), 0.0, "bidon"],
	"arranque": ["m_tira", Vector3(0.04, 0.1, 0.12), 0.26], "tapar": ["m_pinza", Vector3(0.12, 0.2, 0.05), 0.24], "volver": ["m_palma", Vector3(-0.1, 0.0, 0.05), 0.2],
	"ganzua": ["m_pinza", Vector3(0.012, -0.012, 0.05), 0.012], "atar": ["m_tira", Vector3(0.0, 0.0, 0.05), 0.1], "mano": ["m_palma", Vector3(0.05, 0.03, 0.05), 0.0],
	"apartar": ["m_tira", Vector3(0.08, -0.1, 0.1), 0.2], "empapar": ["m_puno", Vector3(0.06, 0.15, 0.2), 0.12, "botella"], "hog1": ["m_pinza", Vector3(0.02, 0.02, 0.05), 0.14, "cerilla"],
	"hog2": []}

const TINTA := Color(0.9, 0.86, 0.76)
var juego: Node3D
var partida: GwPartida
var abierto := false
var k := 0.0
var apoya := false
var v := 0.0                   # velocidad del gesto, alturas de pantalla por segundo
var _g := {}
var _pide := Vector2.ZERO
var _t := 0.0
var _hecho := 0.0
var _snd := 0.0
var _t_oye := 0.0
var _cam: Camera3D
var _de: Transform3D
var _ang := INF
var _pos := Vector2.ZERO
var _dedo: Control
var _lbl: Label
var _pulso := 0.0
var _usos := {}

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	layer = 58
	_dedo = Control.new()
	_dedo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dedo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dedo.draw.connect(_dibuja)
	add_child(_dedo)
	_lbl = Label.new()
	_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_lbl.offset_left = -300
	_lbl.offset_right = 300
	_lbl.offset_top = -92
	_lbl.offset_bottom = -52
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.add_theme_font_size_override("font_size", 21)
	_lbl.add_theme_color_override("font_color", TINTA)
	_lbl.add_theme_constant_override("outline_size", 5)
	_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	add_child(_lbl)
	visible = false

func abrir(g: Dictionary) -> void:
	if abierto:
		return
	_g = g
	_gz = {}
	abierto = true
	visible = true
	k = clampf(float(g.get("k", 0.0)), 0.0, 1.0)
	_hecho = k * float(g["meta"])
	_t = 0.0
	v = 0.0
	_pide = Vector2.ZERO
	_ang = INF
	_snd = 0.0
	apoya = false
	_lbl.text = String(g.get("txt", ""))
	var pl: AetherPlayerFP = juego.player
	pl.frozen = true
	pl.velocity = Vector3.ZERO
	suelta_mando(juego)
	_cam = Camera3D.new()
	_cam.fov = pl.camera.fov
	_cam.keep_aspect = pl.camera.keep_aspect
	_cam.near = 0.03
	_cam.far = pl.camera.far
	_cam.cull_mask = pl.camera.cull_mask
	_cam.environment = pl.camera.environment
	juego.add_child(_cam)
	_de = pl.camera.global_transform
	_cam.global_transform = _de
	_cam.current = true
	_ma = Vector2.ZERO
	_mano = MANO.get(String(g.get("id", "")), [])
	if juego.evan and juego.evan.mano and not g.get("manos", false):
		if _mano.is_empty():
			juego.evan.mano.raiz.visible = false
		else:
			juego.evan.mano.al_gesto(_cam, _mano[0], _mano[3] if _mano.size() > 3 else "")
	_llama("al", k)

## El joystick que estuviera apretado se suelta (si no, al volver Evan seguiría andando solo).
static func suelta_mando(j: Node3D) -> void:
	var to: AetherTouchFP = j.touch
	if to:
		to._move_id = -1
		to._look_id = -1
		if to._base:
			to._base.visible = false
			to._dot.visible = false
	j.player.move_override = Vector2.ZERO
	j.player.run_override = false

func _llama(que: String, arg: Variant = null) -> void:
	var c: Variant = _g.get(que)
	if c is Callable and (c as Callable).is_valid():
		if arg == null:
			(c as Callable).call()
		else:
			(c as Callable).call(arg)

func cerrar(acaba := false) -> void:
	if not abierto:
		return
	abierto = false
	visible = false
	var pl: AetherPlayerFP = juego.player
	pl.frozen = false
	if juego.evan and juego.evan.mano:
		juego.evan.mano.fin_gesto()
	pl.camera.current = true
	if _cam:
		_cam.queue_free()
		_cam = null
	if juego.evan and juego.evan.mano:
		juego.evan.mano.raiz.visible = true
	if acaba:
		var id := String(_g.get("id", _g["tipo"]))
		_usos[id] = int(_usos.get(id, 0)) + 1
		_llama("fin")
	else:
		_llama("deja")

## La mano sigue al dedo: tira y vuelve a por más, frota, da la vuelta o se queda puesta.
var _mano := []
var _ma := Vector2.ZERO
func _mano_va(delta: float, tipo: String) -> void:
	if _mano.is_empty():
		return
	var l: float = _mano[2]
	match tipo:
		"gira":
			if _ang != INF:
				_ma = _ma.lerp(Vector2.from_angle(_ang) * l, minf(1.0, delta * 14.0))
		"ganzua":
			_ma = Vector2(float(_gz.get("a", 0.0)) * l, 0.0)
		_:
			_ma = (_ma + _pide * 0.55).limit_length(l)
			if not apoya and _pide == Vector2.ZERO:
				_ma = _ma.lerp(Vector2.ZERO, minf(1.0, delta * 7.0))
	var b := _cam.global_basis
	var o: Vector3 = _mano[1]
	var p: Vector3 = _g["mira"]
	if _g.has("camara"):                 # sin nada delante que tocar: respecto a los ojos
		p = _cam.global_position
	if _g.has("mano_en"):
		p = (_g["mano_en"] as Callable).call()
	juego.evan.mano.gesto_en(p + b.x * (o.x + _ma.x) + b.y * (o.y - _ma.y) + b.z * (o.z - _pulso * 0.04), delta)

func mover(m: Vector2) -> void:
	_pide += m

func golpe() -> void:
	if not abierto or _g["tipo"] != "golpes" or _t < 0.35:
		return
	_hecho += 1.0
	_pulso = 1.0
	_ruido(1.0, true)

func _input(ev: InputEvent) -> void:
	if not abierto:
		return
	var alto := float(get_viewport().get_visible_rect().size.y)
	if ev is InputEventScreenDrag:
		var e := ev as InputEventScreenDrag
		_pos = e.position
		mover(e.relative / alto)
		get_viewport().set_input_as_handled()
	elif ev is InputEventScreenTouch:
		var e := ev as InputEventScreenTouch
		if _boton(e.position):
			return
		apoya = e.pressed
		_pos = e.position
		_ang = INF
		if e.pressed:
			golpe()
		get_viewport().set_input_as_handled()
	elif not DisplayServer.is_touchscreen_available():
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			apoya = ev.pressed
			_pos = (ev as InputEventMouseButton).position
			_ang = INF
			if ev.pressed:
				golpe()
		elif ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
			_pos = (ev as InputEventMouseMotion).position
			mover((ev as InputEventMouseMotion).relative / alto)

## Los botones de la derecha (SOLTAR) siguen siendo botones.
func _boton(p: Vector2) -> bool:
	return juego.touch != null and juego.touch._on_button(p)

func tick(delta: float) -> void:
	if not abierto:
		return
	_t += delta
	var dm: GwDamian = juego.damian
	if partida.preso or partida.matando or dm.estado == GwDamian.S.GOLPE or Input.is_action_just_pressed("usar") and _t > 0.5 and not _g.get("fijo", false):
		cerrar()
		return
	var tipo := String(_g["tipo"])
	var j := Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if j.length() > 0.25:
		mover(j * delta * 0.9)
		apoya = true
	var d := 0.0
	match tipo:
		"tira":
			var dir: Vector2 = (_g.get("dir", Vector2.RIGHT) as Vector2).normalized()
			d = _pide.dot(dir)
			if not _g.get("atras", false):
				d = maxf(0.0, d)
		"frota":
			d = _pide.length()
		"gira":
			if apoya and _pide.length() > 0.0005:
				var a := (_pos - get_viewport().get_visible_rect().size * 0.5).angle()
				if j.length() > 0.25:
					a = j.angle()
				if _ang != INF:
					var dd := wrapf(a - _ang, -PI, PI) * float(_g.get("sentido", 1.0))
					d = maxf(0.0, dd) / TAU
				_ang = a
		"quieto":
			var firme := apoya and _pide.length() < delta * 0.5
			d = delta if firme else -delta * 2.0
			if apoya and not firme and _pide.length() > delta * 1.1:
				_llama("tiembla")
		"ganzua":
			_ganzua(delta)
	_mano_va(delta, tipo)
	_pide = Vector2.ZERO
	var tope := float(_g.get("tope", 1.6)) * delta
	if tipo in ["tira", "frota", "gira"]:
		d = clampf(d, -tope, tope)
	_hecho = clampf(_hecho + d, 0.0, float(_g["meta"]))
	v = lerpf(v, absf(d) / maxf(delta, 0.0001), minf(1.0, delta * 10.0))
	if not apoya and float(_g.get("vuelve", 0.0)) > 0.0:
		_hecho = maxf(0.0, _hecho - float(_g["vuelve"]) * delta)
	k = _hecho / float(_g["meta"])
	_pulso = maxf(0.0, _pulso - delta * 4.0)
	_llama("al", k)
	# ruido: cada tanto recorrido, más fuerte cuanto más deprisa
	if tipo in ["tira", "frota", "gira"] and absf(d) > 0.0:
		_snd += absf(d)
		if _snd > float(_g.get("cada", 0.22)):
			_snd = 0.0
			_ruido(clampf(v / 1.1, 0.0, 1.0), false)
	_t_oye -= delta
	# la vista
	if _g.has("camara"):
		_cam.global_transform = _de.interpolate_with((_g["camara"] as Callable).call(), smoothstep(0.0, 0.4, _t))
		_dedo.queue_redraw()
		if k >= 1.0:
			cerrar(true)
		return
	var ojo: Vector3 = _g["ojo"]
	var mira: Vector3 = _g["mira"]
	var arriba := Vector3.UP if absf((mira - ojo).normalized().y) < 0.97 else (-_de.basis.z).slide(Vector3.UP).normalized()
	var hasta := Transform3D(Basis(), ojo + Vector3(sin(_t * 1.3) * 0.004, sin(_t * 1.9) * 0.003 - _pulso * 0.01, 0)).looking_at(mira, arriba)
	_cam.global_transform = _de.interpolate_with(hasta, smoothstep(0.0, 0.55, _t))
	_dedo.queue_redraw()
	if k >= 1.0:
		cerrar(true)

var _gz := {}
func _ganzua(delta: float) -> void:
	if _gz.is_empty():
		_gz = {"n": 0, "a": 0.0, "bien": randf_range(0.25, 0.8) * (1.0 if randf() < 0.5 else -1.0), "t": 0.0, "v": 0.0}
	var dx := _pide.x
	_gz["a"] = clampf(float(_gz["a"]) + dx * 1.7, -1.0, 1.0)
	var lejos := absf(float(_gz["a"]) - float(_gz["bien"]))
	var cerca := clampf(1.0 - lejos / 0.45, 0.0, 1.0)
	var p: Vector3 = _g["mira"]
	_gz["v"] = float(_gz["v"]) - delta
	if apoya and cerca > 0.04 and float(_gz["v"]) <= 0.0:
		_gz["v"] = lerpf(0.34, 0.055, cerca)
		partida.vibrar(9, 0.15 + cerca * 0.6)
		ZarekSonido.en(juego, "gw_clic", p, lerpf(-26.0, -11.0, cerca), 6.0, lerpf(1.1, 1.9, cerca))
	if apoya and lejos < 0.1 and absf(dx) < delta * 0.35:
		_gz["t"] = float(_gz["t"]) + delta
	else:
		_gz["t"] = maxf(0.0, float(_gz["t"]) - delta * 1.5)
	# a lo bruto, se escapa y suena
	if absf(dx) > delta * 2.6 and _t_oye <= 0.0:
		_t_oye = 0.5
		ZarekSonido.en(juego, "pomo_cerrado", p, -8.0, 14.0, 1.4)
		juego.damian.oir(p, float(_g.get("oye", 8.0)))
		_gz["t"] = 0.0
	if float(_gz["t"]) > 0.75:
		_gz["n"] = int(_gz["n"]) + 1
		_gz["t"] = 0.0
		_gz["bien"] = clampf(-signf(float(_gz["bien"])) * randf_range(0.2, 0.85), -0.85, 0.85)
		_pulso = 1.0
		ZarekSonido.en(juego, "gw_clac", p, -8.0, 10.0, 1.3)
		partida.vibrar(45, 0.8)
	_hecho = float(_gz["n"]) + float(_gz["t"]) / 0.75 * 0.98
	_llama("ang", float(_gz["a"]) + sin(_t * 70.0) * 0.02 * cerca)

func _ruido(f: float, toque: bool) -> void:
	var p: Vector3 = _g["mira"]
	if _g.has("snd"):
		ZarekSonido.en(juego, String(_g["snd"]), p, lerpf(-14.0, 0.0, f) + float(_g.get("vol", 0.0)), 24.0, lerpf(0.85, 1.12, f) * float(_g.get("tono", 1.0)))
	partida.vibrar(14 if not toque else 40, clampf(0.15 + f * 0.5, 0.1, 0.8))
	var r := float(_g.get("oye", 0.0)) * (f if not toque else 1.0)
	if r > 2.0 and (_t_oye <= 0.0 or toque):
		_t_oye = 0.45
		juego.damian.oir(p, r)

## Una pista del gesto: un dedo que lo hace, tenue, hasta que se ha aprendido.
func _dibuja() -> void:
	var r := _dedo.size
	var c := r * 0.5 + Vector2(0, r.y * 0.16)
	var veces := int(_usos.get(String(_g.get("id", _g.get("tipo", ""))), 0))
	var al := (0.5 if veces < 2 else 0.16) * (1.0 - clampf(k * 2.0, 0.0, 0.75)) * smoothstep(0.3, 0.9, _t)
	var col := Color(TINTA, al)
	var f := fmod(_t * 0.75, 1.0)
	var e := r.y * 0.17
	match String(_g.get("tipo", "")):
		"tira":
			var d: Vector2 = (_g.get("dir", Vector2.RIGHT) as Vector2).normalized()
			_dedo.draw_line(c - d * e, c + d * e, Color(col, al * 0.4), 3.0, true)
			_dedo.draw_line(c + d * e, c + d * e - d.rotated(0.6) * 16.0, Color(col, al * 0.6), 3.0, true)
			_dedo.draw_line(c + d * e, c + d * e - d.rotated(-0.6) * 16.0, Color(col, al * 0.6), 3.0, true)
			_punta(c + d * lerpf(-e, e, smoothstep(0.0, 1.0, f)), col)
		"frota":
			_dedo.draw_line(c - Vector2(e, 0), c + Vector2(e, 0), Color(col, al * 0.4), 3.0, true)
			_punta(c + Vector2(sin(f * TAU) * e, 0), col)
		"gira":
			_dedo.draw_arc(r * 0.5, e, 0, TAU, 48, Color(col, al * 0.4), 3.0, true)
			_punta(r * 0.5 + Vector2.from_angle(f * TAU * float(_g.get("sentido", 1.0))) * e, col)
		"quieto":
			_dedo.draw_arc(c, 34.0, -PI / 2, -PI / 2 + TAU * k, 40, Color(col, 0.5), 4.0, true)
			_punta(c, col)
		"ganzua":
			_dedo.draw_line(c - Vector2(e * 1.4, 0), c + Vector2(e * 1.4, 0), Color(col, al * 0.4), 3.0, true)
			_punta(c + Vector2(float(_gz.get("a", 0.0)) * e * 1.4, 0), Color(col, 0.5))
			var me := int(_g["meta"])
			for i in me:
				var q := c + Vector2((i - (me - 1) * 0.5) * 30.0, 46.0)
				if i < int(_gz.get("n", 0)):
					_dedo.draw_circle(q, 7.0, Color(TINTA, 0.85), true, -1.0, true)
				else:
					_dedo.draw_arc(q, 7.0, 0, TAU, 20, Color(TINTA, 0.6), 2.0, true)
		"golpes":
			_punta(c, Color(col, al * (1.0 if f < 0.4 else 0.35)))

func _punta(p: Vector2, col: Color) -> void:
	_dedo.draw_circle(p, 17.0, Color(col, col.a * 0.5), true, -1.0, true)
	_dedo.draw_arc(p, 22.0, 0, TAU, 28, col, 2.0, true)
