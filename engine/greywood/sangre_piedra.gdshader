shader_type spatial;
// El dibujo del suelo de la cámara: sangre vieja pasada con la mano sobre la piedra. No es una cinta: se corta, se aclara en lo alto de la
// roca, los bordes son irregulares y solo brilla un poco donde se quedó gruesa.
render_mode cull_disabled;
uniform sampler2D ruido : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(0.12, 0.014, 0.01);
varying vec3 m;
void vertex() { m = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(ruido, m.xz * 0.9).r;
	float b = texture(ruido, m.zx * 3.7 + 0.31).r;
	float c = texture(ruido, m.xz * 11.0 + 0.7).r;
	float hay = a * 0.42 + b * 0.36 + c * 0.22;
	if (hay < 0.37) discard;
	float g = smoothstep(0.37, 0.6, hay);
	ALBEDO = color * mix(0.45, 1.15, g) * mix(0.7, 1.1, c);
	ROUGHNESS = mix(0.95, 0.55, g * a);
	SPECULAR = 0.3;
}
