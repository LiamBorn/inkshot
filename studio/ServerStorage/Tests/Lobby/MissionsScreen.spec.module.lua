--!strict
-- Lobby/MissionsScreen (2026-11-04, Missions build; reference/missions/build/ms-screen/CHANGES.md): PassController.Missions
-- (the binder), MissionsMotion and MissionsLayout on the CONTRACT §2 tree: StarterGui.UI.Drafts.PassScreen_Missions when
-- it exists (else the live PassScreen once it is the Missions design), else a code-built fake of the same names in Scale
-- units (the import's way). Everything is sampled at fixed binder clock times (Step), never os.clock: the binding and
-- the data (MS.DATA mapped to CONTRACT §3), M1 open numbers, M2 tabs, M3 press, M5 RESET (SURE?, flips, used, deny),
-- M6 claim (CLAIMED, dim, the reward flight E6 + count-up E7, refusals), M7 timers, M9 close, M11 PopClaim, D16 "+",
-- the layouts (PC, ultrawide pins, TV x0.92 + glyphs, phone / tablet touch canvases), the pad graph (D12) and cleanup.

local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local Fake = require(script.Parent.MissionsFake)

local Client = StarterPlayer.StarterPlayerScripts.Client
local MissionsModule = Client.Controllers.PassController.Missions
local Missions = require(MissionsModule)
local MissionsMotion = require(MissionsModule.MissionsMotion)
local MissionsLayout = require(MissionsModule.MissionsLayout)

local T = MissionsMotion.T
local NOW = 1762231560 -- server time in the specs (ResetsAt - 69240 s = "19H 14M")

------------------------------------------------------------------------------------------------ the world
type World = { Gui: ScreenGui, Binder: any, Calls: any, Reply: any, Now: { number }, Source: string }

local function world(prep: ((ScreenGui) -> ())?): World
	local gui, source = Fake.template()
	if prep ~= nil then
		prep(gui) -- the template as some import / earlier bind left it, before the binder reads it
	end
	local calls = { Back = 0, Claim = {}, Reset = 0, Plus = {}, Sounds = {} }
	local reply = { Claim = true, Reset = true, Plus = false, Revealed = true, Input = { Touch = false, TenFoot = false, Gamepad = false } }
	local now = { NOW }
	local binder = Missions.bind(gui, {
		Back = function()
			calls.Back += 1
		end,
		Claim = function(kind: string, slot: number): (boolean, string?)
			table.insert(calls.Claim, kind .. tostring(slot))
			return reply.Claim, if reply.Claim then nil else "Refused"
		end,
		Reset = function(): (boolean, string?)
			calls.Reset += 1
			return reply.Reset, if reply.Reset then nil else "Refused"
		end,
		Plus = function(kind: string): boolean
			table.insert(calls.Plus, kind)
			return reply.Plus
		end,
		Sound = function(cue: string)
			table.insert(calls.Sounds, cue)
		end,
		Revealed = function(): boolean
			return reply.Revealed
		end,
		ServerNow = function(): number
			return now[1]
		end,
		Input = function(): any
			return reply.Input
		end,
	})
	return { Gui = gui, Binder = binder, Calls = calls, Reply = reply, Now = now, Source = source }
end

local function destroy(w: World)
	w.Binder:Destroy()
	w.Gui:Destroy()
end

local function clock(w: World): number
	return w.Binder:Inspect().Clock
end

-- the binder's clock to exactly `t` (Step clamps dt to 0.25)
local function stepTo(w: World, t: number)
	local now = clock(w)
	while now < t - 1e-9 do
		w.Binder:Step(math.min(0.25, t - now))
		now = clock(w)
	end
end

local function stepFor(w: World, seconds: number)
	stepTo(w, clock(w) + seconds)
end

-- data, show, and the open's start (the first Step sees the reveal; M1 starts 0.05 s later)
local function show(w: World, patch: ((any) -> ())?): number
	w.Binder:SetData(Fake.sampleView(w.Now[1], patch), 143879, 0, w.Now[1])
	w.Binder:Shown()
	w.Binder:Step(1 / 60)
	return w.Binder:Inspect().OpenAt
end

local function open(w: World, patch: ((any) -> ())?)
	local at = show(w, patch)
	stepTo(w, at + MissionsMotion.openEnd(10) + 0.3)
end

local function item(state: any, page: string, kind: string, slot: number): any
	for _, it in state.Pages[page].Items do
		if it.Kind == kind and it.Slot == slot then
			return it
		end
	end
	return nil
end

local function has(list: { any }, value: any): boolean
	return table.find(list, value) ~= nil
end

return function(t: TestKit.Context)
	t.describe("MissionsMotion (PLAN §5 as data)", function()
		t.it("carries the plan's numbers", function()
			t.expect(T.Open.PanelSlide.Time).toBe(0.22)
			t.expect(T.Open.PanelSlide.From).toBe(-70)
			t.expect(T.Open.RingSweep.Delay).toBe(0.14)
			t.expect(T.Open.RingSweep.Time).toBe(0.45)
			t.expect(T.Open.CardSlide.Delay).toBe(0.18)
			t.expect(T.Open.CardSlide.Stagger).toBe(0.035)
			t.expect(T.Open.CardSlide.From).toBe(-14)
			t.expect(T.Open.ClaimPop.Time).toBe(0.28)
			t.expect(T.Open.ClaimPop.Style).toBe("Back")
			t.expect(T.Tab.OldList.Time).toBe(0.08)
			t.expect(T.Press.Down.To).toBe(0.94)
			t.expect(T.Hover.Peak).toBe(1.05)
			t.expect(T.Hover.GlowFrom).toBe(0.61)
			t.expect(T.Hover.GlowTo).toBe(0.21)
			t.expect(T.Reset.Window).toBe(2)
			t.expect(T.Reset.Deny.Amplitude).toBe(7)
			t.expect(T.Claim.Fly.Time).toBe(0.52)
			t.expect(T.Claim.Fly.Peak).toBe(1.35)
			t.expect(T.Complete.Chips.Delay).toBe(0.30)
			t.expect(T.Complete.Stripe.Delay).toBe(0.36)
			t.expect(T.Complete.ClaimPop.Delay).toBe(0.38)
			t.expect(T.Timer.Time).toBe(0.18)
			t.expect(T.Close.CardFold.Stagger).toBe(0.02)
			t.expect(T.Close.Screen.To).toBe(0.985)
		end)
		t.it("has the contract's switches and colours", function()
			local S = MissionsMotion.Switches
			t.expect(S.InkFx).toBe(true)
			t.expect(S.InkSize).toBe(0.6)
			t.expect(S.InkTimeScale).toBe(4)
			t.expect(S.ClickSplatSide).toBe("Left")
			t.expect(S.SelectSplat).toBe("Click")
			t.expect(S.ClickBurst).toBe(false)
			t.expect(S.ClaimSplat).toBe("OnClick")
			t.expect(S.ClaimSelectSplat).toBe(true)
			t.expect(S.ClaimReveal).toBe("PopUp")
			t.expect(MissionsMotion.Colors.Green:ToHex()).toBe("49f365")
			t.expect(MissionsMotion.Colors.Claimed:ToHex()).toBe("1b1b1b")
			t.expect(MissionsMotion.Colors.CardHover:ToHex()).toBe("343434")
		end)
		t.it("poses: press squash, M11, the shake", function()
			t.expect(MissionsMotion.press(0)).toBeCloseTo(1, 1e-6)
			t.expect(MissionsMotion.press(0.06)).toBeCloseTo(0.94, 1e-6)
			t.expect(MissionsMotion.press(0.3)).toBe(1)
			local before = MissionsMotion.complete(0.37)
			t.expect(before.ClaimVisible).toBe(false)
			t.expect(before.ClaimScale).toBe(0)
			local mid = MissionsMotion.complete(0.38 + 0.14)
			t.expect(mid.ClaimVisible).toBe(true)
			t.expect(mid.ClaimScale).toBeGreaterThan(1.05) -- Back Out overshoots
			t.expect(MissionsMotion.complete(1).Done).toBe(true)
			t.expect(MissionsMotion.shake(T.Reset.Deny, 0)).toBe(0)
			t.expect(math.abs(MissionsMotion.shake(T.Reset.Deny, 0.03))).toBeGreaterThan(1)
			t.expect(MissionsMotion.closeLength(10)).toBeCloseTo(0.46, 1e-6)
		end)
	end)

	t.describe("MissionsLayout (PLAN §6)", function()
		t.it("picks the device and its canvas", function()
			local phone = MissionsLayout.device(Vector2.new(844, 390), nil, { Touch = true })
			t.expect(phone.Name).toBe("Phone")
			local lp = MissionsLayout.compute(Vector2.new(844, 390), phone)
			t.expect(lp.Board).toBe(false)
			t.expect(lp.Canvas.Y).toBe(507)
			t.expect(lp.Canvas.X).toBeCloseTo(1097.2, 0.5)
			local tablet = MissionsLayout.device(Vector2.new(1024, 768), nil, { Touch = true })
			t.expect(tablet.Name).toBe("Tablet")
			t.expect(MissionsLayout.compute(Vector2.new(1024, 768), tablet).Canvas.Y).toBe(800)
			local wide = MissionsLayout.compute(Vector2.new(2520, 1080), MissionsLayout.device(Vector2.new(2520, 1080), nil, {}))
			t.expect(wide.Device.Name).toBe("Wide")
			t.expect(wide.PinL).toBeCloseTo(-300, 1e-6)
			t.expect(wide.PinR).toBeCloseTo(300, 1e-6)
			local tv = MissionsLayout.compute(Vector2.new(1920, 1080), MissionsLayout.device(Vector2.new(1920, 1080), "Gamepad", {}))
			t.expect(tv.Device.Safe).toBe(0.92)
			t.expect(tv.PinL).toBe(0)
			t.expect(tv.Ext).toBeCloseTo(83.48, 0.01)
		end)
		t.it("lists the board slots and the touch flow", function()
			local items = MissionsLayout.items("Challenges", 19, MissionsLayout.BOARD)
			t.expect(#items).toBe(10)
			t.expect(items[1].Y).toBe(199)
			t.expect(items[5].Key).toBe("D0")
			t.expect(items[5].Y).toBe(503)
			t.expect(items[10].Y).toBe(949)
			t.expect(#MissionsLayout.items("Rewards", 19, MissionsLayout.BOARD)).toBe(20)
			local phone = MissionsLayout.touchGeom(1097, 507, "phone")
			t.expect(phone.list.rowH).toBe(82)
			t.expect(MissionsLayout.touchGeom(1067, 800, "tablet").list.rowH).toBe(92)
			local flow = MissionsLayout.items("Challenges", 19, phone)
			t.expect(flow[2].Y - flow[1].Y).toBeCloseTo(phone.list.heads.special[3] + 10, 1e-6)
		end)
		t.it("formats like the design", function()
			t.expect(MissionsLayout.fmt(143879)).toBe("143,879")
			t.expect(MissionsLayout.fmtK(250)).toBe("250")
			t.expect(MissionsLayout.fmtK(1000)).toBe("1K")
			t.expect(MissionsLayout.fmtK(1500)).toBe("1.5K")
			t.expect(MissionsLayout.timeLeft(69240)).toBe("19H 14M")
			t.expect(MissionsLayout.claimableText(1)).toBe("1 Reward Claimable!")
			t.expect(MissionsLayout.claimableText(2)).toBe("2 Rewards Claimable!")
		end)
	end)

	t.describe("binding and data", function()
		t.it("binds the §2 tree and fills it from the view", function()
			local w = world()
			local s = w.Binder:Inspect()
			t.expect(s.Design).toBe("Missions")
			t.expect(s.Missing).toEqual({})
			t.expect(#s.Pages.Challenges.Items).toBe(10)
			t.expect(#s.Pages.Rewards.Items).toBe(20)
			w.Binder:SetData(Fake.sampleView(NOW), 143879, 0, NOW)
			stepFor(w, 0.05)
			s = w.Binder:Inspect()
			local d1 = item(s, "Challenges", "Daily", 1)
			t.expect(d1.Title).toBe("SPLAT 15 ENEMIES")
			t.expect(d1.State).toBe("claimable")
			t.expect(item(s, "Challenges", "Daily", 2).State).toBe("open")
			t.expect(item(s, "Challenges", "Special", 2).Chips[1].Text).toBe("25")
			t.expect(item(s, "Challenges", "Special", 2).Chips[2].Text).toBe("1K")
			t.expect(item(s, "Challenges", "Special", 1).Chips[1].Visible).toBe(false) -- Special 1 pays coins only
			t.expect(s.Pill).toBe("18/19")
			t.expect(s.Tag.Text).toBe("2 Rewards Claimable!")
			t.expect(s.Next).toBe("KOI CRATE")
			t.expect(s.RingTarget).toBeCloseTo((18 + 140 / 200) / 19, 1e-6)
			t.expect(item(s, "Rewards", "Tier", 17).State).toBe("claimable")
			t.expect(item(s, "Rewards", "Tier", 1).State).toBe("claimed")
			t.expect(item(s, "Rewards", "Tier", 19).State).toBe("open")
			t.expect(item(s, "Rewards", "Tier", 19).Word).toBe("CRATE")
			destroy(w)
		end)
	end)

	t.describe("M1 open", function()
		t.it("waits for the reveal, then plays the plan's stagger", function()
			local w = world()
			w.Reply.Revealed = false
			w.Binder:SetData(Fake.sampleView(NOW), 143879, 0, NOW)
			w.Binder:Shown()
			stepFor(w, 0.5)
			local s = w.Binder:Inspect()
			t.expect(s.Phase).toBe("waiting")
			t.expect(s.Parts.Panel.Alpha).toBe(0)
			t.expect(item(s, "Challenges", "Daily", 1).Alpha).toBe(0)
			w.Reply.Revealed = true
			w.Binder:Step(1 / 60)
			local at = w.Binder:Inspect().OpenAt
			t.expect(at).toBeCloseTo(clock(w) + 0.05, 1e-6)
			-- the Reward Panel: X -70 -> 0 (0.22 Cubic Out), fade 0.16 Quad Out
			stepTo(w, at + 0.11)
			s = w.Binder:Inspect()
			t.expect(s.Parts.Panel.DX).toBeCloseTo(-70 * (1 - MissionsMotion.ease(T.Open.PanelSlide, 0.5)), 1e-4)
			t.expect(s.Parts.Panel.Alpha).toBeCloseTo(MissionsMotion.ease(T.Open.PanelFade, 0.11 / 0.16), 1e-4)
			-- the ring sweeps 0 -> its value from +0.14 (0.45 Cubic Out)
			stepTo(w, at + 0.14 + 0.225)
			s = w.Binder:Inspect()
			t.expect(s.Ring).toBeCloseTo(s.RingTarget * MissionsMotion.ease(T.Open.RingSweep, 0.5), 1e-4)
			-- the first daily card (list item 5) lands at 0.18 + 0.035 x 4 = 0.32 (0.15 Cubic Out from Y -14)
			stepTo(w, at + 0.32 + 0.075)
			s = w.Binder:Inspect()
			local d1 = item(s, "Challenges", "Daily", 1)
			t.expect(d1.DY).toBeCloseTo(-14 * (1 - MissionsMotion.ease(T.Open.CardSlide, 0.5)), 1e-4)
			-- its bar fills from +0.08 after the card (0.30 Cubic Out): half way at +0.23
			stepTo(w, at + 0.32 + 0.08 + 0.15)
			s = w.Binder:Inspect()
			t.expect(item(s, "Challenges", "Daily", 1).Fill).toBeCloseTo(MissionsMotion.ease(T.Open.BarFill, 0.5), 1e-4)
			-- its CLAIM pops from +0.16 (0.28 Back Out): overshoots past 1 half way
			stepTo(w, at + 0.32 + 0.16 + 0.14)
			s = w.Binder:Inspect()
			local claim = item(s, "Challenges", "Daily", 1).Claim
			t.expect(claim.Visible).toBe(true)
			t.expect(claim.Scale).toBeGreaterThan(1.05)
			t.expect(item(s, "Challenges", "Daily", 2).Claim.Visible).toBe(false) -- not done: no CLAIM (D25)
			stepTo(w, at + MissionsMotion.openEnd(10) + 0.2)
			s = w.Binder:Inspect()
			t.expect(s.Phase).toBe("open")
			t.expect(s.Parts.Panel.DX).toBe(0)
			t.expect(item(s, "Challenges", "Daily", 6).Alpha).toBe(1)
			t.expect(s.Counters.Coins.Text).toBe("143,879")
			t.expect(s.Timers.Daily.Text).toBe("19H 14M")
			destroy(w)
		end)
	end)

	t.describe("M2 tabs, M3 press, D16", function()
		t.it("switches REWARDS <-> CHALLENGES with the plan's motion", function()
			local w = world()
			open(w)
			local t0 = clock(w)
			t.expect(w.Binder:Press("Rewards")).toBe(true)
			local s = w.Binder:Inspect()
			t.expect(s.Tab).toBe("Rewards")
			t.expect(s.Pages.Rewards.EnterMode).toBe("Tab")
			stepTo(w, t0 + 0.04)
			t.expect(w.Binder:Inspect().Pages.Challenges.Visible).toBe(true) -- the old list fades 0.08 Linear
			stepTo(w, t0 + 0.1)
			t.expect(w.Binder:Inspect().Pages.Challenges.Visible).toBe(false)
			-- the tab pops 1 -> 1.08 -> 1 (0.16) on top of the press squash
			stepTo(w, t0 + 0.6)
			s = w.Binder:Inspect()
			t.expect(s.Buttons.Rewards.Scale).toBeCloseTo(1, 1e-6)
			t.expect(item(s, "Rewards", "Tier", 17).Claim.Visible).toBe(true)
			-- the looks swapped: REWARDS wears the open art (the import authors it closed, at 1), CHALLENGES the closed one
			local subs = w.Gui:FindFirstChild("SubTabs", true) :: Instance
			local rewardsOn = (subs:FindFirstChild("RewardsBtn") :: Instance):FindFirstChild("ArtOn") :: ImageLabel
			local challengesOn = (subs:FindFirstChild("ChallengesBtn") :: Instance):FindFirstChild("ArtOn") :: ImageLabel
			t.expect(rewardsOn.ImageTransparency < 0.5).toBe(true)
			t.expect(challengesOn.ImageTransparency > 0.95).toBe(true)
			t.expect(has(w.Calls.Sounds, "UiClick")).toBe(true)
			t.expect(w.Binder:CycleTab(1)).toBe(true)
			t.expect(w.Binder:Inspect().Tab).toBe("Challenges")
			t.expect(w.Binder:CycleTab(1)).toBe(false) -- CHALLENGES is the last tab
			destroy(w)
		end)
		t.it("squashes a press 1 -> 0.94 -> 1", function()
			local w = world()
			open(w)
			local t0 = clock(w)
			w.Binder:Press("Daily")
			stepTo(w, t0 + 0.06)
			t.expect(w.Binder:Inspect().Buttons.Daily.Scale).toBeCloseTo(0.94, 1e-3)
			stepTo(w, t0 + 0.4)
			t.expect(w.Binder:Inspect().Buttons.Daily.Scale).toBeCloseTo(1, 1e-6)
			destroy(w)
		end)
		t.it("hover grows 5 % (M4) and the cards lighten", function()
			local w = world()
			open(w)
			w.Binder:Hover("Back", true)
			stepFor(w, 0.2)
			t.expect(w.Binder:Inspect().Buttons.Back.Scale).toBeCloseTo(1.05, 1e-6)
			w.Binder:Hover("Back", false)
			stepFor(w, 0.2)
			t.expect(w.Binder:Inspect().Buttons.Back.Scale).toBeCloseTo(1, 1e-6)
			destroy(w)
		end)
		t.it("the \"+\" opens the packs when the Shop can, else today's Soon!", function()
			local w = world()
			open(w)
			w.Binder:Press("Plus.Coins")
			stepFor(w, 0.1)
			t.expect(w.Calls.Plus).toEqual({ "Coins" })
			t.expect(w.Binder:Inspect().Soon.Coins).toBe(true)
			stepFor(w, 1.6)
			t.expect(w.Binder:Inspect().Soon.Coins).toBe(false)
			w.Reply.Plus = true
			w.Binder:Press("Plus.Gems")
			stepFor(w, 0.1)
			t.expect(w.Binder:Inspect().Soon.Gems).toBe(nil)
			destroy(w)
		end)
	end)

	t.describe("M6 claim", function()
		t.it("claims, turns CLAIMED, dims, flies the rewards and counts up", function()
			local w = world()
			open(w)
			local t0 = clock(w)
			t.expect(w.Binder:Press("Claim.Daily.1")).toBe(true)
			t.expect(w.Calls.Claim).toEqual({ "Daily1" })
			t.expect(item(w.Binder:Inspect(), "Challenges", "Daily", 1).Claiming).toBe(true)
			stepFor(w, 0.05)
			w.Binder:ClaimResult({ Ok = true, Kind = "Daily", Slot = 1, Coins = 250, Gems = 10 })
			w.Binder:SetData(Fake.sampleView(w.Now[1], function(v)
				v.Daily[1].Claimed = true
				v.Special[1].Progress = 1
			end), 144129, 10, w.Now[1])
			local s = w.Binder:Inspect()
			t.expect(s.Flights).toBe(10) -- 5 per chip
			t.expect(s.Counters.Coins.Pending).toBe(5)
			stepTo(w, t0 + 0.08 + 0.07)
			s = w.Binder:Inspect()
			local d1 = item(s, "Challenges", "Daily", 1)
			t.expect(d1.State).toBe("claimed")
			t.expect(d1.Claim.Done).toBeCloseTo(MissionsMotion.ease(T.Claim.Claimed, 0.5), 1e-4)
			stepTo(w, t0 + 1.6)
			s = w.Binder:Inspect()
			d1 = item(s, "Challenges", "Daily", 1)
			t.expect(d1.Claim.Done).toBe(1)
			t.expect(d1.Claim.Selectable).toBe(false)
			t.expect(d1.Dim).toBe(1)
			t.expect(d1.BodyAlpha).toBeCloseTo(0.55, 1e-4) -- D17: dimmed in place
			t.expect(s.Flights).toBe(0)
			t.expect(s.Counters.Coins.Text).toBe("144,129")
			t.expect(s.Counters.Gems.Text).toBe("10")
			-- SPECIAL counts the claim from +1.15 (0.30 Cubic Out)
			t.expect(item(s, "Challenges", "Special", 1).Count).toBe("1/3")
			destroy(w)
		end)
		t.it("a refused claim shakes and pays nothing", function()
			local w = world()
			open(w)
			w.Reply.Claim = false
			t.expect(w.Binder:Press("Claim.Daily.1")).toBe(false)
			local s = w.Binder:Inspect()
			t.expect(item(s, "Challenges", "Daily", 1).State).toBe("claimable")
			t.expect(item(s, "Challenges", "Daily", 1).Claiming).toBe(false)
			t.expect(has(w.Calls.Sounds, "UiError")).toBe(true)
			t.expect(w.Binder:Press("Claim.Daily.2")).toBe(false) -- not done: no CLAIM
			destroy(w)
		end)
	end)

	t.describe("M11 a mission done while open", function()
		t.it("fills, slides the chips, grows the stripe and pops CLAIM up", function()
			local w = world()
			open(w)
			local t0 = clock(w)
			w.Binder:SetData(Fake.sampleView(w.Now[1], function(v)
				v.Daily[3].Progress = 5
				v.Daily[3].Done = true
			end), 143879, 0, w.Now[1])
			stepTo(w, t0 + 0.37)
			local d3 = item(w.Binder:Inspect(), "Challenges", "Daily", 3)
			t.expect(d3.State).toBe("claimable")
			t.expect(d3.Fill).toBeCloseTo(1, 1e-4)
			t.expect(d3.Claim.Scale).toBe(0)
			t.expect(d3.Chip).toBeGreaterThan(0)
			stepTo(w, t0 + 0.38 + 0.14)
			d3 = item(w.Binder:Inspect(), "Challenges", "Daily", 3)
			t.expect(d3.Claim.Visible).toBe(true)
			t.expect(d3.Claim.Scale).toBeGreaterThan(1.05)
			stepTo(w, t0 + 1)
			d3 = item(w.Binder:Inspect(), "Challenges", "Daily", 3)
			t.expect(d3.Chip).toBe(1)
			t.expect(d3.Stripe).toBe(1)
			t.expect(d3.Claim.Scale).toBe(1)
			t.expect(d3.Claim.Selectable).toBe(true)
			destroy(w)
		end)
	end)

	t.describe("M5 RESET", function()
		t.it("SURE? first, then the unfinished daily cards flip to new lines", function()
			local w = world()
			open(w)
			local t0 = clock(w)
			w.Binder:Press("Reset")
			stepTo(w, t0 + 0.2)
			local s = w.Binder:Inspect()
			t.expect(s.Reset.Armed).toBe(true)
			t.expect(s.Reset.Sure).toBe(1)
			-- the red bar under SURE? shows (bug 4, live 11-05)
			t.expect((w.Binder.P.ResetSure :: GuiObject).Visible).toBe(true)
			t.expect((w.Binder.P.SureArt :: ImageLabel).ImageTransparency).toBeLessThan(0.5)
			t.expect((w.Binder.P.SureLabel :: TextLabel).TextTransparency).toBeLessThan(0.5)
			local t1 = clock(w)
			w.Binder:Press("Reset")
			t.expect(w.Calls.Reset).toBe(1)
			stepTo(w, t1 + 0.10 + 0.045)
			s = w.Binder:Inspect()
			t.expect(item(s, "Challenges", "Daily", 2).Flip).toBe("Out")
			t.expect(item(s, "Challenges", "Daily", 1).Flip).toBe(nil) -- done: it keeps its CLAIM (D4)
			-- the new lines arrive: each card flips back in with its new line (0.16 Back Out)
			w.Binder:SetData(Fake.sampleView(w.Now[1], function(v)
				v.ResetUsed = true
				v.Daily[2] = { Slot = 2, Id = "Assists", Title = "GET 8 ASSISTS", Progress = 0, Target = 8, Coins = 250, Gems = 10, Done = false, Claimed = false }
				v.Daily[3] = { Slot = 3, Id = "Special5", Title = "USE YOUR SPECIAL 5 TIMES", Progress = 0, Target = 5, Coins = 250, Gems = 10, Done = false, Claimed = false }
			end), 143879, 0, w.Now[1])
			w.Binder:ResetResult({ Ok = true, Slots = { 2, 3 } })
			stepTo(w, t1 + 1.5)
			s = w.Binder:Inspect()
			t.expect(item(s, "Challenges", "Daily", 2).Title).toBe("GET 8 ASSISTS")
			t.expect(item(s, "Challenges", "Daily", 2).Flip).toBe(nil)
			t.expect(item(s, "Challenges", "Daily", 2).FlipScale).toBe(1)
			t.expect(s.Reset.Used).toBe(true)
			t.expect(s.Reset.Dim).toBe(1)
			-- a third press: E5 deny (shake + UiError)
			w.Binder:Press("Reset")
			t.expect(w.Calls.Reset).toBe(1)
			t.expect(has(w.Calls.Sounds, "UiError")).toBe(true)
			destroy(w)
		end)
		t.it("SURE?'s red bar shows even when the template has it at 1; Destroy puts it back as authored", function()
			-- the live playtest (11-05): ResetBtn.Sure.Art read at ImageTransparency 1 at bind, skipped by the faders
			local w = world(function(gui: ScreenGui)
				local root = gui:FindFirstChild("Missions") or gui -- not the old Minimal copy
				local reset = root:FindFirstChild("ResetBtn", true) :: Instance
				local sure = reset:FindFirstChild("Sure") :: Instance
				for _, d in sure:GetDescendants() do
					if d:IsA("ImageLabel") then
						d.ImageTransparency = 1
					end
				end
			end)
			open(w)
			local art = w.Binder.P.SureArt :: ImageLabel
			t.expect(art.ImageTransparency).toBe(1) -- at rest: hidden
			local t0 = clock(w)
			w.Binder:Press("Reset")
			stepTo(w, t0 + 0.2)
			t.expect(w.Binder:Inspect().Reset.Sure).toBe(1)
			t.expect(art.ImageTransparency).toBeLessThan(0.5)
			-- Destroy leaves the visible values, never the rest pose (a later bind would read 1 as authored)
			w.Binder:Destroy()
			t.expect(art.ImageTransparency).toBe(0)
			t.expect((art.Parent :: GuiObject).Visible).toBe(false)
			w.Gui:Destroy()
		end)
		t.it("SURE? lets go after its 2 s window", function()
			local w = world()
			open(w)
			w.Binder:Press("Reset")
			stepFor(w, 2.5) -- the 2 s window, then SURE? fades out (0.12)
			local s = w.Binder:Inspect()
			t.expect(s.Reset.Armed).toBe(false)
			t.expect(s.Reset.Sure).toBe(0)
			destroy(w)
		end)
	end)

	t.describe("M7 timers, M9 close", function()
		t.it("rolls the timers when the minute changes", function()
			local w = world()
			open(w)
			w.Now[1] += 30 -- 19:14:00 -> 19:13:30 left
			w.Binder:Step(1 / 60)
			local s = w.Binder:Inspect()
			t.expect(s.Timers.Daily.Text).toBe("19H 13M")
			t.expect(s.Timers.Daily.Rolling).toBe(true)
			stepFor(w, 0.3)
			t.expect(w.Binder:Inspect().Timers.Daily.Rolling).toBe(false)
			destroy(w)
		end)
		t.it("folds the list bottom-first, fades, then goes Back once", function()
			local w = world()
			open(w)
			local t0 = clock(w)
			t.expect(w.Binder:HandleBack()).toBe(true)
			t.expect(w.Binder:Inspect().Phase).toBe("closing")
			-- the last item folds first (20 ms apart)
			stepTo(w, t0 + 0.045)
			local s = w.Binder:Inspect()
			t.expect(item(s, "Challenges", "Daily", 6).Alpha).toBeGreaterThan(-1)
			t.expect(item(s, "Challenges", "Daily", 6).Alpha < item(s, "Challenges", "Special", 1).Alpha).toBe(true)
			stepTo(w, t0 + MissionsMotion.closeLength(10) + 0.1)
			t.expect(w.Calls.Back).toBe(1)
			stepFor(w, 0.5)
			t.expect(w.Calls.Back).toBe(1)
			t.expect(w.Binder:Press("Daily")).toBe(false) -- nothing answers while it closes
			w.Binder:Hidden()
			t.expect(w.Binder:Inspect().Phase).toBe("closed")
			destroy(w)
		end)
	end)

	t.describe("layouts and the pad", function()
		t.it("phone and tablet get the touch canvases, lists scroll", function()
			local w = world()
			w.Binder:SetDevice("Phone", Vector2.new(844, 390))
			open(w)
			local s = w.Binder:Inspect()
			t.expect(s.Device).toBe("Phone")
			t.expect(s.Layout.Board).toBe(false)
			t.expect(s.Aspect).toBeCloseTo(1097.2 / 507, 1e-3)
			t.expect(s.Pages.Challenges.Scrolls).toBe(true)
			t.expect(s.Pages.Rewards.Scrolls).toBe(true)
			w.Binder:SetDevice("Tablet", Vector2.new(1024, 768))
			s = w.Binder:Inspect()
			t.expect(s.Device).toBe("Tablet")
			t.expect(s.Layout.Canvas.Y).toBe(800)
			destroy(w)
		end)
		-- 2026-11-05 (the lead's edit-mode pictures): E7's bump wrote the bind-time (board) counter sizes into the touch
		-- layout's full-canvas Coins / Gems, the touch chips kept the import's Scale and squeezed their icons, and the
		-- DAILY / RESET labels filled the whole tab height (RESET's pill hid its T)
		t.it("board -> tablet: the counters keep the touch sizes through E7's bump", function()
			local w = world()
			open(w) -- the PC board first: the bump's base used to be recorded here only
			local b = w.Binder
			b:SetDevice("Tablet", Vector2.new(1024, 768))
			stepFor(w, 0.2)
			local G = b._layout.Geom
			for key, want in { Coins = G.cur.coin, Gems = G.cur.gem } do
				local icon = b:_boxOf(b.P[key .. "Icon"])
				local amount = b:_boxOf(b.P[key .. "Amount"])
				t.expect(icon.W).toBeCloseTo(want.icon[3], 0.5)
				t.expect(icon.H).toBeCloseTo(want.icon[4], 0.5)
				t.expect(amount.H).toBeCloseTo(want.num[4], 0.5)
			end
			-- a count-up bumps from the touch size and lands back on it
			b:SetData(Fake.sampleView(w.Now[1]), 150000, 0, w.Now[1])
			stepFor(w, 0.15)
			t.expect(b:_boxOf(b.P.CoinsIcon).W).toBeLessThan(G.cur.coin.icon[3] * 1.2 + 0.5)
			stepFor(w, 2)
			t.expect(b:_boxOf(b.P.CoinsIcon).W).toBeCloseTo(G.cur.coin.icon[3], 0.5)
			destroy(w)
		end)
		t.it("touch chips: square icons, the amount 4 px right of its icon (tablet, phone)", function()
			local w = world()
			open(w)
			local b = w.Binder
			for _, dev in { { "Tablet", Vector2.new(1024, 768) }, { "Phone", Vector2.new(844, 390) } } do
				b:SetDevice(dev[1], dev[2])
				stepFor(w, 0.2)
				local fs = b._layout.Geom.row.chipFs
				local seen = 0
				for _, card in b._cards do
					for _, chip in card.Chips do
						local cf = chip.Frame :: GuiObject
						if cf.Visible and chip.Icon ~= nil and chip.Amount ~= nil then
							local ib = b:_boxOf(chip.Icon)
							local ab = b:_boxOf(chip.Amount)
							t.expect(ib.W / ib.H).toBeCloseTo(1, 0.02)
							t.expect(ib.W).toBeCloseTo(23 * fs / 20, 0.5)
							t.expect(ab.X - (ib.X + ib.W)).toBeCloseTo(4, 0.5)
							t.expect(ab.Y + ab.H / 2).toBeCloseTo(ib.Y + ib.H / 2, 0.5)
							seen += 1
						end
					end
				end
				t.expect(seen).toBeGreaterThan(10)
			end
			-- the board again: the import's square 23 px icons
			b:SetDevice(nil, Vector2.new(1920, 1080))
			stepFor(w, 0.2)
			local card = b._byKey.Daily2
			t.expect(card).never.toBeNil()
			for _, chip in card.Chips do
				local ib = b:_boxOf(chip.Icon)
				t.expect(ib.W / ib.H).toBeCloseTo(1, 0.05)
			end
			destroy(w)
		end)
		t.it("touch: DAILY / RESET labels are one line of the plan's size, centred in the plan's box", function()
			local w = world()
			open(w)
			local b = w.Binder
			for _, dev in { { "Tablet", Vector2.new(1024, 768) }, { "Phone", Vector2.new(844, 390) } } do
				b:SetDevice(dev[1], dev[2])
				stepFor(w, 0.2)
				local G = b._layout.Geom
				for key, word in { Daily = "DAILY", Reset = "RESET" } do
					local lab = G[string.lower(key)].lab
					local got = b:_boxOf(b.P[key .. "Label"])
					t.expect(got.H).toBeCloseTo(lab[5] * 1.155 * 1.155, 0.5)
					t.expect(got.Y + got.H / 2).toBeCloseTo(lab[2] + lab[4] / 2, 0.5)
					t.expect(got.X + got.W / 2).toBeCloseTo(lab[1] + lab[3] / 2, 0.5)
					-- height-limited: TextScaled draws the plan's size, not the box width's
					local tw = TextService:GetTextSize(word, math.floor(got.H), Enum.Font.FredokaOne, Vector2.new(1e5, 1e5)).X
					t.expect(tw).toBeLessThan(got.W)
				end
				local sure = b:_boxOf(b.P.SureLabel)
				t.expect(sure.H).toBeCloseTo(G.reset.lab[5] * 1.155 * 1.155, 0.5)
			end
			destroy(w)
		end)
		t.it("ultrawide pins the columns; a TV scales x0.92 and shows the glyphs", function()
			local w = world()
			w.Binder:SetDevice(nil, Vector2.new(2520, 1080))
			open(w)
			local s = w.Binder:Inspect()
			t.expect(s.Device).toBe("Wide")
			t.expect(s.Layout.PinL).toBeCloseTo(-300, 1e-6)
			t.expect(s.Pages.Challenges.Scrolls).toBe(false)
			t.expect(s.Pages.Rewards.Scrolls).toBe(true) -- 19 tiers
			w.Binder:SetDevice("Gamepad", Vector2.new(1920, 1080))
			stepFor(w, 0.1)
			s = w.Binder:Inspect()
			t.expect(s.Fit).toBeCloseTo(0.92, 1e-6)
			t.expect(s.Glyphs.LB).toBe(true)
			t.expect(s.Glyphs.X).toBe(true)
			destroy(w)
		end)
		t.it("the pad graph starts on the first CLAIM (D12)", function()
			local w = world()
			w.Binder:SetDevice("Gamepad", Vector2.new(1920, 1080))
			open(w)
			local d = w.Binder:GetDefault()
			t.expect(d).never.toBeNil()
			t.expect((d :: any).Name).toBe("ClaimBtn")
			local s = w.Binder:Inspect()
			t.expect(item(s, "Challenges", "Daily", 1).Claim.Selectable).toBe(true)
			-- ▼ from the CLAIM goes to the next card; ◀ to DAILY; DAILY ▼ RESET ▼ BACK
			local claim = d :: any
			t.expect(claim.NextSelectionDown.Name).toBe("Card_Daily2")
			t.expect(claim.NextSelectionLeft.Name).toBe("DailyBtn")
			t.expect(claim.NextSelectionLeft.NextSelectionDown.Name).toBe("ResetBtn")
			t.expect(claim.NextSelectionLeft.NextSelectionDown.NextSelectionDown.Name).toBe("BackBtn")
			-- the pad's X presses RESET (the binder's own path)
			w.Binder:Select("Card.Daily2")
			stepFor(w, 0.2)
			t.expect(w.Binder:Inspect().Focus).toBe("Card_Daily2")
			t.expect(item(w.Binder:Inspect(), "Challenges", "Daily", 2).Hover).toBe(1)
			-- nothing to claim: the first daily card
			local w2 = world()
			open(w2, function(v)
				v.Daily[1].Claimed = true
			end)
			t.expect((w2.Binder:GetDefault() :: any).Name).toBe("Card_Daily1")
			destroy(w)
			destroy(w2)
		end)
	end)

	t.describe("cleanup", function()
		t.it("Destroy removes everything it made and puts the template back", function()
			local w = world()
			open(w)
			w.Binder:Press("Plus.Coins")
			stepFor(w, 0.2)
			w.Binder:Destroy()
			local left = {}
			for _, d in w.Gui:GetDescendants() do
				if d:GetAttribute("MissionsRuntime") == true then
					table.insert(left, d:GetFullName())
				end
			end
			t.expect(left).toEqual({})
			w.Gui:Destroy()
		end)
	end)
end
