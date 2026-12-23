extends Node
class_name GwPartida
## Lo que convierte la casa en un juego: el menú (continuar, nueva partida, dificultad, explorar), los capítulos y el
## objetivo de cada momento, la salud, la sangre que Damian sigue, las vendas, la respiración en los escondites, la
## captura (despiertas atado en el taller), la derrota, el guardado solo, la cámara de Abel, la pausa y los finales.
## La historia va por noches: la primera es la de Tomás (noche.gd); la cuarta, la de Evan, es todo lo demás. El hambre
## (hambre.gd), la campanilla (campanilla.gd), las fotos (foto.gd), la silla vacía (silla.gd), las ataduras (rito.gd,
## poseido.gd), el recuerdo de Inés (memoria.gd), el sello (ritual.gd) y los finales (climax.gd) cuelgan de aquí.

signal cambio_capitulo(n: int)

const CLAVE := "gw_partida"
const CLAVE_FINALES := "gw_finales"
const CLAVE_CONSEJOS := "gw_consejos"
const INICIO := Vector3(2.0, 0.1, 49.0)

const DIF := [
	{"n": "FÁCIL", "txt": "Más vendas, golpes más flojos y Damian te olvida antes.", "dano": 0.6, "capturas": 3, "ve": 0.8, "olvida": 2.6, "vendas": 0.42, "aire": 13.0, "revisa": 0.55, "madre": 0.8},
	{"n": "NORMAL", "txt": "Como está pensado.", "dano": 1.0, "capturas": 2, "ve": 1.0, "olvida": 3.8, "vendas": 0.28, "aire": 10.0, "revisa": 1.0, "madre": 1.0},
	{"n": "DIFÍCIL", "txt": "Pocas vendas. Damian insiste y solo te perdona una vez.", "dano": 1.3, "capturas": 1, "ve": 1.15, "olvida": 5.0, "vendas": 0.16, "aire": 8.0, "revisa": 1.35, "madre": 1.15},
	{"n": "PESADILLA", "txt": "Casi sin vendas. Si caes, no hay segunda oportunidad.", "dano": 1.6, "capturas": 0, "ve": 1.3, "olvida": 6.5, "vendas": 0.08, "aire": 6.5, "revisa": 1.7, "madre": 1.3},
]

const CAPITULOS := ["", "LA CUARTA NOCHE", "LA CASA", "EL HIJO", "LA FAMILIA", "EL CUARTO DE LA VELA", "INÉS", "BAJO LA CASA", "AZMORETH", "LAS CUATRO"]

