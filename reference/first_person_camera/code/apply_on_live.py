"""Applies the reference-video first-person edits on top of the LIVE sources pulled into
../../settings_live/code/mirror (whatever the gun-inspect session pushed). Writes new/ + before/ copies and manifest.json."""
import json, re, shutil
MIRROR = "../../settings_live/code/mirror/"
def ck(data):
    h = 0
    for b in data:
        h = (h * 31 + b) % 2**32
    return h
def live(name):
    return open(MIRROR + name + ".lua", encoding="utf-8").read()
def rep(src, old, new, label):
    n = src.count(old)
    assert n == 1, (label, old[:70], n)
    return src.replace(old, new)

out = {}
# CameraConfig
cfg = live("ReplicatedStorage.Shared.Config.CameraConfig")
m = re.search(r"\n\t\tThirdPersonBoomKeys = [^\n]*\n", cfg)
assert m, "ThirdPersonBoomKeys line"
block = open("config_block.lua").read()
cfg = cfg[: m.end()] + block + cfg[m.end():]
cfg = rep(cfg, "Offset = Vector3.new(1.45, -1.5, -2.65), -- bottom right (the avatar-sized gun, kept far enough to read small)",
          "Offset = Vector3.new(1.05, -1.15, -1.75), -- bottom right, close and big (the reference video's guns)", "gun offset")
cfg = rep(cfg, "ZoomOffset = Vector3.new(0, -1.25, -2.9), -- aiming down sights: centred, its top just under the crosshair\n",
          "ZoomOffset = Vector3.new(0, -1.25, -2.9), -- aiming down sights: centred, its top just under the crosshair\n"
          "\t\t\tHipAngles = Vector3.new(2, 6, 7), -- degrees: muzzle up, turned toward the crosshair, canted in (the reference's guns); 0 while aiming\n", "hip")
out["ReplicatedStorage.Shared.Config.CameraConfig"] = cfg

# ViewGun
vg = live("StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.ViewGun")
vg = rep(vg, "\tlocal tilt = CFrame.Angles(math.rad(GUN.ReloadTilt * state.Reload), 0, math.rad(GUN.ReloadRoll * state.Reload))\n",
         "\tlocal tilt = CFrame.Angles(math.rad(GUN.ReloadTilt * state.Reload), 0, math.rad(GUN.ReloadRoll * state.Reload))\n"
         "\t-- (2026-10-10, reference video) hip fire: turned toward the crosshair and canted in; straight while aiming\n"
         "\tlocal hipK = 1 - zoom\n"
         "\tlocal hip = CFrame.Angles(math.rad(GUN.HipAngles.X * hipK), math.rad(GUN.HipAngles.Y * hipK), math.rad(GUN.HipAngles.Z * hipK))\n", "vg tilt")
vg = rep(vg, "* lagged * tilt", "* lagged * hip * tilt", "vg compose")
vg = rep(vg, "\t* reloading drops and tilts it (ReloadDrop studs, ReloadTilt / ReloadRoll degrees), eased;\n",
         "\t* reloading drops and tilts it (ReloadDrop studs, ReloadTilt / ReloadRoll degrees), eased;\n"
         "\t* (2026-10-10, the user's reference video) at the hip it is turned toward the crosshair and canted in (HipAngles),\n"
         "\t  straightened while aiming down sights;\n", "vg doc")
out["StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.ViewGun"] = vg

# ViewGun.spec
vs = live("ServerStorage.Tests.Characters.ViewGun.spec")
vs = rep(vs, "local CAMERA = CFrame.new(10, 5.4, -3) * CFrame.Angles(-0.1, 0.6, 0)\n",
         "local CAMERA = CFrame.new(10, 5.4, -3) * CFrame.Angles(-0.1, 0.6, 0)\n"
         "-- (2026-10-10) the hip-fire angles (turned in, canted) on top of the view\n"
         "local HIP = CFrame.Angles(math.rad(GUN.HipAngles.X), math.rad(GUN.HipAngles.Y), math.rad(GUN.HipAngles.Z))\n", "spec hip")
vs = rep(vs, "t.expect(angleBetween(grip, CAMERA)).toBeLessThan(0.01)", "t.expect(angleBetween(grip, CAMERA * HIP)).toBeLessThan(0.01)", "spec1")
vs = rep(vs, "local behind = angleBetween(grip, turned)", "local behind = angleBetween(grip, turned * HIP)", "spec2")
vs = rep(vs, "t.expect(angleBetween(later, turned)).toBeLessThan(0.05)", "t.expect(angleBetween(later, turned * HIP)).toBeLessThan(0.05)", "spec3")
out["ServerStorage.Tests.Characters.ViewGun.spec"] = vs

# FirstPerson.spec: the feel tests before the closing `end`
fs = live("ServerStorage.Tests.InputCamera.FirstPerson.spec")
assert fs.rstrip().endswith("end"), "spec end"
idx = fs.rstrip().rfind("\nend")
fs = fs[:idx] + "\n" + open("spec_block.lua").read().rstrip("\n") + fs[idx:]
out["ServerStorage.Tests.InputCamera.FirstPerson.spec"] = fs

for name, src in out.items():
    shutil.copy(MIRROR + name + ".lua", "before/" + name + ".lua")
    open("new/" + name + ".lua", "w", encoding="utf-8").write(src)

# manifest (CameraController + FirstPerson come from new/ already; their before = my last pushed)
SP = ["StarterPlayer", "StarterPlayerScripts", "Client", "Controllers"]
entries = [
    (["ReplicatedStorage", "Shared", "Config"], "CameraConfig", "ReplicatedStorage.Shared.Config.CameraConfig"),
    (SP + ["CameraController"], "FirstPerson", "CameraController.FirstPerson"),
    (SP, "CameraController", "StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController"),
    (SP + ["CharacterVisualController"], "ViewGun", "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.ViewGun"),
    (["ServerStorage", "Tests", "Characters"], "ViewGun.spec", "ServerStorage.Tests.Characters.ViewGun.spec"),
    (["ServerStorage", "Tests", "InputCamera"], "FirstPerson.spec", "ServerStorage.Tests.InputCamera.FirstPerson.spec"),
]
manifest = []
for seg, name, f in entries:
    new = open("new/" + f + ".lua", "rb").read()
    before = open("before/" + f + ".lua", "rb").read()
    manifest.append({"Parent": seg, "Name": name, "File": f + ".lua", "Before": ck(before), "New": ck(new), "Len": len(new), "Create": False})
json.dump(manifest, open("new/manifest.json", "w"))
for m in manifest:
    print(m["Name"], m["Before"], "->", m["New"])
