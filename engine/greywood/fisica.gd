extends Node
class_name GwFisica
## Física de verdad en GREYWOOD.
## - Las cosas sueltas de la casa (libros, tazas, jarrones, cubos, cajas, sillas, barriles, baúles, cestos,
##   muñecos, botas, cráneos…) pasan a ser cuerpos con física (ZarekObjetoFisico de Zarek: suenan al golpear
##   según su material, lo de cerámica o cristal se rompe si choca fuerte, y quien escucha lo oye). Empiezan
##   dormidas: no cuestan nada hasta que algo las toca.
## - Evan choca con ellas y las empuja al andar (AetherPlayerFP._empujar); las ligeras se cogen con USAR (COGER),
##   se sueltan con USAR (SOLTAR) y se lanzan (LANZAR): lo lanzado hace ruido donde cae y Damian va a mirar.
## - Damian aparta de una patada lo que tiene delante.
## Solo se vuelve física una pieza que está apoyada en algo sólido y que no está metida en nada (si no, al
## despertar saltaría o se caería a través del mueble). GW_SIN=fisica lo quita; GW_VER_FISICA=1 imprime cada una.

const CAPA := 8               # capa de los objetos con física (la de Zarek)
const MAX_COGER := 10.0       # kg: lo que se puede levantar con las manos
const DIST_COGER := 2.4

