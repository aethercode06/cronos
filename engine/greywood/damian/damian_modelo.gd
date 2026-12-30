class_name GwDamianModelo
extends Node3D
## El cuerpo de Damian: materiales, pelo con física y el arma que lleva en la mano, que es siempre un objeto aparte.
## Se hace con tools/damian_gw (hacer.sh). Mira a +Z.

const RUTA := "res://greywood/damian/"
const LAZO := ["quieto", "anda", "corre", "busca", "sierra_quieto", "sierra_anda", "sierra_corre", "sube", "sube_corre", "baja", "cepo", "chispa", "ciego", "cojo", "sentado", "dormido", "sirve", "afila", "abrazado", "pasea", "arrastra", "furia", "anda_lleva", "sube_lleva", "baja_lleva", "cena", "corta", "friega", "llena", "gira_izq", "gira_der", "anda_2", "anda_3"]
## Metros por segundo al natural de las que avanzan (los imprime animar.py)
const PASO := {"anda": 0.98, "anda_lleva": 0.98, "corre": 3.23, "cojo": 0.417, "pasea": 0.98, "arrastra": 0.98, "furia": 1.87, "sierra_anda": 0.98, "sierra_corre": 3.23, "anda_2": 0.73, "anda_3": 0.62}
## Escaleras: metros por segundo en horizontal y en vertical (peldaños de 28 × 18 cm) y, al empezar el ciclo, dónde está el canto del peldaño
## que pisa el pie izquierdo (hacia atrás de Damian) y su altura
const ESCALONES := {"sube": [0.3818, 0.2455, -0.222, 0.105], "sube_corre": [1.5273, 0.9818, -0.252, 0.150], "baja": [0.42, -0.27, -0.162, -0.075], "sube_lleva": [0.3818, 0.2455, -0.222, 0.105], "baja_lleva": [0.42, -0.27, -0.162, -0.075]}
const ARMAS := ["hacha", "machete", "motosierra"]
## Con la motosierra, cada movimiento tiene su versión a dos manos
const CON_SIERRA := {"quieto": "sierra_quieto", "anda": "sierra_anda", "corre": "sierra_corre", "pasea": "sierra_anda", "arrastra": "sierra_anda", "furia": "sierra_corre", "rasca": "sierra_quieto", "olfatea": "sierra_quieto", "rabia": "sierra_quieto", "golpe": "sierra_corta", "golpe_2": "sierra_corta"}

var esqueleto: Skeleton3D
var anim: AnimationPlayer
var muelles: SpringBoneSimulator3D
var arma := ""
var viento := Vector3.ZERO
var _mano: BoneAttachment3D
var _nodo_arma: Node3D
var _cr: Curve
var mezcla_: Mezcla
var choque: GwDamianChoque
var mira: GwMira
const LARGO := {"hacha": 0.55, "machete": 0.5, "motosierra": 0.5}
const NATURAL_MAX := 1.75          # más deprisa que esto, andar se ve a cámara rápida: pasa a trote

## Pasar de una animación a otra: cada hueso gira por el camino corto desde como estaba. (La mezcla de Godot suma los giros respecto a la postura
## de reposo y los faldones y los brazos daban la vuelta por fuera.)
class Mezcla extends SkeletonModifier3D:
	var _de: Array[Transform3D] = []
	var _ult: Array[Transform3D] = []
	var _t := 0.0
	var _dura := 0.0
	func empieza(dura: float) -> void:
		var sk := get_skeleton()
		if dura <= 0.0:
			_dura = 0.0
			return
		_de.clear()
		var a_medias := _t < _dura and _ult.size() == sk.get_bone_count()
		for i in sk.get_bone_count():
			_de.append(_ult[i] if a_medias else sk.get_bone_pose(i))
		_t = 0.0
		_dura = dura
	func pasa(delta: float) -> void:
		_t = minf(_t + delta, _dura)
	func _process_modification() -> void:
		if _dura <= 0.0 or _t >= _dura:
			return
		var sk := get_skeleton()
		var k := smoothstep(0.0, 1.0, _t / _dura)
		_ult.resize(_de.size())
		for i in _de.size():
			_ult[i] = _de[i].interpolate_with(sk.get_bone_pose(i), k)
			sk.set_bone_pose(i, _ult[i])

