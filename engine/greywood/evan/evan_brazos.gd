class_name GwEvanBrazos
extends Node3D
## Los brazos de Evan vistos desde sus ojos (tools/evan_manos). Es hijo de la cámara. Cada postura dice qué objeto lleva cada mano: los objetos son
## los modelos de verdad de la casa, colocados en el hueso objeto_Left/Right.

const RUTA := "res://greywood/evan/"
var esqueleto: Skeleton3D
var anim: AnimationPlayer               # el brazo izquierdo
var anim_d: AnimationPlayer             # el derecho: puede coger algo mientras el otro sigue andando con la linterna
var gesto := {}                         # lado -> {n, t}: lo que está haciendo esa mano (una acción que acaba)
signal gesto_fin(lado: String, n: String)
var datos: Dictionary
var postura := ""
var luces: Array[OmniLight3D] = []
var _hueco := {}
var _cosa := {}
var _t_gesto := {}
var exposicion := 1.35                 # la de la cámara del juego (greywood.env)
var _que := {}                           # lado -> qué lleva
signal evento(n: String)                # lo que pasa en mitad de una acción (la cerilla prende, la llave gira…)
var _base := Transform3D.IDENTITY      # dónde va el cuerpo para que los ojos queden en la cámara
var _giro := Vector2.ZERO              # lo que los brazos se quedan atrás al girar la vista
var _vgiro := Vector2.ZERO
var _antes := Vector2.ZERO             # rumbo y cabeceo del fotograma anterior
var _cansado := 0.0
var _linterna0 := Quaternion.IDENTITY  # hacia dónde apunta la linterna en reposo (en la cámara)

var propia := {}                       # lado -> lo que coge de verdad en vez del modelo de la animación (null = nada)
var sosten := {}                       # lado -> bucle que hace esa mano en vez de andar («cerilla_quieta»)
var ancla = null                       # atado a la silla: los brazos se quedan en el mundo aunque mire a otro lado (la cámara con la vista baja 40°)
var ajuste: Ajuste
var _vaiven := {}
var _meta := {}                        # lado -> [punto del mundo (o un Node3D que se mueve), animación]
var _deja := {}                        # lado -> [la cosa de verdad, animación]: se esconde al cogerla
var _desde := {}                       # lado -> [transform del mundo al cogerla, segundos]: de como estaba a como va en la mano
var _soga: MeshInstance3D
var _cristal0 := Vector3.ZERO           # dónde está el cristal de la linterna en reposo (en la cámara)
var guardada := false
var oculta_izq := false                # escondido con la mano en la boca: la izquierda, abajo
var libres := false                    # sin linterna en la mano: las dos delante, tanteando
var _guarda := 0.0
var _a_oscuras := 0.0
var claro := 1.0            # la luz que hay donde está Evan: a oscuras y sin linterna las manos apenas se adivinan
var _recoge_l := {}
var _recoge := 0.0                     # cuánto se recoge la linterna porque hay algo delante

