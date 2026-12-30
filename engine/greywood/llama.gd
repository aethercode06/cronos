class_name GwLlama
## Las llamas de las velas: cambia las lágrimas macizas del kit (llama.glb, llamas_8.glb) por láminas dibujadas en el
## sombreado (llama.gdshader). Las mallas del kit no se tocan: Zarek las sigue usando.

static var _mat: ShaderMaterial
static var _hechas := {}

static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://greywood/llama.gdshader")
		_mat.resource_name = "llama"
	return _mat

static func es(m: Mesh) -> bool:
	if m == null or m.get_surface_count() != 1:
		return false
	var a := m.surface_get_material(0)
	return a != null and a.resource_name == "llama" and not a is ShaderMaterial

## Una lámina por cada llama de la malla (llamas_8 trae ocho en corona).
static func malla(m: Mesh) -> Mesh:
	if _hechas.has(m):
		return _hechas[m]
	var grupos: Array = []            # [suma x, suma z, cuántos, más bajo]
	for v: Vector3 in m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var g = null
		for q in grupos:
			if Vector2(q[0] / q[2] - v.x, q[1] / q[2] - v.z).length() < 0.02:
				g = q
				break
		if g == null:
			grupos.append([v.x, v.z, 1, v.y])
		else:
			g[0] += v.x
			g[1] += v.z
			g[2] += 1
			g[3] = minf(g[3], v.y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in grupos:
		var c := Vector3(q[0] / q[2], q[3] - 0.003, q[1] / q[2])
		for e: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(Vector2(e.x, 1.0 - e.y))
			st.set_color(Color(e.y, 0, 0))
			st.add_vertex(c + Vector3(0, e.y * 0.07, 0))
	st.set_material(mat())
	var r := st.commit()
	r.custom_aabb = m.get_aabb().grow(0.03)
	_hechas[m] = r
	return r

## Cambia las llamas que haya debajo de un nodo.
static func pon(n: Node) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		if es(mi.mesh):
			mi.mesh = malla(mi.mesh)
			mi.material_override = null
			mi.set_surface_override_material(0, null)      # (relato._pon le ponía el del kit: la cerilla del final volaba como un cuadradito naranja)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
