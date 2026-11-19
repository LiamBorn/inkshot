#!/bin/zsh
# tools/checksheet.sh <scene> <t1,t2,...>  -> media/check/sheet_<scene>.jpg (2 columns)
set -e
cd "$(dirname "$0")/.."
rm -f media/check/$1_*.jpg(N)
node tools/record.mjs frames "$1" "$2" media/check | tail -1
python3 - "$1" <<'PY'
import sys, glob
from PIL import Image
fs = sorted(glob.glob(f"media/check/{sys.argv[1]}_*.jpg"), key=lambda f: float(f.rsplit('_',1)[1][:-4]))
ims = [Image.open(f).resize((640, 360)) for f in fs]
sheet = Image.new('RGB', (1280, 360 * ((len(ims) + 1) // 2)))
for i, im in enumerate(ims): sheet.paste(im, ((i % 2) * 640, (i // 2) * 360))
sheet.save(f"media/check/sheet_{sys.argv[1]}.jpg", quality=85)
PY
