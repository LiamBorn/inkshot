--!strict
--[[
	Damage/Integration/SpawnFlow — runs inside the game VM of a playtest through the DevBridge:
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Damage/Integration" })

	Proves on the LIVE services, with the real CharacterService and the real Studio player: the
	session-only CharacterAutoLoads switch and the boot spawn on the TestArena team pad (not the
	template SpawnLocation), the sea / kill-volume queries against Workspace.ActiveMap, the Net layer
	dropping a client that fires the damage remotes, a respawn on the ring slot facing the arena with
	SpawnProtected true then false, damage blocked while protected then regenerated, elimination
	through DamageService:Kill and the respawn after the delay with one new character, coalesced
	SpawnNow bursts that never show two characters, and a lost character (root out of the world)
	coming back without an elimination. Bots: BotFlow.spec. Skipped outside a running server.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Support.Live)

local Services = ServerScriptService.Server.Services

local STATE = CharacterState.Id
local PROTECTED = CharacterState.Modifier.SpawnProtected
local ATTR = Keys.CombatantAttributes
local HEALTH = PlayerConfig.Health
local DELAY = 1 -- respawn delay used by these specs (the previous one is restored afterwards)

return function(t: TestKit.Context)
	if not Live.isLive() then
		t.skip("live damage / spawn / respawn services (needs a running playtest)", function() end)
		return
	end

	local DamageService = (require :: any)(Services.DamageService)
	local SpawnService = (require :: any)(Services.SpawnService)
	local RespawnService = (require :: any)(Services.RespawnService)
	local MapService = (require :: any)(Services.MapService)
	local CharacterService = (require :: any)(Services.CharacterService)
	local TeamService = (require :: any)(Services.TeamService)
	local MovementValidationService = (require :: any)(Services.MovementValidationService)
	local PaintService = (require :: any)(Services.PaintService)
	local SecurityService = (require :: any)(Services.SecurityService)
	local Net = (require :: any)(ReplicatedStorage.Shared.Networking.Net)
	local DamageAdapter = (require :: any)(Services.DamageService.Adapter)
	local RespawnAdapter = (require :: any)(Services.RespawnService.Adapter)

	local player: Player? = Players:GetPlayers()[1]

	-- The Studio player's CombatantId (errors, failing the test, when there is none).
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

	local function recordOf(id: number): Instance
		return (CharacterService:GetCombatant(id) :: any).Record
	end

	-- Where a spawn of `id` puts the root now: the FEET spawn point raised to the root centre.
	local function expectedRoot(id: number): CFrame
		return RespawnAdapter.rootCFrame(SpawnService:GetSpawnCFrame(id))
	end

	local function waitUnprotected(id: number): boolean
		return Live.waitFor(function()
			return not CharacterService:HasModifier(id, PROTECTED)
		end, PlayerConfig.Respawn.SpawnProtection + 1)
	end

	t.describe("live services", function()
		t.it("booted on the active map: pads, barriers, CharacterAutoLoads off for the session", function()
			local map = MapService:GetActiveMap()
			t.expect(map).never.toBeNil()
			for _, teamId in { 1, 2 } do
				local pad = SpawnService:GetTeamSpawnPad(teamId)
				t.expect(pad).never.toBeNil()
				t.expect((pad :: Instance):IsDescendantOf(map)).toBe(true)
			end
			t.expect(#SpawnService:GetSpawnBarriers()).toBe(2)
			t.expect(Players.CharacterAutoLoads).toBe(false)
		end)

		t.it("probes the live map for kill volumes and solid ground", function()
			local env = DamageAdapter.live({
				CharacterService = CharacterService,
				TeamService = TeamService,
				MapService = MapService,
				MovementValidationService = MovementValidationService,
				PaintService = PaintService,
			}, {})
			local map = MapService:GetActiveMap() :: Model
			local bounds = MapQuery.getBounds(map)
			t.expect(bounds).never.toBeNil()
			local center = (bounds :: any).Center
			local probe = PlayerConfig.SeaDeath.GroundProbeLength
			-- Above open floor: ground. Far outside the map: open sea.
			t.expect(env.HasGroundBelow(Vector3.new(center.X + 30, 2, center.Z + 30), probe)).toBe(true)
			t.expect(env.HasGroundBelow(Vector3.new(center.X + 1000, -3, center.Z + 1000), probe)).toBe(false)
			local volumes = MapQuery.getKillVolumes(map)
			t.expect(#volumes).toBeGreaterThan(0)
			t.expect(env.IsInKillVolume(volumes[1].Position)).toBe(true)
			t.expect(env.IsInKillVolume(Vector3.new(center.X, 2, center.Z))).toBe(false)
		end)

		t.it("drops a client firing the damage remotes (live Net + SecurityService)", function()
			local current = player
			if current == nil then
				return
			end
			local before = SecurityService:GetViolationCount(current, "Net.Direction")
			for _, name in { "DamageTaken", "CombatFeedback", "CombatantEliminated" } do
				Net.Server._Dispatch(current, name, { VictimId = 1, Amount = 100, Killed = true })
			end
			t.expect(SecurityService:GetViolationCount(current, "Net.Direction")).toBe(before + 3)
		end)
	end)

	t.describe("the Studio player (real CharacterService)", function()
		local recorder: Live.Recorder? = nil
		local previousDelay = PlayerConfig.Respawn.Time
		local previousEnabled = true

		local function record(): Live.Recorder
			return recorder :: Live.Recorder
		end

		-- Waits for the next Respawned of `id` after `count` earlier ones; returns that record.
		local function nextRespawn(id: number, count: number): Live.SpawnRecord?
			Live.waitFor(function()
				return record():RespawnCount(id) > count
			end)
			return record().Respawns[id][count + 1]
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
				-- Start alive (a failed test may have left the player dead or spawning).
				Live.waitFor(function()
					return DamageService:IsAlive(combatant.Id) and not RespawnService:IsSpawning(combatant.Id)
				end)
			end
		end)

		t.afterEach(function()
			record():Disconnect()
			local current = player
			local combatant = if current ~= nil then CharacterService:GetCombatantByPlayer(current) else nil
			if
				combatant ~= nil
				and not DamageService:IsAlive(combatant.Id)
				and not RespawnService:IsSpawning(combatant.Id)
				and RespawnService:GetRespawnTime(combatant.Id) == nil
			then
				RespawnService:SpawnNow(combatant.Id) -- never leave the Studio player without a character
			end
			RespawnService:SetDelay(previousDelay)
			RespawnService:SetEnabled(previousEnabled)
		end)

		t.it("got its first character on its team pad, not at the template SpawnLocation", function()
			local id = playerId()
			t.expect(DamageService:IsAlive(id)).toBe(true)
			local pad = SpawnService:GetSpawnPad(id)
			t.expect(pad).never.toBeNil()
			t.expect((pad :: BasePart):IsDescendantOf(MapService:GetActiveMap())).toBe(true)
			local root = CharacterService:GetRootPart(id) :: BasePart
			t.expect(root).never.toBeNil()
			local offset = root.Position - (pad :: BasePart).Position
			t.expect(Vector3.new(offset.X, 0, offset.Z).Magnitude).toBeLessThan(PlayerConfig.SpawnBarrierRadius)
			local stash = ServerStorage:FindFirstChild("TemplateStash")
			local template = if stash ~= nil then stash:FindFirstChild("SpawnLocation") else nil
			if template ~= nil and template:IsA("BasePart") then
				local away = root.Position - template.Position
				t.expect(Vector3.new(away.X, 0, away.Z).Magnitude).toBeGreaterThan(PlayerConfig.SpawnBarrierRadius)
			end
			t.expect(#Live.characterModels(id)).toBe(1)
		end)

		t.it("respawns on its ring slot facing the arena, SpawnProtected for the protection time", function()
			local id = playerId()
			local old = CharacterService:GetCharacter(id)
			local count = record():RespawnCount(id)
			RespawnService:SpawnNow(id)
			local spawned = nextRespawn(id, count)
			t.expect(spawned).never.toBeNil()
			local rootCFrame = (spawned :: Live.SpawnRecord).RootCFrame :: CFrame
			local expected = expectedRoot(id)
			t.expect(rootCFrame.Position).toBeCloseTo(expected.Position, 0.05)
			t.expect(rootCFrame.LookVector:Dot(expected.LookVector)).toBeGreaterThan(0.99)
			t.expect(CharacterService:GetCharacter(id)).never.toBe(old)
			t.expect(#Live.characterModels(id)).toBe(1)
			t.expect(CharacterService:HasModifier(id, PROTECTED)).toBe(true)
			-- CharacterService mirrors the modifier to the record for clients (HUD ring, puppet flash).
			t.expect(recordOf(id):GetAttribute(ATTR.SpawnProtected)).toBe(true)
			t.expect(DamageService:GetHealth(id)).toBe(HEALTH.Max)
			t.expect(recordOf(id):GetAttribute(ATTR.HP)).toBe(HEALTH.Max)
			t.expect(recordOf(id):GetAttribute(ATTR.Alive)).toBe(true)
			t.expect(waitUnprotected(id)).toBe(true)
			t.expect(os.clock() - (spawned :: Live.SpawnRecord).At).toBeGreaterThan(PlayerConfig.Respawn.SpawnProtection - 0.2)
			t.expect(Live.waitFor(function()
				return recordOf(id):GetAttribute(ATTR.SpawnProtected) == false
			end, 1)).toBe(true)
		end)

		t.it("blocks damage while protected, then takes it and regenerates", function()
			local id = playerId()
			local count = record():RespawnCount(id)
			RespawnService:SpawnNow(id)
			t.expect(nextRespawn(id, count)).never.toBeNil()
			local hit = { VictimId = id, Amount = 30, SourceKind = "System" }
			local blocked = DamageService:ApplyDamage(hit)
			t.expect(blocked.Blocked).toBe(true)
			t.expect(blocked.Applied).toBe(0)
			t.expect(DamageService:GetHealth(id)).toBe(HEALTH.Max)
			t.expect(waitUnprotected(id)).toBe(true)
			local result = DamageService:ApplyDamage(hit)
			t.expect(result.Applied).toBe(30)
			t.expect(DamageService:GetHealth(id)).toBe(HEALTH.Max - 30)
			t.expect(recordOf(id):GetAttribute(ATTR.HP)).toBe(HEALTH.Max - 30)
			local damagedAt = os.clock()
			task.wait(HEALTH.RegenDelay * 0.5)
			t.expect(DamageService:GetHealth(id)).toBe(HEALTH.Max - 30) -- no regen before RegenDelay
			t.expect(Live.waitFor(function()
				return DamageService:GetHealth(id) >= HEALTH.Max
			end, HEALTH.RegenDelay + 30 / HEALTH.RegenRate + 1)).toBe(true)
			t.expect(os.clock() - damagedAt).toBeGreaterThan(HEALTH.RegenDelay + 30 / HEALTH.RegenRate - 0.3)
			t.expect(recordOf(id):GetAttribute(ATTR.HP)).toBe(HEALTH.Max)
		end)

		t.it("dies through DamageService:Kill and respawns after the delay with one new character", function()
			local id = playerId()
			local first = CharacterService:GetCharacter(id)
			local count = record():RespawnCount(id)
			local killedAt = os.clock()
			DamageService:Kill(id, "System")
			t.expect(CharacterService:GetState(id)).toBe(STATE.Dead)
			t.expect(DamageService:IsAlive(id)).toBe(false)
			t.expect(recordOf(id):GetAttribute(ATTR.HP)).toBe(0)
			t.expect(recordOf(id):GetAttribute(ATTR.Alive)).toBe(false)
			t.expect(record():EliminationCount(id)).toBe(1)
			t.expect(record().Eliminations[id][1].SourceKind).toBe("System")
			local respawnAt = RespawnService:GetRespawnTime(id)
			t.expect(respawnAt).toBeCloseTo(Workspace:GetServerTimeNow() + DELAY, 0.25)
			t.expect(recordOf(id):GetAttribute(ATTR.RespawnAt)).toBe(respawnAt)

			local spawned = nextRespawn(id, count)
			t.expect(spawned).never.toBeNil()
			t.expect((spawned :: Live.SpawnRecord).At - killedAt).toBeGreaterThan(DELAY - 0.1)
			t.expect(CharacterService:GetCharacter(id)).never.toBe(first)
			t.expect((first :: Model).Parent).toBeNil()
			t.expect(#Live.characterModels(id)).toBe(1)
			t.expect(CharacterService:GetState(id)).never.toBe(STATE.Dead)
			t.expect(CharacterService:HasModifier(id, PROTECTED)).toBe(true)
			t.expect(DamageService:GetHealth(id)).toBe(HEALTH.Max)
			t.expect(recordOf(id):GetAttribute(ATTR.RespawnAt)).toBeNil()
			t.expect(waitUnprotected(id)).toBe(true)
			t.expect(record():RespawnCount(id)).toBe(count + 1)
		end)

		t.it("coalesces a burst of SpawnNow calls and never shows two characters", function()
			local id = playerId()
			local characters = record().Characters[id]
			local count = record():RespawnCount(id)
			local most = 0
			local sampler = RunService.Heartbeat:Connect(function()
				most = math.max(most, #Live.characterModels(id))
			end)
			for _ = 1, 3 do
				RespawnService:SpawnNow(id)
			end
			local settled = Live.waitFor(function()
				return record():RespawnCount(id) > count and not RespawnService:IsSpawning(id)
			end)
			task.wait(0.5)
			sampler:Disconnect()
			t.expect(settled).toBe(true)
			local spawns = record():RespawnCount(id) - count
			t.expect(spawns).toBeLessThanOrEqual(3)
			t.expect(record().Characters[id] - characters).toBe(spawns)
			t.expect(most).toBe(1)
			t.expect(#Live.characterModels(id)).toBe(1)
		end)

		t.it("brings back a player whose character left the world, without an elimination", function()
			local id = playerId()
			local count = record():RespawnCount(id)
			local root = CharacterService:GetRootPart(id) :: BasePart
			root:Destroy() -- what Workspace.FallenPartsDestroyHeight does to a falling root
			t.expect(Live.waitFor(function()
				return CharacterService:GetState(id) == STATE.None
			end, 2)).toBe(true)
			t.expect(RespawnService:GetRespawnTime(id)).never.toBeNil()
			t.expect(nextRespawn(id, count)).never.toBeNil()
			t.expect(record():EliminationCount(id)).toBe(0)
			t.expect(DamageService:IsAlive(id)).toBe(true)
			t.expect(#Live.characterModels(id)).toBe(1)
		end)
	end)
end
