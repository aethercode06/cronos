extends CanvasLayer
class_name GwAcertijos
## Los acertijos que se hacen con el dedo: la caja fuerte del padre, los fusibles, el laboratorio de fotos de Damian,
## sus máscaras y la nana en el piano. Las respuestas están siempre en la casa y son siempre las mismas. Mientras se
## hace uno, la casa sigue: si algo te golpea, se cierra solo.
## Imágenes hechas en Blender (tools/greywood/acertijos_blender.py), en un lienzo de 1400 × 646.

const L := Vector2(1400, 646)
const IMG := "res://greywood/acertijos/"
const CAJA := [14, 7, 24]
const AMPERIOS := [5, 10, 15]                                  # torre, tercera planta, sótano
const BANDEJAS := ["VINAGRE", "SAL", "METOL"]
const ORDEN_MASCARAS := ["espanta", "demonio", "ciervo", "tela"]
const NOMBRE_MASCARA := {"espanta": "De saco, cosida con puntadas de niño.", "demonio": "Roja. Huele a pintura y a hierro.", "ciervo": "Una calavera de ciervo con una correa detrás.", "tela": "De cuero, con una barba hecha de tiras."}
const NANA := [2, 4, 5, 4, 2, 3, 1, 0]                         # mi sol la sol · mi fa re do
const TECLAS := ["do", "re", "mi", "fa", "sol", "la", "si", "do2", "re2", "mi2"]
const TITULO := {"caja": "La caja del padre", "fusibles": "El cuadro de fusibles", "revelado": "El laboratorio", "mascaras": "Las máscaras", "nana": "El piano de la madre"}
## Qué marca suelta cada objeto guardado.
const GUARDA := {"llave de la torre": "caja", "llave del cuarto": "reloj_abierto", "llave del candado": "mascaras", "registros del sello": "archivo"}

var juego: Node3D
var partida: GwPartida
var activo := ""
var sitios := {}                # id -> Vector3
var relojes: Array = []         # {p, bueno, hecho}
var fusibles: Array = []        # {a, nodo, p}
var _luz_roja: OmniLight3D
var _t_roja := 0.0
var _raiz: Control
var _lienzo: Control
var _tex := {}
var _txt := ""
var _t := 0.0
var _agarra := ""               # lo que lleva el dedo
var _pos := Vector2.ZERO
# caja
var _nums := [0, 0, 0]
var _sel := 0
var _ang := 0.0
var _n_ant := 0
var _tiron := 0.0
# fusibles
var _puestos := ["", "", ""]    # amperios (texto) en cada portafusibles
var _chispa := 0.0
# laboratorio
var _papel := Vector2(700, 96)
var _en := -1                   # bandeja donde está
var _t_en := 0.0
var _rev := 0.0
var _parado := false
var _negro := 0.0
var _fin := 0.0
# máscaras
var _orden := ["demonio", "tela", "espanta", "ciervo"]
var _de := -1
# piano
var _toc: Array = []
var _tecla := -1
var _t_tecla := 0.0
var _cierre := -1.0             # cuenta atrás para cerrar tras resolver

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	layer = 63
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	_raiz.visible = false
	add_child(_raiz)
	var f := ColorRect.new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.color = Color(0.008, 0.008, 0.01, 1)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(f)
	_lienzo = Control.new()
	_lienzo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lienzo.mouse_filter = Control.MOUSE_FILTER_STOP
	_lienzo.draw.connect(_dibujar)
	_lienzo.gui_input.connect(_toque)
	_raiz.add_child(_lienzo)
	var b := Button.new()
	b.text = "DEJARLO"
	b.add_theme_font_size_override("font_size", 24)
	b.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	b.offset_left = -190
	b.offset_right = -26
	b.offset_top = 18
	b.offset_bottom = 78
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.12, 0.1, 0.08, 0.9)
	st.set_corner_radius_all(4)
	for e in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(e, st)
	b.add_theme_color_override("font_color", Color(0.85, 0.8, 0.68))
	b.pressed.connect(cerrar)
	_raiz.add_child(b)
	_sitios()

func _pieza(modelo: String, sala: String) -> Node3D:
	for par in juego.interior.piezas_nodos:
		if is_instance_valid(par[0]) and String(par[1].get("sala", "")) == sala and modelo in String(par[1]["m"]):
			return par[0]
	return null

