--!strict
-- Hud/GameplayHUDNew (2026-10-16; reference/gameplay_hud_new/PLAN.md, build/lead/CHANGES.md) — the user's Figma
-- GameplayHUDNew match HUD (965:1066) on the GameplayHUDScreen template and MatchHud.Screens.GameplayHUDNew drawing a fake
-- 5 v 5 round on a detached, script-free copy (the place is only read): the parts, the live parts kept, the 1080p layout,
-- the roster by team rank in the team inks, the held gun (110 vs 100, right edge fixed) with its name in its tier, the
-- 10 s cooldowns from SpecialLockedUntil / GrenadeLockedUntil, refused presses, Z SOON, the coin feed, the Points splat,
-- Leading!, every button and the pure helpers. The template is the live StarterGui.UI.GameplayHUDScreen while it says
-- Layout = "GameplayHUDNew" with no Design, else the parked StarterGui.UI.Drafts.GameplayHUDScreen_HUDNew.
-- (2026-10-19, reference/gameplay_hud_trythis/build/lead/CHANGES.md) "GameplayHUDNew on the Trythis template": the
-- Design = "Trythis" template (live after the swap, else Drafts.GameplayHUDScreen_Trythis) with a fake 10 v 10 round.
-- (2026-10-19, reference/gameplay_hud_trythis/build/weapons/specs_NOTES.md) the gun row checks take either row: the
-- plates where GunSlots has no SlotStyle (unchanged), the WeaponSlots cards where it says SlotStyle = "Cards" (the cards'
-- own spec is Hud/GameplayHUDCards). (2026-10-19, the user's fixes) the Trythis roster rows' RosterScale (rosterScale).
-- (2026-10-21, reference/final_gameplay_hud/build/specs/CHANGES.md) once the Final template (Design = "Final") is live,
-- the Trythis cases test the parked Drafts.GameplayHUDScreen_TrythisCards (the rollback); the Final template's own spec
-- is Hud/FinalHud.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local HudNew = require(MatchHudFolder.Screens.GameplayHUDNew)
local GameplayNew = require(MatchHudFolder.Screens.GameplayNew)
-- (2026-10-20, WeaponSlots) the card row's sizes (GameplayHUDNew.Cards: 144 / 115 since the x1.15) for its branches
local CARD_HELD, CARD_IDLE = 144, 115
do
	local module = MatchHudFolder.Screens.GameplayHUDNew:FindFirstChild("Cards")
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, value = pcall(require, module)
		if ok and type(value) == "table" and type(value.HeldSize) == "number" and type(value.Idle) == "number" then
			CARD_HELD, CARD_IDLE = value.HeldSize, value.Idle
		end
	end
end
local Store = require(MatchHudFolder.Store)
local Ui = require(MatchHudFolder.Ui)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)

local ATTR = Keys.CombatantAttributes
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")
local DW, DH = 1920, 1080

-- (2026-10-19) the GameplayHUDNew template without Design: the live one until the Trythis swap, then the parked
-- StarterGui.UI.Drafts.GameplayHUDScreen_HUDNew (the Trythis template keeps Layout = "GameplayHUDNew")
local function template(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local live = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Layout") == "GameplayHUDNew" and live:GetAttribute("Design") == nil then
		return live
	end
	local ui = StarterGui:FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_HUDNew") else nil
	return if draft ~= nil and draft:IsA("ScreenGui") then draft else nil
end
-- (2026-10-19) the Trythis template: the live one once it says Design = "Trythis", else the draft
-- (2026-10-21, FinalGameplayHUD) after the Final swap: the parked Drafts.GameplayHUDScreen_TrythisCards (the rollback)
local function trythisTemplate(): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local live = if folder ~= nil then folder:FindFirstChild("GameplayHUDScreen") else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Design") == "Trythis" then
		return live
	end
	local ui = StarterGui:FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	for _, name in { "GameplayHUDScreen_TrythisCards", "GameplayHUDScreen_Trythis" } do
		local draft = if drafts ~= nil then drafts:FindFirstChild(name) else nil
		if draft ~= nil and draft:IsA("ScreenGui") and draft:GetAttribute("Design") == "Trythis" then
			return draft
		end
	end
	return nil
end

type Rect = { x: number, y: number, w: number, h: number }
local function rectOf(g: Instance, screen: Instance): Rect
	if g == screen or not g:IsA("GuiObject") then
		return { x = 0, y = 0, w = DW, h = DH }
	end
	local gui = g :: GuiObject
	local p = rectOf(gui.Parent :: Instance, screen)
	local w = gui.Size.X.Scale * p.w + gui.Size.X.Offset
	local h = gui.Size.Y.Scale * p.h + gui.Size.Y.Offset
	return {
		x = p.x + gui.Position.X.Scale * p.w + gui.Position.X.Offset - gui.AnchorPoint.X * w,
		y = p.y + gui.Position.Y.Scale * p.h + gui.Position.Y.Offset - gui.AnchorPoint.Y * h,
		w = w,
		h = h,
	}
end
-- (2026-10-16) Leading! at the outer end of a team's roster: the badge's centre X / Y (screen scale) next to `card`
local function leadSpotOf(card: Instance, lead: Instance, side: number, screen: Instance): (number, number)
	local cg, lg, sg = card :: GuiObject, lead :: GuiObject, screen :: GuiObject
	if cg.AbsoluteSize.X > 1 and sg.AbsoluteSize.X > 1 and lg.AbsoluteSize.X > 1 then
		-- laid out (the copy may be drawn at Studio's viewport): the real boxes, as the binder reads them
		local function poseOf(g: Instance): number
			local u = g:FindFirstChild("HudNewPose")
			return if u ~= nil and u:IsA("UIScale") then math.max(u.Scale, 0.05) else 1
		end
		local cs, ls = poseOf(cg), poseOf(lg)
		local k = cg.AbsoluteSize.Y / cs / 147
		local centreX = cg.AbsolutePosition.X + cg.AbsoluteSize.X / 2
		local cardW = cg.AbsoluteSize.X / cs
		local edge = if side == 1 then centreX - cardW / 2 else centreX + cardW / 2
		local cx = HudNew.leadSpot(side, edge, lg.AbsoluteSize.X / ls, HudNew.LeadOverlap * k)
		local cy = cg.AbsolutePosition.Y + cg.AbsoluteSize.Y / 2
		return (cx - sg.AbsolutePosition.X) / sg.AbsoluteSize.X, (cy - sg.AbsolutePosition.Y) / sg.AbsoluteSize.Y
	end
	local c = rectOf(card, screen)
	local l = rectOf(lead, screen)
	local edge = if side == 1 then c.x else c.x + c.w
	return HudNew.leadSpot(side, edge, l.w, HudNew.LeadOverlap) / 1920, (c.y + c.h / 2) / 1080
end
local function overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w - 0.5 and b.x < a.x + a.w - 0.5 and a.y < b.y + b.h - 0.5 and b.y < a.y + a.h - 0.5
end

-- 10 participants (5 v 5); the viewer is id 1 (team 1); id 3 (team 1) is splatted; scores 70 : 75
local function world(): any
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", MAGENTA)
	for id = 1, 10 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, if id == 1 then 4 else 20 - id)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
	end
	store:ApplyAttribute(3, ATTR.Alive, false)
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	for name, value in {
		[ATTR.HP] = 128,
		[ATTR.Ink] = 62,
		[ATTR.ActiveSlot] = 1,
		[ATTR.WeaponPrimary] = "InkShotgun",
		[ATTR.WeaponSecondary] = "InkPistol",
		[ATTR.WeaponUtility] = "InkGrenade",
		[ATTR.SpecialId] = "TidalSlam",
		[ATTR.SpecialReady] = true,
		[ATTR.SpecialCharge] = 1,
	} :: { [string]: any } do
		store:ApplyAttribute(1, name, value)
	end
	local now = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = now + 8.4, Overtime = false, Data = { ScoreLimit = 100 } })
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 70 }, { Id = 2, Score = 75 } }, Combatants = {} })
	return store
end

type Rig = { Host: Folder, Gui: ScreenGui, Root: Instance, Store: any, Hud: any, Calls: { string }, T: number, S0: number }
local function rig(): Rig?
	local source = template()
	if source == nil then
		return nil
	end
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(source, host)
	if gui == nil then
		host:Destroy()
		return nil
	end
	local calls: { string } = {}
	local actions = setmetatable({}, {
		__index = function(_, name: string)
			return function(...)
				local parts = {}
				for _, v in { ... } do
					table.insert(parts, tostring(v))
				end
				table.insert(calls, name .. "(" .. table.concat(parts, ",") .. ")")
			end
		end,
	})
	local store = world()
	local hud = HudNew.new({ Gui = gui, Store = store, Actions = actions :: any })
	return { Host = host, Gui = gui, Root = gui:FindFirstChild("Screen") :: Instance, Store = store, Hud = hud, Calls = calls, T = 0, S0 = Workspace:GetServerTimeNow() }
