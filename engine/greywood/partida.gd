extends Node
class_name GwPartida
## Lo que convierte la casa en un juego: el menú (continuar, nueva partida, dificultad, explorar), los capítulos y el
## objetivo de cada momento, la salud, la sangre que Damian sigue, las vendas, la respiración en los escondites, la
## captura (despiertas atado en el taller), la derrota, el guardado solo, la cámara de Abel, la pausa y los finales.
## La historia (relato.gd) cuelga de aquí: menús, salud, sangre, captura, guardado, luz contra la madre, finales.

signal cambio_capitulo(n: int)

const CLAVE := "gw_partida"
const CLAVE_FINALES := "gw_finales"
const CLAVE_CONSEJOS := "gw_consejos"
const INICIO := Vector3(2.0, 0.1, 49.0)

const DIF := [
	{"n": "FÁCIL", "txt": "Más vendas, golpes más flojos y Damian te olvida antes.", "dano": 0.5, "capturas": 3, "ve": 0.6, "olvida": 2.4, "vendas": 0.42, "aire": 13.0, "revisa": 0.45, "madre": 0.65},
	{"n": "NORMAL", "txt": "Como está pensado.", "dano": 0.8, "capturas": 2, "ve": 0.85, "olvida": 4.4, "vendas": 0.3, "aire": 11.0, "revisa": 0.85, "madre": 1.0},
	{"n": "DIFÍCIL", "txt": "Pocas vendas. Damian insiste y solo te perdona una vez.", "dano": 1.3, "capturas": 1, "ve": 1.15, "olvida": 6.0, "vendas": 0.16, "aire": 8.0, "revisa": 1.35, "madre": 1.15},
	{"n": "PESADILLA", "txt": "Casi sin vendas. Si caes, no hay segunda oportunidad.", "dano": 1.6, "capturas": 0, "ve": 1.3, "olvida": 7.5, "vendas": 0.08, "aire": 6.5, "revisa": 1.7, "madre": 1.3},
]

const FINALES := {
	"amanecer": ["EL AMANECER", "El coche patrulla huele a café. Fuera ya es de día.\n\nEl agente ha escrito los cuatro nombres. Al llegar al de Inés ha levantado el bolígrafo y ha esperado.\n\n—Una última pregunta. Es pura rutina. ¿Qué comió usted esta noche?\n\nEvan mira por la ventanilla. Detrás de los árboles todavía sube humo.\n\n—Nada —dice.\n\nY es verdad."],
	"cena": ["LA CENA", "El coche patrulla huele a café. Fuera ya es de día.\n\nEl agente ha escrito los cuatro nombres.\n\n—Una última pregunta. Es pura rutina. ¿Qué comió usted esta noche?\n\nEvan piensa en una olla roja. Estaba tibia. Sabía mejor que la noche antes. Repitió.\n\nEl agente espera con el bolígrafo en alto.\n\n—Lo que trajimos de casa —dice Evan.\n\nY se da cuenta de que tiene hambre."],
	"huida": ["LA HUIDA", "La puerta se abrió y fuera había lo de siempre: aire, grava, el coche. No miraste atrás.\n\nTres semanas después te despiertas de pie, en tu cocina, a las cuatro en punto. La nevera está abierta. Estás masticando.\n\nEn la encimera está la radio. Hace días que no tiene pilas.\n\nTres toques. Silencio. Tres toques."],
	"sello": ["EL SELLO", "La casa de los Varne sigue en pie. Algunas noches hay luz en una ventana.\n\nEn el comedor, la mesa está puesta para cinco, y alguien ha escrito una carta con una letra muy cuidada. Habla de una herencia, de una casa en el bosque, y de unas llaves.\n\nEl sobre lleva el nombre de alguien que todavía no sabe que tiene familia."],
}

var juego: Node3D
var jugando := false
var prueba := false          # en las pruebas automáticas: sin menús ni guardado
var explorar := false
var dif := 1
var cap := 0
var salud := 100.0
var vendas := 0
var sangrando := false
var capturas := 0
var tiempo := 0.0
var usos := {}               # escondite -> veces que Evan lo ha usado con Damian cerca
var recuerda := false         # la madre ya ha salido de su cuarto
var fin := ""                # el final que se está viendo
var preso := false
var cuerda := 0.0
var t_vuelve := 0.0
var sin_linterna := false
var linterna: GwLinterna      # la del suelo, cuando se cae o la dejas
var conteniendo := false
var aire := 1.0
var _ahogo := false
var vibracion := true
var rastro: Array = []       # gotas de sangre: {p, t, lv}
var foto: GwFoto
var camara: GwCamara
var relato: GwRelato       # la historia del juego (relato.gd)
var actor := "EVAN"
var muertes_ella := 0
var sordo := false           # no se oye nada
var oye := 1.0               # cuánto se oye (el rito del oído lo va bajando)
var sin_nombres := false     # ni nombres de sala ni objetivo
var matando := false          # la madre te tiene cogido (GwMadreMata)
var ella_cerca := 0.0        # lo que diga noche.gd
var _cerca := 0.0
var _seguro := {}
var _t_seguro := 0.0
var _velas: Array = []       # {p, n, luz}
var _t_cerilla := 0.0
var protege := false          # la otra mano delante de la llama
var viento_llama := 0.0       # lo que la tumba el aire (0-1)
var _cer_suelta := false      # ya ha soltado el botón con el que la encendió
var _t_soplo := 3.0
var _soplo := -1.0
var _sin_mano := 0.0
var _corre_llama := 0.0
var con_la_mano := false      # las pruebas ponen la mano sin pulsar nada
var _cerilla: Node3D
var _db := 0.0
var armas: GwArmas
var trampas: GwTrampas
var inventos: GwInventos
var lugares: GwLugares
var acecho: GwAcecho
var refugio: GwRefugio
var bombillas := 6            # las fotos que quedan en el cartucho
var _t_bombilla := 0.0
var bloqueos: GwBloqueos
var aguanta: GwAguanta
var guaridas: GwGuaridas
var acertijos: GwAcertijos
var diario: GwDiario

var _punto := {}             # último punto de guardado: {p, yaw}
var _guardar_pend := false
var _t_rev := 0.0
var _inv := 0.0
var _rojo := 0.0
var _curando := -1.0
var _sin_venda := 0          # muebles registrados seguidos sin vendas
var _t_flash := 0.0
var _t_obj := 0.0
var _obj := ""
var _consejos: Array = []
var _botiquines: Array = []  # {p, hecho}
var _ult_gota := Vector3.INF
var _gotas: Array = []
var _linterna_mesa: Node3D
var _silla: Node3D
var _cuerdas: Node3D
var _aviso_vuelve := false
var _entro := false
var _t_toque := 0.0
var viva: GwPortada            # la primera pantalla, con la mesa detrás
var viva_en_prueba := false
var _rng := RandomNumberGenerator.new()

# interfaz
var capa: CanvasLayer
var color: GwColor
var ajustes: GwAjustes
var logros: GwLogros
var menu: Control
var _lbl_obj: Label
var mision: GwMision
var _lbl_cap: Label
var _lbl_cap2: Label
var _lbl_cap3: Label
var _lbl_guardado: Label
var _barra: Control
var _velo: ColorRect
var _mat_velo: ShaderMaterial
var _negro: ColorRect
var _btn_pausa: Button

func construir(j: Node3D) -> void:
	juego = j
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().quit_on_go_back = false      # el botón de atrás pausa
	_rng.randomize()
	prueba = juego.autotest
	juego.player.sens_mult = float(Aether.save.get_value("zarek_sens", 1.0))
	vibracion = bool(Aether.save.get_value("gw_vibra", true))
	_consejos = Array(Aether.save.get_value(CLAVE_CONSEJOS, []))
	_botiquines_poner()
	_ui()
	armas = GwArmas.new()
	armas.name = "Armas"
	juego.add_child(armas)
	armas.construir(juego, self)
	trampas = GwTrampas.new()
	trampas.name = "Trampas"
	juego.add_child(trampas)
	trampas.construir(juego, self)
	bloqueos = GwBloqueos.new()
	bloqueos.name = "Bloqueos"
	juego.add_child(bloqueos)
	bloqueos.construir(juego, self)
	aguanta = GwAguanta.new()
	aguanta.name = "Aguanta"
	add_child(aguanta)
	aguanta.construir(juego, self)
	juego.bloqueos = bloqueos
	acertijos = GwAcertijos.new()
	add_child(acertijos)
	acertijos.construir(juego, self)
	inventos = GwInventos.new()
	inventos.name = "Inventos"
	juego.add_child(inventos)
	inventos.construir(juego, self)
	lugares = GwLugares.new()
	lugares.name = "Lugares"
	juego.add_child(lugares)
	lugares.construir(juego, self)
	acecho = GwAcecho.new()
	acecho.name = "Acecho"
	juego.add_child(acecho)
	acecho.construir(juego, self)
	refugio = GwRefugio.new()
	refugio.name = "Refugio"
	juego.add_child(refugio)
	refugio.construir(juego, self)
	foto = GwFoto.new()
	foto.name = "Foto"
	juego.add_child(foto)
	foto.construir(juego, self)
	camara = GwCamara.new()
	camara.name = "Camara"
	juego.add_child(camara)
	camara.construir(juego, self)
	linterna = GwLinterna.new()
	add_child(linterna)
	linterna.construir(juego, self)
	relato = GwRelato.new()
	relato.name = "Relato"
	juego.add_child(relato)
	relato.construir(juego, self)
	diario = GwDiario.new()
	diario.name = "Diario"
	add_child(diario)
	diario.construir(juego, self)
	mision = GwMision.new()
	mision.name = "Mision"
	add_child(mision)
	mision.construir(juego, self)
	logros = GwLogros.new()
	logros.name = "Logros"
	add_child(logros)
	logros.construir(juego, self)
	guaridas = GwGuaridas.new()
	guaridas.name = "Guaridas"
	add_child(guaridas)
	guaridas.construir(juego, self)
	ajustes = GwAjustes.new()
	ajustes.name = "Ajustes"
	add_child(ajustes)
	ajustes.construir(juego, self)
	marca = GwMarca.new()
	marca.name = "Marca"
	add_child(marca)
	marca.construir(juego, self)
	panico = GwPanico.new()
	panico.name = "Panico"
	add_child(panico)
	panico.construir(juego, self)
	color = GwColor.new()
	color.name = "Color"
	add_child(color)
	color.construir(juego, self)
	if prueba:
		jugando = true

## La dificultad. Si en el mismo paso ya te han cogido varias veces, en FÁCIL y NORMAL afloja un poco (y no lo dice).
var _apuro := 0
var _apuro_paso := ""
var _dif_k := {}
func d() -> Dictionary:
	if _apuro <= 0 or dif >= 2:
		return DIF[dif]
	if int(_dif_k.get("k", -1)) != _apuro * 10 + dif:
		var k := float(mini(_apuro, 3))
		_dif_k = DIF[dif].duplicate()
		_dif_k["k"] = _apuro * 10 + dif
		for c in ["ve", "olvida", "revisa", "madre", "dano"]:
			_dif_k[c] = float(DIF[dif][c]) * (1.0 - 0.12 * k)
	return _dif_k

func _cuesta() -> void:
	var p := paso() if not preso else _apuro_paso
	if p != _apuro_paso:
		_apuro_paso = p
		_apuro = maxi(0, _apuro - 1)
	_apuro += 1

## ¿Se mueve el mundo? (Damian, la madre y los sustos no andan con un menú abierto)
func aparte() -> bool:
	return relato != null and relato.activa

func activa() -> bool:
	return jugando and fin == "" and not foto.escena and not matando

# ================================================================================================== capítulos
## Cada parte de la historia (relato.gd): lo que cuelga de aquí se entera.
func capitulo(n: int) -> void:
	if n <= cap or explorar:
		return
	cap = n
	cambio_capitulo.emit(n)

## Cada parte empieza con una pregunta que se queda en el aire.
func titulo(arriba: String, abajo: String, pregunta := "") -> void:
	_lbl_cap3.text = pregunta
	_lbl_cap.text = arriba
	_lbl_cap2.text = abajo
	var tw := create_tween()
	tw.tween_property(_lbl_cap.get_parent(), "modulate:a", 1.0, 0.8)
	tw.tween_interval(2.8 if pregunta == "" else 4.4)
	tw.tween_property(_lbl_cap.get_parent(), "modulate:a", 0.0, 1.4)

## En qué paso está (los textos y las pistas, en diario.gd). Dice dónde mirar, no con una flecha: el juego es encontrarlo.
func paso() -> String:
	var h: GwHistoria = juego.historia
	if explorar or h == null:
		return ""
	if preso:
		return "preso"
	if relato.activa:
		return "r0%d" % relato.fase
	return ""

func objetivo() -> String:
	if sin_nombres:
		return ""
	return String(mision.meta().get("t", "")) if mision else ""

func _revisar() -> void:
	var h: GwHistoria = juego.historia
	if h == null or explorar:
		return
	if true:
		diario.revisar(paso(), 0.3)
		return

# ================================================================================================== golpes y salud
var _t_cayo := -400.0
func danar(k: float, causa: String) -> void:
	if acertijos:
		acertijos.cerrar()
	if not jugando or explorar or fin != "" or _inv > 0.0 or foto.escena:
		return
	salud -= k * float(d()["dano"])
	if prueba:
		print("GW daño: %.0f de %s · quedan %.0f · en %s" % [k * float(d()["dano"]), causa, salud, juego.player.global_position.snapped(Vector3.ONE * 0.1)])
	_inv = 1.3
	_rojo = 1.0
	_curando = -1.0
	vibrar(280, 1.0)
	juego.player.shake(3.5)
	juego.player.adrenalina = 3.0
	if juego.evan:
		juego.evan.asustar(1.0)
		if juego.evan.mano:
			juego.evan.mano.golpeada()
	ZarekSonido.en(juego, "carne", juego.player.camera.global_position, 0.0, 10.0, 0.9)
	# un golpe de los buenos y la linterna vuela: la primera vez siempre, luego una de cada dos
	if k >= 15.0 and salud > 0.0 and causa == "damian" and dif > 0 and tiempo - _t_cayo > 420.0 and randf() < 0.5:
		_t_cayo = tiempo
		var cb: Basis = juego.player.camera.global_basis
		linterna.cae(cb.x * randf_range(-1.1, -0.4) + Vector3(0, 1.0, 0) - cb.z * randf_range(0.3, 0.9))
	if k >= 15.0 and not sangrando:
		sangrando = true
		consejo("sangre", "Estás sangrando: cojeas y él puede seguir las gotas. Véndate en cuanto puedas (las vendas están en los botiquines de los baños y en los cajones).")
	if salud > 0.0:
		return
	salud = 0.0
	linterna.quita()
	if causa == "damian" and not preso and capturas < int(d()["capturas"]) + 1:
		capturar()
	else:
		derrota(causa)

