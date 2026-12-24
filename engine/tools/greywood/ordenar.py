#!/usr/bin/env python3
"""Quita de lleno.json lo que se cruza con otra cosa o no se apoya en nada, según tests/gw_auditoria (/tmp/auditoria.json y /tmp/flotan.json).
Uso: ordenar.py <engine>   (después de llenar.py y de pasar la auditoría; repetir hasta que no quite nada)"""
import json, sys
E = sys.argv[1]
f = E + '/greywood/lleno.json'
L = json.load(open(f)); A = json.load(open(E + '/greywood/amueblado.json'))
pares = json.load(open('/tmp/auditoria.json')); flot = json.load(open('/tmp/flotan.json'))
FIJO = ('lavabo', 'vater', 'radiador', 'banera', 'estante')           # esto se queda; se va lo otro
VALE = ('pelo', 'roseton_techo', 'generador', 'tirador', 'boulder_01', 'bark_debris_01', 'an_trici_cuadro', 'g_sierra')
APOYA = ('Shelf_01', 'wooden_bookshelf_worn', 'cortina_tul', 'cortina_gris', 'old_bed_frame', 'dining_table', 'painted_wooden_sofa')   # aquí solo se sube, no se quita
MANUAL = [36, 101, 482, 957, 1009]      # cajonera metida en el reloj de pie, estante metido en la mesa de la despensa, consola con el retrato detrás
SALE = ['wooden_crate_02', 'wooden_bucket_01', 'terr_old_and_dusty_multi_crate_st', 'painted_wooden_shelves', 'obj_old_jewelry_box', 'obj_old_bible', 'brass_vase_01', 'ropa_folded_newspaper', 'obj_old_book', 'obj_stack_of_old_books', 'x_carnicero_knife_collection', 'x_tortura_rusted_chain_shackles', 'wall_clock',
        's_cesto_ropa', 'obj_sack_v1', 'obj_sack_v2', 'wine_barrel_01', 'Barrel_01', 'small_wooden_table_01', 'ropa_towel_rail', 'painted_wooden_chair_01',
        'painted_wooden_chair_02', 'ropa_boots']
quita, piezas = set(i for i in flot if i >= 0), set()
sube = {}
for i in MANUAL:
    if i in L['quitar']: continue
    piezas.add(i); p = A['piezas'][i]
    R = 0.75
    for k, c in enumerate(L['cosas']):
        if abs(c[1] - p['p'][0]) < 0.45 and abs(c[3] - p['p'][2]) < R and p['p'][1] + 0.1 < c[2] < p['p'][1] + 2.4: quita.add(k)
    for k, q in enumerate(A['piezas']):
        if k != i and abs(q['p'][0] - p['p'][0]) < 0.4 and abs(q['p'][2] - p['p'][2]) < R and p['p'][1] + 0.3 < q['p'][1] < p['p'][1] + 2.4: print('  ¿encima de', p['m'], '?', k, q['m'], q.get('t'), q['p'])
for g, na, qa, ia, nb, qb, ib, dy in pares:
    if na in VALE or nb in VALE or 'maya' in qa + qb and 'lleno' not in (qa, qb):
        continue
    a, b = qa == 'lleno', qb == 'lleno'
    pa = ia >= 0 and not a and 'azar' not in qa; pb = ib >= 0 and not b and 'azar' not in qb
    if a and b:
        if ia in quita or ib in quita: continue
        quita.add(ib if na in FIJO else ia)
    elif (a or b) and dy > 0: sube[ia if a else ib] = max(dy, sube.get(ia if a else ib, 0))
    elif (a and nb in APOYA) or (b and na in APOYA): pass
    elif a and na not in FIJO: quita.add(ia)
    elif b and nb not in FIJO: quita.add(ib)
    else:
        c = [(SALE.index(n), i) for n, i, p in ((na, ia, pa), (nb, ib, pb)) if p and n in SALE]
        if c and not any(i in piezas for _, i in c):
            piezas.add(min(c)[1])
        elif not c: print('queda:', na, qa, '×', nb, qb, '%.2f' % g)
print('fuera %d cosas y %d piezas · suben %d' % (len(quita), len(piezas), len(sube)))
for i, dy in sube.items(): L['cosas'][i][2] = round(L['cosas'][i][2] + dy, 4)
L['cosas'] = [c for i, c in enumerate(L['cosas']) if i not in quita]
for i in sorted(piezas):
    p = A['piezas'][i] if i < len(A['piezas']) else None
    if p is None or p.get('t') == 'plano':
        if p: L['quitar'].append(i); continue
        print('modelo de lleno', i, L['modelos'][i - len(A['piezas'])]['m']); continue
    L['quitar'].append(i)
    for k, c in enumerate(A['choques']):
        if abs(c[0] - p['p'][0]) < 0.12 and abs(c[2] - p['p'][2]) < 0.12 and abs(c[1] - p['p'][1]) < 1.5 and 'ropa_' not in p['m'] and 'libro' not in p['m'] and 'book' not in p['m']:
            print('choque', p['m'], c); L.setdefault('quitar_choques', []).append(k)
L['quitar'] = sorted(set(L['quitar']))
json.dump(L, open(f, 'w'), separators=(',', ':'), ensure_ascii=False)
