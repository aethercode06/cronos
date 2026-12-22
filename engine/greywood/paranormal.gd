extends Node3D
class_name GwParanormal
## Cosas de la casa que se mueven solas, a la vista de Evan (lo pidió el usuario: la mecedora, el velocípedo de niño, la
## bicicleta, la silla que flota y da vueltas…). Son objetos de verdad: se quedan donde acaban y se pueden encontrar luego.
## - triciclo: sale de donde no lo ves, pedaleando solo, y cruza por delante o viene hasta tus pies y toca el timbre.
## - bicicleta: pasa tambaleándose (también fuera, alrededor de la casa) y al final cae de lado con la rueda girando.
## - silla_ruedas: una de las viejas rueda despacio hacia ti y se para mirándote.
## - pelota: baja la escalera botando, o rueda hasta tus pies desde lo oscuro.
## - silla: se levanta del suelo, da vueltas cada vez más deprisa y sale despedida.
## - mecedora: mecedoras y caballitos se mecen solos y se paran en seco si te acercas.
## - platos, cajones, cuadros, piano.
## Las llama el director del miedo (terror.gd). GW_SIN=paranormal lo quita; 10.º campo de GW_VISTAS «pn:<cosa>:<segundos>».

const ACTOS := ["triciclo", "bicicleta", "silla", "mecedora", "pelota", "platos", "cajones", "cuadros", "piano", "silla_ruedas"]
const SUAVES := ["mecedora", "triciclo", "piano", "pelota", "cajones"]     # los que valen ya en la calma
const H := "res://greywood/hogar/%s.glb"

class Rodante:
	var raiz: Node3D            # en el suelo, en el centro; avanza hacia su +X
	var cuerpo: Node3D          # lo que se inclina
	var ruedas: Array = []      # [nodo, radio]
	var pedales: Node3D
	var manillar: Node3D
	var caja := Vector3.ONE     # largo, alto, ancho
	var vmax := 1.0
	var bucle := ""
	var son: AudioStreamPlayer3D
	var pts := PackedVector2Array()
	var lv := "0"
	var s := 0.0
	var largo := 0.0
	var v := 0.0
	var anda := false
	var viene := false
	var caida := 0.0            # 0 de pie, 1 en el suelo
	var cae := false
	var giro := 0.0             # lo que siguen girando las ruedas al caerse
	var t := 0.0
	var t_fin := -1.0
	var espera := 0.0
	var nombre := ""

var juego: Node3D
var hechos: Array = []
var ultimo_sitio := Vector3.INF
var triciclo: Rodante
var bici: Rodante
var ruedas: Rodante             # la silla de ruedas
var pelota: RigidBody3D
var _mat: Material
var _rng := RandomNumberGenerator.new()
var _mecen: Array = []          # {n, base, eje, avance, t, amp, r, para}
var _balancines: Array = []     # {n, eje, avance, r}
var _sillas: Array = []         # nodos de sillas que pueden flotar
var _marcos: Array = []
var _piano: Node3D
var _vuela := {}                # la silla que flota
var _bola := {}                 # la pelota en marcha
var _notas := {}
var _t_fuera := 50.0

func construir(j: Node3D) -> void:
	juego = j
	_rng.randomize()
	_mat = juego.lleno._material() if juego.lleno else null
	triciclo = _rodante("triciclo", Vector3(0.8, 0.62, 0.44), 1.15, "gw_triciclo",
		[["an_trici_cuadro", Vector3.ZERO], ["an_trici_rueda", Vector3(-0.3, 0.125, 0.17), 0.125], ["an_trici_rueda", Vector3(-0.3, 0.125, -0.17), 0.125]],
		Vector3(0.24, 0.215, 0.0), "an_trici_manillar", "an_trici_rueda_g", 0.215)
	bici = _rodante("bicicleta", Vector3(1.75, 0.95, 0.5), 2.3, "gw_bici",
		[["an_bici_cuadro", Vector3.ZERO], ["an_bici_rueda", Vector3(-0.52, 0.335, 0.0), 0.335]],
		Vector3(0.55, 0.335, 0.0), "an_bici_manillar", "an_bici_rueda", 0.335)
	bici.pedales = _pieza("an_bici_pedales", bici.cuerpo, Vector3(-0.06, 0.29, 0.0))
	bici.raiz.visible = false      # nadie la ha visto todavía
	_poner_triciclo()
	_poner_pelota()
	for par in juego.interior.piezas_nodos:
		var n: Node3D = par[0]
		if not is_instance_valid(n):
			continue
		var m := String(par[1]["m"]).get_file().to_lower()
		if "rockingchair" in m or "rocking_horse" in m:
			_balancin(n, "horse" in m)
		elif m.begins_with("dining_chair") or m.begins_with("painted_wooden_chair") or m == "vict_antique_chair":
			_sillas.append(n)
		elif ("picture_frame" in m) and not "standing" in m:
			_marcos.append(n)
		elif "grand_piano" in m:
			_piano = n
		elif m == "t_silla_ruedas_antigua":
			n.scale *= 0.78      # medía metro y medio de largo: más grande que una de verdad
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				for i in (mi as MeshInstance3D).mesh.get_surface_count():
					var ma := (mi as MeshInstance3D).get_active_material(i) as ShaderMaterial
					if ma:
						# el terciopelo rojo, viejo y oscuro (salía rojo chillón)
						ma = ma.duplicate()
						var co: Color = ma.get_shader_parameter("color")
						ma.set_shader_parameter("color", Color(co.r * 0.36, co.g * 0.42, co.b * 0.4))
						(mi as MeshInstance3D).set_surface_override_material(i, ma)
			if ruedas == null:
				_hacer_silla_ruedas(n)
	print("GW paranormal: %d balancines · %d sillas · %d cuadros · piano %s · silla de ruedas %s" % [_balancines.size(), _sillas.size(), _marcos.size(), _piano != null, ruedas != null])

# ================================================================== montar lo que rueda
func _pieza(n: String, padre: Node3D, p: Vector3) -> Node3D:
	var e: Node3D = (load(H % n) as PackedScene).instantiate()
	padre.add_child(e)
	e.position = p
	for mi in e.find_children("*", "MeshInstance3D", true, false):
		if _mat:
			(mi as MeshInstance3D).material_override = _mat
		(mi as MeshInstance3D).visibility_range_end = 26.0
	return e

func _rodante(nombre: String, caja: Vector3, vmax: float, bucle: String, partes: Array, eje: Vector3, man: String, rueda: String, radio: float) -> Rodante:
	var r := Rodante.new()
	r.nombre = nombre
	r.caja = caja
	r.vmax = vmax
	r.bucle = bucle
	r.raiz = Node3D.new()
	r.raiz.name = nombre.capitalize()
	add_child(r.raiz)
	r.cuerpo = Node3D.new()
	r.raiz.add_child(r.cuerpo)
	for p in partes:
		var n := _pieza(p[0], r.cuerpo, p[1])
		if p.size() > 2:
			r.ruedas.append([n, float(p[2])])
	r.manillar = Node3D.new()
	r.cuerpo.add_child(r.manillar)
	r.manillar.position = eje
	_pieza(man, r.manillar, Vector3.ZERO)
	r.ruedas.append([_pieza(rueda, r.manillar, Vector3.ZERO), radio])
	return r

