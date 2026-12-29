extends Node3D
class_name GwInes
## PARTE CINCO, INÉS. Su radio suena detrás de la puerta de hierro del sótano, que solo abre con corriente. En
## Instalaciones hay un generador sin batería y sin gasolina; la única batería que queda está en el coche viejo del
## bosque. Con el generador en marcha hay luz solo abajo, sala a sala; la madre baja, espera en el borde de la luz y la
## apaga cuando Evan no está. En la contención quien aprieta la radio es Damian, sentado en el suelo como un niño.
## Inés no está: hay un zapato suyo y una marca de arrastre que baja.

const F := GwRelato.F
const GEN := Vector3(-11.7, -2.6, 2.35)
const HIERRO := "-1:4.5:1"
const SITIO := Vector2(9.0, 6.2)           # donde se sienta él
const ZAPATO := Vector3(8.35, -2.6, 6.9)
const DIA_RADIO := [["-1", SITIO, Vector2(12.0, 7.4), "jugar", 99999.0]]
## Después: sube con lo de Inés a la despensa y vuelve a bajar a las cámaras.
const DIA_SEIS := [
	["0", Vector2(4.75, -6.95), Vector2(4.75, -5.5), "cortar", 30.0],
	["0", Vector2(7.7, -7.7), Vector2(7.0, -8.4), "olla", 13.2],
	["1", Vector2(-3.12, 5.5), Vector2(-6.0, 5.5), "mama", 9.4],
	["0", Vector2(-0.5, 2.0), Vector2(-0.5, 9.0), "mirar", 8.0],
	["-1", Vector2(1.0, -5.0), Vector2(-0.5, -9.0), "mirar", 10.0],
	["1", Vector2(-2.75, 5.1), Vector2(-4.0, 5.1), "recoge", 4.3],
	["0", Vector2(7.5, -2.62), Vector2(7.43, -1.5), "friega", 17.0],
]

var juego: Node3D
var partida: GwPartida
var re: GwRelato
var gen: Node3D
var _tirador: Node3D
var _bat: Node3D            # la batería puesta en el generador
var _bat_coche: Node3D
var _coche := {}
var _zapato: Node3D
var _radio_n: Node3D
var _luz_gen: OmniLight3D
var _son: AudioStreamPlayer3D
var _humo: CPUParticles3D
var _t := 0.0
var _t_ve := 0.0
var _t_borde := 0.0
var _t_apaga := 14.0
var _t_mote := 0.0

func construir(j: Node3D, p: GwPartida, r: GwRelato) -> void:
	juego = j
	partida = p
	re = r
	var mu: GwMundo = partida.lugares.mundo
	gen = Node3D.new()
	gen.name = "Generador"
	add_child(gen)
	gen.global_position = GEN
	gen.rotation.y = 0.12
	var g: Node3D = mu.pieza("generador", GEN, 0.12, gen)
	_tirador = mu.pieza("tirador", GEN, 0.12, gen)
	if g:
		g.transform = Transform3D.IDENTITY
	_tira(0.0)
	var cu := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.95, 0.7, 0.62)
	cs.shape = bx
	cs.position.y = 0.35
	cu.add_child(cs)
	gen.add_child(cu)
	_bat = re._pon("zarek/objetos/s_bateria", gen.to_global(Vector3(0.62, 0.0, 0.1)), 0.4)
	_bat.visible = false
	_luz_gen = OmniLight3D.new()
	_luz_gen.light_color = Color(1.0, 0.5, 0.2)
	_luz_gen.omni_range = 3.0
	_luz_gen.light_energy = 0.0
	_luz_gen.visible = false
	gen.add_child(_luz_gen)
	_luz_gen.position = Vector3(0.1, 0.45, 0.7)
	# la batería del Mustang, bajo el capó
	if juego.coches:
		for c in juego.coches.coches:
			if String(c["nombre"]) == "g_coche_maya2":
				_coche = c
				_bat_coche = re._pon("zarek/objetos/s_bateria", (c["nodo"] as Node3D).to_global(Vector3(0.42, 0.62, -1.55)), 0.3)
				_bat_coche.visible = false
	_zapato = re._pon("greywood/objetos/zapato_ines", ZAPATO + Vector3(0, 0.0, 0), 1.9) if ResourceLoader.exists("res://greywood/objetos/zapato_ines.glb") else re._pon("zarek/objetos/ropa_worn_rieker_women_leather_sh", ZAPATO, 1.9)
	if _zapato:
		_zapato.visible = false
	_radio_n = re._pon("greywood/hogar/radio_mano", Vector3(SITIO.x + 0.45, -2.6, SITIO.y + 0.3), 0.7)
	if _radio_n:
		_radio_n.visible = false

