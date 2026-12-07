class_name ZarekDefensa
extends Node
## Defenderse sin dejar de ser vulnerable: nada mata a Damián, solo compra unos segundos.
## - ARMA DE MANO (atizador, cuchillo, martillo): una sola a la vez. Si te atrapa, FORCEJEO: machaca USAR y se la
##   clavas; huye herido y el arma se pierde. Cada herida le enseña a cubrirse (el siguiente forcejeo es más duro).
## - OBJETOS LANZADOS (botellas, sillas…): si le dan, lo aturden un momento.
## - TRAMPA DE CAZA: se pone en el suelo; si la pisa, se queda atrapado unos segundos rugiendo.
## - ESCOPETA DE JULIÁN: aparece solo algunas noches, con uno o dos cartuchos. Lo derriba un buen rato, pero el
##   disparo se oye en toda la casa y después vuelve furioso.

## Armas de mano: se ven en la mano izquierda y se usan con GOLPEAR. Ninguna le mata: lo aturden (segundos) y se
## desgastan (usos). alcance en metros; rapidez = tiempo entre golpes.
const ARMAS := {
	"atizador": {"nombre": "el atizador", "rompe": "El atizador se quedó doblado dentro de él.", "modelo": "w_atizador", "alcance": 2.0, "aturde": 2.2, "usos": 4, "rapidez": 0.95},
	"cuchillo": {"nombre": "el cuchillo de cocina", "rompe": "El cuchillo se quedó clavado en su hombro.", "modelo": "w_cuchillo", "alcance": 1.45, "aturde": 1.6, "usos": 6, "rapidez": 0.55},
	"martillo": {"nombre": "el martillo", "rompe": "Le partí algo con el martillo. El mango se rompió.", "modelo": "w_martillo", "invertir": true, "alcance": 1.6, "aturde": 2.8, "usos": 3, "rapidez": 1.1},
	"hacha": {"nombre": "el hacha", "rompe": "El hacha se quedó clavada en él. No pude sacarla.", "modelo": "w_hacha", "alcance": 1.8, "aturde": 2.6, "usos": 5, "rapidez": 0.9},
	"palanca": {"nombre": "la barra de hierro", "rompe": "La barra se me escapó de las manos y rodó escaleras abajo.", "modelo": "s_palanca", "alcance": 1.9, "aturde": 2.4, "usos": 5, "rapidez": 1.0},
}
## Dónde puede haber un arma a la vista (sala → arma).
const A_LA_VISTA := [["Salón con chimenea", "atizador"], ["Biblioteca", "atizador"], ["Cocina", "cuchillo"],
	["Despensa", "cuchillo"], ["Sala de calderas", "martillo"], ["Estudio del padre", "atizador"], ["Comedor formal", "cuchillo"],
	["Cuarto de servicio", "martillo"], ["Taller", "palanca"], ["Cochera", "palanca"], ["Cochera", "hacha"], ["Taller", "hacha"], ["Sala de calderas", "hacha"], ["Antecocina", "cuchillo"], ["Cuarto de plancha", "palanca"]]

var j: Node  # ZarekJuego
var arma := ""
var cepos := 0
var escopeta := false
var cartuchos := 0
var suelo: Array = []          # armas a la vista {pos, tipo, nodo, cogida}
var trampas: Array = []        # cepos puestos {pos, nodo}
var lanzados: Array = []       # {cuerpo, t}
var usos := 0                  # golpes que le quedan al arma de la mano
var _t_golpe := 0.0
var _golpeando := false
var _mano_base := Vector3(-0.24, -0.22, -0.45)
const POSE_REPOSO := Vector3(0.0, 0.0, 0.0)
const POSE_AMAGO := [Vector3(-0.06, 0.05, 0.04), Vector3(0.15, 0.0, 0.55)]
const POSE_GOLPE := [Vector3(0.07, -0.05, -0.06), Vector3(-0.1, 0.0, -0.8)]
var _forcejeo := 0.0
var _toques := 0
var _necesarios := 6
var _mano: Node3D
var _cache_modelos := {}

