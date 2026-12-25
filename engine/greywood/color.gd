class_name GwColor
extends Node
## Cada parte de la noche tiene su color, y cada sitio lo inclina un poco (el usuario: «más artístico»): así cada parte se recuerda distinta.
## 1 EL ARMARIO, sepia de foto vieja · 2 TOMÁS, amarillo enfermo de cocina · 3 NORA, azul frío del bosque · 4 ABEL, sombra violeta y luz de
## cuarto oscuro · 5 INÉS, ceniza: casi sin color · 6 LAS CUATRO, negro y brasa. Lo rojo no se apaga nunca (post.gdshader, rojo_vivo).
## Los tintes no cambian lo que se ve: van corregidos para que la luz sea la misma.
const F := GwRelato.F
# [desde qué paso, sombras, medios, luces, saturación]
const PARTES := [
	[F.NO, Color(1.06, 0.98, 0.86), Color(1.05, 1.0, 0.88), Color(1.06, 1.0, 0.86), 0.74],
	[F.LLAVE, Color(0.98, 1.05, 0.78), Color(1.06, 1.04, 0.80), Color(1.08, 1.03, 0.80), 0.80],
	[F.ROTA, Color(0.72, 0.98, 1.26), Color(0.84, 1.0, 1.14), Color(0.96, 1.0, 1.04), 0.72],
	[F.FLASH, Color(1.10, 0.86, 1.20), Color(1.06, 0.95, 1.02), Color(1.10, 0.97, 0.88), 0.78],
	[F.INES, Color(0.90, 1.02, 1.06), Color(0.96, 1.01, 1.0), Color(1.0, 1.0, 0.97), 0.42],
	[F.DESPENSA, Color(1.18, 0.90, 0.84), Color(1.10, 0.97, 0.86), Color(1.12, 1.0, 0.82), 0.66],
]
# lo que inclina cada sitio: [palabra, sombras, medios, cuánto, saturación ×]
const SITIOS := [
	["Fuera", Color(0.74, 1.0, 1.24), Color(0.88, 1.0, 1.1), 0.6, 0.95],
	["Cabaña", Color(1.12, 0.98, 0.8), Color(1.1, 1.0, 0.84), 0.5, 1.0],
	["ocina", Color(1.0, 1.06, 0.74), Color(1.07, 1.05, 0.78), 0.55, 1.0],
	["Despensa", Color(1.06, 0.98, 0.84), Color(1.08, 1.0, 0.84), 0.45, 1.05],
	["Baño", Color(0.84, 1.08, 1.04), Color(0.93, 1.05, 1.0), 0.5, 0.9],
	["Taller", Color(1.2, 0.88, 0.84), Color(1.1, 0.96, 0.88), 0.55, 1.05],
	["torre", Color(1.2, 0.84, 1.1), Color(1.12, 0.93, 0.96), 0.45, 1.0],
	["cámaras", Color(0.92, 1.0, 1.08), Color(1.02, 1.0, 0.92), 0.5, 0.85],
	["sótano", Color(0.88, 1.04, 0.98), Color(0.98, 1.03, 0.94), 0.45, 0.82],
	["Galería del agua", Color(0.7, 1.08, 1.12), Color(0.85, 1.05, 1.02), 0.6, 0.85],
]
const FRIO := Vector3(0.94, 1.0, 1.06)
var juego: Node3D
var partida: GwPartida
var _v := [Vector3.ONE, Vector3.ONE, Vector3.ONE, 0.8]
var _t := 0.0
var _obj: Array = []
var _puesto := false

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p

static func _igual(c: Vector3) -> Vector3:
	return c / maxf(0.2, c.dot(Vector3(0.299, 0.587, 0.114)))

static func _v3(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

func _busca() -> Array:
	var q: Array = PARTES[0]
	var fase: int = partida.relato.fase if partida.relato and partida.relato.activa else 0
	for x: Array in PARTES:
		if fase >= int(x[0]):
			q = x
	var s := _v3(q[1])
	var m := _v3(q[2])
	var l := _v3(q[3])
	var sat := float(q[4])
	var d := String(juego._donde(juego.player.global_position))
	for x: Array in SITIOS:
		if String(x[0]) in d:
			s = s.lerp(_v3(x[1]), float(x[3]))
			m = m.lerp(_v3(x[2]), float(x[3]))
			sat *= float(x[4])
			break
	if partida.relato and partida.relato.fase >= F.HOGUERA:
		sat = lerpf(sat, 0.95, 0.5)
	return [_igual(s), _igual(m), _igual(l), sat]

func _process(delta: float) -> void:
	if juego == null or juego.post_mat == null or juego.player == null:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		_obj = _busca()
	if _obj.is_empty():
		return
	var k := 1.0 if not _puesto or partida.menu != null else 1.0 - exp(-delta * 0.55)
	_puesto = true
	for i in 3:
		_v[i] = (_v[i] as Vector3).lerp(_obj[i], k)
	_v[3] = lerpf(_v[3], _obj[3], k)
	var pm: ShaderMaterial = juego.post_mat
	var dr: float = partida.panico.drena if partida.panico else 0.0
	pm.set_shader_parameter("drena", dr)
	pm.set_shader_parameter("tinte_sombras", (_v[0] as Vector3).lerp(FRIO, dr))
	pm.set_shader_parameter("tinte_medios", (_v[1] as Vector3).lerp(Vector3.ONE, dr))
	pm.set_shader_parameter("tinte_luces", (_v[2] as Vector3).lerp(Vector3.ONE, dr))
	pm.set_shader_parameter("saturacion", _v[3])
