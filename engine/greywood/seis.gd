extends Node3D
class_name GwSeis
## PARTE SEIS, LAS CUATRO. La despensa abierta (lo que había en la olla), el último eslabón, la puerta abierta y la radio
## que suena más abajo: irse o bajar se decide andando. Sobre el sello está Inés, muerta desde antes de que Evan
## despertara. Azmoreth quiere a los dos últimos Varne en la piedra: hay que apartarla a ella, empaparlo todo, ponerse
## encima, dejar que venga, clavarla con el flash y prenderle fuego. Damian llega, suelta el hacha y la abraza. Y la
## hoguera de las guardianas, encendida otra vez, abre el humo hacia la cueva: por ahí se sale, al amanecer.

const F := GwRelato.F
const C := Vector3(-0.5, -8.0, -36.6)
const LOSA := "-2:-0.5:-30"
const HOGAR := Vector3(3.0, -8.0, -39.7)
const APARTE := Vector3(-4.7, -8.0, -34.2)       # adonde se la lleva
const DESP := Vector3(4.5, 0.8, -6.9)
const REGUEROS := [Vector3(-1.6, 0, 0.9), Vector3(1.7, 0, 0.4), Vector3(0.1, 0, -1.7)]
enum E { NADA, ARDE, ENTRA, SUELTA, ABRAZO, FIN }

var juego: Node3D
var partida: GwPartida
var re: GwRelato
var ines: Node3D
var esc: int = E.NADA
var tf := 0.0
var _hito := 0
var _fuegos: Array = []
var _echado := 0             # regueros de gasolina
var _mojado: Array = []
var _hoguera := {}
var _lena: Node3D
var _hacha: Node3D
var _luz_d: OmniLight3D
var _t := 0.0
var _t_ve := 0.0
var _t_piedra := 0.0
var _t_radio := 0.0
var _temblor := 0.0
var _salio := false

func construir(j: Node3D, p: GwPartida, r: GwRelato) -> void:
	juego = j
	partida = p
	re = r
	ines = re._pon("greywood/amigos/ines", C + Vector3(0, 0.045, 0), PI)
	re._enfria(ines)
	_despensa()
	_poner_hogar()
	# la despensa, cerrada hasta el final
	for id in ["0:3:-7", "0:6:-7"]:
		re._cierra(id, {"atrancada": true, "por": "Cerrada con llave. Por debajo sale frío, y un olor dulce."})
	juego.historia.marcas["sello"] = false

const MESA := Vector3(4.75, 1.742, -5.55)      # la tapa de la mesa de la despensa
const BANDEJA := Vector3(4.5, 0.8, -8.18)
## Todavía humea: lo ha sacado hace nada.
func _vapor(p: Vector3) -> void:
	var v := CPUParticles3D.new()
	v.amount = 9
	v.lifetime = 2.6
	v.direction = Vector3.UP
	v.spread = 9.0
	v.gravity = Vector3(0, 0.03, 0)
	v.initial_velocity_min = 0.09
	v.initial_velocity_max = 0.16
	v.scale_amount_min = 0.7
	v.scale_amount_max = 1.5
	v.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	v.emission_box_extents = Vector3(0.08, 0.01, 0.16)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.75, 0.72, 0.68, 0.0), Color(0.75, 0.72, 0.68, 0.10), Color(0.75, 0.72, 0.68, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	v.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.18)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.disable_fog = true
	var t := GradientTexture2D.new()
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	var g2 := Gradient.new()
	g2.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	t.gradient = g2
	m.albedo_texture = t
	q.material = m
	v.mesh = q
	add_child(v)
	v.global_position = p

