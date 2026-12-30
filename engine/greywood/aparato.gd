class_name GwAparato
## Cómo está el teléfono: a cuánto va el reloj de su gráfica, si está caliente, si ahorra batería. El 29 de diciembre de 2026 el mismo sitio, con la misma
## imagen, iba tres veces más lento en el teléfono que en otra gráfica parecida: si es el teléfono quien se frena, hay que verlo en la pantalla.
## Se lee cada pocos segundos y nunca más de lo que haga falta. Lo de Android va con seguro: si alguna vez cerró el juego, no se vuelve a llamar.
const SEGURO := "user://gw_aparato_no"
const KGSL := "/sys/class/kgsl/kgsl-3d0/"
static var _t := -100000
static var _tope := 0
static var _reloj := 0
static var _calor := -1
static var _ahorro := false
static var _modo := 0
static var _pm: Variant = null
static var _gm: Variant = null
static var _listo := false

static func _lee(r: String) -> String:
	for p: String in [r, "user://" + "../".repeat(OS.get_user_data_dir().count("/") + 2) + r.trim_prefix("/")]:      # (Android no deja abrir /sys por su nombre)
		var f := FileAccess.open(p, FileAccess.READ)
		if f:
			var l := f.get_line().strip_edges()
			if l != "":
				return l
	return ""

static func _android() -> void:
	_listo = true
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime") or FileAccess.file_exists(SEGURO):
		return
	var f := FileAccess.open(SEGURO, FileAccess.WRITE)
	if f == null:
		return
	f.store_string("1")
	f.close()
	var ctx: Variant = Engine.get_singleton("AndroidRuntime").getApplicationContext()
	if ctx:
		_pm = ctx.getSystemService("power")
		_gm = ctx.getSystemService("game")
	if _pm:
		_calor = int(_pm.getCurrentThermalStatus())
		_ahorro = bool(_pm.isPowerSaveMode())
	if _gm:
		_modo = int(_gm.getGameMode())
	JavaClassWrapper.get_exception()
	DirAccess.remove_absolute(SEGURO)

## Se mira como mucho cada cuatro segundos.
static func mira() -> void:
	var a := Time.get_ticks_msec()
	if a - _t < 4000:
		return
	_t = a
	if not _listo:
		_tope = int(_lee(KGSL + "max_gpuclk")) / 1000000
		_android()
	elif _pm:
		_calor = int(_pm.getCurrentThermalStatus())
		_ahorro = bool(_pm.isPowerSaveMode())
	if _tope > 0:
		_reloj = int(_lee(KGSL + "gpuclk")) / 1000000

## 0 nada, 1 tibio, 2 caliente (el teléfono ya se frena), 3 o más, muy caliente. −1: no se sabe.
static func calor() -> int:
	return _calor

static func ahorra() -> bool:
	return _ahorro or _modo == 3

static func texto() -> String:
	mira()
	var l := PackedStringArray()
	if _tope > 0:
		l.append("%d/%d MHz" % [_reloj, _tope])
	if _calor > 0:
		l.append("calor %d" % _calor)
	if _ahorro:
		l.append("ahorro de batería")
	if _modo > 1:
		l.append("modo juego %d" % _modo)
	return " · ".join(l)
