"""Чіткість: Real-ESRGAN x4 (малюнки) + дрібні тріщини зі шматочків того самого малюнка."""
import torch,torch.nn as nn,torch.nn.functional as F,cv2,numpy as np
class RDB(nn.Module):
    def __init__(s,n=64,g=32):
        super().__init__()
        for i in range(5):setattr(s,f'conv{i+1}',nn.Conv2d(n+i*g,g if i<4 else n,3,1,1))
    def forward(s,x):
        L=[x]
        for i in range(4):L.append(F.leaky_relu(getattr(s,f'conv{i+1}')(torch.cat(L,1)),.2))
        return s.conv5(torch.cat(L,1))*.2+x
class RRDB(nn.Module):
    def __init__(s):super().__init__();s.rdb1=RDB();s.rdb2=RDB();s.rdb3=RDB()
    def forward(s,x):return s.rdb3(s.rdb2(s.rdb1(x)))*.2+x
class Net(nn.Module):
    def __init__(s,b):
        super().__init__();s.conv_first=nn.Conv2d(3,64,3,1,1);s.body=nn.Sequential(*[RRDB() for _ in range(b)])
        for n in('conv_body','conv_up1','conv_up2','conv_hr'):setattr(s,n,nn.Conv2d(64,64,3,1,1))
        s.conv_last=nn.Conv2d(64,3,3,1,1)
    def forward(s,x):
        a=lambda t:F.leaky_relu(t,.2);f=s.conv_first(x);f=f+s.conv_body(s.body(f));f=a(s.conv_up1(F.interpolate(f,scale_factor=2)));f=a(s.conv_up2(F.interpolate(f,scale_factor=2)));return s.conv_last(a(s.conv_hr(f)))
def load_net(p,b=6):
    n=Net(b);n.load_state_dict(torch.load(p,map_location='cpu',weights_only=True)['params_ema']);return n.eval()
@torch.inference_mode()
def upscale(net,im,T=256,P=16):
    h,w=im.shape[:2];x=torch.from_numpy(cv2.copyMakeBorder(im,P,P+T,P,P+T,cv2.BORDER_REFLECT)[:,:,::-1].copy()).permute(2,0,1)[None].float()/255;o=np.zeros((h*4,w*4,3),'u1')
    for y in range(0,h,T):
        for c in range(0,w,T):
            q=x[:,:,y:y+T+2*P,c:c+T+2*P]
            r=net(q)[0].clamp(0,1).permute(1,2,0).numpy()[P*4:(P+T)*4,P*4:(P+T)*4,::-1]*255;hh,ww=min(T,h-y)*4,min(T,w-c)*4;o[y*4:y*4+hh,c*4:c*4+ww]=r[:hh,:ww].round().astype('u1')
    return o
def mats(im):                                   # soft material masks from a quarter size copy
    s=cv2.resize(im,None,fx=.25,fy=.25,interpolation=cv2.INTER_AREA);h=cv2.cvtColor(s,cv2.COLOR_BGR2HSV).astype('f');H,S,V=h[...,0],h[...,1]/255,h[...,2]/255
    f=s.astype('f')/255;snow=((V>.80)&(S<.24))|((V>.62)&(H>98)&(H<116)&(S<.48));gr=(H>26)&(H<62)&(S>.33)&(f[...,1]>=f[...,2]*.97)&~snow
    g=lambda m:cv2.GaussianBlur(m.astype('f'),(0,0),1.6);a,b=g(snow),g(gr);return np.stack([np.clip(1-a-b,0,1),a,b],-1)
def stamps(im,M,k,R,n=700,P=176):               # small, rescaled pieces of the same painting, high-passed
    sc=.36;s=cv2.resize(im,None,fx=sc,fy=sc,interpolation=cv2.INTER_AREA);L=cv2.cvtColor(s,cv2.COLOR_BGR2GRAY).astype('f')/255;L=L-cv2.GaussianBlur(L,(0,0),17);m=cv2.resize(M[...,k],(L.shape[1],L.shape[0]));mm=cv2.boxFilter(m,-1,(P,P));ys,xs=np.where(mm>np.quantile(mm[P:-P,P:-P],.97)*.93);ok=(ys>P//2)&(ys<L.shape[0]-P//2)&(xs>P//2)&(xs<L.shape[1]-P//2);ys,xs=ys[ok],xs[ok]
    if not len(ys) or m.max()<.5:return [np.zeros((P,P),'f')]
    i=R.integers(0,len(ys),n)
    return [np.clip(L[y-P//2:y+P//2,x-P//2:x+P//2]*(m[y-P//2:y+P//2,x-P//2:x+P//2]>.5),-.2,.2) for y,x in zip(ys[i],xs[i])]
def detail(im,seed,K=(1.0,.28,.6)):
    h,w=im.shape[:2];R=np.random.default_rng(seed);M=mats(im);Ms=M;P=176;st=112;tot=np.zeros((h,w),'f');yy_,xx_=np.mgrid[0:P,0:P].astype('f')
    # one stamp per cell of a jittered voronoi pattern, thin feather: no double exposure
    gy,gx=h//st+3,w//st+3;py=(np.arange(gy)[:,None]-1)*st+R.uniform(0,st*.6,(gy,gx));px=(np.arange(gx)[None]-1)*st+R.uniform(0,st*.6,(gy,gx))
    for k in range(3):
        S=stamps(im,Ms,k,R);A=np.zeros((h+2*P,w+2*P),'f');W=np.full((h+2*P,w+2*P),1e-4,'f')
        for i in range(1,gy-1):
            for j in range(1,gx-1):
                y0,x0=int(py[i,j])-P//2,int(px[i,j])-P//2
                if y0+P<=-P or x0+P<=-P or y0>=h or x0>=w:continue
                Y,X=yy_+y0,xx_+x0;d0=np.hypot(Y-py[i,j],X-px[i,j]);d1=np.full((P,P),1e9,'f')
                for a in(-1,0,1):
                    for b in(-1,0,1):
                        if a or b:d1=np.minimum(d1,np.hypot(Y-py[i+a,j+b],X-px[i+a,j+b]))
                m=np.clip((d1-d0)/14+.5,0,1)*np.clip((P/2-np.maximum(abs(yy_-P/2),abs(xx_-P/2)))/10,0,1);A[y0+P:y0+2*P,x0+P:x0+2*P]+=S[int(R.integers(len(S)))]*m;W[y0+P:y0+2*P,x0+P:x0+2*P]+=m
        D=(A/np.maximum(W,.35))[P:P+h,P:P+w];D=np.where(D>0,D*.45,D);tot+=K[k]*D*cv2.resize(M[...,k],(w,h))
    o=im.astype('f')/255;return (np.clip(o*(1+1.35*tot[...,None])+.08*tot[...,None],0,1)*255).round().astype('u1')