## Lo de ellos, colgado y ordenado. Y la mesa.
func _despensa() -> void:
	var mu := "greywood/hogar/"
	# nada suelto donde van la mesa y la caja
	var sitio := AABB(Vector3(MESA.x - 1.3, 0.7, MESA.z - 0.65), Vector3(2.6, 1.6, 1.3))
	var sitio2 := AABB(Vector3(BANDEJA.x - 0.6, 0.7, BANDEJA.z - 0.5), Vector3(1.2, 1.4, 1.0))
	if juego.fisica:
		for rb in juego.fisica.cuerpos.duplicate():
			if is_instance_valid(rb) and (sitio.has_point(rb.global_position) or sitio2.has_point(rb.global_position)):
				juego.fisica.cuerpos.erase(rb)
				(rb as Node).queue_free()
	var me := re._pon("zarek/kit/mesa_carnicero", Vector3(MESA.x, 0.8, MESA.z), 0.0)
	if me:
		for mi in me.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = juego.material("mueble")
	juego._caja(Vector3(MESA.x, 1.27, MESA.z), Vector3(2.3, 0.94, 0.94))
	juego._caja(BANDEJA + Vector3(0, 0.28, 0), Vector3(0.62, 0.56, 0.5))
	if juego.damian and juego.damian.camino:
		juego.damian.camino.tapa("0", Rect2(MESA.x - 1.15, MESA.z - 0.47, 2.3, 0.94))
		juego.damian.camino.tapa("0", Rect2(BANDEJA.x - 0.31, BANDEJA.z - 0.25, 0.62, 0.5))
	# Tomás. Lo que no ha usado todavía, en la mesa; lo que ya está hecho, en la bandeja, encima de una caja
	re._enfria(re._pon("greywood/amigos/tomas_mesa", MESA, 0.0))
	var tajo := re._pon("zarek/objetos/obj_meat_cleaver", MESA + Vector3(0.18, 0.0, 0.36), 0.8)
	if tajo:
		tajo.name = "Tajo"
	var caja_ := re._pon("zarek/muebles/wooden_crate_01", BANDEJA - Vector3(0, 0.0, 0), 0.12)
	var alto := BANDEJA.y
	if caja_:
		var cc := GwPuertas._caja(caja_)
		caja_.scale = Vector3(0.66 / maxf(0.05, cc.size.x), 0.56 / maxf(0.05, cc.size.y), 0.52 / maxf(0.05, cc.size.z))
		caja_.global_position.y = BANDEJA.y - cc.position.y * caja_.scale.y
		alto = BANDEJA.y + 0.56
	re._pon("zarek/kit/bandeja", Vector3(BANDEJA.x, alto, BANDEJA.z), PI / 2)
	re._pon("greywood/amigos/tomas_asado", Vector3(BANDEJA.x, alto + 0.012, BANDEJA.z), PI / 2 + 0.1)
	_vapor(Vector3(BANDEJA.x, alto + 0.12, BANDEJA.z))
	for q in [["greywood/objetos/o_mochila", Vector3(3.45, 0.8, -5.5), 0.6], ["zarek/objetos/ropa_old_dirty_boots", Vector3(3.5, 0.8, -6.7), 2.9], ["zarek/objetos/ropa_worn_vagabond_women_leather_", Vector3(3.4, 0.8, -8.2), 1.5], ["greywood/objetos/o_cartera", Vector3(5.62, 1.745, -5.25), 0.3], ["greywood/objetos/o_movil", Vector3(5.72, 1.745, -5.42), 1.7]]:
		re._pon(q[0], q[1], q[2])
	for q in [[mu + "abrigo", Vector3(3.12, 2.45, -8.0), PI / 2], [mu + "abrigo", Vector3(3.12, 2.45, -6.05), PI / 2]]:
		re._pon(q[0], q[1], q[2])
	var ra: GwRastros = juego.rastros
	if ra:
		ra._suelo("0", "sangre_charco_2", 4.8, -5.9, 1.2, 1.2, 0.9, GwRastros.FRESCA)
		ra._suelo("0", "sangre_salpicadura_3", 4.2, -6.6, 1.1, 1.1, 2.2, GwRastros.FRESCA)
		ra._cerrar_grupos()
	_luz_d = OmniLight3D.new()
	_luz_d.light_color = Color(1.0, 0.66, 0.36)
	_luz_d.omni_range = 5.5
	_luz_d.visible = false
	add_child(_luz_d)
	_luz_d.global_position = Vector3(5.2, 2.0, -5.7)

## Un círculo de piedras negras de hollín, con leña vieja: tres siglos encendido, cien años apagado.
func _poner_hogar() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var mt: Material = juego.material("piedra")
	for i in 11:
		var a := TAU * i / 11.0
		var n: Node3D = re._pon("greywood/objetos/g_menhir", HOGAR + Vector3(cos(a) * 0.72, -0.05, sin(a) * 0.72), rng.randf() * TAU)
		if n:
			var c := GwPuertas._caja(n)
			n.scale = Vector3.ONE * (rng.randf_range(0.26, 0.36) / maxf(0.05, c.size.y))
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = mt
	_lena = re._pon("zarek/objetos/obj_dry_firewood", HOGAR + Vector3(0, 0.02, 0), 0.6)
	if _lena:
		var c := GwPuertas._caja(_lena)
		_lena.scale = Vector3.ONE * (0.95 / maxf(0.05, maxf(c.size.x, c.size.z)))

func montar_fase() -> void:
	var f := re.fase
	if f >= F.DESPENSA:
		_abre_despensa()
	if f >= F.DECIDE:
		_abre_principal(false)
		juego.historia.marcas["sello"] = true
	if f > F.PREPARA or (f == F.PREPARA and re.hechos.has("apartada")):      # al cargar antes de sacarla, seguía faltando de la piedra
		ines.global_position = APARTE
		ines.rotation.y = 0.4
	_echado = int(re.hechos.get("regueros", 0))
	for i in _echado:
		_charca(i)
	if f == F.ARDE or f == F.HOGUERA:
		re.fase = F.ATRAE         # el fuego se repite entero
		re.hechos.erase("arde")

func _abre_despensa() -> void:
	for id in ["0:3:-7", "0:6:-7"]:
		var d: Dictionary = juego.puertas.por_id(id)
		d["atrancada"] = false
	var d: Dictionary = juego.puertas.por_id("0:3:-7")
	if not d["abierta"]:
		juego.puertas._poner(d, 1.75)
		d["abierta"] = true
	_luz_d.visible = true
	_luz_d.light_energy = 1.7

