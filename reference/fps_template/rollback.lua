--[[
	FPS template port — rollback (2026-11-03). Run in Studio (Edit mode) from the command bar or execute_luau.

	A) INSTANT, no code change (pick what you want back):
	   -- the hands-free ViewGun again for every gun (the template arms off):
	   game.StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.FpsViewModel:SetAttribute("Enabled", false)
	   -- show the template's own blasters instead of InkShot's guns in the arms:
	   --   ...FpsViewModel:SetAttribute("GunLook", "Template")
	   -- the template's laser shot sounds / camera recoil on:
	   --   ...FpsViewModel:SetAttribute("ShotSounds", true)   ...FpsViewModel:SetAttribute("CameraRecoil", true)
	   -- first person Studio-only again (the 2026-10-11 pick): edit ReplicatedStorage.Shared.Config.CameraConfig
	   --   FirstPerson.StudioOnly = false  ->  true   (the 4 specs that pin it must go back too: use B)
	   -- (2026-11-03 follow-up) squid form back to third person: CameraConfig FirstPerson.SquidFirstPerson = true -> false
	   --   (InputCamera/FirstPerson.spec pins true; the Puppet / CVC hides only act while first person shows, so they can stay)
	   -- (2026-11-05 follow-up) the held gun no longer turned onto the crosshair (barrels 16 degrees left again, the
	   --   sights centre the Grip): ...FpsViewModel:SetAttribute("AimAtCrosshair", false)
	   --   or CameraConfig FirstPerson.ViewModel.AimAtCrosshair = true -> false (InputCamera/FpsViewModel.spec pins true)

	NOTE (2026-11-03 evening): the squid follow-up and the lobby-camera session changed CameraController, CameraConfig,
	CharacterVisualController, Puppet, FirstPerson.spec and FpsViewModel.spec after the "after" checksums below, so part B
	skips those (its checksum guard) - revert them by hand from before/ + squid_fp/ (CHANGES.md lists every hunk), keeping
	the lobby-camera session's SetRobloxCamera lines in CameraController.

	B) FULL: every touched script back to its 2026-11-03 "before" source, the new modules / spec / rigs removed.
	   Needs the local bridge: python3 -I reference/fps_template/tools/bridge.py reference/fps_template 8893
	   Each script is only restored while it still has its "after" checksum (nobody edited it since).
]]

local RUN_FULL = false -- set true to run part B

if not RUN_FULL then
	return "set RUN_FULL = true to restore the before sources"
end

local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")

local function cks(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local S = game.ReplicatedStorage.Shared
local T = game.ServerStorage.Tests

-- { instance, before file, after checksum, before checksum }
local RESTORE = {
	{ C.CameraController, "Client.Controllers.CameraController.lua", 2263249657, 1114629606 },
	{ C.CharacterVisualController, "Client.Controllers.CharacterVisualController.lua", 3995003463, 2108529781 },
	{ C.CharacterVisualController.Puppet, "Client.Controllers.CharacterVisualController.Puppet.lua", 863189631, 1509519390 },
	{ S.Config.CameraConfig, "Shared.Config.CameraConfig.lua", 3970313307, 4012931970 },
	{ S.Config.AudioConfig, "Shared.Config.AudioConfig.lua", 1979823296, 3426547459 },
	{ S.Input.KeyBinds, "Shared.Input.KeyBinds.lua", 1061161584, 1045084884 },
	{ C.UIController.Menus.Model.FinalLayout, "Client.Controllers.UIController.Menus.Model.FinalLayout.lua", 3138698184, 1453924470 },
	{ C.UIController.Menus.Model.SettingsLayout, "Client.Controllers.UIController.Menus.Model.SettingsLayout.lua", 771460709, 3459608322 },
	{ T.InputCamera["FirstPerson.spec"], "InputCamera.FirstPerson.spec.lua", 2740673538, 3567909791 },
	{ T.InputCamera["KeyBinds.spec"], "InputCamera.KeyBinds.spec.lua", 5307237, 2435312090 },
	{ T.Menus["SettingsFinal.spec"], "Menus.SettingsFinal.spec.lua", 4075961591, 2871055150 },
	{ T.Menus["SettingsInkShot.spec"], "Menus.SettingsInkShot.spec.lua", 121700572, 2065958389 },
	{ T.Menus["SettingsVisibility.spec"], "Menus.SettingsVisibility.spec.lua", 4016774256, 3317560810 },
	{ T.AudioFX["AudioBuses.spec"], "AudioFX.AudioBuses.spec.lua", 237497265, 4071070137 },
}

local out = {}
local skipped = false
for _, entry in RESTORE do
	local script, file, afterSum, beforeSum = entry[1], entry[2], entry[3], entry[4]
	if cks(script.Source) ~= afterSum then
		table.insert(out, file .. ": SKIPPED (changed since the port; restore by hand from before/)")
		skipped = true
		continue
	end
	local source = Http:GetAsync("http://127.0.0.1:8893/before/" .. file)
	if cks(source) ~= beforeSum then
		table.insert(out, file .. ": SKIPPED (before copy checksum mismatch)")
		continue
	end
	SES:UpdateSourceAsync(script, function()
		return source
	end)
	table.insert(out, file .. ": restored")
end

-- the new pieces, only when everything above was restored (CVC / CameraController must no longer require them)
if skipped then
	table.insert(out, "kept FpsViewModel / ViewToggle / the spec / FPSViewModels: a script above was skipped")
	return table.concat(out, "\n")
end
for _, item in {
	C.CharacterVisualController:FindFirstChild("FpsViewModel"),
	C.CameraController:FindFirstChild("ViewToggle"),
	T.InputCamera:FindFirstChild("FpsViewModel.spec"),
	game.ReplicatedStorage:FindFirstChild("FPSViewModels"),
} do
	if item ~= nil then
		item:Destroy()
		table.insert(out, "removed " .. item.Name)
	end
end
return table.concat(out, "\n")
