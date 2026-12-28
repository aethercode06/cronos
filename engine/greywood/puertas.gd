extends Node3D
class_name GwPuertas
## Puertas de verdad en GREYWOOD: hojas de modelo real (las mismas tres de Zarek: cuarterones, arco y podrida)
## puestas en cada hueco del plano (greywood/puertas.json, hecho por tools/greywood/puertas.py), con su choque, que
## se abren hacia el lado contrario de quien abre y se cierran. Algunas están cerradas con llave o candado, otras
## solo se abren desde un lado (la estantería giratoria de la oficina, la trampilla del almacén) y la del sello
## necesita el procedimiento. Las estanterías de los pasadizos son modelos de estantería que giran.

const HOJAS := {
	"cuarterones": {"ruta": "res://zarek/objetos/p_cuarterones.glb", "espejo": true},
	"arco": {"ruta": "res://zarek/objetos/p_arco.glb", "espejo": false},
	"podrida": {"ruta": "res://zarek/objetos/p_podrida.glb", "espejo": false},
}
const ESTANTERIA := "res://zarek/muebles/wooden_bookshelf_worn.glb"
const CANDADO := "res://zarek/objetos/candado_viejo.glb"
const ABIERTA := 1.5
const GROSOR := 0.065

## Lo que cierra cada puerta (id = planta:x:z del plano).
##   llave: lo que hace falta llevar · desde: solo se abre desde esa sala · marca: hace falta haber hecho algo
##   texto: lo que se dice al intentarlo sin poder
const CERROJOS := {
	"0:-10:2": {"forzar": true, "texto": "Cerrada con llave. En la placa pone «Despacho»."},
	"0:-10:-3": {"desde": "Oficina del padre", "texto": "Una estantería llena de libros. No se mueve desde este lado."},
	"1:-4:-5.5": {"forzar": true, "candado": true, "texto": "Un candado nuevo en una puerta vieja. Alguien no quiere que se entre."},
	"2:8:4": {"forzar": true, "texto": "Cerrada con llave. Por debajo de la puerta sale un olor agrio."},
	"-1:4.5:1": {"marca": "corriente", "texto": "Una puerta de hierro remachada, con un cerrojo eléctrico. Sin corriente no abre."},
	"1:8:2": {"forzar": true, "candado": true, "texto": "Reforzada con chapa y cerrada con candado. Por la rendija sale luz de vela."},
	"-1:-13:-6": {"desde": "Almacén", "texto": "Una trampilla de madera cerrada por dentro."},
	"-1:-0.5:-9": {"desde": "Pasadizo oculto", "texto": "Una estantería pesada. Detrás corre el aire, pero no sé cómo moverla."},
	"-2:-0.5:-30": {"marca": "sello", "texto": "Una losa de hierro. Está echada por dentro."},
}

var juego: Node
var puertas: Array = []      # cada una: el dato del json + "nodos" (una entrada por hoja) + estado
var _escenas := {}
var _mats := {}
var _rng := RandomNumberGenerator.new()

func construir(datos: Dictionary, j: Node) -> void:
	juego = j
	_rng.seed = 7171
	var i := 0
	for p in datos.get("puertas", []):
		var d: Dictionary = p
		d["abierta"] = false
		d["cerrojo"] = CERROJOS.get(String(d["id"]), {})
		d["nodos"] = []
		var k := String(d["k"])
		var lv := String(d["lv"])
		var tipo := "podrida" if (lv in ["-1", "-2"] or k == "blindada") else ("arco" if i % 3 == 1 else "cuarterones")
		if k == "principal":
			tipo = "cuarterones"
		for h in d["hojas"]:
			d["nodos"].append(_hoja(d, h, tipo))
		if d["cerrojo"].get("candado", false):
			_candado(d)
		# las puertas normales: unas cerradas, otras entornadas (así es como queda una casa vacía)
		if d["cerrojo"].is_empty() and k == "puerta":
			var r := _rng.randf()
			if r < 0.35:
				_poner(d, 0.45 * (1.0 if _rng.randf() < 0.5 else -1.0))
			elif r < 0.55:
				_poner(d, ABIERTA * (1.0 if _rng.randf() < 0.5 else -1.0))
				d["abierta"] = true
		puertas.append(d)
		i += 1

