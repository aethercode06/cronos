shader_type spatial;
// Superficie envejecida de Greywood: textura PBR real en triplanar (sin costuras ni UV) + el desgaste que da el
// tiempo: humedad que sube desde el suelo, chorreones de suciedad bajo cornisas y ventanas, goteras desde el techo
// (dentro), musgo en lo que mira hacia arriba y en la parte baja, y manchas grandes que rompen la repetición.
// En los suelos, la cara de abajo es el techo de la planta de abajo: con «usar_techo» lleva yeso con manchas de agua.
render_mode cull_disabled;
#include "res://greywood/luz/gi.gdshaderinc"

uniform sampler2D tex_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_rough : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_ao : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D ruido : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float escala = 2.5;             // metros que ocupa la textura
uniform vec2 estirar = vec2(1.0);       // texturas que no son cuadradas (2:1 → (1, 2))
uniform vec3 tinte : source_color = vec3(1.0);
uniform float relieve = 1.0;
uniform float rugosidad = 1.0;          // multiplica la rugosidad de la textura
uniform float saturacion = 1.0;         // < 1 lleva la textura hacia el gris de la casa
uniform float ao_fuerza = 1.0;          // cuánto cuenta la oclusión (o la altura, si la textura no trae oclusión)
uniform float cavidad = 0.4;            // las grietas y juntas se oscurecen también con la linterna
uniform float suciedad = 0.6;           // manchas grandes y polvo
uniform float humedad = 0.6;            // humedad que sube desde el suelo
uniform float chorreones = 0.6;         // regueros verticales
uniform float musgo = 0.3;              // verdín en lo bajo y en lo que mira hacia arriba
uniform float goteras = 0.0;            // manchas que bajan desde el techo (dentro)
uniform float polvo = 0.0;              // polvo gris en lo que mira hacia arriba (suelos y muebles)
uniform float por_plantas = 0.0;        // 1 = la humedad sale del suelo de cada planta (dentro); 0 = del terreno
uniform vec3 color_musgo : source_color = vec3(0.16, 0.2, 0.12);
uniform vec3 color_mugre : source_color = vec3(0.07, 0.065, 0.06);
uniform vec3 color_polvo : source_color = vec3(0.4, 0.39, 0.37);
// pintura vieja: la parte lisa de la textura (gris, sin color) se repinta de «color_pintura» conservando sus
// manchas y pinceladas; lo que tiene color (los desconchones de la textura: ladrillo, yeso viejo) queda como
// «lo de debajo», teñido de «color_fondo». «desconchado» añade más saltados por ruido y «desvaido» aclara y
// agrisa la pintura a manchas, como la que ha pasado muchos años al sol y la lluvia.
uniform bool pintado = false;
uniform vec3 color_pintura : source_color = vec3(0.17, 0.22, 0.32);
uniform vec3 color_fondo : source_color = vec3(0.45, 0.42, 0.38);
uniform float desconchado = 0.0;
uniform float desvaido = 0.3;
// techo (cara de abajo de los suelos)
uniform bool usar_techo = false;
uniform sampler2D techo_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D techo_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 techo_tinte : source_color = vec3(0.55, 0.54, 0.51);
uniform float techo_escala = 2.6;
// mapa de la casa (tools/greywood/paredes.py): en suelos y techos, junto a las paredes y alrededor de los muebles más
// oscuro y con más polvo y mugre (oclusión ambiental)
uniform bool usar_mapa = false;
uniform sampler2D mapa : filter_linear, repeat_disable;
uniform vec4 planta_o[5];
uniform float mapa_n = 400.0;
uniform float mapa_px = 0.1;

varying vec3 p_mundo;
varying vec3 n_mundo;

