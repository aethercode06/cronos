extends Node3D
class_name GwRutina
## La casa vive aunque Evan no esté. Lo de aquí tiene un porqué: Damian caza para darle de comer a su madre, y su día es eso (cazador.gd, DIA):
## baja al taller a por carne → la corta en la cocina → pone la mesa → mira la cadena de la puerta → llena un plato en la olla → se lo sube a su
## madre, llama y lo deja en el suelo → se sienta delante de la puerta y cena «con ella» → se duerme un rato → recoge el plato vacío de la vez
## anterior → lo friega → vuelve a bajar.
## - Ella: abre un palmo, mete el plato y come (se la ve por la cerradura). Luego lo saca vacío. Suelta, sale al umbral a comérselo. Recién comida
##   caza menos; si pasa mucho sin comer golpea el suelo y él deja lo que sea y va a por otro plato.
## - La casa recuerda: las puertas que deja abiertas Evan las cierra él, y a veces va a mirar por qué; las pisadas de barro y de sangre se quedan.
## - La noche avanza con la historia: velas gastadas, olla más baja, charcos mayores, platos sin fregar, tormenta más fuerte.

const F := GwRelato.F
const PUERTA := "1:-4:5.5"
const FUERA_LL := Vector3(-3.74, 4.405, 5.5)       # donde él deja el plato lleno
const FUERA_VA := Vector3(-3.72, 4.405, 5.2)      # donde ella saca el vacío
const SITIO := Vector3(-4.42, 4.4, 4.76)           # ella, al lado de la puerta
const COME_D := Vector3(-6.6, 4.4, 5.5)            # y donde come, de cara a la puerta
const FREGADERO := Vector3(7.43, 1.72, -1.52)
const PLATO_COCINA := Vector3(6.70, 1.706, -8.25)      # donde está el plato que va a llenar, junto a la olla
const MESA_C := Vector3(9.05, 1.62, -4.75)
const MOD := "greywood/hogar/"

var juego: Node3D
var partida: GwPartida
var re: GwRelato
var lleno: Node3D
var vacio: Node3D
var carne: Node3D
var limpio: Node3D            # el plato que espera junto a la olla
var sucios: Node3D
var ciclos := 0
var n_sucios := 1
var hambre := 0.35            # 0 recién comida, 1 no aguanta más
var fase_m := ""              # lo que hace ella con el plato
var _t := 0.0
var _h := 0
var _t_golpes := 0.0
var _rng := RandomNumberGenerator.new()
var en_prueba := false
var _t_masca := 0.0
var _miro := 0.0
var _alzo := false
var _k_noche := -1.0

func construir(j: Node3D, p: GwPartida, r: GwRelato) -> void:
	juego = j
	partida = p
	re = r
	_rng.randomize()
	_huellas_crea()
	vacio = re._pon(MOD + "plato_comido", FUERA_VA, 1.1)
	lleno = re._pon(MOD + "plato_guiso", FUERA_LL, 0.4)
	lleno.visible = false
	var y := _alto(FREGADERO + Vector3(-0.42, 0.9, 0.05), 1.7)
	sucios = re._pon(MOD + "platos_sucios", Vector3(FREGADERO.x - 0.42, y, FREGADERO.z + 0.05), 0.7)
	limpio = re._pon(MOD + "plato_comido", PLATO_COCINA, 0.3)
	carne = re._pon("zarek/objetos/x_carne_cote_de_boeuf", Vector3(MESA_C.x, _alto(MESA_C + Vector3(0, 0.9, 0), 1.6), MESA_C.z), 0.9)
	if carne:
		carne.visible = false
	_sucia()

func estado() -> Dictionary:
	return {"ciclos": ciclos, "hambre": hambre, "sucios": n_sucios, "lleno": lleno.visible, "vacio": vacio.visible, "huellas": _huellas.slice(-120)}

