extends CanvasLayer
class_name GwGesto
## Las cosas que se hacen con el dedo: la vista se acerca y el dedo hace el gesto de verdad (tirar, frotar, dar vueltas,
## aguantar quieto, golpear). Lo que avanza depende de cuánto se mueve; el ruido, de lo deprisa. El juego no se para.
## El control está aparte: `mover(v)` (dedo, ratón o palanca), `golpe()` y `apoya` (dedo puesto).
##
## abrir({tipo, ojo, mira, meta, al, fin, …}):
##   tipo: "tira" (hacia `dir`, en pantalla) · "frota" (en cualquier sentido) · "gira" (en redondo) · "quieto" (dedo
##         puesto sin moverlo, `meta` segundos) · "golpes" (`meta` toques) · "ganzua" (`meta` dientes: se mueve a los
##         lados hasta donde más vibra y suena, y ahí se aguanta; `ang`: Callable(-1..1) mueve la horquilla)
##   meta: alturas de pantalla que hay que recorrer (o segundos, o toques) · al: Callable(k 0..1) cada fotograma
##   fin: Callable() al acabar · deja: Callable() si se suelta a medias · vuelve: cuánto retrocede por segundo al soltar
##   "arrastra" (`piezas`: [{n, a, [mal: [Vector3…]]}] cada una a su sitio; `radio`, en metros; `lejos`: en vez de a un sitio, apartarla
##         tantos metros) · "equilibrio" (`meta` segundos de camino; `th` -1..1 es cuánto se vence; `cae`: Callable) · "aguja"
##         (dar vueltas baja la presión `val`; hay que dejarla `meta` segundos entre `zona`.x e y; `sube`, `da`, `revienta`) ·
##         "traza" (`puntos`: el dedo pasa por ellos en orden; `duele`: Callable si se sale)
##   "tablero" (un acertijo de pensar: `piezas`: [{n, txt, de: dónde descansa, [cara: Vector3 hacia dónde mira]}] que van a `sitios`:
##         [{p, [txt], [yaw]}], cualquiera en cualquiera; `en`: en qué sitio empieza cada una (-1 = sin poner); un toque la acerca a los ojos y dice
##         lo que tiene; `palancas`: [{n, r, al: Callable}] se tocan; con LISTO (tecla R) se comprueba: `bien`: Callable(en) → bool, `mal`: Callable(en))
##   "corta" (`cortes`: [Vector3…], lo que hay que cortar; `util`: la herramienta, que va detrás del dedo con la boca por delante; `boca`: Callable(0..1),
##         cuánto cierra; `cortado`: Callable(i); `roza`: Callable si se mueve a lo loco): se lleva la boca hasta la marca y se deja el dedo puesto)
##   maxv / brusco: por encima de esa velocidad se llama a `brusco` y se pierde `pierde` · minv: por debajo no cuenta ·
##   resiste: Callable(k) → lo que algo tira en contra por segundo
##   Todo se hace igual con el dedo, con el ratón (dejando pulsado) o con el teclado (WASD o flechas; E = dejar puesto).
##   snd / cada: sonido y cada cuánto recorrido · oye: metros a los que se oye a toda prisa (0 = nada) · txt: qué hacer

## La mano que lo hace: [postura, desplazamiento respecto a `mira` (derecha, arriba, hacia los ojos), metros que recorre, lo que lleva]
const MANO := {
	"corta": ["m_afila", Vector3.ZERO, 0.0, "", Vector3.ZERO],
	"cepo": ["m_palma", Vector3(0.02, 0.05, 0.02), 0.0], "hilo": ["m_pinza", Vector3(0.01, 0.0, 0.02), 0.0], "trepar": ["m_puno", Vector3(0.05, 0.12, 0.04), 0.24],
	"abrir_cepo": ["m_palma", Vector3(0.06, 0.12, 0.02), 0.12], "lazo": ["m_puno", Vector3(0.08, -0.05, -0.5), 0.22], "red": ["m_puno", Vector3(0.08, -0.02, -0.5), 0.12],
	"tablas": ["m_palma", Vector3(0.08, 0.14, 0.05), 0.2], "borne": ["m_pinza", Vector3(0.0, 0.0, 0.02), 0.028], "llenar": ["m_puno", Vector3(0.05, 0.12, 0.12), 0.0, "bidon"],
	"arranque": ["m_tira", Vector3(0.04, 0.1, 0.12), 0.26], "tapar": ["m_pinza", Vector3(0.12, 0.2, 0.05), 0.24], "volver": ["m_palma", Vector3(-0.1, 0.0, 0.05), 0.2],
	"ganzua": ["m_pinza", Vector3(0.012, -0.012, 0.05), 0.012], "atar": ["m_tira", Vector3(0.0, 0.0, 0.05), 0.1], "mano": ["m_palma", Vector3(0.05, 0.03, 0.05), 0.0],
	"apartar": ["m_tira", Vector3(0.08, -0.1, 0.1), 0.2], "empapar": ["m_puno", Vector3(0.06, 0.15, 0.2), 0.12, "botella"], "hog1": ["m_pinza", Vector3(0.02, 0.02, 0.05), 0.14, "cerilla"],
	"hog2": [],
	"empalma": ["m_hilos", Vector3(0.0, 0.0, 0.0), 0.0, "", Vector3(-0.09, -0.05, 0.02)], "mapa": ["m_palma", Vector3(0.0, 0.0, 0.0), 0.0], "tablero": ["m_pinza", Vector3(0.0, 0.0, 0.0), 0.0, "", Vector3.INF], "afila": ["m_afila", Vector3(0.12, 0.05, 0.02), 0.09, "", Vector3(-0.07, 0.03, 0.02)],
	"gotas": ["m_puno", Vector3(0.05, 0.12, 0.08), 0.03], "bisagra": ["m_palma", Vector3(0.0, 0.0, 0.0), 0.1], "pesca": ["m_pinza", Vector3(0.0, 0.0, 0.0), 0.03], "cava": ["m_cava", Vector3(0.1, 0.05, 0.02), 0.13, "", Vector3(-0.1, 0.05, 0.02)],
	"dial": ["m_pinza", Vector3(0.0, 0.0, 0.0), 0.01], "tronco": ["m_equil", Vector3.ZERO, 0.0, "", Vector3.ZERO], "palo": ["sujeta", Vector3(0.14, 0.0, 0.03), 0.0, "", Vector3(-0.14, 0.0, 0.03)],
	"rueda": ["sujeta", Vector3(0.24, 0.0, 0.04), 0.0, "", Vector3(-0.24, 0.0, 0.04)], "envuelve": ["m_pinza", Vector3(0.0, 0.0, 0.0), 0.05], "iza": ["m_iza", Vector3.ZERO, 0.0, "", Vector3.ZERO],
	"lente": ["m_palma", Vector3(0.0, 0.0, 0.0), 0.03], "bombilla": ["m_pinza", Vector3(0.0, 0.0, 0.0), 0.0], "capo": ["sujeta", Vector3(0.11, 0.02, 0.05), 0.16, "", Vector3(-0.11, 0.02, 0.05)],
	"bujia": ["m_pinza", Vector3(0.0, 0.0, 0.04), 0.02], "cepilla": ["m_hilos", Vector3(0.03, 0.02, 0.03), 0.03, "", Vector3(-0.09, -0.03, 0.03)], "tirador": ["m_tira", Vector3.ZERO, 0.0], "cuerda": ["m_puno", Vector3.ZERO, 0.1], "dientes": ["m_cava", Vector3.ZERO, 0.0, "", Vector3.ZERO], "empuja": ["m_empuja2", Vector3.ZERO, 0.0, "", Vector3.ZERO], "valvula": ["m_puno", Vector3(0.0, 0.0, 0.04), 0.07],
	"cables": ["m_pinza", Vector3(0.0, 0.0, 0.0), 0.0], "cose": ["m_cose", Vector3(0.0, 0.0, 0.0), 0.0, "", Vector3.INF], "cuerdas": ["m_puno", Vector3(0.05, 0.06, 0.06), 0.09], "morse": ["m_pinza", Vector3(0.0, 0.0, 0.0), 0.0], "bombea": ["sujeta", Vector3(0.1, 0.0, 0.0), 0.0, "", Vector3(-0.1, 0.0, 0.0)], "disco": ["m_pinza", Vector3(0.0, 0.0, 0.0), 0.03], "lazada": ["m_hilos", Vector3(0.06, 0.0, 0.03), 0.05, "", Vector3(-0.06, 0.0, 0.03)],
	"machaca": ["m_puno", Vector3.ZERO, 0.0], "cepillo": ["m_puno", Vector3.ZERO, 0.0], "enrolla": ["m_hilos", Vector3.ZERO, 0.0, "", Vector3.ZERO],
	"canto": ["sujeta", Vector3.ZERO, 0.0, "", Vector3.ZERO], "parpados": ["m_palma", Vector3.ZERO, 0.0], "barre": ["m_palma", Vector3(0.0, 0.02, 0.05), 0.16], "tapa_nora": ["m_hilos", Vector3(0.22, 0.05, 0.05), 0.12, "", Vector3(-0.22, 0.05, 0.05)], "hebra": ["m_pinza", Vector3(0.0, 0.0, 0.0), 0.0], "sopla": [], "piedras": ["m_empuja2", Vector3(0.13, 0.0, 0.16), 0.0, "", Vector3(-0.13, 0.0, 0.16)]}

const TINTA := Color(0.9, 0.86, 0.76)
var juego: Node3D
var partida: GwPartida
var abierto := false
var k := 0.0
var apoya := false
var v := 0.0                   # velocidad del gesto, alturas de pantalla por segundo
var _g := {}
## MIRAR ATRÁS sin soltar lo que se tiene entre manos (acción «atras», dejándola puesta): 0 = a lo suyo, 1 = vuelto. Mientras, no se avanza.
var atr := 0.0
var atr_ya := false            # se ha vuelto al menos una vez en este gesto
var lado_atras := 1.0          # por qué hombro
var mira_arriba := 0.0         # acoso.gd: lo que hay que ver está en el techo
var traba := 0.0               # segundos en los que no se puede avanzar (algo tira, algo empuja)
var no_gira := 0.0             # segundos en los que aún no se puede volver
var foco := Vector3.INF         # lo que hay a su espalda: hacia ahí vuelve la cabeza (si no, media vuelta sin más)
var _ayaw := 0.0
var _bate := 0.0
var _pide := Vector2.ZERO
var _t := 0.0
var _hecho := 0.0
var _snd := 0.0
var _t_oye := 0.0
var _cam: Camera3D
var _de: Transform3D
var _ang := INF
var _pos := Vector2.ZERO
var _dedo: Control
var _lbl: Label
var _pulso := 0.0
var _usos := {}

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	layer = 58
	_dedo = Control.new()
	_dedo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dedo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dedo.draw.connect(_dibuja)
	add_child(_dedo)
	_lbl = Label.new()
	_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_lbl.offset_left = -300
	_lbl.offset_right = 300
	_lbl.offset_top = -76
	_lbl.offset_bottom = -44
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.add_theme_font_size_override("font_size", 23)
	_lbl.add_theme_color_override("font_color", TINTA)
	_lbl.add_theme_constant_override("outline_size", 5)
	_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	add_child(_lbl)
	_pie = _lbl.duplicate()
	_pie.offset_top = -42
	_pie.offset_bottom = -16
	_pie.add_theme_font_size_override("font_size", 17)
	_pie.add_theme_color_override("font_color", Color(TINTA, 0.75))
	add_child(_pie)
	visible = false