const FINALES := {
	"descanso": ["EL DESCANSO", "Fuera era de día. Un día cualquiera, con pájaros.\n\nEvan se sentó en los escalones del porche y se ató los zapatos despacio, como le había enseñado ella: una vuelta, otra vuelta, y el lazo.\n\nEn su casa hay un cuarto. Ya sabe de quién es. No ha tocado nada.\n\nLa casa de los Greywood sigue en pie. La mesa sigue puesta. No se oye nada. A veces, si el viento viene del bosque, una campanilla. Una sola vez."],
	"cambio": ["EL CAMBIO", "Damian acudió enseguida, como siempre.\n\nEvan le sirvió. Le puso bien la servilleta. Le dijo que lo había hecho muy bien.\n\nAhora la luz de esa ventana se ve desde más lejos. La próxima vez que llueva, alguien la verá entre los árboles y dirá: mirad, hay una casa."],
	"tumba": ["LA TUMBA", "Damian leyó las dos fechas con el dedo, como leen los niños. Las volvió a leer. Luego se tumbó, se puso de lado y encogió las rodillas.\n\nEn la casa, una campanilla suena y suena, y no va nadie.\n\nElla tiene hambre, y no tiene manos. El sello no la deja salir. Pero en el pueblo dicen que por las noches, si pasas cerca, una mujer muy amable te pregunta desde la ventana si has cenado."],
	"cien": ["CIEN", "Arrancaste sin encender los faros. Llegaste a casa. Echaste la llave, y luego una silla contra la puerta.\n\nTe despiertas a las cuatro en punto, en tu cama, boca arriba.\n\nLa silla está en su sitio, arrimada a la mesa. Hay un plato servido.\n\nLa puerta de la calle está abierta. Cien. Ya puede salir."],
	"secreto": ["LA SEXTA SILLA", "En la foto de aquella noche no había nadie detrás de la cámara. Eso ya lo sabías.\n\nLa sostenías tú. Por eso no sales.\n\nLos has visto cenar. Los has visto volver, uno por uno, y has vuelto tú también, noche tras noche, a mirar. Ella nunca te ha perseguido. Te ha dejado la puerta abierta.\n\nTu plato está caliente. Siéntate."],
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
var recuerda := false         # Evan ya sabe quién es Inés
var fin := ""                # el final que se está viendo
var preso := false
var cuerda := 0.0
var t_vuelve := 0.0
var sin_linterna := false
var conteniendo := false
var aire := 1.0
var _ahogo := false
var vibracion := true
var rastro: Array = []       # gotas de sangre: {p, t, lv}
var memoria: GwMemoria
var ritual: GwRitual
var foto: GwFoto
var silla: GwSilla
var hambre: GwHambre
var campanilla: GwCampanilla
var poseido: GwPoseido
var noche: GwNoche
var relato: GwRelato       # la historia del juego (relato.gd)
var actor := "EVAN"
var herencia := {}           # lo que dejó la noche de Tomás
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
var _cerilla: Node3D
var _db := 0.0
var armas: GwArmas
var trampas: GwTrampas
var inventos: GwInventos
var lugares: GwLugares
var acecho: GwAcecho
var refugio: GwRefugio
var victimas: GwVictimas
var bombillas := 4            # las del flash de la cámara: se gastan
var _t_bombilla := 0.0
var bloqueos: GwBloqueos
var acertijos: GwAcertijos
var climax: GwClimax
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
var _luz_menu: SpotLight3D
var _rng := RandomNumberGenerator.new()

# interfaz
var capa: CanvasLayer
var menu: Control
var _lbl_obj: Label
var _lbl_cap: Label
var _lbl_cap2: Label
var _lbl_guardado: Label
var _barra: Control
var _velo: ColorRect
var _mat_velo: ShaderMaterial
var _negro: ColorRect
var _btn_pausa: Button

func construir(j: Node3D) -> void:
	juego = j
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	prueba = juego.autotest
	juego.player.sens_mult = float(Aether.save.get_value("zarek_sens", 1.0))
	vibracion = bool(Aether.save.get_value("gw_vibra", true))
	_consejos = Array(Aether.save.get_value(CLAVE_CONSEJOS, []))
	_botiquines_poner()
	_ui()
	memoria = GwMemoria.new()
	memoria.name = "Memoria"
	juego.add_child(memoria)
	memoria.construir(juego, self)
	herencia = GwNoche.herencia()
	ritual = GwRitual.new()
	ritual.name = "Ritual"
	juego.add_child(ritual)
	ritual.construir(juego, self)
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
	juego.bloqueos = bloqueos
	acertijos = GwAcertijos.new()
	add_child(acertijos)
	acertijos.construir(juego, self)
	climax = GwClimax.new()
	climax.name = "Climax"
	juego.add_child(climax)
	climax.construir(juego, self)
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
	campanilla = GwCampanilla.new()
	campanilla.name = "Campanilla"
	juego.add_child(campanilla)
	campanilla.construir(juego, self)
	hambre = GwHambre.new()
	hambre.name = "Hambre"
	juego.add_child(hambre)
	hambre.construir(juego, self)
	silla = GwSilla.new()
	silla.name = "Silla"
	juego.add_child(silla)
	silla.construir(juego, self)
	foto = GwFoto.new()
	foto.name = "Foto"
	juego.add_child(foto)
	foto.construir(juego, self)
	poseido = GwPoseido.new()
	poseido.name = "Poseido"
	juego.add_child(poseido)
	poseido.construir(juego, self)
	noche = GwNoche.new()
	noche.name = "Noche"
	juego.add_child(noche)
	noche.construir(juego, self)
	relato = GwRelato.new()
	relato.name = "Relato"
	juego.add_child(relato)
	relato.construir(juego, self)
	victimas = GwVictimas.new()
	victimas.name = "Victimas"
	juego.add_child(victimas)
	victimas.construir(juego, self)
	diario = GwDiario.new()
	diario.name = "Diario"
	add_child(diario)
	diario.construir(juego, self)
	if prueba:
		jugando = true

func d() -> Dictionary:
	return DIF[dif]

## ¿Se mueve el mundo? (Damian, la madre y los sustos no andan con un menú abierto)
## Con la primera noche o con la historia nueva, lo de antes no existe.
func aparte() -> bool:
	return noche != null and noche.activa or relato != null and relato.activa

func activa() -> bool:
	return jugando and fin == "" and not foto.escena and not matando

# ================================================================================================== capítulos
func capitulo(n: int) -> void:
	if n <= cap or explorar or aparte():
		return
	cap = n
	titulo("CAPÍTULO %d" % n, CAPITULOS[n])
	if not prueba:
		ZarekSonido.en(juego, "gw_tension", juego.player.camera.global_position, -8.0, 30.0, 0.8)
	cambio_capitulo.emit(n)
	guardar()

func titulo(arriba: String, abajo: String) -> void:
	_lbl_cap.text = arriba
	_lbl_cap2.text = abajo
	var tw := create_tween()
	tw.tween_property(_lbl_cap.get_parent(), "modulate:a", 1.0, 0.8)
	tw.tween_interval(2.8)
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
	if noche.activa:
		return "n0%d" % noche.fase
	if climax.paso() != "":
		return climax.paso()
	if not _entro:
		return "entrar" if h.tiene("cámara de Abel") else "coche"
	if not recuerda:
		if h.tiene("llave del cuarto"):
			return "cuarto"
		if h.tiene("llave de la torre"):
			if h.marcas.get("revelado", false):
				return "reloj_foto"
			if h.marcas.get("fusibles", false):
				return "revelar"
			if h.marcas.get("torre_vista", false):
				return "fusibles"
			return "torre"
		if h.tiene("llave del padre"):
			return "caja" if "documentos del padre" in h.leidas else "despacho"
		if "retrato" in h.leidas:
			return "reloj"
		return "retrato" if h.marcas.get("puerta_vista", false) else "buscar"
	if ritual.estado >= 1:
		return "fuego" if ritual.estado == 5 else "sello"
	if poseido.activo and (not h.marcado("elemento1") or not h.marcado("elemento2")):
		return "poseido"
	if not h.marcado("elemento1") and not h.tiene("colgante de la madre"):
		if h.tiene("llave de la contención"):
			return "contencion"
		if h.tiene("llave oxidada"):
			return "cerrada"
		return "cuarto_damian" if h.tiene("llave del candado") else ("mascaras" if h.marcas.get("mascaras_vistas", false) else "taller")
	if not h.marcado("registros"):
		if h.tiene("llave del archivo"):
			return "cajon"
		return "nana" if h.marcas.get("archivo_visto", false) else "registros"
	if not h.tiene("cámara de Abel"):
		return "camara"
	if juego.player.global_position.y > -5.0:
		return "bajar"
	if not poseido.rito.roto and not h.marcado("elemento1"):
		return "cuerpo"
	if not h.marcado("elemento1"):
		return "ofrenda"
	return "sello" if h.marcado("elemento2") else "nombre"

func objetivo() -> String:
	if sin_nombres:
		return ""
	return ritual.objetivo() if ritual.estado >= 1 and ritual.estado < 10 else diario.frase(paso())

func _revisar() -> void:
	var h: GwHistoria = juego.historia
	if h == null or explorar:
		return
	if aparte():
		diario.revisar(paso(), 0.3)
		var o2 := objetivo()
		if o2 != _obj:
			_obj = o2
			_lbl_obj.text = o2
			_t_obj = 11.0
		return
	var dentro: bool = juego._dentro and not juego.lbl_sala.text.begins_with("Porche") and not GwLugares.es(juego.lbl_sala.text)
	if cap == 0:
		capitulo(1)
	if dentro and not _entro:
		_entro = true
		capitulo(2)
	if cap < 3 and _entro and (h.tiene("llave del padre") or (juego.damian and juego.damian.estado == GwDamian.S.PERSIGUE)):
		capitulo(3)
	if cap < 4 and cap >= 2 and ("documentos del padre" in h.leidas or "bocetos" in h.leidas or "diario de la madre" in h.leidas):
		capitulo(4)
	if cap < 5 and cap >= 2 and h.tiene("llave del cuarto"):
		capitulo(5)
	if cap < 7 and recuerda and juego.player.global_position.y < -6.0:
		capitulo(7)
	diario.revisar(paso(), 0.3)
	var o := objetivo()
	if o != _obj:
		_obj = o
		_lbl_obj.text = o
		_t_obj = 11.0

# ================================================================================================== golpes y salud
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
	if k >= 15.0 and not sangrando:
		sangrando = true
		consejo("sangre", "Estás sangrando: cojeas y él puede seguir las gotas. Véndate en cuanto puedas (las vendas están en los botiquines de los baños y en los cajones).")
	if salud > 0.0:
		return
	salud = 0.0
	if causa == "damian" and not preso and climax.fase == GwClimax.F.NADA and capturas < int(d()["capturas"]) + (1 if aparte() else 0):
		capturar()
	else:
		derrota(causa)

func curar() -> void:
	if vendas <= 0 or _curando >= 0.0 or preso or (salud > 92.0 and not sangrando):
		return
	_curando = 0.0
	ZarekSonido.en(juego, "impacto_tela", juego.player.camera.global_position, -8.0, 5.0, 1.3)

func _curar_tick(delta: float) -> void:
	if _curando < 0.0:
		return
	_curando += delta
	if _curando >= 2.4:
		_curando = -1.0
		vendas -= 1
		sangrando = false
		salud = minf(100.0, salud + 45.0 * (1.4 if victimas.hecho("ines") else 1.0))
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
	if q < (0.12 if dif < 2 else 0.07) and juego.historia.tiene("cámara de Abel") and bombillas < 8:
		bombillas += 1
		ZarekSonido.en(juego, "tintineo", juego.player.camera.global_position, -8.0, 5.0)
		juego.aviso("Una bombilla de flash, envuelta en papel de seda.")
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
func olfatear(p: Vector3) -> Vector3:
	for i in range(rastro.size() - 1, -1, -1):
		var g: Dictionary = rastro[i]
		if tiempo - float(g["t"]) > 80.0:
			break
		if (g["p"] as Vector3).distance_to(p) < 4.5:
			if i == rastro.size() - 1:
				return Vector3.INF if (g["p"] as Vector3).distance_to(p) < 1.0 else g["p"]
			return rastro[mini(i + 4, rastro.size() - 1)]["p"]
	return Vector3.INF

# ================================================================================================== captura
## Damian se lo lleva al taller y lo ata. Cada vez vuelve antes y le deja peor; la segunda le quita la linterna.
const TALLER := Vector3(9.916, -2.6, -1.315)     # en el sitio de antes hay una bolsa
func capturar() -> void:
	acertijos.cerrar()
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
	salud = [58.0, 46.0, 38.0][mini(capturas - 1, 2)]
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
	if capturas >= 2:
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
	cuerda += (0.075 if capturas < 2 else 0.062) * (2.0 if acecho.clavo else 1.0)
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

func _preso_tick(delta: float) -> void:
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
func la_toca() -> void:
	if fin != "" or preso or explorar or not jugando:
		return
	muertes_ella += 1
	if prueba:
		print("GW la toca (%d) en %s" % [muertes_ella, juego.player.global_position.snapped(Vector3.ONE * 0.1)])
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
		await md.mata.hacer(md, pl)
		if not is_inside_tree():
			return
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
	var en_sello := ritual.estado >= 1 and ritual.estado < 9
	await get_tree().create_timer(0.05 if prueba else 1.8).timeout
	if en_sello:
		_colocar({"p": [-0.5, -7.95, -27.6], "yaw": 0.0})
		ritual.reiniciar()
	else:
		_colocar(_seguro if not _seguro.is_empty() else _punto)
	hambre.h = minf(100.0, hambre.h + 12.0)
	_casa_cambia()
	oye = 1.0
	pl.frozen = false
	create_tween().tween_property(_negro, "color:a", 0.0, 2.2)

## Lo que encuentras distinto después de que te haya tocado.
func _casa_cambia() -> void:
	var pl: AetherPlayerFP = juego.player
	var p := pl.global_position
	var n := muertes_ella - 1
	var q := silla.hueco(1.8, 4.0)
	if q == Vector3.INF:
		q = p - pl.global_transform.basis.z * 2.2
	silla.poner(q, p)
	var txt := "Estás de pie en un sitio con luz. Te duele el pecho. La silla no estaba ahí."
	match n % 4:
		1:
			# todas las puertas de esta planta, abiertas
			for x in juego.puertas.puertas:
				if absf(juego.puertas.centro(x).y - p.y - 1.1) < 1.0 and not x["abierta"] and ((x["cerrojo"] as Dictionary).is_empty() or bool(x.get("libre", false))) and not x.has("bloqueo") and not x.get("atrancada", false) and String(x["k"]) != "secreta":
					juego.puertas.abrir(x, true)
			txt = "Otra vez de pie. Todas las puertas de la planta están abiertas. Tú las cerraste."
		2:
			if juego.elec.corriente:
				juego.elec.pulsar_general()
			txt = "Otra vez. No hay luz en toda la casa. En el espejo de la oscuridad alguien respira a la vez que tú."
		3:
			if bombillas > 1:
				bombillas -= 1
			txt = "Otra vez. Te falta algo del bolsillo. Y tienes los zapatos bien atados, con un lazo que no es el tuyo."
	juego.aviso(txt)

func derrota(causa: String) -> void:
	if fin != "":
		return
	if noche.activa and noche.puede_seguir():
		noche.acabar("atrapado" if hambre.comido < 3 else "mesa")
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
		var t := "Damian no te ha perdonado esta vez." if causa == "damian" else ("Una mano fría en la nuca. Nada más." if causa == "madre" else "El fuego no distingue." if causa == "fuego" else "La casa se queda contigo.")
		_menu_nuevo("%s NO SALIÓ DE GREYWOOD" % actor, t)
		_boton("VOLVER AL ÚLTIMO PUNTO", _reintentar)
		_boton("SALIR AL TÍTULO", _al_titulo))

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
	ritual.reiniciar()
	climax.reiniciar()
	if noche.activa:
		noche.reintentar()
	if relato.activa:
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
	if not prueba:
		Aether.save.set_value(CLAVE, {})     # partida terminada
	var tw := create_tween()
	tw.tween_property(_negro, "color:a", 1.0, 1.8)
	tw.tween_interval(0.6)
	tw.tween_callback(func():
		var f: Array = FINALES[id]
		var m := int(tiempo / 60.0)
		_menu_nuevo(String(f[0]), String(f[1]) + _coda(id), "Tiempo %d:%02d · te capturó %d %s · recuerdos %d de %d · finales %d de %d" % [m, int(tiempo) % 60, capturas,
			"vez" if capturas == 1 else "veces", juego.registro.encontrados.size() if juego.registro else 0, GwRegistro.RECUERDOS.size(), vistos.size(), FINALES.size()])
		_boton("JUGAR OTRA VEZ", func(): get_tree().paused = false; get_tree().reload_current_scene())
		_boton("SALIR AL TÍTULO", _al_titulo))

