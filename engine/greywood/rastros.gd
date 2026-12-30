extends Node3D
class_name GwRastros
## Que se note quién vive aquí. Colocado a mano, contando lo que pasa en esta casa:
## - por dónde los mete: un rastro de sangre arrastrada desde la puerta de atrás (pasillo, despensa, cocina,
##   antecocina) hasta la bajada al sótano y el taller;
## - qué hace con ellos: carne en la mesa de la cocina, canales colgados en la despensa, el taller con los bultos
##   envueltos y sus cuchillos; y donde duerme, un jergón al lado;
## - lo que traían: zapatos de mucha gente en fila junto a la puerta, bolsos y maletas en el guardarropa;
## - para quién: la habitación de la madre con sal en la puerta, velas en el suelo, cruces y una mancha negra en el
##   techo de la que salen huellas de manos que siguen por el pasillo;
## - y la mugre de vivir así: manos sucias alrededor de los interruptores y las puertas, humedad, moscas donde hay
##   carne y cucarachas que huyen de la linterna.
## Las manchas van pegadas a suelos, paredes y techos (rejilla que sigue las alfombras), juntas en una malla por
## textura y trozo de casa. Lo que cuelga se mece y se aparta si lo empujas. GW_SIN=rastros lo quita.

const TZ := "res://zarek/terror/%s.png"
const O := "res://zarek/objetos/%s.glb"
const K := "res://zarek/kit/%s.glb"
const G := "res://greywood/objetos/%s.glb"
const CELDA := 9.0
# tonos: sangre seca de meses, de ayer, negra (la de ella) y mugre
const SECA := Color(0.34, 0.24, 0.2)
const FRESCA := Color(0.62, 0.42, 0.4)
const NEGRA := Color(0.07, 0.05, 0.05)
const MUGRE := Color(0.2, 0.16, 0.11, 0.42)

var juego: Node3D
var interior: GwInterior
var cruces: Array = []        # Node3D que giran por el centro (GwEntidad las pone boca abajo)
var colgados: Array = []      # {n, piv, amp, fase, largo, eje, v}
var n_manchas := 0
var n_mallas := 0
var n_objetos := 0
var _rng := RandomNumberGenerator.new()
var _grupos := {}             # "textura|tono|planta|celda" -> SurfaceTool
var _mats := {}
var _alf: Array = []
var _orden := 0
var _moscas: Array = []       # {mm, c, r, n, t}
var _malla_mosca: Mesh
var _cuca: MultiMeshInstance3D
var _bichos: Array = []       # {p, dir, v, t, viva}
var _t := 0.0
var _t_cuca := 0.0
var _sin_moscas := false

func construir(j: Node3D) -> void:
	juego = j
	interior = j.interior
	_rng.seed = 6661
	for par in interior.piezas_nodos:
		if String(par[1]["m"]).ends_with("alfombra_sala"):
			var p: Dictionary = par[1]
			_alf.append([float(p["p"][0]), float(p["p"][2]), float(p["s"][0]) * 0.5, float(p["s"][2]) * 0.5, float(p["r"]), float(p["p"][1])])
	_entrada()
	_cocina()
	_sotano()
	_madre()
	_damian_nino()
	_resto()
	_mugre_general()
	_retratos()
	_cerrar_grupos()
	_crear_cucarachas()
	print("GREYWOOD rastros: %d manchas en %d mallas · %d objetos · %d colgados · %d cruces · %d puntos con moscas" % [
		n_manchas, n_mallas, n_objetos, colgados.size(), cruces.size(), _moscas.size()])

# ================================================================== la historia, sala por sala
func _entrada() -> void:
	# los zapatos de los que entraron y no salieron, en fila bajo la ventana, junto a la puerta
	var zap := ["ropa_old_shoes", "ropa_worn_rieker_women_leather_sh", "ropa_shoes", "ropa_party_shoe_for_girls", "ropa_dress_shoe_left",
		"ropa_boots", "ropa_worn_vagabond_women_leather_", "ropa_old_oxford_shoe", "ropa_photoscanned_female_ankle_bo", "ropa_kirza_boots"]
	for i in zap.size():
		var fila := i / 5
		_obj(O % zap[i], "0", 0.72 + (i % 5) * 0.31 + fila * 0.12, 8.62 - fila * 0.36, 0.0, _rng.randf_range(-0.35, 0.35))
	# al fondo del guardarropa, lo que llevaban
	_obj(O % "s_maleta_vieja", "0", -4.42, 1.52, 0.0, PI * 0.5 + 0.1)
	_obj(O % "s_maleta_vieja", "0", -4.45, 1.5, 0.14, PI * 0.5 - 0.2)
	_obj(O % "ropa_ladies_handbag_vol_1", "0", -4.4, 1.5, 0.28, 1.1)
	_obj(O % "ropa_leather_bag", "0", -4.78, 1.68, 0.0, 0.4)
	_obj(G % "o_mochila", "0", -5.4, 1.78, 0.0, 2.6)
	_obj(O % "ropa_frosted_sheets", "0", -4.6, -0.1, 0.0, 0.7)
	# lo arrastraron por el pasillo hace poco; alguien lo fregó mal
	_rastro("0", [Vector2(-0.4, -8.5), Vector2(0.7, -7.35), Vector2(2.7, -7.05), Vector2(5.8, -7.0), Vector2(7.0, -6.4),
		Vector2(7.35, -3.6), Vector2(9.3, -1.9), Vector2(9.35, 0.3), Vector2(5.4, 0.55), Vector2(4.55, -0.9)], SECA)
	_suelo("0", "sangre_charco_2", 0.5, -7.5, 1.1, 1.1, 0.4, SECA)
	_suelo("0", "sangre_pisadas", 1.7, -7.9, 0.45, 1.9, 1.35, SECA)
	_pared("0", "manos_sangre", -0.5, -7.0, Vector2(0, -1), 1.35, 1.0, 1.0, SECA, 1.15)
	_pared("0", "manos_sangre", 2.2, -7.0, Vector2(1, 0), 1.25, 0.8, 0.8, SECA, -0.75)

