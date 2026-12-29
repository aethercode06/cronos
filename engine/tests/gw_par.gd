extends "res://tests/gw_gpu.gd"
## Fotos para comparar «antes y después» de un cambio de dibujo: mismos sitios, misma luz, sin letras. PA=carpeta, PA_SITIOS=a,b (de SITIOS o de MAS),
## PA_N=nivel. Con xvfb + opengl3 y --fixed-fps 60; dos veces (por ejemplo con y sin GW_SIN=ligero) y tools/ojo/par.py las compara.
const MAS := {
	"escalera_cerca": [2, Vector3(0.9, 0.85, 1.2), Vector3(0.6, 1.3, -1.2)],
	"moldura_cerca": [2, Vector3(-2.2, 0.85, 3.6), Vector3(-3.4, 0.9, 3.2)],
	"estanteria": [14, Vector3(6.4, 0.85, -6.2), Vector3(8.6, 1.5, -7.6)],
	"salon": [14, Vector3(-6.5, 0.85, 5.5), Vector3(-9.5, 1.5, 1.0)],
	"mesa": [14, Vector3(-5.2, 0.85, -3.2), Vector3(-7.2, 0.85, -4.2)],
	"sotano2": [24, Vector3(1.0, -2.55, 2.0), Vector3(-6, -1.2, -2)],
	"tercera": [19, Vector3(0.6, 7.95, 0.6), Vector3(-4, 9.0, -3)],
	"fachada": [10, Vector3(4.0, 0.1, 17.0), Vector3(-1.0, 4.5, 6.0)]}

func _parte1() -> void:
	var de := OS.get_environment("PA")
	DirAccess.make_dir_recursive_absolute(de)
	await _prepara()
	RenderingServer.render_loop_enabled = false
	gw.cal.midiendo = true
	gw.damian.set_physics_process(false)
	gw.damian.visible = false
	gw.damian.set_meta("no_ve", true)
	gw.madre.visible = false
	for s in OS.get_environment("PA_SITIOS").split(",", false):
		var q: Array = SITIOS[s] if SITIOS.has(s) else MAS[s]
		seed(7)
		carga(q[0], {"nora": true, "hoja": true, "abel": true})
		re.recolocar()
		pl.global_position = q[1]
		for i in 150:
			if i < 100:
				pl.global_position.x = q[1].x
				pl.global_position.z = q[1].z
				pl.velocity = Vector3.ZERO
			mira(q[2])
			gw._t_rayo = 9999.0
			gw._rayo = 0.0
			await get_tree().physics_frame
		gw.atmosfera.actualizar(0.0)
		gw.cal.pon(int(OS.get_environment("PA_N")) if OS.get_environment("PA_N") != "" else 1)
		get_viewport().scaling_3d_scale = 1.0
		var tapado: Array = []
		for c in get_tree().root.find_children("*", "CanvasLayer", true, false):
			if c.visible and c.layer != 40:
				c.visible = false
				tapado.append(c)
		Engine.time_scale = 0.0
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [de, s])
		RenderingServer.render_loop_enabled = false
		Engine.time_scale = 1.0
		for c in tapado:
			c.visible = true
	print("PAR LISTO")
	get_tree().quit()
