extends Node3D
class_name GwBloqueos
## Cerrarle el paso a Damian: junto a una puerta cerrada, BLOQUEAR arrastra delante un mueble de la sala (una silla
## aguanta poco; una cómoda, mucho). Él la golpea hasta tirarla. Y agachado junto a una puerta, MIRAR: por el ojo de la
## cerradura se ve la sala de al lado sin abrir.

const MUEBLES := {"armchair": 6, "chair": 4, "nightstand": 4, "side_table": 4, "bench": 6, "baul": 7, "trunk": 7, "chest": 7, "crate": 5, "barrel": 6, "comoda": 10, "commode": 10, "drawer": 10}

var juego: Node3D
var partida: GwPartida
var mirando := false
var bloqueadas := 0
var tiradas := 0
var _ojo: Camera3D
var _mascara: Control
var _capa: CanvasLayer
var _t_mira := 0.0
var _cand := {}          # lo que se puede hacer ahora mismo
var _t_busca := 0.0
var _moviendo := false
var _claro: OmniLight3D

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	_ojo = Camera3D.new()
	_ojo.fov = 58.0
	_ojo.far = 60.0
	_ojo.near = 0.03
	add_child(_ojo)
	# al otro lado casi nunca hay luz: el ojo se acostumbra (abre) y entra algo de claridad por la cerradura
	_claro = OmniLight3D.new()
	_claro.light_color = Color(0.62, 0.72, 0.85)
	_claro.light_energy = 1.1
	_claro.light_specular = 0.2
	_claro.omni_range = 9.0
	_claro.omni_attenuation = 0.7
	_claro.shadow_enabled = false
	_claro.visible = false
	_ojo.add_child(_claro)
	_capa = CanvasLayer.new()
	_capa.layer = 58
	_capa.visible = false
	add_child(_capa)
	_mascara = Control.new()
	_mascara.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mascara.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mascara.draw.connect(_dibujar)
	_capa.add_child(_mascara)
	_completar()

## En cada sala con puerta, al menos un mueble que se pueda arrastrar: donde no hay (o todos tienen cosas encima), una
## silla contra la pared; en el sótano y arriba del todo, una caja.
func _completar() -> void:
	var salas := {}
	for d in juego.puertas.puertas:
		if String(d["k"]) in ["secreta", "principal"] or not String(d["lv"]) in ["-1", "0", "1", "2"]:
			continue
		for l in [d["lado_n"], d["lado_menos_n"]]:
			salas["%s|%s" % [d["lv"], l]] = true
	var puestas := 0
	for k in salas:
		var lv: String = String(k).get_slice("|", 0)
		var sala: String = String(k).get_slice("|", 1)
		if "orche" in sala or "Balcón" in sala or "sótano" in sala and lv == "0":
			continue
		var hay := false
		for par in juego.interior.piezas_nodos:
			var n: Node3D = par[0]
			if is_instance_valid(n) and String(par[1].get("sala", "")) == sala and String(par[1].get("lv", "")) == lv and n.is_inside_tree() and _aguanta(String(par[1]["m"]).get_file()) > 0:
				var ab := _caja(n)
				if ab.size.y < 1.7 and maxf(ab.size.x, ab.size.z) < 2.1 and not _con_cosas(n, ab):
					hay = true
					break
		if hay:
			continue
		var s: Dictionary = juego.terror._suelo_de(sala)
		if s.is_empty():
			continue
		var m: String = "zarek/muebles/wooden_crate_02" if lv in ["-1", "2"] else ["zarek/muebles/painted_wooden_chair_01", "zarek/muebles/painted_wooden_chair_02"][puestas % 2]
		var sitios: Array = juego.terror._sitios_pared(s, 0.42)
		for q in sitios:
			var p: Vector3 = q[0]
			var libre := true
			for d in juego.puertas.puertas:
				if String(d["lv"]) == lv and Vector2(p.x - float(d["m"][0]), p.z - float(d["m"][1])).length() < float(d["w"]) * 0.5 + 0.65:
					libre = false
			if not libre or (juego.lleno and juego.lleno.ocupado(p, 0.4)) or (juego.orden and not juego.orden.hueco(p, 0.24, 0.8)):
				continue
			var n: Node3D = (load("res://%s.glb" % m) as PackedScene).instantiate()
			juego.interior.plantas[lv].add_child(n)
			n.global_position = p
			n.rotation.y = float(q[1]) + (0.15 if puestas % 2 else -0.1)
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				var g := mi as MeshInstance3D
				g.visibility_range_end = 14.0
				for i in g.mesh.get_surface_count():
					g.set_surface_override_material(i, juego.interior.sucio(g.get_active_material(i)))
			juego.interior.piezas_nodos.append([n, {"m": m, "sala": sala, "lv": lv, "p": [p.x, p.y, p.z], "r": n.rotation.y}])
			if juego.fisica:
				juego.fisica.hacer_suelto(n, "golpe_madera", false, 9.0 if lv in ["-1", "2"] else 5.0)
			if juego.orden:
				juego.orden.mete(n)
			puestas += 1
			break
	print("GW bloqueos: %d sillas y cajas más (%d salas con puerta)" % [puestas, salas.size()])