func aplicar(s: Dictionary) -> void:
	ciclos = int(s.get("ciclos", 0))
	hambre = float(s.get("hambre", 0.35))
	n_sucios = int(s.get("sucios", 1))
	vacio.visible = bool(s.get("vacio", true)) or bool(s.get("lleno", false))
	vacio.global_position = FUERA_VA
	lleno.visible = false
	carne.visible = false
	fase_m = ""
	_huellas = (s.get("huellas", []) as Array).duplicate()
	for i in N_HUELLAS:
		_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	for h in _huellas:
		_huella_pon(h)
	_i_huella = _huellas.size()
	_k_noche = -1.0
	_sucia()

func _alto(p: Vector3, si_no: float) -> float:
	var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p, p - Vector3(0, 1.6, 0), 1)) if is_inside_tree() else {}
	return float(r["position"].y) if not r.is_empty() else si_no

func _sucia() -> void:
	sucios.scale = Vector3(1, 1, 1) * lerpf(0.75, 1.0, minf(1.0, n_sucios / 3.0))
	sucios.scale.y = lerpf(0.35, 1.25, clampf(n_sucios / 5.0, 0.0, 1.0))

# ================================================================================================== él
## (cazador.gd) Lo que lleva en la mano hacia lo siguiente de su día.
const CARGA := {"cortar": ["zarek/objetos/x_carne_cote_de_boeuf", 0.3], "mama": ["greywood/hogar/plato_guiso", 0.24], "friega": ["greywood/hogar/plato_comido", 0.24]}

## Acaba de terminar algo de su día y va a lo siguiente.
func acaba(que: String, sig: String) -> void:
	var dm: GwDamian = juego.damian
	match que:
		"olla":
			carne.visible = false
		"cortar":
			pass
		"friega":
			n_sucios = maxi(1, n_sucios - 1)
			_sucia()
			ciclos += 1
			limpio.visible = true
	if sig == "cortar" and que == "serrar" or sig == "mama" and que == "olla":
		dm.coge_carga(CARGA[sig][0], CARGA[sig][1])
		if sig == "mama":
			dm.model.desde(dm.model._cosa, PLATO_COCINA, 0.4)

func empieza(que: String) -> void:
	var dm: GwDamian = juego.damian
	var de: Vector3 = dm.model._cosa.global_position if dm.model._cosa else Vector3.INF
	if que == "olla":
		limpio.visible = false
	elif que == "cortar" and dm.carga:
		dm.deja_carga()
		carne.visible = true
		if de != Vector3.INF:
			var a := carne.global_position
			carne.global_position = de
			create_tween().tween_property(carne, "global_position", a, 0.35)
		ZarekSonido.en(juego, "carne", carne.global_position, -2.0, 16.0, 0.7)
	elif que == "friega" and dm.carga:
		dm.deja_carga()
		n_sucios += 1
		_sucia()
		ZarekSonido.en(juego, "gw_loza", sucios.global_position, -6.0, 18.0, 0.9)

## Suelta lo que tenía entre manos en su sitio de trabajo.
func deja(que: String) -> void:
	if que == "olla":
		limpio.visible = false
	elif que == "friega":
		limpio.visible = true

func hay_vacio() -> bool:
	return vacio.visible and vacio.global_position.distance_to(FUERA_VA) <= 0.3

## Ha dejado el plato lleno en el suelo.
func plato_puesto(p: Vector3) -> void:
	lleno.global_position = Vector3(p.x, 4.405, p.z)
	lleno.visible = true
	if absf(p.x - FUERA_LL.x) > 0.6 or absf(p.z - FUERA_LL.z) > 0.6:
		lleno.global_position = FUERA_LL
	hambre = minf(hambre, 0.9)

func ha_llamado() -> void:
	if lleno.visible and fase_m == "":
		fase_m = "va"
		_t = 0.0
		_h = 0

## Recoge el plato vacío de la vez anterior. true si lo había.
func recoge() -> bool:
	if not hay_vacio():
		return false
	vacio.visible = false
	return true