func _tira(k: float) -> void:
	if _tirador:
		_tirador.position = Vector3(0.22, 0.33, 0.235 + k * 0.55)

func capo() -> Dictionary:
	for pz in _coche.get("piezas", []):
		if String(pz["tipo"]) == "capo":
			return pz
	return {}

func montar_fase() -> void:
	var f := re.fase
	if f >= F.INES or re.hechos.has("golpe"):
		re.abel._corta()
	if f >= F.INES and f <= F.JUEGA:
		_a_jugar()
	if f >= F.LLENAR:
		_bat.visible = true
	if f >= F.JUEGA:
		_en_marcha(false)
	if f <= F.JUEGA and not re.mis.hecha("cables"):
		var d: Dictionary = juego.puertas.por_id(HIERRO)
		d["atrancada"] = true
		d["mis"] = true
		d["por"] = "El cerrojo es eléctrico. Sin corriente no hay nada que hacer." if f < F.JUEGA else "El cerrojo no responde. En la caja de al lado cuelgan los cables."
	if f >= F.ZAPATO:
		_tras_el()

func _a_jugar() -> void:
	var dm: GwDamian = juego.damian
	dm.dia = DIA_RADIO
	dm.vivir(0)
	dm.model.toma("")
	re.sierra.al_lado(true)

# ================================================================================================== lo que se toca
func puntos() -> Array:
	var r := []
	var f := re.fase
	var c := GEN + Vector3(0, 0.45, 0.1)
	match f:
		F.INES, F.GENERADOR, F.BATERIA:
			r.append(re._pt("generador", c, "MIRAR EL GENERADOR" if int(re.hechos.get("bateria_c", 0)) == 0 else "PONER LA BATERÍA", 2.2, 0.5))
		F.LLENAR:
			r.append(re._pt("llenar", c, "ECHAR LA GASOLINA" if int(partida.inventos.llevo["gasolina"]) > 0 else "FALTA GASOLINA", 2.2, 0.5))
		F.ARRANCA:
			r.append(re._pt("arrancar", gen.to_global(Vector3(0.22, 0.4, 0.3)), "TIRAR DEL ARRANQUE", 2.2, 0.4))
		F.ZAPATO:
			if _zapato and _zapato.visible:
				r.append(re._pt("zapato", _zapato.global_position + Vector3(0, 0.08, 0), "COGER EL ZAPATO", 2.2, 0.4))
	if _bat_coche and _bat_coche.visible and f in [F.GENERADOR, F.BATERIA, F.INES] and capo().get("abierta", false):
		r.append(re._pt("bateria", _bat_coche.global_position + Vector3(0, 0.12, 0), "SACAR LA BATERÍA", 2.4, 0.2))
	# la ventana del lavadero: se quitan las tablas
	if re.hechos.get("clavada", false) and not re.hechos.has("tablas_fuera") and f >= F.INES:
		var p: Vector3 = juego.player.global_position
		if p.x > 5.9 and p.distance_to(GwRelato.VENTANA) < 4.0:
			r.append(re._pt("tablas", GwRelato.VENTANA, "ARRANCAR LAS TABLAS", 2.4, 0.4))
	elif re.hechos.has("tablas_fuera"):
		var p: Vector3 = juego.player.global_position
		r.append(re._pt("vent_5", GwRelato.VENTANA, "SALIR POR LA VENTANA" if p.x > 5.9 else "ENTRAR", 2.4, 0.5))
	return r

