--!strict
--[[
	Damage/Integration/SafeSpawnLive — (Chat 46) safe spawns on the LIVE services with the real Studio player, run
	inside the game VM of a playtest through the DevBridge:
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Damage/Integration/SafeSpawnLive" })

	  1. the client-area step: SpawnNow of the player (the path a deploy takes: MatchService:AddParticipant ->
	     RespawnService:SpawnNow) completes promptly, on its spawn point (the client already has the map);
	  2. a forced early fall inside the grace: right after that spawn the server drops the character below the sea far
	     from the map (what a client without the floor does): no splat (no Eliminated, no CombatantEliminated, no death),
	     the player is put back on its spawn (a new character at the spawn point, GetPutBacks 1, Respawned);
	  3. control: the same drop once the fall guard's windows have passed is an ordinary sea splat (Environment, nobody
	     credited) and the player respawns after the delay.
	The rotation is paused by RunTests (classic idle MatchService); respawns enabled with a 1 s delay, restored after.
	Skipped outside a running server.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Support.Live)

local Services = ServerScriptService.Server.Services

local GUARD = PlayerConfig.Respawn.FallGuard
local AREA = PlayerConfig.Respawn.ClientArea
local SEA = PlayerConfig.SeaDeath
local DELAY = 1 -- respawn delay used here (the previous one is restored afterwards)

