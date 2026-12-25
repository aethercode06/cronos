class_name GwBurbujas
extends CanvasLayer
## Todo lo que el juego te dice, en burbujas que se tocan (el usuario: «una burbujita que presente el mensaje y la quites cuando quieras,
## con una bonita animación»). Un globo de tinta salta en la pantalla, de él se desdobla un papel y la frase se escribe sola.
## - Abajo, lo que Evan piensa (`di`): se quita tocándolo o tirando de él con el dedo. Si no lo tocas, al rato se encoge y se guarda en el
##   buzón (un globo pequeño a la izquierda, con cuántos hay): tocarlo los enseña todos.
## - Arriba, los consejos (`consejo`) y la guía de los controles (`empieza_guia`): NO se van solos; un aro señala el botón del que hablan.
##   Si te persiguen se apartan y vuelven después.
## Los toques se leen aquí (`_input`), también los de la misión (mision.gd): con un pulgar en el mando, la interfaz de Godot no veía el otro dedo.
const GUIA := [
	["Arrastra el dedo por este lado para mirar", "Mueve el ratón para mirar", "mira"],
	["Pon el dedo en este lado y muévelo para andar", "Anda con W A S D", "anda"],
	["Empuja hasta el borde para correr. Correr hace ruido", "Corre con MAYÚSCULAS. Correr hace ruido", "corre"],
	["LUZ apaga y enciende la linterna. Sin ella te ven peor", "La linterna, con F. Sin ella te ven peor", "linterna"],
	["Con AGACHAR vas más lento, pero casi no haces ruido", "Agáchate con C: más lento, casi sin ruido", "agachar"],
	["Acércate a las cosas: USAR dice qué puedes hacer con ellas", "Acércate a las cosas y usa E", "usar"]]

var juego: Node3D
var partida: GwPartida
var abajo: Globo
var arriba: Globo
var cola: Array = []           # consejos que esperan su turno
var guardados: Array = []      # lo último que se ha dicho, para el buzón
var sin_leer := 0
var paso_guia := -1
var _g := {}
var _raiz: Control
var _aros: Control
var _buzon: Control
var _lista: PanelContainer
var _lista_l: Label
var _t := 0.0
var _late := 0.0
var _dedos := {}               # dedo → globo que tiene cogido
var _pide: Array = []          # botones que hay que señalar
var _descanso := 0.0

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	layer = 64
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)
	_aros = Control.new()
	_aros.set_anchors_preset(Control.PRESET_FULL_RECT)
	_aros.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aros.draw.connect(_dibuja_aros)
	_raiz.add_child(_aros)
	_buzon = Control.new()
	_buzon.position = Vector2(26, 122)
	_buzon.size = Vector2(62, 62)
	_buzon.pivot_offset = Vector2(31, 31)
	_buzon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_buzon.draw.connect(_dibuja_buzon)
	_buzon.visible = false
	_raiz.add_child(_buzon)
	_lista = PanelContainer.new()
	_lista.add_theme_stylebox_override("panel", GwArte.papelito("nota", Vector2(48, 34), 0.88))
	_lista.position = Vector2(56, 150)
	_lista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lista.visible = false
	_raiz.add_child(_lista)
	_lista_l = Label.new()
	_lista_l.add_theme_font_override("font", GwArte.mano())
	_lista_l.add_theme_font_size_override("font_size", 29)
	_lista_l.add_theme_color_override("font_color", GwArte.TINTA)
	_lista_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lista_l.custom_minimum_size.x = 600
	_lista.add_child(_lista_l)
	if juego.touch:
		juego.touch.tapa = tapa

# ================================================================================================== decir
func _letra() -> float:
	return float(partida.ajustes.v.get("letra", 1.0)) if partida.ajustes else 1.0

## Lo que Evan piensa o le pasa. Lo nuevo sustituye a lo de antes.
func di(txt: String) -> void:
	if txt == "":
		return
	if abajo and abajo.viva() and abajo.texto == txt:
		abajo.t_vista = 0.0
		return
	if abajo:
		if abajo.viva():
			_guarda(abajo.texto, false)
		abajo.vete(Globo.CORTE)
	abajo = Globo.new()
	_raiz.add_child(abajo)
	abajo.monta(txt, "nota", 33.0 * _letra(), 760.0)
	abajo.centra = Vector2(0.5, 1.0)
	abajo.borde = 54.0
	abajo.dura = clampf(4.0 + txt.length() / 9.0, 7.0, 17.0)
	_suena("pagina", -13.0, 1.35)