# ================================================================================================== lo que se toca
func puntos() -> Array:
	var r := []
	match re.fase:
		F.ESLABON:
			if int(partida.inventos.llevo["aceite"]) > 0 and re.aceite == 0:
				r.append(re._pt("aceitar", GwRelato.CADENA, "ACEITAR LA CIZALLA", 2.3, 0.2))
			else:
				r.append(re._pt("cortar", GwRelato.CADENA, "CORTAR LA CADENA", 2.3, 0.25))
		F.INES_S:
			r.append(re._pt("mano", ines.global_position + Vector3(0.3, 0.15, 0.2), "COGERLE LA MANO", 2.6, 0.3))
		F.PREPARA:
			if not re.hechos.has("apartada") and re.mis.hecha("cuerdas"):
				r.append(re._pt("apartar", ines.global_position + Vector3(0, 0.2, 0.4), "SACARLA DE AQUÍ", 2.6, 0.3))
			elif _echado < 3 and re.hechos.has("apartada"):
				for i in 3:
					if not re.hechos.has("reg%d" % i):
						r.append(re._pt("reg%d" % i, C + (REGUEROS[i] as Vector3) + Vector3(0, 0.1, 0), "EMPAPAR LA PIEDRA" if int(partida.inventos.llevo["gasolina"]) > 0 or re.hechos.has("abierto") else "HACE FALTA GASOLINA", 2.3, 0.4))
		F.ARDE_C:
			r.append(re._pt("cerilla", juego.madre.global_position + Vector3(0, 1.1, 0), "¡LA CERILLA!", 9.0, 0.05))
		F.HOGUERA:
			r.append(re._pt("hoguera", HOGAR + Vector3(0, 0.3, 0), "ENCENDER LA HOGUERA", 2.6, 0.4))
	if re.hechos.has("bidon_medio") and not re.hechos.has("bidon_cogido") and re.fase >= F.ZAPATO:
		r.append(re._pt("bidon", GwInes.GEN + Vector3(0.9, 0.2, 0.4), "COGER EL MEDIO BIDÓN", 2.1, 0.4))
	return r

func usar(o: Dictionary) -> bool:
	var id := String(o["id"])
	match id:
		"bidon":
			if not partida.inventos.cabe("gasolina"):
				juego.aviso("No me cabe. Tengo que dejar algo.")
				return true
			re.hechos["bidon_cogido"] = true
			partida.inventos.llevo["gasolina"] += 1
			ZarekSonido.en(juego, "chapoteo", o["p"], -10.0, 8.0, 1.2)
			if _bidon_n:
				_bidon_n.visible = false
			juego.aviso("Medio bidón. Para una sola cosa.")
			partida.guardar()
		"mano":
			_mano()
		"apartar":
			_aparta()
		"cerilla":
			_cerilla()
		"hoguera":
			_enciende_hoguera()
		_:
			if id.begins_with("reg"):
				_empapa(int(id.substr(3)))
			else:
				return false
	return true
var _bidon_n: Node3D

# ------------------------------------------------------------------------------------------ la despensa
func _despensa_tick(delta: float, p: Vector3) -> void:
	_luz_d.light_energy = 1.6 + sin(_t * 9.0) * 0.12 + sin(_t * 21.0) * 0.07
	if p.y < 0.5 or p.y > 2.5 or p.distance_to(DESP) > 3.4 or p.x < 2.9 or p.x > 6.1:
		return
	_t_ve += delta
	if _hito == 0 and _t_ve > 0.7:
		_hito = 1
		if juego.ambiente:
			juego.ambiente.callar(14.0)
		juego.aviso("Tomás. Está… está a trozos. Sobre la mesa.")
		if juego.evan:
			juego.evan.asustar(1.6)
	elif _hito == 1 and _t_ve > 5.6:
		_hito = 2
		juego.aviso("Y esto está asado. Es su pierna. Cortada en lonchas, como la carne de la olla.")
		partida.vibrar(200, 0.7)
	elif _hito == 2 and _t_ve > 10.4:
		_hito = 3
		re.hechos["verdad"] = true
		if re.comido > 0:
			juego.aviso("Yo comí de ahí.")
			partida.vibrar(600, 1.0)
			juego.player.shake(3.0)
			if juego.evan:
				juego.evan.asustar(1.6)
			ZarekSonido.en(juego, "aliento", juego.player.camera.global_position, 4.0, 10.0, 0.7)
		else:
			juego.aviso("No la toqué. No la toqué. Gracias a Dios, no la toqué.")
	elif _hito == 3 and _t_ve > 12.8 and re.sierra.en_despensa() and re.sierra._puede() and re.sierra.puerta():
		# no le da tiempo a pensarlo: la puerta se cierra
		_hito = 0
		_t_ve = 0.0
		re._a(F.ESLABON)
	elif _hito == 3 and _t_ve > 15.5:
		_hito = 0
		_t_ve = 0.0
		juego.aviso("Aquí no hay nada de Inés. Está viva. Tiene que estar viva. Primero, la puerta: cuando la encuentre, correremos.")
		re._a(F.ESLABON)

# ------------------------------------------------------------------------------------------ la puerta
## (relato.gd) El tercer eslabón.
func cadena_cortada() -> void:
	ZarekSonido.en(juego, "cadenas", GwRelato.CADENA + Vector3(0, -0.6, 0), 6.0, 40.0, 0.9)
	partida.vibrar(300, 1.0)
	_abre_principal(true)
	juego.historia.marcas["sello"] = true
	re._a(F.DECIDE)
	juego.aviso("La cadena cae. Aire. La puerta está abierta.")
	juego.damian.llamar(GwRelato.CADENA + Vector3(0, -1.1, -1.4))
	get_tree().create_timer(7.5, false).timeout.connect(func():
		re.tocar_radio()
		ZarekSonido.en(juego, "gw_clic", Vector3(-0.5, 0.0, 2.0), 0.0, 20.0, 0.6)
		juego.aviso("La radio. Más abajo que nunca. Debajo del sótano."))
	get_tree().create_timer(13.0, false).timeout.connect(func():
		juego.aviso("Puedo irme. O puedo bajar a por ella."))

