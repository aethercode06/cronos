class_name GwEvanBrazos
extends Node3D
## Los brazos de Evan vistos desde sus ojos (tools/evan_manos). Es hijo de la cámara. Cada postura dice qué objeto lleva cada mano: los objetos son
## los modelos de verdad de la casa, colocados en el hueso objeto_Left/Right.

const RUTA := "res://greywood/evan/"
var esqueleto: Skeleton3D
var anim: AnimationPlayer
var datos: Dictionary
var postura := ""
var luces: Array[DirectionalLight3D] = []
var _hueco := {}
var _cosa := {}
var _base := Transform3D.IDENTITY      # dónde va el cuerpo para que los ojos queden en la cámara
var _giro := Vector2.ZERO              # lo que los brazos se quedan atrás al girar la vista
var _vgiro := Vector2.ZERO
var _antes := Vector2.ZERO             # rumbo y cabeceo del fotograma anterior
var _cansado := 0.0
var _linterna0 := Quaternion.IDENTITY  # hacia dónde apunta la linterna en reposo (en la cámara)

func _ready() -> void:
	datos = JSON.parse_string(FileAccess.get_file_as_string(RUTA + "piezas.json"))
	var g: Node3D = (load(RUTA + "brazos.glb") as PackedScene).instantiate()
	add_child(g)
	rotation = Vector3(0, PI, 0)
	position = -(basis * Vector3(datos.ojos[0], datos.ojos[1], datos.ojos[2]))
	_base = transform
	esqueleto = g.find_children("*", "Skeleton3D", true, false)[0]
	anim = g.find_children("*", "AnimationPlayer", true, false)[0]
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		m.set_surface_override_material(0, _material("mano" if m.name.begins_with("brazo") else "manga"))
	for l in ["Left", "Right"]:
		var b := BoneAttachment3D.new()
		esqueleto.add_child(b)
		b.bone_name = "objeto_" + l
		_hueco[l] = b
	for n: String in datos.animaciones:
		if anim.has_animation(n) and datos.animaciones[n].get("lazo", 0):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_capa(g)
	# su luz: la que rebota de donde da la linterna (de delante y de arriba) y un resto frío del otro lado
	for q in [[Vector3(-48, 28, 0), Color(1.0, 0.89, 0.76), 0.55], [Vector3(-20, -115, 0), Color(0.62, 0.72, 0.9), 0.12]]:
		var l := DirectionalLight3D.new()
		l.light_cull_mask = 1 << 19
		l.light_color = q[1]
		l.light_energy = q[2]
		l.light_specular = 0.5
		get_parent().add_child(l)
		l.rotation_degrees = q[0]
		luces.append(l)

## Los brazos y lo que llevan van en su capa: los alumbran sus propias luces (la linterna, a medio metro, los quemaría).
func _capa(n: Node) -> void:
	for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		g.layers = 1 << 19
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.extra_cull_margin = 16384.0

func _material(f: String) -> Material:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(RUTA + f + ".webp")
	m.normal_enabled = true
	m.normal_texture = load(RUTA + f + "_n.webp")
	m.normal_scale = 1.3
	m.albedo_color = Color(0.84, 0.78, 0.74) if f == "mano" else Color(0.8, 0.8, 0.8)
	m.roughness = 1.0
	m.roughness_texture = load(RUTA + f + "_r.webp")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.metallic_specular = 0.35 if f == "mano" else 0.2
	if f == "manga":
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func pone(n: String, mezcla := 0.25) -> void:
	var lleva: Dictionary = datos.posturas.get(n, {})
	var tenia: Dictionary = datos.posturas.get(postura, {})
	postura = n
	if anim.has_animation(n):
		anim.play(n, mezcla)
	for l in _hueco:
		var k: String = lleva.get(l, "")
		if _cosa.has(l) and k == String(tenia.get(l, "")):
			continue
		if _cosa.has(l):
			_cosa[l].queue_free()
			_cosa.erase(l)
		if k == "" or not datos.piezas.has(k):
			continue
		var q: Dictionary = datos.piezas[k]
		var o: Node3D = (load("res://" + q.modelo) as PackedScene).instantiate()
		var c := Node3D.new()
		c.add_child(o)
		var b: Array = q.base
		c.transform = Transform3D(Basis(Vector3(b[0][0], b[0][1], b[0][2]), Vector3(b[1][0], b[1][1], b[1][2]), Vector3(b[2][0], b[2][1], b[2][2])), Vector3(q.sitio[0], q.sitio[1], q.sitio[2]))
		_hueco[l].add_child(c)
		_cosa[l] = c
		_capa(c)

## Cada fotograma: respirar, andar o correr al mismo compás que la cabeza y los pasos de Evan, y los brazos con su peso al girar la vista.
func tick(delta: float, pl: AetherPlayerFP) -> void:
	var v := Vector2(pl.velocity.x, pl.velocity.z).length()
	var quiere := "corre" if pl.running and v > 3.0 else ("anda" if v > 0.5 else "quieto")
	# un ciclo de «anda» y «corre» son dos zancadas en dos segundos; una zancada es una vuelta de _bob (la cabeza baja con cada pie)
	var fase := fposmod(pl._bob / TAU, 2.0)
	if quiere != postura:
		var era := postura
		pone(quiere, 0.0 if era == "" else (0.45 if quiere == "quieto" else 0.32))
		if quiere != "quieto":
			anim.seek(fase, false)
	_cansado = move_toward(_cansado, 1.0 if quiere == "corre" else 0.0, delta * (0.25 if quiere == "corre" else 0.10))
	if quiere == "quieto":
		anim.speed_scale = lerpf(1.0, 2.6, _cansado)
	else:
		var falta := wrapf(fase - anim.current_animation_position, -1.0, 1.0)
		anim.speed_scale = clampf((1.9 if pl.running else 1.35) + falta * 5.0, 0.2, 4.0)
	# el peso de los brazos: un muelle que se queda atrás al girar, se pasa un poco y vuelve
	var ahora := Vector2(pl._yaw, pl._pitch)
	if _antes == Vector2.ZERO:
		_antes = ahora
	var vel := Vector2(wrapf(ahora.x - _antes.x, -PI, PI), ahora.y - _antes.y) / maxf(delta, 0.001)
	_antes = ahora
	var meta := Vector2(clampf(-vel.x * 0.030, -0.075, 0.075), clampf(-vel.y * 0.026, -0.05, 0.05))
	var h := delta / 3.0
	for i in 3:
		_vgiro += ((meta - _giro) * 130.0 - _vgiro * 15.0) * h
		_giro += _vgiro * h
	var q := Basis.from_euler(Vector3(_giro.y, _giro.x, -_giro.x * 0.55))
	transform = Transform3D(q, Vector3(_giro.x * 0.10, -absf(_giro.x) * 0.10, 0)) * _base

## El cristal de la linterna, en el mundo, y cuánto se ha torcido respecto a la mirada (para que la luz siga a la mano).
func luz_linterna() -> Transform3D:
	var h: BoneAttachment3D = _hueco["Left"]
	var cam: Node3D = get_parent()
	var eje := (cam.global_basis.inverse() * h.global_basis.z).normalized()
	var reposo := Vector3(0.17, 0.12, -1.0).normalized()
	var tuerce := Quaternion.IDENTITY.slerp(Quaternion(reposo, eje), 0.55)
	return Transform3D(cam.global_basis * Basis(tuerce), h.global_position + h.global_basis.z.normalized() * 0.16)
