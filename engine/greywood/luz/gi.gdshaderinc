// La luz calculada de la casa (luz.gd): de cada punto, cuánta luz le llega y desde dónde. Va en IRRADIANCE, así que el motor la multiplica por
// el color y por la oclusión como hace con la del cielo; `a` = cuánto está dentro de la casa (fuera manda el cielo).
#include "res://greywood/luz/gi_medidas.gdshaderinc"
global uniform sampler2D gi_atlas : filter_linear, repeat_disable;
global uniform vec4 gi_cuerpo0;      // los que tapan la luz: Damian y la madre (pies y radio)
global uniform vec4 gi_cuerpo1;
global uniform float gi_k;

float gi_tapa(vec4 c, vec3 p, vec3 l) {      // la sombra blanda de un cuerpo de pie: lo que tapa hacia donde viene la luz
	if (c.w <= 0.0) return 1.0;
	vec3 d = c.xyz + vec3(0.0, 0.95, 0.0) - p;
	if (dot(d, d) > 16.0) return 1.0;
	// el punto del eje del cuerpo más cercano al rayo
	vec2 lh = l.xz;
	float t = clamp(dot(d.xz, lh) / max(dot(lh, lh), 0.05), 0.0, 4.0);
	vec3 q = p + l * t;
	float dy = max(0.0, abs(q.y - c.y - 0.92) - 0.92);
	float r = length(vec2(length(q.xz - c.xz), dy));
	float an = c.w + t * 0.22;
	float k = smoothstep(an * 0.25, an * 1.5, r);
	// y el contacto: pegado a los pies, oscuro venga de donde venga
	float cp = smoothstep(0.05, c.w * 1.7, length(p - c.xyz));
	return mix(0.25, 1.0, k) * mix(0.45, 1.0, cp);
}

vec4 gi_luz(vec3 p, vec3 n, out vec3 hacia, out float fuerza) {
	vec3 q = p + n * vec3(0.17, 0.2, 0.17);
	int k = q.y < -3.6 ? 0 : (q.y < 0.7 ? 1 : (q.y < 4.38 ? 2 : (q.y < 7.88 ? 3 : 4)));
	vec4 o = gi_o(k), m = gi_n(k);
	vec2 g = (q.xz - o.xz) * (1.0 / GI_PASO);
	hacia = vec3(0.0, 1.0, 0.0);
	fuerza = 0.0;
	if (g.x < 0.6 || g.y < 0.6 || g.x > m.x - 0.6 || g.y > m.y - 0.6) return vec4(0.0);
	float y = clamp((q.y - o.y) / o.w - 0.5, 0.0, m.w - 1.001);
	float y0 = floor(y), fy = y - y0;
	vec2 a = vec2(y0 * m.x + g.x, m.z + g.y) * (1.0 / GI_TAM);
	vec4 c = textureLod(gi_atlas, a, 0.0);
	vec3 j = textureLod(gi_atlas, a + vec2(0.0, 0.5), 0.0).rgb;
	if (fy > 0.02) {      // (los suelos caen justo en una capa: ahí, la mitad de lecturas)
		a.x += m.x * (1.0 / GI_TAM.x);
		c = mix(c, textureLod(gi_atlas, a, 0.0), fy);
		j = mix(j, textureLod(gi_atlas, a + vec2(0.0, 0.5), 0.0).rgb, fy);
	}
	float lj = max(length(j), 1e-6);
	float dir = min(lj / max(dot(c.rgb, vec3(0.3, 0.59, 0.11)), 1e-5), 1.0);
	hacia = j * (-1.0 / lj);
	fuerza = dir;
	// cuanto más dirigida viene, más se nota hacia dónde mira la cara
	float co = dot(hacia, n);
	float e = 0.25 * (1.0 - dir) * (1.0 + dir * co) + dir * mix(0.25 * (1.0 + co) , max(co, 0.0), dir);
	if (gi_cuerpo0.w > 0.0) e *= gi_tapa(gi_cuerpo0, p, hacia);
	if (gi_cuerpo1.w > 0.0) e *= gi_tapa(gi_cuerpo1, p, hacia);
	return vec4(c.rgb * (e * gi_k), clamp(c.a, 0.0, 1.0));
}

// El brillo que deja esa luz en lo pulido (barniz, azulejo, latón).
vec3 gi_brillo(vec3 e, vec3 hacia, float dir, vec3 n, vec3 v, float rug) {
	if (dot(n, hacia) <= 0.0) return vec3(0.0);
	vec3 h = normalize(hacia + v);
	float a = max(rug * rug, 0.06);
	float nh = max(dot(n, h), 0.0);
	float d = nh * nh * (a * a - 1.0) + 1.0;
	return e * (min(a * a / (d * d), 24.0) * dir * dir);
}