func _abre_principal(anima: bool) -> void:
	var d: Dictionary = juego.puertas.por_id(GwRelato.PUERTA)
	d["cadena"] = false
	d["libre"] = true
	re.corte.quita()
	if anima:
		juego.puertas.abrir(d, true, Vector3(-0.5, 0.8, 7.0))
	elif not d["abierta"]:
		juego.puertas._poner(d, 1.5)
		d["abierta"] = true
	var s: Dictionary = juego.puertas.por_id(LOSA)
	s["libre"] = true
	if not s["abierta"]:
		juego.puertas._poner(s, 1.5)
		s["abierta"] = true
	var e: Dictionary = juego.puertas.por_id("-1:-0.5:-9")
	e["libre"] = true

func _decide_tick(delta: float, p: Vector3) -> void:
	_t_radio -= delta
	if _t_radio <= 0.0:
		_t_radio = 24.0
		if p.y < 6.0:
			re.tocar_radio()
	if p.z > 14.0 and p.y < 1.5 and p.y > -1.0 and not re.hechos.has("fuera1"):
		re.hechos["fuera1"] = true
		juego.aviso("La carretera está al final del camino. Si sigo andando, no vuelvo.")
	if p.z > 34.0 and p.y > -1.0 and not re.hechos.has("fuera2"):
		re.hechos["fuera2"] = true
		re.tocar_radio()
		juego.aviso("Tres toques. Cada vez más flojos. La estoy dejando aquí.")
	if p.z > 50.0 and p.y > -1.0:
		partida.final("huida")
	if p.y < -5.5 and p.z < -11.0:
		re._a(F.ABAJO)
		juego.aviso("Hace calor. Aquí abajo siempre ha hecho frío.")

# ------------------------------------------------------------------------------------------ Inés
func _abajo_tick(delta: float, p: Vector3) -> void:
	if p.z > -30.5 or p.y > -6.5:
		return
	var pl: AetherPlayerFP = juego.player
	var c := ines.global_position + Vector3(0, 0.25, 0)
	var v := c - pl.camera.global_position
	if _t_ve <= 0.0:
		if v.length() < 7.5 and (-pl.camera.global_basis.z).dot(v.normalized()) > 0.86:
			_t_ve = 0.01
			if juego.ambiente:
				juego.ambiente.callar(20.0)
			partida.vibrar(200, 0.6)
			pl.speed_mult = 0.6
		return
	_t_ve += delta
	if _t_ve > 2.6:
		_t_ve = 0.0
		juego.aviso("Inés.")
		partida.bombillas = maxi(partida.bombillas, 3)
		partida.inventos.llevo["cerillas"] = maxi(2, int(partida.inventos.llevo["cerillas"]))
		re._a(F.INES_S)

## Se arrodilla a su lado. Nada más.
func _mano() -> void:
	var q := ines.global_position
	var c := q + Vector3(0, 0.12, 0.0)
	re.no_guarda = true
	re.gesto.abrir({"id": "mano", "tipo": "quieto", "meta": 6.0, "fijo": true, "ojo": q + Vector3(0.55, 0.75, 0.55), "mira": c + Vector3(0, 0.0, -0.25), "txt": "No la sueltes",
		"fin": func():
			re.no_guarda = false
			juego.aviso("Está fría. Lleva así toda la noche. Desde antes de que yo despertara.")
			get_tree().create_timer(5.5, false).timeout.connect(func(): juego.aviso("No me llamaba. No me llamó nunca."))
			get_tree().create_timer(11.0, false).timeout.connect(func():
				juego.aviso("Los dos últimos, juntos, sobre la piedra. Solo le falto yo. Pues que venga a por mí.")
				re._a(F.PREPARA)),
		"deja": func(): re.no_guarda = false})

func _aparta() -> void:
	var a := ines.global_position
	var ry := ines.rotation.y
	re.gesto.abrir({"id": "apartar", "tipo": "tira", "dir": Vector2.DOWN, "meta": 3.6, "txt": "Llévatela de la piedra. Despacio", "snd": "gw_arrastre", "cada": 0.9, "vol": -10.0,
		"ojo": a, "mira": a,
		"camara": func() -> Transform3D:
			var c := ines.global_position
			var d := (APARTE - a).normalized()
			return Transform3D(Basis(), c + d * 1.25 + Vector3(0, 1.15, 0)).looking_at(c + Vector3(0, 0.1, 0) - d * 0.2, Vector3.UP),
		"al": func(k: float):
			ines.global_position = a.lerp(APARTE, k)
			ines.rotation.y = lerp_angle(ry, 0.4, smoothstep(0.0, 0.3, k)),
		"fin": func():
			re.hechos["apartada"] = true
			juego.player.global_position = APARTE + Vector3(-0.4, 0.05, 0.9)
			juego.aviso("Tú aquí. Esto no te va a tocar.")
			get_tree().create_timer(4.6, false).timeout.connect(func(): juego.aviso("La gasolina. En tres sitios, alrededor del círculo."))
			partida.guardar(),
		"deja": func():
			ines.global_position = a
			ines.rotation.y = ry})

