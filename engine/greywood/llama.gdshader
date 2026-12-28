shader_type spatial;
// La llama de una vela: una lámina que siempre mira a la cámara, de pie sobre su mecha. Cada vértice de la malla (GwLlama) está
// en el centro de su llama; el ancho se lo da la cámara. Se mece y late sola, cada una a su aire.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float fuerza = 1.0;
varying float vs;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 arriba = MODEL_MATRIX[1].xyz;
	float ancho = length(MODEL_MATRIX[0].xyz);
	vec3 pie = MODEL_MATRIX[3].xyz;
	vs = fract(dot(pie, vec3(3.17, 7.3, 5.71)) + VERTEX.x * 13.0 + VERTEX.z * 29.0) * 40.0;
	vec3 lado = cross(normalize(arriba), CAMERA_POSITION_WORLD - w);
	lado = length(lado) > 0.0001 ? normalize(lado) : vec3(1.0, 0.0, 0.0);
	// late: se alarga y se encoge, y la punta va de un lado a otro
	float a = 1.0 + 0.07 * sin(TIME * 5.1 + vs) + 0.05 * sin(TIME * 11.7 + vs * 2.0) * sin(TIME * 2.3 + vs);
	w += arriba * COLOR.r * 0.07 * (a - 1.0);
	w += lado * (UV.x - 0.5) * 0.040 * ancho;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

void fragment() {
	float y = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	x += (sin(y * 3.4 - TIME * 4.3 + vs) * 0.10 + sin(y * 8.0 - TIME * 9.1 + vs * 1.7) * 0.035) * y * y;
	// perfil: panza abajo y punta fina
	float an = 1.28 * pow(clamp(y * 1.10, 0.0, 1.0), 0.50) * pow(clamp(1.0 - y * 1.10, 0.0, 1.0), 0.86) * 0.62;
	float d = abs(x) / max(an, 0.0008);
	float borde = (1.0 - smoothstep(0.50, 1.0, d)) * smoothstep(0.012, 0.05, an);
	// el corazón, claro; junto a la mecha se ve a través; el pie, azul
	float cor = (1.0 - smoothstep(0.0, 0.80, d)) * smoothstep(0.16, 0.42, y) * (1.0 - smoothstep(0.62, 0.95, y));
	float hueco = (1.0 - smoothstep(0.0, 0.75, d)) * (1.0 - smoothstep(0.10, 0.34, y));
	float azul = 1.0 - smoothstep(0.02, 0.20, y);
	vec3 c = mix(vec3(1.7, 0.42, 0.035), vec3(3.7, 1.9, 0.48), cor);
	c = mix(c, vec3(0.9, 0.26, 0.05), hueco * 0.8);
	c = mix(c, vec3(0.05, 0.10, 0.55), azul * 0.85);
	float al = borde * mix(0.93, 0.42, max(hueco, azul * 0.8)) * smoothstep(0.0, 0.05, y);
	// el aire caliente de alrededor
	float aura = exp(-dot(vec2(x * 1.15, (y - 0.42) * 1.7), vec2(x * 1.15, (y - 0.42) * 1.7)) * 4.2);
	aura *= (1.0 - smoothstep(0.75, 1.0, abs((UV.x - 0.5) * 2.0))) * smoothstep(0.0, 0.12, y) * (1.0 - smoothstep(0.8, 1.0, y));
	float af = aura * 0.20 * (1.0 - al);
	ALBEDO = (c * al + vec3(1.5, 0.45, 0.07) * af) / max(al + af, 0.001) * fuerza;
	ALPHA = al + af;
}
