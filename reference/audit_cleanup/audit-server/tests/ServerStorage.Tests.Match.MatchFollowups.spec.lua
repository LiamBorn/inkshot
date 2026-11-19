--!strict
-- Chat 09B follow-ups on the real MatchMachine with MatchFakes: MatchContext:RespawnCombatant and
-- IsParticipant (the Duels round reset), the MatchSettings.TeamSize roster cap, the roster filter
-- handed to ObjectiveService, and the loadout snapshot taken at Loading and restored at Resetting.

local ServerScriptService = game:GetService("ServerScriptService")

local DuelMode = require(ServerScriptService.Server.Modes.DuelMode)
local Participants = require(ServerScriptService.Server.Services.ObjectiveService.Participants)
local MatchFakes = require(script.Parent.Support.MatchFakes)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local combatant = MatchFakes.combatant

local function phaseIs(h: MatchFakes.Harness, phase: string): () -> boolean
	return function()
		return h:Phase() == phase
	end
end

-- A harness in the Playing phase of `modeId` with `combatants` and extra settings.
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

-- The ids passed to every recorded call named `name`, in order.
local function callIds(fake: MatchFakes.FakeEnvironment, name: string): { number }
	local ids: { number } = {}
	for _, args in fake:CallsNamed(name) do
		table.insert(ids, args[1])
	end
	return ids
end

