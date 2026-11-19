--!strict
--[[
	Quests/QuestServiceLive (weekly quests build, server helper, 2026-10-10; playtest only, run INSIDE the game VM so
	`require` returns the booted services):
		game:GetService("ServerScriptService").Server.DevBridge:Invoke("RunTests", { Filter = "Quests/QuestServiceLive" })
	Read-only checks of the booted QuestService: it booted, every loaded player has this week's quests drawn (one
	per tier) and the owner view carries them (ProfileView.Quests: Enabled, Week, ResetsAt, Slots), and the new
	signals it listens to exist. It changes nothing (no events fed, nothing paid). Skipped in Edit mode.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local QuestWeek = require(ReplicatedStorage.Shared.Quests.QuestWeek)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function waitUntil(predicate: () -> boolean, timeout: number): boolean
	local started = os.clock()
	while not predicate() do
		if os.clock() - started > timeout then
			return false
		end
		task.wait(0.1)
	end
	return true
end

return function(t: TestKit.Context)
	if not RunService:IsRunning() then
		t.skip("Quests integration (needs a running playtest)", function() end)
		return
	end

	local Services = ServerScriptService.Server.Services
	local DataService = (require :: any)(Services.DataService)
	local MovementValidationService = (require :: any)(Services.MovementValidationService)
	local ProgressionService = (require :: any)(Services.ProgressionService)
	local QuestService = (require :: any)(Services.QuestService)

	t.describe("Quests integration", function()
		t.it("booted with the signals it listens to", function()
			t.expect(QuestService:GetTracker()).never.toBeNil()
			t.expect(type(DataService.ProfileReleasing.Connect)).toBe("function")
			t.expect(type(ProgressionService.Granted.Connect)).toBe("function")
			t.expect(type(MovementValidationService.Launched.Connect)).toBe("function")
		end)

		t.it("drew this week's quests for every loaded player and sends them in the owner view", function()
			local week = QuestWeek.weekOf(os.time())
			for _, player in Players:GetPlayers() do
				t.expect(waitUntil(function()
					return DataService:IsLoaded(player)
				end, 15)).toBe(true)
				local view = DataService:GetView(player)
				local quests = QuestService:GetQuests(player)
				t.expect(quests).never.toBeNil()
				t.expect(view.Quests.Enabled).toBe(QuestConfig.Enabled)
				if QuestConfig.Enabled then
					t.expect(quests.Week).toBe(week)
					t.expect(#quests.Slots).toBe(QuestConfig.SlotsPerWeek)
					for index, entry in quests.Slots do
						t.expect(entry.Tier).toBe(QuestConfig.Tiers[index])
						t.expect(entry.Progress <= entry.Target).toBe(true)
					end
					t.expect(view.Quests.Week).toBe(week)
					t.expect(view.Quests.ResetsAt).toBe(QuestWeek.resetsAt(week))
					t.expect(#view.Quests.Slots).toBe(#quests.Slots)
				end
			end
		end)
	end)
end
