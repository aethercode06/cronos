class_name ZarekBrazos
extends Node
## Los brazos de Sofía en primera persona, con esqueleto de verdad (`modelos/sofia_brazos.glb`, hecho con
## tools/objaverse/brazos_anim.py a partir de «FPS Arms with Advanced Rig» de bionic_leaf y «Retro Style Flashlight»
## de mattyu, CC-BY). Cada brazo tiene su propio AnimationPlayer: el derecho lleva la linterna (reposo, andar,
## correr, miedo, golpeada, forcejeo) y el izquierdo hace todo lo demás (arma, golpe, coger, empujar puertas,
## abrir cajones, forcejeo). Las animaciones de un lado solo tocan los huesos de ese lado.

## dónde está el cristal de la linterna respecto a los ojos (lo mismo que lx/ly/lz de brazos_anim.py)
const LENTE := Vector3(0.18, -0.09, -0.52)
var j: Node            # ZarekJuego
var raiz: Node3D       # el modelo (hijo de flash_node)
var ap_r: AnimationPlayer
var ap_l: AnimationPlayer
var skel: Skeleton3D
var _arma_nodo: Node3D
var _arma_tipo := ""
var _una_vez := ""     # acción de la izquierda que se está haciendo (golpe, coger…)
var _una_vez_r := ""
var ik: ZarekAgarre
var agarrando := false

static func crear(juego: Node, padre: Node3D) -> ZarekBrazos:
	if not ResourceLoader.exists("res://zarek/modelos/sofia_brazos.glb"):
		return null
	var b := ZarekBrazos.new()
	b.j = juego
	b.raiz = (load("res://zarek/modelos/sofia_brazos.glb") as PackedScene).instantiate()
	padre.add_child(b.raiz)
	# el modelo tiene el origen en los ojos y el cristal de la linterna en LENTE: flash_node está en el cristal
	b.raiz.position = -LENTE
	for g in b.raiz.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(g as GeometryInstance3D).layers = 1 << 19
		(g as GeometryInstance3D).extra_cull_margin = 2.0
	padre.add_child(b)
	b._preparar()
	return b

func _preparar() -> void:
	for c in raiz.find_children("*", "", true, false):
		if c is Skeleton3D and skel == null:
			skel = c
	if skel == null or not FileAccess.file_exists("res://zarek/modelos/sofia_brazos_anim.json"):
		return
	# las animaciones vienen en un JSON propio (transformación de cada hueso respecto a su padre, 30 por segundo):
	# el exportador de Blender mezclaba los huesos de las dos manos
	var datos: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://zarek/modelos/sofia_brazos_anim.json"))
	ap_r = AnimationPlayer.new()
	ap_l = AnimationPlayer.new()
	skel.add_child(ap_r)
	skel.add_child(ap_l)
	ap_r.root_node = NodePath("..")
	ap_l.root_node = NodePath("..")
	var lib_r := AnimationLibrary.new()
	var lib_l := AnimationLibrary.new()
	for nombre in datos:
		var d: Dictionary = datos[nombre]
		var an := Animation.new()
		an.length = float(d.dur)
		an.loop_mode = Animation.LOOP_LINEAR if bool(d.bucle) else Animation.LOOP_NONE
		for hueso in d.huesos:
			var h := String(hueso)
			if skel.find_bone(h) < 0 and skel.find_bone(h + "_2") >= 0:
				h += "_2"   # «linterna» choca con el nombre de la malla
			if skel.find_bone(h) < 0:
				continue
			var fr: Array = d.huesos[hueso]
			var tp := an.add_track(Animation.TYPE_POSITION_3D)
			var tr := an.add_track(Animation.TYPE_ROTATION_3D)
			an.track_set_path(tp, NodePath(".:" + h))
			an.track_set_path(tr, NodePath(".:" + h))
			var paso := float(d.dur) / maxf(1.0, fr.size() - 1)
			for i in fr.size():
				var v: Array = fr[i]
				an.position_track_insert_key(tp, i * paso, Vector3(v[0], v[1], v[2]))
				an.rotation_track_insert_key(tr, i * paso, Quaternion(v[3], v[4], v[5], v[6]).normalized())
		(lib_l if String(nombre).begins_with("l_") else lib_r).add_animation(String(nombre).substr(2), an)
	ap_r.add_animation_library("", lib_r)
	ap_l.add_animation_library("", lib_l)
	ik = ZarekAgarre.new()
	skel.add_child(ik)
	ap_r.play("reposo")
	ap_l.play("fuera")
	ap_r.animation_finished.connect(func(_n): _una_vez_r = "")
	ap_l.animation_finished.connect(func(_n): _una_vez = "")

