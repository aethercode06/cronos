class_name GwManos
extends Node
## Las manos de Evan dentro del juego: qué gesto hace con cada cosa que se usa. El cuerpo de los brazos es GwEvanBrazos (evan/evan_brazos.gd); aquí
## se decide qué animación toca, adónde va la mano de verdad (el pomo, la llave en la mesa, el suelo), y se acerca o se agacha a Evan lo que haga
## falta para llegar. Lo que hace el juego no espera a la mano salvo unas décimas (la hoja de la puerta, el interruptor, el disparo del flash).

const TIEMPO_COGER := 1.45          # más deprisa que en las pruebas: en una partida se coge mucho
var juego: Node
var ev: GwEvanBrazos
var raiz: Node3D                     # lo que se esconde (escondites, la madre, un papel…)
var pegada := false
var en_prueba := false               # las pruebas automáticas no esperan a las manos; la de las manos sí
var linterna := 1.0                  # 1 en la mano, 0 guardada en el bolsillo mientras usa las dos manos
var _copia: Node3D                   # la cosa que está cogiendo, en su sitio hasta que cierra los dedos
var _acerca := {}                    # {p, alc, t, hasta}
var _cer := 0                        # la cerilla: 0 nada, 1 en la mano, 2 apagándose
var _t_llama := -1.0
var _tapa := 0.0
var _llamita: MeshInstance3D
var _luz: OmniLight3D
var _luz_mano: OmniLight3D
var _esc := 0.0
var _chorro: MeshInstance3D
var _pide_chorro := 0.0
var _k_chorro := 0.0
var _caido := 0.0
var _t := 0.0
var gestos: GwGestos                 # lo que hace por su cuenta: temblar, apoyarse, limpiarse la cara…
var _atado := {}                     # la silla del taller
var _luego: Array = []               # [segundos que faltan, Callable]
var _oculto: Node3D                  # el cepo de verdad, escondido hasta que lo deja en el suelo

func construir(j: Node) -> void:
	juego = j
	ev = GwEvanBrazos.new()
	juego.player.camera.add_child(ev)
	raiz = ev
	ev.evento.connect(_evento)
	gestos = GwGestos.new()
	gestos.name = "Gestos"
	add_child(gestos)
	gestos.construir(juego, self)
	_haz_llama()

func activas() -> bool:
	return raiz.visible and juego.player.camera.current and (en_prueba or not juego.autotest) and not juego.player.frozen and _atado.is_empty()

## Sin linterna las manos no se ven, salvo mientras hacen algo o están atadas.
func ocupadas() -> bool:
	return gesticula or gestos.apoyado or not _atado.is_empty() or ev.gesto.has("Right") or _cer == 1

## Un modelo suelto, preparado para ir en la mano (lo que se pone en el suelo).
func pieza_de(n: Node3D, derecho := false) -> Node3D:
	juego.add_child(n)
	var c := _copiar(n, derecho)
	n.queue_free()
	if c.is_empty():
		return null
	var w: Node3D = c["n"]
	juego.remove_child(w)
	return w

## Le persiguen o corre: todo a lo bruto, sin pararse.
func _prisa() -> bool:
	var dm = juego.get("damian")
	return juego.player.running or dm != null and dm.visible and dm.estado in [GwDamian.S.PERSIGUE, GwDamian.S.GOLPE]

# ================================================================================================== lo que se hace con el dedo
var gesticula := false               # los brazos van en la cámara del gesto
var _ge := {}

## La vista de un gesto (GwGesto, GwCorte) es otra cámara: los brazos se van con ella, con la derecha en esa postura. `lleva`: lo que tiene en la mano.
var seguido := false
var _ulp := {}                       # dónde estaba cada mano al acabar el gesto anterior
func al_gesto(cam: Camera3D, postura: String, lleva := "", dos := false) -> void:
	if ev == null or not ev.datos.animaciones.has(postura):
		return
	suelta()
	_acerca = {}
	gesticula = true
	_ge = {"p": postura, "t": 1.0 if seguido else 0.0, "lleva": lleva, "dos": dos, "de": _ulp.duplicate() if seguido else {}, "s": 0.0}
	seguido = false
	_muda(cam)
	ev.sosten["Right"] = postura
	if dos:
		ev.sosten["Left"] = postura

func _muda(cam: Camera3D) -> void:
	ev.reparent(cam, false)
	for l in ev.luces:
		(l as Node3D).reparent(cam, false)

