extends Node3D
class_name GwRelato
## LA NOCHE DE EVAN. La historia del juego, de principio a fin (documento «GREYWOOD: La cena»):
## Evan despierta en un armario con un papel de su hermana en la mano. Los otros cuatro ya están muertos y él no lo sabe.
## Motivo de todo: encontrar a mi hermana y salir vivos de aquí.
##   1 EL ARMARIO  papel de Inés, linterna, radio, la puerta encadenada
##   2 TOMÁS       la llave del cinto de Damian, el cuarto de tortura, la cizalla, los tres eslabones
## Cada fase tiene su frase, su porqué y dos pistas (PASOS). Lo que se toca sale de `puntos()`; lo que se hace con el dedo
## en la cadena, de corte.gd; los retratos que miran, de ojos.gd. Damian y la madre están siempre en la casa (`vivir`).
## Con `activa`, la historia de antes no existe: ni sus objetos, ni sus notas, ni sus sistemas.

enum F { NO, ARMARIO, SALIR, MESA, RADIO, PUERTA, LLAVE, TALLER, CORTAR, ROTA, BOSQUE, VUELTA, POZO, AGUA, CASA, FLASH, CAJA, CUNA, ABRIR, TORRE, LUZ, REVELAR, INES,
	GENERADOR, BATERIA, LLENAR, ARRANCA, JUEGA, HUYE, ZAPATO, DESPENSA, ESLABON, DECIDE, ABAJO, INES_S, PREPARA, ATRAE, ARDE_C, ARDE, HOGUERA, CUEVA }
const ARMARIO := {"t": "Armario bajo la escalera", "s": "", "pos": Vector3(-3.1, 0.8, -3.6), "tipo": "armario", "ext": false}
const SALIDA := Vector3(-1.75, 0.82, -3.35)
const PUERTA := "0:-0.5:9"
const P_TALLER := "-1:6:-7.6"
const CADENA := Vector3(-0.5, 1.92, 8.86)
const OLLA := Vector3(7.0, 1.74, -8.42)
const MOCHILA := Vector3(9.0, 0.8, 7.35)
const TELEFONO := Vector3(2.62, 0.8, 6.3)
const GANCHO := Vector3(8.9, -2.6, -3.55)
const MESA_SEG := Vector3(8.5, -1.72, -2.35)
const GASOLINA := Vector3(-5.7, 0.8, 1.3)
const PAPEL := "«Evan:\n\nNo hagas ruido. Hay un hombre en la casa.\n\nNos han echado algo en la comida. Tú eres el que más comió y no consigo despertarte.\n\nVoy por los demás y vuelvo por ti. No salgas hasta que vuelva.\n\nTe dejo la linterna. Enciéndela lo justo: él ve la luz.\n\nInés.»"

## [frase, por qué, primera pista, segunda pista, planta, sala]
const PASOS := {
	F.ARMARIO: ["No hagas ruido", "Hay alguien ahí fuera.", "", "", "0", "Vestíbulo y escalera principal"],
	F.SALIR: ["Lee el papel que tienes en la mano", "Es la letra de Inés.", "", "", "0", "Vestíbulo y escalera principal"],
	F.MESA: ["Inés no ha vuelto. Encuéntrala", "Dijo que volvía. No ha vuelto.", "«Lo último que recuerdo es la mesa. Mi mochila tiene que seguir allí, con mi radio».", "«El comedor: la puerta del este del vestíbulo, y luego a la derecha. Quedan velas encendidas».", "0", "Comedor"],
	F.RADIO: ["Coge tu mochila", "Mi radio está dentro. Cada uno llevaba la suya.", "«Estaba al lado de mi silla».", "«Al otro lado de la mesa, junto al ventanal».", "0", "Comedor"],
	F.PUERTA: ["Inés está cerca: su radio suena. Mira si la puerta principal se abre", "Cuando la encuentre, tenemos que poder salir de aquí.", "«La puerta por la que entramos. En el vestíbulo».", "«Al sur del vestíbulo, la puerta doble».", "0", "Vestíbulo y escalera principal"],
	F.LLAVE: ["Quítale al hombre la llave de su taller", "Tomás estaba cortando la cadena. La cizalla se la ha llevado ese hombre, arrastrándola con algo más.", "«La puerta del taller está en el sótano. Las llaves las lleva colgadas del cinto».", "«Cuando corta en la cocina o pone la mesa en el comedor, da la espalda a la puerta y no oye nada. Entro despacio y se la quito. Si me pilla, al empujarle también puedo arrancársela».", "0", "Cocina"],
	F.TALLER: ["Entra en el taller y busca la cizalla", "Sin ella no hay forma de abrir la puerta.", "«En el sótano, al final del pasillo, a la derecha».", "«Cuando él esté arriba. La mesa del fondo».", "-1", "Taller de Damian"],
	F.CORTAR: ["Corta la cadena de la puerta principal", "Tres eslabones. Cada uno, al romperse, se oye en toda la planta.", "«Cuando él esté lejos. O cuando truene: un trueno lo tapa todo».", "«Con aceite cuesta menos y suena menos. En la cocina hay».", "0", "Vestíbulo y escalera principal"],
	F.ROTA: ["A la cizalla se le ha partido el perno. Hace falta otro", "Queda un eslabón. Uno solo.", "«Alguien más salió de aquí. Hay una ventana abierta, y entra el agua».", "«La ventana del lavadero. Hay una cinta roja atada fuera».", "0", "Lavadero"],
	F.BOSQUE: ["Sigue las cintas rojas", "Nora ata cintas para no perderse. Salió a pedir ayuda: está al final.", "«Están en los troncos, a la altura de los ojos. Su nudo es una lazada con dos puntas».", "«Hay un puesto de caza, al norte. Desde arriba tiene que verse el camino».", "ext", "El bosque"],
	F.VUELTA: ["Vuelve a la casa con el perno", "Un eslabón. Corto, busco a Inés y nos vamos.", "«Por donde salí: la ventana del lavadero».", "«Al oeste, las cintas del revés».", "ext", "El bosque"],
	F.POZO: ["Entra por el pozo", "Han clavado la ventana. En el mapa de Nora hay un pozo, y una flecha que va a la casa.", "«Está al oeste de la casa, entre los árboles; ella dejó cintas. Hace falta una cuerda».", "«Cuerda: el lazo del camino, o la cabaña del otro lado del barranco, donde vi la luz».", "ext", "El bosque"],
	F.AGUA: ["Encuentra el paso hacia la casa", "El agua viene de algún sitio. Y el aire también.", "«Por la galería, siempre hacia donde sube».", "«Las salas de piedra, la escalera antigua, y arriba un mueble que se mueve».", "-2", "Cámara de las ofrendas"],
	F.CASA: ["Corta el último eslabón", "El perno de Nora entra en la cizalla. Uno solo.", "«La puerta principal».", "«En el vestíbulo, al sur».", "0", "Vestíbulo y escalera principal"],
	F.FLASH: ["Sube a buscar a Abel", "Un flash, en lo alto de la casa. Si Abel está despierto, sabe dónde está Inés. El eslabón puede esperar.", "«Venía de arriba del todo. Alguien está bajando: primero, que pase».", "«La torre. Se entra por la buhardilla, en la tercera planta».", "2", "Buhardilla"],
	F.CAJA: ["Abre la caja fuerte del despacho", "La torre está cerrada, y dentro no contesta nadie. La otra llave está en la caja.", "«El despacho está en la planta baja, entre el salón y la biblioteca. Cerrado: tengo las horquillas de Nora».", "«Mover la horquilla despacio, y donde más tiemble, aguantar».", "0", "Oficina del padre"],
	F.CUNA: ["Lee la fecha de la cuna, en el cuarto de la madre", "«Día, mes y año del niño». Sin eso la caja no se abre.", "«La segunda planta, la puerta del oeste. Es de donde salen los pasos: hay alguien dentro».", "«Agachado, a oscuras y por detrás de ella. La cuna está al fondo».", "1", "Habitación de los padres"],
	F.ABRIR: ["Vuelve a la caja fuerte: 14 · 7 · 24", "La llave de la torre está dentro.", "«Tres números, uno en cada ventanilla. Y la manija».", "«14, 7 y 24».", "0", "Oficina del padre"],
	F.TORRE: ["Entra en la torre", "Abel. Contéstame.", "«Por la buhardilla».", "«Tercera planta, al oeste, y la puerta del sur».", "2", "Habitación cerrada de la torre"],
	F.LUZ: ["Lleva corriente a la torre", "En el carrete de Abel está toda la noche. Con el farol rojo encendido puedo revelarlo.", "«El cuadro de fusibles está en el sótano, en Instalaciones. Le faltan dos».", "«En la tapa lo pone: uno en el montaplatos y otro en el almacén del sótano. Cada línea, con el que aguante lo que gasta».", "-1", "Instalaciones"],
	F.REVELAR: ["Revela el carrete en la torre", "Si Abel la vio, estará en las fotos.", "«La hoja del baúl dice el orden de las bandejas».", "«Metol hasta que salgan las caras, vinagre y sal».", "2", "Habitación cerrada de la torre"],
	F.INES: ["Baja al sótano: Inés está abajo", "Las tres y diez. Bajó a por Tomás. Y su radio suena ahí abajo.", "«Escucho la radio: cuando suene fuerte, estaré cerca».", "«Al fondo del pasillo del sótano hay una puerta de hierro, al sur».", "-1", "Pasillo del sótano"],
	F.GENERADOR: ["Dale corriente a la puerta de hierro", "Inés está al otro lado y no contesta. El cerrojo es eléctrico.", "«En la sala de la caldera había un generador».", "«Instalaciones, al oeste del sótano».", "-1", "Instalaciones"],
	F.BATERIA: ["Consigue una batería y gasolina", "Sin ellas el generador no arranca, y sin corriente no hay Inés.", "«La batería, de un coche: los hay abandonados entre los árboles, al sureste. La ventana del lavadero solo tiene cuatro tablas».", "«El coche con el polvo encima es el único que no han abierto. Está bajo el capó».", "ext", "El bosque"],
	F.LLENAR: ["Echa gasolina en el generador", "La batería ya está puesta.", "«Tomás escondió un bidón en el guardarropa, detrás de los abrigos».", "«Y si lo gasté, en el almacén, al lado».", "-1", "Instalaciones"],
	F.ARRANCA: ["Tira del arranque", "Va a hacer ruido. Que lo haga.", "«Tres o cuatro tirones. Fuerte».", "«De golpe, hacia abajo».", "-1", "Instalaciones"],
	F.JUEGA: ["Llega hasta la radio de Inés", "La puerta de hierro ya abre.", "«Sala a sala, encendiendo la luz al entrar. En lo oscuro está ella».", "«La zona de contención: la puerta de hierro, al sur del pasillo».", "-1", "Zona de contención"],
	F.HUYE: ["¡Corre!", "No era ella. Era él.", "", "", "-1", "Pasillo del sótano"],
	F.ZAPATO: ["Mira qué había en el suelo, donde estaba él", "Si la radio la tiene él, ¿dónde está ella?", "«Al otro lado de la puerta de hierro».", "«Donde estaba sentado».", "-1", "Zona de contención"],
	F.DESPENSA: ["Sube. Mira en la despensa", "El zapato es suyo. Tiene que haber algo más.", "«La despensa siempre estaba cerrada, y ahora hay luz».", "«La planta baja, el pasillo trasero, al este».", "0", "Despensa"],
	F.ESLABON: ["Corta el último eslabón", "Cuando la encuentre, correremos. La puerta tiene que estar abierta.", "«La puerta principal. Queda uno».", "«En el vestíbulo, al sur. Él anda por la casa: despacio».", "0", "Vestíbulo y escalera principal"],
	F.DECIDE: ["La puerta está abierta. La radio suena debajo de la casa", "Puedo irme. O puedo bajar a por mi hermana.", "«Por la estantería del sótano se baja a las salas de piedra».", "«Medio bidón de gasolina se quedó junto al generador. Algo me dice que lo coja».", "-1", "Pasillo del sótano"],
	F.ABAJO: ["Encuentra a Inés", "La radio viene de detrás de la losa.", "«La losa del fondo está abierta».", "«Siempre recto, hacia el norte».", "-2", "Cámara central del sello"],
	F.INES_S: ["Inés", "", "", "", "-2", "Cámara central del sello"],
	F.PREPARA: ["Prepara la piedra", "En la casa, el fuego solo la espanta. Aquí está medio fuera del cuerpo, buscándome. Aquí arde.", "«Primero, Inés. Ella no».", "«Gasolina, en tres sitios alrededor del círculo. Hay medio bidón junto al generador».", "-2", "Cámara central del sello"],
	F.ATRAE: ["Ponte sobre la piedra y espera a que venga", "Me quiere a mí. Que cruce el círculo, y entonces el flash.", "«Yo a un lado, ella tiene que venir por el otro».", "«Cuando pise la piedra: flash, y la cerilla».", "-2", "Cámara central del sello"],
	F.ARDE_C: ["¡La cerilla!", "Está clavada. No va a durar.", "", "", "-2", "Cámara central del sello"],
	F.ARDE: ["Apártate del fuego", "", "", "", "-2", "Cámara central del sello"],
	F.HOGUERA: ["Enciende la hoguera de las guardianas", "Mientras arda, duerme.", "«Al fondo de la sala, a la derecha: un círculo de piedras negras».", "«Está al noreste de la piedra grande».", "-2", "Cámara central del sello"],
	F.CUEVA: ["Sal", "Por donde se va el humo.", "«El túnel del fondo».", "«Al norte. Hay aire».", "-2", "Túnel de las guardianas"],
}
const PARTES := {F.ARMARIO: ["UNO", "EL ARMARIO"], F.LLAVE: ["DOS", "TOMÁS"], F.ROTA: ["TRES", "NORA"], F.FLASH: ["CUATRO", "ABEL"], F.INES: ["CINCO", "INÉS"], F.DESPENSA: ["SEIS", "LAS CUATRO"]}