## Reparte las defensas de la noche entre el suelo y los cajones (con la misma semilla que el resto).
func preparar(m: ZarekMansion, muebles: Array, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = (seed if seed != 0 else 555) + 61
	# dos armas a la vista en salas distintas
	var sitios := A_LA_VISTA.duplicate()
	for i in range(sitios.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var t0 = sitios[i]
		sitios[i] = sitios[k]
		sitios[k] = t0
	ZarekTerror._rng.seed = (seed if seed != 0 else 555) + 62
	for s in sitios:
		if suelo.size() >= 3:
			break
		var r := m._sala_por_nombre(s[0])
		if r.is_empty():
			continue
		var p := ZarekTerror._sitio_libre(m, r, 0.6)
		if p == Vector3.INF:
			continue
		var n := _orientado(_modelo_arma(s[1]), Vector3.RIGHT)
		var piv := Node3D.new()
		piv.position = p + Vector3(0, 0.01, 0)
		piv.rotation.y = rng.randf() * TAU
		piv.set_meta("dyn", true)
		piv.add_child(n)
		m._house.add_child(piv)
		n = piv
		suelo.append({"pos": p, "tipo": s[1], "nodo": n, "cogida": false})
	# en los cajones vacíos: otra arma, una trampa de caza y, algunas noches, la escopeta con cartuchos
	var vacios := muebles.filter(func(x): return x.tipo != "" and String(x.botin) == "")
	for i in range(vacios.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var t0 = vacios[i]
		vacios[i] = vacios[k]
		vacios[k] = t0
	var botin: Array = ["arma:" + ["cuchillo", "martillo", "atizador"][rng.randi_range(0, 2)], "cepo", "cepo"]
	# la escopeta del padre está en su caja fuerte (ZarekInteraccion); en los cajones, algún cartucho suelto
	if seed == 0 or rng.randf() < 0.5:
		botin.append("cartucho")
	for i in mini(botin.size(), vacios.size()):
		vacios[i].botin = botin[i]
	print("ZAREK defensa: %d armas a la vista, en cajones %s" % [suelo.size(), str(botin)])

## Modelo del arma (Objaverse si está, si no hecho por código).
func _modelo_arma(tipo: String) -> Node3D:
	# (la escopeta del padre: una Remington 870 de madera de verdad; la de dos cañones de antes era de cajas negras
	# al verse en primera persona)
	var ruta := "res://zarek/objetos/%s.glb" % String(ARMAS.get(tipo, {}).get("modelo", "w_escopeta870" if tipo == "escopeta" else "w_" + tipo))
	if ResourceLoader.exists(ruta):
		if not _cache_modelos.has(ruta):
			_cache_modelos[ruta] = load(ruta)
		return (_cache_modelos[ruta] as PackedScene).instantiate()
	var n := Node3D.new()
	var hierro := StandardMaterial3D.new()
	hierro.albedo_color = Color(0.16, 0.15, 0.14)
	hierro.metallic = 0.8
	hierro.roughness = 0.45
	var madera := StandardMaterial3D.new()
	madera.albedo_color = Color(0.3, 0.18, 0.1)
	madera.roughness = 0.8
	var piezas: Array = []
	match tipo:
		"atizador":
			piezas = [[Vector3(0.02, 0.75, 0.02), Vector3(0, 0, 0), hierro], [Vector3(0.02, 0.09, 0.02), Vector3(0.03, 0.36, 0), hierro], [Vector3(0.05, 0.1, 0.05), Vector3(0, -0.38, 0), madera]]
		"cuchillo":
			piezas = [[Vector3(0.035, 0.2, 0.005), Vector3(0, 0.1, 0), hierro], [Vector3(0.03, 0.12, 0.025), Vector3(0, -0.06, 0), madera]]
		"martillo":
			piezas = [[Vector3(0.03, 0.32, 0.03), Vector3(0, 0, 0), madera], [Vector3(0.12, 0.04, 0.04), Vector3(0, 0.17, 0), hierro]]
		"escopeta":
			piezas = [[Vector3(0.05, 0.05, 0.6), Vector3(0, 0, -0.3), hierro], [Vector3(0.06, 0.1, 0.35), Vector3(0, -0.03, 0.15), madera]]
		_:
			piezas = [[Vector3(0.1, 0.1, 0.1), Vector3.ZERO, hierro]]
	for pz in piezas:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = pz[0]
		mi.mesh = bm
		mi.position = pz[1]
		mi.material_override = pz[2]
		n.add_child(mi)
	return n

## Gira el modelo para que su lado más largo apunte a `eje` (tumbado en el suelo: RIGHT; en la mano: FORWARD)
## y lo apoya con su punto más bajo en y = 0 (solo para el suelo).
static func _orientado(n: Node3D, eje: Vector3) -> Node3D:
	var caja := AABB()
	var primera := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		var t := _transform_rel(n, m3)
		var b := t * m3.get_aabb()
		caja = b if primera else caja.merge(b)
		primera = false
	if primera:
		return n
	var largo := caja.get_longest_axis()
	var raiz := Node3D.new()
	raiz.add_child(n)
	var q := Quaternion(largo.normalized(), eje.normalized())
	n.quaternion = q
	var c := caja.get_center()
	n.position = -(q * c)
	if eje == Vector3.RIGHT:
		# apoyado en el suelo: la mitad del grosor por encima
		var rot := Basis(q) * caja.size
		var grueso := absf(rot.y)
		n.position.y += grueso * 0.5
	return raiz

static func _transform_rel(raiz: Node3D, n: Node3D) -> Transform3D:
	var t := Transform3D()
	var x: Node = n
	while x != null and x != raiz:
		if x is Node3D:
			t = (x as Node3D).transform * t
		x = x.get_parent()
	return t

func arma_cerca(p: Vector3) -> Dictionary:
	for a in suelo:
		if not a.cogida and absf(p.y - (a.pos as Vector3).y) < 1.5 and Vector2(p.x - a.pos.x, p.z - a.pos.z).length() < 1.4:
			return a
	return {}

func coger_del_suelo(a: Dictionary) -> String:
	if arma != "":
		return "Ya llevo %s. No puedo con dos." % ARMAS[arma].nombre
	a.cogida = true
	arma = a.tipo
	usos = int(ARMAS[arma].usos)
	j._a_la_mano(a.nodo)
	j._consejo("golpear", "Con un arma en la mano: GOLPEAR lo aturde unos segundos (no lo mata). Se gasta con cada golpe.")
	return "Cojo %s. Puedo golpearle para escapar… pero no lo voy a matar." % ARMAS[arma].nombre

## Botín de un cajón relacionado con la defensa. Devuelve el mensaje (o "" si no era de defensa).
func botin(b: String) -> String:
	if b.begins_with("arma:"):
		var t := b.trim_prefix("arma:")
		if arma != "":
			return "Hay %s… pero ya llevo %s." % [ARMAS[t].nombre, ARMAS[arma].nombre]
		arma = t
		usos = int(ARMAS[t].usos)
		j._consejo("golpear", "Con un arma en la mano: GOLPEAR lo aturde unos segundos (no lo mata). Se gasta con cada golpe.")
		return "¡%s! Puedo golpearle para escapar… pero no lo voy a matar." % ZarekDiario.may(String(ARMAS[t].nombre))
	match b:
		"cepo":
			cepos += 1
			return "Una trampa de caza. Puedo dejarla en el suelo donde vaya a pasar (USAR sin nada delante)."
		"escopeta":
			escopeta = true
			cartuchos += 1
			return "La escopeta del padre… con un cartucho dentro.\nNo lo matará. Pero lo tirará al suelo."
		"cartucho":
			cartuchos += 1
			return "Un cartucho de escopeta." + ("" if escopeta else " ¿Dónde estará el arma?")
	return ""

func poner_trampa(p: Vector3, yaw: float) -> void:
	if cepos <= 0:
		return
	cepos -= 1
	var n := ZarekGore.cepo(j.mansion, p, false, yaw)
	n.set_meta("dyn", true)
	trampas.append({"pos": p, "nodo": n})
	j.sound_at("llaves", p + Vector3(0, 0.3, 0), -6.0)

func lanzado(cuerpo: RigidBody3D) -> void:
	lanzados.append({"cuerpo": cuerpo, "t": 2.0})

## Forcejeo: ¿puede defenderse ahora? Lo llama el juego cuando Damián la atrapa.
func puede_forcejear() -> bool:
	# con las manos también se puede (más difícil); solo en Pesadilla, sin arma, no hay escapatoria
	return arma != "" or (j.dif < 2 and not has_meta("sin_manos"))

func empezar_forcejeo() -> void:
	_necesarios = [4, 6, 9][j.dif] + j.elena.heridas * 2
	if arma == "":
		_necesarios = [7, 10, 99][j.dif] + j.elena.heridas
		_forcejeo = 2.8
	_toques = 0
	_forcejeo = maxf(_forcejeo, 2.4)
	# sin barra: el rojo de los bordes se va apagando a medida que te zafas
	j.vig_mat.set_shader_parameter("red", 1.0)
	j.message("¡FORCEJEA! ¡TOCA USAR SIN PARAR!", 2.4)
	if arma != "":
		_ver_arma(true)

var _arma_en_brazos := ""
func _ver_arma(v: bool) -> void:
	# con los brazos de verdad el arma va en el puño izquierdo (hueso «arma»)
	if j.brazos:
		if j.brazos is ZarekBrazos and j.brazos._escopeta_t > 0.0:
			return   # está sacando la escopeta
		var t := arma if v else ""
		if t != _arma_en_brazos:
			_arma_en_brazos = t
			var mod: Node3D = null
			if j.brazos is ZarekBrazosH or j.brazos is ZarekEnMano:
				# los brazos de animador (o la vista sin manos) colocan el arma ellos mismos
				mod = _modelo_arma(t) if t != "" else null
			elif ZarekBrazos.DOS_MANOS.has(t):
				# de dos manos: el modelo tal cual (los brazos saben dónde va cada mano)
				mod = _modelo_arma(t)
			elif t != "":
				mod = _orientado(_modelo_arma(t), Vector3.UP)
				if bool(ARMAS[t].get("invertir", false)):
					var giro := Node3D.new()
					giro.add_child(mod)
					mod.rotation.x = PI   # la cabeza del martillo arriba
					mod = giro
			j.brazos.poner_arma(t, mod)
		return
	if v and _mano == null:
		_mano = mano_con_arma(arma)
		j.player.camera.add_child(_mano)
		_mano.position = _mano_base
		_mano.rotation = POSE_REPOSO
		for mi in _mano.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).layers = 1 << 19   # capa de la mano (no la tapa la pared)
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif not v and _mano:
		_mano.queue_free()
		_mano = null

func _recargar() -> void:
	if j.brazos is ZarekBrazos and j.brazos._dos == "escopeta":
		j.brazos.accion("escopeta_recarga")

func disparar() -> void:
	if not escopeta or cartuchos <= 0:
		return
	if j.brazos is ZarekEnMano and j.brazos._escopeta_t > 0.0:
		return   # aún está con el disparo anterior
	cartuchos -= 1
	var e: ZarekElena = j.elena
	var p: Vector3 = j.player.global_position
	if j.brazos is ZarekBrazos:
		# las dos manos en la escopeta: la saca, dispara (retroceso) y, si quedan cartuchos, recarga; la linterna
		# pasa al pecho mientras tanto
		j.brazos.sacar_escopeta(2.6 if cartuchos > 0 else 1.5)
		_arma_en_brazos = "escopeta"
		j.brazos.poner_arma("escopeta", _modelo_arma("escopeta"))
		await j.get_tree().create_timer(0.3).timeout
		j.brazos.accion("escopeta_disparo")
		if cartuchos > 0:
			j.get_tree().create_timer(0.8).timeout.connect(_recargar)
	if j.brazos is ZarekEnMano:
		# sin manos: la sube, dispara (fogonazo, humo, retroceso), corre la corredera y salta el cartucho vacío
		j.brazos.preparar_bombeo(cartuchos > 0)
		j.brazos.sacar_escopeta(1.75 if cartuchos > 0 else 1.25)
		await j.get_tree().create_timer(0.3).timeout
		j.brazos.accion("escopeta_disparo")
	elif j.brazos is ZarekBrazosH:
		# las mismas manos: la saca con las dos manos (la linterna al pecho), dispara y el retroceso la levanta
		j.brazos.sacar_escopeta(2.2)
		j.brazos.accion("escopeta_disparo")
	# el arma aparece, retrocede y desaparece
	var g := _orientado(_modelo_arma("escopeta"), Vector3.FORWARD)
	if j.brazos and j.brazos.get("_escopeta_t") != null and float(j.brazos._escopeta_t) > 0.0:
		g.visible = false
	j.player.camera.add_child(g)
	g.position = Vector3(0.2, -0.3, -0.65)
	var tw := create_tween()
	tw.tween_property(g, "position:z", -0.2, 0.06)
	tw.tween_property(g, "rotation:x", 0.35, 0.08)
	tw.tween_interval(0.5)
	tw.tween_callback(g.queue_free)
	Aether.flash(Color(1.0, 0.85, 0.6), 0.25)
	j.player.shake(16.0)
	j.sound_at("disparo" if ZarekSonido.hay("disparo") else "portazo", p + Vector3(0, 1.5, 0), 6.0)
	var to := e.global_position - p
	to.y = 0.0
	var mira: Vector3 = j.player.look_dir()
	mira.y = 0.0
	var acierta: bool = e.visible and e.state != ZarekElena.S.DORMANT and to.length() < 16.0 and mira.normalized().dot(to.normalized()) > 0.93
	if acierta:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.5, 0), e.global_position + Vector3(0, 1.4, 0))
		q.collision_mask = 1
		acierta = j.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	if acierta:
		e.heridas += 1
		e.aturdir(3.0)
		j.sound_at("damian_rugido", e.global_position + Vector3(0, 1.6, 0), 4.0)
		j.message("Cayó al suelo… se levanta y se arrastra lejos.\nVolverá. Y volverá furioso.", 3.5)
		await j.get_tree().create_timer(3.0).timeout
		e.vanish(45.0)
		e.aggro += 1
		if j.tension:
			j.tension._poner_fase("respiro")
	else:
		j.message("Fallé. Y todo el mundo en esta casa lo ha oído.", 2.5)
	# el disparo se oye en toda la casa
	e.hear(p, 999.0)

