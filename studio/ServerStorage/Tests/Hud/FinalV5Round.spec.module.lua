--!strict
-- Hud/FinalV5Round (2026-11-18, the FinalV5 build piece E "round": reference/gameplay_ui_build/round/CHANGES.md; plan
-- reference/gameplay_ui_plan/PLAN.md §5 M15-M19, E1, E3, E4, §8 D4, D7, D14-D17, D19, D29) — on copies of the FinalV5 and
-- FinalV4 templates (found by Version under StarterGui.UI and its Drafts, so it runs before and after the swap):
--   * GameplayHUDNew.RoundEnd (hosted by Final.Roster): ROUND WON / LOST / DRAW from the RoundOver banner's WinnerTeamId
--     vs your team, WON's flash only on WON, the slam / fade-in numbers, the hold until the next round, a cover (the HUD
--     away), the duel's end or HoldMax; MATCH POINT from TeamScores vs ScoreLimit - 1 (and sudden death); the top 10 out
--     and back (D17); a splatted viewer and a viewer without a team see nothing; the band's toast taken
--   * HudCallouts: skips the taken toast, holds SpotCallout while the words show, the template's font
--   * HitInk: the red edge flash (0.05 s in, 0.12 s held, 0.26 s out, a new hit restarts it); the goo off on V5 only
--   * StripFeed: 4 rows at the board's spot in Luckiest Guy, the whole-row slide in / step / leave, your splats on the dark
--     strip; GameplayScreen's queue of 4
--   * FinalV4 unchanged: no round-end words or flash, the goo, FredokaOne, 5 rows, the wipe, the gold strip

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local MatchHudFolder = Client.Controllers.UIController.MatchHud
local HudNewFolder = MatchHudFolder.Screens.GameplayHUDNew
local RoundEnd = require(HudNewFolder.RoundEnd)
local Roster = require(HudNewFolder.Final.Roster)
local Goo = require(HudNewFolder.Final.Goo)
local HudCallouts = require(MatchHudFolder.Screens.HudCallouts)
local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen)
local HitInk = require(MatchHudFolder.Screens.GameplayScreen.HitInk)
local StripFeed = require(MatchHudFolder.Screens.GameplayScreen.StripFeed)
local Store = require(MatchHudFolder.Store)
local Ui = require(MatchHudFolder.Ui)
local KillBarModel = require(MatchHudFolder.Models.KillBarModel)
local UiFx = require(Client.UI.UiFx)

local ATTR = Keys.CombatantAttributes
local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")
local DT = 1 / 60
local K = 1 / 0.92 -- the V5 rows' scale over the live x0.92

-- the template with this Version: the live one or a parked / draft copy
local function template(version: string): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	for _, holder in { ui, ui:FindFirstChild("Drafts") } do
		if holder ~= nil then
			for _, gui in holder:GetChildren() do
				if gui:IsA("ScreenGui") and gui:GetAttribute("Version") == version then
					return gui
				end
			end
		end
	end
	return nil
end

-- a detached copy (no scripts run in it)
local function copyOf(version: string): (Folder, ScreenGui?)
	local host = Instance.new("Folder")
	host.Name = "FinalV5RoundSpec"
	local source = template(version)
	if source == nil then
		return host, nil
	end
	local gui = source:Clone()
	gui.Parent = host
	return host, gui
end

-- a Duel: 2 v 2, you are id 1 (team 1, lime); first to 3 round wins
local function world(): any
	local store = Store.new()
	store:SetTeam(1, "Lime", LIME)
	store:SetTeam(2, "Magenta", MAGENTA)
	for id = 1, 4 do
		store:ApplyAttribute(id, ATTR.DisplayName, string.format("P%d", id))
		store:ApplyAttribute(id, ATTR.TeamId, if id % 2 == 1 then 1 else 2)
		store:ApplyAttribute(id, ATTR.Kills, 5 - id)
		store:ApplyAttribute(id, ATTR.HP, 200)
		store:ApplyAttribute(id, ATTR.MaxHP, 200)
		store:ApplyAttribute(id, ATTR.Alive, true)
	end
	store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 1)
	store:OnMatchState({ MatchId = "duel", Phase = "Playing", ModeId = "Duel", Data = { ScoreLimit = 3 } } :: any)
	return store
end

local function phase(store: any, name: string, overtime: boolean?)
	store:OnMatchState({ MatchId = "duel", Phase = name, ModeId = "Duel", Overtime = overtime == true, Data = { ScoreLimit = 3 } } :: any)
end

local function scores(store: any, a: number, b: number)
	store:OnScores({ Teams = { { Id = 1, Score = a }, { Id = 2, Score = b } }, Combatants = {} } :: any)
end

type Rig = { Host: Folder, Gui: ScreenGui, Root: Frame, Store: any, Roster: any, T: number }

local function rig(version: string, store: any?): Rig?
	local host, gui = copyOf(version)
	if gui == nil then
		host:Destroy()
		return nil
	end
	local root = (gui :: ScreenGui):FindFirstChild("Screen") :: Frame
	local s = store or world()
	local roster = Roster.new({
		Root = root,
		Gui = gui,
		Store = s,
		Goo = Goo,
		Lib = { Ui = Ui, KillBarModel = KillBarModel },
	})
	return { Host = host, Gui = gui :: ScreenGui, Root = root, Store = s, Roster = roster, T = 0 }
end

-- steps the row (and its round end) `seconds` on the rig's clock
local function run(x: Rig, seconds: number, dt: number?)
	local step = dt or DT
	local stop = x.T + seconds
	while x.T < stop - 1e-9 do
		local d = math.min(step, stop - x.T)
		x.T += d
		x.Roster:Step({ Dt = d, Now = x.T, ServerNow = x.T, Device = "KeyboardMouse" }, { MapOpen = false }, nil)
	end
