class_name ZarekElena
extends Node3D
## Elena poseída por Zarek: cuerpo hecho por código e IA que ronda, oye,
## ve, persigue, busca y huye de la sal. Teme la luz de las lámparas.

signal caught
signal state_changed(s: String)

enum S { DORMANT, WANDER, INVESTIGATE, CHASE, SEARCH, FLEE, GHOST }

var mansion: ZarekMansion
var player: AetherPlayerFP
var state := S.DORMANT
var timer := 12.0
var path: Array[Vector3] = []
var repath := 0.0
var _t_despierto := 0.0
var last_seen := Vector3.ZERO
var lost_t := 0.0
var aggro := 0                 # sube con cada sello
var player_hidden := false
var flashlight_on := false
var can_catch := true
## Modo EXPLORAR LA CASA: no está (invisible, sin choque, quieto lejos) y nada lo despierta.
var fuera_de_juego := false
func sacar_de_juego() -> void:
	fuera_de_juego = true
	can_catch = false
	state = S.DORMANT
	path.clear()
	visible = false
	global_position = Vector3(0, -300, 0)
	process_mode = Node.PROCESS_MODE_DISABLED
	if _snd_loop:
		_snd_loop.stop()
var sees_player := false
var seen_t := 0.0              # tiempo que lleva viéndote
var _speed := 1.6
## Dificultad: 0,85 fácil, 1 normal, 1,15 pesadilla.
var rapidez := 1.0
## Cuánto ve (la niebla la baja).
var vista := 1.0
## Cuánto le atrae rondar cerca de ti al pasear (el director de tensión lo baja en los respiros).
var rondar := 1.0
## Segundos que queda aturdido (golpe, objeto lanzado, cepo, escopeta).
var aturdido := 0.0
## Unos segundos sin poder verte (los encuentros con guion: cruzar un pasillo, salir de detrás de una puerta).
var ciego := 0.0
## Quieto mirándote (encuentros con guion): no anda ni atrapa, pero está ahí.
var quieto := 0.0
## Tras tropezar contigo sin haberte visto: un instante de ventaja antes de poder atraparte.
var _gracia := 0.0
## Damián no atrapa al instante: levanta el brazo (0,5 s) y agarra. Si en ese momento ya te has apartado, falla.
var _agarre_t := 0.0
func _intentar_atrapar() -> void:
	if _agarre_t > 0.0 or not es_damian:
		if not es_damian:
			caught.emit()
		return
	_agarre_t = 0.5
	play_anim("attack", 1.5)
	var mi := _vanish_id
	await get_tree().create_timer(0.5).timeout
	_agarre_t = 0.0
	if not is_inside_tree() or mi != _vanish_id or not can_catch or player_hidden or aturdido > 0.0:
		return
	var dd := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
	if dd < 1.45 and absf(player.global_position.y - global_position.y) < 1.2 and not _muro_entre():
		caught.emit()
	else:
		# falló el agarre: un momento de rabia antes de seguir
		_gracia = 0.6
var _t_sting := 0.0
## Veces que le han herido esta noche: aprende a cubrirse (forcejeos más difíciles).
var heridas := 0
var _anim_aturdido := "dolor"
func aturdir(sec: float, anim := "dolor") -> void:
	aturdido = maxf(aturdido, sec)
	_anim_aturdido = anim
	_cur_anim = ""
	if es_damian:
		play_anim(anim, 1.0)
var _anim_t := 0.0
var _twitch := 0.0
var _twitch_t := 0.0
var _burst := 0.0
var _vel := Vector3.ZERO
var _ray: PhysicsRayQueryParameters3D
var _snd_loop: AudioStreamPlayer3D
var _snd_paso: AudioStreamPlayer3D
var _dist_paso := 0.0
var _snd_one: AudioStreamPlayer3D
var _creak_t := 4.0

# partes del cuerpo
var body: Node3D
var torso: Node3D
var head: Node3D
var arm_l: Node3D
var arm_r: Node3D
var fore_l: Node3D
var fore_r: Node3D
var hair: Array[MeshInstance3D] = []
var dress_mat: StandardMaterial3D
var eye_mat: StandardMaterial3D
var only_visual := false
const MODEL := "res://zarek/modelos/elena.glb"
## Damián (Blender + Mixamo, rama damian-3d): el cazador. Si existe se usa en lugar de Elena.
const DAMIAN := "res://zarek/modelos/damian.glb"
## Nombres de animación del juego → animaciones de Damián con el hacha.
const ANIM_DAMIAN := {"idle": "hacha_guardia", "walk": "hacha_caminar", "run": "hacha_correr", "attack": "hacha_golpe_2manos",
	"golpe": "hacha_golpe_1mano", "buscar": "hacha_buscar", "dolor": "hacha_golpeado1"}
var es_damian := false
signal te_vio
## La madre (Elena) como segunda cazadora: usa su modelo aunque exista el de Damián.
var forzar_elena := false
## Siempre evita la luz (la madre), aunque suba su agresividad.
var teme_luz := false
const USAR_NORMAL := 0.0
const PIEL := preload("res://zarek/elena_piel.gdshader")
## Expresiones faciales: si falta alguna se usa la de reserva.
const EXPRS := {"mirada": "sonrisa", "sonrisa": "sonrisa", "furia": "sonrisa", "grito": "sonrisa", "poseida": "poseida"}
var piel: ShaderMaterial
var skel: Skeleton3D
var jaw_bone := -1
var jaw_rest := Quaternion()
var jaw_open := 0.0
var jaw_target := 0.0
var expr := ""
var _expr_tex := {}
var _mix := 1.0
var _parpadeo := 3.0
var model: Node3D
var anim: AnimationPlayer
var eye_height := 1.86
var _cur_anim := ""

func setup(m: ZarekMansion, p: AetherPlayerFP) -> void:
	mansion = m
	player = p
	_ray = PhysicsRayQueryParameters3D.new()
	_ray.collision_mask = 3
	# el rayo de la vista no puede chocar con la propia Sofía (su cápsula está en la capa 2, la de las puertas):
	# antes siempre la tocaba y Damián nunca llegaba a verte, solo a oírte (lo descubrió el bot)
	_ray.exclude = [p.get_rid()]
	_snd_loop = AudioStreamPlayer3D.new()
	if es_damian:
		_snd_loop.stream = ZarekSonido.uno("damian_resp" if ZarekSonido.hay("damian_resp") else "aliento")
	else:
		_snd_loop.stream = ZarekSonido.uno("madre_gime" if ZarekSonido.hay("madre_gime") else "aliento")
	if _snd_loop.stream is AudioStreamOggVorbis:
		(_snd_loop.stream as AudioStreamOggVorbis).loop = true
	_snd_loop.unit_size = 3.0
	_snd_loop.max_distance = 22.0
	_snd_loop.position.y = 1.6
	add_child(_snd_loop)
	_snd_paso = AudioStreamPlayer3D.new()
	_snd_paso.unit_size = 2.6
	_snd_paso.max_distance = 26.0
	_snd_paso.position.y = 0.1
	add_child(_snd_paso)
	_snd_one = AudioStreamPlayer3D.new()
	_snd_one.unit_size = 5.0
	_snd_one.max_distance = 35.0
	_snd_one.position.y = 1.5
	add_child(_snd_one)

