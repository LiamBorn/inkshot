import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image, ImageDraw, ImageFont
F = '/Users/liamsantos/Roblox Splatoon/reference/tasks_plan/kit/fonts/LuckiestGuy-Regular.ttf'
ref = Image.open('ref_party_invite.webp').convert('RGB')
names = [('Dar', 822, 463), ('Amr', 1124, 463), ('M4lakuu', 1428, 463), ('Potato', 822, 636), ('WoaBroHello', 1124, 637), ('Hazu', 1428, 637),
         ('Rodin', 822, 810), ('Toff', 1124, 810), ('Maciek_84', 1428, 810), ('Buildermen', 822, 983), ('Petcch', 1125, 983), ('Encryptal', 1428, 983),
         ('Duck', 822, 1157), ('Kali', 1124, 1157), ('Canard', 1428, 1157), ('night', 463, 462)]
f = ImageFont.truetype(F, 26)
S = Image.new('RGB', (900, 40 * len(names)), (5, 8, 30)); d = ImageDraw.Draw(S)
for i, (n, x, y) in enumerate(names):
    S.paste(ref.crop((x - 4, y - 6, x + 200, y + 28)), (0, 40 * i))
    d.text((230, 40 * i + 2), n, font=f, fill=(255, 255, 255)); d.text((520, 40 * i + 2), n.upper(), font=f, fill=(255, 255, 255))
S.save('work/namecheck.png')
