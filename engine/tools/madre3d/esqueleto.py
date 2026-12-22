"""La madre, paso 2: esqueleto con los nombres del de Damian (mixamorig:*) más dedos, cuello doble, mandíbula,
7 mechones de pelo (pelo_a..g, 3 huesos) y 8 tiras de falda (falda_0..7, 3 huesos), con pesos propios.
   python3 esqueleto.py <malla.blend> <salida.blend>"""
import bpy, bmesh, sys, math, numpy as np
from mathutils import Vector
src, out = sys.argv[1:3]
bpy.ops.wm.open_mainfile(filepath=src)
ob = bpy.data.objects['madre']; me = ob.data
M = 'mixamorig:'
J = {}   # nombre: (cabeza, cola, padre)
def h(n, a, b, p, pre=M): J[pre+n] = (Vector(a), Vector(b), p)
h('Hips', (0, .0, .95), (0, .0, 1.05), 'Root')
h('Spine', (0, .0, 1.05), (0, .005, 1.17), M+'Hips'); h('Spine1', (0, .005, 1.17), (0, .03, 1.30), M+'Spine')
h('Spine2', (0, .03, 1.30), (0, .06, 1.49), M+'Spine1')
h('Neck', (0, .06, 1.49), (0, .05, 1.54), M+'Spine2'); h('Neck1', (0, .05, 1.54), (0, .035, 1.59), M+'Neck')
h('Head', (0, .035, 1.59), (0, .02, 1.82), M+'Neck1')
h('Jaw', (0, -.02, 1.605), (0, -.1, 1.55), M+'Head')
DEDOS = {'Thumb': [(.252, .02, .872), (.236, .002, .845), (.225, -.012, .81), (.214, -.021, .768)],
         'Index': [(.285, .022, .805), (.281, .014, .748), (.271, .012, .708), (.257, .017, .667)],
         'Middle': [(.287, .047, .80), (.287, .055, .737), (.276, .059, .692), (.257, .061, .638)],
         'Ring': [(.285, .075, .80), (.281, .081, .742), (.268, .087, .70), (.238, .091, .657)],
         'Pinky': [(.279, .10, .80), (.277, .107, .755), (.253, .113, .727), (.236, .118, .703)]}
for s, k in (('Left', 1), ('Right', -1)):     # la izquierda de ella es +X (mira a −Y)
    x = lambda p: (p[0]*k, p[1], p[2])
    h(s+'Shoulder', x((.025, .065, 1.455)), x((.15, .072, 1.425)), M+'Spine2')
    h(s+'Arm', x((.15, .072, 1.425)), x((.224, .088, 1.165)), M+s+'Shoulder')
    h(s+'ForeArm', x((.224, .088, 1.165)), x((.272, .055, .93)), M+s+'Arm')
    h(s+'Hand', x((.272, .055, .93)), x((.286, .058, .80)), M+s+'ForeArm')
    for d, q in DEDOS.items():
        p = M+s+'Hand'
        for i in range(3):
            h(f'{s}Hand{d}{i+1}', x(q[i]), x(q[i+1]), p); p = f'{M}{s}Hand{d}{i+1}'
    q = (.082, .086, .080, .082, .086) if k > 0 else (.09, .102, .104, .105, .108)     # no es simétrica
    h(s+'UpLeg', x((q[0], .01, .93)), x((q[1], .035, .50)), M+'Hips')
    h(s+'Leg', x((q[1], .035, .50)), x((q[2], .055, .09)), M+s+'UpLeg')
    h(s+'Foot', x((q[2], .055, .09)), x((q[3], -.065, .03)), M+s+'Leg')
    h(s+'ToeBase', x((q[3], -.065, .03)), x((q[4], -.14, .02)), M+s+'Foot')
PELO = {'a': [(.075, -.045, 1.62), (.105, -.045, 1.50), (.12, -.05, 1.38), (.125, -.055, 1.24)],
        'c': [(.10, .045, 1.62), (.145, .045, 1.52), (.165, .05, 1.42), (.17, .06, 1.32)],
        'e': [(.06, .115, 1.60), (.075, .15, 1.46), (.075, .165, 1.33), (.065, .17, 1.18)]}
PELO.update({q: [(-x, y, z) for x, y, z in PELO[p]] for p, q in (('a', 'b'), ('c', 'd'), ('e', 'f'))})
PELO['g'] = [(0, .125, 1.60), (0, .16, 1.45), (0, .175, 1.30), (0, .18, 1.14)]
for k, q in PELO.items():
    p = M+'Head'
    for i in range(3): h(f'pelo_{k}_{i+1}', q[i], q[i+1], p, ''); p = f'pelo_{k}_{i+1}'
