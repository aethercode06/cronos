extends Node3D
class_name GwOjos
## La madre ve por los ojos de los retratos. Los siguen con la mirada; si Evan se queda delante de uno (cerca, de cara y
## sin tapar), el retrato lo nota: cruje el marco, los ojos se encienden y, si sigue ahí, arriba suena la campanilla y
## Damian viene a ese sitio. Se arreglan dándoles la vuelta (con el dedo: deprisa chirría) o tapándolos con un trapo.

const LEJOS := 4.4
const TARDA := 3.6
## ojos en cada pintura (UV: izquierdo y derecho), tamaño del iris
const CARAS := {
	"gw_retrato_adela": [Vector4(0.3836, 0.3486, 0.574, 0.3431), Vector2(0.034, 0.0175)],
	"gw_retrato_padre": [Vector4(0.4221, 0.3403, 0.6231, 0.35), Vector2(0.036, 0.0185)],
	"gw_retrato_abuela": [Vector4(0.3836, 0.3486, 0.574, 0.3431), Vector2(0.034, 0.0175)],
}
var juego: Node3D
var partida: GwPartida
var relato: GwRelato
var lista: Array = []          # {id, nodo, c, n, mat, ciego, k, m0}
var _t_campana := 0.0
var _cual := {}

func construir(j: Node3D, p: GwPartida, r: GwRelato) -> void:
	juego = j
	partida = p
	relato = r
	var i := 0
	for par in juego.interior.piezas_nodos:
		if String(par[1].get("t", "")) != "ojo":
			continue
		var n: Node3D = par[0]
		var tex := String(par[1]["tex"])
		var m := ShaderMaterial.new()
		m.shader = load("res://greywood/retrato_ojos.gdshader")
		var ruta := "res://greywood/texturas/%s.jpg" % tex
		if ResourceLoader.exists(ruta):
			m.set_shader_parameter("tex", load(ruta))
		m.set_shader_parameter("ojos", CARAS[tex][0])
		m.set_shader_parameter("tam", CARAS[tex][1])
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			for s in g.mesh.get_surface_count():
				var mm := g.mesh.surface_get_material(s)
				if mm and mm.resource_name == "lienzo":
					g.set_surface_override_material(s, m)
		var caja: AABB = juego.terror._caja_mundo(n)
		lista.append({"id": "r%d" % i, "nodo": n, "c": caja.get_center(), "n": n.global_basis.z.normalized(), "alto": caja.size.y, "mat": m, "ciego": false, "k": 0.0, "m0": Vector2.ZERO, "tr": n.global_transform, "sala": String(par[1]["sala"])})
		i += 1
	print("GW ojos: %d retratos que miran" % i)

func estado() -> Dictionary:
	return {"ciegos": lista.filter(func(o): return o["ciego"]).map(func(o): return [o["id"], o.get("trapo") != null])}

func aplicar(s: Dictionary) -> void:
	for x in s.get("ciegos", []):
		for o in lista:
			if o["id"] == x[0]:
				if x[1]:
					_tapa(o)
				else:
					_gira(o, 1.0)
				o["ciego"] = true

## Descolgado por el alambre y girado: la cara a la pared.
func _gira(o: Dictionary, k: float) -> void:
	var n: Node3D = o["nodo"]
	var t: Transform3D = o["tr"]
	var u := smoothstep(0.0, 1.0, k)
	n.global_transform = Transform3D(Basis(Vector3.UP, PI * u) * t.basis, t.origin + (o["n"] as Vector3) * (sin(u * PI) * 0.24 + 0.03 * u) + Vector3(0, sin(u * PI) * 0.02, 0))