## Una ayuda de cómo se juega: espera a que la quites.
func consejo(txt: String) -> void:
	for c in cola:
		if c == txt:
			return
	cola.append(txt)

func empieza_guia() -> void:
	paso_guia = 0
	_g = {}

## Fuera todo (una escena necesita la pantalla limpia).
func calla() -> void:
	if abajo:
		abajo.vete(Globo.CORTE)
		abajo = null

func _guarda(txt: String, leido: bool) -> void:
	guardados.erase(txt)
	guardados.append(txt)
	while guardados.size() > 7:
		guardados.pop_front()
	if not leido:
		sin_leer = mini(sin_leer + 1, guardados.size())
		_late = 1.0

func _suena(n: String, db: float, tono: float) -> void:
	if juego.player:
		ZarekSonido.en(juego, n, juego.player.camera.global_position + Vector3(0, -0.3, 0), db, 6.0, tono)

func peligro() -> bool:
	var dm: GwDamian = juego.damian
	return dm != null and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE] or juego.madre != null and juego.madre.cerca() > 0.45

func libre() -> bool:
	return partida.jugando and partida.menu == null and not partida.foto.escena and partida.fin == "" and not partida.matando and not partida.diario.abierto \
		and not juego.historia.panel.visible and partida.acertijos.activo == "" and not partida.camara.abierta and not partida.refugio.abierto and not partida.relato.corte.abierto \
		and not partida.mision.oculta and partida._negro.color.a < 0.5

# ================================================================================================== cada fotograma
func _process(delta: float) -> void:
	if partida == null or partida.mision == null or partida.relato == null:
		return
	_t += delta
	var hay := libre()
	_raiz.visible = hay
	if not hay:
		return
	var tam := _raiz.size
	var pel := peligro()
	if abajo:
		if not is_instance_valid(abajo):
			abajo = null
		elif abajo.viva() and abajo.t_vista > (minf(abajo.dura, 5.0) if pel else abajo.dura) and not abajo.cogida:
			_guarda(abajo.texto, false)
			abajo.meta = _buzon.position + _buzon.size * 0.5
			abajo.vete(Globo.GUARDA)
			abajo = null
	_arriba(delta, pel)
	if arriba and is_instance_valid(arriba):      # sin pisar la tarjeta de la misión si está abierta
		var mt: Control = partida.mision._tarjeta
		var y := mt.position.y + mt.size.y + 20.0 if mt.visible and (tam.x - arriba.size.x) * 0.5 < mt.position.x + mt.size.x + 10.0 else 118.0
		arriba.borde = lerpf(arriba.borde, maxf(118.0, y), minf(1.0, delta * 10.0))
	for g in _raiz.get_children():
		if g is Globo:
			g.tick(delta, tam)
	# el buzón
	_late = maxf(0.0, _late - delta * 0.7)
	_buzon.visible = sin_leer > 0 or _lista.visible
	_buzon.scale = Vector2.ONE * (1.0 + 0.28 * _late * absf(sin(_t * 9.0)))
	_buzon.modulate.a = 1.0 if _late > 0.0 or _lista.visible else 0.78
	if _buzon.visible:
		_buzon.queue_redraw()
	if _lista.visible and (pel or partida.mision.en_cartel()):
		_lista.visible = false
	_aros.queue_redraw()

## Arriba: la misión tiene preferencia (mision.gd); luego la guía de los controles y luego los consejos.
func _arriba(delta: float, pel: bool) -> void:
	var mi: GwMision = partida.mision
	var estorba: bool = pel or partida.preso or mi.en_cartel() or mi.actual.has("urge") or partida._lbl_cap.get_parent().modulate.a > 0.05 \
		or paso_guia > 0 and not juego.historia.escondido.is_empty()
	_descanso = maxf(0.0, _descanso - delta)
	if arriba and not is_instance_valid(arriba):
		arriba = null
	if estorba:
		if arriba:
			if arriba.has_meta("consejo") and arriba.viva():
				cola.push_front(arriba.texto)
			arriba.vete(Globo.CORTE)
			arriba = null
			_g = {}
			_pide = []
		_descanso = 1.2
		return
	if paso_guia >= 0:
		_guia(delta)
		return
	if arriba == null:
		_pide = []
		if not cola.is_empty() and _descanso <= 0.0:
			arriba = _globo_arriba(cola.pop_front(), "consejo")
			arriba.set_meta("consejo", true)
			_pide = _botones(arriba.texto)
	elif arriba.has_meta("consejo"):
		# si pulsa el botón del que habla, ya lo ha entendido
		for a: String in _pide:
			if arriba.t_vista > 1.5 and InputMap.has_action(a) and Input.is_action_just_pressed(a):
				arriba.sello = true
				arriba.vete(Globo.HECHO)
				_quitada(arriba)
				break

