extends RefCounted
## Bajada de una actualización de GREYWOOD que NO se pierde si se corta la conexión (29 dic 2026: «empieza a descargarse y se
## para»). Va en su propio hilo con HTTPClient: escribe según llega, si algo se corta sigue por el byte en que iba (Range) y no se
## rinde nunca. Lo que se baja va comprimido (.gwz) y no se da por bueno hasta que su huella (sha256) coincide.
## No puede usar nada del juego: también la usa puente.gd, que corre antes de cargar el contenido.
## ficha = {version, url, tam (lo que se baja), sha (del .gwz), tam_pck, sha_pck}
## .gwz = "GWZ1", y bloques: u32 tamaño original, u32 tamaño comprimido, datos zstd.
const CARPETA := "user://"
const MUDO := 12000           # ms sin recibir nada = cortada: se vuelve a conectar
const TROZO := 65536

enum {QUIETA, BAJANDO, ESPERA, COMPRUEBA, LISTA, FALLO}
var estado := QUIETA
var bajado := 0               # bytes que ya están en el teléfono
var total := 0
var cortes := 0
var ficha: Dictionary
var _hilo: Thread
var _para := false
var mira_fuera := false       # al volver al juego: ¿la acabó Android mientras tanto?

static func pck(v: int) -> String:
	return CARPETA + "contenido_%d.pck" % v
static func parte(v: int) -> String:
	return CARPETA + "contenido_%d.gwz.part" % v
static func marca(v: int) -> String:
	return CARPETA + "contenido_%d.json" % v

static func largo(r: String) -> int:
	if not FileAccess.file_exists(r):
		return 0
	var f := FileAccess.open(r, FileAccess.READ)
	return int(f.get_length()) if f else 0

static func lee(r: String) -> Dictionary:
	if not FileAccess.file_exists(r):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(r))
	return d if d is Dictionary else {}

static func borra(r: String) -> void:
	if FileAccess.file_exists(r):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(r))

## Está entera y comprobada: la marca se escribe lo último de todo.
static func puesta(v: int, base: String) -> bool:
	var m := lee(marca(v))
	return int(m.get("tam_pck", 0)) > 0 and str(m.get("base", "")) == base and largo(pck(v)) == int(m["tam_pck"])

## La más nueva que esté entera (0 = ninguna).
static func mejor(base: String) -> int:
	var v := 0
	for n in DirAccess.get_files_at(CARPETA):
		if n.begins_with("contenido_") and n.ends_with(".json"):
			var k := int(n.trim_prefix("contenido_").trim_suffix(".json"))
			if k > v and puesta(k, base):
				v = k
	return v

## Fuera todo lo que no sea de estas versiones.
static func limpia(guarda: Array) -> void:
	for n in DirAccess.get_files_at(CARPETA):
		if n.begins_with("contenido_") and not int(n.trim_prefix("contenido_").get_slice(".", 0)) in guarda:
			borra(CARPETA + n)

func empieza(f: Dictionary, base: String) -> void:
	ficha = f.duplicate()
	ficha["base"] = base
	total = int(f["tam"])
	bajado = mini(largo(parte(int(f["version"]))), total)
	estado = BAJANDO
	_hilo = Thread.new()
	_hilo.start(_corre)

## Al cerrar: se para y lo bajado se queda para la próxima vez.
func para() -> void:
	_para = true
	if _hilo and _hilo.is_started():
		_hilo.wait_to_finish()

func viva() -> bool:
	return estado in [BAJANDO, ESPERA, COMPRUEBA]

func tanto() -> float:
	return 100.0 * bajado / maxf(1.0, float(total))

func _corre() -> void:
	var v := int(ficha["version"])
	_de_fuera(v)
	var fallos := 0            # seguidos sin ganar ni un byte
	var malas := 0
	while not _para:
		if mira_fuera:
			mira_fuera = false
			_de_fuera(v)
		if bajado < total:
			estado = BAJANDO
			var antes := bajado
			_tramo(parte(v))
			if _para:
				return
			if bajado < total:
				cortes += 1
				fallos = 0 if bajado > antes else fallos + 1
				estado = ESPERA if fallos > 0 else BAJANDO
				_duerme(mini(500 * (1 << mini(fallos, 4)), 5000))
			continue
		estado = COMPRUEBA
		if _huella(parte(v)) == str(ficha["sha"]):
			var r := _abre(v)
			if r == OK:
				estado = LISTA
				return
			if _para:
				return
			if r == ERR_FILE_CANT_WRITE:       # no cabe: volver a bajarla no lo arregla
				estado = FALLO
				return
		if _para:
			return
		borra(parte(v))        # llegó dañada: otra vez desde el principio (tres veces como mucho)
		bajado = 0
		malas += 1
		if malas >= 3:
			estado = FALLO
			return

