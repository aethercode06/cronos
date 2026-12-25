shader_type canvas_item;
// Una foto que se quema desde los bordes: k 0 entera, 1 nada. (el comienzo, los finales)
uniform float k = 0.0;
uniform sampler2D ruido : repeat_enable, filter_linear;
uniform vec2 queda = vec2(0.53, 0.37);
uniform float marco = 0.035;         // borde blanco de la foto
uniform float vida = 1.0;            // 0 = en blanco y negro
void fragment() {
	vec2 uv = UV;
	vec2 b = min(uv, 1.0 - uv) * vec2(1.0, TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y);
	float d = min(b.x, b.y);
	float n = texture(ruido, uv * vec2(1.3, 0.95)).r * 0.6 + texture(ruido, uv * 3.7 + 0.3).r * 0.28 + texture(ruido, uv * 11.0).r * 0.12;
	// el fuego entra por los bordes y lo último que queda es la cara de Inés
	float lejos = d * 0.55 + 0.75 * (1.0 - smoothstep(0.0, 0.62, length((uv - queda) * vec2(1.0, 0.8))));
	float f = lejos + (n - 0.5) * 0.30 - k * 1.24 + 0.14;
	vec3 c = texture(TEXTURE, uv).rgb;
	c = mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, vida);
	float m = 1.0 - smoothstep(marco - 0.002, marco + 0.001, d);
	c = mix(c, vec3(0.80, 0.76, 0.66) * (0.86 + 0.2 * n), m);
	float tostado = 1.0 - smoothstep(0.0, 0.16, f);
	c = mix(c, c * vec3(0.42, 0.26, 0.14), tostado * step(0.001, k));
	float negro = 1.0 - smoothstep(0.0, 0.035, f);
	c = mix(c, vec3(0.015, 0.01, 0.008), negro * step(0.001, k));
	float late = 0.75 + 0.25 * sin(TIME * 9.0 + n * 40.0);
	float brasa = smoothstep(-0.012, 0.0, f) * (1.0 - smoothstep(0.0, 0.016, f)) * step(0.001, k) * step(k, 0.999);
	c += vec3(1.0, 0.36, 0.06) * brasa * 1.7 * late;
	COLOR = vec4(c, k <= 0.001 ? 1.0 : smoothstep(-0.012, -0.004, f));
}
