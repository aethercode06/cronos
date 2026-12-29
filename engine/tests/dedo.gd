extends Node
class_name PruebaDedo
## Hace los gestos (gesto.gd) como los haría una persona, con eventos de verdad: «dedo» (pantalla táctil), «raton» o «teclas» (teclado).
var g: GwGesto
var modo := "dedo"
var _p := Vector2.ZERO
var _ab := false
var _k := {}
var t := 0.0

func _vs() -> Vector2:
	return get_viewport().get_visible_rect().size

func _pulsa(si: bool, p: Vector2) -> void:
	if si == _ab:
		return
	_ab = si
	_p = p
	var q: Vector2 = get_viewport().get_final_transform() * p
	if si and modo != "teclas" and g and g.juego.touch and g.juego.touch._on_button(p):      # en el teléfono ese toque sería del botón
		print("RE FALLO hay un botón encima de lo que se toca: ", p.round(), " ", g._g.get("txt", ""))
	if modo == "raton":
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = si
		e.position = q
		e.global_position = q
		Input.parse_input_event(e)
	else:
		var e := InputEventScreenTouch.new()
		e.pressed = si
		e.position = q
		Input.parse_input_event(e)

func _mueve(p: Vector2) -> void:
	var f := get_viewport().get_final_transform()
	var r := p - _p
	_p = p
	if modo == "raton":
		var e := InputEventMouseMotion.new()
		e.position = f * p
		e.global_position = f * p
		e.relative = f.basis_xform(r)
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if _ab else 0
		Input.parse_input_event(e)
	elif _ab:
		var e := InputEventScreenDrag.new()
		e.position = f * p
		e.relative = f.basis_xform(r)
		Input.parse_input_event(e)

func _tecla(c: int, si: bool) -> void:
	if bool(_k.get(c, false)) == si:
		return
	_k[c] = si
	var e := InputEventKey.new()
	e.physical_keycode = c
	e.keycode = c
	e.pressed = si
	Input.parse_input_event(e)

func _suelta() -> void:
	_pulsa(false, _p)
	for c in _k:
		_tecla(c, false)

## Acaba el gesto que esté abierto. Devuelve los segundos, o −1.
func haz(tope := 90.0) -> float:
	t = 0.0
	var id0: Dictionary = g._g
	var tt := 0.0
	while g.abierto and tt < tope:
		if not is_same(g._g, id0):
			_suelta()
			id0 = g._g
			t = 0.0
			await get_tree().process_frame
			continue
		if t > 0.65:
			_uno(get_process_delta_time())
		await get_tree().process_frame
		t += get_process_delta_time()
		tt += get_process_delta_time()
	_suelta()
	await get_tree().process_frame
	return tt if not g.abierto else -1.0

