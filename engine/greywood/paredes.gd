class_name GwParedes
extends Node3D
## Las molduras de las salas, con piezas del kit de Blender (zarek/kit): zócalo, arrimadero de cuarterones con su
## guardasilla, riel de cuadros y cornisa de yeso bajo el techo; y en cada ventana, por dentro, su marco y su alféizar.
## Cada sala lleva lo que dice su acabado (paredes.json: «arrimadero», «guardasilla», «zocalo» o «ninguna»); la sala
## de cada cara de muro sale del mapa de la casa (el mismo que usa paredes.gdshader). Todo se junta en una malla por
## trozo de casa y material. Antes las paredes eran planas de suelo a techo y la casa parecía un bloque.
## GW_SIN=molduras lo quita.

const KIT := "res://zarek/kit/"
const PASO := 0.05          # cada cuánto se mira a qué sala da la cara del muro (m)
const DENTRO := 0.22        # a qué distancia de la cara se mira
const CELDA := 8.0          # las mallas se juntan por trozos de 8 m (para que se recorten las que no se ven)
const MARCO := 0.11         # ancho del marco de las ventanas
const PIEZAS := {
	"arrimadero": ["zocalo", "arrimadero", "guardasilla_alta", "riel", "cornisa"],
	"guardasilla": ["zocalo", "guardasilla", "riel", "cornisa"],
	"zocalo": ["zocalo", "cornisa"],
	"ninguna": [],
}

var juego: Node3D
var piezas := 0
var _pj: Dictionary
var _mapa: Image
var _mallas := {}
var _grupos := {}
var _mats := {}
var _ventanas: Array = []
var _hogares: Array = []
var _suelos: Array = []

func construir(j: Node3D, plantas: Dictionary) -> void:
	juego = j
	_pj = j.paredes_info()
	if _pj.is_empty() or not ResourceLoader.exists("res://greywood/texturas/mapa_casa.png"):
		return
	var tex: Texture2D = load("res://greywood/texturas/mapa_casa.png")
	_mapa = tex.get_image()
	if _mapa == null:
		return
	if _mapa.is_compressed():
		_mapa.decompress()
	_mats = {
		"madera": j.material("moldura_madera"),
		"revestimiento": j.material("moldura_panel"),
		"moldura": j.material("moldura_yeso"),
	}
	var datos: Dictionary = j.datos
	for s in datos["suelos"]:
		var pol := PackedVector2Array()
		for q in s["p"]:
			pol.append(Vector2(float(q[0]), float(q[1])))
		var huecos: Array = []
		# los huecos (escaleras) vienen como rectángulos [x0, z0, x1, z1]
		for hu in s.get("hue", []):
			var r: Array = hu
			if r.size() == 4 and not (r[0] is Array):
				var x0 := minf(float(r[0]), float(r[2]))
				var x1 := maxf(float(r[0]), float(r[2]))
				var z0 := minf(float(r[1]), float(r[3]))
				var z1 := maxf(float(r[1]), float(r[3]))
				huecos.append(PackedVector2Array([Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]))
		_suelos.append([String(s["lv"]), pol, huecos])
	if FileAccess.file_exists("res://greywood/ventanas.json"):
		var v = JSON.parse_string(FileAccess.get_file_as_string("res://greywood/ventanas.json"))
		_ventanas = v if v is Array else v.get("ventanas", [])
	if FileAccess.file_exists("res://greywood/amueblado.json"):
		var amu: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://greywood/amueblado.json"))
		for p in amu["piezas"]:
			if String(p["m"]).ends_with("fuego_hogar"):
				_hogares.append(Vector3(float(p["p"][0]), float(p["p"][1]), float(p["p"][2])))
	for m in datos["muros"]:
		var lv := String(m[0])
		if not lv in ["0", "1", "2"] or not plantas.has(lv):
			continue
		_muro(m)
	for v in _ventanas:
		if String(v["lv"]) in ["0", "1", "2"]:
			_ventana(v)
	var n_mallas := 0
	for k in _grupos:
		var partes := String(k).split("|")
		var st: SurfaceTool = _grupos[k]
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		GwLigero.apunta(mi.mesh, [st.commit_to_arrays()])
		mi.material_override = _mats[partes[1]]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 34.0
		mi.name = "Molduras_" + String(k).replace("|", "_")
		(plantas[partes[0]] as Node3D).add_child(mi)
		n_mallas += 1
	print("GREYWOOD molduras: %d piezas en %d mallas" % [piezas, n_mallas])

# ---------------------------------------------------------------- el mapa
func _planta_idx(lv: String) -> int:
	return (_pj["plantas"] as Array).find(lv)