end
local function step(r: Rig, n: number, device: string?)
	for _ = 1, n do
		r.T += 1 / 60
		r.Hud:Step({ Dt = 1 / 60, Now = r.T, ServerNow = r.S0 + r.T, Device = device or "KeyboardMouse", Camera = Workspace.CurrentCamera }, { Visible = true, MapOpen = false, BoardOpen = false })
	end
end
local function done(r: Rig)
	r.Hud:Destroy()
	r.Host:Destroy()
end

-- (2026-10-19) 20 participants (10 v 10); the viewer is id 1 (team 1, 7 kills); scores 0 : 0; the clock at 1:03.5
local function world10(): any
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", MAGENTA)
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
	local now = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = now + 63.5, Overtime = false, Data = { ScoreLimit = 100 } })
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 0 }, { Id = 2, Score = 0 } }, Combatants = {} })
	return store
end
-- (2026-10-19, the roster scale) world10's round with `perSide` players a team (ids 1 .. perSide in team 1)
local function worldTeams(perSide: number): any
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", MAGENTA)
	for id = 1, 2 * perSide do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id <= perSide then 1 else 2)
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
	local now = Workspace:GetServerTimeNow()
	store:OnMatchState({ MatchId = "m1", Phase = "Playing", ModeId = "TeamDeathmatch", MapId = "TidewaterPlaza", MatchEndsAt = now + 63.5, Overtime = false, Data = { ScoreLimit = 100 } })
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 0 }, { Id = 2, Score = 0 } }, Combatants = {} })
	return store
end
local function trythisRig(store: any?): Rig?
	local source = trythisTemplate()
	if source == nil then
		return nil
	end
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(source, host)
	if gui == nil then
		host:Destroy()
		return nil
	end
	local calls: { string } = {}
	local actions = setmetatable({}, {
		__index = function(_, name: string)
			return function()
				table.insert(calls, name)
			end
		end,
	})
	store = store or world10()
	local HudMotion = require(MatchHudFolder.HudMotion) :: any
	local motion = HudMotion.new()
	motion:Intro(0)
	local hud = HudNew.new({ Gui = gui, Store = store, Actions = actions :: any, Motion = motion })
	return { Host = host, Gui = gui, Root = gui:FindFirstChild("Screen") :: Instance, Store = store, Hud = hud, Calls = calls, T = 0, S0 = Workspace:GetServerTimeNow() }
end
local function stepT(r: Rig, n: number, info: { [string]: any }?)
	local i = info or {}
	for _ = 1, n do
		r.T += 1 / 60
		r.Hud:Step({ Dt = 1 / 60, Now = r.T, ServerNow = r.S0 + r.T, Device = i.Device or "KeyboardMouse", Camera = Workspace.CurrentCamera }, { Visible = true, MapOpen = i.MapOpen == true, BoardOpen = false, LobbyTone = i.LobbyTone })
	end
end

