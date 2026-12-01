class_name ZarekBrazos
extends Node
## Los brazos de Sofía en primera persona, con esqueleto de verdad (`modelos/sofia_brazos2.glb`, hecho con
## tools/objaverse/brazos_aaa.py a partir de «FPS Arms with Advanced Rig» de bionic_leaf y «Retro Style Flashlight»
## de mattyu, CC-BY; movimientos sacados de la Universal Animation Library de Quaternius, CC0).
## Como en los juegos grandes: la LINTERNA va en la mano IZQUIERDA (AnimationPlayer `ap_l`: reposo, andar, correr,
## miedo, golpeada) y la DERECHA queda libre para las armas y para todo lo demás (`ap_r`: arma, golpe, golpe2, coger
## con cinemática inversa, empujar, cajon, lanzar). Las armas de dos manos (barra, escopeta) mueven los dos brazos y
## la linterna pasa al pecho, enganchada a la chaqueta: la luz sale de ahí y la mano izquierda sujeta el arma.

## dónde está el cristal de la linterna respecto a los ojos (lx/ly/lz de brazos_aaa.py, en la mano izquierda)
const LENTE := Vector3(-0.21, -0.11, -0.40)
## la linterna enganchada al pecho (cuando las dos manos van en el arma)
const PECHO := Vector3(-0.1, -0.42, -0.16)
## el ángulo de cámara (vertical) con el que se diseñaron los brazos en Blender
const FOV_BRAZOS := 72.0
## armas de dos manos: el tipo de arma del juego → el nombre de sus animaciones
const DOS_MANOS := {"palanca": "barra", "escopeta": "escopeta"}
var j: Node            # ZarekJuego
var raiz: Node3D       # el modelo (hijo de flash_node)
var ap_r: AnimationPlayer
var ap_l: AnimationPlayer
var skel: Skeleton3D
var _arma_nodo: Node3D
var _arma_tipo := ""
var _dos := ""         # animación de dos manos activa ("barra", "escopeta") o ""
var _escopeta_t := 0.0 # la escopeta solo se saca para disparar
var _una_vez := ""     # acción de la mano derecha (o de las dos) que se está haciendo
var _una_vez_l := ""
var _golpe_n := 0
var _pecho := 0.0      # 0 = linterna en la mano, 1 = en el pecho
var _hueso_linterna := -1
var _armas2 := {}      # tipo → Transform3D del modelo respecto al hueso «arma» (sale del JSON)
var ik: ZarekAgarre
var agarrando := false
var pegada := false    # hay una pared o un mueble entre los ojos y la linterna: los brazos se recogen
var _recoge := 0.0

static func crear(juego: Node, padre: Node3D) -> ZarekBrazos:
	if not ResourceLoader.exists("res://zarek/modelos/sofia_brazos2.glb"):
		return null
	var b := ZarekBrazos.new()
	b.j = juego
	b.raiz = (load("res://zarek/modelos/sofia_brazos2.glb") as PackedScene).instantiate()
	padre.add_child(b.raiz)
	# el modelo tiene el origen en los ojos y el cristal de la linterna en LENTE: flash_node está en el cristal
	b.raiz.position = -LENTE
	for g in b.raiz.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(g as GeometryInstance3D).layers = 1 << 19
		(g as GeometryInstance3D).extra_cull_margin = 2.0
		# la malla con piel viene a escala 0,01 y su caja de reposo queda lejos de donde se ven los brazos: el
		# motor la descartaba (no se veían en el juego). Caja enorme en su propia escala: nunca se descarta.
		if g is MeshInstance3D and (g as MeshInstance3D).skin != null:
			(g as MeshInstance3D).custom_aabb = AABB(Vector3.ONE * -1000.0, Vector3.ONE * 2000.0)
	padre.add_child(b)
	b._preparar()
	return b

