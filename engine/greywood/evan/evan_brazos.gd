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

func _ready() -> void:
	datos = JSON.parse_string(FileAccess.get_file_as_string(RUTA + "piezas.json"))
	var g: Node3D = (load(RUTA + "brazos.glb") as PackedScene).instantiate()
	add_child(g)
	rotation = Vector3(0, PI, 0)
	position = -(basis * Vector3(datos.ojos[0], datos.ojos[1], datos.ojos[2]))
	esqueleto = g.find_children("*", "Skeleton3D", true, false)[0]
	anim = g.find_children("*", "AnimationPlayer", true, false)[0]
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		m.set_surface_override_material(0, _material("mano" if m.name.begins_with("brazo") else "manga"))
	for l in ["Left", "Right"]:
		var b := BoneAttachment3D.new()
		esqueleto.add_child(b)
		b.bone_name = "objeto_" + l
		_hueco[l] = b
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
	postura = n
	if anim.has_animation(n):
		anim.play(n, mezcla)
	for l in _hueco:
		var k: String = datos.posturas.get(n, {}).get(l, "")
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
