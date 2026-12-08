class_name ZarekRegistro
## Muebles que se pueden registrar: mesillas, cómodas, escritorios, armarios, aparadores y baúles.
## Al registrar sale de verdad un cajón (o se abre una puertecita o la tapa) y a veces hay algo dentro:
## pilas, bengalas, tablones, una cerilla para nada… o nada. Cada partida el botín cambia de sitio.
## También grifos, lavabos, váteres y el piano, que hacen ruido (y pueden servir para distraerle).

const CAJONES := ["nightstand", "commode", "drawer", "dresser", "desk", "sideboard", "bureau", "vanity"]
const PUERTAS := ["cabinet", "wardrobe", "cupboard"]
const TAPAS := ["chest", "trunk", "baul"]
const RUIDOSOS := {"sink": "grifo", "washbasin": "grifo", "lavabo": "grifo", "toilet": "cisterna", "bathtub": "grifo", "tub": "grifo",
	"piano": "piano"}

static func preparar(m: ZarekMansion) -> Array:
	var lista: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = m.partida_seed + 99
	for c in m._house.get_children():
		if not (c is Node3D) or (c as Node3D).scene_file_path == "":
			continue
		var n := c as Node3D
		var nombre := n.scene_file_path.get_file().get_basename()
		var bajo := nombre.to_lower()
		var tipo := ""
		for w in CAJONES:
			if w in bajo:
				tipo = "cajon"
		for w in PUERTAS:
			if w in bajo and tipo == "":
				tipo = "puerta"
		for w in TAPAS:
			if w in bajo and tipo == "" and not "tree" in bajo:
				tipo = "tapa"
		var ruido := ""
		for w in RUIDOSOS:
			if w in bajo:
				ruido = RUIDOSOS[w]
		if tipo == "" and ruido == "":
			continue
		var tam: Vector3 = m._prop_size(nombre) * n.scale.x
		if tipo != "" and (tam.y < 0.35 or tam.y > 2.6):
			continue
		lista.append({"nodo": n, "pos": n.global_position, "tam": tam, "tipo": tipo, "ruido": ruido, "hecho": false, "botin": ""})
	# reparte el botín: un cuarto de los muebles tiene algo
	var con_cajon := lista.filter(func(x): return x.tipo != "")
	var botin := ["pila", "pila", "pila", "bengala", "bengala", "tablon", "tablon", "pila", "bengala", "nota"]
	for i in range(con_cajon.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t0 = con_cajon[i]
		con_cajon[i] = con_cajon[j]
		con_cajon[j] = t0
	for i in mini(botin.size(), con_cajon.size()):
		con_cajon[i].botin = botin[i]
	print("ZAREK registro: %d muebles para registrar, %d con ruido" % [con_cajon.size(), lista.size() - con_cajon.size()])
	return lista

static func cerca(lista: Array, p: Vector3, mira: Vector3) -> Dictionary:
	var mejor := {}
	var bd := 1.7
	for x in lista:
		var q: Vector3 = x.pos
		if absf(q.y - p.y) > 1.3:
			continue
		var d := Vector2(q.x - p.x, q.z - p.z).length() - maxf(x.tam.x, x.tam.z) * 0.4
		if d > bd:
			continue
		var hacia := Vector3(q.x - p.x, 0, q.z - p.z).normalized()
		if hacia.dot(Vector3(mira.x, 0, mira.z).normalized()) < 0.45:
			continue
		bd = d
		mejor = x
	return mejor

## Animación con las piezas DE VERDAD del modelo: los muebles buenos traen sus cajones, puertas y tapas por separado
## (Poly Haven: «…_drawer_01», «…_door1», «…_lid»), y se abre la que queda más cerca de los ojos. Antes se
## inventaban piezas nuevas (una caja, una tabla) pegadas al mueble según su tamaño, y en muchos modelos salían
## flotando encima o al lado (lo vio el usuario en un cofre). Si el modelo es de una sola pieza, el mueble solo se
## sacude un poco al rebuscar. Devuelve lo que se ha movido: "cajon", "puerta", "tapa" o "nada".
static func abrir(m: ZarekMansion, x: Dictionary, ojos := Vector3.ZERO) -> String:
	x.hecho = true
	var n: Node3D = x.nodo
	if not is_instance_valid(n):
		return "nada"
	var base := n.scene_file_path.get_file().get_basename().to_lower()
	var mejor: MeshInstance3D = null
	var mejor_tipo := ""
	var bd := INF
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null or mi.has_meta("abierto"):
			continue
		var nombre := String(mi.name).to_lower()
		if nombre.begins_with(base):
			nombre = nombre.substr(base.length())
		var tipo := ""
		if "drawer" in nombre:
			tipo = "cajon"
		elif "door" in nombre and not "doors" in nombre:
			tipo = "puerta"
		elif "lid" in nombre:
			tipo = "tapa"
		if tipo == "":
			continue
		var ab := mi.mesh.get_aabb()
		# una «puerta» que va hacia dentro y es honda es en realidad un cajón (la cómoda gótica)
		if tipo == "puerta" and ab.size.z > 0.25 and ab.size.z > ab.size.x * 0.35:
			tipo = "cajon"
		var cen := mi.global_transform * ab.get_center()
		var d := cen.distance_to(ojos) if ojos != Vector3.ZERO else randf()
		if d < bd:
			bd = d
			mejor = mi
			mejor_tipo = tipo
	if mejor == null:
		_sacudir(m, n)
		return "nada"
	mejor.set_meta("abierto", true)
	var ab2 := mejor.mesh.get_aabb()
	var padre := mejor.get_parent() as Node3D
	var tw := m.create_tween()
	match mejor_tipo:
		"cajon":
			# sale hacia delante (+z del modelo) algo más de la mitad de su fondo
			var fondo := clampf(ab2.size.z * 0.55, 0.12, 0.35)
			var hacia := (mejor.transform.basis * Vector3(0, 0, 1))
			hacia.y = 0.0
			if hacia.length() < 0.01 or hacia.normalized().z < 0.3:
				hacia = Vector3(0, 0, 1)
			tw.tween_property(mejor, "position", mejor.position + hacia.normalized() * fondo, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		"puerta":
			# la bisagra: el borde donde está el origen de la pieza (así vienen los modelos) o, si no, el de fuera
			var izq := Vector3(ab2.position.x, ab2.get_center().y, ab2.end.z)
			var der := Vector3(ab2.end.x, ab2.get_center().y, ab2.end.z)
			var bis_local := izq
			var libre_local := der
			if absf(ab2.end.x) < 0.06 and absf(ab2.position.x) >= 0.06:
				bis_local = der
				libre_local = izq
			elif not (absf(ab2.position.x) < 0.06):
				var p_i := mejor.transform * izq
				var p_d := mejor.transform * der
				if absf(p_d.x) > absf(p_i.x):
					bis_local = der
					libre_local = izq
			var piv := _pivote(mejor, padre, mejor.transform * bis_local)
			var v := (mejor.transform * libre_local) - (mejor.transform * bis_local)
			var ang := -signf(v.x) * 1.45 if absf(v.x) > 0.001 else 1.45
			tw.tween_property(piv, "rotation:y", ang, 0.75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"tapa":
			# la bisagra va atrás y abajo de la tapa; se levanta hacia atrás
			var piv := _pivote(mejor, padre, mejor.transform * Vector3(ab2.get_center().x, ab2.position.y, ab2.position.z))
			tw.tween_property(piv, "rotation:x", -1.25, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return mejor_tipo

## Mete la pieza en un nodo nuevo colocado en la bisagra (sin moverla) para poder girarla alrededor de ella.
static func _pivote(pieza: Node3D, padre: Node3D, bisagra: Vector3) -> Node3D:
	var piv := Node3D.new()
	padre.add_child(piv)
	piv.position = bisagra
	pieza.reparent(piv, true)
	return piv

## Un mueble de una sola pieza: se mueve un poco, como cuando se rebusca dentro, y vuelve a su sitio exacto.
static func _sacudir(m: ZarekMansion, n: Node3D) -> void:
	var t0 := n.transform
	var tw := m.create_tween()
	for k in 4:
		var t := t0
		t = t.rotated_local(Vector3(0, 0, 1), (0.012 if k % 2 == 0 else -0.012) * (1.0 - k * 0.2))
		t.origin += t0.basis.z.normalized() * 0.006 * (1.0 - k * 0.2)
		tw.tween_property(n, "transform", t, 0.08)
	tw.tween_property(n, "transform", t0, 0.1)
