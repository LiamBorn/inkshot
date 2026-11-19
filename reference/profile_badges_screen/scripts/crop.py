import sys
sys.path.append("/Users/liamsantos/Library/Python/3.9/lib/python/site-packages")
from PIL import Image
# usage: crop.py src x0 y0 x1 y1 scale out
src,x0,y0,x1,y1,sc,out=sys.argv[1:8]
im=Image.open(src).convert('RGB').crop((int(x0),int(y0),int(x1),int(y1)))
s=float(sc); im=im.resize((int(im.width*s),int(im.height*s)),Image.LANCZOS); im.save(out)
