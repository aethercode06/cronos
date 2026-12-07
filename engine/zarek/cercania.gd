class_name ZarekCercania
extends Node
## Lo que no se ve ni se oye no gasta. En el teléfono había ~70 sistemas de partículas (polvo de cada sala, llamas,
## fuentes, el río) y ~90 bucles de sonido 3D calculándose en cada fotograma aunque estuvieran al otro lado de la
## casa. Cada 0,3 s:
## - partículas: lejos (o en otra planta) se paran (process_mode DISABLED: se quedan como estaban y siguen al volver)
##   y dejan de dibujarse (visibility_range_end, sin tocar `visible`, que es del juego);
## - bucles de sonido 3D más allá de su distancia máxima: se pausan (al desactivar el nodo, Godot pausa la pista)
##   y siguen donde iban al acercarse. Solo los bucles: un sonido suelto pausado sonaría tarde.
## SIN_CERCANIA=1 lo desactiva (para comparar).

const PARTICULAS_HASTA := 16.0
var juego: Node
var _part: Array = []      # CPUParticles3D
var _radio: Dictionary = {}
var _sonidos: Array = []   # AudioStreamPlayer3D
var _t := 0.0
## para el diagnóstico: cuántos están activos ahora
var part_activas := 0
var sonidos_activos := 0
var sonidos_bucle := 0

func empezar(j: Node) -> void:
	juego = j
	for n in j.get_tree().root.find_children("*", "", true, false):
		_alta(n)
	j.get_tree().node_added.connect(_alta)

func _alta(n: Node) -> void:
	if n is CPUParticles3D:
		var p := n as CPUParticles3D
		if p.one_shot:
			return
		var r := 1.0
		match p.emission_shape:
			CPUParticles3D.EMISSION_SHAPE_BOX:
				r += p.emission_box_extents.length()
			CPUParticles3D.EMISSION_SHAPE_SPHERE, CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE:
				r += p.emission_sphere_radius
			CPUParticles3D.EMISSION_SHAPE_RING:
				r += p.emission_ring_radius
		_radio[p] = r
		_part.append(p)
		if p.visibility_range_end <= 0.0:
			p.visibility_range_end = PARTICULAS_HASTA + r
			p.visibility_range_end_margin = 2.0
	elif n is AudioStreamPlayer3D:
		_sonidos.append(n)

static func _es_bucle(s: AudioStreamPlayer3D) -> bool:
	var st := s.stream
	if st == null:
		return false
	if s.autoplay:
		return true
	if st is AudioStreamWAV:
		return (st as AudioStreamWAV).loop_mode != AudioStreamWAV.LOOP_DISABLED
	return st.get("loop") == true

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or juego == null:
		return
	_t = 0.3
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var pc := cam.global_position
	var n_p := 0
	var i := _part.size() - 1
	while i >= 0:
		var p = _part[i]
		if not is_instance_valid(p):
			_radio.erase(p)
			_part.remove_at(i)
			i -= 1
			continue
		var pp := p as CPUParticles3D
		var pos := pp.global_position
		var r: float = _radio.get(pp, 1.0)
		var activo := pos.distance_to(pc) < PARTICULAS_HASTA + r + 2.0 and absf(pos.y - pc.y) < 3.5 + r * 0.3
		_activar(pp, activo)
		if activo:
			n_p += 1
		i -= 1
	part_activas = n_p
	var n_s := 0
	var n_b := 0
	i = _sonidos.size() - 1
	while i >= 0:
		var s = _sonidos[i]
		if not is_instance_valid(s):
			_sonidos.remove_at(i)
			i -= 1
			continue
		var sp := s as AudioStreamPlayer3D
		i -= 1
		if not sp.has_meta("cercania_modo") and (not sp.playing or not _es_bucle(sp) or sp.max_distance <= 0.0):
			continue
		n_b += 1
		var d := sp.global_position.distance_to(pc)
		if d > sp.max_distance + 3.0:
			_activar(sp, false)
		elif d < sp.max_distance + 1.0:
			_activar(sp, true)
		if not sp.has_meta("cercania_modo"):
			n_s += 1
	sonidos_activos = n_s
	sonidos_bucle = n_b

## Desactiva (guardando su modo) o devuelve el modo que tenía.
func _activar(n: Node, si: bool) -> void:
	if si:
		if n.has_meta("cercania_modo"):
			n.process_mode = int(n.get_meta("cercania_modo"))
			n.remove_meta("cercania_modo")
	elif not n.has_meta("cercania_modo"):
		n.set_meta("cercania_modo", n.process_mode)
		n.process_mode = Node.PROCESS_MODE_DISABLED