## La pregunta con la que empieza cada parte.
const AIRE := {F.ARMARIO: "¿Por qué me escondió solo a mí?", F.LLAVE: "¿Qué se ha llevado a rastras?", F.ROTA: "¿Quién ha dejado abierta esa ventana?", F.FLASH: "¿Quién está haciendo señas ahí arriba?", F.INES: "Si está viva, ¿por qué no contesta?", F.DESPENSA: "¿Qué cenamos anoche?"}
## Lo último que se sabe, para quien vuelve a jugar otro día.
const HASTA := {F.ARMARIO: ["Despertaste dentro de un armario. Inés te escondió ahí y se fue a por los demás.", "No ha vuelto."], F.PUERTA: ["Su radio da tres toques en alguna parte de la casa.", "La puerta principal está encadenada."],
	F.LLAVE: ["Tomás estaba cortando la cadena. Algo se lo llevó a rastras al sótano, con la cizalla.", "El hombre de la máscara lleva las llaves encima."], F.TALLER: ["Le has quitado la llave del taller."], F.CORTAR: ["Encontraste a Tomás.", "Tienes su cizalla. La cadena tiene tres eslabones."],
	F.ROTA: ["Dos eslabones, y la cizalla rota.", "Nora salió por una ventana, atando cintas a los árboles."], F.VUELTA: ["Encontraste a Nora. Llevaba la pieza que hacía falta."], F.POZO: ["Han clavado la ventana. En el mapa de Nora hay un pozo que lleva a la casa."],
	F.CASA: ["Volviste por debajo de la tierra, con la pieza de Nora."], F.FLASH: ["Un flash saltó en lo alto de la casa. Abel."], F.CAJA: ["La torre está cerrada. La llave está en la caja fuerte del despacho.", "La fecha la sabe el cuarto de la madre."],
	F.TORRE: ["Tienes la llave de la torre."], F.LUZ: ["Encontraste a Abel. No soltó la cámara.", "En su carrete está toda la noche."], F.INES: ["Las fotos: Inés bajó al sótano a las tres y diez.", "Se fue la luz. Y la madre salió de su cuarto."],
	F.GENERADOR: ["Inés está detrás de una puerta de hierro que solo abre con corriente."], F.JUEGA: ["Hay corriente en el sótano. La radio suena detrás de la puerta."], F.HUYE: ["No era ella. Era él, apretando el botón."], F.DESPENSA: ["La radio de Inés la tenía él. En el suelo había un zapato suyo."],
	F.ESLABON: ["Ya sabes lo que había en la olla."], F.DECIDE: ["La puerta principal está abierta.", "Y la radio suena debajo de la casa."], F.ABAJO: ["Podías irte. Has bajado."], F.INES_S: ["Encontraste a Inés."], F.HOGUERA: ["Adela y Damian han ardido juntos.", "Debajo de la piedra, algo vuelve a respirar."], F.CUEVA: ["Se ha callado. Solo queda salir."]}
static func hasta_ahora(s: Dictionary) -> Array:
	var f := int(s.get("fase", 0))
	if f <= F.SALIR:
		return []
	var l := []
	for k in HASTA:
		if f >= int(k):
			l = (HASTA[k] as Array).duplicate()
	var p := ""
	for k in AIRE:
		if f >= int(k):
			p = AIRE[k]
	if f < F.ABAJO:
		l.append(p)
	return l

var juego: Node3D
var partida: GwPartida
var activa := false
var fase: int = F.NO
var t := 0.0
var comido := 0              # veces que ha comido de la olla
var aceite := 0              # la cizalla, aceitada
var bateria := 70.0          # la linterna
var tiene_radio := false
var hechos := {}             # lo que ya ha pasado o se ha mirado
var corte: GwCorte
var ojos: GwOjos
var gesto: GwGesto
var caza: GwCaza
var abel: GwAbel
var parte5: GwInes
var parte6: GwSeis
var mis: GwMisiones
var miedo: GwMiedo
var rutina: GwRutina
var alma: GwAlma
var preguntas: GwPreguntas
var sierra: GwSierra
var mira_tomas := INF          # (miedo.gd) se queda vuelto hacia ahí
var paso: GwPaso
var no_guarda := false       # en medio de algo que no se puede continuar a medias
var _sub := 0
var _t_radio := 40.0
var _t2 := 0.0
var _papel: Node3D
var _bulto: Node3D
var _soga: MeshInstance3D
var _mochila: Node3D
var _tomas: Node3D
var _segueta: Node3D
var _gasolina: Node3D
var _mat_hogar: Material
var _rng := RandomNumberGenerator.new()

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	_rng.randomize()
	_cuencos.call_deferred()

## Los cuencos de las ofrendas, en los tres pedestales de la cámara.
func _cuencos() -> void:
	for c in [Vector3(-3.79, -6.9, -38.5), Vector3(-0.5, -6.9, -32.8), Vector3(2.79, -6.9, -38.5)]:
		var n := _pon("zarek/muebles/wooden_bowl_02", c, c.x * 2.0)
		if n:
			n.scale = Vector3.ONE * 3.4

# ================================================================================================== empezar y continuar
## Lo que cambia en la casa para esta historia. Se llama una vez, al empezar o al cargar.
func montar() -> void:
	if activa:
		return
	activa = true
	partida.actor = "EVAN"
	var h: GwHistoria = juego.historia
	for ob in h.objetos.duplicate():
		if String(ob["id"]) == "llave de la torre":          # está en la caja fuerte
			(ob["nodo"] as Node3D).queue_free()
			h.objetos.erase(ob)
	h.escondites.append({"t": "Detrás de los bidones", "s": "", "pos": Vector3(6.55, -2.6, -1.9), "tipo": "agachado", "ext": false})
	h.escondites.append({"t": "Bajo la mesa", "s": "", "pos": Vector3(8.4, 0.8, 5.6), "tipo": "cama", "ext": false})
	if juego.get("_figura") != null and juego._figura:
		juego._figura.visible = false
		juego._luz_figura.visible = false
		juego._t_figura = 99999.0
	juego._t_bienvenida = 0.0
	# las puertas: la principal, encadenada; el cuarto de la madre, cerrado; el taller, con su llave
	_cierra(PUERTA, {"cadena": true})
	_cierra("1:-4:5.5", {"atrancada": true})
	_cierra("1:-6:2", {"atrancada": true})
	_cierra(P_TALLER, {"suya": true})
	gesto = GwGesto.new()
	gesto.name = "Gesto"
	add_child(gesto)
	gesto.construir(juego, partida)
	paso = GwPaso.new()
	paso.name = "Paso"
	add_child(paso)
	paso.construir(juego, partida)
	caza = GwCaza.new()
	caza.name = "Caza"
	add_child(caza)
	caza.construir(juego, partida, self)
	corte = GwCorte.new()
	corte.name = "Corte"
	add_child(corte)
	corte.construir(juego, partida, self)
	ojos = GwOjos.new()
	ojos.name = "Ojos"
	add_child(ojos)
	ojos.construir(juego, partida, self)
	_poner_cosas()
	abel = GwAbel.new()
	abel.name = "Abel"
	add_child(abel)
	abel.construir(juego, partida, self)
	parte5 = GwInes.new()
	parte5.name = "Ines"
	add_child(parte5)
	parte5.construir(juego, partida, self)
	parte6 = GwSeis.new()
	parte6.name = "Seis"
	add_child(parte6)
	parte6.construir(juego, partida, self)
	mis = GwMisiones.new()
	mis.name = "Misiones"
	add_child(mis)
	mis.construir(juego, partida, self)
	alma = GwAlma.new()
	alma.name = "Alma"
	add_child(alma)
	alma.construir(juego, partida, self)
	preguntas = GwPreguntas.new()
	preguntas.name = "Preguntas"
	add_child(preguntas)
	preguntas.construir(juego, partida, self)
	miedo = GwMiedo.new()
	miedo.name = "Miedo"
	add_child(miedo)
	miedo.construir(juego, partida, self)
	sierra = GwSierra.new()
	sierra.name = "Sierra"
	add_child(sierra)
	sierra.construir(juego, partida, self)
	rutina = GwRutina.new()
	rutina.name = "Rutina"
	add_child(rutina)
	rutina.construir(juego, partida, self)
	# la casa no está muerta: aquí vive alguien. Unas pocas luces dadas, islas en medio de lo negro; lo demás, a oscuras
	# (hasta la actualización 16 estaban todas apagadas y solo se veía el círculo de la linterna)
	var luz_nueva: bool = GwLuz.activa()
	for cid in juego.elec.circuitos:
		var si: bool = luz_nueva and cid in DADAS
		juego.elec.circuitos[cid]["on"] = si
		juego.interior.circ_on[cid] = si
	for it in juego.elec.interruptores:
		juego.elec._poner_palanca(it, luz_nueva and String(it["c"]) in DADAS)
	juego.interior.aplicar_estado()

const DADAS := ["0|Cocina", "0|Vestíbulo y escalera principal", "1|Pasillo de la segunda planta", "1|Baño", "-1|Pasillo del sótano", "-1|Taller de Damian", "2|Buhardilla",
	"lampara2", "lampara5", "lampara6", "lampara9"]

func _cierra(id: String, con: Dictionary) -> void:
	var d: Dictionary = juego.puertas.por_id(id)
	if d.is_empty():
		push_warning("GwRelato: no hay puerta %s" % id)
		return
	juego.puertas._poner(d, 0.0)
	d["abierta"] = false
	d.merge(con, true)

