extends CanvasLayer
class_name GwCamara
## La instantánea de Abel, una cámara que funciona de verdad.
## - CÁMARA (o N): se la lleva al ojo. Visor con acercamiento (rueda de la derecha), enfoque (anillo de abajo) y flash que
##   se pone o se quita. Con ella en el ojo se anda despacio.
## - DISPARAR: gasta una foto del cartucho. La foto es lo que se ve (con su enfoque), sale por abajo y se guarda en el
##   álbum del diario, con el sitio y lo que Evan reconoce en ella (SUJETOS).
## - Con flash alumbra, ciega a Damian y echa a la madre, pero se ve desde lejos. Sin flash solo se oye el obturador.
## - FLASH (botón de siempre): un disparo a ciegas, para defenderse.
## Las fotos de lo que ha pasado son pruebas: `pruebas()` cuenta las distintas y sale al final.

const DIR := "user://gw_fotos"
const MAX := 12
const TINTA := Color(0.88, 0.84, 0.74)
## id: [lo que se escribe debajo, distancia máxima]
const SUJETOS := {
	"tomas": ["Tomás.", 7.0], "nora": ["Nora.", 8.0], "abel": ["Abel.", 6.0], "ines": ["Inés.", 9.0],
	"damian": ["El hombre de la máscara.", 11.0], "madre": ["Ella.", 13.0], "olla": ["La olla.", 3.5],
	"cuna": ["14 · 7 · 24.", 3.5], "taller": ["Su mesa.", 6.0], "despensa": ["La despensa.", 6.0], "sello": ["El sello.", 12.0],
	"cepo": ["Una trampa.", 5.0], "cadena": ["La cadena de la puerta.", 5.0], "cinta": ["Una cinta de Nora.", 5.0],
}

var juego: Node3D
var partida: GwPartida
var abierta := false
var con_flash := true
var album: Array = []          # {n, sala, que, id, t}
var _zoom := 0.0               # 0-1
var _foco := 2.5               # metros
var _real := 2.5
var _raiz: Control
var _visor: Control
var _borra: ColorRect
var _mat: ShaderMaterial
var _b_flash: Button
var _b_baja: Button
var _dedo := {}                # índice -> "zoom" | "foco"
var _tomando := false
var _tex := {}
var _t := 0.0
var _r_zoom := Rect2()
var _r_foco := Rect2()

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	layer = 59           # debajo de los botones táctiles
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.visible = false
	add_child(_raiz)
	_borra = ColorRect.new()
	_borra.set_anchors_preset(Control.PRESET_FULL_RECT)
	_borra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://greywood/visor.gdshader")
	_borra.material = _mat
	_raiz.add_child(_borra)
	_visor = Control.new()
	_visor.set_anchors_preset(Control.PRESET_FULL_RECT)
	_visor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visor.draw.connect(_dibuja)
	_raiz.add_child(_visor)
	_b_flash = Button.new()
	_b_flash.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_b_flash.offset_left = 24
	_b_flash.offset_right = 204
	_b_flash.offset_top = 150
	_b_flash.offset_bottom = 214
	_b_flash.add_theme_font_size_override("font_size", 22)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.1, 0.09, 0.07, 0.85)
	st.set_corner_radius_all(4)
	for e in ["normal", "hover", "pressed", "focus"]:
		_b_flash.add_theme_stylebox_override(e, st)
	_b_flash.add_theme_color_override("font_color", TINTA)
	_b_flash.focus_mode = Control.FOCUS_NONE
	_b_flash.pressed.connect(cambia_flash)
	_raiz.add_child(_b_flash)
	var bb: Button = _b_flash.duplicate()
	bb.text = "BAJAR"
	bb.offset_top = 228
	bb.offset_bottom = 292
	bb.pressed.connect(baja)
	_raiz.add_child(bb)
	_b_baja = bb
	cambia_flash()
	cambia_flash()

func tengo() -> bool:
	return juego.historia != null and juego.historia.tiene("cámara de Abel")

func cambia_flash() -> void:
	con_flash = not con_flash
	_b_flash.text = "FLASH: SÍ" if con_flash else "FLASH: NO"

func alterna() -> void:
	if abierta:
		baja()
	else:
		sube()

func sube() -> void:
	if abierta or not tengo() or partida.preso or partida.matando:
		return
	abierta = true
	_raiz.visible = true
	_zoom = 0.0
	juego.player.sens_mult *= 0.6
	juego.player.camera.cull_mask &= ~(1 << 19)
	ZarekSonido.en(juego, "gw_clic", juego.player.camera.global_position, -12.0, 5.0, 0.8)
	partida.consejo("visor", "Desliza la rueda de la derecha para acercar y la de abajo para enfocar.")