ZF = [1.09, .80, .50, .17]; RF = [(.135, .125, -.01), (.185, .15, -.015), (.215, .165, -.02), (.235, .18, -.02)]   # rx, ry, centro y
for k in range(8):
    a = k*math.tau/8; q = [(r[0]*math.sin(a), r[2]-r[1]*math.cos(a), z) for z, r in zip(ZF, RF)]; p = M+'Hips'
    for i in range(3): h(f'falda_{k}_{i+1}', q[i], q[i+1], p, ''); p = f'falda_{k}_{i+1}'
arm = bpy.data.armatures.new('madre_huesos'); rig = bpy.data.objects.new('Madre', arm); bpy.context.scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode='EDIT'); eb = arm.edit_bones
r = eb.new('Root'); r.head = (0, 0, 0); r.tail = (0, 0, .12)
for n, (a, b, p) in J.items():
    e = eb.new(n); e.head = a; e.tail = b; e.parent = eb[p]
    e.align_roll(Vector((0, -1, 0)) if abs((b-a).normalized().y) < .8 else Vector((0, 0, 1)))
bpy.ops.object.mode_set(mode='OBJECT')
print('huesos', len(arm.bones))

# ------------------------------------------------------------------ pesos
P = np.array([v.co for v in me.vertices]); n = len(P); X, Y, Z = P.T; aX = np.abs(X)
pelo = np.array([d.value for d in me.attributes['pelo'].data]).astype(bool)
names = ['Root']+list(J); I = {q: i for i, q in enumerate(names)}; W = np.zeros((n, len(names)))
S = lambda a, b, x: (lambda t: t*t*(3-2*t))(np.clip((x-a)/(b-a), 0, 1))
ady = [[] for _ in range(n)]
for e in me.edges: a, b = e.vertices; ady[a].append(b); ady[b].append(a)
def inunda(sem, ok):
    s = np.zeros(n, bool); s[sem] = True; st = list(sem)
    while st:
        for b in ady[st.pop()]:
            if not s[b] and ok[b]: s[b] = True; st.append(b)
    return s
# --- brazos (lo de fuera del vestido, siguiendo la malla desde la muñeca)
braz = {}
for s, k in (('Left', 1), ('Right', -1)):
    xs = X*k; sem = np.where((xs > .265) & (Z > .7) & (Z < .9) & ~pelo)[0]
    ok = (Z < .97) & (xs > .16)
    braz[s] = inunda(sem, ok) & ~pelo
    # trozos sueltos de la mano y el antebrazo: los que quedan junto al eje del brazo
    ej = [J[M+s+q][0] for q in ('Arm', 'ForeArm', 'Hand')]+[J[M+s+'HandMiddle1'][0]]
    d = np.full(n, 9.)
    for a, b in zip(ej[1:], ej[2:]):
        a, b = np.array(a), np.array(b); t = np.clip(((P-a)@(b-a))/((b-a)@(b-a)), 0, 1); d = np.minimum(d, np.linalg.norm(P-a-t[:, None]*(b-a), axis=1))
    e = J[M+s+'Arm'][0]; a, b = np.array(e), ej[1]; b = np.array(b); t = np.clip(((P-a)@(b-a))/((b-a)@(b-a)), 0, 1)
    d = np.minimum(d, np.linalg.norm(P-a-t[:, None]*(b-a), axis=1))
    braz[s] |= (d < .044) & (Z < 1.27) & (Z > .7) & (xs > .165) & ~pelo
# --- piernas (piel por debajo del vestido)
pier = {}
for s, k in (('Left', 1), ('Right', -1)):
    a, b = np.array(J[M+s+'Leg'][0]), np.array(J[M+s+'Leg'][1]); t = np.clip(((P-a)@(b-a))/((b-a)@(b-a)), 0, 1.2)
    d = np.linalg.norm(P-a-t[:, None]*(b-a), axis=1)
    pier[s] = (X*k > 0) & (((d < .058) & (Z < .45)) | ((Z < .125) & (aX < .17) & (Y < .135)))
