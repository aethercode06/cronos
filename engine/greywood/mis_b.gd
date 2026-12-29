extends Node3D
class_name GwMisB
## Las misiones de las partes 4, 5 y 6 (misiones.gd): la campanilla, el montaplatos, la cámara de Abel, el cofre de Adela, la ventana de la torre,
## el capó, la bujía, el vapor, los cables, la luz de arriba, la bomba, la chimenea, la mano, las cuerdas de Inés, el derrumbe, las piedras y la antorcha.

const F := GwRelato.F
var ms: GwMisiones
var juego: Node3D
var partida: GwPartida
var re: GwRelato
var _t := 0.0

func construir(m: GwMisiones) -> void:
	ms = m
	juego = m.juego
	partida = m.partida
	re = m.re
	_campanilla()
	_montaplatos()
	_camara()
	_cofre()
	_ventana()
	_capo()
	_bujia()
	_vapor()
	_cables()
	_chimenea()
	_lampara()
	_bomba()
	_cose()
	_antorcha()
	_estelas()
	_cuerdas()
	_derrumbe()

func puntos() -> Array:
	var r := []
	if ms.hecha("antorcha") and _brea > 0 and _t_antorcha <= 0.0 and re.fase >= F.DECIDE and re.fase < F.ARDE:
		if _caldero != Vector3.INF:
			r.append(re._pt("mib_antorcha", _caldero, "ENCENDER LA ANTORCHA (%d)" % _brea, 2.0, 0.6))
	return r

func usar(o: Dictionary) -> bool:
	if String(o["id"]) == "mib_antorcha":
		_prende_antorcha()
		return true
	return false

func estado() -> Dictionary:
	return {"brea": _brea}
func aplicar(s: Dictionary) -> void:
	_brea = int(s.get("brea", 0))

func tick(delta: float) -> void:
	_t += delta
	_ventana_tick(delta)
	_vapor_tick(delta)
	_fuego_tick(delta)
	_lampara_tick(delta)
	_cose_tick(delta)
	_antorcha_tick(delta)
	if ms.hecha("cofre") and not ms._saltadas.has("cofre") and juego.madre.t_proxima > 5.0:
		juego.madre.t_proxima += delta * 0.25        # con su colgante encima, tarda más en decidirse

## Lo que alumbra o arde y no es de la casa: ella no se acerca.
func llama_en(p: Vector3, r: float) -> bool:
	if _t_antorcha > 0.0 and p.distance_to(juego.player.global_position) < 1.8:
		return true
	return _lam.has("on") and absf((_lam["p"] as Vector3).y - p.y) < 1.8 and p.distance_to(_lam["p"]) < r + 1.6

# ================================================================================================== 14 · la campanilla
func _campanilla() -> void:
	var p := Vector3(-3.93, 4.4 + 1.62, 6.85)
	var w := juego.get_world_3d().direct_space_state
	var h := w.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(1.2, 0, 0), p - Vector3(0.6, 0, 0), GwOido.CAPA))
	if not h.is_empty():
		p.x = float(h["position"].x) + 0.004
	ms.pon("campanilla_base", p, PI / 2)
	var c := p + Vector3(0.17, -0.03, 0)
	var ca := ms.pon("campanilla_campana", c, PI / 2)
	_cp = {"c": c, "n": ca}
	ms.lista["campanilla"] = {"n": "La campanilla", "por": "De ahí tira la madre cuando quiere que él suba. El cordón entra en su cuarto.", "de": F.FLASH, "a": F.REVELAR, "da": "La madre ya no puede llamar a Damian desde su cuarto", "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LA CAMPANILLA", "t": "Mira la campanilla del pasillo de arriba", "d": "Junto al cuarto de la madre", "p": c - Vector3(0, 0.05, 0), "sin_mano": true,
			"dice": ["Una campanilla de servicio. El cordón pasa por la pared hasta su cuarto. Con esto lo llama.", "Si la corto, lo nota: el cordón se quedaría flojo. Pero si la envuelvo, tirará… y no sonará."]},
		{"g": 1, "k": "coge", "txt": "COGER LA LANA", "t": "Busca lana gruesa", "d": "Ropero, segunda planta", "sala": "Ropero", "m": "lana"},
		{"g": 1, "k": "coge", "txt": "COGER EL TRAPO", "t": "Busca un trapo", "d": "Dormitorio, segunda planta", "sala": "Dormitorio", "m": "greywood/hogar/trapo"},
		{"g": 2, "k": "hace", "txt": "ENVOLVER LA CAMPANILLA", "t": "Envuelve la campanilla sin que suene", "d": "Junto a su puerta. Ella está al otro lado", "p": c - Vector3(0, 0.05, 0), "abre": _envuelve}],
		"salta": func(): re.hechos["muda"] = true; _lana(1.0)}
var _cp := {}
var _la: MeshInstance3D
func _lana(k: float) -> void:
	var c: Vector3 = _cp["c"]
	var l := []
	for i in int(6 + 114 * k):
		var a := i * 0.52
		var u := i / 120.0
		l.append(c + Vector3(cos(a) * lerpf(0.026, 0.053, u), -0.018 - u * 0.066, sin(a) * lerpf(0.026, 0.053, u)))
	_la = ms.cable(l, 0.0052, "lana", _la)

func _envuelve(fin: Callable) -> void:
	var c: Vector3 = _cp["c"]
	var n: Node3D = _cp["n"]
	var ojo := c + Vector3(0.62, 0.0, 0.12)
	var suena := func():
		ms.son("gw_campanilla_sola", c, 4.0, 40.0)
		n.rotation.z = 0.3
		create_tween().tween_property(n, "rotation:z", 0.0, 0.5).set_trans(Tween.TRANS_ELASTIC)
		juego.damian.llamar(c - Vector3(-0.8, 1.55, 0))
		if juego.ambiente:
			juego.ambiente.callar(4.0)
		juego.aviso("¡No! Ha sonado. Y dentro han dejado de oírse los pasos.")
	ms.cadena([
		{"id": "envuelve", "tipo": "quieto", "meta": 2.6, "asas": func() -> Array: return [[c - Vector3(0, 0.088, 0), Vector3.ZERO]], "ojo": ojo - Vector3(0, 0.16, 0), "mira": c - Vector3(0, 0.08, 0), "txt": "Sujeta el badajo. Que no tiemble la mano", "snd": ""},
		{"id": "envuelve", "tipo": "gira", "meta": 9.0, "maxv": 1.05, "pierde": 1.5, "ojo": ojo, "mira": c - Vector3(0, 0.05, 0), "txt": "Lana alrededor. Despacio: si corres, suena", "snd": "gw_cuerda", "cada": 1.0, "vol": -20.0, "brusco": suena,
			"al": func(k: float): _lana(k)}],
		func():
			_lana(1.0)
			re.hechos["muda"] = true
			ms.dice(["Ya está. Tira cuando quieras.", "Un golpe sordo, como un corazón. No lo va a oír nadie."])
			fin.call(),
		func():
			if not re.hechos.has("muda") and _la:
				_la.queue_free()
				_la = null)

# ================================================================================================== 15 · el montaplatos
var _mo := {}
func _montaplatos() -> void:
	var q := ms.pared_en(["Comedor", "Cocina", "Antecocina", "Pasillo trasero", "Salón"], 0.8, 0.5, 2.2)
	if q.is_empty():
		return
	var sala := String(q[2])
	var p: Vector3 = q[0]
	var yaw := float(q[1])
	var b := Basis(Vector3.UP, yaw)
	ms.pon("montaplatos_mueble", p, yaw)
	var ma := ms.pon("montaplatos_marco", p + b * Vector3(0, 0.9, 0.455), yaw)
	ma.scale = Vector3(1, 1, 0.98)
	var ca := ms.pon("montaplatos_carro", p + b * Vector3(0, -0.6, 0.235), yaw)
	ca.visible = false
	juego._caja(p + b * Vector3(0, 1.2, 0.24), Vector3(0.8, 2.4, 0.48), b)
	var c := p + b * Vector3(0, 1.3, 0.42)
	_mo = {"p": p, "b": b, "ca": ca, "c": c, "yaw": yaw}
	ms.lista["montaplatos"] = {"n": "El montaplatos", "por": "«Repuestos: uno en el montaplatos». Y el montaplatos se ha quedado abajo.", "de": F.LUZ, "a": F.LUZ, "frena": true, "si": func(): return not juego.historia.tiene("fusible de 10") and not partida.acertijos.m("fusibles"), "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR EL MONTAPLATOS", "t": "Busca el fusible de repuesto", "d": sala + ": el montaplatos de la pared", "p": c, "snd": "gw_crujido_casa",
			"dice": ["La cuerda está cortada. El carro se ha quedado abajo del todo. En la etiqueta pone «REPUESTOS».", "Con otra cuerda y un gancho lo puedo pescar desde aquí."]},
		{"g": 1, "k": "coge", "txt": "COGER LA CUERDA DE TENDER", "t": "Busca una cuerda larga", "d": "Lavadero", "sala": "Lavadero", "m": "greywood/hogar/cuerda_rollo"},
		{"g": 1, "k": "coge", "txt": "COGER EL GANCHO", "t": "Busca un gancho de hierro", "d": "Antecocina", "sala": "Antecocina", "m": "garfio", "snd": "impacto_metal"},
		{"g": 2, "k": "hace", "txt": "SUBIR EL MONTAPLATOS", "t": "Sube el montaplatos", "d": sala, "p": c, "abre": _iza},
		{"g": 3, "k": "hace", "txt": "COGER EL FUSIBLE", "t": "Coge el fusible del montaplatos", "d": sala, "p": c, "abre": _saca_fusible}],
		"salta": func(): ca.visible = true; ca.global_position = p + b * Vector3(0, 0.92, 0.235)}

func _iza(fin: Callable) -> void:
	var p: Vector3 = _mo["p"]
	var b: Basis = _mo["b"]
	var c: Vector3 = _mo["c"]
	var ca: Node3D = _mo["ca"]
	var so := [null]
	var ga := ms.pon("garfio", c, _mo["yaw"])
	var polea := p + b * Vector3(0, 1.66, 0.26)
	var g: GwGesto = re.gesto
	var baja := func(y: float, tuya: float):          # del gancho a la polea y de la polea a las manos
		ga.global_position = p + b * Vector3(0, y, 0.24)
		var pu := [ga.global_position + Vector3(0, 0.13, 0), polea + b * Vector3(0, 0.0, -0.03), polea + b * Vector3(0, 0.045, 0.0), polea + b * Vector3(0, 0.03, 0.05)]
		if juego.evan and juego.evan.mano.gesticula and String(g._g.get("id", "")) == "iza" and g._t > 0.4:      # la cuerda pasa por los dos puños
			var m1: Vector3 = juego.evan.mano.puno("Right")
			var m2: Vector3 = juego.evan.mano.puno("Left")
			if m2.y > m1.y:
				var x := m1
				m1 = m2
				m2 = x
			pu.append_array([m1 + (polea - m1).normalized() * 0.05, m1 + (m2 - m1).normalized() * 0.05, m2, m2 + Vector3(0, -0.25, 0), m2 + b * Vector3(0.05, -0.8, -0.05)])
		else:
			pu.append_array([polea + b * Vector3(0, -0.2, 0.2), polea + b * Vector3(0.0, -0.62 - tuya, 0.24)])
		so[0] = ms.cable(pu, 0.0075, "cuerda", so[0])
	baja.call(1.35, 0.0)
	var ojo := p + b * Vector3(0.14, 1.62, 1.3)
	var tiron := {"t": 0.0, "n": 0, "k": 0.0}
	ms.cadena([
		{"id": "cuerda", "tipo": "tira", "dir": Vector2.DOWN, "meta": 1.7, "asas": func() -> Array: return [[polea + b * Vector3(0, -0.33 - clampf(g._ma.y, -0.1, 0.1), 0.212), b * Vector3(0, 1, -0.095)]], "maxv": 0.6, "pierde": 0.6, "ojo": p + b * Vector3(0, 1.85, 0.85), "mira": p + b * Vector3(0, 1.1, 0.25), "txt": "Baja el gancho a tientas. Despacio", "snd": "gw_cuerda", "cada": 0.4, "vol": -14.0,
			"al": func(k: float): baja.call(1.35 - k * 1.7, 0.0),
			"brusco": func(): ms.son("impacto_metal", c - Vector3(0, 1.5, 0), -4.0, 20.0, 0.8); juego.damian.oir(c, 9.0),
			"fin": func():
				ms.son("impacto_metal", c - Vector3(0, 1.5, 0), 0.0, 16.0, 1.2)
				partida.vibrar(80, 0.8)
				ca.visible = true
				ca.global_position = p + b * Vector3(0, -0.92, 0.235)
				juego.aviso("Enganchado. Pesa.")},
		{"id": "iza", "tipo": "tira", "dir": Vector2.DOWN, "meta": 8.0, "tope": 1.5, "ojo": ojo, "mira": p + b * Vector3(0, 1.32, 0.4), "codo_de": {"Left": Vector2(1.3, 0.35), "Right": Vector2(1.3, 0.35)}, "txt": "Tira de la cuerda, mano sobre mano", "snd": "gw_traqueteo", "cada": 0.7, "vol": -8.0, "oye": 10.0,
			"seg": func() -> float: return fmod(g._hecho * 1.5, 2.97), "manos_en": func() -> Array: return [null, null],
			"resiste": func(k: float) -> float:
				var d := get_process_delta_time()
				tiron["t"] = float(tiron["t"]) - d
				# a media subida, alguien tira desde abajo: tres veces
				if int(tiron["n"]) < 3 and k > [0.38, 0.6, 0.8][int(tiron["n"])]:
					tiron["n"] = int(tiron["n"]) + 1
					tiron["t"] = 1.5
					ms.son("gw_cuerda", c, 4.0, 20.0, 0.6)
					partida.vibrar(300, 1.0)
					if juego.evan:
						juego.evan.asustar(0.8 + 0.2 * int(tiron["n"]))
					juego.aviso(["¿Qué…? Algo ha tirado hacia abajo.", "Otra vez. No es el peso. Hay alguien ahí abajo, agarrado al carro.", "¡NO SUELTES!"][int(tiron["n"]) - 1])
				return (1.15 if float(tiron["t"]) > 0.0 else 0.0) * [0.7, 1.0, 1.2, 1.4][partida.dif] + (0.0 if g.apoya else 0.8),
			"al": func(k: float):
				ca.global_position = p + b * Vector3(0, -0.92 + 1.84 * k + (sin(_t * 40.0) * 0.006 if float(tiron["t"]) > 0.0 else 0.0), 0.235)
				baja.call(-0.92 + 1.84 * k + 0.36, 0.1 * sin(g._hecho * 4.0)),
			"deja": func():
				ms.son("impacto_mueble", c - Vector3(0, 1.6, 0), 8.0, 40.0, 0.7)
				juego.damian.oir(c, 24.0)
				juego.aviso("Se ha ido abajo del todo. Lo habrá oído media casa.")}],
		func():
			ca.global_position = p + b * Vector3(0, 0.92, 0.235)
			ms.son("impacto_madera", c, 0.0, 16.0, 0.8)
			ms.dice(["Arriba. La cuerda ha quedado floja. Lo que tiraba ha soltado.", "Hay marcas de dedos en el borde. Recientes."])
			ms.luego(6.0, func(): juego.damian.llamar(p + b * Vector3(0, 0, 1.2)))
			fin.call(),
		func():
			if so[0]:
				(so[0] as Node3D).queue_free()
			ga.queue_free()
			if not ms.paso_hecho("montaplatos", 3) and int(tiron["n"]) < 3:
				ca.visible = false)

func _saca_fusible(fin: Callable) -> void:
	for f in partida.acertijos.fusibles.duplicate():
		if int(f["a"]) == 10:
			partida.acertijos.usar({"id": "fusible", "f": f, "p": _mo["c"]})
	if not juego.historia.tiene("fusible de 10"):
		juego.historia._dar("fusible de 10")
	fin.call()

