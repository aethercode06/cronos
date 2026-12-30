extends Node
class_name GwCalidad
## Que vaya fluido en cualquier teléfono. Dos mandos:
##  · la resolución de lo 3D (letras y botones siguen enteros), que sale de lo que tarda la gráfica en dibujar un fotograma;
##  · el nivel (NIVELES): cuántas sombras, a qué distancia y con cuánto detalle, que baja si el que no llega es el procesador.
## Sube y baja solo, con memoria: un nivel que ya no aguantó no se vuelve a probar en un rato (así no va y viene).
## Nada de lo que cambia aquí en marcha obliga a preparar sombreados nuevos (sería un tirón): eso se decide al empezar (`prepara`).
## MEDIR (Ajustes → Imagen): quita una cosa cada vez y apunta lo que se gana, para saber qué frena en ese teléfono.
const NIVELES := [
	{"focos": 3, "luna": 36.0, "lod": 1.5, "luz": 20.0, "mapa": 4096, "fina": true, "anis": 2},
	{"focos": 2, "luna": 26.0, "lod": 2.5, "luz": 15.0, "mapa": 2048, "fina": false, "anis": 1},
	{"focos": 1, "luna": 20.0, "lod": 4.0, "luz": 12.0, "mapa": 2048, "fina": false, "anis": 1},
	{"focos": 0, "luna": 14.0, "lod": 6.0, "luz": 10.0, "mapa": 1024, "fina": false, "anis": 0}]
## Los fotogramas por segundo que se buscan: 60, y 120 si la pantalla los da y al teléfono le sobra. Nunca entre medias: a 60 y pico en una pantalla
## de 120, unos fotogramas duran el doble que otros y se ve a tirones.
## REGLA: cada cambio de aquí es un tirón (la gráfica rehace sus lienzos), así que se cambia poco y por fotogramas que de verdad llegan tarde, no por
## lo que tarda la gráfica: parado le sobra, y si se sube entonces, al echar a andar hay que bajarlo otra vez (se notaba justo ahí).
const ESCALONES := [1.0, 0.87, 0.75, 0.64]
## Dónde se guarda lo que aguanta el teléfono. Cambiar el nombre cuando el juego pese mucho menos: con lo guardado de antes seguiría en lo más bajo.
const CLAVE := "gw_cal_21"
var obj := 60
var meta := 13.0                # ms de gráfica por fotograma (con algo de margen)
var esc := 1                     # el escalón de resolución
var _tarde := 0                  # fotogramas que han llegado tarde en este segundo
var _malos := 0                  # segundos seguidos con bastantes tarde
var _limpio := 0.0               # segundos sin ninguno tarde…
var _andado := 0.0               # …y de ellos, andando
var _ensaya := 0                 # veces que ha probado a subir (dos por partida)
var _subio := -1000.0
var _t_us := 0
var _hz := 0.0                   # a cuánto puede ir la pantalla
var _falla120 := 0
var _no120 := false
## A 120 solo si llega de verdad. Antes, elegido a mano, lo perseguía sin fin: bajaba la resolución al 36 % y el nivel al último y aun así iba a 20
## (vídeo del usuario, 29 dic 2026). Ahora, si en unos segundos no llega, vuelve a 60 con la imagen que tenía.
var _antes120 := [1, 1]          # escalón y nivel de antes de probar 120
var _otra120 := 0.0              # cuándo se puede volver a probar
var _veces120 := 0
var _pre := 0                    # sombreados que la gráfica lleva preparados
var _prep_n := 0
var _t_pre := 0.0                # segundos que quedan sin juzgar: preparándolos va lento, y no es culpa de la calidad
## EL RITMO. A 60 en una pantalla de 120 quien lo marca es la pantalla (Swappy: un fotograma cada dos refrescos), y el motor se lo dice al cambiar
## `Engine.max_fps`. Pero cada vez que Android rehace la ventana (al abrir el juego, al volver de otra aplicación, al tocar la sincronía) el motor la crea
## «a lo que dé la pantalla» y no se lo vuelve a decir: la pantalla va a 120, el procesador frena a 60 con su propio reloj, y cada fotograma dura uno, dos o
## tres refrescos. En el contador, 60; en la vista, a tirones (leído en el motor 4.7.2 el 30 dic 2026: swap_chain_resize). Por eso se repite cada medio
## segundo; si no ha cambiado nada, no hace nada.
## Y se pide un poco más (62 son dos refrescos igual): con 60 justos frena también el procesador, los dos relojes se van cruzando, y a cada cruce un
## fotograma llega tarde aunque sobre tiempo. Si en ese teléfono la pantalla no marcara el ritmo se nota en que pasa de 61: entonces, 60 justos.
var ritmo := OS.get_name() == "Android" or OS.get_environment("GW_RITMO") != ""
var _t_ritmo := 0.0
var _pasa := 0                   # segundos seguidos por encima de lo pedido
var _seg_us := 0
var tirones: GwTirones
var juego: Node3D
var nivel := 1
var g := 0.0                    # ms de la gráfica, media suave
var c := 0.0                    # ms del procesador
var fps := 60.0
var _t := 0.0
var _n := 0
var _techo := 0.0               # la resolución de partida para esta pantalla
var _suelo := 0.36               # y de ahí no se baja (quinientas líneas)
var _ahora := 0.0
var midiendo := false
var _lineas := 0.0               # las que caben en este teléfono, medidas en la carga (GwMedida)…
var _lineas120 := 0.0            # …y yendo a 120 (0 = a 120 no llega)
var _prep := 0                   # sombreados preparados en el último segundo

