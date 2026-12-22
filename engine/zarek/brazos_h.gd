class_name ZarekBrazosH
extends Node
## Los brazos de Sofía con animaciones hechas por un animador: «FPS Tomahawk Animation» de ImageParSeconde (CC-BY,
## Sketchfab/Objaverse) en `modelos/brazos_hacha.glb`. Las mismas manos para todo:
## - IZQUIERDA: la linterna. El brazo hace siempre el reposo del animador (respira y se mece) y `ZarekManoCierra` cierra
##   los dedos con el agarre que el animador hizo para el hacha (reflejado) y lleva la linterna donde iría el mango.
## - DERECHA: el arma, con las animaciones del hacha (reposo, andar, correr y dos golpes). Las demás armas de una mano
##   (cuchillo, martillo, atizador, barra) van en el mismo puño, con su mango donde estaba el del hacha.
##   Sin arma, el brazo derecho no se ve.
## Misma interfaz que ZarekBrazos (juego.gd y defensa.gd la usan igual).

const DOS_MANOS := {}
## la linterna enganchada al pecho mientras las dos manos van en la escopeta (respecto a los ojos)
const PECHO := Vector3(-0.1, -0.4, -0.15)
## con la escopeta el brazo derecho va al centro: la culata junto al hombro y el cañón al frente, abajo en el centro
const DESP_ESCOPETA := Vector3(-0.3, 0.08, 0.14)   # (la escopeta tendrá sus animaciones en estos mismos brazos más adelante)
## dónde van los ojos en el modelo (unidades del modelo; probado en fotos con la cámara del juego)
const OJO := Vector3(0, 1.42, -0.45)
## la mano izquierda se mueve un poco hacia dentro y arriba para que la linterna se vea (sin cambiar la forma del brazo)
var COLA_LINTERNA := _vec_env("COLA_LINTERNA", Vector3(-0.22, -0.16, -0.47))   # dónde se ve la cola de la linterna
var _corr_l := Vector3.ZERO
var HOMBRO_L := _vec_env("HOMBRO_L", Vector3(-0.2, -0.24, 0.0))
var PALMA_LINTERNA := _vec_env("PALMA_LINTERNA", Vector3(-0.24, 0.02, -0.59))   # (la palma de la guía; la linterna queda ~18 cm más abajo)
const DESP_IZQ0 := Vector3(0.3, 0.22, 0.05)
var DESP_IZQ := _vec_env("DESP_IZQ", DESP_IZQ0)
static func _vec_env(nombre: String, defecto: Vector3) -> Vector3:
	var t := OS.get_environment(nombre).split(",", false)
	return Vector3(float(t[0]), float(t[1]), float(t[2])) if t.size() == 3 else defecto
## el brazo derecho, algo más arriba y hacia dentro: en el móvil, abajo a la derecha están los botones
const DESP_DCHA := Vector3(-0.22, 0.16, 0.0)
## escala del modelo (medida: así la mano mide 19 cm como una de verdad; la vista no cambia, se escala desde los ojos)
const ESCALA := 0.4655
## el mango del hacha a la altura del puño, en unidades del hueso del hacha (medido: el hacha va de z −20,9 a 34,6)
const MANGO_HACHA := Vector3(-4.0, 0.5, -3.8)
## cada arma: qué parte del largo (desde el extremo del mango) queda en el puño, y si va del revés
const AGARRE := {"cuchillo": {"agarre": 0.18}, "martillo": {"agarre": 0.2, "invertir": true}, "atizador": {"agarre": 0.12},
	"palanca": {"agarre": 0.12}, "escopeta": {"agarre": 0.3}, "hacha": {"agarre": 0.14}, "machete": {"agarre": 0.12, "invertir": true}}
const ANIM := {"reposo": "Tomahawk_IDLE", "andar": "Tomahawk_WALK", "correr": "Tomahawk_RUN",
	"golpe": "Tomahawk_ATK1(hit)", "golpe2": "Tomahawk_ATK2(hit)"}