func _cocina() -> void:
	# la mesa
	_encima(O % "x_carne_cote_de_boeuf", "0", 9.75, -5.55, 0.5)
	_encima(O % "x_carne_eataly_steak_scanned_wit", "0", 8.85, -5.42, 2.1)
	_encima(O % "s_jamon", "0", 9.35, -4.72, 0.2)
	_encima(O % "x_carnicero_knife_collection", "0", 12.6, -4.85, PI * 0.5)
	_sobre("0", "sangre_charco_3", 9.55, -5.35, 0.95, 0.75, 0.2, FRESCA)
	_sobre("0", "sangre_charco_1", 8.75, -5.3, 0.6, 0.55, 1.2, FRESCA)
	_suelo("0", "sangre_charco_1", 9.6, -4.35, 1.0, 1.0, 0.0, FRESCA)
	_suelo("0", "sangre_salpicadura_2", 8.6, -4.0, 1.3, 1.3, 0.0, SECA)
	_pared("0", "sangre_salpicadura_1", 11.7, -5.0, Vector2(0, -1), 1.75, 1.5, 1.5, SECA)
	_pared("0", "sangre_goteo_2", 12.0, -5.0, Vector2(0, -1), 1.35, 0.7, 1.2, SECA)
	_pared("0", "sangre_salpicadura_3", 9.0, -4.0, Vector2(1, 0), 1.75, 1.3, 1.3, SECA, 0.6)
	_pared("0", "manos_sangre", 8.6, -3.0, Vector2(0, 1), 1.3, 0.95, 0.95, FRESCA)
	_moscas_en(Vector3(9.4, 1.95, -5.2), 0.45, 14)
	# un cordero abierto, colgado junto a los armarios
	_colgar(O % "x_cerdo_lamb_in_carcass", "0", 11.55, -2.35, 1.35, 1.2, 0.4)
	_suelo("0", "sangre_charco_2", 11.55, -2.35, 0.9, 0.9, 0.9, FRESCA)
	# la despensa es la cámara de la carne
	_colgar(O % "x_cerdo_pig_carcass", "0", 3.65, -7.3, 1.3, 1.6, 1.2)
	_colgar(O % "x_cerdo_pig_carcass", "0", 4.65, -5.5, 1.5, 1.6, 2.4)
	_colgar(O % "x_cerdo_lamb_in_carcass", "0", 3.6, -8.15, 1.2, 1.2, 0.3)
	_suelo("0", "sangre_charco_3", 3.75, -5.7, 1.1, 1.1, 0.0, FRESCA)
	_suelo("0", "sangre_charco_1", 4.7, -5.6, 1.2, 1.2, 2.0, SECA)
	_suelo("0", "sangre_charco_2", 3.7, -8.1, 0.9, 0.9, 1.0, SECA)
	_pared("0", "sangre_goteo_1", 4.2, -6.4, Vector2(0, 1), 1.7, 0.8, 1.7, SECA)
	_pared("0", "sangre_salpicadura_2", 4.6, -6.6, Vector2(0, 1), 1.5, 1.4, 1.4, SECA)
	_moscas_en(Vector3(4.2, 2.1, -5.7), 0.6, 16)
	# el comedor: la mesa puesta para una familia que ya no está
	_encima(O % "x_carne_meat", "0", 7.45, 5.55, 0.9)
	_encima(O % "x_huesos_human_skull", "0", 8.62, 5.42, PI)
	_sobre("0", "sangre_charco_3", 7.5, 5.5, 0.8, 0.7, 0.0, SECA)
	_sobre("0", "sangre_charco_2", 9.7, 5.75, 0.5, 0.5, 1.0, SECA)
	_moscas_en(Vector3(7.5, 1.85, 5.5), 0.35, 10)
	_pared("0", "esc_sigue_aqui", 8.0, 8.0, Vector2(0, 1), 1.75, 2.5, 1.25, SECA, 0.0, true)

func _sotano() -> void:
	# de la escalera al taller; en la pared, las manos de alguien que se agarraba
	_rastro("-1", [Vector2(4.5, -7.3), Vector2(5.9, -7.6), Vector2(8.6, -7.3), Vector2(10.6, -6.3)], FRESCA)
	_suelo("-1", "sangre_pisadas", 3.4, -7.6, 0.45, 1.9, 1.57, FRESCA)
	_pared("-1", "manos_sangre", 4.2, -7.6, Vector2(0, -1), 0.95, 1.05, 1.05, FRESCA)
	_pared("-1", "manos_sangre", 5.3, -7.6, Vector2(0, -1), 1.15, 1.0, 1.0, FRESCA)
	_pared("-1", "esc_ya_viene", -0.5, 3.0, Vector2(-1, 0), 1.75, 2.0, 0.5, SECA, 0.6)
	_pared("-1", "manos_sucias", -0.5, 0.5, Vector2(-1, 0), 1.2, 1.2, 1.2, MUGRE, 0.4)
	_suelo("-1", "sangre_charco_1", 0.8, -3.2, 1.6, 1.6, 0.4, SECA)
	# el taller
	_sobre("-1", "sangre_charco_3", 11.4, -5.25, 1.3, 0.85, 0.1, FRESCA)
	_sobre("-1", "sangre_salpicadura_3", 12.1, -5.6, 0.8, 0.8, 0.0, FRESCA)
	_suelo("-1", "sangre_charco_3", 11.3, -4.6, 1.9, 1.9, 0.0, FRESCA)
	_suelo("-1", "sangre_salpicadura_1", 10.2, -5.4, 1.8, 1.8, 0.5, SECA)
	_suelo("-1", "sangre_charco_2", 8.0, -4.6, 1.5, 1.5, 0.8, SECA)
	_suelo("-1", "sangre_charco_1", 8.0, -2.9, 1.3, 1.3, 2.2, FRESCA)
	_obj(K % "desague", "-1", 9.9, -3.4, 0.0, 0.0)
	_encima(O % "x_organos_human_heart", "-1", 11.05, -5.25, 0.5)
	# los que esperan, envueltos junto a la pared
	_bulto("-1", 9.35, 0.45, PI * 0.5 + 0.06)
	_bulto("-1", 11.0, 0.5, PI * 0.5 - 0.1)
	_suelo("-1", "sangre_charco_2", 9.9, 0.1, 1.2, 1.2, 0.6, SECA)
	_colgar_bulto("-1", 10.7, -2.5, 1.9)
	_suelo("-1", "sangre_charco_1", 10.7, -2.5, 1.0, 1.0, 0.0, FRESCA)
	_pared("-1", "sangre_salpicadura_2", 9.5, -1.0, Vector2(0, 1), 1.5, 2.0, 2.0, SECA)
	_pared("-1", "esc_perdonanos", 8.0, -1.0, Vector2(0, 1), 2.0, 1.9, 0.48, Color(0.9, 0.9, 0.85))
	_pared("-1", "manos_sangre", 9.0, -7.6, Vector2(0, -1), 1.3, 1.1, 1.1, SECA, 1.6)
	_pared("-1", "sangre_goteo_1", 8.0, -3.6, Vector2(-1, 0), 1.6, 0.8, 1.7, SECA)
	_pared("-1", "sangre_salpicadura_3", 8.0, -2.2, Vector2(-1, 0), 1.4, 1.5, 1.5, SECA)
	_moscas_en(Vector3(11.4, -1.3, -5.2), 0.5, 16)
	_moscas_en(Vector3(10.2, -2.2, 0.3), 0.6, 12)
	# donde duerme: al lado de su trabajo
	_obj(K % "jergon", "-1", 12.38, -0.25, 0.0, 0.0, 1.0, Color(0.3, 0.26, 0.2))
	_obj(K % "manta", "-1", 12.38, -0.2, 0.0, 0.0, 1.0, Color(0.16, 0.12, 0.1))
	_obj("res://zarek/objetos/t_mu_polly.glb", "-1", 12.45, -1.0, 0.16, -0.5)
	_obj(O % "t_velas_4", "-1", 11.55, 0.72, 0.0, 0.2)
	_luz_vela(Vector3(11.55, -2.3, 0.7), "-1", "Taller de Damian")
	_pared("-1", "dibujo_familia", 11.0, -0.3, Vector2(1, 0), 1.25, 0.32, 0.4, Color(0.6, 0.55, 0.48), 0.0)
	_pared("-1", "dibujo_casa", 11.0, 0.15, Vector2(1, 0), 1.45, 0.3, 0.38, Color(0.55, 0.5, 0.44), 0.0)
	_pared("-1", "dibujo_ojos", 11.0, -0.72, Vector2(1, 0), 1.5, 0.3, 0.38, Color(0.55, 0.5, 0.44), 0.0)
	# la contención: alguien contaba los días
	_pared("-1", "esc_palotes", 8.0, 5.0, Vector2(-1, 0), 1.35, 2.4, 1.2, Color(0.8, 0.8, 0.75), -1.6)
	_pared("-1", "esc_palotes", 8.0, 5.0, Vector2(-1, 0), 1.2, 2.2, 1.1, Color(0.8, 0.8, 0.75), 1.0)
	_pared("-1", "esc_no_abras", 8.0, 6.0, Vector2(0, 1), 1.75, 2.2, 1.1, SECA, -0.6)
	_pared("-1", "manos_sangre", 5.7, 3.0, Vector2(0, -1), 1.05, 1.0, 1.0, FRESCA)
	_pared("-1", "aranazos_puerta", 6.6, 3.0, Vector2(0, -1), 1.2, 1.3, 1.3, Color(0.7, 0.66, 0.6))
	_suelo("-1", "sangre_charco_3", 6.0, 3.2, 1.8, 1.8, 0.0, SECA)
	_suelo("-1", "sangre_arrastre_1", 5.1, 2.2, 0.8, 2.4, 0.25, FRESCA)
	_obj(O % "s_colchon", "-1", 4.0, 6.6, 0.0, 0.08)
	_obj(K % "plato_lata", "-1", 5.0, 7.0, 0.0, 0.0)
	_obj(O % "x_tortura_rusty_chains", "-1", 4.6, 5.2, 0.0, 0.9)
	_suelo("-1", "humedad_2", 9.4, 5.0, 3.4, 3.4, 0.0, NEGRA)
	_moscas_en(Vector3(4.0, -2.1, 6.4), 0.5, 10)

