--!strict
-- MatchEnd/MvpWinnerScreen — the MVP banner binder (match end build, helper D, 2026-10-09; CONTRACT.md §7.2) on a
-- clone of the MVPWinnerScreen template in a non-Archivable folder: the template parts (and boxes wide enough for
-- real names and scores), hidden at bind, the texts after Prepare, Render at fixed times (hidden before the banner,
-- the brush, the slam, the count, at rest after), reduced motion, purity, long names on big screens (UiScale's
-- BigText labels fitted to their box), Reset and Destroy.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Client = StarterPlayer.StarterPlayerScripts.Client
local MatchHud = Client.Controllers.UIController.MatchHud
local MvpWinnerScreen = require(MatchHud.Screens.MvpWinnerScreen)
local UiScale = require(Client.UI.UiScale)
local MatchEndConfig = require(ReplicatedStorage.Shared.Config.MatchEndConfig)

local BEATS = MatchEndConfig.Mvp
local REST = BEATS.ScoreAt + BEATS.ScoreCount + 4 -- everything landed, the punches over

-- The template: StarterGui.UI.MVPWinnerScreen once it is live, else the draft.
local function template(): ScreenGui?
	local ui = StarterGui:FindFirstChild("UI")
	if ui == nil then
		return nil
	end
	local found = ui:FindFirstChild("MVPWinnerScreen")
	if found == nil then
		local drafts = ui:FindFirstChild("Drafts")
		found = if drafts ~= nil then drafts:FindFirstChild("MVPWinnerScreen") else nil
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

-- A clone bound in a non-Archivable folder; `size`: its Screen laid out at that many px (for layout checks).
local function rig(size: Vector2?): (MvpWinnerScreen.MvpWinnerScreen, ScreenGui, Folder)
	local host = Instance.new("Folder")
	host.Name = "MvpWinnerScreenSpec"
	host.Archivable = false
	local gui = (template() :: ScreenGui):Clone()
	if size ~= nil then
		local screen = gui:FindFirstChild("Screen") :: Frame
		screen.AnchorPoint = Vector2.new(0, 0)
		screen.Position = UDim2.fromOffset(0, 0)
		screen.Size = UDim2.fromOffset(size.X, size.Y)
	end
	gui.Parent = host
	return MvpWinnerScreen.new(gui), gui, host
end

local function textWidth(text: string, size: number): number
	return TextService:GetTextSize(text, size, Enum.Font.FredokaOne, Vector2.new(1e5, 1e5)).X
end

local function prepared(): (MvpWinnerScreen.MvpWinnerScreen, ScreenGui, Folder)
	local screen, gui, host = rig()
	screen:Prepare({ Name = "NightCode", Score = 26, Color = Color3.fromRGB(255, 140, 0) })
	return screen, gui, host
end

