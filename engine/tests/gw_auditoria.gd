extends "res://tests/gw_relato.gd"
## Todo lo que hay puesto en la casa, tal como queda en la partida: qué cosas se atraviesan entre sí y cuáles no se apoyan en nada.
## Mira las cajas (giradas) de cada objeto suelto de menos de 1,3 m: modelos sueltos (muebles, detalle, terror, historia, inventos…) y los de
## lleno.json (van juntos en una malla). AU_SALA filtra. Imprime «CRUZA» y «FLOTA» y guarda /tmp/auditoria.json.
var MAX := 1.3 if OS.get_environment("AU_MAX") == "" else float(OS.get_environment("AU_MAX"))
var _flot: Array = []
var cosas: Array = []       # {n, nom, quien, t: Transform3D, c: AABB, nodo}

func _parte1() -> void:
	await _prepara()
	await espera(func(): return false, 4.0)
	_recoge()
	print("AU %d cosas" % cosas.size())
	var rej := {}
	for i in cosas.size():
		var o: Dictionary = cosas[i]
		var b: AABB = o["m"]
		for x in range(int(floor(b.position.x)), int(floor(b.end.x)) + 1):
			for z in range(int(floor(b.position.z)), int(floor(b.end.z)) + 1):
				var k := Vector3i(x, int(round(b.position.y / 3.0)), z)
				for dy in [-1, 0, 1]:
					var kk := Vector3i(x, k.y + dy, z)
					if not rej.has(kk):
						rej[kk] = []
					rej[kk].append(i)
	var hechos := {}
	var cr: Array = []
	for k in rej:
		var l: Array = rej[k]
		for a in l.size():
			for b in range(a + 1, l.size()):
				var i := mini(l[a], l[b])
				var j := maxi(l[a], l[b])
				if i == j or hechos.has(i * 100000 + j):
					continue
				hechos[i * 100000 + j] = true
				if not (cosas[i]["m"] as AABB).intersects(cosas[j]["m"]):
					continue
				var p := GwOrden.hondo(cosas[i], cosas[j])
				if p > 0.02:
					cr.append([p, i, j])
	var finos: Array = []
	for c in cr:
		var a: Dictionary = cosas[c[1]]
		var b: Dictionary = cosas[c[2]]
		if a["nodo"] != null and b["nodo"] != null and (a["nodo"].get_parent() == b["nodo"].get_parent() and String(a["quien"]).begins_with("@")):
			continue
		var g := GwOrden.cruce(GwOrden.mallas(a, gw), GwOrden.mallas(b, gw))
		if g > 0.03:
			# ¿se arregla subiéndola un poco? (lo que descansa en una tapa a la que se le midió mal la altura)
			var sube := 0.0
			var il: int = c[1] if a["quien"] == "lleno" else (c[2] if b["quien"] == "lleno" else -1)
			if il >= 0 and not (a["quien"] == "lleno" and b["quien"] == "lleno"):
				var lo: Dictionary = cosas[il]
				var ot: Array = GwOrden.mallas(b if il == c[1] else a, gw)
				for dy in [0.006, 0.012, 0.02, 0.03]:
					var ms: Array = GwOrden.mallas(lo, gw)
					ms[0][1] = (ms[0][1] as Transform3D).translated(Vector3(0, dy, 0))
					if GwOrden.cruce(ms, ot) < 0.03:
						sube = dy
						break
			finos.append([g, c[1], c[2], sube])
	cr = finos
	cr.sort_custom(func(a, b): return a[0] > b[0])
	var pares := {}
	for c in cr:
		var a: Dictionary = cosas[c[1]]
		var b: Dictionary = cosas[c[2]]
		var kq := " + ".join([a["quien"], b["quien"]])
		pares[kq] = int(pares.get(kq, 0)) + 1
		print("CRUZA%s %4.0f mm  %s (%s) × %s (%s) en %s" % ["" if c[3] == 0.0 else "+%d" % int(c[3] * 1000), c[0] * 1000.0, a["nom"], a["quien"], b["nom"], b["quien"], (a["m"] as AABB).get_center().snapped(Vector3.ONE * 0.01)])
	var js: Array = []
	for c in cr:
		js.append([c[0], cosas[c[1]]["nom"], cosas[c[1]]["quien"], cosas[c[1]]["i"], cosas[c[2]]["nom"], cosas[c[2]]["quien"], cosas[c[2]]["i"], c[3]])
	FileAccess.open("/tmp/auditoria.json", FileAccess.WRITE).store_string(JSON.stringify(js))
	print("AU cruces %d · %s" % [cr.size(), pares])
	var nf := 0
	for i in cosas.size():
		var o: Dictionary = cosas[i]
		var h := GwOrden.apoyo(o, pl.get_world_3d().direct_space_state)
		if h < 0.05:
			continue
		var sobre := false
		var b: AABB = o["m"]
		for kk in [Vector3i(int(floor(b.get_center().x)), int(round(b.position.y / 3.0)), int(floor(b.get_center().z)))]:
			for j in rej.get(kk, []):
				if j != i and (cosas[j]["m"] as AABB).grow(0.05).intersects(b):
					sobre = true
		if sobre or GwOrden.colgado(o, pl.get_world_3d().direct_space_state):
			continue
		nf += 1
		_flot.append(o["i"])
		print("FLOTA %4.0f cm  %s (%s) en %s · tam %s" % [h * 100.0, o["nom"], o["quien"], b.get_center().snapped(Vector3.ONE * 0.01), b.size.snapped(Vector3.ONE * 0.01)])
	print("AU flotan %d" % nf)
	FileAccess.open("/tmp/flotan.json", FileAccess.WRITE).store_string(JSON.stringify(_flot))

func _recoge() -> void:
	cosas = GwOrden.recoge(gw, MAX)
