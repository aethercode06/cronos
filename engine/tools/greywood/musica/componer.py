"""Música propia de GREYWOOD: La cena. Compuesta aquí, nota a nota, y tocada con las muestras de orquesta VSCO 2 Community Edition
(Versilian Studios, CC0: github.com/sgossner/VSCO-2-CE).   python3 componer.py <carpeta VSCO-2-CE> <salida> [tema,tema]
El tema de la casa son tres notas iguales (los tres toques de la radio) y una caída. Está en todas las piezas.
  menu    la portada: un piano vertical, lejos, y un chelo que contesta
  calma   después del peligro y en el refugio: casi nada
  damian  te persigue: contrabajos y chelos a contratiempo, timbales, hierro
  madre   ella viene: ninguna melodía, cuerdas que resbalan y un latido
  final   el abrazo: el tema, por fin entero, y resuelve en mayor
  alba    fuera, de día: el piano del principio, ya sin nadie detrás"""
import sys, os, glob, re, subprocess, numpy as np
from scipy.io import wavfile
from scipy.signal import fftconvolve, butter, sosfilt, resample_poly
SR = 44100; VS, SAL = sys.argv[1], sys.argv[2]; SOLO = sys.argv[3].split(',') if len(sys.argv) > 3 else None; rng = np.random.default_rng(24)
PC = {'C': 0, 'C#': 1, 'D': 2, 'D#': 3, 'E': 4, 'F': 5, 'F#': 6, 'G': 7, 'G#': 8, 'A': 9, 'A#': 10, 'B': 11}
def midi(n): m = re.match(r'([A-G]#?)(-?\d)$', n); return 12*(int(m[2])+1)+PC[m[1]]                         # notas mías: C4 = 60
INS = {'chelo': 'Strings/Cello Section/susvib', 'chelo_t': 'Strings/Cello Section/trem', 'chelo_s': 'Strings/Cello Section/spic', 'viola': 'Strings/Viola Section/susvib', 'viola_t': 'Strings/Viola Section/trem', 'violin': 'Strings/Violin Section/susVib', 'violin_t': 'Strings/Violin Section/Trem', 'violin_s': 'Strings/Violin Section/Spic',
       'bajo': 'Strings/Solo Contrabass/SusVib', 'bajo_s': 'Strings/Solo Contrabass/Spic', 'solo': 'Strings/Solo Violin/Arco Vib', 'piano': 'Keys/Upright Nr1'}