func _notification(q: int) -> void:
	if q == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree():
		process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED

func _ready() -> void:
	var g: Node3D = (load(RUTA + "damian.glb") as PackedScene).instantiate()
	add_child(g)
	esqueleto = g.find_children("*", "Skeleton3D", true, false)[0]
	anim = g.find_children("*", "AnimationPlayer", true, false)[0]
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		if m.name.begins_with("pelo") and GwPelo.pon(m, "damian"):
			m.extra_cull_margin = 1.0
			continue
		for i in m.mesh.get_surface_count():
			m.set_surface_override_material(i, _material(str(m.mesh.surface_get_material(i).resource_name)))
			if str(m.mesh.surface_get_material(i).resource_name) == "damian_ojos":
				_s_ojos = [m, i]
		m.extra_cull_margin = 1.0
	for n: String in LAZO:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	mezcla_ = Mezcla.new()
	esqueleto.add_child(mezcla_)
	vivo = GwVivo.new()
	vivo.name = "vivo"
	esqueleto.add_child(vivo)
	mira = GwMira.new()
	mira.name = "mira"
	esqueleto.add_child(mira)
	vivo.cuerpo = self
	vivo.mira = mira
	choque = GwDamianChoque.new()
	choque.name = "choque"
	esqueleto.add_child(choque)
	_mano = BoneAttachment3D.new()
	esqueleto.add_child(_mano)
	_mano.bone_name = "arma_Right"
	_izq = BoneAttachment3D.new()
	esqueleto.add_child(_izq)
	_izq.bone_name = "arma_Left"
	_fisica()

## Le pone en la mano «hacha», «machete» o «motosierra» ("" = las manos vacías).
func toma(n: String) -> void:
	if arma == n:
		return
	arma = n
	choque.largo = float(LARGO.get(n, 0.0))
	choque.dos_manos = n == "motosierra"
	posada = false
	_coge = []
	if _nodo_arma:
		_nodo_arma.queue_free()
		_nodo_arma = null
	if n == "":
		return
	_nodo_arma = (load(RUTA + "arma_%s.glb" % n) as PackedScene).instantiate()
	_mano.add_child(_nodo_arma)

## Algo en la mano izquierda (la radio, un plato, la piedra de afilar). llano = siempre derecho, como quien lleva un plato.
var _izq: BoneAttachment3D
var _cosa: Node3D
var _llano := false
func lleva(ruta: String, tam := 0.2, llano := false, desp := Vector3.ZERO) -> void:
	suelta_izq()
	if ruta == "":
		return
	_cosa = Node3D.new()
	var n: Node3D = (load("res://" + ruta + ".glb") as PackedScene).instantiate()
	_cosa.add_child(n)
	_izq.add_child(_cosa)
	var c := GwPuertas._caja(n)
	n.scale = Vector3.ONE * (tam / maxf(0.001, maxf(c.size.x, maxf(c.size.y, c.size.z))))
	n.position = -c.get_center() * n.scale.x + desp
	_llano = llano
	_cosa.top_level = llano

## Lo que coge no aparece en la mano: sale de donde estaba (p, en el mundo) y llega a ella en `dura` segundos.
var _vuelos := {}
func desde(n: Node3D, p: Vector3, dura := 0.35) -> void:
	if n:
		_vuelos[n] = [p, 0.0, dura]
func _vuela(delta: float) -> void:
	for n in _vuelos.keys():
		if not is_instance_valid(n) or not (n as Node3D).is_inside_tree():
			_vuelos.erase(n)
			continue
		var v: Array = _vuelos[n]
		v[1] = float(v[1]) + delta
		var k := smoothstep(0.0, 1.0, float(v[1]) / float(v[2]))
		var casa: Vector3 = (n as Node3D).global_position if (n as Node3D).top_level else ((n as Node3D).get_parent() as Node3D).global_position
		(n as Node3D).global_position = (v[0] as Vector3).lerp(casa, k)
		if k >= 1.0:
			_vuelos.erase(n)
			if not (n as Node3D).top_level:
				(n as Node3D).position = Vector3.ZERO