return function(t: TestKit.Context)
	t.describe("MatchContext:RespawnCombatant", function()
		t.it("resets and respawns a roster member at once, also while respawns are disabled", function()
			local h = playing("Dummy", { combatant(1), combatant(2) })
			local ctx: any = h.Machine:GetContext()
			ctx:SetRespawnEnabled(false)
			h.Fake:ClearLogs()
			t.expect(ctx:RespawnCombatant(2)).toBe(true)
			t.expect(h.Fake:CallNames()).toEqual({ "ResetCombatant", "SpawnNow" })
			t.expect(callIds(h.Fake, "SpawnNow")).toEqual({ 2 })
			t.expect(callIds(h.Fake, "ResetCombatant")).toEqual({ 2 })
			t.expect(h.Fake.RespawnEnabled).toBe(false) -- the mode's respawn switch is untouched
		end)

		t.it("refuses combatants outside the roster, departed ones and non-integer ids", function()
			local h = playing("Dummy", { combatant(1), combatant(2) })
			local ctx: any = h.Machine:GetContext()
			h.Fake:ClearLogs()
			t.expect(ctx:RespawnCombatant(99)).toBe(false)
			h.Fake:RemoveCombatant(2)
			t.expect(ctx:RespawnCombatant(2)).toBe(false)
			t.expect(h.Fake:CountCalls("SpawnNow")).toBe(0)
			t.expect(function()
				ctx:RespawnCombatant("1")
			end).toThrow("MatchContext:RespawnCombatant: id must be an integer")
		end)

		t.it("does nothing before Playing and after the end", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) } })
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap" })
			t.expect(h:Phase()).toBe("Loading")
			local ctx: any = h.Machine:GetContext()
			h.Fake:ClearLogs()
			t.expect(ctx:RespawnCombatant(1)).toBe(false)
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			t.expect(h.Machine:EndMatch("Spec")).toBe(true)
			t.expect(h:Phase()).toBe("Ended")
			h.Fake:ClearLogs()
			t.expect(ctx:RespawnCombatant(1)).toBe(false)
			t.expect(h.Fake:CountCalls("SpawnNow")).toBe(0)
		end)
	end)

	t.describe("MatchContext:IsParticipant", function()
		t.it("answers for the roster only, and no longer once the match is over", function()
			local h = playing("Dummy", { combatant(1), combatant(2), combatant(3, "Bot") })
			local ctx: any = h.Machine:GetContext()
			t.expect(ctx:IsParticipant(1)).toBe(true)
			t.expect(ctx:IsParticipant(3)).toBe(true)
			t.expect(ctx:IsParticipant(99)).toBe(false)
			h.Fake:RemoveCombatant(3)
			t.expect(ctx:IsParticipant(3)).toBe(false)
			t.expect(function()
				ctx:IsParticipant(1.5)
			end).toThrow("MatchContext:IsParticipant: id must be an integer")
			h.Machine:EndMatch("Spec")
			t.expect(h:RunUntil(phaseIs(h, "Resetting"), 40)).toBe(true)
			t.expect(ctx:IsParticipant(1)).toBe(false)
		end)
	end)

	t.describe("MatchSettings.TeamSize roster cap", function()
		local teamMode = MatchFakes.validMode({ Id = "Pairs", MaxPlayers = 8 })
		local ffaMode = MatchFakes.validMode({ Id = "Crowd", TeamType = "FreeForAll", TeamCount = 0, MaxPlayers = 8 })

		local function roster(h: MatchFakes.Harness, ids: { number }): { number }
			local inMatch: { number } = {}
			for _, id in ids do
				if h.Machine:IsInMatch(id) then
					table.insert(inMatch, id)
				end
			end
			return inMatch
		end

		local function crowd(): { any }
			return { combatant(1), combatant(2), combatant(3, "Bot"), combatant(4, "Bot"), combatant(5, "Bot") }
		end

		t.it("takes TeamSize x TeamCount combatants, humans first, one side each", function()
			local h = MatchFakes.harness({ Modes = { teamMode }, Combatants = crowd() })
			h.Machine:StartMatch({ ModeId = "Pairs", MapId = "TestMap", TeamSize = 1 })
			t.expect(roster(h, { 1, 2, 3, 4, 5 })).toEqual({ 1, 2 })
			t.expect(h.Fake.Combatants[1].TeamId ~= h.Fake.Combatants[2].TeamId).toBe(true)

			local h2 = MatchFakes.harness({ Modes = { teamMode }, Combatants = crowd() })
			h2.Machine:StartMatch({ ModeId = "Pairs", MapId = "TestMap", TeamSize = 2 })
			t.expect(roster(h2, { 1, 2, 3, 4, 5 })).toEqual({ 1, 2, 3, 4 })
			local ctx: any = h2.Machine:GetContext()
			t.expect(#ctx:GetTeamCombatants(1)).toBe(2)
			t.expect(#ctx:GetTeamCombatants(2)).toBe(2)
		end)

		t.it("keeps MaxPlayers without a TeamSize and ignores TeamSize in free-for-all", function()
			local h = MatchFakes.harness({ Modes = { teamMode }, Combatants = crowd() })
			h.Machine:StartMatch({ ModeId = "Pairs", MapId = "TestMap" })
			t.expect(#roster(h, { 1, 2, 3, 4, 5 })).toBe(5)
			local h2 = MatchFakes.harness({ Modes = { ffaMode }, Combatants = crowd() })
			h2.Machine:StartMatch({ ModeId = "Crowd", MapId = "TestMap", TeamSize = 1 })
			t.expect(#roster(h2, { 1, 2, 3, 4, 5 })).toBe(5)
		end)

		t.it("refuses a mid-match joiner once the teams are full", function()
			local h = playing("Pairs", { combatant(1, "Bot"), combatant(2, "Bot") }, { teamMode }, { TeamSize = 1 })
			h.Fake:AddCombatant(combatant(3, "Bot"), true)
			t.expect(h.Machine:IsInMatch(3)).toBe(false)
			local h2 = playing("Pairs", { combatant(1, "Bot"), combatant(2, "Bot") }, { teamMode }, { TeamSize = 2 })
			h2.Fake:AddCombatant(combatant(3, "Bot"), true)
			t.expect(h2.Machine:IsInMatch(3)).toBe(true)
		end)

		t.it("never lets TeamAssignments overfill a team", function()
			local players = { combatant(1, "Player", 501), combatant(2, "Player", 502), combatant(3, "Bot") }
			local h = MatchFakes.harness({ Modes = { teamMode }, Combatants = players })
			h.Machine:StartMatch({ ModeId = "Pairs", MapId = "TestMap", TeamSize = 1, TeamAssignments = { [501] = 1, [502] = 1 } })
			t.expect(roster(h, { 1, 2, 3 })).toEqual({ 1, 3 })
			t.expect(h.Fake.Combatants[1].TeamId).toBe(1)
			t.expect(h.Fake.Combatants[3].TeamId).toBe(2)
		end)

		t.it("moves the extras when the team balancer overfills a side", function()
			local h = MatchFakes.harness({ Modes = { teamMode }, Combatants = { combatant(1), combatant(2), combatant(3, "Bot"), combatant(4, "Bot") } })
			local fake = h.Fake
			-- A balancer that counts combatants outside the roster could stack a side; simulate the worst case.
			fake.Env.AssignTeams = function(list: { any })
				for _, member in list do
					fake.Teams:SetTeam(member.Id, 1)
				end
			end
			h.Machine:StartMatch({ ModeId = "Pairs", MapId = "TestMap", TeamSize = 2 })
			local ctx: any = h.Machine:GetContext()
			t.expect(#ctx:GetTeamCombatants(1)).toBe(2)
			t.expect(#ctx:GetTeamCombatants(2)).toBe(2)
			-- Bots move before players, highest id first.
			t.expect(fake:CallsNamed("SetTeam")).toEqual({ { 4, 2, n = 2 }, { 3, 2, n = 2 } })
		end)

		-- Chat 28 (handoff 09b §7): TeamService counts only the roster MatchService hands it.
		t.it("balances a mid-match joiner against the roster only: a benched quitter does not count", function()
			local h = playing("Pairs", { combatant(1), combatant(2), combatant(3), combatant(4) }, { teamMode })
			local fake = h.Fake
			local teams = { fake.Combatants[1].TeamId, fake.Combatants[2].TeamId, fake.Combatants[3].TeamId, fake.Combatants[4].TeamId }
			t.expect(teams).toEqual({ 1, 2, 1, 2 })
			local ctx: any = h.Machine:GetContext()
			t.expect((h.Machine:LeaveMatch(2, ctx.MatchId))).toBe(true) -- benched, still tracked on team 2
			fake:AddCombatant(combatant(5), true)
			t.expect(h.Machine:IsInMatch(5)).toBe(true)
			t.expect(fake.Combatants[5].TeamId).toBe(2)
			t.expect(#ctx:GetTeamCombatants(1)).toBe(2)
			t.expect(#ctx:GetTeamCombatants(2)).toBe(2)
			t.expect(#fake:CallsNamed("SetTeam")).toBe(0) -- nothing for the TeamSize backstop to move
		end)
	end)

	t.describe("objective participants (roster query)", function()
		t.it("hands ObjectiveService a roster query that ends with the match", function()
			local flags = MatchFakes.validMode({ Id = "Flags", UsesObjectives = true })
			local h = playing("Flags", { combatant(1), combatant(2), combatant(3, "Bot") }, { flags }, { TeamSize = 1 })
			local filter = h.Fake.ObjectiveFilter
			t.expect(filter).never.toBeNil()
			local isParticipant = filter :: (number) -> boolean
			t.expect(isParticipant(1)).toBe(true)
			t.expect(isParticipant(2)).toBe(true)
			t.expect(isParticipant(3)).toBe(false) -- over TeamSize x TeamCount: outside the roster
			t.expect(isParticipant(99)).toBe(false)
			h.Fake:RemoveCombatant(2)
			t.expect(isParticipant(2)).toBe(false)
			h.Machine:EndMatch("Spec")
			t.expect(h:RunUntil(phaseIs(h, "Resetting"), 40)).toBe(true)
			t.expect(isParticipant(1)).toBe(false)
		end)

		t.it("ObjectiveService keeps only the participants its filter accepts", function()
			local list: { any } = {
				{ Id = 1, TeamId = 1, Position = Vector3.zero, Alive = true, CanCarry = true },
				{ Id = 2, TeamId = 2, Position = Vector3.zero, Alive = true, CanCarry = true },
				{ Id = 3, TeamId = 2, Position = Vector3.zero, Alive = true, CanCarry = true },
			}
			t.expect(Participants.filter(list, nil)).toBe(list)
			local kept = Participants.filter(list, function(id: number): boolean
				return id ~= 2
			end)
			t.expect(#kept).toBe(2)
			t.expect(kept[1].Id).toBe(1)
			t.expect(kept[2].Id).toBe(3)
			local failing = Participants.filter(list, function(id: number): boolean
				if id == 3 then
					error("boom")
				end
				return true
			end)
			t.expect(#failing).toBe(2) -- a failing filter excludes that combatant only
		end)
	end)

	t.describe("loadout snapshot and restore", function()
		local OWN = table.freeze({ WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" })
		local SAVED = table.freeze({ WeaponId = "InkBurstRifle", SubWeaponId = "InkGrenade", SpecialId = "InkTempest" })
		local snipers = MatchFakes.validMode({
			Id = "Snipers",
			WeaponRules = { Mode = "Fixed", FixedWeaponId = "InkSniper", AllowSubWeapons = true, AllowSpecials = true },
		})

		-- Runs a Snipers match on `h` from StartMatch to Resetting.
		local function playThrough(h: MatchFakes.Harness)
			h.Machine:StartMatch({ ModeId = "Snipers", MapId = "TestMap", Duration = 5 })
			t.expect(h:RunUntil(phaseIs(h, "Playing"), 10)).toBe(true)
			t.expect(h:RunUntil(phaseIs(h, "Resetting"), 60)).toBe(true)
		end

		t.it("hands every participant its own loadout back at Resetting", function()
			local h = MatchFakes.harness({ Modes = { snipers }, Combatants = { combatant(1), combatant(2, "Bot") } })
			h.Fake.Loadouts[1] = table.clone(OWN)
			h.Fake.Loadouts[2] = table.clone(SAVED)
			h.Machine:StartMatch({ ModeId = "Snipers", MapId = "TestMap", Duration = 5 })
			t.expect(h.Fake.Loadouts[1].WeaponId).toBe("InkSniper") -- the mode's fixed weapon
			t.expect(h.Fake.Loadouts[2].WeaponId).toBe("InkSniper")
			t.expect(h:RunUntil(phaseIs(h, "Results"), 60)).toBe(true)
			t.expect(h.Fake.Loadouts[1].WeaponId).toBe("InkSniper") -- still the match weapon at Results
			t.expect(h:RunUntil(phaseIs(h, "Resetting"), 60)).toBe(true)
			t.expect(h.Fake.Loadouts[1]).toEqual(OWN)
			t.expect(h.Fake.Loadouts[2]).toEqual(SAVED)
		end)

		t.it("gives a player the loadout it saved during the match, or the snapshot if that fails", function()
			local h = MatchFakes.harness({ Modes = { snipers }, Combatants = { combatant(1), combatant(2) } })
			h.Fake.Loadouts[1] = table.clone(OWN)
			h.Fake.Loadouts[2] = table.clone(OWN)
			h.Fake.Preferred[1] = table.clone(SAVED) -- 1 changed its loadout while playing
			h.Fake.Preferred[2] = { WeaponId = "BrokenBlaster", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" }
			h.Fake.EquipFails.BrokenBlaster = true
			playThrough(h)
			t.expect(h.Fake.Loadouts[1]).toEqual(SAVED)
			t.expect(h.Fake.Loadouts[2]).toEqual(OWN)
		end)

		t.it("equips nothing when nobody's loadout changed, and forgets combatants who left", function()
			local h = MatchFakes.harness({ Combatants = { combatant(1), combatant(2) } })
			h.Fake.Loadouts[1] = table.clone(OWN)
			h.Fake.Loadouts[2] = table.clone(OWN)
			h.Machine:StartMatch({ ModeId = "Dummy", MapId = "TestMap", Duration = 5 })
			t.expect(h:RunUntil(phaseIs(h, "Resetting"), 60)).toBe(true)
			t.expect(h.Fake:CountCalls("Equip")).toBe(0)

			local fixed = MatchFakes.harness({ Modes = { snipers }, Combatants = { combatant(1), combatant(2) } })
			fixed.Fake.Loadouts[1] = table.clone(OWN)
			fixed.Fake.Loadouts[2] = table.clone(OWN)
			fixed.Machine:StartMatch({ ModeId = "Snipers", MapId = "TestMap", Duration = 5 })
			fixed.Fake:RemoveCombatant(2)
			t.expect(fixed:RunUntil(phaseIs(fixed, "Resetting"), 60)).toBe(true)
			t.expect(callIds(fixed.Fake, "Equip")).toEqual({ 1, 2, 1 }) -- fixed x2 at Loading, 1 restored
		end)

		t.it("snapshots a mid-match joiner before the mode's weapon rules", function()
			local h = playing("Snipers", { combatant(1, "Bot") }, { snipers }, { Duration = 5 })
			local joiner = combatant(2, "Bot")
			h.Fake.Loadouts[2] = table.clone(OWN)
			h.Fake:AddCombatant(joiner, true)
			t.expect(h.Fake.Loadouts[2].WeaponId).toBe("InkSniper")
			t.expect(h:RunUntil(phaseIs(h, "Resetting"), 60)).toBe(true)
			t.expect(h.Fake.Loadouts[2]).toEqual(OWN)
		end)
	end)

	t.describe("specials switch (MatchService:AreSpecialsEnabled)", function()
		t.it("follows MatchSettings.SpecialsEnabled over the mode's AllowSpecials; true outside a match", function()
			local noSpecials = MatchFakes.validMode({
				Id = "NoSpecials",
				WeaponRules = { Mode = "Loadout", AllowSubWeapons = true, AllowSpecials = false },
			})
			local function switchFor(settings: { [string]: any }): (boolean, boolean)
				local h = MatchFakes.harness({ Modes = { noSpecials }, Combatants = { combatant(1) } })
				local lobby = h.Machine:AreSpecialsEnabled()
				local request: { [string]: any } = { MapId = "TestMap" }
				for key, value in settings do
					request[key] = value
				end
				h.Machine:StartMatch(request :: any)
				return lobby, h.Machine:AreSpecialsEnabled()
			end
			local lobby, plain = switchFor({ ModeId = "Dummy" })
			t.expect(lobby).toBe(true)
			t.expect(plain).toBe(true)
			t.expect(select(2, switchFor({ ModeId = "Dummy", SpecialsEnabled = false }))).toBe(false)
			t.expect(select(2, switchFor({ ModeId = "NoSpecials" }))).toBe(false)
			-- MatchSettings override the definition (MODE_API §5).
			t.expect(select(2, switchFor({ ModeId = "NoSpecials", SpecialsEnabled = true }))).toBe(true)
		end)

		t.it("is true again once the match is over", function()
			local h = playing("Dummy", { combatant(1) }, nil, { SpecialsEnabled = false })
			t.expect(h.Machine:AreSpecialsEnabled()).toBe(false)
			h.Machine:EndMatch("Spec")
			t.expect(h:RunUntil(phaseIs(h, "Resetting"), 40)).toBe(true)
			t.expect(h.Machine:AreSpecialsEnabled()).toBe(true)
		end)
	end)

	t.describe("Duels round reset through RespawnCombatant", function()
		t.it("sends the surviving fighter back to its base when a round ends", function()
			local h = playing(
				"Duel",
				{ combatant(1, "Bot"), combatant(2, "Bot") },
				{ DuelMode },
				{ ScoreLimit = 2, TeamSize = 1 }
			)
			local fake = h.Fake
			h:Run(1, 0.1)
			fake:ClearLogs()
			fake:Eliminate(2, 1) -- 2 is down: round 1 goes to 1, who survived
			h:Run(0.2, 0.1)
			t.expect(fake.RespawnEnabled).toBe(true) -- intermission
			t.expect(callIds(fake, "SpawnNow")).toEqual({ 1 }) -- the survivor, at once
			t.expect(callIds(fake, "ResetCombatant")).toEqual({ 1 })
			-- RespawnService brings both back (2 after its delay); round 2 starts with respawns off.
			fake.Signals.Respawned:Fire(fake.Combatants[1])
			fake.Signals.Respawned:Fire(fake.Combatants[2])
			h:Run(4.5, 0.1)
			t.expect(fake.RespawnEnabled).toBe(false)
			t.expect(h:Phase()).toBe("Playing")
			for _, line in h.Log do
				t.expect(string.sub(line, 1, 5)).never.toBe("ERROR")
			end
		end)
	end)
end