## Lo último que se le hace al esqueleto cada fotograma: llevar una mano al sitio de verdad de lo que toca y el vaivén de la que sostiene algo.
class Ajuste extends SkeletonModifier3D:
	var mueve := {"Left": Vector3.ZERO, "Right": Vector3.ZERO}      # metros, en los ejes del esqueleto
	var fija := {}                       # lado -> [punto (ejes del esqueleto), peso, dónde va la cosa en su hueso]: la mano va a ese punto exacto
	var _huesos := {}
	var _ult := {}                       # lado -> lo último que se vio de cada hueso
	var palma := {}                      # lado -> [punto, normal de la pared, peso, palma, hacia dónde mira la palma]: la mano plana en una pared
	var codo := 0.0                      # en los gestos: que el antebrazo venga de abajo y de fuera (ángulo, en radianes, con la mirada) y no tape la mano
	var eje := {}                        # lado -> por dónde pasa el mango de lo que lleva: el puño se cierra a lo largo de él
	var _fi := {}
	var modo := {}                       # lado -> puno / pinza / palma: por dónde toca (en los gestos nuevos)
	var soga := {}                       # lado -> cómo va una cuerda en ese puño (su eje es Z)
	var desde := {}                      # lado -> de dónde viene el antebrazo al coger con dos dedos (cuánto de abajo, cuánto de fuera)
	var rueda := {}            # con dos dedos: cuánto se tumba la mano sobre su propio eje (para que se vean las yemas)
	var tuerce := {}                     # lado -> [eje, ángulo]: la mano gira con lo que enrosca
	var ojo := {}                        # lado -> [los ojos, abajo, afuera] en los ejes del esqueleto
	var tiembla := 0.0                   # el miedo en las manos: 0 nada, 1 no puede tenerlas quietas
	var t := 0.0
	var _de := {}                        # lado -> [cómo estaba al cambiar de animación, segundos que lleva, lo que dura]
	## Pasar de una animación a otra. La mezcla de Godot suma los giros respecto a la postura de reposo y con estos brazos daba la vuelta por fuera
	## de la pantalla (la mano desaparecía y entraba de golpe): aquí cada hueso va por el camino corto desde donde estaba.
	func mezcla(l: String, dura: float) -> void:
		if dura > 0.0 and _ult.has(l):
			_de[l] = [_ult[l].duplicate(), 0.0, dura]
		else:
			_de.erase(l)
	func pasa(delta: float) -> void:
		for l in _de.keys():
			_de[l][1] += delta
			if _de[l][1] >= _de[l][2]:
				_de.erase(l)
	func _process_modification() -> void:
		var sk := get_skeleton()
		if _huesos.is_empty():
			for l in mueve:
				_huesos[l] = []
				for i in sk.get_bone_count():
					if sk.get_bone_name(i).contains(l):
						_huesos[l].append(i)
		for l in _huesos:
			var k := 1.0
			if _de.has(l):
				k = smoothstep(0.0, 1.0, float(_de[l][1]) / float(_de[l][2]))
			var ahora := []
			for i: int in _huesos[l]:
				ahora.append(sk.get_bone_global_pose(i))
			if k < 1.0:                     # en el espacio de los ojos y no hueso a hueso: la mano va recta de un sitio al otro
				for n in ahora.size():
					ahora[n] = (_de[l][0][n] as Transform3D).interpolate_with(ahora[n], k)
				for n in ahora.size():
					sk.set_bone_global_pose(_huesos[l][n], ahora[n])
			_ult[l] = ahora
		for l in mueve:
			var v: Vector3 = mueve[l]
			var q := Quaternion.IDENTITY
			if palma.has(l):
				var pa: Array = palma[l]
				var m0 := sk.get_bone_global_pose(sk.find_bone("mixamorig_%sHand" % l)).origin + v
				q = Quaternion(pa[4] as Vector3, -(pa[1] as Vector3))
				q = Quaternion.IDENTITY.slerp(q, minf(1.0, 0.70 / maxf(0.01, q.get_angle())) * float(pa[2]))
				var rel: Vector3 = (pa[3] as Vector3) + v - m0
				v += ((pa[0] as Vector3) - (m0 + q * rel)) * float(pa[2])
			if tiembla > 0.01:
				# el temblor de una mano: 8-11 sacudidas por segundo que crecen y menguan, cada mano a lo suyo
				var o := 0.0 if l == "Left" else 1.7
				var k := tiembla * (0.55 + 0.45 * sin(t * 1.3 + o * 3.0) * sin(t * 0.47 + o)) * (1.0 if l == "Left" else 1.25)
				q = q * Quaternion.from_euler(Vector3(sin(t * 56.0 + o) + 0.5 * sin(t * 71.0 + o * 2.0), 0.6 * sin(t * 63.0 + o * 5.0), 0.8 * sin(t * 51.0 + o * 4.0)) * 0.0125 * k)
				v += Vector3(sin(t * 53.0 + o * 7.0), sin(t * 61.0 + o * 3.0), 0.0) * 0.0008 * k
			if fija.has(l) and (codo > 0.0 or eje.has(l)) and ojo.has(l):
				_aparta_codo(sk, l)
			if tuerce.has(l):
				var ht := sk.find_bone("mixamorig_%sHand" % l)
				var gt := sk.get_bone_global_pose(ht)
				sk.set_bone_global_pose(ht, Transform3D(Basis(tuerce[l][0] as Vector3, float(tuerce[l][1])) * gt.basis, gt.origin))
			if fija.has(l):
				var h := _centro(sk, l)
				v = v * (1.0 - float(fija[l][1])) + ((fija[l][0] as Vector3) - h) * float(fija[l][1])
			if v.length_squared() > 1e-9:
				var b := sk.find_bone("mixamorig_%sArm" % l)
				var g := sk.get_bone_global_pose(b)
				sk.set_bone_global_pose(b, Transform3D(g.basis, g.origin + v))
			if not q.is_equal_approx(Quaternion.IDENTITY):
				var hm := sk.find_bone("mixamorig_%sHand" % l)
				var gm := sk.get_bone_global_pose(hm)
				sk.set_bone_global_pose(hm, Transform3D(Basis(q) * gm.basis, gm.origin))

	## Gira el brazo entero alrededor de lo que toca hasta que el codo salga de delante de los ojos; la muñeca deshace parte del giro.
	func _aparta_codo(sk: Skeleton3D, l: String) -> void:
		var bh := sk.find_bone("mixamorig_%sHand" % l)
		var ba := sk.find_bone("mixamorig_%sArm" % l)
		if eje.has(l):
			_al_mango(sk, l, bh, ba)
			return
		if String(modo.get(l, "")) == "pinza":
			_a_pinza(sk, l, bh, ba)
			return
		var c: Vector3 = fija[l][0]
		var m := sk.get_bone_global_pose(bh).origin
		var u := (sk.get_bone_global_pose(sk.find_bone("mixamorig_%sForeArm" % l)).origin - m).normalized()
		var w := ((ojo[l][0] as Vector3) - c).normalized()
		var a := u.angle_to(w)
		if a >= codo:
			return
		var lado := (u - w * u.dot(w)) * 0.8 + (ojo[l][1] as Vector3) * 0.75 + (ojo[l][2] as Vector3) * 0.55
		lado = (lado - w * lado.dot(w)).normalized()
		var r := Quaternion(u, (w * cos(codo) + lado * sin(codo)).normalized())
		r = Quaternion.IDENTITY.slerp(r, float(fija[l][1]))
		var g := sk.get_bone_global_pose(ba)
		sk.set_bone_global_pose(ba, Transform3D(Basis(r) * g.basis, m + r * (g.origin - m)))
		var gm := sk.get_bone_global_pose(bh)
		var q := Quaternion.IDENTITY.slerp(r.inverse(), minf(0.45, 0.6 / maxf(0.01, r.get_angle())))
		sk.set_bone_global_pose(bh, Transform3D(Basis(q) * gm.basis, gm.origin))

	## Por dónde toca la mano: el centro del puño, el sitio entre el pulgar y el índice, o las yemas (con la carne que tienen debajo).
	func _centro(sk: Skeleton3D, l: String) -> Vector3:
		match String(modo.get(l, "")):
			"puno":
				return sk.get_bone_global_pose(sk.find_bone("objeto_" + l)) * (soga[l] as Transform3D).origin
			"pinza":
				return (_yema(sk, l, "Thumb") + _yema(sk, l, "Index")) * 0.5
			"palma":
				return (_yema(sk, l, "Index") + _yema(sk, l, "Middle") + _yema(sk, l, "Ring")) / 3.0 + _palma(sk, l) * 0.009
		return sk.get_bone_global_pose(sk.find_bone("objeto_" + l)) * (fija[l][2] as Vector3)
	## Hacia dónde mira la palma: del dorso a las yemas, que siempre se doblan hacia ese lado.
	func _palma(sk: Skeleton3D, l: String) -> Vector3:
		var a := sk.get_bone_global_pose(sk.find_bone("mixamorig_%sHand" % l)).origin
		var i := sk.get_bone_global_pose(sk.find_bone("mixamorig_%sHandIndex1" % l)).origin
		var p := sk.get_bone_global_pose(sk.find_bone("mixamorig_%sHandPinky1" % l)).origin
		var n := (i - a).cross(p - a).normalized()
		return n if n.dot(_yema(sk, l, "Middle") - (i + p) * 0.5) > 0.0 else -n
	func _yema(sk: Skeleton3D, l: String, d: String) -> Vector3:
		var a := sk.get_bone_global_pose(sk.find_bone("mixamorig_%sHand%s2" % [l, d])).origin
		var b := sk.get_bone_global_pose(sk.find_bone("mixamorig_%sHand%s3" % [l, d])).origin
		return b + (b - a).normalized() * 0.016

	## El puño, a lo largo del mango; y de todas las maneras de cogerlo así (con el pulgar hacia un lado o hacia el otro, y girando alrededor),
	## la que deja el codo abajo y fuera, sin tapar, y la palma mirando hacia la cosa y no hacia los ojos.
	func _al_mango(sk: Skeleton3D, l: String, bh: int, ba: int) -> void:
		var m := sk.get_bone_global_pose(bh).origin
		var a: Vector3 = eje[l]
		var plana := String(modo.get(l, "")) == "palma"      # plana sobre algo: `eje` es hacia dónde mira la superficie
		var np := _palma(sk, l)
		var f: Vector3 = np if plana else (sk.get_bone_global_pose(sk.find_bone("objeto_" + l)).basis * (soga[l] as Transform3D).basis.z).normalized()
		var co := (sk.get_bone_global_pose(sk.find_bone("mixamorig_%sForeArm" % l)).origin - m).normalized()
		if plana:                            # hacia dónde va la mano (con la muñeca doblada, el antebrazo engaña)
			co = (m - sk.get_bone_global_pose(sk.find_bone("mixamorig_%sHandMiddle1" % l)).origin).normalized()
		var w := ((ojo[l][0] as Vector3) - (fija[l][0] as Vector3)).normalized()
		var ab: Vector3 = ojo[l][1]
		var fu: Vector3 = ojo[l][2]
		var d3: Variant = desde.get(l, Vector2(0.95, 0.75) if plana else Vector2(0.7, 0.45))
		var de := Vector2(d3.x, d3.y)
		var pm := INF
		var mejor := Quaternion.IDENTITY
		var antes: Array = _fi.get(l, [])
		for sg in ([-1.0] if plana else [1.0, -1.0]):
			var r0 := Quaternion(f, a * sg) if f.dot(a * sg) > -0.999 else Quaternion(ab, PI)
			for i in 24:
				var r := Quaternion(a, TAU * i / 24.0) * r0
				var v := r * co
				var an := v.angle_to(w)
				var c := maxf(0.0, (codo if plana else codo * 0.72) - an) * 3.0 + maxf(0.0, an - 1.25) * (0.0 if plana else 2.2) + maxf(0.0, an - 1.75) * 4.0 - v.dot(ab) * de.x - v.dot(fu) * de.y + (0.0 if desde.has(l) else maxf(0.0, 0.1 - v.dot(ab)) * 2.5) + maxf(0.0, 0.1 - v.dot(fu)) * 2.5 + maxf(0.0, (r * np).dot(w) + 0.05) * 1.6
				if not antes.is_empty():
					c += (antes[0] as Quaternion).angle_to(r) * 0.12
				if c < pm:
					pm = c
					mejor = r
		if antes.is_empty():
			_fi[l] = [mejor]
		else:
			_fi[l][0] = (antes[0] as Quaternion).slerp(mejor, 0.14)
			# el mango manda: lo que falte por girar no puede sacarlo del puño
			var z := (_fi[l][0] as Quaternion) * f
			var q: Vector3 = a if z.dot(a) > 0.0 and not plana else -a
			if (mejor * f).dot(q) > 0.0:          # (si va a cogerlo del revés, la mano se suelta y da la vuelta: corregirla la dejaba atascada)
				_fi[l][0] = Quaternion(z, q) * (_fi[l][0] as Quaternion)
			else:
				_fi[l][0] = (_fi[l][0] as Quaternion).slerp(mejor, 0.12)
		var pe := float(fija[l][1])
		var re := Quaternion.IDENTITY.slerp(_fi[l][0], pe)
		var g := sk.get_bone_global_pose(ba)
		sk.set_bone_global_pose(ba, Transform3D(Basis(re) * g.basis, m + re * (g.origin - m)))
		# la mano se queda como está y la muñeca se dobla lo que da de sí, para que el antebrazo venga de quien mira
		var gm := sk.get_bone_global_pose(bh)
		var v1 := (sk.get_bone_global_pose(sk.find_bone("mixamorig_%sForeArm" % l)).origin - gm.origin).normalized()
		var q1 := v1
		if plana:
			var hx := (gm.origin - sk.get_bone_global_pose(sk.find_bone("mixamorig_%sHandMiddle1" % l)).origin).normalized()
			q1 = (hx * 0.85 + a * 0.5 + w * 0.15).normalized()
		elif v1.angle_to(w) > 1.3:
			q1 = v1.slerp(w, minf(0.42, v1.angle_to(w) - 1.3) / v1.angle_to(w))
		var qd := Quaternion.IDENTITY.slerp(Quaternion(v1, q1), pe)
		g = sk.get_bone_global_pose(ba)
		sk.set_bone_global_pose(ba, Transform3D(Basis(qd) * g.basis, m + qd * (g.origin - m)))
		sk.set_bone_global_pose(bh, gm)

	## Dos dedos: el antebrazo viene de abajo y de fuera, y la mano sigue recta hasta la punta (con la muñeca doblada, el puño de la manga la tapa).
	func _a_pinza(sk: Skeleton3D, l: String, bh: int, ba: int) -> void:
		var pe := float(fija[l][1])
		var m := sk.get_bone_global_pose(bh).origin
		var w := ((ojo[l][0] as Vector3) - (fija[l][0] as Vector3)).normalized()
		var u := (sk.get_bone_global_pose(sk.find_bone("mixamorig_%sForeArm" % l)).origin - m).normalized()
		var d3: Variant = desde.get(l, Vector2(0.9, 0.75))
		var abre := (d3 as Vector3).z if d3 is Vector3 else PINZA_A      # el tercer número: cuánto se abre el antebrazo de la línea de los ojos (1,5 = tumbado)
		var de := Vector2(d3.x, d3.y)
		var lado := (ojo[l][1] as Vector3) * de.x + (ojo[l][2] as Vector3) * de.y
		lado = (lado - w * lado.dot(w)).normalized()
		var q := Quaternion.IDENTITY.slerp(Quaternion(u, (w * cos(abre) + lado * sin(abre)).normalized()), pe)
		var g := sk.get_bone_global_pose(ba)
		sk.set_bone_global_pose(ba, Transform3D(Basis(q) * g.basis, m + q * (g.origin - m)))
		var gm := sk.get_bone_global_pose(bh)
		var hx := (sk.get_bone_global_pose(sk.find_bone("mixamorig_%sHandMiddle1" % l)).origin - gm.origin).normalized()
		var fd := (gm.origin - sk.get_bone_global_pose(sk.find_bone("mixamorig_%sForeArm" % l)).origin).normalized()
		var h2 := Quaternion.IDENTITY.slerp(Quaternion((fd * 0.8 - w * PINZA_W).normalized(), float(rueda.get(l, 0.0))) * Quaternion(hx, (fd * 0.8 - w * PINZA_W).normalized()), pe)
		sk.set_bone_global_pose(bh, Transform3D(Basis(h2) * gm.basis, gm.origin))
	const PINZA_A := 1.12
	const PINZA_W := 0.35

