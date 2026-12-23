extends Node3D
class_name GwRelato
## LA NOCHE DE EVAN. La historia del juego, de principio a fin (documento «GREYWOOD: La cena»):
## Evan despierta en un armario con un papel de su hermana en la mano. Los otros cuatro ya están muertos y él no lo sabe.
## Motivo de todo: encontrar a mi hermana y salir vivos de aquí.
##   1 EL ARMARIO  papel de Inés, linterna, radio, la puerta encadenada
##   2 TOMÁS       la llave del cinto de Damian, el cuarto de tortura, la segueta, los tres eslabones
## Cada fase tiene su frase, su porqué y dos pistas (PASOS). Lo que se toca sale de `puntos()`; lo que se hace con el dedo
## en la cadena, de corte.gd; los retratos que miran, de ojos.gd. Damian y la madre están siempre en la casa (`vivir`).
## Con `activa`, la historia de antes no existe: ni sus objetos, ni sus notas, ni sus sistemas.

enum F { NO, ARMARIO, SALIR, MESA, RADIO, PUERTA, LLAVE, TALLER, CORTAR, ROTA }
const ARMARIO := {"t": "Armario bajo la escalera", "s": "", "pos": Vector3(-3.1, 0.8, -3.6), "tipo": "armario", "ext": false}
const SALIDA := Vector3(-1.75, 0.82, -3.35)
const PUERTA := "0:-0.5:9"
const P_TALLER := "-1:6:-7.6"
const CADENA := Vector3(-0.5, 1.92, 8.86)
const OLLA := Vector3(7.0, 1.74, -8.42)
const MOCHILA := Vector3(9.0, 0.8, 7.35)
const TELEFONO := Vector3(2.62, 0.8, 6.3)
const GANCHO := Vector3(8.9, -2.6, -3.55)
const MESA_SEG := Vector3(8.5, -1.72, -2.35)
const GASOLINA := Vector3(-6.45, 0.8, 1.35)
const PAPEL := "«Evan:\n\nNo hagas ruido. Hay un hombre en la casa.\n\nNos han echado algo en la comida. Tú eres el que más comió y no consigo despertarte.\n\nVoy por los demás y vuelvo por ti. No salgas hasta que vuelva.\n\nInés.»"

## [frase, por qué, primera pista, segunda pista, planta, sala]
const PASOS := {
	F.ARMARIO: ["No hagas ruido", "Hay alguien ahí fuera.", "", "", "0", "Vestíbulo y escalera principal"],
	F.SALIR: ["Lee el papel que tienes en la mano", "Es la letra de Inés.", "", "", "0", "Vestíbulo y escalera principal"],
	F.MESA: ["Inés no ha vuelto. Encuéntrala", "Dijo que volvía. No ha vuelto.", "«Lo último que recuerdo es la mesa. Mi mochila tiene que seguir allí, con la linterna».", "«El comedor: la puerta del este del vestíbulo, y luego a la derecha. Quedan velas encendidas».", "0", "Comedor"],
	F.RADIO: ["Coge tu mochila", "La linterna y la radio están dentro.", "«Estaba al lado de mi silla».", "«Al otro lado de la mesa, junto al ventanal».", "0", "Comedor"],
	F.PUERTA: ["Inés está cerca: su radio suena. Mira si la puerta principal se abre", "Cuando la encuentre, tenemos que poder salir de aquí.", "«La puerta por la que entramos. En el vestíbulo».", "«Al sur del vestíbulo, la puerta doble».", "0", "Vestíbulo y escalera principal"],
	F.LLAVE: ["Quítale al hombre la llave de su taller", "Tomás estaba cortando la cadena. La segueta se la ha llevado ese hombre, arrastrándola con algo más.", "«La puerta del taller está en el sótano. Las llaves las lleva colgadas del cinto».", "«Siempre hace lo mismo: el taller, la cocina, el comedor, el pasillo de arriba. Cuando se pare a cortar en la cocina, me acerco por detrás, agachado».", "0", "Cocina"],
	F.TALLER: ["Entra en el taller y busca la segueta", "Sin ella no hay forma de abrir la puerta.", "«En el sótano, al final del pasillo, a la derecha».", "«Cuando él esté arriba. La mesa del fondo».", "-1", "Taller de Damian"],
	F.CORTAR: ["Corta la cadena de la puerta principal", "Tres eslabones. Despacio: cada pasada se oye.", "«Si voy despacio, no suena. Y si él está en el sótano, puedo ir más deprisa».", "«Con aceite en la hoja casi no se oiría. En la cocina hay».", "0", "Vestíbulo y escalera principal"],
	F.ROTA: ["La hoja se ha partido. Hace falta otra", "Queda un eslabón. Uno solo.", "«Alguien más salió de aquí. Hay una ventana abierta, y entra el agua».", "«La ventana del lavadero. Hay una cinta roja atada fuera».", "0", "Lavadero"],
}
const PARTES := {F.ARMARIO: ["UNO", "EL ARMARIO"], F.LLAVE: ["DOS", "TOMÁS"], F.ROTA: ["TRES", "NORA"]}

