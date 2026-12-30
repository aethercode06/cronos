extends Node3D
class_name GwAbel
## PARTE CUATRO, ABEL. Al volver con el perno, un flash salta en lo alto de la casa: Abel, y Abel sabe dónde está
## Inés. La torre está cerrada; su otra llave, en la caja fuerte del despacho; la combinación, en la cuna del cuarto de
## la madre, con ella dentro. Abel está muerto en un rincón: quien disparaba era Damian, que juega con la cámara. Con la
## corriente de la torre (fusibles) se revela el carrete, y las fotos cuentan la noche entera. La última la hizo él.
## Y entonces se va la luz y la madre sale de su cuarto.

const F := GwRelato.F
const TORRE_Q := Vector3(-9.6, 7.9, 6.4)
const PUERTA_T := "2:-8.5:2"
const DESPACHO := "0:-10:2"
const PUERTA_M := "1:-4:5.5"
const PUERTA_V := "1:-6:2"
const FOTOS := "res://greywood/fotos/abel_%d.jpg"
## Lo que piensa Evan con cada una.
const TEXTOS := [
	["La llegada. Abel puso el temporizador y vino corriendo.", "Hace unas horas. Estábamos bien."],
	["La cena. Tomás contando algo.", "Detrás, en la puerta de la cocina. Eso no es una sombra."],
	["Entre el primer plato y el segundo. Abel fue a la cocina a por agua, y ya había alguien.", "Un frasco, junto a nuestra olla. Pastillas. Solo repetí yo. Por eso caí el primero."],
	["Inés, en el vestíbulo. Está cerrando el armario. Yo estoy dentro.", "Se quedó atrás para esconderme."],
	["Inés otra vez. Baja al sótano, sola.", "Detrás, a lápiz: «3:10. Va por Tomás». ¡Está abajo!"],
	["Esta no la hizo Abel.", "Le dio la vuelta a la cámara para ver qué era. Por eso saltaba el flash. No era Abel quien pedía ayuda."],
]

var juego: Node3D
var partida: GwPartida
var re: GwRelato
var abel_p := Vector3.INF
var _abel: Node3D
var _cam_n: Node3D
var _carrete: Node3D
var _t_abel := 0.0
var _t := 0.0
var _oye_ella := 0.0        # cuánto ha notado la madre a Evan en su cuarto
var _aviso_ella := false
var _t_destello := -1.0
var _horq: Node3D

func construir(j: Node3D, p: GwPartida, r: GwRelato) -> void:
	juego = j
	partida = p
	re = r
	var d: Dictionary = juego.puertas.por_id(PUERTA_T)
	if not d.is_empty():
		d["cerrojo"] = {}
		juego.puertas._poner(d, 0.0)
		d["abierta"] = false
		d["suya"] = true
		d["llave_de"] = "llave de la torre"
		d["por"] = "La puerta de la torre. Cerrada con llave."
		_placa(d)
	_poner_abel()

## La placa esmaltada, en la hoja, por el lado de la buhardilla.
func _placa(d: Dictionary) -> void:
	var c: Vector3 = juego.puertas.centro(d)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.4, 0.187)
	q.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://greywood/texturas/placa_torre.jpg")
	m.albedo_color = Color(0.42, 0.41, 0.38)
	m.roughness = 0.45
	q.material_override = m
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pi: Node3D = d["nodos"][0]["piv"]
	pi.get_child(0).add_child(q)
	q.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(c.x, 7.9 + 1.52, c.z - 0.045))

