import sys
sys.path.append('/Users/liamsantos/Library/Python/3.9/lib/python/site-packages')
from PIL import Image
import numpy as np
a = Image.open(sys.argv[1]).convert('RGB'); b = Image.open(sys.argv[2]).convert('RGB')
x0, y0, x1, y1, k = map(float, sys.argv[4:9])
ca = a.crop((int(x0), int(y0), int(x1), int(y1))); cb = b.crop((int(x0), int(y0), int(x1), int(y1)))
w, h = int(ca.width * k), int(ca.height * k)
out = Image.new('RGB', (w, h * 2 + 6), (255, 0, 255)); out.paste(ca.resize((w, h), Image.LANCZOS), (0, 0)); out.paste(cb.resize((w, h), Image.LANCZOS), (0, h + 6)); out.save(sys.argv[3])
print(sys.argv[3], 'mean diff', round(np.abs(np.asarray(ca).astype(int) - np.asarray(cb).astype(int)).mean(), 2))