func _madre() -> void:
	# el baño de arriba: la bañera, llena
	_agua(Vector3(4.0, 4.4 + 0.4, -8.5), 1.15, 0.46)
	_suelo("1", "sangre_charco_2", 4.4, -7.7, 1.2, 1.2, 0.0, SECA)
	_suelo("1", "sangre_pisadas", 3.9, -6.9, 0.42, 1.7, 0.4, SECA)
	_pared("1", "manos_sangre", 4.2, -7.0, Vector2(0, -1), 1.35, 1.0, 1.0, SECA, -0.55)
	_pared("1", "sangre_goteo_2", 4.2, -7.0, Vector2(0, -1), 1.3, 0.6, 1.3, SECA, 0.75)
	# su dormitorio: sal en la puerta, velas en el suelo, cruces y la mancha del techo
	_suelo("1", "sal_vieja_1", -4.9, 5.5, 1.6, 1.6, 0.3, Color(0.75, 0.74, 0.7))
	_suelo("1", "sal_vieja_2", -10.3, 5.2, 4.6, 4.6, 0.0, Color(0.55, 0.54, 0.5))
	for v in [[-12.35, 6.3], [-8.4, 6.4], [-10.3, 8.0]]:
		_obj(O % "t_velas_4", "1", v[0], v[1], 0.0, _rng.randf_range(-1, 1))
	_luz_vela(Vector3(-10.3, 4.72, 8.0), "1", "Habitación de los padres")
	_techo("1", "humedad_2", -10.3, 5.8, 3.6, 3.6, 0.6, NEGRA)
	_techo("1", "humedad_1", -9.4, 6.6, 2.4, 2.4, 2.0, NEGRA)
	for q in [[-9.2, 6.9, 0.9], [-8.3, 6.4, 1.4], [-7.3, 6.0, 1.7], [-6.2, 5.7, 1.5], [-5.0, 5.5, 1.6]]:
		_techo("1", "manos_sucias", q[0], q[1], 0.9, 0.9, q[2], NEGRA)
	_cruz("1", -10.3, 4.0, Vector2(0, -1), 2.35)
	_cruz("1", -9.5, 4.0, Vector2(0, -1), 2.0)
	_cruz("1", -8.2, 4.0, Vector2(0, -1), 2.2)
	_cruz("1", -7.0, 4.0, Vector2(0, -1), 2.1)
	_pared("1", "aranazos_1", -7.6, 4.0, Vector2(0, -1), 1.6, 1.4, 1.4, Color(0.6, 0.55, 0.5))
	_pared("1", "aranazos_puerta", -7.0, 7.4, Vector2(1, 0), 1.3, 1.5, 1.5, Color(0.6, 0.55, 0.5))
	_pared("1", "humedad_1", -8.0, 7.0, Vector2(0, 1), 1.7, 2.4, 2.4, NEGRA)
	# salió de ahí y fue por el techo del pasillo
	for q in [[-3.2, 5.3, 1.7], [-2.2, 4.6, 2.3], [-1.3, 3.6, 2.7], [-0.7, 2.5, 3.0], [2.2, 1.2, 2.6], [2.3, -0.6, 3.1], [2.0, -3.6, 3.3], [0.8, -5.0, 3.9]]:
		_techo("1", "manos_sucias", q[0], q[1], 0.85, 0.85, q[2], NEGRA)
	_pared("1", "manos_sucias", -1.0, 4.0, Vector2(-1, 0), 2.3, 1.1, 1.1, NEGRA)
	_pared("1", "humedad_2", -1.0, 6.7, Vector2(-1, 0), 2.1, 2.2, 2.2, NEGRA)
	_pared("1", "manos_sangre", 0.0, -7.0, Vector2(1, 0), 1.45, 0.9, 0.9, SECA, -1.2)
	_cruz("1", -0.5, 4.75, Vector2(-1, 0), 2.1)
	_cruz("1", -0.5, 6.35, Vector2(-1, 0), 2.0)
	_cruz("1", 1.0, 1.4, Vector2(1, 0), 2.0)

func _damian_nino() -> void:
	# lo que dibujaba de niño, y lo que raspaba cuando le encerraban
	_pared("1", "dibujo_familia", -11.0, -7.0, Vector2(0, -1), 1.3, 0.34, 0.43, Color(0.7, 0.65, 0.56))
	_pared("1", "dibujo_ojos", -10.5, -7.0, Vector2(0, -1), 1.45, 0.34, 0.43, Color(0.7, 0.65, 0.56))
	_pared("1", "dibujo_casa", -10.05, -7.0, Vector2(0, -1), 1.22, 0.34, 0.43, Color(0.7, 0.65, 0.56))
	_pared("1", "dibujo_pozo", -9.6, -7.0, Vector2(0, -1), 1.5, 0.34, 0.43, Color(0.7, 0.65, 0.56))
	_pared("1", "esc_clara", -10.5, -4.0, Vector2(0, 1), 1.7, 1.8, 0.9, Color(0.6, 0.6, 0.62))
	_pared("1", "aranazos_puerta", -5.0, -4.0, Vector2(1, 0), 1.1, 1.3, 1.3, Color(0.62, 0.57, 0.5), -0.4)
	_pared("1", "aranazos_2", -5.0, -3.0, Vector2(1, 0), 0.9, 1.0, 1.0, Color(0.62, 0.57, 0.5), 0.2)
	_suelo("1", "sangre_charco_1", -10.5, -7.6, 0.9, 0.9, 0.0, SECA)

