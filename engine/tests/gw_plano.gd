extends SceneTree
## Dibuja en texto lo andable de una sala (camino.res). GW_CAJA="lv,x0,z0,x1,z1"
func _init():
	var c := OS.get_environment("GW_CAJA").split(",")
	var d: Dictionary = load("res://greywood/camino.res").get_meta("datos")[c[0]]
	var r: Rect2 = GwCamino.CAJAS[c[0]]
	var P := GwCamino.PASO
	var z := float(c[2])
	while z < float(c[4]):
		var l := "%6.1f " % z
		var x := float(c[1])
		while x < float(c[3]):
			var i := int((x - r.position.x) / P)
			var k := int((z - r.position.y) / P)
			l += "#.,"[int(d["cuesta"][i * int(d["nz"]) + k])]
			x += P
		print(l)
		z += P
	quit()
