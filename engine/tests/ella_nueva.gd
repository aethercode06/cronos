extends "res://tests/damian_mueve.gd"
## Las animaciones nuevas de la madre (28 dic 2026), con el mismo estudio. DM_VIDEO / DM_FOTOS + DM_T como en damian_mueve.
var m: GwMadreModelo
const L := [
	["SE VUELVE A TIRONES", "quieta", 4.4, [0.5, 3.1, 1.25, 42.0], "gira", "seria"],
	["SE MECE, DORMIDA POR DENTRO", "balancea", 5.0, [0.35, 2.9, 1.2, 42.0], "", "seria"],
	["LADEA LA CABEZA... Y SIGUE", "ladea", 6.1, [0.1, 2.3, 1.4, 42.0], "", "sonrisa"],
	["SE MIRA LAS MANOS QUE ARDIERON", "manos", 7.1, [0.45, 2.4, 1.4, 42.0], "", "pena"],
	["SE ARANA: TIENE HAMBRE", "arana", 4.7, [0.35, 2.4, 1.35, 42.0], "", "gruñe"],
	["ALGO SE LE MUEVE DENTRO", "convulsion", 2.9, [0.3, 2.9, 1.25, 42.0], "", "tic"],
	["SE QUEDA CON EL PIE EN EL AIRE", "a_medias", 5.1, [0.6, 3.0, 1.0, 42.0], "", "seria"],
	["LA FRENTE CONTRA TU PUERTA", "frente", 7.9, [-1.75, 2.6, 1.4, 42.0], "puerta", "seria"],
]
func _ready() -> void:
	TOMAS = []
	for q: Array in L:
		TOMAS.append([q[0], "quieto", "machete", q[2], q[3], ""])
	super._ready()
	d.visible = false
	m = GwMadreModelo.new()
	add_child(m)
	for l in d.find_children("*", "SpotLight3D", true, false):
		d.remove_child(l)
		m.add_child(l)
		(l as SpotLight3D).light_energy = 3.0
	d.process_mode = Node.PROCESS_MODE_DISABLED
	_empieza()

func _pasa() -> void:
	super._pasa()
	if m and toma < TOMAS.size():
		_empieza()

func _empieza() -> void:
	var q: Array = L[toma]
	m.rotation.y = 0.0
	m.haz("quieta", 0.0)
	m.haz(q[1], 0.0)
	m.gesto(q[5], 2)
	if q[4] == "puerta":
		var z := 0.51
		var pared := _mat("res://greywood/texturas/pbr/PaintedPlaster006", 0.4, Color(0.4, 0.4, 0.37))
		_pieza("res://zarek/objetos/p_cuarterones.glb", Vector3(-0.55, 0, z))
		_bloque(Vector3(3.2, 4, 0.16), Vector3(-2.17, 2, z), pared)
		_bloque(Vector3(3.2, 4, 0.16), Vector3(2.17, 2, z), pared)
		_bloque(Vector3(1.2, 1.9, 0.16), Vector3(0, 3.06, z), pared)

func _process(dt: float) -> void:
	if ocupado or toma >= TOMAS.size() or m == null:
		return
	d.position = Vector3.ZERO
	if L[toma][4] == "gira":
		m.rotation.y += dt * (1.25 * smoothstep(0.3, 0.7, t) * (1.0 - smoothstep(1.7, 2.1, t)) - 1.25 * smoothstep(2.5, 2.9, t) * (1.0 - smoothstep(3.8, 4.2, t)))
	super._process(dt)
