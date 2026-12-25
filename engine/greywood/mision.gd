class_name GwMision
extends CanvasLayer
## La misión, siempre clara. Un chico de 18 años lo jugó y se perdió: la frase salía pequeña y desaparecía a los 11 segundos.
## - al cambiar de misión, un cartel grande en el centro (qué hacer, dónde, qué parte y por qué paso va). SE QUEDA hasta que lo tocas
##   (o hasta que hay peligro; si no lo tocas en un buen rato se aparta a la izquierda y se queda abierto ahí);
## - al cumplirla, la tarjeta se abre sola, se tacha con lápiz rojo y sale el visto. Los toques los lee burbujas.gd;
## - después se encoge hasta una BURBUJA pequeña arriba a la izquierda (pedido por el usuario: que la pantalla quede limpia). Lleva una
##   flecha que gira hacia la siguiente puerta o escalera del camino. Al tocarla se abre: qué, dónde y a cuántos metros; se cierra sola;
## - si pasan 30 s sin acercarte (la burbuja late), o si tocas la burbuja, una marca en el mundo sobre la puerta o la escalera por la que hay que ir;
## - las primeras veces que te persiguen, la burbuja se abre sola: ESCÓNDETE y la marca lleva al escondite más cercano.
## `meta()` es la única lista de misiones: frase en claro, sitio y punto exacto. Ajustes: MARCA DEL CAMINO (guia).
const F := GwRelato.F
const PLANTA := {"-2": "túneles", "-1": "sótano", "0": "1.ª planta", "1": "2.ª planta", "2": "3.ª planta", "ext": "bosque"}
const ORDEN := ["-2", "-1", "0", "1", "2"]
const CREMA := Color(0.96, 0.92, 0.82)
const ORO := Color(1.0, 0.83, 0.45)
const ROJO := Color(1.0, 0.36, 0.28)

var juego: Node3D
var partida: GwPartida
var actual := {}             # la misión de ahora: {t, d, p, lv, id, urge}
var guia := 1                # 0 siempre, 1 si me pierdo, 2 nunca
var ruta_m := INF            # lo que falta andando, en metros
var hito := Vector3.INF      # la siguiente puerta o escalera del camino
var hito_txt := ""
var persecuciones := 0       # las que ya se le han explicado
var _tarjeta: PanelContainer
var _t: Label
var _d: Label
var _flecha: Control
var _cartel: PanelContainer
var _ct: Label
var _cd: Label
var _cola := {}
var _t_cartel := -1.0
var _marca: Control
var _t_marca := 0.0
var _t_ruta := 0.0
var _t_meta := 0.0
var _mejor := INF
var _t_perdido := 0.0
var _id := ""
var _persigue := false
var _yaw := 0.0
var _brillo := 0.0
const BUR := 74.0
const ESPERA := 24.0         # lo que aguanta el cartel en el centro si nadie lo toca
const BUR_P := Vector2(20, 32)
var _abierta := 0.0          # segundos que le quedan abierta
var _abre := 0.0             # 0 burbuja, 1 tarjeta
var _late := 0.0
var _p_cartel := Vector2.INF
var _t_toque := -1.0
var _reloj := 0.0
var _fin_cartel := INF       # en qué segundo empieza a encogerse
var _t_hecho := -1.0         # tachando la que se acaba de cumplir
var _pend := {}              # la que espera a que se tache la otra
var _fase_v := -1
var _vistas := {}
var _tacha: Control
var _pt: Label
var _pc: Label
var _pies: Array = []

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	layer = 64
	_marca = Control.new()
	_marca.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marca.draw.connect(_dibuja_marca)
	add_child(_marca)
	_tarjeta = _panel(0.80, 34)
	var es: StyleBoxTexture = _tarjeta.get_theme_stylebox("panel")
	es.content_margin_left = BUR * 0.5 + 20.0
	es.content_margin_right = 58
	_tarjeta.position = BUR_P + Vector2(BUR * 0.5, 0)
	_tarjeta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tarjeta)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tarjeta.add_child(v)
	_tarjeta.custom_minimum_size.y = BUR
	_pt = _letra(23, ROJO, v)
	_t = _letra(34, CREMA, v)
	_t.custom_minimum_size.x = 470
	_t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_d = _letra(26, ORO, v)
	_d.custom_minimum_size.x = 470
	_d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tacha = Control.new()      # el lápiz que la tacha, y la equis de la esquina
	_tacha.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tacha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tacha.draw.connect(_dibuja_tacha)
	_t.add_child(_tacha)
	# la burbuja, por encima de la tarjeta que sale de ella
	_flecha = Control.new()
	_flecha.position = BUR_P
	_flecha.size = Vector2(BUR, BUR)
	_flecha.pivot_offset = Vector2(BUR, BUR) * 0.5
	_flecha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flecha.draw.connect(_dibuja_flecha)
	add_child(_flecha)
	_tarjeta.visible = false
	_cartel = _panel(0.90, 30)
	var ec: StyleBoxTexture = _cartel.get_theme_stylebox("panel")
	ec.content_margin_top = 40
	ec.content_margin_bottom = 48
	_cartel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_cartel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_cartel.offset_top = 128
	_cartel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartel.modulate.a = 0.0
	add_child(_cartel)
	var w := VBoxContainer.new()
	w.add_theme_constant_override("separation", 4)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartel.add_child(w)
	var c := _letra(26, ROJO, w)
	c.text = "nueva misión"
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pc = _letra(25, ORO, w)
	_pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ct = _letra(56, CREMA, w)
	_ct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ct.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ct.custom_minimum_size.x = 760
	_cd = _letra(33, ORO, w)
	_cd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cd.custom_minimum_size.x = 760
	var pie := _letra(24, ORO, w)
	pie.text = "tócala para guardarla"
	pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pies = [pie]