return function(t: TestKit.Context)
	if not Live.isLive() then
		t.skip("live safe spawns (needs a running playtest)", function() end)
		return
	end

	local DamageService = (require :: any)(Services.DamageService)
	local SpawnService = (require :: any)(Services.SpawnService)
	local RespawnService = (require :: any)(Services.RespawnService)
	local CharacterService = (require :: any)(Services.CharacterService)
	local MovementValidationService = (require :: any)(Services.MovementValidationService)
	local RespawnAdapter = (require :: any)(Services.RespawnService.Adapter)

	local player: Player? = Players:GetPlayers()[1]
	local recorder: Live.Recorder? = nil
	local previousDelay = PlayerConfig.Respawn.Time
	local previousEnabled = true

	local function record(): Live.Recorder
		return recorder :: Live.Recorder
	end

	local function playerId(): number
		local current = player
		if current == nil then
			error("no player in the playtest", 0)
		end
		local combatant = CharacterService:GetCombatantByPlayer(current)
		if combatant == nil then
			error("the Studio player has no combatant", 0)
		end
		return combatant.Id
	end

	local function nextRespawn(id: number, count: number, timeout: number?): Live.SpawnRecord?
		Live.waitFor(function()
			return record():RespawnCount(id) > count
		end, timeout)
		return record().Respawns[id][count + 1]
	end

	-- What a client without the floor does to its character, made deterministic on the server: the root (anchored, so
	-- server-owned while it hangs there) far outside the map, below the sea.
	local function drop(id: number)
		local root = CharacterService:GetRootPart(id) :: BasePart
		local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
		local origin = if map ~= nil and map:IsA("Model") then map:GetPivot().Position else Vector3.zero
		MovementValidationService:GrantGrace(id, 3)
		root.Anchored = true
		root.CFrame = CFrame.new(origin.X + 2000, SEA.Height - 30, origin.Z + 2000)
	end

	t.beforeEach(function()
		previousDelay = RespawnService:GetDelay()
		previousEnabled = RespawnService:IsEnabled()
		RespawnService:SetEnabled(true)
		RespawnService:SetDelay(DELAY)
		recorder = Live.recorder(CharacterService, DamageService, RespawnService)
		local current = player
		local combatant = if current ~= nil then CharacterService:GetCombatantByPlayer(current) else nil
		if combatant ~= nil then
			record():Track(combatant.Id)
			local id = combatant.Id
			Live.waitFor(function()
				return DamageService:IsAlive(id) and not RespawnService:IsSpawning(id)
			end)
		end
	end)

	t.afterEach(function()
		record():Disconnect()
		local current = player
		local combatant = if current ~= nil then CharacterService:GetCombatantByPlayer(current) else nil
		if combatant ~= nil then
			local root = CharacterService:GetRootPart(combatant.Id)
			if root ~= nil and root.Anchored then
				root.Anchored = false
			end
			Live.waitFor(function()
				return DamageService:IsAlive(combatant.Id) or RespawnService:GetRespawnTime(combatant.Id) ~= nil
			end, 3)
			if
				not DamageService:IsAlive(combatant.Id)
				and not RespawnService:IsSpawning(combatant.Id)
				and RespawnService:GetRespawnTime(combatant.Id) == nil
			then
				RespawnService:SpawnNow(combatant.Id) -- never leave the Studio player without a character
			end
			Live.waitFor(function()
				return DamageService:IsAlive(combatant.Id) and not RespawnService:IsSpawning(combatant.Id)
			end)
		end
		RespawnService:SetDelay(previousDelay)
		RespawnService:SetEnabled(previousEnabled)
	end)

	t.it("spawns the player promptly on its spawn point (the client already has the map)", function()
		local id = playerId()
		local count = record():RespawnCount(id)
		local started = os.clock()
		RespawnService:SpawnNow(id)
		local spawned = nextRespawn(id, count)
		t.expect(spawned).never.toBeNil()
		local took = (spawned :: Live.SpawnRecord).At - started
		-- far below the bound of the client-area step (MapWait + StreamTimeout): nothing was held
		t.expect(took).toBeLessThan(AREA.StreamTimeout)
		local expected = RespawnAdapter.rootCFrame(SpawnService:GetSpawnCFrame(id))
		t.expect(((spawned :: Live.SpawnRecord).RootCFrame :: CFrame).Position).toBeCloseTo(expected.Position, 0.05)
		t.expect(#Live.characterModels(id)).toBe(1)
		print(string.format("[SafeSpawnLive] SpawnNow -> Respawned in %.3f s", took))
	end)

	t.it("puts the player back on its spawn when it falls into the sea right after spawning: no splat", function()
		local id = playerId()
		local count = record():RespawnCount(id)
		RespawnService:SpawnNow(id)
		t.expect(nextRespawn(id, count)).never.toBeNil()
		local first = CharacterService:GetCharacter(id)
		local deathsBefore = record():EliminationCount(id)
		local health = DamageService:GetHealth(id)
		drop(id)
		local back = nextRespawn(id, count + 1, 6)
		t.expect(back).never.toBeNil()
		-- no Eliminated = no CombatantEliminated (kill feed), no K / D, no respawn timer: DamageModel announces both together
		t.expect(record():EliminationCount(id)).toBe(deathsBefore)
		t.expect(DamageService:IsAlive(id)).toBe(true)
		t.expect(DamageService:GetHealth(id)).toBe(health)
		t.expect(RespawnService:GetPutBacks(id)).toBe(1)
		t.expect(CharacterService:GetCharacter(id)).never.toBe(first)
		t.expect(#Live.characterModels(id)).toBe(1)
		local expected = RespawnAdapter.rootCFrame(SpawnService:GetSpawnCFrame(id))
		t.expect(((back :: Live.SpawnRecord).RootCFrame :: CFrame).Position).toBeCloseTo(expected.Position, 0.05)
		-- the new character is not in the sea: nothing else happens
		task.wait(0.5)
		t.expect(record():EliminationCount(id)).toBe(deathsBefore)
		t.expect(RespawnService:GetPutBacks(id)).toBe(1)
	end)

	t.it("splats a fall after the guard's windows as usual (the sea, nobody credited)", function()
		local id = playerId()
		local count = record():RespawnCount(id)
		RespawnService:SpawnNow(id)
		local spawned = nextRespawn(id, count)
		t.expect(spawned).never.toBeNil()
		-- past Grace even when the spawn never landed (UnlandedGrace)
		task.wait(math.max(GUARD.Grace, GUARD.UnlandedGrace) + 0.3)
		local deathsBefore = record():EliminationCount(id)
		drop(id)
		t.expect(Live.waitFor(function()
			return record():EliminationCount(id) > deathsBefore
		end, 3)).toBe(true)
		local event = record().Eliminations[id][deathsBefore + 1]
		t.expect(event.SourceKind).toBe("Environment")
		t.expect(event.KillerId).toBeNil()
		t.expect(RespawnService:GetPutBacks(id)).toBe(0)
		t.expect(nextRespawn(id, count + 1, DELAY + 6)).never.toBeNil()
		t.expect(DamageService:IsAlive(id)).toBe(true)
	end)
end