## Teléfono o PC: solo cambia con qué se hace.
static func tactil() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.get_environment("GW_TACTIL") != ""
const PIE := {"tira": "Ratón: mantén pulsado y arrastra · Teclado: mantén la flecha", "frota": "Ratón: mantén pulsado y muévelo de un lado a otro · Teclado: A y D", "gira": "Ratón: mantén pulsado y da vueltas · Teclado: D",
	"quieto": "Ratón: mantén pulsado, sin moverlo · Teclado: mantén E", "golpes": "Ratón: haz clic · Teclado: E", "ganzua": "Ratón: mantén pulsado y muévelo a los lados · Teclado: A y D, y suelta", "busca": "Ratón: mantén pulsado y muévelo a los lados · Teclado: A y D, y suelta",
	"arrastra": "Ratón: agárrala y llévala · Teclado: WASD para mover, E para agarrar", "equilibrio": "Ratón: muévelo al lado contrario · Teclado: A y D", "aguja": "Ratón: mantén pulsado y da vueltas · Teclado: D", "traza": "Ratón: mantén pulsado y sigue los puntos · Teclado: WASD con E pulsada",
	"tablero": "Ratón: un clic, mirarla de cerca; arrastra, moverla · Teclado: WASD y E · R: listo",
	"fija": "Ratón: mantén pulsado y da vueltas · Teclado: A y D", "corta": "Ratón: lleva la boca a la marca y mantén pulsado · Teclado: WASD y mantén E",
	"ritmo": "Ratón o tecla E: toque corto = punto, dejar pulsado = raya", "vaiven": "Ratón: mantén pulsado y muévelo arriba y abajo · Teclado: W y S"}
var _pie: Label
var th := 0.0                  # equilibrio: cuánto se vence (-1..1)
var _vth := 0.0
var val := 0.0                 # aguja: la presión (0..1)
var _cur := Vector2.ZERO       # el dedo, o el cursor propio en PC
var _raton := false            # el ratón manda en `_cur`
var _pz := -1                  # pieza agarrada
var _pz_s := Vector2.ZERO       # dónde está la pieza respecto al dedo, en pantalla
var _i := 0                    # punto de «traza»
var _t_mal := 0.0
var _bruta := 0.0
var _tecla_e := false
var _t_cur := 0.0

func abrir(g: Dictionary) -> void:
	if abierto:
		return
	_g = g
	_gz = {}
	_rt = {}
	disco = float(g.get("desde", 0.0))
	_fj = 0.0
	_vv = 0.0
	_vl = 1.0
	abierto = true
	if juego.touch:              # la cámara, el flash, las vendas… estorbarían (y con uno encima, la palanca de debajo no se podía tocar)
		juego.touch.solo = ["usar", "atras", "pausa", "linterna"] if String(g["tipo"]) != "tablero" else ["usar", "atras", "pausa"]
	_aparta(g.get("ojo", Vector3.INF), g.get("mira", Vector3.INF), float(g.get("despeja", 0.0)))
	visible = true
	k = clampf(float(g.get("k", 0.0)), 0.0, 1.0)
	_hecho = k * float(g["meta"])
	_t = 0.0
	v = 0.0
	_pide = Vector2.ZERO
	_ang = INF
	_snd = 0.0
	apoya = false
	_lbl.text = String(g.get("txt", ""))
	_lbl.add_theme_font_size_override("font_size", int(23.0 * float(partida.ajustes.v.get("letra", 1.0)) if partida.ajustes else 23))
	_pie.text = "" if tactil() else String(g.get("pie", PIE.get(String(g["tipo"]), ""))) + (" · Q: mirar atrás" if puede_atras() else "") + " · Clic derecho: dejarlo"
	_cur = get_viewport().get_visible_rect().size * 0.5
	_pos = _cur
	_raton = false
	_pz = -1
	_i = 0
	th = 0.0
	_vth = 0.0
	_t_mal = 0.0
	val = float(g.get("val", 0.0))
	_tecla_e = false
	for q in g.get("piezas", []):
		q["o"] = (q["n"] as Node3D).global_position
		q["puesta"] = bool(q.get("puesta", false))
	if String(g["tipo"]) == "corta":
		_co_abre()
	if String(g["tipo"]) == "tablero":
		_tb_abre()
	elif _listo:
		_listo.visible = false
	var pl: AetherPlayerFP = juego.player
	pl.frozen = true
	pl.velocity = Vector3.ZERO
	suelta_mando(juego)
	_cam = Camera3D.new()
	_cam.fov = pl.camera.fov
	_cam.keep_aspect = pl.camera.keep_aspect
	_cam.near = 0.03
	_cam.far = pl.camera.far
	_cam.cull_mask = pl.camera.cull_mask
	_cam.environment = pl.camera.environment
	juego.add_child(_cam)
	var sigue := Engine.get_process_frames() - _uf <= 3      # un gesto detrás de otro: ni la vista ni las manos vuelven a empezar
	_de = _uc if sigue else pl.camera.global_transform
	_cam.global_transform = _de
	if juego.evan and juego.evan.mano:
		juego.evan.mano.seguido = sigue
	_cam.current = true
	_ma = Vector2.ZERO
	_as = [[], []]
	_toca = [Vector3.INF, Vector3.INF]
	_incl = Vector3.ZERO
	_gm = 0.0
	_gv = false
	if juego.evan and juego.evan.mano:
		juego.evan.mano.ev.ajuste.tuerce.clear()
	_mano = MANO.get(String(g.get("id", "")), [])
	if juego.evan and juego.evan.mano and not g.get("manos", false):
		if _mano.is_empty():
			juego.evan.mano.raiz.visible = false
		else:
			juego.evan.mano.al_gesto(_cam, _mano[0], _mano[3] if _mano.size() > 3 else "", _mano.size() > 4)
	apoyada = juego.flash != null and juego.flash.visible and (_mano.size() > 4 or not _mano.is_empty() and String(_mano[0]) in DOS or g.has("manos_en"))
	if juego.evan and juego.evan.mano:
		var mo: Array = MODO.get(String(_mano[0]) if not _mano.is_empty() else "", ["", ""]) if not String(g.get("id", "")) in VIEJOS or g.has("asas") else ["", ""]
		if g.has("modo"):
			mo = g["modo"]
		juego.evan.mano.ev.ajuste.modo = {"Right": mo[0], "Left": mo[1]}
		juego.evan.mano.ev.delante = g.get("delante", false)
		juego.evan.mano.ev.ajuste.desde = g.get("codo_de", {})
		juego.evan.mano.ev.ajuste.rueda = g.get("rueda", {})
		juego.evan.mano.ev.ajuste.codo = 0.0 if String(g.get("id", "")) in VIEJOS else 0.95
	_letras(false)
	_llama("al", k)
	atr = 0.0
	atr_ya = false
	traba = 0.0
	no_gira = 0.0
	foco = Vector3.INF
	_ayaw = 0.0
	if partida.relato.mis:
		partida.relato.mis.etapa += 1

func puede_atras() -> bool:
	return abierto and no_gira <= 0.0 and not _g.has("camara") and not _g.get("fijo", false)
func vuelto() -> bool:
	return abierto and atr > 0.62
## Un golpe en la vista (la cámara del gesto no es la del jugador: su temblor no le llega).
func sacude(f: float) -> void:
	_bate = maxf(_bate, f)
	juego.player.shake(f)

## La cabeza vuelta por encima del hombro: los ojos suben a su altura y la vista da media vuelta.
func _girada(t: Transform3D) -> Transform3D:
	var e := smoothstep(0.0, 1.0, atr)
	var f := -t.basis.z
	var yaw := atan2(-f.x, -f.z)
	var ej := juego.player.camera.global_position as Vector3
	var gi := lado_atras * 2.72
	var ca := -0.05
	if foco != Vector3.INF:
		var w := (foco - ej).normalized()
		var d := wrapf(atan2(-w.x, -w.z) - yaw, -PI, PI)
		if absf(d) > 1.1:
			gi = d
			ca = clampf(asin(clampf(w.y, -1.0, 1.0)), -0.4, 0.4)
	return Transform3D(Basis.from_euler(Vector3(lerpf(asin(clampf(f.y, -1.0, 1.0)), ca + mira_arriba, e), yaw + (gi + _ayaw) * e, -0.09 * signf(gi) * sin(e * PI))), t.origin.lerp(ej, e))

## Mientras hace algo con las manos sobran el nombre de lo que tiene delante y los consejos.
func _letras(si: bool) -> void:
	for l in [juego.lbl_usar, juego.lbl_sala, partida._lbl_guia]:
		if l:
			l.visible = si

## Con las dos manos ocupadas, la linterna está apoyada a un lado y apunta a lo que hace.
var apoyada := false
## Por dónde toca cada mano en cada postura.
const MODO := {"m_puno": ["puno", ""], "m_tira": ["puno", ""], "sujeta": ["puno", "puno"], "m_pinza": ["pinza", ""], "m_hilos": ["pinza", "pinza"], "m_afila": ["puno", ""], "m_cose": ["pinza", "palma"], "m_palma": ["palma", ""], "m_empuja2": ["palma", "palma"], "m_cava": ["palma", "palma"]}
const DOS := ["m_hilos", "m_afila", "m_cava", "m_equil", "m_iza", "m_empuja2", "m_cose", "sujeta"]
## Los gestos de antes de las misiones: sus brazos ya estaban colocados.
const VIEJOS := ["cepo", "hilo", "trepar", "abrir_cepo", "lazo", "red", "tablas", "borne", "llenar", "arranque", "tapar", "volver", "ganzua", "atar", "mano", "apartar", "empapar", "hog1", "hog2"]
func luz_apoyada() -> Transform3D:
	var m: Vector3 = _g["mira"]
	var b := _cam.global_basis
	var o := _cam.global_position - b.x * 0.34 + b.y * 0.2 + b.z * 0.1
	if _g.has("camara") or o.distance_to(m) > 3.0:
		m = _cam.global_position - b.z * 1.6 - b.y * 0.2
	return Transform3D(Basis(), o).looking_at(m, Vector3.UP if absf((m - o).normalized().y) < 0.97 else b.y)

