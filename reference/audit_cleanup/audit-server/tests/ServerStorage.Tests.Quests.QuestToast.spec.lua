--!strict
-- Quests/QuestToast (quest banner session, 2026-10-11; reference/quest_toast_live/CHANGES.md): the "Quest Completed"
-- banner, QuestController.QuestToast on StarterGui.UI.QuestCompletedScreen. Its timeline (the pop, the check's stamp,
-- the glow's flare and breath, the light sweeps across the whole frame, the 3-5 s hold, closing on the check and the
-- zoom into the top right, the covered HUD parts leaving and landing again), the live template's parts and attributes,
-- a whole banner on a script-free copy with a fake clock (its texts, the HUD's score bar and kill bar it covers, every
-- part put back), the queue, the round-end cut, a lobby banner, reduced motion, and the HUD's own QUEST COMPLETE!
-- call-out standing down while the banner is bound. The place is only read.
-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked V1 HUD is gone: the cover cases run on the live
-- Final template, whose clock (Timer), score splats (PointsL / PointsR) and top 10 (Top10) the banner covers now
-- (CoverParts; the list it had since the GameplayNew / Trythis HUDs is its CoverPartsPreFinal attribute).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local QuestToast = require(Controllers.QuestController.QuestToast)
local QuestEvents = require(Controllers.QuestController.QuestEvents)
local HudCallouts = require(Controllers.UIController.MatchHud.Screens.HudCallouts)
local ScreenCloner = require(Controllers.UiScreens.ScreenCloner)
local ScreenPolicy = require(Controllers.UiScreens.ScreenPolicy)

local T = QuestToast.Timing
local LOOK = QuestToast.Look
local DT = 1 / 60
local CENTER = Vector2.new(0.5, 0.5)

local function template(name: string): ScreenGui?
	local folder = ScreenCloner.FindTemplates(ReplicatedStorage, StarterGui)
	local source = if folder ~= nil then folder:FindFirstChild(name) else nil
	return if source ~= nil and source:IsA("ScreenGui") then source else nil
end

-- Script-free copies of the banner screen and the HUD under one detached host.
local function copies(): (ScreenGui?, ScreenGui?, Folder)
	local host = Instance.new("Folder")
	host.Archivable = false
	local banner = template("QuestCompletedScreen")
	local hud = template("GameplayHUDScreen")
	local bannerCopy = if banner ~= nil then ScreenCloner.CloneScreen(banner, host) else nil
	local hudCopy = if hud ~= nil then ScreenCloner.CloneScreen(hud, host) else nil
	return bannerCopy, hudCopy, host
end

-- Position / Size / Visible of every part under the banner, and the glow's transparency.
local function snapshot(gui: ScreenGui): { [string]: any }
	local banner = (gui :: any).Screen.Banner :: GuiObject
	local seen: { [string]: any } = { Banner = { banner.Position, banner.Size, banner.Visible } }
	for _, d in banner:GetDescendants() do
		local path = d:GetFullName():match("Banner%.(.+)$") or d.Name
		if d:IsA("GuiObject") then
			seen[path] = { d.Position, d.Size, d.Visible }
		elseif d:IsA("UIShadow") then
			seen[path] = d.Transparency
		elseif d:IsA("UIScale") then
			seen[path] = d.Scale
		end
	end
	return seen
end

local function hudState(): HudCallouts.State
	return { Visible = true, Remaining = 100, Live = true, Overtime = false, SpecialReady = false, SpecialKey = "F" }
end

