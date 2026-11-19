--!strict
--[[
	budgets — (audit 2026-11-13, rules + scale "Budgets") read-only: this server's DataStore and MemoryStore requests in the
	last minute against Roblox's published limits (AnalyticsService/RequestMeter), and the analytics events it logged.
]]

local Players = game:GetService("Players")

local RequestMeter = require(script.Parent.Parent.Parent.AnalyticsService.RequestMeter)
local RobloxEvents = require(script.Parent.Parent.Parent.AnalyticsService.RobloxEvents)

return {
	Name = "budgets",
	Aliases = { "budget", "quota" },
	Group = "Tools",
	Description = "DataStore / MemoryStore requests per minute against Roblox's limits (this server)",
	Order = 925,
	Args = {},
	Run = function(ctx: any): any
		local players = #Players:GetPlayers()
		local lines = RequestMeter.report(players)
		local events = {}
		for name, count in RobloxEvents.counts() do
			table.insert(events, string.format("%s %d", name, count))
		end
		table.sort(events)
		if #events > 0 then
			table.insert(lines, string.sub("Events: " .. table.concat(events, ", "), 1, 120))
		end
		return ctx.Lines(string.format("Requests in the last minute, %d player(s) here", players), lines)
	end,
}