## El joystick que estuviera apretado se suelta (si no, al volver Evan seguiría andando solo).
static func suelta_mando(j: Node3D) -> void:
	var to: AetherTouchFP = j.touch
	if to:
		to._move_id = -1
		to._look_id = -1
		if to._base:
			to._base.visible = false
			to._dot.visible = false
	j.player.move_override = Vector2.ZERO
	j.player.run_override = false

## Lo que quedaría pegado a los ojos (una botella en la mesa donde se agacha a trabajar): no se ve mientras tanto.
var _apartado: Array = []
func _aparta(ojo: Variant, mira: Variant, despeja := 0.0) -> void:
	if not ojo is Vector3 or ojo == Vector3.INF or not mira is Vector3 or juego.orden == null:
		return
	var l := []             # por donde se mira, y por donde pasan los brazos
	var a: Vector3 = (ojo as Vector3) - (mira as Vector3)
	var x := a.cross(Vector3.UP).normalized() * 0.16
	if a.length() < 1.2:
		for t in [0.16, 0.3, 0.5, 0.7]:
			l.append((mira as Vector3) + a * t)
		var h := Vector3(a.x, 0, a.z)
		for t in [0.35, 0.6, 0.85]:
			for s in [-1.0, 1.0]:
				l.append((mira as Vector3) + h * t + x * s + Vector3(0, 0.1, 0))
	for q in (juego.orden as GwOrden).cosas:
		var n: Variant = q["nodo"]
		if n == null or not is_instance_valid(n) or not n is Node3D or not (n as Node3D).visible:
			continue
		var m: AABB = q["m"]
		if m.size.length() < 0.6 and (despeja > 0.0 and m.grow(despeja).has_point(mira) or not m.grow(0.03).has_point(mira)) and (despeja > 0.0 and m.grow(despeja).has_point(mira) or m.grow(0.3).has_point(ojo) or l.any(func(p): return m.grow(0.07).has_point(p))):
			(n as Node3D).visible = false
			_apartado.append(n)
	# lo que hay por coger (el aceite, una botella): se pone después y no está en esa lista
	if partida.inventos:
		for q in partida.inventos.cosas + partida.inventos.dibujos:
			var n: Variant = q.get("nodo")
			if n == null or not is_instance_valid(n) or not (n as Node3D).visible or (n as Node3D).global_position.distance_squared_to(mira) > 2.0:
				continue
			var m := GwPuertas._caja(n)
			if m.grow(0.12 + despeja).has_point(mira) or m.grow(0.2).has_point(ojo) or l.any(func(p): return m.grow(0.1).has_point(p)):
				(n as Node3D).visible = false
				_apartado.append(n)
	# y lo suelto con física (una botella)
	var w := juego.get_world_3d().direct_space_state
	var qs := PhysicsShapeQueryParameters3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.14 if despeja > 0.0 else 0.08
	qs.shape = sp
	qs.collision_mask = 8
	l.append(ojo)
	if despeja > 0.0:
		l.append(mira)
	for p in l:
		qs.transform = Transform3D(Basis(), p)
		for r in w.intersect_shape(qs, 8):
			var b: Variant = r["collider"]
			if b is RigidBody3D and (b as Node3D).visible and (despeja > 0.0 or (b as Node3D).global_position.distance_to(mira) > 0.12):
				(b as Node3D).visible = false
				_apartado.append(b)

func _llama(que: String, arg: Variant = null) -> void:
	var c: Variant = _g.get(que)
	if c is Callable and (c as Callable).is_valid():
		if arg == null:
			(c as Callable).call()
		else:
			(c as Callable).call(arg)

func cerrar(acaba := false) -> void:
	if not abierto:
		return
	for n in _apartado:
		if is_instance_valid(n):
			(n as Node3D).visible = true
	_apartado.clear()
	abierto = false
	if juego.touch:
		juego.touch.solo = []
	visible = false
	apoyada = false
	_letras(true)
	if juego.evan and juego.evan.mano:
		juego.evan.mano.ev.ajuste.codo = 0.0
	var pl: AetherPlayerFP = juego.player
	pl.frozen = false
	if juego.evan and juego.evan.mano:
		juego.evan.mano.fin_gesto()
	pl.camera.current = true
	if _cam:
		_uc = _cam.global_transform
		_uf = Engine.get_process_frames()
		_cam.queue_free()
		_cam = null
	if juego.evan and juego.evan.mano:
		juego.evan.mano.raiz.visible = true
	if acaba:
		var id := String(_g.get("id", _g["tipo"]))
		_usos[id] = int(_usos.get(id, 0)) + 1
		_llama("fin")
	else:
		_llama("deja")

## La luz de trabajo: lo que rebota de la linterna en lo que tiene delante. A oscuras, sin ella, las manos eran bultos negros y no se entendía
## qué había que hacer. Con la lámpara de la sala dada no hace falta y se apaga.
var _tr: OmniLight3D
func _alumbra(delta: float) -> void:
	if _tr == null:
		_tr = OmniLight3D.new()
		_tr.omni_range = 1.9
		_tr.omni_attenuation = 0.9
		_tr.light_color = Color(1.0, 0.92, 0.8)
		_tr.light_specular = 0.12
		_tr.shadow_enabled = false
		_tr.light_energy = 0.0
		juego.add_child(_tr)
	var q := 0.0
	if abierto and _cam and atr < 0.3 and not _g.has("camara"):
		var m: Vector3 = _g["mira"]
		var b := _cam.global_basis
		_tr.global_position = _cam.global_position.lerp(m, 0.35) + b.y * 0.22 - b.x * 0.16
		var hay := 1.0
		if juego.interior and juego._dentro:
			hay = 1.0 - 0.75 * smoothstep(0.2, 1.5, float(juego.interior.luz_en(m + Vector3(0, 0.25, 0))))
		q = 0.34 * float(_g.get("luz", 1.0)) * hay * (1.0 if juego.flash == null or juego.flash.visible or apoyada else 0.45)
	_tr.light_energy = move_toward(_tr.light_energy, q, delta * 1.2)
	_tr.visible = _tr.light_energy > 0.004

## La mano sigue al dedo: tira y vuelve a por más, frota, da la vuelta o se queda puesta.
var _mano := []
var _ma := Vector2.ZERO
func _mano_va(delta: float, tipo: String) -> void:
	if _mano.is_empty():
		return
	var l: float = _mano[2]
	match tipo:
		"gira":
			if _ang != INF:
				_ma = _ma.lerp(Vector2.from_angle(_ang) * l, minf(1.0, delta * 14.0))
		"ganzua", "busca":
			_ma = Vector2(float(_gz.get("a", 0.0)) * l, 0.0)
		_:
			_ma = (_ma + _pide * 0.55).limit_length(l)
			if not apoya and _pide == Vector2.ZERO:
				_ma = _ma.lerp(Vector2.ZERO, minf(1.0, delta * 7.0))
	var b := _cam.global_basis
	if tipo == "tablero":
		_tb_manos(delta, b)
		return
	var o: Vector3 = _mano[1]
	var p: Vector3 = _g["mira"]
	if _g.has("camara"):                 # sin nada delante que tocar: respecto a los ojos
		p = _cam.global_position
	if _g.has("mano_en"):
		p = (_g["mano_en"] as Callable).call()
	if tipo in ["arrastra", "tablero"] and _pz >= 0:
		p = (_g["piezas"][_pz]["n"] as Node3D).global_position
	elif tipo in ["arrastra", "tablero"] or tipo == "traza" and (apoya or not _g.has("mano_en")):
		p = _en_plano(p)
	if String(_g.get("id", "")) in ["bombilla", "bujia", "disco", "borne"] and tipo in ["gira", "fija"]:
		var gi := (_hecho - _gh) * TAU * float(_g.get("sentido", 1.0)) if tipo == "gira" else (disco - _gh) * TAU
		_gh = _hecho if tipo == "gira" else disco
		var ej: Vector3 = (_g["gira_en"] as Callable).call() if _g.has("gira_en") else Vector3.UP
		juego.evan.mano.tuerce("Right", ej, -_muneca(delta, gi if absf(gi) < 1.0 else 0.0))
	var izq := Vector3.INF
	var seg := float((_g["seg"] as Callable).call()) if _g.has("seg") else -1.0
	if _g.has("asas"):                     # dónde agarra cada mano y por dónde va el mango: [[punto, eje], [punto, eje]]; cambia de sitio sin saltos
		var q: Array = (_g["asas"] as Callable).call()
		for i in 2:
			var a: Array = q[i] if i < q.size() and q[i] != null else []
			if a.is_empty():
				_as[i] = []
				continue
			var e: Vector3 = a[1] if a.size() > 1 else Vector3.ZERO
			if (_as[i] as Array).is_empty():
				_as[i] = [a[0], e, 0.0]
				continue
			var w: Array = _as[i]
			var lej: float = (w[0] as Vector3).distance_to(a[0])
			if lej > 0.09 and float(w[2]) <= 0.0:      # suelta y vuelve a agarrar más allá
				w[2] = 0.22
			w[2] = maxf(0.0, float(w[2]) - delta)
			var s := 1.0 - exp(-delta * (13.0 if float(w[2]) > 0.0 else 60.0))
			w[0] = (w[0] as Vector3).lerp(a[0], s)
			if (w[1] as Vector3).dot(e) < 0.0:
				e = -e
			w[1] = (w[1] as Vector3).lerp(e, s).normalized() if (w[1] as Vector3).length() > 0.5 and e.length() > 0.5 else e
		var no := [Vector3.INF, Vector3.ZERO]
		var d1: Array = no if (_as[0] as Array).is_empty() else _as[0]
		var d2: Array = no if (_as[1] as Array).is_empty() else _as[1]
		var alza := _cam.global_basis.z * 0.035
		_toca = [d1[0], d2[0]] if not String(_g.get("id", "")) in VIEJOS else _toca
		juego.evan.mano.gesto_en(d1[0] + (alza if d1.size() > 2 and float(d1[2]) > 0.0 else Vector3.ZERO), delta, d2[0] + (alza if d2.size() > 2 and float(d2[2]) > 0.0 else Vector3.ZERO), seg, d1[1], d2[1])
		return
	if _g.has("util"):                     # lo que lleva en la mano manda: {n: la herramienta, ase: por dónde se coge, eje: el mango (en sus ejes)}
		var u1 := _asa(_g["util"])
		var u2 := _asa(_g["util_i"]) if _g.has("util_i") else [izq, Vector3.ZERO]
		juego.evan.mano.gesto_en(u1[0], delta, u2[0], seg, u1[1], u2[1])
		return
	if _g.has("manos_en"):                 # las dos manos, adonde diga la misión
		var q: Array = (_g["manos_en"] as Callable).call()
		juego.evan.mano.gesto_en(q[0] if q[0] != null else Vector3.INF, delta, q[1] if q.size() > 1 and q[1] != null else Vector3.INF, seg)
		return
	if _mano.size() > 4 and (_mano[4] as Vector3) != Vector3.INF:
		var u: Vector3 = _mano[4]
		var m := _ma if tipo != "frota" or _g.get("juntas", true) else -_ma
		izq = p + b.x * (u.x + m.x) + b.y * (u.y - m.y) + b.z * u.z
	var pd := p + b.x * (o.x + _ma.x) + b.y * (o.y - _ma.y) + b.z * (o.z - _pulso * 0.04)
	if tipo in ["arrastra", "tablero"] and _pz >= 0:                    # donde se coge cada pieza (en sus ejes)
		var q1: Dictionary = _g["piezas"][_pz]
		if q1.has("toca"):
			pd = (q1["n"] as Node3D).to_global(q1["toca"])
	if not String(_g.get("id", "")) in VIEJOS:
		_toca = [pd, izq]
	var ca: Vector3 = _g.get("cara", Vector3.ZERO)         # la palma, plana contra esa cara (si no se dice: el suelo o lo que se tenga delante)
	if ca == Vector3.ZERO and not String(_g.get("id", "")) in VIEJOS and String(MODO.get(String(_mano[0]), ["", ""])[0]) == "palma":
		ca = Vector3.UP if b.z.y > 0.45 else (b.z + Vector3.UP * 0.2).normalized()
	juego.evan.mano.gesto_en(pd, delta, izq, seg, ca, ca)

