extends Node3D
class_name GwAlma
## EL ALMA. Quiénes eran. Cosas suyas repartidas por la casa, cada una en su sitio: al mirarlas, Evan recuerda algo (dos o tres frases, sin parar el
## juego) o lee un papel. No cierran el paso: son lo que hace que duela. La historia es la misma (documento «La cena»); aquí se cuenta a las personas.
##   Inés: la hermana mayor; un año sin hablarse, y vino porque Evan insistió. Tres toques: «estoy aquí». Él contestaba con uno; ella, con dos: «duérmete».
##   Tomás: esconde lo que vale algo. Un anillo para Nora (misión «anillo»). Nora: ata cintas a lo que no quiere perder. Abel: nunca sale en las fotos.
##   Damian: un niño al que nadie midió más. Adela: la madre, antes.
## Lo encontrado alimenta las preguntas del diario (preguntas.gd). `CONTESTAR`: al final, un golpe en la piedra, y lo que contesta.

const F := GwRelato.F
const GENTE := {"ines": "Inés", "tomas": "Tomás", "nora": "Nora", "abel": "Abel", "damian": "Damian", "adela": "Adela"}
## id: [de quién, desde qué fase, sala, modelo, alto o largo (metros, 0 = como viene), botón, frases, [título y texto del papel]]
const COSAS := {
	"carta": ["ines", F.RADIO, "Vestíbulo y escalera principal", "greywood/hogar/carta_abierta", 0.0, "LEER LA CARTA", [], ["La carta que nos trajo aquí", "«Estimados señores Evan e Inés:\n\nLes comunico que han heredado una casa. Vengan pronto a verla. Pueden traer amigos.»\n\nDebajo, el bolígrafo de Inés: «¿Herencia de quién? Mamá no tenía a nadie. No me gusta».\n\nY debajo, el mío: «Un fin de semana. Por favor. Hace un año que no hacemos nada juntos»."], "No quería venir. Insistí yo."],
	"camas": ["ines", F.PUERTA, "Dormitorio de invitados", "greywood/hogar/cepillo_pelo", 0.0, "MIRAR EL CEPILLO", ["El cepillo de Inés. Subió a hacer las camas mientras nosotros descargábamos.", "La mía, pegada a la pared. De niño me caía. Han pasado veinte años y lo sigue haciendo."]],
	"movil": ["ines", F.LLAVE, "Salón", "greywood/objetos/o_movil", 0.15, "MIRAR EL MÓVIL", ["El móvil de Inés. Sin cobertura, y la batería en rojo. Hay un mensaje para mí, sin enviar.", "«Perdona por lo del entierro de mamá. Tenías razón. No sé cómo decírtelo a la cara». Es de marzo.", "Lo llevaba escrito desde marzo."]],
	"naipes": ["tomas", F.PUERTA, "Salón", "greywood/hogar/naipes", 0.0, "MIRAR LAS CARTAS", ["La baraja de Tomás. Las cartas están marcadas, y mal: se notan desde lejos.", "Hacía trampas para que ganara Nora. Creía que nadie se daba cuenta."]],
	"lista": ["nora", F.PUERTA, "Pasillo trasero", "greywood/hogar/papeles_suelo", 0.22, "LEER LA LISTA", [], ["Una lista de Nora", "Cosas que mirar antes de vender la casa:\n\n1. Tejado.\n2. Humedades. (Todas.)\n3. ¿Quién riega las plantas del porche?\n4.\n\nEl cuatro está vacío."], "¿Quién las riega? Lo vio la primera, y nos reímos."],
	"faltan": ["abel", F.FLASH, "Buhardilla", "zarek/objetos/obj_old_book_3", 0.0, "LEER LA LIBRETA", [], ["La libreta de Abel", "Fotos que me faltan:\n\n— El faro con niebla.\n— Mi padre dormido.\n— Inés riéndose. (Siempre se tapa la boca.)\n— Nosotros cinco, sin que nadie pose.\n\nLa tercera está tachada, con la fecha de anoche. Al lado: «Por fin»."], "Nunca salía en ninguna. Decía que alguien tenía que mirar."],
	"sobre": ["abel", F.LUZ, "Habitación cerrada de la torre", "zarek/objetos/obj_envelope", 0.2, "ABRIR EL SOBRE", [], ["Un sobre con mi nombre", "Dentro hay una foto. Inés y yo en los escalones del porche, anoche, riéndonos de algo. Ella no se tapa la boca.\n\nDetrás, la letra de Abel:\n\n«Para cuando se vuelvan a enfadar»."], "Me la guardo. Aquí, donde no se moje."],
	"dibujo": ["damian", F.TALLER, "Pasillo del sótano", "", 0.0, "MIRAR EL DIBUJO", ["Un dibujo con ceras. Estamos los cinco, a la mesa. Cada uno con su nombre.", "Y uno más, de pie, sin plato. «Yo». «La cena de los primos».", "¿Primos?"]],
	"medidas": ["damian", F.PUERTA, "Antigua habitación de Damian", "", 0.0, "MIRAR LAS RAYAS", ["Rayas a lápiz, una por año. Su padre lo medía contra la pared.", "A los doce se acaban. «Papá, ¿y ahora quién me mide?»."]],
	"informe": ["damian", F.FLASH, "Archivo", "greywood/hogar/cartas_correo", 0.0, "LEER EL INFORME", [], ["Informe del médico (1931)", "«El niño presenta frialdad, falta de pulso y manchas en la espalda propias de…»\n\nLa frase está tachada.\n\n«No tiene explicación. Camina y habla. Me ha enseñado sus dibujos. Volveré el jueves con un compañero.»\n\nNo hay más informes."], "Sin pulso. Con siete años."],
	"libreta": ["damian", F.LLAVE, "Cocina", "zarek/objetos/obj_old_book_5", 0.0, "LEER LA LIBRETA", [], ["Libreta de Damian", "«lunes: carne. martes: nada. miércoles: velas no, a mamá no le gustan. jueves: lavarla.»\n\nEn la última página, con la misma letra de las cartas:\n\n«Han venido cinco. Mamá dice que a los dos hermanos no los toque. Los otros son para la despensa.»"], "A los dos hermanos no los toque."],
	"padre": ["damian", F.CAJA, "Oficina del padre", "zarek/objetos/obj_scroll", 0.24, "LEER LA NOTA", [], ["Nota del padre a Damian", "«Hijo: la he encadenado abajo. No es tu madre. No le des la mano, no la mires, y sobre todo no la sueltes, aunque te lo pida llorando.\n\nY perdóname por lo del catorce de julio. Debí enterrarte.»\n\nLa última frase está rodeada muchas veces, con un signo de interrogación."], "No lo entendió. No lo ha entendido nunca."],
	"telegrama": ["adela", F.PUERTA, "Biblioteca", "zarek/objetos/obj_seal_and_letter", 0.2, "LEER EL TELEGRAMA", [], ["Telegrama (1921)", "«HIJA STOP NO DEJES QUE CONSTRUYA AHÍ STOP SI YA HA CONSTRUIDO BAJA LA LEÑA TODAS LAS NOCHES STOP QUE NO SE APAGUE STOP NO SE LO CUENTES STOP TU MADRE»"], ""],
	"espejo": ["adela", F.FLASH, "Baño de los padres", "greywood/hogar/carta_abierta", 0.0, "LEER LA HOJA", [], ["Hoja arrancada", "«Hoy me he visto en el espejo del baño y estaba sonriendo.\n\nYo no estaba sonriendo.»"], ""],
	"invierno": ["adela", F.INES, "Pasillo de la segunda planta", "zarek/muebles/standing_picture_frame_02", 0.0, "MIRAR LA FOTO", ["El pueblo entero, con nieve hasta las rodillas. Están en los huesos. «El invierno en que Adela nos dio de comer a todos».", "Hay cuarenta y una personas. Alguien ha ido poniendo una cruz encima de cada una."]],
	"cuenta": ["adela", F.AGUA, "Cámara de las ofrendas", "zarek/objetos/obj_old_book_4", 0.0, "MIRAR EL CUADERNO", ["Una raya por noche. La cuenta de la leña. Empieza en 1921 y no falta ninguna.", "Hasta el once de julio de 1924. A partir de ahí, la hoja está en blanco. Se puso enferma. Solo eso."]],
}
var juego: Node3D
var partida: GwPartida
var re: GwRelato
var ms: GwMisiones
var _n := {}
var _t := 1.0
var _sin := {}

