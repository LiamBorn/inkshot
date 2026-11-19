# The phone lobby behind WEAPONS: the phone capture (1920 x 886) with its HUD painted out, blurred.  python3 -I tools/lobby_bg_phone.py
import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
sys.path.insert(0, '../weapon_loadout_screen/scripts')
import numpy as np
from PIL import Image, ImageFilter
import img
A = np.asarray(Image.open('preview/art/lobby/lobby_polished_phone.jpg').convert('RGB')).astype(float)
M = np.zeros(A.shape[:2], bool)
for x0, y0, x1, y1 in [(125, 20, 465, 135), (1385, 50, 1670, 130), (1705, 115, 1780, 192), (836, 232, 1086, 300), (795, 500, 1275, 665), (125, 635, 385, 805), (555, 640, 1375, 815), (1620, 505, 1855, 735)]:
    M[y0:y1, x0:x1] = True
F = img.inpaint(A, M, it=200, k=4)
Image.fromarray(np.clip(F, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(9)).save('preview/art/lobby/lobby_blur_phone.jpg', quality=90)
