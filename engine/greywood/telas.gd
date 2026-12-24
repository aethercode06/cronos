class_name GwTelas
extends Node3D
## Las telas que cuelgan se mueven cuando alguien pasa: las sábanas del tendedero hay que atravesarlas (se pegan al cuerpo, ceden y vuelven
## balanceándose), los abrigos y las toallas de la pared se menean con el roce y, en los túneles, las telarañas se rompen contra la cara.
## Las mueve cualquiera: Evan, Damian o la madre. Una sábana que se mueve sola es que hay alguien al otro lado.

const MUEVE := ["tendedero", "cortina_ducha", "abrigo", "toalla"]
const VERTICE := """
uniform float techo = 3.0;      // altura de la cuerda (mundo)
uniform float largo = 1.2;
uniform vec3 normal_t = vec3(0.0, 0.0, 1.0);
uniform vec3 cuerpo = vec3(0.0); // quien la empuja
uniform float empuja = 0.0;     // metros que la lleva por delante
uniform vec2 pendulo = vec2(0.0); // x a lo largo, y hacia delante (metros abajo del todo)
uniform float corriente = 0.02;
"""
const DOBLA := """
	vec3 w0 = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float baja = max(0.0, techo - w0.y);
	vec3 tang = normalize(cross(vec3(0.0, 1.0, 0.0), normal_t));
	float u = dot(w0 - cuerpo, tang);
	float cerca = exp(-(u * u) / 0.20);
	float cuelga = smoothstep(0.0, 0.42, baja);
	float q = clamp(baja / largo, 0.0, 1.2);
	vec3 mov = normal_t * (empuja * cerca * cuelga + pendulo.y * q * q + corriente * q * q * sin(TIME * 1.1 + u * 2.3 + techo)) + tang * (pendulo.x * q * q);
	mov.y = dot(mov, mov) / max(0.3, largo) * 0.5 * cuelga;
	VERTEX += inverse(mat3(MODEL_MATRIX)) * mov;
"""
const TELARANA := """shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D dibujo : source_color, filter_linear_mipmap;
uniform float rota = 0.0;       // 0 entera, 1 colgando de los lados
uniform vec2 centro = vec2(0.5, 0.45);
uniform float lado = 1.0;
uniform float cede = 0.0;
varying float r;
void vertex() {
	vec2 d = UV - centro;
	float l = length(d);
	float borde = smoothstep(0.0, 0.16, min(min(UV.x, 1.0 - UV.x), UV.y));
	r = l;
	float k = smoothstep(0.0, 1.0, rota);
	VERTEX.z += (sin(TIME * 0.7 + UV.x * 5.0) * 0.012 + cede * 0.34 * exp(-l * l * 9.0)) * borde;
	// al romperse, cada mitad se encoge hacia su lado y cuelga
	VERTEX.x += sign(d.x + 0.0001) * k * 0.42 * (1.0 - abs(UV.x - 0.5) * 2.0) * borde;
	VERTEX.y -= k * (0.30 * borde + 0.22 * sin(UV.x * 9.0) * borde);
	VERTEX.z += k * lado * 0.18 * borde;
}
void fragment() {
	vec4 c = texture(dibujo, UV);
	ALBEDO = c.rgb * 0.34;
	float hueco = smoothstep(rota * 0.40, rota * 0.40 + 0.05, r + (c.g - 0.5) * 0.12);
	ALPHA = c.a * 0.62 * mix(1.0, hueco, step(0.001, rota)) * (1.0 - 0.35 * rota);
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
	BACKLIGHT = vec3(0.03);
}"""

var juego: Node3D
var telas: Array = []       # {n, mat, c (centro), nor, tan, medio, y0, y1, tipo, emp, vel, lado, pen, vpen, t_snd}
var webs: Array = []        # {n, mat, c, nor, w, rota}
var _sh: Shader
var _t := 0.0
var pegada := 0.0          # 1 con una sábana en la cara (la linterna queda detrás de ella: la luz se retira con la mano)

func construir(j: Node3D) -> void:
	juego = j

