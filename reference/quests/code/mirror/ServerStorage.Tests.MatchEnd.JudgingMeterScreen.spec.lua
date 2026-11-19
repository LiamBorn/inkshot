--!strict
-- MatchEnd/JudgingMeterScreen (match end build, helper B, 2026-10-09; CONTRACT.md §7.1) — the bars on the designer's
-- JudgingMeterScreen, bound on DETACHED, script-free copies of the template (the place is only read) and drawn at
-- fixed judge times from JudgeModel.sample(j, data, 1, ResultsTimeline.judgeTiming()): the template contract, inks and
-- names, the bar coming in, the race (fills from their ends, markers on the fronts, numbers), turf's "??" with the
-- jitter, the hit (stamp, burst, splash, punch), the loser dimming, a draw, the totals strip, a long name, purity in
-- time, reduced motion, the fade-out and Reset.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local JudgeModel = require(UIController.ViewModels.JudgeModel)
local JudgeScreen = require(UIController.Widgets.JudgeScreen)
local JudgingMeterScreen = require(UIController.MatchHud.Screens.JudgingMeterScreen)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)
local ResultsTimeline = require(UIController.MatchHud.Models.ResultsTimeline)

type JudgeData = JudgeModel.JudgeData

local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")
local WHITE = Color3.new(1, 1, 1)
local DIM_NUMBER = Color3.fromRGB(150, 150, 158)
local DIM_PILL = Color3.fromRGB(70, 66, 82)
local TIMING = ResultsTimeline.judgeTiming()
local REVEAL = TIMING.Reveal

-- the live screen once the lead moves it, else the draft
local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local found = ui:FindFirstChild("JudgingMeterScreen")
	if found == nil then
		local drafts = ui:FindFirstChild("Drafts")
		found = if drafts ~= nil then drafts:FindFirstChild("JudgingMeterScreen") else nil
	end
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

local function node(root: Instance?, path: string): any
	local current: Instance? = root
	for name in string.gmatch(path, "[^%.]+") do
		current = if current ~= nil then current:FindFirstChild(name) else nil
	end
	return current
end

type Rig = { Meter: JudgingMeterScreen.JudgingMeterScreen, Gui: ScreenGui, Screen: any, Host: Folder }

local function rig(): Rig
	local source = template()
	assert(source ~= nil, "no JudgingMeterScreen template")
	local host = Instance.new("Folder")
	host.Name = "JudgingMeterScreenSpec"
	host.Archivable = false
	local gui = source:Clone()
	for _, descendant in gui:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		end
	end
	gui.Parent = host
	return { Meter = JudgingMeterScreen.new(gui), Gui = gui, Screen = gui:FindFirstChild("Screen"), Host = host }
end

local function cleanup(r: Rig)
	r.Meter:Destroy()
	r.Host:Destroy()
end

local function score(a: number, b: number, winner: JudgeModel.WinnerSide, nameA: string?): JudgeData
	local total = a + b
	return {
		Kind = "Score",
		FractionA = if total > 0 then a / total else 0,
		FractionB = if total > 0 then b / total else 0,
		ScoreA = a,
		ScoreB = b,
		TeamA = 1,
		TeamB = 2,
		NameA = nameA or "Lime",
		NameB = "Magenta",
		Winner = winner,
	}
end

local function turf(): JudgeData
	return { Kind = "Turf", FractionA = 0.482, FractionB = 0.352, TeamA = 1, TeamB = 2, NameA = "Lime", NameB = "Magenta", Winner = "A" }
end

local function info(unit: string?): JudgingMeterScreen.Info
	return { Unit = unit, ColorA = LIME, ColorB = MAGENTA }
end

local function at(r: Rig, data: JudgeData, j: number, reduced: boolean?): { [string]: any }
	r.Meter:Render(j, JudgeModel.sample(j, data, 1, TIMING), reduced == true)
	return r.Meter:Inspect()
end

local function closeColor(a: Color3?, b: Color3): boolean
	return a ~= nil and math.abs(a.R - b.R) < 1e-3 and math.abs(a.G - b.G) < 1e-3 and math.abs(a.B - b.B) < 1e-3
end