## Una acción de la mano izquierda (golpe, coger, empujar, cajon). Si ya está haciendo otra, la corta.
func accion(nombre: String, velocidad := 1.0) -> void:
	if ap_l == null or not ap_l.has_animation(nombre):
		return
	_una_vez = nombre
	ap_l.play(nombre, 0.08, velocidad)
	# para coger, empujar o abrir un cajón la mano se abre: el arma no puede seguir en el puño
	if _arma_nodo:
		_arma_nodo.visible = nombre == "golpe"

## Un golpe recibido: el brazo de la linterna se sacude.
func golpeada() -> void:
	if ap_r and ap_r.has_animation("golpeada"):
		_una_vez_r = "golpeada"
		ap_r.play("golpeada", 0.05)

func ocupada() -> bool:
	return _una_vez != ""

## El arma en el puño izquierdo (hueso «arma»: su eje Y sale del puño). tipo "" la quita.
func poner_arma(tipo: String, modelo: Node3D) -> void:
	if _arma_nodo:
		_arma_nodo.queue_free()
		_arma_nodo = null
	_arma_tipo = tipo
	if tipo == "" or skel == null or modelo == null:
		return
	var at := BoneAttachment3D.new()
	at.bone_name = "arma"
	skel.add_child(at)
	# el esqueleto va escalado (el modelo venía en otra unidad): el arma se deshace de esa escala
	var compensa := Node3D.new()
	var esc := skel.global_transform.basis.get_scale().x / maxf(0.0001, raiz.global_transform.basis.get_scale().x)
	compensa.scale = Vector3.ONE / maxf(0.0001, esc)
	at.add_child(compensa)
	compensa.add_child(modelo)
	# el mango en el puño: el arma sube por el eje Y del hueso, con 8 cm de mango por debajo
	var largo := 0.4
	var caja := AABB()
	var primera := true
	for mi in modelo.find_children("*", "MeshInstance3D", true, false):
		var b := ZarekDefensa._transform_rel(modelo, mi as MeshInstance3D) * (mi as MeshInstance3D).get_aabb()
		caja = b if primera else caja.merge(b)
		primera = false
	if not primera:
		largo = caja.size.y
	modelo.position = Vector3(0, largo * 0.5 - 0.09, 0)
	for g in modelo.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(g as GeometryInstance3D).layers = 1 << 19
	_arma_nodo = at
	if agarrando:
		at.visible = false

func tick(_delta: float) -> void:
	if ap_r == null:
		return
	var p = j.player
	var mov: float = clampf(p.moving, 0.0, 1.0) if "moving" in p else 0.0
	var corre: bool = p.running and mov > 0.5
	var forc: bool = j.state == "forcejeo"
	var e = j.elena
	var miedo: bool = e != null and e.visible and e.state == ZarekElena.S.CHASE and e.global_position.distance_to(p.global_position) < 10.0
	# derecha
	if _una_vez_r == "":
		var r := "forcejeo" if forc else ("correr" if corre else ("miedo" if miedo and mov < 0.3 else ("andar" if mov > 0.2 else "reposo")))
		if ap_r.current_animation != r:
			ap_r.play(r, 0.25)
		ap_r.speed_scale = 1.0 if r != "andar" else clampf(mov * 1.1, 0.6, 1.2)
	# izquierda
	if forc:
		if ap_l.current_animation != "forcejeo":
			_una_vez = ""
			ap_l.play("forcejeo", 0.1)
		return
	if _una_vez != "" or agarrando:
		return
	if _arma_nodo:
		_arma_nodo.visible = true
	var l := ("arma_andar" if mov > 0.2 else "arma") if _arma_tipo != "" else "fuera"
	if ap_l.current_animation != l:
		ap_l.play(l, 0.25)


# ---------------------------------------------------------------- coger de verdad
## Tamaño y forma de lo que se va a coger (en el mundo): caja, eje largo y si es alargado.
static func _caja(n: Node3D) -> AABB:
	var caja := AABB()
	var primera := true
	for mi in n.find_children("*", "VisualInstance3D", true, false) + ([n] if n is VisualInstance3D else []):
		var v := mi as VisualInstance3D
		if not v.visible:
			continue
		var b := v.global_transform * v.get_aabb()
		caja = b if primera else caja.merge(b)
		primera = false
	if primera:
		caja = AABB(n.global_position - Vector3.ONE * 0.04, Vector3.ONE * 0.08)
	return caja