func _poner_abel() -> void:
	# contra la pared, en el rincón del fondo de la torre
	var w := juego.get_world_3d().direct_space_state
	var o := TORRE_Q + Vector3(0, 0.9, 0)
	var mejor := 0.0
	var n := Vector3.FORWARD
	for i in 24:
		var dir := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 24.0)
		if dir.z < 0.35 or dir.x < 0.1:
			continue
		var r := w.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + dir * 9.0, 1))
		if r.is_empty():
			continue
		var l := o.distance_to(r["position"])
		if l > mejor and l > 1.4:
			mejor = l
			n = Vector3(r["normal"].x, 0, r["normal"].z).normalized()
			abel_p = Vector3(r["position"].x, 7.9, r["position"].z) + n * 0.22
	if abel_p == Vector3.INF:
		abel_p = TORRE_Q + Vector3(1.5, 0, 1.5)
	var yaw := atan2(n.x, n.z)
	_abel = re._pon("greywood/amigos/abel", abel_p, yaw)
	re._enfria(_abel)
	var b := Basis(Vector3.UP, yaw)
	_cam_n = re._pon("zarek/objetos/s_polaroid", abel_p + b * Vector3(0.0, 0.42, 0.36), yaw)
	for mi in _cam_n.find_children("*", "MeshInstance3D", true, false):
		for i in (mi as MeshInstance3D).mesh.get_surface_count():
			var m := (mi as MeshInstance3D).get_active_material(i)
			if m is BaseMaterial3D:
				m = m.duplicate()
				(m as BaseMaterial3D).albedo_color = Color(0.3, 0.29, 0.27)
				(mi as MeshInstance3D).set_surface_override_material(i, m)
	_carrete = re._pon("greywood/hogar/carrete", abel_p + b * Vector3(0.62, 0.0, 0.5), yaw + 1.0)
	re._charco3(abel_p + b * Vector3(0.05, 0.012, 0.45), 1.2, "sangre_charco_1")
	re._charco3(abel_p + b * Vector3(-0.35, 0.013, 1.0), 0.8, "sangre_salpicadura_2")

func montar_fase() -> void:
	var f := re.fase
	if f >= F.CUNA:
		_abre_cuarto()
	var h: GwHistoria = juego.historia
	if h.tiene("cámara de Abel"):
		_cam_n.visible = false
		_carrete.visible = false
	if h.tiene("llave de la torre"):
		juego.puertas.por_id(PUERTA_T)["libre"] = true

func _abre_cuarto() -> void:
	for id in [PUERTA_M, PUERTA_V]:
		var d: Dictionary = juego.puertas.por_id(id)
		d["atrancada"] = false

# ================================================================================================== el flash
## Damian está arriba, en la torre, cuando Evan vuelve al vestíbulo: por eso la casa está tan callada.
const DIA_TORRE := [
	["2", Vector2(-10.4, 6.6), Vector2(-9.0, 9.0), "mirar", 400.0],
]
func al_volver() -> void:
	var dm: GwDamian = juego.damian
	dm.dia = DIA_TORRE
	dm.vivir(0)

func _salta() -> void:
	re.hechos["flash"] = true
	_t_destello = 0.0
	if juego.ambiente:
		juego.ambiente.callar(4.0)

func _destello_tick(delta: float) -> void:
	if _t_destello < 0.0:
		return
	var a := _t_destello
	_t_destello += delta
	for q in [0.6, 3.4]:
		if a < q and _t_destello >= q:
			_luz(Vector3(-0.8, 8.6, -1.2), 9.0 if q < 1.0 else 6.0)
			_luz(Vector3(-2.2, 11.0, 0.5), 5.0)
			ZarekSonido.en(juego, "camara", TORRE_Q + Vector3(0, 1, 0), 8.0, 60.0, 0.8)
			partida.vibrar(30, 0.4)
	if a < 1.6 and _t_destello >= 1.6:
		juego.aviso("Una luz blanca, arriba del todo. Un flash.")
	if a < 5.0 and _t_destello >= 5.0:
		juego.aviso("¡Abel! No suelta la cámara ni para dormir. Él estaba despierto: tiene que saber dónde está Inés.")
		re._a(F.FLASH)
	if a < 9.0 and _t_destello >= 9.0:
		_t_destello = -1.0
		juego.damian.dia = GwDamian.DIA
		juego.damian.manda(1)
		partida.consejo("baja", "Alguien baja por la escalera. Escóndete y deja que pase.")

