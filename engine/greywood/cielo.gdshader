shader_type sky;
// Cielo de noche de Greywood: nubes reales (panorama de Poly Haven, CC0) oscurecidas y frías, y la luna que se
// ve donde está la luz de la luna (LIGHT0): disco tapado por las nubes, halo en la neblina y el borde de las nubes
// cercanas plateado. Por debajo del horizonte, negro (el bosque y la niebla lo tapan). «rayo» lo ilumina todo.
render_mode use_debanding;

uniform sampler2D nubes : source_color, filter_linear_mipmap, repeat_enable;
uniform float brillo = 0.08;
uniform vec3 tinte : source_color = vec3(0.6, 0.7, 0.85);
uniform float saturacion = 0.3;
uniform float giro = 0.0;
uniform vec3 color_luna : source_color = vec3(0.86, 0.9, 1.0);
uniform float fuerza_luna = 5.0;
uniform float rayo = 0.0;

void sky() {
	vec3 d = EYEDIR;
	vec2 uv = SKY_COORDS;
	uv.x = fract(uv.x + giro);
	vec3 c = texture(nubes, uv).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	// las nubes son más grises que los claros (azules): cuánto tapa la nube en cada punto
	float azul = clamp((c.b - c.r) * 4.0, 0.0, 1.0);
	float nube = clamp(smoothstep(0.35, 0.75, l) * (1.0 - azul * 0.8), 0.0, 1.0);
	c = mix(vec3(l), c, saturacion) * tinte;
	vec3 col = c * brillo;
	if (LIGHT0_ENABLED) {
		float cs = max(dot(d, LIGHT0_DIRECTION), 0.0);
		float disco = smoothstep(0.99986, 0.99993, cs);
		float halo_cerca = pow(cs, 900.0);
		float halo = pow(cs, 60.0) * 0.35 + pow(cs, 8.0) * 0.08;
		// el disco se apaga detrás de las nubes; el halo se ve más en la neblina; las nubes cercanas, con borde de plata
		col += color_luna * fuerza_luna * (disco * (1.0 - 0.8 * nube) + halo_cerca * 0.35);
		col += color_luna * halo * (0.25 + 0.75 * nube) * 0.6;
		col += c * nube * halo * 6.0;
	}
	col *= mix(0.08, 1.0, smoothstep(-0.12, 0.03, d.y));
	col += (c * 0.5 + vec3(0.12, 0.13, 0.17)) * rayo;
	COLOR = col;
}