## Algo en la mano derecha en vez del arma (el cucharón). El largo del modelo va por donde iría el mango; la punta, donde la hoja.
var _der: Node3D
func lleva_der(ruta: String, tam := 0.32) -> void:
	suelta_der()
	_der = Node3D.new()
	var n: Node3D = (load("res://" + ruta + ".glb") as PackedScene).instantiate()
	_der.add_child(n)
	_mano.add_child(_der)
	var c := GwPuertas._caja(n)
	var s := tam / maxf(0.001, c.size.z)
	n.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5).scaled(Vector3.ONE * s), Vector3.ZERO)
	n.position = -(n.basis * c.get_center()) + Vector3(0, tam * 0.36, 0)
func suelta_der() -> void:
	if _der and is_instance_valid(_der):
		_der.queue_free()
	_der = null

## Deja el arma apoyada en el mueble que tiene delante (la cabeza en el suelo, el mango contra el canto) y la vuelve a coger.
var posada := false
var _coge := []
func posa_arma(suelo: float) -> void:
	if _nodo_arma == null or posada:
		return
	posada = true
	_coge = []
	var g := _nodo_arma.global_transform
	_nodo_arma.top_level = true
	_nodo_arma.global_transform = g
	var f := -global_basis.z if global_basis.z.dot(esqueleto.global_basis.z) < 0.0 else global_basis.z
	f = Vector3(f.x, 0, f.z).normalized()
	var punta := g.origin + g.basis.y.normalized() * (0.60 if arma == "hacha" else 0.555)
	var fin := g
	if arma == "hacha":
		fin.origin.y -= maxf(0.0, punta.y - suelo - 0.03)
	else:      # corto: más tumbado, para que el mango llegue al mueble
		var pie := Vector3(punta.x, suelo + 0.012, punta.z)
		var eje := (-(f * 0.42 + Vector3(0, 0.9, 0))).normalized()
		var x := eje.cross(g.basis.z).normalized()
		fin = Transform3D(Basis(x, eje, x.cross(eje)), pie - eje * 0.555)
	var tw := create_tween()
	tw.tween_method(func(k: float):
		if posada and is_instance_valid(_nodo_arma):
			_nodo_arma.global_transform = g.interpolate_with(fin, k), 0.0, 1.0, 0.16)
func recoge_arma(dura := 0.16) -> void:
	if not posada:
		return
	posada = false
	if _nodo_arma and is_instance_valid(_nodo_arma):
		_coge = [_nodo_arma.global_transform, 0.0, dura]
func _coge_tick(delta: float) -> void:
	if _coge.is_empty() or _nodo_arma == null or not is_instance_valid(_nodo_arma):
		return
	_coge[1] = float(_coge[1]) + delta
	var k := smoothstep(0.0, 1.0, float(_coge[1]) / float(_coge[2]))
	var m := _mano.global_transform.orthonormalized()
	_nodo_arma.global_transform = (_coge[0] as Transform3D).interpolate_with(m, k)
	if k >= 1.0:
		_coge = []
		_nodo_arma.top_level = false
		_nodo_arma.transform = Transform3D.IDENTITY

func suelta_izq() -> Node3D:
	var c := _cosa
	_cosa = null
	_llano = false
	if c and is_instance_valid(c):
		c.queue_free()
	return null

## La máscara suelta (también la pide calienta.gd, para que sus sombreados estén listos).
func hace_mascara() -> Node3D:
	var n: Node3D = (load(RUTA + "mascara.glb") as PackedScene).instantiate()
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var nm := str(m.mesh.surface_get_material(i).resource_name)
			if nm == "mascara_reves":
				var r := StandardMaterial3D.new()
				r.albedo_color = Color(0.13, 0.085, 0.06)
				r.roughness = 0.9
				r.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.set_surface_override_material(i, r)
			else:
				m.set_surface_override_material(i, _material(nm))
	return n

