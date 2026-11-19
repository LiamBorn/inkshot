--!strict
--[[
	Integration (playtest, Server datamodel, through the DevBridge):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "FreeForAll/Integration" })

	On the LIVE services: ModeService registered Free-for-all at boot; a real short free-for-all on
	SpecArena between three real CharacterService bots gives each bot TeamId 0 and its own paint
	owner (TeamService), so ink painted by one bot through PaintService is friendly only to that bot
	and hostile to the others; the mode's respawn/spawn rules apply (3 s, FarthestFromEnemies); real
	DamageService eliminations score, and the first bot to the splat limit wins.
	The roster is limited to the bots. Skipped in Edit mode. Restores every override it sets.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local LiveMatch = require(script.Parent.Parent.Parent.TeamDeathmatch.Support.LiveMatch)
local TestKit = require(script.Parent.Parent.Parent.Parent.Parent.DevTools.TestKit)

return function(t: TestKit.Context)
	if not LiveMatch.available() then
		t.skip("Free-for-all integration (needs a playtest: Server datamodel)", function() end)
		return
	end

	local session = LiveMatch.new()
	local services = session.Services

	t.afterEach(function()
		session:Cleanup()
	end)

	t.it("ModeService registered Free-for-all at boot, and SpecArena supports it", function()
		local definition = services.ModeService:Get("FreeForAll")
		t.expect(definition).never.toBeNil()
		t.expect(definition).toBe(require(ServerScriptService.Server.Modes.FreeForAllMode))
		t.expect(definition.TeamType).toBe("FreeForAll")
		t.expect(services.MapService:SupportsMode("SpecArena", "FreeForAll")).toBe(true)
	end)

	t.it("plays a short free-for-all on SpecArena: own ink per bot, live rules, the first to the limit wins", function()
		t.expect(session:Idle()).toBe(true)
		local ids = session:AddBots({ "FfaBotA", "FfaBotB", "FfaBotC" })
		session:Start({ ModeId = "FreeForAll", MapId = "SpecArena", Duration = 60, ScoreLimit = 2 })
		t.expect(ReplicatedStorage:GetAttribute(Keys.MatchAttributes.ModeId)).toBe("FreeForAll")

		-- Every bot: TeamId 0, its own paint owner (replicated), hostile to the others.
		local teams = services.TeamService
		local owners: { [number]: number } = {}
		local ownersFolder = ReplicatedStorage:FindFirstChild(Keys.Instances.PaintOwnersFolder)
		for _, id in ids do
			t.expect(teams:GetTeam(id)).toBe(0)
			local owner = teams:GetPaintOwnerId(id)
			t.expect(owner > 0).toBe(true)
			for _, other in owners do
				t.expect(other).never.toBe(owner)
			end
			owners[id] = owner
			t.expect(ownersFolder ~= nil and ownersFolder:FindFirstChild(tostring(owner)) ~= nil).toBe(true)
		end
		local a, b, c = ids[1], ids[2], ids[3]
		t.expect(teams:AreHostile(a, b)).toBe(true)
		t.expect(teams:GetInkRelation(a, owners[a])).toBe("Friendly")
		t.expect(teams:GetInkRelation(b, owners[a])).toBe("Hostile")
		t.expect(teams:GetInkRelation(c, owners[a])).toBe("Hostile")

		t.expect(session:WaitPhase("Playing", 5)).toBe(true)
		t.expect(services.RespawnService:GetDelay()).toBe(3)
		t.expect(services.SpawnService:GetRules()).toEqual({ Strategy = "FarthestFromEnemies", DropHeight = 18 })
		t.expect(session:WaitAlive(ids, 5)).toBe(true)

		-- A paints the largest scoreable floor: the live grid owner there is A's own owner id.
		local floor: any = nil
		for _, surface: any in services.TurfGridService:GetSurfaces() do
			if surface.Scoreable and surface.Kind == "Floor" and (floor == nil or surface.SizeU * surface.SizeV > floor.SizeU * floor.SizeV) then
				floor = surface
			end
		end
		t.expect(floor).never.toBeNil()
		local position = floor.Frame:PointToWorldSpace(Vector3.new(floor.SizeU * 0.3, floor.SizeV * 0.3, 0))
		local painted = services.PaintService:Paint(
			{ OwnerId = owners[a], CombatantId = a, Kind = "System" },
			{ Position = position, Radius = 8, Normal = floor.Normal }
		)
		t.expect(painted.CellsClaimed > 0).toBe(true)
		local sample = services.TurfGridService:GetOwnerAt(position, floor.Normal, 2)
		t.expect(sample.OwnerId).toBe(owners[a])
		t.expect(teams:GetInkRelation(a, sample.OwnerId)).toBe("Friendly")
		t.expect(teams:GetInkRelation(b, sample.OwnerId)).toBe("Hostile")

		local damage = services.DamageService
		damage:Kill(b, "Weapon", a)
		damage:Kill(c, "Weapon", b) -- B scores once
		t.expect(services.MatchService:GetPhase()).toBe("Playing")
		damage:Kill(c, "Weapon", a) -- C is already down: nothing happens
		t.expect(services.MatchService:GetPhase()).toBe("Playing")
		t.expect(session:WaitAlive({ c }, 7)).toBe(true)
		damage:Kill(c, "Weapon", a) -- A's second splat reaches the limit
		t.expect(session:WaitFor(function(): boolean
			return #session.Results > 0
		end, 6)).toBe(true)

		local results = session.Results[1]
		t.expect(results.ModeId).toBe("FreeForAll")
		t.expect(results.Winner).toEqual({ Kind = "Combatant", CombatantId = a, Reason = "Score limit" })
		t.expect(results.Teams).toEqual({})
		local rows = LiveMatch.rowsById(results)
		t.expect(rows[a].TeamId).toBe(0)
		t.expect(rows[a].Score).toBe(2)
		t.expect(rows[a].Kills).toBe(2)
		t.expect(rows[b].Score).toBe(1)
		t.expect(rows[c].Deaths).toBe(2)
		t.expect(rows[a].Medals).toContain("MVP")
		t.expect(results.ModeData.Standings[1].CombatantId).toBe(a)
		t.expect(session:WaitFor(function(): boolean
			return session:Idle()
		end, 10)).toBe(true)
		-- Back in the lobby TeamService returns to the default two teams.
		t.expect(teams:GetTeam(a) ~= 0).toBe(true)
	end)
end
