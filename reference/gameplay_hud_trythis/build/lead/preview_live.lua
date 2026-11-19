-- preview_live.lua (lead, 2026-10-19): the Trythis template drawn in Edit with GameplayHUDNew (+ Trythis) stepping a
-- fake 10 v 10 round. The first call sets it up and steps to `_G.TrythisLiveTo` s (default 3); later calls with
-- `_G.TrythisLiveCmd` run a command (scores / splat / hit / grenade / map / pad / to) and step on.
-- Close: game.StarterGui:FindFirstChild("TrythisLive_tmp"):Destroy(); _G.TrythisLive = nil
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local L = _G.TrythisLive
if L == nil then
	local FreshRequire = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
	local loader = FreshRequire.new()
	local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
	local MatchHudFolder = Controllers.UIController.MatchHud
	local HudNew = loader:Require(MatchHudFolder.Screens.GameplayHUDNew)
	local Store = loader:Require(MatchHudFolder.Store)
	local HudMotion = loader:Require(MatchHudFolder.HudMotion)
	local Keys = loader:Require(ReplicatedStorage.Shared.Types.Keys)
	local ATTR = Keys.CombatantAttributes
	local store = Store.new()
	store:SetTeam(1, "Pink", Color3.fromRGB(255, 5, 223))
	store:SetTeam(2, "Lime", Color3.fromRGB(162, 240, 12))
	local avatars = { 1, 156, 261, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19 }
	for id = 1, 20 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id <= 10 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, (id * 7) % 13)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
		store:ApplyAttribute(id, ATTR.Alive, true)
		pcall(function()
			store:ApplyAttribute(id, ATTR.UserId, avatars[id])
		end)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	store:ApplyAttribute(1, ATTR.WeaponPrimary, "InkShotgun")
	store:ApplyAttribute(1, ATTR.WeaponSecondary, "InkPistol")
	store:ApplyAttribute(1, ATTR.WeaponUtility, "InkGrenade")
	store:ApplyAttribute(1, ATTR.ActiveSlot, 1)
	store:ApplyAttribute(1, ATTR.SpecialId, "TidalSlam")
	local s0 = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = s0 + 137.5, Overtime = false, Data = { ScoreLimit = 100 } })
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 43 }, { Id = 2, Score = 38 } }, Combatants = {} })
	local old = game.StarterGui:FindFirstChild("TrythisLive_tmp")
	if old then
		old:Destroy()
	end
	local gui = game.StarterGui.UI.Drafts.GameplayHUDScreen_Trythis:Clone()
	gui.Name = "TrythisLive_tmp"
	gui.Archivable = false
	gui.DisplayOrder = 1000
	gui.Enabled = true
	local scaler = gui:FindFirstChild("Scaler")
	if scaler then
		scaler:Destroy()
	end
	gui.Parent = game.StarterGui
	task.wait()
	local size = gui.AbsoluteSize
	local f = math.min(size.X / 1920, size.Y / 1080)
	for _, d in gui:GetDescendants() do
		if d:IsA("UIStroke") and d:GetAttribute("BaseThickness") then
			d.Thickness = math.max(d:GetAttribute("BaseThickness") * f, 0.75)
		elseif d.ClassName == "UIShadow" then
			local o = d:GetAttribute("BaseOffset")
			if typeof(o) == "Vector2" then
				(d :: any).Offset = UDim2.fromOffset(math.round(o.X * f), math.round(o.Y * f))
			end
		end
	end
	local motion = HudMotion.new()
	motion:Intro(0)
	local actions = setmetatable({}, { __index = function()
		return function() end
	end })
	local hud = HudNew.new({ Gui = gui, Store = store, Actions = actions, Motion = motion })
	L = { Hud = hud, Store = store, Gui = gui, T = 0, S0 = s0, ATTR = ATTR, Device = "KeyboardMouse", MapOpen = false, Tone = "Idle" }
	_G.TrythisLive = L
end
local function step(to: number)
	while L.T < to - 1e-6 do
		L.T += 1 / 60
		L.Hud:Step({ Dt = 1 / 60, Now = L.T, ServerNow = L.S0 + L.T, Device = L.Device }, { Visible = true, MapOpen = L.MapOpen, BoardOpen = false, LobbyTone = L.Tone })
	end
end
local cmd = _G.TrythisLiveCmd
_G.TrythisLiveCmd = nil
local to = _G.TrythisLiveTo or 3
_G.TrythisLiveTo = nil
if cmd ~= nil then
	local kind, a, b = cmd[1], cmd[2], cmd[3]
	if kind == "scores" then
		L.Store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = a }, { Id = 2, Score = b } }, Combatants = {} })
	elseif kind == "splat" then
		L.Store:ApplyAttribute(a, L.ATTR.Alive, false)
	elseif kind == "back" then
		L.Store:ApplyAttribute(a, L.ATTR.Alive, true)
	elseif kind == "hit" then
		L.Store:ApplyAttribute(a, L.ATTR.HP, b)
	elseif kind == "grenade" then
		L.Store:ApplyAttribute(1, "GrenadeLockedUntil", L.S0 + L.T + 10)
	elseif kind == "map" then
		L.MapOpen = a
	elseif kind == "pad" then
		L.Device = if a then "Gamepad" else "KeyboardMouse"
	elseif kind == "kills" then
		L.Store:ApplyAttribute(a, L.ATTR.Kills, b)
	end
	to = L.T + (cmd.dt or 1)
end
step(to)
local i = L.Hud:Inspect()
return string.format("t=%.2f time %s lead %s share %s", L.T, tostring(i.Time), tostring(i.Trythis and i.Trythis.Leading), tostring(i.Trythis and i.Trythis.Share))
