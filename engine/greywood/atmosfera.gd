class_name GwAtmosfera
extends Node3D
## La luz de fuera que entra por las ventanas: en el suelo, un charco frío con la forma de la ventana (con su cruz de
## madera) y, en el aire, un haz muy tenue con polvo. Con los rayos, las ventanas se encienden de golpe dentro de la casa.
## Sin esto, con la luz de dentro baja, las ventanas eran agujeros negros y las salas a oscuras no tenían de dónde
## sacar luz. GW_SIN=atmosfera lo quita.

const ELEVACION := 0.62        # ángulo de la luz que entra (rad): el charco cae a un par de metros de la ventana
const COLOR := Color(0.42, 0.52, 0.68)
const FUERZA_CHARCO := 0.22
const FUERZA_HAZ := 0.018

var juego: Node3D
var rayo := 0.0
var _mats: Array = []
var _forma: ImageTexture
var _ventanas: Array = []      # [lv, centro, hacia dentro, sala]
var _focos: Array = []         # los rayos entran por las ventanas de verdad: un foco fuera de la más cercana
var _vidrio: StandardMaterial3D
const FUERZA_RAYO := 11.0

func crear(j: Node3D, plantas: Dictionary) -> void:
	juego = j
	var ruta := "res://greywood/ventanas.json"
	if not FileAccess.file_exists(ruta):
		return
	var lista = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	if lista is Dictionary:
		lista = lista.get("ventanas", [])
	var niveles: Dictionary = juego.datos["niveles"]
	var ruido: Texture2D = load("res://greywood/texturas/ruido.png")
	var m_charco := ShaderMaterial.new()
	m_charco.shader = _shader_charco()
	m_charco.set_shader_parameter("forma", _textura_forma())
	m_charco.set_shader_parameter("color", COLOR)
	m_charco.set_shader_parameter("fuerza", FUERZA_CHARCO)
	var m_haz := ShaderMaterial.new()
	m_haz.shader = _shader_haz()
	m_haz.set_shader_parameter("ruido", ruido)
	m_haz.set_shader_parameter("color", COLOR)
	m_haz.set_shader_parameter("fuerza", FUERZA_HAZ)
	_mats = [m_charco, m_haz]
	var n_hechas := 0
	var juntas := {}
	for v in lista:
		var lv := String(v["lv"])
		if not niveles.has(lv) or not plantas.has(lv):
			continue
		var c: Array = v["c"]
		var nn: Array = v["n"]
		var centro := Vector3(float(c[0]), float(c[1]), float(c[2]))
		var dentro := Vector3(float(nn[0]), 0.0, float(nn[1])).normalized()
		_ventanas.append([lv, centro, dentro, String(v.get("sala", ""))])
		var w := float(v["w"])
		var h := float(v["h"])
		var suelo := float(niveles[lv]["y"])
		var bajo := centro.y - h * 0.5
		var alto := centro.y + h * 0.5
		# dónde cae en el suelo la luz que entra por lo bajo y por lo alto de la ventana
		var t := tan(ELEVACION)
		var d0 := (bajo - suelo) / t
		var d1 := (alto - suelo) / t
		var lado := Vector3(dentro.z, 0.0, -dentro.x)
		var pie := Vector3(centro.x, suelo, centro.z)
		# el charco no pasa de la pared de enfrente (el mapa no hace falta: se corta a 5 m)
		d1 = minf(d1, 5.0)
		if d1 <= d0 + 0.2:
			continue
		_junta(juntas, lv + "|0", _charco(pie, dentro, lado, w, d0, d1, suelo, m_charco))
		if OS.get_environment("GW_SIN_HAZ") != "1":
			_junta(juntas, lv + "|1", _haz(centro, dentro, lado, w, h, bajo, alto, pie, d0, d1, suelo, m_haz))
		n_hechas += 1
	# una malla por planta (eran dos por ventana: cien llamadas de dibujo en cada fotograma)
	for k in juntas:
		var mi := MeshInstance3D.new()
		mi.name = "LuzVentanas" + String(k).get_slice("|", 1)
		mi.mesh = (juntas[k] as SurfaceTool).commit()
		mi.material_override = _mats[int(String(k).get_slice("|", 1))]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(plantas[String(k).get_slice("|", 0)] as Node3D).add_child(mi)
	_vidrio = juego.material("vidrio") as StandardMaterial3D
	for k in (1 if ZarekJuego.movil() else 2):
		var sp := SpotLight3D.new()
		sp.light_color = Color(0.7, 0.82, 1.0)
		sp.light_energy = 0.0
		sp.spot_angle = 34.0
		sp.spot_range = 17.0
		sp.spot_attenuation = 0.4
		sp.spot_angle_attenuation = 0.4
		sp.shadow_enabled = true
		sp.shadow_caster_mask = GwInterior.MASCARA_SOMBRA if ZarekJuego.movil() else (0xFFFFFFFF & ~GwInterior.CAPA_CRISTAL)
		sp.shadow_bias = 0.05
		sp.shadow_normal_bias = 1.2
		sp.visible = false
		add_child(sp)
		_focos.append(sp)
	print("GREYWOOD atmósfera: luz de fuera por %d ventanas" % n_hechas)