func _ready() -> void:
	datos = JSON.parse_string(FileAccess.get_file_as_string(RUTA + "piezas.json"))
	var g: Node3D = (load(RUTA + "brazos.glb") as PackedScene).instantiate()
	add_child(g)
	rotation = Vector3(0, PI, 0)
	position = -(basis * Vector3(datos.ojos[0], datos.ojos[1], datos.ojos[2]))
	_base = transform
	esqueleto = g.find_children("*", "Skeleton3D", true, false)[0]
	anim = g.find_children("*", "AnimationPlayer", true, false)[0]
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		var es_mano: bool = m.name.begins_with("brazo")
		var ma := _material("mano" if es_mano else "manga")
		m.set_surface_override_material(0, ma)
		if es_mano:
			piel["Left" if m.name.contains("izq") else "Right"] = ma
	for l in ["Left", "Right"]:
		var b := BoneAttachment3D.new()
		esqueleto.add_child(b)
		b.bone_name = "objeto_" + l
		var ag := Node3D.new()             # el agarre: dónde va la cosa según cómo la coge esa mano
		b.add_child(ag)
		_hueco[l] = ag
	_separa()
	ajuste = Ajuste.new()
	esqueleto.add_child(ajuste)
	for l in ["Left", "Right"]:
		ajuste.soga[l] = agarre("soga", l)
	_soga = MeshInstance3D.new()
	esqueleto.add_child(_soga)
	_soga.visible = false
	esqueleto.skeleton_updated.connect(_dibuja_soga)
	if OS.get_environment("GW_SIN_ASOMA") == "":
		esqueleto.skeleton_updated.connect(_asoma_tick)
	_capa(g)
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or m.get_surface_override_material_count() == 0:
			continue
		var l := "Left" if m.name.contains("izq") else "Right"
		(_piezas[l] as Array).append(m)
		(_mats[l] as Array).append(m.get_surface_override_material(0))
	# su luz: la que rebota de donde da la linterna (de delante y de arriba) y un resto frío del otro lado. Dos bombillas a dos metros, sin caída, que
	# solo dan a su capa. Eran dos soles (DirectionalLight3D): a un sol lo calcula cada punto de la pantalla aunque no le dé, y entre los dos se llevaban
	# más de un tercio de lo que tardaba la gráfica en pintar la casa (medido en un Mac M1 el 30 de diciembre de 2026)
	for q in [[Vector3(-48, 28, 0), Color(1.0, 0.89, 0.76), 0.55], [Vector3(-20, -115, 0), Color(0.62, 0.72, 0.9), 0.2]]:
		var l := OmniLight3D.new()
		l.light_cull_mask = 1 << 19
		l.light_color = q[1]
		l.light_energy = q[2]
		l.light_specular = 0.5
		l.omni_range = 5.0
		l.omni_attenuation = 0.0
		l.shadow_enabled = false
		get_parent().add_child(l)
		l.position = Vector3(0, -0.22, -0.42) + Basis.from_euler((q[0] as Vector3) * PI / 180.0).z * 2.0
		luces.append(l)

