extends Node3D
class_name GwMisC
## Los acertijos de pensar (gesto.gd, "tablero"): se resuelven mirando y atando cabos, sin que el juego diga cómo. Cada uno sale de la historia y la
## cuenta un poco más; ninguno cierra el paso (el de las fotos de Abel va en la historia, abel.gd).
##   mesa       quién se sentó en cada sitio, por lo que dejó en él (y enseña el nudo de Nora, que en el bosque distingue sus cintas de las falsas)
##   mascaras   en qué orden cuelga Damian sus caras → la de su padre: la primera vez que te vea con ella, duda
##   elias      el candado de la casa de los Mora: el último día que Rosa fue Rosa
##   palancas   cinco palancas y cinco luces: cada una enciende y apaga varias → el sótano entero encendido un rato
##   guardianas de madre a hija, y la que se fue → por qué Evan y su hermana; y su leña, que arde más

const F := GwRelato.F
var ms: GwMisiones
var juego: Node3D
var partida: GwPartida
var re: GwRelato
var _luz: OmniLight3D

func construir(m: GwMisiones) -> void:
	ms = m
	juego = m.juego
	partida = m.partida
	re = m.re
	_mesa()
	_mascaras()
	_elias()
	_palancas()
	_guardianas()

func estado() -> Dictionary:
	return {}
func aplicar(_s: Dictionary) -> void:
	pass

# ---- lo común
## Una luz pequeña sobre lo que se está mirando: sin ella, a oscuras no se leía nada.
func alumbra(p: Vector3, k := 0.55) -> void:
	if _luz == null:
		_luz = OmniLight3D.new()
		_luz.omni_range = 2.4
		_luz.light_color = Color(1.0, 0.86, 0.68)
		_luz.light_specular = 0.1
		_luz.shadow_enabled = false
		add_child(_luz)
	_luz.visible = true
	_luz.light_energy = k
	_luz.global_position = p

func apaga() -> void:
	if _luz:
		_luz.visible = false

func tablero(g: Dictionary, luz: Vector3, k := 0.55) -> void:
	alumbra(luz, k)
	var fin: Callable = g["fin"]
	var deja: Callable = g.get("deja", Callable())
	g["id"] = "tablero"
	g["tipo"] = "tablero"
	g["meta"] = 1.0
	g["alcance"] = 9.0        # la vista no se inclina detrás de la mano: tiene que verse el tablero entero
	g["fin"] = func():
		apaga()
		fin.call()
	g["deja"] = func():
		apaga()
		if deja.is_valid():
			deja.call()
	re.gesto.abrir(g)

## Lo que dice cuando no está bien: a la primera, solo que no; después, cuántas van en su sitio.
func fallo(en: Array, bien: Array) -> void:
	var n := 0
	for i in bien.size():
		n += int(int(en[i]) == int(bien[i]))
	ms.son("gw_clac", juego.player.camera.global_position, -10.0, 8.0, 0.7)
	if re.gesto._tb_n < 2:
		juego.aviso("No. Algo no cuadra.")
	else:
		juego.aviso(["Ninguna está en su sitio.", "Solo una está en su sitio.", "Dos están en su sitio.", "Tres están en su sitio."][mini(n, 3)])

## La primera que falta por poner bien (para las pruebas).
func _cual(f: Callable, n: int) -> int:
	for i in n:
		if f.call(i):
			return i
	return -1

func letrero(tex: String, tam: Vector2, p: Vector3, yaw: float, color := Color.WHITE, padre: Node3D = self) -> MeshInstance3D:
	var mi: MeshInstance3D = partida.inventos._lamina(load(tex), tam, color)
	padre.add_child(mi)
	mi.global_transform = Transform3D(Basis(Vector3.UP, yaw), p)
	return mi