## Lo llama lleno.gd con cada pieza de las que se mueven en vez de fundirla con las demás.
func pon(nombre: String, malla: Mesh, tr: Transform3D, mat: Material, planta: Node3D) -> void:
	if not mat is ShaderMaterial:
		return
	if _sh == null:
		var c := (mat as ShaderMaterial).shader.code
		c = c.replace("void vertex() {", VERTICE + "\nvoid vertex() {" + DOBLA)
		# la suciedad, pegada a la tela: ni se mueve al doblarse ni salta de un pliegue a otro (cada pliegue cogía otra cara del mundo y se veían arcos)
		c = c.replace("pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;", "pm = w0;")
		c = c.replace("vec2 q = an.y > 0.65 ? pm.xz : (an.x > an.z ? vec2(pm.z, pm.y) : vec2(pm.x, pm.y));", "vec2 q = vec2(dot(pm, normalize(cross(vec3(0.0, 1.0, 0.0), normal_t))) + dot(pm, normal_t) * 0.37, pm.y);")
		# las manchas venían pintadas por vértices, lisas como un degradado: con borde irregular y vetas, manchas secas de verdad
		c = c.replace("	vec4 orm = texture(t_orm, UV);", """	{
		vec2 q0 = vec2(dot(pm, normalize(cross(vec3(0.0, 1.0, 0.0), normal_t))), pm.y);
		float st = clamp((vc.r / max(vc.g, 0.01) - 1.2) * 0.9, 0.0, 1.0);
		float nz = texture(ruido, q0 * 0.9).r * 0.5 + texture(ruido, q0 * vec2(3.1, 1.7) + 0.3).r * 0.5;
		float se = smoothstep(0.42, 0.62, st * 0.95 + (nz - 0.5) * 1.1);
		vec3 lim = vec3(max(vc.r, 0.10)) * vec3(0.95, 0.90, 0.78) * (0.8 + 0.4 * nz);
		c = texture(t_color, UV).rgb * color.rgb * mix(lim, vec3(0.060, 0.015, 0.010) * (0.6 + 0.9 * nz), se * 0.92);
	}
	vec4 orm = texture(t_orm, UV);""")
		c = c.replace("	SPECULAR = 0.4;", "	SPECULAR = 0.15;\n	BACKLIGHT = vec3(dot(c, vec3(0.33))) * 0.35;")
		assert(c.contains("pm = w0;") and c.contains("dot(pm, normal_t)") and c.contains("BACKLIGHT"))
		_sh = Shader.new()
		_sh.code = c
	var m := (mat as ShaderMaterial).duplicate() as ShaderMaterial
	m.shader = _sh
	var g := MeshInstance3D.new()
	g.mesh = malla
	g.material_override = m
	g.name = "tela_" + nombre + "_%d" % telas.size()
	g.layers = GwInterior.CAPA_MUEBLES | GwInterior.CAPA_SOMBRA
	g.visibility_range_end = 20.0
	g.extra_cull_margin = 0.8
	planta.add_child(g)
	g.global_transform = tr
	var ab := tr * malla.get_aabb()
	var nor := (tr.basis * Vector3(0, 0, 1)).slide(Vector3.UP).normalized()
	var tang := Vector3.UP.cross(nor).normalized()
	var medio := absf(ab.size.x * tang.x) * 0.5 + absf(ab.size.z * tang.z) * 0.5
	m.set_shader_parameter("techo", ab.end.y)
	m.set_shader_parameter("largo", maxf(0.4, ab.size.y))
	m.set_shader_parameter("normal_t", nor)
	m.set_shader_parameter("corriente", 0.03 if nombre in ["tendedero", "cortina_ducha"] else 0.004)
	telas.append({"n": g, "mat": m, "c": ab.get_center(), "nor": nor, "tan": tang, "medio": medio, "y0": ab.position.y, "y1": ab.end.y, "tipo": nombre,
		"emp": 0.0, "vel": 0.0, "lado": 0.0, "pen": Vector2.ZERO, "vpen": Vector2.ZERO, "t_snd": -9.0, "x": 0.0})