## Cada fotograma del gesto: el punto del mundo donde está la mano.
## seg ≥ 0: la postura no corre sola, va a ese segundo (los mangos de la cizalla, según lo cerrados que estén).
func gesto_en(p: Vector3, delta: float, izq := Vector3.INF, seg := -1.0, eje := Vector3.ZERO, eje_i := Vector3.ZERO) -> void:
	if not gesticula:
		return
	ev.ajuste.palma.clear()                 # (la mano que iba a apoyarse en una pared)
	_ge["t"] = float(_ge["t"]) + delta
	_ge["s"] = float(_ge["s"]) + delta
	var ks := smoothstep(0.0, 0.4, float(_ge["s"]))
	if ks < 1.0 and _ge["de"].has("Right") and p != Vector3.INF:
		p = (_ge["de"]["Right"] as Vector3).lerp(p, ks)
	if ks < 1.0 and _ge["de"].has("Left") and izq != Vector3.INF:
		izq = (_ge["de"]["Left"] as Vector3).lerp(izq, ks)
	_ulp = {}
	if p != Vector3.INF:
		_ulp["Right"] = p
	if izq != Vector3.INF:
		_ulp["Left"] = izq
	if p != Vector3.INF:
		ev.a_punto("Right", p, smoothstep(0.12, 0.55, float(_ge["t"])), eje)
	if izq != Vector3.INF:
		ev.a_punto("Left", izq, smoothstep(0.12, 0.55, float(_ge["t"])), eje_i)
	if _ge["lleva"] != "" and ev._que.get("Right", "") != _ge["lleva"] and float(_ge["t"]) > 0.05:
		ev._lleva("Right", _ge["lleva"])
		if _ge["dos"]:
			ev._lleva("Left", _ge["lleva"])
	if seg >= 0.0:
		for a: AnimationPlayer in [ev.anim, ev.anim_d]:
			if a.current_animation == String(_ge["p"]):
				a.speed_scale = 0.0
				a.seek(minf(seg, a.current_animation_length - 0.03), true)

## Dónde tiene cogida la cosa cada mano (el centro del puño), en el mundo.
func puno(l: String) -> Vector3:
	return (ev._hueco[l] as Node3D).global_position

## La muñeca gira con lo que enrosca: el eje, en el mundo.
func tuerce(l: String, eje: Vector3, a: float) -> void:
	ev.ajuste.tuerce[l] = [(ev.esqueleto.global_basis.inverse() * eje).normalized(), a]

func fin_gesto() -> void:
	if not gesticula:
		return
	gesticula = false
	ev.anim.speed_scale = 1.0
	ev.anim_d.speed_scale = 1.0
	if _ge.get("dos", false):
		ev._lleva("Left", "")
		ev.sosten.erase("Left")
		ev.postura = "suelta"
	_ge = {}
	ev.ajuste.fija.clear()
	ev.ajuste.modo.clear()
	ev.ajuste.desde = {}
	ev.ajuste.rueda = {}
	ev.delante = false
	ev.ajuste.tuerce.clear()
	ev.ajuste.eje.clear()
	ev.ajuste._fi.clear()
	ev.sosten.erase("Right")
	ev._lleva("Right", "")
	_muda(juego.player.camera)

func despues(t: float, f: Callable) -> void:
	_luego.append([t, f])

# ================================================================================================== los gestos
## Acercarse a p hasta que la mano llegue: un paso adelante y, si está bajo, agachar la cabeza.
func _ve_a(n: String, p: Vector3, vel: float) -> void:
	var a: Array = ev.datos.animaciones[n].get("alcance", [0.07, -0.15, -0.54, 0.5, 0.7])
	_acerca = {"p": p, "alc": Vector3(a[0], a[1], a[2]).length(), "t": 0.0, "hasta": float(a[4]) / vel + 0.05}

## Tocar algo con la mano (un interruptor, un cajón, un grifo). Devuelve los segundos que tarda en llegar.
func toca(p: Vector3, vel := 2.0) -> float:
	if not activas() or ev.gesto.has("Right"):
		return 0.0
	ev.propia["Right"] = null
	ev.haz("coge", 0.12, vel, p)
	_ve_a("coge", p, vel)
	return 0.50 / vel

## Coger algo: la mano va, cierra los dedos y se lo guarda. Hay que llamarla ANTES de quitar el nodo (se queda con una copia de lo que se ve).
func coger(n: Node3D, p := Vector3.INF) -> void:
	if not activas() or n == null or not is_instance_valid(n) or not n.is_inside_tree():
		return
	var c := _copiar(n)
	if c.is_empty():
		if p != Vector3.INF:
			toca(p)
		return
	if is_instance_valid(_copia):
		_copia.queue_free()
	_copia = c["n"]
	var grande: bool = float(c["l"]) > 0.17
	var an := "coge_grande" if grande else "coge"
	var vel := TIEMPO_COGER * (1.35 if _prisa() else 1.0)
	ev.gesto.erase("Right")
	ev.propia["Right"] = _copia if float(c["l"]) < 0.75 else null
	if float(c["l"]) > 0.3 and float(c["l"]) < 0.75:      # lo largo o ancho, al acercárselo, no le tapa la vista
		var k0 := {}
		for h: Node3D in _copia.get_children():
			k0[h] = h.transform
		var f := clampf(0.3 / float(c["l"]), 0.45, 1.0)
		var de := _copia
		var tw := _copia.create_tween()
		tw.tween_interval(0.35)
		tw.tween_method(func(x: float):
			if is_instance_valid(de):
				for h in k0:
					(h as Node3D).transform = Transform3D(Basis.from_scale(Vector3.ONE * x), Vector3.ZERO) * (k0[h] as Transform3D), 1.0, f, 0.4)
	if float(c["l"]) >= 0.75:      # demasiado grande para la mano: se toca y ya está
		_copia.queue_free()
		_copia = null
	ev.haz(an, 0.12, vel, c["c"])
	_ve_a(an, c["c"], vel)

