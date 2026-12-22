import cv2,numpy as np
im=cv2.imread('/mnt/user-data/uploads/16503680-image.jpg'); c=(388,350); S=1536
M=cv2.getRotationMatrix2D(c,-28,3.0); M[:,2]+=np.array([S/2,S/2+40])-np.array(c); cv2.imwrite('cara_ref.png',cv2.warpAffine(im,M,(S,S),flags=cv2.INTER_LANCZOS4)); np.save('M_ref.npy',M)
