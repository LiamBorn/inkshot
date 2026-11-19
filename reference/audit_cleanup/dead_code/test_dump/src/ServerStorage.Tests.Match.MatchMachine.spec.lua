--!strict
-- MatchMachine lifecycle with a fake environment and a fake clock (Documentation/MODE_API.md §1–§2).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchConfig = require(ReplicatedStorage.Shared.Config.MatchConfig)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local MatchFakes = require(script.Parent.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant
local validMode = MatchFakes.validMode

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
	return function()
		return h:Phase() == phase
	end
end

local function lastState(h: MatchFakes.Harness): any
	local states = h.Fake:MessagesNamed("MatchStateChanged")
	return states[#states]
end

local function logContains(h: MatchFakes.Harness, fragment: string): boolean
	for _, line in h.Log do
		if string.find(line, fragment, 1, true) then
			return true
		end
	end
	return false
end

return function(t: TestKit.Context)
	t.describe("boot and lobby", function()
		t.it("boots into Waiting, loads the lobby map and replicates the phase", function()
			local h = MatchFakes.harness()
			t.expect(h:Phase()).toBe("Waiting")
			t.expect(h.Fake.ActiveMapId).toBe("LobbyMap")
			t.expect(h.Fake:CallNames()).toEqual({ "LoadMap", "PrepareMap" })
			t.expect(h.Fake.Attributes.MatchPhase).toBe("Waiting")
			t.expect(h.Fake.Attributes.MapId).toBe("LobbyMap")
			t.expect(h.Fake.Attributes.MatchId).toBeNil()
			local state = lastState(h)
			t.expect(state.Phase).toBe("Waiting")
			t.expect(state.MatchId).toBe("")
			t.expect(state.Overtime).toBe(false)
		end)

		t.it("never starts or locks controls on its own while AutoStartMatches is off (the default)", function()
			t.expect(MatchConfig.AutoStartMatches).toBe(false)
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot") } })
			h:Run(0.1)
			t.expect(h:Phase()).toBe("Lobby")
			t.expect(h.Machine:GetPhaseEndsAt()).toBeNil()
			h:Run(900, 0.5)
			t.expect(h.Phases).toEqual({ "Lobby" })
			t.expect(#h.Started).toBe(0)
			for _, phase in h.Phases do
				t.expect(MatchPhases.ControlsLocked(phase)).toBe(false)
			end
		end)

		t.it("goes back to Waiting when the last human leaves (bots do not count)", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot") } })
			h:Run(0.1)
			t.expect(h:Phase()).toBe("Lobby")
			h.Fake:RemoveCombatant(1)
			h:Run(1)
			t.expect(h:Phase()).toBe("Waiting")
		end)

		-- (2026-10-18, Test Arena removed; reference/remove_test_arena) the Studio test runs' lobby map
		t.it("a test lobby map override is swapped in at once while idle, used at every reset, then cleared", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1) } })
			t.expect(h.Machine:GetLobbyMapId()).toBe("LobbyMap")
			h.Machine:SetLobbyMapOverride("TestMap")
			t.expect(h.Machine:GetLobbyMapId()).toBe("TestMap")
			t.expect(h.Fake.ActiveMapId).toBe("TestMap")
			t.expect(h.Fake.Attributes.MapId).toBe("TestMap")
			t.expect(lastState(h).MapId).toBe("TestMap")
			h.Fake:ClearLogs()
			h.Machine:SetLobbyMapOverride("TestMap") -- already there: nothing to load
			t.expect(h.Fake:CountCalls("LoadMap")).toBe(0)
			h.Machine:SetPhaseDurations({ Ended = 0.2, Results = 0.2, Resetting = 0.2 })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "LobbyMap", Duration = 1 })
			t.expect(h:RunUntil(phaseIs(h, "Lobby"), 30)).toBe(true)
			t.expect(h.Fake.ActiveMapId).toBe("TestMap") -- the reset brought the override back
			h.Machine:SetLobbyMapOverride(nil)
			t.expect(h.Machine:GetLobbyMapId()).toBe("LobbyMap")
			t.expect(h.Fake.ActiveMapId).toBe("LobbyMap")
			t.expect(h.Fake.Attributes.MapId).toBe("LobbyMap")
		end)

		t.it("the override waits for the reset in a match, a policy that keeps the map keeps it, bad ids throw", function()
			local maps = { TestMap = { "*" }, LobbyMap = { "*" }, SpecMap = { "*" } }
			local h = MatchFakes.harness({ Combatants = { combatant(1) }, Maps = maps })
			h.Machine:SetPhaseDurations({ Ended = 0.2, Results = 0.2, Resetting = 0.2 })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 1 })
			h.Fake:ClearLogs()
			h.Machine:SetLobbyMapOverride("SpecMap")
			t.expect(h.Fake:CountCalls("LoadMap")).toBe(0) -- the match keeps its map
			t.expect(h.Fake.ActiveMapId).toBe("TestMap")
			t.expect(h:RunUntil(phaseIs(h, "Lobby"), 30)).toBe(true)
			t.expect(h.Fake.ActiveMapId).toBe("SpecMap")
			h.Machine:SetRosterPolicy({ KeepMap = true }) -- the rotation's policy
			h.Fake:ClearLogs()
			h.Machine:SetLobbyMapOverride(nil)
			t.expect(h.Fake:CountCalls("LoadMap")).toBe(0)
			t.expect(h.Fake.ActiveMapId).toBe("SpecMap")
			t.expect(h.Machine:GetLobbyMapId()).toBe("LobbyMap")
			t.expect(function()
				h.Machine:SetLobbyMapOverride("")
			end).toThrow("mapId")
		end)
	end)

	t.describe("DummyMode runs start to finish without MatchService knowing its rules", function()
		t.it("ends early at the score limit and names the winning team", function()
			local c1, c2, c3, c4 = combatant(1), combatant(2), combatant(3, "Bot"), combatant(4, "Bot")
			local h = MatchFakes.harness({ Combatants = { c1, c2, c3, c4 } })
			h:Run(0.1)
			local matchId = h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h:Phase()).toBe("Loading")
			t.expect(h.Machine:GetMatchId()).toBe(matchId)
			t.expect(h.Started[1].Id).toBe(matchId)
			t.expect(h.Fake.ActiveMapId).toBe("TestMap")
			-- Balanced humans first, then bots: 1 -> Alpha, 2 -> Bravo, 3 -> Alpha, 4 -> Bravo.
			t.expect({ c1.TeamId, c2.TeamId, c3.TeamId, c4.TeamId }).toEqual({ 1, 2, 1, 2 })

			h:Run(1.05)
			t.expect(h:Phase()).toBe("Intro")
			t.expect(h.Fake:CountCalls("SpawnNow")).toBe(4)
			h:Run(4.25)
			t.expect(h:Phase()).toBe("Playing")

			h.Fake:Eliminate(2, 1)
			h.Fake:Eliminate(4, 3, { 1 })
			h:Run(0.1)
			t.expect(h:Phase()).toBe("Playing")
			h.Fake:Eliminate(2, 1)
			h:Run(0.1)
			t.expect(h:Phase()).toBe("Ended")
			t.expect(lastState(h).Data.EndReason).toBe("Score limit")

			t.expect(h:RunUntil(phaseIs(h, "Results"), 3)).toBe(true)
			local results = h.Ended[1]
			t.expect(results.MatchId).toBe(matchId)
			t.expect(results.ModeId).toBe("Dummy")
			t.expect(results.MapId).toBe("TestMap")
			t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Score limit" })
			t.expect(results.Teams).toEqual({ { TeamId = 1, Score = 3 }, { TeamId = 2, Score = 0 } })
			local byId: { [number]: any } = {}
			for _, entry in results.Combatants do
				byId[entry.CombatantId] = entry
			end
			t.expect(byId[1].Kills).toBe(2)
			t.expect(byId[1].Assists).toBe(1)
			t.expect(byId[2].Deaths).toBe(2)
			t.expect(byId[3].Kills).toBe(1)
			t.expect(byId[4].Deaths).toBe(1)
			t.expect(h.Fake:MessagesNamed("MatchResults")[1]).toBe(results)
			t.expect(h.Machine:GetLastResults()).toBe(results)

			t.expect(h:RunUntil(phaseIs(h, "Lobby"), 30)).toBe(true)
			t.expect(h.Phases).toEqual({ "Lobby", "Loading", "Intro", "Playing", "Ended", "Results", "Resetting", "Lobby" })
			t.expect(h.Fake.ActiveMapId).toBe("LobbyMap")
			t.expect(h.Machine:GetMatchId()).toBeNil()
			t.expect(h.Machine:GetMatchSettings()).toBeNil()
		end)

		t.it("(2026-10-07, Gameplay Polishing) counts head-hit splats and Dominating streaks into the results rows", function()
			local c1, c2, c3, c4 = combatant(1), combatant(2), combatant(3, "Bot"), combatant(4, "Bot")
			local h = MatchFakes.harness({ Combatants = { c1, c2, c3, c4 } })
			h:Run(0.1)
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			h:Run(1.05)
			h:Run(4.25)
			t.expect(h:Phase()).toBe("Playing")
			local function splat(victimId: number, killerId: number, headshot: boolean?)
				h.Fake.Signals.Eliminated:Fire({
					VictimId = victimId,
					KillerId = killerId,
					AssistIds = {},
					SourceKind = "Weapon",
					Position = Vector3.zero,
					ServerTime = h.Fake.Time,
					Headshot = headshot,
				})
				h:Run(0.1)
			end
			splat(1, 2) -- 2 starts a streak
			splat(2, 1, true) -- a head-hit finish ends 2's streak
			splat(4, 1)
			splat(2, 1) -- 1's third splat in a row: Dominating (and the score limit)
			t.expect(h:Phase()).toBe("Ended")
			t.expect(h:RunUntil(phaseIs(h, "Results"), 3)).toBe(true)
			local byId: { [number]: any } = {}
			for _, entry in h.Ended[1].Combatants do
				byId[entry.CombatantId] = entry
			end
			t.expect(byId[1].Headshots).toBe(1)
			t.expect(byId[1].Dominations).toBe(1)
			t.expect(byId[2].Headshots).toBe(0)
			t.expect(byId[2].Dominations).toBe(0)
			t.expect(byId[3].Headshots).toBe(0)
		end)

		t.it("runs to time: FinalPhase at Duration - FinalPhaseDuration, Ended at Duration, most splats wins", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			local start = h.Fake.Time
			t.expect(h.Fake.Attributes.MatchEndsAt).toBeCloseTo(start + 30)
			t.expect(h.Fake.Attributes.PhaseEndsAt).toBeCloseTo(start + 25)
			h.Fake:Eliminate(1, 2)

			t.expect(h:RunUntil(phaseIs(h, "FinalPhase"), 40)).toBe(true)
			t.expect(h.Fake.Time - start).toBeCloseTo(25, 0.051)
			t.expect(h.Fake.Attributes.PhaseEndsAt).toBeCloseTo(start + 30)
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 10)).toBe(true)
			t.expect(h.Fake.Time - start).toBeCloseTo(30, 0.051)
			t.expect(lastState(h).Data.EndReason).toBe("Time")

			t.expect(h:RunUntil(phaseIs(h, "Results"), 5)).toBe(true)
			local results = h.Ended[1]
			t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 2, Reason = "Most splats" })
			t.expect(results.DurationPlayed).toBeCloseTo(30, 0.051)
		end)

		t.it("calls an exact tie at time a draw", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 6 })
			t.expect(h:RunUntil(phaseIs(h, "Results"), 20)).toBe(true)
			t.expect(h.Ended[1].Winner).toEqual({ Kind = "Draw", Reason = "Tie" })
		end)

		t.it("honours a Duration override and clamps the final phase to it", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1) } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 3 })
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			local start = h.Fake.Time
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 10)).toBe(true)
			t.expect(h.Fake.Time - start).toBeCloseTo(3, 0.051)
			t.expect(table.find(h.Phases, "FinalPhase")).never.toBeNil()
		end)
	end)

	t.describe("the mode decides", function()
		t.it("uses the mode's winner even when it contradicts the scores (lowest score wins)", function()
			local lowestWins = validMode({
				Id = "LowestWins",
				Duration = 5,
				FinalPhaseDuration = 1,
				OnMatchStarted = function(ctx: any)
					ctx:SetTeamScore(1, 5)
					ctx:SetTeamScore(2, 1)
				end,
				DetermineWinner = function(ctx: any): any
					local a, b = ctx:GetTeamScore(1), ctx:GetTeamScore(2)
					if a == b then
						return { Kind = "Draw", Reason = "Even" }
					end
					return { Kind = "Team", TeamId = if a < b then 1 else 2, Reason = "Fewest points" }
				end,
			})
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) }, Modes = { lowestWins } })
			h.Machine:StartMatch({ ModeId = "LowestWins", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Results"), 20)).toBe(true)
			t.expect(h.Ended[1].Winner).toEqual({ Kind = "Team", TeamId = 2, Reason = "Fewest points" })
		end)

		t.it("lets a free-for-all mode name a combatant winner", function()
			local ffa = validMode({
				Id = "LastInkling",
				TeamType = "FreeForAll",
				TeamCount = 0,
				Duration = 4,
				FinalPhaseDuration = 1,
				DetermineWinner = function(_ctx: any): any
					return { Kind = "Combatant", CombatantId = 2, Reason = "Most splats" }
				end,
			})
			local c1, c2 = combatant(1), combatant(2)
			local h = MatchFakes.harness({ Combatants = { c1, c2 }, Modes = { ffa } })
			h.Machine:StartMatch({ ModeId = "LastInkling", MapId = "TestMap" })
			t.expect({ c1.TeamId, c2.TeamId }).toEqual({ 0, 0 })
			t.expect(c1.PaintOwnerId).never.toBe(c2.PaintOwnerId)
			t.expect(h:RunUntil(phaseIs(h, "Results"), 20)).toBe(true)
			t.expect(h.Ended[1].Winner).toEqual({ Kind = "Combatant", CombatantId = 2, Reason = "Most splats" })
			t.expect(h.Ended[1].Teams).toEqual({})
		end)
	end)

	t.describe("overtime", function()
		local function overtimeMode(): any
			return validMode({
				Id = "Overtime",
				Duration = 5,
				FinalPhaseDuration = 2,
				AllowOvertime = true,
				CreateState = function(_ctx: any): any
					return { Resolve = false, Asked = 0 }
				end,
				ShouldEnterOvertime = function(ctx: any): boolean
					ctx.State.Asked += 1
					return true
				end,
				CheckEndCondition = function(ctx: any): string?
					return if ctx.State.Resolve then "Sudden death" else nil
				end,
				DetermineWinner = function(_ctx: any): any
					return { Kind = "Team", TeamId = 1, Reason = "Sudden death" }
				end,
			})
		end

		t.it("keeps Playing with IsOvertime until CheckEndCondition returns a reason", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) }, Modes = { overtimeMode() } })
			h.Machine:StartMatch({ ModeId = "Overtime", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "FinalPhase"), 10)).toBe(true)
			t.expect(h:RunUntil(function()
				return h.Machine:IsOvertime()
			end, 5)).toBe(true)
			t.expect(h:Phase()).toBe("Playing")
			local ctx: any = h.Machine:GetContext()
			t.expect(ctx:IsOvertime()).toBe(true)
			t.expect(ctx:GetTimeRemaining()).toBe(0)
			t.expect(lastState(h).Overtime).toBe(true)
			t.expect(table.find(h.Fake:Callouts(), "Overtime")).never.toBeNil()

			h:Run(20)
			t.expect(h:Phase()).toBe("Playing")
			ctx.State.Resolve = true
			h:Run(0.1)
			t.expect(h:Phase()).toBe("Ended")
			t.expect(lastState(h).Data.EndReason).toBe("Sudden death")
			t.expect(ctx.State.Asked).toBe(1)
			t.expect(h.Phases).toEqual({ "Loading", "Intro", "Playing", "FinalPhase", "Playing", "Ended" })
			t.expect(h:RunUntil(phaseIs(h, "Results"), 5)).toBe(true)
			t.expect(h.Ended[1].Winner.Reason).toBe("Sudden death")
		end)

		t.it("caps overtime at MatchConfig.Overtime.MaxDuration", function()
			local h = MatchFakes.harness({
				Combatants = { combatant(1) },
				Modes = { overtimeMode() },
				Configure = function(config: any)
					config.Overtime.MaxDuration = 3
				end,
			})
			h.Machine:StartMatch({ ModeId = "Overtime", MapId = "TestMap" })
			t.expect(h:RunUntil(function()
				return h.Machine:IsOvertime()
			end, 15)).toBe(true)
			local overtimeStart = h.Fake.Time
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 10)).toBe(true)
			t.expect(h.Fake.Time - overtimeStart).toBeCloseTo(3, 0.051)
			t.expect(lastState(h).Data.EndReason).toBe("Overtime limit")
			t.expect(table.find(h.Fake:Callouts(), "TimesUp")).never.toBeNil()
		end)

		t.it("SetPhaseDurations { Overtime } replaces the cap (Chat 39: the rotation's 60 s sudden death)", function()
			local h = MatchFakes.harness({
				Combatants = { combatant(1) },
				Modes = { overtimeMode() },
				Configure = function(config: any)
					config.Overtime.MaxDuration = 30
				end,
			})
			t.expect(function()
				h.Machine:SetPhaseDurations({ Overtime = -1 })
			end).toThrow("finite number")
			h.Machine:SetPhaseDurations({ Overtime = 2 })
			h.Machine:StartMatch({ ModeId = "Overtime", MapId = "TestMap" })
			t.expect(h:RunUntil(function()
				return h.Machine:IsOvertime()
			end, 15)).toBe(true)
			local overtimeStart = h.Fake.Time
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 10)).toBe(true)
			t.expect(h.Fake.Time - overtimeStart).toBeCloseTo(2, 0.051)
			t.expect(lastState(h).Data.EndReason).toBe("Overtime limit")
		end)

		t.it("never asks ShouldEnterOvertime when AllowOvertime is false", function()
			local strict = validMode({
				Id = "NoOvertime",
				Duration = 3,
				FinalPhaseDuration = 1,
				AllowOvertime = false,
				ShouldEnterOvertime = function(_ctx: any): boolean
					error("ShouldEnterOvertime must not be called")
				end,
			})
			local h = MatchFakes.harness({ Combatants = { combatant(1) }, Modes = { strict } })
			h.Machine:StartMatch({ ModeId = "NoOvertime", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Results"), 15)).toBe(true)
			t.expect(lastState(h).Data.EndReason).toBe("Time")
			t.expect(h.Ended[1].Winner.Reason).toBe("Test")
		end)
	end)

	t.describe("early end", function()
		t.it("ends on the next step after ctx:RequestEnd", function()
			local mercy = validMode({
				Id = "Mercy",
				Update = function(ctx: any, _dt: number)
					if ctx:GetElapsed() >= 2 then
						ctx:RequestEnd("Mercy rule")
					end
				end,
			})
			local h = MatchFakes.harness({ Combatants = { combatant(1) }, Modes = { mercy } })
			h.Machine:StartMatch({ ModeId = "Mercy", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			local start = h.Fake.Time
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 10)).toBe(true)
			t.expect(h.Fake.Time - start).toBeCloseTo(2, 0.11)
			local state = lastState(h)
			t.expect(state.Data.EndReason).toBe("Mercy rule")
			t.expect(state.Data.DurationPlayed).toBeCloseTo(2, 0.11)
			local callouts = h.Fake:Callouts()
			t.expect(callouts[#callouts]).toBe("Finish")
		end)

		t.it("EndMatch ends a running match (even in Intro) and is a no-op otherwise", function()
			local decided = 0
			local spy = validMode({
				Id = "Spy",
				DetermineWinner = function(_ctx: any): any
					decided += 1
					return { Kind = "Draw", Reason = "Host ended" }
				end,
			})
			local h = MatchFakes.harness({ Combatants = { combatant(1) }, Modes = { spy } })
			t.expect(h.Machine:EndMatch("nothing to end")).toBe(false)
			t.expect(function()
				h.Machine:EndMatch("")
			end).toThrow("reason must be a non-empty string")
			h.Machine:StartMatch({ ModeId = "Spy", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Intro"), 5)).toBe(true)
			t.expect(h.Machine:EndMatch("Host ended")).toBe(true)
			t.expect(h:Phase()).toBe("Ended")
			t.expect(h.Machine:EndMatch("again")).toBe(false)
			t.expect(h:RunUntil(phaseIs(h, "Results"), 5)).toBe(true)
			t.expect(decided).toBe(1)
			t.expect(h.Ended[1].DurationPlayed).toBe(0)
		end)
	end)

	t.describe("errors in mode callbacks end the match safely", function()
		local function expectErrorEnd(h: MatchFakes.Harness, fragment: string)
			t.expect(h:RunUntil(phaseIs(h, "Results"), 60)).toBe(true)
			t.expect(lastState(h).Data.EndReason).toBe("Error")
			local results = h.Ended[1]
			t.expect(results.Winner).toEqual({ Kind = "Draw", Reason = "Error" })
			t.expect(logContains(h, fragment)).toBe(true)
			t.expect(h:RunUntil(phaseIs(h, "Lobby"), 30)).toBe(true)
		end

		t.it("CreateState error: no further callbacks, default results", function()
			local started = 0
			local broken = validMode({
				Id = "BrokenState",
				CreateState = function(_ctx: any): any
					error("state exploded")
				end,
				OnMatchStarted = function(_ctx: any)
					started += 1
				end,
			})
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) }, Modes = { broken } })
			h.Machine:StartMatch({ ModeId = "BrokenState", MapId = "TestMap" })
			h:Run(0.1)
			t.expect(h:Phase()).toBe("Ended")
			expectErrorEnd(h, "state exploded")
			t.expect(started).toBe(0)
			t.expect(#h.Ended[1].Combatants).toBe(2)
		end)

		t.it("Update error: DetermineWinner and BuildResults are never called", function()
			local calls = 0
			local broken = validMode({
				Id = "BrokenUpdate",
				Update = function(ctx: any, _dt: number)
					if ctx:GetElapsed() > 1 then
						error("update exploded")
					end
				end,
				DetermineWinner = function(_ctx: any): any
					calls += 1
					return { Kind = "Draw", Reason = "Unreachable" }
				end,
				BuildResults = function(_ctx: any, _winner: any): any
					calls += 1
					return {}
				end,
			})
			local h = MatchFakes.harness({ Combatants = { combatant(1) }, Modes = { broken } })
			h.Machine:StartMatch({ ModeId = "BrokenUpdate", MapId = "TestMap" })
			expectErrorEnd(h, "update exploded")
			t.expect(calls).toBe(0)
		end)

		t.it("a yielding callback counts as an error", function()
			local sleepy = validMode({
				Id = "Sleepy",
				OnMatchStarted = function(_ctx: any)
					task.wait(0.05)
				end,
			})
			local h = MatchFakes.harness({ Combatants = { combatant(1) }, Modes = { sleepy } })
			h.Machine:StartMatch({ ModeId = "Sleepy", MapId = "TestMap" })
			expectErrorEnd(h, "callback yielded")
		end)

		t.it("an error in an event callback (OnPlayerKilled) ends the match", function()
			local broken = validMode({
				Id = "BrokenKill",
				OnPlayerKilled = function(_ctx: any, _event: any)
					error("kill exploded")
				end,
			})
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) }, Modes = { broken } })
			h.Machine:StartMatch({ ModeId = "BrokenKill", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			h.Fake:Eliminate(2, 1)
			expectErrorEnd(h, "kill exploded")
		end)

		t.it("CheckEndCondition returning a non-string fails the mode", function()
			local broken = validMode({
				Id = "BadReason",
				CheckEndCondition = function(_ctx: any): any
					return 42
				end,
			})
			local h = MatchFakes.harness({ Combatants = { combatant(1) }, Modes = { broken } })
			h.Machine:StartMatch({ ModeId = "BadReason", MapId = "TestMap" })
			expectErrorEnd(h, "CheckEndCondition returned number")
		end)

		t.it("DetermineWinner errors or returns an invalid winner -> Draw with Reason Error", function()
			for _, determine in {
				function(_ctx: any): any
					error("judge exploded")
				end,
				function(_ctx: any): any
					return { Kind = "Team", TeamId = 9, Reason = "Nope" }
				end,
				function(_ctx: any): any
					return "team 1"
				end,
			} do
				local built = 0
				local broken = validMode({
					Id = "BadJudge",
					Duration = 2,
					FinalPhaseDuration = 1,
					DetermineWinner = determine,
					BuildResults = function(_ctx: any, _winner: any): any
						built += 1
						return {}
					end,
				})
				local h = MatchFakes.harness({ Combatants = { combatant(1) }, Modes = { broken } })
				h.Machine:StartMatch({ ModeId = "BadJudge", MapId = "TestMap" })
				t.expect(h:RunUntil(phaseIs(h, "Results"), 20)).toBe(true)
				t.expect(h.Ended[1].Winner).toEqual({ Kind = "Draw", Reason = "Error" })
				t.expect(built).toBe(0)
				t.expect(lastState(h).Data.EndReason).toBe("Time")
			end
		end)

		t.it("invalid BuildResults output falls back to MatchService's default results", function()
			local broken = validMode({
				Id = "BadResults",
				Duration = 2,
				FinalPhaseDuration = 1,
				BuildResults = function(_ctx: any, _winner: any): any
					return { Teams = "none", Combatants = {} }
				end,
			})
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) }, Modes = { broken } })
			h.Machine:StartMatch({ ModeId = "BadResults", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Results"), 20)).toBe(true)
			local results = h.Ended[1]
			t.expect(results.Winner).toEqual({ Kind = "Draw", Reason = "Error" })
			t.expect(results.Teams).toEqual({ { TeamId = 1, Score = 0 }, { TeamId = 2, Score = 0 } })
			t.expect(#results.Combatants).toBe(2)
			t.expect(logContains(h, "MatchResults.Teams must be an array")).toBe(true)
		end)
	end)

	t.describe("StartMatch", function()
		t.it("rejects unknown modes and maps, unsupported maps, bad settings and running matches", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1) } })
			t.expect(function()
				h.Machine:StartMatch({ ModeId = "Nope", MapId = "TestMap" })
			end).toThrow('unknown mode "Nope"')
			t.expect(function()
				h.Machine:StartMatch({ ModeId = "Dummy", MapId = "Nowhere" })
			end).toThrow('unknown map "Nowhere"')
			t.expect(function()
				h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TurfOnlyMap" })
			end).toThrow('map "TurfOnlyMap" does not support mode "Dummy"')
			t.expect(function()
				h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = -1 })
			end).toThrow("Duration must be a number")
			t.expect(h:Phase()).toBe("Waiting")
			t.expect(h.Machine:GetMatchId()).toBeNil()

			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(function()
				h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			end).toThrow("a match is already running (phase Loading)")
		end)

		t.it("refuses to start from inside a phase transition", function()
			local problem: string? = nil
			local h: MatchFakes.Harness
			h = MatchFakes.harness({
				Combatants = { combatant(1) },
				OnPhaseChanged = function(newPhase: string)
					if newPhase == "Lobby" then
						local ok, err = pcall(function()
							h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
						end)
						problem = if ok then nil else tostring(err)
					end
				end,
			})
			h:Run(0.1)
			t.expect(h:Phase()).toBe("Lobby")
			t.expect(problem).toContain("cannot start a match from inside a phase transition")
		end)

		t.it("rotates team palettes per match", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1) } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 2 })
			-- A human is present, so the match returns to the Lobby.
			t.expect(h:RunUntil(phaseIs(h, "Lobby"), 40)).toBe(true)
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 2 })
			local configured = h.Fake:CallsNamed("ConfigureTeams")
			t.expect(configured[1][3]).toBe("TangerineCobalt")
			t.expect(configured[2][3]).toBe("BubblegumMint")
		end)
	end)

	t.describe("auto loop (AutoStartMatches on)", function()
		t.it("counts down in the lobby and starts the next playable rotation entry, then loops", function()
			local h = MatchFakes.harness({
				Combatants = { combatant(1), combatant(2) },
				Configure = function(config: any)
					config.AutoStartMatches = true
					config.PhaseDurations.Lobby = 5
					config.AutoRotation = {
						{ ModeId = "TurfWar", MapId = "TestMap" }, -- not registered: skipped
						{ ModeId = "Dummy", MapId = "TestMap" },
					}
				end,
			})
			h:Run(0.1)
			t.expect(h:Phase()).toBe("Lobby")
			t.expect(h.Machine:GetPhaseEndsAt()).toBeCloseTo(h.Fake.Time - 0.05 + 5, 0.06)
			t.expect(h:RunUntil(phaseIs(h, "Loading"), 6)).toBe(true)
			t.expect(h.Started[1].Settings.ModeId).toBe("Dummy")
			h.Machine:EndMatch("Test")
			t.expect(h:RunUntil(phaseIs(h, "Lobby"), 40)).toBe(true)
			t.expect(h.Machine:GetPhaseEndsAt()).never.toBeNil()
			t.expect(h:RunUntil(phaseIs(h, "Loading"), 6)).toBe(true)
			t.expect(#h.Started).toBe(2)
		end)

		t.it("uses the fallback entry only when nothing in the rotation is playable, and waits for humans", function()
			local h = MatchFakes.harness({
				Configure = function(config: any)
					config.AutoStartMatches = true
					config.PhaseDurations.Lobby = 1
					config.AutoRotation = { { ModeId = "TurfWar", MapId = "TestMap" } }
					config.AutoRotationFallback = { ModeId = "Dummy", MapId = "TestMap" }
				end,
			})
			h:Run(10)
			t.expect(h:Phase()).toBe("Waiting")
			h.Fake:AddCombatant(combatant(1), true)
			t.expect(h:RunUntil(phaseIs(h, "Loading"), 3)).toBe(true)
			t.expect(h.Started[1].Settings.ModeId).toBe("Dummy")
		end)

		t.it("keeps counting down (and warns once) when nothing is playable", function()
			local h = MatchFakes.harness({
				Combatants = { combatant(1) },
				Configure = function(config: any)
					config.AutoStartMatches = true
					config.PhaseDurations.Lobby = 1
					config.AutoRotation = { { ModeId = "TurfWar", MapId = "TestMap" } }
					config.AutoRotationFallback = nil
				end,
			})
			h:Run(5)
			t.expect(h:Phase()).toBe("Lobby")
			t.expect(#h.Started).toBe(0)
			local warnings = 0
			for _, line in h.Log do
				if string.find(line, "no playable mode/map", 1, true) then
					warnings += 1
				end
			end
			t.expect(warnings).toBe(1)
		end)
	end)
end
