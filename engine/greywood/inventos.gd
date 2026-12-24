extends Node3D
class_name GwInventos
## Las trampas que Evan inventa con lo que hay en la casa: una pieza (aceite, cuerda, tabla con clavos, alcohol,
## cerillas, cadena, vela) y un sitio (la escalera, un armario, una puerta, la cocina). Se descubren sin menús:
## - la casa las enseña (aceite seco en la escalera con sangre abajo, una rata frita, una tabla con clavos);
## - quien estuvo antes dejó dibujos a medio esconder;
## - el botón solo sale donde la pieza sirve: si funciona, Evan la dibuja en el diario (página TRAMPAS).
## El juego nunca se para: preparar algo lleva unos segundos, hace ruido, y él lo oye.
## Damian aprende: la trampa que ya conoce la esquiva, la desarma y, a veces, se la deja puesta a Evan.
## Mientras está en el suelo se le pueden registrar los bolsillos (BOLSILLOS): ahí está lo que engancha.

const MAX := 2
const MAX_CERILLAS := 6
## modelo, alto, nombre, botón, salas donde sale, dónde buscarla
const PIEZAS := {
	"aceite": {"m": "res://zarek/objetos/s_gasolina2.glb", "alto": 0.27, "n": "aceite", "txt": "COGER EL ACEITE", "salas": ["Guardarropa", "Despensa", "Instalaciones", "Almacenes"], "donde": "la despensa, el guardarropa o donde haya máquinas"},
	"cuerda": {"m": "res://zarek/objetos/s_cuerda.glb", "alto": 0.0, "n": "cuerda", "txt": "COGER LA CUERDA", "salas": ["Biblioteca", "Lavadero", "Vestidor", "Buhardilla"], "donde": "el lavadero, la biblioteca o los vestidores"},
	"clavos": {"m": "res://zarek/kit/tabla_vieja.glb", "alto": 0.0, "n": "tabla con clavos", "txt": "COGER LA TABLA CON CLAVOS", "salas": ["Antecocina", "Zona de mantenimiento", "Almacén", "Lavadero"], "donde": "donde haya obras a medias: mantenimiento, el almacén"},
	"alcohol": {"m": "res://zarek/objetos/s_botella.glb", "alto": 0.26, "n": "alcohol", "txt": "COGER EL ALCOHOL", "salas": ["Comedor", "Baño principal", "Baño", "Salón"], "donde": "los baños o el comedor"},
	"cerillas": {"m": "res://zarek/objetos/s_cerillas.glb", "alto": 0.0, "n": "cerillas", "txt": "COGER LAS CERILLAS", "salas": ["Cocina", "Salón", "Dormitorio"], "donde": "la cocina o cerca de una chimenea"},
	"cadena": {"m": "res://zarek/objetos/s_cadena.glb", "alto": 0.0, "n": "cadena con candado", "txt": "COGER LA CADENA", "salas": ["Almacén", "Zona de mantenimiento"], "donde": "el sótano o la zona de mantenimiento"},
	"vela": {"m": "res://zarek/objetos/s_vela.glb", "alto": 0.2, "n": "vela", "txt": "COGER LA VELA", "salas": ["Comedor", "Biblioteca"], "donde": "el comedor o la biblioteca"},
	"manta": {"m": "res://greywood/hogar/sabanas_dobladas.glb", "alto": 0.0, "n": "manta", "txt": "COGER LA MANTA", "salas": ["Lavadero", "Dormitorio", "Vestidor", "Habitación de los padres"], "donde": "los dormitorios o el lavadero"},
	"pastillas": {"m": "res://greywood/hogar/pastillas.glb", "alto": 0.0, "n": "pastillas para dormir", "txt": "COGER LAS PASTILLAS", "salas": ["Baño de los padres", "Baño principal"], "donde": "los baños de la segunda planta"},
	"tela": {"m": "res://greywood/hogar/trapo.glb", "alto": 0.0, "n": "trapo", "txt": "COGER EL TRAPO", "salas": ["Cocina", "Lavadero", "Baño principal", "Taller de Damian", "Antecocina", "Dormitorio de invitados"], "donde": "la cocina, el lavadero o los baños"},
	"pilas": {"m": "res://zarek/objetos/s_pila.glb", "alto": 0.0, "n": "pilas", "txt": "COGER LAS PILAS", "salas": ["Oficina del padre", "Almacén", "Dormitorio", "Zona de mantenimiento", "Archivo"], "donde": "los escritorios y los almacenes"},
	"gasolina": {"m": "res://zarek/objetos/s_gasolina.glb", "alto": 0.33, "n": "gasolina", "txt": "COGER LA GASOLINA", "salas": [], "donde": "donde haya coches o máquinas"},
	"coctel": {"m": "res://zarek/objetos/s_botella.glb", "alto": 0.26, "n": "botella de fuego", "txt": "", "salas": [], "donde": "el banco de tu refugio"},
	"senuelo": {"m": "res://zarek/objetos/t_maniqui_1900.glb", "alto": 1.62, "n": "muñeco con tu ropa", "txt": "", "salas": [], "donde": "el banco de tu refugio"},
}
## título, piezas, el sitio, qué pasa, quién lo dibujó
const INVENTOS := {
	"latas": ["Latas en la puerta", ["latas"], "Una puerta abierta", "Suenan en toda la casa cuando alguien cruza.", "«Hoy tampoco he dormido. Pero lo he oído venir»."],
	"cepo": ["El cepo", ["cepo"], "El suelo, donde vaya a pisar", "Le agarra el pie unos segundos.", "«Este era suyo»."],
	"aceite": ["Aceite en la escalera", ["aceite"], "Cualquier escalera", "Si corre detrás de ti, rueda hasta abajo.", "«Tuve que dejar que me viera»."],
	"clavos": ["Clavos en la puerta", ["clavos"], "Una puerta abierta", "Cojea un buen rato, y se le oye y se le sigue.", "«Dejó un rastro hasta el sótano. Por ahí entra y sale»."],
	"cuerda": ["El armario", ["cuerda"], "Un armario alto con sitio delante", "Le cae encima.", "«Pesa más que él. Lo medí»."],
	"lampara": ["La lámpara", [], "El nudo de cuerda junto a una lámpara de techo", "Le cae encima a quien esté debajo.", "«Esperar. Lo difícil es esperar»."],
	"agua": ["Agua y corriente", [], "El grifo y el cable pelado: la cocina, el pasillo del sótano", "Lo deja en el sitio. Y a la casa, sin luz.", "«La rata me lo enseñó»."],
	"fuego": ["El fuego", ["alcohol", "cerillas"], "El hueco de una puerta. Enciéndelo cuando haga falta", "No cruza mientras arda. Si está encima, se quema.", "«Le da miedo. Es lo único que se lo da»."],
	"encierro": ["Encerrarlo", ["cadena"], "Una puerta cerrada, con él al otro lado", "La radio le lleva; la cadena le deja dentro.", "«Le gusta esa canción. Se queda quieto escuchándola»."],
	"gas": ["La cocina", ["vela", "cerillas"], "La cocina: abrir el gas y dejar una llama lejos", "Una sola vez. No estés cerca.", "«Si lees esto, conté mal»."],
}
const ORDEN := ["latas", "cepo", "aceite", "clavos", "lampara", "agua", "cuerda", "fuego", "encierro", "gas"]
const DIBUJOS := [["cuerda", "Salón"], ["fuego", "Baño principal"], ["lampara", "Biblioteca"], ["encierro", "Archivo"], ["gas", "Antigua habitación de Damian"]]
## Armarios cerrados: se pueden echar encima de alguien (los abiertos tienen cosas en las baldas).
const ALTOS := ["wardrobe", "armario_alto", "gothiccabinet", "grandfather", "vintage_cabinet"]
## Lo que lleva Damian encima, por orden.
const BOLSILLOS := [
	["bolsillo_foto", "Una foto doblada", "Una mujer joven con un bebé en brazos, en el porche de esta casa. El bebé tiene los ojos cerrados.\n\nDetrás, con letra de niño:\n\n«MAMÁ ANTES»."],
	["bolsillo_lista", "Una lista", "Dos columnas, con letra de niño.\n\n«DESPENSA: Tomás. Nora. Abel.»\n«PARA ABAJO: Inés. Evan.»\n\nHay cuatro nombres tachados. El último, no."],
	["bolsillo_diente", "Un pañuelo atado", "Dentro hay un diente de leche y un papel:\n\n«Se le cayó el 3 de noviembre. Debajo no hay otro. A los muertos no les salen más dientes. — P. G.»"],
	["bolsillo_nota", "Una nota a medio escribir", "«Mamá: hoy he puesto la mesa bien. He puesto tu silla.\n\nCuando bajen los dos dices que estaremos solos y que ya no tendré que comer.\n\nMe porto bien. Dímelo»."],
]

var juego: Node3D
var partida: GwPartida
var llevo := {}
var cosas: Array = []        # piezas por coger: {k, nodo, p, sala}
var dibujos: Array = []      # {id, nodo, p, sala}
var escenas: Array = []      # lo que enseña la casa: {id, p, txt, r}
var puestas: Array = []      # {k, ...} aceite | clavos | alcohol | armario
var fuegos: Array = []       # {n, luz, p, t}
var armarios: Array = []     # {n, caja, frente, m, sala, caido, atado}
var sabe: Array = []         # inventos que ya están en el diario
var usados := {}             # invento -> veces que Damian ha caído
var vistas := {}             # pieza -> salas donde la has visto y sigue
var bolsillo := 0
var armando := {}
var viendo := false
var gas := {"abierto": false, "vela": false, "t": 0.0, "hecho": false}
var _estufa := Vector3.INF
var _vela_n: Node3D
var _t := 0.0
var _t_ver := 0.0
var _t_ops := 0.0
var _ops: Array = []
var _sel := 0
var _devolver := -1.0
var _rng := RandomNumberGenerator.new()
var _capa: CanvasLayer
var _hoja: TextureRect
var _pie: Label
var _t_hoja := 0
var _mat_hogar: Material
var _bolsillo_libre := 0.0
var _huyo := false

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	_rng.randomize()
	for k in PIEZAS:
		llevo[k] = 0
		for sala in PIEZAS[k]["salas"]:
			_repartir(String(k), String(sala))
	for d in DIBUJOS:
		_poner_dibujo(String(d[0]), String(d[1]))
	_armarios()
	_escenas()
	for par in juego.interior.piezas_nodos:
		if "old_gas_stove" in String(par[1]["m"]):
			_estufa = juego.terror._caja_mundo(par[0]).get_center() + Vector3(0, 0.25, 0.35)
	_hoja_ui()
	partida.cambio_capitulo.connect(_gancho)
	print("GW inventos: %d piezas · %d dibujos · %d armarios que se pueden tirar · %d escenas · cocina de gas %s" % [cosas.size(), dibujos.size(), armarios.size(), escenas.size(), "sí" if _estufa != Vector3.INF else "NO"])

