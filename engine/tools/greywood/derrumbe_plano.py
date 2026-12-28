"""Aplasta en muebles.glb las piedras del plano que cerraban el túnel de las guardianas (sin choque y con la
cámara dentro): el derrumbe de verdad lo pone mundo.gd. python3 derrumbe_plano.py <engine> (se puede repetir)"""
import json, struct, sys, numpy as np
f = sys.argv[1] + '/greywood/modelos/muebles.glb'
b = bytearray(open(f, 'rb').read()); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); o = 28 + n; q = 0
for no in j['nodes']:
    if 'Lm2_roca' in no.get('name', ''):
        for p in j['meshes'][no['mesh']]['primitives']:
            a = j['accessors'][p['attributes']['POSITION']]; v = j['bufferViews'][a['bufferView']]; st = v.get('byteStride', 12); of = o + v.get('byteOffset', 0) + a.get('byteOffset', 0)
            P = np.array([struct.unpack_from('<3f', b, of + k * st) for k in range(a['count'])])
            i = j['accessors'][p['indices']]; iv = j['bufferViews'][i['bufferView']]; t, w = {5123: ('<3H', 6), 5125: ('<3I', 12)}[i['componentType']]; oi = o + iv.get('byteOffset', 0) + i.get('byteOffset', 0)
            for k in range(i['count'] // 3):
                x = struct.unpack_from(t, b, oi + k * w)
                if P[list(x)].mean(0)[2] < -46 and len(set(x)) == 3:
                    struct.pack_into(t, b, oi + k * w, x[0], x[0], x[0]); q += 1
open(f, 'wb').write(b); print('quitados', q)