## Qué ha pesado en este final: que se entienda por qué ha salido.
func _coda(id: String) -> String:
	if id in ["secreto"]:
		return ""
	var t := "\n\nAlmas: %d de cien. Ataduras rotas: %d de cinco." % [almas() if id != "cien" else 100, ataduras()]
	if id == "cambio":
		var por := []
		if ataduras() < 5:
			por.append("quedaba algo atado a ella")
		if not hambre.perdonado():
			por.append("cenaste con ellos")
		t += " El fuego no bastó: " + " y ".join(PackedStringArray(por)) + "."
	return t

## Las cinco ataduras: el oído (Tomás), la vista (Nora) y la memoria (Abel) las rompieron ellos si se les encuentra y
## descansan; la voluntad, Inés; el cuerpo, Evan.
func lista_ataduras() -> Array:
	return [["El oído", "Tomás", bool(herencia.get("oido", false))], ["La vista", "Nora", victimas.hecho("nora")], ["La memoria", "Abel", victimas.hecho("abel")],
		["La voluntad", "Inés", victimas.hecho("ines")], ["El cuerpo", "Evan", poseido.rito.roto]]

func ataduras() -> int:
	return lista_ataduras().filter(func(x): return x[2]).size()

## Las que tiene: la 96 es Inés. Cada amigo que no descansa es una más.
func cuenta_almas() -> String:
	var l := ["96, sin nombre." if not recuerda else "96: Inés."]
	if String(herencia.get("fin", "libre")) != "libre":
		l.append("97: Tomás.")
	for x in [["nora", "Nora"], ["abel", "Abel"]]:
		l.append(("El de %s está tachado." % x[1]) if victimas.hecho(x[0]) else "%s." % x[1])
	return " ".join(PackedStringArray(l))

