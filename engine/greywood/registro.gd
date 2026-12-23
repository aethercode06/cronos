extends Node
class_name GwRegistro
## Registrar los muebles de GREYWOOD: cómodas, cajoneras, mesillas, escritorios, armarios, aparadores y baúles.
## USAR delante → REGISTRAR: se abre de verdad el cajón, la puerta o la tapa del modelo (ZarekRegistro.abrir, el
## mismo de Zarek: busca la pieza «drawer/door/lid», su bisagra y su frente) y, al rato, lo que hay dentro:
## - RECUERDOS de la familia (cartas, fotos, recortes, recetas, dibujos): cuentan la historia de la casa, de la
##   madre, de Damian y de Maya; se guardan en NOTAS.
## - cosas sin importancia que dicen mucho (dientes de leche, fotos con las caras raspadas, «no bajes» cien veces);
## - y a veces un susto (más cuanto más alto está el miedo).
## Cada mueble se registra una vez.

const TIPOS := ["nightstand", "commode", "drawer", "dresser", "desk", "cabinet", "wardrobe", "armario", "chest",
	"trunk", "bureau", "sideboard", "cupboard", "vanity"]

# recuerdos: id → [título, texto, sala donde aparece antes (o "")]
const RECUERDOS := {
	"dibujo de Damian": ["Dibujo infantil", "Un dibujo con ceras, de niño. Una mesa muy larga, un niño pequeño y una mujer altísima que le da una cuchara. El niño es gris. En el dibujo de al lado ya tiene color.\n\nDebajo, con letras torcidas: «LA SOPA DE MAMÁ».", "Antigua habitación de Damian"],
	"receta de la madre": ["Informe del médico (1931)", "«El niño presenta frialdad, falta de pulso y manchas en la espalda propias de…» La frase está tachada.\n\n«No tiene explicación. Camina y habla. Volveré el jueves con un compañero.»\n\nNo hay más informes. En el cajón está su maletín.", "Habitación de los padres"],
	"recorte de 1994": ["Recorte de periódico (1994)", "«Tercera desaparición en el bosque de Greywood. La familia de la víctima asegura no conocerla de nada. “Aquí no vivía ninguna chica”, repite la madre.»\n\nAlguien ha rodeado con tinta roja la palabra «conocerla».", "Oficina del padre"],
	"foto de 1981": ["Fotografía (1931)", "El pueblo entero delante de la iglesia, con nieve hasta las rodillas. Todos están en los huesos.\n\nEn el reverso: «El invierno en que Adela nos dio de comer a todos». Hay cuarenta y una personas. Alguien ha ido poniendo una cruz encima de cada una.", ""],
	"carta de Nora": ["Una lista de Nora", "«Explicaciones posibles:\n1. Intoxicación. (Los cuatro. Vale.)\n2. Sonambulismo. (¿Los cuatro?)\n3. Tomás nos gasta una broma. (Ojalá.)\n4.»\n\nEl cuatro está vacío. Lo ha repasado tantas veces que el papel se ha roto.", ""],
	"libreta de Damian": ["Libreta de Damian", "Listas con letra apretada:\n«lunes: carne. martes: nada. miércoles: velas no, a mamá no le gustan. jueves: lavarla.»\n\nEn la última página: «Han venido cinco. Mamá dice que solo hace falta una. Los otros vuelven solos.»", "Taller de Damian"],
	"hoja del diario": ["Hoja arrancada", "Una hoja del diario de la madre, doblada muchas veces:\n\n«Hoy me he visto en el espejo del baño y estaba sonriendo. Yo no estaba sonriendo.»", ""],
	"telegrama de 1902": ["Telegrama (1921)", "«HIJA STOP NO DEJES QUE CONSTRUYA AHÍ STOP SI YA HA CONSTRUIDO CANTA TODAS LAS NOCHES STOP NO SE LO CUENTES STOP TU MADRE».", "Biblioteca"],
	"partitura": ["Partitura sin título", "Una nana escrita a mano. Encima de cada nota, con otra tinta, alguien ha escrito sílabas:\n\n«duer-me, duer-me, no-hay-na-die, no-hay-luz, no-hay-puer-ta».", ""],
	"nota del padre": ["Nota del padre a Damian", "«Hijo: la he encadenado abajo. No es tu madre. No le des la mano, no la mires, y sobre todo no la sueltes, aunque te lo pida llorando.\n\nY perdóname por lo del catorce de julio. Debí enterrarte.»\n\nLa última frase está rodeada muchas veces, con un signo de interrogación.", "Oficina del padre"],
	"cinta de la madre": ["Una cuchara", "Una cuchara de plata, pequeña, de niño. Está mordida por el borde.\n\nEn el mango, grabado: «D. 1924». Y al otro lado, arañado con un clavo: «ya no me sabe a nada más».", ""],
	"carta del banco": ["Aviso de embargo (1958)", "Un aviso de embargo a nombre de los Greywood. Nadie lo abrió nunca.\n\nEn el sobre, con lápiz: «Que vengan. Los invitamos a cenar.»", ""],
}

