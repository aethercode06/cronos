class_name GwBot
extends Node
## Bot de pruebas de GREYWOOD (GW_BOT=1, como los bots de Zarek): juega como una persona, andando con el joystick y
## la física de verdad, y comprueba que todo está bien conectado:
## - sube y baja cada escalera de punta a punta (las dos de la casa, la del sótano, la de las cámaras, el pasadizo a
##   la trampilla y los escalones de fuera) y mira que llega a la altura del piso de destino;
## - cruza cada puerta (la abre si hace falta) de un lado al otro;
## - se pone de pie en cada sala y mira que hay suelo a la altura de su planta.
## Cada fallo sale en el registro: BOT ATASCO (se queda parado: dice qué tiene delante), BOT NO_LLEGA (acaba a otra
## altura o lejos del sitio), BOT CAIDA (se cae a otra planta), BOT SIN_SUELO. Al final «GW BOT OK» o «GW BOT MAL n».
## GW_BOT_SOLO=escaleras|puertas|salas hace solo una parte.

var juego
var _verboso := OS.get_environment("GW_BOT_PUERTA") != ""
var fallos := 0
var pruebas := 0

func correr(j) -> void:
	juego = j
	# sin sustos ni habitantes que molesten
	for n in [juego.damian, juego.madre]:
		if n:
			(n as Node).set_meta("foto", true)
	await get_tree().create_timer(0.5).timeout
	var solo := OS.get_environment("GW_BOT_SOLO")
	# GW_BOT_RAYOS="x,y,z;…": qué hay debajo de cada punto (para buscar agujeros en el suelo)
	if OS.get_environment("GW_BOT_RAYOS") != "":
		for t in OS.get_environment("GW_BOT_RAYOS").split(";"):
			var c := t.split(",")
			_rayo_abajo(Vector3(float(c[0]), float(c[1]), float(c[2])))
	if solo == "" or solo == "escaleras":
		await _escaleras()
	if solo == "" or solo == "puertas":
		await _puertas()
	if solo == "" or solo == "salas":
		await _salas()
	print("GW BOT %s · %d pruebas · %d fallos" % ["OK" if fallos == 0 else "MAL %d" % fallos, pruebas, fallos])
	get_tree().quit()

# ------------------------------------------------------------------------------------------------ andar
func _poner(p: Vector3) -> void:
	var pl: AetherPlayerFP = juego.player
	pl.global_position = p
	pl.velocity = Vector3.ZERO
	for i in 25:
		await get_tree().physics_frame

## Anda por los puntos (x, z) de la ruta como una persona. Devuelve "" si llega o el fallo.
func _andar(ruta: Array, nombre: String, radio_final := 0.15) -> String:
	var pl: AetherPlayerFP = juego.player
	for k_obj in ruta.size():
		var o: Vector3 = ruta[k_obj]
		# al último punto hay que llegar de verdad (la altura se mira allí)
		var radio := radio_final if k_obj == ruta.size() - 1 else 0.3
		var quieto := 0.0
		var antes := pl.global_position
		var llego := false
		for i in 900:
			var d: Vector3 = o - pl.global_position
			d.y = 0
			if d.length() < radio:
				llego = true
				break
			var dir := d.normalized()
			pl.set_look(atan2(-dir.x, -dir.z), 0.0)
			pl.move_override = Vector2(0, -1)
			await get_tree().physics_frame
			if _verboso and i % 6 == 0:
				print("  bot %s · suelo %s" % [_v(pl.global_position), "sí" if pl.is_on_floor() else "no"])
			# ¿avanza?
			if i % 30 == 29:
				var mov := Vector2(pl.global_position.x - antes.x, pl.global_position.z - antes.z).length()
				antes = pl.global_position
				quieto = quieto + 0.5 if mov < 0.08 else 0.0
				if quieto >= 1.5:
					break
		pl.move_override = Vector2.ZERO
		if not llego:
			return "ATASCO en %s yendo a %s (delante: %s)" % [_v(pl.global_position), _v(o), _delante()]
	return ""

func _v(p: Vector3) -> String:
	return "(%.2f, %.2f, %.2f)" % [p.x, p.y, p.z]

## Qué tiene delante el jugador (rayo a la altura de la cintura y de las rodillas).
func _delante() -> String:
	var pl: AetherPlayerFP = juego.player
	var f := -pl.global_transform.basis.z
	f.y = 0
	f = f.normalized()
	var esp := pl.get_world_3d().direct_space_state
	var res := []
	for h in [0.35, 1.0]:
		var a := pl.global_position + Vector3(0, h, 0)
		var q := PhysicsRayQueryParameters3D.create(a, a + f * 0.9, 1)
		q.exclude = [pl.get_rid()]
		var r := esp.intersect_ray(q)
		if not r.is_empty():
			var co: Object = r["collider"]
			var nom := String((co as Node).name) if co is Node else "?"
			var cs := ""
			if co is CollisionObject3D and int(r.get("shape", 0)) >= 0:
				var owner_id := (co as CollisionObject3D).shape_find_owner(int(r["shape"]))
				var so := (co as CollisionObject3D).shape_owner_get_owner(owner_id)
				if so is Node3D:
					cs = " forma en %s" % _v((so as Node3D).global_position)
			res.append("%s a %.2f m a %.2f de alto%s" % [nom, (r["position"] as Vector3).distance_to(a), h, cs])
	return "nada" if res.is_empty() else "; ".join(res)

