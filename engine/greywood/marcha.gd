class_name GwMarcha
extends RefCounted
## Cómo ha ido de verdad la última partida: a cuántos fotogramas, cuántos tirones y qué los causó. Sale en pequeño en la portada, encima de lo medido en la
## carga: con una captura se sabe lo que pasa en ese teléfono sin pedir nada más. Solo cuenta jugando (ni cargando, ni en los menús, ni midiendo); se
## guarda cada minuto y al dejar el juego.
const DONDE := "user://gw_marcha.json"
var seg := 0                     # segundos jugados
var fps := {}                    # a cuántos fotogramas ha ido → cuántos segundos
var porque := {}                 # tirones, por lo que los causa
var peor := 0.0                  # el más largo, en ms
var g := 0.0                     # lo que han tardado la gráfica y el procesador, de media
var c := 0.0
var modo := [60, 0, 0]           # a cuántos se quería ir, líneas y nivel (los últimos)
var _sin := 0                    # segundos sin guardar

func tiron(ms: float, q: String) -> void:
	porque[q] = int(porque.get(q, 0)) + 1
	peor = maxf(peor, ms)

func segundo(f: float, gr: float, pr: float, m: Array) -> void:
	seg += 1
	var k := int(round(f))
	fps[k] = int(fps.get(k, 0)) + 1
	g += (gr - g) / seg
	c += (pr - c) / seg
	modo = m
	_sin += 1
	if _sin >= 60:
		guarda()

## Los fotogramas por segundo que no se alcanzan en `parte` de los segundos (0,5 = la mitad: lo normal; 0,05 = a ratos).
func _por_debajo(parte: float) -> int:
	var ks := fps.keys()
	ks.sort()
	var n := 0
	for k: int in ks:
		n += int(fps[k])
		if n >= seg * parte:
			return k
	return 0

func guarda() -> void:
	_sin = 0
	if seg < 20:
		return
	var f := FileAccess.open(DONDE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"v": Engine.get_meta("gw_contenido", 0), "seg": seg, "fps": _por_debajo(0.5), "bajo": _por_debajo(0.05), "porque": porque, "peor": int(peor), "g": snappedf(g, 0.1), "c": snappedf(c, 0.1),
			"modo": modo, "aparato": GwAparato.texto()}))
		f.close()

## «última partida: 12 min a 58 FPS (a ratos 47) de 60 · 14 tirones (9 dibujo, 4 juego, 1 física), el peor de 84 ms · G8 C5 · 900 líneas N1 · 680/719 MHz»
static func texto() -> String:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DONDE)) if FileAccess.file_exists(DONDE) else null
	if not d is Dictionary or not d.has("modo") or int(d.get("v", 0)) != int(Engine.get_meta("gw_contenido", 0)):
		return ""
	var q: Dictionary = d["porque"]
	var ks := q.keys()
	ks.sort_custom(func(a, b): return int(q[a]) > int(q[b]))
	var n := 0
	var l := PackedStringArray()
	for k: String in ks:
		n += int(q[k])
		l.append("%d %s" % [int(q[k]), k])
	var m: Array = d["modo"]
	return "última partida: %s a %d FPS (a ratos %d) de %d · %s · G%.0f C%.0f · %d líneas N%d%s" % ["%d min" % int(round(float(d["seg"]) / 60.0)) if float(d["seg"]) >= 90.0 else "%d s" % int(d["seg"]), int(d["fps"]), int(d["bajo"]), int(m[0]),
		"%d tirones (%s), el peor de %d ms" % [n, ", ".join(l), int(d["peor"])] if n > 0 else "ningún tirón", float(d["g"]), float(d["c"]), int(m[1]), int(m[2]), " · " + String(d["aparato"]) if String(d.get("aparato", "")) != "" else ""]