static var _movil := -1
static func movil() -> bool:
	if _movil < 0:
		_movil = int(ZarekJuego.movil() and OS.get_environment("GW_SH_PC") == "")
	return _movil == 1

static var _hechos := {}
## El sombreado, en su versión para teléfono (las partes con MOVIL). Se lee como texto: cargarlo lo prepararía dos veces.
static func sombreado(ruta: String) -> Shader:
	if not movil():
		return load(ruta)
	if not _hechos.has(ruta):
		var t := FileAccess.get_file_as_string(ruta)
		if t == "":
			t = (load(ruta) as Shader).code
		var i := t.find(";", t.find("shader_type")) + 1
		var s := Shader.new()
		s.code = t.substr(0, i) + "\n#define MOVIL\n" + t.substr(i)
		_hechos[ruta] = s
	return _hechos[ruta]

## Un sombreado escrito en el propio código: uno para siempre (haciéndolo cada vez, la gráfica lo prepara cada vez).
static func de_codigo(c: String) -> Shader:
	if not _hechos.has(c):
		var s := Shader.new()
		s.code = c
		_hechos[c] = s
	return _hechos[c]

func construir(j: Node3D) -> void:
	juego = j
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 900
	if movil():
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
		# la sombra de la luna, en un tramo: con dos, la casa y los árboles se dibujaban dos veces más, y de tres metros para allá salía con la mitad
		# de finura (cada tramo se queda con medio mapa)
		juego.luna.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		juego._calidad_sombra(1)
		if juego.env.sky:
			juego.env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL      # (el reflejo del cielo, a trozos: entero de golpe era un tirón en cada rayo)
	tirones = GwTirones.new()
	add_child(tirones)
	_hz = maxf(DisplayServer.screen_get_refresh_rate(), _hz_pantalla())
	var g0: Dictionary = Aether.save.get_value(CLAVE, {})      # lo que aguantó la última vez: así no empieza cada partida probando
	_lineas = float(g0.get("lineas", 0.0))
	_lineas120 = float(g0.get("lineas120", 0.0))
	esc = clampi(int(g0.get("esc", 1)), 0, 3)
	elige(int(juego.calidad), int(g0.get("nivel", 1)))

## La pantalla dice a cuánto va AHORA, no a cuánto puede ir (con el juego a 60, decía 60 y nunca se pasaba a 120).
func _hz_pantalla() -> float:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return 0.0
	var act = Engine.get_singleton("AndroidRuntime").getActivity()
	if act == null:
		return 0.0
	var wm = act.getWindowManager()
	var di = wm.getDefaultDisplay() if wm else null
	var l = di.getSupportedModes() if di else null
	var r := 0.0
	if l is Array:
		for m in l:
			if m:
				r = maxf(r, float(m.getRefreshRate()))
	return r

## Lo que ha salido al medir el teléfono (GwMedida): se empieza por ahí, sin probar jugando.
func medido(lineas: float, lineas120: float, n: int) -> void:
	_lineas = lineas
	_lineas120 = lineas120
	if juego.calidad == 0:
		elige(0, n)
		esc = 0
	Aether.save.set_value(CLAVE, {"esc": 0, "nivel": n, "lineas": _lineas, "lineas120": _lineas120})