return function(t: TestKit.Context)
	t.describe("MvpWinnerScreen template", function()
		t.it("has every part the binder drives", function()
			local gui = template()
			t.expect(gui).never.toBeNil()
			for _, path in {
				"Screen.MVP",
				"Screen.MVP.Splash.Art",
				"Screen.MVP.Title.Text",
				"Screen.MVP.Title.Shadow",
				"Screen.MVP.Score.Text",
				"Screen.MVP.Score.Shadow",
			} do
				if node(gui, path) == nil then
					t.fail("the template is missing " .. path)
				end
			end
			t.expect((node(gui, "Screen.MVP.Splash.Art") :: Instance):IsA("ImageLabel")).toBe(true)
		end)

		t.it("has text boxes that fit real names and scores at full height (1080p)", function()
			local screen, gui, host = rig(Vector2.new(1920, 1080))
			local title = node(gui, "Screen.MVP.Title.Text") :: TextLabel
			local score = node(gui, "Screen.MVP.Score.Text") :: TextLabel
			t.expect(title.TextXAlignment).toBe(Enum.TextXAlignment.Left)
			t.expect(score.TextXAlignment).toBe(Enum.TextXAlignment.Left)
			local height = math.floor(score.AbsoluteSize.Y)
			t.expect(textWidth("Score: 12,450", height)).toBeLessThanOrEqual(score.AbsoluteSize.X)
			t.expect(textWidth("MVP: SniperKing26", math.floor(title.AbsoluteSize.Y))).toBeLessThanOrEqual(title.AbsoluteSize.X)
			-- the two lines share their left edge in the tilted group's own space (AbsolutePosition includes the tilt),
			-- and end inside the splash
			local function left(frame: GuiObject): number
				return frame.Position.X.Scale - frame.Size.X.Scale * frame.AnchorPoint.X
			end
			local titleFrame = node(gui, "Screen.MVP.Title") :: Frame
			local scoreFrame = node(gui, "Screen.MVP.Score") :: Frame
			t.expect(math.abs(left(titleFrame) - left(scoreFrame))).toBeLessThan(0.005)
			local splash = node(gui, "Screen.MVP.Splash") :: Frame
			local right = titleFrame.Position.X.Scale + titleFrame.Size.X.Scale * (1 - titleFrame.AnchorPoint.X)
			t.expect(right).toBeLessThan(splash.Position.X.Scale + splash.Size.X.Scale * (1 - splash.AnchorPoint.X))
			screen:Destroy()
			host:Destroy()
		end)

		t.it("binds with everything hidden (no UiScreens transition shows it)", function()
			local screen, gui, host = rig()
			t.expect(screen:Inspect().Built).toBe(true)
			t.expect((node(gui, "Screen.MVP.Title.Text") :: TextLabel).TextTransparency).toBe(1)
			t.expect((node(gui, "Screen.MVP.Title.Text.UIStroke") :: UIStroke).Transparency).toBe(1)
			t.expect((node(gui, "Screen.MVP.Score.Shadow") :: TextLabel).TextTransparency).toBe(1)
			t.expect((node(gui, "Screen.MVP.Splash.Art") :: ImageLabel).ImageTransparency).toBe(1)
			screen:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("MvpWinnerScreen texts", function()
		t.it("Prepare writes MVP: <name> and Score: <n> on Text and Shadow", function()
			local screen, gui, host = rig()
			screen:Prepare({ Name = "NightCode", Score = 12450 })
			t.expect((node(gui, "Screen.MVP.Title.Text") :: TextLabel).Text).toBe("MVP: NightCode")
			t.expect((node(gui, "Screen.MVP.Title.Shadow") :: TextLabel).Text).toBe("MVP: NightCode")
			t.expect((node(gui, "Screen.MVP.Score.Text") :: TextLabel).Text).toBe("Score: 12,450")
			t.expect((node(gui, "Screen.MVP.Score.Shadow") :: TextLabel).Text).toBe("Score: 12,450")
			screen:Destroy()
			host:Destroy()
		end)
	end)

	t.describe("MvpWinnerScreen frames", function()
		t.it("shows nothing before the banner", function()
			local screen, gui, host = prepared()
			for _, m in { -1, 0, BEATS.BannerAt - 0.01 } do
				screen:Render(m, false)
				local view = screen:Inspect()
				t.expect(view.SplashAlpha).toBe(0)
				t.expect(view.TitleAlpha).toBe(0)
				t.expect(view.ScoreAlpha).toBe(0)
			end
			t.expect((node(gui, "Screen.MVP.Title.Text") :: TextLabel).TextTransparency).toBe(1)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("brushes the splash in left to right over BannerIn", function()
			local screen, gui, host = prepared()
			screen:Render(BEATS.BannerAt + BEATS.BannerIn * 0.5, false)
			local mid = screen:Inspect()
			t.expect(mid.SplashAlpha).toBe(1)
			t.expect(mid.Brush).toBeGreaterThan(MvpWinnerScreen.brushOffset(0))
			t.expect(mid.Brush).toBeLessThan(MvpWinnerScreen.brushOffset(1))
			t.expect((node(gui, "Screen.MVP.Splash.Art") :: ImageLabel).ImageTransparency).toBe(0)
			local brush = node(gui, "Screen.MVP.Splash.Art.MvpBrush") :: UIGradient
			t.expect(brush).never.toBeNil()
			t.expect(brush.Rotation).toBe(0)
			screen:Render(BEATS.BannerAt + BEATS.BannerIn, false)
			t.expect(screen:Inspect().Brush).toBeCloseTo(MvpWinnerScreen.brushOffset(1), 1e-6)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("slams the title 1.3 -> 1 over NamePop (by Size: no UIScale over its FitLine labels)", function()
			local screen, gui, host = prepared()
			local title = node(gui, "Screen.MVP.Title") :: Frame
			local base = (node(template(), "Screen.MVP.Title") :: Frame).Size
			screen:Render(BEATS.NameAt + 0.001, false)
			t.expect(screen:Inspect().TitleScale).toBeCloseTo(MvpWinnerScreen.Beats.TitleFrom, 0.02)
			screen:Render(BEATS.NameAt + BEATS.NamePop * 0.55, false)
			local s = screen:Inspect().TitleScale :: number
			t.expect(s).toBeCloseTo(MvpWinnerScreen.Beats.TitlePeak, 1e-3)
			t.expect(title.Size.X.Scale).toBeCloseTo(base.X.Scale * s, 1e-6)
			t.expect(title.Size.Y.Scale).toBeCloseTo(base.Y.Scale * s, 1e-6)
			t.expect(title:FindFirstChildOfClass("UIScale")).toBeNil()
			t.expect(screen:Inspect().TitleAlpha).toBe(1)
			screen:Render(BEATS.NameAt + BEATS.NamePop, false)
			t.expect(screen:Inspect().TitleScale).toBe(1)
			t.expect(title.Size).toEqual(base)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("counts the score up from 0 to the MVP's score", function()
			local screen, gui, host = prepared()
			local score = node(gui, "Screen.MVP.Score.Text") :: TextLabel
			screen:Render(BEATS.ScoreAt, false)
			t.expect(score.Text).toBe("Score: 0")
			screen:Render(BEATS.ScoreAt + BEATS.ScoreCount * 0.3, false)
			local middle = tonumber(string.match(score.Text, "%d+")) :: number
			t.expect(middle).toBeGreaterThan(0)
			t.expect(middle).toBeLessThan(26)
			t.expect((node(gui, "Screen.MVP.Score.Shadow") :: TextLabel).Text).toBe(score.Text)
			screen:Render(BEATS.ScoreAt + BEATS.ScoreCount, false)
			t.expect(score.Text).toBe("Score: 26")
			screen:Destroy()
			host:Destroy()
		end)

		t.it("is at rest after the beats: the authored look and the final texts", function()
			local screen, gui, host = prepared()
			screen:Render(REST, false)
			local view = screen:Inspect()
			t.expect(view.SplashAlpha).toBe(1)
			t.expect(view.TitleAlpha).toBe(1)
			t.expect(view.ScoreAlpha).toBe(1)
			t.expect(view.TitleScale).toBe(1)
			t.expect(view.ScoreScale).toBe(1)
			t.expect(view.SplashScale).toBe(1)
			t.expect(view.Title).toBe("MVP: NightCode")
			t.expect(view.Score).toBe("Score: 26")
			local source = template() :: ScreenGui
			for _, path in { "Screen.MVP.Title.Text", "Screen.MVP.Title.Shadow", "Screen.MVP.Score.Text" } do
				t.expect((node(gui, path) :: TextLabel).TextTransparency).toBe((node(source, path) :: TextLabel).TextTransparency)
			end
			t.expect((node(gui, "Screen.MVP.Splash.Art") :: ImageLabel).ImageTransparency)
				.toBe((node(source, "Screen.MVP.Splash.Art") :: ImageLabel).ImageTransparency)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("is pure in time: the same m draws the same frame", function()
			local screen, _gui, host = prepared()
			screen:Render(BEATS.ScoreAt + 0.2, false)
			local first = screen:Inspect()
			screen:Render(REST, false)
			screen:Render(0.2, false)
			screen:Render(BEATS.ScoreAt + 0.2, false)
			t.expect(screen:Inspect()).toEqual(first)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("reduced motion: fades and the count only", function()
			local screen, gui, host = prepared()
			screen:Render(BEATS.NameAt + BEATS.NamePop * 0.5, true)
			local view = screen:Inspect()
			t.expect(view.TitleScale).toBe(1)
			t.expect(view.SplashScale).toBe(1)
			t.expect(view.TitleAlpha).toBeCloseTo(0.5, 1e-3)
			t.expect(view.Brush).toBeCloseTo(MvpWinnerScreen.brushOffset(1), 1e-6)
			screen:Render(BEATS.ScoreAt + BEATS.ScoreCount + 0.05, true)
			t.expect(screen:Inspect().ScoreScale).toBe(1)
			t.expect((node(gui, "Screen.MVP.Score.Text") :: TextLabel).Text).toBe("Score: 26")
			screen:Destroy()
			host:Destroy()
		end)

		t.it("fits a long name into its box on a big screen (UiScale's BigText labels, also after a re-fit)", function()
			local screen, gui, host = rig(Vector2.new(2560, 1440)) -- the title box is 116 px tall: BigText
			local labels = { node(gui, "Screen.MVP.Title.Text") :: TextLabel, node(gui, "Screen.MVP.Title.Shadow") :: TextLabel }
			local factor = UiScale.factor(Vector2.new(2560, 1440), 1920, 1080)
			for _, label in labels do
				UiScale.FitLine(label, factor) -- as UiScreens' UiScale.Attach does
				t.expect(label:FindFirstChild("BigText")).never.toBeNil()
				t.expect(label.TextScaled).toBe(false)
			end
			screen:Prepare({ Name = "ABCDEFGHIJKLMNOPQRST", Score = 12450 })
			screen:Render(REST, false)
			for _, label in labels do
				local box = 100 * label.AbsoluteSize.X / label.AbsoluteSize.Y
				t.expect(label.TextSize).toBeLessThan(100)
				t.expect(textWidth(label.Text, label.TextSize)).toBeLessThanOrEqual(box)
			end
			local fitted = labels[1].TextSize
			-- a resize: UiScale draws it at 100 again; the binder fits it back (a deferred TextSize signal)
			UiScale.FitLine(labels[1], factor)
			task.wait()
			t.expect(labels[1].TextSize).toBe(fitted)
			-- a short name keeps the full size
			screen:Prepare({ Name = "Bob", Score = 3 })
			t.expect(labels[1].TextSize).toBe(100)
			screen:Destroy()
			host:Destroy()
		end)

		t.it("Reset hides everything; Destroy brings the authored look back", function()
			local screen, gui, host = prepared()
			screen:Render(REST, false)
			screen:Reset()
			local view = screen:Inspect()
			t.expect(view.SplashAlpha).toBe(0)
			t.expect(view.TitleAlpha).toBe(0)
			t.expect(view.ScoreAlpha).toBe(0)
			t.expect((node(gui, "Screen.MVP.Score.Text") :: TextLabel).TextTransparency).toBe(1)
			screen:Destroy()
			t.expect((node(gui, "Screen.MVP.Score.Text") :: TextLabel).TextTransparency).toBe(0)
			t.expect(node(gui, "Screen.MVP.Splash.Art.MvpBrush")).toBeNil()
			t.expect(node(gui, "Screen.MVP.Title.MvpSeq")).toBeNil()
			screen:Render(REST, false) -- a destroyed binder draws nothing
			t.expect((node(gui, "Screen.MVP.Score.Text") :: TextLabel).TextTransparency).toBe(0)
			host:Destroy()
		end)

		t.it("runs on a gui without the template parts", function()
			local gui = Instance.new("ScreenGui")
			local screen = MvpWinnerScreen.new(gui)
			screen:Prepare({ Name = "X", Score = 3 })
			screen:Render(REST, false)
			screen:Reset()
			t.expect(screen:Inspect().Built).toBe(false)
			screen:Destroy()
			gui:Destroy()
		end)
	end)
end