var j: Node
var raiz: Node3D          # en la cámara: el origen son los ojos
var modelo: Node3D
var skel: Skeleton3D
var ap: AnimationPlayer   # todo menos el brazo izquierdo
var ap_izq: AnimationPlayer   # el brazo izquierdo: siempre el reposo
var mano_l: ZarekManoCierra
var mano_r: ZarekManoCierra
var _escopeta: Node3D
var _retroceso := 0.0
var linterna: Node3D      # el modelo de la linterna (en la mano)
var _hacha: MeshInstance3D
var _oculta_r: ZarekOcultaBrazo
var _arma_nodo: Node3D
var _arma_tipo := ""
var _una_vez := ""
var _golpe_n := 0
var _dos := ""
var _escopeta_t := 0.0
var ik = null             # sin cinemática inversa: juego.gd usa el gesto de siempre para coger
var agarrando := false
var pegada := false
var _recoge := 0.0
var _lente := Vector3(-0.2, -0.15, -0.45)
var _t := 0.0
var _escala := 1.0

static func crear(juego: Node, _padre: Node3D) -> ZarekBrazosH:
	if not ResourceLoader.exists("res://zarek/modelos/brazos_hacha.glb"):
		return null
	var b := ZarekBrazosH.new()
	b.j = juego
	juego.add_child(b)
	b._montar(juego.player.camera)
	return b

