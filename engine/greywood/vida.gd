## La vida de la casa de GREYWOOD (el usuario: «le hace falta más vida a la casa»):
## - movimiento: ratas que corren pegadas a la pared y huyen de ti, polillas alrededor de las bombillas encendidas,
##   visillos que se mueven con la corriente, goteras que caen del techo a su charco;
## - sonidos de la casa: pasos en la planta de arriba, golpes en la pared, tuberías, el viento en las ventanas, una
##   puerta que cruje, algo que gime en el sótano;
## - que alguien vive ahí: vapor de la tetera y de las tazas, el humo de una vela recién apagada, pisadas de barro
##   desde la puerta de atrás hasta la bajada al sótano (todo lo coloca tools/greywood/amueblar.py, sección 5);
## - sucesos que asustan, de vez en cuando: algo se cae de un mueble, las luces de la sala fallan, una sombra cruza
##   donde alumbras, la mecedora se mece sola, la radio se enciende con estática, pasos justo encima, un portazo.
## GW_SIN=vida lo quita; GW_SUCESO=<nombre> fuerza ese suceso a los 3 s (para fotos y pruebas).
class_name GwVida
extends Node3D

const D := "res://greywood/"
var interior: GwInterior
var gw: Node
var rng := RandomNumberGenerator.new()
var _t := 0.0
var movil := false

# ---- datos
var _rutas: Array = []
var _goteras_d: Array = []
var _tapas: Array = []
var _puertas: Array = []

# ---- ratas
var _ratas: Array = []      # {nodo, anim, desde, hasta, t, dur, activa}
var _t_rata := 6.0
var _cool_rata := {}

# ---- polillas
var _polillas: Array = []   # {nodo, fase, r, v}
var _luces_polillas: Array = []

# ---- visillos
var _cortinas: Array = []   # {piv, eje, fase, k, pos}
var _racha := 0.0

# ---- goteras
var _goteras: Array = []    # {gota, onda, p, y0, y1, t, periodo, cerca}

# ---- vapor y humo
var _humos: Array = []      # {nodo, p}

# ---- sonidos y sucesos
var _t_sonido := 10.0
var _t_suceso := 20.0   # el primero pronto: la casa tiene que notarse viva enseguida
var _caidos: Array = []
var _mecedoras: Array = []  # nodos
var _radio: Node3D
var _mecer := {}            # nodo -> {t, fase, base}
var _figura: Node3D = null
var _sombra_t := 0.0
var _sombra_a := Vector3.ZERO
var _sombra_b := Vector3.ZERO
var _forzado := ""
var sucesos_hechos: Array = []   # para la prueba

func construir(amu: Dictionary, inter: GwInterior, raiz: Node) -> void:
	interior = inter
	gw = raiz
	movil = ZarekJuego.movil()
	rng.seed = 1974
	var v: Dictionary = amu.get("vida", {})
	_rutas = v.get("ratas", [])
	_goteras_d = v.get("goteras", [])
	_tapas = v.get("tapas", [])
	_puertas = raiz.datos.get("puertas", [])
	_forzado = OS.get_environment("GW_SUCESO")
	if _forzado != "":
		_t_suceso = 3.0
	_crear_ratas()
	_crear_polillas()
	_crear_cortinas(v.get("cortinas", []))
	_crear_goteras()
	_crear_humos(v.get("vapor", []), false)
	_crear_humos(v.get("humo", []), true)
	_crear_huellas(v.get("huellas", []))
	_mecedoras = interior.nodos_tag.get("mecedora", [])
	var radios: Array = interior.nodos_tag.get("radio", [])
	if not radios.is_empty():
		_radio = radios[0]
	print("GREYWOOD vida: %d rutas de ratas · %d visillos · %d goteras · %d vapores/humos · %d pisadas · %d mecedoras · radio %s" % [
		_rutas.size(), _cortinas.size(), _goteras.size(), _humos.size(), v.get("huellas", []).size(), _mecedoras.size(), "sí" if _radio else "no"])

# ================================================================== ratas
func _crear_ratas() -> void:
	var ruta := "res://zarek/fauna/an_rata_4.glb"
	if not ResourceLoader.exists(ruta):
		return
	var ps: PackedScene = load(ruta)
	for k in 2:
		var base := Node3D.new()
		add_child(base)
		var mdl: Node3D = ps.instantiate()
		base.add_child(mdl)
		var ap := mdl.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var andar := ""
		if ap:
			for n in ap.get_animation_list():
				if String(n).to_lower().contains("walk"):
					andar = n
			if andar == "" and ap.get_animation_list().size() > 0:
				andar = ap.get_animation_list()[0]
			var a := ap.get_animation(andar)
			if a:
				a.loop_mode = Animation.LOOP_LINEAR
			ap.play(andar)
			ap.advance(0.0)
		# escala real: 0,26 m de largo, con la caja medida en la pose animada (los huesos)
		var ab := _caja(mdl)
		var largo := maxf(maxf(ab.size.x, ab.size.z), 0.001)
		var k2 := 0.26 / largo
		mdl.scale = Vector3.ONE * k2
		mdl.position = Vector3(-ab.get_center().x * k2, -ab.position.y * k2, -ab.get_center().z * k2)
		for mi in mdl.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(mi as MeshInstance3D).layers = GwInterior.CAPA_MUEBLES
			for i in (mi as MeshInstance3D).mesh.get_surface_count():      # rata de alcantarilla, no de jaula (venía blanca y rosa)
				var m0 := (mi as MeshInstance3D).get_active_material(i) as BaseMaterial3D
				if m0:
					m0 = m0.duplicate()
					m0.albedo_color = Color(0.19, 0.155, 0.125)
					m0.roughness = 0.85
					m0.metallic = 0.0
					(mi as MeshInstance3D).set_surface_override_material(i, m0)
		base.visible = false
		if ap:
			ap.pause()
		_ratas.append({"nodo": base, "anim": ap, "activa": false, "t": 0.0, "dur": 1.0, "desde": Vector3.ZERO, "hasta": Vector3.ZERO})