var juego: Node3D
var partida: GwPartida
var activa := false
var fase: int = F.NO
var t := 0.0
var comido := 0              # veces que ha comido de la olla
var aceite := 0              # la hoja de la sierra, aceitada
var bateria := 70.0          # la linterna
var tiene_radio := false
var hechos := {}             # lo que ya ha pasado o se ha mirado
var corte: GwCorte
var ojos: GwOjos
var gesto: GwGesto
var paso: GwPaso
var _sub := 0
var _t_radio := 40.0
var _t2 := 0.0
var _papel: Node3D
var _bulto: Node3D
var _soga: MeshInstance3D
var _mochila: Node3D
var _tomas: Node3D
var _segueta: Node3D
var _gasolina: Node3D
var _mat_hogar: Material
var _rng := RandomNumberGenerator.new()

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	_rng.randomize()

# ================================================================================================== empezar y continuar
## Lo que cambia en la casa para esta historia. Se llama una vez, al empezar o al cargar.
func montar() -> void:
	if activa:
		return
	activa = true
	partida.actor = "EVAN"
	var h: GwHistoria = juego.historia
	for ob in h.objetos:
		(ob["nodo"] as Node3D).visible = false
	h.objetos.clear()
	h.puntos.clear()
	h.ver_chistes(false)
	h.escondites.append({"t": "Detrás de los bidones", "s": "", "pos": Vector3(6.55, -2.6, -1.9), "tipo": "agachado", "ext": false})
	h.escondites.append({"t": "Bajo la mesa", "s": "", "pos": Vector3(8.4, 0.8, 5.6), "tipo": "cama", "ext": false})
	if juego.get("_figura") != null and juego._figura:
		juego._figura.visible = false
		juego._luz_figura.visible = false
		juego._t_figura = 99999.0
	partida.noche._mostrar(false)
	partida.memoria.nodo.visible = false
	partida.silla.fija = true
	if partida.campanilla.n:
		partida.campanilla.n.visible = false
	juego._t_bienvenida = 0.0
	# las puertas: la principal, encadenada; el cuarto de la madre, cerrado; el taller, con su llave
	_cierra(PUERTA, {"cadena": true})
	_cierra("1:-4:5.5", {"atrancada": true})
	_cierra("1:-6:2", {"atrancada": true})
	_cierra(P_TALLER, {"suya": true})
	gesto = GwGesto.new()
	gesto.name = "Gesto"
	add_child(gesto)
	gesto.construir(juego, partida)
	paso = GwPaso.new()
	paso.name = "Paso"
	add_child(paso)
	paso.construir(juego, partida)
	corte = GwCorte.new()
	corte.name = "Corte"
	add_child(corte)
	corte.construir(juego, partida, self)
	ojos = GwOjos.new()
	ojos.name = "Ojos"
	add_child(ojos)
	ojos.construir(juego, partida, self)
	_poner_cosas()
	# la casa, a oscuras salvo las velas del comedor
	for cid in juego.elec.circuitos:
		juego.elec.circuitos[cid]["on"] = false
		juego.interior.circ_on[cid] = false
	for it in juego.elec.interruptores:
		juego.elec._poner_palanca(it, false)
	juego.interior.aplicar_estado()

func _cierra(id: String, con: Dictionary) -> void:
	var d: Dictionary = juego.puertas.por_id(id)
	if d.is_empty():
		push_warning("GwRelato: no hay puerta %s" % id)
		return
	juego.puertas._poner(d, 0.0)
	d["abierta"] = false
	d.merge(con, true)

func _poner_cosas() -> void:
	var olla := _pon("greywood/hogar/olla_cena", OLLA, 0.5)
	if olla:
		olla.name = "OllaCena"
	_mochila = _pon("greywood/objetos/o_mochila", MOCHILA, 2.4)
	_pon("zarek/objetos/s_telefono", TELEFONO + Vector3(0, 0.0, 0), -PI / 2)
	_segueta = _pon("greywood/hogar/segueta", MESA_SEG, 0.7, Vector3(PI / 2, 0, 0))
	_poner_tomas()
	_gasolina = _pon("zarek/objetos/s_gasolina", GASOLINA, 0.4)
	# las herramientas de Tomás, delante de la puerta, y lo que se llevaron a rastras de allí
	_pon("zarek/objetos/s_martillo_clavos", Vector3(0.35, 0.82, 8.1), 1.1)
	_pon("greywood/objetos/llave_inglesa", Vector3(-1.25, 0.82, 8.25), 0.5)
	var ra: GwRastros = juego.rastros
	if ra:
		ra._suelo("0", "sangre_charco_1", -0.3, 7.7, 1.3, 1.3, 0.7, GwRastros.FRESCA)
		ra._suelo("0", "sangre_salpicadura_2", -1.0, 8.2, 0.9, 0.9, 1.9, GwRastros.FRESCA)
		ra._rastro("0", [Vector2(-0.3, 7.5), Vector2(-0.5, 4.5), Vector2(-0.9, 1.0), Vector2(-1.0, -1.6), Vector2(0.4, -0.6), Vector2(2.4, 0.4), Vector2(4.4, 0.5), Vector2(4.55, -0.9)], GwRastros.FRESCA)
		ra._pared("0", "manos_sangre", 0.0, 7.5, Vector2(0, 1), 1.2, 0.8, 0.8, GwRastros.FRESCA, 1.35)
		ra._cerrar_grupos()