## El brazo que no asoma a la vista no se dibuja: son 22.000 triángulos cada uno, y con la linterna en la izquierda el derecho cuelga fuera.
const GORDO := 0.14                     # metros alrededor del hueso
var _piezas := {"Left": [], "Right": []}
var asoma := {"Left": true, "Right": true}
func _asoma_tick() -> void:
	var cam := get_parent() as Camera3D
	if cam == null or not is_visible_in_tree():
		return
	var pl := cam.get_frustum()
	var a := esqueleto.global_transform
	for l: String in _piezas:
		var si := not cam.current
		var h := []
		for n in ["Arm", "ForeArm", "Hand", "HandMiddle3", "HandThumb3"]:
			h.append(a * esqueleto.get_bone_global_pose(esqueleto.find_bone("mixamorig_%s%s" % [l, n])).origin)
		for q in [[0, 1, 5], [1, 2, 5], [2, 3, 3], [2, 4, 2]]:
			for i in int(q[2]) + 1:
				if si:
					break
				var p: Vector3 = (h[q[0]] as Vector3).lerp(h[q[1]], float(i) / float(q[2]))
				var fuera := false
				for k in range(2, 6):
					fuera = fuera or (pl[k] as Plane).distance_to(p) > GORDO
				si = not fuera
		if si != asoma[l]:
			asoma[l] = si
			for m: MeshInstance3D in _piezas[l]:
				m.visible = si

## Los brazos y lo que llevan van en su capa: los alumbran sus propias luces (la linterna, a medio metro, los quemaría).
func _capa(n: Node) -> void:
	for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
		g.layers = 1 << 19
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.extra_cull_margin = 16384.0
		g.ignore_occlusion_culling = true      # pegada a una puerta, la llave la tapaba el muro
		g.lod_bias = 128.0        # nunca simplificado: en el teléfono la llave desaparecía

## Las manos se dibujan delante de paredes, puertas y muebles (su profundidad encogida hacia la cámara), así nunca se ven cortadas por ellos.
## Al tocar algo de verdad (un pomo, una llave en la mesa) vuelven a su profundidad: los dedos rodean la cosa.
const Z_DELANTE := 0.28
var delante := false        # en un hueco estrecho (una ventana), el brazo no se corta con el marco
var _mats := {"Left": [], "Right": []}      # los del brazo
var _mats_cosa := {"Left": [], "Right": []} # los de lo que lleva
var _z := {"Left": 1.0, "Right": 1.0}
func _pon_z(m: Material, z: float) -> void:
	if m is BaseMaterial3D:
		(m as BaseMaterial3D).use_z_clip_scale = true
		(m as BaseMaterial3D).z_clip_scale = z
	elif m is ShaderMaterial:
		(m as ShaderMaterial).set_shader_parameter("z_delante", z)

## Los materiales de una pieza son de la casa: los de la mano van en copia.
func _suyos(l: String, c: Node3D) -> void:
	_mats_cosa[l] = []
	var ya := {}
	for m: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		if m.material_override is BaseMaterial3D:
			m.material_override = _copia(m.material_override, ya, l)
			continue
		for i in m.mesh.get_surface_count():
			var o := m.get_active_material(i)
			if o is BaseMaterial3D:
				m.set_surface_override_material(i, _copia(o, ya, l))

## Una de cada cosa, vestida como cuando va en la mano (la pide calienta.gd, para que esté preparada antes de cogerla).
func muestra(k: String) -> Node3D:
	var era: Array = _mats_cosa["Left"]
	var c := pieza(k)
	_suyos("Left", c)
	_mats_cosa["Left"] = era
	return c

func _copia(o: Material, ya: Dictionary, l: String) -> Material:
	if not ya.has(o):
		ya[o] = o.duplicate()
		_pon_z(ya[o], _z[l])
		(_mats_cosa[l] as Array).append(ya[o])
	return ya[o]