func usar(o: Dictionary) -> bool:
	match String(o["id"]):
		"tablas":
			_arranca_tablas()
		"vent_5":
			if juego.player.global_position.x > 5.9:
				re.paso.recorre(GwPaso.ventana(Vector3(6.75, 0.8, -12.0), Vector3(4.7, 0.0, -12.0), 0.85))
			else:
				re.paso.recorre(GwPaso.ventana(Vector3(4.7, 0.0, -12.0), Vector3(6.9, 0.8, -12.0), 1.65))
		"generador":
			if re.hechos.has("bateria_c"):
				_pone_bateria()
			else:
				if juego.evan:
					juego.evan.mano.toca(o["p"], 1.3)
				ZarekSonido.en(juego, "impacto_metal", o["p"], -12.0, 8.0, 1.1)
				juego.aviso("Un generador. El hueco de la batería está vacío, y el depósito, seco.")
				get_tree().create_timer(4.6, false).timeout.connect(func(): juego.aviso("Una batería. La de mi coche… o la de los que hay abandonados entre los árboles."))
				re._a(F.BATERIA)
		"bateria":
			_saca_bateria()
		"llenar":
			_llena()
		"arrancar":
			_arranca()
		"zapato":
			if juego.evan:
				juego.evan.mano.coger(_zapato)
			_zapato.visible = false
			juego.historia._dar("zapato de Inés")
			juego.aviso("Es de Inés.")
			get_tree().create_timer(3.6, false).timeout.connect(func():
				juego.aviso("Y por el suelo, una marca. Se la llevó a rastras, hacia abajo, al pasadizo. Fresca no está."))
			re._a(F.DESPENSA)
		_:
			return false
	return true

func _arranca_tablas() -> void:
	var c := GwRelato.VENTANA + Vector3(0, 0.2, 0)
	var ta: Array = re._tablas
	var de := ta.map(func(n): return (n as Node3D).transform)
	re.gesto.abrir({"id": "tablas", "tipo": "tira", "dir": Vector2.DOWN, "meta": 2.6, "ojo": c + Vector3(0.95, 0.05, 0.1), "mira": c, "txt": "Tira de las tablas. Los clavos chillan", "snd": "tablon", "cada": 0.4, "vol": -4.0, "oye": 13.0, "vuelve": 0.05,
		"al": func(k: float):
			for i in ta.size():
				var u := clampf(k * ta.size() - (ta.size() - 1 - i), 0.0, 1.0)
				var n: Node3D = ta[i]
				n.visible = u < 1.0
				n.transform = (de[i] as Transform3D).translated(Vector3(0.12 * u, -0.05 * u, 0)),
		"fin": func():
			re.hechos["tablas_fuera"] = true
			ZarekSonido.en(juego, "impacto_madera", GwRelato.VENTANA + Vector3(0.4, -0.9, 0), 0.0, 20.0)
			juego.aviso("Ya está. Que entre el frío.")
			partida.guardar(),
		"deja": func():
			for i in ta.size():
				(ta[i] as Node3D).visible = true
				(ta[i] as Node3D).transform = de[i]})

# ------------------------------------------------------------------------------------------ la batería
func _saca_bateria() -> void:
	var q: Vector3 = _bat_coche.global_position + Vector3(0, 0.12, 0)
	var n: Node3D = _coche["nodo"]
	var lado: Vector3 = juego.player.global_position - q
	lado.y = 0.0
	var ojo: Vector3 = q + lado.normalized() * 0.55 + Vector3(0, 0.6, 0)
	re.gesto.abrir({"id": "borne", "tipo": "gira", "meta": 4.0, "ojo": ojo, "mira": q, "txt": "Afloja los bornes: da vueltas", "snd": "gw_clic", "cada": 0.35, "vol": -8.0, "tono": 0.8,
		"al": func(_k: float): pass,
		"fin": func():
			if not partida.inventos.hueco_libre(2):
				juego.aviso("Suelta. Pesa como un muerto: necesito dos huecos libres para llevarla.")
				return
			if juego.evan:
				juego.evan.mano.coger(_bat_coche)
			_bat_coche.visible = false
			re.hechos["bateria_c"] = 1
			ZarekSonido.en(juego, "impacto_metal", q, -4.0, 14.0, 0.8)
			juego.aviso("La tengo. Pesa. Ahora, gasolina: la de Tomás, si no la he gastado.")
			re._a(F.BATERIA) if re.fase != F.BATERIA else partida.guardar()})

func _pone_bateria() -> void:
	re.hechos.erase("bateria_c")
	_bat.visible = true
	if juego.evan:
		juego.evan.mano.toca(_bat.global_position + Vector3(0, 0.15, 0), 1.6)
	ZarekSonido.en(juego, "impacto_metal", _bat.global_position, -2.0, 16.0, 0.9)
	partida.vibrar(80, 0.6)
	juego.aviso("La batería. Ahora, gasolina.")
	re._a(F.LLENAR)

