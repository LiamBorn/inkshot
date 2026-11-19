--!strict
-- Hud/HudRedesignTop (2026-10-11, HUD redesign: reference/hud_redesign/PLAN.md §1 R3 / R5 / R7 and §2): the top of
-- the redesigned match HUD (Screens/GameplayScreen with the screen's Redesign attribute) on DETACHED, script-free
-- copies of the redesigned GameplayHUDScreen (StarterGui.UI.GameplayHUDScreen once it has Redesign, else
-- StarterGui.UI.Drafts.GameplayHUDScreen_Redesign; the place is only read): a splatted player's card greys and comes
-- back, the viewer's ring and x1.08, the kill feed's 4 rows (5 without Redesign) and their shines, the lead change's
-- one shine, the clock's heat, stamps and punches, and the match-start landings (MatchHud.HudMotion). Every frame is
-- stepped at a fixed time (frame.Now; the clock from frame.ServerNow), so nothing here waits on tweens.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local V1 = require(script.Parent.Parent.Parent.DevTools.HudV1Template) -- (2026-10-14, GameplayNew) the V1 HUD these checks were written for

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local MatchHudFolder = Controllers.UIController.MatchHud
local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen)
local HudMotion = require(MatchHudFolder.HudMotion)
local Store = require(MatchHudFolder.Store)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local UiFx = require(StarterPlayer.StarterPlayerScripts.Client.UI.UiFx)
local InkSplat = require(StarterPlayer.StarterPlayerScripts.Client.UI.InkSplat)

local ATTR = Keys.CombatantAttributes
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")
local WHITE = Color3.new(1, 1, 1)
local RED = Color3.fromRGB(238, 42, 70)
local END = 100000 -- the match ends at this server time: a frame `left` seconds before it
local LEFT = 125 -- seconds left in a frame that doesn't say

type Setup = {
	Host: Folder,
	Gui: ScreenGui,
	Root: any,
	Store: Store.Store,
	Screen: GameplayScreen.GameplayScreen,
}

-- The redesigned HUD: the live screen once it has Redesign, else the draft (nil and why not).
local function redesigned(): (ScreenGui?, string)
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local live = if folder ~= nil then V1(folder:FindFirstChild("GameplayHUDScreen")) else nil
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Redesign") == true then
		return live, "StarterGui.UI.GameplayHUDScreen"
	end
	local ui = StarterGui:FindFirstChild("UI")
	local drafts = if ui ~= nil then ui:FindFirstChild("Drafts") else nil
	local draft = if drafts ~= nil then drafts:FindFirstChild("GameplayHUDScreen_Redesign") else nil
	if draft ~= nil and draft:IsA("ScreenGui") and draft:GetAttribute("Redesign") == true then
		return draft, "StarterGui.UI.Drafts.GameplayHUDScreen_Redesign"
	end
	return nil,
		"skipped: no redesigned GameplayHUDScreen yet (neither StarterGui.UI.GameplayHUDScreen nor "
			.. "StarterGui.UI.Drafts.GameplayHUDScreen_Redesign has Redesign = true)"
end

-- 5 v 5, everyone in the bar: id k has 30 - k kills, so slot k shows id k; the viewer is id 1 (team 1, lime, slot 1).
-- The scores are 50 : 49 (the viewer's team leads); the match ends at END.
local function world(): Store.Store
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", MAGENTA)
	for id = 1, 10 do
		store:ApplyAttribute(id, ATTR.DisplayName, "P" .. id)
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, 30 - id)
		store:ApplyAttribute(id, ATTR.Deaths, 2)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:SetPlayerAttribute(Keys.PlayerAttributes.Deployed, true)
	store:OnMatchState({
		MatchId = "m1",
		Phase = "Playing",
		ModeId = "TeamDeathmatch",
		MapId = "TidewaterPlaza",
		MatchEndsAt = END,
		Overtime = false,
		Data = { ScoreLimit = 100 },
	} :: any)
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = 50 }, { Id = 2, Score = 49 } }, Combatants = {} } :: any)
	return store
end

local function scores(store: Store.Store, lime: number, magenta: number)
	store:OnScores({ MatchId = "m1", Hidden = false, Teams = { { Id = 1, Score = lime }, { Id = 2, Score = magenta } }, Combatants = {} } :: any)
