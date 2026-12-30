extends "res://tests/mac_gpu4.gd"
## Qué se gana con cada arreglo del sombreado, y de qué está hecho lo que no depende de la resolución. La linterna se mueve en cada fotograma (como
## jugando: su sombra se rehace siempre).
const GI_NUEVA := """
#include "res://greywood/luz/gi_medidas.gdshaderinc"
global uniform sampler2D gi_atlas : filter_linear, repeat_disable;
global uniform vec4 gi_cuerpo0;
global uniform vec4 gi_cuerpo1;
global uniform float gi_k;
float gi_tapa(vec4 c, vec3 p, vec3 l) {
	if (c.w <= 0.0) return 1.0;
	vec3 d = c.xyz + vec3(0.0, 0.95, 0.0) - p;
	if (dot(d, d) > 16.0) return 1.0;
	vec2 lh = l.xz;
	float t = clamp(dot(d.xz, lh) / max(dot(lh, lh), 0.05), 0.0, 4.0);
	vec3 q = p + l * t;
	float dy = max(0.0, abs(q.y - c.y - 0.92) - 0.92);
	float r = length(vec2(length(q.xz - c.xz), dy));
	float an = c.w + t * 0.22;
	float k = smoothstep(an * 0.25, an * 1.5, r);
	float cp = smoothstep(0.05, c.w * 1.7, length(p - c.xyz));
	return mix(0.25, 1.0, k) * mix(0.45, 1.0, cp);
}
vec4 gi_luz(vec3 p, vec3 n, out vec3 hacia, out float fuerza) {
	vec3 q = p + n * vec3(0.17, 0.2, 0.17);
	int k = q.y < -3.6 ? 0 : (q.y < 0.7 ? 1 : (q.y < 4.38 ? 2 : (q.y < 7.88 ? 3 : 4)));
	vec4 o = gi_o(k), m = gi_n(k);
	vec2 g = (q.xz - o.xz) * 5.0;
	hacia = vec3(0.0, 1.0, 0.0);
	fuerza = 0.0;
	if (g.x < 0.6 || g.y < 0.6 || g.x > m.x - 0.6 || g.y > m.y - 0.6) return vec4(0.0);
	float y = clamp((q.y - o.y) / o.w - 0.5, 0.0, m.w - 1.001);
	float y0 = floor(y), fy = y - y0;
	vec2 a = vec2(y0 * m.x + g.x, m.z + g.y) * (1.0 / GI_TAM);
	vec4 c = textureLod(gi_atlas, a, 0.0);
	vec3 j = textureLod(gi_atlas, a + vec2(0.0, 0.5), 0.0).rgb;
	if (fy > 0.02) {
		a.x += m.x * (1.0 / GI_TAM.x);
		c = mix(c, textureLod(gi_atlas, a, 0.0), fy);
		j = mix(j, textureLod(gi_atlas, a + vec2(0.0, 0.5), 0.0).rgb, fy);
	}
	float lj = max(length(j), 1e-6);
	float dir = min(lj / max(dot(c.rgb, vec3(0.3, 0.59, 0.11)), 1e-5), 1.0);
	hacia = j * (-1.0 / lj);
	fuerza = dir;
	float co = dot(hacia, n);
	float e = 0.25 * (1.0 - dir) * (1.0 + dir * co) + dir * mix(0.25 * (1.0 + co), max(co, 0.0), dir);
	if (gi_cuerpo0.w > 0.0) e *= gi_tapa(gi_cuerpo0, p, hacia);
	if (gi_cuerpo1.w > 0.0) e *= gi_tapa(gi_cuerpo1, p, hacia);
	return vec4(c.rgb * (e * gi_k), clamp(c.a, 0.0, 1.0));
}
vec3 gi_brillo(vec3 e, vec3 hacia, float dir, vec3 n, vec3 v, float rug) {
	if (dot(n, hacia) <= 0.0) return vec3(0.0);
	vec3 h = normalize(hacia + v);
	float a = max(rug * rug, 0.06);
	float nh = max(dot(n, h), 0.0);
	float d = nh * nh * (a * a - 1.0) + 1.0;
	return e * (min(a * a / (d * d), 24.0) * dir * dir);
}
"""
var mueve := false
var _mv := 0.0
func _dib() -> void:
	if mueve:
		_mv = -_mv if _mv != 0.0 else 0.0004
		gw.flash.rotate_x(_mv)
	RenderingServer.force_draw(false)

func _t(veces := 12, tandas := 6) -> float:
	for i in 4: _dib()
	RenderingServer.force_sync()
	var m := 1e9
	for k in tandas:
		var t0 := Time.get_ticks_usec()
		for i in veces: _dib()
		m = minf(m, (Time.get_ticks_usec() - t0) / 1000.0 / veces)
	return m

