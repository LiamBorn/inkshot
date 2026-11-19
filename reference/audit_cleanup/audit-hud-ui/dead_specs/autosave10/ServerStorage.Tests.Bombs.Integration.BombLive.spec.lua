--!strict
--[[
	Integration (playtest, Server datamodel) — the LIVE BombService with DamageService, PaintService,
	TurfGridService and SpecialService on the loaded map. Run through the DevBridge:
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Bombs/Integration" })
	A bot thrower (team 1) throws a Ink Grenade with the same SubmitThrow a player's RequestThrowBomb
	reaches; the aim is solved with the shared BombSim against the live world so a target bot (team 2)
	stands where the bomb explodes, a second hostile bot further out (falloff) and a teammate inside
	the radius (no friendly damage). Checks the event sequence, the fuse, paint ownership, the thrower's
	special gauge charging from bomb paint, damage + elimination attribution, ink cost, forged requests
	(bots and the Studio player through Net) and cleanup. RespawnService is suspended while the
	hand-placed bots exist; damage to them from anyone else is filtered (a human may be playing).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local SubWeaponConfig = require(ReplicatedStorage.Shared.Config.SubWeaponConfig)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local WorldQuery = require(ReplicatedStorage.Shared.Weapons.WorldQuery)
local BlastMath = require(ReplicatedStorage.Shared.Weapons.Subs.BlastMath)
local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)
local ThrowMath = require(ReplicatedStorage.Shared.Weapons.Subs.ThrowMath)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Support.Live)

local BOMB = (SubWeaponConfig.Subs :: any).InkGrenade
local STEP = SubWeaponConfig.Framework.SimulationStep
local SPLAT_BOMB = "InkGrenade"
local WOUNDED_HP = 60 -- wave H: the centre target's HP before the throw (a grenade alone deals 140 of 200)

