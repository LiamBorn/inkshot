def patch(name, edits, out=None):
    src = open("before/" + name + ".lua").read()
    for old, new in edits:
        assert src.count(old) == 1, (name, old[:60], src.count(old))
        src = src.replace(old, new)
    open("new/" + (out or name) + ".lua", "w").write(src)
    print("ok", out or name)

patch("ReplicatedStorage.Shared.Config.SettingsConfig", [(
"""		OnboardingDone = { Kind = "boolean", Default = false, Hidden = true }, -- first-time tips dismissed""",
"""		OnboardingDone = { Kind = "boolean", Default = false, Hidden = true }, -- first-time tips dismissed
		-- (2026-10-10, user request) Third = behind the character (default), First = through its eyes (CameraController)
		CameraView = { Kind = "enum", Default = "Third", Values = { "Third", "First" } },"""),
("""	SETTINGS screen never lists it, so its "reset this tab" never touches it either.
]]""",
"""	SETTINGS screen never lists it, so its "reset this tab" never touches it either.
	(2026-10-10, user request, additive) CameraView: "Third" (default) or "First" person (CameraController/FirstPerson).
]]""")])

patch("ReplicatedStorage.Shared.Types.Player", [(
"""export type GraphicsQuality = "Auto" | "Low" | "Medium" | "High"
""",
"""export type GraphicsQuality = "Auto" | "Low" | "Medium" | "High"
export type CameraView = "Third" | "First" -- (2026-10-10) third / first person
"""),
("""	OnboardingDone: boolean, -- the first-time tips were dismissed (hidden: not a menu option)
}""",
"""	OnboardingDone: boolean, -- the first-time tips were dismissed (hidden: not a menu option)
	CameraView: CameraView, -- (2026-10-10, additive) third (default) / first person view
}""")])

patch("ServerStorage.Tests.InputCamera.Settings.spec", [(
"""	"CameraShake",
	"ColorblindInks", -- Chat 27B (additive)""",
"""	"CameraShake",
	"CameraView", -- 2026-10-10 (additive): third / first person
	"ColorblindInks", -- Chat 27B (additive)""")])

patch("StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Model.SettingsLayout", [(
"""		Rows = {
			{ Key = "FieldOfView", Label = "Field of view", Hint = "Wider shows more of the stage", Format = "Degrees" },""",
"""		Rows = {
			{
				-- (2026-10-10, user request) third / first person (CameraController/FirstPerson)
				Key = "CameraView",
				Label = "Camera view",
				Hint = "Behind your character, or through its eyes",
				ValueLabels = { Third = "3RD PERSON", First = "1ST PERSON" },
			},
			{ Key = "FieldOfView", Label = "Field of view", Hint = "Wider shows more of the stage", Format = "Degrees" },""")])