## Sofía coge el objeto con la mano izquierda: mira hacia él, se inclina, la mano va hasta donde está, cierra los
## dedos según su tamaño, lo levanta hasta la cara y se lo guarda. El objeto no vuela ni se encoge: va en la mano.
## `al_final` se llama cuando ya lo ha guardado. Con prisa (Damián encima) lo hace en la mitad de tiempo y sin agacharse.
func agarrar(obj: Node3D, al_final: Callable = Callable(), prisa := false) -> void:
	if ik == null or obj == null or not is_instance_valid(obj):
		if obj and is_instance_valid(obj):
			obj.visible = false
		if al_final.is_valid():
			al_final.call()
		return
	if agarrando:
		obj.visible = false
		if al_final.is_valid():
			al_final.call()
		return
	agarrando = true
	_una_vez = ""
	if _arma_nodo:
		_arma_nodo.visible = false
	var p = j.player
	var cam: Camera3D = p.camera
	var caja := _caja(obj)
	var centro := caja.get_center()
	var tam := caja.size
	var mayor := maxf(tam.x, maxf(tam.y, tam.z))
	# el agarre según la forma: pellizco (llaves, clavos, pilas), puño (botellas, mangos), mano abierta (lo grande)
	var cierre := Vector3(1.15, 1.35, 0.9)
	var pul := Vector3(0.45, 0.6, 0.45)
	if mayor < 0.07:
		cierre = Vector3(0.95, 1.2, 0.85)
		pul = Vector3(0.7, 0.8, 0.6)
	elif mayor > 0.3:
		cierre = Vector3(0.75, 0.9, 0.6)
		pul = Vector3(0.3, 0.4, 0.3)
	# por dónde se coge: desde arriba, con los nudillos a lo largo de lo más largo si es alargado
	var horiz := Vector3(tam.x, 0, tam.z)
	var hacia := centro - cam.global_position
	hacia.y = 0
	hacia = hacia.normalized() if hacia.length() > 0.01 else -cam.global_basis.z
	var dedos := hacia
	if horiz.length() > 0.001 and maxf(tam.x, tam.z) > tam.y * 1.3 and maxf(tam.x, tam.z) > 0.12:
		var largo := Vector3(1, 0, 0) if tam.x >= tam.z else Vector3(0, 0, 1)
		# los nudillos siguen el eje largo: los dedos van de través, lo más hacia delante posible
		dedos = largo.cross(Vector3.UP).normalized()
		if dedos.dot(hacia) < 0.0:
			dedos = -dedos
	var arriba := centro + Vector3(0, tam.y * 0.5, 0)
	var agarre := centro + Vector3(0, tam.y * 0.25, 0)
	# la cabeza baja hacia lo que está abajo (como quien se agacha a cogerlo) y se acerca un poco
	var head: Node3D = p.head
	var altura0: float = head.position.y
	var dy: float = clampf(cam.global_position.y - arriba.y - 0.55, 0.0, 0.85) * (0.4 if prisa else 1.0)
	var dur := 0.8 if prisa else 1.7
	var freeze0: bool = p.frozen
	p.frozen = true
	var yaw0: float = p.rotation.y
	var a_obj := centro - cam.global_position
	var yaw1 := atan2(-a_obj.x, -a_obj.z)
	var pitch1 := atan2(a_obj.y, Vector2(a_obj.x, a_obj.z).length())
	var pitch0: float = p.head.rotation.x if "head" in p else 0.0
	ik.codo_dir = cam.global_basis * Vector3(-1.0, -0.8, 0.4)
	var cogido := false
	var t := 0.0
	var reposo := cam.global_position + cam.global_basis * Vector3(-0.22, -0.3, -0.35)
	var tw := create_tween()
	tw.tween_method(func(k: float):
		if not is_instance_valid(obj):
			return
		# 0-0.35 mira y se inclina, la mano abierta va encima · 0.35-0.5 baja y cierra · 0.5-0.8 lo sube a la cara ·
		# 0.8-1 se lo guarda (baja fuera de la vista)
		var u := clampf(k / 0.35, 0.0, 1.0)
		var s := u * u * (3.0 - 2.0 * u)
		var mira := s if k < 0.55 else clampf(1.0 - (k - 0.55) / 0.2, 0.0, 1.0)
		p.set_look(lerp_angle(yaw0, yaw1, minf(1.0, s * 1.2)), lerpf(pitch0, clampf(pitch1, -1.2, 0.3), mira * 0.85))
		head.position.y = altura0 - dy * mira
		var c_ahora := cam.global_position + cam.global_basis * Vector3(-0.22, -0.3, -0.35)
		var punto: Vector3
		var curl_k := 0.0
		if k < 0.35:
			punto = c_ahora.lerp(arriba + Vector3(0, 0.1, 0), s)
			ik.peso = s
		elif k < 0.5:
			var v := (k - 0.35) / 0.15
			punto = (arriba + Vector3(0, 0.1, 0)).lerp(agarre, v)
			curl_k = clampf((v - 0.4) / 0.6, 0.0, 1.0)
			ik.peso = 1.0
		else:
			curl_k = 1.0
			if not cogido:
				cogido = true
				_coger_nodo(obj)
			# lo sube delante de la cara (0.5-0.72), lo mira un momento (0.72-0.86) y se lo guarda (0.86-1)
			var v2 := clampf((k - 0.5) / 0.22, 0.0, 1.0)
			var cara := cam.global_position + cam.global_basis * Vector3(-0.1, -0.09, -0.55)
			punto = agarre.lerp(cara, v2 * v2 * (3.0 - 2.0 * v2))
			if k > 0.86:
				var v3 := (k - 0.86) / 0.14
				punto = cara.lerp(cam.global_position + cam.global_basis * Vector3(-0.25, -0.6, -0.2), v3)
				ik.peso = 1.0 - v3 * 0.6
		ik.palma_punto = punto
		ik.dedos_dir = dedos.lerp(-cam.global_basis.z, clampf((k - 0.5) / 0.3, 0.0, 1.0)).normalized()
		ik.palma_dir = Vector3.DOWN.lerp(cam.global_basis * Vector3(0.6, 0.0, 0.4), clampf((k - 0.5) / 0.3, 0.0, 1.0)).normalized()
		ik.curl = Vector3(0.15, 0.2, 0.15).lerp(cierre, curl_k)
		ik.pulgar = Vector3(0.1, 0.1, 0.1).lerp(pul, curl_k), 0.0, 1.0, dur)
	tw.tween_callback(func():
		ik.peso = 0.0
		head.position.y = altura0
		p.frozen = freeze0
		agarrando = false
		_soltar_llevado()
		if is_instance_valid(obj):
			obj.visible = false
		if al_final.is_valid():
			al_final.call())