func _globo_arriba(txt: String, cab: String) -> Globo:
	var g := Globo.new()
	_raiz.add_child(g)
	g.monta(txt, "aviso", 35.0 * _letra(), 720.0, cab, "tócalo para quitarlo")
	g.centra = Vector2(0.5, 0.0)
	g.borde = 118.0
	_suena("gw_clic", -12.0, 0.8)
	_suena("pagina", -9.0, 1.1)
	return g

## Los botones que nombra una frase: «AGACHAR», «LUZ»…
func _botones(txt: String) -> Array:
	var r := []
	if juego.touch == null or not juego.touch.enabled():
		return r
	for b in juego.touch.buttons:
		var n := String(b[1])
		var i := txt.find(n)
		if n.length() > 2 and i >= 0 and (i + n.length() >= txt.length() or not txt[i + n.length()].to_upper() != txt[i + n.length()].to_lower() or txt[i + n.length()] in [" ", ".", ",", ":"]):
			r.append(b[0])
	return r

# ================================================================================================== la guía de los controles
func _guia(delta: float) -> void:
	var pl: AetherPlayerFP = juego.player
	var tactil: bool = juego.touch != null and juego.touch.enabled()
	var x: Array = GUIA[paso_guia]
	if _g.is_empty():
		if _descanso > 0.0:
			return
		_g = {"yaw": pl.rotation.y, "p": pl.global_position, "luz": juego.flash.visible, "corre": 0.0, "h": -1.0, "t": 0.0}
		arriba = _globo_arriba(String(x[0 if tactil else 1]), "aprende · %d de %d" % [paso_guia + 1, GUIA.size()])
		arriba.pasos = Vector2i(paso_guia, GUIA.size())
		_pide = [String(x[2])]
	_g["t"] = float(_g["t"]) + delta
	if pl.running:
		_g["corre"] = float(_g["corre"]) + delta
	if float(_g["h"]) < 0.0:
		var bien := false
		match paso_guia:
			0: bien = absf(wrapf(pl.rotation.y - float(_g["yaw"]), -PI, PI)) > 0.5
			1: bien = pl.global_position.distance_to(_g["p"]) > 2.0
			2: bien = float(_g["corre"]) > 0.7
			3: bien = juego.flash.visible != bool(_g["luz"])
			4: bien = pl.crouching
			5: bien = Input.is_action_just_pressed("usar")
		var quitada: bool = arriba == null or not arriba.viva()
		if bien and float(_g["t"]) > 0.9 or quitada:
			_g["h"] = 0.0
			_pide = []
			if arriba and arriba.viva():
				arriba.sello = true
				arriba.vete(Globo.HECHO)
				_suena("gw_clic", -6.0, 1.5)
				partida.vibrar(30, 0.4)
	else:
		_g["h"] = float(_g["h"]) + delta
		if float(_g["h"]) > 1.25:
			arriba = null
			_g = {}
			paso_guia += 1
			if paso_guia == 3 and partida.sin_linterna:      # todavía no hay linterna que encender
				paso_guia = 4
			if paso_guia >= GUIA.size():
				paso_guia = -1
				Aether.save.set_value("gw_guia", true)

# ================================================================================================== el dedo
func _globos() -> Array:
	var r := []
	for g in [arriba, abajo]:
		if g != null and is_instance_valid(g) and g.viva():
			r.append(g)
	return r

## ¿Hay algo que se toca bajo el dedo? (AetherTouchFP: entonces no sale el mando ni gira la vista)
func tapa(p: Vector2) -> bool:
	if partida == null or partida.mision == null or not _raiz.visible:
		return false
	for g: Globo in _globos():
		if g.zona().has_point(p):
			return true
	return _buzon.visible and _buzon.get_rect().grow(12.0).has_point(p) or _lista.visible and _lista.get_rect().has_point(p) or partida.mision.encima(p)

