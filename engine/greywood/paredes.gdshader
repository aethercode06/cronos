shader_type spatial;
// Paredes de dentro de Greywood. Cada cara de muro lleva el acabado de la sala que tiene delante (lo dice el mapa de la
// casa, tools/greywood/paredes.py): papel pintado viejo, azulejo hasta media altura, yeso, ladrillo u hormigón.
// Encima, lo que hacen los años: el papel se despega por las juntas y por arriba y deja ver el yeso, manchas de agua
// que bajan del techo con su cerco marrón, moho negro en los rincones, mugre junto al suelo, hollín bajo el techo,
// y los rincones y lo que queda detrás de los muebles más oscuros (oclusión ambiental sacada del mapa).
render_mode cull_disabled;
#include "res://greywood/luz/gi.gdshaderinc"

uniform sampler2DArray capas_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray capas_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mapa : filter_linear, repeat_disable;
uniform sampler2D ruido : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 trat_a[24];     // capa de arriba, capa de abajo (-1: ninguna), corte (m sobre el suelo), desgaste
uniform vec4 trat_b[24];     // tinte de arriba (rgb), metros por repetición
uniform vec4 trat_c[24];     // tinte de abajo (rgb), metros por repetición
uniform vec4 trat_d[24];     // relieve de arriba, relieve de abajo
uniform vec4 planta_o[5];    // x0, z0 del cuadro de cada planta en el mapa, suelo (y), techo (m sobre el suelo)
uniform float mapa_n = 400.0;
uniform float mapa_px = 0.1;
uniform float capa_yeso = 12.0;
uniform float relieve = 1.0;
uniform float suciedad = 1.0;
uniform float humedad = 0.6;
uniform float goteras = 0.7;
uniform float moho = 0.7;
uniform float oscuro_rincon = 0.6;
uniform vec3 color_mugre : source_color = vec3(0.06, 0.05, 0.04);
uniform vec3 color_agua : source_color = vec3(0.32, 0.22, 0.12);
uniform vec3 color_moho : source_color = vec3(0.035, 0.045, 0.03);
// la entidad: manchas negras como venas que salen de unos puntos (GwEntidad las hace crecer)
uniform vec4 focos[8];       // x, y, z, radio
uniform int n_focos = 0;
uniform float podredumbre = 0.0;
uniform float pulso = 0.0;

varying vec3 p_mundo;
varying vec3 n_mundo;

