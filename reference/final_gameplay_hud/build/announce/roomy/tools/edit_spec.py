"""FinalAnnounce.spec.lua before -> after for the roomy, dot-free bars (2026-10-29). Exact replacements, each once."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "..", "before", "FinalAnnounce.spec.lua")).read()
NEW_CASE = '''
		t.it("(2026-10-29) the bar keeps room around its words and has no dots; Screen.Announce's Dots = true brings them back", function()
			UiFx.Configure({ ReducedMotion = false })
			-- the user: "Scale the announcement/notification bar with the text inside to make it look not so cramped": a row
			-- 130 px tall for 30.5 px words (35.2 of 130, was of 100), 34 px of band kept clear beside them (10 before)
			local straight = 880 * ROW_H / 398 -- the band's straight run as drawn (art x 150 .. 1030)
			local ends = ROW_W - straight
			local size, width, stretch = Announce.fitLine("Double Splat")
			t.expect(stretch).toBe(1)
			t.expect(straight - width >= 2 * 34 - 1e-6).toBe(true)
			t.expect(size / ROW_H).toBeCloseTo(30.5 * 1.155 / 130, 1e-6)
			local _, longWidth, longStretch = Announce.fitLine("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			t.expect(longStretch > 1).toBe(true)
			t.expect(ROW_W * longStretch - ends - longWidth).toBeCloseTo(2 * 34, 1e-3) -- 34 px of band each side
			-- "remove the little dots around the announcement/notification bar": the clean slash, no spray
			t.expect(Announce.SlashArt.Dots).toBe("rbxassetid://85428065472457")
			t.expect(Announce.SlashArt.Clean ~= Announce.SlashArt.Dots).toBe(true)
			t.expect(Announce.slashImage(Announce.SlashArt.Dots, false)).toBe(Announce.SlashArt.Clean)
			t.expect(Announce.slashImage(Announce.SlashArt.Clean, true)).toBe(Announce.SlashArt.Dots)
			t.expect(Announce.slashImage("rbxassetid://1", false)).toBe("rbxassetid://1")
			local host, gui, screen = fakeScreen()
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			local root = screen:FindFirstChild("Announce") :: Frame
			t.expect(announce:Inspect().Dots).toBe(false)
			t.expect(announce:Inspect().RowHeight).toBe(130)
			-- every shown row: its slices' picture, and how many droplets are out
			local function look(): (string, number)
				local images, flying = {}, 0
				for _, unit in (path(root, "LaneA") :: Instance):GetChildren() do
					if unit:IsA("GuiObject") and unit.Visible and string.sub(unit.Name, 1, 4) == "Unit" then
						for _, name in { "Left", "Middle", "Right" } do
							images[(path(unit, "Stretch.Plate.Body." .. name) :: ImageLabel).Image] = true
						end
						for index = 1, 5 do
							if (path(unit, "Stretch.Plate.Drop" .. index) :: GuiObject).Visible then
								flying += 1
							end
						end
					end
				end
				local list = {}
				for image in images do
					table.insert(list, image)
				end
				table.sort(list)
				return table.concat(list, " "), flying
			end
			announce:Step(frame(1), VISIBLE)
			splats(feats, 4, 5, 1.2)
			announce:Step(frame(2), VISIBLE)
			t.expect(announce:Inspect().Line ~= nil).toBe(true)
			for _, clock in { 2.1, 2.3, 2.5, 2.9 } do
				announce:Step(frame(clock), VISIBLE)
				local images, flying = look()
				t.expect(images).toBe(Announce.SlashArt.Clean)
				t.expect(flying).toBe(0)
			end
			-- the words' box: 35.2 of the row's 130 px
			t.expect((path(root, "LaneA.Unit.Line") :: TextLabel).Size.Y.Scale).toBeCloseTo(30.5 * 1.155 / ROW_H, 1e-4)
			-- the switch on: the next line draws the dotted slash and throws its droplets (unless the tier throws none)
			announce:Step(frame(7), VISIBLE)
			t.expect(announce:Inspect().Line).toBeNil()
			root:SetAttribute("Dots", true)
			splats(feats, 3, 5, 7.1)
			announce:Step(frame(8), VISIBLE)
			t.expect(announce:Inspect().Dots).toBe(true)
			local most = 0
			for _, clock in { 8.2, 8.5 } do
				announce:Step(frame(clock), VISIBLE)
				local images, flying = look()
				t.expect(images).toBe(Announce.SlashArt.Dots)
				most = math.max(most, flying)
			end
			if InkSplat.dropletCount(5) > 0 then
				t.expect(most > 0).toBe(true)
			end
			announce:Destroy()
			host:Destroy()
		end)
'''
edits = [
("""-- draws the countdown and the call-out but no pill, notification or kill-banner line.
""",
"""-- draws the countdown and the call-out but no pill, notification or kill-banner line.
-- (2026-10-29, the user: "Scale the announcement/notification bar with the text inside to make it look not so cramped",
-- "remove the little dots around the announcement/notification bar": build/announce/roomy/CHANGES.md) rows 130 px tall
-- with 34 px of band beside the words, the clean slash, no droplets unless Screen.Announce's Dots is true.
"""),
("""local ROW_H, ROW_W = 100, 1182 * 100 / 398
""",
"""local ROW_H, ROW_W = 130, 1182 * 130 / 398 -- (2026-10-29: 100 before)
"""),
("""			-- the slash keeps its ends beside the band's straight run (art x 150 .. 1030), 10 px clear at each end
			local beside = ROW_W - 880 * ROW_H / 398 + 20
