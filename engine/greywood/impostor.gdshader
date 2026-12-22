shader_type spatial;
// Árboles lejanos (dos fotos cruzadas). La luz se calcula como si el árbol fuera un tronco redondo mirado de frente: la
// luna está detrás de la casa, así que de cara al jugador quedan casi en silueta, con un filo claro. Con el material de antes
// cada foto era una pared plana que recibía la luna de lleno por cualquiera de sus dos caras: de lejos, árboles blancos.
render_mode cull_disabled, specular_disabled;
uniform sampler2D foto : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tono : source_color = vec3(0.42, 0.44, 0.42);

void fragment() {
	vec4 c = texture(foto, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	float s = dFdx(UV.x) >= 0.0 ? 1.0 : -1.0;
	float x = clamp((UV.x * 2.0 - 1.0) * s * 1.15, -0.97, 0.97);
	NORMAL = normalize(vec3(x, 0.25, sqrt(1.0 - x * x)));
	// abajo y por dentro, más oscuro
	ALBEDO = c.rgb * tono * mix(0.55, 1.0, smoothstep(0.0, 0.6, 1.0 - UV.y));
	ROUGHNESS = 1.0;
}