void vertex() {
	p_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

int planta(float y) {
	if (y < -3.2) return 0;
	if (y < 0.6) return 1;
	if (y < 4.3) return 2;
	if (y < 7.8) return 3;
	return 4;
}

vec4 mapa_en(vec2 xz, int lv) {
	vec2 px = (xz - planta_o[lv].xy) / mapa_px;
	px = clamp(px, vec2(0.5), vec2(mapa_n - 0.5));
	px.x += float(lv) * mapa_n;
	return texture(mapa, px / vec2(mapa_n * 5.0, mapa_n));
}

int acabado_en(vec2 xz, int lv) {
	ivec2 t = ivec2(floor((xz - planta_o[lv].xy) / mapa_px));
	t = clamp(t, ivec2(0), ivec2(int(mapa_n) - 1));
	t.x += lv * int(mapa_n);
	return int(texelFetch(mapa, t, 0).b * 255.0 + 0.5);
}

vec3 normal_de(float capa_n, vec2 uv) {
	vec2 nn = texture(capas_normal, vec3(uv, capa_n)).rg * 2.0 - 1.0;
	return vec3(nn, sqrt(max(1.0 - dot(nn, nn), 0.0)));
}

float gris(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
}

void fragment() {
	vec3 n = normalize(n_mundo);
	if (!FRONT_FACING) n = -n;
	int lv = planta(p_mundo.y);
	vec4 po = planta_o[lv];
	float h = p_mundo.y - po.z;
	float techo = po.w;
	bool pared = abs(n.y) < 0.5;
	vec2 nxz = normalize(n.xz + vec2(1e-5, 0.0));
	// la sala que tiene delante la cara (en los cantos de puertas y ventanas cae dentro del muro: yeso)
	int t = pared ? acabado_en(p_mundo.xz + nxz * 0.16, lv) : 0;
	t = clamp(t, 0, 23);
	vec4 ta = trat_a[t];
	vec4 tb = trat_b[t];
	vec4 tc = trat_c[t];
	vec4 td = trat_d[t];
	vec2 tang = vec2(nxz.y, -nxz.x);   // hacia la derecha de quien mira la pared
	float u = pared ? dot(p_mundo.xz, tang) : p_mundo.x;
	float v = pared ? -h : p_mundo.z;
	bool abajo = ta.y >= 0.0 && h < ta.z;
	float esc = abajo ? tc.w : tb.w;
	float capa = abajo ? ta.y : ta.x;
	float capa_n = abajo ? td.y : td.x;
	vec2 uv = vec2(u, v) / esc;
	vec3 col = texture(capas_color, vec3(uv, capa)).rgb * (abajo ? tc.rgb : tb.rgb);
	vec3 tn = normal_de(capa_n, uv);
	float rgh = abajo ? 0.38 : 0.88;
	float desg = ta.w;

	// ruido a varias escalas (sobre la pared: u y la altura)
	vec2 q = vec2(u, p_mundo.y);
	float grande = texture(ruido, q * 0.09 + vec2(float(lv) * 0.37, 0.0)).r;
	float medio = texture(ruido, q * 0.31 + vec2(0.13, 0.71)).r;
	float fino = texture(ruido, q * 1.7 + vec2(0.5, 0.2)).r;
#ifdef MOVIL
	float muy_fino = fract(fino * 3.7 + medio * 2.3) * 0.55 + 0.22;
#else
	float muy_fino = texture(ruido, q * 6.3).r;
#endif

	// el papel se despega: por las juntas de los rollos (cada 53 cm), más arriba y abajo, a trozos
	bool papel = !abajo && capa < 12.0;
	float despegado = 0.0;
	float borde_papel = 0.0;
	if (papel && pared) {
		float junta = abs(fract(u / 0.53) - 0.5) * 0.53;            // distancia a la junta más cercana (m)
		float cerca_junta = 1.0 - smoothstep(0.0, 0.07, abs(junta - 0.265));
		// trozos grandes (ruido grande y medio) con el borde roto (fino); más cerca del techo, abajo y en las juntas
		float sesgo = 0.22 * smoothstep(techo - 1.2, techo - 0.1, h) + 0.08 * (1.0 - smoothstep(0.1, 0.6, h)) + 0.16 * cerca_junta;
		float m = grande * 0.55 + medio * 0.35 + fino * 0.12 + sesgo * desg;
		float umbral = 0.8 - desg * 0.12;
		despegado = smoothstep(umbral, umbral + 0.02, m);
		borde_papel = smoothstep(umbral - 0.025, umbral, m) * (1.0 - despegado);
		// la junta misma: una línea fina algo más oscura
		col *= 1.0 - (1.0 - smoothstep(0.0, 0.004, abs(junta - 0.265))) * 0.25;
	}
	if (despegado > 0.0) {
		vec3 yeso = texture(capas_color, vec3(uv * 0.7, capa_yeso)).rgb * vec3(0.62, 0.57, 0.48);
		col = mix(col, yeso, despegado);
		tn = normalize(mix(tn, normal_de(1.0, uv * 0.7) * vec3(1.5, 1.5, 1.0), despegado));
		rgh = mix(rgh, 0.95, despegado);
	}
	// el borde del papel levantado: claro arriba (la luz lo coge) y una sombra fina debajo
	col = mix(col, col * 1.35 + vec3(0.04, 0.035, 0.02), borde_papel * 0.6);

	// azulejos: alguno que falta (se ve el cemento) y las juntas negras de mugre
	if (abajo && ta.y == 13.0) {
		vec2 celda = floor(uv * 8.0);
		float falta = step(0.93, texture(ruido, celda * 0.137).r) * step(0.4, desg);
		col = mix(col, vec3(0.2, 0.19, 0.17), falta * 0.9);
		rgh = mix(rgh, 0.95, falta);
		// la tapa del azulejo: una línea oscura donde acaba
		col *= 1.0 - (1.0 - smoothstep(0.0, 0.025, abs(h - ta.z))) * 0.55;
	}

	// manchas de agua que bajan del techo: cerco marrón con el borde más oscuro
	float cx = u;
	float lengua = 0.0;
	float zona_agua = smoothstep(0.35, 0.65, texture(ruido, vec2(cx * 0.051, 0.77)).r) * goteras;      // media casa no tiene ninguna: ahí, dos lecturas menos
	if (zona_agua > 0.005 && pared) {
	float largo = 0.6 + texture(ruido, vec2(cx * 0.21, 0.31)).r * 2.4;
	float desde_arriba = techo - h;
	float forma = texture(ruido, vec2(cx * 0.37, h * 0.12)).r * 0.7 + medio * 0.3;
	lengua = (1.0 - smoothstep(largo * 0.4, largo, desde_arriba + fino * 0.3)) * smoothstep(0.42, 0.7, forma);
	lengua *= zona_agua;
	}
	float cerco = lengua * (1.0 - smoothstep(0.0, 0.18, lengua)) * 4.0;
	col = mix(col, col * color_agua * 2.2, clamp(lengua * 0.55, 0.0, 1.0));
	col = mix(col, color_agua * 0.45, clamp(cerco * 0.35, 0.0, 1.0) * step(0.01, lengua));

	// el mapa: rincones (otra pared cerca), muebles delante de la pared, el suelo y el techo
	vec4 m0 = mapa_en(p_mundo.xz + nxz * 0.32, lv);
	float d_rincon = m0.r * 2.55;
	float esquina = pared ? 1.0 - smoothstep(0.03, 0.32, d_rincon) : 0.0;
	float d_mueble = m0.g * 2.55;
	float alto_mueble = m0.a * 2.55;
	float tras_mueble = pared ? (1.0 - smoothstep(0.05, 0.45, d_mueble)) * (1.0 - smoothstep(alto_mueble - 0.1, alto_mueble + 0.35, h)) : 0.0;
	float pie = 1.0 - smoothstep(0.0, 0.45, h);
	float bajo_techo = smoothstep(techo - 0.6, techo, h);

	// mugre: abajo (zócalo de suciedad), en los rincones, hollín bajo el techo, manchas grandes
	float mugre = pie * (0.55 + fino * 0.4) + esquina * 0.5 + bajo_techo * 0.35 + tras_mueble * 0.3;
	mugre += smoothstep(0.5, 0.85, grande * 0.7 + medio * 0.4) * 0.45;
	mugre *= suciedad;
	col = mix(col, col * 0.45 + color_mugre * 0.3, clamp(mugre * 0.75, 0.0, 0.9));
	// humedad que sube del suelo
	float borde_h = 0.4 + medio * 0.9;
	float hum = (1.0 - smoothstep(borde_h * 0.5, borde_h, h)) * humedad * (0.6 + fino * 0.5);
	col = mix(col, col * 0.5, clamp(hum, 0.0, 1.0));
	// moho negro en los rincones y junto al suelo y al techo, a puntitos
	float zona_moho = clamp(esquina * 1.1 + pie * 0.5 + bajo_techo * 0.6 + lengua * 0.4, 0.0, 1.0);
	float moteado = smoothstep(0.55, 0.8, fino * 0.6 + muy_fino * 0.5);
	float mh = zona_moho * moteado * moho * (0.5 + desg * 0.7);
	col = mix(col, color_moho, clamp(mh, 0.0, 0.92));
	rgh = clamp(rgh - hum * 0.25 + mh * 0.05, 0.25, 1.0);

	// la entidad: venas negras que salen de los focos, con un latido rojo muy oscuro
	float pod = 0.0;
	for (int i = 0; i < n_focos; i++) {
		vec4 f = focos[i];
		float d = distance(p_mundo, f.xyz) / max(f.w, 0.01);
		if (d > 1.3) continue;
		float vena = 1.0 - abs(texture(ruido, q * 0.9 + vec2(float(i) * 0.3, 0.0)).r * 2.0 - 1.0);
		vena = pow(vena, 6.0);
		float mancha = 1.0 - smoothstep(0.25, 1.0, d + (medio - 0.5) * 0.5);
		pod = max(pod, max(mancha * 0.85 * smoothstep(0.0, 0.6, 1.0 - d), vena * (1.0 - smoothstep(0.4, 1.15, d))));
	}
	pod *= podredumbre;
	col = mix(col, vec3(0.012, 0.008, 0.008), clamp(pod, 0.0, 0.95));
	rgh = mix(rgh, 0.3, clamp(pod, 0.0, 1.0));   // brilla como algo húmedo

	ALBEDO = col;
	ROUGHNESS = rgh;
	float ao = 1.0 - clamp(esquina * oscuro_rincon + pie * 0.35 + bajo_techo * 0.25 + tras_mueble * 0.55, 0.0, 0.85);
	AO = ao;
	AO_LIGHT_AFFECT = 0.45;
	EMISSION = vec3(0.035, 0.0, 0.0) * pod * pulso;
	// relieve: el de la textura llevado a la pared (derecha, arriba, fuera)
	vec3 T = pared ? vec3(tang.x, 0.0, tang.y) : vec3(1.0, 0.0, 0.0);
	vec3 B = pared ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, -1.0);
	tn.xy *= relieve;
	vec3 nw = normalize(T * tn.x + B * tn.y + n * max(tn.z, 0.05));
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	// la luz calculada de la casa
	vec3 gi_ha;
	float gi_fu;
	vec4 gi_e = gi_luz(p_mundo, nw, gi_ha, gi_fu);
	IRRADIANCE = gi_e;
	RADIANCE = vec4(gi_e.rgb * 0.5, gi_e.a);
	EMISSION += gi_brillo(gi_e.rgb, gi_ha, gi_fu, nw, normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), ROUGHNESS) * 0.03 * gi_e.a;
}