# ================================================================================================== modelos
func _modelo(k: String) -> Node3D:
	var raiz := Node3D.new()
	var n: Node3D = (load(String(PIEZAS[k]["m"])) as PackedScene).instantiate()
	raiz.add_child(n)
	if "greywood/hogar" in String(PIEZAS[k]["m"]):
		if _mat_hogar == null and juego.lleno:
			_mat_hogar = juego.lleno._material()
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = _mat_hogar
	elif k != "clavos":
		ZarekMateriales.arreglar(n)
	var alto := float(PIEZAS[k]["alto"])
	var c := GwPuertas._caja(raiz)
	if alto > 0.0:
		n.scale *= alto / maxf(0.01, c.size.y)
	elif k == "cadena":
		n.scale *= 0.42 / maxf(0.01, maxf(c.size.x, maxf(c.size.y, c.size.z)))
	elif k == "cerillas":
		n.scale *= 0.085 / maxf(0.01, maxf(c.size.x, maxf(c.size.y, c.size.z)))
	elif k == "clavos":
		# una tabla del kit, tumbada, con sus clavos hacia arriba
		var t := c.size
		if t.y >= t.x and t.y >= t.z:
			n.rotation.z = PI / 2
		c = GwPuertas._caja(raiz)
		if c.size.z > c.size.x:
			n.rotation.y += PI / 2
			c = GwPuertas._caja(raiz)
		if c.size.y > c.size.z:
			n.rotate_x(PI / 2)
			c = GwPuertas._caja(raiz)
		n.scale *= 0.86 / maxf(0.01, c.size.x)
		var ma := StandardMaterial3D.new()
		ma.albedo_texture = load("res://zarek/texturas/Planks037A/color.jpg")
		ma.albedo_color = Color(0.26, 0.2, 0.15)
		ma.uv1_triplanar = true
		ma.roughness = 0.95
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = ma
	c = GwPuertas._caja(raiz)
	n.position -= Vector3(c.get_center().x, c.position.y, c.get_center().z)
	if k == "clavos":
		_clavos(raiz, GwPuertas._caja(raiz))
	for mi in raiz.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visibility_range_end = 15.0
	return raiz

## Trece clavos torcidos en una sola multimalla.
func _clavos(raiz: Node3D, c: AABB) -> void:
	var cl: Node3D = (load("res://zarek/objetos/s_clavo.glb") as PackedScene).instantiate()
	var ms := cl.find_children("*", "MeshInstance3D", true, false)
	if ms.is_empty():
		cl.free()
		return
	var malla: Mesh = (ms[0] as MeshInstance3D).mesh
	var ab := malla.get_aabb()
	var eje := 0
	for i in 3:
		if ab.size[i] > ab.size[eje]:
			eje = i
	var e := 0.105 / maxf(0.0001, ab.size[eje])
	var b0 := Basis()
	if eje == 0:
		b0 = Basis(Vector3.BACK, PI / 2)
	elif eje == 2:
		b0 = Basis(Vector3.RIGHT, -PI / 2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = malla
	mm.instance_count = 13
	for i in 13:
		var giro := Basis(Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized(), _rng.randf_range(0.0, 0.28))
		var b := giro * b0
		var p := Vector3(c.position.x + c.size.x * (0.07 + 0.86 * i / 12.0), c.end.y + 0.03, c.get_center().z + (0.25 if i % 2 == 0 else -0.25) * c.size.z)
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * e), p - b * (ab.get_center() * e)))
	cl.free()
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.34, 0.27, 0.22)
	m.metallic = 0.6
	m.roughness = 0.6
	mi.material_override = m
	mi.visibility_range_end = 12.0
	raiz.add_child(mi)

func _repartir(k: String, sala: String) -> bool:
	var p: Vector3 = partida.armas.suelo(sala) if k == "clavos" else partida.armas.sitio(sala)
	if k == "clavos":
		for i in 24:      # que no caiga encima de otra cosa que se coja
			if p != Vector3.INF and partida.armas.alcanzable(p, sala):
				break
			p = partida.armas.suelo(sala)
		partida.armas._usados.append(p)
	if p == Vector3.INF:
		return false
	var n := _modelo(k)
	add_child(n)
	n.global_position = p + Vector3(0, 0.004, 0)
	n.rotation.y = _rng.randf() * TAU
	cosas.append({"k": k, "nodo": n, "p": p + Vector3(0, 0.07, 0), "sala": sala})
	return true

func _lamina(tex: Texture2D, tam: Vector2, color := Color.WHITE, liso := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = tam
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = liso
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.rotation.x = -PI / 2
	mi.visibility_range_end = 18.0
	return mi

func _poner_dibujo(id: String, sala: String) -> bool:
	var p: Vector3 = partida.armas.sitio(sala)
	if p == Vector3.INF:
		return false
	var mi := _lamina(load("res://greywood/texturas/dibujo_%s.jpg" % id), Vector2(0.27, 0.2), Color(0.95, 0.92, 0.86))
	(mi.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	var n := Node3D.new()
	add_child(n)
	n.add_child(mi)
	n.global_position = p + Vector3(0, 0.012, 0)
	n.rotation = Vector3(0, _rng.randf() * TAU, 0.03)
	dibujos.append({"id": id, "nodo": n, "p": p + Vector3(0, 0.05, 0), "sala": sala})
	return true

# ================================================================================================== los armarios
func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))

func _armarios() -> void:
	var lleno: Array = GwLleno.leer().get("cosas", [])
	for par in juego.interior.piezas_nodos:
		var n: Node3D = par[0]
		var m := String(par[1]["m"]).get_file().to_lower()
		if not is_instance_valid(n) or not ALTOS.any(func(k): return k in m):
			continue
		var sala := String(par[1].get("sala", ""))
		# los relojes del acertijo no se tocan
		if "clock" in m and (sala == "Comedor" or String(par[1].get("tag", "")) == "reloj" or sala.begins_with("Vestíbulo")):
			continue
		var ab: AABB = juego.terror._caja_mundo(n)
		if ab.size.y < 1.5:
			_no(m, sala, "bajo %.2f" % ab.size.y)
			continue
		var c := ab.get_center()
		var y0 := ab.position.y
		# el frente: el lado estrecho del mueble que da a la sala (cada modelo mira hacia un sitio)
		var loc: AABB = partida.bloqueos._caja_local(n, n)
		var f := Vector3.BACK if loc.size.z < loc.size.x * 1.2 else Vector3.RIGHT
		f = (Basis(Vector3.UP, n.global_rotation.y) * f).normalized()
		var oj := Vector3(c.x, y0 + 0.5, c.z)
		var libre := []
		for sg in [1.0, -1.0]:
			var ff: Vector3 = f * sg
			var h2 := _ray(oj + ff * 0.45, oj + ff * 4.0)
			libre.append(4.0 if h2.is_empty() else oj.distance_to(h2["position"]))
		if libre[1] > libre[0]:
			f = -f
		# al frente tiene que haber sitio para que caiga y para pasar después
		var fondo := absf(f.x) * ab.size.x * 0.5 + absf(f.z) * ab.size.z * 0.5
		var o := Vector3(c.x, y0 + 0.5, c.z) + f * (fondo + 0.06)
		var hz := _ray(o, o + f * (ab.size.y + 0.5))
		if not hz.is_empty():
			_no(m, sala, "sin sitio: %.2f de %.2f" % [o.distance_to(hz["position"]), ab.size.y + 0.5])
			continue
		if juego.historia.escondites.any(func(e): return (e["pos"] as Vector3).distance_to(Vector3(c.x, y0, c.z)) < 1.4):
			_no(m, sala, "es un escondite")
			continue
		var medio := Vector3(c.x, y0, c.z) + f * (fondo + ab.size.y * 0.5)
		if juego.puertas.puertas.any(func(d): return absf(float(d["y0"]) - y0) < 0.5 and Vector2(float(d["m"][0]) - medio.x, float(d["m"][1]) - medio.z).length() < ab.size.y * 0.5 + 0.35):
			_no(m, sala, "caería en una puerta")
			continue
		# con cosas encima no: se quedarían en el aire
		var caja := ab.grow(0.12)
		if lleno.any(func(q): return caja.has_point(Vector3(float(q[1]), float(q[2]) + 0.05, float(q[3])))):
			_no(m, sala, "con cosas encima")
			continue
		armarios.append({"n": n, "caja": ab, "f": f, "fondo": fondo, "y0": y0, "c": Vector3(c.x, y0, c.z), "sala": sala, "m": m, "atado": false, "caido": false})

func _no(m: String, sala: String, por: String) -> void:
	if OS.get_environment("GW_VER_INVENTOS") != "":
		print("GW armario no: %s en %s · %s" % [m, sala, por])

func _lado(a: Dictionary) -> Vector3:
	return (a["f"] as Vector3).cross(Vector3.UP).normalized()

func _ancho(a: Dictionary) -> float:
	var s := _lado(a)
	var t: Vector3 = (a["caja"] as AABB).size
	return absf(s.x) * t.x + absf(s.z) * t.z

func _en_zona(p: Vector3, a: Dictionary) -> bool:
	var v := p - (a["c"] as Vector3)
	if absf(v.y) > 0.7:
		return false
	var al := v.dot(a["f"]) - float(a["fondo"])
	return al > 0.05 and al < 1.75 and absf(v.dot(_lado(a))) < _ancho(a) * 0.5 + 0.4

func _atar(a: Dictionary) -> void:
	a["atado"] = true
	var n := Node3D.new()
	add_child(n)
	var s := _lado(a)
	var pie: Vector3 = (a["c"] as Vector3) + (a["f"] as Vector3) * (float(a["fondo"]) + 0.03) - s * _ancho(a) * 0.46 + Vector3(0, 0.17, 0)
	var fin: Vector3 = (a["c"] as Vector3) + (a["f"] as Vector3) * (float(a["fondo"]) + 1.55) + s * (_ancho(a) * 0.5 + 0.35) + Vector3(0, 0.14, 0)
	partida.trampas._cable(n, pie, (pie + fin) * 0.5 - Vector3(0, 0.03, 0), Color(0.42, 0.35, 0.25))
	partida.trampas._cable(n, (pie + fin) * 0.5 - Vector3(0, 0.03, 0), fin, Color(0.42, 0.35, 0.25))
	partida.trampas._cable(n, fin, Vector3(fin.x, a["y0"], fin.z), Color(0.3, 0.25, 0.18))
	a["cuerda"] = n

