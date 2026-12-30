class_name GwGuardado
extends AetherSave
## El guardado, escrito en otro hilo para que no pare el juego. Va aquí y NO en addons/aether/systems/aether_save.gd: ese archivo lo
## carga el autoload Aether antes de que entre la actualización, así que en el teléfono siempre es el del APK. La actualización 18
## le puso ahí una propiedad nueva y el juego se quedaba a medio cargar, sin portada.
var _gm := Mutex.new()
var _gpend = null
var _gcorre := false
var _gtarea := -1

static func poner() -> void:
	if Aether.save is GwGuardado:
		return
	var g := GwGuardado.new()
	g.slot = Aether.save.slot
	g.data = Aether.save.data
	Aether.save = g

func save() -> void:
	var copia := data.duplicate(true)
	_gm.lock()
	_gpend = [slot, copia]
	var ya := _gcorre
	_gcorre = true
	_gm.unlock()
	if not ya:
		if _gtarea >= 0:
			WorkerThreadPool.wait_for_task_completion(_gtarea)
		# (con prisa: sin ella se queda detrás de los sombreados que el motor esté preparando, que tras una actualización son minutos, y hasta
		# entonces no se guardaba nada)
		_gtarea = WorkerThreadPool.add_task(_gvacia, true)

func _gvacia() -> void:
	while true:
		_gm.lock()
		var q = _gpend
		_gpend = null
		if q == null:
			_gcorre = false
			_gm.unlock()
			return
		_gm.unlock()
		var p := _path(q[0])
		if FileAccess.file_exists(p):
			DirAccess.copy_absolute(ProjectSettings.globalize_path(p), ProjectSettings.globalize_path(p + ".bak"))
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(q[1]))
