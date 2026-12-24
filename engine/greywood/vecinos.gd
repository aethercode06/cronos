extends Node3D
class_name GwVecinos
## La casa de los Mora, los vecinos: un sitio opcional del bosque, al oeste. Vivían de lo suyo hasta que Rosa cenó en la casa grande. Lo cuentan
## el cuaderno de Elías y una carta de ella. Hay comida que no es de la olla, recursos, un armario donde esconderse y el plano que hizo Elías de
## dónde pone Damian las trampas (salen marcadas en el mapa). Una tranca por fuera cierra el dormitorio.
## La casa se modela en tools/greywood/bosque_piezas.py (casa_vecinos): los huecos de los muros, aquí y allí, tienen que ser los mismos.

const SITIO := Vector3(-40.0, 0.0, 26.0)
const YAW := 2.28
const BUZON := Vector3(-20.6, 0.0, 9.6)
const N := "Casa de los vecinos"
const S := 0.16
const NOTAS := {
	"mora1": ["El cuaderno de Elías Mora", "3 de octubre de 1958. El humo de la casa grande ha cambiado. Ya no huele a leña.\n\n9 de octubre. Rosa les ha llevado huevos, como todos los meses. Dice que le abrió el hijo, con esa cara cosida, y que la señora estaba sentada a la mesa y no dijo una palabra. La invitaron a quedarse. Volvió tarde y contenta. Dice que nunca había comido una carne así.\n\n11 de octubre. Rosa no quiere mi sopa. Dice que le sabe a ceniza."],
	"mora2": ["Más del cuaderno de Elías", "16 de octubre. Faltan cuatro gallinas. Las plumas estaban debajo de nuestra cama.\n\n19. No encuentro al perro. Rosa no pregunta por él.\n\n20. He mandado a la niña con mi hermana. Rosa le olió el pelo al despedirse, y le duró demasiado.\n\n21. He puesto una tranca en el dormitorio, por fuera. Me lo ha pedido ella."],
	"mora3": ["La carta de Rosa", "Elías: esta noche te voy a llamar con mi voz. No abras.\n\nTe veo y no te veo a ti. Veo lo que hay debajo. No te lo digo para asustarte, te lo digo porque todavía puedo.\n\nVete con la niña. Diles que me fui de casa.\n\nHuele tan bien, Elías. Desde aquí se huele, cuando ponen la mesa."],
	"mora4": ["La última hoja de Elías", "Ha roto la ventana y se ha ido. Sé adónde: a cenar.\n\nMi abuelo cuidó el fuego de abajo con las mujeres Varne, cuando aún se cuidaba. Contaba que a la que manda en esa casa el fuego de arriba solo la espanta. Que donde arde es sobre la piedra, en lo hondo.\n\nMe llevo la gasolina.\n\nSi alguien encuentra esto, que no entre en esa casa. Y si entra, que no coma nada."],
}

var juego: Node3D
var partida: GwPartida
var mundo: GwMundo
var hechos: Array = []         # lo que ya se ha cogido, leído o abierto
var _b := Basis(Vector3.UP, YAW)
var _s: Node3D
var _cosas: Array = []         # {id, k, nodo, p}
var _tranca: Node3D
var _d_casa := {}
var _d_dorm := {}
var _mece: Node3D
var _mece_y := 0.0
var _mece_k := 0.0
var _t_mira := 0.0
var _t_portazo := -1.0
var _t := 0.0
var _notas_n := {}
var _lata: Node3D

func _en(x: float, y: float, z: float) -> Vector3:
	return SITIO + _b * Vector3(x, y, z)