# modelo → [sonido, rompible, masa en kg]
const SUELTOS := {
	# madera
	"wooden_crate_01": ["golpe_madera", false, 9.0], "wooden_crate_02": ["golpe_madera", false, 9.0],
	"wooden_bucket_01": ["golpe_madera", false, 2.0], "wooden_bucket_02": ["golpe_madera", false, 2.0],
	"dining_chair_02": ["golpe_madera", false, 5.5], "painted_wooden_chair_01": ["golpe_madera", false, 5.0],
	"painted_wooden_chair_02": ["golpe_madera", false, 5.0], "vict_antique_chair": ["golpe_madera", false, 6.0],
	"obj_dry_firewood": ["golpe_madera", false, 6.0], "obj_firewood": ["golpe_madera", false, 4.0],
	"wicker_basket_02": ["golpe_madera", false, 1.2], "obj_wooden_plate": ["golpe_madera", false, 0.4],
	"carved_wooden_plate": ["golpe_madera", false, 0.5], "coci_wooden_cutting_board": ["golpe_madera", false, 0.8],
	"wooden_bowl_01": ["golpe_madera", false, 0.4], "jugu_rocking_horse": ["golpe_madera", false, 6.0],
	"obj_loshadka_rocking_horse_woode": ["golpe_madera", false, 6.0], "standing_picture_frame_02": ["golpe_madera", false, 0.8],
	"jugu_music_box_prop": ["golpe_madera", false, 0.8], "obj_classic_coffee_grinder": ["golpe_madera", false, 2.0],
	"s_baul_viaje": ["golpe_madera", false, 18.0], "Barrel_01": ["golpe_madera", false, 38.0],
	"wine_barrel_01": ["golpe_madera", false, 42.0], "treasure_chest": ["golpe_madera", false, 14.0],
	# cartón y tela
	"cardboard_box_01": ["impacto_tela", false, 1.5], "s_cesto_ropa": ["impacto_tela", false, 1.5],
	"obj_sack_v1": ["impacto_tela", false, 8.0], "obj_craft_teddy_bear_photogramme": ["impacto_tela", false, 0.4],
	"t_mu_polly": ["impacto_tela", false, 0.6], "ropa_boots": ["impacto_tela", false, 1.2],
	"s_maleta_vieja": ["impacto_tela", false, 4.0], "food_apple_01": ["impacto_tela", false, 0.15],
	"s_pajaro_muerto": ["impacto_tela", false, 0.3],
	# libros
	"obj_old_book": ["impacto_libro", false, 0.6], "obj_old_book_3": ["impacto_libro", false, 0.6],
	"obj_old_book_5": ["impacto_libro", false, 0.6], "obj_museums_old_book_1767": ["impacto_libro", false, 0.8],
	"coti_simple_bookstack": ["impacto_libro", false, 2.5], "obj_stack_of_old_books": ["impacto_libro", false, 3.0],
	"vict_old_books___free_download": ["impacto_libro", false, 2.0],
	# cerámica y cristal (se rompen)
	"obj_cup_and_plate": ["impacto_ceramica", true, 0.35], "obj_floral_vase": ["impacto_ceramica", true, 1.0],
	"obj_flower_vase": ["impacto_ceramica", true, 1.0], "obj_jar": ["impacto_ceramica", true, 0.6],
	"obj_porcelain_perfume_bottle": ["rotura_vidrio", true, 0.3], "s_orinal": ["impacto_ceramica", true, 1.0],
	"s_aguamanil": ["impacto_ceramica", true, 3.0],
	# metal
	"brass_vase_01": ["impacto_metal", false, 1.5], "brass_vase_03": ["impacto_metal", false, 1.5],
	"s_cazo_cobre": ["impacto_metal", false, 1.2], "s_olla_vieja": ["impacto_metal", false, 2.0],
	"obj_old_lantern": ["impacto_metal", false, 1.0], "obj_candlestick": ["impacto_metal", false, 0.8],
	"watering_can_metal_01": ["impacto_metal", false, 1.2], "s_martillo_clavos": ["impacto_metal", false, 0.7],
	"obj_birdcage_3": ["impacto_metal", false, 2.0], "s_paraguero": ["impacto_metal", false, 3.0],
	# más cosas que se caen, se empujan o ruedan
	"ropa_folded_newspaper": ["impacto_libro", false, 0.3], "obj_old_candelabra": ["impacto_metal", false, 2.2], "obj_floor_globe": ["golpe_madera", false, 7.0],
	"obj_coat_rack": ["golpe_madera", false, 6.0], "t_silla_ruedas_antigua": ["impacto_metal", false, 14.0], "t_macetas": ["impacto_ceramica", false, 5.0],
	"painted_wooden_bench": ["golpe_madera", false, 13.0], "obj_old_pickaxe": ["impacto_metal", false, 3.0],
	# huesos
	"x_huesos_free_human_skull": ["huesos", false, 1.2],
}
# piezas con estas etiquetas nunca se mueven (la historia, lo que encienden las luces, lo que se mece solo…)
const NO_TAGS := ["maya", "mascaras", "reloj", "retrato", "fotos", "fotos_ines", "sello", "bocetos", "radio", "mecedora",
	"vive", "mesa_puesta", "llama", "cirio", "tela", "cortina_mov", "alfombra", "techo", "bombilla", "aplique",
	"lampara_e", "lampara_fallo", "arana", "fuego", "mantel", "lampara", "farol", "cable", "bombilla_pendulo", "taller"]

var juego: Node
var cuerpos: Array = []        # ZarekObjetoFisico
var llevado: RigidBody3D = null
var _capa_llevado := CAPA
var _t_patada := 0.0
var lanzados := 0