func _resto() -> void:
	# la buhardilla: muñecas ahorcadas de las vigas
	for q in [[-9.9, -5.9, 1.25, 0.9], [-7.3, -5.3, 1.05, 2.1], [-9.6, -2.1, 1.35, 1.6], [-7.1, -1.7, 1.15, 0.2], [-10.9, -2.9, 1.0, 1.9]]:
		_colgar_muneca("2", q[0], q[1], q[2], q[3])
	_pared("2", "esc_no_mires", -8.5, -4.0, Vector2(1, 0), 1.45, 2.0, 1.0, SECA, 1.6, true)
	_pared("2", "manos_sucias", -1.0, -3.0, Vector2(1, 0), 1.3, 1.1, 1.1, NEGRA)
	_suelo("2", "humedad_1", -1.0, -4.5, 2.4, 2.4, 0.0, NEGRA)
	# el salón: una mancha grande que nadie quitó, medio tapada por la alfombra
	_suelo("0", "sangre_charco_3", -6.3, 7.9, 1.7, 1.7, 0.7, SECA)
	_pared("0", "manos_sucias", -8.0, 5.0, Vector2(0, -1), 1.5, 1.0, 1.0, MUGRE, 2.2)
	_pared("0", "manos_sangre", 0.0, 0.0, Vector2(1, 0), 1.45, 0.9, 0.9, SECA, 1.35)
	# el lavadero: la ropa de los otros
	_obj(O % "ropa_frosted_sheets", "0", 8.0, -9.7, 0.0, 0.4)
	_obj(O % "ropa_frosted_sheets", "0", 10.6, -10.1, 0.0, 1.9)
	_suelo("0", "sangre_charco_2", 7.4, -13.6, 1.2, 1.2, 0.0, SECA)
	_pared("0", "sangre_goteo_1", 7.2, -13.0, Vector2(0, -1), 1.3, 0.6, 1.2, SECA)

## La mugre de vivir así: dedos sucios alrededor de cada interruptor y de cada puerta que se usa, y humedades en
## paredes al azar (siempre las mismas).
func _mugre_general() -> void:
	if juego.elec:
		for it in juego.elec.interruptores:
			var p: Vector3 = it["pos"]
			var n: Vector3 = it["normal"]
			_lamina(p + n * 0.4, -n, "manos_sucias" if _rng.randf() < 0.4 else "humedad_%d" % (1 + _rng.randi() % 2), _planta(p.y), 0.62, 0.62, MUGRE if _rng.randf() < 0.5 else Color(0.13, 0.1, 0.07, 0.8), _rng.randf_range(-0.12, 0.12), 0.03)
	if juego.puertas:
		for d in juego.puertas.puertas:
			if String(d["lv"]) == "-2" or String(d["k"]) == "secreta":
				continue
			var c: Vector3 = juego.puertas.centro(d)
			var n := Vector3(float(d["n"][0]), 0, float(d["n"][1]))
			var u := Vector3(float(d["u"][0]), 0, float(d["u"][1]))
			for s in [1.0, -1.0]:
				if _rng.randf() < 0.55:
					var lado := 1.0 if _rng.randf() < 0.5 else -1.0
					var q: Vector3 = c + n * s * 0.7 + u * lado * (float(d["w"]) * 0.5 + 0.45)
					q.y += _rng.randf_range(0.0, 0.35)
					_lamina(q, -n * s, "manos_sucias" if _rng.randf() < 0.75 else "manos_sangre", String(d["lv"]), 0.8, 0.8, MUGRE, _rng.randf_range(-0.3, 0.3))
	for s in juego.datos["suelos"]:
		var lv := String(s["lv"])
		if not lv in ["-1", "0", "1", "2"] or String(s["n"]).begins_with("Porche") or String(s["n"]).begins_with("Balcón"):
			continue
		var c := Vector3.ZERO
		for q in s["p"]:
			c += Vector3(float(q[0]), 0, float(q[1]))
		c /= float((s["p"] as Array).size())
		c.y = float(juego.datos["niveles"][lv]["y"])
		for k in 3:
			var a := _rng.randf() * TAU
			var t := _rng.randf_range(1.5, 2.6)
			_lamina(c + Vector3(0, _rng.randf_range(1.3, 2.2), 0), Vector3(cos(a), 0, sin(a)), "humedad_1" if k % 2 == 0 else "humedad_2", lv, t, t, Color(0.2, 0.17, 0.12), _rng.randf_range(-3, 3))

## A la mitad de los retratos les han rayado los ojos.
func _retratos() -> void:
	for par in interior.piezas_nodos:
		var m := String(par[1]["m"]).get_file()
		if not ("picture_frame" in m or "newton_portrait" in m or "fancy_picture" in m) or "standing" in m or String(par[1].get("t", "")) == "ojo" or _rng.randf() < 0.45:
			continue
		var n: Node3D = par[0]
		var ab: AABB = juego.terror._caja_mundo(n) if juego.terror else AABB()
		if ab.size.length() < 0.2:
			continue
		var fino := Vector3(1, 0, 0) if ab.size.x < ab.size.z else Vector3(0, 0, 1)
		var c := ab.get_center()
		# hacia la sala: el lado donde no hay pared
		if not _rayo(c, c + fino * 0.45).is_empty():
			fino = -fino
		var gr := (ab.size.x if absf(fino.x) > 0.5 else ab.size.z) * 0.5
		var t := minf(ab.size.y, maxf(ab.size.x, ab.size.z)) * 0.75
		_cuadro(c + fino * (gr + 0.006) + Vector3(0, ab.size.y * 0.08, 0), fino, "rayado_%d" % (1 + _rng.randi() % 2), String(par[1]["lv"]), t, t, Color(0.55, 0.5, 0.42), 0.0)

# ================================================================== piezas
func _y(lv: String) -> float:
	return float(juego.datos["niveles"][lv]["y"])

func _planta(y: float) -> String:
	return interior.planta_de(y - 1.0)

func _rayo(a: Vector3, b: Vector3, capa := GwOido.CAPA) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, capa)
	return get_world_3d().direct_space_state.intersect_ray(q)

func _alto_alfombra(x: float, z: float, y: float) -> float:
	for a in _alf:
		if absf(float(a[5]) - y) > 0.4:
			continue
		var dx := x - float(a[0])
		var dz := z - float(a[1])
		var r := -float(a[4])
		var lx := dx * cos(r) - dz * sin(r)
		var lz := dx * sin(r) + dz * cos(r)
		if absf(lx) < float(a[2]) + 0.03 and absf(lz) < float(a[3]) + 0.03:
			return 0.026
	return 0.0

## Todas las manchas van en una hoja (texturas/manchas.png, tools/greywood/atlas_manchas.py) y el tono, en los vértices: una llamada de dibujo por
## trozo de casa. Con un material por mancha y por tono eran más de seiscientas en cada fotograma, lo mirases o no.
var _hoja := {}
var _hoja_mat: StandardMaterial3D
func _uv_hoja(tex: String) -> Array:
	if _hoja.is_empty():
		_hoja = JSON.parse_string(FileAccess.get_file_as_string("res://greywood/texturas/manchas.json")) if FileAccess.file_exists("res://greywood/texturas/manchas.json") else {"no": []}
	return _hoja.get(tex, [])