func construir(j: Node3D, p: GwPartida, m: GwMundo) -> void:
	juego = j
	partida = p
	mundo = m
	_s = mundo._raiz(N)
	var c := mundo.pieza("casa_vecinos", SITIO, YAW)
	if c:
		for mi in c.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).visibility_range_end = 85.0
	_muros()
	var pol := []
	for q in [Vector3(-3.9, 0, -2.7), Vector3(3.9, 0, -2.7), Vector3(3.9, 0, 2.7), Vector3(-3.9, 0, 2.7)]:
		var v := SITIO + _b * (q as Vector3)
		pol.append([v.x, v.z])
	juego.datos["suelos"].append({"lv": "ext", "n": N, "y": S, "ext": true, "lugar": true, "p": pol})
	_d_casa = mundo._puerta("vecinos", "puerta_vecinos", _en(-1.54, S + 0.01, 2.7), YAW, 0.92, "")
	_d_dorm = mundo._puerta("vecinos_dorm", "puerta_vecinos", _en(1.0, S + 0.01, 1.26), YAW + PI / 2, 0.92, "")
	_d_dorm["echado"] = true
	_d_dorm["abre"] = 1.7
	_cocina()
	_dormitorio()
	_fuera()

func _muros() -> void:
	var y := S + 1.31
	var h := 2.62
	var caja := func(x: float, yy: float, z: float, t: Vector3) -> void: juego._caja(_en(x, yy, z), t, _b, true)
	caja.call(0.0, 0.05, 0.0, Vector3(8.1, 0.22, 5.7))
	juego._caja(_en(-1.08, 0.04, 3.55), Vector3(4.15, 0.22, 1.7), _b)
	var a := _en(-1.08, 0, 5.15)
	var b := _en(-1.08, 0, 4.4)
	juego._rampa(Vector2(a.x, a.z), Vector2(b.x, b.z), 3.9, 0.0, 0.15)
	caja.call(0.0, y, -2.7, Vector3(8.0, h, 0.2))
	caja.call(-3.9, y, 0.0, Vector3(0.2, h, 5.6))
	caja.call(3.9, y, 0.0, Vector3(0.2, h, 5.6))
	caja.call((-3.97 - 1.56) * 0.5, y, 2.7, Vector3(2.41, h, 0.2))
	caja.call((3.97 - 0.6) * 0.5, y, 2.7, Vector3(4.57, h, 0.2))
	caja.call(-1.08, S + 2.35, 2.7, Vector3(1.0, 0.54, 0.2))
	caja.call(1.0, y, (-2.7 + 0.35) * 0.5, Vector3(0.13, h, 3.05))
	caja.call(1.0, y, (1.25 + 2.7) * 0.5, Vector3(0.13, h, 1.45))
	caja.call(1.0, S + 2.35, 0.8, Vector3(0.13, 0.54, 0.9))
	caja.call(0.0, S + 2.72, 0.0, Vector3(8.0, 0.2, 5.6))
	caja.call(-4.34, 1.3, 0.1, Vector3(0.7, 2.6, 1.0))
	for x in [-3.0, -1.75, -0.42, 0.85]:
		juego._caja(_en(x, 1.2, 4.36), Vector3(0.12, 2.4, 0.12), _b)
	for x in [-2.38, 0.2]:
		juego._caja(_en(x, 0.62, 4.36), Vector3(1.25, 0.95, 0.09), _b)

func _pon(m: String, x: float, y: float, z: float, yaw := 0.0, alto := 0.0, choque := false, tono := Color(0.5, 0.48, 0.45)) -> Node3D:
	var n := mundo._pon(m, _en(x, S + y, z), YAW + yaw, alto, _s, choque)
	if n and m.begins_with("zarek/kit"):
		_kit(n)
	elif n and not m.begins_with("greywood/hogar"):
		partida.lugares._apagar(n, tono)
	return n

## Las piezas del kit van sin textura: se les pone la de la casa por el nombre de su material.
func _kit(n: Node3D) -> void:
	if n == null or juego.interior == null:
		return
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for i in (mi as MeshInstance3D).mesh.get_surface_count():
			var mm := (mi as MeshInstance3D).mesh.surface_get_material(i)
			var q: Material = juego.interior._mat_kit(mm.resource_name if mm else "")
			(mi as MeshInstance3D).set_surface_override_material(i, q if q else juego.material("madera"))

## Un colchón o una manta de verdad viejos: tela basta, apagada.
static func tela_vieja(n: Node3D, col: Color) -> void:
	if n == null:
		return
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://zarek/texturas/Fabric028/color.jpg")
	m.normal_enabled = true
	m.normal_texture = load("res://zarek/texturas/Fabric028/normal.jpg")
	m.albedo_color = col
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 1.6
	m.roughness = 1.0
	m.metallic_specular = 0.1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = m

