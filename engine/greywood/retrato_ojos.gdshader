shader_type spatial;
render_mode cull_back;
// Un retrato que mira: los iris se corren hacia Evan y, cuando ella ve por él, brillan desde dentro.
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 ojos = vec4(0.43, 0.36, 0.57, 0.36);   // centro del izquierdo y del derecho (UV)
uniform vec2 tam = vec2(0.024, 0.013);              // medio ancho y medio alto del iris y lo que lo rodea
uniform vec2 mirada = vec2(0.0);                     // -1..1
uniform float ve = 0.0;                              // 0 nada · 1 ella está mirando
uniform vec3 tono : source_color = vec3(0.62, 0.58, 0.52);

float cerca(vec2 uv, vec2 o) {
	vec2 d = (uv - o) / tam;
	return 1.0 - smoothstep(0.35, 1.0, length(d));
}
void fragment() {
	vec2 uv = UV;
	float a = cerca(uv, ojos.xy);
	float b = cerca(uv, ojos.zw);
	float k = max(a, b);
	vec2 corre = uv - mirada * tam * vec2(0.42, 0.3) * k;
	vec3 c = texture(tex, corre).rgb;
	ALBEDO = c * tono;
	ROUGHNESS = 0.55;
	SPECULAR = 0.25;
	// la pupila: lo oscuro del centro del ojo
	vec2 o = a > b ? ojos.xy : ojos.zw;
	vec2 d = (uv - o - mirada * tam * vec2(0.42, 0.3)) / (tam.y * vec2(0.5, 0.66));
	float pu = 1.0 - smoothstep(0.2, 1.0, length(d));
	EMISSION = vec3(0.95, 0.55, 0.2) * pu * pu * ve * 2.2 + c * k * ve * 0.25;
}