func _sitios() -> void:
	var h: GwHistoria = juego.historia
	for x in [["caja", "vict_antique_iron_safe", "Oficina del padre"], ["cuna", "t_cuna_madera", "Habitación de los padres"], ["fusibles", "e_cuadro_vintage", "Instalaciones"],
			["revelado", "round_wooden_table_02", "Habitación cerrada de la torre"], ["cuaderno", "treasure_chest", "Habitación cerrada de la torre"], ["mascaras", "g_mascara_demonio", "Taller de Damian"],
			["nana", "pian_old_wooden_grand_piano", "Salón"], ["archivo", "drawer_cabinet", "Archivo"]]:
		var n := _pieza(x[1], x[2])
		if n:
			sitios[x[0]] = GwHistoria._centro(n)
		else:
			print("GW acertijos: falta ", x[1], " en ", x[2])
	if sitios.has("archivo"):
		sitios["archivo"] = Vector3(-1.9, 8.9, 8.45)     # el del medio
	if sitios.has("nana"):
		sitios["nana"] = (sitios["nana"] as Vector3) + Vector3(0, 0.1, 0.35)
	sitios["pared"] = Vector3(12.8, 5.85, 8.0)
	for par in juego.interior.piezas_nodos:
		var n: Node3D = par[0]
		if is_instance_valid(n) and "grandfather_clock" in String(par[1]["m"]) and String(par[1].get("t", "")) != "reloj":
			relojes.append({"p": GwHistoria._centro(n), "bueno": String(par[1].get("sala", "")) == "Comedor", "hecho": false, "sala": String(par[1].get("sala", ""))})
	# las cosas guardadas no se ven ni se cogen hasta resolver lo suyo
	for ob in h.objetos:
		if GUARDA.has(ob["id"]):
			ob["cerrado"] = GUARDA[ob["id"]]
			(ob["nodo"] as Node3D).visible = false
	# el laboratorio: las tres bandejas y el farol de cristal rojo, sobre la mesa de la torre
	if sitios.has("revelado"):
		var c: Vector3 = sitios["revelado"]
		var mesa := juego.terror._caja_mundo(_pieza("round_wooden_table_02", "Habitación cerrada de la torre")) as AABB
		for i in 3:
			var ba: Node3D = (load("res://zarek/kit/bandeja.glb") as PackedScene).instantiate()
			add_child_3d(ba)
			var cb := GwPuertas._caja(ba)
			ba.scale = Vector3.ONE * (minf(0.27, mesa.size.x * 0.29) / maxf(cb.size.x, cb.size.z))
			ba.global_position = Vector3(c.x + (i - 1) * minf(0.29, mesa.size.x * 0.3), mesa.end.y + 0.004, c.z + mesa.size.z * 0.1)
		var fa: Node3D = (load("res://zarek/muebles/Lantern_01.glb") as PackedScene).instantiate()
		add_child_3d(fa)
		var cf := GwPuertas._caja(fa)
		fa.scale = Vector3.ONE * (0.26 / cf.size.y)
		fa.global_position = Vector3(c.x + 0.05, mesa.end.y, c.z - mesa.size.z * 0.28)
		_luz_roja = OmniLight3D.new()
		_luz_roja.light_color = Color(1.0, 0.09, 0.04)
		_luz_roja.light_energy = 0.0
		_luz_roja.omni_range = 6.5
		_luz_roja.shadow_enabled = false
		add_child_3d(_luz_roja)
		_luz_roja.global_position = fa.global_position + Vector3(0, 0.34, 0)
		sitios["revelado"] = Vector3(c.x, mesa.end.y + 0.05, c.z)
	for x in [[10, "Cocina"], [15, "Almacén"]]:
		var p: Vector3 = partida.armas.sitio(x[1])
		if p == Vector3.INF:
			continue
		var n: Node3D = (load("res://zarek/objetos/s_fusible.glb") as PackedScene).instantiate()
		add_child_3d(n)
		var cn := GwPuertas._caja(n)
		n.scale = Vector3.ONE * (0.1 / maxf(cn.size.x, maxf(cn.size.y, cn.size.z)))
		n.global_position = p + Vector3(0, 0.02, 0)
		fusibles.append({"a": x[0], "nodo": n, "p": p + Vector3(0, 0.05, 0)})
	var cu := partida.armas.sitio("Almacén")
	if cu != Vector3.INF:
		var n: Node3D = (load("res://zarek/objetos/obj_old_book_4.glb") as PackedScene).instantiate()
		add_child_3d(n)
		n.global_position = cu + Vector3(0, 0.005, 0)
		n.rotation.y = 0.6
		sitios["bocetos2"] = cu + Vector3(0, 0.06, 0)
	print("GW acertijos: %d sitios · %d relojes · %d fusibles por encontrar" % [sitios.size(), relojes.size(), fusibles.size()])

func add_child_3d(n: Node3D) -> void:
	juego.add_child(n)
	for mi in n.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).visibility_range_end = 16.0
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func m(k: String) -> bool:
	return bool(juego.historia.marcas.get(k, false))

func marca(k: String) -> void:
	juego.historia.marcas[k] = true