func _st(tex: String, tono: Color, lv: String, c: Vector3) -> SurfaceTool:
	var ce := CELDA
	if not _uv_hoja(tex).is_empty():
		tex = "*"
		tono = Color.WHITE
		ce = CELDA * 2.0
	var k := "%s|%s|%s|%d_%d" % [tex, tono.to_html(), lv, int(floor(c.x / ce)), int(floor(c.z / ce))]
	if not _grupos.has(k):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_grupos[k] = st
	return _grupos[k]

## Mancha en el suelo: una rejilla que sigue la altura de las alfombras y no pasa por huecos ni paredes.
func _suelo(lv: String, tex: String, x: float, z: float, w: float, l: float, giro: float, tono: Color) -> void:
	var y := _y(lv)
	_orden = (_orden + 1) % 7
	var st := _st(tex, tono, lv, Vector3(x, y, z))
	var ho := _uv_hoja(tex)
	var nx := maxi(2, int(ceil(w / 0.22)))
	var nz := maxi(2, int(ceil(l / 0.22)))
	var b := Basis(Vector3.UP, giro)
	var c := Vector3(x, y, z)
	var pts: Array = []
	var ok: Array = []
	for i in nx + 1:
		for k in nz + 1:
			var p := c + b * Vector3((float(i) / nx - 0.5) * w, 0, (float(k) / nz - 0.5) * l)
			p.y = y + 0.006 + _orden * 0.0011 + _alto_alfombra(p.x, p.z, y)
			pts.append(p)
			var h := _rayo(p + Vector3(0, 0.3, 0), p - Vector3(0, 0.15, 0))
			var libre := _rayo(c + Vector3(0, 0.25, 0), p + Vector3(0, 0.244, 0)).is_empty()
			ok.append(not h.is_empty() and libre)
	for i in nx:
		for k in nz:
			var a := i * (nz + 1) + k
			var e := [a, a + nz + 1, a + nz + 2, a + 1]
			if not (ok[e[0]] and ok[e[1]] and ok[e[2]] and ok[e[3]]):
				continue
			for q in [0, 1, 2, 0, 2, 3]:
				var id: int = e[q]
				var ii: int = id / (nz + 1)
				var kk: int = id % (nz + 1)
				st.set_normal(Vector3.UP)
				st.set_tangent(Plane(b.x.x, 0, b.x.z, 1))
				if not ho.is_empty():
					st.set_color(tono.srgb_to_linear())
					st.set_uv(Vector2(float(ho[0]) + float(ho[2]) * ii / nx, float(ho[1]) + float(ho[3]) * kk / nz))
				else:
					st.set_uv(Vector2(float(ii) / nx, float(kk) / nz))
				st.add_vertex(pts[id])
	n_manchas += 1

## Un rastro arrastrado que sigue unos puntos, con goterones a los lados.
func _rastro(lv: String, pts: Array, tono: Color) -> void:
	for i in pts.size() - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var d := b - a
		var largo := d.length()
		var n := maxi(1, int(round(largo / 1.7)))
		for k in n:
			var c := a + d * ((k + 0.5) / n)
			_suelo(lv, "sangre_arrastre_%d" % (1 + (i + k) % 2), c.x + _rng.randf_range(-0.05, 0.05), c.y + _rng.randf_range(-0.05, 0.05),
				_rng.randf_range(0.55, 0.85), largo / n * 1.45, atan2(d.x, d.y) + _rng.randf_range(-0.06, 0.06), tono)
		if _rng.randf() < 0.7:
			var q := a + d * _rng.randf()
			_suelo(lv, "sangre_salpicadura_%d" % (1 + _rng.randi() % 3), q.x, q.y, 0.7, 0.7, _rng.randf() * TAU, tono)

## Mancha en una pared: desde un punto de la sala hacia una dirección, a esa altura; lado = metros a la derecha.
func _pared(lv: String, tex: String, x: float, z: float, dir: Vector2, alto: float, w: float, h: float, tono: Color, lado := 0.0, brilla := false) -> void:
	var o := Vector3(x, _y(lv) + alto, z)
	_lamina(o, Vector3(dir.x, 0, dir.y), tex, lv, w, h, tono, lado)

func _lamina(o: Vector3, dir: Vector3, tex: String, lv: String, w: float, h: float, tono: Color, lado := 0.0, sep := -1.0) -> void:
	var r := _rayo(o, o + dir.normalized() * 14.0)
	if r.is_empty():
		return
	var n: Vector3 = r["normal"]
	if absf(n.y) > 0.3:
		return
	n.y = 0.0
	n = n.normalized()
	var ux := Vector3.UP.cross(n).normalized()
	var c: Vector3 = (r["position"] as Vector3) + ux * lado
	# sujeta por las esquinas: si alguna no tiene pared detrás (una puerta, una ventana, el final del muro), se
	# prueba más pequeña; si tampoco, no se pone
	var esc := 0.0
	for k in [1.0, 0.75, 0.55]:
		var bien := true
		for e in [Vector2(-0.42, -0.42), Vector2(0.42, -0.42), Vector2(-0.42, 0.42), Vector2(0.42, 0.42), Vector2(0, 0.42), Vector2(0, -0.42), Vector2.ZERO]:
			var q: Vector3 = c + ux * (e.x * w * k) + Vector3(0, e.y * h * k, 0)
			var rr := _rayo(q + n * 0.25, q - n * 0.12)
			if rr.is_empty() or (rr["normal"] as Vector3).dot(n) < 0.95 or absf(((rr["position"] as Vector3) - c).dot(n)) > 0.03 or rr["collider"] != juego.oido_cuerpo or _en_ventana(q):
				bien = false
				break
		if bien:
			esc = k
			break
	if esc == 0.0:
		return
	# por delante de los cuarterones y la guardasilla en las salas que los llevan
	var s := sep if sep > 0.0 else (0.05 if c.y - h * esc * 0.5 - _y(lv) < 1.2 else 0.018)
	_orden = (_orden + 1) % 7
	_cuadro(c + n * (s + _orden * 0.0012), n, tex, lv, w * esc, h * esc, tono, 0.0)

var _ventanas: Array = []
func _en_ventana(p: Vector3) -> bool:
	if _ventanas.is_empty():
		var v = JSON.parse_string(FileAccess.get_file_as_string("res://greywood/ventanas.json"))
		for e in (v if v is Array else v.get("ventanas", [])):
			_ventanas.append([Vector3(float(e["c"][0]), float(e["c"][1]), float(e["c"][2])), float(e["w"]) * 0.5 + 0.1, float(e["h"]) * 0.5 + 0.12])
	for e in _ventanas:
		var c: Vector3 = e[0]
		if absf(c.y - p.y) < float(e[2]) and Vector2(c.x - p.x, c.z - p.z).length() < float(e[1]) + 0.12:
			return true
	return false

