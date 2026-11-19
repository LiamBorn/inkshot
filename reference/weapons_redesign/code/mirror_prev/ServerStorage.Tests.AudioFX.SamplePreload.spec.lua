--!strict
-- AudioFX/SamplePreload (2026-10-12, live audit, reference/live_fix_cleanups): AudioController warms the
-- sample cache with Sound instances (AudioController.PreloadSounds), never bare id strings. PreloadAsync
-- fetched the strings as images (AssetDelivery 403 IncorrectAssetType, one error per sample per boot) and
-- the first play of each cue still loaded late.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Controllers = StarterPlayer.StarterPlayerScripts.Client.Controllers

local function destroyAll(sounds: { Sound })
	for _, sound in sounds do
		sound:Destroy()
	end
end

return function(t: TestKit.Context)
	local AudioController = require(Controllers.AudioController) :: any
	local AudioConfig = require(ReplicatedStorage.Shared.Config.AudioConfig) :: any

	t.describe("AudioController.PreloadSounds", function()
		t.it("makes one silent, unparented Sound per distinct id and skips empty ids", function()
			local sounds: { Sound } = AudioController.PreloadSounds({
				A = { Id = "rbxassetid://111" },
				B = { Id = "rbxassetid://111" }, -- same sample under two names
				C = { Id = "rbxasset://sounds/impact_water.mp3" },
				D = { Id = "" },
			})
			t.expect(#sounds).toBe(2)
			local ids: { [string]: boolean } = {}
			for _, sound in sounds do
				t.expect(typeof(sound)).toBe("Instance")
				t.expect(sound.ClassName).toBe("Sound")
				t.expect(sound.Parent).toBeNil()
				t.expect(sound.Volume).toBe(0)
				t.expect(sound.Playing).toBe(false)
				ids[sound.SoundId] = true
			end
			t.expect(ids["rbxassetid://111"]).toBe(true)
			t.expect(ids["rbxasset://sounds/impact_water.mp3"]).toBe(true)
			destroyAll(sounds)
		end)

		t.it("covers every sample of the catalog (AudioConfig.Samples)", function()
			local distinct: { [string]: boolean } = {}
			local count = 0
			for _, sample in AudioConfig.Samples do
				if type(sample.Id) == "string" and sample.Id ~= "" and not distinct[sample.Id] then
					distinct[sample.Id] = true
					count += 1
				end
			end
			local sounds: { Sound } = AudioController.PreloadSounds(AudioConfig.Samples)
			t.expect(#sounds).toBe(count)
			local covered = 0
			for _, sound in sounds do
				if distinct[sound.SoundId] then
					covered += 1
				end
			end
			t.expect(covered).toBe(count)
			destroyAll(sounds)
		end)

		t.it("the start preloads those Sounds, not the id strings", function()
			local source = (Controllers.AudioController :: ModuleScript).Source
			t.expect(string.find(source, "PreloadAsync(sounds)", 1, true) ~= nil).toBe(true)
			t.expect(string.find(source, "PreloadAsync(ids)", 1, true)).toBeNil()
		end)
	end)
end