## Una rata más, corriendo, para quien la quiera (acoso.gd): mira hacia +Z.
func rata_suelta() -> Node3D:
	if _ratas.is_empty():
		return null
	var n: Node3D = (_ratas[0]["nodo"] as Node3D).duplicate()
	n.visible = true
	var ap := n.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap:
		var a := ""
		for x in ap.get_animation_list():
			if String(x).to_lower().contains("walk"):
				a = x
		if a != "":
			ap.play(a, -1, 3.2)
			ap.seek(randf(), true)
	return n

func _caja(mdl: Node3D) -> AABB:
	var esq: Skeleton3D = null
	for g in mdl.find_children("*", "Skeleton3D", true, false):
		esq = g as Skeleton3D
		break
	var inv := (mdl.get_parent() as Node3D).global_transform.affine_inverse() if mdl.is_inside_tree() else Transform3D.IDENTITY
	if esq and esq.get_bone_count() > 3:
		var cb := AABB()
		for i in esq.get_bone_count():
			var q: Vector3 = inv * (esq.global_transform * esq.get_bone_global_pose(i).origin)
			cb = AABB(q, Vector3.ZERO) if i == 0 else cb.expand(q)
		return cb.grow(0.01)
	var caja := AABB()
	var primero := true
	for mi in mdl.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		var ab := inv * (g.global_transform * g.get_aabb())
		caja = ab if primero else caja.merge(ab)
		primero = false
	return caja

func _ratas_tick(pos: Vector3, delta: float) -> void:
	for r in _ratas:
		if not r["activa"]:
			continue
		r["t"] = float(r["t"]) + delta
		var k := clampf(float(r["t"]) / float(r["dur"]), 0.0, 1.0)
		var n: Node3D = r["nodo"]
		n.global_position = (r["desde"] as Vector3).lerp(r["hasta"], k) + Vector3(0, 0, 0)
		if k >= 1.0:
			r["activa"] = false
			n.visible = false
			if r["anim"]:
				(r["anim"] as AnimationPlayer).pause()
	_t_rata -= delta
	if _t_rata > 0.0:
		return
	_t_rata = rng.randf_range(7.0, 16.0)
	var libre := {}
	for r in _ratas:
		if not r["activa"]:
			libre = r
			break
	if libre.is_empty():
		return
	var mejor := -1
	var bd := 99.0
	for i in _rutas.size():
		var ru: Array = _rutas[i]
		if absf(float(ru[2]) - pos.y) > 1.4 or float(_cool_rata.get(i, -999.0)) > _t - 50.0:
			continue
		var a := Vector3(float(ru[1]), float(ru[2]), float(ru[3]))
		var b := Vector3(float(ru[4]), float(ru[2]), float(ru[5]))
		var d := Geometry3D.get_closest_point_to_segment(pos, a, b).distance_to(pos)
		if d > 2.5 and d < 11.0 and d < bd:
			bd = d
			mejor = i
	if mejor < 0:
		return
	_cool_rata[mejor] = _t
	_suelta_rata(libre, mejor, pos)

## Una rata sale por ese tramo de pared huyendo de `pos`.
func _suelta_rata(libre: Dictionary, mejor: int, pos: Vector3) -> void:
	var ru2: Array = _rutas[mejor]
	var p0 := Vector3(float(ru2[1]), float(ru2[2]), float(ru2[3]))
	var p1 := Vector3(float(ru2[4]), float(ru2[2]), float(ru2[5]))
	# huye de ti: sale del extremo más cercano y corre hacia el otro
	if p0.distance_to(pos) > p1.distance_to(pos):
		var tmp := p0
		p0 = p1
		p1 = tmp
	var n2: Node3D = libre["nodo"]
	n2.global_position = p0
	var dir := (p1 - p0).normalized()
	n2.rotation.y = atan2(dir.x, dir.z)
	n2.visible = true
	libre["activa"] = true
	libre["t"] = 0.0
	libre["desde"] = p0
	libre["hasta"] = p1
	libre["dur"] = p0.distance_to(p1) / rng.randf_range(1.9, 2.6)
	if libre["anim"]:
		var ap: AnimationPlayer = libre["anim"]
		ap.speed_scale = 2.6
		ap.play()
	ZarekSonido.en(self, "chillido", p0 + Vector3(0, 0.1, 0), -8.0, 12.0, rng.randf_range(0.9, 1.2))

