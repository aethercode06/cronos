extends Node3D
class_name GwHistoria
## Lo que se hace en GREYWOOD además de andar: coger llaves y objetos, leer notas, mirar lo que cuenta la historia,
## los acertijos (el retrato y el reloj de pie del vestíbulo, el colgante de la madre, las cámaras de los
## ritualistas) y los escondites del plano. Las llaves abren las puertas de GwPuertas.
##
## Cadena: retrato (la hora) → reloj de pie (llave del padre) → oficina (documentos, llave de la torre, la estantería
## a la biblioteca) → torre (fotos, llave del cuarto) → cuarto de Inés (su nota). Y abajo: taller (llave del candado)
## → cuarto de Damian (bocetos, llave oxidada) → habitación cerrada (llave de la contención) → contención (el
## colgante) · archivo (registros del sello) → estantería del sótano → cámaras: el colgante en la cámara de las
## ofrendas, el apellido en la de los nombres → la puerta del sello.

const HORA_RETRATO := 4

## Objetos que se cogen: modelo, si va tumbado, y lo que se dice al cogerlo. Los que son notas se leen.
const OBJETOS := {
	"llave de la torre": {"m": "res://zarek/objetos/llave_antigua.glb", "tumbar": true, "txt": "Una llave larga con una etiqueta: «Torre»."},
	"llave del candado": {"m": "res://zarek/objetos/vict_key.glb", "tumbar": true, "txt": "Una llave pequeña y nueva, de candado."},
	"llave oxidada": {"m": "res://zarek/objetos/llave_antigua.glb", "tumbar": true, "txt": "Una llave oxidada. Alguien la ha usado hace poco: el óxido está rayado."},
	"llave de la contención": {"m": "res://zarek/objetos/vict_key.glb", "tumbar": true, "txt": "Una llave de hierro grande. En la anilla, un trozo de cinta: «ABAJO»."},
	"llave del cuarto": {"m": "res://zarek/objetos/llave_antigua.glb", "tumbar": true, "txt": "Una llave con una etiqueta escrita a lápiz: «los cinco»."},
	"documentos del padre": {"m": "res://zarek/objetos/obj_seal_and_letter.glb", "nota": true},
	"diario de la madre": {"m": "res://zarek/objetos/obj_old_book_2.glb", "nota": true},
	"registros antiguos": {"m": "res://zarek/objetos/obj_museums_old_book_1767.glb", "nota": true},
	"registros del sello": {"m": "res://zarek/objetos/obj_old_book_4.glb", "nota": true, "marca": "registros"},
	"nota de Abel": {"m": "res://zarek/objetos/obj_envelope.glb", "tumbar": true, "nota": true},
}