## El objeto pasa a ir en la mano: se cuelga del hueso de la mano tal y como lo ha agarrado (sin moverlo).
## Al guardarlo vuelve a su sitio de siempre, oculto (el resto del juego lo sigue encontrando donde estaba).
var _llevado := {}
func _coger_nodo(obj: Node3D) -> void:
	var capas := {}
	for c in obj.find_children("*", "CollisionObject3D", true, false) + ([obj] if obj is CollisionObject3D else []):
		var co := c as CollisionObject3D
		capas[co] = [co.collision_layer, co.collision_mask, (co as RigidBody3D).freeze if co is RigidBody3D else false]
		co.collision_layer = 0
		co.collision_mask = 0
		if co is RigidBody3D:
			(co as RigidBody3D).freeze = true
	var geos := {}
	for g in obj.find_children("*", "GeometryInstance3D", true, false) + ([obj] if obj is GeometryInstance3D else []):
		geos[g] = [(g as GeometryInstance3D).layers, (g as GeometryInstance3D).cast_shadow]
		(g as GeometryInstance3D).layers = 1 << 19
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_llevado = {"obj": obj, "gt": obj.global_transform, "capas": capas, "geos": geos}
	# el objeto se queda donde está en el árbol: la mano lo mueve cada fotograma (ZarekAgarre.llevar)
	ik.llevar(obj)

func _soltar_llevado() -> void:
	if _llevado.is_empty():
		return
	var obj: Node3D = _llevado.obj
	ik.llevar(null)
	if is_instance_valid(obj):
		obj.visible = false
		obj.global_transform = _llevado.gt
		for co in _llevado.capas:
			if is_instance_valid(co):
				var v: Array = _llevado.capas[co]
				(co as CollisionObject3D).collision_layer = v[0]
				(co as CollisionObject3D).collision_mask = v[1]
				if co is RigidBody3D:
					(co as RigidBody3D).freeze = v[2]
		for g in _llevado.geos:
			if is_instance_valid(g):
				(g as GeometryInstance3D).layers = _llevado.geos[g][0]
				(g as GeometryInstance3D).cast_shadow = _llevado.geos[g][1]
	_llevado = {}
