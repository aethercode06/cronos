extends CanvasLayer
class_name GwDiario
## El diario de Evan (botón DIARIO, tecla TAB): para que nunca te sientas perdido. Para el juego mientras se mira.
## - MISIÓN: qué hay que hacer ahora y por qué, lo que ya está hecho y las pistas que ya se le han ocurrido;
## - MAPA: se dibuja solo al pisar las salas, planta por planta, con las puertas cerradas en rojo y, cuando Evan ya
##   ha caído en la cuenta, la sala a la que hay que ir;
## - NOTAS: todo lo leído;  - TRAMPAS: lo que se te ha ocurrido (o te han enseñado), dibujado, con la pieza que falta;
## - COSAS: lo que llevas y para qué sirve.
## Las pistas: si un paso se atasca, Evan piensa en voz baja una; si sigue atascado, otra que ya lo dice claro.

const PLANTAS := [["2", "3.ª planta"], ["1", "2.ª planta"], ["0", "1.ª planta"], ["-1", "Sótano"], ["-2", "Cámaras"]]
const CORTO := {"Vestíbulo y escalera principal": "Vestíbulo", "Pasillo de la segunda planta": "Pasillo", "Pasillo de la tercera planta": "Pasillo", "Antigua habitación de Damian": "Cuarto de Damian",
	"Habitación cerrada de la torre": "Torre", "Dormitorio de invitados": "Dormitorio de invitados", "Habitación de los padres": "Cuarto de los padres", "Cámara central del sello": "El sello",
	"Galería de las guardianas": "Galería", "Cámara de las ofrendas": "Ofrendas", "Cámara de los nombres": "Nombres", "Túnel de las guardianas": "Túnel", "Zona de mantenimiento": "Mantenimiento",
	"Zona de contención": "Contención", "Taller de Damian": "Taller", "Acceso al sótano": "Bajada", "Baño de los padres": "Baño", "Pasillo del sótano": "Pasillo", "Escalera antigua": "Escalera", "Pasadizo oculto": "Pasadizo"}

