extends Node
class_name GwLuz
## La luz calculada de la casa (tools/greywood/luz: fotones que rebotan en la casa de verdad). De cada lámpara, vela y ventana hay una capa con lo
## que ilumina; aquí se suman las que están dadas (una sola pasada de la gráfica: suma.gdshader) y el resultado lo leen paredes, muebles, puertas
## y personajes (gi.gdshaderinc). Lo que pasa por una puerta vale lo que esté abierta. Las lámparas ya no son luces del motor (sin sombra
## atravesaban las paredes); solo queda un foco con sombras de verdad para la que cuelga más cerca. GW_LUZ_VIEJA=1 vuelve a lo de antes.
const R := "res://greywood/luz/"
var LUNA := 3.0
var CIELO := 0.5
var AMB := 0.085
var LAMPARA := 1.35
var juego: Node3D
var hay := false
var fuerza := {}            # clave → índice en `fuerzas`
var capas: Array = []
var _img: Image
var _tex: ImageTexture
var _sv: SubViewport
var _antes := PackedFloat32Array()
var _mats := {}
var rayo := 0.0
var nivel := 1.0

static func activa() -> bool:
	return OS.get_environment("GW_LUZ_VIEJA") == "" and FileAccess.file_exists(R + "luz.json") and not "interior" in OS.get_environment("GW_SIN").split(",")

static var _lista := false
## Antes de cargar ningún sombreado que la use.
static func prepara() -> void:
	if _lista:
		return
	_lista = true
	RenderingServer.global_shader_parameter_add("gi_atlas", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	RenderingServer.global_shader_parameter_add("gi_cuerpo0", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, -99, 0, 0))
	RenderingServer.global_shader_parameter_add("gi_cuerpo1", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, -99, 0, 0))
	RenderingServer.global_shader_parameter_add("gi_k", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)

func construir(j: Node3D) -> void:
	juego = j
	if OS.get_environment("GW_LUZ_K") != "":      # afinar: luna,cielo,penumbra,lámparas
		var q := OS.get_environment("GW_LUZ_K").split(",")
		LUNA = float(q[0])
		CIELO = float(q[1])
		AMB = float(q[2])
		LAMPARA = float(q[3])
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(R + "luz.json"))
	var crudo := (load(R + "capas.res").get_meta("b") as PackedByteArray).decompress(int(d["n"]), FileAccess.COMPRESSION_DEFLATE)
	if crudo.size() != int(d["n"]):
		return
	var an := int(d["ancho"])
	var al := int(d["alto"])
	var mitad := an * al * 4
	var colores := ImageTexture.create_from_image(Image.create_from_data(an, al, false, Image.FORMAT_RGBE9995, crudo.slice(0, mitad)))
	var rumbos := ImageTexture.create_from_image(Image.create_from_data(an, al, false, Image.FORMAT_RGBA8, crudo.slice(mitad)))
	if OS.get_environment("GW_LUZ_VER") != "":
		for par in [["colores", colores, crudo.slice(0, mitad)], ["rumbos", rumbos, crudo.slice(mitad)]]:
			var im: Image = RenderingServer.texture_2d_get((par[1] as Texture2D).get_rid())
			print("GREYWOOD luz: ", par[0], " igual ", im.get_data() == par[2], " formato ", im.get_format(), " ", im.get_size(), " max ", RenderingServer.get_video_adapter_name())
	capas = d["capas"]
	_crudo = crudo.slice(0, mitad)
	_ancho = an
	_suelos = d["plantas"]
	fuerza["amb"] = 0
	for c in capas:
		var k := _clave(c)
		if not fuerza.has(k):
			fuerza[k] = fuerza.size()
		_plantas[fuerza[k]] = _plantas.get(fuerza[k], []) + [int(c["p"])]
	_img = Image.create(fuerza.size(), 1, false, Image.FORMAT_RGBAF)
	_tex = ImageTexture.create_from_image(_img)
	_antes.resize(fuerza.size() * 3)
	_real.resize(fuerza.size() * 3)
	# todos los recortes en una malla: una sola llamada de dibujo
	var tam := Vector2(float(d["tam"][0]), float(d["tam"][1]))
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var orden: Array = range(capas.size())
	orden.sort_custom(func(a, b): return int(fuerza[_clave(capas[a])]) < int(fuerza[_clave(capas[b])]))      # «amb» la primera (pone el alfa)
	for n in orden:
		var c: Dictionary = capas[n]
		var p: Dictionary = d["plantas"][int(c["p"])]
		var w := float(c["w"])
		var h := float(c["h"])
		var i := int(fuerza[_clave(c)])
		for parte in 2:
			for y in int(p["ny"]):
				var o := Vector2(y * float(p["nx"]) + float(c["x"]), float(d["filas"][int(c["p"])]) + float(c["z"]) + parte * tam.y * 0.5)
				var u := Vector2(float(c["u"]) + y * w, float(c["v"]))
				for q in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
					v.append(o + Vector2(q[0] * w, q[1] * h))
					# el número del mando y la parte van dentro de la UV (en el teléfono el color de los vértices de una malla 2D no llega bien)
					uv.append(Vector2(u.x + q[0] * w + 4096.0 * i, u.y + q[1] * h + 8192.0 * parte))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	var malla := ArrayMesh.new()
	malla.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_sv = SubViewport.new()
	_sv.size = Vector2i(tam)
	_sv.disable_3d = true
	_sv.use_hdr_2d = true
	_sv.transparent_bg = true
	_sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	_sv.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	add_child(_sv)
	var mi := MeshInstance2D.new()
	mi.mesh = malla
	var m := ShaderMaterial.new()
	m.shader = load(R + "suma.gdshader")
	m.set_shader_parameter("colores", colores)
	m.set_shader_parameter("rumbos", rumbos)
	m.set_shader_parameter("fuerzas", _tex)
	mi.material = m
	_sv.add_child(mi)
	RenderingServer.global_shader_parameter_set("gi_atlas", _sv.get_texture())
	hay = true
	print("GREYWOOD luz: %d recortes · %d mandos · rejilla de %d×%d" % [capas.size(), fuerza.size(), int(tam.x), int(tam.y)])

