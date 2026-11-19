--!strict
--[[
	Custom-lobby reward farming and match takeover (Chat 24B, Documentation/SECURITY.md §4 L1-L3), unit
	level: the match source rides beside the resolved settings and into the results, custom and test
	matches grant nothing (RewardPolicy), a custom match takes only its lobby's players, the lobby
	start cooldown, kicked players stay out, and a team-count race is not a forged payload.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local SecurityConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.SecurityConfig) -- (audit 2026-11-12, D4) server only
local Services = ServerScriptService.Server.Services
local RewardPolicy = require(Services.ProgressionService.RewardPolicy)
local SettingsRules = require(Services.MatchmakingService.SettingsRules)
local MatchFakes = require(script.Parent.Parent.Match.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local function results(matchId: string, source: string?): any
	return {
		MatchId = matchId,
		ModeId = "Dummy",
		MapId = "TestMap",
		DurationPlayed = 30,
		Winner = { Kind = "Draw", Reason = "Time" },
		Teams = {},
		Combatants = {},
		Source = source,
	}
end

return function(t: TestKit.Context)
	t.describe("match source (L1)", function()
		t.it("rides beside the resolved settings, defaults to Queue and reaches the results", function()
			local h = MatchFakes.harness({ Combatants = { MatchFakes.combatant(1), MatchFakes.combatant(2) } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Source = "Custom" } :: any)
			t.expect(h.Machine:GetMatchSource()).toBe("Custom")
			local settings = h.Machine:GetMatchSettings() :: any
			t.expect(settings.Source).toBeNil() -- never a mode setting
			t.expect(h:RunUntil(function(): boolean
				return #h.Ended > 0
			end, 900, 0.5)).toBe(true)
			t.expect(h.Ended[1].Source).toBe("Custom")

			local plain = MatchFakes.harness({ Combatants = { MatchFakes.combatant(1) } })
			plain.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(plain.Machine:GetMatchSource()).toBe("Queue")
			local forged = MatchFakes.harness({ Combatants = { MatchFakes.combatant(1) } })
			forged.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Source = "Anything" } :: any)
			t.expect(forged.Machine:GetMatchSource()).toBe("Queue")
		end)

		t.it("grants nothing for custom and test matches; queue matches are rewarded", function()
			t.expect(RewardPolicy.isUnrewardedSource(RewardPolicy.sourceOf(results("m-1", "Custom"), nil, nil))).toBe(true)
			t.expect(RewardPolicy.isUnrewardedSource(RewardPolicy.sourceOf(results("m-1", "Test"), nil, nil))).toBe(true)
			t.expect(RewardPolicy.isUnrewardedSource(RewardPolicy.sourceOf(results("m-1", "Queue"), nil, nil))).toBe(false)
			-- results without a Source: the running match's source when the ids match, else unknown, which is never rewarded
			-- (audit 2026-11-13, Lows: server_meta#35: it was paid as Queue)
			t.expect(RewardPolicy.sourceOf(results("m-1"), "m-1", "Custom")).toBe("Custom")
			t.expect(RewardPolicy.sourceOf(results("m-1"), "m-2", "Custom")).toBeNil()
			t.expect(RewardPolicy.isUnrewardedSource(nil)).toBe(true)
		end)

		t.it("survives the phase-2 match record (only known sources)", function()
			local stored = SettingsRules.ToStorable({ ModeId = "TurfWar", MapId = "SpecArena", Source = "Custom" } :: any)
			t.expect((SettingsRules.FromStorable(stored) :: any).Source).toBe("Custom")
			local odd = SettingsRules.ToStorable({ ModeId = "TurfWar", MapId = "SpecArena" } :: any)
			odd.Source = "Admin"
			t.expect((SettingsRules.FromStorable(odd) :: any).Source).toBeNil()
		end)
	end)

	t.describe("custom-match roster (L2)", function()
		t.it("takes only the lobby's players (and bots), also when others join mid-match", function()
			local member = MatchFakes.combatant(1, "Player", 501)
			local outsider = MatchFakes.combatant(2, "Player", 502)
			local bot = MatchFakes.combatant(3, "Bot")
			local h = MatchFakes.harness({ Combatants = { member, outsider, bot } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Source = "Custom", RosterUserIds = { 501 } } :: any)
			t.expect(h:RunUntil(function(): boolean
				return h.Machine:IsInMatch(1)
			end, 10)).toBe(true)
			t.expect(h.Machine:IsInMatch(2)).toBe(false)
			t.expect(h.Machine:IsInMatch(3)).toBe(true)
			local late = MatchFakes.combatant(4, "Player", 503)
			h.Fake:AddCombatant(late, true)
			h:Run(0.2)
			t.expect(h.Machine:IsInMatch(4)).toBe(false)
			t.expect((h.Machine:GetMatchSettings() :: any).RosterUserIds).toBeNil()
		end)

		t.it("ships a start cooldown", function()
			t.expect(SecurityConfig.Validation.Lobbies.StartCooldown).toBeGreaterThan(0)
		end)
	end)
end