return function(t: TestKit.Context)
	local S, why = Live.services()
	if S == nil then
		t.skip("bomb integration (" .. tostring(why) .. ")", function() end)
		return
	end
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	if MatchPhases.ControlsLocked(if type(phase) == "string" then phase else nil) then
		t.skip("bomb integration (match phase " .. tostring(phase) .. " locks controls)", function() end)
		return
	end
	local arena = Live.findArena(18, 20)
	if arena == nil then
		t.skip("bomb integration (no open floor found on the active map)", function() end)
		return
	end

	local session = Live.session(S)
	local center: Vector3 = arena.Center
	local forward: Vector3 = arena.Direction
	local side = Vector3.yAxis:Cross(forward).Unit
	local throwerFeet = center - forward * 9
	local query = WorldQuery.new()
	local world: BombSim.World = {
		Raycast = function(origin: Vector3, displacement: Vector3): BombSim.Hit?
			return query:Cast(origin, displacement)
		end,
	}

	local thrower: any = nil
	local target: any = nil
	local farTarget: any = nil
	local teammate: any = nil
	local aim: Vector3 = forward
	local predicted: Vector3 = center
	local events: { any } = {}
	local damaged: { any } = {}
	local eliminations: { any } = {}
	local connections: { any } = {}
	local seq = 0
	local throwBombId: number? = nil
	local explosion: Vector3 = center
	local pointsBefore = 0

	-- The explosion point of a throw from a still thrower (the same simulation the server runs).
	local function simulate(origin: Vector3, direction: Vector3): Vector3?
		local state = BombSim.newState(origin, ThrowMath.LaunchVelocity(direction, BOMB.Throw))
		local params = BlastMath.BombParams(BOMB)
		local stepEvents: { BombSim.Event } = {}
		for _ = 1, 600 do
			table.clear(stepEvents)
			BombSim.Step(state, params, world, STEP, stepEvents)
			for _, event in stepEvents do
				if event.Kind == "Explode" then
					return event.Position
				end
			end
			if not state.Alive then
				return nil
			end
		end
		return nil
	end

	-- The aim (pitch along `forward`) whose explosion lands closest to `distance` from the origin.
	local function solveAim(origin: Vector3, distance: number): (Vector3, Vector3?)
		local bestDirection, bestPoint, bestError = forward, nil :: Vector3?, math.huge
		for pitch = -0.6, 0.5, 0.02 do
			local direction = (forward * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)).Unit
			local point = simulate(origin, direction)
			if point ~= nil then
				local flat = Vector3.new(point.X - origin.X, 0, point.Z - origin.Z).Magnitude
				local miss = math.abs(flat - distance)
				if miss < bestError then
					bestDirection, bestPoint, bestError = direction, point, miss
				end
			end
		end
		return bestDirection, bestPoint
	end

	local function request(combatant: any, overrides: { [string]: any }?): any
		seq += 1
		local payload: { [string]: any } = {
			Seq = seq,
			SubWeaponId = SPLAT_BOMB,
			Origin = S.BombService:GetThrowOrigin(combatant.Id),
			Direction = aim,
			ClientTime = Workspace:GetServerTimeNow(),
		}
		if overrides ~= nil then
			for key, value in overrides do
				payload[key] = value
			end
		end
		return payload
	end

	local function eventsFor(bombId: number?): { any }
		local list = {}
		for _, event in events do
			if event.BombId == bombId then
				table.insert(list, event)
			end
		end
		return list
	end

	local function hitsOn(victimId: number): { any }
		local list = {}
		for _, entry in damaged do
			if entry.Request.VictimId == victimId and entry.Request.AttackerId == thrower.Id then
				table.insert(list, entry)
			end
		end
		return list
	end

	local function setup()
		if session.Ready then
			return
		end
		session.Begin()
		table.insert(connections, S.BombService.BombEvent:Connect(function(event: any)
			table.insert(events, event)
		end))
		table.insert(connections, S.DamageService.Damaged:Connect(function(damageRequest: any, result: any)
			table.insert(damaged, { Request = damageRequest, Result = result })
		end))
		table.insert(connections, S.DamageService.Eliminated:Connect(function(event: any)
			table.insert(eliminations, event)
		end))
		thrower = session.SpawnBot("BombSpecThrower", 1, throwerFeet, forward)
		local origin = S.BombService:GetThrowOrigin(thrower.Id)
		local direction, point = solveAim(origin, 20)
		aim = direction
		predicted = point or (center + forward * 11)
		local ground = predicted - Vector3.new(0, BOMB.Bounce.SurfaceOffset, 0)
		target = session.SpawnBot("BombSpecTarget", 2, ground, -forward)
		farTarget = session.SpawnBot("BombSpecFar", 2, ground + side * 8, -forward)
		teammate = session.SpawnBot("BombSpecMate", 1, ground - side * 5, -forward)
		session.FriendlyFloor(target, ground, 3)
		session.FriendlyFloor(farTarget, ground + side * 8, 3)
		task.wait(0.4) -- hit history for the origin check
	end

	t.describe("live Ink Grenade", function()
		t.beforeEach(setup)

		t.it("a bot's throw is accepted, costs its ink, arms on the floor and explodes after the fuse", function()
			t.expect(thrower).never.toBeNil()
			pointsBefore = S.SpecialService:GetPoints(thrower.Id)
			-- Wave H (Chat 32): 200 HP and a 140-damage grenade: one alone never splats a healthy combatant,
			-- so the centre target is wounded first (no attacker: the splat is still the thrower's alone).
			S.DamageService:ApplyDamage({
				VictimId = target.Id,
				Amount = S.DamageService:GetMaxHealth(target.Id) - WOUNDED_HP,
				SourceKind = "Environment",
			})
			local inkBefore = S.CharacterService:GetInk(thrower.Id)
			local ok, reason = S.BombService:SubmitThrow(thrower.Id, request(thrower))
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(S.CharacterService:GetInk(thrower.Id)).toBeCloseTo(inkBefore - BOMB.InkCost, 0.2)
			local thrown = events[#events]
			t.expect(thrown.Kind).toBe("Thrown")
			t.expect(thrown.OwnerId).toBe(thrower.Id)
			throwBombId = thrown.BombId
			local exploded = Live.waitFor(function()
				for _, event in eventsFor(throwBombId) do
					if event.Kind == "Exploded" then
						return event
					end
				end
				return nil
			end, 4)
			t.expect(exploded).never.toBeNil()
			local list = eventsFor(throwBombId)
			local armed = nil
			for _, event in list do
				if event.Kind == "Bounced" and event.FuseEndsAt ~= nil and armed == nil then
					armed = event
				end
			end
			t.expect(armed).never.toBeNil()
			t.expect(armed.FuseEndsAt - armed.ServerTime).toBeCloseTo(BOMB.Fuse - STEP, 0.02)
			t.expect(exploded.ServerTime).toBeCloseTo(armed.FuseEndsAt, 0.02)
			explosion = exploded.Position
			t.expect((explosion - predicted).Magnitude).toBeLessThan(1.5)
		end)

		t.it("paints the blast in the thrower's ink and charges the thrower's special gauge", function()
			local ground = explosion - Vector3.new(0, BOMB.Bounce.SurfaceOffset, 0)
			local sample = S.TurfGridService:GetOwnerAt(ground + Vector3.new(0, 0.05, 0), Vector3.yAxis, 1)
			t.expect(sample.OwnerId).toBe(thrower.PaintOwnerId)
			local edge = S.TurfGridService:GetOwnerAt(ground + side * 6 + Vector3.new(0, 0.05, 0), Vector3.yAxis, 1)
			t.expect(edge.OwnerId).toBe(thrower.PaintOwnerId)
			t.expect(S.SpecialService:GetPoints(thrower.Id)).toBeGreaterThan(pointsBefore)
			t.expect(S.BombService:GetStats().PaintClaimedCells).toBeGreaterThan(0)
		end)

		t.it("deals full damage at the centre, falloff further out, nothing to a teammate", function()
			local centerHits = hitsOn(target.Id)
			t.expect(#centerHits).toBe(1)
			local hit = centerHits[1]
			t.expect(hit.Request.SourceKind).toBe("Bomb")
			t.expect(hit.Request.SubWeaponId).toBe(SPLAT_BOMB)
			-- wave H: 140 inside 2 studs of the victim point (feet + 2.8); the bomb rests ~2 studs from it
			local centerFeet = session.Feet(target) :: Vector3
			local centerDistance = (BlastMath.VictimPoint(centerFeet, BOMB.Blast) - explosion).Magnitude
			t.expect(hit.Request.Amount).toBeCloseTo(BlastMath.Damage(centerDistance, BOMB.Blast) :: number, 0.05)
			t.expect(hit.Request.Amount).toBeGreaterThan(BOMB.Blast.DamageMax - 10)
			t.expect(hit.Result.Killed).toBe(true) -- the wounded target (WOUNDED_HP + some regen < 140)
			local farHits = hitsOn(farTarget.Id)
			t.expect(#farHits).toBe(1)
			local farFeet = session.Feet(farTarget) :: Vector3
			local distance = (BlastMath.VictimPoint(farFeet, BOMB.Blast) - explosion).Magnitude
			t.expect(farHits[1].Request.Amount).toBeCloseTo(BlastMath.Damage(distance, BOMB.Blast) :: number, 0.05)
			t.expect(farHits[1].Request.Amount).toBeLessThan(100)
			t.expect(#hitsOn(teammate.Id)).toBe(0)
			local elimination = nil
			for _, event in eliminations do
				if event.VictimId == target.Id then
					elimination = event
				end
			end
			t.expect(elimination).never.toBeNil()
			t.expect(elimination.KillerId).toBe(thrower.Id)
			t.expect(elimination.SourceKind).toBe("Bomb")
			t.expect(elimination.SubWeaponId).toBe(SPLAT_BOMB)
		end)

		t.it("rejects forged and invalid bot requests", function()
			local function expectReject(payload: any, reason: string)
				local ok, why2 = S.BombService:SubmitThrow(thrower.Id, payload)
				t.expect(ok).toBe(false)
				t.expect(why2).toBe(reason)
			end
			task.wait(0.3)
			-- Not enough ink for another bomb (the throw costs 50 since 2026-10-10, so the kid refill since the
			-- first throw could cover it: drain the tank below the cost first).
			local surplus = S.CharacterService:GetInk(thrower.Id) - (BOMB.InkCost - 15)
			if surplus > 0 then
				S.CharacterService:TryConsumeInk(thrower.Id, surplus)
			end
			expectReject(request(thrower), "NoInk")
			S.CharacterService:AddInk(thrower.Id, 100)
			expectReject(request(thrower, { Direction = Vector3.new(3, 0, 0) }), "Malformed")
			expectReject(request(thrower, { Origin = Vector3.new(0 / 0, 0, 0) }), "Malformed")
			expectReject({ Seq = seq + 1, SubWeaponId = SPLAT_BOMB }, "Malformed")
			expectReject(request(thrower, { SubWeaponId = "InkMine" }), "NotEquipped")
			expectReject(request(thrower, { ClientTime = Workspace:GetServerTimeNow() - 5 }), "ClockSkew")
			expectReject(request(thrower, { Origin = S.BombService:GetThrowOrigin(thrower.Id) + forward * 40 }), "Origin")
			S.CharacterService:SetState(thrower.Id, CharacterState.Id.SquidDry, "Chat11Spec")
			expectReject(request(thrower), "CannotThrow")
			S.CharacterService:SetState(thrower.Id, CharacterState.Id.KidGround, "Chat11Spec")
			-- A valid throw, then the same ClientTime again (too soon), a replay and a Seq jump.
			-- (2026-10-16, GameplayHUDNew D10) the first test's throw may have started the 10 s throw cooldown (a live
			-- match): cleared, so this one is accepted
			S.BombService:_SetGrenadeLockedUntil(thrower.Id, nil)
			local valid = request(thrower)
			local okThrow = S.BombService:SubmitThrow(thrower.Id, valid)
			t.expect(okThrow).toBe(true)
			S.CharacterService:AddInk(thrower.Id, 100)
			expectReject(request(thrower, { ClientTime = valid.ClientTime }), "Rate")
			expectReject(valid, "Duplicate")
			expectReject(request(thrower, { Seq = seq + 5000 }), "SequenceJump")
			local rejected = S.BombService:GetStats().Rejected
			t.expect(rejected.Malformed).toBeGreaterThanOrEqual(3)
		end)

		t.it("(2026-10-16, GameplayHUDNew D10) starts the 10 s throw cooldown: an early throw is refused with Cooldown", function()
			S.BombService:_SetCooldownEnforced(true)
			local ok, problem = pcall(function()
				S.BombService:_SetGrenadeLockedUntil(thrower.Id, nil)
				S.CharacterService:AddInk(thrower.Id, 100)
				task.wait(0.3) -- past MinThrowInterval since the last accepted throw
				local before = Workspace:GetServerTimeNow()
				local thrown, why = S.BombService:SubmitThrow(thrower.Id, request(thrower))
				t.expect(why).toBeNil()
				t.expect(thrown).toBe(true)
				local lockedUntil = S.BombService:GetGrenadeLockedUntil(thrower.Id)
				t.expect(lockedUntil).never.toBeNil()
				t.expect(math.abs((lockedUntil or 0) - (before + (SubWeaponConfig :: any).GrenadeCooldown)) < 0.5).toBe(true)
				t.expect(thrower.Record:GetAttribute("GrenadeLockedUntil")).toBe(lockedUntil)
				S.CharacterService:AddInk(thrower.Id, 100)
				local inkBefore = S.CharacterService:GetInk(thrower.Id)
				task.wait(0.3)
				local again, reason = S.BombService:SubmitThrow(thrower.Id, request(thrower))
				t.expect(again).toBe(false)
				t.expect(reason).toBe("Cooldown")
				t.expect(S.CharacterService:GetInk(thrower.Id)).toBeGreaterThanOrEqual(inkBefore - 0.5) -- no ink paid
			end)
			S.BombService:_SetCooldownEnforced(nil)
			S.BombService:_SetGrenadeLockedUntil(thrower.Id, nil)
			if not ok then
				t.fail(tostring(problem))
			end
		end)

		t.it("rejects a Studio player's malformed and forged throws through Net", function()
			local player = Players:GetPlayers()[1]
			local combatant = if player ~= nil then S.CharacterService:GetCombatantByPlayer(player) else nil
			if player == nil or combatant == nil then
				return -- no player in this playtest (bots only)
			end
			local liveSeq = S.BombService:GetThrowSequence(combatant.Id)
			local schemaBefore = S.SecurityService:GetViolationCount(player, "Net.Schema")
			local equipBefore = S.SecurityService:GetViolationCount(player, "Bomb.NotEquipped")
			local seqBefore = S.SecurityService:GetViolationCount(player, "Bomb.Sequence")
			local now = Workspace:GetServerTimeNow()
			Net.Server._Dispatch(player, "RequestThrowBomb", { Seq = "one" })
			Net.Server._Dispatch(player, "RequestThrowBomb", { Seq = liveSeq + 1, SubWeaponId = SPLAT_BOMB, Origin = Vector3.zero, Direction = Vector3.new(2, 0, 0), ClientTime = now })
			local forged = { Seq = liveSeq + 1, SubWeaponId = "Nope", Origin = Vector3.zero, Direction = Vector3.xAxis, ClientTime = now }
			Net.Server._Dispatch(player, "RequestThrowBomb", forged)
			Net.Server._Dispatch(player, "RequestThrowBomb", forged)
			task.wait()
			S.BombService:_SetThrowSequence(combatant.Id, liveSeq)
			t.expect(S.SecurityService:GetViolationCount(player, "Net.Schema")).toBe(schemaBefore + 2)
			t.expect(S.SecurityService:GetViolationCount(player, "Bomb.NotEquipped")).toBe(equipBefore + 1)
			t.expect(S.SecurityService:GetViolationCount(player, "Bomb.Sequence")).toBe(seqBefore + 1)
		end)

		t.it("removes a live bomb without a blast when its thrower leaves", function()
			local leaver = session.SpawnBot("BombSpecLeaver", 1, throwerFeet + side * 4, forward)
			task.wait(0.3)
			local ok = S.BombService:SubmitThrow(leaver.Id, {
				Seq = 1,
				SubWeaponId = SPLAT_BOMB,
				Origin = S.BombService:GetThrowOrigin(leaver.Id),
				Direction = (forward + Vector3.yAxis * 0.6).Unit,
				ClientTime = Workspace:GetServerTimeNow(),
			})
			t.expect(ok).toBe(true)
			local bombId = events[#events].BombId
			S.CharacterService:UnregisterBot(leaver.Id)
			table.remove(session.Created, table.find(session.Created, leaver.Id) :: number)
			local kinds = {}
			for _, event in eventsFor(bombId) do
				table.insert(kinds, event.Kind)
			end
			t.expect(kinds[#kinds]).toBe("Removed")
			t.expect(table.find(kinds, "Exploded")).toBeNil()
		end)

		t.it("cleans up its bots and restores respawns", function()
			for _, connection in connections do
				connection:Disconnect()
			end
			table.clear(connections)
			local ids = table.clone(session.Created)
			session.Cleanup()
			for _, id in ids do
				t.expect(S.CharacterService:GetCombatant(id)).toBeNil()
			end
			t.expect(S.RespawnService:IsEnabled()).toBe(session.RespawnsWereEnabled)
		end)
	end)
end