func curar() -> void:
	if vendas <= 0 or _curando >= 0.0 or preso or (salud > 92.0 and not sangrando):
		return
	_curando = 0.0
	if juego.evan and juego.evan.mano:
		juego.evan.mano.vendar(2.4)
	ZarekSonido.en(juego, "impacto_tela", juego.player.camera.global_position, -8.0, 5.0, 1.3)

func _curar_tick(delta: float) -> void:
	if _curando < 0.0:
		return
	_curando += delta
	if _curando >= 2.4:
		_curando = -1.0
		vendas -= 1
		sangrando = false
		salud = minf(100.0, salud + (62.0 if relato.preguntas and relato.preguntas.sabe("olla") else 45.0))
		ZarekSonido.en(juego, "impacto_tela", juego.player.camera.global_position, -8.0, 5.0, 1.1)
		juego.aviso("Aprietas la venda. Ya no sangra.")

## Al registrar un mueble (registro.gd): a veces, vendas. Devuelve true si ha salido algo.
func botin() -> bool:
	if explorar or prueba:
		return false
	var p := float(d()["vendas"])
	if vendas >= 3:
		p *= 0.25
	if _rng.randf() < p or (_sin_venda >= 4 and vendas == 0 and dif < 3):
		_sin_venda = 0
		_dar_venda("Un rollo de vendas, todavía en su papel. Lo guardas.")
		return true
	var q := _rng.randf()
	if q < (0.12 if dif < 2 else 0.07) and camara.tengo() and bombillas < GwCamara.MAX:
		bombillas += 1
		ZarekSonido.en(juego, "tintineo", juego.player.camera.global_position, -8.0, 5.0)
		juego.aviso("Una foto suelta de un cartucho de Abel. Sin usar.")
		return true
	if q > 0.86 and int(inventos.llevo["cerillas"]) < 4:
		inventos.llevo["cerillas"] += 2
		ZarekSonido.en(juego, "impacto_tela", juego.player.camera.global_position, -8.0, 5.0)
		juego.aviso("Dos cerillas sueltas. Secas.")
		return true
	_sin_venda += 1
	return false

func _dar_venda(txt: String) -> void:
	vendas += 1
	ZarekSonido.en(juego, "impacto_tela", juego.player.camera.global_position, -8.0, 5.0, 1.2)
	juego.aviso(txt)

func _botiquines_poner() -> void:
	var l := GwLleno.leer()
	if l.is_empty():
		return
	var i := (l["hogar"] as Array).find("botiquin")
	for c in l["cosas"]:
		if int(c[0]) == i:
			_botiquines.append({"p": Vector3(float(c[1]), float(c[2]) + 0.2, float(c[3])), "hecho": false})

# ================================================================================================== sangre que se sigue
func _sangre_tick(delta: float) -> void:
	var pl: AetherPlayerFP = juego.player
	if sangrando:
		if salud > 18.0 and not preso:
			salud = maxf(18.0, salud - delta * 0.28 * float(d()["dano"]))
		var p := pl.global_position
		if not preso and pl.is_on_floor() and (_ult_gota == Vector3.INF or p.distance_to(_ult_gota) > 1.35):
			_ult_gota = p
			_gota(p)
	elif salud < 45.0:
		salud = minf(45.0, salud + delta * 0.7)

func _gota(p: Vector3) -> void:
	rastro.append({"p": p, "t": tiempo})
	if rastro.size() > 60:
		rastro.pop_front()
	_mancha(p)

func _mancha(p: Vector3) -> void:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 0.6, 0), 1)
	var r: Dictionary = juego.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return
	var mi: MeshInstance3D
	if _gotas.size() >= 60:
		mi = _gotas.pop_front()
	else:
		mi = MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.27, 0.27)
		mi.mesh = qm
		mi.material_override = _mat_gota(_rng.randi() % 2)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 16.0
		juego.add_child(mi)
	var n: Vector3 = r["normal"]
	var x := n.cross(Vector3.FORWARD).normalized() if absf(n.z) < 0.9 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis(x, n.cross(x), n).rotated(n, _rng.randf() * TAU), (r["position"] as Vector3) + n * 0.03)
	_gotas.append(mi)

var _mats_gota: Array = [null, null]
func _mat_gota(i: int) -> StandardMaterial3D:
	if _mats_gota[i] == null:
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://zarek/terror/sangre_charco_%d.png" % (i + 1))
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.8, 0.7, 0.7)
		m.roughness = 0.35
		_mats_gota[i] = m
	return _mats_gota[i]

## La gota más nueva a la que se llega siguiendo el rastro desde p (hasta 4 gotas más adelante). Vector3.INF si no hay.
## Cada gota la huele una sola vez: si no, al llegar a la última daba vueltas sobre ella para siempre.
var _olido := -1.0
func olfatear(p: Vector3) -> Vector3:
	for i in range(rastro.size() - 1, -1, -1):
		var g: Dictionary = rastro[i]
		if tiempo - float(g["t"]) > 80.0:
			break
		if (g["p"] as Vector3).distance_to(p) < 4.5:
			var r: Dictionary = rastro[mini(i + 4, rastro.size() - 1)]
			if float(r["t"]) <= _olido:
				return Vector3.INF
			_olido = float(r["t"])
			return Vector3.INF if (r["p"] as Vector3).distance_to(p) < 1.0 else r["p"]
	return Vector3.INF

# ================================================================================================== captura
## Damian se lo lleva al taller y lo ata. Cada vez vuelve antes y le deja peor; la segunda le quita la linterna.
const TALLER := Vector3(9.916, -2.6, -1.315)     # en el sitio de antes hay una bolsa
func capturar() -> void:
	acertijos.cerrar()
	_cuesta()
	capturas += 1
	preso = true
	cuerda = 0.0
	_aviso_vuelve = false
	var pl: AetherPlayerFP = juego.player
	pl.frozen = true
	if not juego.historia.escondido.is_empty():
		juego.historia.salir()
	if juego.fisica and juego.fisica.llevado:
		juego.fisica.soltar(false)
	t_vuelve = 999.0
	_aviso_vuelve = true
	if juego.damian and not prueba and juego.damian.puede_agarrar():
		# te coge: la vista es suya
		matando = true
		juego.ui.visible = false
		juego.touch.visible = false
		capa.visible = false
		diario.visible = false
		await juego.damian.agarra(pl)
		if not is_inside_tree():
			return
		_negro.color.a = 1.0
		capa.visible = true
		diario.visible = true
		juego.ui.visible = true
		juego.touch.visible = true
		matando = false
	ZarekSonido.en(juego, "damian_risa", pl.camera.global_position, 0.0, 12.0, 0.9)
	var tw := create_tween()
	tw.tween_property(_negro, "color:a", 1.0, 0.25)
	tw.tween_interval(1.5)
	tw.tween_callback(_despertar_taller)
	tw.tween_property(_negro, "color:a", 0.0, 2.6)

func _despertar_taller() -> void:
	var pl: AetherPlayerFP = juego.player
	pl.global_position = TALLER
	pl.velocity = Vector3.ZERO
	pl.crouching = false
	pl.altura_fija = true
	pl.pies_quietos = true
	pl.head.position.y = 1.17
	pl.set_look(0.5, -0.45)     # lo primero que se ve son las manos atadas; de cara a la puerta por la que vuelve
	pl.frozen = false
	salud = ([74.0, 64.0, 56.0] if dif <= 1 else [58.0, 46.0, 38.0])[mini(capturas - 1, 2)]
	sangrando = true
	_inv = 2.0
	bloqueos.dejar_de_mirar()
	inventos.cerrar_dibujo()
	refugio.cerrar()
	t_vuelve = [44.0, 33.0, 25.0][mini(capturas - 1, 2)]
	_aviso_vuelve = false
	if juego.damian:
		juego.damian.descansar(t_vuelve)
	var pu: Dictionary = juego.puertas.por_id("-1:6:-7.6") if juego.puertas else {}
	if not pu.is_empty() and pu["abierta"]:
		juego.puertas.abrir(pu, false)
	_poner_silla(true)
	if juego.evan:
		juego.evan.mano.atar()
	var txt := "Un golpe. Oscuridad. Te despiertas en su taller, atado a una silla."
	if capturas >= 3 or sin_linterna:
		sin_linterna = true
		juego.flash.visible = false
		_linterna_en_mesa(true)
		txt = "Otra vez su taller. Más prieto. Y te ha quitado la linterna: está en su mesa."
	juego.aviso(txt + " Toca USAR muchas veces para soltarte.")
	ZarekSonido.en(juego, "damian_resp", TALLER + Vector3(-2, 1.6, -3), -2.0, 14.0)

## La tapa de la mesa de su taller.
func _mesa() -> Vector3:
	var o := Vector3(8.75, -0.9, -2.7)
	var r: Dictionary = juego.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o - Vector3(0, 1.6, 0), 1))
	return Vector3(o.x, float(r["position"].y) if not r.is_empty() else -1.75, o.z)

func _poner_silla(si: bool) -> void:
	if si and _silla == null and not juego.evan:
		_silla = (load("res://zarek/muebles/painted_wooden_chair_01.glb") as PackedScene).instantiate()
		juego.add_child(_silla)
		_silla.global_position = TALLER + Vector3(0, 0, 0.05)
		_silla.rotation.y = PI + 0.5
	if _cuerdas == null and ResourceLoader.exists("res://zarek/objetos/s_cuerda.glb"):
		_cuerdas = (load("res://zarek/objetos/s_cuerda.glb") as PackedScene).instantiate()
		juego.add_child(_cuerdas)
		_cuerdas.global_position = TALLER + Vector3(0.45, 0.02, -0.5)
	if _cuerdas:
		_cuerdas.visible = not si
	if _silla:
		_silla.visible = true

func _linterna_en_mesa(si: bool) -> void:
	if si and _linterna_mesa == null:
		_linterna_mesa = (load("res://zarek/objetos/linterna_retro.glb") as PackedScene).instantiate()
		juego.add_child(_linterna_mesa)
		var caja := GwPuertas._caja(_linterna_mesa)
		var k := 0.24 / maxf(0.01, maxf(caja.size.x, maxf(caja.size.y, caja.size.z)))
		_linterna_mesa.scale = Vector3.ONE * k
		var o := Vector3(8.75, -0.9, -2.7)
		var q := PhysicsRayQueryParameters3D.create(o, o - Vector3(0, 1.6, 0), 1)
		var r: Dictionary = juego.get_world_3d().direct_space_state.intersect_ray(q)
		var y: float = float(r["position"].y) if not r.is_empty() else -1.75
		_linterna_mesa.global_position = Vector3(o.x, y + 0.02, o.z) - caja.get_center() * k + Vector3(0, caja.size.y * k * 0.5, 0)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.9, 0.75)
		l.light_energy = 0.9
		l.omni_range = 2.6
		l.position = Vector3(0, 0.25, 0) / k
		_linterna_mesa.add_child(l)
	if _linterna_mesa:
		_linterna_mesa.visible = si

## Un tirón de la cuerda (cada toque de USAR).
func tirar() -> void:
	if not preso or _negro.color.a > 0.6:
		return
	if juego.evan:
		juego.evan.mano.tiron()
	cuerda += (0.075 if capturas < 2 else 0.062) * (2.0 if acecho.clavo else 1.0) * (1.4 if relato.preguntas and relato.preguntas.sabe("nosotros") else 1.0)
	vibrar(35, 0.5)
	juego.player.shake(0.7)
	ZarekSonido.en(juego, "gw_cuerda", TALLER + Vector3(0, 0.8, 0), -10.0, 8.0, _rng.randf_range(0.9, 1.3))
	if cuerda >= 1.0:
		soltarse()

func soltarse() -> void:
	preso = false
	acecho.clavo = false
	var pl: AetherPlayerFP = juego.player
	var tarda: float = juego.evan.mano.soltarse() if juego.evan else 0.0
	if tarda > 0.0:
		# lo que tarda en sacar las manos y ponerse de pie
		get_tree().create_timer(tarda, false).timeout.connect(func():
			if not preso:
				pl.altura_fija = false
				pl.pies_quietos = false)
	else:
		pl.altura_fija = false
		pl.pies_quietos = false
	_poner_silla(false)
	ZarekSonido.en(juego, "impacto_madera", TALLER, -8.0, 8.0)
	juego.aviso("La cuerda cede. Estás suelto. Sal de aquí sin hacer ruido." if not sin_linterna else "La cuerda cede. Estás suelto. Coge la linterna de la mesa y sal.")
	if juego.damian:
		juego.damian.descansar(maxf(6.0, minf(t_vuelve, 16.0)))
	_guardar_pend = true

var _t_tira := 0.0
func _preso_tick(delta: float) -> void:
	# «mantener pulsado» en vez de tocar deprisa (ajustes)
	_t_tira -= delta
	if ajustes and bool(ajustes.v["mantener"]) and _t_tira <= 0.0 and Input.is_action_pressed("usar"):
		_t_tira = 0.2
		tirar()
	cuerda = maxf(0.0, cuerda - delta * 0.1)
	t_vuelve -= delta
	var dm = juego.damian
	if t_vuelve < 11.0 and not _aviso_vuelve:
		_aviso_vuelve = true
		juego.aviso("Pasos en el pasillo. Vuelve.")
		for i in 5:
			get_tree().create_timer(i * 1.4, false).timeout.connect(func():
				if preso:
					ZarekSonido.en(juego, "damian_paso", Vector3(4.6, -2.5, 1.0 - i * 1.7), 2.0, 26.0, 0.9)
					vibrar(20, 0.35))
	if t_vuelve <= 0.0 and dm:
		t_vuelve = 999.0
		dm.entrar_taller()