# ================================================================================================== 16 · la cámara de Abel
func _camara() -> void:
	var c := func() -> Vector3: return re.abel._cam_n.global_position + Vector3(0, 0.07, 0)
	ms.lista["camara"] = {"n": "La cámara de Abel", "por": "Es lo único que la ciega a ella. Pero con la caída se rompió.", "de": F.TORRE, "a": F.TORRE, "frena": true, "si": func(): return re.hechos.has("abel"), "pasos": [
		{"g": 0, "k": "mira", "txt": "COGER LA CÁMARA", "t": "Coge la cámara de Abel", "d": "Junto a él", "p": c, "snd": "gw_clic",
			"dice": ["El objetivo está lleno de sangre seca. Y la bombilla del flash, reventada: la gastó él, jugando.", "Abel llevaba de todo repetido. Su maletín tiene que andar por aquí arriba."]},
		{"g": 1, "k": "coge", "txt": "COGER LA BOMBILLA", "t": "Busca una bombilla de flash", "d": "Buhardilla", "sala": "Buhardilla", "m": "bombilla_flash", "snd": "tintineo"},
		{"g": 1, "k": "coge", "txt": "COGER LA GAMUZA", "t": "Busca un paño limpio", "d": "Archivo, tercera planta", "sala": "Archivo", "m": "greywood/hogar/trapo"},
		{"g": 2, "k": "hace", "txt": "ARREGLAR LA CÁMARA", "t": "Arregla la cámara de Abel", "d": "Junto a él", "p": c, "abre": _arregla}]}

func _arregla(fin: Callable) -> void:
	var n: Node3D = re.abel._cam_n
	var ab: AABB = juego.terror._caja_mundo(n)
	var c := ab.get_center()
	var h := ms.ante(c, 1.0, 0.0) - c
	var arr := Vector3(c.x, ab.end.y, c.z)
	var ojo := c + h * 0.34 + Vector3(0, 0.36, 0)
	var su := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(ab.size.x, ab.size.z) * 0.9
	su.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://zarek/terror/sangre_salpicadura_1.png")
	m.albedo_color = Color(0.4, 0.3, 0.28)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	su.material_override = m
	ms.add_child(su)
	su.global_position = arr + Vector3(0, 0.004, 0)
	var vi := ms.pon("bombilla_flash", arr + Vector3(ab.size.x * 0.25, -0.012, 0), 0.0)
	for mi in vi.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).set_surface_override_material(mini(1, (mi as MeshInstance3D).mesh.get_surface_count() - 1), ms.mat("negro_h"))
	var nu := ms.pon("bombilla_flash", c + h * 0.16 + Vector3(-0.14, -ab.size.y * 0.4, 0), 0.0)
	var enc := vi.global_position
	ms.cadena([
		{"id": "lente", "cara": Vector3.UP, "tipo": "frota", "meta": 8.0, "ojo": ojo, "mira": arr, "txt": "Límpiala en círculos, sin rayarla", "maxv": 2.2, "snd": "cortina", "cada": 1.2, "vol": -22.0, "tono": 1.8, "al": func(k: float): m.albedo_color.a = 1.0 - k},
		{"id": "bombilla", "tipo": "gira", "sentido": -1.0, "meta": 3.0, "ojo": ojo, "mira": enc + Vector3(0, 0.04, 0), "txt": "Desenrosca la bombilla rota", "snd": "gw_clic", "cada": 0.4, "vol": -14.0, "tono": 1.5,
			"al": func(k: float): vi.rotation.y = k * 18.0; vi.global_position.y = enc.y + k * 0.03, "fin": func(): vi.visible = false},
		{"id": "bombilla", "tipo": "arrastra", "meta": 1.0, "radio": 0.02, "ojo": ojo, "mira": c, "txt": "Pon la nueva", "piezas": [{"n": nu, "a": enc + Vector3(0, 0.028, 0)}]},
		{"id": "bombilla", "tipo": "gira", "meta": 3.0, "ojo": ojo, "mira": enc + Vector3(0, 0.04, 0), "txt": "Enróscala, sin apretar de más", "snd": "gw_clic", "cada": 0.4, "vol": -14.0, "tono": 1.6,
			"al": func(k: float): nu.rotation.y = -k * 18.0; nu.global_position.y = enc.y + 0.028 * (1.0 - k)}],
		func():
			juego.aviso("A ver.")
			var ex := [false]
			ms.luego(1.4, func():
				ex[0] = ms.ac.foto_prueba()
				juego.flash_camara()
				ms.son("camara", c, 2.0, 30.0)
				partida.vibrar(60, 0.8))
			ms.luego(3.2, func():
				ms.luego(10.5 if ex[0] else 0.0, func():
					re.abel.usar({"id": "camara", "p": c})
					fin.call())),
		func():
			for x in [su, vi, nu]:
				(x as Node3D).queue_free())

# ================================================================================================== 17 · el cofre de Adela
const DISCOS := [4, 7, 11]
func _cofre() -> void:
	var q := ms.pared("Buhardilla", 0.6, 0.45, 0.6, Vector3(-10.5, 7.9, 1.0))
	if q.is_empty():
		return
	var p: Vector3 = q[0]
	var yaw := float(q[1])
	var b := Basis(Vector3.UP, yaw)
	p += b * Vector3(0, 0, 0.2)
	ms.pon("cofre_adela", p, yaw)
	juego._caja(p + Vector3(0, 0.1, 0), Vector3(0.5, 0.2, 0.32), b)
	var di := []
	for i in 3:
		di.append(ms.pon("disco_cofre", p + b * Vector3(-0.13 + i * 0.13, 0.187, 0), yaw))
	var rel := _pista("greywood/hogar/cartas_correo", "Archivo")
	var cal := _pista("greywood/hogar/calendario", "Antigua habitación de Damian", true)
	var lib := _pista("zarek/objetos/obj_old_book", "Biblioteca")
	ms.lista["cofre"] = {"n": "El cofre de Adela", "por": "Tiene tres discos en la tapa y su nombre grabado: Adela Varne. La madre, antes de ser esto.", "de": F.CUNA, "a": F.PREPARA, "da": "Llevas su colgante: la madre tarda más en venir a por ti", "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR EL COFRE", "t": "Mira el cofre de la buhardilla", "d": "Buhardilla, tercera planta", "p": p + Vector3(0, 0.2, 0),
			"dice": ["«Adela Varne». Es el nombre de la madre. Tres discos con doce marcas cada uno.", "Debajo de cada uno hay una palabra: «La hora», «El mes», «La vuelta». Son cosas suyas. Tienen que estar escritas por la casa."]},
		{"g": 1, "k": "mira", "txt": "LEER LAS CARTAS", "t": "Averigua «la hora»", "d": "Archivo, tercera planta: papeles de la familia", "p": rel, "snd": "gw_papeles",
			"dice": ["Del médico: «El niño nació a las cuatro en punto. No llegó a respirar. Lo siento, señora Varne». Las cuatro.", "No llegó a respirar. Pero Damian…"]},
		{"g": 1, "k": "mira", "txt": "MIRAR EL CALENDARIO", "t": "Averigua «el mes»", "d": "Antigua habitación de Damian, segunda planta", "p": cal, "snd": "pagina",
			"dice": ["Un calendario de hace muchísimos años. Siempre por la misma hoja: julio. El siete."]},
		{"g": 1, "k": "mira", "txt": "LEER EL CUADERNO", "t": "Averigua «la vuelta»", "d": "Biblioteca", "p": lib, "snd": "pagina",
			"dice": ["La letra de ella: «Once vueltas di alrededor de la piedra, y a la once me contestó». Once."]},
		{"g": 2, "k": "hace", "txt": "ABRIR EL COFRE", "t": "Pon los tres discos y abre el cofre", "d": "Buhardilla: la hora, el mes y la vuelta", "p": p + Vector3(0, 0.2, 0), "abre": _discos.bind(p, yaw, di)}]}

## Algo que se lee, pegado a una pared o encima de un mueble de esa sala.
func _pista(m: String, sala: String, colgado := false) -> Vector3:
	if colgado:
		var q := ms.pared(sala, 0.4, 0.2, 1.9)
		if not q.is_empty():
			var p: Vector3 = (q[0] as Vector3) + Vector3(0, 1.5, 0) + Basis(Vector3.UP, float(q[1])) * Vector3(0, 0, 0.012)
			ms.pon(m, p, float(q[1]))
			return p
	var s: Vector3 = partida.armas.sitio(sala)
	if s == Vector3.INF:
		s = Vector3(0, ms.suelo_y(sala), 0)
	ms.pon(m, s, 0.7)
	return s + Vector3(0, 0.05, 0)

func _discos(fin: Callable, p: Vector3, yaw: float, di: Array) -> void:
	var b := Basis(Vector3.UP, yaw)
	var ojo := p + b * Vector3(0, 0.62, 0.3)
	var uno := func(i: int) -> Dictionary:
		var n: Node3D = di[i]
		return {"id": "disco", "tipo": "fija", "meta": 1.0, "pasos": 12, "bien": float(DISCOS[i] % 12) / 12.0, "ojo": ojo + b * Vector3((i - 1) * 0.1, -0.12, -0.08), "mira": n.global_position, "txt": ["«La hora»", "«El mes»", "«La vuelta»"][i] + ": gira hasta su marca y suéltalo", "snd": "gw_clic", "vol": -8.0, "tono": 0.9,
			"disco": func(u: float): n.rotation.y = yaw - u * TAU,
			"fin": func():
				ms.son("gw_clac", p, -2.0, 10.0, 0.9)
				partida.vibrar(70, 0.9)}
	ms.cadena([uno.bind(0), uno.bind(1), uno.bind(2)], func():
		ms.son("tablon", p, -4.0, 14.0, 1.3)
		if juego.ambiente:
			juego.ambiente.callar(12.0)
		juego.historia._dar("colgante de Adela")
		juego.historia.nota_extra("cofre de Adela", "La letra de Adela", "Nació a las cuatro y no respiró.\n\nLas mujeres de mi familia guardamos la piedra desde siempre. No se le pide nada: solo se guarda. Yo le pedí. Di las vueltas con el niño en brazos y le dije: devuélvemelo y te doy lo que quieras.\n\nMe lo devolvió. Abrió los ojos. Tenía hambre.\n\nLo que quería era a mí. Va entrando despacio, como el frío. Hay días en que me miro las manos y no las muevo yo.\n\nSi alguien lee esto: mi hijo no tiene la culpa. Y cuando ya no quede nada mío aquí dentro, haced lo que yo no pude. Luz primero. Fuego después. En la piedra.")
		fin.call())

# ================================================================================================== 18 · la ventana de la torre
var _ve := {}
var _t_golpe := 8.0
func _ventana() -> void:
	var v := {}
	for q in JSON.parse_string(FileAccess.get_file_as_string("res://greywood/ventanas.json")):
		if String(q["sala"]) == "Habitación cerrada de la torre" and float(q["w"]) < 0.8:
			v = q
	if v.is_empty():
		return
	var n := Vector3(float(v["n"][0]), 0, float(v["n"][1]))
	var u := Vector3.UP.cross(n)
	var c := Vector3(v["c"][0], v["c"][1], v["c"][2]) + n * 0.2
	var piv := Node3D.new()
	ms.add_child(piv)
	piv.global_position = c - u * float(v["w"]) * 0.5
	piv.global_basis = Basis(u, Vector3.UP, n)
	var hoja := ms.pon("zarek/kit/contraventana", c, 0.0, piv)
	if hoja:
		var cj := GwPuertas._caja(hoja)
		hoja.scale = Vector3(float(v["w"]) / maxf(0.1, cj.size.x), float(v["h"]) / maxf(0.1, cj.size.y), 1.0)
		hoja.position = Vector3(float(v["w"]) * 0.5 - (cj.position.x + cj.size.x * 0.5) * hoja.scale.x, -(cj.position.y + cj.size.y * 0.5) * hoja.scale.y, 0)
		hoja.rotation = Vector3.ZERO
	_ve = {"c": c, "n": n, "u": u, "piv": piv, "w": float(v["w"])}
	ms.lista["ventana"] = {"n": "La ventana de la torre", "por": "El viento golpea la contraventana. Cada golpe se oye en toda la casa, y él sube a ver.", "de": F.TORRE, "a": F.REVELAR, "da": "La torre en silencio: Damian deja de subir", "si": func(): return re.fase > F.TORRE or re.hechos.has("abel"), "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LA CONTRAVENTANA", "t": "Mira la ventana que golpea", "d": "Torre", "p": c, "snd": "gw_ventana_vieja",
			"dice": ["El pestillo está arrancado. Con este viento no para. Por eso sube él.", "Si la ato bien, se callará. Una cuerda."]},
		{"g": 1, "k": "coge", "txt": "COGER LA CUERDA", "t": "Busca algo para atar la contraventana", "d": "Buhardilla", "sala": "Buhardilla", "m": "zarek/objetos/s_cuerda", "largo": 0.3},
		{"g": 2, "k": "hace", "txt": "ATAR LA CONTRAVENTANA", "t": "Ata la contraventana", "d": "Torre", "p": c, "abre": _ata_ventana}],
		"salta": func(): _abre_v(0.0)}

func _abre_v(k: float) -> void:
	(_ve["piv"] as Node3D).global_basis = Basis(_ve["u"], Vector3.UP, _ve["n"]) * Basis(Vector3.UP, -k * 1.25)

func _ata_ventana(fin: Callable) -> void:
	var c: Vector3 = _ve["c"]
	var n: Vector3 = _ve["n"]
	var ojo := c + n * 0.95 + Vector3(0, 0.1, 0) + (_ve["u"] as Vector3) * 0.15
	_ve["ata"] = true
	var ra := {"v": 0.0}
	# de la última tablilla al clavo del marco, dando vueltas
	var nudo := c + (_ve["u"] as Vector3) * 0.03 + n * 0.05 - Vector3(0, 0.02, 0)
	var lazo := func(t: float) -> Vector3:
		return nudo + (_ve["u"] as Vector3) * cos(t * TAU) * 0.062 + n * sin(t * TAU) * 0.034 + Vector3(0, -0.02 + t * 0.014, 0)
	var g2: GwGesto = re.gesto
	ms.cadena([
		{"id": "canto", "tipo": "tira", "dir": Vector2.UP, "meta": 3.2, "asas": func() -> Array:      # las dos manos en el canto de la hoja, y se va cerrando con él
				var pv: Node3D = _ve["piv"]
				var w := float(_ve["w"])
				var o := pv.global_basis.x.normalized() * (w - 0.012) + n * 0.02
				return [[pv.global_position + o + Vector3(0, -0.02, 0), Vector3.UP], [pv.global_position + o + Vector3(0, -0.2, 0), Vector3.UP]], "ojo": ojo + n * 0.2, "mira": c, "sigue": func() -> Vector3: return (_ve["piv"] as Node3D).global_position + (_ve["piv"] as Node3D).global_basis.x.normalized() * float(_ve["w"]) - Vector3(0, 0.1, 0), "txt": "Ciérrala contra el viento. Aguanta las rachas", "snd": "gw_viento_ventana", "cada": 1.0, "vol": -6.0,
			"resiste": func(k: float) -> float:
				ra["v"] = maxf(0.0, sin(_t * 1.3) + sin(_t * 2.9) * 0.6 - 0.3)
				if float(ra["v"]) > 0.9 and int(_t * 3.0) != int((_t - get_process_delta_time()) * 3.0):
					partida.vibrar(50, 0.7)
				return (0.12 + float(ra["v"]) * 0.75) * [0.7, 1.0, 1.15, 1.3][partida.dif] * (1.0 if re.gesto.apoya else 1.8) * (1.0 - k * 0.3),
			"al": func(k: float): _abre_v(1.0 - k)},
		{"id": "lazada", "delante": true, "tipo": "gira", "meta": 5.0, "ojo": ojo, "mira": nudo, "txt": "Dos vueltas al travesaño y un nudo", "snd": "gw_cuerda", "cada": 0.9, "vol": -10.0,
			"asas": func() -> Array: return [[lazo.call(re.gesto.k * 2.6) + n * 0.02, Vector3.ZERO], [nudo - re.gesto._cam.global_basis.x * 0.12 + n * 0.012 - Vector3(0, 0.03, 0), Vector3.ZERO]],
			"fin": func(): _ve["lista"] = true,
			"al": func(k: float):
				var l := []
				for i in int(6 + k * 62):
					l.append(lazo.call(i / 62.0 * 2.6))
				l.append((l[-1] as Vector3) + n * 0.05 - Vector3(0, 0.03, 0))
				l.append((l[-1] as Vector3) - Vector3(0, 0.16, 0) + n * 0.01)
				_ve["soga"] = ms.cable(l, 0.0055, "cuerda", _ve.get("soga"))}],
		func():
			_abre_v(0.0)
			ms.dice(["Cállate ya.", "Silencio. Ahora, si oigo pasos en la escalera, sé que son suyos."])
			fin.call(),
		func():
			if _ve.get("lista", false):       # atada: ya no se mueve
				_abre_v(0.0)
				return
			_ve.erase("ata")
			if not ms.hecha("ventana") and re.gesto.k < 1.0 and _ve.get("soga"):
				(_ve["soga"] as Node3D).queue_free()
				_ve.erase("soga"))