func _montar(cam: Camera3D) -> void:
	raiz = Node3D.new()
	cam.add_child(raiz)
	# el esqueleto y las animaciones, del original del animador (el exportador de Blender estropeaba el brazo
	# derecho); la malla de los brazos (más polígonos y manga de chaqueta) de brazos_hacha.glb
	modelo = (load("res://zarek/modelos/brazos_hacha_anim.glb") as PackedScene).instantiate()
	var reales := OS.get_environment("BRAZOS_HACHA") == "" and ResourceLoader.exists("res://zarek/modelos/brazos_reales.glb")
	if not reales and OS.get_environment("BRAZOS_ORIGINAL") == "":
		_cambiar_malla(modelo, (load("res://zarek/modelos/brazos_hacha.glb") as PackedScene).instantiate())
	raiz.add_child(modelo)
	modelo.rotation.y = PI
	modelo.position = -(Basis(Vector3.UP, PI) * OJO)
	for g in modelo.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.layers = 1 << 19
		gi.extra_cull_margin = 16384.0
		if gi is MeshInstance3D and (gi as MeshInstance3D).skin != null:
			(gi as MeshInstance3D).custom_aabb = AABB(Vector3.ONE * -100000.0, Vector3.ONE * 200000.0)
	skel = modelo.find_children("*", "Skeleton3D", true, false)[0]
	# brazos realistas (chaqueta y guantes): siguen a estos (que quedan invisibles salvo el hacha)
	if reales:
		_montar_reales()
	# piel y manga algo más oscuras y mates: con la luz de la casa salían blancas, como de plástico
	for mi in modelo.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as StandardMaterial3D
			if mat:
				mat = mat.duplicate()
				mat.albedo_color = mat.albedo_color * Color(0.72, 0.66, 0.62)
				mat.roughness = maxf(mat.roughness, 0.75)
				mat.metallic_specular = 0.25
				m.set_surface_override_material(i, mat)
	# el hacha: la malla con piel que va al hueso del hacha
	for mi in modelo.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "Object_10":
			_hacha = mi
	# animaciones: el brazo izquierdo aparte (siempre el reposo)
	var ap0: AnimationPlayer = modelo.find_children("*", "AnimationPlayer", true, false)[0]
	ap = ap0
	var lib := ap.get_animation_library("")
	var lib_izq := AnimationLibrary.new()
	for nombre in lib.get_animation_list():
		var an: Animation = lib.get_animation(nombre)
		var izq := an.duplicate(true) as Animation
		if OS.get_environment("SIN_SEPARAR") != "":
			continue
		for t in range(an.get_track_count() - 1, -1, -1):
			var es_izq := _es_izq(String(an.track_get_path(t)))
			if es_izq:
				an.remove_track(t)
			else:
				izq.remove_track(t)
		if nombre == ANIM.reposo:
			izq.loop_mode = Animation.LOOP_LINEAR
			lib_izq.add_animation("izq", izq)
		if nombre in [ANIM.reposo, ANIM.andar, ANIM.correr]:
			an.loop_mode = Animation.LOOP_LINEAR
	ap_izq = AnimationPlayer.new()
	ap0.get_parent().add_child(ap_izq)
	ap_izq.root_node = ap0.root_node
	ap_izq.add_animation_library("", lib_izq)
	ap_izq.play("izq")
	ap.play(ANIM.reposo)
	ap.animation_finished.connect(func(_n): _una_vez = "")
	# la mano de la linterna
	mano_l = ZarekManoCierra.new()
	mano_l.cam = cam
	mano_l.copiar_dedos = 2
	if ResourceLoader.exists("res://zarek/modelos/brazos_reales.glb") and OS.get_environment("BRAZOS_HACHA") == "":
		var ec := OS.get_environment("EXTRA").split(",") if OS.get_environment("EXTRA") != "" else PackedStringArray(["0.35", "0.45", "0.3"])
		mano_l.extra_cierre = Vector3(float(ec[0]), float(ec[1]), float(ec[2]))
		mano_l.extra_pulgar = Vector3(0.0, 0.1, 0.1)
	mano_l.como_el_hacha = true
	mano_l.eje_local = Vector3(0, 0, 1)
	mano_l.dedos_hacia = Vector3(0.1, -1, 0.15)
	mano_l.desplazar = DESP_IZQ
	skel.add_child(mano_l)
	if retarget:
		# agarre medido: el mango de la linterna contra la palma de los brazos reales y los dedos hasta tocarlo
		_mango_l = ZarekMango.crear((load("res://zarek/objetos/linterna_retro.glb") as PackedScene).instantiate(), 0.3, false, 0.24)
		linterna = _mango_l.nodo
		raiz.add_child(linterna)
		_capa(linterna)
		# la linterna apunta al frente (un poco hacia el centro de la pantalla)
		retarget.agarre["L"] = {"mango": _mango_l, "max_cruce": 90.0, "ref": ZarekBrazosH.ref(OS.get_environment("REF_L") if OS.get_environment("REF_L") != "" else "ak", "L"), "invertir_ref": OS.get_environment("REF_L") in ["", "ak"], "eje": func() -> Basis:
			var cb := cam.global_basis
			var x := (cb * Vector3(0.12, 0.04, -1.0)).normalized()
			return Basis(x, cb.y, x.cross(cb.y))}
	else:
		linterna = _modelo_linterna()
		raiz.add_child(linterna)
		mano_l.llevando = linterna
	# la mano derecha apuntando la escopeta (solo mientras la saca)
	mano_r = ZarekManoCierra.new()
	mano_r.lado = "R"
	mano_r.cam = cam
	mano_r.modo_arma = true
	mano_r.peso = 0.0
	mano_r.eje = Vector3(0.0, 0.02, -1.0)
	mano_r.dedos_hacia = Vector3(1, 0, 0)
	skel.add_child(mano_r)
	# sin arma, el brazo derecho no se ve
	_oculta_r = ZarekOcultaBrazo.new()
	_oculta_r.cam = cam
	skel.add_child(_oculta_r)
	_oculta_r.oculto = true
	_hacha.visible = false
	if retarget:
		skel.add_child(retarget)   # el último: copia la pose final de la guía

