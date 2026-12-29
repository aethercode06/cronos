class_name GwEscaleras
extends Node3D
## Las escaleras de dentro de GREYWOOD hechas con las piezas modeladas en Blender (zarek/kit, tools/kit/kit_casa.py):
## peldaños macizos con su alfombra y varillas de latón, zancas, balaustres torneados, pasamanos, postes con bola y
## perilla colgante, barandillas en los bordes de los huecos y enjutas de tablas machihembradas. Sustituyen a las del
## plano (bloques con dientes de sierra, pasamanos de tabla lisa y paneles crema en los postes).
## Todo se junta en una malla con una superficie por material (pocas llamadas de dibujo).
##
## Escalera de la tercera planta: sube hacia el oeste pegada al muro sur, de la segunda planta (y 4,4) a un rellano
## arriba (y 7,9) contra el muro oeste; desde el rellano se sale girando a la derecha al pasillo de la tercera planta
## (antes llegaba de frente contra la pared, con 55 cm de suelo). Escalera de zanca cerrada: los balaustres van sobre
## la zanca y el pasamanos muere en un poste colgante que atraviesa el borde del suelo de arriba (donde el pasamanos
## llegaría al techo); de ahí al rellano, enjuta de tablas hasta el techo. Por debajo, la escalera está cerrada con
## tablas (antes se veían los dientes de sierra). El hueco del suelo de la tercera planta es nuevo (más al este, para
## que no se dé con la cabeza) y la barandilla de arriba va sobre su borde, con faldón de madera.

const KIT := "res://zarek/kit/"

# --- escalera de la tercera planta
const AT_PIE := 1.94            # frente de la primera tabica (x)
const AT_N := 19                # tabicas (la última sube al rellano)
const AT_HUELLA := 0.255
const AT_Y0 := 4.4
const AT_Y1 := 7.9
const AT_MURO := -8.84          # cara del muro sur
const AT_OESTE := -3.93         # cara del muro oeste
const AT_BORDE := -7.46         # cara de fuera de la zanca del lado abierto
const AT_EJE := -7.50           # línea de balaustres, pasamanos y postes
const AT_HUECO := [-2.68, -8.95, 0.6, -7.58]   # hueco nuevo del suelo de la tercera planta (x0, z0, x1, z1)
const AT_X_POSTE_PIE := 1.66    # poste de arranque (el primer peldaño vuela por delante)
const AT_X_COLGANTE := -0.96    # poste colgante donde el pasamanos llegaría al techo
const AT_TECHO := 7.72          # cara de abajo del suelo de la tercera planta
const ESP_LOSA := 0.18

# --- escalera principal (del vestíbulo, y 0,8, a un rellano, y 2,6, y a la segunda planta, y 4,4): un tramo junto
# al muro oeste que sube hacia el sur, el rellano en la esquina y otro tramo junto al muro sur que sube hacia el este
const EP_Y0 := 0.8
const EP_YR := 2.6
const EP_Y1 := 4.4
const EP_OESTE := -3.93         # cara del muro oeste del vestíbulo
const EP_SUR := -4.93           # cara del muro sur
const EP_X1 := -1.964           # cara de fuera de la zanca del primer tramo (y borde este del rellano)
const EP_Z1 := 1.6              # primera tabica del primer tramo
const EP_ZR := -2.4             # última tabica del primer tramo (borde norte del rellano)
const EP_Z2 := -3.375           # cara de fuera de la zanca del segundo tramo
const EP_X2 := 1.47             # última tabica del segundo tramo (3 cm antes del borde del suelo de arriba)
const EP_POSTE0 := Vector2(-2.0, 1.37)    # poste de arranque: lleva encima la lámpara de bronce del plano
const EP_TOPE_POSTE0 := 2.104
const EP_HUECO := [-3.9, -4.95, 1.5, 1.8] # hueco de la segunda planta (del plano)

## Mallas del plano que eran escalera (enteras): se ocultan.
## (casa_L2_metal es la escala de hierro de la zona de mantenimiento, que subía a una trampilla atrancada del tejado:
## una escalera que no llevaba a ninguna parte)
const OCULTAR := ["casa_L1_escalera", "casa_L1_marmol", "casa_L1_alfombra", "casa_L2_balaustre", "casa_L2_suelo_pasillo",
	"casa_L0_marmol", "casa_L0_balaustre", "casa_L0_marmol_osc", "casa_L2_metal"]
## Mallas del plano con trozos de escalera: se quitan los triángulos con el centro dentro de estas cajas.
const _ATICO_L1 := AABB(Vector3(-3.7, 4.0, -9.1), Vector3(5.85, 5.6, 1.85))
const _GALERIA := [AABB(Vector3(-4.05, 4.3, 1.6), Vector3(5.8, 1.4, 0.45)), AABB(Vector3(1.3, 4.3, -3.65), Vector3(0.45, 1.4, 5.7))]
const _PRINCIPAL := AABB(Vector3(-3.97, 0.4, -5.0), Vector3(5.6, 4.15, 6.75))
static func recortes(nombre: String) -> Array:
	match nombre:
		"casa_L1_oro":
			return [_ATICO_L1]
		"casa_L1_balaustre", "casa_L1_madera":
			return [_ATICO_L1] + _GALERIA
		"casa_L2_madera":
			return [AABB(Vector3(-2.5, 7.85, -9.15), Vector3(2.6, 1.75, 1.95))]
		"casa_L0_escalera", "casa_L0_alfombra":
			return [_PRINCIPAL]
		"casa_L0_oro":
			# varillas de la alfombra y soportes del pasamanos de pared (la lámpara del poste y el marco del cuadro
			# del rellano se quedan)
			return [AABB(Vector3(-3.75, 0.75, -2.6), Vector3(1.45, 2.0, 4.35)), AABB(Vector3(-2.4, 2.55, -4.85), Vector3(4.0, 1.95, 1.55)),
				AABB(Vector3(-3.97, 1.3, -2.6), Vector3(0.22, 2.4, 4.35)), AABB(Vector3(-2.4, 3.0, -4.97), Vector3(4.0, 2.1, 0.12))]
		"casa_L0_madera":
			# zancas, postes y pasamanos (el marco de la puerta de debajo del segundo tramo se queda)
			return [AABB(Vector3(-3.97, 0.45, -5.0), Vector3(2.37, 5.15, 6.75)), AABB(Vector3(-1.6, 1.0, -4.85), Vector3(3.35, 4.6, 1.65)),
				AABB(Vector3(-1.6, 3.25, -5.0), Vector3(3.35, 2.35, 0.15)), AABB(Vector3(-1.6, 2.3, -5.0), Vector3(1.95, 0.95, 0.15))]
	return []