# ================================================================================================== 1 · los cinco sitios
const MESA_Y := 1.585
const SITIOS := [
	[Vector3(9.06, 0, 6.1), "Dos platos, uno encima del otro. Los dos, rebañados. Aquí alguien repitió."],
	[Vector3(10.2, 0, 5.44), "Desde esta silla se ve la puerta. Debajo de la servilleta asoma un cuchillo de cocina. Alguien no se fiaba."],
	[Vector3(8.94, 0, 4.9), "El pan, cortado en trozos iguales. En fila, y a la misma distancia."],
	[Vector3(7.44, 0, 4.9), "La servilleta, atada con una lazada de dos puntas. Alguien que no sabe tener las manos quietas."],
	[Vector3(7.56, 0, 6.1), "El plato, lleno. La silla, echada hacia atrás. Se levantó y no volvió a sentarse."]]
const SUYO := [
	["zarek/objetos/obj_old_pocket_watch", 0.075, "Mi reloj. Está parado a las diez y diez. Cené como si llevara una semana sin comer."],
	["pulsera", 0.0, "La pulsera de Inés. Se la hice yo, con ocho años. Desde que papá se fue, nunca da la espalda a una puerta."],
	["cinta_metrica", 0.0, "La cinta métrica de Tomás. Antes de sentarse midió la mesa: «Caben doce»."],
	["lazo_rojo", 0.0, "La cinta de Nora. Le ata un lazo a todo lo que no quiere perder."],
	["greywood/hogar/carrete", 0.0, "Un carrete de Abel. En toda la noche no lo vi quieto ni cinco minutos."]]
var _suyo: Array = []
func _mesa() -> void:
	for i in 5:
		var c: Vector3 = SITIOS[i][0]
		c.y = MESA_Y
		var ad := (Vector3(8.8, 0, 5.5) - Vector3(c.x, 0, c.z)).normalized()
		match i:
			0:
				ms.pon("greywood/hogar/plato_comido", c + Vector3(0, 0.012, 0), 0.3)
				ms.pon("greywood/hogar/plato_comido", c + Vector3(0.012, 0.034, 0.008), 2.1)
			1:
				ms.pon("servilleta_cuchillo", c + ad * 0.02 + Vector3(0, 0.02, 0), 2.6)
			2:
				ms.pon("pan_fila", c + Vector3(0, 0.022, 0), 0.0)
			3:
				ms.pon("servilleta_nudo", c + Vector3(0, 0.022, 0), 0.4)
			4:
				ms.pon("greywood/hogar/plato_guiso", c + Vector3(0, 0.012, 0), 0.0)
		var n := ms.pon(SUYO[i][0], Vector3(8.33 + 0.18 * i, MESA_Y + 0.004, 5.55 + 0.03 * (i % 2)), 0.4 * i)
		if float(SUYO[i][1]) > 0.0:
			var ca := GwPuertas._caja(n)
			n.scale *= float(SUYO[i][1]) / maxf(ca.size.x, maxf(ca.size.y, ca.size.z))
		_suyo.append(n)
	var p := Vector3(8.8, MESA_Y, 5.75)
	ms.lista["mesa"] = {"n": "Los cinco sitios", "por": "Alguien ha recogido lo nuestro y lo ha puesto en fila en mitad de la mesa, como quien ordena juguetes.", "de": F.RADIO, "a": F.CUEVA, "da": "Las cerillas de Inés, y sabes cómo ata Nora sus nudos",
		"si": func(): return re.tiene_radio, "salta": func(): _mesa_puesta(), "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LA MESA", "t": "Recuerda quién se sentó en cada sitio", "d": "Comedor", "p": p, "sin_mano": true, "r": 2.6, "peso": 0.7,
			"dice": ["Cinco sitios. Cada uno dejó algo. Y alguien ha juntado nuestras cosas en el centro, en fila."]},
		{"g": 1, "k": "hace", "txt": "RECORDAR LA CENA", "t": "Deja cada cosa en el sitio de su dueño", "d": "Comedor: lo que quedó en cada plato dice quién comió ahí", "p": p, "r": 2.6, "abre": _abre_mesa}]}

func _slot(i: int) -> Vector3:
	var c: Vector3 = SITIOS[i][0]
	var v := Vector3(8.8, 0, 5.5) - Vector3(c.x, 0, c.z)
	v = Vector3(v.x * 0.35, 0, v.z).normalized()
	return Vector3(c.x, MESA_Y + 0.006, c.z) + v * 0.24

