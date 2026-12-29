extends Node
class_name GwPreguntas
## LAS PREGUNTAS. Lo que Evan no entiende, escrito en el diario. Las pruebas están por la casa; con dos de ellas se puede contestar, y la respuesta la
## elige quien juega. Si falla, Evan dice qué no le cuadra y hay que esperar un poco o encontrar otra prueba. Acertar cambia algo en el juego: entender
## a quien te persigue sirve. Hay quien puede contestar la quinta antes de llegar a la despensa. O la séptima antes de la puerta de hierro.

const F := GwRelato.F
## id: [pregunta, desde qué fase, pruebas [[clave, lo que se sabe], …], respuestas, la buena, lo que escribe, lo que da, qué no cuadra si falla]
## Claves: «h:hecho», «n:papel leído», «m:misión», «f:fase» (se ha llegado a ella).
const LISTA := {
	"carta": ["¿Quién nos mandó la carta?", F.PUERTA, [["h:al_carta", "La carta no dice quién la firma. Ni de quién es la herencia."], ["n:borradores", "La misma carta, copiada treinta veces con letra de niño."], ["h:al_libreta", "La libreta de él tiene la misma letra."]],
		["Un notario del pueblo", "El hombre de la máscara", "Alguien que quería asustarnos"], 1, "No hay herencia. Hay una letra de niño, copiada hasta que pareció de mayor. Nos invitó él.", "Conoces su letra y sus costumbres: su recorrido, en el mapa", "Los borradores no los escribió nadie de fuera."],
	"dormido": ["¿Por qué caí yo el primero?", F.PUERTA, [["n:papel de Inés", "Inés: «Nos han echado algo en la comida. Tú eres el que más comió»."], ["h:mesa_sitios", "En mi sitio había dos platos. Solo repetí yo."], ["h:golpe", "La foto de Abel: un frasco junto a la olla, antes de que yo repitiera."]],
		["Había bebido de más", "Me golpearon", "Las pastillas las echaron entre el primer plato y el segundo"], 2, "Echaron las pastillas entre el primer plato y el segundo. Solo repetí yo. Me dormí con la boca llena, y por eso estoy vivo.", "No era cansancio. Aguantas más corriendo", "Todos comieron lo mismo. Pero no la misma cantidad."],
	"nosotros": ["¿Por qué me ata y no me mata?", F.TALLER, [["h:al_libreta", "«A los dos hermanos no los toque»."], ["h:al_dibujo", "Nos ha dibujado cenando. «La cena de los primos»."], ["h:clara", "Clara Varne se fue y se cambió el apellido. Mi abuela se llamaba Clara."], ["n:registros antiguos", "«Quiere a los que quedan de la familia, juntos, sobre la piedra»."]],
		["Le divierte tenernos vivos", "Somos de su familia, y nos quieren vivos", "Me confunde con otro"], 1, "Somos los últimos Varne. Lo de abajo solo cabe en los de nuestra sangre, y vivos. No me perdona: me guarda.", "Sabes que no te va a matar. Te sueltas antes de sus cuerdas", "A Tomás no lo ató. Algo tengo yo que él no tenía."],
	"ella": ["¿Quién es la mujer de arriba?", F.CUNA, [["n:diario de la madre", "«ADELA YA NO ESTÁ», con otra letra."], ["h:al_espejo", "«Estaba sonriendo. Yo no estaba sonriendo»."], ["m:cofre", "Adela lo escribió: «Va entrando despacio, como el frío»."]],
		["Una enferma a la que su hijo cuida", "Un fantasma", "Adela, y algo que la lleva puesta"], 2, "Adela está dentro. Lo que anda es otra cosa. La lleva puesta, como un abrigo.", "Ya sabes qué te toca cuando te toca: su marca te sube menos", "Come, y quema si la tocas. Los fantasmas no."],
	"olla": ["¿Por qué sabe mejor que anoche?", F.LLAVE, [["h:olla", "La olla sigue tibia. Y sigue llena."], ["n:mora1", "Rosa Mora: «Nunca había comido una carne así»."], ["h:carne", "Lo he visto echar algo dentro. A trozos."], ["n:carta de Elías", "Elías: «La niña pregunta. Le digo que su madre tiene hambre»."], ["h:verdad", "La despensa."]],
		["Porque tengo hambre", "Porque ha estado toda la noche al fuego", "Porque esa carne no la trajimos nosotros"], 2, "Esa carne no la trajimos nosotros. No voy a escribir de quién es. No voy a volver a probarla.", "Se te cierra el estómago: las vendas te curan más", "Trajimos una olla. Una. Y no se acaba."],
	"nino": ["¿Quién es el niño de la cuna?", F.CUNA, [["n:cuna", "14 · 7 · 24. «A las cuatro»."], ["h:al_informe", "El médico: «Falta de pulso. Camina y habla»."], ["h:al_medidas", "Once rayas en la pared. Y luego, nadie."], ["n:documentos del padre", "«Le cerré los ojos yo. Por la mañana lloraba en la cuna»."]],
		["Un hermano suyo, que murió", "Él. Nació muerto, y nadie se lo ha dicho", "El padre, de pequeño"], 1, "Es él. Nació muerto a las cuatro de la mañana y nadie se lo ha dicho. Por eso no se cansa. Por eso está frío.", "Lo miras de otra manera: tarda algo más en decidirse a perseguirte", "La cuna es de 1924. Las rayas, también."],
	"toques": ["¿Quién da los tres toques?", F.PUERTA, [["h:costumbre", "Yo contestaba con uno. Y ella, siempre, con dos: «duérmete»."], ["h:contesto", "He contestado con uno. No ha habido dos."], ["h:golpe", "3:10. Bajó sola, a por Tomás. No volvió a subir."], ["h:es_el", "El botón lo apretaba él."]],
		["Inés. Está viva", "Alguien que la oyó hacerlo, y no sabe cómo sigue", "Nadie. Es la radio, que está rota"], 1, "Quien aprieta el botón sabe los tres toques. No sabe los dos. Inés no se los habría saltado nunca.", "No te pilla por sorpresa: le ves venir y sales antes", "La radio funciona. Y ella habría contestado."],
	"parar": ["¿Cómo se la para?", F.CASA, [["n:registros del sello", "El padre: «En la casa el fuego solo lo espanta. Sobre el sello es distinto»."], ["n:mora4", "El abuelo de Elías: «Donde arde es sobre la piedra, en lo hondo»."], ["m:estelas", "Las estelas lo dicen igual, desde hace siglos."]],
		["Con fuego, en cualquier parte", "Con cadenas, como hizo el padre", "Con fuego, pero solo sobre la piedra"], 2, "El fuego la espanta. Sobre la piedra, la quema. Hay que hacer que venga.", "Sabes lo que haces: sobre la piedra se queda clavada más tiempo", "Ya se probó aquí arriba. No sirvió."],
}
var juego: Node3D
var partida: GwPartida
var re: GwRelato
var hechas := {}              # id → true
var _vistas := {}             # id → cuántas pruebas tenía la última vez que se avisó
var _fallo := {}              # id → [cuándo, con cuántas pruebas]
var _t := 3.0

