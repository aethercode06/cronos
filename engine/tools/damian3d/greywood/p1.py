# Paso 1: volumen cerrado del cuerpo, camisa y delantal (tela simulada). Todo en pose T, en metros.
import sys; sys.path.insert(0,'/tmp/dm')
from comun import *
import numpy as np, bmesh
from scipy.spatial import cKDTree
from scipy import ndimage as nd
from skimage.measure import marching_cubes
from mathutils import noise
bpy.ops.wm.open_mainfile(filepath='/tmp/dm/damian_mixamo.blend'); sc=bpy.context.scene
arm=bpy.data.objects['Damian_rig']; arm.data.pose_position='REST'; bpy.context.view_layer.update()
def puntos(o,d=.006):
    me=o.data; me.calc_loop_triangles(); V=np.array([o.matrix_world@v.co for v in me.vertices]); T=np.array([t.vertices[:] for t in me.loop_triangles]); a,b,c=V[T[:,0]],V[T[:,1]],V[T[:,2]]
    P=[V]; ar=np.linalg.norm(np.cross(b-a,c-a),axis=1)/2; n=np.ceil(ar/d**2*2).astype(int); rng=np.random.default_rng(1); i=np.repeat(np.arange(len(T)),n); r=rng.random((len(i),2)); f=r.sum(1)>1; r[f]=1-r[f]
    P.append(a[i]+(b-a)[i]*r[:,:1]+(c-a)[i]*r[:,1:]); return np.vstack(P)
P=np.vstack([puntos(bpy.data.objects[n]) for n in('cuerpo','male_worksuit01')])
h=.0085; lo=np.array([-1.0,-.42,-.08]); hi=np.array([1.0,.36,1.86]); N=np.ceil((hi-lo)/h).astype(int); print('rejilla',N)
G=np.stack(np.meshgrid(*[lo[k]+h*(np.arange(N[k])+.5) for k in range(3)],indexing='ij'),-1).reshape(-1,3)
D=cKDTree(P).query(G,workers=2,distance_upper_bound=.06)[0].reshape(N); R=.017
cas=D<R; lab,_=nd.label(~cas); fuera=lab==lab[0,0,0]; sol=~fuera; sol=nd.distance_transform_edt(sol)*h>R*.92
S=nd.distance_transform_edt(~sol)*h-nd.distance_transform_edt(sol)*h; S=nd.gaussian_filter(S,1.1); np.save('/tmp/dm/S.npy',S.astype(np.float32)); np.save('/tmp/dm/Sg.npy',np.array([*lo,h])); print('volumen',sol.sum()*h**3)
def iso(F,nv,n):
    v,f,_,_=marching_cubes(F,nv); v=lo+h*(v+.5); me=bpy.data.meshes.new(n); me.from_pydata(v.tolist(),[],f[:,::-1].tolist()); me.validate(); o=bpy.data.objects.new(n,me); sc.collection.objects.link(o)
    for p in me.polygons: p.use_smooth=True
    return o
def aplicar(o):
    dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); o.modifiers.clear(); o.data=me; [setattr(p,'use_smooth',True) for p in me.polygons]
sol_o=iso(S,-.002,'solido'); m=sol_o.modifiers.new('d','DECIMATE'); m.ratio=.25; aplicar(sol_o)
c=sol_o.data; c.calc_loop_triangles(); print('solido',len(c.vertices), 'normal z media cabeza', sum(p.normal.z for p in c.polygons if p.center.z>1.8)/max(1,sum(1 for p in c.polygons if p.center.z>1.8)))
# camisa: superficie a 1,2 cm del cuerpo, cortada en cuello, faldón y mangas remangadas
cam=iso(S,.011,'camisa'); bm=bmesh.new(); bm.from_mesh(cam.data)
def cuello(p): return 1.665+ .9*max(0,p.y+.02)*.35 - (.055*max(0,1-abs(p.x)/.055) if p.y<-.02 else 0)
bmesh.ops.delete(bm,geom=[v for v in bm.verts if v.co.z<1.0 or abs(v.co.x)>.575 or (v.co.z>cuello(v.co) and abs(v.co.x)<.12)or(v.co.z>1.8)],context='VERTS')
# solo la pieza grande
vis=set(); mejor=[]
for v in bm.verts:
    if v in vis: continue
    p=[v]; isla=[]; vis.add(v)
    while p:
        q=p.pop(); isla.append(q)
        for e in q.link_edges:
            w=e.other_vert(q)
            if w not in vis: vis.add(w); p.append(w)
    if len(isla)>len(mejor): mejor=isla
s=set(mejor); bmesh.ops.delete(bm,geom=[v for v in bm.verts if v not in s],context='VERTS'); bm.to_mesh(cam.data); bm.free()
m=cam.modifiers.new('r','REMESH') if False else cam.modifiers.new('d','DECIMATE'); m.ratio=min(1,26000/len(cam.data.polygons)); aplicar(cam); print('camisa',len(cam.data.vertices),len(cam.data.polygons))
def choque(o,g=.004):
    if not o.collision or not any(m.type=='COLLISION' for m in o.modifiers): o.modifiers.new('k','COLLISION')
    o.collision.thickness_outer=g; o.collision.thickness_inner=.05; o.collision.cloth_friction=20; o.collision.use_culling=False
def simula(o,pin,cuadros,grow=-.05,ten=12,flex=.5,grav=1.0,masa=.3,auto=True):
    g=o.vertex_groups.new(name='pin'); 
    for v in o.data.vertices:
        w=pin(v.co)
        if w>0: g.add([v.index],w,'REPLACE')
    cl=o.modifiers.new('cl','CLOTH'); s=cl.settings; s.quality=6; s.mass=masa; s.tension_stiffness=ten; s.compression_stiffness=ten*.6; s.shear_stiffness=ten*.4; s.bending_stiffness=flex; s.air_damping=3; s.vertex_group_mass='pin'; s.shrink_min=grow; s.effector_weights.gravity=grav
    q=cl.collision_settings; q.distance_min=.004; q.use_self_collision=auto; q.self_distance_min=.004; q.collision_quality=3; cl.point_cache.frame_end=cuadros
    for i in range(1,cuadros+1): sc.frame_set(i)
    aplicar(o); sc.frame_set(1); print('sim',o.name,len(o.data.vertices),flush=True)
choque(sol_o)
def pcam(p):
    if p.z>cuello(p)-.02 and abs(p.x)<.13: return .95
    if abs(p.x)>.56: return .9
    return .35 if p.z<1.03 else 0
simula(cam,pcam,38,-.085,14,.35,.9)
m=cam.modifiers.new('s','SMOOTH'); m.factor=.4; m.iterations=2; aplicar(cam)
bpy.ops.wm.save_as_mainfile(filepath='/tmp/dm/p1.blend')
for o in list(bpy.data.objects):
    if o.type in('LIGHT','CAMERA'): bpy.data.objects.remove(o)
    elif o.name in('solido','saco','cuerda'): o.hide_render=True
m=bpy.data.materials.new('x'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.12,.13,.15,1); b.inputs['Roughness'].default_value=.85; cam.data.materials.clear(); cam.data.materials.append(m)
escena((900,900),16); luz((-1.5,-3,2.6),(0,0,1.3),150,1.2); luz((2,2,2.3),(0,0,1),80,1)
foto('/tmp/dm/c1.png',(-.7,-2.6,1.6),(0,0,1.36),50); foto('/tmp/dm/c2.png',(1.0,2.4,1.6),(0,0,1.36),50)