func _mesa_puesta() -> void:
	for i in _suyo.size():
		(_suyo[i] as Node3D).global_position = _slot(i)

func _abre_mesa(fin: Callable) -> void:
	var pz := []
	var si := []
	for i in 5:
		pz.append({"n": _suyo[i], "txt": SUYO[i][2], "lejos": 0.33, "baja": 0.045, "cara": Basis(Vector3.RIGHT, 0.95)})
		si.append({"p": _slot(i), "txt": SITIOS[i][1]})
	tablero({"piezas": pz, "sitios": si, "ojo": Vector3(8.82, 2.52, 6.78), "mira": Vector3(8.82, MESA_Y, 5.42), "txt": "Toca cada sitio y cada cosa. Deja cada una con su dueño",
		"sol": [0, 1, 2, 3, 4], "bien": func(en: Array) -> bool: return en == [0, 1, 2, 3, 4], "mal": func(en: Array): fallo(en, [0, 1, 2, 3, 4]),
		"fin": func():
			ms.dice(["Ya nos veo. Tomás contando lo del barco. Nora quitándole el pan. Abel, de pie, buscando la foto.", "Inés no cenó apenas. Miraba la puerta de la cocina.", "Y yo repetí. Dos veces. Por eso caí el primero.", "Bajo la servilleta de Inés hay cerillas. Las había guardado, por si acaso. Era así."])
			partida.inventos.llevo["cerillas"] = mini(partida.inventos.tope("cerillas"), int(partida.inventos.llevo["cerillas"]) + 4)
			re.hechos["mesa_sitios"] = true
			fin.call()}, Vector3(8.8, 2.5, 5.7), 0.4)

# ================================================================================================== 2 · las caras de Damian
const CARAS := [
	["zarek/objetos/s_craneo_ciervo", 0.36, "Un cráneo de ciervo con una correa. Por dentro, con letra de niño: «para el bosque»."],
	["greywood/objetos/g_mascara_demonio", 0.3, "Una cara roja, enfadada. Por dentro: «mamá, cuando grita»."],
	["greywood/objetos/g_mascara_tela", 0.28, "Tela y puntadas finas, con cuidado. Por dentro: «papá». Todavía huele a tabaco."],
	["greywood/objetos/g_mascara_espantapajaros", 0.3, "Un saco con una sonrisa cosida. Por dentro: «visitas»."]]
var _ca := {}
func _mascaras() -> void:
	var q := ms.pared_en(["Taller de Damian", "Pasillo del sótano", "Zona de mantenimiento", "Almacén", "Lavadero"], 1.75, 0.3, 2.3)
	if q.is_empty():
		return
	var p: Vector3 = q[0]
	var yaw := float(q[1])
	var b := Basis(Vector3.UP, yaw)
	var c := p + Vector3(0, 1.62, 0)
	ms.pon("percha_mascaras", c, yaw)
	letrero("res://greywood/misiones/nota_mascaras.png", Vector2(0.95, 0.45), c + b * Vector3(0, 0.38, 0.014), yaw)
	var ns := []
	var g := []
	for i in 4:
		g.append(c + b * Vector3(-0.6 + 0.4 * i, -0.17, 0.09))
	for i in 4:
		var n := ms.pon(CARAS[i][0], g[0], yaw)
		var ca := GwPuertas._caja(n)
		n.scale *= float(CARAS[i][1]) / maxf(ca.size.x, ca.size.y)
		ca = GwPuertas._caja(n)
		n.set_meta("cen", ca.get_center())
		ns.append(n)
	_ca = {"p": p, "b": b, "yaw": yaw, "c": c, "n": ns, "g": g, "en": [2, 0, 3, 1]}
	for i in 4:
		(ns[i] as Node3D).global_position = _gancho(i, _ca["en"][i])
	ms.lista["mascaras"] = {"n": "Las caras de Damian", "por": "Cuelga sus máscaras siempre en el mismo orden. Hoy alguien se las ha cambiado de sitio, y encima hay unas reglas con letra de niño.", "de": F.TALLER, "a": F.CUEVA,
		"da": "La cara de su padre: la primera vez que Damian te vea con ella, no sabrá qué hacer", "salta": func(): _colgadas(), "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LAS MÁSCARAS", "t": "Mira las máscaras", "d": String(q[2]) + ", sótano", "p": c + b * Vector3(0, -0.15, 0.1), "sin_mano": true, "r": 2.5,
			"dice": ["Cuatro caras colgadas de cuatro ganchos. Encima ha escrito cómo van. La letra es de un niño."]},
		{"g": 1, "k": "hace", "txt": "COLGARLAS EN ORDEN", "t": "Cuelga las máscaras como dice la pared", "d": String(q[2]) + ", sótano", "p": c + b * Vector3(0, -0.15, 0.1), "r": 2.5, "abre": _abre_mascaras}]}

