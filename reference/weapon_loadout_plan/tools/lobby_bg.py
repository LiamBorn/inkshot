# The lobby behind the WEAPONS screen: the lobby capture with its HUD painted out, then blurred + dimmed as Roblox's
# BlurEffect (Size 12) + the screen's scrim would show it.   python3 -I tools/lobby_bg.py
import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
sys.path.insert(0, '../weapon_loadout_screen/scripts')
import numpy as np
from PIL import Image, ImageFilter
import img
def clean(src, out, boxes, blur):
    A = np.asarray(Image.open(src).convert('RGB')).astype(float)
    M = np.zeros(A.shape[:2], bool)
    for x0, y0, x1, y1 in boxes: M[y0:y1, x0:x1] = True
    F = img.inpaint(A, M, it=200, k=4)
    im = Image.fromarray(np.clip(F, 0, 255).astype(np.uint8))
    im.filter(ImageFilter.GaussianBlur(blur)).save(out, quality=90)
    im.save(out.replace('_blur', '_sharp'), quality=90)
# 1920 x 1080 capture: top-left Roblox buttons, server status + settings + player list, name tag, coins, gems, bottom menu, SPAWN
clean('preview/art/lobby/lobby_polished.jpg', 'preview/art/lobby/lobby_blur.jpg',
      [(0, 0, 160, 66), (1340, 18, 1900, 335), (836, 326, 1084, 396), (0, 930, 240, 1060), (620, 925, 1300, 1070), (815, 805, 1215, 940), (1085, 840, 1210, 905)], 9)