## Cada paso: [frase, por qué, primera pista, segunda pista (clara), planta, sala]
const PASOS := {
	"coche": ["El coche en el que vinimos aquella noche sigue cerca de la casa. Búscalo antes de entrar", "Nos dejó tirados en la tormenta. Lo que lleváramos sigue dentro.", "«El camino rodea la casa por la derecha. Tiene que estar por ahí».", "«Está al este de la casa. Abro la puerta y registro el asiento».", "", ""],
	"entrar": ["Entra en la casa", "Tres noches, tres amigos. Han vuelto aquí sin querer, y no han salido.", "«La puerta principal está al final del camino, bajo el porche».", "«Subo los escalones del porche y empujo la puerta doble».", "0", "Vestíbulo y escalera principal"],
	"buscar": ["Hay una vela encendida en la segunda planta. Averigua qué hay en ese cuarto", "Es la luz que vimos la noche de la cena. Y en mi casa hay un cuarto que no recuerdo de quién es.", "«La vela estaba a la derecha de la casa, mirando desde el camino. Segunda planta».", "«Subo la escalera del vestíbulo y sigo el pasillo este hasta la puerta con chapa».", "1", "Pasillo este"],
	"retrato": ["Falta la llave de ese cuarto. El retrato familiar del salón tiene algo raro", "La puerta tiene candado. En esta casa las llaves no se pierden: se esconden.", "«En el retrato hay un reloj detrás de la familia. Y una placa debajo».", "«Está colgado en el salón, al lado del arco que da al vestíbulo. Lo miro de cerca y leo la placa».", "0", "Salón"],
	"reloj": ["«A las cuatro en punto, siempre juntos». El reloj de pie del vestíbulo", "La placa del retrato habla de una hora, y el reloj del cuadro está en el vestíbulo.", "«El reloj de pie sigue ahí, parado en otra hora».", "«Muevo las agujas del reloj de pie del vestíbulo hasta que marque las cuatro».", "0", "Vestíbulo y escalera principal"],
	"despacho": ["Registra el despacho del padre, en la primera planta", "La llave del reloj es la del padre. Su despacho está cerrado.", "«Se entra por el salón. Algo tuvo que dejar en su mesa».", "«Los documentos del padre están sobre el escritorio. Los leo».", "0", "Oficina del padre"],
	"torre": ["Sube a la torre: tercera planta, al fondo de la buhardilla", "Lo dice Abel: Damian lo fotografía todo, también dónde esconde la llave del cuarto.", "«La escalera estrecha del pasillo de la segunda planta sube a la buhardilla».", "«Cruzo la buhardilla hasta la puerta de la torre y miro la mesa de las bandejas».", "2", "Habitación cerrada de la torre"],
	"caja": ["La caja fuerte del despacho. La combinación es el día en que nació Damian", "Lo escribió el padre: día, mes y año, grabados en la cuna.", "«La cuna estará en el dormitorio de los padres, en la segunda planta».", "«En el cabecero de la cuna pone 14 · 7 · 24. Vuelvo a la caja del despacho y los pongo en ese orden».", "1", "Habitación de los padres"],
	"fusibles": ["El laboratorio de la torre no tiene luz. El cuadro de fusibles está en el sótano", "Sin la luz roja no se puede revelar el papel.", "«Faltan dos fusibles. En la tapa del cuadro ponía dónde hay repuestos: la cocina, en la primera planta, y el almacén del sótano».", "«Sumo lo que gasta cada línea. Torre: 2 y 3, el de 5. Tercera planta: cinco bombillas, el de 10. Sótano: 4 y 11, el de 15».", "-1", "Instalaciones"],
	"revelar": ["Revela la foto en la torre", "La luz roja ya funciona.", "«Hay una hoja con las instrucciones en la tapa del baúl de la torre».", "«Arrastro el papel: primero el metol, luego el vinagre y al final la sal».", "2", "Habitación cerrada de la torre"],
	"reloj_foto": ["La llave del cuarto está dentro del reloj de la foto. ¿En qué sala está?", "En la casa hay varios relojes de pie iguales.", "«Al lado del reloj había un aparador con copas de vino y una botella».", "«Copas de vino y un aparador: es el comedor, en la primera planta. Abro la caja del reloj».", "0", "Comedor"],
	"mascaras": ["Cuelga las máscaras de Damian en su orden", "La trampilla de debajo se abre cuando cada una está en su gancho.", "«Damian lo escribió en un cuaderno. Está en el almacén, al otro lado del pasillo del sótano».", "«De izquierda a derecha: la de saco, la roja, el ciervo y la de la barba».", "-1", "Taller de Damian"],
	"nana": ["El cajón del archivo tiene una clave de sol. Toca la nana en el piano del salón", "La guardiana escondió la llave donde solo se abre con su canción.", "«En el piano está la primera mitad. Inés arañó el final en la pared de su cuarto».", "«MI, SOL, LA, SOL, MI, FA, RE, DO. En el piano del salón».", "0", "Salón"],
	"cajon": ["Vuelve al archivo y abre el cajón", "La llave del piano tiene la misma clave de sol.", "«Tercera planta, encima de la puerta principal».", "«Los cajones altos junto a la ventana».", "2", "Archivo"],
	"taller": ["Ella viene a por ti. Busca en el taller de Damian, en el sótano, cómo entrar donde el padre la encadenó", "Para cerrarlo hace falta algo que fuera suyo antes de entregarse. Allí lo perdió.", "«Damian guarda las llaves que usa a diario en su taller».", "«Sótano, la sala grande del noreste. Miro las máscaras que hay encima del banco de trabajo».", "-1", "Taller de Damian"],
	"cuarto_damian": ["Abre el candado del cuarto de Damian, en la segunda planta", "La llave pequeña es de un candado nuevo.", "«Había un candado nuevo en una puerta vieja, arriba».", "«Segunda planta, al fondo del pasillo a la izquierda. Dentro hay una llave oxidada en el escritorio».", "1", "Antigua habitación de Damian"],
	"cerrada": ["La llave oxidada abre una habitación cerrada de la tercera planta", "Damian la usa a menudo: el óxido está rayado.", "«En la tercera planta hay una puerta cerrada que huele agrio, pasada la zona de mantenimiento».", "«Tercera planta, al este. Sobre la silla está la llave de la contención».", "2", "Habitación cerrada"],
	"contencion": ["Entra donde el padre la tuvo encadenada, en el sótano: necesitas algo de Adela", "«Algo que fuera suyo antes de entregarse».", "«La puerta de hierro del pasillo del sótano».", "«Zona de contención: miro las cadenas de la pared del fondo».", "-1", "Zona de contención"],
	"registros": ["Cómo se cierra está escrito en el archivo, en la tercera planta", "El padre lo copió antes de morir y no se atrevió a hacerlo.", "«El archivo está en la tercera planta, encima de la puerta principal».", "«En el archivo, los cajones altos junto a la ventana. Pruebo a abrirlos».", "2", "Archivo"],
	"camara": ["Hará falta luz: la cámara de Abel, en el coche", "A ella la luz le duele, y el sello pide luz al final.", "«Abel escribió que la dejó en el coche».", "«Fuera, al este de la casa. Registro el asiento».", "", ""],
	"bajar": ["Baja a las cámaras: detrás de la estantería del pasillo del sótano", "Está atado ahí debajo desde antes de que existiera la casa.", "«Hay que tirar del tomo rojo de la balda de abajo».", "«Al final del pasillo del sótano, la estantería gira. Detrás hay una escalera antigua».", "-1", "Pasillo del sótano"],
	"ofrenda": ["Lleva el colgante de Adela a la cámara de las ofrendas", "Primera parte: algo que fuera suyo.", "«La cámara de la izquierda, la del altar».", "«Pongo el colgante en el hueco del altar».", "-2", "Cámara de las ofrendas"],
	"nombre": ["Encuentra el apellido de la guardiana en la cámara de los nombres", "Segunda parte: el nombre de la mujer que lo guardaba. No el de su marido.", "«La cámara de la derecha tiene cientos de nombres. El suyo está en la carta del padre».", "«Toco las piedras del fondo: VARNE».", "-2", "Cámara de los nombres"],
	"sello": ["Abre la puerta del sello", "La ofrenda y el nombre están en su sitio.", "«Al fondo de la galería. Antes convendría fijarse en las paredes de la antecámara con el flash».", "«La losa del final de la galería ya se abre. El orden de dentro: ofrenda, nombre, luz».", "-2", "Cámara central del sello"],
	"encierro": ["Aguanta hasta que den las cuatro", "La casa se ha cerrado. Él no va a parar.", "«Bloqueo las puertas con muebles. Si las tira, cambio de cuarto antes de que entre».", "«Aceite en la escalera, la lámpara, el armario, el cable de la cocina. Que me siga hasta ahí».", "", ""],
	"campanilla": ["Toca la campanilla", "Está todo puesto. Solo falta llamar.", "«Está al lado de mi plato».", "«Al lado de mi plato».", "0", "Comedor"],
	"preso": ["Suéltate antes de que vuelva", "Te ha atado en su taller.", "«La cuerda cede si tiro sin parar».", "«Toco USAR una y otra vez».", "-1", "Taller de Damian"],
	"cuarto": ["Abre el cuarto de la vela: segunda planta, pasillo este", "Tienes la llave.", "«Es la puerta que tiene chapa y candado».", "«Segunda planta, pasillo este, la puerta del sur. Entro y miro qué hay encima de la cama».", "1", "Dormitorio de invitados"],
	"cuerpo": ["Hay una piedra negra en la antecámara. Falta por romper la atadura del cuerpo", "Inés lo dejó escrito: lo que ella entregó, alguien tiene que entregarlo también.", "«Está mojada y no hay agua. Pongo la mano y no la quito».", "«La antecámara, al pie de la escalera antigua. Si no quiero hacerlo, puedo seguir. Pero él será más fuerte».", "-2", "Antecámara"],
	"poseido": ["Llega al sello mientras tus manos sean tuyas", "Está dentro de ti. Encima del sello no puede estar en los dos sitios.", "«Primero la ofrenda, a la izquierda. Luego el nombre, a la derecha».", "«La losa del fondo de la galería. Si me despierto en otro sitio, vuelvo a la galería».", "-2", "Galería de las guardianas"],
	"fuego": ["¡Fuego! Mientras la luz la tenga clavada", "Al fuego le teme desde antes de esta casa.", "«El cirio de la piedra de la llama».", "«Miro hacia ella y toco PRENDER».", "-2", "Cámara central del sello"],
	"amanece": ["Sal de la casa", "Ya no hay nadie que te lo impida.", "«Por la escalera antigua, el sótano y el vestíbulo».", "«La puerta principal está abierta».", "0", "Vestíbulo y escalera principal"],
}
## Los pasos grandes, en orden, para ver lo que ya está hecho.
const HECHOS := [["entrar", "Entrar en la casa de los Greywood"], ["retrato", "Dar con la llave del padre"], ["despacho", "Registrar el despacho"], ["torre", "Encontrar en la torre la llave del cuarto"], ["cuarto", "Recordar quién falta"],
	["contencion", "Conseguir algo que fuera de Adela"], ["registros", "Leer cómo se cierra"], ["bajar", "Bajar a las cámaras"], ["sello", "Terminarlo"]]