func _preparar() -> void:
	for c in raiz.find_children("*", "", true, false):
		if c is Skeleton3D and skel == null:
			skel = c
	if skel == null or not FileAccess.file_exists("res://zarek/modelos/sofia_brazos2_anim.json"):
		return
	# las animaciones vienen en un JSON propio (transformación de cada hueso respecto a su padre, 30 por segundo):
	# el exportador de Blender mezclaba los huesos de las dos manos
	var datos: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://zarek/modelos/sofia_brazos2_anim.json"))
	_hueso_linterna = skel.find_bone("linterna_2") if skel.find_bone("linterna_2") >= 0 else skel.find_bone("linterna")
	# dónde va cada arma de dos manos respecto al hueso «arma» (Blender, Z arriba) → Godot (Y arriba)
	var C := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
	for tp in datos.get("_armas", {}):
		var m: Array = datos._armas[tp]
		var bs := Basis(Vector3(m[0][0], m[1][0], m[2][0]), Vector3(m[0][1], m[1][1], m[2][1]), Vector3(m[0][2], m[1][2], m[2][2]))
		_armas2[tp] = Transform3D(bs * C, Vector3(m[0][3], m[1][3], m[2][3]))
	datos.erase("_armas")
	datos.erase("_armas_archivo")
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
	ik.lado = "r"
	skel.add_child(ik)
	ap_l.play("reposo")
	ap_r.play("fuera")
	ap_r.animation_finished.connect(func(_n): _una_vez = "")
	ap_l.animation_finished.connect(func(_n): _una_vez_l = "")

## Una acción de la mano derecha (golpe, empujar, cajon, lanzar) o, con un arma de dos manos, de las dos
## (golpe → barra_golpe; escopeta_disparo, escopeta_recarga). Si ya está haciendo otra, la corta.
func accion(nombre: String, velocidad := 1.0) -> void:
	if ap_r == null:
		return
	if _dos != "":
		if nombre == "golpe":
			nombre = _dos + "_golpe"
		if not nombre.begins_with(_dos):
			return   # con las dos manos en el arma no se empujan puertas ni se abren cajones con la mano
	elif nombre == "golpe":
		# dos golpes distintos, uno de cada lado, para que no se vea siempre el mismo
		_golpe_n += 1
		if _golpe_n % 2 == 0 and ap_r.has_animation("golpe2"):
			nombre = "golpe2"
	if not ap_r.has_animation(nombre):
		return
	_una_vez = nombre
	ap_r.play(nombre, 0.08, velocidad)
	if ap_l.has_animation(nombre):
		_una_vez_l = nombre
		ap_l.play(nombre, 0.08, velocidad)
	# para empujar, abrir un cajón o lanzar la mano se abre: el arma de una mano no puede seguir en el puño
	if _arma_nodo and _dos == "":
		_arma_nodo.visible = nombre.begins_with("golpe")

## Un golpe recibido: el brazo de la linterna se sacude.
func golpeada() -> void:
	if ap_l and ap_l.has_animation("golpeada") and _dos == "":
		_una_vez_l = "golpeada"
		ap_l.play("golpeada", 0.05)

func ocupada() -> bool:
	return _una_vez != ""

## La linterna: dónde está el cristal ahora mismo (en la mano o en el pecho), respecto a los ojos.
func lente() -> Vector3:
	# con la escala del ángulo de cámara (escala_fov), para que la luz salga de la linterna que se ve
	return LENTE.lerp(PECHO, _pecho * _pecho * (3.0 - 2.0 * _pecho)) * _esc
var _esc := Vector3.ONE
var _agarre_k := 0.0

## Saca la escopeta (las dos manos) un rato: para disparar y, si quedan cartuchos, recargar.
func sacar_escopeta(segundos: float) -> void:
	_escopeta_t = maxf(_escopeta_t, segundos)
	if _dos != "escopeta":
		_cambiar_dos("escopeta")