func _ready() -> void:
	add_to_group("zarek_cazador")
	build_body()
	ZarekMateriales.arreglar(self, true)

# ---------------- cuerpo ----------------
func _mat(col: Color, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m

func _part(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _cap(r: float, hgt: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = hgt
	c.radial_segments = 10
	c.rings = 4
	return c

func _stain_tex() -> ImageTexture:
	var sz := 128
	var img := Image.create(sz, sz, true, Image.FORMAT_RGB8)
	var n := FastNoiseLite.new()
	n.seed = 666
	n.frequency = 0.05
	var b := FastNoiseLite.new()
	b.seed = 13
	b.frequency = 0.03
	for y in sz:
		for x in sz:
			var v := 0.42 + 0.18 * n.get_noise_2d(x, y)
			var c := Color(v * 0.95, v * 0.9, v * 0.8)
			var dirt := clampf(float(y) / sz * 1.3 - 0.4, 0.0, 1.0) * (0.5 + 0.5 * n.get_noise_2d(x * 2.0, y))
			c = c.lerp(Color(0.12, 0.09, 0.07), dirt)
			var blood := b.get_noise_2d(x, y * 0.35)
			if blood > 0.32:
				c = c.lerp(Color(0.28, 0.02, 0.02), clampf((blood - 0.32) * 5.0, 0.0, 0.9))
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func build_body() -> void:
	if ResourceLoader.exists(DAMIAN) and OS.get_environment("ELENA") == "" and not forzar_elena:
		_build_damian()
		return
	if ResourceLoader.exists(MODEL):
		_build_model()
		return
	body = Node3D.new()
	add_child(body)
	var skin := _mat(Color(0.5, 0.52, 0.5), 0.75)
	dress_mat = _mat(Color(1, 1, 1), 1.0)
	dress_mat.albedo_texture = _stain_tex()
	dress_mat.emission_enabled = true
	dress_mat.emission = Color(0.35, 0.36, 0.4)
	dress_mat.emission_energy_multiplier = 0.03
	var dirt := _mat(Color(0.1, 0.07, 0.06), 1.0)
	var hair_mat := _mat(Color(0.2, 0.025, 0.02), 0.55)
	hair_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dark := _mat(Color(0.0, 0.0, 0.0), 1.0)
	# vestido de saco roto: falda estrecha y jirones colgando
	var skirt := CylinderMesh.new()
	skirt.top_radius = 0.16
	skirt.bottom_radius = 0.34
	skirt.height = 1.2
	skirt.radial_segments = 8
	_part(skirt, dress_mat, Vector3(0, 0.66, 0), body)
	for i in 9:
		var a := TAU * i / 9.0 + 0.2
		var bm := BoxMesh.new()
		bm.size = Vector3(0.09, randf_range(0.18, 0.4), 0.02)
		var rag := _part(bm, dress_mat if i % 3 else dirt, Vector3(sin(a) * 0.33, 0.06 - bm.size.y * 0.3, cos(a) * 0.33), body)
		rag.rotation.y = -a
		rag.rotation.x = 0.12
	# pies descalzos y sucios
	for sx in [-0.09, 0.1]:
		_part(_cap(0.045, 0.24), dirt, Vector3(sx, 0.04, -0.1), body).rotation.x = PI * 0.5
	torso = Node3D.new()
	torso.position = Vector3(0, 1.24, 0)
	body.add_child(torso)
	_part(_cap(0.14, 0.62), dress_mat, Vector3(0, 0.2, 0), torso)
	# cuello largo, antinatural
	_part(_cap(0.04, 0.34), skin, Vector3(0, 0.6, 0), torso)
	head = Node3D.new()
	head.position = Vector3(0, 0.8, 0)
	torso.add_child(head)
	var sk := SphereMesh.new()
	sk.radius = 0.11
	sk.height = 0.26
	var hd := _part(sk, skin, Vector3.ZERO, head)
	hd.scale = Vector3(0.88, 1.08, 0.92)
	# cuencas negras y pupilas rojas
	var sock := SphereMesh.new()
	sock.radius = 0.03
	sock.height = 0.045
	eye_mat = _mat(Color(0.05, 0.0, 0.0), 0.2)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.08, 0.04)
	eye_mat.emission_energy_multiplier = 0.6
	var em := SphereMesh.new()
	em.radius = 0.011
	em.height = 0.02
	for ex in [-0.04, 0.04]:
		_part(sock, dark, Vector3(ex, 0.02, -0.088), head)
		_part(em, eye_mat, Vector3(ex, 0.02, -0.112), head)
	# boca abierta, alargada
	var mouth := SphereMesh.new()
	mouth.radius = 0.025
	mouth.height = 0.1
	_part(mouth, dark, Vector3(0, -0.065, -0.09), head)
	# pelo rojo oscuro, largo, cubriendo media cara
	for i in 26:
		var a := -PI * 0.85 + (PI * 1.7) * i / 25.0
		var ln := randf_range(0.75, 1.1)
		var bm := BoxMesh.new()
		bm.size = Vector3(0.045, ln, 0.01)
		var hp := Vector3(sin(a) * 0.105, -ln * 0.5 + 0.08, cos(a) * 0.105)
		var strand := _part(bm, hair_mat, hp, head)
		strand.rotation.y = -a
		strand.rotation.x = 0.06
		hair.append(strand)
	for i in 6:
		var ln := randf_range(0.5, 0.75)
		var bm := BoxMesh.new()
		bm.size = Vector3(0.035, ln, 0.01)
		# cae por delante y deja ver un ojo
		var x := -0.075 + i * 0.022
		if i >= 4:
			x += 0.05
		var strand := _part(bm, hair_mat, Vector3(x, -ln * 0.5 + 0.1, -0.118), head)
		strand.rotation.x = -0.05
		hair.append(strand)
	# brazos muy largos con dedos
	arm_l = _arm(-1.0, skin)
	arm_r = _arm(1.0, skin)
	fore_l = arm_l.get_child(1)
	fore_r = arm_r.get_child(1)
	for mi in find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## Damián: modelo de Blender con el hacha en la mano y sus animaciones (guardia, caminar, correr, buscar, golpes).
func _build_damian() -> void:
	es_damian = true
	var ps: PackedScene = load(DAMIAN)
	model = ps.instantiate()
	model.rotation.y = PI  # mira a +Z en el archivo; el cazador mira a -Z
	model.scale = Vector3.ONE * 1.08  # casi 2 metros
	add_child(model)
	eye_height = 1.86
	var found := model.find_children("*", "AnimationPlayer", true, false)
	if found.size() > 0:
		anim = found[0]
		for n in ["hacha_guardia", "hacha_caminar", "hacha_correr", "hacha_buscar"]:
			if anim.has_animation(n):
				anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		play_anim("idle")
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var sk := model.find_children("*", "Skeleton3D", true, false)
	if sk.size() > 0:
		skel = sk[0]
	_farol()

## Damián caza de noche con un farol de aceite colgado del cinto (a su izquierda; el hacha va en la derecha):
## su luz se ve venir por los pasillos y por debajo de las puertas, y le alumbra la cara desde abajo.
var farol_pivote: Node3D
var farol_luz: OmniLight3D
var _farol_t := 0.0
var _farol_prev := Vector3.ZERO
func _farol() -> void:
	if OS.get_environment("SIN_FAROL") != "":
		return
	farol_pivote = Node3D.new()
	farol_pivote.position = Vector3(0.25, 0.99, 0.06)  # espacio del modelo (mira a +Z): su izquierda es +X
	model.add_child(farol_pivote)
	var ruta := "res://zarek/objetos/obj_old_lantern.glb"
	if ResourceLoader.exists(ruta):
		var f: Node3D = (load(ruta) as PackedScene).instantiate()
		f.scale = Vector3.ONE * 0.62
		farol_pivote.add_child(f)
		var ab := AABB()
		var primera := true
		for mi in f.find_children("*", "MeshInstance3D", true, false):
			var m3 := mi as MeshInstance3D
			var t := Transform3D.IDENTITY
			var x: Node = m3
			while x != null and x != farol_pivote:
				t = (x as Node3D).transform * t
				x = x.get_parent()
			var b := t * m3.get_aabb()
			ab = b if primera else ab.merge(b)
			primera = false
			m3.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not primera:
			f.position -= Vector3(ab.get_center().x, ab.end.y, ab.get_center().z)
		# el cristal brilla: llama dentro
		var llama := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.022
		sm.height = 0.05
		llama.mesh = sm
		var lm := StandardMaterial3D.new()
		lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lm.albedo_color = Color(1.0, 0.72, 0.35)
		llama.material_override = lm
		llama.position = Vector3(0, -ab.size.y * 0.5 if not primera else -0.12, 0)
		farol_pivote.add_child(llama)
	farol_luz = OmniLight3D.new()
	farol_luz.light_color = Color(1.0, 0.6, 0.3)
	farol_luz.light_energy = 1.5
	farol_luz.omni_range = 7.5
	farol_luz.omni_attenuation = 1.6
	farol_luz.shadow_enabled = not ZarekJuego.movil()
	farol_luz.position = Vector3(0, -0.12, 0.05)
	farol_pivote.add_child(farol_luz)

func _farol_process(delta: float) -> void:
	if farol_pivote == null:
		return
	var encendido := state != S.DORMANT and is_visible_in_tree()
	farol_luz.visible = encendido
	if not encendido:
		return
	_farol_t += delta
	# la llama tiembla y el farol se balancea al andar
	var parpadeo := 0.86 + 0.08 * sin(_farol_t * 13.0) + 0.06 * sin(_farol_t * 31.0 + 1.3)
	farol_luz.light_energy = 1.5 * parpadeo
	var v := (global_position - _farol_prev) / maxf(delta, 0.001)
	_farol_prev = global_position
	var rapidez_h := Vector2(v.x, v.z).length()
	if rapidez_h > 9.0:
		rapidez_h = 0.0  # lo acaban de mover de sitio
	var amp := clampf(rapidez_h / 5.0, 0.0, 1.0) * 0.35
	farol_pivote.rotation.x = lerpf(farol_pivote.rotation.x, sin(_farol_t * (4.0 + rapidez_h)) * amp, minf(1.0, delta * 8.0))
	farol_pivote.rotation.z = lerpf(farol_pivote.rotation.z, cos(_farol_t * 3.1) * amp * 0.5, minf(1.0, delta * 8.0))

## Modelo 3D real (TRELLIS + Blender) con animaciones idle/walk/run/attack.
func _build_model() -> void:
	var ps: PackedScene = load(MODEL)
	model = ps.instantiate()
	model.rotation.y = PI  # el modelo mira a +Z; Elena mira a -Z
	add_child(model)
	eye_height = 1.67
	var found := model.find_children("*", "AnimationPlayer", true, false)
	if found.size() > 0:
		anim = found[0]
		for n in ["idle", "walk", "run"]:
			if anim.has_animation(n):
				anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		play_anim("idle")
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in m.get_surface_override_material_count():
			var base: Material = m.mesh.surface_get_material(i)
			var tex: Texture2D = null
			var nt: Texture2D = null
			var rt: Texture2D = null
			if base is StandardMaterial3D:
				var bm := base as StandardMaterial3D
				tex = bm.albedo_texture
				nt = bm.normal_texture
				rt = bm.roughness_texture
			var sm := ShaderMaterial.new()
			sm.shader = PIEL
			sm.set_shader_parameter("albedo_tex", tex)
			if nt:
				sm.set_shader_parameter("normal_tex", nt)
				sm.set_shader_parameter("usar_normal", USAR_NORMAL)
			else:
				sm.set_shader_parameter("usar_normal", 0.0)
			if rt:
				sm.set_shader_parameter("mr_tex", rt)
			m.set_surface_override_material(i, sm)
			piel = sm
	var sk := model.find_children("*", "Skeleton3D", true, false)
	if sk.size() > 0:
		skel = sk[0]
		jaw_bone = skel.find_bone("jaw")
		if jaw_bone >= 0:
			jaw_rest = skel.get_bone_pose_rotation(jaw_bone)
	set_expr("mirada", true)
	# ojos rojos que brillan en la oscuridad
	eye_mat = _mat(Color(0.1, 0.0, 0.0), 0.3)
	eye_mat.emission_enabled = true
	eye_mat.emission = Color(1.0, 0.08, 0.03)
	eye_mat.emission_energy_multiplier = 0.0

func _cara(nombre: String) -> Texture2D:
	if _expr_tex.has(nombre):
		return _expr_tex[nombre]
	var t: Texture2D = null
	var p := "res://zarek/modelos/cara/%s.png" % nombre
	if ResourceLoader.exists(p):
		t = load(p)
	elif EXPRS.has(nombre) and EXPRS[nombre] != nombre:
		t = _cara(EXPRS[nombre])
	_expr_tex[nombre] = t
	return t

## Cambia la expresión con un fundido corto (o al instante).
func set_expr(nombre: String, instant := false) -> void:
	if piel == null or nombre == expr:
		return
	var t := _cara(nombre)
	if t == null:
		return
	if instant or expr == "":
		piel.set_shader_parameter("cara_a", t)
		piel.set_shader_parameter("cara_b", t)
		_mix = 1.0
	else:
		piel.set_shader_parameter("cara_a", _cara(expr))
		piel.set_shader_parameter("cara_b", t)
		_mix = 0.0
	expr = nombre
	jaw_target = 0.42 if nombre == "grito" else (0.08 if nombre == "furia" else 0.0)
	piel.set_shader_parameter("ojos_brillo", 1.4 if nombre == "poseida" else 0.0)

## Elige la expresión según lo que hace Elena; la mandíbula y el fundido se animan aquí.
func _cara_process(delta: float) -> void:
	if piel == null:
		return
	var want := "mirada"
	match state:
		S.CHASE:
			want = "grito" if _cur_anim == "attack" else "furia"
		S.INVESTIGATE, S.SEARCH:
			want = "sonrisa"
		S.GHOST:
			want = "poseida"
		S.FLEE:
			want = "grito"
		_:
			want = "mirada"
	if _cur_anim == "attack":
		want = "grito"
	set_expr(want)
	if _mix < 1.0:
		_mix = minf(1.0, _mix + delta * 4.0)
		piel.set_shader_parameter("mezcla", _mix)
	# boca: se abre del todo al gritar y tiembla un poco
	var tgt := jaw_target + (0.04 * sin(Time.get_ticks_msec() * 0.03) if expr == "grito" else 0.0)
	jaw_open = lerpf(jaw_open, tgt, minf(1.0, delta * 10.0))
	if skel and jaw_bone >= 0:
		skel.set_bone_pose_rotation(jaw_bone, jaw_rest * Quaternion(Vector3.RIGHT, jaw_open))

func play_anim(n: String, speed := 1.0) -> void:
	var real := String(ANIM_DAMIAN.get(n, n)) if es_damian else n
	if anim == null or not anim.has_animation(real):
		return
	anim.speed_scale = speed
	if _cur_anim != n:
		_cur_anim = n
		anim.play(real, 0.25)

func _arm(side: float, skin: Material) -> Node3D:
	var sh := Node3D.new()
	sh.position = Vector3(0.18 * side, 0.45, 0)
	torso.add_child(sh)
	_part(_cap(0.04, 0.48), dress_mat, Vector3(0, -0.22, 0), sh)
	var el := Node3D.new()
	el.position = Vector3(0, -0.46, 0)
	sh.add_child(el)
	_part(_cap(0.03, 0.5), skin, Vector3(0, -0.24, 0), el)
	var palm := BoxMesh.new()
	palm.size = Vector3(0.06, 0.09, 0.025)
	_part(palm, skin, Vector3(0, -0.52, 0), el)
	var fm := BoxMesh.new()
	fm.size = Vector3(0.012, 0.15, 0.012)
	for f in 4:
		var fi := _part(fm, skin, Vector3(-0.022 + f * 0.015, -0.63, 0), el)
		fi.rotation.z = (f - 1.5) * 0.06
	return sh

# ---------------- IA ----------------
func set_state(s: S, t := 0.0) -> void:
	if fuera_de_juego:
		return
	if state == s:
		return
	state = s
	timer = t
	path.clear()
	_puerta = {}
	repath = 0.0
	if s == S.CHASE and player:
		# al lanzarse a por ti sabe dónde estás (no sigue un rastro viejo)
		last_seen = player.global_position
		lost_t = 0.0
	visible = s != S.DORMANT
	if _snd_loop:
		if s == S.CHASE:
			if not _snd_loop.playing:
				_snd_loop.play()
		else:
			_snd_loop.stop()
	state_changed.emit(S.keys()[s])

func state_name() -> String:
	return S.keys()[state]

## Aparece lejos del jugador y se queda quieta un rato.
var _vanish_id := 0
var saliendo := false  # se aleja para desaparecer: ni ve ni atrapa
func vanish(sec: float) -> void:
	if fuera_de_juego:
		return
	_vanish_id += 1
	var mi_id := _vanish_id
	# si Sofía le está viendo, no desaparece delante de ella: se aleja andando y desaparece cuando ya no se le vea
	if visible and lo_veria(global_position):
		set_state(S.WANDER)
		saliendo = true
		ciego = 1.0
		path = mansion.path(global_position, mansion.random_floor(player.global_position, 14.0))
		var antes := global_position
		for i in 40:
			await get_tree().create_timer(0.5).timeout
			if not is_inside_tree():
				return
			# otra orden (otro vanish, otro susto, una prueba) lo ha movido o lo ha despertado: esta se cancela
			if mi_id != _vanish_id or global_position.distance_to(antes) > 3.5 or state != S.WANDER:
				saliendo = false
				return
			antes = global_position
			ciego = maxf(ciego, 0.6)
			if not lo_veria(global_position):
				break
		saliendo = false
	if mi_id != _vanish_id:
		return
	set_state(S.DORMANT, sec)
	global_position = sitio_oculto(func(): return mansion.random_floor(player.global_position, 18.0))

func wake_far() -> void:
	if fuera_de_juego:
		return
	_vanish_id += 1
	saliendo = false
	global_position = sitio_oculto(func(): return mansion.random_floor(player.global_position, 16.0, mansion.room_at(player.global_position)))
	set_state(S.WANDER)

## ¿Lo vería Sofía si estuviera en p? (dentro de la pantalla y sin pared en medio)
func lo_veria(p: Vector3) -> bool:
	if player == null or not (player is AetherPlayerFP):
		return false
	var cam: Camera3D = (player as AetherPlayerFP).camera
	if cam == null:
		return false
	for alto in [0.4, 1.0, 1.7]:
		var q0 := p + Vector3(0, alto, 0)
		if cam.is_position_behind(q0):
			continue
		var vp := cam.unproject_position(q0)
		var r := Rect2(Vector2.ZERO, cam.get_viewport().get_visible_rect().size).grow(60.0)
		if not r.has_point(vp):
			continue
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, q0, 1)
		if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			return true
	return false

## Busca con `generar` (que devuelve un punto) un sitio donde Sofía no le vea aparecer. Nunca de golpe a la vista.
func sitio_oculto(generar: Callable, intentos := 20) -> Vector3:
	var p: Vector3 = generar.call()
	for i in intentos:
		var s := sitio_valido(p)
		if s.is_finite() and not lo_veria(s):
			return s
		p = generar.call()
	var s2 := sitio_valido(p)
	return s2 if s2.is_finite() else p

## Suelo andable de verdad cerca de «p» (a menos de «tolera» m) sin nada sólido donde iría su cuerpo; si no lo hay,
## Vector3.INF. Para cualquier aparición: nunca dentro de una pared, un mueble o al otro lado de un muro.
func sitio_valido(p: Vector3, tolera := 0.8) -> Vector3:
	if mansion == null or not mansion.nav_ready:
		return p
	var cp := NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, p)
	if Vector2(cp.x - p.x, cp.z - p.z).length() > tolera or absf(cp.y - p.y) > 0.8:
		return Vector3.INF
	var suelo := Vector3(cp.x, p.y, cp.z)
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.5
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, suelo + Vector3(0, 1.0, 0))
	q.collision_mask = 1
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 4):
		if not (hit.collider is RigidBody3D):
			return Vector3.INF
	return suelo