func _panel(a: float, radio: int) -> PanelContainer:
	var n := PanelContainer.new()
	n.add_theme_stylebox_override("panel", GwArte.papelito("nota", Vector2(52, 34) if radio < 32 else Vector2(32, 25), a))
	return n

func _letra(tam: int, col: Color, en: Control) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", GwArte.mano())
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", {CREMA: GwArte.TINTA, ORO: Color(0.21, 0.135, 0.08), ROJO: GwArte.TINTA_ROJA}[col])
	l.add_theme_constant_override("line_spacing", -4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en.add_child(l)
	return l

func letras() -> Array:
	return [_d, _ct, _cd]

# ================================================================================================== qué hay que hacer
func _m(t: String, d: String, p := Vector3.INF) -> Dictionary:
	return {"t": t, "d": d, "p": p}

## Si la puerta sigue cerrada, el sitio es la puerta (por el lado de Evan); si no, el de dentro.
func _tras(id: String, dentro: Vector3) -> Vector3:
	var x: Dictionary = juego.puertas.por_id(id)
	if x.is_empty() or bool(x["abierta"]):
		return dentro
	var c: Vector3 = juego.puertas.centro(x) - Vector3(0, 1.1, 0)
	var n := Vector3(-float(x["u"][1]), 0, float(x["u"][0])) * 0.7
	var sala := _sala(dentro)
	if _sala(juego.player.global_position) == sala:
		return dentro
	return c + n if _sala(c + n) != sala else c - n

func _sala(p: Vector3) -> String:
	return String(juego._donde(p)).get_slice(" · ", 0)

func _lleva(k: String) -> bool:
	return int(partida.inventos.llevo.get(k, 0)) > 0

## La misión de ahora mismo, en claro. {} = ninguna.
func meta() -> Dictionary:
	var re: GwRelato = partida.relato
	if re == null or not re.activa or partida.explorar or partida.sin_nombres:
		return {}
	if partida.preso:
		return _m("Suéltate de la silla", "Toca USAR muchas veces seguidas")
	var ac: GwAcertijos = partida.acertijos
	var pl: Vector3 = juego.player.global_position
	var fuera := _lv(pl) == "ext"
	match re.fase:
		F.ARMARIO:
			return _m("No hagas ruido", "Estás dentro de un armario. Espera a que se vaya")
		F.SALIR:
			return _m("Lee el papel", "Toca LEER EL PAPEL")
		F.MESA:
			return _m("Busca a tu hermana Inés en el comedor", "Sigue la flecha", GwRelato.MOCHILA + Vector3(-3.4, 0, -1.6))
		F.RADIO:
			return _m("Coge tu mochila", "Comedor, al otro lado de la mesa", GwRelato.MOCHILA)
		F.PUERTA:
			return _m("Mira si la puerta principal se abre", "Vestíbulo", GwRelato.CADENA)
		F.LLAVE:
			var dm: GwDamian = juego.damian
			if dm.trabaja() and dm.planta == "0":
				return _m("Quítale la llave por la espalda", "Está trabajando de espaldas. Acércate AGACHADO", dm.global_position)
			return _m("Consigue la llave del taller: la lleva Damian al cinto", "Escóndete y espera a que se ponga a trabajar en la cocina", GwRelato.OLLA + Vector3(2.4, 0, 3.0))
		F.TALLER:
			return _m("Coge la cizalla del taller de Damian", "Taller, en el sótano", _tras(GwRelato.P_TALLER, GwRelato.MESA_SEG))
		F.CORTAR:
			return _m("Corta la cadena de la puerta principal", "Vestíbulo", GwRelato.CADENA)
		F.ROTA:
			return _m("Sal por la ventana del lavadero", "La cizalla se ha roto. Nora tiene la pieza y salió por ahí", GwRelato.VENTANA + Vector3(0.9, 0, 0))
		F.BOSQUE:
			if re.hechos.has("nora"):
				return _m("Abre la mochila de Nora", "Junto a ella", re.nora_p)
			return _m("Sigue las cintas rojas de Nora", "Están atadas en los árboles", _cinta(GwCaza.SENDA, pl))
		F.VUELTA:
			return _m("Vuelve a la casa", "Por la ventana del lavadero", Vector3(4.6, 0, -12.0))
		F.POZO:
			if re.hechos.has("cuerda_pozo"):
				return _m("Baja por la cuerda del pozo", "Pozo", GwMundo.POZO)
			if _lleva("cuerda"):
				return _m("Ata la cuerda al pozo", "Pozo, al oeste de la casa", GwMundo.POZO)
			return _m("Busca una cuerda para bajar al pozo", "Cabaña del cazador, en el bosque", GwMundo.CABANA)
		F.AGUA:
			return _m("Sigue el túnel hasta la casa", "Siempre hacia delante", Vector3(-0.5, -2.6, -9.6) if pl.z > -30.5 and pl.x > -13.0 else Vector3(-13.0, -8.0, -27.9))
		F.CASA:
			return _m("Corta el último eslabón de la cadena", "Puerta principal", GwRelato.CADENA)
		F.FLASH:
			return _m("Sube a la torre a buscar a Abel", "Torre", _tras("2:-8.5:2", GwAbel.TORRE_Q))
		F.CAJA:
			return _m("Mira la caja fuerte del despacho", "La llave de la torre está dentro", _tras("0:-10:2", ac.sitios.get("caja", Vector3(-10, 0.8, 0))))
		F.CUNA:
			return _m("Lee la fecha de la cuna", "Cuarto de la madre. Ella está dentro: ve AGACHADO", _tras("1:-4:5.5", ac.sitios.get("cuna", Vector3(-9, 4.4, 6))))
		F.ABRIR:
			return _m("Abre la caja fuerte: 14 · 7 · 24", "Despacho", ac.sitios.get("caja", Vector3(-10, 0.8, 0)))
		F.TORRE:
			if re.hechos.has("abel"):
				return _m("Coge la cámara de Abel", "Junto a él", re.abel.abel_p)
			return _m("Abre la torre y busca a Abel", "Ya tienes la llave", _tras("2:-8.5:2", GwAbel.TORRE_Q))
		F.LUZ:
			for f in ac.fusibles:
				return _m("Busca el fusible de %d" % int(f["a"]), "%s. Hacen falta dos para dar luz a la torre" % _sala(f["p"]), f["p"])
			return _m("Pon los fusibles en el cuadro eléctrico", "Instalaciones", ac.sitios.get("fusibles", GwInes.GEN))
		F.REVELAR:
			return _m("Revela las fotos de Abel", "Torre", ac.sitios.get("revelado", GwAbel.TORRE_Q))
		F.INES:
			return _m("Baja al sótano a buscar a Inés", "Puerta de hierro", _tras("-1:4.5:1", GwInes.ZAPATO))
		F.GENERADOR:
			return _m("Mira el generador", "La puerta de hierro no abre sin corriente", GwInes.GEN)
		F.BATERIA:
			if re.hechos.has("bateria_c"):
				return _m("Pon la batería en el generador", "Instalaciones", GwInes.GEN)
			if not fuera and not re.hechos.has("tablas_fuera") and re.hechos.get("clavada", false):
				return _m("Arranca las tablas de la ventana del lavadero", "Hay que salir a por una batería", GwRelato.VENTANA + Vector3(0.9, 0, 0))
			return _m("Saca la batería del coche lleno de polvo", "Abre el capó. Está entre los árboles", re.parte5.sitio_coche())
		F.LLENAR:
			if _lleva("gasolina"):
				return _m("Echa la gasolina en el generador", "Instalaciones", GwInes.GEN)
			if not re.hechos.has("gas_tomas"):
				return _m("Busca gasolina para el generador", "Guardarropa, detrás de los abrigos", GwRelato.GASOLINA)
			return _m("Busca gasolina para el generador", "Almacén, al lado", Vector3(-8.5, -2.6, -2.0))
		F.ARRANCA:
			return _m("Tira del arranque del generador", "Hará ruido", GwInes.GEN)
		F.JUEGA:
			return _m("Entra por la puerta de hierro", "La radio de Inés suena dentro", GwInes.ZAPATO)
		F.HUYE:
			return _m("¡CORRE!", "Sube y escóndete", Vector3(4.5, 0.8, 0.6))
		F.ZAPATO:
			return _m("Vuelve y mira qué había en el suelo", "Detrás de la puerta de hierro", GwInes.ZAPATO)
		F.DESPENSA:
			return _m("Entra en la despensa", "Hay luz dentro", _tras("0:3:-7", GwSeis.DESP))
		F.ESLABON:
			return _m("Corta el último eslabón de la cadena", "Puerta principal", GwRelato.CADENA)
		F.DECIDE:
			if re.hechos.has("bidon_medio") and not re.hechos.has("bidon_cogido"):
				return _m("Coge la gasolina y baja a por Inés", "Junto al generador. La puerta principal está abierta: también puedes irte", GwInes.GEN)
			return _m("Baja a los túneles a buscar a Inés", "Por el hueco del sótano. La puerta principal está abierta: también puedes irte", Vector3(-0.5, -8.0, -28.6))
		F.ABAJO:
			return _m("Encuentra a Inés", "Al fondo, siempre recto", GwSeis.C)
		F.INES_S:
			return _m("Acércate a Inés", "", GwSeis.C)
		F.PREPARA:
			if not re.hechos.has("apartada"):
				return _m("Saca a Inés de la piedra", "", GwSeis.C)
			if not _lleva("gasolina") and not re.hechos.has("abierto"):
				return _m("Consigue gasolina", "Junto al generador del sótano", GwInes.GEN)
			var n := 0
			var q := GwSeis.C
			for i in 3:
				if re.hechos.has("reg%d" % i):
					n += 1
				else:
					q = GwSeis.C + (GwSeis.REGUEROS[i] as Vector3)
			return _m("Echa gasolina alrededor de la piedra", "%d de 3" % n, q)
		F.ATRAE:
			return _m("Ponte al otro lado de la piedra y espera", "Cuando ella la pise: FLASH, y luego CERILLA", GwSeis.C)
		F.ARDE_C:
			return _m("¡LA CERILLA!", "¡Ahora! Tócala", GwSeis.C)
		F.ARDE:
			return _m("¡Aléjate del fuego!", "")
		F.HOGUERA:
			return _m("Enciende la hoguera", "Círculo de piedras negras", GwSeis.HOGAR)
		F.CUEVA:
			return _m("Escapa por el túnel del fondo", "Sigue el humo", Vector3(-0.5, -8.0, -46.0))
	return {}

## La siguiente cinta del camino de Nora.
func _cinta(l: Array, pl: Vector3) -> Vector3:
	var a := Vector2(pl.x, pl.z)
	var mejor := 0
	var bd := 1e9
	for i in l.size() - 1:
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(a, l[i], l[i + 1])
		if q.distance_to(a) < bd:
			bd = q.distance_to(a)
			mejor = i + 1
	while mejor < l.size() - 1 and a.distance_to(l[mejor]) < 3.5:
		mejor += 1
	var r: Vector2 = l[mejor]
	return Vector3(r.x, 0.0, r.y)

# ================================================================================================== el camino
func _lv(p: Vector3) -> String:
	return juego.damian.planta_p(p) if juego.damian else "0"

## Por dónde se pasa de una planta a la de al lado: [entrada, salida].
func _paso(a: String, b: String) -> Array:
	for e in GwDamian.ESCALERAS:
		if e.get("llano", false):
			continue
		var x: Array = e["pts"][0]
		var y: Array = (e["pts"] as Array).back()
		if e["a"] == a and e["b"] == b:
			return [Vector2(x[0], x[1]), Vector2(y[0], y[1])]
		if e["a"] == b and e["b"] == a:
			return [Vector2(y[0], y[1]), Vector2(x[0], x[1])]
	if a in ["-1", "-2"] and b in ["-1", "-2"]:
		var s := Vector2(-0.5, -8.2)
		var i := Vector2(-0.5, -17.4)
		return [s, i] if a == "-1" else [i, s]
	return []

## El siguiente sitio por el que hay que pasar y lo que falta en total.
func _camino(de: Vector3, a: Vector3) -> void:
	hito = a
	hito_txt = ""
	ruta_m = Vector2(de.x - a.x, de.z - a.z).length()
	var la := _lv(de)
	var lb := _lv(a)
	var cam: GwCamino = juego.damian.camino
	var fin := a
	if la != lb:
		if la == "ext" or lb == "ext":
			# de fuera a dentro (o al revés): la ventana del lavadero; con la cadena cortada, la puerta
			var re: GwRelato = partida.relato
			var pu := Vector3(-0.5, 0.8, 9.0)
			var ve := GwRelato.VENTANA - Vector3(0, 0.95, 0)
			var abierta: bool = bool(juego.puertas.por_id(GwRelato.PUERTA)["abierta"]) or re.fase >= F.DECIDE
			fin = pu if abierta and pu.distance_to(de) < ve.distance_to(de) else ve
			if la == "ext":
				hito = fin
				hito_txt = "ENTRA POR AQUÍ"
				ruta_m = de.distance_to(fin) + 12.0
				return
			if la != "0":
				fin = Vector3(fin.x, 0.8, fin.z)
				lb = "0"
			else:
				hito_txt = "SAL POR AQUÍ" if de.distance_to(fin) < 4.0 else ""
				lb = "0"
				if fin == ve:
					fin += Vector3(0.9, 0, 0)
	if la != lb and ORDEN.has(la) and ORDEN.has(lb):
		var i := ORDEN.find(la)
		var j := ORDEN.find(lb)
		var s := signi(j - i)
		var ps := _paso(la, ORDEN[i + s])
		if ps.is_empty():
			return
		var q: Vector2 = ps[0]
		ruta_m = 14.0 * absi(j - i)
		fin = Vector3(q.x, de.y, q.y)
		hito_txt = "SUBE" if s > 0 else "BAJA"
	if cam == null or la == "ext":
		return
	var r := cam.ruta(la, de, fin)
	if r.size() < 2:
		hito = fin
		return
	var l := 0.0
	for k in range(1, r.size()):
		l += r[k].distance_to(r[k - 1])
	ruta_m = l + (ruta_m if hito_txt in ["SUBE", "BAJA"] else 0.0)
	# hasta donde se puede ir recto: ahí está la puerta o la esquina
	var o := Vector2(de.x, de.z)
	var k := r.size() - 1
	while k > 1 and not cam.recto(la, o, r[k]):
		k -= maxi(1, k / 14)
	k = maxi(k, 1)
	if k >= r.size() - 1:
		hito = Vector3(fin.x, de.y, fin.z) if absf(fin.y - de.y) > 1.6 else fin
	else:
		var t := mini(r.size() - 1, maxi(k + 3, 13))      # un paso más allá, para que quede en el hueco de la puerta (nunca a los pies)
		hito = Vector3(r[t].x, de.y, r[t].y)
		hito_txt = ""

func _escondite(pl: Vector3) -> Dictionary:
	var lv := _lv(pl)
	var dm: Vector3 = juego.damian.global_position
	var mejor := {}
	var bs := 1e9
	for e in juego.historia.escondites:
		var p: Vector3 = e["pos"]
		if absf(p.y - pl.y) > 1.8 or bool(e.get("ext", false)) != (lv == "ext"):
			continue
		var d := p.distance_to(pl)
		if d > 22.0 or d < 1.0:
			continue
		var s := d + maxf(0.0, 9.0 - p.distance_to(dm)) * 1.5
		if s < bs:
			bs = s
			mejor = e
	return mejor

# ================================================================================================== cada fotograma
func _process(delta: float) -> void:
	if partida == null or partida.relato == null:
		return
	var libre: bool = partida.jugando and partida.menu == null and not partida.foto.escena and partida.fin == "" and not partida.matando \
		and not partida.diario.abierto and not juego.historia.panel.visible and not partida.relato.ocupado() and partida.acertijos.activo == "" and not partida.camara.abierta and not partida.refugio.abierto
	_t_meta -= delta
	_reloj += delta
	_t_urg -= delta
	if _t_meta <= 0.0:
		_t_meta = 0.25
		_mira()
	var hay := libre and not oculta and not actual.is_empty() and partida._negro.color.a < 0.4
	_marca.visible = hay
	_brillo = maxf(0.0, _brillo - delta)
	_abierta = maxf(0.0, _abierta - delta)
	var urge: bool = actual.has("urge")
	_abre = move_toward(_abre, 1.0 if (_t_hecho >= 0.0 and _t_hecho < 1.9 or _t_hecho < 0.0 and (_abierta > 0.0 or urge)) and hay and _t_cartel < 0.0 else 0.0, delta * 4.5)
	var ab := 1.0 - pow(1.0 - _abre, 3.0)
	if _t_hecho >= 0.0 and libre:
		_t_hecho += delta
		if _t_hecho > 2.15:
			_t_hecho = -1.0
			var q := _pend
			_pend = {}
			if not q.is_empty():
				_escribe(q)
	_tacha.queue_redraw()
	_tarjeta.visible = hay and _abre > 0.01
	_tarjeta.pivot_offset = Vector2(0, BUR * 0.5)
	_tarjeta.scale = Vector2(maxf(0.02, ab), lerpf(0.55, 1.0, ab))
	_tarjeta.modulate.a = clampf(_abre * 1.6, 0.0, 1.0)
	_flecha.visible = hay and (_t_cartel < 0.0 or _t_cartel > _fin_cartel)
	# late al nacer, si es urgente y cuando llevas rato perdido
	_late += delta * (9.0 if urge else 5.0)
	var la := 1.0 if urge or _brillo > 0.0 or _t_marca > 0.0 and _abierta <= 0.0 else 0.0
	_flecha.scale = Vector2.ONE * (1.0 + 0.09 * la * maxf(0.0, sin(_late)))
	_flecha.modulate.a = 1.0 if la > 0.0 or _abre > 0.0 else 0.8
	# el cartel grande
	if _t_hecho < 0.0 and not _cola.is_empty() and libre and not oculta and (juego.madre == null or juego.madre.cerca() < 0.45) and partida._negro.color.a < 0.4 and partida._lbl_cap.get_parent().modulate.a < 0.05:
		_ct.text = _cola["t"]
		_cd.text = _cola["d"]
		_cd.visible = _cd.text != ""
		_cola = {}
		_t_cartel = 0.0
		_fin_cartel = INF
		_pc.text = _parte()
		_pc.visible = _pc.text != ""
		_cartel.scale = Vector2.ONE
		_cartel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE)
		_cartel.reset_size()
		_cartel.position = Vector2((_marca.size.x - _cartel.size.x) * 0.5, 128)
		_p_cartel = _cartel.position
		ZarekSonido.en(juego, "pagina", juego.player.camera.global_position + Vector3(0, -0.3, 0), -2.0, 6.0, 0.9)
	if _t_cartel >= 0.0:
		if libre and not oculta:
			_t_cartel += delta
		# se aparta solo si hay peligro o si nadie lo toca; entonces se queda abierto a la izquierda
		if _fin_cartel == INF and (_t_cartel > (9.0 if partida.relato.fase == F.ARMARIO else ESPERA) or partida.burbujas.peligro() and _t_cartel > 0.6):
			_fin_cartel = _t_cartel
			_abierta = 1e6
		if _t_cartel < _fin_cartel:
			_cartel.position.x = (_marca.size.x - _cartel.size.x) * 0.5
			_p_cartel = _cartel.position
		# se encoge y se va volando a su sitio
		var k := clampf((_t_cartel - _fin_cartel) / 0.55, 0.0, 1.0)
		var e := k * k * (3.0 - 2.0 * k)
		_cartel.pivot_offset = _cartel.size * 0.5
		# entra saltando, como un papel que se clava en la pared
		var en := GwBurbujas.Globo.rebote(_t_cartel / 0.5)
		_cartel.scale = Vector2.ONE * (lerpf(1.0, BUR / maxf(1.0, _cartel.size.x), e) if k > 0.0 else maxf(0.02, en))
		_cartel.rotation = 0.0 if k > 0.0 else (1.0 - clampf(_t_cartel / 0.5, 0.0, 1.0)) * -0.12 + sin(_t_cartel * 1.2) * 0.004
		_pies[0].modulate.a = clampf(_t_cartel - 1.2, 0.0, 1.0) * (0.8 + 0.2 * sin(_t_cartel * 3.4))
		_cartel.position = _p_cartel.lerp(BUR_P + Vector2(BUR, BUR) * 0.5 - _cartel.size * 0.5, e)
		_cartel.modulate.a = (clampf(_t_cartel / 0.35, 0.0, 1.0) * clampf((1.0 - k) * 2.5, 0.0, 1.0)) if libre and not oculta and partida._lbl_cap.get_parent().modulate.a < 0.05 else 0.0
		if k >= 1.0:
			_t_cartel = -1.0
			_brillo = 2.2
			partida.consejo("burbuja", "La misión está en el globo de la flecha, arriba a la izquierda. Tócalo cuando quieras verla o cerrarla.")
	if not hay:
		return
	_t_marca = maxf(0.0, _t_marca - delta)
	_t_ruta -= delta
	var pl: Vector3 = juego.player.global_position
	if _t_hecho >= 0.0:
		_flecha.queue_redraw()
		_marca.queue_redraw()
		return
	if _t_ruta <= 0.0 and actual["p"] != Vector3.INF:
		_t_ruta = 0.6
		_camino(pl, actual["p"])
		var lugar := String(actual["d"])
		var lt := _lv(actual["p"])
		if lt != _lv(pl) and not actual.has("urge"):
			lugar = String(PLANTA[lt]).to_upper() + (("  ·  " + lugar) if lugar != "" else "")
		_d.text = ("%s  ·  " % lugar if lugar != "" else "") + "%d m" % maxi(1, int(round(ruta_m)))
		if hito_txt != "":
			_d.text = "%s  ·  %s" % [hito_txt, _d.text]
	if actual["p"] == Vector3.INF:
		_d.text = String(actual["d"])
	_d.visible = _d.text != ""
	# ¿perdido?
	var quieto: bool = not juego.historia.escondido.is_empty() or juego.damian.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]
	if actual["p"] != Vector3.INF and not quieto:
		if ruta_m < _mejor - 1.5:
			_mejor = ruta_m
			_t_perdido = 0.0
		else:
			_t_perdido += delta
			_mejor += delta * 0.15
		if _t_perdido > [18.0, 30.0, 60.0, 120.0][partida.dif]:
			_t_marca = maxf(_t_marca, 1.0)
	# la flecha
	if guia != 2 and actual["p"] != Vector3.INF:
		var w := hito - pl
		_yaw = lerp_angle(_yaw, juego.player.rotation.y - atan2(-w.x, -w.z), minf(1.0, delta * 12.0))
	_flecha.queue_redraw()
	_marca.queue_redraw()