func _ventana_tick(delta: float) -> void:
	if _ve.is_empty() or _ve.has("ata"):
		return
	if ms.hecha("ventana"):
		if not _ve.has("cerrada"):
			_ve["cerrada"] = true
			_abre_v(0.0)
		return
	if re.fase < F.TORRE or re.fase > F.REVELAR:
		return
	var a := clampf(0.45 + sin(_t * 1.7) * 0.35 + sin(_t * 0.6) * 0.3, 0.0, 1.0)
	_t_golpe -= delta
	if _t_golpe < 0.25:
		a *= clampf(_t_golpe / 0.25, 0.0, 1.0)
	_abre_v(a)
	if _t_golpe <= 0.0:
		_t_golpe = randf_range(16.0, 30.0)
		ms.son("golpe_madera", _ve["c"], 6.0, 45.0, 0.7)
		if randf() < 0.3 and juego.player.global_position.y > 7.0 and re.hechos.has("abel"):
			juego.damian.atraer(GwAbel.TORRE_Q) if juego.damian.planta == "2" else juego.damian.llamar(GwAbel.TORRE_Q)

# ================================================================================================== 19 · el capó
func _capo() -> void:
	var c := func() -> Vector3:
		var pz: Dictionary = re.parte5.capo()
		return juego.coches._centro(pz) + Vector3(0, 0.06, 0) if not pz.is_empty() else Vector3.INF
	var q := re.parte5.sitio_coche()
	ms.lista["capo"] = {"n": "El capó atascado", "por": "La batería está ahí debajo, y el capó, soldado de óxido.", "de": F.BATERIA, "a": F.BATERIA, "frena": true, "calla": true, "si": func(): return not re.hechos.has("bateria_c") and (re.hechos.get("tablas_fuera", false) or juego.player.global_position.x < 5.8 and juego.player.global_position.y < 0.6), "pasos": [
		{"g": 0, "k": "mira", "txt": "ABRIR EL CAPÓ", "t": "Saca la batería del coche lleno de polvo", "d": "Está entre los árboles", "p": c, "r": 2.6, "peso": 0.2, "snd": "impacto_metal",
			"dice": ["No abre. El óxido lo ha pegado. Hay un dedo de rendija y nada más.", "Haría falta una cuña para ensancharla y una barra para hacer palanca. La del gato de algún coche."]},
		{"g": 1, "k": "coge", "txt": "COGER LA BARRA", "t": "Busca una barra de hierro", "d": "Entre la chatarra del camino", "p": q + Vector3(5.2, 0.03, 3.4), "m": "barra_gato", "snd": "impacto_metal"},
		{"g": 1, "k": "coge", "txt": "COGER LA CUÑA Y EL MAZO", "t": "Busca una cuña y con qué clavarla", "d": "Al pie de los árboles, cerca del coche", "p": q + Vector3(-4.4, 0.03, -3.0), "m": "cuna", "snd": "impacto_madera"},
		{"g": 2, "k": "hace", "txt": "FORZAR EL CAPÓ", "t": "Fuerza el capó", "d": "Se va a oír en todo el bosque", "p": c, "r": 2.6, "peso": 0.2, "abre": _fuerza}]}

func _fuerza(fin: Callable) -> void:
	var pz: Dictionary = re.parte5.capo()
	var n: Node3D = pz["nodo"]
	var base: Basis = pz["base"]
	var eje: Vector3 = pz["eje"]
	var ab := (pz["nodo"] as MeshInstance3D).mesh.get_aabb() if pz["nodo"] is MeshInstance3D else AABB(Vector3(-0.6, 0, -0.6), Vector3(1.2, 0.1, 1.2))
	# el canto que se levanta: el lado del capó más lejos de su bisagra
	var lejos := n.global_transform * (ab.position + Vector3(ab.size.x * 0.5, ab.size.y * 0.5, 0.0))
	var otro := n.global_transform * (ab.position + Vector3(ab.size.x * 0.5, ab.size.y * 0.5, ab.size.z))
	if otro.distance_to(n.global_position) > lejos.distance_to(n.global_position):
		lejos = otro
	var d: Vector3 = lejos - juego.coches._centro(pz)
	d.y = 0.0
	d = d.normalized()
	var ojo: Vector3 = lejos + d * 0.75 + Vector3(0, 0.62, 0)
	var ojo_l: Vector3 = lejos + d * 0.66 - Vector3.UP.cross(d) * 0.2 + Vector3(0, 0.86, 0)      # de lado, para ver la barra entera (de frente la tapaban los puños)
	var cu := ms.pon("cuna", lejos + d * 0.16 - Vector3(0, 0.05, 0), atan2(d.x, d.z) + PI / 2)
	cu.scale = Vector3.ONE * 0.6
	var ba := ms.pon("barra_gato", lejos + d * 0.3 + Vector3(0.2, 0.0, 0), atan2(d.x, d.z) + PI / 2)
	ba.visible = false
	var pi := ms.pon("mazo", lejos + d * 0.4, 0.0)
	var bt := Basis(Vector3.UP, atan2(d.x, d.z) + PI / 2)
	var abre := func(k: float): n.transform.basis = Basis(eje, float(pz["abre"]) * k) * base
	var tir := func(i: int) -> Dictionary:
		return {"id": "capo", "tipo": "tira", "dir": Vector2.DOWN, "meta": [1.4, 1.9, 2.4][i], "vuelve": 1.2, "ojo": ojo_l, "mira": lejos + d * 0.12 + d.cross(Vector3.UP) * -0.08 + Vector3(0, 0.06, 0), "txt": ["Haz palanca", "Otra vez. Cruje", "¡Con todo!"][i], "snd": "gw_crujido_casa", "cada": 0.4, "vol": 0.0, "tono": 1.4, "oye": 14.0,
			"resiste": func(k: float) -> float: return 0.12 + k * 0.2,
			"asas": func() -> Array:
				var l := [[ba.to_global(Vector3(-0.27, 0.012, 0)), ba.global_basis.x], [ba.to_global(Vector3(-0.12, 0.012, 0)), ba.global_basis.x]]
				return l if ((l[0][0] as Vector3) - (l[1][0] as Vector3)).dot(re.gesto._cam.global_basis.x) > 0.0 else [l[1], l[0]],
			"al": func(k: float):
				var a := 0.62 - k * 0.6
				var m := d * cos(a) + Vector3.UP * sin(a)          # de la punta a las manos
				var z := (-m).cross(Vector3.UP).normalized()
				# la uña, por debajo del canto del capó (el gancho hacia abajo); al empujar los mangos, sube y lo levanta
				var bb := Basis(-m, -z.cross(-m), -z)
				var u := (i + k) * 0.018
				var can: Vector3 = lejos + d * 0.05 + d.cross(Vector3.UP) * -0.13 - Vector3(0, 0.035 - u * absf(float(pz["abre"])) * 0.9, 0)
				ba.global_transform = Transform3D(bb, can - bb * Vector3(0.362, 0.066, 0))
				abre.call(u),
			"fin": func():
				ms.son("impacto_metal", lejos, 4.0 + i * 2.0, 45.0, 0.8 - i * 0.08)
				partida.vibrar(140, 1.0)
				juego.damian.oir(lejos, 22.0)}
	ms.cadena([
		{"id": "machaca", "tipo": "golpes", "meta": 7.0, "asas": func() -> Array: return [[pi.global_position, pi.global_basis.x]], "ojo": ojo, "mira": lejos + d * 0.2 - Vector3(0, 0.05, 0), "txt": "Mete la cuña a golpes", "snd": "golpe_madera", "oye": 12.0, "al": func(k: float):
				cu.global_position = lejos + d * (0.16 - k * 0.09) - Vector3(0, 0.05 - k * 0.02, 0)
				ms.mazo(pi, cu.global_position + d * 0.165 + Vector3(0, 0.01, 0), -d, d * 0.35 + Vector3(0, 0.45, 0) + Vector3.UP.cross(d) * 0.55, 1.0 - re.gesto._pulso),
			"fin": func():
				ba.visible = true
				pi.visible = false},
		tir.bind(0), tir.bind(1), tir.bind(2)],
		func():
			# acaba delante del motor, donde estaba con la barra: al soltarla ya tiene la batería a la vista (desde un lado la tapaba el capó)
			var pi_: Vector3 = lejos + d * 0.62
			juego.player.global_position = Vector3(pi_.x, juego.player.global_position.y + 0.02, pi_.z)
			juego.player.rotation.y = atan2(d.x, d.z)
			juego.player.head.rotation.x = -0.62
			fin.call()
			juego.coches.mover(pz, true)
			juego.aviso("¡Ya! Y ahí está. Con todos los nidos de ratón del mundo encima."),
		func():
			cu.queue_free()
			ba.queue_free()
			pi.queue_free()
			if not ms.paso_hecho("capo", 3):
				abre.call(0.0))

# ================================================================================================== 20 · la bujía
var _bj: Node3D
func _bujia() -> void:
	var b: Vector3 = re.parte5.gen.to_global(Vector3(-0.2, 0.33, 0.2))
	_bj = ms.pon("bujia", b, 0.0)
	_bj.global_basis = re.parte5.gen.global_basis * Basis(Vector3.RIGHT, PI / 2)
	ms.lista["bujia"] = {"n": "La bujía", "por": "Tose y no arranca. La bujía está negra de carbón.", "de": F.ARRANCA, "a": F.ARRANCA, "frena": true, "calla": true, "si": func(): return re.hechos.has("tose"), "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR EL MOTOR", "t": "Mira por qué no arranca el generador", "d": "Instalaciones", "p": b, "peso": 0.2,
			"dice": ["Huele a gasolina, pero no hay chispa. La bujía.", "Se saca con una llave de tubo. Y se limpia con un cepillo de alambre. Papá lo hacía con el cortacésped."]},
		{"g": 1, "k": "coge", "txt": "COGER LA LLAVE DE TUBO", "t": "Busca una llave de tubo", "d": "Taller de Damian", "sala": "Taller de Damian", "m": "llave_bujia", "snd": "impacto_metal"},
		{"g": 1, "k": "coge", "txt": "COGER EL CEPILLO", "t": "Busca un cepillo de alambre", "d": "Almacén del sótano", "sala": "Almacén", "m": "cepillo_alambre"},
		{"g": 2, "k": "hace", "txt": "LIMPIAR LA BUJÍA", "t": "Saca la bujía, límpiala y vuelve a ponerla", "d": "Instalaciones", "p": b, "peso": 0.2, "abre": _limpia_bujia}]}

func _limpia_bujia(fin: Callable) -> void:
	var g3: Node3D = re.parte5.gen
	var bz := g3.global_basis
	var b := _bj.global_position
	var bas := _bj.global_basis
	var ojo := b + bz * Vector3(0.12, 0.3, 0.55)
	var ll := ms.pon("llave_bujia", b, 0.0)
	var pon_ll := func(k: float, sale: float):
		ll.global_transform = Transform3D(bas * Basis(Vector3.UP, k * 9.0), b + bas * Vector3(0, sale, 0))
		_bj.global_transform = Transform3D(bas * Basis(Vector3.UP, k * 9.0), b + bas * Vector3(0, sale, 0))
	pon_ll.call(0.0, 0.0)
	var ce := ms.pon("cepillo_alambre", b, 0.0)
	ce.visible = false
	var alto := b + bz * Vector3(0.05, 0.16, 0.24)
	ms.cadena([
		{"id": "bujia", "tipo": "gira", "sentido": -1.0, "meta": 5.0, "ojo": ojo, "mira": b, "txt": "Afloja la bujía con la llave", "snd": "gw_clic", "cada": 0.3, "vol": -8.0, "tono": 0.7, "al": func(k: float): pon_ll.call(-k, k * 0.03),
			"asas": func() -> Array: return [[ll.to_global(Vector3(0, 0.1, 0)), Vector3.ZERO]], "gira_en": func() -> Vector3: return bas.y.normalized(),
			"fin": func():
				ll.visible = false
				ce.visible = true},
		{"id": "cepilla", "tipo": "frota", "meta": 12.0, "minv": 0.15, "ojo": alto + bz * Vector3(0.0, 0.12, 0.3), "mira": alto, "txt": "Cepilla el carbón hasta que brille", "snd": "gw_rascar", "cada": 0.35, "vol": -4.0, "tono": 1.6, "oye": 8.0,
			"asas": func() -> Array: return [[ce.to_global(Vector3(-0.055, 0.03, 0)), ce.global_basis.x], [_bj.to_global(Vector3(0, 0.04, 0)), Vector3.ZERO]],
			"al": func(k: float):
				_bj.global_transform = Transform3D(bz * Basis(Vector3.BACK, PI / 2) * Basis(Vector3.UP, k * 7.0), alto - bz * Vector3(0.03, 0.0, 0))
				ce.global_transform = Transform3D(bz * Basis(Vector3.UP, PI + 0.12), alto + bz * Vector3(0.052 + re.gesto._ma.x, 0.007, 0.0))},
		{"id": "bujia", "tipo": "gira", "meta": 5.0, "maxv": 1.25, "pierde": 1.0, "ojo": ojo, "mira": b, "asas": func() -> Array: return [[ll.to_global(Vector3(0, 0.1, 0)), Vector3.ZERO]], "gira_en": func() -> Vector3: return bas.y.normalized(), "txt": "Enróscala con cuidado: si se cruza, a empezar", "snd": "gw_clic", "cada": 0.3, "vol": -8.0, "tono": 0.8,
			"al": func(k: float):
				ce.visible = false
				ll.visible = true
				pon_ll.call(k, (1.0 - k) * 0.03),
			"brusco": func(): juego.aviso("Se ha cruzado la rosca. Atrás un poco. Más despacio.")}],
		func():
			_bj.global_transform = Transform3D(bas, b)
			ms.dice(["Limpia. Ahora sí tiene que saltar la chispa."])
			fin.call(),
		func():
			ll.queue_free()
			ce.queue_free()
			_bj.global_transform = Transform3D(bas, b))