func _pon(m: String, p: Vector3, yaw: float, gira := Vector3.ZERO, padre: Node3D = self) -> Node3D:
	var ruta := "res://%s.glb" % m
	if not ResourceLoader.exists(ruta):
		push_warning("GwRelato: falta %s" % m)
		return null
	var n: Node3D = (load(ruta) as PackedScene).instantiate()
	padre.add_child(n)
	n.rotation = gira
	if gira != Vector3.ZERO:
		n.basis = Basis(Vector3.UP, yaw) * Basis.from_euler(gira)
	else:
		n.rotation.y = yaw
	n.global_position = p
	if m.begins_with("greywood/hogar") and juego.lleno:
		if _mat_hogar == null:
			_mat_hogar = juego.lleno._material()
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = _mat_hogar
	elif m.begins_with("zarek/kit") and juego.interior:
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			for i in (mi as MeshInstance3D).mesh.get_surface_count():
				var mm := (mi as MeshInstance3D).mesh.surface_get_material(i)
				(mi as MeshInstance3D).set_surface_override_material(i, juego.interior._mat_kit(mm.resource_name if mm else ""))
	else:
		ZarekMateriales.arreglar(n)
	return n

## Partida nueva.
func empezar() -> void:
	montar()
	var pl: AetherPlayerFP = juego.player
	juego.flash.visible = false
	partida.sin_linterna = true
	partida._punto = {}
	pl.global_position = SALIDA
	pl.set_look(-PI / 2, 0.0)
	juego.historia.esconderse(ARMARIO)
	juego.madre.vivir(GwMadre.CUARTO_E)
	juego.madre.mansa = true
	juego.damian.vivir(0)
	_escena_armario()
	_a(F.ARMARIO)

func _a(f: int) -> void:
	fase = f
	t = 0.0
	_sub = 0
	partida._obj = "-"
	if PARTES.has(f) and not hechos.has("parte%d" % f):
		hechos["parte%d" % f] = true
		if f != F.ARMARIO:
			partida.titulo(PARTES[f][0], PARTES[f][1])
	partida.guardar()

## Con las manos puestas en algo (la sierra, un gesto) o pasando por un hueco.
func ocupado() -> bool:
	return activa and (corte.abierto or gesto.abierto or paso.yendo)

func info() -> Array:
	return PASOS.get(fase, ["", "", "", "", "", ""])

func estado() -> Dictionary:
	return {"fase": fase, "comido": comido, "aceite": aceite, "bateria": bateria, "radio": tiene_radio, "hechos": hechos.duplicate(), "corte": corte.estado() if corte else {}, "ojos": ojos.estado() if ojos else {}}

func aplicar(s: Dictionary) -> void:
	montar()
	fase = int(s.get("fase", F.MESA))
	comido = int(s.get("comido", 0))
	bateria = float(s.get("bateria", 70.0))
	aceite = int(s.get("aceite", 0))
	tiene_radio = bool(s.get("radio", false))
	hechos = s.get("hechos", {})
	corte.aplicar(s.get("corte", {}))
	ojos.aplicar(s.get("ojos", {}))
	t = 0.0
	_sub = 0
	if fase <= F.SALIR:
		fase = F.MESA
	if fase >= F.PUERTA and _mochila:
		_mochila.visible = false
	if fase >= F.CORTAR and _segueta:
		_segueta.visible = false
	if hechos.has("gas_tomas") and _gasolina:
		_gasolina.visible = false
	if fase >= F.TALLER:
		juego.puertas.por_id(P_TALLER)["libre"] = true
	recolocar()

## Al cargar o al volver tras una muerte: los dos, lejos y a lo suyo.
func recolocar() -> void:
	juego.madre.vivir(GwMadre.CUARTO_E)
	juego.madre.mansa = true
	var y: float = juego.player.global_position.y
	juego.damian.vivir(5 if y < 4.0 else 0)
	juego.damian._t_sordo = 4.0

# ================================================================================================== el principio
## Damian cruza el vestíbulo arrastrando un bulto, se para delante del armario, olfatea… y arriba suena la campanilla.
func _escena_armario() -> void:
	var dm: GwDamian = juego.damian
	dm.model.toma("")
	dm.escena = true
	dm.planta = "0"
	dm.ruta = dm.rutas["0"]
	dm.global_position = Vector3(-0.4, 0.82, 4.8)
	dm.rotation.y = 0.0
	_bulto = _pon("zarek/kit/bulto_envuelto", dm.global_position + Vector3(0, 0.02, 1.5), 0.0)
	_soga = MeshInstance3D.new()
	add_child(_soga)
	_mat_soga = StandardMaterial3D.new()
	_mat_soga.albedo_color = Color(0.2, 0.15, 0.09)
	_mat_soga.roughness = 1.0
	partida._negro.color.a = 1.0
	juego.aviso("")

