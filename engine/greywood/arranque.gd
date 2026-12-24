extends Control
## Arranque de GREYWOOD: antes de cargar el juego mira si hay una actualización (un «parche» de pocos MB
## con el código y los archivos que han cambiado desde que se hizo el APK) y la aplica. Así no hace falta instalar
## un APK nuevo para cada cambio: basta con cerrar y volver a abrir el juego.
## - parche.json (release «greywood-parche»): {"base": n.º del APK para el que vale, "version": n.º del parche, "url"}
## - El parche se guarda en user:// y se vuelve a cargar en cada arranque, también sin internet.
## - Si el APK es otro (base distinta), el parche viejo se borra.
## Este script no puede usar nada del juego (se carga antes que el parche).

const URL_INFO := "https://github.com/aethercode06/cronos/releases/download/greywood-parche/parche.json"
const PARCHE := "user://parche.pck"
const INFO := "user://parche_info.json"
const JUEGO := "res://greywood/greywood.tscn"
## Lo que baja el propio juego mientras se juega (zarek/actualiza.gd): {base, version, tam, ruta}
const NUEVA := "user://parche_nuevo.json"
const LISTO := "user://parche_nuevo.pck"
signal _elegido(ahora: bool)

var _txt: Label
var _barra: ProgressBar
var _http: HTTPRequest
var _bajando := false

func _process(_d: float) -> void:
	if _bajando and _http.get_body_size() > 0:
		_barra.value = 100.0 * _http.get_downloaded_bytes() / _http.get_body_size()

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_txt = Label.new()
	_txt.set_anchors_preset(Control.PRESET_CENTER)
	_txt.position = Vector2(-400, -30)
	_txt.size = Vector2(800, 40)
	_txt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_txt.add_theme_font_size_override("font_size", 24)
	_txt.add_theme_color_override("font_color", Color(0.75, 0.7, 0.62))
	add_child(_txt)
	_barra = ProgressBar.new()
	_barra.set_anchors_preset(Control.PRESET_CENTER)
	_barra.position = Vector2(-220, 24)
	_barra.size = Vector2(440, 14)
	_barra.show_percentage = false
	_barra.visible = false
	add_child(_barra)
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	_http.max_redirects = 10
	add_child(_http)
	_comprobar.call_deferred()

func _base() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))

func _leer_info() -> Dictionary:
	if not FileAccess.file_exists(INFO):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(INFO))
	return d if d is Dictionary else {}

func _comprobar() -> void:
	var base := _base()
	var info := _leer_info()
	# APK distinto al del parche guardado: el parche viejo ya no vale (ni su número)
	if str(info.get("base", "")) != base:
		if FileAccess.file_exists(PARCHE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PARCHE))
		if FileAccess.file_exists(INFO):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(INFO))
		info = {}
	if _instalar_lista(base, int(info.get("version", 0))):
		info = _leer_info()
	if base != "" and OS.get_name() == "Android":
		_txt.text = "Buscando actualizaciones…"
		_http.request(URL_INFO + "?t=%d" % Time.get_unix_time_from_system())
		var r: Array = await _http.request_completed
		if int(r[0]) == HTTPRequest.RESULT_SUCCESS and int(r[1]) == 200:
			var j = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
			if j is Dictionary and str(j.get("base", "")) == base and int(j.get("version", 0)) > int(info.get("version", 0)):
				# esperar aquí o seguir jugando con la de ahora mientras se baja sola (zarek/actualiza.gd). Si no se toca nada, sola
				if await _pregunta(j):
					await _bajar(j)
					info = _leer_info()
	if FileAccess.file_exists(PARCHE) and info.get("base", "") == base:
		if ProjectSettings.load_resource_pack(PARCHE, true):
			print("ZAREK parche ", info.get("version", 0), " aplicado")
		else:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PARCHE))
	get_tree().change_scene_to_file(JUEGO)

## ¿Hay una actualización entera, bajada en segundo plano? Se pone en su sitio.
func _instalar_lista(base: String, tengo: int) -> bool:
	if not FileAccess.file_exists(NUEVA):
		return false
	var n = JSON.parse_string(FileAccess.get_file_as_string(NUEVA))
	if not n is Dictionary or str(n.get("base", "")) != base or int(n.get("version", 0)) <= tengo or int(n.get("tam", 0)) <= 0:
		return false
	for r: String in [str(n.get("ruta", "")), LISTO]:
		if r == "" or not FileAccess.file_exists(r):
			continue
		var f := FileAccess.open(r, FileAccess.READ)
		if f == null or f.get_length() != int(n.tam):
			continue
		_txt.text = "Poniendo la actualización %d…" % int(n.version)
		if FileAccess.file_exists(PARCHE):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PARCHE))
		var de := r if r.begins_with("/") else ProjectSettings.globalize_path(r)
		var a := ProjectSettings.globalize_path(PARCHE)
		f.close()
		if DirAccess.rename_absolute(de, a) != OK:      # otra memoria: se copia
			if DirAccess.copy_absolute(de, a) != OK:
				return false
			DirAccess.remove_absolute(de)
		var g := FileAccess.open(INFO, FileAccess.WRITE)
		g.store_string(JSON.stringify({"base": base, "version": int(n.version)}))
		g.close()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(NUEVA))
		return true
	return false

func _pregunta(j: Dictionary) -> bool:
	_txt.text = "Hay una actualización (%d MB)" % maxi(1, int(int(j.get("tam", 0)) / 1048576.0))
	var fila := HBoxContainer.new()
	fila.set_anchors_preset(Control.PRESET_CENTER)
	fila.position = Vector2(-390, 40)
	fila.add_theme_constant_override("separation", 20)
	add_child(fila)
	for q in [["BAJARLA AHORA", true], ["JUGAR Y QUE SE BAJE SOLA", false]]:
		var b := Button.new()
		b.text = q[0]
		b.custom_minimum_size = Vector2(380, 78)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(func(): _elegido.emit(q[1]))
		fila.add_child(b)
	get_tree().create_timer(12.0).timeout.connect(func(): _elegido.emit(false))
	var si: bool = await _elegido
	fila.queue_free()
	return si

func _bajar(j: Dictionary) -> void:
	_txt.text = "Descargando actualización %d…" % int(j.version)
	_barra.visible = true
	var tmp := "user://parche_nuevo.pck"
	_http.download_file = tmp
	_http.timeout = 0.0   # sin límite: con 120 s los parches grandes no llegaban a bajar en datos móviles
	_bajando = true
	_http.request(str(j.url))
	await _http.request_completed
	_bajando = false
	_http.download_file = ""
	var tam := 0
	if FileAccess.file_exists(tmp):
		var fa := FileAccess.open(tmp, FileAccess.READ)
		tam = fa.get_length()
		fa.close()
	var ok: bool = tam > 1000 and (int(j.get("tam", 0)) <= 0 or tam == int(j.tam))
	if ok:
		var dir := DirAccess.open("user://")
		if dir.file_exists("parche.pck"):
			dir.remove("parche.pck")
		dir.rename("parche_nuevo.pck", "parche.pck")
		var f := FileAccess.open(INFO, FileAccess.WRITE)
		f.store_string(JSON.stringify({"base": str(j.base), "version": int(j.version)}))
		f.close()
		_txt.text = "Actualización %d instalada." % int(j.version)
	else:
		_txt.text = "No se pudo descargar la actualización. Se intentará la próxima vez."
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	await get_tree().create_timer(0.6).timeout