func _cuadro(c: Vector3, n: Vector3, tex: String, lv: String, w: float, h: float, tono: Color, giro: float) -> void:
	var arriba := Vector3.UP if absf(n.y) < 0.5 else Vector3(sin(giro), 0, cos(giro))
	var ux := arriba.cross(n).normalized()
	var st := _st(tex, tono, lv, c)
	var e := [c - ux * w * 0.5 + arriba * h * 0.5, c + ux * w * 0.5 + arriba * h * 0.5, c + ux * w * 0.5 - arriba * h * 0.5, c - ux * w * 0.5 - arriba * h * 0.5]
	var uv := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	var ho := _uv_hoja(tex)
	for q in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		st.set_tangent(Plane(ux.x, ux.y, ux.z, 1))
		if not ho.is_empty():
			st.set_color(tono.srgb_to_linear())
			uv[q] = Vector2(float(ho[0]) + (float(ho[2]) if q in [1, 2] else 0.0), float(ho[1]) + (float(ho[3]) if q in [2, 3] else 0.0))
		st.set_uv(uv[q])
		st.add_vertex(e[q])
	n_manchas += 1

func _techo(lv: String, tex: String, x: float, z: float, w: float, h: float, giro: float, tono: Color) -> void:
	var o := Vector3(x, _y(lv) + 1.8, z)
	var r := _rayo(o, o + Vector3(0, 3.0, 0))
	if r.is_empty():
		return
	var c: Vector3 = r["position"]
	for e in [Vector2(-0.4, 0), Vector2(0.4, 0), Vector2(0, 0.4), Vector2(0, -0.4)]:
		var q: Vector3 = c + Vector3(e.x * w, 0, e.y * h).rotated(Vector3.UP, giro)
		var rr := _rayo(q - Vector3(0, 0.4, 0), q + Vector3(0, 0.15, 0))
		if rr.is_empty():
			return
	_orden = (_orden + 1) % 7
	_cuadro(c - Vector3(0, 0.012 + _orden * 0.0012, 0), Vector3.DOWN, tex, lv, w, h, tono, giro)

## Mancha encima de una mesa: a la altura de lo que hay debajo.
func _sobre(lv: String, tex: String, x: float, z: float, w: float, h: float, giro: float, tono: Color) -> void:
	var y := _alto_mueble(lv, x, z)
	if y == INF:
		return
	_orden = (_orden + 1) % 7
	_cuadro(Vector3(x, y + 0.007 + _orden * 0.001, z), Vector3.UP, tex, lv, w, h, tono, giro)

func _alto_mueble(lv: String, x: float, z: float) -> float:
	var y := _y(lv)
	var r := _rayo(Vector3(x, y + 1.7, z), Vector3(x, y + 0.3, z), 1)
	if r.is_empty():
		return INF
	return (r["position"] as Vector3).y

func _cerrar_grupos() -> void:
	for k in _grupos:
		var p := String(k).split("|")
		var am: ArrayMesh = (_grupos[k] as SurfaceTool).commit()
		if am.get_surface_count() == 0:
			continue
		GwLigero.apunta(am, [(_grupos[k] as SurfaceTool).commit_to_arrays()])
		var mi := MeshInstance3D.new()
		mi.mesh = am
		var ma: Material = _mat(p[0], Color.html(p[1]))
		var con: Material = juego.luz.con_luz(ma) if juego.get("luz") else null      # (las que se ponen con la partida en marcha)
		mi.material_override = con if con else ma
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = GwInterior.CAPA_MUEBLES
		mi.visibility_range_end = 26.0
		# pegadas a la pared y al suelo: sus oclusores las esconderían
		mi.ignore_occlusion_culling = true
		(interior.plantas[p[2]] as Node3D).add_child(mi)
	n_mallas += _grupos.size()
	_grupos.clear()          # (se vuelve a llamar al poner el rastro del zapato: sin esto, repetía todas las manchas de la casa, una encima de otra)

func _mat(tex: String, tono: Color) -> StandardMaterial3D:
	if tex == "*":
		if _hoja_mat == null:
			_hoja_mat = StandardMaterial3D.new()
			_hoja_mat.resource_name = "manchas"
			_hoja_mat.albedo_texture = load("res://greywood/texturas/manchas.png")
			_hoja_mat.vertex_color_use_as_albedo = true
			_hoja_mat.vertex_color_is_srgb = false
			_hoja_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_hoja_mat.roughness = 0.62
			_hoja_mat.metallic_specular = 0.25
			_hoja_mat.render_priority = -1
		return _hoja_mat
	var k := tex + tono.to_html()
	if _mats.has(k):
		return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(TZ % tex)
	m.albedo_color = tono
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# lo fresco brilla; lo seco, casi nada
	m.roughness = 0.42 if tono.r > 0.6 and tono.g < 0.5 else (0.55 if tex.begins_with("sangre") else 0.95)
	m.metallic_specular = 0.28 if tex.begins_with("sangre") else 0.15
	m.render_priority = -1
	_mats[k] = m
	return m

# ---------------------------------------------------------------- objetos
func _obj(ruta: String, lv: String, x: float, z: float, y: float, giro: float, esc := 1.0, tinte := Color.WHITE) -> Node3D:
	if not ResourceLoader.exists(ruta):
		push_warning("GW rastros: falta " + ruta)
		return null
	var n: Node3D = (load(ruta) as PackedScene).instantiate()
	(interior.plantas[lv] as Node3D).add_child(n)
	n.position = Vector3(x, _y(lv) + y + _alto_alfombra(x, z, _y(lv)), z)
	n.rotation.y = giro
	n.scale = Vector3.ONE * esc
	_vestir(n, tinte)
	n_objetos += 1
	return n

func _vestir(n: Node3D, tinte := Color.WHITE) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		if g.mesh == null:
			continue
		var t := g.mesh.get_aabb().size.length() * n.scale.x
		g.layers = GwInterior.CAPA_MUEBLES | (GwInterior.CAPA_SOMBRA if t > 0.7 else 0)
		g.visibility_range_end = (9.0 if ZarekJuego.movil() else 14.0) + t * 5.0
		if t < 0.35:
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in g.mesh.get_surface_count():
			var m0 := g.get_active_material(i) as BaseMaterial3D
			if tinte != Color.WHITE:
				var m := StandardMaterial3D.new()
				m.albedo_color = tinte
				m.roughness = 1.0
				var s := interior.sucio(m)
				g.set_surface_override_material(i, s if s else m)
			elif m0:
				# carne y vísceras: húmedas y sin la mugre de los muebles; lo demás, sucio
				var f := String(n.scene_file_path).get_file()
				if f.begins_with("x_carne") or f.begins_with("x_cerdo") or f.begins_with("x_organos"):
					var c: BaseMaterial3D = m0.duplicate()
					c.albedo_color = m0.albedo_color * Color(0.62, 0.44, 0.38)
					c.roughness = 0.38
					c.metallic_specular = 0.55
					g.set_surface_override_material(i, c)
				else:
					var s2 := interior.sucio(m0)
					if s2:
						g.set_surface_override_material(i, s2)

func _encima(ruta: String, lv: String, x: float, z: float, giro: float, tumba := Vector3.ZERO) -> void:
	var y := _alto_mueble(lv, x, z)
	if y == INF:
		return
	var n := _obj(ruta, lv, x, z, 0.0, giro)
	if n:
		n.position.y = y + 0.004
		if tumba != Vector3.ZERO:
			n.basis = Basis(Vector3.UP, giro) * Basis.from_euler(tumba)
			n.position.y = y + 0.03