# ================================================================================================== 21 · el vapor
var _va := {}
func _vapor() -> void:
	var l := []
	for x in [["Instalaciones", Vector3(-8.0, -2.6, 8.5)], ["Almacén", Vector3(-8.5, -2.6, -8.5)], ["Pasillo del sótano", Vector3(-3.8, -2.6, 0.5)]]:
		var q := ms.pared(x[0], 0.5, 0.3, 2.2, x[1])
		if q.is_empty():
			continue
		var p: Vector3 = (q[0] as Vector3) + Vector3(0, 1.25, 0)
		var yaw := float(q[1])
		var b := Basis(Vector3.UP, yaw)
		ms.pon("tuberia_valvula", p, yaw)
		var va := ms.pon("valvula", p + b * Vector3(0, 0, 0.17), yaw)
		ms.pon("manometro", p + b * Vector3(0, 0.34, 0.115), yaw)
		var es := MeshInstance3D.new()
		es.mesh = _redondo(0.0595)
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://greywood/misiones/esfera_presion.jpg")
		m.albedo_color = Color(0.75, 0.73, 0.68)
		es.material_override = m
		ms.add_child(es)
		es.global_transform = Transform3D(b, p + b * Vector3(0, 0.34, 0.1325))
		var ag := ms.pon("aguja_mano", p + b * Vector3(0, 0.34, 0.134), yaw)
		l.append({"p": p, "b": b, "va": va, "ag": ag, "sala": x[0]})
	# el escape, delante de la puerta de hierro
	var pu: Vector3 = juego.puertas.centro(juego.puertas.por_id(GwInes.HIERRO))
	var es2 := Vector3(pu.x + 0.95, -2.6 + 1.9, pu.z - 0.25)
	var ch := _chorro(es2, Vector3(-1.0, -0.25, -0.35).normalized())
	var cu := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(1.9, 2.2, 0.3)
	cs.shape = bx
	cs.disabled = true
	cu.collision_layer = 1 << 18
	cu.collision_mask = 0
	cu.add_child(cs)
	ms.add_child(cu)
	cu.global_position = Vector3(pu.x, -1.5, pu.z - 0.75)
	var so := AudioStreamPlayer3D.new()
	so.stream = ZarekSonido.uno("gw_tetera")
	so.unit_size = 3.0
	so.volume_db = 2.0
	so.pitch_scale = 0.7
	ms.add_child(so)
	so.global_position = es2
	_va = {"l": l, "ch": ch, "cs": cs, "so": so, "p": es2}
	var pasos := [{"g": 0, "k": "mira", "txt": "MIRAR EL ESCAPE", "t": "Entra por la puerta de hierro", "d": "La radio de Inés suena dentro", "p": Vector3(pu.x + 0.2, -1.2, pu.z - 0.8), "r": 2.7, "sin_mano": true,
			"dice": ["¡Quema! El generador ha puesto en marcha la caldera, y una tubería ha reventado justo delante de la puerta.", "Tiene que haber llaves de paso. Sigo los tubos: hay tres.", "Está hirviendo todo. Necesito guantes."]},
		{"g": 1, "k": "coge", "txt": "COGER LOS GUANTES", "t": "Busca unos guantes", "d": "Taller de Damian", "sala": "Taller de Damian", "m": "guantes"}]
	for i in l.size():
		pasos.append({"g": 2, "k": "hace", "txt": "CERRAR LA VÁLVULA", "t": "Cierra las válvulas del vapor", "d": String(l[i]["sala"]), "p": (l[i]["p"] as Vector3) + (l[i]["b"] as Basis) * Vector3(0, 0.05, 0.2), "abre": _cierra_valvula.bind(i)})
	ms.lista["vapor"] = {"n": "El vapor", "por": "Un chorro de vapor corta el paso a la puerta de hierro.", "de": F.JUEGA, "a": F.JUEGA, "frena": true, "pasos": pasos, "fin": func():
			_va["ya"] = true
			ms.dice(["El silbido se apaga. Se puede pasar.", "Y ahora que no silba… se oye andar a alguien."]), "salta": func(): _va["ya"] = true}

func _chorro(p: Vector3, d: Vector3) -> CPUParticles3D:
	var v := CPUParticles3D.new()
	v.amount = 46
	v.lifetime = 0.9
	v.direction = d
	v.spread = 11.0
	v.gravity = Vector3(0, 1.2, 0)
	v.initial_velocity_min = 2.2
	v.initial_velocity_max = 3.2
	v.scale_amount_min = 0.5
	v.scale_amount_max = 1.6
	var cu := Curve.new()
	cu.add_point(Vector2(0, 0.25))
	cu.add_point(Vector2(1, 1.0))
	v.scale_amount_curve = cu
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.6, 0.62, 0.62, 0.34), Color(0.55, 0.57, 0.57, 0.16), Color(0.5, 0.5, 0.5, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	v.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = load("res://greywood/texturas/ruido.png") if not ResourceLoader.exists("res://zarek/texturas/humo.png") else load("res://zarek/texturas/humo.png")
	var gt := GradientTexture2D.new()
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	var gg := Gradient.new()
	gg.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	gt.gradient = gg
	m.albedo_texture = gt
	m.disable_receive_shadows = true
	q.material = m
	v.mesh = q
	v.emitting = false
	v.visible = false
	ms.add_child(v)
	v.global_position = p
	return v

## Un disco de cara a +Z, con la imagen entera.
func _redondo(r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 36:
		for a in [-1.0, float(i), float(i + 1)]:
			var q := Vector2.ZERO if a < 0.0 else Vector2(sin(a / 36.0 * TAU), cos(a / 36.0 * TAU))
			st.set_normal(Vector3.BACK)
			st.set_tangent(Plane(Vector3.RIGHT, 1.0))
			st.set_uv(Vector2(0.5 + q.x * 0.5, 0.5 - q.y * 0.5))
			st.add_vertex(Vector3(q.x * r, q.y * r, 0))
	return st.commit()

func _cierra_valvula(fin: Callable, i: int) -> void:
	var q: Dictionary = _va["l"][i]
	var p: Vector3 = q["p"]
	var b: Basis = q["b"]
	var va: Node3D = q["va"]
	var ag: Node3D = q["ag"]
	var g: GwGesto = re.gesto
	var vu := [0.0]
	var pl: AetherPlayerFP = juego.player
	re.gesto.abrir({"id": "valvula", "tipo": "aguja", "meta": [3.5, 4.5, 5.5][mini(i, 2)] * [0.8, 1.0, 1.15, 1.3][partida.dif], "val": 0.93, "sube": 0.085 + i * 0.025, "da": 0.2, "zona": Vector2(0.46, 0.66), "ojo": p + b * Vector3(0.0, 0.26, 0.85), "mira": p + b * Vector3(0, 0.15, 0.1), "txt": "Cierra hasta el verde y mantén la aguja ahí",
		"asas": func() -> Array:
			var a: float = fmod(vu[0], 1.7) - 0.85
			return [[va.global_position + b * (Vector3(cos(a), -sin(a), 0) * 0.115), b * Vector3(-sin(a), -cos(a), 0)]],
		"aguja": func(v: float):
			if g.apoya and g._pide.length() > 0.0005:
				vu[0] = float(vu[0]) + get_process_delta_time() * 2.6
			va.global_transform = Transform3D(b * Basis(Vector3.BACK, -float(vu[0])), va.global_position)
			ag.global_transform = Transform3D(b * Basis(Vector3.BACK, -(-0.75 + 1.5 * v) * PI + sin(_t * 31.0) * 0.02 * v), ag.global_position)
			if v > 0.85 and int(_t * 5.0) != int((_t - get_process_delta_time()) * 5.0):
				partida.vibrar(20, 0.5),
		"revienta": func():
			ms.son("gw_tetera", p, 6.0, 30.0, 1.3)
			partida.danar(7.0, "casa")
			pl.shake(1.5)
			juego.damian.oir(p, 16.0)
			juego.aviso("¡Ah! Demasiada presión. Gira más, antes de que llegue al rojo."),
		"fin": func():
			ms.son("gw_clac", p, 2.0, 16.0, 0.6)
			ms.son("gw_tuberia", p, 0.0, 20.0)
			fin.call()
			if not ms.hecha("vapor"):
				juego.aviso("Una menos. El silbido ha bajado un tono.")})

func _vapor_tick(_d: float) -> void:
	if _va.is_empty():
		return
	var on: bool = re.fase == F.JUEGA and not _va.has("ya") and juego.historia.marcas.get("corriente", false)
	var ch: CPUParticles3D = _va["ch"]
	if ch.emitting != on:
		ch.emitting = on
		ch.visible = on
		(_va["cs"] as CollisionShape3D).disabled = not on
		if on:
			(_va["so"] as AudioStreamPlayer3D).play()
		else:
			(_va["so"] as AudioStreamPlayer3D).stop()
	if on:
		var so: AudioStreamPlayer3D = _va["so"]
		if not so.playing:
			so.play()
		var p: Vector3 = juego.player.global_position
		if p.y < -1.5 and p.distance_to(Vector3((_va["p"] as Vector3).x - 0.9, p.y, (_va["p"] as Vector3).z - 0.35)) < 0.75:
			partida.danar(5.0, "casa")

# ================================================================================================== 22 · los cables de la puerta
var _cb := {}
const COLORES := ["rojo_v", "azul_v", "ama_v", "verde_v"]
const VA_A := [2, 0, 3, 1]            # a qué borne de la derecha va cada uno
func _cables() -> void:
	var pu: Vector3 = juego.puertas.centro(juego.puertas.por_id(GwInes.HIERRO))
	var q := ms.pared("Pasillo del sótano", 0.5, 0.25, 2.0, Vector3(pu.x - 1.4, -2.6, pu.z))
	if q.is_empty():
		return
	var p: Vector3 = (q[0] as Vector3) + Vector3(0, 1.42, 0)
	var yaw := float(q[1])
	var b := Basis(Vector3.UP, yaw)
	ms.pon("caja_cables", p, yaw)
	var pal := ms.pon("palanca_corte", p + b * Vector3(0.32, 0, 0.0), yaw)
	pal.rotation.x = -0.6
	_cb = {"p": p, "b": b, "h": [], "pal": pal}
	for i in 4:
		var a := p + b * Vector3(-0.115, 0.12 - 0.08 * i, 0.042)
		_cb["h"].append(ms.cable(ms.comba(a, a + b * Vector3(0.05 + 0.012 * i, -0.05, 0.05), 0.02, 6), 0.0042, COLORES[i]))
	ms.lista["cables"] = {"n": "La cerradura eléctrica", "por": "Hay corriente, pero alguien arrancó los cables del cerrojo de la puerta de hierro.", "de": F.JUEGA, "a": F.JUEGA, "frena": true, "si": func(): return ms.hecha("vapor"), "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LA CAJA", "t": "Mira la caja de la puerta de hierro", "d": "En la pared, junto a la puerta", "p": p + b * Vector3(0, 0, 0.1), "snd": "zumbido",
			"dice": ["Cuatro cables sueltos y cuatro bornes sin marcar. Si los junto mal, salta la chispa.", "El que montó esto tuvo que dejar un esquema. Y no pienso tocarlo sin cinta."]},
		{"g": 1, "k": "coge", "txt": "COGER EL ESQUEMA", "t": "Busca el esquema de la cerradura", "d": "Instalaciones", "sala": "Instalaciones", "m": "greywood/hogar/carta_abierta", "snd": "pagina", "al": _esquema},
		{"g": 1, "k": "coge", "txt": "COGER LA CINTA", "t": "Busca cinta aislante", "d": "Almacén del sótano", "sala": "Almacén", "m": "cinta_aislante"},
		{"g": 2, "k": "hace", "txt": "CONECTAR LOS CABLES", "t": "Conecta los cables como en el esquema", "d": "Está en tus notas", "p": p + b * Vector3(0, 0, 0.1), "abre": _conecta_cables},
		{"g": 3, "k": "hace", "txt": "BAJAR LA PALANCA", "t": "Baja la palanca del cerrojo", "d": "Junto a la caja", "p": p + b * Vector3(0.32, 0, 0.15), "abre": _baja_palanca}],
		"salta": _libre}

func _esquema() -> void:
	juego.historia.nota_extra("esquema del cerrojo", "Un esquema a lápiz", "Cerrojo de la sala de contención. Cuatro bornes, contados de arriba abajo:\n\nROJO  ·  al tercero\nAZUL  ·  al primero\nAMARILLO  ·  al cuarto\nVERDE  ·  al segundo\n\n(Que el chico no toque esto. Ya se ha quemado dos veces.)")

func _libre() -> void:
	var d: Dictionary = juego.puertas.por_id(GwInes.HIERRO)
	d.erase("mis")
	d["atrancada"] = false

func _conecta_cables(fin: Callable) -> void:
	var p: Vector3 = _cb["p"]
	var b: Basis = _cb["b"]
	var de := []
	var der := []
	for i in 4:
		de.append(p + b * Vector3(-0.115, 0.12 - 0.08 * i, 0.042))
		der.append(p + b * Vector3(0.115, 0.12 - 0.08 * i, 0.048))
	var l := []
	for i in 4:
		var n := Node3D.new()
		ms.add_child(n)
		n.global_position = de[i] + b * Vector3(0.05 + 0.012 * i, -0.05, 0.05)
		l.append({"n": n, "a": der[VA_A[i]], "mal": range(4).filter(func(k): return k != VA_A[i]).map(func(k): return der[k])})
	var pinta := func(i: int, q: Vector3):
		ms.cable(ms.comba(de[i], q, clampf(de[i].distance_to(q) * 0.22, 0.02, 0.06), 10), 0.0042, "", _cb["h"][i])
	re.gesto.abrir({"id": "cables", "tipo": "arrastra", "meta": 4.0, "radio": 0.026, "tino": 0.12, "sin_pista": true, "ojo": p + b * Vector3(0.0, 0.06, 0.62), "mira": p, "txt": "Cada cable a su borne: lo dice el esquema de tus notas", "piezas": l,
		"mueve": func(i: int, n: Node3D): pinta.call(i, n.global_position),
		"puesta": func(i: int):
			pinta.call(i, der[VA_A[i]])
			ms.son("gw_clic", p, -2.0, 8.0, 1.2),
		"mal": func(i: int):
			pinta.call(i, l[i]["o"])
			ms.son("gw_tension", p, 2.0, 26.0, 1.5)
			_chispa(l[i]["o"])
			partida.danar([4.0, 7.0, 9.0, 11.0][partida.dif], "casa")
			juego.damian.oir(p, 14.0)
			juego.interior.parpadear("Pasillo del sótano", 1.2),
		"fin": func():
			juego.aviso("Los cuatro. Zumba. Ahora, la palanca.")
			fin.call(),
		"deja": func():
			for i in 4:
				if not ms.paso_hecho("cables", 3):
					pinta.call(i, l[i]["o"])
				(l[i]["n"] as Node3D).queue_free()})

func _chispa(p: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(0.7, 0.85, 1.0)
	l.omni_range = 4.0
	l.light_energy = 4.0 * juego.destellos()
	ms.add_child(l)
	l.global_position = p
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.25)
	tw.tween_callback(l.queue_free)

func _baja_palanca(fin: Callable) -> void:
	var p: Vector3 = (_cb["p"] as Vector3) + (_cb["b"] as Basis) * Vector3(0.32, 0, 0.0)
	var b: Basis = _cb["b"]
	var pal: Node3D = _cb["pal"]
	re.gesto.abrir({"id": "valvula", "tipo": "tira", "dir": Vector2.DOWN, "meta": 1.1, "vuelve": 1.4, "resiste": func(k: float) -> float: return 0.2 + k * 0.35, "ojo": p + b * Vector3(-0.15, 0.2, 0.7), "mira": p + b * Vector3(0, 0, 0.1), "txt": "Está dura. Bájala de golpe", "snd": "gw_crujido_casa", "cada": 0.3, "tono": 1.6,
		"asas": func() -> Array: return [[pal.to_global(Vector3(0, 0, 0.155)), pal.global_basis.x]],
		"al": func(k: float): pal.rotation.x = -0.6 + 1.2 * k,
		"fin": func():
			ms.son("gw_clac", p, 6.0, 30.0, 0.5)
			partida.vibrar(160, 1.0)
			_libre()
			juego.aviso("El cerrojo ha saltado. Está abierta.")
			fin.call(),
		"deja": func(): pal.rotation.x = -0.6})

