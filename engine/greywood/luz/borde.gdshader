shader_type canvas_item;
// Lo que queda del acabado cuando el color va en la tabla (tinte.gd): los bordes oscuros que respiran y el grano. No lee la pantalla.
render_mode unshaded;
uniform float vineta = 0.3;
uniform float miedo = 0.0;
uniform float drena = 0.0;
uniform float grano = 0.022;
void fragment() {
	vec2 c = SCREEN_UV - 0.5;
	float r2 = dot(c, c);
	float resp = 0.5 + 0.5 * sin(TIME * (0.6 + miedo * 2.0));
	float a = (vineta + miedo * 0.25 + drena * 0.42 + resp * 0.04) * smoothstep(0.08, 0.55, r2);
	float n = fract(52.9829189 * fract(dot(FRAGCOORD.xy + fract(TIME * 7.13) * 91.7, vec2(0.06711056, 0.00583715))));
	COLOR = vec4(0.0, 0.0, 0.0, a + n * (grano + miedo * 0.03) * 1.6);
}