func tick(delta: float) -> void:
	var e: ZarekElena = j.elena
	if e == null:
		return
	# forcejeo
	if _forcejeo > 0.0:
		_forcejeo -= delta
		if Input.is_action_just_pressed("usar") or ((j.autotest or j.has_meta("bot")) and Engine.get_process_frames() % 6 == 0):
			_toques += 1
			j.player.shake(3.0)
			if _mano:
				_mano.position.z = -0.6
		if _mano:
			_mano.position.z = lerpf(_mano.position.z, -0.45, minf(1.0, delta * 10.0))
		j.vig_mat.set_shader_parameter("red", 1.0 - 0.85 * clampf(float(_toques) / float(_necesarios), 0.0, 1.0))
		if _toques >= _necesarios:
			_forcejeo = 0.0
			_ganar_forcejeo()
		elif _forcejeo <= 0.0:
			_ver_arma(false)
			j._morir_atrapada()
		return
	# objetos lanzados que le dan
	for x in lanzados.duplicate():
		x.t -= delta
		var c: RigidBody3D = x.cuerpo
		if x.t <= 0.0 or not is_instance_valid(c):
			lanzados.erase(x)
			continue
		if e.visible and c.linear_velocity.length() > 2.5 and c.global_position.distance_to(e.global_position + Vector3(0, 1.2, 0)) < 0.9:
			lanzados.erase(x)
			e.aturdir(1.8)
			j.sound_at("golpe_madera", c.global_position, 2.0)
			j.message("¡Le di! Está aturdido… ¡corre!", 1.8)
	# trampas de caza
	if e.visible and e.state != ZarekElena.S.DORMANT and e.aturdido <= 0.0:
		for t in trampas.duplicate():
			var tp: Vector3 = t.pos
			if absf(tp.y - e.global_position.y) < 1.0 and Vector2(tp.x - e.global_position.x, tp.z - e.global_position.z).length() < 0.55:
				trampas.erase(t)
				e.global_position = Vector3(tp.x, e.global_position.y, tp.z)
				e.aturdir(9.0)
				if is_instance_valid(t.nodo):
					t.nodo.queue_free()
				ZarekGore.cepo(j.mansion, tp, true, randf() * TAU)
				j.sound_at("cepo_salta" if ZarekSonido.hay("cepo_salta") else "golpe_madera", tp + Vector3(0, 0.3, 0), 4.0)
				j.sound_at("damian_rugido", e.global_position + Vector3(0, 1.6, 0), 4.0)
				if j.player.global_position.distance_to(tp) < 25.0:
					j.message("¡Ha pisado la trampa! Se oye cómo tira de la cadena…", 2.5)
				break