## Algo que hacer YA, por encima de la misión (lo pide una escena). Con "" se quita.
var _urg := {}
var oculta := false          # en plena escena no se lee nada
var _t_urg := 0.0
func urgente(t: String, d: String, p: Vector3, dura: float) -> void:
	_urg = {} if t == "" else {"t": t, "d": d, "p": p, "urge": true}
	_t_urg = dura
	_t_meta = 0.0

func _mira() -> void:
	var m := meta()
	if not _urg.is_empty() and _t_urg > 0.0 and not m.is_empty():
		_pon_mision(_urg)
		return
	# las primeras persecuciones: lo único que importa es esconderse
	var dm: GwDamian = juego.damian
	var caza: bool = dm != null and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE] and partida.relato.fase != F.HUYE
	if caza and not _persigue:
		persecuciones += 1
	_persigue = caza
	if not m.is_empty() and not partida.preso:
		if caza and persecuciones <= 5:
			var e := _escondite(juego.player.global_position)
			m = _m("¡CORRE Y ESCÓNDETE!", "Que no te vea entrar" if e.is_empty() else "%s. Que no te vea entrar" % String(e["t"]), Vector3.INF if e.is_empty() else e["pos"])
			m["urge"] = true
		elif not juego.historia.escondido.is_empty() and partida.relato.fase > F.SALIR:
			m = _m("Quieto. No hagas ruido", "Si está cerca, mantén AGUANTAR. Sal cuando dejes de oír sus pasos")
			m["urge"] = true
	_pon_mision(m)

