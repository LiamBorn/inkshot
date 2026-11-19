#!/usr/bin/env python3
"""Draft R5C (round 4, handed over: shared#16): bomb throw spacing compares client times only.

findings/shared.md #16: RequestGate.CheckSpacing compares ClientTimes, which may sit anywhere in the clock window
(MaxClientTimeSkew 1 s back, MaxFutureSkew 0.25 s ahead), so two throws stamped at opposite edges pass the 0.25 s spacing
while arriving together. The audit's fix: also refuse a throw that ARRIVES too soon after the last accepted arrival.
Built in BombService (the server, mine; RequestGate is audit-gameplay's and stays as it is):
  * ValidationConfig.SubWeapon.MinThrowArrival = 0.1 s (server clock; 0 = off = the old ClientTime-only check): 0.15 s
    under MinThrowInterval for network jitter.
  * checked AFTER the live-match GrenadeCooldown (10 s, no report), so inside a match nothing changes for anyone; outside
    a live match a player's throw arriving < 0.1 s after their last accepted one is "Rate" (Bomb.Rate, Low). Bots: their
    times are the server's (not checked). Spec hook :_SetMinThrowArrival(seconds?).
  * new spec Audit/Server/ThrowArrival (Edit mode, the Bombs/GrenadeCooldown harness).

Check: cd audit-server && python3 tools/check_draft.py tools/draft_r5c_throws.py
"""

NAME = "R5C"
S = "ServerScriptService.Server.Services."
NOTE = "(audit 2026-11-13, round 4: shared#16)"

JOBS = [
    (S + "SecurityService.ValidationConfig", "r5/pulled", [
        ("⇥⇥MinThrowInterval = 0.25, -- ClientTime spacing between accepted throws (s)\n",
         "⇥⇥MinThrowInterval = 0.25, -- ClientTime spacing between accepted throws (s)\n"
         f"⇥⇥-- {NOTE} and by the server's clock: a player's throw must ARRIVE at least this long after their last\n"
         "⇥⇥-- accepted one (s; 0 = off, the ClientTime-only check above). Two ClientTimes stamped at opposite edges of the clock\n"
         "⇥⇥-- window pass that check while arriving together. 0.15 s under MinThrowInterval for network jitter; BombService checks\n"
         "⇥⇥-- it after the live-match GrenadeCooldown, so inside a match the cooldown still answers first\n"
         "⇥⇥MinThrowArrival = 0.1,\n"),
    ]),
    (S + "BombService", "after", [
        ("⇥cooldown (Cooldown, no report) -> origin vs the thrower's history (Origin, Bomb.Origin; an origin\n",
         "⇥cooldown (Cooldown, no report) -> a player's arrival spacing by the server's clock (Rate, Bomb.Rate Low;\n"
         f"⇥Validation.MinThrowArrival, spec hook :_SetMinThrowArrival; {NOTE[1:-1]}) -> origin vs\n"
         "⇥the thrower's history (Origin, Bomb.Origin; an origin\n"),
        ("local cooldownOverride: boolean? = nil\n",
         "local cooldownOverride: boolean? = nil\n"
         f"-- {NOTE} when each combatant's last accepted throw ARRIVED (server clock), and the spec override of\n"
         "-- Validation.MinThrowArrival\n"
         "local lastArrival: { [CombatantId]: number } = {}\n"
         "local arrivalOverride: number? = nil\n"),
        ("⇥⇥return reject(combatantId, \"Cooldown\")\n⇥end\n",
         "⇥⇥return reject(combatantId, \"Cooldown\")\n⇥end\n"
         f"⇥-- {NOTE} the spacing above trusts ClientTime, which may sit anywhere in the clock window: a player's\n"
         "⇥-- throw must also ARRIVE MinThrowArrival s after their last accepted one (bots' times are the server's)\n"
         "⇥local arrivalGap = if arrivalOverride ~= nil then arrivalOverride else VALIDATION.MinThrowArrival\n"
         "⇥local lastAt = lastArrival[combatantId]\n"
         "⇥if player ~= nil and arrivalGap > 0 and lastAt ~= nil and time - lastAt < arrivalGap then\n"
         "⇥⇥report(player, \"Bomb.Rate\", \"Low\", string.format(\"arrived %.3f s after the last accepted throw\", time - lastAt))\n"
         "⇥⇥return reject(combatantId, \"Rate\")\n"
         "⇥end\n"),
        ("⇥RequestGate.CommitTime(entry, STREAM, throw.ClientTime)\n",
         "⇥RequestGate.CommitTime(entry, STREAM, throw.ClientTime)\n"
         f"⇥lastArrival[combatantId] = time -- {NOTE}\n"),
        ("⇥cooldownOverride = enforced\nend\n",
         "⇥cooldownOverride = enforced\nend\n\n"
         f"-- {NOTE} Specs only: Validation.MinThrowArrival instead of the config (0 = off; nil restores it).\n"
         "function BombService:_SetMinThrowArrival(seconds: number?)\n"
         "⇥assert(RunService:IsStudio(), \"BombService:_SetMinThrowArrival is a spec hook (Studio only)\")\n"
         "⇥arrivalOverride = seconds\n"
         "end\n"),
        ("⇥⇥grenadeLocks[id] = nil -- (2026-10-16) its record leaves with it\n",
         "⇥⇥grenadeLocks[id] = nil -- (2026-10-16) its record leaves with it\n"
         f"⇥⇥lastArrival[id] = nil -- {NOTE}\n"),
    ]),
]