var cada := 0.05
var _t := 0.0
var _plantas := {}             # mando → plantas a las que llega
func _se_ve(i: int) -> bool:
	var v: Dictionary = juego.interior._vistas
	if v.is_empty():
		return true
	for p: int in _plantas[i]:
		if v.has(GwInterior.PLANTAS[p]):
			return true
	return false

var _crudo := PackedByteArray()
var _ancho := 0
var _suelos: Array = []
var _en_p := Vector3(0, -99, 0)
var _en_v := 0.0
var _en_t := 0
var _real := PackedFloat32Array()      # la fuerza de cada mando sin descontar lo que ya da el foco con sombras
## La luz que de verdad llega a un punto (`p` = los ojos de alguien de pie): con paredes, puertas y rebotes. La usan los ojos (la exposición),
## las manos y esconderse en la sombra.
func en(p: Vector3) -> float:
	var ahora := Time.get_ticks_msec()
	if p.distance_squared_to(_en_p) < 0.02 and ahora - _en_t < 120:
		return _en_v
	_en_p = p
	_en_t = ahora
	var q := p - Vector3(0, 0.6, 0)
	var k := 0 if q.y < -3.6 else (1 if q.y < 0.7 else (2 if q.y < 4.38 else (3 if q.y < 7.88 else 4)))
	var s: Dictionary = _suelos[k]
	var gx := int(floor((q.x - float(s["o"][0])) / float(s["paso"])))
	var gz := int(floor((q.z - float(s["o"][2])) / float(s["paso"])))
	var t := _suma_en(k, gx, gz, q.y)
	if t < 0.0:      # dentro de un mueble: lo que haya al lado
		for d in [[3, 0], [-3, 0], [0, 3], [0, -3]]:
			t = maxf(t, _suma_en(k, gx + d[0], gz + d[1], q.y))
	t = maxf(t, 0.0)
	_en_v = 2.4 * t / (t + 0.1)      # como lo nota un ojo: 0 a oscuras, 0,85 el borde de la sombra, ~2 debajo de una lámpara
	return _en_v

func _suma_en(k: int, gx: int, gz: int, alto: float) -> float:
	var s: Dictionary = _suelos[k]
	var gy := clampi(int((alto - float(s["o"][1])) / float(s["alto"])), 0, int(s["ny"]) - 1)
	var t := 0.0
	var aire := false
	for c: Dictionary in capas:
		if int(c["p"]) != k:
			continue
		var x := gx - int(c["x"])
		var z := gz - int(c["z"])
		if x < 0 or z < 0 or x >= int(c["w"]) or z >= int(c["h"]):
			continue
		var i := int(fuerza[_clave(c)]) * 3
		var am := i == 0
		if _real[i] <= 0.0 and not am:
			continue
		var b := _crudo.decode_u32(((int(c["v"]) + z) * _ancho + int(c["u"]) + gy * int(c["w"]) + x) * 4)
		var e := pow(2.0, float(b >> 27) - 24.0)
		if am:      # la penumbra de fondo no cuenta como luz, pero dice si ahí hay aire
			aire = b & 0x7FFFFFF != 0
			continue
		t += (_real[i] * 0.3 * float(b & 511) + _real[i + 1] * 0.59 * float((b >> 9) & 511) + _real[i + 2] * 0.11 * float((b >> 18) & 511)) * e
	return t if aire else -1.0

