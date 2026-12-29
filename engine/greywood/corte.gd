extends Node3D
class_name GwCorte
## Cortar la cadena de la puerta principal con la cizalla. Evan deja la linterna en el suelo, mirando a la cadena, y coge los mangos con las
## dos manos. Basta con dejar el dedo puesto en cualquier parte: los mangos se cierran, cuesta, y el eslabón cede de golpe. Moviendo el dedo va
## más deprisa. (Antes había que arrastrar hacia abajo muchas veces, los botones de la derecha se quedaban con el dedo y parecía que no cortaba.)
## Apretar casi no suena; el ¡CLAC! se oye en toda la planta, salvo si lo tapa un trueno. Con aceite cuesta y suena menos.
## El control está aparte (`mover`): dedo, ratón o palanca dan lo mismo, alturas de pantalla.

const ESFUERZO := 2.3          # alturas de pantalla que hay que apretar por eslabón
const TOPE := 0.42             # hasta aquí se cierra sin esfuerzo: la boca llega al hierro
const ABIERTA := 0.0           # rad que ya están cerrados los mangos al empezar
const CIERRA := 0.67           # rad que cierran hasta que se juntan (tools/evan_manos/animaciones.py, MANGOS)
var juego: Node3D
var partida: GwPartida
var relato: GwRelato
var abierto := false
var hecho := [0.0, 0.0, 0.0]
var i := 0
var _va := 0.0                # 0..TOPE: cerrar hasta el eslabón
var _fuerza := 0.0            # 0..1: lo que falta para que ceda
var _pide := 0.0              # lo que ha pedido el dedo
var _apoya := false
var _v := 0.0
var _t_snd := 0.0
var _eslabones: Array = []
var _ciz: Node3D
var _partes := {}
var _de: Transform3D
var _cam: Camera3D
var _t := 0.0
var _clac := -1.0             # segundos desde que cedió
var _salto := 0.0
var _puso_luz := false
var _luz: OmniLight3D          # lo que rebota: el acero negro contra la puerta negra no se veía
const SOLO := 0.17             # lo que avanza por segundo con el dedo quieto
var _hud: CanvasLayer
var _aro: Control
var _lbl: Label
var _soltar: Button

## Lo que se ve mientras se corta: qué hacer, cuánto falta y cómo dejarlo. Los demás botones se quitan.
func _pon_hud() -> void:
	if _hud == null:
		_hud = CanvasLayer.new()
		_hud.layer = 64
		add_child(_hud)
		_aro = Control.new()
		_aro.set_anchors_preset(Control.PRESET_FULL_RECT)
		_aro.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_aro.draw.connect(_dibuja_aro)
		_hud.add_child(_aro)
		_lbl = Label.new()
		_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_lbl.offset_top = -64
		_lbl.offset_bottom = -26
		_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_lbl.add_theme_font_size_override("font_size", 22)
		_lbl.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82))
		_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		_lbl.add_theme_constant_override("outline_size", 7)
		_hud.add_child(_lbl)
		_soltar = Button.new()
		_soltar.text = "SOLTAR"
		_soltar.add_theme_font_override("font", GwArte.letra())
		for e in ["normal", "hover", "pressed", "focus"]:
			_soltar.add_theme_stylebox_override(e, GwArte.papelito("etiqueta", Vector2(16, 8), 0.9))
		for e in ["font_color", "font_hover_color", "font_pressed_color"]:
			_soltar.add_theme_color_override(e, GwArte.TINTA_ROJA)
		_soltar.focus_mode = Control.FOCUS_NONE
		_soltar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_soltar.add_theme_font_size_override("font_size", 22)
		_soltar.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_soltar.position = Vector2(24, 60)
		_soltar.size = Vector2(130, 54)
		_hud.add_child(_soltar)
	_hud.visible = true
	if juego.touch:
		juego.touch.visible = false
	for l in [juego.lbl_usar, juego.lbl_sala, partida._lbl_guia]:
		if l:
			l.visible = false