## El centro de la cara queda en el gancho, sea cual sea el origen del modelo.
func _gancho(i: int, s: int) -> Vector3:
	return (_ca["g"][s] as Vector3) - (_ca["b"] as Basis) * ((_ca["n"][i] as Node3D).get_meta("cen") as Vector3)

func _colgadas() -> void:
	if _ca.is_empty():
		return
	for i in 4:
		(_ca["n"][i] as Node3D).global_position = _gancho(i, i)
	(_ca["n"][2] as Node3D).visible = false

func _abre_mascaras(fin: Callable) -> void:
	var c: Vector3 = _ca["c"]
	var b: Basis = _ca["b"]
	var pz := []
	var si := []
	for i in 4:
		var n: Node3D = _ca["n"][i]
		# cada una cuelga por su centro: el sitio se corrige con lo que mide
		pz.append({"n": n, "txt": CARAS[i][2], "lejos": 0.5, "cen": b * (n.get_meta("cen") as Vector3), "cuelga": b * (n.get_meta("cen") as Vector3), "cl": n.get_meta("cen")})
		si.append({"p": _ca["g"][i]})
	tablero({"piezas": pz, "sitios": si, "en": (_ca["en"] as Array).duplicate(), "ojo": c + b * Vector3(0.06, 0.1, 1.72), "mira": c + b * Vector3(0.06, 0.08, 0), "txt": "Toca una para mirarla. Arrástrala a otro gancho", "alza": b * Vector3(0, 0, 0.16),
		"cambia": func(): _ca["en"] = re.gesto.en.duplicate(); ms.son("gw_cuerda", c, -12.0, 8.0, 1.2),
		"sol": [0, 1, 2, 3], "bien": func(en: Array) -> bool: return en == [0, 1, 2, 3], "mal": func(en: Array): fallo(en, [0, 1, 2, 3]),
		"deja": func():
			if _ca["en"].has(-1):
				_ca["en"] = [2, 0, 3, 1]
			for i in 4:
				(_ca["n"][i] as Node3D).global_position = _gancho(i, _ca["en"][i]),
		"fin": func():
			ms.son("tablon", c, -2.0, 14.0, 0.8)
			partida.vibrar(160, 0.9)
			(_ca["n"][2] as Node3D).visible = false
			re.hechos["mascara"] = 1
			ms.dice(["Así. La del bosque, la de mamá, la de papá, la de las visitas. No hay ninguna que sea la suya.", "La de su padre está descosida por dentro de tanto apretarla contra la cara.", "Me la llevo. Si aún lo echa de menos, igual duda."])
			fin.call()}, c + b * Vector3(0, 0.35, 0.9), 0.8)