## Una copia de lo que se ve de n, con el centro en el origen y su lado más largo en Z y el más fino en Y (como la llave y la botella de los agarres).
func _copiar(n: Node3D, derecho := false) -> Dictionary:
	var ms: Array = n.find_children("*", "MeshInstance3D", true, false)
	if n is MeshInstance3D:
		ms.append(n)
	ms = ms.filter(func(m): return (m as MeshInstance3D).mesh != null and (m as MeshInstance3D).is_visible_in_tree())
	if ms.is_empty():
		return {}
	var b := n.global_basis.orthonormalized()
	var inv := Transform3D(b, n.global_position).affine_inverse()
	var ab := AABB()
	for i in ms.size():
		var q: AABB = inv * (ms[i] as MeshInstance3D).global_transform * (ms[i] as MeshInstance3D).mesh.get_aabb()
		ab = q if i == 0 else ab.merge(q)
	var ejes := [[ab.size.x, b.x], [ab.size.y, b.y], [ab.size.z, b.z]]
	ejes.sort_custom(func(x, y): return x[0] < y[0])
	var z: Vector3 = ejes[2][1]
	var y: Vector3 = ejes[0][1]
	# lo que está de pie (una vela, un frasco) se coge de pie
	if derecho or ab.size.y > float(ejes[2][0]) * 0.55:
		z = b.y
		y = b.x if ab.size.x < ab.size.z else b.z
	# la cara y la punta, hacia donde ya miran para el que la coge: que no dé media vuelta en el aire
	if y.dot(Vector3.UP) < 0.0:
		y = -y
	if z.dot(-juego.player.camera.global_basis.z + Vector3.UP * 0.8) < 0.0:
		z = -z
	var c := Transform3D(b, n.global_position) * ab.get_center()
	var w := Node3D.new()
	juego.add_child(w)
	w.global_transform = Transform3D(Basis(y.cross(z), y, z), c)
	for m: MeshInstance3D in ms:
		var k := MeshInstance3D.new()
		k.mesh = m.mesh
		k.material_override = m.material_override
		for s in m.mesh.get_surface_count():
			k.set_surface_override_material(s, m.get_surface_override_material(s))
		k.cast_shadow = m.cast_shadow
		w.add_child(k)
		k.global_transform = m.global_transform
	w.set_meta("sitio", Transform3D.IDENTITY)
	return {"n": w, "c": c, "l": float(ejes[2][0])}

## La puerta: devuelve cuánto tarda en moverse la hoja. `llave` = hay que meter la llave antes.
func puerta(d: Dictionary, abrir: bool, llave: bool) -> float:
	if not activas():
		return 0.0
	ev.gesto.erase("Right")
	var secreta := String(d["k"]) == "secreta"
	if _prisa() or not abrir or secreta or not d.has("pomos"):
		ev.haz("empuja", 0.08, 1.7)
		return 0.24
	var q: Array = d["pomos"][0 if _lado(d) > 0.0 else 1]
	if llave and not d.has("candado_n"):
		var ojo: Node3D = q[1]
		var vel := 1.35
		ev.haz("llave_usa", 0.15, vel, ojo)
		_ve_a("llave_usa", ojo.global_position, vel)
		despues(0.60 / vel, func(): ZarekSonido.en(juego, "gw_clac", ojo.global_position, -8.0, 8.0))
		despues(1.36, func():
			if raiz.visible:
				ev._lleva("Right", "")
				_en_puerta = d
				ev.haz("abre", 0.15, 1.6, q[0])
				_ve_a("abre", (q[0] as Node3D).global_position, 1.6))
		return 1.36 + 0.45
	var vel := 1.6
	_en_puerta = d
	ev.haz("abre", 0.12, vel, q[0])
	_ve_a("abre", (q[0] as Node3D).global_position, vel)
	return 0.45

var _en_puerta := {}
## Una puerta que no se abre: la mano prueba el pomo. Devuelve cuánto tarda en llegar (0 = no va).
func prueba(d: Dictionary) -> float:
	if not activas() or _prisa() or not d.has("pomos") or ev.gesto.get("Right", "") == "prueba":
		return 0.0
	ev.gesto.erase("Right")
	var q: Array = d["pomos"][0 if _lado(d) > 0.0 else 1]
	var vel := 1.25
	ev.haz("prueba", 0.12, vel, q[0])
	_ve_a("prueba", (q[0] as Node3D).global_position, vel)
	return 0.48 / vel

func _lado(d: Dictionary) -> float:
	var h: Dictionary = d["nodos"][0]
	return (juego.player.camera.global_position - (h["piv"] as Node3D).global_position).dot((h["piv"] as Node3D).global_basis.z)