const PARA_QUE := {"fusible de 10": "para el cuadro del sótano", "fusible de 15": "para el cuadro del sótano", "llave del archivo": "abre el cajón del archivo, tercera planta", "cámara de Abel": "el flash ciega a Damian, echa a la madre y enseña lo que no se ve", "colgante de la madre": "lo llevaba ella: sirve de ofrenda", "llave del cobertizo": "abre el cobertizo de Damian, al este de la casa", "llave del padre": "abre su despacho, junto al salón",
	"llave de la torre": "abre la torre, en la tercera planta", "llave del cuarto": "abre su puerta, segunda planta, pasillo este", "llave del candado": "abre el cuarto de Damian, segunda planta",
	"llave oxidada": "abre una habitación cerrada de la tercera planta", "llave de la contención": "abre la puerta de hierro del sótano"}

var juego: Node3D
var partida: GwPartida
var abierto := false
var visitadas := {}         # "lv|sala" -> true
var paso := ""
var t_paso := 0.0
var pistas := {}            # paso -> cuántas se le han ocurrido (0-2)
var pestana := "mision"
var planta := "0"
var nota := ""
var _raiz: Control
var _cuerpo: Control
var _mapa: Control
var _t := 0.0
var _t_rev := 0.0
var _boton: Button

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	layer = 65
	process_mode = Node.PROCESS_MODE_ALWAYS
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	_raiz.visible = false
	add_child(_raiz)
	_boton = Button.new()
	_boton.text = "DIARIO"
	_boton.add_theme_font_size_override("font_size", 19)
	_boton.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_boton.offset_left = -206
	_boton.offset_right = -96
	_boton.offset_top = 14
	_boton.offset_bottom = 66
	_boton.modulate.a = 0.6
	_boton.visible = false
	_boton.pressed.connect(abrir)
	add_child(_boton)

# ================================================================================================== el paso y sus pistas
## Lo llama partida.gd cada 0,3 s con el paso en el que está.
func revisar(id: String, dt: float) -> void:
	var sala: String = juego.lbl_sala.text.get_slice(" · ", 0)
	for s in juego.datos.get("suelos", []):
		if String(s["n"]) == sala:
			visitadas["%s|%s" % [String(s["lv"]), sala]] = true
	if id != paso:
		paso = id
		t_paso = 0.0
		return
	var dm: GwDamian = juego.damian
	if dm and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE, GwDamian.S.ROMPE] or partida.preso or not juego.historia.escondido.is_empty():
		return
	t_paso += dt
	var n := int(pistas.get(id, 0))
	var k: float = [0.75, 1.0, 1.4, 1.8][partida.dif]
	if n == 0 and t_paso > 150.0 * k or n == 1 and t_paso > 330.0 * k:
		dar_pista(id)

func dar_pista(id: String) -> void:
	if not hay(id) or String(datos(id)[2]) == "":
		return
	var n := int(pistas.get(id, 0))
	if n >= 2:
		return
	pistas[id] = n + 1
	juego.aviso(String(datos(id)[2 + n]))
	if n == 1:
		_boton.modulate = Color(1.0, 0.85, 0.5, 1.0)     # el mapa ya marca la sala
	partida.consejo("diario", "En el DIARIO está todo: la misión, el mapa que vas dibujando y lo que se te va ocurriendo.")