func _empapa(i: int) -> void:
	if int(partida.inventos.llevo["gasolina"]) <= 0 and not re.hechos.has("abierto"):
		juego.aviso("Gasolina. En la sala de la caldera, junto al generador, dejé medio bidón.")
		return
	var c := C + (REGUEROS[i] as Vector3)
	if not re.hechos.has("abierto"):
		re.hechos["abierto"] = true
		partida.inventos.llevo["gasolina"] -= 1
	var ojo: Vector3 = juego.player.global_position
	var h := Vector3(ojo.x - c.x, 0, ojo.z - c.z).normalized()
	var bi: Node3D = re._pon("zarek/objetos/s_gasolina", c + h * 0.35 + Vector3(0, 0.75, 0), atan2(h.x, h.z) + PI / 2)
	var base := bi.global_transform
	var ch := _charca(i)
	ch.scale = Vector3.ONE * 0.05
	re.gesto.abrir({"id": "empapar", "tipo": "frota", "meta": 2.4, "ojo": c + h * 1.05 + Vector3(0, 1.45, 0), "mira": c + Vector3(0, 0.1, 0), "txt": "Échala por la piedra", "snd": "chapoteo", "cada": 0.5, "vol": -6.0,
		"al": func(k: float):
			ch.scale = Vector3.ONE * lerpf(0.05, 1.0, sqrt(k))
			bi.global_transform = base * Transform3D(Basis(Vector3.BACK, 1.5 * smoothstep(0.0, 0.2, k)), Vector3(sin(k * 19.0) * 0.12, 0, 0)),
		"fin": func():
			bi.queue_free()
			re.hechos["reg%d" % i] = true
			_echado += 1
			re.hechos["regueros"] = _echado
			if _echado < 3:
				partida.guardar()
				return
			juego.aviso("Ya está. Ahora, el cebo soy yo.")
			re._a(F.ATRAE),
		"deja": func():
			bi.queue_free()
			ch.queue_free()
			_mojado.erase(ch)})

func _charca(i: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2.5, 2.2)
	m.mesh = pm
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = load("res://zarek/terror/sangre_charco_%d.png" % (1 + i % 3))
	mt.albedo_color = Color(0.0, 0.0, 0.0, 0.62)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.roughness = 0.04
	mt.metallic_specular = 0.9
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_position = C + (REGUEROS[i] as Vector3) + Vector3(0, 0.03, 0)
	m.rotation.y = i * 2.1
	_mojado.append(m)
	return m

# ------------------------------------------------------------------------------------------ que venga
## De pie sobre la piedra, dos segundos: ella lo nota, esté donde esté, y entra por la losa, andando.
func _atrae_tick(delta: float, p: Vector3) -> void:
	var ma: GwMadre = juego.madre
	if not re.hechos.has("viene"):
		var enc := p.y < -6.5 and Vector2(p.x - C.x, p.z - C.z).length() < 1.5
		_t_piedra = _t_piedra + delta if enc else 0.0
		if _t_piedra > 0.4 and _hito == 0:
			_hito = 1
			ZarekSonido.en(juego, "gw_tension", C, 2.0, 40.0, 0.6)
			partida.vibrar(300, 0.6)
			juego.aviso("La piedra está tibia. Debajo hay algo que se da la vuelta.")
		if _t_piedra > 3.0:
			re.hechos["viene"] = true
			_hito = 0
			re.no_guarda = true
			_llama_madre()
		return
	# lo que la sujeta es la luz, y solo encima de la piedra
	if ma.caza in [GwMadre.C.QUIETA]:
		return
	partida.ella_cerca = maxf(partida.ella_cerca, 0.6)

func _llama_madre() -> void:
	var ma: GwMadre = juego.madre
	if juego.ambiente:
		juego.ambiente.callar(8.0)
	ma.vivir([["-2", Vector2(-0.5, -25.0), Vector2(-0.5, -30.0), "quieta", 1.0]])
	ma.vive = false
	ma.final_empieza()
	ma.paso_lento = true
	ma.visible = true
	ma.global_position = Vector3(-0.5, -8.0, -26.0)
	ma._planta = "-2"
	ma._poner(GwMadre.C.AVISO)
	ma.t_caza = 1.0
	ZarekSonido.en(ma, "madre_gime", ma.global_position + Vector3(0, 1.5, 0), 6.0, 40.0, 0.6)
	juego.aviso("Ya viene. Que cruce la piedra. Entonces, el flash.")
	partida.consejo("sello", "Ponte al otro lado: tiene que pasar por encima del círculo. Dispara cuando lo pise, y enseguida, la cerilla.")

## (partida.destello) Un flash. Si ella está sobre la piedra, se queda clavada.
func flash() -> bool:
	if re.fase != F.ATRAE or not re.hechos.has("viene"):
		return false
	var ma: GwMadre = juego.madre
	var d := Vector2(ma.global_position.x - C.x, ma.global_position.z - C.z).length()
	if not ma.visible or not partida._delante(ma.global_position + Vector3(0, 1.4, 0), 11.0):
		return false
	if d > 2.3:
		if d < 5.0:
			juego.aviso("Se tapa, y retrocede. Todavía no estaba encima.")
		return false
	ma.clavar([8.5, 7.0, 6.0, 5.0][partida.dif])
	ZarekSonido.en(juego, "grito", ma.global_position + Vector3(0, 1.4, 0), 6.0, 60.0, 0.8)
	partida.vibrar(400, 1.0)
	juego.player.shake(2.0)
	re.fase = F.ARDE_C
	partida._obj = "-"
	juego.aviso("¡Ahí! ¡La cerilla!")
	return true

