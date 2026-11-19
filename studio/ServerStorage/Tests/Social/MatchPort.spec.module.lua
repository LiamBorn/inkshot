--!strict
-- MatchPort + in-server Launcher (Chat 21): feature detection against skeleton / fake MatchServices,
-- idle detection, StartMatch error containment, MatchEnded wiring. (2026-11-06) + GetScores (real players first).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService.Server.Services
local Launcher = require(Services.MatchmakingService.Launcher)
local MatchPort = require(Services.MatchmakingService.MatchPort)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local SocialFakes = require(script.Parent.Fakes.SocialFakes)

local SETTINGS = { ModeId = "TurfWar", MapId = "SpecArena" }

return function(t: TestKit.Context)
	t.describe("MatchPort", function()
		t.it("treats a skeleton MatchService as unavailable without calling anything", function()
			local skeleton = { Name = "MatchService", Dependencies = {} }
			local port = MatchPort.fromService(skeleton)
			t.expect(port:IsAvailable()).toBe(false)
			t.expect(port:IsIdle()).toBe(false)
			t.expect(port:GetPhase()).toBeNil()
			local ok, reason = port:StartMatch(SETTINGS :: any)
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("MatchServiceUnavailable")
			t.expect(port:OnMatchEnded(function() end)).toBe(false)
		end)

		t.it("is idle only in the Waiting and Lobby phases", function()
			local fake = SocialFakes.matchService()
			local port = MatchPort.fromService(fake)
			for phase, idle in
				{
					Waiting = true,
					Lobby = true,
					Loading = false,
					Intro = false,
					Playing = false,
					FinalPhase = false,
					Ended = false,
					Results = false,
					Resetting = false,
				} :: { [string]: boolean }
			do
				fake.Phase = phase
				t.expect(port:IsIdle()).toBe(idle)
			end
		end)

		t.it("without GetPhase, is busy from its own StartMatch until MatchEnded", function()
			local ended = Signal.new()
			local service = {
				MatchEnded = ended,
				StartMatch = function(_self: any, _settings: any): string
					return "M-7"
				end,
			}
			local port = MatchPort.fromService(service)
			t.expect(port:IsIdle()).toBe(true)
			local ok, matchId = port:StartMatch(SETTINGS :: any)
			t.expect(ok).toBe(true)
			t.expect(matchId).toBe("M-7")
			t.expect(port:GetActiveMatchId()).toBe("M-7")
			t.expect(port:IsIdle()).toBe(false)
			local seen: { any } = {}
			port:OnMatchEnded(function(id: string?)
				table.insert(seen, id)
			end)
			ended:Fire({ MatchId = "M-7" })
			t.expect(seen).toEqual({ "M-7" })
			t.expect(port:IsIdle()).toBe(true)
		end)

		t.it("contains StartMatch errors", function()
			local fake = SocialFakes.matchService()
			fake.FailWith = "no map"
			local port = MatchPort.fromService(fake, SocialFakes.silentLog())
			local ok, reason = port:StartMatch(SETTINGS :: any)
			t.expect(ok).toBe(false)
			t.expect(reason).toContain("no map")
			t.expect(port:GetActiveMatchId()).toBeNil()
		end)

		-- (real players first 2026-11-06) the open-match registry's score: the lowest-scoring match takes searchers first
		t.it("reads the match score: top and total, teams' scores or free-for-all players' splats", function()
			local teams = {
				GetRoster = function(_self: any): any
					return { [1] = { { Id = 1 }, { Id = 2 } }, [2] = { { Id = 3 } } }
				end,
				GetTeamScore = function(_self: any, teamId: number): number
					return if teamId == 1 then 7 else 12
				end,
			}
			local top, total = MatchPort.fromService(teams):GetScores()
			t.expect(top).toBe(12)
			t.expect(total).toBe(19)
			local kills = { [5] = 3, [6] = 9, [7] = 0 }
			local ffa = {
				GetRoster = function(_self: any): any
					return { [0] = { { Id = 5 }, { Id = 6 }, { Id = 7 } } }
				end,
				GetTeamScore = function(_self: any, _teamId: number): number
					return 0
				end,
				GetStat = function(_self: any, id: number, stat: string): number
					assert(stat == "Kills", "reads the Kills stat")
					return kills[id] or 0
				end,
			}
			top, total = MatchPort.fromService(ffa):GetScores()
			t.expect(top).toBe(9)
			t.expect(total).toBe(12)
			local broken = {
				GetRoster = function(_self: any): any
					error("no match")
				end,
				GetTeamScore = function(_self: any, _teamId: number): number
					return 0
				end,
			}
			top, total = MatchPort.fromService(broken, SocialFakes.silentLog()):GetScores()
			t.expect(top).toBeNil()
			t.expect(total).toBeNil()
			top, total = MatchPort.fromService({}):GetScores()
			t.expect(top).toBeNil()
			t.expect(total).toBeNil()
			local empty = {
				GetRoster = function(_self: any): any
					return {}
				end,
				GetTeamScore = function(_self: any, _teamId: number): number
					return 0
				end,
			}
			top, total = MatchPort.fromService(empty):GetScores()
			t.expect(top).toBeNil() -- nobody in a match: cannot tell
		end)

		t.it("passes MatchResults' MatchId to MatchEnded handlers and stops after Destroy", function()
			local fake = SocialFakes.matchService()
			local port = MatchPort.fromService(fake)
			local seen: { any } = {}
			t.expect(port:OnMatchEnded(function(id: string?, results: any)
				table.insert(seen, { id, results.ModeId })
			end)).toBe(true)
			fake:EndMatch("X1")
			t.expect(seen).toEqual({ { "X1", "Fake" } })
			port:Destroy()
			fake:EndMatch("X2")
			t.expect(#seen).toBe(1)
		end)
	end)

	t.describe("in-server launcher", function()
		t.it("launches through MatchService:StartMatch when the server is idle", function()
			local fake = SocialFakes.matchService()
			local launcher = Launcher.inServer(MatchPort.fromService(fake))
			t.expect(launcher.Kind).toBe("InServer")
			t.expect((launcher:CanLaunch())).toBe(true)
			local ok, result = launcher:Launch({
				Kind = "Queue",
				MatchId = "token",
				Settings = SETTINGS :: any,
				UserIds = { 1 },
				Players = {},
			})
			t.expect(ok).toBe(true)
			t.expect((result :: any).MatchId).toBe("FAKE-MATCH-1")
			t.expect((result :: any).Teleporting).toBe(false)
			-- Chat 24B (security L1 / L2): the launcher stamps the match source; a custom match also
			-- carries its players (nobody else on the server is pulled into it).
			local started = fake.Started[1] :: any
			t.expect(started.ModeId).toBe(SETTINGS.ModeId)
			t.expect(started.MapId).toBe(SETTINGS.MapId)
			t.expect(started.Source).toBe("Queue")
			t.expect(started.RosterUserIds).toBeNil()
			t.expect((SETTINGS :: any).Source).toBeNil() -- the caller's table is not modified
			local custom = SocialFakes.matchService()
			Launcher.inServer(MatchPort.fromService(custom)):Launch({
				Kind = "Custom",
				MatchId = "room",
				Settings = SETTINGS :: any,
				UserIds = { 1, 2 },
				Players = {},
			})
			t.expect((custom.Started[1] :: any).Source).toBe("Custom")
			t.expect((custom.Started[1] :: any).RosterUserIds).toEqual({ 1, 2 })
		end)

		t.it("refuses while busy or without MatchService", function()
			local fake = SocialFakes.matchService()
			fake.Phase = "Results"
			local busy = Launcher.inServer(MatchPort.fromService(fake))
			local can, reason = busy:CanLaunch()
			t.expect(can).toBe(false)
			t.expect(reason).toBe("ServerBusy")
			local ok, result, why = busy:Launch({ Kind = "Custom", MatchId = "t", Settings = SETTINGS :: any, UserIds = {}, Players = {} })
			t.expect(ok).toBe(false)
			t.expect(result).toBeNil()
			t.expect(why).toBe("ServerBusy")
			local missing = Launcher.inServer(MatchPort.fromService({}))
			can, reason = missing:CanLaunch()
			t.expect(can).toBe(false)
			t.expect(reason).toBe("MatchServiceUnavailable")
			t.expect(#fake.Started).toBe(0)
		end)
	end)
end