static func _clave(c: Dictionary) -> String:
	return "%s:%d" % [c["k"], int(c["d"])] if int(c["d"]) >= 0 else String(c["k"])

## Cuánto deja pasar una puerta: 0 cerrada, 1 de par en par.
func _abierta(i: int) -> float:
	var l: Array = juego.puertas.puertas
	if i >= l.size():
		return 1.0
	var a := 0.0
	for h in l[i]["nodos"]:
		a = maxf(a, absf(float(h.get("ang", 0.0))))
	return clampf(sin(minf(a, PI * 0.5)) * 1.05, 0.0, 1.0)

func tick() -> void:
	if not hay:
		return
	_cuerpos()
	_t -= get_process_delta_time()      # las velas tiemblan: con veinte veces por segundo sobra (con rayo, siempre)
	if _t > 0.0 and rayo <= 0.0 and OS.get_environment("GW_FOTOS") == "":
		return
	_t = cada
	var it = juego.interior
	var pu := {}
	var cambia := false
	for k: String in fuerza:
		var i: int = fuerza[k]
		var base := k.get_slice(":", 0)
		var f := Vector3.ZERO
		var sin_foco := 1.0
		if base == "amb":
			f = Vector3(0.62, 0.8, 1.0) * AMB
		elif base == "cielo":
			f = Vector3.ONE * CIELO * (1.0 + 30.0 * rayo)
		elif base == "luna":
			f = Vector3.ONE * LUNA * (1.0 + 2.5 * rayo)
		else:
			var directa := base.ends_with("d")
			var n := int(base.trim_prefix("luz").trim_suffix("d"))
			var e: Dictionary = it.luces[n] if n < it.luces.size() else {}
			var g := float(e.get("gi", 0.0))
			var de_foco := int(e.get("foco_i", e.get("foco_de", -1)))
			if directa and de_foco >= 0:
				sin_foco = 1.0 - float(it.focos[de_foco]["k"])
			f = Vector3.ONE * g * LAMPARA
		if ":" in k and f.x > 0.0:
			var q := int(k.get_slice(":", 1))
			if not pu.has(q):
				pu[q] = _abierta(q)
			f *= float(pu[q])
		_real[i * 3] = f.x
		_real[i * 3 + 1] = f.y
		_real[i * 3 + 2] = f.z
		f *= sin_foco
		if f.x > 0.0 and not _se_ve(i):
			f = Vector3.ZERO
		var viejo := Vector3(_antes[i * 3], _antes[i * 3 + 1], _antes[i * 3 + 2])
		if absf(f.x - viejo.x) > 0.035 * maxf(0.02, viejo.x) or (f.x == 0.0) != (viejo.x == 0.0):
			cambia = true
			_antes[i * 3] = f.x
			_antes[i * 3 + 1] = f.y
			_antes[i * 3 + 2] = f.z
			_img.set_pixel(i, 0, Color(f.x, f.y, f.z, 1.0 if f.x > 0.0 else 0.0))
	if cambia:
		_tex.update(_img)
		_sv.render_target_update_mode = SubViewport.UPDATE_ONCE

func _cuerpos() -> void:
	var n := 0
	for q: Node3D in [juego.damian, juego.madre]:
		var d := q.global_position.distance_squared_to(juego.player.global_position) if q != null else 1e9
		var si: bool = q != null and q.visible and (d < 64.0 or d < 200.0 and (juego.salas == null or juego.salas.se_ve(q)))      # (con ninguno cerca ni a la vista, su sombra no se calcula en ningún punto)
		RenderingServer.global_shader_parameter_set("gi_cuerpo%d" % n, Vector4(q.global_position.x, q.global_position.y, q.global_position.z, 0.3) if si else Vector4(0, -99, 0, 0))
		n += 1