func _ganar_forcejeo() -> void:
	var e: ZarekElena = j.elena
	j.vig_mat.set_shader_parameter("red", 0.0)
	j.sound_at("carne" if ZarekSonido.hay("carne") else "aplastar", e.global_position + Vector3(0, 1.3, 0), 2.0)
	j.sound_at("damian_rugido", e.global_position + Vector3(0, 1.6, 0), 4.0)
	Aether.flash(Color(0.5, 0.0, 0.0), 0.3)
	j.player.shake(12.0)
	var msg := ""
	if arma == "":
		msg = "Le metí los dedos en los ojos y me solté."
	else:
		usos -= 2
		if usos <= 0:
			msg = String(ARMAS[arma].rompe)
			arma = ""
			_ver_arma(false)
		else:
			msg = "Le di con %s y me solté." % ARMAS[arma].nombre
	e.heridas += 1
	e.aturdido = 0.0
	e.set_state(ZarekElena.S.FLEE, 2.5)
	e.repel(j.player.global_position)
	e.timer = 2.5
	j.message(msg + "\nHuye herido. Pero la próxima vez se cubrirá mejor.", 3.5)
	j.state = "juego"
	j.player.frozen = false
	if j.tension:
		j.tension._poner_fase("respiro")
	await j.get_tree().create_timer(3.0).timeout
	e.can_catch = true