func hear(pos: Vector3, loud: float) -> void:
	if fuera_de_juego:
		return
	if state in [S.DORMANT, S.FLEE, S.GHOST] or player_hidden or saliendo:
		return
	var d := global_position.distance_to(pos)
	if absf(global_position.y - pos.y) > 3.0:
		d *= 2.0
	if d < loud * (1.0 + aggro * 0.15):
		if state != S.CHASE:
			last_seen = pos
			set_state(S.INVESTIGATE, 12.0)

func repel(from: Vector3) -> void:
	set_state(S.FLEE, 2.0)
	var away := (global_position - from)
	away.y = 0
	_vel = away.normalized() * 7.0

func _can_see_player() -> bool:
	if saliendo:
		return false
	if player_hidden or player == null or ciego > 0.0:
		return false
	var pp := player.global_position
	if absf(pp.y - global_position.y) > 2.5:
		return false
	var to := pp - global_position
	to.y = 0
	var d := to.length()
	var max_d := (20.0 if flashlight_on else 12.0) + aggro * 1.5
	max_d *= vista
	if mansion.is_lit(pp) or player.get_meta("vela", false):
		max_d += 6.0
	if d > max_d:
		return false
	if d > 2.6:
		var fwd := -global_transform.basis.z
		fwd.y = 0
		if fwd.normalized().dot(to.normalized()) < cos(deg_to_rad(70.0 if state != S.CHASE else 110.0)):
			return false
	_ray.from = global_position + Vector3(0, 1.6, 0)
	_ray.to = pp + Vector3(0, 1.5, 0)
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	return hit.is_empty()

