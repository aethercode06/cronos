extends Node3D
class_name GwArmas
## Evan no lleva armas: lo que tiene contra Damian son las trampas (trampas.gd, inventos.gd), el flash y lo que lance.
## Aquí queda lo común a todo lo que se coge: dónde se puede dejar algo para que siempre se alcance (`sitio`, `suelo`,
## `alcanzable`), lo lanzado que le da a Damian (`_lanzados`) y el revólver del padre, sin una sola bala: se mira.

const REVOLVER := "res://greywood/objetos/w_revolver.glb"

var juego: Node3D
var partida: GwPartida
var dados := 0
var _rev := Vector3.INF
var _rng := RandomNumberGenerator.new()

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	_rng.randomize()
	_poner_revolver()

func _poner_revolver() -> void:
	var p := sitio("Oficina del padre")
	if p == Vector3.INF or not ResourceLoader.exists(REVOLVER):
		return
	var raiz := Node3D.new()
	add_child(raiz)
	var m: Node3D = (load(REVOLVER) as PackedScene).instantiate()
	raiz.add_child(m)
	ZarekMateriales.arreglar(m)
	var c := GwPuertas._caja(m)
	m.scale *= 0.27 / maxf(0.001, maxf(c.size.x, maxf(c.size.y, c.size.z)))
	# tumbado: el lado más fino, hacia arriba
	var t := c.size
	if t.x <= t.y and t.x <= t.z:
		m.rotation.z = PI / 2
	elif t.z <= t.y:
		m.rotation.x = PI / 2
	c = GwPuertas._caja(raiz)
	m.position -= Vector3(c.get_center().x, c.position.y, c.get_center().z)
	raiz.global_position = p + Vector3(0, 0.004, 0)
	raiz.rotation.y = _rng.randf() * TAU
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visibility_range_end = 14.0
	_rev = p + Vector3(0, 0.05, 0)

func puntos() -> Array:
	return [] if _rev == Vector3.INF else [{"k": "revolver", "p": _rev, "r": 1.9, "peso": 1.0, "txt": "MIRAR EL REVÓLVER"}]

func mirar_revolver() -> void:
	ZarekSonido.en(juego, "pomo_cerrado", _rev, -8.0, 6.0, 2.0)
	juego.aviso("El tambor está vacío. Seis casquillos en el cajón, y ningún agujero en las paredes. Las seis le dieron a él.")

## Encima de un mueble de la sala y, si no hay sitio, en el suelo junto a la pared.
func sitio(sala: String) -> Vector3:
	var t: GwTerror = juego.terror
	if t == null:
		return Vector3.INF
	# varios intentos: tiene que poder cogerse de pie, sin nada delante, y no encima de otra cosa que se coja
	for k in 16:
		var p := t._encima_de_algo(sala)
		if p == Vector3.INF:
			break
		if alcanzable(p, sala):
			_usados.append(p)
			return p
	for k in 24:
		var p := suelo(sala)
		if p != Vector3.INF and alcanzable(p, sala):
			_usados.append(p)
			return p
	# en mitad del suelo, en un sitio por el que se anda
	for k in 90:
		var p := _suelo_libre(sala)
		if p != Vector3.INF and alcanzable(p, sala):
			_usados.append(p)
			return p
	print("GW sitio: nada bueno en ", sala)
	# lo más lejos posible de lo ya puesto: dos cosas en el mismo punto no se pueden coger bien
	var u := Vector3.INF
	var bd := -1.0
	for k in 40:
		var c := suelo(sala)
		if c == Vector3.INF:
			break
		var d := 9.0
		for q in _usados:
			d = minf(d, c.distance_to(q))
		if d > bd:
			bd = d
			u = c
	_usados.append(u)
	return u

