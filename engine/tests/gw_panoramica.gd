extends Node3D
## Mide cuánto separa Godot un sonido 3D entre los dos oídos según panning_strength (y el filtro del ángulo de
## emisión): graba un ruido a la izquierda con cada valor y escribe los WAV en GW_PAN_WAV (por defecto /tmp/pan).

func _ready() -> void:
	var dir := OS.get_environment("GW_PAN_WAV")
	if dir == "":
		dir = "/tmp/pan"
	DirAccess.make_dir_recursive_absolute(dir)
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	AudioServer.add_bus()
	var bi := AudioServer.bus_count - 1
	AudioServer.set_bus_name(bi, "Prueba")
	AudioServer.set_bus_send(bi, "Master")
	var rec := AudioEffectRecord.new()
	AudioServer.add_bus_effect(bi, rec)
	var n := 88200
	var datos := PackedByteArray()
	datos.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in n:
		datos.encode_s16(i * 2, int(rng.randf_range(-1.0, 1.0) * 9000.0))
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = 44100
	st.data = datos
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_end = n
	var a := AudioStreamPlayer3D.new()
	a.stream = st
	a.bus = "Prueba"
	a.unit_size = 3.0
	add_child(a)
	var casos := []
	if OS.get_environment("GW_PAN_ALTO") != "":
		for c in [["lado", Vector3(-3, 0, 0)], ["lado_abajo45", Vector3(-2.12, -2.12, 0)], ["lado_abajo70", Vector3(-1.03, -2.82, 0)],
				["pie", Vector3(-0.26, -1.2, -0.15)], ["pie_s1", Vector3(-0.26, -1.2, -0.15), 1.0], ["arriba_casi", Vector3(0.05, 3.7, 0.04)]]:
			casos.append([c[0], c[1], c[2] if c.size() > 2 else 1.6, false])
	elif OS.get_environment("GW_PAN_AZ") != "":
		for s in [1.0, 1.5, 1.8, 2.0]:
			for az in [15, 30, 45, 60, 75, 90, 120, 150]:
				var r := deg_to_rad(az)
				casos.append(["az%03d_s%.1f" % [az, s], Vector3(-sin(r), 0, -cos(r)) * 3.0 + Vector3(0, 0, 0.001), s, false])
	else:
		for p in [0.0, 0.5, 1.0, 1.5, 1.8, 2.0, 2.6, 3.0, 4.0]:
			casos.append(["izq_%.1f" % p, Vector3(-3, 0, 0.01), p, false])
		casos.append(["delante_1.0", Vector3(0.01, 0, -3), 1.0, false])
		casos.append(["izq45_1.0", Vector3(-2.12, 0, -2.12), 1.0, false])
		casos.append(["izq45_2.6", Vector3(-2.12, 0, -2.12), 2.6, false])
		casos.append(["delante_emision", Vector3(0.01, 0, -3), 1.0, true])
	for c in casos:
		a.position = c[1]
		a.panning_strength = c[2]
		a.emission_angle_enabled = c[3]
		a.emission_angle_degrees = 0.1
		a.emission_angle_filter_attenuation_db = -20.0
		a.attenuation_filter_cutoff_hz = 650.0 if c[3] else 5000.0
		a.play()
		await get_tree().create_timer(0.3).timeout
		rec.set_recording_active(true)
		await get_tree().create_timer(0.5).timeout
		rec.set_recording_active(false)
		a.stop()
		rec.get_recording().save_to_wav(dir.path_join(String(c[0]) + ".wav"))
		await get_tree().create_timer(0.2).timeout
	print("PANORAMICA OK · 3d_panning_strength %s" % ProjectSettings.get_setting("audio/general/3d_panning_strength", "?"))
	get_tree().quit()
