--!strict
-- Audit/Server (2026-11-12) server_meta#13: the admin quest "complete" then "reroll" paid the same slot again and again.
-- A paid quest is never rerolled now (QuestTracker answers AlreadyDone, as the Quest Reroll consumable already did);
-- an unfinished one still rerolls.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local QuestDraw = require(ReplicatedStorage.Shared.Quests.QuestDraw)
local QuestTracker = require(ServerScriptService.Server.Services.QuestService.QuestTracker)
local Support = require(script.Parent.Parent.Parent.Data.Support)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local MONDAY = 1791158400 -- 2026-10-05 00:00 UTC: week 2961 starts
local WEEK = 2961

local function slot(template: string, tier: string, target: number, amount: number, weapon: string?): { [string]: any }
	return {
		Template = template,
		Tier = tier,
		Variant = { Weapon = weapon },
		Text = QuestDraw.render(template, tier, { Weapon = weapon }) or template,
		Target = target,
		Progress = 0,
		Reward = { Kind = "Coins", Amount = amount },
		DoneAt = 0,
		Paid = false,
	}
end

return function(t: TestKit.Context)
	t.it("a paid quest can't be rerolled, so complete + reroll pays once; an unfinished one rerolls", function()
		local clock = Support.fakeClock(MONDAY + 3600)
		local server = Support.harness({ Clock = clock })
		local tracker = QuestTracker.new({
			Data = Support.dataAdapter(server.Manager, nil, {}),
			Now = clock.Now,
			Rotation = function(): QuestTracker.Rotation
				return { Modes = { TeamDeathmatch = true, CaptureTheFlag = true }, JumpPads = true } :: any
			end,
			OnCompleted = function() end,
			Config = table.clone(QuestConfig) :: any,
		})
		local player = Support.load(server, 4101)
		Support.set(server, player, {
			Quests = {
				Week = WEEK,
				Slots = {
					slot("Splats", "Easy", 15, 250),
					slot("SplatsWith", "Medium", 25, 500, "InkPistol"),
					slot("Turf", "Hard", 6000, 1000),
				},
				LastWeek = {},
			},
		})
		t.expect((tracker:Complete(player, 1))).toBe(true)
		local coins = server.Manager:GetData(player).Currency
		local ok, why = tracker:Reroll(player, 1)
		t.expect(ok).toBe(false)
		t.expect(why).toBe("AlreadyDone")
		t.expect(server.Manager:GetData(player).Quests.Slots[1].Paid).toBe(true)
		t.expect((tracker:Complete(player, 1))).toBe(false) -- and so it can't be paid again
		t.expect(server.Manager:GetData(player).Currency).toBe(coins)
		t.expect((tracker:Reroll(player, 3))).toBe(true) -- an unfinished quest still rerolls (the admin tool)
	end)
end
