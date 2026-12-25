class_name GwPelo
extends RefCounted
## El pelo nuevo de los dos (tools/pelo): se pone encima de los huesos de siempre, así que la física no cambia. PELO_VIEJO=1 deja el de antes.
const RUTA := "res://greywood/pelo/"
const COLOR := {
	"madre": {"oscuro": Color(0.14, 0.135, 0.15), "cana": Color(0.55, 0.55, 0.57), "mugre": 0.0, "brillo": 1.0},
	"damian": {"oscuro": Color(0.17, 0.15, 0.135), "cana": Color(0.47, 0.455, 0.435), "mugre": 0.3, "brillo": 0.7},
}

static func pon(m: MeshInstance3D, quien: String, oscura := false) -> bool:
	if OS.get_environment("PELO_VIEJO") != "" or not ResourceLoader.exists(RUTA + quien + ".res"):
		return false
	m.mesh = load(RUTA + quien + ".res")
	var s := ShaderMaterial.new()
	s.shader = load(RUTA + "pelo.gdshader")
	s.set_shader_parameter("hebras", load(RUTA + "hebras.webp"))
	var c: Dictionary = COLOR[quien]
	for k: String in c:
		s.set_shader_parameter(k, c[k])
	if oscura:
		s.set_shader_parameter("tinte", Vector3(0.3, 0.3, 0.3))
	m.set_surface_override_material(0, s)
	return true