func _suelo_libre(c: Vector3, lv: String, medio: Vector3) -> Vector3:
	# un sitio despejado cerca de c en esa planta
	for k in 40:
		var a := _rng.randf() * TAU
		var q := c + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.0, 0.4 + k * 0.05)
		q.y = _alto(lv, q)
		if _cabe(q, 0.0, medio) and _cabe(q, PI * 0.5, medio) and not GwEscaleras.reservado(q):
			return q
	return Vector3.INF

func _poner_triciclo() -> void:
	var q := _suelo_libre(Vector3(-0.6, 4.4, 4.6), "1", triciclo.caja)
	if q == Vector3.INF:
		q = Vector3(-0.6, 4.4, 4.6)
	triciclo.raiz.global_position = q
	triciclo.raiz.rotation.y = 2.3
	triciclo.manillar.rotation.y = 0.5
	triciclo.lv = "1"

func _poner_pelota() -> void:
	var q := _suelo_libre(Vector3(-9.0, 4.4, -4.4), "1", Vector3(0.24, 0.24, 0.24))
	if q == Vector3.INF or juego.fisica == null:
		return
	var n := _pieza("an_pelota", self, Vector3.ZERO)
	n.global_position = q + Vector3(0, 0.12, 0)
	juego.fisica.hacer_suelto(n, "gw_pelota", false, 0.4)
	pelota = n.get_parent()
	for c in pelota.get_children():
		if c is CollisionShape3D:
			var e := SphereShape3D.new()
			e.radius = 0.115
			(c as CollisionShape3D).shape = e
	pelota.physics_material_override.bounce = 0.62
	pelota.angular_damp = 0.9

## El choque invisible del mueble (caja de interior.gd) que está en su sitio.
func _sin_choque(ab: AABB) -> void:
	var c := ab.get_center()
	var mejor: CollisionShape3D = null
	var bd := 0.35
	for k in juego.interior._cuerpo.get_children():
		var cs := k as CollisionShape3D
		if cs == null or cs.disabled:
			continue
		var d := cs.global_position.distance_to(c)
		if d < bd:
			bd = d
			mejor = cs
	if mejor:
		mejor.disabled = true

func _hacer_silla_ruedas(n: Node3D) -> void:
	var ab: AABB = juego.terror._caja_mundo(n)
	if ab.size.y < 0.3:
		return
	var r := Rodante.new()
	r.nombre = "silla_ruedas"
	r.vmax = 0.62
	r.bucle = "gw_carrito"
	r.raiz = Node3D.new()
	add_child(r.raiz)
	r.raiz.global_position = Vector3(ab.get_center().x, ab.position.y, ab.get_center().z)
	# el modelo mira a su +X, como todo lo que rueda aquí
	r.raiz.rotation.y = n.global_rotation.y
	r.cuerpo = Node3D.new()
	r.raiz.add_child(r.cuerpo)
	r.set_meta("modelo", n)
	r.lv = juego.interior.planta_de(ab.position.y + 0.1)
	# medida en su propio espacio (girada en el mundo, la caja saldría mucho más grande)
	var lo: AABB = juego.fisica._caja_local(n) if juego.fisica else ab
	r.caja = Vector3(lo.size.x, lo.size.y, lo.size.z)
	ruedas = r

func _balancin(n: Node3D, caballo: bool) -> void:
	# alrededor de qué eje se mece: el de través (el lado corto del caballo; el X de la mecedora)
	var eje := Vector3.RIGHT
	var avance := Vector3.BACK
	if caballo:
		var ab := AABB()
		var primera := true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			var b := n.global_transform.affine_inverse() * g.global_transform * g.mesh.get_aabb()
			ab = b if primera else ab.merge(b)
			primera = false
		if ab.size.x > ab.size.z:
			eje = Vector3.BACK
			avance = Vector3.LEFT
	_balancines.append({"n": n, "eje": eje, "avance": avance, "r": 0.75 if caballo else 1.15, "caballo": caballo})

# ================================================================== lo que hace falta saber
func _cam() -> Camera3D:
	return juego.player.camera

func _rayo(a: Vector3, b: Vector3, capa := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, capa)
	q.exclude = [(juego.player as CollisionObject3D).get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)

## ¿Se ve ese punto desde los ojos (sin mirar si está en pantalla)?
func _a_la_vista(p: Vector3) -> bool:
	return _rayo(_cam().global_position, p, GwOido.CAPA).is_empty()

func _en_pantalla(p: Vector3) -> bool:
	return _cam().is_position_in_frustum(p) and _a_la_vista(p)

func _alto(lv: String, p: Vector3) -> float:
	var c: GwCamino = juego.damian.camino if juego.damian else null
	return c.altura(lv, Vector2(p.x, p.z), p.y) if c and c.hay else p.y

func _planta() -> String:
	return juego.interior.planta_de(juego.player.global_position.y) if juego._dentro else "ext"

func _cabe(p: Vector3, yaw: float, caja: Vector3, fuera: Array[RID] = []) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(caja.x, maxf(0.1, caja.y - 0.14), caja.z)
	q.shape = b
	q.transform = Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 0.14 + b.size.y * 0.5, 0))
	q.collision_mask = 1
	fuera.append((juego.player as CollisionObject3D).get_rid())
	q.exclude = fuera
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

## Un camino suave por donde de verdad cabe. Devuelve los puntos cada 0,2 m, o vacío.
func _camino(r: Rodante, lv: String, a: Vector3, b: Vector3, corta := 0.0) -> PackedVector2Array:
	var nada := PackedVector2Array()
	var c: GwCamino = juego.damian.camino if juego.damian else null
	if c == null or not c.hay:
		return nada
	var cr := c.ruta(lv, a, b)
	if cr.size() < 8:
		return nada
	if corta == 0.0 and cr.size() > 62:
		cr = cr.slice(0, 60)
	_motivo["ruta"] = int(_motivo.get("ruta", 0)) + 1
	# primero una curva amplia; si así no cabe, más ceñida al camino
	for suave in [3, 1]:
		var pts := _curva(r, lv, a, cr, corta, suave)
		if not pts.is_empty():
			return pts
	return nada

