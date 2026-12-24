extends Node3D
class_name GwRefugio
## Tu sitio en la casa: los almacenes de la tercera planta, donde Tomás se escondió la primera noche. Se arregla poco a poco con
## las piezas que encuentras (cerrojo, luz, camastro, una salida por el suelo y una campanilla en la escalera), se
## guardan cosas en el arcón y en el banco se preparan otras. El juego no se para mientras.
## Damian lo busca: el ruido, la sangre y entrar con él detrás suben su `sospecha`; cuando está seguro, sube y tira la
## puerta (`_asalto`). Antes avisa: se para al otro lado y escucha.

const PUERTA := "2:3:-5.5"
const SALA := "Almacenes"
const Y := 7.9
const BANCO := Vector3(10.9, 7.9, -2.5)
const CAMA := Vector3(12.3, 7.9, -5.0)
const ARCON := Vector3(9.0, 7.9, -2.55)
const SALIDA := Vector3(10.7, 7.9, -4.5)
const ABAJO := Vector3(9.6, 4.42, -4.6)      # el dormitorio de la segunda planta
const MEJORAS := {
	"cerrojo": ["Un cerrojo", {"clavos": 1}, "Cierra por dentro. Si sube, la puerta aguanta."],
	"luz": ["Luz", {"aceite": 1}, "Con la lámpara encendida, ella no entra y se te pasa el miedo."],
	"cama": ["El camastro", {"manta": 1}, "Dormir cura del todo. Él sigue despierto."],
	"salida": ["Una salida", {"cuerda": 1}, "Por la trampilla, al dormitorio de abajo."],
	"timbre": ["Una campanilla", {"latas": 1}, "Suena si él sube a esta planta."],
}
const RECETAS := {
	"vendas": ["Tres vendas", {"manta": 1, "alcohol": 1}],
	"coctel": ["Una botella de fuego", {"alcohol": 1, "cerillas": 1}],
	"senuelo": ["Un muñeco con ropa", {"manta": 1, "cuerda": 1}],
	"cepo": ["Un cepo", {"cadena": 1, "clavos": 1}],
	"latas": ["Latas con cordel", {"cuerda": 1}],
}
var juego: Node3D
var partida: GwPartida
var hecho := {}
var arcon := {}
var sabido := false
var sospecha := 0.0
var asaltos := 0
var abierto := false
var echado := false
var _asaltando := false
var _t_asalto := 0.0
var _t_escucha := 60.0
var _t_dormir := 0.0
var _t_timbre := 0.0
var _estaba := ""            # planta de Damian
var _n := {}
var _lampara: OmniLight3D
var _capa: CanvasLayer
var _raiz: Control
var _t := 0.0