## 0 automática, 1 baja, 2 media, 3 alta (ajustes.gd).
func elige(q: int, sabido := 1) -> void:
	_techo = 0.0
	_malos = 0
	_limpio = 0.0
	_andado = 0.0
	_ensaya = 0
	if q > 0:
		esc = 0
	if movil():
		pon([sabido, 3, 2, 0][q])

func pon(n: int) -> void:
	nivel = clampi(n, 0, NIVELES.size() - 1)
	var q: Dictionary = NIVELES[nivel]
	var vp := get_viewport()
	var i: GwInterior = juego.interior
	if i:
		i.max_focos = q["focos"]
	juego.luna.directional_shadow_max_distance = q["luna"]
	vp.mesh_lod_threshold = q["lod"]
	vp.anisotropic_filtering_level = q["anis"]
	if vp.positional_shadow_atlas_size != q["mapa"]:
		vp.positional_shadow_atlas_size = q["mapa"]
	juego.flash.shadow_caster_mask = GwInterior.CAPA_CERCA if juego.alcance else (GwInterior.MASCARA_SOMBRA | (GwInterior.CAPA_SOMBRA_FINA if q["fina"] else 0))
	if i:
		for f in i.focos:
			(f["sp"] as SpotLight3D).shadow_caster_mask = GwInterior.CAPA_FOCO if juego.alcance else GwInterior.MASCARA_SOMBRA
	if juego.alcance and movil() and juego.atmosfera:      # el rayo que entra por la ventana: la casa y lo que está a mano
		for sp in juego.atmosfera._focos:
			(sp as SpotLight3D).shadow_caster_mask = 1 | GwInterior.CAPA_CERCA
	if juego.alcance:
		juego.alcance.fina = q["fina"]
	if juego.luz:
		juego.luz.cada = 1.0 / float(q["luz"])

var g_prueba := -1.0              # tests/gw_medir.gd: como si la gráfica tardara esto

## Los fundidos a negro son láminas del tamaño de la pantalla que casi siempre están transparentes: el motor las pinta igual. Sin nada que tapar, fuera.
## (Aquí y no en `tick`, que se para en los menús.)
func _process(d: float) -> void:
	_t_ritmo -= d
	if ritmo and _t_ritmo <= 0.0 and not midiendo:
		_t_ritmo = 0.5
		frena()
	for q in [juego.get("damian"), juego.partida, juego.partida.lugares if juego.partida else null]:
		if q and q.get("_negro") is ColorRect:
			var r: ColorRect = q.get("_negro")
			r.visible = r.color.a > 0.002