func frase(id: String) -> String:
	return String(datos(id)[0]) if hay(id) else ""

## El paso con su porqué, sus pistas y su sitio. Los de la primera noche («n0…») los lleva noche.gd.
func hay(id: String) -> bool:
	return PASOS.has(id) or id.begins_with("n0") or id.begins_with("r0")

func datos(id: String) -> Array:
	if id.begins_with("r0"):
		return partida.relato.info()
	return partida.noche.info() if id.begins_with("n0") else PASOS[id]

# ================================================================================================== abrir y cerrar
func boton(v: bool) -> void:
	_boton.visible = v and not partida.prueba and not partida.explorar

func abrir() -> void:
	if abierto or not partida.jugando or partida.menu != null or partida.foto.escena or get_tree().paused:
		return
	abierto = true
	layer = 126     # por encima de todos los avisos
	get_tree().paused = true
	_boton.modulate = Color(1, 1, 1, 0.6)
	planta = _planta_de_evan()
	nota = ""
	_raiz.visible = true
	juego.touch.visible = false
	ZarekSonido.en(juego, "pagina", juego.player.camera.global_position, -10.0, 5.0)
	mostrar("mision")

var trampa := ""
func cerrar() -> void:
	if not abierto:
		return
	abierto = false
	layer = 65
	_raiz.visible = false
	get_tree().paused = false
	juego.touch.visible = true

func _planta_de_evan() -> String:
	return juego.damian._planta_de(juego.player.global_position.y) if juego.damian else "0"

func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev as InputEventKey).keycode in [KEY_TAB, KEY_M]:
		if abierto:
			cerrar()
		else:
			abrir()
		get_viewport().set_input_as_handled()

const PAPEL := Color(0.8, 0.75, 0.63)
const TINTA := Color(0.14, 0.1, 0.07)
const ROJO := Color(0.55, 0.1, 0.07)

func mostrar(p: String) -> void:
	pestana = p
	for c in _raiz.get_children():
		c.queue_free()
	_mapa = null
	var f := ColorRect.new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.color = Color(0, 0, 0, 0.82)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(f)
	var papel := TextureRect.new()
	papel.texture = load("res://greywood/texturas/papel_diario.jpg")
	papel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	papel.set_anchors_preset(Control.PRESET_FULL_RECT)
	papel.offset_left = 60
	papel.offset_right = -60
	papel.offset_top = 74
	papel.offset_bottom = -22
	papel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(papel)
	var fila := HBoxContainer.new()
	fila.set_anchors_preset(Control.PRESET_TOP_WIDE)
	fila.offset_left = 60
	fila.offset_right = -60
	fila.offset_top = 14
	fila.offset_bottom = 68
	fila.add_theme_constant_override("separation", 8)
	_raiz.add_child(fila)
	for q in [["mision", "MISIÓN"], ["mapa", "MAPA"], ["notas", "NOTAS"], ["trampas", "TRAMPAS"], ["ellos", "ELLOS"], ["cosas", "COSAS"]]:
		var b := _pest(q[1], q[0] == p)
		b.pressed.connect(func(): nota = ""; trampa = ""; mostrar(q[0]))
		fila.add_child(b)
	var hueco := Control.new()
	hueco.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(hueco)
	var x := _pest("CERRAR", false)
	x.pressed.connect(cerrar)
	fila.add_child(x)
	_cuerpo = Control.new()
	_cuerpo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cuerpo.offset_left = 28
	_cuerpo.offset_right = -28
	_cuerpo.offset_top = 18
	_cuerpo.offset_bottom = -14
	_cuerpo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	papel.add_child(_cuerpo)
	match p:
		"mision":
			_mision()
		"mapa":
			_pon_mapa()
		"notas":
			_notas()
		"trampas":
			_trampas()
		"ellos":
			_ellos()
		"cosas":
			_cosas()

func _pest(t: String, activa: bool, tam := 24) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", tam)
	b.custom_minimum_size = Vector2(136, 54)
	var st := StyleBoxFlat.new()
	st.bg_color = PAPEL if activa else Color(0.2, 0.17, 0.13)
	st.set_content_margin_all(8)
	for e in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(e, st)
	for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(e, TINTA if activa else Color(0.8, 0.75, 0.63))
	return b

func _lista() -> VBoxContainer:
	var s := ScrollContainer.new()
	s.set_anchors_preset(Control.PRESET_FULL_RECT)
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cuerpo.add_child(s)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 7)
	s.add_child(v)
	return v

func _txt(v: Control, t: String, tam := 19, col := TINTA) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", int(tam * 1.3))
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_child(l)
	return l

