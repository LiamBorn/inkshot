from PIL import Image, ImageDraw
import glob, os, sys
fs = sorted(glob.glob('f/*.jpg'))
W,H = Image.open(fs[0]).size
def strip(t0, t1, out, cols=4, box=(0.26,0.14,0.74,0.56), step=1):
    sel = [i for i,f in enumerate(fs) if t0-1e-6 <= float(os.path.basename(f)[6:12]) <= t1+1e-6][::step]
    b = (int(W*box[0]), int(H*box[1]), int(W*box[2]), int(H*box[3]))
    ims = [Image.open(fs[i]).crop(b) for i in sel]
    cw, ch = ims[0].size
    rows = (len(ims)+cols-1)//cols
    sheet = Image.new('RGB', (cw*cols, ch*rows), (30,30,30))
    d = ImageDraw.Draw(sheet)
    for k,(i,img) in enumerate(zip(sel,ims)):
        x=(k%cols)*cw; y=(k//cols)*ch
        sheet.paste(img,(x,y)); d.rectangle([x,y,x+60,y+16], fill=(0,0,0)); d.text((x+4,y+3), os.path.basename(fs[i])[6:12], fill=(255,255,0))
    sheet.save(out, quality=88); print(out, sheet.size, len(sel))
if __name__ == '__main__':
    a = sys.argv
    strip(float(a[1]), float(a[2]), a[3], int(a[4]) if len(a)>4 else 4, tuple(map(float,a[5].split(','))) if len(a)>5 else (0.26,0.14,0.74,0.56), int(a[6]) if len(a)>6 else 1)