func _physics_process(delta: float) -> void:
	if not global_position.is_finite():
		push_error("ELENA_NAN %s estado=%s madre=%s" % [str(global_position), state_name(), str(not es_damian)])
		global_position = mansion.random_floor() if mansion else Vector3.ZERO
		_vel = Vector3.ZERO
	if only_visual or mansion == null:
		return
	# los pies siempre en el suelo, también parado (abriendo una puerta, aturdido, mirándote)
	if state not in [S.DORMANT, S.GHOST] and visible:
		_al_suelo(delta)
	if aturdido > 0.0:
		# herido o atrapado en un cepo: no se mueve ni puede atraparte
		aturdido -= delta
		if es_damian and model:
			play_anim(_anim_aturdido if aturdido > 0.6 else "buscar")
		return
	if quieto > 0.0:
		quieto -= delta
		var hacia := player.global_position
		hacia.y = global_position.y
		if hacia.distance_to(global_position) > 0.3:
			rotation.y = lerp_angle(rotation.y, atan2(-(hacia.x - global_position.x), -(hacia.z - global_position.z)), minf(1.0, delta * 4.0))
		if es_damian and model:
			play_anim("idle")
		return
	timer -= delta
	if state != S.DORMANT:
		_t_despierto += delta
	_gracia = maxf(0.0, _gracia - delta)
	ciego = maxf(0.0, ciego - delta)
	_t_sting = maxf(0.0, _t_sting - delta)
	sees_player = state != S.DORMANT and _can_see_player()
	seen_t = seen_t + delta if sees_player else 0.0
	match state:
		S.DORMANT:
			if timer <= 0.0:
				wake_far()
		S.WANDER:
			_speed = (1.75 if es_damian else 1.5) + aggro * 0.18
			if sees_player:
				_start_chase()
			elif path.is_empty():
				var target: Vector3
				# Damián caza: sabe más o menos por dónde andas (huele, oye, conoce su casa) y ronda tu zona.
				# El director de tensión baja `rondar` en los respiros para que se aleje.
				# al principio de la noche ronda la casa sin saber dónde estás; poco a poco te va oliendo
				var bias := ((0.5 if es_damian else 0.25) + aggro * 0.1) * rondar * clampf(_t_despierto / 300.0, 0.3, 1.0)
				if randf() < bias:
					target = _cerca_de_ti()
				else:
					target = mansion.random_floor(Vector3(-9999, 0, -9999), 0.0, -1, mansion.level_of(player.global_position.y + 0.3)) if (es_damian and randf() < 0.5) else mansion.random_floor()
				path = _safe_path(target)
				if path.is_empty():
					path = _safe_path(mansion.random_floor())
		S.INVESTIGATE:
			_speed = (2.8 if es_damian else 2.5) + aggro * 0.2
			if sees_player:
				_start_chase()
			elif path.is_empty():
				path = _safe_path(last_seen)
				if path.is_empty() or global_position.distance_to(last_seen) < 1.2:
					set_state(S.SEARCH, 5.0)
		S.CHASE:
			_speed = minf(3.75 + aggro * 0.25, 4.7)
			if sees_player:
				last_seen = player.global_position
				lost_t = 0.0
			else:
				lost_t += delta
				if lost_t > 3.5:
					set_state(S.SEARCH, 6.0)
			repath -= delta
			if repath <= 0.0:
				repath = 0.35
				path = mansion.path(global_position, last_seen)
			if mansion.is_lit(player.global_position) and _le_frena_la_luz() and global_position.distance_to(player.global_position) > 2.0:
				# la luz la detiene: se aleja
				set_state(S.SEARCH, 3.0)
		S.SEARCH:
			_speed = 1.2
			if sees_player:
				_start_chase()
			elif timer <= 0.0:
				set_state(S.WANDER)
			elif path.is_empty():
				path = _safe_path(last_seen + Vector3(randf_range(-5, 5), 0, randf_range(-5, 5)))
		S.FLEE:
			var paso_v := _paso_fisico(_vel * delta)
			_apartar_sueltos(paso_v, delta)
			global_position += paso_v
			_vel = _vel.lerp(Vector3.ZERO, delta * 2.0)
			if timer <= 0.0:
				vanish(16.0 + randf() * 6.0)
			_animate(delta, 1.0)
			return
		S.GHOST:
			_animate(delta, 0.0)
			return
	# puerta atrancada en el camino: la aporrea hasta romper los tablones
	var db := mansion.door_near(global_position, 1.45, true)
	if not db.is_empty() and float(db.get("barricada", 0.0)) > 0.0 and not db.open and state == S.WANDER:
		path = []  # paseando no se empeña: da media vuelta
		set_state(S.WANDER)
	elif not db.is_empty() and float(db.get("barricada", 0.0)) > 0.0 and not db.open and state in [S.CHASE, S.INVESTIGATE, S.SEARCH]:
		db.barricada = float(db.barricada) - delta
		_golpe_t -= delta
		if _golpe_t <= 0.0:
			_golpe_t = 0.75
			db.snd.stream = ZarekSonido.uno("golpe_madera")
			db.snd.play()
			if player.global_position.distance_to(global_position) < 12.0:
				player.shake(4.0)
			if es_damian:
				_cur_anim = ""
				play_anim("golpe", 1.3)
		if float(db.barricada) <= 0.0:
			mansion.desatrancar(db)
			mansion.set_door(db, true, true, global_position)
			db.snd.stream = ZarekSonido.uno("madera_rota" if ZarekSonido.hay("madera_rota") else "portazo")
			db.snd.play()
			player.shake(10.0)
		if not es_damian:
			_animate(delta, 0.0)
		return
	if _abrir_puerta(delta):
		return
	_move(delta)
	# atrapar
	if can_catch and not saliendo and state in [S.CHASE, S.INVESTIGATE, S.WANDER, S.SEARCH] and not player_hidden:
		var dd := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
		if dd < 1.05 and absf(player.global_position.y - global_position.y) < 1.2 and not _muro_entre():
			if state != S.CHASE and not sees_player:
				# si se tropieza contigo sin haberte visto, primero se sobresalta (rugido) y luego va a por ti:
				# te deja un instante para huir en vez de atraparte sin aviso
				_start_chase()
				_vel = Vector3.ZERO
				quieto = 0.7
				_gracia = 1.6
			elif _gracia <= 0.0:
				_intentar_atrapar()
	_creak_t -= delta
	if _creak_t <= 0.0:
		_creak_t = randf_range(5.0, 11.0)
		if es_damian and state != S.DORMANT:
			_creak_t = randf_range(4.0, 9.0) if state in [S.SEARCH, S.INVESTIGATE] else randf_range(7.0, 14.0)
			var que := "damian_gruñe"
			if state in [S.SEARCH, S.INVESTIGATE]:
				var r := randf()
				if r < 0.35 and ZarekSonido.hay("damian_voz"):
					que = "damian_voz"   # te habla mientras te busca
				elif r < 0.55 and ZarekSonido.hay("damian_olfatea"):
					que = "damian_olfatea"
				elif r < 0.7:
					que = "damian_risa" if ZarekSonido.hay("damian_risa") else "risa"
			_snd_one.stream = ZarekSonido.uno(que)
			_snd_one.volume_db = 2.0 if que == "damian_voz" else -2.0
		elif state != S.DORMANT and ZarekSonido.hay("madre_gime"):
			_snd_one.stream = ZarekSonido.uno("madre_gime" if randf() < 0.7 else "risa")
			_snd_one.volume_db = -3.0
		else:
			_snd_one.stream = ZarekSonido.uno("crujido")
		_snd_one.play()