## El arma en el puño izquierdo (hueso «arma»: su eje Y sale del puño). tipo "" la quita.
func poner_arma(tipo: String, modelo: Node3D) -> void:
	if _arma_nodo:
		_arma_nodo.queue_free()
		_arma_nodo = null
	_arma_tipo = tipo
	if tipo == "" or skel == null or modelo == null:
		if _escopeta_t <= 0.0:
			_cambiar_dos("")
		return
	var dos: String = DOS_MANOS.get(tipo, "")
	var at := BoneAttachment3D.new()
	at.bone_name = "arma"
	skel.add_child(at)
	# el esqueleto va escalado (el modelo venía en otra unidad): el arma se deshace de esa escala
	var compensa := Node3D.new()
	var esc := skel.global_transform.basis.get_scale().x / maxf(0.0001, raiz.global_transform.basis.get_scale().x)
	compensa.scale = Vector3.ONE / maxf(0.0001, esc)
	at.add_child(compensa)
	compensa.add_child(modelo)
	if dos != "" and _armas2.has(dos):
		# de dos manos: tal como se colocó en Blender (las dos manos en sus mangos)
		modelo.transform = _armas2[dos]
		_listo_arma(at, modelo)
		_cambiar_dos(dos)
		return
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
	_listo_arma(at, modelo)
	if _escopeta_t <= 0.0:
		_cambiar_dos("")

func _listo_arma(at: Node3D, modelo: Node3D) -> void:
	for g in modelo.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(g as GeometryInstance3D).layers = 1 << 19
		(g as GeometryInstance3D).extra_cull_margin = 2.0
	_arma_nodo = at
	if agarrando:
		at.visible = false

func _cambiar_dos(d: String) -> void:
	if d == _dos:
		return
	_dos = d
	_una_vez = ""
	_una_vez_l = ""
	if d != "":
		ap_r.play(d, 0.2)
		ap_l.play(d, 0.2)

## «FOV de los brazos», como en los juegos grandes: los brazos se diseñaron en Blender con 72° en vertical, pero la
## cámara del juego abre 82° en HORIZONTAL (unos 44° en vertical en un móvil apaisado): se verían enormes y fuera de
## la pantalla. Se encogen en x e y (desde los ojos, sin tocar la profundidad) para verse igual que en el diseño.
static func escala_fov(cam: Camera3D) -> Vector3:
	var t := tan(deg_to_rad(cam.fov) * 0.5)
	if cam.keep_aspect == Camera3D.KEEP_WIDTH:
		var vp := cam.get_viewport().get_visible_rect().size
		t /= maxf(0.1, vp.x / maxf(1.0, vp.y))
	var k := t / tan(deg_to_rad(FOV_BRAZOS) * 0.5)
	return Vector3(k, k, 1.0)