func _comprobar(nombre: String, fallo: String, y_fin: float, fin: Vector3 = Vector3.INF, tol := 0.3) -> void:
	pruebas += 1
	var pl: AetherPlayerFP = juego.player
	var p := pl.global_position
	if fallo == "" and absf(p.y - y_fin) > tol:
		fallo = ("CAIDA" if p.y < y_fin - 1.0 else "NO_LLEGA") + " a %.2f (esperada %.2f) en %s" % [p.y, y_fin, _v(p)]
	if fallo == "" and fin != Vector3.INF and Vector2(p.x - fin.x, p.z - fin.z).length() > 0.5:
		fallo = "NO_LLEGA: acaba en %s (esperado %s)" % [_v(p), _v(fin)]
	if fallo != "":
		fallos += 1
		print("BOT %s · %s" % [nombre, fallo])
	else:
		print("BOT %s · OK (y %.2f)" % [nombre, p.y])

func _abrir(id: String, desde: Vector3) -> void:
	if juego.puertas == null:
		return
	var d: Dictionary = juego.puertas.por_id(id)
	if not d.is_empty() and not d["abierta"]:
		juego.puertas.abrir(d, true, desde)
		await get_tree().create_timer(1.2).timeout

# ------------------------------------------------------------------------------------------------ escaleras
## Cada recorrido: nombre, de dónde sale (x, y, z), puntos (x, z), altura a la que tiene que acabar, puertas que hay
## que abrir antes. La vuelta se hace al revés desde donde acabó la ida.
func _escaleras() -> void:
	var recorridos := [
		["escalera principal", Vector3(-1.0, 0.9, 3.0), [Vector2(-3.0, 2.3), Vector2(-3.0, -3.3), Vector2(-2.4, -4.15), Vector2(2.3, -4.15), Vector2(2.3, 0.5)], 4.4, 0.8, []],
		["escalera de la tercera planta", Vector3(2.45, 4.5, -6.3), [Vector2(2.45, -8.15), Vector2(-3.3, -8.15), Vector2(-3.3, -6.5), Vector2(-1.0, -5.0)], 7.9, 4.4, []],
		["escalera del sótano", Vector3(4.5, 0.9, -0.2), [Vector2(4.5, -1.4), Vector2(4.5, -6.9), Vector2(4.2, -7.8)], -2.6, 0.8, [["0:4.5:-1", Vector3(4.5, 0.9, 0.5)]]],
		["escalera de las cámaras", Vector3(-0.5, -2.5, -8.0), [Vector2(-0.5, -8.6), Vector2(-0.5, -11.0), Vector2(-0.5, -18.6), Vector2(-0.5, -20.0)], -8.0, -2.6, [["-1:-0.5:-9", Vector3(-0.5, -2.5, -8.0)]]],
		["pasadizo a la trampilla", Vector3(-11.6, -2.5, -6.0), [Vector2(-13.0, -6.0), Vector2(-13.8, -6.0), Vector2(-16.9, -6.0), Vector2(-18.3, -6.0)], 0.0, -2.6, [["-1:-13:-6", Vector3(-11.6, -2.5, -6.0)]]],
		["escalinata de la entrada", Vector3(-0.5, 0.1, 15.0), [Vector2(-0.5, 11.0)], 0.8, 0.0, []],
		["escalones del porche trasero", Vector3(-0.5, 0.1, -15.0), [Vector2(-0.5, -11.0)], 0.8, 0.0, []],
		["escalones del porche este", Vector3(19.0, 0.1, 0.0), [Vector2(15.0, 0.0)], 0.8, 0.0, []],
	]
	for r in recorridos:
		for pu in r[5]:
			await _abrir(String(pu[0]), pu[1])
		await _poner(r[1])
		var ini: Vector3 = juego.player.global_position
		var pts: Array = []
		for q in r[2]:
			pts.append(Vector3(q.x, 0, q.y))
		var f := await _andar(pts, String(r[0]) + " (subir)")
		_comprobar(String(r[0]) + " · ida", f, float(r[3]), pts[pts.size() - 1])
		# vuelta por donde vino, hasta donde empezó
		var vuelta: Array = []
		for k in range(pts.size() - 2, -1, -1):
			vuelta.append(pts[k])
		vuelta.append(Vector3(ini.x, 0, ini.z))
		f = await _andar(vuelta, String(r[0]) + " (bajar)")
		_comprobar(String(r[0]) + " · vuelta", f, float(r[4]), vuelta[vuelta.size() - 1])

