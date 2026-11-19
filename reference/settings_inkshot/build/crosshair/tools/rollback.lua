-- settings-crosshair (2026-10-15): FULL rollback of the crosshair settings work in the WIP place (Edit mode, execute_luau).
-- The quick rollback needs none of this: set the attribute UseSettings = false on
-- StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.CrosshairRig (today's fixed look).
--
-- Before running: serve the before/ folder:  python3 -m http.server 8857 --bind 127.0.0.1 --directory "<build>/crosshair/before"
-- and remove every require of CrosshairPreview from the Settings panel binder first (it is deleted here).
local Http = game:GetService("HttpService")
local SES = game:GetService("ScriptEditorService")
local function cs(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local screens = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens
local rig = screens.CrosshairRig
local AFTER, BEFORE = 3424276879, 765112847
if cs(rig.Source) ~= AFTER then
	return "CrosshairRig changed since the crosshair session (" .. cs(rig.Source) .. "): merge by hand, nothing done"
end
local before = Http:GetAsync("http://127.0.0.1:8857/CrosshairRig.lua")
if cs(before) ~= BEFORE then
	return "wrong before copy (" .. cs(before) .. "), nothing done"
end
SES:UpdateSourceAsync(rig, function() return before end)
rig:SetAttribute("UseSettings", nil)
local preview = screens:FindFirstChild("CrosshairPreview")
if preview then preview:Destroy() end
local spec = game.ServerStorage.Tests.Hud:FindFirstChild("CrosshairSettings.spec")
if spec then spec:Destroy() end
return "rolled back: CrosshairRig " .. cs(rig.Source) .. ", CrosshairPreview and Hud/CrosshairSettings.spec removed"
