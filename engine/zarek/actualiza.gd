class_name ZarekActualiza
extends Node
## Baja la actualización nueva mientras se juega (o con el teléfono guardado) y la deja lista para la próxima vez que se abra el
## juego: arranque.gd la instala. Este archivo sí viaja en los parches, así que se puede corregir sin hacer otro APK.
## - En Android la baja el gestor de descargas del sistema (sale en las notificaciones y sigue con el juego cerrado).
## - Si no puede, la baja el propio juego por trozos de 8 MB, sin parar la partida, y sigue por donde iba la próxima vez.
const URL_INFO := "https://github.com/aethercode06/cronos/releases/download/zarek-parche/parche.json"
const INFO := "user://parche_info.json"          # el parche instalado
const NUEVA := "user://parche_nuevo.json"        # {base, version, tam, ruta, id}: lo que se está bajando o ya está bajado
const TROZOS := "user://parche_nuevo.part"
const LISTO := "user://parche_nuevo.pck"
const TROZO := 8 * 1024 * 1024
## GREYWOOD (29 dic 2026): lo grande lo baja greywood/puente/bajada.gd, que sigue por donde iba si se corta.
const Bajada := preload("res://greywood/puente/bajada.gd")
var _baja: Bajada
var _puente := 0          # revisión del puente que pide la actualización

signal cambia(texto: String)
static var unico: ZarekActualiza
var texto := ""
var _http: HTTPRequest
var _f: FileAccess

## Uno solo para todo el juego, colgado de la raíz: sigue bajando aunque se cambie de escena.
static func empieza(arbol: SceneTree) -> ZarekActualiza:
	if unico and is_instance_valid(unico):
		return unico
	unico = ZarekActualiza.new()
	unico.name = "Actualiza"
	unico.process_mode = Node.PROCESS_MODE_ALWAYS
	arbol.root.add_child.call_deferred(unico)
	return unico

func _ready() -> void:
	if OS.get_name() != "Android" and OS.get_environment("ZAREK_ACTUALIZA") == "":
		return
	_mira()

func _lee(r: String) -> Dictionary:
	if not FileAccess.file_exists(r):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(r))
	return d if d is Dictionary else {}

