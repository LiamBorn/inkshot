-- audit-gameplay batch 1 (read-only): every script / spec this session will touch, live checksum vs expected.
local function sum(s) local h = 0 for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end return h end
local function resolve(p)
	local segs = string.split(p, ".")
	local cur = game
	local i = 1
	while i <= #segs do
		local found = nil
		for j = #segs, i, -1 do
			local child = cur:FindFirstChild(table.concat(segs, ".", i, j))
			if child ~= nil then
				found = child
				i = j + 1
				break
			end
		end
		if found == nil then
			return nil
		end
		cur = found
	end
	return cur
end
local EXPECT = {
	{ "MapQuery (High, live)", "ReplicatedStorage.Shared.Maps.MapQuery", 3452801449 },
	{ "TurfRaster (High, live)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.TurfRaster", 973417420 },
	{ "MatchTripController_r2 (before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.MatchTripController", 4293204068 },
	{ "MovementController (before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.MovementController", 1874578293 },
	{ "SettingsController (before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.SettingsController", 1723198352 },
	{ "KeyBindsController (before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.KeyBindsController", 3892378412 },
	{ "LoadingScreenV2 (before)", "ReplicatedFirst.LoadingScreen.V2", 1810968039 },
	{ "SpecialVisuals (before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.SubSpecialController.SpecialVisuals", 4138220150 },
	{ "SubSpecialController (before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.SubSpecialController", 483383927 },
	{ "JumpMarkers (before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.JumpMarkers", 2467937157 },
	{ "Loader (before)", "ReplicatedStorage.Shared.Core.Loader", 1189576815 },
	{ "Bootstrap (before)", "StarterPlayer.StarterPlayerScripts.Client.Bootstrap", 1474299444 },
	{ "PaintTransport (before)", "ReplicatedStorage.Shared.Paint.PaintTransport", 3117996202 },
	{ "BaseFields (before)", "ReplicatedStorage.Shared.Maps.BaseFields", 1594314183 },
	{ "MapPaint (before)", "ReplicatedStorage.Shared.Maps.MapPaint", 2999807389 },
	{ "MinimapView (before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MinimapView", 2502146151 },
	{ "MapView (before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController.MapView", 4228533857 },
	{ "PaintController (before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.PaintController", 3054332064 },
	{ "FXController (before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.FXController", 4259015231 },
	{ "FXConfig (before)", "ReplicatedStorage.Shared.Config.FXConfig", 4120294952 },
	{ "InputController (before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.InputController", 2764343693 },
	{ "LoadingController (before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.LoadingController", 1404320280 },
	{ "ArchetypeRegistry (before)", "ReplicatedStorage.Shared.Weapons.ArchetypeRegistry", 980098315 },
	{ "MapAck (before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.PaintController.MapAck", 2476466778 },
	{ "Net (before)", "ReplicatedStorage.Shared.Networking.Net", 1311658970 },
	{ "MapController_r2 (before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.MapController", 1237640052 },
	{ "CameraController (hot before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.CameraController", 1896546650 },
	{ "WeaponController (hot before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController", 4123847596 },
	{ "CharacterVisualController (hot before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController", 3244831532 },
	{ "Binder (hot before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.Binder", 3450880511 },
	{ "InkColors (hot before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.InkColors", 1713600469 },
	{ "TeamOutline (hot before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.TeamOutline", 4063388433 },
	{ "Budget (hot before)", "StarterPlayer.StarterPlayerScripts.Client.Controllers.CharacterVisualController.TeamOutline.Budget", 2828225826 },
	{ "MatchTripReturnGiveUp spec", "ServerStorage.Tests.Audit.Gameplay.MatchTripReturnGiveUp.spec", 1063047421 },
	{ "MapQueryCache spec", "ServerStorage.Tests.Audit.Gameplay.MapQueryCache.spec", 65651907 },
}
local bad, good = {}, 0
for _, e in EXPECT do
	local inst = resolve(e[2])
	if inst == nil then
		table.insert(bad, "MISSING " .. e[1] .. " " .. e[2])
	else
		local s = sum((inst :: any).Source)
		if s == e[3] then
			good += 1
		else
			table.insert(bad, string.format("CHANGED %s: %d, expected %d (%d B)", e[1], s, e[3], #(inst :: any).Source))
		end
	end
end
local new = {}
for _, n in { "LoaderStartErrors", "MapPaintFaces", "LostEndEvents", "MinimapCardDots", "MatchTripLoadedIn" } do
	if game.ServerStorage.Tests.Audit.Gameplay:FindFirstChild(n .. ".spec") ~= nil then
		table.insert(new, n)
	end
end
return string.format("%d/%d as expected", good, #EXPECT) .. (if #bad > 0 then "\n" .. table.concat(bad, "\n") else "")
	.. (if #new > 0 then "\nnew specs already there: " .. table.concat(new, ", ") else "")