## Se le cae lo que lleva (ha visto a Evan): se rompe y ahí se queda.
func se_le_cae(ruta: String, p: Vector3) -> void:
	var y := _alto(p + Vector3(0, 0.1, 0), p.y - 1.0)
	if "carne" in ruta:
		ZarekSonido.en(juego, "carne", p, 2.0, 20.0, 0.6)
		re._pon("zarek/objetos/x_carne_cote_de_boeuf", Vector3(p.x, y + 0.01, p.z), _rng.randf() * TAU)
	else:
		ZarekSonido.en(juego, "rotura_ceramica", p, 4.0, 30.0, 1.0)
		re._pon("greywood/hogar/plato_comido", Vector3(p.x, y + 0.004, p.z), _rng.randf() * TAU)
	_mancha(Vector3(p.x, y + 0.012, p.z), 0.5)

func _mancha(p: Vector3, tam: float) -> void:
	var m := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(tam, tam)
	q.orientation = PlaneMesh.FACE_Y
	m.mesh = q
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = load("res://zarek/terror/sangre_salpicadura_2.png")
	mt.albedo_color = Color(0.30, 0.13, 0.07, 0.95)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.roughness = 0.35
	m.material_override = mt
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visibility_range_end = 14.0
	add_child(m)
	m.global_position = p
	m.rotation.y = _rng.randf() * TAU

# ================================================================================================== ella
func _puerta() -> Dictionary:
	return juego.puertas.por_id(PUERTA)

## De rodillas, golpeando el suelo (animaciones golpea y golpea_alza).
var _golpea := 0.0
func _golpea_tick(delta: float, ma: GwMadre) -> bool:
	if _golpea <= 0.0:
		return false
	if ma.caza != GwMadre.C.VAGA or fase_m != "":
		_golpea = 0.0
		return false
	if _golpea < 0.02:
		ma.model.haz("golpea", 0.3)
		ma.model.gesto("gruñido", 3)
	var antes := _golpea
	_golpea += delta
	if antes < 5.25 and _golpea >= 5.25:
		ma.model.haz("golpea_alza", 0.1)
		ma.model.gesto("seria", 2)
	if _golpea > 6.8:
		_golpea = 0.0
		ma.model.haz("quieta", 0.3)
	return true

## (madre.gd) ¿La lleva el plato? Con la puerta cerrada, desde dentro; suelta, sale al umbral.
func lleva_madre(delta: float) -> bool:
	if partida.prueba and not en_prueba and not juego.madre.libre_en_prueba:
		return false
	if _golpea_tick(delta, juego.madre):
		return true
	if fase_m == "" or partida.preso and fase_m == "va":
		return false
	var ma: GwMadre = juego.madre
	var d := _puerta()
	var libre: bool = not ma.mansa
	if ma._planta != "1" and fase_m != "va":
		fase_m = ""
		return false
	_t += delta
	match fase_m:
		"va":
			if libre:
				return _va_libre(delta, ma, d)
			if d["abierta"]:
				fase_m = ""
				return false
			if ma._d2(SITIO) < 0.35:
				_pasa("abre")
				ma.model.haz("quieta", 0.3)
				return true
			ma._andar(SITIO, 1.3, delta)
			ma.model.anda_a(1.3)
			if _t > 30.0:
				_pasa("abre")
		"abre":
			_rendija(delta, ma, d, true)
		"lleva":
			if _h == 1 or ma._d2(COME_D) < 0.3 or _t > 20.0:
				# se da la vuelta: come de cara a la puerta
				_h = 1
				_en_manos(ma, lleno)
				ma.model.haz("lleva", 0.25, 0.45)
				ma.rotation.y = rotate_toward(ma.rotation.y, PI * 0.5, delta * 1.7)
				if absf(wrapf(ma.rotation.y - PI * 0.5, -PI, PI)) < 0.03:
					_pasa("come")
			else:
				_en_manos(ma, lleno)
				ma._andar(COME_D, 0.75, delta)
				ma.model.haz("lleva", 0.25, 0.75)
		"come", "come_libre":
			return _come(delta, ma)
		"saca":
			if _h == 0:
				if ma._d2(SITIO) < 0.35 or _t > 20.0:
					_h = 1
					_t = 0.0
				else:
					_en_manos(ma, vacio)
					ma._andar(SITIO, 0.75, delta)
					ma.model.haz("lleva", 0.25, 0.75)
			else:
				_rendija(delta, ma, d, false)
	return true

