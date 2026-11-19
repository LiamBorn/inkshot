--!strict
-- UI/JudgeScreen — the end-of-match judge (UIController Widgets/JudgeScreen) on the authored template
-- StarterGui.UI.JudgingScreen: the template contract, team colours (pills, fills, blobs, stamp),
-- the INKWAVE timeline as drawn (zeros, "??.?%" glyphs, the splash, the stamp on the winner's side,
-- the dimmed loser), team scores, and clean-up, on DETACHED guis driven with a fixed clock.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local UIController = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController
local JudgeModel = require(UIController.ViewModels.JudgeModel)
local JudgeScreen = require(UIController.Widgets.JudgeScreen)
local Theme = require(UIController.Theme)

local LIME = Color3.fromHex("#a6f01a")
local MAGENTA = Color3.fromHex("#e02cd8")

local function template(): ScreenGui?
	local folder = StarterGui:FindFirstChild("UI")
	local found = if folder ~= nil then folder:FindFirstChild("JudgingScreen") else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

local function node(root: Instance?, path: string): any
	local current: Instance? = root
	for name in string.gmatch(path, "[^%.]+") do
		current = if current ~= nil then current:FindFirstChild(name) else nil
	end
	return current
end

local function rig(source: (() -> ScreenGui?)?): (JudgeScreen.JudgeScreen, Folder)
	local host = Instance.new("Folder")
	host.Name = "JudgeScreenSpec"
	local overlayGui = Instance.new("ScreenGui")
	overlayGui.Name = "InkHudOverlay"
	overlayGui.Parent = host
	local canvas = Instance.new("Frame")
	canvas.Parent = overlayGui
	local ctx: any = {
		Layers = { Fx = canvas, Hud = canvas, Overlay = canvas },
		Directory = {
			TeamColor = function(_self: any, teamId: number): Color3
				return if teamId == 1 then LIME else MAGENTA
			end,
		},
	}
	return JudgeScreen.new(ctx, source or template), host
end

local function turf(winner: JudgeModel.WinnerSide): JudgeModel.JudgeData
	return { Kind = "Turf", FractionA = 0.482, FractionB = 0.352, TeamA = 1, TeamB = 2, NameA = "Lime", NameB = "Magenta", Winner = winner }
end

local function at(screen: JudgeScreen.JudgeScreen, t: number)
	screen:Step({ Dt = 1 / 60, Now = t, ServerNow = t, Canvas = Vector2.new(1920, 1080), Scale = 1, Camera = nil })
end

local function run(screen: JudgeScreen.JudgeScreen, to: number)
	local t = 0
	while t < to do
		t = math.min(to, t + 1 / 30)
		at(screen, t)
	end
end

local function cleanup(screen: JudgeScreen.JudgeScreen, host: Folder)
	screen:Destroy()
	host:Destroy()
end

local function glyphCount(container: Instance): number
	local fill = container:FindFirstChild("Fill")
	return if fill ~= nil then #fill:GetChildren() else 0
end