void vertex() {
	p_mundo = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n_mundo = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 pesos(vec3 n) {
	vec3 w = pow(abs(n), vec3(6.0));
	return w / max(w.x + w.y + w.z, 1e-4);
}

float suelo_de(float y) {
	if (por_plantas < 0.5) return 0.0;
	if (y < -3.2) return -8.0;
	if (y < 0.6) return -2.6;
	if (y < 4.3) return 0.8;
	if (y < 7.8) return 4.4;
	return 7.9;
}

float gris(vec3 c) {
	return dot(c, vec3(0.299, 0.587, 0.114));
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

void fragment() {
	vec3 p = p_mundo / escala;
	vec3 n = normalize(n_mundo);
	if (!FRONT_FACING) n = -n;
	vec3 w = pesos(n);
#ifdef MOVIL
	// casi todo son caras rectas: una sola proyección; la segunda, solo en lo redondo
	w = max(w - vec3(0.22), vec3(0.0));
	w /= max(w.x + w.y + w.z, 1e-4);
#endif
	bool techo = usar_techo && n.y < -0.5;
	vec2 uvx = p.zy * estirar;
	vec2 uvy = techo ? p_mundo.xz / techo_escala : p.xz * estirar;
	vec2 uvz = p.xy * estirar;
	// color, rugosidad y oclusión
	vec3 col = vec3(0.0);
	float rgh = 0.0;
	float ao = 0.0;
	vec3 tnx = vec3(0.0, 0.0, 1.0), tny = vec3(0.0, 0.0, 1.0), tnz = vec3(0.0, 0.0, 1.0);
	if (w.x > 0.01) {
		col += texture(tex_color, uvx).rgb * w.x;
		rgh += texture(tex_rough, uvx).r * w.x;
		ao += texture(tex_ao, uvx).r * w.x;
		tnx = texture(tex_normal, uvx).rgb * 2.0 - 1.0;
	}
	if (w.y > 0.01) {
		if (techo) {
			col += texture(techo_color, uvy).rgb * techo_tinte / max(tinte, vec3(0.05)) * w.y;
			rgh += 0.95 * w.y;
			ao += 1.0 * w.y;
			tny = texture(techo_normal, uvy).rgb * 2.0 - 1.0;
		} else {
			col += texture(tex_color, uvy).rgb * w.y;
			rgh += texture(tex_rough, uvy).r * w.y;
			ao += texture(tex_ao, uvy).r * w.y;
			tny = texture(tex_normal, uvy).rgb * 2.0 - 1.0;
		}
	}
	if (w.z > 0.01) {
		col += texture(tex_color, uvz).rgb * w.z;
		rgh += texture(tex_rough, uvz).r * w.z;
		ao += texture(tex_ao, uvz).r * w.z;
		tnz = texture(tex_normal, uvz).rgb * 2.0 - 1.0;
	}
	ao = mix(1.0, ao, ao_fuerza);
	// relieve en triplanar (mezcla «whiteout»): cada normal de la textura se lleva a su plano del mundo
	tnx.xy *= relieve; tny.xy *= relieve; tnz.xy *= relieve;
	vec3 nx = vec3(tnx.xy + n.zy, abs(tnx.z) * n.x);
	vec3 ny = vec3(tny.xy + n.xz, abs(tny.z) * n.y);
	vec3 nz = vec3(tnz.xy + n.xy, abs(tnz.z) * n.z);
	vec3 nw = normalize(nx.zyx * w.x + ny.xzy * w.y + nz.xyz * w.z);

	// desgaste
	float vertical = 1.0 - abs(n.y);
	vec2 q = vec2(p_mundo.x + p_mundo.z, p_mundo.y);
	float grande = texture(ruido, (p_mundo.xz + p_mundo.y * 0.37) * 0.045).r;
	float medio = texture(ruido, vec2(p_mundo.x * 0.21 + p_mundo.z * 0.17, p_mundo.y * 0.21 + p_mundo.z * 0.05)).r;
	float fino = texture(ruido, q * 0.9 + p_mundo.zx * 0.3).r;
	float chor = 0.0;
	float got = 0.0;
	// manchas grandes y polvo: rompen la repetición de la textura
	float mancha = smoothstep(0.42, 0.85, grande * 0.7 + medio * 0.45) * suciedad;
	// humedad desde el suelo (franja irregular), solo en paredes
	float h = p_mundo.y - suelo_de(p_mundo.y);
	float borde = 0.55 + medio * 1.1;
	float hum = (1.0 - smoothstep(borde * 0.6, borde, h)) * humedad * (0.65 + fino * 0.5) * smoothstep(0.3, 0.8, vertical);
	// regueros: hilos finos que bajan desde lo alto de cada planta (bajo cornisas, alféizares y techos), en grupos
	// y de largo distinto; alrededor, un cerco de agua más ancho y suave
	if (vertical > 0.3 && (chorreones + goteras * por_plantas) > 0.01) {      // (en suelos y techos no hay regueros: cinco lecturas menos)
	float cx = p_mundo.x + p_mundo.z;
	float desde_arriba = por_plantas > 0.5 ? (suelo_de(p_mundo.y) + 3.4 - p_mundo.y) : (3.55 - mod(p_mundo.y - 0.8, 3.55));
	float largo = 0.35 + texture(ruido, vec2(cx * 0.83, 0.71)).r * 2.6;
	float caida = 1.0 - smoothstep(largo * 0.25, largo, desde_arriba + fino * 0.25);
	float hilo = smoothstep(0.66, 0.95, texture(ruido, vec2(cx * 2.3, p_mundo.y * 0.045)).r);
	hilo *= 0.35 + 0.65 * texture(ruido, vec2(cx * 1.37, 0.13)).r;
	float grupo = smoothstep(0.42, 0.72, texture(ruido, vec2(cx * 0.11, 0.37)).r);
	float lavado = caida * grupo * smoothstep(0.35, 0.75, medio) * vertical;
	float reguero = hilo * caida * grupo * vertical;
	chor = (reguero * 0.8 + lavado * 0.35) * chorreones;
	got = (reguero * 0.9 + lavado * 0.45) * goteras * step(0.5, por_plantas);
	}
	// manchas de agua en el techo: cercos marrones
	float cerco = 0.0;
	float cerco_borde = 0.0;
	if (techo) {
		// manchas de agua del techo: dentro amarillentas y con el borde (la marca de hasta dónde llegó el agua) marrón
		float g = grande * 0.75 + medio * 0.3 + fino * 0.06;
		cerco = smoothstep(0.7, 0.74, g) * (0.4 + goteras * 0.6);
		cerco_borde = (smoothstep(0.69, 0.71, g) - smoothstep(0.715, 0.735, g)) * (0.5 + goteras * 0.5);
	}
	// musgo: en lo que mira hacia arriba, en lo bajo y en las grietas (oclusión)
	float verd = musgo * clamp(smoothstep(0.35, 0.9, n.y) * 0.9 + (1.0 - smoothstep(0.0, 0.9, h)) * 0.6 * (1.0 - por_plantas) * vertical + (1.0 - ao) * 0.5, 0.0, 1.0);
	verd *= smoothstep(0.35, 0.75, medio * 0.6 + fino * 0.5);

	if (pintado) {
		float croma = max(max(col.r, col.g), col.b) - min(min(col.r, col.g), col.b);
		float pint = 1.0 - smoothstep(0.035, 0.075, croma);
		float extra = smoothstep(0.64, 0.72, medio * 0.5 + fino * 0.4 + grande * 0.3) * desconchado;
		pint *= 1.0 - extra;
		float lum = gris(col);
		vec3 pintura = color_pintura * clamp(lum / 0.6, 0.55, 1.35);
		float sol = desvaido * smoothstep(0.3, 0.85, grande * 0.8 + fino * 0.3);
		pintura = mix(pintura, mix(vec3(gris(pintura)), pintura, 0.5) * 1.45 + vec3(0.02), sol);
		vec3 fondo = mix(vec3(lum), col, 0.5) * color_fondo * 2.0;
		// borde del desconchón algo más oscuro (la pintura levantada hace sombra)
		float borde = pint * (1.0 - pint) * 4.0;
		col = mix(fondo, pintura, pint) * (1.0 - borde * 0.12);
	}
	vec3 c = mix(vec3(gris(col)), col, saturacion) * tinte;
	c *= mix(1.0, ao, cavidad);
	c *= 0.86 + grande * 0.28;
	c = mix(c, c * 0.55 + color_mugre * 0.45, clamp(mancha * (techo ? 0.3 : 0.75), 0.0, 1.0));
	c = mix(c, c * 0.42, clamp(hum, 0.0, 1.0));
	c = mix(c, color_mugre, clamp(chor * 0.7 + got * 0.8, 0.0, 1.0));
	c = mix(c, c * vec3(0.82, 0.7, 0.5), clamp(cerco, 0.0, 1.0));
	c = mix(c, c * vec3(0.38, 0.28, 0.17), clamp(cerco_borde, 0.0, 1.0));
	c = mix(c, color_musgo * (0.7 + fino * 0.6), clamp(verd, 0.0, 1.0));
	float pv = polvo * smoothstep(0.5, 0.95, n.y) * (0.45 + 0.55 * smoothstep(0.3, 0.8, medio * 0.7 + fino * 0.4));
	c = mix(c, color_polvo * (0.85 + fino * 0.3), clamp(pv, 0.0, 0.85));
	float ao_mapa = 1.0;
	if (usar_mapa && abs(n.y) > 0.5) {
		// en el techo (cara de abajo del suelo de arriba) se mira la planta de abajo
		int lv = planta(p_mundo.y + (n.y < 0.0 ? -0.3 : 0.05));
		vec4 m = mapa_en(p_mundo.xz, lv);
		float junto_pared = 1.0 - smoothstep(0.0, 0.6, m.r * 2.55);
		float junto_mueble = (1.0 - smoothstep(0.0, 0.45, m.g * 2.55)) * step(0.0, n.y);
		float borde = clamp(junto_pared + junto_mueble * 0.8, 0.0, 1.0);
		// suelo: polvo y mugre pegados a las paredes y a los pies de los muebles; techo: hollín junto a las paredes
		float sucio = borde * (0.55 + fino * 0.5);
		if (n.y > 0.0) {
			c = mix(c, c * 0.5 + color_polvo * 0.18, clamp(sucio * 0.7, 0.0, 0.85));
		} else {
			c = mix(c, c * 0.55 + color_mugre * 0.3, clamp(sucio * 0.6, 0.0, 0.8));
		}
		ao_mapa = 1.0 - clamp(junto_pared * 0.5 + junto_mueble * 0.55, 0.0, 0.8);
	}
	ALBEDO = c;
	ROUGHNESS = clamp(rgh * rugosidad - hum * 0.3 + verd * 0.1 + pv * 0.4, 0.22, 1.0);
	AO = ao * ao_mapa;
	AO_LIGHT_AFFECT = usar_mapa ? 0.45 : 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	// la luz calculada de la casa
	vec3 gi_ha;
	float gi_fu;
	vec4 gi_e = gi_luz(p_mundo, nw, gi_ha, gi_fu);
	IRRADIANCE = gi_e;
	RADIANCE = vec4(gi_e.rgb * 0.5, gi_e.a);
	EMISSION += gi_brillo(gi_e.rgb, gi_ha, gi_fu, nw, normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz), ROUGHNESS) * 0.03 * gi_e.a;
}
