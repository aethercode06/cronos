extends Node3D
class_name GwMadre
## La madre en GREYWOOD: no persigue, se aparece. En sus zonas del plano (marcas «zona»: su dormitorio, la
## buhardilla, la contención y las cámaras) a veces está ahí, al fondo de la sala, quieta, mirándote (elena.glb de
## Zarek); las luces de la sala fallan, se oye un gemido, y se va en cuanto la alumbras un momento o cuando la luz
## vuelve. Fuera de sus zonas, rara vez, se oye su respiración detrás. Nunca hace daño: asusta.

var juego: Node
var zonas: Array = []          # {lv, c: Vector3, r}
var model: Node3D
var anim: AnimationPlayer
var activa := false
var t := 0.0
var t_espera := 25.0
var t_mirada := 0.0
var apariciones := 0
var _rng := RandomNumberGenerator.new()

func construir(datos: Dictionary, j: Node) -> void:
	juego = j
	_rng.randomize()
	for m in datos.get("marcas", []):
		if String(m.get("k", "")) != "zona" or not m.has("a"):
			continue
		var lv := String(m["lv"])
		var y := float(datos.get("niveles", {}).get(lv, {}).get("y", 0.0))
		var a: Array = m["a"]
		zonas.append({"lv": lv, "c": Vector3(float(a[0]), y, float(a[1])), "r": float(m.get("r", 2.6))})
	var ps: PackedScene = load("res://zarek/modelos/elena.glb")
	model = ps.instantiate()
	add_child(model)
	ZarekMateriales.arreglar(model, true)
	var found := model.find_children("*", "AnimationPlayer", true, false)
	if found.size() > 0:
		anim = found[0]
		if anim.has_animation("idle"):
			anim.get_animation("idle").loop_mode = Animation.LOOP_LINEAR
	visible = false
	# para fotos: GW_MADRE_EN="x,y,z,giro"
	var en := OS.get_environment("GW_MADRE_EN")
	if en != "":
		var v := en.split(",")
		global_position = Vector3(float(v[0]), float(v[1]), float(v[2]))
		rotation.y = float(v[3])
		visible = true
		if anim and anim.has_animation("idle"):
			anim.play("idle")
		set_meta("foto", true)

func _zona_de(p: Vector3) -> Dictionary:
	for z in zonas:
		var c: Vector3 = z["c"]
		if absf(p.y - c.y) < 2.0 and Vector2(p.x - c.x, p.z - c.z).length() < float(z["r"]) + 3.5:
			return z
	return {}

## Lo llama greywood cada fotograma.
func tick(delta: float, sala: String) -> void:
	if has_meta("foto"):
		return
	var pl: AetherPlayerFP = juego.player
	if activa:
		t += delta
		# se va si la alumbras de frente un momento, o al rato
		var cam := pl.camera
		var v := (model.global_position + Vector3(0, 1.4, 0)) - cam.global_position
		var de_frente := (-cam.global_transform.basis.z).dot(v.normalized()) > 0.93
		if de_frente and juego.flash.visible:
			t_mirada += delta
		if t_mirada > 0.7 or t > 4.5 or v.length() < 2.2:
			_irse(sala)
		else:
			# siempre mirándote
			var d := pl.global_position - global_position
			rotation.y = atan2(d.x, d.z)
		return
	t_espera -= delta
	if t_espera > 0.0:
		return
	var z := _zona_de(pl.global_position)
	if z.is_empty():
		t_espera = _rng.randf_range(8.0, 15.0)
		# fuera de sus zonas, a veces solo su respiración detrás
		if _rng.randf() < 0.25:
			var atras := pl.global_position + pl.camera.global_transform.basis.z * 1.6 + Vector3(0, 1.5, 0)
			ZarekSonido.en(self, "aliento", atras, -10.0, 6.0, 0.85)
		return
	if _aparecer(z, sala):
		t_espera = _rng.randf_range(50.0, 90.0)
	else:
		t_espera = 6.0

## Busca un sitio a 4-9 m delante de Evan (en la dirección en que mira, con algo de lado), con suelo y sin muro en
## medio, y la pone ahí mirándole.
func _aparecer(z: Dictionary, sala: String) -> bool:
	var pl: AetherPlayerFP = juego.player
	var cam := pl.camera
	var sp := get_world_3d().direct_space_state
	var f := -cam.global_transform.basis.z
	f.y = 0.0
	f = f.normalized()
	for intento in 10:
		var ang := _rng.randf_range(-0.5, 0.5)
		var dist := _rng.randf_range(4.0, 9.0)
		var dir := f.rotated(Vector3.UP, ang)
		var p := pl.global_position + dir * dist
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, p + Vector3(0, 1.4, 0), 1)
		if not sp.intersect_ray(q).is_empty():
			continue
		var abajo := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p + Vector3(0, -1.5, 0), 1)
		var r := sp.intersect_ray(abajo)
		if r.is_empty():
			continue
		global_position = r["position"]
		var d := pl.global_position - global_position
		rotation.y = atan2(d.x, d.z)
		visible = true
		activa = true
		t = 0.0
		t_mirada = 0.0
		apariciones += 1
		if anim and anim.has_animation("idle"):
			anim.play("idle")
		ZarekSonido.en(self, "madre_gime", global_position + Vector3(0, 1.5, 0), -4.0, 16.0, 0.85)
		if juego.get("evan") != null:
			juego.evan.asustar(1.0)
		if juego.interior and sala != "":
			juego.interior.parpadear(sala, 4.0)
		return true
	return false

func _irse(sala: String) -> void:
	activa = false
	ZarekSonido.en(self, "susto" if t_mirada > 0.7 else "aliento", global_position + Vector3(0, 1.5, 0), -6.0, 12.0)
	if juego.interior and sala != "":
		juego.interior.parpadear(sala, 0.6)
	var tw := create_tween()
	tw.tween_interval(0.12)
	tw.tween_callback(func(): visible = false)