func _pasa(f: String) -> void:
	fase_m = f
	_t = 0.0
	_h = 0

## El plato va entre sus dos manos.
func _en_manos(ma: GwMadre, pl: Node3D) -> void:
	var a := ma.model.mano("Left")
	var b := ma.model.mano("Right")
	pl.visible = true
	pl.global_position = (a + b) * 0.5 + ma.global_basis.z.normalized() * 0.07 + Vector3(0, 0.012, 0)
	pl.rotation = Vector3(0, ma.rotation.y, 0)

## Dentro de su cuarto y por la rendija, respecto a ella (animar.py, _puerta: a su izquierda y delante)
const P_DENTRO := Vector2(-0.06, 0.38)
const P_RENDIJA := Vector2(0.164, 0.648)
const DUR_MANO := 6.3
func _de_ella(ma: GwMadre, q: Vector2) -> Vector3:
	var f := Vector3(sin(ma.rotation.y), 0, cos(ma.rotation.y))
	var i := Vector3(cos(ma.rotation.y), 0, -sin(ma.rotation.y))
	return Vector3(ma.global_position.x, 4.405, ma.global_position.z) + i * q.x + f * q.y

## La puerta se abre un palmo, el plato entra (o sale) arrastrado con su mano, y se cierra. La animación de sacarlo es la de meterlo al revés:
## u es el mismo reloj para las dos.
func _rendija(delta: float, ma: GwMadre, d: Dictionary, entra: bool) -> void:
	if d["abierta"]:
		_pasa("")
		return
	ma.global_position = ma.global_position.lerp(SITIO, minf(1.0, delta * 5.0))
	ma.rotation.y = lerp_angle(ma.rotation.y, atan2(0.5, 0.86), minf(1.0, delta * 4.0))
	var c: Vector3 = juego.puertas.centro(d)
	var antes := _t - delta
	if _h < 5:
		_h = 5
		_t = 0.0
		antes = -1.0
		ma.model.haz("mete" if entra else "saca", 0.25)
	var u := _t if entra else DUR_MANO - _t
	var u0 := antes if entra else DUR_MANO - antes
	if u >= 0.2 and u0 < 0.2 or u <= 4.3 and u0 > 4.3:
		ZarekSonido.en(juego, "cadenas", c, -10.0, 16.0, 1.2)
		ZarekSonido.en(juego, "puerta_crujido", c, -6.0, 18.0, 0.7)
	var ab := smoothstep(0.1, 1.2, u) * (1.0 - smoothstep(3.6, 4.3, u))
	juego.puertas._poner(d, 0.62 * ab * ma._dentro_ang(d))
	var pl: Node3D = lleno if entra else vacio
	var a: Vector3 = FUERA_LL if entra else FUERA_VA
	if u < 4.85:
		var q := a
		if u > 2.4:
			q = _de_ella(ma, P_RENDIJA.lerp(P_DENTRO, smoothstep(2.4, 3.3, u)))
		elif u > 1.5:
			q = a.lerp(_de_ella(ma, P_RENDIJA), smoothstep(1.5, 2.4, u))
		pl.global_position = q
	else:
		_en_manos(ma, pl)
		pl.global_position = _de_ella(ma, P_DENTRO).lerp(pl.global_position, smoothstep(4.85, 5.2, u))
	if absf(u - 2.4) <= 0.9 and absf(u0 - 2.4) > 0.9:
		ZarekSonido.en(juego, "gw_arrastre", pl.global_position, -4.0, 18.0, 1.5)
		ZarekSonido.en(juego, "gw_loza", pl.global_position, -12.0, 14.0, 0.8)
	if u >= 4.2 and u0 < 4.2 or u <= 0.25 and u0 > 0.25:
		ZarekSonido.en(juego, "puerta_cerrar", c, -6.0, 22.0, 0.85)
	if _t > DUR_MANO - 0.08:
		juego.puertas._poner(d, 0.0)
		if entra:
			_pasa("lleva")
		else:
			vacio.global_position = FUERA_VA
			ma.model.haz("quieta", 0.35)
			_pasa("")
			ma._ci = {}