func _clases(s: String) -> void:
	var vp := get_viewport()
	var sa: Variant = gw.get("salas")
	if sa: sa.fija = true
	mueve = true
	# ---- lo que no depende de la resolución
	vp.scaling_3d_scale = 0.36
	vp.msaa_3d = Viewport.MSAA_2X
	await _asienta()
	_bb = _t(10, 5)
	printerr("MACG --- %s a 0.36, con la linterna moviéndose: %.2f · %.2f" % [s, _bb, _t(10, 5)])
	var lz: Array = gw.find_children("*", "Light3D", true, false).filter(func(x): return x.is_visible_in_tree())
	var con: Array = lz.filter(func(x): return x.shadow_enabled)
	var capas: Array = gw.find_children("*", "CanvasLayer", true, false).filter(func(x): return x.visible)
	var vis := func(l: Array, si: bool):
		for g in l: g.visible = si
	await _q("a 0.12 (casi solo mallas)", func(): vp.scaling_3d_scale = 0.12, func(): vp.scaling_3d_scale = 0.36)
	await _q("sin sombra de linterna", func(): gw.flash.shadow_enabled = false, func(): gw.flash.shadow_enabled = true)
	await _q("sin ninguna sombra", func(): for x in con: x.shadow_enabled = false, func(): for x in con: x.shadow_enabled = true)
	await _q("sin ninguna luz", func(): vis.call(lz, false), func(): vis.call(lz, true))
	await _q("sin 3D", func(): vp.disable_3d = true, func(): vp.disable_3d = false)
	await _q("sin capas de pantalla", func(): vis.call(capas, false), func(): vis.call(capas, true))
	if gw.get("luz") and gw.luz.get("_sv"):
		var sv: SubViewport = gw.luz._sv
		await _q("rehaciendo la luz calculada en cada fotograma", func(): sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS, func(): sv.render_target_update_mode = SubViewport.UPDATE_DISABLED)
	await _q("sin suavizar bordes", func(): vp.msaa_3d = Viewport.MSAA_DISABLED, func(): vp.msaa_3d = Viewport.MSAA_2X)
	# ---- lo que cuesta cada punto
	vp.scaling_3d_scale = 1.6
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vis.call(capas, false)
	var sh := {}
	for g: GeometryInstance3D in gw.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or g.layers == 0: continue
		var ms: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
		var l := [g.material_override]
		if ms:
			for i in ms.get_surface_count(): l.append((g as MeshInstance3D).get_active_material(i) if g is MeshInstance3D else ms.surface_get_material(i))
		for m in l:
			if m is ShaderMaterial and (m as ShaderMaterial).shader: sh[(m as ShaderMaterial).shader] = (m as ShaderMaterial).shader.code
	await _asienta()
	_bb = _t(6, 4)
	printerr("MACG --- %s a 1.6 sin suavizar: %.1f · %.1f · sombreados %d" % [s, _bb, _t(6, 4), sh.size()])
	var pon := func(f: Callable):
		for x in sh:
			var c: String = f.call(sh[x])
			if c != (x as Shader).code: (x as Shader).code = c
	var modo := func(c: String, m: String) -> String:
		var i := c.find("render_mode ")
		if i < 0 or not "gi_luz" in c: return c
		var j := c.find(";", i)
		return c.substr(0, j) + ", " + m + c.substr(j)
	var igual := func(c: String) -> String: return c
	var INC := "#include \"res://greywood/luz/gi.gdshaderinc\""
	await _q("luz calculada, la nueva", func(): pon.call(func(c): return c.replace(INC, GI_NUEVA)), func(): pon.call(igual))
	await _q("luz calculada, sin leerla", func(): pon.call(func(c): return c.replace(INC, STUB)), func(): pon.call(igual))
	await _q("difusa lambert", func(): pon.call(func(c): return modo.call(c, "diffuse_lambert")), func(): pon.call(igual))
	await _q("sin brillo", func(): pon.call(func(c): return modo.call(c, "specular_disabled")), func(): pon.call(igual))
	await _q("lambert y sin brillo", func(): pon.call(func(c): return modo.call(c, "diffuse_lambert, specular_disabled")), func(): pon.call(igual))
	await _q("sombra dura (la suaviza la gráfica)", func(): RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD), func(): RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW))
	await _q("linterna sin sombra", func(): gw.flash.shadow_enabled = false, func(): gw.flash.shadow_enabled = true)
	for x in lz:
		printerr("MACG   luz %s en %s · a %.1f m · alcance %.1f · fuerza %.2f · se dibuja %s" % [String(gw.get_path_to(x)).right(34), x.global_position.snappedf(0.1), x.global_position.distance_to(vp.get_camera_3d().global_position), float(x.get("omni_range") if x is OmniLight3D else (x.get("spot_range") if x is SpotLight3D else 0.0)), x.light_energy, sa._farol if sa and x == gw.damian.farol else "-"])
	for x in lz:
		await _q("sin %s %s (%s)" % [x.get_class().left(6), String(gw.get_path_to(x)).right(34), x.shadow_enabled], func(): x.visible = false, func(): x.visible = true)
	await _q("solo la linterna", func(): vis.call(lz.filter(func(x): return x != gw.flash), false), func(): vis.call(lz, true))
	await _q("sin ninguna luz", func(): vis.call(lz, false), func(): vis.call(lz, true))
	await _q("sin niebla", func(): gw.env.fog_enabled = false, func(): gw.env.fog_enabled = true)
	if sa:
		var ojo: Vector3 = vp.get_camera_3d().global_position
		await _q("con todas las salas puestas", func(): sa.todo(), func(): sa.solo(ojo))
	vis.call(capas, true)
	mueve = false
	if sa: sa.fija = false