func _poner_cosas() -> void:
	var olla := _pon("greywood/hogar/olla_cena", OLLA, 0.5)
	if olla:
		olla.name = "OllaCena"
	_mochila = _pon("greywood/objetos/o_mochila", MOCHILA, 2.4)
	partida.lugares._apagar(_mochila, Color(0.4, 0.5, 0.62))
	_pon("zarek/objetos/s_telefono", TELEFONO + Vector3(0, 0.0, 0), -PI / 2)
	_segueta = _pon("greywood/objetos/cizalla", MESA_SEG + Vector3(0, 0.03, 0), 0.7)
	if _segueta:                     # cerrada, sobre la mesa
		for q in [["mango_a", -0.6], ["mango_b", 0.6], ["boca_a", 0.03], ["boca_b", -0.03]]:
			(_segueta.find_child(q[0], true, false) as Node3D).rotation.y = q[1]
	_poner_tomas()
	_poner_nora()
	_gasolina = _pon("zarek/objetos/s_gasolina", GASOLINA, 0.4)
	# las herramientas de Tomás, delante de la puerta, y lo que se llevaron a rastras de allí
	_pon("zarek/objetos/s_martillo_clavos", Vector3(0.35, 0.82, 8.1), 1.1)
	_pon("greywood/objetos/llave_inglesa", Vector3(-1.25, 0.82, 8.25), 0.5)
	var ra: GwRastros = juego.rastros
	if ra:
		ra._suelo("0", "sangre_charco_1", -0.3, 7.7, 1.3, 1.3, 0.7, GwRastros.FRESCA)
		ra._suelo("0", "sangre_salpicadura_2", -1.0, 8.2, 0.9, 0.9, 1.9, GwRastros.FRESCA)
		ra._rastro("0", [Vector2(-0.3, 7.5), Vector2(-0.5, 4.5), Vector2(-0.9, 1.0), Vector2(-1.0, -1.6), Vector2(0.4, -0.6), Vector2(2.4, 0.4), Vector2(4.4, 0.5), Vector2(4.55, -0.9)], GwRastros.FRESCA)
		ra._pared("0", "manos_sangre", 0.0, 7.5, Vector2(0, 1), 1.2, 0.8, 0.8, GwRastros.FRESCA, 1.35)
		ra._cerrar_grupos()

func _mat_kit(nom: String) -> Material:
	var m: Material = juego.interior._mat_kit(nom)
	return m if m else juego.material("mueble")

func _pon(m: String, p: Vector3, yaw: float, gira := Vector3.ZERO, padre: Node3D = self) -> Node3D:
	var ruta := "res://%s.glb" % m
	if not ResourceLoader.exists(ruta):
		push_warning("GwRelato: falta %s" % m)
		return null
	if not ResourceLoader.has_cached(ruta):
		GwTirones.nota("abre " + m.get_file())
	var n: Node3D = (load(ruta) as PackedScene).instantiate()
	padre.add_child(n)
	n.rotation = gira
	if gira != Vector3.ZERO:
		n.basis = Basis(Vector3.UP, yaw) * Basis.from_euler(gira)
	else:
		n.rotation.y = yaw
	n.global_position = p
	if m.begins_with("greywood/hogar") and juego.lleno:
		if _mat_hogar == null:
			_mat_hogar = juego.lleno._material()
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = _mat_hogar
	elif m.begins_with("zarek/kit") and juego.interior:
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			for i in (mi as MeshInstance3D).mesh.get_surface_count():
				var mm := (mi as MeshInstance3D).mesh.surface_get_material(i)
				(mi as MeshInstance3D).set_surface_override_material(i, _mat_kit(mm.resource_name if mm else ""))
	else:
		ZarekMateriales.arreglar(n)
	return n

## Partida nueva.
func empezar() -> void:
	montar()
	var pl: AetherPlayerFP = juego.player
	juego.flash.visible = false
	partida.sin_linterna = true
	partida._punto = {}
	pl.global_position = SALIDA
	pl.set_look(-PI / 2, 0.0)
	juego.historia.esconderse(ARMARIO)
	juego.madre.vivir(GwMadre.CUARTO_E)
	juego.madre.mansa = true
	juego.damian.vivir(0)
	juego.damian.tregua = [240.0, 130.0, 60.0, 0.0][partida.dif]      # el principio es para conocer la casa y oírle lejos
	_escena_armario()
	_a(F.ARMARIO)

func _a(f: int) -> void:
	fase = f
	t = 0.0
	_sub = 0
	partida._obj = "-"
	if PARTES.has(f) and not hechos.has("parte%d" % f):
		hechos["parte%d" % f] = true
		if f != F.ARMARIO:
			partida.titulo(PARTES[f][0], PARTES[f][1], AIRE.get(f, ""))
	partida.guardar()

## Con las manos puestas en algo (la sierra, un gesto) o pasando por un hueco.
func ocupado() -> bool:
	return activa and (corte.abierto or gesto.abierto or paso.yendo)

## Lo que mueve a Evan de principio a fin. Al encontrarla, cambia lo que falta, no el porqué.
func motivo() -> String:
	return "Encontrar a mi hermana y salir vivos de aquí"

const NOMBRE_PARTE := {1: "El armario", 5: "Tomás", 9: "Nora", 15: "Abel", 22: "Inés", 30: "Las cuatro"}
static func donde(f: Variant) -> String:
	var n := "El armario"
	for k in NOMBRE_PARTE:
		if int(f) >= k:
			n = NOMBRE_PARTE[k]
	return n

## Lo ya hecho, para la página de la misión.
func hecho_ya() -> Array:
	var r := []
	for x in [["mesa", "Mi radio"], ["tomas", "He encontrado a Tomás"], ["rota", "Dos eslabones, y la cizalla rota"], ["nora", "He encontrado a Nora"], ["hoja", "Tengo el perno que llevaba"], ["abel", "He encontrado a Abel"], ["golpe", "He visto sus fotos: Inés bajó al sótano"], ["es_el", "La radio la tenía él"], ["verdad", "Sé lo que había en la olla"], ["apartada", "He encontrado a mi hermana"]]:
		if hechos.has(x[0]):
			r.append(x[1])
	return r

func los_cinco() -> Array:
	var gris := Color(0.4, 0.3, 0.2)
	var rojo := Color(0.55, 0.1, 0.07)
	return [
		["Inés", "Mi hermana. Murió antes de que yo despertara." if fase >= F.PREPARA else ("Mi hermana. La radio la tenía él. No sé dónde está." if hechos.has("es_el") else ("Mi hermana. Tiene su radio. Me llama." if tiene_radio else "Mi hermana. Dijo que volvía por mí.")), rojo if fase >= F.PREPARA else gris],
		["Tomás", "En el taller del sótano. No llegó a abrir la puerta." if hechos.has("tomas") else "Estaba con la cadena de la puerta.", rojo if hechos.has("tomas") else gris],
		["Nora", "En el bosque. Iba dejando el camino marcado." if hechos.has("nora") else ("Salió a por ayuda." if fase >= F.ROTA else "No sé dónde está."), rojo if hechos.has("nora") else gris],
		["Abel", "En la torre. Llevaba horas muerto." if hechos.has("abel") else ("Arriba. Ha saltado su flash." if fase >= F.FLASH else "No sé dónde está."), rojo if hechos.has("abel") else gris],
		["Yo", "Me duele la cabeza. Tengo hambre.", gris]]

func sabe_de(sitio: String) -> bool:
	return sitio == "pozo" and fase >= F.VUELTA or sitio in ["cabaña", "árbol caído"] and hechos.has("torre")

func meta_fuera() -> Vector2:
	match fase:
		F.BOSQUE:
			return Vector2(23, -45) if not hechos.has("torre") else Vector2(nora_p.x, nora_p.z)
		F.VUELTA:
			return Vector2(6, -12)
		F.POZO:
			return Vector2(-39, -25) if int(partida.inventos.llevo["cuerda"]) > 0 or hechos.has("cuerda_pozo") else Vector2(66, -47)
	return Vector2.INF

## La madre te ha tocado y has despertado en otra parte: todo sigue, ella lejos.
func tras_ella() -> void:
	recolocar()
	juego.aviso("Estoy de pie, en otro sitio. Me duele el pecho donde me ha puesto la mano.")

## (madre.gd) Se ha soltado de donde la tenían.
func se_suelta() -> void:
	parte6.se_suelta()

func info() -> Array:
	return PASOS.get(fase, ["", "", "", "", "", ""])

func estado() -> Dictionary:
	return {"fase": fase, "comido": comido, "aceite": aceite, "bateria": bateria, "radio": tiene_radio, "hechos": hechos.duplicate(), "corte": corte.estado() if corte else {}, "ojos": ojos.estado(), "caza": caza.estado() if ojos else {}, "mis": mis.estado(), "preg": preguntas.estado() if preguntas else {}, "miedo": miedo.estado() if miedo else {}, "sierra": sierra.estado() if sierra else {}, "rutina": rutina.estado() if rutina else {}, "mente": juego.damian.mente.estado() if juego.damian and juego.damian.mente else {}}

func aplicar(s: Dictionary) -> void:
	montar()
	fase = int(s.get("fase", F.MESA))
	comido = int(s.get("comido", 0))
	bateria = float(s.get("bateria", 70.0))
	aceite = int(s.get("aceite", 0))
	tiene_radio = bool(s.get("radio", false))
	hechos = s.get("hechos", {})
	corte.aplicar(s.get("corte", {}))
	ojos.aplicar(s.get("ojos", {}))
	caza.aplicar(s.get("caza", {}))
	miedo.aplicar(s.get("miedo", {}))
	sierra.aplicar(s.get("sierra", {}))
	rutina.aplicar(s.get("rutina", {}))
	if juego.damian and juego.damian.mente:
		juego.damian.mente.aplicar(s.get("mente", {}))
	_ventana(hechos.get("clavada", false))
	t = 0.0
	_sub = 0
	if fase <= F.SALIR:
		fase = F.MESA
	if fase <= F.RADIO:              # partidas de antes, cuando la linterna estaba en la mochila
		partida.sin_linterna = false
	if fase <= F.POZO and hechos.has("cuerda_pozo") and partida.lugares.mundo:
		partida.lugares.mundo.cuerda.visible = true
		partida.lugares.mundo.ata(1.0)
	if fase >= F.PUERTA and _mochila:
		_mochila.visible = false
	if fase >= F.CORTAR and _segueta:
		_segueta.visible = false
	if hechos.has("gas_tomas") and _gasolina:
		_gasolina.visible = false
	if fase >= F.TALLER:
		juego.puertas.por_id(P_TALLER)["libre"] = true
	mis.aplicar(s.get("mis", {}))
	preguntas.aplicar(s.get("preg", {}))
	abel.montar_fase()
	parte5.montar_fase()
	parte6.montar_fase()
	recolocar()

## Al cargar o al volver tras una muerte: los dos, lejos y a lo suyo.
func recolocar() -> void:
	sierra.para()
	if partida.recuerda:
		var dom: Array = GwMadre.ABAJO if fase in [F.JUEGA, F.HUYE, F.ZAPATO] else GwMadre.ARRIBA
		juego.madre.vivir(dom, juego.madre.lejos_de(dom, juego.player.global_position))
	else:
		juego.madre.vivir(GwMadre.CUARTO_E)
	juego.madre.mansa = not partida.recuerda
	var y: float = juego.player.global_position.y
	juego.damian.vivir((5 if y < 4.0 else 0) % juego.damian.dia.size())
	juego.damian._t_sordo = 4.0