## Una hoja: un nodo en la bisagra (gira) con el modelo y su choque.
func _hoja(d: Dictionary, h: Dictionary, tipo: String) -> Dictionary:
	var piv := Node3D.new()
	var dir := Vector3(float(h["dir"][0]), 0.0, float(h["dir"][1]))
	var base := Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
	piv.position = Vector3(float(h["piv"][0]), float(d["y0"]), float(h["piv"][1]))
	piv.basis = base
	add_child(piv)
	var ancho := float(h["ancho"])
	var alto := float(d["alto"])
	var secreta := String(d["k"]) == "secreta"
	var cuerpo := AnimatableBody3D.new()
	cuerpo.sync_to_physics = false
	# también tapa el sonido (cerrada se oye apagado lo de detrás; abierta, por el hueco)
	cuerpo.collision_layer = 1 | GwOido.CAPA
	piv.add_child(cuerpo)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	var gro := 0.42 if secreta else (0.11 if String(d["k"]) == "blindada" else GROSOR)
	bx.size = Vector3(ancho - 0.03, alto - 0.02, gro)
	cs.shape = bx
	cs.position = Vector3(ancho * 0.5, alto * 0.5, 0.0)
	cuerpo.add_child(cs)
	if secreta:
		_estanteria(cuerpo, ancho, alto, d)
	else:
		_modelo(cuerpo, tipo, ancho, alto, gro, d)
	if not secreta and String(d["k"]) != "blindada" and not d.has("pomos"):
		_pomo(d, cuerpo, ancho, gro)
	return {"piv": piv, "base": base, "ang": 0.0, "dir": dir, "ancho": ancho}

## El escudo con su pomo y su bocallave (kit de Blender). d["pomos"] = por cada cara, [el pomo, el ojo de la cerradura] para la mano de Evan.
func _pomo(d: Dictionary, hoja: Node3D, ancho: float, gro: float) -> void:
	if _malla_escudo.is_empty():
		_parte_escudo()
	var e := Node3D.new()
	hoja.add_child(e)
	e.scale = Vector3(1, 1, 0.80 * gro / GROSOR)
	e.position = Vector3(ancho - 0.085, 1.07, 0)
	for i in 2:
		var m := MeshInstance3D.new()
		m.mesh = _malla_escudo[i]
		m.visibility_range_end = 9.0
		e.add_child(m)
		if i == 1:                   # los dos pomos van en el mismo eje y giran juntos
			m.position = POMO
			d["pomo_n"] = m
	var r := []
	for lado in [1.0, -1.0]:
		var par := []
		for q in [Vector3(0, -0.10, lado * 0.082), Vector3(0, 0.055, lado * 0.040)]:
			var n := Node3D.new()
			hoja.add_child(n)
			n.position = e.position + q
			par.append(n)
		r.append(par)
	d["pomos"] = r