# ================================================================================================== 23 · la chimenea
var _ch := {}
func _chimenea() -> void:
	var h := Vector3(-12.62, 0.84, 4.6)
	var e := {}
	for l in juego.interior.luces:
		if not l["elec"] and String(l["sala"]) == "Salón" and String(l["tipo"]) == "fuego":
			e = l
	var llamas: Array = juego.find_children("*fuego_hogar*", "Node3D", true, false).filter(func(n): return (n as Node3D).global_position.distance_to(h) < 1.0)
	_ch = {"e": e, "p": h, "ll": llamas}
	var c := h + Vector3(0.35, 0.3, 0)
	var ma := ms.pon("manilla_tiro", h + Vector3(0.12, 1.0, 0.0), PI / 2)
	_ch["ma"] = ma
	# el fondo del hogar, negro de hollín (se veía el papel de la pared)
	var w := juego.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(h + Vector3(0.9, 0.35, 0), h + Vector3(-1.2, 0.35, 0), GwOido.CAPA))
	var xf: float = (w["position"] as Vector3).x + 0.012 if not w.is_empty() else h.x - 0.28
	for q in [[Vector3(0.02, 1.0, 1.0), Vector3(xf, h.y + 0.45, h.z)]]:
		var mi := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = q[0]
		mi.mesh = bx
		mi.material_override = ms.mat("hollin")
		ms.add_child(mi)
		mi.global_position = q[1]
	ms.lista["chimenea"] = {"n": "El fuego del salón", "por": "Se ha apagado. Y a la madre lo único que la para es una llama.", "de": F.INES, "a": F.PREPARA, "da": "El salón, a salvo de la madre mientras arda", "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LA CHIMENEA", "t": "Mira la chimenea del salón", "d": "Salón", "p": c, "sin_mano": true,
			"dice": ["Fría. Alguien ha echado agua dentro. Ella, seguro: es lista.", "Con este fuego dado, en el salón no entraría. Leña seca, papel, y que tire."]},
		{"g": 1, "k": "coge", "txt": "COGER EL LEÑO", "t": "Busca leña seca", "d": "Antecocina", "sala": "Antecocina", "m": "leno", "snd": "impacto_madera"},
		{"g": 1, "k": "coge", "txt": "COGER EL LEÑO", "t": "Busca leña seca", "d": "Biblioteca", "sala": "Biblioteca", "m": "leno", "snd": "impacto_madera"},
		{"g": 1, "k": "coge", "txt": "COGER LOS PERIÓDICOS", "t": "Busca papel para prender", "d": "Oficina del padre", "sala": "Oficina del padre", "m": "greywood/hogar/periodicos", "snd": "gw_papeles"},
		{"g": 2, "k": "hace", "txt": "ENCENDER LA CHIMENEA", "t": "Enciende la chimenea", "d": "Salón", "p": c, "r": 2.6, "abre": _enciende}],
		"salta": func(): _ch["viva"] = true}

func _enciende(fin: Callable) -> void:
	var h: Vector3 = _ch["p"]
	var ma: Node3D = _ch["ma"]
	var c := h + Vector3(0.1, 0.12, 0)
	var ojo := h + Vector3(1.4, 1.0, 0.0)
	var le := []
	var pi := []
	for i in 3:
		var n := ms.pon("leno" if i < 2 else "papel_arrugado", h + Vector3(0.52, 0.0, -0.4 + i * 0.4), PI / 2 + i * 0.2)
		le.append(n)
		pi.append({"n": n, "a": h + [Vector3(-0.03, 0.2, -0.05), Vector3(0.03, 0.25, 0.05), Vector3(0.0, 0.2, 0.0)][i], "peso": 8.0, "toca": Vector3(0, 0.09 if i < 2 else 0.07, 0)})
	var lu := OmniLight3D.new()
	lu.light_color = Color(1.0, 0.5, 0.18)
	lu.omni_range = 3.0
	lu.light_energy = 0.0
	ms.add_child(lu)
	lu.global_position = c + Vector3(0.42, 0.35, 0)
	var fu := []
	for i in 3:                            # las llamas que van prendiendo en el papel
		var f := llama_chica([1.2, 1.7, 1.4][i])
		ms.add_child(f)
		f.global_position = h + Vector3(0.06, 0.24, -0.09 + i * 0.09)
		f.emitting = false
		fu.append(f)
	var m0 := ma.global_position
	ms.cadena([
		{"id": "tirador", "tipo": "tira", "dir": Vector2.DOWN, "meta": 1.5, "asas": func() -> Array: return [[ma.to_global(Vector3(0, -0.073, 0.012)), ma.global_basis.x]], "vuelve": 0.8, "resiste": func(_k: float) -> float: return 0.22, "ojo": h + Vector3(0.95, 1.05, 0.1), "mira": m0, "txt": "Abre el tiro. Está agarrotado", "snd": "gw_crujido_casa", "cada": 0.4, "tono": 1.5, "oye": 9.0,
			"al": func(k: float): ma.global_position = m0 - Vector3(0, 0.07 * k, 0),
			"fin": func():
				ms.son("impacto_tela", h, 4.0, 16.0, 0.7)
				partida.vibrar(160, 0.9)
				if juego.evan:
					juego.evan.asustar(0.9)
				juego.aviso("Ha caído algo por el tiro. Un pájaro. Una docena de pájaros. Llevan ahí años.")},
		{"id": "mapa", "tipo": "arrastra", "meta": 3.0, "radio": 0.08, "ojo": ojo, "mira": h + Vector3(0.34, 0, 0), "cara": Vector3.UP, "txt": "Coloca la leña, y el papel delante", "piezas": pi, "puesta": func(_i: int): ms.son("impacto_madera", h, -4.0, 10.0, 0.9)},
		{"id": "hog1", "tipo": "tira", "dir": Vector2.RIGHT, "meta": 0.5, "tope": 5.0, "vuelve": 2.0, "ojo": h + Vector3(0.95, 0.6, 0.1), "mira": c + Vector3(0.1, 0.1, 0), "txt": "La cerilla", "snd": "cerilla", "cada": 0.25, "al": func(k: float): lu.light_energy = k * 0.2},
		{"id": "sopla", "tipo": "quieto", "meta": 6.0, "ojo": h + Vector3(0.8, 0.45, 0.1), "mira": c + Vector3(0, 0.08, 0), "txt": "Sopla despacio. Que no se ahogue", "snd": "aliento", "al": func(k: float):
				lu.light_energy = 0.2 + k * 1.0 + sin(_t * 17.0) * 0.12 * k
				for i in 3:
					(fu[i] as CPUParticles3D).emitting = k > [0.02, 0.3, 0.6][i]}],
		func():
			_ch["viva"] = true
			ms.son("gw_fuego", h, 4.0, 20.0)
			ms.dice(["Prende. Míralo. Prende.", "Aquí no entra. Mientras arda, aquí se puede respirar."])
			fin.call(),
		func():
			lu.queue_free()
			for f in fu:
				(f as Node3D).queue_free()
			for n in le:
				(n as Node3D).queue_free()
			ma.global_position = m0)

func _fuego_tick(_d: float) -> void:
	if _ch.is_empty() or (_ch["e"] as Dictionary).is_empty():
		return
	var off: bool = re.fase >= F.INES and not _ch.has("viva") and not ms._saltadas.has("chimenea")
	var e: Dictionary = _ch["e"]
	if bool(e.get("apagada", false)) != off:
		e["apagada"] = off
		juego.interior.aplicar_estado()
		for n in _ch["ll"]:
			for mi in (n as Node3D).find_children("*", "MeshInstance3D", true, false):
				var g := mi as MeshInstance3D
				for i in g.mesh.get_surface_count():
					var mm := g.get_active_material(i)
					if mm is ShaderMaterial and (mm as ShaderMaterial).get_shader_parameter("emision") is Color:
						var em: Color = (mm as ShaderMaterial).get_meta("em0", (mm as ShaderMaterial).get_shader_parameter("emision"))
						if maxf(em.r, em.g) > 0.0:
							mm = mm.duplicate()
							mm.set_meta("em0", em)
							(mm as ShaderMaterial).set_shader_parameter("emision", Color(0, 0, 0) if off else em)
							if not mm.has_meta("col0"):
								mm.set_meta("col0", (mm as ShaderMaterial).get_shader_parameter("color"))
							(mm as ShaderMaterial).set_shader_parameter("color", Color(0.06, 0.055, 0.05) if off else mm.get_meta("col0"))
							g.set_surface_override_material(i, mm)
							if g.material_override:
								g.material_override = mm
					elif mm is BaseMaterial3D and (mm as BaseMaterial3D).emission_enabled:
						mm = mm.duplicate()
						(mm as BaseMaterial3D).emission_energy_multiplier = 0.0 if off else 1.5
						g.set_surface_override_material(i, mm)

# ================================================================================================== 24 · la luz de arriba
var _lam := {}
func _lampara() -> void:
	var q := ms.pared("Pasillo de la segunda planta", 0.45, 0.45, 1.8, Vector3(2.6, 4.4, 4.5))
	if q.is_empty():
		return
	var p: Vector3 = (q[0] as Vector3) + Basis(Vector3.UP, float(q[1])) * Vector3(0, 0, 0.24)
	var pie := ms.pon("zarek/kit/lampara_pie", p, float(q[1]))
	var pan := _parte(pie, ["pantalla", "tela", "baquelita"], true)
	var rota := _parte(pie, ["bombilla"], true)
	ms.add_child(pan)
	pan.global_transform = Transform3D(Basis(Vector3.UP, float(q[1]) + 0.5) * Basis(Vector3.BACK, 1.83), p + Basis(Vector3.UP, float(q[1])) * Vector3(0.45, 0.235, 0.1)) * Transform3D(Basis(), Vector3(0, -1.54, 0))
	ms.add_child(rota)
	rota.global_transform = Transform3D(Basis().scaled(Vector3(1.0, 0.42, 1.0)), p + Vector3(0, 1.455 * 0.58, 0))
	(rota as MeshInstance3D).material_override = ms.mat("vidrio_c")
	juego._caja(p + Vector3(0, 0.8, 0), Vector3(0.24, 1.6, 0.24))
	var bo := p + Vector3(0, 1.46, 0)
	_lam = {"rota": rota, "p": p, "bo": bo, "b": Basis(Vector3.UP, float(q[1]))}
	var sal := Vector3(-9.2, -2.0, 2.6)
	ms.lista["lampara"] = {"n": "Una luz arriba", "por": "Solo hay corriente en el sótano. Con cable suficiente, la subo hasta el pasillo: un sitio donde ella no pise.", "de": F.HUYE, "a": F.PREPARA, "da": "El pasillo de arriba, con luz: la madre no se acerca a esa lámpara", "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LA LÁMPARA", "t": "Mira la lámpara del pasillo de arriba", "d": "Segunda planta", "p": bo - Vector3(0, 0.2, 0), "snd": "interruptor",
			"dice": ["Sin corriente y con la bombilla reventada. Pero la lámpara está bien.", "El generador está justo debajo, tres plantas más abajo. Con un cable largo por el hueco de la escalera…"]},
		{"g": 1, "k": "coge", "txt": "COGER LA BOMBILLA", "t": "Busca una bombilla entera", "d": "Dormitorio de invitados", "sala": "Dormitorio de invitados", "m": "zarek/objetos/e_bombilla_edison", "largo": 0.12, "snd": "tintineo"},
		{"g": 1, "k": "coge", "txt": "COGER EL ROLLO DE CABLE", "t": "Busca un rollo de cable", "d": "Almacén del sótano", "sala": "Almacén", "m": "cable_rollo"},
		{"g": 2, "k": "hace", "txt": "ENCHUFAR EL CABLE", "t": "Enchufa el cable al generador", "d": "Instalaciones", "p": re.parte5.gen.to_global(Vector3(0.22, 0.33, 0.25)), "abre": _enchufa},
		{"g": 3, "k": "hace", "txt": "PONER LA BOMBILLA", "t": "Lleva el cable arriba y pon la bombilla", "d": "Pasillo de la segunda planta", "p": bo - Vector3(0, 0.2, 0), "abre": _bombilla}],
		"salta": func(): _da_luz()}

func _enchufa(fin: Callable) -> void:
	var g3: Node3D = re.parte5.gen
	var a := g3.to_global(Vector3(0.225, 0.35, 0.225))
	var b := g3.global_basis
	var n := Node3D.new()
	ms.add_child(n)
	n.global_position = a + b * Vector3(0.2, -0.12, 0.2)
	var ro := g3.global_position + b * Vector3(0.75, 0.05, 0.5)
	var ca := ms.cable(ms.comba(ro, n.global_position, 0.05, 10), 0.005, "negro_h")
	re.gesto.abrir({"id": "cables", "tipo": "arrastra", "meta": 1.0, "radio": 0.03, "ojo": a + b * Vector3(0.0, 0.35, 0.7), "mira": a, "txt": "Los dos cabos, al enchufe. Con el motor en marcha",
		"piezas": [{"n": n, "a": a}], "mueve": func(_i: int, x: Node3D): ms.cable(ms.comba(ro, x.global_position, 0.05, 10), 0.005, "", ca),
		"puesta": func(_i: int):
			_chispa(a)
			ms.son("gw_tension", a, -4.0, 12.0, 1.6),
		"fin": func():
			juego.aviso("Hay corriente en el cable. Ahora, desenrollarlo escaleras arriba. Sin tropezar y sin cruzarme con nadie.")
			fin.call(),
		"deja": func(): n.queue_free()})

func _bombilla(fin: Callable) -> void:
	var bo: Vector3 = _lam["bo"]
	var ojo := bo + (_lam["b"] as Basis) * Vector3(0.05, 0.2, 0.52)
	var rota: Node3D = _lam["rota"]
	var r0 := rota.global_position
	var n := ms.pon("zarek/objetos/e_bombilla_edison", bo + Vector3(0, 0.1, 0), 0.0)
	var cj := GwPuertas._caja(n)
	n.scale *= 0.12 / maxf(cj.size.x, maxf(cj.size.y, cj.size.z))
	cj = GwPuertas._caja(n)
	var pie := Vector3(cj.get_center().x, cj.position.y + 0.012, cj.get_center().z) * n.scale      # del origen a la rosca
	n.visible = false
	ms.cadena([
		{"id": "bombilla", "tipo": "gira", "sentido": -1.0, "meta": 4.0, "maxv": 1.5, "pierde": 0.8, "ojo": ojo, "mira": bo, "txt": "Saca la rota. Con cuidado: corta", "snd": "gw_clic", "cada": 0.4, "vol": -16.0, "tono": 1.7,
			"brusco": func(): partida.danar(2.0, "casa"); juego.aviso("¡Au! El cristal."), "al": func(k: float): rota.global_position = r0 + Vector3(0, k * 0.03, 0),
			"fin": func():
				n.visible = true
				rota.visible = false},
		{"id": "bombilla", "tipo": "gira", "meta": 4.0, "ojo": ojo, "mira": bo, "txt": "Enrosca la nueva", "snd": "gw_clic", "cada": 0.4, "vol": -16.0, "tono": 1.8, "asas": func() -> Array: return [[n.global_position + pie + Vector3(0, 0.05, 0), Vector3.ZERO]],
			"al": func(k: float): n.global_position = bo - pie + Vector3(0, 0.03 * (1.0 - k), 0)}],
		func():
			_da_luz()
			ms.son("interruptor", bo, 0.0, 14.0)
			ms.dice(["Luz. En esta casa. Arriba.", "Al fondo del pasillo algo se ha echado hacia atrás. Bien."])
			fin.call(),
		func():
			if not _lam.has("on") and re.gesto.k < 1.0:
				n.queue_free()
				rota.visible = true
				rota.global_position = r0)