func _duerme(ms: int) -> void:
	var t := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < t and not _para:
		OS.delay_msec(50)

## Una conexión: baja desde donde iba hasta que acabe o se corte.
func _tramo(ruta: String) -> void:
	var url := str(ficha["url"])
	for salto in 8:
		var tls := url.begins_with("https://")
		var resto := url.trim_prefix("https://").trim_prefix("http://")
		var i := resto.find("/")
		if i < 0:
			return
		var sitio := resto.substr(0, i)
		var camino := resto.substr(i)
		var puerto := 443 if tls else 80
		if sitio.contains(":"):
			puerto = int(sitio.get_slice(":", 1))
			sitio = sitio.get_slice(":", 0)
		var c := HTTPClient.new()
		c.blocking_mode_enabled = false
		c.read_chunk_size = TROZO
		if c.connect_to_host(sitio, puerto, TLSOptions.client() if tls else null) != OK:
			return
		if not _espera(c, [HTTPClient.STATUS_RESOLVING, HTTPClient.STATUS_CONNECTING]) or c.get_status() != HTTPClient.STATUS_CONNECTED:
			return
		if c.request(HTTPClient.METHOD_GET, camino, ["User-Agent: GREYWOOD", "Accept: */*", "Accept-Encoding: identity", "Range: bytes=%d-" % bajado]) != OK:
			return
		if not _espera(c, [HTTPClient.STATUS_REQUESTING]) or not c.has_response():
			return
		var cod := c.get_response_code()
		if cod in [301, 302, 303, 307, 308]:
			var a := ""
			for h in c.get_response_headers():
				if h.to_lower().begins_with("location:"):
					a = h.substr(9).strip_edges()
			c.close()
			if a == "":
				return
			url = a if a.begins_with("http") else url.substr(0, url.find("/", 8)) + a
			continue
		if cod == 200 and bajado > 0:       # no sabe seguir por la mitad: desde el principio
			borra(ruta)
			bajado = 0
		elif cod != 206 and cod != 200:
			c.close()
			return
		elif cod == 206 and not _desde_donde(c):
			c.close()
			return
		_recibe(c, ruta)
		c.close()
		return

## ¿Manda de verdad desde el byte que se le pidió?
func _desde_donde(c: HTTPClient) -> bool:
	for h in c.get_response_headers():
		if h.to_lower().begins_with("content-range:"):
			return h.to_lower().contains("bytes %d-" % bajado)
	return false

func _espera(c: HTTPClient, mientras: Array) -> bool:
	var t := Time.get_ticks_msec()
	while c.get_status() in mientras:
		if _para or Time.get_ticks_msec() - t > MUDO:
			return false
		if c.poll() != OK:
			return false
		OS.delay_msec(5)
	return true

func _recibe(c: HTTPClient, ruta: String) -> void:
	var f := FileAccess.open(ruta, FileAccess.READ_WRITE if FileAccess.file_exists(ruta) else FileAccess.WRITE)
	if f == null:
		return
	f.seek(bajado)
	var t := Time.get_ticks_msec()
	var sucio := 0
	while c.get_status() == HTTPClient.STATUS_BODY and not _para and bajado < total:
		if c.poll() != OK or c.get_status() != HTTPClient.STATUS_BODY:
			break
		var b := c.read_response_body_chunk()
		if b.is_empty():
			if Time.get_ticks_msec() - t > MUDO:
				break
			OS.delay_msec(4)
			continue
		t = Time.get_ticks_msec()
		if bajado + b.size() > total:
			b = b.slice(0, total - bajado)
		f.store_buffer(b)
		if f.get_error() != OK:      # memoria llena
			break
		bajado += b.size()
		sucio += b.size()
		if sucio > 1048576:
			f.flush()
			sucio = 0
	f.close()
	bajado = mini(largo(ruta), total)      # lo que de verdad ha quedado escrito

