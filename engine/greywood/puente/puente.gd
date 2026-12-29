extends Control
## EL PUENTE (29 dic 2026). El arranque va dentro del APK y no se puede arreglar sin otro APK de 1,3 GB: baja el parche de un tirón
## y, si se corta, lo borra y vuelve a empezar. Por eso ahora el parche que baja él (parche_N.pck) pesa unos KB y solo trae esto; lo
## grande (el contenido) lo baja bajada.gd, que sigue por donde iba. parche.py los hace los dos.
## Sale en lugar de greywood.tscn (el parche cambia su .remap); el contenido trae el .remap de verdad.
## No puede usar nada del juego: corre antes de que el contenido esté cargado.
const Bajada := preload("res://greywood/puente/bajada.gd")
const JUEGO := "res://greywood/greywood.tscn"
const FICHA := "res://greywood/puente/ficha.json"

var base := ""
var baja: Bajada
var tengo := 0
var _txt: Label
var _sub: Label
var _barra: ProgressBar
var _boton: Button
var _hecho := false
var _t := 0.0
var _antes := 0
var _vel := 0.0

func _ready() -> void:
	base = str(ProjectSettings.get_setting("application/config/version", ""))
	DisplayServer.screen_set_keep_on(true)
	var fondo := ColorRect.new()
	fondo.color = Color.BLACK
	fondo.set_anchors_preset(PRESET_FULL_RECT)
	add_child(fondo)
	var ficha := Bajada.lee(FICHA)
	tengo = Bajada.mejor(base)
	if tengo >= int(ficha.get("version", 0)) and tengo > 0:
		_abre.call_deferred()
		return
	_pinta()
	baja = Bajada.new()
	baja.empieza(ficha, base)

func _pinta() -> void:
	var letra: FontFile = null
	if FileAccess.file_exists("res://greywood/puente/letra.ttf"):      # va suelta en el parche, sin importar
		letra = FontFile.new()
		letra.data = FileAccess.get_file_as_bytes("res://greywood/puente/letra.ttf")
	var caja := VBoxContainer.new()
	caja.set_anchors_preset(PRESET_CENTER)
	caja.grow_horizontal = GROW_DIRECTION_BOTH
	caja.grow_vertical = GROW_DIRECTION_BOTH
	caja.custom_minimum_size = Vector2(640, 0)
	caja.add_theme_constant_override("separation", 18)
	add_child(caja)
	_txt = _linea(caja, 34, Color(0.86, 0.8, 0.68), letra)
	_barra = ProgressBar.new()
	_barra.custom_minimum_size = Vector2(640, 14)
	_barra.show_percentage = false
	var hueco := StyleBoxFlat.new()
	hueco.bg_color = Color(0.13, 0.12, 0.11)
	var lleno := StyleBoxFlat.new()
	lleno.bg_color = Color(0.55, 0.12, 0.1)
	_barra.add_theme_stylebox_override("background", hueco)
	_barra.add_theme_stylebox_override("fill", lleno)
	caja.add_child(_barra)
	_sub = _linea(caja, 22, Color(0.62, 0.6, 0.54), null)
	_boton = Button.new()
	_boton.custom_minimum_size = Vector2(420, 78)
	_boton.size_flags_horizontal = SIZE_SHRINK_CENTER
	_boton.add_theme_font_size_override("font_size", 24)
	_boton.pressed.connect(_toca)
	caja.add_child(_boton)

func _linea(p: Node, t: int, c: Color, letra: Font) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", t)
	l.add_theme_color_override("font_color", c)
	if letra:
		l.add_theme_font_override("font", letra)
	p.add_child(l)
	return l

func _process(delta: float) -> void:
	if baja == null or _hecho:
		return
	_t += delta
	if _t >= 1.0:
		_vel = lerpf(_vel, float(maxi(0, baja.bajado - _antes)) / _t, 0.4) if _vel > 0.0 else float(maxi(0, baja.bajado - _antes)) / _t
		_antes = baja.bajado
		_t = 0.0
	_barra.value = baja.tanto()
	_boton.visible = tengo > 0 or baja.estado == Bajada.FALLO
	_boton.text = "REINTENTAR" if baja.estado == Bajada.FALLO and tengo == 0 else "JUGAR MIENTRAS SE BAJA"
	_txt.text = "Bajando la actualización %d" % int(baja.ficha["version"])
	var mb := "%.0f de %.0f MB" % [baja.bajado / 1048576.0, baja.total / 1048576.0]
	match baja.estado:
		Bajada.LISTA:
			_txt.text = "Abriendo la casa…"
			_sub.text = ""
			tengo = int(baja.ficha["version"])
			baja.para()
			_abre()
		Bajada.COMPRUEBA:
			_sub.text = "Comprobando que ha llegado bien…"
		Bajada.ESPERA:
			_sub.text = "%s · Sin conexión. Sigue sola por donde iba en cuanto vuelva" % mb
		Bajada.FALLO:
			_txt.text = "No se ha podido poner la actualización"
			_sub.text = "Deja unos 300 MB libres en el teléfono y vuelve a intentarlo"
		_:
			_sub.text = mb + ("" if _vel < 1000.0 else " · %.1f MB/s" % (_vel / 1048576.0))

func _toca() -> void:
	if tengo > 0:
		Engine.set_meta("gw_bajada", baja)       # la sigue zarek/actualiza.gd durante la partida
		_abre()
		return
	var f := baja.ficha
	baja.para()
	baja = Bajada.new()
	baja.empieza(f, base)

func _abre() -> void:
	if _hecho:
		return
	_hecho = true
	if not ProjectSettings.load_resource_pack(Bajada.pck(tengo), true):
		Bajada.borra(Bajada.marca(tengo))
		Bajada.borra(Bajada.pck(tengo))
		if Engine.has_meta("gw_bajada"):
			Engine.remove_meta("gw_bajada")
		if baja:
			baja.para()
		get_tree().reload_current_scene.call_deferred()
		return
	print("GREYWOOD contenido ", tengo, " puesto")
	Engine.set_meta("gw_contenido", tengo)
	var v := int(baja.ficha["version"]) if baja else tengo
	Bajada.limpia([tengo, v])
	if v == tengo:
		Bajada.limpia_fondo()
	# restos del sistema de antes
	var n := Bajada.lee("user://parche_nuevo.json")
	var r := str(n.get("ruta", ""))
	if r.begins_with("/") and FileAccess.file_exists(r):
		DirAccess.remove_absolute(r)
	for x in ["parche_nuevo.json", "parche_nuevo.part", "parche_nuevo.pck"]:
		Bajada.borra("user://" + x)
	get_tree().change_scene_to_packed(ResourceLoader.load(JUEGO, "", ResourceLoader.CACHE_MODE_REPLACE))

func _notification(que: int) -> void:
	if baja == null or _hecho:
		return
	match que:
		NOTIFICATION_APPLICATION_PAUSED:
			baja.al_fondo()
		NOTIFICATION_APPLICATION_RESUMED:
			baja.mira_fuera = true
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_PREDELETE:
			baja.para()