func _tirar(a: Dictionary) -> void:
	if a["caido"]:
		return
	a["caido"] = true
	a["atado"] = false
	if a.has("cuerda") and is_instance_valid(a["cuerda"]):
		(a["cuerda"] as Node3D).queue_free()
	var n: Node3D = a["n"]
	var ab: AABB = a["caja"]
	var pz := _pivote(a)
	var cs: CollisionShape3D = partida.bloqueos._choque(ab)
	if cs:
		cs.disabled = true
	for m in juego.registro.muebles if juego.registro else []:
		if m["nodo"] == n:
			m["hecho"] = true
	for b in juego.fisica.cuerpos if juego.fisica else []:
		if is_instance_valid(b) and ab.grow(0.3).has_point((b as RigidBody3D).global_position):
			(b as RigidBody3D).sleeping = false
	var medio: Vector3 = (a["c"] as Vector3) + (a["f"] as Vector3) * (float(a["fondo"]) + ab.size.y * 0.5) + Vector3(0, 0.3, 0)
	ZarekSonido.en(juego, "tablon", a["c"] + Vector3(0, 1.2, 0), 2.0, 26.0, 0.6)
	var tw := create_tween()
	tw.tween_property(pz, "rotation:x", PI * 0.5, 0.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		ZarekSonido.en(juego, "impacto_mueble", medio, 10.0, 70.0, 0.5)
		ZarekSonido.en(juego, "madera_rota", medio, 6.0, 60.0, 0.7)
		juego.player.shake(3.0 * clampf(1.4 - juego.player.global_position.distance_to(medio) / 12.0, 0.1, 1.0))
		partida.vibrar(320, 1.0)
		var dm: GwDamian = juego.damian
		var encima := dm != null and dm.visible and _en_zona(dm.global_position, a)
		if encima and dm.herir("caido", 9.5, 3.0):
			_cayo("cuerda", "Le ha caído encima. Se le ven las manos, buscando el borde.")
			# al levantarse aparta el mueble
			get_tree().create_timer(9.4, false).timeout.connect(func():
				if not is_instance_valid(pz):
					return
				var t2 := create_tween()
				t2.tween_property(pz, "rotation:x", PI * 0.36, 0.7).set_trans(Tween.TRANS_SINE)
				t2.tween_interval(0.5)
				t2.tween_property(pz, "rotation:x", PI * 0.5, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				t2.tween_callback(func(): ZarekSonido.en(juego, "impacto_mueble", medio, 4.0, 40.0, 0.55)))
		elif dm:
			dm.atraer(medio)
		if _en_zona(juego.player.global_position, a) and juego.historia.escondido.is_empty():
			partida.danar(36.0, "casa")
			juego.player.global_position += _lado(a) * (_ancho(a) * 0.5 + 0.55) * signf(_lado(a).dot(juego.player.global_position - (a["c"] as Vector3)) + 0.001)
		_choque_tumbado(a, cs))

func _choque_tumbado(a: Dictionary, cs: CollisionShape3D) -> void:
	if cs == null:
		return
	var t: Vector3 = (a["caja"] as AABB).size
	var b := BoxShape3D.new()
	b.size = Vector3(_ancho(a), float(a["fondo"]) * 1.7, t.y * 0.96)
	cs.shape = b
	var f: Vector3 = a["f"]
	cs.global_transform = Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), (a["c"] as Vector3) + f * (float(a["fondo"]) + t.y * 0.5) + Vector3(0, float(a["fondo"]) * 0.85, 0))
	cs.disabled = false

func _pivote(a: Dictionary) -> Node3D:
	var n: Node3D = a["n"]
	var pz := Node3D.new()
	n.get_parent().add_child(pz)
	var f: Vector3 = a["f"]
	pz.global_position = (a["c"] as Vector3) + f * float(a["fondo"])
	pz.rotation.y = atan2(f.x, f.z)
	n.reparent(pz, true)
	return pz

# ================================================================================================== lo que enseña la casa
func _escenas() -> void:
	# aceite seco en los primeros escalones de la escalera principal, y abajo, sangre vieja
	var dm: GwDamian = juego.damian
	if dm:
		var tr: Dictionary = dm.tramo(0)
		if not tr.is_empty():
			_mojar(0, 1.3, 3.1, Color(0.05, 0.035, 0.02, 0.6), 0.35)
			var pie: Vector3 = dm.punto(0, 0.0)
			var sa := _lamina(load("res://zarek/terror/sangre_charco_2.png"), Vector2(1.5, 1.5), Color(0.5, 0.36, 0.33), 0.9)
			add_child(sa)
			sa.global_position = pie + Vector3(0.15, 0.03, 0.5)
			escenas.append({"id": "aceite", "p": pie + Vector3(0.1, 0.15, 0.2), "r": 2.3, "txt": "Aceite reseco en los escalones. Y abajo, una mancha del tamaño de un hombre. Alguien le hizo rodar por aquí."})
	# la rata junto al cable de la cocina
	if not partida.trampas.aguas.is_empty():
		var a: Dictionary = partida.trampas.aguas[0]
		var hacia: Vector3 = (a["pc"] as Vector3) - (a["p"] as Vector3)
		hacia.y = 0.0
		var q: Vector3 = (a["p"] as Vector3) + hacia.normalized() * minf(hacia.length() * 0.4, 0.9) + hacia.normalized().cross(Vector3.UP) * 0.75
		var r: Node3D = (load("res://zarek/fauna/an_rata_d.glb") as PackedScene).instantiate()
		add_child(r)
		var cr := GwPuertas._caja(r)
		r.scale *= 0.3 / maxf(0.01, maxf(cr.size.x, cr.size.z))
		cr = GwPuertas._caja(r)
		r.global_position = q + Vector3(0, 0.0, 0)
		r.rotation = Vector3(0, 0.8, PI)
		cr = juego.terror._caja_mundo(r)
		r.global_position.y += (a["p"] as Vector3).y + 0.004 - cr.position.y
		for mi in r.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).visibility_range_end = 12.0
		var tizne := _lamina(GwTrampas._charco_tex(), Vector2(0.8, 0.8), Color(0.02, 0.018, 0.015, 0.7))
		add_child(tizne)
		tizne.global_position = q + Vector3(0, 0.016, 0)
		escenas.append({"id": "agua", "p": q + Vector3(0, 0.1, 0), "r": 2.1, "txt": "Una rata patas arriba, con el pelo quemado y el suelo negro alrededor. Hubo agua aquí. Y ese cable pelado sigue colgando."})
	# la tabla de clavos que alguien ya usó, junto a la despensa
	var d: Dictionary = juego.puertas.por_id("0:3:-7")
	if not d.is_empty():
		var nn := Vector3(float(d["n"][0]), 0, float(d["n"][1]))
		if String(d["lado_n"]) != "Pasillo trasero":
			nn = -nn
		var u := Vector3(float(d["u"][0]), 0, float(d["u"][1]))
		var c := Vector3(float(d["m"][0]), float(d["y0"]), float(d["m"][1])) + nn * 0.55 + u * (float(d["w"]) * 0.5 + 0.35)
		var t := _modelo("clavos")
		add_child(t)
		t.global_position = c + Vector3(0, 0.01, 0)
		t.rotation.y = atan2(-u.z, u.x) + 0.35
		var sg := _lamina(load("res://zarek/terror/sangre_goteo_1.png") if ResourceLoader.exists("res://zarek/terror/sangre_goteo_1.png") else load("res://zarek/terror/sangre_charco_1.png"), Vector2(0.6, 0.6), Color(0.5, 0.36, 0.33), 0.9)
		add_child(sg)
		sg.global_position = c + nn * 0.35 + Vector3(0, 0.017, 0)
		escenas.append({"id": "clavos", "p": c + Vector3(0, 0.1, 0), "r": 2.0, "txt": "Una tabla con clavos, vieja, con sangre seca en las puntas. Estaba en el hueco de la puerta. Quien la puso sabía por dónde pasaba él."})

## Aceite peldaño a peldaño: una mancha tumbada en cada huella y otra que chorrea por la tabica.
func _mojar(e: int, s0: float, s1: float, color: Color, liso: float) -> Array:
	var dm: GwDamian = juego.damian
	var l := []
	for q in juego.escaleras.peldanos if juego.escaleras else []:
		var p: Vector3 = q["p"]
		var cerca := false
		var s := s0
		while s <= s1:
			var c := dm.punto(e, s)
			if absf(c.y - p.y) < 0.35 and absf((c - p).dot(q["d"])) < 0.13 and Vector2(c.x - p.x, c.z - p.z).length() < 0.9:
				cerca = true
				break
			s += 0.1
		if not cerca:
			continue
		var d: Vector3 = q["d"]
		var lado := d.cross(Vector3.UP)
		var prof := minf(float(q["prof"]), 0.3)
		var de := lado * _rng.randf_range(-0.12, 0.12)
		var ancho := _rng.randf_range(0.85, 1.2)
		var mi := _lamina(GwTrampas._charco_tex(), Vector2(ancho, prof * 1.25), color, liso)
		add_child(mi)
		mi.global_transform = Transform3D(Basis(lado, -d, Vector3.UP), p + de + Vector3(0, 0.014, 0))
		l.append(mi)
		var ch := _lamina(GwTrampas._charco_tex(), Vector2(ancho * _rng.randf_range(0.5, 0.9), float(q["r"]) * 1.35), color, liso)
		add_child(ch)
		ch.global_transform = Transform3D(Basis(lado, Vector3.UP, -d), p + de - d * (float(q["prof"]) * 0.5 + 0.022) - Vector3(0, float(q["r"]) * 0.42, 0))
		l.append(ch)
	if l.is_empty():         # la del sótano, de piedra
		var s := s0
		while s <= s1:
			l.append(_charco_en(dm.punto(e, s) + Vector3(0, 0.05, 0), dm.normal(e, s), 0.9, color, liso))
			s += 0.4
	return l

func _charco_en(p: Vector3, n: Vector3, tam: float, color: Color, liso := 0.08) -> MeshInstance3D:
	var mi := _lamina(GwTrampas._charco_tex(), Vector2(tam, tam), color, liso)
	add_child(mi)
	var x := n.cross(Vector3.FORWARD).normalized() if absf(n.z) < 0.9 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis(x, n.cross(x), n), p + n * 0.02)
	return mi

# ================================================================================================== aprender
## Un invento nuevo en el diario. `como`: "dibujo", "casa" o "hecho".
func aprende(id: String, como: String) -> void:
	if id in sabe:
		return
	sabe.append(id)
	get_tree().create_timer(7.0 if como != "dibujo" else 1.5, false).timeout.connect(func(): partida.consejo("trampas", "Lo dibujas en el DIARIO, en la página TRAMPAS. Ahí está también qué pieza te falta y dónde la viste."))
	partida.guardar()

## Damian ha caído: cuenta para que aprenda, y se apunta.
func _cayo(id: String, txt: String) -> void:
	usados[id] = int(usados.get(id, 0)) + 1
	if txt != "":
		juego.aviso(txt)
	aprende(id, "casa")
	_bolsillo_libre = 1.0
	if int(usados[id]) == 1:
		partida.consejo("respiro", "Está en el suelo. No durará. Es ahora: entra donde no te atrevías, o mírale los bolsillos.")

## Lo que le pasa sin que sea una trampa de la lista (la sierra, las pastillas).
func _cayo_sin(txt: String) -> void:
	juego.aviso(txt)
	partida.consejo("respiro", "Está fuera de juego un rato. Es ahora: entra donde no te atrevías.")

func aprende_nota(id: String) -> void:
	if id == "pastillas":
		partida.consejo("nota_pastillas", "Si encuentras las pastillas: su comida está en la mesa de la cocina.")