const NOTAS := {
	"cuna": ["La cuna", "Una cuna de madera, con la sábana todavía puesta.\n\nEn el cabecero, grabado a navaja y con mucho cuidado:\n\nDAMIAN\n14 · 7 · 24\n\nSi nació en 1924… no puede ser. El hombre que anda por esta casa no tiene cien años.\n\nEn la pared, un calendario de aquel julio. Hay una cruz en cada noche. Faltan las tres últimas antes del catorce."],
	"laboratorio": ["Cómo se hace una foto",
		"Una hoja clavada en la tapa del baúl, con letra de niño y manchas de líquido:\n\n«Solo con la luz roja.\n\nPrimero el metol, hasta que salgan las caras.\nLuego el vinagre, para que se queden quietas.\nAl final la sal, para que no se vayan nunca.»"],
	"mascaras": ["Cuaderno de Damian", "«La primera me la cosí yo, con doce años y un saco de la despensa. Llevaba tres semanas sin comer y se me caía la cara.\n\nLa segunda es del invierno en que murió padre. La pinté de rojo porque por dentro yo estaba así.\n\nLuego encontré un ciervo en la verja y le pedí la cara. Me la dio.\n\nLa última tiene barba, como los hombres que vienen a buscar a los otros. Con esa le sirvo la cena a mamá.\n\nCada una en su gancho. Si están bien puestas, la trampilla me conoce.»"],
	"nana1": ["Partitura de la nana", "Media hoja de música, en el atril del piano del salón. Arriba, a mano: «Todas las noches. Aunque estés cansada. Aunque estés enferma».\n\nMI · SOL · LA · SOL …\n\nPara ser una nana, es un tono muy raro. Parece una orden.\n\nLa otra mitad está arrancada."],
	"nana2": ["La canción en la pared", "Está arañada junto a la cama, con una letra que se me clava aquí dentro. Es la de Inés:\n\n«No es una nana. Es lo que le cantaban para que siguiera dormido. Primero sube. Y luego acaba así:\n\nMI · FA · RE · DO\n\nLe canto cada noche, a través del suelo. Mientras canto, no os llama.»\n\nLa última raya de la pared es de hace cuatro noches."],
	"foto": ["La foto del reloj", "La última foto del carrete. Damian se fotografía a sí mismo guardando cosas.\n\nUn reloj de pie contra un papel de pared oscuro. A su izquierda, un aparador con copas de vino y una botella. A la derecha, una cortina blanca. Detrás de la cortina hay alguien.\n\nEn la casa hay varios relojes iguales."],
	"documentos del padre": ["Carta del padre, sin enviar", "«Me casé con Adela Varne en el 21 y levanté esta casa para ella. Lloró al ver dónde ponía los cimientos. Nunca me dijo por qué.\n\nAhora lo sé. Las mujeres de su familia llevan trescientos años cantándole a algo que hay ahí debajo, para que no despierte. Adela enfermó. Dejó de cantar tres noches.\n\nLa cuarta nació el niño. No puedo escribir cómo nació. Le cerré los ojos yo.\n\nPor la mañana lloraba en la cuna. Y mi mujer no ha vuelto a parpadear.»\n\nAl margen, para la caja fuerte de su despacho: «Día, mes y año del niño. Los tengo grabados en su cuna.»\n\nAl pie, con letra de niño: «Papá, no le digas esas cosas a mamá.»"],
	"diario de la madre": ["Diario de la madre", "«11 de julio. Fiebre. Llevo una noche sin cantar.»\n\n«13 de julio. Tres. Abajo hay alguien despierto.»\n\n«14 de julio, las cuatro. No llora. No llora.»\n\n«Más tarde. He bajado. La abuela decía: nunca le pidas nada, siempre dice que sí. Ha dicho que sí.»\n\n«Septiembre. Me pide el oído. Se lo doy. Damian ha engordado.»\n\n«Enero. Me pide los ojos. Damian ya se sienta solo.»\n\nLas páginas siguientes están arrancadas. En la última, con otra letra y la pluma clavada en el papel:\n\n«ADELA YA NO ESTÁ»"],
	"registros antiguos": ["El libro de las guardianas", "1767, escrito a mano. «En el claro de las piedras atamos a AZMORETH, que entra en los cuerpos por donde lo llaman. Lo arrancamos de siete, y a los siete los quemamos vivos, porque solo el fuego lo separa de la carne. Lo bajamos donde no hay luz. Le duele desde entonces.»\n\nDebajo, una lista de mujeres, madre e hija, madre e hija: las que le cantan. La última línea, con tinta más joven: Adela VARNE.\n\nY las dos reglas, repetidas en cada página: «Cántale todas las noches. Nunca le pidas nada.»"],
	"registros del sello": ["Cómo se cierra", "El procedimiento, copiado a máquina por el padre:\n\n1. En la cámara de las ofrendas: algo que fuera suyo antes de entregarse.\n2. En la cámara de los nombres: hundir la piedra con el apellido de la mujer que lo guardaba. No el mío. El suyo.\n3. Sobre el sello, la luz. Y con la luz, el fuego.\n\nY una nota pegada: «El acceso a las cámaras está detrás de la estantería del pasillo del sótano. Hay que tirar del tomo rojo de la balda de abajo.»\n\nMás abajo, a lápiz: «No puedo. Es Adela. Todavía tiene su cara.»"],
	"nota de Abel": ["Una nota por debajo de la puerta", "«Evan: si lees esto, es que tú también has vuelto.\n\nDamian tuvo a alguien encerrado aquí después de la cena. Por la rendija se ve una cama, una vela y rayas en la pared. La vela la sigue encendiendo él, cada noche.\n\nHe metido la foto de aquella noche por debajo de la puerta, boca abajo. La hice yo y no supe mirarla.\n\nÉl lo fotografía todo, hasta dónde esconde las llaves. En la torre tiene un cuarto para revelar, y la llave de la torre está en el despacho.\n\nMi cámara se quedó en el coche. Enseña lo que no se ve, y a ella la luz le duele.\n\nNo comas nada. — Abel»"],
	"retrato": ["Retrato familiar", "Los Greywood: el padre, de negro y muy serio; la madre, pálida, mirando demasiado fijo; y delante un niño delgado: Damian.\n\nDetrás de ellos, el reloj de pie del vestíbulo.\n\nEn la placa de latón del marco: «Greywood, 1931. A las cuatro en punto, siempre juntos.»"],
	"fotos": ["Las fotos de la torre", "Decenas de fotos de gente que no conozco, sentada a la misma mesa. Todos sonríen. Muchas están tachadas con una cruz roja.\n\nEn el otro tablero, solo una persona: una chica. No sé quién es.\n\nMe tiemblan las manos y no sé por qué."],
	"bocetos": ["Bocetos de la máscara", "Hojas y hojas de dibujos de una máscara de cuero y arpillera. De frente, de lado, con medidas.\n\nEscrito encima, muchas veces: «Para que mamá no vea cómo se me pone la cara cuando no como.»"],
}

