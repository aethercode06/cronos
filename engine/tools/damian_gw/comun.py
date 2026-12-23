"""Damian: cosas que usan varios pasos. Imagen: 628 px por metro (en la ampliada ×4, 2512), suelo en y=1300, centro en x=385."""
import bpy, math, numpy as np
from mathutils import Vector, Matrix
PX, CX, SUELO = 628., 385., 1300.
def rig_(): return next(o for o in bpy.data.objects if o.type == 'ARMATURE')
def apunta(rig, hueso, d):
    """gira el hueso para que apunte hacia d (en el mundo) con el giro más corto"""
    pb = rig.pose.bones['mixamorig:'+hueso]; bpy.context.view_layer.update(); a = (pb.tail-pb.head).normalized(); q = a.rotation_difference(Vector(d).normalized()); M = pb.matrix.copy(); t = M.to_translation(); pb.matrix = Matrix.Translation(t)@q.to_matrix().to_4x4()@Matrix.Translation(-t)@M; bpy.context.view_layer.update()
def pose_imagen(rig):
    """de la postura de «A» a la de referencia.jpg"""
    for pb in rig.pose.bones: pb.matrix_basis.identity()
    for s, x in (('Left', 1), ('Right', -1)):
        apunta(rig, s+'Shoulder', (x*.97, .02, -.16)); apunta(rig, s+'Arm', (x*.30, .02, -.95)); apunta(rig, s+'ForeArm', (x*.09, -.20, -.97)); apunta(rig, s+'Hand', (x*.02, -.20, -.98))
    dedos(rig)
def dedos(rig, k=1.):
    """dedos relajados: se cierran un poco hacia la palma"""
    for s in ('Left', 'Right'):
        h = rig.pose.bones['mixamorig:'+s+'Hand']; f = lambda n: rig.pose.bones['mixamorig:'+s+'Hand'+n]; bpy.context.view_layer.update(); a, b = f('Index1').head, f('Pinky1').head; eje = (b-a).normalized(); ad = (f('Middle1').tail-f('Middle1').head).normalized(); palma = eje.cross(ad); pul = f('Thumb2').head-h.head; sg = 1 if palma.dot(pul-ad*pul.dot(ad)) > 0 else -1
        for i, d in enumerate(('Index', 'Middle', 'Ring', 'Pinky')):
            for j, g in ((1, 22+5*i), (2, 28+4*i), (3, 16)):
                pb = f(d+str(j)); bpy.context.view_layer.update(); t = pb.head.copy(); pb.matrix = Matrix.Translation(t)@Matrix.Rotation(math.radians(g*k)*sg, 4, eje)@Matrix.Translation(-t)@pb.matrix
        bpy.context.view_layer.update()
def descansa(rig):
    for pb in rig.pose.bones: pb.matrix_basis.identity()
    bpy.context.view_layer.update()
def puestos(ob):
    """vértices ya movidos por el esqueleto"""
    dg = bpy.context.evaluated_depsgraph_get(); ev = ob.evaluated_get(dg); m = ev.to_mesh(); n = len(m.vertices); a = np.empty(n*3, np.float32); m.vertices.foreach_get('co', a); ev.to_mesh_clear(); return a.reshape(-1, 3)
def a_imagen(P): return np.stack([CX+P[..., 0]*PX, SUELO-P[..., 2]*PX], -1)