func _escribe(r: String, d: Dictionary) -> void:
	var f := FileAccess.open(r, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()

func _di(t: String) -> void:
	texto = t
	cambia.emit(t)

func _pide(url: String, cab: PackedStringArray = [], seg := 15.0) -> Array:
	_http = HTTPRequest.new()
	_http.timeout = seg
	_http.max_redirects = 10
	_http.use_threads = true
	add_child(_http)
	if _http.request(url, cab) != OK:
		_http.queue_free()
		return [HTTPRequest.RESULT_CANT_CONNECT, 0, PackedStringArray(), PackedByteArray()]
	var r: Array = await _http.request_completed
	_http.queue_free()
	return r

## La de GREYWOOD: mira si hay contenido nuevo (si no hay conexión, vuelve a mirar) y lo baja mientras se juega.
func _mira_gw() -> void:
	var base := str(ProjectSettings.get_setting("application/config/version", ""))
	if Engine.has_meta("gw_bajada"):       # ya venía bajando desde la pantalla de arranque
		_baja = Engine.get_meta("gw_bajada")
		Engine.remove_meta("gw_bajada")
	var u := OS.get_environment("ZAREK_ACTUALIZA")
	var url := u if u != "" else URL_INFO.replace("zarek-parche", "greywood-parche")
	var j: Dictionary = {}
	for vez in 40:
		var r := await _pide(url + "?t=%d" % Time.get_unix_time_from_system())
		if int(r[0]) == HTTPRequest.RESULT_SUCCESS and int(r[1]) == 200:
			var x = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
			if x is Dictionary:
				j = x
			break
		if _baja:
			break
		await get_tree().create_timer(minf(5.0 + vez * 5.0, 60.0), true, false, true).timeout
	var c: Dictionary = j.get("contenido", {})
	_puente = int(j.get("puente", 0))
	if _baja == null:
		if str(j.get("base", "")) != base or int(c.get("version", 0)) <= Bajada.mejor(base):
			return
		_baja = Bajada.new()
		_baja.empieza(c, base)
	var v := int(_baja.ficha["version"])
	while _baja.viva():
		match _baja.estado:
			Bajada.COMPRUEBA:
				_di("Comprobando la actualización %d…" % v)
			Bajada.ESPERA:
				_di("Actualización %d · %d %% · sin conexión, sigue sola cuando vuelva" % [v, int(_baja.tanto())])
			_:
				_di("Bajando la actualización %d · %d %%" % [v, int(_baja.tanto())])
		await get_tree().create_timer(1.0, true, false, true).timeout
	if _baja.estado == Bajada.LISTA:
		# que el arranque no la vuelva a ofrecer, salvo que haga falta también un puente nuevo
		if int(Bajada.lee("res://greywood/puente/ficha.json").get("puente", 0)) >= _puente and _puente > 0:
			_escribe(INFO, {"base": base, "version": v})
		_lista({"version": v})
	elif _baja.estado == Bajada.FALLO:
		_di("La actualización %d no cabe: deja unos 300 MB libres" % v)

func _notification(que: int) -> void:
	if _baja == null:
		return
	match que:
		NOTIFICATION_APPLICATION_PAUSED:
			_baja.al_fondo()
		NOTIFICATION_APPLICATION_RESUMED:
			_baja.mira_fuera = true
		NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_PREDELETE:
			_baja.para()

func _mira() -> void:
	if OS.has_feature("greywood") or OS.get_environment("GW_ACTUALIZA") != "":
		_mira_gw()
		return
	var base := str(ProjectSettings.get_setting("application/config/version", ""))
	var u := OS.get_environment("ZAREK_ACTUALIZA")
	var r := await _pide((u if u != "" else (URL_INFO.replace("zarek-parche", "greywood-parche") if OS.has_feature("greywood") else URL_INFO)) + "?t=%d" % Time.get_unix_time_from_system())
	if int(r[0]) != HTTPRequest.RESULT_SUCCESS or int(r[1]) != 200:
		return
	var j = JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())
	if not j is Dictionary or str(j.get("base", "")) != base and OS.get_environment("ZAREK_ACTUALIZA") == "":
		return
	var info := _lee(INFO)
	var hay := int(info.get("version", 0)) if str(info.get("base", "")) == base else 0
	if int(j.get("version", 0)) <= hay:
		return
	var n := _lee(NUEVA)
	if int(n.get("version", 0)) != int(j.version):
		_borra(n)
		n = {"base": str(j.base), "version": int(j.version), "tam": int(j.get("tam", 0)), "url": str(j.url), "ruta": ""}
		_escribe(NUEVA, n)
	if _completa(n):
		_lista(n)
		return
	if not await _con_android(n):
		await _por_trozos(n)

func _completa(n: Dictionary) -> bool:
	for r in [str(n.get("ruta", "")), LISTO]:
		if r != "" and FileAccess.file_exists(r):
			var f := FileAccess.open(r, FileAccess.READ)
			if f and int(n["tam"]) > 0 and f.get_length() == int(n["tam"]):
				return true
	return false

func _lista(n: Dictionary) -> void:
	_di("Actualización %d lista: se pone al volver a abrir el juego" % int(n["version"]))

func _borra(n: Dictionary) -> void:
	for r in [str(n.get("ruta", "")), TROZOS, LISTO]:
		if r != "" and FileAccess.file_exists(r):
			DirAccess.remove_absolute(r if r.begins_with("/") else ProjectSettings.globalize_path(r))