## Unas superficies de un modelo, sueltas en su propio nodo (y quitadas del modelo). Los materiales, los que ya tenía puestos.
func _parte(n: Node3D, cuales: Array, quita: bool) -> MeshInstance3D:
	var r := MeshInstance3D.new()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var a := ArrayMesh.new()
		var b := ArrayMesh.new()
		var ma := []
		var mb := []
		for i in mi.mesh.get_surface_count():
			var m0 := mi.mesh.surface_get_material(i)
			var nom := m0.resource_name if m0 else ""
			var mio: bool = cuales.has(nom)
			(a if mio else b).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mi.mesh.surface_get_arrays(i))
			var t := mio and nom in ["pantalla", "tela"]
			(a if mio else b).surface_set_material((a if mio else b).get_surface_count() - 1, m0)
			(ma if mio else mb).append(ms.mat("trapo_c") if t else mi.get_active_material(i))
		if a.get_surface_count() == 0:
			continue
		r.mesh = a
		for i in ma.size():
			r.set_surface_override_material(i, ma[i])
		if quita:
			mi.mesh = b
			for i in mb.size():
				mi.set_surface_override_material(i, mb[i])
	return r

func _da_luz() -> void:
	if _lam.has("on") or not _lam.has("bo"):
		return
	_lam["on"] = true
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.76, 0.46)
	l.omni_range = 7.0
	l.light_energy = 1.7
	l.omni_attenuation = 1.1
	l.shadow_enabled = false
	ms.add_child(l)
	l.global_position = (_lam["bo"] as Vector3) + Vector3(0, 0.04, 0)
	_lam["l"] = l
func _lampara_tick(_d: float) -> void:
	if _lam.has("l"):
		(_lam["l"] as OmniLight3D).light_energy = 1.7 + sin(_t * 11.0) * 0.05 - (0.9 if fmod(_t, 13.0) < 0.08 else 0.0)

# ================================================================================================== 25 · la bomba
func _bomba() -> void:
	var q := ms.pared_en(["Instalaciones", "Almacén", "Pasillo del sótano"], 1.4, 0.9, 1.2)
	if q.is_empty():
		return
	var sala := String(q[2])
	var p: Vector3 = q[0]
	var yaw := float(q[1])
	var b := Basis(Vector3.UP, yaw)
	var po := p + b * Vector3(0.25, 0, 0.46)
	ms.pon("poza", po, yaw)
	juego._caja(po + Vector3(0, 0.25, 0), Vector3(1.0, 0.5, 0.8), b)
	var bo := p + b * Vector3(-0.5, 0, 0.4)
	ms.pon("bomba_cuerpo", bo, yaw)
	juego._caja(bo + Vector3(0, 0.45, 0), Vector3(0.3, 0.9, 0.3), b)
	var pa := ms.pon("bomba_palanca", bo + b * Vector3(-0.1, 0.93, 0), yaw)
	var ag := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.8, 0.6)
	ag.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.03, 0.022, 0.014, 0.94)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.05
	m.metallic_specular = 0.8
	ag.material_override = m
	ms.add_child(ag)
	ag.global_transform = Transform3D(b, po + Vector3(0, 0.44, 0))
	var hu := ms.pon("zarek/objetos/x_huesos_skeleton", po, yaw)
	if hu:                                 # hecho un ovillo no cabe: el tronco y la cabeza dentro, de lado (es de alguien pequeño)
		hu.scale *= 0.5
		hu.global_transform = Transform3D(b * Basis(Vector3.UP, 0.12) * Basis(Vector3.BACK, PI / 2) * Basis(Vector3.UP, 0.5) * Basis.from_scale(hu.scale), po + b * Vector3(0.43, 0.13, -0.1))
	var cx := ms.pon("caja_nora", po + b * Vector3(0.18, 0.09, 0.08), yaw + 0.3)
	_bo = {"pa": pa, "ag": ag, "po": po, "bo": bo, "b": b, "yaw": yaw}
	ms.lista["bomba"] = {"n": "La pileta", "por": "Una pileta llena de agua negra, con una bomba de achique al lado. Hay una caja en el fondo.", "de": F.GENERADOR, "a": F.PREPARA, "da": "Tres bombillas de flash y un cepo", "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LA PILETA", "t": "Mira la pileta de agua negra", "d": sala, "p": po + Vector3(0, 0.45, 0), "snd": "goteo",
			"dice": ["Agua negra. Y debajo, el canto de una caja de lata. No pienso meter el brazo ahí.", "La bomba no tiene junta: chupa aire. Y sin grasa se gripará."]},
		{"g": 1, "k": "coge", "txt": "COGER LA JUNTA", "t": "Busca una junta de goma", "d": "Almacén del sótano", "sala": "Almacén", "m": "junta_goma"},
		{"g": 1, "k": "coge", "txt": "COGER LA GRASA", "t": "Busca grasa", "d": "Taller de Damian", "sala": "Taller de Damian", "m": "lata_grasa", "snd": "impacto_metal"},
		{"g": 2, "k": "hace", "txt": "ARREGLAR LA BOMBA", "t": "Arregla la bomba", "d": sala, "p": bo + Vector3(0, 0.75, 0), "abre": _junta},
		{"g": 3, "k": "hace", "txt": "ACHICAR EL AGUA", "t": "Achica el agua de la pileta", "d": sala + ". La bomba chirría", "p": bo + Vector3(0, 0.75, 0), "abre": _achica},
		{"g": 4, "k": "hace", "txt": "COGER LA CAJA", "t": "Coge lo que hay en el fondo", "d": sala, "p": po + Vector3(0, 0.3, 0), "abre": func(fin: Callable):
			if juego.evan:
				juego.evan.mano.coger(cx)
			cx.visible = false
			partida.bombillas += 3
			partida.trampas.llevo["cepo"] = int(partida.trampas.llevo["cepo"]) + 1
			ms.dice(["Dentro, seco: bombillas de flash. De una cámara antigua, pero valen. Y un cepo de los suyos.", "Alguien más hizo fotos en esta casa. Está aquí mismo, en el fondo. Lo que queda."])
			fin.call()}],
		"salta": func(): ag.visible = false; cx.visible = false}
var _bo := {}
func _junta(fin: Callable) -> void:
	var c: Vector3 = (_bo["bo"] as Vector3) + Vector3(0, 0.72, 0)
	var b: Basis = _bo["b"]
	var ju := ms.pon("junta_goma", c + b * Vector3(0.18, 0.02, 0.16), 0.0)
	var ojo := c + b * Vector3(0.12, 0.45, 0.55)
	ms.cadena([
		{"id": "bombilla", "tipo": "arrastra", "meta": 1.0, "radio": 0.025, "ojo": ojo, "mira": c, "txt": "Encaja la junta en el cuello", "piezas": [{"n": ju, "a": c + Vector3(0, 0.005, 0)}], "puesta": func(_i: int): ms.son("gw_clic", c, -6.0, 6.0, 0.6)},
		{"id": "envuelve", "tipo": "gira", "meta": 4.0, "ojo": ojo, "mira": c, "txt": "Grasa alrededor", "snd": "paso_agua", "cada": 0.9, "vol": -18.0}],
		func():
			juego.aviso("Ya no pierde. Ahora, a darle a la palanca.")
			fin.call(),
		func():
			if not ms.paso_hecho("bomba", 3) and re.gesto.k < 1.0:
				ju.queue_free())

func _achica(fin: Callable) -> void:
	var bo: Vector3 = _bo["bo"]
	var b: Basis = _bo["b"]
	var pa: Node3D = _bo["pa"]
	var ag: MeshInstance3D = _bo["ag"]
	var y0 := (_bo["po"] as Vector3).y + 0.44
	var x := [0.0]
	re.gesto.abrir({"id": "bombea", "tipo": "vaiven", "dir": Vector2.DOWN, "meta": 34.0, "ojo": bo + b * Vector3(0.25, 1.55, 1.05), "mira": bo + b * Vector3(0.12, 0.75, 0.2), "txt": "Arriba y abajo, hasta el tope", "snd": "gw_traqueteo", "vol": -4.0, "tono": 0.6, "oye": 9.0,
		"pos": func(v: float):
			x[0] = lerpf(x[0], v, 0.25)
			pa.rotation.x = float(x[0]) * 0.42,
		"asas": func() -> Array: return [[pa.to_global(Vector3(0.085, 0.0, 0.58)), pa.global_basis.x], [pa.to_global(Vector3(-0.085, 0.0, 0.58)), pa.global_basis.x]],
		"al": func(k: float):
			ag.global_position.y = y0 - 0.36 * k
			if int(k * 34.0) % 6 == 3 and re.gesto._pulso > 0.95:
				ms.son("chapoteo", bo, -8.0, 14.0, 0.9),
		"fin": func():
			ag.visible = false
			pa.rotation.x = 0.0
			ms.son("cisterna", bo, -4.0, 16.0)
			if juego.evan:
				juego.evan.asustar(0.8)
			juego.aviso("Seca. Y… ah. Hay alguien en el fondo. Desde hace mucho.")
			fin.call(),
		"deja": func(): pa.rotation.x = 0.0})

# ================================================================================================== 26 · la mano
var _t_gotea := 12.0
func _cose() -> void:
	var p := Vector3(7.2, 4.4, 10.0)
	ms.lista["cose"] = {"n": "La mano abierta", "por": "La sierra me ha alcanzado la mano. No para de sangrar, y él sabe seguir la sangre.", "de": F.ZAPATO, "a": F.PREPARA, "da": "Dejas de sangrar, y vuelves a tener la salud entera", "pasos": [
		{"g": 0, "k": "ve", "r": 99.0, "t": "Mírate la mano", "d": "", "p": func(): return juego.player.global_position,
			"dice": ["La mano. Me ha dado. Está abierta de lado a lado.", "Hay que coserla. Hilo, una aguja y algo que la limpie. Y sentarme en algún sitio donde no me encuentren."]},
		{"g": 1, "k": "coge", "txt": "COGER LA AGUJA Y EL HILO", "t": "Busca aguja e hilo", "d": "Dormitorio, segunda planta", "sala": "Dormitorio", "m": "carrete_hilo"},
		{"g": 1, "k": "coge", "txt": "COGER EL ALCOHOL", "t": "Busca alcohol", "d": "Baño principal, segunda planta", "sala": "Baño principal", "m": "zarek/objetos/s_botella", "alto": 0.24, "snd": "gw_loza"},
		{"g": 2, "k": "hace", "txt": "COSERTE LA MANO", "t": "Cósete la mano", "d": "Dormitorio de invitados, en la mesita. Cierra la puerta", "p": func(): return ms.tapa(p) + Vector3(0, 0.05, 0), "abre": _puntadas}],
		"fin": func(): partida.sangrando = false}

func _cose_tick(delta: float) -> void:
	if ms.hecha("cose") or not ms.viva("cose") or not ms.empezada("cose"):
		return
	partida.salud = minf(partida.salud, 72.0)
	_t_gotea -= delta
	if _t_gotea <= 0.0:
		_t_gotea = randf_range(14.0, 26.0)
		partida._gota(juego.player.global_position)

func _puntadas(fin: Callable) -> void:
	var c0 := ms.tapa(Vector3(7.2, 4.4, 10.0))
	var h0 := ms.ante(c0, 1.0, 0.0) - c0
	var x0 := Vector3.UP.cross(h0).normalized()
	var c := ms.libre(c0, 0.13, [h0 * 0.2 - x0 * 0.14, h0 * 0.28 - x0 * 0.26, x0 * 0.2])
	var g: GwGesto = re.gesto
	var ev = juego.evan.mano.ev if juego.evan and juego.evan.mano else null
	var h := ms.ante(c, 1.0, 0.0) - c
	var xh := Vector3.UP.cross(h).normalized()                  # la derecha de quien mira, siempre la misma (con la cámara, la mano se perseguía a sí misma)
	var fijo := [Vector3.INF]
	var ojo := c + h * 0.24 + Vector3(0, 0.40, 0)
	var he := MeshInstance3D.new()
	var qm := PlaneMesh.new()
	qm.size = Vector2(0.074, 0.037)
	he.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://greywood/misiones/herida.png")
	m.albedo_color = Color(0.75, 0.72, 0.72)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.25
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	he.material_override = m
	he.layers = 1 << 19
	he.ignore_occlusion_culling = true
	ms.add_child(he)
	he.visible = false
	var hilo := [null]
	var N := 10
	# el dorso de la mano izquierda, fotograma a fotograma: la muñeca y los nudillos
	var marco := func() -> Transform3D:
		if ev == null:
			return Transform3D(Basis(), c)
		var a: Vector3 = ev.hueso("mixamorig_LeftHand")
		var i1: Vector3 = ev.hueso("mixamorig_LeftHandIndex1")
		var m1: Vector3 = ev.hueso("mixamorig_LeftHandPinky1")
		var x := (i1 - m1).normalized()
		var y := ((i1 + m1) * 0.5 - a).normalized()
		var z := x.cross(y).normalized()
		if z.dot(g._cam.global_position - a) < 0.0:
			z = -z
		x = y.cross(z).normalized()
		return Transform3D(Basis(x, z, x.cross(z)), a.lerp((i1 + m1) * 0.5, 0.62) + z * 0.0165)
	var donde := func(i: int) -> Vector3:
		var t: Transform3D = marco.call()
		return t * Vector3(lerpf(0.027, -0.027, float(i / 2) / (N / 2 - 1)), 0.0035, 0.0088 if i % 2 == 0 else -0.0088)
	var pinta := func(hasta: int):
		he.visible = true
		he.global_transform = marco.call()
		if hasta >= 2:
			var l := []
			for i in hasta:
				var q: Vector3 = donde.call(i)
				l.append(q)
			hilo[0] = ms.cable(l, 0.0006, "hilo", hilo[0])
			(hilo[0] as MeshInstance3D).layers = 1 << 19
	var al := {"n": 0.0}
	ms.cadena([
		{"id": "cose", "despeja": 0.12, "tipo": "quieto", "meta": 3.2, "ojo": ojo, "mira": c + h * 0.02, "sigue": func() -> Vector3:            # la vista se queda en la herida, en cuanto la mano está en su sitio
				if g._t > 0.7 and fijo[0] == Vector3.INF:
					fijo[0] = (marco.call() as Transform3D).origin
				return c if fijo[0] == Vector3.INF else c.lerp(fijo[0], 1.6), "codo_de": {"Right": Vector3(0.1, 1.0, 1.4)}, "rueda": {"Right": 1.0}, "txt": "El alcohol. No grites. Aguanta", "snd": "",
			"asas": func() -> Array: return [[(marco.call() as Transform3D).origin + Vector3(0, 0.05, 0), Vector3.ZERO], [c - h * 0.10 - xh * 0.03, Vector3.UP]],
			"al": func(k: float):
				pinta.call(0)
				if k > 0.12 and float(al["n"]) < 1.0:
					al["n"] = 1.0
					ms.son("chapoteo", c, -8.0, 5.0, 1.5)
					partida.vibrar(400, 1.0)
					juego.player.shake(2.0),
			"tiembla": func():
				if float(al["n"]) < 2.0:
					al["n"] = 2.0
					ms.son("victima_grito", c, -16.0, 14.0, 1.2)
					juego.damian.oir(c, 11.0)
					juego.aviso("Se me ha escapado un grito.")},
		{"id": "cose", "despeja": 0.12, "tipo": "traza", "meta": float(N), "puntos": range(N).map(func(_i): return c), "tino": 0.05, "sale": 0.16, "ojo": ojo, "mira": c + h * 0.02, "sigue": func() -> Vector3:            # la vista se queda en la herida, en cuanto la mano está en su sitio
				if g._t > 0.7 and fijo[0] == Vector3.INF:
					fijo[0] = (marco.call() as Transform3D).origin
				return c if fijo[0] == Vector3.INF else c.lerp(fijo[0], 1.6), "codo_de": {"Right": Vector3(0.1, 1.0, 1.4)}, "rueda": {"Right": 1.0}, "txt": "De un lado al otro, sin salirte",
			"al": func(_k: float):
				for i in N:
					(g._g["puntos"] as Array)[i] = donde.call(i)
				pinta.call(g._i),
			"asas": func() -> Array:
				var q: Vector3 = donde.call(mini(g._i, N - 1))
				if g.apoya:
					q = g._en_plano(q)
				return [[q + Vector3(0, 0.006, 0), Vector3.ZERO], [c - h * 0.10 - xh * 0.03, Vector3.UP]],
			"punto": func(i: int):
				ms.son("impacto_tela", c, -20.0, 4.0, 2.0)
				if i % 2 == 0:
					partida.vibrar(70, 0.9)
					juego.player.shake(0.6),
			"duele": func():
				partida.danar(1.5, "casa")
				ms.son("aliento", c, -6.0, 5.0, 1.1)}],
		func():
			partida.sangrando = false
			partida.salud = maxf(partida.salud, 85.0)
			if juego.evan:
				juego.evan.mano.vendar(2.4)
			ms.dice(["Cinco puntos. Torcidos. Pero ya no sangra.", "Mamá se desmayaría si lo viera."])
			fin.call(),
		func():
			he.queue_free()
			if hilo[0]:
				(hilo[0] as Node3D).queue_free())