func _cocina() -> void:
	_pon("zarek/objetos/s_estufa", -3.35, 0, -0.1, PI / 2, 0.95, true)
	_pon("greywood/hogar/lena", -3.45, 0, -1.0, PI / 2)
	_pon("zarek/objetos/s_fregadero_vic", -2.1, 0, -2.3, PI / 2, 0.9, true)
	_pon("zarek/muebles/painted_wooden_cabinet_02", -0.55, 0, -2.25, 0.0, 2.1, true)
	_pon("zarek/muebles/painted_wooden_cabinet", 0.6, 0, 2.08, -PI / 2, 0.98, true)
	_pon("zarek/objetos/d_radio_capilla", 0.62, 0.98, 2.0, -PI / 2, 0.42)
	_pon("zarek/objetos/d_fotos_familia", 0.58, 0.98, 2.38, -PI / 2 - 0.2, 0.2)
	# la mesa puesta para tres, desde aquella noche
	_pon("zarek/muebles/painted_wooden_table", -2.25, 0, 1.15, 0.0, 0.76, true)
	_pon("zarek/muebles/painted_wooden_chair_01", -2.75, 0, 0.42, 0.1, 0.9, true)
	_pon("zarek/muebles/painted_wooden_chair_01", -1.75, 0, 0.36, -0.2, 0.9, true)
	var ca := _pon("zarek/muebles/painted_wooden_chair_01", -1.15, 0, -0.55, 0.0, 0.9)
	if ca:
		partida.lugares._tumbar(ca, Vector3(PI / 2, YAW + 0.8, 0), _en(-1.0, S + 0.01, -0.9))
	for q in [[-2.75, 0.93], [-1.75, 0.93]]:
		_pon("greywood/hogar/plato_comido", q[0], 0.76, q[1], q[0])
	_pon("zarek/objetos/obj_kerosene_lamp", -2.25, 0.76, 1.35, 0.3, 0.36)
	_pon("greywood/hogar/taza", -1.45, 0.76, 1.3, 0.6)
	_pon("zarek/objetos/s_cazo_cobre", -3.35, 0.95, -0.05, 0.7, 0.16)
	_pon("greywood/hogar/papeles_suelo", -1.0, 0.005, -1.6, 0.8)
	_pon("greywood/hogar/trapo", -1.65, 0.01, -1.95, 0.5)
	_pon("greywood/hogar/calendario", 0.91, 1.45, -0.6, -PI / 2)
	_pon("zarek/objetos/obj_wooden_cuckoo_clock", 0.84, 1.55, -1.5, -PI / 2, 0.5)
	_mece = _pon("zarek/muebles/Rockingchair_01", -0.1, 0, -1.0, -2.2, 0.99, false)
	if _mece:
		_mece_y = _mece.global_position.y
	# la tranca del dormitorio, por fuera
	_tranca = _pon("zarek/kit/tabla_vieja", 0.9, 1.0, 0.8, PI / 2, 0.0, false, Color(0.7, 0.66, 0.6))
	if _tranca:
		_tranca.scale = Vector3(0.72, 1.0, 1.0)
	for z in [0.36, 1.24]:
		var h := mundo._pon("zarek/kit/abrazadera", _en(0.92, S + 0.98, z), YAW, 0.13, _s)
		if h:
			h.rotation = Vector3(0, YAW + PI / 2, 0)
			_kit(h)
	_nota("mora1", "zarek/objetos/obj_old_book", -2.25, 0.765, 0.98, 0.05, "LEER EL CUADERNO")
	_nota("mora2", "zarek/objetos/obj_old_book_2", -2.55, 0.92, -2.2, 0.05, "LEER EL CUADERNO")
	_lata = _pon("greywood/hogar/frasco2", -1.92, 0.9, -2.42, 0.3)
	_cosa("cerillas", "cerillas", -3.05, 0.0, 0.7)
	_cosa("pilas", "pilas", 0.5, 0.98, 1.72)
	_cosa("aceite", "aceite", -1.35, 0.0, -2.35)

