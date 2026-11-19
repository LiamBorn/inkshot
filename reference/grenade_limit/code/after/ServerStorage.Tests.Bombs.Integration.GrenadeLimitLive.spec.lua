--!strict
--[[
	Integration (playtest, Server datamodel) — the LIVE BombService's grenades per life (grenade limit, user request
	2026-10-10: "only able to throw 2 grenades before death"). Run through the DevBridge:
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Bombs/Integration/GrenadeLimit" })
	A hand-placed bot thrower (Support/Live session) with the limit forced on (BombService:_SetLimitEnforced(true):
	normally only while a match is live): its spawn publishes GrenadesLeft = PerLife, two throws count it down to 0,
	the third is refused (NoGrenades) without spending ink, a new life (splat + session.Revive) refills it, and with
	the limit off nothing is counted. Damage to the session's bots from anyone else is filtered (a human may play).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Support.Live)

local BOMB = (SubWeaponConfig.Subs :: any).InkGrenade
local ATTR = Keys.CombatantAttributes
local GRENADE = "InkGrenade"

return function(t: TestKit.Context)
	local S, why = Live.services()
	if S == nil then
		t.skip("grenade limit integration (" .. tostring(why) .. ")", function() end)
		return
	end
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	if MatchPhases.ControlsLocked(if type(phase) == "string" then phase else nil) then
		t.skip("grenade limit integration (match phase " .. tostring(phase) .. " locks controls)", function() end)
		return
	end
	local arena = Live.findArena(14, 20)
	if arena == nil then
		t.skip("grenade limit integration (no open floor found on the active map)", function() end)
		return
	end

	local session = Live.session(S)
	local forward: Vector3 = arena.Direction
	local feet: Vector3 = arena.Center - forward * 6
	local aim = (forward + Vector3.yAxis * 0.35).Unit
	local thrower: any = nil
	local seq = 0

	local function left(): any
		return thrower.Record:GetAttribute(ATTR.GrenadesLeft)
	end

	-- A full tank, then a throw request like a client's (the server's own spawn point as the origin).
	local function throw(): (boolean, string?)
		S.CharacterService:AddInk(thrower.Id, 100)
		seq += 1
		return S.BombService:SubmitThrow(thrower.Id, {
			Seq = seq,
			SubWeaponId = GRENADE,
			Origin = S.BombService:GetThrowOrigin(thrower.Id),
			Direction = aim,
			ClientTime = Workspace:GetServerTimeNow(),
		})
	end

	local function setup()
		if session.Ready then
			return
		end
		session.Begin()
		S.BombService:_SetLimitEnforced(true)
		thrower = session.SpawnBot("GrenadeLimitThrower", 1, feet, forward)
		task.wait(0.4) -- hit history for the origin check
	end

	t.describe("live grenades per life", function()
		t.beforeEach(setup)

		t.it("a spawn publishes PerLife (2); two throws count it down to 0", function()
			t.expect(BOMB.PerLife).toBe(2)
			t.expect(left()).toBe(2)
			t.expect(S.BombService:GetGrenadesLeft(thrower.Id)).toBe(2)
			local ok, reason = throw()
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(left()).toBe(1)
			task.wait(0.3) -- MinThrowInterval
			local ok2, reason2 = throw()
			t.expect(reason2).toBeNil()
			t.expect(ok2).toBe(true)
			t.expect(left()).toBe(0)
			t.expect(S.BombService:GetGrenadesLeft(thrower.Id)).toBe(0)
		end)

		t.it("refuses a third throw (NoGrenades) without spending ink", function()
			task.wait(0.3)
			S.CharacterService:AddInk(thrower.Id, 100)
			local inkBefore = S.CharacterService:GetInk(thrower.Id)
			local rejectedBefore = S.BombService:GetStats().Rejected.NoGrenades or 0
			local thrownBefore = S.BombService:GetStats().Thrown
			local ok, reason = throw()
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NoGrenades")
			t.expect(S.CharacterService:GetInk(thrower.Id)).toBeCloseTo(inkBefore, 0.2)
			t.expect(S.BombService:GetStats().Rejected.NoGrenades).toBe(rejectedBefore + 1)
			t.expect(S.BombService:GetStats().Thrown).toBe(thrownBefore)
			t.expect(left()).toBe(0)
		end)

		t.it("a new life refills it", function()
			S.DamageService:Kill(thrower.Id, "Environment", nil)
			t.expect(Live.waitFor(function()
				return not S.DamageService:IsAlive(thrower.Id)
			end, 2)).toBe(true)
			session.Revive(thrower, feet, forward)
			t.expect(Live.waitFor(function()
				return left() == 2
			end, 2)).toBe(true)
			task.wait(0.4) -- hit history at the new spot
			local ok, reason = throw()
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(left()).toBe(1)
		end)

		t.it("counts nothing with the limit off (outside a live match)", function()
			S.BombService:_SetLimitEnforced(false)
			task.wait(0.3)
			local ok, reason = throw()
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(left()).toBe(1)
			S.BombService:_SetLimitEnforced(true)
		end)

		t.it("cleans up its bot and restores respawns and the limit rule", function()
			S.BombService:_SetLimitEnforced(nil)
			local ids = table.clone(session.Created)
			session.Cleanup()
			for _, id in ids do
				t.expect(S.CharacterService:GetCombatant(id)).toBeNil()
			end
			t.expect(S.RespawnService:IsEnabled()).toBe(session.RespawnsWereEnabled)
		end)
	end)
end