func construir(j: Node, interior: GwInterior) -> void:
	juego = j
	if ZarekJuego.movil() and juego.player and juego.player.camera:
		_pon_velo(juego.player.camera)
	var w: PhysicsDirectSpaceState3D = juego.get_world_3d().direct_space_state
	# de mayor a menor: lo de encima de una caja que se vuelve física se apoya en ella (y viaja con ella)
	var cand: Array = []
	for e in interior.piezas_nodos:
		var n: Node3D = e[0]
		var p: Dictionary = e[1]
		var nombre := String(p["m"]).get_file()
		if not SUELTOS.has(nombre) or String(p.get("t", "")) in NO_TAGS:
			continue
		if not is_instance_valid(n) or not n.is_inside_tree():
			continue
		cand.append([n, p, nombre, float(SUELTOS[nombre][2])])
	cand.sort_custom(func(a, b): return float(a[3]) > float(b[3]))
	var llamas: Array = []
	for l in interior.llamas:
		if is_instance_valid(l):
			llamas.append((l as Node3D).global_position)
	var ver := OS.get_environment("GW_VER_FISICA") != ""
	var hechos := 0
	var por := {"apoyo": 0, "metido": 0, "llama": 0, "grande": 0}
	for c in cand:
		var n: Node3D = c[0]
		var nombre: String = c[2]
		var info: Array = SUELTOS[nombre]
		# la caja del modelo en su propio espacio (sin escala del cuerpo: un cuerpo con física no se escala)
		var caja := _caja_local(n)
		if caja.size == Vector3.ZERO or maxf(caja.size.x, maxf(caja.size.y, caja.size.z)) > 2.2:
			por["grande"] += 1
			continue
		var rot := Basis(Vector3.UP, n.global_rotation.y)
		var centro: Vector3 = n.global_position + rot * caja.get_center()
		var base_y := centro.y - caja.size.y * 0.5
		# una vela encendida encima: no (la llama se quedaría en el aire)
		var con_llama := false
		for lp in llamas:
			if Vector2(lp.x - centro.x, lp.z - centro.z).length() < 0.35 and lp.y > base_y and lp.y < base_y + caja.size.y + 0.4:
				con_llama = true
				break
		if con_llama:
			por["llama"] += 1
			continue
		# apoyado en algo sólido (suelo, mueble con choque u otro objeto que ya es físico)
		var q := PhysicsRayQueryParameters3D.create(Vector3(centro.x, base_y + 0.06, centro.z), Vector3(centro.x, base_y - 0.12, centro.z), 1 | CAPA)
		var h := w.intersect_ray(q)
		if h.is_empty():
			por["apoyo"] += 1
			if ver:
				print("GW física: %s sin apoyo en %s" % [nombre, str(centro.snapped(Vector3.ONE * 0.01))])
			continue
		# no metido en nada sólido (al despertar saldría disparado)
		var bx := BoxShape3D.new()
		bx.size = caja.size * Vector3(0.8, 0.8, 0.8)
		var qs := PhysicsShapeQueryParameters3D.new()
		qs.shape = bx
		qs.transform = Transform3D(rot, centro + Vector3(0, 0.04, 0))
		qs.collision_mask = 1 | CAPA
		if not w.intersect_shape(qs, 1).is_empty():
			por["metido"] += 1
			if ver:
				print("GW física: %s metido en algo en %s" % [nombre, str(centro.snapped(Vector3.ONE * 0.01))])
			continue
		_hacer_fisico(n, caja, rot, info)
		hechos += 1
	# Evan choca con ellas (y así las empuja); Damian las aparta de una patada
	(juego.player as AetherPlayerFP).collision_mask |= CAPA
	for e in interior.piezas_nodos:
		if is_instance_valid(e[0]) and String(e[1].get("t", "")) in ["", "<null>"] and COLGADOS.any(func(k): return k in String(e[1]["m"])):
			_cuadros.append(e[0])
	(juego.player as AetherPlayerFP).roza.connect(_roza)
	print("GW física: %d objetos con física (sin apoyo %d, metidos %d, con vela %d, grandes %d)" % [hechos, por["apoyo"], por["metido"], por["llama"], por["grande"]])

## Caja de todas las mallas de la pieza en un espacio girado como ella (con su escala), con el origen en el
## origen de la pieza.
## Una cosa nueva (puesta por código después de construir) pasa a tener física.
func hacer_suelto(n: Node3D, sonido: String, rompible: bool, masa: float) -> void:
	var caja := _caja_local(n)
	if caja.size.length() < 0.01:
		return
	_hacer_fisico(n, caja, Basis(Vector3.UP, n.global_rotation.y), [sonido, rompible, masa])

func _caja_local(n: Node3D) -> AABB:
	var inv := Transform3D(Basis(Vector3.UP, n.global_rotation.y), n.global_position).affine_inverse()
	var caja := AABB()
	var primera := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null:
			continue
		var t := inv * g.global_transform
		var a := g.mesh.get_aabb()
		for i in 8:
			var pt := t * a.get_endpoint(i)
			if primera:
				caja = AABB(pt, Vector3.ZERO)
				primera = false
			else:
				caja = caja.expand(pt)
	return caja

