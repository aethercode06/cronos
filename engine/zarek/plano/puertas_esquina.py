## Comprueba que no haya dos puertas de la misma sala en la misma esquina (a menos de 2,2 m): las hojas abiertas se
## chocaban y tapaban el paso. Uso: python3 puertas_esquina.py [plano.json]
import json, math, sys
pl = json.load(open(sys.argv[1] if len(sys.argv) > 1 else __import__("os").path.join(__import__("os").path.dirname(__import__("os").path.abspath(__file__)), "plano.json")))
PUB = ["pasillo", "galería", "vestíbulo", "recibidor", "salón", "sala de", "salita", "comedor", "antecomedor",
       "cocina", "antecocina", "biblioteca", "torre", "rellano", "escalera", "bajada"]
def sala_en(zonas, cx, cy):
    best = None
    for z in zonas:
        if z[2] <= cx < z[2] + z[4] and z[3] <= cy < z[3] + z[5]:
            if best is None or z[4] * z[5] < best[4] * best[5]:
                best = z
    return best
def publica(z):
    if z is None: return False
    n = z[0].lower()
    if z[1] in ("epicentro", "dormitorio", "sotano", "tunel"): return False
    if "damián" in n or "huéspedes" in n: return False
    if z[1] == "pasillo": return True
    return any(n.startswith(w) or (" " + w) in n for w in PUB)
for key in ["baja", "alta", "atico"]:
    p = pl[key]; zonas = p["zonas"]
    info = []
    for d in p["puertas"]:
        t, x, y = d[0], d[1], d[2]
        if t == "h":
            c = (x + 0.5, y); a = sala_en(zonas, x + 0.5, y - 0.5); b = sala_en(zonas, x + 0.5, y + 0.5)
        else:
            c = (x, y + 0.5); a = sala_en(zonas, x - 0.5, y + 0.5); b = sala_en(zonas, x + 0.5, y + 0.5)
        arco = publica(a) and publica(b) and a is not None and b is not None and len(d) < 4
        info.append((d, c, a[0] if a else "-", b[0] if b else "-", arco))
    for i in range(len(info)):
        for j in range(i + 1, len(info)):
            di, ci, ai, bi, arci = info[i]; dj, cj, aj, bj, arcj = info[j]
            comun = {ai, bi} & {aj, bj} - {"-"}
            if not comun: continue
            dist = math.hypot(ci[0] - cj[0], ci[1] - cj[1]) * 2.4
            if dist < 2.2 and not (arci and arcj):
                print(key, "ESQUINA", di, "(%s|%s%s)" % (ai, bi, " arco" if arci else ""), dj, "(%s|%s%s)" % (aj, bj, " arco" if arcj else ""), "en", comun, "%.1f m" % dist)