func almas() -> int:
	var n := 96
	if String(herencia.get("fin", "libre")) != "libre":
		n += 1
	for id in ["nora", "abel"]:
		if not victimas.hecho(id):
			n += 1
	return n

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
	return juego.interior != null and juego.interior.llama_en(p, r)

func a_salvo_de_ella() -> bool:
	var sala: String = juego.lbl_sala.text.get_slice(" · ", 0)
	if juego.interior and juego.interior.sala_con_luz(sala):
		return true
	return llama_cerca(juego.player.global_position, 2.6) or refugio.dentro() and refugio.hecho.get("luz", false)

func _ella_tick(delta: float) -> void:
	var obj := ella_cerca
	if juego.madre and not noche.activa:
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
	if _t_cerilla > 0.0:
		_t_cerilla -= delta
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

func encender_cerilla() -> void:
	inventos.llevo["cerillas"] = int(inventos.llevo["cerillas"]) - 1
	_t_cerilla = 9.0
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
func pulso(de: Vector3, k: float) -> void:
	var cam: Camera3D = juego.player.camera
	var v := cam.global_transform.basis.inverse() * (de - cam.global_position)
	_pulso_d = Vector2(v.x, v.z).normalized()
	_pulso = maxf(_pulso, k)

func _exit_tree() -> void:
	var m := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(m, false)
	AudioServer.set_bus_volume_db(m, 0.0)

func _al_titulo() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://zarek/zarek.tscn")

# ================================================================================================== guardado
func guardar() -> void:
	if prueba or explorar or not jugando:
		return
	var dm = juego.damian
	if noche.activa and noche.fase in [GwNoche.F.ELLA, GwNoche.F.FIN]:
		return
	if preso or poseido.activo or noche.rito.activo or poseido.rito.activo or foto.escena or (ritual.estado >= 1 and ritual.estado != 10) or climax.encierro or climax.fase != GwClimax.F.NADA or not juego.historia.escondido.is_empty() or not juego.player.is_on_floor() or (dm and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]):
		_guardar_pend = true
		return
	_guardar_pend = false
	Aether.save.set_value(CLAVE, estado_partida())
	var tw := create_tween()
	tw.tween_property(_lbl_guardado, "modulate:a", 0.8, 0.4)
	tw.tween_interval(1.4)
	tw.tween_property(_lbl_guardado, "modulate:a", 0.0, 0.8)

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
	return {"v": 2, "relato": relato.estado() if relato.activa else {}, "noche": "relato" if relato.activa else ("tomas" if noche.activa else "evan"), "n": noche.estado(), "hambre": hambre.estado(), "campanilla": campanilla.estado(), "muertes": muertes_ella, "cuerpo": poseido.rito.roto, "arcon": bool(herencia.get("abierto", false)), "dif": dif, "cap": cap, "salud": salud, "vendas": vendas, "sangrando": sangrando, "capturas": capturas, "tiempo": tiempo,
		"usos": usos, "recuerda": recuerda, "sin_linterna": sin_linterna, "punto": _punto, "entro": _entro,
		"cogidos": GwHistoria.OBJETOS.keys().filter(func(k): return not k in quedan), "llevo": h.llevo.duplicate(), "marcas": h.marcas.duplicate(),
		"leidas": h.leidas.duplicate(), "extra": h.extra_notas.duplicate(true), "libres": libres, "abiertas": abiertas, "reg": reg,
		"recuerdos": juego.registro.encontrados.duplicate() if juego.registro else [], "botiquines": _botiquines.map(func(b): return b["hecho"]),
		"corriente": juego.elec.corriente if juego.elec else true,
		"inventos": inventos.estado(), "lugares": lugares.estado(), "acecho": acecho.estado(), "refugio": refugio.estado(), "victimas": victimas.estado(), "bombillas": bombillas, "trampas": trampas.estado(), "acertijos": acertijos.estado(), "diario": diario.estado(), "ella": juego.madre.estado() if juego.madre else {}}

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
	lugares.aplicar(s.get("lugares", {}))
	acecho.aplicar(s.get("acecho", {}))
	refugio.aplicar(s.get("refugio", {}))
	victimas.aplicar(s.get("victimas", {}))
	acertijos.aplicar(s.get("acertijos", {}))
	diario.aplicar(s.get("diario", {}))
	if juego.madre:
		juego.madre.aplicar(s.get("ella", {}))
	juego.historia.ver_chistes(String(s.get("noche", "evan")) != "tomas")
	hambre.aplicar(s.get("hambre", {}))
	campanilla.aplicar(s.get("campanilla", {}))
	muertes_ella = int(s.get("muertes", 0))
	herencia["abierto"] = bool(s.get("arcon", false))
	poseido.rito.roto = bool(s.get("cuerpo", false))
	if String(s.get("noche", "evan")) == "tomas":
		noche.aplicar(s.get("n", {}))
		_punto = s.get("punto", {})
		_colocar(_punto)
		return
	if String(s.get("noche", "evan")) == "relato":
		_punto = s.get("punto", {})
		_colocar(_punto)
		relato.aplicar(s.get("relato", {}))
		return
	if recuerda:
		memoria.irse_ya()
		if juego.madre:
			juego.madre.soltar(60.0)
	_punto = s.get("punto", {})
	_colocar(_punto)
	if h.marcas.get("sellado", false):
		climax.empezar_final()
	if _entro:
		juego._t_bienvenida = 0.0

# ================================================================================================== respiración, flash
func _aliento_tick(delta: float) -> void:
	var esc: bool = not juego.historia.escondido.is_empty()
	juego.touch.set_visible_button("aliento", esc)
	var quiere := esc and Input.is_action_pressed("aliento")
	if _ahogo and not Input.is_action_pressed("aliento") and aire > 0.3:
		_ahogo = false
	conteniendo = quiere and not _ahogo
	if conteniendo:
		aire = maxf(0.0, aire - delta / (float(d()["aire"]) * victimas.aire()))
		if aire <= 0.0:
			_ahogo = true
			conteniendo = false
			vibrar(150, 0.7)
			ZarekSonido.en(juego, "aliento", juego.player.camera.global_position, 4.0, 14.0, 1.15)
			if juego.damian:
				juego.damian.oir_escondido()
	else:
		aire = minf(1.0, aire + delta / 5.0)

