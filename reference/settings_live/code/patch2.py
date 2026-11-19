def patch(name, edits, out=None):
    src = open("before/" + name + ".lua").read()
    for old, new in edits:
        assert src.count(old) == 1, (name, old[:70], src.count(old))
        src = src.replace(old, new)
    open("new/" + (out or name) + ".lua", "w").write(src)
    print("ok", out or name)

CAM = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController"
patch(CAM, [
("""		:GetDebugState(): { [string]: any }
	Studio only:""",
"""		:GetFirstPersonBlend(): number    (2026-10-10, additive) 0 = third person .. 1 = first person: the CameraView
		                                    setting's eye blend (FirstPerson) in Follow mode, 0 in every other mode
		:GetDebugState(): { [string]: any }
	(2026-10-10, user request) First person: with SettingsController CameraView "First", the Follow camera eases
	from the third-person rig to the kid's eyes (FirstPerson; CameraConfig.FirstPerson). Squid form, swimming,
	super-jump flights and the gun inspect keep the third person; CharacterVisualController hides the local
	puppet while GetFirstPersonBlend() >= CameraConfig.FirstPerson.HideAt.
	Studio only:"""),
("""local FollowRig = require(script.FollowRig)
""",
"""local FirstPerson = require(script.FirstPerson)
local FollowRig = require(script.FollowRig)
"""),
("""local followRig = FollowRig.new()
""",
"""local followRig = FollowRig.new()
local firstPerson = FirstPerson.new() -- (2026-10-10) the CameraView setting's eye blend
"""),
("""	hadSubject = true
	followRig:Reset()
""",
"""	hadSubject = true
	followRig:Reset()
	FirstPerson.reset(firstPerson)
"""),
("""	local widen, narrow = externalKicks()
	fovKick = MathUtil.damp(fovKick, output.AutoKick + widen, FOV.KickSmoothing, dt)
	zoom = MathUtil.damp(zoom, narrow, FOV.ZoomSmoothing, dt)
	return output.CFrame, output.Pivot
end""",
"""	local widen, narrow = externalKicks()
	fovKick = MathUtil.damp(fovKick, output.AutoKick + widen, FOV.KickSmoothing, dt)
	zoom = MathUtil.damp(zoom, narrow, FOV.ZoomSmoothing, dt)

	-- (2026-10-10) First person: the rig keeps running (its springs stay warm for the way back) and the
	-- rendered pose eases from it to the eye.
	local wanted = FirstPerson.wanted(SettingsController:GetValue("CameraView"), profile, flight.Active, boomModifiers)
	local first = FirstPerson.stepBlend(firstPerson, dt, wanted)
	if first <= 0 then
		FirstPerson.reset(firstPerson)
		return output.CFrame, output.Pivot
	end
	local eye = FirstPerson.stepEye(firstPerson, dt, root.Position, feet, velocity, yaw, cast)
	return FirstPerson.compose(output.CFrame, eye, yaw, pitch, recoilKick, first), output.Pivot
end"""),
("""function CameraController:GetDebugState(): { [string]: any }""",
"""-- (2026-10-10, additive) 0 = third person .. 1 = first person (the CameraView setting's eye blend) in Follow mode;
-- 0 in the death cam, overview and scripted modes.
function CameraController:GetFirstPersonBlend(): number
	return if mode == "Follow" then firstPerson.Blend else 0
end

function CameraController:GetDebugState(): { [string]: any }"""),
("""		LookScale = lookScale, -- (2026-10-07)
""",
"""		LookScale = lookScale, -- (2026-10-07)
		FirstPerson = firstPerson.Blend, -- (2026-10-10) 0 = third person .. 1 = first person
		Eye = if firstPerson.Blend > 0 then firstPerson.Eye else nil,
"""),
])

PUP = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Puppet"
src = open("before/" + PUP + ".lua").read()
print("IsLocal = false count", src.count("\tself.IsLocal = false\n"))
patch(PUP, [
("""		IsLocal: boolean,
""",
"""		IsLocal: boolean,
		-- (2026-10-10) the local puppet while the camera is in first person: the kid is hidden from its own
		-- camera but still posed, so the held gun's Muzzle and the HeadTop / Chest attachments follow the body
		FirstPersonHidden: boolean,
"""),
("""	local kidMode: FormMode = if culled or not kidShown then "Hidden" else "Shown\"""",
"""	-- (2026-10-10) first person (FirstPersonHidden): hidden, but posed and placed below like a shown kid
	local eyeHidden = self.FirstPersonHidden and kidShown and not culled
	local kidMode: FormMode = if culled or not kidShown or eyeHidden then "Hidden" else "Shown\""""),
("""	if kidMode ~= "Hidden" and avatar ~= nil then
		KidPoser.solve(anim.Kid, self._kidPose)""",
"""	if (kidMode ~= "Hidden" or eyeHidden) and avatar ~= nil then
		KidPoser.solve(anim.Kid, self._kidPose)"""),
])