var _mat_soga: StandardMaterial3D
var _via: Array = []
var _iv := 0

func _escena_tick(delta: float) -> void:
	var dm: GwDamian = juego.damian
	# la vista se va sola detrás de él, despacio; el dedo manda
	var pl: AetherPlayerFP = juego.player
	var w: Vector3 = dm.global_position + Vector3(0, 1.45, 0) - pl.camera.global_position
	pl.set_look(lerp_angle(pl.rotation.y, atan2(-w.x, -w.z), minf(1.0, delta * 1.5)), lerp_angle(pl.head.rotation.x, asin(clampf(w.normalized().y, -1.0, 1.0)), minf(1.0, delta * 1.2)))
	match _sub:
		0:
			# negro: se oye antes de ver
			if t < delta * 1.5:
				ZarekSonido.en(juego, "latido", juego.player.camera.global_position, -6.0, 6.0)
				_via = [Vector3(-0.5, 0.82, 2.0), Vector3(-0.75, 0.82, -1.2), Vector3(-0.9, 0.82, -2.75)]
				_iv = 0
			partida._negro.color.a = clampf(1.0 - (t - 2.6) / 3.2, 0.0, 1.0)
			if t > 5.0 and not hechos.has("d1"):
				hechos["d1"] = true
				juego.aviso("La cabeza me da vueltas. Estoy… dentro de un armario.")
			if t > 3.0 and _anda_escena(delta, 0.72):
				_sub = 1
				_t2 = 0.0
				dm.model.haz("escucha", 0.4) if dm.model.anim.has_animation("escucha") else dm._animar("idle")
				ZarekSonido.en(juego, "damian_olfatea", dm.global_position + Vector3(0, 1.7, 0), 2.0, 14.0)
				partida.consejo("aliento", "Mantén AGUANTAR para contener la respiración cuando lo tengas delante.")
				partida.vibrar(80, 0.5)
		1:
			# delante del armario
			_t2 += delta
			var v: Vector3 = juego.player.global_position - dm.global_position
			dm.rotation.y = lerp_angle(dm.rotation.y, atan2(v.x, v.z) + PI, minf(1.0, delta * 1.6))
			if _t2 > 2.6 and not hechos.has("d2"):
				hechos["d2"] = true
				ZarekSonido.en(juego, "damian_resp", dm.global_position + Vector3(0, 1.7, 0), 2.0, 12.0, 0.85)
				partida.vibrar(120, 0.7)
			if _t2 > (6.0 if partida.conteniendo else 7.5):
				_sub = 2
				_t2 = 0.0
				ZarekSonido.en(juego, "gw_campanilla_sola", Vector3(-7.0, 5.6, 5.5), 6.0, 60.0, 0.9)
		2:
			_t2 += delta
			if _t2 > 0.6 and not hechos.has("d3"):
				hechos["d3"] = true
				dm._animar("idle")
			if _t2 > 2.4:
				_sub = 3
				_via = [Vector3(0.6, 0.82, -0.6), Vector3(2.2, 0.82, 0.45), Vector3(4.4, 0.82, 0.5), Vector3(4.5, 0.82, -0.2)]
				_iv = 0
				for id in ["0:3:0.5", "0:4.5:-1"]:
					var d: Dictionary = juego.puertas.por_id(id)
					if not d["abierta"]:
						juego.puertas.abrir(d, true, Vector3(0, 0.8, 0.5) if id == "0:3:0.5" else Vector3(4.5, 0.8, 1.0))
		3:
			if _anda_escena(delta, 0.8):
				_sub = 4
				_t2 = 0.0
				# desde la puerta del sótano sigue él solo, con su bulto, hasta el taller
				dm.escena = false
				dm._cita = dm._cita_de(dm.dia[0])
				dm._cita["t"] = 55.0
				dm._t_sordo = 40.0
				dm.estado = GwDamian.S.PATRULLA
				dm._cur = ""
				_a(F.SALIR)
				juego.aviso("Se va. Tengo un papel en la mano.")

## Lo lleva por los puntos de `_via` a ese paso. true al acabar.
func _anda_escena(delta: float, v: float) -> bool:
	var dm: GwDamian = juego.damian
	if _iv >= _via.size():
		return true
	var d: Vector3 = _via[_iv] - dm.global_position
	d.y = 0.0
	if d.length() < 0.12:
		_iv += 1
		return _iv >= _via.size()
	var dir := d.normalized()
	dm.rotation.y = lerp_angle(dm.rotation.y, atan2(dir.x, dir.z) + PI, minf(1.0, delta * 3.0))
	dm.global_position += dir * minf(d.length(), v * delta)
	dm.model.haz("anda", 0.3, v)
	dm._cur = "anda"
	_t_pisa -= delta
	if _t_pisa <= 0.0:
		_t_pisa = 0.55 / v
		ZarekSonido.en(juego, "damian_paso", dm.global_position, 0.0, 26.0, _rng.randf_range(0.85, 0.95))
		partida.vibrar(24, 0.4)
	return false