## Lo que ocupan el camastro, el banco, el arcón y la trampilla: ahí la casa no pone nada más.
static func hueco(p: Vector3) -> bool:
	if p.y < 7.7 or p.y > 10.0:
		return false
	return Rect2(11.45, -6.7, 1.6, 2.85).has_point(Vector2(p.x, p.z)) or Rect2(8.4, -3.4, 3.4, 1.4).has_point(Vector2(p.x, p.z)) \
			or Rect2(10.0, -5.3, 1.5, 1.5).has_point(Vector2(p.x, p.z))

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	var lu: GwLugares = partida.lugares
	lu._apagar(lu._pon("zarek/muebles/wooden_table_02", BANCO, PI, 0.84, self, true), Color(0.5, 0.48, 0.45))
	lu._pon("greywood/hogar/panel_herramientas", BANCO + Vector3(0, 1.15, 0.38), PI, 0.0, self)
	lu._pon("zarek/muebles/treasure_chest", ARCON, PI, 0.62, self, true)
	lu._apagar(lu._pon("zarek/kit/jergon", CAMA, 0.0, 0.0, self), Color(0.42, 0.37, 0.28))
	_n["cama"] = lu._pon("greywood/hogar/cama_manta", CAMA + Vector3(0, 0.12, 0), 0.0, 0.0, self)
	_n["luz"] = lu._pon("zarek/objetos/obj_old_lantern", BANCO + Vector3(-0.55, 0.84, 0.05), 0.4, 0.34, self)
	_lampara = lu._luz(BANCO + Vector3(-0.5, 1.55, -0.35), 2.2, 8.0, self)
	_n["salida"] = Node3D.new()
	add_child(_n["salida"])
	_tapa = Node3D.new()
	(_n["salida"] as Node3D).add_child(_tapa)
	_tapa.global_position = SALIDA + Vector3(0.45, 0.02, 0)
	var ta := lu._pon("zarek/kit/tarima", SALIDA + Vector3(0, 0.02, 0), 0.0, 0.0, _tapa, false, juego.material("madera"))
	if ta:
		var c := GwPuertas._caja(ta)
		ta.scale = Vector3(0.9 / maxf(0.1, c.size.x), 0.05 / maxf(0.01, c.size.y), 0.9 / maxf(0.1, c.size.z))
	lu._pon("greywood/hogar/cuerda_rollo", SALIDA + Vector3(0.62, 0.02, 0.1), 0.0, 0.0, _n["salida"])
	_n["timbre"] = lu._pon("zarek/objetos/s_latas", Vector3(2.55, 8.0, -6.9), 0.5, 0.0, self)
	# el cerrojo, por dentro de la puerta
	var d: Dictionary = juego.puertas.por_id(PUERTA)
	var ce := Node3D.new()
	add_child(ce)
	_n["cerrojo"] = ce
	if not d.is_empty():
		var c: Vector3 = juego.puertas.centro(d)
		ce.global_position = Vector3(c.x + float(d["muro"]) * 0.5 + 0.03, Y + 1.15, c.z)
		var tb := lu._pon("zarek/kit/tabla_vieja", ce.global_position, 0.0, 0.0, ce, false, juego.material("madera"))
		if tb:
			var cb := GwPuertas._caja(tb)
			tb.rotation = Vector3(0, PI / 2, 0)
			tb.scale = Vector3.ONE * ((float(d["w"]) + 0.35) / maxf(0.1, cb.size.x))
	_ver()
	_ui()

func _ver() -> void:
	for k in ["cama", "luz", "salida", "timbre"]:
		if _n.get(k):
			(_n[k] as Node3D).visible = bool(hecho.get(k, false))
	(_n["cerrojo"] as Node3D).visible = echado
	_lampara.visible = bool(hecho.get("luz", false))
	if hecho.get("salida", false):
		_abre_hueco()

func dentro() -> bool:
	var p: Vector3 = juego.player.global_position
	return p.y > Y - 0.5 and p.x > 3.0 and p.x < 13.0 and p.z > -9.0 and p.z < -2.0

func descubrir() -> void:
	if sabido:
		return
	sabido = true
	partida.guardar()

# ================================================================================================== lo que se toca
func puntos() -> Array:
	var r := []
	if not dentro() or abierto:
		return r
	r.append({"k": "refugio", "id": "banco", "p": BANCO + Vector3(0, 0.95, -0.1), "r": 2.2, "peso": 0.8, "txt": "BANCO DE TRABAJO"})
	r.append({"k": "refugio", "id": "banco", "p": ARCON + Vector3(0, 0.6, -0.1), "r": 2.1, "peso": 0.9, "txt": "ABRIR EL ARCÓN"})
	if hecho.get("cama", false):
		r.append({"k": "refugio", "id": "dormir", "p": CAMA + Vector3(-0.2, 0.4, 0), "r": 2.2, "peso": 0.9, "txt": "DORMIR"})
	if hecho.get("salida", false):
		r.append({"k": "refugio", "id": "salida", "p": SALIDA + Vector3(0, 0.15, 0), "r": 2.2, "peso": 0.9, "txt": "BAJAR POR LA TRAMPILLA"})
	var d: Dictionary = juego.puertas.por_id(PUERTA)
	if hecho.get("cerrojo", false) and not d["abierta"]:
		if echado:
			r.append({"k": "refugio", "id": "descorrer", "p": juego.puertas.centro(d) + Vector3(0.3, 0, 0), "r": 2.1, "peso": 0.3, "txt": "DESCORRER EL CERROJO"})
		elif not d.has("bloqueo"):
			r.append({"k": "refugio", "id": "echar", "p": juego.puertas.centro(d) + Vector3(0.3, 0.45, 0), "r": 2.1, "peso": 0.62, "txt": "ECHAR EL CERROJO"})
	return r

