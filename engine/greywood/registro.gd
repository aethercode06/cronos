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
	"dibujo de Damian": ["Dibujo infantil", "Un dibujo con ceras, de niño. Una casa, una mujer muy alta en el sótano con la boca abierta y un niño pequeño dándole de comer con una cuchara.\n\nDebajo, con letras torcidas: «MAMÁ TIENE HAMBRE».", "Antigua habitación de Damian"],
	"receta de la madre": ["Receta médica (1979)", "Clorpromazina, para la señora Greywood. Dosis alta.\n\nEl médico apuntó en el reverso: «Insiste en que hay otra persona dentro de ella que no la deja dormir. Recomiendo ingreso. El marido se niega: dice que la casa la necesita.»", "Habitación de los padres"],
	"recorte de 1994": ["Recorte de periódico (1994)", "«Tercera desaparición en el bosque de Greywood. Una excursionista de 22 años salió del sendero norte y no volvió. La policía da por cerrada la búsqueda.»\n\nAlguien ha rodeado con tinta roja la casa que se ve al fondo de la foto.", "Oficina del padre"],
	"foto de 1981": ["Fotografía (verano de 1981)", "Damian de niño, sonriendo, con un perro en brazos delante del porche. Detrás, en una ventana de arriba, una mujer mira hacia la cámara.\n\nEn el reverso: «Antes de que mamá cambiara».", ""],
	"borrador de Maya": ["Carta de Maya (borrador)", "«Evan: no te enfades. He encontrado la casa de los rumores, la de las desapariciones. Voy a hacer las fotos y vuelvo el domingo.\n\nSi no vuelvo…» La frase está tachada. Debajo: «Voy a volver. Te debo una cena.»", ""],
	"libreta de Damian": ["Libreta de Damian", "Listas con letra apretada:\n«lunes: carne. martes: nada (castigada). miércoles: velas nuevas abajo. jueves: lavarla.»\n\nEn la última página: «Mamá dice que la chica de las fotos huele a familia. Mamá dice que con ella ya no tendrá frío.»", "Taller de Damian"],
	"hoja del diario": ["Hoja arrancada", "Una hoja del diario de la madre, doblada muchas veces:\n\n«Hoy me he visto en el espejo del baño y estaba sonriendo. Yo no estaba sonriendo.»", ""],
	"telegrama de 1902": ["Telegrama (1902)", "«LLEGAMOS VIERNES STOP LA CASA ESTÁ BENDECIDA STOP NO HAGÁIS CASO DE LO QUE DICEN EN EL PUEBLO STOP».", "Biblioteca"],
	"partitura": ["Partitura sin título", "Una nana escrita a mano. Encima de cada nota, con otra tinta, alguien ha escrito sílabas:\n\n«duer-me, duer-me, que e-lla su-be, que e-lla can-ta, que no ba-jes».", ""],
	"nota del padre": ["Nota del padre a Damian", "«Hijo: si un día la voz te pide que bajes a tu madre al sello, no lo hagas. No quiere volver a dormir. Quiere salir. Y para salir necesita a alguien de nuestra sangre ahí abajo.»", "Oficina del padre"],
	"cinta de la madre": ["Casete con etiqueta", "Una cinta de casete con la letra de la madre en la etiqueta: «Sesión 4 — no escuchar de noche».\n\nLa cinta está sacada y enredada, como si alguien hubiera tirado de ella hasta romperla.", ""],
	"carta del banco": ["Aviso de embargo (1987)", "Un aviso de embargo a nombre de los Greywood. Nadie lo abrió nunca.\n\nEn el sobre, con lápiz: «Que vengan. Que bajen. Ella tiene hambre.»", ""],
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