## Un gesto suelto por su nombre (lo que piden otros módulos).
func accion(n: String, vel := 1.0) -> void:
	if not activas():
		return
	var a: String = {"empujar": "empuja", "lanzar": "lanza"}.get(n, n)
	if not ev.datos.animaciones.has(a):
		return
	if n == "lanzar":              # la cosa sale ya: el brazo entra con el tirón
		ev.gesto.erase("Right")
		ev.haz(a, 0.07, 1.15)
		ev.anim_d.seek(0.36, true)
		return
	ev.haz(a, 0.12, vel)

## Vendarse: el antebrazo delante, tres vueltas y apretar. La venda se queda puesta un rato.
var _venda: Node3D
var _t_venda := 0.0
func vendar(T: float) -> void:
	if not activas():
		return
	for l in ["Left", "Right"]:
		ev.gesto.erase(l)
	if _venda == null:
		var sk := ev.esqueleto
		var b := BoneAttachment3D.new()
		sk.add_child(b)
		var h := "mixamorig_LeftForeArmTwist2" if sk.find_bone("mixamorig_LeftForeArmTwist2") >= 0 else "mixamorig_LeftForeArm"
		b.bone_name = h
		_venda = (load("res://greywood/evan/venda_puesta.glb") as PackedScene).instantiate()
		b.add_child(_venda)
		_venda.transform = sk.get_bone_global_rest(sk.find_bone(h)).affine_inverse()
		_tela(_venda)
	_venda.visible = false
	_t_venda = 95.0
	var r: Node3D = (load("res://greywood/evan/venda_rollo.glb") as PackedScene).instantiate()
	_tela(r)
	ev.propia["Right"] = r
	ev.haz("venda", 0.18, float(ev.datos.animaciones["venda"].segundos) / maxf(1.0, T + 0.35))

func _tela(n: Node3D) -> void:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = false
	m.roughness = 0.96
	m.metallic_specular = 0.15
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for q: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		q.material_override = m
	ev._capa(n)

## Comer de la olla: dos bocados.
func comer(p: Vector3) -> void:
	if not activas():
		return
	ev.gesto.erase("Right")
	ev.haz("come", 0.15, 1.1, p)
	_ve_a("come", p, 1.1)

## Beber del grifo con las dos manos. Devuelve lo que tarda en tragar.
func beber(p: Vector3) -> float:
	if not activas():
		return 0.0
	for l in ["Left", "Right"]:
		ev.gesto.erase(l)
	ev.haz("bebe", 0.15, 1.1, p + Vector3(0, 0.04, 0))
	_ve_a("bebe", p, 1.1)
	return 1.95 / 1.1

## Poner una trampa o preparar algo: T = lo que tarda en la partida.
func prepara(id: String, p: Vector3, T: float, modelo: Node3D = null) -> void:
	if not activas():
		if modelo:
			modelo.queue_free()
		return
	var an: String = {"aceite": "vierte", "cuerda": "ata", "latas": "ata", "clavos": "coloca", "cepo": "coloca", "alcohol": "deja", "encierro": "deja",
		"vela": "deja", "luz_vela": "deja", "senuelo": "coloca", "encender": "cerilla", "coctel": "empuja"}.get(id, "coge")
	for l in ["Left", "Right"]:
		ev.gesto.erase(l)
	if an == "deja":
		if modelo:
			var v1 := clampf(1.4 / maxf(0.4, T - 0.1), 0.7, 2.2)
			var t1 := ev.deja(modelo, p + Vector3(0, 0.08, 0), v1)
			_acerca = {"p": p + Vector3(0, 0.08, 0), "alc": 0.56, "t": 0.0, "hasta": t1 + 0.1}
			despues(t1, func():
				if ev.gesto.get("Right", "") == "coge_grande":
					ev._lleva("Right", ""))
		return
	var vel := float(ev.datos.animaciones[an].segundos) / maxf(0.2, T + 0.25)
	if id == "encender":
		vel = 1.05 / T
	elif id == "coctel":
		vel = 1.4
	vel = clampf(vel, 0.6, 2.6)
	if modelo and id == "clavos":      # atravesada de mano a mano, con las puntas hacia arriba
		modelo.set_meta("sitio", Transform3D(Basis(Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)), Vector3.ZERO))
	if an == "coloca" and id != "cepo":
		ev.propia["Right"] = modelo
	elif an == "coge":
		ev.propia["Right"] = null
	elif modelo:
		modelo.queue_free()
	if ev.datos.animaciones[an].has("alcance"):
		ev.haz(an, 0.2, vel, p)
		_ve_a(an, p, vel)
	else:
		ev.haz(an, 0.2, vel)
	if id == "encender":
		despues(T + 0.35, func():
			ev.sosten.erase("Right")
			ev.haz("cerilla_apaga", 0.12, 1.6)
			_t_llama = -1.0)

## Se deja a medias: las manos vuelven a lo suyo.
func suelta() -> void:
	_acerca = {}
	_pide_chorro = 0.0
	for l in ["Left", "Right"]:
		if ev.gesto.has(l):
			ev.gesto.erase(l)
			ev.postura = "suelta"
	ev.propia.clear()