var _as := [[], []]
var _toca := [Vector3.INF, Vector3.INF]
var _incl := Vector3.ZERO
var _uc := Transform3D()
var _uf := -99
## Enroscar y girar pomos: la muñeca da un tercio de vuelta con la pieza, suelta, vuelve y sigue. Devuelve cuánto va girada.
var _gm := 0.0
var _gv := false
func _muneca(delta: float, giro: float) -> float:
	if _gv:
		_gm = move_toward(_gm, 0.55 * -signf(_gs), delta * 5.5)
		if absf(_gm - 0.55 * -signf(_gs)) < 0.02:
			_gv = false
	elif absf(giro) > 0.0001:
		_gs = giro
		_gm += clampf(giro, -delta * 3.2, delta * 3.2)
		if absf(_gm) > 0.75:
			_gv = true
	return _gm
var _gs := 1.0
var _gh := 0.0

func _asa(u: Dictionary) -> Array:
	var n: Node3D = u["n"]
	if not is_instance_valid(n):
		return [Vector3.INF, Vector3.ZERO]
	return [n.to_global(u.get("ase", Vector3.ZERO)), (n.global_basis * (u["eje"] as Vector3)).normalized() if u.has("eje") else Vector3.ZERO]

func mover(m: Vector2) -> void:
	_pide += m

func golpe() -> void:
	if not abierto or _g["tipo"] != "golpes" or _t < 0.35:
		return
	_hecho += 1.0
	_pulso = 1.0
	_ruido(1.0, true)

func _input(ev: InputEvent) -> void:
	if not abierto:
		return
	var alto := float(get_viewport().get_visible_rect().size.y)
	if ev is InputEventScreenDrag:
		var e := ev as InputEventScreenDrag
		_pos = e.position
		_cur = e.position
		mover(e.relative / alto)
		get_viewport().set_input_as_handled()
	elif ev is InputEventScreenTouch:
		var e := ev as InputEventScreenTouch
		if _boton(e.position):
			return
		_pon_apoyo(e.pressed, e.position)
		get_viewport().set_input_as_handled()
	elif ev is InputEventKey and (ev as InputEventKey).physical_keycode in [KEY_E, KEY_SPACE]:
		var e := ev as InputEventKey
		if not e.echo:
			_tecla_e = e.pressed
			_pon_apoyo(e.pressed, _cur)
		get_viewport().set_input_as_handled()
	elif not DisplayServer.is_touchscreen_available():
		var presa := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		if ev is InputEventMouseButton:
			var e := ev as InputEventMouseButton
			if e.button_index == MOUSE_BUTTON_LEFT:
				_raton = true
				_pon_apoyo(e.pressed, _cur if presa else e.position)
				get_viewport().set_input_as_handled()
			elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed and not _g.get("fijo", false):
				get_viewport().set_input_as_handled()
				cerrar()
		elif ev is InputEventMouseMotion:
			var e := ev as InputEventMouseMotion
			_raton = true
			_cur = (_cur + e.relative).clamp(Vector2.ZERO, get_viewport().get_visible_rect().size) if presa else e.position
			if apoya:
				_pos = _cur
				mover(e.relative / alto)
			get_viewport().set_input_as_handled()

func _pon_apoyo(si: bool, p: Vector2) -> void:
	apoya = si
	_pos = p
	_cur = p
	_ang = INF
	if si:
		golpe()
		if abierto and String(_g["tipo"]) == "tablero":
			_tb_toca(p)
			return
		_agarra()
	elif abierto and String(_g["tipo"]) == "tablero":
		_tb_suelta()
	else:
		_suelta_pieza()

# ================================================================================================== arrastrar piezas
## Lo que hay bajo el dedo, a la profundidad de `p`.
func _en_plano(p: Vector3, mas := Vector2.ZERO) -> Vector3:
	var n := -_cam.global_basis.z
	var o := _cam.project_ray_origin(_cur + mas)
	var d := _cam.project_ray_normal(_cur + mas)
	var q: float = d.dot(n)
	return o + d * ((p - o).dot(n) / q) if absf(q) > 0.01 else p

func _agarra() -> void:
	if not abierto or String(_g["tipo"]) != "arrastra" or _t < 0.4:
		return
	var alto := float(get_viewport().get_visible_rect().size.y)
	var bd := alto * float(_g.get("tino", 0.17))
	_pz = -1
	var l: Array = _g["piezas"]
	var quedan := 0
	for i in l.size():
		if l[i]["puesta"] or _cam.is_position_behind((l[i]["n"] as Node3D).global_position):
			continue
		quedan += 1
		if quedan > int(_g.get("orden", 99)):             # primero las de encima
			break
		var d := _cam.unproject_position((l[i]["n"] as Node3D).global_position).distance_to(_cur)
		if d < bd:
			bd = d
			_pz = i
	if _pz >= 0:
		_pz_s = _cam.unproject_position((l[_pz]["n"] as Node3D).global_position) - _cur
		partida.vibrar(22, 0.5)
		_llama("coge", _pz)

func _suelta_pieza() -> void:
	if _pz < 0:
		return
	var q: Dictionary = _g["piezas"][_pz]
	var i := _pz
	_pz = -1
	var n: Node3D = q["n"]
	if not abierto or q["puesta"]:
		return
	for m in q.get("mal", []):
		if n.global_position.distance_to(m) < float(_g.get("radio", 0.05)):
			n.global_position = q["o"]
			partida.vibrar(120, 1.0)
			_llama("mal", i)
			return
	if _g.has("lejos") or q.get("vuelve", _g.get("vuelven", false)):
		n.global_position = q["o"]

func _arrastra(delta: float) -> void:
	var l: Array = _g["piezas"]
	if _pz >= 0:
		var q: Dictionary = l[_pz]
		var n: Node3D = q["n"]
		# va a la profundidad de su sitio (si no, algo que está más lejos o más cerca nunca encajaría)
		var hasta := _en_plano(n.global_position if _g.has("lejos") else q["a"], _pz_s)
		var antes := n.global_position
		n.global_position = n.global_position.lerp(hasta, minf(1.0, delta * float(q.get("peso", 16.0))))
		if _g.has("mueve"):
			(_g["mueve"] as Callable).call(_pz, n)
		v = lerpf(v, antes.distance_to(n.global_position) / maxf(delta, 0.001), 0.3)
		var ya := false
		if _g.has("lejos"):
			ya = n.global_position.distance_to(q["o"]) > float(q.get("lejos", _g["lejos"]))
		else:
			ya = n.global_position.distance_to(q["a"]) < float(_g.get("radio", 0.05))
			if ya:
				n.global_position = q["a"]
		if ya:
			q["puesta"] = true
			var i := _pz
			_pz = -1
			_pulso = 1.0
			_ruido(1.0, true)
			_llama("puesta", i)
	_hecho = float(l.filter(func(x): return x["puesta"]).size())

# ================================================================================================== cortar con la herramienta en la mano
## La boca va detrás del dedo; cerca de lo que hay que cortar, se mete sola en su sitio. Con el dedo puesto, los mangos se cierran y… ¡clic!
var _co_p := Vector3.ZERO       # dónde está la boca
var _co_k := 0.0                # cuánto se ha cerrado (0..1)
var _co_i := -1                 # en cuál está metida
var _co_ya: Array = []          # los ya cortados
var _co_t := 0.0
var _co_v := 0.0
func _co_abre() -> void:
	_co_ya = []
	_co_i = -1
	_co_k = 0.0
	_co_t = 0.0
	_co_v = 0.0
	_co_p = _g["desde_p"] if _g.has("desde_p") else (_g["cortes"][0] as Vector3) + Vector3(0, -0.12, 0)

func _co_sig() -> int:          # el que toca enseñar: el más cercano a la boca de los que faltan
	var r := -1
	var bd := INF
	for i in (_g["cortes"] as Array).size():
		var d := (_g["cortes"][i] as Vector3).distance_to(_co_p)
		if not i in _co_ya and d < bd:
			bd = d
			r = i
	return r

