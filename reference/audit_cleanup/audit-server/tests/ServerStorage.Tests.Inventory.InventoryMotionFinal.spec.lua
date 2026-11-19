--!strict
--[[
	Inventory/InventoryMotionFinal (FinalInventory build, inv-specs, 2026-11-04; build/CONTRACT.md §5): the numbers of
	InventoryController.InventoryMotion (the lead's module) pinned to reference/final_inventory/PLAN.md §5 M1-M15, §5a
	and §5b, and where the plan says nothing, to the preview the user approved (reference/final_inventory/preview/
	finalinventory.js: "when PLAN.md and the preview disagree, the preview's numbers win"). Also the switches' defaults
	(the ★ picks D6, D7, D8, D18, D19, D26, D28, §5d), the colours (the buttons' own, the five card colours = the
	model's FinalColors), the pace rule (every control tween <= 0.30 s, no bounce on whole panels) and the helpers.
	Named ...Final because Tests/Inventory/InventoryMotion.spec already pins the old InventoryController.Motion.
	Each block collects every wrong number before it fails, so one run lists them all.
]]

local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local IC = StarterPlayer.StarterPlayerScripts.Client.Controllers.InventoryController
local M = require(IC.InventoryMotion) :: any
local InventoryModel = require(IC.InventoryModel) :: any

local EPS = 1e-9

-- Compares one spec with the plan's line; every difference goes into `bad`.
local function pin(bad: { string }, name: string, spec: any, time: number?, style: string?, dir: string?, extra: { [string]: any }?)
	if type(spec) ~= "table" then
		table.insert(bad, name .. ": missing")
		return
	end
	local function same(key: string, want: any)
		local got = spec[key]
		local ok = if type(want) == "number" and type(got) == "number" then math.abs(got - want) < 1e-6 else got == want
		if not ok then
			table.insert(bad, string.format("%s.%s = %s, want %s", name, key, tostring(got), tostring(want)))
		end
	end
	if time ~= nil then
		same("Time", time)
	end
	if style ~= nil then
		same("Style", style)
	end
	if dir ~= nil then
		same("Dir", dir)
	end
	for key, want in extra or {} do
		same(key, want)
	end
end

-- Every { Time, Style, Dir } spec under M.T, with its path.
local function allSpecs(): { { Path: string, Spec: any } }
	local out = {}
	local function walk(node: any, path: string)
		if type(node) ~= "table" then
			return
		end
		if type(node.Time) == "number" and type(node.Style) == "string" then
			table.insert(out, { Path = path, Spec = node })
			return
		end
		for key, child in node do
			walk(child, path .. "." .. tostring(key))
		end
	end
	walk(M.T, "T")
	table.sort(out, function(a, b)
		return a.Path < b.Path
	end)
	return out
end

return function(t: TestKit.Context)
	t.describe("motion M1-M15 (PLAN §5)", function()
		t.it("M1 open: cards 35 ms apart from +0.10 (14 px, 0.15 Cubic Out; fade 0.15 Quad Out), counts, coins / gems, BACK", function()
			local T, bad = M.T.Open, {}
			pin(bad, "Open.CardFade", T.CardFade, 0.15, "Quad", "Out", { Delay = 0.10, Stagger = 0.035 })
			pin(bad, "Open.CardDrop", T.CardDrop, 0.15, "Cubic", "Out", { Delay = 0.10, Stagger = 0.035, From = -14 })
			pin(bad, "Open.CountSplat", T.CountSplat, nil, nil, nil, { After = 0.08 }) -- I2: the count splat stamps in
			pin(bad, "Open.CountFade", T.CountFade, 0.10, "Quad", "Out", { After = 0.10 })
			pin(bad, "Open.CountPop", T.CountPop, 0.18, "Back", "Out", { After = 0.10, From = 0.6 })
			pin(bad, "Open.CurFade", T.CurFade, 0.16, "Quad", "Out", { Delay = 0.10, Stagger = 0.05 })
			pin(bad, "Open.CurDrop", T.CurDrop, 0.16, "Cubic", "Out", { Delay = 0.10, Stagger = 0.05, From = -18 })
			pin(bad, "Open.BackFade", T.BackFade, 0.15, "Quad", "Out", { Delay = 0.30 })
			pin(bad, "Open.BackSlide", T.BackSlide, 0.15, "Cubic", "Out", { Delay = 0.30, From = -46 })
			pin(bad, "Open.EmptyFade", T.EmptyFade, 0.18, "Quad", "Out", { Delay = 0.12 }) -- the preview's empty state
			pin(bad, "Open.EmptyDrop", T.EmptyDrop, 0.18, "Cubic", "Out", { Delay = 0.12, From = -14 })
			t.expect(bad).toEqual({})
			-- coins at +0.10, gems at +0.15; the 10th card is in at ~0.57 s, the 7th (today's items) at 0.46 s
			t.expect(M.start(T.CurDrop, 2)).toBeCloseTo(0.15, EPS)
			t.expect(M.start(T.CardDrop, 10) + T.CardDrop.Time).toBeCloseTo(0.565, EPS)
			t.expect(M.start(T.CardDrop, 7) + T.CardDrop.Time).toBeCloseTo(0.46, EPS)
		end)

		t.it("M2 hover / focus on a card: x1.04 in 0.10 Quad Out, the picture lifts 8 px (0.12 Cubic Out), the halftone to 25 %", function()
			local T, bad = M.T.Hover, {}
			pin(bad, "Hover.Grow", T.Grow, 0.10, "Quad", "Out", { Peak = 1.04 })
			pin(bad, "Hover.Lift", T.Lift, 0.12, "Cubic", "Out", { To = -8 })
			pin(bad, "Hover.LiftBack", T.LiftBack, 0.10, "Quad", "Out")
			pin(bad, "Hover.Texture", T.Texture, 0.10, "Quad", "Out", { To = 0.75 })
			pin(bad, "Hover.Leave", T.Leave, 0.10, "Quad", "Out")
			t.expect(bad).toEqual({})
		end)

		t.it("M3 press: 0.94 in 0.06 Quad In, back in 0.14 Back Out (cards 0.96); the click splat holds 0.35 s, dries 0.20 Quad In, 6 drops", function()
			local T, bad = M.T.Press, {}
			pin(bad, "Press.Down", T.Down, 0.06, "Quad", "In", { To = 0.94 })
			pin(bad, "Press.Up", T.Up, 0.14, "Back", "Out", { Delay = 0.06 })
			pin(bad, "Press.Dry", T.Dry, 0.20, "Quad", "In")
			t.expect(bad).toEqual({})
			t.expect(T.CardTo).toBeCloseTo(0.96, EPS)
			t.expect(T.Hold).toBeCloseTo(0.35, EPS)
			t.expect(T.Drops).toBe(6)
		end)

		t.it("M5 the pop-up grows from its card (0.4 -> 1, 0.24 Cubic Out), its insides stack in, the ink lands under it (I1, I5)", function()
			local T, bad = M.T.Popup, {}
			pin(bad, "Popup.Grow", T.Grow, 0.24, "Cubic", "Out", { From = 0.4 })
			pin(bad, "Popup.Fade", T.Fade, 0.10, "Quad", "Out")
			pin(bad, "Popup.CentreDrop", T.CentreDrop, 0.22, "Cubic", "Out", { From = -14, Scale = 0.94 }) -- PopFrom "Centre" (D6's other option)
			pin(bad, "Popup.TitleFade", T.TitleFade, 0.15, "Quad", "Out", { Delay = 0.10 })
			pin(bad, "Popup.TitleDrop", T.TitleDrop, 0.15, "Cubic", "Out", { Delay = 0.10, From = -10 })
			pin(bad, "Popup.OwnedFade", T.OwnedFade, 0.15, "Quad", "Out", { Delay = 0.16 })
			pin(bad, "Popup.OwnedDrop", T.OwnedDrop, 0.15, "Cubic", "Out", { Delay = 0.16, From = -10 })
			pin(bad, "Popup.ArtFade", T.ArtFade, 0.12, "Quad", "Out", { Delay = 0.13 })
			pin(bad, "Popup.ArtPop", T.ArtPop, 0.20, "Back", "Out", { Delay = 0.13, From = 0.9 })
			pin(bad, "Popup.DescFade", T.DescFade, 0.12, "Quad", "Out", { Delay = 0.20 })
			pin(bad, "Popup.DescPop", T.DescPop, 0.18, "Back", "Out", { Delay = 0.20, From = 0.8 })
			pin(bad, "Popup.BtnFade", T.BtnFade, 0.12, "Quad", "Out", { Delay = 0.20, Stagger = 0.035 })
			pin(bad, "Popup.BtnPop", T.BtnPop, 0.18, "Back", "Out", { Delay = 0.20, Stagger = 0.035, From = 0.8 })
			pin(bad, "Popup.Dim", T.Dim, 0.20, "Quad", "Out", { To = 0.35 }) -- only with PopupDim (D28: off)
			pin(bad, "Popup.XStamp", T.XStamp, nil, nil, nil, { Delay = 0.12, Drops = 4 })
			t.expect(bad).toEqual({})
			-- I1: plate colour at +0.02, the face colour 0.05 x TimeScale later; 1.36 x 1.48 of the Box at Size 0.6
			t.expect(T.FlashDelay).toBeCloseTo(0.02, EPS)
			t.expect(T.FlashGap).toBeCloseTo(0.05, EPS)
			t.expect(T.FlashInner).toBeCloseTo(0.94, EPS)
			t.expect(1 + T.FlashW * M.Ink.Size).toBeCloseTo(1.36, EPS)
			t.expect(1 + T.FlashH * M.Ink.Size).toBeCloseTo(1.48, EPS)
			t.expect(T.FlashHold).toBeCloseTo(0.25, EPS)
			t.expect(T.FlashFade).toBeCloseTo(0.40, EPS)
			-- the pop-up is in by ~0.45 s (CONTENTS + two amounts), ~0.49 s with all four buttons
			t.expect(M.start(T.BtnPop, 3) + T.BtnPop.Time).toBeCloseTo(0.45, EPS)
			t.expect(M.start(T.BtnPop, 4) + T.BtnPop.Time).toBeLessThanOrEqual(0.5)
		end)

		t.it("M6 select (hover / pad focus) a pop-up button = SelectedBuy: Rotation -2 in 0.14 Back Out, x1.05, its halftone, no ink", function()
			local T, bad = M.T.Select, {}
			pin(bad, "Select.Turn", T.Turn, 0.14, "Back", "Out", { To = -2 }) -- Roblox turns clockwise: Figma's +2 deg
			pin(bad, "Select.TurnBack", T.TurnBack, 0.10, "Quad", "Out")
			pin(bad, "Select.Grow", T.Grow, 0.10, "Quad", "Out", { Peak = 1.05 })
			pin(bad, "Select.Texture", T.Texture, 0.10, "Quad", "Out", { To = 0.75 })
			t.expect(bad).toEqual({})
		end)

		t.it("M7 CONTENTS: the crate out in 0.08 Linear, rows 35 ms apart from +0.06, bars fill 0.30 Cubic Out from +0.14; again = back", function()
			local T, bad = M.T.Contents, {}
			pin(bad, "Contents.ArtOut", T.ArtOut, 0.08, "Linear", nil)
			pin(bad, "Contents.RowFade", T.RowFade, 0.15, "Quad", "Out", { Delay = 0.06, Stagger = 0.035 })
			pin(bad, "Contents.RowDrop", T.RowDrop, 0.15, "Cubic", "Out", { Delay = 0.06, Stagger = 0.035, From = -14 })
			pin(bad, "Contents.Fill", T.Fill, 0.30, "Cubic", "Out", { Delay = 0.14, Stagger = 0.035 })
			pin(bad, "Contents.RowsOut", T.RowsOut, 0.08, "Linear", nil)
			pin(bad, "Contents.ArtBack", T.ArtBack, 0.12, "Quad", "Out", { Delay = 0.06 })
			pin(bad, "Contents.ArtPop", T.ArtPop, 0.20, "Back", "Out", { Delay = 0.06, From = 0.9 })
			t.expect(bad).toEqual({})
		end)

		t.it("M8 close the pop-up: the X lands again (6 drops), +0.06 back into its card (0.4, 0.18 Cubic In), the ink dries 0.20", function()
			local T, bad = M.T.Close, {}
			pin(bad, "Close.Shrink", T.Shrink, 0.18, "Cubic", "In", { To = 0.4 })
			pin(bad, "Close.Fade", T.Fade, 0.18, "Cubic", "In")
			pin(bad, "Close.CentreUp", T.CentreUp, 0.16, "Cubic", "In", { To = -10, Scale = 0.96 })
			pin(bad, "Close.FlashDry", T.FlashDry, 0.20, "Quad", "In")
			pin(bad, "Close.CardLook", T.CardLook, 0.10, "Quad", "Out")
			t.expect(bad).toEqual({})
			t.expect(T.XDrops).toBe(6)
			t.expect(T.After).toBeCloseTo(0.06, EPS)
		end)

		t.it("M9 open xN: 10 drops held 1.2 s, the spinner at +0.06 (540 deg/s), the hand-off fade to 0.985; E5 deny +-7 px x3 in 0.25 s", function()
			local T, bad = M.T.OpenN, {}
			pin(bad, "OpenN.SpinnerIn", T.SpinnerIn, 0.12, "Quad", "Out", { Delay = 0.06 })
			pin(bad, "OpenN.HandOff", T.HandOff, 0.20, "Cubic", "In", { To = 0.985 })
			pin(bad, "OpenN.HandOffBg", T.HandOffBg, 0.22, "Cubic", "In")
			t.expect(bad).toEqual({})
			t.expect(T.Drops).toBe(10)
			t.expect(T.Hold).toBeCloseTo(1.2, EPS) -- the preview's press.btn(key, 10, 1200)
			t.expect(T.SpinRate).toBe(540)
			t.expect(T.Timeout).toBe(4) -- today's InventoryScreenMin.SendTimeout
			local D = M.T.Deny
			t.expect(D.Px).toBe(7)
			t.expect(D.Swings).toBe(3)
			t.expect(D.Time).toBeCloseTo(0.25, EPS)
			t.expect(D.Flick > 0 and D.Flick <= 0.3).toBe(true)
			t.expect(D.NoticeFor).toBe(3) -- today's InventoryScreenMin.NoticeFor
		end)

		t.it("M10 back from the crate frame: no wipe, fade 0.20 + 0.985 -> 1 in 0.22, counts at +0.25, the pop-up's xN pops x1.12", function()
			local T, bad = M.T.Return, {}
			pin(bad, "Return.Fade", T.Fade, 0.20, "Quad", "Out")
			pin(bad, "Return.Scale", T.Scale, 0.22, "Cubic", "Out", { From = 0.985 })
			pin(bad, "Return.Bg", T.Bg, 0.20, "Quad", "Out")
			-- the preview: pop.cntN = node(..., { popK = 0.12 }), popIt(200) -> 0.20 s Quad Out, peak 1 + 0.12
			pin(bad, "Return.OwnedPop", T.OwnedPop, 0.20, "Quad", "Out", { Peak = 1.12 })
			t.expect(bad).toEqual({})
			t.expect(T.CountsAt).toBeCloseTo(0.25, EPS)
			t.expect(T.CoinsAfter).toBeCloseTo(0.10, EPS)
			t.expect(T.EmptyClose).toBeCloseTo(0.75, EPS) -- M11: none left, the pop-up closes (no X ink) ...
			t.expect(T.EmptyLeave).toBeCloseTo(0.98, EPS) -- ... and the card leaves
		end)

		t.it("M11 a stack runs out: the card to 0.85 + fade (0.18 Cubic In), its splat dries, the rest slide back 30 ms apart from +0.12", function()
			local T, bad = M.T.Leave, {}
			pin(bad, "Leave.Card", T.Card, 0.18, "Cubic", "In", { To = 0.85 })
			pin(bad, "Leave.SplatDry", T.SplatDry, 0.30, "Quad", "In", { To = 0.85 }) -- I8
			pin(bad, "Leave.CountFade", T.CountFade, 0.15, "Quad", "In")
			pin(bad, "Leave.Slide", T.Slide, 0.22, "Cubic", "Out", { Delay = 0.12, Stagger = 0.03 })
			pin(bad, "Leave.Corners", T.Corners, 0.22, "Cubic", "Out", { Delay = 0.12 }) -- D31: the corner splats follow
			t.expect(bad).toEqual({})
		end)

		t.it("M12 crates arrive / the buttons re-lay: roll 0.18, bump x1.15, 3 drops, slide 0.22, shrink to 0.6, a new one pops at +0.16 (0.28 Back Out)", function()
			local T, bad = M.T.Arrive, {}
			pin(bad, "Arrive.Roll", T.Roll, 0.18, "Cubic", "Out") -- E6
			pin(bad, "Arrive.Bump", T.Bump, 0.20, "Quad", "Out", { Peak = 1.15 })
			pin(bad, "Arrive.Slide", T.Slide, 0.22, "Cubic", "Out")
			pin(bad, "Arrive.Shrink", T.Shrink, 0.16, "Cubic", "In", { To = 0.6 })
			pin(bad, "Arrive.Pop", T.Pop, 0.28, "Back", "Out", { From = 0 }) -- Missions' M11 pattern
			pin(bad, "Arrive.PopFade", T.PopFade, 0.12, "Quad", "Out")
			t.expect(bad).toEqual({})
			t.expect(T.PopDelay).toBeCloseTo(0.16, EPS)
			t.expect(T.RollSwap).toBeCloseTo(0.20, EPS)
			t.expect(T.Drops).toBe(3) -- I7
		end)

		t.it("E7 a refund: the coins count up 0.60 Cubic Out, +N rises 22 px over 0.9 s, the icon bumps x1.18 twice, a gold dot", function()
			local T, bad = M.T.Coins, {}
			pin(bad, "Coins.CountUp", T.CountUp, 0.60, "Cubic", "Out")
			pin(bad, "Coins.Gain", T.Gain, 0.90, "Linear", nil, { Rise = 22 })
			pin(bad, "Coins.IconBump", T.IconBump, 0.16, "Quad", "Out", { Peak = 1.18, Again = 0.45 })
			t.expect(bad).toEqual({})
			t.expect(T.Drops).toBe(3) -- I9
		end)

		t.it("M13 close the screen: cards fold bottom-first (0.09 Quad In, 20 ms apart, -10 px), then all fades to 0.985 in 0.20", function()
			local T, bad = M.T.CloseScreen, {}
			pin(bad, "CloseScreen.CardFold", T.CardFold, 0.09, "Quad", "In", { Stagger = 0.02, To = -10 })
			pin(bad, "CloseScreen.All", T.All, 0.20, "Cubic", "In", { To = 0.985 })
			pin(bad, "CloseScreen.Bg", T.Bg, 0.22, "Cubic", "In")
			t.expect(bad).toEqual({})
			-- the preview starts the whole fade at 20 ms x n + 40 ms (n folding cards) = Stagger * n + AllAfter
			t.expect(T.CardFold.Stagger * 7 + T.AllAfter).toBeCloseTo(0.18, EPS)
			t.expect(T.CardFold.Stagger * 7 + T.AllAfter + T.All.Time).toBeLessThanOrEqual(0.45) -- ~0.45 s in all (§5 M13)
		end)

		t.it("M14 scroll 0.45-0.75 Cubic Out, M15 the ring glides 0.12 Cubic Out (4 px), E3 pops 0.22 Quad Out x1.08", function()
			local bad = {}
			pin(bad, "Scroll", M.T.Scroll, 0.52, "Cubic", "Out", { Min = 0.45, Max = 0.75 })
			pin(bad, "Ring", M.T.Ring, 0.12, "Cubic", "Out", { Fade = 0.12, Stroke = 4 })
			pin(bad, "Pop", M.T.Pop, 0.22, "Quad", "Out", { Peak = 1.08 })
			t.expect(bad).toEqual({})
		end)
	end)

	t.describe("rules", function()
		t.it("keeps the pace: every control tween <= 0.30 s (only the count-up, the +N rise and the scroll run longer)", function()
			local long = { ["T.Coins.CountUp"] = true, ["T.Coins.Gain"] = true, ["T.Scroll"] = true }
			local bad = {}
			for _, entry in allSpecs() do
				local s = entry.Spec
				if not long[entry.Path] and s.Time > 0.30 + EPS then
					table.insert(bad, entry.Path .. " runs " .. s.Time .. " s")
				end
				if (Enum.EasingStyle :: any)[s.Style] == nil or (Enum.EasingDirection :: any)[s.Dir] == nil then
					table.insert(bad, entry.Path .. " has no easing " .. tostring(s.Style) .. " / " .. tostring(s.Dir))
				end
				if (s.Delay or 0) < 0 or (s.Stagger or 0) < 0 or s.Time <= 0 then
					table.insert(bad, entry.Path .. " has a negative or empty time")
				end
			end
			t.expect(bad).toEqual({})
			t.expect(#allSpecs()).toBeGreaterThan(60)
		end)

		t.it("never bounces a whole panel (the pop-up, the screen) and never loops", function()
			for _, spec in { M.T.Popup.Grow, M.T.Popup.Fade, M.T.Close.Shrink, M.T.Return.Scale, M.T.CloseScreen.All, M.T.OpenN.HandOff } do
				t.expect(spec.Style).never.toBe("Back")
				t.expect(spec.Style).never.toBe("Elastic")
				t.expect(spec.Style).never.toBe("Bounce")
			end
			t.expect(M.info(M.T.Popup.Grow).RepeatCount).toBe(0)
			t.expect(M.info(M.T.Popup.Grow).Reverses).toBe(false)
		end)

		t.it("freezes the table of numbers", function()
			t.expect(table.isfrozen(M.T)).toBe(true)
			for _, moment in { "Open", "Hover", "Press", "Popup", "Select", "Contents", "Close", "OpenN", "Deny", "Return", "Leave", "Arrive", "Coins", "CloseScreen" } do
				t.expect(table.isfrozen(M.T[moment])).toBe(true)
			end
			t.expect(table.isfrozen(M.Ink)).toBe(true)
			t.expect(table.isfrozen(M.C)).toBe(true)
		end)
	end)

	t.describe("switches and colours", function()
		t.it("defaults to the picks: ink, textures and corner splats on; splats on the left, on a click; pops from the card; hide unusable; no dim", function()
			t.expect(M.InkFx).toBe(true) -- D18
			t.expect(M.Textures).toBe(true) -- D19
			t.expect(M.CornerSplats).toBe(true) -- §5d, D31
			t.expect(M.ClickSplatSide).toBe("Left") -- D26, the user's 11-04 rule
			t.expect(M.SelectSplat).toBe("Click") -- D7
			t.expect(M.PopFrom).toBe("Card") -- D6
			t.expect(M.HideUnusable).toBe(true) -- D8
			t.expect(M.PopupDim).toBe(false) -- D28
		end)

		t.it("runs the ink at Size 0.6 and TimeScale 4 with the kit's droplet budget (10 / 6 / 0)", function()
			t.expect(M.Ink.Size).toBeCloseTo(0.6, EPS)
			t.expect(M.Ink.TimeScale).toBe(4)
			t.expect({ M.Ink.DropsHigh, M.Ink.DropsMedium, M.Ink.DropsLow }).toEqual({ 10, 6, 0 })
		end)

		t.it("uses each button's own colour and the frame's colours", function()
			local C = M.C
			t.expect(C.Contents:ToHex()).toBe("5ab2ff")
			t.expect(C.Buy:ToHex()).toBe("49f365")
			t.expect(C.Back:ToHex()).toBe("ff3d5e")
			t.expect(C.X:ToHex()).toBe("f34949")
			t.expect(C.Gold:ToHex()).toBe("fcc604") -- the coin "+"
			t.expect(C.Blue:ToHex()).toBe("2e95fa") -- the gem "+"
			t.expect(C.Green:ToHex()).toBe("49f365") -- counts, corners, the border splat
			t.expect(C.Background:ToHex()).toBe("ff5c5c")
			t.expect(C.Box:ToHex()).toBe("212121")
			t.expect(C.Sub:ToHex()).toBe("cfcfcf")
		end)

		t.it("holds the same five card colours as the model's Final section", function()
			for _, name in { "Grey", "Green", "Blue", "Purple", "Orange" } do
				t.expect(M.Card[name].Face:ToHex()).toBe(InventoryModel.FinalColors[name].Face:ToHex())
				t.expect(M.Card[name].Plate:ToHex()).toBe(InventoryModel.FinalColors[name].Plate:ToHex())
			end
		end)
	end)

	t.describe("helpers", function()
		t.it("builds TweenInfo from a spec (delay + extra)", function()
			local info = M.info(M.T.Popup.Grow)
			t.expect(info.Time).toBeCloseTo(0.24, 1e-6) -- TweenInfo keeps float32
			t.expect(info.EasingStyle).toBe(Enum.EasingStyle.Cubic)
			t.expect(info.EasingDirection).toBe(Enum.EasingDirection.Out)
			t.expect(info.DelayTime).toBeCloseTo(0, 1e-6)
			t.expect(M.info(M.T.Open.CardDrop, 0.05).DelayTime).toBeCloseTo(0.15, 1e-6)
		end)

		t.it("steps staggered parts on its own clock (start / at / ease)", function()
			local drop = M.T.Open.CardDrop
			t.expect(M.start(drop)).toBeCloseTo(0.10, EPS)
			t.expect(M.start(drop, 3)).toBeCloseTo(0.17, EPS)
			t.expect(M.at(drop, 0, 1)).toBe(0)
			t.expect(M.at(drop, 0.10, 1)).toBe(0)
			t.expect(M.at(drop, 0.175, 1)).toBeCloseTo(TweenService:GetValue(0.5, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), 1e-6)
			t.expect(M.at(drop, 0.25, 1)).toBeCloseTo(1, 1e-9)
			t.expect(M.at(drop, 0.25, 2)).toBeLessThan(1)
			t.expect(M.ease(M.T.Select.Turn, -1)).toBe(0)
			t.expect(M.ease(M.T.Select.Turn, 2)).toBe(1)
			t.expect(M.ease(M.T.Select.Turn, 0.5)).toBeGreaterThan(1) -- Back Out overshoots (the turn, not a panel)
		end)

		t.it("bumps 0 -> 1 -> 0 and lerps", function()
			t.expect(M.bump(0)).toBe(0)
			t.expect(M.bump(1)).toBe(0)
			t.expect(M.bump(0.5)).toBeCloseTo(1, 1e-9)
			t.expect(M.bump(0.25)).toBeCloseTo(math.sin(math.pi / 4), 1e-9)
			t.expect(M.bump(-0.2)).toBe(0)
			t.expect(M.lerp(2, 4, 0.25)).toBeCloseTo(2.5, EPS)
		end)
	end)
end
