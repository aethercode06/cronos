extends "res://tests/gw_relato.gd"
## ¿Quién mueve a Damian de sitio? (salta más de 0,5 m en un fotograma)
var _pd := Vector3.INF
func _physics_process(_d: float) -> void:
	if gw == null or gw.get("damian") == null:
		return
	var p: Vector3 = gw.damian.global_position
	if _pd != Vector3.INF and _pd.distance_to(p) > 0.5:
		print("SALTO %s → %s estado %s esc %s cur %s" % [_pd.snapped(Vector3.ONE * .1), p.snapped(Vector3.ONE * .1), GwDamian.S.keys()[gw.damian.estado], gw.damian._esc, gw.damian._cur])
	_pd = p
