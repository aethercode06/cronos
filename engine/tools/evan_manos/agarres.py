"""Qué forma tiene cada cosa que coge Evan y con qué dedos (la mano izquierda; el derecho es su espejo).
Ejes de la mano: X del índice al meñique, Y hacia los dedos, Z hacia el dorso; el origen, el nudillo del dedo corazón."""
import numpy as np
from evan import cilindro, caja, bola, une, rv, g2, V
F3 = [('Index', 3), ('Middle', 3), ('Ring', 3), ('Pinky', 3)]
PUÑO = dict(Index=(58, 0, 62, 36), Middle=(64, 0, 66, 38), Ring=(68, 0, 66, 38), Pinky=(72, 0, 62, 36), Thumb=(28, 0, 0, 14, 24))
def todos(e, solo=None):
    R = {}
    def ok(k): return solo is None or k in solo
    # la linterna: mango de 2,07 cm de radio a lo largo de su Z (hacia la luz = hacia el índice), cruzado en la palma, el pulgar encima
    if ok('linterna'): R['linterna'] = e.agarra(cilindro(.0183, -.105, .030), (rv(V([0, 0, 1.])*g2(-56))@V([[0, 0, -1.], [0, 1, 0], [1, 0, 0]]), (.004, -.016, -.033)), F3+[('Index', 2), ('Middle', 2), ('Ring', 2), ('Pinky', 2), ('Index', 1), ('Middle', 1), ('Ring', 1), 'palma', ('Thumb', 3)], PUÑO, ver='linterna')
    ej = lambda z, y: (lambda z, y: np.stack([np.cross(y, z), y, z], 1))(*(lambda z, y: (z, (y-z*(y@z))/np.linalg.norm(y-z*(y@z))))(V(z, float)/np.linalg.norm(z), V(y, float)))      # marco con su Z en z y su Y lo más cerca de y
    PINZA = dict(Index=(48, 0, 42, 22), Middle=(56, 0, 50, 28), Ring=(62, 0, 66, 38), Pinky=(64, 0, 68, 40), Thumb=(38, 6, 0, 10, 22))
    # la cerilla: entre las yemas del pulgar y el índice, con el corazón detrás
    if ok('cerilla'): R['cerilla'] = e.agarra(cilindro(.0014, -.008, .038), (ej((-.70, .70, .0), (0, 0, 1)), (-.022, .046, -.050)), [('Index', 3), ('Thumb', 3)], PINZA, libre=(.03, .5), ver='cerilla', cierra=False, hunde=.0006)
    # la llave: el ojo, plano entre la yema del pulgar y el lado del índice
    if ok('llave'): R['llave'] = e.agarra(une(caja((0, 0, 0), (.0165, .0034, .0115)), cilindro(.0027, .010, .085)), (ej((-.45, .9, -.1), (.5, .25, 1)), (-.026, .034, -.046)), [('Index', 3), ('Thumb', 3)], dict(PINZA, Index=(50, 0, 58, 34)), libre=(.03, .4), ver='llave', cierra=False)
    # la campanilla: la cinta de arriba, colgando de tres dedos
    if ok('campanilla'): R['campanilla'] = e.agarra(une(caja((0, 0, -.001), (.0070, .0026, .009)), cilindro(.0130, -.030, -.012), cilindro(.0245, -.055, -.030)), (ej((-.62, -.50, .60), (.5, .3, .8)), (-.012, .056, -.059)), [('Index', 3), ('Thumb', 3)], dict(PINZA, Middle=(66, 0, 74, 40), Ring=(70, 0, 80, 44), Pinky=(70, 0, 80, 44)), libre=(.03, .35), ver='campanilla', cierra=False)
    # la cámara, por las puntas: el lado contra la palma, los dedos doblados por delante sin llegar al objetivo, el pulgar por detrás y el índice arriba
    for k, sx in (('camara', 1), ('camara_izq', -1)):
        ce = lambda p, sx=sx: une(caja((0, 0, 0), (.0685, .0165, .0335), .006), lambda p: cilindro(.0225, 0, .058, 1)(p-V([-.010*sx, 0, -.0067])))(p)
        if ok(k): R[k] = e.agarra(ce, (ej((-1, 0, 0), (0, 1, 0)), (.014, .012, -.084)), [('Middle', 3), ('Ring', 3), ('Pinky', 3), ('Thumb', 3), 'palma'], dict(Index=(18, 0, 62, 38), Middle=(16, 0, 78, 34), Ring=(18, 0, 78, 34), Pinky=(22, 0, 74, 34), Thumb=(20, 10, 0, 10, 20)), libre=(.02, .3), ver=k)
    # la botella por el cuerpo (3,7 cm de radio), de pie: el pulgar por un lado y los dedos por el otro
    if ok('botella'): R['botella'] = e.agarra(cilindro(.0378, -.13, .055), (rv(V([0, 0, 1.])*g2(-8))@V([[0, 0, -1.], [0, 1, 0], [1, 0, 0]]), (.004, .010, -.056)), F3+[('Index', 2), ('Middle', 2), ('Ring', 2), ('Pinky', 2), 'palma', ('Thumb', 3)], dict(Index=(36, -2, 42, 24), Middle=(40, 0, 44, 26), Ring=(42, 1, 44, 26), Pinky=(46, 3, 42, 24), Thumb=(24, 14, 0, 12, 18)), libre=(.02, .25), ver='botella')
    # la caja de cerillas: de canto, entre el pulgar y los dedos
    if ok('caja'): R['caja'] = e.agarra(caja((0, 0, 0), (.0275, .0055, .016)), (ej((-.35, .15, .9), (.9, .3, .3)), (-.012, .040, -.046)), [('Index', 3), ('Middle', 3), ('Thumb', 3)], dict(PINZA, Index=(40, 0, 46, 26), Middle=(46, 0, 48, 28), Thumb=(30, 10, 0, 8, 18)), libre=(.03, .5), ver='caja', cierra=False)
    # el borde de algo plano que se lleva con las dos manos (el cepo, una tabla): los dedos por debajo, el pulgar por encima. x del objeto hacia fuera, z arriba
    if ok('borde'):
        no = dict(Index=(2, -3, 4, 2), Middle=(3, 0, 4, 2), Ring=(4, 3, 5, 2), Pinky=(6, 6, 6, 3), Thumb=(24, 30, 0, 4, 6)); x0 = V([v for d in ('Index', 'Middle', 'Ring', 'Pinky', 'Thumb') for v in no[d]], float); A, o = e.marco('Left'); p = lambda d, j: A.T@(e.mano(x0, e.yema[d, j]).mean(0)-o); m = lambda j: np.mean([p(d, j) for d in ('Index', 'Middle', 'Ring')], 0)
        yd = m(3)-m(1); yd[0] = 0; yd /= np.linalg.norm(yd); up = V([0, 0, -1.]); up = up-yd*(up@yd); up /= np.linalg.norm(up)      # a lo largo de los dedos, y hacia el lado de la palma
        R['borde'] = e.agarra(caja((-.10, 0, 0), (.10, .11, .013), .004), (np.stack([-yd, np.cross(up, -yd), up], 1), m(2)+up*.0135-yd*.030), F3+[('Index', 2), ('Middle', 2), ('Ring', 2), ('Thumb', 3)], no, libre=(.012, .12), ver='borde', cierra=False); R['cepo'] = R['borde']
    # dentro del puño: una cuerda, el asa de un bidón (el centro del hueco que dejan los dedos)
    def en_puño(R_, **q):
        a = e.puño(**q); A, o = e.marco('Left'); p = lambda k: e.mano(a.x, e.yema[k]).mean(0); a.t = A.T@(np.mean([(p((d, 3))+p((d, 2))+p((d, 1)))/3 for d in ('Middle', 'Ring')], 0)-o); a.R = V(R_, float); return a
    if ok('soga'): R['soga'] = en_puño([[0, 0, -1.], [0, 1, 0], [1, 0, 0]])
    # el mango de una cizalla (2 cm de radio): cruza la palma a lo largo de los nudillos, los cuatro dedos lo rodean y el pulgar cierra encima. Z hacia el índice
    if ok('mango'): R['mango'] = e.agarra(cilindro(.0200, -.20, .20), (rv(V([0, 0, 1.])*g2(-14))@V([[0, 0, -1.], [0, 1, 0], [1, 0, 0]]), (.002, -.004, -.037)), F3+[('Index', 2), ('Middle', 2), ('Ring', 2), ('Pinky', 2), ('Index', 1), ('Middle', 1), ('Ring', 1), 'palma', ('Thumb', 3)], dict(Index=(52, 0, 66, 36), Middle=(56, 0, 68, 38), Ring=(60, 0, 68, 38), Pinky=(64, 0, 64, 36), Thumb=(30, 6, 0, 16, 30)), ver='mango')
    if ok('bidon'): R['bidon'] = en_puño(np.stack([V([-1., 0, 0]), np.cross([0, 0, 1.], [-1., 0, 0]), V([0, 0, 1.])], 1)      # la palma encima del asa, el tapón hacia el índice
            , dedos=dict(Index=(58, 2, 86, 46), Middle=(62, 0, 88, 48), Ring=(65, -1, 86, 48), Pinky=(70, -4, 80, 46)))
    # el puño cerrado sin nada (correr): los dedos alrededor de un hueco pequeño y el pulgar cruzado por delante
    if ok('puño'): R['puño'] = e.puño()
    # el pomo de una puerta
    if ok('pomo'): R['pomo'] = e.agarra(bola((0, 0, 0), .029), (ej((0, .25, 1.), (0, 1, 0)), (.006, .030, -.052)), F3+[('Thumb', 3)], dict(Index=(38, -4, 34, 18), Middle=(42, 0, 36, 20), Ring=(44, 2, 36, 20), Pinky=(44, 6, 34, 18), Thumb=(28, 12, 0, 8, 16)), libre=(.03, .4), ver='pomo')
    return R