const NADA := [
	"Ropa doblada que huele a humedad. Debajo, un rosario roto.",
	"Cubiertos de plata, negros de óxido.",
	"Facturas de los años ochenta sin abrir.",
	"Un sobre con dientes de leche. Demasiados para un solo niño.",
	"Un mechón de pelo largo atado con un lazo rojo.",
	"Frascos de pastillas vacíos. Alguien ha rascado el nombre de todas las etiquetas.",
	"Velas a medio gastar y una caja de cerillas húmedas.",
	"Nada. Solo polvo y una cucaracha que huye de la luz.",
	"Sábanas amarillentas, cortadas a tijera en tiras largas.",
	"Fotos de familia. A todas les han raspado la cara de la madre.",
	"Un cuaderno de colegio con la misma frase escrita cien veces: «no bajes».",
	"Guantes de mujer, muy pequeños, rígidos de algo que se secó hace años.",
	"Una caja de música rota. Al moverla suena una sola nota.",
	"Cartas de amor del padre, atadas con un cordel. La última dice «perdóname».",
	"Llaves viejas que no abren nada de esta casa.",
	"Un camisón blanco, rasgado por la espalda.",
]

const SUSTOS := [
	"¡Algo salta de dentro y se escabulle por el suelo! …Una rata. Solo era una rata.",
	"Dentro hay una muñeca de porcelana boca abajo. Al girarla, los ojos se abren solos.",
	"Al abrirlo, desde dentro, alguien golpea dos veces la madera. No hay nadie.",
	"Un puñado de pelo negro, largo y húmedo. Todavía está caliente.",
	"Arañazos por dentro de la puerta. Como si alguien hubiera estado encerrado aquí.",
]

var juego: Node
var muebles: Array = []    # {nodo, centro: Vector3, hecho, tipo}
var _rng := RandomNumberGenerator.new()
var _ocupado := false
var encontrados: Array = []
var registros := 0
var _nadas: Array = []
var _sustos: Array = []

func construir(j: Node) -> void:
	juego = j
	_rng.randomize()
	_nadas = NADA.duplicate()
	_nadas.shuffle()
	_sustos = SUSTOS.duplicate()
	_sustos.shuffle()
	if juego.interior == null:
		return
	for par in juego.interior.piezas_nodos:
		var n: Node3D = par[0]
		if not is_instance_valid(n) or n.scene_file_path == "":
			continue
		var m := n.scene_file_path.get_file().get_basename().to_lower()
		var vale := false
		for t in TIPOS:
			if t in m:
				vale = true
		if not vale:
			continue
		var ab := _caja(n)
		if ab.size.y < 0.35 or ab.size.y > 2.6:
			continue
		muebles.append({"nodo": n, "centro": ab.get_center(), "alto": ab.size.y, "hecho": false, "sala": String(par[1].get("sala", ""))})
	print("GW registro: %d muebles para registrar" % muebles.size())

func _caja(n: Node3D) -> AABB:
	var ab := AABB()
	var primero := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null:
			continue
		var b := g.global_transform * g.mesh.get_aabb()
		ab = b if primero else ab.merge(b)
		primero = false
	return ab