var _mango_l: ZarekMango
var _mango_r: ZarekMango
func _capa(n: Node3D) -> void:
	for g in n.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).layers = 1 << 19
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(g as GeometryInstance3D).extra_cull_margin = 16384.0
var reales_modelo: Node3D
var reales_skel: Skeleton3D
var retarget: ZarekRetarget
func _montar_reales() -> void:
	reales_modelo = (load("res://zarek/modelos/brazos_reales.glb") as PackedScene).instantiate()
	raiz.add_child(reales_modelo)
	reales_modelo.rotation.y = PI
	reales_skel = reales_modelo.find_children("*", "Skeleton3D", true, false)[0]
	for g in reales_modelo.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.layers = 1 << 19
		gi.extra_cull_margin = 16384.0
		if gi is MeshInstance3D and (gi as MeshInstance3D).skin != null:
			(gi as MeshInstance3D).custom_aabb = AABB(Vector3.ONE * -100000.0, Vector3.ONE * 200000.0)
	# la malla de los brazos de la guía no se ve (el hacha sí)
	for mi in skel.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "Object_8" or mi.name == "BrazosManga":
			(mi as MeshInstance3D).visible = OS.get_environment("VER_GUIA") != ""
	# del mismo tamaño de mano: muñeca → nudillo del medio igual en los dos
	var lg := _largo_mano(skel, "Hand_L", "Middle_Proximal_L")
	var lr := _largo_mano(reales_skel, "L_wrist", "L_middle1")
	if lr > 0.0:
		reales_modelo.scale = Vector3.ONE * (lg / lr)
	print_verbose("brazos reales: escala ", lg / maxf(lr, 0.0001))
	if OS.get_environment("VER_ESCALA") != "":
		print("ESCALA_REALES ", lg, " ", lr, " ", lg / maxf(lr, 0.0001))
	retarget = ZarekRetarget.new()
	retarget.destino = reales_skel

static func _largo_mano(sk: Skeleton3D, a: String, b: String) -> float:
	var ia := -1
	var ib := -1
	for i in sk.get_bone_count():
		var n := sk.get_bone_name(i)
		if n.ends_with("scaleCompensation"):
			continue
		if n.begins_with(a + "_"): ia = i
		if n.begins_with(b + "_"): ib = i
	if ia < 0 or ib < 0:
		return 0.0
	# (respecto a la raíz de los brazos, subiendo por los padres: global_transform no vale si aún no está en el árbol)
	var t := Transform3D.IDENTITY
	var n3: Node = sk
	while n3 is Node3D and not (n3.get_parent() is Camera3D) and n3.get_parent() != null:
		t = (n3 as Node3D).transform * t
		n3 = n3.get_parent()
	return ((t * sk.get_bone_global_rest(ib).origin) - (t * sk.get_bone_global_rest(ia).origin)).length()

static func _es_izq(ruta: String) -> bool:
	var h := ruta.get_slice(":", 1)
	return h.contains("_L_")

func _modelo_linterna() -> Node3D:
	var lin: Node3D = (load("res://zarek/objetos/linterna_retro.glb") as PackedScene).instantiate()
	var caja := AABB()
	var pri := true
	for mi in lin.find_children("*", "MeshInstance3D", true, false):
		var b := ZarekDefensa._transform_rel(lin, mi as MeshInstance3D) * (mi as MeshInstance3D).get_aabb()
		caja = b if pri else caja.merge(b)
		pri = false
	var q := Quaternion(caja.get_longest_axis().normalized(), Vector3.RIGHT)
	lin.quaternion = q
	lin.position = -(q * caja.get_center())
	var esc := Node3D.new()
	esc.add_child(lin)
	esc.scale = Vector3.ONE * (0.25 / maxf(0.001, caja.get_longest_axis_size()))
	var hold := Node3D.new()
	hold.add_child(esc)
	for g in hold.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).layers = 1 << 19
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hold.set_meta("largo", 0.25)
	return hold

## dónde está el cristal de la linterna respecto a los ojos (para poner ahí la luz)
func lente() -> Vector3:
	return _lente

func ocupada() -> bool:
	return _una_vez != ""

func accion(nombre: String, velocidad := 1.0) -> void:
	if nombre == "escopeta_disparo":
		_retroceso = 1.0
		return
	if not nombre.begins_with("golpe") or _arma_tipo == "" or _escopeta_t > 0.0:
		return   # empujar, cajón…: sin animación de animador todavía (la mano derecha no se ve sin arma)
	_golpe_n += 1
	var a: String = ANIM.golpe2 if _golpe_n % 2 == 0 else ANIM.golpe
	_una_vez = a
	ap.play(a, 0.08, velocidad * 1.15)

func golpeada() -> void:
	pass