## (madre.gd) Se ha arrancado de la luz.
func se_suelta() -> void:
	if re.fase != F.ARDE_C:
		return
	re.fase = F.ATRAE
	partida._obj = "-"
	if re.gesto.abierto:
		re.gesto.cerrar()
	juego.madre.soltarse()
	juego.madre.paso_lento = false
	partida.bombillas = maxi(partida.bombillas, 1)
	juego.aviso("Se ha soltado. Otra vez. Que vuelva a cruzar.")

func _cerilla() -> void:
	var cam: Camera3D = juego.player.camera
	var t := cam.global_transform
	var c: Vector3 = juego.madre.global_position + Vector3(0, 1.0, 0)
	re.gesto.abrir({"id": "cerilla", "tipo": "tira", "dir": Vector2.RIGHT, "meta": 0.5, "tope": 5.0, "vuelve": 2.0, "ojo": t.origin, "mira": c, "txt": "¡Enciéndela!", "snd": "cerilla", "cada": 0.25, "vol": -4.0, "manos": true,
		"fin": func():
			ZarekSonido.en(juego, "cerilla", t.origin, 0.0, 10.0)
			_vuela_cerilla(t.origin + t.basis * Vector3(0.2, -0.2, -0.4), C + Vector3(0, 0.1, 0.4))})

func _vuela_cerilla(a: Vector3, b: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.25)
	l.light_energy = 1.4
	l.omni_range = 3.0
	add_child(l)
	var n: Node3D = re._pon("zarek/kit/llama", a, 0.0, Vector3.ZERO, l)
	if n:
		GwLlama.pon(n)
		n.scale = Vector3.ONE * 0.7
		n.position = Vector3.ZERO
	var tw := create_tween()
	tw.tween_method(func(k: float): l.global_position = a.lerp(b, k) + Vector3(0, sin(k * PI) * 0.9, 0), 0.0, 1.0, 0.55)
	tw.tween_callback(func():
		l.queue_free()
		_prende())

# ================================================================================================== arde
func _prende() -> void:
	re.hechos["arde"] = true
	re.no_guarda = true
	re._a(F.ARDE)
	esc = E.ARDE
	tf = 0.0
	_hito = 0
	var ma: GwMadre = juego.madre
	for q in [Vector3.ZERO, Vector3(0.7, 0, 0.3), Vector3(-0.6, 0, -0.4)] + REGUEROS:
		_fuegos.append(GwFuego.hacer(self, C + (q as Vector3) + Vector3(0, 0.02, 0), false))
	for m in _mojado:
		(m as Node3D).visible = false
	ma.clavar(9999.0)
	ma.global_position = C
	ma.visible = true
	ma.arder()
	var dm: GwDamian = juego.damian
	dm.vive = false
	dm.set_physics_process(false)
	dm.visible = false
	ZarekSonido.en(juego, "grito", C + Vector3(0, 1.4, 0), 6.0, 60.0, 0.7)
	ZarekSonido.en(juego, "gw_fuego", C, 6.0, 40.0)
	partida.vibrar(900, 1.0)
	juego.player.shake(4.0)

func _pon_damian(p: Vector3, yaw: float, n: String) -> void:
	var dm: GwDamian = juego.damian
	dm.set_physics_process(false)
	dm.escena = true
	dm.planta = "-2"
	dm.visible = true
	dm.global_position = p
	dm.rotation.y = yaw
	dm.con_hacha(true)
	dm._cur = ""
	dm._animar(n, 1.0)
	dm._musica_obj = -60.0

func _anda(p: Vector3, v: float, delta: float) -> bool:
	var dm: GwDamian = juego.damian
	var d := Vector3(p.x - dm.global_position.x, 0, p.z - dm.global_position.z)
	if d.length() < 0.12:
		dm._animar("idle", 0.7)
		return true
	dm.global_position += d.normalized() * minf(d.length(), delta * v)
	dm.rotation.y = dm.inercia.giro(dm.rotation.y, atan2(d.x, d.z) + PI, 4.0, delta)
	dm._andar(v)
	dm.t_paso -= delta * v
	if dm.t_paso <= 0.0:
		dm.t_paso = 0.9
		ZarekSonido.en(dm, "damian_paso", dm.global_position, -6.0, 24.0, 0.85)
	return false