## La máscara fuera: lo que queda es su cara (forma «cara» y piel de debajo) y la máscara, aparte, en la mano izquierda.
var mascara: Node3D
func quitar_mascara() -> void:
	if mascara:
		return
	for m: MeshInstance3D in esqueleto.find_children("*", "MeshInstance3D", true, false):
		var b := m.find_blend_shape_by_name("cara")
		if b < 0:
			continue
		m.set_blend_shape_value(b, 1.0)
		for i in m.mesh.get_surface_count():
			if str(m.mesh.surface_get_material(i).resource_name) == "damian_piel":
				var mt: StandardMaterial3D = _material("damian_piel")
				mt.albedo_texture = load(RUTA + "cabeza_cara.webp")
				mt.normal_texture = load(RUTA + "cabeza_cara_n.webp")
				mt.albedo_color = Color(0.72, 0.72, 0.72)
				m.set_surface_override_material(i, mt)
	mascara = hace_mascara()
	# estaba en la cara (tools/damian_gw/cara_viva.py: centro en z 1,752 y 0,118 por delante): desde ahí se la lleva la mano
	_izq.add_child(mascara)
	var hb := _hueso("mixamorig:Head")
	var en_cabeza := esqueleto.get_bone_global_rest(hb).affine_inverse() * Transform3D(Basis(), Vector3(0, 1.752, 0.118))
	mascara.global_transform = esqueleto.global_transform * esqueleto.get_bone_global_pose(hb) * en_cabeza

## La deja caer donde esté.
func suelta_mascara(suelo: float) -> void:
	if mascara == null or mascara.get_parent() != _izq:
		return
	var g := mascara.global_transform
	_izq.remove_child(mascara)
	get_tree().current_scene.add_child(mascara)
	mascara.global_transform = g
	var fin := Transform3D(Basis(Vector3.UP, rotation.y + 0.7) * Basis(Vector3.RIGHT, -1.45), Vector3(g.origin.x, suelo + 0.045, g.origin.z))
	var tw := mascara.create_tween()
	tw.tween_property(mascara, "global_position:y", fin.origin.y, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(mascara, "global_basis", fin.basis.scaled_local(g.basis.get_scale()), 0.42)

## Pone una animación; con la motosierra cambia sola a la de dos manos. v = metros por segundo a los que se mueve.
func haz(n: String, mezcla := 0.25, v := 0.0) -> void:
	n = nombre(n)
	if not anim.has_animation(n) or _gir != "" and n == _gir:
		return
	_gir = ""
	anim.speed_scale = v / float(PASO[n]) if v > 0.0 and PASO.has(n) else 1.0
	var a := String(anim.current_animation)
	if a != n:
		mezcla_.empieza(mezcla)
		var t := GwFase.fase(FASE, anim, a, n)
		anim.play(n, 0.0)
		if t >= 0.0:
			anim.seek(t, true)

func nombre(n: String) -> String:
	return CON_SIERRA.get(n, n) if arma == "motosierra" else n

## La misma animación otra vez desde el principio (o desde el segundo t), a la velocidad que se pida.
func otra_vez(n: String, mezcla := 0.2, vel := 1.0, t := 0.0) -> void:
	n = nombre(n)
	if not anim.has_animation(n):
		return
	_gir = ""
	mezcla_.empieza(mezcla)
	anim.stop(true)
	anim.play(n, 0.0)
	anim.seek(t, true)
	anim.speed_scale = vel

## La misma, hacia atrás desde el final.
func al_reves(n: String, mezcla := 0.3) -> void:
	mezcla_.empieza(mezcla)
	anim.stop(true)
	anim.play(n, 0.0)
	anim.seek(anim.get_animation(n).length, true)
	anim.play(n, 0.0, -1.0)

func dura(n: String) -> float:
	n = nombre(n)
	return anim.get_animation(n).length if anim.has_animation(n) else 1.0

func _material(n: String) -> Material:
	if n == "damian_pelo":
		var s := ShaderMaterial.new()
		s.shader = load("res://greywood/damian/pelo.gdshader")
		s.set_shader_parameter("tex", load(RUTA + "pelo.webp"))
		s.set_shader_parameter("brillo", 0.04)
		s.set_shader_parameter("corte", 0.26)
		s.set_shader_parameter("tinte", Vector3(1.05, 1.0, 0.95))
		return s
	var m := StandardMaterial3D.new()
	m.metallic_specular = 0.4
	var q := {"damian_ropa_A": "ropa_A", "damian_ropa_B": "ropa_B", "damian_piel": "cabeza"}
	if q.has(n):
		var f: String = q[n]
		m.albedo_texture = load(RUTA + f + ".webp")
		if f == "cabeza":      # la foto traía la luz de la ventana en la frente
			m.albedo_color = Color(0.62, 0.58, 0.54)
		m.normal_enabled = true
		m.normal_texture = load(RUTA + f + "_n.webp")
		m.normal_scale = 0.8
		m.roughness = 1.0
		m.roughness_texture = load(RUTA + f + "_r.webp")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		if f.begins_with("ropa"):
			m.metallic_specular = 0.22 if f == "ropa_A" else 0.4
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
		return m
	match n:
		"damian_ojos":
			m.albedo_texture = load(RUTA + "ojos.webp")
			m.roughness = 0.08
			m.metallic_specular = 0.6
		"damian_hilo":
			m.albedo_color = Color(0.11, 0.1, 0.095)
			m.roughness = 0.8
		"damian_cordel":
			m.albedo_color = Color(0.5, 0.44, 0.35)
			m.roughness = 0.85
		_:
			m.albedo_color = Color(0.42, 0.38, 0.35)
			m.metallic = 0.8
			m.roughness = 0.45
	return m

func _hueso(n: String) -> int:
	var i := esqueleto.find_bone(n)
	return i if i >= 0 else esqueleto.find_bone(n.replace(":", "_"))

func _fisica() -> void:
	muelles = SpringBoneSimulator3D.new()
	esqueleto.add_child(muelles)
	var cad: Array[String] = []
	for i in esqueleto.get_bone_count():
		var n := esqueleto.get_bone_name(i)
		if n.begins_with("pelo_") and n.ends_with("_1"):
			cad.append(n.trim_suffix("_1"))
	muelles.set_setting_count(cad.size())
	for i in cad.size():
		muelles.set_root_bone_name(i, cad[i] + "_1")
		muelles.set_end_bone_name(i, cad[i] + "_3")
		muelles.set_extend_end_bone(i, true)
		muelles.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT)
		muelles.set_end_bone_length(i, 0.08)
		muelles.set_stiffness(i, 1.0)
		muelles.set_drag(i, 0.4)
		muelles.set_gravity(i, 0.8)
		muelles.set_gravity_direction(i, Vector3.DOWN)
		muelles.set_radius(i, 0.02)
		muelles.set_radius_damping_curve(i, _curva())
		muelles.set_enable_all_child_collisions(i, not cad[i].begins_with("pelo_c"))
	_esfera("mixamorig:Head", 0.098, Vector3(0, 1.80, 0.055))
	_esfera("mixamorig:Neck", 0.075, Vector3(0, 1.62, 0.03))
	for s: float in [1.0, -1.0]:
		var l := "Left" if s > 0 else "Right"
		_esfera("mixamorig:Spine2", 0.135, Vector3(0.085 * s, 1.44, 0.055))
		_esfera("mixamorig:Spine2", 0.125, Vector3(0.09 * s, 1.46, -0.01))
		_esfera("mixamorig:%sShoulder" % l, 0.085, Vector3(0.10 * s, 1.52, 0.01))
		_esfera("mixamorig:%sArm" % l, 0.095, esqueleto.get_bone_global_rest(_hueso("mixamorig:%sArm" % l)).origin)