func _corta(delta: float) -> void:
	_co_t = maxf(0.0, _co_t - delta)
	var l: Array = _g["cortes"]
	var antes := _co_p
	var alto := float(get_viewport().get_visible_rect().size.y)
	var s := _co_sig()
	if _co_t > 0.0:                      # acaba de cortar: los mangos se abren y la herramienta se aparta un poco
		_co_k = maxf(0.0, _co_k - delta * 4.0)
		_co_i = -1
	elif s >= 0 and (apoya or _raton or _con_teclas):
		var ce := _cam.unproject_position(l[s]).distance_to(_cur) < alto * (0.13 if _co_i != s else 0.2)
		var a: Vector3 = l[s] if ce else _en_plano(l[s])
		_co_p = _co_p.move_toward(_co_p.lerp(a, 1.0 - exp(-delta * 9.0)), delta * 1.6)
		_co_i = s if ce and _co_p.distance_to(l[s]) < 0.012 else -1
	if _co_i >= 0 and apoya:
		var ant := _co_k
		_co_k = minf(1.0, _co_k + delta / float(_g.get("cuesta", 0.7)))
		if ant < 0.45 and _co_k >= 0.45:      # muerde
			_ruido(0.25, true)
			partida.vibrar(24, 0.5)
		if _co_k >= 1.0:
			_co_ya.append(_co_i)
			_co_t = 0.38
			_pulso = 1.0
			partida.vibrar(70, 1.0)
			_llama("cortado", _co_i)
			_co_i = -1
	elif _co_t <= 0.0:
		_co_k = maxf(0.0, _co_k - delta * 3.0)
	_co_v = lerpf(_co_v, _co_p.distance_to(antes) / maxf(delta, 0.001), minf(1.0, delta * 8.0))
	v = _co_v
	if _co_v > float(_g.get("deprisa", 0.75)) and _t_mal <= 0.0:
		_t_mal = 1.6
		_llama("roza")
	_t_mal = maxf(0.0, _t_mal - delta)
	if _g.has("boca"):
		(_g["boca"] as Callable).call(_co_p, smoothstep(0.0, 1.0, _co_k), _co_t / 0.38)
	_hecho = float(_co_ya.size()) + (_co_k * 0.9 if _co_i >= 0 else 0.0)
	if _co_ya.size() >= l.size() and _co_t > 0.0:
		_hecho = float(l.size()) - 0.01      # que se vea caer el último antes de acabar

# ================================================================================================== el tablero: pensar
var en: Array = []             # en qué sitio está cada pieza (-1 = en ninguno)
var cerca := -1                # la que se ha llevado a los ojos
var _tb_p := Vector2.ZERO
var _tb_t := 0.0
var _tb_de := -1
var _tb_fin := -1.0
var _tb_n := 0                 # veces que ha dicho LISTO sin estarlo
var _listo: Button

func _tb_abre() -> void:
	var pz: Array = _g.get("piezas", [])
	en = (_g.get("en", []) as Array).duplicate()
	while en.size() < pz.size():
		en.append(-1)
	cerca = -1
	_tb_fin = -1.0
	_tb_n = 0
	for q in pz:
		if not q.has("de"):
			q["de"] = (q["n"] as Node3D).global_position
		q["b0"] = (q["n"] as Node3D).global_basis
	if _listo == null:
		_listo = Button.new()
		_listo.text = "LISTO"
		_listo.add_theme_font_size_override("font_size", 24)
		_listo.add_theme_font_override("font", GwArte.letra())
		_listo.focus_mode = Control.FOCUS_NONE
		_listo.mouse_filter = Control.MOUSE_FILTER_IGNORE        # lo mira _tb_toca: el dedo llega antes al gesto
		for e in ["normal", "hover", "pressed", "focus"]:
			_listo.add_theme_stylebox_override(e, GwArte.papelito("etiqueta", Vector2(18, 8), 0.9))
		for e in ["font_color", "font_hover_color", "font_pressed_color"]:
			_listo.add_theme_color_override(e, GwArte.TINTA_ROJA)
		_listo.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_listo.offset_left = -65
		_listo.offset_right = 65
		_listo.offset_top = 18
		_listo.offset_bottom = 74
		add_child(_listo)

func _tb_sitio(i: int) -> Vector3:
	if int(en[i]) < 0:
		return _g["piezas"][i]["de"]
	var q: Dictionary = _g["piezas"][i]
	return (_g["sitios"][int(en[i])]["p"] as Vector3) - (q.get("cuelga", Vector3.ZERO) as Vector3)

func _tb_completo() -> bool:
	return not _g.has("palancas") and not -1 in en

## Lo que hay bajo el dedo: ["pieza"|"sitio"|"palanca", cuál].
func _tb_que(p: Vector2) -> Array:
	var alto := float(get_viewport().get_visible_rect().size.y)
	var r := ["", -1]
	var bd := alto * float(_g.get("tino", 0.085))
	var pz: Array = _g.get("piezas", [])
	for i in pz.size():
		var d := _cam.unproject_position((pz[i]["n"] as Node3D).global_position + (pz[i].get("cen", Vector3.ZERO) as Vector3)).distance_to(p)
		if d < bd:
			bd = d
			r = ["pieza", i]
	if r[1] >= 0:
		return r
	var si: Array = _g.get("sitios", [])
	for i in si.size():
		var d := _cam.unproject_position(si[i]["p"]).distance_to(p)
		if d < bd * 1.15:
			bd = d
			r = ["sitio", i]
	var pa: Array = _g.get("palancas", [])
	for i in pa.size():
		var d := _cam.unproject_position(pa[i]["p"]).distance_to(p)
		if d < bd * 1.2:
			bd = d
			r = ["palanca", i]
	return r

func _tb_toca(p: Vector2) -> void:
	if _t < 0.4 or _tb_fin >= 0.0 or atr > 0.1:
		return
	if _listo and _listo.visible and _listo.get_global_rect().grow(10.0).has_point(p):
		_tb_listo()
		return
	if cerca >= 0:                       # la que está mirando vuelve a su sitio
		cerca = -1
		ZarekSonido.en(juego, "impacto_tela", _cam.global_position + Vector3(0, -0.3, 0), -22.0, 4.0, 1.5)
		return
	var q := _tb_que(p)
	_tb_p = p
	_tb_t = _t
	match String(q[0]):
		"pieza":
			_pz = int(q[1])
			_tb_de = int(en[_pz])
			_pz_s = _cam.unproject_position((_g["piezas"][_pz]["n"] as Node3D).global_position) - p
			partida.vibrar(22, 0.5)
		"sitio":
			var t := String(_g["sitios"][int(q[1])].get("txt", ""))
			if t != "":
				juego.aviso(t)
		"palanca":
			partida.vibrar(40, 0.7)
			_pulso = 0.6
			_tb_pa = _g["palancas"][int(q[1])]["p"]
			_tb_tp = 0.28
			(_g["palancas"][int(q[1])]["al"] as Callable).call()
			if (_g["bien"] as Callable).call(en):
				_tb_fin = 0.9

func _tb_suelta() -> void:
	if _pz < 0:
		return
	var i := _pz
	_pz = -1
	var q: Dictionary = _g["piezas"][i]
	# un toque sin moverla: mirarla de cerca
	if _cur.distance_to(_tb_p) < 14.0 and _t - _tb_t < 0.45:
		if q.get("acerca", true):
			cerca = i
		if String(q.get("txt", "")) != "":
			juego.aviso(q["txt"])
		_llama("mira_pieza", i)
		return
	# al sitio más cercano; si hay otra, se cambian
	var alto := float(get_viewport().get_visible_rect().size.y)
	var m := _cam.unproject_position((q["n"] as Node3D).global_position)
	var bd := alto * float(_g.get("radio_s", 0.15))
	var s := -1
	var si: Array = _g["sitios"]
	for k_ in si.size():
		var d := _cam.unproject_position(si[k_]["p"]).distance_to(m)
		if d < bd:
			bd = d
			s = k_
	if s >= 0:
		var otra := en.find(s)
		if otra >= 0 and otra != i:
			en[otra] = _tb_de
		en[i] = s
		partida.vibrar(36, 0.7)
		_ruido(0.3, true)
	else:
		en[i] = -1
	_llama("cambia")

func _tb_listo() -> void:
	if not _tb_completo() or _tb_fin >= 0.0:
		return
	cerca = -1
	if (_g["bien"] as Callable).call(en):
		_tb_fin = 0.9
		partida.vibrar(110, 0.8)
		return
	_tb_n += 1
	partida.vibrar(70, 0.9)
	_ruido(0.8, true)
	_llama("mal", en)

func _tablero(delta: float) -> void:
	_listo.visible = _tb_completo() and _tb_fin < 0.0 and cerca < 0 and atr <= 0.1
	if Input.is_physical_key_pressed(KEY_R) or Input.is_physical_key_pressed(KEY_ENTER):
		if _listo.visible and not _tecla_r:
			_tb_listo()
		_tecla_r = true
	else:
		_tecla_r = false
	var pz: Array = _g.get("piezas", [])
	var b := _cam.global_basis
	for i in pz.size():
		var n: Node3D = pz[i]["n"]
		var a := _tb_sitio(i)
		var ba: Basis = pz[i]["b0"]
		var s := 9.0
		if int(en[i]) >= 0 and _g["sitios"][int(en[i])].has("yaw"):
			ba = Basis(Vector3.UP, float(_g["sitios"][int(en[i])]["yaw"])) * (pz[i].get("bl", Basis()) as Basis).scaled(n.scale)
		if i == cerca:
			var esc := n.scale
			var li: float = pz[i].get("lejos", 0.3)
			a = _cam.global_position - b.z * li - b * (pz[i].get("cl", Vector3.ZERO) as Vector3) + b.y * 0.015
			ba = (b * (pz[i].get("cara", Basis()) as Basis)).scaled_local(esc) if esc != Vector3.ONE else b * (pz[i].get("cara", Basis()) as Basis)
		elif i == _pz:
			a = _en_plano(a, _pz_s) + (_g.get("alza", Vector3(0, 0.03, 0)) as Vector3)
			s = 18.0
		var k_ := 1.0 - exp(-delta * s)
		n.global_position = n.global_position.lerp(a, k_)
		var e := n.scale
		n.global_basis = Basis(n.global_basis.get_rotation_quaternion().slerp(ba.get_rotation_quaternion(), k_)).scaled_local(e)
	if _tb_fin >= 0.0:
		_tb_fin -= delta
		if _tb_fin < 0.0:
			_hecho = float(_g["meta"])
			_listo.visible = false
var _tecla_r := false

