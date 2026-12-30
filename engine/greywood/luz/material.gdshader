shader_type spatial;
// Un material corriente (el de los modelos importados) con la luz calculada de la casa. luz.gd saca de aquí las versiones con transparencia,
// recorte, sin cara de atrás o triplanar.
render_mode cull_back;
//TRIPLANAR
#include "res://greywood/luz/gi.gdshaderinc"
uniform vec4 color : source_color = vec4(1.0);
uniform sampler2D t_color : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_rug : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_met : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D t_emision : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float fuera_k = 1.0;      // fuera de la casa la linterna pega más: lo claro se quemaría
uniform vec4 c_rug = vec4(0.0, 1.0, 0.0, 0.0);
uniform vec4 c_met = vec4(0.0, 0.0, 1.0, 0.0);
uniform vec4 emision : source_color = vec4(0.0);
uniform float normal_k = 0.0;
uniform float rugoso = 1.0;
uniform float metal = 0.0;
uniform float especular = 0.5;
uniform float corte = 0.5;
uniform vec3 uv_esc = vec3(1.0);
uniform vec3 uv_mov = vec3(0.0);
uniform bool usa_vertice = false;
varying vec3 pm;
varying vec4 vc;
#ifdef TRIPLANAR
varying vec3 nm;
varying vec3 qm;
uniform bool tri_local = false;      // la textura va pegada a la pieza (si se mueve, no resbala)
#endif

void vertex() {
	pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vc = usa_vertice ? COLOR : vec4(1.0);
#ifdef TRIPLANAR
	nm = tri_local ? NORMAL : normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	qm = tri_local ? VERTEX : pm;
#else
	UV = UV * uv_esc.xy + uv_mov.xy;
#endif
}

void fragment() {
#ifdef TRIPLANAR
	vec3 w = pow(abs(nm), vec3(6.0));
	w /= w.x + w.y + w.z;
	vec3 q = qm * uv_esc;
	vec4 c = texture(t_color, q.zy) * w.x + texture(t_color, q.xz) * w.y + texture(t_color, q.xy) * w.z;
	vec2 u = w.y > 0.5 ? q.xz : (w.x > w.z ? q.zy : q.xy);
#else
	vec4 c = texture(t_color, UV);
	vec2 u = UV;
#ifdef RELIEVE
	{      // (a mano y no con NORMAL_MAP: la luz calculada necesita ya la cara con su relieve)
		vec2 tn = (texture(t_normal, UV).rg * 2.0 - 1.0) * normal_k;
		NORMAL = normalize(TANGENT * tn.x + BINORMAL * tn.y + NORMAL * sqrt(max(1.0 - dot(tn, tn), 0.05)));
	}
#endif
#endif
	c *= color * vc;
	float al = c.a;
	//ANTES
	// nada es blanco limpio en esta casa: lo muy claro (mármol, loza, sábanas) se apaga y amarillea
	float cl = dot(c.rgb, vec3(0.3, 0.59, 0.11));
	c.rgb = mix(c.rgb, c.rgb * vec3(0.5, 0.44, 0.35), smoothstep(0.3, 0.8, cl));
	ALBEDO = c.rgb;
#ifdef RUG
	ROUGHNESS = clamp(dot(texture(t_rug, u), c_rug) * rugoso, 0.1, 1.0);
#else
	ROUGHNESS = clamp(rugoso, 0.1, 1.0);
#endif
#ifdef MET
	METALLIC = dot(texture(t_met, u), c_met) * metal;
#else
	METALLIC = metal;
#endif
	SPECULAR = especular;
#ifdef EMI
	EMISSION = emision.rgb * texture(t_emision, u).rgb;
#else
	EMISSION = emision.rgb;
#endif
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 ha;
	float fu;
	vec4 e = gi_luz(pm, n, ha, fu);
	ALBEDO *= mix(fuera_k, 1.0, e.a);
	SPECULAR *= mix(fuera_k, 1.0, e.a);
	IRRADIANCE = e;
	RADIANCE = vec4(e.rgb * 0.5, e.a);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	EMISSION += gi_brillo(e.rgb, ha, fu, n, v, ROUGHNESS) * mix(vec3(0.05 * especular), c.rgb, METALLIC) * e.a;
	//ALFA
}