# ================================================================================================== 3 · el candado de Elías
const CLAVE := [0, 9, 1, 0]
var _el := {}
func _elias() -> void:
	var v: GwVecinos = partida.lugares.vecinos
	if v == null:
		return
	var p := v._en(2.95, GwVecinos.S + 0.002, -0.28)
	var yaw := GwVecinos.YAW
	var b := Basis(Vector3.UP, yaw)
	ms.pon("caja_elias", p, yaw)
	var ta := ms.pon("caja_elias_tapa", p + b * Vector3(0, 0.08, -0.1), yaw)
	var q := p + b * Vector3(0, 0.045, 0.125)
	var cd := ms.pon("candado_cifras", q, yaw)
	var ru := []
	for i in 4:
		var n := ms.pon("rueda_cifra", q + b * Vector3(-0.027 + 0.018 * i, 0, 0.002), yaw)
		ru.append(n)
	_el = {"p": p, "b": b, "yaw": yaw, "tapa": ta, "cd": cd, "ru": ru, "v": [3, 1, 0, 5], "q": q}
	_pinta_ruedas(1.0)
	ms.lista["elias"] = {"n": "La caja de Elías", "por": "Una caja cerrada con cuatro cifras. En la tapa, a punta de navaja: «El último día que fue ella».", "de": F.BOSQUE, "a": F.CUEVA, "da": "Lo que Elías guardó para quemar la casa",
		"salta": func(): _abierta_elias(), "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LA CAJA", "t": "Mira la caja de los Mora", "d": "Casa de los vecinos, el dormitorio", "p": p + Vector3(0, 0.08, 0), "snd": "gw_clic",
			"dice": ["Un candado de cuatro cifras. En la tapa, a punta de navaja: «El último día que fue ella».", "El día y el mes. Elías lo apuntaba todo en sus cuadernos."]},
		{"g": 1, "k": "hace", "txt": "PROBAR EL CANDADO", "t": "Averigua el último día que Rosa fue Rosa", "d": "Casa de los vecinos: está en los cuadernos de Elías", "p": p + Vector3(0, 0.08, 0), "abre": _abre_elias}]}

func _pinta_ruedas(k: float) -> void:
	for i in 4:
		var n: Node3D = _el["ru"][i]
		var a := float(_el["v"][i]) * TAU / 10.0
		var es := n.scale
		n.global_basis = (_el["b"] as Basis) * Basis(Vector3.RIGHT, lerp_angle(float(n.get_meta("a", a)), a, k))
		n.scale = es
		if k >= 1.0:
			n.set_meta("a", a)

func _abierta_elias() -> void:
	if _el.is_empty():
		return
	(_el["cd"] as Node3D).visible = false
	for n in _el["ru"]:
		(n as Node3D).visible = false
	(_el["tapa"] as Node3D).global_basis = (_el["b"] as Basis) * Basis(Vector3.RIGHT, -1.9)

func _abre_elias(fin: Callable) -> void:
	var b: Basis = _el["b"]
	var q: Vector3 = _el["q"]
	var pa := []
	for i in 4:
		pa.append({"p": (_el["ru"][i] as Node3D).global_position, "al": func():
			_el["v"][i] = (int(_el["v"][i]) + 1) % 10
			ms.son("gw_clic", q, -10.0, 5.0, 1.7)
			var tw := create_tween()
			tw.tween_method(_pinta_ruedas, 0.0, 1.0, 0.13)})
	tablero({"palancas": pa, "ojo": q + b * Vector3(0, 0.12, 0.26), "mira": q, "txt": "Toca cada rueda hasta su número", "tino": 0.09,
		"sol": func() -> int: return _cual(func(i): return _el["v"][i] != CLAVE[i], 4), "bien": func(_en: Array) -> bool: return _el["v"] == CLAVE,
		"fin": func():
			ms.son("gw_clac", q, 0.0, 10.0, 1.1)
			partida.vibrar(120, 0.9)
			_abierta_elias()
			partida.inventos.llevo["coctel"] = mini(partida.inventos.tope("coctel"), int(partida.inventos.llevo["coctel"]) + 1)
			partida.inventos.llevo["alcohol"] = mini(partida.inventos.tope("alcohol"), int(partida.inventos.llevo["alcohol"]) + 1)
			juego.historia.nota_extra("carta de Elías", "Para Rosa", "He puesto esta fecha para no olvidarme de cuándo dejé de tenerte, aunque siguieras sentada a mi lado.\n\nUna noche te cortaste picando cebolla. Te llevaste el dedo a la boca y no lo sacabas. Yo lo vi. Te di un trapo y seguí cenando.\n\nEso es lo que no me perdono. Que seguí cenando.\n\nLa niña pregunta por ti. Le digo que su madre tiene hambre. No es mentira.\n\nElías".replace("\\\n", "\n"))
			ms.dice(["Debajo de la carta, una botella con un trapo en el cuello. La preparó para la casa grande. No llegó a encenderla."], 1.0)
			fin.call()}, q + b * Vector3(0.1, 0.3, 0.25), 0.5)

