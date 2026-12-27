extends Node3D
class_name GwHistoria
## Lo que se hace en GREYWOOD además de andar: coger y leer papeles, mirar lo que cuenta la casa y esconderse.
## Los papeles son un extra: lo importante de la historia se ve (relato.gd y sus partes). Lo que lleva Evan encima con
## nombre propio (llaves, la cámara) está en `llevo`; las llaves abren las puertas de GwPuertas.

## Los papeles sueltos por la casa: modelo y si va tumbado.
const OBJETOS := {
	"llave de la torre": {"m": "res://zarek/objetos/llave_antigua.glb", "tumbar": true, "txt": "Una llave larga con una etiqueta: «Torre»."},
	"diario de la madre": {"m": "res://zarek/objetos/obj_old_book_2.glb", "nota": true},
	"registros antiguos": {"m": "res://zarek/objetos/obj_museums_old_book_1767.glb", "nota": true},
	"borradores": {"m": "res://zarek/objetos/obj_envelope.glb", "tumbar": true, "nota": true},
	"registros del sello": {"m": "res://zarek/objetos/obj_old_book_4.glb", "nota": true},
}

const NOTAS := {
	"cuna": ["La cuna", "Una cuna de madera, con la sábana todavía puesta.\n\nEn el cabecero, grabado a navaja y con mucho cuidado:\n\nDAMIAN\n14 · 7 · 24\n\nSi nació en 1924… no puede ser. El hombre que anda por esta casa no tiene cien años."],
	"laboratorio": ["Cómo se hace una foto",
		"Una hoja clavada en la tapa del baúl, con letra de niño y manchas de líquido:\n\n«Solo con la luz roja.\n\nPrimero el metol, hasta que salgan las caras.\nLuego el vinagre, para que se queden quietas.\nAl final la sal, para que no se vayan nunca.»"],
	"documentos del padre": ["Carta del padre, sin enviar", "«Me casé con Adela Varne en el 21 y levanté esta casa para ella. Lloró al ver dónde ponía los cimientos. Nunca me dijo por qué.\n\nAhora lo sé. Las mujeres de su familia llevan trescientos años bajando a echar leña a un fuego, ahí debajo, para que algo no despierte. Adela enfermó. Nadie bajó.\n\nEsa noche nació el niño. No puedo escribir cómo nació. Le cerré los ojos yo.\n\nPor la mañana lloraba en la cuna. Y mi mujer no ha vuelto a parpadear.»\n\nAl pie, con letra de niño: «Papá, no le digas esas cosas a mamá.»"],
	"diario de la madre": ["Diario de la madre", "«11 de julio. Fiebre. No he podido bajar la leña.»\n\n«13 de julio. El humo ya no sale por las piedras. Abajo hay alguien despierto.»\n\n«14 de julio, las cuatro. No llora. No llora.»\n\n«Más tarde. He bajado. La abuela decía: nunca le pidas nada, siempre dice que sí. Ha dicho que sí.»\n\n«Septiembre. Damian ha engordado. Solo quiere una cosa de comer.»\n\nLas páginas siguientes están arrancadas. En la última, con otra letra y la pluma clavada en el papel:\n\n«ADELA YA NO ESTÁ»"],
	"registros antiguos": ["El libro de las guardianas", "1767, escrito a mano. «En el claro de las piedras atamos a AZMORETH, que entra en los cuerpos por donde lo llaman. Lo bajamos donde no hay luz y le pusimos un fuego encima. Mientras arda, duerme.»\n\nDebajo, una lista de mujeres, madre e hija, madre e hija: las que llevan la leña. La última línea, con tinta más joven: Adela VARNE.\n\nY dos reglas, repetidas en cada página: «Que no se apague. Nunca le pidas nada.»\n\nY una tercera, tachada y vuelta a escribir: «Solo cabe en los de nuestra sangre, y vivos. En los demás se pudre. En un muerto no hay puerta.»\n\nMás abajo, a lápiz, otra mano: «Quiere a los que quedan de la familia, juntos, sobre la piedra, antes de que amanezca.»"],
	"borradores": ["Una carta copiada muchas veces", "La misma carta, veinte o treinta veces, con letra de niño que intenta parecer de mayor:\n\n«Estimados señores Evan e Inés: les comunico que han eredado…»\n\n«…que han heredado una casa. Vengan pronto a verla. Pueden traer amigos.»\n\nEn el margen de la última, con otra letra, muy fina: «Bien, hijo. Ahora échala.»\n\nNo hay ningún notario. Nos escribió él."],
	"registros del sello": ["Cómo se acaba", "Una hoja del padre, a máquina:\n\n«En la casa el fuego solo lo espanta: se mete más adentro. Sobre el sello es distinto. Ahí está medio fuera de ella, buscando lo suyo, y ahí arde.\n\nHay que llevarla hasta la piedra. Hay que tenerlo todo empapado antes. Y después encender la hoguera de las guardianas, y que no se apague.»\n\nMás abajo, a lápiz: «La he encadenado en vez de eso. No puedo. Es Adela. Todavía tiene su cara.»\n\nY al final, con letra de niño: «Yo la solté.»"],
}