## Las ratas lo saben antes que nadie: salen corriendo de donde viene Damian (o ella) y pasan por delante de ti. Es un aviso
## de verdad: solo pasa cuando de verdad se acerca, unos segundos antes de que llegue. True si ha salido alguna.
var _t_huye := 0.0
func ratas_huyen(de: Vector3) -> bool:
	var pos: Vector3 = (gw.get("player") as Node3D).global_position
	if _t_huye > _t or absf(de.y - pos.y) > 1.8:
		return false
	var orden := []
	for i in _rutas.size():
		var ru: Array = _rutas[i]
		if absf(float(ru[2]) - pos.y) > 1.4:
			continue
		var a := Vector3(float(ru[1]), float(ru[2]), float(ru[3]))
		var b := Vector3(float(ru[4]), float(ru[2]), float(ru[5]))
		var d := Geometry3D.get_closest_point_to_segment(pos, a, b).distance_to(pos)
		# que se vea: cerca de ti, y que se aleje de él
		if d > 0.9 and d < 8.0 and minf(a.distance_to(de), b.distance_to(de)) > 1.5:
			orden.append([d, i])
	if orden.is_empty():
		return false
	orden.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
	var n := 0
	for r in _ratas:
		if r["activa"] or n >= orden.size():
			continue
		_suelta_rata(r, int(orden[n][1]), de)
		_cool_rata[int(orden[n][1])] = _t
		n += 1
	if n > 0:
		_t_huye = _t + 28.0
		_t_rata = maxf(_t_rata, 12.0)
	return n > 0

## ¿Viene alguno hacia aquí, detrás de una pared y sin que Evan le vea todavía?
var _dist_ellos := {}
var _t_aviso := 0.0
func _aviso_ratas(pos: Vector3, delta: float) -> void:
	_t_aviso -= delta
	if _t_aviso > 0.0:
		return
	_t_aviso = 0.5
	for k: String in ["damian", "madre"]:
		var n = gw.get(k)
		if n == null or not n.is_inside_tree() or not n.visible:
			_dist_ellos.erase(k)
			continue
		var p: Vector3 = n.global_position
		var d := p.distance_to(pos)
		var antes: float = _dist_ellos.get(k, d)
		_dist_ellos[k] = d
		if absf(p.y - pos.y) > 1.6 or d < 4.5 or d > 12.0 or antes - d < 0.2:
			continue
		if k == "damian" and n.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]:
			continue
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 1.4, 0), p + Vector3(0, 1.4, 0), GwOido.CAPA)
		if (n as Node3D).get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue      # ya se le ve: no hace falta aviso
		if ratas_huyen(p):
			ratas_avisan += 1
			if gw.get("partida"):
				gw.get("partida").consejo("ratas", "Las ratas echan a correr antes de que llegue alguien. Mira de dónde huyen.")
			return
var ratas_avisan := 0

# ================================================================== polillas
func _crear_polillas() -> void:
	var ruta := "res://zarek/objetos/ave_moth_number_1.glb"
	if not ResourceLoader.exists(ruta):
		return
	var ps: PackedScene = load(ruta)
	for k in (6 if movil else 8):
		var n: Node3D = ps.instantiate()
		add_child(n)
		n.scale = Vector3.ONE * 0.55
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			(mi as MeshInstance3D).layers = GwInterior.CAPA_MUEBLES
		n.visible = false
		_polillas.append({"nodo": n, "fase": rng.randf() * TAU, "r": rng.randf_range(0.12, 0.32), "v": rng.randf_range(2.0, 4.5)})

func _polillas_tick(pos: Vector3, delta: float) -> void:
	if _polillas.is_empty():
		return
	# cada medio segundo: las dos bombillas encendidas más cercanas (no velas ni fuego)
	if fmod(_t, 0.5) < delta:
		var cand: Array = []
		for e in interior.luces:
			if not e["elec"] or not e["on"] or float(e["k"]) < 0.3:
				continue
			var lp: Vector3 = (e["luz"] as OmniLight3D).global_position
			var d := lp.distance_to(pos)
			if d < 11.0 and absf(lp.y - pos.y) < 3.5:
				cand.append([d, lp])
		cand.sort_custom(func(a, b): return a[0] < b[0])
		_luces_polillas = []
		for c in cand.slice(0, 2):
			_luces_polillas.append(c[1])
	for i in _polillas.size():
		var m: Dictionary = _polillas[i]
		var n: Node3D = m["nodo"]
		if _luces_polillas.is_empty():
			n.visible = false
			continue
		var lp: Vector3 = _luces_polillas[i % _luces_polillas.size()]
		var f: float = float(m["fase"]) + _t * float(m["v"])
		var r: float = float(m["r"]) * (1.0 + 0.35 * sin(_t * 1.7 + float(m["fase"])))
		# vuelo errático alrededor de la luz, con algún golpe contra la bombilla
		var p := lp + Vector3(cos(f) * r, sin(f * 1.31 + 0.7) * 0.12 - 0.02 + sin(_t * 9.0 + i) * 0.02, sin(f * 0.93) * r)
		n.visible = true
		var ant := n.global_position
		n.global_position = p
		var dv := p - ant
		if dv.length() > 0.001:
			n.rotation.y = atan2(dv.x, dv.z)
		# aleteo: las alas se cierran y abren muy rápido
		n.scale = Vector3(0.55 * (0.55 + 0.45 * absf(sin(_t * 38.0 + i))), 0.55, 0.55)