func _pon_mision(m: Dictionary) -> void:
	var id := "" if m.is_empty() else String(m["t"])
	actual = m
	if id == _id:
		return
	_id = id
	_t_ruta = 0.0
	_mejor = INF
	_t_perdido = 0.0
	if m.is_empty():
		return
	# ¿se acaba de cumplir la de antes? Se tacha antes de enseñar la nueva
	var fa: int = partida.relato.fase
	var cumplida: bool = _fase_v >= 0 and fa > _fase_v and _dicha != "" and not m.has("urge") and partida.jugando
	if not m.has("urge"):
		_fase_v = fa
	if cumplida:
		_t.text = _dicha
		_t.add_theme_color_override("font_color", GwArte.TINTA)
		_t.add_theme_font_size_override("font_size", int(34.0 * float(partida.ajustes.v.get("letra", 1.0))))
		_d.text = "¡Hecho!"
		_d.visible = true
		_t_hecho = 0.0
		_pend = m
		_t_cartel = -1.0
		_cartel.modulate.a = 0.0
		_abierta = 0.0
		_tarjeta.reset_size()
		ZarekSonido.en(juego, "gw_clic", juego.player.camera.global_position + Vector3(0, -0.3, 0), -6.0, 6.0, 1.4)
		partida.vibrar(35, 0.4)
	else:
		if m.has("urge"):
			_t_hecho = -1.0
			_pend = {}
		if _t_hecho >= 0.0:
			_pend = m
		else:
			_escribe(m)
	if m.has("urge"):
		_t_cartel = -1.0
		_cartel.modulate.a = 0.0
		if not _cola.is_empty():
			_cola = {}
			_dicha = ""      # la misión que tapa volverá a salir en grande
		_brillo = 1.0
		_t_marca = 9.0
	elif id != _dicha:
		_dicha = id
		var cl := "%d|%s" % [fa, id]
		if _vistas.has(cl):      # la misma de hace un momento: sin cartel, solo late
			_brillo = 2.2
			_cola = {}
		else:
			_vistas[cl] = true
			_cola = {"t": m["t"], "d": m["d"]}