return function(t: TestKit.Context)
	t.describe("GameplayHUDNew", function()
		t.it("has the Figma parts and the live parts the other binders read; every anchor at 0.5, 0.5", function()
			local gui = template()
			if gui == nil then
				t.fail("no GameplayHUDNew template (live or Drafts.GameplayHUDScreen_HUDNew)")
				return
			end
			t.expect(gui:GetAttribute("Layout")).toBe("GameplayHUDNew")
			t.expect(gui:GetAttribute("Redesign")).toBe(true) -- MatchHud's hudFeedback (crosshair tint) needs it
			local screen = gui:FindFirstChild("Screen") :: Instance
			for _, path in {
				"AllyPoints.Score", "EnemyPoints.Score", "Top.Score.Clock.Time", "Top.Ally.Ally6.Splat.Well.Avatar", "Top.Enemy.Enemy6.HP.Trail",
				"Leading.Bg", "CoinFeed.Line1.Text", "CoinFeed.Line2.Icon.Art", "Player.Track", "Player.Trail", "Player.Fill", "Player.Cur",
				"GunSlots.Slot3.Render", "GunSlots.WeaponName.Legendary.Text", "Abilities.AbilityX.Clip.Liquid.Cooldown",
				"Abilities.AbilityG.Clip.Liquid.Wave.Bump7", "Abilities.AbilityZ.Icon", "Abilities.AbilityX.Names.Rare.Bar", "KeyBar.EmoteBtn.Keycap.Key",
				"KeyBar.MenuBtn.Label", "Version.Label", "Countdown.Number", "Countdown.Ring", "Callout.Team", "Callout.Rest",
				"IncomingShot.Indicator", "SpecialPrompt", "KillBanner", "KillFeed", "Minimap", "Crosshair", "EnemyInkBorder", "ModeLabel", "Actions",
			} do
				if Ui.find(screen, path) == nil then
					t.fail("missing " .. path)
				end
			end
			for _, path in { "Controls", "Top.GameInfo", "Player.MapCard", "WeaponName", "Callout.Label" } do
				t.expect(Ui.find(screen, path)).toBeNil()
			end
			-- (2026-10-19, WeaponSlots) the gun row: the plates' number row, or (GunSlots.SlotStyle = "Cards") each card's
			-- faces, title and key badge, and no number row
			local cardRow = (Ui.find(screen, "GunSlots") :: Instance):GetAttribute("SlotStyle") == "Cards"
			local gunParts = if cardRow
				then { "GunSlots.Slot3.Square.Face.Band", "GunSlots.Slot3.Held.BandFill", "GunSlots.Slot3.Title.Text", "GunSlots.Slot3.Badge.Key" }
				else { "GunSlots.Numbers.Num3" }
			for _, path in gunParts do
				if Ui.find(screen, path) == nil then
					t.fail("missing " .. path)
				end
			end
			if cardRow then
				t.expect(Ui.find(screen, "GunSlots.Numbers")).toBeNil()
			end
			-- (2026-10-16, user) the arc wears the shooter's team ink: tinted shading + an untinted Shine (its gloss)
			local indicator = Ui.find(screen, "IncomingShot.Indicator") :: Instance
			t.expect(indicator:GetAttribute("NoTint")).toBe(false)
			t.expect(Ui.find(indicator, "Shine") ~= nil).toBe(true)
			local off = 0
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") and (d.AnchorPoint.X ~= 0.5 or d.AnchorPoint.Y ~= 0.5) then
					off += 1
				end
			end
			t.expect(off).toBe(0)
			for _, name in { "BoardBtn", "MeleeBtn", "EmoteBtn", "MenuBtn" } do
				t.expect((Ui.find(screen, "KeyBar." .. name) :: Instance):IsA("GuiButton")).toBe(true)
			end
		end)

		t.it("at 1920 x 1080 the live parts clear the new ones (kill feed under the pink roster, map above the HP bar)", function()
			local gui = template()
			if gui == nil then
				t.fail("no GameplayHUDNew template")
				return
			end
			local screen = gui:FindFirstChild("Screen") :: Instance
			local feed = rectOf(screen:FindFirstChild("KillFeed") :: Instance, screen)
			local top = rectOf(screen:FindFirstChild("Top") :: Instance, screen)
			local map = rectOf(screen:FindFirstChild("Minimap") :: Instance, screen)
			local bar = rectOf((screen :: any).Player.Track, screen)
			local enemyPoints = rectOf(screen:FindFirstChild("EnemyPoints") :: Instance, screen)
			t.expect(feed.y >= top.y + top.h - 0.5).toBe(true)
			t.expect(overlaps(feed, enemyPoints)).toBe(false)
			t.expect(map.y + map.h <= bar.y + 1.5).toBe(true) -- (the Figma card touches the bar: 0.9 px)
			t.expect(overlaps(rectOf(screen:FindFirstChild("GunSlots") :: Instance, screen), rectOf(screen:FindFirstChild("KeyBar") :: Instance, screen))).toBe(false)
			t.expect(overlaps(rectOf(screen:FindFirstChild("Abilities") :: Instance, screen), rectOf(screen:FindFirstChild("GunSlots") :: Instance, screen))).toBe(false)
		end)

		t.it("draws the round: clock red in the last 10 s, 5 + 5 cards by team rank in the team inks, Points, Leading!", function()
			local r = rig()
			if r == nil or r.Hud == nil then
				t.fail("no template / binder")
				return
			end
			step(r, 30)
			local i = r.Hud:Inspect()
			t.expect(i.Design).toBe("GameplayHUDNew")
			t.expect(i.CardCount).toBe(12)
			t.expect(i.ClockColor).toBe("ff4b4b")
			t.expect(i.Cards.Ally5 and i.Cards.Ally5.Local).toBe(true) -- the viewer (4 kills) keeps the last shown slot
			t.expect(i.Cards.Ally1.Kills).toBe(17)
			t.expect(i.Cards.Ally1.Grey > 0.5).toBe(true) -- id 3 is splatted
			t.expect(i.Cards.Ally6).toBeNil() -- 5 v 5: the outermost card stays empty
			t.expect(i.Cards.Enemy1.Ink).toBe(MAGENTA:ToHex())
			t.expect(i.Points[1].Score).toBe(70)
			t.expect(i.Points[2].Score).toBe(75)
			t.expect(i.Points[1].Ink).toBe(LIME:ToHex())
			t.expect(i.Leading).toBe(2)
			-- (2026-10-16, user) Leading! at the outer end of the leading team's roster: past its last shown card (5v5: #5)
			local root0 = r.Root :: any
			local lead = root0.Leading
			step(r, 1)
			local ex, ey = leadSpotOf(root0.Top.Enemy.Enemy5, lead, 2, root0)
			t.expect(lead.Position.X.Scale).toBeCloseTo(ex, 0.001)
			t.expect(lead.Position.Y.Scale).toBeCloseTo(ey, 0.001)
			t.expect(lead.Position.X.Scale > 0.8).toBe(true) -- the right end of the bar
			-- a score: the splat sprays 8 droplets, the lead changes side
			r.Store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 80 }, { Id = 2, Score = 75 } }, Combatants = {} })
			step(r, 3)
			i = r.Hud:Inspect()
			t.expect(i.Points[1].Score).toBe(80)
			t.expect(i.Points[1].Spray).toBe(8)
			t.expect(i.Leading).toBe(1)
			local ax, ay = leadSpotOf(root0.Top.Ally.Ally5, lead, 1, root0)
			t.expect(lead.Position.X.Scale).toBeCloseTo(ax, 0.001)
			t.expect(lead.Position.Y.Scale).toBeCloseTo(ay, 0.001)
			t.expect(lead.Position.X.Scale < 0.2).toBe(true) -- the left end of the bar
			step(r, 60)
			t.expect(r.Hud:Inspect().Points[1].Spray).toBe(0)
			done(r)
		end)

		t.it("the held gun is 110 (a card 144), the others 100 (a card 115; right edge fixed), its name in its tier; numbers / badges sit on top", function()
			local r = rig()
			if r == nil or r.Hud == nil then
				t.fail("no template / binder")
				return
			end
			-- (2026-10-19, WeaponSlots) a card row (GunSlots.SlotStyle = "Cards"): the held card is Cards.HeldSize (144) and
			-- the row's right edge is 545 of GunSlots' 553 design px; key badges instead of the number row
			local cardRow = (r.Root :: any).GunSlots:GetAttribute("SlotStyle") == "Cards"
			local held, idle = if cardRow then CARD_HELD else 110, if cardRow then CARD_IDLE else 100
			step(r, 40)
			local i = r.Hud:Inspect()
			t.expect(i.Slots.Held).toBe(1)
			t.expect(i.Slots.Sizes[1]).toBeCloseTo(held, 0.5)
			t.expect(i.Slots.Sizes[3]).toBeCloseTo(idle, 0.5)
			t.expect(i.Slots.Name).toBe("Ink Shotgun")
			t.expect(i.Slots.Tier).toBe("Rare")
			r.Store:ApplyAttribute(1, ATTR.ActiveSlot, 3)
			r.Store:ApplyAttribute(1, ATTR.WeaponUtility, "InkRPG")
			step(r, 40)
			i = r.Hud:Inspect()
			t.expect(i.Slots.Sizes[3]).toBeCloseTo(held, 0.5)
			t.expect(i.Slots.Sizes[1]).toBeCloseTo(idle, 0.5)
			t.expect(i.Slots.Name).toBe("Ink RPG")
			t.expect(i.Slots.Tier).toBe("Legendary")
			local root = r.Root :: any
			local s3 = root.GunSlots.Slot3
			if cardRow then
				-- the cards' right edge 545 / 553 design px of GunSlots, bottom on its bottom; each badge above its faces
				t.expect((s3.Position.X.Scale + s3.Size.X.Scale / 2) * 553).toBeCloseTo(545, 0.5)
				t.expect(s3.Position.Y.Scale + s3.Size.Y.Scale / 2).toBeCloseTo(1, 0.005)
				t.expect(s3.Badge.ZIndex > s3.Square.ZIndex and s3.Badge.ZIndex > s3.Held.ZIndex).toBe(true)
			else
				-- right edge of the row = GunSlots' right edge; bottom edge = its bottom
				t.expect(s3.Position.X.Scale + s3.Size.X.Scale / 2).toBeCloseTo(1, 0.005)
				t.expect(s3.Position.Y.Scale + s3.Size.Y.Scale / 2).toBeCloseTo(1, 0.005)
				t.expect(root.GunSlots.Numbers.ZIndex > root.GunSlots.Slot3.ZIndex).toBe(true)
			end
			-- the visible tier state only
			t.expect(root.GunSlots.WeaponName.Legendary.Visible).toBe(true)
			t.expect(root.GunSlots.WeaponName.Rare.Visible).toBe(false)
			-- (2026-10-16, user) the glow sits centred under the words, the text's width + the blur margin (once laid out)
			task.wait()
			step(r, 2)
			local state = root.GunSlots.WeaponName.Legendary
			local main = state.Text:FindFirstChild("Text") :: TextLabel
			local bar = state.Bar :: ImageLabel
			if state.AbsoluteSize.X > 1 and main.TextBounds.X > 0 then
				local textRight = main.AbsolutePosition.X + main.AbsoluteSize.X
				local textCentre = textRight - main.TextBounds.X / 2
				local barCentre = bar.AbsolutePosition.X + bar.AbsoluteSize.X / 2
				t.expect(math.abs(barCentre - textCentre) < 2).toBe(true)
				local pad = 16 * state.AbsoluteSize.Y / 29
				t.expect(math.abs(bar.AbsoluteSize.X - (main.TextBounds.X + 2 * pad)) < 2).toBe(true)
			end
			done(r)
		end)

		t.it("(playtest) at 2 fps the slots stay finite and settle; texts dimmed mid-fade come back to their authored look", function()
			local r = rig()
			if r == nil or r.Hud == nil then
				t.fail("no template / binder")
				return
			end
			local root = r.Root :: any
			-- a fade-in in progress: every text at 1 (UiScreens' transitions) when the first Step runs
			for _, d in root:GetDescendants() do
				if d:IsA("TextLabel") then
					d.TextTransparency = 1
				end
			end
			r.Store:ApplyAttribute(1, ATTR.ActiveSlot, 2)
			for _ = 1, 20 do
				r.T += 0.5
				r.Hud:Step({ Dt = 0.5, Now = r.T, ServerNow = r.S0 + r.T, Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }, { Visible = true, MapOpen = false, BoardOpen = false })
			end
			local i = r.Hud:Inspect()
			for index = 1, 3 do
				t.expect(i.Slots.Sizes[index] == i.Slots.Sizes[index]).toBe(true)
			end
			t.expect(i.Slots.Sizes[2]).toBeCloseTo(if root.GunSlots:GetAttribute("SlotStyle") == "Cards" then CARD_HELD else 110, 0.5) -- (2026-10-19) a card: Cards.HeldSize
			local slot = root.GunSlots.Slot2
			t.expect(math.abs(slot.Position.X.Scale) < 2 and math.abs(slot.Size.X.Scale) < 2).toBe(true)
			local key = root.Abilities.AbilityX.Key
			local label = if key:IsA("TextLabel") then key else key:FindFirstChild("Text")
			t.expect(label.TextTransparency).toBe(0)
			done(r)
		end)

		t.it("10 s cooldowns from the ServerTime attributes; a press while cooling or on Z (SOON) is refused", function()
			local r = rig()
			if r == nil or r.Hud == nil then
				t.fail("no template / binder")
				return
			end
			step(r, 10)
			local i = r.Hud:Inspect()
			t.expect(i.Abilities.X.Locked).toBe(false)
			t.expect(i.Abilities.X.Tier).toBe("Rare")
			t.expect(i.Abilities.G.Item).toBe("InkGrenade")
			t.expect(i.Abilities.Z.Soon).toBe(true)
			t.expect(i.Abilities.Z.Count).toBe("SOON")
			-- ready: a click uses it
			local root = r.Root :: any
			Ui.Fx.Activate(root.Abilities.AbilityX)
			Ui.Fx.Activate(root.Abilities.AbilityG)
			Ui.Fx.Activate(root.Abilities.AbilityZ)
			task.wait()
			t.expect(table.find(r.Calls, "Special()") ~= nil).toBe(true)
			t.expect(table.find(r.Calls, "Grenade()") ~= nil).toBe(true)
			-- used: 10 s on X, 6 s left on G
			r.Store:ApplyAttribute(1, ATTR.SpecialLockedUntil, r.S0 + r.T + 10)
			r.Store:ApplyAttribute(1, "GrenadeLockedUntil", r.S0 + r.T + 6)
			step(r, 15)
			i = r.Hud:Inspect()
			t.expect(i.Abilities.X.Locked).toBe(true)
			t.expect(i.Abilities.X.Count).toBe("10")
			t.expect(i.Abilities.X.Level).toBeCloseTo(0.975, 0.03)
			t.expect(i.Abilities.G.Count).toBe("6")
			t.expect(i.Abilities.G.Level).toBeCloseTo(0.575, 0.03)
			table.clear(r.Calls)
			Ui.Fx.Activate(root.Abilities.AbilityX)
			task.wait()
			t.expect(#r.Calls).toBe(0) -- refused: nothing fires
			step(r, 60 * 7)
			i = r.Hud:Inspect()
			t.expect(i.Abilities.G.Locked).toBe(false)
			t.expect(i.Abilities.X.Count).toBe("3")
			done(r)
		end)

		t.it("the coin feed (live amounts), the HP bar's trail, the key hints per device and every button", function()
			local r = rig()
			if r == nil or r.Hud == nil then
				t.fail("no template / binder")
				return
			end
			step(r, 5)
			r.Hud:OnReward({ { Kind = "Splat", Amount = 5 }, { Kind = "Headshot", Amount = 3 } }, r.T)
			step(r, 5)
			local i = r.Hud:Inspect()
			t.expect(i.Coins[1]).toBe("[+3 Coins] Headshot")
			t.expect(i.Coins[2]).toBe("[+5 Coins] Kill")
			step(r, 60 * 4)
			t.expect(#r.Hud:Inspect().Coins).toBe(0)
			r.Store:ApplyAttribute(1, ATTR.HP, 40)
			step(r, 5)
			i = r.Hud:Inspect()
			t.expect(i.Hp.Fraction).toBeCloseTo(0.2, 0.001)
			t.expect(i.Hp.Trail > i.Hp.Shown).toBe(true)
			t.expect(i.Hp.Low).toBe(true)
			t.expect(i.Keys.MenuBtn.Text).toBe("K")
			t.expect(i.Keys.EmoteBtn.Word).toBe("Emote")
			step(r, 2, "Gamepad")
			t.expect(r.Hud:Inspect().Keys.BoardBtn.Visible).toBe(false) -- no pad button for the board
			local root = r.Root :: any
			table.clear(r.Calls)
			for _, b in { root.GunSlots.Slot2, root.KeyBar.BoardBtn, root.KeyBar.MeleeBtn, root.KeyBar.EmoteBtn, root.KeyBar.MenuBtn } do
				Ui.Fx.Activate(b)
			end
			task.wait()
			t.expect(table.concat(r.Calls, " ")).toBe("Slot(2) Board() Melee() Emote() Settings()")
			step(r, 2, "Touch")
			t.expect(root.GunSlots.WeaponName.Visible).toBe(false)
			local cardRow = root.GunSlots:GetAttribute("SlotStyle") == "Cards"
			if cardRow then
				-- (2026-10-19, WeaponSlots) a card row sits left of TouchSlots so its cards are centred: by their centre's
				-- distance from the box's, at the box's on-screen width (a detached copy has none: TouchSlots itself)
				local s1, s3 = root.GunSlots.Slot1, root.GunSlots.Slot3
				local centre = ((s1.Position.X.Scale - s1.Size.X.Scale / 2) + (s3.Position.X.Scale + s3.Size.X.Scale / 2)) / 2
				local spot = HudNew.TouchSlots
				local shift = (centre - 0.5) * root.GunSlots.AbsoluteSize.X
				t.expect(root.GunSlots.Position).toEqual(UDim2.new(spot.X.Scale, spot.X.Offset - math.floor(shift + 0.5), spot.Y.Scale, spot.Y.Offset))
			else
				t.expect(root.GunSlots.Position).toEqual(HudNew.TouchSlots)
			end
			-- (2026-10-19, WeaponSlots) no keys on touch: the plates' numbers / the cards' badges hide
			for index = 1, 3 do
				local key = Ui.find(root, if cardRow then "GunSlots.Slot" .. index .. ".Badge" else "GunSlots.Numbers.Num" .. index)
				t.expect(key ~= nil and (key :: GuiObject).Visible).toBe(false)
			end
			done(r)
		end)

		t.it("(user) the HP bar is Figma's 1042:600 in the old bar's box: native pills, the fill shrinks with its round end", function()
			local gui = template()
			if gui == nil then
				t.fail("no GameplayHUDNew template")
				return
			end
			local screen = gui:FindFirstChild("Screen") :: Instance
			local track = Ui.find(screen, "Player.Track") :: GuiObject
			local fill = Ui.find(screen, "Player.Fill") :: GuiObject
			local bar = rectOf(track, screen)
			-- (fix 8) in the old picture bar's box: 400 x 50 at (14, 971) with the 2.5 px outline, so the pill is 395 x 45
			for key, want in { x = 16.5, y = 973.5, w = 395, h = 45 } do
				t.expect((bar :: any)[key]).toBeCloseTo(want, 0.6)
			end
			local outline = track:FindFirstChildOfClass("UIStroke") :: UIStroke
			t.expect(outline:GetAttribute("BaseThickness")).toBe(2.5)
			t.expect(bar.x - 2.5).toBeCloseTo(14, 0.6)
			t.expect(bar.w + 5).toBeCloseTo(400, 0.6)
			for _, part in { track, fill, Ui.find(screen, "Player.Trail") :: GuiObject } do
				t.expect(part:IsA("Frame")).toBe(true)
				local corner = part:FindFirstChildOfClass("UICorner")
				t.expect(corner ~= nil and corner.CornerRadius.Scale).toBe(0.5)
			end
			local paint = fill:FindFirstChildOfClass("UIGradient") :: UIGradient
			t.expect(paint.Rotation).toBe(90)
			t.expect(paint.Color.Keypoints[1].Value:ToHex()).toBe("dafa19")
			t.expect(paint.Color.Keypoints[2].Value:ToHex()).toBe("6af105")
			local rim = fill:FindFirstChildOfClass("UIStroke") :: UIStroke
			t.expect(rim.BorderStrokePosition).toBe(Enum.BorderStrokePosition.Inner)
			t.expect(rim.Transparency).toBeCloseTo(0.6, 0.001)
			t.expect((track:FindFirstChildOfClass("UIStroke") :: UIStroke).BorderStrokePosition).toBe(Enum.BorderStrokePosition.Outer)
			local top, bottom = HudNew.fillColors(1)
			t.expect(top:ToHex()).toBe("dafa19")
			t.expect(bottom:ToHex()).toBe("6af105")
			local lowTop = HudNew.fillColors(0.1)
			t.expect(lowTop.R > lowTop.G).toBe(true) -- red at 10 %

			local r = rig()
			if r == nil or r.Hud == nil then
				t.fail("no template / binder")
				return
			end
			step(r, 90)
			r.Store:ApplyAttribute(1, ATTR.HP, 100)
			step(r, 3)
			local i = r.Hud:Inspect()
			t.expect(i.Hp.Native).toBe(true)
			t.expect(i.Hp.Width).toBeCloseTo(0.5, 0.001)
			local root = r.Root :: any
			local liveFill, liveTrack = root.Player.Fill, root.Player.Track
			local function left(g: GuiObject): number
				return g.Position.X.Scale - g.Size.X.Scale * g.AnchorPoint.X
			end
			t.expect(left(liveFill)).toBeCloseTo(left(liveTrack), 1e-4) -- shrinks toward its left end
			t.expect(liveFill:FindFirstChildOfClass("UICorner").CornerRadius.Scale).toBe(0.5) -- the round end stays
			local halfTop = HudNew.fillColors(0.5)
			t.expect((liveFill:FindFirstChildOfClass("UIGradient") :: UIGradient).Color.Keypoints[1].Value:ToHex()).toBe(halfTop:ToHex())
			t.expect(root.Player.Trail.Size.X.Scale > liveFill.Size.X.Scale).toBe(true) -- the hit trail drains after
			done(r)
		end)

		t.it("leaves nothing behind and binds nothing on the parked GameplayNew template", function()
			local r = rig()
			if r == nil or r.Hud == nil then
				t.fail("no template / binder")
				return
			end
			step(r, 20)
			r.Hud:OnReward({ { Kind = "Splat", Amount = 5 } }, r.T)
			r.Store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 80 }, { Id = 2, Score = 75 } }, Combatants = {} })
			step(r, 2)
			r.Hud:Destroy()
			local left = 0
			for _, d in r.Gui:GetDescendants() do
				if d:GetAttribute("HudNewRuntime") then
					left += 1
				end
			end
			t.expect(left).toBe(0)
			r.Host:Destroy()
			-- the GameplayNew binder doesn't take the new template, and this one doesn't take the old
			local ui = StarterGui:FindFirstChild("UI")
			local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
			local parked = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_GameplayNew") else nil
			local live = if ui ~= nil then ui:FindFirstChild("GameplayHUDScreen") else nil
			local old = if parked ~= nil then parked elseif live ~= nil and live:GetAttribute("Layout") == "GameplayNew" then live else nil
			if old ~= nil then
				local host = Instance.new("Folder")
				local gui = ScreenCloner.CloneScreen(old :: ScreenGui, host)
				t.expect(HudNew.new({ Gui = gui, Store = world() })).toBeNil()
				host:Destroy()
			end
		end)

		t.it("(user) the incoming-damage arc is painted in the shooting enemy's team ink, its gloss stays white", function()
			local source = template()
			if source == nil then
				t.fail("no template")
				return
			end
			local DamageArcs = require(MatchHudFolder.Screens.DamageArcs) :: any
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(source, host) :: ScreenGui
			local indicator = Ui.image(gui:FindFirstChild("Screen"), "IncomingShot.Indicator") :: ImageLabel
			local stage = Instance.new("Frame")
			stage.Size = UDim2.fromOffset(1920, 1080)
			stage.Parent = host
			local overlay = DamageArcs.new(stage, { Indicator = indicator })
			local view = Instance.new("Camera")
			view.CFrame = CFrame.lookAt(Vector3.zero, Vector3.new(0, 0, -1))
			t.expect(overlay:Inspect().Tinted).toBe(true)
			for _, ink in { Color3.fromHex("#2f5bff"), Color3.fromHex("#ff8a14") } do
				overlay:OnDamage(4, Vector3.new(0, 0, -20), ink, 40, 1)
				overlay:Step({ Now = 1, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
				overlay:Step({ Now = 1.05, Dt = 1 / 60, Camera = view, Origin = Vector3.zero })
				t.expect(overlay:Inspect().Arcs[1].Tint).toBe(ink:ToHex())
			end
			local shine: ImageLabel? = nil
			for _, d in stage:GetDescendants() do
				if d:IsA("ImageLabel") and d.Name == "Shine" then
					shine = d
				end
			end
			t.expect(shine ~= nil).toBe(true)
			t.expect((shine :: ImageLabel).ImageColor3:ToHex()).toBe("ffffff")
			overlay:Destroy()
			host:Destroy()
		end)

		t.it("pure helpers: tiers, slot layout, crop, liquid level, coin text, flag call-outs", function()
			t.expect(HudNew.tierOf("InkAK")).toBe("Common")
			t.expect(HudNew.tierOf("InkBurstRifle")).toBe("Uncommon")
			t.expect(HudNew.tierOf("InkShotgun")).toBe("Rare")
			t.expect(HudNew.tierOf("InkSniper")).toBe("Epic")
			t.expect(HudNew.tierOf("InkRPG")).toBe("Legendary")
			t.expect(HudNew.tierOf("InkTempest")).toBe("Epic")
			t.expect(HudNew.tierOf(nil)).toBe("Common")
			local layout = HudNew.slotLayout({ 100, 100, 110 }, 529, 110, 18)
			t.expect(layout[3].X).toBe(419)
			t.expect(layout[2].X).toBe(301)
			t.expect(layout[1].X).toBe(183)
			t.expect(layout[3].Y).toBe(0)
			t.expect(layout[1].Y).toBe(10)
			t.expect(#HudNew.cropSequence(0).Keypoints).toBe(2)
			t.expect(HudNew.cropSequence(0).Keypoints[1].Value).toBe(1)
			t.expect(HudNew.cropSequence(1).Keypoints[1].Value).toBe(0)
			t.expect(HudNew.cropSequence(0.5).Keypoints[2].Time).toBeCloseTo(0.5, 0.001)
			t.expect(HudNew.liquidLevel(5, 10)).toBeCloseTo(0.5, 0.001)
			t.expect(HudNew.liquidLevel(-1, 10)).toBe(0)
			t.expect(HudNew.liquidLevel(nil, 10)).toBe(0)
			-- (2026-10-16) the roster: top of the team + the last place in the outermost card
			local function team(n: number): { any }
				local list = {}
				for id = 1, n do
					table.insert(list, { Id = id, Name = "P" .. id, TeamId = 1, Kills = 100 - id, Deaths = 0, Assists = 0 })
				end
				return list
			end
			local ten = HudNew.rosterSlots(team(10), 99, 6)
			t.expect(#ten).toBe(6)
			t.expect(ten[5].Rank).toBe(5)
			t.expect(ten[6].Rank).toBe(10)
			t.expect(ten[6].Entry.Id).toBe(10)
			local mid = HudNew.rosterSlots(team(10), 8, 6) -- the viewer is #8: slot 5 shows them, slot 6 the last place
			t.expect(mid[5].Rank).toBe(8)
			t.expect(mid[5].IsLocal).toBe(true)
			t.expect(mid[6].Rank).toBe(10)
			local last = HudNew.rosterSlots(team(10), 10, 6) -- the viewer is last: the outermost card is theirs
			t.expect(last[6].IsLocal).toBe(true)
			t.expect(last[5].Rank).toBe(5)
			local six = HudNew.rosterSlots(team(6), 1, 6)
			t.expect(six[6].Rank).toBe(6)
			local five = HudNew.rosterSlots(team(5), 3, 6) -- 5v5: #5 is the last place; no sixth card
			t.expect(#five).toBe(5)
			t.expect(five[6]).toBeNil()
			t.expect(HudNew.leadSpot(1, 302, 184, 12)).toBe(222)
			t.expect(HudNew.leadSpot(2, 1590, 184, 12)).toBe(1670)
			-- (2026-10-16) a name's glow: the text's width + 16 design px a side, centred on the words
			local gx, gw = HudNew.glowBox(100, 50, 0, 200, 1)
			t.expect(gx).toBeCloseTo(0.625, 1e-6)
			t.expect(gw).toBeCloseTo(0.41, 1e-6)
			local hx, hw = HudNew.glowBox(1021, 88, 753, 350, 0.5)
			t.expect(hx).toBeCloseTo((1065 - 753) / 350, 1e-6)
			t.expect(hw).toBeCloseTo((88 + 16) / 350, 1e-6)
			t.expect(HudNew.coinText("Splat", 5)).toBe("[+5 Coins] Kill")
			t.expect(HudNew.coinText("Assist", 3)).toBe("[+3 Coins] Assist")
			local names = function(id: number): string
				return if id == 1 then "Lime" else "Magenta"
			end
			local word, rest, who = HudNew.flagLine("FlagTaken", names, 1, 2, 1)
			t.expect(word).toBe("Magenta")
			t.expect(rest).toBe("Took Your Flag!")
			t.expect(who).toBe(2)
			word, rest = HudNew.flagLine("FlagTaken", names, 1, 1, 2)
			t.expect(word).toBe("Lime")
			t.expect(rest).toBe("Took The Flag!")
			word, rest = HudNew.flagLine("FlagCaptured", names, 1, 1, 2)
			t.expect(rest).toBe("Captured The Flag!")
			word, rest, who = HudNew.flagLine("FlagReturned", names, 1, 1, 2)
			t.expect(word).toBe("Magenta")
			t.expect(who).toBe(2)
			t.expect((HudNew.flagLine("RoundWon", names, 1, 1, 2))).toBeNil()
			t.expect(GameplayNew ~= nil).toBe(true)
		end)
	end)

	-- (2026-10-19, reference/gameplay_hud_trythis/build/lead/CHANGES.md) the Figma Trythis top bar, Leading! badges,
	-- round map and key hints (GameplayHUDNew.Trythis) on the Design = "Trythis" template
	t.describe("GameplayHUDNew on the Trythis template", function()
		t.it("has the Trythis parts, the kept live parts and the part switches; Layout stays GameplayHUDNew", function()
			local source = trythisTemplate()
			if source == nil then
				t.fail("no Trythis template (live, else StarterGui.UI.Drafts.GameplayHUDScreen_TrythisCards after the Final swap)")
				return
			end
			t.expect(source:GetAttribute("Layout")).toBe("GameplayHUDNew")
			t.expect(source:GetAttribute("Design")).toBe("Trythis")
			local screen = source:FindFirstChild("Screen") :: Instance
			local paths = {
				"Top.TimerPill.ClockIcon", "Top.TimerPill.Time.Text", "Top.TimerPill.RollOld.Text", "Top.TimerPill.RollNew.Shadow", "Top.TimerPill.Flash",
				"Top.AllyScore.Score", "Top.AllyScore.Flash", "Top.EnemyScore.Score", "Top.Meter.AllyFill.Shine", "Top.Meter.EnemyFill.Shine", "Top.Tick",
				"Leading.Splat.Gloss", "Leading.Rim.Gloss", "Leading.Drop.Gloss", "Leading.LeftGloss", "Leading.Label", "LeadingR.Splat.Gloss", "LeadingR.Label",
				"Minimap.Outline", "Minimap.MapScreen.MapClip", "Minimap.MapScreen.Ring", "Minimap.MapScreen.Reveal.SweepA", "Minimap.MapScreen.Reveal.LeftHalf.SweepB",
				"Minimap.Pill.Label", "Minimap.Keycap.Key",
				"KeyBar.SettingsBtn.Label", "KeyBar.SettingsBtn.Keycap.Key", "KeyBar.BoardBtn.Keycap.Key", "KeyBar.GrenadeBtn.Keycap.LightClip.Light.KeyDark",
				"KeyBar.GrenadeBtn.Keycap.Flash", "KeyBar.LobbyBtn.Keycap.Flash",
				-- the live parts the user keeps (guns, abilities, HP bar, call-outs) and the event overlays
				"GunSlots.Slot1", "GunSlots.WeaponName", "Abilities.AbilityX", "Abilities.AbilityG", "Abilities.AbilityZ", "Player.Fill", "Player.Track",
				"Countdown", "Callout", "SpecialPrompt", "KillBanner", "IncomingShot.Indicator", "EnemyInkBorder", "KillFeed", "Crosshair", "CoinFeed", "Version",
			}
			for _, side in { "Ally", "Enemy" } do
				for index = 1, 10 do
					for _, part in { "Splat.RimEdge", "Splat.Rim.Gloss", "Splat.Body.Gloss", "Splat.Well.Avatar", "Splat.Well.Glyph", "Splat.Well.Hit", "Splat.Well.X", "Track", "Trail", "Fill", "Rank", "Kills", "Burst" } do
						table.insert(paths, "Top." .. side .. "." .. side .. index .. "." .. part)
					end
				end
			end
			-- (2026-10-19, WeaponSlots) a card row (GunSlots.SlotStyle = "Cards"): each card's faces, gun, title and badge
			local cardRow = (Ui.find(screen, "GunSlots") :: Instance):GetAttribute("SlotStyle") == "Cards"
			if cardRow then
				for index = 1, 3 do
					for _, part in { "Square.Face", "Held.Frame", "Held.BandFill", "Render", "Title.Text", "Badge.Key" } do
						table.insert(paths, "GunSlots.Slot" .. index .. "." .. part)
					end
				end
			end
			local missing = {}
			for _, path in paths do
				if Ui.find(screen, path) == nil then
					table.insert(missing, path)
				end
			end
			t.expect(table.concat(missing, ", ")).toBe("")
			if cardRow then
				t.expect(Ui.find(screen, "GunSlots.Numbers")).toBeNil()
			end
			for _, gone in { "AllyPoints", "EnemyPoints", "Top.Score", "Leading.Bg", "KeyBar.MeleeBtn", "KeyBar.EmoteBtn", "KeyBar.MenuBtn", "Minimap.Card" } do
				t.expect(Ui.find(screen, gone)).toBeNil()
			end
			t.expect((Ui.find(screen, "Minimap.MapScreen.MapClip") :: Instance):IsA("CanvasGroup")).toBe(true)
			t.expect((Ui.find(screen, "Minimap") :: Instance):GetAttribute("MapStyle")).toBe("Round")
			t.expect((Ui.find(screen, "KillFeed") :: Instance):GetAttribute("FeedStyle")).toBe("Strip")
			t.expect((Ui.find(screen, "Crosshair") :: Instance):GetAttribute("GaugeStyle")).toBe("Arc")
			-- team-ink pictures: 3 layers per card (their Gloss children stay white) and the badges' splat / rim / drop
			local tinted = 0
			for _, d in (Ui.find(screen, "Top") :: Instance):GetDescendants() do
				if d:IsA("ImageLabel") and d:GetAttribute("InkTint") == true then
					tinted += 1
				end
			end
			t.expect(tinted).toBe(60)
			for _, badge in { "Leading", "LeadingR" } do
				local n = 0
				for _, d in (Ui.find(screen, badge) :: Instance):GetDescendants() do
					if d:IsA("ImageLabel") and d:GetAttribute("InkTint") == true then
						n += 1
					end
				end
				t.expect(n).toBe(3)
			end
			-- the clock draws its outline with RichText strokes (a UIStroke would outline the hidden rolling digit)
			local timeText = Ui.find(screen, "Top.TimerPill.Time.Text") :: TextLabel
			t.expect(timeText.RichText).toBe(true)
			t.expect(timeText:FindFirstChildOfClass("UIStroke")).toBeNil()
			local off = 0
			for _, d in source:GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) and d.Name ~= "LightClip" and d.Name ~= "Light" then
					off += 1
				end
			end
			t.expect(off).toBe(0)
		end)

		t.it("at 1920 x 1080 the round map sits on the HP bar, the hints fill the corner, the badges mirror around the meter", function()
			local source = trythisTemplate()
			if source == nil then
				t.fail("no Trythis template")
				return
			end
			local screen = source:FindFirstChild("Screen") :: Instance
			local map = rectOf(Ui.find(screen, "Minimap.Outline") :: Instance, screen)
			local hp = rectOf(Ui.find(screen, "Player") :: Instance, screen)
			t.expect(map.y + map.h <= hp.y).toBe(true)
			t.expect(hp.y - (map.y + map.h) < 20).toBe(true)
			t.expect(map.w).toBeCloseTo(232.3, 0.5)
			t.expect(rectOf(Ui.find(screen, "Minimap.MapScreen.MapClip") :: Instance, screen).w).toBeCloseTo(224.6, 0.5)
			local bar = rectOf(Ui.find(screen, "KeyBar") :: Instance, screen)
			t.expect(bar.x + bar.w).toBeCloseTo(1883, 1)
			t.expect(bar.y + bar.h <= 1080).toBe(true)
			for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "LobbyBtn" } do
				local b = rectOf(Ui.find(screen, "KeyBar." .. name) :: Instance, screen)
				t.expect(b.x >= bar.x - 0.5 and b.x + b.w <= bar.x + bar.w + 0.5).toBe(true)
			end
			local l = rectOf(Ui.find(screen, "Leading") :: Instance, screen)
			local r = rectOf(Ui.find(screen, "LeadingR") :: Instance, screen)
			t.expect((l.x + l.w / 2 + r.x + r.w / 2) / 2).toBeCloseTo(960.2, 0.5)
			t.expect(l.y).toBeCloseTo(r.y, 0.01)
			local meter = rectOf(Ui.find(screen, "Top.Meter") :: Instance, screen)
			t.expect(meter.x + meter.w / 2).toBeCloseTo(960.2, 0.5)
			-- the kept live parts don't move; (2026-10-19, WeaponSlots) a card row (GunSlots.SlotStyle = "Cards") is the Figma
			-- WeaponSlots box instead: 553 x 134 at 1338, 882, above the key hints, clear of the ability row
			local cardRow = (Ui.find(screen, "GunSlots") :: Instance):GetAttribute("SlotStyle") == "Cards"
			if cardRow then
				local slots = rectOf(Ui.find(screen, "GunSlots") :: Instance, screen)
				t.expect(slots.x).toBeCloseTo(1338, 0.5)
				t.expect(slots.y).toBeCloseTo(882, 0.5)
				t.expect(slots.w).toBeCloseTo(553, 0.5)
				t.expect(slots.h).toBeCloseTo(134, 0.5)
				t.expect(overlaps(slots, bar)).toBe(false)
				t.expect(overlaps(rectOf(Ui.find(screen, "Abilities") :: Instance, screen), slots)).toBe(false)
			end
			local live = template()
			if live ~= nil then
				local liveScreen = live:FindFirstChild("Screen") :: Instance
				for _, name in { "GunSlots", "Abilities", "Player", "Countdown", "Callout", "KillBanner" } do
					if name == "GunSlots" and cardRow then
						continue
					end
					local a, b = rectOf(Ui.find(screen, name) :: Instance, screen), rectOf(Ui.find(liveScreen, name) :: Instance, liveScreen)
					t.expect(a.x).toBeCloseTo(b.x, 0.01)
					t.expect(a.y).toBeCloseTo(b.y, 0.01)
				end
			end
		end)

		t.it("draws a 10 v 10 round: cards by rank (#1 by the middle), yours yellow, the clock, the tug-of-war, Leading!", function()
			local r = trythisRig()
			if r == nil or r.Hud == nil then
				t.fail("no Trythis template / binder")
				return
			end
			stepT(r, 180)
			local i = r.Hud:Inspect()
			t.expect(i.Design).toBe("Trythis")
			local tr = i.Trythis
			t.expect(tr.CardCount).toBe(20)
			t.expect(tr.HintCount).toBe(4)
			t.expect(tr.MapRound).toBe(true)
			local ranks: { [string]: { [number]: any } } = { Ally = {}, Enemy = {} }
			local count = 0
			for name, c in tr.Cards do
				count += 1
				ranks[if string.sub(name, 1, 4) == "Ally" then "Ally" else "Enemy"][c.Rank] = { Name = name, Card = c }
			end
			t.expect(count).toBe(20)
			local root = r.Root :: Instance
			for _, side in { "Ally", "Enemy" } do
				for rank = 1, 10 do
					local entry = ranks[side][rank]
					t.expect(entry ~= nil).toBe(true)
					if entry ~= nil and rank > 1 then
						t.expect(ranks[side][rank - 1].Card.Kills >= entry.Card.Kills).toBe(true)
					end
					-- a card sits at its rank's slot: the template's card of that number
					if entry ~= nil then
						local frame = Ui.find(root, "Top." .. side .. "." .. entry.Name) :: GuiObject
						local slot = Ui.find(trythisTemplate() :: Instance, "Screen.Top." .. side .. "." .. side .. rank) :: GuiObject
						t.expect(frame.Position.X.Scale).toBeCloseTo(slot.Position.X.Scale, 0.002)
					end
				end
			end
			local mine: any = nil
			for name, c in tr.Cards do
				if c.Id == 1 then
					mine = { Name = name, Card = c }
				end
			end
			t.expect(mine ~= nil and mine.Card.Local == true).toBe(true)
			local myRank = Ui.textLabel(Ui.find(root, "Top.Ally." .. mine.Name .. ".Rank")) :: TextLabel
			t.expect(myRank.TextColor3:ToHex()).toBe("ffe240")
			-- the clock: white above 1:00, yellow from 1:00
			t.expect(tr.Time).toBe("1:01")
			t.expect(tr.ClockColor).toBe("ffffff")
			stepT(r, 60)
			t.expect(r.Hud:Inspect().Trythis.ClockColor).toBe("ffe240")
			-- (D1 A, D7) the enemy leads: the split springs to their share, their badge shows, the feed steps down
			r.Store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 3 }, { Id = 2, Score = 7 } }, Combatants = {} })
			stepT(r, 90)
			tr = r.Hud:Inspect().Trythis
			t.expect(tr.Scores[1]).toBe(3)
			t.expect(tr.Scores[2]).toBe(7)
			t.expect(tr.ShareTarget).toBeCloseTo(0.3, 0.001)
			t.expect(tr.Share).toBeCloseTo(0.3, 0.01)
			t.expect(tr.Leading).toBe(2)
			local feed = Ui.find(root, "KillFeed") :: Instance
			local left, right = Ui.find(root, "Leading") :: GuiObject, Ui.find(root, "LeadingR") :: GuiObject
			t.expect(feed:GetAttribute("LeadInset")).toBe(52)
			t.expect(right.Visible).toBe(true)
			t.expect(left.Visible).toBe(false)
			t.expect((Ui.textLabel(Ui.find(root, "Top.EnemyScore.Score")) :: TextLabel).Text).toBe("7")
			-- your team takes it back
			r.Store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 9 }, { Id = 2, Score = 7 } }, Combatants = {} })
			stepT(r, 90)
			t.expect(r.Hud:Inspect().Trythis.Leading).toBe(1)
			t.expect(feed:GetAttribute("LeadInset")).toBe(0)
			t.expect(left.Visible).toBe(true)
			t.expect(right.Visible).toBe(false)
			-- a tie: no badge
			r.Store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 9 }, { Id = 2, Score = 9 } }, Combatants = {} })
			stepT(r, 60)
			t.expect(left.Visible or right.Visible).toBe(false)
			done(r)
		end)

		t.it("splatted grey + X, enemy HP real for 4 s, the respawn; the G cap refills; gamepad folds; the map flies; L refused", function()
			local r = trythisRig()
			if r == nil or r.Hud == nil then
				t.fail("no Trythis template / binder")
				return
			end
			local root = r.Root :: Instance
			stepT(r, 180)
			local function cardOf(id: number): (string, any)
				for name, c in r.Hud:Inspect().Trythis.Cards do
					if c.Id == id then
						return name, c
					end
				end
				return "", nil
			end
			r.Store:ApplyAttribute(2, ATTR.Alive, false)
			r.Store:ApplyAttribute(12, ATTR.HP, 80)
			stepT(r, 30)
			local n2, c2 = cardOf(2)
			t.expect(c2.Grey).toBe(1)
			t.expect(c2.Hp).toBe(0)
			t.expect((Ui.find(root, "Top.Ally." .. n2 .. ".Splat.Well.X") :: GuiObject).Visible).toBe(true)
			local _, c12 = cardOf(12)
			t.expect(c12.Hp).toBeCloseTo(0.4, 0.01)
			stepT(r, 250)
			_, c12 = cardOf(12)
			t.expect(c12.Hp).toBe(1)
			r.Store:ApplyAttribute(2, ATTR.Alive, true)
			stepT(r, 30)
			_, c2 = cardOf(2)
			t.expect(c2.Grey).toBe(0)
			t.expect((Ui.find(root, "Top.Ally." .. n2 .. ".Splat.Well.X") :: GuiObject).Visible).toBe(false)
			-- (H4) the grenade thrown: the light refills from the bottom over the 10 s; a refused press flashes red
			r.Store:ApplyAttribute(1, "GrenadeLockedUntil", r.S0 + r.T + 10)
			stepT(r, 60)
			local g = r.Hud:Inspect().Trythis.Grenade
			t.expect(g.Cooling).toBe(true)
			t.expect(g.Progress).toBeCloseTo(0.1, 0.02)
			t.expect((Ui.find(root, "KeyBar.GrenadeBtn.Keycap.LightClip") :: GuiObject).Size.Y.Scale).toBeCloseTo(0.1, 0.02)
			r.Hud:Refused("G", r.T)
			stepT(r, 6)
			t.expect((Ui.find(root, "KeyBar.GrenadeBtn.Keycap.Flash") :: GuiObject).BackgroundTransparency < 0.7).toBe(true)
			stepT(r, 570)
			t.expect(r.Hud:Inspect().Trythis.Grenade.Cooling).toBe(false)
			-- (H6) gamepad: Leaderboard / Lobby fold, Grenade / Settings slide right; back on the keyboard
			stepT(r, 40, { Device = "Gamepad" })
			local keys = r.Hud:Inspect().Trythis.Keys
			t.expect(keys.LobbyBtn.Folded).toBe(true)
			t.expect(keys.BoardBtn.Folded).toBe(true)
			t.expect(keys.SettingsBtn.Folded).toBe(false)
			t.expect(keys.GrenadeBtn.Shift > 100).toBe(true)
			t.expect(keys.SettingsBtn.Shift > keys.GrenadeBtn.Shift).toBe(true)
			stepT(r, 60)
			keys = r.Hud:Inspect().Trythis.Keys
			t.expect(keys.LobbyBtn.Folded).toBe(false)
			t.expect(math.abs(keys.GrenadeBtn.Shift) < 1).toBe(true)
			t.expect(keys.SettingsBtn.Text).toBe("K")
			-- (P7) the big map: the circle flies to the centre and hides; closing brings it home
			local map = Ui.find(root, "Minimap") :: GuiObject
			local home = map.Position
			stepT(r, 6, { MapOpen = true })
			t.expect(map.Visible).toBe(true)
			t.expect(map.Position.X.Scale > home.X.Scale).toBe(true)
			stepT(r, 30, { MapOpen = true })
			t.expect(map.Visible).toBe(false)
			stepT(r, 40)
			t.expect(map.Visible).toBe(true)
			t.expect(map.Position.X.Scale).toBeCloseTo(home.X.Scale, 0.001)
			-- (H5) the Lobby row refused: the L cap flashes red
			stepT(r, 3, { LobbyTone = "Refused" })
			t.expect((Ui.find(root, "KeyBar.LobbyBtn.Keycap.Flash") :: GuiObject).BackgroundTransparency < 0.7).toBe(true)
			-- the hints' buttons
			table.clear(r.Calls)
			for _, name in { "SettingsBtn", "BoardBtn", "GrenadeBtn", "LobbyBtn" } do
				Ui.Fx.Activate(Ui.find(root, "KeyBar." .. name) :: GuiButton)
			end
			task.wait()
			t.expect(table.concat(r.Calls, " ")).toBe("Settings Board Grenade Lobby")
			done(r)
		end)

		t.it("leaves nothing behind; the parked GameplayHUDNew template binds no Trythis parts", function()
			local r = trythisRig()
			if r == nil or r.Hud == nil then
				t.fail("no Trythis template / binder")
				return
			end
			stepT(r, 120)
			r.Hud:Destroy()
			local left = 0
			for _, d in r.Gui:GetDescendants() do
				if d:GetAttribute("HudNewRuntime") then
					left += 1
				end
			end
			t.expect(left).toBe(0)
			r.Host:Destroy()
			local plain = rig()
			if plain ~= nil and plain.Hud ~= nil then
				step(plain, 5)
				t.expect(plain.Hud:Inspect().Design).toBe("GameplayHUDNew")
				t.expect(plain.Hud:Inspect().Trythis).toBeNil()
				done(plain)
			end
		end)

		t.it("(user 2026-10-19) the roster rows grow from their inner top corners: rosterScale x1.4 for 5 v 5, x1.122 for 10 v 10, easing when the teams grow", function()
			local T = require(MatchHudFolder.Screens.GameplayHUDNew.Trythis) :: any
			local source = trythisTemplate()
			if source == nil then
				t.fail("no Trythis template")
				return
			end
			local screen = source:FindFirstChild("Screen") :: Instance
			-- the template's pitch (rank 1 to rank 2) and card width, in design px
			local a1 = rectOf(Ui.find(screen, "Top.Ally.Ally1") :: Instance, screen)
			local a2 = rectOf(Ui.find(screen, "Top.Ally.Ally2") :: Instance, screen)
			local pitch, cardW = math.abs(a1.x - a2.x), a1.w
			-- pure: x1.4 while the bigger team's outermost card ends within RosterRoom of the middle, less after; never under 1
			t.expect(T.RosterScale).toBe(1.4)
			for n = 1, 10 do
				local want = math.clamp(T.RosterRoom / ((n - 1) * pitch + cardW), 1, T.RosterScale)
				t.expect(T.rosterScale(n, pitch, cardW)).toBeCloseTo(want, 1e-9)
			end
			t.expect(T.rosterScale(5, pitch, cardW)).toBe(1.4)
			t.expect(T.rosterScale(9, pitch, cardW)).toBeCloseTo(1.243, 0.01) -- (measured 1.246 on the template)
			t.expect(T.rosterScale(10, pitch, cardW)).toBeCloseTo(1.122, 0.01)
			t.expect(T.rosterScale(0, pitch, cardW)).toBe(1.4)
			t.expect(T.rosterScale(1000, pitch, cardW)).toBe(1)
			-- a row's scale and its inner top corner (Ally: the right end, Enemy: the left end), in Top's scale
			local function corner(row: GuiObject, side: string): (number, number, number)
				local pose = row:FindFirstChild("RosterScale")
				local k = if pose ~= nil and pose:IsA("UIScale") then pose.Scale else 1
				local x = row.Position.X.Scale + (if side == "Ally" then 1 else -1) * k * row.Size.X.Scale / 2
				return x, row.Position.Y.Scale - k * row.Size.Y.Scale / 2, k
			end
			local home: { [string]: { number } } = {}
			for _, side in { "Ally", "Enemy" } do
				local x, y = corner(Ui.find(screen, "Top." .. side) :: GuiObject, side)
				home[side] = { x, y }
			end
			local function rows(r: Rig, k: number, label: string)
				for _, side in { "Ally", "Enemy" } do
					local x, y, got = corner(Ui.find(r.Root, "Top." .. side) :: GuiObject, side)
					if math.abs(got - k) > 1e-3 or math.abs(x - home[side][1]) > 1e-4 or math.abs(y - home[side][2]) > 1e-4 then
						t.fail(string.format("%s %s: x%.4f at %.5f, %.5f; want x%.4f at %.5f, %.5f", label, side, got, x, y, k, home[side][1], home[side][2]))
					end
				end
			end
			for _, case in { { PerSide = 5, K = T.rosterScale(5, pitch, cardW) }, { PerSide = 10, K = T.rosterScale(10, pitch, cardW) } } do
				local r = trythisRig(worldTeams(case.PerSide))
				if r == nil or r.Hud == nil then
					t.fail("no Trythis template / binder")
					return
				end
				stepT(r, 1)
				local _, _, first = corner(Ui.find(r.Root, "Top.Ally") :: GuiObject, "Ally")
				t.expect(first).toBeCloseTo(case.K, 1e-3) -- at its scale from the first step
				stepT(r, 180)
				rows(r, case.K, case.PerSide .. " v " .. case.PerSide)
				done(r)
			end
			-- a 5 v 5 round filling up to 10 v 10: the rows ease down (RosterRate), their inner corners staying put
			local r = trythisRig(worldTeams(5))
			if r == nil or r.Hud == nil then
				t.fail("no Trythis template / binder")
				return
			end
			stepT(r, 180)
			for id = 11, 20 do
				r.Store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
				r.Store:ApplyAttribute(id, ATTR.TeamId, if id <= 15 then 1 else 2)
				r.Store:ApplyAttribute(id, ATTR.Kills, 0)
				r.Store:ApplyAttribute(id, ATTR.HP, 200)
				r.Store:ApplyAttribute(id, ATTR.MaxHP, 200)
				r.Store:ApplyAttribute(id, ATTR.Alive, true)
			end
			local ten = T.rosterScale(10, pitch, cardW)
			stepT(r, 3)
			local _, _, easing = corner(Ui.find(r.Root, "Top.Ally") :: GuiObject, "Ally")
			t.expect(easing < 1.4 - 1e-3 and easing > ten + 0.1).toBe(true)
			stepT(r, 150)
			rows(r, ten, "5 v 5 grown to 10 v 10")
			done(r)
		end)

		t.it("pure helpers: share, lead side, fill spans, clock roll, RichText strokes, the sweep, curves", function()
			local T = require(MatchHudFolder.Screens.GameplayHUDNew.Trythis) :: any
			t.expect(T.share(0, 0)).toBe(0.5)
			t.expect(T.share(3, 7)).toBeCloseTo(0.3, 1e-6)
			t.expect(T.leadSide(3, 7)).toBe(2)
			t.expect(T.leadSide(7, 3)).toBe(1)
			t.expect(T.leadSide(5, 5)).toBe(0)
			local aL, aR, eL, eR = T.fillSpan(0.3, 1, 0.005, 0.995, 0.003)
			t.expect(aL).toBeCloseTo(0.005, 1e-6)
			t.expect(eR).toBeCloseTo(0.995, 1e-6)
			t.expect(aR).toBeCloseTo(0.005 + 0.3 * 0.99 - 0.003, 1e-6)
			t.expect(eL).toBeCloseTo(0.005 + 0.3 * 0.99 + 0.003, 1e-6)
			aL, aR, eL, eR = T.fillSpan(0.3, 0, 0.005, 0.995, 0.003)
			t.expect(aR - aL).toBeCloseTo(0, 1e-6)
			local whole, prefix, last = T.clockSplit("2:09", "2:08")
			t.expect(whole).toBe(false)
			t.expect(prefix).toBe("2:0")
			t.expect(last).toBe("8")
			t.expect((T.clockSplit("2:10", "2:09"))).toBe(true)
			t.expect(T.strokeText("4", "2:1", true, 6, 0)).toBe('<font transparency="1">2:1</font><stroke color="#0A0712" thickness="6.00" transparency="0.00">4</stroke>')
			local showA, rotA, rotB = T.sweep(90)
			t.expect(showA).toBe(true)
			t.expect(rotA).toBe(270)
			t.expect(rotB).toBe(0)
			showA, rotA, rotB = T.sweep(270)
			t.expect(showA).toBe(false)
			t.expect(rotB).toBe(90)
			t.expect(T.pop(0, 0.3, 0, 1.18)).toBe(0)
			t.expect(T.pop(0.3, 0.3, 0, 1.18)).toBe(1)
			t.expect(T.bump(0.1, 0.28, 1.22) > 1).toBe(true)
			local s, _, a = T.land(10, 3, 1)
			t.expect(s).toBeCloseTo(1, 1e-6)
			t.expect(a).toBe(1)
			local ds, da = T.dry(0.32, 2)
			t.expect(ds).toBeCloseTo(0.85, 1e-6)
			t.expect(da).toBeCloseTo(0, 1e-6)
		end)
	end)
end
