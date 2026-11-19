"""Trail near fade (2026-10-11, user: "fade the shot trail's near end in first person"). Anchored edits on the LIVE
sources pulled into received/ (each anchor must match exactly once): re-runnable after a peer's push or a sync.
Writes before/ + new/ + new/manifest.json."""
import json, os, shutil
def ck(data):
    h = 0
    for b in data:
        h = (h * 31 + b) % 2**32
    return h
def rep(src, old, new, label):
    n = src.count(old)
    assert n == 1, (label, n, old[:80])
    return src.replace(old, new)

R = "StarterPlayer.StarterPlayerScripts.Client.Rendering.ProjectileRenderer"
V = R + ".ShotVfx"
C = "ReplicatedStorage.Shared.Config.ShotVfxConfig"
src = {n: open("received/" + n + ".lua", encoding="utf-8").read() for n in (R, V, C)}

# --- ShotVfxConfig.Trail: the near fade numbers
c = src[C]
c = rep(c, "\t\tWidthScale = { { 0, 1 }, { 0.30402, 1 }, { 1, 0 } },\n",
        "\t\tWidthScale = { { 0, 1 }, { 0.30402, 1 }, { 1, 0 } },\n"
        "\t\t-- (2026-10-11, user request: fade the shot trail's near end in first person) the shooter's own round leaving\n"
        "\t\t-- within NearSpawn studs of the camera (first person: the gameplay muzzle is ~2.4 studs from the eye) shows\n"
        "\t\t-- from NearStart studs out, its head fading in over NearFade more, so the trail's near end never fills the screen\n"
        "\t\tNearSpawn = 9,\n"
        "\t\tNearStart = 7,\n"
        "\t\tNearFade = 3,\n", "config")
src[C] = c

# --- ShotVfx: the pure reveal helper
v = src[V]
v = rep(v, "function Methods.PrepareRound(self: Self, part: BasePart, radius: number, color: Color3)\n",
        "-- (2026-10-11) A round that left right by the camera (the shooter's own, first person) at `distance` studs from it:\n"
        "-- hidden nearer than Trail.NearStart, then its head fades in over NearFade studs. Returns (shown, headTransparency).\n"
        "function ShotVfx.nearReveal(distance: number): (boolean, number)\n"
        "\tif not (distance >= TRAIL.NearStart) then\n"
        "\t\treturn false, 1\n"
        "\tend\n"
        "\treturn true, math.clamp(1 - (distance - TRAIL.NearStart) / TRAIL.NearFade, 0, 1)\n"
        "end\n\n"
        "function Methods.PrepareRound(self: Self, part: BasePart, radius: number, color: Color3)\n", "helper")
v = rep(v, "\tPure helpers (specs): sequence, inkSequence, scaleFor, bucketFor, coneDirection, scaleCount, paintTint,\n\tgooDirection, awayFrom.\n",
        "\tPure helpers (specs): sequence, inkSequence, scaleFor, bucketFor, coneDirection, scaleCount, paintTint,\n\tgooDirection, awayFrom, nearReveal (2026-10-11: the first-person trail's near end).\n", "doc")
src[V] = v

# --- ProjectileRenderer: flag predicted rounds leaving near the camera; hold their drawing until NearStart
r = src[R]
r = rep(r, "\tFinish: Vector3?,\n}\n",
        "\tFinish: Vector3?,\n"
        "\t-- (2026-10-11) the shooter's own round that left near the camera (first person): drawn from Trail.NearStart\n"
        "\t-- studs out, its head fading in (ShotVfx.nearReveal)\n"
        "\tNearCamera: boolean,\n}\n", "type")
r = rep(r, "\tlocal visual: Visual = {\n\t\tId = nextId,\n",
        "\t-- (2026-10-11, user request: fade the shot trail's near end in first person) the shooter's own round leaving\n"
        "\t-- right by the camera shows only from Trail.NearStart studs out\n"
        "\tlocal camera = Workspace.CurrentCamera\n"
        "\tlocal nearCamera = rocket == nil\n"
        "\t\tand options.Predicted == true\n"
        "\t\tand camera ~= nil\n"
        "\t\tand (origin - camera.CFrame.Position).Magnitude < ShotVfxConfig.Trail.NearSpawn\n"
        "\tlocal visual: Visual = {\n\t\tId = nextId,\n", "spawn")
r = rep(r, "\t\tDripCounter = DRIP.Every - DRIP.First,\n\t\tFinish = nil,\n\t}\n",
        "\t\tDripCounter = DRIP.Every - DRIP.First,\n\t\tFinish = nil,\n\t\tNearCamera = nearCamera,\n\t}\n", "field")
r = rep(r, """				if not visual.Drawn then
					visual.Drawn = true
					getVfx():StartTrail(visual.Part, cframe)
				end
				table.insert(moveParts, visual.Part)
				table.insert(moveCFrames, cframe)
""", """				local shown = true
				if visual.NearCamera then
					-- (2026-10-11) first person: nothing until Trail.NearStart studs from the camera, then the head
					-- fades in; the trail starts there, so its near end never fills the screen
					local camera = Workspace.CurrentCamera
					local distance = if camera ~= nil then (position - camera.CFrame.Position).Magnitude else math.huge
					local reveal, transparency = ShotVfx.nearReveal(distance)
					shown = reveal
					if reveal then
						visual.Part.Transparency = transparency
						if transparency <= 0 then
							visual.NearCamera = false -- fully in: drawn as usual from here
						end
					end
				end
				if shown then
					if not visual.Drawn then
						visual.Drawn = true
						getVfx():StartTrail(visual.Part, cframe)
					end
					table.insert(moveParts, visual.Part)
					table.insert(moveCFrames, cframe)
				end
""", "step")
r = rep(r, "\twithin half a second are drawn once; :PlayBurst draws the pack's ink burst (no sphere).\n",
        "\twithin half a second are drawn once; :PlayBurst draws the pack's ink burst (no sphere).\n"
        "\t(2026-10-11, user request) The shooter's own (Predicted) round that leaves within ShotVfxConfig.Trail.NearSpawn studs\n"
        "\tof the camera (first person) draws nothing until it is Trail.NearStart studs out, then its head fades in over\n"
        "\tNearFade: the trail's near end never fills the screen. Third-person cameras are farther away, so nothing changes there.\n", "doc")
src[R] = r

os.makedirs("before", exist_ok=True)
os.makedirs("new", exist_ok=True)
SP = ["StarterPlayer", "StarterPlayerScripts", "Client", "Rendering"]
parents = {C: (["ReplicatedStorage", "Shared", "Config"], "ShotVfxConfig"),
           V: (SP + ["ProjectileRenderer"], "ShotVfx"),
           R: (SP, "ProjectileRenderer")}
manifest = []
for name in (C, V, R):
    shutil.copy("received/" + name + ".lua", "before/" + name + ".lua")
    data = src[name].encode("utf-8")
    open("new/" + name + ".lua", "wb").write(data)
    before = open("before/" + name + ".lua", "rb").read()
    seg, short = parents[name]
    manifest.append({"Parent": seg, "Name": short, "File": name + ".lua", "Before": ck(before), "New": ck(data), "Len": len(data), "Create": False})
json.dump(manifest, open("new/manifest.json", "w"))
for m in manifest:
    print(m["Name"], m["Before"], "->", m["New"])