func flash() -> void:
	if _t_flash > 0.0 or not juego.historia.tiene("cámara de Abel") or preso:
		return
	if not _flash_gratis():
		if bombillas <= 0:
			return
		bombillas -= 1
		consejo("bombillas", "La cámara gasta una bombilla cada vez. Guárdalas para cuando no quede otra.")
	_t_flash = 5.0 if ritual.estado >= 1 else 9.0
	var tarda: float = juego.evan.mano.camara() if juego.evan else 0.0
	if tarda > 0.0:
		await get_tree().create_timer(tarda, false).timeout
		if preso or matando or fin != "":
			return
	juego.flash_camara()
	foto.instantanea()
	acude(juego.player.global_position)
	var cam: Camera3D = juego.player.camera
	ZarekSonido.en(juego, "camara", cam.global_position, -2.0, 14.0)
	vibrar(40, 0.4)
	var dm = juego.damian
	if dm and dm.visible and _delante(dm.global_position + Vector3(0, 1.6, 0), 8.5):
		dm.cegar(3.4)
	if juego.madre:
		if juego.madre.visible and _delante(juego.madre.global_position + Vector3(0, 1.4, 0), 9.0):
			juego.madre.fogonazo()
	ritual.fogonazo()
	# lo que solo se ve con el flash
	for pt in juego.historia.puntos:
		if String(pt["t"]) == "Símbolos ocultos" and (pt["pos"] as Vector3).distance_to(cam.global_position) < 5.0 and not juego.historia.marcas.get("simbolos", false):
			juego.historia._mirar("Símbolos ocultos", pt["pos"])
	if dm:
		dm.oir(cam.global_position, 5.0)

## Lo que la historia pide con el flash (los símbolos ocultos, el sello) nunca se queda sin bombilla.
func _flash_gratis() -> bool:
	return prueba or ritual.estado >= 1 or climax.fase != GwClimax.F.NADA or juego.player.global_position.y < -5.5

func _delante(p: Vector3, lejos: float) -> bool:
	var cam: Camera3D = juego.player.camera
	var v := p - cam.global_position
	if v.length() > lejos or (-cam.global_transform.basis.z).dot(v.normalized()) < 0.62:
		return false
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p, 1)
	return juego.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func vibrar(ms: int, amp: float) -> void:
	if vibracion and not prueba and jugando:
		Input.vibrate_handheld(ms, clampf(amp, 0.05, 1.0))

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
	if not lugares.cogido_pie.is_empty():
		return {"k": "abrir_cepo", "s": -1.0, "txt": "ABRIR EL CEPO"}
	var o := cam.global_position
	var f := -cam.global_transform.basis.z
	var mejor := {}
	var bs := 99.0
	if bloqueos.mirando:
		return {}
	var lista := memoria.puntos() + ritual.puntos() + climax.puntos()
	lista += acertijos.puntos()
	if not explorar:
		lista += armas.puntos() + trampas.puntos() + inventos.puntos() + acecho.puntos() + refugio.puntos() + victimas.puntos()
	if relato.activa:
		lista = relato.puntos() + armas.puntos() + trampas.puntos() + inventos.puntos() + acecho.puntos()
	elif noche.activa:
		# Tomás no sabe nada de lo demás: lo suyo, la mesa, el agua y la campanilla
		lista = noche.puntos()
		lista += hambre.puntos()
		if noche.fase >= GwNoche.F.ROBAR:
			lista += campanilla.puntos()
	else:
		lista += lugares.puntos()
		if not explorar:
			lista += hambre.puntos() + campanilla.puntos() + poseido.puntos() + _de_la_historia()
	if sin_linterna and _linterna_mesa:
		lista.append({"k": "linterna", "p": _linterna_mesa.global_position, "txt": "COGER LA LINTERNA", "r": 2.4})
	for b in _botiquines:
		if not b["hecho"] and not explorar:
			lista.append({"k": "botiquin", "p": b["p"], "b": b, "txt": "ABRIR EL BOTIQUÍN", "r": 1.9})
	if _entro and not explorar and not aparte() and juego.coches:
		lista.append({"k": "coche", "p": Vector3(4.7, 1.2, 51.0), "txt": "MARCHARSE", "r": 2.3})
	for pt in lista:
		var s: float = juego.historia._puntua(o, f, pt["p"], float(pt.get("r", 2.0)), 0.72)
		if s > 50.0:
			continue
		s *= float(pt.get("peso", 0.8))
		if s < bs:
			bs = s
			mejor = pt
			mejor["s"] = s
	return mejor

func texto(o: Dictionary) -> String:
	return "TIRAR DE LA CUERDA" if o.get("k", "") == "tirar" else String(o.get("txt", ""))

func usar(o: Dictionary) -> void:
	match String(o.get("k", "")):
		"tirar":
			tirar()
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
		"coche":
			_preguntar_marcha()
		"relato", "ojo":
			relato.usar(o)
		"foto_cena":
			memoria.usar(o)
		"rito":
			(o["rito"] as GwRito).empezar()
		"comer", "beber":
			hambre.usar(o)
		"campanilla":
			campanilla.coger()
		"ultima_campanilla":
			climax.ultima()
		"prender":
			ritual.prender()
		"tarjeta", "papel_ines", "foto_tomas", "tubo":
			noche.usar(o)
		"tumba_damian":
			_leer_tumba()
		"tierra":
			_echar_tierra()
		"sexta":
			_sentarse()
		"ritual":
			ritual.usar(o)
		"abrir_cepo":
			lugares.abrir_cepo()
		"lugar":
			lugares.usar(o)
		"robar", "sabotaje":
			acecho.usar(o)
		"refugio":
			refugio.usar(o)
		"victima":
			victimas.usar(o)
		"revolver":
			armas.mirar_revolver()
		"pieza", "dibujo", "escena", "recoger", "gas", "bolsillos":
			inventos.usar(o)
		"acertijo":
			acertijos.usar(o)
		"trampa_coger", "trampa_quitar", "lampara", "grifo", "cable", "radio":
			trampas.usar(o)

func _preguntar_marcha() -> void:
	get_tree().paused = true
	_menu_nuevo("¿Irte?", "El motor arrancaría. Podrías estar en casa antes de las cuatro." + ("\n\nInés se quedó para que pudieras hacer justo esto." if recuerda else "\n\nPero a las cuatro volverás a tener hambre."))
	_boton("ARRANCAR", func(): get_tree().paused = false; _cerrar_menu(); final("cien"))
	_boton("VOLVER A LA CASA", _seguir)

# ---- la tumba de Damian y la sexta silla
const TUMBA := Vector3(-52.6, 0.0, 12.4)
var _t_tumba := -1.0
func _de_la_historia() -> Array:
	var r := []
	if juego.player.global_position.distance_to(TUMBA) < 6.0:
		if _t_tumba >= 9.0:
			r.append({"k": "tierra", "p": TUMBA + Vector3(0, 0.3, 0.2), "r": 3.0, "peso": 0.3, "txt": "ECHAR LA TIERRA"})
		elif _t_tumba < 0.0:
			r.append({"k": "tumba_damian", "p": TUMBA + Vector3(0, 0.4, -0.5), "r": 2.4, "peso": 0.7, "txt": "LEER LA PIEDRA"})
	if sexta_silla():
		r.append({"k": "sexta", "p": Vector3(9.0, 1.45, 6.75), "r": 2.2, "peso": 0.5, "txt": "SENTARSE"})
	return r

func sexta_silla() -> bool:
	return not aparte() and not climax.encierro and FINALES.keys().all(func(k): return k == "secreto" or k in finales_vistos())