func _dibuja_aro() -> void:
	if not abierto or _clac >= 0.0:
		return
	# el aro, alrededor del eslabón: ahí se mira. Se llena según aprieta; antes de tocar, dos flechas enseñan que los mangos se juntan
	var c := _cam.unproject_position(_eslabones[i].global_position) if _cam else _aro.size * 0.5
	var k := _hecho_k()
	var r := 62.0
	_aro.draw_arc(c, r, 0.0, TAU, 56, Color(0.9, 0.86, 0.76, 0.22 if _apoya else 0.4 + 0.25 * sin(_t * 4.0)), 4.0, true)
	if k > 0.01:
		_aro.draw_arc(c, r, -PI / 2, -PI / 2 + TAU * k, 56, Color(0.85, 0.2, 0.12, 0.95), 6.0, true)
	for n in 3:
		_aro.draw_circle(c + Vector2(r + 26.0, (n - 1) * 20.0), 5.0, Color(0.85, 0.2, 0.12, 0.95) if n < i else Color(0.9, 0.86, 0.76, 0.4))
	if not _apoya and _t > 0.7 and _cam:
		var u := smoothstep(0.0, 1.0, fmod(_t, 1.3) / 0.9)
		for m in ["mango_a", "mango_b"]:
			var s := 1.0 if m == "mango_a" else -1.0
			var q := _cam.unproject_position((_partes[m] as Node3D).to_global(Vector3(PUÑO.x * s, 0, PUÑO.z) * 0.72))
			var d := Vector2(signf(_aro.size.x * 0.5 - q.x), 0.0)
			var p := q + d * lerpf(20.0, 90.0, u)
			var col := Color(0.95, 0.9, 0.78, sin(u * PI) * 0.9)
			_aro.draw_line(p - d * 34.0, p, col, 5.0, true)
			_aro.draw_line(p, p - d * 16.0 + Vector2(0, 13), col, 5.0, true)
			_aro.draw_line(p, p - d * 16.0 - Vector2(0, 13), col, 5.0, true)

func _hecho_k() -> float:
	return clampf((_va / TOPE) * 0.2 + _fuerza * 0.8, 0.0, 1.0)

func construir(j: Node3D, p: GwPartida, r: GwRelato) -> void:
	juego = j
	partida = p
	relato = r
	_cadena()

## La cadena: por los dos tiradores, floja, con tres eslabones marcados a la altura de los ojos.
func _cadena() -> void:
	var c := GwRelato.CADENA
	var a := c + Vector3(-0.17, 0.05, 0.0)
	var b := c + Vector3(0.17, 0.05, 0.0)
	var n := 0
	for vuelta in 2:
		var z := -0.012 - vuelta * 0.03
		var baja := 0.13 + vuelta * 0.05
		for k in 9:
			var u := (k + 0.5) / 9.0
			var p := a.lerp(b, u) - Vector3(0, sin(u * PI) * baja, 0) + Vector3(0, 0, z)
			var u2 := u + 0.05
			var q := a.lerp(b, u2) - Vector3(0, sin(u2 * PI) * baja, 0) + Vector3(0, 0, z)
			var e := _eslabon("eslabon", p, (q - p).normalized(), k % 2 == 0)
			if vuelta == 1 and k in [2, 4, 6]:
				_eslabones.append(e)
	_eslabones.resize(3)
	# lo que cuelga, con el candado
	for k in 4:
		_eslabon("eslabon", c + Vector3(0.02, -0.21 - k * 0.062, -0.05), Vector3.DOWN, k % 2 == 0)
	var ca: Node3D = relato._pon("zarek/objetos/candado_viejo", c + Vector3(0.02, -0.5, -0.05), PI)
	if ca:
		ca.name = "Candado"

func _eslabon(m: String, p: Vector3, eje: Vector3, de_canto: bool) -> Node3D:
	var e: Node3D = relato._pon("greywood/hogar/" + m, p, 0.0)
	if e == null:
		return null
	var x := eje.cross(Vector3.BACK).normalized() if not de_canto else Vector3.BACK
	if x.length() < 0.5:
		x = Vector3.RIGHT
	var z := x.cross(eje).normalized()
	e.global_basis = Basis(x, eje, z).scaled(Vector3.ONE * 0.86)
	return e

func estado() -> Dictionary:
	return {"hecho": hecho.duplicate(), "i": i, "nueva": nueva}

func aplicar(s: Dictionary) -> void:
	hecho = Array(s.get("hecho", [0.0, 0.0, 0.0]))
	i = int(s.get("i", 0))
	nueva = bool(s.get("nueva", false))
	for k in i:
		_partir(k, false)