-- Everything the screen draws, as one string (purity checks).
local function snapshot(r: Rig): string
	local lines: { string } = {}
	for _, d in r.Gui:GetDescendants() do
		if d:IsA("GuiObject") then
			local line = string.format("%s P%s S%s R%.4f V%s B%.4f", d:GetFullName(), tostring(d.Position), tostring(d.Size), d.Rotation, tostring(d.Visible), d.BackgroundTransparency)
			if d:IsA("TextLabel") then
				line ..= string.format(" T%q %.4f %s", d.Text, d.TextTransparency, tostring(d.TextColor3))
			elseif d:IsA("ImageLabel") then
				line ..= string.format(" I%.4f %s", d.ImageTransparency, tostring(d.ImageColor3))
			end
			table.insert(lines, line)
		elseif d:IsA("UIScale") then
			table.insert(lines, string.format("%s %.5f", d:GetFullName(), d.Scale))
		elseif d:IsA("UIStroke") then
			table.insert(lines, string.format("%s %.4f", d:GetFullName(), d.Transparency))
		end
	end
	table.sort(lines)
	return table.concat(lines, "\n")
end

-- Every part the screen fades is hidden (alpha 0 on its authored transparencies).
local function allHidden(r: Rig): (boolean, string?)
	for _, d in r.Gui:GetDescendants() do
		if d:IsA("TextLabel") and d.TextTransparency < 1 then
			return false, d:GetFullName()
		elseif d:IsA("ImageLabel") and d.ImageTransparency < 1 and d.Visible then
			return false, d:GetFullName()
		elseif d:IsA("UIStroke") and d.Transparency < 1 then
			return false, d:GetFullName()
		elseif d:IsA("Frame") and d.BackgroundTransparency < 1 then
			return false, d:GetFullName()
		end
	end
	return true, nil
end