## ¿La ve venir? Cada vez que cae en lo mismo aprende. Persiguiendo mira menos.
func esquiva(id: String) -> bool:
	var n := int(usados.get(id, 0))
	if n == 0:
		return false
	var p: float = [0.0, 0.3, 0.55, 0.72][mini(n, 3)]
	if juego.damian.estado in [GwDamian.S.PERSIGUE, GwDamian.S.ESCALERA]:
		p *= 0.4
	return _rng.randf() < p

func _desarma(t: Dictionary, txt: String) -> void:
	_quitar(t)
	juego.aviso(txt)
	if juego.damian:
		ZarekSonido.en(juego, "damian_risa", juego.damian.global_position + Vector3(0, 1.6, 0), 0.0, 30.0)
	if t["k"] == "clavos" and _devolver < 0.0 and _rng.randf() < 0.6:
		_devolver = _rng.randf_range(35.0, 80.0)

# ================================================================================================== el dibujo en pantalla
func _hoja_ui() -> void:
	_capa = CanvasLayer.new()
	_capa.layer = 64
	add_child(_capa)
	var f := ColorRect.new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.color = Color(0, 0, 0, 0.72)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(f)
	_hoja = TextureRect.new()
	_hoja.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hoja.offset_top = 22
	_hoja.offset_bottom = -76
	_hoja.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hoja.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_hoja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(_hoja)
	_pie = Label.new()
	_pie.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_pie.offset_top = -66
	_pie.offset_bottom = -14
	_pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pie.add_theme_font_size_override("font_size", 25)
	_pie.add_theme_color_override("font_color", Color(0.82, 0.77, 0.66))
	_pie.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capa.add_child(_pie)
	_capa.visible = false

func ver_dibujo(id: String) -> void:
	viendo = true
	_hoja.texture = load("res://greywood/texturas/dibujo_%s.jpg" % id)
	_pie.text = String(INVENTOS[id][4])
	_capa.visible = true
	_t_hoja = Time.get_ticks_msec()
	juego.player.frozen = true
	ZarekSonido.en(juego, "pagina", juego.player.camera.global_position, -6.0, 5.0)

func cerrar_dibujo() -> void:
	if not viendo:
		return
	viendo = false
	_capa.visible = false
	juego.player.frozen = false
	juego.historia._t_cerrada = Time.get_ticks_msec()

func _input(ev: InputEvent) -> void:
	if not viendo:
		return
	var toca: bool = ev is InputEventScreenTouch and ev.pressed or ev is InputEventMouseButton and ev.pressed or ev is InputEventKey and ev.pressed and not ev.echo
	if toca:
		get_viewport().set_input_as_handled()
		if Time.get_ticks_msec() - _t_hoja > 500:
			cerrar_dibujo()

# ================================================================================================== lo que se toca
func puntos() -> Array:
	var r := []
	if viendo or not armando.is_empty():
		return r
	for c in cosas:
		r.append({"k": "pieza", "c": c, "p": c["p"], "r": 2.0, "peso": 0.65, "txt": PIEZAS[c["k"]]["txt"]})
	for d in dibujos:
		r.append({"k": "dibujo", "c": d, "p": d["p"], "r": 2.1, "peso": 0.55, "txt": "MIRAR EL DIBUJO"})
	for e in escenas:
		r.append({"k": "escena", "c": e, "p": e["p"], "r": e["r"], "peso": 1.1, "txt": "MIRAR"})
	for t in puestas:
		if t["k"] == "clavos":
			r.append({"k": "recoger", "c": t, "p": (t["p"] as Vector3) + Vector3(0, 0.08, 0), "r": 1.8, "peso": 1.0, "txt": "RECOGER LA TABLA"})
	if _estufa != Vector3.INF and not gas["hecho"]:
		r.append({"k": "gas", "p": _estufa, "r": 1.9, "peso": 0.9, "txt": "CERRAR EL GAS" if gas["abierto"] else "ABRIR EL GAS"})
	var dm: GwDamian = juego.damian
	if dm and dm.visible and dm.estado == GwDamian.S.FUERA and dm.fuera_modo == "caido" and dm._t_fuera > 2.4 and _bolsillo_libre > 0.0:
		r.append({"k": "bolsillos", "p": dm.global_position + Vector3(0, 0.35, 0), "r": 2.3, "peso": 0.4, "txt": "MIRARLE LOS BOLSILLOS"})
	return r

func usar(o: Dictionary) -> void:
	match String(o["k"]):
		"pieza":
			_coger(o["c"])
		"dibujo":
			var d: Dictionary = o["c"]
			dibujos.erase(d)
			(d["nodo"] as Node3D).queue_free()
			ver_dibujo(d["id"])
			aprende(d["id"], "dibujo")
		"escena":
			juego.aviso(String(o["c"]["txt"]))
			aprende(o["c"]["id"], "casa")
		"recoger":
			if int(llevo["clavos"]) >= tope("clavos"):
				juego.aviso("No puedes con más.")
				return
			llevo["clavos"] += 1
			if juego.evan and not (o["c"]["nodos"] as Array).is_empty():
				juego.evan.mano.coger(o["c"]["nodos"][0])
			_quitar(o["c"])
			ZarekSonido.en(juego, "tablon", o["p"], -10.0, 8.0, 1.3)
		"gas":
			_abrir_gas()
		"bolsillos":
			_empieza({"id": "bolsillos", "p": o["p"], "t": 1.7, "txt": "", "ing": "Le metes la mano en el bolsillo. Respira.", "snd": "impacto_tela", "ruido": 0.0})

## Cuántas se pueden llevar (con el cinturón de Tomás, tres).
func tope(k: String) -> int:
	if k == "gasolina":
		return 3
	return MAX_CERILLAS if k == "cerillas" else MAX

## Los bolsillos: con la historia nueva caben pocas cosas; con la mochila de Nora, más.
const HUECOS := 6
const HUECOS_MOCHILA := 11
func huecos() -> int:
	return HUECOS_MOCHILA if partida.relato.hechos.has("mochila_nora") else HUECOS
func ocupa() -> int:
	var n := 0
	for k in llevo:
		n += (1 if int(llevo[k]) > 0 else 0) if k == "cerillas" else int(llevo[k]) * (2 if k in ["gasolina", "cadena", "clavos"] else 1)
	return n + int(partida.trampas.llevo["cepo"]) + int(partida.trampas.llevo["latas"]) + (2 if partida.relato.hechos.has("bateria_c") else 0)
func hueco_libre(k: int) -> bool:
	return ocupa() + k <= huecos()
func cabe(k: String) -> bool:
	if not partida.relato.activa or k == "cerillas" and int(llevo[k]) > 0:
		return true
	return ocupa() + (2 if k in ["gasolina", "cadena", "clavos"] else 1) <= huecos()

## Dejar una en el suelo, delante: sigue ahí si vuelves.
func dejar(k: String) -> void:
	if int(llevo[k]) <= 0:
		return
	var pl: AetherPlayerFP = juego.player
	var f := pl.forward()
	var p := pl.global_position + f * 0.6
	var s := _ray(p + Vector3(0, 0.9, 0), p - Vector3(0, 0.6, 0))
	if s.is_empty():
		p = pl.global_position
	else:
		p = s["position"]
	llevo[k] = 0 if k == "cerillas" else int(llevo[k]) - 1
	poner_pieza(k, p, juego.lbl_sala.text.get_slice(" · ", 0))
	partida.guardar()

## Una pieza en un sitio concreto.
func poner_pieza(k: String, p: Vector3, sala: String) -> Dictionary:
	var n := _modelo(k)
	add_child(n)
	n.global_position = p
	n.rotation.y = _rng.randf() * TAU
	var c := GwPuertas._caja(n)
	n.global_position.y += p.y - c.position.y
	var d := {"k": k, "nodo": n, "p": p + Vector3(0, minf(0.2, c.size.y * 0.5), 0), "sala": sala}
	cosas.append(d)
	return d

func _coger(c: Dictionary) -> void:
	var k := String(c["k"])
	if not cabe(k):
		juego.aviso("No me cabe nada más. Tengo que dejar algo, o encontrar algo donde llevarlo.")
		partida.consejo("bolsillos", "En el DIARIO, en COSAS, se puede dejar lo que no haga falta.")
		return
	if k == "cerillas" and int(llevo[k]) >= MAX_CERILLAS or k != "cerillas" and int(llevo[k]) >= tope(k):
		juego.aviso("No puedes con más.")
		return
	llevo[k] = mini(MAX_CERILLAS, int(llevo[k]) + 3) if k == "cerillas" else int(llevo[k]) + 1
	cosas.erase(c)
	if juego.evan:
		juego.evan.mano.coger(c["nodo"])
	(c["nodo"] as Node3D).queue_free()
	(vistas.get(k, []) as Array).erase(c["sala"])
	ZarekSonido.en(juego, {"cadena": "cadenas", "cerillas": "impacto_tela", "cuerda": "gw_cuerda", "clavos": "tablon", "manta": "impacto_tela", "pastillas": "tintineo"}.get(k, "gw_loza"), c["p"], -10.0, 8.0, 1.2)
	partida.consejo("pieza_" + k, {
		"aceite": "Una lata de aceite. Pesa. Resbala solo con mirarla.",
		"cuerda": "Una cuerda larga, de las buenas. Algo que pese mucho y esté mal apoyado…",
		"clavos": "Una tabla con clavos. Alguien pisaría esto sin verlo, a oscuras.",
		"alcohol": "Alcohol. Arde con nada.",
		"cerillas": "Una caja de cerillas. Quedan tres.",
		"cadena": "Una cadena con su candado abierto. Serviría para que algo no salga.",
		"vela": "Una vela entera. Una llama pequeña que se queda donde la dejas.",
		"tela": "Un trapo. Sirve de venda, y para tapar cosas que miran.",
		"pilas": "Dos pilas. Para la linterna, o para la radio.",
		"manta": "Una manta limpia. Abriga, y con ropa encima engaña de lejos.",
		"pastillas": "Pastillas para dormir. Muchas. Algo tan grande tardaría en notarlas en la comida."}.get(k, ""))
	partida.guardar()

# ================================================================================================== qué se puede preparar aquí
func opciones() -> Array:
	return _ops