# ------------------------------------------------------------------------------------------------ puertas
func _puertas() -> void:
	if juego.puertas == null:
		return
	var una := OS.get_environment("GW_BOT_PUERTA")
	for d in juego.puertas.puertas:
		var id := String(d["id"])
		if una != "" and id != una:
			continue
		var m: Vector3 = juego.puertas.centro(d)
		var n2: Array = d.get("n", [1.0, 0.0])
		var nn := Vector3(float(n2[0]), 0.0, float(n2[1])).normalized()
		var y := float(d.get("y0", m.y))
		var a := Vector3(m.x, y, m.z) + nn * 1.0
		var b := Vector3(m.x, y, m.z) - nn * 1.0
		# los dos lados tienen que tener suelo (si no, la puerta no lleva a ninguna parte)
		var sa := _suelo(a, y)
		var sb := _suelo(b, y)
		if is_inf(sa) or is_inf(sb):
			pruebas += 1
			fallos += 1
			print("BOT puerta %s · SIN_SUELO al otro lado (%s: %s · %s: %s)" % [id, _v(a), "sí" if not is_inf(sa) else "NO", _v(b), "sí" if not is_inf(sb) else "NO"])
			continue
		# se abre siempre desde el lado de donde se sale (una entornada hacia aquí taparía el paso)
		juego.puertas.abrir(d, true, a)
		await get_tree().create_timer(1.2).timeout
		await _poner(Vector3(a.x, sa + 0.1, a.z))
		var nom := "puerta %s (%s ↔ %s)" % [id, d.get("lado_n", ""), d.get("lado_menos_n", "")]
		var f := await _andar([b], nom, 0.3)
		_comprobar(nom + " · ida", f, sb, b, 0.5)
		if f == "":
			f = await _andar([a], nom, 0.3)
			_comprobar(nom + " · vuelta", f, sa, a, 0.5)

## Altura del suelo en (x, z) cerca de y (INF si no hay).
func _suelo(p: Vector3, y: float) -> float:
	var esp := (juego as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 1.2, p.z), Vector3(p.x, y - 0.9, p.z), 1)
	q.exclude = [juego.player.get_rid()]
	var r := esp.intersect_ray(q)
	if r.is_empty():
		return INF
	return (r["position"] as Vector3).y

# ------------------------------------------------------------------------------------------------ salas
func _salas() -> void:
	var niveles: Dictionary = juego.datos["niveles"]
	for s in juego.datos.get("salas", []):
		var lv := String(s["lv"])
		if not niveles.has(lv):
			continue
		var y := float(niveles[lv]["y"])
		var pts := PackedVector2Array()
		for q in s["p"]:
			pts.append(Vector2(float(q[0]), float(q[1])))
		var c := Vector2.ZERO
		for q in pts:
			c += q
		c /= pts.size()
		# un punto de dentro con suelo (el centro o, si cae fuera o sobre un hueco, el más cercano que sirva)
		var hecho := false
		for k in 12:
			var cand := c if k == 0 else c + Vector2(cos(k * 0.9), sin(k * 0.9)) * (0.6 + k * 0.25)
			if not Geometry2D.is_point_in_polygon(cand, pts):
				continue
			var sy := _suelo(Vector3(cand.x, 0, cand.y), y)
			if is_inf(sy) or absf(sy - y) > 0.35:
				continue
			await _poner(Vector3(cand.x, sy + 0.15, cand.y))
			_comprobar("sala %s (%s)" % [String(s["n"]), lv], "", sy)
			hecho = true
			break
		if not hecho:
			pruebas += 1
			fallos += 1
			print("BOT sala %s (%s) · SIN_SUELO a la altura %.2f" % [String(s["n"]), lv, y])

func _rayo_abajo(p: Vector3) -> void:
	var esp := (juego as Node3D).get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3(0, -3.0, 0), 0xFFFFFFFF)
	var r := esp.intersect_ray(q)
	if r.is_empty():
		print("RAYO %s · nada en 3 m" % _v(p))
		return
	var co: Object = r["collider"]
	var info := String((co as Node).name) if co is Node else "?"
	if co is CollisionObject3D:
		var so := (co as CollisionObject3D).shape_owner_get_owner((co as CollisionObject3D).shape_find_owner(int(r["shape"])))
		if so is CollisionShape3D:
			var sh := (so as CollisionShape3D).shape
			info += " · %s en %s" % [sh.get_class(), _v((so as Node3D).global_position)]
			if sh is BoxShape3D:
				info += " tamaño %s" % _v((sh as BoxShape3D).size)
	print("RAYO %s · toca en y %.3f · %s" % [_v(p), (r["position"] as Vector3).y, info])
