extends "res://tests/gw_relato.gd"
## Qué sombreados nuevos aparecen con la partida ya empezada (los que el muestrario de la carga, calienta.gd, no puede ver): cada dos segundos mira toda la
## escena y dice lo que no estaba. Sin pantalla. Toda la historia: en el banco, «seco tests/gw_claves RE_HASTA=99». Con GW_CALIENTA=1, solo lo que no
## llevan ni la carga ni el empezar de la partida (GwCalienta.mas): lo que salga aquí con su propio modelo, a GwCalienta.LUEGO.
var _ya := {}
var _cod := {}
var _tc := 0.0
var _ini := false
var _n := [0, 0]

func _process(delta: float) -> void:
	super(delta)
	if gw == null or gw.get("_carga") != null or gw.get("partida") == null or not gw.is_inside_tree():
		return
	_tc -= delta
	if _tc > 0.0:
		return
	_tc = 2.0
	var antes := _ya.size()
	var l := GwCalienta._parejas(gw, _ya)
	if not _ini and OS.get_environment("GW_CALIENTA") != "":      # lo que no llevan ni la carga ni el empezar de la partida
		if not pa or not pa.jugando:
			_ya = {}
			return
		_ya = GwCalienta._ya.duplicate()
	if not _ini:
		_ini = true
		for k in _ya: _cod[_de(k)] = true
		print("CLAVES en la carga: %d parejas (%d por su código)" % [_ya.size(), _cod.size()])
		return
	if _ya.size() == antes:
		return
	var ks := _ya.keys().slice(antes)
	var nuevas := 0
	for k in ks:
		if not _cod.has(_de(k)):
			_cod[_de(k)] = true
			nuevas += 1
	_n[0] += ks.size()
	_n[1] += nuevas
	print("CLAVES +%d (%d de código nuevo) · van %d y %d · fase %s · %.0f s" % [ks.size(), nuevas, _n[0], _n[1], re.fase if re else "-", pa.tiempo if pa else 0.0])
	for k in ks:
		print("CLAVES    clave %s · formato %s · %s" % [(k[0] as Shader).code.substr(0, 60).replace("\n", " ") + " #%d" % (k[0] as Shader).code.hash() if k[0] is Shader else k[0], k[1], k[2]])
	for x in l:
		var g: GeometryInstance3D = x[0]
		var ma: Material = g.material_override
		if ma == null and g is MeshInstance3D and (g as MeshInstance3D).mesh.get_surface_count() > 0: ma = (g as MeshInstance3D).get_active_material(0)
		var su := g
		var de := ""
		var p: Node = g
		while p and de == "":
			de = p.scene_file_path
			p = p.get_parent()
		print("CLAVES    %s · %s · malla %s · %s%s" % [String(gw.get_path_to(su)).right(90), de.get_file(), (x[1] as Mesh).resource_path.right(50) if (x[1] as Mesh).resource_path != "" else (x[1] as Mesh).get_class(), x[2],
			" · " + ((ma as ShaderMaterial).shader.code.substr(0, 70).replace("\n", " ") if ma is ShaderMaterial and (ma as ShaderMaterial).shader else GwCalienta._firma(ma).left(60)) if ma else ""])
		if ma is BaseMaterial3D:
			var fi := GwCalienta._firma(ma)
			var cl := []
			for i in antes:
				if _ya.keys()[i][0] is String and _ya.keys()[i][0] == fi: cl.append(_ya.keys()[i].slice(1))
			print("CLAVES       se distingue en: ", _parecida(fi, antes), " · malla ", ks.filter(func(k): return k[0] is String and k[0] == fi).map(func(k): return k.slice(1)), " · había ", cl)

## De las clases de material que ya había, la más parecida, y en qué se distinguen
func _parecida(f: String, antes: int) -> String:
	var a := f.split("|")
	var mejor := []
	var ks := _ya.keys()
	for i in antes:
		if not ks[i][0] is String:
			continue
		var b := String(ks[i][0]).split("|")
		if b.size() != a.size():
			continue
		var d := []
		for j in a.size():
			if a[j] != b[j]:
				d.append("%s %s (había %s)" % [GwCalienta._campos[j - 1] if j > 0 else "orm", a[j], b[j]])
		if mejor.is_empty() or d.size() < (mejor[0] as Array).size():
			mejor = [d]
	return "en nada (es la malla)" if not mejor.is_empty() and (mejor[0] as Array).is_empty() else ", ".join(PackedStringArray(mejor[0] if not mejor.is_empty() else []))

## Lo mismo, por el código del sombreado (dos copias iguales las prepara la gráfica una vez)
func _de(k: Array) -> Array:
	var c := k.duplicate()
	if c[0] is Shader: c[0] = (c[0] as Shader).code.hash()
	return c

func _parte1() -> void:
	if OS.get_environment("CL_SOLO") != "":
		await _prepara()
		for s in GwCalienta._sitios(gw, GwCalienta.TODAS):
			for k in 2:
				pl.global_position = s[1]
				pl.velocity = Vector3.ZERO
				pl.set_look(k * PI, -0.1)
				for i in 20: await get_tree().process_frame
		get_tree().quit()
		return
	await super()