var _motivo := {}
func _curva(r: Rodante, lv: String, a: Vector3, cr: PackedVector2Array, corta: float, suave: int) -> PackedVector2Array:
	var nada := PackedVector2Array()
	var c: GwCamino = juego.damian.camino
	# de casilla en casilla (0,25 m) → curva: medias alrededor de cada punto
	for vez in suave:
		var w := PackedVector2Array()
		for i in cr.size():
			var m := Vector2.ZERO
			var k := 0
			for d in range(-3, 4):
				var id := i + d
				if absi(d) > mini(i, cr.size() - 1 - i):
					continue
				m += cr[id]
				k += 1
			w.append(m / k)
		cr = w
	var pts := PackedVector2Array([cr[0]])
	var falta := 0.2
	for i in range(1, cr.size()):
		var p := cr[i - 1]
		while p.distance_to(cr[i]) >= falta:
			p = p.move_toward(cr[i], falta)
			pts.append(p)
			falta = 0.2
		falta -= p.distance_to(cr[i])
	if corta > 0.0:
		pts = pts.slice(0, maxi(0, pts.size() - int(corta / 0.2)))
	if pts.size() < 12:
		_motivo["corta"] = int(_motivo.get("corta", 0)) + 1
		return nada
	if pts.size() > 75:
		if corta > 0.0:
			_motivo["larga"] = int(_motivo.get("larga", 0)) + 1
			return nada
		pts = pts.slice(0, 70)
	# las puertas cerradas sin llave se abren solas a su paso: no cuentan como pared
	var fuera: Array[RID] = []
	if juego.puertas:
		for d in juego.puertas.puertas:
			if not d["abierta"] and ((d["cerrojo"] as Dictionary).is_empty() or d.get("libre", false)) and not d.has("bloqueo"):
				for h in d["nodos"]:
					for co in (h["piv"] as Node).find_children("*", "CollisionObject3D", true, false):
						fuera.append((co as CollisionObject3D).get_rid())
	for i in range(1, pts.size() - 1, 2):
		var dir := pts[i + 1] - pts[i - 1]
		var p3 := Vector3(pts[i].x, 0, pts[i].y)
		p3.y = c.altura(lv, pts[i], a.y)
		if not _cabe(p3, atan2(-dir.y, dir.x), r.caja * Vector3(0.88, 1.0, 0.88), fuera):
			_motivo["no cabe"] = int(_motivo.get("no cabe", 0)) + 1
			if OS.get_environment("GW_VER_PN") != "":
				print("   no cabe %s en %s (yaw %.1f, caja %s)" % [r.nombre, str(p3.snapped(Vector3.ONE * 0.1)), atan2(-dir.y, dir.x), str(r.caja)])
			return nada
	return pts

## Una casilla libre al azar entre dmin y dmax metros de Evan.
func _casilla(lv: String, dmin: float, dmax: float) -> Vector3:
	var o: Vector3 = juego.player.global_position
	var a := _rng.randf() * TAU
	var d := _rng.randf_range(dmin, dmax)
	var q := o + Vector3(cos(a) * d, 0, sin(a) * d)
	var c: Rect2 = GwCamino.CAJAS.get(lv, Rect2())
	if not c.has_point(Vector2(q.x, q.z)):
		return Vector3.INF
	q.y = _alto(lv, q)
	return q

# ================================================================== lanzarlas
func hacer(que: String) -> bool:
	var ok := false
	match que:
		"triciclo": ok = _rueda_hacia(triciclo)
		"bicicleta": ok = _rueda_hacia(bici)
		"silla_ruedas": ok = _silla_ruedas()
		"pelota": ok = _pelota()
		"silla": ok = _silla()
		"mecedora": ok = _mecedora()
		"platos": ok = _platos()
		"cajones": ok = _cajones()
		"cuadros": ok = _cuadros()
		"piano": ok = _toca_piano()
	if ok:
		hechos.append(que)
	return ok

func _susto(k: float) -> void:
	if juego.terror:
		juego.terror._susto(k)

func _tension(p: Vector3, db := -7.0) -> void:
	ZarekSonido.en(self, "gw_tension", p, db, 16.0, 0.75)

# ------------------------------------------------------------------ lo que rueda
func _rueda_hacia(r: Rodante) -> bool:
	if r == null or r.anda or r.cae:
		return false
	var lv := _planta()
	if lv == "" or lv == "-2":
		return false
	var pj: Vector3 = juego.player.global_position
	var o := _cam().global_position
	var aqui := r.raiz.visible and r.lv == lv and r.raiz.global_position.distance_to(pj) < 14.0 and _en_pantalla(r.raiz.global_position + Vector3(0, 0.4, 0))
	var mejor := PackedVector2Array()
	var mejor_viene := false
	var bs := 0.0
	var probadas := 0
	for k in 60:
		if probadas >= 9:
			break
		var a := r.raiz.global_position if aqui else _casilla(lv, 3.5, 12.0)
		if a == Vector3.INF or (not aqui and _en_pantalla(a + Vector3(0, 0.45, 0))):
			continue
		# el triciclo viene hasta ti una de cada dos veces; la bicicleta siempre pasa de largo
		var viene := r != bici and k % 2 == 0 and (not aqui or r == ruedas)
		var b := pj if viene else _casilla(lv, 3.0, 12.0)
		if b == Vector3.INF or a.distance_to(b) < 3.4 or (not viene and _en_pantalla(b + Vector3(0, 0.4, 0)) and r != bici):
			continue
		probadas += 1
		var pts := _camino(r, lv, a, b, 1.5 if viene else 0.0)
		if pts.is_empty():
			continue
		# cuánto se le ve pasar, y a qué distancia
		var visto := 0.0
		for i in range(0, pts.size(), 3):
			var q := Vector3(pts[i].x, a.y + 0.45, pts[i].y)
			var d := q.distance_to(o)
			if not viene and Vector2(q.x - o.x, q.z - o.z).length() < 0.62:
				visto = -99.0
				break
			if d < 10.0 and _en_pantalla(q):
				# de cerca es cuando impresiona
				visto += 0.6 * (0.5 if d < 1.4 else 1.0 if d < 5.5 else 0.55 if d < 8.0 else 0.2)
			elif viene and d < 6.0 and _a_la_vista(q):
				visto += 0.15
		if visto > bs:
			bs = visto
			mejor = pts
			mejor_viene = viene
	if mejor.is_empty() or bs < (0.9 if mejor_viene else 1.5):
		_motivo["poco visto"] = int(_motivo.get("poco visto", 0)) + 1
		return false
	_echar_a_andar(r, lv, mejor, mejor_viene)
	return true

