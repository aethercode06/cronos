shader_type spatial;
// La piel (y la manga) de Evan: su textura, la sangre de la herida en la palma y las yemas (mano_sangre.webp: rojo = cuánta,
// verde = lo espesa), que se seca y oscurece, y el agua de la lluvia, que la deja brillante.
render_mode cull_back;
uniform sampler2D t_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D t_normal : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D t_rug : hint_default_white, filter_linear_mipmap;
uniform sampler2D t_sangre : hint_default_black, filter_linear_mipmap;
uniform vec4 color : source_color = vec4(0.84, 0.78, 0.74, 1.0);
uniform float especular = 0.35;
uniform float sangre = 0.0;      // 0 limpia, 1 empapada
uniform float seca = 0.0;        // 0 fresca, 1 seca
uniform float mojado = 0.0;
// la marca (marca.gd): venas negras que suben de las yemas al antebrazo. t_marca: rojo = vena, verde = piel de alrededor, azul = por dónde va
uniform sampler2D t_marca : hint_default_black, filter_linear_mipmap_anisotropic;
uniform float marca = 0.0;
uniform float ascua = 0.0;       // quemándose: las venas se encienden

uniform float z_delante = 1.0;   // las manos, dibujadas delante de paredes y muebles

void vertex() {
	Z_CLIP_SCALE = z_delante;
}

void fragment() {
	vec3 c = texture(t_color, UV).rgb * color.rgb;
	float r = texture(t_rug, UV).r;
	vec2 s = texture(t_sangre, UV).rg;
	float m = smoothstep(1.0 - sangre, 1.35 - sangre, s.r * (0.55 + 0.45 * s.g) + 0.35 * s.r) * step(0.001, sangre);
	float e = clamp(s.g * 1.2, 0.0, 1.0);
	vec3 fresca = mix(vec3(0.23, 0.012, 0.008), vec3(0.085, 0.003, 0.003), e);
	vec3 vieja = mix(vec3(0.12, 0.022, 0.012), vec3(0.035, 0.007, 0.005), e);
	vec3 roja = mix(fresca, vieja, seca);
	c = mix(c, mix(c * roja * 4.0, roja, 0.45 + 0.5 * e), m);
	c *= 1.0 - 0.18 * mojado;
	vec3 mk = texture(t_marca, UV).rgb;
	float llega = 1.0 - smoothstep(marca * 1.12 - 0.09, marca * 1.12 + 0.01, mk.b);
	llega *= step(0.004, marca);
	float late = 0.9 + 0.1 * sin(TIME * 2.2 - mk.b * 9.0);
	float vena = mk.r * llega * late;
	float gris = (0.72 * mk.g + 0.16) * llega * smoothstep(0.05, 0.6, marca);
	c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))) * vec3(0.40, 0.35, 0.45), gris);
	c = mix(c, vec3(0.010, 0.006, 0.012), clamp(vena * 1.5, 0.0, 0.98));
	EMISSION = vec3(1.0, 0.22, 0.03) * vena * ascua * 2.4;
	ALBEDO = c;
	ROUGHNESS = clamp(mix(mix(r, r * 0.55, mojado), mix(0.30, 0.75, seca), m * (0.4 + 0.6 * e)), 0.25, 1.0);
	SPECULAR = mix(especular, 0.5, max(m * (1.0 - seca), mojado * 0.6));
	NORMAL_MAP = texture(t_normal, UV).rgb;
	NORMAL_MAP_DEPTH = 1.3 * (1.0 - 0.5 * m * e);
}