func _hacer_fisico(n: Node3D, caja: AABB, rot: Basis, info: Array) -> void:
	var padre := n.get_parent()
	var rb := ZarekObjetoFisico.new()
	rb.name = "Fisico_" + n.name
	rb.mass = float(info[2])
	rb.sonido = String(info[0])
	rb.set_meta("sonido", String(info[0]))
	rb.rompible = bool(info[1])
	rb.linear_damp = 0.15
	rb.angular_damp = 0.6
	var pm := PhysicsMaterial.new()
	pm.friction = 0.85
	pm.bounce = 0.12 if rb.rompible else 0.05
	rb.physics_material_override = pm
	padre.add_child(rb)
	rb.global_transform = Transform3D(rot, n.global_position)
	var gt := n.global_transform
	padre.remove_child(n)
	rb.add_child(n)
	n.global_transform = gt
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(maxf(caja.size.x * 0.96, 0.04), maxf(caja.size.y * 0.98, 0.03), maxf(caja.size.z * 0.96, 0.04))
	cs.shape = bx
	cs.position = caja.get_center()
	rb.add_child(cs)
	rb.sleeping = true
	cuerpos.append(rb)

# ------------------------------------------------------------------ la casa responde
## Lo que está suelto no se mueve solo porque sí: un portazo, un trueno encima, Damian a golpes con una puerta o ella pasando cerca lo hacen temblar,
## y a veces algo se cae; lo que cuelga se balancea. Y correr pegado a los muebles tira lo que tienen encima: hace ruido, y él lo oye.
const COLGADOS := ["picture_frame", "newton_portrait", "crucifix", "wall_clock", "deerhead"]
const FUERTES := {"portazo": 1.0, "golpes": 0.7, "impacto_mueble": 0.5, "damian_rugido": 0.35, "susto": 0.0}
var _cuadros: Array = []
var _t_tiembla := 0.0
var _t_ella := 1.0
var _t_cuadro := 60.0
var _rng := RandomNumberGenerator.new()

## Los sueltos a menos de r metros, de cerca a lejos.
func _cerca_de(p: Vector3, r: float, tope: int, pesa := 99.0) -> Array:
	var l := []
	for c in cuerpos:
		if not is_instance_valid(c) or c == llevado or (c as RigidBody3D).freeze or (c as RigidBody3D).mass > pesa:
			continue
		var d := (c as RigidBody3D).global_position.distance_to(p)
		if d < r:
			l.append([d, c])
	l.sort_custom(func(a, b): return a[0] < b[0])
	return l.slice(0, tope)

func tiembla(p: Vector3, r: float, k: float) -> int:
	var l := _cerca_de(p, r, 9, 9.0)
	for x in l:
		var c: RigidBody3D = x[1]
		var u: float = k * (1.0 - float(x[0]) / r * 0.7)
		c.set_meta("pateado", Time.get_ticks_msec())      # esto no lo hace Evan: él no viene por ello
		c.sleeping = false
		c.apply_central_impulse(Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(0.5, 1.0), _rng.randf_range(-0.5, 0.5)) * c.mass * u)
		c.apply_torque_impulse(Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)) * c.mass * u * 0.03)
	return l.size()

func al_sonar(nombre: String, p: Vector3, db: float) -> void:
	if not FUERTES.has(nombre) or db < -1.0 or juego.player == null or p.distance_to(juego.player.global_position) > 14.0 or Time.get_ticks_msec() * 0.001 < _t_tiembla:
		return
	var k: float = FUERTES[nombre]
	if k <= 0.0:
		return
	_t_tiembla = Time.get_ticks_msec() * 0.001 + 0.25
	tiembla(p, 3.4, 1.5 * k)
	juego.interior.mecer_cerca(p + Vector3(0, 1.4, 0), 6.0, 0.11 * k)
	if k > 0.6 and _rng.randf() < 0.3:
		descuelga(p, 3.2)

