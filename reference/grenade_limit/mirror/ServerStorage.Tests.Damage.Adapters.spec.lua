--!strict
-- Damage/Adapters — the live Environments of DamageService, SpawnService and RespawnService: queries
-- forwarded to the real services (errors surface to the caller), the required signals, the isolated
-- side effects (victim burst, remotes: logged and throttled, never raised), the feet <-> root-centre
-- conversions (CharacterRig), the active-map queries, the match rules read from the replicated match
-- attributes, and the test override hooks. Also the unit declarations (names, dependencies).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local DamageFakes = require(script.Parent.Support.DamageFakes)

local Services = ServerScriptService.Server.Services
local DamageAdapter = require(Services.DamageService.Adapter)
local SpawnAdapter = require(Services.SpawnService.Adapter)
local RespawnAdapter = require(Services.RespawnService.Adapter)

local STATE = CharacterState.Id
local MATCH = Keys.MatchAttributes
local FEET_OFFSET = CharacterRig.GetFeetOffset()

local function count(lines: { string }, text: string): number
	local found = 0
	for _, line in lines do
		if string.find(line, text, 1, true) then
			found += 1
		end
	end
	return found
end

local function recordingNet(): (any, { any })
	local sent: { any } = {}
	local net = {
		FireAll = function(name: string, payload: any): boolean
			table.insert(sent, { Name = name, Payload = payload })
			return true
		end,
		Fire = function(name: string, player: any, payload: any): boolean
			table.insert(sent, { Name = name, Player = player, Payload = payload })
			return true
		end,
	}
	return net, sent
end

-- A CharacterService stand-in: the signals the adapters require, nobody registered, plus `methods`.
local function fakeCharacters(methods: { [string]: any }?): any
	local service: any = {
		CombatantAdded = Signal.new(),
		CombatantRemoving = Signal.new(),
		CharacterSpawned = Signal.new(),
		StateChanged = Signal.new(),
		GetCombatant = function(_self: any, _id: number): any
			return nil
		end,
		GetCombatants = function(_self: any): { any }
			return {}
		end,
		GetState = function(_self: any, _id: number): number
			return STATE.None
		end,
		GetRootPart = function(_self: any, _id: number): BasePart?
			return nil
		end,
	}
	local extra: { [string]: any } = methods or {}
	for name, value in extra do
		service[name] = value
	end
	return service
end

local function damageEnv(services: { [string]: any }, options: { [string]: any }?): any
	local merged: { [string]: any } = {
		CharacterService = fakeCharacters(),
		TeamService = {},
		MapService = {},
		MovementValidationService = {},
		PaintService = {},
	}
	for name, value in services do
		merged[name] = value
	end
	local opts: { [string]: any } = { Logger = (DamageFakes.logger()), Net = (recordingNet()) }
	local extra: { [string]: any } = options or {}
	for name, value in extra do
		opts[name] = value
	end
	return DamageAdapter.live(merged :: any, opts :: any)
end