## Saca la escopeta un rato (para disparar): la derecha en la empuñadura, la izquierda bajo el cañón y la linterna al
## pecho. Al acabar vuelve el arma que llevaba.
func sacar_escopeta(seg: float) -> void:
	_escopeta_t = maxf(_escopeta_t, seg)
	if retarget:
		# con los brazos de verdad: la escopeta va fija delante (abajo a la derecha, apuntando al frente) y las dos
		# manos van a ella con el mismo agarre que las demás armas (derecha en la garganta de la culata, izquierda
		# en el guardamanos). La linterna, al pecho.
		if _esc_mg == null:
			var df := ZarekDefensa.new()
			var mod := df._modelo_arma("escopeta")
			df.free()
			_esc_mg = ZarekMango.crear(mod, ESC_EMPU.x, false, 0.0, false)
			raiz.add_child(_esc_mg.nodo)
			for gi in _esc_mg.nodo.find_children("*", "GeometryInstance3D", true, false):
				(gi as GeometryInstance3D).layers = 1 << 19
				(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				(gi as GeometryInstance3D).extra_cull_margin = 16384.0
		_esc_mg.nodo.visible = true
		if _arma_nodo:
			_arma_nodo.visible = false
		_hacha.visible = false
		return
	if _escopeta == null:
		var df := ZarekDefensa.new()
		var mod := df._modelo_arma("escopeta")
		df.free()
		_escopeta = _colocar_en_puno(mod, "escopeta")
	_escopeta.visible = true
	if _arma_nodo:
		_arma_nodo.visible = false
	_hacha.visible = false

# escopeta con los brazos de verdad: fracción del largo (desde la culata) y altura del centro del mango en el modelo
# (Remington 870 de madera: medida con tests/perfil_arma.tscn y vista de lado)
const ESC_EMPU := Vector3(0.235, 0.135, 0.022)   # garganta de la culata, detrás del guardamonte (x = fracción, y = altura, z = radio)
const ESC_GUARDA := Vector3(0.635, 0.17, 0.024)  # la corredera de madera bajo el cañón
var ESC_CULATA := _vec_env("ESC_CULATA", Vector3(0.2, -0.22, -0.05))    # la culata, en la cámara
var ESC_APUNTA := _vec_env("ESC_APUNTA", Vector3(-0.07, 0.06, -1.0))    # hacia dónde apunta (al centro de la pantalla)
var _esc_mg: ZarekMango
# agarres de animador (tests/agarre_ref_dump.tscn): una_mano (cuchillo), escopeta, ak
static var REF := {}
static func ref(nombre: String, lado: String) -> Dictionary:
	if REF.is_empty():
		var t := FileAccess.get_file_as_string("res://zarek/modelos/agarres_ref.json")
		var d = JSON.parse_string(t) if t != "" else null
		REF = d if d is Dictionary else {"_": 1}
	return (REF.get(nombre, {}) as Dictionary).get(lado, {})
var ESC_CRUCE := float(OS.get_environment("ESC_CRUCE")) if OS.get_environment("ESC_CRUCE") != "" else 35.0

func _tick_escopeta(cam: Camera3D, con: bool) -> void:
	if not con:
		if _esc_mg.nodo.visible:
			_esc_mg.nodo.visible = false
			retarget.mano_obj.erase("L")
			retarget.mano_obj.erase("R")
			retarget.hombro_w.erase("R")
			if _arma_nodo:
				_arma_nodo.visible = true
			_hacha.visible = _arma_tipo == "hacha"
		return
	var ct := cam.global_transform
	var x := (ct.basis * ESC_APUNTA).normalized()
	var y := ct.basis.y
	y = (y - x * y.dot(x)).normalized()
	var B := Basis(x, y, x.cross(y))
	var mg := _esc_mg
	var culata: Vector3 = ct * (ESC_CULATA + raiz.position)
	mg.nodo.global_transform = Transform3D(B, culata - B * Vector3(mg.x0, ESC_EMPU.y, 0.0))
	var pt := func(v: Vector3) -> Vector3: return mg.nodo.global_transform * Vector3(mg.x0 + mg.largo * v.x, v.y, 0.0)
	var z := B.z   # a la derecha
	# como los tiradores: la de atrás «dando la mano» a la garganta de la culata (palma en el costado, no por encima;
	# el índice en el gatillo y el pulgar rodeándola) y la de delante con el guardamanos en diagonal por la palma y
	# el índice estirado a lo largo, señalando
	retarget.mano_obj["R"] = {"punto": pt.call(ESC_EMPU), "eje": x, "arriba": (z * 0.95 - y * 0.3).normalized(), "radio": ESC_EMPU.z, "codo": ct.basis * Vector3(0.6, -0.8, 0.1), "indice": "gatillo", "holgura": 0.012, "ref": ZarekBrazosH.ref("escopeta", "R")}
	retarget.mano_obj["L"] = {"punto": pt.call(ESC_GUARDA), "eje": x, "arriba": (-y * 0.8 - z * 0.6).normalized(), "radio": ESC_GUARDA.z, "codo": ct.basis * Vector3(-0.3, -1.0, 0.1), "indice": "recto", "cruce": ESC_CRUCE, "ref": ZarekBrazosH.ref("escopeta", "L")}
	retarget.hombro_w["R"] = ct * (Vector3(0.2, -0.24, 0.0) + raiz.position)
	# (el izquierdo más afuera: el brazo cruza desde la izquierda hasta la corredera, sin tapar el centro)
	retarget.hombro_w["L"] = ct * (Vector3(-0.27, -0.27, 0.04) + raiz.position)

func _colocar_en_puno(mod: Node3D, tipo: String) -> Node3D:
	var at := BoneAttachment3D.new()
	at.bone_name = _hueso("Tomahawk_Bone")
	skel.add_child(at)
	var comp := Node3D.new()
	at.add_child(comp)
	var ori: Node3D = ZarekDefensa._orientado(mod, Vector3(0, 0, -1) if bool(AGARRE.get(tipo, {}).get("invertir", false)) else Vector3(0, 0, 1))
	var largo := 0.3
	var caja := AABB()
	var pri := true
	for mi in ori.find_children("*", "MeshInstance3D", true, false):
		var bb := ZarekDefensa._transform_rel(ori, mi as MeshInstance3D) * (mi as MeshInstance3D).get_aabb()
		caja = bb if pri else caja.merge(bb)
		pri = false
	if not pri:
		largo = caja.size.z
	comp.add_child(ori)
	ori.set_meta("desp", largo * (0.5 - float(AGARRE.get(tipo, {}).get("agarre", 0.2))))
	ori.set_meta("largo", largo)
	for g in ori.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).layers = 1 << 19
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(g as GeometryInstance3D).extra_cull_margin = 16384.0
	return at