# ---------------------------------------------------------------- el gestor de descargas de Android
## Si la llamada se cayera, la próxima vez no se intenta (gw_dm).
func _con_android(n: Dictionary) -> bool:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime") or FileAccess.file_exists("user://sin_gestor"):
		return false
	var marca := FileAccess.open("user://sin_gestor", FileAccess.WRITE)
	if marca:
		marca.store_string("1")
		marca.close()
	var ok := false
	var ctx = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	var dm = ctx.getSystemService("download") if ctx else null
	if dm:
		if int(n.get("id", 0)) == 0:
			var Req = JavaClassWrapper.wrap("android.app.DownloadManager$Request")
			var Uri = JavaClassWrapper.wrap("android.net.Uri")
			if Req and Uri:
				var q = Req.call("DownloadManager$Request", Uri.parse(str(n["url"])))
				if q:
					q.setTitle("GREYWOOD: actualización %d" % int(n["version"]))
					q.setDescription("Se pondrá la próxima vez que abras el juego")
					q.setNotificationVisibility(1)
					var nombre := "parche_%d.pck" % int(n["version"])
					q.setDestinationInExternalFilesDir(ctx, "", nombre)
					var id = dm.enqueue(q)
					var dir = ctx.getExternalFilesDir("")      # (Godot no deja pasar null donde Java espera un texto)
					if id != null and dir != null and JavaClassWrapper.get_exception() == null:
						n["id"] = int(id)
						n["ruta"] = str(dir.getAbsolutePath()) + "/" + nombre
						_escribe(NUEVA, n)
						ok = true
		else:
			ok = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://sin_gestor"))
	if not ok:
		return false
	_di("Bajando la actualización %d. Puedes jugar o cerrar el juego" % int(n["version"]))
	# mientras se juega, se va mirando cuánto lleva
	var antes := -1
	var quieto := 0
	while true:
		await get_tree().create_timer(4.0, true, false, true).timeout
		if _completa(n):
			_lista(n)
			return true
		var f := FileAccess.open(str(n["ruta"]), FileAccess.READ)
		var l := int(f.get_length()) if f else 0
		quieto = quieto + 1 if l == antes else 0
		antes = l
		if l > 0:
			_di("Bajando la actualización %d · %d %%" % [int(n["version"]), int(100.0 * l / maxf(1.0, float(n["tam"])))])
		if quieto > 45:       # tres minutos sin moverse: por el otro camino
			n["id"] = 0
			n["ruta"] = ""
			_escribe(NUEVA, n)
			return false
	return true

# ---------------------------------------------------------------- por trozos, con lo que ya haya bajado
func _por_trozos(n: Dictionary) -> void:
	var tam := int(n["tam"])
	if tam <= 0:
		return
	var ya := 0
	if FileAccess.file_exists(TROZOS):
		var f0 := FileAccess.open(TROZOS, FileAccess.READ)
		ya = int(f0.get_length())
		f0.close()
	var falla := 0
	while ya < tam and falla < 6:
		_di("Bajando la actualización %d · %d %%" % [int(n["version"]), int(100.0 * ya / tam)])
		var hasta := mini(ya + TROZO, tam) - 1
		var r := await _pide(str(n["url"]), ["Range: bytes=%d-%d" % [ya, hasta]], 120.0)
		var c: PackedByteArray = r[3]
		if int(r[0]) != HTTPRequest.RESULT_SUCCESS or int(r[1]) != 206 or c.size() != hasta - ya + 1:
			falla += 1
			await get_tree().create_timer(3.0 * falla, true, false, true).timeout
			continue
		falla = 0
		var f := FileAccess.open(TROZOS, FileAccess.READ_WRITE if FileAccess.file_exists(TROZOS) else FileAccess.WRITE)
		f.seek_end()
		f.store_buffer(c)
		f.close()
		ya += c.size()
	if ya >= tam:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(TROZOS), ProjectSettings.globalize_path(LISTO))
		_lista(n)
	else:
		_di("")
