extends Node3D
class_name GwPoseido
## La atadura del cuerpo. En la antecámara, al pie de la escalera antigua, está la piedra de lo que Adela entregó al
## final: el cuerpo. Si Evan pone la mano, deja entrar a Azmoreth, y hasta llegar al sello juega con él dentro: las manos
## no siempre obedecen, se pierden minutos y se despierta en otro cuarto, y Damian deja de cazarlo: se arrodilla, porque
## quien viene andando es su madre. Lo que entregaron los otros también se le va (el oído, la vista, la memoria), y cada
## amigo al que se liberó le presta lo suyo. Encima del sello Azmoreth no puede estar en dos sitios: vuelve a ella.

const PIEDRA := Vector3(-2.7, -8.0, -20.4)
const SALIDAS := [[Vector3(-9.2, -7.95, -24.2), 2.2], [Vector3(8.4, -7.95, -27.6), -1.0], [Vector3(-0.5, -7.95, -23.2), 3.1]]

var juego: Node3D
var partida: GwPartida
var rito: GwRito
var activo := false
var t := 0.0
var perdidas := 0
var _t_mano := 9.0
var _mano := 0.0
var _giro := 0.0
var _t_pierde := 34.0
var _pierde := -1.0
var _falta := ""             # oido | vista | memoria mientras dura
var _t_falta := 14.0
var _faltas: Array = ["oido", "vista", "memoria"]
var _arrodillado := false
var _papeles: Array = []
var _vista: ColorRect
var _rng := RandomNumberGenerator.new()

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	_rng.randomize()
	rito = GwRito.new()
	add_child(rito)
	rito.construir(j, p, "cuerpo", PIEDRA, 0.7)
	rito.acabado.connect(_rito_acaba)
	var capa := CanvasLayer.new()
	capa.layer = 49
	add_child(capa)
	_vista = ColorRect.new()
	_vista.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vista.visible = false
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform float k = 0.0;
void fragment() {
	float b = 0.5 + 0.04 * sin(UV.y * 9.0 + TIME * 0.7) + 0.02 * sin(UV.y * 31.0 - TIME);
	COLOR = vec4(0.0, 0.0, 0.0, smoothstep(b + 0.12, b - 0.02, UV.x) * k);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	_vista.material = m
	capa.add_child(_vista)

func puntos() -> Array:
	if partida.explorar or partida.noche.activa or not partida.recuerda or not juego.historia.marcado("registros"):
		return []
	return rito.puntos()

func _rito_acaba(bien: bool) -> void:
	if not bien:
		juego.aviso("Quitas la mano. Sigue siendo tuya. La piedra también sigue entera.")
		return
	juego.historia.marcas["cuerpo"] = true
	partida.guardar()
	empezar()

func empezar() -> void:
	activo = true
	t = 0.0
	juego.aviso("Abres los ojos. Los has abierto tú, crees. Alguien, dentro, mira el pasillo y lo reconoce.")
	partida.vibrar(500, 1.0)
	if juego.madre:
		juego.madre.calmar(9999.0)
	if juego.damian:
		juego.damian.descansar(9999.0)
	juego.player.base_fov += 7.0

func acabar() -> void:
	if not activo:
		return
	activo = false
	_pierde = -1.0
	_quitar_falta(false)
	juego.player.input_giro = 0.0
	juego.player.base_fov -= 7.0
	partida._negro.color.a = 0.0
	if juego.damian and _arrodillado:
		_levantar()
	juego.aviso("Se va de golpe, hacia el sello. Te fallan las rodillas. Las rodillas vuelven a ser tuyas.")

func tick(delta: float) -> void:
	if not activo:
		return
	var pl: AetherPlayerFP = juego.player
	t += delta
	if juego.foto_o_nota():
		return
	# las manos no obedecen: el paso se tuerce y la vista se va hacia donde quiere él
	if _mano > 0.0:
		_mano -= delta
		pl.input_giro = _giro
		var c := GwRitual.CENTRO - pl.global_position
		var y := atan2(-c.x, -c.z)
		pl.set_look(lerp_angle(pl.rotation.y, y, delta * 1.6), lerpf(pl.head.rotation.x, 0.0, delta))
		if _mano <= 0.0:
			pl.input_giro = 0.0
	else:
		_t_mano -= delta
		if _t_mano <= 0.0:
			_t_mano = _rng.randf_range(9.0, 17.0)
			_mano = _rng.randf_range(1.4, 2.6)
			_giro = [PI, PI * 0.5, -PI * 0.5][_rng.randi() % 3]
			partida.vibrar(140, 0.6)
			ZarekSonido.en(juego, "aliento", pl.camera.global_position, -6.0, 4.0, 0.45)
	# minutos que faltan
	if _pierde >= 0.0:
		_pierde += delta
		partida._negro.color.a = clampf(_pierde / 0.35, 0.0, 1.0) if _pierde < 1.4 else clampf(1.0 - (_pierde - 1.4) / 0.9, 0.0, 1.0)
		if _pierde > 0.5 and not has_meta("movido"):
			set_meta("movido", true)
			var s: Array = SALIDAS[perdidas % SALIDAS.size()]
			perdidas += 1
			pl.global_position = s[0]
			pl.velocity = Vector3.ZERO
			pl.set_look(s[1], -0.25)
			juego.aviso(["¿Cuánto llevo aquí? Tengo tierra en las uñas.", "Otra vez. El reloj ha avanzado once minutos.", "Estaba cantando. Me duele la garganta de cantar."][mini(perdidas - 1, 2)])
		if _pierde > 2.3:
			_pierde = -1.0
			remove_meta("movido")
	elif perdidas < 2:
		_t_pierde -= delta
		if _t_pierde <= 0.0 and _falta == "":
			_t_pierde = _rng.randf_range(45.0, 65.0)
			_pierde = 0.0
	_falta_tick(delta)
	_damian_tick()

## Lo que se le va, y quien se lo presta.
func _falta_tick(delta: float) -> void:
	_t_falta -= delta
	if _t_falta > 0.0 or _pierde >= 0.0:
		if _falta == "vista":
			(_vista.material as ShaderMaterial).set_shader_parameter("k", 1.0)
		return
	if _falta != "":
		_quitar_falta(true)
		_t_falta = _rng.randf_range(10.0, 16.0)
		return
	if _faltas.is_empty():
		_t_falta = 999.0
		return
	_falta = _faltas.pop_front()
	var amigo: String = {"oido": "tomas", "vista": "nora", "memoria": "abel"}[_falta]
	# sin su amigo, dura; con él, un momento
	_t_falta = 5.0 if partida.victimas.hecho(amigo) else 26.0
	match _falta:
		"oido":
			partida.sordo = true
			juego.aviso("Dejas de oír. De golpe, como si cerraran una puerta.")
		"vista":
			_vista.visible = true
			(_vista.material as ShaderMaterial).set_shader_parameter("k", 1.0)
			juego.aviso("Medio pasillo desaparece. En esa mitad alguien respira.")
		"memoria":
			partida.sin_nombres = true
			juego.aviso("No sé cómo se llama este sitio. No sé a qué he venido.")

func _quitar_falta(ayuda: bool) -> void:
	var f := _falta
	_falta = ""
	partida.sordo = false
	partida.sin_nombres = false
	_vista.visible = false
	if ayuda and f != "":
		var q: Array = {"oido": ["tomas", "Alguien te presta su oído. Tomás, que siempre llega."], "vista": ["nora", "Alguien te presta su ojo. Nora ve el camino por ti."], "memoria": ["abel", "Alguien te lo cuenta despacio: te llamas Evan. Tenías una hermana. Abel no lo olvidó."]}[f]
		juego.aviso(String(q[1]) if partida.victimas.hecho(q[0]) else "Vuelve, poco a poco. Nadie te ha ayudado.")

## Damian se arrodilla en la galería. Deja papeles que dicen «mamá».
func _damian_tick() -> void:
	var dm: GwDamian = juego.damian
	if dm == null or _arrodillado or t < 8.0:
		return
	var pj: Vector3 = juego.player.global_position
	var q := Vector3(0.9, -7.98, -27.6)
	if pj.distance_to(q) < 4.0 or partida.silla.se_ve(q):
		return
	_arrodillado = true
	dm.set_meta("foto", true)
	dm.visible = true
	dm.planta = "-2"
	dm.global_position = q
	dm.rotation.y = PI
	dm._cur = ""
	dm._animar("idle", 0.6)
	dm.model.position.y = -0.52          # de rodillas: las piernas, dobladas bajo el delantal
	dm.model.rotation.x = 0.2
	for i in 3:
		var l := Label3D.new()
		l.text = "mamá"
		l.font_size = 60
		l.pixel_size = 0.0022
		l.modulate = Color(0.16, 0.1, 0.08)
		l.outline_size = 0
		l.shaded = true
		var h := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.21, 0.29)
		h.mesh = qm
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.6, 0.56, 0.46)
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		h.material_override = mt
		h.rotation = Vector3(-PI / 2, _rng.randf_range(-0.6, 0.6), 0)
		add_child(h)
		h.global_position = q + Vector3(-0.5 + 0.45 * i, 0.012 + 0.002 * i, 1.0 + 0.3 * (i % 2))
		l.position.z = 0.002
		h.add_child(l)
		_papeles.append(h)
	ZarekSonido.en(dm, "damian_resp", q + Vector3(0, 1.0, 0), -2.0, 16.0, 0.8)

func _levantar() -> void:
	var dm: GwDamian = juego.damian
	_arrodillado = false
	dm.model.position.y = 0.0
	dm.model.rotation.x = 0.0
	dm.remove_meta("foto")
	dm.descansar(9999.0)

func reiniciar() -> void:
	if activo:
		acabar()