func _echar_a_andar(r: Rodante, lv: String, pts: PackedVector2Array, viene: bool) -> void:
	r.pts = pts
	r.lv = lv
	r.viene = viene
	r.s = 0.0
	r.v = 0.0
	r.t = 0.0
	r.t_fin = -1.0
	r.largo = (pts.size() - 1) * 0.2
	r.anda = true
	r.raiz.visible = true
	# si estaba tirada en el suelo delante de ti, primero se levanta sola
	r.espera = 1.3 if r.caida > 0.5 and _en_pantalla(r.raiz.global_position) else 0.0
	if r.espera == 0.0:
		r.caida = 0.0
	if r.son == null or not is_instance_valid(r.son):
		r.son = AudioStreamPlayer3D.new()
		var st := ZarekSonido.uno(r.bucle)
		if st:
			st = st.duplicate()
			if st is AudioStreamOggVorbis:
				(st as AudioStreamOggVorbis).loop = true
		r.son.stream = st
		r.son.unit_size = 3.2
		r.son.max_distance = 24.0
		r.son.volume_db = -60.0
		r.raiz.add_child(r.son)
		r.son.position = Vector3(0, 0.3, 0)
	r.son.play()
	ultimo_sitio = Vector3(pts[pts.size() / 2].x, juego.player.global_position.y + 0.5, pts[pts.size() / 2].y)
	_mover_rodante(r, 0.0)

func _mover_rodante(r: Rodante, delta: float) -> void:
	var pj: Vector3 = juego.player.global_position
	if r.espera > 0.0:
		r.espera -= delta
		r.caida = clampf(r.espera / 1.1, 0.0, 1.0)
		_inclinar(r, 0.0)
		return
	r.t += delta
	var queda := r.largo - r.s
	# arranca despacio y frena al final
	var quiere := r.vmax * clampf(queda / (0.9 if r != bici else 0.3), 0.14, 1.0) * (1.0 + 0.16 * sin(r.t * 2.1))
	r.v = move_toward(r.v, quiere, delta * (0.7 if r != bici else 1.3))
	r.s = minf(r.largo, r.s + r.v * delta)
	var f := r.s / 0.2
	var i := clampi(int(f), 0, r.pts.size() - 2)
	var p := r.pts[i].lerp(r.pts[i + 1], f - i)
	var j := mini(i + 3, r.pts.size() - 1)
	var dir := (r.pts[j] - r.pts[maxi(0, i - 1)]).normalized()
	var yaw := atan2(-dir.y, dir.x)
	var y := _alto(r.lv, Vector3(p.x, r.raiz.global_position.y if delta > 0.0 else pj.y, p.y))
	var gy := r.raiz.global_position.y
	r.raiz.global_position = Vector3(p.x, y if delta == 0.0 else lerpf(gy, y, minf(1.0, delta * 9.0)), p.y)
	var antes := r.raiz.rotation.y
	r.raiz.rotation.y = yaw if delta == 0.0 else lerp_angle(antes, yaw, minf(1.0, delta * 7.0))
	# el manillar va por delante de la curva y tiembla, como si alguien pequeño lo llevara
	if r.manillar:
		var curva := angle_difference(r.raiz.rotation.y, yaw)
		r.manillar.rotation.y = lerpf(r.manillar.rotation.y, clampf(curva * 2.2, -0.7, 0.7) + sin(r.t * 5.2) * 0.07, minf(1.0, delta * 8.0))
	_inclinar(r, sin(r.t * 2.6) * (0.055 if r == bici else 0.008))
	_girar_ruedas(r, r.v * delta)
	if r.son and r.son.playing:
		r.son.pitch_scale = clampf(0.55 + 0.5 * r.v / r.vmax, 0.5, 1.15)
		r.son.volume_db = lerpf(r.son.volume_db, linear_to_db(clampf(r.v / r.vmax, 0.02, 1.0)) + 1.0, minf(1.0, delta * 6.0))
	_abrir_paso(r, dir)
	# si te pones delante, se para en seco
	var d := Vector2(pj.x, pj.z) - p
	if d.length() < r.caja.x * 0.5 + 0.42 and d.dot(dir) > 0.0 and absf(d.cross(dir)) < r.caja.z * 0.5 + 0.28 and absf(pj.y - r.raiz.global_position.y) < 1.4:
		_parar(r, true)
	elif queda < 0.02:
		_parar(r, false)

func _inclinar(r: Rodante, balanceo: float) -> void:
	# caída hacia su derecha, sobre el pedal y el manillar
	var k := r.caida
	r.cuerpo.rotation.x = balanceo * (1.0 - k) + k * 1.33
	r.cuerpo.position.y = k * 0.05

func _girar_ruedas(r: Rodante, avance: float) -> void:
	for w in r.ruedas:
		(w[0] as Node3D).rotate_object_local(Vector3.BACK, -avance / float(w[1]))
	if r.pedales:
		r.pedales.rotate_object_local(Vector3.BACK, -avance / 0.335 * 0.42)

func _abrir_paso(r: Rodante, dir: Vector2) -> void:
	if juego.puertas == null:
		return
	var p := r.raiz.global_position
	for d in juego.puertas.puertas:
		if d["abierta"] or d.has("bloqueo") or not ((d["cerrojo"] as Dictionary).is_empty() or d.get("libre", false)):
			continue
		var c: Vector3 = juego.puertas.centro(d)
		if absf(c.y - p.y - 1.1) < 1.3 and Vector2(c.x - p.x, c.z - p.z).length() < 1.9 and Vector2(c.x - p.x, c.z - p.z).dot(dir) > 0.0:
			juego.puertas.abrir(d, true, p)

func _parar(r: Rodante, contigo: bool) -> void:
	r.anda = false
	r.t_fin = 0.0
	if r.son:
		r.son.stop()
	var p := r.raiz.global_position + Vector3(0, 0.6, 0)
	if r == bici:
		r.cae = true
		r.giro = r.v / 0.335 + 5.0
		r.v = 0.0
		return
	r.v = 0.0
	if r == triciclo and (contigo or r.viene):
		ZarekSonido.en(self, "gw_timbre", p, -1.0, 18.0, _rng.randf_range(0.93, 1.0))
	if contigo or r.viene:
		_susto(0.7)

func _rodante_quieto(r: Rodante, delta: float) -> void:
	if r.t_fin < 0.0:
		return
	r.t_fin += delta
	if r.cae:
		# se queda un instante de pie y luego se vence de lado, cada vez más deprisa
		var k := clampf((r.t_fin - 0.35) / 0.62, 0.0, 1.0)
		var antes := r.caida
		r.caida = k * k
		_inclinar(r, 0.0)
		if antes < 1.0 and r.caida >= 1.0:
			ZarekSonido.en(self, "gw_bici_cae", r.raiz.global_position + Vector3(0, 0.2, 0), 0.0, 28.0)
			ZarekSonido.en(self, "gw_timbre", r.raiz.global_position + Vector3(0, 0.4, 0), -12.0, 14.0, 1.1)
			_susto(0.6)
		# la rueda de delante sigue girando sola un buen rato
		r.giro *= exp(-delta * 0.34)
		(r.ruedas[r.ruedas.size() - 1][0] as Node3D).rotate_object_local(Vector3.BACK, -r.giro * delta)
		if r.t_fin > 12.0:
			r.cae = false
			r.t_fin = -1.0
		return
	# el triciclo que ha venido hasta ti gira el manillar despacio, como si te mirara
	if r == triciclo and r.viene and r.manillar and r.t_fin > 0.8:
		var d: Vector3 = juego.player.global_position - r.raiz.global_position
		var quiere := clampf(angle_difference(r.raiz.rotation.y, atan2(-d.z, d.x)), -0.75, 0.75)
		r.manillar.rotation.y = move_toward(r.manillar.rotation.y, quiere, delta * 0.55)
	if r.t_fin > 25.0:
		r.t_fin = -1.0

