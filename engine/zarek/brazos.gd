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
	if _una_vez != "":
		return
	if _arma_nodo:
		_arma_nodo.visible = true
	var l := ("arma_andar" if mov > 0.2 else "arma") if _arma_tipo != "" else "fuera"
	if ap_l.current_animation != l:
		ap_l.play(l, 0.25)
