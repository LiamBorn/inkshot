-- smoke_cards.lua (2026-10-19, WeaponSlots): GameplayHUDNew (+ Trythis + Cards) on a detached copy of
-- Drafts.GameplayHUDScreen_TrythisCards with a fake store; walks W1 / W2 / W4 / W5 / W6 / W9 / touch and reports the
-- card row's Inspect plus the parts' live properties.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local FreshRequire = loadstring(game.ServerStorage.DevTools.FreshRequire.Source)()
local loader = FreshRequire.new()
local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local HudNew = loader:Require(MatchHudFolder.Screens.GameplayHUDNew)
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
local function r(x)
	return math.floor(x * 1000 + 0.5) / 1000
end

local store = Store.new()
store:SetTeam(1, "Pink", Color3.fromRGB(255, 5, 223))
store:SetTeam(2, "Lime", Color3.fromRGB(162, 240, 12))
for id = 1, 4 do
	store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
	store:ApplyAttribute(id, ATTR.TeamId, if id <= 2 then 1 else 2)
	store:ApplyAttribute(id, ATTR.HP, 200)
	store:ApplyAttribute(id, ATTR.MaxHP, 200)
	store:ApplyAttribute(id, ATTR.Alive, true)
end
store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
store:ApplyAttribute(1, ATTR.WeaponPrimary, "InkSniper")
store:ApplyAttribute(1, ATTR.WeaponSecondary, "InkPistol")
store:ApplyAttribute(1, ATTR.WeaponUtility, "InkRPG")
store:ApplyAttribute(1, ATTR.SkinSecondary, "InkPistol_Koi")
store:ApplyAttribute(1, ATTR.ActiveSlot, 1)
local s0 = Workspace:GetServerTimeNow()
store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = s0 + 120, Overtime = false, Data = { ScoreLimit = 100 } })
store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 0 }, { Id = 2, Score = 0 } }, Combatants = {} })

local source = game.StarterGui.UI.Drafts.GameplayHUDScreen_TrythisCards
local host = Instance.new("Folder")
local gui = ScreenCloner.CloneScreen(source, host)
local calls = {}
local actions = setmetatable({}, { __index = function(_, name)
	return function(...)
		table.insert(calls, name .. "(" .. table.concat({ ... }, ",") .. ")")
	end
end })
local motion = HudMotion.new()
motion:Intro(0)
local hud = HudNew.new({ Gui = gui, Store = store, Actions = actions, Motion = motion })
say("bound:", hud ~= nil, "cards:", hud ~= nil and hud._gunCards ~= nil)
local t = 0
local device = "KeyboardMouse"
local function step(n)
	for _ = 1, n do
		t += 1 / 60
		hud:Step({ Dt = 1 / 60, Now = t, ServerNow = s0 + t, Device = device }, { Visible = true, MapOpen = false, BoardOpen = false })
	end
end
local root = gui.Screen
local gs = root.GunSlots
local function cardsLine(tag)
	local i = hud:Inspect()
	local s = i.Slots or {}
	local boxes = {}
	for index = 1, 3 do
		local b = gs["Slot" .. index]
		local held = b.Held
		table.insert(boxes, string.format("S%d vis=%s P=(%.4f,%.4f) S=(%.4f,%.4f) sq=%s held=%s", index, tostring(b.Visible), b.Position.X.Scale, b.Position.Y.Scale, b.Size.X.Scale, b.Size.Y.Scale, tostring(b.Square.Visible), tostring(held.Visible)))
	end
	say(tag, "| style", i.SlotStyle, "held", s.Held, "sizes", enc(s.Sizes), "tiers", enc(s.Tiers), "titles", enc(s.Titles), "badges", enc(s.Badges), "name", s.Name, s.Tier, "reloading", s.Reloading)
	say("   ", table.concat(boxes, " | "))
	local name = gs.WeaponName
	say("    name P=", r(name.Position.X.Scale), r(name.Position.Y.Scale), "visible", name.Visible, "Legendary vis", name.Legendary.Visible, "Epic vis", name.Epic.Visible, "Epic text", name.Epic.Text.Text.Text)