## El modelo del escudo viene de una pieza: se separa el pomo (lo que sobresale de la chapa) para que gire.
const POMO := Vector3(0, -0.10, 0)
var _malla_escudo: Array = []
func _parte_escudo() -> void:
	var e: Node3D = (load("res://zarek/kit/escudo_pomo.glb") as PackedScene).instantiate()
	var fijo := ArrayMesh.new()
	var gira := ArrayMesh.new()
	for m: MeshInstance3D in e.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var negro := m.mesh.surface_get_material(i) != null and m.mesh.surface_get_material(i).resource_name.contains("negro")
			var mt := StandardMaterial3D.new()
			mt.albedo_color = Color(0.01, 0.01, 0.01) if negro else Color(0.24, 0.19, 0.115)
			mt.metallic = 0.0 if negro else 0.8
			mt.roughness = 0.42
			var ar := m.mesh.surface_get_arrays(i)
			var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
			var ns: PackedVector3Array = ar[Mesh.ARRAY_NORMAL]
			var ix: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
			var st := [SurfaceTool.new(), SurfaceTool.new()]
			var n := [0, 0]
			for q in 2:
				(st[q] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
			for t in ix.size() / 3:
				var c := (vs[ix[t * 3]] + vs[ix[t * 3 + 1]] + vs[ix[t * 3 + 2]]) / 3.0
				var es := 1 if absf(c.z) > 0.046 and Vector2(c.x, c.y - POMO.y).length() < 0.04 and not negro else 0
				n[es] += 1
				for j in 3:
					(st[es] as SurfaceTool).set_normal(ns[ix[t * 3 + j]])
					(st[es] as SurfaceTool).add_vertex(vs[ix[t * 3 + j]] - (POMO if es == 1 else Vector3.ZERO))
			for q in 2:
				if n[q] > 0:
					(st[q] as SurfaceTool).commit(gira if q == 1 else fijo)
					var k: ArrayMesh = gira if q == 1 else fijo
					k.surface_set_material(k.get_surface_count() - 1, mt)
	e.free()
	_malla_escudo = [fijo, gira]

## El pomo se mueve de verdad. «gira»: lo abre alguien; «prueba»: está cerrada y lo zarandean; «lento»: al otro lado, muy despacio.
func pomo(d: Dictionary, modo := "gira", vel := 1.0) -> void:
	if not d.has("pomo_n"):
		return
	var n: Node3D = d["pomo_n"]
	if d.has("tw_pomo") and (d["tw_pomo"] as Tween).is_valid():
		(d["tw_pomo"] as Tween).kill()
	var tw := create_tween()
	d["tw_pomo"] = tw
	var pasos: Array = {
		"gira": [[-0.66, 0.22], [-0.66, 0.30], [0.0, 0.24]],
		"prueba": [[-0.45, 0.12], [-0.42, 0.08], [-0.47, 0.08], [-0.07, 0.08], [-0.49, 0.10], [-0.49, 0.22], [0.0, 0.14]],
		"lento": [[-0.12, 0.5], [-0.10, 0.35], [-0.68, 1.3], [-0.68, 0.7], [0.0, 0.16]],
	}.get(modo, [])
	for q in pasos:
		tw.tween_property(n, "rotation:z", float(q[0]), float(q[1]) / vel).set_trans(Tween.TRANS_SINE)

## La hoja tiembla en su marco (un golpe, alguien que empuja) y de arriba cae polvo.
func tiembla(d: Dictionary, k := 1.0, polvo := true) -> void:
	for h in d["nodos"]:
		if h.has("tw") and (h["tw"] as Tween).is_valid():
			return
		var piv: Node3D = h["piv"]
		var base := Basis(Vector3.UP, float(h["ang"])) * (h["base"] as Basis)
		var tw := create_tween()
		h["tw"] = tw
		var de := 0.0
		for a in [0.034, -0.022, 0.017, -0.010, 0.006, 0.0]:
			tw.tween_method(func(x: float): piv.basis = Basis(Vector3.UP, x) * base, de, float(a) * k, 0.045)
			de = float(a) * k
	if polvo and k > 0.5:
		_polvo(d, k)
	if d.has("pomo_n") and k > 0.5:
		var n: Node3D = d["pomo_n"]
		var tp := create_tween()
		for a in [0.10, -0.08, 0.05, 0.0]:
			tp.tween_property(n, "rotation:z", float(a) * k, 0.05)

var _polvos: Array = []
func _polvo(d: Dictionary, k: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := CPUParticles3D.new()
	add_child(p)
	var u := Vector3(float(d["u"][0]), 0, float(d["u"][1])).normalized()
	p.global_transform = Transform3D(Basis(u, Vector3.UP, u.cross(Vector3.UP)), centro(d) + Vector3(0, float(d["alto"]) - 1.12, 0))
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.5, 0.01, 0.06)
	p.one_shot = true
	p.explosiveness = 0.8
	p.amount = int(26 * k)
	p.lifetime = 1.6
	p.direction = Vector3(0, -1, 0)
	p.spread = 25.0
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.5
	p.gravity = Vector3(0, -1.9, 0)
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.3
	var qm := QuadMesh.new()
	qm.size = Vector2.ONE * 0.011
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.36, 0.33, 0.28)
	m.roughness = 1.0
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.material = m
	p.mesh = qm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = true
	get_tree().create_timer(2.4, false).timeout.connect(p.queue_free)

## No cede: la mano de Evan va al pomo, lo prueba y la hoja se mueve en su marco.
func _no_cede(d: Dictionary, db := -5.0, tono := 1.0) -> void:
	var t := 0.0
	if juego.get("evan") != null:
		t = juego.evan.mano.prueba(d)
	var c := centro(d)
	if juego.get("partida") != null:
		juego.partida.nota("no_cede", t)
	if t <= 0.0:
		ZarekSonido.en(self, "pomo_cerrado", c, db, 10.0, tono)
		pomo(d, "prueba")
		return
	get_tree().create_timer(t, false).timeout.connect(func():
		ZarekSonido.en(self, "pomo_cerrado", c, db, 10.0, tono)
		pomo(d, "prueba"))
	for q in [0.42, 0.60]:
		get_tree().create_timer(t + q, false).timeout.connect(func():
			if not d["abierta"]:
				tiembla(d, 0.35, false))