var _s := 0.0
var _obj := {}
func _uno(d: float) -> void:
	if OS.get_environment("AC_LENTO") != "" and g.partida.relato.mis.ac.acto in ["se_acerca", "no_te_gires"]:      # se queda parado
		_suelta()
		return
	if OS.get_environment("AC_MAL") == "" and (g._lbl.text.contains("QUIETO") or g._lbl.text.contains("MUEVA")):      # (acoso.gd) lo que haría cualquiera: soltar
		_suelta()
		return
	var vs := _vs()
	var c := vs * 0.5
	var h := vs.y
	var q: Dictionary = g._g
	var tipo := String(q["tipo"])
	var te := modo == "teclas"
	var vel := 1.0
	if q.has("maxv"):
		vel = float(q["maxv"]) * 0.72
	if q.has("minv"):
		vel = maxf(vel, float(q["minv"]) * 1.25) if not q.has("maxv") else (float(q["minv"]) + float(q["maxv"])) * 0.5
	match tipo:
		"tira":
			var dir: Vector2 = (q.get("dir", Vector2.RIGHT) as Vector2).normalized()
			if te:
				var ti := {Vector2.UP: KEY_UP, Vector2.DOWN: KEY_DOWN, Vector2.LEFT: KEY_LEFT, Vector2.RIGHT: KEY_RIGHT}
				if q.has("maxv") and float(q["maxv"]) < 0.9:       # a golpecitos: la tecla va a 0,9
					_tecla(ti[dir], fmod(t, 0.2) < 0.2 * float(q["maxv"]) * 0.7)
				else:
					_tecla(ti[dir], true)
				return
			vel = minf(vel, 1.4) if q.has("maxv") else 1.5
			if not _ab:
				_s += d
				if _s > 0.07:
					_s = 0.0
					_pulsa(true, c - dir * h * 0.36)
				return
			_mueve(_p + dir * vel * d * h)
			if (_p - c).dot(dir) > h * 0.36:
				_pulsa(false, _p)
		"frota":
			if te:
				_tecla(KEY_D, fmod(t, 0.6) < 0.3)
				_tecla(KEY_A, fmod(t, 0.6) >= 0.3)
				return
			if not _ab:
				_s = 1.0
				_pulsa(true, c)
			_mueve(_p + Vector2(_s * vel * d * h, 0))
			if (_p.x - c.x) * _s > h * 0.22:
				_s = -_s
		"gira", "aguja":
			var si := true
			if tipo == "aguja":
				var z: Vector2 = q.get("zona", Vector2(0.3, 0.5))
				si = g.val > lerpf(z.x, z.y, 0.55)
			if te:
				_tecla(KEY_D, si and (not q.has("maxv") or float(q["maxv"]) > 0.85 or fmod(t, 0.2) < 0.14))
				return
			if not _ab:
				_s = 0.0
				_pulsa(true, c + Vector2(h * 0.2, 0))
			if si:
				_s += d * TAU * minf(vel if q.has("maxv") else 1.1, 1.6) * float(q.get("sentido", 1.0))
			_mueve(c + Vector2.from_angle(_s) * h * 0.2)
		"quieto":
			if te:
				_tecla(KEY_E, true)
			else:
				_pulsa(true, c)
		"golpes":
			if te:
				_tecla(KEY_E, fmod(t, 0.3) < 0.1)
			else:
				_pulsa(fmod(t, 0.3) < 0.1, c)
		"ganzua", "busca":
			var dx := float(g._gz.get("bien", 0.0)) - float(g._gz.get("a", 0.0))
			if te:
				_tecla(KEY_D, dx > 0.03)
				_tecla(KEY_A, dx < -0.03)
				return
			if not _ab:
				_pulsa(true, c)
			_mueve(_p + Vector2(clampf(dx, -0.4, 0.4) * d * h * (0.9 if tipo == "ganzua" else 1.6), 0))
		"arrastra":
			var l: Array = q["piezas"]
			if g._pz < 0:
				for i in l.size():
					if not l[i]["puesta"]:
						var a := g._cam.unproject_position((l[i]["n"] as Node3D).global_position)
						if _ab or te and bool(_k.get(KEY_E, false)):
							_pulsa(false, _p) if not te else _tecla(KEY_E, false)
							return
						if te:
							if _lleva(a):
								_tecla(KEY_E, true)
						elif modo == "raton" and _p.distance_to(a) > 6.0:
							_mueve(_p.move_toward(a, h * d * 1.6))
						else:
							_pulsa(true, a)
						return
				return
			var x: Dictionary = l[g._pz]
			var m: Vector2
			if q.has("lejos"):
				m = g._cur + Vector2(1.0 if int(g._pz) % 2 == 0 else -1.0, -0.15) * h * 0.1
			else:
				m = g._cam.unproject_position(x["a"]) - g._pz_s
			if te:
				_lleva(m)
			else:
				_mueve(_p.move_toward(m, h * d * 0.8))
		"tablero":
			_tabl(d, h, te)
		"corta":
			var i := g._co_sig()
			if i < 0:
				_suelta()
				return
			var a := g._cam.unproject_position(q["cortes"][i])
			if te:
				if _lleva(a):
					_tecla(KEY_E, true)
				else:
					_tecla(KEY_E, false)
				return
			if not _ab:
				_pulsa(true, _p if modo == "raton" else c)
			_mueve(_p.move_toward(a, h * d * 0.9))
		"equilibrio":
			var u := clampf(-(g.th * 2.4 + g._vth * 1.5), -1.0, 1.0)
			if te:
				_tecla(KEY_D, u > 0.3)
				_tecla(KEY_A, u < -0.3)
				return
			_pulsa(true, c)
			_mueve(c + Vector2(u / 3.2 * vs.x, 0))
		"ritmo":
			var cl := String(q["clave"])
			var i := int(g._rt.get("i", 0))
			if i >= cl.length():
				return
			_s += d
			var dura := 0.45 if cl[i] == "-" else 0.1
			var on := _s < dura
			if _s > dura + 0.15:
				_s = 0.0
			if te:
				_tecla(KEY_E, on)
			else:
				_pulsa(on, c)
		"vaiven":
			var dir: Vector2 = (q.get("dir", Vector2.DOWN) as Vector2).normalized()
			if te:
				var ab := KEY_DOWN if dir.y > 0.5 else KEY_RIGHT
				var ar := KEY_UP if dir.y > 0.5 else KEY_LEFT
				_tecla(ab, g._vl > 0.0)
				_tecla(ar, g._vl < 0.0)
				return
			if not _ab:
				_pulsa(true, c)
			_mueve(_p + dir * g._vl * d * h * 1.1)
		"fija":
			var f := wrapf(float(q["bien"]) - g.disco, -0.5, 0.5)
			if te:
				_tecla(KEY_D, f > 0.03)
				_tecla(KEY_A, f < -0.03)
				return
			if absf(f) < 0.02:
				_pulsa(false, _p)
				return
			if not _ab:
				_s = 0.0
				_pulsa(true, c + Vector2(h * 0.2, 0))
			_s += signf(f) * d * TAU * 0.35
			_mueve(c + Vector2.from_angle(_s) * h * 0.2)
		"traza":
			var l: Array = q["puntos"]
			if g._i >= l.size():
				return
			var a := g._cam.unproject_position(l[g._i])
			if OS.get_environment("VER_DEDO") != "" and Engine.get_process_frames() % 120 == 0:
				print("DEDO traza ", g._i, " ", a, " cursor ", g._cur, " tino ", q.get("tino"), " cam ", g._cam.global_position, " punto ", l[g._i])
			if te:
				if g._i == 0 and not bool(_k.get(KEY_E, false)):
					if _lleva(a):
						_tecla(KEY_E, true)
				else:
					_lleva(a)
				return
			if not _ab:
				_pulsa(true, a)
			_mueve(_p.move_toward(a, h * d * 0.5))

