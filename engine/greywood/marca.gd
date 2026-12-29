class_name GwMarca
extends Node
## LA MARCA (el usuario: «debe tener consecuencias verla, estar cerca o que te ataque, para que haya miedo real y un porqué»).
## Azmoreth solo cabe en los de la sangre Varne, y vivos: Evan es el último. Cada vez que ella le mira de cerca o le toca, le entra un poco.
## No hay barra: se ve en sus manos, venas negras que suben de las yemas a la muñeca (evan/mano.gdshader, mano_marca.webp).
##   sube: mirándola, con ella cerca cazando, si le toca (de golpe) y comiendo de la olla («que no coma nada»)
##   1 (≥ 0,34) oye pasos que no hay · 2 (≥ 0,67) ella sabe dónde está aunque se esconda, y si le toca se queda con él
##   baja: solo con fuego (QUEMAR junto a una llama): duele y cuesta salud
## Damian, en cambio, le huele y duda: huele a su madre.
var juego: Node3D
var partida: GwPartida
var v := 0.0
var quemando := -1.0
var _ult := -1.0             # la última vez: arde la piedra y arde también lo que lleva Evan
var _t := 0.0
var _t_pasos := 20.0
var _t_huele := 0.0
var _ant := 0
var _vista := 0.0           # lo que se ve en la mano: va despacio hacia v
var _dicho := {}
const NIVEL := [0.0, 0.34, 0.67]
const CUESTA := [9.0, 13.0, 16.0, 18.0]
const QUITA := 0.36

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p

func nivel() -> int:
	return 2 if v >= NIVEL[2] else (1 if v >= NIVEL[1] else 0)

func estado() -> Dictionary:
	return {"v": v, "d": _dicho.keys()}

func aplicar(s: Dictionary) -> void:
	v = clampf(float(s.get("v", 0.0)), 0.0, 1.0)
	_vista = v
	_dicho = {}
	for k in s.get("d", []):
		_dicho[k] = true
	quemando = -1.0
	_ant = nivel()

func _dice(k: String, t: String, tarda := 0.0) -> void:
	if _dicho.has(k):
		return
	_dicho[k] = true
	if tarda <= 0.0:
		juego.aviso(t)
	else:
		get_tree().create_timer(tarda, false).timeout.connect(func(): juego.aviso(t))

## `tope`: mirarla no llega nunca a lo peor por sí solo.
func sube(k: float, tope := 1.0) -> void:
	if partida.explorar or v >= tope:
		return
	v = minf(tope, v + k * (0.78 if partida.relato.preguntas and partida.relato.preguntas.sabe("ella") else 1.0))
	if v > 0.12:
		_dice("primera", "Tengo los dedos negros. No quiere matarme. Quiere entrar.", 2.5)
	var n := nivel()
	if n > _ant:
		_ant = n
		partida.vibrar(260, 0.7)
		ZarekSonido.en(juego, "gw_tripas", juego.player.camera.global_position, -3.0, 8.0, 0.6)
		if juego.evan and juego.evan.mano and juego.evan.mano.gestos:
			juego.evan.mano.gestos.forzar = "mira_mano"
		if n == 1:
			_dice("uno", "Me sube por la mano. El fuego la espanta. A lo mejor también quema esto.", 1.5)
		else:
			_dice("dos", "Ya no puedo esconderme de ella. Lo que llevo dentro la llama.", 1.5)

## La olla cura, y le abre un poco más la puerta. Evan no sabe por qué.
func come() -> void:
	sube(0.13, 0.9)
	_dice("come", "La mano… Hace un momento no la tenía tan negra.", 9.0)

func baja(k: float) -> void:
	v = maxf(0.0, v - k)
	_ant = nivel()

## ¿Hay fuego a mano y no hay nadie encima?
func puede() -> bool:
	return v > 0.10 and quemando < 0.0 and not partida.preso and not partida.matando and not partida.explorar and juego.historia.escondido.is_empty() and partida.llama_cerca(juego.player.global_position, 1.9) and partida.salud > 6.0

func quema() -> void:
	quemando = 0.0
	juego.player.pies_quietos = true
	if juego.evan and juego.evan.mano and juego.evan.mano.gestos:
		juego.evan.mano.gestos.forzar = "mira_mano"
	ZarekSonido.en(juego, "cerilla", juego.player.camera.global_position + Vector3(0, -0.3, 0), -4.0, 8.0, 0.7)
	partida.vibrar(120, 0.5)

## La hoguera del final: lo que le subía por la mano se quema con lo demás, sin coste. ¿Llevaba algo?
func ultima() -> bool:
	if v < 0.05:
		v = 0.0
		return false
	_ult = 0.0
	if juego.evan and juego.evan.mano and juego.evan.mano.gestos:
		juego.evan.mano.gestos.forzar = "mira_mano"
	ZarekSonido.en(juego, "carne", juego.player.camera.global_position, -6.0, 8.0, 1.5)
	partida.vibrar(700, 0.7)
	return true