## R (distancia al muro, m) y B (acabado) del mapa en un punto, con interpolación en R.
func _mapa_en(lv: String, x: float, z: float) -> Array:
	var o: Array = _pj["origen"][lv]
	var n := int(_pj["n"])
	var px := float(_pj["px"])
	var fx := (x - float(o[0])) / px - 0.5
	var fz := (z - float(o[1])) / px - 0.5
	var ix := clampi(int(floor(fx)), 0, n - 2)
	var iz := clampi(int(floor(fz)), 0, n - 2)
	var tx := clampf(fx - ix, 0.0, 1.0)
	var tz := clampf(fz - iz, 0.0, 1.0)
	var base := _planta_idx(lv) * n
	var r00 := _mapa.get_pixel(base + ix, iz).r
	var r10 := _mapa.get_pixel(base + ix + 1, iz).r
	var r01 := _mapa.get_pixel(base + ix, iz + 1).r
	var r11 := _mapa.get_pixel(base + ix + 1, iz + 1).r
	var r := lerpf(lerpf(r00, r10, tx), lerpf(r01, r11, tx), tz) * 2.55
	var cx := clampi(int(floor((x - float(o[0])) / px)), 0, n - 1)
	var cz := clampi(int(floor((z - float(o[1])) / px)), 0, n - 1)
	var b := int(round(_mapa.get_pixel(base + cx, cz).b * 255.0))
	return [r, b]

func _hay_suelo(lv: String, x: float, z: float) -> bool:
	var p := Vector2(x, z)
	for s in _suelos:
		if String(s[0]) != lv or not Geometry2D.is_point_in_polygon(p, s[1]):
			continue
		var en_hueco := false
		for ph in s[2]:
			if Geometry2D.is_point_in_polygon(p, ph):
				en_hueco = true
				break
		if not en_hueco:
			return true
	return false

# ---------------------------------------------------------------- los muros
func _muro(m: Array) -> void:
	var lv := String(m[0])
	var a := Vector3(float(m[1]), 0.0, float(m[2]))
	var b := Vector3(float(m[3]), 0.0, float(m[4]))
	var g := float(m[5])
	var largo := a.distance_to(b)
	if largo < 0.3:
		return
	var d := (b - a) / largo
	var suelo := float(_pj["suelos"][lv])
	var techo := float(_pj["techos"][lv])
	for s: float in [1.0, -1.0]:
		var nrm: Vector3 = Vector3(-d.z, 0.0, d.x) * s
		var cara: Vector3 = a + nrm * (g * 0.5)
		# tramos seguidos que dan a la misma sala
		var tramos: Array = []
		var actual: Array = []
		var t := 0.0
		while t <= largo + 0.001:
			var tt := minf(t, largo)
			var p: Vector3 = cara + d * tt + nrm * DENTRO
			var info := _mapa_en(lv, p.x, p.z)
			var aca := int(info[1])
			var vale: bool = float(info[0]) > 0.04 and aca >= 2 and _hay_suelo(lv, p.x, p.z)
			if vale:
				for hh in [0.15, 1.1, 2.2]:
					if GwEscaleras.reservado(Vector3(p.x, suelo + hh, p.z)):
						vale = false
						break
			if vale and not actual.is_empty() and int(actual[2]) == aca:
				actual[1] = tt
			else:
				if not actual.is_empty():
					tramos.append(actual)
				actual = [tt, tt, aca, false] if vale else []
			t += PASO
		if not actual.is_empty():
			tramos.append(actual)
		for tr in tramos:
			var t0 := float(tr[0])
			var t1 := float(tr[1])
			# los extremos que acaban contra otro muro se meten un poco en el rincón (el muro tapa el resto);
			# los que acaban en el canto de una puerta, justo ahí
			if t0 > 0.001:
				t0 = maxf(t0 - PASO * 0.5 - 0.04, 0.0)
			if t1 < largo - 0.001:
				t1 = minf(t1 + PASO * 0.5 + 0.04, largo)
			if t1 - t0 < 0.15:
				continue
			_tramo(lv, cara, d, nrm, t0, t1, int(tr[2]), suelo, techo, g)