func _z_tick(delta: float) -> void:
	var q := {}
	for l: String in _z:
		var mia: bool = _cosa.has(l) and (_mats_cosa[l] as Array).is_empty()      # lleva la cosa de verdad: los dos a la misma profundidad
		q[l] = Z_DELANTE if delante and ajuste.fija.has(l) else 1.0 if _meta.has(l) or mia or ancla != null or ajuste.palma.has(l) or ajuste.fija.has(l) else Z_DELANTE
	if _soga.visible:
		q = {"Left": 1.0, "Right": 1.0}
	elif gesto.has("Left") and gesto.get("Left") == gesto.get("Right"):
		q["Left"] = maxf(q["Left"], q["Right"])
		q["Right"] = q["Left"]
	for l: String in _z:
		if is_equal_approx(_z[l], q[l]):
			continue
		_z[l] = move_toward(_z[l], q[l], delta * 5.0)
		for m: Material in _mats[l]:
			_pon_z(m, _z[l])
		for m: Material in _mats_cosa[l]:
			_pon_z(m, _z[l])

var piel := {}                         # lado -> su piel (la sangre, el agua)
func _material(f: String) -> Material:
	if f == "mano":
		var p := ShaderMaterial.new()
		p.shader = load(RUTA + "mano.gdshader")
		p.set_shader_parameter("t_color", load(RUTA + "mano.webp"))
		p.set_shader_parameter("t_normal", load(RUTA + "mano_n.webp"))
		p.set_shader_parameter("t_rug", load(RUTA + "mano_r.webp"))
		p.set_shader_parameter("t_sangre", load(RUTA + "mano_sangre.webp"))
		p.set_shader_parameter("t_marca", load(RUTA + "mano_marca.webp"))
		return p
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(RUTA + f + ".webp")
	m.normal_enabled = true
	m.normal_texture = load(RUTA + f + "_n.webp")
	m.normal_scale = 1.3
	m.albedo_color = Color(0.84, 0.78, 0.74) if f == "mano" else Color(0.8, 0.8, 0.8)
	m.roughness = 1.0
	m.roughness_texture = load(RUTA + f + "_r.webp")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.metallic_specular = 0.35 if f == "mano" else 0.2
	if f == "manga":
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## Cada brazo con su reproductor: las mismas animaciones, cada una con las pistas de su lado.
func _separa() -> void:
	anim_d = AnimationPlayer.new()
	anim.get_parent().add_child(anim_d)
	anim_d.root_node = anim.root_node
	var lib := anim.get_animation_library("")
	var li := AnimationLibrary.new()
	var ld := AnimationLibrary.new()
	for n in lib.get_animation_list():
		for par in [[li, "Right"], [ld, "Left"]]:
			var a: Animation = lib.get_animation(n).duplicate(true)
			for i in range(a.get_track_count() - 1, -1, -1):
				if String(a.track_get_path(i)).contains(par[1]):
					a.remove_track(i)
			a.loop_mode = Animation.LOOP_LINEAR if datos.animaciones.get(n, {"lazo": 1}).get("lazo", 0) else Animation.LOOP_NONE
			(par[0] as AnimationLibrary).add_animation(n, a)
	anim.remove_animation_library("")
	anim.add_animation_library("", li)
	anim_d.add_animation_library("", ld)
	anim.animation_finished.connect(func(n): _acaba("Left", n))
	anim_d.animation_finished.connect(func(n): _acaba("Right", n))

func _acaba(l: String, n: String) -> void:
	if gesto.get(l, "") == n:
		_eventos()
		gesto.erase(l)
		_meta.erase(l)
		var sig: String = datos.animaciones[n].get("sigue", {}).get(l, "")
		if sig != "":
			sosten[l] = sig
		elif sosten.has(l) and not datos.animaciones[n].has("silla"):
			sosten.erase(l)
		gesto_fin.emit(l, n)

## Una acción (coger, abrir, encender…): cada mano que participa la hace y la otra sigue a lo suyo. Al acabar vuelve a la postura del cuerpo.
## `mundo`: el sitio de verdad de lo que toca (el pomo, la llave en la mesa, el suelo): la mano va ahí.
## `cosa`: lo que coge de la mesa; al cerrar los dedos se esconde y sigue en la mano desde donde estaba.
func haz(n: String, mezcla := 0.16, vel := 1.0, mundo = Vector3.INF, cosa: Node3D = null) -> void:
	for l in datos.animaciones.get(n, {}).get("manos", ["Right"]):
		var a := anim if l == "Left" else anim_d
		gesto[l] = n
		_t_gesto[n] = -1.0
		a.speed_scale = 1.0
		ajuste.mezcla(l, mezcla)
		a.play(n, 0.0, vel)
		var lle: Dictionary = datos.animaciones[n].get("lleva", {})
		if lle.has(l):
			_lleva(l, String(lle[l]))
		if cosa:
			_deja[l] = [cosa, n]
		if (mundo is Node3D or mundo != Vector3.INF) and datos.animaciones[n].has("alcance"):
			_meta[l] = [mundo, n]

## Llevar una mano a un punto del mundo y dejarla ahí (la sierra, lo que se hace con el dedo): peso 0..1. Lo llama cada fotograma quien la usa.
## Dónde está de verdad un hueso (en el mundo), después de todos los ajustes: preguntarlo fuera del modificador da el sitio de antes.
var _vis := {}
func hueso(n: String) -> Vector3:
	if not _vis.has(n):
		_vis[n] = esqueleto.get_bone_global_pose(esqueleto.find_bone(n)).origin
		if not esqueleto.skeleton_updated.is_connected(_mira_huesos):
			esqueleto.skeleton_updated.connect(_mira_huesos)
	return esqueleto.global_transform * (_vis[n] as Vector3)
func _mira_huesos() -> void:
	for n: String in _vis:
		_vis[n] = esqueleto.get_bone_global_pose(esqueleto.find_bone(n)).origin

func a_punto(l: String, p: Vector3, peso: float, eje := Vector3.ZERO) -> void:
	var cam: Node3D = get_parent()
	p = cam.global_position + (p - cam.global_position).limit_length(0.68)      # no más allá de lo que da el brazo
	var inv := esqueleto.global_transform.affine_inverse()
	ajuste.fija[l] = [inv * p, peso, (_hueco[l] as Node3D).position]
	if eje != Vector3.ZERO:
		ajuste.eje[l] = (inv.basis * eje).normalized()
	else:
		ajuste.eje.erase(l)
	ajuste.ojo[l] = [inv * cam.global_position, (inv.basis * -cam.global_basis.y).normalized(), (inv.basis * cam.global_basis.x).normalized() * (1.0 if l == "Right" else -1.0)]

## Apoyar la palma en una pared: el punto y la normal en el mundo, y cuánto (0 en el aire, 1 plana en ella). La animación es «apoya».
func en_pared(l: String, p: Vector3, n: Vector3, peso: float) -> void:
	if peso <= 0.0:
		ajuste.palma.erase(l)
		return
	var d: Dictionary = datos.animaciones["apoya"]["palma"]
	var inv := esqueleto.global_transform.affine_inverse()
	var mio := (global_transform.affine_inverse() * esqueleto.global_transform).affine_inverse() * _base.affine_inverse()      # de la cámara al esqueleto
	ajuste.palma[l] = [inv * (p + n * 0.002), (inv.basis * n).normalized(), peso, mio * Vector3(d.p[0], d.p[1], d.p[2]), (mio.basis * Vector3(d.n[0], d.n[1], d.n[2])).normalized()]