func _mide_opciones() -> Array:
	var r := []
	var pl: AetherPlayerFP = juego.player
	var cam := pl.camera
	var o := pl.global_position
	var f := -cam.global_transform.basis.z
	var fh := Vector3(f.x, 0, f.z).normalized()
	var dm: GwDamian = juego.damian
	if partida.relato.activa and partida.relato.bateria < 32.0 and int(llevo["pilas"]) > 0:
		r.append({"id": "pilas", "p": cam.global_position + f * 0.5, "t": 1.5, "txt": "CAMBIAR PILAS", "ing": "", "snd": "gw_clic", "ruido": 1.0})
	# encender lo derramado: se tira la cerilla desde lejos
	if int(llevo["cerillas"]) > 0:
		for t in puestas:
			if t["k"] == "alcohol":
				var v: Vector3 = (t["p"] as Vector3) - o
				if absf(v.y) < 1.2 and Vector2(v.x, v.z).length() < 6.0 and fh.dot(Vector3(v.x, 0, v.z).normalized()) > 0.6:
					r.append({"id": "encender", "p": t["p"], "c": t, "t": 0.55, "txt": "ENCENDER", "ing": "", "snd": "cerilla", "ruido": 2.0})
	# fuego que se lanza: solo si hay a quién
	if int(llevo["coctel"]) > 0:
		for q in [dm, juego.madre]:
			if q == null or not q.visible:
				continue
			var v: Vector3 = q.global_position - o
			if absf(v.y) < 1.6 and v.length() > 2.0 and v.length() < 11.0 and fh.dot(Vector3(v.x, 0, v.z).normalized()) > 0.75:
				r.append({"id": "coctel", "p": q.global_position, "q": q, "t": 0.35, "txt": "LANZAR FUEGO", "ing": "", "snd": "cerilla", "ruido": 0.0})
				break
	if int(llevo["senuelo"]) > 0 and f.y < -0.25:
		var pq := o + fh * 1.1
		var sq := _ray(pq + Vector3(0, 0.7, 0), pq - Vector3(0, 0.4, 0))
		if not sq.is_empty() and absf(float(sq["position"].y) - o.y) < 0.12 and not _hay(sq["position"], 1.0):
			r.append({"id": "senuelo", "p": sq["position"], "yaw": atan2(fh.x, fh.z), "t": 1.6, "txt": "PONER EL MUÑECO", "ing": "Le pones la chaqueta y el gorro. En la oscuridad, casi.", "snd": "impacto_tela", "ruido": 3.0})
	# la escalera
	if int(llevo["aceite"]) > 0 and dm:
		var e := dm.escalera_cerca(o)
		if not e.is_empty() and float(e["d"]) < 0.9 and not GwDamian.ESCALERAS[int(e["k"])].has("llano"):
			var s := clampf(float(e["s"]), 1.2, float(e["l"]) - 0.7)
			if not puestas.any(func(t): return t["k"] == "aceite" and int(t["e"]) == int(e["k"]) and absf(float(t["s"]) - s) < 2.0):
				r.append({"id": "aceite", "p": dm.punto(int(e["k"]), s), "e": e["k"], "s": s, "t": 2.8, "txt": "DERRAMAR ACEITE", "ing": "El aceite cae escalón a escalón.", "snd": "goteo", "ruido": 5.0})
	# el armario
	if int(llevo["cuerda"]) > 0:
		for a in armarios:
			if a["atado"] or a["caido"]:
				continue
			var v: Vector3 = (a["c"] as Vector3) - o
			if absf(v.y) < 0.6 and Vector2(v.x, v.z).length() < 1.9 and fh.dot(Vector3(v.x, 0, v.z).normalized()) > 0.55:
				r.append({"id": "cuerda", "p": (a["c"] as Vector3) + Vector3(0, 0.3, 0), "c": a, "t": 4.0, "txt": "ATAR EL ARMARIO" if not "clock" in String(a["m"]) else "ATAR EL RELOJ", "ing": "Pasas la cuerda por la pata y calzas el mueble para que quede en falso.", "snd": "gw_cuerda", "ruido": 6.0})
				break
	# las puertas
	for d in juego.puertas.puertas:
		if String(d["k"]) in ["secreta", "principal"]:
			continue
		var c := Vector3(float(d["m"][0]), float(d["y0"]), float(d["m"][1]))
		var v := c - o
		if absf(v.y) > 0.8 or Vector2(v.x, v.z).length() > 1.9 or fh.dot(Vector3(v.x, 0, v.z).normalized()) < 0.6:
			continue
		if d["abierta"]:
			if _hay(c, 0.8) or partida.trampas._hay(c, 0.8):
				break
			var u := Vector3(float(d["u"][0]), 0, float(d["u"][1]))
			if int(llevo["clavos"]) > 0:
				r.append({"id": "clavos", "p": c, "u": u, "w": float(d["w"]), "t": 2.0, "txt": "PONER LOS CLAVOS", "ing": "Encajas la tabla en el hueco, con las puntas hacia arriba.", "snd": "tablon", "ruido": 6.0})
			if int(llevo["alcohol"]) > 0:
				r.append({"id": "alcohol", "p": c, "u": u, "w": float(d["w"]), "t": 1.9, "txt": "DERRAMAR ALCOHOL", "ing": "El alcohol se extiende por el umbral.", "snd": "goteo", "ruido": 3.0})
		elif int(llevo["cadena"]) > 0 and not d.has("bloqueo") and ((d["cerrojo"] as Dictionary).is_empty() or bool(d.get("libre", false))) and not d.get("exterior", false):
			r.append({"id": "encierro", "p": c + Vector3(0, 1.0, 0), "d": d, "t": 1.6, "txt": "PONER LA CADENA", "ing": "La cadena, por el tirador y el marco. Que no suene.", "snd": "cadenas", "ruido": 4.0})
		break
	# la vela en la cocina
	if int(llevo["vela"]) > 0 and int(llevo["cerillas"]) > 0 and not gas["hecho"] and not gas["vela"] and _estufa != Vector3.INF and _en_cocina(o) and f.y < -0.25:
		var p := o + fh * 0.8
		var s := _ray(p + Vector3(0, 0.7, 0), p - Vector3(0, 0.4, 0))
		if not s.is_empty() and absf(float(s["position"].y) - o.y) < 0.12 and Vector2(p.x - _estufa.x, p.z - _estufa.z).length() > 2.2:
			r.append({"id": "vela", "p": s["position"], "t": 1.6, "txt": "DEJAR LA VELA", "ing": "La cerilla tiembla. La mecha prende.", "snd": "cerilla", "ruido": 0.0})
	# una vela encendida donde haga falta: ahí ella no se acerca
	if int(llevo["vela"]) > 0 and int(llevo["cerillas"]) > 0 and f.y < -0.3:
		var p := o + fh * 0.75
		var s := _ray(p + Vector3(0, 0.9, 0), p - Vector3(0, 0.4, 0))
		if not s.is_empty() and (s["normal"] as Vector3).y > 0.9 and absf(float(s["position"].y) - o.y) < 1.1:
			r.append({"id": "luz_vela", "p": s["position"], "t": 1.3, "txt": "PONER UNA VELA", "ing": "", "snd": "cerilla", "ruido": 0.0})
	return r

func _en_cocina(p: Vector3) -> bool:
	return absf(p.y - 0.8) < 0.9 and p.x > 6.0 and p.x < 13.0 and p.z > -9.0 and p.z < -1.0

func _hay(p: Vector3, r: float) -> bool:
	return puestas.any(func(t): return (t["p"] as Vector3).distance_to(p) < r)

func opcion() -> Dictionary:
	return _ops[_sel % _ops.size()] if not _ops.is_empty() and armando.is_empty() else {}

func otra() -> void:
	_sel += 1
	ZarekSonido.en(juego, "gw_clic", juego.player.camera.global_position, -16.0, 4.0)

func hacer(op: Dictionary) -> void:
	if armando.is_empty() and not op.is_empty():
		_empieza(op)

# ================================================================================================== prepararla: unos segundos, con ruido
func _empieza(op: Dictionary) -> void:
	armando = op.duplicate()
	armando["T"] = float(op["t"])
	armando["pos"] = juego.player.global_position
	armando["salud"] = partida.salud
	armando["snd_t"] = 0.0
	var pl: AetherPlayerFP = juego.player
	pl.pies_quietos = true
	if String(op.get("ing", "")) != "":
		juego.aviso(String(op["ing"]))
	if juego.damian and float(op["ruido"]) > 0.0:
		juego.damian.oir(op["p"], float(op["ruido"]))
	if juego.evan and juego.evan.mano.activas():
		var id := String(op["id"])
		var k: String = {"clavos": "clavos", "alcohol": "alcohol", "encierro": "cadena", "vela": "vela", "luz_vela": "vela"}.get(id, "")
		juego.evan.mano.prepara(id, op["p"], float(op["t"]), juego.evan.mano.pieza_de(_modelo(k), k in ["vela", "alcohol"]) if k != "" else null)

func _suelta(a_medias := false) -> void:
	if a_medias and juego.evan:
		juego.evan.mano.suelta()
	armando = {}
	if not partida.preso:
		juego.player.pies_quietos = false

func _armando_tick(delta: float) -> void:
	var pl: AetherPlayerFP = juego.player
	var hecho := float(armando["T"]) - float(armando["t"])
	# moverse (o un golpe) lo interrumpe; la pieza no se pierde
	var mueve: bool = pl.move_override.length() > 0.5 or Input.get_vector("left", "right", "up", "down").length() > 0.5
	if partida.preso or partida.salud < float(armando["salud"]) - 1.0 or mueve and hecho > 0.35 or pl.global_position.distance_to(armando["pos"]) > 1.4:
		_suelta(true)
		if not partida.preso:
			juego.aviso("Lo dejas a medias.")
		return
	# las manos trabajan: la vista baja hacia lo que se hace
	var v: Vector3 = (armando["p"] as Vector3) - pl.camera.global_position
	var yaw := atan2(-v.x, -v.z)
	var cab := clampf(asin(v.normalized().y), -1.05, 0.4)
	var k := minf(1.0, delta * 5.0)
	if not armando["id"] in ["encender", "coctel"]:
		pl.set_look(lerp_angle(pl.rotation.y, yaw, k) + sin(_t * 7.0) * 0.0018, lerpf(pl._pitch, cab, k))
	armando["snd_t"] = float(armando["snd_t"]) - delta
	if float(armando["snd_t"]) <= 0.0:
		armando["snd_t"] = _rng.randf_range(0.55, 0.95)
		ZarekSonido.en(juego, String(armando["snd"]), armando["p"], -5.0, 14.0, _rng.randf_range(0.85, 1.15))
		partida.vibrar(24, 0.35)
	armando["t"] = float(armando["t"]) - delta
	if float(armando["t"]) <= 0.0:
		var op := armando
		_suelta()
		_hecho(op)