func _luz(p: Vector3, e: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(0.92, 0.95, 1.0)
	l.light_energy = 0.0
	l.omni_range = 13.0
	add_child(l)
	l.global_position = p
	var tw := create_tween()
	tw.tween_property(l, "light_energy", e, 0.03)
	tw.tween_property(l, "light_energy", 0.0, 0.3)
	tw.tween_callback(l.queue_free)

# ================================================================================================== lo que se toca
func puntos() -> Array:
	var r := []
	var h: GwHistoria = juego.historia
	if re.fase == F.TORRE and re.hechos.has("abel") and not h.tiene("cámara de Abel") and re.mis.hecha("camara"):
		r.append(re._pt("camara", _cam_n.global_position + Vector3(0, 0.05, 0), "COGER LA CÁMARA", 2.2, 0.3))
	if re.fase == F.REVELAR and re.hechos.has("tiras") and not re.hechos.has("golpe"):
		_cuelga()
		r.append(re._pt("tiras", _tira["c"] - Vector3(0, 0.1, 0), "ORDENAR LAS FOTOS", 2.3, 0.2))
	return r

func usar(o: Dictionary) -> bool:
	match String(o["id"]):
		"tiras":
			_ordena()
			return true
		"camara":
			if juego.evan:
				juego.evan.mano.coger(_cam_n)
			_cam_n.visible = false
			_carrete.visible = false
			juego.historia._dar("cámara de Abel")
			partida.bombillas = 6
			juego.aviso("Su instantánea. Quedan seis fotos. Y un carrete, el de la otra: lo tenía en el puño.")
			get_tree().create_timer(5.5, false).timeout.connect(func():
				juego.aviso("Tres bandejas, papel, un farol rojo. Damian revela aquí. Pero el farol no enciende: a la torre no le llega luz.")
				partida.consejo("camara", "CÁMARA para mirar por el visor. FLASH para deslumbrar a quien tengas delante."))
			re._a(F.LUZ)
			return true
	return false

func puerta_cerrada(id: String) -> void:
	if id == PUERTA_T and re.fase == F.FLASH:
		re.hechos["placa"] = true
		get_tree().create_timer(2.6, false).timeout.connect(func(): juego.aviso("«La otra llave está en la caja fuerte de mi despacho». El despacho está abajo, junto al salón."))
		if juego.ambiente:
			ZarekSonido.en(juego, "gw_clic", TORRE_Q, -6.0, 8.0)
		re._a(F.CAJA)

# ------------------------------------------------------------------------------------------ los acertijos (acertijos.gd)
## Qué acertijos se pueden tocar ahora.
func vale(id: String) -> bool:
	match id:
		"caja":
			return re.fase in [F.CAJA, F.CUNA, F.ABRIR]
		"cuna":
			return re.fase >= F.CAJA
		"fusibles":
			return re.fase == F.LUZ
		"fusible":
			return re.fase == F.LUZ
		"cuaderno":
			return re.fase >= F.LUZ
		"revelado":
			return re.fase in [F.LUZ, F.REVELAR] and not re.hechos.has("tiras")
	return false

func visto(id: String) -> void:
	match id:
		"caja":
			if re.fase == F.CAJA:
				re._a(F.CUNA)
				_abre_cuarto()
				get_tree().create_timer(0.5, false).timeout.connect(func():
					juego.aviso("«Día, mes y año del niño. Los grabé en su cuna». La cuna. En el cuarto donde suenan los pasos."))
		"cuna":
			if re.fase in [F.CAJA, F.CUNA]:
				re._a(F.ABRIR)

func premio(id: String) -> void:
	match id:
		"caja":
			juego.historia._dar("llave de la torre")
			juego.puertas.por_id(PUERTA_T)["libre"] = true
			juego.historia.leer("documentos del padre")
			juego.aviso("La llave de la torre.")
			re._a(F.TORRE)
		"fusibles":
			juego.aviso("Los hilos se calientan. La torre ya tiene luz.")
			if juego.interior:
				juego.interior.parpadear("Instalaciones", 1.6)
			re._a(F.REVELAR)
			get_tree().create_timer(3.5, false).timeout.connect(func(): juego.damian.llamar(partida.acertijos.sitios["fusibles"]))
		"revelado":
			re.hechos["tiras"] = true
			partida._obj = "-"
			_cuelga()
			get_tree().create_timer(0.8, false).timeout.connect(_ordena)

# ------------------------------------------------------------------------------------------ las fotos, en orden
## Cinco fotos mojadas en una cuerda, tal como han salido. Abel escribía detrás, a lápiz. Qué pasó primero lo tiene que decir quien mira.
const DETRAS := ["Detrás, a lápiz: «Antes de que lloviera».", "Detrás, a lápiz: «Primera ronda. Nadie se quema los dedos como Tomás».", "Detrás, a lápiz: «Voy a por agua antes de que Evan repita. ¿Quién ha dejado entrar a ese?».",
	"Detrás, a lápiz: «No se despierta. Lo esconde ahí».", "Detrás, a lápiz: «3:10. Va por Tomás. Le he dicho que no baje»."]
var _tira := {}
func _cuelga() -> void:
	if not _tira.is_empty():
		return
	var m: Vector3 = partida.acertijos.sitios.get("revelado", TORRE_Q)
	var v: Vector3 = TORRE_Q - m
	v.y = 0.0
	v = v.normalized() if v.length() > 0.1 else Vector3.BACK
	var u := Vector3.UP.cross(v)
	var c := m + Vector3(0, 0.62, 0) + v * 0.05
	var ms: GwMisiones = re.mis
	var no := [ms.cable(ms.comba(c - u * 0.95, c + u * 0.95, 0.05, 18), 0.0022, "cuerda")]
	var b := Basis(u, Vector3.UP, v)
	var ns := []
	var si := []
	for i in 5:
		var h := c + u * (-0.56 + 0.28 * i) - Vector3(0, 0.05 * sin((0.195 + 0.147 * i) * PI) + 0.012, 0)
		si.append({"p": h - Vector3(0, 0.1, 0)})
		no.append(ms.pon("pinza", h + v * 0.004, atan2(v.x, v.z)))
	for i in 5:
		var n := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.232, 0.174)
		n.mesh = q
		var mt := StandardMaterial3D.new()
		mt.albedo_texture = load(FOTOS % (i + 1))
		mt.albedo_color = Color(0.72, 0.66, 0.6)
		mt.roughness = 0.35
		mt.emission_enabled = true
		mt.emission_texture = mt.albedo_texture
		mt.emission = Color(0.42, 0.3, 0.25)
		mt.emission_energy_multiplier = 0.35
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		n.material_override = mt
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(n)
		n.global_basis = b
		ns.append(n)
		no.append(n)
	_tira = {"n": ns, "s": si, "c": c, "v": v, "no": no, "en": [2, 4, 1, 0, 3]}
	for i in 5:
		(ns[i] as Node3D).global_position = si[_tira["en"][i]]["p"]