## Mientras piensa, las manos están abajo, fuera de la vista: el tablero se ve entero. La derecha sube a coger lo que toca (o la palanca), lo lleva,
## lo acerca a los ojos y vuelve a bajar. La linterna, apoyada a un lado.
var _tb_m := Vector3.INF
var _tb_pa := Vector3.INF
var _tb_tp := 0.0
func _tb_manos(delta: float, b: Basis) -> void:
	var c := _cam.global_position
	var abajo := c + b.x * 0.3 - b.y * 0.62 - b.z * 0.12
	var a := abajo
	var i := _pz if _pz >= 0 else cerca
	_tb_tp = maxf(0.0, _tb_tp - delta)
	if i >= 0:
		var q: Dictionary = _g["piezas"][i]
		var n: Node3D = q["n"]
		a = n.to_global(q["toca"]) if q.has("toca") and i == _pz else n.global_position + (q.get("cen", Vector3.ZERO) as Vector3) * 0.5 - b.y * float(q.get("baja", 0.02))
	elif _tb_tp > 0.0:
		a = _tb_pa - b.y * 0.014      # por debajo: que se siga viendo lo que ha tocado
	if _tb_m == Vector3.INF or _t < 0.05:
		_tb_m = abajo - c
	# la mano se guarda respecto a los ojos, para que no se quede atrás cuando la vista se acomoda
	_tb_m = _tb_m.lerp(a - c, 1.0 - exp(-delta * (16.0 if a != abajo else 7.0)))
	_toca = [Vector3.INF, Vector3.INF]
	juego.evan.mano.gesto_en(c + _tb_m, delta, c - b.x * 0.34 - b.y * 0.66 - b.z * 0.05)

# ================================================================================================== equilibrio, aguja y trazo
func _equilibrio(delta: float) -> void:
	var w := float(get_viewport().get_visible_rect().size.x)
	var u := Input.get_axis("left", "right") if InputMap.has_action("left") else 0.0
	if absf(u) < 0.2:
		u = Input.get_axis("ui_left", "ui_right")
	if absf(u) < 0.2:
		u = clampf((_cur.x / w - 0.5) * 3.2, -1.0, 1.0) if apoya or _raton else 0.0
	var dif := float(_g.get("dif", 1.0))
	var viento := (sin(_t * 0.9) + sin(_t * 1.73 + 1.0) * 0.8 + sin(_t * 0.37 + 2.0) * 0.7) * 0.42 * dif
	_vth += (th * 1.5 * dif + viento + u * 2.5) * delta
	_vth *= exp(-delta * 1.1)
	th += _vth * delta
	if _t < 1.2:                                  # el primer paso, sin sustos
		th *= 0.96
	var anda := smoothstep(0.6, 1.2, _t) * clampf(1.15 - absf(th) * 1.1, 0.12, 1.0)
	_hecho = minf(_hecho + delta * anda, float(_g["meta"]))
	if absf(th) > 0.62 and _t_oye <= 0.0:
		_t_oye = 0.5
		partida.vibrar(40, 0.5 + absf(th) * 0.4)
		if _g.has("snd"):
			ZarekSonido.en(juego, String(_g["snd"]), _cam.global_position + Vector3(0, -1.4, 0), -6.0, 14.0, randf_range(0.8, 1.1))
	if absf(th) >= 1.0:
		var c: Variant = _g.get("cae")
		cerrar()
		if c is Callable:
			(c as Callable).call()

func _aguja(delta: float, vuelta: float) -> void:
	var z: Vector2 = _g.get("zona", Vector2(0.3, 0.5))
	val = clampf(val + (float(_g.get("sube", 0.07)) + sin(_t * 2.3) * 0.02) * delta - vuelta * float(_g.get("da", 0.22)), 0.0, 1.08)
	_llama("aguja", val)
	if val > z.x and val < z.y:
		_hecho += delta
		if _t_oye <= 0.0:
			_t_oye = 0.35
			partida.vibrar(14, 0.35)
	else:
		_hecho = maxf(0.0, _hecho - delta * 0.5)
	if val > 1.0:
		_t_mal += delta
		if _t_mal > 1.6:
			_t_mal = 0.0
			val = 0.72
			partida.vibrar(200, 1.0)
			_llama("revienta")
	else:
		_t_mal = maxf(0.0, _t_mal - delta)

func _traza(delta: float) -> void:
	var l: Array = _g["puntos"]
	if _i >= l.size():
		_hecho = float(_g["meta"])
		return
	var alto := float(get_viewport().get_visible_rect().size.y)
	var q := _cam.unproject_position(l[_i])
	_t_mal = maxf(0.0, _t_mal - delta)
	if not apoya:
		return
	if _cur.distance_to(q) < alto * float(_g.get("tino", 0.045)):
		_i += 1
		_pulso = 1.0
		_llama("punto", _i - 1)
		partida.vibrar(26, 0.6)
	elif _i > 0 and _t_mal <= 0.0:
		var a := _cam.unproject_position(l[_i - 1])
		var c := Geometry2D.get_closest_point_to_segment(_cur, a, q)
		if c.distance_to(_cur) > alto * float(_g.get("sale", 0.12)):
			_t_mal = 1.2
			_llama("duele")
	_hecho = float(_i) / l.size() * float(_g["meta"])

## Los botones de la derecha (SOLTAR) siguen siendo botones.
func _boton(p: Vector2) -> bool:
	return juego.touch != null and juego.touch._on_button(p)

func tick(delta: float) -> void:
	if _tr or abierto:
		_alumbra(delta)
	if not abierto:
		return
	_t += delta
	var dm: GwDamian = juego.damian
	if partida.preso or partida.matando or dm.estado == GwDamian.S.GOLPE or Input.is_action_just_pressed("usar") and _t > 0.5 and not _tecla_e and not _g.get("fijo", false):
		cerrar()
		return
	var tipo := String(_g["tipo"])
	var gira_c := puede_atras() and _t > 0.45 and Input.is_action_pressed("atras")
	if gira_c and atr <= 0.0:
		_ayaw = 0.0
		ZarekSonido.en(juego, "impacto_tela", _cam.global_position + Vector3(0, -0.3, 0), -20.0, 4.0, 1.4)
	atr = move_toward(atr, 1.0 if gira_c else 0.0, delta * (2.7 if gira_c else 3.6))
	atr_ya = atr_ya or atr > 0.62
	traba = maxf(0.0, traba - delta)
	no_gira = maxf(0.0, no_gira - delta)
	_bate = maxf(0.0, _bate - delta * 2.2)
	var para := atr > 0.1 or traba > 0.0
	if para:
		if atr > 0.1:
			_ayaw = clampf(_ayaw - _pide.x * 1.5, -0.95, 0.95)      # vuelto, el dedo mueve la vista
			_suelta_pieza()
			if _g.has("resiste"):                                   # lo que tira en contra sigue tirando, a medias
				_hecho = maxf(0.0, _hecho - maxf(0.0, float((_g["resiste"] as Callable).call(k))) * delta * 0.3)
		_pide = Vector2.ZERO
		_ang = INF
		tipo = "para"
	var j := Vector2.ZERO if para else Vector2(Input.get_axis("ui_left", "ui_right"), Input.get_axis("ui_up", "ui_down"))
	if j.length() < 0.25 and InputMap.has_action("left"):
		j = Vector2(Input.get_axis("left", "right"), Input.get_axis("up", "down"))
	if j.length() > 0.25:
		_con_teclas = true
		mover(j * delta * 0.9)
		if tipo in ["ritmo", "fija"]:
			pass
		elif tipo in ["arrastra", "traza", "tablero", "corta"]:       # las teclas mueven el cursor; E agarra
			var vs := get_viewport().get_visible_rect().size
			_t_cur = minf(_t_cur + delta, 0.6)      # un toque la mueve un pelo; mantenida, corre
			_cur = (_cur + j * delta * vs.y * lerpf(0.1, 0.62, _t_cur / 0.6)).clamp(Vector2.ZERO, vs)
		else:
			apoya = true
	elif _con_teclas:
		_con_teclas = false
		_t_cur = 0.0
		if not tipo in ["arrastra", "traza", "tablero", "corta"] and not _tecla_e:
			apoya = false
	var d := 0.0
	match tipo:
		"tira":
			var dir: Vector2 = (_g.get("dir", Vector2.RIGHT) as Vector2).normalized()
			d = _pide.dot(dir)
			if not _g.get("atras", false):
				d = maxf(0.0, d)
		"frota":
			d = _pide.length()
		"gira":
			d = _vuelta(j)
		"aguja":
			_aguja(delta, minf(_vuelta(j), delta * 1.4))
		"arrastra":
			_arrastra(delta)
		"tablero":
			_tablero(delta)
		"corta":
			_corta(delta)
		"equilibrio":
			_equilibrio(delta)
		"traza":
			_traza(delta)
		"busca":
			_busca(delta)
		"ritmo":
			_ritmo(delta)
		"vaiven":
			d = _vaiven(delta)
		"fija":
			_fija(delta)
		"quieto":
			var firme := apoya and _pide.length() < delta * 0.5
			d = delta if firme else -delta * 2.0
			if apoya and not firme and _pide.length() > delta * 1.1:
				_llama("tiembla")
		"ganzua":
			_ganzua(delta)
	_pide = Vector2.ZERO
	if not abierto:
		return
	var tope := float(_g.get("tope", 1.6)) * delta
	if tipo in ["tira", "frota", "gira"]:
		d = clampf(d, -tope, tope)
		var ve := absf(d) / maxf(delta, 0.0001)
		_bruta = ve
		_t_mal = maxf(0.0, _t_mal - delta)
		if _g.has("minv") and v < float(_g["minv"]):
			d *= 0.15
		if _g.has("maxv") and v > float(_g["maxv"]) and ve > float(_g["maxv"]) * 0.8:
			d *= 0.2
			if _t_mal <= 0.0:
				_t_mal = 0.9
				_hecho = maxf(0.0, _hecho - float(_g.get("pierde", 0.0)))
				partida.vibrar(70, 0.9)
				_llama("brusco")
		if _g.has("resiste"):
			d -= float((_g["resiste"] as Callable).call(k)) * delta
	_hecho = clampf(_hecho + d, 0.0, float(_g["meta"]))
	if tipo == "aguja" and _hecho >= float(_g["meta"]) - 0.001:
		_hecho = float(_g["meta"])
	if not tipo in ["arrastra", "tablero"]:
		v = lerpf(v, _bruta if tipo in ["tira", "frota", "gira"] else absf(d) / maxf(delta, 0.0001), minf(1.0, delta * 10.0))
	if not apoya and float(_g.get("vuelve", 0.0)) > 0.0:
		_hecho = maxf(0.0, _hecho - float(_g["vuelve"]) * delta)
	k = _hecho / float(_g["meta"])
	_pulso = maxf(0.0, _pulso - delta * 4.0)
	_llama("al", k)
	_mano_va(delta, String(_g["tipo"]))                 # después de mover la herramienta: la mano va con ella
	# ruido: cada tanto recorrido, más fuerte cuanto más deprisa
	if tipo in ["tira", "frota", "gira"] and absf(d) > 0.0:
		_snd += absf(d)
		if _snd > float(_g.get("cada", 0.22)):
			_snd = 0.0
			_ruido(clampf(v / 1.1, 0.0, 1.0), false)
	_t_oye -= delta
	# lo que hay que hacer, encima de lo que se esté diciendo
	var av: Label = juego.elec.lbl if juego.elec else null
	var pensar := tipo == "tablero"      # el tablero llena la pantalla: lo escrito va arriba, y deja sitio al LISTO
	if pensar:
		_lbl.position.y = 20.0
	var sube := not pensar and av != null and av.visible and av.modulate.a > 0.05 and av.text != ""
	if not pensar: _lbl.offset_bottom = move_toward(_lbl.offset_bottom, (av.position.y - get_viewport().get_visible_rect().size.y + 2.0) if sube else -52.0, delta * 700.0)
	if not pensar: _lbl.offset_top = _lbl.offset_bottom - 40.0
	# la vista
	if _g.has("camara"):
		_cam.global_transform = _de.interpolate_with((_g["camara"] as Callable).call(), smoothstep(0.0, 0.4, _t))
		_dedo.queue_redraw()
		if k >= 1.0:
			cerrar(true)
		return
	var ojo: Vector3 = _g["ojo"]
	var mira: Vector3 = _g["mira"]
	if _g.has("sigue"):                    # la vista va detrás de lo que hacen las manos
		mira = mira.lerp((_g["sigue"] as Callable).call(), 0.6)
	# si no llega con el brazo, se inclina hacia ello
	var falta := Vector3.ZERO
	for q in _toca:
		if q != Vector3.INF:
			var d3 := ojo.distance_to(q)
			var alc := float(_g.get("alcance", 0.6))
			if d3 > alc and (d3 - alc) > falta.length():
				falta = (q - ojo).normalized() * (d3 - alc)
	_incl = _incl.lerp(falta, 1.0 - exp(-delta * 6.0)) if _t > 0.1 else falta
	ojo += _incl
	mira += _incl * 0.35
	var arriba := Vector3.UP if absf((mira - ojo).normalized().y) < 0.97 else (-_de.basis.z).slide(Vector3.UP).normalized()
	var hasta := Transform3D(Basis(), ojo + Vector3(sin(_t * 1.3) * 0.004, sin(_t * 1.9) * 0.003 - _pulso * 0.01, 0)).looking_at(mira, arriba)
	_cam.global_transform = _de.interpolate_with(hasta, smoothstep(0.0, 0.55, _t))
	if atr > 0.0:
		_cam.global_transform = _girada(_cam.global_transform)
	if _bate > 0.0:
		_cam.global_transform = _cam.global_transform * Transform3D(Basis.from_euler(Vector3(sin(_t * 47.0), sin(_t * 39.0 + 1.0), sin(_t * 53.0 + 2.0)) * 0.016 * _bate), Vector3.ZERO)
	_lbl.modulate.a = (1.0 - atr) * (0.0 if pensar and _listo.visible else 1.0)
	_pie.modulate.a = _lbl.modulate.a
	_dedo.queue_redraw()
	if k >= 1.0:
		cerrar(true)