## Nunca falta: si la de Tomás ya no está, queda un bidón en el almacén de al lado.
var _bidon: Node3D
func _asegura_gasolina() -> void:
	if int(partida.inventos.llevo["gasolina"]) > 0 or _bidon != null or not re.hechos.has("gas_tomas"):
		return
	if partida.inventos.cosas.any(func(c): return c["k"] == "gasolina"):
		return
	partida.inventos.poner_pieza("gasolina", partida.armas.sitio("Almacén"), "Almacén")
	_bidon = self

func _llena() -> void:
	if int(partida.inventos.llevo["gasolina"]) <= 0:
		juego.aviso("Hace falta gasolina. Tomás escondió un bidón detrás de los abrigos, en el guardarropa." if not re.hechos.has("gas_tomas") else "Hace falta gasolina. En el almacén, al lado, tiene que haber.")
		return
	var b := gen.to_global(Vector3(0.1, 0.62, 0.0))
	var bi: Node3D = re._pon("zarek/objetos/s_gasolina", b + Vector3(0.12, 0.2, 0.05), 0.4)
	var base := bi.global_transform
	re.gesto.abrir({"id": "llenar", "tipo": "quieto", "meta": 3.4, "ojo": b + Vector3(0.25, 0.75, 0.95), "mira": b + Vector3(0, 0.1, 0), "txt": "Aguanta el bidón quieto", "snd": "chapoteo",
		"al": func(k: float): bi.global_transform = base * Transform3D(Basis(Vector3.BACK, 1.35 * smoothstep(0.0, 0.25, k)), Vector3.ZERO),
		"tiembla": func():
			if _t_mote <= 0.0:
				_t_mote = 0.6
				ZarekSonido.en(juego, "chapoteo", b, -8.0, 10.0, 1.4),
		"fin": func():
			bi.queue_free()
			partida.inventos.llevo["gasolina"] -= 1
			re.hechos["bidon_medio"] = true
			juego.aviso("Lleno. Y queda medio bidón: lo dejo aquí.")
			re._a(F.ARRANCA),
		"deja": func(): bi.queue_free()})
	ZarekSonido.en(juego, "chapoteo", b, -4.0, 10.0, 0.9)

var _tirones := 0
func _arranca() -> void:
	if re.hechos.has("tose") and not re.mis.hecha("bujia"):
		juego.aviso("Sin chispa no arranca. Hay que limpiar la bujía.")
		return
	var a := gen.to_global(Vector3(0.22, 0.4, 0.3))
	var z := gen.global_basis.z
	re.gesto.abrir({"id": "arranque", "tipo": "tira", "dir": Vector2.DOWN, "meta": 0.75, "tope": 4.0, "vuelve": 1.6, "ojo": a + z * 0.95 + Vector3(0, 0.55, 0), "mira": a, "txt": "¡Tira fuerte!", "snd": "gw_traqueteo", "cada": 0.3, "vol": 0.0, "oye": 10.0,
		"al": func(k: float): _tira(k),
		"fin": func():
			_tirones += 1
			create_tween().tween_method(_tira, 1.0, 0.0, 0.25)
			ZarekSonido.en(juego, "gw_motosierra_arranca", a, -2.0, 30.0, 0.55 + _tirones * 0.05)
			partida.vibrar(160, 0.8)
			if _tirones == 1 and not re.mis.hecha("bujia"):
				re.hechos["tose"] = true
				partida._obj = "-"
				juego.aviso("Tose. Y nada. Huele a gasolina, pero no enciende.")
				return
			if _tirones < 3:
				juego.aviso(["", "Tose. Otra vez.", "Casi. ¡Otra!"][_tirones])
				return
			_enciende(),
		"deja": func(): _tira(0.0)})

## En marcha: hay corriente abajo y nada más que abajo; cada sala, con su interruptor.
func _enciende() -> void:
	_en_marcha(true)
	juego.historia.marcas["corriente"] = true
	re._a(F.JUEGA)
	montar_fase.call_deferred()
	juego.aviso("¡Vamos! La luz… solo aquí abajo. Y algo ha reventado en el pasillo.")
	partida.consejo("zonas", "Hay luz sala a sala: enciéndela al entrar. Ella no pisa lo iluminado, pero apaga lo que dejas atrás.")
	var ma: GwMadre = juego.madre
	ma.cambia_dominio(GwMadre.ABAJO)
	ma.t_proxima = 35.0
	get_tree().create_timer(7.0, false).timeout.connect(func():
		re.tocar_radio()
		juego.aviso("Ahora se oye sin la radio. Está ahí, detrás del hierro."))