func _junta(d: Dictionary, k: String, m: MeshInstance3D) -> void:
	if not d.has(k):
		d[k] = SurfaceTool.new()
	(d[k] as SurfaceTool).append_from(m.mesh, 0, Transform3D.IDENTITY)
	m.free()

func actualizar(r: float) -> void:
	if absf(r - rayo) < 0.01:
		return
	if rayo < 0.01:
		_colocar_focos()
	rayo = r
	for sp in _focos:
		(sp as SpotLight3D).visible = rayo > 0.01 and (sp as SpotLight3D).has_meta("puesto")
		(sp as SpotLight3D).light_energy = FUERZA_RAYO * rayo
	if _vidrio:
		_vidrio.emission_energy_multiplier = lerpf(0.32, 9.0, rayo)
	for m in _mats:
		(m as ShaderMaterial).set_shader_parameter("rayo", rayo)

## Al empezar un rayo: los focos, fuera de las ventanas más cercanas a Evan (las de su sala primero), apuntando hacia
## dentro: la cruz de la ventana y los muebles se dibujan de golpe en la pared de enfrente.
func _colocar_focos() -> void:
	for sp in _focos:
		(sp as SpotLight3D).remove_meta("puesto")
	if juego.player == null or not juego._dentro:
		return
	var p: Vector3 = juego.player.global_position
	var sala: String = juego.lbl_sala.text.get_slice(" · ", 0)
	var c: Array = []
	for v in _ventanas:
		var q: Vector3 = v[1]
		if absf(q.y - 1.7 - p.y) > 1.6:
			continue
		var d := q.distance_to(p) - (6.0 if v[3] == sala else 0.0)
		if d < 9.0:
			c.append([d, v])
	c.sort_custom(func(a, b): return a[0] < b[0])
	for k in mini(_focos.size(), c.size()):
		var v: Array = c[k][1]
		var q: Vector3 = v[1]
		var den: Vector3 = v[2]
		var sp: SpotLight3D = _focos[k]
		var lado := Vector3(den.z, 0, -den.x) * (0.9 if (p - q).dot(Vector3(den.z, 0, -den.x)) < 0.0 else -0.9)
		sp.global_position = q - den * 3.2 + lado + Vector3(0, 1.3, 0)
		sp.look_at(q + den * 1.5 - Vector3(0, 0.35, 0), Vector3.UP)
		sp.set_meta("puesto", true)

func _charco(pie: Vector3, dentro: Vector3, lado: Vector3, w: float, d0: float, d1: float, suelo: float, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y := suelo + 0.035
	var a := pie + dentro * d0 - lado * w * 0.5
	var b := pie + dentro * d0 + lado * w * 0.5
	var c := pie + dentro * d1 + lado * w * 0.5
	var d := pie + dentro * d1 - lado * w * 0.5
	var pts := [Vector3(a.x, y, a.z), Vector3(b.x, y, b.z), Vector3(c.x, y, c.z), Vector3(d.x, y, d.z)]
	var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.UP)
		st.set_uv(uvs[i])
		st.add_vertex(pts[i])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 26.0
	return mi