# ================================================================================================== el principio
## Damian cruza el vestíbulo arrastrando un bulto, se para delante del armario, olfatea… y arriba suena la campanilla.
func _escena_armario() -> void:
	var dm: GwDamian = juego.damian
	dm.model.toma("")
	dm.escena = true
	dm.planta = "0"
	dm.ruta = dm.rutas["0"]
	dm.global_position = Vector3(-0.4, 0.82, 4.8)
	dm.rotation.y = 0.0
	_bulto = _pon("zarek/kit/bulto_envuelto", dm.global_position + Vector3(0, 0.02, 1.5), 0.0)
	_soga = MeshInstance3D.new()
	_soga.set_meta("sin_salas", true)      # (se rehace en cada fotograma: nunca se sabe en qué sala está)
	add_child(_soga)
	_mat_soga = StandardMaterial3D.new()
	_mat_soga.albedo_color = Color(0.2, 0.15, 0.09)
	_mat_soga.roughness = 1.0
	partida._negro.color.a = 1.0
	juego.aviso("")

var _mat_soga: StandardMaterial3D
var _via: Array = []
var _iv := 0

## Sobre el negro, antes de ver nada: quién eres y qué quieres. Dos frases; tocando la pantalla se pasan.
const INICIO := 10.4
const PROLOGO := ["Cinco amigos.  Una casa en el bosque.  Una cena.", "Despiertas solo, a oscuras.\nEncuentra a tu hermana Inés y salid vivos de aquí."]
var _pro: Label
var _foto_ini: TextureRect
## Los cinco, anoche, y la foto se quema; debajo, escrito a mano. Se salta tocando. (No para el juego: Damian ya anda al otro lado de la puerta.)
func _texto_inicio() -> void:
	if _pro == null and t < INICIO:
		_foto_ini = TextureRect.new()
		_foto_ini.texture = load("res://greywood/texturas/foto_cena.jpg")
		_foto_ini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_foto_ini.set_anchors_preset(Control.PRESET_CENTER)
		_foto_ini.offset_left = -330
		_foto_ini.offset_right = 330
		_foto_ini.offset_top = -308
		_foto_ini.offset_bottom = 187
		_foto_ini.pivot_offset = Vector2(330, 247)
		_foto_ini.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sm := ShaderMaterial.new()
		sm.shader = load("res://greywood/quema.gdshader")
		sm.set_shader_parameter("ruido", load("res://greywood/texturas/ruido.png"))
		_foto_ini.material = sm
		partida.capa.add_child(_foto_ini)
		_pro = partida._etiqueta(46, Color(0.93, 0.88, 0.78))
		_pro.add_theme_font_override("font", GwArte.mano())
		_pro.set_anchors_preset(Control.PRESET_CENTER)
		_pro.offset_left = -600
		_pro.offset_right = 600
		_pro.offset_top = 206
		_pro.offset_bottom = 330
		_pro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_pro.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		partida.capa.add_child(_pro)
	if _pro == null:
		return
	if Input.is_action_just_pressed("ui_accept") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and t > 1.0 and fmod(t, INICIO / 2.0) > 0.8:
		t = INICIO / 2.0 + 0.01 if t < INICIO / 2.0 else INICIO
	if t >= INICIO:
		_fuera_inicio()
		return
	var i := 0 if t < INICIO / 2.0 else 1
	var u := t - i * INICIO / 2.0
	_pro.text = PROLOGO[i]
	_pro.modulate.a = clampf(u / 0.7, 0.0, 1.0) * clampf((INICIO / 2.0 - u) / 0.6, 0.0, 1.0)
	_foto_ini.modulate.a = clampf(t / 0.9, 0.0, 1.0)
	_foto_ini.scale = Vector2.ONE * (1.0 + 0.035 * t / INICIO)
	_foto_ini.rotation = -0.022
	var k := clampf((t - INICIO * 0.42) / (INICIO * 0.5), 0.0, 1.0)
	(_foto_ini.material as ShaderMaterial).set_shader_parameter("k", k)
	if k > 0.0 and not hechos.has("foto_arde"):
		hechos["foto_arde"] = true
		var a := ZarekSonido.en(juego, "gw_fuego", juego.player.camera.global_position, -9.0, 8.0, 1.2)
		get_tree().create_timer(INICIO * 0.55, false).timeout.connect(func():
			if is_instance_valid(a):
				a.queue_free())

func _fuera_inicio() -> void:
	for n in [_pro, _foto_ini]:
		if n and is_instance_valid(n):
			n.queue_free()
	_pro = null
	_foto_ini = null

func _escena_tick(delta: float) -> void:
	var dm: GwDamian = juego.damian
	# la vista se va sola detrás de él, despacio; el dedo manda
	var pl: AetherPlayerFP = juego.player
	var w: Vector3 = dm.global_position + Vector3(0, 1.45, 0) - pl.camera.global_position
	pl.set_look(lerp_angle(pl.rotation.y, atan2(-w.x, -w.z), minf(1.0, delta * 1.5)), lerp_angle(pl.head.rotation.x, asin(clampf(w.normalized().y, -1.0, 1.0)), minf(1.0, delta * 1.2)))
	match _sub:
		0:
			# negro: se oye antes de ver
			if t < delta * 1.5:
				ZarekSonido.en(juego, "latido", juego.player.camera.global_position, -6.0, 6.0)
				_via = [Vector3(-0.5, 0.82, 2.0), Vector3(-0.75, 0.82, -1.2), Vector3(-0.9, 0.82, -2.75)]
				_iv = 0
			_texto_inicio()
			partida._negro.color.a = clampf(1.0 - (t - INICIO + 0.4) / 3.2, 0.0, 1.0)
			if t > INICIO + 2.0 and not hechos.has("d1"):
				hechos["d1"] = true
				juego.aviso("La cabeza me da vueltas. Estoy… dentro de un armario.")
			if t > INICIO and _anda_escena(delta, 0.72):
				_sub = 1
				_t2 = 0.0
				dm.model.haz("escucha", 0.4) if dm.model.anim.has_animation("escucha") else dm._animar("idle")
				ZarekSonido.en(juego, "damian_olfatea", dm.global_position + Vector3(0, 1.7, 0), 2.0, 14.0)
				partida.consejo("dentro", "Quieto. No muevas la vista mientras escucha: hasta la ropa hace ruido.")
				partida.vibrar(80, 0.5)
		1:
			# delante del armario
			_t2 += delta
			var v: Vector3 = juego.player.global_position - dm.global_position
			dm.rotation.y = dm.inercia.giro(dm.rotation.y, atan2(v.x, v.z) + PI, 1.6, delta)
			if _t2 > 2.6 and not hechos.has("d2"):
				hechos["d2"] = true
				ZarekSonido.en(juego, "damian_resp", dm.global_position + Vector3(0, 1.7, 0), 2.0, 12.0, 0.85)
				partida.vibrar(120, 0.7)
			# de golpe, el puño contra la puerta del armario
			if _t2 > 4.6 and not hechos.has("d4"):
				hechos["d4"] = true
				var pu: Vector3 = juego.player.camera.global_position.lerp(dm.global_position + Vector3(0, 1.4, 0), 0.4)
				ZarekSonido.en(juego, "golpe_madera", pu, 16.0, 20.0, 0.7)
				ZarekSonido.en(juego, "impacto_mueble", pu, 12.0, 20.0, 0.75)
				ZarekSonido.en(juego, "susto", pu, 4.0, 14.0, 0.75)
				juego.player.shake(3.2)
				partida.vibrar(380, 1.0)
				if juego.evan:
					juego.evan.asustar(1.6)
				dm.model.haz("llama", 0.12) if dm.model.anim.has_animation("llama") else null
			if _t2 > (7.6 if partida.conteniendo else 8.6):
				_sub = 2
				_t2 = 0.0
				ZarekSonido.en(juego, "gw_campanilla_sola", Vector3(-7.0, 5.6, 5.5), 6.0, 60.0, 0.9)
		2:
			_t2 += delta
			if _t2 > 0.6 and not hechos.has("d3"):
				hechos["d3"] = true
				dm._animar("idle")
			if _t2 > 2.4:
				_sub = 3
				_via = [Vector3(0.6, 0.82, -0.6), Vector3(2.2, 0.82, 0.45), Vector3(4.4, 0.82, 0.5), Vector3(4.5, 0.82, -0.2)]
				_iv = 0
				for id in ["0:3:0.5", "0:4.5:-1"]:
					var d: Dictionary = juego.puertas.por_id(id)
					if not d["abierta"]:
						juego.puertas.abrir(d, true, Vector3(0, 0.8, 0.5) if id == "0:3:0.5" else Vector3(4.5, 0.8, 1.0))
		3:
			if _anda_escena(delta, 0.8):
				_sub = 4
				_t2 = 0.0
				# desde la puerta del sótano sigue él solo, con su bulto, hasta el taller
				dm.escena = false
				dm._cita = dm._cita_de(dm.dia[0])
				dm._cita["t"] = 55.0
				dm._t_sordo = 40.0
				dm.estado = GwDamian.S.PATRULLA
				dm._cur = ""
				_a(F.SALIR)
				juego.aviso("Se va. Tengo un papel en la mano.")

## Lo lleva por los puntos de `_via` a ese paso. true al acabar.
func _anda_escena(delta: float, v: float) -> bool:
	var dm: GwDamian = juego.damian
	if _iv >= _via.size():
		return true
	var d: Vector3 = _via[_iv] - dm.global_position
	d.y = 0.0
	if d.length() < 0.12:
		_iv += 1
		return _iv >= _via.size()
	var dir := d.normalized()
	dm.rotation.y = dm.inercia.giro(dm.rotation.y, atan2(dir.x, dir.z) + PI, 3.0, delta)
	dm.global_position += dir * minf(d.length(), v * delta)
	dm.model.haz("anda", 0.3, v)
	dm._cur = "anda"
	_t_pisa -= delta
	if _t_pisa <= 0.0:
		_t_pisa = 0.55 / v
		ZarekSonido.en(juego, "damian_paso", dm.global_position, 0.0, 26.0, _rng.randf_range(0.85, 0.95))
		partida.vibrar(24, 0.4)
	return false
var _t_pisa := 0.0
var _t_arr := 0.0

## El bulto va detrás de su mano, atado con una soga. Mientras lo lleve.
func _bulto_tick(delta: float) -> void:
	if _bulto == null or not is_instance_valid(_bulto):
		return
	var dm: GwDamian = juego.damian
	var mano: Vector3 = dm.model.mano_mundo("Left") if dm.model.has_method("mano_mundo") else dm.global_position + dm.global_basis * Vector3(-0.35, 0.85, 0.2)
	var b := _bulto.global_position
	var v := Vector3(dm.global_position.x - b.x, 0, dm.global_position.z - b.z)
	var tira := v.length() - 1.45
	if tira > 0.0:
		var paso := v.normalized() * tira
		b += paso
		_t_arr -= delta
		if _t_arr <= 0.0:
			_t_arr = 1.25
			ZarekSonido.en(juego, "gw_arrastre", b, 2.0, 24.0, _rng.randf_range(0.8, 0.95))
	b.y = move_toward(b.y, dm.global_position.y + 0.14, delta * 2.0)
	_bulto.global_position = b
	_bulto.rotation.y = lerp_angle(_bulto.rotation.y, atan2(v.x, v.z) + PI / 2, minf(1.0, delta * 3.0))
	# en el taller lo suelta
	if dm.planta == "-1" and not dm.tarea.is_empty():
		_soga.visible = false
		_bulto = null
		dm._coge_arma("-1")
		return
	# la soga, solo si se puede ver
	_soga.visible = juego.player.global_position.distance_to(b) < 16.0
	if not _soga.visible:
		return
	var a := mano
	var c := b + v.normalized() * 0.78 + Vector3(0, 0.06, 0)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat_soga)
	var lado := (c - a).cross(Vector3.UP).normalized() * 0.011
	var arr := (c - a).normalized().cross(lado).normalized() * 0.011
	for k in 10:
		var p0 := a.lerp(c, k / 10.0) - Vector3(0, sin(k / 10.0 * PI) * 0.09, 0)
		var p1 := a.lerp(c, (k + 1) / 10.0) - Vector3(0, sin((k + 1) / 10.0 * PI) * 0.09, 0)
		var an := [lado, arr, -lado, -arr]
		for q in 4:
			var u: Vector3 = an[q]
			var w: Vector3 = an[(q + 1) % 4]
			for x in [[p0 + u, u], [p1 + u, u], [p1 + w, w], [p0 + u, u], [p1 + w, w], [p0 + w, w]]:
				im.surface_set_normal((x[1] as Vector3).normalized())
				im.surface_add_vertex(x[0])
	im.surface_end()
	_soga.mesh = im
	_soga.global_transform = Transform3D.IDENTITY