return function(t: TestKit.Context)
	t.describe("units", function()
		t.it("declare their names and acyclic dependencies", function()
			local damage = (require :: any)(Services.DamageService)
			local spawn = (require :: any)(Services.SpawnService)
			local respawn = (require :: any)(Services.RespawnService)
			t.expect(damage.Name).toBe("DamageService")
			t.expect(spawn.Name).toBe("SpawnService")
			t.expect(respawn.Name).toBe("RespawnService")
			t.expect(damage.Dependencies).toEqual({ "CharacterService", "TeamService", "MapService", "MovementValidationService", "PaintService" })
			-- (Chat 28) + MovementValidationService: trusted positions (security M1)
			t.expect(spawn.Dependencies).toEqual({ "MapService", "TeamService", "CharacterService", "ModeService", "MovementValidationService" })
			t.expect(respawn.Dependencies).toEqual({ "CharacterService", "SpawnService", "DamageService", "ModeService" })
			-- None of the services they depend on depends back on them.
			for _, unit in { damage, spawn, respawn } do
				for _, dependency in unit.Dependencies do
					local other = (require :: any)(Services[dependency])
					for _, back in other.Dependencies do
						t.expect(back ~= "DamageService" and back ~= "SpawnService" and back ~= "RespawnService").toBe(true)
					end
				end
			end
			-- Signals exist before Init so dependents can connect during their own Init.
			t.expect(type(damage.Damaged.Connect)).toBe("function")
			t.expect(type(damage.Eliminated.Connect)).toBe("function")
			t.expect(type(respawn.Respawned.Connect)).toBe("function")
		end)
	end)

	t.describe("DamageService adapter", function()
		t.it("forwards queries to the services and sends the remotes through Net", function()
			local logger, lines = DamageFakes.logger()
			local net, sent = recordingNet()
			local combatant = { Id = 4 }
			local root = Instance.new("Part")
			root.CFrame = CFrame.new(1, 10, 2)
			local stateCalls: { any } = {}
			local paints: { any } = {}
			local sample = { Grounded = true, OwnerId = 2, Relation = "Hostile" }
			local characters = fakeCharacters({
				GetCombatant = function(_self: any, id: number): any
					return if id == 4 then combatant else nil
				end,
				GetCombatants = function(_self: any): { any }
					return { combatant }
				end,
				GetState = function(_self: any, id: number): number
					return if id == 4 then STATE.KidGround else STATE.None
				end,
				SetState = function(_self: any, id: number, state: number, reason: string): boolean
					table.insert(stateCalls, { Id = id, State = state, Reason = reason })
					return id == 4
				end,
				HasModifier = function(_self: any, _id: number, name: string): boolean
					return name == CharacterState.Modifier.SpawnProtected
				end,
				GetModifierValue = function(_self: any, _id: number, name: string): number?
					return if name == CharacterState.Modifier.Armored then 0.5 else nil
				end,
				GetRootPart = function(_self: any, id: number): BasePart?
					return if id == 4 then root else nil
				end,
			})
			local env = damageEnv({
				CharacterService = characters,
				TeamService = {
					CanDamage = function(_self: any, a: number, b: number): boolean
						return a ~= b
					end,
					AreHostile = function(_self: any, a: number, b: number): boolean
						return a + b == 3
					end,
					GetPaintOwnerId = function(_self: any, id: number): number
						return id * 10
					end,
				},
				MovementValidationService = {
					GetGroundSample = function(_self: any, id: number): any
						return if id == 4 then sample else nil
					end,
				},
				PaintService = {
					Paint = function(_self: any, source: any, spec: any)
						table.insert(paints, { Source = source, Spec = spec })
					end,
				},
			}, {
				Logger = logger,
				Net = net,
				Clock = function(): number
					return 5
				end,
				ServerNow = function(): number
					return 1005
				end,
			})
			t.expect(env.Clock()).toBe(5)
			t.expect(env.ServerNow()).toBe(1005)
			t.expect(env.GetCombatant(4)).toBe(combatant)
			t.expect(env.GetCombatant(5)).toBeNil()
			t.expect(env.GetCombatants()).toEqual({ combatant })
			t.expect(env.GetState(4)).toBe(STATE.KidGround)
			t.expect(env.SetState(4, STATE.Dead, "Eliminated")).toBe(true)
			t.expect(env.SetState(5, STATE.Dead, "Eliminated")).toBe(false)
			t.expect(stateCalls[1]).toEqual({ Id = 4, State = STATE.Dead, Reason = "Eliminated" })
			t.expect(env.HasModifier(4, CharacterState.Modifier.SpawnProtected)).toBe(true)
			t.expect(env.GetModifierValue(4, CharacterState.Modifier.Armored)).toBe(0.5)
			-- The root is a ball centred FeetOffset above the feet (CharacterRig).
			t.expect(env.GetFeetPosition(4)).toBeCloseTo(Vector3.new(1, 10 - FEET_OFFSET, 2), 1e-6)
			t.expect(env.GetFeetPosition(5)).toBeNil()
			t.expect(env.GetGroundSample(4)).toBe(sample)
			t.expect(env.CanDamage(1, 2)).toBe(true)
			t.expect(env.CanDamage(1, 1)).toBe(false)
			t.expect(env.AreHostile(1, 2)).toBe(true)
			t.expect(env.AreHostile(1, 3)).toBe(false)
			t.expect(env.GetPaintOwnerId(2)).toBe(20)
			t.expect(env.CombatantAdded).toBe(characters.CombatantAdded)
			t.expect(env.CombatantRemoving).toBe(characters.CombatantRemoving)
			t.expect(env.StateChanged).toBe(characters.StateChanged)
			env.Paint({ OwnerId = 20, CombatantId = 2, Kind = "System" }, { Position = Vector3.zero, Radius = 6.8 })
			t.expect(#paints).toBe(1)
			t.expect(paints[1].Source.CombatantId).toBe(2)
			env.FireAll("CombatantEliminated", { VictimId = 4 })
			env.FireTo({ Name = "P" } :: any, "DamageTaken", { Amount = 1 })
			t.expect(#sent).toBe(2)
			t.expect(sent[1].Name).toBe("CombatantEliminated")
			t.expect(sent[2].Name).toBe("DamageTaken")
			t.expect(sent[2].Player.Name).toBe("P")
			t.expect(#lines).toBe(0)
			root:Destroy()
		end)

		t.it("fails loudly at Init without the CharacterService signals", function()
			t.expect(function()
				damageEnv({ CharacterService = {} })
			end).toThrow("CharacterService.CombatantAdded is missing")
			local noStateChanged = fakeCharacters()
			noStateChanged.StateChanged = nil
			t.expect(function()
				damageEnv({ CharacterService = noStateChanged })
			end).toThrow("CharacterService.StateChanged is missing")
		end)

		t.it("surfaces query errors to the caller (the damage tick logs them)", function()
			local env = damageEnv({
				CharacterService = fakeCharacters({
					GetState = function(): number
						error("state boom")
					end,
				}),
			})
			t.expect(function()
				env.GetState(3)
			end).toThrow("state boom")
		end)

		t.it("isolates the victim burst and the remotes: logged (throttled), never raised", function()
			local logger, lines = DamageFakes.logger()
			local failing = {
				FireAll = function(): boolean
					error("net boom")
				end,
				Fire = function(): boolean
					error("net boom")
				end,
			}
			local env = damageEnv({
				PaintService = {
					Paint = function()
						error("paint boom")
					end,
				},
			}, { Logger = logger, Net = failing })
			for _ = 1, 3 do
				env.Paint({ OwnerId = 1, Kind = "System" }, { Position = Vector3.zero, Radius = 1 })
				env.FireAll("CombatantEliminated", {})
				env.FireTo({ Name = "P" } :: any, "DamageTaken", {})
			end
			t.expect(count(lines, "PaintService:Paint (victim burst) failed")).toBe(1)
			t.expect(count(lines, "Net.Server.FireAll(CombatantEliminated) failed")).toBe(1)
			t.expect(count(lines, "Net.Server.Fire(DamageTaken) failed")).toBe(1)
			t.expect(count(lines, "paint boom")).toBe(1)
		end)

		t.it("finds the active map's kill volumes and probes only the map for ground", function()
			local holder = Instance.new("Folder") -- not in Workspace: raycasts find nothing
			local map = Instance.new("Model")
			map.Name = "Probe"
			local volumes = Instance.new("Folder")
			volumes.Name = "Volumes"
			volumes.Parent = map
			local kill = Instance.new("Part")
			kill.Size = Vector3.new(20, 4, 20)
			kill.CFrame = CFrame.new(0, -10, 0)
			kill:AddTag(Keys.Tags.KillVolume)
			kill.Parent = volumes
			map.Parent = holder
			local active: Model? = map
			local env = damageEnv({
				MapService = {
					GetActiveMap = function(): Model?
						return active
					end,
				},
			})
			t.expect(env.IsInKillVolume(Vector3.new(3, -9, 3))).toBe(true)
			t.expect(env.IsInKillVolume(Vector3.new(3, 0, 3))).toBe(false)
			t.expect(env.HasGroundBelow(Vector3.new(0, -5, 0), 50)).toBe(false)
			-- No map: no kill volumes, and no sea (ground assumed).
			active = nil
			t.expect(env.IsInKillVolume(Vector3.new(3, -9, 3))).toBe(false)
			t.expect(env.HasGroundBelow(Vector3.new(0, -100, 0), 10)).toBe(true)
			holder:Destroy()
		end)

		t.it("rejects unknown override entries", function()
			local env = damageEnv({})
			t.expect(function()
				DamageAdapter.withOverrides(env, { Nope = true })
			end).toThrow("unknown environment entry Nope")
			local merged = DamageAdapter.withOverrides(env, {
				GetState = function()
					return STATE.KidGround
				end,
			})
			t.expect(merged.GetState(1)).toBe(STATE.KidGround)
			t.expect(env.GetState(1)).toBe(STATE.None)
		end)
	end)

	t.describe("SpawnService adapter and match rules", function()
		local root: Folder
		local modes: any
		local teams: any

		t.beforeEach(function()
			root = Instance.new("Folder")
			modes = {
				Get = function(_self: any, modeId: string): any
					if modeId == "Dummy" then
						return {
							Id = "Dummy",
							RespawnRules = { Enabled = true, Delay = 2, SpawnProtection = 1, SuperJumpOnRespawn = false },
							SpawnRules = { Strategy = "Dispersed", DropHeight = 0 },
						}
					end
					return nil
				end,
			}
			teams = {
				GetTeam = function(_self: any, id: number): number
					return if id == 4 then 2 else 0
				end,
				GetTeamMembers = function(_self: any, _teamId: number): { any }
					return {}
				end,
				AreHostile = function(_self: any, a: number, b: number): boolean
					return a ~= b
				end,
			}
		end)

		t.afterEach(function()
			root:Destroy()
		end)

		t.it("reads the running match's SpawnRules from the replicated match attributes", function()
			local env = SpawnAdapter.live({
				MapService = {},
				TeamService = teams,
				CharacterService = fakeCharacters(),
				ModeService = modes,
			}, { Logger = (DamageFakes.logger()), MatchRoot = root :: Instance })
			t.expect(env.GetSpawnRules()).toBeNil() -- no match
			root:SetAttribute(MATCH.MatchPhase, "Lobby")
			root:SetAttribute(MATCH.ModeId, "Dummy")
			t.expect(env.GetSpawnRules()).toBeNil() -- lobby: defaults
			root:SetAttribute(MATCH.MatchPhase, "Intro")
			t.expect(env.GetSpawnRules()).toEqual({ Strategy = "Dispersed", DropHeight = 0 })
			root:SetAttribute(MATCH.ModeId, "Unknown")
			t.expect(env.GetSpawnRules()).toBeNil()
			t.expect(env.GetTeam(4)).toBe(2)
			t.expect(env.GetTeamMembers(1)).toEqual({})
			t.expect(env.AreHostile(1, 2)).toBe(true)
		end)

		t.it("gives feet positions, aliveness from the state, and MapService's signals", function()
			local rootPart = Instance.new("Part")
			rootPart.CFrame = CFrame.new(3, 20, -4)
			local states: { [number]: number } = { [1] = STATE.KidGround, [2] = STATE.Dead }
			local maps = { MapLoaded = Signal.new(), MapUnloading = Signal.new() }
			local env = SpawnAdapter.live({
				MapService = maps,
				TeamService = teams,
				CharacterService = fakeCharacters({
					GetState = function(_self: any, id: number): number
						return states[id] or STATE.None
					end,
					GetRootPart = function(_self: any, id: number): BasePart?
						return if id == 1 then rootPart else nil
					end,
				}),
				ModeService = modes,
			}, { Logger = (DamageFakes.logger()), MatchRoot = root :: Instance })
			t.expect(env.IsAlive(1)).toBe(true)
			t.expect(env.IsAlive(2)).toBe(false)
			t.expect(env.IsAlive(3)).toBe(false)
			t.expect(env.GetPosition(1)).toBeCloseTo(Vector3.new(3, 20 - FEET_OFFSET, -4), 1e-6)
			t.expect(env.GetPosition(2)).toBeNil()
			t.expect(env.MapLoaded).toBe(maps.MapLoaded)
			t.expect(env.MapUnloading).toBe(maps.MapUnloading)
			rootPart:Destroy()
		end)

		-- Chat 28 (security M1): a teleporting cheater cannot steer spawn-pad choices / barrier checks
		t.it("reads MovementValidationService's trusted positions when it is present (nil while untrusted)", function()
			local rootPart = Instance.new("Part")
			rootPart.CFrame = CFrame.new(90, 20, 90) -- where the (teleported) root is now
			local trusted: { [number]: Vector3 } = { [1] = Vector3.new(3, 20, -4) }
			local env = SpawnAdapter.live({
				MapService = { MapLoaded = Signal.new(), MapUnloading = Signal.new() },
				TeamService = teams,
				CharacterService = fakeCharacters({
					GetRootPart = function(_self: any, _id: number): BasePart?
						return rootPart
					end,
				}),
				ModeService = modes,
				MovementValidationService = {
					GetTrustedPosition = function(_self: any, id: number): Vector3?
						return trusted[id]
					end,
				},
			}, { Logger = (DamageFakes.logger()), MatchRoot = root :: Instance })
			t.expect(env.GetPosition(1)).toBeCloseTo(Vector3.new(3, 20 - FEET_OFFSET, -4), 1e-6)
			t.expect(env.GetPosition(2)).toBeNil() -- untrusted: not counted, whatever its root says
			rootPart:Destroy()
		end)

		t.it("gives the running match's spawn protection, else PlayerConfig's", function()
			local env = RespawnAdapter.live({
				CharacterService = fakeCharacters(),
				SpawnService = {},
				DamageService = { Eliminated = Signal.new() },
				ModeService = modes,
			}, { Logger = (DamageFakes.logger()), MatchRoot = root :: Instance })
			t.expect(env.GetSpawnProtection()).toBe(PlayerConfig.Respawn.SpawnProtection)
			root:SetAttribute(MATCH.MatchPhase, "Playing")
			root:SetAttribute(MATCH.ModeId, "Dummy")
			t.expect(env.GetSpawnProtection()).toBe(1)
			root:SetAttribute(MATCH.MatchPhase, "Resetting")
			t.expect(env.GetSpawnProtection()).toBe(PlayerConfig.Respawn.SpawnProtection)
		end)
	end)

	t.describe("RespawnService adapter", function()
		t.it("raises the spawn point from the feet to the root centre and passes only models through", function()
			local received: { CFrame } = {}
			local character = Instance.new("Model")
			local results: { any } = { character, nil, "not a model" }
			local index = 0
			local env = RespawnAdapter.live({
				CharacterService = fakeCharacters({
					SpawnCharacter = function(_self: any, _id: number, cframe: CFrame): any
						table.insert(received, cframe)
						index += 1
						return results[index]
					end,
				}),
				SpawnService = {
					GetSpawnCFrame = function(_self: any, id: number): CFrame
						return CFrame.new(0, 18, id) * CFrame.Angles(0, math.pi, 0)
					end,
				},
				DamageService = { Eliminated = Signal.new() },
				ModeService = {},
			}, { Logger = (DamageFakes.logger()) })
			local feet = env.GetSpawnCFrame(4)
			t.expect(feet).toEqual(CFrame.new(0, 18, 4) * CFrame.Angles(0, math.pi, 0))
			t.expect(env.SpawnCharacter(4, feet)).toBe(character)
			t.expect(received[1].Position).toBeCloseTo(Vector3.new(0, 18 + FEET_OFFSET, 4), 1e-6)
			t.expect(received[1].LookVector).toBeCloseTo(feet.LookVector, 1e-6)
			t.expect(env.SpawnCharacter(4, feet)).toBeNil() -- players: delivered later (CharacterSpawned)
			t.expect(env.SpawnCharacter(4, feet)).toBeNil()
			character:Destroy()
		end)

		t.it("forwards the character calls and requires the CharacterService and DamageService signals", function()
			local calls: { any } = {}
			local characters = fakeCharacters({
				AddModifier = function(_self: any, id: number, name: string, duration: number, value: number?)
					table.insert(calls, { Call = "AddModifier", Id = id, Name = name, Duration = duration, Value = value })
				end,
				DespawnCharacter = function(_self: any, id: number)
					table.insert(calls, { Call = "DespawnCharacter", Id = id })
				end,
				SetState = function(_self: any, id: number, state: number, reason: string): boolean
					table.insert(calls, { Call = "SetState", Id = id, State = state, Reason = reason })
					return true
				end,
			})
			local eliminated = Signal.new()
			local env = RespawnAdapter.live({
				CharacterService = characters,
				SpawnService = {},
				DamageService = { Eliminated = eliminated },
				ModeService = {},
			}, { Logger = (DamageFakes.logger()) })
			env.AddModifier(2, CharacterState.Modifier.SpawnProtected, 1.6)
			env.DespawnCharacter(2)
			t.expect(env.SetState(2, STATE.Respawning, "Respawn")).toBe(true)
			local expected: { any } = {
				{ Call = "AddModifier", Id = 2, Name = CharacterState.Modifier.SpawnProtected, Duration = 1.6 },
				{ Call = "DespawnCharacter", Id = 2 },
				{ Call = "SetState", Id = 2, State = STATE.Respawning, Reason = "Respawn" },
			}
			t.expect(calls).toEqual(expected)
			t.expect(env.CharacterSpawned).toBe(characters.CharacterSpawned)
			t.expect(env.StateChanged).toBe(characters.StateChanged)
			t.expect(env.Eliminated).toBe(eliminated)
			t.expect(function()
				RespawnAdapter.live({
					CharacterService = {},
					SpawnService = {},
					DamageService = { Eliminated = eliminated },
					ModeService = {},
				}, { Logger = (DamageFakes.logger()) })
			end).toThrow("CharacterService.CombatantAdded is missing")
			t.expect(function()
				RespawnAdapter.live({
					CharacterService = characters,
					SpawnService = {},
					DamageService = {},
					ModeService = {},
				}, { Logger = (DamageFakes.logger()) })
			end).toThrow("DamageService.Eliminated is missing")
			t.expect(function()
				RespawnAdapter.withOverrides(env, { SpawnNow = true })
			end).toThrow("unknown environment entry SpawnNow")
		end)

		t.it("(Chat 46) prepares a player's spawn area through the ClientArea; bots and no ClientArea skip it", function()
			local player = { Name = "Prepared" }
			local combatants: { [number]: any } = {
				[1] = { Id = 1, Kind = "Player", Player = player },
				[2] = { Id = 2, Kind = "Bot", Player = nil },
			}
			local prepared: { any } = {}
			local area = {
				Prepare = function(_self: any, who: any, position: Vector3, replacing: boolean?): any
					table.insert(prepared, { Player = who, Position = position, Replacing = replacing })
					return {}
				end,
			}
			local services = {
				CharacterService = fakeCharacters({
					GetCombatant = function(_self: any, id: number): any
						return combatants[id]
					end,
				}),
				SpawnService = {},
				DamageService = { Eliminated = Signal.new() },
				ModeService = {},
			}
			local env = RespawnAdapter.live(services, { Logger = (DamageFakes.logger()), ClientArea = area :: any })
			local feet = CFrame.new(5, 18, -84) * CFrame.Angles(0, math.pi, 0)
			t.expect(env.PrepareSpawn).never.toBeNil()
			local prepare = env.PrepareSpawn :: (number, CFrame, boolean) -> ()
			prepare(1, feet, false)
			prepare(2, feet, false) -- a bot: nothing to stream
			prepare(3, feet, false) -- unknown: nothing
			prepare(1, feet, true) -- a living character re-spawned
			t.expect(#prepared).toBe(2)
			t.expect(prepared[1].Player).toBe(player)
			t.expect(prepared[1].Position).toBeCloseTo(feet.Position, 1e-6)
			t.expect(prepared[1].Replacing).toBe(false)
			t.expect(prepared[2].Replacing).toBe(true)
			local bare = RespawnAdapter.live(services, { Logger = (DamageFakes.logger()) })
			local skip = bare.PrepareSpawn :: (number, CFrame, boolean) -> ()
			skip(1, feet, false)
			t.expect(#prepared).toBe(2)
			t.expect(RespawnAdapter.EntryNames.PrepareSpawn).toBe(true)
		end)
	end)
end