## El ojo de la cerradura: un círculo sobre una falda, con el borde borroso.
func _dibujar() -> void:
	var s := _mascara.size
	var c := Vector2(s.x * 0.5, s.y * 0.4)
	var r := s.y * 0.24
	var pts := PackedVector2Array()
	for i in 41:
		var a := lerpf(PI * 0.5 + 0.42, PI * 2.5 - 0.42, i / 40.0)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	pts.append(Vector2(c.x + r * 0.62, s.y * 0.9))
	pts.append(Vector2(c.x - r * 0.62, s.y * 0.9))
	# todo lo de fuera, en negro: dos mitades alrededor del agujero
	var izq := PackedVector2Array([Vector2(c.x, 0), Vector2(0, 0), Vector2(0, s.y), Vector2(c.x, s.y)])
	var der := PackedVector2Array([Vector2(c.x, 0), Vector2(s.x, 0), Vector2(s.x, s.y), Vector2(c.x, s.y)])
	for lado in [izq, der]:
		for pg in Geometry2D.clip_polygons(lado, pts):
			_mascara.draw_colored_polygon(pg, Color(0, 0, 0, 1))
	for k in 5:
		var cerrado := pts.duplicate()
		cerrado.append(pts[0])
		_mascara.draw_polyline(cerrado, Color(0, 0, 0, 0.32), 6.0 + k * 9.0, true)

# ================================================================================================== qué se puede hacer
## Se llama cada fotograma; busca cada 0,25 s.
func tick(delta: float) -> void:
	if mirando:
		_t_mira += delta
		var pl: AetherPlayerFP = juego.player
		if _t_mira > 9.0 or pl.move_override.length() > 0.4 or Input.get_vector("left", "right", "up", "down").length() > 0.3 or partida.preso:
			dejar_de_mirar()
		return
	_t_busca -= delta
	if _t_busca <= 0.0:
		_t_busca = 0.25
		_cand = _buscar()

func opcion() -> String:
	if mirando:
		return "DEJAR DE MIRAR"
	return String(_cand.get("txt", ""))

func hacer() -> void:
	if mirando:
		dejar_de_mirar()
		return
	if _cand.is_empty() or _moviendo:
		return
	var c := _cand
	_cand = {}
	match String(c["k"]):
		"mirar":
			_mirar(c["d"])
		"bloquear":
			bloquear(c["d"], c["m"])
		"quitar":
			quitar(c["d"])

func _buscar() -> Dictionary:
	if juego.puertas == null or not juego.historia.escondido.is_empty() or partida.preso:
		return {}
	var o: Dictionary = juego.puertas.buscar(juego.player.camera)
	if o.is_empty():
		return {}
	var d: Dictionary = o["d"]
	if d["abierta"] or String(d["k"]) in ["secreta", "principal"]:
		return {}
	if d.has("bloqueo"):
		return {"k": "quitar", "d": d, "txt": {"cerrojo": "DESCORRER", "cadena": "QUITAR LA CADENA"}.get(String(d["bloqueo"]["m"]), "APARTAR EL MUEBLE")} if _mi_lado(d) == String(d["bloqueo"]["sala"]) else {}
	if juego.player.crouching:
		return {"k": "mirar", "d": d, "txt": "MIRAR"}
	if not (d["cerrojo"] as Dictionary).is_empty() and not bool(d.get("libre", false)):
		return {}
	var m := mueble_para(d)
	return {} if m.is_empty() else {"k": "bloquear", "d": d, "m": m, "txt": "BLOQUEAR"}

func _mi_lado(d: Dictionary) -> String:
	return juego.puertas.sala_jugador(d, juego.player.global_position)

static func _aguanta(m: String) -> int:
	var l := m.to_lower()
	for k in MUEBLES:
		if k in l:
			return MUEBLES[k]
	return 0

func _caja(n: Node3D) -> AABB:
	return juego.terror._caja_mundo(n)

