--!strict
-- SettingsSystems/FpsCounter (2026-11-02, FinalSettings systems, plan D18; reference/final_settings/build/systems):
-- the Show FPS counter. "60 FPS" in a dark pill at the top left under the Roblox top bar (the preview's 22 / 20 px,
-- 20 px text, scaled with the screen and by UI Scale), shown only while ShowFps is on, counting frames only then.
-- (2026-11-02, LobbyHUD plan ★ D17) It is the in-match counter: hidden while the player is in the lobby (the lobby's
-- status line shows the frame rate), following the Deployed attribute and the LobbyScreen live; LobbyHidden = false
-- shows it everywhere again.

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

		t.it("the pill is the in-match counter (D17): Show FPS on and not in the lobby", function()
			t.expect(FpsCounter.LobbyHidden).toBe(true)
			t.expect(FpsCounter.wanted(true, false)).toBe(true) -- in a round
			t.expect(FpsCounter.wanted(true, true)).toBe(false) -- in the lobby: its status line shows the FPS
			t.expect(FpsCounter.wanted(false, false)).toBe(false)
			t.expect(FpsCounter.wanted(false, true)).toBe(false)
			t.expect(FpsCounter.wanted(true, true, false)).toBe(true) -- the switch off: shown everywhere, as before
			t.expect(FpsCounter.wanted(false, true, false)).toBe(false)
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

		t.it("the controller steps it from PreRender only while it shows", function()
			local source = (Controllers.DisplaySettingsController :: ModuleScript).Source
			for _, needle in {
				"local shown = FpsCounter.wanted(settingValue(\"ShowFps\") == true, inLobby())",
				"local clock: RBXScriptSignal = (RunService :: any).PreRender or RunService.RenderStepped",
				"elseif not shown and counterClock ~= nil then",
				"elseif key == \"ShowFps\" then\n\t\t\tapplyFps()",
			} do
				if string.find(source, needle, 1, true) == nil then
					t.fail("DisplaySettingsController lost: " .. needle)
				end
			end
		end)

		t.it("the controller follows the player into a round and back to the lobby live, without polling (D17)", function()
			local source = (Controllers.DisplaySettingsController :: ModuleScript).Source
			for _, needle in {
				"if player ~= nil and player:GetAttribute(Keys.PlayerAttributes.Deployed) == false then\n\t\treturn true",
				"return UiScreens:IsShown(LOBBY_SCREEN)",
				"maid:Add(player:GetAttributeChangedSignal(Keys.PlayerAttributes.Deployed):Connect(applyFps))",
				"maid:Add(UiScreens.Shown:Connect(function(name: string)\n\t\tif name == LOBBY_SCREEN then\n\t\t\tapplyFps()",
				"maid:Add(UiScreens.Hidden:Connect(function(name: string)\n\t\tif name == LOBBY_SCREEN then\n\t\t\tapplyFps()",
			} do
				if string.find(source, needle, 1, true) == nil then
					t.fail("DisplaySettingsController lost: " .. needle)
				end
			end
			t.expect(string.find(source, "Heartbeat", 1, true)).toBeNil() -- no per-frame poll for the lobby
			local controller = require(Controllers.DisplaySettingsController) :: any
			t.expect(controller:GetState().InLobby).toBe(false) -- Edit mode: no player, no lobby HUD showing
		end)
	end)
end