# ================================================================================================== en la casa
func puntos() -> Array:
	var r := []
	if activo != "":
		return r
	if sitios.has("caja"):
		if not m("caja"):
			r.append({"k": "acertijo", "id": "caja", "p": sitios["caja"], "txt": "ABRIR LA CAJA FUERTE", "r": 2.1, "peso": 0.6})
	if sitios.has("cuna"):
		r.append({"k": "acertijo", "id": "cuna", "p": sitios["cuna"], "txt": "MIRAR LA CUNA", "r": 2.0})
	if sitios.has("fusibles") and not m("fusibles"):
		r.append({"k": "acertijo", "id": "fusibles", "p": sitios["fusibles"], "txt": "ABRIR EL CUADRO", "r": 2.0, "peso": 0.7})
	if sitios.has("revelado"):
		r.append({"k": "acertijo", "id": "revelado", "p": sitios["revelado"], "txt": "MIRAR LA FOTO" if m("revelado") else "REVELAR", "r": 2.0, "peso": 0.6})
	if sitios.has("cuaderno"):
		r.append({"k": "acertijo", "id": "cuaderno", "p": sitios["cuaderno"], "txt": "LEER LAS INSTRUCCIONES", "r": 2.0, "peso": 0.7})
	if sitios.has("bocetos2"):
		r.append({"k": "acertijo", "id": "bocetos2", "p": sitios["bocetos2"], "txt": "LEER EL CUADERNO", "r": 1.9, "peso": 0.4})
	if sitios.has("mascaras") and not m("mascaras"):
		r.append({"k": "acertijo", "id": "mascaras", "p": sitios["mascaras"], "txt": "MIRAR LAS MÁSCARAS", "r": 2.1, "peso": 0.6})
	if sitios.has("nana"):
		r.append({"k": "acertijo", "id": "nana", "p": sitios["nana"], "txt": "TOCAR EL PIANO", "r": 2.0, "peso": 0.7})
	if partida.recuerda or "nana2" in juego.historia.leidas:
		r.append({"k": "acertijo", "id": "pared", "p": sitios["pared"], "txt": "LEER LA PARED", "r": 2.2, "peso": 0.7})
	if sitios.has("archivo") and not m("archivo"):
		r.append({"k": "acertijo", "id": "archivo", "p": sitios["archivo"], "txt": "ABRIR EL CAJÓN", "r": 2.0, "peso": 0.5})
	for f in fusibles:
		r.append({"k": "acertijo", "id": "fusible", "f": f, "p": f["p"], "txt": "COGER EL FUSIBLE", "r": 1.9, "peso": 0.4})
	if m("revelado") and not m("reloj_abierto"):
		for x in relojes:
			if not x["hecho"]:
				r.append({"k": "acertijo", "id": "reloj", "x": x, "p": x["p"], "txt": "ABRIR LA CAJA DEL RELOJ", "r": 2.0, "peso": 0.7})
	return r

func usar(o: Dictionary) -> void:
	var h: GwHistoria = juego.historia
	match String(o["id"]):
		"cuna":
			h.leer("cuna")
		"cuaderno":
			h.leer("laboratorio")
		"bocetos2":
			h.leer("mascaras")
		"pared":
			h.leer("nana2")
		"fusible":
			var f: Dictionary = o["f"]
			fusibles.erase(f)
			(f["nodo"] as Node3D).queue_free()
			h._dar("fusible de %d" % int(f["a"]))
			ZarekSonido.en(juego, "gw_clic", f["p"], -4.0, 6.0)
			juego.aviso("Un fusible de cerámica. En la banda pone %d." % int(f["a"]))
			partida.guardar()
		"reloj":
			_reloj(o["x"])
		"archivo":
			if h.tiene("llave del archivo"):
				marca("archivo")
				h.llevo.erase("llave del archivo")
				ZarekSonido.en(juego, "cajon_abrir", sitios["archivo"], -2.0, 10.0)
				_sacar("registros del sello")
			else:
				marca("archivo_visto")
				ZarekSonido.en(juego, "pomo_cerrado", sitios["archivo"], -4.0, 8.0)
				juego.aviso("Cerrado. Junto a la cerradura alguien grabó una clave de sol. «Archivo de la casa: que ella no lo lea».")
		"fusibles", "caja", "mascaras", "nana":
			abrir(o["id"])
		"revelado":
			if m("revelado"):
				abrir("revelado")
			elif not m("fusibles"):
				marca("torre_vista")
				juego.aviso("Tres bandejas, papel de fotos y un farol rojo que no enciende. Sin esa luz el papel se vela. Por la pared baja un cable: «línea de la torre».")
				partida.guardar()
			else:
				abrir("revelado")

func _sacar(id: String) -> void:
	for ob in juego.historia.objetos.duplicate():
		if String(ob["id"]) == id:
			juego.historia._coger(ob)
			return

func _reloj(x: Dictionary) -> void:
	x["hecho"] = true
	ZarekSonido.en(juego, "armario", x["p"], -4.0, 10.0, 1.2)
	if x["bueno"]:
		marca("reloj_abierto")
		_sacar("llave del cuarto")
		# y él lo ha oído
		await get_tree().create_timer(2.6).timeout
		ZarekSonido.en(juego, "campana", x["p"], 2.0, 40.0, 0.8)
		if juego.damian and not partida.preso:
			juego.aviso("El reloj ha dado la hora, solo. Lo ha oído toda la casa.")
			_traer_a_damian(x["p"])
		return
	juego.historia.marcas["reloj_" + String(x["sala"])] = true
	if juego.evan:
		juego.evan.asustar(0.5)
	juego.aviso(["Pesas, polvo y una polilla. Aquí no es.", "Nada. El péndulo se mueve al abrir, como si respirara.", "Vacío. No es el reloj de la foto."][relojes.find(x) % 3])