## Evan lo aparta al pasar (no hay choque: en un pasillo estrecho no puede cerrar el paso).
func _apartar(r: Rodante) -> void:
	if r == null or r.anda or r.cae or not r.raiz.visible or r.has_meta("modelo"):
		return
	var pl: AetherPlayerFP = juego.player
	var d := r.raiz.global_position - pl.global_position
	if absf(d.y) > 1.2:
		return
	d.y = 0.0
	var m := 0.3 + r.caja.x * 0.36
	if d.length() > m or d.length() < 0.01 or r.caida > 0.5:
		return
	var q := r.raiz.global_position + d.normalized() * (m - d.length())
	if _cabe(q, r.raiz.rotation.y, r.caja * Vector3(0.9, 1, 0.9)):
		var av := (q - r.raiz.global_position).dot(r.raiz.global_basis.x)
		r.raiz.global_position = q
		_girar_ruedas(r, av)

func _silla_ruedas() -> bool:
	if ruedas == null:
		return false
	if ruedas.has_meta("modelo"):
		# la primera vez: el modelo deja de ser un mueble quieto
		var n: Node3D = ruedas.get_meta("modelo")
		if not is_instance_valid(n) or _planta() != ruedas.lv and _rng.randf() < 0.5:
			return false
		var visto := ruedas.raiz.global_position.distance_to(juego.player.global_position) < 16.0 and _en_pantalla(ruedas.raiz.global_position + Vector3(0, 0.5, 0))
		_sin_choque(juego.terror._caja_mundo(n))
		var gt := n.global_transform
		n.get_parent().remove_child(n)
		ruedas.cuerpo.add_child(n)
		n.global_transform = gt
		n.visible = true
		ruedas.remove_meta("modelo")
		if visto:
			ruedas.lv = _planta()
	return _rueda_hacia(ruedas)

# ------------------------------------------------------------------ la pelota
func _pelota() -> bool:
	if pelota == null or not is_instance_valid(pelota) or not _bola.is_empty() or juego.fisica.llevado == pelota:
		return false
	var pj: Vector3 = juego.player.global_position
	var lv := _planta()
	if pelota.global_position.distance_to(pj) < 14.0 and _en_pantalla(pelota.global_position):
		return false
	var pts: Array = []       # [Vector3, en_escalera]
	if lv == "0" and Vector2(pj.x + 2.96, pj.z - 2.4).length() < 7.5 and _a_la_vista(Vector3(-2.96, 1.9, 0.4)):
		pts = [[Vector3(1.2, 4.3, -4.17), true], [Vector3(-2.1, 2.6, -4.17), true], [Vector3(-2.96, 2.6, -3.6), false], [Vector3(-2.96, 2.55, -2.26), true], [Vector3(-2.96, 0.8, 1.78), true]]
	elif lv == "-1" and Vector2(pj.x - 4.5, pj.z + 7.4).length() < 7.0 and _a_la_vista(Vector3(4.5, -1.4, -4.6)):
		pts = [[Vector3(4.5, 0.4, -1.9), true], [Vector3(4.5, -2.6, -6.3), true]]
	if not pts.is_empty():
		# al pie, sigue rodando hacia ti
		var pie: Vector3 = pts[pts.size() - 1][0]
		var d := pj - pie
		d.y = 0.0
		var hasta := pie + d.normalized() * minf(d.length() - 0.7, 3.4)
		if d.length() > 1.4 and _rayo(pie + Vector3(0, 0.15, 0), hasta + Vector3(0, 0.15, 0)).is_empty():
			pts.append([Vector3(hasta.x, pie.y, hasta.z), false])
		_bola = {"modo": "escalera", "pts": pts, "i": 0, "k": 0.0}
	else:
		# de donde no ves, rodando, hasta tus pies
		if lv in ["", "-2", "ext"]:
			return false
		var molde := Rodante.new()
		molde.caja = Vector3(0.24, 0.24, 0.24)
		var pr := PackedVector2Array()
		var n := 0
		for k in 40:
			if n >= 7:
				break
			var a := _casilla(lv, 3.5, 10.0)
			if a == Vector3.INF or _en_pantalla(a + Vector3(0, 0.15, 0)):
				continue
			n += 1
			pr = _camino(molde, lv, a, pj, 0.9)
			if not pr.is_empty() and pr.size() < 80:
				break
			pr = PackedVector2Array()
		if pr.is_empty():
			return false
		_bola = {"modo": "rueda", "pr": pr, "s": 0.0, "v": 1.9, "lv": lv, "y": _alto(lv, pj), "ult": 0.0}
	pelota.freeze = true
	pelota.visible = true
	var ini: Vector3 = _bola["pts"][0][0] if _bola["modo"] == "escalera" else Vector3(_bola["pr"][0].x, _bola["y"], _bola["pr"][0].y)
	pelota.global_position = ini + Vector3(0, 0.12, 0)
	ultimo_sitio = pj + (ini - pj) * 0.5
	return true

func _bola_tick(delta: float) -> void:
	if _bola.is_empty():
		return
	if not is_instance_valid(pelota) or juego.fisica.llevado == pelota:
		_bola = {}
		return
	var antes := pelota.global_position
	var r := 0.115
	if _bola["modo"] == "escalera":
		var pts: Array = _bola["pts"]
		var i: int = _bola["i"]
		if i >= pts.size() - 1:
			_soltar_bola(antes, delta)
			return
		var a: Vector3 = pts[i][0]
		var b: Vector3 = pts[i + 1][0]
		var esc: bool = pts[i][1] and pts[i + 1][1] and absf(a.y - b.y) > 0.5
		var botes := maxi(1, int(round(Vector2(a.x - b.x, a.z - b.z).length() / (0.56 if esc else 0.9))))
		var dur := (0.40 if esc else 0.5) * botes
		if i >= 4:
			dur *= 1.3
		var k0: float = _bola["k"]
		var k: float = k0 + delta / dur
		_bola["k"] = k
		var fk := clampf(k, 0.0, 1.0) * botes
		if int(minf(fk, botes - 0.001)) != int(k0 * botes) or k0 == 0.0:
			ZarekSonido.en(self, "gw_pelota", antes, -2.0 if esc else -7.0, 26.0, _rng.randf_range(0.92, 1.05))
		var alto := (0.3 if esc else 0.16) if i < 4 else 0.12 * (1.0 - clampf(k, 0.0, 1.0))
		var u := fk - floorf(fk)
		var p := a.lerp(b, clampf(k, 0.0, 1.0))
		p.y += r + 4.0 * alto * u * (1.0 - u) + (0.06 if esc else 0.0)
		pelota.global_position = p
		if k >= 1.0:
			_bola["i"] = i + 1
			_bola["k"] = 0.0
	else:
		var pr: PackedVector2Array = _bola["pr"]
		var largo := (pr.size() - 1) * 0.2
		_bola["v"] = maxf(0.25, sqrt(2.0 * 0.42 * maxf(0.03, largo - float(_bola["s"]))))
		_bola["s"] = minf(largo, float(_bola["s"]) + minf(1.9, float(_bola["v"])) * delta)
		var f: float = float(_bola["s"]) / 0.2
		var i := clampi(int(f), 0, pr.size() - 2)
		var q := pr[i].lerp(pr[i + 1], f - i)
		pelota.global_position = Vector3(q.x, float(_bola["y"]) + r, q.y)
		if float(_bola["s"]) - float(_bola["ult"]) > 1.6:
			_bola["ult"] = _bola["s"]
			ZarekSonido.en(self, "gw_pelota", pelota.global_position, -15.0, 14.0, 0.7)
		if largo - float(_bola["s"]) < 0.02:
			_soltar_bola(antes, delta)
			return
	var dm := pelota.global_position - antes
	dm.y = 0.0
	if dm.length() > 0.0005:
		pelota.global_basis = Basis(Vector3.UP.cross(dm).normalized(), dm.length() / r) * pelota.global_basis

