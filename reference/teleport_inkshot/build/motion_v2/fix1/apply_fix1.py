"""Apply fix round 1's exact multi_edit strings to the pre-fix copies (fix1/before) -> after/, and print checksums."""
import sys, pathlib
base = pathlib.Path(sys.argv[1])
def cs(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return f"{len(b)} / {h}"
def apply(name, edits):
    src = (base / "fix1/before" / name).read_text(encoding="utf-8")
    for old, new in edits:
        assert src.count(old) == 1, (name, old[:60], src.count(old))
        src = src.replace(old, new)
    data = src.encode("utf-8")
    (base / "after" / name).write_bytes(data)
    print(name, cs(data))

apply("MapCamera.lua", [
 ("\t    carries the stage pose's roll in with the crane (rollOf x t); Crane.MaxDt caps a hitch's crane step.\n",
  "\t    carries the stage pose's roll in with the crane (rollOf x t); Crane.MaxDt caps a hitch's crane step while it\n\t    opens (craneDt; fix round 1: the close takes the whole frame, so the crane never trails the map's open factor).\n"),
 ("\tMaxDt = if LEAN_STYLE or V1_TUNING then math.huge else 1 / 20, -- (motion v2) s of crane per frame at most (a hitch can't jump it)\n",
  "\t-- (motion v2) s of crane per frame at most while it OPENS (a hitch can't jump it); it closes on the whole frame\n\t-- (craneDt, fix round 1), so it never trails the map's open factor (MapController's closed-map throttle relies on that)\n\tMaxDt = if LEAN_STYLE or V1_TUNING then math.huge else 1 / 20,\n"),
 ("\treturn amount * (1 - smooth(0, CRANE.Settle, since))\nend\n",
  "\treturn amount * (1 - smooth(0, CRANE.Settle, since))\nend\n\n--[[\n\t(2026-10-16, motion v2, fix round 1) The seconds of crane to step this frame. An opening crane takes at most\n\tCrane.MaxDt (a hitch delays it instead of jumping it); a closing one takes the whole frame, like the map's own open\n\tfactor, so the crane is never further open than the map (MapController's closed-map throttle skips frames once the\n\tmap's factor is 0, and a crane still down then would strobe between it and the gameplay view).\n]]\nfunction MapCamera.craneDt(dt: number, opening: boolean): number\n\tif opening then\n\t\treturn math.min(dt, CRANE.MaxDt)\n\tend\n\treturn dt\nend\n"),
])
apply("MapController.lua", [
 ("\t-- (motion v2) a hitch delays the crane instead of jumping it (Crane.MaxDt; V1 / Lean: uncapped)\n\tcameraK = MapCursor.stepOpen(cameraK, openFactor > 0 and mapHeld() and not travelling, math.min(dt, MapCamera.Crane.MaxDt))\n",
  "\t-- (motion v2) a hitch delays the opening crane instead of jumping it (Crane.MaxDt; V1 / Lean: uncapped). (fix round 1)\n\t-- It closes on the whole frame, so cameraK never trails openFactor (throttledWhileClosed)\n\tlocal craneOpen = openFactor > 0 and mapHeld() and not travelling\n\tcameraK = MapCursor.stepOpen(cameraK, craneOpen, MapCamera.craneDt(dt, craneOpen))\n"),
 ("\tif openFactor > 0 or now - lastFullStep >= interval then\n\t\treturn false -- cheap checks first: mapHeld() reads input state\n\tend\n",
  "\t-- (motion v2, fix round 1) never while the crane is still down: skipped frames would show CameraController's\n\t-- gameplay pose between the crane's (a strobe)\n\tif openFactor > 0 or cameraK > 0 or now - lastFullStep >= interval then\n\t\treturn false -- cheap checks first: mapHeld() reads input state\n\tend\n"),
])
