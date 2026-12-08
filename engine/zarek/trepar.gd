class_name ZarekTrepar
## Caminos de los pasos especiales: la vista recorre de verdad la escalera de mano, el hueco de la trampilla, el
## pozo, el pasadizo o el hueco de la ventana. Antes: fundido a negro y aparecías al otro lado (el usuario: «es
## como si te teletransportaras», «las ventanas se pasan como si fueran una puerta, sin saltar»).
##
## Un camino es una lista de tramos. Cada tramo lleva al jugador desde donde está hasta:
##   p: los pies al final · yaw / pitch: hacia dónde mira · ojo: altura de los ojos sobre los pies
##   t: segundos · suave: con curva (si no, a velocidad constante, como al trepar)
##   negro: opacidad del fundido al final del tramo · oscuro: Vector2(ya, yb), alturas de los pies entre las que
##   todo está a oscuras (el pozo y el túnel atraviesan la tierra: la pantalla se funde según la altura)
##   son / cada / vol: un sonido que se repite (peldaños, pasos) · fin: sonido al terminar el tramo
##   salta: aparece en p sin recorrer el camino (con la pantalla ya en negro) · suelo: ajusta p al suelo de verdad

const VEL_TREPAR := 1.45   # m/s por una escalera de mano

static func yaw_hacia(d: Vector3) -> float:
	return atan2(-d.x, -d.z)

## Opacidad del fundido según la altura de los pies (oscuro = alturas oscuras, 0,9 m de transición a cada lado).
static func oscuridad(y: float, oscuro: Vector2) -> float:
	if oscuro == Vector2.ZERO:
		return 0.0
	if y >= oscuro.x and y <= oscuro.y:
		return 1.0
	if y > oscuro.y:
		return clampf(1.0 - (y - oscuro.y) / 0.9, 0.0, 1.0)
	return clampf(1.0 - (oscuro.x - y) / 0.9, 0.0, 1.0)

## Subir (sube = true) o bajar por una escalera de mano vertical.
## info: linea (x, z de los pies en la escalera), y0 / y1 (suelo de abajo / de arriba), cara (hacia la escalera),
## abajo (donde se queda al pie), arriba (puntos al salir por arriba, en orden), oscuro, son, brocal (el pozo).
static func escalera(info: Dictionary, sube: bool) -> Array:
	var cara: Vector3 = info.cara
	var yc := yaw_hacia(cara)
	var lin: Vector3 = info.linea
	var y0: float = info.y0
	var y1: float = info.y1
	var abajo: Vector3 = info.abajo
	var arriba: Array = info.get("arriba", [])
	var oscuro: Vector2 = info.get("oscuro", Vector2.ZERO)
	var son: String = info.get("son", "paso_escalera")
	var vol: float = info.get("vol", -9.0)
	var brocal: bool = info.get("brocal", false)
	var tr: Array = []
	var pie := Vector3(lin.x, y0, lin.z)
	var cima := Vector3(lin.x, y1, lin.z)
	if sube:
		tr.append({"p": abajo, "yaw": yc, "pitch": 0.25, "ojo": 1.6, "t": 0.4, "suave": true})
		tr.append({"p": pie + Vector3(0, 0.3, 0), "yaw": yc, "pitch": 0.4, "ojo": 1.5, "t": 0.35, "suave": true, "fin": son, "vol": vol})
		_trepar(tr, pie + Vector3(0, 0.3, 0), cima, oscuro, son, vol, true)
		# salir por arriba: el primer punto de «arriba» es el borde (la cabeza ya asoma por el hueco)
		var prev := cima
		for k in arriba.size():
			var q: Vector3 = arriba[k]
			var dir := Vector3(q.x - prev.x, 0, q.z - prev.z)
			var yaw := yc if dir.length() < 0.2 or k == 0 else yaw_hacia(dir)
			var ultimo := k == arriba.size() - 1
			tr.append({"p": q, "yaw": yaw, "pitch": -0.1 if not ultimo else 0.0, "ojo": 1.45 if not ultimo else 1.6,
				"t": maxf(0.35, prev.distance_to(q) / 1.5), "suave": true, "fin": "paso_madera" if ultimo else "", "vol": -10.0})
			prev = q
	else:
		var lista := arriba.duplicate()
		lista.reverse()
		var prev2: Vector3 = lista[0] if not lista.is_empty() else cima
		for k in lista.size():
			var q: Vector3 = lista[k]
			var dir := Vector3(q.x - prev2.x, 0, q.z - prev2.z)
			var yaw: float = yaw_hacia(dir) if dir.length() > 0.2 else (yaw_hacia(-cara) if brocal else yc)
			tr.append({"p": q, "yaw": yaw, "pitch": -0.5, "ojo": 1.5, "t": maxf(0.4, prev2.distance_to(q) / 1.4), "suave": true,
				"fin": "paso_madera" if k > 0 else "", "vol": -10.0})
			prev2 = q
		tr.append({"p": cima, "yaw": yc, "pitch": -0.55, "ojo": 1.5, "t": 0.45, "suave": true})
		_trepar(tr, cima, pie + Vector3(0, 0.3, 0), oscuro, son, vol, false)
		tr.append({"p": pie, "yaw": yc, "pitch": -0.1, "ojo": 1.55, "t": 0.3, "suave": true, "fin": son, "vol": vol})
		tr.append({"p": abajo, "yaw": yc, "pitch": 0.0, "ojo": 1.6, "t": 0.35, "suave": true})
	return tr