## El haz: un prisma desde la ventana hasta el charco del suelo (solo sus caras de lado; el shader las difumina).
func _haz(centro: Vector3, dentro: Vector3, lado: Vector3, w: float, h: float, bajo: float, alto: float, pie: Vector3,
		d0: float, d1: float, suelo: float, mat: Material) -> MeshInstance3D:
	var w2 := w * 0.5
	var arriba := [Vector3(centro.x, bajo, centro.z) - lado * w2, Vector3(centro.x, bajo, centro.z) + lado * w2,
		Vector3(centro.x, alto, centro.z) + lado * w2, Vector3(centro.x, alto, centro.z) - lado * w2]
	var y := suelo + 0.04
	var abajo: Array = []
	for q in [pie + dentro * d0 - lado * w2, pie + dentro * d0 + lado * w2, pie + dentro * d1 + lado * w2, pie + dentro * d1 - lado * w2]:
		abajo.append(Vector3(q.x, y, q.z))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 4:
		var k2 := (k + 1) % 4
		var p0: Vector3 = arriba[k]
		var p1: Vector3 = arriba[k2]
		var p2: Vector3 = abajo[k2]
		var p3: Vector3 = abajo[k]
		var nrm := (p1 - p0).cross(p3 - p0).normalized()
		for e in [[p0, 0.0, 0.0], [p1, 1.0, 0.0], [p2, 1.0, 1.0], [p0, 0.0, 0.0], [p2, 1.0, 1.0], [p3, 0.0, 1.0]]:
			st.set_normal(nrm)
			st.set_uv(Vector2(float(e[1]), float(e[2])))
			st.add_vertex(e[0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 22.0
	return mi

## La forma de la ventana vista en el suelo: cuatro cristales con su cruz de madera, de bordes blandos.
func _textura_forma() -> ImageTexture:
	if _forma:
		return _forma
	var W := 64
	var H := 128
	var img := Image.create(W, H, false, Image.FORMAT_L8)
	for y in H:
		for x in W:
			var u := (x + 0.5) / W
			var v := (y + 0.5) / H
			var borde := minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
			var a := smoothstep(0.02, 0.1, borde)
			# la cruz (vertical en medio, horizontal algo más arriba de la mitad) y los junquillos finos
			a *= smoothstep(0.018, 0.05, absf(u - 0.5))
			a *= smoothstep(0.012, 0.035, absf(v - 0.45))
			a *= 0.75 + 0.25 * smoothstep(0.0, 0.6, v)
			img.set_pixel(x, y, Color(a, a, a))
	_forma = ImageTexture.create_from_image(img)
	return _forma

func _shader_charco() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D forma : filter_linear;
uniform vec3 color : source_color;
uniform float fuerza = 0.2;
uniform float rayo = 0.0;
void fragment() {
	float m = texture(forma, UV).r;
	ALBEDO = color * m * fuerza * (1.0 + rayo * 7.0);
}
"""
	return s

func _shader_haz() -> Shader:
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color;
uniform float fuerza = 0.05;
uniform float rayo = 0.0;
varying vec3 pw;
void vertex() {
	pw = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float a = UV.y;
	float de_cara = abs(dot(NORMAL, VIEW));
	// sin bordes: cada cara se apaga hacia sus lados, junto a la ventana y junto al suelo
	float borde = sin(3.14159 * clamp(UV.x, 0.0, 1.0)) * smoothstep(0.0, 0.2, a) * (1.0 - smoothstep(0.75, 1.0, a));
	float polvo = 0.45 + 0.55 * texture(ruido, pw.xz * 0.7 + vec2(TIME * 0.012, pw.y * 0.35)).r;
	float f = fuerza * borde * borde * de_cara * polvo * (1.0 + rayo * 6.0);
	f *= smoothstep(1.2, 3.6, length(VERTEX));
	ALBEDO = color * f;
}
"""
	return s
