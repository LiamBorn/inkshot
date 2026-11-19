"""Fill planner.js with a screen's params.json -> planner_run.js (the code to paste into use_figma).

usage: python3 fill_planner.py params.json [-o planner_run.js] [--mode tree|sheet|plan] [--sheet ID]
                               [--from N] [--to M] [--store]
The planner's long header comment is dropped (it only costs tokens in the tool call). Overrides on the command
line win over params.json, so one params.json serves every pass:
  tree   read-only outline of the planned parts (check names / buttons / blend flags before exporting)
  sheet  build the TEMP page + sprite sheet (default), returns rects + the first chunk (--from/--to)
  plan   read-only, needs --sheet: re-read the sheet and return another chunk; --store keeps the full plan text in a
         hidden frame name on the TEMP page (read back in slices; verify with plan_hash.py)."""
import argparse, json, os, sys

here = os.path.dirname(os.path.abspath(__file__))
ap = argparse.ArgumentParser()
ap.add_argument("params")
ap.add_argument("-o", "--out", default="planner_run.js")
ap.add_argument("--mode", choices=["tree", "sheet", "plan"])
ap.add_argument("--sheet")
ap.add_argument("--from", dest="lo", type=int)
ap.add_argument("--to", dest="hi", type=int)
ap.add_argument("--store", action="store_true")
a = ap.parse_args()

p = json.load(open(a.params))
if a.mode and a.mode != "sheet":
    p["mode"] = a.mode
elif a.mode == "sheet":
    p.pop("mode", None)
if a.sheet:
    p["sheet"] = a.sheet
if a.lo:
    p["from"] = a.lo
if a.hi:
    p["to"] = a.hi
if a.store:
    p["store"] = True
if p.get("mode") == "plan" and not p.get("sheet"):
    sys.exit("plan mode needs --sheet <sheet node id>")

src = open(os.path.join(os.getcwd(), "planner_dd.js"), encoding="utf-8").read()
src = src[src.index("const PARAMS = __PARAMS__;"):]          # drop the header comment
assert src.count("__PARAMS__") == 1
out = src.replace("__PARAMS__", json.dumps(p, separators=(",", ":")))
open(a.out, "w", encoding="utf-8").write(out)
print("%s: %d chars, mode=%s%s" % (a.out, len(out), p.get("mode", "sheet"), " (over use_figma's 50,000 limit!)" if len(out) > 50000 else ""))