var _puestos := {}             # dedos que hay en la pantalla
func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		var otro := false
		for k in _puestos:
			otro = otro or k != e.index
		if e.pressed:
			_puestos[e.index] = true
		else:
			_puestos.erase(e.index)
		# con un pulgar en el mando, los botones de arriba (DIARIO, pausa) no notan el otro dedo: Godot solo hace de ratón con el primero
		if e.pressed and otro and _raiz.visible and partida:
			for b: Button in [partida._btn_pausa, partida.diario._boton]:
				if b and b.is_visible_in_tree() and b.get_global_rect().grow(8.0).has_point(e.position):
					get_viewport().set_input_as_handled()
					b.pressed.emit()
					return
	if partida == null or partida.mision == null or not _raiz.visible:
		return
	var i := -1
	var p := Vector2.ZERO
	var baja := false
	var sube := false
	if e is InputEventScreenTouch:
		i = e.index
		p = e.position
		baja = e.pressed
		sube = not e.pressed
	elif e is InputEventScreenDrag:
		if _dedos.has(e.index) and is_instance_valid(_dedos[e.index]):
			_dedos[e.index].arrastra(e.relative.x)
		return
	elif e is InputEventMouseButton and e.device != InputEvent.DEVICE_ID_EMULATION and e.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		i = 99
		p = e.position
		baja = e.pressed
		sube = not e.pressed
	if baja:
		for g: Globo in _globos():
			if g.zona().has_point(p):
				_dedos[i] = g
				g.coge()
				get_viewport().set_input_as_handled()
				return
		if _lista.visible or _buzon.visible and _buzon.get_rect().grow(12.0).has_point(p):
			if _lista.visible and not _lista.get_rect().has_point(p) and not _buzon.get_rect().grow(12.0).has_point(p):
				return
			_abre_buzon(not _lista.visible)
			get_viewport().set_input_as_handled()
			return
		if partida.mision.encima(p):
			partida.mision.toque(p)
			get_viewport().set_input_as_handled()
	elif sube and _dedos.has(i):
		var g = _dedos[i]
		_dedos.erase(i)
		if is_instance_valid(g) and g.viva() and g.suelta():
			_suena("pagina", -12.0, 1.6)
			partida.vibrar(18, 0.3)
			_quitada(g)

func _quitada(g: Globo) -> void:
	_guarda(g.texto, true)
	if g == abajo:
		abajo = null
	elif g == arriba and paso_guia < 0:
		arriba = null
		_descanso = 0.9

func _abre_buzon(si: bool) -> void:
	_lista.visible = si
	sin_leer = 0
	_suena("pagina", -9.0, 1.0)
	if si:
		var r := guardados.duplicate()
		r.reverse()
		_lista_l.text = "\n".join(PackedStringArray(r.map(func(x): return "—  " + String(x))))
		_lista.reset_size()
		_lista.pivot_offset = Vector2.ZERO
		_lista.scale = Vector2(0.05, 0.4)
		var w := create_tween()
		w.tween_property(_lista, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ================================================================================================== los dibujos
func _dibuja_buzon() -> void:
	var r := Rect2(Vector2.ZERO, _buzon.size)
	_buzon.draw_texture_rect(GwArte.tex("aguada"), r, false, Color(0.02, 0.02, 0.025, 0.86))
	_buzon.draw_texture_rect(GwArte.tex("aro_2"), r, false, Color(GwArte.HUESO, 0.9))
	var f := GwArte.mano()
	var t := str(sin_leer) if sin_leer > 0 else "x"
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
	_buzon.draw_string(f, Vector2(31.0 - w * 0.5, 44.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, GwArte.HUESO)

## Un aro que late sobre el botón del que se habla, o un dedo que enseña el gesto.
func _dibuja_aros() -> void:
	if arriba == null or not is_instance_valid(arriba) or not arriba.viva() or _pide.is_empty() or juego.touch == null or not juego.touch.enabled():
		return
	var tam := _aros.size
	var to: AetherTouchFP = juego.touch
	for a: String in _pide:
		var k := fmod(_t, 1.7) / 1.7
		if a in ["mira", "anda", "corre"]:
			var izq: bool = (a != "mira") != to.zurdo
			var c := Vector2(tam.x * (0.2 if izq else 0.68), tam.y * (0.70 if izq else 0.52))
			var de := Vector2(-110, 0) if a == "mira" else Vector2(0, 26)
			var ha := Vector2(110, 0) if a == "mira" else Vector2(0, -52 if a == "anda" else -104)
			if a != "mira":
				_aros.draw_texture_rect(GwArte.tex("aro_1"), Rect2(c - Vector2(110, 110), Vector2(220, 220)), false, Color(1.0, 0.45, 0.35, 0.75) if a == "corre" else Color(GwArte.HUESO, 0.55))
			var e := smoothstep(0.12, 0.72, k)
			var al := smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.82, 1.0, k))
			var q := c + de.lerp(ha, e)
			for n in 7:      # la estela
				var e2 := smoothstep(0.12, 0.72, k - 0.03 * (n + 1))
				_aros.draw_circle(c + de.lerp(ha, e2), 26.0 - 3.0 * n, Color(1.0, 0.86, 0.6, 0.10 * al))
			_aros.draw_circle(q, 30.0, Color(1.0, 0.93, 0.8, 0.50 * al))
			_aros.draw_arc(q, 31.0, 0.0, TAU, 32, Color(1.0, 0.97, 0.9, 0.9 * al), 3.0, true)
			continue
		for b in to._btns:
			if b.action != a or not b.visible:
				continue
			var r: float = (b.shape as CircleShape2D).radius
			var c2: Vector2 = b.position + Vector2(r, r)
			for n in 2:
				var u := fmod(_t * 0.75 + 0.5 * n, 1.0)
				var rr := r * (1.0 + 0.55 * u)
				_aros.draw_texture_rect(GwArte.tex("aro_%d" % n), Rect2(c2 - Vector2(rr, rr), Vector2(rr, rr) * 2.0), false, Color(1.0, 0.80, 0.42, 1.0 - u))

