extends "res://tests/gw_persona.gd"
## Como el usuario: recién puesta la actualización, la carga entera, y luego jugando andando. Cuánto tarda cada fotograma y qué pasaba en los largos.
var _t0 := Time.get_ticks_msec()
var _us := 0
var _ds := []
var _min := []
var _ult := 0
var _c0 := []
func _ready() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	super()

func _atraviesa(_d: float) -> void:      # (esto no es del juego, y cuesta)
	pass

func _c() -> Array:
	return [Performance.PIPELINE_COMPILATIONS_CANVAS, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_DRAW,
		Performance.PIPELINE_COMPILATIONS_SPECIALIZATION].map(func(x): return int(Performance.get_monitor(x)))

func _dice(que: String, l: Array) -> void:
	if l.is_empty(): return
	var o := l.duplicate()
	o.sort()
	var b := _c()
	printerr("MACJ %s %s · %d fotogramas · mediana %.1f · una de cada veinte %.1f · una de cada cien %.1f · peor %.0f · >33: %d · >50: %d · >100: %d · >250: %d · preparados %s" % [OS.get_environment("MAC_QUE"), que, o.size(),
		o[o.size() / 2], o[o.size() * 95 / 100], o[o.size() * 99 / 100], o[-1], o.filter(func(x): return x > 33.4).size(), o.filter(func(x): return x > 50.0).size(), o.filter(func(x): return x > 100.0).size(),
		o.filter(func(x): return x > 250.0).size(), range(5).map(func(i): return b[i] - _c0[i])])

func _process(d: float) -> void:
	super(d)
	Engine.max_fps = 0      # las dos versiones, sin límite: con él, macOS duerme de más y salen tirones que no son del juego
	var t := Time.get_ticks_usec()
	var ms := (t - _us) / 1000.0
	_us = t
	if pa == null or not pa.jugando or gw.get("_carga") != null or pa.tiempo < 1.0:
		if Time.get_ticks_msec() - _ult > 10000:
			_ult = Time.get_ticks_msec()
			printerr("MACJ %s t %.0f s · %s · %s" % [OS.get_environment("MAC_QUE"), (Time.get_ticks_msec() - _t0) / 1000.0, _c(), gw._carga_txt.text if gw and gw.get("_carga") != null and is_instance_valid(gw._carga_txt) else "sin empezar"])
		return
	if _c0.is_empty():
		_c0 = _c()
		_ult = Time.get_ticks_msec()
		printerr("MACJ %s empieza a jugar a los %.0f s · %s" % [OS.get_environment("MAC_QUE"), (_ult - _t0) / 1000.0, _c0])
		return
	_ds.append(ms)
	_min.append(ms)
	if Time.get_ticks_msec() - _ult > 60000:
		_ult = Time.get_ticks_msec()
		_dice("HASTA AHORA", _ds)
		if OS.get_environment("MAC_FOTOS") != "":
			get_viewport().get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [OS.get_environment("MAC_FOTOS"), OS.get_environment("MAC_QUE"), int(pa.tiempo)], 0.85)
			_us = Time.get_ticks_usec()
		_dice("minuto %.0f, fase %s, resolución %.0f %%" % [pa.tiempo / 60.0, re.fase if re else "-", get_viewport().scaling_3d_scale * 100.0], _min)
		_min = []

func _exit_tree() -> void:
	_dice("EN TOTAL", _ds)