# ================================================================== visillos
func _crear_cortinas(indices: Array) -> void:
	for idx in indices:
		var n: Node3D = interior.pieza_nodo.get(int(idx))
		if n == null:
			continue
		var ab := AABB()
		var primero := true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			var c := g.global_transform * g.get_aabb()
			ab = c if primero else ab.merge(c)
			primero = false
		if primero:
			continue
		# el pivote arriba (la barra): se mueve la parte de abajo
		var piv := Node3D.new()
		n.get_parent().add_child(piv)
		piv.global_position = Vector3(ab.get_center().x, ab.end.y, ab.get_center().z)
		var gt := n.global_transform
		n.get_parent().remove_child(n)
		piv.add_child(n)
		n.global_transform = gt
		var eje := n.global_transform.basis.x.normalized()
		# hacia dónde se mueve la parte de abajo con un ángulo positivo: solo se puede mecer hacia la sala, nunca
		# hacia la pared (se metía en el muro)
		var dentro := n.global_transform.basis.z
		dentro.y = 0.0
		dentro = dentro.normalized()
		var abajo := Vector3(0, -1, 0)
		var signo := 1.0 if (Basis(eje, 0.1) * abajo - abajo).dot(dentro) > 0.0 else -1.0
		# visillo viejo: amarillento, sucio y algo transparente (el modelo salía blanco, como una sábana)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var g := mi as MeshInstance3D
			g.visibility_range_end = 15.0
			for i in g.mesh.get_surface_count():
				var m0 := g.mesh.surface_get_material(i) as BaseMaterial3D
				if m0 == null:
					continue
				var m := m0.duplicate() as BaseMaterial3D
				m.albedo_color = Color(0.58, 0.54, 0.45, 0.82)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.roughness = 1.0
				m.emission_enabled = false
				g.set_surface_override_material(i, m)
		_cortinas.append({"piv": piv, "eje": eje, "signo": signo, "fase": rng.randf() * TAU, "k": rng.randf_range(0.6, 1.3), "pos": piv.global_position, "s": 0.0, "v": 0.0})

func _cortinas_tick(pos: Vector3, delta: float) -> void:
	# rachas de corriente: la casa tiene cristales rotos
	var r := clampf(sin(_t * 0.31) * 0.45 + sin(_t * 0.87 + 1.3) * 0.35 + sin(_t * 2.3) * 0.1 + 0.25, 0.0, 1.0)
	var antes := _racha
	_racha = r
	for c in _cortinas:
		var piv: Node3D = c["piv"]
		var d := pos.distance_to(c["pos"])
		if d > 16.0 or not piv.is_visible_in_tree():
			continue
		var k: float = c["k"]
		# de 0 (cuelga recta) a ~0,1 rad hacia la sala (unos 25 cm abajo): un visillo con corriente, sin chocar con lo
		# que haya delante ni volver hacia la pared
		var ola := 0.5 + 0.5 * sin(_t * (1.3 + 0.4 * k) + float(c["fase"]))
		var ang := float(c["signo"]) * k * (0.012 + 0.05 * r * ola + 0.012 * r)
		# alguien que pasa a su lado la arrastra con el aire: sale hacia la sala y vuelve
		var sv: float = c["v"]
		var pv: Vector3 = gw.player.velocity
		if Vector2(pos.x - c["pos"].x, pos.z - c["pos"].z).length() < 1.15 and absf(pos.y + 1.2 - (c["pos"] as Vector3).y) < 2.2:
			sv += Vector2(pv.x, pv.z).length() * delta * 0.55
		sv += (-float(c["s"]) * 11.0 - sv * 1.3) * delta
		c["v"] = sv
		c["s"] = clampf(float(c["s"]) + sv * delta, -0.02, 0.15)
		ang += float(c["signo"]) * maxf(0.0, float(c["s"]))
		piv.basis = Basis(c["eje"], ang)
		if antes < 0.75 and r >= 0.75 and d < 6.0 and rng.randf() < 0.5:
			ZarekSonido.en(self, "cortina", c["pos"] - Vector3(0, 1.0, 0), -14.0, 10.0, rng.randf_range(0.8, 1.0))

# ================================================================== goteras
func _crear_goteras() -> void:
	var mg := StandardMaterial3D.new()
	mg.albedo_color = Color(0.75, 0.8, 0.85, 0.75)
	mg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mg.roughness = 0.05
	mg.emission_enabled = true
	mg.emission = Color(0.25, 0.27, 0.3)
	var mc := StandardMaterial3D.new()
	mc.albedo_color = Color(0.09, 0.1, 0.11, 0.85)
	mc.metallic = 0.6
	mc.albedo_texture = interior._halo_tex()
	mc.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mc.roughness = 0.04
	mc.metallic_specular = 1.0
	var mo := StandardMaterial3D.new()
	mo.albedo_texture = _anillo_tex()
	mo.albedo_color = Color(0.7, 0.75, 0.8, 0.0)
	mo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for g in _goteras_d:
		var p := Vector3(float(g[0]), float(g[1]), float(g[2]))
		var charco := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(rng.randf_range(0.5, 0.8), rng.randf_range(0.45, 0.7))
		q.orientation = PlaneMesh.FACE_Y
		charco.mesh = q
		charco.material_override = mc
		charco.position = p + Vector3(0, 0.006, 0)
		charco.rotation.y = rng.randf() * TAU
		charco.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		charco.visibility_range_end = 16.0
		add_child(charco)
		var gota := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.008
		sm.height = 0.032
		sm.radial_segments = 6
		sm.rings = 3
		gota.mesh = sm
		gota.material_override = mg
		gota.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gota.visible = false
		add_child(gota)
		var onda := MeshInstance3D.new()
		var q2 := QuadMesh.new()
		q2.size = Vector2(0.3, 0.3)
		q2.orientation = PlaneMesh.FACE_Y
		onda.mesh = q2
		onda.material_override = mo.duplicate()
		onda.position = p + Vector3(0, 0.009, 0)
		onda.visible = false
		onda.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(onda)
		_goteras.append({"charco": charco, "gota": gota, "onda": onda, "p": p, "y1": float(g[3]), "t": rng.randf() * 2.0, "periodo": rng.randf_range(1.4, 2.8), "ot": 9.0})

func crecen_charcos(k: float) -> void:
	for g in _goteras:
		(g["charco"] as Node3D).scale = Vector3(k, 1.0, k)