func _ajustar_en_puno(at: Node3D) -> void:
	var comp: Node3D = at.get_child(0)
	var s := at.global_transform.basis.get_scale().x
	comp.scale = Vector3.ONE / maxf(0.00001, s)
	var ori: Node3D = comp.get_child(0)
	ori.position = MANGO_HACHA * s + Vector3(0, 0, float(ori.get_meta("desp")))

func agarrar(obj: Node3D, al_final: Callable = Callable(), _prisa := false) -> void:
	if obj and is_instance_valid(obj):
		obj.visible = false
	if al_final.is_valid():
		al_final.call()

## El arma en el puño derecho: el hacha es la suya; las demás van con su mango donde estaba el del hacha.
func poner_arma(tipo: String, mod: Node3D) -> void:
	if _arma_nodo:
		_arma_nodo.queue_free()
		_arma_nodo = null
	_arma_tipo = tipo
	_oculta_r.oculto = tipo == ""
	if retarget:
		_hacha.visible = false
		if _mango_r and is_instance_valid(_mango_r.nodo):
			_mango_r.nodo.queue_free()
		_mango_r = null
		retarget.agarre["R"] = {}
		if tipo == "":
			if mod:
				mod.queue_free()
			return
		if mod == null:
			mod = (load("res://zarek/objetos/w_%s.glb" % tipo) as PackedScene).instantiate() if ResourceLoader.exists("res://zarek/objetos/w_%s.glb" % tipo) else null
		if mod == null:
			return
		var ag: Dictionary = AGARRE.get(tipo, {})
		_mango_r = ZarekMango.crear(mod, float(ag.get("agarre", 0.2)), bool(ag.get("invertir", false)), 0.0, tipo == "hacha")
		raiz.add_child(_mango_r.nodo)
		_capa(_mango_r.nodo)
		var ib := skel.find_bone(_hueso("Tomahawk_Bone"))
		retarget.agarre["R"] = {"mango": _mango_r, "ref": ZarekBrazosH.ref(OS.get_environment("REF_R") if OS.get_environment("REF_R") != "" else "una_mano", "R"), "eje": func() -> Basis:
			var bb := (skel.global_transform * skel.get_bone_global_pose(ib)).basis.orthonormalized()
			# el hueso del hacha: z hacia la cabeza, x hacia el filo
			return Basis(bb.z, bb.x, bb.z.cross(bb.x))}
		_arma_nodo = _mango_r.nodo
		return
	_hacha.visible = tipo == "hacha"
	if tipo == "" or tipo == "hacha" or mod == null:
		if mod:
			mod.queue_free()
		return
	var at := _colocar_en_puno(mod, tipo)
	_arma_nodo = at

