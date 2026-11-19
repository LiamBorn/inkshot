--!strict
--[[
	Integration (playtest, Server datamodel) — the six Chat 12 weapons on the LIVE WeaponService /
	ProjectileService / DamageService / PaintService, fired by a hand-placed shooter bot (team 1) at a
	target bot (team 2) on an open lane of the active map. Run through the DevBridge:
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Archetypes/Integration" })
	Every weapon: it paints, damages the target, respects its rate / ink / charge rules and rejects
	forged requests. RespawnService is suspended while the bots exist (restored afterwards); damage to
	the test bots from anyone but the test shooter is dropped (a human may be playing), the target
	stands on its own ink; the bots are unregistered at the end (their paint stays on the map).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local HitZones = require(ReplicatedStorage.Shared.Weapons.HitZones)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local BotUse = require(ServerScriptService.Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules)
local RollerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.RollerRules)
local TestKit = require(script.Parent.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")

local LANE = 24 -- studs between shooter and target

type Lane = { A: Vector3, B: Vector3 }

return function(t: TestKit.Context)
	if not (RunService:IsRunning() and RunService:IsServer()) then
		t.skip("archetype integration (needs a playtest: Server datamodel via the DevBridge)", function() end)
		return
	end
	local CharacterService = (require :: any)(Services:WaitForChild("CharacterService"))
	if not CharacterService:IsStarted() then
		t.skip("archetype integration (services not booted in this VM: use the DevBridge)", function() end)
		return
	end
	local WeaponService = (require :: any)(Services:WaitForChild("WeaponService"))
	local ProjectileService = (require :: any)(Services:WaitForChild("ProjectileService"))
	local DamageService = (require :: any)(Services:WaitForChild("DamageService"))
	local RespawnService = (require :: any)(Services:WaitForChild("RespawnService"))
	local TeamService = (require :: any)(Services:WaitForChild("TeamService"))
	local TurfGridService = (require :: any)(Services:WaitForChild("TurfGridService"))
	local PaintService = (require :: any)(Services:WaitForChild("PaintService"))
	local MovementValidationService = (require :: any)(Services:WaitForChild("MovementValidationService"))

	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	if MatchPhases.ControlsLocked(if type(phase) == "string" then phase else nil) then
		t.skip("archetype integration (match phase " .. tostring(phase) .. " locks controls)", function() end)
		return
	end
	local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)

	-- An open flat lane of LANE studs along +X, clear at body height, away from players.
	local function findLane(): Lane?
		if map == nil then
			return nil
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { map }
		local centre, size = (map :: Model):GetBoundingBox()
		local top = centre.Position.Y + size.Y / 2 + 5
		local function floorAt(x: number, z: number): Vector3?
			local hit = Workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -(size.Y + 20), 0), params)
			return if hit ~= nil and hit.Normal.Y > 0.99 then hit.Position else nil
		end
		local function clear(from: Vector3, to: Vector3): boolean
			return Workspace:Raycast(from, to - from, params) == nil
		end
		local players: { Vector3 } = {}
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
			if root ~= nil and root:IsA("BasePart") then
				table.insert(players, root.Position)
			end
		end
		local flat = Vector3.new(1, 0, 1)
		for ring = 0, 10 do
			for dx = -ring, ring do
				for dz = -ring, ring do
					if math.max(math.abs(dx), math.abs(dz)) == ring then
						local a = floorAt(centre.Position.X + dx * 12 + 3, centre.Position.Z + dz * 12 + 3)
						if a ~= nil then
							local b = floorAt(a.X + LANE, a.Z)
							local mid = floorAt(a.X + LANE / 2, a.Z)
							local far = true
							for _, position in players do
								if ((position - a) * flat).Magnitude < 40 or ((position - a - Vector3.new(LANE, 0, 0)) * flat).Magnitude < 40 then
									far = false
								end
							end
							if
								far
								and b ~= nil
								and mid ~= nil
								and math.abs(b.Y - a.Y) < 0.05
								and math.abs(mid.Y - a.Y) < 0.05
								and clear(a + Vector3.new(0, 1, 0), b + Vector3.new(0, 1, 0))
								and clear(a + Vector3.new(0, 4.2, 0), b + Vector3.new(0, 4.2, 0))
								and clear(a + Vector3.new(0, 7, 0), b + Vector3.new(0, 7, 0))
								and clear(a + Vector3.new(0, 4.2, 0), a + Vector3.new(0, 40, 0))
								and clear(b + Vector3.new(0, 4.2, 0), b + Vector3.new(0, 40, 0))
							then
								return { A = a, B = b }
							end
						end
					end
				end
			end
		end
		return nil
	end

	local lane = findLane()
	if lane == nil then
		t.skip("archetype integration (no open lane found on the active map)", function() end)
		return
	end
	local laneA, laneB = lane.A, lane.B

	local created: { number } = {}
	local shooter: any = nil
	local target: any = nil
	local ready = false
	local respawnsWereEnabled = true
	local damaged: { any } = {}
	local connections: { any } = {}
	local seq = { Fire = 0, Action = 0 }
	local weaponId = ""

	local function rootCFrame(feet: Vector3, facing: Vector3): CFrame
		local root = feet + Vector3.new(0, CharacterRig.GetFeetOffset() + 0.05, 0)
		return CFrame.lookAt(root, root + facing)
	end

	local function place(combatant: any, feet: Vector3, facing: Vector3)
		MovementValidationService:GrantGrace(combatant.Id, 3)
		local model = CharacterService:GetCharacter(combatant.Id)
		local root = CharacterService:GetRootPart(combatant.Id)
		assert(model ~= nil and root ~= nil, "bot has no character")
		root.Anchored = true
		model:PivotTo(rootCFrame(feet, facing))
	end

	local function readyUp(combatant: any)
		CharacterService:RemoveModifier(combatant.Id, CharacterState.Modifier.SpawnProtected)
		CharacterService:SetState(combatant.Id, CharacterState.Id.KidGround, "ArchetypeSpec")
		DamageService:ResetHealth(combatant.Id)
	end

	local function spawnBot(name: string, teamId: number, feet: Vector3, facing: Vector3): any
		local combatant = CharacterService:RegisterBot(name)
		table.insert(created, combatant.Id)
		TeamService:SetTeam(combatant.Id, teamId)
		CharacterService:SpawnCharacter(combatant.Id, rootCFrame(feet, facing))
		place(combatant, feet, facing)
		readyUp(combatant)
		return combatant
	end

	local function friendlyFloor(combatant: any, feet: Vector3)
		PaintService:Paint(
			{ OwnerId = combatant.PaintOwnerId, CombatantId = combatant.Id, Kind = "System" },
			{ Position = feet + Vector3.new(0, 0.3, 0), Radius = 7, Normal = Vector3.yAxis }
		)
	end

	-- The target back at laneB, alive, full health, on its own ink.
	local function resetTarget()
		if not CharacterService:GetRootPart(target.Id) or CharacterService:GetState(target.Id) == CharacterState.Id.Dead then
			CharacterService:SpawnCharacter(target.Id, rootCFrame(laneB, -Vector3.xAxis))
		end
		place(target, laneB, -Vector3.xAxis)
		readyUp(target)
		friendlyFloor(target, laneB)
	end

	local function chestOf(combatant: any): Vector3
		local root = CharacterService:GetRootPart(combatant.Id)
		return ShotMath.GetChest(ShotMath.GetFeet(root.Position))
	end

	local function feetOf(combatant: any): Vector3
		return ShotMath.GetFeet(CharacterService:GetRootPart(combatant.Id).Position)
	end

	local function aimAt(point: Vector3): Vector3
		local muzzle = WeaponService:GetMuzzlePosition(shooter.Id, (point - chestOf(shooter)).Unit)
		return (point - muzzle).Unit
	end

	local function now(): number
		return Workspace:GetServerTimeNow()
	end

	local function fire(direction: Vector3, overrides: { [string]: any }?): (boolean, string?)
		seq.Fire += 1
		local payload: { [string]: any } = {
			Seq = seq.Fire,
			WeaponId = weaponId,
			Origin = WeaponService:GetMuzzlePosition(shooter.Id, direction),
			Direction = direction.Unit,
			ClientTime = now(),
		}
		if overrides ~= nil then
			for key, value in overrides do
				payload[key] = value
			end
		end
		return WeaponService:SubmitFire(shooter.Id, payload)
	end

	local function action(kind: string, clientTime: number?): (boolean, string?)
		seq.Action += 1
		return WeaponService:SubmitAction(shooter.Id, BotUse.Action(weaponId, seq.Action, kind :: any, clientTime or now()))
	end

	local function equip(id: string)
		weaponId = id
		assert(WeaponService:Equip(shooter.Id, { WeaponId = id, SubWeaponId = "", SpecialId = "" }), "equip " .. id)
		CharacterService:AddInk(shooter.Id, 100)
		resetTarget()
		table.clear(damaged)
		task.wait(0.1)
	end

	local function hitsOnTarget(): { any }
		local list = {}
		for _, entry in damaged do
			if entry.Request.VictimId == target.Id and entry.Request.AttackerId == shooter.Id then
				table.insert(list, entry)
			end
		end
		return list
	end

	local function ink(): number
		return CharacterService:GetInk(shooter.Id)
	end

	local function ownerAt(point: Vector3): number
		local sample = TurfGridService:GetOwnerAt(point, Vector3.yAxis, 2)
		return if sample ~= nil then sample.OwnerId else 0
	end

	local function setup()
		if ready then
			return
		end
		ready = true
		respawnsWereEnabled = RespawnService:IsEnabled()
		RespawnService:SetEnabled(false)
		ProjectileService:_SetDamageSink(function(request: any): any
			if table.find(created, request.VictimId) ~= nil and (shooter == nil or request.AttackerId ~= shooter.Id) then
				return { Applied = 0, Blocked = true, Killed = false, VictimHealth = DamageService:GetHealth(request.VictimId) }
			end
			return DamageService:ApplyDamage(request)
		end)
		table.insert(connections, DamageService.Damaged:Connect(function(request: any, result: any)
			table.insert(damaged, { Request = request, Result = result })
		end))
		shooter = spawnBot("ArchetypeSpecShooter", 1, laneA, Vector3.xAxis)
		target = spawnBot("ArchetypeSpecTarget", 2, laneB, -Vector3.xAxis)
		seq.Fire = WeaponService:GetFireSequence(shooter.Id)
		friendlyFloor(target, laneB)
		task.wait(0.5) -- fill the hit history
	end

	t.describe("Chat 12 archetypes (live)", function()
		t.beforeEach(setup)

		-- (Chat 29, 2026-10-03) The Twinfin Dualies became the Ink Burst Rifle, a Shooter that fires Burst.Shots
		-- rounds Burst.ShotInterval apart and owes FireInterval after a burst's last round (Shared/Weapons/
		-- Archetypes/Common/ShooterRules); no WeaponConfig weapon uses the Dualies archetype any more (its
		-- rules stay covered by the unit specs through Support/ArchetypeFixtures).
		t.it("Ink Burst Rifle: a burst's rounds on the server's spacing, a round and damage per shot, the burst's end", function()
			equip("InkBurstRifle")
			local definition = WeaponData.Require("InkBurstRifle")
			local burst = definition.Burst :: WeaponData.BurstParams
			local direction = aimAt(chestOf(target))
			local ammoBefore = WeaponService:GetAmmo(shooter.Id)
			local start = now()
			for round = 0, burst.Shots - 1 do
				local ok, reason = fire(direction, { ClientTime = start + round * burst.ShotInterval })
				t.expect(reason).toBeNil()
				t.expect(ok).toBe(true)
			end
			-- wave H (Chat 32): each round leaves the magazine (the tank pays reloads)
			t.expect(ammoBefore - WeaponService:GetAmmo(shooter.Id)).toBe(burst.Shots)
			-- one more round at the burst's spacing: the burst is complete, FireInterval is owed
			local lastRound = start + (burst.Shots - 1) * burst.ShotInterval
			t.expect(select(2, fire(direction, { ClientTime = lastRound + burst.ShotInterval }))).toBe("FireRate")
			task.wait(0.4)
			local hits = hitsOnTarget()
			t.expect(#hits).toBeGreaterThanOrEqual(1)
			for _, hit in hits do
				-- the chest aim: Body (40) or, with the spread, Head (70)
				local amount = hit.Request.Amount
				t.expect(amount == definition.Damage or amount == HitZones.Apply(definition.Damage, "Head", definition)).toBe(true)
				t.expect(hit.Request.WeaponId).toBe("InkBurstRifle")
			end
			-- FireInterval after the burst's last round: the next burst starts
			t.expect((fire(direction, { ClientTime = math.max(now(), lastRound + definition.FireInterval) }))).toBe(true)
		end)

		t.it("Swell Roller: flick drops damage with falloff and paint; wind-up validation; roll contact, band, ink", function()
			equip("SwellRoller")
			-- A flick is a short-range sheet: the target stands 10 studs away, the flick aims at its feet.
			local near = laneA + Vector3.new(10, 0, 0)
			place(target, near, -Vector3.xAxis)
			friendlyFloor(target, near)
			task.wait(0.3) -- history
			local direction = aimAt(feetOf(target))
			local origin = BotUse.FlickOrigin("SwellRoller", feetOf(shooter), direction)
			t.expect(select(2, fire(direction, { Origin = origin, Variant = "Flick" }))).toBe("NoPress")
			local pressTime = now()
			t.expect((action("BeginPrimary", pressTime))).toBe(true)
			t.expect(select(2, fire(direction, { Origin = origin, Variant = "Flick", ClientTime = pressTime + 0.05 }))).toBe("Windup")
			task.wait(0.25)
			local inkBefore = ink()
			local paintBefore = ProjectileService:GetStats().PaintCalls
			local ok, reason = fire(direction, { Origin = origin, Variant = "Flick" })
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(inkBefore - ink()).toBeCloseTo(9, 1e-6)
			t.expect(select(2, fire(direction, { Origin = origin, Variant = "Flick" }))).toBe("NoPress")
			t.expect((action("EndPrimary"))).toBe(true)
			task.wait(1.0)
			-- Only the flick drops are checked here: on a loaded server the held press can also start a
			-- short roll whose contact hits (Tags { "Roll" }) land in the same window; the roll has its
			-- own checks below.
			local flickHits = {}
			for _, hit in hitsOnTarget() do
				local tags = hit.Request.Tags
				if tags ~= nil and tags[2] == "Flick" then
					table.insert(flickHits, hit)
				end
			end
			t.expect(#flickHits).toBeGreaterThanOrEqual(1)
			for _, hit in flickHits do
				t.expect(hit.Request.Amount).toBeGreaterThanOrEqual(30 - 1e-6)
				t.expect(hit.Request.Amount).toBeLessThanOrEqual(125 + 1e-6)
			end
			t.expect(ProjectileService:GetStats().PaintCalls).toBeGreaterThan(paintBefore)

			-- Rolling into a target right in front of the drum (no flick ink: the roll starts at once).
			resetTarget()
			table.clear(damaged)
			place(target, laneA + Vector3.new(3.5, 0, 0), -Vector3.xAxis)
			friendlyFloor(target, laneA + Vector3.new(3.5, 0, 0))
			task.wait(0.3) -- history
			CharacterService:TryConsumeInk(shooter.Id, math.max(0, ink() - 5))
			local root = CharacterService:GetRootPart(shooter.Id)
			t.expect((action("BeginPrimary"))).toBe(true)
			-- Chat 24B (security W6): the drum's speed gate is the server-observed motion (a replicated
			-- velocity is a claim), so the roller rolls toward the target (anchored steps, ~6 studs/s).
			local rollModel = CharacterService:GetCharacter(shooter.Id)
			for step = 1, 5 do
				rollModel:PivotTo(rootCFrame(laneA + Vector3.new(step * 0.3, 0, 0), Vector3.xAxis))
				task.wait(0.05)
			end
			local rollHits = hitsOnTarget()
			t.expect(#rollHits).toBe(1)
			t.expect(rollHits[1].Request.Amount).toBe(140)
			t.expect(rollHits[1].Request.Tags[1]).toBe("Roll")
			t.expect(WeaponService:IsBusy(shooter.Id)).toBe(true)
			-- roll forward along the lane (anchored steps): ink per stud and the band
			local inkRolling = ink()
			local model = CharacterService:GetCharacter(shooter.Id)
			for step = 1, 6 do
				model:PivotTo(rootCFrame(laneA + Vector3.new(step * 1.5, 0, 0), Vector3.xAxis))
				task.wait(0.05)
			end
			t.expect(inkRolling - ink()).toBeGreaterThan(0.5)
			local band = laneA + Vector3.new(6, 0, 0) + Vector3.new(RollerRules.Params(WeaponData.Require("SwellRoller")).RollPaintAhead, 0, 0)
			t.expect(ownerAt(band)).toBe(shooter.PaintOwnerId)
			t.expect((action("EndPrimary"))).toBe(true)
			root.AssemblyLinearVelocity = Vector3.zero
			place(shooter, laneA, Vector3.xAxis)
		end)

		-- (Chat 29, 2026-10-03) The Ink RPG is the arsenal's Blaster (the Popper Blaster's numbers stay covered
		-- by the unit specs through Support/ArchetypeFixtures): the numbers come from its WeaponConfig entry.
		t.it("Ink RPG: direct hit, floor burst splash with falloff and paint, rate", function()
			equip("InkRPG")
			local definition = WeaponData.Require("InkRPG")
			local blaster = definition.Blaster :: { [string]: any }
			local ok, reason = fire(aimAt(chestOf(target)))
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			-- wave H (Chat 32): a one-round magazine; the emptied magazine reloads by itself
			t.expect(WeaponService:GetAmmo(shooter.Id)).toBe(0)
			t.expect(select(2, fire(aimAt(chestOf(target)), { ClientTime = now() + 0.1 }))).toBe("Reloading")
			WeaponService:_SetAmmo(shooter.Id, math.huge) -- loaded again (cancels the reload): the rate holds
			t.expect(select(2, fire(aimAt(chestOf(target)), { ClientTime = now() + 0.1 }))).toBe("FireRate")
			task.wait(0.5)
			-- the direct hit (150, rockets ignore zones) and the blast (DirectSplash): any direct hit splats
			local hits = hitsOnTarget()
			t.expect(#hits).toBe(2)
			local direct, blast, killed = nil, nil, false
			for _, hit in hits do
				local tag = hit.Request.Tags and hit.Request.Tags[1]
				if tag == "Direct" then
					direct = hit
				elseif tag == "Splash" then
					blast = hit
				end
				killed = killed or hit.Result.Killed
			end
			t.expect(direct).never.toBeNil()
			t.expect(blast).never.toBeNil()
			t.expect(direct.Request.Amount).toBe(definition.Damage)
			t.expect(killed).toBe(true)
			resetTarget()
			table.clear(damaged)
			task.wait(math.max(0.8, definition.FireInterval - 0.4)) -- the next shot is FireInterval after the first
			WeaponService:_SetAmmo(shooter.Id, math.huge)
			local floorPoint = laneB - Vector3.new(4, 0, 0)
			t.expect((fire(aimAt(floorPoint)))).toBe(true)
			task.wait(0.5)
			local splash = hitsOnTarget()
			t.expect(#splash).toBe(1)
			t.expect(splash[1].Request.Tags[1]).toBe("Splash")
			t.expect(splash[1].Request.Amount).toBeGreaterThan(blaster.SplashDamageFar)
			t.expect(splash[1].Request.Amount).toBeLessThan(blaster.SplashDamageNear)
			t.expect(ownerAt(floorPoint)).toBe(shooter.PaintOwnerId)
		end)

		t.it("Tidebucket Slosher: the lob lands on the target, one hit per throw, paint, rate, forged aim", function()
			equip("TidebucketSlosher")
			local targetFeet = feetOf(target)
			t.expect(select(2, fire(aimAt(targetFeet)))).toBe("Charge")
			task.wait(0.7)
			local muzzleDirection = (targetFeet - chestOf(shooter)).Unit
			local origin = WeaponService:GetMuzzlePosition(shooter.Id, muzzleDirection)
			local direction, charge = BotUse.SlosherAim("TidebucketSlosher", origin, targetFeet)
			local inkBefore = ink()
			local ok, reason = fire(direction, { Origin = origin, Charge = charge })
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(inkBefore - ink()).toBeCloseTo(7.5, 1e-6)
			t.expect(select(2, fire(direction, { Origin = origin, Charge = charge, ClientTime = now() + 0.2 }))).toBe("FireRate")
			task.wait(1.2)
			local hits = hitsOnTarget()
			t.expect(#hits).toBe(1)
			local amount = hits[1].Request.Amount
			t.expect(amount == 70 or amount == 34 or amount == 26).toBe(true)
			t.expect(ownerAt(targetFeet - Vector3.new(4, 0, 0))).toBe(shooter.PaintOwnerId)
		end)

		t.it("Ink Sniper: server charge clock, a full-charge headshot splats, taps chip, line paint, busy", function()
			equip("InkSniper")
			local sniper = WeaponData.Require("InkSniper")
			-- wave H (Chat 32): 120 body / 210 head at full charge: aim at the head (5.2 above the feet)
			local direction = aimAt(feetOf(target) + Vector3.new(0, 5.2, 0))
			t.expect(select(2, fire(direction, { Charge = 1 }))).toBe("NotCharging")
			local press = now()
			t.expect((action("BeginPrimary", press))).toBe(true)
			t.expect(select(2, fire(direction, { Charge = 1, ClientTime = press + 0.1 }))).toBe("ChargeTime")
			task.wait(0.2)
			t.expect(WeaponService:IsBusy(shooter.Id)).toBe(true)
			local telegraphsBefore = WeaponService:GetStats().ShotFiredSent
			task.wait(0.95)
			local ammoBefore = WeaponService:GetAmmo(shooter.Id)
			local ok, reason = fire(direction, { Charge = 1 })
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(ammoBefore - WeaponService:GetAmmo(shooter.Id)).toBe(1) -- a round, not ink
			t.expect((action("EndPrimary"))).toBe(true)
			local hits = hitsOnTarget()
			t.expect(#hits).toBe(1)
			t.expect(hits[1].Request.Amount).toBe(HitZones.Apply(ChargerRules.Damage(sniper, 1), "Head", sniper))
			t.expect(hits[1].Result.Killed).toBe(true)
			if #Players:GetPlayers() > 0 then
				t.expect(WeaponService:GetStats().ShotFiredSent).toBeGreaterThan(telegraphsBefore)
			end
			local mid = laneA + Vector3.new(LANE / 2, 0, 0)
			t.expect(ownerAt(mid)).toBe(shooter.PaintOwnerId)
			-- a tap: minimum charge, partial damage
			resetTarget()
			table.clear(damaged)
			task.wait(0.3)
			t.expect((action("BeginPrimary"))).toBe(true)
			task.wait(0.05)
			t.expect((fire(aimAt(chestOf(target)), { Charge = ChargerRules.Params(WeaponData.Require("InkSniper")).MinCharge }))).toBe(true)
			t.expect((action("EndPrimary"))).toBe(true)
			local taps = hitsOnTarget()
			t.expect(#taps).toBe(1)
			-- a body tap (the chest aim): the partial charge's damage, rounded (wave H zones)
			local tapCharge = ChargerRules.Params(sniper).MinCharge
			t.expect(taps[1].Request.Amount).toBe(HitZones.Apply(ChargerRules.Damage(sniper, tapCharge), "Body", sniper))
			t.expect(taps[1].Result.Killed).toBe(false)
		end)

		t.it("Gyre Splatling: spin-up clock, a full 26-shot stream, burst bound, damage, paint", function()
			equip("GyreSplatling")
			local direction = aimAt(chestOf(target))
			local press = now()
			t.expect((action("BeginPrimary", press))).toBe(true)
			t.expect(select(2, fire(direction, { Charge = 1, ClientTime = press + 0.2 }))).toBe("ChargeTime")
			task.wait(0.9)
			local inkBefore = ink()
			local paintBefore = ProjectileService:GetStats().PaintCalls
			local first = now()
			local ok, reason = fire(direction, { Charge = 1, ClientTime = first })
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect((action("EndPrimary"))).toBe(true)
			local accepted = 1
			for k = 1, 25 do
				task.wait(0.066)
				if fire(direction, { Charge = 1, ClientTime = first + k * 0.066 }) then
					accepted += 1
				end
			end
			t.expect(accepted).toBe(26)
			t.expect(select(2, fire(direction, { Charge = 1, ClientTime = first + 1.67 }))).toBe("BurstShots")
			t.expect(inkBefore - ink()).toBeCloseTo(26 * 0.6, 1e-6)
			task.wait(0.4)
			local hits = hitsOnTarget()
			t.expect(#hits).toBeGreaterThanOrEqual(1)
			t.expect(hits[1].Request.Amount).toBe(28)
			t.expect(ProjectileService:GetStats().PaintCalls).toBeGreaterThan(paintBefore)
		end)

		t.it("cleans up", function()
			for _, connection in connections do
				connection:Disconnect()
			end
			ProjectileService:_SetDamageSink(nil)
			for _, id in created do
				CharacterService:UnregisterBot(id)
			end
			RespawnService:SetEnabled(respawnsWereEnabled)
			t.expect(CharacterService:GetCombatant(created[1])).toBeNil()
		end)
	end)
end
