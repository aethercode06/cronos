extends Node
class_name GwTirones
## Apunta cada tirón (un fotograma que dura casi el doble que los de alrededor) y qué pasaba en ese momento: cuánto se fue en el juego, cuánto en
## lo demás y qué se acababa de hacer (`nota`). Se ve al medir la velocidad (Ajustes → Imagen), para que una captura diga la causa.
static var notas := []           # lo que se ha hecho en este fotograma
static func nota(q: String) -> void:
	if notas.size() < 8:
		notas.append(q)

class Fin extends Node:
	var de: GwTirones
	func _process(_d: float) -> void:
		de._juego = (Time.get_ticks_usec() - de._ini) / 1000.0

var l := []                      # [segundo, ms, ms del juego, andando, notas, ms de la física]
var n := 0                       # fotogramas
var andando := false
var _ini := 0
var _juego := 0.0
var _antes := 0
var _media := 16.0
var _seg := 0.0
var _com := []
var _calla := 90                 # los primeros fotogramas, sin contar
var _fi := 0                     # cuándo empezó la física de este fotograma
var marcha := GwMarcha.new()
var cuenta := false              # jugando de verdad: lo dice calidad.gd en cada fotograma
var obj := 60                    # a cuántos se quiere ir

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000
	var f := Fin.new()
	f.de = self
	f.process_priority = 1000
	f.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(f)
	get_tree().physics_frame.connect(func(): _fi = Time.get_ticks_usec() if _fi == 0 else _fi)

func calla(k := 30) -> void:
	_calla = k

func _process(_d: float) -> void:
	var t := Time.get_ticks_usec()
	var ms := (t - _antes) / 1000.0
	var fis := (t - _fi) / 1000.0 if _fi > 0 else 0.0      # (con lo que el motor espera a los otros hilos)
	_fi = 0
	_antes = t
	_ini = t
	_seg += ms / 1000.0
	n += 1
	_calla = maxi(0, _calla - 1)
	if cuenta and _calla == 0:
		marcha.cuadros += 1
		if absf(ms - 1000.0 / obj) > 300.0 / obj:      # (a 60, más de 5 ms antes o después de lo suyo: en una pantalla de 120, un refresco de más o de menos)
			marcha.raros += 1
	var com := []
	for i in 3:
		com.append(int(Performance.get_monitor([Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION][i])))
	if not _com.is_empty():      # la gráfica prepara algo que no había dibujado nunca
		if com[0] > _com[0]:
			nota("sombreado nuevo")
		if com[1] > _com[1]:
			nota("material nuevo")
	_com = com
	if _calla > 0:
		pass
	elif ms > maxf(_media * 1.75, 13.0) and ms < 2000.0:
		l.append([_seg, ms, _juego, andando, notas.duplicate(), fis])
		if cuenta:
			marcha.tiron(ms, "sombreados" if "sombreado nuevo" in notas or "material nuevo" in notas else "ajuste" if notas.any(func(q: String): return q == "resolución" or q.begins_with("a ")) else _parte(ms, _juego, fis))
		if OS.get_environment("VER_TIRONES") != "":
			print("TIRON %.1f s · %.1f ms (media %.1f) · juego %.1f · física %.1f · %s · %s" % [_seg, ms, _media, _juego, fis, "andando" if andando else "quieto", notas])
		if l.size() > 400:
			l = l.slice(200)
	_media = lerpf(_media, minf(ms, 60.0), 0.05)
	notas.clear()
	cuenta = false

## Quién se ha llevado la mayor parte de un fotograma largo.
static func _parte(ms: float, juego: float, fis: float) -> String:
	return "juego" if juego > ms * 0.5 else "física" if fis > ms * 0.5 else "dibujo"

## Los del último minuto y medio, para la pantalla de medir.
func texto() -> String:
	var u: Array = l.filter(func(x): return _seg - float(x[0]) < 90.0)
	if u.is_empty():
		return "Tirones en los últimos 90 s: ninguno"
	var an := 0
	var que := {}
	for x in u:
		an += int(x[3])
		var k := " + ".join(x[4]) if not (x[4] as Array).is_empty() else _parte(float(x[1]), float(x[2]), float(x[5]))
		var q: Array = que.get(k, [0, 0.0])
		que[k] = [int(q[0]) + 1, maxf(float(q[1]), float(x[1]))]
	var ks := que.keys()
	ks.sort_custom(func(a, b): return que[a][0] > que[b][0])
	var s := "Tirones en los últimos 90 s: %d (%d andando)" % [u.size(), an]
	for k in ks.slice(0, 5):
		s += "\n   %d × %s · hasta %d ms" % [que[k][0], k, int(que[k][1])]
	return s
