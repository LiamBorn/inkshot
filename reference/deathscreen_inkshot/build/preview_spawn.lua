-- Edit-mode still of the live death screen (a non-Archivable clone in StarterGui, bound by the real dispatcher and
-- stepped to T s after a splat), for screen_capture while Studio is drawing. Leaves it up; run again with T = -1 to
-- remove it. Optional HOVER: the pointer on SPAWN from that time.
local T, HOVER = __T__, __HOVER__
local NAME = "DeathScreenSpawnPreview"
local old = game.StarterGui:FindFirstChild(NAME)
if old then
	old:Destroy()
end
if _G.DeathSpawnPreview then
	pcall(function()
		_G.DeathSpawnPreview:Destroy()
	end)
	_G.DeathSpawnPreview = nil
end
if T < 0 then
	return "removed"
end
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)().new()
local Dispatcher = F:Require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.SplattedScreen)
local gui = game.StarterGui.UI.SplattedScreen:Clone()
gui.Name = NAME
gui.Archivable = false
gui.DisplayOrder = 1000
gui.Enabled = true
local scaler = gui:FindFirstChild("Scaler")
if scaler then
	scaler:Destroy()
end
gui.Parent = game.StarterGui
local screen = Dispatcher.new({
	LocalColor = function() return Color3.fromRGB(255, 138, 20) end,
	RequestRespawnNow = function() end,
	SetShown = function(shown) gui.Enabled = shown end,
	CanRespawn = function() return true end,
	KillerHealth = function() return { HP = 128, MaxHP = 200, Alive = true, Present = true } end,
}, function() return gui end)
_G.DeathSpawnPreview = screen
local DIED = 1000
screen:Show({ KillerName = "cosmicfox", WeaponId = "InkShotgun", SourceKind = "Weapon", Color = Color3.fromRGB(47, 91, 255),
	RespawnAt = DIED + 10, ReadyAt = DIED + 5, DiedAt = DIED, KillerUserId = 156, KillerId = 4 }, 0)
for i = 0, math.floor(T * 30) do
	if HOVER ~= nil and i / 30 >= HOVER and not screen._hoverHot then
		screen._hoverHot = true
		screen._hoverSince = i / 30
	end
	screen:Step({ Dt = 1 / 30, Now = i / 30, ServerNow = DIED + i / 30 })
end
local i = screen:Inspect()
return string.format("up at %.1f s: %s %s grey %s count %s", T, i.RespawnNow, i.ButtonText, tostring(i.Jelly and i.Jelly.Grey), i.Count)