func _dormitorio() -> void:
	_pon("zarek/muebles/old_bed_frame", 3.2, 0, -1.55, 0.0, 0.95, true)
	var jn := _pon("zarek/kit/jergon", 3.2, 0.42, -1.5, 0.0)
	if jn:
		jn.scale = Vector3(0.86, 1.0, 0.94)
	tela_vieja(jn, Color(0.32, 0.25, 0.2))
	tela_vieja(_pon("zarek/kit/manta", 3.15, 0.575, -1.15, 0.2), Color(0.2, 0.16, 0.15))
	_pon("zarek/objetos/x_tortura_iron_shackles", 2.95, 0.66, -0.75, 0.4, 0.05)
	_pon("zarek/objetos/s_armario_alto", 1.62, 0, -2.18, 0.0, 2.0, true)
	_pon("zarek/muebles/painted_wooden_nightstand", 2.4, 0, -2.35, 0.0, 0.6, true)
	_pon("zarek/objetos/obj_loshadka_rocking_horse_woode", 1.75, 0, 2.15, 2.6, 0.7, true, Color(0.24, 0.19, 0.15))
	_pon("zarek/objetos/t_mu_polly", 3.45, 0, 2.3, -2.3, 0.5)
	_pon("greywood/hogar/ropa2", 2.3, 0.01, 1.6, 0.9)
	_pon("greywood/hogar/pelo", 2.75, 0.01, -0.3, 0.4)
	juego.historia.escondites.append({"t": "Armario de los Mora", "s": N, "pos": _en(1.62, S, -2.1), "tipo": "armario", "ext": true})
	# por dentro, la puerta arañada y la pared de al lado
	var tex := "res://zarek/terror/aranazos_1.png"
	if ResourceLoader.exists(tex):
		var la := partida.inventos._lamina(load("res://zarek/terror/aranazos_puerta.png"), Vector2(0.7, 0.9), Color(0.5, 0.42, 0.34))
		(_d_dorm["n"] as Node3D).add_child(la)
		la.position = Vector3(0.46, 1.2, 0.031)
		var lb := partida.inventos._lamina(load(tex), Vector2(0.9, 0.9), Color(0.3, 0.24, 0.2))
		_s.add_child(lb)
		lb.global_transform = Transform3D(_b * Basis(Vector3.UP, PI / 2), _en(1.075, S + 1.0, -0.35))
	_nota("mora3", "greywood/hogar/carta_abierta", 2.4, 0.612, -2.3, 0.0, "LEER LA CARTA")
	_nota("mora4", "greywood/hogar/carta_abierta", 3.45, 0.012, 0.75, 0.0, "LEER LA HOJA")
	_cosa("clavos", "clavos", 3.4, 0.0, 1.35)
	_cosa("tela", "tela", 2.35, 0.0, 0.2)
	_cosa("alcohol", "alcohol", 2.0, 0.0, -1.6)

func _fuera() -> void:
	# las tablas que arrancó la ventana al salir, caídas hacia fuera
	for q in [[4.7, -0.3, 0.4], [5.1, 0.25, 1.1], [4.6, 0.6, 2.3]]:
		_kit(mundo._pon("zarek/kit/tabla_vieja", _en(q[0], 0.03, q[1]), YAW + q[2], 0.0, _s))
	partida.lugares._apagar(mundo._pon("zarek/muebles/wooden_crate_02", _en(3.0, 0, 3.4), YAW + 0.2, 0.55, _s, true), Color(0.5, 0.47, 0.44))
	mundo._pon("zarek/muebles/wooden_bucket_01", _en(-3.4, 0, 3.3), 0.4, 0.3, _s)
	partida.lugares._apagar(mundo._pon("zarek/muebles/watering_can_metal_01", _en(1.35, 0, 3.2), 1.4, 0.3, _s), Color(0.5, 0.46, 0.42))
	var bu := mundo.pieza("buzon", BUZON, 1.95)
	if bu:
		for mi in bu.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).visibility_range_end = 45.0
	juego._caja(BUZON + Vector3(0, 0.55, 0), Vector3(0.14, 1.1, 0.14))

