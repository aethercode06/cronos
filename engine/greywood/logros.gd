class_name GwLogros
extends Node
## Lo que se va consiguiendo. No interrumpe: sale un renglón pequeño donde «Guardado» y se mira en AJUSTES → LOGROS.
## id: [nombre, qué hay que hacer, secreto hasta tenerlo]
const LISTA := {
	"p1": ["Fuera del armario", "Sal del armario y llega hasta la mesa.", false],
	"p2": ["Por la ventana", "Sal de la casa por primera vez.", false],
	"p3": ["Cinta roja", "Sigue las marcas de Nora hasta el final.", false],
	"p4": ["Luz roja", "Revela el carrete de Abel.", false],
	"p5": ["Tres toques", "Averigua quién aprieta el botón.", false],
	"fin_amanecer": ["El amanecer", "Llega al día sin haber comido.", true],
	"fin_cena": ["La cena", "Contesta a la última pregunta.", true],
	"fin_huida": ["La huida", "Vete cuando se abra la puerta.", true],
	"fin_sello": ["El sello", "Quédate abajo.", true],
	"finales": ["Las cuatro respuestas", "Mira todos los finales.", false],
	"intacto": ["Nunca me tuvo", "Llega a un final sin que Damian te atrape ni una vez.", false],
	"dificil": ["Con todo en contra", "Llega a un final en DIFÍCIL o PESADILLA.", false],
	"fotos": ["Tendrán que creerme", "Fotografía todas las pruebas.", false],
	"trampas": ["Maña", "Haz caer a Damian con cinco trampas distintas.", false],
	"refugio": ["Un sitio donde él no mire", "Arregla el refugio entero.", false],
	"bosque": ["Los pies mojados", "Encuentra todos los sitios del bosque.", false],
	"armario": ["No respires", "Aguanta dentro de un escondite mientras Damian escucha al otro lado.", false],
	"mirar": ["Le he visto comer", "Aprende todo lo que se puede aprender mirándole.", false],
}
const CLAVE := "gw_logros"
var juego: Node3D
var partida: GwPartida
var _t := 0.0
var _rev := false
var _hechos: Array = []

func construir(j: Node3D, p: GwPartida) -> void:
	juego = j
	partida = p
	_hechos = Array(Aether.save.get_value(CLAVE, []))

func tiene(id: String) -> bool:
	return id in _hechos

func cuantos() -> int:
	return _hechos.filter(func(x): return LISTA.has(x)).size()

func da(id: String) -> void:
	if id in _hechos or not LISTA.has(id) or partida.prueba or partida.explorar:
		return
	_hechos.append(id)
	Aether.save.set_value(CLAVE, _hechos)
	partida.renglon("Logro: " + String(LISTA[id][0]))

func al_final(id: String) -> void:
	da("fin_" + id)
	if partida.finales_vistos().size() >= GwPartida.FINALES.size():
		da("finales")
	if id in ["amanecer", "cena"]:
		if partida.capturas == 0:
			da("intacto")
		if partida.dif >= 2:
			da("dificil")

func _process(delta: float) -> void:
	if partida == null or not partida.jugando or partida.explorar or partida.relato == null or not partida.relato.activa:
		return
	var dm: GwDamian = juego.damian
	if dm and dm.estado == GwDamian.S.REVISA and not juego.historia.escondido.is_empty():
		_rev = true
	elif _rev:
		_rev = false
		if not juego.historia.escondido.is_empty() and not partida.preso and dm and not dm.escena:
			da("armario")
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	var f: int = partida.relato.fase
	for q in [["p1", GwRelato.F.LLAVE], ["p2", GwRelato.F.BOSQUE], ["p3", GwRelato.F.CASA], ["p4", GwRelato.F.INES], ["p5", GwRelato.F.DESPENSA]]:
		if f >= int(q[1]):
			da(String(q[0]))
	if partida.camara.pruebas() >= GwCamara.SUJETOS.size():
		da("fotos")
	if partida.inventos.usados.size() >= 5:
		da("trampas")
	if partida.refugio.sabido and GwRefugio.MEJORAS.keys().all(func(k): return partida.refugio.hecho.get(k, false)):
		da("refugio")
	if GwDiario.FUERA.all(func(x): return x[0] == "la casa" or partida.diario.visto_fuera.has(x[0])):
		da("bosque")
	if partida.acecho.nivel() >= GwAcecho.DATOS.size():
		da("mirar")