func _traer_a_damian(p: Vector3) -> void:
	var dm: GwDamian = juego.damian
	if dm == null or partida.prueba:
		return
	if dm.estado == GwDamian.S.DORMIDO:
		dm.descansar(0.0)
		dm.aparecer(dm._planta_de(p.y))
	dm.atraer(p)

# ================================================================================================== abrir y cerrar
func abrir(id: String) -> void:
	if activo != "":
		return
	activo = id
	var h: GwHistoria = juego.historia
	_cierre = -1.0
	_agarra = ""
	_txt = ""
	match id:
		"caja":
			marca("caja_vista")
			_sel = 0
			_ang = -float(_nums[0]) * TAU / 40.0
			_n_ant = _nums[0]
			_txt = "Gira la rueda. Toca una ventanilla para cambiar de número. Luego tira de la manija."
		"fusibles":
			_puestos = ["", "", ""]
			_txt = "Arrastra cada fusible a su sitio." if _tengo().size() == 3 else "Faltan fusibles. En la tapa: «Repuestos: uno en la cocina, otro en el almacén»."
			if _tengo().size() < 3:
				marca("fusibles_vistos")
		"revelado":
			_reset_papel()
			_txt = "" if m("revelado") else "Arrastra el papel a las bandejas."
			_fin = 1.0 if m("revelado") else 0.0
		"mascaras":
			marca("mascaras_vistas")
			_txt = "Cuatro ganchos numerados y, debajo, una trampilla cerrada. Arrastra una máscara sobre otra para cambiarlas."
		"nana":
			_toc = []
			if not "nana1" in h.leidas:
				h.leidas.append("nana1")
			_txt = "En el atril, media partitura. La otra mitad está arrancada." if not "nana2" in h.leidas else ""
	juego.player.frozen = true
	juego.touch.visible = false
	partida.capa.visible = false
	juego.ui.visible = false
	partida.diario.boton(false)
	_raiz.visible = true
	_lienzo.queue_redraw()

func cerrar() -> void:
	if activo == "":
		return
	activo = ""
	_raiz.visible = false
	juego.player.frozen = false
	juego.touch.visible = true
	partida.capa.visible = true
	juego.ui.visible = true
	partida.diario.boton(true)
	partida.guardar()

func _img(n: String) -> Texture2D:
	if not _tex.has(n):
		_tex[n] = load(IMG + n)
	return _tex[n]

func _son(n: String, db := -6.0, tono := 1.0) -> void:
	ZarekSonido.en(juego, n, juego.player.camera.global_position, db, 12.0, tono)

## Lo que se oye por la casa mientras se toquetea.
func _ruido(r: float) -> void:
	if juego.damian:
		juego.damian.oir(juego.player.global_position, r)

func _tengo() -> Array:
	var r := [5]
	for a in [10, 15]:
		if juego.historia.tiene("fusible de %d" % a):
			r.append(a)
	return r

## Resuelto: suena, se deja ver un momento y se cierra.
func resolver(id: String) -> void:
	if m(id) or _cierre >= 0.0:
		return
	marca(id)
	partida.vibrar(120, 0.6)
	_cierre = 1.3
	match id:
		"caja":
			_txt = "Clac."
			_son("cerrojo_1" if ZarekSonido.hay("cerrojo_1") else "gw_clac", 0.0, 0.7)
		"fusibles":
			_txt = "Las tres líneas zumban. Vuelve la corriente."
			_son("interruptor", 0.0, 0.7)
		"revelado":
			_txt = ""
			_cierre = -1.0
			if not "foto" in juego.historia.leidas:
				juego.historia.leidas.append("foto")
		"mascaras":
			_txt = "Los cuatro ganchos bajan a la vez."
			_son("gw_clac", 2.0, 0.6)
			_cierre = 1.8
		"nana":
			_txt = "La casa entera se queda callada."
			_cierre = 2.4