var _dicha := ""

func _escribe(m: Dictionary) -> void:
	_t.text = m["t"]
	_t.add_theme_color_override("font_color", GwArte.TINTA_ROJA if m.has("urge") else GwArte.TINTA)
	_t.add_theme_font_size_override("font_size", int((46.0 if m.has("urge") else 34.0) * float(partida.ajustes.v.get("letra", 1.0))))
	_d.text = String(m["d"])
	_pt.text = _parte()
	_pt.visible = _pt.text != "" and not m.has("urge")
	_t_ruta = 0.0
	_tarjeta.reset_size()

## «parte 2 · Tomás · paso 1 de 3»
func _parte() -> String:
	var fa: int = partida.relato.fase
	var ks: Array = GwRelato.NOMBRE_PARTE.keys()
	var n := 0
	for i in ks.size():
		if fa >= int(ks[i]):
			n = i
	var hasta: int = int(ks[n + 1]) if n + 1 < ks.size() else F.CUEVA + 1
	return "parte %d de %d  ·  %s  ·  paso %d de %d" % [n + 1, ks.size(), String(GwRelato.NOMBRE_PARTE[ks[n]]), fa - int(ks[n]) + 1, hasta - int(ks[n])]

func en_cartel() -> bool:
	return _t_cartel >= 0.0 or not _cola.is_empty() or _t_hecho >= 0.0