func _acaba() -> void:
	quemando = -1.0
	juego.player.pies_quietos = false
	baja(QUITA)
	partida.salud = maxf(4.0, partida.salud - CUESTA[partida.dif])
	partida._rojo = maxf(partida._rojo, 0.7)
	juego.player.shake(1.6)
	partida.vibrar(320, 1.0)
	_dice("quemada", "Se aparta del fuego. Le duele más que a mí. Casi.", 1.0)
	partida._t_seguro = 0.0

func tick(delta: float) -> void:
	_t += delta
	_t_huele = maxf(0.0, _t_huele - delta)
	var ma: GwMadre = juego.madre
	var pl: AetherPlayerFP = juego.player
	_vista = move_toward(_vista, v, delta * (0.12 if _ult < 0.0 else 0.35))
	var asc := clampf(quemando * 1.2, 0.0, 1.0) if quemando >= 0.0 else 0.0
	if _ult >= 0.0:
		_ult += delta
		asc = clampf(_ult * 0.9, 0.0, 1.0) * clampf(4.2 - _ult, 0.0, 1.0)
		if _ult > 1.4:
			v = 0.0
			_ant = 0
		if _ult > 4.3:
			_ult = -1.0
	if juego.evan and juego.evan.mano and juego.evan.mano.ev:
		var ev: GwEvanBrazos = juego.evan.mano.ev
		for l in ev.piel:
			(ev.piel[l] as ShaderMaterial).set_shader_parameter("marca", _vista)
			(ev.piel[l] as ShaderMaterial).set_shader_parameter("ascua", asc)
	if quemando >= 0.0:
		var a := quemando
		quemando += delta
		if a < 0.7 and quemando >= 0.7:
			ZarekSonido.en(juego, "carne", pl.camera.global_position, -2.0, 8.0, 1.7)
			ZarekSonido.en(juego, "gw_fuego", pl.camera.global_position, -8.0, 8.0, 1.6)
			ZarekSonido.en(juego, "aliento", pl.camera.global_position, 2.0, 8.0, 1.3)
			partida.vibrar(500, 0.8)
		if quemando > 1.9:
			_acaba()
	# ---- mirarla y tenerla cerca
	if ma and ma.visible and not ma.mansa and ma.vive and not partida.matando and partida.fin == "":
		var d := ma.global_position.distance_to(pl.global_position)
		var caza: bool = ma.caza in [GwMadre.C.VIENE, GwMadre.C.ATACA, GwMadre.C.TECHO, GwMadre.C.ESPALDA, GwMadre.C.CAMA, GwMadre.C.BUSCA]
		if d < 13.0 and ma._en_pantalla():
			sube(delta * lerpf(0.030, 0.012, clampf((d - 3.0) / 9.0, 0.0, 1.0)), 0.72)
		elif caza and d < 5.0 and absf(ma.global_position.y - pl.global_position.y) < 1.5:
			sube(delta * 0.010, 0.72)
	# ---- lo que hace tenerla
	if nivel() >= 1 and partida.fin == "" and not partida.preso:
		_t_pasos -= delta
		if _t_pasos <= 0.0:
			_t_pasos = randf_range(26.0, 55.0) * (0.7 if nivel() == 2 else 1.0)
			if not (ma and ma.visible and ma.global_position.distance_to(pl.global_position) < 12.0):
				_pasos()
	var b := puede()
	juego.touch.set_visible_button("quemar", b)
	if b and Input.is_action_just_pressed("quemar"):
		quema()
	if b:
		partida.consejo("quemar", "QUEMAR la marca duele, pero la hace bajar. Ningún otro sitio la cura.")

## Pasos detrás que no son de nadie.
func _pasos() -> void:
	var pl: AetherPlayerFP = juego.player
	var at := pl.global_basis.z.rotated(Vector3.UP, randf_range(-0.7, 0.7))
	var p0 := pl.global_position + at * randf_range(5.0, 7.0)
	var n := randi_range(3, 5)
	for i in n:
		get_tree().create_timer(i * 0.62, false).timeout.connect(func():
			ZarekSonido.en(juego, "paso_descalzo" if ZarekSonido.hay("paso_descalzo") else "paso_madera", p0 - at * i * 0.75, -5.0, 16.0, 0.72))

## Damian va a golpear… y huele a su madre. Se queda parado, olfatea y se va. (cazador.gd)
func le_huele(dm: Node3D) -> bool:
	if nivel() < 2 or _t_huele > 0.0 or partida.preso or dm.prisa > 1.0 or not partida.relato.activa:
		return false
	_t_huele = 200.0
	_dice("damian", "Me ha olido la mano. Ha dicho algo. Creo que ha dicho «mamá».", 3.2)
	return true
