shader_type canvas_item;
// Suma las capas encendidas en la rejilla de la casa (luz.gd). Arriba el color, abajo la dirección; el alfa solo lo pone la capa «amb»
// (1 = dentro de la casa) y las demás lo dejan como está.
render_mode unshaded, blend_premul_alpha;
uniform sampler2D colores : filter_nearest, repeat_disable;
uniform sampler2D rumbos : filter_nearest, repeat_disable;
uniform sampler2D fuerzas : filter_nearest, repeat_disable;
varying flat vec4 f;
varying flat vec2 que;
void vertex() {
	int i = int(COLOR.r * 255.0 + 0.5) + int(COLOR.g * 255.0 + 0.5) * 256;
	f = texelFetch(fuerzas, ivec2(i, 0), 0);
	que = vec2(COLOR.b > 0.5 ? 1.0 : 0.0, i == 0 ? 1.0 : 0.0);
	if (f.a <= 0.0) VERTEX = vec2(-9.0);
}
void fragment() {
	ivec2 t = ivec2(floor(UV * vec2(textureSize(colores, 0))));
	vec3 c = texelFetch(colores, t, 0).rgb;
	vec4 d = texelFetch(rumbos, t, 0);
	if (que.x > 0.5) {
		c = (d.rgb * 255.0 - 128.0) / 127.0 * dot(c, vec3(0.3, 0.59, 0.11)) * dot(f.rgb, vec3(0.3, 0.59, 0.11));
	} else {
		c *= f.rgb;
	}
	COLOR = vec4(c, que.y * d.a);
}