## Morse: `clave` = "... --- ..."; corto o largo según lo que se deja puesto. Si una letra sale mal, se repite. `tecla`: Callable(bool).
var _rt := {}
func _ritmo(delta: float) -> void:
	var cl := String(_g["clave"])
	if _rt.is_empty():
		_rt = {"i": 0, "t": 0.0, "ab": false, "mal": 0.0}
	_rt["mal"] = maxf(0.0, float(_rt["mal"]) - delta)
	if apoya and not _rt["ab"] and _t > 0.6:
		_rt["ab"] = true
		_rt["t"] = 0.0
		_llama("tecla", true)
		partida.vibrar(20, 0.5)
	elif apoya and _rt["ab"]:
		_rt["t"] = float(_rt["t"]) + delta
	elif not apoya and _rt["ab"]:
		_rt["ab"] = false
		_llama("tecla", false)
		var que := "-" if float(_rt["t"]) > 0.3 else "."
		var i := int(_rt["i"])
		if que == cl[i]:
			i += 1
			while i < cl.length() and cl[i] == " ":
				i += 1
		else:
			_rt["mal"] = 0.6
			partida.vibrar(80, 0.9)
			while i > 0 and cl[i - 1] != " ":
				i -= 1
		_rt["i"] = i
	_hecho = float(_rt["i"]) / cl.length() * float(_g["meta"])

## Arriba y abajo hasta los topes (una bomba, un fuelle): cuenta cada tope. `pos`: Callable(-1..1).
var _vv := 0.0
var _vl := 1.0
func _vaiven(delta: float) -> float:
	var x := _pide.dot((_g.get("dir", Vector2.DOWN) as Vector2).normalized())
	_vv = clampf(_vv + clampf(x * 4.2, -delta * 5.0, delta * 5.0), -1.0, 1.0)
	_llama("pos", _vv)
	if _vv * _vl > 0.94:
		_vl = -_vl
		_pulso = 1.0
		_ruido(0.8, true)
		_hecho += 1.0
	return 0.0

## Un disco que se gira a un lado y a otro y hay que dejar en su marca (`bien`, 0..1 de vuelta; `pasos` marcas). `disco`: Callable(vuelta).
var disco := 0.0
var _fj := 0.0
func _fija(delta: float) -> void:
	var a0 := disco
	var j := Input.get_axis("ui_left", "ui_right")
	if absf(j) < 0.25 and InputMap.has_action("left"):
		j = Input.get_axis("left", "right")
	if absf(j) > 0.25 and not _raton_gira():
		disco += j * delta * 0.22
	elif apoya and _pide.length() > 0.0005:
		var a := (_pos - get_viewport().get_visible_rect().size * 0.5).angle()
		if _ang != INF:
			disco += clampf(wrapf(a - _ang, -PI, PI) / TAU, -delta * 1.2, delta * 1.2)
		_ang = a
	var n := float(_g.get("pasos", 12))
	if roundf(disco * n) != roundf(a0 * n):
		_ruido(0.4, true)
	if absf(disco - a0) < 0.0004:                # al soltarlo cae en la marca más cercana
		disco = lerpf(disco, roundf(disco * n) / n, minf(1.0, delta * 9.0))
	_llama("disco", disco)
	var bien := absf(wrapf(disco - float(_g["bien"]), -0.5, 0.5)) < 0.35 / n
	_fj = _fj + delta if bien and absf(disco - a0) < 0.0006 else 0.0
	_hecho = clampf(_fj / 0.9, 0.0, 1.0) * float(_g["meta"])

var _con_teclas := false
## Vueltas que da el dedo alrededor del centro (las teclas dan vueltas solas).
func _vuelta(j: Vector2) -> float:
	var d := 0.0
	if j.length() > 0.25 and not _raton_gira():
		return j.length() * get_process_delta_time() * 0.8
	if apoya and _pide.length() > 0.0005:
		var a := (_pos - get_viewport().get_visible_rect().size * 0.5).angle()
		if _ang != INF:
			d = maxf(0.0, wrapf(a - _ang, -PI, PI) * float(_g.get("sentido", 1.0))) / TAU
		_ang = a
	return d
func _raton_gira() -> bool:
	return _raton and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

## Sintonizar: como la ganzúa, pero sin nada que se escape. `senal`: Callable([cerca 0..1, a -1..1]); `paso`: Callable(n).
func _busca(delta: float) -> void:
	if _gz.is_empty():
		_gz = {"n": 0, "a": -0.95, "bien": randf_range(0.15, 0.8), "t": 0.0}
	_gz["a"] = clampf(float(_gz["a"]) + clampf(_pide.x * 1.1, -delta * 1.6, delta * 1.6), -1.0, 1.0)
	var lejos := absf(float(_gz["a"]) - float(_gz["bien"]))
	var cerca := clampf(1.0 - lejos / 0.3, 0.0, 1.0)
	_llama("senal", [cerca, float(_gz["a"])])
	if lejos < 0.075:
		_gz["t"] = float(_gz["t"]) + delta
		if Engine.get_process_frames() % 12 == 0:
			partida.vibrar(12, 0.3)
	else:
		_gz["t"] = maxf(0.0, float(_gz["t"]) - delta)
	if float(_gz["t"]) > float(_g.get("aguanta", 1.3)):
		_gz["n"] = int(_gz["n"]) + 1
		_gz["t"] = 0.0
		var b: float = float(_gz["bien"])
		while absf(b - float(_gz["bien"])) < 0.5:
			b = randf_range(-0.85, 0.85)
		_gz["bien"] = b
		_pulso = 1.0
		partida.vibrar(60, 0.8)
		_llama("paso", int(_gz["n"]))
	_hecho = float(_gz["n"])

var _gz := {}
func _ganzua(delta: float) -> void:
	if _gz.is_empty():
		_gz = {"n": 0, "a": 0.0, "bien": randf_range(0.25, 0.8) * (1.0 if randf() < 0.5 else -1.0), "t": 0.0, "v": 0.0}
	var dx := _pide.x
	_gz["a"] = clampf(float(_gz["a"]) + dx * 1.7, -1.0, 1.0)
	var lejos := absf(float(_gz["a"]) - float(_gz["bien"]))
	var cerca := clampf(1.0 - lejos / 0.45, 0.0, 1.0)
	var p: Vector3 = _g["mira"]
	_gz["v"] = float(_gz["v"]) - delta
	if apoya and cerca > 0.04 and float(_gz["v"]) <= 0.0:
		_gz["v"] = lerpf(0.34, 0.055, cerca)
		partida.vibrar(9, 0.15 + cerca * 0.6)
		ZarekSonido.en(juego, "gw_clic", p, lerpf(-26.0, -11.0, cerca), 6.0, lerpf(1.1, 1.9, cerca))
	if apoya and lejos < 0.1 and absf(dx) < delta * 0.35:
		_gz["t"] = float(_gz["t"]) + delta
	else:
		_gz["t"] = maxf(0.0, float(_gz["t"]) - delta * 1.5)
	# a lo bruto, se escapa y suena
	if absf(dx) > delta * 2.6 and _t_oye <= 0.0:
		_t_oye = 0.5
		ZarekSonido.en(juego, "pomo_cerrado", p, -8.0, 14.0, 1.4)
		juego.damian.oir(p, float(_g.get("oye", 8.0)))
		_gz["t"] = 0.0
	if float(_gz["t"]) > 0.75:
		_gz["n"] = int(_gz["n"]) + 1
		_gz["t"] = 0.0
		_gz["bien"] = clampf(-signf(float(_gz["bien"])) * randf_range(0.2, 0.85), -0.85, 0.85)
		_pulso = 1.0
		ZarekSonido.en(juego, "gw_clac", p, -8.0, 10.0, 1.3)
		partida.vibrar(45, 0.8)
	_hecho = float(_gz["n"]) + float(_gz["t"]) / 0.75 * 0.98
	_llama("ang", float(_gz["a"]) + sin(_t * 70.0) * 0.02 * cerca)