## Lo que se mira (marcas del plano) y no se coge.
const MIRAR := {
	"Ventana del mirador": "La ventana da al tejado del porche. Por aquí se podría salir… pero la caída es larga.",
	"Escala al tejado": "Una escala de hierro sube a la trampilla del tejado. Está atrancada por fuera.",
	"Máscaras de Damian": "Máscaras cosidas a mano con piel y arpillera. Cada una tiene un nombre escrito por dentro.",
	"El sello": "Un círculo de hierro y piedra en el suelo, lleno de nombres y signos. Late, como si algo respirara debajo.",
	"Coche de Evan": "Mi coche. Podría irme ahora mismo. Y a las cuatro volvería andando, dormido.",
	"Cobertizo de Damian": "Por la rendija de las tablas se ven cuerdas, ganchos, sacos y herramientas. Todo limpio. Demasiado limpio.",
	"Círculo de piedras": "Piedras viejas clavadas en círculo. En el centro, la tierra está quemada. Alguien ha dejado cinco piedras pequeñas, en fila.",
	"La ventana encendida": "Una ventana encendida en la segunda planta. La misma luz que vimos aquella noche.",
}

## Escondites: altura de los ojos dentro y si se mira por una rendija (armario) o a ras de suelo (cama).
const ESCONDITE := {"cama": 0.22, "armario": 1.45, "cortina": 1.5, "baul": 0.45, "agachado": 0.85}

var juego: Node
var llevo: Array = []
var marcas := {}
var leidas: Array = []
var objetos: Array = []     # {id, nodo, pos}
var puntos: Array = []      # lo que se mira o se usa: {k, t, pos, ...}
var escondites: Array = []  # {t, pos, tipo}
var escondido := {}
var _reloj_hora := 9
var _rng := RandomNumberGenerator.new()

# interfaz
var capa: CanvasLayer
var panel: Control
var _lbl_titulo: Label
var _lbl_texto: Label
var lbl_llevo: Label
var btn_notas: Button
var _rendija: Control

func construir(amu: Dictionary, datos: Dictionary, j: Node) -> void:
	juego = j
	_rng.randomize()
	var h: Dictionary = amu.get("historia", {})
	var sitios: Dictionary = h.get("sitios", {})
	for id in sitios:
		if not OBJETOS.has(id):
			continue
		var s: Dictionary = sitios[id]
		var pa: Array = s["p"]
		if id == "nota de Abel":
			pa = [8.35, 4.415, 1.55]   # la ha pasado por debajo de la puerta, al pasillo
		_poner_objeto(String(id), Vector3(float(pa[0]), float(pa[1]), float(pa[2])), float(s["r"]))
	# lo del acertijo: el retrato, el reloj y los tableros (piezas del amueblado con su etiqueta)
	for tag in ["retrato", "reloj", "fotos", "fotos_ines", "bocetos"]:
		for n in juego.interior.nodos_tag.get(tag, []):
			var c := _centro(n as Node3D)
			puntos.append({"k": "pieza", "t": tag, "pos": c})
	# las marcas del plano
	for m in datos.get("marcas", []):
		var mk := String(m.get("k", ""))
		if not m.has("a"):
			continue
		var lv := String(m["lv"])
		var a: Array = m["a"]
		var y := 0.0 if lv == "ext" else float(juego.datos.get("niveles", {}).get(lv, {}).get("y", 0.0))
		var p := Vector3(float(a[0]), y, float(a[1]))
		var t := String(m["t"])
		if mk == "esc":
			escondites.append({"t": t, "s": String(m.get("s", "")), "pos": p, "tipo": _tipo_escondite(t), "ext": lv == "ext"})
		elif mk == "int":
			if t == "Cobertizo de Damian":
				p = Vector3(23.3, 0.0, -8.0)   # se mira por la ventana del lado oeste (dentro no se entra)
			# con coches de verdad (coches.gd), los coches se abren y se registran: sin punto para mirarlos
			if t in ["El coche de la cena", "Coche de Evan"] and juego.get("coches") != null and not juego.coches.coches.is_empty():
				continue
			if MIRAR.has(t) or t in ["Cadenas", "Símbolos ocultos", "Primer elemento", "Segundo elemento", "El coche de la cena"]:
				puntos.append({"k": "mirar", "t": t, "pos": p + Vector3(0, 1.0, 0), "ext": lv == "ext"})
	_ui()

func _tipo_escondite(t: String) -> String:
	var tl := t.to_lower()
	if "cama" in tl or "porche" in tl:
		return "cama"
	if "cortina" in tl:
		return "cortina"
	if "baúl" in tl:
		return "baul"
	if "armario" in tl or "guardarropa" in tl or "ropero" in tl or "alacena" in tl or "cobertizo" in tl:
		return "armario"
	return "agachado"

