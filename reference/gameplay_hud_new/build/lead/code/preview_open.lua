-- GameplayHUDNew Edit-mode preview: an unsaved (non-archivable) copy of the draft in StarterGui, bound to the new binder
-- with a fake 5 v 5 round, stepped to a chosen state. _G.HudNewPreview = { Gui, Hud, Store, Step(n, device), Close() }.
-- ALWAYS end with code/preview_close.lua (or _G.HudNewPreview.Close()).
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local SG = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")
if _G.HudNewPreview then
	pcall(_G.HudNewPreview.Close)
end
local F = loadstring(SS.DevTools.FreshRequire.Source)().new()
local C = game.StarterPlayer.StarterPlayerScripts.Client.Controllers
local MH = C.UIController.MatchHud
local Keys = F:Require(RS.Shared.Types.Keys)
local Store = F:Require(MH.Store)
local HudNew = F:Require(MH.Screens.GameplayHUDNew)
local ATTR = Keys.CombatantAttributes
local src = SG.UI.Drafts:FindFirstChild("GameplayHUDScreen_HUDNew") or SG.UI:FindFirstChild("GameplayHUDScreen")
local gui = src:Clone()
gui.Name = "HudNewPreview"
gui.Archivable = false
for _, d in gui:GetDescendants() do
	if d:IsA("LuaSourceContainer") then
		d:Destroy()
	end
end
gui.Enabled = true
gui.DisplayOrder = 50
gui.Parent = SG
local store = Store.new()
store:SetTeam(1, "Lime", Color3.fromHex("#a6f01a"))
store:SetTeam(2, "Magenta", Color3.fromHex("#e02cd8"))
for id = 1, 12 do
	store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
	store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
	store:ApplyAttribute(id, ATTR.Kills, if id == 1 then 9 else 24 - id)
	store:ApplyAttribute(id, ATTR.HP, if id % 3 == 0 then 120 else 200)
	store:ApplyAttribute(id, ATTR.MaxHP, 200)
	store:ApplyAttribute(id, ATTR.UserId, 1)
end
store:ApplyAttribute(4, ATTR.Alive, false)
store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
for name, value in {
	[ATTR.HP] = 200, [ATTR.Ink] = 62, [ATTR.ActiveSlot] = 3, [ATTR.WeaponPrimary] = "InkShotgun",
	[ATTR.WeaponSecondary] = "InkPistol", [ATTR.WeaponUtility] = "InkRPG", [ATTR.SpecialId] = "TidalSlam",
	[ATTR.SpecialReady] = true, [ATTR.SpecialCharge] = 1,
} do
	store:ApplyAttribute(1, name, value)
end
local sn = Workspace:GetServerTimeNow()
store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "CaptureTheFlag", MapId = "TidewaterPlaza", MatchEndsAt = sn + 87.4, Overtime = false, Data = { ScoreLimit = 100 } })
store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 75 }, { Id = 2, Score = 70 } }, Combatants = {} })
local hud = HudNew.new({ Gui = gui, Store = store, Actions = {} })
local t = 0
local function step(n, device)
	for _ = 1, n do
		t += 1 / 60
		hud:Step({ Dt = 1 / 60, Now = t, ServerNow = sn + t, Device = device or "KeyboardMouse", Camera = Workspace.CurrentCamera }, { Visible = true, MapOpen = false, BoardOpen = false })
	end
end
step(60)
_G.HudNewPreview = {
	Gui = gui,
	Hud = hud,
	Store = store,
	Step = step,
	ServerNow = function()
		return sn + t
	end,
	Close = function()
		pcall(function()
			hud:Destroy()
		end)
		gui:Destroy()
		_G.HudNewPreview = nil
	end,
}
return "preview open: " .. gui:GetFullName()