const COMIENDO := {"neutra": 0.7, "gruñido": 0.5, "boca_abierta": 0.45, "ceno": 0.4}
const DURA_COME := 74.0
func _come(delta: float, ma: GwMadre) -> bool:
	var libre := fase_m == "come_libre"
	var hacia := lleno.global_position - ma.global_position
	ma.rotation.y = lerp_angle(ma.rotation.y, atan2(hacia.x, hacia.z) if libre else PI * 0.5, minf(1.0, delta * 5.0))
	match _h:
		0:
			_h = 1
			_miro = 0.0
			_alzo = false
			ma.model.haz("come_baja" if libre else "come_pone", 0.25)
			ma.model.gesto(COMIENDO, 3)
			ZarekSonido.en(juego, "aliento", ma.global_position + Vector3(0, 0.8, 0), 0.0, 14.0, 0.6)
		1:
			if not libre:
				_baja_plato(ma, lleno, _t)
			if _t > (1.75 if libre else 1.95):
				_h = 2
				ma.model.haz("come", 0.25)
		2:
			_masca(delta, ma)
			_la_miran(delta, ma, libre)
			if _t > (DURA_COME if not libre else 48.0) or libre and juego.player.global_position.distance_to(ma.global_position) < 0.9:
				_h = 3
				_t = 0.0
				hambre = 0.0
				lleno.visible = false
				vacio.visible = true
				vacio.global_position = lleno.global_position
				ma.anim.speed_scale = 1.0
				ma.model.falda.empieza(0.3)
				ma.anim.play("come_baja" if libre else "come_pone", 0.3, -1.0, true)
				ma.model.gesto("seria", 2)
		3:
			if not libre:
				_baja_plato(ma, vacio, 2.0 - _t)
			if _t > (1.8 if libre else 1.95):
				if libre:
					ma.model.haz("quieta", 0.3)
				ma.t_proxima = maxf(ma.t_proxima, 60.0)       # llena: un rato sin buscar a nadie
				ma._t_cita = maxf(ma._t_cita, 110.0)
				if libre:
					vacio.global_position = FUERA_VA
					_pasa("")
					ma._ci = {}
					ma._t_act = -1.0
				else:
					_pasa("saca")
	return true

## De las manos al suelo mientras se arrodilla (t: segundos de «come_pone»; al levantarse va hacia atrás).
func _baja_plato(ma: GwMadre, pl: Node3D, t: float) -> void:
	_en_manos(ma, pl)
	pl.global_position = pl.global_position.lerp(_de_ella(ma, Vector2(0, 0.5)) + Vector3(0, 0.004, 0), smoothstep(1.35, 1.6, t))