# ================================================================================================== 5 · las cinco palancas
const CRUCE := [[0, 1], [1, 2, 3], [0, 3], [2, 4], [3, 4]]
const COLORES := ["rojo_v", "azul_v", "ama_v", "verde_v", "esfera"]
var _pa := {}
func _palancas() -> void:
	var q := ms.pared_en(["Instalaciones", "Pasillo del sótano", "Zona de mantenimiento", "Almacén"], 1.25, 0.22, 2.2)
	if q.is_empty():
		return
	var yaw := float(q[1])
	var b := Basis(Vector3.UP, yaw)
	var c := (q[0] as Vector3) + Vector3(0, 1.08, 0)
	ms.pon("cuadro_sotano", c, yaw)
	letrero("res://greywood/misiones/rotulos_cuadro.png", Vector2(1.02, 0.051), c + b * Vector3(0, 0.645, 0.022), yaw)
	var cu := []
	var pi := []
	for i in 5:
		cu.append(ms.pon("cuchilla", c + b * Vector3(-0.4 + 0.2 * i, 0.1, 0.03), yaw))
		pi.append(ms.pon("piloto", c + b * Vector3(-0.4 + 0.2 * i, 0.56, 0.034), yaw))
		for l in CRUCE[i]:
			# el cable de cada palanca, de su color, hasta las luces que mueve: se sigue con la vista
			var de := c + b * Vector3(-0.4 + 0.2 * i + 0.012 * (CRUCE[i].find(l) - 1), 0.285, 0.026)
			var a := c + b * Vector3(-0.4 + 0.2 * l + 0.012 * (i - 2) * 0.8, 0.47, 0.026)
			var h := 0.315 + 0.03 * i
			var pts := [de, c + b * Vector3((de - c).dot(b.x), h - 0.012, 0.03 + 0.002 * i), c + b * Vector3((de - c).dot(b.x) + signf(l - i) * 0.014, h, 0.032 + 0.002 * i), c + b * Vector3((a - c).dot(b.x) - signf(l - i) * 0.014, h, 0.032 + 0.002 * i), c + b * Vector3((a - c).dot(b.x), h + 0.012, 0.03 + 0.002 * i), a]
			ms.cable(pts, 0.0042, COLORES[i])
	_pa = {"c": c, "b": b, "cu": cu, "pi": pi, "s": [false, false, false, false, false], "l": [false, false, false, false, false]}
	_pinta_cuadro(1.0)
	ms.lista["palancas"] = {"n": "Las cinco palancas", "por": "Un cuadro viejo: cinco palancas, cinco luces, y ninguna va a una sola. Con las cinco encendidas, todo el sótano tendría luz a la vez.", "de": F.JUEGA, "a": F.DECIDE,
		"da": "El sótano entero encendido: durante un buen rato ella no puede apagarlo", "salta": func(): pass, "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR EL CUADRO", "t": "Mira el cuadro de las palancas", "d": String(q[2]) + ", sótano", "p": c + b * Vector3(0, 0.35, 0.05), "snd": "gw_clic",
			"dice": ["Una luz por cada sala de aquí abajo. Y los cables se cruzan: cada palanca mueve más de una."]},
		{"g": 1, "k": "hace", "txt": "MOVER LAS PALANCAS", "t": "Enciende las cinco luces a la vez", "d": String(q[2]) + ": sigue los cables de colores", "p": c + b * Vector3(0, 0.35, 0.05), "abre": _abre_palancas}]}

func _pinta_cuadro(k: float) -> void:
	for i in 5:
		var n: Node3D = _pa["cu"][i]
		var a := 0.0 if _pa["s"][i] else 1.15
		n.global_basis = (_pa["b"] as Basis) * Basis(Vector3.RIGHT, lerpf(float(n.get_meta("a", a)), a, k))
		if k >= 1.0:
			n.set_meta("a", a)
		var si := false
		for j in 5:
			si = si != (_pa["s"][j] and i in CRUCE[j])
		_pa["l"][i] = si
		for mi in (_pa["pi"][i] as Node3D).find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = _mat_piloto(si)