func tick(delta: float) -> void:
	if ap_r == null:
		return
	var p = j.player
	var mov: float = clampf(p.moving, 0.0, 1.0) if "moving" in p else 0.0
	var corre: bool = p.running and mov > 0.5
	var forc: bool = j.state == "forcejeo"
	var e = j.elena
	var miedo: bool = e != null and e.visible and e.state == ZarekElena.S.CHASE and e.global_position.distance_to(p.global_position) < 10.0
	# la escopeta se guarda sola al acabar
	if _escopeta_t > 0.0:
		_escopeta_t -= delta
		if _escopeta_t <= 0.0 and _una_vez == "":
			_cambiar_dos(DOS_MANOS.get(_arma_tipo, ""))
		elif _escopeta_t <= 0.0:
			_escopeta_t = 0.05
	# la linterna va al pecho cuando las dos manos están ocupadas
	var en_pecho := _dos != "" or forc
	_pecho = move_toward(_pecho, 1.0 if en_pecho else 0.0, delta * 3.5)
	if _hueso_linterna >= 0:
		skel.set_bone_pose_scale(_hueso_linterna, Vector3.ONE * (0.001 if _pecho > 0.5 else 1.0))
	_recoge = move_toward(_recoge, 1.0 if pegada else 0.0, delta * 5.0)
	var rk := _recoge * _recoge * (3.0 - 2.0 * _recoge)
	raiz.position = -lente() + Vector3(0.0, -0.22, 0.14) * rk
	# al coger algo la mano tiene que llegar de verdad hasta el objeto: sin encoger (escala 1) mientras agarra
	_agarre_k = move_toward(_agarre_k, 1.0 if agarrando else 0.0, delta * 4.0)
	_esc = escala_fov(p.camera).lerp(Vector3.ONE, _agarre_k)
	raiz.scale = _esc

	if forc:
		for ap in [ap_r, ap_l]:
			if (ap as AnimationPlayer).current_animation != "forcejeo":
				(ap as AnimationPlayer).play("forcejeo", 0.1)
		_una_vez = ""
		_una_vez_l = ""
		return
	if _arma_nodo:
		_arma_nodo.visible = not agarrando and (_dos != "" or _una_vez == "" or _una_vez.begins_with("golpe"))
	if _dos != "":
		# las dos manos en el arma: reposo del arma (o la acción que esté haciendo)
		if _una_vez == "" and ap_r.current_animation != _dos:
			ap_r.play(_dos, 0.25)
			ap_l.play(_dos, 0.25)
		return
	# izquierda: la linterna
	if _una_vez_l == "":
		var l := "correr" if corre else ("miedo" if miedo and mov < 0.3 else ("andar" if mov > 0.2 else "reposo"))
		if ap_l.current_animation != l:
			ap_l.play(l, 0.25)
		ap_l.speed_scale = 1.0 if l != "andar" else clampf(mov * 1.1, 0.6, 1.2)
	# derecha: el arma o nada
	if _una_vez != "" or agarrando:
		return
	var r := ("arma_andar" if mov > 0.2 else "arma") if _arma_tipo != "" else "fuera"
	if ap_r.current_animation != r:
		ap_r.play(r, 0.25)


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

## Sofía coge el objeto con la mano derecha (la izquierda lleva la linterna): mira hacia él, se inclina, la mano va hasta donde está, cierra los
## dedos según su tamaño, lo levanta hasta la cara y se lo guarda. El objeto no vuela ni se encoge: va en la mano.
## `al_final` se llama cuando ya lo ha guardado. Con prisa (Damián encima) lo hace en la mitad de tiempo y sin agacharse.
func agarrar(obj: Node3D, al_final: Callable = Callable(), prisa := false) -> void:
	if ik == null or obj == null or not is_instance_valid(obj):
		if obj and is_instance_valid(obj):
			obj.visible = false
		if al_final.is_valid():
			al_final.call()
		return
	if agarrando or _dos != "":
		# con las dos manos en el arma se lo guarda sin más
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
	ik.codo_dir = cam.global_basis * Vector3(1.0, -0.8, 0.4)
	var cogido := false
	var t := 0.0
	var reposo := cam.global_position + cam.global_basis * Vector3(0.22, -0.3, -0.35)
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
		var c_ahora := cam.global_position + cam.global_basis * Vector3(0.22, -0.3, -0.35)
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
			var cara := cam.global_position + cam.global_basis * Vector3(0.1, -0.09, -0.55)
			punto = agarre.lerp(cara, v2 * v2 * (3.0 - 2.0 * v2))
			if k > 0.86:
				var v3 := (k - 0.86) / 0.14
				punto = cara.lerp(cam.global_position + cam.global_basis * Vector3(0.25, -0.6, -0.2), v3)
				ik.peso = 1.0 - v3 * 0.6
		ik.palma_punto = punto
		ik.dedos_dir = dedos.lerp(-cam.global_basis.z, clampf((k - 0.5) / 0.3, 0.0, 1.0)).normalized()
		ik.palma_dir = Vector3.DOWN.lerp(cam.global_basis * Vector3(-0.6, 0.0, 0.4), clampf((k - 0.5) / 0.3, 0.0, 1.0)).normalized()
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