# ================================================================================================== las páginas
func _mision() -> void:
	var v := _lista()
	if partida.relato.activa:
		_txt(v, "Encontrar a mi hermana y salir vivos de aquí", 21, ROJO)
		_txt(v, "", 6)
	else:
		_txt(v, "La primera noche · Tomás" if partida.noche.activa else "Evan · Capítulo %d · %s" % [partida.cap, GwPartida.CAPITULOS[partida.cap].capitalize()], 16, Color(0.4, 0.3, 0.2))
	var r: Dictionary = {}
	if partida.ritual.estado >= 1 and partida.ritual.estado < 10:
		_txt(v, partida.ritual.objetivo(), 27)
	elif hay(paso):
		_txt(v, String(datos(paso)[0]), 27)
		_txt(v, String(datos(paso)[1]), 19, Color(0.25, 0.19, 0.13))
		var n := int(pistas.get(paso, 0))
		for i in n:
			_txt(v, String(datos(paso)[2 + i]), 19, ROJO)
		if n < 2:
			var b := _pest("PENSAR UNA PISTA", false, 18)
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			b.pressed.connect(func(): dar_pista(paso); mostrar("mision"))
			v.add_child(b)
		elif String(datos(paso)[4]) != "":
			_txt(v, "Está marcado en el mapa.", 17, Color(0.4, 0.3, 0.2))
	var hechos := hechos()
	var l := PackedStringArray()
	if partida.aparte():
		return
	for h in HECHOS:
		if h[0] in hechos:
			l.append("✓ " + String(h[1]))
	if not l.is_empty():
		_txt(v, "", 8)
		_txt(v, "Hecho", 16, Color(0.4, 0.3, 0.2))
		_txt(v, "\n".join(l), 18, Color(0.3, 0.26, 0.2))

func hechos() -> Array:
	var h: GwHistoria = juego.historia
	var r := []
	if partida._entro:
		r.append("entrar")
	if h.tiene("llave del padre"):
		r.append("retrato")
	if h.tiene("llave de la torre"):
		r.append("despacho")
	if h.tiene("llave del cuarto"):
		r.append("torre")
	if partida.recuerda:
		r.append("cuarto")
	if h.tiene("colgante de la madre") or h.marcado("elemento1"):
		r.append("contencion")
	if h.marcado("registros"):
		r.append("registros")
	if partida.cap >= 7:
		r.append("bajar")
	return r

func _notas() -> void:
	var h: GwHistoria = juego.historia
	if nota != "":
		var n: Array = h.NOTAS[nota] if h.NOTAS.has(nota) else h.extra_notas.get(nota, [])
		var v := _lista()
		var b := _pest("‹ TODAS", false, 17)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func(): nota = ""; mostrar("notas"))
		v.add_child(b)
		if not n.is_empty():
			_txt(v, String(n[0]), 25)
			_txt(v, String(n[1]), 19)
		return
	var v := _lista()
	if h.leidas.is_empty():
		_txt(v, "Todavía no has leído nada.", 19)
	for id in h.leidas:
		var n: Array = h.NOTAS[id] if h.NOTAS.has(id) else h.extra_notas.get(id, [])
		if n.is_empty():
			continue
		var b := _pest(String(n[0]), false, 18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func(): nota = String(id); mostrar("notas"))
		v.add_child(b)

## Para qué sirve cada cosa (todas, para dos cosas al menos).
const USOS := {
	"aceite": "Resbala en una escalera; en la hoja de la sierra, no suena.",
	"cuerda": "Para bajar, para atar, para tirar un armario.",
	"clavos": "En una puerta abierta, para que cojee. O para tapar una ventana.",
	"alcohol": "Arde. Y limpia una herida.",
	"cerillas": "Luz que ella no soporta. Y prenden lo que haga falta.",
	"cadena": "Para que una puerta no se abra.",
	"vela": "Una llama que se queda donde la dejas. Ella no se acerca.",
	"manta": "Abriga. Con ropa encima engaña de lejos.",
	"pastillas": "Las mismas que él nos dio.",
	"tela": "Venda, y tapa cosas que miran.",
	"pilas": "Para la linterna o para la radio.",
	"gasolina": "Para el generador. Y arde todo.",
	"coctel": "Se lanza y arde.",
	"senuelo": "De lejos, soy yo.",
}

func _cosas() -> void:
	var v := _lista()
	if partida.relato.activa:
		_txt(v, "Bolsillos: %d de %d" % [partida.inventos.ocupa(), partida.inventos.huecos()], 16, Color(0.4, 0.3, 0.2))
	var h: GwHistoria = juego.historia
	for c in h.llevo:
		_txt(v, "%s: %s." % [String(c).left(1).to_upper() + String(c).substr(1), PARA_QUE.get(c, "algo abrirá")], 20)
	if partida.vendas > 0:
		_txt(v, "Vendas: %d. Paran la sangre y curan." % partida.vendas, 20)
	var t: GwTrampas = partida.trampas
	if int(t.llevo["cepo"]) > 0:
		_txt(v, "Cepos: %d. Mira al suelo y toca PONER." % int(t.llevo["cepo"]), 20)
	if int(t.llevo["latas"]) > 0:
		_txt(v, "Latas con cordel: %d. Se atan en una puerta abierta." % int(t.llevo["latas"]), 20)
	var inv: GwInventos = partida.inventos
	for k in GwInventos.PIEZAS:
		var n := int(inv.llevo[k])
		if n > 0:
			var nom := String(GwInventos.PIEZAS[k]["n"])
			if not partida.relato.activa:
				_txt(v, "%s: %d." % [nom.left(1).to_upper() + nom.substr(1), n], 20)
				continue
			var fi := HBoxContainer.new()
			fi.add_theme_constant_override("separation", 18)
			v.add_child(fi)
			_txt(fi, "%s: %d. %s" % [nom.left(1).to_upper() + nom.substr(1), n, USOS.get(k, "")], 19)
			var bd := _pest("DEJAR", false, 16)
			bd.custom_minimum_size = Vector2(104, 44)
			bd.size_flags_horizontal = Control.SIZE_SHRINK_END
			bd.pressed.connect(func(): inv.dejar(String(k)); mostrar("cosas"))
			fi.add_child(bd)
	if h.tiene("cámara de Abel"):
		_txt(v, "Bombillas de flash: %d." % partida.bombillas, 20)
	if v.get_child_count() == 0:
		_txt(v, "Nada en los bolsillos.", 20)
	_txt(v, "", 6)
	if partida.recuerda or partida.relato.activa and partida.relato.fase >= GwRelato.F.ROTA:
		_txt(v, "Contra la madre", 16, Color(0.4, 0.3, 0.2))
		_txt(v, "Mata de un toque. No entra donde hay una lámpara encendida, no se acerca a una llama, y el flash la echa. La linterna no la para. Escondido no te encuentra.", 18, Color(0.25, 0.19, 0.13))
		if juego.historia.marcas.get("nana", false):
			_txt(v, "La nana, en el piano del salón, la deja quieta un rato. Cada vez menos.", 18, Color(0.25, 0.19, 0.13))

