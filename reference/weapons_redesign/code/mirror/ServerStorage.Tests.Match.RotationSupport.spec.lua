--!strict
-- Match/RotationSupport (Chat 31): what MatchService gives the wave H rotation, on the fake environment —
-- the roster policy (who joins on their own, who respawns at a reset, lobby map or not), AddParticipant
-- (the deploy path), AbortMatch (no results, no rewards), GetRoster / GetTeamScore, and results rows with
-- DisplayName / AvatarUserId / Left = false plus a Left = true row for every player who left the server mid-match.

local MatchFakes = require(script.Parent.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
	return function(): boolean
		return h:Phase() == phase
	end
end

local function botsOnly(c: any): boolean
	return c.Kind == "Bot"
end

local ROTATION_POLICY = {
	AutoJoin = botsOnly,
	SpawnOnReset = function(_c: any): boolean
		return false
	end,
	KeepMap = true,
}

local function countCalls(h: MatchFakes.Harness, name: string, argument: any?): number
	local count = 0
	for _, args in h.Fake:CallsNamed(name) do
		if argument == nil or args[1] == argument then
			count += 1
		end
	end
	return count
end

return function(t: TestKit.Context)
	t.describe("roster policy", function()
		t.it("AutoJoin: only what the policy allows joins on its own (Loading roster and mid-match joiners)", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot"), combatant(3, "Bot") } })
			h.Machine:SetRosterPolicy({ AutoJoin = botsOnly })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h.Machine:IsInMatch(1)).toBe(false)
			t.expect(h.Machine:IsInMatch(2)).toBe(true)
			t.expect(h.Machine:IsInMatch(3)).toBe(true)
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			t.expect(countCalls(h, "SpawnNow", 1)).toBe(0) -- the human was not spawned into the match
			h.Fake:AddCombatant(combatant(5), true)
			h.Fake:AddCombatant(combatant(6, "Bot"), true)
			t.expect(h.Machine:IsInMatch(5)).toBe(false)
			t.expect(h.Machine:IsInMatch(6)).toBe(true)
			t.expect(countCalls(h, "SpawnNow", 6)).toBe(1)
			t.expect(h.Machine:GetRosterPolicy().AutoJoin).toBe(botsOnly)
		end)

		t.it("validates the policy and a predicate that errors keeps the combatant out", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1, "Bot") } })
			t.expect(function()
				h.Machine:SetRosterPolicy({ AutoJoin = true } :: any)
			end).toThrow("AutoJoin must be a function")
			t.expect(function()
				h.Machine:SetRosterPolicy({ KeepMap = 1 } :: any)
			end).toThrow("KeepMap must be a boolean")
			t.expect(function()
				h.Machine:SetRosterPolicy({ Nope = true } :: any)
			end).toThrow("unknown field")
			h.Machine:SetRosterPolicy({
				AutoJoin = function(_c: any): boolean
					error("broken predicate")
				end,
			})
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h.Machine:IsInMatch(1)).toBe(false)
			h.Machine:SetRosterPolicy(nil)
			t.expect(h.Machine:GetRosterPolicy()).toEqual({})
		end)

		t.it("SpawnOnReset false and KeepMap: nobody respawns and the match map stays after the reset", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot") } })
			h.Machine:SetRosterPolicy(ROTATION_POLICY)
			h.Machine:SetPhaseDurations({ Results = 0.5, Ended = 0.2, Resetting = 0.2 })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 2 })
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			h.Fake:ClearLogs() -- the Intro spawns are behind us
			t.expect(h:RunUntil(function(): boolean
				return h:Phase() == "Lobby" or h:Phase() == "Waiting"
			end, 20)).toBe(true)
			t.expect(h.Fake:CountCalls("SpawnNow")).toBe(0)
			t.expect(h.Fake:CountCalls("LoadMap")).toBe(0)
			t.expect(h.Fake:CountCalls("UnloadMap")).toBe(0)
			t.expect(h.Fake:CountCalls("ResetPaint") >= 1).toBe(true) -- the match was still reset
			t.expect(h.Fake.ActiveMapId).toBe("TestMap")
		end)

		t.it("the default policy: everyone respawns on a fresh lobby map", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot") } })
			h.Machine:SetPhaseDurations({ Results = 0.5, Ended = 0.2, Resetting = 0.2 })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 2 })
			t.expect(h:RunUntil(phaseIs(h, "Lobby"), 20)).toBe(true)
			t.expect(h.Fake.ActiveMapId).toBe("LobbyMap")
			t.expect(countCalls(h, "SpawnNow", 1) >= 2).toBe(true) -- Intro + the reset
		end)
	end)

	t.describe("AddParticipant", function()
		t.it("puts a combatant on the requested team of the running match and spawns it", function()
			local joined: { number } = {}
			local spy = MatchFakes.validMode({
				Id = "Spy",
				OnPlayerJoined = function(_ctx: any, c: any)
					table.insert(joined, c.Id)
				end,
			})
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot"), combatant(3, "Bot") }, Modes = { spy } })
			h.Machine:SetRosterPolicy({ AutoJoin = botsOnly })
			h.Machine:StartMatch({ ModeId = "Spy", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			local human = h.Fake.Combatants[1]
			local ok, reason = h.Machine:AddParticipant(human, 2)
			t.expect(ok).toBe(true)
			t.expect(reason).toBeNil()
			t.expect(h.Machine:IsInMatch(1)).toBe(true)
			t.expect(human.TeamId).toBe(2)
			t.expect(joined).toEqual({ 1 })
			t.expect(countCalls(h, "SpawnNow", 1)).toBe(1)
			local roster = h.Machine:GetRoster()
			local teamTwo: { number } = {}
			for _, member in roster[2] do
				table.insert(teamTwo, member.Id)
			end
			t.expect(table.find(teamTwo, 1) ~= nil).toBe(true)
			-- refusals
			t.expect(select(2, h.Machine:AddParticipant(human, 2))).toBe("AlreadyIn")
			t.expect(select(2, h.Machine:AddParticipant(combatant(9), 3))).toBe("BadTeam")
			t.expect(select(2, h.Machine:AddParticipant(nil :: any))).toBe("BadCombatant")
		end)

		t.it("refuses without a match, after the end and when the match is full", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot") } })
			t.expect(select(2, h.Machine:AddParticipant(h.Fake.Combatants[1]))).toBe("NoMatch")
			local tiny = MatchFakes.validMode({ Id = "Tiny", MaxPlayers = 1 })
			local full = MatchFakes.harness({ Combatants = { combatant(1, "Bot"), combatant(2) }, Modes = { tiny } })
			full.Machine:SetRosterPolicy({ AutoJoin = botsOnly })
			full.Machine:StartMatch({ ModeId = "Tiny", MapId = "TestMap" })
			t.expect(full:RunUntil(phaseIs(full, "Playing"), 10)).toBe(true)
			t.expect(select(2, full.Machine:AddParticipant(full.Fake.Combatants[2]))).toBe("Full")
			t.expect(full.Machine:EndMatch("Test")).toBe(true)
			t.expect(select(2, full.Machine:AddParticipant(full.Fake.Combatants[2]))).toBe("NotJoinable")
		end)

		t.it("a quitter who deploys again is back with its stats and no longer benched", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2), combatant(3, "Bot") } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", ScoreLimit = 10 })
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			h.Fake:Eliminate(2, 1)
			t.expect(h.Machine:GetStat(1, "Kills")).toBe(1)
			local matchId = h.Machine:GetMatchId() :: string
			t.expect((h.Machine:LeaveMatch(1, matchId))).toBe(true)
			t.expect(h.Machine:IsBenched(1)).toBe(true)
			t.expect((h.Machine:AddParticipant(h.Fake.Combatants[1]))).toBe(true)
			t.expect(h.Machine:IsBenched(1)).toBe(false)
			t.expect(h.Machine:GetStat(1, "Kills")).toBe(1)
			t.expect(h.Fake.Combatants[1].Record:GetAttribute("Kills")).toBe(1)
		end)

		t.it("GetTeamScore reads the running match's team scores (0 without a match)", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) } })
			t.expect(h.Machine:GetTeamScore(1)).toBe(0)
			t.expect(h.Machine:GetRoster()).toEqual({})
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", ScoreLimit = 10 })
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			local alpha = h.Fake.Combatants[1]
			local bravo = h.Fake.Combatants[2]
			h.Fake:Eliminate(bravo.Id, alpha.Id)
			t.expect(h.Machine:GetTeamScore(alpha.TeamId)).toBe(1)
			t.expect(h.Machine:GetTeamScore(bravo.TeamId)).toBe(0)
		end)
	end)

	t.describe("AbortMatch", function()
		t.it("abandons a running match at once: idle, no results, lobby map, everyone respawned", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2, "Bot") } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			h.Fake:ClearLogs()
			t.expect(h.Machine:AbortMatch("Tests")).toBe(true)
			t.expect(h:Phase() == "Lobby" or h:Phase() == "Waiting").toBe(true)
			t.expect(h.Machine:GetMatchId()).toBeNil()
			t.expect(#h.Ended).toBe(0) -- no results: nothing is rewarded
			t.expect(#h.Fake:MessagesNamed("MatchResults")).toBe(0)
			t.expect(h.Fake.ActiveMapId).toBe("LobbyMap")
			t.expect(countCalls(h, "SpawnNow", 1)).toBe(1)
			t.expect(countCalls(h, "SpawnNow", 2)).toBe(1)
			t.expect(h.Fake:CountCalls("ResetPaint") >= 1).toBe(true)
			t.expect(h.Fake:CountCalls("ResetTeams")).toBe(1)
			-- a new match can start right away
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h:Phase()).toBe("Loading")
		end)

		t.it("aborts during Results and Resetting too; without a match it only brings the lobby map back", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1) } })
			h.Machine:SetPhaseDurations({ Ended = 0.2, Results = 5, Resetting = 5 })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 1 })
			t.expect(h:RunUntil(phaseIs(h, "Results"), 20)).toBe(true)
			t.expect(h.Machine:AbortMatch("Tests")).toBe(true)
			t.expect(h:Phase()).toBe("Lobby")
			t.expect(#h.Ended).toBe(1) -- the results that were already out stay out
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 1 })
			t.expect(h:RunUntil(phaseIs(h, "Resetting"), 20)).toBe(true)
			t.expect(h.Machine:AbortMatch("Tests")).toBe(false) -- no match record any more, the reset finishes
			t.expect(h:Phase()).toBe("Lobby")
			-- idle on the lobby map: nothing to do
			h.Fake:ClearLogs()
			t.expect(h.Machine:AbortMatch("Tests")).toBe(false)
			t.expect(h.Fake:CountCalls("LoadMap")).toBe(0)
			-- idle on another map (the rotation kept its round map): back to the lobby map
			h.Machine:SetRosterPolicy({ KeepMap = true })
			h.Machine:SetPhaseDurations({ Ended = 0.2, Results = 0.2, Resetting = 0.2 })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 1 })
			t.expect(h:RunUntil(phaseIs(h, "Lobby"), 20)).toBe(true)
			t.expect(h.Fake.ActiveMapId).toBe("TestMap")
			h.Machine:SetRosterPolicy(nil)
			t.expect(h.Machine:AbortMatch("Tests")).toBe(false)
			t.expect(h.Fake.ActiveMapId).toBe("LobbyMap")
			t.expect(function()
				h.Machine:AbortMatch("")
			end).toThrow("reason")
		end)
	end)

	t.describe("results rows", function()
		t.it("every row carries DisplayName / AvatarUserId / Left; a player who left keeps a Left row, a bot or a quitter none", function()
			local players = { combatant(1), combatant(2), combatant(3), combatant(4, "Bot"), combatant(5, "Bot") }
			players[1].Record:SetAttribute("AvatarUserId", 777)
			local h = MatchFakes.harness({ Combatants = players })
			h.Machine:SetPhaseDurations({ Ended = 0.2 })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", ScoreLimit = 10, Duration = 3 })
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			local leaverTeam = players[2].TeamId
			h.Fake:Eliminate(1, 2) -- 2 splats 1
			h.Fake:Eliminate(4, 2, { 3 })
			h.Fake:RemoveCombatant(2) -- disconnects
			h.Fake:RemoveCombatant(5) -- a bot taken out
			local matchId = h.Machine:GetMatchId() :: string
			t.expect((h.Machine:LeaveMatch(3, matchId))).toBe(true) -- QUIT MATCH
			t.expect(h:RunUntil(phaseIs(h, "Results"), 20)).toBe(true)
			local rows: { [number]: any } = {}
			local order: { number } = {}
			for _, row in h.Ended[1].Combatants do
				rows[row.CombatantId] = row
				table.insert(order, row.CombatantId)
			end
			t.expect(order).toEqual({ 1, 4, 2 }) -- present participants, then the leaver
			t.expect(rows[1].DisplayName).toBe("Combatant 1")
			t.expect(rows[1].AvatarUserId).toBe(777)
			t.expect(rows[1].Left).toBe(false)
			t.expect(rows[4].DisplayName).toBe("Combatant 4")
			t.expect(rows[4].Left).toBe(false)
			t.expect(rows[4].AvatarUserId).toBeNil() -- a bot without an avatar id
			local leaver = rows[2]
			t.expect(leaver.Left).toBe(true)
			t.expect(leaver.DisplayName).toBe("Combatant 2")
			t.expect(leaver.AvatarUserId).toBe(1002) -- the player's own UserId
			t.expect(leaver.TeamId).toBe(leaverTeam)
			t.expect(leaver.Kills).toBe(2)
			t.expect(leaver.Deaths).toBe(0)
			t.expect(leaver.Medals).toEqual({})
			t.expect(rows[3]).toBeNil() -- the quitter: no row (Chat 27B: no rewards)
			t.expect(rows[5]).toBeNil() -- the bot taken out: no row
			-- the message clients receive carries the same rows
			local sent = h.Fake:MessagesNamed("MatchResults")
			t.expect(#sent[1].Combatants).toBe(3)
		end)
	end)
end
