class_name ZarekMateriales
## Arregla los materiales de los modelos importados (Objaverse, MakeHuman, Blender) para que no parpadeen:
## - «transparencia por mezcla» en piezas que en realidad son opacas (cuerpo, ropa, muebles): en Godot esas
##   piezas no escriben profundidad y se ordenan por objeto, así que unas capas aparecen y desaparecen sobre
##   otras al moverse. Pasan a opacas, o a recorte (alpha scissor) si su textura tiene huecos (encaje, hojas).
## - «transparencia tramada» (hashed): un ruido que hierve al moverse. Pasa a recorte.
## Lo que de verdad es transparente (cristal, agua, botellas, bombillas, telarañas) se deja como está.

const VIDRIO := ["glass", "vidrio", "cristal", "crystal", "window", "ventana", "bottle", "botella", "lens", "lente",
	"bulb", "bombilla", "liquid", "liquido", "water", "agua", "transp", "clear", "cobweb", "telara", "spider", "web",
	"smoke", "humo", "fire", "fuego", "flame", "llama", "veil", "velo", "lace", "encaje", "gauze", "tul", "eye_wet",
	"cornea", "eyelash", "pestaña", "eyebrow", "ceja", "hair", "pelo"]

static var _hechos := {}
static var _opaco := false
static var cambiados := 0

## Recorre un nodo (y todo lo que cuelga de él) y corrige sus materiales una sola vez por material.
## opaco = true (personajes): todo opaco salvo pestañas/cejas/pelo, aunque la textura traiga canal alfa
## (las texturas de Damián traen alfa < 1 y por eso se veía medio transparente, sobre todo de cerca).
static func arreglar(raiz: Node, opaco := false) -> void:
	_opaco = opaco
	if raiz == null:
		return
	for n in raiz.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.material_override:
			_uno(mi.material_override)
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_surface_override_material(s)
			if mat:
				_uno(mat)
			mat = mi.mesh.surface_get_material(s)
			if mat:
				_uno(mat)

static func _uno(mat: Material) -> void:
	var id := mat.get_instance_id()
	if _hechos.has(id):
		return
	_hechos[id] = true
	if not (mat is BaseMaterial3D):
		return
	var b := mat as BaseMaterial3D
	if _opaco:
		var nm := (b.resource_name + " " + b.resource_path).to_lower()
		var pelo := false
		for v in ["eyelash", "eyebrow", "pestaña", "ceja", "hair", "pelo"]:
			if v in nm:
				pelo = true
		if pelo:
			b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			b.alpha_scissor_threshold = 0.5
		else:
			b.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			b.albedo_color.a = 1.0
		b.cull_mode = BaseMaterial3D.CULL_DISABLED if pelo else BaseMaterial3D.CULL_BACK
		cambiados += 1
		return
	# solo materiales que vienen de un modelo importado: los hechos por código (haces de luna, halos, niebla)
	# se dejan como están
	var ruta := b.resource_path
	if ruta == "" or not (".glb" in ruta or ".gltf" in ruta or ".fbx" in ruta or ".blend" in ruta or ".obj" in ruta):
		if b.resource_name == "" or ruta != "":
			return
	if b.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED or b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
		return
	var nombre := (b.resource_name + " " + ruta).to_lower()
	for v in VIDRIO:
		if v in nombre:
			if b.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH:
				b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				b.alpha_scissor_threshold = 0.4
				cambiados += 1
			return
	if b.albedo_color.a < 0.97:
		# de verdad semitransparente: se queda con mezcla pero que no parpadee contra lo de detrás
		b.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
		cambiados += 1
		return
	if b.albedo_texture:
		b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		b.alpha_scissor_threshold = 0.5
	else:
		b.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	cambiados += 1