def modelos():
    """archivo, escala, giro y sitio del modelo en los ejes de su forma"""
    return {'cerilla': ('greywood/evan/cerilla.glb', 1., np.eye(3), (0, 0, 0)), 'linterna': ('zarek/objetos/linterna_retro.glb', .0090, rv(V([0, 1., 0])*g2(-90)), (0, 0, 0)), 'llave': ('greywood/objetos/o_llave_vieja.glb', 1., rv(V([0, 1., 0])*g2(90)), (-.0175, 0, .034)), 'campanilla': ('zarek/objetos/s_campanilla.glb', 1.15, np.eye(3), (0, 0, -.0545)), 'camara': ('greywood/objetos/o_camara.glb', 1., np.eye(3), (0, .017, -.0345)), 'botella': ('zarek/objetos/s_botella.glb', 1., np.eye(3), (0, 0, -.115)), 'cepo': ('zarek/objetos/s_cepo.glb', 1., np.eye(3), (-.205, 0, .013)), 'bidon': ('zarek/objetos/s_gasolina2.glb', .75, np.eye(3), (.0135, 0, -.347)), 'caja': ('zarek/objetos/s_cerillas.glb', 1., rv(V([1., 0, 0])*g2(90)), (0, .0055, 0))}
def pieza(k, bpy, H='/home/claude/cronos/engine/'):
    """el modelo de verdad en los ejes de su forma (metros); si no hay, la forma sola"""
    MO = modelos(); MO['camara_izq'] = MO['camara']
    if k == 'pomo': bpy.ops.mesh.primitive_uv_sphere_add(radius=.029); o = bpy.context.object; m = bpy.data.materials.new('laton'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs[0].default_value = (.35, .22, .07, 1); b.inputs['Metallic'].default_value = 1; b.inputs['Roughness'].default_value = .35; o.data.materials.append(m); return o
    if k in MO:
        f, s, R, t = MO[k]; a = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=H+f); bpy.context.view_layer.update(); ms = [o for o in bpy.data.objects if o not in a and o.type == 'MESH']; from mathutils import Matrix
        for o in ms: m = np.eye(4); m[:3, :3] = R*s; m[:3, 3] = t; o.data.transform(o.matrix_world); o.data.transform(Matrix(m.tolist())); o.parent = None; o.matrix_world = Matrix.Identity(4)
        for o in [o for o in bpy.data.objects if o not in a and o.type != 'MESH']: bpy.data.objects.remove(o)
        bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in ms]; bpy.context.view_layer.objects.active = ms[0]; bpy.ops.object.join(); return ms[0]

def provisional(k, bpy):      # la forma sola, para ver el agarre
    if k == 'mango': bpy.ops.mesh.primitive_cylinder_add(radius=.0205, depth=.36)
    elif k == 'soga': bpy.ops.mesh.primitive_cylinder_add(radius=.0055, depth=.24)
    else: bpy.ops.mesh.primitive_cube_add(size=1, scale=(.2, .22, .026), location=(.10, 0, 0)); bpy.ops.object.transform_apply(location=True, scale=True)
    return bpy.context.object