var _t_pisa := 0.0
var _t_arr := 0.0

## El bulto va detrás de su mano, atado con una soga. Mientras lo lleve.
func _bulto_tick(delta: float) -> void:
	if _bulto == null or not is_instance_valid(_bulto):
		return
	var dm: GwDamian = juego.damian
	var mano: Vector3 = dm.model.mano_mundo("Left") if dm.model.has_method("mano_mundo") else dm.global_position + dm.global_basis * Vector3(-0.35, 0.85, 0.2)
	var b := _bulto.global_position
	var v := Vector3(dm.global_position.x - b.x, 0, dm.global_position.z - b.z)
	var tira := v.length() - 1.45
	if tira > 0.0:
		var paso := v.normalized() * tira
		b += paso
		_t_arr -= delta
		if _t_arr <= 0.0:
			_t_arr = 1.25
			ZarekSonido.en(juego, "gw_arrastre", b, 2.0, 24.0, _rng.randf_range(0.8, 0.95))
	b.y = move_toward(b.y, dm.global_position.y + 0.14, delta * 2.0)
	_bulto.global_position = b
	_bulto.rotation.y = lerp_angle(_bulto.rotation.y, atan2(v.x, v.z) + PI / 2, minf(1.0, delta * 3.0))
	# en el taller lo suelta
	if dm.planta == "-1" and not dm.tarea.is_empty():
		_soga.visible = false
		_bulto = null
		dm._coge_arma("-1")
		return
	var a := mano
	var c := b + v.normalized() * 0.78 + Vector3(0, 0.06, 0)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat_soga)
	var lado := (c - a).cross(Vector3.UP).normalized() * 0.011
	var arr := (c - a).normalized().cross(lado).normalized() * 0.011
	for k in 10:
		var p0 := a.lerp(c, k / 10.0) - Vector3(0, sin(k / 10.0 * PI) * 0.09, 0)
		var p1 := a.lerp(c, (k + 1) / 10.0) - Vector3(0, sin((k + 1) / 10.0 * PI) * 0.09, 0)
		var an := [lado, arr, -lado, -arr]
		for q in 4:
			var u: Vector3 = an[q]
			var w: Vector3 = an[(q + 1) % 4]
			for x in [[p0 + u, u], [p1 + u, u], [p1 + w, w], [p0 + u, u], [p1 + w, w], [p0 + w, w]]:
				im.surface_set_normal((x[1] as Vector3).normalized())
				im.surface_add_vertex(x[0])
	im.surface_end()
	_soga.mesh = im
	_soga.global_transform = Transform3D.IDENTITY

# ================================================================================================== cada fotograma
func tick(delta: float) -> void:
	if not activa or fase == F.NO:
		return
	t += delta
	_bulto_tick(delta)
	corte.tick(delta)
	gesto.tick(delta)
	ojos.tick(delta)
	_radio_tick(delta)
	_pilas_tick(delta)
	var pl: AetherPlayerFP = juego.player
	var p := pl.global_position
	var sala: String = juego.lbl_sala.text.get_slice(" · ", 0)
	match fase:
		F.ARMARIO:
			_escena_tick(delta)
		F.MESA:
			if not hechos.has("titulo1") and juego.historia.escondido.is_empty():
				hechos["titulo1"] = true
				partida.titulo(PARTES[F.ARMARIO][0], PARTES[F.ARMARIO][1])
			if sala == "Comedor" and not hechos.has("mesa"):
				hechos["mesa"] = true
				juego.aviso("Cinco platos. Aquí cenamos. No hay nadie.")
				_a(F.RADIO)
		F.TALLER:
			_tomas_tick(delta, p)
	_tomas_vive(delta, p)
	_madre_arriba(delta, p)

## La radio de Inés: tres toques, silencio, tres toques. Suena de verdad en la que lleva Evan, bajito.
func _radio_tick(delta: float) -> void:
	if not tiene_radio or partida.preso or ocupado():
		return
	_t_radio -= delta
	if _t_radio > 0.0:
		return
	_t_radio = _rng.randf_range(95.0, 150.0)
	tocar_radio()

## La linterna gasta: unos catorce minutos encendida. Con poca, amarillea y falla; del todo no se apaga nunca.
var _t_falla := 20.0
func _pilas_tick(delta: float) -> void:
	if partida.sin_linterna:
		return
	if juego.flash.visible:
		bateria = maxf(0.0, bateria - delta * 100.0 / 840.0)
	if bateria > 25.0:
		return
	_t_falla -= delta
	if _t_falla <= 0.0 and juego.flash.visible:
		_t_falla = lerpf(6.0, 26.0, bateria / 25.0) * _rng.randf_range(0.7, 1.3)
		juego.falla_linterna = maxf(juego.falla_linterna, 0.9)
		partida.consejo("pilas", "A la linterna le quedan pocas pilas. Apágala donde no haga falta.")