end
local ok, err = pcall(function()
	step(30) -- 0.5 s: before the Weapons beat (0.7 s)
	cardsLine("t=0.5")
	step(90) -- 2 s: landed
	cardsLine("t=2.0")
	step(240) -- past the cue
	cardsLine("t=6.0")
	-- W2: switch to slot 2
	store:ApplyAttribute(1, ATTR.ActiveSlot, 2)
	step(6)
	cardsLine("switch+0.1")
	step(30)
	cardsLine("switch+0.6")
	-- W4: a reload on slot 2
	store:ApplyAttribute(1, ATTR.Reloading, true)
	store:ApplyAttribute(1, ATTR.ReloadEndsAt, s0 + t + 1.6)
	step(48)
	local fill = gs.Slot2.Held.BandFill
	say("reload+0.8: BandFill IT", r(fill.ImageTransparency), "grad", tostring(fill.UIGradient.Transparency):sub(1, 60))
	step(54)
	store:ApplyAttribute(1, ATTR.Reloading, false)
	store:ApplyAttribute(1, ATTR.ReloadEndsAt, nil)
	step(3)
	say("reload end+0.05: BandFill IT", r(fill.ImageTransparency), "pose", r(gs.Slot2.CardPose.Scale))
	step(30)
	-- W5: slot 3's gun changes while shown
	store:ApplyAttribute(1, ATTR.WeaponUtility, "InkShotgun")
	step(6)
	say("flip+0.1: Slot3 size X", r(gs.Slot3.Size.X.Scale), "title", gs.Slot3.Title.Text.Text)
	step(12)
	say("flip+0.3: Slot3 size X", r(gs.Slot3.Size.X.Scale), "title", gs.Slot3.Title.Text.Text, "tier", hud:Inspect().Slots.Tiers[3])
	step(30)
	-- (fix 2026-10-19) a gun change, then its skin one frame later: one flip, the new skin at the swap
	store:ApplyAttribute(1, ATTR.WeaponUtility, "InkRPG")
	step(1)
	store:ApplyAttribute(1, ATTR.SkinUtility, "InkRPG_GridRunner")
	local minX, swapTitle = 1, nil
	for _ = 1, 40 do
		step(1)
		minX = math.min(minX, gs.Slot3.Size.X.Scale)
		if swapTitle == nil and gs.Slot3.Title.Text.Text ~= "INK SHOTGUN" then
			swapTitle = gs.Slot3.Title.Text.Text
		end
	end
	say("double change: first title after the swap", swapTitle, "now", gs.Slot3.Title.Text.Text, "width now", r(gs.Slot3.Size.X.Scale), "min", r(minX))
	store:ApplyAttribute(1, ATTR.WeaponUtility, "InkShotgun")
	store:ApplyAttribute(1, ATTR.SkinUtility, "")
	step(40)
	-- W6: a refused press (slot 3 emptied)
	store:ApplyAttribute(1, ATTR.WeaponUtility, "")
	step(2)
	hud:SlotPressed(3, t)
	step(6)
	say("refused+0.1: Slot3 P.X", r(gs.Slot3.Position.X.Scale), "flash", r(gs.Slot3.Square.Face.Flash.BackgroundTransparency), "gloss", tostring(gs.Slot3.Badge.Gloss.ImageColor3))
	store:ApplyAttribute(1, ATTR.WeaponUtility, "InkShotgun")
	step(40)
	-- W9: gamepad
	device = "Gamepad"
	step(6)
	say("pad+0.1 badge1", gs.Slot1.Badge.Key.Text, "sizeY", r(gs.Slot1.Badge.Size.Y.Scale))
	step(20)
	cardsLine("pad+0.43")
	-- touch
	device = "Touch"
	step(5)
	say("touch: GunSlots P", tostring(gs.Position), "badge vis", gs.Slot1.Badge.Visible, "name vis", gs.WeaponName.Visible)
	device = "KeyboardMouse"
	step(5)
	-- the guns
	local views = {}
	for index = 1, 3 do
		local render = gs["Slot" .. index].Render
		local view = render:FindFirstChildWhichIsA("ViewportFrame")
		table.insert(views, string.format("S%d %s %s rot=%.1f", index, view and view.Name or "none", view and tostring(view:GetAttribute("Key")) or "", render.Rotation))
	end
	say("guns:", table.concat(views, " | "))
	say("calls", table.concat(calls, ","))
end)
if not ok then
	say("ERROR", err)
end
pcall(function()
	hud:Destroy()
end)
host:Destroy()
return table.concat(out, "\n")
