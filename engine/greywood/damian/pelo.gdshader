shader_type spatial;
// Pelo de Damian (como el de la madre, hebras más gruesas y sin tanto grano): tiras con hebras, borde a puntos finos y brillo propio de cada hebra
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 tam = vec2(1024.0, 2048.0);
uniform float corte = 0.34;
uniform float brillo = 0.34;
uniform vec3 tinte = vec3(1.0);

void fragment() {
	vec4 c = texture(tex, UV, -0.25);
	// de lejos los pelos son más finos que un píxel: se engordan un poco para que la melena no desaparezca
	vec2 dx = dFdx(UV) * tam;
	vec2 dy = dFdy(UV) * tam;
	float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	c.a *= 1.0 + mip * 0.14;
	float ruido = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	if (c.a < mix(corte - 0.10, corte + 0.16, ruido)) {
		discard;
	}
	c.rgb = mix(c.rgb, textureLod(tex, UV, 5.0).rgb, 0.55);      // menos contraste entre hebra y hebra: de lejos salía a rayas
	ALBEDO = pow(c.rgb, vec3(1.22)) * COLOR.rgb * tinte;
	// por dentro de la melena casi no entra luz
	ALBEDO *= FRONT_FACING ? 1.7 : 0.18;
	ROUGHNESS = 0.5;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	float w = clamp((nl + 0.35) / 1.35, 0.0, 1.0);
	DIFFUSE_LIGHT += w * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	vec3 t = normalize(cross(NORMAL, cross(vec3(0.0, 1.0, 0.0), NORMAL)) + vec3(0.0001));
	float th = dot(t, h);
	// brillo corrido según cada pelo: así se ven hebras y no una cinta
	float hebra = ALBEDO.r * 14.0;
	float a = th + (hebra - 0.35) * 0.10 - 0.10;
	float s = pow(sqrt(max(0.0, 1.0 - a * a)), 160.0);
	SPECULAR_LIGHT += s * w * brillo * min(hebra, 1.6) * 0.030 * ATTENUATION * LIGHT_COLOR;
}
