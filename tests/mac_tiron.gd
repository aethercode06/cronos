extends "res://tests/mac_persona.gd"
## Cada fotograma, por dentro, a un CSV: cuánto se fue en la física, en el juego, en pedir el dibujo y en la gráfica, qué se dibujó y qué se acababa de hacer.
class Ini extends Node:
	var de
	func _physics_process(_d: float) -> void: de._fi = Time.get_ticks_usec()
	func _process(_d: float) -> void: de._empieza()
class Fin extends Node:
	var de
	func _physics_process(_d: float) -> void:
		de._fs += Time.get_ticks_usec() - de._fi
		de._fn += 1
	func _process(_d: float) -> void:
		de._pf = Time.get_ticks_usec()
		de._aplaza.call_deferred()
var _fi := 0
var _fs := 0
var _fn := 0
var _pi := 0
var _pf := 0
var _pa := 0
var _d0 := 0      # empieza a dibujar
var _d1 := 0      # acaba
var _vpr: RID
var _csv: FileAccess
func _ready() -> void:
	for x in [[Ini.new(), -2000], [Fin.new(), 2000]]:
		x[0].de = self
		x[0].process_priority = x[1]
		x[0].process_physics_priority = x[1]
		x[0].process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(x[0])
	_vpr = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_vpr, true)
	RenderingServer.frame_pre_draw.connect(func(): _d0 = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func(): _d1 = Time.get_ticks_usec())
	_csv = FileAccess.open("%s/../cada_%s.csv" % [OS.get_environment("MAC_FOTOS"), OS.get_environment("MAC_QUE")], FileAccess.WRITE)
	_csv.store_line("hora;ms;juego;aplazado;antes;dibujar;luego;fisica;pasos;cpu;prepara;gpu;llamadas;triangulos;llamadas_s;triangulos_s;fase;x;z;giro;activos;parejas;islas;notas")
	super()

func _empieza() -> void:
	var t := Time.get_ticks_usec()
	if _pi > 0 and pa and pa.jugando and gw.get("_carga") == null and pa.tiempo > 1.0:
		var v := func(a, b): return RenderingServer.viewport_get_render_info(_vpr, a, b)
		_csv.store_line("%.3f;%.2f;%.2f;%.2f;%.2f;%.2f;%.2f;%.2f;%d;%.2f;%.2f;%.2f;%d;%d;%d;%d;%s;%.2f;%.2f;%.3f;%d;%d;%d;%s" % [Time.get_unix_time_from_system(), (t - _pi) / 1000.0, (_pf - _pi) / 1000.0, (_pa - _pf) / 1000.0, (_d0 - _pa) / 1000.0,
			(_d1 - _d0) / 1000.0, (t - _d1) / 1000.0, _fs / 1000.0, _fn, RenderingServer.viewport_get_measured_render_time_cpu(_vpr), RenderingServer.get_frame_setup_time_cpu(), RenderingServer.viewport_get_measured_render_time_gpu(_vpr),
			v.call(0, 2), v.call(0, 1), v.call(1, 2), v.call(1, 1), re.fase if re else "-", pl.global_position.x, pl.global_position.z, pl._yaw,
			Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT), ",".join(PackedStringArray(GwTirones.notas))])
	_pi = t
	_fs = 0
	_fn = 0

func _aplaza() -> void:
	_pa = Time.get_ticks_usec()

func _exit_tree() -> void:
	super()
	_csv.close()
