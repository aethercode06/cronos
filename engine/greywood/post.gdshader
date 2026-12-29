shader_type canvas_item;
// Acabado de imagen de GREYWOOD (dic 2026). Sustituye al de Zarek.
// OJO: con HDR 2D (Vulkan, el teléfono) screen_tex viene en LINEAL; en opengl3 (las fotos de prueba), en sRGB. El filtro de
// antes hacía sus cuentas como si siempre fuera sRGB: su contraste restaba 0,054 en lineal y en el teléfono todo lo que
// quedaba por debajo de 64 de 255 salía negro («mucho contraste, las cosas no se ven, la linterna no alumbra»). Aquí
// todo se hace en sRGB y al final se devuelve al formato que toca («lineal» lo pone greywood.gd).
// - Nitidez: en el teléfono la escena se dibuja a menos resolución y se estira; esto recupera los bordes.
// - Tono: levanta la penumbra (se adivinan las formas) sin tocar el negro ni quemar lo claro.
// - Color: sombras frías, luces cálidas, algo apagado; viñeta suave, grano fino (de paso evita bandas en lo oscuro).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform bool lineal = false;
uniform float saturacion = 0.8;
uniform float rojo_vivo : hint_range(0.0, 1.0) = 0.8;
uniform float vineta = 0.3;
uniform float grano = 0.022;
uniform float aberracion = 0.0006;
uniform float contraste = 1.0;
uniform float penumbra = 0.16;
uniform float nitidez = 0.55;
uniform vec3 tinte_sombras = vec3(0.9, 0.98, 1.08);
uniform vec3 tinte_medios = vec3(1.0, 1.0, 0.97);
uniform vec3 tinte_luces = vec3(1.02, 1.0, 0.95);
uniform vec3 velo = vec3(0.0);
uniform float brillo = 1.0;
uniform float drena : hint_range(0.0, 1.0) = 0.0;      // ella a la vista: se va el color, menos lo rojo (panico.gd)
uniform float miedo : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec3 a_srgb(vec3 c) { return mix(c * 12.92, 1.055 * pow(max(c, vec3(1e-6)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c)); }
vec3 a_lineal(vec3 c) { return mix(c / 12.92, pow((max(c, vec3(0.0)) + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }
bool mal(vec3 c) { return any(isnan(c)) || any(isinf(c)) || !(c.r + c.g + c.b < 1e4); }
vec3 lee(vec2 uv) {
	vec3 c = texture(screen_tex, uv).rgb;
	if (mal(c)) c = vec3(0.0);
	c = clamp(c, vec3(0.0), vec3(1.0));
	return lineal ? a_srgb(c) : c;
}
// casi sRGB, sin potencias: para comparar con los vecinos (cuatro por punto de la pantalla entera) sobra
vec3 lee_r(vec2 uv) {
	vec3 c = clamp(texture(screen_tex, uv).rgb, vec3(0.0), vec3(1.0));
	return lineal ? sqrt(c) * 1.03 - 0.03 * c : c;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r2 = dot(c, c);
	vec2 px = SCREEN_PIXEL_SIZE * 1.3;
	vec3 col = lee(uv);
	bool negro = col.r + col.g + col.b < 0.0008;
	vec2 off = c * (aberracion + miedo * 0.005) * r2 * 4.0;
#ifndef MOVIL
	if (r2 > 0.06 && !negro) {
		col.r = lee(uv + off).r;
		col.b = lee(uv - off).b;
	}
#endif
	// un brillo que se sale de escala (metal o loza muy cerca de la linterna) deja en el teléfono un cuadrito negro: un punto
	// negro del todo rodeado de imagen clara toma el color de lo que tiene alrededor
	if (negro) {
		vec3 s = vec3(0.0);
		float k = 0.0;
		float claro = 0.0;
		for (int i = 0; i < 8; i++) {
			float an = float(i) * 0.7854;
			vec3 v = lee(uv + vec2(cos(an), sin(an)) * SCREEN_PIXEL_SIZE * (i % 2 == 0 ? 7.0 : 14.0));
			float lv = v.r + v.g + v.b;
			if (lv > 0.03) { s += v; k += 1.0; }
			claro = max(claro, lv);
		}
		if (k > 6.5) col = s / k;
	}
	// nitidez que no pasa de los vecinos (sin halos)
#ifdef MOVIL
	vec3 a = lee_r(uv + vec2(px.x, 0.0)), b = lee_r(uv - vec2(px.x, 0.0)), d = lee_r(uv + vec2(0.0, px.y)), e = lee_r(uv - vec2(0.0, px.y));
	vec3 yo = lee_r(uv);
	vec3 mn = min(yo, min(min(a, b), min(d, e))), mx = max(yo, max(max(a, b), max(d, e)));
	col += clamp((yo - (a + b + d + e) * 0.25) * nitidez, mn - 0.02 - yo, mx + 0.02 - yo);
#else
	vec3 a = lee(uv + vec2(px.x, 0.0)), b = lee(uv - vec2(px.x, 0.0)), d = lee(uv + vec2(0.0, px.y)), e = lee(uv - vec2(0.0, px.y));
	vec3 mn = min(col, min(min(a, b), min(d, e))), mx = max(col, max(max(a, b), max(d, e)));
	col = clamp(col + (col - (a + b + d + e) * 0.25) * nitidez, mn - 0.02, mx + 0.02);
#endif
	col = max(col, vec3(0.0));
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	// penumbra: sube lo oscuro (máximo hacia 0,12) y deja quieto el negro y lo claro
	float sube = penumbra * l * exp(-l * 5.5) * 5.5;
	col *= (l + sube * 0.5) / max(l, 1e-4) * step(1e-4, l);
	l = dot(col, vec3(0.299, 0.587, 0.114));
	// lo rojo no se apaga nunca (la sangre, las cintas, la olla): en una casa sin color, es lo que se ve
	float rojo = smoothstep(0.03, 0.2, col.r - max(col.g, col.b) * mix(1.25, 2.1, drena));
	col = mix(vec3(l), col, mix((saturacion - miedo * 0.25) * (1.0 - 0.97 * drena), max(saturacion, 1.02) + 0.35 * drena, rojo * max(rojo_vivo, drena)));
	float wS = 1.0 - smoothstep(0.0, 0.3, l);
	float wL = smoothstep(0.4, 0.9, l);
	col *= tinte_sombras * wS + tinte_medios * max(1.0 - wS - wL, 0.0) + tinte_luces * wL;
	// contraste en curva: no resta, así que nunca aplasta las sombras
	if (contraste != 1.0) col = pow(max(col, vec3(0.0)), vec3(mix(1.0, contraste, 0.6)));
	col = mix(col, col * vec3(1.2, 0.78, 0.74), miedo * 0.4 * (1.0 - drena));
	float resp = 0.5 + 0.5 * sin(TIME * (0.6 + miedo * 2.0));
	col *= 1.0 - (vineta + miedo * 0.25 + drena * 0.42 + resp * 0.04) * smoothstep(0.08, 0.55, r2);
	col = col * brillo + velo;
	float n = hash(SCREEN_UV * vec2(1920.0, 1080.0) + fract(TIME * 7.13) * 91.7) - 0.5;
	col += n * (grano + miedo * 0.03) * (0.35 + 0.65 * smoothstep(0.0, 0.15, l)) * (1.0 - l * 0.6);
	col = clamp(col, vec3(0.0), vec3(1.0));
	COLOR = vec4(lineal ? a_lineal(col) : col, 1.0);
}