func construir(j: Node3D, p: GwPartida, r: GwRelato) -> void:
	juego = j
	partida = p
	re = r
	ms = r.mis
	_anillo()

func visto(id: String) -> bool:
	return re.hechos.has("al_" + id)

## Cuántos recuerdos de alguien se tienen y cuántos hay.
func de(quien: String) -> Array:
	var l := COSAS.keys().filter(func(k): return COSAS[k][0] == quien)
	var si := l.filter(func(k): return visto(k)).size()
	var n := l.size()
	if quien == "tomas" or quien == "nora":
		n += 1
		si += int(ms.hecha("anillo"))
	if quien == "ines":
		n += 1
		si += int(re.hechos.has("al_mano"))
	return [si, n]

func todos() -> Array:
	var a := 0
	var b := 0
	for q in GENTE:
		var x := de(q)
		a += int(x[0])
		b += int(x[1])
	return [a, b]

# ================================================================================================== ponerlos y mirarlos
func tick(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.35
	for id in COSAS:
		var c: Array = COSAS[id]
		if _n.has(id) or _sin.has(id) or visto(id) or re.fase < int(c[1]):
			continue
		_pon(id)
		return

func _pon(id: String) -> void:
	var c: Array = COSAS[id]
	if String(c[3]) == "":
		_pared(id)
		return
	var k := "al_" + id
	var p: Vector3 = ms.sitios.get(k, Vector3.INF)
	if p == Vector3.INF:
		p = busca_sitio(id)
	if p == Vector3.INF:
		_sin[id] = true
		return
	ms.sitios[k] = p
	var n := ms.pon(String(c[3]), p, float(hash(id) % 628) / 100.0, self)
	if n == null:
		_sin[id] = true
		return
	if float(c[4]) > 0.0:
		var ca := GwPuertas._caja(n)
		n.scale *= float(c[4]) / maxf(ca.size.x, maxf(ca.size.y, ca.size.z))
	_n[id] = {"n": n, "p": p + Vector3(0, 0.05, 0)}

func busca_sitio(id: String) -> Vector3:
	var c: Array = COSAS[id]
	var p := Vector3.INF
	if JUNTO.has(id):
		p = _sobre(JUNTO[id])
	if p == Vector3.INF and id == "sobre":
		if re.abel.abel_p == Vector3.INF:
			return p
		p = re.abel.abel_p + (GwAbel.TORRE_Q - re.abel.abel_p).normalized().rotated(Vector3.UP, 0.9) * 0.62 + Vector3(0, 0.012, 0)
	if p == Vector3.INF:             # encima de un mueble si se puede: por el suelo parecían basura
		for i in 40:
			var q: Vector3 = juego.terror._encima_de_algo(String(c[2]))
			if q == Vector3.INF:
				break
			if partida.armas.alcanzable(q, String(c[2])):
				partida.armas._usados.append(q)
				p = q
				break
	if p == Vector3.INF:
		p = partida.armas.sitio(String(c[2]))
	return p

## Encima de qué mueble (x, z): cada cosa donde alguien la dejaría.
const JUNTO := {"carta": Vector3(-3.1, 1.2, 8.1), "camas": Vector3(3.47, 4.8, 7.9), "movil": Vector3(-8.0, 1.2, 5.6), "naipes": Vector3(-12.1, 1.2, 9.9), "faltan": Vector3(-9.3, 8.3, -8.3), "telegrama": Vector3(-8.5, 1.2, -6.2),
	"invierno": Vector3(2.35, 4.8, 8.2), "informe": Vector3(-1.3, 8.3, 5.3)}
func _sobre(c: Vector3) -> Vector3:
	var w := juego.get_world_3d().direct_space_state
	for i in 60:
		var q := c + Vector3(randf_range(-0.42, 0.42), 0, randf_range(-0.42, 0.42)) * minf(1.0, 0.2 + i * 0.03)
		var h := w.intersect_ray(PhysicsRayQueryParameters3D.create(q + Vector3(0, 0.9, 0), q - Vector3(0, 0.12, 0), 1))
		if h.is_empty() or (h["normal"] as Vector3).y < 0.95:
			continue
		var p: Vector3 = h["position"]
		if juego.lleno and juego.lleno.ocupado(p) or juego.orden and not juego.orden.hueco(p, 0.1, 0.16):
			continue
		return p
	return Vector3.INF

func _pared(id: String) -> void:
	var c: Array = COSAS[id]
	var alto: float = {"dibujo": 0.36, "medidas": 1.5}[id]
	var tam: Vector2 = {"dibujo": Vector2(0.5, 0.356), "medidas": Vector2(0.4, 1.43)}[id]
	var q := ms.pared(String(c[2]), tam.x + 0.2, 0.15, 2.0)
	if q.is_empty():
		_sin[id] = true
		return
	var b := Basis(Vector3.UP, float(q[1]))
	var p := (q[0] as Vector3) + Vector3(0, 1.45 if id == "dibujo" else 0.86, 0) + b * Vector3(0, 0, 0.012)
	var tex: String = {"dibujo": "res://greywood/misiones/dibujo_primos.jpg", "medidas": "res://greywood/misiones/marcas_altura.png"}[id]
	ms.c.letrero(tex, tam, p, float(q[1]), Color(0.8, 0.78, 0.74) if id == "dibujo" else Color.WHITE, self)
	_n[id] = {"n": null, "p": p + (Vector3(0, 0.45, 0) if id == "medidas" else Vector3.ZERO), "alto": alto}

func puntos() -> Array:
	var r := []
	var o: Vector3 = juego.player.camera.global_position
	for id in _n:
		if visto(id) or (_n[id]["p"] as Vector3).distance_to(o) > 4.0:
			continue
		r.append(re._pt("alma_" + id, _n[id]["p"], String(COSAS[id][5]), 2.1, 0.5))
	if re.fase == F.PREPARA and re.hechos.has("al_mano") and not re.hechos.has("contestado"):
		r.append(re._pt("alma_contesta", GwSeis.C + Vector3(0, 0.1, 0), "CONTESTAR A INÉS", 2.6, 0.5))
	if re.fase == F.PREPARA and re.hechos.has("apartada") and not re.hechos.has("al_mano"):
		r.append(re._pt("alma_mano", re.parte6.ines.global_position + Vector3(0, 0.2, 0), "MIRAR QUÉ TIENE EN LA MANO", 2.2, 0.2))
	return r

func usar(o: Dictionary) -> bool:
	var id := String(o["id"])
	if not id.begins_with("alma_"):
		return false
	id = id.trim_prefix("alma_")
	match id:
		"contesta":
			_contesta()
			return true
		"mano":
			re.hechos["al_mano"] = true
			if juego.evan:
				juego.evan.mano.toca(o["p"], 1.4)
			juego.historia.nota_extra("último papel de Inés", "En la mano de Inés", ULTIMO)
			_dice_quien("ines")
			partida.guardar()
			return true
	if not COSAS.has(id):
		return false
	var c: Array = COSAS[id]
	re.hechos["al_" + id] = true
	if juego.evan:
		juego.evan.mano.toca(o["p"], 1.3)
	if c.size() > 7:
		juego.historia.nota_extra("al " + id, String(c[7][0]), String(c[7][1]))
		if c.size() > 8 and String(c[8]) != "":
			_al_cerrar(String(c[8]))
	else:
		ZarekSonido.en(juego, "pagina", o["p"], -12.0, 5.0)
		ms.dice(c[6])
	_dice_quien(String(c[0]))
	partida.guardar()
	return true

## Lo que piensa al levantar la vista del papel.
func _al_cerrar(t: String) -> void:
	while is_inside_tree() and juego.historia.panel.visible:
		await get_tree().create_timer(0.3).timeout
	if is_inside_tree():
		juego.aviso(t)

func _dice_quien(q: String) -> void:
	var x := de(q)
	partida.renglon("Un recuerdo de %s · %d de %d" % [GENTE[q], x[0], x[1]], 4.0)

# ================================================================================================== el anillo de Tomás
const CAJA_T := Vector3(1.15, 0.8, 8.35)
var _an := {}
func _anillo() -> void:
	var ca := ms.pon("greywood/objetos/o_caja_herramientas", CAJA_T, 0.7)
	var mano := func() -> Vector3: return re.nora_p + Vector3(0, 0.42, 0) + re.nora_d * 0.42
	ms.lista["anillo"] = {"n": "Lo que Tomás escondía", "por": "Tomás siempre tapa lo que vale algo. Su caja de herramientas pesa menos de lo que debería.", "de": F.LLAVE, "a": F.CUEVA, "da": "Nora lo lleva puesto. Y tú aguantas más: ya no huyes solo por ti", "si": func(): return ca != null, "pasos": [
		{"g": 0, "k": "mira", "txt": "REGISTRAR LA CAJA DE TOMÁS", "t": "Registra la caja de herramientas de Tomás", "d": "Vestíbulo, junto a la puerta principal", "p": CAJA_T + Vector3(0, 0.2, 0), "r": 2.0, "snd": "impacto_metal", "al": _coge_anillo,
			"dice": ["Debajo de la bandeja, donde esconde lo que vale algo: una cajita azul. Un anillo.", "Y un papel, para él mismo: «El domingo, en la comida. No antes, que se me nota».", "Hoy es sábado."]},
		{"g": 1, "k": "hace", "txt": "PONERLE EL ANILLO", "t": "Dale a Nora el anillo de Tomás", "d": "Donde la encontraste, en el bosque", "p": mano, "r": 2.6, "si": func(): return re.hechos.has("nora"), "abre": _pone_anillo}],
		"salta": func(): re.hechos["valor"] = true}
	var l := []
	for q in ms.lista["anillo"]["pasos"]:
		l.append(false)
	ms.hecho_["anillo"] = l
	ms.orden.append("anillo")

func _coge_anillo() -> void:
	if not "anillo de Tomás" in juego.historia.llevo:
		juego.historia._dar("anillo de Tomás")

func _pone_anillo(fin: Callable) -> void:
	var m: Vector3 = re.nora_p + Vector3(0, 0.3, 0) + re.nora_d * 0.42
	var h := ms.ante(m, 1.0, 0.0) - m
	var ca := ms.pon("anillo", m + h * 0.3 + Vector3(0.0, 0.18, 0), 0.0)
	ca.scale = Vector3.ONE * 1.35
	ms.c.alumbra(m + h * 0.5 + Vector3(0, 0.6, 0), 0.4)
	re.gesto.abrir({"id": "tablero", "tipo": "arrastra", "meta": 1.0, "radio": 0.05, "alcance": 0.8, "ojo": m + h * 0.62 + Vector3(0, 0.55, 0), "mira": m, "txt": "Pónselo. Despacio", "piezas": [{"n": ca, "a": m + Vector3(0, 0.04, 0), "peso": 4.0}],
		"fin": func():
			ms.c.apaga()
			ca.queue_free()
			juego.historia.llevo.erase("anillo de Tomás")
			juego.historia._actualizar_llevo()
			re.hechos["valor"] = true
			if juego.ambiente:
				juego.ambiente.callar(9.0)
			ms.dice(["Es de Tomás. Iba a dártelo el domingo.", "Le queda bien. Le había medido el dedo con un trozo de cinta roja, seguro.", "Ella lo sabía. Claro que lo sabía. Se le nota todo."])
			fin.call(),
		"deja": func():
			ms.c.apaga()
			ca.queue_free()})

# ================================================================================================== tres toques
const ULTIMO := "Evan:\n\nSi lees esto, has bajado. Te conozco.\n\nDe pequeños daba tres golpes en tu pared para que supieras que no estabas solo. Esta noche los he dado y no has contestado, y me he alegrado. Sigues dormido. Sigues escondido.\n\nNo tienes la culpa de que viniéramos. Anoche me reí. Hacía un año que no me reía.\n\nNo me lleves en brazos. Quema esto y corre.\n\nTres golpes.\n\nInés"

## Un golpe en la piedra. Y después de un rato, desde abajo, dos.
func _contesta() -> void:
	var c := GwSeis.C + Vector3(0, 0.05, 0)
	var h := ms.ante(c, 1.0, 0.0) - c
	re.gesto.abrir({"id": "mano", "tipo": "golpes", "meta": 1.0, "ojo": c + h * 0.7 + Vector3(0, 0.8, 0), "mira": c, "txt": "Un golpe: «te oigo»", "snd": "",
		"fin": func():
			re.hechos["contestado"] = true
			ZarekSonido.en(juego, "golpe_madera", c, -4.0, 14.0, 0.62)
			partida.vibrar(90, 0.9)
			if juego.ambiente:
				juego.ambiente.callar(14.0)
			juego.aviso("Uno. Te oigo.")
			var t := get_tree()
			t.create_timer(6.5, false).timeout.connect(func():
				for i in 2:
					t.create_timer(0.5 * i, false).timeout.connect(func():
						ZarekSonido.en(juego, "golpe_madera", c - Vector3(0, 0.6, 0), -14.0, 12.0, 0.5)
						partida.vibrar(60, 0.5)))
			t.create_timer(9.4, false).timeout.connect(func(): juego.aviso("Dos. «Duérmete». Era lo que contestaba ella. Siempre."))
			t.create_timer(14.5, false).timeout.connect(func(): juego.aviso("Venía de debajo."))
			partida.guardar()})