## Dispara la cámara: devuelve cuánto falta para el destello.
func camara() -> float:
	if not activas():
		return 0.0
	for l in ["Left", "Right"]:
		ev.gesto.erase(l)
	var vel := 2.3
	ev.haz("camara", 0.1, vel)
	ev.anim.seek(0.34, true)
	ev.anim_d.seek(0.34, true)
	return (1.33 - 0.34) / vel

func campanilla() -> float:
	if not activas():
		return 0.0
	ev.gesto.erase("Right")
	ev.haz("campanilla", 0.12, 1.35)
	return 0.41 / 1.35

## Se lo quita de encima con los dos brazos. Devuelve cuánto tarda en darle.
func empellon() -> float:
	if gesticula or not _atado.is_empty():
		return 0.0
	suelta()
	ev.haz("empellon", 0.06, 1.0)
	if not juego.flash.visible:
		ev._lleva("Left", "")
	return 0.24

## Un golpe: las manos saltan y tardan en volver a su sitio.
func golpeada() -> void:
	ev._vgiro += Vector2(randf_range(-1.6, 1.6), -1.9)
	ev._giro += Vector2(randf_range(-0.05, 0.05), -0.05)

func _evento(n: String) -> void:
	if gestos:
		gestos.evento(n)
	match n:
		"pomo":
			if not _en_puerta.is_empty() and juego.puertas:
				juego.puertas.pomo(_en_puerta, "gira", 1.5)
			_en_puerta = {}
		"raspa":
			ZarekSonido.en(juego, "cerilla", juego.player.camera.global_position + Vector3(0, -0.3, 0), -4.0, 8.0)
		"prende":
			_t_llama = 0.0
		"apaga":
			_t_llama = -1.0
		"vierte":
			_pide_chorro = 1.0
			_caido = 0.0
		"cierra":
			_pide_chorro = 0.0
		"vuelta":
			ZarekSonido.en(juego, "impacto_tela", juego.player.camera.global_position + Vector3(0, -0.3, 0), -16.0, 5.0, randf_range(1.4, 1.7))
			if _venda and not _venda.visible:
				_venda.visible = true
		"aprieta":
			ZarekSonido.en(juego, "impacto_tela", juego.player.camera.global_position + Vector3(0, -0.3, 0), -9.0, 5.0, 1.1)
			ev._lleva("Right", "")
			golpeada()
		"venda_rollo":
			ev._lleva("Right", "llave")
		"traga":
			ZarekSonido.en(juego, "traga" if ZarekSonido.hay("traga") else "impacto_tela", juego.player.camera.global_position, -14.0, 4.0, 0.8)
		"puesto":
			if is_instance_valid(_oculto):
				_oculto.visible = true
			_oculto = null
		"suelta_dcha", "suelta_izq":
			var l := "Right" if n == "suelta_dcha" else "Left"
			if _atado.has("cuerdas"):
				_atado["cuerdas"][l]["cae"] = true

## El cepo de verdad no se ve en el suelo hasta que la mano lo suelta.
func esconde_hasta_poner(n: Node3D) -> void:
	if not activas() or n == null:
		return
	_oculto = n
	n.visible = false
	despues(1.6, func():
		if is_instance_valid(n):
			n.visible = true)

# ================================================================================================== cada fotograma
func tick(delta: float) -> void:
	_t += delta
	for i in range(_luego.size() - 1, -1, -1):
		_luego[i][0] -= delta
		if _luego[i][0] <= 0.0:
			var f: Callable = _luego[i][1]
			_luego.remove_at(i)
			f.call()
	var pl: AetherPlayerFP = juego.player
	_acerca_tick(delta, pl)
	_cerilla_tick(delta)
	gestos.tick(delta)
	ev.exposicion = juego.env.tonemap_exposure if juego.env else 1.35
	var cl := 1.0
	if juego.luz and juego.luz.hay and juego._dentro and not juego.flash.visible:
		cl = clampf(0.16 + juego.interior.luz_en(juego.player.camera.global_position) * 0.75 + _luz.light_energy, 0.16, 1.0)
	ev.claro = lerpf(ev.claro, cl, 0.08)
	ev.guardada = not juego.flash.visible and not gesticula
	ev.oculta_izq = gestos.tapando
	ev.tick(delta, pl)
	var q := 1.0 if ev._que.get("Left", "") == "linterna" or juego.partida and juego.partida.relato and juego.partida.relato.gesto and juego.partida.relato.gesto.apoyada else 0.0
	linterna = move_toward(linterna, q, delta * 7.0)
	_dibuja_chorro(delta)
	if _t_venda > 0.0:
		_t_venda -= delta
		if _t_venda <= 0.0 and _venda:
			_venda.visible = false
	_atado_tick(delta)