var _tex_anillo: Texture2D
func _anillo_tex() -> Texture2D:
	if _tex_anillo == null:
		var s := 64
		var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
		for y in s:
			for x in s:
				var d := Vector2(x - s * 0.5 + 0.5, y - s * 0.5 + 0.5).length() / (s * 0.5)
				var a := clampf(1.0 - absf(d - 0.75) / 0.12, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a * a))
		_tex_anillo = ImageTexture.create_from_image(img)
	return _tex_anillo

func _goteras_tick(pos: Vector3, delta: float) -> void:
	for g in _goteras:
		var p: Vector3 = g["p"]
		var gota: MeshInstance3D = g["gota"]
		var onda: MeshInstance3D = g["onda"]
		if p.distance_to(pos) > 12.0 or absf(p.y - pos.y) > 2.5:
			gota.visible = false
			onda.visible = false
			continue
		var caida := sqrt(2.0 * maxf(0.1, float(g["y1"]) - p.y) / 9.8)
		g["t"] = float(g["t"]) + delta
		var t: float = g["t"]
		if t < caida:
			gota.visible = true
			gota.global_position = Vector3(p.x, float(g["y1"]) - 0.5 * 9.8 * t * t, p.z)
		else:
			if gota.visible:
				gota.visible = false
				g["ot"] = 0.0
				ZarekSonido.en(self, "goteo", p + Vector3(0, 0.05, 0), -12.0, 9.0, rng.randf_range(0.9, 1.15))
			if t > caida + float(g["periodo"]):
				g["t"] = 0.0
				g["periodo"] = rng.randf_range(1.2, 3.0)
		# onda que se abre en el charco
		g["ot"] = float(g["ot"]) + delta
		var ot: float = g["ot"]
		onda.visible = ot < 0.6
		if onda.visible:
			onda.scale = Vector3.ONE * (0.3 + ot * 1.6)
			(onda.material_override as StandardMaterial3D).albedo_color.a = 0.5 * (1.0 - ot / 0.6)

# ================================================================== vapor y humo
func _crear_humos(lista: Array, humo: bool) -> void:
	for v in lista:
		var p := Vector3(float(v[0]), float(v[1]), float(v[2]))
		var gp := GPUParticles3D.new()
		gp.amount = 10 if humo else 14
		gp.lifetime = 3.2 if humo else 2.4
		gp.preprocess = 3.0
		gp.local_coords = false
		gp.visibility_aabb = AABB(Vector3(-0.5, -0.1, -0.5), Vector3(1.0, 1.6, 1.0))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 0.012 if humo else 0.03
		pm.direction = Vector3(0, 1, 0)
		pm.spread = 8.0 if humo else 14.0
		pm.initial_velocity_min = 0.05 if humo else 0.08
		pm.initial_velocity_max = 0.1 if humo else 0.16
		pm.gravity = Vector3(0, 0.02, 0)
		pm.turbulence_enabled = true
		pm.turbulence_noise_strength = 0.6 if humo else 0.35
		pm.turbulence_noise_scale = 2.5
		pm.turbulence_influence_min = 0.02
		pm.turbulence_influence_max = 0.08
		var cs := Curve.new()
		cs.add_point(Vector2(0, 0.3))
		cs.add_point(Vector2(1, 1.0))
		var ct := CurveTexture.new()
		ct.curve = cs
		pm.scale_curve = ct
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 0.0))
		gr.set_color(1, Color(1, 1, 1, 0.0))
		gr.add_point(0.15, Color(1, 1, 1, 1.0))
		var gt := GradientTexture1D.new()
		gt.gradient = gr
		pm.color_ramp = gt
		gp.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.1, 0.1) if humo else Vector2(0.2, 0.2)
		var m := StandardMaterial3D.new()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = interior._halo_tex()
		m.albedo_color = Color(0.6, 0.6, 0.6, 0.45) if humo else Color(0.9, 0.9, 0.9, 0.4)
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		q.material = m
		gp.draw_pass_1 = q
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gp.position = p
		gp.emitting = false
		add_child(gp)
		_humos.append({"nodo": gp, "p": p})

func _humos_tick(pos: Vector3) -> void:
	for h in _humos:
		var cerca: bool = (h["p"] as Vector3).distance_to(pos) < 12.0
		var gp: GPUParticles3D = h["nodo"]
		if gp.emitting != cerca:
			gp.emitting = cerca
		gp.visible = cerca

# ================================================================== pisadas de barro
func _crear_huellas(lista: Array) -> void:
	if lista.is_empty():
		return
	var tex: Texture2D = load(D + "texturas/huella_barro.png") if ResourceLoader.exists(D + "texturas/huella_barro.png") else null
	var q := QuadMesh.new()
	q.size = Vector2(0.125, 0.31)
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if OS.get_environment("GW_DEP_HUELLAS") != "":
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = null
		m.albedo_color = Color(1, 0, 0)
	q.material = m
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = lista.size()
	for i in lista.size():
		var h: Array = lista[i]
		# (el QuadMesh tumbado tiene su largo a lo ancho: un cuarto de vuelta más)
		var b := Basis(Vector3.UP, float(h[3]) + PI * 0.5)
		if int(h[6]) == 0:
			b = b * Basis.from_scale(Vector3(-1, 1, 1))
		mm.set_instance_transform(i, Transform3D(b, Vector3(float(h[0]), float(h[1]), float(h[2]))))
		mm.set_instance_color(i, Color(1, 1, 1, float(h[4])))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.layers = GwInterior.CAPA_MUEBLES
	mmi.name = "PisadasBarro"
	mmi.ignore_occlusion_culling = true
	print("GW pisadas: %d · caja %s" % [mm.instance_count, mm.get_aabb()])
	add_child(mmi)