func luz_pilas() -> float:
	return 1.0 if not activa else lerpf(0.4, 1.0, clampf(bateria / 25.0, 0.0, 1.0))

func tocar_radio() -> void:
	var c: Vector3 = juego.player.camera.global_position + juego.player.global_basis * Vector3(0.25, -0.6, -0.1)
	for i in 3:
		get_tree().create_timer(i * 0.42, false).timeout.connect(func():
			ZarekSonido.en(juego, "gw_clic", c, -4.0, 6.0, 1.5)
			ZarekSonido.en(juego, "estatica", c, -20.0, 5.0, 1.3)
			partida.vibrar(22, 0.35))
	juego.damian.oir(juego.player.global_position, 3.5)

## Al principio solo se la oye: pasos arriba cuando Evan está debajo de su cuarto.
var _t_arriba := 60.0
func _madre_arriba(delta: float, p: Vector3) -> void:
	if fase < F.MESA:
		return
	_t_arriba -= delta
	if _t_arriba <= 0.0 and p.y < 3.0 and p.y > 0.0:
		_t_arriba = _rng.randf_range(70.0, 130.0)
		var m: Vector3 = juego.madre.global_position
		for i in 5:
			get_tree().create_timer(i * 0.62, false).timeout.connect(func(): ZarekSonido.en(juego, "gw_crujido_casa" if i % 2 == 0 else "paso_madera", m + Vector3(i * 0.3, 0, 0), 2.0, 30.0, 0.7))

## Un eslabón menos. Con el ruido, él sube a ver qué ha sido.
func eslabon_cortado(n: int) -> void:
	juego.aviso(["", "Uno. Quedan dos.", "Dos. Queda uno. ¡Uno solo!"][mini(n, 2)])
	var dm: GwDamian = juego.damian
	if dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE]:
		get_tree().create_timer(2.5, false).timeout.connect(func():
			if n == 2:
				ZarekSonido.en(juego, "gw_campanilla_sola", juego.madre.global_position + Vector3(0, 1, 0), 6.0, 60.0, 0.9)
				juego.aviso("La campanilla, arriba. Lo está llamando. Viene. ¡Escóndete!")
			else:
				juego.aviso("Ha oído saltar el hierro. Viene a mirar. Escóndete.")
			dm.llamar(GwRelato.CADENA + Vector3(0, -1.1, -1.4)))
	partida.guardar()

func hoja_rota() -> void:
	hechos["rota"] = true
	juego.aviso("¡No! La hoja se ha partido.")
	get_tree().create_timer(5.0, false).timeout.connect(func(): juego.aviso("Un eslabón. Y entra aire frío de algún sitio. Alguien se ha dejado una ventana abierta."))
	juego.damian.llamar(GwRelato.CADENA + Vector3(0, -1.1, -1.4))
	_a(F.ROTA)

# ================================================================================================== lo que se toca
## Dentro de un escondite: lo que ofrece USAR ({} = nada; null = lo normal, SALIR).
func en_escondite() -> Variant:
	if fase == F.ARMARIO:
		return {}
	if fase == F.SALIR:
		return {"k": "relato", "id": "papel", "s": 0.0, "txt": "LEER EL PAPEL"}
	return null

func _pt(id: String, p: Vector3, txt: String, r := 2.0, peso := 0.5) -> Dictionary:
	return {"k": "relato", "id": id, "p": p, "txt": txt, "r": r, "peso": peso}

func puntos() -> Array:
	if not activa or ocupado():
		return []
	var r := []
	if fase in [F.MESA, F.RADIO]:
		r.append(_pt("mochila", MOCHILA + Vector3(0, 0.3, 0), "ABRIR MI MOCHILA", 2.4, 0.3))
	if not hechos.has("telefono"):
		r.append(_pt("telefono", TELEFONO + Vector3(0, 0.95, 0), "PROBAR EL TELÉFONO", 1.9))
	if partida.salud < 96.0 or not hechos.has("olla"):
		r.append(_pt("olla", OLLA + Vector3(0, 0.15, 0), "COMER DE LA OLLA" if hechos.has("olla") else "MIRAR LA OLLA", 2.0, 0.45))
	if fase == F.PUERTA:
		r.append(_pt("cadena", CADENA, "MIRAR LA CADENA", 2.5, 0.3))
	elif fase in [F.CORTAR] and aceite == 0 and int(partida.inventos.llevo["aceite"]) > 0:
		r.append(_pt("aceitar", CADENA, "ACEITAR LA HOJA", 2.3, 0.2))
	elif fase == F.CORTAR:
		r.append(_pt("cortar", CADENA, "CORTAR LA CADENA", 2.3, 0.25))
	if fase == F.TALLER and _segueta and _segueta.visible:
		r.append(_pt("segueta", MESA_SEG, "COGER LA SEGUETA", 2.1, 0.3))
	if not hechos.has("gas_tomas") and _gasolina and _gasolina.visible and fase >= F.PUERTA:
		r.append(_pt("gasolina", GASOLINA + Vector3(0, 0.2, 0), "COGER LA GASOLINA", 2.0, 0.6))
	r += ojos.puntos()
	return r