brz = braz['Left'] | braz['Right']; prn = pier['Left'] | pier['Right']
falda = (Z < 1.13) & ~brz & ~prn & ~pelo; pf = pelo & (Z < 1.0); falda |= pf; pelo = pelo & ~pf
torso = ~brz & ~prn & ~falda & ~pelo
def alto(m, js, z=None, an=.045):
    """reparte por altura entre huesos encadenados; js = [(hueso, altura donde empieza)]"""
    z = Z[m] if z is None else z; acc = np.ones(m.sum())
    for (b, _), sig in zip(js, js[1:]+[None]):
        if sig is None: W[m, I[b]] += acc
        else:
            f = S(sig[1]-an, sig[1]+an, z); W[m, I[b]] += acc*(1-f); acc = acc*f
# torso, cuello y cabeza
alto(torso, [(M+'Hips', 0), (M+'Spine', 1.06), (M+'Spine1', 1.17), (M+'Spine2', 1.30), (M+'Neck', 1.505), (M+'Neck1', 1.545), (M+'Head', 1.585)], an=.035)
cara = torso & (Y < -.03) & (Z > 1.525); W[cara] = 0; W[cara, I[M+'Head']] = 1     # la barbilla no se va con el cuello
# hombros y mangas
for s, k in (('Left', 1), ('Right', -1)):
    xs = X*k; A, Sh, F, Ma = (I[M+s+q] for q in ('Arm', 'Shoulder', 'ForeArm', 'Hand'))
    m = torso & (Z > 1.18) & (Z < 1.53)
    borde = np.interp(Z, [1.18, 1.30, 1.38, 1.47], [.165, .15, .135, .125])
    f = S(-.012, .035, xs-borde)*m; g = S(-.075, .0, xs-borde)*m*S(1.36, 1.44, Z)*(1-f)*.75
    W *= (1-f-g)[:, None]; W[:, A] += f; W[:, Sh] += g
    b = braz[s]; W[b] = 0
    e = S(1.165-.04, 1.165+.04, Z); mu = S(.93-.022, .93+.022, Z)
    W[b, A] = e[b]; W[b, F] = (mu*(1-e))[b]; W[b, Ma] = (1-mu)[b]
    # dedos: el más cercano; a lo largo, cambio suave en cada articulación
    man = b & (Z < .885); ix = np.where(man)[0]; Q = P[ix]*[k, 1, 1]; D = []; T = []
    for d, q in DEDOS.items():
        q = [np.array(t) for t in q]; best = np.full(len(ix), 9.); u = np.zeros(len(ix))
        for i in range(3):
            v = q[i+1]-q[i]; t = ((Q-q[i])@v)/(v@v); tc = np.clip(t, -.6 if i == 0 else 0, 1 if i < 2 else 1.4)
            dd = np.linalg.norm(Q-q[i]-tc[:, None]*v, axis=1); c = dd < best; best[c] = dd[c]; u[c] = i+tc[c]
        D.append(best); T.append(u)
    D = np.array(D); T = np.array(T); f = D.argmin(0); u = T[f, np.arange(len(ix))]
    for fi, d in enumerate(DEDOS):
        c = f == fi; j = ix[c]; uu = u[c]; hs = [I[f'{M}{s}Hand{d}{i}'] for i in (1, 2, 3)]; an = .16
        e1 = S(-.22, .16, uu); e2 = S(1-an, 1+an, uu); e3 = S(2-an, 2+an, uu)
        w0 = W[j].copy(); W[j] = w0*(1-e1)[:, None]
        W[j, hs[0]] += e1*(1-e2); W[j, hs[1]] += e1*e2*(1-e3); W[j, hs[2]] += e1*e2*e3
    # piernas
    c = pier[s]; W[c] = 0; to = S(.105, .075, Z)*1.0; dp = S(-.045, -.075, Y)*to
    W[c, I[M+s+'Leg']] = (1-to)[c]; W[c, I[M+s+'Foot']] = (to-dp)[c]; W[c, I[M+s+'ToeBase']] = dp[c]
# mandíbula
mj = torso & (Z > 1.53) & (Z < 1.592) & (Y < -.045) & (aX < .06)
f = S(1.590, 1.578, Z)*S(.060, .045, aX)*S(-.045, -.07, Y)*mj; W *= (1-f)[:, None]; W[:, I[M+'Jaw']] += f
# falda: por ángulo entre tiras vecinas y por altura
m = falda; ang = (np.arctan2(X[m], -(Y[m]+.015)) % math.tau)/math.tau*8; k0 = np.floor(ang).astype(int) % 8; fr = S(0, 1, ang-np.floor(ang)); ix = np.where(m)[0]
z = Z[m]; hp = S(1.02, 1.12, z); w1 = S(.80-.10, .80+.10, z); w2 = S(.50-.10, .50+.10, z)
W[ix, I[M+'Hips']] = hp
for q, w in ((k0, 1-fr), ((k0+1) % 8, fr)):
    for i, v in ((1, w1), (2, w2*(1-w1)), (3, 1-w2)):
        np.add.at(W, (ix, np.array([I[f'falda_{a}_{i}'] for a in q])), w*v*(1-hp))
