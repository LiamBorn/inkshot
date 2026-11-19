import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image, ImageDraw, ImageFont
F='/Users/liamsantos/Roblox Splatoon/reference/tasks_plan/kit/fonts/LuckiestGuy-Regular.ttf'
f=ImageFont.truetype(F,40)
words=['Night','NIGHT','night','Buildermen','BUILDERMEN','M4lakuu','Maciek_84','WoaBroHello','Petcch','Encryptal','Canard','Kali','Rodin','Duck','Toff','Hazu']
im=Image.new('RGB',(900,60*len(words)//2+20),(10,12,30)); d=ImageDraw.Draw(im)
for i,w in enumerate(words):
    d.text((10+450*(i%2),10+60*(i//2)),w,font=f,fill=(255,255,255))
im.save('work/fonttest.png')