# lo que se toca (burbujas.gd lee el dedo)
func encima(p: Vector2) -> bool:
	if partida == null or not _marca.visible:
		return false
	if _t_cartel >= 0.0 and _t_cartel < _fin_cartel:
		return Rect2(_cartel.position, _cartel.size).grow(10.0).has_point(p)
	return _flecha.visible and _flecha.get_rect().grow(12.0).has_point(p) or _tarjeta.visible and _tarjeta.get_rect().has_point(p)
func toque(_p: Vector2) -> void:
	if _t_cartel >= 0.0:
		if _t_cartel > 0.25 and _fin_cartel == INF:
			_fin_cartel = _t_cartel
			_abierta = 0.0
			ZarekSonido.en(juego, "pagina", juego.player.camera.global_position + Vector3(0, -0.3, 0), -10.0, 6.0, 1.5)
			partida.vibrar(18, 0.3)
		return
	_toca()

func _toca() -> void:
	if true:
		if _reloj - _t_toque < 0.25:      # el dedo puede llegar dos veces: como toque y como ratón
			return
		_t_toque = _reloj
		if _abierta > 0.0:
			_abierta = 0.0
			_t_marca = 0.0
		else:
			_abierta = 1e6      # hasta que la cierre
			_t_marca = 9.0
			ZarekSonido.en(juego, "pagina", juego.player.camera.global_position + Vector3(0, -0.3, 0), -10.0, 6.0, 1.15)

