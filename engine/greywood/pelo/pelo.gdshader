shader_type spatial;
// El pelo de los dos: láminas de hebras finas (hebras.webp, tools/pelo). El brillo va a lo largo de cada hebra, como en el pelo de verdad:
// uno blanco y estrecho hacia la raíz y otro ancho, del color del pelo, hacia la punta; y a contraluz, el borde se enciende.
render_mode cull_disabled, specular_disabled;
#include "res://greywood/luz/gi.gdshaderinc"
uniform sampler2D hebras : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;   // R hondura, G número del pelo, B luz, A pelo
uniform vec3 oscuro : source_color = vec3(0.10, 0.095, 0.10);
uniform vec3 cana : source_color = vec3(0.55, 0.55, 0.56);
uniform float brillo = 1.0;
uniform float mugre = 0.0;          // polvo y grasa: menos brillo, más pardo
uniform vec3 tinte = vec3(1.0);
uniform float gl = 0.0;             // 1 en opengl3
uniform vec2 tam = vec2(2048.0, 2048.0);
varying vec3 v_t;
varying vec3 v_pm;
varying float v_id;
varying float v_som;

void vertex() {
	v_t = (MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz;
	v_pm = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 c = texture(hebras, UV, -0.6);
	vec2 dx = dFdx(UV) * tam;
	vec2 dy = dFdy(UV) * tam;
	float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))) - 0.6);
	float suelto = step(0.75, UV.x) * step(UV.x, 0.875);
	float a = c.a * COLOR.a * (1.0 + mip * mix(0.22, 0.45, suelto));      // de lejos cada pelo es más fino que un punto: se engorda para que la melena no se vacíe
	float ruido = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (a < 0.30 + 0.34 * ruido) {
		discard;
	}
	float es = mix(smoothstep(COLOR.g + 0.05, COLOR.g - 0.05, c.g), COLOR.g, clamp(mip * 0.16 - 0.1, 0.0, 0.7));      // de lejos el número del pelo se promedia: vale la mezcla
	vec3 col = mix(oscuro * mix(0.55, 1.5, COLOR.b), cana * mix(0.55, 1.15, fract(c.g * 7.3)) * mix(0.7, 1.2, COLOR.b), es);
	col = mix(col, col * vec3(1.0, 0.82, 0.62), mugre);
	float hondo = mix(0.25, 1.0, c.r);
	v_som = COLOR.r * hondo;
	ALBEDO = col * mix(0.22, 1.7, c.b) * tinte;
	AO = v_som;
	AO_LIGHT_AFFECT = 0.0;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;      // la normal es la de la melena, no la de la lámina: igual por los dos lados
	ROUGHNESS = 0.6;
	v_id = c.g;
	// las lámparas de la casa van calculadas (luz.gd): su parte difusa y el brillo a lo largo de la hebra
	vec3 ha;
	float fu;
	vec4 e = gi_luz(v_pm, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), ha, fu);
	IRRADIANCE = e;
	RADIANCE = vec4(0.0, 0.0, 0.0, e.a);
	vec3 lv = (VIEW_MATRIX * vec4(ha, 0.0)).xyz;
	vec3 t = normalize(v_t + NORMAL * 0.0001);
	float th = dot(t, normalize(lv + VIEW));
	float corre = (c.g - 0.5) * 0.40;
	float q = th + 0.07 + corre;
	float r = pow(max(0.0, 1.0 - q * q), 110.0);
	q = th - 0.13 + corre * 1.4;
	float trt = pow(max(0.0, 1.0 - q * q), 26.0);
	EMISSION = e.rgb * e.a * fu * 3.0 * (vec3(0.011) * r * (1.0 - 0.6 * mugre) + (ALBEDO * 0.16 + 0.0012) * trt) * mix(0.4, 1.4, c.g) * smoothstep(-0.15, 0.45, dot(NORMAL, lv)) * v_som * brillo;
}

void light() {
	vec3 t = normalize(v_t + NORMAL * 0.0001);
	float som = v_som;
	float tl = dot(t, LIGHT);
	float nl = dot(NORMAL, LIGHT);
	float env = clamp((nl + 0.45) / 1.45, 0.0, 1.0);
	env *= env;
	float dif = env * mix(1.0, sqrt(max(0.0, 1.0 - tl * tl)), 0.6);
	vec3 h = normalize(LIGHT + VIEW);
	float th = dot(t, h);
	float corre = (v_id - 0.5) * 0.40;
	float a = th + 0.07 + corre;
	float r = pow(max(0.0, 1.0 - a * a), 110.0);
	a = th - 0.13 + corre * 1.4;
	float trt = pow(max(0.0, 1.0 - a * a), 26.0);
	float vis = smoothstep(-0.15, 0.45, nl) * som;
	// a contraluz la luz atraviesa las puntas
	float tras = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 5.0) * som * som * 0.9;
	vec3 al = ALBEDO;
	vec3 luz = al * (dif * som * 0.85 + tras) / PI;
	luz += (vec3(0.011) * r * (1.0 - 0.6 * mugre) + (al * 0.16 + 0.0012) * trt) * mix(0.4, 1.4, v_id) * vis * brillo;
	luz *= ATTENUATION * LIGHT_COLOR;
	// opengl3 (las fotos de prueba) no pasa a sRGB lo que sale de un light() propio y el teléfono sí: aquí se iguala
	SPECULAR_LIGHT += mix(luz, pow(luz, vec3(0.75)) * 0.62, gl);
}