_C, _W = {}, {}
def lee(f):
    if f not in _W:
        s, a = wavfile.read(f); a = a.astype(np.float32)/(2**31 if a.dtype == np.int32 else 2**15 if a.dtype == np.int16 else 1); a = np.stack([a, a], 1) if a.ndim == 1 else a[:, :2]
        if s != SR: g = np.gcd(s, SR); a = resample_poly(a, SR//g, s//g, axis=0).astype(np.float32)
        e = np.abs(a).max(1); k = np.flatnonzero(e > max(1e-4, e.max()*.02)); a = a[max(0, (k[0] if len(k) else 0)-60):]; _W[f] = a
    return _W[f]
def catalogo(i):
    if i not in _C:
        r = []
        for f in glob.glob(f'{VS}/{INS[i]}/*.wav'):
            b = os.path.basename(f)[:-4]; m = re.search(r'_([A-G]#?)(\d)(?=_|$)', b)
            if not m: continue
            v = re.search(r'_v(\d)', b); v = int(v[1]) if v else {'pp': 1, 'mf': 2, 'f': 3}.get((re.findall(r'_(pp|mf|f)(?=_|$)', b) or ['mf'])[0], 2); r.append((12*(int(m[2])+(1 if i in ('piano', 'solo') else 2))+PC[m[1]], v, f))        # en las muestras C3 = 60, menos el piano y el violín solo (comprobado con su frecuencia)
        _C[i] = r; assert r, i
    return _C[i]
class Pista:
    def __init__(s, dur): s.n = int(dur*SR); s.b = np.zeros((s.n+SR*8, 2), np.float32); s.env = np.zeros_like(s.b)
    def pon(s, a, t, vol, pan, eco):
        i = int(t*SR); 
        if i >= len(s.b) or i < 0: return
        a = a[:len(s.b)-i]; p = np.array([np.cos((pan+1)*np.pi/4), np.sin((pan+1)*np.pi/4)], np.float32)*1.414; s.b[i:i+len(a)] += a*vol*p; s.env[i:i+len(a)] += a*vol*p*eco
    def nota(s, ins, n, t, dur, vol=.5, vel=None, pan=0., eco=.35, ata=0., suelta=.45, desl=0., aj=0.):
        """n = nota o midi; desl = semitonos que resbala durante la nota; aj = desafinado en centésimas"""
        m = midi(n) if isinstance(n, str) else n; cat = catalogo(ins); vs = sorted({v for _, v, _ in cat}); v0 = vs[-1] if vel is None and vol > .55 else vs[0] if vel is None else min(vs, key=lambda x: abs(x-vel)); d = min(abs(k-m) for k, v, _ in cat); cs = [(k, f) for k, v, f in cat if abs(k-m) == d and v == v0] or [(k, f) for k, v, f in cat if abs(k-m) == d]; k, f = cs[rng.integers(len(cs))]; a = lee(f)
        N = int((dur+suelta)*SR); ra = 2**((m-k+aj/100)/12); u = np.arange(N)/SR; r = ra*2**(desl*np.clip(u/max(dur, .01), 0, 1)/12); x = np.cumsum(r)-r[0]; L = len(a)
        if x[-1] > L-2 and not ins.endswith('_s') and ins != 'piano':                   # la muestra no llega: vuelve por dentro, sin que se note
            i0, i1 = int(L*.35), int(L*.8); w = i1-i0; y = np.where(x < i1, x, i0+np.abs((x-i1) % (2*w)-w)); x = y
        ok = x < L-2; x = x[ok]; i = x.astype(int); q = (x-i)[:, None].astype(np.float32); o = a[i]*(1-q)+a[i+1]*q; e = np.ones(len(o), np.float32); A = int(max(ata, .004)*SR); e[:A] *= np.linspace(0, 1, A)[:len(e)]**1.4; g = int(dur*SR); 
        if g < len(e): e[g:] *= np.cos(np.linspace(0, 1, len(e)-g)*np.pi/2)**2
        s.pon(o*e[:, None], t, vol, pan, eco)
    def golpe(s, pat, t, vol=.6, pan=0., eco=.4, tono=0., corta=None):
        fs = sorted(glob.glob(f'{VS}/{pat}')); assert fs, pat; a = lee(fs[rng.integers(len(fs))])
        if tono: x = np.arange(0, len(a)-2, 2**(tono/12)); i = x.astype(int); q = (x-i)[:, None].astype(np.float32); a = a[i]*(1-q)+a[i+1]*q
        if corta: g = int(corta*SR); a = a[:g]*np.linspace(1, 0, min(g, len(a)))[:, None]**.7
        s.pon(a.astype(np.float32), t, vol, pan, eco)
    def sala(s, seg=2.6, brillo=4200, mezcla=.5, lazo=False, techo=.89, grave=32):
        n = int(seg*SR*1.3); t = np.arange(n)/SR; ir = rng.normal(size=(n, 2)).astype(np.float32)*np.exp(-6.9*t/seg)[:, None]; ir = sosfilt(butter(2, brillo, 'low', fs=SR, output='sos'), ir, axis=0); ir = sosfilt(butter(1, 140, 'high', fs=SR, output='sos'), ir, axis=0); ir[:int(.012*SR)] *= .2; ir /= np.sqrt((ir**2).sum(0, keepdims=True))
        w = np.stack([fftconvolve(s.env[:, c], ir[:, c]) for c in (0, 1)], 1)[:len(s.b)]; o = s.b+w*mezcla; o = sosfilt(butter(2, grave, 'high', fs=SR, output='sos'), o, axis=0)
        if lazo: r = o[:s.n].copy(); c = o[s.n:]; c = c[:s.n]; r[:len(c)] += c; o = r                                    # la cola vuelve al principio: el bucle no se oye
        pk = np.abs(o).max(); o = o/pk*techo*1.25; o = np.tanh(o*1.02)*.93; return o.astype(np.float32)
def guarda(n, a, q=3):
    os.makedirs(SAL, exist_ok=True); w = f'/tmp/mus/{n}.wav'; wavfile.write(w, SR, (np.clip(a, -1, 1)*32767).astype(np.int16)); subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', w, '-c:a', 'libvorbis', '-q:a', str(q), f'{SAL}/{n}.ogg'], check=True)
    r = 20*np.log10(np.sqrt((a**2).mean())+1e-9); print(f'{n}: {len(a)/SR:.1f} s · {r:.1f} dB RMS · {os.path.getsize(f"{SAL}/{n}.ogg")//1024} KB')
h = lambda x=1.: rng.normal()*.012*x                                          # nadie toca clavado
# ------------------------------------------------------------------------------------------------- la portada
def menu():
    T = 3.6; P = Pista(T*24)                                                     # compás de 3,6 s; re menor
    def pno(n, t, v=.34, d=5.): P.nota('piano', n, t+h(), d, v, 1 if v < .4 else 2, pan=-.15, eco=.85, suelta=1.2, aj=rng.normal()*4)
    b = T/4
    tema = [('A4', 0, .36), ('A4', 1, .30), ('A4', 2, .27), ('F4', 4, .34), ('E4', 6, .30), ('D4', 8, .36), ('A4', 16, .34), ('A4', 17, .28), ('A4', 18, .26), ('G4', 20, .33), ('F4', 22, .30), ('E4', 24, .34)]
    tema2 = [('A4', 0, .38), ('A4', 1, .32), ('A4', 2, .29), ('C5', 4, .40), ('A#4', 6, .36), ('A4', 8, .38), ('F4', 10, .28), ('G4', 16, .36), ('G4', 17, .30), ('G4', 18, .27), ('F4', 20, .34), ('E4', 22, .31), ('C#4', 24, .36), ('D4', 28, .30)]
    baj = [('D3', 'A3'), ('D3', 'F3'), ('A#2', 'F3'), ('A#2', 'D3'), ('G2', 'D3'), ('G2', 'A#3'), ('A2', 'E3'), ('A2', 'C#4')]
    for v, (tm, t0) in enumerate(((tema, 0), (tema2, 8*T), (tema, 16*T))):
        for n, k, vo in tm: pno(n, t0+k*b, vo*(1 if v < 2 else .8)); (pno(midi(n)+12, t0+k*b+.02, vo*.35) if v == 1 else None)
        for i, (x, y) in enumerate(baj): pno(x, t0+i*T, .30); pno(y, t0+i*T+b*2+h(), .20)
    for t0, vo in ((8*T, .20), (16*T, .24)):                                    # el chelo contesta, más abajo
        for n, k, d in (('D3', 0, 7.4), ('A#2', 8, 7.2), ('G2', 16, 7.2), ('A2', 24, 6.6)): P.nota('chelo', n, t0+k*b, d*b, vo, 1, pan=.3, eco=.6, ata=1.1, suelta=1.6)
        for n, k, d in (('F3', 4, 3.6), ('F3', 12, 3.4), ('D3', 20, 3.6), ('E3', 28, 3.)): P.nota('viola', n, t0+k*b, d*b, vo*.6, 1, pan=-.4, eco=.7, ata=1., suelta=1.4)
    for k, n in ((16, 'A5'), (20, 'D6')): P.nota('violin_t', n, k*T, T*3.2, .035, 1, pan=.5, eco=.9, ata=3., suelta=3.)
    for k in (7.5, 15.5, 23.5): P.nota('bajo', 'D2', k*T-1., 3.4, .10, 1, eco=.5, ata=1.5, suelta=2.)
    return P.sala(3.6, 3000, .75, True)
def calma():
    T = 5.; P = Pista(T*16)
    for i, ns in enumerate((('D3', 'A3', 'F4'), ('A#2', 'F3', 'D4'), ('G2', 'D3', 'A#3'), ('A2', 'E3', 'A3'), ('D3', 'A3', 'E4'), ('C3', 'G3', 'E4'), ('A#2', 'F3', 'D4'), ('A2', 'E3', 'C#4'))):
        for j, n in enumerate(ns): P.nota(('chelo', 'viola', 'violin')[j], n, i*T*2+j*.5, T*2-.2, .085 if j else .12, 1, pan=(.3, -.3, .1)[j], eco=.9, ata=3., suelta=3.2)
    for t, n, v in ((3., 'A4', .22), (3.9, 'A4', .16), (4.8, 'A4', .13), (12., 'F4', .18), (23., 'D5', .15), (24.4, 'C5', .13), (33., 'A4', .2), (33.9, 'A4', .15), (34.8, 'A4', .12), (43., 'G4', .17), (44.5, 'E4', .14), (55., 'F5', .11), (63., 'E4', .17), (71., 'C#5', .10), (72.6, 'A4', .13)): P.nota('piano', n, t, 6., v, 1, pan=-.2, eco=1.1, suelta=2.)
    return P.sala(4.5, 2600, .9, True, .62)
# ------------------------------------------------------------------------------------------------- Damian
def damian():
    bpm = 138.; e = 60/bpm/2; C = 7; P = Pista(e*C*32)                            # siete corcheas: siempre falta un paso
    raiz = ['D2']*8+['D2']*4+['F2']*2+['E2']*2+['D2']*8+['A#1']*4+['C2']*2+['C#2']*2
    for c in range(32):
        t0 = c*C*e; r = midi(raiz[c]); f = 1.+.25*(c >= 16)
        for k, (q, v) in enumerate(((0, 1.), (0, .5), (0, .55), (1, .9), (0, .5), (0, .85), (-1 if c % 4 == 3 else 3, .75))):
            t = t0+k*e+h(.35); P.nota('chelo_s', r+12+q, t, .20, .50*v*f, 2, pan=.25, eco=.25, suelta=.12); P.nota('bajo_s', r+q, t, .24, .62*v*f, 2, pan=.05, eco=.2, suelta=.14)
            if c >= 8 and k in (0, 3, 5): P.nota('violin_s', r+36+q, t, .16, .20*v*f, 2, pan=-.4, eco=.4, suelta=.1)
        P.golpe('Percussion/BDrumNewhit_v5*', t0, .85, eco=.35)
        if c % 2: P.golpe('Percussion/BDrumNewhit_v4*', t0+3*e, .55, eco=.35)
        if c >= 4: P.golpe('Percussion/Timpani/Timpani2_Hit_v3*', t0+5*e, .42, pan=.2, eco=.5); P.golpe('Percussion/Timpani/Timpani1_Hit_v3*', t0+6*e, .34, pan=.2, eco=.5)
        if c >= 8: P.golpe('Percussion/BrakeDrum1_Hammer_v2*', t0+3*e, .16+.05*(c >= 16), pan=-.35, eco=.7, tono=-5)
        if c % 8 == 7: P.golpe('Percussion/Anvil_Hit1_v3*', t0+6*e, .20, pan=.4, eco=.9, tono=-9)
    for c, n, d in ((8, ('D5', 'D#5'), 4), (12, ('F5', 'E5'), 2), (14, ('G5', 'G#5'), 2), (16, ('A5', 'A#5'), 6), (22, ('G#5', 'A5'), 2), (24, ('A#5', 'B5'), 4), (28, ('C6', 'C#6'), 4)):
        for j, x in enumerate(n): P.nota('violin_t', x, c*C*e, d*C*e-.05, .15, 2, pan=-.5+j*.3, eco=.6, ata=.5, suelta=.35, desl=(1.2 if c >= 24 else 0))
    for c in (16, 20, 24, 28):                                                    # los tres toques, a golpes de metal en los graves
        for k in range(3): P.nota('chelo', 'D3' if c < 24 else 'A#2', (c*C+k*2)*e, .34, .40, 3, pan=.4, eco=.6, ata=.01, suelta=.2); P.nota('viola', 'A3' if c < 24 else 'F3', (c*C+k*2)*e, .34, .26, 2, pan=-.3, eco=.6, ata=.01, suelta=.2)
        P.nota('chelo', 'C#3' if c < 24 else 'A2', (c*C+7)*e, C*e*2.2, .34, 3, pan=.4, eco=.6, ata=.03, suelta=.5, desl=-1)
    P.golpe('Percussion/susCymb1-hit*', 0, .20, pan=.3, eco=.8); P.golpe('Percussion/susCymb1-hit*', 16*C*e, .24, pan=-.3, eco=.8)
    return P.sala(1.5, 5200, .42, True, .92, 36)
# ------------------------------------------------------------------------------------------------- ella
def madre():
    P = Pista(52.)
    for k in range(13): t = k*4.; P.golpe('Percussion/BDrumNewhit_v2*', t, .75, eco=.6, tono=-3); P.golpe('Percussion/BDrumNewhit_v1*', t+.42, .62, eco=.6, tono=-3)
    for t, a, b, d in ((0, 'D2', 0, 13.), (13, 'D2', -1, 13.), (26, 'C#2', 0, 13.), (39, 'C#2', 1, 13.)): P.nota('bajo', a, t, d, .42, 2, eco=.4, ata=1.6, suelta=1.6, desl=b); P.nota('bajo', midi(a)+.5, t, d, .24, 1, eco=.4, ata=2., suelta=1.6, desl=b, pan=.3)
    for i, (t, n, de, d) in enumerate(((1., 'A5', -2.5, 9.), (3., 'A#5', -3., 9.), (5.5, 'B5', -4.2, 8.), (13., 'F5', 3., 10.), (14.5, 'F#5', 3.6, 10.), (16.5, 'E5', 5., 9.), (26., 'C6', -5., 11.), (27., 'C#6', -4.4, 11.), (28.6, 'D6', -7., 10.), (39., 'A5', 4., 12.), (40.3, 'G#5', 5.5, 11.), (41.5, 'A#5', 3., 10.))): P.nota('violin', n, t, d, .115, 1, pan=(-.6, .1, .6)[i % 3], eco=.9, ata=2.4, suelta=2.4, desl=de)
    for i, (t, n, d) in enumerate(((7., 'D4', 6.), (8., 'D#4', 6.), (20., 'C4', 6.), (21., 'C#4', 6.), (33., 'D#4', 6.), (34., 'E4', 6.), (46., 'D4', 5.5), (46.7, 'C#4', 5.))): P.nota('viola_t', n, t, d, .15, 1, pan=(-.35, .35)[i % 2], eco=.7, ata=2.2, suelta=1.6, desl=.5)
    for t in (11., 24., 37., 50.):                                                # tres toques, en una tecla muerta
        for k in range(3): P.nota('piano', 'D2', t+k*.45, .5, .16, 1, eco=1.1, suelta=.3); P.nota('piano', 'D#2', t+k*.45, .5, .10, 1, eco=1.1, suelta=.3)
    return P.sala(4., 3600, .8, True, .8, 28)
# ------------------------------------------------------------------------------------------------- el abrazo
def final():
    b = 1.05; P = Pista(b*84+4.)
    ac = [('D2', 'A3', 'D4', 'F4'), ('A#1', 'F3', 'D4', 'F4'), ('G2', 'A#3', 'D4', 'G4'), ('A2', 'A3', 'C#4', 'E4'), ('D2', 'A3', 'D4', 'F4'), ('F2', 'A3', 'C4', 'F4'), ('G2', 'A#3', 'D4', 'G4'), ('A2', 'G3', 'C#4', 'E4'), ('A#1', 'F3', 'D4', 'F4'), ('C2', 'G3', 'C4', 'E4'), ('G1', 'G3', 'A#3', 'D4'), ('D2', 'F#3', 'A3', 'D4'), ('D2', 'F#3', 'A3', 'D4')]
    for i, c in enumerate(ac):
        t = i*6*b; d = (6 if i < 12 else 11)*b; f = [.55, .6, .65, .72, .85, .95, 1., 1., 1., .9, .75, .7, .5][i]
        P.nota('bajo', midi(c[0])+(12 if midi(c[0]) < 28 else 0), t, d, .22*f, 1, eco=.4, ata=.5, suelta=1.3); P.nota('chelo', midi(c[0])+12, t, d, .22*f, 1, pan=.35, eco=.5, ata=.5, suelta=1.3)
        for j, n in enumerate(c[1:]): P.nota(('viola', 'viola', 'violin')[j], n, t+.05*j, d, (.16, .15, .14)[j]*f, 1, pan=(-.1, -.35, -.55)[j], eco=.6, ata=.7, suelta=1.4)
    mel = [('A4', 6, 1), ('A4', 7, 1), ('A4', 8, 1.6), ('F4', 10, 1.8), ('G4', 12, 2), ('A#4', 14, 1), ('A4', 15, 2.8), ('E4', 18, 5.), ('A4', 24, 1), ('A4', 25, 1), ('A4', 26, 1.6), ('D5', 28, 2.2), ('C5', 30, 2), ('A4', 32, 1), ('F4', 33, 2.6), ('G4', 36, 1), ('G4', 37, 1), ('G4', 38, 1.6), ('A#4', 40, 1.8), ('A4', 42, 5.4),
           ('D5', 48, 1), ('D5', 49, 1), ('D5', 50, 1.6), ('F5', 52, 2), ('E5', 54, 2.8), ('C5', 57, 2.6), ('D5', 60, 2), ('A#4', 62, 1), ('G4', 63, 2.6), ('F#4', 66, 1), ('F#4', 67, 1), ('F#4', 68, 1.7), ('A4', 70, 2), ('D5', 72, 9.)]
    for n, k, d in mel: P.nota('solo', n, k*b+h(), d*b, .30 if 24 <= k < 66 else .22, 2 if 24 <= k < 66 else 1, pan=.08, eco=.75, ata=.10, suelta=.55)
    for n, k, d in mel:
        if 48 <= k < 66: P.nota('violin', n, k*b, d*b, .13, 1, pan=-.5, eco=.7, ata=.3, suelta=.8)
    for i, c in enumerate(ac):                                                    # el piano, por dentro
        for j, n in enumerate((c[1], c[2], c[3], midi(c[2])+12, c[3], c[2])):
            if i < 12: P.nota('piano', n, (i*6+j)*b+h(), 3.2, .11+.03*(4 <= i < 10), 1, pan=-.25, eco=.9, suelta=1.)
    for k in range(3): P.nota('piano', 'A4', (76+k)*b, 4.5, .17-.03*k, 1, pan=-.2, eco=1.1, suelta=2.)
    P.nota('piano', 'D4', 79.4*b, 7., .16, 1, pan=-.2, eco=1.1, suelta=2.); P.nota('piano', 'D3', 79.4*b, 7., .13, 1, pan=-.2, eco=1.1, suelta=2.)
    o = P.sala(3.4, 4200, .65, False); g = int(5*SR); o[-g:] *= np.linspace(1, 0, g)[:, None]**1.5; return o[:P.n+SR*4]
def alba():
    b = 1.15; P = Pista(b*62)
    for t0, tr in ((0, 0), (32, 0)):
        for n, k in (('A4', 0), ('A4', 1), ('A4', 2), ('F#4', 4), ('G4', 6), ('E4', 8), ('A4', 16), ('A4', 17), ('A4', 18), ('B4', 20), ('A4', 22), ('F#4', 24)): P.nota('piano', n, (t0+k)*b+h(), 5.5, .30, 2, pan=-.1, eco=.75, suelta=1.5)
        for i, (x, y, z) in enumerate((('D3', 'A3', 'D4'), ('B2', 'F#3', 'D4'), ('G2', 'D3', 'B3'), ('A2', 'E3', 'C#4'), ('D3', 'A3', 'F#4'), ('G2', 'D3', 'B3'), ('E2', 'B2', 'G3'), ('D3', 'A3', 'D4'))): 
            for j, n in enumerate((x, y, z)): P.nota('piano', n, (t0+i*4+j)*b+h(), 4.5, .19-.02*j, 1, pan=-.1, eco=.75, suelta=1.5)
            if t0: P.nota('chelo', x, (t0+i*4)*b, 4*b, .11, 1, pan=.3, eco=.6, ata=1., suelta=1.4); P.nota('viola', z, (t0+i*4)*b, 4*b, .07, 1, pan=-.3, eco=.6, ata=1., suelta=1.4)
    return P.sala(3., 4200, .6, True, .75)
for n, f in (('menu', menu), ('calma', calma), ('damian', damian), ('madre', madre), ('final', final), ('alba', alba)):
    if not SOLO or n in SOLO: guarda('gw_mus_'+n, f())