# ================================================================================================== derrota y finales
## La mano de ella. Se acaba: vuelves al último sitio con luz, y algo en la casa ha cambiado, porque se acuerda.
var _t_tocado := -99.0
## La marca (marca.gd). Mientras esté alta, la siguiente vez que te coja no hay quien se suelte.
var marca: GwMarca
var panico: GwPanico
func _cuenta_muerte() -> void:
	_cuesta()
	muertes_ella += 1
	marca.v = minf(marca.v, 0.45)
	marca._ant = marca.nivel()
	if prueba:
		print("GW la toca (%d) en %s" % [muertes_ella, juego.player.global_position.snapped(Vector3.ONE * 0.1)])

## Se ha soltado: la aparta de un empujón, ella da un paso atrás y se va.
func _librado() -> void:
	var md: GwMadre = juego.madre
	var pl: AetherPlayerFP = juego.player
	marca.sube(0.36)
	libradas += 1
	if prueba:
		print("GW se suelta de ella en %s" % pl.global_position.snapped(Vector3.ONE * 0.1))
	var v := md.global_position + Vector3(0, 1.5, 0) - pl.camera.global_position
	pl.set_look(atan2(-v.x, -v.z), clampf(atan2(v.y, Vector2(v.x, v.z).length()), -0.3, 0.3))
	if juego.evan and juego.evan.mano:
		juego.evan.mano.empellon()
	md._modo = "suelto"
	md._poner(GwMadre.C.HUYE)
	ZarekSonido.en(md, "madre_gime", md.global_position + Vector3(0, 1.5, 0), 6.0, 24.0, 1.4)
	danar(14.0, "madre")
	vibrar(300, 1.0)
	pl.shake(3.0)
	pl.adrenalina = 5.0
	juego.evan.asustar(1.5)
	if juego.damian:
		juego.damian._da_tregua(0.3)
	juego.aviso("Me ha tocado. Tengo frío por dentro. La mano…")
	get_tree().create_timer(4.5, false).timeout.connect(func():
		juego.aviso("Si me toca así otra vez, no me suelta. Tengo que quemarlo." if marca.nivel() == 2 else "Otra como esa y no podré soltarme. El fuego. El fuego la aparta."))
	guardar()
var libradas := 0

func la_toca() -> void:
	# una vez es una vez: mientras dura, y hasta un rato después de volver, no puede tocarte otra
	if fin != "" or preso or explorar or not jugando or matando or absf(tiempo - _t_tocado) < 12.0:
		return
	_t_tocado = tiempo
	# la primera vez te puedes soltar; mientras te arde la cara, no
	var libra: bool = marca.nivel() < 2 and juego.madre.visible and juego.madre.caza == GwMadre.C.ATACA and relato.activa and not juego.madre.final_
	if libra:
		if prueba and juego.madre.forzado != "mata":
			_librado()
			return
	else:
		_cuenta_muerte()
	var pl: AetherPlayerFP = juego.player
	pl.frozen = true
	var md: GwMadre = juego.madre
	if md.visible and md.caza == GwMadre.C.ATACA and (not prueba or md.forzado == "mata"):
		# te coge: la vista es suya
		matando = true
		vibrar(300, 1.0)
		juego.ui.visible = false
		juego.touch.visible = false
		_t_cerilla = 0.0
		capa.visible = false
		diario.visible = false
		var se_suelta: bool = await md.mata.hacer(md, pl, libra)
		if not is_inside_tree():
			return
		if se_suelta:
			capa.visible = true
			diario.visible = true
			juego.ui.visible = true
			juego.touch.visible = true
			md.mata.acaba(pl)
			matando = false
			pl.frozen = false
			_librado()
			return
		if libra:
			_cuenta_muerte()
		_negro.color.a = 1.0
		capa.visible = true
		diario.visible = true
		juego.ui.visible = true
		juego.touch.visible = true
		md.mata.acaba(pl)
		matando = false
	_negro.color.a = 1.0
	if dif >= 3:
		md.calmar(48.0)
		derrota("madre")
		return
	oye = 0.0
	vibrar(700, 1.0)
	juego.madre.calmar([75.0, 60.0, 48.0, 48.0][dif])
	if juego.damian and juego.damian.estado != GwDamian.S.DORMIDO:
		juego.damian.descansar(18.0)
	await get_tree().create_timer(0.05 if prueba else 1.8).timeout
	_colocar(_seguro if not _seguro.is_empty() else _punto)
	relato.tras_ella()
	oye = 1.0
	pl.frozen = false
	create_tween().tween_property(_negro, "color:a", 0.0, 2.2)

func derrota(causa: String) -> void:
	if fin != "":
		return
	jugando = false
	preso = false
	fin = "derrota"
	var pl: AetherPlayerFP = juego.player
	pl.frozen = true
	if juego.damian:
		juego.damian.descansar(40.0)
	ZarekSonido.en(juego, "campana", pl.camera.global_position, -4.0, 10.0, 0.55)
	var tw := create_tween()
	tw.tween_property(_negro, "color:a", 1.0, 0.7)
	tw.tween_interval(0.9)
	tw.tween_callback(func():
		if relato.activa and (causa == "sello" or causa == "madre" and relato.fase >= GwRelato.F.PREPARA):
			var vistos := finales_vistos()
			if not "sello" in vistos and not prueba:
				vistos.append("sello")
				Aether.save.set_value(CLAVE_FINALES, vistos)
			_menu_nuevo(String(FINALES["sello"][0]), String(FINALES["sello"][1]), "finales %d de %d" % [vistos.size(), FINALES.size()])
			_lamina("final_sello", 0.8)
			_boton("VOLVER AL ÚLTIMO PUNTO", _reintentar)
			_boton("SALIR AL TÍTULO", _al_titulo)
			return
		var t := "Damian no te ha perdonado esta vez." if causa == "damian" else ("Una mano fría en la nuca. Nada más." if causa == "madre" else "El fuego no distingue." if causa == "fuego" else "La casa se queda contigo.")
		_menu_nuevo("%s NO SALIÓ DE GREYWOOD" % actor, t)
		if causa in ["damian", "madre"]:
			_lamina("muerte_" + causa)
		_boton("VOLVER AL ÚLTIMO PUNTO", _reintentar)
		_boton("SALIR AL TÍTULO", _al_titulo))

## Una lámina detrás del menú (los finales, la derrota): entra despacio y se acerca sola.
func _lamina(n: String, oscuro := 0.0) -> void:
	var f := "res://greywood/laminas/%s.jpg" % n
	if menu == null or not ResourceLoader.exists(f):
		return
	var r := TextureRect.new()
	r.texture = load(f)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.pivot_offset = get_viewport().get_visible_rect().size * Vector2(0.65, 0.45)
	r.modulate = Color(1.0 - oscuro, 1.0 - oscuro, 1.0 - oscuro, 0.0)
	menu.add_child(r)
	menu.move_child(r, 1)          # encima del fondo, debajo de la aguada y de las letras
	var tw := r.create_tween().set_parallel()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(r, "modulate:a", 1.0, 1.6)
	tw.tween_property(r, "scale", Vector2.ONE * 1.07, 26.0)
	if oscuro <= 0.0:
		return
	# un final: primero la imagen sola; luego se apaga un poco y salen las letras (un toque lo adelanta)
	r.modulate = Color(1, 1, 1, 0)
	r.mouse_filter = Control.MOUSE_FILTER_STOP
	var m := menu
	await get_tree().process_frame
	if not is_instance_valid(m) or m != menu:
		return
	var otros: Array = m.get_children().filter(func(x): return x is CanvasItem and x != r and x.get_index() > r.get_index())
	for x in otros:
		x.visible = false
	var va := 0.0
	var toque := [false]
	r.gui_input.connect(func(e: InputEvent): if (e is InputEventMouseButton or e is InputEventScreenTouch) and e.pressed: toque[0] = true)
	while va < 4.3 and not toque[0]:
		await get_tree().process_frame
		va += get_process_delta_time()
	if not is_instance_valid(m) or m != menu:
		return
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tb := r.create_tween().set_parallel()
	tb.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tb.tween_property(r, "modulate:v", 1.0 - oscuro, 1.4)
	for x in otros:
		x.visible = true
		var a: float = x.modulate.a
		x.modulate.a = 0.0
		tb.tween_property(x, "modulate:a", a, 1.4)

func _reintentar() -> void:
	_cerrar_menu()
	fin = ""
	salud = maxf(salud, 65.0)
	sangrando = false
	if vendas == 0 and dif < 3:
		vendas = 1
	muertes_ella = maxi(0, muertes_ella)
	capturas = mini(capturas, maxi(0, int(d()["capturas"]) - 1))
	preso = false
	sin_linterna = false
	linterna.quita()
	_linterna_en_mesa(false)
	var pl: AetherPlayerFP = juego.player
	if not juego.historia.escondido.is_empty():
		juego.historia.salir()
	pl.altura_fija = false
	pl.pies_quietos = false
	_colocar(_punto)
	juego.flash.visible = true
	if juego.madre:
		juego.madre.calmar(45.0)
	if juego.damian:
		juego.damian.descansar(35.0)
	if relato.activa:
		relato.parte6.reintenta()
		relato.recolocar()
	jugando = true
	pl.frozen = false
	create_tween().tween_property(_negro, "color:a", 0.0, 1.6)

func _colocar(pt: Dictionary) -> void:
	var pl: AetherPlayerFP = juego.player
	var p := INICIO
	var yaw := 0.0
	if not pt.is_empty():
		p = Vector3(float(pt["p"][0]), float(pt["p"][1]), float(pt["p"][2]))
		yaw = float(pt["yaw"])
	pl.global_position = p + Vector3(0, 0.05, 0)
	pl.velocity = Vector3.ZERO
	pl.set_look(yaw, 0.0)

func finales_vistos() -> Array:
	return Array(Aether.save.get_value(CLAVE_FINALES, []))

func final(id: String) -> void:
	if fin != "":
		return
	fin = id
	jugando = false
	preso = false
	juego.player.frozen = true
	var vistos := finales_vistos()
	if not id in vistos and not prueba:
		vistos.append(id)
		Aether.save.set_value(CLAVE_FINALES, vistos)
	logros.al_final(id)
	if juego.musica:
		juego.musica.pide("alba" if id in ["amanecer", "cena"] else "menu")
	if not prueba:
		Aether.save.set_value(CLAVE, {})     # partida terminada
	var tw := create_tween()
	tw.tween_property(_negro, "color:a", 1.0, 1.8)
	tw.tween_interval(0.6)
	tw.tween_callback(func():
		var f: Array = FINALES[id]
		var m := int(tiempo / 60.0)
		_menu_nuevo(String(f[0]), String(f[1]), "Tiempo %d:%02d · te atrapó %d %s · finales %d de %d%s" % [m, int(tiempo) % 60, capturas, "vez" if capturas == 1 else "veces", vistos.size(), FINALES.size(), _lo_que_queda(vistos)])
		_lamina("final_" + id, 0.8)
		_boton("JUGAR OTRA VEZ", func(): get_tree().paused = false; get_tree().reload_current_scene())
		_boton("SALIR AL TÍTULO", _al_titulo))

## Lo que has llegado a saber, y una pregunta por cada final que no has visto (una sola: la primera que falte).
const Y_SI := {"amanecer": "¿Y si no hubieras probado la olla?", "cena": "¿Y si hubieras tenido hambre?", "huida": "La puerta estuvo abierta. Podías haberte ido.", "sello": "¿Y si la hoguera se hubiera apagado?"}
func _lo_que_queda(vistos: Array) -> String:
	var t := ""
	if relato.alma and relato.preguntas:
		t = "\nRecuerdos %d de %d · preguntas contestadas %d de %d" % (relato.alma.todos() + [relato.preguntas.hechas.size(), GwPreguntas.LISTA.size()])
	for k in Y_SI:
		if not k in vistos:
			return t + "\n" + String(Y_SI[k])
	return t

# ================================================================================================== ella: avisos, luz y fuego
func cerca_de_ella() -> float:
	return _cerca

## ¿Hay algo encendido a menos de r? (velas puestas, cerilla en la mano, chimeneas, lo que arda)
func llama_cerca(p: Vector3, r: float) -> bool:
	if _t_cerilla > 0.0 and p.distance_to(juego.player.global_position) < 1.5:
		return true
	for v in _velas:
		if absf((v["p"] as Vector3).y - p.y) < 1.8 and Vector2((v["p"] as Vector3).x - p.x, (v["p"] as Vector3).z - p.z).length() < r:
			return true
	if inventos and inventos.arde(p):
		return true
	if relato and relato.mis and relato.mis.b.llama_en(p, r):
		return true
	return juego.interior != null and juego.interior.llama_en(p, r)

func a_salvo_de_ella() -> bool:
	var sala: String = juego.lbl_sala.text.get_slice(" · ", 0)
	if juego.interior and juego.interior.sala_con_luz(sala):
		return true
	return llama_cerca(juego.player.global_position, 2.6) or refugio.dentro() and refugio.hecho.get("luz", false)