func _modelo(padre: Node3D, tipo: String, ancho: float, alto: float, gro: float, d: Dictionary) -> void:
	var info: Dictionary = HOJAS[tipo]
	if not _escenas.has(tipo):
		_escenas[tipo] = load(info.ruta)
	var n: Node3D = (_escenas[tipo] as PackedScene).instantiate()
	var caja := _caja(n)
	padre.add_child(n)
	var quiero := Vector3(ancho - 0.03, alto - 0.02, gro)
	var esc := quiero / caja.size
	if info.espejo:
		esc.x = -esc.x
	n.scale = esc
	n.position = Vector3(-caja.position.x * esc.x + (quiero.x if info.espejo else 0.0) + 0.015, -caja.position.y * esc.y, -(caja.position.z + caja.size.z * 0.5) * esc.z)
	var blind := String(d["k"]) == "blindada"
	var tinte := Color(0.42, 0.43, 0.46) if blind else (Color(0.62, 0.6, 0.58) if String(d["lv"]) in ["-1", "-2"] else Color(0.72, 0.7, 0.68))
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		# de lejos no se ve (en el teléfono, menos llamadas de dibujo)
		# (las de fuera, siempre: a más de 16 m desaparecía la puerta y se veía la casa por dentro)
		m3.visibility_range_end = 0.0 if bool(d.get("exterior", false)) else (28.0 if ZarekJuego.movil() else 34.0)
		m3.visibility_range_end_margin = 1.0
		for s in m3.mesh.get_surface_count():
			var clave := "%s_%s_%d" % [tipo, str(tinte), s]
			if not _mats.has(clave):
				var b := m3.mesh.surface_get_material(s) as StandardMaterial3D
				var mt: StandardMaterial3D = b.duplicate() if b else StandardMaterial3D.new()
				mt.albedo_color = tinte
				mt.cull_mode = BaseMaterial3D.CULL_DISABLED
				mt.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
				if blind:
					mt.metallic = 0.55
					mt.roughness = 0.62
				_mats[clave] = mt
			m3.set_surface_override_material(s, _mats[clave])

## La estantería que gira: un mueble lleno de libros que tapa el hueco (con su espalda contra el paso).
func _estanteria(padre: Node3D, ancho: float, alto: float, d: Dictionary) -> void:
	if not _escenas.has("estanteria"):
		_escenas["estanteria"] = load(ESTANTERIA)
	var n: Node3D = (_escenas["estanteria"] as PackedScene).instantiate()
	var caja := _caja(n)
	padre.add_child(n)
	var quiero := Vector3(ancho - 0.04, minf(alto, 2.2), 0.4)
	var esc := quiero / caja.size
	n.scale = esc
	n.position = Vector3(-caja.position.x * esc.x + 0.02, -caja.position.y * esc.y, -(caja.position.z + caja.size.z * 0.5) * esc.z)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visibility_range_end = 28.0 if ZarekJuego.movil() else 34.0

func _candado(d: Dictionary) -> void:
	if not ResourceLoader.exists(CANDADO):
		return
	var h: Dictionary = d["nodos"][0]
	var n: Node3D = (load(CANDADO) as PackedScene).instantiate()
	var caja := _caja(n)
	var k := 0.12 / maxf(0.01, caja.size.y)
	n.scale = Vector3.ONE * k
	# del lado del pasillo (el de -n en el plano para las puertas que dan al pasillo)
	var lado := 1.0
	var nn := Vector3(float(d["n"][0]), 0.0, float(d["n"][1]))
	var z_local := (h["base"] as Basis).z.dot(nn)
	if String(d["lado_n"]).begins_with("Pasillo"):
		lado = 1.0 if z_local > 0.0 else -1.0
	else:
		lado = -1.0 if z_local > 0.0 else 1.0
	n.position = Vector3(float(h["ancho"]) - 0.12, 1.05, lado * 0.06) - caja.get_center() * k
	(h["piv"] as Node3D).get_child(0).add_child(n)
	d["candado_n"] = n