func _ordena() -> void:
	if _tira.is_empty() or re.hechos.has("golpe"):
		return
	var c: Vector3 = _tira["c"]
	var v: Vector3 = _tira["v"]
	var pz := []
	for i in 5:
		pz.append({"n": _tira["n"][i], "txt": DETRAS[i], "lejos": 0.26})
	re.mis.c.tablero({"piezas": pz, "sitios": _tira["s"], "en": (_tira["en"] as Array).duplicate(), "ojo": c + v * 1.0 + Vector3(0, -0.02, 0), "mira": c - Vector3(0, 0.11, 0), "alza": v * 0.03,
		"txt": "¿Qué pasó primero? Toca una foto para verla de cerca", "cambia": func(): _tira["en"] = re.gesto.en.duplicate(); ZarekSonido.en(juego, "gw_papeles", c, -16.0, 5.0, 1.4),
		"sol": [0, 1, 2, 3, 4], "bien": func(en: Array) -> bool: return en == [0, 1, 2, 3, 4], "mal": func(en: Array): re.mis.c.fallo(en, [0, 1, 2, 3, 4]),
		"deja": func():
			if -1 in _tira["en"]:
				_tira["en"] = [2, 4, 1, 0, 3]
			for i in 5:
				(_tira["n"][i] as Node3D).global_position = _tira["s"][_tira["en"][i]]["p"],
		"fin": func():
			juego.aviso("Ahora sí. Así fue.")
			get_tree().create_timer(1.4, false).timeout.connect(func(): _ver_fotos(0))}, c + v * 0.7 + Vector3(0, 0.25, 0), 0.5)