var _golpe_t := 0.0

func _start_chase() -> void:
	last_seen = player.global_position
	lost_t = 0.0
	set_state(S.CHASE)
	_snd_one.stream = ZarekSonido.uno("damian_rugido" if es_damian else "grito")
	_snd_one.volume_db = 2.0 if es_damian else -6.0
	_snd_one.play()
	# te ha visto: golpe de sonido, la cámara tiembla y el corazón se dispara (no más de una vez cada 20 s)
	if _t_sting <= 0.0:
		_t_sting = 20.0
		emit_signal("te_vio")

## Un punto de tu misma planta a 5-14 m (una sala vecina o la tuya), para rondar sin ir directo a ti.
func _cerca_de_ti() -> Vector3:
	var pp := player.global_position
	var lv := mansion.level_of(pp.y + 0.3)
	for i in 12:
		var ang := randf() * TAU
		var r := randf_range(5.0, 14.0)
		var q := pp + Vector3(cos(ang) * r, 0, sin(ang) * r)
		var id := mansion.room_at(q + Vector3(0, 0.4, 0))
		if id >= 0 and mansion.level_of(float(mansion.rooms[id].y) + 0.3) == lv:
			return Vector3(q.x, float(mansion.rooms[id].y), q.z)
	return mansion.random_floor(Vector3(-9999, 0, -9999), 0.0, -1, lv)