func _fuego_tick(delta: float) -> void:
	tf += delta
	var ma: GwMadre = juego.madre
	var dm: GwDamian = juego.damian
	for i in _fuegos.size():
		var l: OmniLight3D = _fuegos[i]["luz"]
		l.visible = i < 2
		l.light_energy = (4.2 + sin(tf * 13.0) * 0.6 + sin(tf * 7.3) * 0.5) * float(_fuegos[i].get("k", 1.0))
	# quemarse: el fuego también es para Evan
	var p: Vector3 = juego.player.global_position
	if p.y < -6.5 and Vector2(p.x - C.x, p.z - C.z).length() < 2.2 and esc != E.FIN:
		partida.danar(14.0, "fuego")
		juego.player.velocity += (p - C).normalized() * 3.0
	match esc:
		E.ARDE:
			if _hito == 0 and tf > 3.5:
				_hito = 1
				ZarekSonido.en(juego, "grito", C + Vector3(0, 1.4, 0), 2.0, 60.0, 0.55)
				juego.aviso("Arde. Lo que grita no es una mujer. Debajo, muy bajito, hay otra voz.")
			if _hito == 1 and tf > 5.6:
				_hito = 2
				ma.vaciarse(Vector3.INF)
				create_tween().tween_property(ma, "rotation:y", ma.rotation.y + wrapf(-ma.rotation.y, -PI, PI), 1.6).set_trans(Tween.TRANS_SINE)
				ZarekSonido.en(juego, "gw_tension", C + Vector3(0, 1.6, 0), 4.0, 40.0, 0.55)
				partida.vibrar(500, 0.8)
			if tf > 9.0:
				tf = 0.0
				_hito = 0
				esc = E.ENTRA
				_pon_damian(Vector3(-0.5, -7.98, -27.2), 0.0, "walk")
				juego.aviso("Algo sale de ella. En el fuego queda Adela.")
		E.ENTRA:
			if _anda(C + Vector3(0.0, 0.02, 2.3), 1.05, delta) and _hito == 0:
				_hito = 1
				tf = 0.0
				juego.aviso("Se para delante del fuego. La puerta está abierta detrás de él. Podría irse.")
			elif _hito == 1 and tf > 5.0:
				esc = E.SUELTA
				_hito = 0
				tf = 0.0
				_deja_hacha(C + Vector3(0.62, 0.03, 2.75))
				ma.levantarse()
				ZarekSonido.en(juego, "impacto_madera", C + Vector3(0.62, 0.1, 2.7), -4.0, 20.0, 0.7)
				juego.aviso("Deja el hacha en el suelo. Con las dos manos, se desata la máscara.")
				dm.quita_mascara()
		E.SUELTA:
			if tf > 6.0 and _anda(C + Vector3(0, 0.02, 0.4), 0.75, delta):
				esc = E.ABRAZO
				tf = 0.0
				_hito = 0
				var tw := create_tween().set_parallel()
				tw.tween_property(dm, "global_position", Vector3(ma.global_position.x, dm.global_position.y, ma.global_position.z + 0.4), 0.5).set_trans(Tween.TRANS_SINE)
				tw.tween_property(dm, "rotation:y", dm.rotation.y + wrapf(-dm.rotation.y, -PI, PI), 0.5)
				dm.abraza()
				if juego.musica:
					juego.musica.pide("final")
				ma.model.haz("abraza", 0.4)
				get_tree().create_timer(2.15, false).timeout.connect(func(): ma.model.haz("abrazada", 0.15))
				ma.model.gesto({"neutra": 1.0, "pena": 0.7}, 1.0)
				ZarekSonido.en(juego, "damian_resp", C + Vector3(0, 1.4, 0), 0.0, 20.0, 0.8)
				juego.aviso("La abraza. Ella le pone la mano en la nuca.")
		E.ABRAZO:
			var k := clampf((tf - 6.0) / 6.0, 0.0, 1.0)
			for f in _fuegos:
				f["k"] = 1.0 + 0.8 * minf(1.0, tf / 4.0) - 1.75 * smoothstep(0.7, 1.0, k)
			if _hito == 0 and tf > 7.0:
				_hito = 1
				ZarekSonido.en(juego, "campana", C + Vector3(0, 7.0, 6.0), 2.0, 90.0, 0.62)
			if tf > 12.5:
				esc = E.FIN
				dm.visible = false
				ma.clavada = 0.0
				ma.final_ = false
				ma._poner(GwMadre.C.FUERA)
				ma.suelta = false
				ma.vive = false
				ma.visible = false
				ma.set_meta("foto", true)
				for f in _fuegos:
					(f["n"] as Node3D).queue_free()
				_fuegos.clear()
				_ceniza()
				re._a(F.HOGUERA)
				if juego.musica:
					juego.musica.pide("")
				_temblor = 1.0
				juego.player.shake(3.0)
				partida.vibrar(600, 1.0)
				ZarekSonido.en(juego, "gw_trueno_lejos", C, 6.0, 80.0, 0.5)
				juego.aviso("Se apaga. Y debajo de la piedra, algo vuelve a respirar.")
				get_tree().create_timer(5.0, false).timeout.connect(func(): juego.aviso("La hoguera de las guardianas. Ahí, al fondo. ¡Que no vuelva a despertarse!"))

func _ceniza() -> void:
	var m := re._charco3(C + Vector3(0, 0.035, 0.3), 2.4, "sangre_charco_1")
	(m.material_override as StandardMaterial3D).albedo_color = Color(0.05, 0.05, 0.05, 0.9)
	(m.material_override as StandardMaterial3D).roughness = 1.0

func _deja_hacha(p: Vector3) -> void:
	juego.damian.con_hacha(false)
	_hacha = Node3D.new()
	juego.add_child(_hacha)
	_hacha.add_child((load("res://greywood/damian/arma_hacha.glb") as PackedScene).instantiate())
	_hacha.global_position = p + Vector3(0, 0.02, 0)
	_hacha.rotation = Vector3(-PI / 2, 0.5, 0)

