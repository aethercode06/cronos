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
    if ok('linterna'): R['linterna'] = e.agarra(cilindro(.0183, -.105, .030), (rv(V([0, 0, 1.])*g2(-42))@V([[0, 0, -1.], [0, 1, 0], [1, 0, 0]]), (.004, -.016, -.033)), F3+[('Index', 2), ('Middle', 2), ('Ring', 2), ('Pinky', 2), ('Index', 1), ('Middle', 1), ('Ring', 1), 'palma', ('Thumb', 3)], PUÑO, ver='linterna')
    return R
def pieza(k, bpy, H='/home/claude/cronos/engine/'):
    """el modelo de verdad en los ejes de su forma (metros); si no hay, la forma sola"""
    MO = {'linterna': ('zarek/objetos/linterna_retro.glb', .0090, rv(V([0, 1., 0])*g2(-90)), (0, 0, 0))}
    if k in MO:
        f, s, R, t = MO[k]; a = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=H+f); bpy.context.view_layer.update(); ms = [o for o in bpy.data.objects if o not in a and o.type == 'MESH']; from mathutils import Matrix
        for o in ms: m = np.eye(4); m[:3, :3] = R*s; m[:3, 3] = t; o.data.transform(o.matrix_world); o.data.transform(Matrix(m.tolist())); o.parent = None; o.matrix_world = Matrix.Identity(4)
        for o in [o for o in bpy.data.objects if o not in a and o.type != 'MESH']: bpy.data.objects.remove(o)
        bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in ms]; bpy.context.view_layer.objects.active = ms[0]; bpy.ops.object.join(); return ms[0]