## El mejor mueble de la sala para esa puerta: cerca, que aguante, y sin cosas encima (se quedarían en el aire).
func mueble_para(d: Dictionary) -> Dictionary:
	var sala := _mi_lado(d)
	var c: Vector3 = juego.puertas.centro(d)
	var mejor := {}
	var bs := -INF
	for par in juego.interior.piezas_nodos:
		if not is_instance_valid(par[0]):     # algo que se ha roto
			continue
		var n: Node3D = par[0]
		var p: Dictionary = par[1]
		if not is_instance_valid(n) or not n.is_visible_in_tree() or String(p.get("sala", "")) != sala or n.has_meta("bloquea"):
			continue
		var ag := _aguanta(String(p["m"]).get_file())
		if ag == 0:
			continue
		var q := n.global_position
		var dist := Vector2(q.x - c.x, q.z - c.z).length()
		if dist > 8.0 or absf(q.y - float(d["y0"])) > 1.0:
			continue
		var ab := _caja(n)
		if ab.size.y > 1.7 or maxf(ab.size.x, ab.size.z) > 2.1 or _con_cosas(n, ab):
			continue
		var s := float(ag) - dist * 0.9
		if s > bs:
			bs = s
			mejor = {"n": n, "ag": ag, "caja": ab, "m": String(p["m"]).get_file()}
	return mejor

func _con_cosas(n: Node3D, ab: AABB) -> bool:
	if n.get_parent() is RigidBody3D:
		return false
	var arriba := Vector3(ab.get_center().x, ab.end.y, ab.get_center().z)
	if juego.lleno:
		for s in juego.lleno._sitios:
			var q: Vector3 = s[0]
			if q.x > ab.position.x - 0.05 and q.x < ab.end.x + 0.05 and q.z > ab.position.z - 0.05 and q.z < ab.end.z + 0.05 and q.y > ab.position.y + 0.2 and q.y < ab.end.y + 0.3:
				return true
	for par in juego.interior.piezas_nodos:
		if not is_instance_valid(par[0]):
			continue
		var m: Node3D = par[0]
		if m == n or not is_instance_valid(m):
			continue
		var q := m.global_position
		if q.x > ab.position.x and q.x < ab.end.x and q.z > ab.position.z and q.z < ab.end.z and q.y > ab.position.y + 0.15 and q.y < arriba.y + 0.3:
			return true
	for ob in juego.historia.objetos:
		if (ob["pos"] as Vector3).distance_to(arriba) < maxf(ab.size.x, ab.size.z) * 0.6 + 0.1:
			return true
	return false

# ================================================================================================== bloquear
## El choque invisible del mueble (caja de interior.gd) que está en su sitio.
func _choque(ab: AABB) -> CollisionShape3D:
	var c := ab.get_center()
	for cs in juego.interior._cuerpo.get_children():
		if cs is CollisionShape3D:
			var q: Vector3 = (cs as CollisionShape3D).global_position
			if absf(q.y - c.y) < 0.5 and Vector2(q.x - c.x, q.z - c.z).length() < 0.22:
				return cs
	return null

