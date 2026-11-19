--!strict
--[[
	Weapons/OriginLead (2026-10-12, live fix: shots; reference/live_fix_shots/CHANGES.md), Edit mode: WeaponService's
	muzzle check and BombService's throw origin check when the server's copy of a moving player trails its client
	(a jump-pad launch, a fall, ping). The origin is also judged against the newest chest carried along the
	server-observed velocity for one-way latency + OriginLeadSlack (at most OriginLeadMax, OriginLeadMaxDistance studs,
	never through a wall); bots get no carry.
	Fresh module copies (the TestRunner's FreshRequire, the InspectServer pattern): CharacterService / DamageService /
	SecurityService calls, Net.Server's ShotFired sends and ProjectileService's hit-history queries (GetChestDistance, FindChest, GetObservedVelocity:
	the same maths over a real HitHistory this spec records), its IsLineBlocked (a test ceiling) and Spawn are stood in
	for one fake combatant (a new id per test), and put back afterwards; the round trip comes from
	WeaponService:SetLatencyOverride / BombService:_SetLatencyOverride. BombService's own line of sight casts are real,
	so the fake combatant stands ALTITUDE studs up, away from any geometry.
	* shots: fired 0.15 s into an 89 studs/s launch (the client 13.35 studs above the server's copy) -> accepted (was
	  Muzzle); a 160 studs/s fall 30 studs ahead -> accepted; the same launch shot from a bot, an origin 20 studs off the
	  path, an origin past the 36-stud carry cap, a carry through a ceiling and a standing shooter's raised origin ->
	  Muzzle (players reported as Weapon.Muzzle).
	* throws: the same launch throw passes the origin check (it reaches the ink check: NoInk); a bot's, one 20 studs off
	  the path and a standing thrower's raised one -> Origin (Bomb.Origin).
	Skipped in a running game: the live services are never patched.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local NetworkConfig = require(ReplicatedStorage.Shared.Config.NetworkConfig)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local ThrowMath = require(ReplicatedStorage.Shared.Weapons.Subs.ThrowMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)
local HitHistory = require(ServerScriptService.Server.Services.ProjectileService.HitHistory)

local ATTR = Keys.CombatantAttributes
local STATE = CharacterState.Id
local FRAMEWORK = WeaponData.Framework
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local VALIDATION = ValidationConfig.Weapon
local SUB_VALIDATION = ValidationConfig.SubWeapon
local GRENADE = (SubWeaponConfig.Subs :: any).InkGrenade
local CHEST = FRAMEWORK.ChestHeightKid
local MAX_MUZZLE = ValidationConfig.Network.MaxMuzzleOffset + VALIDATION.MuzzleSlack -- WeaponService's plain tolerance (8.32)
local LIFT = Vector3.new(0, CHEST, 0)
local FEET_TO_ROOT = Vector3.zero - ShotMath.GetFeet(Vector3.zero) -- root position = feet + this
local AK_LOADOUT = { WeaponId = "InkAK", SubWeaponId = "", SpecialId = "" }
local LAUNCH = 89 -- studs/s up: a TestingMap jump pad launch
local FALL = 160 -- studs/s down: the fastest fall
local TRAIL = 0.15 -- s the server's copy of the shooter trails its client
local RTT = 0.2 -- s round trip: one way 0.1 + OriginLeadSlack 0.1 = a 0.2 s carry
local ALTITUDE = 4000
local FIRST_ID = 987600
local LEVEL = Vector3.new(0, 0, -1)
local STAND_INS: { [string]: { string } } = {
	CharacterService = { "GetCombatant", "GetState", "GetInk", "GetRootPart", "GetPosition", "MarkInkUse", "TryConsumeInk" },
	ProjectileService = { "GetChestDistance", "FindChest", "GetObservedVelocity", "IsLineBlocked", "Spawn" },
	SecurityService = { "ReportViolation" },
	DamageService = { "IsAlive" },
	-- an accepted shot goes out to the players in Players (the Studio user is one in Edit mode): ShotFired sends are
	-- stood in (combatant ids above 65535 take the immediate legacy path, never a deferred batch flush)
	NetServer = { "Fire", "FireList" },
}

type Report = { Category: string, Severity: string }

return function(t: TestKit.Context)
	t.describe("config", function()
		t.it("carries one-way latency + 0.1 s, at most 0.35 s and 36 studs, for shots and throws alike", function()
			for _, validation in { VALIDATION :: any, SUB_VALIDATION :: any } do
				t.expect(validation.OriginLeadSlack).toBeCloseTo(0.1, 1e-9)
				t.expect(validation.OriginLeadMax).toBeCloseTo(0.35, 1e-9)
				t.expect(validation.OriginLeadMaxDistance).toBe(36)
				t.expect(validation.OriginLeadVelocitySpan).toBeCloseTo(0.1, 1e-9)
			end
			t.expect(VALIDATION.BurstSeconds).toBe(1)
		end)
	end)

	if RunService:IsRunning() then
		t.skip("origin lead on WeaponService / BombService (Edit mode only: the live services are never patched)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local modules: { [string]: any } = {
		CharacterService = (require :: any)(Services.CharacterService),
		ProjectileService = (require :: any)(Services.ProjectileService),
		SecurityService = (require :: any)(Services.SecurityService),
		DamageService = (require :: any)(Services.DamageService),
		NetServer = ((require :: any)(ReplicatedStorage.Shared.Networking.Net)).Server,
	}
	local WeaponService = (require :: any)(Services.WeaponService)
	local BombService = (require :: any)(Services.BombService)

	local saved: { [string]: { [string]: any } } = {}
	local nextId = FIRST_ID
	local id = 0
	local record: Folder? = nil
	local root: BasePart? = nil
	local fakePlayer: any = nil
	local ceiling: number? = nil -- IsLineBlocked: a line crossing this height is blocked
	local history = HitHistory.new(VALIDATION.HistoryDuration)
	local reports: { Report } = {}
	local spawned = 0

	local function now(): number
		return Workspace:GetServerTimeNow()
	end

	-- The server's copy: feet at `feet` now, moving at `velocity` over the last 0.6 s (60 Hz samples); the root there.
	local function serverSees(feet: Vector3, velocity: Vector3, at: number)
		for step = 36, 0, -1 do
			local time = at - step / 60
			history:Record(id, time, feet - velocity * (at - time), 5.8, true)
		end
		(root :: BasePart).Position = feet + FEET_TO_ROOT
	end

	local function categories(): { string }
		local list: { string } = {}
		for _, entry in reports do
			table.insert(list, entry.Category .. "/" .. entry.Severity)
		end
		return list
	end

	t.beforeEach(function()
		nextId += 1
		id = nextId
		fakePlayer = { Name = "OriginLeadSpecPlayer", UserId = -1 }
		ceiling = nil
		spawned = 0
		table.clear(reports)
		local folder = Instance.new("Folder")
		folder.Name = "OriginLeadSpec"
		folder:SetAttribute(ATTR.SubWeaponId, "InkGrenade")
		record = folder
		local part = Instance.new("Part")
		part.Name = "OriginLeadSpecRoot"
		root = part
		local combatant: { [string]: any } = { Id = id, Name = "OriginLeadSpec", Player = nil, Record = folder, PaintOwnerId = id }
		for service, names in STAND_INS do
			local copy: { [string]: any } = {}
			for _, name in names do
				copy[name] = rawget(modules[service], name)
			end
			saved[service] = copy
		end
		local CharacterService = modules.CharacterService
		CharacterService.GetCombatant = function(_self: any, which: number): any
			if which ~= id then
				return nil
			end
			combatant.Player = fakePlayer
			return combatant
		end
		CharacterService.GetState = function(_self: any, _which: number): any
			return STATE.KidAir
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
		CharacterService.TryConsumeInk = function(_self: any, _which: number, _amount: number): boolean
			return false -- a throw that passed its origin check stops here ("NoInk"): nothing is spawned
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
		ProjectileService.IsLineBlocked = function(_self: any, from: Vector3, to: Vector3): boolean
			local height = ceiling
			return height ~= nil and math.min(from.Y, to.Y) < height and math.max(from.Y, to.Y) > height
		end
		ProjectileService.Spawn = function(_self: any, _spec: any): number
			spawned += 1
			return spawned
		end
		modules.SecurityService.ReportViolation = function(_self: any, _player: any, category: string, severity: string, _detail: string?)
			table.insert(reports, { Category = category, Severity = severity })
		end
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
		BombService:_SetLatencyOverride(function(_player: Player): number?
			return RTT
		end)
		assert(WeaponService:Equip(id, AK_LOADOUT), "OriginLead: the fake combatant could not equip the InkAK")
	end)

	t.afterEach(function()
		WeaponService:SetLatencyOverride(nil)
		BombService:_SetLatencyOverride(nil)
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
		fakePlayer = nil
	end)

	-- An InkAK shot from `origin` (level), fired one way ago.
	local function shoot(origin: Vector3, direction: Vector3?): (boolean, string?)
		return WeaponService:SubmitFire(id, {
			Seq = WeaponService:GetFireSequence(id) + 1,
			WeaponId = "InkAK",
			Origin = origin,
			Direction = direction or LEVEL,
			ClientTime = now() - RTT / 2,
		})
	end

	-- An Ink Grenade throw from the spawn point above `feet` (where the client's thrower stands).
	local function throw(feet: Vector3): (boolean, string?)
		return BombService:SubmitThrow(id, {
			Seq = BombService:GetThrowSequence(id) + 1,
			SubWeaponId = "InkGrenade",
			Origin = ThrowMath.SpawnOrigin(feet, GRENADE.Throw),
			Direction = LEVEL,
			ClientTime = now() - RTT / 2,
		})
	end

	-- The server's copy rises at LAUNCH; the client is TRAIL seconds further up. Returns the client's feet.
	local function launch(): Vector3
		local serverFeet = Vector3.new(0, ALTITUDE, 0)
		serverSees(serverFeet, Vector3.new(0, LAUNCH, 0), now())
		return serverFeet + Vector3.new(0, LAUNCH * TRAIL, 0)
	end

	local function muzzleAbove(feet: Vector3): Vector3
		return ShotMath.GetMuzzle(feet + LIFT, LEVEL)
	end

	t.describe("WeaponService muzzle check", function()
		t.it("accepts a shot fired 0.15 s into an 89 studs/s jump-pad launch (the server's copy 13.35 studs below)", function()
			local clientFeet = launch()
			local origin = muzzleAbove(clientFeet)
			local serverChest = ShotMath.GetChest(ShotMath.GetFeet((root :: BasePart).Position))
			-- beyond the plain tolerance: the history alone refused this shot before the fix
			t.expect((origin - serverChest).Magnitude).toBeGreaterThan(MAX_MUZZLE)
			local ok, reason = shoot(origin)
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(spawned).toBe(1)
			t.expect(categories()).toEqual({})
		end)

		t.it("accepts a shot 30 studs ahead of the server's copy in a 160 studs/s fall (0.3 s round trip)", function()
			WeaponService:SetLatencyOverride(function(_player: Player): number?
				return 0.3 -- a 0.25 s carry: 40 studs, capped at 36
			end)
			local serverFeet = Vector3.new(0, ALTITUDE, 0)
			serverSees(serverFeet, Vector3.new(0, -FALL, 0), now())
			local ok, reason = shoot(muzzleAbove(serverFeet - Vector3.new(0, 30, 0)))
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
		end)

		t.it("refuses the same launch shot from a bot (no latency, no carry)", function()
			fakePlayer = nil
			local ok, reason = shoot(muzzleAbove(launch()))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Muzzle")
			t.expect(categories()).toEqual({}) -- bots are logged, never reported
		end)

		t.it("refuses an origin 20 studs off the launch path (reported Weapon.Muzzle)", function()
			local ok, reason = shoot(muzzleAbove(launch() + Vector3.new(20, 0, 0)))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Muzzle")
			t.expect(categories()).toEqual({ "Weapon.Muzzle/Medium" })
		end)

		t.it("refuses an origin past the 36-stud carry cap (a 160 studs/s fall, 1 s round trip)", function()
			WeaponService:SetLatencyOverride(function(_player: Player): number?
				return 1 -- a 0.6 s carry capped at OriginLeadMax 0.35 s (56 studs), then at 36 studs
			end)
			local serverFeet = Vector3.new(0, ALTITUDE, 0)
			serverSees(serverFeet, Vector3.new(0, -FALL, 0), now())
			local ok, reason = shoot(muzzleAbove(serverFeet - Vector3.new(0, 50, 0)))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Muzzle")
		end)

		t.it("never carries through a wall (a ceiling 5 studs above the server's chest)", function()
			local clientFeet = launch()
			ceiling = ALTITUDE + CHEST + 5
			local ok, reason = shoot(muzzleAbove(clientFeet))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Muzzle")
		end)

		t.it("refuses a standing shooter's origin 13 studs up (nothing to carry)", function()
			local feet = Vector3.new(0, ALTITUDE, 0)
			serverSees(feet, Vector3.zero, now())
			local ok, reason = shoot(muzzleAbove(feet + Vector3.new(0, LAUNCH * TRAIL, 0)))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Muzzle")
		end)
	end)

	t.describe("BombService throw origin check", function()
		t.it("passes a throw 0.15 s into an 89 studs/s launch (13.35 studs above the server's copy) on to the ink check", function()
			local ok, reason = throw(launch())
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoInk") -- the origin passed; the stood-in ink refuses before a bomb spawns
			t.expect(categories()).toEqual({})
		end)

		t.it("refuses the same launch throw from a bot", function()
			fakePlayer = nil
			t.expect(select(2, throw(launch()))).toBe("Origin")
		end)

		t.it("refuses a throw 20 studs off the launch path (reported Bomb.Origin)", function()
			t.expect(select(2, throw(launch() + Vector3.new(20, 0, 0)))).toBe("Origin")
			t.expect(categories()).toEqual({ "Bomb.Origin/Medium" })
		end)

		t.it("refuses a standing thrower's origin 13 studs up", function()
			local feet = Vector3.new(0, ALTITUDE, 0)
			serverSees(feet, Vector3.zero, now())
			t.expect(select(2, throw(feet + Vector3.new(0, LAUNCH * TRAIL, 0)))).toBe("Origin")
		end)
	end)
end
