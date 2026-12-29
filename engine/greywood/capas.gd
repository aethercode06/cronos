extends Node
class_name GwCapas
## Todo lo que va sobre la imagen (botones, misión, avisos, velos, el borde oscuro), en UNA pasada de la gráfica (29 dic 2026).
## El motor abre una pasada por cada CanvasLayer que pinta algo, y en un teléfono cada pasada es leer la pantalla ENTERA de la memoria y volver a
## escribirla: a 3088×1440 son 36 MB por capa y por fotograma. Había de seis a diez capas a la vez: hasta 20 GB por segundo solo en eso, y sin que
## bajar la resolución de lo 3D cambiara nada.
## Aquí cada CanvasLayer sigue siendo quien es (orden, visible, toques: nada del juego se entera), pero lo que pinta cuelga, en el servidor de
## dibujo, de un grupo dentro de un solo lienzo. GW_SIN=capas lo quita.
var _lienzo: CanvasLayer
var _g := {}                 # CanvasLayer → [RID del grupo, orden puesto, sitio puesto]
var fuera: Array = []        # las que siguen aparte (la pantalla de carga)

static func activo() -> bool:
	return not "capas" in OS.get_environment("GW_SIN").split(",")

func construir(salta: Array = []) -> void:
	name = "Capas"
	fuera = salta
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000
	_lienzo = CanvasLayer.new()
	_lienzo.name = "Lienzo"
	_lienzo.layer = 60
	add_child(_lienzo)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
		_mete(c)
	get_tree().node_added.connect(_nuevo)

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_nuevo):
		get_tree().node_added.disconnect(_nuevo)
	for c in _g.keys():
		if is_instance_valid(c):
			_suelta(c)
	_g.clear()

func _nuevo(n: Node) -> void:
	if n is CanvasLayer:
		_mete.call_deferred(n)

func _vale(c: CanvasLayer) -> bool:
	if c == _lienzo or c in fuera or c.follow_viewport_enabled or c.custom_viewport != null or not c.is_inside_tree():
		return false
	return c.get_viewport() == get_tree().root

func _mete(n: Variant) -> void:
	if not is_instance_valid(n) or not n is CanvasLayer or _g.has(n) or not _vale(n):
		return
	var c := n as CanvasLayer
	var g := RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(g, _lienzo.get_canvas())
	_g[c] = [g, 0, Transform2D.IDENTITY]
	_ordena(c)
	for h in c.get_children():
		_cuelga(h, g)
	c.child_entered_tree.connect(_cuelga.bind(g))
	c.tree_exiting.connect(_suelta.bind(c), CONNECT_ONE_SHOT)

func _cuelga(h: Node, g: RID) -> void:
	if h is CanvasItem and not (h as CanvasItem).top_level:
		RenderingServer.canvas_item_set_parent((h as CanvasItem).get_canvas_item(), g)

func _ordena(c: CanvasLayer) -> void:
	var o := (c.layer + 200) * 1000 + mini(c.get_index(), 999)
	if int(_g[c][1]) != o:
		_g[c][1] = o
		RenderingServer.canvas_item_set_draw_index(_g[c][0], o)
	if _g[c][2] != c.transform:
		_g[c][2] = c.transform
		RenderingServer.canvas_item_set_transform(_g[c][0], c.transform)

func _suelta(c: CanvasLayer) -> void:
	if not _g.has(c):
		return
	var g: RID = _g[c][0]
	if c.child_entered_tree.is_connected(_cuelga.bind(g)):
		c.child_entered_tree.disconnect(_cuelga.bind(g))
	if c.tree_exiting.is_connected(_suelta.bind(c)):
		c.tree_exiting.disconnect(_suelta.bind(c))
	for h in c.get_children():
		if h is CanvasItem and not (h as CanvasItem).top_level and c.get_canvas().is_valid():
			RenderingServer.canvas_item_set_parent((h as CanvasItem).get_canvas_item(), c.get_canvas())
	RenderingServer.free_rid(g)
	_g.erase(c)

func _process(_d: float) -> void:
	for c in _g:
		if is_instance_valid(c):
			_ordena(c)
