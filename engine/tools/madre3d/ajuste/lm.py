import mediapipe as mp,cv2,numpy as np,sys
def f(ruta,sal,conf=.3):
    im=cv2.imread(ruta); h,w=im.shape[:2]
    r=mp.solutions.face_mesh.FaceMesh(static_image_mode=True,refine_landmarks=True,min_detection_confidence=conf).process(im[:,:,::-1])
    if not r.multi_face_landmarks: print('sin cara',ruta); return
    L=np.array([(p.x*w,p.y*h,p.z*w) for p in r.multi_face_landmarks[0].landmark]); np.save(sal+'.npy',L)
    e=2 if w<1200 else 1; o=cv2.resize(im,None,fx=e,fy=e)
    for x,y,z in L: cv2.circle(o,(int(x*e),int(y*e)),2,(0,255,0),-1)
    a=(L.min(0)[:2]*e-60).clip(0).astype(int); b=(L.max(0)[:2]*e+60).astype(int); cv2.imwrite(sal+'.jpg',o[a[1]:b[1],a[0]:b[0]]); print('ok',ruta,L.shape)
for a in sys.argv[1:]: f(*a.split(':'))
