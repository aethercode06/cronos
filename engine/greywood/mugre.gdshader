shader_type spatial;
// Los muebles de Greywood, con décadas de suciedad encima: la textura de cada modelo tal cual, y sobre ella (en el
// mundo, así cada mueble se ensucia distinto) grasa y manchas que lo oscurecen, polvo gris en lo que mira hacia
// arriba, mugre y humedad que suben desde el suelo y chorretes secos. Sustituye al material importado del modelo
// (GwInterior._ensuciar), así que no cuesta ni una llamada de dibujo más.
render_mode cull_back;
#include "res://greywood/luz/gi.gdshaderinc"

uniform vec4 color : source_color = vec4(1.0);
uniform sampler2D t_color : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_orm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float normal_k = 1.0;
uniform float rugoso = 1.0;
uniform float metal = 0.0;
uniform vec3 uv_esc = vec3(1.0);
uniform vec3 uv_mov = vec3(0.0);
uniform bool usa_vertice = false;
uniform bool rug_vertice = false;   // el alfa del vértice multiplica la rugosidad (cosas de greywood/hogar)
uniform float suciedad = 1.0;
uniform vec4 suelos = vec4(-8.0, -2.6, 0.8, 4.4);   // altura de cada planta
uniform float suelo_alto = 7.9;
uniform vec3 c_mugre : source_color = vec3(0.09, 0.07, 0.045);
uniform vec3 c_polvo : source_color = vec3(0.3, 0.28, 0.24);

varying vec3 pm;
varying vec3 nm;
varying vec3 vc;
varying float va;

void vertex() {
	pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	nm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vc = usa_vertice ? COLOR.rgb : vec3(1.0);
	va = rug_vertice ? COLOR.a : 1.0;
	UV = UV * uv_esc.xy + uv_mov.xy;
}

float altura(float y) {
	float s = suelos.x;
	if (y > suelos.y - 0.4) s = suelos.y;
	if (y > suelos.z - 0.3) s = suelos.z;
	if (y > suelos.w - 0.25) s = suelos.w;
	if (y > suelo_alto - 0.2) s = suelo_alto;
	return y - s;
}

void fragment() {
	vec3 c = texture(t_color, UV).rgb * color.rgb * vc;
	vec4 orm = texture(t_orm, UV);
	vec3 n = normalize(nm);
	vec3 an = abs(n);
	// el lado que mira cada cara (sin triplanar completo: una sola proyección basta para la suciedad)
	vec2 q = an.y > 0.65 ? pm.xz : (an.x > an.z ? vec2(pm.z, pm.y) : vec2(pm.x, pm.y));
	float g = texture(ruido, q * 0.55 + vec2(0.31, 0.17)).r;
	float m = texture(ruido, q * 2.1 + vec2(0.7, 0.4)).r;
	// lo fino: dos muestras giradas a distinta escala (una sola se repetía cada 12 cm y dibujaba cuadros)
#ifdef MOVIL
	float f = texture(ruido, mat2(vec2(0.82, 0.57), vec2(-0.57, 0.82)) * q * 2.3).r;
#else
	mat2 r1 = mat2(vec2(0.82, 0.57), vec2(-0.57, 0.82));
	mat2 r2 = mat2(vec2(0.42, -0.91), vec2(0.91, 0.42));
	float f = (texture(ruido, r1 * q * 1.37).r + texture(ruido, r2 * q * 3.31).r) * 0.5;
#endif
	float h = altura(pm.y);
	float luz = dot(c, vec3(0.299, 0.587, 0.114));
	// lo claro (esmaltes, telas blancas) amarillea y se apaga: lo blanco limpio no existe en esta casa
	c = mix(c, c * vec3(0.62, 0.54, 0.4), smoothstep(0.3, 0.8, luz) * 0.85 * suciedad);
	c *= mix(1.0, 0.72, suciedad);
	// grasa y manchas
	float man = smoothstep(0.46, 0.74, g * 0.55 + m * 0.35 + f * 0.16);
	c = mix(c, c * 0.32 + c_mugre * 0.25, man * 0.8 * suciedad);
	// goterones secos en lo vertical
#ifndef MOVIL
	float ch = smoothstep(0.6, 0.86, texture(ruido, vec2(q.x * 0.83 + g * 0.05, q.y * 0.09 + 0.3)).r) * smoothstep(0.35, 0.6, m * 0.5 + f * 0.6) * step(an.y, 0.5);
	c = mix(c, c * 0.5, ch * 0.55 * suciedad);
#endif
	// lo que sube del suelo
	float pie = 1.0 - smoothstep(0.0, 0.22 + g * 0.4, h);
	c = mix(c, c_mugre * (0.35 + f * 0.3), pie * 0.72 * suciedad);
	// polvo arriba
	float pv = smoothstep(0.55, 0.95, n.y) * (0.3 + 0.7 * smoothstep(0.25, 0.7, m * 0.6 + f * 0.5)) * suciedad;
	c = mix(c, c_polvo * (0.65 + f * 0.5), clamp(pv * 0.6, 0.0, 0.75));
	ALBEDO = c;
	ROUGHNESS = clamp(orm.g * rugoso * va + man * 0.12 + pv * 0.45, 0.26, 1.0);
	METALLIC = orm.b * metal * (1.0 - pv * 0.8) * (1.0 - man * 0.4);
	SPECULAR = 0.4;
	vec2 tn = normal_k > 0.0 ? (texture(t_normal, UV).rg * 2.0 - 1.0) * normal_k : vec2(0.0);
	NORMAL = normalize(TANGENT * tn.x + BINORMAL * tn.y + NORMAL * sqrt(max(1.0 - dot(tn, tn), 0.05)));
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// la luz calculada de la casa
	vec3 gi_ha;
	float gi_fu;
	vec4 gi_e = gi_luz(pm, nw, gi_ha, gi_fu);
	IRRADIANCE = gi_e;
	RADIANCE = vec4(gi_e.rgb * 0.5, gi_e.a);
	EMISSION += gi_brillo(gi_e.rgb, gi_ha, gi_fu, nw, normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), ROUGHNESS) * 0.03 * gi_e.a;
}