## Dejar algo: coger al revés. La mano lo saca, llega al sitio, abre los dedos y vuelve. Devuelve el segundo en que lo suelta.
func deja(nodo: Node3D, mundo: Vector3, vel := 1.5) -> float:
	var n := "coge_grande"
	propia["Right"] = nodo
	gesto["Right"] = n
	_que["Right"] = ""
	_lleva("Right", "botella")
	ajuste.mezcla("Right", 0.15)
	anim_d.speed_scale = 1.0
	anim_d.play(n, 0.0, -vel, true)
	_meta["Right"] = [mundo, n]
	return (float(datos.animaciones[n].segundos) - 0.60) / vel

func pone(n: String, mezcla := 0.25) -> void:
	postura = n
	for l in _hueco:
		if gesto.has(l):
			continue
		var a := anim if l == "Left" else anim_d
		if a.has_animation("p_" + n):
			ajuste.mezcla(l, mezcla)
			a.play("p_" + n, 0.0)
		_lleva(l, String(datos.posturas.get(n, {}).get(l, "")))

func agarre(k: String, l: String) -> Transform3D:
	var q: Dictionary = datos.agarres[k][l]
	var b: Array = q.base
	return Transform3D(Basis(Vector3(b[0][0], b[0][1], b[0][2]), Vector3(b[1][0], b[1][1], b[1][2]), Vector3(b[2][0], b[2][1], b[2][2])), Vector3(q.sitio[0], q.sitio[1], q.sitio[2]))

## El modelo de una cosa, colocado como va en el hueso que la lleva.
func pieza(k: String) -> Node3D:
	var q: Dictionary = datos.piezas[k]
	var o: Node3D = (load("res://" + q.modelo) as PackedScene).instantiate()
	ZarekMateriales.arreglar(o)          # (aquí y no solo cuando la historia pone una igual: si no, a media partida cambiaba de sombreado)
	var c := Node3D.new()
	c.add_child(o)
	var b: Array = q.base
	c.transform = Transform3D(Basis(Vector3(b[0][0], b[0][1], b[0][2]), Vector3(b[1][0], b[1][1], b[1][2]), Vector3(b[2][0], b[2][1], b[2][2])), Vector3(q.sitio[0], q.sitio[1], q.sitio[2]))
	c.set_meta("sitio", c.transform)
	if k == "cepo":                       # el modelo viene sin textura
		for m: MeshInstance3D in o.find_children("*", "MeshInstance3D", true, false):
			m.material_override = oxido()
	return c

func _lleva(l: String, k: String) -> void:
	if _que.get(l, "") == k and not (k != "" and propia.has(l)):
		return
	_que[l] = k
	if _cosa.has(l):
		if is_instance_valid(_cosa[l]):        # coger dos cosas seguidas dejaba aquí una ya borrada, y el juego se cerraba
			_cosa[l].queue_free()
		_cosa.erase(l)
	_mats_cosa[l] = []
	if datos.agarres.has(k):
		_hueco[l].transform = agarre(k, l)
	if k == "" or not datos.piezas.has(k):
		return
	if propia.has(l) and k != "linterna":
		var mia: Node3D = propia[l] if is_instance_valid(propia[l]) else null
		propia.erase(l)
		if mia == null:
			return
		var g := mia.global_transform if mia.is_inside_tree() else Transform3D.IDENTITY
		var de_mesa := mia.is_inside_tree()
		if mia.get_parent():
			mia.get_parent().remove_child(mia)
		_hueco[l].add_child(mia)
		mia.transform = mia.get_meta("sitio", Transform3D.IDENTITY)
		_cosa[l] = mia
		_capa(mia)
		if de_mesa:      # de como estaba en la mesa a como va en la mano
			_desde[l] = [g * (mia.get_meta("sitio", Transform3D.IDENTITY) as Transform3D).affine_inverse(), 0.0]
		return
	var c := pieza(k)
	_hueco[l].add_child(c)
	_cosa[l] = c
	_capa(c)
	_suyos(l, c)