## Un cuaderno de dibujos: lo que sabes hacer, y huecos por llenar.
func _trampas() -> void:
	var inv: GwInventos = partida.inventos
	var v := _lista()
	if trampa != "":
		var q: Array = GwInventos.INVENTOS[trampa]
		var b := _pest("‹ TODAS", false, 17)
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		b.pressed.connect(func(): trampa = ""; mostrar("trampas"))
		v.add_child(b)
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 22)
		v.add_child(fila)
		fila.add_child(_estampa(trampa, Vector2(480, 360)))
		var c := VBoxContainer.new()
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_theme_constant_override("separation", 9)
		fila.add_child(c)
		_txt(c, String(q[0]), 24)
		_txt(c, "Dónde: " + String(q[2]) + ".", 18)
		_txt(c, String(q[3]), 18)
		for k in q[1]:
			var f := inv.falta(String(k))
			_txt(c, "✓ " + _nombre_pieza(String(k)) if f == "" else "✗ " + f, 17, Color(0.2, 0.32, 0.16) if f == "" else ROJO)
		var n := int(inv.usados.get(trampa, 0))
		if n > 0:
			_txt(c, "Ha caído %d %s. Cada vez se la sabe mejor." % [n, "vez" if n == 1 else "veces"], 16, Color(0.4, 0.3, 0.2))
		_txt(c, String(q[4]), 17, Color(0.4, 0.3, 0.2))
		return
	_txt(v, "No se le mata. Se le para, y se aprovecha. Él viene a por ti: el cebo eres tú.", 17, Color(0.4, 0.3, 0.2))
	var g := GridContainer.new()
	g.columns = 5
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 12)
	v.add_child(g)
	for id in GwInventos.ORDEN:
		var c := VBoxContainer.new()
		c.custom_minimum_size = Vector2(252, 0)
		c.add_theme_constant_override("separation", 3)
		g.add_child(c)
		if id in inv.sabe:
			var e := _estampa(id, Vector2(252, 189))
			e.pressed.connect(func(): trampa = String(id); mostrar("trampas"))
			c.add_child(e)
			var faltan := (GwInventos.INVENTOS[id][1] as Array).filter(func(k): return inv.falta(String(k)) != "")
			_txt(c, String(GwInventos.INVENTOS[id][0]), 14)
			_txt(c, "Tienes lo que hace falta" if faltan.is_empty() else "Falta: " + ", ".join(PackedStringArray(faltan.map(func(k): return _nombre_pieza(String(k))))), 12, Color(0.2, 0.32, 0.16) if faltan.is_empty() else ROJO)
		else:
			var h := Panel.new()
			h.custom_minimum_size = Vector2(252, 189)
			var st := StyleBoxFlat.new()
			st.bg_color = Color(0, 0, 0, 0.05)
			st.border_color = Color(TINTA, 0.35)
			st.set_border_width_all(2)
			h.add_theme_stylebox_override("panel", st)
			h.mouse_filter = Control.MOUSE_FILTER_PASS
			c.add_child(h)
			var l := Label.new()
			l.text = "?"
			l.set_anchors_preset(Control.PRESET_FULL_RECT)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.add_theme_font_size_override("font_size", 46)
			l.add_theme_color_override("font_color", Color(TINTA, 0.35))
			h.add_child(l)
	if inv.sabe.size() < GwInventos.ORDEN.size():
		_txt(v, "Alguien probó más cosas aquí antes que tú. Quedan sus dibujos, y lo que dejaron por el suelo.", 15, Color(0.4, 0.3, 0.2))

