--!strict
--[[
	Integration (playtest, Server datamodel) — the LIVE SpecialService with PaintService,
	DamageService, CharacterService and TurfGridService on the loaded map. Run through the DevBridge:
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Specials/Integration" })
	Hand-placed anchored bots on an open floor: a slammer (Tidal Slam), a storm thrower (Ink Tempest),
	two hostile targets at 8 and 16 studs, a teammate; the same SubmitUse / SubmitAction a player's
	remotes reach. Checks the gauge (paint charges it, walls included; special paint does not; the
	record attributes), death keeping 50 % through a respawn, activation only when ready, the slam's
	server-driven leap, armour, invulnerability, paint and damage falloff, the tempest's canister,
	cloud, rain paint and damage over time, forged requests (bots and the Studio player through Net)
	and cleanup. RespawnService is suspended while the bots exist; damage to them from anyone else is
	filtered (a human may be playing in the same Studio).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local PaintConfig = require(ReplicatedStorage.Shared.Config.PaintConfig)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local SpecialConfig = require(ReplicatedStorage.Shared.Config.SpecialConfig)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local SpecialGauge = require(ReplicatedStorage.Shared.Weapons.Specials.SpecialGauge)
local TidalSlamSim = require(ReplicatedStorage.Shared.Weapons.Specials.TidalSlamSim)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Parent.Bombs.Support.Live)

local SLAM = (SpecialConfig.Specials :: any).TidalSlam
local STORM = (SpecialConfig.Specials :: any).InkTempest
local ATTRIBUTES = Keys.CombatantAttributes
local SLAM_LOADOUT = { WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "TidalSlam" }
local STORM_LOADOUT = { WeaponId = "InkAK", SubWeaponId = "InkGrenade", SpecialId = "InkTempest" }

return function(t: TestKit.Context)
	local S, why = Live.services()
	if S == nil then
		t.skip("special integration (" .. tostring(why) .. ")", function() end)
		return
	end
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	if MatchPhases.ControlsLocked(if type(phase) == "string" then phase else nil) then
		t.skip("special integration (match phase " .. tostring(phase) .. " locks controls)", function() end)
		return
	end
	local arena = Live.findArena(20, 24)
	if arena == nil then
		t.skip("special integration (no open floor found on the active map)", function() end)
		return
	end

	local session = Live.session(S)
	local center: Vector3 = arena.Center
	local forward: Vector3 = arena.Direction
	local side = Vector3.yAxis:Cross(forward).Unit
	-- (2026-11-03, weapon balance) inside the kill radius and half way out the ring, from the config (BalanceConfig: kill
	-- radius 8, shockwave 16; the bots stood at 8 and 16 studs for 12.8 / 20.8)
	local closeFeet = center + forward * (SLAM.Blast.KillRadius * 0.5)
	local midFeet = center + forward * ((SLAM.Blast.KillRadius + SLAM.Blast.Radius) / 2)
	local stormFeet = center - forward * 14

	local slammer: any = nil
	local storm: any = nil
	local close: any = nil
	local mid: any = nil
	local mate: any = nil
	local events: { any } = {}
	local damaged: { any } = {}
	local connections: { any } = {}
	local seqs: { [number]: number } = {}

	local function nextSeq(id: number): number
		seqs[id] = (seqs[id] or 0) + 1
		return seqs[id]
	end

	local function use(combatant: any, specialId: string, overrides: { [string]: any }?): any
		local payload: { [string]: any } = {
			Seq = nextSeq(combatant.Id),
			SpecialId = specialId,
			ClientTime = Workspace:GetServerTimeNow(),
		}
		if overrides ~= nil then
			for key, value in overrides do
				payload[key] = value
			end
		end
		return payload
	end

	local actionSeqs: { [number]: number } = {}
	local function action(combatant: any, specialId: string, name: string, direction: Vector3?): any
		actionSeqs[combatant.Id] = (actionSeqs[combatant.Id] or 0) + 1
		return {
			Seq = actionSeqs[combatant.Id],
			SpecialId = specialId,
			Action = name,
			ClientTime = Workspace:GetServerTimeNow(),
			AimDirection = direction,
		}
	end

	local function phasesOf(id: number, specialId: string): { string }
		local list = {}
		for _, event in events do
			if event.CombatantId == id and event.SpecialId == specialId then
				table.insert(list, event.Phase)
			end
		end
		return list
	end

	local function findEvent(id: number, phaseName: string): any
		for _, event in events do
			if event.CombatantId == id and event.Phase == phaseName then
				return event
			end
		end
		return nil
	end

	local function hits(victimId: number, attackerId: number): { any }
		local list = {}
		for _, entry in damaged do
			if entry.Request.VictimId == victimId and entry.Request.AttackerId == attackerId then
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
		table.insert(connections, S.SpecialService.SpecialEvent:Connect(function(event: any)
			table.insert(events, event)
		end))
		table.insert(connections, S.DamageService.Damaged:Connect(function(damageRequest: any, result: any)
			table.insert(damaged, { Request = damageRequest, Result = result })
		end))
		slammer = session.SpawnBot("SlamSpecSlammer", 1, center, forward, SLAM_LOADOUT)
		storm = session.SpawnBot("SlamSpecStorm", 1, stormFeet, forward, STORM_LOADOUT)
		close = session.SpawnBot("SlamSpecClose", 2, closeFeet, -forward)
		mid = session.SpawnBot("SlamSpecMid", 2, midFeet, -forward)
		mate = session.SpawnBot("SlamSpecMate", 1, center - side * 6, forward)
		session.FriendlyFloor(close, closeFeet, 3)
		session.FriendlyFloor(mid, midFeet, 3)
		task.wait(0.3)
	end

	t.describe("live special gauge", function()
		t.beforeEach(setup)

		t.it("charges from painting (walls included) at 1 point per 16 cells, never from special paint", function()
			S.SpecialService:SetCharge(slammer.Id, 0)
			t.expect(S.SpecialService:GetPoints(slammer.Id)).toBe(0)
			local wall = nil
			for _, surface in S.TurfGridService:GetSurfaces() do
				if surface.Kind == "Wall" and surface.SizeU >= 6 and surface.SizeV >= 6 then
					wall = surface
					break
				end
			end
			t.expect(wall).never.toBeNil()
			local wallCenter = wall.Frame * Vector3.new(wall.SizeU / 2, wall.SizeV / 2, 0)
			local source = { OwnerId = slammer.PaintOwnerId, CombatantId = slammer.Id, Kind = "Weapon" }
			-- Neutralise first (paint it with nobody's credit) so the claim is fresh.
			S.PaintService:Paint({ OwnerId = 0, CombatantId = nil, Kind = "System" }, { Position = wallCenter + wall.Normal * 0.3, Radius = 3, Normal = wall.Normal })
			local result = S.PaintService:Paint(source, { Position = wallCenter + wall.Normal * 0.3, Radius = 3, Normal = wall.Normal })
			t.expect(result.CellsClaimed).toBeGreaterThan(0)
			t.expect(S.SpecialService:GetPoints(slammer.Id)).toBeCloseTo(result.CellsClaimed * PaintConfig.PointsPerCell, 1e-6)
			local points = S.SpecialService:GetPoints(slammer.Id)
			local special = S.PaintService:Paint(
				{ OwnerId = slammer.PaintOwnerId, CombatantId = slammer.Id, Kind = "Special" },
				{ Position = center + side * 30 + Vector3.new(0, 0.3, 0), Radius = 4, Normal = Vector3.yAxis }
			)
			t.expect(special.CellsClaimed).toBeGreaterThanOrEqual(0)
			t.expect(S.SpecialService:GetPoints(slammer.Id)).toBe(points)
			local record = slammer.Record
			t.expect(record:GetAttribute(ATTRIBUTES.SpecialCharge)).toBeCloseTo(points / S.SpecialService:GetCost(slammer.Id), 0.002)
			t.expect(record:GetAttribute(ATTRIBUTES.SpecialReady)).toBe(false)
		end)

		t.it("replicates a full gauge as SpecialReady and keeps 50 % through death and respawn", function()
			S.SpecialService:SetCharge(mate.Id, 1)
			t.expect(mate.Record:GetAttribute(ATTRIBUTES.SpecialReady)).toBe(true)
			t.expect(mate.Record:GetAttribute(ATTRIBUTES.SpecialCharge)).toBe(1)
			S.SpecialService:SetCharge(mate.Id, 0.8)
			local cost = S.SpecialService:GetCost(mate.Id)
			S.DamageService:Kill(mate.Id, "System")
			task.wait()
			t.expect(S.SpecialService:GetPoints(mate.Id)).toBeCloseTo(0.4 * cost, 1e-6)
			t.expect(mate.Record:GetAttribute(ATTRIBUTES.SpecialReady)).toBe(false)
			session.Revive(mate, center - side * 6, forward)
			task.wait()
			t.expect(S.CharacterService:GetState(mate.Id)).toBe(CharacterState.Id.KidGround)
			t.expect(S.SpecialService:GetPoints(mate.Id)).toBeCloseTo(0.4 * cost, 1e-6)
			t.expect(mate.Record:GetAttribute(ATTRIBUTES.SpecialCharge)).toBeCloseTo(0.4, 0.002)
		end)

		-- Chat 28 (PERFORMANCE.md §7.2): paint-driven SpecialCharge writes are throttled to ~5 Hz.
		t.it("holds back rapid paint-driven SpecialCharge writes, then flushes the latest value", function()
			S.SpecialService:SetCharge(mate.Id, 0)
			local cost = S.SpecialService:GetCost(mate.Id)
			local source = { OwnerId = mate.PaintOwnerId, CombatantId = mate.Id, Kind = "Weapon" }
			local first: any = nil
			for index = 1, 8 do
				local position = center - side * 6 + forward * (index * 3 - 13.5) + Vector3.new(0, 0.3, 0)
				local splat = { Position = position, Radius = 1.5, Normal = Vector3.yAxis }
				S.PaintService:Paint({ OwnerId = 0, CombatantId = nil, Kind = "System" }, splat)
				t.expect(S.PaintService:Paint(source, splat).CellsClaimed).toBeGreaterThan(0)
				if index == 1 then
					first = mate.Record:GetAttribute(ATTRIBUTES.SpecialCharge)
					t.expect(first).toBeCloseTo(S.SpecialService:GetPoints(mate.Id) / cost, 0.002) -- written at once
				end
			end
			local latest = SpecialGauge.Quantize(S.SpecialService:GetPoints(mate.Id) / cost)
			t.expect(latest - first < PlayerConfig.Special.ReplicationJump).toBe(true) -- small steps only
			t.expect(latest > first).toBe(true)
			t.expect(mate.Record:GetAttribute(ATTRIBUTES.SpecialCharge)).toBe(first) -- held back
			task.wait(PlayerConfig.Special.ReplicationInterval + 0.15)
			t.expect(mate.Record:GetAttribute(ATTRIBUTES.SpecialCharge)).toBeCloseTo(latest, 1e-9) -- flushed
		end)
	end)

	t.describe("live Tidal Slam", function()
		t.beforeEach(setup)

		t.it("(2026-10-07, Gameplay Polishing) is locked after a spawn / a use while a match is live", function()
			local id = slammer.Id
			S.SpecialService:SetCharge(id, 1)
			S.SpecialService:_SetLockEnforced(true)
			local ok, problem = pcall(function()
				S.SpecialService:_SetLockedUntil(id, Workspace:GetServerTimeNow() + 5)
				t.expect(slammer.Record:GetAttribute(ATTRIBUTES.SpecialLockedUntil)).toBe(S.SpecialService:GetLockedUntil(id))
				local used, reason = S.SpecialService:SubmitUse(id, use(slammer, "TidalSlam"))
				t.expect(used).toBe(false)
				t.expect(reason).toBe("Locked")
				t.expect(S.SpecialService:GetActive(id)).toBeNil()
				-- unlocked: the use goes through; cutting it short locks it again for the use lock
				-- (2026-10-16, GameplayHUDNew D9: SpecialConfig.Lock.UseSeconds, 10 s; was Lock.Seconds)
				S.SpecialService:_SetLockedUntil(id, nil)
				local again = S.SpecialService:SubmitUse(id, use(slammer, "TidalSlam"))
				t.expect(again).toBe(true)
				local before = Workspace:GetServerTimeNow()
				S.SpecialService:Cancel(id, "Spec")
				local lockedUntil = S.SpecialService:GetLockedUntil(id)
				t.expect(lockedUntil).never.toBeNil()
				-- (2026-11-03, weapon balance) a special's own Cooldown (BalanceConfig: the Slam's 20 s) replaces UseSeconds
				local useLock = S.SpecialService:GetLockSeconds("Use", nil, "TidalSlam")
				t.expect(math.abs((lockedUntil or 0) - (before + useLock)) < 0.5).toBe(true)
				t.expect(useLock).toBe(SLAM.Cooldown or (SpecialConfig.Lock :: any).UseSeconds or SpecialConfig.Lock.Seconds)
				t.expect(S.SpecialService:GetLockSeconds("Use")).toBe((SpecialConfig.Lock :: any).UseSeconds or SpecialConfig.Lock.Seconds)
			end)
			S.SpecialService:_SetLockEnforced(nil)
			S.SpecialService:_SetLockedUntil(id, nil)
			if not ok then
				t.fail(tostring(problem))
			end
		end)

		t.it("is refused until the gauge is full", function()
			S.SpecialService:SetCharge(slammer.Id, 0.5)
			local ok, reason = S.SpecialService:SubmitUse(slammer.Id, use(slammer, "TidalSlam"))
			t.expect(ok).toBe(false)
			t.expect(reason).toBe("NotReady")
			t.expect(S.SpecialService:GetActive(slammer.Id)).toBeNil()
		end)

		t.it("leaps under server control, slams, paints and damages with falloff", function()
			-- (2026-11-04) the lock test above shares this describe's bots and event list: its Activate / Rise / Cancel would
			-- open the phase list below (pre-existing since the 10-07 lock test; masked until the 11-03 armour change)
			table.clear(events)
			S.SpecialService:SetCharge(slammer.Id, 1)
			t.expect(S.SpecialService:IsReady(slammer.Id)).toBe(true)
			local turfBefore = S.PaintService:GetTurfPoints(slammer.Id)
			local ok, reason = S.SpecialService:SubmitUse(slammer.Id, use(slammer, "TidalSlam"))
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(S.SpecialService:GetActive(slammer.Id)).toBe("TidalSlam")
			t.expect(S.CharacterService:GetState(slammer.Id)).toBe(CharacterState.Id.SpecialLocked)
			t.expect(S.CharacterService:GetModifierValue(slammer.Id, CharacterState.Modifier.Armored)).toBeCloseTo(SLAM.ArmorMultiplier, 1e-9) -- (2026-11-03: x0.5; was x0.25)
			t.expect(slammer.Record:GetAttribute(ATTRIBUTES.SpecialCharge)).toBe(0)
			t.expect(slammer.Record:GetAttribute(ATTRIBUTES.SpecialReady)).toBe(false)
			t.expect((S.SpecialService:SubmitAction(slammer.Id, action(slammer, "TidalSlam", "Steer", Vector3.zero)))).toBe(true)
			local again, againReason = S.SpecialService:SubmitUse(slammer.Id, use(slammer, "TidalSlam"))
			t.expect(again).toBe(false)
			t.expect(againReason).toBe("Active")
			task.wait(0.35)
			local feet = session.Feet(slammer) :: Vector3
			t.expect(feet.Y - center.Y).toBeGreaterThan(6)
			local impact = Live.waitFor(function()
				return findEvent(slammer.Id, "Impact")
			end, 2.5)
			t.expect(impact).never.toBeNil()
			task.wait(0.05)
			t.expect(phasesOf(slammer.Id, "TidalSlam")).toEqual({ "Activate", "Rise", "Hang", "Slam", "Impact", "End" })
			t.expect(S.SpecialService:GetActive(slammer.Id)).toBeNil()
			t.expect(S.CharacterService:GetState(slammer.Id)).toBe(CharacterState.Id.KidGround)
			t.expect(S.CharacterService:HasModifier(slammer.Id, CharacterState.Modifier.Invulnerable)).toBe(true)
			t.expect(S.CharacterService:HasModifier(slammer.Id, CharacterState.Modifier.Armored)).toBe(false)
			local landed = session.Feet(slammer) :: Vector3
			t.expect((landed - center).Magnitude).toBeLessThan(0.6)

			local closeHits = hits(close.Id, slammer.Id)
			t.expect(#closeHits).toBe(1)
			t.expect(closeHits[1].Request.SourceKind).toBe("Special")
			t.expect(closeHits[1].Request.SpecialId).toBe("TidalSlam")
			t.expect(closeHits[1].Request.Amount).toBe(SLAM.Blast.DamageMax) -- 220 (2026-11-03 balance; wave H 360)
			t.expect(closeHits[1].Result.Killed).toBe(true)
			local midHits = hits(mid.Id, slammer.Id)
			t.expect(#midHits).toBe(1)
			local expected = TidalSlamSim.Damage(((session.Feet(mid) :: Vector3) - impact.Position).Magnitude, SLAM.Blast) :: number
			t.expect(midHits[1].Request.Amount).toBeCloseTo(expected, 0.05)
			t.expect(midHits[1].Result.Killed).toBe(false)
			t.expect(#hits(mate.Id, slammer.Id)).toBe(0)

			local sample = S.TurfGridService:GetOwnerAt(center + Vector3.new(0, 0.05, 0), Vector3.yAxis, 1)
			t.expect(sample.OwnerId).toBe(slammer.PaintOwnerId)
			t.expect(S.PaintService:GetTurfPoints(slammer.Id)).toBeGreaterThan(turfBefore)
			t.expect(S.SpecialService:GetPoints(slammer.Id)).toBe(0) -- special paint never charges (Q12)
		end)
	end)

	t.describe("live Ink Tempest", function()
		t.beforeEach(setup)

		t.it("throws a canister, rains paint from the cloud and damages hostile combatants under it", function()
			session.Revive(close, closeFeet, -forward)
			session.Revive(mid, midFeet, -forward)
			session.FriendlyFloor(close, closeFeet, 3)
			task.wait(0.1)
			local down = (forward * math.cos(-0.6) + Vector3.yAxis * math.sin(-0.6)).Unit
			S.SpecialService:SetCharge(storm.Id, 0.9)
			local early, earlyReason = S.SpecialService:SubmitUse(storm.Id, use(storm, "InkTempest", { AimDirection = down }))
			t.expect(early).toBe(false)
			t.expect(earlyReason).toBe("NotReady")
			S.SpecialService:SetCharge(storm.Id, 1)
			local ok, reason = S.SpecialService:SubmitUse(storm.Id, use(storm, "InkTempest", { AimDirection = down }))
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(S.CharacterService:GetState(storm.Id)).toBe(CharacterState.Id.SpecialLocked)
			local ended = Live.waitFor(function()
				return findEvent(storm.Id, "End")
			end, 1)
			t.expect(ended).never.toBeNil()
			t.expect(S.CharacterService:GetState(storm.Id)).toBe(CharacterState.Id.KidGround)
			local cloud = Live.waitFor(function()
				return findEvent(storm.Id, "Cloud")
			end, 1.5)
			t.expect(cloud).never.toBeNil()
			local groundY = center.Y
			t.expect(cloud.Position.Y - groundY).toBeCloseTo(STORM.Cloud.Height, 0.5)
			t.expect((Vector3.new(cloud.Position.X, 0, cloud.Position.Z) - Vector3.new(center.X, 0, center.Z)).Magnitude).toBeLessThan(6)
			task.wait(1.2)
			local info = nil
			for _, entry in S.SpecialService:GetStorms() do
				if entry.OwnerId == storm.Id then
					info = entry
				end
			end
			t.expect(info).never.toBeNil()
			t.expect(info.Phase).toBe("Cloud")
			t.expect(info.Splats).toBeGreaterThan(15)
			t.expect(info.CellsClaimed).toBeGreaterThan(0)
			t.expect(info.DamageTicks).toBeGreaterThanOrEqual(10)
			local rained = hits(close.Id, storm.Id)
			t.expect(#rained).toBeGreaterThanOrEqual(8)
			t.expect(rained[1].Request.SourceKind).toBe("Special")
			t.expect(rained[1].Request.SpecialId).toBe("InkTempest")
			local tempestDamage = (SpecialConfig.Specials :: any).InkTempest.Damage
			t.expect(rained[1].Request.Amount).toBeCloseTo(tempestDamage.PerSecond * tempestDamage.TickInterval, 1e-6) -- wave H 6.8; (2026-11-03) 7.6
			t.expect(#hits(mate.Id, storm.Id)).toBe(0)
			t.expect(S.SpecialService:GetPoints(storm.Id)).toBe(0) -- rain never charges (Q12)
			local phases = phasesOf(storm.Id, "InkTempest")
			t.expect(phases[1]).toBe("Activate")
			t.expect(phases[2]).toBe("Throw")
			t.expect(table.find(phases, "Cloud")).never.toBeNil()
		end)
	end)

	t.describe("live special requests", function()
		t.beforeEach(setup)

		t.it("rejects forged and invalid bot requests", function()
			-- The call goes LAST so both of its results reach the helper.
			local function expectReject(expected: string, ok: boolean, reason: string?)
				t.expect(ok).toBe(false)
				t.expect(reason).toBe(expected)
			end
			S.SpecialService:SetCharge(slammer.Id, 1)
			expectReject("NotEquipped", S.SpecialService:SubmitUse(slammer.Id, use(slammer, "InkTempest")))
			expectReject("Malformed", S.SpecialService:SubmitUse(slammer.Id, use(slammer, "TidalSlam", { AimDirection = Vector3.new(2, 0, 0) })))
			expectReject("Malformed", S.SpecialService:SubmitUse(slammer.Id, { Seq = 1 } :: any))
			expectReject("ClockSkew", S.SpecialService:SubmitUse(slammer.Id, use(slammer, "TidalSlam", { ClientTime = Workspace:GetServerTimeNow() - 5 })))
			local replay = use(slammer, "TidalSlam", { ClientTime = Workspace:GetServerTimeNow() - 5 })
			S.SpecialService:SubmitUse(slammer.Id, replay)
			expectReject("Duplicate", S.SpecialService:SubmitUse(slammer.Id, replay))
			expectReject("SequenceJump", S.SpecialService:SubmitUse(slammer.Id, use(slammer, "TidalSlam", { Seq = (seqs[slammer.Id] or 0) + 5000 })))
			expectReject("NotActive", S.SpecialService:SubmitAction(slammer.Id, action(slammer, "TidalSlam", "Steer", Vector3.xAxis)))
			expectReject("Malformed", S.SpecialService:SubmitAction(slammer.Id, action(slammer, "TidalSlam", "Steer", Vector3.new(5, 0, 0))))
			S.DamageService:Kill(slammer.Id, "System")
			task.wait()
			expectReject("CannotUse", S.SpecialService:SubmitUse(slammer.Id, use(slammer, "TidalSlam")))
			t.expect(S.SpecialService:IsReady(slammer.Id)).toBe(false) -- halved by the death
			session.Revive(slammer, center, forward)
		end)

		t.it("rejects a Studio player's malformed and forged requests through Net", function()
			local player = Players:GetPlayers()[1]
			local combatant = if player ~= nil then S.CharacterService:GetCombatantByPlayer(player) else nil
			if player == nil or combatant == nil then
				return -- no player in this playtest
			end
			local liveSeq = S.SpecialService:GetUseSequence(combatant.Id)
			local schemaBefore = S.SecurityService:GetViolationCount(player, "Net.Schema")
			local equipBefore = S.SecurityService:GetViolationCount(player, "Special.NotEquipped")
			local seqBefore = S.SecurityService:GetViolationCount(player, "Special.Sequence")
			local now = Workspace:GetServerTimeNow()
			Net.Server._Dispatch(player, "RequestUseSpecial", { Seq = "x" })
			local forged = { Seq = liveSeq + 1, SpecialId = "Nope", ClientTime = now }
			Net.Server._Dispatch(player, "RequestUseSpecial", forged)
			Net.Server._Dispatch(player, "RequestUseSpecial", forged)
			task.wait()
			S.SpecialService:_SetUseSequence(combatant.Id, liveSeq)
			t.expect(S.SecurityService:GetViolationCount(player, "Net.Schema")).toBe(schemaBefore + 1)
			t.expect(S.SecurityService:GetViolationCount(player, "Special.NotEquipped")).toBe(equipBefore + 1)
			t.expect(S.SecurityService:GetViolationCount(player, "Special.Sequence")).toBe(seqBefore + 1)
		end)

		t.it("cleans up its bots, clouds and respawn setting", function()
			for _, connection in connections do
				connection:Disconnect()
			end
			table.clear(connections)
			local ids = table.clone(session.Created)
			session.Cleanup()
			for _, id in ids do
				t.expect(S.CharacterService:GetCombatant(id)).toBeNil()
				t.expect(S.SpecialService:GetActive(id)).toBeNil()
			end
			for _, entry in S.SpecialService:GetStorms() do
				t.expect(table.find(ids, entry.OwnerId)).toBeNil()
			end
			t.expect(S.RespawnService:IsEnabled()).toBe(session.RespawnsWereEnabled)
		end)
	end)
end