func construir(j: Node3D, p: GwPartida, r: GwRelato) -> void:
	juego = j
	partida = p
	re = r

func sabe(id: String) -> bool:
	return hechas.has(id)

func _tiene(k: String) -> bool:
	var v := k.substr(2)
	match k.left(2):
		"h:":
			return re.hechos.has(v)
		"n:":
			return v in juego.historia.leidas
		"m:":
			return re.mis.hecha(v)
	return false

func pruebas(id: String) -> Array:
	return (LISTA[id][2] as Array).filter(func(x): return _tiene(x[0]))

func abiertas() -> Array:
	return LISTA.keys().filter(func(id): return not hechas.has(id) and re.fase >= int(LISTA[id][1]))

func puede(id: String) -> bool:
	return pruebas(id).size() >= 2 and espera(id) <= 0.0

## Tras equivocarse: minuto y medio, o una prueba más.
func espera(id: String) -> float:
	if not _fallo.has(id) or pruebas(id).size() > int(_fallo[id][1]):
		return 0.0
	return maxf(0.0, float(_fallo[id][0]) + 90.0 - partida.tiempo)

func contesta(id: String, i: int) -> bool:
	if i != int(LISTA[id][4]):
		_fallo[id] = [partida.tiempo, pruebas(id).size()]
		partida.vibrar(80, 0.8)
		return false
	hechas[id] = true
	partida.vibrar(140, 0.9)
	ZarekSonido.en(juego, "gw_saber" if ZarekSonido.hay("gw_saber") else "pagina", juego.player.camera.global_position, -6.0, 8.0)
	match id:
		"dormido":
			re.hechos["aire"] = true
		"carta":
			partida.acecho.visto = maxf(partida.acecho.visto, float(GwAcecho.NIVELES[mini(1, GwAcecho.NIVELES.size() - 1)]))
	partida.guardar()
	return true

func tick(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or not partida.activa() or partida.preso:
		return
	_t = 1.2
	for id in abiertas():
		var n := pruebas(id).size()
		var antes := int(_vistas.get(id, 0))
		if n <= antes:
			continue
		_vistas[id] = n
		if n >= 2 and antes < 2:
			ZarekSonido.en(juego, "gw_ata", juego.player.camera.global_position, -9.0, 8.0)
			partida.renglon("Ya puedo contestar: %s" % LISTA[id][0], 5.0)
			partida.diario.llama()
			partida.consejo("preguntas", "En el DIARIO, en PREGUNTAS, está lo que vas atando. Cuando tengas dos pruebas, contesta tú.")
		elif antes > 0 or n == 1:
			ZarekSonido.en(juego, "gw_ata", juego.player.camera.global_position, -15.0, 8.0, 0.85)
			partida.renglon("Una prueba: %s" % LISTA[id][0], 3.6)
		return

func estado() -> Dictionary:
	return {"h": hechas.keys(), "v": _vistas.duplicate(), "f": _fallo.duplicate()}

func aplicar(s: Dictionary) -> void:
	hechas.clear()
	for k in s.get("h", []):
		hechas[String(k)] = true
	_vistas = (s.get("v", {}) as Dictionary).duplicate()
	_fallo = (s.get("f", {}) as Dictionary).duplicate()
