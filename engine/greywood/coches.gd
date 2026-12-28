extends Node
class_name GwCoches
## Los coches de GREYWOOD por dentro y por fuera (modelos preparados con tools/greywood/coches_prep.py; su
## información en greywood/objetos/coches.json).
## - Las puertas, el capó, el maletero o las puertas traseras se abren girando en su bisagra (USAR delante de
##   ellas: ABRIR / CERRAR). Abiertas tienen choque: no se atraviesan.
## - Con la puerta o la tapa abierta se REGISTRA dentro: el asiento, la guantera, el maletero. En el coche de
##   Maya está su mochila con la cámara; en el de Evan, sus cosas.
## - Los abandonados (escaneos de coches reales) se miran por la ventanilla rota (MIRAR DENTRO) y a veces
##   guardan algo de quien los dejó ahí.
## El ruido de un portazo de coche se oye lejos: Damian viene a mirar.

const DATOS := "res://greywood/objetos/coches.json"
const NOMBRE_PIEZA := {"lateral": "PUERTA", "capo": "CAPÓ", "maletero": "MALETERO", "trasera": "PUERTA", "porton": "PORTÓN"}
# lo que hay dentro: [tipo, ...]; «objeto» da algo de la historia (si no lo llevas ya)
const REGISTRO := {
	"g_coche_evan2": {
		"guantera": ["texto", "La carta de la herencia, con los papeles del coche. «Han heredado una casa. Vengan pronto a verla. Pueden traer amigos». Inés dijo que parecía escrita por un niño. Nos reímos."],
		"asiento": ["texto", "Mi móvil, en el asiento. Sin cobertura desde el desvío. El último mensaje es de Inés, desde el asiento de al lado: «conduces como papá»."],
		"maletero": ["texto", "La rueda de repuesto, la caja de herramientas de Tomás, un bidón vacío. Falta la olla: la metimos nosotros en la casa."],
	},
	"g_coche_maya2": {
		"asiento": ["texto", "Una mochila de otra persona y una cámara rota. En la correa, un nombre: «M. Quiroga». El coche tiene polvo de meses."],
		"guantera": ["texto", "Otra carta igual que la nuestra. «Ha heredado una casa». El mismo papel, las mismas faltas. No éramos los primeros."],
		"maletero": ["texto", "Una maleta pequeña. Dentro hay ropa de mujer, doblada, y un cepillo con pelo oscuro. Nadie vino a buscarla."],
	},
	"g_ruina_plymouth": {
		"dentro": ["texto", "Por la ventanilla rota: los asientos podridos, musgo en el volante y una matrícula de 1962 en el suelo. Lleva aquí más de sesenta años. En el asiento de atrás hay un plato de loza, limpio."],
	},
	"g_ruina_pickup": {
		"dentro": ["texto", "En la cabina, entre el óxido, una fiambrera y un carné de conducir borrado por la humedad. El de la foto sonríe. Alguien le arrancó la fecha."],
	},
	"g_ruina_camion": {
		"dentro": ["texto", "La cabina está llena de hojas secas. En el salpicadero, grabado con una navaja: «NOS HAN DADO DE CENAR». Y debajo, con la misma letra, mucho más apretada: «TENGO HAMBRE»."],
	},
}

# lo que se ve dentro de cada coche: [modelo, sitio, desplazamiento local, giro, nombre]; al registrar ese sitio,
# desaparece (te lo llevas o lo apartas)
const DENTRO := {
	"g_coche_maya2": [["o_mochila", "asiento", Vector3(0.0, 0.02, 0.05), 0.4], ["o_camara", "asiento", Vector3(-0.12, 0.03, -0.22), 1.2],
		["o_botiquin", "maletero", Vector3(0.25, 0.0, 0.0), 0.3]],
	"g_coche_evan2": [["o_movil", "asiento", Vector3(0.05, 0.02, 0.1), 0.6], ["o_vaso_cafe", "asiento", Vector3(-0.15, 0.02, -0.18), 0.0],
		["o_caja_herramientas", "maletero", Vector3(-0.3, 0.0, 0.1), 1.57], ["o_bidon", "maletero", Vector3(0.35, 0.0, 0.25), 0.2],
		["o_llave_ruedas", "maletero", Vector3(0.0, 0.0, -0.3), 0.9]],
	"g_ruina_pickup": [["o_cartera", "dentro", Vector3(0.0, -0.05, 0.0), 0.7]],
	"g_ruina_plymouth": [["o_llaves_coche", "dentro", Vector3(0.0, -0.05, 0.0), 2.1]],
}

var juego: Node
var datos := {}
var coches: Array = []      # {nombre, nodo, piezas: [...], sitios: {clave: Vector3 local}, hecho: {}}
var registros := 0
var _ocupado := false

func construir(j: Node) -> void:
	juego = j
	if FileAccess.file_exists(DATOS):
		datos = JSON.parse_string(FileAccess.get_file_as_string(DATOS))

