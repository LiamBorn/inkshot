# Contact sheet of frames: python3 sheet.py <framesDir> <out.jpg> <t1,t2,...> (seconds at 30 fps)
import sys, os
from PIL import Image
src, out, ts = sys.argv[1], sys.argv[2], [float(x) for x in sys.argv[3].split(",")]
ims = [Image.open(os.path.join(src, f"f{int(round(t*30)):05d}.jpg")).resize((960, 540)) for t in ts]
cols = 2; rows = (len(ims) + 1) // 2
sheet = Image.new("RGB", (cols * 960, rows * 540), "black")
for i, im in enumerate(ims): sheet.paste(im, ((i % cols) * 960, (i // cols) * 540))
sheet.save(out, quality=85); print(out)