func _soltar_bola(_antes: Vector3, _delta: float) -> void:
	_bola = {}
	pelota.freeze = false
	pelota.sleeping = false
	pelota.linear_velocity = Vector3.ZERO
	pelota.angular_velocity = Vector3.ZERO
	if pelota.global_position.distance_to(juego.player.global_position) < 3.0:
		_susto(0.5)

# ------------------------------------------------------------------ la silla que flota y da vueltas
func _silla() -> bool:
	if not _vuela.is_empty() or juego.fisica == null:
		return false
	var o := _cam().global_position
	var f := -_cam().global_basis.z
	var mejor: Node3D = null
	var bs := 1e9
	for n in _sillas:
		if not is_instance_valid(n) or not (n as Node3D).is_visible_in_tree():
			continue
		var q: Vector3 = n.global_position + Vector3(0, 0.5, 0)
		var d := q.distance_to(o)
		if d < 1.5 or d > 8.0 or absf(q.y + 1.1 - o.y) > 1.3 or not _a_la_vista(q):
			continue
		var s := d - 6.0 * maxf(0.0, f.dot((q - o).normalized()))
		if s < bs and not (juego.partida and juego.partida.bloqueos and juego.partida.bloqueos._con_cosas(n, juego.terror._caja_mundo(n))):
			bs = s
			mejor = n
	if mejor == null:
		return false
	if not (mejor.get_parent() is RigidBody3D):
		_sin_choque(juego.terror._caja_mundo(mejor))
		juego.fisica.hacer_suelto(mejor, "golpe_madera", false, 6.0)
	var rb := mejor.get_parent() as RigidBody3D
	if rb == null:
		return false
	rb.freeze = true
	var ab: AABB = juego.terror._caja_mundo(mejor)
	# hasta dónde puede subir sin tocar el techo
	var th := _rayo(ab.get_center() + Vector3(0, ab.size.y * 0.5 + 0.02, 0), ab.get_center() + Vector3(0, 4.0, 0))
	var techo: float = ((th["position"] as Vector3).y if not th.is_empty() else ab.end.y + 2.0) - ab.end.y
	_vuela = {"rb": rb, "tr": rb.global_transform, "c": ab.get_center(), "t": 0.0, "alto": clampf(techo * 0.55, 0.35, 1.05), "a": 0.0,
		"s": -1.0 if _rng.randf() < 0.5 else 1.0, "eje": Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized(), "cr": 0.0}
	ultimo_sitio = ab.get_center() + Vector3(0, 0.6, 0)
	_tension(ab.get_center())
	ZarekSonido.en(self, "crujido", ab.get_center(), -3.0, 16.0, 0.8)
	return true

func _vuela_tick(delta: float) -> void:
	if _vuela.is_empty():
		return
	var rb: RigidBody3D = _vuela["rb"]
	if not is_instance_valid(rb) or juego.fisica.llevado == rb:
		_vuela = {}
		return
	var t: float = float(_vuela["t"]) + delta
	_vuela["t"] = t
	# primero tiembla sobre sus patas, luego sube, y da vueltas cada vez más deprisa
	var sube := smoothstep(0.9, 3.2, t)
	var vel := 0.35 + 5.2 * smoothstep(2.0, 6.4, t)
	_vuela["a"] = float(_vuela["a"]) + (vel * delta * sube) * float(_vuela["s"])
	var tiembla := 0.05 * (1.0 - smoothstep(0.7, 1.6, t)) * minf(1.0, t * 3.0) + 0.02 * smoothstep(5.4, 6.8, t)
	var incl := 0.42 * smoothstep(2.2, 5.5, t) + sin(t * 1.3) * 0.08 * sube
	var c: Vector3 = _vuela["c"]
	var q := c + Vector3(sin(t * 0.8) * 0.06, 0, cos(t * 0.7) * 0.06) * sube
	q.y += float(_vuela["alto"]) * sube + sin(t * 1.9) * 0.05 * sube + absf(sin(t * 31.0)) * tiembla * 0.35
	var g := Basis(Vector3.UP, float(_vuela["a"]) + sin(t * 37.0) * tiembla) * Basis(_vuela["eje"], incl)
	rb.global_transform = Transform3D(g, q) * Transform3D(Basis(), -c) * (_vuela["tr"] as Transform3D)
	if t < 1.1 and t - float(_vuela["cr"]) > 0.16:
		_vuela["cr"] = t
		ZarekSonido.en(self, "golpe_madera", c - Vector3(0, 0.4, 0), -14.0, 12.0, _rng.randf_range(1.3, 1.6))
	if t > 7.0:
		# sale despedida contra lo que haya, nunca hacia ti
		var pj: Vector3 = juego.player.global_position
		var lejos := q - pj
		lejos.y = 0.0
		lejos = lejos.normalized().rotated(Vector3.UP, _rng.randf_range(-0.9, 0.9))
		rb.freeze = false
		rb.sleeping = false
		rb.linear_velocity = lejos * 6.0 + Vector3(0, 0.8, 0)
		rb.angular_velocity = Vector3(_rng.randf_range(-4, 4), 5.0 * float(_vuela["s"]), _rng.randf_range(-4, 4))
		_vuela = {}
		ZarekSonido.en(self, "impacto_mueble", q, 0.0, 26.0, 0.9)
		_susto(1.2)