func _huella(ruta: String) -> String:
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null:
		return ""
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	var falta := f.get_length()
	while falta > 0 and not _para:
		var b := f.get_buffer(mini(falta, 1048576))
		if b.is_empty():
			return ""
		h.update(b)
		falta -= b.size()
	return h.finish().hex_encode() if not _para else ""

func _abre(v: int) -> Error:
	var f := FileAccess.open(parte(v), FileAccess.READ)
	if f == null or f.get_buffer(4).get_string_from_ascii() != "GWZ1":
		return ERR_FILE_CORRUPT
	borra(marca(v))
	var s := FileAccess.open(pck(v), FileAccess.WRITE)
	if s == null:
		return ERR_FILE_CANT_WRITE
	while f.get_position() < f.get_length():
		if _para:
			return ERR_BUSY
		var orig := f.get_32()
		var b := f.get_buffer(f.get_32()).decompress(orig, FileAccess.COMPRESSION_ZSTD)
		if b.size() != orig:
			return ERR_FILE_CORRUPT
		s.store_buffer(b)
		if s.get_error() != OK:
			s.close()
			borra(pck(v))
			return ERR_FILE_CANT_WRITE
	s.close()
	if largo(pck(v)) != int(ficha["tam_pck"]) or _huella(pck(v)) != str(ficha["sha_pck"]):
		borra(pck(v))
		return ERR_FILE_CORRUPT
	var m := FileAccess.open(marca(v), FileAccess.WRITE)
	if m == null:
		return ERR_FILE_CANT_WRITE
	m.store_string(JSON.stringify({"base": ficha["base"], "version": v, "tam_pck": ficha["tam_pck"]}))
	m.close()
	f.close()
	borra(parte(v))
	return OK

# ---------------------------------------------------------------- con el juego guardado o cerrado
## Al salir del juego a medias, Android la baja por su cuenta (solo con Wi-Fi: empieza de cero y gastaría datos dos veces).
## Lo que traiga solo vale si su huella coincide: Android reserva el archivo entero antes de llenarlo, el tamaño no dice nada.
const FONDO := "user://contenido_fondo.json"
const SIN_GESTOR := "user://sin_gestor"      # si la llamada se cayera, no se vuelve a intentar

func al_fondo() -> void:
	if OS.get_name() != "Android" or not viva() or not Engine.has_singleton("AndroidRuntime") or FileAccess.file_exists(SIN_GESTOR):
		return
	var v := int(ficha["version"])
	if int(lee(FONDO).get("version", 0)) == v:
		return
	_apunta(SIN_GESTOR, {})
	var ctx = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	var dm = ctx.getSystemService("download") if ctx else null
	var Req = JavaClassWrapper.wrap("android.app.DownloadManager$Request") if dm else null
	var Uri = JavaClassWrapper.wrap("android.net.Uri") if dm else null
	var q = Req.call("DownloadManager$Request", Uri.parse(str(ficha["url"]))) if Req and Uri else null
	if q:
		var nombre := "contenido_%d.gwz" % v
		q.setTitle("GREYWOOD: actualización %d" % v)
		q.setDescription("Se pondrá cuando vuelvas a abrir el juego")
		q.setNotificationVisibility(1)
		q.setAllowedOverMetered(false)
		q.setDestinationInExternalFilesDir(ctx, "", nombre)
		var id = dm.enqueue(q)
		var dir = ctx.getExternalFilesDir("")
		if id != null and dir != null and JavaClassWrapper.get_exception() == null:
			_apunta(FONDO, {"version": v, "id": int(id), "ruta": str(dir.getAbsolutePath()) + "/" + nombre})
	borra(SIN_GESTOR)

static func _apunta(r: String, d: Dictionary) -> void:
	var f := FileAccess.open(r, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()

func _de_fuera(v: int) -> void:
	var d := lee(FONDO)
	var r := str(d.get("ruta", ""))
	if r == "" or not FileAccess.file_exists(r):
		return
	if int(d.get("version", 0)) != v:
		DirAccess.remove_absolute(r)
		borra(FONDO)
		return
	if largo(r) == total and _huella(r) == str(ficha["sha"]):
		if DirAccess.copy_absolute(r, ProjectSettings.globalize_path(parte(v))) == OK:
			bajado = total

## Ya está puesta: fuera lo que trajo Android.
static func limpia_fondo() -> void:
	var r := str(lee(FONDO).get("ruta", ""))
	if r != "" and FileAccess.file_exists(r):
		DirAccess.remove_absolute(r)
	borra(FONDO)