func baja() -> void:
	if not abierta:
		return
	abierta = false
	_raiz.visible = false
	_dedo.clear()
	juego.player.sens_mult /= 0.6
	juego.player.base_fov = GwCuerpo.FOV
	juego.player.camera.fov = GwCuerpo.FOV
	juego.player.camera.cull_mask |= 1 << 19

# ================================================================================================== cada fotograma
func tick(delta: float) -> void:
	_t += delta
	if not abierta:
		return
	if partida.preso or partida.matando or partida.fin != "" or partida.foto.escena or partida.relato.ocupado() or partida.salud <= 0.0:
		baja()
		return
	var pl: AetherPlayerFP = juego.player
	pl.speed_mult = minf(pl.speed_mult, 0.55)
	pl.run_override = false
	var f := lerpf(70.0, 20.0, _zoom)
	pl.base_fov = f
	pl.camera.fov = f
	# a qué distancia está lo del centro
	var cam := pl.camera
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position - cam.global_basis.z * 40.0, 1 | 8, [pl.get_rid()])
	var r := pl.get_world_3d().direct_space_state.intersect_ray(q)
	var d := 30.0 if r.is_empty() else cam.global_position.distance_to(r["position"])
	var sj := sujeto()
	if sj[0] != "":
		d = float(sj[1])
	_real = lerpf(_real, d, minf(1.0, delta * 8.0))
	_mat.set_shader_parameter("borroso", _desenfoque())
	_visor.queue_redraw()

## Más zoom, menos profundidad: hay que enfocar mejor.
func _desenfoque() -> float:
	return clampf(absf(1.0 / maxf(0.4, _foco) - 1.0 / maxf(0.4, _real)) * lerpf(5.0, 16.0, _zoom) - 0.35, 0.0, 6.0)

func nitida() -> bool:
	return _desenfoque() < 1.0

## Lo que hay en el cuadro: [id, distancia]. Lo más centrado gana.
func sujeto() -> Array:
	var cam: Camera3D = juego.player.camera
	var mejor := ["", 0.0]
	var md := 0.0
	var l := partida.relato.sujetos()
	if juego.damian and juego.damian.visible:
		l.append(["damian", juego.damian.global_position + Vector3(0, 1.5, 0)])
	if juego.madre and juego.madre.visible:
		l.append(["madre", juego.madre.global_position + Vector3(0, 1.4, 0)])
	var semi := cos(deg_to_rad(cam.fov * 0.36))
	for s in l:
		var v: Vector3 = (s[1] as Vector3) - cam.global_position
		var k := (-cam.global_basis.z).dot(v.normalized())
		if v.length() > float(SUJETOS[s[0]][1]) * lerpf(1.0, 2.6, _zoom if abierta else 0.0) or k < semi or k < md:
			continue
		if not partida.foto._visible_en_camara(s[1], 60.0):
			continue
		md = k
		mejor = [s[0], v.length()]
	return mejor

func pruebas() -> int:
	var v := {}
	for f in album:
		if String(f["id"]) != "":
			v[f["id"]] = true
	return v.size()

# ================================================================================================== disparar
## `ciegas`: sin llevársela al ojo (el botón FLASH).
func dispara(ciegas := false) -> void:
	if _tomando or not tengo() or partida.bombillas <= 0 or partida._t_flash > 0.0:
		return
	var luz := con_flash or ciegas
	if not partida.prueba:
		partida.bombillas -= 1
	partida._t_flash = 2.6 if not luz else 6.0
	var cam: Camera3D = juego.player.camera
	ZarekSonido.en(juego, "camara", cam.global_position, -4.0 if luz else -14.0, 14.0)
	partida.vibrar(40, 0.4)
	if luz:
		partida.destello()
	var sj := sujeto()
	var id := String(sj[0]) if (ciegas or nitida()) and (luz or juego.interior == null or _hay_luz()) else ""
	await _copia(id, ciegas)

func _hay_luz() -> bool:
	return juego.flash.visible or juego.interior.luz_en(juego.player.camera.global_position) > 0.4 if juego.interior.has_method("luz_en") else true