func _ella_tick(delta: float) -> void:
	var obj := ella_cerca
	if juego.madre:
		obj = maxf(obj, juego.madre.cerca())
	if juego.entidad and not aparte():
		obj = maxf(obj, juego.entidad.cerca * 0.5)
	_cerca = move_toward(_cerca, obj, delta * (0.5 if obj > _cerca else 0.3))
	juego.amarilla = _cerca
	# el último sitio con luz y sin nadie detrás
	_t_seguro -= delta
	if _t_seguro <= 0.0:
		_t_seguro = 1.0
		var pl: AetherPlayerFP = juego.player
		if not preso and pl.is_on_floor() and _cerca < 0.25 and juego.historia.escondido.is_empty() and not (juego.damian and juego.damian.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]) and juego._dentro and a_salvo_de_ella():
			var p := pl.global_position
			_seguro = {"p": [p.x, p.y, p.z], "yaw": pl.rotation.y}
	# la cerilla
	_llama_tick(delta)
	if _t_cerilla > 0.0:
		_t_cerilla -= delta * (0.6 if protege else 1.0)
		if _cerilla:
			var f := clampf(_t_cerilla * 2.0, 0.0, 1.0)
			var l: OmniLight3D = _cerilla.get_node("luz")
			l.light_energy = (1.5 + 0.2 * sin(tiempo * 21.0)) * f
			(_cerilla.get_node("llama") as Node3D).scale = Vector3.ONE * (0.2 + 0.8 * f)
			(_cerilla.get_node("llama") as Node3D).rotation.z = -0.9 * _cerca + 0.08 * sin(tiempo * 9.0)
		if _t_cerilla <= 0.0:
			if _cerilla:
				_cerilla.visible = false
			vibrar(30, 0.3)
	var puede: bool = int(inventos.llevo["cerillas"]) > 0 and _t_cerilla <= 0.0 and not preso and juego.historia.escondido.is_empty() and (_cerca > 0.3 or not juego.flash.visible)
	juego.touch.set_visible_button("cerilla", puede and not explorar)
	juego.touch.set_visible_button("proteger", _t_cerilla > 0.0 and not explorar)
	juego.touch.set_label("cerilla", "CERILLA %d" % int(inventos.llevo["cerillas"]))
	if puede and Input.is_action_just_pressed("cerilla"):
		encender_cerilla()
	# las velas que has puesto: Damian las ve y las apaga
	var dm = juego.damian
	for i in range(_velas.size() - 1, -1, -1):
		var v: Dictionary = _velas[i]
		(v["luz"] as OmniLight3D).light_energy = 1.3 + 0.12 * sin(tiempo * 8.0 + i)
		if dm and dm.visible and dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE, GwDamian.S.INVESTIGA]:
			var dd: float = dm.global_position.distance_to(v["p"])
			if dd < 1.7:
				(v["n"] as Node3D).queue_free()
				_velas.remove_at(i)
				ZarekSonido.en(juego, "aliento", v["p"], -4.0, 16.0, 1.4)
			elif dd < 7.5 and dm.estado != GwDamian.S.INVESTIGA and dm._ve_punto(dm._ojos(), (v["p"] as Vector3) + Vector3(0, 0.4, 0)):
				dm.oir(v["p"], 8.0)

## La llama en la mano: el aire viene a rachas (fuera, más; con ella cerca, sin que haya aire). Primero se tumba y se oye, y es el
## aviso; si la otra mano no está delante, se apaga. Corriendo dura lo que tarda en apagarla la carrera.
func _llama_tick(delta: float) -> void:
	if _t_cerilla <= 0.0:
		protege = false
		viento_llama = move_toward(viento_llama, 0.0, delta * 3.0)
		return
	if not Input.is_action_pressed("proteger"):
		_cer_suelta = true
	var pl: AetherPlayerFP = juego.player
	var libre: bool = juego.evan == null or not juego.evan.mano.ev.gesto.has("Left") and not juego.evan.mano.gesticula
	protege = (_cer_suelta and Input.is_action_pressed("proteger") or con_la_mano) and libre and not preso and juego.historia.escondido.is_empty()
	var meta := 0.0
	if _soplo < 0.0:
		_t_soplo -= delta
		if _t_soplo <= 0.0:
			_soplo = 0.0
			_sin_mano = 0.0
			if _cerca > 0.55:
				ZarekSonido.en(juego, "aliento", pl.camera.global_position - pl.camera.global_basis.z * 0.7, -2.0, 6.0, 0.8)
			else:
				ZarekSonido.en(juego, "gw_racha", pl.camera.global_position + pl.camera.global_basis.x * 1.2, -13.0, 9.0, 1.25)
	else:
		_soplo += delta
		meta = smoothstep(0.0, 0.7, _soplo) * (1.0 - smoothstep(1.35, 1.8, _soplo))
		if _soplo > 0.75 and _soplo < 1.4 and not protege:
			_sin_mano += delta
			if _sin_mano > 0.2:
				_apaga_llama()
				return
		if _soplo > 1.8:
			_soplo = -1.0
			_t_soplo = _rng.randf_range(2.6, 4.6) * float([1.5, 1.15, 0.9, 0.75][dif]) * (0.6 if _cerca > 0.55 else (0.65 if not juego._dentro else 1.0))
	var v := Vector2(pl.velocity.x, pl.velocity.z).length()
	_corre_llama = maxf(0.0, _corre_llama + (delta if v > 3.4 and not protege else -delta * 2.0))
	meta = maxf(meta, _corre_llama)
	if _corre_llama > 1.0:
		_apaga_llama()
		return
	viento_llama = lerpf(viento_llama, meta * (0.3 if protege else 1.0), minf(1.0, delta * 9.0))

func _apaga_llama() -> void:
	_t_cerilla = 0.0001        # se acaba en este mismo fotograma, como si se hubiera consumido
	_soplo = -1.0
	_corre_llama = 0.0
	protege = false
	vibrar(60, 0.6)
	ZarekSonido.en(juego, "aliento", juego.player.camera.global_position + Vector3(0, -0.2, 0), -9.0, 5.0, 1.9)

func encender_cerilla() -> void:
	inventos.llevo["cerillas"] = int(inventos.llevo["cerillas"]) - 1
	_t_cerilla = 12.0
	_cer_suelta = false
	_soplo = -1.0
	_corre_llama = 0.0
	_t_soplo = _rng.randf_range(2.4, 3.6)
	consejo("llama", "El aire apaga la cerilla, y ella también. Cuando la llama se tumbe, mantén PROTEGER: la tapas con la mano. Así dura más, pero andas despacio y alumbra poco.")
	if juego.evan:
		return          # la enciende con las manos, y la llama va en la punta (GwManos)
	ZarekSonido.en(juego, "cerilla", juego.player.camera.global_position + Vector3(0, -0.3, 0), -2.0, 8.0)
	if _cerilla == null:
		_cerilla = Node3D.new()
		juego.player.camera.add_child(_cerilla)
		_cerilla.position = Vector3(0.2, -0.17, -0.5)
		var ll := Node3D.new()
		ll.name = "llama"
		_cerilla.add_child(ll)
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.022, 0.05)
		q.mesh = qm
		q.position.y = 0.025
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = juego.interior._halo_tex() if juego.interior else null
		m.albedo_color = Color(1.0, 0.72, 0.32)
		m.disable_fog = true
		q.material_override = m
		ll.add_child(q)
		var pa := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.0024, 0.045, 0.0024)
		pa.mesh = b
		pa.position = Vector3(0, -0.02, 0)
		var mp := StandardMaterial3D.new()
		mp.albedo_color = Color(0.35, 0.25, 0.15)
		pa.material_override = mp
		_cerilla.add_child(pa)
		var l := OmniLight3D.new()
		l.name = "luz"
		l.light_color = Color(1.0, 0.62, 0.28)
		l.omni_range = 5.0
		l.shadow_enabled = false
		_cerilla.add_child(l)
	_cerilla.visible = true

## Una vela encendida en el suelo: ahí ella no se acerca. Damian, si la ve, viene a apagarla.
func poner_vela(p: Vector3) -> void:
	var n := Node3D.new()
	juego.add_child(n)
	n.global_position = p
	var c := lugares._cirio(p, n, 0.16, 1.3)
	var l: OmniLight3D = null
	for x in n.find_children("*", "OmniLight3D", true, false):
		l = x
	if l == null:
		l = OmniLight3D.new()
		l.light_color = Color(1.0, 0.62, 0.3)
		l.position.y = 0.4
		n.add_child(l)
	l.omni_range = 5.0
	_velas.append({"p": p, "n": n, "luz": l})
	consejo("vela", "Mientras arda, ella no se acerca a la vela. Pero él la ve de lejos.")

func _oido_tick(delta: float) -> void:
	var k := 0.0 if sordo else oye
	_db = move_toward(_db, k, delta * (3.0 if k < _db else 0.5))
	var m := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(m, linear_to_db(maxf(0.0001, _db)))
	AudioServer.set_bus_mute(m, _db < 0.004)

var _pulso := 0.0
var _pulso_d := Vector2.ZERO
## Un temblor del suelo que se ve en el borde de la pantalla, hacia donde está lo que anda (para quien juega sordo).
## Blanquecino, sus pasos; ámbar, se está fijando en ti; rojo, viene.
var _pulso_c := Color(0.62, 0.64, 0.66)
func pulso(de: Vector3, k: float, c := Color(0.62, 0.64, 0.66)) -> void:
	_pulso_c = c
	var cam: Camera3D = juego.player.camera
	var v := cam.global_transform.basis.inverse() * (de - cam.global_position)
	_pulso_d = Vector2(v.x, v.z).normalized()
	_pulso = maxf(_pulso, k)

func _exit_tree() -> void:
	var m := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(m, false)
	AudioServer.set_bus_volume_db(m, 0.0)

func _al_titulo() -> void:
	get_tree().quit_on_go_back = true
	get_tree().paused = false
	# en su propia aplicación, la portada es la suya; dentro de la otra, se vuelve al título de aquella
	get_tree().change_scene_to_file("res://greywood/greywood.tscn" if OS.has_feature("greywood") else "res://zarek/zarek.tscn")

# ================================================================================================== guardado
func guardar() -> void:
	GwTirones.nota("guarda")
	if prueba or explorar or not jugando:
		return
	var dm = juego.damian
	if preso or foto.escena or relato.ocupado() or relato.activa and not relato.caza.cogido.is_empty() or relato.no_guarda or not juego.historia.escondido.is_empty() or not juego.player.is_on_floor() or (dm and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]):
		_guardar_pend = true
		return
	_guardar_pend = false
	Aether.save.set_value(CLAVE, estado_partida())
	if _t_renglon < Time.get_ticks_msec():
		renglon("Guardado", 1.4)

## Un renglón pequeño a la izquierda: «Guardado», un logro.
var _t_renglon := 0
var _tw_renglon: Tween
func renglon(t: String, dura := 3.2) -> void:
	_lbl_guardado.text = t
	_t_renglon = Time.get_ticks_msec() + int(dura * 1000.0)
	if _tw_renglon:
		_tw_renglon.kill()
	_tw_renglon = create_tween()
	_tw_renglon.tween_property(_lbl_guardado, "modulate:a", 0.8, 0.4)
	_tw_renglon.tween_interval(dura)
	_tw_renglon.tween_property(_lbl_guardado, "modulate:a", 0.0, 0.8)

func estado_partida() -> Dictionary:
	var h: GwHistoria = juego.historia
	var pp: Vector3 = juego.player.global_position
	_punto = {"p": [pp.x, pp.y, pp.z], "yaw": juego.player.rotation.y}
	var quedan := h.objetos.map(func(o): return String(o["id"]))
	var libres := []
	var abiertas := []
	for p in juego.puertas.puertas:
		if bool(p.get("libre", false)):
			libres.append(String(p["id"]))
		if p["abierta"]:
			abiertas.append(String(p["id"]))
	var reg := []
	if juego.registro:
		for i in juego.registro.muebles.size():
			if juego.registro.muebles[i]["hecho"]:
				reg.append(i)
	return {"v": 2, "relato": relato.estado() if relato.activa else {}, "noche": "relato", "muertes": muertes_ella, "dif": dif, "cap": cap, "salud": salud, "vendas": vendas, "sangrando": sangrando, "capturas": capturas, "tiempo": tiempo,
		"usos": usos, "recuerda": recuerda, "sin_linterna": sin_linterna, "lint_suelo": linterna.estado(), "punto": _punto, "entro": _entro,
		"cogidos": GwHistoria.OBJETOS.keys().filter(func(k): return not k in quedan), "llevo": h.llevo.duplicate(), "marcas": h.marcas.duplicate(),
		"leidas": h.leidas.duplicate(), "extra": h.extra_notas.duplicate(true), "libres": libres, "abiertas": abiertas, "reg": reg,
		"recuerdos": juego.registro.encontrados.duplicate() if juego.registro else [], "botiquines": _botiquines.map(func(b): return b["hecho"]),
		"corriente": juego.elec.corriente if juego.elec else true,
		"marca": marca.estado(), "inventos": inventos.estado(), "lugares": lugares.estado(), "acecho": acecho.estado(), "refugio": refugio.estado(), "bombillas": bombillas, "camara": camara.estado(), "trampas": trampas.estado(), "acertijos": acertijos.estado(), "diario": diario.estado(), "ella": juego.madre.estado() if juego.madre else {}}

## Los nombres de antes de esta historia.
const CAMBIOS := {"cámara de Maya": "cámara de Abel", "llave de Maya": "llave del cuarto", "nota de Maya": "nota de Abel", "borrador de Maya": "carta de Nora"}
static func _al_dia(l: Array) -> Array:
	return l.map(func(x): return CAMBIOS.get(String(x), x))