end

-- A frame at `now` with `left` seconds on the clock.
local function frame(now: number, left: number?): GameplayScreen.FrameInfo
	return {
		Dt = 1 / 60,
		Now = now,
		ServerNow = END - (left or LEFT),
		Device = "KeyboardMouse",
		Camera = Workspace.CurrentCamera,
	}
end

-- `killer` splats `victim` (nil killer: the sea).
local function elimination(victim: number, killer: number?): any
	return {
		VictimId = victim,
		KillerId = killer,
		AssistIds = {},
		SourceKind = if killer ~= nil then "Weapon" else "Environment",
		WeaponId = if killer ~= nil then "InkAK" else nil,
		Position = Vector3.zero,
		ServerTime = 0,
		Headshot = false,
	}
end

local function setup(template: ScreenGui, redesign: boolean?, motion: HudMotion.HudMotion?): Setup
	local host = Instance.new("Folder")
	local gui = ScreenCloner.CloneScreen(template, host)
	if redesign ~= nil then
		gui:SetAttribute("Redesign", redesign)
	end
	local store = world()
	local screen = GameplayScreen.new({ Gui = gui, Store = store, Motion = motion })
	return { Host = host, Gui = gui, Root = gui:FindFirstChild("Screen") :: any, Store = store, Screen = screen }
end

local function teardown(s: Setup)
	s.Screen:Destroy()
	s.Host:Destroy()
end

local function topOf(screen: GameplayScreen.GameplayScreen): any
	return screen:Inspect().RedesignTop
end

