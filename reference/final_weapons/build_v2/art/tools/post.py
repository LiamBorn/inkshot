"""build_v2/art/png/*.png (2x renders of the vectors) -> final/*.png: white tintable silhouettes, the face shadow baked into
the plate, halftones recovered from the flattened Figma exports (dl/*_tex.png, page colour 30). Box notes in card px (the
card's origin = its plate vector's top-left)."""
import json, os
import numpy as np
from PIL import Image, ImageFilter
ROOT=os.path.abspath(os.path.join(os.path.dirname(__file__),'..')); PNG=os.path.join(ROOT,'png'); DL=os.path.join(ROOT,'dl'); FINAL=os.path.join(ROOT,'final')
os.makedirs(FINAL,exist_ok=True)
info=json.load(open(os.path.join(ROOT,'render_info.json')))
def rgba(n):
    i=info[n]; im=Image.open(os.path.join(PNG,n+'.png')).convert('RGBA').crop((0,0,i['W']*2,i['H']*2)); return np.array(im).astype(np.float32)/255
def alpha(n): return rgba(n)[...,3]
def save(a,n,rgb=(1,1,1)):
    h,w=a.shape[:2]
    out=np.zeros((h,w,4),np.float32); out[...,0:3]=rgb; out[...,3]=np.clip(a,0,1)
    Image.fromarray((out*255+0.5).astype(np.uint8),'RGBA').save(os.path.join(FINAL,n+'.png')); return (w,h)
def blur(a,sigma):
    im=Image.fromarray((a*255+.5).astype(np.uint8),'L').filter(ImageFilter.GaussianBlur(sigma)); return np.array(im).astype(np.float32)/255
def shift(a,dx,dy,shape):
    out=np.zeros(shape,np.float32); h,w=a.shape; H,W=shape
    x0,y0=max(0,dx),max(0,dy); x1,y1=min(W,w+dx),min(H,h+dy)
    out[y0:y1,x0:x1]=a[y0-dy:y1-dy,x0-dx:x1-dx]; return out
def crop_bbox(a,thr=4/255):
    ys,xs=np.where(a>thr); return xs.min(),ys.min(),xs.max()+1,ys.max()+1
boxes={}
# ---- rest card
pa=alpha('rest_plate'); fa_full=alpha('rest_face')
x0,y0,x1,y1=crop_bbox(fa_full); fa=fa_full[y0:y1,x0:x1]
boxes['rest_face']=[5,5,(x1-x0)/2,(y1-y0)/2]; save(fa,'rest_face')
# plate with the face's shadow baked (Figma: drop shadow r6 (sigma 3), y +2, black 35 %): grey x tint = the design's darkening
sh=shift(fa,10,10+4,pa.shape); sh=blur(sh,6)
plate=np.zeros((*pa.shape,4),np.float32); g=1-0.35*sh; plate[...,0]=g;plate[...,1]=g;plate[...,2]=g;plate[...,3]=pa
Image.fromarray((plate*255+.5).astype(np.uint8),'RGBA').save(os.path.join(FINAL,'rest_plate.png')); boxes['rest_plate']=[0,0,175,175]
Image.fromarray((rgba('rest_shade')*255+.5).astype(np.uint8),'RGBA').save(os.path.join(FINAL,'rest_shade.png')); boxes['rest_shade']=[5,5,165,165]
# ---- selected card (all in the SVG box of the plate: origin (-4.05, -1.885) in card px, 182 x 182)
edge=alpha('sel_edge'); fill=alpha('sel_plate'); stroke=alpha('sel_stroke')
sp=np.clip(fill*(1-stroke),0,1)   # the real plate: the SVG path is the stroke's centre line (outside stroke), so remove the band
fa_full=alpha('sel_face'); x0,y0,x1,y1=crop_bbox(fa_full); fa=fa_full[y0:y1,x0:x1]
boxes['sel_face']=[5,5,(x1-x0)/2,(y1-y0)/2]; save(fa,'sel_face')
ox=int(round((5+4.05)*2)); oy=int(round((5+1.885)*2))
sh=shift(fa,ox,oy+4,sp.shape); sh=blur(sh,6)
plate=np.zeros((*sp.shape,4),np.float32); g=1-0.35*sh; plate[...,0]=g;plate[...,1]=g;plate[...,2]=g;plate[...,3]=sp
Image.fromarray((plate*255+.5).astype(np.uint8),'RGBA').save(os.path.join(FINAL,'sel_plate.png')); boxes['sel_plate']=[-4.05,-1.885,182,182]
save(edge,'sel_edge'); boxes['sel_edge']=[-4.05,-1.885,182,182]
Image.fromarray((rgba('sel_shade')*255+.5).astype(np.uint8),'RGBA').save(os.path.join(FINAL,'sel_shade.png')); boxes['sel_shade']=[5,5,165,166]
# ---- halftones (flattened on the page colour 30; white at 25 % -> full strength, ImageTransparency 0.75 in Studio)
for n,box in (('rest_tex',[5,5,165,165]),('sel_tex',[5,5,165,166.5])):
    a=np.array(Image.open(os.path.join(DL,n+'.png')).convert('RGB')).astype(np.float32)[...,0]
    t=np.clip((a-30)/225/0.25,0,1); save(t,n); boxes[n]=box
# ---- the rest
Image.fromarray((rgba('lock_shade')*255+.5).astype(np.uint8),'RGBA').save(os.path.join(FINAL,'lock_shade.png')); boxes['lock_shade']=[5,5,165,165]
Image.fromarray((rgba('lock_icon')*255+.5).astype(np.uint8),'RGBA').save(os.path.join(FINAL,'lock_icon.png')); boxes['lock_icon']=[69.7,43,35,40.95]
save(alpha('panel225'),'panel225'); boxes['panel225']=[0,0,225,80]
save(alpha('panel144'),'panel144'); boxes['panel144']=[0,0,144,55]
im=Image.open(os.path.join(DL,'raw_rarity_icon.png')).convert('RGBA'); im.save(os.path.join(FINAL,'rarity_icon.png')); boxes['rarity_icon']=[0,0,18,18]
json.dump(boxes,open(os.path.join(ROOT,'boxes.json'),'w'),indent=1)
print(boxes)