func aplicar(s: Dictionary) -> void:
	for k in ["cogidos", "llevo", "leidas", "recuerdos"]:
		s[k] = _al_dia(Array(s.get(k, [])))
	if s.has("maya"):
		s["recuerda"] = s["maya"]
	if (s.get("marcas", {}) as Dictionary).has("maya_vista"):
		s["marcas"]["puerta_vista"] = true
	var h: GwHistoria = juego.historia
	dif = int(s.get("dif", 1))
	cap = int(s.get("cap", 1))
	salud = maxf(40.0, float(s.get("salud", 100.0)))
	vendas = int(s.get("vendas", 0))
	sangrando = bool(s.get("sangrando", false))
	capturas = int(s.get("capturas", 0))
	tiempo = float(s.get("tiempo", 0.0))
	_olido = -1.0
	linterna.aplicar(s.get("lint_suelo", {}))
	usos = s.get("usos", {})
	recuerda = bool(s.get("recuerda", false))
	_entro = bool(s.get("entro", false))
	for ob in h.objetos.duplicate():
		if String(ob["id"]) in s.get("cogidos", []):
			(ob["nodo"] as Node3D).queue_free()
			h.objetos.erase(ob)
	h.llevo = Array(s.get("llevo", []))
	h.marcas = s.get("marcas", {})
	h.leidas = Array(s.get("leidas", []))
	h.extra_notas = s.get("extra", {})
	h._actualizar_llevo()
	for p in juego.puertas.puertas:
		var id := String(p["id"])
		if id in s.get("libres", []):
			p["libre"] = true
			if p.has("candado_n"):
				(p["candado_n"] as Node3D).queue_free()
				p.erase("candado_n")
		var abierta: bool = id in s.get("abiertas", [])
		if abierta != bool(p["abierta"]):
			juego.puertas._poner(p, GwPuertas.ABIERTA if abierta else 0.0)
			p["abierta"] = abierta
	if juego.registro:
		for i in s.get("reg", []):
			if int(i) < juego.registro.muebles.size():
				juego.registro.muebles[int(i)]["hecho"] = true
		juego.registro.encontrados = Array(s.get("recuerdos", []))
	var bo: Array = s.get("botiquines", [])
	for i in mini(bo.size(), _botiquines.size()):
		_botiquines[i]["hecho"] = bool(bo[i])
	if juego.elec and not bool(s.get("corriente", true)) and juego.elec.corriente:
		juego.elec.pulsar_general()
	if h.tiene("cámara de Abel") and juego.coches:
		for c in juego.coches.coches:
			if String(c["nombre"]) == "g_coche_maya2":
				c["hecho"]["asiento"] = true
				for o in c.get("cosas", {}).get("asiento", []):
					if is_instance_valid(o):
						(o as Node3D).visible = false
	trampas.aplicar(s.get("trampas", {}))
	inventos.aplicar(s.get("inventos", {}))
	bombillas = int(s.get("bombillas", 4))
	camara.aplicar(s.get("camara", {}))
	lugares.aplicar(s.get("lugares", {}))
	acecho.aplicar(s.get("acecho", {}))
	refugio.aplicar(s.get("refugio", {}))
	acertijos.aplicar(s.get("acertijos", {}))
	diario.aplicar(s.get("diario", {}))
	if juego.madre:
		juego.madre.aplicar(s.get("ella", {}))
	muertes_ella = int(s.get("muertes", 0))
	marca.aplicar(s["marca"] if s.get("marca") is Dictionary else {})
	_punto = s.get("punto", {})
	_colocar(_punto)
	relato.aplicar(s.get("relato", {}))

# ================================================================================================== respiración, flash
## Agacharse y levantarse con su botón (C). Hasta la actualización 15 el botón estaba puesto y no lo escuchaba nadie: las pruebas
## agachaban a Evan por dentro. Ahora se prueba con el dedo (tests/gw_botones.gd). Delante de una cama o una mesa, se mete debajo.
var _t_corre_ag := 0.0
func _agacha_tick(delta: float) -> void:
	var pl: AetherPlayerFP = juego.player
	var fuera: bool = juego.historia.escondido.is_empty()
	var hueco: Dictionary = guaridas.a_mano() if fuera and not pl.crouching and not explorar else {}
	juego.touch.set_visible_button("agachar", fuera and not preso and not relato.ocupado())
	juego.touch.set_label("agachar", "LEVANTAR" if pl.crouching else ("METERSE DEBAJO" if not hueco.is_empty() else "AGACHAR"))
	if not activa() or menu != null or preso or not fuera or pl.frozen or relato.ocupado() or acertijos.activo != "" or diario.abierto:
		return
	if Input.is_action_just_pressed("agachar"):
		if not hueco.is_empty():
			juego.historia.usar({"k": "esconderse", "e": hueco})
			return
		if pl.crouching and pl._techo_bajo():
			juego.aviso("Aquí no quepo de pie.")
		else:
			pl.crouching = not pl.crouching
			_ag_solo = false
			vibrar(40, 0.6)
			if pl.crouching:
				consejo("agachado", "Agachado casi no haces ruido. Con la luz apagada, o detrás de un mueble, el ojo se cierra: no te ve.")
	_techo_tick(pl)
	# si vienen a por él y empuja para correr, se levanta solo
	_t_corre_ag = _t_corre_ag + delta if pl.crouching and acosado() and (pl.run_override or Input.is_action_pressed("dash")) else 0.0
	if _t_corre_ag > 0.25 and not pl._techo_bajo():
		pl.crouching = false

## En los túneles, donde el techo baja se agacha solo y al salir se levanta: nadie tiene que adivinar que ahí hacía falta un botón.
var _ag_solo := false
func _techo_tick(pl: AetherPlayerFP) -> void:
	if pl.global_position.y > -4.0 or has_meta("sin_techo"):
		if _ag_solo and not pl._techo_bajo():
			_ag_solo = false
			pl.crouching = false
		return
	var v := pl.global_basis * Vector3(pl.move_override.x, 0, pl.move_override.y)
	if v.length() < 0.1:
		v = pl.global_basis * Vector3(Input.get_axis("left", "right"), 0, Input.get_axis("up", "down"))
	v = v.normalized()
	var sp := juego.get_world_3d().direct_space_state as PhysicsDirectSpaceState3D
	var bajo := pl._techo_bajo()
	for d: float in [0.45, 0.85]:
		var a := pl.global_position + Vector3(0, 0.6, 0)
		var b := a + v * d
		if bajo or v == Vector3.ZERO or not sp.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty():
			break
		bajo = not sp.intersect_ray(PhysicsRayQueryParameters3D.create(b, b + Vector3(0, 1.3, 0), 1)).is_empty()
	if bajo and not pl.crouching:
		pl.crouching = true
		_ag_solo = true
		vibrar(40, 0.6)
	elif _ag_solo and not bajo and pl.crouching and v != Vector3.ZERO:
		pl.crouching = false
		_ag_solo = false

func acosado() -> bool:
	var dm: GwDamian = juego.damian
	return dm != null and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE] or juego.madre != null and juego.madre.cerca() > 0.45

func _aliento_tick(delta: float) -> void:
	# el aliento se le corta solo con uno de los dos encima (la mano a la boca, el corazón en los oídos). El botón es solo para la puerta
	juego.touch.set_visible_button("aliento", aguanta.activo)
	var dm: GwDamian = juego.damian
	var p: Vector3 = juego.player.global_position
	conteniendo = not juego.historia.escondido.is_empty() and not aguanta.activo and guaridas.ruido < 1.0 and (dm != null and dm.visible and dm.global_position.distance_to(p) < 5.0 and absf(dm.global_position.y - p.y) < 2.0 \
		or juego.madre != null and juego.madre.visible and juego.madre.global_position.distance_to(p) < 5.0)
	aire = minf(1.0, aire + delta / 5.0)
	guaridas.tick(delta)

## El botón FLASH: un disparo a ciegas, para defenderse.
func flash() -> void:
	if _t_flash > 0.0 or not camara.tengo() or preso or bombillas <= 0:
		return
	if camara.abierta:
		camara.dispara()
		return
	consejo("bombillas", "Cada disparo gasta una foto del cartucho.")
	var tarda: float = juego.evan.mano.camara() if juego.evan else 0.0
	if tarda > 0.0:
		_t_flash = 0.0
		await get_tree().create_timer(tarda, false).timeout
		if preso or matando or fin != "":
			return
	camara.dispara(true)

## Lo que hace la luz: ciega a Damian, echa a la madre y se ve desde lejos.
func destello() -> void:
	juego.flash_camara()
	if relato.activa and relato.parte6.flash():
		return
	var cam: Camera3D = juego.player.camera
	acude(juego.player.global_position)
	var dm = juego.damian
	if dm and dm.visible and _delante(dm.global_position + Vector3(0, 1.6, 0), 8.5):
		dm.cegar(3.4)
	if juego.madre and juego.madre.visible and _delante(juego.madre.global_position + Vector3(0, 1.4, 0), 9.0):
		juego.madre.fogonazo()
	if dm:
		dm.oir(cam.global_position, 5.0)

func _delante(p: Vector3, lejos: float) -> bool:
	var cam: Camera3D = juego.player.camera
	var v := p - cam.global_position
	if v.length() > lejos or (-cam.global_transform.basis.z).dot(v.normalized()) < 0.62:
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p, 1)
	return juego.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Vibración. Los motores de los teléfonos no llegan a moverse con golpes de menos de ~20 ms ni a media fuerza: hasta la actualización 15 casi
## todo se pedía por debajo de eso y no se notaba. Aquí se lleva a lo que se siente, y un golpe flojo no corta uno fuerte que esté sonando.
var vib_k := 1.0               # ajustes: 1 fuerte, 0.55 suave
var _vib_t := 0
var _vib_a := 0.0
var vib_n := 0                 # las pruebas cuentan
func vibrar(ms: int, amp: float) -> void:
	if not prueba and jugando:
		_vibra(ms, 0.3 + 0.7 * clampf(amp, 0.0, 1.0))

func _vibra(ms: int, a: float) -> void:
	if not vibracion:
		return
	a = clampf(a * vib_k, 0.08, 1.0)
	var m := clampi(int(ms * 1.2) + 12, 24, 900)
	var ya := Time.get_ticks_msec()
	if ya < _vib_t and a < _vib_a * 0.95:
		return
	_vib_t = ya + m
	_vib_a = a
	vib_n += 1
	Input.vibrate_handheld(m, a)

## Lo que Evan toca con las manos, cuando de verdad lo toca (la puerta que cede, el pomo que no, el interruptor).
func nota(que: String, espera := 0.0) -> void:
	var l: Array = {"puerta": [[0.0, 45, 0.55], [0.22, 24, 0.35]], "no_cede": [[0.0, 30, 0.9], [0.16, 30, 0.9]], "clic": [[0.0, 14, 0.75]], "coge": [[0.0, 24, 0.6]]}.get(que, [])
	for q in l:
		if espera + float(q[0]) <= 0.0:
			vibrar(q[1], q[2])
		else:
			get_tree().create_timer(espera + float(q[0]), false).timeout.connect(vibrar.bind(q[1], q[2]))

## Cada botón, un toque en la mano: seco los normales, más hondo los de actuar.
const PESO_BOTON := {"usar": [26, 0.75], "agachar": [20, 0.6], "flash": [45, 1.0], "empujar": [70, 1.0], "lanzar": [40, 0.9], "extra": [32, 0.8], "poner": [32, 0.8], "quemar": [60, 1.0], "linterna": [16, 0.8]}
func boton_tocado(a: String) -> void:
	var q: Array = PESO_BOTON.get(a, [18, 0.6])
	_vibra(q[0], q[1])

func consejo(id: String, txt: String) -> void:
	if id in _consejos or prueba:
		return
	_consejos.append(id)
	Aether.save.set_value(CLAVE_CONSEJOS, _consejos)
	juego.aviso(txt)

# ================================================================================================== lo que se toca
func buscar(cam: Camera3D) -> Dictionary:
	if preso:
		return {"k": "tirar", "s": -1.0}
	if relato.ocupado():
		return {} if relato.paso.yendo else {"k": "nada", "s": -1.0, "txt": "SOLTAR"}
	if foto.escena or fin != "" or refugio.abierto:
		return {}
	if relato.activa and not relato.caza.cogido.is_empty():
		return {"k": "abrir_cepo", "s": -1.0, "txt": relato.caza.texto()}
	var o := cam.global_position
	var f := -cam.global_transform.basis.z
	var mejor := {}
	var bs := 99.0
	if bloqueos.mirando:
		return {}
	var lista: Array = acertijos.puntos() + lugares.puntos()
	if relato.activa:
		lista += relato.puntos() + relato.caza.puntos() + armas.puntos() + trampas.puntos() + inventos.puntos() + acecho.puntos() + refugio.puntos()
	if linterna.en_suelo():
		lista.append(linterna.punto())
	elif sin_linterna and _linterna_mesa:
		lista.append({"k": "linterna", "p": _linterna_mesa.global_position, "txt": "COGER LA LINTERNA", "r": 2.4})
	for b in _botiquines:
		if not b["hecho"] and not explorar:
			lista.append({"k": "botiquin", "p": b["p"], "b": b, "txt": "ABRIR EL BOTIQUÍN", "r": 1.9})
	for pt in lista:
		var s: float = juego.historia._puntua(o, f, pt["p"], float(pt.get("r", 2.0)) + (0.35 if (pt["p"] as Vector3).y < o.y - 1.2 else 0.0), 0.72)      # lo del suelo, sin tener que pisarlo
		if s > 50.0:
			continue
		s *= float(pt.get("peso", 0.8))
		if s < bs and _a_mano(o, pt["p"]):
			bs = s
			mejor = pt
			mejor["s"] = s
	return mejor