func bloquear(d: Dictionary, m: Dictionary, al_momento := false) -> bool:
	var n: Node3D = m["n"]
	if not is_instance_valid(n):
		return false
	var rb := n.get_parent() as RigidBody3D
	var mueve: Node3D = rb if rb else n
	if rb:
		rb.freeze = true
	var ab: AABB = m["caja"]
	var cs := _choque(ab) if rb == null else null
	var c: Vector3 = juego.puertas.centro(d)
	var nn := Vector3(float(d["n"][0]), 0, float(d["n"][1]))
	var sala := _mi_lado(d)
	var hacia := nn if String(d["lado_n"]) == sala else -nn
	# de frente: su lado largo a lo largo de la puerta
	var loc := _caja_local(mueve, n)
	var largo_x := loc.size.x >= loc.size.z
	var u := Vector3(float(d["u"][0]), 0, float(d["u"][1]))
	var yaw := atan2(-u.z, u.x) if largo_x else atan2(u.x, u.z)
	# el respaldo contra la hoja, si se puede (la vuelta que menos gire)
	if absf(wrapf(yaw - mueve.global_rotation.y, -PI, PI)) > PI / 2:
		yaw += PI
	yaw = mueve.global_rotation.y + wrapf(yaw - mueve.global_rotation.y, -PI, PI)
	var fondo := loc.size.z if largo_x else loc.size.x
	var b := Basis(Vector3.UP, yaw)
	var centro := Vector3(c.x, 0, c.z) + hacia * (float(d["muro"]) * 0.5 + fondo * 0.5 + 0.05)
	var des := b * Vector3(loc.get_center().x, 0, loc.get_center().z)
	var destino := Vector3(centro.x - des.x, float(d["y0"]) - loc.position.y, centro.z - des.z)
	d["bloqueo"] = {"n": mueve, "cs": cs, "vida": int(m["ag"]) + (1 if partida.dif == 0 else 0), "sala": sala, "hacia": hacia, "m": m["m"], "cd": Vector3.ZERO}
	mueve.set_meta("bloquea", true)
	n.set_meta("bloquea", true)
	bloqueadas += 1
	if al_momento:
		mueve.global_position = destino
		mueve.global_rotation.y = yaw
		if cs:
			cs.global_transform = Transform3D(b, Vector3(centro.x, cs.global_position.y, centro.z))
		return true
	_moviendo = true
	var pl: AetherPlayerFP = juego.player
	# quien empuja se aparta para no quedarse dentro del mueble
	var v := Vector3(pl.global_position.x - c.x, 0, pl.global_position.z - c.z)
	var falta := fondo + 0.95 + float(d["muro"]) * 0.5 - v.dot(hacia)
	pl.pies_quietos = true
	var t := 0.95
	ZarekSonido.en(juego, "gw_arrastre", (ab.get_center() + centro) * 0.5, 4.0, 22.0, 0.9)
	if juego.evan and juego.evan.mano:
		juego.evan.mano.accion("empujar", 0.9)
	partida.vibrar(140, 0.4)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(mueve, "global_position", destino, t).set_trans(Tween.TRANS_SINE)
	tw.tween_property(mueve, "global_rotation:y", yaw, t * 0.7).set_trans(Tween.TRANS_SINE)
	if falta > 0.0:
		tw.tween_property(pl, "global_position", pl.global_position + hacia * falta, t * 0.6).set_trans(Tween.TRANS_SINE)
	# la vista baja a lo que empuja
	var v2 := Vector3(-hacia.x, 0, -hacia.z)
	var y0 := pl.rotation.y
	var y1 := y0 + wrapf(atan2(-v2.x, -v2.z) - y0, -PI, PI)
	var p0: float = pl._pitch
	tw.tween_method(func(k: float): pl.set_look(lerpf(y0, y1, k), lerpf(p0, -0.38, k)), 0.0, 1.0, t * 0.7).set_trans(Tween.TRANS_SINE)
	if cs:
		cs.disabled = true
	tw.chain().tween_callback(func():
		_moviendo = false
		pl.pies_quietos = false
		if cs:
			cs.global_transform = Transform3D(b, Vector3(centro.x, cs.global_position.y, centro.z))
			cs.disabled = false
		ZarekSonido.en(juego, "impacto_mueble", centro + Vector3(0, 0.4, 0) + Vector3(0, float(d["y0"]), 0), -4.0, 16.0))
	if juego.damian:
		juego.damian.oir(c, 7.0)
	partida.consejo("bloqueo", "Aguantará unos golpes. Una silla, pocos; una cómoda, muchos. Busca otra salida mientras tanto.")
	return true