## ¿Era este balaustre torneado (balaustres.json) de una escalera que ahora se hace aquí?
static func balaustre_viejo(p: Vector3) -> bool:
	for cj in [_ATICO_L1, AABB(Vector3(-2.5, 7.85, -9.15), Vector3(2.6, 1.75, 1.95)), AABB(Vector3(-3.97, 0.5, -5.0), Vector3(5.7, 5.2, 6.8))] + _GALERIA:
		if (cj as AABB).has_point(p):
			return true
	return false

## Sitios que tienen que quedar libres (pie de la escalera, el hueco, el rellano y su salida, lo de debajo).
static func reservado(p: Vector3) -> bool:
	if GwRefugio.hueco(p):
		return true
	for z in [
		AABB(Vector3(1.45, 4.3, -8.9), Vector3(1.55, 2.0, 1.95)),      # pie y llegada desde el pasillo
		AABB(Vector3(-3.95, 4.3, -8.9), Vector3(5.6, 3.45, 1.47)),     # debajo de la escalera (cerrado)
		AABB(Vector3(-2.75, 4.3, -8.9), Vector3(3.45, 5.8, 1.5)),      # el hueco
		AABB(Vector3(-3.95, 7.8, -8.9), Vector3(1.5, 2.2, 2.75)),      # rellano y salida al pasillo
		AABB(Vector3(-2.9, 7.8, -7.75), Vector3(4.0, 2.2, 0.75)),      # junto a la barandilla
		AABB(Vector3(0.45, 7.8, -8.9), Vector3(0.6, 2.2, 1.7)),
		# escalera principal: primer tramo y su pie, el rellano y su hueco de debajo (escondite), el segundo tramo,
		# la llegada a la segunda planta y el hueco de la escalera (una telaraña colgaba en el aire)
		AABB(Vector3(-3.97, 0.7, -2.45), Vector3(2.1, 3.3, 4.2)),
		AABB(Vector3(-3.97, 0.7, 1.6), Vector3(2.5, 1.3, 1.2)),
		AABB(Vector3(-3.97, 0.7, -4.97), Vector3(2.1, 3.1, 2.6)),
		AABB(Vector3(-2.0, 2.5, -4.97), Vector3(3.6, 2.5, 1.7)),
		# la llegada a la segunda planta y el paso entre el hueco y la pared hasta la puerta del pasillo este (un banco
		# lo dejaba en 75 cm justo al subir)
		AABB(Vector3(1.45, 4.3, -4.97), Vector3(1.55, 1.7, 6.85)),
		AABB(Vector3(-3.95, 3.8, -4.97), Vector3(5.5, 0.55, 6.8)),
	]:
		if (z as AABB).has_point(p):
			return true
	return false

## Quita de una malla del plano los triángulos con el centro dentro de alguna de las cajas (en el mundo).
static func recortar(mi: MeshInstance3D, cajas: Array) -> int:
	var am := mi.mesh as ArrayMesh
	if am == null:
		return 0
	var t := mi.global_transform if mi.is_inside_tree() else mi.transform
	var nueva := ArrayMesh.new()
	var arrs := []
	var quitados := 0
	for s in am.get_surface_count():
		var arr := am.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if idx.is_empty():
			idx.resize(v.size())
			for i in v.size():
				idx[i] = i
		var queda := PackedInt32Array()
		for k in range(0, idx.size(), 3):
			var c: Vector3 = t * ((v[idx[k]] + v[idx[k + 1]] + v[idx[k + 2]]) / 3.0)
			var fuera := true
			for cj in cajas:
				if (cj as AABB).has_point(c):
					fuera = false
					break
			if fuera:
				queda.append(idx[k])
				queda.append(idx[k + 1])
				queda.append(idx[k + 2])
			else:
				quitados += 1
		if queda.is_empty():
			continue
		arr[Mesh.ARRAY_INDEX] = queda
		nueva.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		nueva.surface_set_material(nueva.get_surface_count() - 1, am.surface_get_material(s))
		arrs.append(arr)
	mi.mesh = nueva
	GwLigero.apunta(nueva, arrs)
	return quitados

var juego
var _mallas := {}
var _buf := {}          # clave de material → {v, n, i}
var _mats := {}
var piezas := 0
var cuerpo: StaticBody3D
var R := 0.0

func construir(j) -> void:
	juego = j
	name = "Escaleras"
	cuerpo = StaticBody3D.new()
	cuerpo.name = "ChoquesEscaleras"
	add_child(cuerpo)
	R = (AT_Y1 - AT_Y0) / AT_N
	_escalera_atico()
	_cerrar()              # una malla por escalera: enteras (cien mil triángulos) se dibujaban las dos en la sombra de la linterna estuvieras donde estuvieras
	_escalera_principal()
	_cerrar()
	_suelo_tercera()
	_ventana_tapiada()
	_escalones_lavadero()
	var n_sup := _buf.size()
	_cerrar()
	print("GREYWOOD escaleras: %d piezas del kit · %d superficies" % [piezas, n_sup])

# =========================================================================== escalones del lavadero
## Las dos puertas de fuera del lavadero (la del este y la del norte) daban a un escalón de 80 cm sin escalera: una
## puerta que no llevaba a ninguna parte. Ahora bajan al jardín por una meseta de piedra y cuatro peldaños de sillar,
## como los del porche (16 cm de alto y 32 de huella).
const LAV_PUERTAS := [[12.0, -12.0, 1.0, 0.0, 0.36], [9.0, -15.0, 0.0, -1.0, 0.36]]   # x, z de la puerta, hacia fuera, grueso del muro
const LAV_ANCHO := 1.6
const LAV_MESETA := 0.6
const LAV_HUELLA := 0.32
const LAV_SUELO := 0.8

