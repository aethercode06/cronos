class_name GwMadreModelo
extends Node3D
## El cuerpo de la madre: materiales, pelo y falda con física en tiempo real y gestos de la cara.
## Lo usan madre.gd (en el juego) y tests/madre_vista (para verla).

const RUTA := "res://greywood/madre/"
## La malla base sonríe; «neutra» quita la sonrisa y los demás se suman
const GESTOS := {
	"seria": {"neutra": 1.0},
	"sonrisa": {},
	"grito": {"neutra": 1.0, "boca_abierta": 1.2, "ojos_abiertos": 1.0, "estira": 0.4, "ceno": 0.4},
	"gruñe": {"neutra": 0.8, "gruñido": 1.0, "ceno": 1.0, "entrecierra": 0.4},
	"pena": {"neutra": 1.0, "pena": 1.0},
	"tic": {"boca_torcida": 0.8, "ceja_torcida": 1.0, "sonrie_mas": 0.4},
	"susurra": {"neutra": 1.0, "sopla": 0.5, "boca_abierta": 0.12},
	"dolor": {"neutra": 1.0, "parpadea": 0.75, "ceno": 1.0, "estira": 1.0, "gruñido": 0.6, "boca_abierta": 0.45},
}

var esqueleto: Skeleton3D
var anim: AnimationPlayer
var cara: MeshInstance3D
var muelles: SpringBoneSimulator3D
## Animaciones (tools/madre3d/animar.py) y metros por segundo al natural de las que avanzan
const LAZO := ["lleva", "come", "pared", "abrazada", "baja", "quieta2", "quieta", "anda", "viene", "corre", "sube", "techo", "techo_quieta", "trepa", "tapada", "borde_luz", "clavada", "arde", "calma", "mece", "gira_izq", "gira_der", "balancea"]
const PASO := {"anda": 0.60, "lleva": 0.60, "pared": 0.60, "viene": 1.41, "corre": 3.82, "sube": 0.47, "techo": 0.59, "trepa": 0.65, "baja": 0.49}
const PATAS := ["techo", "techo_quieta", "trepa", "baja", "sale"]      # manos y pies en la superficie
## «baja»: peldaños con los que se hizo (huella, alto) y a qué distancia de la raíz cae el centro de uno en el fotograma 0
const BAJA_HU := 0.28
const BAJA_CO := 0.17
const BAJA_0 := 0.236
## «sale» acaba a cuatro patas SALE metros por delante: ahí se mueve la raíz y se sigue con «aterriza» desde el segundo 1 (`sale_fin`)
const SALE := 0.85
var viento := Vector3.ZERO
var apoyo: GwMadreApoyo
var mira: GwMira
var falda: GwMadreFalda
var _obj := {}
var _val := {}
var _rapidez := 4.0
var _parp := 2.0
var _k_parp := 0.0

## Otra igual, para las figuras que se ven de lejos o un instante (vida, terror, foto). oscura = en penumbra.
static func figura(oscura := false) -> GwMadreModelo:
	var f := GwMadreModelo.new()
	f.oscura = oscura
	return f

var oscura := false

## Escondida no gasta: ni huesos, ni pelo, ni cara.
func _notification(q: int) -> void:
	if q == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree():
		process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED

func _ready() -> void:
	var g: Node3D = (load(RUTA + "madre.glb") as PackedScene).instantiate()
	add_child(g)
	esqueleto = g.find_children("*", "Skeleton3D", true, false)[0]
	var ap := g.find_children("*", "AnimationPlayer", true, false)
	if ap.size() > 0:
		anim = ap[0]
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		if m.name.begins_with("pelo") and GwPelo.pon(m, "madre", oscura):
			m.extra_cull_margin = 1.0
			continue
		for i in m.mesh.get_surface_count():
			var n := str(m.mesh.surface_get_material(i).resource_name) if m.mesh.surface_get_material(i) else ""
			m.set_surface_override_material(i, _oscuro(n) if oscura else _material(n))
		m.extra_cull_margin = 1.0
		if m.mesh.get_blend_shape_count() > 0:
			cara = m
	for i in cara.mesh.get_blend_shape_count():
		_val[str(cara.mesh.get_blend_shape_name(i))] = 0.0
	if anim:
		for n: String in LAZO:
			if anim.has_animation(n):
				anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	_fisica()
	_notification(NOTIFICATION_VISIBILITY_CHANGED)