func tick(delta: float) -> void:
	if not movil() or OS.get_environment("GW_FOTOS") != "" or midiendo:
		return
	var vp := get_viewport()
	var rid := vp.get_viewport_rid()
	_ahora += delta
	if _techo == 0.0:
		var t := DisplayServer.screen_get_size()
		RenderingServer.viewport_set_measure_render_time(rid, true)
		var alto := maxf(1.0, float(mini(t.x, t.y)))
		var li: float = [800.0, 600.0, 760.0, 1000.0][juego.calidad]
		if juego.calidad == 0 and _lineas > 0.0:
			li = _lineas120 if obj == 120 and _lineas120 > 0.0 else _lineas
		_techo = clampf(li / alto, 0.3, 0.95)
		_suelo = minf(500.0 / alto, _techo)
		_pon_esc(esc)
	g = lerpf(g, RenderingServer.viewport_get_measured_render_time_gpu(rid) if g_prueba < 0.0 else g_prueba, 0.05)
	# (TIME_PROCESS no vale: lleva dentro lo que se espera a la gráfica y a la pantalla)
	c = lerpf(c, tirones._juego + RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu(), 0.05)
	var pre := int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))
	if pre - _pre > 2:
		_t_pre = 1.5
	_prep_n += maxi(0, pre - _pre) if _pre > 0 else 0
	_pre = pre
	_t_pre = maxf(0.0, _t_pre - delta)
	var us := Time.get_ticks_usec()
	if (us - _t_us) > 1500000 / obj:
		_tarde += 1
	_t_us = us
	var v := Vector2(juego.player.velocity.x, juego.player.velocity.z).length() if juego.player else 0.0
	tirones.andando = v > 0.5
	tirones.cuenta = juego.partida != null and juego.partida.jugando and juego.partida.tiempo > 5.0 and not get_tree().paused
	_t += delta
	_n += 1
	if _t < 1.0:
		return
	fps = _n / _t
	var hz := _n * 1000000.0 / maxi(1, us - _seg_us)      # (con el reloj de verdad: el tiempo que da el motor viene redondeado)
	_seg_us = us
	_pasa = _pasa + 1 if ritmo and hz > obj * 1.02 and hz < obj * 1.2 else 0
	if _pasa >= 4:
		ritmo = false
		frena()
	_prep = _prep_n
	_prep_n = 0
	var malo := _tarde > obj / 7 or fps < obj * 0.85
	_malos = _malos + 1 if malo else maxi(0, _malos - 1)
	_limpio = 0.0 if malo else _limpio + _t
	_andado = 0.0 if malo else _andado + (_t if v > 0.5 else 0.0)
	_t = 0.0
	_n = 0
	_tarde = 0
	if get_tree().paused or not juego.interior or juego.partida and not juego.partida.jugando:
		_malos = 0
		return
	if tirones.cuenta:
		var pa := DisplayServer.screen_get_size()
		tirones.marcha.segundo(fps, g, c, [obj, int(vp.scaling_3d_scale * mini(pa.x, pa.y)), nivel, int(ritmo), int(round(DisplayServer.screen_get_refresh_rate()))])
	if _t_pre > 0.0:
		_malos = 0
		return
	_fluidez()
	if obj == 120 and (esc >= 2 or nivel >= 2):
		return              # por debajo de aquí no se baja para llegar a 120: antes, 60 y bien
	if _malos >= 3:
		_malos = 0
		var recien := _ahora - _subio < 25.0
		if recien:
			_ensaya = 2      # ha probado a subir y no llega: ya no lo intenta más
		var graf := g > meta * 0.8 or g <= 0.3
		if graf and esc < ESCALONES.size() - 1:
			_pon_esc(esc + 1)
		elif nivel < NIVELES.size() - 1:
			pon(nivel + 1)
		elif esc < ESCALONES.size() - 1:
			_pon_esc(esc + 1)
		_guarda()
	elif _limpio > 45.0 and _andado > 15.0 and _ensaya < 2 and v < 0.2 and g < meta * 0.9 and (esc > 0 or nivel > 0 and juego.calidad in [0, 3]):      # (g no dice lo que sobra: con poco trabajo el teléfono baja el reloj de la gráfica y tarda lo mismo)
		_ensaya += 1
		_limpio = 0.0
		_andado = 0.0
		_subio = _ahora
		if esc > 0:
			_pon_esc(esc - 1)
		else:
			pon(nivel - 1)
		_guarda()

func _pon_esc(k: int) -> void:
	esc = k
	var q := maxf(_suelo, _techo * float(ESCALONES[k]))
	if absf(get_viewport().scaling_3d_scale - q) > 0.005:
		get_viewport().scaling_3d_scale = q
		GwTirones.nota("resolución")

func _guarda() -> void:
	if juego.calidad == 0:
		Aether.save.set_value(CLAVE, {"esc": esc, "nivel": nivel, "lineas": _lineas, "lineas120": _lineas120})

## Pasa a 120 cuando sobra de verdad, también andando, y si no llega vuelve a 60 y ahí se queda. Elegido a mano en los ajustes, manda lo elegido.
func _fluidez() -> void:
	var quiere := int(juego.partida.ajustes.v.get("fluidez", 0)) if juego.partida and juego.partida.ajustes else 0
	if quiere != _quiso:
		_quiso = quiere
		_no120 = false
		_veces120 = 0
		_otra120 = 0.0
	if obj == 120:
		var lejos := fps < 75.0 or g > 11.0      # ni bajando la imagen llegaría
		_falla120 = _falla120 + (2 if lejos else 1) if fps < 108.0 else maxi(0, _falla120 - 1)
		if quiere == 60 or _falla120 >= (6 if quiere == 120 else 4):
			_veces120 += 1
			_otra120 = _ahora + 90.0 * _veces120
			# (medido el teléfono y sin llegar a 120 ni con la imagen más basta: se intenta una vez y ya; cada intento son unos segundos a tirones)
			_no120 = quiere != 120 or _veces120 >= (1 if _lineas > 0.0 and _lineas120 <= 0.0 else 3)
			objetivo(60)
			_pon_esc(_antes120[0])
			pon(_antes120[1])
		return
	if quiere == 60 or _no120 or _ahora < _otra120:
		return
	# elegido a mano, se prueba enseguida; solo, cuando sobra de verdad y también andando
	var sobra := g > 0.3 and g < 15.0 and c < 7.5 and _limpio > 3.0 if quiere == 120 else _hz > 100.0 and c < 6.0 and (_lineas120 > 0.0 and _limpio > 6.0 or _limpio > 40.0 and _andado > 15.0 and g > 0.3 and g < 5.6)
	if sobra:
		_antes120 = [esc, nivel]
		objetivo(120)

