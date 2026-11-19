--!strict
-- Admin/PanelView: the admin bar's Edit-mode build (client helper, admin panel 2026-10-08; CONTRACT.md §7,
-- PLAN.md §2 / §4): the ScreenGui settings, the bubble pill, row height / list width / 10-row rules, the
-- selected row's colours, auto-scroll, the result feed (green / red, at most 4, newest first), the column's
-- top (default, under the match HUD, clamped). Built in a detached Folder; reduced motion makes it instant.
-- The open / close tween timing is checked only while Studio draws (TweenService pauses otherwise).

local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = StarterPlayer.StarterPlayerScripts.Client
local AdminUiConfig = require(ReplicatedStorage.Shared.Config.AdminUiConfig)
local PanelView = require(Client.Controllers.AdminController.PanelView)
local UiFx = require(Client.UI.UiFx)

local function state(rows: { string }, highlight: number, extra: { [string]: any }?): any
	local list = {}
	for _, label in rows do
		table.insert(list, { Label = label })
	end
	local s: { [string]: any } = { Prefix = "", Input = "", Rows = list, Highlight = highlight, PromptKey = "0:command" }
	for key, value in extra or {} do
		s[key] = value
	end
	return s
end

local function drawing(): boolean
	local probe = Instance.new("NumberValue")
	TweenService:Create(probe, TweenInfo.new(0.05, Enum.EasingStyle.Linear), { Value = 1 }):Play()
	task.wait(0.15)
	local moved = probe.Value > 0.5
	probe:Destroy()
	return moved
end

