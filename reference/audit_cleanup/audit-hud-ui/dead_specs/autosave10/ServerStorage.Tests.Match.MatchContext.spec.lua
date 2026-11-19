--!strict
-- MatchContext surface, stats, scores, participants, weapons, respawns, callouts and replication
-- (Documentation/MODE_API.md §2–§3), driven through MatchMachine with a fake environment.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchFakes = require(script.Parent.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant
local validMode = MatchFakes.validMode
local STAT = Keys.CombatantAttributes

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
	return function()
		return h:Phase() == phase
	end
end

-- A harness in the Playing phase of `modeId` with the given combatants.
local function playing(modeId: string, combatants: { any }, modes: { any }?, settings: { [string]: any }?): MatchFakes.Harness
	local h = MatchFakes.harness({ Combatants = combatants, Modes = modes })
	local request: { [string]: any } = { ModeId = modeId, MapId = "TestMap" }
	local extra: { [string]: any } = settings or {}
	for key, value in extra do
		request[key] = value
	end
	h.Machine:StartMatch(request :: any)
	assert(h:RunUntil(phaseIs(h, "Playing"), 10), "match never reached Playing")
	return h
end

return function(t: TestKit.Context)
	t.describe("MatchContext", function()
		t.it("exposes match identity, frozen settings, time and participants", function()
			local h = playing("Dummy", { combatant(1), combatant(2), combatant(3, "Bot") })
			local ctx: any = h.Machine:GetContext()
			t.expect(ctx.MatchId).toBe(h.Machine:GetMatchId())
			t.expect(ctx.ModeId).toBe("Dummy")
			t.expect(ctx.MapId).toBe("TestMap")
			t.expect(ctx.Settings.ScoreLimit).toBe(3)
			t.expect(table.isfrozen(ctx.Settings)).toBe(true)
			t.expect(ctx:GetPhase()).toBe("Playing")
			t.expect(ctx:IsOvertime()).toBe(false)
			h:Run(2)
			t.expect(ctx:GetElapsed()).toBeCloseTo(2, 0.06)
			t.expect(ctx:GetTimeRemaining()).toBeCloseTo(28, 0.06)

			local list = ctx:GetCombatants()
			t.expect(#list).toBe(3)
			table.clear(list) -- a copy: the roster is untouched
			t.expect(#ctx:GetCombatants()).toBe(3)
			t.expect(ctx:GetCombatant(2).Id).toBe(2)
			t.expect(ctx:GetCombatant(99)).toBeNil()
			local alpha = {}
			for _, member in ctx:GetTeamCombatants(1) do
				table.insert(alpha, member.Id)
			end
			t.expect(alpha).toEqual({ 1, 3 })
		end)

		t.it("validates arguments at the boundary", function()
			local h = playing("Dummy", { combatant(1), combatant(2) })
			local ctx: any = h.Machine:GetContext()
			t.expect(function()
				ctx:GetCombatant("1")
			end).toThrow("MatchContext:GetCombatant: id must be an integer")
			t.expect(function()
				ctx:SetTeamScore(-1, 5)
			end).toThrow("teamId must be an integer 0..255")
			t.expect(function()
				ctx:AddTeamScore(1, 0 / 0)
			end).toThrow("score must be a finite number")
			t.expect(function()
				ctx:SetTeamScore(1, 1e12)
			end).toThrow("score must be a finite number within")
			t.expect(function()
				ctx:SetCombatantScore(99, 1)
			end).toThrow("combatant 99 is not part of this match")
			t.expect(function()
				ctx:GetStat(1, "Headshots")
			end).toThrow("stat must be Kills, Deaths, Assists or TurfPoints")
			t.expect(function()
				ctx:RequestEnd("")
			end).toThrow("reason must be a non-empty string")
			t.expect(function()
				ctx:Announce("", nil)
			end).toThrow("kind must be a non-empty string")
			t.expect(function()
				ctx:SetCombatantWeapon(1, "")
			end).toThrow("weaponId must be a non-empty string")
			t.expect(function()
				ctx:SetRespawnEnabled("yes")
			end).toThrow("enabled must be a boolean")
		end)

		t.it("reads and writes team and combatant scores and broadcasts them (coalesced)", function()
			local h = playing("Dummy", { combatant(1), combatant(2) })
			local ctx: any = h.Machine:GetContext()
			h.Fake:ClearLogs()
			ctx:SetTeamScore(1, 4)
			ctx:AddTeamScore(1, 2)
			ctx:AddCombatantScore(2, 3)
			t.expect(ctx:GetTeamScore(1)).toBe(6)
			t.expect(ctx:GetTeamScore(2)).toBe(0)
			t.expect(ctx:GetCombatantScore(2)).toBe(3)
			h:Run(0.2)
			local updates = h.Fake:MessagesNamed("MatchScoreUpdated")
			t.expect(#updates).toBe(1)
			local update = updates[1]
			t.expect(update.MatchId).toBe(ctx.MatchId)
			t.expect(update.Hidden).toBe(false)
			t.expect(update.Teams).toEqual({ { Id = 1, Score = 6 }, { Id = 2, Score = 0 } })
			t.expect(update.Combatants).toEqual({ { Id = 1, Score = 0 }, { Id = 2, Score = 3 } })
		end)

		t.it("hides scores during the match for HideScoreDuringMatch modes and reveals them at Results", function()
			local secret = validMode({
				Id = "Secret",
				Duration = 3,
				FinalPhaseDuration = 1,
				HideScoreDuringMatch = true,
				OnMatchStarted = function(ctx: any)
					ctx:SetTeamScore(1, 7)
				end,
			})
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) }, Modes = { secret } })
			h.Machine:StartMatch({ ModeId = "Secret", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 15)).toBe(true)
			for _, update in h.Fake:MessagesNamed("MatchScoreUpdated") do
				t.expect(update.Hidden).toBe(true)
				t.expect(update.Teams).toEqual({})
				t.expect(update.Combatants).toEqual({})
			end
			t.expect(h:RunUntil(phaseIs(h, "Results"), 5)).toBe(true)
			local updates = h.Fake:MessagesNamed("MatchScoreUpdated")
			local final = updates[#updates]
			t.expect(final.Hidden).toBe(false)
			t.expect(final.Teams).toEqual({ { Id = 1, Score = 7 }, { Id = 2, Score = 0 } })
		end)

		t.it("freezes scores at the end, except while the mode decides the winner", function()
			local held: any = nil
			local judge = validMode({
				Id = "Judge",
				Duration = 2,
				FinalPhaseDuration = 1,
				OnMatchStarted = function(ctx: any)
					held = ctx
					ctx:SetTeamScore(1, 1)
				end,
				DetermineWinner = function(ctx: any): any
					ctx:SetTeamScore(2, 9) -- final tally computed at judging time: allowed
					return { Kind = "Team", TeamId = 2, Reason = "Judged" }
				end,
				BuildResults = function(ctx: any, winner: any): any
					return {
						Winner = winner,
						Teams = { { TeamId = 1, Score = ctx:GetTeamScore(1) }, { TeamId = 2, Score = ctx:GetTeamScore(2) } },
						Combatants = {},
					}
				end,
			})
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) }, Modes = { judge } })
			h.Machine:StartMatch({ ModeId = "Judge", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 15)).toBe(true)
			held:AddTeamScore(1, 100) -- after time's up: ignored
			t.expect(held:GetTeamScore(1)).toBe(1)
			t.expect(h:RunUntil(phaseIs(h, "Results"), 5)).toBe(true)
			t.expect(h.Ended[1].Teams).toEqual({ { TeamId = 1, Score = 1 }, { TeamId = 2, Score = 9 } })
			-- MatchService keeps the identity fields authoritative even when the mode leaves them out.
			t.expect(h.Ended[1].MatchId).never.toBeNil()
			t.expect(h.Ended[1].ModeId).toBe("Judge")
			t.expect(h:RunUntil(phaseIs(h, "Lobby"), 30)).toBe(true)
			held:SetTeamScore(1, 50) -- the match is over: ignored with a warning
			t.expect(held:GetTeamScore(1)).toBe(1)
		end)

		t.it("returns turf coverage copies and freezes coverage when time is up", function()
			local h = playing("Dummy", { combatant(1), combatant(2) }, nil, { Duration = 3 })
			local ctx: any = h.Machine:GetContext()
			h.Fake.CoverageValue = { TotalScoreableCells = 100, ByOwner = { [1] = 30, [2] = 20 } }
			local coverage = ctx:GetTurfCoverage()
			t.expect(coverage.ByOwner[1]).toBe(30)
			coverage.ByOwner[1] = 99
			t.expect(ctx:GetTurfCoverage().ByOwner[1]).toBe(30)
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 10)).toBe(true)
			h.Fake.CoverageValue = { TotalScoreableCells = 100, ByOwner = { [1] = 0, [2] = 100 } }
			t.expect(ctx:GetTurfCoverage().ByOwner[1]).toBe(30)
		end)

		t.it("announces through Notify", function()
			local h = playing("Dummy", { combatant(1) })
			local ctx: any = h.Machine:GetContext()
			h.Fake:ClearLogs()
			ctx:Announce("Banner", { Text = "Flag taken!", TeamId = 1 })
			local notes = h.Fake:MessagesNamed("Notify")
			t.expect(#notes).toBe(1)
			t.expect(notes[1].Kind).toBe("Banner")
			t.expect(notes[1].Text).toBe("Flag taken!")
			t.expect(notes[1].Data.TeamId).toBe(1)
		end)
	end)

	t.describe("stats", function()
		t.it("tracks kills, deaths and assists and replicates them on the combatant records", function()
			local c1, c2, c3 = combatant(1), combatant(2), combatant(3, "Bot")
			local h = playing("Dummy", { c1, c2, c3 })
			-- Assists ignore the killer, the victim, duplicates and outsiders.
			h.Fake:Eliminate(2, 1, { 3, 1, 3, 2, 99 })
			h.Fake:Eliminate(1, nil) -- environment splat: a death, no kill
			t.expect(h.Machine:GetStat(1, "Kills")).toBe(1)
			t.expect(h.Machine:GetStat(1, "Deaths")).toBe(1)
			t.expect(h.Machine:GetStat(2, "Deaths")).toBe(1)
			t.expect(h.Machine:GetStat(3, "Assists")).toBe(1)
			t.expect(h.Machine:GetStat(99, "Kills")).toBe(0)
			t.expect(c1.Record:GetAttribute(STAT.Kills)).toBe(1)
			t.expect(c1.Record:GetAttribute(STAT.Deaths)).toBe(1)
			t.expect(c2.Record:GetAttribute(STAT.Deaths)).toBe(1)
			t.expect(c3.Record:GetAttribute(STAT.Assists)).toBe(1)
			t.expect(c3.Record:GetAttribute(STAT.Kills)).toBe(0)
			local ctx: any = h.Machine:GetContext()
			t.expect(ctx:GetStat(3, "Assists")).toBe(1)
			t.expect(function()
				h.Machine:GetStat(1, "Nope" :: any)
			end).toThrow("stat must be Kills, Deaths, Assists or TurfPoints")
		end)

		t.it("resets stats when a match loads", function()
			local c1 = combatant(1)
			c1.Record:SetAttribute(STAT.Kills, 17)
			local h = playing("Dummy", { c1 })
			t.expect(c1.Record:GetAttribute(STAT.Kills)).toBe(0)
			t.expect(h.Fake:CountCalls("ResetTurfPoints")).toBe(1)
		end)

		t.it("reads turf points from PaintService and freezes them at the end", function()
			local c1 = combatant(1)
			local h = playing("Dummy", { c1 }, nil, { Duration = 3 })
			h.Fake.TurfPoints[1] = 12.5
			h:Run(0.3)
			t.expect(c1.Record:GetAttribute(STAT.TurfPoints)).toBe(12.5)
			h.Fake.TurfPoints[1] = 20
			t.expect(h.Machine:GetStat(1, "TurfPoints")).toBe(20) -- live read during play
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 10)).toBe(true)
			h.Fake.TurfPoints[1] = 99
			h:Run(0.5)
			t.expect(h.Machine:GetStat(1, "TurfPoints")).toBe(20)
			t.expect(c1.Record:GetAttribute(STAT.TurfPoints)).toBe(20)
		end)

		t.it("ignores eliminations after time's up and outside matches", function()
			local h = playing("Dummy", { combatant(1), combatant(2) }, nil, { Duration = 2 })
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 10)).toBe(true)
			h.Fake:Eliminate(2, 1)
			h.Fake:Eliminate(2, 1)
			h.Fake:Eliminate(2, 1)
			t.expect(h.Machine:GetStat(1, "Kills")).toBe(0)
			t.expect(h:RunUntil(phaseIs(h, "Results"), 5)).toBe(true)
			t.expect(h.Ended[1].Winner).toEqual({ Kind = "Draw", Reason = "Tie" })
		end)
	end)

	t.describe("participants", function()
		t.it("caps the roster at MaxPlayers, humans first", function()
			local tiny = validMode({ Id = "Tiny", MaxPlayers = 2 })
			local h = playing("Tiny", { combatant(1, "Bot"), combatant(2), combatant(3) }, { tiny })
			t.expect(h.Machine:IsInMatch(1)).toBe(false)
			t.expect(h.Machine:IsInMatch(2)).toBe(true)
			t.expect(h.Machine:IsInMatch(3)).toBe(true)
		end)

		t.it("assigns, spawns and reports mid-match joins; reports leavers before removing them", function()
			local joined, left = {}, {}
			local killsWhenLeaving = -1
			local spy = validMode({
				Id = "Spy",
				OnPlayerJoined = function(_ctx: any, joiner: any)
					table.insert(joined, joiner.Id)
				end,
				OnPlayerLeft = function(ctx: any, leaver: any)
					table.insert(left, leaver.Id)
					killsWhenLeaving = ctx:GetStat(leaver.Id, "Kills")
				end,
			})
			local h = playing("Spy", { combatant(1), combatant(2) }, { spy })
			local newcomer = combatant(5)
			h.Fake:AddCombatant(newcomer, true)
			t.expect(joined).toEqual({ 5 })
			t.expect(newcomer.TeamId).never.toBe(0)
			t.expect(h.Machine:IsInMatch(5)).toBe(true)
			local spawned = h.Fake:CallsNamed("SpawnNow")
			t.expect(spawned[#spawned][1]).toBe(5)

			h.Fake:Eliminate(1, 5)
			h.Fake:RemoveCombatant(5)
			t.expect(left).toEqual({ 5 })
			t.expect(killsWhenLeaving).toBe(1)
			t.expect(h.Machine:IsInMatch(5)).toBe(false)
			local ctx: any = h.Machine:GetContext()
			t.expect(ctx:GetCombatant(5)).toBeNil()
		end)

		t.it("includes combatants registered during MatchStarted (bot fill) in the roster", function()
			local bot = combatant(7, "Bot")
			local joinedCalls = 0
			local spy = validMode({
				Id = "Fill",
				OnPlayerJoined = function(_ctx: any, _combatant: any)
					joinedCalls += 1
				end,
			})
			local h: MatchFakes.Harness
			h = MatchFakes.harness({
				Combatants = { combatant(1) },
				Modes = { spy },
				OnMatchStarted = function()
					h.Fake:AddCombatant(bot, true)
				end,
			})
			h.Machine:StartMatch({ ModeId = "Fill", MapId = "TestMap" })
			t.expect(h.Machine:IsInMatch(7)).toBe(true)
			t.expect(bot.TeamId).toBe(2)
			t.expect(joinedCalls).toBe(0)
		end)

		t.it("is only in the match from Loading to Results", function()
			local h = playing("Dummy", { combatant(1) }, nil, { Duration = 2 })
			t.expect(h.Machine:IsInMatch(1)).toBe(true)
			t.expect(h:RunUntil(phaseIs(h, "Results"), 10)).toBe(true)
			t.expect(h.Machine:IsInMatch(1)).toBe(true)
			-- (match end 2026-10-09) the Results phase is the round-end show, 20.35 s with the splat wipe
			t.expect(h:RunUntil(phaseIs(h, "Resetting"), 30)).toBe(true)
			t.expect(h.Machine:IsInMatch(1)).toBe(false)
		end)
	end)

	t.describe("world preparation", function()
		t.it("prepares the world in order during Loading", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) } })
			h.Fake:ClearLogs()
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h.Fake:CallNames()).toEqual({
				"LoadMap",
				"PrepareMap",
				"ConfigureTeams",
				"SetFriendlyFire",
				"AssignTeams",
				"ResetTurfPoints",
				"ResetCombatant",
				"ResetCombatant",
				"SetRespawnEnabled",
				"SetRespawnDelay",
			})
			local configure = h.Fake:CallsNamed("ConfigureTeams")[1]
			t.expect(configure[1]).toBe("Teams")
			t.expect(configure[2]).toBe(2)
		end)

		t.it("sets up objectives only for modes that use them and clears them on reset", function()
			local flags = validMode({ Id = "Flags", UsesObjectives = true, Duration = 2, FinalPhaseDuration = 1 })
			local h = MatchFakes.harness({ Combatants = { combatant(1) }, Modes = { flags } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 2 })
			t.expect(h.Fake:CountCalls("SetupObjectives")).toBe(0)
			t.expect(h:RunUntil(phaseIs(h, "Lobby"), 40)).toBe(true)
			h.Machine:StartMatch({ ModeId = "Flags", MapId = "TestMap" })
			t.expect(h.Fake:CallsNamed("SetupObjectives")[1][1]).toBe("Flags")
			t.expect(h:RunUntil(phaseIs(h, "Lobby"), 40)).toBe(true)
			t.expect(h.Fake:CountCalls("ClearObjectives")).toBe(2)
		end)

		t.it("equips fixed weapons, enforces restrictions and leaves progression weapons to the mode", function()
			local snipers = validMode({
				Id = "Snipers",
				WeaponRules = { Mode = "Fixed", FixedWeaponId = "InkSniper", AllowSubWeapons = true, AllowSpecials = true },
			})
			local ladder = validMode({
				Id = "Ladder",
				TeamType = "FreeForAll",
				TeamCount = 0,
				WeaponRules = { Mode = "Progression", AllowSubWeapons = false, AllowSpecials = false },
			})
			local loadout = { WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" }

			local h = MatchFakes.harness({ Combatants = { combatant(1) }, Modes = { snipers, ladder } })
			h.Fake.Loadouts[1] = table.clone(loadout)
			h.Machine:StartMatch({ ModeId = "Snipers", MapId = "TestMap" })
			t.expect(h.Fake.Loadouts[1]).toEqual({ WeaponId = "InkSniper", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" })

			local restricted = MatchFakes.harness({ Combatants = { combatant(1) } })
			restricted.Fake.Loadouts[1] = table.clone(loadout)
			restricted.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", WeaponRestrictions = { "SwellRoller" } })
			t.expect(restricted.Fake.Loadouts[1].WeaponId).toBe("SwellRoller")

			local progression = MatchFakes.harness({ Combatants = { combatant(1) }, Modes = { ladder } })
			progression.Fake.Loadouts[1] = table.clone(loadout)
			progression.Machine:StartMatch({ ModeId = "Ladder", MapId = "TestMap" })
			t.expect(progression.Fake:CountCalls("Equip")).toBe(0)
			local ctx: any = progression.Machine:GetContext()
			t.expect(ctx:SetCombatantWeapon(1, "InkShotgun")).toBe(true)
			t.expect(progression.Fake.Loadouts[1].WeaponId).toBe("InkShotgun")
			t.expect(ctx:SetCombatantWeapon(42, "InkShotgun")).toBe(false)
		end)

		t.it("controls respawns: off until Playing, mode rules while playing, off at the end, on after reset", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1) } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 2 })
			t.expect(h.Fake.RespawnEnabled).toBe(false)
			t.expect(h.Fake:CallsNamed("SetRespawnDelay")[1][1]).toBe(2)
			t.expect(h:RunUntil(phaseIs(h, "Intro"), 5)).toBe(true)
			t.expect(h.Fake.RespawnEnabled).toBe(false)
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			t.expect(h.Fake.RespawnEnabled).toBe(true)
			local ctx: any = h.Machine:GetContext()
			ctx:SetRespawnEnabled(false)
			t.expect(h.Fake.RespawnEnabled).toBe(false)
			ctx:SetRespawnEnabled(true)
			t.expect(h:RunUntil(phaseIs(h, "Ended"), 5)).toBe(true)
			t.expect(h.Fake.RespawnEnabled).toBe(false)
			t.expect(h:RunUntil(phaseIs(h, "Lobby"), 30)).toBe(true)
			t.expect(h.Fake.RespawnEnabled).toBe(true)
		end)

		t.it("resets the world after the match: objectives, paint, teams, a fresh lobby map, everyone respawned", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot") } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 2 })
			t.expect(h:RunUntil(phaseIs(h, "Results"), 15)).toBe(true)
			h.Fake:ClearLogs()
			t.expect(h:RunUntil(phaseIs(h, "Lobby"), 30)).toBe(true) -- (match end 2026-10-09) Results is 20.35 s now
			t.expect(h.Fake:CallNames()).toEqual({
				"SetRespawnEnabled",
				"ClearObjectives",
				"ResetPaint",
				"SetFriendlyFire",
				"ResetTeams",
				"UnloadMap",
				"LoadMap",
				"PrepareMap",
				"SetRespawnEnabled",
				"SpawnNow",
				"SpawnNow",
			})
			t.expect(h.Fake.ActiveMapId).toBe("LobbyMap")
		end)
	end)

	t.describe("callouts", function()
		t.it("sends Ready, Go, one-minute (matches over 60 s only), the 10..1 countdown and TIME'S UP", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1) } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 70, ScoreLimit = 100 })
			t.expect(h:RunUntil(phaseIs(h, "Results"), 90)).toBe(true)
			t.expect(h.Fake:Callouts()).toEqual({
				"Ready",
				"Go",
				"OneMinuteLeft",
				"Countdown:10",
				"Countdown:9",
				"Countdown:8",
				"Countdown:7",
				"Countdown:6",
				"Countdown:5",
				"Countdown:4",
				"Countdown:3",
				"Countdown:2",
				"Countdown:1",
				"TimesUp",
			})
			local notes = h.Fake:MessagesNamed("Notify")
			t.expect(notes[1].Text).toBe("READY?")
			t.expect(notes[4].Text).toBe("10")

			local short = MatchFakes.harness({ Combatants = { combatant(1) } })
			short.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 60 })
			t.expect(short:RunUntil(phaseIs(short, "Results"), 80)).toBe(true)
			t.expect(table.find(short.Fake:Callouts(), "OneMinuteLeft")).toBeNil()
		end)

		t.it("sends Ready 1.7 s into the intro", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1) } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Intro"), 5)).toBe(true)
			local introStart = h.Fake.Time
			t.expect(h:RunUntil(function()
				return table.find(h.Fake:Callouts(), "Ready") ~= nil
			end, 5)).toBe(true)
			t.expect(h.Fake.Time - introStart).toBeCloseTo(1.7, 0.051)
		end)
	end)

	t.describe("replication", function()
		t.it("replicates every phase in ReplicatedStorage attributes and MatchStateChanged", function()
			local snapshots: { [string]: { [string]: any } } = {}
			local h: MatchFakes.Harness
			h = MatchFakes.harness({
				Combatants = { combatant(1) },
				OnPhaseChanged = function(newPhase: string)
					snapshots[newPhase] = table.clone(h.Fake.Attributes)
					snapshots[newPhase].Now = h.Fake.Time
				end,
			})
			local matchId = h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Lobby"), 80)).toBe(true)

			local loading = snapshots.Loading
			t.expect(loading.MatchPhase).toBe("Loading")
			t.expect(loading.MatchId).toBe(matchId)
			t.expect(loading.ModeId).toBe("Dummy")
			t.expect(loading.MapId).toBe("TestMap")
			t.expect(loading.PhaseEndsAt).toBeCloseTo(loading.Now + 1)
			t.expect(loading.MatchEndsAt).toBeNil()
			t.expect(snapshots.Intro.PhaseEndsAt).toBeCloseTo(snapshots.Intro.Now + 4.2)
			local playing = snapshots.Playing
			t.expect(playing.MatchEndsAt).toBeCloseTo(playing.Now + 30)
			t.expect(playing.PhaseEndsAt).toBeCloseTo(playing.Now + 25)
			t.expect(snapshots.FinalPhase.PhaseEndsAt).toBeCloseTo(playing.Now + 30)
			t.expect(snapshots.Ended.PhaseEndsAt).toBeCloseTo(snapshots.Ended.Now + 2.6)
			-- (match end 2026-10-09) the Results phase is the round-end show: 20.35 s with the splat wipe
			-- (MatchEndConfig.Timeline; was 17.1, then 17.5 with the goo wipe)
			t.expect(snapshots.Results.PhaseEndsAt).toBeCloseTo(snapshots.Results.Now + 20.35)
			t.expect(snapshots.Resetting.MatchId).toBe(matchId)
			local lobby = snapshots.Lobby
			t.expect(lobby.MatchPhase).toBe("Lobby")
			t.expect(lobby.MatchId).toBeNil()
			t.expect(lobby.ModeId).toBeNil()
			t.expect(lobby.MapId).toBe("LobbyMap")
			t.expect(lobby.PhaseEndsAt).toBeNil()
			t.expect(lobby.MatchEndsAt).toBeNil()

			local phases = {}
			for _, state in h.Fake:MessagesNamed("MatchStateChanged") do
				table.insert(phases, state.Phase)
			end
			t.expect(phases).toEqual({ "Waiting", "Loading", "Intro", "Playing", "FinalPhase", "Ended", "Results", "Resetting", "Lobby" })
			local results = h.Fake:MessagesNamed("MatchStateChanged")[7]
			t.expect(results.Data.Winner).toEqual({ Kind = "Draw", Reason = "Tie" })
			t.expect(results.Data.TeamType).toBe("Teams")
		end)

		-- Chat 28: the HUD shows custom limits / switches instead of the mode defaults
		t.it("replicates the resolved rules in MatchStateChanged.Data (score limit, specials, NoRewards, team size)", function()
			local custom = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) } })
			custom.Machine:StartMatch({
				ModeId = "Dummy",
				MapId = "TestMap",
				ScoreLimit = 5,
				SpecialsEnabled = false,
				NoRewards = true,
				TeamSize = 2,
			})
			t.expect(custom:RunUntil(phaseIs(custom, "Playing"), 10)).toBe(true)
			local states = custom.Fake:MessagesNamed("MatchStateChanged")
			local data = states[#states].Data
			t.expect(data.ScoreLimit).toBe(5)
			t.expect(data.SpecialsEnabled).toBe(false)
			t.expect(data.NoRewards).toBe(true)
			t.expect(data.TeamSize).toBe(2)
			-- defaults: the mode's own limit, specials on, rewards on, no team size
			local plain = MatchFakes.harness({ Combatants = { combatant(1) } })
			plain.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(plain:RunUntil(phaseIs(plain, "Playing"), 10)).toBe(true)
			local plainStates = plain.Fake:MessagesNamed("MatchStateChanged")
			local defaults = plainStates[#plainStates].Data
			t.expect(defaults.ScoreLimit).toBe(3)
			t.expect(defaults.SpecialsEnabled).toBe(true)
			t.expect(defaults.NoRewards).toBe(false)
			t.expect(defaults.TeamSize).toBeNil()
		end)

		t.it("sends a snapshot (state, scores, results) to a late joiner", function()
			local h = playing("Dummy", { combatant(1) }, nil, { Duration = 2 })
			local player: any = { Name = "LateJoiner" }
			h.Fake:ClearLogs()
			h.Machine:SendSnapshot(player)
			t.expect(#h.Fake.Messages).toBe(2)
			t.expect(h.Fake.Messages[1].Name).toBe("MatchStateChanged")
			t.expect(h.Fake.Messages[1].Player).toBe(player)
			t.expect(h.Fake.Messages[2].Name).toBe("MatchScoreUpdated")
			t.expect(h:RunUntil(phaseIs(h, "Results"), 10)).toBe(true)
			h.Fake:ClearLogs()
			h.Machine:SendSnapshot(player)
			t.expect(#h.Fake.Messages).toBe(3)
			t.expect(h.Fake.Messages[3].Name).toBe("MatchResults")
			t.expect(h.Fake.Messages[3].Payload).toBe(h.Ended[1])
		end)
	end)
end