## Nada se coge a través de una pared, del suelo o de una puerta cerrada (solo cuentan muros, suelos y hojas; los muebles no).
func _a_mano(o: Vector3, p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(o, p, GwOido.CAPA)
	var r := juego.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty():
		return true
	if (r["position"] as Vector3).distance_to(p) >= 0.45:
		return false
	# pegado a una pared vale; al otro lado de ella, no: visto desde la cosa también habría pared en medio
	var v := PhysicsRayQueryParameters3D.create(p, o, GwOido.CAPA)
	var s := juego.get_world_3d().direct_space_state.intersect_ray(v)
	return s.is_empty() or (s["position"] as Vector3).distance_to(o) < 0.3 or (s["normal"] as Vector3).dot(o - p) > 0.0

func texto(o: Dictionary) -> String:
	return "TIRAR DE LA CUERDA" if o.get("k", "") == "tirar" else String(o.get("txt", ""))

func usar(o: Dictionary) -> void:
	match String(o.get("k", "")):
		"tirar":
			tirar()
		"linterna_suelo":
			linterna.coge()
		"linterna":
			if juego.evan:
				juego.evan.mano.toca(o["p"], 1.8)
			sin_linterna = false
			_linterna_en_mesa(false)
			juego.flash.visible = true
			ZarekSonido.en(juego, "interruptor", o["p"], -8.0, 6.0)
		"botiquin":
			o["b"]["hecho"] = true
			if juego.evan:
				juego.evan.mano.toca(o["p"], 1.5)
			ZarekSonido.en(juego, "armario", o["p"], -10.0, 8.0, 1.5)
			_dar_venda("Un botiquín viejo. Queda un rollo de vendas limpio.")
		"caza":
			relato.caza.usar(o)
		"relato", "ojo":
			relato.usar(o)
		"abrir_cepo":
			relato.caza.soltarse()
		"lugar":
			lugares.usar(o)
		"robar", "sabotaje":
			acecho.usar(o)
		"refugio":
			refugio.usar(o)
		"revolver":
			armas.mirar_revolver()
		"pieza", "dibujo", "escena", "recoger", "gas", "bolsillos":
			inventos.usar(o)
		"acertijo":
			acertijos.usar(o)
		"trampa_coger", "trampa_quitar", "lampara", "grifo", "cable", "radio":
			trampas.usar(o)

## El destello se ve desde lejos.
func acude(p: Vector3) -> void:
	if juego.damian:
		juego.damian.oir(p, 5.0)

# ================================================================================================== cada fotograma
func _process(delta: float) -> void:
	if juego == null or juego.player == null:
		return
	if get_tree().paused:
		return
	_velo_tick(delta)
	_oido_tick(delta)
	if not jugando:
		return
	var pl: AetherPlayerFP = juego.player
	tiempo += delta
	_inv = maxf(0.0, _inv - delta)
	_t_flash = maxf(0.0, _t_flash - delta)
	_t_rev -= delta
	if _t_rev <= 0.0:
		_t_rev = 0.3
		_revisar()
		if _guardar_pend and not prueba:
			guardar()
	if explorar or prueba and not preso and salud >= 100.0:
		if explorar:
			juego.touch.set_visible_button("aliento", false)
			_agacha_tick(delta)
			return
	if preso:
		_preso_tick(delta)
	_sangre_tick(delta)
	_curar_tick(delta)
	_ella_tick(delta)
	relato.tick(delta)
	marca.tick(delta)
	panico.tick(delta)
	aguanta.tick(delta)
	linterna.tick(delta)
	if juego.historia:
		_agacha_tick(delta)
		_aliento_tick(delta)
		if juego.historia.escondido.is_empty() and not preso:
			# herido se cojea; vendándose casi no se anda
			var m := 1.0
			if _curando >= 0.0:
				m = 0.35
			elif salud < 30.0:
				m = 0.8 if dif >= 2 else 0.88      # herido y sin aire no había manera de dejarle atrás: un golpe traía los otros tres
			elif sangrando:
				m = 0.88 if dif >= 2 else 0.94
			if protege:
				m *= 0.62
				pl.run_override = false
			pl.speed_mult = m
	pl.stamina_max = [12.0, 8.5, 7.0, 6.0][dif] * (1.12 if relato.preguntas and relato.preguntas.sabe("dormido") else 1.0) * (1.1 if relato.hechos.has("valor") else 1.0) * (1.0 - 0.18 * marca.v - 0.2 * _cerca)
	pl.balanceo = 1.7 + (1.3 if sangrando or salud < 35.0 else 0.0)
	if sin_linterna and juego.flash.visible:
		juego.flash.visible = false
	var puede := vendas > 0 and (salud < 92.0 or sangrando) and _curando < 0.0 and not preso
	juego.touch.set_visible_button("curar", puede)
	juego.touch.set_visible_button("linterna", not sin_linterna and not relato.gesto.apoyada)
	juego.touch.set_label("curar", "VENDAR %d" % vendas)
	juego.touch.set_visible_button("flash", camara.tengo() and _t_flash <= 0.0 and not preso and bombillas > 0)
	juego.touch.set_label("flash", "DISPARAR" if camara.abierta else "FLASH %d" % bombillas)
	# sin ninguna, al cabo de un rato se le ocurre que una gastada aún puede dar un destello
	if bombillas <= 0 and camara.tengo():
		_t_bombilla += delta
		if _t_bombilla > 100.0:
			_t_bombilla = 0.0
			bombillas = 1
	if puede and Input.is_action_just_pressed("curar"):
		curar()
	if Input.is_action_just_pressed("flash"):
		flash()
	juego.touch.set_visible_button("foto", camara.tengo() and not preso and not camara.abierta)
	juego.touch.set_label("foto", "CÁMARA")
	if Input.is_action_just_pressed("foto"):
		camara.alterna()
	camara.tick(delta)
	if Input.is_action_just_pressed("pausa") and not prueba:
		pausa()
	_acciones(delta)
	_empuje_tick(delta)
	_marca_linterna(delta)

## Preparar trampas, bloquear puertas y mirar por la cerradura.
func _acciones(delta: float) -> void:
	armas.tick(delta)
	trampas.tick(delta)
	inventos.tick(delta)
	acecho.tick(delta)
	lugares.tick(delta)
	refugio.tick(delta)
	bloqueos.tick(delta)
	diario.boton(menu == null and not foto.escena and acertijos.activo == "" and not refugio.abierto and not juego.historia.panel.visible)
	var libre: bool = not preso and not relato.ocupado() and juego.historia.escondido.is_empty() and not foto.escena
	var lleva: bool = juego.fisica != null and juego.fisica.llevado != null
	var to: AetherTouchFP = juego.touch
	var ex: String = bloqueos.opcion() if libre and not lleva else ""
	to.set_visible_button("extra", ex != "")
	to.set_label("extra", {"APARTAR EL MUEBLE": "APARTAR", "DEJAR DE MIRAR": "DEJAR"}.get(ex, ex))
	if ex != "" and Input.is_action_just_pressed("extra"):
		bloqueos.hacer()
	# lo que se puede preparar aquí: lo que inventas y, si no, lo que llevas hecho (cepo, latas)
	var ops: Array = inventos.opciones().duplicate() if libre and not lleva and not bloqueos.mirando else []
	if libre and not lleva and inventos.armando.is_empty() and ex != "DEJAR DE MIRAR":
		var co: Dictionary = trampas.colocable()
		if not co.is_empty():
			ops.append({"id": "poner", "txt": "PONER EL CEPO" if co["k"] == "cepo" else "ATAR LAS LATAS"})
	if not inventos.armando.is_empty():
		ops = []
	var op: Dictionary = ops[inventos._sel % ops.size()] if not ops.is_empty() else {}
	to.set_visible_button("poner", not op.is_empty())
	to.set_visible_button("cambiar", ops.size() > 1)
	if not op.is_empty():
		to.set_label("poner", _dos_lineas(String(op["txt"])))
		to.set_label("cambiar", "OTRA")
		if Input.is_action_just_pressed("poner"):
			if op["id"] == "poner":
				trampas.poner()
			else:
				inventos.hacer(op)
		elif ops.size() > 1 and Input.is_action_just_pressed("cambiar"):
			inventos.otra()
	to.set_visible_button("atras", relato.gesto.puede_atras())
	_guia_tick(delta)

# ---- con un pulgar en el mando, los botones de arriba (DIARIO, pausa) no notan el otro dedo: Godot solo hace de ratón con el primero
var _puestos := {}
func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE and menu != null:
		get_viewport().set_input_as_handled()
		if ajustes._hay():
			ajustes._atras()
		elif get_tree().paused and jugando:
			_seguir()
		return
	if not e is InputEventScreenTouch or not jugando:
		return
	var otro := false
	for k in _puestos:
		otro = otro or k != e.index
	if not e.pressed:
		_puestos.erase(e.index)
		return
	_puestos[e.index] = true
	if otro:
		for b: Button in [_btn_pausa, diario._boton]:
			if b and b.is_visible_in_tree() and b.get_global_rect().grow(8.0).has_point(e.position):
				get_viewport().set_input_as_handled()
				b.pressed.emit()
				return

# ================================================================================================== quitárselo de encima
var _t_empuje := 0.0
const EMPUJE := [40.0, 80.0, 120.0, 180.0]      # lo que tarda Evan en volver a tener fuerzas
## Con Damian encima, un empujón: trastabilla unos segundos. Es para correr, no para ganar: no se puede repetir hasta pasado un rato.
func _empuje_tick(delta: float) -> void:
	_t_empuje = maxf(0.0, _t_empuje - delta)
	var dm: GwDamian = juego.damian
	var si := _puede_empujar(dm)
	juego.touch.set_visible_button("empujar", si)
	if si:
		juego.touch.set_visible_button("usar", false)
		consejo("empujar", "EMPUJAR te lo quita de encima unos segundos. Corre y escóndete: Evan tarda en recuperar las fuerzas.")
		if Input.is_action_just_pressed("empujar"):
			empujar()

func _puede_empujar(dm: GwDamian) -> bool:
	return _t_empuje <= 0.0 and dm != null and dm.visible and not dm.escena and jugando and not preso and not matando and not aguanta.activo and juego.historia.escondido.is_empty() and not relato.ocupado() \
		and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE] and dm.global_position.distance_to(juego.player.global_position) < 2.5 and absf(dm.global_position.y - juego.player.global_position.y) < 1.3

func empujar() -> void:
	var dm: GwDamian = juego.damian
	if not _puede_empujar(dm):
		return
	_t_empuje = EMPUJE[dif]
	var t: float = juego.evan.mano.empellon() if juego.evan else 0.0
	var pl: AetherPlayerFP = juego.player
	# se gira hacia él lo que haga falta
	var v := dm.global_position + Vector3(0, 1.4, 0) - pl.camera.global_position
	pl.set_look(lerp_angle(pl._yaw, atan2(-v.x, -v.z), 0.85), lerpf(pl._pitch, 0.0, 0.7))
	_inv = maxf(_inv, 0.9)
	get_tree().create_timer(maxf(0.05, t), false).timeout.connect(func():
		if not is_instance_valid(dm) or dm.global_position.distance_to(pl.global_position) > 3.0:
			return
		dm.empujado(pl.global_position, [4.0, 2.8, 2.2, 1.7][dif])
		ZarekSonido.en(juego, "impacto_mueble", dm.global_position + Vector3(0, 1.3, 0), 0.0, 14.0, 0.75)
		vibrar(140, 1.0)
		pl.shake(1.6)
		pl.adrenalina = 2.2
		relato.roba(true)
		juego.evan.asustar(1.0))

# ================================================================================================== la linterna perdida
var _mk_lint: Label
var _t_lint := 0.0
## Si se le ha caído y no la encuentra, a los pocos segundos una marca pequeña dice hacia dónde está.
func _marca_linterna(delta: float) -> void:
	var p := Vector3.INF
	if linterna.en_suelo():
		p = linterna.cuerpo.global_position
	elif sin_linterna and _linterna_mesa and _linterna_mesa.visible and not preso:
		p = _linterna_mesa.global_position
	_t_lint = _t_lint + delta if p != Vector3.INF and jugando else 0.0
	if _mk_lint == null:
		_mk_lint = _etiqueta(17, Color(1.0, 0.86, 0.55))
		_mk_lint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_mk_lint.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_mk_lint.custom_minimum_size = Vector2(200, 0)
		capa.add_child(_mk_lint)
	var cam: Camera3D = juego.player.camera
	var d := cam.global_position.distance_to(p) if p != Vector3.INF else 0.0
	var ver := _t_lint > 3.0 and d > 1.8 and d < 40.0 and cam.current
	_mk_lint.visible = ver
	if not ver:
		return
	var t := capa.get_viewport().get_visible_rect().size
	var q := cam.unproject_position(p + Vector3(0, 0.25, 0))
	var loc := cam.global_transform.affine_inverse() * p
	var m := Vector2(110, 90)
	if loc.z > -0.1:                 # detrás: abajo, hacia el lado por el que hay que girar
		q = Vector2(t.x - m.x if loc.x > 0.0 else m.x, t.y * 0.62)
	q = q.clamp(m, t - m)
	_mk_lint.text = "●\nlinterna · %d m" % maxi(1, int(round(d)))
	_mk_lint.modulate.a = clampf(_t_lint - 3.0, 0.0, 1.0) * (0.55 + 0.25 * sin(tiempo * 3.0))
	_mk_lint.position = q - Vector2(100, 20)

## El texto del botón, partido por la mitad.
static func _dos_lineas(t: String) -> String:
	var p := t.split(" ")
	if p.size() < 2:
		return t
	var mejor := t
	var md := 99
	for i in range(1, p.size()):
		var a := " ".join(p.slice(0, i))
		var b := " ".join(p.slice(i))
		if absi(a.length() - b.length()) < md:
			md = absi(a.length() - b.length())
			mejor = a + "\n" + b
	return mejor

# ---- los primeros pasos: una frase cada vez, y se va en cuanto lo haces
var _guia := -1
var _lbl_guia: Label
var _gv := {}
const GUIA := ["Arrastra el dedo por la derecha para mirar", "Pon el dedo en la izquierda y muévelo para andar", "Empuja hasta el borde para correr. Correr hace ruido", "LUZ apaga y enciende la linterna. Sin ella te ven peor",
	"AGACHAR: más lento, casi sin ruido", "Acércate a las cosas: USAR dice qué puedes hacer con ellas"]
func _guia_tick(delta: float) -> void:
	if _guia < 0:
		return
	if preso or juego.historia.panel.visible or relato.gesto.abierto or mision._t_cartel >= 0.0 or mision.actual.has("urge") or _guia > 0 and not juego.historia.escondido.is_empty():      # en el armario solo se puede mirar
		_lbl_guia.modulate.a = 0.0
		return
	var pl: AetherPlayerFP = juego.player
	if _gv.is_empty():
		_gv = {"yaw": pl.rotation.y, "p": pl.global_position, "luz": juego.flash.visible, "t": 0.0, "corre": 0.0, "h": -1.0}
		_lbl_guia.text = GUIA[_guia]
	_gv["t"] = float(_gv["t"]) + delta
	if pl.running:
		_gv["corre"] = float(_gv["corre"]) + delta
	var bien := false
	match _guia:
		0: bien = absf(wrapf(pl.rotation.y - float(_gv["yaw"]), -PI, PI)) > 0.5
		1: bien = pl.global_position.distance_to(_gv["p"]) > 3.0
		2: bien = float(_gv["corre"]) > 0.8
		3: bien = juego.flash.visible != bool(_gv["luz"])
		4: bien = pl.crouching
		5: bien = Input.is_action_just_pressed("usar")
	if float(_gv["h"]) < 0.0 and (bien and float(_gv["t"]) > 1.2 or float(_gv["t"]) > 22.0):
		_gv["h"] = 0.0
	if float(_gv["h"]) >= 0.0:
		_gv["h"] = float(_gv["h"]) + delta
	_lbl_guia.modulate.a = minf(clampf(float(_gv["t"]) * 2.0, 0.0, 1.0), clampf(1.0 - maxf(0.0, float(_gv["h"]) * 2.0), 0.0, 1.0))
	if float(_gv["h"]) > 0.9:
		_guia += 1
		_gv = {}
		if _guia >= GUIA.size():
			_guia = -1
			_lbl_guia.modulate.a = 0.0
			Aether.save.set_value("gw_guia", true)