func _curva() -> Curve:
	if _cr == null:
		_cr = Curve.new()
		_cr.add_point(Vector2(0, 0.2))
		_cr.add_point(Vector2(0.4, 0.8))
		_cr.add_point(Vector2(1, 1))
	return _cr

## p = en el cuerpo en reposo (metros)
func _esfera(h: String, r: float, p: Vector3) -> void:
	var c := SpringBoneCollisionSphere3D.new()
	c.radius = r
	muelles.add_child(c)
	c.bone_name = esqueleto.get_bone_name(_hueso(h))
	c.position_offset = esqueleto.get_bone_global_rest(_hueso(h)).affine_inverse() * p

func _process(d: float) -> void:
	mezcla_.pasa(d)
	_vivo_tick()
	choque.que = String(anim.current_animation)
	choque.largo = 0.0 if posada else float(LARGO.get(arma, 0.0))
	_corre_arma(d)
	_coge_tick(d)
	choque.piernas = not choque.que in ["sube", "sube_corre", "baja", "cae", "levanta", "cepo"]
	if _llano and is_instance_valid(_cosa):
		_cosa.global_transform = Transform3D(Basis(Vector3.UP, global_rotation.y), _izq.global_position + Vector3(0, 0.035, 0))
	_vuela(d)
	muelles.external_force = viento

