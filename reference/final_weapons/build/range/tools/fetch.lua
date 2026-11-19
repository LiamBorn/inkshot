-- paste with FROM / TO set: returns a char window over "=====FILE <fullname> <hash> <len>\n<source>\n" blocks
local FROM, TO = __FROM__, __TO__
local C = game.StarterPlayer.StarterPlayerScripts.Client
local roots = {
	C.Controllers.LobbyController.Showroom,
	C.Controllers.LobbyController.LobbyWalk,
	C.Controllers.MapController.JumpMarkers,
	C.Controllers.UiScreens.OpenWipe,
	C.UI.SplatWipe, C.UI.GooWipe,
	game.ReplicatedStorage.Shared.Weapons.HitZones,
	game.ReplicatedStorage.Shared.Weapons.Subs.BombSim,
	game.ReplicatedStorage.Shared.Weapons.Subs.ThrowMath,
	game.ReplicatedStorage.Shared.Weapons.Specials.TidalSlamSim,
	game.ReplicatedStorage.Shared.Weapons.Specials.InkTempestSim,
	C.Controllers.UIController.MatchHud.Screens.GameplayScreen.HitInk,
	C.Controllers.SubSpecialController.BombVisuals,
	C.Controllers.SubSpecialController.SpecialVisuals,
	C.Controllers.CharacterVisualController.FpsViewModel,
	C.Rendering.ProjectileRenderer,
	game.ReplicatedStorage.Shared.Config.BalanceConfig,
}
local function hash(s)
	local h = 0
	for i = 1, #s do h = (h * 31 + string.byte(s, i)) % 4294967296 end
	return h
end
local parts = {}
local function add(inst)
	if inst:IsA("LuaSourceContainer") and inst.Name ~= "ShotVfx" then
		local s = inst.Source
		table.insert(parts, "=====FILE " .. inst:GetFullName() .. " " .. hash(s) .. " " .. #s .. "\n" .. s .. "\n")
	end
end
for _, root in roots do
	add(root)
	for _, d in root:GetDescendants() do add(d) end
end
local all = table.concat(parts)
return "#TOTAL " .. #all .. "\n" .. string.sub(all, FROM, TO)