## Los tirones y el masticar, al compás de la animación.
const TIRONES := [1.2, 1.48, 2.85, 3.1, 3.42, 5.0, 7.62]
var _a_ant := 0.0
func _masca(delta: float, ma: GwMadre) -> void:
	var a := ma.anim.current_animation_position if ma.anim.current_animation == "come" else 0.0
	for x: float in TIRONES:
		if _a_ant < x and a >= x:
			ZarekSonido.en(juego, "carne", ma.global_position + Vector3(0, 0.6, 0), -1.0, 16.0, _rng.randf_range(1.0, 1.3))
	_a_ant = a
	_t_masca -= delta
	if _t_masca <= 0.0 and (a < 5.1 or a > 7.6):
		_t_masca = _rng.randf_range(0.5, 1.4)
		ZarekSonido.en(juego, "huesos" if _rng.randf() < 0.3 else "chapoteo", ma.global_position + Vector3(0, 0.5, 0), -13.0, 12.0, _rng.randf_range(1.3, 1.7))

## Si la miran comer, para. Por la cerradura, levanta la cara y mira al agujero.
func _la_miran(delta: float, ma: GwMadre, libre: bool) -> void:
	var pl: AetherPlayerFP = juego.player
	var cam := get_viewport().get_camera_3d()
	var mira_ojo: bool = partida.bloqueos.mirando and cam != null and cam != pl.camera and absf(cam.global_position.x + 4.0) < 0.6 and absf(cam.global_position.z - 5.5) < 1.0
	var d := pl.global_position.distance_to(ma.global_position)
	var ve: bool = mira_ojo or libre and d < 6.5 and juego.historia.escondido.is_empty() and ma._en_pantalla() and ma._libre(ma.global_position + Vector3(0, 0.8, 0), pl.camera.global_position)
	if _alzo:
		_miro -= delta
		if _miro <= 0.0:
			ma.anim.speed_scale = 1.0
			_alzo = false
			_miro = -14.0
			if libre and ve and d < 4.2:
				# se levanta y va a por él: el plato, a medias
				_h = 3
				_t = 1.9
				hambre = 0.4
				lleno.visible = false
				vacio.visible = true
				vacio.global_position = FUERA_VA
				_pasa("")
				ma.t_proxima = 0.0
				ma._poner(GwMadre.C.AVISO)
				ma.model.haz("quieta", 0.5)
			return
		return
	_miro = _miro + delta if ve else maxf(0.0, _miro - delta)
	if _miro > (2.6 if mira_ojo else 1.8) and not _alzo:
		_alzo = true
		_miro = 3.4
		ma.anim.seek(5.4, true)
		ma.anim.speed_scale = 0.05
		ma.model.gesto("sonrisa" if mira_ojo else "ojos_abiertos", 5)
		if juego.ambiente:
			juego.ambiente.callar(4.0)
		juego.evan.asustar(1.1)
		partida.vibrar(220, 0.8)
		if mira_ojo:
			ZarekSonido.en(juego, "aliento", cam.global_position - Vector3(0.6, 0, 0), 2.0, 8.0, 0.6)
			pass
		partida.consejo("come", "Él le lleva carne a su madre. Mientras come, ninguno de los dos te busca.")

## Suelta: si oye el golpe del plato y no está con Evan, viene a comer al umbral de su cuarto.
func _va_libre(delta: float, ma: GwMadre, _d: Dictionary) -> bool:
	if _t > 90.0:
		_pasa("")
		return false
	var dm: GwDamian = juego.damian
	if ma._planta != "1" or dm.planta == "1" and dm.global_position.distance_to(lleno.global_position) < 3.0 and dm.estado != GwDamian.S.FUERA:
		if ma._planta != "1" and ma._ci.get("que", "") != "plato":
			ma._ci = {"lv": "1", "p": Vector3(-4.31, 4.4, 5.5), "m": Vector2(-3.0, 5.5), "que": "quieta", "t": 3.0, "prisa": true}
			ma._t_act = -1.0
			ma._ci["plato"] = true
		return false
	var q := Vector3(-4.31, 4.4, 5.5)
	if ma._d2(q) < 0.3:
		_pasa("come_libre")
		ma.global_position = Vector3(q.x, ma.global_position.y, q.z)
		return true
	ma._andar(q, 1.5, delta)
	ma._anda(1.5, delta)
	return true

