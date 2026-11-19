--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge; about 45 s: start it in a
	task.spawn and poll):
		DevBridge:Invoke("RunTests", { Filter = "Match/Integration/MatchFollowupsLive" })

	Chat 09B on the LIVE services (SpecArena, every match NoRewards):
	  * a 1v1 Duel between two bots: at every round start both fighters stand at their own base with
	    full health — the survivor is sent back at once by MatchContext:RespawnCombatant, the
	    splatted one respawns through RespawnService;
	  * MatchSettings.TeamSize: a 1v1 takes two of three bots, one per side;
	  * Capture the Flag: a bot outside the roster (over TeamSize) cannot take a flag, a roster bot
	    can; the flag bases come from SpecArena's FlagBase markers;
	  * loadouts come back after a Gun Game (MatchService restore; each bot's special is changed
	    mid-match to make the restore visible whatever the ladder plays), and the Studio player gets
	    its saved loadout after a match, also one it saved during the match;
	  * a match with SpecialsEnabled = false: MatchService:AreSpecialsEnabled() is false and
	    SpecialService rejects a special as "Disabled" (a normal match does not).
	Bot matches limit the roster to the bots (Chat 15's LiveMatch helper). Skipped in Edit mode.
	Restores every override it sets, removes its bots and puts the player's saved loadout back.
]]

local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local PlayerConfig = require(game:GetService("ReplicatedStorage").Shared.Config.PlayerConfig)
local FlagSetup = require(ServerScriptService.Server.Services.ObjectiveService.FlagSetup)
local LiveMatch = require(script.Parent.Parent.Parent.Modes.TeamDeathmatch.Support.LiveMatch)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local BASE_TOLERANCE = PlayerConfig.Respawn.RingRadius + 4 -- studs from the pad centre (ring slot + drift)
local AWAY = Vector3.new(40, 4, 0) -- open floor far from both pads