## La luz solo frena a la madre (la quema). Damián es un hombre: la luz no le para, solo le ayuda a verte.
func _le_frena_la_luz() -> bool:
	return teme_luz or (not es_damian and aggro < 2)

## Camino que evita habitaciones iluminadas (solo si le teme a la luz).
func _safe_path(target: Vector3) -> Array[Vector3]:
	if _le_frena_la_luz() and mansion.is_lit(target):
		return [] as Array[Vector3]
	var p := mansion.path(global_position, target)
	if _le_frena_la_luz():
		for wp in p:
			if mansion.is_lit(wp):
				return [] as Array[Vector3]
	return p

## Puertas: nunca las atraviesa. Al llegar a una cerrada se para delante y la abre según lo que hace:
## rondando, gira el pomo y la empuja despacio; buscándote, la abre rápido; persiguiéndote, de una patada.
## Las cerradas con llave las abre con su llavero (es su casa). Solo pasa cuando la hoja ya está abierta.
var _puerta := {}
var _puerta_t := 0.0
var _puerta_fase := 0
var _puerta_modo := ""
func _puerta_delante() -> Dictionary:
	var dir := Vector3.ZERO
	if not path.is_empty():
		dir = (path[0] as Vector3) - global_position
	elif state == S.CHASE:
		dir = player.global_position - global_position
	dir.y = 0
	if dir.length() < 0.05 or not dir.is_finite():
		return {}
	dir = dir.normalized()
	for d in mansion.doors:
		if d.open and absf(float(d.ang)) > 1.0:
			continue
		var dp: Vector3 = d.pos
		if absf(dp.y - global_position.y) > 1.6:
			continue
		var to := Vector3(dp.x - global_position.x, 0, dp.z - global_position.z)
		var dist := to.length()
		if dist > 1.5 or dist < 0.05:
			continue
		if to.normalized().dot(dir) > 0.35:
			return d
	return {}

func _abrir_puerta(delta: float) -> bool:
	if _puerta.is_empty():
		if state in [S.DORMANT, S.FLEE, S.GHOST]:
			return false
		var d := _puerta_delante()
		if d.is_empty() or float(d.get("barricada", 0.0)) > 0.0:
			return false
		_puerta = d
		_puerta_fase = 0
		_puerta_t = 0.0
		if bool(d.locked):
			_puerta_modo = "llave"
		elif state == S.CHASE:
			_puerta_modo = "patada"
		elif state in [S.INVESTIGATE, S.SEARCH]:
			_puerta_modo = "rapido"
		else:
			_puerta_modo = "suave"
	var d := _puerta
	_puerta_t += delta
	# de cara a la puerta, quieto
	var dp: Vector3 = d.pos
	var hacia := Vector3(dp.x, global_position.y, dp.z)
	if hacia.distance_to(global_position) > 0.2:
		rotation.y = lerp_angle(rotation.y, atan2(-(hacia.x - global_position.x), -(hacia.z - global_position.z)), minf(1.0, delta * 8.0))
	if _puerta_fase == 0:
		var espera: float = {"llave": 1.5, "patada": 0.3, "rapido": 0.25, "suave": 0.7}[_puerta_modo]
		if _puerta_t == delta:
			d.snd.volume_db = 0.0
			match _puerta_modo:
				"llave":
					d.snd.stream = ZarekSonido.uno("llaves")
					d.snd.play()
				"patada":
					if es_damian:
						_cur_anim = ""
						play_anim("golpe", 1.6)
				"suave":
					d.snd.stream = ZarekSonido.uno("pomo")
					d.snd.play()
				"rapido":
					d.snd.stream = ZarekSonido.uno("pomo")
					d.snd.pitch_scale = 1.15
					d.snd.play()
		if _puerta_t >= espera:
			d.locked = false
			_puerta_fase = 1
			_puerta_t = 0.0
			var fuerte := _puerta_modo == "patada"
			mansion.set_door(d, true, fuerte, global_position)
			if _puerta_modo == "suave":
				# se abre sola, despacio, con su crujido
				d["rigidez"] = 3.2
				d["freno"] = 3.6
			elif _puerta_modo == "rapido":
				d["rigidez"] = 16.0
				d["freno"] = 6.0
			d.snd.pitch_scale = 1.0
			d.snd.stream = ZarekSonido.uno("portazo" if fuerte else "puerta_crujido")
			d.snd.volume_db = 4.0 if fuerte else -2.0
			d.snd.play()
			if fuerte and player.global_position.distance_to(global_position) < 14.0:
				player.shake(7.0)
			elif _puerta_modo == "rapido" and player.global_position.distance_to(global_position) < 10.0:
				player.shake(2.0)
	else:
		# pasa cuando la hoja ya está abierta (o si algo la frena demasiado rato)
		if absf(float(d.ang)) > 1.05 or _puerta_t > 2.5 or not d.open:
			_puerta = {}
			return false
	if not es_damian:
		_animate(delta, 0.0)
	elif _puerta_modo != "patada" or _puerta_fase == 1:
		play_anim("idle")
	# atrapar mientras abre (si te tiene justo al lado)
	if can_catch and state == S.CHASE and not player_hidden and _gracia <= 0.0:
		var dd := Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
		if dd < 1.05 and absf(player.global_position.y - global_position.y) < 1.2 and not _muro_entre():
			_intentar_atrapar()
	return true