func _hueso(base: String) -> String:
	for i in skel.get_bone_count():
		var n := skel.get_bone_name(i)
		if n.begins_with(base) and not n.ends_with("scaleCompensation"):
			return n
	return base

func tick(delta: float) -> void:
	if ap == null:
		return
	_t += delta
	var p = j.player
	var mov: float = clampf(p.moving, 0.0, 1.0) if "moving" in p else 0.0
	var corre: bool = p.running and mov > 0.5
	# escala: la mano mide lo que mide una mano de verdad (la vista no cambia: se escala desde los ojos)
	_escala = ESCALA
	raiz.scale = Vector3.ONE * _escala
	mano_l.desplazar = DESP_IZQ * _escala
	_oculta_r.desplazar = DESP_DCHA * _escala if _escopeta_t <= 0.0 else Vector3.ZERO
	mano_r.desplazar = DESP_ESCOPETA
	_recoge = move_toward(_recoge, 1.0 if pegada else 0.0, delta * 5.0)
	var rk := _recoge * _recoge * (3.0 - 2.0 * _recoge)
	# balanceo al andar (el brazo izquierdo hace el reposo; todo el conjunto se mece con el paso)
	var paso := _t * (11.0 if corre else 7.0)
	var bob := Vector3(cos(paso * 0.5) * 0.012, -absf(sin(paso * 0.5)) * 0.016, 0.0) * mov * (2.0 if corre else 1.0)
	raiz.position = bob + Vector3(0.05, -0.3, 0.02) * rk   # recogida: baja (no hacia los ojos, que la manga tapaba media pantalla)
	# la luz sale del cristal de la linterna
	var cam: Camera3D = p.camera
	var la := linterna.global_transform
	var cristal := la * _mango_l.lente if _mango_l else la.origin + la.basis.x.normalized() * float(linterna.get_meta("largo")) * 0.5 * _escala
	_lente = cam.global_transform.affine_inverse() * cristal
	# arma de la derecha
	if _arma_nodo and _mango_r == null:
		_ajustar_en_puno(_arma_nodo)
	# la escopeta
	var con_escopeta := _escopeta_t > 0.0
	if _esc_mg:
		_tick_escopeta(cam, con_escopeta)
		if con_escopeta:
			_escopeta_t -= delta
	if con_escopeta and _esc_mg == null:
		_escopeta_t -= delta
		_ajustar_en_puno(_escopeta)
	elif _escopeta and _escopeta.visible:
		_escopeta.visible = false
		if _arma_nodo:
			_arma_nodo.visible = true
		_hacha.visible = _arma_tipo == "hacha"
	mano_r.peso = move_toward(mano_r.peso, 1.0 if con_escopeta else 0.0, delta * 6.0)
	_oculta_r.oculto = _arma_tipo == "" and not con_escopeta
	if con_escopeta and _esc_mg:
		mano_l.llevando = null
		linterna.visible = false
		_lente = PECHO
	elif con_escopeta:
		# la mano izquierda bajo el cañón (la linterna, al pecho)
		var ori: Node3D = _escopeta.get_child(0).get_child(0)
		var eje_z: Vector3 = _escopeta.global_transform.basis.z.normalized()
		var empu: Vector3 = ori.global_position - eje_z * float(ori.get_meta("desp"))
		mano_l.palma_a = empu + eje_z * float(ori.get_meta("largo")) * 0.42 - cam.global_basis.y * 0.035
		mano_l.llevando = null
		linterna.visible = false
		_lente = PECHO
	else:
		# la palma de la linterna en un sitio fijo delante de los ojos (abajo a la izquierda, como en los juegos
		# grandes): el hombro se ajusta para llegar; así se ve la mano y la linterna, no la manga
		# (con una corrección que se ajusta sola mirando dónde ha quedado de verdad la cola de la linterna)
		if _mango_l:
			var cola_real: Vector3 = cam.global_transform.affine_inverse() * (linterna.global_transform * Vector3(_mango_l.x0, 0, 0))
			_corr_l += (COLA_LINTERNA + raiz.position - cola_real) * minf(1.0, delta * 6.0)
			_corr_l = _corr_l.limit_length(0.25)
		mano_l.palma_a = cam.global_transform * (PALMA_LINTERNA + raiz.position + _corr_l) if _mango_l else Vector3.INF
		if retarget:
			# hombro izquierdo donde estaría el de verdad y el codo hacia abajo y afuera: la manga no tapa la vista
			retarget.hombro_w["L"] = cam.global_transform * (HOMBRO_L + raiz.position)
			retarget.codo_w["L"] = cam.global_basis * Vector3(-0.55, -0.8, 0.1)
		mano_l.llevando = linterna if _mango_l == null else null
		linterna.visible = true
	# retroceso del disparo
	_retroceso = move_toward(_retroceso, 0.0, delta * 3.0)
	var rr := sin(minf(1.0, _retroceso) * PI * 0.5) * _retroceso
	raiz.position += Vector3(0, 0.03, 0.09) * rr
	raiz.rotation.x = 0.2 * rr
	if _una_vez != "":
		return
	# al andar y correr, el reposo con el balanceo del paso (las animaciones de andar del hacha lo cruzan delante)
	var a: String = ANIM.reposo
	if ap.current_animation != a:
		ap.play(a, 0.25)