func trueno() -> void:
	var p: Vector3 = juego.player.global_position
	tiembla(p, 7.0, 0.5)
	juego.interior.mecer_cerca(p + Vector3(0, 2.4, 0), 9.0, 0.03)
	if _rng.randf() < 0.12:
		descuelga(p, 5.0)

## Un cuadro se suelta del clavo. Como mucho, uno cada minuto y medio.
func descuelga(p: Vector3, r: float) -> bool:
	if _t_cuadro > 0.0:
		return false
	for n in _cuadros:
		if not is_instance_valid(n) or (n as Node3D).global_position.distance_to(p + Vector3(0, 1.4, 0)) > r:
			continue
		_cuadros.erase(n)
		_t_cuadro = 90.0
		var antes := cuerpos.size()
		var q: Vector3 = (n as Node3D).global_position
		hacer_suelto(n, "golpe_madera", false, 1.8)
		if cuerpos.size() > antes:
			var rb: RigidBody3D = cuerpos.back()
			var v: Vector3 = juego.player.global_position - q
			v.y = 0.0
			rb.set_meta("pateado", Time.get_ticks_msec())
			rb.sleeping = false
			rb.apply_central_impulse(v.normalized() * rb.mass * 0.55)
			ZarekSonido.en(juego, "gw_clic", q, -8.0, 8.0, 0.6)
			return true
	return false

## El hombro contra un mueble, corriendo: lo que tiene encima se va al suelo.
func _roza(lado: float) -> void:
	var pl: AetherPlayerFP = juego.player
	if Vector2(pl.velocity.x, pl.velocity.z).length() < 3.3:
		return
	var p := pl.global_position + pl.global_basis.x * lado * 0.6 + Vector3(0, 0.8, 0)
	for x in _cerca_de(p, 1.0, 2, 4.0):
		var c: RigidBody3D = x[1]
		if c.global_position.y < pl.global_position.y + 0.35:
			continue
		var h: Vector3 = pl.velocity.normalized() * 1.2 - pl.global_basis.x * lado * 1.5 + Vector3(0, 0.7, 0)
		c.sleeping = false
		c.apply_central_impulse(h * c.mass)
		c.apply_torque_impulse(Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * c.mass * 0.06)
		if juego.get("partida") != null and juego.partida:
			juego.partida.vibrar(40, 0.5)
			juego.partida.consejo("tirar", "Corriendo pegado a los muebles se tiran cosas. Y él las oye caer.")

func _vive(delta: float) -> void:
	_t_cuadro -= delta
	_t_ella -= delta
	if _t_ella > 0.0:
		return
	_t_ella = 0.55
	# ella pasa y las cosas pequeñas tiemblan: se la nota antes de verla
	var ma = juego.get("madre")
	if ma == null or not is_instance_valid(ma) or not ma.visible or ma.has_meta("foto"):
		return
	var pl: Vector3 = juego.player.global_position
	if absf(ma.global_position.y - pl.y) < 2.5 and ma.global_position.distance_to(pl) < 11.0 and juego.partida and juego.partida.recuerda:
		if tiembla(ma.global_position, 2.6, 0.34) > 0 and _rng.randf() < 0.05:
			descuelga(ma.global_position, 2.6)

# ------------------------------------------------------------------ coger, soltar, lanzar
## Lo que hay delante para coger (o, si ya llevas algo, soltarlo).
func buscar(cam: Camera3D) -> Dictionary:
	if llevado:
		if not is_instance_valid(llevado):
			llevado = null
			return {}
		return {"s": 0.0, "llevado": true}
	var o := cam.global_position
	var f := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(o, o + f * DIST_COGER, 1 | CAPA)
	q.exclude = [(juego.player as CollisionObject3D).get_rid()]
	var h: Dictionary = juego.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or not (h["collider"] is ZarekObjetoFisico):
		return {}
	var rb: ZarekObjetoFisico = h["collider"]
	if rb.mass > MAX_COGER:
		return {}
	return {"s": o.distance_to(h["position"]) + 0.15, "rb": rb}