func marca_visible() -> bool:
	if guia == 2 or actual.is_empty() or actual["p"] == Vector3.INF:
		return false
	return guia == 0 or partida.dif == 0 or _t_marca > 0.0 or actual.has("urge")

# ================================================================================================== los dibujos
func _dibuja_flecha() -> void:
	var c := Vector2(BUR, BUR) * 0.5
	var col: Color = ROJO if actual.has("urge") else ORO
	var todo := Rect2(Vector2.ZERO, Vector2(BUR, BUR))
	_flecha.draw_texture_rect(GwArte.tex("aguada"), todo.grow(-1.0), false, Color(0.02, 0.02, 0.025, 0.86))
	_flecha.draw_texture_rect(GwArte.tex("aro_0"), todo, false, Color(col, 0.95))
	if _t_hecho >= 0.0:
		GwBurbujas.Globo.visto(_flecha, c, 1.0, clampf((_t_hecho - 0.75) / 0.3, 0.0, 1.0), Color(0.55, 0.9, 0.5))
		return
	var quieta: bool = guia == 2 or actual.is_empty() or actual["p"] == Vector3.INF
	_flecha.draw_set_transform(c, 0.0 if quieta else _yaw)
	var q := BUR * (0.62 if quieta else 0.66)
	_flecha.draw_texture_rect(GwArte.tex("aviso" if quieta else "flecha"), Rect2(Vector2(-q, -q) * 0.5, Vector2(q, q)), false, col)
	_flecha.draw_set_transform(Vector2.ZERO)

