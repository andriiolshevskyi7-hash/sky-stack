# Draft of assets/style/far_range.png (the far ranges in sky.gdshader) from
# the painted mountains' own views; to be replaced by a painted panorama.
# /usr/local/bin/python3 tools/make_far_range_draft.py (needs PIL, numpy)
# a draft far range strip from the mountains' own views: 4096 x 320, 60 deg
# across (wraps), 0..8.6 deg up; two rows, the back one paler
import numpy as np, random
from PIL import Image
V='/home/user/sky-stack/assets/painted_mountains/src/views/'
W,H=4096,288  # 4.5 deg up
PXDEG=W/60.0
random.seed(7)
def cut(name):
    im=np.asarray(Image.open(V+name+'.jpg').convert('RGB')).astype(np.float32)/255
    mn=im.min(-1)
    a=np.clip((0.93-mn)/0.08,0,1)
    # (the white the edge was painted over taken back out: no dark rim)
    im=np.clip((im-(1-a[...,None]))/np.maximum(a[...,None],1e-3),0,1)
    a=np.clip((a-0.15)/0.85,0,1)
    ys,xs=np.where(a>0.5)
    y0,y1,x0,x1=ys.min(),ys.max(),xs.min(),xs.max()
    # (the foot: the bottom tenth dropped, below the horizon)
    y1=int(y0+(y1-y0)*0.9)
    rgba=np.dstack([im,a])[y0:y1,x0:x1]
    return rgba
names=[f'{m}_{s}' for m in ['m02','m03','m08','m04','m07','m08','m02','m03'] for s in ['front','left','right','back']]
names=list(dict.fromkeys(names))
canvas=np.zeros((H,W,4),np.float32)
def paste(rgba,cx,h_deg,haze,col):
    h=min(H,int(h_deg*H/4.5))
    sh=h/rgba.shape[0]
    w=int(rgba.shape[1]*sh*random.uniform(0.85,1.25))
    im=Image.fromarray((rgba*255).astype(np.uint8),'RGBA').resize((w,h),Image.LANCZOS)
    p=np.asarray(im).astype(np.float32)/255
    if random.random()<0.5: p=p[:,::-1]
    rgb=p[...,:3]
    g=rgb.mean(-1,keepdims=True)
    rgb=g+(rgb-g)*0.8
    rgb=rgb*(1-haze)+np.array(col)*haze
    a=p[...,3:4]
    y0=H-h
    for k in range(w):
        x=(cx-w//2+k)%W
        cs=canvas[y0:H,x]
        canvas[y0:H,x,:3]=cs[:,:3]*(1-a[:,k])+rgb[:,k]*a[:,k]
        canvas[y0:H,x,3]=np.maximum(cs[:,3],a[:,k,0])
    return w
# back row: big, pale
x=0
while x<W:
    n=random.choice(names); r=cut(n)
    w=paste(r,x,random.uniform(2.8,4.4),0.42,(0.72,0.80,0.90))
    x+=int(random.uniform(0.4,0.65)*w)
# front row: lower, a little clearer
x=int(PXDEG*2)
while x<W:
    n=random.choice(names); r=cut(n)
    w=paste(r,x,random.uniform(1.5,2.6),0.25,(0.62,0.72,0.84))
    x+=int(random.uniform(0.7,1.3)*w)
out=(np.clip(canvas,0,1)*255).astype(np.uint8)
Image.fromarray(out,'RGBA').save('/home/user/sky-stack/assets/style/far_range.png')
prev=Image.new('RGB',(W,H),(150,190,225)); prev.paste(Image.fromarray(out,'RGBA'),(0,0),Image.fromarray(out,'RGBA'))
prev.resize((2048,144)).save('/tmp/far_range_prev.png')