# ------------------------------------------------------------------ se mecen solos
func _mecedora() -> bool:
	var pj: Vector3 = juego.player.global_position
	var c: Array = []
	for b in _balancines:
		var n: Node3D = b["n"]
		if not is_instance_valid(n) or not n.is_visible_in_tree():
			continue
		var d := n.global_position.distance_to(pj)
		if d < 2.2 or d > 13.0 or absf(n.global_position.y - pj.y) > 1.6:
			continue
		var ya := false
		for m in _mecen:
			ya = ya or m["n"] == n
		if not ya:
			c.append([d - (6.0 if _a_la_vista(n.global_position + Vector3(0, 0.6, 0)) else 0.0), b])
	if c.is_empty():
		return false
	c.sort_custom(func(x, y): return x[0] < y[0])
	var b: Dictionary = c[0][1]
	_mecen.append({"n": b["n"], "b": b, "base": (b["n"] as Node3D).global_transform, "t": 0.0, "amp": 0.0, "fase": 0.0, "dur": _rng.randf_range(20.0, 32.0), "para": false, "ult": 0})
	ultimo_sitio = (b["n"] as Node3D).global_position + Vector3(0, 0.5, 0)
	return true

func _mecen_tick(delta: float) -> void:
	for m in _mecen.duplicate():
		var n: Node3D = m["n"]
		if not is_instance_valid(n):
			_mecen.erase(m)
			continue
		var b: Dictionary = m["b"]
		m["t"] = float(m["t"]) + delta
		var cerca: bool = n.global_position.distance_to(juego.player.global_position) < 1.75
		if cerca and not m["para"] and float(m["amp"]) > 0.05:
			# te acercas: se para en seco
			m["para"] = true
			ZarekSonido.en(self, "gw_clac", n.global_position + Vector3(0, 0.3, 0), -4.0, 12.0, 0.7)
			_susto(0.5)
		var quiere := 0.0 if m["para"] or float(m["t"]) > float(m["dur"]) else (0.17 if b["caballo"] else 0.135)
		m["amp"] = lerpf(float(m["amp"]), quiere, 1.0 - exp(-delta * (9.0 if m["para"] else 0.8)))
		m["fase"] = float(m["fase"]) + delta * TAU / (1.05 if b["caballo"] else 1.45)
		var ang: float = float(m["amp"]) * sin(float(m["fase"]))
		var base: Transform3D = m["base"]
		# rueda sobre sus balancines curvos: gira alrededor del centro del arco y avanza lo que rueda
		var r: float = b["r"]
		var esc := base.basis.get_scale().y
		var giro := Transform3D(Basis(b["eje"], ang), Vector3.ZERO)
		var centro := Transform3D(Basis(), Vector3(0, r / esc, 0))
		var av: Vector3 = (b["avance"] as Vector3) * (r / esc) * ang
		n.global_transform = base * Transform3D(Basis(), av) * centro * giro * centro.affine_inverse()
		var medio := int(float(m["fase"]) / PI)
		if medio != int(m["ult"]) and float(m["amp"]) > 0.03:
			m["ult"] = medio
			ZarekSonido.en(self, "crujido", n.global_position + Vector3(0, 0.2, 0), -11.0 + float(m["amp"]) * 40.0, 17.0, (1.12 if medio % 2 == 0 else 0.98) * _rng.randf_range(0.98, 1.03))
		if quiere == 0.0 and float(m["amp"]) < 0.002:
			n.global_transform = base
			_mecen.erase(m)

# ------------------------------------------------------------------ vajilla por los aires
func _platos() -> bool:
	if juego.fisica == null:
		return false
	var o := _cam().global_position
	var c: Array = []
	for rb in juego.fisica.cuerpos:
		if not is_instance_valid(rb) or rb == juego.fisica.llevado or rb == pelota or not (rb as Node3D).is_visible_in_tree() or (rb as RigidBody3D).mass > 3.0:
			continue
		var q: Vector3 = rb.global_position
		var d := q.distance_to(o)
		if d < 1.3 or d > 7.5 or absf(q.y - o.y) > 1.7 or not _a_la_vista(q + Vector3(0, 0.1, 0)):
			continue
		c.append([d - (4.0 if _cam().is_position_in_frustum(q) else 0.0) - (3.0 if (rb as ZarekObjetoFisico).rompible else 0.0), rb])
	if c.size() < 3:
		return false
	c.sort_custom(func(x, y): return x[0] < y[0])
	var cuantos := mini(7, c.size())
	var medio := Vector3.ZERO
	for i in cuantos:
		var rb: RigidBody3D = c[i][1]
		medio += rb.global_position / cuantos
		get_tree().create_timer(0.7 + i * _rng.randf_range(0.2, 0.42)).timeout.connect(func():
			if not is_instance_valid(rb) or rb == juego.fisica.llevado:
				return
			var de: Vector3 = rb.global_position - juego.player.global_position
			de.y = 0.0
			# de lado o hacia el fondo: te pasan cerca, no te dan
			var dir := de.normalized().rotated(Vector3.UP, _rng.randf_range(0.5, 1.5) * (1.0 if _rng.randf() < 0.5 else -1.0))
			rb.freeze = false
			rb.sleeping = false
			rb.linear_velocity = dir * _rng.randf_range(5.0, 7.5) + Vector3(0, _rng.randf_range(1.6, 2.8), 0)
			rb.angular_velocity = Vector3(_rng.randf_range(-9, 9), _rng.randf_range(-9, 9), _rng.randf_range(-9, 9)))
	ultimo_sitio = medio
	ZarekSonido.en(self, "gw_loza", medio, -2.0, 18.0)
	get_tree().create_timer(1.0).timeout.connect(func(): _susto(1.0))
	return true

# ------------------------------------------------------------------ todos los cajones a la vez
func _cajones() -> bool:
	if juego.registro == null:
		return false
	var o := _cam().global_position
	var c: Array = []
	for x in juego.registro.muebles:
		var n: Node3D = x["nodo"]
		if not is_instance_valid(n) or not n.is_visible_in_tree():
			continue
		var q: Vector3 = x["centro"]
		var d := q.distance_to(o)
		if d < 1.2 or d > 7.5 or absf(q.y - o.y) > 1.7 or not _a_la_vista(q + (o - q).normalized() * 0.5 + Vector3(0, 0.2, 0)):
			continue
		var ps := _piezas_cajon(n)
		if ps.size() >= 1:
			c.append([d - (4.0 if _cam().is_position_in_frustum(q) else 0.0), n, ps, q])
	if c.is_empty():
		return false
	c.sort_custom(func(x, y): return x[0] < y[0])
	var n: Node3D = c[0][1]
	var ps: Array = c[0][2]
	var q: Vector3 = c[0][3]
	ultimo_sitio = q
	var dur := 2.6
	for mi in ps:
		var fr: Array = ZarekRegistro._frente(juego.interior, n, mi, null, o)
		var padre := (mi as Node3D).get_parent() as Node3D
		var base: Vector3 = mi.position
		var fuera: Vector3 = padre.global_basis.inverse() * ((fr[0] as Vector3) * 0.2)
		mi.set_meta("paranormal", base)
		var tw := create_tween()
		tw.tween_interval(_rng.randf_range(0.0, 0.35))
		var quedan := dur
		while quedan > 0.35:
			var ida := _rng.randf_range(0.08, 0.16)
			var esp := _rng.randf_range(0.02, 0.3)
			tw.tween_property(mi, "position", base + fuera * _rng.randf_range(0.6, 1.0), ida).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func(): ZarekSonido.en(self, "cajon_abrir", q, -7.0, 18.0, _rng.randf_range(1.1, 1.4)))
			tw.tween_interval(esp)
			tw.tween_property(mi, "position", base, ida * 0.7).set_ease(Tween.EASE_IN)
			tw.tween_callback(func(): ZarekSonido.en(self, "cajon_cerrar", q, -2.0, 22.0, _rng.randf_range(0.85, 1.1)))
			quedan -= ida * 1.7 + esp
		# el último, todos a la vez: se quedan abiertos un momento y se cierran de golpe
		tw.tween_property(mi, "position", base + fuera, 0.12)
		tw.tween_interval(maxf(0.0, quedan) + 0.8)
		tw.tween_property(mi, "position", base, 0.07)
	get_tree().create_timer(dur + 1.3).timeout.connect(func():
		ZarekSonido.en(self, "portazo", q, -3.0, 24.0, 1.3)
		_susto(0.9))
	return true