func buscar(cam: Camera3D) -> Dictionary:
	if _ocupado:
		return {}
	var o := cam.global_position
	var f := -cam.global_transform.basis.z
	var mejor := {}
	var bs := 99.0
	for x in muebles:
		if x["hecho"]:
			continue
		var c: Vector3 = x["centro"]
		var d := o.distance_to(c)
		if d > 2.0:
			continue
		var dot := f.dot((c - o).normalized())
		if dot < 0.72:
			continue
		var s := d * (2.0 - dot) + 0.2
		if s < bs:
			bs = s
			mejor = {"s": s, "x": x}
	return mejor

func texto(_o: Dictionary) -> String:
	return "REGISTRAR"

func usar(o: Dictionary) -> void:
	var x: Dictionary = o["x"]
	if x["hecho"] or _ocupado:
		return
	_ocupado = true
	var cam: Camera3D = juego.player.camera
	var reg := {"nodo": x["nodo"], "pos": x["centro"], "tam": Vector3.ONE, "tipo": "cajon", "ruido": "", "hecho": false, "botin": ""}
	if juego.get("evan") != null:
		var hacia: Vector3 = (x["centro"] as Vector3) - cam.global_position
		juego.evan.mano.toca(cam.global_position + hacia.normalized() * maxf(0.45, hacia.length() - 0.28), 1.5)
	var tipo := ZarekRegistro.abrir(juego.interior, reg, cam.global_position)
	x["hecho"] = true
	var c: Vector3 = x["centro"]
	match tipo:
		"cajon":
			ZarekSonido.en(juego, "cajon_abrir", c, -6.0, 12.0, randf_range(0.9, 1.1))
		"puerta":
			ZarekSonido.en(juego, "armario", c, -6.0, 12.0, randf_range(0.9, 1.1))
		"tapa":
			ZarekSonido.en(juego, "puerta_crujido", c, -8.0, 12.0, 1.3)
		_:
			ZarekSonido.en(juego, "impacto_mueble", c, -12.0, 10.0, 1.1)
	if juego.damian:
		juego.damian.oir(c, 5.0)
	await get_tree().create_timer(0.75).timeout
	_ocupado = false
	registros += 1
	_resultado(x)

func _resultado(x: Dictionary) -> void:
	var c: Vector3 = x["centro"]
	var miedo: float = juego.terror.miedo if juego.terror else 30.0
	if juego.get("partida") != null and juego.partida.botin():
		return
	if juego.get("partida") != null and juego.partida.noche.activa:
		# la primera noche los cajones no cuentan nada: solo lo que hay
		juego.aviso("Nada que me sirva para salir." if _nadas.is_empty() else String(_nadas.pop_back()))
		return
	# primero los recuerdos de esa sala; luego, de vez en cuando, cualquiera que falte
	var rec := ""
	for id in RECUERDOS:
		if not id in encontrados and String(RECUERDOS[id][2]) == String(x["sala"]):
			rec = id
			break
	if rec == "" and _rng.randf() < 0.4:
		for id in RECUERDOS:
			if not id in encontrados and String(RECUERDOS[id][2]) == "":
				rec = id
				break
	if rec != "":
		encontrados.append(rec)
		ZarekSonido.en(juego, "pagina", c, -8.0, 6.0)
		var h = juego.historia
		if h:
			h.nota_extra(rec, String(RECUERDOS[rec][0]), String(RECUERDOS[rec][1]))
		else:
			juego.aviso(String(RECUERDOS[rec][1]))
		return
	# un susto (más probable con miedo)
	if not _sustos.is_empty() and _rng.randf() < 0.08 + miedo / 400.0:
		var t: String = _sustos.pop_back()
		ZarekSonido.en(juego, "susto", c, -2.0, 10.0)
		if juego.terror:
			juego.terror._susto(1.0)
		elif juego.evan:
			juego.evan.asustar(1.0)
		juego.aviso(t)
		return
	if _nadas.is_empty():
		juego.aviso("Nada que sirva.")
	else:
		juego.aviso(String(_nadas.pop_back()))