## Lleva mucho sin comer: golpea el suelo con la mano abierta, y se oye en toda la casa.
func _hambre_tick(delta: float) -> void:
	var dm: GwDamian = juego.damian
	var ma: GwMadre = juego.madre
	if dm == null or ma == null or not dm._con_madre() or fase_m != "" or partida.preso:
		return
	hambre += delta / 460.0
	if hambre < 1.0:
		return
	_t_golpes -= delta
	if _t_golpes > 0.0 or ma.caza != GwMadre.C.VAGA or ma.activa or dm.estado != GwDamian.S.PATRULLA or dm._me_buscan() or not dm._esc.is_empty() or String(dm._cita.get("que", "")) in ["mama", "olla"] or re.miedo.guion or re.sierra.con != "":
		return
	_t_golpes = 80.0
	var p := ma.global_position + Vector3(0, 0.1, 0)
	_golpea = 0.01
	for i in 4:
		get_tree().create_timer(1.62 + i * 0.72, false).timeout.connect(func():
			if _golpea <= 0.0:
				return
			ZarekSonido.en(juego, "golpe_madera", p, 12.0, 60.0, 0.45)
			if juego.player.global_position.distance_to(p) < 9.0:
				partida.vibrar(70, 0.7))
	if ma._planta == "1" and ma.mansa:
		dm.oye_a_su_madre(p)
		partida.consejo("hambre", "Golpes en el piso de arriba. Ella tiene hambre: él lo deja todo y va a la cocina a por un plato.")

# ================================================================================================== lo que nota
var _t_nota := 0.0
func _nota_tick(delta: float) -> void:
	_t_nota -= delta
	if _t_nota > 0.0:
		return
	_t_nota = 0.25
	var dm: GwDamian = juego.damian
	if dm == null or not dm.visible or not dm.vive or not dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] or not dm._esc.is_empty() or dm._sosp > 0.0:
		return
	for d in juego.puertas.puertas:
		if not d.has("evan"):
			continue
		if not d["abierta"]:
			d.erase("evan")
			continue
		var c: Vector3 = juego.puertas.centro(d)
		if absf(c.y - dm.global_position.y - 1.1) > 1.4:
			continue
		var l := Vector2(c.x - dm.global_position.x, c.z - dm.global_position.z).length()
		var antes := float(d.get("dm_l", 99.0))
		d["dm_l"] = l
		if l < 3.2 and l > 0.95 and l > antes + 0.02:
			if not dm.tarea.is_empty() or dm.carga != "":
				continue
			var hace := dm.t_reloj - float(d["evan"])
			if dm.va_a_cerrar(d, hace):
				d.erase("evan")
				d.erase("dm_l")
				return
			if juego.player.global_position.distance_to(c) < 9.0:      # a la vista de Evan no se cierra sola
				continue
			d.erase("evan")
			d.erase("dm_l")
			if juego.player.global_position.distance_to(c) > 1.1:
				juego.puertas.abrir(d, false)
			dm.le_extrana(c, hace)
			return

# ================================================================================================== las pisadas
const N_HUELLAS := 220
var _mm: MultiMesh
var _huellas: Array = []      # [x, y, z, giro, pie, rojo, fuerza]
var _i_huella := 0
var _barro := 0.0
var _sangre := 0.0
const CHARCOS := [Vector3(-0.3, 0.8, 7.7), Vector3(4.5, 0.8, -7.2)]
func _huellas_crea() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.115, 0.29)
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://greywood/texturas/huella_barro.png")
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.7
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = q
	_mm.instance_count = N_HUELLAS
	for i in N_HUELLAS:
		_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = GwInterior.CAPA_MUEBLES
	mi.ignore_occlusion_culling = true
	mi.custom_aabb = AABB(Vector3(-60, -9, -60), Vector3(120, 24, 120))
	add_child(mi)