func frena() -> void:
	Engine.max_fps = obj + (obj / 30 if ritmo else 0)
	if tirones:
		tirones.obj = obj

var _quiso := -1
func objetivo(n: int) -> void:
	obj = n
	meta = 13.0 if n == 60 else 6.7
	if juego.calidad == 0 and _lineas120 > 0.0:
		_techo = 0.0              # (cada velocidad lleva su finura)
	_falla120 = 0
	_malos = 0
	_limpio = 0.0
	_andado = 0.0
	GwTirones.nota("a %d" % n)
	frena()
	Engine.physics_ticks_per_second = n      # andar y girar van a la par: si no, la vista iría a 120 y los pasos a 60
	Engine.max_physics_steps_per_frame = 8 if n == 60 else 12

## Al dejar el juego, el motor escribe en el teléfono los sombreados preparados, pero solo si han crecido tres megas desde la última vez: el resto se perdía
## y había que prepararlo otra vez al volver (a tirones). Que lo escriba siempre.
func _notification(q: int) -> void:
	if q == NOTIFICATION_APPLICATION_PAUSED:
		ProjectSettings.set_setting(GwCalienta.TROZO, 0.0001)
		if tirones:
			tirones.marcha.guarda()
	elif q == NOTIFICATION_APPLICATION_RESUMED:
		ProjectSettings.set_setting(GwCalienta.TROZO, 3.0)

func _exit_tree() -> void:
	if tirones and movil():
		tirones.marcha.guarda()
	Engine.physics_ticks_per_second = 60
	if movil():
		Engine.max_fps = 60