func _partir(k: int, suena := true) -> void:
	var e: Node3D = _eslabones[k]
	if e == null or e.has_meta("roto"):
		return
	var nu: Node3D = relato._pon("greywood/hogar/eslabon_cortado", e.global_position, 0.0)
	if nu:
		nu.global_transform = e.global_transform
		nu.global_basis = nu.global_basis * Basis(Vector3.UP, 0.12)
		nu.set_meta("roto", true)
	e.queue_free()
	_eslabones[k] = nu
	if suena:
		ZarekSonido.en(juego, "impacto_metal", nu.global_position, 0.0, 20.0, 1.25)
		ZarekSonido.en(juego, "cadenas", nu.global_position, -4.0, 20.0, 1.1)

func abrir() -> void:
	if abierto or i >= 3:
		return
	abierto = true
	_t = 0.0
	_pide = 0.0
	_va = 0.0
	_fuerza = minf(0.35, float(hecho[i]))
	_clac = -1.0
	_salto = 0.0
	_apoya = false
	var pl: AetherPlayerFP = juego.player
	pl.frozen = true
	pl.velocity = Vector3.ZERO
	_cam = Camera3D.new()
	_cam.fov = pl.camera.fov
	_cam.keep_aspect = pl.camera.keep_aspect
	_cam.near = 0.02
	_cam.cull_mask = pl.camera.cull_mask
	_cam.environment = pl.camera.environment
	add_child(_cam)
	_de = pl.camera.global_transform
	_cam.global_transform = _de
	_cam.current = true
	if _ciz == null:
		_ciz = relato._pon("greywood/objetos/cizalla", _eslabones[i].global_position, 0.0)
		for n in ["mango_a", "mango_b", "boca_a", "boca_b"]:
			_partes[n] = _ciz.find_child(n, true, false)
		for g: GeometryInstance3D in _ciz.find_children("*", "GeometryInstance3D", true, false):
			g.ignore_occlusion_culling = true
			g.lod_bias = 16.0
	_ciz.visible = true
	# las dos manos hacen falta: la linterna, al suelo, alumbrando la cadena
	_puso_luz = false
	if partida.linterna and not partida.sin_linterna and juego.flash.visible:
		var c: Vector3 = _eslabones[i].global_position
		partida.linterna.posa(Vector3(c.x - 0.34, GwRelato.CADENA.y - 1.12, c.z - 0.92), c)
		_puso_luz = true
	if juego.evan and juego.evan.mano:
		juego.evan.mano.al_gesto(_cam, "m_ciz", "mango", true)
	GwGesto.suelta_mando(juego)
	_pon_hud()
	partida.consejo("cizalla", "Cuando el eslabón ceda se oirá en toda la planta… menos si truena.")

func cerrar() -> void:
	if not abierto:
		return
	abierto = false
	if _hud:
		_hud.visible = false
	if juego.touch:
		juego.touch.visible = true
	for l in [juego.lbl_usar, juego.lbl_sala, partida._lbl_guia]:
		if l:
			l.visible = true
	var pl: AetherPlayerFP = juego.player
	pl.frozen = false
	if juego.evan and juego.evan.mano:
		juego.evan.mano.fin_gesto()
	pl.camera.current = true
	if _cam:
		_cam.queue_free()
		_cam = null
	_ciz.visible = false
	if _luz:
		_luz.visible = false
	if _puso_luz and partida.linterna.en_suelo() and not partida.preso:
		partida.linterna.recoge()
	_puso_luz = false
	partida.guardar()

## Lo que aprieta el control: positivo cierra (alturas de pantalla).
func mover(m: float) -> void:
	_pide += m

func _input(ev: InputEvent) -> void:
	if not abierto:
		return
	var alto := float(get_viewport().get_visible_rect().size.y)
	if ev is InputEventScreenDrag:
		_apoya = true
		mover((ev as InputEventScreenDrag).relative.length() / alto)      # hacia donde sea
		get_viewport().set_input_as_handled()
	elif ev is InputEventScreenTouch:
		if ev.pressed and _soltar and Rect2(_soltar.position - Vector2(20, 20), _soltar.size + Vector2(40, 40)).has_point((ev as InputEventScreenTouch).position):
			get_viewport().set_input_as_handled()
			cerrar.call_deferred()
			return
		_apoya = (ev as InputEventScreenTouch).pressed
		get_viewport().set_input_as_handled()
	elif not DisplayServer.is_touchscreen_available():
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_apoya = ev.pressed
		elif ev is InputEventMouseMotion and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
			mover((ev as InputEventMouseMotion).relative.length() / alto)