func texto(o: Dictionary) -> String:
	return "SOLTAR" if o.get("llevado", false) else "COGER"

func usar(o: Dictionary) -> void:
	if o.get("llevado", false):
		soltar(false)
	elif o.has("rb"):
		coger(o["rb"])

# ------------------------------------------------------------------ EXAMINAR
## Lo que llevas en las manos se mira de cerca: delante de la cara, iluminado, con el fondo desenfocado; se gira
## arrastrando el dedo (o el ratón). Algunas cosas esconden algo por detrás o por debajo (DETALLES). USAR o
## EXAMINAR otra vez lo devuelve a las manos.
const DESCRIBE := {
	"impacto_libro": "Un libro hinchado de humedad. Las páginas se pegan unas a otras.",
	"rotura_ceramica": "Porcelana fina, desportillada. Tiene restos secos de algo oscuro.",
	"vidrio": "Cristal sucio. Al mirarlo a contraluz, hay huellas de dedos pequeños.",
	"impacto_metal": "Metal frío, con óxido en las juntas.",
	"golpe_madera": "Madera vieja, carcomida. Huele a cerrado.",
	"impacto_tela": "Tela mohosa. Pesa más de lo que debería.",
	"huesos": "Hueso de verdad. Tiene marcas de dientes.",
}
# modelo → texto al verle la parte de atrás o de abajo
const DETALLES := {
	"standing_picture_frame_02": "Detrás del marco, a lápiz: «Para mamá, que ya no parpadea. Damian, 9 años».",
	"t_mu_polly": "En la espalda de la muñeca hay una costura nueva. Dentro se nota algo duro… un diente.",
	"obj_craft_teddy_bear_photogramme": "Tiene un nombre bordado en la pata: «DAMIAN». El relleno huele a quemado.",
	"jugu_music_box_prop": "Debajo de la caja, grabado con una punta: «A. VARNE, 1909». Era de ella, de niña. La cuerda está rota.",
	"o_muneca": "La nuca de la muñeca está pintada con un ojo. Bajo el vestido, una etiqueta con letra de niño: «así mamá me ve aunque esté abajo».",
	"o_foto_rota": "Detrás de la foto hay una fecha (1902) y una lista de nombres. El último está tachado con fuerza.",
}
var examinando := false
var ultimo_lanzado: RigidBody3D = null     # armas.gd mira si le da a Damian
var t_lanzado := 0
var _ex_luz: OmniLight3D = null
var _ex_attr: CameraAttributes = null
var _ex_velo: MeshInstance3D = null
var _ex_giro := Vector2.ZERO
var _ex_t := 0.0
var _ex_visto := false

func _modelo_de(rb: Node) -> String:
	for c in rb.get_children():
		if c is Node3D and (c as Node3D).scene_file_path != "":
			return (c as Node3D).scene_file_path.get_file().get_basename()
	return String(rb.get_meta("modelo", ""))

## En el teléfono, lo de detrás se oscurece en vez de desenfocarse. Para desenfocar, el motor cambia el lienzo entero y tiene que preparar otra vez todo lo que
## se ve: la primera vez, la imagen se quedaba parada.
func _pon_velo(cam: Camera3D) -> void:
	_ex_velo = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(6.0, 4.0)
	_ex_velo.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.008, 0.01, 0.013, 0.0)
	m.disable_fog = true
	m.render_priority = 40
	_ex_velo.material_override = m
	_ex_velo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ex_velo.set_meta("sin_salas", true)
	_ex_velo.visible = false
	cam.add_child(_ex_velo)

