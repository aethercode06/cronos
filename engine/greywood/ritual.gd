extends Node3D
class_name GwRitual
## El sello (capítulo 8), con los tres mecanismos del plano (pedestales con su tambor de hierro). Al cruzar la puerta se cierra detrás y la madre se manifiesta entera. Alrededor del sello hay
## tres piedras: OFRENDA, NOMBRE y LUZ. Hay que tocarlas en el orden que enseñan los símbolos ocultos de la antecámara
## (el flash los revela); si no, el sello se apaga y ella ataca. Con las tres, el sello se abre: hay que atraerla
## encima, clavarla con el flash y, antes de que se suelte, prenderle fuego con el cirio («con la luz, el fuego»).
##   estado: 0 sin empezar · 1-3 piedras tocadas (0, 1, 2) · 4 abierto, falta la luz · 5 clavada, falta el fuego ·
##   10 arde (climax.gd)

const CENTRO := Vector3(-0.5, -8.0, -36.6)
const PUERTA := "-2:-0.5:-30"
const ORDEN := ["ofrenda", "nombre", "luz"]
const PIEDRAS := {
	"nombre": [Vector3(2.79, -8.0, -38.5), "TOCAR LA PIEDRA DE LOS NOMBRES", "res://greywood/texturas/nombres_grabados.png"],
	"luz": [Vector3(-0.5, -8.0, -32.8), "TOCAR LA PIEDRA DE LA LLAMA", ""],
	"ofrenda": [Vector3(-3.79, -8.0, -38.5), "TOCAR LA PIEDRA DEL CUENCO", ""],
}
var juego: Node3D
var partida: GwPartida
var estado := 0
var _luces := {}
var _nodos := {}
var _pilar: OmniLight3D
var _humo: CPUParticles3D
var _t := 0.0
var _tocando := false

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	if not GwPartida.VIEJA:
		return
	for id in PIEDRAS:
		var pos: Vector3 = PIEDRAS[id][0]
		# los pedestales ya están en las cámaras (obra.js: 1,1 m y un tambor de 25 cm encima); aquí, su choque
		var n := Node3D.new()
		add_child(n)
		n.position = pos
		var cu := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new()
		bx.size = Vector3(0.62, 1.3, 0.62)
		cs.shape = bx
		cs.position.y = 0.65
		cu.add_child(cs)
		add_child(cu)
		cu.position = pos
		var alto := 1.35
		# encima, lo que la nombra: un cuenco, un trozo de piedra con nombres, un cirio
		var cosa: Node3D = null
		match id:
			"ofrenda":
				cosa = (load("res://zarek/kit/plato_hondo.glb") as PackedScene).instantiate()
			"nombre":
				var q := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.34, 0.05, 0.26)
				q.mesh = bm
				q.material_override = juego.material("piedra")
				var lam := MeshInstance3D.new()
				var qm := QuadMesh.new()
				qm.size = Vector2(0.32, 0.24)
				lam.mesh = qm
				lam.rotation.x = -PI / 2
				lam.position.y = 0.027
				var mt := StandardMaterial3D.new()
				mt.albedo_texture = load(String(PIEDRAS[id][2]))
				mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				lam.material_override = mt
				q.add_child(lam)
				cosa = q
			"luz":
				cosa = (load("res://zarek/kit/cirio.glb") as PackedScene).instantiate()
		if cosa:
			n.add_child(cosa)
			cosa.position = Vector3(0, alto + (0.025 if id == "nombre" else 0.0), 0)
			if id != "nombre":
				for mi in cosa.find_children("*", "MeshInstance3D", true, false):
					var m := StandardMaterial3D.new()
					m.albedo_color = Color(0.72, 0.68, 0.58) if id == "luz" else Color(0.45, 0.42, 0.38)
					m.roughness = 0.6
					(mi as MeshInstance3D).material_override = m
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.55, 0.22)
		l.light_energy = 0.0
		l.omni_range = 5.0
		l.shadow_enabled = false
		l.position = pos + Vector3(0, alto + 0.45, 0)
		l.visible = false
		add_child(l)
		_luces[id] = l
		_nodos[id] = n
	_pilar = OmniLight3D.new()
	_pilar.light_color = Color(0.75, 0.85, 1.0)
	_pilar.omni_range = 11.0
	_pilar.light_energy = 0.0
	_pilar.shadow_enabled = false
	_pilar.position = CENTRO + Vector3(0, 0.7, 0)
	_pilar.visible = false
	add_child(_pilar)
	# ceniza que sube del sello cuando se abre
	_humo = CPUParticles3D.new()
	_humo.amount = 70
	_humo.lifetime = 3.2
	_humo.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_humo.emission_ring_axis = Vector3.UP
	_humo.emission_ring_radius = 1.7
	_humo.emission_ring_inner_radius = 0.2
	_humo.emission_ring_height = 0.05
	_humo.direction = Vector3.UP
	_humo.spread = 12.0
	_humo.gravity = Vector3(0, 0.25, 0)
	_humo.initial_velocity_min = 0.3
	_humo.initial_velocity_max = 0.9
	_humo.scale_amount_min = 0.5
	_humo.scale_amount_max = 1.3
	var pm := QuadMesh.new()
	pm.size = Vector2(0.03, 0.03)
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(0.9, 0.72, 0.5)
	mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mm.disable_fog = true
	pm.material = mm
	_humo.mesh = pm
	_humo.position = CENTRO + Vector3(0, 0.1, 0)
	_humo.emitting = false
	_humo.visible = false
	add_child(_humo)