# pelo: el casco va con la cabeza; lo que cuelga, con los mechones más cercanos en ángulo
m = pelo; ix = np.where(m)[0]; an = np.arctan2(X[m], -(Y[m]-.04)); ks = list(PELO); ca = np.array([math.atan2(PELO[q][1][0], -(PELO[q][1][1]-.04)) for q in ks])
df = np.abs((an[:, None]-ca+math.pi) % math.tau-math.pi); wa = np.exp(-(df/.42)**2)+1e-6; wa /= wa.sum(1, keepdims=True)
r = np.hypot(X[m], Y[m]-.03); z = Z[m]; cu = S(1.665, 1.58, z)*S(.055, .095, r+np.maximum(0, 1.55-z)); W[ix, I[M+'Head']] = 1-cu
for j, q in enumerate(ks):
    z1, z2 = PELO[q][1][2], PELO[q][2][2]; a = S(z1+.05, z1-.05, z); b = S(z2+.05, z2-.05, z)
    for i, v in ((1, 1-a), (2, a*(1-b)), (3, a*b)): W[ix, I[f'pelo_{q}_{i}']] += cu*wa[:, j]*v
# hasta 4 huesos por vértice
o4 = np.argsort(-W, 1)[:, :4]; w4 = np.take_along_axis(W, o4, 1); w4[w4 < .015] = 0; t = w4.sum(1); print('sin peso', (t < .5).sum()); w4 /= np.maximum(t, 1e-6)[:, None]
gr = [ob.vertex_groups.new(name=q) for q in names]
for i in range(n):
    for a, b in zip(o4[i], w4[i]):
        if b > 0: gr[a].add([i], float(b), 'REPLACE')
# ------------------------------------------------------------------ caras que unen partes que se separan: fuera
import os; sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'mueve')); from mueve import Personaje
p = Personaje(rig); c = p.quieto(5)
for s, k in (('Left', 1), ('Right', -1)):
    c.gira(s+'Arm', [0, -1, 0], [80*-k, 40*-k, 0, 0, 20*-k]); c.gira(s+'Arm', [1, 0, 0], [0, 0, 80, -35, 0]); c.gira(s+'UpLeg', [1, 0, 0], [0, 45*k, -45*k, 0, 80]); c.gira(s+'Leg', [1, 0, 0], [0, 0, 0, 60, -80])
c.gira('Head', [0, 0, 1], [0, 0, 0, 70, -70])
G, Xh = c.fk(); ii = np.array([p.i[q] for q in names]); W4 = np.zeros_like(W); np.put_along_axis(W4, o4, w4, 1); Q = []
for f in range(5):
    A = G[f, ii]@np.swapaxes(p.R0[ii], 1, 2); Q.append(np.einsum('vb,bij,vbj->vi', W4, A, P[:, None]-p.H[ii][None], optimize=True)+W4@Xh[f, ii])
ed = np.array([e.vertices[:] for e in me.edges]); l0 = np.linalg.norm(P[ed[:, 0]]-P[ed[:, 1]], axis=1); mal = np.zeros(len(ed), bool)
for q in Q: l = np.linalg.norm(q[ed[:, 0]]-q[ed[:, 1]], axis=1); mal |= (l > .045) & (l > 3.2*np.maximum(l0, .006))
bm = bmesh.new(); bm.from_mesh(me); bm.edges.ensure_lookup_table(); el = {tuple(sorted(x)) for x in ed[mal].tolist()}
fu = [f for f in bm.faces if any(tuple(sorted((e.verts[0].index, e.verts[1].index))) in el for e in f.edges)]; print('caras puente quitadas', len(fu), 'de', len(bm.faces))
bmesh.ops.delete(bm, geom=fu, context='FACES'); bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bm.to_mesh(me); bm.free()
ob.parent = rig; md = ob.modifiers.new('esqueleto', 'ARMATURE'); md.object = rig
me.attributes.remove(me.attributes['pelo'])
print('brazos', [int(v.sum()) for v in braz.values()], 'piernas', [int(v.sum()) for v in pier.values()], 'falda', falda.sum(), 'pelo', pelo.sum(), 'torso', torso.sum())
bpy.ops.wm.save_as_mainfile(filepath=out)
