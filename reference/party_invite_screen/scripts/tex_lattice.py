# Lattice vectors of downloaded dot textures (alpha or luminance). python3 -I scripts/tex_lattice.py <files...>
import sys; sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
for f in sys.argv[1:]:
    im = Image.open(f).convert('RGBA'); a = np.asarray(im).astype(float)
    sig = a[..., 3] if a[..., 3].std() > 5 else a[..., :3].mean(2)
    H, W = sig.shape
    reg = sig[H//2-min(100,H//4):H//2+min(100,H//4), W//2-min(150,W//4):W//2+min(150,W//4)]
    hp = reg - reg.mean()
    F = np.fft.fft2(hp); ac = np.fft.fftshift(np.fft.ifft2(F*np.conj(F)).real)
    cy0, cx0 = ac.shape[0]//2, ac.shape[1]//2
    pk = (ac == ndi.maximum_filter(ac, 5)) & (ac > 0.3*ac[cy0, cx0])
    ys, xs = np.nonzero(pk)
    out = sorted([(float(np.hypot(x-cx0, y-cy0)), x-cx0, y-cy0) for y, x in zip(ys, xs) if (x, y) != (cx0, cy0)])[:6]
    lab, n = ndi.label(sig > sig.max()*0.5)
    sz = np.median(ndi.sum(np.ones_like(sig), lab, range(1, min(n, 300)+1))) if n else 0
    print(f.split('/')[-2], im.size, 'nearest lags', [(o[1], o[2]) for o in out], 'dot area', sz, 'n', n)
