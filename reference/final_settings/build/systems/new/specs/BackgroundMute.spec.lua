--!strict
-- SettingsSystems/BackgroundMute (2026-11-02, FinalSettings systems; reference/final_settings/build/systems/CHANGES.md):
-- Mute In Background. AudioController:HoldMaster holds the Master bus silent and gives it back; the window's focus
-- (UserInputService WindowFocusReleased / WindowFocused -> :SetWindowFocused) holds it only while MuteInBackground is
-- on, and the setting changing applies at once. The nested buses follow Master (Roblox multiplies down the tree).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers
local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig) :: any
local SettingsSchema = require(Controllers.SettingsController.SettingsSchema)

return function(t: TestKit.Context)
	local module = Controllers.AudioController :: ModuleScript
	local SettingsController = require(Controllers.SettingsController) :: any

	t.afterEach(function()
		SettingsController:ApplyProfileSettings(SettingsSchema.defaults())
	end)

	-- Runs `body(master)` with a built InkAudio tree (Init), then removes it (Stop), as AudioFX/AudioBuses does.
	local function withBuses(body: (AudioController: any, master: SoundGroup) -> ())
		local AudioController = require(module) :: any
		local existing = {}
		for _, child in SoundService:GetChildren() do
			existing[child] = true
		end
		local ok, err = pcall(function()
			AudioController:Init()
			local root: Instance? = nil
			for _, child in SoundService:GetChildren() do
				if child.Name == "InkAudio" and not existing[child] then
					root = child
				end
			end
			assert(root, "Init made no SoundService.InkAudio")
			local master = (root :: Instance):FindFirstChild("Master") :: SoundGroup
			assert(master and master:IsA("SoundGroup"), "no Master SoundGroup")
			AudioController:HoldMaster(false, 0) -- the buses at their setting volumes
			body(AudioController, master)
		end)
		AudioController:SetWindowFocused(true, 0)
		AudioController:HoldMaster(false, 0)
		AudioController:Stop()
		for _, child in SoundService:GetChildren() do
			if child.Name == "InkAudio" and not existing[child] then
				child:Destroy()
			end
		end
		if not ok then
			t.fail(tostring(err))
		end
	end

	t.describe("AudioController background mute", function()
		t.it("HoldMaster silences Master and gives it back; the buses under it keep their own volume", function()
			t.expect(AudioConfig.NestedBuses).toBe(true)
			withBuses(function(AudioController, master)
				local rest = master.Volume
				local sfx = (master:FindFirstChild("SFX") :: SoundGroup).Volume
				t.expect(rest).toBeGreaterThan(0)
				AudioController:HoldMaster(true, 0)
				t.expect(master.Volume).toBe(0)
				t.expect((master:FindFirstChild("SFX") :: SoundGroup).Volume).toBeCloseTo(sfx, 1e-6)
				AudioController:HoldMaster(false, 0)
				t.expect(master.Volume).toBeCloseTo(rest, 1e-6)
			end)
		end)

		t.it("the window going to the background silences the game only while MuteInBackground is on", function()
			withBuses(function(AudioController, master)
				local rest = master.Volume
				t.expect(SettingsController:GetValue("MuteInBackground")).toBe(false)
				AudioController:SetWindowFocused(false, 0)
				t.expect(master.Volume).toBeCloseTo(rest, 1e-6) -- the default: no change
				AudioController:SetWindowFocused(true, 0)
				SettingsController:Set("MuteInBackground", true)
				AudioController:SetWindowFocused(false, 0)
				t.expect(master.Volume).toBe(0)
				AudioController:SetWindowFocused(true, 0)
				t.expect(master.Volume).toBeCloseTo(rest, 1e-6)
			end)
		end)

		t.it("a fade starts from the current volume (nothing jumps until the frame clock eases it)", function()
			withBuses(function(AudioController, master)
				local rest = master.Volume
				SettingsController:Set("MuteInBackground", true)
				AudioController:SetWindowFocused(false) -- the default 0.2 s fade (no frame clock in Edit mode)
				t.expect(master.Volume).toBeCloseTo(rest, 1e-6)
			end)
		end)

		t.it("Start follows the window's focus and the setting", function()
			local source = module.Source
			for _, needle in {
				"UserInputService.WindowFocusReleased:Connect(function()\n\t\tAudioController:SetWindowFocused(false)",
				"UserInputService.WindowFocused:Connect(function()\n\t\tAudioController:SetWindowFocused(true)",
				"elseif key == MUTE_SETTING then\n\t\t\t\tapplyBackgroundMute()",
				"settingValue(MUTE_SETTING) == true and not windowFocused",
				"if backgroundHold.Gain ~= backgroundHold.Target then",
			} do
				if string.find(source, needle, 1, true) == nil then
					t.fail("AudioController lost: " .. needle)
				end
			end
		end)
	end)
end