return function(t: TestKit.Context)
	t.beforeEach(function()
		QuestEvents.reset()
	end)

	t.describe("the timeline (pure)", function()
		t.it("holds 3-5 s: until the coins are in plus a beat", function()
			t.expect(QuestToast.holdEnd(nil, 3, 5)).toBeNil() -- still coming: the caller holds up to HoldMax
			t.expect(QuestToast.holdEnd(1, 3, 5)).toBe(3)
			t.expect(QuestToast.holdEnd(-2, 3, 5)).toBe(3) -- the coins were in before it started
			t.expect(QuestToast.holdEnd(3.2, 3, 5)).toBeCloseTo(3.2 + T.After, 1e-9)
			t.expect(QuestToast.holdEnd(9, 3, 5)).toBe(5)
			t.expect(QuestToast.holdEnd(1, 4, 2)).toBe(4) -- a max under the min is the min
		end)

		t.it("pops up, stamps the check, flares the glow, then breathes and sweeps light across the whole frame", function()
			local start = QuestToast.pose(0, 4, LOOK)
			t.expect(start.Phase).toBe("Pop")
			t.expect(start.Scale).toBeCloseTo(T.PopFrom, 1e-9)
			t.expect(start.Check).toBe(0)
			t.expect(start.Glow).toBeCloseTo(1, 1e-9)
			t.expect(start.Cover).toBeCloseTo(1, 1e-9)
			t.expect(QuestToast.pose(T.PopHit, 4, LOOK).Scale).toBeCloseTo(T.PopPeak, 1e-9)
			t.expect(QuestToast.pose(T.CheckAt + 0.001, 4, LOOK).Check).toBeGreaterThan(1.5) -- it slams down from big
			t.expect(QuestToast.pose(T.GlowIn, 4, LOOK).Glow).toBeCloseTo(LOOK.GlowFlare, 1e-9)
			local held = QuestToast.pose(1.2, 4, LOOK)
			t.expect(held.Phase).toBe("Hold")
			t.expect(held.Scale).toBe(1)
			t.expect(held.Check).toBe(1)
			t.expect(held.Close).toBe(0)
			t.expect(held.Cover).toBe(0)
			t.expect(held.Banner).toBe(true)
			for i = 0, 40 do
				local glow = QuestToast.pose(T.GlowIn + T.GlowSettle + i * 0.07, 4, LOOK).Glow
				t.expect(glow >= LOOK.GlowRest - 1e-6 and glow <= LOOK.GlowRest + LOOK.GlowPulse + 1e-6).toBe(true)
			end
			t.expect(QuestToast.pose(T.ShineAt - 0.01, 4, LOOK).Shine).toBeNil()
			local middle = QuestToast.pose(T.ShineAt + LOOK.ShineDuration / 2, 4, LOOK).Shine
			t.expect(middle).never.toBeNil()
			t.expect(math.abs(middle :: number)).toBeLessThan(0.05) -- halfway across
			t.expect(QuestToast.pose(T.ShineAt + LOOK.ShineDuration + 0.01, 4, LOOK).Shine).toBeNil()
			t.expect(QuestToast.pose(T.ShineAt + LOOK.ShineEvery + 0.1, 4, LOOK).Shine).never.toBeNil()
			-- a sweep that would run into the closing never starts
			t.expect(QuestToast.pose(T.ShineAt + LOOK.ShineEvery + 0.05, T.ShineAt + LOOK.ShineEvery + 0.3, LOOK).Shine).toBeNil()
		end)

		t.it("leaves like the reference: closes on its check, zooms into the top right; the HUD parts land again", function()
			local hold = 4
			local closing = QuestToast.pose(hold + T.Close / 2, hold, LOOK)
			t.expect(closing.Phase).toBe("Close")
			t.expect(closing.Close).toBeCloseTo(0.5, 1e-9)
			t.expect(closing.Fly).toBe(0)
			t.expect(closing.Shine).toBeNil()
			local closed = QuestToast.pose(hold + T.Close, hold, LOOK)
			t.expect(closed.Close).toBe(1)
			t.expect(closed.Phase).toBe("Fly")
			local flying = QuestToast.pose(hold + T.Close + T.Fly / 2, hold, LOOK)
			t.expect(flying.Fly > 0 and flying.Fly < 0.5).toBe(true) -- it speeds up into the corner
			t.expect(flying.FlyScale < 1 and flying.FlyScale > T.FlyScale).toBe(true)
			t.expect(flying.Glow).toBeGreaterThan(closed.Glow - 1e-9) -- the glow goes out with it
			local arrived = QuestToast.pose(hold + T.Close + T.Fly, hold, LOOK)
			t.expect(arrived.Fly).toBe(1)
			t.expect(arrived.Banner).toBe(false)
			t.expect(arrived.FlyScale).toBeCloseTo(T.FlyScale, 1e-9)
			t.expect(QuestToast.pose(hold + T.CoverBack - 0.01, hold, LOOK).Cover).toBe(0)
			t.expect(QuestToast.pose(hold + T.CoverBack + T.CoverLand * 0.55, hold, LOOK).Cover).toBeCloseTo(T.CoverPeak, 1e-9)
			t.expect(arrived.Finish).toBeCloseTo(math.max(hold + T.Close + T.Fly, hold + T.CoverBack + T.CoverLand), 1e-9)
			local over = QuestToast.pose(arrived.Finish, hold, LOOK)
			t.expect(over.Phase).toBe("Done")
			t.expect(over.Cover).toBe(1)
		end)

		t.it("the white light beam: in with the flare, breathing, gone once the pill has closed", function()
			t.expect(QuestToast.pose(0, 4, LOOK).Beam).toBe(1)
			t.expect(QuestToast.pose(T.GlowIn, 4, LOOK).Beam).toBeCloseTo(0, 1e-9)
			for i = 0, 30 do
				local beam = QuestToast.pose(1 + i * 0.09, 4, LOOK).Beam
				t.expect(beam >= -1e-9 and beam <= 0.35 + 1e-9).toBe(true)
			end
			t.expect(QuestToast.pose(4 + T.Close / 2, 4, LOOK).Beam).toBeGreaterThan(0.4)
			t.expect(QuestToast.pose(4 + T.Close, 4, LOOK).Beam).toBe(1)
			t.expect(QuestToast.pose(1, 3, LOOK, true).Beam).toBe(0)
		end)

		t.it("reduced motion: it appears, holds and goes", function()
			local still = QuestToast.pose(0, 3, LOOK, true)
			t.expect(still.Scale).toBe(1)
			t.expect(still.Check).toBe(1)
			t.expect(still.Shine).toBeNil()
			t.expect(still.Cover).toBe(0)
			t.expect(still.Finish).toBe(3)
			local gone = QuestToast.pose(3, 3, LOOK, true)
			t.expect(gone.Phase).toBe("Done")
			t.expect(gone.Cover).toBe(1)
		end)

		t.it("writes the texts: thousands commas, the reward's kind, the quest", function()
			t.expect(QuestToast.commas(250)).toBe("250")
			t.expect(QuestToast.commas(1000)).toBe("1,000")
			t.expect(QuestToast.commas(1234567)).toBe("1,234,567")
			t.expect(QuestToast.format("You got {amount} {kind}", { Amount = 1000, Kind = "Coins" })).toBe("You got 1,000 Coins")
			t.expect(QuestToast.format("{quest}", { Amount = 5, Text = "Win 3 rounds" })).toBe("Win 3 rounds")
			t.expect(QuestToast.format("{amount} {kind}", {})).toBe("0 Coins")
			t.expect(QuestToast.format("100% {kind}", { Kind = "50%" })).toBe("100% 50%")
		end)
	end)

	t.describe("the live template", function()
		t.it("is registered in front of the HUD and has every part, all anchored at their centres", function()
			local gui = template("QuestCompletedScreen")
			t.expect(gui).never.toBeNil()
			if gui == nil then
				return
			end
			t.expect((Keys.UiScreens :: any).QuestCompletedScreen).toBe("QuestCompletedScreen")
			t.expect(ScreenPolicy.rule("QuestCompletedScreen").Layer).toBe("Toast")
			t.expect(ScreenPolicy.displayOrder("QuestCompletedScreen")).toBeGreaterThan(ScreenPolicy.displayOrder("GameplayHUDScreen"))
			local screen = (gui :: any).Screen
			local banner = screen.Banner
			-- (2026-10-11, user: "just remove the glow") no halo and no light beam (copies in Drafts.Backups.QuestBannerGlow)
			t.expect(banner.Glow:FindFirstChildOfClass("UIShadow")).toBeNil()
			t.expect(banner:FindFirstChild("Beam")).toBeNil()
			t.expect(banner.Plate:IsA("Frame")).toBe(true)
			t.expect(banner.Clip:IsA("CanvasGroup")).toBe(true)
			t.expect(banner.Clip:FindFirstChildOfClass("UICorner")).never.toBeNil()
			for _, name in { "Title", "Subtitle", "Reward" } do
				t.expect(banner.Clip.Content:FindFirstChild(name)).never.toBeNil()
			end
			t.expect(banner.Clip.Content.Reward:FindFirstChild("Coin")).never.toBeNil()
			t.expect(banner.Clip.Content.Reward:FindFirstChild("Amount")).never.toBeNil()
			t.expect(banner.Clip:FindFirstChild("Shine")).toBeNil() -- (2026-10-11, user) no light sweep across the banner
			t.expect(banner.Check:FindFirstChild("Fill")).never.toBeNil()
			local target = screen.FlyTarget :: GuiObject
			t.expect(target.Position.X.Scale).toBeGreaterThan(0.9) -- the top right
			t.expect(target.Position.Y.Scale).toBeLessThan(0.1)
			for _, d in gui:GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= CENTER then
					t.fail(d:GetFullName() .. " is not anchored 0.5, 0.5")
				end
			end
			t.expect(gui:GetAttribute("HoldMin")).toBe(3)
			t.expect(gui:GetAttribute("HoldMax")).toBe(5)
			t.expect(gui:GetAttribute("SubtitleFormat")).toBeA("string")
			t.expect(gui:GetAttribute("AmountFormat")).toBeA("string")
			t.expect(gui:GetAttribute("CoverScreen")).toBe("GameplayHUDScreen")
			-- the parts it covers are the HUD's clock, score splats and top 10 (the Final template's; 2026-10-28)
			local hud = template("GameplayHUDScreen")
			t.expect(hud).never.toBeNil()
			local parts = QuestToast.resolve((hud :: any).Screen, gui:GetAttribute("CoverParts") :: string)
			local names = {}
			for _, part in parts do
				table.insert(names, part.Name)
			end
			t.expect(names).toEqual({ "Timer", "PointsL", "PointsR", "Top10" })
		end)
	end)

	t.describe("a banner on a copy (fake clock)", function()
		t.it("pops up, covers the clock, the score splats and the top 10, holds while the coins pour in, leaves and puts everything back", function()
			local gui, hud, host = copies()
			if gui == nil or hud == nil then
				host:Destroy()
				t.fail("no QuestCompletedScreen / GameplayHUDScreen template")
				return
			end
			local hudRoot = (hud :: any).Screen
			local shows, hides = 0, 0
			local toast = QuestToast.bind(gui :: ScreenGui, {
				Show = function()
					shows += 1
				end,
				Hide = function()
					hides += 1
				end,
				CoverRoot = function(): Instance?
					return hudRoot
				end,
			})
			t.expect(toast).never.toBeNil()
			if toast == nil then
				host:Destroy()
				return
			end
			local before = snapshot(gui :: ScreenGui)
			local covered = { hudRoot.Timer, hudRoot.PointsL, hudRoot.PointsR, hudRoot.Top10 } :: { GuiObject }
			t.expect(toast:Queue({ Key = "k1", Text = "Win 3 rounds", Amount = 1000, Kind = "Coins", Lobby = false }, 10)).toBe(true)
			t.expect(toast:Queue({ Key = "k1", Text = "Win 3 rounds", Amount = 1000, Kind = "Coins" }, 10)).toBe(false)
			toast:Step(10)
			t.expect(shows).toBe(1)
			local seen = toast:Inspect()
			t.expect(seen.Showing).toBe("k1")
			t.expect(seen.Subtitle).toBe("You got 1,000 Coins")
			t.expect(seen.Amount).toBe("1,000 Coins")
			t.expect(seen.Covered).toBe(4)
			-- the clock, the score splats and the top 10 shrink away
			toast:Step(10 + T.CoverOut + 0.01)
			for _, part in covered do
				t.expect((part:FindFirstChild("QuestCover") :: UIScale).Scale).toBeLessThan(0.01)
			end
			-- still pouring at HoldMin: it holds; the coins are in at 13.4 -> it closes at 13.4 + After
			toast:Step(13.2)
			t.expect(toast:Inspect().Phase).toBe("Hold")
			toast:Done("k1", 13.4)
			toast:Step(13.4 + T.After - 0.05)
			t.expect(toast:Inspect().Phase).toBe("Hold")
			toast:Step(13.4 + T.After + T.Close / 2)
			t.expect(toast:Inspect().Phase).toBe("Close")
			-- the clip narrows while its content stays where it was
			local banner = (gui :: any).Screen.Banner
			local clip = banner.Clip :: GuiObject
			local content = clip:FindFirstChild("Content") :: GuiObject
			local fullWidth = (before["Clip"] :: any)[2].X.Scale
			t.expect(clip.Size.X.Scale).toBeLessThan(fullWidth)
			t.expect(clip.Size.X.Scale * content.Size.X.Scale).toBeCloseTo(fullWidth, 1e-6)
			t.expect((banner.Plate :: GuiObject).Size.X.Scale).toBeCloseTo(clip.Size.X.Scale, 1e-9)
			-- through to the end: hidden, the HUD parts back without a trace, every part as authored
			local now = 13.4 + T.After + T.Close / 2
			repeat
				now += DT
				toast:Step(now)
			until toast:Inspect().Showing == nil or now > 30
			t.expect(now < 30).toBe(true)
			t.expect(hides).toBe(1)
			for _, part in covered do
				t.expect(part:FindFirstChild("QuestCover")).toBeNil()
			end
			t.expect(snapshot(gui :: ScreenGui)).toEqual(before)
			toast:Destroy()
			host:Destroy()
		end)

		t.it("queues several Gap apart; the round-end show cuts one short; a lobby banner covers nothing", function()
			local gui, hud, host = copies()
			if gui == nil or hud == nil then
				host:Destroy()
				t.fail("no QuestCompletedScreen / GameplayHUDScreen template")
				return
			end
			local hudRoot = (hud :: any).Screen
			local cut = false
			local toast = QuestToast.bind(gui :: ScreenGui, {
				CoverRoot = function(): Instance?
					return hudRoot
				end,
				Interrupted = function(lobby: boolean): boolean
					return cut and not lobby
				end,
			}) :: QuestToast.Toast
			toast:Queue({ Key = "a", Amount = 250 }, 0)
			toast:Queue({ Key = "b", Amount = 500 }, 0.1)
			toast:Step(0)
			t.expect(toast:Inspect().Showing).toBe("a")
			t.expect(toast:Inspect().Queue).toEqual({ "b" })
			cut = true -- the round ends at 1 s
			toast:Step(1)
			t.expect(toast:Inspect().Cut).toBe(true)
			t.expect(toast:Inspect().Phase).toBe("Close")
			cut = false
			local now = 1
			repeat
				now += DT
				toast:Step(now)
			until toast:Inspect().Showing == nil or now > 10
			t.expect(now < 10).toBe(true)
			local ended = now
			toast:Step(ended + T.Gap * 0.5)
			t.expect(toast:Inspect().Showing).toBeNil() -- a short gap between two banners
			toast:Step(ended + T.Gap + 0.001)
			t.expect(toast:Inspect().Showing).toBe("b")
			toast:Clear()
			t.expect(toast:Inspect().Showing).toBeNil()
			t.expect((hudRoot.Timer :: Instance):FindFirstChild("QuestCover")).toBeNil()
			-- a lobby banner (a quest the round's end paid): no HUD to cover
			toast:Queue({ Key = "c", Amount = 1000, Lobby = true }, 20)
			toast:Step(20)
			t.expect(toast:Inspect().Showing).toBe("c")
			t.expect(toast:Inspect().Covered).toBe(0)
			toast:Destroy()
			host:Destroy()
		end)

		t.it("reduced motion: no pop or zoom; it covers the HUD at once and puts it back when it goes", function()
			local gui, hud, host = copies()
			if gui == nil or hud == nil then
				host:Destroy()
				t.fail("no QuestCompletedScreen / GameplayHUDScreen template")
				return
			end
			local hudRoot = (hud :: any).Screen
			local toast = QuestToast.bind(gui :: ScreenGui, {
				CoverRoot = function(): Instance?
					return hudRoot
				end,
				Reduced = function(): boolean
					return true
				end,
			}) :: QuestToast.Toast
			local before = snapshot(gui :: ScreenGui)
			toast:Queue({ Key = "r", Amount = 250 }, 0)
			toast:Done("r", 0)
			toast:Step(0)
			local banner = (gui :: any).Screen.Banner
			t.expect((banner:FindFirstChild("QuestPop") :: UIScale).Scale).toBe(1)
			t.expect(((hudRoot.Timer :: Instance):FindFirstChild("QuestCover") :: UIScale).Scale).toBeLessThan(0.01)
			t.expect(((hudRoot.Top10 :: Instance):FindFirstChild("QuestCover") :: UIScale).Scale).toBeLessThan(0.01)
			toast:Step(2.9)
			t.expect(toast:Inspect().Showing).toBe("r")
			toast:Step(3)
			t.expect(toast:Inspect().Showing).toBeNil()
			t.expect((hudRoot.Timer :: Instance):FindFirstChild("QuestCover")).toBeNil()
			t.expect((hudRoot.Top10 :: Instance):FindFirstChild("QuestCover")).toBeNil()
			t.expect(snapshot(gui :: ScreenGui)).toEqual(before)
			toast:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("the HUD's own call-out", function()
		t.it("stands down while the banner is bound, and comes back without it", function()
			t.expect(QuestEvents.hasBanner()).toBe(false)
			local _, hud, host = copies()
			if hud == nil then
				host:Destroy()
				t.fail("no GameplayHUDScreen template")
				return
			end
			local root = (hud :: any).Screen :: Instance
			local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
			QuestEvents.setBanner(true)
			QuestEvents.Started:Fire({ Key = "k", Text = "Win 3 rounds", Amount = 500, Kind = "Coins", Lobby = false })
			callouts:Step({ Now = 1, Dt = DT }, hudState())
			t.expect(callouts:Inspect().Quest).toBeNil()
			t.expect(callouts:Inspect().Callout).toBeNil()
			QuestEvents.setBanner(false)
			QuestEvents.Started:Fire({ Key = "k2", Text = "Win 3 rounds", Amount = 500, Kind = "Coins", Lobby = false })
			callouts:Step({ Now = 2, Dt = DT }, hudState())
			t.expect(callouts:Inspect().Quest).never.toBeNil()
			callouts:Destroy()
			host:Destroy()
			QuestEvents.setBanner(true)
			QuestEvents.reset()
			t.expect(QuestEvents.hasBanner()).toBe(false) -- reset clears it
		end)
	end)
end
