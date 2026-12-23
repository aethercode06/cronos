import torch,cv2,numpy as np,sys,time
from spandrel import ModelLoader
m=ModelLoader(device='cpu').load_from_file('/tmp/sr/x4.pth').model.eval().to(memory_format=torch.channels_last); torch.set_num_threads(2)
a=cv2.imread(sys.argv[1]).astype(np.float32)/255; x0,y0,x1,y1=(int(v) for v in sys.argv[3].split(',')); a=a[y0:y1,x0:x1]; H,W=a.shape[:2]; T,P=192,12
o=np.zeros((H*4,W*4,3),np.float32); t=time.time()
with torch.no_grad():
    for y in range(0,H,T):
        for x in range(0,W,T):
            ya,xa=max(0,y-P),max(0,x-P); yb,xb=min(H,y+T+P),min(W,x+T+P)
            i=torch.from_numpy(a[ya:yb,xa:xb,::-1].copy()).permute(2,0,1)[None].to(memory_format=torch.channels_last)
            r=m(i)[0].permute(1,2,0).numpy()[:,:,::-1]; ye,xe=min(H,y+T),min(W,x+T)
            o[y*4:ye*4,x*4:xe*4]=r[(y-ya)*4:(ye-ya)*4,(x-xa)*4:(xe-xa)*4]; print(y,x,round(time.time()-t),flush=True)
cv2.imwrite(sys.argv[2],(o.clip(0,1)*255).astype(np.uint8))