func _copia(id: String, ciegas: bool) -> void:
	_tomando = true
	var img: Image
	var cam: Camera3D = juego.player.camera
	var antes := [juego.ui.visible, juego.touch.visible, partida.capa.visible]
	cam.cull_mask &= ~(1 << 19)
	juego.ui.visible = false
	juego.touch.visible = false
	partida.capa.visible = false
	partida.diario.boton(false)
	_visor.visible = false
	_b_flash.visible = false
	_b_baja.visible = false
	_raiz.visible = true
	var hdr: bool = RenderingServer.get_rendering_device() != null and juego.get_viewport().use_hdr_2d
	_mat.set_shader_parameter("a_srgb", hdr)
	_mat.set_shader_parameter("borroso", 0.6 if ciegas else _desenfoque())
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		img = Image.create(64, 48, false, Image.FORMAT_RGB8)
	else:
		await RenderingServer.frame_post_draw
		img = juego.get_viewport().get_texture().get_image()
	_mat.set_shader_parameter("a_srgb", false)
	_visor.visible = true
	_b_flash.visible = true
	_b_baja.visible = true
	_raiz.visible = abierta
	if not abierta:
		cam.cull_mask |= 1 << 19
	juego.ui.visible = antes[0]
	juego.touch.visible = antes[1]
	partida.capa.visible = antes[2]
	_tomando = false
	if img == null:
		return
	# el papel es casi cuadrado: se queda con el centro
	var h := img.get_height()
	var w := mini(img.get_width(), int(h * 1.18))
	img = img.get_region(Rect2i((img.get_width() - w) / 2, 0, w, h))
	img.resize(472, 400, Image.INTERPOLATE_BILINEAR)
	img.convert(Image.FORMAT_RGB8)
	var n := 0
	for f in album:
		n = maxi(n, int(f["n"]) + 1)
	var sala: String = juego.lbl_sala.text.get_slice(" · ", 0)
	var nueva := id != "" and not album.any(func(f): return f["id"] == id)
	album.append({"n": n, "sala": sala if sala != "" else "Fuera", "id": id, "que": String(SUJETOS[id][0]) if id != "" else "", "t": int(partida.tiempo)})
	if not partida.prueba:
		DirAccess.make_dir_recursive_absolute(DIR)
		img.save_jpg("%s/%d.jpg" % [DIR, n], 0.86)
	var tex := ImageTexture.create_from_image(img)
	_tex[n] = tex
	partida.foto.papel(tex)
	if nueva:
		partida.relato.fotografiado(id)
		partida.consejo("pruebas", "Las fotos se guardan en el diario. Si salgo de aquí, alguien tendrá que creerme.")
	partida.guardar()

func textura(n: int) -> Texture2D:
	if not _tex.has(n):
		var ruta := "%s/%d.jpg" % [DIR, n]
		if FileAccess.file_exists(ruta):
			var im := Image.load_from_file(ruta)
			if im:
				_tex[n] = ImageTexture.create_from_image(im)
	return _tex.get(n)

# ================================================================================================== el visor
func _dibuja() -> void:
	var s := _visor.size
	var g := Color(0.0, 0.0, 0.0, 0.96)
	var alto := s.y * 0.075
	var ancho := maxf(60.0, (s.x - (s.y - alto * 2.0) * 1.38) * 0.5)
	for r in [Rect2(0, 0, s.x, alto), Rect2(0, s.y - alto, s.x, alto), Rect2(0, 0, ancho, s.y), Rect2(s.x - ancho, 0, ancho, s.y)]:
		_visor.draw_rect(r, g)
	var v := Rect2(ancho, alto, s.x - ancho * 2.0, s.y - alto * 2.0)
	var li := Color(0.92, 0.88, 0.76, 0.5)
	var m := v.grow(-v.size.y * 0.09)
	var l := 46.0
	for c in [[m.position, Vector2(1, 1)], [Vector2(m.end.x, m.position.y), Vector2(-1, 1)], [Vector2(m.position.x, m.end.y), Vector2(1, -1)], [m.end, Vector2(-1, -1)]]:
		_visor.draw_line(c[0], (c[0] as Vector2) + Vector2(l * (c[1] as Vector2).x, 0), li, 2.0, true)
		_visor.draw_line(c[0], (c[0] as Vector2) + Vector2(0, l * (c[1] as Vector2).y), li, 2.0, true)
	# el telémetro del centro: dos mitades que casan cuando está enfocado
	var c := v.get_center()
	var des := clampf((1.0 / maxf(0.4, _foco) - 1.0 / maxf(0.4, _real)) * lerpf(60.0, 130.0, _zoom), -40.0, 40.0)
	var bien := nitida()
	var co := Color(0.95, 0.8, 0.45, 0.85) if bien else Color(0.92, 0.88, 0.76, 0.6)
	_visor.draw_arc(c, 34.0, 0, TAU, 40, Color(co, 0.35), 1.5, true)
	_visor.draw_line(c + Vector2(des, -24), c + Vector2(des, 0), co, 3.0, true)
	_visor.draw_line(c + Vector2(-des, 0), c + Vector2(-des, 24), co, 3.0, true)
	# la rueda del zoom, a la derecha, y el anillo del enfoque, abajo
	_r_zoom = Rect2(v.end.x - 96, v.position.y + v.size.y * 0.1, 78, v.size.y * 0.42)
	_r_foco = Rect2(v.position.x + v.size.x * 0.24, v.end.y - 178, v.size.x * 0.46, 62)
	_rueda(_r_zoom, true, _zoom)
	_rueda(_r_foco, false, _k_foco())
	var f := ThemeDB.fallback_font
	_visor.draw_string(f, Vector2(m.position.x + 14, m.end.y - 14), "%d" % partida.bombillas, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(0.95, 0.45, 0.25, 0.9) if partida.bombillas <= 2 else Color(li, 0.85))
	_visor.draw_string(f, Vector2(_r_foco.position.x, _r_foco.position.y - 8), "%.1f m" % _foco if _foco < 12.0 else "lejos", HORIZONTAL_ALIGNMENT_CENTER, _r_foco.size.x, 20, Color(li, 0.8))