var _mp := {}
func _mat_piloto(si: bool) -> StandardMaterial3D:
	if not _mp.has(si):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.75, 0.5, 0.2) if si else Color(0.07, 0.05, 0.03)
		m.roughness = 0.2
		if si:
			m.emission_enabled = true
			m.emission = Color(1.0, 0.62, 0.24)
			m.emission_energy_multiplier = 1.6
		_mp[si] = m
	return _mp[si]

func _abre_palancas(fin: Callable) -> void:
	var c: Vector3 = _pa["c"]
	var b: Basis = _pa["b"]
	if not false in _pa["l"]:      # (venía resuelto de otra partida cargada antes)
		_pa["s"] = [false, false, false, false, false]
		_pinta_cuadro(1.0)
	var pl := []
	for i in 5:
		pl.append({"p": c + b * Vector3(-0.4 + 0.2 * i, 0.2, 0.09), "al": func():
			_pa["s"][i] = not _pa["s"][i]
			ms.son("interruptor", c, -2.0, 16.0, 0.7 + 0.05 * i)
			create_tween().tween_method(_pinta_cuadro, 0.0, 1.0, 0.14)
			_pinta_cuadro(0.0)
			juego.damian.oir(c, 6.0)})
	tablero({"palancas": pl, "tino": 0.12, "ojo": c + b * Vector3(0, 0.36, 1.14), "mira": c + b * Vector3(0, 0.29, 0), "txt": "Cada palanca mueve las luces de su cable. Enciende las cinco",
		"sol": func() -> int: return _cual(func(i): return _pa["s"][i] != [false, true, true, false, true][i], 5), "bien": func(_en: Array) -> bool: return not false in _pa["l"],
		"fin": func():
			partida.vibrar(200, 0.9)
			re.hechos["fijo_t"] = partida.tiempo + 260.0
			for cid in juego.elec.circuitos:
				if String(cid).begins_with("-1|") and not juego.elec.sala_encendida(cid):
					juego.elec.circuitos[cid]["on"] = true
					juego.interior.circ_on[cid] = true
			for it in juego.elec.interruptores:
				if String(it["c"]).begins_with("-1|"):
					juego.elec._poner_palanca(it, true)
			juego.interior.aplicar_estado()
			ms.son("gw_generador" if ZarekSonido.hay("gw_generador") else "impacto_metal", c, 2.0, 30.0, 1.1)
			ms.dice(["Las cinco. Todo el sótano a la vez. Y arriba, algo se ha quejado.", "No va a durar. Pero mientras dure, esto es mío."])
			fin.call()}, c + b * Vector3(0.2, 0.8, 0.7), 0.6)

# ================================================================================================== 6 · las guardianas
const LOSAS := [
	["brigida", "Brígida. «Nadie me enseñó a encenderlo. Aprendí a soplar»."],
	["marta", "Marta. «Mi nieta se apagó antes que el fuego»."],
	["juana", "Juana. «Bajé con mi abuela antes que con mi madre»."],
	["adela", "Adela. No hay frase. Solo una quemadura, y la última raya de la cuenta."],
	["clara", "Clara. «Mi hermana se quedó. Yo cerré por fuera, me fui y me cambié el apellido»."]]