## ¿Va a cruzar un paso especial (pasadizo, escalera de mano)? El final del paso está lejos en horizontal (el
## pasadizo de la biblioteca sale 18 m más allá, en el sótano): sin esto bajaba en diagonal atravesando el suelo.
func _es_paso(wp: Vector3) -> bool:
	var pt: Dictionary = mansion.portal_near(global_position, 2.2)
	return not pt.is_empty() and (pt.to as Vector3).distance_to(wp) < 2.0

func _move(delta: float) -> void:
	var moving := 0.0
	if not path.is_empty():
		var wp: Vector3 = path[0]
		var to := wp - global_position
		var flat := Vector3(to.x, 0, to.z)
		if flat.length() < 0.35 and absf(to.y) < 0.6:
			path.remove_at(0)
		elif absf(to.y) > 1.5 and (flat.length() < absf(to.y) or _es_paso(wp)):
			# un paso especial (escalera de mano, pozo, pasadizo): lo cruza entero, sin atravesar el suelo
			ZarekSonido.en(self, "crujido", global_position + Vector3(0, 1.0, 0), -6.0, 16.0, 0.6)
			global_position = wp
			path.remove_at(0)
		else:
			# movimiento a tirones cuando persigue (da más miedo)
			var k := 1.0
			if state == S.CHASE:
				_burst += delta * 3.2
				k = 0.55 + 0.9 * absf(sin(_burst))
			var step := to.normalized() * _speed * rapidez * k * delta
			if step.length() > to.length():
				step = to
			step = _paso_fisico(step)
			_apartar_sueltos(step, delta)
			global_position += step
			_dist_paso += step.length()
			if _snd_paso and _dist_paso > (1.05 if state == S.CHASE else 0.85):
				_dist_paso = 0.0
				_snd_paso.stream = ZarekSonido.uno("damian_paso" if es_damian else "paso_alfombra")
				_snd_paso.volume_db = (2.0 if state == S.CHASE else -2.0) if es_damian else (-4.0 if state == S.CHASE else -10.0)
				_snd_paso.pitch_scale = randf_range(0.92, 1.05)
				_snd_paso.play()
				if state == S.CHASE and randf() < 0.18 and es_damian:
					ZarekSonido.en(self, "damian_hacha", global_position + Vector3(0, 0.3, 0), -14.0, 18.0, 0.7)
			var yaw := atan2(-flat.x, -flat.z)
			rotation.y = lerp_angle(rotation.y, yaw, minf(1.0, delta * (9.0 if state == S.CHASE else 4.0)))
			moving = _speed * k
	elif state == S.CHASE:
		var to := player.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 8.0))
	_animate(delta, moving)

func _process(delta: float) -> void:
	_cara_process(delta)
	_farol_process(delta)
	if only_visual:
		_animate(delta, 0.0)

# ---------------- animación procedural ----------------
func _animate(delta: float, spd: float) -> void:
	if model != null:
		if state == S.GHOST and not only_visual and _cur_anim == "attack":
			return
		if es_damian and state == S.FLEE and timer > 1.0:
			play_anim("dolor")  # la bengala lo ciega: se tapa y retrocede
		elif state == S.CHASE or state == S.FLEE:
			play_anim("run", 1.0 if es_damian else 1.15)
		elif es_damian and state == S.SEARCH and spd < 0.6:
			play_anim("buscar")
		elif spd > 0.2:
			play_anim("walk", clampf(spd / 1.6, 0.7, 1.6))
		else:
			play_anim("idle")
		return
	if body == null:
		return
	_anim_t += delta * (1.0 + spd * 1.6)
	_twitch_t -= delta
	if _twitch_t <= 0.0:
		_twitch_t = randf_range(0.6, 2.4) if state != S.CHASE else randf_range(0.15, 0.6)
		_twitch = randf_range(-0.6, 0.6)
	var chase := state == S.CHASE
	var lean := 0.42 if chase else 0.08
	torso.rotation.x = lerpf(torso.rotation.x, -lean - (0.0 if spd < 0.1 else 0.06 * sin(_anim_t * 4.0)), delta * 6.0)
	torso.rotation.z = sin(_anim_t * 1.3) * 0.05
	head.rotation.z = lerpf(head.rotation.z, 0.42 + _twitch * (1.0 if chase else 0.5), delta * (18.0 if chase else 5.0))
	head.rotation.x = lerpf(head.rotation.x, 0.3 if chase else -0.25 + sin(_anim_t * 0.7) * 0.08, delta * 5.0)
	body.position.y = absf(sin(_anim_t * 3.0)) * 0.03 * minf(spd, 2.0)
	var reach := 1.25 if chase else 0.0
	arm_l.rotation.x = lerpf(arm_l.rotation.x, reach + sin(_anim_t * 3.0) * 0.25 * minf(spd, 1.0), delta * 7.0)
	arm_r.rotation.x = lerpf(arm_r.rotation.x, reach - sin(_anim_t * 3.0) * 0.25 * minf(spd, 1.0), delta * 7.0)
	arm_l.rotation.z = -0.08 + sin(_anim_t * 1.1) * 0.04
	arm_r.rotation.z = 0.08 - sin(_anim_t * 1.3) * 0.04
	fore_l.rotation.x = 0.25 if chase else 0.05
	fore_r.rotation.x = 0.25 if chase else 0.05
	for i in hair.size():
		hair[i].rotation.x = sin(_anim_t * 2.0 + i) * 0.04 - (0.15 if chase else 0.0)
	eye_mat.emission_energy_multiplier = 2.5 if chase else 0.6