func tick(delta: float) -> void:
	if not abierto:
		return
	_t += delta
	var dm: GwDamian = juego.damian
	if partida.preso or dm.estado == GwDamian.S.GOLPE or _clac < 0.0 and Input.is_action_just_pressed("ui_cancel") and _t > 0.5:
		cerrar()
		return
	var j := Input.get_axis("ui_up", "ui_down")
	if j > 0.2:
		mover(j * delta * 0.8)
		_apoya = true
	if Input.is_action_pressed("usar") and _t > 0.5:      # mando o teclado: dejar pulsado
		_apoya = true
	var con: bool = relato.aceite > 0
	var c: Vector3 = _eslabones[i].global_position if _clac < 0.0 else _ciz.global_position
	var d := clampf(_pide, -delta * 2.4, delta * 1.5)
	_pide = 0.0
	if _hud:
		_lbl.text = "" if _clac >= 0.0 else ("No sueltes" if _apoya else ("Junta los mangos: deja el dedo puesto" if GwGesto.tactil() else "Junta los mangos: deja pulsado"))
		_aro.queue_redraw()
	_v = lerpf(_v, absf(d) / maxf(delta, 0.0001), minf(1.0, delta * 10.0))
	_t_snd -= delta
	if _clac >= 0.0:
		_clac += delta
		_salto = move_toward(_salto, 0.0, delta * 2.2)
		if _clac > 0.55:
			_fin_corte()
			return
	elif _fuerza <= 0.0 and _va < TOPE:
		_va = clampf(_va + d * 0.8 + (delta * 0.55 if _apoya else -delta * 0.25), 0.0, TOPE)
		if _va >= TOPE:                 # muerde
			_fuerza = 0.001
			ZarekSonido.en(juego, "gw_clic", c, -6.0, 10.0, 0.7)
			partida.vibrar(30, 0.4)
	else:
		_va = TOPE
		var antes := _fuerza
		var f := 1.4 if con else 1.0
		if _apoya:
			_fuerza += (d / ESFUERZO * 0.6 + delta * SOLO) * f * lerpf(1.25, 0.8, _fuerza)
		else:                           # si suelta, los mangos se abren solos, sin prisa
			_fuerza = maxf(0.0, _fuerza - delta * 0.10)
		# el hierro se queja: poco, pero cada vez más
		if int(_fuerza * 9.0) != int(antes * 9.0) and _fuerza > antes and _t_snd <= 0.0:
			_t_snd = 0.2
			ZarekSonido.en(juego, "gw_crujido_casa", c, lerpf(-24.0, -12.0, _fuerza) - (6.0 if con else 0.0), 9.0, lerpf(1.7, 2.3, _fuerza))
			dm.oir(c, lerpf(1.5, 4.0, _fuerza) * (0.5 if con else 1.0))
		if _apoya and Engine.get_process_frames() % 5 == 0:
			partida.vibrar(9, clampf(_fuerza * 0.7, 0.05, 0.6))
		hecho[i] = _fuerza * 0.9
		if _fuerza >= (0.86 if i == 2 and not nueva else 1.0):
			_cede(c, con)
	_coloca(c, delta)

## ¡CLAC! El eslabón cede (o, en el tercero, el perno de la cizalla).
func _cede(c: Vector3, con: bool) -> void:
	_clac = 0.0
	_salto = 1.0
	var tapa: bool = juego.ambiente != null and juego.ambiente.truena()
	var r := 7.0 if tapa else (13.0 if con else 27.0)
	ZarekSonido.en(juego, "impacto_metal", c, (2.0 if con else 7.0), 45.0, 1.45)
	ZarekSonido.en(juego, "gw_clac", c, 4.0, 40.0, 0.8)
	partida.vibrar(170, 1.0)
	juego.player.shake(1.2)
	juego.damian.oir(c, r)
	tapado = tapa
	if not (i == 2 and not nueva):
		_partir(i)
	if tapa and not relato.hechos.has("trueno_tapa"):
		relato.hechos["trueno_tapa"] = true
		get_tree().create_timer(1.6, false).timeout.connect(func(): juego.aviso("El trueno lo ha tapado. No lo ha oído nadie."))