func usar(o: Dictionary) -> void:
	match String(o["id"]):
		"banco":
			abrir()
		"dormir":
			dormir()
		"salida":
			_baja()
		"echar":
			var d: Dictionary = juego.puertas.por_id(PUERTA)
			echado = true
			d["bloqueo"] = {"n": _n["cerrojo"], "cs": null, "vida": 10 if hecho.get("luz", false) else 8, "sala": SALA, "hacia": Vector3(1, 0, 0), "m": "cerrojo", "cd": Vector3.ZERO}
			_ver()
			ZarekSonido.en(juego, "tablon", o["p"], -2.0, 14.0, 1.2)
		"descorrer":
			soltar_cerrojo()
			ZarekSonido.en(juego, "tablon", o["p"], -6.0, 12.0, 1.4)

## Por la trampilla al dormitorio de abajo: la tapa se levanta, la cuerda, y cae sola al soltarla.
func _baja() -> void:
	var a := SALIDA
	var q := Vector3(SALIDA.x, ABAJO.y, SALIDA.z)
	ZarekSonido.en(juego, "tablon", a, -4.0, 14.0, 0.8)
	if _tapa:
		create_tween().tween_property(_tapa, "rotation:z", 1.75, 0.8).set_trans(Tween.TRANS_SINE)
	var yaw := PI / 2
	var l := [
		{"p": a + Vector3(-0.75, 0, 0), "yaw": -yaw, "pitch": -0.9, "ojo": 1.3, "t": 0.9, "suave": true},
		{"p": a + Vector3(0, -0.7, 0), "yaw": -yaw, "pitch": -0.7, "ojo": 1.0, "t": 1.2, "suave": true, "fin": "gw_cuerda"},
		{"p": q + Vector3(0, 0.5, 0), "yaw": 0.3, "pitch": -0.5, "ojo": 1.3, "t": 2.4, "son": "gw_cuerda", "cada": 0.7, "vol": -6.0},
		{"p": q, "yaw": 0.0, "pitch": 0.0, "ojo": 1.62, "t": 0.4, "suave": true, "fin": "impacto_mueble"}]
	partida.relato.paso.recorre(l, func():
		if _tapa:
			create_tween().tween_property(_tapa, "rotation:z", 0.0, 0.5).set_trans(Tween.TRANS_QUAD)
		if juego.damian:
			juego.damian.oir(ABAJO, 5.0))
var _tapa: Node3D
var _cortada := false

## El agujero de la trampilla, en el suelo de arriba y en el techo del dormitorio.
func _abre_hueco() -> void:
	if _cortada:
		return
	_cortada = true
	for k in ["casa", "muebles"]:
		var c: Node = juego.get_node_or_null(k)
		if c == null:
			continue
		for mi in c.find_children("*", "MeshInstance3D", true, false):
			GwMundo.corta(mi, AABB(SALIDA + Vector3(-0.4, -0.75, -0.4), Vector3(0.8, 0.77, 0.8)))

func soltar_cerrojo() -> void:
	var d: Dictionary = juego.puertas.por_id(PUERTA)
	if d.has("bloqueo") and String(d["bloqueo"]["m"]) == "cerrojo":
		d.erase("bloqueo")
	echado = false
	_ver()

## Lo han encontrado: todo por el suelo. Lo del arcón sigue ahí; lo demás se puede volver a arreglar.
func destrozar() -> void:
	soltar_cerrojo()
	hecho = {}
	sospecha = 0.0
	roto_del_todo = true
	_ver()
	var c: Vector3 = Vector3(8.0, Y + 0.8, -5.0)
	for i in 5:
		get_tree().create_timer(i * 0.8, false).timeout.connect(func(): ZarekSonido.en(juego, ["golpe_madera", "gw_loza", "impacto_mueble", "impacto_metal", "golpe_madera"][i], c, 8.0, 40.0, 0.85))
var roto_del_todo := false

## Lo han tirado a golpes: hay que volver a ponerlo (bloqueos.gd avisa).
func roto() -> void:
	echado = false
	hecho["cerrojo"] = false
	_ver()