## ¿Hay un muro entre él y Sofía a la altura del pecho? (por una gatera ella cabe y él no: no la alcanza a través)
func _muro_entre() -> bool:
	var a := global_position + Vector3(0, 1.5, 0)
	var b := player.global_position + Vector3(0, 1.5, 0)
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	q.exclude = [(player as CollisionObject3D).get_rid()]
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Damián es de carne: no atraviesa muros ni puertas. Antes de cada paso mira (a la altura del pecho y de los
## hombros) si delante hay un muro —entonces resbala a lo largo de él— o una puerta cerrada —entonces se para
## y la abre—. La navegación ya esquiva los muebles; esto es la red de seguridad.
var _puertas_por_cuerpo := {}
## Los pies siempre en el suelo: tras cada paso se busca el suelo de la navegación justo debajo y se baja (o sube un
## escalón) hasta él. Antes, al cruzar algunas puertas, se quedaba flotando medio metro metido en el marco.
var _t_muro := 0.0
func _al_suelo(delta: float) -> void:
	if not is_inside_tree():
		return
	var mapa := get_world_3d().navigation_map
	var cp := NavigationServer3D.map_get_closest_point(mapa, global_position + Vector3(0, 0.25, 0))
	if Vector2(cp.x - global_position.x, cp.z - global_position.z).length() > 0.6 or absf(cp.y - global_position.y) > 1.2:
		return
	global_position.y = lerpf(global_position.y, cp.y, minf(1.0, delta * 12.0))
	# si algo (una hoja de puerta al girar, un forcejeo) lo ha metido en un muro, vuelve al suelo andable más cercano
	_t_muro -= delta
	if _t_muro <= 0.0:
		_t_muro = 0.15
		var qp := PhysicsPointQueryParameters3D.new()
		qp.position = global_position + Vector3(0, 1.0, 0)
		qp.collision_mask = 1
		if not get_world_3d().direct_space_state.intersect_point(qp, 1).is_empty():
			var fuera := NavigationServer3D.map_get_closest_point(mapa, global_position)
			if Vector2(fuera.x - global_position.x, fuera.z - global_position.z).length() < 1.2 and absf(fuera.y - global_position.y) < 1.0:
				global_position = Vector3(fuera.x, global_position.y, fuera.z)
				repath = 0.0

## Las cosas sueltas del suelo (sillas, botellas, libros, cajas con física) no las atraviesa: las aparta de una
## patada al pasar (más fuerte persiguiendo), y suenan.
var _t_apartar := 0.0
var _q_apartar: PhysicsShapeQueryParameters3D
func _apartar_sueltos(step: Vector3, delta: float) -> void:
	_t_apartar -= delta
	var flat := Vector3(step.x, 0, step.z)
	if _t_apartar > 0.0 or flat.length() < 0.0005 or state in [S.GHOST, S.DORMANT] or not visible:
		return
	_t_apartar = 0.08
	if _q_apartar == null:
		_q_apartar = PhysicsShapeQueryParameters3D.new()
		# solo a ras de suelo (hasta la rodilla): lo que está encima de una mesa no lo toca al pasar (antes tiraba
		# las botellas de las mesas, se rompían y la madre se enfurecía por un ruido que no era de Sofía)
		var sh := CapsuleShape3D.new()
		sh.radius = 0.42
		sh.height = 0.84
		_q_apartar.shape = sh
		_q_apartar.collision_mask = 8
	var dir := flat.normalized()
	_q_apartar.transform = Transform3D(Basis(), global_position + Vector3(0, 0.42, 0) + dir * 0.25)
	for r in get_world_3d().direct_space_state.intersect_shape(_q_apartar, 6):
		var rb := r.collider as RigidBody3D
		if rb == null or rb.freeze or rb.mass > 60.0 or rb.global_position.y > global_position.y + 0.6:
			continue
		# lo que patea Damián suena, pero no cuenta como ruido de Sofía (ni la madre se enfurece ni él acude)
		rb.set_meta("pateado", Time.get_ticks_msec())
		var rel := rb.global_position - global_position
		rel.y = 0.0
		var lado := rel - dir * rel.dot(dir)
		var hacia := (dir + (lado.normalized() * 0.9 if lado.length() > 0.02 else dir.cross(Vector3.UP) * 0.6)).normalized()
		var v := 3.2 if state == S.CHASE else 1.8
		if rb.linear_velocity.dot(hacia) < v * 0.6:
			rb.sleeping = false
			rb.apply_central_impulse((hacia * v + Vector3(0, 0.6, 0)) * rb.mass * 0.6)

func _paso_fisico(step: Vector3) -> Vector3:
	var flat := Vector3(step.x, 0, step.z)
	var largo := flat.length()
	if largo < 0.0001 or state in [S.GHOST, S.DORMANT]:
		return step
	if _puertas_por_cuerpo.is_empty():
		for d in mansion.doors:
			var cs := d.shape as CollisionShape3D
			if cs and cs.get_parent():
				_puertas_por_cuerpo[cs.get_parent().get_instance_id()] = d
	var dir := flat / largo
	var lado := Vector3(-dir.z, 0, dir.x) * 0.26
	var space := get_world_3d().direct_space_state
	var excl: Array[RID] = []
	if player is CollisionObject3D:
		excl.append((player as CollisionObject3D).get_rid())
	# (y a 45 cm, para lo bajo: cajas, sacos, mesitas, que antes atravesaba si se salía un poco del camino)
	var desvio := Vector3.ZERO
	for alto in [1.5, 0.95, 0.45]:
		for off in [Vector3.ZERO, lado, -lado]:
			var a: Vector3 = global_position + Vector3(0, alto, 0) + off
			var q := PhysicsRayQueryParameters3D.create(a, a + dir * (largo + 0.32), 3)
			q.exclude = excl
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				continue
			var col: Object = hit.collider
			if col and _puertas_por_cuerpo.has(col.get_instance_id()) and not bool(_puertas_por_cuerpo[col.get_instance_id()].open):
				var d: Dictionary = _puertas_por_cuerpo[col.get_instance_id()]
				if _puerta.is_empty() and float(d.get("barricada", 0.0)) <= 0.0:
					_puerta = d
					_puerta_fase = 0
					_puerta_t = 0.0
					_puerta_modo = "llave" if bool(d.locked) else ("patada" if state == S.CHASE else ("rapido" if state in [S.INVESTIGATE, S.SEARCH] else "suave"))
				return Vector3.ZERO
			if col and _puertas_por_cuerpo.has(col.get_instance_id()):
				# hoja de una puerta abierta en medio: la rodea por su canto libre (no la atraviesa)
				var dab: Dictionary = _puertas_por_cuerpo[col.get_instance_id()]
				var piv := dab.pivot as Node3D
				var eje: Vector3 = piv.global_transform.basis.x
				eje.y = 0.0
				eje = eje.normalized()
				var canto: Vector3 = piv.global_position + eje * float(dab.gap)
				var hacia := eje * signf((canto - global_position).dot(eje))
				var desl := flat - (hit.normal as Vector3) * flat.dot(hit.normal)
				desl.y = 0.0
				if desl.length() < largo * 0.5:
					desl = hacia * largo
				return Vector3(desl.x, step.y, desl.z)
			if alto < 1.0 and (col is RigidBody3D):
				continue  # cosas sueltas por el suelo: las aparta al pasar
			# muro: resbala a lo largo
			var n: Vector3 = hit.normal
			n.y = 0
			if n.length() < 0.1:
				continue
			n = n.normalized()
			if off != Vector3.ZERO:
				# solo roza con un costado (el canto del marco de una puerta, la esquina de un mueble): se aparta hacia
				# el otro lado en vez de pararse. Antes, si la ruta giraba justo antes de una puerta, se quedaba clavado
				# contra el marco para siempre (el deslizamiento salía casi nulo y volvía a pedir la misma ruta).
				desvio -= off.normalized()
				continue
			var desliz := flat - n * flat.dot(n)
			if desliz.length() < largo * 0.25:
				if desliz.length() < largo * 0.03:
					repath = 0.0
					return Vector3.ZERO
				# casi de frente contra la pared: resbala igual hacia el lado bueno, más deprisa
				desliz = desliz.normalized() * largo * 0.6
			return Vector3(desliz.x, step.y, desliz.z)
	if desvio != Vector3.ZERO:
		var s2 := (dir * 0.55 + desvio.normalized() * 0.6).normalized() * largo
		# (sin meterse en otra cosa por el otro lado)
		for alto2 in [1.5, 0.95, 0.45]:
			var a2: Vector3 = global_position + Vector3(0, alto2, 0)
			var q2 := PhysicsRayQueryParameters3D.create(a2, a2 + s2.normalized() * (largo + 0.32), 3)
			q2.exclude = excl
			var h2 := space.intersect_ray(q2)
			if not h2.is_empty() and not (alto2 < 1.0 and h2.collider is RigidBody3D):
				return step * 0.3
		return Vector3(s2.x, step.y, s2.z)
	return step