func usar(o: Dictionary) -> void:
	match String(o["id"]):
		"papel":
			juego.historia.nota_extra("papel de Inés", "La letra de Inés", PAPEL)
			_a(F.MESA)
		"mochila":
			if juego.evan:
				juego.evan.mano.toca(o["p"], 1.4)
			ZarekSonido.en(juego, "cortina", o["p"], -8.0, 6.0, 1.4)
			partida.sin_linterna = false
			juego.flash.visible = true
			tiene_radio = true
			hechos["mesa"] = true
			juego.aviso("La linterna. Y mi radio: cada uno llevaba la suya.")
			get_tree().create_timer(4.5, false).timeout.connect(func():
				tocar_radio()
				get_tree().create_timer(2.4, false).timeout.connect(func():
					tocar_radio()
					juego.aviso("Tres toques. Tres toques. Es como llamaba Inés a mi puerta. ¡Es su radio!")
					_t_radio = 60.0))
			_a(F.PUERTA)
		"telefono":
			hechos["telefono"] = true
			if juego.evan:
				juego.evan.mano.toca(o["p"], 1.3)
			ZarekSonido.en(juego, "telefono", o["p"], -14.0, 6.0, 0.6)
			juego.aviso("Nada. El cable está cortado a ras de pared.")
		"olla":
			if not hechos.has("olla"):
				hechos["olla"] = true
				juego.aviso("La olla que trajimos. La calentamos aquí. Sigue tibia.")
				return
			comido += 1
			partida.salud = minf(100.0, partida.salud + 45.0)
			partida.sangrando = false
			ZarekSonido.en(juego, "gw_loza", o["p"], -6.0, 8.0)
			if juego.evan:
				juego.evan.mano.toca(o["p"], 1.2)
			juego.aviso(["Sabe mejor que anoche. No me había dado cuenta del hambre que tenía.", "Todavía queda. Menos mal que trajimos tanta.", "Me siento mejor. Qué raro: juraría que había menos."][mini(comido - 1, 2)])
			partida.guardar()
		"cadena":
			juego.aviso("Una cadena nueva, por dentro. Alguien la estaba cortando: van tres eslabones marcados. Tomás. Sus herramientas siguen aquí.")
			get_tree().create_timer(5.5, false).timeout.connect(func(): juego.aviso("Falta la segueta. Y hay sangre. Se han llevado algo a rastras hacia el sótano."))
			_a(F.LLAVE)
		"cortar":
			corte.abrir()
		"aceitar":
			partida.inventos.llevo["aceite"] -= 1
			aceite = 1
			ZarekSonido.en(juego, "goteo", CADENA, -8.0, 6.0)
			juego.aviso("Aceite en la hoja. Ahora casi no se oye.")
		"segueta":
			if juego.evan:
				juego.evan.mano.coger(_segueta)
			_segueta.visible = false
			ZarekSonido.en(juego, "impacto_metal", o["p"], -10.0, 8.0, 1.3)
			juego.aviso("La tengo. Ahora, arriba, sin que me oiga.")
			_a(F.CORTAR)
			_vuelve_damian()
		"gasolina":
			if not partida.inventos.cabe("gasolina"):
				juego.aviso("Pesa. No me cabe: tendría que dejar algo.")
				return
			partida.inventos.llevo["gasolina"] += 1
			hechos["gas_tomas"] = true
			_gasolina.visible = false
			if juego.evan:
				juego.evan.mano.coger(_gasolina)
			ZarekSonido.en(juego, "chapoteo", o["p"], -10.0, 8.0, 1.2)
			juego.aviso("Gasolina, detrás de los abrigos. La escondió Tomás: es su manera de tapar las cosas. La guardo.")
			partida.guardar()
		_:
			ojos.usar(o)

## El cinto de Damian (acecho.gd): la primera vez, la llave del taller.
func roba() -> bool:
	if fase != F.LLAVE:
		return false
	juego.puertas.por_id(P_TALLER)["libre"] = true
	juego.aviso("La llave, todavía tibia de su cuerpo. Es la del taller.")
	_a(F.TALLER)
	return true

## Con la segueta en la mano, él baja a su taller: se le oye en la escalera.
func _vuelve_damian() -> void:
	var dm: GwDamian = juego.damian
	if dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] and dm.planta != "-1":
		dm.manda(0, 40.0)
		get_tree().create_timer(1.5, false).timeout.connect(func():
			ZarekSonido.en(juego, "puerta_crujido", Vector3(4.5, 1.8, -1.0), 4.0, 40.0, 0.8)
			juego.aviso("Arriba se ha abierto una puerta. Baja."))