func dormir() -> void:
	var dm: GwDamian = juego.damian
	if dm and dm.visible and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.ROMPE, GwDamian.S.GOLPE] or _asaltando:
		juego.aviso("Ahora no.")
		return
	if _t_dormir > 0.0:
		juego.aviso("No tengo sueño. Tengo miedo.")
		return
	_t_dormir = 260.0
	var pl: AetherPlayerFP = juego.player
	pl.pies_quietos = true
	pl.frozen = true
	var ne: ColorRect = partida._negro
	ZarekSonido.en(juego, "impacto_tela", CAMA, -6.0, 8.0)
	var tw := create_tween()
	tw.tween_property(ne, "color:a", 1.0, 1.6)
	tw.tween_interval(1.2)
	tw.tween_callback(func():
		partida.salud = 100.0
		partida.sangrando = false
		sospecha += 22.0
		if juego.terror:
			juego.terror.miedo = 0.0
		var malo := sospecha >= 100.0
		if malo:
			ZarekSonido.en(juego, "golpes", juego.puertas.centro(juego.puertas.por_id(PUERTA)), 6.0, 30.0, 0.8)
		juego.aviso("Te despiertan tres golpes en la puerta." if malo else ["Duermes sin soñar. Fuera sigue siendo de noche.", "Sueñas que ponen la mesa. Te despiertas antes de sentarte.", "Te despiertas con la sensación de que alguien te ha arropado."][asaltos % 3 if asaltos > 0 else int(partida.tiempo) % 3]))
	tw.tween_property(ne, "color:a", 0.0, 1.8)
	tw.tween_callback(func():
		pl.pies_quietos = false
		pl.frozen = false
		partida.guardar())

# ================================================================================================== el banco
func _ui() -> void:
	_capa = CanvasLayer.new()
	_capa.layer = 68      # por encima del objetivo y de los avisos
	add_child(_capa)
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	_raiz.visible = false
	_capa.add_child(_raiz)

func abrir() -> void:
	if abierto:
		return
	abierto = true
	descubrir()
	juego.player.pies_quietos = true
	juego.player.frozen = true
	juego.touch.visible = false
	_raiz.visible = true
	_pintar()

func cerrar() -> void:
	if not abierto:
		return
	abierto = false
	_raiz.visible = false
	juego.touch.visible = true
	juego.player.frozen = false
	if not partida.preso:
		juego.player.pies_quietos = false
	juego.historia._t_cerrada = Time.get_ticks_msec()

func tengo(k: String) -> int:
	return int(partida.trampas.llevo[k] if k in ["cepo", "latas"] else partida.inventos.llevo[k]) + int(arcon.get(k, 0))

func _puede(coste: Dictionary) -> bool:
	return coste.keys().all(func(k): return tengo(k) >= int(coste[k]))

## Primero lo del arcón, luego lo del bolsillo.
func _gasta(coste: Dictionary) -> void:
	for k in coste:
		for i in int(coste[k]):
			if int(arcon.get(k, 0)) > 0:
				arcon[k] = int(arcon[k]) - 1
			elif k in ["cepo", "latas"]:
				partida.trampas.llevo[k] -= 1
			else:
				partida.inventos.llevo[k] -= 1

func arreglar(k: String) -> void:
	if hecho.get(k, false) or not _puede(MEJORAS[k][1]):
		return
	_gasta(MEJORAS[k][1])
	hecho[k] = true
	_ver()
	_ruido("impacto_madera")
	juego.aviso(String(MEJORAS[k][2]))
	partida.guardar()

func fabricar(k: String) -> void:
	if not _puede(RECETAS[k][1]):
		return
	_gasta(RECETAS[k][1])
	match k:
		"vendas":
			partida.vendas += 3
		"cepo", "latas":
			if int(partida.trampas.llevo[k]) < 2:
				partida.trampas.llevo[k] += 1
			else:
				arcon[k] = int(arcon.get(k, 0)) + 1
		_:
			if int(partida.inventos.llevo[k]) < partida.inventos.tope(k):
				partida.inventos.llevo[k] += 1
			else:
				arcon[k] = int(arcon.get(k, 0)) + 1
	if k == "coctel":
		partida.consejo("coctel", "Con Damian delante sale el botón LANZAR FUEGO. A ella tampoco le gusta la luz.")
	elif k == "senuelo":
		partida.consejo("senuelo", "Un muñeco con tu ropa. Mira al suelo para ponerlo. De noche y de lejos, eres tú.")
	_ruido("impacto_metal")
	partida.guardar()

