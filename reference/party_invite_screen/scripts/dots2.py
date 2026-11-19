# 2-D autocorrelation of the card dot band -> lattice vectors. python3 -I scripts/dots2.py
import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
A = np.asarray(Image.open('ref_party_invite.webp').convert('RGB')).astype(float)
L = A[..., 2]
acc = None
for (cx, cy) in [(741, 438), (1044, 438), (1347, 438), (741, 611), (1044, 611), (1347, 611), (741, 785), (1044, 785), (1347, 785)]:
    reg = L[cy+92:cy+152, cx+6:cx+140]
    hp = reg - ndi.gaussian_filter(reg, 6); hp -= hp.mean()
    F = np.fft.fft2(hp, s=(128, 256)); ac = np.fft.ifft2(F * np.conj(F)).real
    acc = ac if acc is None else acc + ac
acc = np.fft.fftshift(acc); cy0, cx0 = 64, 128
pk = (acc == ndi.maximum_filter(acc, 5)) & (acc > 0.15 * acc[cy0, cx0])
ys, xs = np.nonzero(pk)
out = sorted([(float(np.hypot(x-cx0, y-cy0)), x-cx0, y-cy0, round(float(acc[y, x]/acc[cy0, cx0]), 2)) for y, x in zip(ys, xs)])[:12]
for o in out: print('lag dx %3d dy %3d  r %.1f  corr %.2f' % (o[1], o[2], o[0], o[3]))