end

local function roundOver(x: Rig, winner: number, round: number?)
	local text = if winner == 0 then "ROUND DRAW!" else "ROUND OVER!"
	x.Roster:OnEvent("Notify", {
		Kind = "Banner",
		Text = text,
		Data = { Id = "RoundOver", Round = round or 2, WinnerTeamId = winner, Reason = "Elimination", Text = text },
	}, x.T)
end

local function roundStart(x: Rig, round: number)
	local text = "ROUND " .. tostring(round)
	x.Roster:OnEvent("Notify", {
		Kind = "Banner",
		Text = text,
		Data = { Id = "RoundStart", Round = round, Text = text, Duration = 60 },
	}, x.T)
end

local function view(x: Rig): any
	return (x.Roster:Inspect() :: any).RoundEnd
end

local function lower(hex: string?): string?
	return if hex ~= nil then string.lower(hex) else nil
end

local function cardsShown(x: Rig): number
	local n = 0
	for _, c in (x.Root:FindFirstChild("Top10") :: Instance):GetChildren() do
		if string.sub(c.Name, 1, 5) == "Card_" and (c :: GuiObject).Visible then
			n += 1
		end
	end
	return n
end

-- the camera's flat axes, as DamageArcModel.screenAngle reads them (a shot from `right` comes in on the right edge)
local function flatAxes(): (Vector3, Vector3)
	local cf = (Workspace.CurrentCamera :: Camera).CFrame
	local look = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	if look.Magnitude < 1e-4 then
		look = Vector3.new(cf.UpVector.X, 0, cf.UpVector.Z)
	end
	look = look.Unit
	return cf.Position, Vector3.new(-look.Z, 0, look.X)
end

-- a kill line as FeedModel.describe makes them (ids 1-4 of world(); you are 1)
local function killItem(id: number, killer: number, victim: number, now: number): { [string]: any }
	return {
		Id = id,
		CreatedAt = now,
		KillerId = killer,
		KillerName = string.format("P%d", killer),
		KillerTeam = if killer % 2 == 1 then 1 else 2,
		HasKiller = true,
		VictimId = victim,
		VictimName = string.format("P%d", victim),
		VictimTeam = if victim % 2 == 1 then 1 else 2,
		IconKind = "Weapon",
		Pictogram = "Skull",
		Mine = killer == 1 or victim == 1,
	}
end

local function rowWith(rows: { any }, itemId: number): any
	for _, row in rows do
		if row.ItemId == itemId and not row.Leaving then
			return row
		end
	end
	return nil
end