return function(t: TestKit.Context)
	t.describe("JudgeScreen template", function()
		t.it("the authored StarterGui.UI.JudgingScreen has every part the widget drives", function()
			local gui = template()
			t.expect(gui).never.toBeNil()
			local screen = node(gui, "Screen")
			for _, path in {
				"Backdrop",
				"Judging.Title.Label.Text",
				"Judging.Title.Dots.Dot3",
				"Judging.LeftTeam.Percent",
				"Judging.LeftTeam.Pill.Label.Text",
				"Judging.RightTeam.Percent",
				"Judging.RightTeam.Pill.Label.Text",
				"Judging.Bar.Track.LeftFill.Ink",
				"Judging.Bar.Track.RightFill.Ink",
				"Judging.Bar.LeftMarker",
				"Judging.Bar.RightMarker",
				"Judging.Bar.Splash",
				"Judging.Stamp.Splat",
				"Judging.Stamp.Label.Text",
			} do
				if node(screen, path) == nil then
					t.fail("the template is missing Screen." .. path)
				end
			end
			t.expect((node(screen, "Judging.LeftTeam.Percent") :: Instance):GetAttribute("BigText")).toBe(true)
			t.expect((node(screen, "Judging.LeftTeam.Percent") :: Instance):GetAttribute("Align")).toBe("Left")
			t.expect((node(screen, "Judging.RightTeam.Percent") :: Instance):GetAttribute("Align")).toBe("Right")
			t.expect(node(gui, "BigText")).never.toBeNil()
		end)

		t.it("builds its own script-free gui above the HUD overlay, and removes it", function()
			local screen, host = rig()
			screen:Start(turf("A"), 0)
			local gui = host:FindFirstChild("InkJudge") :: ScreenGui
			t.expect(gui).never.toBeNil()
			t.expect(gui.DisplayOrder).toBe(Theme.DisplayOrder.Overlay + 1)
			for _, descendant in gui:GetDescendants() do
				t.expect(descendant:IsA("BaseScript")).toBe(false)
			end
			screen:Destroy()
			t.expect(host:FindFirstChild("InkJudge")).toBeNil()
			host:Destroy()
		end)

		t.it("works without the template: the judge still runs its clock", function()
			local screen, host = rig(function(): ScreenGui?
				return nil
			end)
			screen:Start(turf("A"), 0)
			at(screen, 1)
			t.expect(screen:IsActive()).toBe(true)
			t.expect(screen:Inspect().Built).toBe(false)
			t.expect(screen:Elapsed(1)).toBe(1)
			at(screen, JudgeModel.duration() + 0.1)
			t.expect(screen:IsActive()).toBe(false)
			cleanup(screen, host)
		end)
	end)

	t.describe("JudgeScreen colours", function()
		t.it("paints each side in its team's ink with readable pill text", function()
			local screen, host = rig()
			screen:Start(turf("A"), 0)
			local judging = node(host, "InkJudge.Screen.Judging")
			t.expect((node(judging, "Bar.Track.LeftFill.Ink") :: ImageLabel).ImageColor3).toBe(LIME)
			t.expect((node(judging, "Bar.Track.RightFill.Ink") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(judging, "Bar.LeftMarker") :: ImageLabel).ImageColor3).toBe(LIME)
			t.expect((node(judging, "Bar.RightMarker") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(judging, "LeftTeam.Pill") :: Frame).BackgroundColor3).toBe(LIME)
			t.expect((node(judging, "LeftTeam.Pill.Label.Text") :: TextLabel).Text).toBe("LIME")
			t.expect((node(judging, "LeftTeam.Pill.Label.Text") :: TextLabel).TextColor3).toBe(Theme.Color.Ink)
			t.expect((node(judging, "RightTeam.Pill.Label.Text") :: TextLabel).Text).toBe("MAGENTA")
			t.expect((node(judging, "RightTeam.Pill.Label.Text") :: TextLabel).TextColor3).toBe(Color3.new(1, 1, 1))
			t.expect((node(judging, "Stamp.Splat") :: ImageLabel).ImageColor3).toBe(LIME)
			t.expect((node(judging, "Stamp.Label.Text") :: TextLabel).Text).toBe("LIME WINS!")
			cleanup(screen, host)
		end)

		t.it("picks dark text on light inks and white on dark ones", function()
			t.expect(JudgeScreen.textOn(Color3.fromHex("#f2e312"))).toBe(Theme.Color.Ink) -- lemon
			t.expect(JudgeScreen.textOn(Color3.fromHex("#2f5bff"))).toBe(Color3.new(1, 1, 1)) -- cobalt
			t.expect(JudgeScreen.textOn(Color3.fromHex("#8a3cff"))).toBe(Color3.new(1, 1, 1)) -- grape
		end)
	end)

	t.describe("JudgeScreen timeline", function()
		t.it("shows zeros as the bar comes in, then ??.?% in image glyphs", function()
			local screen, host = rig()
			screen:Start(turf("A"), 0)
			run(screen, 0.6)
			local left = node(host, "InkJudge.Screen.Judging.LeftTeam.Percent") :: Instance
			t.expect(left:GetAttribute("Text")).toBe("0.0%")
			t.expect(screen:Inspect().Visible).toBe(true)
			run(screen, 3.0)
			t.expect(left:GetAttribute("Text")).toBe("??.?%")
			t.expect(glyphCount(left)).toBe(5)
			cleanup(screen, host)
		end)

		t.it("the blobs ride the fill fronts", function()
			local screen, host = rig()
			screen:Start(turf("A"), 0)
			run(screen, 1.6)
			local bar = node(host, "InkJudge.Screen.Judging.Bar")
			local track = node(bar, "Track") :: Frame
			local x0 = track.Position.X.Scale - track.Size.X.Scale * track.AnchorPoint.X
			local sample = screen:GetFrame() :: JudgeModel.JudgeFrame
			t.expect((node(bar, "LeftMarker") :: GuiObject).Position.X.Scale).toBeCloseTo(x0 + sample.BarA * track.Size.X.Scale, 1e-6)
			t.expect((node(bar, "RightMarker") :: GuiObject).Position.X.Scale).toBeCloseTo(x0 + (1 - sample.BarB) * track.Size.X.Scale, 1e-6)
			t.expect((node(track, "LeftFill") :: GuiObject).Size.X.Scale).toBeCloseTo(sample.BarA, 1e-6)
			cleanup(screen, host)
		end)

		t.it("splashes where the fills meet, stamps the winner's side and dims the loser", function()
			local screen, host = rig()
			screen:Start(turf("B"), 0)
			run(screen, 3.7)
			t.expect(screen:Inspect().SplashVisible).toBe(true)
			run(screen, 4.3)
			local view = screen:Inspect()
			t.expect(view.StampVisible).toBe(true)
			t.expect(view.StampSide).toBe("Right")
			t.expect(view.SplashVisible).toBe(false)
			t.expect(view.LeftText).toBe("48.2%")
			t.expect(view.RightText).toBe("35.2%")
			local judging = node(host, "InkJudge.Screen.Judging")
			local stamp = node(judging, "Stamp") :: GuiObject
			t.expect(stamp.Position.X.Scale).toBeGreaterThan(0.5)
			t.expect((node(judging, "Stamp.Splat") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			-- team A lost here: its number greys out, the winner's stays white
			t.expect((node(judging, "LeftTeam.Percent") :: Instance):GetAttribute("FillColor")).never.toBe(Color3.new(1, 1, 1))
			t.expect((node(judging, "RightTeam.Percent") :: Instance):GetAttribute("FillColor")).toBe(Color3.new(1, 1, 1))
			run(screen, JudgeModel.duration() + 0.05)
			t.expect(screen:IsActive()).toBe(false)
			t.expect((host:FindFirstChild("InkJudge") :: ScreenGui).Enabled).toBe(false)
			cleanup(screen, host)
		end)

		t.it("team modes without turf race their scores up with the drums and land on the final ones", function()
			local screen, host = rig()
			screen:Start({ Kind = "Score", FractionA = 23 / 53, FractionB = 30 / 53, ScoreA = 23, ScoreB = 30, TeamA = 1, TeamB = 2, NameA = "Lime", NameB = "Magenta", Winner = "B" }, 0)
			run(screen, 2.0)
			local racing = screen:Inspect()
			t.expect(racing.LeftText).toBe(racing.RightText) -- (Chat 43) one rate while both run
			t.expect(tonumber(racing.LeftText) :: number).toBeGreaterThan(0)
			t.expect(racing.StampVisible).toBe(false)
			run(screen, 4.3)
			t.expect(screen:Inspect().LeftText).toBe("23")
			t.expect(screen:Inspect().RightText).toBe("30")
			t.expect(screen:Inspect().StampVisible).toBe(true)
			cleanup(screen, host)
		end)

		t.it("(Chat 43) attached to an existing screen: the end callout, then the judge with the callout leaving", function()
			local source = template()
			if source == nil then
				t.fail("no StarterGui.UI.JudgingScreen")
				return
			end
			local host = Instance.new("Folder")
			local gui = source:Clone()
			for _, item in gui:GetDescendants() do
				if item:IsA("LuaSourceContainer") then
					item:Destroy()
				end
			end
			gui.Parent = host
			local screen = JudgeScreen.attach(gui, {
				TeamColor = function(teamId: number): Color3
					return if teamId == 1 then LIME else MAGENTA
				end,
			})
			t.expect(screen).never.toBeNil()
			if screen == nil then
				host:Destroy()
				return
			end
			screen:RenderEnding(0.3, "TIME'S UP!", MAGENTA, { Alpha = 1, Scale = 1, Backdrop = 1 })
			local ending = screen:Inspect()
			t.expect(ending.Mode).toBe("Ending")
			t.expect(ending.StampVisible).toBe(true)
			t.expect(ending.StampText).toBe("TIME'S UP!")
			t.expect((node(gui, "Screen.Judging.Stamp.Splat") :: ImageLabel).ImageColor3).toBe(MAGENTA)
			t.expect((node(gui, "Screen.Judging.Bar.Track.LeftFill") :: GuiObject).Visible).toBe(false)
			-- the judge starts: the callout shrinks away while JUDGING comes in, then the winner's stamp
			local data: JudgeModel.JudgeData = { Kind = "Score", FractionA = 0.25, FractionB = 0.75, ScoreA = 1, ScoreB = 3, TeamA = 1, TeamB = 2, NameA = "Lime", NameB = "Magenta", Winner = "B" }
			screen:Prepare(data)
			screen:RenderJudge(0.05, JudgeModel.sample(0.05, data, 1), { FromEnding = true, CalloutAlpha = 0.7, CalloutScale = 0.9 })
			t.expect(screen:Inspect().StampText).toBe("TIME'S UP!") -- still the callout, leaving
			t.expect(screen:Inspect().StampVisible).toBe(true)
			screen:RenderJudge(1, JudgeModel.sample(1, data, 1), { FromEnding = true, CalloutAlpha = 0, CalloutScale = 0.6 })
			t.expect(screen:Inspect().StampVisible).toBe(false)
			screen:RenderJudge(3.6, JudgeModel.sample(3.6, data, 1), { FromEnding = true })
			local hit = screen:Inspect()
			t.expect(hit.Mode).toBe("Judge")
			t.expect(hit.StampText).toBe("MAGENTA WINS!")
			t.expect(hit.StampSide).toBe("Right")
			t.expect(hit.LeftText).toBe("1")
			t.expect(hit.RightText).toBe("3")
			screen:Destroy()
			t.expect(gui.Parent).toBe(host) -- the attached screen belongs to its owner (UiScreens)
			host:Destroy()
		end)

		t.it("a draw stamps IT'S A TIE! in the middle and dims nobody", function()
			local screen, host = rig()
			screen:Start({ Kind = "Turf", FractionA = 0.4, FractionB = 0.4, TeamA = 1, TeamB = 2, NameA = "Lime", NameB = "Magenta", Winner = "Draw" }, 0)
			run(screen, 4.3)
			t.expect(screen:Inspect().StampSide).toBe("Center")
			local judging = node(host, "InkJudge.Screen.Judging")
			t.expect((node(judging, "Stamp.Label.Text") :: TextLabel).Text).toBe("IT'S A TIE!")
			t.expect((node(judging, "LeftTeam.Percent") :: Instance):GetAttribute("FillColor")).toBe(Color3.new(1, 1, 1))
			t.expect((node(judging, "RightTeam.Percent") :: Instance):GetAttribute("FillColor")).toBe(Color3.new(1, 1, 1))
			cleanup(screen, host)
		end)
	end)
end