func _ruido(s: String) -> void:
	ZarekSonido.en(juego, s, BANCO + Vector3(0, 1, 0), -4.0, 16.0, randf_range(0.85, 1.1))
	sospecha += 3.0
	if juego.damian:
		juego.damian.oir(BANCO, 6.0)

func guardar(k: String) -> void:
	var t: Dictionary = partida.trampas.llevo if k in ["cepo", "latas"] else partida.inventos.llevo
	if int(t[k]) > 0:
		t[k] -= 1
		arcon[k] = int(arcon.get(k, 0)) + 1

func sacar(k: String) -> void:
	var t: Dictionary = partida.trampas.llevo if k in ["cepo", "latas"] else partida.inventos.llevo
	var mx: int = 2 if k in ["cepo", "latas"] else partida.inventos.tope(k)
	if int(arcon.get(k, 0)) > 0 and int(t[k]) < mx:
		t[k] += 1
		arcon[k] = int(arcon[k]) - 1

func _nombre(k: String) -> String:
	return {"cepo": "cepo", "latas": "latas"}.get(k, "") if k in ["cepo", "latas"] else String(GwInventos.PIEZAS[k]["n"])

func _coste(c: Dictionary) -> String:
	return " + ".join(PackedStringArray(c.keys().map(func(k): return ("%d " % int(c[k]) if int(c[k]) > 1 else "") + _nombre(String(k)))))

func _pintar() -> void:
	for c in _raiz.get_children():
		c.queue_free()
	var di: GwDiario = partida.diario
	var f := ColorRect.new()
	f.set_anchors_preset(Control.PRESET_FULL_RECT)
	f.color = Color(0, 0, 0, 0.55)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(f)
	var papel := TextureRect.new()
	papel.texture = GwArte.tex("cuaderno")
	papel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	papel.set_anchors_preset(Control.PRESET_FULL_RECT)
	papel.offset_left = 50
	papel.offset_right = -50
	papel.offset_top = 72
	papel.offset_bottom = -18
	papel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(papel)
	var x := di._pest("CERRAR", false)
	x.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	x.offset_left = -190
	x.offset_right = -50
	x.offset_top = 12
	x.offset_bottom = 66
	x.pressed.connect(cerrar)
	_raiz.add_child(x)
	var ti := Label.new()
	ti.text = "Tu refugio"
	ti.position = Vector2(56, 10)
	ti.add_theme_font_size_override("font_size", 40)
	ti.add_theme_color_override("font_color", Color(0.82, 0.77, 0.66))
	_raiz.add_child(ti)
	var so := Label.new()
	so.text = frase_sospecha()
	so.position = Vector2(300, 24)
	so.add_theme_font_override("font", GwArte.mano())
	so.add_theme_font_size_override("font_size", 30)
	so.add_theme_color_override("font_color", Color(0.75, 0.35, 0.28) if sospecha > 55.0 else Color(0.62, 0.57, 0.48))
	_raiz.add_child(so)
	var cols := HBoxContainer.new()
	cols.set_anchors_preset(Control.PRESET_FULL_RECT)
	cols.offset_left = 74
	cols.offset_right = -24
	cols.offset_top = 16
	cols.offset_bottom = -12
	cols.add_theme_constant_override("separation", 26)
	papel.add_child(cols)
	var v := []
	for i in 3:
		var sc := ScrollContainer.new()
		sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.size_flags_stretch_ratio = [1.15, 0.95, 1.0][i]
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		cols.add_child(sc)
		var b := VBoxContainer.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_constant_override("separation", 7)
		sc.add_child(b)
		v.append(b)
	var pardo := GwArte.TINTA_ROJA
	di._txt(v[0], "Arreglar", 17, pardo)
	for k in MEJORAS:
		var m: Array = MEJORAS[k]
		if hecho.get(k, false):
			di._txt(v[0], "✓ %s. %s" % [m[0], m[2]], 14, Color(0.2, 0.32, 0.16))
			continue
		_opcion(v[0], String(m[0]), _coste(m[1]), _puede(m[1]), func(): arreglar(k))
	di._txt(v[1], "Fabricar", 17, pardo)
	for k in RECETAS:
		_opcion(v[1], String(RECETAS[k][0]), _coste(RECETAS[k][1]), _puede(RECETAS[k][1]), func(): fabricar(k))
	di._txt(v[2], "Arcón", 17, pardo)
	var algo := false
	for k in ["cepo", "latas"] + GwInventos.PIEZAS.keys():
		var t: Dictionary = partida.trampas.llevo if k in ["cepo", "latas"] else partida.inventos.llevo
		if int(t[k]) == 0 and int(arcon.get(k, 0)) == 0:
			continue
		algo = true
		var fi := HBoxContainer.new()
		v[2].add_child(fi)
		var l: Label = di._txt(fi, "%s\nencima %d · aquí %d" % [_nombre(k).left(1).to_upper() + _nombre(k).substr(1), int(t[k]), int(arcon.get(k, 0))], 13)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for q in [["DEJAR", func(): guardar(k), int(t[k]) > 0], ["COGER", func(): sacar(k), int(arcon.get(k, 0)) > 0]]:
			var b := di._pest(q[0], false, 15)
			b.custom_minimum_size = Vector2(84, 50)
			b.disabled = not q[2]
			b.modulate.a = 1.0 if q[2] else 0.35
			var fu: Callable = q[1]
			b.pressed.connect(func(): fu.call(); _pintar())
			fi.add_child(b)
	if not algo:
		di._txt(v[2], "Vacío. Lo que dejes aquí no se pierde.", 15)