var _usados: Array = []
## ¿Se puede coger lo que haya en p? Hace falta un hueco de pie a menos de 1,2 m, al que se llegue andando desde una
## puerta de la sala, y verlo desde los ojos.
func alcanzable(p: Vector3, sala: String) -> bool:
	for q in _usados:
		if p.distance_to(q) < 0.45:
			return false
	for ob in juego.historia.objetos:
		if p.distance_to(ob["pos"]) < 0.5:
			return false
	if p.distance_to(GwRelato.MESA_SEG) < 0.6:       # ahí va la cizalla
		return false
	if juego.orden and not juego.orden.hueco(p, 0.16, 0.18):
		return false
	var y0 := INF
	var lv := ""
	for x in juego.datos.get("suelos", []):
		if String(x["n"]) == sala:
			y0 = float(x["y"])
			lv = String(x["lv"])
	if y0 == INF:
		return true
	var esp := get_world_3d().direct_space_state
	var cam: GwCamino = juego.damian.camino if juego.damian else null
	var puerta := Vector3.INF
	for d in juego.puertas.puertas:
		if String(d["lv"]) == lv and sala in [String(d["lado_n"]), String(d["lado_menos_n"])] and (d["cerrojo"] as Dictionary).is_empty():
			puerta = Vector3(float(d["m"][0]), y0, float(d["m"][1]))
	var cs := CapsuleShape3D.new()
	cs.radius = 0.27
	cs.height = 1.5
	var qs := PhysicsShapeQueryParameters3D.new()
	qs.shape = cs
	qs.collision_mask = 1
	qs.exclude = [juego.player.get_rid()]
	for r in [0.7, 0.95, 1.15]:
		for k in 12:
			var o := Vector3(p.x + cos(k * TAU / 12.0) * r, y0, p.z + sin(k * TAU / 12.0) * r)
			qs.transform = Transform3D(Basis(), o + Vector3(0, 0.98, 0))
			if not esp.intersect_shape(qs, 1).is_empty():
				continue
			var ojos := o + Vector3(0, 1.6, 0)
			var hasta := p + Vector3(0, 0.06, 0)
			if not esp.intersect_ray(PhysicsRayQueryParameters3D.create(ojos, hasta, 1 | 8)).is_empty():
				continue
			if cam and cam.hay and puerta != Vector3.INF:
				var ru := cam.ruta(lv, puerta, o)
				if ru.is_empty() or ru[ru.size() - 1].distance_to(Vector2(o.x, o.z)) > 0.45:
					continue
			return true
	return false

## En el suelo, siempre, y sin nada más que se coja al lado (cepos, tablas).
func en_suelo(sala: String) -> Vector3:
	for k in 100:
		var p := suelo(sala) if k < 24 else _suelo_libre(sala)
		if p != Vector3.INF and alcanzable(p, sala):
			_usados.append(p)
			return p
	return sitio(sala)

func _suelo_libre(sala: String) -> Vector3:
	for x in juego.datos.get("suelos", []):
		if String(x["n"]) != sala:
			continue
		var pol := PackedVector2Array()
		for q in x["p"]:
			pol.append(Vector2(q[0], q[1]))
		var a := pol[0]
		var b := pol[0]
		for q in pol:
			a = a.min(q)
			b = b.max(q)
		var c := Vector2(_rng.randf_range(a.x + 0.3, b.x - 0.3), _rng.randf_range(a.y + 0.3, b.y - 0.3))
		if not Geometry2D.is_point_in_polygon(c, pol):
			return Vector3.INF
		var y := float(x["y"])
		var r := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(c.x, y + 1.2, c.y), Vector3(c.x, y - 0.3, c.y), 1 | 8))
		if r.is_empty() or absf((r["position"] as Vector3).y - y) > 0.06:
			return Vector3.INF
		return Vector3(c.x, y + 0.02, c.y)
	return Vector3.INF

func suelo(sala: String) -> Vector3:
	var s := {}
	for x in juego.datos.get("suelos", []):
		if String(x["n"]) == sala:
			s = x
	if s.is_empty():
		return Vector3.INF
	var l: Array = juego.terror._sitios_pared(s, 0.4)
	return l[_rng.randi() % l.size()][0] if not l.is_empty() else Vector3.INF

func tick(_delta: float) -> void:
	_lanzados()

## Algo lanzado que le da en el cuerpo.
func _lanzados() -> void:
	var fi: GwFisica = juego.fisica
	var dm: GwDamian = juego.damian
	if fi == null or dm == null or not dm.visible or fi.ultimo_lanzado == null:
		return
	if not is_instance_valid(fi.ultimo_lanzado) or Time.get_ticks_msec() - fi.t_lanzado > 1600:
		fi.ultimo_lanzado = null
		return
	var rb: RigidBody3D = fi.ultimo_lanzado
	var v := rb.global_position - dm.global_position
	if Vector2(v.x, v.z).length() < 0.62 and v.y > 0.1 and v.y < 2.0 and rb.linear_velocity.length() > 2.2:
		if dm.herir("golpe", 1.0 + minf(1.2, rb.mass * 0.15), 0.2 + minf(0.5, rb.mass * 0.06)):
			partida.vibrar(70, 0.5)
			dados += 1
		rb.linear_velocity = -rb.linear_velocity * 0.25 + Vector3(0, 0.8, 0)
		fi.ultimo_lanzado = null