SPEC = '''--!strict
--[[
	Audit/Server (2026-11-13, round 4: shared#16), Edit mode: BombService's throw spacing by ARRIVAL. RequestGate's 0.25 s
	spacing compares ClientTimes, which may sit anywhere in the clock window (1 s back, 0.25 s ahead), so two throws stamped
	at opposite edges passed it while arriving together. Now a player's throw must also arrive
	ValidationConfig.SubWeapon.MinThrowArrival (0.1 s) after their last accepted one ("Rate", Bomb.Rate Low, no ink); 0 = the
	old ClientTime-only check. Checked after the live-match cooldown, so inside a match the cooldown answers first.
	The Bombs/GrenadeCooldown harness: fresh service stand-ins for one fake player combatant (a new id per test), the
	combatant ALTITUDE studs up; skipped in a running game (the live services are never patched).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local ValidationConfig = require(ServerScriptService.Server.Services.SecurityService.ValidationConfig)

local ATTR = Keys.CombatantAttributes
local FEET_TO_ROOT = Vector3.zero - ShotMath.GetFeet(Vector3.zero)
local ALTITUDE = 4200
local FIRST_ID = 987900
local THROW_DIRECTION = Vector3.new(0, 0.5, -1).Unit
local STAND_INS: { [string]: { string } } = {
⇥CharacterService = { "GetCombatant", "GetState", "GetRootPart", "TryConsumeInk" },
⇥ProjectileService = { "GetChestDistance", "GetObservedVelocity" },
⇥SecurityService = { "ReportViolation" },
⇥DamageService = { "IsAlive" },
⇥MovementValidationService = { "GetSpeedEnvelope" },
⇥NetServer = { "FireAll" },
}

return function(t: TestKit.Context)
⇥t.describe("ValidationConfig", function()
⇥⇥t.it("throws must also arrive 0.1 s apart (server clock), under the 0.25 s ClientTime spacing", function()
⇥⇥⇥t.expect(ValidationConfig.SubWeapon.MinThrowArrival).toBeCloseTo(0.1, 1e-9)
⇥⇥⇥t.expect(ValidationConfig.SubWeapon.MinThrowArrival < ValidationConfig.SubWeapon.MinThrowInterval).toBe(true)
⇥⇥end)
⇥end)

⇥if RunService:IsRunning() then
⇥⇥t.skip("BombService arrival spacing (Edit mode only: the live services are never patched)", function() end)
⇥⇥return
⇥end
⇥local Services = ServerScriptService.Server.Services
⇥local modules: { [string]: any } = {
⇥⇥CharacterService = (require :: any)(Services.CharacterService),
⇥⇥ProjectileService = (require :: any)(Services.ProjectileService),
⇥⇥SecurityService = (require :: any)(Services.SecurityService),
⇥⇥DamageService = (require :: any)(Services.DamageService),
⇥⇥MovementValidationService = (require :: any)(Services.MovementValidationService),
⇥⇥NetServer = ((require :: any)(ReplicatedStorage.Shared.Networking.Net)).Server,
⇥}
⇥local BombService = (require :: any)(Services.BombService)

⇥local saved: { [string]: { [string]: any } } = {}
⇥local nextId = FIRST_ID
⇥local id = 0
⇥local record: Folder? = nil
⇥local root: BasePart? = nil
⇥local inkCalls = 0
⇥local reports: { string } = {}

⇥local function now(): number
⇥⇥return Workspace:GetServerTimeNow()
⇥end

⇥-- a throw stamped `lead` s off the server clock (negative: in the past)
⇥local function throwAt(lead: number): (boolean, string?)
⇥⇥return BombService:SubmitThrow(id, {
⇥⇥⇥Seq = BombService:GetThrowSequence(id) + 1,
⇥⇥⇥SubWeaponId = "InkGrenade",
⇥⇥⇥Origin = BombService:GetThrowOrigin(id),
⇥⇥⇥Direction = THROW_DIRECTION,
⇥⇥⇥ClientTime = now() + lead,
⇥⇥})
⇥end

⇥t.beforeEach(function()
⇥⇥nextId += 1
⇥⇥id = nextId
⇥⇥inkCalls = 0
⇥⇥table.clear(reports)
⇥⇥local folder = Instance.new("Folder")
⇥⇥folder.Name = "ThrowArrivalSpec"
⇥⇥folder:SetAttribute(ATTR.SubWeaponId, "InkGrenade")
⇥⇥record = folder
⇥⇥local part = Instance.new("Part")
⇥⇥part.Name = "ThrowArrivalSpecRoot"
⇥⇥part.Position = Vector3.new(0, ALTITUDE, 0) + FEET_TO_ROOT
⇥⇥root = part
⇥⇥local combatant = { Id = id, Name = "ThrowArrivalSpec", Player = { Name = "ThrowArrivalSpecPlayer", UserId = -1 }, Record = folder, PaintOwnerId = 1 }
⇥⇥for service, names in STAND_INS do
⇥⇥⇥local copy: { [string]: any } = {}
⇥⇥⇥for _, name in names do
⇥⇥⇥⇥copy[name] = rawget(modules[service], name)
⇥⇥⇥end
⇥⇥⇥saved[service] = copy
⇥⇥end
⇥⇥local CharacterService = modules.CharacterService
⇥⇥CharacterService.GetCombatant = function(_self: any, which: number): any
⇥⇥⇥return if which == id then combatant else nil
⇥⇥end
⇥⇥CharacterService.GetState = function(_self: any, _which: number): any
⇥⇥⇥return CharacterState.Id.KidGround
⇥⇥end
⇥⇥CharacterService.GetRootPart = function(_self: any, _which: number): any
⇥⇥⇥return root
⇥⇥end
⇥⇥CharacterService.TryConsumeInk = function(_self: any, _which: number, _amount: number): boolean
⇥⇥⇥inkCalls += 1
⇥⇥⇥return true
⇥⇥end
⇥⇥modules.ProjectileService.GetChestDistance = function(_self: any, ...: any): number?
⇥⇥⇥return nil
⇥⇥end
⇥⇥modules.ProjectileService.GetObservedVelocity = function(_self: any, ...: any): Vector3?
⇥⇥⇥return nil
⇥⇥end
⇥⇥modules.SecurityService.ReportViolation = function(_self: any, _player: any, category: string, severity: string, _detail: string?)
⇥⇥⇥table.insert(reports, category .. "/" .. severity)
⇥⇥end
⇥⇥modules.DamageService.IsAlive = function(_self: any, _which: number): boolean
⇥⇥⇥return true
⇥⇥end
⇥⇥modules.MovementValidationService.GetSpeedEnvelope = function(_self: any, _which: number): number
⇥⇥⇥return 30
⇥⇥end
⇥⇥modules.NetServer.FireAll = function(_name: string, _payload: any): boolean
⇥⇥⇥return true
⇥⇥end
⇥⇥BombService:_SetCooldownEnforced(false) -- outside a live match: no 10 s cooldown
⇥end)

⇥t.afterEach(function()
⇥⇥BombService:Clear("Spec")
⇥⇥BombService:_SetGrenadeLockedUntil(id, nil)
⇥⇥BombService:_SetCooldownEnforced(nil)
⇥⇥BombService:_SetMinThrowArrival(nil)
⇥⇥for service, copy in saved do
⇥⇥⇥for _, name in STAND_INS[service] do
⇥⇥⇥⇥modules[service][name] = copy[name]
⇥⇥⇥end
⇥⇥end
⇥⇥table.clear(saved)
⇥⇥if record ~= nil then
⇥⇥⇥record:Destroy()
⇥⇥⇥record = nil
⇥⇥end
⇥⇥if root ~= nil then
⇥⇥⇥root:Destroy()
⇥⇥⇥root = nil
⇥⇥end
⇥end)

⇥t.describe("BombService arrival spacing (shared#16)", function()
⇥⇥t.it("two throws stamped at opposite edges of the clock window: the second is refused (Rate, Low report, no ink)", function()
⇥⇥⇥local ok, reason = throwAt(-0.9)
⇥⇥⇥t.expect(reason).toBeNil()
⇥⇥⇥t.expect(ok).toBe(true)
⇥⇥⇥ok, reason = throwAt(0.2) -- 1.1 s later by ClientTime: the old check passes it
⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥t.expect(reason).toBe("Rate")
⇥⇥⇥t.expect(reports).toEqual({ "Bomb.Rate/Low" })
⇥⇥⇥t.expect(inkCalls).toBe(1)
⇥⇥end)

⇥⇥t.it("the switch at 0 keeps the old ClientTime-only check: the same pair passes", function()
⇥⇥⇥BombService:_SetMinThrowArrival(0)
⇥⇥⇥t.expect((throwAt(-0.9))).toBe(true)
⇥⇥⇥local ok, reason = throwAt(0.2)
⇥⇥⇥t.expect(reason).toBeNil()
⇥⇥⇥t.expect(ok).toBe(true)
⇥⇥⇥t.expect(reports).toEqual({})
⇥⇥end)

⇥⇥t.it("an honest throw that arrives after the spacing passes", function()
⇥⇥⇥t.expect((throwAt(0))).toBe(true)
⇥⇥⇥task.wait(ValidationConfig.SubWeapon.MinThrowInterval + 0.05)
⇥⇥⇥local ok, reason = throwAt(0)
⇥⇥⇥t.expect(reason).toBeNil()
⇥⇥⇥t.expect(ok).toBe(true)
⇥⇥⇥t.expect(reports).toEqual({})
⇥⇥end)

⇥⇥t.it("inside a live match the cooldown answers first (Cooldown, no report)", function()
⇥⇥⇥BombService:_SetCooldownEnforced(true)
⇥⇥⇥t.expect((throwAt(-0.9))).toBe(true)
⇥⇥⇥local ok, reason = throwAt(0.2)
⇥⇥⇥t.expect(ok).toBe(false)
⇥⇥⇥t.expect(reason).toBe("Cooldown")
⇥⇥⇥t.expect(reports).toEqual({})
⇥⇥end)
⇥end)
end
'''

NEW_MODULES = [
    ("ServerStorage.Tests.Audit.Server", "ThrowArrival.spec", SPEC),
]