func _hecho(op: Dictionary) -> void:
	var dm: GwDamian = juego.damian
	match String(op["id"]):
		"bolsillos":
			_registrar_bolsillo()
			return
		"pilas":
			llevo["pilas"] -= 1
			partida.relato.bateria = 100.0
			juego.aviso("Como nueva.")
		"ajeno":
			(op["fin"] as Callable).call()
		"coctel":
			llevo["coctel"] -= 1
			_lanzar_fuego(op["q"])
		"senuelo":
			llevo["senuelo"] -= 1
			_poner_senuelo(op["p"], float(op["yaw"]))
		"aceite":
			llevo["aceite"] -= 1
			_poner_aceite(int(op["e"]), float(op["s"]))
			partida.consejo("cebo_aceite", "Ya está. Andando se pasa; corriendo, no. Ahora hace falta que él venga corriendo.")
			aprende("aceite", "hecho")
		"cuerda":
			llevo["cuerda"] -= 1
			_atar(op["c"])
			partida.consejo("cebo_cuerda", "Si algo tropieza con la cuerda, el mueble se viene abajo. Agachado, tú pasas por encima.")
			aprende("cuerda", "hecho")
		"clavos":
			llevo["clavos"] -= 1
			_poner_clavos(op["p"], op["u"], float(op["w"]), false)
			partida.consejo("cebo_clavos", "Agachado y despacio se pasan sin pisarlos. Él no se agacha.")
			aprende("clavos", "hecho")
		"alcohol":
			llevo["alcohol"] -= 1
			_poner_alcohol(op["p"], op["u"], float(op["w"]))
			partida.consejo("cebo_alcohol", "Con una cerilla, arde. Se puede tirar desde lejos.")
		"encender":
			llevo["cerillas"] -= 1
			_encender(op["c"])
			aprende("fuego", "hecho")
		"encierro":
			_encadenar(op["d"])
			aprende("encierro", "hecho")
		"luz_vela":
			llevo["vela"] -= 1
			llevo["cerillas"] -= 1
			partida.poner_vela(op["p"])
		"vela":
			llevo["vela"] -= 1
			llevo["cerillas"] -= 1
			_dejar_vela(op["p"])
	partida.vibrar(60, 0.5)
	_ops = []
	# a veces lo ha oído: se le oye venir
	if dm and float(op["ruido"]) >= 4.0 and op["id"] != "encierro" and dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] and _rng.randf() < 0.5:
		get_tree().create_timer(1.4, false).timeout.connect(func():
			if dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE]:
				ZarekSonido.en(juego, "damian_gruñe", dm.global_position + Vector3(0, 1.6, 0), 6.0, 60.0, 0.9)
				dm.atraer(op["p"]))
	partida.guardar()

func _quitar(t: Dictionary) -> void:
	puestas.erase(t)
	for n in t.get("nodos", []):
		if is_instance_valid(n):
			(n as Node3D).queue_free()

func _poner_aceite(e: int, s: float) -> void:
	var dm: GwDamian = juego.damian
	var l := _mojar(e, s - 0.75, s + 0.75, Color(0.09, 0.06, 0.02, 0.82), 0.03)
	puestas.append({"k": "aceite", "p": dm.punto(e, s), "e": e, "s": s, "nodos": l, "usos": 1})

func _poner_clavos(p: Vector3, u: Vector3, w: float, suya: bool) -> void:
	var n := _modelo("clavos")
	add_child(n)
	n.global_position = p + Vector3(0, 0.012, 0)
	n.rotation.y = atan2(-u.z, u.x)
	n.scale.x = clampf((w - 0.06) / 0.86, 0.8, 1.35)
	puestas.append({"k": "clavos", "p": p, "u": u, "w": w, "suya": suya, "nodos": [n], "t0": _t})

func _poner_alcohol(p: Vector3, u: Vector3, w: float) -> void:
	var c := _charco_en(p, Vector3.UP, 1.0, Color(0.5, 0.52, 0.55, 0.22), 0.02)
	c.scale = Vector3.ONE * maxf(1.0, w)
	puestas.append({"k": "alcohol", "p": p, "u": u, "w": w, "nodos": [c], "t": 150.0})

func _poner_senuelo(p: Vector3, yaw: float) -> void:
	var n := _modelo("senuelo")
	add_child(n)
	n.global_position = p
	n.rotation.y = yaw + PI
	var ab := partida.lugares._pon("zarek/objetos/ropa_heavy_worn_jacket", p + Vector3(0, 0.8, 0), yaw + PI, 0.0, n) if partida.lugares else null
	if ab:
		ab.scale = Vector3(0.95, 1.05, 1.2)
		partida.lugares._apagar(ab, Color(0.55, 0.55, 0.55))
	partida.lugares._apagar(n.get_child(0) if n.get_child_count() > 0 else null, Color(0.4, 0.38, 0.35))
	var go := partida.lugares._pon("zarek/objetos/ropa_bowler_hat", p + Vector3(0, 1.6, 0), yaw, 0.13, n) if partida.lugares else null
	if go:
		go.name = "gorro"
	puestas.append({"k": "senuelo", "p": p, "yaw": yaw, "nodos": [n]})

## La botella vuela hasta los pies de quien sea y prende.
func _lanzar_fuego(q: Node3D) -> void:
	var cam: Camera3D = juego.player.camera
	var n := _modelo("coctel")
	add_child(n)
	var a: Vector3 = cam.global_position - cam.global_transform.basis.z * 0.5
	var b: Vector3 = q.global_position + Vector3(0, 0.1, 0) if is_instance_valid(q) else a - cam.global_transform.basis.z * 5.0
	# si hay una pared en medio, se rompe ahí
	var h := _ray(a, b + Vector3(0, 0.6, 0))
	if not h.is_empty():
		var s := _ray((h["position"] as Vector3) + (h["normal"] as Vector3) * 0.3, (h["position"] as Vector3) + (h["normal"] as Vector3) * 0.3 - Vector3(0, 3, 0))
		b = s["position"] if not s.is_empty() else h["position"]
	var tw := create_tween()
	tw.tween_method(func(u: float):
		if is_instance_valid(n):
			n.global_position = a.lerp(b, u) + Vector3(0, sin(u * PI) * 0.9, 0)
			n.rotation.x = u * 9.0, 0.0, 1.0, 0.2 + a.distance_to(b) * 0.05)
	tw.tween_callback(func():
		n.queue_free()
		ZarekSonido.en(juego, "rotura_vidrio", b, 4.0, 40.0, 1.1)
		prender(b, 11.0)
		var dm: GwDamian = juego.damian
		if dm and dm.visible and _cerca(dm.global_position, b, 1.5) and dm.herir("golpe", 3.2, 2.2):
			_cayo("fuego", "Arde. Se golpea el pecho, aullando.")
		if juego.madre and juego.madre.visible and juego.madre.global_position.distance_to(b) < 2.6:
			juego.madre.fogonazo(true))

func _encender(t: Dictionary) -> void:
	var p: Vector3 = t["p"]
	_quitar(t)
	prender(p, 16.0)
	var dm: GwDamian = juego.damian
	if dm and dm.visible and _cerca(dm.global_position, p, 1.15):
		if dm.herir("golpe", 3.4, 2.2):
			ZarekSonido.en(juego, "damian_rugido", dm.global_position + Vector3(0, 1.6, 0), 8.0, 60.0, 1.3)
			_cayo("fuego", "Estaba encima. Grita y se sacude las llamas.")

func prender(p: Vector3, dura: float) -> void:
	var fu: Dictionary = GwFuego.hacer(self, p, false)
	fu["t"] = dura
	fuegos.append(fu)
	ZarekSonido.en(juego, "gw_racha", p, 4.0, 30.0, 0.7)
	fu["snd"] = ZarekSonido.en(juego, "gw_fuego", p + Vector3(0, 0.5, 0), 4.0, 22.0)

## Damian parado ante las llamas: cuenta como que funcionó (una vez por fuego).
func cierra_paso() -> void:
	for f in fuegos:
		if not f.has("paro"):
			f["paro"] = true
			if juego.damian.estado == GwDamian.S.PERSIGUE:
				_cayo("fuego", "No cruza. Va y viene detrás de las llamas, esperando.")
				_bolsillo_libre = 0.0

## Para cazador.gd: ¿hay llamas en este punto?
func arde(p: Vector3) -> bool:
	for f in fuegos:
		if _cerca(f["p"], p, 0.85):
			return true
	return false

func _cerca(a: Vector3, p: Vector3, r: float) -> bool:
	return absf(a.y - p.y) < 0.9 and Vector2(a.x - p.x, a.z - p.z).length() < r

func _encadenar(d: Dictionary) -> void:
	llevo["cadena"] -= 1
	var sala: String = partida.bloqueos._mi_lado(d)
	var nn := Vector3(float(d["n"][0]), 0, float(d["n"][1]))
	var hacia := nn if String(d["lado_n"]) == sala else -nn
	var u := Vector3(float(d["u"][0]), 0, float(d["u"][1]))
	var c: Vector3 = juego.puertas.centro(d)
	var n := Node3D.new()
	add_child(n)
	n.global_position = Vector3(c.x, float(d["y0"]) + 1.0, c.z) + hacia * (float(d["muro"]) * 0.5 + 0.03)
	# tres vueltas de cadena del kit (cuelga hacia −Y), de marco a marco, algo combadas; y el candado
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.3, 0.27, 0.25)
	mm.metallic = 0.75
	mm.roughness = 0.5
	var w := float(d["w"]) * 0.5 + 0.12
	for k in 3:
		var pts := [-u * w + Vector3(0, 0.16 - 0.15 * k, 0), Vector3(0, 0.02 - 0.03 * k, 0) + hacia * 0.03, u * w + Vector3(0, -0.12 + 0.15 * k, 0)]
		for i in 2:
			var a: Vector3 = pts[i]
			var v: Vector3 = (pts[i + 1] as Vector3) - a
			var ca: Node3D = (load("res://zarek/kit/cadena.glb") as PackedScene).instantiate()
			n.add_child(ca)
			var y := -v.normalized()
			var x := y.cross(hacia).normalized()
			ca.transform = Transform3D(Basis(x * 1.5, y * v.length(), x.cross(y) * 1.5), a)
			for mi in ca.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = mm
	var cn: Node3D = (load("res://zarek/objetos/candado_viejo.glb") as PackedScene).instantiate()
	n.add_child(cn)
	var cc := GwPuertas._caja(cn)
	cn.scale *= 0.13 / maxf(0.01, cc.size.y)
	cn.rotation.y = atan2(hacia.x, hacia.z)
	cn.position = hacia * 0.055 - Vector3(0, 0.17, 0)
	d["bloqueo"] = {"n": n, "cs": null, "vida": 9, "sala": sala, "hacia": hacia, "m": "cadena", "cd": Vector3.ZERO}
	ZarekSonido.en(juego, "cadenas", c, 0.0, 16.0, 1.2)
	var dm: GwDamian = juego.damian
	if dm and dm.visible and dm.estado != GwDamian.S.FUERA and juego.puertas.sala_jugador(d, dm.global_position) != sala and dm.global_position.distance_to(c) < 9.0:
		get_tree().create_timer(1.6, false).timeout.connect(func():
			ZarekSonido.en(juego, "pomo_cerrado", c, 4.0, 24.0)
			_cayo("encierro", "El pomo gira. Una vez. Dos. Está dentro."))