## Lo llama greywood._exteriores con cada coche que pone.
func registrar_coche(nombre: String, n: Node3D) -> void:
	var info: Dictionary = datos.get(nombre, {})
	var c := {"nombre": nombre, "nodo": n, "piezas": [], "sitios": {}, "hecho": {}}
	for a in info.get("abren", []):
		var p := n.find_child(String(a["nodo"]), true, false) as Node3D
		if p == null:
			continue
		var e: Array = a["eje"]
		var pz := {"nodo": p, "tipo": String(a["tipo"]), "eje": Vector3(float(e[0]), float(e[1]), float(e[2])).normalized(),
			"abre": float(a["abre"]), "ang": 0.0, "abierta": false, "base": p.transform.basis}
		_choque_pieza(p)
		c["piezas"].append(pz)
	for k in info.get("sitios", {}):
		var v: Array = info["sitios"][k]
		c["sitios"][k] = Vector3(float(v[0]), float(v[1]), float(v[2]))
	# lo que hay dentro, a la vista
	c["cosas"] = {}
	for d in DENTRO.get(nombre, []):
		var ruta := "res://greywood/objetos/%s.glb" % String(d[0])
		if not ResourceLoader.exists(ruta) or not c["sitios"].has(d[1]):
			continue
		var o: Node3D = (load(ruta) as PackedScene).instantiate()
		n.add_child(o)
		o.position = (c["sitios"][d[1]] as Vector3) + (d[2] as Vector3)
		o.rotation.y = float(d[3])
		if not c["cosas"].has(d[1]):
			c["cosas"][d[1]] = []
		c["cosas"][d[1]].append(o)
	coches.append(c)

## Una caja de choque que va con la pieza (se mueve con ella al abrirse).
func _choque_pieza(p: Node3D) -> void:
	var mi := p as MeshInstance3D
	if mi == null or mi.mesh == null:
		return
	var ab := mi.mesh.get_aabb()
	var cuerpo := AnimatableBody3D.new()
	cuerpo.sync_to_physics = true
	cuerpo.collision_layer = 1
	cuerpo.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(maxf(ab.size.x, 0.05), maxf(ab.size.y, 0.05), maxf(ab.size.z, 0.05)) * 0.92
	cs.shape = bx
	cs.position = ab.get_center()
	cuerpo.add_child(cs)
	p.add_child(cuerpo)

func _centro(pz: Dictionary) -> Vector3:
	var mi := pz["nodo"] as MeshInstance3D
	if mi and mi.mesh:
		return mi.global_transform * mi.mesh.get_aabb().get_center()
	return (pz["nodo"] as Node3D).global_position

## ¿Se llega a ese sitio de dentro? (con una puerta de su lado abierta, o la tapa de atrás)
func _accesible(c: Dictionary, k: String) -> bool:
	if k == "dentro":
		return true
	var n: Node3D = c["nodo"]
	var sitio: Vector3 = n.global_transform * (c["sitios"][k] as Vector3)
	for pz in c["piezas"]:
		if not pz["abierta"]:
			continue
		var t := String(pz["tipo"])
		if k == "maletero" and t in ["maletero", "trasera", "porton"]:
			return true
		if k != "maletero" and t == "lateral" and (pz["nodo"] as Node3D).global_position.distance_to(sitio) < 2.0:
			return true
	return false

func buscar(cam: Camera3D) -> Dictionary:
	if _ocupado:
		return {}
	var o := cam.global_position
	var f := -cam.global_transform.basis.z
	var mejor := {}
	var bs := 99.0
	for c in coches:
		var n: Node3D = c["nodo"]
		if not is_instance_valid(n) or n.global_position.distance_to(o) > 8.0:
			continue
		for pz in c["piezas"]:
			var p := _centro(pz)
			var d := o.distance_to(p)
			if d > 2.4:
				continue
			var dot := f.dot((p - o).normalized())
			if dot < 0.8:
				continue
			var s := d * (2.0 - dot)
			if s < bs:
				bs = s
				mejor = {"s": s, "k": "pieza", "c": c, "pz": pz}
		for k in c["sitios"]:
			if not _accesible(c, String(k)):
				continue
			var p: Vector3 = n.global_transform * (c["sitios"][k] as Vector3)
			var d := o.distance_to(p)
			if d > (3.2 if k == "dentro" else 2.1):
				continue
			var dot := f.dot((p - o).normalized())
			if dot < (0.8 if k == "dentro" else 0.86):
				continue
			# mirando dentro, registrar gana a cerrar la puerta
			var s := d * (2.0 - dot) - 0.35
			if s < bs:
				bs = s
				mejor = {"s": s, "k": "sitio", "c": c, "sitio": String(k)}
	return mejor