# ---------------- golpear con el arma de la mano ----------------
## El arma siempre a la vista en la mano izquierda mientras la llevas, con su balanceo al andar.
func mano_tick(delta: float) -> void:
	_t_golpe = maxf(0.0, _t_golpe - delta)
	var ver: bool = arma != "" and j.state in ["juego", "forcejeo"] and j.hidden_in.is_empty()
	if j.brazos:
		_ver_arma(ver)
		return
	if ver and _mano == null:
		_ver_arma(true)
	elif not ver and _mano and _forcejeo <= 0.0:
		_ver_arma(false)
	if _mano and not _golpeando and _forcejeo <= 0.0:
		var v: float = Vector2(j.player.velocity.x, j.player.velocity.z).length()
		var t := Time.get_ticks_msec() / 1000.0
		var bob := Vector3(sin(t * 7.0) * 0.012, absf(cos(t * 7.0)) * 0.014, 0) * clampf(v / 3.0, 0.0, 1.0)
		_mano.position = _mano.position.lerp(_mano_base + bob + Vector3(0, sin(t * 1.6) * 0.004, 0), minf(1.0, delta * 10.0))
		_mano.rotation = _mano.rotation.lerp(POSE_REPOSO, minf(1.0, delta * 8.0))

## GOLPEAR: amago, golpe en diagonal y vuelta. Si Damián (o la madre) está delante y al alcance, lo aturde.
func golpear() -> void:
	if arma == "" or _t_golpe > 0.0 or _golpeando or _forcejeo > 0.0:
		return
	if _mano == null:
		_ver_arma(true)
	var a: Dictionary = ARMAS[arma]
	_t_golpe = float(a.rapidez)
	if j.brazos:
		# la animación del brazo (amago, golpe y vuelta); el golpe llega a los 0,3 s
		var vel := clampf(0.75 / maxf(0.55, float(a.rapidez)) * 0.9, 0.7, 1.3)
		j.brazos.accion("golpe", vel)
		j.sound_at("silbido" if ZarekSonido.hay("silbido") else "cortina", j.player.global_position + Vector3(0, 1.5, 0), -8.0)
		await j.get_tree().create_timer(0.3 * 0.75 / vel).timeout
		_resolver_golpe(a)
		return
	_golpeando = true
	var tw := create_tween()
	tw.tween_property(_mano, "position", _mano_base + POSE_AMAGO[0], 0.13).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_mano, "rotation", POSE_AMAGO[1], 0.13)
	tw.tween_property(_mano, "position", _mano_base + POSE_GOLPE[0], 0.09).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_mano, "rotation", POSE_GOLPE[1], 0.09)
	tw.tween_interval(0.07)
	tw.tween_property(_mano, "position", _mano_base, 0.28)
	tw.parallel().tween_property(_mano, "rotation", POSE_REPOSO, 0.28)
	tw.tween_callback(func(): _golpeando = false)
	j.sound_at("silbido" if ZarekSonido.hay("silbido") else "cortina", j.player.global_position + Vector3(0, 1.5, 0), -8.0)
	j.player.velocity *= 0.6
	await j.get_tree().create_timer(0.2).timeout
	_resolver_golpe(a)

