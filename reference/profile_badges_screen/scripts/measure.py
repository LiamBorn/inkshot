import sys
import sys
sys.path.append("/Users/liamsantos/Library/Python/3.9/lib/python/site-packages")
from PIL import Image
import numpy as np
a=np.asarray(Image.open(sys.argv[1]).convert('RGB')).astype(int)
b=np.asarray(Image.open(sys.argv[2]).convert('RGB')).astype(int)
lum=lambda x:(x[...,0]*0.299+x[...,1]*0.587+x[...,2]*0.114)
for name,im in (('ref1',a),('ref2',b)):
    L=lum(im)
    # scrollbar column profile x 1405..1430
    print(name,'cols 1400..1432 mean lum over y 170..1200:',[int(L[170:1200,x].mean()) for x in range(1400,1432,2)])
    # thumb: column 1418 profile
    col=L[161:1213,1417:1421].mean(axis=1)
    print(name,'col1418 per 20px:',[int(col[i:i+20].mean()) for i in range(0,len(col),20)])