static func _caja(n: Node3D) -> AABB:
	var caja := AABB()
	var pri := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		var t := Transform3D.IDENTITY
		var x: Node = m3
		while x != n and x != null:
			t = (x as Node3D).transform * t
			x = x.get_parent()
		var b := t * m3.get_aabb()
		caja = b if pri else caja.merge(b)
		pri = false
	return caja

func _poner(d: Dictionary, ang: float) -> void:
	for h in d["nodos"]:
		var s := 1.0 if (h["dir"] as Vector3).dot(Vector3(float(d["u"][0]), 0, float(d["u"][1]))) > 0.0 else -1.0
		# las dos hojas de una puerta doble se abren hacia el mismo lado
		h["ang"] = ang * s
		(h["piv"] as Node3D).basis = Basis(Vector3.UP, ang * s) * (h["base"] as Basis)

func centro(d: Dictionary) -> Vector3:
	return Vector3(float(d["m"][0]), float(d["y0"]) + 1.1, float(d["m"][1]))

## La puerta que hay delante a mano.
func buscar(cam: Camera3D) -> Dictionary:
	var o := cam.global_position
	var f := -cam.global_transform.basis.z
	var mejor := {}
	var bs := 99.0
	for d in puertas:
		var c := centro(d)
		if absf(c.y - o.y) > 1.8:
			continue
		var v := c - o
		var dist := Vector2(v.x, v.z).length()
		if dist > 2.0 or dist < 0.05:
			continue
		var co := f.dot(v.normalized())
		if co < 0.55:
			continue
		var s := dist * (1.0 + (1.0 - co) * 3.0)
		if s < bs:
			bs = s
			mejor = {"k": "puerta", "d": d, "s": s}
	return mejor

func texto(obj: Dictionary) -> String:
	var d: Dictionary = obj["d"]
	if String(d["k"]) == "secreta":
		return "CERRAR" if d["abierta"] else "EMPUJAR"
	return "CERRAR" if d["abierta"] else "ABRIR"

func sala_jugador(d: Dictionary, p: Vector3) -> String:
	var n := Vector2(float(d["n"][0]), float(d["n"][1]))
	var v := Vector2(p.x - float(d["m"][0]), p.z - float(d["m"][1]))
	return String(d["lado_n"] if v.dot(n) > 0.0 else d["lado_menos_n"])

func usar(obj: Dictionary, quien: Vector3) -> void:
	var d: Dictionary = obj["d"]
	if d.get("sellada", false):
		_no_cede(d, -4.0, 0.6)
		juego.aviso("La losa no se mueve. No va a dejarme salir.")
		return
	if d.get("cadena", false):
		ZarekSonido.en(self, "cadenas", centro(d), -2.0, 14.0, 1.0)
		if quien != Vector3.INF:
			juego.aviso("La cadena no da más que una rendija.")
		return
	if d.get("suya", false) and not d["abierta"] and not d.get("libre", false) and not sala_jugador(d, quien) in ["Taller de Damian", "Habitación cerrada de la torre"]:
		if d.has("llave_de") and juego.historia.tiene(String(d["llave_de"])):
			d["libre"] = true
			ZarekSonido.en(self, "llaves", centro(d), -6.0, 10.0)
		else:
			_no_cede(d)
			juego.aviso(String(d.get("por", "Cerrada con llave. El hombre lleva un manojo colgado del cinto.")))
			if juego.get("partida") != null:
				juego.partida.relato.puerta_cerrada(String(d["id"]))
			return
	if d.get("atrancada", false):
		_no_cede(d, -2.0, 0.7)
		juego.aviso(String(d.get("por", "No cede. Algo la sujeta desde el otro lado.")))
		return
	if d.has("bloqueo"):
		_no_cede(d, -4.0, 0.9)
		juego.aviso("Está bloqueada con un mueble.")
		return
	var con_llave := false
	if not d["abierta"]:
		var c: Dictionary = d["cerrojo"]
		if not c.is_empty() and not bool(d.get("libre", false)):
			var ok := true
			if c.has("desde") and sala_jugador(d, quien) != String(c["desde"]):
				ok = false
			if c.has("llave") and not juego.historia.tiene(String(c["llave"])):
				ok = false
			if c.has("marca") and not juego.historia.marcado(String(c["marca"])):
				ok = false
			if c.has("forzar") and quien != Vector3.INF:
				if juego.partida.relato.forzar(d, quien):
					return
				ok = false
			if not ok:
				_no_cede(d)
				juego.aviso(String(c.get("texto", "Está cerrada.")))
				return
			d["libre"] = true
			if juego.get("partida") != null:
				juego.partida.guardar()
			if c.has("llave"):
				con_llave = true
				ZarekSonido.en(self, "llaves", centro(d), -6.0, 10.0)
				juego.aviso("Abres con la %s." % String(c["llave"]))
				if d.has("candado_n"):
					_quitar_candado(d)
			elif String(d["k"]) == "secreta":
				juego.aviso("La estantería cede y gira sobre sí misma.")
	var espera := 0.0
	if juego.get("evan") != null:
		espera = juego.evan.mano.puerta(d, not d["abierta"], con_llave)
	abrir(d, not d["abierta"], quien, espera)
	if juego.get("partida") != null:
		juego.partida.nota("puerta", espera)
	if juego.get("damian") != null and quien != Vector3.INF:
		if d["abierta"]:
			d["evan"] = juego.damian.t_reloj
		else:
			d.erase("evan")
	# Damian oye las puertas
	if juego.get("damian") != null:
		var pl: AetherPlayerFP = juego.player
		var mudas: Array = get_meta("mudas", [])      # aceitadas (misiones.gd)
		juego.damian.oir(centro(d), 1.0 if String(d["lv"]) in mudas else (2.0 if pl.crouching else (10.0 if pl.running else 7.0)))