func _caja_local(raiz: Node3D, n: Node3D) -> AABB:
	var inv := Transform3D(Basis(Vector3.UP, raiz.global_rotation.y), raiz.global_position).affine_inverse()
	var caja := AABB()
	var pri := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = inv * (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		caja = b if pri else caja.merge(b)
		pri = false
	return caja

## Se aparta a un lado (tú) o sale despedido hacia dentro (él).
func quitar(d: Dictionary, a_golpes := false) -> void:
	var bl: Dictionary = d["bloqueo"]
	d.erase("bloqueo")
	if String(bl["m"]) == "cerrojo":        # el del refugio (refugio.gd): roto o descorrido
		if a_golpes:
			partida.refugio.roto()
		else:
			partida.refugio.soltar_cerrojo()
		return
	var n: Node3D = bl["n"]
	if String(bl["m"]) == "cadena":
		if is_instance_valid(n):
			n.queue_free()
		if not a_golpes:
			partida.inventos.llevo["cadena"] = mini(partida.inventos.tope("cadena"), int(partida.inventos.llevo["cadena"]) + 1)
		return
	if not is_instance_valid(n):
		return
	n.remove_meta("bloquea")
	for h in n.find_children("*", "Node3D", true, false):
		if h.has_meta("bloquea"):
			h.remove_meta("bloquea")
	var hacia: Vector3 = bl["hacia"]
	var u := Vector3(float(d["u"][0]), 0, float(d["u"][1]))
	var a := n.global_position
	var sp := get_world_3d().direct_space_state
	var cs: CollisionShape3D = bl["cs"]
	if cs:
		cs.disabled = true
	# hacia dónde hay sitio: a los lados de la puerta mejor que en medio
	var destino := a + hacia * 1.25
	for op in [u * (float(d["w"]) * 0.5 + 0.75) + hacia * 0.25, -u * (float(d["w"]) * 0.5 + 0.75) + hacia * 0.25, u * 1.3 + hacia * 1.0, -u * 1.3 + hacia * 1.0]:
		var o := a + Vector3(0, 0.4, 0)
		if sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + op + (op as Vector3).normalized() * 0.4, 1)).is_empty():
			destino = a + op
			break
	var rb := n as RigidBody3D
	ZarekSonido.en(juego, "madera_rota" if a_golpes else "gw_arrastre", a + Vector3(0, 0.5, 0), 4.0 if a_golpes else 0.0, 30.0)
	var giro := n.global_rotation.y + (0.7 if a_golpes else 0.0)
	var de := destino - a
	var tw := create_tween().set_parallel(true)
	tw.tween_property(n, "global_position", destino, 0.35 if a_golpes else 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "global_rotation:y", giro, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func():
		if cs:
			cs.global_transform = Transform3D(Basis(Vector3.UP, giro), cs.global_position + de)
			cs.disabled = false
		if rb:
			rb.freeze = false)

## Un golpe de Damian (o la madre, que la abre de una vez).
func porrazo(d: Dictionary, fuerza := 1) -> void:
	if not d.has("bloqueo"):
		return
	var bl: Dictionary = d["bloqueo"]
	bl["vida"] = int(bl["vida"]) - fuerza
	var c: Vector3 = juego.puertas.centro(d)
	ZarekSonido.en(juego, "golpes" if int(bl["vida"]) % 2 == 0 else "portazo", c, 6.0, 40.0, 0.85)
	var lejos: float = juego.player.global_position.distance_to(c)
	if lejos < 9.0:
		juego.player.shake(2.0 * (1.0 - lejos / 10.0))
		partida.vibrar(140, 1.0 - lejos / 10.0)
		if juego.evan:
			juego.evan.asustar(0.9)
	if int(bl["vida"]) <= 0:
		tiradas += 1
		quitar(d, true)
		d["libre"] = true
		var dm: GwDamian = juego.damian
		juego.puertas.abrir(d, true, dm.global_position if dm and fuerza < 90 else c - (bl["hacia"] as Vector3), 0.0, true)
		ZarekSonido.en(juego, "portazo", c, 8.0, 50.0, 0.7)
		return
	# el mueble recula un palmo y vuelve
	if juego.entidad:
		juego.entidad._temblar_puerta(d)
	var n: Node3D = bl["n"]
	if is_instance_valid(n):
		var a := n.global_position
		var tw := create_tween()
		tw.tween_property(n, "global_position", a + (bl["hacia"] as Vector3) * 0.05, 0.06)
		tw.tween_property(n, "global_position", a, 0.12)

# ================================================================================================== mirar
func _mirar(d: Dictionary) -> void:
	var c: Vector3 = juego.puertas.centro(d)
	var nn := Vector3(float(d["n"][0]), 0, float(d["n"][1]))
	var fuera := -nn if String(d["lado_n"]) == _mi_lado(d) else nn
	mirando = true
	_t_mira = 0.0
	var pl: AetherPlayerFP = juego.player
	pl.pies_quietos = true
	_ojo.global_position = Vector3(c.x, float(d["y0"]) + 1.02, c.z) + fuera * (float(d["muro"]) * 0.5 + 0.09)
	_ojo.look_at(_ojo.global_position + fuera, Vector3.UP)
	_ojo.environment = pl.camera.environment
	_ojo.attributes = pl.camera.attributes
	_ojo.cull_mask = pl.camera.cull_mask & ~(1 << 19)
	_ojo.current = true
	_claro.visible = true
	_capa.visible = true
	_mascara.queue_redraw()
	ZarekSonido.en(juego, "impacto_tela", c, -18.0, 5.0)

func dejar_de_mirar() -> void:
	if not mirando:
		return
	mirando = false
	_capa.visible = false
	_claro.visible = false
	juego.player.camera.current = true
	juego.player.pies_quietos = false

## En el guardado no se quedan (los muebles vuelven a su sitio al cargar).
func soltar_todo() -> void:
	dejar_de_mirar()
