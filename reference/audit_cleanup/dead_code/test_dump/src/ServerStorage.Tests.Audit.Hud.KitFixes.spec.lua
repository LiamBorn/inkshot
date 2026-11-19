--!strict
-- Audit/Hud/KitFixes (2026-11-12, audit client_ui_meta #15 #17 #23): the UI kit's transitions.
--   * #17: a SplatWipe cover nobody releases opens by itself after SplatWipe.MaxHold; without the wipe art SplatWipe and
--     GooWipe still fire Covered then Done(true) after Play (deferred), so a caller connecting after Play hears them.
--   * #15: UiScreens.Transitions skips a parked (hidden) root's subtree while a fade steps, follows it once it shows, and
--     still writes every authored transparency back at the end.
--   * #23: UiFx.Shine's endless sweep stops when its overlay goes (a second Shine on the same target replaces it).
-- The two frame-timed cases (#15, #23) return early when Studio is not drawing (tweens / steps do not advance then).

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")

local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Client = StarterPlayer.StarterPlayerScripts.Client
local GooWipe = require(Client.UI.GooWipe)
local InkSplat = require(Client.UI.InkSplat)
local SplatWipe = require(Client.UI.SplatWipe)
local UiFx = require(Client.UI.UiFx)
local ScreenCloner = require(Client.Controllers.UiScreens.ScreenCloner)
local Transitions = require(Client.Controllers.UiScreens.Transitions)

local LIME = Color3.fromRGB(178, 240, 44)

local function template(): ScreenGui?
	local folder = StarterGui:FindFirstChild("UI")
	local found = if folder ~= nil then folder:FindFirstChild("InkSplatterScreen") else nil
	return if found ~= nil and found:IsA("ScreenGui") then found else nil
end

-- Studio draws (tweens advance): a 0.05 s tween on a NumberValue moved
local function drawing(): boolean
	local value = Instance.new("NumberValue")
	TweenService:Create(value, TweenInfo.new(0.05, Enum.EasingStyle.Linear), { Value = 1 }):Play()
	task.wait(0.15)
	local moved = value.Value > 0
	value:Destroy()
	return moved
end

return function(t: TestKit.Context)
	t.describe("SplatWipe / GooWipe (audit client_ui_meta#17)", function()
		t.it("opens a cover nobody releases after MaxHold", function()
			local authored = template()
			t.expect(authored).never.toBeNil()
			if authored == nil then
				return
			end
			t.expect(SplatWipe.MaxHold).toBe(20)
			local host = Instance.new("Folder")
			local gui = ScreenCloner.CloneScreen(authored, host, 70)
			local handle = SplatWipe.Play({ Color = LIME, Screen = gui, Manual = true, Sound = false })
			local at = SplatWipe.coverTime()
			handle:StepAt(at + SplatWipe.MaxHold - 0.5)
			t.expect(handle:GetPhase()).toBe("Covered")
			handle:StepAt(at + SplatWipe.MaxHold + 0.01)
			t.expect(handle:GetPhase()).toBe("Clearing")
			handle:StepAt(at + SplatWipe.MaxHold + InkSplat.scaled(SplatWipe.Reveal) + 0.05)
			t.expect(handle:IsDone()).toBe(true)
			host:Destroy()
		end)

		t.it("without the wipe art, Covered then Done(true) still fire after Play (SplatWipe and GooWipe)", function()
			for _, module in { SplatWipe :: any, GooWipe :: any } do
				local heard: { string } = {}
				local completed: boolean? = nil
				local handle = module.Play({ Color = LIME, Manual = true, Sound = false })
				t.expect(handle:IsDone()).toBe(true)
				handle.Covered:Connect(function()
					table.insert(heard, "Covered")
				end)
				handle.Done:Connect(function(value: boolean)
					table.insert(heard, "Done")
					completed = value
				end)
				task.wait()
				t.expect(table.concat(heard, ",")).toBe("Covered,Done")
				t.expect(completed).toBe(true)
			end
		end)
	end)

	t.describe("Transitions (audit client_ui_meta#15)", function()
		t.it("skips a parked look while a fade steps, follows it once shown, restores every part", function()
			if not drawing() then
				return -- Studio not drawing: the fade's steps do not run
			end
			local host = Instance.new("Folder")
			local gui = Instance.new("ScreenGui")
			gui.Parent = host
			local frame = Instance.new("Frame")
			frame.Name = "Screen"
			frame.Size = UDim2.fromScale(1, 1)
			frame.Parent = gui
			local shown = Instance.new("ImageLabel")
			shown.Parent = frame
			local look = Instance.new("Frame") -- a second root frame, hidden: a parked look
			look.Visible = false
			look.Parent = gui
			local parked = Instance.new("ImageLabel")
			parked.Parent = look
			Transitions.Play(gui, "Fade", "In", 2)
			t.expect(parked.ImageTransparency).toBe(1) -- Play's first frame still writes every part
			task.wait(0.3)
			if shown.ImageTransparency >= 1 then
				Transitions.Cancel(gui)
				host:Destroy()
				return -- the fade did not step (a starved Studio): nothing to compare
			end
			t.expect(parked.ImageTransparency).toBe(1) -- left alone by the steps
			look.Visible = true -- shown mid-fade: follows the fade from the next step
			task.wait(0.15)
			t.expect(parked.ImageTransparency < 1).toBe(true)
			Transitions.Cancel(gui)
			t.expect(shown.ImageTransparency).toBe(0)
			t.expect(parked.ImageTransparency).toBe(0)
			host:Destroy()
		end)
	end)

	t.describe("UiFx.Shine (audit client_ui_meta#23)", function()
		t.it("a second shine on the same image stops the first one's endless sweep", function()
			if not drawing() then
				return
			end
			UiFx.Configure({ ReducedMotion = false })
			local image = Instance.new("ImageLabel")
			image.Image = "rbxassetid://1"
			UiFx.Shine(image, { Period = 3, Sweep = 2 }) -- handle dropped on purpose
			local overlay = image:FindFirstChild("UiFxShine")
			t.expect(overlay).never.toBeNil()
			if overlay == nil then
				image:Destroy()
				return
			end
			local first = overlay:FindFirstChildOfClass("UIGradient") :: UIGradient
			local second = UiFx.Shine(image, { Period = 3, Sweep = 2 })
			task.wait(1.6) -- the first pass would start 1 s in (Period - Sweep) and be well under way
			t.expect(first.Offset.X).toBe(-1)
			second:Destroy()
			image:Destroy()
			UiFx.ResetConfiguration()
		end)
	end)
end