# ================================================================================================== Tomás
## Colgado del gancho por la espalda de la camisa, con los pies a un palmo del suelo. Gira muy despacio, gotea y la
## cadena cruje: se le oye antes de verlo.
var _t_giro := 0.0
var _t_gotea := 1.0
func _poner_tomas() -> void:
	_tomas = Node3D.new()
	_tomas.name = "Tomas"
	add_child(_tomas)
	_tomas.global_position = GANCHO + Vector3(0, 1.82, 0)
	var techo := -2.6 + 3.05
	var hi := juego.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(GANCHO + Vector3(0, 1.8, 0), GANCHO + Vector3(0, 4.0, 0), 1))
	if not hi.is_empty():
		techo = float(hi["position"].y)
	var c := _pon("greywood/amigos/tomas", _tomas.global_position, 0.0, Vector3.ZERO, _tomas)
	_enfria(c)
	_pon("zarek/kit/gancho_s", _tomas.global_position + Vector3(0, 0.05, -0.02), PI / 2, Vector3.ZERO, _tomas)
	# la cadena, eslabón a eslabón, hasta la viga
	var y: float = _tomas.global_position.y + 0.17
	var k := 0
	while y < techo:
		var e := _pon("greywood/hogar/eslabon", Vector3(GANCHO.x, y, GANCHO.z - 0.02), PI / 2 * (k % 2), Vector3.ZERO, _tomas)
		if e:
			e.scale = Vector3.ONE * 0.9
		y += 0.058
		k += 1
	var ra: GwRastros = juego.rastros
	if ra:
		ra._suelo("-1", "sangre_charco_3", GANCHO.x, GANCHO.z, 1.5, 1.5, 0.4, GwRastros.FRESCA)
		ra._suelo("-1", "sangre_salpicadura_1", GANCHO.x + 0.3, GANCHO.z + 0.2, 1.7, 1.7, 1.4, GwRastros.FRESCA)
		ra._rastro("-1", [Vector2(6.6, -7.3), Vector2(7.6, -5.6), Vector2(GANCHO.x, GANCHO.z)], GwRastros.FRESCA)
		ra._cerrar_grupos()

## Los cuerpos: sin brillo de más, con sombra y sin desaparecer a lo lejos.
func _enfria(n: Node3D) -> void:
	if n == null:
		return
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		g.ignore_occlusion_culling = true
		g.lod_bias = 2.0
		for i in g.mesh.get_surface_count():
			var m := g.mesh.surface_get_material(i) as BaseMaterial3D
			if m:
				m.metallic_specular = 0.35
				m.albedo_color = Color(0.4, 0.385, 0.375) if "body" in m.resource_name or "piel" in m.resource_name else Color(0.52, 0.5, 0.48)
				m.cull_mode = BaseMaterial3D.CULL_DISABLED if "hair" in m.resource_name or "long" in m.resource_name or "short" in m.resource_name or "pony" in m.resource_name else m.cull_mode

func _tomas_vive(delta: float, p: Vector3) -> void:
	if _tomas == null or p.y > -0.6 or p.distance_to(GANCHO) > 14.0:
		return
	_t_giro += delta
	_tomas.rotation = Vector3(sin(_t_giro * 0.83) * 0.012, 0.5 + sin(_t_giro * 0.21) * 0.75, sin(_t_giro * 0.71 + 1.0) * 0.014)
	_t_gotea -= delta
	if _t_gotea <= 0.0:
		_t_gotea = _rng.randf_range(0.9, 3.4)
		ZarekSonido.en(juego, "goteo", GANCHO, -4.0, 9.0, _rng.randf_range(0.8, 1.0))
		if _rng.randf() < 0.22:
			ZarekSonido.en(juego, "gw_cuerda", GANCHO + Vector3(0, 2.6, 0), -2.0, 11.0, 0.7)

var _t_tomas := -1.0
func _tomas_tick(delta: float, p: Vector3) -> void:
	if hechos.has("tomas"):
		return
	var c := GANCHO + Vector3(0, 1.5, 0)
	var cam: Camera3D = juego.player.camera
	if _t_tomas < 0.0:
		if p.distance_to(GANCHO) < 7.0 and juego.flash.visible and cam.is_position_in_frustum(c) and (-cam.global_basis.z).dot((c - cam.global_position).normalized()) > 0.9 and partida.foto._visible_en_camara(c, 7.0):
			_t_tomas = 0.0
			if juego.evan:
				juego.evan.asustar(1.6)
			ZarekSonido.en(juego, "susto", c, 0.0, 16.0)
			partida.vibrar(260, 0.9)
			if juego.ambiente:
				juego.ambiente.callar(5.0)
		return
	_t_tomas += delta
	if _t_tomas > 2.2:
		hechos["tomas"] = true
		juego.aviso("Tomás. No. No, no, no…")
		get_tree().create_timer(5.0, false).timeout.connect(func(): juego.aviso("La segueta está ahí, en la mesa, detrás de él."))
