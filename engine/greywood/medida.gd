class_name GwMedida
## La primera vez tras cada actualización, con la pantalla de carga delante: en tres sitios de la casa se mira cuánto tarda de verdad la gráfica de ESTE
## teléfono, a dos resoluciones. Con eso se elige con qué finura empieza la partida (antes empezaba siempre igual y la iba bajando jugando, a tirones).
## Lo medido se escribe en pequeño en la portada: con una captura se sabe qué pasa en ese teléfono sin pedir nada más.
const DONDE := "user://gw_medida.json"
const SITIOS := [["vestíbulo", Vector3(0.0, 0.85, 3.2), Vector3(0.0, 1.6, -4.0)], ["cocina", Vector3(8.0, 0.85, -7.0), Vector3(4.5, 1.6, -4.0)], ["fuera", Vector3(0.0, 0.1, 22.0), Vector3(0.0, 4.0, 0.0)]]
const ALTA := 900.0              # líneas de la primera pasada: carga la gráfica y la pone a su reloj de verdad
const BAJA := 520.0
const META := 8.6                # ms: lo que puede tardar en frío, dentro de la casa, para que caliente siga cabiendo en 16
const META_FUERA := 11.0         # fuera se está menos rato, y si hace falta baja solo
const META120 := 5.0             # y para ir a 120 (8,3)

## La pantalla no deja pasar de 120: con un dibujo por fotograma la gráfica descansa la mitad del tiempo, baja de reloj y tarda casi lo mismo en dibujar
## menos (y entonces parece que a 120 no llegaría nunca). Con algún dibujo más, sin enseñarlo, trabaja a tope y dice lo que da de verdad.
static func _aprieta(gw: Node3D) -> void:
	var g := RenderingServer.viewport_get_measured_render_time_gpu(gw.get_viewport().get_viewport_rid())
	var n := clampi(int(9.5 / maxf(g, 1.0)), 0, 3) if g > 0.3 else 0
	if OS.has_environment("GW_APRIETA"):      # (para probarlo donde no hay gráfica)
		n = int(OS.get_environment("GW_APRIETA"))
	for i in n:
		RenderingServer.force_draw(false)

static func _espera(gw: Node3D, seg: float, min_f: int) -> void:
	var t := Time.get_ticks_msec()
	var n := 0
	while n < min_f or Time.get_ticks_msec() - t < seg * 1000.0:
		await gw.get_tree().process_frame
		_aprieta(gw)
		n += 1
		if Time.get_ticks_msec() - t > 4000:
			return

## [gráfica, procesador] en ms, la mediana de medio segundo.
static func _mira(gw: Node3D) -> Array:
	var rid := gw.get_viewport().get_viewport_rid()
	var g := []
	var c := []
	var t := Time.get_ticks_msec()
	while g.size() < 10 or Time.get_ticks_msec() - t < 500:
		await gw.get_tree().process_frame
		_aprieta(gw)
		g.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
		c.append(RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu())
		if Time.get_ticks_msec() - t > 4000:
			break
	g.sort()
	c.sort()
	return [g[g.size() / 2], c[c.size() / 2]]