## Pone la malla de los brazos de `nuevo` en el esqueleto de `orig` (la piel se ata por nombre de hueso).
func _cambiar_malla(orig: Node3D, nuevo: Node3D) -> void:
	var sk_o: Skeleton3D = orig.find_children("*", "Skeleton3D", true, false)[0]
	var sk_n: Skeleton3D = nuevo.find_children("*", "Skeleton3D", true, false)[0]
	var viejo: MeshInstance3D = null
	var nueva: MeshInstance3D = null
	for mi in sk_o.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "Object_8":
			viejo = mi
	var mayor := 0
	for mi in sk_n.find_children("*", "MeshInstance3D", true, false):
		var v := (mi as MeshInstance3D).mesh.get_surface_count()
		if v >= 2 and v > mayor:
			mayor = v
			nueva = mi
	if viejo == null or nueva == null:
		push_warning("brazos: no encontré las mallas para cambiar")
		return
	var skin: Skin = nueva.skin.duplicate()
	for i in skin.get_bind_count():
		if skin.get_bind_name(i) == &"":
			skin.set_bind_name(i, sk_n.get_bone_name(skin.get_bind_bone(i)))
		skin.set_bind_bone(i, sk_o.find_bone(skin.get_bind_name(i)))
	var m := MeshInstance3D.new()
	m.mesh = nueva.mesh
	m.skin = skin
	sk_o.add_child(m)
	m.transform = viejo.transform
	m.skeleton = NodePath("..")
	m.name = "BrazosManga"
	viejo.queue_free()
	nuevo.queue_free()

func _cargar_glb(ruta: String) -> Node3D:
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	doc.append_from_file(ruta, st)
	return doc.generate_scene(st) as Node3D
