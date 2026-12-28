class_name GwManoElla
extends Node3D
## Una mano suelta de la madre (del codo a los dedos), para lo que sale de una rejilla, de debajo de una puerta o del agua. Los dedos van hacia
## +Y, la palma hacia +Z y el origen está en los nudillos. `cierra` 0 = abierta, 1 = garra; `uno` = cada dedo por su cuenta (cinco, sumado).

var cierra := 0.15
var muneca := 0.0
var uno := [0.0, 0.0, 0.0, 0.0, 0.0]
var tiembla := 0.0
var _sk: Skeleton3D
var _g := {}
var _t := 0.0
const DEDOS := ["Index", "Middle", "Ring", "Pinky", "Thumb"]
const DOBLA := [0.95, 1.25, 0.8]

func _init(oscura := 0.5) -> void:
	var n: Node3D = (load("res://greywood/misiones/mano_ella.glb") as PackedScene).instantiate()
	add_child(n)
	_sk = n.find_children("*", "Skeleton3D", true, false)[0]
	for i in _sk.get_bone_count():
		_g[_sk.get_bone_name(i)] = i
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://greywood/madre/cuerpo.webp")
	m.albedo_color = Color(0.62, 0.585, 0.56) * oscura
	m.normal_enabled = true
	m.normal_texture = load("res://greywood/madre/cuerpo_n.webp")
	m.normal_scale = 0.8
	m.roughness = 0.8
	m.metallic_specular = 0.25
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = m
		mi.ignore_occlusion_culling = true
		mi.lod_bias = 8.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _b(n: String) -> int:
	for p in ["mixamorig_Left", "mixamorig:Left"]:
		if _g.has(p + n):
			return _g[p + n]
	return -1

func _process(delta: float) -> void:
	_t += delta
	var h := _b("Hand")
	if h < 0:
		return
	var hr := _sk.get_bone_global_rest(h)
	var rm := Basis(Vector3.RIGHT, muneca)
	var hn := Transform3D(rm * hr.basis, hr.origin)
	_sk.set_bone_global_pose(h, hn)
	for d in 5:
		var pr := hr
		var pn := hn
		var acc := muneca
		var pulgar := d == 4
		for j in 3:
			var i := _b("Hand%s%d" % [DEDOS[d], j + 1])
			if i < 0:
				break
			var r := _sk.get_bone_global_rest(i)
			var o := pn * (pr.affine_inverse() * r.origin)
			var c := clampf(cierra + float(uno[d]) + sin(_t * (17.0 + d * 3.0) + d) * 0.03 * tiembla, -0.25, 1.2)
			acc += c * float(DOBLA[j]) * (0.45 if pulgar else 1.0)
			var t := Transform3D(Basis(Vector3.RIGHT, acc) * r.basis, o)
			_sk.set_bone_global_pose(i, t)
			pr = r
			pn = t