# ================================================================== sonidos de la casa
func _sonidos_tick(pos: Vector3, dentro: bool, delta: float) -> void:
	if not dentro or gw.ambiente and gw.ambiente.calla():
		return
	_t_sonido -= delta
	if _t_sonido > 0.0:
		return
	_t_sonido = rng.randf_range(8.0, 19.0)
	var lv := interior.planta_de(pos.y)
	var opciones := ["golpes", "puerta", "viento", "tuberia"]
	# en la historia no se oye a nadie que no esté ahí: los pasos de arriba son siempre los suyos
	var jg0 = get_parent()
	if jg0 and jg0.get("terror") != null and jg0.terror.en_historia():
		_sonido(["puerta", "viento", "tuberia"][rng.randi() % 3], pos, false)
		return
	if lv in ["-1", "0", "1"]:
		opciones.append("pasos_arriba")
	if lv in ["0", "-1"]:
		opciones.append("sotano")
	if rng.randf() < 0.15:
		opciones.append("lejos")
	_sonido(opciones[rng.randi() % opciones.size()], pos, false)

func _sonido(que: String, pos: Vector3, fuerte: bool) -> void:
	var lado := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized()
	match que:
		"golpes":
			ZarekSonido.en(self, "golpes", pos + lado * rng.randf_range(3.5, 6.0) + Vector3(0, 1.3, 0), -4.0 if fuerte else -12.0, 20.0, rng.randf_range(0.85, 1.05))
		"puerta":
			var pt := _puerta_cerca(pos, 4.0, 14.0)
			ZarekSonido.en(self, "puerta_crujido", pt, -8.0 if fuerte else -14.0, 18.0, rng.randf_range(0.85, 1.0))
		"viento":
			if not _cortinas.is_empty():
				var c: Dictionary = _cortinas[rng.randi() % _cortinas.size()]
				if (c["pos"] as Vector3).distance_to(pos) < 14.0:
					ZarekSonido.en(self, "viento", c["pos"], -14.0, 14.0, rng.randf_range(0.8, 1.0))
		"tuberia":
			# el agua que baja por una tubería dentro de la pared (gorgoteo), o un golpe de metal en las cañerías
			if ZarekSonido.hay("gw_tuberia") and rng.randf() < 0.6:
				ZarekSonido.en(self, "gw_tuberia", pos + lado * 2.5 + Vector3(0, 1.2, 0), -9.0, 14.0, rng.randf_range(0.85, 1.0))
			else:
				ZarekSonido.en(self, "impacto_metal", pos + lado * 3.0 + Vector3(0, 2.4, 0), -16.0, 14.0, rng.randf_range(0.45, 0.6))
		"pasos_arriba":
			_pasos(pos + Vector3(0, 3.6, 0) + lado * 2.0, -lado.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)), 8 if fuerte else 5, -4.0 if fuerte else -11.0)
		"sotano":
			ZarekSonido.en(self, "madre_gime", pos + Vector3(0, -3.5, 0) + lado * 4.0, -12.0 if fuerte else -20.0, 22.0, rng.randf_range(0.8, 0.95))
		"lejos":
			ZarekSonido.en(self, ["portazo", "golpes"][rng.randi() % 2], pos + lado * rng.randf_range(14.0, 20.0), -16.0, 30.0, rng.randf_range(0.85, 1.0))

func _pasos(desde: Vector3, dir: Vector3, n: int, db: float) -> void:
	for k in n:
		get_tree().create_timer(0.55 * k + rng.randf_range(0.0, 0.06)).timeout.connect(func():
			ZarekSonido.en(self, "paso_madera", desde + dir * 0.65 * k, db, 18.0, rng.randf_range(0.8, 0.95)))

func _puerta_cerca(pos: Vector3, dmin: float, dmax: float) -> Vector3:
	var lv := interior.planta_de(pos.y)
	var mejor := pos + Vector3(dmin, 1.0, 0)
	var bd := 999.0
	for p in _puertas:
		if String(p["lv"]) != lv:
			continue
		var a: Array = p["a"]
		var q := Vector3(float(a[0]), float(p["y"]) + 1.0, float(a[1]))
		var d := q.distance_to(pos)
		if d > dmin and d < dmax and absf(d - (dmin + dmax) * 0.5) < bd:
			bd = absf(d - (dmin + dmax) * 0.5)
			mejor = q
	return mejor

# ================================================================== sucesos
var dirigido := false   # con GwTerror, el director de miedo decide cuándo pasa cada cosa

func _sucesos_tick(pos: Vector3, cam: Camera3D, dentro: bool, sala: String, delta: float) -> void:
	_mecer_tick(delta)
	_sombra_tick(delta)
	if dirigido:
		return
	if not dentro and _forzado == "":
		return
	_t_suceso -= delta
	if _t_suceso > 0.0:
		return
	_t_suceso = rng.randf_range(35.0, 75.0)
	var lista := ["caer", "luces", "sombra", "mecedora", "radio", "pasos", "portazo", "golpes"]
	if _forzado != "":
		lista = [_forzado]
		_forzado = ""
	lista.shuffle()
	for s in lista:
		if _suceso(s, pos, cam, sala):
			sucesos_hechos.append(s)
			print("GW suceso: %s (%s)" % [s, sala])
			var jg = get_parent()
			if jg and jg.get("evan") != null:
				jg.evan.asustar(0.6)
			return
	_t_suceso = 12.0   # no se pudo ninguno aquí: se vuelve a intentar pronto