func _lleva(a: Vector2) -> bool:
	var v := a - g._cur
	_tecla(KEY_D, v.x > 12.0)
	_tecla(KEY_A, v.x < -12.0)
	_tecla(KEY_S, v.y > 12.0)
	_tecla(KEY_W, v.y < -12.0)
	return absf(v.x) <= 12.0 and absf(v.y) <= 12.0


## Los acertijos de pensar: mira una pieza de cerca, las lleva a su sitio (`sol`) y dice LISTO; las palancas, la que diga `sol`.
var _tt := 0.0
var _miro := false
func _tabl(d: float, h: float, te: bool) -> void:
	var q: Dictionary = g._g
	_tt -= d
	if g._t < 0.1:
		_miro = false
	if g._t < 0.6 or g._tb_fin >= 0.0:
		_suelta_todo(te)
		return
	var ab: bool = bool(_k.get(KEY_E, false)) if te else _ab
	if q.has("palancas"):
		var i: int = (q["sol"] as Callable).call()
		if i < 0:
			return
		_toque(g._cam.unproject_position(q["palancas"][i]["p"]), te, ab, h, d)
		return
	var l: Array = q["piezas"]
	if OS.get_environment("VER_DEDO") != "" and Engine.get_process_frames() % 30 == 0:
		print("TAB t %.1f pz %d en %s cerca %d miro %s ab %s p %s tt %.2f · %s" % [g._t, g._pz, g.en, g.cerca, _miro, _ab, _p.round(), _tt, l.map(func(x): return g._cam.unproject_position((x["n"] as Node3D).global_position + (x.get("cen", Vector3.ZERO) as Vector3)).round())])
	var pos := func(i: int) -> Vector2: return g._cam.unproject_position((l[i]["n"] as Node3D).global_position + (l[i].get("cen", Vector3.ZERO) as Vector3))
	if ab and g._pz < 0 and _tt < 0.1:
		_suelta_todo(te)
		_tt = 0.3
		return
	if g.cerca >= 0:
		if _tt < -0.9:
			_toque(Vector2(h * 0.5, h * 0.5), te, ab, h, d)
		return
	if not _miro:
		if g._pz < 0 and not ab:
			_toque(pos.call(0), te, ab, h, d)
		if g._pz >= 0 or ab or _ab:
			_miro = true
		return
	if _miro and g._pz >= 0 and g._t - g._tb_t < 0.3 and _tt > 0.0:
		_suelta_todo(te)
		return
	if g._pz >= 0:
		var m: Vector2 = g._cam.unproject_position(q["sitios"][int(q["sol"][g._pz])]["p"]) - g._pz_s
		if te:
			if _lleva(m):
				_tecla(KEY_E, false)
		else:
			_mueve(_p.move_toward(m, h * d * 0.9))
			if _p.distance_to(m) < 4.0:
				_pulsa(false, _p)
				_tt = 0.35
		return
	if _tt > 0.0:
		return
	for i in l.size():
		if int(g.en[i]) != int(q["sol"][i]):
			var a: Vector2 = pos.call(i)
			if te:
				if _lleva(a) and not ab:
					_tecla(KEY_E, true)
			elif not _ab:
				_pulsa(true, a)
			return
	if te:
		_suelta_todo(te)
		_tecla(KEY_R, fmod(g._t, 0.4) < 0.15)
	else:
		_toque(g._listo.get_global_rect().get_center(), te, ab, h, d)

func _suelta_todo(te: bool) -> void:
	if te:
		for x in [KEY_E, KEY_A, KEY_D, KEY_W, KEY_S, KEY_R]:
			_tecla(x, false)
	elif _ab:
		_pulsa(false, _p)

func _toque(a: Vector2, te: bool, ab: bool, _h: float, _d: float) -> void:
	if ab:
		if _tt < 0.25:
			_suelta_todo(te)
			_tt = 0.3
		return
	if _tt > 0.0:
		return
	if te:
		if _lleva(a):
			_tecla(KEY_E, true)
			_tt = 0.35
	else:
		_pulsa(true, a)
		_tt = 0.35
