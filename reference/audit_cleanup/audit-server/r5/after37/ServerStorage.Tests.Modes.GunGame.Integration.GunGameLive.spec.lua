--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "GunGame/Integration" })

	On the LIVE services: ModeService registered Gun Game at boot; a real Gun Game on SpecArena
	between four real bots (free-for-all, own ink each): the mode equips the ladder through
	MatchService -> the live WeaponService (stand-ins for archetypes that are not implemented yet),
	real DamageService main-weapon splats climb the ladder (a bomb splat does not), the first bot
	through the ladder wins, and every bot holds its pre-match weapon again after the match.
	The roster is limited to the bots. Skipped in Edit mode. Restores every override it sets.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local GunGameConfig = require(ServerScriptService.Server.Modes.GunGameMode.GunGameConfig) -- (audit 2026-11-13, round 4: shared#37) server only
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local LiveMatch = require(script.Parent.Parent.Parent.TeamDeathmatch.Support.LiveMatch)
local TestKit = require(script.Parent.Parent.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	if not LiveMatch.available() then
		t.skip("Gun Game integration (needs a playtest: Server datamodel)", function() end)
		return
	end

	local session = LiveMatch.new()
	local services = session.Services
	local GunGameMode = require(ServerScriptService.Server.Modes.GunGameMode) :: any

	t.afterEach(function()
		session:Cleanup()
	end)

	t.it("ModeService registered Gun Game at boot, and SpecArena supports it", function()
		local definition = services.ModeService:Get("GunGame")
		t.expect(definition).never.toBeNil()
		t.expect(definition).toBe(GunGameMode)
		t.expect(definition.WeaponRules.Mode).toBe("Progression")
		t.expect(services.MapService:SupportsMode("SpecArena", "GunGame")).toBe(true)
	end)

	t.it("plays a Gun Game on SpecArena: live equips, real splats climb, the first through the ladder wins", function()
		t.expect(session:Idle()).toBe(true)
		local ids = session:AddBots({ "GunBotA", "GunBotB", "GunBotC", "GunBotD" })
		local climber, victims = ids[1], { ids[2], ids[3], ids[4] }
		local weapons = services.WeaponService
		local before: { [number]: string? } = {}
		for _, id in ids do
			local loadout = weapons:GetLoadout(id)
			before[id] = if loadout ~= nil then loadout.WeaponId else nil
		end
		session:Start({ ModeId = "GunGame", MapId = "SpecArena", Duration = 120 })
		t.expect(ReplicatedStorage:GetAttribute(Keys.MatchAttributes.ModeId)).toBe("GunGame")
		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(services.TeamService:GetTeam(climber)).toBe(0)
		t.expect(services.RespawnService:GetDelay()).toBe(GunGameConfig.RespawnDelay)
		t.expect(session:WaitAlive(ids, 5)).toBe(true)

		-- The mode equipped step 1 through MatchService -> WeaponService.
		local ladder = GunGameMode.ResolveLadder(nil)
		t.expect(ladder[1] ~= "").toBe(true)
		for _, id in ids do
			t.expect(weapons:GetLoadout(id).WeaponId).toBe(ladder[1])
		end

		local damage = services.DamageService
		local next = 0
		-- One splat of the next living victim by the climber (round robin, waiting for respawns).
		local function splat(sourceKind: string)
			for _ = 1, 40 do
				next = next % #victims + 1
				local victim = victims[next]
				if damage:IsAlive(victim) then
					damage:Kill(victim, sourceKind, climber)
					return
				end
				task.wait(0.1)
			end
			error("no living victim to splat")
		end

		splat("Bomb") -- a bomb splat does not climb
		splat("Weapon")
		splat("Weapon")
		t.expect(weapons:GetLoadout(climber).WeaponId).toBe(ladder[2])
		local needed = (#GunGameConfig.Ladder - 2) * GunGameConfig.KillsPerLevel + GunGameConfig.FinalLevelKills
		for _ = 1, needed do
			t.expect(services.MatchService:GetPhase()).toBe("Playing")
			splat("Weapon")
		end
		t.expect(session:WaitFor(function(): boolean
			return #session.Results > 0
		end, 6)).toBe(true)

		local results = session.Results[1]
		t.expect(results.ModeId).toBe("GunGame")
		t.expect(results.Winner).toEqual({ Kind = "Combatant", CombatantId = climber, Reason = "Ladder complete" })
		t.expect(results.Teams).toEqual({})
		t.expect(results.ModeData.Weapons).toEqual(ladder)
		local rows = LiveMatch.rowsById(results)
		t.expect(rows[climber].Score).toBe(#GunGameConfig.Ladder)
		t.expect(rows[climber].Kills).toBe(needed + 3)
		t.expect(results.ModeData.Standings[1].CombatantId).toBe(climber)
		t.expect(results.ModeData.Standings[1].Finished).toBe(true)

		t.expect(session:WaitFor(function(): boolean
			return session:Idle()
		end, 10)).toBe(true)
		-- Everyone holds its pre-match weapon again.
		for _, id in ids do
			if before[id] ~= nil then
				t.expect(weapons:GetLoadout(id).WeaponId).toBe(before[id])
			end
		end
	end)
end
