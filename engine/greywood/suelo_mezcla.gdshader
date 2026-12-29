shader_type spatial;
// Suelo de fuera de Greywood en una sola pieza: el bosque (hojarasca, manchas de barro y de musgo), el claro de la casa
// (hierba muerta con hojas y barro) y los caminos (barro con tierra seca, piedras y hojas en los bordes). Antes eran
// tres mallas puestas una encima de otra, con bordes rectos y duros. La máscara (texturas/mascara_suelo.png, de
// tools/greywood/mascara_suelo.py) guarda la distancia al borde del camino (R) y del claro (G); el borde se tuerce
// con ruido y se mezcla por alturas: en la orilla ganan las piedras, las hojas y las matas, como en un camino de verdad.
// Relieve por paralaje con la capa que manda en cada sitio (se apaga en las transiciones para que no haya costuras).
uniform sampler2D c1 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // hojarasca
uniform sampler2D n1 : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D h1 : filter_linear_mipmap, repeat_enable;
uniform sampler2D a1 : filter_linear_mipmap, repeat_enable;
uniform sampler2D r1 : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform sampler2D c2 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // barro
uniform sampler2D n2 : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D h2 : filter_linear_mipmap, repeat_enable;
uniform sampler2D c3 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // hierba muerta, musgo
uniform sampler2D n3 : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D h3 : filter_linear_mipmap, repeat_enable;
uniform sampler2D c4 : source_color, filter_linear_mipmap_anisotropic, repeat_enable;   // tierra seca con piedras
uniform sampler2D n4 : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D h4 : filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform sampler2D mascara : filter_linear, repeat_disable;
uniform vec4 caja = vec4(-210.0, -85.0, 0.0038461538, 0.0040816327);   // x0, z0, 1/ancho, 1/fondo
uniform float rango_camino = 3.0;   // la máscara R va de −1,5 a +1,5 m
uniform float rango_claro = 8.0;    // la G, de −4 a +4 m
uniform float escala = 0.25;
uniform float escala_camino = 0.3;
uniform vec3 tinte1 : source_color = vec3(1.0);
uniform vec3 tinte2 : source_color = vec3(1.0);
uniform vec3 tinte3 : source_color = vec3(1.0);
uniform vec3 tinte4 : source_color = vec3(1.0);
uniform float relieve = 0.06;
uniform bool con_alturas = false;
uniform float max_pasos = 12.0;
uniform float dist_relieve = 14.0;
uniform float rug_min = 0.88;
uniform float especular = 0.25;
varying vec3 mundo;

void vertex() {
	mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec2 girar(vec2 p, float a) {
	float c = cos(a), s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c)) * p;
}

// coordenadas de cada capa a partir del punto del mundo (x, z)
vec2 uv1(vec2 w) { return w * escala; }
vec2 uv2(vec2 w) { return girar(w * escala_camino * 0.8, 0.6); }
vec2 uv3(vec2 w) { return girar(w * escala * 1.2, 2.3); }
vec2 uv4(vec2 w) { return girar(w * escala_camino * 1.1, 1.4) + vec2(0.37, 0.11); }

float alt_capa(int k, vec2 w) {
	if (k == 2) return texture(h2, uv2(w)).r;
	if (k == 3) return texture(h3, uv3(w)).r;
	return texture(h1, uv1(w)).r;
}