# ================================================================================================== cada fotograma
func tick(delta: float) -> void:
	if not activa or fase == F.NO:
		return
	t += delta
	if _pro and fase != F.ARMARIO:      # se ha cargado otra parte en pleno prólogo
		_fuera_inicio()
	_bulto_tick(delta)
	corte.tick(delta)
	gesto.tick(delta)
	ojos.tick(delta)
	caza.tick(delta)
	abel.tick(delta)
	parte5.tick(delta)
	parte6.tick(delta)
	mis.tick(delta)
	alma.tick(delta)
	preguntas.tick(delta)
	miedo.tick(delta)
	sierra.tick(delta)
	rutina.tick(delta)
	_nora_tick(delta)
	_radio_tick(delta)
	_pilas_tick(delta)
	_primera_luz()
	var pl: AetherPlayerFP = juego.player
	var p := pl.global_position
	var sala: String = juego.lbl_sala.text.get_slice(" · ", 0)
	match fase:
		F.ARMARIO:
			_escena_tick(delta)
		F.MESA:
			if not hechos.has("titulo1") and juego.historia.escondido.is_empty():
				hechos["titulo1"] = true
				partida.titulo(PARTES[F.ARMARIO][0], PARTES[F.ARMARIO][1], AIRE[F.ARMARIO])
			if sala == "Comedor" and not hechos.has("mesa"):
				hechos["mesa"] = true
				juego.aviso("Cinco platos. Aquí cenamos. No hay nadie.")
				_a(F.RADIO)
		F.TALLER:
			_tomas_tick(delta, p)
	_tomas_vive(delta, p)
	_madre_arriba(delta, p)

## La radio de Inés: tres toques, silencio, tres toques. Suena de verdad en la que lleva Evan, bajito.
func _radio_tick(delta: float) -> void:
	if not tiene_radio or partida.preso or ocupado():
		return
	_t_radio -= delta
	if _t_radio > 0.0:
		return
	_t_radio = _rng.randf_range(95.0, 150.0)
	tocar_radio()
	_tres_toques()

## Por qué son tres, y qué falta. La primera vez que suena en calma, Evan se acuerda; la siguiente, contesta. (Quien esté atento, ya sabe que no es ella.)
func _tres_toques() -> void:
	if juego.damian.estado != GwDamian.S.PATRULLA or not juego.historia.escondido.is_empty() or fase >= F.JUEGA:
		return
	var tt := get_tree()
	if not hechos.has("costumbre"):
		hechos["costumbre"] = true
		_t_radio = 70.0
		tt.create_timer(2.2, false).timeout.connect(func(): juego.aviso("Tres. De niños, cuando en casa gritaban, daba tres golpes en mi pared: «estoy aquí»."))
		tt.create_timer(7.4, false).timeout.connect(func(): juego.aviso("Yo contestaba con uno. Y ella, con dos: «duérmete»."))
	elif not hechos.has("contesto"):
		hechos["contesto"] = true
		tt.create_timer(2.6, false).timeout.connect(func():
			ZarekSonido.en(juego, "gw_clic", juego.player.camera.global_position + Vector3(0, -0.6, 0), -2.0, 6.0, 1.5)
			partida.vibrar(40, 0.6)
			juego.aviso("Un toque. «Te oigo»."))
		tt.create_timer(10.0, false).timeout.connect(func(): juego.aviso("Nada. No ha contestado con dos. No me habrá oído."))

## Sale del armario: la enciende sola la primera vez (a oscuras no se sabía ni por dónde empezar).
func _primera_luz() -> void:
	if fase == F.MESA and not hechos.has("luz1") and juego.historia.escondido.is_empty() and not partida.sin_linterna:
		hechos["luz1"] = true
		juego.flash.visible = true
		ZarekSonido.en(juego, "interruptor", juego.player.camera.global_position, -14.0, 4.0, 1.6)

## La linterna gasta: unos catorce minutos encendida. Con poca, amarillea y falla; del todo no se apaga nunca.
var _t_falla := 20.0
func _pilas_tick(delta: float) -> void:
	if partida.sin_linterna:
		return
	if juego.flash.visible:
		bateria = maxf(0.0, bateria - delta * 100.0 / 840.0 * (1.0 + 1.6 * partida._cerca))      # con ella cerca, la luz se le va
	if bateria > 25.0:
		return
	_t_falla -= delta
	if _t_falla <= 0.0 and juego.flash.visible:
		_t_falla = lerpf(6.0, 26.0, bateria / 25.0) * _rng.randf_range(0.7, 1.3)
		juego.falla_linterna = maxf(juego.falla_linterna, 1.6)
		partida.consejo("pilas", "A la linterna le quedan pocas pilas. Apágala donde no haga falta.")

func luz_pilas() -> float:
	return 1.0 if not activa else lerpf(0.4, 1.0, clampf(bateria / 25.0, 0.0, 1.0))

func tocar_radio() -> void:
	var c: Vector3 = juego.player.camera.global_position + juego.player.global_basis * Vector3(0.25, -0.6, -0.1)
	for i in 3:
		get_tree().create_timer(i * 0.42, false).timeout.connect(func():
			ZarekSonido.en(juego, "gw_clic", c, -4.0, 6.0, 1.5)
			ZarekSonido.en(juego, "estatica", c, -20.0, 5.0, 1.3)
			partida.vibrar(22, 0.35))
	juego.damian.oir(juego.player.global_position, 3.5)

## Al principio solo se la oye: pasos arriba cuando Evan está debajo de su cuarto.
var _t_arriba := 60.0
func _madre_arriba(delta: float, p: Vector3) -> void:
	if fase < F.MESA:
		return
	_t_arriba -= delta
	if _t_arriba <= 0.0 and p.y < 3.0 and p.y > 0.0:
		_t_arriba = _rng.randf_range(70.0, 130.0)
		var m: Vector3 = juego.madre.global_position
		for i in 5:
			get_tree().create_timer(i * 0.62, false).timeout.connect(func(): ZarekSonido.en(juego, "gw_crujido_casa" if i % 2 == 0 else "paso_madera", m + Vector3(i * 0.3, 0, 0), 2.0, 30.0, 0.7))

## Un eslabón menos. Con el ruido, él sube a ver qué ha sido.
func eslabon_cortado(n: int) -> void:
	if n >= 3:
		parte6.cadena_cortada()
		return
	juego.aviso(["", "Uno. Quedan dos.", "Dos. Queda uno. ¡Uno solo!"][mini(n, 2)])
	var dm: GwDamian = juego.damian
	if n == 1 and corte.tapado:          # el trueno ha tapado el ruido: esta vez no viene
		partida.guardar()
		return
	if dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE]:
		get_tree().create_timer(2.5, false).timeout.connect(func():
			if n == 2:
				ZarekSonido.en(juego, "gw_campanilla_sola", juego.madre.global_position + Vector3(0, 1, 0), 6.0, 60.0, 0.9)
				juego.aviso("La campanilla, arriba. Lo está llamando. Viene. ¡Escóndete!")
			else:
				juego.aviso("Ha oído saltar el hierro. Viene a mirar. Escóndete.")
			dm.llamar(GwRelato.CADENA + Vector3(0, -1.1, -1.4)))
	partida.guardar()

func hoja_rota() -> void:
	hechos["rota"] = true
	juego.aviso("¡No! Se ha partido el perno de la cizalla. Así ya no corta. Necesito otro.")
	get_tree().create_timer(5.0, false).timeout.connect(func(): juego.aviso("Un eslabón. Y entra aire frío de algún sitio. Alguien se ha dejado una ventana abierta."))
	juego.damian.llamar(GwRelato.CADENA + Vector3(0, -1.1, -1.4))
	_a(F.ROTA)

# ================================================================================================== lo que se toca
## Dentro de un escondite: lo que ofrece USAR ({} = nada; null = lo normal, SALIR).
func en_escondite() -> Variant:
	if fase == F.ARMARIO or miedo.sin_salir:
		return {}
	if fase == F.SALIR:
		return {"k": "relato", "id": "papel", "s": 0.0, "txt": "LEER EL PAPEL"}
	return null

func _pt(id: String, p: Vector3, txt: String, r := 2.0, peso := 0.5) -> Dictionary:
	return {"k": "relato", "id": id, "p": p, "txt": txt, "r": r, "peso": peso}

func puntos() -> Array:
	if not activa or ocupado():
		return []
	var r := []
	if fase in [F.MESA, F.RADIO]:
		r.append(_pt("mochila", MOCHILA + Vector3(0, 0.3, 0), "ABRIR MI MOCHILA", 2.4, 0.3))
	if not hechos.has("telefono"):
		r.append(_pt("telefono", TELEFONO + Vector3(0, 0.95, 0), "PROBAR EL TELÉFONO", 1.9))
	if partida.salud < 96.0 or not hechos.has("olla"):
		r.append(_pt("olla", OLLA + Vector3(0, 0.15, 0), "COMER DE LA OLLA" if hechos.has("olla") else "MIRAR LA OLLA", 2.0, 0.45))
	if partida.salud < 70.0 or juego.player.stamina < juego.player.stamina_max * 0.6:
		for i in GRIFOS.size():
			if partida.tiempo - float(_bebido.get(i, -999.0)) > 90.0:
				var g: Array = GRIFOS[i]
				r.append(_pt("grifo_%d" % i, g[0], "BEBER DEL GRIFO", 1.8, 0.7))
	if fase == F.PUERTA:
		r.append(_pt("cadena", CADENA, "MIRAR LA CADENA", 2.5, 0.3))
	elif fase in [F.CORTAR] and aceite == 0 and int(partida.inventos.llevo["aceite"]) > 0:
		r.append(_pt("aceitar", CADENA, "ACEITAR LA CIZALLA", 2.3, 0.2))
	elif fase in [F.CORTAR]:
		r.append(_pt("cortar", CADENA, "CORTAR LA CADENA", 2.3, 0.25))
	if fase in [F.ROTA, F.BOSQUE, F.VUELTA, F.POZO, F.AGUA]:
		r.append(_pt("sin_perno", CADENA, "MIRAR LA CADENA", 2.3, 0.25))
	if fase == F.TALLER and _segueta and _segueta.visible:
		r.append(_pt("segueta", MESA_SEG, "COGER LA CIZALLA", 2.1, 0.3))
	if not hechos.has("gas_tomas") and _gasolina and _gasolina.visible and fase >= F.PUERTA:
		r.append(_pt("gasolina", GASOLINA + Vector3(0, 0.2, 0), "COGER LA GASOLINA", 2.0, 0.6))
	r += _puntos_nora()
	r += abel.puntos()
	r += parte5.puntos()
	r += parte6.puntos()
	r += ojos.puntos()
	r += rutina.puntos()
	r += mis.puntos()
	r += alma.puntos()
	return r

