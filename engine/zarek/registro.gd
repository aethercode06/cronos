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
static func abrir(m: Node3D, x: Dictionary, ojos := Vector3.ZERO) -> String:
	x.hecho = true
	var n: Node3D = x.nodo
	if not is_instance_valid(n):
		return "nada"
	# un mueble tapado con una sábana: primero se quita la sábana (cae arrugada al suelo hacia quien la quita) y luego
	# se abre (antes el cajón salía atravesando la tela)
	var espera := 0.0
	var tela := sabana_de(n)
	if tela:
		_quitar_sabana(m, n, tela, ojos)
		espera = 0.5
	var base := n.scene_file_path.get_file().get_basename().to_lower()
	var mejor: MeshInstance3D = null
	var mejor_tipo := ""
	var bd := INF
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null or mi.has_meta("abierto") or (tela and tela.is_ancestor_of(mi)):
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
		var cen := mi.global_transform * ab.get_center()
		var d := cen.distance_to(ojos) if ojos != Vector3.ZERO else randf()
		if d < bd:
			bd = d
			mejor = mi
			mejor_tipo = tipo
	if mejor == null:
		if tela == null:
			_sacudir(m, n)
		return "nada"
	mejor.set_meta("abierto", true)
	var padre := mejor.get_parent() as Node3D
	# todo se calcula en el mundo con el frente de verdad del mueble (algunos modelos traen la pieza girada o con
	# otro eje hacia delante: antes una puerta podía girar hacia dentro del mueble)
	var fr := _frente(m, n, mejor, tela, ojos)
	var F: Vector3 = fr[0]
	var centro_mueble: Vector3 = fr[1]
	var U := Vector3.UP
	var L := U.cross(F).normalized()
	var f0 := INF
	var f1 := -INF
	var l0 := INF
	var l1 := -INF
	var u0 := INF
	var u1 := -INF
	var suma := Vector3.ZERO
	var ab2 := mejor.mesh.get_aabb()
	for i in 8:
		var e := mejor.global_transform * ab2.get_endpoint(i)
		suma += e
		f0 = minf(f0, e.dot(F))
		f1 = maxf(f1, e.dot(F))
		l0 = minf(l0, e.dot(L))
		l1 = maxf(l1, e.dot(L))
		u0 = minf(u0, e.dot(U))
		u1 = maxf(u1, e.dot(U))
	var cen := suma / 8.0
	# una «puerta» honda hacia dentro es en realidad un cajón (la cómoda gótica)
	if mejor_tipo == "puerta" and f1 - f0 > 0.25 and f1 - f0 > (l1 - l0) * 0.35:
		mejor_tipo = "cajon"
	var inv := padre.global_transform.affine_inverse()
	var invb := padre.global_basis.inverse()
	# un punto con coordenadas (frente, lado, alto) medidas en el mundo
	var punto := func(fv: float, lv: float, uv: float) -> Vector3:
		return cen + F * (fv - cen.dot(F)) + L * (lv - cen.dot(L)) + U * (uv - cen.dot(U))
	var tw := m.create_tween()
	if espera > 0.0:
		tw.tween_interval(espera)
	match mejor_tipo:
		"cajon":
			# sale hacia delante algo más de la mitad de su fondo
			var fondo := clampf((f1 - f0) * 0.55, 0.12, 0.35)
			var desp: Vector3 = invb * (F * fondo)
			tw.tween_property(mejor, "position", mejor.position + desp, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		"puerta":
			# la bisagra: el borde del frente donde está el origen de la pieza (así vienen muchos modelos) o, si no,
			# el más alejado del centro del mueble (en un armario de dos puertas, las bisagras van por fuera)
			var um := (u0 + u1) * 0.5
			var a: Vector3 = punto.call(f1, l0, um)
			var b2: Vector3 = punto.call(f1, l1, um)
			var bis := a
			var libre := b2
			var ol := mejor.global_position.dot(L)
			if absf(ol - l1) < 0.06 and absf(ol - l0) >= 0.06:
				bis = b2
				libre = a
			elif not absf(ol - l0) < 0.06:
				var cl := centro_mueble.dot(L)
				if absf(l1 - cl) > absf(l0 - cl):
					bis = b2
					libre = a
			var v := libre - bis
			var ang := 1.45 if U.cross(v).dot(F) > 0.0 else -1.45
			var piv := _pivote(mejor, padre, inv * bis)
			var eje: Vector3 = (invb * U).normalized()
			tw.tween_method(func(t: float): piv.basis = Basis(eje, ang * t), 0.0, 1.0, 0.75).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		"tapa":
			# la bisagra va atrás y abajo de la tapa; se levanta hacia atrás
			var lm := (l0 + l1) * 0.5
			var bis: Vector3 = punto.call(f0, lm, u0)
			var delante: Vector3 = punto.call(f1, lm, u0)
			var A := L
			if A.cross(delante - bis).dot(U) < 0.0:
				A = -A
			var piv := _pivote(mejor, padre, inv * bis)
			var eje: Vector3 = (invb * A).normalized()
			tw.tween_method(func(t: float): piv.basis = Basis(eje, 1.25 * t), 0.0, 1.0, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return mejor_tipo

## El frente del mueble en el mundo (horizontal) y su centro: de los cuatro lados del modelo, aquel al que la pieza
## llega más (las puertas y los cajones están en el frente), que no esté contra una pared y, a igualdad, el que
## mira hacia quien lo abre.
static func _frente(m: Node3D, n: Node3D, pieza: MeshInstance3D, tela: Node3D, ojos: Vector3) -> Array:
	var inv := n.global_transform.affine_inverse()
	var fur := AABB()
	var primero := true
	# (también lo usa Greywood, que no tiene sombras de contacto)
	var sombra_mat = m.get("_sombra_mat")
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null or (tela and tela.is_ancestor_of(mi)) or (sombra_mat != null and mi.material_override == sombra_mat):
			continue
		var bb := (inv * mi.global_transform) * mi.mesh.get_aabb()
		fur = bb if primero else fur.merge(bb)
		primero = false
	var par := (inv * pieza.global_transform) * pieza.mesh.get_aabb()
	var c := fur.get_center()
	var al_ojo := Vector3(0, 0, 1)
	if ojos != Vector3.ZERO:
		var ol := inv * ojos
		al_ojo = Vector3(ol.x - c.x, 0, ol.z - c.z)
		al_ojo = al_ojo.normalized() if al_ojo.length() > 0.01 else Vector3(0, 0, 1)
	var space := m.get_world_3d().direct_space_state
	var mejor := Vector3(0, 0, 1)
	var mejor_p := INF
	for d: Vector3 in [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
		var hueco := 0.0
		var borde := Vector3.ZERO
		if d.z > 0.5:
			hueco = fur.end.z - par.end.z
			borde = Vector3(c.x, c.y, fur.end.z)
		elif d.z < -0.5:
			hueco = par.position.z - fur.position.z
			borde = Vector3(c.x, c.y, fur.position.z)
		elif d.x > 0.5:
			hueco = fur.end.x - par.end.x
			borde = Vector3(fur.end.x, c.y, c.z)
		else:
			hueco = par.position.x - fur.position.x
			borde = Vector3(fur.position.x, c.y, c.z)
		var pts := hueco - 0.08 * d.dot(al_ojo)
		var dw := (n.global_basis * d).normalized()
		var bw := n.global_transform * borde
		var q := PhysicsRayQueryParameters3D.create(bw + dw * 0.03, bw + dw * 0.18, 1)
		if not space.intersect_ray(q).is_empty():
			pts += 10.0   # contra una pared: ese lado es la trasera
		if pts < mejor_p:
			mejor_p = pts
			mejor = d
	var fw := n.global_basis * mejor
	fw.y = 0.0
	return [fw.normalized() if fw.length() > 0.001 else Vector3(0, 0, 1), n.global_transform * c]

## La sábana que tapa un mueble (ZarekAbandono._sabana la pone como hija del modelo), o null.
static func sabana_de(n: Node3D) -> Node3D:
	if not is_instance_valid(n):
		return null
	for c in n.find_children("*", "Node3D", true, false):
		if (c as Node3D).scene_file_path.begins_with("res://zarek/sabanas/") and (c as Node3D).visible:
			return c as Node3D
	return null

## Quita la sábana: se levanta un poco, cae hacia quien la quita y se queda arrugada en el suelo (la tela aplastada
## sobre su propio origen, que está en el suelo del mueble).
static func _quitar_sabana(m: Node3D, n: Node3D, tela: Node3D, ojos: Vector3) -> void:
	var hacia := (ojos - n.global_position) if ojos != Vector3.ZERO else n.global_basis.z
	hacia.y = 0.0
	hacia = hacia.normalized() if hacia.length() > 0.01 else Vector3(0, 0, 1)
	var g0 := tela.global_transform
	var arriba := g0.translated(Vector3(0, 0.12, 0) + hacia * 0.1)
	var abajo := Transform3D(g0.basis.scaled(Vector3(1.0, 0.1, 1.0)), g0.origin + hacia * 0.55 + Vector3(0, 0.012, 0))
	var tw := m.create_tween()
	tw.tween_method(func(t: float): tela.global_transform = g0.interpolate_with(arriba, t), 0.0, 1.0, 0.18).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(t: float): tela.global_transform = arriba.interpolate_with(abajo, t), 0.0, 1.0, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tela.set_meta("quitada", true)

## Mete la pieza en un nodo nuevo colocado en la bisagra (sin moverla) para poder girarla alrededor de ella.
static func _pivote(pieza: Node3D, padre: Node3D, bisagra: Vector3) -> Node3D:
	var piv := Node3D.new()
	padre.add_child(piv)
	piv.position = bisagra
	pieza.reparent(piv, true)
	return piv

## Un mueble de una sola pieza: se mueve un poco, como cuando se rebusca dentro, y vuelve a su sitio exacto.
static func _sacudir(m: Node3D, n: Node3D) -> void:
	var t0 := n.transform
	var tw := m.create_tween()
	for k in 4:
		var t := t0
		t = t.rotated_local(Vector3(0, 0, 1), (0.012 if k % 2 == 0 else -0.012) * (1.0 - k * 0.2))
		t.origin += t0.basis.z.normalized() * 0.006 * (1.0 - k * 0.2)
		tw.tween_property(n, "transform", t, 0.08)
	tw.tween_property(n, "transform", t0, 0.1)
