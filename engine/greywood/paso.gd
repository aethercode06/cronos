extends Node
class_name GwPaso
## Pasar de un sitio a otro sin fundidos: saltar una ventana, bajar por una cuerda o una escala, meterse por un hueco. La
## vista recorre el camino de verdad. Un camino es una lista de tramos (los mismos que ZarekTrepar):
##   p: los pies al final · yaw, pitch · ojo: altura de los ojos · t: segundos · suave · son/cada/vol · fin: sonido
## Damian puede atraparte en la punta, no a medias: mientras dura, `yendo` y nadie toca a Evan.

var juego: Node3D
var partida: GwPartida
var yendo := false
var _tr: Array = []
var _i := 0
var _t := 0.0
var _a := {}
var _s := 0.0
var _luego := Callable()

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p

func recorre(tramos: Array, luego := Callable()) -> void:
	if yendo or tramos.is_empty():
		return
	yendo = true
	_tr = tramos
	_i = 0
	_luego = luego
	var pl: AetherPlayerFP = juego.player
	pl.altura_fija = true
	pl.pies_quietos = true
	pl.frozen = true
	pl.velocity = Vector3.ZERO
	pl._shape.disabled = true
	GwGesto.suelta_mando(juego)
	_empieza()

func _empieza() -> void:
	var pl: AetherPlayerFP = juego.player
	_t = 0.0
	_s = 0.0
	_a = {"p": pl.global_position, "yaw": pl.rotation.y, "pitch": pl.head.rotation.x, "ojo": pl.head.position.y}

func _process(delta: float) -> void:
	if not yendo:
		return
	var pl: AetherPlayerFP = juego.player
	var tr: Dictionary = _tr[_i]
	var dura := maxf(0.05, float(tr["t"]))
	_t += delta
	var u := clampf(_t / dura, 0.0, 1.0)
	var w := smoothstep(0.0, 1.0, u) if tr.get("suave", false) else u
	pl.global_position = (_a["p"] as Vector3).lerp(tr["p"], w)
	pl.set_look(lerp_angle(float(_a["yaw"]), float(tr.get("yaw", _a["yaw"])), smoothstep(0.0, 1.0, u)), lerpf(float(_a["pitch"]), float(tr.get("pitch", _a["pitch"])), smoothstep(0.0, 1.0, u)))
	pl.head.position.y = lerpf(float(_a["ojo"]), float(tr.get("ojo", 1.62)), w)
	if tr.has("son"):
		_s += delta
		if _s >= float(tr.get("cada", 0.5)):
			_s = 0.0
			ZarekSonido.en(juego, String(tr["son"]), pl.global_position + Vector3(0, 0.4, 0), float(tr.get("vol", -8.0)), 16.0, randf_range(0.92, 1.08))
			partida.vibrar(16, 0.3)
	if u >= 1.0:
		if String(tr.get("fin", "")) != "":
			ZarekSonido.en(juego, String(tr["fin"]), pl.global_position, float(tr.get("vol", -6.0)), 18.0)
		_i += 1
		if _i >= _tr.size():
			_acaba()
		else:
			_empieza()

func _acaba() -> void:
	yendo = false
	var pl: AetherPlayerFP = juego.player
	pl.altura_fija = false
	pl.pies_quietos = false
	pl.frozen = false
	pl.crouching = false
	pl._shape.disabled = false
	pl.global_position += Vector3(0, 0.05, 0)
	if _luego.is_valid():
		_luego.call()

## Saltar por un hueco bajo (alféizar): de `a` a `b`, los pies a cada lado; `alto` = del suelo de `a` al alféizar.
static func ventana(a: Vector3, b: Vector3, alto: float) -> Array:
	var d := b - a
	d.y = 0
	var yaw := atan2(-d.x, -d.z)
	var m := a.lerp(b, 0.5)
	return [
		{"p": a + d.normalized() * 0.15, "yaw": yaw, "pitch": -0.35, "ojo": 1.5, "t": 0.6, "suave": true, "fin": "gw_madera_ventana", "vol": -10.0},
		{"p": Vector3(m.x, a.y + alto, m.z) - d.normalized() * 0.25, "yaw": yaw + 0.12, "pitch": -0.45, "ojo": 0.85, "t": 1.1, "suave": true, "fin": "cortina", "vol": -10.0},
		{"p": Vector3(m.x, a.y + alto, m.z) + d.normalized() * 0.3, "yaw": yaw - 0.08, "pitch": -0.7, "ojo": 0.8, "t": 0.9, "suave": true},
		{"p": b, "yaw": yaw, "pitch": -0.5, "ojo": 1.0, "t": 0.55, "suave": false, "fin": "paso_hierba", "vol": 0.0},
		{"p": b, "yaw": yaw, "pitch": 0.0, "ojo": 1.62, "t": 0.6, "suave": true}]