## Cada fotograma: respirar, andar o correr al mismo compás que la cabeza y los pasos de Evan, y los brazos con su peso al girar la vista.
func tick(delta: float, pl: AetherPlayerFP) -> void:
	var v := Vector2(pl.velocity.x, pl.velocity.z).length()
	var quiere := "corre" if pl.running and v > 3.0 else ("anda" if v > 0.5 else "quieto")
	# un ciclo de «anda» y «corre» son dos zancadas en dos segundos; una zancada es una vuelta de _bob (la cabeza baja con cada pie)
	var fase := fposmod(pl._bob / TAU, 2.0)
	ajuste.pasa(delta)
	ajuste.t += delta
	_eventos()
	var era := postura
	postura = quiere
	_cansado = move_toward(_cansado, 1.0 if quiere == "corre" else 0.0, delta * (0.25 if quiere == "corre" else 0.10))
	# al guardarse la linterna (o si no la tiene) el brazo baja con ella y sube vacío; al sacarla, al revés
	if guardada != libres and ancla == null and not gesto.has("Left") and not sosten.has("Left") and _guarda >= 1.0:
		libres = guardada
		_lleva("Left", "" if libres else "linterna")
	for l in _hueco:
		if gesto.has(l):
			continue
		var a := anim if l == "Left" else anim_d
		var q0: String = sosten.get(l, ("t_" + quiere) if libres and ancla == null else quiere)
		if a.current_animation != q0:
			ajuste.mezcla(l, 0.0 if era == "" else (0.45 if quiere == "quieto" else 0.32))
			a.play(q0, 0.0)
			_lleva(l, String(datos.animaciones.get(q0, {}).get("lleva", datos.posturas.get(q0, {})).get(l, "")))
			if q0 in [quiere, "t_" + quiere] and quiere != "quieto":
				a.seek(fase, false)
		if quiere == "quieto" or not q0 in [quiere, "t_" + quiere]:
			a.speed_scale = lerpf(1.0, 2.6, _cansado)
		else:
			var falta := wrapf(fase - a.current_animation_position, -1.0, 1.0)
			a.speed_scale = clampf((1.9 if pl.running else 1.35) + falta * 5.0, 0.2, 4.0)
	_a_oscuras = move_toward(_a_oscuras, 1.0 if libres else 0.0, delta * 1.5)
	# la vista se acostumbra a la oscuridad (sube la exposición): su luz baja a la vez para que las manos no se quemen
	for i in luces.size():
		luces[i].light_energy = [0.526, 0.116][i] * pow(1.35 / maxf(0.4, exposicion), 0.9) * lerpf(1.0, 0.62, minf(1.0, _a_oscuras)) * claro
	for l in _desde.keys():
		_desde[l][1] += delta
		var w := smoothstep(0.0, 0.22, float(_desde[l][1]))
		if not _cosa.has(l) or w >= 1.0:
			if _cosa.has(l):
				_cosa[l].transform = _cosa[l].get_meta("sitio")
			_desde.erase(l)
			continue
		var g0: Transform3D = (_desde[l][0] as Transform3D) * (_cosa[l].get_meta("sitio") as Transform3D)
		var h0: Transform3D = (_hueco[l].global_transform as Transform3D) * (_cosa[l].get_meta("sitio") as Transform3D)
		_cosa[l].global_transform = g0.interpolate_with(h0, w)
	# lo que sostiene una mano sube y baja con los pasos (menos que la linterna: va con cuidado)
	for l in _hueco:
		var v3 := Vector3.ZERO
		if sosten.has(l) and not gesto.has(l) and quiere != "quieto" and ancla == null:
			var k := 0.016 if quiere == "corre" else 0.007
			v3 = Vector3(sin(pl._bob) * k, cos(pl._bob * 2.0) * k * 0.8, cos(pl._bob) * k)
		if _meta.has(l):
			v3 += _alcance(l)
		_vaiven[l] = (_vaiven.get(l, Vector3.ZERO) as Vector3).lerp(v3, 1.0 if _meta.has(l) else minf(1.0, delta * 10.0))
		ajuste.mueve[l] = _vaiven[l]
	# pegado a una puerta o a una pared, la linterna se recoge hacia el pecho (si no, la atravesaría)
	if _cristal0 == Vector3.ZERO:
		_cristal0 = Vector3(-0.09, -0.16, -0.60)
	var cam: Node3D = get_parent()
	var falta := 0.0
	if ancla == null and _que.get("Left", "") == "linterna":
		# al cristal, a su izquierda y al antebrazo: con uno solo, el marco de una puerta pasaba por en medio de la mano
		for q: Vector3 in [_cristal0, _cristal0 + Vector3(-0.13, 0.0, 0.03), Vector3(-0.27, -0.26, -0.40)]:
			var largo := q.length()
			var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + cam.global_basis * q.normalized() * (largo + 0.2), 1 | GwOido.CAPA, [pl.get_rid()]))
			if not r.is_empty():
				falta = maxf(falta, clampf(largo + 0.07 - cam.global_position.distance_to(r["position"]), 0.0, 0.22))
	_recoge = lerpf(_recoge, falta, 1.0 - exp(-delta * (11.0 if falta > _recoge else 4.0)))
	if _recoge > 0.002:
		var atras := cam.global_basis * Vector3(-0.08, -0.62, 0.72) * _recoge
		ajuste.mueve["Left"] = ajuste.mueve["Left"] + esqueleto.global_basis.inverse() * atras
	# la mano que no lleva la linterna: igual, hacia el pecho antes de tocar la pared o la puerta
	for l: String in _hueco:
		var fa := 0.0
		if ancla == null and not gesto.has(l) and not _meta.has(l) and not ajuste.palma.has(l) and not ajuste.fija.has(l) and _que.get(l, "") != "linterna":
			for b: String in ["HandMiddle3", "HandThumb3", "Hand", "ForeArm"]:
				var i := esqueleto.find_bone("mixamorig_" + l + b)
				if i < 0:
					continue
				var p := cam.global_transform.affine_inverse() * (esqueleto.global_transform * esqueleto.get_bone_global_pose(i).origin)      # la de la animación, sin apartar
				if p.z > -0.12:
					continue
				var largo := p.length()
				var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + cam.global_basis * p.normalized() * (largo + 0.2), 1 | GwOido.CAPA, [pl.get_rid()]))
				if not r.is_empty():
					fa = maxf(fa, clampf(largo + 0.06 - cam.global_position.distance_to(r["position"]), 0.0, 0.32))
		var re: float = _recoge_l.get(l, 0.0)
		re = lerpf(re, fa, 1.0 - exp(-delta * (13.0 if fa > re else 4.0)))
		_recoge_l[l] = re
		if re > 0.002:
			var at := cam.global_basis * Vector3(-0.10 if l == "Left" else 0.10, -0.55, 0.80) * re
			ajuste.mueve[l] = ajuste.mueve[l] + esqueleto.global_basis.inverse() * at
	_z_tick(delta)
	# apagada, se la guarda: el brazo baja y la linterna se queda en el bolsillo hasta que la vuelve a encender
	_guarda = move_toward(_guarda, 1.0 if (guardada != libres or oculta_izq) and not gesto.has("Left") and not sosten.has("Left") and ancla == null else 0.0, delta * 3.2)
	if _guarda > 0.001:
		var gk := smoothstep(0.0, 1.0, _guarda)
		ajuste.mueve["Left"] = ajuste.mueve["Left"] + esqueleto.global_basis.inverse() * (cam.global_basis * Vector3(-0.06, -0.44, 0.10)) * gk
	if _cosa.has("Left") and _que.get("Left", "") == "linterna":
		_cosa["Left"].visible = _guarda < 0.9
	# el peso de los brazos: un muelle que se queda atrás al girar, se pasa un poco y vuelve
	var ahora := Vector2(pl._yaw, pl._pitch)
	if _antes == Vector2.ZERO:
		_antes = ahora
	var vel := Vector2(wrapf(ahora.x - _antes.x, -PI, PI), ahora.y - _antes.y) / maxf(delta, 0.001)
	_antes = ahora
	var meta := Vector2(clampf(-vel.x * 0.030, -0.075, 0.075), clampf(-vel.y * 0.026, -0.05, 0.05))
	var h := delta / 3.0
	for i in 3:
		_vgiro += ((meta - _giro) * 130.0 - _vgiro * 15.0) * h
		_giro += _vgiro * h
	var q := Basis.from_euler(Vector3(_giro.y, _giro.x, -_giro.x * 0.55))
	if ancla != null:
		global_transform = (ancla as Transform3D) * _base
		return
	transform = Transform3D(q, Vector3(_giro.x * 0.10, -absf(_giro.x) * 0.10, 0)) * _base

## El cristal de la linterna, en el mundo, y cuánto se ha torcido respecto a la mirada (para que la luz siga a la mano).
func luz_linterna() -> Transform3D:
	var h: Node3D = _hueco["Left"]
	var cam: Node3D = get_parent()
	var eje := (cam.global_basis.inverse() * h.global_basis.z).normalized()
	var reposo := Vector3(0.17, 0.12, -1.0).normalized()
	var tuerce := Quaternion.IDENTITY.slerp(Quaternion(reposo, eje), 0.55)
	return Transform3D(cam.global_basis * Basis(tuerce), h.global_position + h.global_basis.z.normalized() * 0.16)