func _tapa(o: Dictionary) -> void:
	if o.get("trapo") != null:
		return
	var q := MeshInstance3D.new()
	q.mesh = _pano(float(o["alto"]))
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://zarek/texturas/Fabric028/color.jpg") if ResourceLoader.exists("res://zarek/texturas/Fabric028/color.jpg") else null
	m.albedo_color = Color(0.36, 0.33, 0.28)
	m.uv1_scale = Vector3(2, 2, 2)
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material_override = m
	add_child(q)
	var n: Vector3 = o["n"]
	q.global_transform = Transform3D(Basis(Vector3.UP.cross(n).normalized(), Vector3.UP, n), (o["c"] as Vector3) + n * 0.045)
	o["trapo"] = q

## Un paño colgado de lo alto del marco: cae en pliegues y el borde de abajo no es recto.
func _pano(alto: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 28
	var ny := 16
	var an := alto * 0.92
	var al := alto * 1.12
	for j in ny + 1:
		for i in nx + 1:
			var u := float(i) / nx
			var w := float(j) / ny
			var pl := sin(u * 19.0 + 0.7) * 0.5 + sin(u * 41.0) * 0.22
			var z := 0.012 + pl * 0.016 * smoothstep(0.05, 0.6, w) + 0.02 * sin(w * 2.6)
			var y := alto * 0.52 - al * w * (1.0 + 0.05 * sin(u * 7.0) - 0.03 * cos(u * 23.0))
			st.set_uv(Vector2(u, w))
			st.add_vertex(Vector3((u - 0.5) * an * (1.0 - 0.07 * w * (1.0 + pl * 0.2)), y, z))
	for j in ny:
		for i in nx:
			var a := j * (nx + 1) + i
			for q in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()

func puntos() -> Array:
	var r := []
	if relato.fase < GwRelato.F.PUERTA:
		return r
	var o: Vector3 = juego.player.global_position
	for q in lista:
		if q["ciego"] or absf((q["c"] as Vector3).y - o.y - 1.4) > 1.4:
			continue
		var con: bool = int(partida.inventos.llevo.get("tela", 0)) > 0
		r.append({"k": "ojo", "id": "ojo", "c": q, "p": q["c"], "r": 2.2, "peso": 0.75, "txt": "TAPAR EL RETRATO" if con else "VOLVER EL RETRATO"})
	return r

func usar(o: Dictionary) -> void:
	var q: Dictionary = o["c"]
	var c: Vector3 = q["c"]
	var n: Vector3 = q["n"]
	var der := Vector3.UP.cross(n).normalized()
	if int(partida.inventos.llevo.get("tela", 0)) > 0:
		_tapa(q)
		var tr: MeshInstance3D = q["trapo"]
		var alto := float(q["alto"])
		relato.gesto.abrir({"id": "tapar", "tipo": "tira", "dir": Vector2.DOWN, "meta": 0.55, "ojo": c + n * 1.05 + Vector3(0, 0.05, 0), "mira": c, "txt": "Baja el trapo", "snd": "impacto_tela", "cada": 0.2, "vol": -8.0, "vuelve": 0.12,
			"al": func(k: float):
				tr.scale = Vector3(1, maxf(0.05, k), 1)
				tr.global_position = c + n * 0.045 + Vector3(0, alto * 0.52 * (1.0 - k), 0),
			"fin": func():
				partida.inventos.llevo["tela"] -= 1
				_ya(q),
			"deja": func():
				tr.queue_free()
				q.erase("trapo")})
		return
	relato.gesto.abrir({"id": "volver", "tipo": "tira", "dir": Vector2.RIGHT, "atras": true, "meta": 0.8, "ojo": c + n * 1.0 + der * 0.12, "mira": c, "txt": "Dale la vuelta. Despacio: el alambre chirría", "snd": "gw_crujido_casa", "cada": 0.16, "vol": -6.0, "oye": 14.0,
		"al": func(k: float): _gira(q, k),
		"fin": func(): _ya(q),
		"deja": func(): _gira(q, 0.0)})

func _ya(q: Dictionary) -> void:
	q["ciego"] = true
	q["k"] = 0.0
	(q["mat"] as ShaderMaterial).set_shader_parameter("ve", 0.0)
	ZarekSonido.en(juego, "impacto_madera", q["c"], -16.0, 8.0, 0.8)
	partida.vibrar(30, 0.4)
	var quedan := lista.filter(func(o): return not o["ciego"]).size()
	juego.aviso("Ya no mira." if quedan > 0 else "Era el último. Se acabó: ya no me ve.")
	partida.guardar()

func tick(delta: float) -> void:
	_t_campana -= delta
	var pl: AetherPlayerFP = juego.player
	var o := pl.camera.global_position
	var visible_ev: bool = juego.historia.escondido.is_empty() and not partida.preso
	for q in lista:
		if q["ciego"]:
			continue
		var c: Vector3 = q["c"]
		var v := o - c
		var d := v.length()
		if d > 9.0:
			if float(q["k"]) > 0.0:
				q["k"] = 0.0
				(q["mat"] as ShaderMaterial).set_shader_parameter("ve", 0.0)
			continue
		var n: Vector3 = q["n"]
		var der := Vector3.UP.cross(n).normalized()
		var dir := v / maxf(d, 0.01)
		# los iris van hacia Evan, a tirones: no se ve el momento, se ve que ya no están donde estaban
		var m := Vector2(clampf(dir.dot(der) * 1.5, -1.0, 1.0), clampf(-dir.y * 1.6, -1.0, 1.0))
		if (q["m0"] as Vector2).distance_to(m) > 0.22:
			q["m0"] = m
			(q["mat"] as ShaderMaterial).set_shader_parameter("mirada", m)
		if relato.fase < GwRelato.F.LLAVE:
			continue
		var ve: bool = visible_ev and d < LEJOS and dir.dot(n) > 0.35 and not relato.gesto.abierto and _t_campana <= 0.0 and juego.madre.visible and _limpio(c + n * 0.12, o)
		var k0 := float(q["k"])
		var k := clampf(k0 + (delta / TARDA * lerpf(1.5, 0.7, clampf(d / LEJOS, 0.0, 1.0)) * (0.55 if pl.crouching else 1.0) if ve else -delta * 0.5), 0.0, 1.0)
		q["k"] = k
		if k != k0:
			(q["mat"] as ShaderMaterial).set_shader_parameter("ve", smoothstep(0.3, 1.0, k))
		if k0 < 0.3 and k >= 0.3:
			ZarekSonido.en(juego, "gw_crujido_casa", c, -4.0, 9.0, 1.3)
			partida.vibrar(40, 0.5)
			if not relato.hechos.has("ojos"):
				relato.hechos["ojos"] = true
				juego.aviso("Ese retrato. Los ojos se han movido.")
				partida.consejo("ojos", "Ella ve por los retratos. No te quedes delante: dales la vuelta o tápalos con un trapo.")
		if k >= 1.0:
			q["k"] = 0.0
			(q["mat"] as ShaderMaterial).set_shader_parameter("ve", 0.0)
			_delata(q)

func _limpio(a: Vector3, b: Vector3) -> bool:
	var qr := PhysicsRayQueryParameters3D.create(a, b, 1)
	return get_world_3d().direct_space_state.intersect_ray(qr).is_empty()

## Ella lo ha visto: campanilla arriba, y él acude al retrato.
func _delata(q: Dictionary) -> void:
	_t_campana = 45.0
	var m: Vector3 = juego.madre.global_position + Vector3(0, 1.2, 0)
	for i in 3:
		get_tree().create_timer(i * 0.7, false).timeout.connect(func(): ZarekSonido.en(juego, "gw_campanilla_sola", m, 6.0, 60.0, 0.9))
	juego.aviso("La campanilla. Me ha visto por el cuadro, y se lo está diciendo.")
	partida.vibrar(180, 0.8)
	var p: Vector3 = juego.player.global_position
	get_tree().create_timer(1.6, false).timeout.connect(func(): juego.damian.llamar(p))