func dentro() -> bool:
	var p: Vector3 = juego.player.global_position
	return p.y < -6.0 and p.z < -31.2

func objetivo() -> String:
	match estado:
		1, 2, 3:
			if juego.historia.marcas.get("simbolos", false):
				return "OFRENDA · NOMBRE · LUZ. Toca las tres piedras en ese orden (%d de 3)" % (estado - 1)
			return "Tres piedras alrededor del sello. El orden estaba escrito en la antecámara… (%d de 3)" % (estado - 1)
		4:
			return "El sello está abierto: atráela encima y dispara el flash"
		5:
			return partida.diario.frase("fuego")
	return ""

func puntos() -> Array:
	if estado == 5 and juego.madre:
		return [{"k": "prender", "p": juego.madre.global_position + Vector3(0, 1.2, 0), "txt": "LANZAR EL CIRIO", "r": 9.0, "peso": 0.05}]
	if estado < 1 or estado > 3 or _tocando:
		return []
	var r := []
	for id in PIEDRAS:
		if ORDEN.find(id) >= estado - 1:
			r.append({"k": "ritual", "id": id, "p": (PIEDRAS[id][0] as Vector3) + Vector3(0, 1.3, 0), "txt": PIEDRAS[id][1], "r": 2.2, "peso": 0.4})
	return r

func usar(o: Dictionary) -> void:
	if _tocando or estado < 1 or estado > 3:
		return
	_tocando = true
	var id := String(o["id"])
	var p: Vector3 = o["p"]
	ZarekSonido.en(self, "tablon", p, -4.0, 20.0, 0.6)
	partida.vibrar(120, 0.6)
	await get_tree().create_timer(1.0, false).timeout
	_tocando = false
	if estado < 1 or estado > 3 or partida.fin != "":
		return
	if id == ORDEN[estado - 1]:
		_encender(id)
		estado += 1
		ZarekSonido.en(self, "campana", p, 0.0, 40.0, 0.5 + estado * 0.08)
		juego.player.shake(1.2)
		if juego.madre:
			juego.madre.fogonazo()
			juego.madre.rabia = estado - 1
		if estado == 4:
			_abrir()
		else:
			juego.aviso("La piedra se hunde. Algo muy grande se mueve debajo del suelo.")
	else:
		# el orden no era ese: todo se apaga y ella viene
		for k in _luces:
			_apagar(k)
		estado = 1
		ZarekSonido.en(self, "grito", CENTRO + Vector3(0, 1, 0), 2.0, 40.0, 0.8)
		juego.player.shake(3.0)
		juego.aviso("No era esa. Las piedras vuelven a subir. Hay que empezar otra vez.")
		if juego.madre:
			juego.madre.atacar_ya()

