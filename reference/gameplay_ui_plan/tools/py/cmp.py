import sys
from PIL import Image, ImageChops, ImageStat
a = Image.open(sys.argv[1]).convert('RGB').resize((1920,1080))
b = Image.open(sys.argv[2]).convert('RGB').resize((1920,1080))
out = sys.argv[3]
d = ImageChops.difference(a, b)
print('mean diff', round(sum(ImageStat.Stat(d).mean)/3, 2))
regions = {'health':(20,925,380,1050),'weapon':(1350,820,1880,1060),'kill':(25,760,340,915),'timer':(820,0,1100,140),'pointsL':(600,8,835,170),'pointsR':(1085,8,1320,170),'tag':(1600,85,1860,175),'announce':(840,195,1080,350),'xp':(820,800,1100,890),'abil':(765,895,1150,1060),'xhair':(760,460,1160,620)}
for k,r in regions.items():
    print(k, round(sum(ImageStat.Stat(d.crop(r)).mean)/3,2))
# side by side crops of key areas
crops = [(20,925,380,1050),(1350,820,1880,1060),(25,760,340,915),(820,0,1320,175),(1600,85,1860,175),(840,195,1080,350),(820,800,1100,890),(765,895,1150,1060)]
rows=[]
for r in crops:
    w=r[2]-r[0]; h=r[3]-r[1]
    im=Image.new('RGB',(w*2+10,h),(255,0,255)); im.paste(a.crop(r),(0,0)); im.paste(b.crop(r),(w+10,0)); rows.append(im)
W=max(i.width for i in rows); H=sum(i.height+8 for i in rows)
s=Image.new('RGB',(W,H),(30,30,30)); y=0
for i in rows: s.paste(i,(0,y)); y+=i.height+8
s.save(out, quality=90); print(out, W, H)