func _premio(id: String) -> void:
	var h: GwHistoria = juego.historia
	match id:
		"caja":
			_sacar("llave de la torre")
			ZarekSonido.en(juego, "gemido" if ZarekSonido.hay("gemido") else "madre_gime", juego.player.global_position + Vector3(0, -3.0, 0), -2.0, 20.0, 0.7)
		"fusibles":
			for a in [10, 15]:
				h.llevo.erase("fusible de %d" % a)
			h._actualizar_llevo()
			juego.aviso("La torre ya tiene luz. Y abajo, en el pasillo, alguien ha dejado de andar.")
			if juego.interior:
				juego.interior.parpadear("Instalaciones", 1.6)
			partida.guardar()
			await get_tree().create_timer(3.5).timeout
			_traer_a_damian(sitios["fusibles"])
		"mascaras":
			_sacar("llave del candado")
			if juego.interior:
				juego.interior.parpadear("Taller de Damian", 3.0)
			await get_tree().create_timer(1.8).timeout
			if not partida.preso:
				ZarekSonido.en(juego, "damian_risa", juego.player.global_position + juego.player.global_transform.basis.z * 2.5 + Vector3(0, 1.6, 0), 0.0, 20.0)
				if juego.evan:
					juego.evan.asustar(1.0)
		"nana":
			h._dar("llave del archivo")
			juego.aviso("Algo cae dentro del piano. Entre las cuerdas hay una llave pequeña, con una clave de sol en la cabeza.")
			if juego.madre:
				juego.madre.escuchar(sitios["nana"])
			partida.guardar()

# ================================================================================================== cada fotograma
func _process(delta: float) -> void:
	_t += delta
	if _luz_roja:
		var si: bool = m("fusibles") and juego.elec.corriente and juego.player.global_position.y > 7.0
		_luz_roja.light_energy = move_toward(_luz_roja.light_energy, (2.4 + 0.15 * sin(_t * 23.0)) if si else 0.0, delta * 3.0)
		_luz_roja.visible = _luz_roja.light_energy > 0.02
	if activo == "":
		return
	if partida.preso or partida.menu != null or not partida.jugando and not partida.prueba:
		cerrar()
		return
	_tiron = maxf(0.0, _tiron - delta * 2.5)
	_chispa = maxf(0.0, _chispa - delta * 2.0)
	_t_tecla = maxf(0.0, _t_tecla - delta)
	if _cierre >= 0.0:
		_cierre -= delta
		if _cierre < 0.0:
			var id := activo
			cerrar()
			_premio(id)
			return
	if activo == "revelado" and not m("revelado"):
		_revelar(delta)
	elif activo == "revelado":
		_fin = minf(1.0, _fin + delta * 0.8)
	_lienzo.queue_redraw()

func _revelar(delta: float) -> void:
	if _agarra != "" or _en < 0 or _negro > 0.0 and _negro < 1.0:
		if _negro > 0.0:
			_negro = minf(1.0, _negro + delta * 0.7)
		return
	_t_en += delta
	match String(BANDEJAS[_en]):
		"METOL":
			if not _parado and _negro == 0.0:
				_rev = minf(1.0, _rev + delta / 4.0)
				if _rev >= 1.0 and _t_en < 90.0:
					_txt = "Ya se ven las caras. Hay que pararlo antes de que se oscurezca."
				if _t_en > 14.0:
					_negro = 0.01
					_txt = "Demasiado rato. Se ha puesto negro. Quedan más papeles."
		"VINAGRE":
			if _rev < 0.6:
				_txt = "No pasa nada. El papel sigue en blanco."
			elif not _parado and _t_en > 1.6:
				_parado = true
				_txt = "Ha dejado de oscurecerse."
				_son("gw_clic", -10.0, 0.6)
		"SAL":
			if _rev < 0.6:
				_txt = "No pasa nada. El papel sigue en blanco."
			elif not _parado:
				if _negro == 0.0:
					_negro = 0.01
					_txt = "La imagen se come a sí misma y se pone negra. Ese no era el orden. Quedan más papeles."
			elif _t_en > 2.0:
				resolver("revelado")
				_fin = 0.0

func _reset_papel() -> void:
	_papel = Vector2(1240, 96)
	_en = -1
	_t_en = 0.0
	_rev = 0.0
	_parado = false
	_negro = 0.0

# ================================================================================================== el dedo
func _escala() -> float:
	return minf(_lienzo.size.x / L.x, _lienzo.size.y / L.y)

func _origen() -> Vector2:
	return (_lienzo.size - L * _escala()) * 0.5