## Agua de los grifos: quita poca cosa (hasta la mitad de la salud), pero no es carne. Hace ruido, y cada uno tarda en volver a servir.
const GRIFOS := [[Vector3(-4.55, 1.66, -2.50)], [Vector3(-5.50, 5.26, -7.35)], [Vector3(-8.75, 5.26, 1.50)], [Vector3(3.50, 5.26, -4.85)], [Vector3(3.50, 5.26, -5.60)], [Vector3(7.10, 1.80, -14.40)], [Vector3(7.43, 1.80, -1.70)]]
var _bebido := {}
func _beber(i: int) -> void:
	var p: Vector3 = GRIFOS[i][0]
	_bebido[i] = partida.tiempo
	var g: Node = ZarekSonido.en(juego, "grifo", p, -8.0, 12.0)
	juego.damian.oir(p, 6.0)
	var t: float = juego.evan.mano.beber(p) if juego.evan else 0.0
	get_tree().create_timer(maxf(0.4, t), false).timeout.connect(func():
		partida.salud = maxf(partida.salud, minf(70.0, partida.salud + 14.0))
		juego.player.stamina = juego.player.stamina_max
		juego.aviso(["Agua helada. Sabe a hierro, pero es agua.", "Fría. Me despeja."][mini(_bebido.size() - 1, 1)])
		if is_instance_valid(g):
			g.queue_free())

func usar(o: Dictionary) -> void:
	if String(o["id"]).begins_with("grifo_"):
		_beber(int(String(o["id"]).trim_prefix("grifo_")))
		return
	if String(o["id"]).begins_with("mi") and mis.usar(o):
		return
	if String(o["id"]).begins_with("alma_") and alma.usar(o):
		return
	if String(o["id"]).begins_with("rut_"):
		rutina.usar(o)
		return
	match String(o["id"]):
		"papel":
			juego.historia.nota_extra("papel de Inés", "La letra de Inés", PAPEL)
			partida.sin_linterna = false          # se la ha dejado ella, en el regazo: a oscuras no se encontraba nada
			juego.flash.visible = false
			partida.consejo("linterna_ines", "Inés te ha dejado la linterna. LUZ la enciende y la guarda. Damian ve la luz: apágala si oyes sus pasos.")
			_a(F.MESA)
		"mochila":
			if juego.evan:
				juego.evan.mano.toca(o["p"], 1.4)
			ZarekSonido.en(juego, "cortina", o["p"], -8.0, 6.0, 1.4)
			partida.sin_linterna = false
			juego.flash.visible = true
			tiene_radio = true
			hechos["mesa"] = true
			juego.aviso("Mi radio. Cada uno llevaba la suya.")
			get_tree().create_timer(2.2, false).timeout.connect(func():
				tocar_radio()
				get_tree().create_timer(2.0, false).timeout.connect(func():
					tocar_radio()
					juego.aviso("Tres toques. Tres toques. Es como llamaba Inés a mi puerta. ¡Es su radio!")
					_t_radio = 60.0))
			_a(F.PUERTA)
		"telefono":
			hechos["telefono"] = true
			if juego.evan:
				juego.evan.mano.toca(o["p"], 1.3)
			ZarekSonido.en(juego, "telefono", o["p"], -14.0, 6.0, 0.6)
			juego.aviso("Nada. El cable está cortado a ras de pared.")
		"olla":
			if not hechos.has("olla"):
				hechos["olla"] = true
				juego.aviso("La olla que trajimos. La calentamos aquí. Sigue tibia.")
				return
			comido += 1
			partida.salud = minf(100.0, partida.salud + 45.0)
			partida.sangrando = false
			partida.marca.come()
			ZarekSonido.en(juego, "gw_loza", o["p"], -6.0, 8.0)
			if juego.evan:
				juego.evan.mano.comer(o["p"])
			juego.aviso(["Sabe mejor que anoche. No me había dado cuenta del hambre que tenía.", "Todavía queda. Menos mal que trajimos tanta.", "Me siento mejor. Qué raro: juraría que había menos."][mini(comido - 1, 2)])
			partida.guardar()
		"cadena":
			juego.aviso("Una cadena nueva, por dentro. Alguien la estaba cortando: van tres eslabones marcados. Tomás. Sus herramientas siguen aquí.")
			get_tree().create_timer(5.5, false).timeout.connect(func(): juego.aviso("Falta la cizalla. Y hay sangre. Se han llevado algo a rastras hacia el sótano."))
			_a(F.LLAVE)
		"cortar":
			if corte.i >= 1 and not mis.hecha("afila") and fase == F.CORTAR:
				juego.aviso("Resbala. La hoja está mellada: así no corta ni un alambre.")
				return
			corte.abrir()
		"sin_perno":
			juego.aviso("Queda un eslabón, pero a la cizalla se le ha partido el perno: no corta. Alguien ha salido por la ventana del lavadero. Hay que ir por ahí." if fase == F.ROTA else "Queda un eslabón. Con otro perno en la cizalla, saldría de aquí.")
		"aceitar":
			partida.inventos.llevo["aceite"] -= 1
			aceite = 1
			ZarekSonido.en(juego, "goteo", CADENA, -8.0, 6.0)
			juego.aviso("Aceite en el eje. Ahora cierra mejor, y sonará menos.")
		"segueta":
			if juego.evan:
				juego.evan.mano.coger(_segueta)
			_segueta.visible = false
			ZarekSonido.en(juego, "impacto_metal", o["p"], -10.0, 8.0, 1.3)
			juego.aviso("La tengo. Ahora, arriba, sin que me oiga.")
			_a(F.CORTAR)
			_vuelve_damian()
		"gasolina":
			if not partida.inventos.cabe("gasolina"):
				juego.aviso("Pesa. No me cabe: tendría que dejar algo.")
				return
			partida.inventos.llevo["gasolina"] += 1
			hechos["gas_tomas"] = true
			_gasolina.visible = false
			if juego.evan:
				juego.evan.mano.coger(_gasolina)
			ZarekSonido.en(juego, "chapoteo", o["p"], -10.0, 8.0, 1.2)
			juego.aviso("Gasolina, detrás de los abrigos. La escondió Tomás: es su manera de tapar las cosas. La guardo.")
			partida.guardar()
		_:
			if not _usar_nora(o) and not abel.usar(o) and not parte5.usar(o) and not parte6.usar(o):
				ojos.usar(o)

## Una puerta con llave que no se puede abrir (puertas.gd).
func puerta_cerrada(id: String) -> void:
	if activa:
		abel.puerta_cerrada(id)

## Cerraduras: con las horquillas de Nora y el dedo.
func forzar(d: Dictionary, quien: Vector3) -> bool:
	if not activa or not hechos.has("hoja"):
		return false
	var n := Vector3(float(d["n"][0]), 0.0, float(d["n"][1]))
	var c: Vector3 = juego.puertas.centro(d)
	if (quien - c).dot(n) < 0.0:
		n = -n
	var q := c
	if d.has("candado_n") and is_instance_valid(d["candado_n"]):
		q = GwHistoria._centro(d["candado_n"])
	elif d.has("pomos"):
		var a: Vector3 = (d["pomos"][0][1] as Node3D).global_position
		var b: Vector3 = (d["pomos"][1][1] as Node3D).global_position
		q = a if a.distance_to(quien) < b.distance_to(quien) else b
	var h := _pon("greywood/hogar/horquilla", q, 0.0)
	var base := Basis(Vector3.UP.cross(n).normalized(), Vector3.UP, n) * Basis(Vector3.UP, PI / 2)
	h.global_basis = base
	h.global_position = q + n * 0.05
	gesto.abrir({"id": "ganzua", "tipo": "ganzua", "meta": 3.0, "ojo": q + n * 0.42 + Vector3(0, 0.07, 0), "mira": q, "oye": 9.0,
		"txt": "Mueve la horquilla despacio. Donde más tiemble, aguanta",
		"ang": func(a: float): h.global_basis = Basis(n, a * 1.1) * base,
		"fin": func():
			h.queue_free()
			d["libre"] = true
			ZarekSonido.en(juego, "llaves", q, -8.0, 10.0)
			if d.has("candado_n"):
				juego.puertas._quitar_candado(d)
			juego.aviso("Cede.")
			hechos["forzada_" + String(d["id"])] = true
			partida.guardar(),
		"deja": func(): h.queue_free()})
	return true

## Lo que se puede reconocer en una foto (camara.gd).
func sujetos() -> Array:
	var r := []
	if not activa:
		return r
	r.append(["tomas", GANCHO + Vector3(0, 1.3, 0) if not _descolgado() else GwSeis.MESA + Vector3(-0.5, 0.35, 0)])
	r.append(["nora", nora_p + Vector3(0, 0.6, 0)])
	r.append(["ines", parte6.ines.global_position + Vector3(0, 0.3, 0)])
	r.append(["sello", GwSeis.C + Vector3(0, 0.1, 0)])
	r.append(["despensa", Vector3(4.75, 1.75, -5.55)])
	r.append(["abel", abel.abel_p + Vector3(0, 0.6, 0)])
	r.append(["olla", OLLA + Vector3(0, 0.15, 0)])
	r.append(["cadena", CADENA])
	r.append(["taller", MESA_SEG + Vector3(0, 0.3, 0)])
	if partida.acertijos.sitios.has("cuna"):
		r.append(["cuna", partida.acertijos.sitios["cuna"]])
	for tr in caza.trampas:
		r.append(["cepo", (tr["p"] as Vector3) + Vector3(0, 0.2, 0)])
	return r

func fotografiado(id: String) -> void:
	hechos["foto_" + id] = true

## El cinto de Damian (acecho.gd): la primera vez, la llave del taller.
func roba(empujon := false) -> bool:
	if not activa or fase != F.LLAVE:
		return false
	juego.puertas.por_id(P_TALLER)["libre"] = true
	if empujon:
		ZarekSonido.en(juego, "llaves", juego.player.camera.global_position, -4.0, 8.0)
	juego.damian.mente.siente("robo")
	juego.aviso("¡Las llaves! Se me han quedado en la mano al empujarle. ¡Corre!" if empujon else "La llave, todavía tibia de su cuerpo. Es la del taller.")
	_a(F.TALLER)
	return true

## Con la cizalla en la mano, él baja a su taller: se le oye en la escalera.
func _vuelve_damian() -> void:
	var dm: GwDamian = juego.damian
	if dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] and dm.planta != "-1":
		dm.manda(0, 40.0)
		get_tree().create_timer(1.5, false).timeout.connect(func():
			ZarekSonido.en(juego, "puerta_crujido", Vector3(4.5, 1.8, -1.0), 4.0, 40.0, 0.8)
			juego.aviso("Arriba se ha abierto una puerta. Baja."))

# ================================================================================================== Tomás
## Colgado del gancho por la espalda de la camisa, con los pies a un palmo del suelo. Gira muy despacio, gotea y la
## cadena cruje: se le oye antes de verlo.
var _t_giro := 0.0
var _t_gotea := 1.0
func _poner_tomas() -> void:
	_tomas = Node3D.new()
	_tomas.name = "Tomas"
	add_child(_tomas)
	_tomas.global_position = GANCHO + Vector3(0, 1.82, 0)
	var techo := -2.6 + 3.05
	var hi := juego.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(GANCHO + Vector3(0, 1.8, 0), GANCHO + Vector3(0, 4.0, 0), 1))
	if not hi.is_empty():
		techo = float(hi["position"].y)
	var c := _pon("greywood/amigos/tomas", _tomas.global_position, 0.0, Vector3.ZERO, _tomas)
	_enfria(c)
	_tomas_c = c
	if c:
		c.visible = not _descolgado()
	_pon("zarek/kit/gancho_s", _tomas.global_position + Vector3(0, 0.05, -0.02), PI / 2, Vector3.ZERO, _tomas)
	# la cadena, eslabón a eslabón, hasta la viga
	var y: float = _tomas.global_position.y + 0.17
	var k := 0
	while y < techo:
		var e := _pon("greywood/hogar/eslabon", Vector3(GANCHO.x, y, GANCHO.z - 0.02), PI / 2 * (k % 2), Vector3.ZERO, _tomas)
		if e:
			e.scale = Vector3.ONE * 0.9
		y += 0.058
		k += 1
	var ra: GwRastros = juego.rastros
	if ra:
		ra._suelo("-1", "sangre_charco_3", GANCHO.x, GANCHO.z, 1.5, 1.5, 0.4, GwRastros.FRESCA)
		ra._suelo("-1", "sangre_salpicadura_1", GANCHO.x + 0.3, GANCHO.z + 0.2, 1.7, 1.7, 1.4, GwRastros.FRESCA)
		ra._rastro("-1", [Vector2(6.6, -7.3), Vector2(7.6, -5.6), Vector2(GANCHO.x, GANCHO.z)], GwRastros.FRESCA)
		ra._cerrar_grupos()