func _tramo(lv: String, cara: Vector3, d: Vector3, nrm: Vector3, t0: float, t1: float, aca: int, suelo: float, techo: float, g: float) -> void:
	var tipo := String((_pj["acabados"] as Array)[aca]["molduras"])
	var lista: Array = PIEZAS.get(tipo, [])
	if lista.is_empty():
		return
	# lo que corta este tramo: ventanas (y su marco) y el hogar de una chimenea
	var cortes: Array = []
	for v in _ventanas:
		if String(v["lv"]) != lv:
			continue
		var c: Array = v["c"]
		var cv := Vector3(float(c[0]), 0.0, float(c[2]))
		var rel := cv - cara
		if absf(rel.dot(nrm)) > g + 0.2:
			continue
		var tc := rel.dot(d)
		var w := float(v["w"])
		var bajo := float(c[1]) - float(v["h"]) * 0.5
		var alto := float(c[1]) + float(v["h"]) * 0.5
		cortes.append([tc - w * 0.5 - MARCO, tc + w * 0.5 + MARCO, bajo - 0.14, alto + MARCO + 0.02, bajo])
	for f in _hogares:
		var rel: Vector3 = Vector3(f.x, 0.0, f.z) - cara
		if absf(rel.dot(nrm)) < 0.9 and absf(f.y - suelo) < 0.5:
			var tc := rel.dot(d)
			cortes.append([tc - 0.95, tc + 0.95, suelo - 1.0, suelo + 1.45, -99.0])
	var u := Vector3.UP.cross(nrm)
	# u apunta hacia la derecha de quien mira la cara; el tramo va de t0 a t1 por d: si d va al revés, se recorre
	# desde el otro extremo (las piezas del kit van de su origen hacia +X)
	var desde := cara + d * t0
	var hasta := cara + d * t1
	if u.dot(d) < 0.0:
		var tmp := desde
		desde = hasta
		hasta = tmp
	var largo := desde.distance_to(hasta)
	var _proy := func(tt: float) -> float:
		return (cara + d * tt - desde).dot(u)
	for pieza in lista:
		var y0 := 0.0
		var alto_p := 0.0
		match pieza:
			"zocalo":
				y0 = 0.0
				alto_p = 0.212
			"arrimadero":
				y0 = 0.0
				alto_p = 1.1
			"guardasilla_alta":
				y0 = 1.095
				alto_p = 0.07
			"guardasilla":
				y0 = 0.9
				alto_p = 0.07
			"riel":
				y0 = techo - 0.45
				alto_p = 0.045
			"cornisa":
				y0 = techo - 0.26
				alto_p = 0.26
		# los huecos que deja cada corte en esta pieza (en coordenadas desde «desde»)
		var libres: Array = [[0.0, largo]]
		var bajos: Array = []   # arrimadero bajo las ventanas: [a, b, alto]
		for c in cortes:
			var ya := suelo + y0
			var yb := suelo + y0 + alto_p
			if yb <= float(c[2]) or ya >= float(c[3]):
				continue
			var ca: float = _proy.call(float(c[0]))
			var cb: float = _proy.call(float(c[1]))
			var lo := minf(ca, cb)
			var hi := maxf(ca, cb)
			libres = _restar(libres, lo, hi)
			if pieza == "arrimadero" and float(c[4]) > -50.0:
				var h_bajo := float(c[4]) - suelo - 0.16
				if h_bajo > 0.3:
					bajos.append([maxf(lo, 0.0), minf(hi, largo), h_bajo])
		for seg in libres:
			var a0 := float(seg[0])
			var a1 := float(seg[1])
			if a1 - a0 < 0.04:
				continue
			_poner_pieza(lv, pieza, desde + u * a0 + Vector3(0, suelo + y0, 0), u, nrm, a1 - a0, 1.0)
		for bj in bajos:
			if float(bj[1]) - float(bj[0]) > 0.1:
				_poner_pieza(lv, "arrimadero", desde + u * float(bj[0]) + Vector3(0, suelo, 0), u, nrm, float(bj[1]) - float(bj[0]), float(bj[2]) / 1.1)

func _restar(libres: Array, lo: float, hi: float) -> Array:
	var r: Array = []
	for s in libres:
		var a := float(s[0])
		var b := float(s[1])
		if hi <= a or lo >= b:
			r.append([a, b])
			continue
		if lo > a:
			r.append([a, lo])
		if hi < b:
			r.append([hi, b])
	return r

func _poner_pieza(lv: String, pieza: String, origen: Vector3, u: Vector3, nrm: Vector3, largo: float, alto_k: float) -> void:
	match pieza:
		"arrimadero":
			var n := maxi(1, int(round(largo / 0.8)))
			for k in n:
				var o := origen + u * (largo * k / n)
				_kit("arrimadero_110", lv, Transform3D(Basis(u * (largo / n / 0.8), Vector3.UP * alto_k, nrm), o))
		"guardasilla", "guardasilla_alta":
			_kit("guardasilla", lv, Transform3D(Basis(u * largo, Vector3.UP, nrm), origen))
		"cornisa":
			# su perfil cuelga de su origen (arriba): pegada a la cara de abajo del techo
			_kit("cornisa", lv, Transform3D(Basis(u * largo, Vector3.UP, nrm), origen + Vector3(0, 0.258, 0)))
		_:
			_kit(pieza, lv, Transform3D(Basis(u * largo, Vector3.UP, nrm), origen))