static func haz(gw: Node3D) -> void:
	var pl: AetherPlayerFP = gw.player
	var vp := gw.get_viewport()
	var cal: GwCalidad = gw.cal
	var tam := Vector2(vp.size)
	if pl == null or cal == null or tam.y < 10.0:
		return
	cal.midiendo = true
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var vs := DisplayServer.window_get_vsync_mode()
	if not cal.ritmo:        # (donde el ritmo lo lleva Swappy, quitar la sincronía no suelta nada, y obliga a rehacer la ventana)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 240
	cal.pon(1)
	var antes := vp.scaling_3d_scale
	var sale := []
	for k in SITIOS.size():
		var s: Array = SITIOS[k]
		pl.global_position = s[1]
		var v: Vector3 = s[2] - (s[1] as Vector3) - Vector3(0, 1.6, 0)
		pl.set_look(atan2(-v.x, -v.z), atan2(v.y, Vector2(v.x, v.z).length()))
		gw._t_sala = 0.0
		gw._t_bienvenida = 0.0
		await gw._paso("Midiendo tu teléfono · %d de %d" % [k + 1, SITIOS.size()], 0.99, 1)
		vp.scaling_3d_scale = clampf(ALTA / tam.y, 0.3, 1.0)
		await _espera(gw, 0.9 if k == 0 else 0.6, 12)
		var a: Array = await _mira(gw)
		vp.scaling_3d_scale = clampf(BAJA / tam.y, 0.2, 1.0)
		await _espera(gw, 0.12, 6)
		var b: Array = await _mira(gw)
		sale.append([s[0], snappedf(a[0], 0.1), snappedf(b[0], 0.1), snappedf(maxf(a[1], b[1]), 0.1)])
	vp.scaling_3d_scale = antes
	if not cal.ritmo:
		DisplayServer.window_set_vsync_mode(vs)
	cal.frena()
	cal.midiendo = false
	var h := elige(sale, tam.x / tam.y)
	var f := FileAccess.open(DONDE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"v": Engine.get_meta("gw_contenido", 0), "sitios": sale, "lineas": h[0], "lineas120": h[1], "nivel": h[2], "aparato": GwAparato.texto(),
			"prepara": [GwCalienta.pedidos, int(GwCalienta.segundos), GwCalienta.megas(), GwCalienta.carga]}))
		f.close()
	if h[0] > 0.0:
		cal.medido(h[0], h[1], h[2])
	print("GREYWOOD medida: ", texto())

## Con lo medido, cuántas líneas caben a 60 y a 120 (0 = no se sabe, o no llega) y el nivel de detalle: [líneas, líneas a 120, nivel]
static func elige(sale: Array, ancho: float) -> Array:
	var li := 2000.0
	var l120 := 2000.0
	var peor := 0.0
	var pa := ALTA * ALTA * ancho / 1e6
	var pb := BAJA * BAJA * ancho / 1e6
	for x in sale:
		if float(x[1]) < 0.3 or float(x[2]) < 0.3:
			return [0.0, 0.0, 1]              # este teléfono no dice lo que tarda
		var fuera := String(x[0]) == "fuera"
		var b := maxf((float(x[1]) - float(x[2])) / (pa - pb), 0.05)      # ms por millón de puntos
		var a := maxf(float(x[2]) - b * pb, 0.0)                          # lo que no depende de la finura
		li = minf(li, sqrt(maxf((META_FUERA if fuera else META) - a, 0.0) / b * 1e6 / ancho))
		if not fuera:
			l120 = minf(l120, sqrt(maxf(META120 - a, 0.0) / b * 1e6 / ancho))
		peor = maxf(peor, float(x[2]))
	return [clampf(li, 500.0, 940.0), minf(l120, 800.0) if l120 >= 560.0 else 0.0, 1 if li >= 500.0 else (2 if peor < 14.0 else 3)]

## Para la portada: «vestíbulo 14/8+4 · cocina 17/9+4 · fuera 21/12+5 ms · 760 líneas N1 · 680/719 MHz · 41 s + 3092 en 52 s (38 MB)»: lo que tarda la
## gráfica en cada sitio a 900 y a 520 líneas y el procesador; lo elegido; el teléfono; lo que tardó la carga, y los sombreados que ha preparado, en
## cuánto y lo que ocupan guardados.
static func texto() -> String:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DONDE)) if FileAccess.file_exists(DONDE) else null
	if not d is Dictionary or not d.has("sitios"):
		return ""
	var l := PackedStringArray()
	for x in d["sitios"]:
		l.append("%s %.0f/%.0f+%.0f" % [x[0], x[1], x[2], x[3]])
	var pr: Array = d.get("prepara", [0, 0, 0])
	return "%s ms · %d%s líneas N%d%s%s" % [" · ".join(l), int(d["lineas"]), "/%d" % int(d["lineas120"]) if float(d.get("lineas120", 0.0)) > 0.0 else "", int(d["nivel"]), " · " + String(d["aparato"]) if String(d.get("aparato", "")) != "" else "",
		" · %d s + %d en %d s (%d MB)" % [int(pr[3]) if pr.size() > 3 else 0, int(pr[0]), int(pr[1]), int(pr[2])] if int(pr[0]) > 0 else ""]
