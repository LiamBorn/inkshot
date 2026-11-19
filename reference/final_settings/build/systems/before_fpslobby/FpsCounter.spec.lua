--!strict
-- SettingsSystems/FpsCounter (2026-11-02, FinalSettings systems, plan D18; reference/final_settings/build/systems):
-- the Show FPS counter. "60 FPS" in a dark pill at the top left under the Roblox top bar (the preview's 22 / 20 px,
-- 20 px text, scaled with the screen and by UI Scale), shown only while ShowFps is on, counting frames only then.

local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local FpsCounter = require(Controllers.DisplaySettingsController.FpsCounter)

local function holder(): Folder
	local folder = Instance.new("Folder")
	folder.Name = "SettingsSystemsFpsSpec"
	folder.Archivable = false
	folder.Parent = StarterGui
	return folder
end

local function viewport(): Vector2
	local camera = Workspace.CurrentCamera
	return if camera ~= nil then camera.ViewportSize else Vector2.new(1920, 1080)
end

return function(t: TestKit.Context)
	t.describe("FpsCounter maths", function()
		t.it("rate: whole frames per second, 0 before anything was measured", function()
			t.expect(FpsCounter.rate(31, 31 / 60)).toBe(60)
			t.expect(FpsCounter.rate(16, 16 / 30)).toBe(30)
			t.expect(FpsCounter.rate(29, 0.5)).toBe(58)
			t.expect(FpsCounter.rate(0, 0)).toBe(0)
			t.expect(FpsCounter.rate(10, 0 / 0)).toBe(0)
			t.expect(FpsCounter.rate(-1, 1)).toBe(0)
		end)

		t.it("text and the screen factor (never under 75 %, times UI Scale)", function()
			t.expect(FpsCounter.text(60)).toBe("60 FPS")
			t.expect(FpsCounter.text(nil)).toBe("-- FPS")
			t.expect(FpsCounter.factor(Vector2.new(1920, 1080), 1)).toBeCloseTo(1, 1e-9)
			t.expect(FpsCounter.factor(Vector2.new(3840, 2160), 1)).toBeCloseTo(2, 1e-9)
			t.expect(FpsCounter.factor(Vector2.new(844, 390), 1)).toBeCloseTo(0.75, 1e-9)
			t.expect(FpsCounter.factor(Vector2.new(1920, 1080), 1.2)).toBeCloseTo(1.2, 1e-9)
			t.expect(FpsCounter.factor(Vector2.new(1920, 1080), 0 / 0)).toBeCloseTo(1, 1e-9)
		end)
	end)

	t.describe("FpsCounter", function()
		t.it("builds a hidden ScreenGui under the Roblox top bar, top left, above the HUD", function()
			local folder = holder()
			local counter = FpsCounter.new(folder)
			local gui = counter.Gui
			t.expect(gui.Name).toBe("FpsCounter")
			t.expect(gui.Parent).toBe(folder)
			t.expect(gui.Enabled).toBe(false)
			t.expect(gui.IgnoreGuiInset).toBe(false)
			t.expect(gui.ResetOnSpawn).toBe(false)
			t.expect(gui.DisplayOrder).toBe(90)
			local label = gui:FindFirstChild("Label") :: TextLabel
			local f = FpsCounter.factor(viewport(), 1)
			t.expect(label.Position).toEqual(UDim2.fromOffset(math.round(22 * f), math.round(20 * f)))
			t.expect(label.TextSize).toBe(math.round(20 * f))
			t.expect(label.Text).toBe("-- FPS")
			t.expect(counter:IsShown()).toBe(false)
			counter:Destroy()
			t.expect(gui.Parent).toBeNil()
			folder:Destroy()
		end)

		t.it("counts frames only while shown and writes the rate twice a second", function()
			local folder = holder()
			local counter = FpsCounter.new(folder)
			for _ = 1, 40 do
				counter:Step(1 / 60) -- hidden: nothing
			end
			t.expect(counter:GetText()).toBe("-- FPS")
			counter:SetShown(true)
			t.expect(counter.Gui.Enabled).toBe(true)
			for _ = 1, 31 do
				counter:Step(1 / 60)
			end
			t.expect(counter:GetText()).toBe("60 FPS")
			for _ = 1, 16 do
				counter:Step(1 / 30)
			end
			t.expect(counter:GetText()).toBe("30 FPS")
			counter:SetShown(false)
			t.expect(counter:IsShown()).toBe(false)
			counter:Step(1) -- hidden again: nothing
			t.expect(counter:GetText()).toBe("30 FPS")
			counter:SetShown(true)
			t.expect(counter:GetText()).toBe("-- FPS") -- a fresh measure each time it shows
			counter:Destroy()
			folder:Destroy()
		end)

		t.it("follows UI Scale", function()
			local folder = holder()
			local counter = FpsCounter.new(folder, { Scale = 1 })
			local label = counter.Gui:FindFirstChild("Label") :: TextLabel
			counter:SetScale(1.2)
			local f = FpsCounter.factor(viewport(), 1.2)
			t.expect(label.TextSize).toBe(math.clamp(math.round(20 * f), 1, 100))
			t.expect(label.Position).toEqual(UDim2.fromOffset(math.round(22 * f), math.round(20 * f)))
			counter:Destroy()
			folder:Destroy()
		end)

		t.it("the controller steps it from PreRender only while ShowFps is on", function()
			local source = (Controllers.DisplaySettingsController :: ModuleScript).Source
			for _, needle in {
				"local shown = settingValue(\"ShowFps\") == true",
				"local clock: RBXScriptSignal = (RunService :: any).PreRender or RunService.RenderStepped",
				"elseif not shown and counterClock ~= nil then",
				"elseif key == \"ShowFps\" then\n\t\t\tapplyFps()",
			} do
				if string.find(source, needle, 1, true) == nil then
					t.fail("DisplaySettingsController lost: " .. needle)
				end
			end
		end)
	end)
end