func _escalones_lavadero() -> void:
	for pu in LAV_PUERTAS:
		var m := Vector2(float(pu[0]), float(pu[1]))
		var n := Vector2(float(pu[2]), float(pu[3]))
		var l := Vector2(-n.y, n.x)
		var cara := m + n * (float(pu[4]) * 0.5)   # la cara de fuera del muro
		# meseta (arriba, a la altura del suelo de la casa) y peldaños
		var tramos := [[0.0, LAV_MESETA, LAV_SUELO]]
		for k in 4:
			tramos.append([LAV_MESETA + LAV_HUELLA * k, LAV_MESETA + LAV_HUELLA * (k + 1), LAV_SUELO - 0.16 * (k + 1)])
		for t in tramos:
			var a := cara + n * float(t[0])
			var b := cara + n * float(t[1])
			_bloque("piedra", a - l * LAV_ANCHO * 0.5, b + l * LAV_ANCHO * 0.5, 0.0, float(t[2]))
		# choques: la meseta como caja y los peldaños como rampa (igual que los del porche)
		var mc := cara + n * (LAV_MESETA * 0.5)
		_caja(Vector3(mc.x, LAV_SUELO * 0.5, mc.y), Vector3(absf(n.x) * LAV_MESETA + absf(l.x) * LAV_ANCHO, LAV_SUELO, absf(n.y) * LAV_MESETA + absf(l.y) * LAV_ANCHO), false)
		var pie := cara + n * (LAV_MESETA + LAV_SUELO / 0.5)
		juego._rampa(pie, cara + n * LAV_MESETA, LAV_ANCHO, 0.0, LAV_SUELO)

## Un bloque macizo (sin la cara de abajo) entre dos esquinas opuestas en planta.
func _bloque(clave: String, p: Vector2, q: Vector2, y0: float, y1: float) -> void:
	var x0 := minf(p.x, q.x)
	var x1 := maxf(p.x, q.x)
	var z0 := minf(p.y, q.y)
	var z1 := maxf(p.y, q.y)
	var c := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	var caras := [
		[Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0)],
		[Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y0, z0)],
		[Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y0, z1)],
		[Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x0, y0, z1)],
		[Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x1, y0, z1)],
	]
	for f in caras:
		var a: Vector3 = f[0]
		var b: Vector3 = f[1]
		var cc: Vector3 = f[2]
		var d: Vector3 = f[3]
		var centro := (a + b + cc + d) * 0.25
		# que mire hacia fuera del bloque
		if (b - a).cross(cc - a).dot(centro - c) < 0.0:
			_quad(clave, a, d, cc, b)
		else:
			_quad(clave, a, b, cc, d)

# =========================================================================== piezas y malla
func _malla(nombre: String) -> Mesh:
	if _mallas.has(nombre):
		return _mallas[nombre]
	var m: Mesh = null
	var ruta := KIT + nombre + ".glb"
	if ResourceLoader.exists(ruta):
		var n: Node = (load(ruta) as PackedScene).instantiate()
		for c in n.find_children("*", "MeshInstance3D", true, false):
			m = (c as MeshInstance3D).mesh
			break
		n.free()
	_mallas[nombre] = m
	return m

## Pone una pieza del kit con sus ejes en el mundo (ex = a lo largo, ey = arriba de su perfil, ez = hacia fuera;
## pueden no ser perpendiculares: así una tabla sigue la pendiente con los cortes verticales). mats: material del
## modelo → clave de material de la casa ("*" = el resto). Si la base no es diestra, se recorre X desde el otro
## extremo (como mansion.kit de Zarek) para no darle la vuelta a las caras.
func _k(nombre: String, origen: Vector3, ex: Vector3, ey: Vector3, ez: Vector3, esc: Vector3, mats: Dictionary) -> void:
	var malla := _malla(nombre)
	if malla == null:
		return
	var x := ex
	var o := origen
	if ex.dot(ey.cross(ez)) < 0.0:
		var ab := malla.get_aabb()
		x = -ex
		o = origen + ex * (esc.x * (ab.position.x + ab.end.x))
	var b := Basis(x * esc.x, ey * esc.y, ez * esc.z)
	var t := Transform3D(b, o)
	var nb := b.inverse().transposed()
	piezas += 1
	for s in malla.get_surface_count():
		var mm := malla.surface_get_material(s)
		var nom := mm.resource_name if mm else ""
		var clave: String = String(mats.get(nom, mats.get("*", "")))
		if clave == "":
			continue
		var arr := malla.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx = arr[Mesh.ARRAY_INDEX]
		if not _buf.has(clave):
			_buf[clave] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
		var bf: Dictionary = _buf[clave]
		var base: int = (bf["v"] as PackedVector3Array).size()
		var vv: PackedVector3Array = bf["v"]
		var nn: PackedVector3Array = bf["n"]
		var ii: PackedInt32Array = bf["i"]
		vv.append_array(t * v)
		for k in n.size():
			nn.append((nb * n[k]).normalized())
		if idx == null:
			for k in v.size():
				ii.append(base + k)
		else:
			for k in (idx as PackedInt32Array):
				ii.append(base + k)
		bf["v"] = vv
		bf["n"] = nn
		bf["i"] = ii