return function(t: TestKit.Context)
	t.describe("JudgingMeterScreen template", function()
		t.it("has every part the binder draws, centre-anchored, with uncapped big labels", function()
			local gui = template()
			t.expect(gui).never.toBeNil()
			local screen = node(gui, "Screen")
			for _, path in {
				"Backdrop",
				"Top.Title.Label.Text",
				"Top.Title.Label.Shadow",
				"Top.Title.Dot1",
				"Top.Title.Dot2",
				"Top.Title.Dot3",
				"Top.Scores.LeftScore.Value.Text",
				"Top.Scores.LeftScore.Value.Shadow",
				"Top.Scores.LeftScore.Unit.Text",
				"Top.Scores.RightScore.Value.Text",
				"Top.Scores.RightScore.Unit.Text",
				"Bar.ArtLeft",
				"Bar.ArtRight",
				"LeftTeam.Label",
				"RightTeam.Label",
				"Meter.LeftMeter.Fill.Art",
				"Meter.LeftMeter.Marker",
				"Meter.RightMeter.Fill.Art",
				"Meter.RightMeter.Marker",
				"Meter.Splash",
				"Totals.LeftTotals.Text",
				"Totals.RightTotals.Text",
			} do
				if node(screen, path) == nil then
					t.fail("the template is missing Screen." .. path)
				end
			end
			for _, d in (gui :: ScreenGui):GetDescendants() do
				if d:IsA("GuiObject") and d.AnchorPoint ~= Vector2.new(0.5, 0.5) then
					t.fail(d:GetFullName() .. " is not anchored at its centre")
				end
				if d.Name == "Name" then
					t.fail(d:GetFullName() .. " is named Name")
				end
			end
			for _, path in { "Top.Title.Label.Text", "Top.Title.Label.Shadow", "Top.Scores.LeftScore.Value.Text", "Top.Scores.RightScore.Value.Shadow" } do
				local label = node(screen, path) :: TextLabel
				t.expect(label:GetAttribute("FitLine")).toBe(true)
				t.expect(label:FindFirstChildOfClass("UITextSizeConstraint")).toBeNil()
			end
			-- the fill art keeps its rounded end at any length
			t.expect((node(screen, "Meter.LeftMeter.Fill.Art") :: ImageLabel).ScaleType).toBe(Enum.ScaleType.Slice)
			t.expect((node(screen, "Meter.RightMeter.Fill.Art") :: Instance):GetAttribute("SliceHeight")).toBe(161)
		end)
	end)

	t.describe("JudgingMeterScreen binder", function()
		t.it("binds hidden, lifts both markers above both fills and the splash above them", function()
			local r = rig()
			local meter = r.Screen.Meter
			local left, right = meter:FindFirstChild("LeftMarker"), meter:FindFirstChild("RightMarker")
			t.expect(left).never.toBeNil()
			t.expect(right).never.toBeNil()
			t.expect(meter.LeftMeter:FindFirstChild("Marker")).toBeNil()
			local top = math.max(meter.LeftMeter.ZIndex, meter.RightMeter.ZIndex)
			t.expect(left.ZIndex).toBeGreaterThan(top)
			t.expect(right.ZIndex).toBeGreaterThan(top)
			t.expect(meter.Splash.ZIndex).toBeGreaterThan(math.max(left.ZIndex, right.ZIndex))
			local hidden, which = allHidden(r)
			t.expect(which).toBeNil()
			t.expect(hidden).toBe(true)
			-- Render without Prepare draws nothing
			r.Meter:Render(2, JudgeModel.sample(2, score(5, 3, "A"), 1, TIMING), false)
			t.expect((allHidden(r))).toBe(true)
			cleanup(r)
		end)

		t.it("paints the team inks, upper-case names with contrasting text, and the unit", function()
			local r = rig()
			r.Meter:Prepare(score(24, 18, "A"), info("KILLS"))
			local i = r.Meter:Inspect()
			t.expect(i.Left.Name).toBe("LIME")
			t.expect(i.Right.Name).toBe("MAGENTA")
			t.expect(i.Left.Pill).toBe(LIME)
			t.expect(i.Right.Pill).toBe(MAGENTA)
			t.expect(i.Left.PillText).toBe(JudgeScreen.textOn(LIME))
			t.expect(i.Right.PillText).toBe(JudgeScreen.textOn(MAGENTA))
			t.expect(i.Left.FillColor).toBe(LIME)
			t.expect(i.Right.FillColor).toBe(MAGENTA)
			t.expect(r.Screen.Meter.LeftMarker.ImageColor3).toBe(LIME)
			t.expect(r.Screen.Meter.RightMarker.ImageColor3).toBe(MAGENTA)
			t.expect(i.Left.Unit).toBe("KILLS")
			t.expect(i.Right.Unit).toBe("KILLS")
			-- no unit: the labels hide
			r.Meter:Prepare(score(24, 18, "A"), info(nil))
			t.expect(r.Meter:Inspect().Left.Unit).toBeNil()
			t.expect(r.Screen.Top.Scores.LeftScore.Unit.Visible).toBe(false)
			cleanup(r)
		end)

		t.it("dims the world from j 0 and brings the bar, pills and numbers in with frame.BarIn", function()
			local r = rig()
			local data = score(24, 18, "A")
			r.Meter:Prepare(data, info("KILLS"))
			local home = r.Screen.Bar.Position
			local early = at(r, data, 0.1)
			t.expect(early.Alpha.Backdrop).toBe(1)
			local look = (MatchEndConfig :: any).Judge.Backdrop
			t.expect(r.Screen.Backdrop.BackgroundTransparency).toBeCloseTo(look.Transparency, 1e-6)
			t.expect(r.Screen.Backdrop.BackgroundColor3).toBe(look.Color)
			t.expect(early.Alpha.Bar).toBe(0)
			t.expect(early.Left.PillAlpha).toBe(0)
			t.expect(early.Left.NumberAlpha).toBe(0)
			local tl = JudgeModel.Timeline
			local mid = at(r, data, tl.BarIn + tl.BarInDuration / 2)
			t.expect(mid.Alpha.Bar).toBeGreaterThan(0)
			t.expect(mid.Alpha.Bar).toBeLessThan(1)
			t.expect(r.Screen.Bar.Position.Y.Scale).toBeGreaterThan(home.Y.Scale) -- still rising
			local settled = at(r, data, 0.7)
			t.expect(settled.Alpha.Bar).toBe(1)
			t.expect(settled.Left.PillAlpha).toBe(1)
			t.expect(settled.Left.NumberAlpha).toBe(1)
			t.expect(r.Screen.Bar.Position).toBe(home)
			t.expect(settled.Left.Text).toBe("0")
			t.expect(settled.Right.Text).toBe("0")
			-- the markers sit at the track's ends, the title says "Judging" at its authored spot
			t.expect(settled.Left.MarkerX).toBeCloseTo(settled.Track[1], 1e-6)
			t.expect(settled.Right.MarkerX).toBeCloseTo(settled.Track[2], 1e-6)
			t.expect(settled.Left.MarkerShown).toBe(true)
			t.expect(settled.Title).toBe("Judging")
			t.expect(settled.TitleCentered).toBe(false)
			t.expect(settled.Alpha.Dots).toBe(1)
			cleanup(r)
		end)

		t.it("races: each fill spans its end of the track to BarA / BarB, the markers ride the fronts", function()
			local r = rig()
			local data = score(24, 18, "A")
			r.Meter:Prepare(data, info("KILLS"))
			for _, j in { 1.5, 2.4, 3.2 } do
				local frame = JudgeModel.sample(j, data, 1, TIMING)
				local i = at(r, data, j)
				local x0, x1 = i.Track[1], i.Track[2]
				t.expect(i.Left.FillWidth).toBeCloseTo(frame.BarA, 1e-4)
				t.expect(i.Right.FillWidth).toBeCloseTo(frame.BarB, 1e-4)
				t.expect(i.Left.MarkerX).toBeCloseTo(x0 + frame.BarA * (x1 - x0), 1e-6)
				t.expect(i.Right.MarkerX).toBeCloseTo(x1 - frame.BarB * (x1 - x0), 1e-6)
				t.expect(i.Left.Text).toBe(frame.TextA)
				t.expect(i.Right.Text).toBe(frame.TextB)
				-- the fills keep their outer ends on the track's ends
				for _, key in { "Left", "Right" } do
					local half = r.Screen.Meter[key .. "Meter"]
					local fill = half.Fill
					local boxLeft = half.Position.X.Scale - half.AnchorPoint.X * half.Size.X.Scale
					local a = boxLeft + (fill.Position.X.Scale - 0.5 * fill.Size.X.Scale) * half.Size.X.Scale
					local b = boxLeft + (fill.Position.X.Scale + 0.5 * fill.Size.X.Scale) * half.Size.X.Scale
					if key == "Left" then
						t.expect(a).toBeCloseTo(x0, 1e-6)
					else
						t.expect(b).toBeCloseTo(x1, 1e-6)
					end
				end
			end
			local race = at(r, data, 2.4)
			t.expect(tonumber(race.Left.Text) :: number).toBeGreaterThan(0)
			t.expect(tonumber(race.Left.Text) :: number).toBeLessThan(24)
			cleanup(r)
		end)

		t.it("turf: '??' hides the numbers (the unit carries the %), the fronts jostle, then the split shows", function()
			local r = rig()
			local data = turf()
			r.Meter:Prepare(data, info("%"))
			local j = 3.0
			local frame = JudgeModel.sample(j, data, 1, TIMING)
			t.expect(frame.Phase).toBe("Suspense")
			local i = at(r, data, j)
			t.expect(i.Left.Text).toBe("??.?")
			t.expect(i.Right.Text).toBe("??.?")
			t.expect(i.Left.Unit).toBe("%")
			t.expect(math.abs(i.Left.Share - frame.BarA)).toBeGreaterThan(1e-4) -- jostling
			local calm = at(r, data, j, true)
			t.expect(calm.Left.Share).toBeCloseTo(frame.BarA, 1e-9) -- reduced motion: no jitter
			local final = at(r, data, 4.6)
			t.expect(final.Left.Text).toBe("48.2")
			t.expect(final.Right.Text).toBe("35.2")
			t.expect(final.Title).toBe("LIME WINS!")
			cleanup(r)
		end)

		t.it("on the hit: the stamp replaces the title, centred; the markers burst; the splash lands on the split", function()
			local r = rig()
			local data = score(24, 18, "A")
			r.Meter:Prepare(data, info("KILLS"))
			local before = at(r, data, REVEAL - 0.1)
			t.expect(before.Title).toBe("Judging")
			t.expect(before.Splash).toBe(false)
			t.expect(before.Left.MarkerShown).toBe(true)
			local hit = at(r, data, REVEAL + 0.05)
			t.expect(hit.Title).toBe("LIME WINS!")
			t.expect(hit.TitleCentered).toBe(true)
			t.expect(hit.Stamped).toBe(true)
			t.expect(hit.Alpha.Dots).toBe(0)
			t.expect(hit.Splash).toBe(true)
			local x0, x1 = hit.Track[1], hit.Track[2]
			t.expect(hit.SplashX).toBeCloseTo(x0 + (24 / 42) * (x1 - x0), 1e-6)
			t.expect(hit.Left.NumberScale).toBeGreaterThan(1.01) -- the winner's number punches
			t.expect(hit.Right.NumberScale).toBeCloseTo(1, 1e-3)
			t.expect(hit.Left.Text).toBe("24")
			t.expect(hit.Right.Text).toBe("18")
			local burst = at(r, data, REVEAL + 0.2)
			t.expect(burst.Left.MarkerShown).toBe(false)
			t.expect(burst.Right.MarkerShown).toBe(false)
			local after = at(r, data, REVEAL + 0.7)
			t.expect(after.Splash).toBe(false)
			t.expect(after.TitleScale).toBeCloseTo(1, 1e-3)
			t.expect(after.Left.NumberScale).toBeCloseTo(1, 1e-3)
			cleanup(r)
		end)

		t.it("dims the loser's number, unit and pill; the winner stays", function()
			local r = rig()
			local data = score(24, 18, "A")
			r.Meter:Prepare(data, info("KILLS"))
			local i = at(r, data, REVEAL + 0.8)
			t.expect(closeColor(i.Right.NumberColor, DIM_NUMBER)).toBe(true)
			t.expect(closeColor(r.Screen.Top.Scores.RightScore.Unit.Text.TextColor3, DIM_NUMBER)).toBe(true)
			t.expect(i.Right.NumberAlpha).toBeCloseTo(0.75, 1e-6)
			t.expect(closeColor(i.Right.Pill, MAGENTA:Lerp(DIM_PILL, 0.6))).toBe(true)
			t.expect(closeColor(i.Left.NumberColor, WHITE)).toBe(true)
			t.expect(i.Left.NumberAlpha).toBe(1)
			t.expect(i.Left.Pill).toBe(LIME)
			-- the right side wins: the left dims
			local flipped = score(18, 24, "B")
			r.Meter:Prepare(flipped, info("KILLS"))
			local j = at(r, flipped, REVEAL + 0.8)
			t.expect(j.Title).toBe("MAGENTA WINS!")
			t.expect(closeColor(j.Left.NumberColor, DIM_NUMBER)).toBe(true)
			t.expect(j.Right.Pill).toBe(MAGENTA)
			cleanup(r)
		end)

		t.it("a draw: IT'S A TIE!, nobody dims, the splash in the middle", function()
			local r = rig()
			local data = score(3, 3, "Draw")
			r.Meter:Prepare(data, info("FLAGS"))
			local hit = at(r, data, REVEAL + 0.05)
			t.expect(hit.SplashX).toBeCloseTo((hit.Track[1] + hit.Track[2]) / 2, 1e-6)
			local i = at(r, data, REVEAL + 0.8)
			t.expect(i.Title).toBe("IT'S A TIE!")
			t.expect(i.Left.NumberAlpha).toBe(1)
			t.expect(i.Right.NumberAlpha).toBe(1)
			t.expect(i.Left.Pill).toBe(LIME)
			t.expect(i.Right.Pill).toBe(MAGENTA)
			t.expect(i.Left.Unit).toBe("FLAGS")
			cleanup(r)
		end)

		t.it("shows each team's other totals after the stamp (never the unit's own stat)", function()
			local r = rig()
			local data = score(24, 18, "A")
			r.Meter:Prepare(data, {
				Unit = "KILLS",
				ColorA = LIME,
				ColorB = MAGENTA,
				TotalsA = { Kills = 24, Assists = 9, Deaths = 18, Captures = 0 },
				TotalsB = { Kills = 18, Assists = 1, Deaths = 24, Captures = 0 },
			})
			local i = r.Meter:Inspect()
			t.expect(i.Left.Totals).toBe("9 ASSISTS  ·  18 DEATHS")
			t.expect(i.Right.Totals).toBe("1 ASSIST  ·  24 DEATHS")
			t.expect(r.Screen.Totals.Visible).toBe(true)
			t.expect(at(r, data, 2.0).Left.TotalsAlpha).toBe(0)
			t.expect(at(r, data, REVEAL + 0.5).Left.TotalsAlpha).toBe(1)
			t.expect(at(r, data, REVEAL + 0.5).Right.TotalsAlpha).toBeCloseTo(0.75, 1e-6) -- the loser's dims
			r.Meter:Prepare(score(3, 1, "A"), {
				Unit = "FLAGS",
				ColorA = LIME,
				ColorB = MAGENTA,
				TotalsA = { Kills = 30, Assists = 11, Deaths = 27, Captures = 3 },
				TotalsB = { Kills = 27, Assists = 9, Deaths = 30, Captures = 1 },
			})
			t.expect(r.Meter:Inspect().Left.Totals).toBe("30 KILLS  ·  11 ASSISTS")
			r.Meter:Prepare(data, info("KILLS"))
			t.expect(r.Screen.Totals.Visible).toBe(false)
			cleanup(r)
		end)

		t.it("shrinks a long stamp to fit and keeps short ones at full size", function()
			local r = rig()
			local short = score(24, 18, "A")
			r.Meter:Prepare(short, info("KILLS"))
			t.expect(at(r, short, REVEAL + 0.8).TitleScale).toBeCloseTo(1, 1e-3)
			local label = r.Screen.Top.Title.Label
			local authored = label.Size
			local long = score(24, 18, "A", "Supercalifragilisticexpialidocious")
			r.Meter:Prepare(long, info("KILLS"))
			local i = at(r, long, REVEAL + 0.8)
			t.expect(i.Title).toBe("SUPERCALIFRAGILISTICEXPIALIDOCIOUS WINS!")
			t.expect(i.TitleScale).toBeLessThan(0.99)
			t.expect(i.TitleScale).toBeGreaterThan(0.3)
			t.expect(label.Size.X.Scale).toBeGreaterThan(authored.X.Scale) -- its box widened: no wrapping
			t.expect(label.Size.Y).toBe(authored.Y)
			-- back before the hit: "Judging" in the authored box
			at(r, long, 2.0)
			t.expect(label.Size).toBe(authored)
			cleanup(r)
		end)

		t.it("is pure in time: the same j draws the same screen whatever came before", function()
			local r = rig()
			local data = turf()
			r.Meter:Prepare(data, info("%"))
			for _, j in { 1.2, 3.0, 3.7 } do
				at(r, data, j)
				local first = snapshot(r)
				at(r, data, 4.4)
				at(r, data, 0.3)
				at(r, data, j)
				t.expect(snapshot(r) == first).toBe(true)
			end
			cleanup(r)
		end)

		t.it("reduced motion: no slide, pop, turn, bob or punch (the fades stay)", function()
			local r = rig()
			local data = score(24, 18, "A")
			r.Meter:Prepare(data, info("KILLS"))
			local home = r.Screen.Bar.Position
			local tl = JudgeModel.Timeline
			local i = at(r, data, tl.BarIn + tl.BarInDuration / 2, true)
			t.expect(r.Screen.Bar.Position).toBe(home)
			t.expect(i.Alpha.Bar).toBeGreaterThan(0)
			t.expect(i.Alpha.Bar).toBeLessThan(1)
			at(r, data, 0.9, true)
			t.expect(r.Screen.Meter.LeftMarker.JudgeMeter.Scale).toBeCloseTo(1, 1e-6)
			t.expect(r.Screen.Top.Title.Dot1.JudgeMeter.Scale).toBeCloseTo(1, 1e-6)
			local hit = at(r, data, REVEAL + 0.05, true)
			t.expect(hit.TitleScale).toBeCloseTo(1, 1e-6)
			t.expect(r.Screen.Top.Title.Label.Rotation).toBe(0)
			t.expect(hit.Left.NumberScale).toBeCloseTo(1, 1e-6)
			cleanup(r)
		end)

		t.it("fades out with frame.Alpha and Reset hides everything without forgetting the round", function()
			local r = rig()
			local data = score(24, 18, "A")
			r.Meter:Prepare(data, info("KILLS"))
			local gone = at(r, data, TIMING.Resolve + TIMING.Fade)
			t.expect(gone.Alpha.Backdrop).toBe(0)
			t.expect(gone.Alpha.Title).toBe(0)
			t.expect(gone.Left.NumberAlpha).toBe(0)
			at(r, data, 4.0)
			r.Meter:Reset()
			local hidden, which = allHidden(r)
			t.expect(which).toBeNil()
			t.expect(hidden).toBe(true)
			t.expect(r.Meter:Inspect().Prepared).toBe(true)
			-- and it draws again from there
			t.expect(at(r, data, 4.0).Alpha.Bar).toBe(1)
			cleanup(r)
		end)
	end)
end
