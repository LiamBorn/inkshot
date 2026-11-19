from PIL import Image, ImageDraw
def lerp(a,b,t): return tuple(round(a[i]+(b[i]-a[i])*t) for i in range(3))
def clamp(x): return max(0.0,min(1.0,x))
HP_HIGH=(96,226,118); HP_MID=(255,206,64); HP_LOW=(238,42,70); WHITE=(255,255,255)
def old(f):
    if f>0.5: return lerp(HP_MID,HP_HIGH,clamp((f-0.5)/0.5))
    return lerp(HP_LOW,HP_MID,clamp((f-0.25)/0.25))
STOPS=[(0.0,(226,40,66)),(0.2,(244,78,52)),(0.4,(255,150,44)),(0.6,(250,214,64)),(1.0,(96,226,118))]
def new(f):
    f=clamp(f)
    for (a,ca),(b,cb) in zip(STOPS,STOPS[1:]):
        if f<=b: return lerp(ca,cb,(f-a)/(b-a))
    return STOPS[-1][1]
W,H=1100,520
im=Image.new("RGB",(W,H),(40,40,48)); d=ImageDraw.Draw(im)
fr=[1.0,0.85,0.7,0.55,0.45,0.35,0.28,0.2,0.12,0.05]
d.text((20,8),"old (left)  -  new (right); low <=30%: old pulses to white 25-50%, new 0-20%",fill=(230,230,230))
for i,f in enumerate(fr):
    y=30+i*48
    for col,(fn,pulse) in enumerate([(old,(0.25,0.5)),(new,(0.0,0.2))]):
        x0=20+col*540
        c=fn(f)
        d.rounded_rectangle([x0,y,x0+500,y+34],radius=17,fill=(20,16,30))
        d.rounded_rectangle([x0,y,x0+int(500*f),y+34],radius=17,fill=c)
        if f<=0.3:
            cp=lerp(c,WHITE,pulse[1])
            d.rounded_rectangle([x0+int(500*f)+8,y+6,x0+int(500*f)+60,y+28],radius=11,fill=cp)
        d.text((x0+440,y+10),f"{int(f*100)}%",fill=(255,255,255))
im.save("ramp_preview.png")
