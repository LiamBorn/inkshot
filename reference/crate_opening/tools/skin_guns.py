# Recolours the default gun pictures (preview/art/guns) with each crate skin's placeholder look (CrateConfig Skin.Look:
# Ivory / Dark colours + materials), the 2-D stand-in for what SkinLook.apply does to the real model in the card's
# ViewportFrame (PLAN D6). Light pixels take the Ivory colour, dark ones the Dark colour, keeping the shading; the
# near-black outlines stay. Usage: python3 tools/skin_guns.py   (writes preview/art/skins/<SkinId>.png)
import os, re
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
GUNS = os.path.join(HERE, "..", "preview", "art", "guns"); OUT = os.path.join(HERE, "..", "preview", "art", "skins")
SKINS = [  # (ItemId, Name, Ivory, Dark, IvoryMaterial, DarkMaterial) from CrateConfig (WIP, 2026-11-11)
 ("InkPistol","Primer Grey","#8D929B","#5D6169","",""),("InkShotgun","Traffic Cone","#FF7A1A","#FFFFFF","",""),
 ("InkBurstRifle","Brick Red","#B5452F","#6E2216","",""),("InkAK","Chalk","#ECEBE4","#A9A79C","",""),
 ("InkAK","Drip Stripes","#1F2430","#C6FF3D","",""),("InkSniper","Checker Tag","#F4F4F4","#111111","",""),
 ("InkPistol","Stencil","#2A2F3A","#FF4FA3","",""),("InkShotgun","Bubble Letters","#FF4FA3","#3DF0FF","","Neon"),
 ("InkRPG","Hazard Tape","#FFD400","#151515","DiamondPlate",""),("InkBurstRifle","Throw-Up","#7B2CFF","#C6FF3D","","Neon"),
 ("InkAK","Wildstyle","#FF4FA3","#3DF0FF","Foil","Neon"),("InkSniper","Masterpiece","#FFD400","#FF3D6E","Foil","Neon"),
 ("InkPistol","River Stone","#8F96A3","#4C525E","Slate",""),("InkShotgun","Bamboo","#8FBF5A","#5D8A32","Wood",""),
 ("InkAK","Rice Paper","#EFE6D2","#B9AB8C","Fabric",""),("InkRPG","Ink Wash","#3A3D48","#191B22","",""),
 ("InkBurstRifle","Cherry Blossom","#2A1B2E","#FFB7D5","","Neon"),("InkSniper","Tide","#0F3A6B","#E8F6FF","",""),
 ("InkPistol","Paper Lantern","#E8322C","#FFCF4A","","Neon"),("InkAK","Tide Pool","#0A5C6B","#BFF7FF","Glass","Neon"),
 ("InkShotgun","Lotus","#FFB3CF","#C2367A","Foil",""),("InkSniper","Golden Carp","#B3121C","#FFCC4D","","Foil"),
 ("InkAK","Koi Pond","#151A33","#FF3B3B","Glass","Neon"),("InkBurstRifle","Dragon Gate","#3D0508","#FFB21F","Foil","Neon"),
]
hexc = lambda h: tuple(int(h[i:i + 2], 16) / 255 for i in (1, 3, 5))
def sstep(a, b, x): t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def boost(c, mat):  # Neon glows a little brighter, Foil a touch of sheen
    if mat == "Neon": return tuple(min(1, v * 1.12 + 0.04) for v in c)
    if mat == "Foil": return tuple(min(1, v * 1.06 + 0.03) for v in c)
    return c
def skin(gun, name, ivory, dark, mi, md):
    im = Image.open(os.path.join(GUNS, gun + ".png")).convert("RGBA"); px = im.load(); W, H = im.size
    I, D = boost(hexc(ivory), mi), boost(hexc(dark), md)
    for y in range(H):
        for x in range(W):
            r, g, b, a = px[x, y]
            if a == 0: continue
            l = (0.299 * r + 0.587 * g + 0.114 * b) / 255
            w = sstep(0.45, 0.7, l)
            si = min(1.08, 0.55 + 0.5 * l / 0.86); sd = min(1.15, 0.35 + 0.65 * l / 0.28)
            c = [(1 - w) * D[k] * sd + w * I[k] * si for k in range(3)]
            o = 1 - sstep(0.07, 0.15, l)                      # outlines stay near-black
            c = [(1 - o) * c[k] + o * (r, g, b)[k] / 255 for k in range(3)]
            px[x, y] = tuple(int(max(0, min(1, v)) * 255 + 0.5) for v in c) + (a,)
    sid = gun + "_" + re.sub(r"[\s\-]", "", name)
    im.save(os.path.join(OUT, sid + ".png")); return sid
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for s in SKINS: print(skin(*s))