## Los cuerpos: sin brillo de más, con sombra y sin desaparecer a lo lejos.
func _enfria(n: Node3D) -> void:
	if n == null:
		return
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		g.ignore_occlusion_culling = true
		g.lod_bias = 2.0
		for i in g.mesh.get_surface_count():
			var m := g.mesh.surface_get_material(i) as BaseMaterial3D
			if m:
				m.metallic_specular = 0.35
				m.albedo_color = Color(0.4, 0.385, 0.375) if "body" in m.resource_name or "piel" in m.resource_name else Color(0.52, 0.5, 0.48)
				m.cull_mode = BaseMaterial3D.CULL_DISABLED if "hair" in m.resource_name or "long" in m.resource_name or "short" in m.resource_name or "pony" in m.resource_name else m.cull_mode

## Al volver del bosque, en el gancho ya no hay nadie: Damian se lo ha llevado a la despensa (seis.gd).
var _tomas_c: Node3D
func _descolgado() -> bool:
	return fase >= F.CASA

func _tomas_vive(delta: float, p: Vector3) -> void:
	if _tomas_c and _tomas_c.visible == _descolgado() and p.distance_to(GANCHO) > 6.0:
		_tomas_c.visible = not _descolgado()
	if _descolgado() and not hechos.has("gancho_vacio") and p.y < -0.6 and p.distance_to(GANCHO) < 5.0 and partida.foto._visible_en_camara(GANCHO + Vector3(0, 1.6, 0), 6.0):
		hechos["gancho_vacio"] = true
		if juego.ambiente:
			juego.ambiente.callar(6.0)
		if juego.evan:
			juego.evan.asustar(0.8)
		juego.aviso("El gancho está vacío. Todavía gotea. ¿Dónde se lo ha llevado?")
	if _tomas == null or p.y > -0.6 or p.distance_to(GANCHO) > 14.0:
		return
	_t_giro += delta
	_tomas.rotation = Vector3(sin(_t_giro * 0.83) * 0.012, 0.5 + sin(_t_giro * 0.21) * 0.75 if mira_tomas == INF else mira_tomas + sin(_t_giro * 0.6) * 0.05, sin(_t_giro * 0.71 + 1.0) * 0.014)
	_t_gotea -= delta
	if _t_gotea <= 0.0:
		_t_gotea = _rng.randf_range(0.9, 3.4)
		ZarekSonido.en(juego, "goteo", GANCHO, -4.0, 9.0, _rng.randf_range(0.8, 1.0))
		if _rng.randf() < 0.22:
			ZarekSonido.en(juego, "gw_cuerda", GANCHO + Vector3(0, 2.6, 0), -2.0, 11.0, 0.7)

var _t_tomas := -1.0
func _tomas_tick(delta: float, p: Vector3) -> void:
	if hechos.has("tomas"):
		return
	var c := GANCHO + Vector3(0, 1.5, 0)
	var cam: Camera3D = juego.player.camera
	if _t_tomas < 0.0:
		if p.distance_to(GANCHO) < 7.0 and (juego.flash.visible or p.distance_to(GANCHO) < 2.8) and cam.is_position_in_frustum(c) and (-cam.global_basis.z).dot((c - cam.global_position).normalized()) > 0.9 and partida.foto._visible_en_camara(c, 7.0):
			_t_tomas = 0.0
			if juego.evan:
				juego.evan.asustar(1.6)
			# del susto se le va de la mano: rueda y se queda alumbrándole los zapatos
			if partida.linterna:
				partida.linterna.cae(Vector3(0.0, 0.6, 0.0) + (GANCHO - p).slide(Vector3.UP).normalized() * 1.1, "La linterna. ¿Dónde…? Ahí.")
			ZarekSonido.en(juego, "susto", c, 0.0, 16.0)
			partida.vibrar(260, 0.9)
			if juego.ambiente:
				juego.ambiente.callar(5.0)
		return
	_t_tomas += delta
	if _t_tomas > 2.2:
		hechos["tomas"] = true
		juego.aviso("Tomás. No. No, no, no…")
		get_tree().create_timer(2.6, false).timeout.connect(func(): juego.aviso("Le falta una pierna. Se la ha… cortado."))
		get_tree().create_timer(5.0, false).timeout.connect(func(): juego.aviso("La cizalla está ahí, en la mesa, detrás de él."))


# ================================================================================================== Nora
## La ventana del lavadero está abierta: por ahí salió Nora. Sus cintas llevan a ella. Al volver, la han clavado.
const VENTANA := Vector3(6.0, 1.75, -12.0)
const NORA_Q := Vector2(67.4, -12.6)
var nora_p := Vector3.INF
var nora_d := Vector3.FORWARD
var _tablas: Array = []
var _cortina: Node3D
var _nora: Node3D
var _moch_n: Node3D
var _t_nora := 0.0

func _poner_nora() -> void:
	var casa: Node = juego.get_node_or_null("casa")
	if casa:
		for mi in casa.find_children("*", "MeshInstance3D", true, false):
			var n := String(mi.name)
			if "vidrio" in n or "moldura" in n or "oro" in n or "madera" in n:
				GwMundo.corta(mi, AABB(Vector3(5.6, 1.6, -12.47), Vector3(0.8, 0.98, 0.94)))
	# su árbol: el tronco grueso más cercano al sitio
	var t: Array = caza._arbol(NORA_Q, [], 6.0)
	if t.is_empty():
		t = [NORA_Q.x, NORA_Q.y, 0.2]
	var c := Vector3(float(t[0]), 0, float(t[1]))
	nora_d = (Vector3(65.6, 0, -15.4) - c)
	nora_d.y = 0.0
	nora_d = nora_d.normalized()
	nora_p = c + nora_d * (float(t[2]) + 0.2)
	var yaw := atan2(nora_d.x, nora_d.z)
	_nora = _pon("greywood/amigos/nora", nora_p, yaw)
	_enfria(_nora)
	var b := Basis(Vector3.UP, yaw)
	var ce: Node3D = partida.trampas._modelo("cepo")
	add_child(ce)
	ce.global_position = nora_p + b * Vector3(0.31, 0.03, 0.8)
	ce.rotation.y = yaw + 0.3
	# la cinta, todavía en la muñeca, y el ovillo que se le cayó
	var ci: Node3D = partida.lugares.mundo.pieza("cinta_nora", nora_p + b * Vector3(0.45, 0.075, 0.2), yaw, self)
	if ci:
		ci.rotation = Vector3(-1.25, yaw + 0.4, 0)
		ci.scale = Vector3.ONE * 0.8
	var cq := GwMundo.CABANA + Basis(Vector3.UP, GwMundo.CABANA_R) * Vector3(0.2, 0.8, -1.8)
	_cuerda_cab = _pon("greywood/hogar/cuerda_rollo", cq, 0.4)
	_moch_n = _pon("greywood/objetos/o_mochila", nora_p + b * Vector3(-0.75, 0, 0.25), yaw + 2.1)
	partida.lugares._apagar(_moch_n, Color(0.3, 0.42, 0.36))      # de noche, a la luz de la linterna, el rojo parecía un trozo de carne
	for q in [[Vector3(0.28, 0.012, 0.85), 1.1, "sangre_charco_3"], [Vector3(0.1, 0.014, 0.35), 0.8, "sangre_charco_1"], [Vector3(0.35, 0.013, 1.7), 0.9, "sangre_salpicadura_2"]]:
		_charco(nora_p + b * (q[0] as Vector3), float(q[1]), String(q[2]))
	for i in 9:
		# por dónde se arrastró hasta el árbol
		_charco(nora_p + b * Vector3(0.35 + sin(i * 1.3) * 0.2, 0.012, 2.2 + i * 0.55), 0.42, "sangre_salpicadura_%d" % (1 + i % 3))

func _charco3(p: Vector3, t: float, tex: String) -> MeshInstance3D:
	return _charco(p, t, tex)

func _charco(p: Vector3, t: float, tex: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(t, t)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://zarek/terror/%s.png" % tex)
	m.albedo_color = Color(0.5, 0.42, 0.4)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.35
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.global_position = p
	mi.rotation.y = _rng.randf() * TAU
	return mi

## Las tablas que clava Damian por dentro.
func _ventana(clavada: bool) -> void:
	if clavada and _tablas.is_empty():
		for i in 4:
			var n := _pon("zarek/kit/tabla_vieja", Vector3(5.98, 1.72 + i * 0.23, -12.0), 0.0)
			if n == null:
				continue
			var c := GwPuertas._caja(n)
			var k: float = 1.35 / maxf(0.05, maxf(c.size.x, maxf(c.size.y, c.size.z)))
			var eje := c.size.max_axis_index()
			n.scale = Vector3.ONE * k
			n.rotation = Vector3(0, PI / 2, 0) if eje == 0 else (Vector3(PI / 2, 0, 0) if eje == 1 else Vector3.ZERO)
			n.rotate_x((-1.0 if i % 2 == 0 else 1.0) * 0.09)
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).material_override = juego.material("madera")
			_tablas.append(n)

func _puntos_nora() -> Array:
	var r := []
	var p: Vector3 = juego.player.global_position
	match fase:
		F.ROTA:
			if p.x > 5.9:
				r.append(_pt("ventana", VENTANA, "SALIR POR LA VENTANA", 2.4, 0.4))
		F.BOSQUE:
			if p.x < 6.0 and p.distance_to(VENTANA) < 5.0:
				r.append(_pt("ventana_e", VENTANA, "VOLVER A ENTRAR", 2.4, 0.6))
			if hechos.has("nora"):
				r.append(_pt("moch_nora", _moch_n.global_position + Vector3(0, 0.25, 0), "ABRIR SU MOCHILA", 2.3, 0.4))
		F.VUELTA:
			r.append(_pt("clavada", VENTANA, "MIRAR LA VENTANA", 3.0, 0.4))
		F.POZO:
			if not hechos.has("cuerda_pozo"):
				r.append(_pt("atar", GwMundo.POZO + Vector3(0, 1.0, 0), "ATAR LA CUERDA" if int(partida.inventos.llevo["cuerda"]) > 0 else "MIRAR EL POZO", 2.8, 0.5))
			else:
				r.append(_pt("bajar", GwMundo.POZO + Vector3(0, 1.0, 0), "BAJAR POR LA CUERDA", 2.8, 0.5))
	if fase in [F.BOSQUE, F.VUELTA, F.POZO]:
		if not hechos.has("cuerda_cab") and _cuerda_cab:
			r.append(_pt("cuerda_cab", _cuerda_cab.global_position + Vector3(0, 0.1, 0), "COGER LA CUERDA", 2.1, 0.5))
		var t := GwMundo.TORRE
		if p.y < 1.0:
			r.append(_pt("torre", t + Vector3(0, 1.3, 1.6), "SUBIR AL PUESTO", 2.3, 0.6))
		elif p.distance_to(t) < 7.0:
			r.append(_pt("torre_b", t + Vector3(0, 5.6, 1.3), "BAJAR", 2.2, 0.8))
	return r
var _cuerda_cab: Node3D