func _ver_fotos(i: int) -> void:
	if i >= TEXTOS.size():
		_golpe()
		return
	re.no_guarda = true
	var tex: Texture2D = load(FOTOS % (i + 1)) if ResourceLoader.exists(FOTOS % (i + 1)) else null
	if tex == null:
		_ver_fotos(i + 1)
		return
	if i == TEXTOS.size() - 1:
		ZarekSonido.en(juego, "damian_resp", juego.player.camera.global_position + juego.player.global_basis.z * 1.5, -6.0, 8.0, 0.8)
		partida.vibrar(200, 0.8)
	partida.foto.ver(tex, TEXTOS[i], func(): _ver_fotos(i + 1))

# ================================================================================================== el golpe
## Se va la luz en toda la casa, algo revienta la puerta de la madre y, si Evan tenía un refugio, ya no lo tiene.
func _golpe() -> void:
	re.hechos["golpe"] = true
	var ma: GwMadre = juego.madre
	_corta()
	ZarekSonido.en(juego, "interruptor", TORRE_Q, 4.0, 40.0, 0.5)
	partida.vibrar(300, 1.0)
	if juego.ambiente:
		juego.ambiente.callar(6.0)
	juego.aviso("La luz. Se ha ido en toda la casa.")
	var c: Vector3 = juego.puertas.centro(juego.puertas.por_id(PUERTA_M))
	var tt := get_tree()
	tt.create_timer(4.0, false).timeout.connect(func():
		ZarekSonido.en(juego, "madre_grito" if ZarekSonido.hay("madre_grito") else "gemido", c, 10.0, 70.0, 0.8)
		partida.vibrar(400, 0.9))
	tt.create_timer(6.2, false).timeout.connect(func():
		ZarekSonido.en(juego, "portazo", c, 10.0, 70.0, 0.7)
		var d: Dictionary = juego.puertas.por_id(PUERTA_M)
		if not d["abierta"]:
			juego.puertas.abrir(d, true, c + Vector3(-1, 0, 0))
		if juego.evan:
			juego.evan.asustar(1.6)
		suelta_madre()
		if not partida.prueba or re.miedo.en_prueba:
			re.miedo.sube_a_verte()
		juego.aviso("Una puerta, dos plantas más abajo. Y pasos. No son los de él. Suben."))
	tt.create_timer(12.0, false).timeout.connect(func():
		re.tocar_radio()
		juego.aviso("La radio de Inés. Está en el sótano. ¡Está viva!")
		re.no_guarda = false
		re._a(F.INES)
		_rompe_refugio()
		partida.guardar())

func _corta() -> void:
	juego.elec.averia = true
	juego.elec.corriente = false
	juego.elec._poner_cuchillas(false)
	juego.interior.corriente = false
	juego.interior.aplicar_estado()

func suelta_madre() -> void:
	var ma: GwMadre = juego.madre
	partida.recuerda = true
	ma.mansa = false
	ma.cambia_dominio(GwMadre.ARRIBA)
	ma.t_proxima = 45.0
	partida.consejo("ella", "Es ella. Si te coge, toca la pantalla deprisa para soltarte: una vez se puede; mientras te arda la cara, no. La luz de una lámpara, una llama o el flash la paran. La linterna, no.")

## El refugio: lo revuelve Damian mientras Evan está en la torre (se le oye). Se puede volver a arreglar.
func _rompe_refugio() -> void:
	var rf: GwRefugio = partida.refugio
	if rf.hecho.is_empty():
		return
	rf.destrozar()