func _bulto(lv: String, x: float, z: float, giro: float) -> void:
	var n := _obj(K % "bulto_envuelto", lv, x, z, 0.0, 0.0, 1.0, Color(0.2, 0.19, 0.17))
	if n == null:
		return
	n.basis = Basis(Vector3.UP, giro) * Basis(Vector3.RIGHT, PI * 0.5)
	n.position.y = _y(lv) + 0.14

## Algo colgado de una cadena desde el techo: alto = a cuántos metros del suelo le queda la base.
func _colgar(ruta: String, lv: String, x: float, z: float, alto: float, tam: float, giro: float) -> Node3D:
	var base := _y(lv)
	var r := _rayo(Vector3(x, base + 1.8, z), Vector3(x, base + 4.5, z))
	# en la buhardilla no hay techo plano: de las vigas
	if r.is_empty() and lv != "2":
		return null
	var yt := base + 3.7 if r.is_empty() else (r["position"] as Vector3).y
	var piv := Node3D.new()
	(interior.plantas[lv] as Node3D).add_child(piv)
	piv.position = Vector3(x, yt, z)
	piv.rotation.y = giro
	var n: Node3D = (load(ruta) as PackedScene).instantiate()
	piv.add_child(n)
	var y0 := base + minf(alto, yt - base - tam - 0.15)
	n.position.y = y0 - yt
	_vestir(n)
	_cadena(piv, yt - (y0 + tam) + 0.05)
	_anotar(piv, yt - y0, 0.9)
	n_objetos += 1
	return piv

func _cadena(piv: Node3D, largo: float) -> void:
	if largo < 0.05 or not ResourceLoader.exists(K % "cadena"):
		return
	var c: Node3D = (load(K % "cadena") as PackedScene).instantiate()
	piv.add_child(c)
	c.scale = Vector3(1.2, largo, 1.2)
	_vestir(c, Color(0.1, 0.08, 0.07))

func _colgar_bulto(lv: String, x: float, z: float, alto: float) -> void:
	var piv := _colgar(K % "bulto_envuelto", lv, x, z, alto, 0.95, 0.5)
	if piv == null:
		return
	for mi in piv.get_child(0).find_children("*", "MeshInstance3D", true, false):
		for i in (mi as MeshInstance3D).mesh.get_surface_count():
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.24, 0.2, 0.17)
			m.roughness = 0.45
			(mi as MeshInstance3D).set_surface_override_material(i, m)

func _colgar_muneca(lv: String, x: float, z: float, alto: float, giro: float) -> void:
	var piv := _colgar("res://zarek/objetos/t_mu_polly.glb", lv, x, z, alto, 0.42, giro)
	if piv:
		(colgados.back() as Dictionary)["masa"] = 0.3

func _anotar(piv: Node3D, largo: float, masa: float) -> void:
	colgados.append({"n": piv, "b": piv.basis, "largo": maxf(0.6, largo), "ang": Vector2(_rng.randf_range(-0.04, 0.04), _rng.randf_range(-0.04, 0.04)),
		"v": Vector2.ZERO, "masa": masa, "t_snd": 0.0})

func _cruz(lv: String, x: float, z: float, dir: Vector2, alto: float) -> void:
	var o := Vector3(x, _y(lv) + alto, z)
	var r := _rayo(o, o + Vector3(dir.x, 0, dir.y) * 8.0)
	if r.is_empty() or _en_ventana(r["position"]):
		return
	var n: Vector3 = r["normal"]
	var piv := Node3D.new()
	(interior.plantas[lv] as Node3D).add_child(piv)
	piv.position = (r["position"] as Vector3) + n * 0.045
	piv.basis = Basis(Vector3.UP.cross(n).normalized(), Vector3.UP, n)
	var c: Node3D = (load(O % "obj_empty_cross") as PackedScene).instantiate()
	piv.add_child(c)
	# el clavo, donde se cruzan los palos: gira sobre él
	c.position = Vector3(0, -0.4, 0)
	_vestir(c)
	piv.set_meta("base", piv.basis)
	piv.set_meta("lv", lv)
	cruces.append(piv)
	n_objetos += 1

func _agua(p: Vector3, l: float, a: float) -> void:
	# el agua de la bañera, a la altura del borde (ovalada)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 20
	for i in n:
		for q in [Vector2.ZERO, Vector2(cos(TAU * i / n), sin(TAU * i / n)), Vector2(cos(TAU * (i + 1) / n), sin(TAU * (i + 1) / n))]:
			st.set_normal(Vector3.UP)
			st.set_uv(q * 0.5 + Vector2(0.5, 0.5))
			st.add_vertex(Vector3(q.x * l * 0.5, 0, q.y * a * 0.5))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.13, 0.012, 0.008)
	m.roughness = 0.06
	m.metallic_specular = 0.7
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	mi.layers = GwInterior.CAPA_MUEBLES
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(interior.plantas["1"] as Node3D).add_child(mi)
	mi.position = p

func _luz_vela(p: Vector3, lv: String, sala: String) -> void:
	interior._luz({"p": [p.x, p.y + 0.12, p.z], "c": [1.0, 0.55, 0.25], "e": 1.1, "r": 5.0, "lv": lv, "sala": sala, "tipo": "vela", "halo": 0.22, "sombra": 0})

# ================================================================== moscas y cucarachas
func _malla_de(ruta: String) -> Mesh:
	if not ResourceLoader.exists(ruta):
		return null
	var n := (load(ruta) as PackedScene).instantiate()
	var mis := n.find_children("*", "MeshInstance3D", true, false)
	var m: Mesh = (mis[0] as MeshInstance3D).mesh if not mis.is_empty() else null
	n.free()
	return m

func _moscas_en(c: Vector3, r: float, n: int) -> void:
	if _malla_mosca == null:
		_malla_mosca = _malla_de(G % "mosca")
	if _malla_mosca == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _malla_mosca
	mm.instance_count = n
	mm.custom_aabb = AABB(c - Vector3.ONE * r * 1.6, Vector3.ONE * r * 3.2)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = GwInterior.CAPA_MUEBLES
	mi.visibility_range_end = 6.0
	add_child(mi)
	_moscas.append({"mm": mm, "c": c, "r": r, "n": n, "nodo": mi})

func _moscas_tick(p: Vector3) -> void:
	for g in _moscas:
		var c: Vector3 = g["c"]
		if c.distance_to(p + Vector3(0, 1.2, 0)) > 5.5:
			continue
		var r: float = g["r"]
		var mm: MultiMesh = g["mm"]
		for i in int(g["n"]):
			var f := i * 2.399
			var w := 1.7 + fmod(i * 0.37, 1.0) * 2.2
			var q := func(t: float) -> Vector3:
				return c + Vector3(sin(t * w + f) + 0.5 * sin(t * w * 2.7 + f * 3.0), 0.55 * sin(t * w * 1.3 + f * 2.0) + 0.25 * sin(t * w * 3.9 + f), cos(t * w * 0.9 + f * 1.7) + 0.5 * cos(t * w * 2.3 + f)) * r * 0.62
			var a: Vector3 = q.call(_t)
			var b: Vector3 = q.call(_t + 0.03)
			var d := b - a
			var ba := Basis.IDENTITY
			if d.length_squared() > 0.000001 and absf(d.normalized().y) < 0.98:
				ba = Basis.looking_at(-d.normalized(), Vector3.UP)
			mm.set_instance_transform(i, Transform3D(ba.scaled(Vector3.ONE * 1.25), a))

