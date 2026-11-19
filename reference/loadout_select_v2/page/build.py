# Builds the LoadoutSelect v2 plan page (published as an Artifact, the videos and stills as separate files):
#   page/index.html = page/template.html with PLAN.md §1-§10 converted (tools/md2html.py), tables wrapped to scroll.
# Run from the plan folder: python3 page/build.py
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
plan = subprocess.run([sys.executable, os.path.join(ROOT, "tools/md2html.py"), os.path.join(ROOT, "PLAN.md"), "## 1. Summary", "## 11. Videos"],
                      capture_output=True, text=True, check=True).stdout
plan = re.sub(r"<table>", '<div class="tw"><table>', plan)
plan = re.sub(r"</table>", "</table></div>", plan)
page = open(os.path.join(HERE, "template.html"), encoding="utf-8").read().replace("<!--PLAN-->", plan)
open(os.path.join(HERE, "index.html"), "w", encoding="utf-8").write(page)
print("index.html", len(page), "bytes")