func _piezas_cajon(n: Node3D) -> Array:
	var l: Array = []
	var base := n.scene_file_path.get_file().get_basename().to_lower()
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var nom := String(c.name).to_lower()
		if nom.begins_with(base):
			nom = nom.substr(base.length())
		if "drawer" in nom and not c.has_meta("abierto") and (c as MeshInstance3D).mesh:
			l.append(c)
	return l

# ------------------------------------------------------------------ los cuadros se ponen boca abajo
func _cuadros() -> bool:
	var o := _cam().global_position
	var c: Array = []
	for n in _marcos:
		if not is_instance_valid(n) or not (n as Node3D).is_visible_in_tree() or n.has_meta("girado") or n.get_parent() is RigidBody3D:
			continue
		var ab: AABB = juego.terror._caja_mundo(n)
		var q := ab.get_center()
		var d := q.distance_to(o)
		if d > 9.0 or absf(q.y - o.y) > 1.8 or not _a_la_vista(q + (o - q).normalized() * 0.35):
			continue
		c.append([d - (5.0 if _cam().is_position_in_frustum(q) else 0.0), n, ab])
	if c.size() < 2:
		return false
	c.sort_custom(func(x, y): return x[0] < y[0])
	ultimo_sitio = (c[0][2] as AABB).get_center()
	for i in mini(6, c.size()):
		var n: Node3D = c[i][1]
		var ab: AABB = c[i][2]
		n.set_meta("girado", true)
		var eje := Vector3.RIGHT if ab.size.x < ab.size.z else Vector3.BACK
		var base := n.global_transform
		var q := ab.get_center()
		var s := 1.0 if _rng.randf() < 0.5 else -1.0
		var tw := create_tween()
		tw.tween_interval(0.5 + i * 0.4)
		tw.tween_callback(func(): ZarekSonido.en(self, "gw_rascar", q, -3.0, 16.0, 0.7))
		tw.tween_method(func(a: float):
			if is_instance_valid(n):
				n.global_transform = Transform3D(Basis(eje, a), q) * Transform3D(Basis(), -q) * base, 0.0, PI * s, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(func(): ZarekSonido.en(self, "golpe_madera", q, -6.0, 18.0, _rng.randf_range(0.9, 1.2)))
	get_tree().create_timer(1.2).timeout.connect(func(): _susto(0.9))
	return true

# ------------------------------------------------------------------ el piano
func _toca_piano() -> bool:
	if _piano == null or not is_instance_valid(_piano) or not _notas.is_empty():
		return false
	var d := _piano.global_position.distance_to(juego.player.global_position)
	if d < 4.0 or d > 20.0 or absf(_piano.global_position.y - juego.player.global_position.y) > 4.5:
		return false
	# el principio de la nana (lo que está escrito en el atril) y siempre se equivoca en el mismo sitio
	_notas = {"l": ["mi", "sol", "la", "sol", "", "mi", "sol", "la", "sol", "", "", "mi", "sol", "la", "si", "si", "si", "si"], "i": 0, "t": 0.6}
	ultimo_sitio = _piano.global_position + Vector3(0, 0.8, 0)
	return true

func _notas_tick(delta: float) -> void:
	if _notas.is_empty():
		return
	var p := _piano.global_position + Vector3(0, 0.75, 0)
	var corta: bool = _piano.global_position.distance_to(juego.player.global_position) < 2.6
	_notas["t"] = float(_notas["t"]) - delta
	if float(_notas["t"]) > 0.0 and not corta:
		return
	var i: int = _notas["i"]
	var l: Array = _notas["l"]
	if corta or i >= l.size():
		# un manotazo en las teclas y silencio
		for k in ["do", "re", "fa", "si"]:
			ZarekSonido.en(self, "gw_tecla_" + k, p, 3.0, 30.0, 0.5)
		_notas = {}
		_susto(0.9 if corta else 0.5)
		return
	if String(l[i]) != "":
		ZarekSonido.en(self, "gw_tecla_" + String(l[i]), p, -1.0 + _rng.randf_range(-3, 0), 30.0, 0.97)
	_notas["i"] = i + 1
	_notas["t"] = (0.62 if i < 14 else 0.62 - (i - 13) * 0.11) + _rng.randf_range(0.0, 0.08)

# ================================================================== cada fotograma
func _process(delta: float) -> void:
	avanzar(delta)

func avanzar(delta: float) -> void:
	for r in [triciclo, bici, ruedas]:
		if r == null:
			continue
		if r.anda:
			_mover_rodante(r, delta)
		else:
			_rodante_quieto(r, delta)
			_apartar(r)
	_bola_tick(delta)
	_vuela_tick(delta)
	_mecen_tick(delta)
	_notas_tick(delta)

## Fuera de la casa: la bicicleta da vueltas sola por el claro.
func fuera_tick(delta: float) -> void:
	_t_fuera -= delta
	if _t_fuera > 0.0:
		return
	_t_fuera = 5.0
	if hacer("bicicleta"):
		print("GW paranormal: bicicleta fuera")
		_t_fuera = _rng.randf_range(110.0, 190.0)

## Dónde está ahora lo último que se ha movido (para las fotos).
func foco() -> Vector3:
	match hechos.back() if not hechos.is_empty() else "":
		"triciclo": return triciclo.raiz.global_position + Vector3(0, 0.35, 0)
		"bicicleta": return bici.raiz.global_position + Vector3(0, 0.5, 0)
		"silla_ruedas": return ruedas.raiz.global_position + Vector3(0, 0.5, 0)
		"pelota": return pelota.global_position
	return ultimo_sitio