return function(t: TestKit.Context)
	t.describe("FinalV5Round", function()
		t.it("keeps the plan's numbers: your round, match point, the slam, MATCH POINT, WON's flash, the hit flash", function()
			-- D14: WinnerTeamId against your team (0 = drawn); no team, no words
			t.expect(RoundEnd.outcome(1, 1)).toBe("Won")
			t.expect(RoundEnd.outcome(2, 1)).toBe("Lost")
			t.expect(RoundEnd.outcome(0, 2)).toBe("Draw")
			t.expect(RoundEnd.outcome(1, 0)).toBeNil()
			t.expect(RoundEnd.outcome(nil, 1)).toBeNil()
			-- D15: a side one round win short of ScoreLimit, or sudden death; never once decided
			t.expect(RoundEnd.matchPoint({ 2, 1 }, 3, false)).toBe(true)
			t.expect(RoundEnd.matchPoint({ 1, 2 }, 3, false)).toBe(true)
			t.expect(RoundEnd.matchPoint({ 1, 1 }, 3, false)).toBe(false)
			t.expect(RoundEnd.matchPoint({ 1, 1 }, 3, true)).toBe(true)
			t.expect(RoundEnd.matchPoint({ 3, 1 }, 3, false)).toBe(false)
			t.expect(RoundEnd.matchPoint({ 2, 2 }, nil, false)).toBe(false)
			-- M16 / M17: the big word x2.4 -> x1 in 0.14 s Quad In; ROUND fades in 0.1 s Quad Out from +0.12 s
			local s0, a0, g0 = RoundEnd.wordsPose("Won", 0)
			t.expect(s0).toBeCloseTo(2.4, 1e-9)
			t.expect(a0).toBe(0)
			t.expect(g0).toBe(1)
			t.expect((RoundEnd.wordsPose("Won", 0.07))).toBeCloseTo(2.4 - 1.4 * 0.25, 1e-9)
			t.expect((RoundEnd.wordsPose("Lost", 0.14))).toBeCloseTo(1, 1e-9)
			local _, aMid = RoundEnd.wordsPose("Draw", 0.17)
			t.expect(aMid).toBeCloseTo(0.75, 1e-9)
			local _, aEnd = RoundEnd.wordsPose("Won", 0.22)
			t.expect(aEnd).toBeCloseTo(1, 1e-9)
			-- the way out without a cover: 0.3 s Quad Out
			local _, _, gOut = RoundEnd.wordsPose("Won", 5, 0.15)
			t.expect(gOut).toBeCloseTo(0.25, 1e-9)
			-- M19: x1.3 -> x1 in 0.15 s Back Out (it dips under 1), MATCH in 0.12 s, held 2.6 s, gone in 0.3 s Quad Out
			t.expect((RoundEnd.wordsPose("Point", 0))).toBeCloseTo(1.3, 1e-9)
			t.expect((RoundEnd.wordsPose("Point", 0.075)) < 1).toBe(true)
			t.expect((RoundEnd.wordsPose("Point", 0.15))).toBeCloseTo(1, 1e-9)
			local _, mSmall, mHold = RoundEnd.wordsPose("Point", 0.12)
			t.expect(mSmall).toBeCloseTo(1, 1e-9)
			t.expect(mHold).toBe(1)
			t.expect(select(3, RoundEnd.wordsPose("Point", 2.599))).toBe(1)
			t.expect(select(3, RoundEnd.wordsPose("Point", 2.75))).toBeCloseTo(0.25, 1e-9)
			t.expect(select(3, RoundEnd.wordsPose("Point", 2.9))).toBeCloseTo(0, 1e-9)
			-- E3: the glow at once, held 0.25 s, gone in 1.4 s Linear; E4: the streaks x1 -> x1.06 in 0.6 s Quad Out and gone
			-- in 0.6 s Quad In from +0.08 s; the speed lines at 10 %, gone in 0.8 s Quad Out from +0.1 s
			local glow, lines, linesScale, streaks, grow = RoundEnd.flashPose(0)
			t.expect(glow).toBe(1)
			t.expect(lines).toBeCloseTo(0.1, 1e-9)
			t.expect(linesScale).toBe(1)
			t.expect(streaks).toBe(1)
			t.expect(grow).toBe(1)
			t.expect((RoundEnd.flashPose(0.25))).toBe(1)
			t.expect((RoundEnd.flashPose(0.95))).toBeCloseTo(0.5, 1e-9)
			t.expect(select(5, RoundEnd.flashPose(0.3))).toBeCloseTo(1.045, 1e-9)
			t.expect(select(5, RoundEnd.flashPose(0.6))).toBeCloseTo(1.06, 1e-9)
			t.expect(select(3, RoundEnd.flashPose(0.6))).toBeCloseTo(1.03, 1e-9)
			t.expect(select(4, RoundEnd.flashPose(0.38))).toBeCloseTo(0.75, 1e-9)
			t.expect(select(4, RoundEnd.flashPose(0.68))).toBeCloseTo(0, 1e-9)
			t.expect(select(2, RoundEnd.flashPose(0.5))).toBeCloseTo(0.025, 1e-9)
			t.expect(select(2, RoundEnd.flashPose(0.9))).toBeCloseTo(0, 1e-9)
			for index, value in { RoundEnd.flashPose(1.65) } do
				t.expect(value).toBe(if index == 3 or index == 5 then 1 else 0)
			end
			-- E1: in 0.05 s Quad Out, held 0.12 s, out in 0.26 s Quad Out; a restart climbs from where it is
			t.expect(HitInk.flashAlpha(0, 0)).toBe(0)
			t.expect(HitInk.flashAlpha(0.025, 0)).toBeCloseTo(0.75, 1e-9)
			t.expect(HitInk.flashAlpha(0.05, 0)).toBe(1)
			t.expect(HitInk.flashAlpha(0.169, 0)).toBe(1)
			t.expect(HitInk.flashAlpha(0.3, 0)).toBeCloseTo(0.25, 1e-9)
			t.expect(HitInk.flashAlpha(0.43, 0)).toBeCloseTo(0, 1e-9)
			t.expect(HitInk.flashAlpha(0.025, 0.25)).toBeCloseTo(0.8125, 1e-9)
		end)

		t.it("shows ROUND WON / LOST / DRAW from the RoundOver banner; the flash only on WON; the band row is taken", function()
			local x = rig("FinalV5")
			if x == nil then
				t.fail("no FinalV5 template")
				return
			end
			local root = x.Root
			local section = root:FindFirstChild("RoundEnd") :: GuiObject
			local flash = (x.Gui:FindFirstChild("Overlays") :: Instance):FindFirstChild("RoundFlash") :: GuiObject
			t.expect(view(x) ~= nil).toBe(true)
			run(x, 1)
			t.expect(section.Visible).toBe(false)
			t.expect(flash.Visible).toBe(false)
			-- WON: your team (1) took the round
			roundOver(x, 1)
			t.expect(root:GetAttribute("RoundEndTook")).toBe("ROUND OVER!")
			t.expect(root:GetAttribute("RoundEndSpot")).toBe(true)
			run(x, DT)
			local v = view(x)
			t.expect(v.Kind).toBe("Won")
			t.expect(v.Word).toBe("WON")
			t.expect(v.Small).toBe("ROUND")
			t.expect(v.Shown).toBe(true)
			t.expect(v.Scale > 2.3).toBe(true) -- at x2.4, slamming
			t.expect(v.SmallAlpha).toBe(0) -- ROUND waits 0.12 s
			t.expect(lower(v.Gradient)).toBe("5efbc2")
			t.expect(lower(v.Edge)).toBe("0e4c4e")
			t.expect(v.Flash.Shown).toBe(true)
			t.expect(v.Flash.Glow).toBeCloseTo(1, 1e-3)
			t.expect(v.Flash.Streaks).toBeCloseTo(1, 1e-3)
			t.expect(v.Flash.Lines).toBeCloseTo(0.1, 1e-3)
			local glow = flash:FindFirstChild("Glow") :: ImageLabel
			t.expect(glow.Visible).toBe(true)
			t.expect(glow.ImageTransparency).toBeCloseTo(0, 1e-3)
			local text = ((section:FindFirstChild("Big") :: Instance):FindFirstChild("Text")) :: TextLabel
			t.expect(text.Text).toBe("WON")
			run(x, 0.25)
			v = view(x)
			t.expect(v.Scale).toBeCloseTo(1, 1e-3)
			t.expect(v.SmallAlpha).toBeCloseTo(1, 1e-3)
			t.expect(text.TextTransparency).toBeCloseTo(0, 1e-3)
			run(x, 1.6) -- 1.87 s: the flash is over, the words hold
			v = view(x)
			t.expect(v.Flash.Shown).toBe(false)
			t.expect(flash.Visible).toBe(false)
			t.expect(v.Kind).toBe("Won")
			-- LOST: the other team took it (no flash), its colours
			roundOver(x, 2)
			run(x, 0.3)
			v = view(x)
			t.expect(v.Kind).toBe("Lost")
			t.expect(v.Word).toBe("LOST")
			t.expect(lower(v.Gradient)).toBe("ff9aa8")
			t.expect(lower(v.Edge)).toBe("5c1322")
			t.expect(v.Flash.Shown).toBe(false)
			t.expect(flash.Visible).toBe(false)
			-- DRAW: WinnerTeamId 0 (no flash), the banner's own text taken
			roundOver(x, 0)
			t.expect(root:GetAttribute("RoundEndTook")).toBe("ROUND DRAW!")
			run(x, 0.3)
			v = view(x)
			t.expect(v.Kind).toBe("Draw")
			t.expect(v.Word).toBe("DRAW")
			t.expect(lower(v.Gradient)).toBe("f2f3f5")
			t.expect(lower(v.Edge)).toBe("2b2f38")
			t.expect(v.Flash.Shown).toBe(false)
			-- the shadow copy wears the edge colour
			local shadow = ((section:FindFirstChild("Big") :: Instance):FindFirstChild("Shadow")) :: TextLabel
			t.expect(shadow.Text).toBe("DRAW")
			t.expect(lower(shadow.TextColor3:ToHex())).toBe("2b2f38")
			x.Roster:Destroy()
			t.expect(section.Visible).toBe(false)
			t.expect(root:GetAttribute("RoundEndSpot")).toBeNil()
			x.Host:Destroy()
		end)

		t.it("holds the words until the next round, a cover or the duel's end; the top 10 goes out in 0.15 s and comes back", function()
			local x = rig("FinalV5")
			if x == nil then
				t.fail("no FinalV5 template")
				return
			end
			local root = x.Root
			run(x, 2) -- the row's entrance
			local cards = cardsShown(x)
			t.expect(cards >= 4).toBe(true)
			t.expect(x.Roster:Inspect().TopFade).toBe(1)
			roundOver(x, 1)
			run(x, 0.075)
			t.expect(x.Roster:Inspect().TopFade).toBeCloseTo(0.25, 0.03) -- out in 0.15 s (Quad Out)
			run(x, 0.1)
			t.expect(x.Roster:Inspect().TopFade).toBe(0)
			t.expect(cardsShown(x)).toBe(0)
			-- (M18) a survivor's words hold through the intermission
			run(x, 5, 0.1)
			t.expect(view(x).Kind).toBe("Won")
			t.expect(root:GetAttribute("RoundEndSpot")).toBe(true)
			-- the next round (no match point): the words go at once, the row comes back at once, its band row stays
			root:SetAttribute("RoundEndTook", nil)
			roundStart(x, 3)
			t.expect(root:GetAttribute("RoundEndTook")).toBeNil()
			run(x, DT)
			local v = view(x)
			t.expect(v.Kind).toBeNil()
			t.expect(v.Ended).toBe("RoundStart")
			t.expect(v.Shown).toBe(false)
			t.expect(x.Roster:Inspect().TopFade).toBe(1)
			t.expect(cardsShown(x)).toBe(cards)
			t.expect(root:GetAttribute("RoundEndSpot")).toBeNil()
			-- a cover: the HUD away (no Step) for 0.75 s+ while the words hold (your death screen and its wipe): gone at once
			roundOver(x, 2)
			run(x, 0.5)
			x.T += 1.2
			run(x, DT)
			v = view(x)
			t.expect(v.Kind).toBeNil()
			t.expect(v.Ended).toBe("Cover")
			t.expect(x.Roster:Inspect().TopFade).toBe(1)
			-- the duel ends (a phase past FinalPhase: FINISH! takes over): a 0.3 s fade
			roundOver(x, 1)
			run(x, 0.5)
			phase(x.Store, "Ended")
			run(x, 0.15)
			v = view(x)
			t.expect(v.Ending).toBe(true)
			t.expect(v.Alpha < 1 and v.Alpha > 0).toBe(true)
			run(x, 0.3)
			v = view(x)
			t.expect(v.Kind).toBeNil()
			t.expect(v.Ended).toBe("MatchEnd")
			-- a RoundOver once the duel has ended shows nothing (the band row still goes)
			roundOver(x, 1)
			run(x, DT)
			t.expect(view(x).Kind).toBeNil()
			t.expect(root:GetAttribute("RoundEndTook")).toBe("ROUND OVER!")
			-- HoldMax: no next round at all: gone after 14 s (+0.3 s)
			phase(x.Store, "Playing")
			roundOver(x, 1)
			run(x, 13.9, 0.1)
			t.expect(view(x).Kind).toBe("Won")
			run(x, 0.5, 0.1)
			v = view(x)
			t.expect(v.Kind).toBeNil()
			t.expect(v.Ended).toBe("HoldMax")
			x.Roster:Destroy()
			x.Host:Destroy()
		end)

		t.it("shows MATCH POINT 2.2 s into a round that can decide the duel (ScoreLimit - 1, sudden death), 2.6 s + 0.3 s", function()
			local x = rig("FinalV5")
			if x == nil then
				t.fail("no FinalV5 template")
				return
			end
			local root = x.Root
			run(x, 2)
			-- 1 - 1: not yet
			scores(x.Store, 1, 1)
			roundStart(x, 3)
			run(x, DT)
			t.expect(view(x).Kind).toBeNil()
			t.expect(root:GetAttribute("RoundEndTook")).toBeNil()
			-- 2 - 1: your side needs one more
			scores(x.Store, 2, 1)
			roundStart(x, 4)
			t.expect(root:GetAttribute("RoundEndTook")).toBe("ROUND 4") -- its band row would sit under the words
			-- (lead, 2026-11-18) the words wait PointDelay s for MatchTripController's "ROUND n" stamp and GO!
			t.expect(RoundEnd.PointDelay).toBeCloseTo(2.2, 1e-9)
			run(x, RoundEnd.PointDelay - 0.1)
			t.expect(view(x).Kind).toBeNil()
			t.expect(view(x).PointAt ~= nil).toBe(true)
			t.expect(x.Roster:Inspect().TopFade).toBe(1) -- the row stays until the words come
			run(x, 0.1)
			run(x, DT)
			local v = view(x)
			t.expect(v.Kind).toBe("Point")
			t.expect(v.Word).toBe("POINT")
			t.expect(v.Small).toBe("MATCH")
			t.expect(v.Round).toBe(4)
			t.expect(v.Scale).toBeCloseTo((RoundEnd.wordsPose("Point", DT)), 2e-3) -- from x1.3 (Back Out moves fast)
			t.expect(v.Scale > 1 and v.Scale < 1.3).toBe(true)
			t.expect(lower(v.Gradient)).toBe("5efbc2") -- WON's colours
			t.expect(v.Flash.Shown).toBe(false)
			run(x, 0.2)
			t.expect(view(x).Scale).toBeCloseTo(1, 1e-3)
			t.expect(x.Roster:Inspect().TopFade).toBe(0) -- the row steps aside for it too
			run(x, 2.35) -- 2.567 s: held
			t.expect(view(x).Alpha).toBe(1)
			run(x, 0.2) -- 2.767 s: fading
			v = view(x)
			t.expect(v.Alpha > 0 and v.Alpha < 0.4).toBe(true)
			run(x, 0.2) -- 2.967 s: gone
			v = view(x)
			t.expect(v.Kind).toBeNil()
			t.expect(v.Ended).toBe("Time")
			run(x, 0.2)
			t.expect(x.Roster:Inspect().TopFade).toBe(1)
			-- 1 - 2: the other side needs one more: MATCH POINT too
			root:SetAttribute("RoundEndTook", nil)
			scores(x.Store, 1, 2)
			roundStart(x, 5)
			run(x, RoundEnd.PointDelay + DT)
			t.expect(view(x).Kind).toBe("Point")
			-- sudden death (overtime, 2 - 2 would be decided by the next win): MATCH POINT
			run(x, 3.2, 0.1)
			phase(x.Store, "Playing", true)
			scores(x.Store, 1, 1)
			roundStart(x, 6)
			run(x, RoundEnd.PointDelay + DT)
			t.expect(view(x).Kind).toBe("Point")
			-- a ROUND WON during it replaces it (the row stays out)
			roundOver(x, 1)
			run(x, 0.2)
			t.expect(view(x).Kind).toBe("Won")
			t.expect(x.Roster:Inspect().TopFade).toBe(0)
			-- (lead) a RoundOver while MATCH POINT still waits drops it: the new words stay
			scores(x.Store, 2, 1)
			roundStart(x, 7)
			run(x, 1)
			roundOver(x, 2)
			run(x, RoundEnd.PointDelay)
			t.expect(view(x).Kind).toBe("Lost")
			t.expect(view(x).PointAt).toBeNil()
			x.Roster:Destroy()
			x.Host:Destroy()
		end)

		t.it("shows nothing to a splatted viewer (the band row still goes) or a viewer without a team", function()
			local x = rig("FinalV5")
			if x == nil then
				t.fail("no FinalV5 template")
				return
			end
			local root = x.Root
			run(x, 1)
			x.Roster:OnEvent("CombatantEliminated", { VictimId = 1, KillerId = 2, SourceKind = "Weapon" }, x.T)
			roundOver(x, 2)
			run(x, DT)
			local v = view(x)
			t.expect(v.Kind).toBeNil()
			t.expect(v.Ended).toBe("Splatted")
			t.expect(root:GetAttribute("RoundEndTook")).toBe("ROUND OVER!")
			t.expect(root:GetAttribute("RoundEndSpot")).toBeNil()
			-- someone else's splat doesn't count; a new round forgets yours
			roundStart(x, 3)
			x.Roster:OnEvent("CombatantEliminated", { VictimId = 2, KillerId = 1, SourceKind = "Weapon" }, x.T)
			roundOver(x, 1)
			run(x, DT)
			t.expect(view(x).Kind).toBe("Won")
			x.Roster:Destroy()
			x.Host:Destroy()
			-- no team of yours (not in the duel): nothing, and the band keeps its row
			local store = world()
			store:SetPlayerAttribute(Keys.PlayerAttributes.CombatantId, 99)
			local y = rig("FinalV5", store)
			if y == nil then
				t.fail("no FinalV5 template")
				return
			end
			run(y, 1)
			roundOver(y, 1)
			run(y, DT)
			t.expect(view(y).Kind).toBeNil()
			t.expect(y.Root:GetAttribute("RoundEndTook")).toBeNil()
			y.Roster:Destroy()
			y.Host:Destroy()
		end)

		t.it("HudCallouts skips the taken toast, holds SpotCallout while the words show and measures in the template's font", function()
			local host, gui = copyOf("FinalV5")
			if gui == nil then
				t.fail("no FinalV5 template")
				host:Destroy()
				return
			end
			local root = (gui :: ScreenGui):FindFirstChild("Screen") :: Frame
			local callouts = HudCallouts.new(root) :: any
			t.expect(callouts ~= nil).toBe(true)
			root:SetAttribute("AnnounceStack", true) -- (Final.Announce's, while it is bound)
			local function inbox(): string
				local value = root:GetAttribute("AnnounceStackInbox")
				return if type(value) == "string" then value else ""
			end
			-- the toast RoundEnd took (its text, the same MatchHud clock): skipped, and forgotten
			root:SetAttribute("RoundEndTook", "ROUND OVER!")
			root:SetAttribute("RoundEndTookAt", 10)
			callouts:Notify("ROUND OVER!", 10)
			t.expect(inbox()).toBe("")
			t.expect(root:GetAttribute("RoundEndTook")).toBeNil()
			-- any other toast is a band row as before
			callouts:Notify("ROUND 2", 10.1)
			t.expect(string.find(inbox(), "ROUND 2", 1, true) ~= nil).toBe(true)
			-- a stale take (over 1 s old) skips nothing
			root:SetAttribute("AnnounceStackInbox", nil)
			root:SetAttribute("RoundEndTook", "ROUND OVER!")
			root:SetAttribute("RoundEndTookAt", 5)
			callouts:Notify("ROUND OVER!", 20)
			t.expect(string.find(inbox(), "ROUND OVER!", 1, true) ~= nil).toBe(true)
			-- the spot: SpotCallout while the round-end words show (the band's rows give way)
			local state = { Visible = true, Remaining = 120, Live = true, Overtime = false, SpecialReady = false, SpecialKey = "X" }
			callouts:Step({ Now = 30, Dt = 0.1 }, state)
			callouts:Step({ Now = 40, Dt = 0.1 }, state)
			t.expect(root:GetAttribute("SpotCallout")).toBe(false)
			root:SetAttribute("RoundEndSpot", true)
			callouts:Step({ Now = 40.1, Dt = 0.1 }, state)
			t.expect(root:GetAttribute("SpotCallout")).toBe(true)
			root:SetAttribute("RoundEndSpot", nil)
			callouts:Step({ Now = 40.2, Dt = 0.1 }, state)
			t.expect(root:GetAttribute("SpotCallout")).toBe(false)
			-- (D29) the template's font: Luckiest Guy on FinalV5 (the call-out's line measured in it)
			local callout = root:FindFirstChild("Callout")
			local font, face = HudCallouts.fontOf(callout)
			t.expect(font).toBe(Enum.Font.LuckiestGuy)
			t.expect(string.find(face.Family, "LuckiestGuy", 1, true) ~= nil).toBe(true)
			local lg = HudCallouts.calloutLine("", "WWW OVERTIME!", 0.6, 666 / 91, Enum.Font.LuckiestGuy)
			local fredoka = HudCallouts.calloutLine("", "WWW OVERTIME!", 0.6, 666 / 91)
			local function measured(which: Enum.Font): number
				local box = Vector2.new(100000, 1000)
				local line = TextService:GetTextSize("Hg", 100, which, box).Y / 100
				return TextService:GetTextSize("WWW OVERTIME!", 100, which, box).X * 0.6 / (666 / 91) / line / 100
			end
			t.expect(lg.RestWidth).toBeCloseTo(measured(Enum.Font.LuckiestGuy), 1e-6)
			t.expect(fredoka.RestWidth).toBeCloseTo(measured(Enum.Font.FredokaOne), 1e-6)
			t.expect(math.abs(lg.RestWidth - fredoka.RestWidth) > 0.005).toBe(true)
			callouts:Destroy()
			host:Destroy()
			-- FinalV4: FredokaOne, as before
			local host4, gui4 = copyOf("FinalV4")
			if gui4 ~= nil then
				local font4 = HudCallouts.fontOf(((gui4 :: ScreenGui):FindFirstChild("Screen") :: Instance):FindFirstChild("Callout"))
				t.expect(font4).toBe(Enum.Font.FredokaOne)
			end
			host4:Destroy()
		end)

		t.it("flashes the red edge on every hit (0.05 s in, held 0.12 s, out 0.26 s; a new hit restarts it); the goo is off on V5", function()
			local host, gui = copyOf("FinalV5")
			if gui == nil then
				t.fail("no FinalV5 template")
				host:Destroy()
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local root = (gui :: ScreenGui):FindFirstChild("Screen") :: any
			local store = world()
			local screen = GameplayScreen.new({ Gui = gui :: ScreenGui, Store = store }) :: any
			local flash = root:FindFirstChild("HitFlash") :: ImageLabel
			t.expect(flash ~= nil).toBe(true)
			t.expect(root.EnemyInkBorder:GetAttribute("HitGoo")).toBe(false)
			local now = 1
			local function step(dt: number)
				now += dt
				screen:Step({ Dt = dt, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse", Camera = Workspace.CurrentCamera })
			end
			local function hit(): any
				return (screen:Inspect().HitInk :: any).Flash
			end
			step(0.1)
			t.expect(flash.Visible).toBe(false)
			local origin, right = flatAxes()
			screen:OnDamaged(2, origin + right * 60, 30, now)
			step(0.025)
			t.expect(hit().Alpha).toBeCloseTo(0.75, 2e-3)
			t.expect(flash.Visible).toBe(true)
			t.expect(flash.ImageTransparency).toBeCloseTo(0.25, 2e-3)
			step(0.025)
			t.expect(hit().Alpha).toBeCloseTo(1, 1e-3)
			step(0.1) -- 0.15 s: held
			t.expect(hit().Alpha).toBeCloseTo(1, 1e-3)
			step(0.15) -- 0.30 s: going (Quad Out)
			t.expect(hit().Alpha).toBeCloseTo(0.25, 2e-3)
			-- a new hit restarts it from there
			screen:OnDamaged(2, origin - right * 60, 20, now)
			step(0.025)
			t.expect(hit().Alpha).toBeCloseTo(0.8125, 2e-3)
			t.expect(hit().Count).toBe(2)
			step(0.5)
			t.expect(hit().Alpha).toBe(0)
			t.expect(flash.Visible).toBe(false)
			-- no goo on V5 (D4): the copy never shows, no droplets or drops
			local hits = screen:Inspect().HitInk :: any
			t.expect(hits.Hits).toBe(2)
			t.expect(hits.HitShown).toBe(false)
			t.expect(hits.Spawned).toBe(0)
			t.expect((root:FindFirstChild("HitInkBorder") :: GuiObject).Visible).toBe(false)
			-- a hit with no attacker (the sea) still flashes; the map open: no flash
			screen:OnDamaged(nil, origin + right * 60, 40, now)
			step(0.05)
			t.expect(hit().Count).toBe(3)
			step(0.5)
			screen:SetMapOpen(true)
			screen:OnDamaged(2, origin + right * 60, 40, now)
			step(0.05)
			t.expect(hit().Count).toBe(3)
			t.expect(flash.Visible).toBe(false)
			screen:SetMapOpen(false)
			-- a reset clears it
			screen:OnDamaged(2, origin + right * 60, 40, now)
			step(0.05)
			screen:Reset()
			t.expect(flash.Visible).toBe(false)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("draws the kill feed on V5: 4 rows at the board's spot in Luckiest Guy, the whole-row slide, the step, your dark strip", function()
			local host, gui = copyOf("FinalV5")
			if gui == nil then
				t.fail("no FinalV5 template")
				host:Destroy()
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local root = (gui :: ScreenGui):FindFirstChild("Screen") :: Frame
			local feedFrame = root:FindFirstChild("KillFeed") :: GuiObject
			local store = world()
			t.expect(StripFeed.rowsFor(feedFrame)).toBe(4)
			local face, fontName = StripFeed.fontOf(feedFrame)
			t.expect(fontName).toBe("LuckiestGuy")
			t.expect(string.find(face.Family, "LuckiestGuy", 1, true) ~= nil).toBe(true)
			local feed = StripFeed.new({ Feed = feedFrame, Gui = gui :: ScreenGui, Store = store, Root = root }) :: any
			local bound = feed:Inspect()
			t.expect(bound.Font).toBe("LuckiestGuy")
			t.expect(bound.Enter).toBe("Slide")
			t.expect(bound.RowsShown).toBe(4)
			t.expect(bound.YouStrips).toBe(false)
			t.expect(bound.Zoom).toBeCloseTo(K, 1e-9)
			-- five lines (oldest first; the newest yours): four rows
			local now = 10
			local items = {}
			for i = 1, 5 do
				table.insert(items, killItem(i, if i == 5 then 1 else 4, if i == 5 then 2 else 3, now))
			end
			feed:Layout(items, now, true)
			feed:Step(now, 0, false, false)
			local rows = feed:Inspect().Rows
			t.expect(#rows).toBe(4)
			t.expect(rowWith(rows, 1)).toBeNil()
			-- the newest enters: the whole row 40 px left of its place, see-through
			local newest = rowWith(rows, 5)
			t.expect(newest.ScreenLeft).toBeCloseTo(33 - 40, 0.05)
			t.expect(newest.StripTransparency).toBeCloseTo(1, 1e-3)
			t.expect(newest.KillerAlpha).toBeCloseTo(0, 1e-3)
			feed:Step(now + 0.15, 0.15, false, false)
			newest = rowWith(feed:Inspect().Rows, 5)
			t.expect(newest.ScreenLeft).toBeCloseTo(33 - 40 * 0.125, 0.05) -- Cubic Out half way: 87.5 %
			t.expect(newest.KillerAlpha).toBeCloseTo(0.875, 2e-3)
			feed:Step(now + 0.3, 0.15, false, false)
			newest = rowWith(feed:Inspect().Rows, 5)
			-- at its place: the board's newest row (bottom-left (33, 907.3), 30.72 tall), no » pop / stamp / wipe
			t.expect(newest.ScreenLeft).toBeCloseTo(33, 0.05)
			t.expect(newest.ScreenBottom).toBeCloseTo(907.3, 0.05)
			t.expect(newest.ScreenTop).toBeCloseTo(907.3 - 30.72, 0.05)
			t.expect(newest.StripTransparency).toBeCloseTo(0, 1e-3)
			t.expect(newest.Arrow).toBe(true)
			t.expect(newest.Pop).toBe(1)
			-- (D19) your splat on the dark strip, your name yellow
			t.expect(newest.Look).toBe("Normal")
			t.expect(lower(newest.Strip:ToHex())).toBe("08080b")
			t.expect(lower(newest.KillerColor:ToHex())).toBe("ffde36")
			t.expect(newest.Glow).toBe(false)
			-- the rows 35.7 px apart (board px)
			local second = rowWith(feed:Inspect().Rows, 4)
			t.expect(newest.ScreenTop - second.ScreenTop).toBeCloseTo(35.7, 0.05)
			-- a new line: the older rows step up one row in 0.2 s (Cubic Out), the oldest shown (item 2) leaves
			local was = second.ScreenTop
			table.insert(items, killItem(6, 3, 4, now + 1))
			table.remove(items, 1)
			feed:Layout(items, now + 1, true)
			feed:Step(now + 1, 0, false, false)
			feed:Step(now + 1.1, 0.1, false, false)
			local mid = rowWith(feed:Inspect().Rows, 4)
			t.expect(was - mid.ScreenTop).toBeCloseTo(35.7 * 0.875, 0.1) -- 87.5 % up at half its time
			feed:Step(now + 1.2, 0.1, false, false)
			t.expect(was - rowWith(feed:Inspect().Rows, 4).ScreenTop).toBeCloseTo(35.7, 0.05)
			-- the leaving row: 40.5 px left (Quad In) while it fades (Quad Out) over 0.3 s, gone by 0.35 s
			local leaving = nil
			for _, row in feed:Inspect().Rows do
				if row.Leaving then
					leaving = row
				end
			end
			t.expect(leaving ~= nil).toBe(true)
			feed:Layout(items, now + 2, true) -- (nothing new)
			feed:Step(now + 2, 0, false, false)
			feed:Destroy()
			host:Destroy()
		end)

		t.it("leaves a V5 row 40.5 px to the left while it fades; GameplayScreen keeps a queue of 4 rows", function()
			local host, gui = copyOf("FinalV5")
			if gui == nil then
				t.fail("no FinalV5 template")
				host:Destroy()
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local root = (gui :: ScreenGui):FindFirstChild("Screen") :: Frame
			local store = world()
			local feed = StripFeed.new({ Feed = root:FindFirstChild("KillFeed") :: GuiObject, Gui = gui :: ScreenGui, Store = store, Root = root }) :: any
			local now = 5
			feed:Layout({ killItem(1, 4, 3, now) }, now, true)
			feed:Step(now + 1, 1, false, false)
			feed:Layout({}, now + 2, true) -- it leaves
			feed:Step(now + 2.15, 0.15, false, false)
			local row = feed:Inspect().Rows[1]
			t.expect(row.Leaving).toBe(true)
			t.expect(row.ScreenLeft).toBeCloseTo(33 - 40.5 * 0.25, 0.05) -- Quad In half way
			t.expect(row.KillerAlpha).toBeCloseTo(0.25, 2e-3) -- Quad Out half way
			feed:Step(now + 2.4, 0.25, false, false)
			t.expect(#feed:Inspect().Rows).toBe(0)
			feed:Destroy()
			-- GameplayScreen sizes its queue from KillFeed's Rows: 4 lines at most on V5
			local screen = GameplayScreen.new({ Gui = gui :: ScreenGui, Store = store }) :: any
			for i = 1, 6 do
				screen:OnElimination({ VictimId = if i % 2 == 0 then 2 else 4, KillerId = if i % 2 == 0 then 3 else 1, SourceKind = "Weapon", WeaponId = "InkAK" }, 20 + i * 0.1)
			end
			t.expect(#screen:Inspect().Feed).toBe(4)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("leaves FinalV4 as it was: no round-end words or flash, the goo, FredokaOne, 5 rows, the wipe and the gold strip", function()
			local x = rig("FinalV4")
			if x == nil then
				return -- (no FinalV4 template in this place)
			end
			local root = x.Root
			t.expect(root:FindFirstChild("RoundEnd")).toBeNil()
			t.expect(root:FindFirstChild("HitFlash")).toBeNil()
			t.expect(x.Roster:Inspect().RoundEnd).toBeNil()
			run(x, 1)
			roundOver(x, 1)
			run(x, 0.3)
			t.expect(root:GetAttribute("RoundEndTook")).toBeNil()
			t.expect(root:GetAttribute("RoundEndSpot")).toBeNil()
			t.expect(x.Roster:Inspect().TopFade).toBe(1)
			x.Roster:Destroy()
			-- the hit goo, no flash
			UiFx.Configure({ ReducedMotion = false })
			local store = world()
			local screen = GameplayScreen.new({ Gui = x.Gui, Store = store }) :: any
			local now = 1
			screen:Step({ Dt = 0.1, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse", Camera = Workspace.CurrentCamera })
			local origin, right = flatAxes()
			screen:OnDamaged(2, origin + right * 60, 27, now)
			now += 0.1
			screen:Step({ Dt = 0.1, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = "KeyboardMouse", Camera = Workspace.CurrentCamera })
			local hit = screen:Inspect().HitInk :: any
			t.expect(hit.HitShown).toBe(true)
			t.expect(hit.Flash).toBeNil()
			-- a queue of 5
			for i = 1, 6 do
				screen:OnElimination({ VictimId = if i % 2 == 0 then 2 else 4, KillerId = if i % 2 == 0 then 3 else 1, SourceKind = "Weapon", WeaponId = "InkAK" }, 20 + i * 0.1)
			end
			t.expect(#screen:Inspect().Feed).toBe(5)
			screen:Destroy()
			-- the strip feed: FredokaOne, the wipe, 5 rows, x0.92 at (41, 961.5), your splat gold
			local feedFrame = root:FindFirstChild("KillFeed") :: GuiObject
			t.expect(StripFeed.rowsFor(feedFrame)).toBe(5)
			local feed = StripFeed.new({ Feed = feedFrame, Gui = x.Gui, Store = store, Root = root }) :: any
			local bound = feed:Inspect()
			t.expect(bound.Font).toBe("FredokaOne")
			t.expect(bound.Enter).toBe("Wipe")
			t.expect(bound.RowsShown).toBe(5)
			t.expect(bound.YouStrips).toBe(true)
			t.expect(bound.Zoom).toBe(1)
			feed:Layout({ killItem(1, 1, 2, 3) }, 3, true)
			feed:Step(5, 2, false, false)
			local row = feed:Inspect().Rows[1]
			t.expect(row.Look).toBe("Mine")
			t.expect(row.ScreenLeft).toBeCloseTo(StripFeed.BottomLeft.Left, 0.05)
			t.expect(row.ScreenBottom).toBeCloseTo(StripFeed.BottomLeft.Top + StripFeed.BottomLeft.Height, 0.05)
			feed:Destroy()
			x.Host:Destroy()
		end)
	end)
end
