--!strict
--[[
	Damage/Integration/BotFlow — runs inside the game VM of a playtest through the DevBridge:
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Damage/Integration" })

	Proves on the LIVE services with a real bot combatant (CharacterService:RegisterBot, server-owned
	rig in Workspace.BotCharacters) next to the real Studio player: the first spawn on the bot's team
	pad ring slot facing the arena, SpawnProtected true then false, hits blocked while protected and
	by friendly-fire rules (TeamService:CanDamage), elimination through DamageService:Kill and the
	respawn after the delay with exactly one new model, a double elimination (player and bot splat
	each other in one step) with the victim burst credited through PaintService, sea death with kill
	credit and a kill volume without, and a bot removed during the respawn delay (nothing respawns,
	no model, no health state left). Skipped outside a running server.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local MapQuery = require(ReplicatedStorage.Shared.Maps.MapQuery)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Support.Live)

local Services = ServerScriptService.Server.Services

local STATE = CharacterState.Id
local PROTECTED = CharacterState.Modifier.SpawnProtected
local HEALTH = PlayerConfig.Health
local DELAY = 1 -- respawn delay used by these specs (the previous one is restored afterwards)

return function(t: TestKit.Context)
	if not Live.isLive() then
		t.skip("live bot spawn / damage / respawn flow (needs a running playtest)", function() end)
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
	local RespawnAdapter = (require :: any)(Services.RespawnService.Adapter)

	local player: Player? = Players:GetPlayers()[1]

	t.describe("a bot combatant (CharacterService:RegisterBot)", function()
		local recorder: Live.Recorder? = nil
		local bots: { number } = {}
		local botId = 0
		local previousDelay = PlayerConfig.Respawn.Time
		local previousEnabled = true
		local previousFriendlyFire = false

		local function record(): Live.Recorder
			return recorder :: Live.Recorder
		end

		local function playerId(): number
			local current = player
			local combatant = if current ~= nil then CharacterService:GetCombatantByPlayer(current) else nil
			if combatant == nil then
				error("the playtest has no player combatant", 0)
			end
			return combatant.Id
		end

		local function register(name: string, teamId: number?): number
			local bot = CharacterService:RegisterBot(name)
			table.insert(bots, bot.Id)
			record():Track(bot.Id)
			if teamId ~= nil and TeamService:GetTeam(bot.Id) ~= teamId then
				TeamService:SetTeam(bot.Id, teamId) -- before its first spawn (next Heartbeat)
			end
			return bot.Id
		end

		local function waitRespawns(id: number, count: number): boolean
			return Live.waitFor(function()
				return record():RespawnCount(id) >= count
			end)
		end

		local function waitUnprotected(id: number): boolean
			return Live.waitFor(function()
				return not CharacterService:HasModifier(id, PROTECTED)
			end, PlayerConfig.Respawn.SpawnProtection + 1)
		end

		-- Moves the bot's (server-owned) rig: anchored, with a movement-validation grace window.
		local function moveBot(id: number, rootCFrame: CFrame)
			MovementValidationService:GrantGrace(id, 3)
			local root = CharacterService:GetRootPart(id) :: BasePart
			root.Anchored = true
			root.AssemblyLinearVelocity = Vector3.zero
			local model = CharacterService:GetCharacter(id) :: Model
			model:PivotTo(rootCFrame)
		end

		t.beforeEach(function()
			previousDelay = RespawnService:GetDelay()
			previousEnabled = RespawnService:IsEnabled()
			previousFriendlyFire = TeamService:IsFriendlyFireEnabled()
			RespawnService:SetEnabled(true)
			RespawnService:SetDelay(DELAY)
			recorder = Live.recorder(CharacterService, DamageService, RespawnService)
			table.clear(bots)
			local current = player
			local human = if current ~= nil then CharacterService:GetCombatantByPlayer(current) else nil
			local enemyTeam: number? = nil
			if human ~= nil then
				record():Track(human.Id)
				Live.waitFor(function()
					return DamageService:IsAlive(human.Id) and not RespawnService:IsSpawning(human.Id)
				end)
				enemyTeam = if TeamService:GetTeam(human.Id) == 1 then 2 else 1
			end
			botId = register("DamageSpecBot", enemyTeam)
			waitRespawns(botId, 1)
		end)

		t.afterEach(function()
			record():Disconnect()
			for _, id in bots do
				CharacterService:UnregisterBot(id) -- unknown (already removed) ids are ignored
			end
			table.clear(bots)
			TeamService:SetFriendlyFire(previousFriendlyFire)
			local current = player
			local human = if current ~= nil then CharacterService:GetCombatantByPlayer(current) else nil
			if
				human ~= nil
				and not DamageService:IsAlive(human.Id)
				and not RespawnService:IsSpawning(human.Id)
				and RespawnService:GetRespawnTime(human.Id) == nil
			then
				RespawnService:SpawnNow(human.Id)
			end
			RespawnService:SetDelay(previousDelay)
			RespawnService:SetEnabled(previousEnabled)
		end)

		t.it("spawns on its team pad ring slot facing the arena, SpawnProtected then not", function()
			local id = botId
			t.expect(record():RespawnCount(id)).toBe(1)
			local spawned = record().Respawns[id][1]
			local expected = RespawnAdapter.rootCFrame(SpawnService:GetSpawnCFrame(id))
			local rootCFrame = spawned.RootCFrame :: CFrame
			t.expect(rootCFrame).never.toBeNil()
			t.expect(rootCFrame.Position).toBeCloseTo(expected.Position, 0.05)
			t.expect(rootCFrame.LookVector:Dot(expected.LookVector)).toBeGreaterThan(0.99)
			local pad = SpawnService:GetSpawnPad(id) :: BasePart
			t.expect(pad).toBe(SpawnService:GetTeamSpawnPad(TeamService:GetTeam(id)))
			local models = Live.characterModels(id)
			t.expect(#models).toBe(1)
			t.expect(models[1].Parent).toBe(Workspace:FindFirstChild(Keys.Instances.BotCharacters))
			local record = (CharacterService:GetCombatant(id) :: any).Record :: Instance
			t.expect(CharacterService:HasModifier(id, PROTECTED)).toBe(true)
			t.expect(record:GetAttribute(Keys.CombatantAttributes.SpawnProtected)).toBe(true)
			t.expect(DamageService:GetHealth(id)).toBe(HEALTH.Max)
			t.expect(record:GetAttribute(Keys.CombatantAttributes.HP)).toBe(HEALTH.Max)
			t.expect(waitUnprotected(id)).toBe(true)
			t.expect(os.clock() - spawned.At).toBeGreaterThan(PlayerConfig.Respawn.SpawnProtection - 0.2)
			t.expect(Live.waitFor(function()
				return record:GetAttribute(Keys.CombatantAttributes.SpawnProtected) == false
			end, 1)).toBe(true)
		end)

		t.it("blocks hits while protected and by friendly-fire rules, lands enemy hits", function()
			local id = botId
			local human = playerId()
			t.expect(TeamService:AreHostile(human, id)).toBe(true)
			local hit = { VictimId = id, AttackerId = human, Amount = 40, SourceKind = "Weapon", WeaponId = "Spec" }
			local immune = DamageService:ApplyDamage(hit)
			t.expect(immune.Blocked).toBe(true)
			t.expect(immune.Applied).toBe(0)
			t.expect(waitUnprotected(id)).toBe(true)
			t.expect(DamageService:ApplyDamage(hit).Applied).toBe(40)
			t.expect(DamageService:GetHealth(id)).toBe(HEALTH.Max - 40)

			-- A teammate of the bot: blocked without friendly fire, lands with it, never on itself.
			local mate = register("DamageSpecMate", TeamService:GetTeam(id))
			t.expect(waitRespawns(mate, 1)).toBe(true)
			t.expect(TeamService:GetTeam(mate)).toBe(TeamService:GetTeam(id))
			TeamService:SetFriendlyFire(false)
			local friendly = { VictimId = id, AttackerId = mate, Amount = 10, SourceKind = "Weapon" }
			t.expect(DamageService:ApplyDamage(friendly).Blocked).toBe(true)
			t.expect(DamageService:GetHealth(id)).toBe(HEALTH.Max - 40)
			TeamService:SetFriendlyFire(true)
			t.expect(DamageService:ApplyDamage(friendly).Applied).toBe(10)
			t.expect(DamageService:ApplyDamage({ VictimId = id, AttackerId = id, Amount = 10, SourceKind = "Weapon" }).Blocked).toBe(true)
			t.expect(DamageService:GetHealth(id)).toBe(HEALTH.Max - 50)
		end)

		t.it("dies through DamageService:Kill and respawns after the delay with one new model", function()
			local id = botId
			local first = CharacterService:GetCharacter(id)
			local killedAt = os.clock()
			DamageService:Kill(id, "System")
			t.expect(CharacterService:GetState(id)).toBe(STATE.Dead)
			t.expect(DamageService:IsAlive(id)).toBe(false)
			t.expect(RespawnService:GetRespawnTime(id)).toBeCloseTo(Workspace:GetServerTimeNow() + DELAY, 0.25)
			t.expect(waitRespawns(id, 2)).toBe(true)
			local spawned = record().Respawns[id][2]
			t.expect(spawned.At - killedAt).toBeGreaterThan(DELAY - 0.1)
			t.expect(CharacterService:GetCharacter(id)).never.toBe(first)
			t.expect((first :: Model).Parent).toBeNil()
			t.expect(#Live.characterModels(id)).toBe(1)
			t.expect(CharacterService:HasModifier(id, PROTECTED)).toBe(true)
			t.expect(DamageService:GetHealth(id)).toBe(HEALTH.Max)
			t.expect(waitUnprotected(id)).toBe(true)
			task.wait(DELAY)
			t.expect(record():RespawnCount(id)).toBe(2)
		end)

		t.it("handles the player and the bot splatting each other in one step (double elimination)", function()
			local id = botId
			local human = playerId()
			t.expect(waitUnprotected(id)).toBe(true)
			t.expect(waitUnprotected(human)).toBe(true)
			local bursts: { any } = {}
			local painted = PaintService.Painted:Connect(function(source: any)
				if source.Kind == "System" and (source.CombatantId == human or source.CombatantId == id) then
					table.insert(bursts, source)
				end
			end)
			local humanRespawns = record():RespawnCount(human)
			local first = DamageService:ApplyDamage({ VictimId = id, AttackerId = human, Amount = HEALTH.Max, SourceKind = "Weapon" }) -- wave H: 200 HP
			local second = DamageService:ApplyDamage({ VictimId = human, AttackerId = id, Amount = HEALTH.Max, SourceKind = "Weapon" })
			painted:Disconnect()
			t.expect(first.Killed).toBe(true)
			t.expect(second.Killed).toBe(true) -- a shot from a combatant that just died still lands
			t.expect(record().Eliminations[id][1].KillerId).toBe(human)
			t.expect(record().Eliminations[human][1].KillerId).toBe(id)
			-- Each victim burst is painted in its killer's ink and credited to the killer.
			t.expect(#bursts).toBe(2)
			t.expect(bursts[1].CombatantId).toBe(human)
			t.expect(bursts[1].OwnerId).toBe(TeamService:GetPaintOwnerId(human))
			t.expect(bursts[2].CombatantId).toBe(id)
			t.expect(waitRespawns(id, 2)).toBe(true)
			t.expect(Live.waitFor(function()
				return record():RespawnCount(human) > humanRespawns
			end)).toBe(true)
			task.wait(DELAY)
			t.expect(record():RespawnCount(id)).toBe(2)
			t.expect(record():RespawnCount(human)).toBe(humanRespawns + 1)
			t.expect(#Live.characterModels(id)).toBe(1)
			t.expect(#Live.characterModels(human)).toBe(1)
		end)

		t.it("splats the bot in the sea with kill credit, and in a kill volume without", function()
			local id = botId
			local human = playerId()
			local map = MapService:GetActiveMap() :: Model
			local center = (MapQuery.getBounds(map) :: any).Center
			t.expect(waitUnprotected(id)).toBe(true)
			t.expect(DamageService:ApplyDamage({ VictimId = id, AttackerId = human, Amount = 10, SourceKind = "Weapon" }).Applied).toBe(10)
			-- Far outside the map, below the sea plane: nothing solid underneath.
			local feetOffset = CharacterRig.GetFeetOffset()
			moveBot(id, CFrame.new(center.X + 1000, PlayerConfig.SeaDeath.Height - 10 + feetOffset, center.Z + 1000))
			t.expect(Live.waitFor(function()
				return record():EliminationCount(id) >= 1
			end, 3)).toBe(true)
			local sea = record().Eliminations[id][1]
			t.expect(sea.SourceKind).toBe("Environment")
			t.expect(sea.KillerId).toBe(human)
			t.expect(waitRespawns(id, 2)).toBe(true)

			local volume = MapQuery.getKillVolumes(map)[1]
			moveBot(id, CFrame.new(volume.Position + Vector3.new(0, feetOffset, 0)))
			t.expect(Live.waitFor(function()
				return record():EliminationCount(id) >= 2
			end, 3)).toBe(true)
			local drop = record().Eliminations[id][2]
			t.expect(drop.SourceKind).toBe("Environment")
			t.expect(drop.KillerId).toBeNil() -- a new life starts with a clean attacker history
			t.expect(waitRespawns(id, 3)).toBe(true)
			t.expect(#Live.characterModels(id)).toBe(1)
		end)

		t.it("forgets a bot removed during the respawn delay: no spawn, no model, no health state", function()
			local id = botId
			DamageService:Kill(id, "System")
			t.expect(RespawnService:GetRespawnTime(id)).never.toBeNil()
			CharacterService:UnregisterBot(id)
			t.expect(CharacterService:GetCombatant(id)).toBeNil()
			t.expect(RespawnService:GetRespawnTime(id)).toBeNil()
			t.expect(DamageService:IsAlive(id)).toBe(false)
			t.expect(DamageService:GetHealth(id)).toBe(0)
			task.wait(DELAY + 1)
			t.expect(record():RespawnCount(id)).toBe(1) -- the first spawn only
			t.expect(#Live.characterModels(id)).toBe(0)
			t.expect(RespawnService:IsSpawning(id)).toBe(false)
			local records = ReplicatedStorage:FindFirstChild(Keys.Instances.CombatantsFolder)
			t.expect(records).never.toBeNil()
			t.expect((records :: Instance):FindFirstChild(tostring(id))).toBeNil()
		end)
	end)
end
