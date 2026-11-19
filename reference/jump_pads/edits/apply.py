import sys, importlib.util, json
spec = importlib.util.spec_from_file_location("e", sys.argv[1]); m = importlib.util.module_from_spec(spec); spec.loader.exec_module(m)
src = open(sys.argv[2]).read()
for i, (old, new) in enumerate(m.EDITS):
    n = src.count(old)
    if n != 1:
        sys.exit("edit %d matches %d times: %r" % (i, n, old[:80]))
    src = src.replace(old, new)
open(sys.argv[3], "w").write(src)
if len(sys.argv) > 4:
    json.dump([{"old_string": o, "new_string": n} for o, n in m.EDITS], open(sys.argv[4], "w"), indent=1)
print("ok", len(m.EDITS))