# ================================================================================================== 27 · la antorcha
var _brea := 0
var _t_antorcha := 0.0
var _caldero := Vector3.INF
var _alza := 0.0              # la antorcha, fuera del cubo (acoso.gd)
var _an := {}
func _antorcha() -> void:
	var c := Vector3(0.0, -2.6, -9.6)
	var q := ms.pared("Pasillo del sótano", 0.4, 0.35, 1.4, Vector3(0.9, -2.6, -8.6))
	if not q.is_empty():
		c = (q[0] as Vector3) + Basis(Vector3.UP, float(q[1])) * Vector3(0, 0, 0.2)
	ms.pon("cubo_brea", c, 0.4)
	_caldero = c + Vector3(0, 0.24, 0)
	ms.lista["antorcha"] = {"n": "La antorcha", "por": "Abajo no llega ninguna luz, y ella me espera ahí. Quiero bajar con fuego en la mano.", "de": F.DECIDE, "a": F.PREPARA, "da": "Tres antorchas: mientras arde, la madre no se acerca", "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR EL CUBO", "t": "Mira el cubo junto a la estantería", "d": "Pasillo del sótano, antes de bajar", "p": _caldero, "snd": "impacto_metal",
			"dice": ["Brea. Dura, pero con un poco de calor se ablanda. Así bajaban las mujeres: con antorchas.", "Un palo, trapos, y la mojo aquí."]},
		{"g": 1, "k": "coge", "txt": "COGER EL PALO", "t": "Busca un palo para la antorcha", "d": "Almacén del sótano", "sala": "Almacén", "m": "palo", "snd": "impacto_madera"},
		{"g": 1, "k": "coge", "txt": "COGER LOS TRAPOS", "t": "Busca trapos", "d": "Taller de Damian", "sala": "Taller de Damian", "m": "greywood/hogar/trapo"},
		{"g": 2, "k": "hace", "txt": "HACER LA ANTORCHA", "t": "Haz la antorcha", "d": "Junto al cubo de brea", "p": _caldero, "abre": _haz_antorcha}]}

func _haz_antorcha(fin: Callable) -> void:
	_alza = 0.0
	var c := _caldero
	var h := ms.ante(c, 1.0, 0.0) - c
	var bh := Basis(Vector3.UP, atan2(h.x, h.z))
	# el palo delante del pecho, un poco inclinado; el trapo se va enrollando en la punta
	var alto := c + h * 0.16 + Vector3(0, 0.42, 0)
	var bp := bh * Basis(Vector3.BACK, 0.32) * Basis(Vector3.UP, 0.15)
	var pa := ms.pon("palo", alto, 0.0)
	pa.global_transform = Transform3D(bp, alto - bp * Vector3(0.0, 0.02, 0))
	var an := ms.pon("antorcha", c, 0.0)
	an.visible = false
	var ojo := alto + h * 0.5 + Vector3(0, 0.2, 0)
	var tira := [null]
	var g: GwGesto = re.gesto
	var vuelta := func(t: float) -> Vector3:            # t, en vueltas
		return pa.to_global(Vector3(0.29 - 0.15 * absf(fmod(t / 6.0, 2.0) - 1.0), 0.02 + sin(t * TAU) * (0.03 + t * 0.0012), cos(t * TAU) * (0.03 + t * 0.0012)))
	var m2 := GwMisiones.medio(an, 0.15)
	var baja := Basis(bh * Vector3(1, 0, 0), (bh * Vector3(0, -0.96, -0.28)).normalized(), (bh * Vector3(1, 0, 0)).cross((bh * Vector3(0, -0.96, -0.28)).normalized()))
	var hx := [0.0]
	ms.cadena([
		{"id": "enrolla", "tipo": "gira", "meta": 7.0, "ojo": ojo, "mira": alto, "txt": "Enrolla el trapo, bien prieto", "snd": "cortina", "cada": 1.0, "vol": -16.0,
			"asas": func() -> Array:
				var t: float = g.k * 8.0
				return [[vuelta.call(t) + (vuelta.call(t) as Vector3 - pa.to_global(Vector3(0.2, 0.02, 0))).normalized() * 0.03, Vector3.ZERO], [pa.to_global(Vector3(-0.12, 0.02, 0)), pa.global_basis.x]],
			"al": func(k: float):
				var l := []
				for i in int(4 + k * 92):
					l.append(vuelta.call(i / 92.0 * 8.0))
				l.append(juego.evan.mano.puno("Right") if juego.evan and juego.evan.mano else l[-1])
				tira[0] = ms.cable(l, 0.0105, "trapo_s", tira[0]),
			"fin": func():
				pa.visible = false
				if tira[0]:
					(tira[0] as Node3D).visible = false
				an.visible = true},
		{"id": "gotas", "tipo": "vaiven", "dir": Vector2.DOWN, "meta": 8.0, "codo_de": {"Right": Vector2(0.4, 1.0)}, "ojo": c + h * 0.72 - Vector3.UP.cross(h) * 0.3 + Vector3(0, 0.55, 0), "mira": c + Vector3(0, 0.14, 0), "txt": "Mójala en la brea, varias veces", "snd": "paso_agua", "vol": -10.0, "tono": 0.6, "asas": func() -> Array: return [[an.to_global(m2), an.global_basis.y]],
			"pos": func(v: float): hx[0] = lerpf(hx[0], v, 0.2),
			"al": func(_k: float):              # cabeza abajo, dentro del cubo
				var q := smoothstep(0.0, 0.7, g._t)
				var de := Transform3D(Basis(bp * Vector3(0, 0, -1), bp * Vector3(1, 0, 0), bp * Vector3(0, -1, 0)), alto - bp * Vector3(0.24, 0, 0))
				var a := Transform3D(baja, c + Vector3(0, -0.02 - 0.05 * (float(hx[0]) + 1.0) * (1.0 - _alza) + 0.24 * _alza, 0) + bh * Vector3(0.12, 0, -0.10) * _alza - baja.y * 0.5)
				an.global_transform = de.orthonormalized().interpolate_with(a.orthonormalized(), q)}],
		func():
			_brea = 3
			ms.dice(["Pesa y apesta. Perfecta.", "Hay brea para tres. Cada una durará dos minutos, más o menos."])
			fin.call()
			_prende_antorcha(),
		func():
			an.queue_free()
			pa.queue_free()
			if tira[0]:
				(tira[0] as Node3D).queue_free())

## Una llama pequeña (`e` = tamaño).
func llama_chica(e: float) -> CPUParticles3D:
	# una llama de antorcha: pequeña, pegada al trapo, que se echa hacia atrás al andar
	var f := CPUParticles3D.new()
	f.amount = 11
	f.lifetime = 0.42
	f.preprocess = 0.5
	f.local_coords = false
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = 0.016
	f.direction = Vector3.UP
	f.spread = 9.0
	f.initial_velocity_min = 0.18
	f.initial_velocity_max = 0.34
	f.gravity = Vector3(0, 0.7, 0)
	f.scale_amount_min = 0.65
	f.scale_amount_max = 1.1
	f.angle_min = -10.0
	f.angle_max = 10.0
	var cu := Curve.new()
	cu.add_point(Vector2(0, 0.7))
	cu.add_point(Vector2(0.3, 1.0))
	cu.add_point(Vector2(1, 0.25))
	f.scale_amount_curve = cu
	var gr := Gradient.new()
	gr.set_color(0, Color(1, 0.95, 0.75, 0.0))
	gr.set_color(1, Color(0.9, 0.3, 0.12, 0.0))
	gr.add_point(0.15, Color(1, 0.9, 0.7, 0.9))
	gr.add_point(0.6, Color(1, 0.62, 0.35, 0.6))
	f.color_ramp = gr
	var mf := GwFuego._mat_humo(Color(0.95, 0.8, 0.62))
	mf.albedo_texture = load("res://greywood/texturas/llama_hoja.png")
	mf.particles_anim_h_frames = 4
	mf.particles_anim_v_frames = 1
	f.anim_offset_max = 1.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.085, 0.15)
	qm.center_offset = Vector3(0, 0.05, 0)
	qm.material = mf
	f.mesh = qm
	f.emission_sphere_radius *= e
	qm.size *= e
	return f

func _prende_antorcha() -> void:
	if _brea <= 0:
		return
	_brea -= 1
	_t_antorcha = 130.0
	ms.son("cerilla", juego.player.camera.global_position, -2.0, 8.0)
	ms.luego(0.5, func(): ms.son("gw_fuego", juego.player.camera.global_position, 0.0, 10.0, 1.2))
	if _an.is_empty():
		var n := ms.pon("antorcha", Vector3.ZERO, 0.0, juego.player.camera)
		for mi in n.find_children("*", "GeometryInstance3D", true, false):
			(mi as GeometryInstance3D).ignore_occlusion_culling = true
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var f := llama_chica(1.0)
		n.add_child(f)
		f.position = GwMisiones.medio(n, 0.49)
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.56, 0.24)
		l.omni_range = 9.0
		l.omni_attenuation = 1.0
		l.shadow_enabled = false
		n.add_child(l)
		l.position = Vector3(0, 0.62, 0.0)
		_an = {"n": n, "l": l}
	juego.aviso("Arde. Que venga.")

func _antorcha_tick(delta: float) -> void:
	if _an.is_empty():
		return
	var n: Node3D = _an["n"]
	_t_antorcha = maxf(0.0, _t_antorcha - delta)
	var on: bool = _t_antorcha > 0.0 and not partida.preso and not re.ocupado() and juego.historia.escondido.is_empty()
	n.visible = on
	if _t_antorcha <= 0.0:
		if not _an.has("fin"):
			_an["fin"] = true
			juego.aviso("Se ha consumido." + (" Queda brea para %d." % _brea if _brea > 0 else ""))
			_libera_mano()
		return
	_an.erase("fin")
	var pl: AetherPlayerFP = juego.player
	var an := Vector2(pl.velocity.x, pl.velocity.z).length()
	n.position = Vector3(0.27 + sin(_t * 1.1) * 0.004, -0.62 + sin(_t * (3.0 + an * 2.0)) * 0.008 * (1.0 + an), -0.62)
	n.rotation = Vector3(-0.12, 0.0, -0.14 + sin(_t * 0.9) * 0.02)
	var k := clampf(_t_antorcha / 25.0, 0.35, 1.0)
	(_an["l"] as OmniLight3D).light_energy = (2.1 + sin(_t * 13.0) * 0.2 + sin(_t * 29.0) * 0.12) * k
	if on and juego.evan and juego.evan.mano and not juego.evan.mano.gesticula and not juego.evan.mano.ev.gesto.has("Right"):
		juego.evan.mano.ev.sosten["Right"] = "m_puno"
		juego.evan.mano.ev.a_punto("Right", n.to_global(Vector3(0, 0.12, 0)), 1.0)
		_an["mano"] = true
	elif not on:
		_libera_mano()

func _libera_mano() -> void:
	if _an.has("mano") and juego.evan and juego.evan.mano:
		_an.erase("mano")
		juego.evan.mano.ev.sosten.erase("Right")
		juego.evan.mano.ev.ajuste.fija.erase("Right")

# ================================================================================================== 28 · las piedras de las guardianas
var _es: Array = []
func _estelas() -> void:
	var l := [Vector3(-2.72, -8.0, -24.2), Vector3(1.72, -8.0, -25.6), Vector3(-2.72, -8.0, -27.6)]
	var w := juego.get_world_3d().direct_space_state
	for i in 3:
		var n := Vector3(1, 0, 0) if (l[i] as Vector3).x < 0.0 else Vector3(-1, 0, 0)
		var o: Vector3 = Vector3(-0.5, -7.2, (l[i] as Vector3).z)
		var h := w.intersect_ray(PhysicsRayQueryParameters3D.create(o, o - n * 5.0, 1))
		var p: Vector3 = l[i]
		if not h.is_empty():
			p = Vector3(float(h["position"].x), -8.0, p.z) + n * 0.13
		var yaw := atan2(n.x, n.z)
		ms.pon("estela", p, yaw)
		juego._caja(p + Vector3(0, 0.6, 0), Vector3(0.7, 1.2, 0.22), Basis(Vector3.UP, yaw))
		var b := Basis(Vector3.UP, yaw)
		var cap := []
		for k in 2:
			var q := MeshInstance3D.new()
			var qm := QuadMesh.new()
			qm.size = Vector2(0.56, 0.98) if k == 0 else Vector2(0.62, 1.02)
			q.mesh = qm
			var m := StandardMaterial3D.new()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 1.0
			if k == 0:
				m.albedo_texture = load("res://greywood/misiones/piedra_%d.png" % i)
			else:
				m.albedo_texture = load("res://zarek/terror/sangre_charco_%d.png" % (1 + i))
				m.albedo_color = Color(0.03, 0.035, 0.02, 1.0)
			q.material_override = m
			q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ms.add_child(q)
			q.global_transform = Transform3D(b, p + b * Vector3(0, 0.66, 0.112 + k * 0.006))
			cap.append(q)
		(cap[0] as Node3D).visible = false
		_es.append({"p": p, "b": b, "txt": cap[0], "mu": cap[1]})
	var pasos := [{"g": 0, "k": "mira", "txt": "MIRAR LA PIEDRA", "t": "Mira las piedras de la galería", "d": "Galería de las guardianas", "p": (_es[0]["p"] as Vector3) + (_es[0]["b"] as Basis) * Vector3(0, 0.75, 0.15), "snd": "gw_piedra",
			"dice": ["Hay letras debajo de la mugre. Tres piedras, una detrás de otra. Lo dejaron escrito para la siguiente.", "Con un cepillo se podrían leer."]},
		{"g": 1, "k": "coge", "txt": "COGER EL CEPILLO", "t": "Busca un cepillo para la piedra", "d": "Cámara de los nombres, al lado", "sala": "Cámara de los nombres", "m": "cepillo_alambre"}]
	for i in 3:
		pasos.append({"g": 2 + i, "k": "hace", "txt": "LIMPIAR LA PIEDRA", "t": "Limpia las tres piedras y léelas", "d": "%d de 3" % (i + 1), "p": (_es[i]["p"] as Vector3) + (_es[i]["b"] as Basis) * Vector3(0, 0.75, 0.15), "abre": _limpia_piedra.bind(i)})
	ms.lista["estelas"] = {"n": "Lo que dejaron escrito", "por": "Las guardianas sabían pararla. Lo grabaron en la piedra para quien viniera después.", "de": F.DECIDE, "a": F.PREPARA, "da": "Sabes cómo se la detiene, y Evan no duda: dos bombillas más de flash", "pasos": pasos}

