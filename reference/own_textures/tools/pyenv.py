# Shared import shim: run tools with `python3 -I` (no cwd / script-dir imports) and add only the user site for PIL / numpy.
import sys
SITE = "/Users/liamsantos/Library/Python/3.9/lib/python/site-packages"
if SITE not in sys.path:
    sys.path.append(SITE)
