#!/usr/bin/env python3
"""Tienda de lona vencida (con sus palos) y montón de tierra de una tumba, en Blender.
Uso: campamento.py <engine>  → greywood/objetos/tienda.glb y monticulo.glb"""
import bpy, bmesh, sys, math, random
from mathutils import Vector, noise
E = sys.argv[1]
def limpia(): bpy.ops.wm.read_factory_settings(use_empty=True)
def mat(n): m = bpy.data.materials.new(n); return m
def malla(nom, vs, fs, m, liso=True):
    me = bpy.data.meshes.new(nom); me.from_pydata(vs, [], fs); me.materials.append(m); o = bpy.data.objects.new(nom, me); bpy.context.scene.collection.objects.link(o)
    for p in me.polygons: p.use_smooth = liso
    return o
def palo(a, b, r, m):
    a, b = Vector(a), Vector(b); d = b - a; q = d.to_track_quat('Z', 'Y'); vs = []; fs = []; N = 8; K = 7
    for k in range(K):
        for i in range(N):
            t = i / N * math.tau; rr = r * (1 + .18 * noise.noise(Vector((k * .9, i, a.x))))
            vs.append(a + d * k / (K - 1) + q @ Vector((rr * math.cos(t), rr * math.sin(t), 0)) + Vector((.02 * noise.noise(Vector((k * .5, 3, a.y))), 0, 0)))
    for k in range(K - 1):
        for i in range(N): fs.append((k * N + i, k * N + (i + 1) % N, (k + 1) * N + (i + 1) % N, (k + 1) * N + i))
    fs += [tuple(range(N))[::-1], tuple((K - 1) * N + i for i in range(N))]
    return malla("palo", vs, fs, m)
def sale(f): bpy.ops.export_scene.gltf(filepath=f"{E}/greywood/objetos/{f}.glb", export_format="GLB", export_yup=True)
# --- tienda: caballete a lo largo de Y, 2,3 m de largo, 1,45 de alto, un lado medio caído
limpia(); lona, mad = mat("lona"), mat("madera"); L, H, A = 2.3, 1.45, 1.05; U, V = 34, 26
def tela(x0, lado, n):
    vs = []; fs = []
    for i in range(U + 1):
        for k in range(V + 1):
            u, t = i / U, k / V; y = (u - .5) * L
            hun = .16 * math.sin(math.pi * u)                    # la cumbrera cede entre palos
            alto = (H - hun - (.34 if lado > 0 else 0) * u * u) * (1 - t); x = lado * A * (t ** 1.06 + (.1 * u if lado > 0 else 0))
            x -= lado * .13 * math.sin(math.pi * t) * (.6 + .4 * math.sin(math.pi * u))   # panza hacia dentro
            arr = .035 * math.sin(u * 23 + t * 5 + lado) * t + .03 * noise.noise(Vector((u * 7, t * 6, lado * 3)))
            vs.append((x + arr * lado, y, max(.012, alto + arr * .6)))
    for i in range(U):
        for k in range(V):
            a = i * (V + 1) + k; fs.append((a, a + 1, a + V + 2, a + V + 1))
    return malla(n, vs, fs, lona)
tela(0, 1, "l1"); tela(0, -1, "l2")
# fondo cerrado y puerta de un lado, recogida
def tri(y, ancho0, n, ab):
    vs = []; fs = []; P = 16
    for i in range(P + 1):
        for k in range(P + 1):
            t = k / P; s = -1 + 2 * i / P if not ab else -1 + .62 * i / P
            w = A * (1 - (1 - t)) * .97; x = s * w; z = (H - .02) * (1 - t)
            vs.append((x, y + .05 * noise.noise(Vector((i * .5, k * .4, y))) + (.06 * math.sin(i * 1.6) if ab else 0), max(.01, z)))
    for i in range(P):
        for k in range(P): a = i * (P + 1) + k; fs.append((a, a + 1, a + P + 2, a + P + 1))
    return malla(n, vs, fs, lona)
tri(L / 2 - .06, A, "fondo", False); tri(-L / 2 + .06, A, "puerta", True)
palo((0, -L / 2 - .02, 0), (0, -L / 2 + .02, H + .12), .024, mad); palo((0, L / 2 + .02, 0), (.03, L / 2 - .02, H + .02), .024, mad)
for s in (-1, 1):
    for y in (-.9, 0, .9): palo((s * (A + .1), y, -.02), (s * (A + .02), y, .16), .014, mad)
# saco de dormir revuelto
vs = []; fs = []; P, Q = 26, 14
for i in range(P + 1):
    for k in range(Q + 1):
        u, t = i / P, k / Q; vs.append((-.35 + (t - .5) * .74 + .05 * noise.noise(Vector((u * 5, t, 1))), (u - .5) * 1.75, .03 + .13 * math.sin(math.pi * t) ** .6 * (.6 + .5 * noise.noise(Vector((u * 6, t * 4, 2)))) + .04 * noise.noise(Vector((u * 14, t * 9, 5)))))
for i in range(P):
    for k in range(Q): a = i * (Q + 1) + k; fs.append((a, a + Q + 1, a + Q + 2, a + 1))
malla("saco", vs, fs, mat("lona_saco"))
bpy.ops.object.select_all(action="SELECT"); sale("tienda")
# --- montón de tierra: 0,85 × 1,9 m
limpia(); vs = []; fs = []; U, V = 40, 66; random.seed(3)
for i in range(U + 1):
    for k in range(V + 1):
        x, y = (i / U - .5) * 1.25, (k / V - .5) * 2.35; r = max(abs(x) / .5, abs(y) / 1.02); r = (abs(x / .52) ** 2.6 + abs(y / 1.05) ** 3.2) ** .5
        z = .27 * max(0, 1 - r) ** .55 if r < 1 else 0; n = noise.fractal(Vector((x * 4, y * 4, 1)), 1, 2, 4)
        t = noise.cell_vector(Vector((x * 9, y * 9, 2)))[0]
        vs.append((x + .02 * n, y + .02 * n, z * (1 + .35 * n) + (.02 * t if r < 1.05 else -.03)))
for i in range(U):
    for k in range(V): a = i * (V + 1) + k; fs.append((a, a + V + 1, a + V + 2, a + 1))
malla("tierra", vs, fs, mat("tierra")); sale("monticulo")