func _leer_tumba() -> void:
	juego.historia.marcas["tumba"] = true
	juego.historia.nota_extra("tumba", "Una tumba pequeña", "Es muy corta. De niño recién nacido.\n\nDAMIAN\n14 · 7 · 24\n14 · 7 · 24\n\nLas dos fechas son la misma.\n\nLa tierra está intacta: nunca llegaron a usarla. Él ronda a cincuenta pasos de aquí todas las noches y nunca ha pasado de los árboles. Nadie se lo ha enseñado.\n\nVendría si lo llamara su madre.")

## La campanilla, tocada junto a su tumba.
func acude_a_la_tumba() -> bool:
	if _t_tumba >= 0.0 or juego.player.global_position.distance_to(TUMBA) > 7.5 or not juego.historia.marcas.get("tumba", false):
		return false
	_t_tumba = 0.0
	var dm: GwDamian = juego.damian
	climax._pon_damian(TUMBA + Vector3(6.5, 0.02, -6.0), 0.0, "walk")
	if juego.madre:
		juego.madre.calmar(9999.0)
	if juego.ambiente:
		juego.ambiente.callar(30.0)
	return dm != null

func _tumba_tick(delta: float) -> void:
	if _t_tumba < 0.0:
		return
	var dm: GwDamian = juego.damian
	var antes := _t_tumba
	if _t_tumba < 1.0:
		if climax._anda(TUMBA + Vector3(0.0, 0.02, 1.35), 1.35, delta):
			_t_tumba = 1.0
			juego.aviso("Viene despacio, sin el hacha en alto. No te mira. Mira la piedra.")
		return
	_t_tumba += delta
	dm.rotation.y = lerp_angle(dm.rotation.y, 0.0, delta * 3.0)
	if antes < 4.5 and _t_tumba >= 4.5:
		ZarekSonido.en(juego, "damian_resp", dm.global_position + Vector3(0, 1.5, 0), 0.0, 20.0, 0.75)
		juego.aviso("Pone el dedo en la primera fecha. Luego en la segunda. Otra vez en la primera.")
	if antes < 8.0 and _t_tumba >= 8.0:
		create_tween().tween_property(dm, "global_position", TUMBA + Vector3(0, 0.06, 0.9), 1.4)
		dm._animar("acostarse")
		ZarekSonido.en(juego, "impacto_tela", dm.global_position, 0.0, 20.0, 0.6)
		juego.aviso("Se tumba. No cabe. Encoge las piernas y espera.")
	if _t_tumba > 11.0 and juego.player.global_position.distance_to(TUMBA) > 13.0:
		_t_tumba = -2.0
		final("tumba")

func _echar_tierra() -> void:
	_t_tumba = -2.0
	juego.player.pies_quietos = true
	for i in 4:
		get_tree().create_timer(i * 0.9, false).timeout.connect(func(): ZarekSonido.en(juego, "impacto_tela", TUMBA, 0.0, 20.0, 0.5))
	juego.aviso("Damian cierra los ojos por dentro de la máscara. Se le oye respirar. Luego no se le oye.")
	get_tree().create_timer(0.1 if prueba else 4.6, false).timeout.connect(func():
		juego.player.pies_quietos = false
		final("tumba"))

func _sentarse() -> void:
	juego.aviso("La tarjeta no tiene nombre. Tiene un espejo pequeño.")
	juego.player.pies_quietos = true
	get_tree().create_timer(0.1 if prueba else 3.5, false).timeout.connect(func():
		juego.player.pies_quietos = false
		final("secreto"))

## El destello se ve desde lejos.
func acude(p: Vector3) -> void:
	if juego.damian:
		juego.damian.oir(p, 5.0)

## Lo que Tomás dejó en el arcón de los almacenes.
func abrir_herencia() -> void:
	if aparte() or herencia.get("abierto", false) or herencia.get("vieja", false):
		return
	herencia["abierto"] = true
	var c: Dictionary = herencia.get("cosas", {})
	var l := []
	for k in ["cerillas", "vela"]:
		var n := int(c.get(k, 0))
		if n > 0:
			inventos.llevo[k] = mini(inventos.tope(k), int(inventos.llevo[k]) + n)
			l.append("%d %s" % [n, k if k == "cerillas" else ("vela" if n == 1 else "velas")])
	if int(c.get("vendas", 0)) > 0:
		vendas += int(c["vendas"])
		l.append("vendas")
	if herencia.get("campanilla", false) and campanilla.donde == "arcon":
		campanilla.donde = "mano"
		campanilla.mia = true
		l.append("la campanilla, envuelta en un calcetín para que no suene")
	if l.is_empty():
		juego.aviso("En el arcón, una nota de Tomás: «No me ha quedado nada que dejarte. Perdona». Y un caramelo.")
	else:
		juego.aviso("En el arcón, con la letra de Tomás: «Para el que venga». Dentro: %s." % ", ".join(PackedStringArray(l)))
	guardar()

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
			return
	if preso:
		_preso_tick(delta)
	_sangre_tick(delta)
	_curar_tick(delta)
	_ella_tick(delta)
	_tumba_tick(delta)
	noche.tick(delta)
	relato.tick(delta)
	if not relato.activa and not preso and climax.fase == GwClimax.F.NADA and ritual.estado == 0:
		hambre.tick(delta)
	if not relato.activa:
		campanilla.tick(delta)
		silla.tick(delta)
		poseido.tick(delta)
	if juego.historia:
		_aliento_tick(delta)
		if juego.historia.escondido.is_empty() and not preso:
			# herido se cojea; vendándose casi no se anda
			var m := 1.0
			if _curando >= 0.0:
				m = 0.35
			elif salud < 30.0:
				m = 0.8
			elif sangrando:
				m = 0.88
			pl.speed_mult = m
	pl.balanceo = 1.7 + (1.3 if sangrando or salud < 35.0 else 0.0)
	if sin_linterna and juego.flash.visible:
		juego.flash.visible = false
	var puede := vendas > 0 and (salud < 92.0 or sangrando) and _curando < 0.0 and not preso
	juego.touch.set_visible_button("curar", puede)
	juego.touch.set_label("curar", "VENDAR %d" % vendas)
	juego.touch.set_visible_button("flash", juego.historia != null and juego.historia.tiene("cámara de Abel") and _t_flash <= 0.0 and not preso and (bombillas > 0 or _flash_gratis()))
	juego.touch.set_label("flash", "FLASH" if _flash_gratis() else "FLASH %d" % bombillas)
	# sin ninguna, al cabo de un rato se le ocurre que una gastada aún puede dar un destello
	if bombillas <= 0 and juego.historia != null and juego.historia.tiene("cámara de Abel"):
		_t_bombilla += delta
		if _t_bombilla > 100.0:
			_t_bombilla = 0.0
			bombillas = 1
	if puede and Input.is_action_just_pressed("curar"):
		curar()
	if Input.is_action_just_pressed("flash"):
		flash()
	juego.touch.set_visible_button("foto", foto.tiene_foto() and not preso)
	if foto.tiene_foto() and Input.is_action_just_pressed("foto"):
		foto.mirar_mano(not foto._mano.visible)
	if Input.is_action_just_pressed("pausa") and not prueba:
		pausa()
	_acciones(delta)
	# el objetivo sale al cambiar y vuelve de vez en cuando
	_t_obj -= delta
	if _t_obj < -100.0:
		_t_obj = 7.0
	_lbl_obj.modulate.a = clampf(_t_obj, 0.0, 1.0) * 0.95