## Una raya de lápiz rojo sobre cada renglón de la que se cumple; y la equis para cerrar.
func _dibuja_tacha() -> void:
	if _t_hecho >= 0.0:
		var al := _t.get_line_height() + _t.get_theme_constant("line_spacing")
		var n := _t.get_line_count()
		var f := _t.get_theme_font("font")
		var an := minf(_t.size.x, f.get_string_size(_t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _t.get_theme_font_size("font_size")).x) if n == 1 else _t.size.x
		for i in n:
			var k := clampf((_t_hecho - 0.35) / 0.45 * n - i, 0.0, 1.0)
			if k > 0.0:
				var tx := GwArte.tex("trazo_%d" % (i % 4))
				_tacha.draw_texture_rect_region(tx, Rect2(-8, al * (i + 0.5) - 9.0, (an + 16.0) * k, 20), Rect2(0, 0, tx.get_width() * k, tx.get_height()), Color(0.62, 0.05, 0.04, 0.92))
	elif not actual.has("urge"):
		var c := Vector2(_t.size.x + 26.0, 14.0)
		var r := Color(GwArte.TINTA_ROJA, 0.85)
		_tacha.draw_line(c + Vector2(-9, -8), c + Vector2(9, 9), r, 4.0, true)
		_tacha.draw_line(c + Vector2(9, -9), c + Vector2(-8, 9), r, 4.0, true)

## Una marca pequeña sobre la puerta, la escalera o el sitio; en el borde si queda a la espalda.
func _dibuja_marca() -> void:
	if not marca_visible():
		return
	var cam: Camera3D = juego.player.camera
	var q := hito + Vector3(0, 1.25, 0)
	if hito == actual["p"] and actual["p"].y - juego.player.global_position.y > 0.6:
		q = hito + Vector3(0, 0.25, 0)
	var tam := _marca.size
	var s := cam.unproject_position(q)
	var de := cam.global_transform.affine_inverse() * q
	var m := Vector2(90, 90)
	var dentro := de.z < -0.2 and Rect2(m, tam - m * 2.0).has_point(s)
	if not dentro:
		var v := Vector2(de.x, 0.0 if de.z > 0.0 else -de.y)
		if v.length() < 0.01:
			v = Vector2.RIGHT
		s = tam * 0.5 + v.normalized() * tam.x
		s = Vector2(clampf(s.x, m.x if not juego.touch.zurdo else 260.0, tam.x - (260.0 if not juego.touch.zurdo else m.x)), clampf(s.y, tam.y * 0.35, tam.y * 0.6))
	var col: Color = ROJO if actual.has("urge") else ORO
	var u := 0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.005)
	var q2 := 46.0
	_marca.draw_set_transform(s + Vector2(0, -4.0 - 5.0 * u), PI)
	_marca.draw_texture_rect(GwArte.tex("flecha"), Rect2(Vector2(-q2, -q2) * 0.5 + Vector2(1.5, -1.5), Vector2(q2, q2)), false, Color(0, 0, 0, 0.8))
	_marca.draw_texture_rect(GwArte.tex("flecha"), Rect2(Vector2(-q2, -q2) * 0.5, Vector2(q2, q2)), false, Color(col, u))
	_marca.draw_set_transform(Vector2.ZERO)
	var f := GwArte.mano()
	var txt := hito_txt if hito_txt != "" else "%d m" % maxi(1, int(round(juego.player.global_position.distance_to(hito))))
	var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	_marca.draw_string_outline(f, s + Vector2(-w / 2, 46), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 7, Color(0, 0, 0, 0.9))
	_marca.draw_string(f, s + Vector2(-w / 2, 46), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(col, 0.95))