func _opcion(v: Control, nombre: String, coste: String, puede: bool, que: Callable) -> void:
	var di: GwDiario = partida.diario
	var b := di._pest("%s\n%s" % [nombre, coste], puede, 24)
	b.add_theme_font_override("font", GwArte.mano())
	b.add_theme_constant_override("line_spacing", -4)
	b.custom_minimum_size = Vector2(0, 62)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = not puede
	if not puede:       # se lee igual, pero no parece un botón: dice qué falta
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0, 0, 0, 0)
		st.border_color = Color(0.2, 0.13, 0.08, 0.28)
		st.border_width_bottom = 1
		st.set_content_margin_all(8)
		b.add_theme_stylebox_override("disabled", st)
	b.add_theme_color_override("font_disabled_color", Color(0.3, 0.22, 0.15))
	b.pressed.connect(func(): que.call(); _pintar())
	v.add_child(b)

func frase_sospecha() -> String:
	if sospecha < 25.0:
		return "Aquí no te busca."
	if sospecha < 55.0:
		return "Ha estado olfateando por esta planta."
	if sospecha < 85.0:
		return "Sabe que hay alguien aquí arriba."
	return "Va a subir."

# ================================================================================================== cada fotograma
func tick(delta: float) -> void:
	_t += delta
	_t_dormir = maxf(0.0, _t_dormir - delta)
	_t_timbre = maxf(0.0, _t_timbre - delta)
	if hecho.get("luz", false):
		_lampara.light_energy = 2.2 + sin(_t * 9.0) * 0.08 + sin(_t * 23.0) * 0.05
	var dm: GwDamian = juego.damian
	var den := dentro()
	if abierto and (partida.preso or not den or dm and dm.visible and dm.global_position.distance_to(juego.player.global_position) < 3.5):
		cerrar()
	if den and roto_del_todo:
		roto_del_todo = false
		juego.aviso("Lo ha encontrado. Está todo destrozado. El arcón, por lo menos, no lo ha abierto.")
	if den and not sabido:
		descubrir()
		juego.aviso("Rayas en la pared, un jergón, un banco. Alguien aguantó aquí. Yo también podría.")
	if dm == null:
		return
	# la campanilla de la escalera
	if hecho.get("timbre", false) and dm.visible and dm.planta == "2" and _estaba != "2" and _estaba != "" and _t_timbre <= 0.0:
		_t_timbre = 25.0
		for i in 3:
			get_tree().create_timer(0.14 * i, false).timeout.connect(func(): ZarekSonido.en(juego, "tintineo", Vector3(2.5, 8.2, -6.9), 6.0, 60.0, 0.9 + 0.1 * i))
		juego.aviso("La campanilla. Ha subido.")
	_estaba = dm.planta if dm.visible else ""
	# lo que sabe
	if den:
		var pl: AetherPlayerFP = juego.player
		var cerca: bool = dm.visible and dm.planta == "2"
		sospecha += delta * ((0.35 if cerca else 0.06) + (1.2 if pl.running else 0.0) * (1.0 if cerca else 0.35) + (0.5 if partida.sangrando else 0.0))
		if dm.estado == GwDamian.S.PERSIGUE and cerca:
			sospecha += delta * 6.0
		if hecho.get("luz", false):
			if juego.terror:
				juego.terror.miedo = maxf(0.0, juego.terror.miedo - delta * 5.0)
			if juego.madre and juego.madre.suelta and int(_t * 2.0) != int((_t - delta) * 2.0):
				juego.madre.calmar(maxf(6.0, float(juego.madre.t_proxima)))
	else:
		sospecha = maxf(0.0, sospecha - delta * 0.045)
	sospecha = minf(sospecha, 110.0)
	_asalto_tick(delta, dm, den)

