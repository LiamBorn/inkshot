def patch(name, edits, out=None):
    src = open("before/" + name + ".lua").read()
    for old, new in edits:
        assert src.count(old) == 1, (name, old[:70], src.count(old))
        src = src.replace(old, new)
    open("new/" + (out or name) + ".lua", "w").write(src)
    print("ok", out or name)

CVC = "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController"
patch(CVC, [
("""local MovementController = require(script.Parent.MovementController)
local SettingsController = require(script.Parent.SettingsController)
""",
"""local CameraController = require(script.Parent.CameraController) -- (2026-10-10) first person: GetFirstPersonBlend
local FirstPerson = require(script.Parent.CameraController.FirstPerson)
local MovementController = require(script.Parent.MovementController)
local SettingsController = require(script.Parent.SettingsController)
"""),
("""	local serverNow = Workspace:GetServerTimeNow()
	for id, entry in active do
		local puppet = entry.Puppet
		puppet.StateId = displayedState(entry)
		puppet.FlightProgress = flightProgress(id, puppet.StateId, serverNow)
		if puppet.IsLocal then
			puppet.AimYaw, puppet.AimPitch = localYaw, localPitch
		else""",
"""	local serverNow = Workspace:GetServerTimeNow()
	-- (2026-10-10, CameraView setting) in first person the local kid is hidden from its own camera (still posed)
	local eyeHidden = FirstPerson.hidesBody(CameraController:GetFirstPersonBlend())
	for id, entry in active do
		local puppet = entry.Puppet
		puppet.StateId = displayedState(entry)
		puppet.FlightProgress = flightProgress(id, puppet.StateId, serverNow)
		if puppet.IsLocal then
			puppet.AimYaw, puppet.AimPitch = localYaw, localPitch
			puppet.FirstPersonHidden = eyeHidden
		else"""),
("""	(match end build, helper C, 2026-10-09; reference/match_end/CONTRACT.md §8) :SetLiveHidden(hidden) / :IsLiveHidden():""",
"""	(2026-10-10, CameraView setting) In first person (CameraController:GetFirstPersonBlend() >= FirstPerson HideAt) the
	local puppet's kid is hidden from its own camera but still posed (Puppet.FirstPersonHidden), so the held gun's
	Muzzle and the head / chest attachments keep following the body.
	(match end build, helper C, 2026-10-09; reference/match_end/CONTRACT.md §8) :SetLiveHidden(hidden) / :IsLiveHidden():"""),
])