void fragment() {
	vec2 w = mundo.xz;
	// dónde estamos: distancia (m) al borde del camino y del claro, torcida con ruido (nada de líneas paralelas)
	vec2 mk = texture(mascara, (w - caja.xy) * caja.zw).rg;
	float rq1 = texture(ruido, w * 0.21).r - 0.5;
	float rq2 = texture(ruido, w * 0.93 + vec2(0.31, 0.77)).r - 0.5;
	float rq3 = texture(ruido, w * 0.07 + vec2(0.71, 0.13)).r - 0.5;
	float d_cam = (mk.r - 0.5) * rango_camino + rq1 * 0.75 + rq2 * 0.3 + rq3 * 0.5;
	float d_cla = (mk.g - 0.5) * rango_claro + rq1 * 2.2 + rq3 * 3.0 + rq2 * 0.5;
	float zc = smoothstep(-0.45, 0.45, d_cam);
	float zg = smoothstep(-1.8, 1.8, d_cla);
	// relieve con la capa que manda (hojarasca en el bosque, hierba en el claro, barro en el camino)
	vec3 v_mundo = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float dist = length(VERTEX);
	int capa = zc > 0.5 ? 2 : (zg > 0.5 ? 3 : 1);
	float pureza = zc > 0.5 ? (zc - 0.5) * 2.0 : min(abs(zg - 0.5) * 2.0, 1.0 - zc * 2.0);
	pureza = clamp(pureza * 1.6, 0.0, 1.0);
	vec2 wp = w;
#ifndef MOVIL
	if (con_alturas && dist < dist_relieve && v_mundo.y > 0.15 && pureza > 0.02) {
		int pasos = int(mix(max_pasos, 2.0, clamp(dist / dist_relieve, 0.0, 1.0)));
		vec2 delta = -v_mundo.xz / v_mundo.y * relieve * pureza / float(pasos);
		float nivel = 1.0;
		float paso_h = 1.0 / float(pasos);
		vec2 q = w;
		float hq = alt_capa(capa, q);
		for (int i = 0; i < 12; i++) {
			if (i >= pasos || nivel <= hq) break;
			nivel -= paso_h;
			q += delta;
			hq = alt_capa(capa, q);
		}
		vec2 qa = q - delta;
		float ha = alt_capa(capa, qa) - (nivel + paso_h);
		float hb = hq - nivel;
		float t = clamp(hb / max(hb - ha, 0.0001), 0.0, 1.0);
		wp = mix(mix(q, qa, t), w, smoothstep(10.0, 14.0, dist));
	}
#endif
#ifdef MOVIL
	float m1 = texture(ruido, w * 0.011).r;
	float m2 = texture(ruido, w * 0.023 + vec2(0.37, 0.71)).r;
	float m3 = texture(ruido, w * 0.004 + vec2(0.13, 0.29)).r;
	// el color de cada capa hace de altura (lo claro sobresale: hojas, matas y piedras); solo se lee la que puede asomar ahí
	vec3 col1 = vec3(0.0), col2 = vec3(0.0), col3 = vec3(0.0), col4 = vec3(0.0), nor1 = vec3(0.5, 0.5, 1.0), nor2 = nor1, nor3 = nor1, nor4 = nor1;
	float al1 = 0.4, al2 = 0.4, al3 = 0.4, al4 = 0.4;
	vec2 u1a = uv1(wp);
	bool q2 = m1 > 0.4 || m2 > 0.5 || zc > 0.02, q3 = zg > 0.02 || m2 > 0.5, q4 = zc > 0.02 && m1 > 0.36;
	vec2 g1x = dFdx(u1a), g1y = dFdy(u1a);
	{ vec3 t = textureGrad(c1, u1a, g1x, g1y).rgb; col1 = t * tinte1; al1 = clamp(dot(t, vec3(1.1)), 0.0, 1.0); nor1 = textureGrad(n1, u1a, g1x, g1y).rgb; }
	if (q2) { vec2 v = uv2(wp); vec3 t = textureGrad(c2, v, g1x, g1y).rgb; col2 = t * tinte2; al2 = clamp(dot(t, vec3(1.1)), 0.0, 1.0); nor2 = textureGrad(n2, v, g1x, g1y).rgb; }
	if (q3) { vec2 v = uv3(wp); vec3 t = textureGrad(c3, v, g1x, g1y).rgb; col3 = t * tinte3; al3 = clamp(dot(t, vec3(1.1)), 0.0, 1.0); nor3 = textureGrad(n3, v, g1x, g1y).rgb; }
	if (q4) { vec2 v = uv4(wp); vec3 t = textureGrad(c4, v, g1x, g1y).rgb; col4 = t * tinte4; al4 = clamp(dot(t, vec3(1.1)), 0.0, 1.0); nor4 = textureGrad(n4, v, g1x, g1y).rgb; }
#else
	// las cuatro capas
	vec2 u1a = uv1(wp);
	vec2 u1b = girar(wp * escala * 0.61, 1.1) + vec2(0.31, 0.17);
	float mezcla = smoothstep(0.3, 0.7, texture(ruido, w * 0.05).r);
	vec3 col1 = mix(texture(c1, u1a).rgb, texture(c1, u1b).rgb, mezcla) * tinte1;
	vec3 nor1 = mix(texture(n1, u1a).rgb, texture(n1, u1b).rgb, mezcla);
	float al1 = con_alturas ? texture(h1, u1a).r : 0.5;
	vec2 u2 = uv2(wp);
	vec3 col2 = texture(c2, u2).rgb * tinte2;
	vec3 nor2 = texture(n2, u2).rgb;
	float al2 = texture(h2, u2).r;
	vec2 u3 = uv3(wp);
	vec3 col3 = texture(c3, u3).rgb * tinte3;
	vec3 nor3 = texture(n3, u3).rgb;
	float al3 = texture(h3, u3).r;
	vec2 u4 = uv4(wp);
	vec3 col4 = texture(c4, u4).rgb * tinte4;
	vec3 nor4 = texture(n4, u4).rgb;
	float al4 = texture(h4, u4).r;
	float m1 = texture(ruido, w * 0.011).r;
	float m2 = texture(ruido, w * 0.023 + vec2(0.37, 0.71)).r;
	float m3 = texture(ruido, w * 0.004 + vec2(0.13, 0.29)).r;
#endif
	// bosque: hojarasca con manchas de barro y de musgo
	float b2 = smoothstep(0.6, 0.72, m1 + (al2 - al1) * 0.35);
	float b3 = smoothstep(0.68, 0.8, m2 + (al3 - max(al1, al2 * b2)) * 0.35) * (1.0 - b2 * 0.7);
	vec4 wb = vec4((1.0 - b2) * (1.0 - b3), b2 * (1.0 - b3), b3, 0.0);
	// claro: hierba muerta con hojas y algo de barro
	float g1 = smoothstep(0.6, 0.72, m1 + (al1 - al3) * 0.35);
	float g2 = smoothstep(0.7, 0.82, m2 + (al2 - max(al3, al1 * g1)) * 0.35) * (1.0 - g1 * 0.7);
	vec4 wg = vec4(g1 * (1.0 - g2), g2, (1.0 - g1) * (1.0 - g2), 0.0);
	// camino: barro pisado con tierra seca y piedras; hojas en la orilla
	float orilla = 1.0 - smoothstep(0.1, 0.9, abs(zc * 2.0 - 1.0) + zc * 0.6);
	float k4 = smoothstep(0.58, 0.7, m1 + (al4 - al2) * 0.4);
	float k1 = smoothstep(0.75, 0.85, m2 - orilla * 0.35 + (al1 - max(al2, al4 * k4)) * 0.35) * (1.0 - k4 * 0.6);
	vec4 wc = vec4(k1, (1.0 - k4) * (1.0 - k1), 0.0, k4 * (1.0 - k1));
	// la orilla: lo más alto de cada lado gana (matas de hierba, hojas y piedras se meten unas en otras)
	float alt_b = dot(wb, vec4(al1, al2, al3, al4));
	float alt_g = dot(wg, vec4(al1, al2, al3, al4));
	float alt_c = dot(wc, vec4(al1, al2, al3, al4));
	float sg = clamp(zg + (alt_g - alt_b) * 0.6 * (1.0 - abs(zg * 2.0 - 1.0)), 0.0, 1.0);
	vec4 wf = mix(wb, wg, sg);
	float alt_f = mix(alt_b, alt_g, sg);
	float sc = clamp(zc + (alt_c - alt_f) * 0.7 * (1.0 - abs(zc * 2.0 - 1.0)), 0.0, 1.0);
	sc = smoothstep(0.15, 0.85, sc);
	vec4 wt = mix(wf, wc, sc);
	wt /= max(wt.x + wt.y + wt.z + wt.w, 0.0001);
	vec3 col = col1 * wt.x + col2 * wt.y + col3 * wt.z + col4 * wt.w;
	vec3 nor = nor1 * wt.x + nor2 * wt.y + nor3 * wt.z + nor4 * wt.w;
	float alt = al1 * wt.x + al2 * wt.y + al3 * wt.z + al4 * wt.w;
	col *= mix(0.72, 1.12, m3);
	// el borde del camino algo más oscuro y húmedo (el agua se queda en la orilla)
	col *= 1.0 - 0.12 * orilla * sc;
#ifdef MOVIL
	float ao = 1.0;
	float rug = 0.95;
#else
	float ao = con_alturas ? mix(1.0, texture(a1, u1a).r, wt.x) : 1.0;
	float rug = mix(texture(r1, u1a).r, 0.78, 1.0 - wt.x) * mix(0.85, 1.0, m3);
#endif
	col *= mix(0.55, 1.05, smoothstep(0.0, 0.7, alt)) * mix(0.8, 1.0, ao);
	ALBEDO = col;
	NORMAL_MAP = nor;
	NORMAL_MAP_DEPTH = 1.6;
	ROUGHNESS = max(rug, rug_min);
	SPECULAR = especular;
	AO = ao;
	AO_LIGHT_AFFECT = 0.3;
}