func _en_marcha(suena: bool) -> void:
	juego.historia.marcas["corriente"] = true
	for cid in juego.elec.circuitos:
		if String(juego.elec.circuitos[cid]["lv"]) == "-1" and suena:
			juego.elec.circuitos[cid]["on"] = "Instalaciones" in String(cid)
			juego.interior.circ_on[cid] = juego.elec.circuitos[cid]["on"]
	juego.elec.generador(true)
	_bat.visible = true
	_luz_gen.visible = true
	_luz_gen.light_energy = 0.7
	if _son == null:
		_son = AudioStreamPlayer3D.new()
		_son.stream = ZarekSonido.uno("gw_motosierra")
		if _son.stream is AudioStreamOggVorbis:
			(_son.stream as AudioStreamOggVorbis).loop = true
		_son.unit_size = 3.0
		_son.max_distance = 30.0
		_son.volume_db = -5.0
		_son.pitch_scale = 0.42
		gen.add_child(_son)
		_son.position = Vector3(0, 0.4, 0)
	if not _son.playing:
		_son.play()

func sitio_coche() -> Vector3:
	return (_coche["nodo"] as Node3D).global_position if _coche.has("nodo") else Vector3(20.0, 0.0, 30.0)

# ================================================================================================== cada fotograma
func tick(delta: float) -> void:
	_t += delta
	_t_mote -= delta
	var f := re.fase
	if f < F.INES:
		return
	var p: Vector3 = juego.player.global_position
	# tras el apagón él se encierra ahí con la radio (sin que Evan lo vea entrar)
	if f <= F.JUEGA and juego.damian.dia != DIA_RADIO:
		var dm: GwDamian = juego.damian
		if re.sierra.con == "" and (re.sierra.hechos.has("busca") or partida.prueba or f > F.GENERADOR or _t > 150.0) and dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] and dm.global_position.distance_to(p) > 9.0 and not partida.foto._visible_en_camara(dm.global_position + Vector3(0, 1.4, 0), 40.0):
			_a_jugar()
	if _luz_gen.visible:
		_luz_gen.light_energy = 0.6 + sin(_t * 31.0) * 0.12
		gen.position.y = GEN.y + sin(_t * 70.0) * 0.0012
	if f in [F.INES, F.GENERADOR, F.BATERIA] and _bat_coche:
		_bat_coche.visible = not re.hechos.has("bateria_c") and float(capo().get("ang", 0.0)) != 0.0
	if f in [F.LLENAR, F.BATERIA]:
		_asegura_gasolina()
	if f == F.INES and p.y < -1.5 and p.y > -4.0 and Vector2(p.x - 4.5, p.z - 0.4).length() < 3.4:
		re._a(F.GENERADOR)
		re.tocar_radio()
		juego.aviso("¡Inés! Está detrás de esta puerta. No contesta. No se abre: el cerrojo es eléctrico.")
		get_tree().create_timer(5.0, false).timeout.connect(func(): juego.aviso("En la sala de la caldera había un generador."))
	if f == F.JUEGA:
		_juega_tick(delta, p)
	elif f == F.HUYE:
		_huye_tick(delta, p)
	if f >= F.JUEGA and juego.elec.corriente:
		_apagones(delta, p)

## La madre apaga lo que Evan deja encendido: si está abajo y suelta, cada tanto se oye un interruptor.
func _apagones(delta: float, p: Vector3) -> void:
	var ma: GwMadre = juego.madre
	if ma.global_position.y > -1.0 or ma.global_position.y < -4.0 or partida.tiempo < float(re.hechos.get("fijo_t", 0.0)):      # con las cinco palancas, no puede
		return
	_t_apaga -= delta
	if _t_apaga > 0.0:
		return
	_t_apaga = 0.7
	var aqui: String = juego.lbl_sala.text.get_slice(" · ", 0)
	for it in juego.elec.interruptores:
		var q: Vector3 = it["pos"]
		var cid := String(it["c"])
		if not cid.begins_with("-1|") or not juego.elec.sala_encendida(cid) or cid.get_slice("|", 1) == aqui:
			continue
		if Vector2(q.x - ma.global_position.x, q.z - ma.global_position.z).length() < 3.6:
			juego.elec.apagar(cid)
			_t_apaga = [30.0, 22.0, 16.0, 12.0][partida.dif]
			if not re.hechos.has("apaga"):
				re.hechos["apaga"] = true
				juego.aviso("Un interruptor. Alguien está apagando las luces detrás de mí.")
			return