## Pone una animación. v = metros por segundo a los que se mueve (0 = a su ritmo): así no patinan los pies.
func haz(n: String, mezcla := 0.25, v := 0.0) -> void:
	if anim == null or not anim.has_animation(n) or _gir != "" and n == _gir:
		return
	_gir = ""
	anim.speed_scale = v / float(PASO[n]) if v > 0.0 and PASO.has(n) else 1.0
	if anim.current_animation != n:
		if mezcla > 0.02 and anim.current_animation != "":
			falda.empieza(maxf(mezcla, 0.25))
		var t := GwFase.fase(FASE, anim, String(anim.current_animation), n)
		anim.play(n, mezcla)
		if t >= 0.0:
			anim.seek(t, true)
	apoyo.patas = n in PATAS
	apoyo.que = n
	if n in PATAS or n in ["atrapa", "derriba", "abraza", "abrazada", "sale", "aterriza"]:
		mira.deja()
	apoyo.peldanos = {}

## La que va mejor a esa velocidad (metros por segundo), de pie.
func anda_a(v: float, mezcla := 0.3) -> void:
	haz("anda" if v < 0.95 else ("viene" if v < 2.5 else "corre"), mezcla, v)

## Baja una escalera a gatas y de cabeza. d = lo que lleva andado en horizontal, contado desde el centro de un peldaño, con peldaños de
## `huella` metros: así cada mano cae en el centro del suyo, vaya deprisa, despacio o se pare. La raíz va por la línea de los centros.
func baja(d: float, huella := BAJA_HU, mezcla := 0.25) -> void:
	if anim.current_animation != "baja":
		haz("baja", mezcla)
	anim.speed_scale = 0.0
	var f := fposmod((d / huella * BAJA_HU + BAJA_0) / (2.0 * BAJA_HU), 1.0)
	anim.seek(f * anim.get_animation("baja").length, true)
	for q: Array in [["Leftmano", 0.0], ["Rightmano", 0.5], ["Leftpie", 0.37], ["Rightpie", 0.87]]:
		var u := fposmod(f + float(q[1]), 1.0)
		apoyo.peldanos[q[0]] = smoothstep(0.0, 0.05, u) * (1.0 - smoothstep(0.58, 0.64, u))

## De espaldas y quieta («quieta»): se da la vuelta de golpe. Al acabar llamar a voltea_fin().
func voltea() -> void:
	haz("voltea", 0.08)

func voltea_fin() -> void:
	rotation.y += PI
	haz("quieta", 0.0)

func sale_fin() -> void:
	position += transform.basis.z.normalized() * SALE
	haz("aterriza", 0.0)
	anim.seek(1.0, true)
	apoyo.patas = true

## Se va hacia atrás sin dejar de mirarte. `retrocede` en marcha, la raíz va hacia su espalda retro(segundo, largo) metros:
## dos pasos (0,58 m) y, desde RETRO_T, algo tira de ella `largo` metros en RETRO_D segundos. Ahí ya se la puede esconder.
const RETRO_T := 2.0
const RETRO_D := 0.75
const RETRO_PASOS := [[0.0, 0.0], [0.30, 0.0], [0.85, 0.2785], [1.12, 0.2977], [1.66, 0.5762]]
static func retro(s: float, largo := 2.6) -> float:
	var d := 0.5762
	for i in range(1, RETRO_PASOS.size()):
		if s <= float(RETRO_PASOS[i][0]):
			d = lerpf(RETRO_PASOS[i - 1][1], RETRO_PASOS[i][1], smoothstep(RETRO_PASOS[i - 1][0], RETRO_PASOS[i][0], s))
			break
	return d + largo * pow(clampf((s - RETRO_T) / RETRO_D, 0.0, 1.0), 1.7)