func _toque(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = ((ev as InputEventMouseButton).position - _origen()) / _escala()
		if ev.pressed:
			pulsar(p)
		else:
			soltar(p)
	elif ev is InputEventMouseMotion and _agarra != "":
		mover(((ev as InputEventMouseMotion).position - _origen()) / _escala())

const C_DIAL := Vector2(440, 333)
static func ventanilla(i: int) -> Vector2:
	return Vector2(875 + i * 145, 298)
static func portafusible(i: int) -> Vector2:
	return Vector2(240 + i * 270, 268)
static func repuesto(i: int) -> Vector2:
	return Vector2(1030 + i * 120, 245)
static func bandeja(i: int) -> Vector2:
	return Vector2(260 + i * 440, 378)
static func gancho(i: int) -> Vector2:
	return Vector2(235 + i * 310, 335)

func pulsar(p: Vector2) -> void:
	if _cierre >= 0.0:
		return
	_pos = p
	match activo:
		"caja":
			for i in 3:
				if p.distance_to(ventanilla(i)) < 68.0:
					_sel = i
					_ang = -float(_nums[i]) * TAU / 40.0
					_n_ant = _nums[i]
					_son("gw_clac", -8.0)
					return
			if p.distance_to(C_DIAL) < 250.0:
				_agarra = "dial"
			elif Rect2(830, 420, 390, 130).has_point(p):
				_tiron = 1.0
				if _nums == CAJA:
					resolver("caja")
				else:
					_son("pomo_cerrado", -2.0, 0.8)
					_ruido(5.0)
					_txt = "La manija no cede."
		"fusibles":
			for i in 3:
				if _puestos[i] != "" and p.distance_to(portafusible(i)) < 120.0:
					_agarra = _puestos[i]
					_puestos[i] = ""
					_son("gw_clic", -8.0)
					return
			var hay := _tengo()
			for i in hay.size():
				if not str(hay[i]) in _puestos and p.distance_to(repuesto(i)) < 110.0:
					_agarra = str(hay[i])
					_son("gw_clic", -10.0)
					return
		"revelado":
			if m("revelado"):
				if _fin >= 0.9:
					cerrar()
				return
			if _negro >= 1.0:
				_reset_papel()
				_txt = "Otro papel."
				_son("pagina", -8.0)
				return
			if absf(p.x - _papel.x) < 140.0 and absf(p.y - _papel.y) < 120.0 and _negro == 0.0:
				_agarra = "papel"
				_en = -1
				_son("paso_agua" if _papel.y > 200.0 else "pagina", -16.0, 1.6)
		"mascaras":
			for i in 4:
				if absf(p.x - gancho(i).x) < 150.0 and absf(p.y - gancho(i).y) < 190.0:
					_de = i
					_agarra = _orden[i]
					_txt = NOMBRE_MASCARA[_orden[i]]
					_son("impacto_tela", -12.0)
		"nana":
			_tocar(p)

func mover(p: Vector2) -> void:
	if activo == "caja" and _agarra == "dial":
		var a := (_pos - C_DIAL).angle_to(p - C_DIAL)
		if (p - C_DIAL).length() > 24.0:
			_ang += a
		var n := posmod(roundi(-_ang / (TAU / 40.0)), 40)
		if n != _n_ant:
			_n_ant = n
			_nums[_sel] = n
			_son("gw_clic", -12.0, 1.0 + 0.04 * (n % 3))
			partida.vibrar(7, 0.35)
	elif activo == "revelado" and _agarra == "papel":
		_papel = Vector2(clampf(p.x, 90, 1310), clampf(p.y, 80, 560))
	_pos = p

func soltar(p: Vector2) -> void:
	var que := _agarra
	_agarra = ""
	match activo:
		"caja":
			if que == "dial":
				_ang = -float(_nums[_sel]) * TAU / 40.0
		"fusibles":
			if que == "":
				return
			for i in 3:
				if _puestos[i] == "" and p.distance_to(portafusible(i)) < 130.0:
					_puestos[i] = que
					_son("gw_clac", -4.0, 1.2)
					partida.vibrar(30, 0.5)
					break
			if not "" in _puestos:
				_probar_fusibles()
		"revelado":
			if que == "":
				return
			for i in 3:
				if absf(p.x - bandeja(i).x) < 185.0 and absf(p.y - bandeja(i).y) < 150.0:
					_en = i
					_t_en = 0.0
					_papel = bandeja(i)
					_son("paso_agua", -12.0, 1.3)
					_txt = ""
		"mascaras":
			if que == "":
				return
			var a := clampi(roundi((p.x - 235.0) / 310.0), 0, 3)
			if a != _de:
				_orden[_de] = _orden[a]
				_orden[a] = que
				_son("gw_clac", -6.0, 0.9)
				_ruido(3.0)
			_de = -1
			if _orden == ORDEN_MASCARAS:
				resolver("mascaras")
			elif a != -1:
				_txt = "Nada. Algo tira por detrás de los ganchos, pero no cede." if randf() < 0.5 else NOMBRE_MASCARA[que]

func _probar_fusibles() -> void:
	for i in 3:
		if int(_puestos[i]) != AMPERIOS[i]:
			_chispa = 1.0
			_puestos = ["", "", ""]
			_txt = "Un chispazo. Alguna línea pide más de lo que aguanta su fusible."
			_son("estatica", 0.0, 1.8)
			_ruido(9.0)
			partida.vibrar(180, 1.0)
			if juego.evan:
				juego.evan.asustar(0.6)
			return
	resolver("fusibles")

func _tocar(p: Vector2) -> void:
	if p.y < 138.0 or p.y > 632.0:
		return
	var negra := -1
	if p.y < 418.0:
		for i in [0, 1, 3, 4, 5, 7, 8]:
			if absf(p.x - (88.0 + 136.0 * (i + 0.5))) < 40.0:
				negra = i
	var k := clampi(int((p.x - 20.0) / 136.0), 0, 9)
	_tecla = k if negra < 0 else 100 + negra
	_t_tecla = 0.28
	if negra < 0:
		_son("gw_tecla_" + TECLAS[k], 1.0)
		_toc.append(k)
	else:
		_son("gw_tecla_" + TECLAS[negra], 1.0, pow(2.0, 1.0 / 12.0))
		_toc.append(-1)
	_ruido(8.0)
	partida.vibrar(14, 0.3)
	while _toc.size() > NANA.size():
		_toc.pop_front()
	if _toc == NANA:
		resolver("nana")
	elif not m("nana") and _toc.size() >= 4 and _toc.slice(-4) == NANA.slice(0, 4):
		_txt = "Eso es. Así empieza."

# ================================================================================================== dibujar
func _letra(p: Vector2, t: String, tam: int, col: Color, ancho := 600.0) -> void:
	var f := ThemeDB.fallback_font
	_lienzo.draw_string(f, p - Vector2(ancho * 0.5, 0), t, HORIZONTAL_ALIGNMENT_CENTER, ancho, tam, col)

func _pon(t: Texture2D, c: Vector2, tam: Vector2, col := Color.WHITE) -> void:
	_lienzo.draw_texture_rect(t, Rect2(c - tam * 0.5, tam), false, col)

func _dibujar() -> void:
	if activo == "":
		return
	var e := _escala()
	_lienzo.draw_set_transform(_origen(), 0.0, Vector2(e, e))
	var tinta := Color(0.1, 0.08, 0.06)
	match activo:
		"caja":
			_lienzo.draw_texture_rect(_img("caja.jpg"), Rect2(Vector2.ZERO, L), false)
			for i in 3:
				var v := ventanilla(i)
				if i == _sel and _cierre < 0.0:
					_lienzo.draw_rect(Rect2(v - Vector2(62, 62), Vector2(124, 124)), Color(1.0, 0.8, 0.4, 0.55 + 0.25 * sin(_t * 4.0)), false, 4.0)
				_letra(v + Vector2(0, 21), "%02d" % int(_nums[i]), 58, tinta, 120)
			_lienzo.draw_set_transform(_origen() + C_DIAL * e, _ang, Vector2(e, e))
			_pon(_img("dial.png"), Vector2.ZERO, Vector2(460, 460))
			_lienzo.draw_set_transform(_origen(), 0.0, Vector2(e, e))
			if _tiron > 0.0:
				_lienzo.draw_circle(Vector2(1020, 488), 200.0 * _tiron, Color(1, 0.85, 0.5, 0.05 * _tiron))
		"fusibles":
			_lienzo.draw_texture_rect(_img("fusibles.jpg"), Rect2(Vector2.ZERO, L), false)
			for i in 3:
				var c := portafusible(i)
				_letra(Vector2(c.x, 464), ["TORRE", "TERCERA PLANTA", "SÓTANO"][i], 22, tinta, 226)
				_letra(Vector2(c.x, 491), ["1 bombilla, 1 ampliadora", "5 bombillas", "2 bombillas, la caldera"][i], 17, tinta, 228)
				if _puestos[i] != "":
					_pon(_img("fusible_%s.png" % _puestos[i]), c, Vector2(110, 280))
			var hay := _tengo()
			for i in hay.size():
				if not str(hay[i]) in _puestos and _agarra != str(hay[i]):
					_pon(_img("fusible_%d.png" % int(hay[i])), repuesto(i), Vector2(98, 250))
			_lienzo.draw_rect(Rect2(985, 400, 330, 150), Color(0.72, 0.66, 0.52))
			_lienzo.draw_rect(Rect2(985, 400, 330, 150), Color(0.2, 0.15, 0.1, 0.5), false, 2.0)
			_letra(Vector2(1150, 434), "Lo que gasta cada cosa", 21, Color(0.35, 0.08, 0.05), 320)
			_letra(Vector2(1150, 467), "Bombilla: 2", 22, tinta, 320)
			_letra(Vector2(1150, 498), "Ampliadora de fotos: 3", 22, tinta, 320)
			_letra(Vector2(1150, 529), "Bomba de la caldera: 11", 22, tinta, 320)
			if _agarra != "":
				_pon(_img("fusible_%s.png" % _agarra), _pos, Vector2(120, 306))
			if _chispa > 0.0:
				_lienzo.draw_rect(Rect2(-600, -300, 2600, 1300), Color(0.8, 0.9, 1.0, _chispa * _chispa * 0.8))
		"revelado":
			if m("revelado"):
				_pon(_img("foto_reloj.jpg"), Vector2(700, 300), Vector2(940, 862) * 0.67, Color(_fin, _fin, _fin))
				if _fin >= 0.9:
					_letra(Vector2(700, 634), "La llave está dentro de ese reloj. En la casa hay varios iguales.", 25, Color(0.88, 0.83, 0.7), 1300)
			else:
				_lienzo.draw_texture_rect(_img("laboratorio.jpg"), Rect2(Vector2.ZERO, L), false)
				for i in 3:
					_letra(Vector2(260 + i * 440, 596), BANDEJAS[i], 34, Color(0.12, 0.0, 0.0), 290)
				var tam := Vector2(238, 218)
				var r := Rect2(_papel - tam * 0.5, tam)
				_lienzo.draw_rect(Rect2(r.position + Vector2(8, 10), tam), Color(0, 0, 0, 0.45))
				_lienzo.draw_rect(r, Color(0.86, 0.2, 0.09))
				if _rev > 0.0:
					_lienzo.draw_texture_rect(_img("foto_reloj.jpg"), r, false, Color(0.95, 0.2, 0.09, _rev))
				if _negro > 0.0:
					_lienzo.draw_rect(r, Color(0.05, 0.0, 0.0, _negro * 0.94))
				if _en >= 0 and _agarra == "":
					_lienzo.draw_rect(Rect2(bandeja(_en) - Vector2(180, 140), Vector2(360, 280)), Color(0.35, 0.03, 0.01, 0.16 + 0.05 * sin(_t * 3.0)))
		"mascaras":
			_lienzo.draw_texture_rect(_img("percha.jpg"), Rect2(Vector2.ZERO, L), false)
			var baja := 0.0 if _cierre < 0.0 else (1.8 - _cierre) * 30.0
			for i in 4:
				if i == _de:
					continue
				var c := gancho(i) + Vector2(0, baja)
				_pon(_img("mascara_%s.png" % _orden[i]), c + Vector2(9, 12), Vector2(440, 300), Color(0, 0, 0, 0.5))
				_pon(_img("mascara_%s.png" % _orden[i]), c, Vector2(440, 300))
			if _agarra != "":
				_pon(_img("mascara_%s.png" % _agarra), _pos, Vector2(484, 330))
		"nana":
			_lienzo.draw_texture_rect(_img("piano.jpg"), Rect2(Vector2.ZERO, L), false)
			var leidas: Array = juego.historia.leidas
			for i in 10:
				_letra(Vector2(88 + 136 * i, 612), ["DO", "RE", "MI", "FA", "SOL", "LA", "SI", "DO", "RE", "MI"][i], 24, Color(0.25, 0.2, 0.14, 0.75), 130)
			if _t_tecla > 0.0:
				if _tecla < 100:
					_lienzo.draw_rect(Rect2(22 + 136 * _tecla, 420, 132, 208), Color(0.2, 0.12, 0.05, minf(0.42, _t_tecla * 1.5)))
				else:
					_lienzo.draw_rect(Rect2(88 + 136 * (_tecla - 99.5) - 36, 146, 72, 270), Color(0.6, 0.5, 0.4, minf(0.2, _t_tecla * 0.6)))
			# las dos mitades de la partitura, en el atril
			for q in [[470, "nana1", "MI  SOL  LA  SOL"], [930, "nana2", "MI  FA  RE  DO"]]:
				var hay2: bool = q[1] in leidas
				_lienzo.draw_rect(Rect2(float(q[0]) - 215, 14, 430, 92), Color(0.74, 0.68, 0.54) if hay2 else Color(0.12, 0.09, 0.07, 0.8))
				if hay2:
					for k in 5:
						_lienzo.draw_line(Vector2(float(q[0]) - 200, 28 + k * 9), Vector2(float(q[0]) + 200, 28 + k * 9), Color(0.2, 0.15, 0.1, 0.35), 1.0)
				_letra(Vector2(float(q[0]), 96 if hay2 else 72), q[2] if hay2 else "falta la otra mitad", 27, tinta if hay2 else Color(0.6, 0.52, 0.42), 420)
	if _txt != "":
		var y := 636.0 if activo != "nana" else 130.0
		if activo == "nana":
			_lienzo.draw_rect(Rect2(200, 108, 1000, 30), Color(0, 0, 0, 0.6))
		else:
			_lienzo.draw_rect(Rect2(0, 608, 1400, 38), Color(0, 0, 0, 0.62))
		_letra(Vector2(700, y if activo == "nana" else 635.0), _txt, 23, Color(0.9, 0.85, 0.73), 1380)

# ================================================================================================== guardar
func estado() -> Dictionary:
	return {"nums": _nums, "orden": _orden}

func aplicar(s: Dictionary) -> void:
	if s.has("nums"):
		_nums = Array(s["nums"]).map(func(x): return int(x))
	if s.has("orden"):
		_orden = Array(s["orden"])
	var h: GwHistoria = juego.historia
	# partidas de antes de los acertijos: lo que ya se cogió, resuelto está
	var quedan := h.objetos.map(func(o): return String(o["id"]))
	for id in GUARDA:
		if not id in quedan:
			marca(GUARDA[id])
	if m("reloj_abierto"):
		for k in ["fusibles", "revelado"]:
			marca(k)
	if m("archivo"):
		marca("nana")
	for f in fusibles.duplicate():
		if m("fusibles") or h.tiene("fusible de %d" % int(f["a"])):
			(f["nodo"] as Node3D).queue_free()
			fusibles.erase(f)
	for x in relojes:
		x["hecho"] = m("reloj_" + String(x["sala"]))
