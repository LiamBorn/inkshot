--!strict
-- Audit/Server (2026-11-13) Lows: gameplay (audit-server draft L8).
--   server_match#48 ModeRegistry.ResolveSettings sanity bounds: a ScoreLimit is a whole number > 0 up to 10000 and
--       WeaponRestrictions lists at most 64 ids (custom lobbies clamp tighter first); every RotationConfig mode limit
--       stays inside them. DuelMode: the intermission ends at IntermissionMax (12 s) even while a side has nobody alive.
--       TeamManager: once the 255 fresh free-for-all owner slots are out, a newcomer takes the lowest slot whose holder
--       left (was owner 0: no paint, hostile to nobody); Match/TeamManager pins "fresh first".
--   server_match#42 Roller: rolling waits for the slot's switch to end (SlotReadyAt, set by WeaponService's activate).
--       WeaponService: a shot whose archetype Resolve fails gets its tank ink back (Edit mode only: fresh module copies
--       with stand-ins, the Weapons/OriginLead pattern; skipped in a running game, where the live services are never
--       patched). The slosher is only that test's ink weapon; its refused throw logs one expected "Slosher behaviour
--       failed to resolve a shot" error.
--   Left out of L8 (needs a live check): keeping a slosher's queued globs over a slot switch.
--   Not pinned here (a playtest shows them): ObjectiveService's drop-request cooldown (its handler is wired in Init and
--   pickups only happen on the Heartbeat rules tick) and ShotFired carrying only the resolved Charge (sent only to
--   players in Players).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local RotationConfig = require(ReplicatedStorage.Shared.Config.RotationConfig)
local TeamConfig = require(ReplicatedStorage.Shared.Config.TeamConfig)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

