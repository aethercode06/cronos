#[compute]
#version 450
// El color final (lo mismo que post.gdshader: penumbra, saturación, lo rojo vivo, tintes, miedo, drenado, brillo), calculado una vez para una tabla de
// 33 × 33 × 33 colores que el motor aplica al dibujar lo 3D. Así no hay que volver a leer la pantalla entera en cada fotograma (tinte.gd).
layout(local_size_x = 4, local_size_y = 4, local_size_z = 4) in;
layout(rgba16f, set = 0, binding = 0) uniform restrict writeonly image3D sale;
layout(push_constant, std430) uniform P {
	vec4 sombras;      // a: saturación
	vec4 medios;       // a: miedo
	vec4 luces;        // a: drena
	vec4 varios;       // rojo_vivo, penumbra, brillo, contraste
} p;
void main() {
	ivec3 q = ivec3(gl_GlobalInvocationID);
	ivec3 n = imageSize(sale);
	if (any(greaterThanEqual(q, n))) return;
	vec3 col = vec3(q) / vec3(n - 1);
	float saturacion = p.sombras.a, miedo = p.medios.a, drena = p.luces.a;
	float l = dot(col, vec3(0.299, 0.587, 0.114));
	float sube = p.varios.y * l * exp(-l * 5.5) * 5.5;
	col *= (l + sube * 0.5) / max(l, 1e-4) * step(1e-4, l);
	l = dot(col, vec3(0.299, 0.587, 0.114));
	float rojo = smoothstep(0.03, 0.2, col.r - max(col.g, col.b) * mix(1.25, 2.1, drena));
	col = mix(vec3(l), col, mix((saturacion - miedo * 0.25) * (1.0 - 0.97 * drena), max(saturacion, 1.02) + 0.35 * drena, rojo * max(p.varios.x, drena)));
	float wS = 1.0 - smoothstep(0.0, 0.3, l);
	float wL = smoothstep(0.4, 0.9, l);
	col *= p.sombras.rgb * wS + p.medios.rgb * max(1.0 - wS - wL, 0.0) + p.luces.rgb * wL;
	col = pow(max(col, vec3(0.0)), vec3(mix(1.0, p.varios.w, 0.6)));
	col = mix(col, col * vec3(1.2, 0.78, 0.74), miedo * 0.4 * (1.0 - drena));
	imageStore(sale, q, vec4(clamp(col * p.varios.z, vec3(0.0), vec3(1.0)), 1.0));
}
