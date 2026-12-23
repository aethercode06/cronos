extends Node3D
## Las manos de Evan dentro de la casa: EV_FOTOS=carpeta [EV_SOLO=linterna,llave] (xvfb + opengl3). Todavía no están en el juego.
const VISTAS := {      # postura: [ojos, hacia dónde mira, linterna encendida]
	"linterna": [Vector3(-0.5, 2.45, 7.6), Vector3(-0.8, 2.1, 0.0), true],
	"cerilla": [Vector3(4.2, 2.45, 8.3), Vector3(8.0, 1.75, 5.2), false],
	"llave": [Vector3(6.6, 2.45, 0.6), Vector3(3.0, 2.2, 0.5), true],
	"campanilla": [Vector3(3.7, 6.0, 0.5), Vector3(11.0, 5.6, 0.5), true],
	"camara": [Vector3(-5.2, 2.45, 8.2), Vector3(-9.0, 1.8, 5.6), false],
	"manos": [Vector3(1.0, 2.45, 0.4), Vector3(1.0, 1.7, -6.0), false],
}
var gw: Node3D
var ev: GwEvanBrazos
var _llama: MeshInstance3D

func _ready() -> void:
	seed(7)
	process_priority = 100
	gw = (load("res://greywood/greywood.tscn") as PackedScene).instantiate()
	add_child(gw)
	while gw.get("partida") == null or gw._carga != null or gw.partida.menu == null and not gw.partida.jugando:
		await get_tree().process_frame
	for i in 5:
		await get_tree().process_frame
	var pa: GwPartida = gw.partida
	pa.explorar = true
	pa._cerrar_menu()
	pa.jugando = true
	pa._negro.color.a = 0.0
	if pa._luz_menu:
		pa._luz_menu.queue_free()
		pa._luz_menu = null
	pa.set_process(false)
	for c: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if c.layer != 40:
			c.visible = false
	var pl: AetherPlayerFP = gw.player
	pl.frozen = true
	pl.set_physics_process(false)
	pl.set_process(false)
	for c in pl.get_children():
		if c is CollisionShape3D:
			c.disabled = true
	for x in [gw.damian, gw.madre]:
		if x:
			x.visible = false
			x.set_process(false)
			x.set_physics_process(false)
	for x in [pa.silla, gw.paranormal, gw.terror, gw.entidad, gw.bichos, gw.vida]:      # nada cambia de sitio mientras se graba
		if x:
			x.set_process(false)
			x.set_physics_process(false)
	if pa.silla and pa.silla.get("nodo"):
		pa.silla.nodo.visible = false
	gw.elec.corriente = true
	gw.interior.corriente = true
	gw._t_bienvenida = 0.0
	gw._t_rayo = 9999.0
	for l in pl.camera.get_children():
		if l is DirectionalLight3D:
			l.queue_free()
	ev = GwEvanBrazos.new()
	pl.camera.add_child(ev)
	get_viewport().msaa_3d = Viewport.MSAA_4X if OS.get_environment("EV_MSAA") != "0" else Viewport.MSAA_DISABLED
	if has_method("_tras"):      # evan_video.gd
		await call("_tras")
		return
	var solo := OS.get_environment("EV_SOLO")
	for k: String in VISTAS:
		if solo != "" and not k in solo.split(","):
			continue
		await _foto(k)
	print("EVAN FOTOS OK")
	get_tree().quit()

func _foto(k: String) -> void:
	var q: Array = VISTAS[k]
	RenderingServer.render_loop_enabled = false
	ev.pone(k, 0.0)
	var luz: OmniLight3D
	if k == "cerilla":
		luz = OmniLight3D.new()
		luz.light_color = Color(1.0, 0.62, 0.3)
		luz.light_energy = 1.1
		luz.omni_range = 6.0
		ev._hueco["Right"].add_child(luz)
		luz.position = Vector3(0, 0, 0.05)
		var ll := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.016, 0.032)
		ll.mesh = qm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.disable_fog = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_texture = load("res://greywood/evan/llama_cerilla.png")
		m.albedo_color = Color(2.2, 2.2, 2.2)
		ll.material_override = m
		_llama = ll
		add_child(ll)
	var pl: AetherPlayerFP = gw.player
	for i in 70:
		gw.flash.visible = q[2]
		gw.partida.sin_linterna = not q[2]
		var d: Vector3 = q[1] - q[0]
		pl.set_look(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))
		pl.global_position += Vector3(q[0].x, (0.8 if q[0].y < 4.0 else 4.4), q[0].z) - Vector3(pl.camera.global_position.x, pl.global_position.y, pl.camera.global_position.z)
		pl.head.position.y += q[0].y - pl.camera.global_position.y
		pl.camera.fov = 84.0
		if _llama:      # sube derecha aunque la cerilla esté inclinada
			_llama.global_basis = Basis(Vector3.UP, pl.camera.global_rotation.y)
			_llama.global_position = ev._hueco["Right"].to_global(Vector3(0.0015, -0.001, 0.031)) + Vector3(0, 0.0125, 0)
		await get_tree().process_frame
	gw.evan.mano.raiz.visible = false
	RenderingServer.render_loop_enabled = true
	for j in 2:
		get_tree().paused = true
		gw.evan.mano.raiz.visible = false
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("EV_FOTOS"), k], 0.94)
	get_tree().paused = false
	print("EVAN foto ", k, " · ", gw.lbl_sala.text)
	if luz:
		luz.queue_free()
		_llama.queue_free()
		_llama = null