# ---- los bolsillos
func _registrar_bolsillo() -> void:
	var dm: GwDamian = juego.damian
	_bolsillo_libre = 0.0
	if dm == null or dm.estado != GwDamian.S.FUERA:
		juego.aviso("Se mueve. Demasiado tarde.")
		return
	if juego.evan:
		juego.evan.asustar(0.6)
	# algo útil siempre (y la llave del cobertizo, si no se la has quitado)
	if not juego.historia.tiene("llave del cobertizo") and not partida.lugares.abierto_cob():
		juego.historia._dar("llave del cobertizo")
		juego.aviso("Y una llave pequeña, que huele a jabón.")
	if partida.camara.tengo():
		partida.bombillas = mini(GwCamara.MAX, partida.bombillas + 1)
	if bolsillo < BOLSILLOS.size():
		var b: Array = BOLSILLOS[bolsillo]
		bolsillo += 1
		juego.historia.nota_extra(String(b[0]), String(b[1]), String(b[2]))
	else:
		llevo["cerillas"] = mini(MAX_CERILLAS, int(llevo["cerillas"]) + 2)
		partida._dar_venda("Una venda, dos cerillas. Lleva lo mismo que tú.")
	# y si tarda, le agarra la muñeca
	partida.guardar()

# ---- la cocina
func _abrir_gas() -> void:
	gas["abierto"] = not gas["abierto"]
	ZarekSonido.en(juego, "pomo", _estufa, -4.0, 10.0, 0.8)
	if gas["abierto"]:
		gas["t"] = 0.0
		juego.aviso("El gas silba. Con una llama cerca, treinta segundos. Quizá menos." if gas["vela"] else "El gas silba y no prende nada. Una llama, aquí, y adiós cocina.")
	_mira_gas()

func _dejar_vela(p: Vector3) -> void:
	gas["vela"] = true
	_vela_n = _modelo("vela")
	add_child(_vela_n)
	_vela_n.global_position = p
	var ll: Node3D = (load("res://zarek/kit/llama.glb") as PackedScene).instantiate()
	_vela_n.add_child(ll)
	ll.position.y = 0.2
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.28)
	l.light_energy = 0.8
	l.omni_range = 4.0
	l.position.y = 0.3
	_vela_n.add_child(l)
	aprende("gas", "hecho")
	_mira_gas()

func _mira_gas() -> void:
	if gas["abierto"] and gas["vela"] and juego.damian:
		juego.aviso("Fuera de aquí. Ya.")
		get_tree().create_timer(5.0, false).timeout.connect(func():
			if gas["abierto"] and gas["vela"] and not gas["hecho"]:
				juego.damian.atraer(Vector3(9.5, 0.85, -7.0)))

func _gas_tick(delta: float) -> void:
	if gas["hecho"] or not gas["abierto"]:
		return
	gas["snd"] = float(gas.get("snd", 0.0)) - delta
	if float(gas["snd"]) <= 0.0:
		gas["snd"] = 3.0
		ZarekSonido.en(juego, "gw_lampara_gas", _estufa, 2.0, 16.0, 1.5)
	# un fuego en la cocina con el gas abierto hace lo mismo que la vela
	var llama: bool = gas["vela"] or fuegos.any(func(f): return _en_cocina(f["p"]))
	if not llama:
		return
	gas["t"] = float(gas["t"]) + delta
	if float(gas["t"]) > 20.0:
		# el silbido sube
		partida.vibrar(12, 0.2 + 0.03 * (float(gas["t"]) - 20.0))
	# la luz de la vela y el silbido: él se queda ahí, mirando
	var dm: GwDamian = juego.damian
	if dm and dm.visible and _en_cocina(dm.global_position) and dm.estado in [GwDamian.S.VUELVE, GwDamian.S.PATRULLA] and not dm.le_ve:
		dm.atraer(Vector3(9.5, 0.85, -7.0) if float(gas["t"]) < 18.0 else Vector3(8.4, 0.85, -5.0))
	if float(gas["t"]) >= 30.0:
		_revienta()

func _revienta() -> void:
	gas["hecho"] = true
	gas["abierto"] = false
	if _vela_n and is_instance_valid(_vela_n):
		_vela_n.queue_free()
	var c := Vector3(9.4, 1.4, -5.6)
	ZarekSonido.en(juego, "gw_trueno_cerca", c, 14.0, 200.0, 0.8)
	ZarekSonido.en(juego, "rotura_vidrio", c, 10.0, 90.0, 0.7)
	ZarekSonido.en(juego, "madera_rota", c, 10.0, 90.0, 0.5)
	partida.vibrar(700, 1.0)
	var lejos: float = juego.player.global_position.distance_to(c)
	juego.player.shake(4.0 * clampf(1.5 - lejos / 25.0, 0.25, 1.0))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.3)
	l.light_energy = 22.0
	l.omni_range = 18.0
	l.shadow_enabled = false
	add_child(l)
	l.global_position = c + Vector3(0, 0.6, 0)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, 1.3).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.tween_callback(l.queue_free)
	for q in [Vector3(7.6, 0.8, -7.4), Vector3(9.8, 0.8, -6.0), Vector3(11.6, 0.8, -7.6)]:
		prender(q, _rng.randf_range(26.0, 40.0))
		var t := _charco_en(q, Vector3.UP, 3.0, Color(0.015, 0.013, 0.012, 0.85), 1.0)
		t.visibility_range_end = 24.0
	for li in juego.interior.luces:
		var lp: Vector3 = (li["luz"] as Node3D).global_position
		if _en_cocina(Vector3(lp.x, 0.9, lp.z)) and lp.y > 0.5 and lp.y < 4.5:
			li["fundida"] = true
	juego.interior.aplicar_estado()
	for b in juego.fisica.cuerpos if juego.fisica else []:
		if is_instance_valid(b) and _en_cocina((b as RigidBody3D).global_position):
			var v: Vector3 = (b as RigidBody3D).global_position - c
			(b as RigidBody3D).apply_central_impulse((v.normalized() + Vector3(0, 0.7, 0)) * (b as RigidBody3D).mass * 5.0)
	var dm: GwDamian = juego.damian
	if dm and dm.visible and _en_cocina(dm.global_position):
		dm.inmune = 0.0
		dm.herir("caido", 14.0, 8.0)
		_cayo("gas", "")
		juego.aviso("La casa entera tiembla. Él estaba dentro.")
	else:
		juego.aviso("La casa entera tiembla. Lo ha oído hasta el bosque.")
		if dm:
			dm.atraer(Vector3(9.5, 0.85, -4.0))
	if _en_cocina(juego.player.global_position):
		partida.danar(75.0, "casa")
	partida.guardar()

# ================================================================================================== cada fotograma
func tick(delta: float) -> void:
	_t += delta
	if not armando.is_empty():
		_armando_tick(delta)
	_t_ops -= delta
	if _t_ops <= 0.0:
		_t_ops = 0.2
		var antes := String(opcion().get("id", ""))
		var libre: bool = armando.is_empty() and not viendo and not partida.preso and juego.historia.escondido.is_empty() and not partida.bloqueos.mirando
		_ops = _mide_opciones() if libre else []
		# que el botón no salte de una a otra solo por moverse un poco
		for i in _ops.size():
			if String(_ops[i]["id"]) == antes:
				_sel = i
	_mirar_piezas(delta)
	_gas_tick(delta)
	var dm: GwDamian = juego.damian
	var pl: AetherPlayerFP = juego.player
	var hay_dm: bool = dm != null and dm.visible and dm.estado != GwDamian.S.FUERA
	for t in puestas.duplicate():
		match String(t["k"]):
			"aceite":
				if hay_dm and dm.en_escalera(int(t["e"])) and absf(dm.donde_escalera() - float(t["s"])) < 0.55:
					if esquiva("aceite"):
						_desarma(t, "Un paso largo, por encima. Ha visto el aceite.")
					elif dm.rodar():
						_quitar(t)
						_cayo("aceite", "Rueda escaleras abajo. Cada golpe, un escalón.")
				elif pl.running and pl.is_on_floor() and _cerca(pl.global_position, t["p"], 0.75) and absf(pl.global_position.y - (t["p"] as Vector3).y) < 0.5:
					_quitar(t)
					partida.danar(18.0, "casa")
					juego.player.shake(2.5)
					juego.aviso("Tu propio aceite. El borde del escalón te da en las costillas.")
			"clavos":
				if hay_dm and not t["suya"] and partida.trampas._cruza(dm.global_position, t):
					if esquiva("clavos"):
						_desarma(t, "La tabla cruje, y luego nada. La ha quitado con el pie.")
					elif dm.herir("golpe", 1.9, 1.0):
						dm.cojear(45.0)
						_quitar(t)
						ZarekSonido.en(juego, "carne", t["p"], 4.0, 24.0, 0.9)
						_cayo("clavos", "Un grito ronco. Cojea. Ahora se le oye venir.")
				elif not pl.crouching and _t - float(t["t0"]) > 1.5 and partida.trampas._cruza(pl.global_position, t) and juego.historia.escondido.is_empty() and not partida.preso:
					_quitar(t)
					ZarekSonido.en(juego, "carne", t["p"], 0.0, 12.0, 1.2)
					partida.danar(16.0, "casa")
					partida.sangrando = true
					juego.aviso("Esa tabla no la pusiste tú ahí." if t["suya"] else "Tus propios clavos.")
			"senuelo":
				if not hay_dm:
					continue
				var de := dm.global_position.distance_to(t["p"])
				if t.has("golpes"):
					continue
				if dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE, GwDamian.S.INVESTIGA] and de < 9.0 and not t.has("va") and dm._ve_punto(dm.global_position + Vector3(0, 1.7, 0), (t["p"] as Vector3) + Vector3(0, 1.3, 0)):
					t["va"] = true
					ZarekSonido.en(juego, "damian_rugido", dm.global_position + Vector3(0, 1.6, 0), 2.0, 40.0)
					dm.atraer(t["p"])
				if de < 1.7 and dm.estado != GwDamian.S.PERSIGUE and dm.herir("golpe", 5.5, 0.0):
					_pega_al_muneco(t, dm)
			"alcohol":
				t["t"] = float(t["t"]) - delta
				if float(t["t"]) <= 0.0:
					_quitar(t)
	for a in armarios:
		if a["atado"]:
			if hay_dm and _en_zona(dm.global_position, a):
				if esquiva("cuerda"):
					a["atado"] = false
					(a["cuerda"] as Node3D).queue_free()
					juego.aviso("Un tajo, y la cuerda cae al suelo. Ya se la sabe.")
				else:
					dm.herir("golpe", 1.3, 0.0)
					_tirar(a)
			elif not pl.crouching and _en_zona(pl.global_position, a) and pl.running:
				_tirar(a)
	# la primera vez que le deja atrás: la casa es la respuesta
	if hay_dm:
		if dm.estado == GwDamian.S.PERSIGUE:
			_huyo = true
		elif _huyo and dm.estado in [GwDamian.S.VUELVE, GwDamian.S.PATRULLA]:
			_huyo = false
			partida.consejo("la_casa", "Con él no puedes. La casa, sí. Fíjate en lo que otros dejaron por el suelo.")
	_fuego_tick(delta, dm, hay_dm)
	_devolver_tick(delta)

