--!strict
-- Audit/Server (2026-11-13, round 5: server_match#14): a match running when its server closes, a rule option whose default
-- keeps today's behaviour (MatchConfig.SettleAtShutdown = false: MatchService:Stop drops it with no results and no
-- MatchEnded). On: ShutdownChain runs every unit's SettleForShutdown first, before any Stop; MatchService's ends a live
-- match at once and goes straight to Results (MatchMachine:SettleNow), so MatchEnded fires while the players still on the
-- server are loaded. MatchMachine on the Match harness (MatchFakes); ShutdownChain on fake units.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local MatchFakes = require(script.Parent.Parent.Parent.Match.Support.MatchFakes)
local ShutdownChain = require(ServerScriptService.Server.ShutdownChain)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
	return function(): boolean
		return h:Phase() == phase
	end
end

-- A Dummy match in Playing: 2 splatted 1.
local function liveMatch(): MatchFakes.Harness
	local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2), combatant(3), combatant(4, "Bot") } })
	h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", ScoreLimit = 10, Duration = 60 })
	assert(h:RunUntil(phaseIs(h, "Playing"), 10), "the match did not start")
	h.Fake:Eliminate(1, 2) -- (victim, killer): 2 splats 1
	return h
end

local function quiet(): (ShutdownChain.Logger, { string })
	local lines: { string } = {}
	return function(_level: "Info" | "Warn", message: string)
		table.insert(lines, message)
	end, lines
end

-- A fake unit: its Stop (and SettleForShutdown, when `settle` is given) write to `calls`.
local function unit(calls: { string }, name: string, settle: (() -> string)?): any
	local made: any = { Name = name }
	made.Stop = function()
		table.insert(calls, "Stop " .. name)
	end
	if settle ~= nil then
		made.SettleForShutdown = function(): string
			table.insert(calls, "Settle " .. name)
			return settle()
		end
	end
	return made
end

return function(t: TestKit.Context)
	t.describe("a match at a server close (server_match#14)", function()
		t.it("is off today; the settle budget fits inside BeforeSave", function()
			t.expect(MatchConfig.SettleAtShutdown).toBe(false)
			local config = ShutdownChain.Config :: any
			t.expect(config.SettleBudget <= config.BeforeSave).toBe(true)
		end)

		t.it("SettleNow: a live match ends now and goes straight to Results; MatchEnded fires once, with its rows", function()
			local h = liveMatch()
			t.expect(#h.Ended).toBe(0)
			t.expect(h.Machine:SettleNow("Server closing")).toBe("Settled")
			t.expect(h:Phase()).toBe("Results")
			t.expect(#h.Ended).toBe(1)
			local rows: { [number]: any } = {}
			for _, row in h.Ended[1].Combatants do
				rows[row.CombatantId] = row
			end
			t.expect(rows[2].Kills).toBe(1)
			t.expect(rows[1]).never.toBeNil()
			t.expect(rows[4]).never.toBeNil()
			-- once: a second settle finds the match judged
			t.expect(h.Machine:SettleNow("Server closing")).toBe("AlreadyJudged")
			t.expect(#h.Ended).toBe(1)
		end)

		t.it("SettleNow: an idle server has nothing to settle; a round that never started is not paid", function()
			local idle = MatchFakes.harness({ Combatants = { combatant(1) } })
			t.expect(idle.Machine:SettleNow("Server closing")).toBe("Idle")
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", ScoreLimit = 10, Duration = 60 })
			t.expect(h:Phase()).toBe("Loading")
			t.expect(h.Machine:SettleNow("Server closing")).toBe("NotStarted")
			t.expect(#h.Ended).toBe(0)
		end)

		t.it("SettleNow: a match already Ended (its end show running) goes straight on to Results", function()
			local h = liveMatch()
			t.expect(h.Machine:EndMatch("Score")).toBe(true)
			t.expect(h:Phase()).toBe("Ended")
			t.expect(h.Machine:SettleNow("Server closing")).toBe("Settled")
			t.expect(#h.Ended).toBe(1)
		end)

		t.it("ShutdownChain: every SettleForShutdown first, before any Stop (SaveFloor); Sequential runs none", function()
			local calls: { string } = {}
			local function settled(): string
				return "Settled"
			end
			local report = {
				Context = "Spec",
				Units = { unit(calls, "Base"), unit(calls, "DataService"), unit(calls, "Match", settled), unit(calls, "Rewards") },
			}
			local logger = quiet()
			local result = ShutdownChain.run(report, { Logger = logger })
			t.expect(calls).toEqual({ "Settle Match", "Stop Rewards", "Stop Match", "Stop DataService", "Stop Base" })
			t.expect(result.Settled).toEqual({ "Match: Settled" })
			table.clear(calls)
			local sequential = ShutdownChain.run(report, { Style = "Sequential", Logger = logger })
			t.expect(calls).toEqual({ "Stop Rewards", "Stop Match", "Stop DataService", "Stop Base" })
			t.expect(sequential.Settled).toEqual({})
		end)

		t.it("ShutdownChain: a settle that fails is logged, one that hangs is left after SettleBudget; the Stops run", function()
			local calls: { string } = {}
			local report = {
				Context = "Spec",
				Units = {
					unit(calls, "DataService"),
					unit(calls, "Hangs", function(): string
						coroutine.yield() -- never resumed
						return "never"
					end),
					unit(calls, "Fails", function(): string
						error("settle failed")
					end),
				},
			}
			local logger, lines = quiet()
			local result = ShutdownChain.run(report, { Logger = logger, SettleBudget = 0.2, Poll = 0.02 })
			t.expect(calls).toEqual({ "Settle Fails", "Settle Hangs", "Stop Fails", "Stop Hangs", "Stop DataService" })
			t.expect(result.Settled).toEqual({})
			local failed, hung = false, false
			for _, line in lines do
				failed = failed or string.find(line, "Fails:SettleForShutdown() failed", 1, true) ~= nil
				hung = hung or string.find(line, "Hangs:SettleForShutdown() is still running", 1, true) ~= nil
			end
			t.expect(failed).toBe(true)
			t.expect(hung).toBe(true)
			t.expect(result.Waited < 1).toBe(true)
		end)
	end)
end