func _acerca_tick(delta: float, pl: AetherPlayerFP) -> void:
	if _acerca.is_empty():
		pl.inclina = move_toward(pl.inclina, 0.0, delta * 1.9)
		return
	_acerca["t"] = float(_acerca["t"]) + delta
	if float(_acerca["t"]) > float(_acerca["hasta"]) or not raiz.visible:
		_acerca = {}
		return
	var ojo := pl.camera.global_position
	var v: Vector3 = (_acerca["p"] as Vector3) - ojo
	# si lo que toca queda casi fuera de la vista, la mirada va un poco hacia ello (sin discutirle el dedo al jugador)
	if not _prisa() and pl._look_suave.length() < 0.5:
		var rumbo := wrapf(atan2(-v.x, -v.z) - pl._yaw, -PI, PI)
		var cab := asin(clampf(v.normalized().y, -1.0, 1.0)) - pl._pitch
		var k := minf(1.0, delta * 5.0)
		var dy := signf(rumbo) * maxf(0.0, absf(rumbo) - 0.36) * k
		var dp := signf(cab) * maxf(0.0, absf(cab) - 0.26) * k
		if absf(dy) + absf(dp) > 0.0001:
			pl.set_look(pl._yaw + dy, clampf(pl._pitch + dp, -1.3, 1.3))
	var falta := v.length() - float(_acerca["alc"]) - 0.02
	if falta <= 0.0:
		return
	var d := v.normalized() * falta
	if d.y < 0.0 and not pl.altura_fija and not _prisa():
		pl.inclina = minf(1.0 if not pl.crouching else 0.35, pl.inclina - d.y * minf(1.0, delta * 7.0))
	var h := Vector3(d.x, 0, d.z)
	if h.length() > 0.01 and pl.move_override.length() < 0.3 and Input.get_vector("left", "right", "up", "down").length() < 0.3 and not pl.altura_fija:
		pl.move_and_collide(h * minf(1.0, delta * 7.0))

# ================================================================================================== la cerilla
func _haz_llama() -> void:
	_luz = OmniLight3D.new()
	_luz.light_color = Color(1.0, 0.62, 0.3)
	_luz.omni_range = 6.5
	_luz.light_energy = 0.0
	_luz.visible = false
	_luz.light_cull_mask = 0xFFFFF & ~(1 << 19)      # a los brazos, a un palmo, los quemaría: llevan la suya
	juego.add_child(_luz)
	_luz_mano = OmniLight3D.new()
	_luz_mano.light_color = Color(1.0, 0.60, 0.30)
	_luz_mano.omni_range = 0.9
	_luz_mano.omni_attenuation = 0.7
	_luz_mano.light_cull_mask = 1 << 19
	_luz_mano.light_energy = 0.0
	_luz_mano.visible = false
	juego.add_child(_luz_mano)
	_llamita = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(0.019, 0.039)
	_llamita.mesh = qm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_fog = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_texture = load("res://greywood/evan/llama_cerilla.png")
	m.albedo_color = Color(2.2, 2.2, 2.2)
	_llamita.material_override = m
	_llamita.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_llamita.ignore_occlusion_culling = true
	_llamita.visible = false
	juego.add_child(_llamita)
	ev.esqueleto.skeleton_updated.connect(_pon_llama)

func _cerilla_tick(delta: float) -> void:
	var pa = juego.get("partida")
	var quiere: bool = pa != null and pa._t_cerilla > 0.0
	if quiere and _cer != 1:
		_cer = 1
		_t_llama = -1.0
		if activas():
			for l in ["Left", "Right"]:
				ev.gesto.erase(l)
			ev.haz("cerilla", 0.15, 1.7)
		else:
			_t_llama = 0.0
	elif not quiere and _cer == 1:
		_cer = 0
		ev.sosten.erase("Right")
		_t_llama = -1.0
		if activas() and not ev.gesto.has("Right"):
			ev.haz("cerilla_apaga", 0.1, 1.3)
	elif _cer == 1 and _t_llama >= 0.0 and not ev.gesto.has("Right"):
		ev.sosten["Right"] = "cerilla_quieta"
	if _t_llama >= 0.0:
		_t_llama += delta
	var k := clampf(_t_llama / 0.10, 0.0, 1.0) if _t_llama >= 0.0 else 0.0
	var pico := 1.0 + 1.6 * exp(-_t_llama * 5.0) if _t_llama >= 0.0 else 0.0      # al prender da un fogonazo y se calma
	var tiem := 1.0 + 0.10 * sin(_t_llama * 23.0) * sin(_t_llama * 7.3) + 0.05 * sin(_t_llama * 41.0)
	var queda := clampf(pa._t_cerilla * 1.5, 0.25, 1.0) if quiere else 1.0
	# la otra mano, hecha cuenco detrás de la llama
	var tapa: bool = quiere and pa.protege and _cer == 1 and _t_llama >= 0.0
	if tapa:
		ev.sosten["Left"] = "protege"
	elif ev.sosten.get("Left", "") == "protege":
		ev.sosten.erase("Left")
	_tapa = move_toward(_tapa, 1.0 if tapa else 0.0, delta * 4.0)
	if pa != null:
		var soplo: float = pa.viento_llama
		tiem *= 1.0 - 0.45 * soplo * (0.6 + 0.4 * sin(_t * 37.0))
	_luz.omni_range = lerpf(6.5, 4.0, _tapa)
	_luz.light_energy = 1.7 * k * pico * tiem * queda * (1.0 - 0.35 * _tapa)
	_luz.visible = k > 0.0
	_luz_mano.light_energy = (0.30 + 0.16 * _tapa) * k * pico * tiem * queda
	_luz_mano.visible = k > 0.0 and raiz.visible
	_esc = k * (0.8 + 0.35 * pico * 0.5) * tiem * (0.45 + 0.55 * queda)
	_llamita.visible = k > 0.0 and raiz.visible and ev._que.get("Right", "") == "cerilla"