func texto(o: Dictionary) -> String:
	if o.get("k", "") == "pieza":
		var pz: Dictionary = o["pz"]
		return ("CERRAR " if pz["abierta"] else "ABRIR ") + String(NOMBRE_PIEZA.get(pz["tipo"], "PUERTA"))
	if o.get("k", "") == "sitio":
		return "MIRAR DENTRO" if o["sitio"] == "dentro" else "REGISTRAR"
	return ""

func usar(o: Dictionary) -> void:
	if o.get("k", "") == "pieza":
		mover(o["pz"], not o["pz"]["abierta"])
	elif o.get("k", "") == "sitio":
		registrar(o["c"], String(o["sitio"]))

func mover(pz: Dictionary, abrir: bool) -> void:
	var pa = juego.get("partida")
	if abrir and pa != null and pa.relato and pa.relato.mis and pa.relato.activa and String(pz["tipo"]) == "capo" and pz == pa.relato.parte5.capo() and not pa.relato.mis.hecha("capo"):
		ZarekSonido.en(juego, "impacto_metal", _centro(pz), -4.0, 18.0, 0.8)
		juego.aviso("El capó no abre. El óxido lo tiene pegado.")
		return
	pz["abierta"] = abrir
	var p: Node3D = pz["nodo"]
	var desde := float(pz["ang"])
	var hasta := float(pz["abre"]) if abrir else 0.0
	pz["ang"] = hasta
	var base: Basis = pz["base"]
	var eje: Vector3 = pz["eje"]
	var tw := create_tween()
	var t := 0.75 if abrir else 0.45
	tw.tween_method(func(a: float): p.transform.basis = Basis(eje, a) * base, desde, hasta, t).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT if abrir else Tween.EASE_IN)
	var pos := _centro(pz)
	var tipo := String(pz["tipo"])
	if tipo in ["lateral", "trasera"]:
		if abrir:
			ZarekSonido.en(juego, "coche_puerta", pos, -6.0, 18.0, 1.05)
		else:
			tw.tween_callback(func(): ZarekSonido.en(juego, "coche_puerta", pos, 0.0, 30.0, 0.92))
	else:
		ZarekSonido.en(juego, "puerta_crujido", pos, -10.0, 14.0, 1.5)
		if not abrir:
			tw.tween_callback(func(): ZarekSonido.en(juego, "impacto_metal", pos, -4.0, 24.0, 0.8))
	# un portazo de coche se oye lejos
	var dm = juego.get("damian")
	if dm and is_instance_valid(dm):
		dm.oir(pos, 9.0 if abrir else 16.0)

func registrar(c: Dictionary, k: String) -> void:
	if _ocupado:
		return
	_ocupado = true
	var n: Node3D = c["nodo"]
	var pos: Vector3 = n.global_transform * (c["sitios"][k] as Vector3)
	ZarekSonido.en(juego, "cajon_abrir" if k == "guantera" else "impacto_tela", pos, -10.0, 8.0, randf_range(0.9, 1.1))
	await get_tree().create_timer(0.9).timeout
	_ocupado = false
	registros += 1
	var r: Array = REGISTRO.get(String(c["nombre"]), {}).get(k, [])
	var h = juego.get("historia")
	if c["hecho"].has(k):
		if r.size() > 0 and r[0] == "objeto" and h and h.tiene(String(r[1])):
			juego.aviso("No queda nada más. Solo su olor, todavía.")
		else:
			juego.aviso("Ya lo has registrado. Nada más.")
		return
	c["hecho"][k] = true
	# lo que se veía ahí ya no está (te lo llevas o lo apartas para mirar debajo)
	for o in c.get("cosas", {}).get(k, []):
		if is_instance_valid(o):
			(o as Node3D).visible = false
	if r.is_empty():
		juego.aviso("Nada útil. Polvo, papeles viejos y el olor de algo que se pudrió aquí dentro.")
		return
	if r[0] == "objeto":
		if h and not h.tiene(String(r[1])):
			h._dar(String(r[1]))
		ZarekSonido.en(juego, "llaves", pos, -8.0, 8.0)
		juego.aviso(String(r[2]))
	else:
		juego.aviso(String(r[1]))

## Para las fotos (GW_COCHES_ABIERTOS=1): todo abierto de golpe.
func abrir_todo() -> void:
	for c in coches:
		for pz in c["piezas"]:
			pz["abierta"] = true
			pz["ang"] = pz["abre"]
			(pz["nodo"] as Node3D).transform.basis = Basis(pz["eje"], float(pz["abre"])) * (pz["base"] as Basis)

## Para las pruebas: abre lo que haga falta y registra ese sitio del coche.
func probar(nombre: String, k: String) -> void:
	for c in coches:
		if c["nombre"] != nombre:
			continue
		if not _accesible(c, k):
			for pz in c["piezas"]:
				var t := String(pz["tipo"])
				if (k == "maletero" and t in ["maletero", "trasera", "porton"]) or (k != "maletero" and t == "lateral"):
					mover(pz, true)
		await get_tree().create_timer(0.8).timeout
		registrar(c, k)
		await get_tree().create_timer(1.2).timeout
		return