## Preparar trampas, bloquear puertas y mirar por la cerradura.
func _acciones(delta: float) -> void:
	if not noche.activa:
		armas.tick(delta)
		trampas.tick(delta)
		inventos.tick(delta)
		acecho.tick(delta)
		if not relato.activa:
			lugares.tick(delta)
			refugio.tick(delta)
			victimas.tick(delta)
	bloqueos.tick(delta)
	diario.boton(menu == null and not foto.escena)
	var libre: bool = not preso and not relato.ocupado() and juego.historia.escondido.is_empty() and not foto.escena
	var lleva: bool = juego.fisica != null and juego.fisica.llevado != null
	var to: AetherTouchFP = juego.touch
	var ex: String = bloqueos.opcion() if libre and not lleva else ""
	to.set_visible_button("extra", ex != "")
	to.set_label("extra", {"APARTAR EL MUEBLE": "APARTAR", "DEJAR DE MIRAR": "DEJAR"}.get(ex, ex))
	if ex != "" and Input.is_action_just_pressed("extra"):
		bloqueos.hacer()
	# lo que se puede preparar aquí: lo que inventas y, si no, lo que llevas hecho (cepo, latas)
	var ops: Array = inventos.opciones().duplicate() if libre and not lleva and not bloqueos.mirando and not noche.activa else []
	if libre and not lleva and not noche.activa and inventos.armando.is_empty() and ex != "DEJAR DE MIRAR":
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
	_guia_tick(delta)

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
	_rojo = maxf(0.0, _rojo - delta * 0.9)
	var bajo := clampf((55.0 - salud) / 55.0, 0.0, 1.0) if jugando else 0.0
	var lat := 0.5 + 0.5 * sin(tiempo * 5.2)
	_mat_velo.set_shader_parameter("rojo", clampf(_rojo * 0.85 + bajo * (0.75 + 0.2 * lat), 0.0, 1.0))
	_mat_velo.set_shader_parameter("ahogo", clampf(1.0 - aire, 0.0, 1.0) if jugando else 0.0)
	_pulso = maxf(0.0, _pulso - delta * 2.2)
	_mat_velo.set_shader_parameter("pulso", _pulso)
	_mat_velo.set_shader_parameter("pdir", _pulso_d)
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
uniform float pulso = 0.0;
uniform vec2 pdir = vec2(0.0, 1.0);
void fragment() {
	vec2 c = (UV - 0.5) * vec2(1.0, 0.86);
	float r = length(c) * 1.55;
	float s = sin(atan(c.y, c.x) * 7.0 + 1.3) * 0.035 + sin(atan(c.y, c.x) * 17.0) * 0.018;
	float a = smoothstep(0.52 - 0.2 * rojo, 1.0, r + s) * rojo;
	float b = smoothstep(0.95 - 0.75 * ahogo, 1.05 - 0.45 * ahogo, r) * ahogo;
	float lado = smoothstep(0.35, 0.95, dot(normalize(c + 0.0001), pdir)) * smoothstep(0.42, 0.95, r) * pulso;
	COLOR = vec4(mix(vec3(0.0), vec3(0.32, 0.01, 0.01), a / max(0.001, a + b + lado)), clamp(a * 0.9 + b * 0.95 + lado * 0.85, 0.0, 0.97));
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
	_lbl_guardado = _etiqueta(16, Color(0.8, 0.8, 0.75))
	_lbl_guardado.text = "Guardado"
	_lbl_guardado.position = Vector2(20, 150)
	_lbl_guardado.modulate.a = 0.0
	capa.add_child(_lbl_guardado)
	var caja := Control.new()
	caja.set_anchors_preset(Control.PRESET_FULL_RECT)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.modulate.a = 0.0
	capa.add_child(caja)
	_lbl_cap = _etiqueta(22, Color(0.72, 0.68, 0.58))
	_lbl_cap2 = _etiqueta(54, TINTA)
	for par in [[_lbl_cap, -70.0, 30.0], [_lbl_cap2, -36.0, 76.0]]:
		var l: Label = par[0]
		l.set_anchors_preset(Control.PRESET_CENTER)
		l.offset_left = -500
		l.offset_right = 500
		l.offset_top = float(par[1]) - 60.0
		l.offset_bottom = l.offset_top + float(par[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caja.add_child(l)
	_lbl_guia = _etiqueta(27, TINTA)
	_lbl_guia.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_lbl_guia.offset_left = -430
	_lbl_guia.offset_right = 430
	_lbl_guia.offset_top = 150
	_lbl_guia.offset_bottom = 230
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
	_btn_pausa.add_theme_font_size_override("font_size", 24)
	_btn_pausa.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_btn_pausa.offset_left = -84
	_btn_pausa.offset_right = -18
	_btn_pausa.offset_top = 14
	_btn_pausa.offset_bottom = 66
	_btn_pausa.modulate.a = 0.55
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
	var x := 26.0
	var y := -30.0
	if salud < 99.0:
		_barra.draw_rect(Rect2(x, y, 200, 5), Color(0, 0, 0, 0.55))
		_barra.draw_rect(Rect2(x, y, 2.0 * salud, 5), Color(0.72, 0.16, 0.12, 0.95) if salud < 45.0 else Color(0.78, 0.66, 0.5, 0.9))
		y -= 14.0
	var pl: AetherPlayerFP = juego.player
	if pl.stamina < pl.stamina_max * 0.97:
		_barra.draw_rect(Rect2(x, y, 200, 3), Color(0, 0, 0, 0.5))
		_barra.draw_rect(Rect2(x, y, 200.0 * pl.stamina / pl.stamina_max, 3), Color(0.6, 0.72, 0.76, 0.8))
		y -= 12.0
	if preso:
		_barra.draw_rect(Rect2(x, y, 200, 5), Color(0, 0, 0, 0.55))
		_barra.draw_rect(Rect2(x, y, 200.0 * clampf(cuerda, 0.0, 1.0), 5), Color(0.86, 0.78, 0.55, 0.9))
	elif not juego.historia.escondido.is_empty() and aire < 0.99:
		_barra.draw_rect(Rect2(x, y, 200, 5), Color(0, 0, 0, 0.55))
		_barra.draw_rect(Rect2(x, y, 200.0 * aire, 5), Color(0.62, 0.78, 0.86, 0.9))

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
	f.color = Color(0.01, 0.012, 0.015, fondo)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(f)
	_col = VBoxContainer.new()
	_col.set_anchors_preset(Control.PRESET_CENTER)
	_col.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_col.grow_vertical = Control.GROW_DIRECTION_BOTH
	_col.custom_minimum_size = Vector2(760, 0)
	_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_col.add_theme_constant_override("separation", 10)
	menu.add_child(_col)
	var t := _etiqueta(44, TINTA)
	t.text = titulo
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_col.add_child(t)
	if txt != "":
		_texto_menu(txt, 20, Color(0.8, 0.78, 0.72))
	if pie != "":
		_texto_menu(pie, 16, Color(0.62, 0.6, 0.54))
	var sep := Control.new()
	sep.custom_minimum_size = Vector2(0, 8)
	_col.add_child(sep)
	juego.touch.visible = false
	juego.ui.visible = false
	_btn_pausa.visible = false
	diario.boton(false)
	bloqueos.dejar_de_mirar()

func _texto_menu(txt: String, tam: int, col: Color) -> void:
	var l := _etiqueta(tam, col)
	l.text = txt
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(760, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_col.add_child(l)

func _boton(txt: String, fn: Callable, sub := "") -> Button:
	var b := Button.new()
	b.text = txt + ("\n" + sub if sub != "" else "")
	b.add_theme_font_size_override("font_size", 22 if sub == "" else 19)
	b.custom_minimum_size = Vector2(430, 54 if sub == "" else 66)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.1, 0.1, 0.1, 0.72)
	st.border_color = Color(0.5, 0.45, 0.34, 0.5)
	st.set_border_width_all(1)
	st.set_content_margin_all(8)
	b.add_theme_stylebox_override("normal", st)
	var st2: StyleBoxFlat = st.duplicate()
	st2.bg_color = Color(0.28, 0.2, 0.13, 0.85)
	for e in ["hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(e, st2)
	b.add_theme_color_override("font_color", TINTA)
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
func portada() -> void:
	jugando = false
	var pl: AetherPlayerFP = juego.player
	pl.frozen = true
	pl.global_position = Vector3(-2.2, 0.4, 28.5)
	pl.set_look(-0.09, 0.13)
	juego.flash.visible = false
	if _luz_menu == null:
		# un claro de luna para que la casa se vea detrás del menú
		_luz_menu = SpotLight3D.new()
		_luz_menu.light_color = Color(0.62, 0.74, 1.0)
		_luz_menu.light_energy = 9.0
		_luz_menu.spot_range = 60.0
		_luz_menu.spot_angle = 48.0
		_luz_menu.spot_attenuation = 0.5
		_luz_menu.shadow_enabled = false
		juego.add_child(_luz_menu)
		_luz_menu.global_position = Vector3(-12.0, 9.0, 34.0)
		_luz_menu.look_at(Vector3(0.0, 5.0, 6.0))
	if juego.evan and juego.evan.mano:
		juego.evan.mano.raiz.visible = false
	var hay := not (Aether.save.get_value(CLAVE, {}) as Dictionary).is_empty()
	var v := finales_vistos().size()
	_menu_nuevo("GREYWOOD", "LA CENA", "" if v == 0 else ("Finales encontrados: %d de %d" % [v, FINALES.size()]) + ("\nEn el comedor hay un sitio más." if v == FINALES.size() - 1 else ""), 0.16)
	if hay:
		var s: Dictionary = Aether.save.get_value(CLAVE, {})
		var c := clampi(int(s.get("cap", 1)), 1, 9)
		var don := "La noche de Evan" if String(s.get("noche", "evan")) == "relato" else "La primera noche. Tomás" if String(s.get("noche", "evan")) == "tomas" else ("La cuarta noche. Evan" if bool(s.get("nueva", false)) else "Evan · Capítulo %d · %s" % [c, String(CAPITULOS[c]).capitalize()])
		_boton("CONTINUAR", _continuar, "%s · %s" % [don, String(DIF[int(s.get("dif", 1))]["n"]).capitalize()])
	_boton("NUEVA PARTIDA", _elegir_dif)
	_boton("EXPLORAR LA CASA", _explorar, "Sin enemigos y con todo abierto")
	_boton("SALIR", _al_titulo)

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
	if _luz_menu:
		_luz_menu.queue_free()
		_luz_menu = null
	jugando = true
	create_tween().tween_property(_negro, "color:a", 0.0, 1.6)
	_poner_sexta()

## Con los otros finales vistos, en la mesa hay un sitio más: la tarjeta es un espejo pequeño.
func _poner_sexta() -> void:
	if noche.has_meta("sexta") or not sexta_silla():
		return
	var n: Node3D = noche._tarjeta("", Vector3(9.0, 1.578, 5.78), 0.0)
	var e := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.085, 0.045)
	e.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.75, 0.78, 0.8)
	m.metallic = 1.0
	m.roughness = 0.06
	e.material_override = m
	e.position = Vector3(0, 0.028, 0.0156)
	e.rotation.x = -0.42
	n.add_child(e)
	noche.set_meta("sexta", n)

func _empezar(cual := "evan") -> void:
	_negro.color.a = 1.0
	_punto = {}
	Aether.save.set_value(CLAVE, {})
	_arrancar()
	if cual == "relato":
		relato.empezar()
	elif cual == "tomas":
		noche.empezar()
	else:
		actor = "EVAN"
		_colocar({})
		noche._mostrar(false)
		juego.historia.ver_chistes(true)
		if bool(herencia.get("campanilla", false)):
			campanilla.donde = "arcon"
			campanilla.n.visible = false
		juego.aviso("Tomás, Nora y Abel volvieron aquí dormidos. Yo he venido despierto. En mi casa hay un cuarto que no sé de quién es.")
	if not bool(Aether.save.get_value("gw_guia", false)):
		_guia = 0
		_gv = {}

func _continuar() -> void:
	var s: Dictionary = Aether.save.get_value(CLAVE, {})
	dif = int(s.get("dif", 1))
	if bool(s.get("nueva", false)):
		_empezar(String(s.get("noche", "evan")))
		return
	_negro.color.a = 1.0
	aplicar(s)
	_arrancar()
	_t_obj = 10.0

## Al pasar de una noche a otra no se vuelve al menú.
func sigue_sola() -> bool:
	return bool((Aether.save.get_value(CLAVE, {}) as Dictionary).get("nueva", false))

func _explorar() -> void:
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
	_menu_nuevo("PAUSA", objetivo(), lleva, 0.72)
	_boton("SEGUIR", _seguir)
	_boton("CÁMARA: %d %%" % int(round(juego.player.sens_mult * 100.0)), func():
		var s: float = juego.player.sens_mult + 0.2
		juego.player.sens_mult = 0.6 if s > 2.01 else s
		Aether.save.set_value("zarek_sens", juego.player.sens_mult)
		_repausa())
	_boton("VIBRACIÓN: %s" % ("SÍ" if vibracion else "NO"), func():
		vibracion = not vibracion
		Aether.save.set_value("gw_vibra", vibracion)
		vibrar(80, 0.8)
		_repausa())
	_boton("SALIR AL MENÚ", func(): get_tree().paused = false; get_tree().reload_current_scene(), "" if explorar else "Se vuelve al último «Guardado»")

func _repausa() -> void:
	_cerrar_menu()
	pausa()

func _seguir() -> void:
	get_tree().paused = false
	_cerrar_menu()