## Lo que va pintado o grabado en las paredes: los nombres de la cámara de los nombres, los palotes y arañazos del
## cuarto de Inés, las manos de la contención y el símbolo de la antecámara (este solo se ve con el flash).
## [textura, planta, punto dentro de la sala, hacia la pared, ancho, alto, altura del centro]
const PINTADAS := [
	["res://greywood/texturas/nombres_grabados.png", "-2", Vector2(6.0, -26.0), Vector2(0, 1), 7.4, 1.9, 2.05],
	["res://greywood/texturas/nombres_grabados.png", "-2", Vector2(6.0, -26.0), Vector2(1, 0), 5.4, 1.9, 2.05],
	["res://greywood/texturas/nombres_grabados.png", "-2", Vector2(6.0, -26.0), Vector2(0, -1), 7.4, 1.9, 2.05],
	["res://zarek/terror/esc_palotes.png", "1", Vector2(11.0, 6.6), Vector2(1, 0), 1.3, 0.9, 0.75],
	["res://greywood/texturas/cancion_maya.png", "1", Vector2(11.0, 8.0), Vector2(1, 0), 1.35, 0.64, 1.45],
	["res://zarek/terror/aranazos_1.png", "1", Vector2(6.6, 3.2), Vector2(0, -1), 1.0, 1.4, 1.0],
	["res://zarek/terror/manos_sangre.png", "-1", Vector2(8.0, 5.0), Vector2(0, 1), 1.7, 1.3, 1.2],
	["res://zarek/terror/aranazos_2.png", "-1", Vector2(10.0, 5.0), Vector2(1, 0), 1.4, 1.6, 0.9],
	["res://zarek/terror/simbolo_ritual.png", "-2", Vector2(-0.5, -20.0), Vector2(-1, 0), 2.2, 2.2, 1.7, "simbolos"],
	# los chistes que Tomás fue dejando la primera noche: se le va acabando la gracia
	["res://greywood/texturas/chiste_0.png", "0", Vector2(5.2, 0.5), Vector2(0, -1), 1.1, 0.73, 1.5, "chistes0"],
	["res://greywood/texturas/chiste_1.png", "-1", Vector2(-1.5, 3.0), Vector2(-1, 0), 1.2, 0.8, 1.5, "chistes1"],
	["res://greywood/texturas/chiste_2.png", "1", Vector2(0.5, -1.5), Vector2(1, 0), 1.2, 0.8, 1.5, "chistes2"],
	["res://greywood/texturas/chiste_3.png", "2", Vector2(5.5, -7.0), Vector2(0, -1), 1.2, 0.8, 1.45, "chistes3"],
]
var _ocultas := {}

func _pintadas() -> void:
	var sp := get_world_3d().direct_space_state
	for pd in PINTADAS:
		if not ResourceLoader.exists(String(pd[0])):
			continue
		var y0 := float(juego.datos.get("niveles", {}).get(String(pd[1]), {}).get("y", 0.0))
		var o := Vector3((pd[2] as Vector2).x, y0 + float(pd[6]), (pd[2] as Vector2).y)
		var dd := Vector3((pd[3] as Vector2).x, 0.0, (pd[3] as Vector2).y)
		var q := PhysicsRayQueryParameters3D.create(o, o + dd * 12.0, 1)
		q.collide_with_areas = false
		var r := sp.intersect_ray(q)
		if r.is_empty():
			print("GW pintada sin pared: ", pd[0])
			continue
		var n: Vector3 = r["normal"]
		# una lámina pegada a la pared (con la textura con transparencia): las calcomanías (Decal) no salen en todos
		# los renderizadores
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(float(pd[4]), float(pd[5]))
		mi.mesh = qm
		var mt := StandardMaterial3D.new()
		mt.albedo_texture = load(String(pd[0]))
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.albedo_color = Color(0.85, 0.82, 0.78)
		mt.roughness = 1.0
		mi.material_override = mt
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var x := Vector3.UP.cross(n).normalized()
		mi.basis = Basis(x, Vector3.UP, n)
		mi.position = (r["position"] as Vector3) + n * 0.04
		mi.ignore_occlusion_culling = true
		add_child(mi)
		if OS.get_environment("GW_VER_PINTADAS") != "":
			print("GW pintada ", String(pd[0]).get_file(), " en ", mi.position, " normal ", n, " choca con ", r["collider"])
		if pd.size() > 7:
			mi.visible = false
			_ocultas[String(pd[7])] = mi

## Los chistes de Tomás: solo después de su noche.
func ver_chistes(si: bool) -> void:
	for i in 4:
		if _ocultas.has("chistes%d" % i):
			(_ocultas["chistes%d" % i] as Node3D).visible = si

## Lo de fuera, a la altura del terreno (cuando los choques ya están en el mundo de la física); y las pintadas.
func ajustar_exteriores() -> void:
	_pintadas()
	var sp := get_world_3d().direct_space_state
	for lista in [puntos, escondites]:
		for e in lista:
			if not e.get("ext", false):
				continue
			var p: Vector3 = e["pos"]
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 14.0, p.z), Vector3(p.x, -3.0, p.z), 1)
			var r := sp.intersect_ray(q)
			var y := float(r["position"].y) if not r.is_empty() else 0.0
			e["pos"] = Vector3(p.x, y + (1.0 if lista == puntos else 0.0), p.z)