# ------------------------------------------------------------------------------------------ la hoguera y la salida
func _hoguera_tick(delta: float) -> void:
	_temblor += delta
	if fmod(_temblor, 7.0) < delta:
		juego.player.shake(1.0 + _temblor * 0.03)
		partida.vibrar(300, minf(1.0, 0.4 + _temblor * 0.01))
		ZarekSonido.en(juego, "gw_piedra" if ZarekSonido.hay("gw_piedra") else "gw_crujido_casa", juego.player.global_position + Vector3(randf_range(-3, 3), 3.0, randf_range(-3, 3)), 0.0, 24.0, 0.6)
	if _temblor > [160.0, 120.0, 90.0, 70.0][partida.dif] * (1.5 if re.hechos.has("lena") else 1.0):
		_temblor = 0.0
		partida.derrota("sello")

func _enciende_hoguera() -> void:
	var c := HOGAR + Vector3(0, 0.25, 0)
	var h: Vector3 = juego.player.global_position - HOGAR
	h.y = 0.0
	h = h.normalized()
	var ojo := HOGAR + h * 1.1 + Vector3(0, 0.95, 0)
	var chispa := OmniLight3D.new()
	chispa.light_color = Color(1.0, 0.5, 0.2)
	chispa.omni_range = 3.0
	chispa.light_energy = 0.0
	add_child(chispa)
	chispa.global_position = c
	re.gesto.abrir({"id": "hog1", "tipo": "tira", "dir": Vector2.RIGHT, "meta": 0.5, "tope": 5.0, "vuelve": 2.0, "ojo": ojo, "mira": c, "txt": "La cerilla", "snd": "cerilla", "cada": 0.25,
		"al": func(k: float): chispa.light_energy = k * 0.8,
		"fin": func():
			re.gesto.abrir({"id": "hog2", "tipo": "quieto", "meta": 4.5, "ojo": ojo - Vector3(0, 0.3, 0), "mira": c, "txt": "Sopla. No la dejes morir", "snd": "gw_fuego",
				"al": func(k: float): chispa.light_energy = 0.8 + k * 2.0 + sin(k * 60.0) * 0.2,
				"fin": func():
					chispa.queue_free()
					_arde_hoguera(),
				"deja": func(): chispa.queue_free()}),
		"deja": func(): chispa.queue_free()})

func _arde_hoguera() -> void:
	_hoguera = GwFuego.hacer(self, HOGAR + Vector3(0, 0.02, 0), true, 0.26)
	var m: GwMundo = partida.lugares.mundo
	ZarekSonido.en(juego, "gw_fuego", HOGAR, 6.0, 40.0)
	partida.vibrar(200, 0.5)
	juego.aviso("Arde. El suelo se para. Se calla. Y lo que me subía por la mano arde con ella." if partida.marca.ultima() else "Arde. El suelo se para. Se calla. Por primera vez en cien años, se calla.")
	re._a(F.CUEVA)
	get_tree().create_timer(5.0, false).timeout.connect(func():
		ZarekSonido.en(juego, "gw_trueno_cerca" if ZarekSonido.hay("gw_trueno_cerca") else "portazo", Vector3(-0.5, -7.0, -48.0), 4.0, 60.0, 0.7)
		juego.player.shake(3.0)
		if re.mis.hecha("derrumbe"):
			m.abrir_cueva()
		juego.amanece = true
		juego.aviso("El humo se va por el túnel del fondo, entre las piedras. Hay salida."))

func _cueva_tick(p: Vector3) -> void:
	if not _hoguera.is_empty():
		(_hoguera["luz"] as OmniLight3D).light_energy = 3.0 + sin(_t * 13.0) * 0.5
	if _salio or p.y < -0.6 or p.distance_to(GwMundo.BOCA) > 16.0 or p.distance_to(GwMundo.BOCA) < 2.0:
		return
	_salio = true
	juego.aviso("Es de día.")
	if juego.musica:
		juego.musica.pide("alba")
	get_tree().create_timer(7.0, false).timeout.connect(func(): partida.final("cena" if re.comido > 0 else "amanecer"))

# ================================================================================================== cada fotograma
func tick(delta: float) -> void:
	_t += delta
	var p: Vector3 = juego.player.global_position
	re.mis.b.ver_cuerdas()
	match re.fase:
		F.DESPENSA:
			if not re.hechos.has("desp"):
				if p.y > 0.4 and p.y < 2.0:
					re.hechos["desp"] = true
					_abre_despensa()
					juego.aviso("Hay luz en la despensa. Siempre estaba cerrada.")
			else:
				_despensa_tick(delta, p)
		F.DECIDE:
			_decide_tick(delta, p)
		F.ABAJO:
			_abajo_tick(delta, p)
		F.ATRAE, F.ARDE_C:
			_atrae_tick(delta, p)
		F.ARDE:
			_fuego_tick(delta)
		F.HOGUERA:
			_hoguera_tick(delta)
		F.CUEVA:
			_cueva_tick(p)
	if re.hechos.has("bidon_medio") and _bidon_n == null:
		_bidon_n = re._pon("zarek/objetos/s_gasolina", GwInes.GEN + Vector3(0.9, 0.0, 0.4), 0.9)
		_bidon_n.visible = not re.hechos.has("bidon_cogido")

## Otra vez desde el último punto (partida._reintentar).
func reintenta() -> void:
	for f in _fuegos:
		(f["n"] as Node3D).queue_free()
	_fuegos.clear()
	esc = E.NADA
	_hito = 0
	tf = 0.0
	_temblor = 0.0
	_t_ve = 0.0
	re.no_guarda = false
	if re.fase in [F.ATRAE, F.ARDE_C]:
		re.fase = F.ATRAE
		re.hechos.erase("viene")
		juego.madre.final_ = false