return function(t: TestKit.Context)
	if not LiveMatch.available() then
		t.skip("Chat 09B match follow-ups (needs a playtest: Server datamodel)", function() end)
		return
	end

	local session = LiveMatch.new()
	local services = session.Services
	local Services = ServerScriptService.Server.Services
	local InventoryService = (require :: any)(Services.InventoryService)
	local SpecialService = (require :: any)(Services.SpecialService)
	local character = services.CharacterService
	local damage = services.DamageService
	local matches = services.MatchService
	local respawn = services.RespawnService
	local spawn = services.SpawnService
	local teams = services.TeamService
	local weapons = services.WeaponService
	local objectives = services.ObjectiveService

	local cleanups: { () -> () } = {}
	t.afterEach(function()
		for index = #cleanups, 1, -1 do
			pcall(cleanups[index])
		end
		table.clear(cleanups)
		session:Cleanup()
	end)

	-- Stands a combatant's root just above `point` (bots: server-owned physics).
	local function place(id: number, point: Vector3)
		local root = character:GetRootPart(id)
		if root ~= nil then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(point + Vector3.new(0, 3, 0))
		end
	end

	-- (ok, horizontal distance) of the combatant's root from its team's spawn pad centre.
	local function atBase(id: number): (boolean, number)
		local pad = spawn:GetSpawnPad(id)
		local root = character:GetRootPart(id)
		if pad == nil or root == nil then
			return false, math.huge
		end
		local flat = Vector3.new(root.Position.X - pad.Position.X, 0, root.Position.Z - pad.Position.Z)
		return flat.Magnitude <= BASE_TOLERANCE, flat.Magnitude
	end

	local function fullHealth(id: number): boolean
		return damage:IsAlive(id) and damage:GetHealth(id) >= damage:GetMaxHealth(id)
	end

	t.it("1v1 Duel: both fighters start every round at their own base with full health", function()
		t.expect(session:Idle()).toBe(true)
		local ids = session:AddBots({ "ResetDuelA", "ResetDuelB" })
		local respawns: { [number]: number } = {}
		session:Track(respawn.Respawned:Connect(function(combatant: any)
			respawns[combatant.Id] = (respawns[combatant.Id] or 0) + 1
		end))
		session:Start({ ModeId = "Duel", MapId = "SpecArena", Duration = 120, ScoreLimit = 2, TeamSize = 1, NoRewards = true })
		local byTeam = session:Teams(ids)
		t.expect(#(byTeam[1] or {})).toBe(1)
		t.expect(#(byTeam[2] or {})).toBe(1)
		local a, b = byTeam[1][1], byTeam[2][1]
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(session:WaitAlive(ids, 5)).toBe(true)

		local function expectReset(round: number)
			for _, id in { a, b } do
				local reset = session:WaitFor(function(): boolean
					return atBase(id) and fullHealth(id)
				end, 3)
				if not reset then
					local _, distance = atBase(id)
					t.fail(
						string.format(
							"round %d: combatant %d is %.1f studs from its pad with %s HP",
							round,
							id,
							distance,
							tostring(damage:GetHealth(id))
						)
					)
				end
			end
		end

		-- One round: the survivor wanders off and gets hurt, then the loser is splatted. After the
		-- deciding round the duel ends (Ended turns respawns off again), so no intermission check.
		local function playRound(round: number, survivor: number, loser: number, deciding: boolean?)
			expectReset(round)
			task.wait(PlayerConfig.Respawn.SpawnProtection + 0.3) -- spawn protection blocks damage
			place(survivor, AWAY)
			local hurt = session:WaitFor(function(): boolean
				local result = damage:ApplyDamage({ VictimId = survivor, AttackerId = loser, Amount = 40, SourceKind = "Weapon" })
				return result.Applied > 0
			end, 2)
			t.expect(hurt).toBe(true)
			t.expect(damage:GetHealth(survivor) < damage:GetMaxHealth(survivor)).toBe(true)
			local _, away = atBase(survivor)
			t.expect(away > 40).toBe(true)
			local survivorSpawns = respawns[survivor] or 0
			damage:Kill(loser, "Weapon", survivor)
			-- The round ends on the next step: the survivor is re-spawned at once (the loser waits 2 s).
			t.expect(session:WaitFor(function(): boolean
				return (respawns[survivor] or 0) > survivorSpawns
			end, 1.5)).toBe(true)
			if not deciding then
				t.expect(respawn:IsEnabled()).toBe(true) -- intermission
			end
		end

		local function nextRoundStarts(): boolean
			return session:WaitFor(function(): boolean
				return not respawn:IsEnabled()
			end, 14)
		end

		playRound(1, a, b)
		t.expect(nextRoundStarts()).toBe(true)
		playRound(2, b, a)
		t.expect(nextRoundStarts()).toBe(true)
		playRound(3, a, b, true)
		t.expect(session:WaitFor(function(): boolean
			return #session.Results > 0
		end, 6)).toBe(true)
		local results = session.Results[1]
		t.expect(results.Winner).toEqual({ Kind = "Team", TeamId = 1, Reason = "Rounds won" })
		t.expect(results.ModeData.RoundWins).toEqual({ 2, 1 })
		t.expect(#results.ModeData.Rounds).toBe(3)
	end)

	t.it("TeamSize: a 1v1 Duel takes two of three bots, one per side", function()
		t.expect(session:Idle()).toBe(true)
		local ids = session:AddBots({ "SizeBot1", "SizeBot2", "SizeBot3" })
		table.sort(ids)
		session:Start({ ModeId = "Duel", MapId = "SpecArena", Duration = 60, TeamSize = 1, NoRewards = true })
		local inMatch: { number } = {}
		for _, id in ids do
			if matches:IsInMatch(id) then
				table.insert(inMatch, id)
			end
		end
		t.expect(inMatch).toEqual({ ids[1], ids[2] })
		t.expect(teams:GetTeam(ids[1]) ~= teams:GetTeam(ids[2])).toBe(true)
		t.expect(matches:GetMatchSettings().TeamSize).toBe(1)
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(matches:IsInMatch(ids[3])).toBe(false)
	end)

	t.it("Capture the Flag: a bot outside the roster cannot take a flag, a roster bot can", function()
		t.expect(session:Idle()).toBe(true)
		local ids = session:AddBots({ "FlagBot1", "FlagBot2", "FlagBot3" })
		table.sort(ids)
		session:Start({ ModeId = "CaptureTheFlag", MapId = "SpecArena", Duration = 60, TeamSize = 1, NoRewards = true })
		local outsider = ids[3]
		t.expect(matches:IsInMatch(outsider)).toBe(false)
		local side = teams:GetTeam(outsider)
		t.expect(side == 1 or side == 2).toBe(true) -- hostile to one flag, like a real spectator
		local teammate = if teams:GetTeam(ids[1]) == side then ids[1] else ids[2]
		t.expect(teams:GetTeam(teammate)).toBe(side)
		local enemyFlag = "Flag" .. tostring(3 - side)
		-- The bases come from SpecArena's FlagBase markers, not from the spawn-pad fallback.
		local activeMap = Workspace:FindFirstChild("ActiveMap")
		t.expect(activeMap).never.toBeNil()
		local bases = FlagSetup.find(activeMap :: Instance, { 1, 2 }, nil)
		t.expect(#bases).toBe(2)
		for _, base in bases do
			t.expect(base.Source).toBe("Marker")
			local flagHome = objectives:GetObjectiveState(base.ObjectiveId).HomePosition
			t.expect(Vector3.new(flagHome.X, 0, flagHome.Z)).toBeCloseTo(Vector3.new(base.Position.X, 0, base.Position.Z), 0.05)
		end
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(session:WaitAlive(ids, 5)).toBe(true)
		local state = objectives:GetObjectiveState(enemyFlag)
		t.expect(state).never.toBeNil()
		local home = state.HomePosition

		place(outsider, home)
		task.wait(0.6) -- a dozen 20 Hz rule ticks with the outsider standing on the flag
		t.expect(objectives:GetObjectiveState(enemyFlag).Status).toBe("Home")

		place(outsider, AWAY)
		place(teammate, home)
		t.expect(session:WaitFor(function(): boolean
			return objectives:GetObjectiveState(enemyFlag).CarrierId == teammate
		end, 2)).toBe(true)
	end)

	t.it("Gun Game: every bot holds its pre-match loadout again after the match", function()
		t.expect(session:Idle()).toBe(true)
		local ids = session:AddBots({ "LoadoutBot1", "LoadoutBot2" })
		local before: { [number]: any } = {}
		for _, id in ids do
			before[id] = weapons:GetLoadout(id)
			t.expect(before[id]).never.toBeNil()
		end
		session:Start({ ModeId = "GunGame", MapId = "SpecArena", Duration = 60, NoRewards = true })
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		for _, id in ids do
			local own = before[id]
			local other = if own.SpecialId == "InkTempest" then "TidalSlam" else "InkTempest"
			t.expect(weapons:Equip(id, { WeaponId = own.WeaponId, SubWeaponId = own.SubWeaponId, SpecialId = other })).toBe(true)
			t.expect(weapons:GetLoadout(id).SpecialId).toBe(other)
		end
		t.expect(matches:EndMatch("Chat 09B loadout spec")).toBe(true)
		t.expect(session:WaitFor(function(): boolean
			return session:Idle()
		end, 10)).toBe(true)
		for _, id in ids do
			t.expect(weapons:GetLoadout(id)).toEqual(before[id])
		end
	end)

	-- A special request that passes every check before the specials switch (fresh bot: Seq 1).
	local function trySpecial(id: number): (boolean, string?)
		local loadout = weapons:GetLoadout(id)
		return SpecialService:SubmitUse(id, {
			Seq = 1,
			SpecialId = if loadout ~= nil then loadout.SpecialId else "TidalSlam",
			ClientTime = Workspace:GetServerTimeNow(),
		})
	end

	t.it("SpecialsEnabled = false: SpecialService rejects a special as Disabled", function()
		t.expect(session:Idle()).toBe(true)
		local ids = session:AddBots({ "NoSpecialsA", "NoSpecialsB" })
		session:Start({ ModeId = "Dummy", MapId = "SpecArena", Duration = 60, SpecialsEnabled = false, NoRewards = true })
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(session:WaitAlive(ids, 5)).toBe(true)
		t.expect(matches:AreSpecialsEnabled()).toBe(false)
		local ok, reason = trySpecial(ids[1])
		t.expect(ok).toBe(false)
		t.expect(reason).toBe("Disabled")
	end)

	t.it("specials stay enabled in a normal match (the request fails later, not as Disabled)", function()
		t.expect(session:Idle()).toBe(true)
		local ids = session:AddBots({ "SpecialsA", "SpecialsB" })
		session:Start({ ModeId = "Dummy", MapId = "SpecArena", Duration = 60, NoRewards = true })
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(session:WaitAlive(ids, 5)).toBe(true)
		t.expect(matches:AreSpecialsEnabled()).toBe(true)
		local _, reason = trySpecial(ids[1])
		t.expect(reason).never.toBe("Disabled")
	end)

	t.it("the Studio player gets its saved loadout after a match, also one saved during it", function()
		local player = Players:GetPlayers()[1]
		if player == nil then
			return -- server-only playtest
		end
		t.expect(session:Idle()).toBe(true)
		local combatant = character:GetCombatantByPlayer(player)
		t.expect(combatant).never.toBeNil()
		local id = combatant.Id
		local original = InventoryService:GetLoadout(player)
		table.insert(cleanups, function()
			InventoryService:SetLoadout(player, original)
		end)
		local held = weapons:GetLoadout(id)
		local changed = {
			WeaponId = "InkAK",
			SubWeaponId = "InkGrenade",
			SpecialId = if original.SpecialId == "InkTempest" then "TidalSlam" else "InkTempest",
		}
		matches:SetPhaseDurations(LiveMatch.SHORT_PHASES)
		matches:StartMatch({ ModeId = "Dummy", MapId = "SpecArena", Duration = 30, NoRewards = true })
		t.expect(matches:IsInMatch(id)).toBe(true)
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect((InventoryService:SetLoadout(player, changed))).toBe(true)
		t.expect(weapons:GetLoadout(id)).toEqual(held) -- a saved loadout never changes weapons mid-match
		t.expect(matches:EndMatch("Chat 09B loadout spec")).toBe(true)
		t.expect(session:WaitFor(function(): boolean
			return session:Idle()
		end, 10)).toBe(true)
		t.expect(weapons:GetLoadout(id)).toEqual(changed)
	end)
end
