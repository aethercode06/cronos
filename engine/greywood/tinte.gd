extends Node
class_name GwTinte
## El acabado de imagen en el teléfono. post.gdshader lee la pantalla ya dibujada y la vuelve a escribir entera: con la pantalla del teléfono (hasta
## 4,4 millones de puntos, en media precisión) eso costaba tanto como dibujar la casa. Aquí el mismo color se calcula en la gráfica para una tabla
## pequeña (luz/tinte.glsl) y el motor lo aplica al sacar lo 3D, sin pasadas de más; los bordes oscuros y el grano van en una lámina encima. Los
## mandos son los de siempre: los parámetros de juego.post_mat (color.gd, miedo.gd, ajustes.gd).
const N := 33
var mat: ShaderMaterial          # post_mat: no se dibuja, solo guarda los números
var borde: ShaderMaterial
var tex: Texture3DRD
var _rd: RenderingDevice
var _sh := RID()
var _pi := RID()
var _im := RID()
var _us := RID()
var _va := PackedFloat32Array()
var _t := 0.0

## Lo monta y dice si ha podido (sin Vulkan, o si algo falla, se queda el de antes).
func monta(m: ShaderMaterial, env: Environment) -> bool:
	mat = m
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return false
	var f: RDShaderFile = load("res://greywood/luz/tinte.glsl")
	if f == null or f.get_spirv() == null or f.get_spirv().compile_error_compute != "":
		return false
	_sh = _rd.shader_create_from_spirv(f.get_spirv())
	if not _sh.is_valid():
		return false
	_pi = _rd.compute_pipeline_create(_sh)
	var fo := RDTextureFormat.new()
	fo.width = N
	fo.height = N
	fo.depth = N
	fo.texture_type = RenderingDevice.TEXTURE_TYPE_3D
	fo.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	fo.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	_im = _rd.texture_create(fo, RDTextureView.new())
	if not _pi.is_valid() or not _im.is_valid():
		return false
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u.binding = 0
	u.add_id(_im)
	_us = _rd.uniform_set_create([u], _sh, 0)
	tex = Texture3DRD.new()
	tex.texture_rd_rid = _im
	pinta()
	env.adjustment_enabled = true
	env.adjustment_color_correction = tex
	env.adjustment_contrast = float(N - 1) / N      # del borde de la tabla al centro de su primera casilla: si no, lo más oscuro se quedaba en negro
	return true

func _p(n: String, d: Variant) -> Variant:
	var v: Variant = mat.get_shader_parameter(n)
	return d if v == null else v

func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.05
		pinta()

func pinta() -> void:
	var s: Vector3 = _p("tinte_sombras", Vector3(0.9, 0.98, 1.08))
	var m: Vector3 = _p("tinte_medios", Vector3(1.0, 1.0, 0.97))
	var l: Vector3 = _p("tinte_luces", Vector3(1.02, 1.0, 0.95))
	var mi := float(_p("miedo", 0.0))
	var dr := float(_p("drena", 0.0))
	var v := PackedFloat32Array([s.x, s.y, s.z, float(_p("saturacion", 0.8)), m.x, m.y, m.z, mi, l.x, l.y, l.z, dr, float(_p("rojo_vivo", 0.8)), float(_p("penumbra", 0.16)), float(_p("brillo", 1.0)), float(_p("contraste", 1.0))])
	if _va.size() == v.size():
		var dif := 0.0
		for i in v.size():
			dif = maxf(dif, absf(v[i] - _va[i]))
		if dif < 0.003:
			return
	_va = v
	if borde:
		borde.set_shader_parameter("miedo", mi)
		borde.set_shader_parameter("drena", dr)
	var b := v.to_byte_array()
	RenderingServer.call_on_render_thread(func():
		var li := _rd.compute_list_begin()
		_rd.compute_list_bind_compute_pipeline(li, _pi)
		_rd.compute_list_bind_uniform_set(li, _us, 0)
		_rd.compute_list_set_push_constant(li, b, b.size())
		_rd.compute_list_dispatch(li, 9, 9, 9)
		_rd.compute_list_end())

func _exit_tree() -> void:
	if tex:
		tex.texture_rd_rid = RID()
	for r in [_us, _pi, _im, _sh]:
		if r.is_valid():
			_rd.free_rid(r)