func _resolver_golpe(a: Dictionary) -> void:
	var blanco := _blanco(float(a.alcance))
	if blanco == null:
		j.elena.hear(j.player.global_position, 4.0)
		return
	usos -= 1
	if j.brazos is ZarekEnMano:
		j.brazos.impacto()
	var es_madre: bool = blanco != j.elena
	blanco.aturdir(float(a.aturde) * (0.6 if es_madre else 1.0), "golpe")
	blanco.repel(j.player.global_position)
	j.sound_at("carne" if ZarekSonido.hay("carne") else "golpe_madera", blanco.global_position + Vector3(0, 1.4, 0), 3.0)
	j.sound_at("damian_rugido" if not es_madre else "grito", blanco.global_position + Vector3(0, 1.6, 0), 2.0)
	j.player.shake(9.0)
	Aether.hitstop(0.07)
	Aether.flash(Color(0.45, 0.0, 0.0), 0.15)
	if es_madre:
		j.huida.subir_furia(8.0, "golpe")
	if usos <= 0:
		j.message(String(a.rompe), 2.5)
		arma = ""
		_ver_arma(false)
	else:
		j.message("¡Le di! ¡Corre!" if not es_madre else "Retrocede… pero ahora está más furiosa.", 1.5)

## A quién le da el golpe: el más cercano delante, al alcance y sin nada en medio.
func _blanco(alcance: float) -> ZarekElena:
	var p: Vector3 = j.player.global_position
	var mira: Vector3 = j.player.look_dir()
	mira.y = 0.0
	mira = mira.normalized()
	var mejor: ZarekElena = null
	var dmin := 99.0
	for e in [j.elena, j.huida.madre if j.huida else null]:
		if e == null or not is_instance_valid(e) or not (e as ZarekElena).visible or (e as ZarekElena).state == ZarekElena.S.DORMANT:
			continue
		var to: Vector3 = (e as Node3D).global_position - p
		to.y = 0.0
		var d := to.length()
		if d > alcance + 0.35 or d < 0.01 or mira.dot(to / d) < 0.55:
			continue
		if d < dmin:
			dmin = d
			mejor = e
	return mejor