local Services = ServerScriptService.Server.Services
local DuelMode = require(ServerScriptService.Server.Modes.DuelMode)
local DummyMode = require(ServerScriptService.Server.Modes.DummyMode)
local ModeRegistry = require(Services.ModeService.ModeRegistry)
local TeamManager = require(Services.TeamService.TeamManager)
local HitHistory = require(Services.ProjectileService.HitHistory)
local ModeFakes = require(script.Parent.Parent.Parent.Modes.TeamDeathmatch.Support.ModeFakes)
local MatchFakes = require(script.Parent.Parent.Parent.Match.Support.MatchFakes)
local FakeServer = require(script.Parent.Parent.Parent.Weapons.Archetypes.Support.FakeServer)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local MAX_SCORE_LIMIT = 10000 -- ModeRegistry's sanity bounds (server_match#48)
local MAX_WEAPON_RESTRICTIONS = 64
local FRAME = 1 / 60
local SLOSHER = WeaponData.Require("TidebucketSlosher")
local FRAMEWORK = WeaponData.Framework
local CHEST = FRAMEWORK.ChestHeightKid
local LIFT = Vector3.new(0, CHEST, 0)
local FEET_TO_ROOT = Vector3.zero - ShotMath.GetFeet(Vector3.zero) -- root position = feet + this
local LEVEL = Vector3.new(0, 0, -1)
local ALTITUDE = 4000
local RTT = 0.2
local FIRST_ID = 988400 -- fake combatants above 65535 (ShotBatcher's immediate path), clear of the other specs' ids

local function resolve(registry: any, settings: any): (any, any)
	return registry:ResolveSettings(settings)
end

local function dummyRegistry(): any
	local registry = ModeRegistry.new()
	registry:Register(DummyMode)
	return registry
end

return function(t: TestKit.Context)
	t.describe("server_match#48 ModeRegistry.ResolveSettings: sanity bounds", function()
		t.it("takes a whole ScoreLimit up to 10000; refuses a fraction or 10001", function()
			local registry = dummyRegistry()
			local _, top = resolve(registry, { ModeId = "Dummy", MapId = "SpecArena", ScoreLimit = MAX_SCORE_LIMIT })
			t.expect(top.ScoreLimit).toBe(MAX_SCORE_LIMIT)
			local _, low = resolve(registry, { ModeId = "Dummy", MapId = "SpecArena", ScoreLimit = 1 })
			t.expect(low.ScoreLimit).toBe(1)
			for _, bad in { MAX_SCORE_LIMIT + 1, 2.5 } do
				t.expect(function()
					resolve(registry, { ModeId = "Dummy", MapId = "SpecArena", ScoreLimit = bad })
				end).toThrow("a whole number up to 10000")
			end
			-- the old refusals keep their message (Match/ModeRegistry checks it)
			t.expect(function()
				resolve(registry, { ModeId = "Dummy", MapId = "SpecArena", ScoreLimit = -1 })
			end).toThrow("ScoreLimit must be a finite number > 0")
		end)

		t.it("takes up to 64 WeaponRestrictions ids; refuses 65", function()
			local registry = dummyRegistry()
			local _, settings = resolve(registry, { ModeId = "Dummy", MapId = "SpecArena", WeaponRestrictions = table.create(MAX_WEAPON_RESTRICTIONS, "InkAK") })
			t.expect(#settings.WeaponRestrictions).toBe(MAX_WEAPON_RESTRICTIONS)
			t.expect(function()
				resolve(registry, { ModeId = "Dummy", MapId = "SpecArena", WeaponRestrictions = table.create(MAX_WEAPON_RESTRICTIONS + 1, "InkAK") })
			end).toThrow("WeaponRestrictions must list at most 64 weapon ids")
		end)

		t.it("keeps every RotationConfig mode limit inside the bound (the rotation must still start its rounds)", function()
			for _, entry in (RotationConfig.Modes :: any) do
				local limit = entry.ScoreLimit
				if limit ~= nil then
					t.expect(limit % 1).toBe(0)
					t.expect(limit).toBeGreaterThanOrEqual(1)
					t.expect(limit).toBeLessThanOrEqual(MAX_SCORE_LIMIT)
				end
			end
		end)
	end)

	t.describe("server_match#48 DuelMode: the intermission ends at IntermissionMax", function()
		t.it("starts the next round at 12 s even while a side has nobody alive; that round goes to the other side", function()
			local fake = ModeFakes.context(DuelMode, ModeFakes.teams(1))
			DuelMode.OnMatchStarted(fake.Context)
			ModeFakes.kill(DuelMode, fake, 2, 1)
			ModeFakes.step(DuelMode, fake, 0.1)
			t.expect(fake.TeamScores).toEqual({ [1] = 1 })
			t.expect(fake.RespawnToggles).toEqual({ false, true })
			-- 2 never comes back (a respawn that never came): still waiting before IntermissionMax
			ModeFakes.step(DuelMode, fake, 11)
			t.expect(fake.RespawnToggles).toEqual({ false, true })
			ModeFakes.step(DuelMode, fake, 1.5)
			t.expect(fake.RespawnToggles).toEqual({ false, true, false })
			local start = fake.Announcements[#fake.Announcements].Data
			t.expect(start.Id).toBe("RoundStart")
			t.expect(start.Round).toBe(2)
			-- no fighter on team 2: the round goes to team 1 at its 60 s
			ModeFakes.step(DuelMode, fake, 60.1)
			t.expect(fake.TeamScores).toEqual({ [1] = 2 })
			t.expect(fake.Announcements[#fake.Announcements].Data.Reason).toBe("Time")
		end)
	end)

	t.describe("server_match#48 TeamManager: free-for-all owner slots past 255", function()
		local teamsRoot: Folder? = nil
		local manager: any = nil

		t.afterEach(function()
			if manager ~= nil then
				manager:Destroy()
				manager = nil
			end
			if teamsRoot ~= nil then
				teamsRoot:Destroy()
				teamsRoot = nil
			end
		end)

		t.it("hands a newcomer the lowest slot whose holder left once the 255 fresh ones are out (was 0)", function()
			local folder = Instance.new("Folder")
			folder.Name = "LowsGameplaySpecTeams"
			teamsRoot = folder
			manager = TeamManager.new({ Root = folder })
			manager:Configure("FreeForAll", 0, nil)
			local max = TeamConfig.MaxPaintOwnerId
			for combatantId = 1, max do
				manager:Track(MatchFakes.combatant(combatantId))
			end
			t.expect(manager:GetPaintOwnerId(max)).toBe(max)
			manager:Untrack(7)
			manager:Untrack(3)
			for offset = 1, 3 do
				manager:Track(MatchFakes.combatant(max + offset))
			end
			t.expect(manager:GetPaintOwnerId(max + 1)).toBe(3)
			t.expect(manager:GetPaintOwnerId(max + 2)).toBe(7)
			t.expect(manager:GetPaintOwnerId(max + 3)).toBe(0) -- no slot left to reuse: it plays without paint, as before
			local holder = manager:GetCombatantByPaintOwner(3)
			t.expect(holder and holder.Id).toBe(max + 1)
			t.expect(manager:AreHostile(max + 1, 1)).toBe(true)
			t.expect(manager:GetInkRelation(max + 1, 3)).toBe("Friendly") -- the leaver's ink is the newcomer's now
		end)
	end)

	t.describe("server_match#42 Roller: rolling waits for the slot's switch", function()
		t.it("deals no contact damage and paints nothing before SlotReadyAt, then rolls", function()
			local behaviour = (require :: any)(Services.WeaponService.Archetypes.Roller)
			local fake = FakeServer.new()
			local runtime = FakeServer.Runtime(fake, behaviour, "SwellRoller")
			local rollerId = runtime.CombatantId
			local rollerRoot = fake.Roots[rollerId]
			local function ahead(): Vector3
				return ShotMath.GetFeet(rollerRoot.Position) + Vector3.new(0, 0, -3)
			end
			fake.Ink[rollerId] = 5 -- under the flick's InkCost: no flick winds up, so rolling could start at once
			fake.Targets = { { CombatantId = 9, Feet = ahead(), Height = 5.8 } }
			-- the Roller declares SlotReadyAt (nothing to wait for), so WeaponService's activate fills it in on a switch ...
			t.expect(runtime.ArchetypeState.SlotReadyAt).toBe(-math.huge)
			-- ... with the slot's Arsenal ReadyAt: here the switch ends 0.3 s from now
			runtime.ArchetypeState.SlotReadyAt = fake.Now + 0.3
			behaviour.OnAction(fake.Context, runtime, { Action = "BeginPrimary", ClientTime = fake.Now })
			local function advance(seconds: number)
				for _ = 1, math.floor(seconds / FRAME + 1e-9) do
					fake.Now += FRAME
					rollerRoot.Position += Vector3.new(0, 0, -17.6 * FRAME)
					fake.Targets[1].Feet = ahead()
					behaviour.Step(fake.Context, runtime, FRAME)
				end
			end
			advance(0.28)
			t.expect(#fake.Damage).toBe(0)
			t.expect(#fake.Paint).toBe(0)
			advance(0.3)
			t.expect(#fake.Damage).toBeGreaterThanOrEqual(1)
			t.expect(fake.Damage[1].Tags[1]).toBe("Roll")
		end)
	end)

	if RunService:IsRunning() then
		t.skip("server_match#42 WeaponService ink refund (Edit mode only: the live services are never patched)", function() end)
		return
	end

	-- The Weapons/OriginLead pattern: CharacterService / ProjectileService / SecurityService / DamageService / Net.Server
	-- calls stood in for one fake combatant (a new id per test) and put back afterwards.
	local STAND_INS: { [string]: { string } } = {
		CharacterService = { "GetCombatant", "GetState", "GetInk", "GetRootPart", "GetPosition", "MarkInkUse", "TryConsumeInk", "AddInk" },
		ProjectileService = { "GetChestDistance", "FindChest", "GetObservedVelocity", "IsLineBlocked", "Spawn" },
		SecurityService = { "ReportViolation" },
		DamageService = { "IsAlive" },
		NetServer = { "Fire", "FireList" },
	}
	local modules: { [string]: any } = {
		CharacterService = (require :: any)(Services.CharacterService),
		ProjectileService = (require :: any)(Services.ProjectileService),
		SecurityService = (require :: any)(Services.SecurityService),
		DamageService = (require :: any)(Services.DamageService),
		NetServer = ((require :: any)(ReplicatedStorage.Shared.Networking.Net)).Server,
	}
	local WeaponService = (require :: any)(Services.WeaponService)
	local saved: { [string]: { [string]: any } } = {}
	-- the weapon tolerances live in the server-only SecurityService.ValidationConfig (audit 2026-11-12, shared#3)
	local ValidationConfig = (require :: any)(Services.SecurityService.ValidationConfig)
	local history = HitHistory.new(ValidationConfig.Weapon.HistoryDuration)
	local nextId = FIRST_ID
	local id = 0
	local record: Folder? = nil
	local root: BasePart? = nil
	local spawnFails = false
	local spawned = 0
	local spent = 0
	local refunded = 0

	local function now(): number
		return Workspace:GetServerTimeNow()
	end

	-- The server's copy stands with its feet at `feet` (0.6 s of 60 Hz history), its root there.
	local function serverSees(feet: Vector3, at: number)
		for step = 36, 0, -1 do
			history:Record(id, at - step / 60, feet, 5.8, true)
		end
		(root :: BasePart).Position = feet + FEET_TO_ROOT
	end

	-- One Tidebucket Slosher throw from a standing player's muzzle, fired one way ago.
	local function slosh(): (boolean, string?)
		local feet = Vector3.new(0, ALTITUDE, 0)
		serverSees(feet, now())
		return WeaponService:SubmitFire(id, {
			Seq = WeaponService:GetFireSequence(id) + 1,
			WeaponId = SLOSHER.Id,
			Origin = ShotMath.GetMuzzle(feet + LIFT, LEVEL),
			Direction = LEVEL,
			ClientTime = now() - RTT / 2,
			Charge = 0.5,
		})
	end

	t.describe("server_match#42 WeaponService: a shot whose Resolve fails gets its ink back", function()
		t.beforeEach(function()
			nextId += 1
			id = nextId
			spawnFails = false
			spawned, spent, refunded = 0, 0, 0
			local folder = Instance.new("Folder")
			folder.Name = "LowsGameplaySpec"
			record = folder
			local part = Instance.new("Part")
			part.Name = "LowsGameplaySpecRoot"
			root = part
			local player: any = { Name = "LowsGameplaySpecPlayer", UserId = -1 }
			local combatant: { [string]: any } = { Id = id, Name = "LowsGameplaySpec", Player = player, Record = folder, PaintOwnerId = id }
			for service, names in STAND_INS do
				local copy: { [string]: any } = {}
				for _, name in names do
					copy[name] = rawget(modules[service], name)
				end
				saved[service] = copy
			end
			local CharacterService = modules.CharacterService
			CharacterService.GetCombatant = function(_self: any, which: number): any
				return if which == id then combatant else nil
			end
			CharacterService.GetState = function(_self: any, _which: number): any
				return CharacterState.Id.KidGround
			end
			CharacterService.GetInk = function(_self: any, _which: number): number
				return 100
			end
			CharacterService.GetRootPart = function(_self: any, _which: number): any
				return root
			end
			CharacterService.GetPosition = function(_self: any, _which: number): Vector3?
				return if root ~= nil then root.Position else nil
			end
			CharacterService.MarkInkUse = function(_self: any, _which: number) end
			CharacterService.TryConsumeInk = function(_self: any, _which: number, amount: number): boolean
				spent += amount
				return true
			end
			CharacterService.AddInk = function(_self: any, _which: number, amount: number)
				refunded += amount
			end
			local ProjectileService = modules.ProjectileService
			ProjectileService.GetChestDistance = function(_self: any, which: number, point: Vector3, fromTime: number, toTime: number): number?
				return history:MinChestDistance(which, point, fromTime, toTime, CHEST)
			end
			ProjectileService.FindChest = function(_self: any, which: number, fromTime: number, toTime: number, score: (Vector3) -> number): (number?, Vector3?)
				local best, feet = history:BestFeet(which, fromTime, toTime, function(sample: Vector3): number
					return score(sample + LIFT)
				end)
				if best == nil or feet == nil then
					return nil, nil
				end
				return best, feet + LIFT
			end
			ProjectileService.GetObservedVelocity = function(_self: any, which: number, serverTime: number, span: number): Vector3?
				local newest = history:Sample(which, serverTime)
				local oldest = history:Sample(which, serverTime - span)
				if newest == nil or oldest == nil or not (span > 0) then
					return nil
				end
				return (newest.Feet - oldest.Feet) / span
			end
			ProjectileService.IsLineBlocked = function(_self: any, _from: Vector3, _to: Vector3): boolean
				return false
			end
			ProjectileService.Spawn = function(_self: any, _spec: any): number
				if spawnFails then
					error("LowsGameplay.spec: a failing Spawn (expected)", 0)
				end
				spawned += 1
				return spawned
			end
			modules.SecurityService.ReportViolation = function(_self: any, _player: any, _category: string, _severity: string, _detail: string?) end
			modules.DamageService.IsAlive = function(_self: any, _which: number): boolean
				return true
			end
			modules.NetServer.Fire = function(_name: string, _player: any, _payload: any): boolean
				return true
			end
			modules.NetServer.FireList = function(_name: string, _players: any, _payload: any): boolean
				return true
			end
			WeaponService:SetLatencyOverride(function(_player: Player): number?
				return RTT
			end)
			assert(WeaponService:Equip(id, { WeaponId = SLOSHER.Id, SubWeaponId = "", SpecialId = "" }), "LowsGameplay: the fake combatant could not equip the slosher")
		end)

		t.afterEach(function()
			WeaponService:SetLatencyOverride(nil)
			for service, copy in saved do
				for _, name in STAND_INS[service] do
					modules[service][name] = copy[name]
				end
			end
			table.clear(saved)
			history:Remove(id)
			if record ~= nil then
				record:Destroy()
				record = nil
			end
			if root ~= nil then
				root:Destroy()
				root = nil
			end
		end)

		t.it("gives the tank ink back when the archetype's Resolve fails (ResolveFailed)", function()
			spawnFails = true -- the slosher's Resolve spawns its due globs: the first Spawn raises
			local ok, reason = slosh()
			t.expect(reason).toBe("ResolveFailed")
			t.expect(ok).toBe(false)
			t.expect(spent).toBeCloseTo(SLOSHER.InkCost, 1e-9)
			t.expect(refunded).toBeCloseTo(SLOSHER.InkCost, 1e-9)
		end)

		t.it("keeps the ink of a throw that resolved", function()
			local ok, reason = slosh()
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(spawned).toBeGreaterThan(0)
			t.expect(spent).toBeCloseTo(SLOSHER.InkCost, 1e-9)
			t.expect(refunded).toBe(0)
		end)
	end)
end