static func _centro(n: Node3D) -> Vector3:
	var caja := AABB()
	var pri := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b := (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		caja = b if pri else caja.merge(b)
		pri = false
	return caja.get_center() if not pri else n.global_position

func _poner_objeto(id: String, p: Vector3, r: float) -> void:
	var info: Dictionary = OBJETOS[id]
	if not ResourceLoader.exists(String(info["m"])):
		return
	var n: Node3D = (load(String(info["m"])) as PackedScene).instantiate()
	add_child(n)
	var caja := GwPuertas._caja(n)
	var b := Basis(Vector3.UP, r)
	if info.get("tumbar", false):
		b = b * Basis(Vector3.RIGHT, -PI / 2)
	n.basis = b
	# la base del objeto (ya tumbado) sobre el sitio
	var abajo := INF
	for k in 8:
		var v := caja.position + caja.size * Vector3(k & 1, (k >> 1) & 1, (k >> 2) & 1)
		abajo = minf(abajo, (b * v).y)
	var cen := b * caja.get_center()
	n.position = Vector3(p.x - cen.x, p.y - abajo + 0.003, p.z - cen.z)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	objetos.append({"id": id, "nodo": n, "pos": p + Vector3(0, 0.05, 0)})

func tiene(cosa: String) -> bool:
	return cosa in llevo

func marcado(m: String) -> bool:
	if m == "elementos":
		return bool(marcas.get("elemento1", false)) and bool(marcas.get("elemento2", false))
	return bool(marcas.get(m, false))

func _dar(cosa: String) -> void:
	if not cosa in llevo:
		llevo.append(cosa)
	_actualizar_llevo()

# ------------------------------------------------------------------------------------------------- buscar / usar
func buscar(cam: Camera3D) -> Dictionary:
	if not escondido.is_empty():
		if juego.get("partida") != null and juego.partida.relato.activa:
			var r: Variant = juego.partida.relato.en_escondite()
			if r != null:
				return r
		return {"k": "salir", "s": 0.0}
	var o := cam.global_position
	var f := -cam.global_transform.basis.z
	var mejor := {}
	var bs := 99.0
	var primera: bool = juego.get("partida") != null and juego.partida.aparte()     # Tomás no busca nada de esto
	for ob in objetos:
		if primera or String(ob.get("cerrado", "")) != "":
			continue
		var s := _puntua(o, f, ob["pos"], 2.0, 0.8)
		if s < bs:
			bs = s
			mejor = {"k": "coger", "o": ob, "s": s}
	for pt in ([] if primera else puntos):
		var s := _puntua(o, f, pt["pos"], 2.6 if pt["k"] == "pieza" else 2.3, 0.72)
		if s < bs:
			bs = s
			mejor = {"k": pt["k"], "p": pt, "s": s}
	for e in escondites:
		var s := _puntua(o, f, (e["pos"] as Vector3) + Vector3(0, 0.6, 0), 1.9, 0.6)
		if s < bs:
			bs = s
			mejor = {"k": "esconderse", "e": e, "s": s}
	return mejor

func _puntua(o: Vector3, f: Vector3, p: Vector3, alcance: float, cos_min: float) -> float:
	var d := p - o
	var dist := d.length()
	if dist > alcance or dist < 0.05:
		return 99.0
	var c := f.dot(d / dist)
	if c < cos_min:
		return 99.0
	return dist * (1.0 + (1.0 - c) * 3.0)

func texto(obj: Dictionary) -> String:
	match String(obj.get("k", "")):
		"relato":
			return String(obj["txt"])
		"salir":
			return "SALIR"
		"coger":
			return "LEER" if OBJETOS[obj["o"]["id"]].get("nota", false) else "COGER"
		"esconderse":
			return "ESCONDERSE"
		"pieza":
			return "MOVER LAS AGUJAS" if obj["p"]["t"] == "reloj" else "MIRAR"
		"mirar":
			match String(obj["p"]["t"]):
				"Primer elemento", "Segundo elemento":
					return "USAR"
			return "MIRAR"
	return ""

func usar(obj: Dictionary) -> void:
	match String(obj.get("k", "")):
		"relato":
			juego.partida.relato.usar(obj)
		"salir":
			salir()
		"coger":
			_coger(obj["o"])
		"esconderse":
			esconderse(obj["e"])
		"pieza":
			_pieza(String(obj["p"]["t"]), obj["p"]["pos"])
		"mirar":
			_mirar(String(obj["p"]["t"]), obj["p"]["pos"])

func _coger(ob: Dictionary) -> void:
	var id := String(ob["id"])
	var info: Dictionary = OBJETOS[id]
	var n: Node3D = ob["nodo"]
	objetos.erase(ob)
	if not info.get("nota", false) and juego.get("evan") != null:
		juego.evan.mano.coger(n)
	ZarekSonido.en(self, "pagina" if info.get("nota", false) else "llaves", ob["pos"], -8.0, 8.0)
	n.queue_free()
	if info.get("nota", false):
		leer(id)
		if info.has("marca"):
			marcas[String(info["marca"])] = true
	else:
		_dar(id)
		juego.aviso(String(info.get("txt", "Lo guardas.")))
	if juego.get("partida") != null:
		juego.partida.guardar()

func _pieza(t: String, pos: Vector3) -> void:
	match t:
		"retrato":
			leer("retrato")
		"fotos", "fotos_ines":
			leer("fotos")
		"bocetos":
			leer("bocetos")
		"reloj":
			if marcas.get("reloj", false):
				juego.aviso("El reloj sigue marcando las cuatro. El péndulo se mueve solo.")
				return
			_reloj_hora = _reloj_hora % 12 + 1
			ZarekSonido.en(self, "tictac", pos, -6.0, 8.0, 1.3)
			if _reloj_hora == HORA_RETRATO:
				marcas["reloj"] = true
				ZarekSonido.en(self, "campana", pos, 0.0, 22.0, 0.8)
				_dar("llave del padre")
				juego.aviso("Las cuatro. El reloj las da, y la caja del péndulo se abre sola: dentro hay una llave. La llave del padre.")
			else:
				juego.aviso("Mueves las agujas. Ahora marcan las %s." % _hora_txt(_reloj_hora))

static func _hora_txt(h: int) -> String:
	return ["doce", "una", "dos", "tres", "cuatro", "cinco", "seis", "siete", "ocho", "nueve", "diez", "once", "doce"][h]

func _mirar(t: String, pos: Vector3) -> void:
	_mirar0(t, pos)
	if t in ["Cadenas", "Símbolos ocultos", "Primer elemento", "Segundo elemento"] and juego.get("partida") != null:
		juego.partida.guardar()

func _mirar0(t: String, pos: Vector3) -> void:
	match t:
		"Cadenas":
			if tiene("colgante de la madre"):
				juego.aviso("Nadie rompió estas cadenas. Alguien las abrió desde fuera, eslabón a eslabón, con unas manos pequeñas.")
			else:
				_dar("colgante de la madre")
				ZarekSonido.en(self, "cadenas", pos, -4.0, 12.0)
				juego.aviso("Nadie rompió estas cadenas: alguien las abrió desde fuera, con paciencia. Entre los eslabones hay un colgante de plata con una foto: una mujer joven que sonríe. Adela, antes. Lo guardas.")
		"El coche de la cena":
			if tiene("cámara de Abel"):
				juego.aviso("El coche. Nos dejó tirados aquella noche y nadie ha vuelto a por él.")
			else:
				_dar("cámara de Abel")
				ZarekSonido.en(self, "coche_puerta", pos, -4.0, 14.0)
				juego.aviso("El coche de aquella noche. En el asiento, la mochila de Abel y su cámara, con flash. La guardas.")
		"Símbolos ocultos":
			if tiene("cámara de Abel"):
				marcas["simbolos"] = true
				if _ocultas.has("simbolos"):
					(_ocultas["simbolos"] as Node3D).visible = true
				ZarekSonido.en(self, "camara", pos, -2.0, 12.0)
				juego.flash_camara()
				juego.aviso("El flash revela letras grabadas en la piedra: «OFRENDA · NOMBRE · LUZ». Y debajo: «la luz, solo al final».")
			else:
				juego.aviso("La piedra parece lisa, pero con la linterna brilla algo raro en las juntas. Como si hubiera algo escrito que no se ve.")
		"Primer elemento":
			if marcas.get("elemento1", false):
				juego.aviso("El colgante sigue en el hueco de la ofrenda. La piedra está caliente.")
			elif tiene("colgante de la madre"):
				marcas["elemento1"] = true
				llevo.erase("colgante de la madre")
				_actualizar_llevo()
				ZarekSonido.en(self, "impacto_metal", pos, -2.0, 18.0, 0.6)
				juego.aviso("Dejas el colgante de Adela en el hueco. Algo se mueve muy abajo, como una piedra enorme que se desplaza.")
			else:
				juego.aviso("Un pedestal con un hueco pequeño, del tamaño de una joya. «Algo que fuera suyo antes de entregarse».")
		"Segundo elemento":
			if marcas.get("elemento2", false):
				juego.aviso("La piedra de los Varne sigue hundida.")
			elif marcado("registros"):
				marcas["elemento2"] = true
				ZarekSonido.en(self, "golpe_madera", pos, 0.0, 18.0, 0.5)
				juego.aviso("«GREYWOOD» no está. Más abajo, casi borrado: «VARNE». Empujas la piedra y se hunde con un crujido. Algo responde desde la cámara del sello.")
			else:
				juego.aviso("Cientos de nombres grabados en la pared, unos encima de otros. Los últimos están contados. %s Después del 99 hay una piedra lisa." % (juego.partida.cuenta_almas() if juego.get("partida") else ""))
		_:
			juego.aviso(String(MIRAR.get(t, "")))

# ------------------------------------------------------------------------------------------------- escondites
func esconderse(e: Dictionary) -> void:
	var pl: AetherPlayerFP = juego.player
	escondido = e.duplicate()
	escondido["salida"] = pl.global_position
	escondido["yaw"] = pl.rotation.y
	var tipo := String(e["tipo"])
	pl.global_position = e["pos"]
	pl.altura_fija = true
	pl.head.position.y = float(ESCONDITE.get(tipo, 0.85))
	pl.speed_mult = 0.0
	pl.velocity = Vector3.ZERO
	for c in pl.get_children():
		if c is CollisionShape3D:
			c.disabled = true
	# mirando hacia donde estaba (hacia la sala)
	var v: Vector3 = escondido["salida"] - (e["pos"] as Vector3)
	pl.set_look(atan2(-v.x, -v.z), -0.05)
	_rendija.visible = tipo in ["armario", "cortina", "baul", "cama"]
	_rendija.set_meta("tipo", tipo)
	_rendija.queue_redraw()
	ZarekSonido.en(self, "cortina" if tipo == "cortina" else ("armario" if tipo in ["armario", "baul"] else "crujido"), e["pos"] + Vector3(0, 1, 0), -8.0, 10.0)
	if juego.get("partida") != null and juego.partida.jugando:
		juego.partida.consejo("aliento", "Mantén AGUANTAR para contener la respiración cuando él esté delante. Si te quedas sin aire, te oirá.")

func salir() -> void:
	if escondido.is_empty():
		return
	var pl: AetherPlayerFP = juego.player
	pl.global_position = escondido["salida"]
	pl.altura_fija = false
	pl.head.position.y = pl.eye_height
	pl.speed_mult = 1.0
	for c in pl.get_children():
		if c is CollisionShape3D:
			c.disabled = false
	ZarekSonido.en(self, "armario" if escondido["tipo"] in ["armario", "baul"] else "crujido", escondido["pos"] + Vector3(0, 1, 0), -10.0, 10.0)
	escondido = {}
	_rendija.visible = false

# ------------------------------------------------------------------------------------------------- notas
var extra_notas := {}   # recuerdos que salen al registrar muebles (GwRegistro)

## Una nota nueva (un recuerdo encontrado en un cajón): se guarda en NOTAS y se lee ya.
func nota_extra(id: String, titulo: String, texto: String) -> void:
	extra_notas[id] = [titulo, texto]
	leer(id)

func leer(id: String) -> void:
	var nota: Array = NOTAS[id] if NOTAS.has(id) else extra_notas.get(id, [])
	if nota.is_empty():
		return
	if not id in leidas:
		leidas.append(id)
	btn_notas.visible = juego.get("partida") == null     # con partida, las notas están en el DIARIO
	_lbl_titulo.text = String(nota[0])
	_lbl_texto.text = String(nota[1])
	panel.visible = true
	_rendija.visible = false
	_t_abierta = Time.get_ticks_msec()
	juego.player.frozen = true

func cerrar_nota() -> void:
	panel.visible = false
	_rendija.visible = not escondido.is_empty() and String(escondido["tipo"]) in ["armario", "cortina", "baul", "cama"]
	juego.player.frozen = false
	_t_cerrada = Time.get_ticks_msec()

## Recién cerrado el papel: el mismo toque que lo cierra (en el teléfono llega también como clic) no puede pulsar el
## botón de debajo y volver a abrirlo (parecía que el papel no se quitaba nunca).
var _t_cerrada := -10000
func recien_cerrada() -> bool:
	return Time.get_ticks_msec() - _t_cerrada < 450

func _lista_notas() -> void:
	if leidas.is_empty() or recien_cerrada():
		return
	# la siguiente de la lista cada vez que se toca
	var k := int(btn_notas.get_meta("k", -1)) + 1
	if k >= leidas.size():
		k = 0
	btn_notas.set_meta("k", k)
	leer(String(leidas[k]))

var _tw_llevo: Tween
func _actualizar_llevo() -> void:
	if lbl_llevo:
		# sale un momento al cambiar; lo demás del tiempo está en la pausa
		if _tw_llevo:
			_tw_llevo.kill()
		_tw_llevo = create_tween()
		lbl_llevo.modulate.a = 1.0
		_tw_llevo.tween_interval(5.0)
		_tw_llevo.tween_property(lbl_llevo, "modulate:a", 0.0, 1.0)
		lbl_llevo.text = "" if llevo.is_empty() else "Llevas: " + ", ".join(PackedStringArray(llevo.map(func(x): return String(x))))

func _ui() -> void:
	capa = CanvasLayer.new()
	capa.layer = 60
	add_child(capa)
	lbl_llevo = Label.new()
	lbl_llevo.position = Vector2(20, 146)
	lbl_llevo.size = Vector2(700, 60)
	lbl_llevo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_llevo.add_theme_font_size_override("font_size", 17)
	lbl_llevo.add_theme_color_override("font_color", Color(0.85, 0.78, 0.6))
	lbl_llevo.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	lbl_llevo.add_theme_constant_override("outline_size", 5)
	capa.add_child(lbl_llevo)
	btn_notas = Button.new()
	btn_notas.text = "NOTAS"
	btn_notas.add_theme_font_size_override("font_size", 19)
	btn_notas.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_notas.offset_left = -170
	btn_notas.offset_right = -18
	btn_notas.offset_top = 74
	btn_notas.offset_bottom = 122
	btn_notas.visible = false
	btn_notas.pressed.connect(_lista_notas)
	capa.add_child(btn_notas)
	# el papel: fondo oscuro, título y texto; se cierra tocando
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	capa.add_child(panel)
	# el fondo y el papel no se quedan el toque (si no, el panel que cierra no lo recibía nunca y en el teléfono el
	# papel no se podía quitar: la pantalla se quedaba ahí)
	var fondo := ColorRect.new()
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.color = Color(0.0, 0.0, 0.0, 0.78)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(fondo)
	var papel := ColorRect.new()
	papel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	papel.set_anchors_preset(Control.PRESET_CENTER)
	papel.offset_left = -430
	papel.offset_right = 430
	papel.offset_top = -235
	papel.offset_bottom = 235
	papel.color = Color(0.82, 0.77, 0.66)
	panel.add_child(papel)
	_lbl_titulo = Label.new()
	_lbl_titulo.position = Vector2(34, 22)
	_lbl_titulo.size = Vector2(792, 40)
	_lbl_titulo.add_theme_font_size_override("font_size", 26)
	_lbl_titulo.add_theme_color_override("font_color", Color(0.18, 0.12, 0.08))
	papel.add_child(_lbl_titulo)
	_lbl_texto = Label.new()
	_lbl_texto.position = Vector2(34, 70)
	_lbl_texto.size = Vector2(792, 350)
	_lbl_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_texto.add_theme_font_size_override("font_size", 19)
	_lbl_texto.add_theme_color_override("font_color", Color(0.12, 0.09, 0.07))
	papel.add_child(_lbl_texto)
	var pie := Label.new()
	pie.position = Vector2(34, 428)
	pie.size = Vector2(792, 30)
	pie.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pie.text = "toca para cerrar"
	pie.add_theme_font_size_override("font_size", 15)
	pie.add_theme_color_override("font_color", Color(0.35, 0.28, 0.2))
	papel.add_child(pie)
	panel.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			cerrar_nota())
	# la rendija del escondite: negro alrededor y una franja por donde se ve
	_rendija = Control.new()
	_rendija.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rendija.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rendija.visible = false
	_rendija.draw.connect(func():
		var r := _rendija.get_rect()
		var tipo := String(_rendija.get_meta("tipo", "armario"))
		var negro := Color(0, 0, 0, 0.94)
		if tipo == "cama" or tipo == "baul":
			var alto := r.size.y * (0.16 if tipo == "cama" else 0.1)
			var y0 := r.size.y * 0.5 - alto * 0.5
			_rendija.draw_rect(Rect2(0, 0, r.size.x, y0), negro)
			_rendija.draw_rect(Rect2(0, y0 + alto, r.size.x, r.size.y - y0 - alto), negro)
		else:
			var ancho := r.size.x * (0.09 if tipo == "armario" else 0.2)
			var x0 := r.size.x * 0.5 - ancho * 0.5
			_rendija.draw_rect(Rect2(0, 0, x0, r.size.y), negro)
			_rendija.draw_rect(Rect2(x0 + ancho, 0, r.size.x - x0 - ancho, r.size.y), negro))
	capa.add_child(_rendija)
	_actualizar_llevo()

func _unhandled_input(ev: InputEvent) -> void:
	if panel and panel.visible and ev is InputEventKey and ev.pressed and ev.keycode in [KEY_E, KEY_ESCAPE, KEY_SPACE]:
		cerrar_nota()
		get_viewport().set_input_as_handled()

## Con el papel abierto, cualquier toque de la pantalla lo cierra (también si otra capa se quedara el toque). El
## toque que lo abrió no cuenta (un cuarto de segundo de margen).
var _t_abierta := 0
func _input(ev: InputEvent) -> void:
	if panel == null or not panel.visible:
		return
	if ev is InputEventScreenTouch and (ev as InputEventScreenTouch).pressed and Time.get_ticks_msec() - _t_abierta > 250:
		cerrar_nota()
		get_viewport().set_input_as_handled()
