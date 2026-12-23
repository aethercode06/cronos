class_name GwMadreMata
extends Node3D
## Cuando te alcanza: la vista pasa a esta cámara y ella te coge la cara («atrapa») o te tira de espaldas y se te sube
## encima («derriba»). Se turnan, para no morir dos veces igual. La primera vez de cada una entera; luego, corta.
## Al acabar no toca nada más: la pantalla en negro la pone partida.la_toca().

var cam: Camera3D
var luz: OmniLight3D
var luz2: OmniLight3D
var en_marcha := false
var vistas := {"atrapa": 0, "derriba": 0}
var foto := -1.0            # para las fotos: se queda parada en ese segundo

func _ready() -> void:
	top_level = true
	cam = Camera3D.new()
	cam.near = 0.02
	cam.cull_mask = 0xFFFFF & ~(1 << 19)      # sin la linterna en la mano
	add_child(cam)
	luz = OmniLight3D.new()
	luz.omni_range = 3.2
	luz.omni_attenuation = 1.4
	luz.light_color = Color(1.0, 0.93, 0.84)
	luz.light_energy = 0.0
	luz.visible = false
	add_child(luz)
	luz2 = luz.duplicate()      # relleno frío del otro lado: sin él, media cara quedaba a manchas
	luz2.light_color = Color(0.62, 0.72, 0.85)
	luz2.light_specular = 0.0
	add_child(luz2)

## ¿Cabe caer de espaldas? (hacia atrás de ti y a los lados)
func cabe(md: GwMadre, pl: AetherPlayerFP, d: Vector3) -> bool:
	var sp := get_world_3d().direct_space_state
	var p := pl.global_position
	for y in [0.25, 0.9]:
		for x in [-0.3, 0.3]:
			var o: Vector3 = p + d.cross(Vector3.UP) * x + Vector3(0, y, 0)
			if not sp.intersect_ray(PhysicsRayQueryParameters3D.create(o, o + d * 1.35, 1, [pl.get_rid()])).is_empty():
				return false
	return absf(p.y - md.global_position.y) < 0.25

func hacer(md: GwMadre, pl: AetherPlayerFP) -> void:
	var a := pl.camera
	var d := Vector3(a.global_position.x - md.global_position.x, 0, a.global_position.z - md.global_position.z)      # de ella a ti
	d = d.normalized() if d.length() > 0.05 else md.global_basis.z
	var n := "derriba" if vistas["derriba"] < vistas["atrapa"] and cabe(md, pl, d) else "atrapa"
	var corta: bool = vistas[n] > 0
	vistas[n] += 1
	en_marcha = true
	var m := md.model
	var de := md.global_position
	var suelo := pl.global_position.y
	var a_ := Vector3(a.global_position.x, suelo, a.global_position.z) - d * (0.62 if n == "atrapa" else 0.66)
	var giro := atan2(d.x, d.z)
	var c0 := a.global_transform
	var f0 := a.get_camera_projection().get_fov()
	f0 = rad_to_deg(2.0 * atan(1.0 / a.get_camera_projection().y.y))
	m.position = Vector3.ZERO
	m.rotation = Vector3.ZERO
	m.haz(n, 0.1)
	m.gesto("gruñe" if n == "atrapa" else "grito", 14)
	cam.global_transform = c0
	cam.fov = f0
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.make_current()
	m.brillo_pelo(0.12)
	luz.visible = true
	luz2.visible = true
	var w := 0.0
	var fin := (1.75 if corta else 2.95) if n == "atrapa" else (2.35 if corta else 3.95)
	var hecho := {}
	var esp := func(x: Vector3) -> Vector3:      # de su espacio al mundo
		return md.global_position + Basis(Vector3.UP, giro) * x
	while w < fin:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		w += get_process_delta_time()
		if foto >= 0.0:
			w = minf(w, foto)
		var k0 := smoothstep(0.0, 0.14, w)
		md.global_position = de.lerp(a_, k0)
		md.rotation.y = lerp_angle(md.rotation.y, giro, k0)
		var cara := (m.esqueleto.global_transform * m.esqueleto.get_bone_global_pose(m._hueso("mixamorig:Head"))) * Vector3(0, 0.07, 0.0)
		var c := Vector3.ZERO
		var arriba := Vector3.UP
		var fov := 62.0
		if n == "atrapa":
			var k := smoothstep(0.42, 1.5, w)
			c = Vector3(sin(w * 47.0) * 0.003, lerpf(1.55, 1.575, k), lerpf(0.62, 0.47, k) + sin(w * 41.0) * 0.003)
			if w > 0.4 and not hecho.has("a"):
				hecho["a"] = true
				ZarekSonido.en(md, "impacto_tela", cara, 2.0, 12.0, 0.8)
				ZarekSonido.en(md, "aliento", cara, 4.0, 10.0, 0.6)
			if w > (0.95 if corta else 1.45) and not hecho.has("b"):
				hecho["b"] = true
				m.gesto("grito", 5)
				ZarekSonido.en(md, "madre_gime", cara, 8.0, 20.0, 1.35)
			luz.light_energy = 0.62
		else:
			var k := clampf((w - 0.10) / 0.42, 0.0, 1.0)
			var g := exp(-maxf(0.0, w - 0.52) * 7.0) if w > 0.52 else 0.0
			c = Vector3(0, lerpf(1.55, 0.12, k * k) + g * 0.05 * absf(sin(w * 38.0)), lerpf(0.66, 1.31, sin(k * PI / 2)))
			arriba = Vector3.UP.lerp(Basis(Vector3.UP, giro) * Vector3(0, 0.02, 1), k).normalized()
			var r := g * 0.05 + (0.004 if w > 0.7 else 0.0)
			cara += Vector3(sin(w * 41) * r, sin(w * 53) * r, sin(w * 47) * r)
			fov = 66.0
			if w > 0.5 and not hecho.has("a"):
				hecho["a"] = true
				ZarekSonido.en(md, "impacto_mueble", esp.call(c), 6.0, 20.0, 0.6)
				if md.partida:
					md.partida.vibrar(260, 1.0)
			if w > 1.0 and not hecho.has("b"):
				hecho["b"] = true
				m.gesto("sonrisa", 2.0)
				ZarekSonido.en(md, "aliento", cara, 4.0, 10.0, 0.6)
			if w > (1.5 if corta else 2.3) and not hecho.has("c"):
				hecho["c"] = true
				m.gesto("gruñe", 2.0)
				ZarekSonido.en(md, "madre_gime", cara, 6.0, 20.0, 0.75)
			luz.light_energy = 0.55
		var mira := Transform3D(Basis.IDENTITY, esp.call(c)).looking_at(cara, arriba)
		cam.global_transform = c0.interpolate_with(mira, k0)
		cam.fov = lerpf(f0, fov, k0)
		luz.global_position = cam.global_position + cam.global_basis * Vector3(0.13, 0.15, 0.05)
		luz2.global_position = cam.global_position + cam.global_basis * Vector3(-0.3, 0.02, 0.12)
		luz2.light_energy = luz.light_energy * 0.3

## Devuelve la vista a Evan (con la pantalla ya en negro).
func acaba(pl: AetherPlayerFP) -> void:
	if not en_marcha:
		return
	en_marcha = false
	luz.visible = false
	luz2.visible = false
	pl.camera.make_current()
	(get_parent() as GwMadre).model.brillo_pelo()