## Telarañas en los pasos estrechos de los túneles: [{p, d (hacia dónde va el túnel), w, h}].
func telaranas(sitios: Array) -> void:
	var sh := Shader.new()
	sh.code = TELARANA
	for q in sitios:
		if String(q.get("s", "")) == "Túnel de Damian":      # por ahí pasa él todos los días
			continue
		var g := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.orientation = PlaneMesh.FACE_Z
		pm.size = Vector2(float(q["w"]) * 1.04, float(q["h"]) * 0.80)
		pm.subdivide_width = 18
		pm.subdivide_depth = 14
		g.mesh = pm
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("dibujo", load("res://greywood/texturas/telarana_%d.webp" % (webs.size() % 2)))
		g.material_override = m
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = 12.0
		g.visibility_range_end_margin = 2.0
		g.extra_cull_margin = 0.6
		add_child(g)
		var d: Vector3 = (q["d"] as Vector3).slide(Vector3.UP).normalized()
		var c: Vector3 = (q["p"] as Vector3) + Vector3(0, float(q["h"]) * 0.62, 0)
		g.global_transform = Transform3D(Basis(Vector3.UP.cross(d), Vector3.UP, d), c)
		webs.append({"n": g, "mat": m, "c": c, "nor": d, "w": float(q["w"]), "h": float(q["h"]), "rota": 0.0, "yendo": false})

## ¿Hay una sábana o una telaraña a un palmo de la cara, en la dirección en la que anda?
func delante(p: Vector3, dir: Vector3) -> bool:
	for t in telas:
		if not t["tipo"] in ["tendedero", "cortina_ducha"] or float(t["y0"]) > p.y + 1.7 or float(t["y1"]) < p.y + 1.0:
			continue
		var v := p - (t["c"] as Vector3)
		var per := v.dot(t["nor"])
		if absf(per) < 0.72 and absf(per) > 0.28 and absf(v.dot(t["tan"])) < float(t["medio"]) - 0.1 and dir.dot(t["nor"]) * signf(per) < -0.35:
			return true
	for w in webs:
		if w["yendo"]:
			continue
		var v := p + Vector3(0, 1.2, 0) - (w["c"] as Vector3)
		if absf(v.y) < 1.2 and Vector2(v.x, v.z).length() < 0.85 and dir.dot(-v.slide(Vector3.UP).normalized()) > 0.3:
			return true
	return false

## La mano de Evan barre lo que tenga delante.
func manotazo() -> void:
	var p: Vector3 = juego.player.global_position + Vector3(0, 1.2, 0)
	for w in webs:
		if not w["yendo"] and (w["c"] as Vector3).distance_to(p) < 1.4:
			_rompe(w, p)

func _rompe(w: Dictionary, p: Vector3) -> void:
	w["yendo"] = true
	var m: ShaderMaterial = w["mat"]
	m.set_shader_parameter("lado", -signf((p - (w["c"] as Vector3)).dot(w["nor"])))
	var tw := create_tween()
	tw.tween_method(func(k: float): m.set_shader_parameter("rota", k), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(k: float): m.set_shader_parameter("cede", k), float(w.get("cede", 0.0)), 0.0, 0.3)
	ZarekSonido.en(juego, "impacto_tela", w["c"], -13.0, 6.0, 1.7)

func _cuerpos() -> Array:
	var r: Array = [[juego.player.global_position, (juego.player as CharacterBody3D).velocity, 0.38]]
	for k in ["damian", "madre"]:
		var n = juego.get(k)
		if n != null and n.visible:
			var a: Vector3 = n.get_meta("tela_ant", n.global_position)
			var v: Vector3 = (n.global_position - a) / maxf(0.001, get_process_delta_time())
			n.set_meta("tela_ant", n.global_position)
			r.append([n.global_position, v.limit_length(6.0), 0.45])
	return r