func _nota(id: String, m: String, x: float, y: float, z: float, alto: float, txt: String) -> void:
	var n := _pon(m, x, y, z, 0.4, alto)
	_notas_n[id] = {"p": _en(x, S + y + 0.05, z), "txt": txt, "n": n}

func _cosa(id: String, k: String, x: float, y: float, z: float) -> void:
	var n: Node3D = partida.inventos._modelo(k)
	_s.add_child(n)
	var p := _en(x, S + y, z)
	n.global_position = p
	n.rotation.y = x * 5.0
	var c := GwPuertas._caja(n)
	n.global_position.y += p.y - c.position.y
	_cosas.append({"id": id, "k": k, "nodo": n, "p": p + Vector3(0, minf(0.2, c.size.y * 0.5), 0), "sala": N})

# ================================================================================================== lo que se toca
func _pt(id: String, p: Vector3, txt: String, r := 1.9, peso := 0.5) -> Dictionary:
	return {"k": "lugar", "id": "vec_" + id, "p": p, "txt": txt, "r": r, "peso": peso}

func puntos() -> Array:
	var r := []
	var pj: Vector3 = juego.player.global_position
	if pj.distance_to(BUZON) < 4.0:
		r.append(_pt("buzon", BUZON + Vector3(0, 1.1, 0), "MIRAR EL BUZÓN", 2.2, 0.7))
	if pj.distance_to(SITIO) > 9.0:
		return r
	if _d_dorm["echado"]:
		r.append(_pt("tranca", _en(0.88, S + 1.0, 0.8), "QUITAR LA TRANCA", 2.0, 0.4))
	for id in _notas_n:
		r.append(_pt(id, _notas_n[id]["p"], _notas_n[id]["txt"], 1.9, 0.9 if id in hechos else 0.35))
	if not "lata" in hechos:
		r.append(_pt("lata", _en(-1.92, S + 1.0, -2.42), "COMER LAS CONSERVAS", 1.9, 0.45))
	if not "plano" in hechos:
		r.append(_pt("plano", _en(-0.55, S + 1.15, -1.95), "ABRIR EL ARMARIO DE LA COCINA", 1.9, 0.6))
	r.append(_pt("fotos", _en(0.58, S + 1.08, 2.38), "MIRAR LA FOTO", 1.7, 0.5))
	for c in _cosas:
		if not c["id"] in hechos:
			r.append(_pt("cosa_" + c["id"], c["p"], String(GwInventos.PIEZAS[c["k"]]["txt"]), 1.9, 0.4))
	return r

func usar(o: Dictionary) -> void:
	var id := String(o["id"]).trim_prefix("vec_")
	if id.begins_with("cosa_"):
		for c in _cosas:
			if "cosa_" + String(c["id"]) == id:
				var k := String(c["k"])
				var antes := int(partida.inventos.llevo[k])
				partida.inventos._coger(c)
				if int(partida.inventos.llevo[k]) > antes:
					hechos.append(c["id"])
					partida.guardar()
				return
		return
	if juego.evan and id != "tranca":
		juego.evan.mano.toca(o["p"], 1.8)
	match id:
		"buzon":
			juego.aviso("Un buzón oxidado. MORA. Vecinos. El camino sigue entre los árboles.")
			juego.partida.diario.visto_fuera["los vecinos"] = true
		"fotos":
			juego.aviso("Un hombre, una mujer y una niña, delante de esta casa. A ella le han tachado la boca, muchas veces.")
		"lata":
			hechos.append("lata")
			if _lata:
				_lata.visible = false
			partida.salud = minf(100.0, partida.salud + 35.0)
			partida.sangrando = false
			ZarekSonido.en(juego, "traga" if ZarekSonido.hay("traga") else "gw_loza", o["p"], -6.0, 6.0)
			juego.aviso("Melocotón en almíbar. Más viejo que yo, pero cerrado. Está bueno.")
			partida.guardar()
		"plano":
			hechos.append("plano")
			ZarekSonido.en(juego, "armario", o["p"], -6.0, 12.0)
			juego.aviso("Un plano del bosque, a lápiz. Elías apuntó dónde pone el de la máscara las trampas. Siempre en los mismos sitios.")
			get_tree().create_timer(5.0, false).timeout.connect(func(): juego.aviso("Lo he copiado en mi mapa."))
			partida.guardar()
		"tranca":
			_quita_tranca(true)
		_:
			if NOTAS.has(id):
				if not id in hechos:
					hechos.append(id)
				juego.historia.nota_extra(id, NOTAS[id][0], NOTAS[id][1])
				if id in ["mora3", "mora4"] and not "portazo" in hechos:
					hechos.append("portazo")
					_t_portazo = 2.4
				partida.guardar()