func _velo_tick(delta: float) -> void:
	if viva and _mat_titulo:
		_mat_titulo.set_shader_parameter("luz", 0.93 + 0.05 * sin(tiempo_menu * 5.1) * sin(tiempo_menu * 1.7) + (0.5 if juego._rayo > 0.37 or juego._rayo > 0.22 and juego._rayo < 0.27 else 0.0) * juego.destellos())
		tiempo_menu += delta
	_rojo = maxf(0.0, _rojo - delta * 0.9)
	var bajo := clampf((55.0 - salud) / 55.0, 0.0, 1.0) if jugando else 0.0
	var lat := 0.5 + 0.5 * sin(tiempo * 5.2)
	_mat_velo.set_shader_parameter("rojo", clampf(_rojo * 0.85 + bajo * (0.75 + 0.2 * lat), 0.0, 1.0))
	_mat_velo.set_shader_parameter("ahogo", clampf(1.0 - aire, 0.0, 1.0) if jugando else 0.0)
	_pulso = maxf(0.0, _pulso - delta * 2.2)
	_mat_velo.set_shader_parameter("ojos", juego.madre.ojos if juego.madre and jugando and not matando else 0.0)
	_mat_velo.set_shader_parameter("pulso", _pulso)
	# sin nada que enseñar no se dibuja: a pantalla completa, y calculando ángulos en cada punto, costaba lo mismo viéndose que sin verse
	_velo.visible = float(_mat_velo.get_shader_parameter("rojo")) > 0.004 or float(_mat_velo.get_shader_parameter("ahogo")) > 0.004 or float(_mat_velo.get_shader_parameter("ojos")) > 0.04 or _pulso > 0.004
	_mat_velo.set_shader_parameter("pdir", _pulso_d)
	_mat_velo.set_shader_parameter("pcol", Vector3(_pulso_c.r, _pulso_c.g, _pulso_c.b))
	_barra.queue_redraw()

# ================================================================================================== interfaz
const TINTA := Color(0.88, 0.84, 0.74)
func _ui() -> void:
	capa = CanvasLayer.new()
	capa.layer = 66
	add_child(capa)
	_velo = ColorRect.new()
	_velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat_velo = ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float rojo = 0.0;