func _suceso(que: String, pos: Vector3, cam: Camera3D, sala: String) -> bool:
	var f := -cam.global_transform.basis.z
	match que:
		"caer":
			return _caer(pos, f)
		"luces":
			return interior.parpadear(sala, 2.2)
		"sombra":
			return _sombra_cruza(cam)
		"mecedora":
			for n in _mecedoras:
				var nd := n as Node3D
				if nd.is_visible_in_tree() and nd.global_position.distance_to(pos) < 12.0 and absf(nd.global_position.y - pos.y) < 2.0:
					_mecer[nd] = {"t": 0.0, "base": nd.rotation, "ult": 0.0}
					return true
			return false
		"radio":
			if _radio and _radio.global_position.distance_to(pos) < 12.0 and absf(_radio.global_position.y - pos.y) < 2.5:
				var s := ZarekSonido.en(self, "estatica", _radio.global_position + Vector3(0, 0.2, 0), -4.0, 18.0)
				get_tree().create_timer(rng.randf_range(3.0, 5.0)).timeout.connect(func():
					if is_instance_valid(s):
						s.stop()
						s.queue_free())
				return true
			return false
		"pasos":
			if interior.planta_de(pos.y) in ["2", "-2"]:
				return false
			_sonido("pasos_arriba", pos, true)
			return true
		"portazo":
			ZarekSonido.en(self, "portazo", _puerta_cerca(pos, 5.0, 12.0), -2.0, 30.0)
			return true
		"golpes":
			_sonido("golpes", pos, true)
			return true
	return false

const CAEN := [["obj_old_book", "impacto_libro"], ["obj_old_book_3", "impacto_libro"], ["coti_wine_bottle", "rotura_vidrio"],
	["vict_cup___saucer", "rotura_ceramica"], ["obj_floral_vase", "rotura_ceramica"], ["coti_small_bottle", "rotura_vidrio"]]
## Algo se cae de una mesa o una cómoda cerca de ti, por la espalda o de lado (lo oyes y al girarte está en el suelo).
func _caer(pos: Vector3, f: Vector3) -> bool:
	var mejor: Array = []
	var bd := 99.0
	for t in _tapas:
		var c := Vector3(float(t[2]), float(t[3]), float(t[4]))
		var d := c.distance_to(pos)
		if d < 2.0 or d > 8.0 or absf(c.y - pos.y) > 2.2:
			continue
		var visto := f.dot((c - pos).normalized())
		var s := d + (6.0 if visto > 0.5 else 0.0)
		if s < bd:
			bd = s
			mejor = t
	if mejor.is_empty():
		return false
	var cual: Array = CAEN[rng.randi() % CAEN.size()]
	var ruta := ""
	for carpeta in ["zarek/objetos", "zarek/muebles"]:
		if ResourceLoader.exists("res://%s/%s.glb" % [carpeta, cual[0]]):
			ruta = "res://%s/%s.glb" % [carpeta, cual[0]]
	if ruta == "":
		return false
	var th := float(mejor[5])
	var borde := Vector3(sin(th), 0, cos(th)) * float(mejor[7]) * 0.5
	var p := Vector3(float(mejor[2]), float(mejor[3]) + 0.06, float(mejor[4])) + borde
	var cuerpo := RigidBody3D.new()
	cuerpo.mass = 0.6
	cuerpo.continuous_cd = true
	cuerpo.contact_monitor = true
	cuerpo.max_contacts_reported = 2
	cuerpo.collision_layer = 0
	cuerpo.collision_mask = 1
	add_child(cuerpo)
	cuerpo.global_position = p
	var mdl: Node3D = (load(ruta) as PackedScene).instantiate()
	cuerpo.add_child(mdl)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.12, 0.08, 0.12)
	cs.shape = bx
	cs.position.y = 0.04
	cuerpo.add_child(cs)
	cuerpo.apply_central_impulse(borde.normalized() * 0.9 + Vector3(0, 0.6, 0))
	cuerpo.apply_torque_impulse(Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05)))
	var sono := [false]
	cuerpo.body_entered.connect(func(_b):
		if not sono[0]:
			sono[0] = true
			ZarekSonido.en(self, cual[1], cuerpo.global_position, 0.0, 24.0))
	_caidos.append(cuerpo)
	if _caidos.size() > 8:
		(_caidos.pop_front() as Node).queue_free()
	return true

func _mecer_tick(delta: float) -> void:
	for n in _mecer.keys():
		var m: Dictionary = _mecer[n]
		var nd := n as Node3D
		if not is_instance_valid(nd):
			_mecer.erase(n)
			continue
		m["t"] = float(m["t"]) + delta
		var t: float = m["t"]
		var amp := 0.11 * exp(-t * 0.25)
		var ang := amp * sin(t * TAU / 1.25)
		nd.rotation = m["base"]
		nd.rotate_object_local(Vector3(1, 0, 0), ang)
		if sin(t * TAU / 1.25) > 0.95 and t - float(m["ult"]) > 0.9:
			m["ult"] = t
			ZarekSonido.en(self, "crujido", nd.global_position + Vector3(0, 0.3, 0), -10.0 + amp * 20.0, 14.0, rng.randf_range(1.1, 1.3))
		if t > 12.0:
			nd.rotation = m["base"]
			_mecer.erase(n)