# ---------------------------------------------------------------- las ventanas por dentro
func _ventana(v: Dictionary) -> void:
	var lv := String(v["lv"])
	var c: Array = v["c"]
	var nn: Array = v["n"]
	var centro := Vector3(float(c[0]), float(c[1]), float(c[2]))
	var dentro := Vector3(float(nn[0]), 0.0, float(nn[1])).normalized()
	# el muro en el que está: el más cercano de su planta; de él salen la dirección y la cara de dentro
	var mejor: Array = []
	for m in juego.datos["muros"]:
		if String(m[0]) != lv:
			continue
		var a := Vector2(float(m[1]), float(m[2]))
		var b := Vector2(float(m[3]), float(m[4]))
		var q := Geometry2D.get_closest_point_to_segment(Vector2(centro.x, centro.z), a, b)
		var dd := q.distance_to(Vector2(centro.x, centro.z))
		if mejor.is_empty() or dd < float(mejor[0]):
			mejor = [dd, a, b, float(m[5])]
	if mejor.is_empty() or float(mejor[0]) > 0.6:
		return
	var a2: Vector2 = mejor[1]
	var b2: Vector2 = mejor[2]
	var dir := Vector3(b2.x - a2.x, 0.0, b2.y - a2.y).normalized()
	var nrm := Vector3(-dir.z, 0.0, dir.x)
	if nrm.dot(dentro) < 0.0:
		nrm = -nrm
	var q2 := Geometry2D.get_closest_point_to_segment(Vector2(centro.x, centro.z), a2, b2)
	var cara := Vector3(q2.x, 0.0, q2.y) + nrm * (float(mejor[3]) * 0.5)
	# la sala de dentro: sin sala (porches, balcones) no lleva marco por dentro
	var p := cara + nrm * 0.3
	if int(_mapa_en(lv, p.x, p.z)[1]) < 2:
		return
	var u := Vector3.UP.cross(nrm)
	var w := float(v["w"])
	var h := float(v["h"])
	var bajo := centro.y - h * 0.5
	var alto := centro.y + h * 0.5
	var izq := cara - u * (w * 0.5)
	# marcos de los lados (van de abajo arriba: X = arriba, Y = hacia el lado de fuera del hueco)
	_kit("marco_moldura", lv, Transform3D(Basis(Vector3.UP * (h + MARCO), -u, nrm), izq + Vector3(0, bajo, 0)))
	_kit("marco_moldura", lv, Transform3D(Basis(Vector3.UP * (h + MARCO), u, nrm), izq + u * w + Vector3(0, bajo, 0)))
	# el de arriba
	_kit("marco_moldura", lv, Transform3D(Basis(u * (w + MARCO * 2.0), Vector3.UP, nrm), izq - u * MARCO + Vector3(0, alto, 0)))
	# alféizar por dentro y su faldón
	_kit("alfeizar_dentro", lv, Transform3D(Basis(u * (w + 0.16), Vector3.UP, nrm), izq - u * 0.08 + Vector3(0, bajo, 0)))

# ---------------------------------------------------------------- juntar
func _malla(nombre: String) -> Mesh:
	if _mallas.has(nombre):
		return _mallas[nombre]
	var m: Mesh = null
	var ruta := KIT + nombre + ".glb"
	if ResourceLoader.exists(ruta):
		var ps: PackedScene = load(ruta)
		var n := ps.instantiate()
		var mis := n.find_children("*", "MeshInstance3D", true, false)
		if not mis.is_empty():
			m = (mis[0] as MeshInstance3D).mesh
		n.free()
	_mallas[nombre] = m
	return m

## La sala a la que da una pieza: así las molduras de una sala que no se ve no se dibujan (salas.gd).
func _sala_de(lv: String, p: Vector3) -> String:
	for i in _suelos.size():
		if String(_suelos[i][0]) == lv and Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), _suelos[i][1]):
			return "s%d" % i
	return ""

func _kit(nombre: String, lv: String, xf: Transform3D) -> void:
	var m := _malla(nombre)
	if m == null:
		return
	# una base que no es diestra daría la vuelta a las caras: se arregla recorriendo X desde el otro extremo
	if xf.basis.x.dot(xf.basis.y.cross(xf.basis.z)) < 0.0:
		var ab := m.get_aabb()
		xf.origin += xf.basis.x * (ab.position.x + ab.end.x)
		xf.basis.x = -xf.basis.x
	var celda := _sala_de(lv, xf.origin + xf.basis.x * 0.5 + xf.basis.z.normalized() * 0.3)
	if celda == "":
		celda = "%d_%d" % [int(floor(xf.origin.x / CELDA)), int(floor(xf.origin.z / CELDA))]
	for i in m.get_surface_count():
		var mat := m.surface_get_material(i)
		var nom := mat.resource_name if mat else "madera"
		if not _mats.has(nom):
			nom = "madera"
		var k := "%s|%s|%s" % [lv, nom, celda]
		if not _grupos.has(k):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			_grupos[k] = st
		(_grupos[k] as SurfaceTool).append_from(m, i, xf)
	piezas += 1