## La llama va en la punta de la cerilla en cuanto el esqueleto se coloca (si no, se quedaba un fotograma atrás al sacudirla).
func _pon_llama() -> void:
	if not _luz.visible:
		return
	var pl: AetherPlayerFP = juego.player
	var pa = juego.get("partida")
	var punta: Vector3 = ev._hueco["Right"].to_global(Vector3(0.0015, -0.001, 0.031))
	var x: Vector3 = pl.camera.global_basis.x
	# el aire la tumba al andar; cuando ella está cerca, se inclina sin que haya aire
	var tumba: float = maxf(pa._cerca * (0.35 if pa.protege else 1.0), pa.viento_llama * 1.5) if pa != null else 0.0
	var arriba := (Vector3.UP - Vector3(pl.velocity.x, 0, pl.velocity.z) * 0.10 + x * 0.9 * tumba).normalized()
	_llamita.global_basis = Basis(x, arriba, x.cross(arriba)).orthonormalized().scaled(Vector3.ONE * maxf(0.01, _esc))
	_llamita.global_position = punta + arriba * 0.0150 * _esc
	_luz.global_position = punta + Vector3(0, 0.04, 0) - pl.camera.global_basis.z * 0.05
	_luz_mano.global_position = punta + Vector3(0, 0.09, 0) - pl.camera.global_basis.z * 0.03

# ================================================================================================== el chorro de aceite
func _dibuja_chorro(delta: float) -> void:
	_k_chorro = move_toward(_k_chorro, _pide_chorro, delta * 5.0)
	if _k_chorro <= 0.02 or not ev._cosa.has("Right") or ev._que.get("Right", "") != "bidon" or not raiz.visible:
		if _chorro:
			_chorro.visible = false
		return
	if _chorro == null:
		_chorro = MeshInstance3D.new()
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.09, 0.06, 0.02)
		m.roughness = 0.06
		m.metallic_specular = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_chorro.material_override = m
		_chorro.layers = 1 | (1 << 19)
		juego.add_child(_chorro)
	_chorro.visible = true
	_caido = minf(1.0, _caido + delta * 3.0)
	var c: Node3D = ev._cosa["Right"].get_child(0)
	var boca := c.to_global(Vector3(0.150, 0.432, -0.047))
	var eje := (c.global_basis * Vector3(0.75, 0.65, 0)).normalized()
	var v := Vector3(eje.x, minf(0.0, eje.y) - 0.1, eje.z) * 0.45
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var antes: Array = []
	var u: Vector3 = juego.player.camera.global_basis.x
	var w := u.cross(Vector3.UP).normalized()
	for i in 22:
		var t := i * 0.028 * _caido
		var p := boca + v * t + Vector3(0, -4.9 * t * t, 0) + u * sin(t * 40.0 - _t * 26.0) * 0.004 * t * 6.0
		var r := (0.010 / sqrt(1.0 + t * 7.0)) * _k_chorro * (1.0 + 0.25 * sin(t * 60.0 - _t * 40.0))
		var f: Array = []
		for j in 7:
			var a := TAU * j / 6.0
			var n := u * cos(a) + w * sin(a)
			f.append([p + n * r, n])
		if not antes.is_empty():
			for j in 6:
				for q: Array in [antes[j], f[j], f[j + 1], antes[j], f[j + 1], antes[j + 1]]:
					st.set_normal(q[1])
					st.add_vertex(q[0])
		antes = f
	_chorro.mesh = st.commit()
	_chorro.global_transform = Transform3D.IDENTITY