# ================================================================================================== los materiales
var _sh := {}
## La versión con luz calculada de un material importado (null si no se toca).
func con_luz(m: Material) -> Material:
	var b := m as BaseMaterial3D
	if b == null or b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or b.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		return null
	if _mats.has(b):
		return _mats[b]
	var tr := ""
	match b.transparency:
		BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH:
			tr = "corta"
		BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
			tr = "mezcla"
	# lo que ese material no tiene (relieve, rugosidad, metal, brillo propio) no se lee
	var orm := b is ORMMaterial3D and (b as ORMMaterial3D).orm_texture != null
	var usa := ""
	if b.normal_enabled and b.normal_texture: usa += "#define RELIEVE\n"
	if orm or not b is ORMMaterial3D and b.roughness_texture: usa += "#define RUG\n"
	if (orm or not b is ORMMaterial3D and b.metallic_texture) and b.metallic > 0.0: usa += "#define MET\n"
	if b.emission_enabled and b.emission_texture: usa += "#define EMI\n"
	var clave := "%s|%d|%s|%s|%s" % [tr, b.cull_mode, b.uv1_triplanar, b.no_depth_test, usa]
	if not _sh.has(clave):
		var s := Shader.new()
		var c: String = (load(R + "material.gdshader") as Shader).code
		var modos: Array = [["cull_back", "cull_front", "cull_disabled"][b.cull_mode]]
		if tr == "mezcla":
			modos.append("blend_mix")
			modos.append("depth_draw_opaque")
			c = c.replace("//ALFA", "ALPHA = al;")
			c = c.replace("//ANTES", "if (al < 0.012) discard;")      # (de una mancha, cuatro quintas partes son aire: sin esto se iluminaba entero)
		elif tr == "corta":
			c = c.replace("//ALFA", "ALPHA = al; ALPHA_SCISSOR_THRESHOLD = corte;")
			c = c.replace("//ANTES", "if (al < corte) discard;")
		if b.no_depth_test:
			modos.append("depth_test_disabled")
		c = c.replace("render_mode cull_back;", "render_mode %s;" % ", ".join(modos))
		if b.uv1_triplanar:
			usa += "#define TRIPLANAR\n"
		c = c.replace("//TRIPLANAR", usa)
		s.code = c
		_sh[clave] = s
	var r := ShaderMaterial.new()
	r.resource_name = b.resource_name
	r.shader = _sh[clave]
	r.render_priority = b.render_priority
	r.set_shader_parameter("color", b.albedo_color)
	if b.albedo_texture:
		r.set_shader_parameter("t_color", b.albedo_texture)
	r.set_shader_parameter("normal_k", b.normal_scale if b.normal_enabled and b.normal_texture else 0.0)
	if b.normal_enabled and b.normal_texture:
		r.set_shader_parameter("t_normal", b.normal_texture)
	if b is ORMMaterial3D:
		if (b as ORMMaterial3D).orm_texture:
			r.set_shader_parameter("t_rug", (b as ORMMaterial3D).orm_texture)
			r.set_shader_parameter("t_met", (b as ORMMaterial3D).orm_texture)
	else:
		if b.roughness_texture:
			r.set_shader_parameter("t_rug", b.roughness_texture)
			r.set_shader_parameter("c_rug", _canal(b.roughness_texture_channel))
		if b.metallic_texture:
			r.set_shader_parameter("t_met", b.metallic_texture)
			r.set_shader_parameter("c_met", _canal(b.metallic_texture_channel))
	r.set_shader_parameter("rugoso", b.roughness)
	r.set_shader_parameter("metal", 0.0 if b.resource_name in ["RootNode", "blinn1SG", "1001"] else b.metallic)      # (las hojas de las puertas venían como si fueran de metal: negras)
	r.set_shader_parameter("especular", b.metallic_specular)
	if b.uv1_triplanar and not b.uv1_world_triplanar:
		r.set_shader_parameter("tri_local", true)
	r.set_shader_parameter("uv_esc", b.uv1_scale)
	r.set_shader_parameter("uv_mov", b.uv1_offset)
	r.set_shader_parameter("usa_vertice", b.vertex_color_use_as_albedo)
	r.set_shader_parameter("corte", b.alpha_scissor_threshold)
	if b.emission_enabled:
		r.set_shader_parameter("emision", b.emission * b.emission_energy_multiplier)
		if b.emission_texture:
			r.set_shader_parameter("t_emision", b.emission_texture)
	_mats[b] = r
	return r

func _canal(c: int) -> Vector4:
	return [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 0, 0, 1), Vector4(0.33, 0.33, 0.34, 0)][c]

## Todo lo que hay debajo de un nodo (se salta lo que cambia de color por código: `fijos`).
func pasa(n: Node) -> int:
	var t := 0
	if n is GeometryInstance3D and not n.has_meta("sin_luz"):
		var g := n as GeometryInstance3D
		if g.layers & (GwInterior.CAPA_CRISTAL | (1 << 19)) == 0:
			if g.material_override:
				var r := con_luz(g.material_override)
				if r:
					g.material_override = r
					t += 1
			elif g is MeshInstance3D and (g as MeshInstance3D).mesh:
				var mi := g as MeshInstance3D
				for i in mi.mesh.get_surface_count():
					var r := con_luz(mi.get_active_material(i))
					if r:
						mi.set_surface_override_material(i, r)
						t += 1
			elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
				var ma: Mesh = (g as MultiMeshInstance3D).multimesh.mesh
				if ma.get_surface_count() == 1:
					var r := con_luz(ma.surface_get_material(0))
					if r:
						g.material_override = r
						t += 1
	for c in n.get_children():
		t += pasa(c)
	return t