var _viene_a_escuchar := false
func _asalto_tick(delta: float, dm: GwDamian, den: bool) -> void:
	if _viene_a_escuchar and dm.planta == "2" and dm.global_position.distance_to(Vector3(2.2, Y, -5.5)) < 1.6:
		_viene_a_escuchar = false
		ZarekSonido.en(juego, "damian_olfatea", dm.global_position + Vector3(0, 1.7, 0), 4.0, 16.0)
		if den:
			juego.aviso("Se ha parado al otro lado de la puerta.")
	var d: Dictionary = juego.puertas.por_id(PUERTA)
	if _asaltando:
		_t_asalto += delta
		var fuera: bool = dm.estado in [GwDamian.S.DORMIDO, GwDamian.S.RETIRA] or partida.preso
		if fuera or _t_asalto > 75.0 or not den and _t_asalto > 14.0 and dm.estado in [GwDamian.S.VUELVE, GwDamian.S.PATRULLA]:
			_asaltando = false
			dm.furia = false
			sospecha = 20.0
			if not partida.preso:
				juego.aviso("Se va. Ahora ya sabe dónde es. Tardará en volver a estar seguro.")
			partida.guardar()
		elif dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE] and den:
			dm.atraer(Vector3(8.0, Y + 0.05, -5.0))
		return
	if not den:
		_t_escucha = 25.0
		return
	# sospecha a medias: se para al otro lado y escucha
	_t_escucha -= delta
	if sospecha > 40.0 and sospecha < 100.0 and _t_escucha <= 0.0 and not d["abierta"]:
		_t_escucha = randf_range(50.0, 90.0)
		if dm.estado in [GwDamian.S.PATRULLA, GwDamian.S.VUELVE]:
			_viene_a_escuchar = true
			dm.llamar(Vector3(2.2, Y + 0.05, -5.5))
		return
	if sospecha >= 100.0 and not dm.estado in [GwDamian.S.FUERA, GwDamian.S.CIEGO, GwDamian.S.PERSIGUE]:
		_asaltando = true
		asaltos += 1
		_t_asalto = 0.0
		cerrar()
		juego.aviso("Pasos en la escalera. Esta vez no se paran.")
		if juego.evan:
			juego.evan.asustar(1.0)
		dm._t_descanso = 0.0
		dm.furia = true
		dm.atraer(Vector3(8.0, Y + 0.05, -5.0))

func estado() -> Dictionary:
	return {"hecho": hecho.duplicate(), "arcon": arcon.duplicate(), "sabido": sabido, "sospecha": sospecha, "asaltos": asaltos}

func aplicar(s: Dictionary) -> void:
	soltar_cerrojo()
	hecho = s.get("hecho", {})
	arcon = s.get("arcon", {})
	sabido = bool(s.get("sabido", false))
	sospecha = float(s.get("sospecha", 0.0))
	asaltos = int(s.get("asaltos", 0))
	_ver()