## Él, de espaldas, con la radio en la mano.
var _dicho := 0
func _juega_tick(delta: float, p: Vector3) -> void:
	var dm: GwDamian = juego.damian
	var c := dm.global_position + Vector3(0, 0.8, 0)
	var ve: bool = p.y < -1.5 and p.distance_to(dm.global_position) < 9.0 and partida.foto._visible_en_camara(c, 9.0)
	if ve:
		_t_ve += delta
	if _dicho == 0 and _t_ve > 0.8:
		_dicho = 1
		_toca()
		if juego.ambiente:
			juego.ambiente.callar(8.0)
		juego.aviso("¿Inés?")
	elif _dicho == 1 and _t_ve > 4.6:
		_dicho = 2
		_toca()
		juego.aviso("No es ella. Es él. Está sentado en el suelo, apretando el botón. Como un niño.")
		re.hechos["es_el"] = true
	if _dicho == 2 and (_t_ve > 9.5 or p.distance_to(dm.global_position) < 2.6):
		_dicho = 3
		_levanta()

func _toca() -> void:
	var c: Vector3 = juego.damian.global_position + Vector3(0, 0.6, 0)
	for i in 3:
		get_tree().create_timer(i * 0.5, false).timeout.connect(func():
			ZarekSonido.en(juego, "gw_clic", c, 4.0, 14.0, 1.3)
			ZarekSonido.en(juego, "estatica", c, -8.0, 12.0, 1.2))
	re.tocar_radio()

## Deja de apretar. Ladea la cabeza. Se levanta.
func _levanta() -> void:
	var dm: GwDamian = juego.damian
	ZarekSonido.en(juego, "damian_resp", dm.global_position + Vector3(0, 1.0, 0), 2.0, 16.0, 0.8)
	juego.aviso("Ha dejado de apretar.")
	partida.vibrar(150, 0.7)
	re.no_guarda = true
	dm.tarea["golpe"] = 99.0
	dm.model.otra_vez("levanta", 0.55, 1.45, 1.95)
	dm._cur = "levanta"
	get_tree().create_timer(1.7, false).timeout.connect(func():
		re.sierra.la_coge()
		juego.aviso("No. No, no, no."))
	get_tree().create_timer(1.9, false).timeout.connect(func(): re.sierra._arranca(1))
	get_tree().create_timer(4.4 if re.preguntas.sabe("toques") else 2.9, false).timeout.connect(func():      # quien ya sabía que no era ella no se queda clavado
		re.sierra.corre()
		dm.tarea = {}
		dm.dia = DIA_SEIS
		dm.i_dia = 0
		dm._cita = {}
		dm._t_sordo = 0.0
		dm.visto = juego.player.global_position
		dm.t_sin_ver = 0.0
		dm._poner(GwDamian.S.PERSIGUE)
		if _radio_n:
			_radio_n.visible = false
		juego.aviso("¡CORRE!")
		re._a(F.HUYE)
		_tras_el())

func _tras_el() -> void:
	if _zapato and re.fase <= F.ZAPATO:
		_zapato.visible = true
	var ra: GwRastros = juego.rastros
	if ra and not re.hechos.has("marca_l"):
		ra._rastro("-1", [Vector2(ZAPATO.x, ZAPATO.z), Vector2(6.2, 5.4), Vector2(4.5, 3.0), Vector2(4.4, 0.0), Vector2(2.4, -3.0), Vector2(0.4, -6.4), Vector2(-0.5, -8.6)], GwRastros.SECA)
		ra._cerrar_grupos()
	juego.damian.dia = DIA_SEIS

## Se ha escapado de él: puede volver a mirar.
var _t_calma := 0.0
func _huye_tick(delta: float, _p: Vector3) -> void:
	var dm: GwDamian = juego.damian
	_t_calma = _t_calma + delta if dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] else 0.0
	if _t_calma > 5.0:
		_t_calma = 0.0
		re.no_guarda = false
		re._a(F.ZAPATO)
		juego.aviso("Se ha ido arriba, con la radio. Si la radio la tiene él… ¿dónde está ella? Algo había en el suelo, donde estaba sentado.")