## Una figura cruza al fondo de lo que miras (entre 6 y 11 m): no una silueta plana, sino la madre de verdad
## (su modelo y su manera de andar), oscurecida como alguien en penumbra, a paso de persona. Sale de detrás
## de un muro o del marco de una puerta y se mete detrás de otro; solo donde hay paso libre (no atraviesa nada).
## Si te acercas, ya no está.
func _sombra_cruza(cam: Camera3D) -> bool:
	if juego_vive():
		return false      # ella es una sola y está en su sitio
	if _figura == null:
		_figura = figura_oscura()
		if _figura == null:
			return false
		add_child(_figura)
		_figura.visible = false
	var o := cam.global_position
	var f := -cam.global_transform.basis.z
	f.y = 0.0
	if f.length() < 0.1:
		return false
	f = f.normalized()
	var lado := f.cross(Vector3.UP).normalized()
	var espacio := get_world_3d().direct_space_state
	for d in [11.0, 9.0, 7.5, 6.0]:
		var c: Vector3 = o + f * d
		if not espacio.intersect_ray(PhysicsRayQueryParameters3D.create(o, c, 1)).is_empty():
			continue
		var abajo := espacio.intersect_ray(PhysicsRayQueryParameters3D.create(c, c - Vector3(0, 3.2, 0), 1))
		if abajo.is_empty():
			continue
		var suelo: Vector3 = abajo["position"]
		# en tu planta (los ojos van ~1,6 m sobre el suelo)
		if absf(suelo.y - (o.y - 1.6)) > 1.0:
			continue
		for sg in [1.0, -1.0]:
			var fin_p := _punto_oculto(o, suelo, lado * sg, espacio)
			if fin_p == Vector3.INF:
				continue
			var ini_p := _punto_oculto(o, suelo, -lado * sg, espacio)
			if ini_p == Vector3.INF:
				ini_p = suelo - lado * sg * 1.6
				if not espacio.intersect_ray(PhysicsRayQueryParameters3D.create(suelo + Vector3(0, 1.0, 0), ini_p + Vector3(0, 1.0, 0), 1)).is_empty():
					continue
			_sombra_a = ini_p
			_sombra_b = fin_p
			_sombra_t = 0.0
			_figura.global_position = ini_p
			var dir := (fin_p - ini_p)
			dir.y = 0.0
			_figura.rotation.y = atan2(dir.x, dir.z)
			_figura.visible = true
			_figura_anim("viene")
			ZarekSonido.en(self, "aliento", suelo + Vector3(0, 1.5, 0), -10.0, 16.0)
			return true
	return false

## Desde el centro del paso hacia un lado: el primer sitio donde la figura queda tapada (por un muro o el marco
## de una puerta) con el paso libre hasta allí; INF si no lo hay a menos de 4 m.
func _punto_oculto(o: Vector3, suelo: Vector3, dir: Vector3, espacio: PhysicsDirectSpaceState3D) -> Vector3:
	var s := 0.8
	while s <= 4.0:
		var p := suelo + dir * s
		# el camino hasta ahí, libre a la altura del pecho y de las rodillas
		for h in [1.1, 0.35]:
			if not espacio.intersect_ray(PhysicsRayQueryParameters3D.create(suelo + Vector3(0, h, 0), p + dir * 0.35 + Vector3(0, h, 0), 1)).is_empty():
				return Vector3.INF
		# y con suelo debajo
		if espacio.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 0.6, 0), 1)).is_empty():
			return Vector3.INF
		# ¿ya no se la ve desde tus ojos? (cabeza y hombros tapados)
		var tapada := true
		for h in [1.55, 1.1]:
			if espacio.intersect_ray(PhysicsRayQueryParameters3D.create(o, p + Vector3(0, h, 0), 1)).is_empty():
				tapada = false
		if tapada:
			return p + dir * 0.45
		s += 0.3
	return Vector3.INF

## La madre como figura en penumbra (también la usa greywood.gd en la ventana del archivo).
static func figura_oscura() -> Node3D:
	return GwMadreModelo.figura(true)

func _figura_anim(nombre: String) -> void:
	if _figura:
		(_figura as GwMadreModelo).haz(nombre, 0.0, 1.25 if nombre == "viene" else 0.0)

var pausa_sombra := false   # para las fotos: la figura se queda donde está

func _sombra_tick(delta: float) -> void:
	if _figura == null or not _figura.visible or pausa_sombra:
		return
	_sombra_t += delta
	var largo := _sombra_a.distance_to(_sombra_b)
	var k := _sombra_t * 1.25 / maxf(0.5, largo)
	_figura.global_position = _sombra_a.lerp(_sombra_b, clampf(k, 0.0, 1.0))
	# pasos que crujen, muy suaves
	if fmod(_sombra_t, 0.55) < delta:
		ZarekSonido.en(self, "paso_madera", _figura.global_position + Vector3(0, 0.1, 0), -22.0, 14.0, 0.85)
	var jug: Node3D = get_parent().get("player")
	var cerca := jug != null and jug.global_position.distance_to(_figura.global_position) < 2.5
	if k >= 1.0 or cerca or _sombra_t > 8.0:
		_figura.visible = false

# ================================================================== cada fotograma
func tick(pos: Vector3, cam: Camera3D, dentro: bool, sala: String, delta: float) -> void:
	_t += delta
	_ratas_tick(pos, delta)
	_aviso_ratas(pos, delta)
	_polillas_tick(pos, delta)
	_cortinas_tick(pos, delta)
	_goteras_tick(pos, delta)
	if fmod(_t, 0.5) < delta:
		_humos_tick(pos)
	_sonidos_tick(pos, dentro, delta)
	_sucesos_tick(pos, cam, dentro, sala, delta)

func juego_vive() -> bool:
	var m = get_parent().get("madre")
	return m != null and m.vive
