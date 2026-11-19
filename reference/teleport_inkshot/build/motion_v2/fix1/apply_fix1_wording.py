"""Fix round 1, second pass: comment wording ("still down" -> "still raised") on after/, then checksums."""
import sys, pathlib
base = pathlib.Path(sys.argv[1]) / "after"
def cs(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return f"{len(b)} / {h}"
E = {
 "MapController.lua": [("\t-- (motion v2, fix round 1) never while the crane is still down: skipped frames would show CameraController's\n\t-- gameplay pose between the crane's (a strobe)\n",
                        "\t-- (motion v2, fix round 1) never while the crane is still raised (cameraK > 0): skipped frames would show\n\t-- CameraController's gameplay pose between the crane's (a strobe)\n")],
 "MapCamera.lua": [("map's factor is 0, and a crane still down then would strobe between it and the gameplay view).\n",
                    "map's factor is 0, and a crane still raised then would strobe between it and the gameplay view).\n")],
 "spec__SuperJump__Map__MapDiorama__spec.lua": [("\t\t-- frames once that factor is 0; a crane still down then would strobe with the gameplay view)\n",
                                                "\t\t-- frames once that factor is 0; a crane still raised then would strobe with the gameplay view)\n")],
}
for name, edits in E.items():
    p = base / name
    src = p.read_text(encoding="utf-8")
    for old, new in edits:
        assert src.count(old) == 1, name
        src = src.replace(old, new)
    p.write_bytes(src.encode("utf-8"))
for name in ["MapController.lua", "MapCamera.lua", "spec__SuperJump__Map__MapDiorama__spec.lua"]:
    print(name, cs((base / name).read_bytes()))