## Lo que se mira (marcas del plano) y no se coge.
const MIRAR := {
	"Máscaras de Damian": "Máscaras cosidas a mano con piel y arpillera. Cada una tiene un nombre escrito por dentro.",
	"Círculo de piedras": "Piedras viejas clavadas en círculo. En el centro, la tierra está quemada desde hace siglos.",
	"Cadenas": "Nadie rompió estas cadenas. Alguien las abrió desde fuera, eslabón a eslabón, con unas manos pequeñas.",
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
		_poner_objeto(String(id), Vector3(float(pa[0]), float(pa[1]), float(pa[2])), float(s["r"]))
	_poner_objeto("borradores", Vector3(-9.083, 5.166, -8.61), -0.4)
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
			if MIRAR.has(t):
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
	["res://zarek/terror/aranazos_1.png", "1", Vector2(6.6, 3.2), Vector2(0, -1), 1.0, 1.4, 1.0],
	["res://zarek/terror/manos_sangre.png", "-1", Vector2(8.0, 5.0), Vector2(0, 1), 1.7, 1.3, 1.2],
	["res://zarek/terror/aranazos_2.png", "-1", Vector2(10.0, 5.0), Vector2(1, 0), 1.4, 1.6, 0.9],
	["res://zarek/terror/simbolo_ritual.png", "-2", Vector2(-0.5, -20.0), Vector2(-1, 0), 2.2, 2.2, 1.7],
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
		return false
	return bool(marcas.get(m, false))

func _dar(cosa: String) -> void:
	if not cosa in llevo:
		llevo.append(cosa)
	_actualizar_llevo()

# ------------------------------------------------------------------------------------------------- buscar / usar
func buscar(cam: Camera3D) -> Dictionary:
	if not escondido.is_empty():
		if juego.get("partida") != null and juego.partida.aguanta.activo:
			return {}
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
		var s := _puntua(o, f, pt["pos"], 2.3, 0.72)
		if s < bs:
			bs = s
			mejor = {"k": pt["k"], "p": pt, "s": s}
	var urge: bool = juego.get("partida") != null and juego.partida.acosado()
	for e in escondites:
		if not GwGuaridas.vale(e):
			continue
		var s := _puntua(o, f, (e["pos"] as Vector3) + Vector3(0, 0.6, 0), 1.9, 0.6)
		if urge:         # con él detrás, primero esconderse y luego ya se registran cajones
			s *= 0.35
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
		"mirar":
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
			if juego.get("partida") != null and juego.partida.relato.miedo and juego.partida.relato.miedo.cerrado(obj["e"]["pos"]):
				juego.aviso("Ahí no. Ahí no me vuelvo a meter.")
				return
			esconderse(obj["e"])
		"mirar":
			juego.aviso(String(MIRAR.get(String(obj["p"]["t"]), "")))

func _coger(ob: Dictionary) -> void:
	var id := String(ob["id"])
	var info: Dictionary = OBJETOS[id]
	var n: Node3D = ob["nodo"]
	objetos.erase(ob)
	if not info.get("nota", false) and juego.get("evan") != null:
		juego.evan.mano.coger(n)
	if juego.get("partida") != null:
		juego.partida.nota("coge")
	ZarekSonido.en(self, "pagina" if info.get("nota", false) else "llaves", ob["pos"], -8.0, 8.0)
	n.queue_free()
	if info.get("nota", false):
		leer(id)
	else:
		_dar(id)
		juego.aviso(String(info.get("txt", "Lo guardas.")))
	if juego.get("partida") != null:
		juego.partida.guardar()

# ------------------------------------------------------------------------------------------------- escondites
## Cuánto se ve por debajo de la cama o de la mesa (parte del alto de la pantalla).
var rendija_k := 0.3:
	set(v):
		rendija_k = v
		if _rendija:
			_rendija.queue_redraw()

func esconderse(e: Dictionary) -> void:
	rendija_k = 0.3
	var pl: AetherPlayerFP = juego.player
	escondido = e.duplicate()
	escondido["salida"] = pl.global_position
	escondido["yaw"] = pl.rotation.y
	if e.has("frente") and absf((e["frente"] as Vector3).y - pl.global_position.y) < 0.6:      # de un armario se sale por delante
		escondido["salida"] = Vector3((e["frente"] as Vector3).x, pl.global_position.y, (e["frente"] as Vector3).z)
	var tipo := String(e["tipo"])
	pl.global_position = e["pos"]
	if tipo == "cama" and e.has("caja"):      # se queda por el lado por el que ha entrado
		var q: Vector3 = juego.partida.guaridas._dentro(e["caja"], escondido["salida"])
		pl.global_position = Vector3(q.x, (e["pos"] as Vector3).y, q.z)
	pl.altura_fija = true
	pl.head.position.y = float(e.get("ojo", ESCONDITE.get(tipo, 0.85)))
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
		juego.partida.relato.miedo.al_esconderse(e)
		if tipo == "cama":
			juego.partida.consejo("debajo", "Aquí debajo puedes arrastrarte con el mando. Si se agacha a mirar, vete al otro lado.")
		else:
			juego.partida.consejo("dentro", "Quieto. Si se para delante a escuchar, no muevas la vista: hasta la ropa hace ruido.")
		juego.partida.vibrar(55, 0.7)

func salir() -> void:
	if escondido.is_empty():
		return
	if OS.get_environment("SU_VER") != "":
		print_stack()
	var pl: AetherPlayerFP = juego.player
	pl.global_position = escondido["salida"]
	if juego.get("madre") != null and juego.madre:
		juego.madre.huele(escondido["salida"], escondido["pos"])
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

const HUECO_PAPEL := Vector2(930, 446)
func leer(id: String) -> void:
	var nota: Array = NOTAS[id] if NOTAS.has(id) else extra_notas.get(id, [])
	if nota.is_empty():
		return
	if not id in leidas:
		leidas.append(id)
	btn_notas.visible = juego.get("partida") == null     # con partida, las notas están en el DIARIO
	_lbl_titulo.text = String(nota[0])
	_lbl_texto.text = String(nota[1])
	# cada papel, con la letra de quien lo escribió
	var de := (id + " " + String(nota[0])).to_lower()
	var impreso := false
	for q in ["document", "registro", "placa", "instrucc", "laborator", "cuna", "recorte", "periódico"]:
		impreso = impreso or q in de
	var fu: Font = GwArte.ines() if "inés" in de else (GwArte.letra() if impreso else GwArte.mano())
	_lbl_texto.add_theme_font_override("font", fu)
	# la de Inés es de trazo fino: se repasa con su misma tinta para que se lea
	_lbl_texto.add_theme_constant_override("outline_size", 2 if fu == GwArte.ines() else 0)
	_lbl_texto.add_theme_color_override("font_outline_color", Color(0.12, 0.09, 0.07))
	GwArte.ajusta(_lbl_texto, int((32 if fu == GwArte.ines() else 34) * (float(juego.partida.ajustes.v.get("letra", 1.0)) if juego.get("partida") != null and juego.partida.ajustes else 1.0)), 17, HUECO_PAPEL)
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
	var papel := TextureRect.new()
	papel.texture = GwArte.tex("hoja")
	papel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	papel.modulate = Color(0.93, 0.93, 0.93)
	papel.rotation = -0.008
	papel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	papel.set_anchors_preset(Control.PRESET_CENTER)
	papel.offset_left = -545
	papel.offset_right = 545
	papel.offset_top = -318
	papel.offset_bottom = 318
	panel.add_child(papel)
	_lbl_titulo = Label.new()
	_lbl_titulo.position = Vector2(78, 38)
	_lbl_titulo.size = Vector2(930, 52)
	_lbl_titulo.add_theme_font_size_override("font_size", 38)
	_lbl_titulo.add_theme_color_override("font_color", Color(0.18, 0.12, 0.08))
	papel.add_child(_lbl_titulo)
	_lbl_texto = Label.new()
	_lbl_texto.position = Vector2(78, 100)
	_lbl_texto.size = Vector2(930, 446)
	_lbl_texto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lbl_texto.add_theme_font_size_override("font_size", 19)
	_lbl_texto.add_theme_color_override("font_color", Color(0.12, 0.09, 0.07))
	papel.add_child(_lbl_texto)
	var pie := Label.new()
	pie.position = Vector2(78, 562)
	pie.size = Vector2(700, 34)
	pie.text = "toca para cerrar"
	pie.add_theme_font_override("font", GwArte.mano())
	pie.add_theme_font_size_override("font_size", 24)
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
			var alto := r.size.y * (rendija_k if tipo == "cama" else 0.12)
			var y0 := r.size.y * (0.56 if tipo == "cama" else 0.5) - alto * (0.62 if tipo == "cama" else 0.5)
			_rendija.draw_rect(Rect2(0, 0, r.size.x, y0), negro)
			_rendija.draw_rect(Rect2(0, y0 + alto, r.size.x, r.size.y - y0 - alto), negro)
			for i in 6:      # el borde, en penumbra
				var g := Color(0, 0, 0, 0.55 - i * 0.09)
				_rendija.draw_rect(Rect2(0, y0 + i * 6, r.size.x, 6), g)
				_rendija.draw_rect(Rect2(0, y0 + alto - (i + 1) * 6, r.size.x, 6), g)
		else:
			var ancho := r.size.x * (0.15 if tipo == "armario" else 0.2)
			var x0 := r.size.x * 0.5 - ancho * 0.5
			_rendija.draw_rect(Rect2(0, 0, x0, r.size.y), negro)
			_rendija.draw_rect(Rect2(x0 + ancho, 0, r.size.x - x0 - ancho, r.size.y), negro)
			for i in 6:
				var g := Color(0, 0, 0, 0.55 - i * 0.09)
				_rendija.draw_rect(Rect2(x0 + i * 6, 0, 6, r.size.y), g)
				_rendija.draw_rect(Rect2(x0 + ancho - (i + 1) * 6, 0, 6, r.size.y), g))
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