# ================================================================================================== cada fotograma
func tick(delta: float) -> void:
	_t += delta
	_destello_tick(delta)
	var pl: AetherPlayerFP = juego.player
	var p := pl.global_position
	match re.fase:
		F.CASA:
			if not re.hechos.has("flash") and p.y > 0.4 and p.y < 2.0 and p.z > 1.5 and p.z < 9.0 and p.x > -4.0 and p.x < 3.0:
				_salta()
		F.TORRE:
			_abel_tick(delta, p)
		F.LUZ:
			_olla_tick(delta)
	if re.fase in [F.CUNA, F.ABRIR, F.CAJA] and not partida.recuerda:
		_cuarto_tick(delta, p)

func _abel_tick(delta: float, p: Vector3) -> void:
	if re.hechos.has("abel") or p.y < 7.0:
		return
	var pl: AetherPlayerFP = juego.player
	var c := abel_p + Vector3(0, 0.55, 0)
	var v := c - pl.camera.global_position
	if _t_abel <= 0.0:
		if v.length() < 7.0 and (juego.flash.visible or v.length() < 2.8) and (-pl.camera.global_basis.z).dot(v.normalized()) > 0.88 and partida.foto._visible_en_camara(c, 7.0):
			_t_abel = 0.01
			if juego.evan:
				juego.evan.asustar(1.3)
			if juego.ambiente:
				juego.ambiente.callar(6.0)
			partida.vibrar(200, 0.8)
		return
	_t_abel += delta
	if _t_abel > 2.4:
		re.hechos["abel"] = true
		juego.aviso("Abel. Está frío. Lleva horas aquí.")
		get_tree().create_timer(5.0, false).timeout.connect(func():
			juego.aviso("Entonces… ¿quién ha hecho la foto?")
			partida.guardar())

# ------------------------------------------------------------------------------------------ el cuarto, con ella dentro
## No persigue todavía, pero si se da cuenta, llama. Oye los pasos y ve la linterna; agachado y a oscuras, no.
func _cuarto_tick(delta: float, p: Vector3) -> void:
	var ma: GwMadre = juego.madre
	var dentro := p.y > 4.0 and p.y < 6.0 and p.x < -4.1 and p.z > 2.0
	if not dentro:
		_oye_ella = maxf(0.0, _oye_ella - delta * 0.2)
		_aviso_ella = false
		return
	if not re.hechos.has("cuarto"):
		re.hechos["cuarto"] = true
		juego.aviso("Está aquí. De espaldas. No se mueve.")
		partida.consejo("cuarto", "Agachado y con la linterna apagada no te oye. No te pongas delante de ella.")
	var pl: AetherPlayerFP = juego.player
	var v := pl.camera.global_position - ma.global_position - Vector3(0, 1.4, 0)
	var d := Vector2(v.x, v.z).length()
	v.y = 0.0
	var frente := ma.global_basis.z.dot(v.normalized())
	var anda := Vector2(pl.velocity.x, pl.velocity.z).length()
	var k := 0.0
	if anda > 0.3 and not pl.crouching:
		k += 0.34 if not pl.running else 1.1
	if juego.flash.visible:
		k += 0.16 + (0.5 if (-pl.camera.global_basis.z).dot(-v.normalized()) > 0.85 else 0.0)
	if frente > 0.35 and d < 5.0:
		k += 0.55 * (0.5 if pl.crouching else 1.0)
	if d < 1.5:
		k += 0.5
	k += 0.7 * ma.mira_fijo          # la nota, la mirada
	k *= lerpf(1.3, 0.5, clampf(d / 6.0, 0.0, 1.0)) * float([0.7, 1.0, 1.25, 1.5][partida.dif])
	if partida.tiempo - partida._t_tocado < 100.0:      # acaba de cogerte: esta vez le cuesta más darse cuenta
		k *= 0.35
	_oye_ella = clampf(_oye_ella + (k if k > 0.0 else -0.16) * delta, 0.0, 1.0)
	partida.ella_cerca = maxf(partida.ella_cerca, _oye_ella * 0.8)
	if _oye_ella > 0.5 and not _aviso_ella:
		_aviso_ella = true
		ma.model.haz("gira_cabeza", 0.3)
		ZarekSonido.en(juego, "gw_crujido_casa", ma.global_position + Vector3(0, 1.4, 0), 0.0, 10.0, 1.4)
		if juego.evan:
			juego.evan.asustar(0.8)
		if juego.ambiente:
			juego.ambiente.callar(3.0)
		juego.aviso("Ha dejado de moverse. No respires.")
	elif _oye_ella < 0.25:
		_aviso_ella = false
	if _oye_ella >= 1.0:
		_oye_ella = 0.3
		juego.aviso("Tira del cordón. No suena. Pero ella sabe que estoy aquí. ¡Fuera!" if re.hechos.has("muda") else "La campanilla. ¡Fuera!")
		for i in 4:
			get_tree().create_timer(i * 0.5, false).timeout.connect(func(): ZarekSonido.en(juego, "impacto_tela" if re.hechos.has("muda") else "gw_campanilla_sola", ma.global_position + Vector3(0, 1.2, 0), 0.0 if re.hechos.has("muda") else 8.0, 60.0, 0.95))
		partida.vibrar(250, 1.0)
		ma.mansa = false
		ma.t_proxima = 0.0
		ma._nota = 2.0
		if not re.hechos.has("muda"):          # con la campanilla envuelta (mis_b.gd) no se entera nadie
			juego.damian.llamar(Vector3(-2.4, 4.43, 5.5))
		get_tree().create_timer(14.0, false).timeout.connect(func():
			if not partida.recuerda:
				ma.mansa = true)