func _rueda(r: Rect2, vert: bool, k: float) -> void:
	_visor.draw_rect(r, Color(0.05, 0.045, 0.04, 0.55))
	var n := 13
	for i in n:
		var u := fposmod((i + 0.5) / n + k * 1.6, 1.0)
		var a := sin(u * PI) * 0.75
		if vert:
			var y := r.position.y + (1.0 - cos(u * PI)) * 0.5 * r.size.y
			_visor.draw_line(Vector2(r.position.x + 8, y), Vector2(r.end.x - 8, y), Color(0.8, 0.75, 0.62, a), 3.0)
		else:
			var x := r.position.x + (1.0 - cos(u * PI)) * 0.5 * r.size.x
			_visor.draw_line(Vector2(x, r.position.y + 8), Vector2(x, r.end.y - 8), Color(0.8, 0.75, 0.62, a), 3.0)
	if vert:
		_visor.draw_rect(Rect2(r.position.x - 6, r.end.y - 4 - (r.size.y - 8) * k, 4, 8), Color(0.95, 0.8, 0.45))
	else:
		_visor.draw_rect(Rect2(r.position.x + (r.size.x - 8) * k, r.end.y + 3, 8, 4), Color(0.95, 0.8, 0.45))

## El anillo va en 1/distancia, como los de verdad.
func _k_foco() -> float:
	return clampf(inverse_lerp(1.0 / 0.5, 1.0 / 30.0, 1.0 / _foco), 0.0, 1.0)

func gira_zoom(d: float) -> void:
	_zoom = clampf(_zoom + d, 0.0, 1.0)
	_tic(int(_zoom * 14.0))

func gira_foco(d: float) -> void:
	var k := clampf(_k_foco() + d, 0.0, 1.0)
	_foco = 1.0 / lerpf(1.0 / 0.5, 1.0 / 30.0, k)
	_tic(100 + int(k * 26.0))
var _tn := -1
func _tic(n: int) -> void:
	if n != _tn:
		_tn = n
		ZarekSonido.en(juego, "gw_clic", juego.player.camera.global_position, -24.0, 4.0, 1.6)
		partida.vibrar(5, 0.2)

## Los dedos en las ruedas; el resto de la pantalla sigue siendo andar y mirar. Con ratón: rueda = zoom, Mayús + rueda = foco.
func _input(ev: InputEvent) -> void:
	if not abierta or get_tree().paused:
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			for q in [["zoom", _r_zoom], ["foco", _r_foco]]:
				if (q[1] as Rect2).grow(16).has_point(ev.position):
					_dedo[ev.index] = q[0]
					get_viewport().set_input_as_handled()
		elif _dedo.has(ev.index):
			_dedo.erase(ev.index)
			get_viewport().set_input_as_handled()
	elif ev is InputEventScreenDrag and _dedo.has(ev.index):
		if _dedo[ev.index] == "zoom":
			gira_zoom(-ev.relative.y / maxf(60.0, _r_zoom.size.y))
		else:
			gira_foco(ev.relative.x / maxf(60.0, _r_foco.size.x))
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var d := 0.05 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -0.05
		if ev.shift_pressed:
			gira_foco(d)
		else:
			gira_zoom(d)

func estado() -> Dictionary:
	return {"album": album.duplicate(true), "flash": con_flash}

func aplicar(s: Dictionary) -> void:
	album = (s.get("album", []) as Array).duplicate(true)
	for f in album:
		f["n"] = int(f["n"])
	if bool(s.get("flash", true)) != con_flash:
		cambia_flash()