func _limpia_piedra(fin: Callable, i: int) -> void:
	var q: Dictionary = _es[i]
	var c: Vector3 = (q["p"] as Vector3) + (q["b"] as Basis) * Vector3(0, 0.68, 0.12)
	var ce := ms.pon("cepillo_alambre", c, 0.0)
	for x: GeometryInstance3D in ce.find_children("*", "GeometryInstance3D", true, false):
		x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # su sombra tapaba lo que hay que leer
	var tm: StandardMaterial3D = (q["txt"] as MeshInstance3D).material_override
	var mm: StandardMaterial3D = (q["mu"] as MeshInstance3D).material_override
	(q["txt"] as Node3D).visible = true
	var b: Basis = q["b"]
	re.gesto.abrir({"id": "cepillo", "tipo": "frota", "meta": 16.0, "ojo": c + b * Vector3(0, 0.1, 0.95), "mira": c, "txt": "Cepilla la piedra hasta que se lea", "snd": "gw_rascar", "cada": 0.4, "vol": -6.0, "tono": 0.75, "oye": 6.0, "asas": func() -> Array: return [[ce.to_global(Vector3(-0.05, 0.03, 0)), ce.global_basis.x]],
		"al": func(k: float):
			mm.albedo_color.a = 1.0 - k
			tm.albedo_color.a = smoothstep(0.1, 1.0, k)
			var gi := b * Basis(Vector3.BACK, 2.55) * Basis(Vector3.RIGHT, PI / 2)          # el mango hacia abajo y a la derecha, las púas contra la piedra
			ce.global_transform = Transform3D(gi, c + b * Vector3(re.gesto._ma.x, -re.gesto._ma.y, 0.004) - gi * Vector3(0.06, 0, 0)),
		"fin": func():
			ce.queue_free()
			(q["mu"] as Node3D).visible = false
			juego.aviso(["«Ciégala con luz». El flash. Por eso se tapa la cara.", "«Quémala sobre la piedra». No en cualquier sitio: ahí. Encima.", "«Lleva lo que quede al hogar». Y se acaba. Por eso el círculo de piedras negras."][i])
			if i == 2:
				partida.bombillas += 2
			fin.call(),
		"deja": func(): ce.queue_free()})

# ================================================================================================== 29 · las cuerdas de Inés
var _cu: Array = []
func _cuerdas() -> void:
	var n: Node3D = re.parte6.ines
	var ab: AABB = juego.terror._caja_mundo(n)
	var alz := ab.size.z > ab.size.x
	var c := ab.get_center()
	var vs := PackedVector3Array()          # el cuerpo, punto a punto: la cuerda va tensa por encima, no por dentro
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for k in mi.mesh.get_surface_count():
			vs.append_array(mi.global_transform * (mi.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	var u := Vector3.RIGHT if alz else Vector3.BACK
	var ej := Vector3.BACK if alz else Vector3.RIGHT
	var y0 := ab.position.y
	for f in [0.24, 0.5, 0.78]:
		var a0: float = ab.position.dot(ej) + (ab.size.z if alz else ab.size.x) * f
		var alto := {}
		for v in vs:
			if absf(v.dot(ej) - a0) < 0.022:
				var k := roundi(v.dot(u) * 100.0)
				alto[k] = maxf(float(alto.get(k, -99.0)), v.y)
		var ks := alto.keys()
		ks.sort()
		var pts := [Vector2(float(ks[0]) / 100.0 - 0.13, y0)]
		for k in ks:
			pts.append(Vector2(k / 100.0, float(alto[k]) + 0.012))
		pts.append(Vector2(float(ks[-1]) / 100.0 + 0.13, y0))
		var ca := []                          # la cuerda tirante: el borde de arriba
		for q in pts:
			while ca.size() >= 2 and ((ca[-1] as Vector2) - (ca[-2] as Vector2)).cross((q as Vector2) - (ca[-2] as Vector2)) >= 0.0:
				ca.pop_back()
			ca.append(q)
		var l := []
		for k in ca.size() - 1:
			var m := maxi(1, int((ca[k + 1] as Vector2).distance_to(ca[k]) / 0.04))
			for h in m:
				var w: Vector2 = (ca[k] as Vector2).lerp(ca[k + 1], float(h) / m)
				l.append(u * w.x + ej * a0 + Vector3(0, w.y, 0))
		var w1: Vector2 = ca[-1]
		l.append(u * w1.x + ej * a0 + Vector3(0, w1.y, 0))
		var cu: float = (float(ks[0]) + float(ks[-1])) / 200.0
		var p: Vector3 = l[0]
		for q in l:
			if absf((q as Vector3).dot(u) - cu) < absf(p.dot(u) - cu):
				p = q
		_cu.append({"n": ms.cable(l, 0.009, "cuerda"), "l": l, "p": p + Vector3(0, 0.012, 0), "u": u})
	for q in _cu:
		(q["n"] as Node3D).visible = false
	var pasos := [{"g": 0, "k": "mira", "txt": "MIRAR LAS CUERDAS", "t": "Saca a Inés de la piedra", "d": "", "p": (_cu[1]["p"] as Vector3), "r": 2.7, "snd": "gw_cuerda",
			"dice": ["La ató a la piedra. Aquí tumbada. Mientras yo estaba arriba, dentro de un armario.", "No me la llevo así. Hay que cortarlas. Algo con filo."]},
		{"g": 1, "k": "coge", "txt": "COGER LA PIEDRA AFILADA", "t": "Busca algo con filo", "d": "Cámara de las ofrendas, al lado de la galería", "sala": "Cámara de las ofrendas", "m": "esquirla", "snd": "gw_piedra"}]
	for i in 3:
		pasos.append({"g": 2, "k": "hace", "txt": "CORTAR LA CUERDA", "t": "Corta las cuerdas de Inés", "d": "", "p": _cu[i]["p"], "r": 2.6, "abre": _corta_cuerda.bind(i)})
	ms.lista["cuerdas"] = {"n": "Las cuerdas de Inés", "por": "Está atada a la piedra.", "de": F.PREPARA, "a": F.PREPARA, "frena": true, "si": func(): return not re.hechos.has("apartada"), "pasos": pasos,
		"fin": func(): ms.dice(["Suelta. Ya está, Inés. Ya no te sujeta nadie."]),
		"salta": func():
			for q in _cu:
				(q["n"] as Node3D).visible = false}

func ver_cuerdas() -> void:
	if not ms.hecha("cuerdas") and re.fase >= F.ABAJO:
		for i in 3:
			(_cu[i]["n"] as Node3D).visible = not ms.paso_hecho("cuerdas", 2 + i)

func _corta_cuerda(fin: Callable, i: int) -> void:
	var q: Dictionary = _cu[i]
	var p: Vector3 = q["p"]
	var lado := ms.ante(p, 1.0, 0.0) - p
	var es := ms.pon("esquirla", p, 0.0)
	var b := Basis(Vector3.UP, atan2(lado.x, lado.z))
	re.gesto.abrir({"id": "cuerdas", "tipo": "frota", "meta": [10.0, 12.0, 9.0][i], "ojo": p + lado * 0.45 + Vector3(0, 0.42, 0), "mira": p, "asas": func() -> Array: return [[es.to_global(Vector3(-0.03, 0.008, 0)), es.global_basis.x]], "txt": "Corta la cuerda. Sin hacerle daño", "maxv": 2.6, "snd": "segueta", "cada": 0.5, "vol": -14.0, "tono": 1.4,
		"al": func(_k: float): es.global_transform = Transform3D(b * Basis(Vector3.UP, PI) * Basis(Vector3.BACK, -0.5) * Basis(Vector3.RIGHT, 0.2), p + b * (Basis(Vector3.UP, PI) * Basis(Vector3.BACK, -0.5) * Vector3(-0.1 - re.gesto._ma.x, 0.006, 0.0))),
		"fin": func():
			es.queue_free()
			ms.son("gw_cuerda", p, 0.0, 10.0, 0.7)
			partida.vibrar(70, 0.8)
			(q["n"] as Node3D).visible = false
			fin.call()
			if not ms.hecha("cuerdas"):
				juego.aviso(["Tiene las marcas hasta el hueso. Se estuvo soltando.", "Aguanta. Ya casi.", "Una más."][i]),
		"deja": func(): es.queue_free()})

# ================================================================================================== 30 · el derrumbe
var _rocas: Array = []
func _derrumbe() -> void:
	var m: GwMundo = partida.lugares.mundo
	var sueltas := []
	for n in m.derrumbe.get_children():
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = ms.mat("roca")
		if n.has_meta("tapon"):
			_rocas.append(n)
		elif n.has_meta("suelta"):
			sueltas.append(n)
	_rocas.append_array(sueltas)
	var c := Vector3(-0.5, -7.1, -49.1)
	ms.lista["derrumbe"] = {"n": "El derrumbe", "por": "El humo se cuela entre las piedras: hay salida. Pero está cegada, y aquí dentro ya no hay aire.", "de": F.CUEVA, "a": F.CUEVA, "frena": true, "pasos": [
		{"g": 0, "k": "mira", "txt": "MIRAR LAS PIEDRAS", "t": "Escapa por el túnel del fondo", "d": "Sigue el humo", "p": c + Vector3(0, 0, 0.35), "r": 2.8, "snd": "gw_piedra",
			"dice": ["El aire pasa por aquí. Al otro lado está la calle. ¡Está la calle!", "La de arriba hace de tapón. Con una barra se podría mover."]},
		{"g": 1, "k": "coge", "txt": "COGER LA BARRA", "t": "Busca una barra para hacer palanca", "d": "Cámara del sello, junto a la hoguera", "p": GwSeis.HOGAR + Vector3(-1.4, 0.03, -1.3), "m": "palanca", "snd": "impacto_metal"},
		{"g": 2, "k": "hace", "txt": "HACER PALANCA", "t": "Mueve la piedra grande", "d": "Al fondo del túnel. Te falta el aire", "p": c + Vector3(0, 0, 0.35), "r": 2.8, "abre": _palanca},
		{"g": 3, "k": "hace", "txt": "QUITAR LAS PIEDRAS", "t": "Aparta las piedras", "d": "Una a una. No pares", "p": c + Vector3(0, 0, 0.35), "r": 2.8, "abre": _aparta}],
		"salta": func(): m.abrir_cueva()}

func _palanca(fin: Callable) -> void:
	var r: Node3D = _rocas[0]
	var c := r.global_position + Vector3(0, 0.25, 0)
	var ba := ms.pon("palanca", c, 0.0)
	var r0 := r.global_position
	var g: GwGesto = re.gesto
	var tir := func(i: int) -> Dictionary:
		return {"id": "capo", "tipo": "tira", "dir": Vector2.DOWN, "meta": 2.0 + i * 0.6, "vuelve": 1.1, "resiste": func(k: float) -> float: return 0.14 + k * 0.22, "ojo": Vector3(-0.38, c.y + 0.42, c.z + 1.5), "mira": c - Vector3(0, 0.1, 0), "txt": ["Mete la barra y cuélgate de ella", "Se mueve. ¡Otra!", "¡La última!"][i], "snd": "gw_piedra", "cada": 0.7, "vol": 2.0, "tono": 0.7,
			"asas": func() -> Array:
				var l := [[ba.to_global(Vector3(-0.4, 0.014, 0)), ba.global_basis.x], [ba.to_global(Vector3(-0.17, 0.014, 0)), ba.global_basis.x]]
				return l,
			"al": func(k: float):
				ba.global_transform = Transform3D(Basis(Vector3.UP, PI / 2 + 0.12) * Basis(Vector3.BACK, 0.45 - 0.75 * k), c + Vector3(0.05, 0.1 - 0.18 * k, 0.52))
				r.global_position = r0 + Vector3(sin(k * 30.0) * 0.004, (i + k) * 0.02, (i + k) * 0.075),
			"fin": func():
				partida.vibrar(140, 1.0)
				juego.player.shake(1.2)}
	ms.cadena([tir.bind(0), tir.bind(1), tir.bind(2)], func():
		ms.son("gw_piedra", c, 8.0, 40.0, 0.6)
		var tw := create_tween()
		tw.tween_property(r, "global_position", r0 + Vector3(0.7, -1.1, 1.0), 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func(): r.visible = false; juego.player.shake(3.0); ms.son("impacto_mueble", c, 8.0, 40.0, 0.5))
		juego.aviso("¡Fuera! Entra un hilo de aire. Frío. Huele a pino.")
		fin.call(), func():
			ba.queue_free()
			if not ms.paso_hecho("derrumbe", 2) and g.k < 1.0:
				r.global_position = r0)

func _aparta(fin: Callable) -> void:
	var l := []
	for i in range(1, _rocas.size()):
		var n: Node3D = _rocas[i]
		if l.size() < 7:
			var ca := GwPuertas._caja(n)
			l.append({"n": n, "lejos": 0.5, "peso": 3.4, "h": ca.size.y, "w": minf(ca.size.x, ca.size.z) * 0.44})
	var c := Vector3(-0.5, -7.5, -49.2)
	var lu := OmniLight3D.new()
	lu.light_color = Color(0.7, 0.8, 0.95)
	lu.omni_range = 4.0
	lu.light_energy = 0.0
	ms.add_child(lu)
	lu.global_position = Vector3(-0.5, -6.6, -50.6)
	re.gesto.abrir({"id": "piedras", "tipo": "arrastra", "meta": float(l.size()), "lejos": 0.55, "tino": 0.3, "ojo": Vector3(-0.5, -6.45, -47.85), "mira": c, "txt": "Agarra las piedras y échalas a un lado", "piezas": l, "orden": 3, "alcance": 0.66,
		"asas": func() -> Array:                     # una mano a cada lado de la piedra; sin piedra, las dos delante, abiertas
			var x: Vector3 = re.gesto._cam.global_basis.x
			var i: int = re.gesto._pz
			if i < 0:
				var q: Vector3 = re.gesto._cam.global_position + (re.gesto._en_plano(c) - re.gesto._cam.global_position).normalized() * 0.56 - re.gesto._cam.global_basis.y * 0.08
				return [[q + x * 0.17, re.gesto._cam.global_basis.z], [q - x * 0.17, re.gesto._cam.global_basis.z]]
			var n: Node3D = l[i]["n"]
			var o: Vector3 = n.global_position + Vector3(0, float(l[i]["h"]) * 0.52, 0) + re.gesto._cam.global_basis.z * 0.04
			return [[o + x * float(l[i]["w"]), (x + re.gesto._cam.global_basis.z * 0.35).normalized()], [o - x * float(l[i]["w"]), (-x + re.gesto._cam.global_basis.z * 0.35).normalized()]],
		"coge": func(_i: int): ms.son("gw_piedra", c, -2.0, 16.0, 0.9),
		"puesta": func(i: int):
			var n: Node3D = l[i]["n"]
			ms.son("impacto_mueble", n.global_position, 2.0, 24.0, 0.8)
			partida.vibrar(110, 1.0)
			# rueda hasta el pie de la pared y ahí se queda
			var d := signf(n.global_position.x + 0.5)
			if d == 0.0:
				d = 1.0 if i % 2 else -1.0
			n.reparent(partida.lugares.mundo)
			var y1 := -8.02 + (0.24 if i > 3 else 0.0)
			var tw := create_tween()
			tw.tween_property(n, "global_position", Vector3(-0.5 + d * (0.72 + 0.08 * (i % 3)), y1, -48.5 + 0.12 * float(i / 2)), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(n, "rotation:z", n.rotation.z - d * 1.7, 0.42)
			tw.tween_callback(func(): ms.son("gw_piedra", n.global_position, 0.0, 16.0, 1.1))
			lu.light_energy += 0.16
			if i % 2 == 0:
				ms.son("aliento", juego.player.camera.global_position, -4.0, 5.0, 1.1),
		"fin": func():
			partida.lugares.mundo.abrir_cueva(false)
			ms.dice(["Ya. Ya está. Quepo.", "Hay luz. Hay luz ahí arriba."])
			fin.call(),
		"deja": func(): lu.queue_free()})