# ================================================================================================== un globo
class Globo extends Control:
	enum { CORTE, FUERA, GUARDA, HECHO }
	const R := 78.0
	var texto := ""
	var dura := INF
	var centra := Vector2(0.5, 1.0)      # a qué borde se arrima
	var borde := 60.0
	var t_vista := 0.0
	var cogida := false
	var sello := false                    # hecho: se le pone el visto
	var pasos := Vector2i(-1, 0)
	var meta := Vector2.INF               # adónde vuela al guardarse
	var _t := 0.0
	var _sale := -1.0
	var _como := 0
	var _arr := 0.0
	var _arrv := 0.0
	var _v := 0.0
	var _movido := 0.0
	var _hoja: PanelContainer
	var _l: Label
	var _pie: Label
	var _icono := "aviso"
	var _bola: Control
	var _gotas: Array = []

	static func rebote(k: float) -> float:
		var u := clampf(k, 0.0, 1.0) - 1.0
		return 1.0 + 2.9 * u * u * u + 1.9 * u * u

	func monta(txt: String, icono: String, tam: float, ancho: float, cab := "", pie := "") -> void:
		texto = txt
		_icono = icono
		mouse_filter = MOUSE_FILTER_IGNORE
		_hoja = PanelContainer.new()
		var es := GwArte.papelito("nota", Vector2(34, 22 if cab == "" else 32), 0.88)
		es.content_margin_left = R * 0.5 + 22.0
		es.content_margin_right = 66.0
		_hoja.add_theme_stylebox_override("panel", es)
		_hoja.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_hoja)
		var v := VBoxContainer.new()
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 0)
		v.mouse_filter = MOUSE_FILTER_IGNORE
		_hoja.add_child(v)
		if cab != "":
			_etq(cab, 23, GwArte.TINTA_ROJA, v)
		_l = _etq(txt, int(tam), GwArte.TINTA, v)
		_l.add_theme_constant_override("line_spacing", -4)
		var f := GwArte.mano()
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(tam)).x + 6.0
		if w > ancho - 130.0:
			_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			w = ancho - 130.0
		_l.custom_minimum_size.x = maxf(w, 150.0)
		if pie != "":
			_pie = _etq(pie, 21, Color(0.30, 0.2, 0.13), v)
		_hoja.custom_minimum_size.y = R
		_l.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING      # el papel ya tiene su tamaño mientras se escribe
		_l.visible_characters = 0
		_bola = Control.new()
		_bola.size = Vector2(R, R)
		_bola.pivot_offset = _bola.size * 0.5
		_bola.mouse_filter = MOUSE_FILTER_IGNORE
		_bola.draw.connect(_dibuja)
		add_child(_bola)
		var x := Control.new()      # la equis de la esquina
		x.mouse_filter = MOUSE_FILTER_IGNORE
		x.name = "Equis"
		x.draw.connect(func():
			var c := Color(GwArte.TINTA_ROJA, 0.85)
			x.draw_line(Vector2(-9, -8), Vector2(9, 9), c, 4.0, true)
			x.draw_line(Vector2(9, -9), Vector2(-8, 9), c, 4.0, true))
		add_child(x)
		modulate.a = 0.0

	func _etq(t: String, tam: int, col: Color, en: Control) -> Label:
		var l := Label.new()
		l.text = t
		l.add_theme_font_override("font", GwArte.mano())
		l.add_theme_font_size_override("font_size", tam)
		l.add_theme_color_override("font_color", col)
		l.mouse_filter = MOUSE_FILTER_IGNORE
		en.add_child(l)
		return l

	func viva() -> bool:
		return _sale < 0.0 and not is_queued_for_deletion()
	func zona() -> Rect2:
		return Rect2(position, size).grow(14.0)
	func coge() -> void:
		cogida = true
		_movido = 0.0
	func arrastra(dx: float) -> void:
		_arr += dx
		_v = lerpf(_v, dx * 60.0, 0.4)
		_movido += absf(dx)
	## ¿Se quita? Un toque, o un tirón de lado; si solo se movió un poco, vuelve a su sitio.
	func suelta() -> bool:
		cogida = false
		if _movido > 22.0 and absf(_arr) < 85.0 and absf(_v) < 700.0:
			return false
		vete(FUERA)
		return true

	func vete(como: int) -> void:
		if _sale >= 0.0:
			return
		_sale = 0.0
		_como = como
		if como == FUERA:
			for i in 9:
				_gotas.append([randf_range(0.0, TAU), randf_range(60.0, 210.0), randf_range(3.0, 8.0)])

	func tick(delta: float, tam: Vector2) -> void:
		_t += delta
		_hoja.reset_size()
		_hoja.position = Vector2(R * 0.5, 0)
		size = Vector2(R * 0.5 + _hoja.size.x, _hoja.size.y)
		_bola.position = Vector2(0, (size.y - R) * 0.5)
		var eq: Control = get_node("Equis")
		eq.position = Vector2(size.x - 36.0, size.y * 0.5)
		pivot_offset = size * 0.5
		if not cogida:
			_arrv += (-_arr * 190.0 - _arrv * 17.0) * delta
			_arr += _arrv * delta
		var base := Vector2((tam.x - size.x) * centra.x, borde if centra.y == 0.0 else tam.y - borde - size.y)
		position = base + Vector2(_arr, sin(_t * 1.7) * 2.5)
		rotation = clampf(_arr * 0.0009, -0.3, 0.3) + sin(_t * 1.1) * 0.004
		# entra: salta la bola, se desdobla el papel, se escribe la frase
		var kb := clampf(_t / 0.34, 0.0, 1.0)
		var kh := clampf((_t - 0.17) / 0.36, 0.0, 1.0)
		var bola := rebote(kb)
		var hoja := rebote(kh) if kh > 0.0 else 0.0
		modulate.a = clampf(_t * 9.0, 0.0, 1.0)
		if _t > 0.36 and _l.visible_characters >= 0:
			var n := int((_t - 0.36) * 62.0)
			_l.visible_characters = n if n < texto.length() else -1
		if _l.visible_characters < 0:
			t_vista += delta
		if _pie:
			_pie.modulate.a = clampf(t_vista * 1.5, 0.0, 1.0) * (0.78 + 0.22 * sin(_t * 3.4))
		eq.modulate.a = kh
		# sale
		if _sale >= 0.0:
			_sale += delta
			_l.visible_characters = -1
			match _como:
				CORTE:
					modulate.a = 1.0 - clampf(_sale / 0.16, 0.0, 1.0)
					position.y += _sale * 90.0
					if _sale > 0.16:
						queue_free()
				FUERA, HECHO:
					var s := _sale - (0.75 if _como == HECHO else 0.0)
					if s > 0.0:
						if absf(_arr) > 85.0 or absf(_v) > 700.0:      # tirada de lado
							_arr += signf(_arr) * delta * 2600.0
							modulate.a = 1.0 - clampf(s / 0.24, 0.0, 1.0)
						else:      # se dobla sobre la bola y la bola revienta
							hoja = 1.0 + 0.05 * sin(clampf(s / 0.07, 0.0, 1.0) * PI) if s < 0.07 else 1.0 - smoothstep(0.07, 0.22, s)
							bola = 1.0 + 0.45 * smoothstep(0.16, 0.30, s)
							_bola.modulate.a = 1.0 - smoothstep(0.24, 0.33, s)
							eq.modulate.a = 0.0
						if s > 0.6:
							queue_free()
					elif _como == HECHO:
						bola = 1.0 + 0.3 * sin(clampf(_sale / 0.3, 0.0, 1.0) * PI)
				GUARDA:
					var k := smoothstep(0.0, 0.5, _sale)
					hoja = 1.0 - smoothstep(0.0, 0.24, _sale)
					eq.modulate.a = 0.0
					if meta != Vector2.INF:
						position = position.lerp(meta - Vector2(R * 0.5, size.y * 0.5), k)
					bola = lerpf(1.0, 0.7, k)
					modulate.a = 1.0 - smoothstep(0.42, 0.52, _sale)
					if _sale > 0.52:
						queue_free()
		_hoja.pivot_offset = Vector2(0, size.y * 0.5)
		_hoja.scale = Vector2(maxf(0.001, hoja), lerpf(0.5, 1.0, clampf(hoja, 0.0, 1.0)))
		_hoja.visible = hoja > 0.01
		_bola.scale = Vector2.ONE * maxf(0.001, bola)
		_bola.queue_redraw()

	func _dibuja() -> void:
		var r := Rect2(Vector2.ZERO, Vector2(R, R))
		_bola.draw_texture_rect(GwArte.tex("aguada"), r.grow(-1.0), false, Color(0.02, 0.02, 0.025, 0.95))
		var col := Color(1.0, 0.83, 0.45) if _icono == "aviso" else GwArte.HUESO
		_bola.draw_texture_rect(GwArte.tex("aro_1" if _icono == "aviso" else "aro_3"), r, false, col)
		var c := Vector2(R, R) * 0.5
		if sello:
			visto(_bola, c, 1.0, clampf(_sale / 0.28, 0.0, 1.0), Color(0.55, 0.9, 0.5))
		elif _icono == "aviso":
			_bola.draw_texture_rect(GwArte.tex("aviso"), Rect2(c - Vector2(24, 24), Vector2(48, 48)), false, col)
		else:      # tres puntos que laten: Evan está pensando
			for i in 3:
				var y := -4.0 * maxf(0.0, sin(_t * 5.0 - i * 0.8)) if _l.visible_characters >= 0 else 0.0
				_bola.draw_circle(c + Vector2((i - 1) * 15.0, y), 4.6, col)
		if pasos.x >= 0 and not sello:
			for i in pasos.y:
				var a := -PI * 0.5 + TAU * i / pasos.y
				_bola.draw_circle(c + Vector2(cos(a), sin(a)) * (R * 0.5 + 9.0), 4.5 if i <= pasos.x else 3.0, Color(1.0, 0.83, 0.45, 1.0 if i <= pasos.x else 0.35))
		if _sale > 0.0 and _como == FUERA:
			var k := clampf((_sale - 0.16) / 0.38, 0.0, 1.0)
			if k > 0.0:
				for g in _gotas:
					_bola.draw_circle(c + Vector2(cos(g[0]), sin(g[0])) * float(g[1]) * 0.32 * (1.0 - pow(1.0 - k, 2.0)), float(g[2]) * 0.6 * (1.0 - k), Color(0.02, 0.02, 0.025, 0.9))

	## Un visto a mano: dos trazos que se pintan.
	static func visto(en: CanvasItem, c: Vector2, s: float, k: float, col: Color) -> void:
		var a := c + Vector2(-17, 1) * s
		var b := c + Vector2(-5, 15) * s
		var d := c + Vector2(20, -17) * s
		en.draw_line(a, a.lerp(b, clampf(k * 3.0, 0.0, 1.0)), col, 7.0 * s, true)
		if k > 0.33:
			en.draw_circle(b, 3.4 * s, col)
			en.draw_line(b, b.lerp(d, clampf((k - 0.33) * 1.5, 0.0, 1.0)), col, 7.0 * s, true)
