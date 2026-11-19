-- preview_hud.lua (2026-11-18, FinalV5 piece A): an Edit-viewport look at piece A's parts. A script-free copy of the FinalV5
-- draft goes into StarterGui as HudAPreview (non-Archivable, Enabled), GameplayHUDNew binds it through FreshRequire with a
-- fake store, and a fixed clock poses it: HP 200 -> 184 (red, settled) -> 180 (the white chunk, 0.1 s old); a melee swing
-- 0.45 s ago (the key's shade half drained). The Scaler's UIStroke rule is applied by hand (the copy has no scripts).
-- ALWAYS remove it afterwards: preview_cleanup below (or StarterGui.HudAPreview:Destroy(); _G.HudAPreview = nil).
local SG = game:GetService("StarterGui")
local old = SG:FindFirstChild("HudAPreview")
if old ~= nil then
	old:Destroy()
end
local F = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = F.new()
local Controllers = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local MH = Controllers.UIController.MatchHud
local HudNew = loader:Require(MH.Screens.GameplayHUDNew)
local HudMotion = loader:Require(MH.HudMotion)
local Store = loader:Require(MH.Store)
local ScreenCloner = loader:Require(Controllers.UiScreens.ScreenCloner)
local Keys = loader:Require(game.ReplicatedStorage.Shared.Types.Keys)
local ATTR = Keys.CombatantAttributes
local draft = game.StarterGui.UI.Drafts:FindFirstChild("GameplayHUDScreen_FinalV5") or game.StarterGui.UI.GameplayHUDScreen
assert(draft:GetAttribute("Version") == "FinalV5", "no FinalV5 template")
local gui = ScreenCloner.CloneScreen(draft)
gui.Name = "HudAPreview"
gui.Archivable = false
gui.DisplayOrder = 50
gui.Enabled = true
gui.Parent = SG
-- the Scaler's rule (UIStroke BaseThickness x min(W / 1920, H / 1080))
local size = gui.AbsoluteSize
local k = math.min(size.X / 1920, size.Y / 1080)
for _, d in gui:GetDescendants() do
	if d:IsA("UIStroke") and type(d:GetAttribute("BaseThickness")) == "number" then
		d.Thickness = math.max(d:GetAttribute("BaseThickness") * k, 0.75)
	end
end
local store = Store.new()
store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
for id = 1, 2 do
	store:ApplyAttribute(id, ATTR.DisplayName, if id == 1 then "LIAMBORN" else "EVA_COOKIE24")
	store:ApplyAttribute(id, ATTR.TeamId, id)
	store:ApplyAttribute(id, ATTR.HP, 200)
	store:ApplyAttribute(id, ATTR.MaxHP, 200)
	store:ApplyAttribute(id, ATTR.Alive, true)
end
store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
for name, value in { [ATTR.ActiveSlot] = 1, [ATTR.WeaponPrimary] = "InkAK", [ATTR.WeaponSecondary] = "InkPistol", [ATTR.WeaponUtility] = "InkGrenade", [ATTR.SpecialId] = "TidalSlam" } do
	store:ApplyAttribute(1, name, value)
end
local s0 = workspace:GetServerTimeNow()
store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = s0 + 83.5, Overtime = false, Data = { ScoreLimit = 30 } })
local handlers = {}
local melee = {
	Changed = { Connect = function(_, fn) table.insert(handlers, fn) return { Disconnect = function() table.clear(handlers) end } end },
	Cooldown = function() return 0.9, 0.9 end,
}
local hud = HudNew.new({ Gui = gui, Store = store, Motion = HudMotion.new({ Reduced = function() return false end }), Melee = melee, Actions = {} })
local P = { Gui = gui, Hud = hud, Store = store, T = 0, S0 = s0, Fire = function() for _, fn in handlers do fn(true) end end }
function P.step(seconds, device)
	for _ = 1, math.max(1, math.round(seconds * 60)) do
		P.T += 1 / 60
		hud:Step({ Dt = 1 / 60, Now = P.T, ServerNow = P.S0 + P.T, Device = device or "KeyboardMouse", Camera = workspace.CurrentCamera }, { Visible = true, MapOpen = false, BoardOpen = false })
	end
end
_G.HudAPreview = P
-- the pose: the bar at 180 with an older hit's red (184 -> 200) and the newest hit's white (180 -> 184); the pill 0.45 s
-- into the melee cooldown; the X special cooling (7 s), Z SOON
P.step(0.6)
store:ApplyAttribute(1, ATTR.HP, 184)
P.step(0.6)
P.Fire()
P.step(0.35)
store:ApplyAttribute(1, ATTR.HP, 180)
store:ApplyAttribute(1, ATTR.SpecialLockedUntil, s0 + P.T + 7.5)
P.step(0.1)
local i = hud:Inspect()
return string.format("preview up: %d x %d (k %.3f) | Hp %s shown %.3f chunk %s | pill %s cooldown %.2f key %s", size.X, size.Y, k,
	tostring(i.Hp.Value), i.Hp.Shown, if i.Hp.LastHit then string.format("%.2f-%.2f a%.2f", i.Hp.LastHit.From, i.Hp.LastHit.To, i.Hp.LastHit.Alpha) else "none",
	tostring(i.Pill and i.Pill.Shown), i.Pill and i.Pill.Cooldown or -1, tostring(i.Pill and i.Pill.Key))