var _gu := {}
func _guardianas() -> void:
	var q := ms.pared_en(["Cámara de los nombres", "Galería de las guardianas", "Cámara de las ofrendas"], 1.95, 0.34, 1.75)
	if q.is_empty():
		return
	var yaw := float(q[1])
	var b := Basis(Vector3.UP, yaw)
	var p: Vector3 = q[0]
	ms.pon("repisa_guardianas", p, yaw)
	juego._caja(p + b * Vector3(-0.15, 0.8, 0.14), Vector3(1.75, 1.6, 0.26), b)
	var ns := []
	for i in 5:
		var n := ms.pon("tablilla", p + b * Vector3(-0.55 + 0.27 * i, 0.01, 0.42), yaw)
		var l := letrero("res://greywood/misiones/nombre_%s.png" % LOSAS[i][0], Vector2(0.2, 0.25), n.global_position + b * Vector3(0, 0.145, 0.0245), yaw, Color.WHITE, n)
		l.owner = null
		ns.append(n)
	# por el suelo, desordenadas y apoyadas
	var or_ := [3, 0, 4, 2, 1]
	for i in 5:
		var n: Node3D = ns[i]
		n.global_position = p + b * Vector3(-0.72 + 0.3 * or_[i], 0.012, 0.36)
		n.global_basis = b * Basis(Vector3.RIGHT, -0.2)
	var si := []
	for i in 4:
		si.append(p + b * Vector3(-0.62 + 0.29 * i, 0.902, 0.15))
	si.append(p + b * Vector3(0.74, 0.622, 0.15))
	_gu = {"p": p, "b": b, "yaw": yaw, "n": ns, "s": si}
	ms.lista["guardianas"] = {"n": "De madre a hija", "por": "Cinco losas con nombre, tiradas por el suelo. En la pared, cuatro huecos seguidos y uno aparte.", "de": F.AGUA, "a": F.HOGUERA, "da": "La leña de las guardianas: la hoguera del final aguantará más",
		"salta": func(): _en_la_pared(), "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LAS LOSAS", "t": "Mira las losas de la cámara", "d": String(q[2]) + ", túneles", "p": p + b * Vector3(0, 0.7, 0.3), "sin_mano": true, "r": 2.6,
			"dice": ["Mujeres. Todas Varne. Cuatro huecos en fila y uno aparte, más bajo.", "Es una familia. De madre a hija."]},
		{"g": 1, "k": "hace", "txt": "ORDENAR LAS LOSAS", "t": "Coloca las losas de madre a hija", "d": String(q[2]) + ": lo que dejó escrito cada una dice cuándo vivió", "p": p + b * Vector3(0, 0.7, 0.3), "r": 2.6, "abre": _abre_guardianas}]}

func _en_la_pared() -> void:
	if _gu.is_empty():
		return
	for i in 5:
		(_gu["n"][i] as Node3D).global_transform = Transform3D(_gu["b"], _gu["s"][i])

func _abre_guardianas(fin: Callable) -> void:
	var p: Vector3 = _gu["p"]
	var b: Basis = _gu["b"]
	var pz := []
	var si := []
	for i in 5:
		pz.append({"n": _gu["n"][i], "txt": LOSAS[i][1], "lejos": 0.46, "cen": Vector3(0, 0.14, 0), "cl": Vector3(0, 0.14, 0)})
		si.append({"p": _gu["s"][i], "yaw": _gu["yaw"]})
	tablero({"piezas": pz, "sitios": si, "ojo": p + b * Vector3(0.05, 1.4, 1.72), "mira": p + b * Vector3(0.05, 0.5, 0.15), "txt": "De la primera a la última. Una de ellas no va en la fila", "alza": b * Vector3(0, 0, 0.14),
		"cambia": func(): ms.son("gw_piedra" if ZarekSonido.hay("gw_piedra") else "impacto_madera", p, -10.0, 9.0, 1.3),
		"sol": [0, 1, 2, 3, 4], "bien": func(en: Array) -> bool: return en == [0, 1, 2, 3, 4], "mal": func(en: Array): fallo(en, [0, 1, 2, 3, 4]),
		"fin": func():
			partida.vibrar(220, 0.9)
			juego.player.shake(0.8)
			re.hechos["lena"] = true
			re.hechos["clara"] = true
			ms.son("gw_piedra" if ZarekSonido.hay("gw_piedra") else "tablon", p, 2.0, 18.0, 0.6)
			ms.dice(["Clara. Mi abuela se llamaba Clara. Nunca nos dijo de dónde venía.", "Cerraba las puertas dos veces. Y no dejaba que se apagara la lumbre. Jamás.", "No nos ha tocado esta casa por suerte. Somos de aquí.", "Detrás de la fila hay leña seca, atada con cuerda vieja. Para la que viniera después."])
			fin.call()}, p + b * Vector3(0, 1.1, 1.0), 1.5)