var tapado := false
func _fin_corte() -> void:
	if i == 2 and not nueva:
		cerrar()
		relato.hoja_rota()
		return
	hecho[i] = 1.0
	i += 1
	cerrar()
	relato.eslabon_cortado(i)

## La vista, la cizalla y las dos manos. La boca en el eslabón; los mangos, hacia Evan y un poco hacia abajo.
func _coloca(c: Vector3, delta: float) -> void:
	var k := smoothstep(0.0, 0.6, _t)
	var tiembla := _fuerza * (1.0 if _clac < 0.0 else 0.0)
	var ojo := c + Vector3(-0.02, 0.40, -0.92)
	var mira := Transform3D(Basis(), ojo + Vector3(sin(_t * 1.3) * 0.004 + sin(_t * 41.0) * 0.0012 * tiembla, sin(_t * 1.9) * 0.003 + sin(_t * 37.0) * 0.0010 * tiembla - _salto * 0.012, 0)).looking_at(c + Vector3(0, -0.15, -0.2), Vector3.UP)
	if _luz == null:
		_luz = OmniLight3D.new()
		_luz.omni_range = 1.7
		_luz.light_color = Color(1.0, 0.92, 0.8)
		_luz.light_specular = 0.5
		_luz.shadow_enabled = false
		add_child(_luz)
	_luz.visible = true
	_luz.light_energy = 0.5 * k
	_luz.global_position = c + Vector3(-0.22, 0.34, -0.5)
	_cam.global_transform = _de.interpolate_with(mira, k)
	# el eje de la cizalla: +Z del modelo hacia Evan
	var z := Vector3(0.0, -0.22, -0.975).normalized()
	var x := Vector3.UP.cross(z).normalized()
	var b := Basis(x, z.cross(x), z)
	var entra := smoothstep(0.1, 0.65, _t)
	var p := c + z * lerpf(0.30, 0.0, entra) + Vector3(0, lerpf(-0.30, 0.0, entra), 0)
	p += Vector3(sin(_t * 47.0) * 0.0011, sin(_t * 39.0) * 0.0011, 0) * tiembla + b.x * sin(_t * 5.0) * 0.004 * tiembla + z * _salto * 0.03 + Vector3(0, -0.02, 0) * _salto
	_ciz.global_transform = Transform3D(b, p)
	# los mangos: cierran hasta el hierro, ceden un poco con el esfuerzo y, al romperse, se juntan de golpe
	var g := ABIERTA + (_va / TOPE) * CIERRA * 0.72 + _fuerza * CIERRA * 0.16
	if _clac >= 0.0:
		g = lerpf(g, ABIERTA + CIERRA, minf(1.0, _clac / 0.05))
	var boca := lerpf(-0.10, 0.055, (g - ABIERTA) / CIERRA)
	(_partes["mango_a"] as Node3D).rotation.y = -g
	(_partes["mango_b"] as Node3D).rotation.y = g
	(_partes["boca_a"] as Node3D).rotation.y = boca
	(_partes["boca_b"] as Node3D).rotation.y = -boca
	if juego.evan and juego.evan.mano:
		var a: Vector3 = (_partes["mango_a"] as Node3D).to_global(PUÑO)
		var e: Vector3 = (_partes["mango_b"] as Node3D).to_global(Vector3(-PUÑO.x, 0, PUÑO.z))
		var der: Vector3 = _cam.global_basis.x
		if (a - e).dot(der) < 0.0:
			var q := a
			a = e
			e = q
		juego.evan.mano.gesto_en(a, delta, e, 3.0 * g / CIERRA)

const PUÑO := Vector3(0.3034, 0.0, 0.2736)      # dónde se agarra el mango_a (tools/greywood/cizalla.py)
## La cadena ya no está.
func quita() -> void:
	for e in _eslabones:
		if is_instance_valid(e):
			(e as Node3D).visible = false
	for n in get_children():
		if n is Node3D:
			(n as Node3D).visible = false

## El perno que llevaba Nora: con la cizalla arreglada, el último eslabón se puede acabar.
var nueva := false
func hoja_nueva() -> void:
	nueva = true
	relato.aceite = 0
	hecho[2] = 0.0