func texto() -> String:
	if g <= 0.0:
		return "%d FPS" % int(round(fps))
	var rid := get_viewport().get_viewport_rid()
	var n := [0, 0]
	for t in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		n[0] += RenderingServer.viewport_get_render_info(rid, t, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		n[1] += RenderingServer.viewport_get_render_info(rid, t, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	var ap := GwAparato.texto()
	return "%d FPS de %d · G%d C%d · %d%% · N%d · %d/%dk%s%s" % [Engine.get_frames_per_second(), obj, int(g), int(c), int(get_viewport().scaling_3d_scale * 100.0), nivel, n[0], n[1] / 1000, " · prepara %d" % _prep if _prep > 0 else "", " · " + ap if ap != "" else ""]

# ================================================================================================== medir qué frena
## Donde esté Evan en ese momento: todo, y luego quitando una cosa cada vez. Dos segundos cada una. Se queda en pantalla para hacerle una foto.
func medir() -> void:
	if midiendo:
		return
	midiendo = true
	var vp := get_viewport()
	var rid := vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var vs := DisplayServer.window_get_vsync_mode()
	if not ritmo:            # (donde el ritmo lo lleva Swappy, quitar la sincronía no suelta nada, y obliga a rehacer la ventana)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 240      # (con 0, el teléfono lo deja en 60)
	var cl := CanvasLayer.new()
	cl.layer = 127
	add_child(cl)
	var f := ColorRect.new()
	f.color = Color(0, 0, 0, 0.72)
	f.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	f.offset_right = 760
	cl.add_child(f)
	var l := Label.new()
	l.position = Vector2(36, 16)
	l.add_theme_font_size_override("font_size", 19)
	l.add_theme_font_override("font", GwArte.numeros())
	cl.add_child(l)
	var esca := vp.scaling_3d_scale
	var cab := "GREYWOOD · %s · %s · %s · %d hilos · %s · N%d · %d%% · objetivo %d · pantalla %d (hasta %d) Hz\n" % [OS.get_model_name(), RenderingServer.get_video_adapter_name(), str(DisplayServer.window_get_size()), OS.get_processor_count(), juego.lbl_sala.text, nivel, int(esca * 100), obj, int(DisplayServer.screen_get_refresh_rate()), int(_hz)]
	cab += "%s\n" % " · ".join([GwAparato.texto(), GwMedida.texto()].filter(func(x): return x != "")) if GwAparato.texto() + GwMedida.texto() != "" else ""
	cab += tirones.texto() + "\n" if tirones else ""
	var filas := []
	var gw: Node3D = juego
	var nodos := func(ns: Array) -> Array:
		var vis: Array = ns.filter(func(x): return (x is Node3D or x is CanvasItem or x is CanvasLayer) and is_instance_valid(x) and x.visible)
		return [func(): vis.map(func(x): x.visible = false; return 0), func(): vis.map(func(x): x.visible = true; return 0)]
	var capas: Array = gw.find_children("*", "CanvasLayer", true, false).filter(func(x): return x != cl and x.visible)
	var post: Array = capas.filter(func(x): return x.layer == 40)
	var focos: Array = gw.interior.focos.map(func(x): return x["sp"]) if gw.interior else []
	var casa: Array = gw.get_children().filter(func(x): return x is Node3D and x.name.begins_with("casa"))
	var pru := [["todo", func(): pass, func(): pass]]
	pru.append(["sin sombra de linterna", func(): gw.flash.shadow_enabled = false, func(): gw.flash.shadow_enabled = true])
	pru.append(["sin linterna"] + nodos.call([gw.flash, gw.flash_halo, gw.flash_rebote]))
	pru.append(["sin luna"] + nodos.call([gw.luna]))
	pru.append(["sin focos de lámpara"] + nodos.call(focos))
	pru.append(["sin muebles"] + nodos.call([gw.interior, gw.get("lleno"), gw.get("detalle"), gw.get("rastros"), gw.get("fisica")]))
	pru.append(["sin bosque"] + nodos.call([gw.get("bosque")]))
	pru.append(["sin niebla ni lluvia"] + nodos.call([gw.get("niebla"), gw.get("clima"), gw.get("atmosfera")]))
	pru.append(["sin Damian ni ella"] + nodos.call([gw.damian, gw.madre]))
	pru.append(["sin acabado"] + nodos.call(post))
	pru.append(["sin nada escrito"] + nodos.call(capas.filter(func(x): return x.layer != 40)))
	pru.append(["a media resolución", func(): vp.scaling_3d_scale = esca * 0.5, func(): vp.scaling_3d_scale = esca])
	pru.append(["sin nada 3D", func(): vp.disable_3d = true, func(): vp.disable_3d = false])
	pru.append(["sin suavizar bordes", func(): vp.msaa_3d = Viewport.MSAA_DISABLED, func(): vp.msaa_3d = Viewport.MSAA_2X])
	pru.append(["todo otra vez", func(): pass, func(): pass])
	for p in pru:
		l.text = cab + "\n".join(filas) + "\n%s…" % p[0]
		(p[1] as Callable).call()
		for i in 25:
			await get_tree().process_frame
		var ms: Array = []
		var sg := 0.0
		var sc := 0.0
		var sj := 0.0
		var t0 := Time.get_ticks_usec()
		var ini := t0
		while Time.get_ticks_usec() - ini < 1500000 or ms.size() < 12:
			await get_tree().process_frame
			var t := Time.get_ticks_usec()
			ms.append((t - t0) / 1000.0)
			t0 = t
			sg += RenderingServer.viewport_get_measured_render_time_gpu(rid)
			sc += RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
			sj += tirones._juego
		(p[2] as Callable).call()
		ms.sort()
		var me := 0.0
		for x in ms:
			me += x
		me /= ms.size()
		filas.append("%-24s %5.1f ms  %3d FPS   peor %4.0f   G %4.1f   D %4.1f   L %4.1f · %d" % [p[0], me, int(1000.0 / me), ms[int(ms.size() * 0.97)], sg / ms.size(), sc / ms.size(), sj / ms.size(), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	l.text = cab + "\n".join(filas) + "\n\nHAZ UNA CAPTURA Y MÁNDALA · toca para cerrar"
	print(l.text)
	if not ritmo:
		DisplayServer.window_set_vsync_mode(vs)
	frena()
	if not movil():
		Engine.max_fps = 0
	midiendo = false
	if tirones:
		tirones.calla(60)
	if OS.get_environment("GW_MEDIR") != "":
		return
	var cierra := func(e: InputEvent):
		if e.is_pressed():
			cl.queue_free()
	f.mouse_filter = Control.MOUSE_FILTER_STOP
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.gui_input.connect(cierra)