func examinar(si: bool) -> void:
	if si == examinando or (si and llevado == null):
		return
	examinando = si
	var pl: AetherPlayerFP = juego.player
	var cam := pl.camera
	pl.frozen = si
	if si:
		llevado.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		llevado.freeze = true
		_ex_giro = Vector2.ZERO
		_ex_t = 0.0
		_ex_visto = false
		_ex_luz = OmniLight3D.new()
		_ex_luz.light_energy = 1.4
		_ex_luz.omni_range = 1.6
		_ex_luz.light_color = Color(1.0, 0.95, 0.88)
		cam.add_child(_ex_luz)
		_ex_luz.position = Vector3(0.25, 0.2, -0.05)
		if _ex_velo:
			var tam := 0.3
			for c in llevado.get_children():
				if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
					var b: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
					tam = b.length()
			_ex_velo.position = Vector3(0, 0, -(0.32 + tam * 1.5 + 0.06))
			(_ex_velo.material_override as StandardMaterial3D).albedo_color.a = 0.0
			_ex_velo.visible = true
		else:
			_ex_attr = cam.attributes
			var at := CameraAttributesPractical.new()
			at.dof_blur_far_enabled = true
			at.dof_blur_far_distance = 0.75
			at.dof_blur_far_transition = 0.5
			at.dof_blur_amount = 0.12
			cam.attributes = at
		var m := _modelo_de(llevado)
		var t: String = DESCRIBE.get(String(llevado.get_meta("sonido", "")), "")
		if m.begins_with("o_muneca"):
			t = "Una muñeca de porcelana antigua. Los ojos de cristal siguen la luz."
		juego.aviso((t + "\n" if t != "" else "") + "Arrastra para girarlo.")
		ZarekSonido.en(juego, "impacto_tela", llevado.global_position, -22.0, 4.0, 1.5)
	else:
		if is_instance_valid(llevado):
			llevado.freeze = false
		if _ex_luz:
			_ex_luz.queue_free()
			_ex_luz = null
		if _ex_velo:
			_ex_velo.visible = false
		else:
			cam.attributes = _ex_attr

func _input(ev: InputEvent) -> void:
	if not examinando:
		return
	if ev is InputEventScreenDrag:
		_ex_giro += (ev as InputEventScreenDrag).relative * 0.012
	elif ev is InputEventMouseMotion and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		_ex_giro += (ev as InputEventMouseMotion).relative * 0.008

func _examinar_tick(delta: float) -> void:
	if not is_instance_valid(llevado):
		examinar(false)
		return
	var cam: Camera3D = juego.player.camera
	var f := -cam.global_transform.basis.z
	var tam := 0.3
	for c in llevado.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			var s: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
			tam = maxf(s.x, maxf(s.y, s.z))
	var meta := cam.global_position + f * (0.32 + tam * 0.9)
	var tr := llevado.global_transform
	tr.origin = tr.origin.lerp(meta, minf(1.0, delta * 10.0))
	# girar con el dedo: alrededor del «arriba» y la «derecha» de la cámara
	if _ex_giro != Vector2.ZERO:
		var b := tr.basis
		b = Basis(cam.global_transform.basis.y, _ex_giro.x) * b
		b = Basis(cam.global_transform.basis.x, _ex_giro.y) * b
		tr.basis = b.orthonormalized()
		_ex_giro = Vector2.ZERO
	llevado.global_transform = tr
	_ex_t += delta
	if _ex_velo:
		(_ex_velo.material_override as StandardMaterial3D).albedo_color.a = 0.62 * smoothstep(0.0, 0.35, _ex_t)
	# un detalle escondido: cuando la parte de atrás (o de abajo) mira hacia ti
	if not _ex_visto and _ex_t > 0.6:
		var m := _modelo_de(llevado)
		var det := ""
		for k in DETALLES:
			if m.begins_with(k):
				det = DETALLES[k]
		if det != "":
			var hacia_ti := (cam.global_position - llevado.global_position).normalized()
			var atras := (-llevado.global_transform.basis.z).normalized().dot(hacia_ti) > 0.6
			var abajo := (-llevado.global_transform.basis.y).normalized().dot(hacia_ti) > 0.6
			if atras or abajo:
				_ex_visto = true
				juego.aviso(det)
				ZarekSonido.en(juego, "pagina", llevado.global_position, -14.0, 4.0)
				if juego.get("terror"):
					juego.terror.subir(3.0)

