import sys, json, numpy as np
from PIL import Image, ImageEnhance
def coeffs(dst, src):
    A=[];B=[]
    for (x,y),(X,Y) in zip(dst,src):
        A.append([x,y,1,0,0,0,-X*x,-X*y]); B.append(X)
        A.append([0,0,0,x,y,1,-Y*x,-Y*y]); B.append(Y)
    return np.linalg.solve(np.array(A,float),np.array(B,float)).tolist()
def rectify(src, quad, W, H, bright=1.0, contrast=1.0):
    im=Image.open(src).convert('RGB')
    c=coeffs([(0,0),(W,0),(W,H),(0,H)], quad)
    out=im.transform((W,H),Image.PERSPECTIVE,c,Image.BICUBIC)
    if bright!=1: out=ImageEnhance.Brightness(out).enhance(bright)
    if contrast!=1: out=ImageEnhance.Contrast(out).enhance(contrast)
    return out
if __name__=='__main__':
    src,out=sys.argv[1],sys.argv[2]; quad=json.loads(sys.argv[3]); W,H=int(sys.argv[4]),int(sys.argv[5])
    b=float(sys.argv[6]) if len(sys.argv)>6 else 1
    rectify(src,quad,W,H,b).save(out)