## Los que estuvieron antes, el refugio y lo que sabes de Damian. Todo esto se puede seguir o no.
func _ellos() -> void:
	var vi: GwVictimas = partida.victimas
	var cols := HBoxContainer.new()
	cols.set_anchors_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 34)
	_cuerpo.add_child(cols)
	var v := []
	for i in 2:
		var sc := ScrollContainer.new()
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.size_flags_stretch_ratio = 1.25 if i == 0 else 1.0
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		cols.add_child(sc)
		var b := VBoxContainer.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_constant_override("separation", 6)
		sc.add_child(b)
		v.append(b)
	var pardo := Color(0.4, 0.3, 0.2)
	_txt(v[0], "Las ataduras", 17, pardo)
	for x in partida.lista_ataduras():
		_txt(v[0], ("✓ %s. La rompió %s." % [x[0], x[1]]) if x[2] else ("· %s. Sigue entera." % x[0]), 15, Color(0.2, 0.32, 0.16) if x[2] else ROJO)
	if not partida.lista_ataduras().all(func(x): return x[2]):
		_txt(v[0], "Quien la entregó tiene que descansar. La mía está abajo del todo." if bool(partida.herencia.get("oido", false)) else "La de Tomás ya no se puede romper esta vez. Él la tuvo delante.", 14, pardo)
	_txt(v[0], "Los que volvieron", 17, pardo)
	var nadie := true
	for id in GwVictimas.ORDEN:
		var e: Dictionary = GwVictimas.ELLOS[id]
		var n := vi.cuantas(id)
		if n == 0:
			continue
		nadie = false
		_txt(v[0], "%s, que %s" % [String(e["n"]).capitalize() if id != "ines" or partida.recuerda else "Alguien", e["quien"]], 18)
		if vi.hecho(id):
			_txt(v[0], "✓ Descansa. " + String(e["premio"]), 14, Color(0.2, 0.32, 0.16))
		else:
			_txt(v[0], "%d de %d · %s" % [n, (e["pasos"] as Array).size(), vi.siguiente(id) if vi.siguiente(id) != "" else "Falta el principio"], 14, ROJO)
	if nadie:
		_txt(v[0], "Tomás, Nora y Abel volvieron, uno cada noche. Tiene que quedar algo suyo.", 16)
	elif GwVictimas.ORDEN.any(func(id): return vi.cuantas(id) == 0):
		_txt(v[0], "Hay más. Dejaron cosas por la casa y por el bosque.", 14, pardo)
	_txt(v[1], "Tu refugio", 17, pardo)
	var re: GwRefugio = partida.refugio
	if re.sabido:
		var faltan := GwRefugio.MEJORAS.keys().filter(func(k): return not re.hecho.get(k, false))
		_txt(v[1], "Los almacenes, tercera planta. " + re.frase_sospecha(), 15)
		if not faltan.is_empty():
			_txt(v[1], "Le falta: " + ", ".join(PackedStringArray(faltan.map(func(k): return "%s (%s)" % [String(GwRefugio.MEJORAS[k][0]).to_lower(), re._coste(GwRefugio.MEJORAS[k][1])]))) + ".", 14, ROJO)
	else:
		_txt(v[1], "Haría falta un sitio donde él no mire.", 15)
	_txt(v[1], "Damian", 17, pardo)
	var ni := partida.acecho.nivel()
	for i in ni:
		_txt(v[1], "· " + GwAcecho.DATOS[i], 15)
	if ni < GwAcecho.DATOS.size():
		_txt(v[1], "Si le miro sin que me vea, aprendo algo." if ni == 0 else "Aún hay más que aprender mirándole.", 14, pardo)

func _nombre_pieza(k: String) -> String:
	return {"cepo": "un cepo", "latas": "latas con cordel"}.get(k, "") if k in ["cepo", "latas"] else String(GwInventos.PIEZAS[k]["n"])

func _estampa(id: String, tam: Vector2) -> TextureButton:
	var t := TextureButton.new()
	t.texture_normal = load("res://greywood/texturas/dibujo_%s.jpg" % id)
	t.ignore_texture_size = true
	t.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = tam
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	return t

# ================================================================================================== el mapa
func _pon_mapa() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	col.offset_right = 150
	col.add_theme_constant_override("separation", 6)
	_cuerpo.add_child(col)
	for p in PLANTAS:
		var alguna := visitadas.keys().any(func(k): return String(k).begins_with(String(p[0]) + "|"))
		if not alguna and _marca_lv() != String(p[0]):
			continue
		var b := _pest(String(p[1]), false, 17)
		if String(p[0]) == planta:
			var st := StyleBoxFlat.new()
			st.bg_color = Color(0.45, 0.33, 0.2)
			st.set_content_margin_all(8)
			for e in ["normal", "hover", "pressed", "focus"]:
				b.add_theme_stylebox_override(e, st)
		b.pressed.connect(func(): planta = String(p[0]); mostrar("mapa"))
		col.add_child(b)
	_txt(col, "● tú\n— puerta\n▬ cerrada\n◎ adonde ir\n⌂ refugio", 15, Color(0.3, 0.24, 0.17))
	_mapa = Control.new()
	_mapa.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mapa.offset_left = 165
	_mapa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mapa.draw.connect(_dibujar)
	_cuerpo.add_child(_mapa)

func _marca_lv() -> String:
	return String(datos(paso)[4]) if PASOS.has(paso) and int(pistas.get(paso, 0)) >= 2 else "x"

func _process(delta: float) -> void:
	_t += delta
	if abierto and _mapa and is_instance_valid(_mapa):
		_mapa.queue_redraw()

