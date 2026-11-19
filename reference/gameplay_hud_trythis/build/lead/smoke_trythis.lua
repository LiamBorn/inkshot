-- smoke_trythis.lua (lead, 2026-10-19): GameplayHUDNew (+ its Trythis module) on a detached copy of
-- Drafts.GameplayHUDScreen_Trythis with a fake 10 v 10 store and the match-start cue; steps it and reports Inspect.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local FreshRequire = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = FreshRequire.new()
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local HudNew = loader:Require(MatchHudFolder.Screens.GameplayHUDNew)
local Trythis = loader:Require(MatchHudFolder.Screens.GameplayHUDNew.Trythis)
local Store = loader:Require(MatchHudFolder.Store)
local HudMotion = loader:Require(MatchHudFolder.HudMotion)
local ScreenCloner = loader:Require(Controllers.UiScreens.ScreenCloner)
local Keys = loader:Require(ReplicatedStorage.Shared.Types.Keys)
local ATTR = Keys.CombatantAttributes

local out = {}
local function say(...)
	local parts = {}
	for _, v in { ... } do
		table.insert(parts, tostring(v))
	end
	table.insert(out, table.concat(parts, " "))
end
local function enc(v)
	local ok, s = pcall(function()
		return game:GetService("HttpService"):JSONEncode(v)
	end)
	return if ok then s else tostring(v)
end

local store = Store.new()
store:SetTeam(1, "Pink", Color3.fromRGB(255, 5, 223))
store:SetTeam(2, "Lime", Color3.fromRGB(162, 240, 12))
for id = 1, 20 do
	store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
	store:ApplyAttribute(id, ATTR.TeamId, if id <= 10 then 1 else 2)
	store:ApplyAttribute(id, ATTR.Kills, (id * 7) % 13)
	store:ApplyAttribute(id, ATTR.HP, 200)
	store:ApplyAttribute(id, ATTR.MaxHP, 200)
	store:ApplyAttribute(id, ATTR.Alive, true)
end
store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
store:ApplyAttribute(1, ATTR.WeaponPrimary, "InkShotgun")
store:ApplyAttribute(1, ATTR.WeaponUtility, "InkGrenade")
store:ApplyAttribute(1, ATTR.ActiveSlot, 1)
local s0 = Workspace:GetServerTimeNow()
store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = s0 + 63.5, Overtime = false, Data = { ScoreLimit = 100 } })
store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 0 }, { Id = 2, Score = 0 } }, Combatants = {} })

local source = game.StarterGui.UI.Drafts.GameplayHUDScreen_Trythis
local host = Instance.new("Folder")
local gui = ScreenCloner.CloneScreen(source, host)
local calls = {}
local actions = setmetatable({}, { __index = function(_, name)
	return function()
		table.insert(calls, name)
	end
end })
local motion = HudMotion.new()
motion:Intro(0)
local hud = HudNew.new({ Gui = gui, Store = store, Actions = actions, Motion = motion })
say("bound:", hud ~= nil, "try:", hud ~= nil and hud._try ~= nil)
local t = 0
local function step(n, info)
	for _ = 1, n do
		t += 1 / 60
		hud:Step({ Dt = 1 / 60, Now = t, ServerNow = s0 + t, Device = (info and info.Device) or "KeyboardMouse" }, { Visible = true, MapOpen = info and info.MapOpen or false, BoardOpen = false, LobbyTone = info and info.LobbyTone })
	end
end
local ok, err = pcall(function()
	step(30)
	local i = hud:Inspect()
	say("t=0.5 Design", i.Design, "Time", i.Time, "cards", i.CardCount, "keys", i.KeyCount)
	step(150)
	i = hud:Inspect()
	local tr = i.Trythis
	say("t=3 Time", tr.Time, tr.ClockColor, "scores", enc(tr.Scores), "share", tr.Share, "lead", tr.Leading, "inset", tr.LeadInset)
	local shown = 0
	for _ in tr.Cards do shown += 1 end
	say("cards shown", shown, "Ally1", enc(tr.Cards.Ally1), "Enemy1", enc(tr.Cards.Enemy1))
	say("keys", enc(tr.Keys), "grenade", enc(tr.Grenade), "map", enc(tr.Map))
	-- the enemy scores: Leading! on the right, the feed steps down
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 3 }, { Id = 2, Score = 7 } }, Combatants = {} })
	step(60)
	tr = hud:Inspect().Trythis
	local root = gui.Screen
	say("after 3:7 scores", enc(tr.Scores), "share", tr.Share, "target", tr.ShareTarget, "lead", tr.Leading, "LeadInset attr", root.KillFeed:GetAttribute("LeadInset"), "LeadingR visible", root.LeadingR.Visible, "Leading visible", root.Leading.Visible)
	-- your team takes the lead
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 9 }, { Id = 2, Score = 7 } }, Combatants = {} })
	step(60)
	tr = hud:Inspect().Trythis
	say("after 9:7", "lead", tr.Leading, "inset", root.KillFeed:GetAttribute("LeadInset"), "L vis", root.Leading.Visible, "R vis", root.LeadingR.Visible)
	-- a teammate is splatted; an enemy is hit
	store:ApplyAttribute(2, ATTR.Alive, false)
	store:ApplyAttribute(12, ATTR.HP, 80)
	step(30)
	tr = hud:Inspect().Trythis
	local p2, p12
	for name, c in tr.Cards do
		if c.Id == 2 then p2 = name .. " " .. enc(c) end
		if c.Id == 12 then p12 = name .. " " .. enc(c) end
	end
	say("splatted", p2, "| hit enemy", p12)
	-- the grenade thrown: G cools down
	store:ApplyAttribute(1, "GrenadeLockedUntil", s0 + t + 10)
	step(60)
	say("grenade", enc(hud:Inspect().Trythis.Grenade))
	-- the clock at 0:59 is yellow
	step(30)
	say("clock", hud:Inspect().Trythis.Time, hud:Inspect().Trythis.ClockColor)
	-- the map opens and closes
	step(10, { MapOpen = true })
	say("map open", enc(hud:Inspect().Trythis.Map), "minimap visible", root.Minimap.Visible)
	step(30, { MapOpen = true })
	say("map open later", enc(hud:Inspect().Trythis.Map), "minimap visible", root.Minimap.Visible)
	step(40)
	say("map closed", enc(hud:Inspect().Trythis.Map))
	-- gamepad
	step(30, { Device = "Gamepad" })
	say("pad keys", enc(hud:Inspect().Trythis.Keys))
	-- lobby refused
	step(2, { LobbyTone = "Refused" })
	say("lobby refused ok")
	say("calls", table.concat(calls, ","))
end)
if not ok then
	say("ERROR", err)
end
pcall(function() hud:Destroy() end)
host:Destroy()
return table.concat(out, "\n")