func _quita_tranca(suena: bool) -> void:
	if not _d_dorm["echado"]:
		return
	_d_dorm["echado"] = false
	if not "tranca" in hechos:
		hechos.append("tranca")
	if _tranca:
		var q := _en(0.62, S + 0.035, 0.1)
		if suena:
			if juego.evan:
				juego.evan.mano.accion("empujar", 1.3)
			var tw := create_tween()
			tw.tween_property(_tranca, "global_position", _tranca.global_position + _b * Vector3(-0.16, 0.1, 0), 0.35)
			tw.tween_property(_tranca, "global_position", q, 0.32).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tw.parallel().tween_property(_tranca, "rotation", Vector3(0, YAW + PI / 2 + 0.35, 0), 0.32)
			tw.tween_callback(func(): ZarekSonido.en(juego, "tablon", q, 2.0, 22.0, 0.9))
			juego.aviso("Una tranca, puesta por fuera. No era para que no entraran.")
		else:
			_tranca.global_position = q
			_tranca.rotation = Vector3(0, YAW + PI / 2 + 0.35, 0)

func tick(delta: float) -> void:
	_t += delta
	var pl: AetherPlayerFP = juego.player
	if pl.global_position.distance_to(SITIO) > 14.0:
		return
	if _t_portazo > 0.0 and not juego.historia.panel.visible:
		_t_portazo -= delta
		if _t_portazo <= 0.0:
			# el viento cierra la puerta de la calle, y en la cocina algo se ha puesto en marcha
			if _d_casa["abierta"]:
				mundo.abre_puerta(_d_casa, false, true)
			else:
				ZarekSonido.en(juego, "gw_traqueteo" if ZarekSonido.hay("gw_traqueteo") else "crujido", _d_casa["p"], 2.0, 24.0)
			if juego.evan:
				juego.evan.asustar(0.9)
			partida.vibrar(140, 0.8)
			_mece_k = 1.0
	if _mece and _mece_k > 0.001:
		# la mecedora, hasta que la miras un momento
		var c := pl.camera.global_position
		var v := _mece.global_position + Vector3(0, 0.5, 0) - c
		var ve := v.length() < 6.0 and (-pl.camera.global_basis.z).dot(v.normalized()) > 0.82 and partida._a_mano(c, _mece.global_position + Vector3(0, 0.6, 0))
		_t_mira = _t_mira + delta if ve else 0.0
		if _t_mira > 1.1:
			_mece_k = move_toward(_mece_k, 0.0, delta * 2.5)
		var an := sin(_t * 2.6) * 0.13 * _mece_k
		_mece.rotation.x = 0.0
		_mece.basis = Basis(Vector3.UP, YAW - 2.2) * Basis(Vector3.RIGHT, an)
		_mece.global_position.y = _mece_y + absf(an) * 0.05
		if signf(sin(_t * 2.6)) != signf(sin((_t - delta) * 2.6)):
			ZarekSonido.en(juego, "crujido", _mece.global_position, -9.0, 14.0, 1.15)

func estado() -> Dictionary:
	return {"hechos": hechos.duplicate()}

func aplicar(s: Dictionary) -> void:
	hechos = Array(s.get("hechos", []))
	for c in _cosas:
		if c["id"] in hechos and is_instance_valid(c["nodo"]):
			(c["nodo"] as Node3D).visible = false
	if "lata" in hechos and _lata:
		_lata.visible = false
	if "tranca" in hechos:
		_quita_tranca(false)
	for id in hechos:
		if NOTAS.has(id):
			juego.historia.extra_notas[id] = NOTAS[id]