## Una cara plana (cuadrilátero) en la malla, para lo que no es del kit (suelo nuevo, ventana tapiada).
func _quad(clave: String, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	if not _buf.has(clave):
		_buf[clave] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
	var bf: Dictionary = _buf[clave]
	var vv: PackedVector3Array = bf["v"]
	var nn: PackedVector3Array = bf["n"]
	var ii: PackedInt32Array = bf["i"]
	var base := vv.size()
	var nrm := (b - a).cross(c - a).normalized()
	for p in [a, b, c, d]:
		vv.append(p)
		nn.append(nrm)
	# Godot: la cara de delante es la que se ve con los vértices en el sentido de las agujas del reloj (al revés que
	# la regla de la mano derecha con la que sale nrm)
	for k in [0, 2, 1, 0, 3, 2]:
		ii.append(base + k)
	bf["v"] = vv
	bf["n"] = nn
	bf["i"] = ii

func _material(clave: String) -> Material:
	if _mats.has(clave):
		return _mats[clave]
	var m: Material = juego.material(clave)
	_mats[clave] = m
	return m

func _cerrar() -> void:
	var am := ArrayMesh.new()
	var arrs := []
	var claves: Array = _buf.keys()
	claves.sort()
	for clave in claves:
		var bf: Dictionary = _buf[clave]
		if (bf["i"] as PackedInt32Array).is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = bf["v"]
		arr[Mesh.ARRAY_NORMAL] = bf["n"]
		arr[Mesh.ARRAY_INDEX] = bf["i"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, _material(clave))
		arrs.append(arr)
	var mi := MeshInstance3D.new()
	mi.name = "EscalerasMalla"
	mi.mesh = am
	GwLigero.apunta(am, arrs)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	_buf.clear()

func _caja(centro: Vector3, tam: Vector3, oido_ := true) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = tam
	cs.shape = bx
	cs.position = centro
	cuerpo.add_child(cs)
	if oido_ and juego.oido_cuerpo:
		var co := CollisionShape3D.new()
		co.shape = bx
		co.position = centro
		juego.oido_cuerpo.add_child(co)

# =========================================================================== piezas compuestas
const MAD := {"*": "balaustre_madera"}
const PELD := {"madera": "balaustre_madera", "madera_clara": "escalera", "*": "balaustre_madera"}
const ALF := {"alfombra": "alfombra_escalera", "laton": "oro"}
const TABLAS := {"revestimiento": "mueble", "*": "mueble"}
const ARRIM := {"revestimiento": "mueble", "madera": "balaustre_madera", "*": "balaustre_madera"}

## Poste cuadrado con chaflanes, sombrerete y bola; con perilla colgando si baja por debajo de un suelo.
func _poste(p: Vector3, y_pie: float, y_alto: float, colgante := false, bola := true) -> void:
	_k("poste_fuste", Vector3(p.x, y_pie, p.z), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(1, y_alto - y_pie, 1), MAD)
	if bola:
		_k("poste_remate", Vector3(p.x, y_alto, p.z), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.ONE, MAD)
	if colgante:
		_k("poste_colgante", Vector3(p.x, y_pie, p.z), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3.ONE, MAD)

## Barandilla recta a la altura de un suelo (y = p0.y): pasamanos de seta, larguero de abajo y balaustres torneados.
## Los extremos se acortan `recorte0`/`recorte1` (lo que ocupa el poste o la pared).
func _baranda(p0: Vector3, p1: Vector3, recorte0 := 0.07, recorte1 := 0.07) -> void:
	var en := (p1 - p0).normalized()
	var a := p0 + en * (recorte0 - 0.02)
	var b := p1 - en * (recorte1 - 0.02)
	var lg := a.distance_to(b)
	if lg < 0.1:
		return
	var ez := en.cross(Vector3.UP)
	_k("pasamanos", a + Vector3(0, 0.945, 0), en, Vector3.UP, ez, Vector3(lg, 1, 1), MAD)
	_k("zocalo_barandilla", a, en, Vector3.UP, ez, Vector3(lg, 1, 1), MAD)
	var libre := p0.distance_to(p1) - recorte0 - recorte1
	var nb := maxi(1, int(round(libre / 0.2)))
	for i in nb:
		var bp := p0 + en * (recorte0 + libre * (i + 0.5) / nb)
		_k("balaustre", bp + Vector3(0, 0.06, 0), en, Vector3.UP, ez, Vector3(1, 0.885, 1), MAD)

## Tablas machihembradas en una cara vertical: de `p0` (abajo, al principio) a lo largo de `d` `largo` metros, con
## la parte de abajo a `b0`/`b1` y la de arriba a `t0`/`t1` sobre p0.y (al principio y al final). `fuera` = hacia
## dónde mira. Por columnas de ~0,6 m: un rectángulo entre las dos alturas que se cruzan y un triángulo arriba o
## abajo para lo que sube o baja.
func _tablas(p0: Vector3, d: Vector3, largo: float, b0: float, b1: float, t0: float, t1: float, fuera: Vector3) -> void:
	var al_derecho := d.dot(Vector3.UP.cross(fuera)) > 0.0
	var ex := d if al_derecho else -d
	var o0 := p0 if al_derecho else p0 + d * largo
	var ba := b0 if al_derecho else b1
	var bb := b1 if al_derecho else b0
	var ta := t0 if al_derecho else t1
	var tb := t1 if al_derecho else t0
	var n := maxi(1, int(ceil(largo / 0.6 - 0.05)))
	var w := largo / n
	for i in n:
		var bl := lerpf(ba, bb, float(i) / n)
		var br := lerpf(ba, bb, float(i + 1) / n)
		var tl := lerpf(ta, tb, float(i) / n)
		var tr := lerpf(ta, tb, float(i + 1) / n)
		var o := o0 + ex * (w * i)
		var bajo := maxf(bl, br)
		var alto := minf(tl, tr)
		if alto - bajo > 0.01:
			_k("tablas_machihembradas", o + Vector3.UP * bajo, ex, Vector3.UP, fuera, Vector3(w / 0.6, alto - bajo, 1), TABLAS)
		# triángulo de arriba (la parte de arriba sube o baja)
		var dt := absf(tr - tl)
		if dt > 0.005:
			_k("tablas_triangulo" if tr > tl else "tablas_triangulo_b", o + Vector3.UP * alto, ex, Vector3.UP, fuera, Vector3(w / 0.6, dt, 1), TABLAS)
		# triángulo de abajo (la parte de abajo sube o baja): el del kit puesto del revés (girado media vuelta en
		# su plano: la hipotenusa queda abajo)
		var db := absf(br - bl)
		if db > 0.005:
			_k("tablas_triangulo_b" if br > bl else "tablas_triangulo", o + ex * w + Vector3.UP * bajo, -ex, Vector3.DOWN, fuera, Vector3(w / 0.6, db, 1), TABLAS)

# =========================================================================== tramo recto (genérico)
## Un tramo recto con peldaños macizos (huella clara con vuelo), alfombra con varillas de latón, zanca cerrada en el
## lado abierto (tapa las cabezas de los peldaños, con tapajuntas encima donde se apoyan los balaustres), dos
## balaustres por peldaño y pasamanos entre dos postes, y en la pared zanca, arrimadero de cuarterones y guardasilla.
## Las tablas siguen la pendiente con los cortes verticales (piezas del kit cizalladas).
## c: pie (cara de fuera de la zanca del lado abierto en la línea de la primera tabica; y = suelo de abajo),
##    d (hacia dónde se sube), fuera (del lado abierto hacia fuera), ancho (de esa cara a la pared), n (tabicas),
##    R, T, llegada (profundidad del último bloque, que es la arista del piso de arriba), zanca [s0, s1] y
##    pasamanos [s0, s1] (en metros desde la primera tabica, a lo largo de d), muro (bool), ancho_primero (el primer
##    peldaño, más ancho hacia fuera: hasta el poste de arranque).
## s = distancia horizontal desde la primera tabica; w = distancia desde la cara de fuera de la zanca hacia la pared.
func _p(c: Dictionary, s: float, w: float, y: float) -> Vector3:
	var pie: Vector3 = c["pie"]
	var p: Vector3 = pie + (c["d"] as Vector3) * s - (c["fuera"] as Vector3) * w
	p.y = y
	return p

## Altura de la línea de los vuelos (la arista de cada peldaño) a s metros de la primera tabica.
func _yv(c: Dictionary, s: float) -> float:
	return (c["pie"] as Vector3).y + float(c["R"]) * (1.0 + s / float(c["T"]))

const ALTO_ZANCA := 0.494       # alto (vertical) de la zanca del lado abierto
const SOBRE_VUELO := 0.06       # la zanca asoma 6 cm por encima de la línea de los vuelos
const PASAMANOS := 0.92         # alto de lo de arriba del pasamanos sobre la línea de los vuelos
const H_PASAMANOS := 0.078

var peldanos: Array = []        # huellas de verdad: {p: el centro, d: hacia dónde sube, prof, r: lo que sube} (inventos.gd echa aceite)
func _tramo(c: Dictionary) -> void:
	var d: Vector3 = c["d"]
	var fuera: Vector3 = c["fuera"]
	var n := int(c["n"])
	var RR := float(c["R"])
	var T := float(c["T"])
	var ancho := float(c["ancho"])
	var y0 := (c["pie"] as Vector3).y
	var sube := d + Vector3.UP * (RR / T)
	var w_n := 0.072                  # los peldaños entran en la zanca del lado abierto
	var w_s := ancho - 0.036          # y en la de la pared
	var alf := minf(0.58 * (w_s - w_n), 1.1)
	var w_c := (w_n + w_s) * 0.5
	# peldaños y alfombra (el último, la arista del piso de arriba, 4 mm por encima del suelo)
	for k in range(1, n + 1):
		var s_f := (k - 1) * T
		var y_b := y0 + (k - 1) * RR
		var alto := RR if k < n else RR + 0.004
		var prof := T if k < n else float(c.get("llegada", T))
		var w0 := w_n
		if k == 1 and c.has("ancho_primero"):
			w0 = -float(c["ancho_primero"])
		_k("peldano", _p(c, s_f, w0, y_b), -fuera, Vector3.UP, -d, Vector3(w_s - w0, alto / 0.19, prof / 0.26), PELD)
		peldanos.append({"p": _p(c, s_f + prof * 0.5, w_c, y_b + alto), "d": d, "prof": prof, "r": RR})
		_k("alfombra_peldano", _p(c, s_f, w_c - alf * 0.5, y_b + (alto - RR)), -fuera, Vector3.UP, -d, Vector3(alf, RR / 0.19, prof / 0.26), ALF)
	# zanca del lado abierto (cizallada: cortes verticales) y su tapajuntas
	var za: Array = c["zanca"]
	var s0 := float(za[0])
	var s1 := float(za[1])
	_k("zanca", _p(c, s0, 0.0, _yv(c, s0) + SOBRE_VUELO - ALTO_ZANCA), sube, Vector3.UP, -fuera, Vector3(s1 - s0, ALTO_ZANCA / 0.4, 1), MAD)
	var pa: Array = c["pasamanos"]
	var r0 := float(pa[0])
	var r1 := float(pa[1])
	_k("zocalo_barandilla", _p(c, r0 - 0.02, 0.036, _yv(c, r0 - 0.02) + SOBRE_VUELO), sube, Vector3.UP, -fuera, Vector3(r1 - r0 + 0.04, 1, 1), MAD)
	# pasamanos inclinado y dos balaustres por peldaño sobre la zanca
	_k("pasamanos", _p(c, r0, 0.036, _yv(c, r0) + PASAMANOS - H_PASAMANOS), sube, Vector3.UP, -fuera, Vector3(r1 - r0, H_PASAMANOS / 0.065, 1), MAD)
	for k in range(1, n):
		for f in [0.27, 0.73]:
			var sb := (k - 1) * T + T * float(f)
			if sb < r0 + 0.07 or sb > r1 - 0.07:
				continue
			var y_pie := _yv(c, sb) + SOBRE_VUELO + 0.06
			var y_top := _yv(c, sb) + PASAMANOS - H_PASAMANOS + 0.01
			_k("balaustre", _p(c, sb, 0.036, y_pie), d, Vector3.UP, -fuera, Vector3(1, y_top - y_pie, 1), MAD)
	# contra la pared: zanca desde la primera tabica, arrimadero de cuarterones y guardasilla
	if bool(c.get("muro", true)):
		var run := (n - 1) * T + T
		var alto_t := n * RR
		var sw := -0.03
		_k("zanca", _p(c, sw, ancho, _yv(c, sw) + SOBRE_VUELO - 0.37), sube, Vector3.UP, fuera, Vector3((n - 1) * T - sw, 0.37 / 0.4, 0.5), MAD)
		_arrimadero(_p(c, -T, ancho - 0.002, y0 + 0.06), d, run, alto_t, fuera)
		var dir := (d * run + Vector3.UP * alto_t).normalized()
		_k("guardasilla", _p(c, -T, ancho - 0.002, y0 + 0.93), dir, Vector3.UP, fuera, Vector3(Vector2(run, alto_t).length(), 1, 1), MAD)

## Choques del lado abierto de un tramo que tiene debajo sitio por donde se pasa: cajas rectas a tramos de 0,6 m
## desde los peldaños hasta un poco por encima del pasamanos.
func _choque_lado(c: Dictionary, s0: float, s1: float) -> void:
	var nseg := maxi(1, int(ceil((s1 - s0) / 0.6)))
	for k in nseg:
		var a := s0 + (s1 - s0) * k / nseg
		var b := s0 + (s1 - s0) * (k + 1) / nseg
		var ya := _yv(c, a) - 0.1
		var yb := _yv(c, b) + 1.1
		var m := _p(c, (a + b) * 0.5, 0.036, (ya + yb) * 0.5)
		var largo := b - a + 0.02
		var dd: Vector3 = c["d"]
		var tam := Vector3(absf(dd.x) * largo + absf(dd.z) * 0.06, yb - ya, absf(dd.z) * largo + absf(dd.x) * 0.06)
		_caja(m, tam)

# =========================================================================== escalera de la tercera planta
## Altura de la línea de los vuelos (la arista de cada peldaño) en x.
func _yn(x: float) -> float:
	return AT_Y0 + R * (1.0 + (AT_PIE - x) / AT_HUELLA)

func _escalera_atico() -> void:
	var T := AT_HUELLA
	var x_l := AT_PIE - (AT_N - 1) * T            # tabica de llegada al rellano
	var c := {"pie": Vector3(AT_PIE, AT_Y0, AT_BORDE), "d": Vector3.LEFT, "fuera": Vector3.BACK,
		"ancho": AT_BORDE - AT_MURO, "n": AT_N, "R": R, "T": T,
		"zanca": [AT_PIE - AT_X_POSTE_PIE, AT_PIE - (x_l - 0.07)],
		"pasamanos": [AT_PIE - (AT_X_POSTE_PIE - 0.07) - 0.03, AT_PIE - (AT_X_COLGANTE + 0.07) + 0.03]}
	_tramo(c)
	var alto_z := ALTO_ZANCA
	# rodapié del rellano siguiendo la pared sur
	_k("zocalo", Vector3(x_l, AT_Y1, AT_MURO), Vector3.LEFT, Vector3.UP, Vector3.BACK, Vector3(x_l - AT_OESTE, 1, 1), MAD)
	# postes: arranque, colgante (donde el pasamanos llega al techo) y el del rellano (también colgante: recibe la
	# zanca por debajo del suelo); en la tercera planta, el de la esquina del hueco y el de la pared
	var y_g := AT_Y1 + 1.05
	_poste(Vector3(AT_X_POSTE_PIE, 0, AT_EJE), AT_Y0, _yn(AT_X_POSTE_PIE - 0.07) + 0.92 + 0.09)
	_poste(Vector3(AT_X_COLGANTE, 0, AT_EJE), _yn(AT_X_COLGANTE) + 0.06 - alto_z - 0.05, y_g, true)
	var x_pr := x_l - 0.07
	_poste(Vector3(x_pr, 0, AT_EJE), _yn(x_pr) + 0.06 - alto_z - 0.05, y_g, true)
	var x_e := float(AT_HUECO[2]) + 0.08
	_poste(Vector3(x_e, 0, AT_EJE), AT_Y1, y_g)
	_poste(Vector3(x_e, 0, AT_MURO + 0.075), AT_Y1, y_g)
	# barandilla de la tercera planta sobre el borde del hueco: del poste del rellano al colgante, a la esquina y a
	# la pared
	var pr := Vector3(x_pr, AT_Y1, AT_EJE)
	var pc := Vector3(AT_X_COLGANTE, AT_Y1, AT_EJE)
	var pe := Vector3(x_e, AT_Y1, AT_EJE)
	var pw := Vector3(x_e, AT_Y1, AT_MURO + 0.075)
	_baranda(pr, pc)
	_baranda(pc, pe)
	_baranda(pe, pw, 0.07, 0.07)
	# faldón de madera en los cantos del hueco (el borde de la losa)
	var x0 := float(AT_HUECO[0])
	var x1 := float(AT_HUECO[2])
	var zh := float(AT_HUECO[3])
	_k("zocalo", Vector3(x1, AT_Y1 - 0.212, zh), Vector3.LEFT, Vector3.UP, Vector3.FORWARD, Vector3(x1 - x0, 1, 1), MAD)
	_k("zocalo", Vector3(x1, AT_Y1 - 0.212, AT_MURO), Vector3.BACK, Vector3.UP, Vector3.LEFT, Vector3(zh - AT_MURO, 1, 1), MAD)
	# enjutas de tablas machihembradas. Por fuera (hacia el pasillo de la segunda planta): bajo el rellano y del muro
	# al poste colgante hasta el techo; del colgante al arranque, del suelo a la zanca.
	var zp := AT_BORDE - 0.02 - 0.024     # las tablas, 2 cm por detrás de la cara de la zanca
	# (las dos se juntan bajo el poste colgante: por encima de su perilla lo tapa el poste)
	_tablas(Vector3(AT_OESTE, AT_Y0, zp), Vector3.RIGHT, AT_X_COLGANTE - AT_OESTE, 0.0, 0.0, AT_TECHO - AT_Y0, AT_TECHO - AT_Y0, Vector3.BACK)
	var xq0 := AT_X_COLGANTE
	var xq1 := AT_PIE - ((AT_Y0 + ALTO_ZANCA - SOBRE_VUELO - AT_Y0) / R - 1.0) * T    # donde la zanca toca el suelo
	var bajo0 := _yn(xq0) + SOBRE_VUELO - alto_z - AT_Y0 + 0.02
	_tablas(Vector3(xq0, AT_Y0, zp), Vector3.RIGHT, xq1 - xq0, 0.0, 0.0, bajo0, 0.02, Vector3.BACK)
	# por dentro (hacia la escalera), encima de la zanca: del poste del rellano al colgante, de la zanca al techo
	var zi := AT_BORDE - 0.072 - 0.004
	var xi0 := AT_PIE - ((AT_TECHO - SOBRE_VUELO - AT_Y0) / R - 1.0) * T     # donde la zanca llega al techo
	var xi1 := AT_X_COLGANTE - 0.07
	var zt0 := AT_TECHO - AT_Y0
	var zt1 := _yn(xi1) + SOBRE_VUELO - AT_Y0
	_tablas(Vector3(xi0, AT_Y0, zi), Vector3.RIGHT, xi1 - xi0, zt0, zt1, AT_TECHO - AT_Y0, AT_TECHO - AT_Y0, Vector3.FORWARD)
	# choques: la rampa por la que se anda (la de datos.json ya es la nueva) y la pared del lado abierto, del muro
	# oeste al poste de arranque y del suelo al techo (por fuera es la enjuta; por dentro, los balaustres)
	_caja(Vector3((AT_OESTE + AT_X_POSTE_PIE) * 0.5, (AT_Y0 + AT_TECHO) * 0.5, AT_EJE), Vector3(AT_X_POSTE_PIE - AT_OESTE, AT_TECHO - AT_Y0, 0.06))

# =========================================================================== escalera principal
func _escalera_principal() -> void:
	var R1 := (EP_YR - EP_Y0) / 12.0
	var T1 := (EP_Z1 - EP_ZR) / 11.0
	var R2 := (EP_Y1 - EP_YR) / 12.0
	var T2 := (EP_X2 - EP_X1) / 11.0
	var ax := EP_X1 - 0.036          # eje de balaustres y postes del primer tramo (pasa bajo la lámpara del plano)
	var az := EP_Z2 - 0.036          # eje del segundo tramo
	var n0 := Vector3(EP_POSTE0.x, 0, EP_POSTE0.y)
	var n1 := Vector3(ax, 0, EP_ZR - 0.036)
	var n2 := Vector3(ax, 0, az)
	var n3 := Vector3(float(EP_HUECO[2]) + 0.07, 0, az)
	# primer tramo: sube hacia el sur pegado al muro oeste (s = distancia desde la primera tabica, hacia el sur)
	var c1 := {"pie": Vector3(EP_X1, EP_Y0, EP_Z1), "d": Vector3.FORWARD, "fuera": Vector3.RIGHT,
		"ancho": EP_X1 - EP_OESTE, "n": 12, "R": R1, "T": T1, "llegada": T1,
		"zanca": [EP_Z1 - (n0.z - 0.07), EP_Z1 - n1.z],
		"pasamanos": [EP_Z1 - (n0.z - 0.07) - 0.03, EP_Z1 - (n1.z + 0.07) + 0.03]}
	_tramo(c1)
	# segundo tramo: del rellano hacia el este pegado al muro sur (s = desde la primera tabica, hacia el este)
	var c2 := {"pie": Vector3(EP_X1, EP_YR, EP_Z2), "d": Vector3.RIGHT, "fuera": Vector3.BACK,
		"ancho": EP_Z2 - EP_SUR, "n": 12, "R": R2, "T": T2, "llegada": 0.3,
		"zanca": [n2.x - EP_X1, n3.x - EP_X1],
		"pasamanos": [(n2.x + 0.07) - EP_X1 - 0.03, (n3.x - 0.07) - EP_X1 + 0.03]}
	_tramo(c2)
	# postes: el de arranque (sin bola: encima va la lámpara de bronce), los dos del rellano (bajan al suelo y entre
	# ellos queda la entrada al hueco de debajo, el escondite), el de llegada (colgante, recibe la zanca) y los de la
	# barandilla de la segunda planta
	_poste(n0, EP_Y0, EP_TOPE_POSTE0, false, false)
	var y_rr := EP_YR + 1.05
	_poste(n1, EP_Y0, maxf(y_rr, _yv(c1, EP_Z1 - (n1.z + 0.07)) + PASAMANOS + 0.12))
	_poste(n2, EP_Y0, maxf(y_rr, _yv(c2, (n2.x + 0.07) - EP_X1) + PASAMANOS + 0.12))
	var y_g := EP_Y1 + 1.05
	_poste(n3, _yv(c2, n3.x - EP_X1) + SOBRE_VUELO - ALTO_ZANCA - 0.05, y_g, true)
	var esq := Vector3(n3.x, 0, float(EP_HUECO[3]) + 0.07)
	var m1 := Vector3(n3.x, 0, (n3.z + esq.z) * 0.5)
	var oeste := Vector3(EP_OESTE + 0.07, 0, esq.z)
	var m2 := Vector3((esq.x + oeste.x) * 0.5, 0, esq.z)
	for pp in [esq, m1, m2, oeste]:
		_poste(pp, EP_Y1, y_g)
	# barandillas: la del borde del rellano y la de la galería de la segunda planta
	_baranda(Vector3(n1.x, EP_YR, n1.z), Vector3(n2.x, EP_YR, n2.z))
	var a3 := Vector3(n3.x, EP_Y1, n3.z)
	_baranda(a3, Vector3(m1.x, EP_Y1, m1.z))
	_baranda(Vector3(m1.x, EP_Y1, m1.z), Vector3(esq.x, EP_Y1, esq.z))
	_baranda(Vector3(esq.x, EP_Y1, esq.z), Vector3(m2.x, EP_Y1, m2.z))
	_baranda(Vector3(m2.x, EP_Y1, m2.z), Vector3(oeste.x, EP_Y1, oeste.z))
	# faldón en los cantos del hueco de la segunda planta
	var hx1 := float(EP_HUECO[2])
	var hz1 := float(EP_HUECO[3])
	_k("zocalo", Vector3(hx1, EP_Y1 - 0.212, hz1), Vector3.LEFT, Vector3.UP, Vector3.FORWARD, Vector3(hx1 - EP_OESTE, 1, 1), MAD)
	_k("zocalo", Vector3(hx1, EP_Y1 - 0.212, EP_Z2), Vector3.BACK, Vector3.UP, Vector3.LEFT, Vector3(hz1 - EP_Z2, 1, 1), MAD)
	# el rellano: losa de tarima (por debajo, yeso), con faldón en el canto que da al vestíbulo y rodapié en las
	# paredes; su canto norte queda 3 cm detrás de la última tabica (el bloque de la arista lo tapa)
	var zr := EP_ZR - 0.03
	var yb := EP_YR - 0.2
	var cl := "suelo_pasillo"
	_quad(cl, Vector3(EP_OESTE, EP_YR, EP_SUR), Vector3(EP_OESTE, EP_YR, zr), Vector3(EP_X1, EP_YR, zr), Vector3(EP_X1, EP_YR, EP_SUR))
	_quad(cl, Vector3(EP_OESTE, yb, EP_SUR), Vector3(EP_X1, yb, EP_SUR), Vector3(EP_X1, yb, zr), Vector3(EP_OESTE, yb, zr))
	_quad(cl, Vector3(EP_X1, yb, zr), Vector3(EP_X1, yb, EP_SUR), Vector3(EP_X1, EP_YR, EP_SUR), Vector3(EP_X1, EP_YR, zr))
	_quad(cl, Vector3(EP_OESTE, yb, zr), Vector3(EP_X1, yb, zr), Vector3(EP_X1, EP_YR, zr), Vector3(EP_OESTE, EP_YR, zr))
	_k("zocalo", Vector3(EP_X1, EP_YR - 0.212, EP_SUR), Vector3.BACK, Vector3.UP, Vector3.RIGHT, Vector3(zr - EP_SUR, 1, 1), MAD)
	_k("zocalo", Vector3(EP_OESTE, EP_YR, EP_ZR - T1), Vector3.FORWARD, Vector3.UP, Vector3.RIGHT, Vector3(EP_ZR - T1 - EP_SUR, 1, 1), MAD)
	_k("zocalo", Vector3(EP_OESTE, EP_YR, EP_SUR), Vector3.RIGHT, Vector3.UP, Vector3.BACK, Vector3(EP_X1 - 0.03 - EP_OESTE, 1, 1), MAD)
	# techo inclinado de yeso bajo el segundo tramo (por debajo se pasa a la puerta del pasillo trasero): 2 cm por
	# debajo de las esquinas de atrás de los peldaños (las más bajas de cada uno), hasta el borde del suelo de arriba,
	# y ahí un frente vertical hasta el techo
	var x_top := float(EP_HUECO[2])
	var zi := EP_Z2 - 0.072
	var y_a := _yv(c2, 0.0) - 2.0 * R2 - 0.02
	var y_b := _yv(c2, x_top - EP_X1) - 2.0 * R2 - 0.02
	_quad(cl, Vector3(EP_X1, y_a, zi), Vector3(EP_X1, y_a, EP_SUR), Vector3(x_top, y_b, EP_SUR), Vector3(x_top, y_b, zi))
	_quad(cl, Vector3(x_top, y_b, zi), Vector3(x_top, y_b, EP_SUR), Vector3(x_top, EP_Y1 - 0.18, EP_SUR), Vector3(x_top, EP_Y1 - 0.18, zi))
	# enjuta del primer tramo (cerrado por debajo con tablas, 2 cm detrás de la zanca) y pared del hueco de debajo
	# del rellano por el lado del primer tramo
	var xp := EP_X1 - 0.02 - 0.024
	var s_suelo := ((ALTO_ZANCA - SOBRE_VUELO) / R1 - 1.0) * T1      # donde la zanca toca el suelo
	var z_a := EP_Z1 - s_suelo
	var alto_b := _yv(c1, EP_Z1 - n1.z) + SOBRE_VUELO - ALTO_ZANCA - EP_Y0 + 0.02
	_tablas(Vector3(xp, EP_Y0, z_a), Vector3.FORWARD, z_a - n1.z, 0.0, 0.0, 0.02, alto_b, Vector3.RIGHT)
	_tablas(Vector3(EP_OESTE, EP_Y0, zr), Vector3.RIGHT, n1.x - EP_OESTE, 0.0, 0.0, yb - EP_Y0, yb - EP_Y0, Vector3.FORWARD)
	# choques: lado abierto del primer tramo (también cierra lo de debajo), pared del hueco del rellano, barandilla
	# del rellano (por debajo se entra al hueco agachado) y lado abierto del segundo tramo (por debajo se pasa)
	_caja(Vector3(ax, (EP_Y0 + EP_YR + 1.1) * 0.5, (n0.z - 0.07 + n1.z) * 0.5), Vector3(0.06, EP_YR + 1.1 - EP_Y0, n0.z - 0.07 - n1.z))
	_caja(Vector3((EP_OESTE + n1.x) * 0.5, (EP_Y0 + yb) * 0.5, zr - 0.02), Vector3(n1.x - EP_OESTE, yb - EP_Y0, 0.06))
	_caja(Vector3(ax, EP_YR + 0.55, (n1.z + n2.z) * 0.5), Vector3(0.06, 1.1, n1.z - n2.z))
	_choque_lado(c2, -0.04, n3.x - EP_X1)

## Arrimadero inclinado de cuarterones en la pared de una escalera (de Zarek: módulos de dos peldaños con los
## montantes verticales). p0 = cara de la pared a la altura donde empieza; sube `alto` en `run` metros a lo largo
## de `d`; `fuera` = hacia la escalera.
func _arrimadero(p0: Vector3, d: Vector3, run: float, alto: float, fuera: Vector3) -> void:
	const RM := 0.52
	const HM := 0.38
	var nmod := maxi(1, int(round(run / RM)))
	var run_m := run / nmod
	var rise_m := alto / nmod
	var sx := run_m / RM
	var sube := d.dot(Vector3.UP.cross(fuera)) > 0.0
	for k in nmod:
		if sube:
			var o := p0 + d * (run_m * k) + Vector3(0, rise_m * k, 0)
			_k("arrimadero_rampa", o, d + Vector3.UP * ((rise_m - HM) / RM / sx), Vector3.UP, fuera, Vector3(sx, 1, 1), ARRIM)
		else:
			var o := p0 + d * (run_m * (nmod - k)) + Vector3(0, rise_m * (nmod - k), 0)
			_k("arrimadero_rampa_b", o, -d + Vector3.UP * ((HM - rise_m) / RM / sx), Vector3.UP, fuera, Vector3(sx, 1, 1), ARRIM)

## El suelo del pasillo de la tercera planta con el hueco nuevo (la malla del plano tenía el hueco viejo, más al
## oeste y sin rellano). Losa de 18 cm: tarima arriba, techo de yeso abajo (lo pone el material) y los cantos del
## hueco. Con su choque.
func _suelo_tercera() -> void:
	var x0 := -4.0
	var x1 := 3.0
	var z0 := -9.0
	var z1 := 2.0
	var hx0 := float(AT_HUECO[0])
	var hz0 := float(AT_HUECO[1])
	var hx1 := float(AT_HUECO[2])
	var hz1 := float(AT_HUECO[3])
	var arr := AT_Y1
	var aba := AT_Y1 - ESP_LOSA
	var rects := [[x0, hz1, x1, z1], [x0, z0, hx0, hz1], [hx1, z0, x1, hz1], [hx0, z0, hx1, hz0]]
	var clave := "suelo_pasillo"
	var caras := PackedVector3Array()
	for r in rects:
		var a := float(r[0])
		var b := float(r[1])
		var c := float(r[2])
		var d := float(r[3])
		# arriba (mira hacia arriba) y abajo
		_quad(clave, Vector3(a, arr, b), Vector3(a, arr, d), Vector3(c, arr, d), Vector3(c, arr, b))
		_quad(clave, Vector3(a, aba, b), Vector3(c, aba, b), Vector3(c, aba, d), Vector3(a, aba, d))
	# cantos del hueco (miran hacia dentro del hueco)
	_quad(clave, Vector3(hx0, aba, hz1), Vector3(hx1, aba, hz1), Vector3(hx1, arr, hz1), Vector3(hx0, arr, hz1))
	_quad(clave, Vector3(hx1, aba, hz1), Vector3(hx1, aba, hz0), Vector3(hx1, arr, hz0), Vector3(hx1, arr, hz1))
	_quad(clave, Vector3(hx0, aba, hz0), Vector3(hx0, aba, hz1), Vector3(hx0, arr, hz1), Vector3(hx0, arr, hz0))
	# choque: una caja por rectángulo
	for r in rects:
		var a := float(r[0])
		var b := float(r[1])
		var c := float(r[2])
		var d := float(r[3])
		_caja(Vector3((a + c) * 0.5, (arr + aba) * 0.5, (b + d) * 0.5), Vector3(c - a, ESP_LOSA, d - b))

## La ventana del muro sur de la segunda planta quedaba detrás de la escalera (los peldaños la cruzaban): tapiada
## por dentro, enlucida como el resto de la pared. Por fuera sigue la ventana (con el tapiado detrás del cristal).
func _ventana_tapiada() -> void:
	var z := AT_MURO + 0.004
	_quad("muroDentro", Vector3(-1.48, 5.17, z), Vector3(0.48, 5.17, z), Vector3(0.48, 6.98, z), Vector3(-1.48, 6.98, z))