# ------------------------------------------------------------------------------------------ la olla
## Mientras Evan busca los fusibles, Damian baja con un paquete y lo echa en la olla. Quien lo ve, lo ve.
var _t_olla := 0.0
var _echa := false
func _olla_tick(delta: float) -> void:
	var dm: GwDamian = juego.damian
	if re.hechos.has("carne"):
		return
	_t_olla += delta
	# si algo le distrajo por el camino (te oyó, fue a mirar), al volver a lo suyo sigue llevando la carne a la olla
	if _echa and _t_olla > 4.0 and dm.estado == GwDamian.S.PATRULLA and String(dm._cita.get("que", "")) != "olla" and dm.tarea.is_empty() and not dm._vuelta.has("cita"):
		_echa = false
		_t_olla = 9.0
	if not _echa and _t_olla > 8.0 and dm.estado == GwDamian.S.PATRULLA and juego.player.global_position.y < 3.5:
		_echa = true
		_t_olla = 0.0
		dm._cita = {"lv": "0", "p": Vector3(7.7, 0.8, -7.7), "m": Vector2(7.0, -8.42), "que": "olla", "t": 26.0}
		dm._t_cita = 0.0          # (si llevaba rato con lo de antes, lo dejaba a medio camino: se iba al sótano sin echar nada)
		dm.tarea = {}
		dm._cur = ""
	# (desde la torre son noventa segundos andando: mientras vaya hacia allí no se le vuelve a mandar, que lo dejaba a medias al llegar)
	var va: bool = dm.estado == GwDamian.S.PATRULLA and "olla" in [String(dm._cita.get("que", "")), String(dm.tarea.get("que", ""))]
	if _echa and _t_olla > (240.0 if va else 90.0):
		_echa = false
		_t_olla = 0.0
	if not dm.tarea.is_empty() and String(dm.tarea["que"]) == "olla":
		var c := GwRelato.OLLA + Vector3(0, 0.2, 0)
		var pl: AetherPlayerFP = juego.player
		if pl.camera.global_position.distance_to(c) < 11.0 and partida.foto._visible_en_camara(dm.global_position + Vector3(0, 1.4, 0), 11.0):
			_t_abel += delta
			if _t_abel > 2.0:
				_t_abel = 0.0
				re.hechos["carne"] = true
				juego.aviso("Está echando algo a la olla. A trozos. La nuestra no llevaba carne." if re.comido > 0 else "Está echando algo a la olla. A trozos.")
				partida.guardar()