uniform float ahogo = 0.0;
uniform float ojos = 0.0;
uniform float pulso = 0.0;
uniform vec2 pdir = vec2(0.0, 1.0);
uniform vec3 pcol = vec3(0.6);
void fragment() {
	vec2 c = (UV - 0.5) * vec2(1.0, 0.86);
	float r = length(c) * 1.55;
	float s = sin(atan(c.y, c.x) * 7.0 + 1.3) * 0.035 + sin(atan(c.y, c.x) * 17.0) * 0.018;
	float a = smoothstep(0.52 - 0.2 * rojo, 1.0, r + s) * rojo;
	float b = smoothstep(0.95 - 0.75 * ahogo, 1.05 - 0.45 * ahogo, r) * ahogo;
	// sosteniéndole la mirada, todo lo demás se va
	b = max(b, smoothstep(0.98 - 0.68 * ojos, 1.12 - 0.42 * ojos, r + s * 0.6) * smoothstep(0.05, 0.4, ojos));
	float lado = smoothstep(0.35, 0.95, dot(normalize(c + 0.0001), pdir)) * smoothstep(0.42, 0.95, r) * pulso;
	lado *= 0.42;
	COLOR = vec4((vec3(0.32, 0.01, 0.01) * a + pcol * lado) / max(0.001, a + b + lado), clamp(a * 0.9 + b * 0.95 + lado * 0.85, 0.0, 0.97));
}"""
	_mat_velo.shader = sh
	_velo.material = _mat_velo
	capa.add_child(_velo)
	# la salud y el aliento: dos trazos finos que solo están cuando importan
	_barra = Control.new()
	_barra.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_barra.draw.connect(_dibujar_barra)
	capa.add_child(_barra)
	_lbl_obj = _etiqueta(21, TINTA)
	_lbl_obj.position = Vector2(20, 78)
	_lbl_obj.size = Vector2(620, 64)
	_lbl_obj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_obj.modulate.a = 0.0
	capa.add_child(_lbl_obj)
	_lbl_guardado = _etiqueta(19, GwArte.HUESO)
	_lbl_guardado.add_theme_font_override("font", GwArte.mano())
	_lbl_guardado.text = "Guardado"
	_lbl_guardado.position = Vector2(20, 176)
	_lbl_guardado.modulate.a = 0.0
	capa.add_child(_lbl_guardado)
	var caja := Control.new()
	caja.set_anchors_preset(Control.PRESET_FULL_RECT)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.modulate.a = 0.0
	capa.add_child(caja)
	var ag := GwArte.pinta("mancha", Color(0.01, 0.01, 0.014, 0.62), caja)
	ag.set_anchors_preset(Control.PRESET_CENTER)
	ag.offset_left = -300
	ag.offset_right = 300
	ag.offset_top = -136
	ag.offset_bottom = 30
	var tz := GwArte.pinta("trazo_1", Color(0.66, 0.09, 0.06), caja)
	tz.set_anchors_preset(Control.PRESET_CENTER)
	tz.offset_left = -135
	tz.offset_right = 135
	tz.offset_top = -30
	tz.offset_bottom = -10
	_lbl_cap = _etiqueta(26, Color(0.86, 0.80, 0.68))
	_lbl_cap.add_theme_font_override("font", GwArte.mano())
	_lbl_cap2 = _etiqueta(54, GwArte.HUESO)
	_lbl_cap3 = _etiqueta(23, Color(0.9, 0.83, 0.7))
	_lbl_cap3.add_theme_font_override("font", GwArte.mano())
	for par in [[_lbl_cap, -72.0, 32.0], [_lbl_cap2, -42.0, 66.0], [_lbl_cap3, 48.0, 32.0]]:
		var l: Label = par[0]
		l.set_anchors_preset(Control.PRESET_CENTER)
		l.offset_left = -500
		l.offset_right = 500
		l.offset_top = float(par[1]) - 60.0
		l.offset_bottom = l.offset_top + float(par[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caja.add_child(l)
	_lbl_guia = _etiqueta(24, Color(1.0, 0.96, 0.86))
	_lbl_guia.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_lbl_guia.offset_left = -320
	_lbl_guia.offset_right = 320
	_lbl_guia.offset_top = 118
	_lbl_guia.offset_bottom = 186
	_lbl_guia.add_theme_stylebox_override("normal", GwArte.mancha(Vector2(60, 14)))
	_lbl_guia.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl_guia.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl_guia.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_guia.modulate.a = 0.0
	capa.add_child(_lbl_guia)
	_negro = ColorRect.new()
	_negro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_negro.color = Color(0, 0, 0, 0)
	_negro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	capa.add_child(_negro)
	_btn_pausa = Button.new()
	_btn_pausa.text = "II"
	_btn_pausa.add_theme_font_size_override("font_size", 27)
	for e in ["normal", "hover", "pressed", "focus"]:
		var sb := GwArte._caja("aro_1", Vector2(4, 4), Color(0.93, 0.88, 0.77, 0.8))
		_btn_pausa.add_theme_stylebox_override(e, sb)
	_btn_pausa.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn_pausa.offset_left = -80
	_btn_pausa.offset_right = -18
	_btn_pausa.offset_top = 12
	_btn_pausa.offset_bottom = 74
	_btn_pausa.modulate.a = 0.8
	_btn_pausa.pressed.connect(pausa)
	_btn_pausa.visible = false
	capa.add_child(_btn_pausa)

func _etiqueta(tam: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _dibujar_barra() -> void:
	if not jugando or explorar:
		return
	var y := -34.0
	if salud < 99.0:
		_trazo_vida(y, salud / 100.0, Color(0.70, 0.11, 0.08) if salud < 45.0 else Color(0.80, 0.68, 0.5), 21.0, salud < 45.0)
		y -= 22.0
	var pl: AetherPlayerFP = juego.player
	if pl.stamina < pl.stamina_max * 0.97:
		_trazo_vida(y, pl.stamina / pl.stamina_max, Color(0.60, 0.70, 0.74), 13.0)
		y -= 20.0
	if preso:
		_trazo_vida(y, clampf(cuerda, 0.0, 1.0), Color(0.86, 0.78, 0.55), 21.0)
	elif not juego.historia.escondido.is_empty() and aire < 0.99:
		_trazo_vida(y, aire, Color(0.62, 0.78, 0.86), 21.0)

## Lo que queda de algo: una pincelada que se va borrando por la derecha.
func _trazo_vida(y: float, k: float, col: Color, alto: float, late := false) -> void:
	var t := GwArte.tex("barra")
	var tam := Vector2(230, alto * (1.0 + (0.10 * sin(tiempo * 7.0) if late else 0.0)))
	var r := Rect2(Vector2(22, y - tam.y * 0.5), tam)
	_barra.draw_texture_rect(t, r.grow_individual(3, 3, 3, 3), false, Color(0, 0, 0, 0.62))
	_barra.draw_texture_rect_region(t, Rect2(r.position, Vector2(tam.x * k, tam.y)), Rect2(0, 0, t.get_width() * k, t.get_height()), Color(col, 0.95))

# ---- menús: un fondo oscuro, un título, un texto y una columna de botones
var _col: VBoxContainer
func _menu_nuevo(titulo: String, txt := "", pie := "", fondo := 0.8) -> void:
	_cerrar_menu()
	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.mouse_filter = Control.MOUSE_FILTER_STOP
	capa.add_child(menu)
	var f := ColorRect.new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.color = Color(0.01, 0.012, 0.015, fondo * 0.72)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(f)
	# la aguada negra que entra por la izquierda: ahí va lo que se lee; a la derecha se sigue viendo la casa
	var la := GwArte.pinta("lado", Color(0.008, 0.008, 0.012, 0.93), menu)
	la.set_anchors_preset(Control.PRESET_FULL_RECT)
	la.anchor_right = 1.12 if titulo == "GREYWOOD" else 1.5
	_col = VBoxContainer.new()
	_col.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_col.offset_left = 92
	_col.offset_right = 92 + 760
	_col.grow_vertical = Control.GROW_DIRECTION_BOTH
	_col.custom_minimum_size = Vector2(760, 0)
	_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_col.add_theme_constant_override("separation", 5)
	menu.add_child(_col)
	if titulo == "GREYWOOD":
		var ti := GwArte.pinta("titulo", Color(0.90, 0.85, 0.74), _col)
		ti.custom_minimum_size = Vector2(604, 227)
		ti.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_mat_titulo = GwArte.revela(ti, 3.2 if not _titulo_visto and not prueba else 0.0)
		if txt != "":
			var lc := _etiqueta(46, Color(0.72, 0.13, 0.09))
			lc.add_theme_font_override("font", GwArte.mano())
			lc.text = txt.to_lower().capitalize().replace("Cena", "cena")
			# escrito a mano, de izquierda a derecha, cuando el título ya está
			var hu := Control.new()
			hu.clip_contents = true
			hu.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hu.rotation = -0.045
			hu.position = Vector2(380, 172)
			hu.size = Vector2(230, 70)
			ti.add_child(hu)
			lc.position = Vector2(8, 4)
			hu.add_child(lc)
			lc.modulate = Color(1.0 / 0.90, 1.0 / 0.85, 1.0 / 0.74)
			if not _titulo_visto and not prueba:
				hu.size.x = 0.0
				var we := GwArte._tw(hu)
				we.tween_interval(2.3)
				we.tween_property(hu, "size:x", 230.0, 1.1)
	else:
		var t := _etiqueta(58, GwArte.HUESO)
		t.text = titulo.substr(0, 1) + titulo.substr(1).to_lower() if titulo.length() < 22 else titulo
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size = Vector2(760, 0)
		_col.add_child(t)
		var ra := GwArte.pinta("trazo_2", Color(0.62, 0.09, 0.06), _col)
		ra.custom_minimum_size = Vector2(minf(560.0, GwArte.letra().get_string_size(t.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 58).x + 90.0), 22)
		ra.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if txt.length() > 260:
			# lo largo (los finales): el texto a la izquierda, entero, y los botones a su derecha (si no, se salían por abajo)
			_col.set_anchors_preset(Control.PRESET_TOP_LEFT)
			_col.grow_vertical = Control.GROW_DIRECTION_END
			_col.offset_left = 92
			_col.offset_top = 40
			var l := _etiqueta(31, Color(0.84, 0.80, 0.71))
			l.text = txt
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			var hu := Vector2(740, get_viewport().get_visible_rect().size.y - 190.0)
			l.custom_minimum_size = hu
			_col.add_child(l)
			GwArte.ajusta(l, 31, 19, hu)
			_col = VBoxContainer.new()
			_col.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
			_col.offset_left = 900
			_col.offset_right = 1240
			_col.offset_bottom = -64
			_col.grow_vertical = Control.GROW_DIRECTION_BEGIN
			_col.custom_minimum_size = Vector2(340, 0)
			_col.add_theme_constant_override("separation", 5)
			menu.add_child(_col)
			la.anchor_right = 1.75
		elif txt != "":
			_texto_menu(txt, 28, Color(0.84, 0.80, 0.71))
	if pie != "":
		_texto_menu(pie, 26, GwArte.APAGADO, true)
	var sep := Control.new()
	sep.custom_minimum_size = Vector2(0, 8)
	_col.add_child(sep)
	if _tw_renglon:
		_tw_renglon.kill()
	_lbl_guardado.modulate.a = 0.0
	juego.touch.visible = false
	juego.ui.visible = false
	_btn_pausa.visible = false
	diario.boton(false)
	bloqueos.dejar_de_mirar()
	if not _sin_entrada:
		_entra_menu.call_deferred(menu, titulo == "GREYWOOD")

## Lo escrito entra renglón a renglón. La primera vez, después del título.
var _titulo_visto := false
var tiempo_menu := 0.0
var _mat_titulo: ShaderMaterial
var _sin_entrada := false
func _entra_menu(de: Control, portada_ := false) -> void:
	if de != menu or not is_instance_valid(_col) or prueba and not viva_en_prueba:
		return
	var l: Array = _col.get_children().filter(func(c): return c is Control and (c is Button or c is Label or c is TextureRect))
	if portada_:
		l = l.slice(1)
		GwArte.entra(l, 0.09, 0.05 if _titulo_visto else 2.7)
		_titulo_visto = true
	else:
		GwArte.entra(l, 0.045)
	if not DisplayServer.is_touchscreen_available():      # con teclado o mando, el primero ya está elegido
		for c in l:
			if c is Button and not c.disabled:
				c.grab_focus()
				break

func _texto_menu(txt: String, tam: int, col: Color, a_mano := false) -> void:
	var l := _etiqueta(tam, col)
	if a_mano:
		l.add_theme_font_override("font", GwArte.mano())
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(_col.custom_minimum_size.x, 0)
	_col.add_child(l)

func _boton(txt: String, fn: Callable, sub := "") -> Button:
	var b := Button.new()
	b.text = txt.substr(0, 1) + txt.substr(1).to_lower() if ":" not in txt else txt.substr(0, 1) + txt.get_slice(":", 0).substr(1).to_lower() + ":  " + txt.substr(txt.find(":") + 1).strip_edges().to_lower()
	b.custom_minimum_size = Vector2(minf(430.0, _col.custom_minimum_size.x), 54 if sub == "" else 76)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	GwArte.boton(b, sub, 38 if ":" not in txt else 30)
	b.pressed.connect(func():
		# el mismo toque no puede pulsar el botón que aparece debajo en el menú siguiente
		if Time.get_ticks_msec() - _t_toque < 220:
			return
		_t_toque = Time.get_ticks_msec()
		ZarekSonido.en(juego, "interruptor", juego.player.camera.global_position, -14.0, 4.0, 0.8)
		fn.call())
	_col.add_child(b)
	return b

func _cerrar_menu() -> void:
	if menu:
		menu.queue_free()
		menu = null
	juego.touch.visible = true
	juego.ui.visible = true
	_btn_pausa.visible = not prueba

## El menú de entrada, con la casa detrás.
## La primera vez, antes de nada: qué clase de juego es y cómo jugarlo a gusto.
func _aviso_primero() -> bool:
	if prueba or bool(Aether.save.get_value("gw_aviso", false)) or OS.get_environment("GW_FOTOS") != "":
		return false
	_menu_nuevo("ANTES DE EMPEZAR", "GREYWOOD es un juego de terror para adultos. Hay sangre, cadáveres, canibalismo, persecuciones y sustos. También hay luces que parpadean y destellos: en AJUSTES se pueden suavizar.\n\nSe juega mejor a oscuras y con auriculares. Guarda solo.", "", 0.86)
	_boton("ENTENDIDO", func(): Aether.save.set_value("gw_aviso", true); portada())
	_boton("AJUSTES", func(): ajustes.abrir(func(): _cerrar_menu(); portada()))
	return true

## Si suena el teléfono o se cambia de aplicación, el juego se para solo.
func _notification(q: int) -> void:
	if q in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT] and is_inside_tree() and OS.has_feature("mobile"):
		pausa()
	elif q == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		if diario and diario.abierto:
			diario.cerrar()
		elif menu == null:
			pausa()

func portada() -> void:
	jugando = false
	juego.player.frozen = true
	juego.flash.visible = false
	var ac: ZarekActualiza = ZarekActualiza.empieza(get_tree()) if not prueba else null
	if viva == null and (not prueba or viva_en_prueba):
		viva = GwPortada.new()
		viva.name = "Portada"
		juego.add_child(viva)
		viva.construir(juego, self)
		_negro.color.a = 1.0
		_titulo_visto = false
		return              # lo escrito llega cuando la vela de la carga ya se ha apagado (GwPortada._monta)
	if juego.evan and juego.evan.mano:
		juego.evan.mano.raiz.visible = false
	var hay := not (Aether.save.get_value(CLAVE, {}) as Dictionary).is_empty()
	var v := finales_vistos().size()
	if _aviso_primero():
		return
	_menu_nuevo("GREYWOOD", "LA CENA", "" if v == 0 else ("Finales encontrados: %d de %d" % [v, FINALES.size()]), 0.16)
	if hay:
		var s: Dictionary = Aether.save.get_value(CLAVE, {})
		var don: String = GwRelato.donde((s.get("relato", {}) as Dictionary).get("fase", 1))
		_boton("CONTINUAR", _continuar, "%s · %s" % [don, String(DIF[int(s.get("dif", 1))]["n"]).capitalize()])
	_boton("NUEVA PARTIDA", _elegir_dif)
	_boton("EXPLORAR LA CASA", _explorar, "Sin enemigos y con todo abierto")
	_boton("AJUSTES", func(): ajustes.abrir(portada))
	_boton("SALIR", func(): get_tree().quit() if OS.has_feature("greywood") else _al_titulo())
	var me := _etiqueta(14, Color(0.56, 0.54, 0.49))      # lo que se midió en la carga: una captura de la portada dice qué da este teléfono
	me.add_theme_font_override("font", GwArte.numeros())
	me.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	me.offset_left = -1300
	me.offset_right = -24
	me.offset_top = -120
	me.offset_bottom = -46
	me.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	me.grow_vertical = Control.GROW_DIRECTION_BEGIN
	me.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	me.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	me.text = "\n".join([GwMarcha.texto(), GwMedida.texto()].filter(func(x: String): return x != ""))      # y, encima, cómo ha ido la última partida
	menu.add_child(me)
	if ac:
		# la actualización se baja mientras juegas: aquí se ve cuánto lleva
		var l := _etiqueta(20, Color(0.62, 0.6, 0.54))
		l.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		l.offset_top = -40
		l.offset_bottom = -12
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.text = ac.texto
		var inf = JSON.parse_string(FileAccess.get_file_as_string(ZarekActualiza.INFO)) if FileAccess.file_exists(ZarekActualiza.INFO) else null
		var nv := _etiqueta(24, Color(0.86, 0.8, 0.68))      # para saber de un vistazo cuál está puesta
		nv.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		nv.offset_left = -420
		nv.offset_right = -24
		nv.offset_top = -48
		nv.offset_bottom = -14
		nv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		nv.text = "Actualización %d" % int(Engine.get_meta("gw_contenido", (inf if inf is Dictionary else {}).get("version", 0)))
		menu.add_child(nv)
		menu.add_child(l)
		var w: WeakRef = weakref(l)
		ac.cambia.connect(func(t: String):
			if w.get_ref():
				w.get_ref().text = t)

func _elegir_dif() -> void:
	_menu_nuevo("DIFICULTAD", "Tu hermana y tú habéis heredado una casa en el bosque. Habéis venido a verla con tres amigos. Anoche cenasteis aquí.", "", 0.72)
	for i in DIF.size():
		_boton(String(DIF[i]["n"]), func(): dif = i; _empezar("relato"), String(DIF[i]["txt"]))
	_boton("ATRÁS", portada)

func _arrancar() -> void:
	_cerrar_menu()
	var pl: AetherPlayerFP = juego.player
	pl.frozen = false
	juego.flash.visible = true
	if viva:
		viva.deja()
		viva = null
	jugando = true
	create_tween().tween_property(_negro, "color:a", 0.0, 1.6)

## De la mesa a la partida: lo escrito se va y las velas se apagan de un soplo. En las pruebas, sin esperar.
func _se_apaga() -> void:
	if menu:
		menu.mouse_filter = Control.MOUSE_FILTER_STOP
		for b in menu.find_children("*", "Button", true, false):
			(b as Button).disabled = true
		create_tween().tween_property(menu, "modulate:a", 0.0, 0.5)
	await viva.sale(_negro)

func _empezar(_cual := "relato") -> void:
	if viva and not prueba:
		await _se_apaga()
	_negro.color.a = 1.0
	_punto = {}
	Aether.save.set_value(CLAVE, {})
	relato.montar()
	await _prepara_casa()
	_arrancar()
	relato.empezar()
	if not bool(Aether.save.get_value("gw_guia", false)):
		_guia = 0
		_gv = {}

## Sobre el negro, antes de empezar: dónde va cada cosa y las piezas, ya leídas. Hecho durante la partida eran tirones de los que se notan.
func _prepara_casa() -> void:
	if relato.mis == null or not relato.mis._previos.is_empty():
		return
	_cerrar_menu()
	var l := _etiqueta(24, Color(0.62, 0.57, 0.48))
	l.add_theme_font_override("font", GwArte.letra())
	l.set_anchors_preset(Control.PRESET_CENTER)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.text = "La casa se prepara…"
	capa.add_child(l)
	var t0 := Time.get_ticks_msec()
	await relato.mis.adelanta(func(_k: float): await get_tree().process_frame)
	await GwCalienta.mas(juego, l)
	print("GREYWOOD la casa se prepara: %d sitios en %d ms" % [relato.mis._previos.size(), Time.get_ticks_msec() - t0])
	l.queue_free()

func _continuar() -> void:
	if viva and not prueba:
		await _se_apaga()
	var s: Dictionary = Aether.save.get_value(CLAVE, {})
	dif = int(s.get("dif", 1))
	_negro.color.a = 1.0
	if not prueba:
		await _hasta_ahora(s)
	aplicar(s)
	await _prepara_casa()
	_arrancar()
	_t_obj = 10.0

## Al volver a jugar: tres renglones sobre el negro. Qué había pasado, y la pregunta con la que lo dejaste. Se pasa tocando.
func _hasta_ahora(s: Dictionary) -> void:
	var l := GwRelato.hasta_ahora(s.get("relato", {}))
	if l.is_empty():
		return
	_cerrar_menu()
	var c := VBoxContainer.new()
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.offset_left = -330
	c.offset_right = 330
	c.grow_vertical = Control.GROW_DIRECTION_BOTH
	c.add_theme_constant_override("separation", 14)
	capa.add_child(c)
	for i in l.size():
		var e := _etiqueta(27 if i < l.size() - 1 else 30, Color(0.86, 0.80, 0.68) if i < l.size() - 1 else Color(0.78, 0.2, 0.14))
		e.add_theme_font_override("font", GwArte.mano())
		e.text = l[i]
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		e.modulate.a = 0.0
		c.add_child(e)
		create_tween().tween_property(e, "modulate:a", 1.0, 0.7).set_delay(0.25 + 0.9 * i)
	var t := 0.0
	var suelta := false
	while t < 4.2 + 1.6 * l.size() and is_inside_tree():
		await get_tree().process_frame
		t += get_process_delta_time()
		var pulsa := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_action_pressed("ui_accept")
		suelta = suelta or not pulsa
		if t > 0.7 and suelta and pulsa:
			break
	var w := create_tween()
	w.tween_property(c, "modulate:a", 0.0, 0.35)
	await w.finished
	c.queue_free()

func _explorar() -> void:
	if viva and not prueba:
		await _se_apaga()
	explorar = true
	for p in juego.puertas.puertas:
		p["libre"] = true
		if p.has("candado_n"):
			juego.puertas._quitar_candado(p)
	_negro.color.a = 1.0
	_colocar({})
	_arrancar()
	juego.aviso("La casa entera abierta y nadie dentro. En la pausa puedes volver al menú.")

func pausa() -> void:
	if not jugando or menu != null or foto.escena or diario.abierto:
		return
	get_tree().paused = true
	var h: GwHistoria = juego.historia
	var lleva := "Llevas: " + ", ".join(PackedStringArray(h.llevo.map(func(x): return String(x)))) if not h.llevo.is_empty() else ""
	if vendas > 0:
		lleva += ("\n" if lleva != "" else "") + "Vendas: %d" % vendas
	_menu_nuevo("PAUSA", "", "", 0.62)
	_hoja_pausa(lleva)
	_boton("SEGUIR", _seguir)
	if not explorar:
		_boton("DIARIO", func(): _seguir(); diario.abrir())
	_boton("AJUSTES", func(): ajustes.abrir(_repausa))
	_boton("SALIR AL MENÚ", func(): get_tree().paused = false; get_tree().reload_current_scene(), "" if explorar else "Se vuelve al último «Guardado»")

## La hoja de la pausa: por dónde vas, qué toca y qué llevas encima.
func _hoja_pausa(lleva: String) -> void:
	var vp := get_viewport().get_visible_rect().size
	var h := GwArte.pinta("hoja", Color(0.84, 0.82, 0.78), menu)
	h.size = Vector2(minf(700.0, vp.x * 0.52), 440)
	h.pivot_offset = h.size * 0.5
	h.position = Vector2(vp.x - h.size.x - 70.0, (vp.y - h.size.y) * 0.5 + 6.0)
	h.rotation = 0.022
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 62
	v.offset_right = -54
	v.offset_top = 44
	v.offset_bottom = -34
	v.add_theme_constant_override("separation", 7)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var sitio: String = juego.lbl_sala.text.get_slice(" · ", 0)
	var r: Array = []
	if explorar:
		r = [["Explorando la casa", 38, GwArte.TINTA], [sitio, 28, GwArte.TINTA_ROJA]]
	else:
		var q: Array = relato.info() if relato and relato.activa else []
		r = [["%s  ·  %s" % [GwRelato.donde(relato.fase), sitio], 27, GwArte.TINTA_ROJA], [objetivo(), 39, GwArte.TINTA]]
		if q.size() > 1 and String(q[1]) != "":
			r.append([String(q[1]), 27, Color(0.25, 0.18, 0.13)])
	if lleva != "":
		r.append(["", 8, GwArte.TINTA])
		r.append([lleva, 27, GwArte.TINTA])
	for x in r:
		var l := _etiqueta(int(x[1]), x[2])
		l.add_theme_constant_override("outline_size", 0)
		l.add_theme_font_override("font", GwArte.mano())
		l.text = String(x[0])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
	if prueba and not viva_en_prueba:
		return
	var p := h.position
	h.position = p + Vector2(130, 40)
	h.rotation = 0.10
	h.modulate.a = 0.0
	var w := GwArte._tw(h).set_parallel()
	w.tween_property(h, "position", p, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	w.tween_property(h, "rotation", 0.022, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	w.tween_property(h, "modulate:a", 1.0, 0.25)

func _repausa() -> void:
	_cerrar_menu()
	pausa()

func _seguir() -> void:
	get_tree().paused = false
	_cerrar_menu()