# ================================================================================================== atado en el taller
func atar() -> void:
	desatar(true)
	suelta()
	_luego.clear()
	var yaw := 0.5
	var t := GwPartida.TALLER
	var ojos := t + Vector3(0, 1.17, 0)
	var s: Node3D = (load("res://greywood/evan/silla_brazos.glb") as PackedScene).instantiate()
	juego.add_child(s)
	s.global_transform = Transform3D(Basis(Vector3.UP, yaw + PI), t)
	var piernas: Array = []
	for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		var es_silla := m.name.contains("silla")
		var q := StandardMaterial3D.new()
		var ruta := "res://zarek/texturas/Wood094/" if es_silla else "res://zarek/texturas/Fabric028/"
		q.albedo_texture = load(ruta + "color.jpg")
		q.albedo_color = Color(0.24, 0.23, 0.23) if es_silla else Color(0.30, 0.36, 0.48)
		q.normal_enabled = true
		q.normal_texture = load(ruta + "normal.jpg")
		q.roughness_texture = load(ruta + "rough.jpg")
		q.roughness = 1.0
		q.metallic_specular = 0.2
		m.material_override = q
		m.layers = 1 << 19
		m.ignore_occlusion_culling = true
		if not es_silla:
			piernas.append(m)
	ev.ancla = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-40.0), yaw, 0)), ojos)
	ev.sosten = {"Left": "atado", "Right": "atado"}
	ev.gesto.clear()
	_atado = {"silla": s, "piernas": piernas, "cuerdas": {}, "fin": false}
	for l in ["Left", "Right"]:
		ev._lleva(l, "")
		var a := ev.anim if l == "Left" else ev.anim_d
		a.play("atado", 0.0)
		a.advance(0.0)
		var h: Transform3D = (ev.ancla as Transform3D) * ev._base * (ev.global_transform.affine_inverse() * ev.esqueleto.global_transform) * ev.esqueleto.get_bone_global_pose(ev.esqueleto.find_bone("mixamorig_%sHand" % l))
		var c: Node3D = (load("res://greywood/evan/ligadura.glb") as PackedScene).instantiate()
		juego.add_child(c)
		var esp := Vector3(-1, 1, 1) if l == "Right" else Vector3.ONE
		c.global_transform = Transform3D(Basis(Vector3.UP, yaw + PI) * Basis.from_scale(esp), h.origin + Basis(Vector3.UP, yaw) * Vector3(0, 0, 0.022))
		for m: MeshInstance3D in c.find_children("*", "MeshInstance3D", true, false):
			m.layers = 1 << 19
			m.ignore_occlusion_culling = true
			var q := StandardMaterial3D.new()
			q.vertex_color_use_as_albedo = true
			q.roughness = 0.95
			q.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.material_override = q
		_atado["cuerdas"][l] = {"n": c, "v": Vector3.ZERO, "cae": false, "p": c.global_position, "m": h.origin}

func tiron() -> void:
	if _atado.is_empty() or _atado["fin"]:
		return
	if not ev.gesto.has("Right") or ev.anim_d.current_animation_position > 0.3:
		ev.haz("tira", 0.06)

## Se suelta: devuelve lo que tarda en levantarse.
func soltarse() -> float:
	if _atado.is_empty() or juego.autotest and not en_prueba:
		desatar(false)
		return 0.0
	_atado["fin"] = true
	ev.gesto.clear()
	ev.haz("se_suelta", 0.1, 1.7)
	despues(3.2 / 1.7, func(): desatar(false))
	return 3.2 / 1.7

## Fin: la silla se queda, las piernas de Evan ya no están sentadas. `todo` = se quita también la silla (va a poner otra).
func desatar(todo: bool) -> void:
	ev.ancla = null
	if _atado.is_empty():
		return
	ev.sosten.clear()
	ev.gesto.clear()
	ev.postura = "suelta"
	for m in _atado["piernas"]:
		if is_instance_valid(m):
			m.visible = false
	for m: MeshInstance3D in (_atado["silla"] as Node3D).find_children("*", "MeshInstance3D", true, false):
		m.layers = 1
	for l in _atado["cuerdas"]:
		for m: MeshInstance3D in (_atado["cuerdas"][l]["n"] as Node3D).find_children("*", "MeshInstance3D", true, false):
			m.layers = 1
	if is_instance_valid(_silla_vieja):
		_silla_vieja.queue_free()
	_silla_vieja = _atado["silla"]
	for l in _atado["cuerdas"]:
		(_atado["cuerdas"][l]["n"] as Node3D).reparent(_silla_vieja)
	if todo:
		_silla_vieja.queue_free()
	_atado = {}
var _silla_vieja: Node3D

func _atado_tick(delta: float) -> void:
	if _atado.is_empty():
		return
	for l in _atado["cuerdas"]:
		var q: Dictionary = _atado["cuerdas"][l]
		if not q["cae"] and q["v"] == Vector3.ZERO:      # la cuerda cede lo que tira la muñeca
			var w: Vector3 = (ev.esqueleto.global_transform * ev.esqueleto.get_bone_global_pose(ev.esqueleto.find_bone("mixamorig_%sHand" % l))).origin - (q["m"] as Vector3)
			(q["n"] as Node3D).global_position = (q["p"] as Vector3) + w.limit_length(0.022) * 0.9 + Vector3(0, 0.003, 0)
		if q["cae"]:
			q["v"] = (q["v"] as Vector3) + Vector3(0, -9.8, 0) * delta
			var n: Node3D = q["n"]
			n.global_position += ((q["v"] as Vector3) + n.global_basis.x.normalized() * 0.5) * delta
			n.rotate_object_local(Vector3.BACK, -3.0 * delta)
			if n.global_position.y < GwPartida.TALLER.y + 0.03:
				n.global_position.y = GwPartida.TALLER.y + 0.03
				q["cae"] = false