func _ruido(f: float, toque: bool) -> void:
	var p: Vector3 = _g["mira"]
	if _g.has("snd"):
		ZarekSonido.en(juego, String(_g["snd"]), p, lerpf(-14.0, 0.0, f) + float(_g.get("vol", 0.0)), 24.0, lerpf(0.85, 1.12, f) * float(_g.get("tono", 1.0)))
	partida.vibrar(14 if not toque else 40, clampf(0.15 + f * 0.5, 0.1, 0.8))
	var r := float(_g.get("oye", 0.0)) * (f if not toque else 1.0)
	if r > 2.0 and (_t_oye <= 0.0 or toque):
		_t_oye = 0.45
		juego.damian.oir(p, r)

## Una pista del gesto: un dedo que lo hace, tenue, hasta que se ha aprendido.
func _dibuja() -> void:
	if atr > 0.25:
		return
	var r := _dedo.size
	var c := r * 0.5 + Vector2(0, r.y * 0.16)
	var veces := int(_usos.get(String(_g.get("id", _g.get("tipo", ""))), 0))
	var al := (0.5 if veces < 2 else 0.16) * (1.0 - clampf(k * 2.0, 0.0, 0.75)) * smoothstep(0.3, 0.9, _t)
	var col := Color(TINTA, al)
	var f := fmod(_t * 0.75, 1.0)
	var e := r.y * 0.17
	match String(_g.get("tipo", "")):
		"tira" when not _g.get("sin_dedo", false):
			var d: Vector2 = (_g.get("dir", Vector2.RIGHT) as Vector2).normalized()
			_dedo.draw_line(c - d * e, c + d * e, Color(col, al * 0.4), 3.0, true)
			_dedo.draw_line(c + d * e, c + d * e - d.rotated(0.6) * 16.0, Color(col, al * 0.6), 3.0, true)
			_dedo.draw_line(c + d * e, c + d * e - d.rotated(-0.6) * 16.0, Color(col, al * 0.6), 3.0, true)
			_punta(c + d * lerpf(-e, e, smoothstep(0.0, 1.0, f)), col)
		"frota":
			_dedo.draw_line(c - Vector2(e, 0), c + Vector2(e, 0), Color(col, al * 0.4), 3.0, true)
			_punta(c + Vector2(sin(f * TAU) * e, 0), col)
		"gira", "fija":
			_dedo.draw_arc(r * 0.5, e, 0, TAU, 48, Color(col, al * 0.4), 3.0, true)
			_punta(r * 0.5 + Vector2.from_angle(f * TAU * float(_g.get("sentido", 1.0))) * e, col)
		"quieto":
			_dedo.draw_arc(c, 34.0, -PI / 2, -PI / 2 + TAU * k, 40, Color(col, 0.5), 4.0, true)
			_punta(c, col)
		"ganzua":
			_dedo.draw_line(c - Vector2(e * 1.4, 0), c + Vector2(e * 1.4, 0), Color(col, al * 0.4), 3.0, true)
			_punta(c + Vector2(float(_gz.get("a", 0.0)) * e * 1.4, 0), Color(col, 0.5))
			var me := int(_g["meta"])
			for i in me:
				var q := c + Vector2((i - (me - 1) * 0.5) * 30.0, 46.0)
				if i < int(_gz.get("n", 0)):
					_dedo.draw_circle(q, 7.0, Color(TINTA, 0.85), true, -1.0, true)
				else:
					_dedo.draw_arc(q, 7.0, 0, TAU, 20, Color(TINTA, 0.6), 2.0, true)
		"golpes":
			_punta(c, Color(col, al * (1.0 if f < 0.4 else 0.35)))
		"busca":
			_dedo.draw_line(c - Vector2(e * 1.4, 0), c + Vector2(e * 1.4, 0), Color(col, al * 0.4), 3.0, true)
			_punta(c + Vector2(sin(f * TAU) * e, 0), col)
		"tablero":
			if _tb_fin < 0.0 and cerca < 0:
				var si: Array = _g.get("sitios", [])
				for i in si.size():
					if not i in en and _pz >= 0:      # con una en la mano, dónde caben
						_dedo.draw_arc(_cam.unproject_position(si[i]["p"]), 22.0, 0, TAU, 28, Color(TINTA, 0.5), 2.0, true)
				if _t < 6.0 and _pz < 0:
					for l_ in [_g.get("palancas", []), _g.get("piezas", [])]:
						for q in l_:
							_dedo.draw_arc(_cam.unproject_position(q["p"] if q.has("p") else (q["n"] as Node3D).global_position), 20.0, 0, TAU, 28, Color(TINTA, 0.22 + 0.16 * sin(_t * 3.0)), 2.0, true)
		"corta":
			var l: Array = _g["cortes"]
			var s := _co_sig()
			for i in l.size():
				if i in _co_ya:
					continue
				var q := _cam.unproject_position(l[i])
				if i != s:
					_dedo.draw_arc(q, 13.0, 0, TAU, 24, Color(TINTA, 0.35), 2.0, true)
				elif _co_i == i:                  # dentro: el aro se llena según aprieta
					_dedo.draw_arc(q, 40.0, 0, TAU, 40, Color(TINTA, 0.25), 5.0, true)
					_dedo.draw_arc(q, 40.0, -PI / 2, -PI / 2 + TAU * _co_k, 40, Color(0.85, 0.2, 0.12, 0.95), 5.0, true)
				else:
					var la := 0.5 + 0.5 * sin(_t * 5.0)
					_dedo.draw_arc(q, 26.0 + la * 6.0, 0, TAU, 32, Color(TINTA, 0.55 + 0.4 * la), 3.0, true)
			if _lbl:
				_lbl.text = "Mantén el dedo: aprieta" if _co_i >= 0 and _co_k < 1.0 and tactil() else ("Mantén: aprieta" if _co_i >= 0 else String(_g.get("txt", "")))
		"arrastra":
			var l: Array = _g["piezas"]
			for q in l:                       # de dónde a dónde, hasta que se aprende
				if not q["puesta"] and _pz < 0:
					var a := _cam.unproject_position((q["n"] as Node3D).global_position)
					_dedo.draw_arc(a, 26.0, 0, TAU, 28, Color(TINTA, 0.28 + 0.2 * sin(_t * 3.0)), 2.0, true)
					if veces < 2 and q.has("a") and not _g.get("sin_pista", false):
						var b := _cam.unproject_position(q["a"])
						_punta(a.lerp(b, smoothstep(0.0, 1.0, f)), Color(TINTA, 0.35))
					break
		"equilibrio":
			var m := Vector2(r.x * 0.5, r.y - 150.0)
			_dedo.draw_arc(m + Vector2(0, 120), 170.0, -PI * 0.5 - 0.75, -PI * 0.5 + 0.75, 40, Color(TINTA, 0.35), 3.0, true)
			for s in [-1.0, 1.0]:
				_dedo.draw_arc(m + Vector2(0, 120), 170.0, -PI * 0.5 + s * 0.52, -PI * 0.5 + s * 0.75, 12, Color(0.75, 0.16, 0.1, 0.8), 5.0, true)
			var an := -PI * 0.5 + clampf(th, -1.0, 1.0) * 0.75
			var pu := m + Vector2(0, 120) + Vector2.from_angle(an) * 170.0
			_dedo.draw_line(m + Vector2(0, 120) + Vector2.from_angle(an) * 140.0, pu, Color(TINTA, 0.95), 5.0, true)
			_dedo.draw_line(Vector2(r.x * 0.5 - 130, r.y - 100), Vector2(r.x * 0.5 - 130 + 260 * k, r.y - 100), Color(TINTA, 0.6), 3.0, true)
		"aguja":
			_dedo.draw_arc(r * 0.5, e * 1.25, -PI / 2, -PI / 2 + TAU * k, 48, Color(TINTA, 0.8), 4.0, true)
			_dedo.draw_arc(r * 0.5, e, 0, TAU, 48, Color(col, al * 0.4), 3.0, true)
			_punta(r * 0.5 + Vector2.from_angle(f * TAU * float(_g.get("sentido", 1.0))) * e, col)
		"vaiven":
			var d: Vector2 = (_g.get("dir", Vector2.DOWN) as Vector2).normalized()
			_dedo.draw_line(c - d * e, c + d * e, Color(col, al * 0.4), 3.0, true)
			_punta(c + d * _vl * lerpf(-e, e, smoothstep(0.0, 1.0, f)), col)
		"ritmo":
			var cl := String(_g["clave"])
			var x := r.x * 0.5 - cl.length() * 13.0
			for i in cl.length():
				var q := Vector2(x + i * 26.0, r.y * 0.62)
				var ya := i < int(_rt.get("i", 0))
				var cc := Color(0.8, 0.2, 0.12) if float(_rt.get("mal", 0.0)) > 0.0 and not ya else (Color(TINTA, 0.95) if ya else Color(TINTA, 0.38))
				if cl[i] == ".":
					_dedo.draw_circle(q, 6.0, cc, true, -1.0, true)
				elif cl[i] == "-":
					_dedo.draw_line(q - Vector2(10, 0), q + Vector2(10, 0), cc, 7.0, true)
		"traza":
			var l: Array = _g["puntos"]
			for i in l.size():
				var q := _cam.unproject_position(l[i])
				if i < _i:
					continue
				_dedo.draw_arc(q, 9.0 if i > _i else 15.0 + sin(_t * 5.0) * 3.0, 0, TAU, 24, Color(TINTA, 0.9 if i == _i else 0.35), 2.5, true)
	if not tactil() and String(_g.get("tipo", "")) in ["arrastra", "traza", "tablero", "corta"]:
		_dedo.draw_circle(_cur, 5.0, Color(TINTA, 0.9), true, -1.0, true)

func _punta(p: Vector2, col: Color) -> void:
	_dedo.draw_circle(p, 17.0, Color(col, col.a * 0.5), true, -1.0, true)
	_dedo.draw_arc(p, 22.0, 0, TAU, 28, col, 2.0, true)
