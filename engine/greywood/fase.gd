class_name GwFase
extends RefCounted
## Cambiar de un andar a otro sin cruzar los pies: por dónde tiene que entrar la animación nueva.
## f = {animación: (segundo en que el pie izquierdo pasa junto al derecho, cuántas zancadas tiene)}. Devuelve -1 si da igual.
static func fase(f: Dictionary, an: AnimationPlayer, de: String, a: String) -> float:
	if not f.has(a):
		return -1.0
	var fa: Vector2 = f[a]
	var la := an.get_animation(a).length
	var u := 0.0
	if f.has(de):
		var fd: Vector2 = f[de]
		u = fposmod((an.current_animation_position - fd.x) / (an.get_animation(de).length / fd.y), 1.0)
	return fposmod(fa.x + u * la / fa.y, la)