func _material(n: String) -> Material:
	if n == "madre_pelo":
		var s := ShaderMaterial.new()
		s.shader = load(RUTA + "pelo.gdshader")
		s.set_shader_parameter("tex", load(RUTA + "pelo.webp"))
		return s
	var m := StandardMaterial3D.new()
	m.metallic_specular = 0.5
	match n:
		"madre_cabeza", "madre_cuerpo":
			var q := n.trim_prefix("madre_")
			m.albedo_texture = load(RUTA + q + ".webp")
			m.albedo_color = Color(0.6, 0.585, 0.575)
			m.normal_enabled = true
			m.normal_texture = load(RUTA + q + "_n.webp")
			m.normal_scale = 0.9 if q == "cabeza" else 0.55
			m.roughness = 0.52
			if q == "cabeza":      # el cuero cabelludo no brilla bajo el pelo
				m.roughness = 1.0
				m.roughness_texture = load(RUTA + "cabeza_r.webp")
				m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		"madre_vestido":
			m.albedo_texture = load(RUTA + "vestido.webp")
			m.albedo_color = Color(0.42, 0.43, 0.44)
			m.normal_enabled = true
			m.normal_texture = load(RUTA + "vestido_n.webp")
			m.normal_scale = 0.4
			m.roughness = 0.95
			m.metallic_specular = 0.15
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.4
		"madre_dientes":
			m.albedo_texture = load(RUTA + "dientes.webp")
			m.albedo_color = Color(0.72, 0.64, 0.58)
			m.roughness = 0.42
		"madre_ojos":
			m.albedo_color = Color(0.012, 0.009, 0.009)
			m.roughness = 0.07
			m.metallic_specular = 0.7
		"madre_lengua":
			m.albedo_color = Color(0.075, 0.016, 0.018)
			m.roughness = 0.6
			m.metallic_specular = 0.3
		_:      # las pestañas son una lámina entera: de cerca se veía como una almendra gris alrededor del ojo
			m.albedo_color = Color(0, 0, 0, 0)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
	return m