## Las animaciones que no tocan nada con las manos: encima de estas el cuerpo respira, se ladea en las curvas y no se repite.
const SUELTAS := ["quieto", "anda", "corre", "busca", "pasea", "arrastra", "furia", "cojo", "sierra_quieto", "sierra_anda", "sierra_corre", "anda_lleva", "sube", "sube_corre", "baja",
	"gira_izq", "gira_der", "espera_1", "espera_2", "espera_3", "ciego", "olfatea", "rasca", "anda_2", "anda_3"]
## Un instante en que el pie izquierdo pasa junto al derecho hacia delante, en cada andar: así cambia de paso sin cruzar los pies.
const FASE := {"anda": Vector2(0.98, 1), "anda_lleva": Vector2(0.98, 1), "pasea": Vector2(0.98, 1), "arrastra": Vector2(0.98, 1), "sierra_anda": Vector2(0.98, 1), "corre": Vector2(0.37, 1), "sierra_corre": Vector2(0.37, 1), "furia": Vector2(0.36, 1), "cojo": Vector2(0.55, 1), "anda_2": Vector2(0.13, 1), "anda_3": Vector2(1.51, 1)}
var vivo: GwVivo
var _gir := ""                # girando en el sitio: la animación de quieto que tenía
var _s_ojos := []
func _vivo_tick() -> void:
	var a := String(anim.current_animation)
	if not _s_ojos.is_empty():
		var mo: Material = (_s_ojos[0] as MeshInstance3D).get_surface_override_material(_s_ojos[1])
		var de := Vector3(-mira.ojos.x * 0.10, mira.ojos.y * 0.107, 0)
		if mo is ShaderMaterial:
			(mo as ShaderMaterial).set_shader_parameter("uv_mov", de)
		elif mo is BaseMaterial3D:
			(mo as BaseMaterial3D).uv1_offset = de
	vivo.dedos["Left"] = 0.0 if a in ["anda_lleva", "jadea", "limpia_arma", "truena"] or arma == "motosierra" else 1.0
	vivo.k = 1.0 if a in SUELTAS else (0.35 if a in ["afila", "sentado", "descubre", "escucha", "dormido"] else 0.0)
	vivo.brazos = 0.0 if arma == "motosierra" or a in ["anda_lleva", "pasea"] else 1.0
	# el paso, a lo que avanza de verdad
	if PASO.has(a) and not ESCALONES.has(a) and vivo._v > 0.12:
		anim.speed_scale = maxf(vivo._v, 0.3) / float(PASO[a])
	# girar en el sitio es dar pasitos, no rodar como una estatua
	if vivo._v < 0.25 and absf(vivo._w) > 0.55 and a in ["quieto", "busca", "espera_1", "espera_2", "espera_3"]:
		var g := "gira_izq" if vivo._w > 0.0 else "gira_der"
		if anim.has_animation(g):
			_gir = a
			mezcla_.empieza(0.22)
			anim.play(g, 0.0)
	elif a.begins_with("gira_"):
		if vivo._v > 0.3 or absf(vivo._w) < 0.22:
			mezcla_.empieza(0.35)
			anim.play(_gir if _gir != "" else "quieto", 0.0)
			anim.speed_scale = 1.0
			_gir = ""
		else:
			anim.speed_scale = clampf(absf(vivo._w) / float(GIRA_W[a]), 0.6, 2.6)
const GIRA_W := {"gira_izq": 0.77, "gira_der": 1.0}           # rad/s a los que gira cada animación

## Dónde tiene una mano («Left» o «Right»), en el mundo.
func mano_mundo(l: String) -> Vector3:
	var b := _hueso("mixamorig:%sHand" % l)
	return esqueleto.global_transform * esqueleto.get_bone_global_pose(b).origin if b >= 0 else global_position + Vector3(0, 0.9, 0)

## Arrastrando el hacha, la coge por el final del mango: el arma se corre por el puño (animar.py, «arrastra»).
const CORRE_ARMA := 0.24
func _corre_arma(delta: float) -> void:
	if _nodo_arma and is_instance_valid(_nodo_arma) and not _nodo_arma.top_level:
		_nodo_arma.position.y = move_toward(_nodo_arma.position.y, CORRE_ARMA if anim.current_animation == "arrastra" else 0.0, delta * 0.7)