func _huella_pon(h: Array) -> void:
	var b := Basis(Vector3.UP, float(h[3]) + PI * 0.5)
	if int(h[4]) == 0:
		b = b * Basis.from_scale(Vector3(-1, 1, 1))
	var i := _i_huella % N_HUELLAS
	_i_huella += 1
	_mm.set_instance_transform(i, Transform3D(b, Vector3(float(h[0]), float(h[1]), float(h[2]))))
	_mm.set_instance_color(i, (Color(0.55, 0.05, 0.03) if int(h[5]) == 1 else Color(0.8, 0.72, 0.6)) * Color(1, 1, 1, float(h[6])))

## (cuerpo.gd) Cada paso de Evan. Viene de fuera con barro en las botas, o acaba de pisar sangre.
func paso(p: Vector3, yaw: float, pie: float, fuera: bool) -> void:
	if not re.activa:
		return
	if fuera:
		_barro = 1.0
		_sangre = 0.0
		return
	for c: Vector3 in CHARCOS + [GwRelato.GANCHO]:
		if absf(c.y - p.y) < 3.2 and Vector2(c.x - p.x, c.z - p.z).length() < 0.65:
			_sangre = 1.0
	var k := maxf(_barro, _sangre)
	if k < 0.06:
		return
	var y := _alto(p + Vector3(0, 0.25, 0), p.y)
	if absf(y - p.y) > 0.12:
		return
	var s := Vector3(cos(yaw), 0, -sin(yaw)) * 0.10 * pie
	var h := [snappedf(p.x + s.x, 0.01), snappedf(y + 0.007, 0.001), snappedf(p.z + s.z, 0.01), snappedf(yaw, 0.01), 1 if pie > 0.0 else 0, 1 if _sangre >= _barro else 0, snappedf(k * 0.85, 0.01)]
	_huellas.append(h)
	if _huellas.size() > N_HUELLAS:
		_huellas.pop_front()
	_huella_pon(h)
	_barro *= 0.93
	_sangre *= 0.90

# ================================================================================================== la noche avanza
func _noche_tick() -> void:
	var k := clampf((float(re.fase) - 2.0) / 31.0, 0.0, 1.0)
	if absf(k - _k_noche) < 0.02:
		return
	_k_noche = k
	juego.interior.gasta_velas(lerpf(1.0, 0.42, k))
	juego.vida.crecen_charcos(lerpf(1.0, 2.1, k))
	juego.clima.fuerza = k
	var olla := re.get_node_or_null("OllaCena")
	if olla:
		var n := 0 if k < 0.3 else (1 if k < 0.65 else 2)
		if int(olla.get_meta("n", 0)) != n:
			olla.set_meta("n", n)
			var ruta := "res://greywood/hogar/olla_cena_%d.glb" % n if n > 0 else "res://greywood/hogar/olla_cena.glb"
			if ResourceLoader.exists(ruta):
				var otra: Node = (load(ruta) as PackedScene).instantiate()
				var a := olla.find_children("*", "MeshInstance3D", true, false)
				var b := otra.find_children("*", "MeshInstance3D", true, false)
				if a.size() > 0 and b.size() > 0:
					(a[0] as MeshInstance3D).mesh = (b[0] as MeshInstance3D).mesh
				otra.free()

# ================================================================================================== cada fotograma
func tick(delta: float) -> void:
	_noche_tick()
	if partida.prueba and not en_prueba and not juego.madre.libre_en_prueba:
		return
	_hambre_tick(delta)
	_nota_tick(delta)
	# ella se ha ido a otra cosa (la caza, el sótano) y dejó el plato a medias
	if fase_m != "" and juego.madre.caza != GwMadre.C.VAGA and juego.madre.caza != GwMadre.C.ESCALERA:
		if juego.madre.mansa:
			juego.puertas._poner(_puerta(), 0.0)
		if fase_m != "va":
			lleno.visible = false
			vacio.visible = true
			vacio.global_position = FUERA_VA
		_pasa("")