func _process(delta: float) -> void:
	if juego == null or juego.player == null or telas.is_empty() and webs.is_empty():
		return
	_t += delta
	var cs := _cuerpos()
	var yo: Vector3 = cs[0][0]
	delta = minf(delta, 0.04)
	var mia := false
	for t in telas:
		var c: Vector3 = t["c"]
		if absf(c.y - yo.y) > 4.5 or Vector2(c.x - yo.x, c.z - yo.z).length() > 20.0:
			continue
		var libre: bool = t["tipo"] in ["tendedero", "cortina_ducha"]
		var meta := 0.0
		var toca := false
		var pen: Vector2 = t["pen"]
		var vpen: Vector2 = t["vpen"]
		for q in cs:
			var p: Vector3 = q[0]
			var v := p - c
			if float(t["y0"]) > p.y + 1.85 or float(t["y1"]) < p.y + 0.4 or absf(v.dot(t["tan"])) > float(t["medio"]) + 0.35:
				continue
			var per := v.dot(t["nor"])
			var vel: Vector3 = q[1]
			if absf(per) > 1.1:
				if not toca:
					t["lado"] = 0.0
				continue
			if libre:
				if float(t["lado"]) == 0.0:
					t["lado"] = -signf(per)          # hacia dónde la va a empujar
				var s := float(t["lado"])
				var va := per * s                    # lo que ya ha avanzado (de −1,1 a +)
				if va > -float(q[2]) and va < 0.52:
					meta = (va + float(q[2]) + 0.02) * s
					toca = true
					mia = mia or q == cs[0]
					t["x"] = p
				elif va >= 0.52:
					t["lado"] = 0.0
					if absf(float(t["emp"])) > 0.3:
						vpen.y += 0.9 * s
				vpen.y += vel.dot(t["nor"]) * delta * 0.5
			else:
				var hv := vel.slide(Vector3.UP)
				if absf(per) < 0.85 and hv.length() > 0.5:
					vpen.x += hv.dot(t["tan"]) * delta * 1.1
					vpen.y += absf(hv.dot(t["tan"])) * delta * 0.35 * (1.0 if per > 0.0 else -1.0)
		var emp := float(t["emp"])
		if toca:
			emp = lerpf(emp, meta, 1.0 - exp(-delta * 26.0))
			t["vel"] = 0.0
			if _t - float(t["t_snd"]) > 1.6:
				t["t_snd"] = _t
				ZarekSonido.en(juego, "cortina", t["x"] + Vector3(0, 1.4, 0), -13.0, 10.0, 1.1)
		else:                                        # suelta: vuelve, se pasa y se para
			var w := float(t["vel"])
			w += (-emp * 34.0 - w * 3.6) * delta
			emp += w * delta
			t["vel"] = w
		t["emp"] = emp
		vpen += (-pen * 9.8 / maxf(0.5, float(t["y1"]) - float(t["y0"])) - vpen * 1.1) * delta
		pen += vpen * delta
		var tope := 0.34 if libre else 0.16
		pen = pen.limit_length(tope)
		t["pen"] = pen
		t["vpen"] = vpen.limit_length(1.6)
		var m: ShaderMaterial = t["mat"]
		m.set_shader_parameter("empuja", emp)
		m.set_shader_parameter("pendulo", pen)
		if t["x"] is Vector3:
			m.set_shader_parameter("cuerpo", t["x"])
	pegada = move_toward(pegada, 1.0 if mia else 0.0, delta * 9.0)
	for w in webs:
		if w["yendo"]:
			continue
		var c: Vector3 = w["c"]
		for q in cs:
			var v: Vector3 = (q[0] as Vector3) + Vector3(0, 1.2, 0) - c
			if absf(v.y) > 1.3 or Vector2(v.x, v.z).length() > 0.8:
				continue
			var per := v.dot(w["nor"])
			w["cede"] = clampf(1.0 - absf(per) / 0.55, 0.0, 1.0) * -signf(per)
			(w["mat"] as ShaderMaterial).set_shader_parameter("cede", w["cede"])
			if absf(per) < 0.16:
				_rompe(w, q[0])