## Mano izquierda de Sofía (el mismo brazo de la linterna, en espejo y sin la linterna) agarrando el arma por el
## mango, en el sitio donde la otra mano agarra la linterna.
var _brazo_res: PackedScene
func mano_con_arma(tipo: String) -> Node3D:
	var raiz := Node3D.new()
	if _brazo_res == null and ResourceLoader.exists("res://zarek/modelos/sofia_mano.glb"):
		_brazo_res = load("res://zarek/modelos/sofia_mano.glb")
	var arma_n := _orientado(_modelo_arma(tipo), Vector3.RIGHT if false else Vector3.FORWARD)
	if _brazo_res == null:
		raiz.add_child(arma_n)
		return raiz
	var brazo: Node3D = _brazo_res.instantiate()
	raiz.add_child(brazo)
	# la linterna: todas las mallas salvo la del brazo (la más pequeña en su propio espacio)
	var mallas := brazo.find_children("*", "MeshInstance3D", true, false)
	var caja_lint := AABB()
	var hay := false
	for mi in mallas:
		var m3 := mi as MeshInstance3D
		var t := _transform_rel(brazo, m3)
		var b := t * m3.get_aabb()
		if b.size.length() > 0.5:   # el brazo mide ~0,7 m; la linterna, ~0,25
			continue
		m3.visible = false
		caja_lint = b if not hay else caja_lint.merge(b)
		hay = true
	brazo.rotation = Vector3(-0.08, 2.95, 0.45)
	# el arma, con el mango donde estaba el cuerpo de la linterna y la cabeza hacia delante
	var eje := caja_lint.get_longest_axis().normalized() if hay else Vector3.FORWARD
	var largo := _largo(arma_n)
	var piv := Node3D.new()
	brazo.add_child(piv)
	piv.position = caja_lint.get_center() if hay else Vector3.ZERO
	piv.quaternion = Quaternion(Vector3.FORWARD, eje if eje.dot(caja_lint.get_center()) > 0.0 else -eje)
	piv.add_child(arma_n)
	# de pie en el puño (como se agarra un atizador), no hacia delante como la linterna
	arma_n.rotation.x = PI * 0.5
	arma_n.position = Vector3(0, largo * 0.5 - 0.07, 0)
	# espejo: es la mano izquierda
	raiz.scale = Vector3(-1, 1, 1)
	return raiz

func _largo(n: Node3D) -> float:
	var caja := AABB()
	var primera := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b := _transform_rel(n, mi as MeshInstance3D) * (mi as MeshInstance3D).get_aabb()
		caja = b if primera else caja.merge(b)
		primera = false
	return caja.get_longest_axis_size()