""",
"""			-- the slash keeps its ends beside the band's straight run (art x 150 .. 1030), 34 px clear at each end (10 before
			-- 2026-10-29)
			local beside = ROW_W - 880 * ROW_H / 398 + 68
"""),
("""			-- the main row's spot: a row as drawn (the slash at ROW_H = 100 px: 296.98 x 100) centred on x 966.5 with its top
""",
"""			-- the main row's spot: a row as drawn (the slash at ROW_H = 130 px since 2026-10-29: 386.08 x 130) centred on x 966.5 with its top
"""),
("""				t.expect(slice.Image).toBe("rbxassetid://85428065472457")
""",
"""				t.expect(slice.Image).toBe(Announce.SlashArt.Clean) -- (2026-10-29) the copy without its baked droplets
"""),
("""			t.expect((path(root, "LaneA.Unit.Stretch.Plate.Body.Middle") :: ImageLabel).Image).toBe("rbxassetid://85428065472457")
""",
"""			t.expect((path(root, "LaneA.Unit.Stretch.Plate.Body.Middle") :: ImageLabel).Image).toBe(Announce.SlashArt.Clean)
			t.expect(root:GetAttribute("Dots")).toBe(false) -- (2026-10-29) no dots; true brings them back
"""),
("""			-- at rest from 0.92 s: x1, upright, the words in; its droplets fly as it hits (unless the graphics tier throws none)
			announce:Step(frame(3.5), VISIBLE)
			if InkSplat.dropletCount(5) > 0 then
				local flying = 0
				for index = 1, 5 do
					if (path(root, "LaneA.Unit.Stretch.Plate.Drop" .. index) :: GuiObject).Visible then
						flying += 1
					end
				end
				t.expect(flying > 0).toBe(true)
			end
""",
"""			-- at rest from 0.92 s: x1, upright, the words in; (2026-10-29) no droplets fly: the Dots switch is off
			announce:Step(frame(3.5), VISIBLE)
			for index = 1, 5 do
				t.expect((path(root, "LaneA.Unit.Stretch.Plate.Drop" .. index) :: GuiObject).Visible).toBe(false)
			end
"""),
("""		t.it("GooFx = false: no droplets; under the big map nothing shows or starts", function()
			UiFx.Configure({ ReducedMotion = false })
			local host, gui, screen = fakeScreen()
			screen:SetAttribute("GooFx", false)
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
""",
"""		t.it("GooFx = false: no droplets (the Dots switch on too); under the big map nothing shows or starts", function()
			UiFx.Configure({ ReducedMotion = false })
			local host, gui, screen = fakeScreen()
			screen:SetAttribute("GooFx", false)
			local store = fakeStore()
			roster(store)
			local feats = KillFeats.new()
			local announce = Announce.new({ screen = screen, store = store, gui = gui, feats = feats })
			local announceRoot = screen:FindFirstChild("Announce") :: Instance
			announceRoot:SetAttribute("Dots", true) -- (2026-10-29) GooFx off still wins
"""),
("""			t.expect((announce:Inspect().Line :: any).Text).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			announce:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("Announce: who and when (N4-N9, D10-D12, the stack)", function()""",
"""			t.expect((announce:Inspect().Line :: any).Text).toBe("EVA_COOKIE24 IS ON A 5 SPLAT STREAK")
			announce:Destroy()
			host:Destroy()
		end)
""" + NEW_CASE + """	end)

	t.describe("Announce: who and when (N4-N9, D10-D12, the stack)", function()"""),
("""			t.expect(root:GetAttribute("BakedBy")).toBe(Announce.BakedBy)
			local loose = {}""",
"""			t.expect(root:GetAttribute("BakedBy")).toBe(Announce.BakedBy)
			-- (2026-10-29) rebaked at the roomy row (130 px), no dots
			t.expect((path(root, "LaneA") :: Frame).Size.Y.Scale).toBeCloseTo(ROW_H / 1080, 1e-5)
			t.expect(root:GetAttribute("Dots") == true).toBe(false)
			local loose = {}"""),
("""				t.expect((path(root, "LaneA.Unit.Stretch.Plate.Body.Middle") :: ImageLabel).Image).toBe(slash.Image)
""",
"""				-- (2026-10-29) the banner's picture, drawn from its clean copy (no baked droplets) while Dots is off
				t.expect((path(root, "LaneA.Unit.Stretch.Plate.Body.Middle") :: ImageLabel).Image).toBe(Announce.slashImage(slash.Image, false))
"""),
]
for old, new in edits:
    n = src.count(old)
    if n != 1:
        sys.exit("edit matched %d times: %r" % (n, old[:90]))
    src = src.replace(old, new)
open(os.path.join(HERE, "..", "after", "FinalAnnounce.spec.lua"), "w").write(src)
print("after/FinalAnnounce.spec.lua", len(src.encode()))