func coger(rb: RigidBody3D) -> void:
	if juego.get("partida") != null:
		juego.partida.nota("coge")
	llevado = rb
	if juego.get("evan") != null:
		juego.evan.mano.toca(rb.global_position, 2.2)
	_capa_llevado = rb.collision_layer
	# mientras lo llevas no choca contigo (sí con todo lo demás: no atraviesa paredes)
	rb.collision_layer = 0
	rb.sleeping = false
	rb.gravity_scale = 0.0
	ZarekSonido.en(juego, "impacto_tela", rb.global_position, -20.0, 6.0, 1.4)

func soltar(lanzar: bool) -> void:
	if examinando:
		examinar(false)
	if llevado == null or not is_instance_valid(llevado):
		llevado = null
		return
	var rb := llevado
	llevado = null
	rb.collision_layer = _capa_llevado
	rb.gravity_scale = 1.0
	if lanzar:
		if juego.get("evan") != null:
			juego.evan.mano.accion("lanzar")
		var cam: Camera3D = juego.player.camera
		var f := -cam.global_transform.basis.z
		var v := clampf(11.0 - rb.mass * 0.6, 4.0, 10.0)
		rb.linear_velocity = f * v + Vector3(0, 1.2, 0)
		juego.interior.mecer_cerca(rb.global_position + f * 2.0 + Vector3(0, 0.6, 0), 2.6, 0.05)
		rb.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-4, 4), randf_range(-6, 6))
		lanzados += 1
		ultimo_lanzado = rb
		t_lanzado = Time.get_ticks_msec()
	else:
		rb.linear_velocity *= 0.3

func _physics_process(delta: float) -> void:
	_vive(delta)
	if examinando:
		_examinar_tick(delta)
	elif llevado:
		if not is_instance_valid(llevado):
			llevado = null
			return
		var cam: Camera3D = juego.player.camera
		var f := -cam.global_transform.basis.z
		var tam := 0.5
		for c in llevado.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
				var s: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
				tam = maxf(s.x, maxf(s.y, s.z))
		var meta := cam.global_position + f * (0.75 + tam * 0.6) + Vector3(0, -0.18, 0)
		var d := meta - llevado.global_position
		if d.length() > 1.6:
			# se ha quedado enganchado detrás de algo: se suelta
			soltar(false)
			return
		var v := d * 14.0
		if v.length() > 9.0:
			v = v.normalized() * 9.0
		llevado.linear_velocity = v
		llevado.angular_velocity = llevado.angular_velocity.lerp(Vector3.ZERO, minf(1.0, delta * 8.0))
	# Damian aparta de una patada lo suelto que tiene delante
	_t_patada -= delta
	var dm = juego.get("damian")
	if _t_patada <= 0.0 and dm and is_instance_valid(dm) and dm.visible:
		_t_patada = 0.1
		var vel: Vector3 = dm.velocity
		vel.y = 0.0
		if vel.length() > 0.5:
			var sh := SphereShape3D.new()
			sh.radius = 0.45
			var qs := PhysicsShapeQueryParameters3D.new()
			qs.shape = sh
			qs.transform = Transform3D(Basis(), dm.global_position + vel.normalized() * 0.45 + Vector3(0, 0.35, 0))
			qs.collision_mask = CAPA
			for r in juego.get_world_3d().direct_space_state.intersect_shape(qs, 6):
				var rb := r["collider"] as RigidBody3D
				if rb == null or rb == llevado or rb.freeze:
					continue
				rb.set_meta("pateado", Time.get_ticks_msec())
				rb.sleeping = false
				var hacia := vel.normalized() + Vector3(randf_range(-0.4, 0.4), 0.25, randf_range(-0.4, 0.4))
				rb.apply_central_impulse(hacia.normalized() * clampf(rb.mass * 3.2, 1.0, 60.0))