## [segundo, lado, qué]: «lleva:cerilla» pone eso en la mano, «suelta» la deja vacía; lo demás se avisa con la señal `evento`.
func _eventos() -> void:
	var vistos := {}
	for l in gesto:
		var n: String = gesto[l]
		if vistos.has(n):
			continue
		vistos[n] = true
		if (anim if l == "Left" else anim_d).get_playing_speed() < 0.0:
			continue
		var t: float = (anim if l == "Left" else anim_d).current_animation_position
		var antes: float = _t_gesto.get(n, -1.0)
		if t < antes:
			antes = -1.0
		for e in datos.animaciones[n].get("eventos", []):
			if float(e[0]) > antes and float(e[0]) <= t:
				var q := String(e[2])
				if q.begins_with("lleva:"):
					_lleva(e[1], q.trim_prefix("lleva:"))
					if _deja.has(e[1]) and _deja[e[1]][1] == n:
						_desde[e[1]] = [(_deja[e[1]][0] as Node3D).global_transform, 0.0]
						(_deja[e[1]][0] as Node3D).visible = false
						_deja.erase(e[1])
				elif q == "suelta":
					_lleva(e[1], "")
				evento.emit(q)
		_t_gesto[n] = t

## Cuánto hay que mover el brazo para que la mano llegue al sitio de verdad. alcance = [x, y, z en la cámara, llega, suelta]: crece al ir y decrece al volver.
func _alcance(l: String) -> Vector3:
	var a: Array = datos.animaciones[_meta[l][1]]["alcance"]
	var t: float = (anim if l == "Left" else anim_d).current_animation_position
	var fin: float = float(datos.animaciones[_meta[l][1]].segundos)
	var k := smoothstep(0.0, float(a[3]) * 0.92, t) * (1.0 - smoothstep(float(a[4]), minf(fin, float(a[4]) + 0.5), t))
	var cam: Node3D = get_parent()
	if _meta[l][0] is Node3D and not is_instance_valid(_meta[l][0]):
		return Vector3.ZERO
	var falta: Vector3 = (_meta[l][0].global_position if _meta[l][0] is Node3D else _meta[l][0] as Vector3) - cam.to_global(Vector3(a[0], a[1], a[2]))
	falta = falta.limit_length(float(datos.animaciones[_meta[l][1]].get("tope", 0.30)))      # más allá no llega un brazo: el resto lo pone el cuerpo (GwManos)
	return esqueleto.global_basis.inverse() * falta * k

## La cuerda de mano a mano: tres cordones retorcidos que cuelgan si las manos están cerca y se tensan al separarlas.
func _dibuja_soga() -> void:
	var si: bool = _que.get("Left", "") == "soga" and _que.get("Right", "") == "soga"
	_soga.visible = si
	if not si:
		return
	var inv := _soga.global_transform.affine_inverse()
	var a: Transform3D = inv * _hueco["Left"].global_transform
	var b: Transform3D = inv * _hueco["Right"].global_transform
	var abajo := (inv.basis * Vector3.DOWN).normalized()
	var za := a.basis.z.normalized()
	var zb := b.basis.z.normalized()
	var d := a.origin.distance_to(b.origin)
	var cae := maxf(0.0, 0.27 - d) * 0.45
	var c := Curve3D.new()
	c.bake_interval = 0.006
	c.add_point(a.origin - za * 0.10 + abajo * 0.11, Vector3.ZERO, za * 0.02 - abajo * 0.03)
	c.add_point(a.origin - za * 0.045 + abajo * 0.004, -za * 0.02 + abajo * 0.02, za * 0.02)
	c.add_point(a.origin + za * 0.045, -za * 0.03, za * (0.02 + cae))
	c.add_point((a.origin + b.origin) * 0.5 + abajo * cae, (a.origin - b.origin) * 0.16, (b.origin - a.origin) * 0.16)
	c.add_point(b.origin + zb * 0.045, zb * (0.02 + cae), -zb * 0.03)
	c.add_point(b.origin - zb * 0.045 + abajo * 0.004, zb * 0.02, -zb * 0.02 + abajo * 0.02)
	c.add_point(b.origin - zb * 0.10 + abajo * 0.13, -zb * 0.02 - abajo * 0.03, Vector3.ZERO)
	var p := c.get_baked_points()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u := Vector3(0.3, 0.2, 0.9)
	var largo := 0.0
	var filas: Array = [[], [], []]
	for i in p.size():
		var t := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		u = (u - t * u.dot(t)).normalized()
		var w := t.cross(u)
		if i > 0:
			largo += p[i].distance_to(p[i - 1])
		for k in 3:
			var an := TAU * (largo / 0.024 + k / 3.0)
			var fuera := u * cos(an) + w * sin(an)
			var lado := t.cross(fuera)
			var f: Array = []
			for j in 5:
				var e := TAU * j / 5.0
				var n := fuera * cos(e) + lado * sin(e)
				f.append([p[i] + fuera * 0.0038 + n * 0.0036, n, 0.32 + 0.68 * clampf((cos(e) + 0.55) / 1.55, 0.0, 1.0)])
			filas[k].append(f)
	for k in 3:
		for i in p.size() - 1:
			for j in 5:
				var j2 := (j + 1) % 5
				for q: Array in [filas[k][i][j], filas[k][i + 1][j], filas[k][i + 1][j2], filas[k][i][j], filas[k][i + 1][j2], filas[k][i][j2]]:
					st.set_color(Color(0.36, 0.27, 0.165) * float(q[2]))
					st.set_normal(q[1])
					st.add_vertex(q[0])
	_soga.mesh = st.commit()
	if _soga.material_override == null:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.95
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_soga.material_override = m
		_capa(_soga.get_parent())

static func oxido() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://greywood/texturas/pbr/Rust009/color.jpg")
	m.albedo_color = Color(0.30, 0.285, 0.28)
	m.roughness = 0.62
	m.metallic = 0.7
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 3.0
	return m

## Dónde queda el hueso que lleva las cosas en el segundo t de una animación (en la cámara): para poner delante lo que va a coger.
func mano_en(n: String, t: float, k: String, l := "Right") -> Transform3D:
	var a := anim if l == "Left" else anim_d
	a.play(n, 0.0)
	a.seek(t, true)
	a.advance(0.0)
	return _base * (global_transform.affine_inverse() * esqueleto.global_transform) * esqueleto.get_bone_global_pose(esqueleto.find_bone("objeto_" + l)) * agarre(k, l)
