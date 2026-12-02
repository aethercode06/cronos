"""Dibuja el corte de cada agarre (líneas AGARRE de las pruebas por la entrada): los dedos proyectados en el plano
perpendicular al mango, con el mango (radio r) y la superficie donde deben apoyarse (r + grosor del dedo).
python3 agarre_corte.py salida.png < log"""
import sys, json, math
import matplotlib; matplotlib.use("Agg")
import matplotlib.pyplot as plt
casos = []
for l in sys.stdin:
    if "AGARRE" not in l or "{" not in l: continue
    d = json.loads(l[l.index("{"):])
    if "corte" in d: casos.append((l.split()[1] + " " + l.split()[2], d))
n = len(casos)
fig, ax = plt.subplots(2, max(1, n), figsize=(4 * max(1, n), 8), squeeze=False)
col = {"thumb": "tab:red", "point": "tab:orange", "middle": "tab:green", "ring": "tab:blue", "pink": "tab:purple"}
for j, (nom, d) in enumerate(casos):
    r = d["radio_cm"]; c = d["corte"]
    for fila, (u, v, tu, tv) in enumerate([(0, 1, "palma→", "lado"), (2, 0, "eje del mango", "palma→")]):
        A = ax[fila][j]
        if fila == 0:
            A.add_patch(plt.Circle((0, 0), r, color="0.6"))
            A.add_patch(plt.Circle((0, 0), r + 0.85, fill=False, ls="--", color="0.3"))
        else:
            A.axhspan(-r, r, color="0.8")
        for k, pts in c.items():
            if k in col:
                A.plot([p[u] for p in pts], [p[v] for p in pts], "-o", color=col[k], ms=3, label=k)
            else:
                A.plot([p[u] for p in pts], [p[v] for p in pts], "ks", ms=6)
                A.annotate(k, (pts[0][u], pts[0][v]), fontsize=7)
        A.set_aspect("equal"); A.grid(alpha=.3); A.set_xlabel(tu); A.set_ylabel(tv)
        if fila == 0:
            A.set_title(f"{nom}\ncontacto {d['contactos']}/15 atraviesa {d['penetra']} r {r:.1f}", fontsize=9)
ax[0][0].legend(fontsize=7)
plt.tight_layout(); plt.savefig(sys.argv[1], dpi=70)