func _escala_torre(sube: bool) -> Array:
	var t := GwMundo.TORRE
	var l := []
	var a := t + Vector3(0, 0, 1.95)
	var b := t + Vector3(0, 5.2, 1.42)
	if sube:
		l.append({"p": a, "yaw": 0.0, "pitch": 0.35, "ojo": 1.5, "t": 0.6, "suave": true})
		l.append({"p": b + Vector3(0, -0.5, 0.1), "yaw": 0.0, "pitch": 0.15, "ojo": 1.45, "t": 4.6, "son": "paso_madera", "cada": 0.46, "vol": -8.0})
		l.append({"p": t + Vector3(0, 5.22, 0.55), "yaw": 0.0, "pitch": -0.15, "ojo": 1.2, "t": 1.0, "suave": true, "fin": "paso_madera"})
		l.append({"p": t + Vector3(0, 5.22, 0.2), "yaw": -1.0, "pitch": -0.05, "ojo": 1.62, "t": 1.2, "suave": true})
	else:
		l.append({"p": t + Vector3(0, 5.22, 0.6), "yaw": 0.0, "pitch": -0.5, "ojo": 1.4, "t": 0.8, "suave": true})
		l.append({"p": b + Vector3(0, -0.3, 0.1), "yaw": 0.0, "pitch": -0.2, "ojo": 1.4, "t": 0.9, "suave": true})
		l.append({"p": a, "yaw": 0.0, "pitch": 0.0, "ojo": 1.5, "t": 3.8, "son": "paso_madera", "cada": 0.42, "vol": -8.0, "fin": "paso_hierba"})
		l.append({"p": a + Vector3(0, 0, 0.3), "yaw": 0.0, "pitch": 0.0, "ojo": 1.62, "t": 0.4, "suave": true})
	return l

func _usar_nora(o: Dictionary) -> bool:
	match String(o["id"]):
		"ventana":
			paso.recorre(GwPaso.ventana(Vector3(6.75, 0.8, -12.0), Vector3(4.7, 0.0, -12.0), 0.85), func():
				_a(F.BOSQUE)
				juego.aviso("Una cinta roja en el árbol. Es de Nora: siempre las lleva en la mochila."))
		"ventana_e":
			paso.recorre(GwPaso.ventana(Vector3(4.7, 0.0, -12.0), Vector3(6.9, 0.8, -12.0), 1.65), func(): _a(F.ROTA))
		"torre":
			paso.recorre(_escala_torre(true), func():
				if not hechos.has("torre"):
					hechos["torre"] = true
					juego.aviso("Desde aquí se ve todo. Al este, un barranco con un árbol caído. Detrás, una ventana con luz.")
					get_tree().create_timer(6.0, false).timeout.connect(func(): juego.aviso("Y las cintas siguen hacia allí. Algunas se desvían… el nudo es distinto."))
					partida.guardar())
		"torre_b":
			paso.recorre(_escala_torre(false))
		"moch_nora":
			_abre_mochila_nora()
		"clavada":
			if not hechos.has("clavada"):
				hechos["clavada"] = true
				_ventana(true)
			juego.aviso("La han clavado por dentro. Sabe que estoy fuera.")
			get_tree().create_timer(4.5, false).timeout.connect(func(): juego.aviso("El dibujo de Nora: un pozo, y una flecha hacia la casa. Al oeste."))
			_a(F.POZO)
		"cuerda_cab":
			if not partida.inventos.cabe("cuerda"):
				juego.aviso("No me cabe. Tengo que dejar algo.")
				return true
			hechos["cuerda_cab"] = true
			partida.inventos.llevo["cuerda"] += 1
			if juego.evan:
				juego.evan.mano.coger(_cuerda_cab)
			_cuerda_cab.visible = false
			juego.aviso("Una cuerda larga, de escalada. No es suya: se la quitó a alguien.")
			partida.guardar()
		"atar":
			if int(partida.inventos.llevo["cuerda"]) <= 0:
				hechos["pozo_visto"] = true
				juego.aviso("Hondo. Abajo se oye agua, y sube aire. Con una cuerda se podría bajar.")
				return true
			var m: GwMundo = partida.lugares.mundo
			m.cuerda.visible = true
			gesto.abrir({"id": "atar", "tipo": "gira", "meta": 3.0, "ojo": GwMundo.POZO + _hacia(GwMundo.POZO, 1.25) + Vector3(0, 1.75, 0), "mira": GwMundo.POZO + Vector3(0.05, 1.72, 0.0), "txt": "Da tres vueltas a la cuerda", "snd": "gw_cuerda", "cada": 0.6, "vol": -6.0,
				"al": m.ata,
				"fin": func():
					partida.inventos.llevo["cuerda"] -= 1
					hechos["cuerda_pozo"] = true
					m.ata(1.0)
					juego.aviso("Aguanta. Creo.")
					partida.guardar(),
				"deja": func(): m.cuerda.visible = false})
		"bajar":
			_baja_pozo()
		_:
			return false
	return true

func _hacia(c: Vector3, m: float) -> Vector3:
	var v: Vector3 = juego.player.global_position - c
	v.y = 0.0
	return v.normalized() * m

func _abre_mochila_nora() -> void:
	if juego.evan:
		juego.evan.mano.toca(_moch_n.global_position + Vector3(0, 0.25, 0), 1.6)
	ZarekSonido.en(juego, "cortina", _moch_n.global_position, -8.0, 6.0, 1.3)
	hechos["mochila_nora"] = true
	hechos["hoja"] = true
	corte.hoja_nueva()
	_moch_n.visible = false
	juego.aviso("El perno grande de su tienda de campaña. Es del mismo grueso que el de la cizalla. Y dos horquillas: con eso se abren cerraduras.")
	get_tree().create_timer(4.6, false).timeout.connect(func():
		juego.aviso("Me llevo su mochila. Perdóname, Nora.")
		partida.consejo("mochila", "Con la mochila de Nora caben más cosas."))
	var tex: Texture2D = load("res://greywood/texturas/mapa_nora.jpg") if ResourceLoader.exists("res://greywood/texturas/mapa_nora.jpg") else null
	if tex:
		get_tree().create_timer(9.0, false).timeout.connect(func():
			partida.foto.ver(tex, ["Lo iba dibujando para no perderse. La casa, el puesto de caza, el árbol caído…", "Y un pozo, con una flecha que va por debajo hasta la casa."]))
	_a(F.VUELTA)
	# él ya sabe que hay alguien fuera: clava la ventana y sale por su túnel, con el farol
	get_tree().create_timer(20.0, false).timeout.connect(func():
		hechos["clavada"] = true
		_ventana(true)
		_al_bosque())

## Damian sale a buscar por el bosque: el barranco, el puesto de caza, el pozo. Vuelve a la casa por donde salió.
const DIA_BOSQUE := [
	["ext", Vector2(22.0, -14.0), Vector2(20.0, -25.0), "mirar", 4.0],
	["ext", Vector2(17.5, -37.0), Vector2(24.0, -44.0), "mirar", 6.0],
	["ext", Vector2(35.0, -43.0), Vector2(45.0, -40.0), "mirar", 8.0],
	["ext", Vector2(9.0, -30.0), Vector2(0.0, -24.0), "mirar", 6.0],
	["ext", Vector2(-8.0, -22.6), Vector2(-20.0, -24.0), "mirar", 6.0],
	["ext", Vector2(2.0, -17.0), Vector2(6.0, -12.0), "mirar", 6.0],
	["ext", Vector2(20.5, -9.0), Vector2(27.0, -8.0), "mirar", 4.0],
]
func _al_bosque() -> void:
	var dm: GwDamian = juego.damian
	dm.dia = DIA_BOSQUE
	dm.i_dia = 0
	dm._cita = {}
	dm.tarea = {}
	juego.aviso("Un golpe de tablas, lejos. Y después una puerta. Ha salido.")

func _a_casa() -> void:
	var dm: GwDamian = juego.damian
	dm.dia = GwDamian.DIA
	dm.i_dia = 0
	dm._cita = {}
	dm.tarea = {}

func _baja_pozo() -> void:
	var p := GwMundo.POZO
	var h := _hacia(p, 1.0)
	var yaw := atan2(h.x, h.z)
	var l := [
		{"p": p + h * 1.25, "yaw": yaw, "pitch": -0.5, "ojo": 1.6, "t": 0.6, "suave": true},
		{"p": p + h * 0.55 + Vector3(0, 0.75, 0), "yaw": yaw, "pitch": -0.9, "ojo": 1.3, "t": 1.3, "suave": true, "fin": "gw_piedra"},
		{"p": p + Vector3(0, -0.4, 0), "yaw": yaw + 0.6, "pitch": -0.6, "ojo": 1.3, "t": 1.5, "suave": true, "son": "gw_cuerda", "cada": 0.8}]
	var y := -0.4
	var i := 0
	while y > -5.6:
		y -= 1.05
		i += 1
		l.append({"p": p + Vector3(sin(i * 1.7) * 0.08, y, cos(i * 1.3) * 0.08), "yaw": yaw + 0.6 + i * 0.35, "pitch": -0.75 if i % 2 == 0 else -0.35, "ojo": 1.3, "t": 1.35, "suave": true, "fin": "gw_cuerda", "vol": -6.0})
	# el nudo cede a dos metros del agua
	l.append({"p": p + Vector3(0, -8.55, 0), "yaw": yaw + 3.2, "pitch": 0.5, "ojo": 0.5, "t": 0.5, "suave": false, "fin": "chapoteo", "vol": 6.0})
	l.append({"p": p + Vector3(0, -8.55, 0), "yaw": yaw + 3.0, "pitch": 0.9, "ojo": 0.4, "t": 1.6, "suave": true})
	l.append({"p": p + Vector3(0.2, -8.55, 0), "yaw": -PI / 2, "pitch": 0.0, "ojo": 1.62, "t": 1.6, "suave": true})
	paso.recorre(l, func():
		partida.lugares.mundo.cuerda.visible = false
		partida.danar(8.0, "casa")
		juego.player.shake(2.0)
		partida.vibrar(250, 1.0)
		juego.aviso("El nudo. Por ahí ya no se vuelve.")
		for id in ["-1:-0.5:-9"]:
			var d: Dictionary = juego.puertas.por_id(id)
			if not d.is_empty():
				d["libre"] = true
		_a(F.AGUA)
		_a_casa()
		if not partida.prueba or miedo.en_prueba:
			miedo.pozo())

func _nora_tick(delta: float) -> void:
	if fase < F.ROTA:
		return
	var pl: AetherPlayerFP = juego.player
	var p := pl.global_position
	# encontrarla
	if fase == F.BOSQUE and not hechos.has("nora") and p.distance_to(nora_p) < 7.5:
		var c := nora_p + Vector3(0, 0.6, 0) + nora_d * 0.2
		var v := c - pl.camera.global_position
		if _t_nora <= 0.0 and (juego.flash.visible or v.length() < 2.8) and (-pl.camera.global_basis.z).dot(v.normalized()) > 0.9 and v.length() < 7.0:
			_t_nora = 0.01
			if juego.evan:
				juego.evan.asustar(1.2)
			if juego.ambiente:
				juego.ambiente.callar(6.0)
			partida.vibrar(200, 0.8)
		if _t_nora > 0.0:
			_t_nora += delta
			if _t_nora > 2.4:
				hechos["nora"] = true
				juego.aviso("Nora. Iba atando cintas para que pudiéramos seguirla.")
				get_tree().create_timer(5.0, false).timeout.connect(func():
					juego.aviso("No llegó a la carretera. Su mochila sigue aquí.")
					partida.guardar())
	if fase == F.AGUA and p.y > -3.2 and p.y < -1.0 and p.z > -9.0:
		_a(F.CASA)
		juego.aviso("El sótano. Estoy dentro otra vez.")
		abel.al_volver()