-- The kill-bar card (Inspect's RedesignTop view) that shows participant `id`.
local function cardOf(screen: GameplayScreen.GameplayScreen, id: number): any
	for _, card in topOf(screen).Cards do
		if card.Id == id then
			return card
		end
	end
	error("no card shows " .. tostring(id))
end

-- The middle of a white image's paint (UiFx's light-to-dark shade: its middle key is the ink itself), nil unpainted.
local function paintOf(image: Instance?): Color3?
	local gradient = if image ~= nil then image:FindFirstChildOfClass("UIGradient") else nil
	if gradient == nil then
		return nil
	end
	local keys = gradient.Color.Keypoints
	return keys[math.ceil(#keys / 2)].Value
end

local function near(a: Color3?, b: Color3): boolean
	return a ~= nil and math.abs(a.R - b.R) < 0.01 and math.abs(a.G - b.G) < 0.01 and math.abs(a.B - b.B) < 0.01
end

-- The droplets in the air or sitting (the screen's InkFx layer).
local function droplets(root: Instance): { Frame }
	local list: { Frame } = {}
	local layer = root:FindFirstChild("InkFx")
	if layer ~= nil then
		for _, child in layer:GetChildren() do
			if child:IsA("Frame") and child.Visible then
				table.insert(list, child)
			end
		end
	end
	return list
end

-- Whether a part's runtime shine overlay (HudMotion.Shine's "HudShine") is sweeping.
local function sweeping(image: Instance?): boolean
	local overlay = if image ~= nil then image:FindFirstChild("HudShine") else nil
	return overlay ~= nil and overlay:IsA("GuiObject") and overlay.Visible
end

local function high(): string
	return "High"
end

return function(t: TestKit.Context)
	local found, source = redesigned()
	if found == nil then
		t.skip("Hud/HudRedesignTop: " .. source, function() end)
		return
	end
	local template = found :: ScreenGui

	t.describe("GameplayScreen redesign: top bar, kill bar, kill feed (" .. source .. ")", function()
		t.afterEach(function()
			UiFx.ResetConfiguration()
			InkSplat.Configure({ Tier = nil })
		end)

		t.it("(R3a) greys a splatted player's whole card in 0.25 s, stamps the X, throws droplets in the splatter's ink; colour back after", function()
			UiFx.Configure({ ReducedMotion = false })
			InkSplat.Configure({ Tier = high })
			local s = setup(template)
			s.Screen:Step(frame(1))
			s.Screen:Step(frame(1.8)) -- the cards have landed
			local before = cardOf(s.Screen, 3) -- P3: lime, slot 3
			t.expect(before.Slot).toBe(3)
			t.expect(before.Grey).toBe(0)
			t.expect(before.Dead).toBe(false)
			local card = s.Root.Top.Roster:FindFirstChild(before.Name) :: any
			local xBase = card.Dead.ImageTransparency
			t.expect(near(paintOf(card.Blob), GameplayScreen.cardInk(LIME, 0))).toBe(true)
			t.expect(card.Dead.Visible).toBe(false)
			-- P2 (magenta) splats P3
			s.Screen:OnElimination(elimination(3, 2), 2.4)
			s.Store:ApplyAttribute(3, ATTR.Alive, false)
			s.Screen:Step(frame(2.4))
			t.expect(cardOf(s.Screen, 3).Dead).toBe(true) -- the X is up at once ...
			t.expect(card.Dead.Visible).toBe(true)
			s.Screen:Step(frame(2.5))
			t.expect(cardOf(s.Screen, 3).Grey).toBeCloseTo(0.4, 1e-3) -- 0.1 of the 0.25 s
			local xScale = card.Dead:FindFirstChild("HudMotion") :: UIScale
			t.expect(xScale).never.toBeNil()
			-- ... and stamps in from x1.8
			t.expect(xScale.Scale).toBeCloseTo(HudMotion.stamp(0.1, GameplayScreen.DeadStampFrom), 1e-6)
			t.expect(xScale.Scale > 1.1).toBe(true)
			s.Screen:Step(frame(2.65))
			t.expect(cardOf(s.Screen, 3).Grey).toBeCloseTo(1, 1e-6)
			t.expect(near(paintOf(card.Blob), GameplayScreen.cardInk(LIME, 1))).toBe(true)
			t.expect(near(paintOf(card.Blob), GameplayScreen.cardInk(LIME, 0))).toBe(false)
			t.expect(near(card.Weapon.ImageColor3, WHITE)).toBe(false) -- the photo greys too
			t.expect(near(card.Gloss.ImageColor3, WHITE)).toBe(false) -- the gloss dims
			local drops = droplets(s.Root)
			t.expect(#drops).toBe(GameplayScreen.DeadDroplets)
			for _, drop in drops do
				t.expect(drop.BackgroundColor3).toBe(MAGENTA) -- the splatter's ink
			end
			s.Screen:Step(frame(3.2)) -- the stamp has landed
			t.expect(xScale.Scale).toBe(1)
			t.expect(card.Dead.ImageTransparency).toBe(xBase)
			-- back in: the card punches x1.14, the X dries away, the colour is back in 0.3 s
			s.Store:ApplyAttribute(3, ATTR.Alive, true)
			s.Screen:Step(frame(4))
			s.Screen:Step(frame(4 + InkSplat.scaled(0.06)))
			local back = cardOf(s.Screen, 3)
			t.expect(back.Scale).toBeCloseTo(GameplayScreen.BackPunch, 1e-3)
			t.expect(back.Dead).toBe(true) -- drying
			t.expect(xScale.Scale < 1).toBe(true)
			t.expect(back.Grey).toBeCloseTo(0.2, 1e-3)
			s.Screen:Step(frame(4.3))
			t.expect(cardOf(s.Screen, 3).Grey).toBeCloseTo(0, 1e-6)
			t.expect(near(paintOf(card.Blob), GameplayScreen.cardInk(LIME, 0))).toBe(true)
			t.expect(near(card.Weapon.ImageColor3, WHITE)).toBe(true)
			t.expect(near(card.Gloss.ImageColor3, WHITE)).toBe(true)
			s.Screen:Step(frame(4 + InkSplat.dryEnd() + 0.05))
			t.expect(cardOf(s.Screen, 3).Dead).toBe(false)
			t.expect(card.Dead.Visible).toBe(false)
			t.expect(card.Dead.ImageTransparency).toBe(xBase) -- its authored look back for the next splat
			s.Screen:Step(frame(5.4))
			t.expect(cardOf(s.Screen, 3).Scale).toBe(1) -- the punch is over
			-- a splat nobody caused (the sea): the droplets are the cause's grey, not a team's ink
			s.Screen:Step(frame(6.2)) -- (P3's droplets have dried by now)
			t.expect(#droplets(s.Root)).toBe(0)
			s.Screen:OnElimination(elimination(5, nil), 6.4)
			s.Store:ApplyAttribute(5, ATTR.Alive, false)
			s.Screen:Step(frame(6.4))
			s.Screen:Step(frame(6.6))
			local sea = droplets(s.Root)
			t.expect(#sea).toBe(GameplayScreen.DeadDroplets)
			for _, drop in sea do
				t.expect(drop.BackgroundColor3 ~= LIME and drop.BackgroundColor3 ~= MAGENTA).toBe(true)
			end
			teardown(s)
		end)

		t.it("(R3b) rings only the viewer's card and keeps its x1.08 under a kill punch", function()
			UiFx.Configure({ ReducedMotion = false })
			local s = setup(template)
			s.Screen:Step(frame(1))
			s.Screen:Step(frame(1.8))
			local cards = topOf(s.Screen).Cards
			t.expect(#cards).toBe(10)
			for _, view in cards do
				local card = s.Root.Top.Roster:FindFirstChild(view.Name) :: Instance
				local mine = view.Id == 1
				for _, name in { "YouRing", "YouRingEdge" } do
					local ring = card:FindFirstChild(name, true)
					t.expect(ring).never.toBeNil()
					t.expect((ring :: GuiObject).Visible).toBe(mine)
				end
				t.expect(view.Local).toBe(mine)
				t.expect(view.Scale).toBeCloseTo(if mine then GameplayScreen.YouScale else 1, 1e-6)
			end
			-- the viewer splats someone: the kill punch multiplies the x1.08, which is still there after it
			s.Store:ApplyAttribute(1, ATTR.Kills, 30)
			s.Screen:Step(frame(2.2))
			s.Screen:Step(frame(2.2 + InkSplat.scaled(0.06)))
			t.expect(cardOf(s.Screen, 1).Scale).toBeCloseTo(GameplayScreen.YouScale * GameplayScreen.CardPunch, 1e-3)
			s.Screen:Step(frame(2.2 + InkSplat.punchEnd() + 0.05))
			t.expect(cardOf(s.Screen, 1).Scale).toBeCloseTo(GameplayScreen.YouScale, 1e-6)
			for _, view in topOf(s.Screen).Cards do
				if view.Id ~= 1 then
					t.expect(view.Scale).toBeCloseTo(1, 1e-6)
				end
			end
			teardown(s)
			-- without Redesign: no ring, no x1.08
			local plain = setup(template, false)
			plain.Screen:Step(frame(1))
			plain.Screen:Step(frame(1.8))
			t.expect(topOf(plain.Screen)).toBeNil()
			for _, card in plain.Root.Top.Roster:GetChildren() do
				local ring = card:FindFirstChild("YouRing", true)
				if ring ~= nil then
					t.expect((ring :: GuiObject).Visible).toBe(false)
				end
			end
			teardown(plain)
		end)

		t.it("(R5) keeps four kill feed rows (five without Redesign); each new row sweeps one shine", function()
			UiFx.Configure({ ReducedMotion = false })
			for _, on in { true, false } do
				local s = setup(template, on)
				for victim = 2, 8 do
					s.Screen:OnElimination(elimination(victim, if victim % 2 == 0 then 1 else 2), 1)
				end
				s.Screen:Step(frame(1.4))
				local view = s.Screen:Inspect()
				t.expect(#view.Feed).toBe(if on then GameplayScreen.RedesignFeedRows else 5)
				if on then
					t.expect(GameplayScreen.RedesignFeedRows).toBe(4)
					t.expect(topOf(s.Screen).FeedRows).toBe(4)
					local function count(): number
						local shown = 0
						for _, row in (s.Root.KillFeed :: Instance):GetChildren() do
							if row:IsA("GuiObject") and row.Visible and sweeping(row:FindFirstChild("Shine")) then
								shown += 1
							end
						end
						return shown
					end
					-- 0.12 s after they came in (at 1) the rows' shines sweep, for 0.55 s, once
					t.expect(count() >= GameplayScreen.RedesignFeedRows).toBe(true)
					s.Screen:Step(frame(1 + GameplayScreen.FeedShineDelay + GameplayScreen.FeedShine.Duration + 0.05))
					t.expect(count()).toBe(0)
					s.Screen:Step(frame(2.2))
					t.expect(count()).toBe(0)
				else
					t.expect(view.RedesignTop).toBeNil()
				end
				teardown(s)
			end
		end)

		t.it("(lead change) sweeps one shine across the new leader's score splat 0.3 s after the point, never on a tie", function()
			UiFx.Configure({ ReducedMotion = false })
			local s = setup(template)
			local bar = s.Root.Top.TopBar
			s.Screen:Step(frame(1)) -- 50 : 49, the viewer's team (left) leads: nothing on the first look
			t.expect(topOf(s.Screen).LeadShines).toBe(0)
			scores(s.Store, 50, 50) -- a tie: no leader
			s.Screen:Step(frame(1.5))
			s.Screen:Step(frame(1.9))
			t.expect(topOf(s.Screen).LeadShines).toBe(0)
			t.expect(sweeping(bar.LimeScore.Blob) or sweeping(bar.MagentaScore.Blob)).toBe(false)
			scores(s.Store, 50, 51) -- magenta goes ahead
			s.Screen:Step(frame(2))
			s.Screen:Step(frame(2.2))
			t.expect(sweeping(bar.MagentaScore.Blob)).toBe(false) -- not yet
			s.Screen:Step(frame(2 + GameplayScreen.LeadShineDelay + 0.35))
			t.expect(sweeping(bar.MagentaScore.Blob)).toBe(true)
			t.expect(sweeping(bar.LimeScore.Blob)).toBe(false)
			local top = topOf(s.Screen)
			t.expect(top.LeadShines).toBe(1)
			t.expect(top.LeadSide).toBe("Right")
			s.Screen:Step(frame(2 + GameplayScreen.LeadShineDelay + GameplayScreen.LeadShine.Duration + 0.05))
			t.expect(sweeping(bar.MagentaScore.Blob)).toBe(false) -- one sweep
			scores(s.Store, 50, 52) -- the same leader scores again: no shine
			s.Screen:Step(frame(3.5))
			s.Screen:Step(frame(3.5 + GameplayScreen.LeadShineDelay + 0.35))
			t.expect(sweeping(bar.MagentaScore.Blob)).toBe(false)
			t.expect(topOf(s.Screen).LeadShines).toBe(1)
			scores(s.Store, 53, 52) -- lime takes it back: the left splat shines
			s.Screen:Step(frame(4.5))
			s.Screen:Step(frame(4.5 + GameplayScreen.LeadShineDelay + 0.35))
			t.expect(sweeping(bar.LimeScore.Blob)).toBe(true)
			t.expect(topOf(s.Screen).LeadShines).toBe(2)
			t.expect(topOf(s.Screen).LeadSide).toBe("Left")
			teardown(s)
		end)

		t.it("(R7) warms the clock over the last 30 s, red in the last 10 where its number stamps each second; 1:00 and 0:30 punch it", function()
			-- the heat (0 .. 1; the red copy shows it x0.9) and the number's stamp
			t.expect(GameplayScreen.clockHeat(nil)).toBe(0)
			t.expect(GameplayScreen.clockHeat(45)).toBe(0)
			t.expect(GameplayScreen.clockHeat(30)).toBeCloseTo(0, 1e-9)
			t.expect(GameplayScreen.clockHeat(25)).toBeCloseTo(0.0625, 1e-9)
			t.expect(GameplayScreen.clockHeat(10.5)).toBeCloseTo(0.24375, 1e-9)
			t.expect(GameplayScreen.clockHeat(5)).toBeCloseTo(0.7, 1e-9) -- a second begins: the flash
			t.expect(GameplayScreen.clockHeat(4.85)).toBeCloseTo(0.625, 1e-6) -- half of it 0.15 s in
			t.expect(GameplayScreen.clockHeat(4.6)).toBeCloseTo(0.55, 1e-9)
			t.expect(GameplayScreen.clockHeat(4.98, true)).toBeCloseTo(0.55, 1e-9) -- steady (reduced motion)
			t.expect(GameplayScreen.clockHeat(0)).toBeCloseTo(0.55, 1e-9)
			t.expect(GameplayScreen.clockStamp(4.9)).toBeCloseTo(HudMotion.stamp(0.1, GameplayScreen.ClockStampFrom), 1e-6)
			t.expect(GameplayScreen.clockStamp(12)).toBe(1)
			t.expect(GameplayScreen.clockStamp(0)).toBe(1)
			-- on the screen
			UiFx.Configure({ ReducedMotion = false })
			local s = setup(template)
			local timer = s.Root.Top.TopBar.Timer
			local heat = timer.Splat:FindFirstChild("Heat") :: ImageLabel
			t.expect(heat).never.toBeNil()
			t.expect(heat.Archivable).toBe(false)
			t.expect(heat.ImageColor3).toBe(RED)
			t.expect(heat.Image).toBe(timer.Splat.Image)
			local number = timer.Time.Text :: TextLabel
			s.Screen:Step(frame(1, 45))
			t.expect(heat.Visible).toBe(false)
			s.Screen:Step(frame(1.5, 25))
			t.expect(heat.Visible).toBe(true)
			t.expect(heat.ImageTransparency).toBeCloseTo(1 - 0.0625 * 0.9, 1e-3)
			-- the last ten seconds: red, and the number stamps as each second begins (from x1.4)
			s.Screen:Step(frame(2, 4.98))
			t.expect(heat.ImageTransparency).toBeCloseTo(1 - GameplayScreen.clockHeat(4.98) * 0.9, 1e-3)
			t.expect(heat.ImageTransparency < 0.45).toBe(true)
			local stamp = timer.Time:FindFirstChild("HudPop") :: UIScale
			t.expect(stamp).never.toBeNil()
			t.expect(stamp.Scale).toBeCloseTo(HudMotion.stamp(0.02, GameplayScreen.ClockStampFrom), 1e-3)
			t.expect(stamp.Scale > 1.2).toBe(true)
			t.expect(number.Text).toBe("0:05")
			t.expect(number.TextColor3).toBe(RED)
			s.Screen:Step(frame(2.8, 4.1)) -- the stamp has landed; the flash is over
			t.expect(stamp.Scale).toBe(1)
			t.expect(heat.ImageTransparency).toBeCloseTo(1 - 0.55 * 0.9, 1e-3)
			s.Screen:Step(frame(3.3, 2.5)) -- pink from 3 s
			t.expect(number.Text).toBe("0:03")
			t.expect(number.TextColor3).toBe(GameplayScreen.ClockPink)
			-- 1:00: the clock's box punches x1.1 (a jump up, e.g. a new round, doesn't)
			s.Screen:Step(frame(4, 61.4))
			t.expect(heat.Visible).toBe(false)
			s.Screen:Step(frame(4.5, 60.9))
			s.Screen:Step(frame(5, 60))
			t.expect(topOf(s.Screen).ClockPunchAt).toBe(5)
			s.Screen:Step(frame(5 + InkSplat.scaled(0.06), 59.76))
			local box = timer:FindFirstChild("HudMotion") :: UIScale
			t.expect(box).never.toBeNil()
			t.expect(box.Scale).toBeCloseTo(GameplayScreen.ClockPunch, 1e-3)
			s.Screen:Step(frame(5 + InkSplat.punchEnd() + 0.05, 59))
			t.expect(box.Scale).toBe(1)
			-- a jump down past 0:30 doesn't punch; the clock running past it does
			s.Screen:Step(frame(6.5, 30.5))
			t.expect(topOf(s.Screen).ClockPunchAt).toBe(5)
			s.Screen:Step(frame(7, 30))
			t.expect(topOf(s.Screen).ClockPunchAt).toBe(7)
			teardown(s)
		end)

		t.it("(D10) lands the top at match start: the clock first, every card hidden until its delay and at rest after", function()
			UiFx.Configure({ ReducedMotion = false })
			local motion = HudMotion.new({
				Reduced = function(): boolean
					return false
				end,
			})
			motion:Intro(10)
			local s = setup(template, nil, motion)
			local bar = s.Root.Top.TopBar
			local tilt = bar.LimeScore.Rotation
			s.Screen:Step(frame(10.2))
			local first = topOf(s.Screen).Cards
			t.expect(#first).toBe(10)
			for _, card in first do
				t.expect(card.Scale < 0.002).toBe(true) -- every card waits at least 0.4 s
			end
			local clock = bar.Timer:FindFirstChild("HudMotion") :: UIScale
			t.expect(clock).never.toBeNil()
			t.expect(clock.Scale > 0.5).toBe(true) -- the clock is landing already
			-- the middle card (slot 5) lands first: hidden just before its delay, at rest once landed
			local step = HudMotion.IntroSteps.Card5
			s.Screen:Step(frame(10 + step.Delay - 0.02))
			t.expect(cardOf(s.Screen, 5).Scale < 0.002).toBe(true)
			s.Screen:Step(frame(10 + step.Delay + 0.1))
			t.expect(cardOf(s.Screen, 5).Scale > 0.05).toBe(true)
			s.Screen:Step(frame(10 + step.Delay + InkSplat.landEnd(step.Preset) + 0.01))
			t.expect(cardOf(s.Screen, 5).Scale).toBeCloseTo(1, 1e-6)
			-- after the assembly everything rests: the viewer's card at x1.08
			s.Screen:Step(frame(10 + HudMotion.IntroLength + 0.05))
			for _, card in topOf(s.Screen).Cards do
				t.expect(card.Scale).toBeCloseTo(if card.Id == 1 then GameplayScreen.YouScale else 1, 1e-6)
			end
			t.expect(clock.Scale).toBe(1)
			for _, part in { s.Root.Top.GoalLabel, s.Root.ModeLabel, s.Root.KillFeed } do
				local scale = (part :: Instance):FindFirstChild("HudMotion") :: UIScale?
				t.expect(scale ~= nil and scale.Scale == 1).toBe(true)
				t.expect((part :: GuiObject).Rotation).toBe(0)
			end
			t.expect((bar.LimeScore:FindFirstChild("HudPop") :: UIScale).Scale).toBe(1)
			t.expect((bar.MagentaScore:FindFirstChild("HudPop") :: UIScale).Scale).toBe(1)
			t.expect(bar.LimeScore.Rotation).toBe(tilt)
			teardown(s)
		end)

		t.it("with reduced motion: no stamps, punches, droplets or shines; the cards still grey and the clock still warms", function()
			UiFx.Configure({ ReducedMotion = true })
			InkSplat.Configure({ Tier = high })
			local s = setup(template)
			local timer = s.Root.Top.TopBar.Timer
			s.Screen:Step(frame(1, 25))
			s.Screen:Step(frame(1.6, 4.98))
			local stamp = timer.Time:FindFirstChild("HudPop") :: UIScale?
			t.expect(stamp == nil or stamp.Scale == 1).toBe(true)
			t.expect((timer.Splat.Heat :: ImageLabel).ImageTransparency).toBeCloseTo(1 - 0.55 * 0.9, 1e-3) -- no flash
			s.Screen:OnElimination(elimination(3, 2), 2)
			s.Store:ApplyAttribute(3, ATTR.Alive, false)
			s.Screen:Step(frame(2, 4))
			s.Screen:Step(frame(2.1, 3.9))
			local dead = cardOf(s.Screen, 3)
			t.expect(dead.Dead).toBe(true)
			t.expect(dead.Grey).toBeCloseTo(0.4, 1e-3)
			local card = s.Root.Top.Roster:FindFirstChild(dead.Name) :: any
			local xScale = card.Dead:FindFirstChild("HudMotion") :: UIScale?
			t.expect(xScale == nil or xScale.Scale == 1).toBe(true)
			t.expect(#droplets(s.Root)).toBe(0)
			scores(s.Store, 50, 51) -- a lead change: no shine
			s.Screen:Step(frame(2.5, 3.5))
			s.Screen:Step(frame(3, 3))
			t.expect(sweeping(s.Root.Top.TopBar.MagentaScore.Blob)).toBe(false)
			t.expect(topOf(s.Screen).LeadShines).toBe(0)
			s.Store:ApplyAttribute(3, ATTR.Alive, true)
			s.Screen:Step(frame(3.5, 2.5))
			s.Screen:Step(frame(3.5 + InkSplat.scaled(0.06), 2.26))
			t.expect(cardOf(s.Screen, 3).Scale).toBe(1) -- no back-in punch
			teardown(s)
		end)
	end)
end
