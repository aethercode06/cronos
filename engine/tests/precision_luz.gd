extends Node3D
func _ready():
	var S := float(OS.get_environment("PS"))
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.3,0.36,0.4); env.ambient_light_energy = 0.03
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_white = 6.0; env.tonemap_exposure = 1.4 / S
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var cam := Camera3D.new(); add_child(cam); cam.position = Vector3(0,1.6,4)
	var ca := CameraAttributesPractical.new(); cam.attributes = ca
	RenderingServer.camera_attributes_set_exposure(ca.get_rid(), 1.0, S)
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.4,0.36,0.3); m.roughness = 0.9
	for d in [[Vector3(0,0,-2),Vector3(12,0.1,14)],[Vector3(0,2,-6),Vector3(12,5,0.1)],[Vector3(-4,2,0),Vector3(0.1,5,14)],[Vector3(4,2,0),Vector3(0.1,5,14)],[Vector3(1.5,0.5,-2),Vector3(1,1,1)]]:
		var b := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = d[1]; b.mesh = bm; b.position = d[0]; b.material_override = m; add_child(b)
	var sp := SpotLight3D.new(); sp.light_energy = 3.0; sp.spot_range = 45; sp.spot_angle = 30; sp.spot_attenuation = 0.75; sp.spot_angle_attenuation = 2.4; sp.shadow_enabled = true; cam.add_child(sp); sp.position = Vector3(0.15,-0.2,0)
	var o := OmniLight3D.new(); o.light_energy = 0.15; o.omni_range = 7; o.position = Vector3(-2.5,2.4,-3); add_child(o)
	var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(1,1); q.mesh = qm; var um := StandardMaterial3D.new(); um.shading_mode = 0; um.albedo_color = Color(0.2,0.2,0.2); q.material_override = um; q.position = Vector3(-3,3,-5); add_child(q)
	var e := q.duplicate(); var em := StandardMaterial3D.new(); em.albedo_color = Color.BLACK; em.emission_enabled = true; em.emission = Color(0.2,0.2,0.2); e.material_override = em; e.position.x = -1.5; add_child(e)
	var cl := CanvasLayer.new(); add_child(cl); var cr := ColorRect.new(); cr.set_anchors_preset(Control.PRESET_FULL_RECT); var pm := ShaderMaterial.new(); pm.shader = load("res://greywood/post.gdshader"); pm.set_shader_parameter("lineal", RenderingServer.get_current_rendering_method() != "gl_compatibility" and get_viewport().use_hdr_2d)
	for k in [["grano",0.0],["brillo",1.06]]: pm.set_shader_parameter(k[0],k[1])
	cr.material = pm; cl.add_child(cr); cr.visible = OS.get_environment("PP") == "1"
	print("HDR2D ", get_viewport().use_hdr_2d, " ", RenderingServer.get_current_rendering_method())
	for i in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image(); print("formato ", im.get_format())
	if im.get_format() >= Image.FORMAT_RF: im.linear_to_srgb() if im.get_format() == Image.FORMAT_RGBA8 else null
	im.save_exr(OS.get_environment("PO") + ".exr"); im.save_png(OS.get_environment("PO")); get_tree().quit()