## Tramos verticales por la escalera: despacio donde se ve, deprisa a oscuras (atravesando la tierra).
static func _trepar(tr: Array, a: Vector3, b: Vector3, oscuro: Vector2, son: String, vol: float, sube: bool) -> void:
	var cortes: Array = [a.y]
	if oscuro != Vector2.ZERO:
		for y in [oscuro.x, oscuro.y]:
			if (y - a.y) * (y - b.y) < 0.0:
				cortes.append(y)
	cortes.append(b.y)
	if not sube:
		cortes.sort()
		cortes.reverse()
	else:
		cortes.sort()
	for k in range(1, cortes.size()):
		var ya: float = cortes[k - 1]
		var yb: float = cortes[k]
		var mitad := (ya + yb) * 0.5
		var en_negro := oscuro != Vector2.ZERO and mitad > oscuro.x and mitad < oscuro.y
		var vel := VEL_TREPAR * (4.0 if en_negro else 1.0)
		var pitch := (0.35 if sube else -0.45) if not en_negro else 0.0
		tr.append({"p": Vector3(a.x, yb, a.z), "pitch": pitch, "ojo": 1.5, "t": absf(yb - ya) / vel, "oscuro": oscuro,
			"son": son, "cada": 0.4 if not en_negro else 0.22, "vol": vol, "trepa": true})

## Saltar por una ventana: pegada al alféizar, subirse agachada, pasar por el hueco y dejarse caer al otro lado.
## c = pie del centro de la ventana, dentro = hacia dentro de la casa, sale = de dentro afuera.
static func ventana(c: Vector3, dentro: Vector3, sale: bool, rota: bool) -> Array:
	var de := dentro if sale else -dentro     # lado donde se empieza
	var va := -de                              # hacia donde se va
	var yaw := yaw_hacia(va)
	var tr: Array = []
	tr.append({"p": c + de * 0.75, "yaw": yaw, "pitch": -0.15, "ojo": 1.6, "t": 0.3, "suave": true})
	tr.append({"p": c + de * 0.3, "yaw": yaw, "pitch": -0.45, "ojo": 1.35, "t": 0.25, "suave": true})
	# se sube al alféizar (0,95 m) agachada: la cabeza pasa por el hueco sin tocar el dintel
	tr.append({"p": c + de * 0.05 + Vector3(0, 0.95, 0), "yaw": yaw, "pitch": -0.2, "ojo": 0.78, "t": 0.4, "suave": true,
		"fin": "vidrio" if rota else "golpe_madera", "vol": -12.0})
	tr.append({"p": c + va * 0.38 + Vector3(0, 0.95, 0), "yaw": yaw, "pitch": -0.5, "ojo": 0.78, "t": 0.3, "suave": true})
	# se deja caer y aterriza flexionando las piernas
	tr.append({"p": c + va * 1.15, "yaw": yaw, "pitch": -0.2, "ojo": 1.2, "t": 0.3, "suave": false, "suelo": true,
		"fin": "paso_grava" if sale else "paso_madera", "vol": -4.0})
	tr.append({"p": c + va * 1.45, "yaw": yaw, "pitch": 0.0, "ojo": 1.6, "t": 0.35, "suave": true, "suelo": true})
	return tr

## Meterse por el pasadizo: entrar en la oscuridad, bajar (o subir) los escalones de piedra a ciegas y salir por el
## otro lado.
static func pasadizo(info: Dictionary, desde: Vector3) -> Array:
	var dentro: Vector3 = info.dentro
	var sale_dentro: Vector3 = info.sale_dentro
	var sale: Vector3 = info.sale
	var baja: bool = info.get("baja", true)
	var tr: Array = []
	var d1 := Vector3(dentro.x - desde.x, 0, dentro.z - desde.z)
	tr.append({"p": dentro, "yaw": yaw_hacia(d1), "pitch": -0.05, "ojo": 1.6, "t": 0.75, "suave": true, "negro": 1.0, "fin": "crujido", "vol": -6.0})
	var d2 := Vector3(sale.x - sale_dentro.x, 0, sale.z - sale_dentro.z)
	tr.append({"p": sale_dentro, "yaw": yaw_hacia(d2), "pitch": 0.0, "ojo": 1.6, "t": 1.4, "salta": true, "negro": 1.0,
		"son": "paso_escalera", "cada": 0.3, "vol": -8.0 if baja else -10.0})
	tr.append({"p": sale, "yaw": yaw_hacia(d2), "pitch": 0.0, "ojo": 1.6, "t": 0.8, "suave": true, "negro": 0.0, "suelo": true})
	return tr

## El conducto de la ropa: asomarse, meterse de cabeza, caer a oscuras sobre las sábanas y levantarse.
static func conducto(info: Dictionary) -> Array:
	var boca: Vector3 = info.boca
	var cae: Vector3 = info.cae
	var tr: Array = []
	tr.append({"p": boca + Vector3(0, 0, 0.35), "yaw": 0.0, "pitch": -0.6, "ojo": 1.3, "t": 0.35, "suave": true})
	tr.append({"p": boca + Vector3(0, 0.2, 0.05), "yaw": 0.0, "pitch": -1.1, "ojo": 0.9, "t": 0.35, "suave": true, "negro": 1.0})
	tr.append({"p": cae, "pitch": 0.2, "ojo": 0.45, "t": 0.55, "salta": true, "negro": 1.0, "fin": "impacto_tela", "vol": 0.0})
	tr.append({"p": cae, "pitch": 0.0, "ojo": 1.6, "t": 0.9, "suave": true, "negro": 0.0, "suelo": true})
	return tr
