extends Node3D
class_name GwOjos
## La madre ve por los ojos de los retratos. Si Evan se queda delante de uno (cerca, de cara y sin tapar), el retrato lo
## nota: primero un crujido y los ojos brillan, y si sigue ahí, arriba suena la campanilla y Damian viene a ese sitio.
## Se arreglan dándoles la vuelta (cruje: hay que hacerlo rápido o cuando él esté lejos) o tapándolos con una tela.

const LEJOS := 4.6
const TARDA := 4.2
const MODELOS := ["fancy_picture_frame_01", "fancy_picture_frame_02", "retrato"]
var juego: Node3D
var partida: GwPartida
var relato: GwRelato
var lista: Array = []          # {id, p, n, nodo, ciego, k, t}
var _t_campana := 0.0
var _brillo: OmniLight3D
var _t := 0.0

func construir(j: Node3D, p: GwPartida, r: GwRelato) -> void:
	juego = j
	partida = p
	relato = r

func estado() -> Dictionary:
	return {"ciegos": lista.filter(func(o): return o["ciego"]).map(func(o): return o["id"])}

func aplicar(s: Dictionary) -> void:
	for o in lista:
		if o["id"] in s.get("ciegos", []):
			_ciega(o, false)

func _ciega(_o: Dictionary, _suena := true) -> void:
	pass

func puntos() -> Array:
	return []

func usar(_o: Dictionary) -> void:
	pass

func tick(_delta: float) -> void:
	pass
