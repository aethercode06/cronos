shader_type canvas_item;
// Lo que se ve por el visor: desenfocado según el anillo. Con `a_srgb`, el fotograma que se copia sale ya listo para
// guardarse (en el teléfono la pantalla va en lineal).
uniform sampler2D pantalla : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float borroso = 0.0;
uniform bool a_srgb = false;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * borroso * 2.4;
	vec3 c = textureLod(pantalla, SCREEN_UV, 0.0).rgb;
	if (borroso > 0.05) {
		vec3 s = c;
		float n = 1.0;
		for (int i = 1; i < 20; i++) {
			float a = float(i) * 2.39996;
			float r = sqrt(float(i) / 19.0);
			s += textureLod(pantalla, SCREEN_UV + vec2(cos(a), sin(a)) * r * px, min(2.5, borroso * 0.5)).rgb;
			n += 1.0;
		}
		c = s / n;
	}
	if (a_srgb) {
		c = clamp(c, 0.0, 1.0);
		c = mix(1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, c * 12.92, vec3(lessThan(c, vec3(0.0031308))));
	}
	COLOR = vec4(c, 1.0);
}