func _dibujar() -> void:
	var salas: Array = []
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for s in juego.datos.get("suelos", []):
		if String(s["lv"]) != planta or bool(s.get("ext", false)):
			continue
		var pg := PackedVector2Array()
		for q in s["p"]:
			var v := Vector2(float(q[0]), float(q[1]))
			pg.append(v)
			lo = lo.min(v)
			hi = hi.max(v)
		salas.append([String(s["n"]), pg])
	if salas.is_empty():
		return
	# el norte arriba (−z)
	var tam := hi - lo
	var e := minf(_mapa.size.x / tam.x, _mapa.size.y / tam.y) * 0.97
	var o := (_mapa.size - tam * e) * 0.5 - lo * e
	var fuente := _mapa.get_theme_default_font()
	var ida := _marca_lv() == planta
	var meta := Vector2.INF
	for s in salas:
		var vista: bool = visitadas.has("%s|%s" % [planta, s[0]])
		var pg := PackedVector2Array()
		var c := Vector2.ZERO
		var a := Vector2(INF, INF)
		var b := Vector2(-INF, -INF)
		for v in s[1]:
			var q: Vector2 = o + v * e
			pg.append(q)
			c += q
			a = a.min(q)
			b = b.max(q)
		c /= pg.size()
		if ida and s[0] == String(datos(paso)[5]):
			meta = c
		var cierra := pg.duplicate()
		cierra.append(pg[0])
		if vista:
			_mapa.draw_colored_polygon(pg, Color(0.66, 0.58, 0.44, 0.75))
			_mapa.draw_polyline(cierra, TINTA, 2.5, true)
			var nom := String(CORTO.get(s[0], s[0]))
			var ancho := b.x - a.x - 6.0
			var ts := 15
			while ts > 9 and fuente.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x > ancho * 1.7:
				ts -= 1
			_mapa.draw_multiline_string(fuente, Vector2(a.x + 3.0, c.y - (4.0 if fuente.get_string_size(nom, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x > ancho else -4.0)), nom, HORIZONTAL_ALIGNMENT_CENTER, ancho, ts, 3, TINTA)
		else:
			_mapa.draw_polyline(cierra, Color(TINTA, 0.32), 1.5, true)
			_mapa.draw_string(fuente, c + Vector2(-4, 5), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(TINTA, 0.45))
	# puertas de lo que ya conoces
	for d in juego.puertas.puertas:
		if String(d["lv"]) != planta:
			continue
		if not visitadas.has("%s|%s" % [planta, d["lado_n"]]) and not visitadas.has("%s|%s" % [planta, d["lado_menos_n"]]):
			continue
		var cerrada: bool = not (d["cerrojo"] as Dictionary).is_empty() and not bool(d.get("libre", false))
		if String(d["k"]) == "secreta" and cerrada:
			continue     # una estantería es una estantería
		var m := o + Vector2(float(d["m"][0]), float(d["m"][1])) * e
		var u := Vector2(float(d["u"][0]), float(d["u"][1])) * float(d["w"]) * 0.5 * e
		_mapa.draw_line(m - u, m + u, PAPEL, 7.0)
		_mapa.draw_line(m - u, m + u, ROJO if cerrada else Color(0.45, 0.33, 0.2), 6.0 if cerrada else 2.5)
	# tus trampas
	for t in partida.trampas.puestas + partida.inventos.puestas.filter(func(x): return not x.get("suya", false)):
		var tp: Vector3 = t["p"]
		if juego.damian and juego.damian._planta_de(tp.y + 0.3) == planta:
			_mapa.draw_string(fuente, o + Vector2(tp.x, tp.z) * e + Vector2(-5, 6), "×", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ROJO)
	# lo que sabes de él: su recorrido y, cuando hace ruido, dónde está
	var dm: GwDamian = juego.damian
	if dm and partida.acecho.nivel() >= 2 and dm.rutas.has(planta):
		var ru: Array = dm.rutas[planta]
		for i in ru.size() - 1:
			_mapa.draw_dashed_line(o + Vector2(ru[i].x, ru[i].z) * e, o + Vector2(ru[i + 1].x, ru[i + 1].z) * e, Color(ROJO, 0.4), 2.0, 7.0)
	if dm and dm.visible and dm.planta == planta and (partida.acecho.nivel() >= 3 and not dm.tarea.is_empty() or dm._t_cojo > 0.0 or partida.acecho.dormido):
		var pd := o + Vector2(dm.global_position.x, dm.global_position.z) * e
		_mapa.draw_circle(pd, 8.0, ROJO)
		_mapa.draw_string(fuente, pd + Vector2(11, 6), "ÉL", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ROJO)
	# el plano de Abel: las piezas que quedan
	if partida.victimas.plano():
		for c in partida.inventos.cosas:
			var pc: Vector3 = c["p"]
			if dm and dm._planta_de(pc.y) == planta:
				_mapa.draw_string(fuente, o + Vector2(pc.x, pc.z) * e + Vector2(-4, 6), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.2, 0.32, 0.16))
	if partida.refugio.sabido and planta == "2":
		_mapa.draw_string(fuente, o + Vector2(8.0, -3.0) * e, "⌂", HORIZONTAL_ALIGNMENT_CENTER, -1, 24, Color(0.2, 0.32, 0.16))
	if meta != Vector2.INF:
		var r := 15.0 + 4.0 * sin(_t * 3.0)
		_mapa.draw_arc(meta, r, 0, TAU, 32, ROJO, 3.0, true)
		_mapa.draw_circle(meta, 4.0, ROJO)
	if _planta_de_evan() == planta and not partida.sin_nombres:
		var pj: Vector3 = juego.player.global_position
		var c := o + Vector2(pj.x, pj.z) * e
		var yaw: float = juego.player.rotation.y
		var f := Vector2(-sin(yaw), -cos(yaw))
		_mapa.draw_colored_polygon(PackedVector2Array([c + f * 17.0, c + f.orthogonal() * 7.0, c - f.orthogonal() * 7.0]), Color(ROJO, 0.55))
		_mapa.draw_circle(c, 6.5, ROJO)

# ================================================================================================== guardado
func estado() -> Dictionary:
	return {"vis": visitadas.keys(), "pistas": pistas.duplicate(), "t": t_paso, "paso": paso}

func aplicar(s: Dictionary) -> void:
	visitadas.clear()
	for k in s.get("vis", []):
		visitadas[String(k)] = true
	pistas = s.get("pistas", {})
	paso = String(s.get("paso", ""))
	t_paso = float(s.get("t", 0.0))