## Cucarachas: salen por donde alumbra la linterna en las salas sucias y corren a lo oscuro.
const SALAS_CUCA := ["Cocina", "Despensa", "Antecocina", "Lavadero", "Baño", "Baño principal", "Baño de los padres", "Aseo", "Acceso al sótano",
	"Pasillo del sótano", "Taller de Damian", "Zona de contención", "Almacén", "Instalaciones", "Pasillo trasero"]
func _crear_cucarachas() -> void:
	var m := _malla_de(G % "cucaracha")
	if m == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = 26
	for i in 26:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
		_bichos.append({"viva": false, "p": Vector3.ZERO, "n": Vector3.UP, "d": Vector3.FORWARD, "v": 0.0, "t": 0.0, "e": 1.0})
	_cuca = MultiMeshInstance3D.new()
	_cuca.multimesh = mm
	_cuca.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cuca.layers = GwInterior.CAPA_MUEBLES
	_cuca.custom_aabb = AABB(Vector3(-40, -12, -60), Vector3(80, 30, 100))
	_cuca.ignore_occlusion_culling = true
	add_child(_cuca)

func soltar_cucarachas(cam: Camera3D, cuantas: int) -> bool:
	if _cuca == null:
		return false
	var o := cam.global_position
	var f := -cam.global_transform.basis.z
	var r := _rayo(o, o + f * 6.0)
	if r.is_empty():
		r = _rayo(o + f * 2.0, o + f * 2.0 - Vector3(0, 3.0, 0))
	if r.is_empty():
		return false
	var c: Vector3 = r["position"]
	var n: Vector3 = r["normal"]
	var ux := n.cross(Vector3.UP if absf(n.y) < 0.8 else Vector3.RIGHT).normalized()
	var uy := ux.cross(n).normalized()
	var hay := 0
	for b in _bichos:
		if hay >= cuantas:
			break
		if b["viva"]:
			continue
		var q := c + ux * _rng.randf_range(-0.45, 0.45) + uy * _rng.randf_range(-0.4, 0.4)
		var rr := _rayo(q + n * 0.15, q - n * 0.1)
		if rr.is_empty():
			continue
		b["viva"] = true
		b["p"] = (rr["position"] as Vector3) + n * (0.03 if absf(n.y) < 0.5 else 0.004)
		b["n"] = n
		var hacia: Vector3 = (q - c)
		hacia = hacia.normalized() if hacia.length() > 0.02 else ux
		b["d"] = (hacia + ux * _rng.randf_range(-0.5, 0.5)).slide(n).normalized()
		b["v"] = _rng.randf_range(0.35, 0.85)
		b["t"] = _rng.randf_range(-0.35, 0.0)
		b["e"] = _rng.randf_range(1.3, 1.9)
		hay += 1
	if hay > 0:
		ZarekSonido.en(self, "gw_rascar", c, -22.0, 5.0, 1.7)
		if OS.get_environment("GW_FOTOS") != "":
			print("GW cucarachas %d en %s normal %s" % [hay, c, n])
	return hay > 0

func _cucas_tick(delta: float) -> void:
	if _cuca == null:
		return
	var mm := _cuca.multimesh
	for i in _bichos.size():
		var b: Dictionary = _bichos[i]
		if not b["viva"]:
			continue
		b["t"] = float(b["t"]) + delta
		var t: float = b["t"]
		var n: Vector3 = b["n"]
		if t > 0.0:
			# a tirones, cambiando de rumbo
			var v: float = b["v"] * (1.0 if fmod(t * 2.3 + i, 1.0) > 0.18 else 0.1)
			var d: Vector3 = (b["d"] as Vector3).rotated(n, sin(t * 7.0 + i * 1.9) * 0.06)
			b["d"] = d
			b["p"] = (b["p"] as Vector3) + d * v * delta
		var e: float = b["e"]
		if t > 2.4:
			e *= maxf(0.0, 1.0 - (t - 2.4) / 0.3)
		if t > 2.7:
			b["viva"] = false
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
			continue
		# el modelo mira a +Z y su arriba es +Y
		var dz: Vector3 = b["d"]
		var ba := Basis(n.cross(dz).normalized(), n, dz.normalized())
		mm.set_instance_transform(i, Transform3D(ba.scaled(Vector3.ONE * e), b["p"]))

# ================================================================== cada fotograma
## Un empujón a lo que cuelga cerca (la entidad al pasar, un portazo).
func empujar(p: Vector3, r: float, k: float) -> void:
	for c in colgados:
		var n: Node3D = c["n"]
		var d := n.global_position - p
		d.y = 0.0
		if d.length() < r and absf(n.global_position.y - p.y - 2.0) < 3.0:
			var q := d.normalized() if d.length() > 0.05 else Vector3.RIGHT
			c["v"] = (c["v"] as Vector2) + Vector2(q.x, q.z) * k * (1.0 - d.length() / r)

func tick(delta: float, sala: String) -> void:
	_t += delta
	var pl: AetherPlayerFP = juego.player
	var pos := pl.global_position
	_moscas_tick(pos)
	if OS.get_environment("GW_FOTOS") == "":
		_cucas_tick(delta)
	# lo que cuelga: péndulos que nunca paran del todo y que se apartan si los empujas al pasar
	for c in colgados:
		var n: Node3D = c["n"]
		var d := n.global_position - pos
		if absf(d.y) > 4.5 or Vector2(d.x, d.z).length() > 14.0:
			continue
		var h := Vector2(d.x, d.z)
		var ang: Vector2 = c["ang"]
		var v: Vector2 = c["v"]
		var largo: float = c["largo"]
		# dónde está ahora la parte de abajo
		var abajo := h + ang * largo * 0.8
		if abajo.length() < 0.55 and pl.velocity.length() > 0.3:
			var q := abajo.normalized() if abajo.length() > 0.05 else Vector2(1, 0)
			v += q * delta * 9.0 / maxf(0.4, float(c["masa"]) + 0.4)
			if _t - float(c["t_snd"]) > 1.5:
				c["t_snd"] = _t
				ZarekSonido.en(self, "cadenas", n.global_position, -10.0, 10.0, 0.9)
		v += -ang * (9.8 / largo) * delta
		v += Vector2(sin(_t * 0.31 + largo * 7.0), cos(_t * 0.23 + largo * 5.0)) * 0.012 * delta
		v *= 1.0 - minf(1.0, delta * 0.22)
		ang += v * delta
		if ang.length() > 0.6:
			ang = ang.normalized() * 0.6
			v *= 0.3
		c["ang"] = ang
		c["v"] = v
		# inclinado hacia (ang.x, ang.y): gira alrededor del eje perpendicular
		n.basis = Basis(Vector3(0, 0, 1), ang.x) * Basis(Vector3(1, 0, 0), -ang.y) * (c["b"] as Basis)
	_t_cuca -= delta
	if _t_cuca <= 0.0:
		_t_cuca = _rng.randf_range(9.0, 20.0)
		if sala in SALAS_CUCA and juego.flash.visible:
			soltar_cucarachas(pl.camera, _rng.randi_range(5, 12))
