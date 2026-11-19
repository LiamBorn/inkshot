# Assembles code/SplattedScreenV2.lua from code/parts/* and V1's helpers (pull/SplattedScreen.lua), prints bytes + checksum.
src = open("pull/SplattedScreen.lua", encoding="utf-8").read().split("\n")
def lines(a, b):
    return "\n".join(src[a - 1:b])
head = open("code/parts/a_head.lua", encoding="utf-8").read()
runtime = open("code/parts/f_runtime.lua", encoding="utf-8").read()
step = open("code/parts/g_step.lua", encoding="utf-8").read()
copied_c = lines(1426, 1465)
old = 'local feather = if view.Layout == "Deathscreen" then GOO_FEATHER * middle else FEATHER'
assert old in copied_c
copied_c = copied_c.replace(old, 'local feather = if view.Layout == "Deathscreen" or view.Layout == "InkShot" then GOO_FEATHER * middle else FEATHER')
banner = "-- ===== copied from SplattedScreenV1 (today's binder), unchanged except where marked =====\n"
out = (head.rstrip("\n") + "\n\n" + banner + lines(756, 817) + "\n\n" + lines(907, 1134) + "\n\n" + copied_c + "\n\n"
       + lines(1537, 1571) + "\n-- ===== end of the copied V1 helpers =====\n\n" + runtime + step)
open("code/SplattedScreenV2.lua", "w", encoding="utf-8").write(out)
b = out.encode("utf-8")
h = 0
for x in b:
    h = (h * 31 + x) % 4294967296
print("SplattedScreenV2.lua", len(b), h)