## Brillo de las hebras (de cerca y con la luz encima, el pelo salía blanco).
func brillo_pelo(v := 0.34) -> void:
	for m: MeshInstance3D in find_children("pelo*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var x := m.get_surface_override_material(i)
			if x is ShaderMaterial:
				(x as ShaderMaterial).set_shader_parameter("brillo", v if OS.get_environment("PELO_VIEJO") != "" else clampf(v / 0.34, 0.45, 1.0))
				(x as ShaderMaterial).set_shader_parameter("tinte", Vector3.ONE * (1.0 if v > 0.3 else 0.5))

func _oscuro(n: String) -> Material:
	var m := _material(n)
	if m is ShaderMaterial:
		(m as ShaderMaterial).set_shader_parameter("tinte", Vector3(0.3, 0.3, 0.3))
	else:
		var b := m as StandardMaterial3D
		b.albedo_color = Color(b.albedo_color.r * 0.16, b.albedo_color.g * 0.155, b.albedo_color.b * 0.15)
		b.metallic_specular = 0.1
		b.roughness = 0.95
	return m

## Dónde tiene una mano (los nudillos), en el mundo.
func mano(l: String) -> Vector3:
	var b := _hueso("mixamorig:%sHandMiddle1" % l)
	return esqueleto.global_transform * esqueleto.get_bone_global_pose(b).origin if b >= 0 else global_position + Vector3(0, 0.9, 0)

func _hueso(n: String) -> int:
	var i := esqueleto.find_bone(n)
	return i if i >= 0 else esqueleto.find_bone(n.replace(":", "_"))

## Pelo: cadenas de huesos con peso, inercia y choques contra la cabeza, el cuello, los hombros y el pecho
func _fisica() -> void:
	vivo = GwVivo.new()
	vivo.name = "vivo"
	vivo.fuerza = 0.8
	esqueleto.add_child(vivo)
	mira = GwMira.new()
	mira.name = "mira"
	mira.tope = 1.5
	mira.rapidez = 3.0
	esqueleto.add_child(mira)
	vivo.cuerpo = self
	vivo.mira = mira
	apoyo = GwMadreApoyo.new()
	apoyo.name = "apoyo"
	esqueleto.add_child(apoyo)
	falda = GwMadreFalda.new()
	falda.name = "falda"
	falda.anim = anim
	esqueleto.add_child(falda)
	muelles = SpringBoneSimulator3D.new()
	muelles.name = "muelles"
	esqueleto.add_child(muelles)
	var cad: Array[Array] = []
	for i in esqueleto.get_bone_count():
		var n := esqueleto.get_bone_name(i)
		if n.begins_with("pelo_") and n.ends_with("_1"):      # la falda va dentro de cada animación (tela.c), chocando con las piernas
			var u := n
			for k in range(2, 6):
				if esqueleto.find_bone(n.trim_suffix("_1") + "_%d" % k) >= 0:
					u = n.trim_suffix("_1") + "_%d" % k
			cad.append([n, u])
	muelles.set_setting_count(cad.size())
	for i in cad.size():
		var pelo := str(cad[i][0]).begins_with("pelo_")
		var cruza := str(cad[i][0]).begins_with("pelo_c")
		muelles.set_root_bone_name(i, cad[i][0])
		muelles.set_end_bone_name(i, cad[i][1])
		muelles.set_extend_end_bone(i, true)
		muelles.set_end_bone_direction(i, SkeletonModifier3D.BONE_DIRECTION_FROM_PARENT)
		muelles.set_end_bone_length(i, 0.07 if pelo else 0.15)
		muelles.set_stiffness(i, 0.85 if pelo else 1.6)
		muelles.set_drag(i, 0.36 if pelo else 0.5)
		muelles.set_gravity(i, 0.9 if pelo else 0.8)
		muelles.set_gravity_direction(i, Vector3.DOWN)
		muelles.set_radius(i, 0.024)
		muelles.set_radius_damping_curve(i, _curva_radio())
		muelles.set_enable_all_child_collisions(i, not cruza)
	_esfera("mixamorig:Head", 0.088, _local("mixamorig:Head", Vector3(0, 1.725, 0.075)))
	_esfera("mixamorig:Neck", 0.052, _local("mixamorig:Neck", Vector3(0, 1.555, 0.045)))
	# el pecho, la espalda y la cintura, a la medida del vestido (tools/madre3d: cortes a cada altura)
	for s in [1.0, -1.0]:
		var l := "Left" if s > 0 else "Right"
		_esfera("mixamorig:Spine2", 0.095, _local("mixamorig:Spine2", Vector3(0.072 * s, 1.425, 0.042)))
		_esfera("mixamorig:Spine2", 0.105, _local("mixamorig:Spine2", Vector3(0.075 * s, 1.325, 0.068)))
		_esfera("mixamorig:Spine1", 0.107, _local("mixamorig:Spine1", Vector3(0.05 * s, 1.215, 0.056)))
		_esfera("mixamorig:%sArm" % l, 0.070, Vector3.ZERO)
		_esfera("mixamorig:Spine2", 0.062, _local("mixamorig:Spine2", Vector3(0.055 * s, 1.505, 0.032)))
		_esfera("mixamorig:%sShoulder" % l, 0.078, _local("mixamorig:%sShoulder" % l, Vector3(0.075 * s, 1.478, 0.022)))
		_esfera("mixamorig:%sShoulder" % l, 0.074, _local("mixamorig:%sShoulder" % l, Vector3(0.125 * s, 1.462, 0.030)))
		_capsula(l + "Arm", l + "ForeArm", 0.054)
		_capsula(l + "ForeArm", l + "Hand", 0.040)
	_esfera("mixamorig:Hips", 0.125, _local("mixamorig:Hips", Vector3(0, 1.09, 0.045)))

## el pelo junto al cráneo no lleva radio (si no, la cabeza lo empuja); las puntas, el grosor del mechón
var _cr: Curve
func _curva_radio() -> Curve:
	if _cr == null:
		_cr = Curve.new()
		_cr.add_point(Vector2(0, 0.2))
		_cr.add_point(Vector2(0.35, 0.8))
		_cr.add_point(Vector2(1, 1))
	return _cr

func _capsula(a: String, b: String, radio: float) -> void:
	var ia := _hueso("mixamorig:" + a)
	var q := _local("mixamorig:" + a, esqueleto.get_bone_global_rest(_hueso("mixamorig:" + b)).origin)
	var c := SpringBoneCollisionCapsule3D.new()
	c.radius = radio
	c.height = q.length() + radio
	muelles.add_child(c)
	c.bone_name = esqueleto.get_bone_name(ia)
	c.position_offset = q * 0.5
	c.rotation_offset = Quaternion(Vector3.UP, q.normalized())

func _local(h: String, p: Vector3) -> Vector3:
	return esqueleto.get_bone_global_rest(_hueso(h)).affine_inverse() * p

func _esfera(h: String, r: float, p: Vector3) -> void:
	var c := SpringBoneCollisionSphere3D.new()
	c.radius = r
	muelles.add_child(c)
	c.bone_name = esqueleto.get_bone_name(_hueso(h))
	c.position_offset = p

## Cambia la cara poco a poco (rapidez alta = de golpe). Admite un nombre de GESTOS o un diccionario propio.
func gesto(g: Variant, rapidez := 4.0) -> void:
	_obj = GESTOS.get(g, {}) if g is String else g
	_rapidez = rapidez

## Lo mismo que en Damian: el paso a lo que avanza, girar dando pasos y un cuerpo que respira.
const SUELTAS := ["quieta", "quieta2", "anda", "viene", "corre", "gira_izq", "gira_der", "tapada", "borde_luz", "huele", "sube", "balancea", "ladea"]
const FASE := {"anda": Vector2(0.08, 2), "lleva": Vector2(0.08, 2), "pared": Vector2(0.08, 2), "viene": Vector2(0.05, 1), "corre": Vector2(0.25, 1)}
const GIRA_W := {"gira_izq": 0.77, "gira_der": 1.0}
var vivo: GwVivo
var _gir := ""
func _vivo_tick() -> void:
	if anim == null:
		return
	var a := String(anim.current_animation)
	vivo.k = 1.0 if a in SUELTAS else (0.4 if a in ["pared", "mece", "gira_cabeza"] else 0.0)
	vivo.brazos = 1.0 if a != "pared" else 0.0
	vivo.dedos = {"Left": 0.0 if a in ["pared", "lleva"] else 1.3, "Right": 0.0 if a == "lleva" else 1.3}
	if a in ["anda", "viene", "corre", "pared", "lleva"] and vivo._v > 0.12 and anim.speed_scale > 0.0:
		anim.speed_scale = maxf(vivo._v, 0.25) / float(PASO[a])
	if vivo._v < 0.2 and absf(vivo._w) > 0.55 and a in ["quieta", "quieta2", "balancea"] and not apoyo.patas and anim.speed_scale > 0.0:
		var g := "gira_izq" if vivo._w > 0.0 else "gira_der"
		if anim.has_animation(g):
			_gir = a
			falda.empieza(0.3)
			anim.play(g, 0.22)
			apoyo.que = g
	elif a.begins_with("gira_") and a != "gira_cabeza":
		if vivo._v > 0.25 or absf(vivo._w) < 0.22:
			var b := _gir if _gir != "" else "quieta"
			_gir = ""
			haz(b, 0.35)
		else:
			anim.speed_scale = clampf(absf(vivo._w) / float(GIRA_W[a]), 0.6, 2.8)

func _process(d: float) -> void:
	_vivo_tick()
	_parp -= d
	if _parp < 0.0:      # parpadea muy de vez en cuando
		_parp = randf_range(5.0, 13.0)
		_k_parp = 1.0
	_k_parp = maxf(0.0, _k_parp - d * 3.2)
	for k: String in _val:
		var o: float = _obj.get(k, 0.0)
		_val[k] = move_toward(_val[k], o, d * _rapidez * maxf(0.15, absf(o - _val[k])))
		var v: float = _val[k]
		if k == "parpadea":
			v = maxf(v, sin(_k_parp * PI))
		cara.set("blend_shapes/" + k, v)
	muelles.external_force = viento