## `espera`: segundos hasta que la mano la mueve.
## `golpe`: de una patada: va de golpe, da en el tope y rebota.
## ¿Hay alguien en el hueco? Una puerta no se cierra a través de nadie.
func alguien_en(d: Dictionary) -> bool:
	var c := centro(d)
	var n := Vector3(float(d["n"][0]), 0.0, float(d["n"][1])).normalized()
	for q in [juego.get("damian"), juego.get("madre"), juego.player]:
		if q == null or not (q as Node3D).visible:
			continue
		var v: Vector3 = (q as Node3D).global_position - c
		if absf(v.y + 1.1) > 1.3:
			continue
		if absf(v.dot(n)) < 0.46 and absf(v.dot(n.cross(Vector3.UP))) < float(d["w"]) * 0.5 + 0.15:
			return true
	return false

func abrir(d: Dictionary, si: bool, quien := Vector3.INF, espera := 0.0, golpe := false, dura := 0.0) -> void:
	if not si and d["abierta"] and espera <= 0.0 and String(d["k"]) != "secreta" and alguien_en(d):
		if OS.has_feature("editor"):
			print("GW puerta %s: no se cierra, hay alguien en el hueco" % d["id"])
			if OS.get_environment("ATR_PUERTAS") != "":
				print_stack()
		return
	var ang := 0.0
	if si:
		# hacia el lado contrario de quien abre
		var n := Vector3(float(d["n"][0]), 0.0, float(d["n"][1]))
		var lado := 1.0
		if quien != Vector3.INF:
			lado = -1.0 if (quien - centro(d)).dot(n) > 0.0 else 1.0
		var h0: Dictionary = d["nodos"][0]
		# ¿hacia qué lado va la hoja al girar un ángulo positivo? (mira el punto medio de la hoja)
		var prueba := Basis(Vector3.UP, 0.5) * (h0["dir"] as Vector3)
		var s := 1.0 if prueba.dot(n) * lado > 0.0 else -1.0
		ang = ABIERTA * s
		if String(d["k"]) == "secreta":
			ang = 1.35 * s
	d["abierta"] = si
	var secreta := String(d["k"]) == "secreta"
	var blind := String(d["k"]) == "blindada"
	var suena := func(): ZarekSonido.en(self, ("tablon" if secreta else ("puerta_crujido" if si else "puerta_cerrar")), centro(d), -4.0 if blind else (-17.0 if quien != Vector3.INF and juego.player.crouching and juego.player.global_position.distance_to(quien) < 0.5 else -8.0), 14.0, 0.7 if blind or secreta else 1.0)
	if espera > 0.0:
		get_tree().create_timer(espera, false).timeout.connect(suena)
	else:
		suena.call()
	for h in d["nodos"]:
		var piv: Node3D = h["piv"]
		var ss := 1.0
		if d["nodos"].size() == 2 and h != d["nodos"][0]:
			# la otra hoja de la doble gira al revés para abrirse hacia el mismo lado
			ss = -1.0
		var base: Basis = h["base"]
		# desde donde esté de verdad (si la mecía una corriente, esa se para: antes seguía y la puerta que abrías
		# volvía a quedarse entornada delante del paso)
		var desde := float(h["ang"])
		if h.has("tw") and (h["tw"] as Tween).is_valid():
			(h["tw"] as Tween).kill()
			desde = wrapf(piv.basis.get_euler().y - base.get_euler().y, -PI, PI)
		var hasta := ang * ss
		h["ang"] = hasta
		var tw := create_tween()
		h["tw"] = tw
		if espera > 0.0:
			tw.tween_interval(espera)
		var pon := func(a: float): piv.basis = Basis(Vector3.UP, a) * base
		if golpe and si:
			var s2 := signf(hasta)
			tw.tween_method(pon, desde, hasta + 0.10 * s2, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_method(pon, hasta + 0.10 * s2, hasta - 0.30 * s2, 0.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_method(pon, hasta - 0.30 * s2, hasta, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			continue
		tw.tween_method(pon, desde, hasta, dura if dura > 0.0 else 1.3 if secreta else (0.9 if blind else 0.6)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	if golpe and si:
		_polvo(d, 1.3)

func _quitar_candado(d: Dictionary) -> void:
	var n: Node3D = d["candado_n"]
	d.erase("candado_n")
	var g := n.global_transform
	n.get_parent().remove_child(n)
	add_child(n)
	n.global_transform = g
	var tw := create_tween()
	tw.tween_property(n, "global_position", g.origin + Vector3(0, -1.0, 0) - g.basis.z * 0.2, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): ZarekSonido.en(self, "impacto_metal", n.global_position, -8.0, 10.0))

func por_id(id: String) -> Dictionary:
	for d in puertas:
		if String(d["id"]) == id:
			return d
	return {}

# ================================================================================================== para los que andan por la casa
## Damian y la madre no atraviesan las hojas abiertas (el mapa de caminos no las conoce). Si ir de `a` a `b` cruza una,
## da el rodeo por la punta: [punto al que ir, puerta que estorba ({} si no hay)].
func esquiva(a: Vector3, b: Vector2) -> Array:
	var a2 := Vector2(a.x, a.z)
	var fin := a2 + (b - a2).limit_length(1.5)
	for d in puertas:
		var c := centro(d)
		if absf(c.y - a.y - 1.1) > 1.2 or Vector2(c.x - a.x, c.z - a.z).length() > 2.6:
			continue
		for h in d["nodos"]:
			if absf(float(h["ang"])) < 0.3:
				continue
			var piv: Node3D = h["piv"]
			var p := Vector2(piv.global_position.x, piv.global_position.z)
			var u := _a_lo_largo(h)
			var punta := p + u * float(h["ancho"])
			if Geometry2D.segment_intersects_segment(a2, fin, p - u * 0.05, punta + u * 0.22) != null:
				return [punta + u * 0.42, d]
	return [b, {}]

## Cuánto hay que apartar a alguien (de radio `r`) para que no se meta en una hoja abierta.
func aparta(q: Vector3, r := 0.27) -> Vector3:
	var o := Vector2.ZERO
	var q2 := Vector2(q.x, q.z)
	for d in puertas:
		var c := centro(d)
		if absf(c.y - q.y - 1.1) > 1.2 or Vector2(c.x - q.x, c.z - q.z).length() > 2.0:
			continue
		for h in d["nodos"]:
			if absf(float(h["ang"])) < 0.3:
				continue
			var piv: Node3D = h["piv"]
			var p := Vector2(piv.global_position.x, piv.global_position.z)
			var k := Geometry2D.get_closest_point_to_segment(q2, p, p + _a_lo_largo(h) * float(h["ancho"]))
			var v := q2 - k
			if v.length() < r and v.length() > 0.001:
				o += v.normalized() * (r - v.length())
	return Vector3(o.x, 0, o.y)

func _a_lo_largo(h: Dictionary) -> Vector2:
	var piv: Node3D = h["piv"]
	var base: Basis = h["base"]
	var v: Vector3 = piv.global_basis * (base.inverse() * (h["dir"] as Vector3))
	return Vector2(v.x, v.z).normalized()