## Cinco segundos de hachazos a un maniquí: de espaldas y a lo suyo.
func _pega_al_muneco(t: Dictionary, dm: GwDamian) -> void:
	t["golpes"] = true
	var n: Node3D = t["nodos"][0]
	var v: Vector3 = (t["p"] as Vector3) - dm.global_position
	dm.rotation.y = atan2(v.x, v.z) + PI
	juego.aviso("Le está dando al muñeco. Una vez. Otra. No entiende por qué no gritas.")
	for i in 4:
		get_tree().create_timer(0.15 + 1.15 * i, false).timeout.connect(func():
			if not is_instance_valid(n) or dm.estado != GwDamian.S.FUERA:
				return
			dm._golpea()
			ZarekSonido.en(juego, "damian_hacha", t["p"] + Vector3(0, 1.2, 0), 2.0, 30.0)
			ZarekSonido.en(juego, "impacto_madera", t["p"] + Vector3(0, 1.0, 0), 4.0, 36.0, 0.8)
			create_tween().tween_property(n, "rotation:z", n.rotation.z + 0.12 * (1 if i % 2 == 0 else -1), 0.12))
	get_tree().create_timer(4.6, false).timeout.connect(func():
		if is_instance_valid(n):
			ZarekSonido.en(juego, "impacto_mueble", t["p"], 4.0, 36.0, 1.1)
			var tw := create_tween()
			tw.tween_property(n, "rotation:x", -PI * 0.48, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN))
	get_tree().create_timer(40.0, false).timeout.connect(func(): _quitar(t))

func _fuego_tick(delta: float, dm: GwDamian, hay_dm: bool) -> void:
	for f in fuegos.duplicate():
		f["t"] = float(f["t"]) - delta
		var l: OmniLight3D = f["luz"]
		var k := clampf(float(f["t"]) / 3.0, 0.0, 1.0)
		l.light_energy = (2.0 + 0.7 * sin(_t * 13.0) + 0.5 * sin(_t * 31.0)) * k
		if float(f["t"]) < 1.0 and not f.has("apaga"):
			f["apaga"] = true
			for c in (f["n"] as Node3D).find_children("*", "CPUParticles3D", true, false):
				(c as CPUParticles3D).emitting = false
		if float(f["t"]) <= -1.6:
			fuegos.erase(f)
			(f["n"] as Node3D).queue_free()
			if f.get("snd") != null and is_instance_valid(f["snd"]):
				(f["snd"] as Node).queue_free()
			continue
		if float(f["t"]) < 0.5:
			continue
		if hay_dm and _cerca(dm.global_position, f["p"], 0.6):
			dm.herir("golpe", 1.6, 1.0)
		f["q"] = float(f.get("q", 0.0)) - delta
		if float(f["q"]) <= 0.0 and _cerca(juego.player.global_position, f["p"], 0.75) and juego.historia.escondido.is_empty():
			f["q"] = 0.9
			partida.danar(9.0, "casa")

## Le ha cogido el truco a los clavos: un rato después, la tabla está en una puerta por la que ibas a pasar tú.
func _devolver_tick(delta: float) -> void:
	if _devolver < 0.0:
		return
	_devolver -= delta
	if _devolver > 0.0:
		return
	_devolver = -1.0
	var pj: Vector3 = juego.player.global_position
	var cam: Camera3D = juego.player.camera
	var l := []
	for d in juego.puertas.puertas:
		var c := Vector3(float(d["m"][0]), float(d["y0"]), float(d["m"][1]))
		var lejos := c.distance_to(pj)
		if d["abierta"] and not String(d["k"]) in ["secreta", "principal"] and not d.get("exterior", false) and absf(c.y - pj.y) < 1.0 and lejos > 5.0 and lejos < 16.0 and not juego.terror._visible(c + Vector3(0, 0.5, 0), cam) and not _hay(c, 1.0):
			l.append(d)
	if l.is_empty():
		_devolver = 12.0
		return
	var d: Dictionary = l[_rng.randi() % l.size()]
	_poner_clavos(Vector3(float(d["m"][0]), float(d["y0"]), float(d["m"][1])), Vector3(float(d["u"][0]), 0, float(d["u"][1])), float(d["w"]), true)

## Lo que Evan ve sin cogerlo, el diario lo recuerda.
func _mirar_piezas(delta: float) -> void:
	_t_ver -= delta
	if _t_ver > 0.0:
		return
	_t_ver = 0.6
	var cam: Camera3D = juego.player.camera
	for c in cosas:
		var p: Vector3 = c["p"]
		if p.distance_to(cam.global_position) < 4.5 and not c["sala"] in vistas.get(c["k"], []) and juego.terror._visible(p + Vector3(0, 0.08, 0), cam):
			if not vistas.has(c["k"]):
				vistas[c["k"]] = []
			vistas[c["k"]].append(c["sala"])

## Para el diario: qué falta y dónde se vio.
func falta(k: String) -> String:
	if k in ["cepo", "latas"]:
		return "" if int(partida.trampas.llevo[k]) > 0 else "Falta " + ("un cepo" if k == "cepo" else "latas con cordel")
	if int(llevo[k]) > 0:
		return ""
	var v: Array = vistas.get(k, [])
	return "Falta %s · %s" % [PIEZAS[k]["n"], "había en: " + ", ".join(PackedStringArray(v)) if not v.is_empty() else "quizá en " + String(PIEZAS[k]["donde"])]

# ================================================================================================== lo que deja con ganas de seguir
## Cada capítulo empieza con algo que no se explica.
func _gancho(n: int) -> void:
	if partida.prueba and not juego.prueba_viva:
		return
	get_tree().create_timer(6.5, false).timeout.connect(_gancho_ya.bind(n))

func _gancho_ya(n: int) -> void:
	var pl: AetherPlayerFP = juego.player
	var dm: GwDamian = juego.damian
	if partida.preso or partida.fin != "" or dm and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]:
		return
	var cam := pl.camera
	match n:
		3:
			# la puerta del pasillo trasero, que nadie ha tocado, se abre
			ZarekSonido.en(juego, "campana", Vector3(2.6, 2.0, 2.6), 2.0, 60.0, 0.7)
			juego.aviso("Un reloj da una campanada. Todos los relojes de la casa están parados.")
			_abrir_una()
		4:
			ZarekSonido.en(juego, "aliento", cam.global_position + cam.global_transform.basis.z * 0.7, 2.0, 6.0, 0.8)
			juego.aviso("Aire frío en la nuca. Huele a laurel y a cera. Detrás no hay nadie.")
			if juego.evan:
				juego.evan.asustar(0.8)
		5:
			var arriba := pl.global_position + Vector3(0, 3.4, 0)
			for i in 9:
				get_tree().create_timer(0.24 * i, false).timeout.connect(func(): ZarekSonido.en(juego, "paso_madera", arriba + Vector3(-3.0 + i * 0.9, 0, 0), 6.0, 30.0, 0.8))
			juego.aviso("Alguien corre por el piso de arriba. Hacia el cuarto de la vela.")
			if dm and dm.visible and dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] and not dm._me_ve_evan():
				dm.atraer(Vector3(7.0, 4.45, 0.6))
		7:
			ZarekSonido.en(juego, "cadenas", pl.global_position + Vector3(0, 0.5, -9.0), 4.0, 40.0, 0.7)
			juego.aviso("Más abajo, algo arrastra una cadena que ya nadie lleva puesta. Lleva noventa años haciéndolo.")

func _abrir_una() -> void:
	var pj: Vector3 = juego.player.global_position
	var mejor: Dictionary = {}
	var md := 99.0
	for d in juego.puertas.puertas:
		var c := Vector3(float(d["m"][0]), float(d["y0"]), float(d["m"][1]))
		var dd := c.distance_to(pj)
		if not d["abierta"] and (d["cerrojo"] as Dictionary).is_empty() and String(d["k"]) == "puerta" and not d.has("bloqueo") and not d.get("exterior", false) and dd > 2.5 and dd < md and absf(c.y - pj.y) < 1.0:
			md = dd
			mejor = d
	if not mejor.is_empty():
		juego.puertas.abrir(mejor, true, pj)

# ================================================================================================== guardado
func estado() -> Dictionary:
	return {"llevo": llevo.duplicate(), "quedan": cosas.map(func(c): return [c["k"], c["sala"]]), "dibujos": dibujos.map(func(d): return [d["id"], d["sala"]]),
		"sabe": sabe.duplicate(), "usados": usados.duplicate(), "vistas": vistas.duplicate(true), "bolsillo": bolsillo, "gas": bool(gas["hecho"]),
		"puestas": puestas.map(func(t): return {"k": t["k"], "p": [t["p"].x, t["p"].y, t["p"].z], "u": [t["u"].x, t["u"].z] if t.has("u") else [1.0, 0.0], "w": float(t.get("w", 1.0)), "e": int(t.get("e", 0)), "s": float(t.get("s", 0.0)), "suya": bool(t.get("suya", false)), "yaw": float(t.get("yaw", 0.0))}),
		"armarios": armarios.map(func(a): return 2 if a["caido"] else (1 if a["atado"] else 0))}

func aplicar(s: Dictionary) -> void:
	if s.is_empty():
		return
	for c in cosas + dibujos:
		(c["nodo"] as Node3D).queue_free()
	cosas.clear()
	dibujos.clear()
	partida.armas._usados = partida.acertijos.fusibles.map(func(f): return f["p"]) if partida.acertijos else []
	for q in s.get("quedan", []):
		if PIEZAS.has(q[0]) and not _repartir(String(q[0]), String(q[1])):
			_repartir(String(q[0]), "Lavadero")
	for q in s.get("dibujos", []):
		_poner_dibujo(String(q[0]), String(q[1]))
	for k in llevo:
		llevo[k] = int(s.get("llevo", {}).get(k, 0))
	sabe = Array(s.get("sabe", []))
	usados = s.get("usados", {})
	vistas = s.get("vistas", {})
	bolsillo = int(s.get("bolsillo", 0))
	gas = {"abierto": false, "vela": false, "t": 0.0, "hecho": bool(s.get("gas", false))}
	for t in puestas.duplicate():
		_quitar(t)
	for t in s.get("puestas", []):
		var p := Vector3(float(t["p"][0]), float(t["p"][1]), float(t["p"][2]))
		var u := Vector3(float(t["u"][0]), 0, float(t["u"][1]))
		match String(t["k"]):
			"aceite":
				_poner_aceite(int(t["e"]), float(t["s"]))
			"clavos":
				_poner_clavos(p, u, float(t["w"]), bool(t["suya"]))
			"alcohol":
				_poner_alcohol(p, u, float(t["w"]))
			"senuelo":
				_poner_senuelo(p, float(t.get("yaw", 0.0)))
	var ar: Array = s.get("armarios", [])
	for i in mini(ar.size(), armarios.size()):
		var a: Dictionary = armarios[i]
		if int(ar[i]) == 1 and not a["atado"]:
			_atar(a)
		elif int(ar[i]) == 2 and not a["caido"]:
			a["caido"] = true
			var cs: CollisionShape3D = partida.bloqueos._choque(a["caja"])
			_pivote(a).rotation.x = PI * 0.5
			_choque_tumbado(a, cs)
