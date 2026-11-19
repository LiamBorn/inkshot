--!strict
--[[
	Bombs/GrenadeCooldown (2026-10-16, GameplayHUDNew D10; reference/gameplay_hud_new/build/server/CHANGES.md), Edit
	mode: BombService's throw cooldown. Every accepted throw starts SubWeaponConfig.GrenadeCooldown (10 s) while a match
	is live, replicated as the record attribute GrenadeLockedUntil (ServerTime), which the HUD's G ability slot counts
	down; a throw during it is refused with "Cooldown" (no security report, no ink); the 0.25 s spacing ("Rate", reported)
	is still checked first; a refused throw starts no cooldown; outside a live match nothing is throttled.
	Fresh module copies (the TestRunner's FreshRequire, the Weapons/OriginLead pattern): CharacterService /
	DamageService / SecurityService / MovementValidationService calls, ProjectileService's hit-history queries and
	Net.Server's BombEvent sends are stood in for one fake player combatant (a new id per test) and put back afterwards;
	the combatant stands ALTITUDE studs up so BombService's own line of sight casts meet nothing. Enforcement is forced
	with BombService:_SetCooldownEnforced (Edit mode has no live match).
	Skipped in a running game: the live services are never patched.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local ATTR = Keys.CombatantAttributes
local LOCKED_UNTIL: string = (ATTR :: any).GrenadeLockedUntil or "GrenadeLockedUntil"
local GRENADE = (SubWeaponConfig.Subs :: any).InkGrenade
local FEET_TO_ROOT = Vector3.zero - ShotMath.GetFeet(Vector3.zero) -- root position = feet + this
local ALTITUDE = 4000
local FIRST_ID = 987700
local THROW_DIRECTION = Vector3.new(0, 0.5, -1).Unit
local ValidationConfig = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig) -- (audit 2026-11-12, D4 / shared#3) server only
local SPACING = ValidationConfig.SubWeapon.MinThrowInterval + 0.05
local STAND_INS: { [string]: { string } } = {
	CharacterService = { "GetCombatant", "GetState", "GetRootPart", "TryConsumeInk" },
	ProjectileService = { "GetChestDistance", "GetObservedVelocity" },
	SecurityService = { "ReportViolation" },
	DamageService = { "IsAlive" },
	MovementValidationService = { "GetSpeedEnvelope" },
	NetServer = { "FireAll" },
}

return function(t: TestKit.Context)
	t.describe("SubWeaponConfig", function()
		t.it("a 10 s throw cooldown; the 50 ink cost and the 0.25 s spacing stay", function()
			t.expect((SubWeaponConfig :: any).GrenadeCooldown).toBe(10)
			t.expect(GRENADE.InkCost).toBe(50)
			t.expect(ValidationConfig.SubWeapon.MinThrowInterval).toBeCloseTo(0.25, 1e-9)
		end)
	end)

	if RunService:IsRunning() then
		t.skip("BombService throw cooldown (Edit mode only: the live services are never patched)", function() end)
		return
	end
	local Services = ServerScriptService.Server.Services
	local modules: { [string]: any } = {
		CharacterService = (require :: any)(Services.CharacterService),
		ProjectileService = (require :: any)(Services.ProjectileService),
		SecurityService = (require :: any)(Services.SecurityService),
		DamageService = (require :: any)(Services.DamageService),
		MovementValidationService = (require :: any)(Services.MovementValidationService),
		NetServer = ((require :: any)(ReplicatedStorage.Shared.Networking.Net)).Server,
	}
	local BombService = (require :: any)(Services.BombService)

	local saved: { [string]: { [string]: any } } = {}
	local nextId = FIRST_ID
	local id = 0
	local record: Folder? = nil
	local root: BasePart? = nil
	local inkOk = true
	local inkCalls = 0
	local reports: { string } = {}

	local function now(): number
		return Workspace:GetServerTimeNow()
	end

	local function throw(): (boolean, string?)
		return BombService:SubmitThrow(id, {
			Seq = BombService:GetThrowSequence(id) + 1,
			SubWeaponId = "InkGrenade",
			Origin = BombService:GetThrowOrigin(id),
			Direction = THROW_DIRECTION,
			ClientTime = now(),
		})
	end

	local function rejected(reason: string): number
		return BombService:GetStats().Rejected[reason] or 0
	end

	t.beforeEach(function()
		nextId += 1
		id = nextId
		inkOk = true
		inkCalls = 0
		table.clear(reports)
		local folder = Instance.new("Folder")
		folder.Name = "GrenadeCooldownSpec"
		folder:SetAttribute(ATTR.SubWeaponId, "InkGrenade")
		record = folder
		local part = Instance.new("Part")
		part.Name = "GrenadeCooldownSpecRoot"
		part.Position = Vector3.new(0, ALTITUDE, 0) + FEET_TO_ROOT
		root = part
		local combatant = { Id = id, Name = "GrenadeCooldownSpec", Player = { Name = "GrenadeCooldownSpecPlayer", UserId = -1 }, Record = folder, PaintOwnerId = 1 }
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
		CharacterService.GetRootPart = function(_self: any, _which: number): any
			return root
		end
		CharacterService.TryConsumeInk = function(_self: any, _which: number, _amount: number): boolean
			inkCalls += 1
			return inkOk
		end
		modules.ProjectileService.GetChestDistance = function(_self: any, ...: any): number?
			return nil -- no history: the newest position (the server's own spawn point) decides
		end
		modules.ProjectileService.GetObservedVelocity = function(_self: any, ...: any): Vector3?
			return nil
		end
		modules.SecurityService.ReportViolation = function(_self: any, _player: any, category: string, severity: string, _detail: string?)
			table.insert(reports, category .. "/" .. severity)
		end
		modules.DamageService.IsAlive = function(_self: any, _which: number): boolean
			return true
		end
		modules.MovementValidationService.GetSpeedEnvelope = function(_self: any, _which: number): number
			return 30
		end
		modules.NetServer.FireAll = function(_name: string, _payload: any): boolean
			return true
		end
		BombService:_SetCooldownEnforced(true)
	end)

	t.afterEach(function()
		BombService:Clear("Spec") -- the spawned bombs never step in Edit mode (BombEvent sends still stood in)
		BombService:_SetGrenadeLockedUntil(id, nil)
		BombService:_SetCooldownEnforced(nil)
		for service, copy in saved do
			for _, name in STAND_INS[service] do
				modules[service][name] = copy[name]
			end
		end
		table.clear(saved)
		if record ~= nil then
			record:Destroy()
			record = nil
		end
		if root ~= nil then
			root:Destroy()
			root = nil
		end
	end)

	t.describe("BombService throw cooldown", function()
		t.it("an accepted throw starts a 10 s cooldown, replicated as GrenadeLockedUntil (ServerTime)", function()
			local before = now()
			local ok, reason = throw()
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			local lockedUntil = BombService:GetGrenadeLockedUntil(id)
			t.expect(lockedUntil).never.toBeNil()
			t.expect(math.abs((lockedUntil or 0) - (before + 10)) < 0.5).toBe(true)
			t.expect((record :: Folder):GetAttribute(LOCKED_UNTIL)).toBe(lockedUntil)
		end)

		t.it("a throw during the cooldown is refused with Cooldown: no security report, no ink", function()
			t.expect((throw())).toBe(true)
			task.wait(SPACING)
			local before = rejected("Cooldown")
			local ok, reason = throw()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Cooldown")
			t.expect(rejected("Cooldown")).toBe(before + 1)
			t.expect(inkCalls).toBe(1)
			t.expect(reports).toEqual({})
		end)

		t.it("the 0.25 s spacing is still checked first (Rate, reported)", function()
			t.expect((throw())).toBe(true)
			local ok, reason = throw() -- the same moment: inside MinThrowInterval
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("Rate")
			t.expect(reports).toEqual({ "Bomb.Rate/Medium" })
		end)

		t.it("throws again once the cooldown has passed, which starts a new one", function()
			t.expect((throw())).toBe(true)
			BombService:_SetGrenadeLockedUntil(id, now() - 0.01) -- counted down
			task.wait(SPACING)
			local before = now()
			local ok, reason = throw()
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(math.abs((BombService:GetGrenadeLockedUntil(id) or 0) - (before + 10)) < 0.5).toBe(true)
		end)

		t.it("a refused throw (no ink) starts no cooldown", function()
			inkOk = false
			local ok, reason = throw()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoInk")
			t.expect(BombService:GetGrenadeLockedUntil(id)).toBeNil()
			t.expect((record :: Folder):GetAttribute(LOCKED_UNTIL)).toBeNil()
		end)

		t.it("outside a live match nothing is throttled and no cooldown is written", function()
			BombService:_SetCooldownEnforced(false)
			t.expect((throw())).toBe(true)
			t.expect(BombService:GetGrenadeLockedUntil(id)).toBeNil()
			t.expect((record :: Folder):GetAttribute(LOCKED_UNTIL)).toBeNil()
			BombService:_SetGrenadeLockedUntil(id, now() + 5) -- one left over from a live phase
			task.wait(SPACING)
			local ok, reason = throw()
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
		end)

		t.it("clearing the cooldown clears its attribute", function()
			local untilTime = now() + 10
			BombService:_SetGrenadeLockedUntil(id, untilTime)
			t.expect(BombService:GetGrenadeLockedUntil(id)).toBe(untilTime)
			t.expect((record :: Folder):GetAttribute(LOCKED_UNTIL)).toBe(untilTime)
			BombService:_SetGrenadeLockedUntil(id, nil)
			t.expect(BombService:GetGrenadeLockedUntil(id)).toBeNil()
			t.expect((record :: Folder):GetAttribute(LOCKED_UNTIL)).toBeNil()
		end)
	end)
end