return function(t: any)
	local host: Folder
	local view: any

	t.describe("Admin PanelView", function()
		t.beforeEach(function()
			UiFx.Configure({ ReducedMotion = true })
			host = Instance.new("Folder")
			view = PanelView.new(host, {
				HudBottom = function(): number?
					return nil
				end,
			})
		end)

		t.afterEach(function()
			view:Destroy()
			host:Destroy()
			UiFx.ResetConfiguration()
		end)

		t.it("builds the AdminPanel ScreenGui the plan asks for", function()
			local gui = host:FindFirstChild("AdminPanel")
			t.expect(gui).never.toBeNil()
			local screen = gui :: ScreenGui
			t.expect(screen.DisplayOrder).toBe(90)
			t.expect(screen.ResetOnSpawn).toBe(false)
			t.expect(screen.ScreenInsets).toBe(Enum.ScreenInsets.CoreUISafeInsets)
			t.expect(screen:GetAttribute("DesignWidth")).toBe(1920)
			t.expect(view:Inspect().Built).toBe(false) -- the bar is built for admins only
			t.expect(view:Inspect().Top).toBe(AdminUiConfig.Layout.Top)
		end)

		t.it("draws a black see-through pill bubble, a circle when empty", function()
			view:Render(state({ "fly" }, 1), "Open")
			view:Open()
			local bubble = view:Inspect().Bubble
			t.expect(bubble.Height).toBe(30)
			t.expect(bubble.Width).toBe(30)
			t.expect(bubble.Color).toBe("000000")
			t.expect(bubble.Transparency).toBe(0.4)
			view:Render(state({ "LiamBorn" }, 1, { Prefix = "give", Hint = "‹players›", PromptKey = "1:players" }), "Prompt")
			bubble = view:Inspect().Bubble
			t.expect(bubble.Width > 30 + PanelView.measure("give", AdminUiConfig.Bubble.TextSize, false)).toBe(true)
			t.expect(bubble.Prefix).toBe("give")
			t.expect(bubble.Hint).toBe("‹players›")
		end)

		t.it("sizes the list: 36 px rows, width = widest + 48 (132..420), at most 10 rows", function()
			view:Render(state({ "fly", "ban", "kick" }, 1), "Open")
			view:Open()
			local info = view:Inspect()
			t.expect(info.List.Height).toBe(3 * 36)
			t.expect(info.List.Width).toBe(132)
			t.expect(info.List.ScrollBarThickness).toBe(0)
			t.expect(info.List.Corner).toBe(12)
			t.expect(info.Rows[2].Height).toBe(36)
			t.expect(info.Rows[2].Y).toBe(36)
			local many = {}
			for i = 1, 15 do
				table.insert(many, "command" .. i)
			end
			view:Render(state(many, 1), "Filter")
			info = view:Inspect()
			t.expect(info.List.Height).toBe(10 * 36)
			t.expect(info.List.CanvasHeight).toBe(15 * 36)
			view:Render(state({ string.rep("W", 60) }, 1), "Filter")
			t.expect(view:Inspect().List.Width).toBe(420)
			t.expect(PanelView.listWidth(100)).toBe(148)
		end)

		t.it("paints the selected row white with bold #111 text and scrolls it into view", function()
			local many = {}
			for i = 1, 15 do
				table.insert(many, "row" .. i)
			end
			view:Render(state(many, 2), "Open")
			view:Open()
			local info = view:Inspect()
			t.expect(info.Rows[2].Selected).toBe(true)
			t.expect(info.Rows[2].Bold).toBe(true)
			t.expect(info.Rows[2].TextColor).toBe("111111")
			t.expect(info.Rows[1].Bold).toBe(false)
			t.expect(info.Rows[1].TextColor).toBe("ffffff")
			t.expect(info.List.HighlightY).toBe(36)
			t.expect(info.List.HighlightColor).toBe("ffffff")
			view:Render(state(many, 12), "Highlight")
			info = view:Inspect()
			t.expect(info.List.HighlightY).toBe(11 * 36)
			t.expect(info.List.CanvasY).toBe(12 * 36 - 10 * 36)
			t.expect(info.Rows[12].TextColor).toBe("111111")
			t.expect(info.Rows[2].TextColor).toBe("ffffff")
			t.expect(PanelView.scrollTo(1, 72, 360, 36)).toBe(0)
			t.expect(PanelView.scrollTo(5, 72, 360, 36)).toBe(72)
		end)

		t.it("dims rows that can't be used", function()
			local s = state({ "me", "Night" }, 1)
			s.Rows[2].Dim = true
			view:Render(s, "Open")
			view:Open()
			t.expect(view:Inspect().Rows[2].Dim).toBe(true)
		end)

		t.it("stacks at most 4 result pills, newest first, green ok and red refused", function()
			for i = 1, 5 do
				view:ShowResult({ Ok = i % 2 == 1, Text = "result " .. i })
			end
			local feed = view:Inspect().Feed
			t.expect(#feed).toBe(4)
			t.expect(feed[1].Text).toBe("result 5")
			t.expect(feed[1].Ok).toBe(true)
			t.expect(feed[2].Ok).toBe(false)
			local r = AdminUiConfig.Result
			t.expect(feed[1].Height).toBe(r.Height)
			view:ShowResult({ Ok = true, Text = "Admins", Lines = { "LiamBorn", "Night", "a", "b", "c", "d", "e", "f", "g" } })
			feed = view:Inspect().Feed
			t.expect(feed[1].Height).toBe(r.Height + r.MaxLines * r.LineHeight + 6) -- 8 lines at most
		end)

		t.it("sits under the match HUD while it shows, clamped", function()
			local folder = Instance.new("Folder")
			local hud = PanelView.new(folder, {
				HudBottom = function(): number?
					return 100000
				end,
			})
			t.expect(hud:Inspect().Top).toBe(AdminUiConfig.Layout.MaxTop)
			hud:Destroy()
			folder:Destroy()
		end)

		t.it("shows the touch button only when asked", function()
			t.expect(view:Inspect().TouchButton).toBe(false)
			view:SetTouchButton(true)
			t.expect(view:Inspect().TouchButton).toBe(true)
			view:SetTouchButton(false)
			t.expect(view:Inspect().TouchButton).toBe(false)
		end)

		t.it("tweens open and closed in time (skipped while Studio isn't drawing)", function()
			UiFx.Configure({ ReducedMotion = false })
			if not drawing() then
				print("[Admin] PanelView timing check skipped: Studio isn't drawing")
				return
			end
			view:Render(state({ "fly", "ban", "kick" }, 1), "Open")
			view:Open()
			local gui = host:FindFirstChild("AdminPanel") :: ScreenGui
			local list = gui:FindFirstChild("List", true) :: CanvasGroup
			local scale = gui:FindFirstChild("BubbleScale", true) :: UIScale
			t.expect(list.Size.Y.Offset < 3 * 36).toBe(true) -- still opening
			task.wait(AdminUiConfig.Tweens.OpenList + 0.15)
			t.expect(list.Size.Y.Offset).toBe(3 * 36)
			t.expect(list.GroupTransparency).toBeCloseTo(0, 0.01)
			t.expect(scale.Scale).toBeCloseTo(1, 0.01)
			view:Close()
			local bar = gui:FindFirstChild("Bar", true) :: Frame
			t.expect(bar.Visible).toBe(true) -- fading out
			task.wait(AdminUiConfig.Tweens.Close + 0.15)
			t.expect(bar.Visible).toBe(false)
		end)
	end)
end