## El cirio encendido, a los pies de ella.
func prender() -> void:
	if estado != 5:
		return
	var o: Vector3 = juego.player.camera.global_position
	ZarekSonido.en(juego, "cerilla", o, -2.0, 8.0)
	if _pilar:
		create_tween().tween_property(_pilar, "light_energy", 0.0, 1.2)
	_humo.emitting = false
	partida.climax.empezar_final()

## Se ha soltado: el flash no la sujeta para siempre.
func se_suelta() -> void:
	if estado != 5:
		return
	estado = 4
	juego.madre.soltarse()
	juego.aviso("Se arranca de la luz. Otra vez. Flash, y enseguida el fuego.")

func _encender(id: String) -> void:
	var l: OmniLight3D = _luces[id]
	l.visible = true
	create_tween().tween_property(l, "light_energy", 2.2, 0.8)
	create_tween().tween_property(_nodos[id], "position:y", CENTRO.y - 0.07, 1.2)

func _apagar(id: String) -> void:
	var l: OmniLight3D = _luces[id]
	l.light_energy = 0.0
	l.visible = false
	create_tween().tween_property(_nodos[id], "position:y", CENTRO.y, 0.6)

func _abrir() -> void:
	_pilar.visible = true
	_humo.visible = true
	_humo.emitting = true
	create_tween().tween_property(_pilar, "light_energy", 1.6, 1.4)
	ZarekSonido.en(self, "gw_tension", CENTRO, 4.0, 40.0, 0.7)
	juego.aviso("El sello se abre. «La luz, solo al final». Que pase por encima, y entonces el flash.")

## Cierra la puerta detrás y empieza.
func empezar() -> void:
	estado = 1
	partida.poseido.acabar()
	partida.capitulo(8)
	var pu: Dictionary = juego.puertas.por_id(PUERTA)
	if not pu.is_empty():
		juego.puertas.abrir(pu, false)
		pu["sellada"] = true
		ZarekSonido.en(self, "portazo", juego.puertas.centro(pu), 4.0, 40.0, 0.6)
	juego.player.shake(2.0)
	if juego.madre:
		juego.madre.final_empieza()

func reiniciar() -> void:
	if estado == 0:
		return
	estado = 0
	for k in _luces:
		_apagar(k)
	_pilar.visible = false
	_pilar.light_energy = 0.0
	_humo.emitting = false
	_humo.visible = false
	var pu: Dictionary = juego.puertas.por_id(PUERTA)
	if not pu.is_empty():
		pu.erase("sellada")
		juego.puertas.abrir(pu, true)
	if juego.madre:
		juego.madre.final_acaba()

## El flash: si ella está sobre el sello abierto, se queda clavada unos segundos.
func fogonazo() -> void:
	if estado != 4 or juego.madre == null:
		return
	var v: Vector3 = juego.madre.global_position - CENTRO
	if juego.madre.visible and Vector2(v.x, v.z).length() < 2.6:
		estado = 5
		juego.madre.clavar([11.0, 8.5, 7.0, 5.5][partida.dif])
		juego.player.shake(4.0)
		partida.vibrar(500, 1.0)
		ZarekSonido.en(self, "grito", CENTRO + Vector3(0, 1.4, 0), 4.0, 60.0, 0.75)
		create_tween().tween_property(_pilar, "light_energy", 5.0, 0.4)
		juego.aviso("La luz la clava al suelo. ¡El fuego, ahora!")
	else:
		juego.aviso("No estaba encima del sello. Aún no.")

func _process(delta: float) -> void:
	if partida == null or not partida.jugando or partida.explorar or partida.aparte():
		return
	_t += delta
	if estado == 0:
		if dentro() and juego.historia.marcado("elementos"):
			empezar()
		return
	for k in _luces:
		if _luces[k].visible and _luces[k].light_energy > 1.0:
			_luces[k].light_energy = 2.2 + sin(_t * 8.0 + _luces[k].position.x) * 0.25
