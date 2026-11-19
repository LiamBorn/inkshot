--!strict
--[[
	Integration (playtest, Server datamodel) — the LIVE WeaponService / ProjectileService /
	DamageService / PaintService on the loaded map, with two temporary anchored bots (shooter on team
	1, target on team 2) placed on an open lane. Run through the DevBridge (execute_luau's own VM
	would get un-booted copies):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Weapons/Integration" })
	RespawnService is suspended while the hand-placed bots exist (restored afterwards); the bots are
	unregistered at the end; the paint they made stays on the playtest map.
	A human may be playing in the same Studio session: damage to the test bots from anyone but the
	test shooter is dropped by a ProjectileService damage sink while the spec runs (everything else is
	forwarded to the real DamageService), targets stand on their own ink (no enemy-ink chip), and the
	player Net checks spend only a handful of Seqs.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local HitZones = require(ReplicatedStorage.Shared.Weapons.HitZones)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)

local Services = ServerScriptService:WaitForChild("Server"):WaitForChild("Services")

local SPRITZER = WeaponData.Require("InkAK")
-- Wave H (Chat 32): an InkAK round's damage by hit zone: Body, Head, Limb (34 / 60 / 27).
local ZONED = {
	SPRITZER.Damage,
	HitZones.Apply(SPRITZER.Damage, "Head", SPRITZER),
	HitZones.Apply(SPRITZER.Damage, "Limb", SPRITZER),
}
local PROJECTILE = assert(SPRITZER.Projectile)
local VALIDATION = require(game:GetService("ServerScriptService").Server.Services.SecurityService.ValidationConfig).Weapon -- (audit 2026-11-12, D4 / shared#3) server only
local LANE = 24 -- studs between shooter and target
local SIDESTEP = 12 -- lag-compensation test: the target teleports this far sideways

type Lane = { A: Vector3, B: Vector3, Side: Vector3 }

return function(t: TestKit.Context)
	if not (RunService:IsRunning() and RunService:IsServer()) then
		t.skip("weapon integration (needs a playtest: Server datamodel via the DevBridge)", function() end)
		return
	end
	local CharacterService = (require :: any)(Services:WaitForChild("CharacterService"))
	if not CharacterService:IsStarted() then
		t.skip("weapon integration (services not booted in this VM: use the DevBridge)", function() end)
		return
	end
	local WeaponService = (require :: any)(Services:WaitForChild("WeaponService"))
	local ProjectileService = (require :: any)(Services:WaitForChild("ProjectileService"))
	local DamageService = (require :: any)(Services:WaitForChild("DamageService"))
	local RespawnService = (require :: any)(Services:WaitForChild("RespawnService"))
	local TeamService = (require :: any)(Services:WaitForChild("TeamService"))
	local TurfGridService = (require :: any)(Services:WaitForChild("TurfGridService"))
	local PaintService = (require :: any)(Services:WaitForChild("PaintService"))
	local SecurityService = (require :: any)(Services:WaitForChild("SecurityService"))
	local MovementValidationService = (require :: any)(Services:WaitForChild("MovementValidationService"))

	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	if MatchPhases.ControlsLocked(if type(phase) == "string" then phase else nil) then
		t.skip("weapon integration (match phase " .. tostring(phase) .. " locks controls)", function() end)
		return
	end

	local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)

	-- An open, flat lane of LANE studs along +X (and a side spot), clear at body height, away from players.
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
			if hit ~= nil and hit.Normal.Y > 0.99 then
				return hit.Position
			end
			return nil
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
						local a = floorAt(centre.Position.X + dx * 12, centre.Position.Z + dz * 12)
						if a ~= nil then
							local b = floorAt(a.X + LANE, a.Z)
							local side = floorAt(a.X + LANE, a.Z + SIDESTEP)
							local farFromPlayers = true
							for _, position in players do
								if ((position - a) * flat).Magnitude < 40 or ((position - a - Vector3.new(LANE, 0, 0)) * flat).Magnitude < 40 then
									farFromPlayers = false
								end
							end
							if
								farFromPlayers
								and b ~= nil
								and side ~= nil
								and math.abs(b.Y - a.Y) < 0.05
								and math.abs(side.Y - a.Y) < 0.05
								and clear(a + Vector3.new(0, 1, 0), b + Vector3.new(0, 1, 0))
								and clear(a + Vector3.new(0, 4.2, 0), b + Vector3.new(0, 4.2, 0))
								and clear(a + Vector3.new(0, 7, 0), b + Vector3.new(0, 7, 0))
								and clear(b + Vector3.new(0, 1, 0), side + Vector3.new(0, 1, 0))
								and clear(b + Vector3.new(0, 4.2, 0), side + Vector3.new(0, 4.2, 0))
								and clear(a + Vector3.new(0, 4.2, 0), side + Vector3.new(0, 4.2, 0))
								and clear(a + Vector3.new(0, 4.2, 0), a + Vector3.new(0, 40, 0))
							then
								return { A = a, B = b, Side = side }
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
		t.skip("weapon integration (no open lane found on the active map)", function() end)
		return
	end
	local laneA, laneB, laneSide = lane.A, lane.B, lane.Side

	local created: { number } = {}
	local shooter: any = nil
	local target: any = nil
	local ready = false
	local respawnsWereEnabled = true
	local damaged: { any } = {}
	local eliminations: { any } = {}
	local connections: { any } = {}
	local seqs: { [number]: number } = {}

	local function rootCFrame(feet: Vector3, facing: Vector3): CFrame
		local root = feet + Vector3.new(0, CharacterRig.GetFeetOffset() + 0.05, 0)
		return CFrame.lookAt(root, root + facing)
	end

	-- Anchored so positions (and the hit history) are exact.
	local function place(combatant: any, feet: Vector3, facing: Vector3)
		MovementValidationService:GrantGrace(combatant.Id, 3)
		local model = CharacterService:GetCharacter(combatant.Id)
		local root = CharacterService:GetRootPart(combatant.Id)
		assert(model ~= nil and root ~= nil, "bot has no character")
		root.Anchored = true
		model:PivotTo(rootCFrame(feet, facing))
	end

	local function spawnBot(name: string, teamId: number, feet: Vector3, facing: Vector3): any
		local combatant = CharacterService:RegisterBot(name)
		table.insert(created, combatant.Id)
		TeamService:SetTeam(combatant.Id, teamId)
		CharacterService:SpawnCharacter(combatant.Id, rootCFrame(feet, facing))
		place(combatant, feet, facing)
		CharacterService:RemoveModifier(combatant.Id, CharacterState.Modifier.SpawnProtected)
		CharacterService:SetState(combatant.Id, CharacterState.Id.KidGround, "WeaponSpec")
		DamageService:ResetHealth(combatant.Id)
		return combatant
	end

	-- The combatant's own ink under its feet: no enemy-ink chip while HP is being measured.
	local function friendlyFloor(combatant: any, feet: Vector3)
		PaintService:Paint(
			{ OwnerId = combatant.PaintOwnerId, CombatantId = combatant.Id, Kind = "System" },
			{ Position = feet + Vector3.new(0, 0.3, 0), Radius = 7, Normal = Vector3.yAxis }
		)
	end

	-- Revives a splatted bot in place (RespawnService is suspended).
	local function revive(combatant: any, feet: Vector3, facing: Vector3)
		CharacterService:SpawnCharacter(combatant.Id, rootCFrame(feet, facing))
		place(combatant, feet, facing)
		CharacterService:RemoveModifier(combatant.Id, CharacterState.Modifier.SpawnProtected)
		CharacterService:SetState(combatant.Id, CharacterState.Id.KidGround, "WeaponSpec")
		DamageService:ResetHealth(combatant.Id)
	end

	local function chestOf(combatant: any): Vector3
		local root = CharacterService:GetRootPart(combatant.Id)
		return ShotMath.GetChest(ShotMath.GetFeet(root.Position))
	end

	-- Muzzle -> point, the convergence a client applies (the muzzle sits right of the chest).
	local function aimAt(combatant: any, point: Vector3): Vector3
		local muzzle = WeaponService:GetMuzzlePosition(combatant.Id, (point - chestOf(combatant)).Unit)
		return (point - muzzle).Unit
	end

	local function request(combatant: any, direction: Vector3, overrides: { [string]: any }?): any
		-- Wave H (Chat 32): these cases predate magazines (Tests/Combat/Arsenal and Weapons/Integration/
		-- ArsenalLive cover them): every request finds a full magazine.
		WeaponService:_SetAmmo(combatant.Id, math.huge)
		local seq = (seqs[combatant.Id] or WeaponService:GetFireSequence(combatant.Id)) + 1
		seqs[combatant.Id] = seq
		local payload: { [string]: any } = {
			Seq = seq,
			WeaponId = "InkAK",
			Origin = WeaponService:GetMuzzlePosition(combatant.Id, direction),
			Direction = direction.Unit,
			ClientTime = Workspace:GetServerTimeNow(),
		}
		if overrides ~= nil then
			for key, value in overrides do
				payload[key] = value
			end
		end
		return payload
	end

	local function waitCooldown()
		task.wait(SPRITZER.FireInterval * (1 + VALIDATION.BurstShots) + 0.05)
	end

	-- Hits on `victimId` by the test shooter.
	local function hitsOn(victimId: number): { any }
		local list = {}
		for _, entry in damaged do
			if entry.Request.VictimId == victimId and entry.Request.AttackerId == shooter.Id then
				table.insert(list, entry)
			end
		end
		return list
	end

	-- Specs are collected first and run afterwards: set up lazily inside the first test.
	local function setup()
		if ready then
			return
		end
		ready = true
		respawnsWereEnabled = RespawnService:IsEnabled()
		RespawnService:SetEnabled(false)
		ProjectileService:_SetDamageSink(function(damageRequest: any): any
			local victim = damageRequest.VictimId
			local attacker = damageRequest.AttackerId
			if table.find(created, victim) ~= nil and (shooter == nil or attacker ~= shooter.Id) then
				return { Applied = 0, Blocked = true, Killed = false, VictimHealth = DamageService:GetHealth(victim) }
			end
			return DamageService:ApplyDamage(damageRequest)
		end)
		table.insert(
			connections,
			DamageService.Damaged:Connect(function(damageRequest: any, result: any)
				table.insert(damaged, { Request = damageRequest, Result = result })
			end)
		)
		table.insert(
			connections,
			DamageService.Eliminated:Connect(function(event: any)
				table.insert(eliminations, event)
			end)
		)
		shooter = spawnBot("WeaponSpecShooter", 1, laneA, Vector3.xAxis)
		target = spawnBot("WeaponSpecTarget", 2, laneB, -Vector3.xAxis)
		friendlyFloor(target, laneB)
		friendlyFloor(target, laneSide)
		task.wait(0.5) -- fill the hit history
	end

	t.describe("live weapon services", function()
		t.beforeEach(setup)

		t.it("equips the default InkAK on registration and replicates it on the record", function()
			t.expect(WeaponService:GetLoadout(shooter.Id).WeaponId).toBe("InkAK")
			t.expect(shooter.Record:GetAttribute(Keys.CombatantAttributes.WeaponId)).toBe("InkAK")
			t.expect(WeaponService:IsBusy(shooter.Id)).toBe(false)
			t.expect(TeamService:CanDamage(shooter.Id, target.Id)).toBe(true)
		end)

		t.it("spends a round (wave H: not ink) and damages a hostile target through DamageService", function()
			local direction = aimAt(shooter, chestOf(target))
			local payload = request(shooter, direction) -- a full magazine
			local ammoBefore = WeaponService:GetAmmo(shooter.Id)
			local inkBefore = CharacterService:GetInk(shooter.Id)
			local accepted, reason = WeaponService:SubmitFire(shooter.Id, payload)
			t.expect(reason).toBeNil()
			t.expect(accepted).toBe(true)
			t.expect(WeaponService:GetAmmo(shooter.Id)).toBe(ammoBefore - 1)
			t.expect(CharacterService:GetInk(shooter.Id)).toBeGreaterThanOrEqual(inkBefore - 1e-6) -- reloads pay
			task.wait(0.35)
			local hits = hitsOn(target.Id)
			t.expect(#hits).toBe(1)
			local hit = hits[1]
			t.expect(hit.Request.AttackerId).toBe(shooter.Id)
			-- the chest aim lands on the Body (34) or, with the spread, the Head (60)
			t.expect(table.find(ZONED, hit.Request.Amount)).never.toBeNil()
			t.expect(hit.Request.WeaponId).toBe("InkAK")
			t.expect(hit.Request.SourceKind).toBe("Weapon")
			t.expect(hit.Result.Applied).toBe(hit.Request.Amount)
			t.expect(hit.Result.Blocked).toBe(false)
			t.expect(DamageService:GetHealth(target.Id)).toBeLessThanOrEqual(DamageService:GetMaxHealth(target.Id) - hit.Result.Applied)
		end)

		t.it("paints the floor where the round lands (impact splat + trail drips)", function()
			waitCooldown()
			local statsBefore = ProjectileService:GetStats()
			local aimPoint = laneA + Vector3.new(14, 0, 0)
			local direction = (aimPoint - chestOf(shooter)).Unit
			t.expect((WeaponService:SubmitFire(shooter.Id, request(shooter, direction)))).toBe(true)
			task.wait(0.4)
			local stats = ProjectileService:GetStats()
			t.expect(stats.HitWorld).toBeGreaterThan(statsBefore.HitWorld)
			t.expect(stats.PaintCalls).toBeGreaterThan(statsBefore.PaintCalls)
			t.expect(stats.PaintClaimedCells).toBeGreaterThan(statsBefore.PaintClaimedCells)
			local sample = TurfGridService:GetOwnerAt(aimPoint, Vector3.yAxis, 2)
			t.expect(sample.OwnerId).toBe(shooter.PaintOwnerId)
		end)

		t.it("respects the cooldown and rejects fake spam, replays and bad requests", function()
			waitCooldown()
			local up = Vector3.yAxis
			local first = request(shooter, up)
			t.expect((WeaponService:SubmitFire(shooter.Id, first))).toBe(true)
			t.expect(select(2, WeaponService:SubmitFire(shooter.Id, first))).toBe("Duplicate")
			local tooSoon = request(shooter, up, { ClientTime = first.ClientTime + SPRITZER.FireInterval * 0.5 })
			t.expect(select(2, WeaponService:SubmitFire(shooter.Id, tooSoon))).toBe("FireRate")
			t.expect(select(2, WeaponService:SubmitFire(shooter.Id, request(shooter, up, { ClientTime = first.ClientTime - 5 })))).toBe("ClockSkew")
			t.expect(select(2, WeaponService:SubmitFire(shooter.Id, request(shooter, up, { WeaponId = "InkSniper" })))).toBe("NotEquipped")
			t.expect(select(2, WeaponService:SubmitFire(shooter.Id, request(shooter, up, { Direction = Vector3.new(0 / 0, 0, 0) })))).toBe("Malformed")
			t.expect(select(2, WeaponService:SubmitFire(shooter.Id, { Seq = 1 }))).toBe("Malformed")
			waitCooldown()
			local farOrigin = request(shooter, up, { Origin = chestOf(shooter) + Vector3.new(0, 0, 30) })
			t.expect(select(2, WeaponService:SubmitFire(shooter.Id, farOrigin))).toBe("Muzzle")
			-- spam: 40 requests at once claiming a tight history -> held to the fire rate on the client's clock and the
			-- clock window. (2026-10-12, live fix: shots) after the waits above the arrival budget also holds the gap (a
			-- hiccup's queued shots pass), so the bound is the spacing, not BurstShots + 1
			waitCooldown()
			local now = Workspace:GetServerTimeNow()
			local acceptedSpam = 0
			for index = 1, 40 do
				local spam = request(shooter, up, { ClientTime = now - 0.9 + index * SPRITZER.FireInterval * 0.3 })
				if WeaponService:SubmitFire(shooter.Id, spam) then
					acceptedSpam += 1
				end
			end
			t.expect(acceptedSpam).toBeLessThanOrEqual(math.floor((0.9 + VALIDATION.MaxFutureSkew) / (SPRITZER.FireInterval - VALIDATION.IntervalTolerance)) + 1)
			t.expect(acceptedSpam).toBeGreaterThanOrEqual(1)
		end)

		-- Chat 28: after a swap (Gun Game) the client's new weapon fires at once: no false Weapon.FireRate
		t.it("restarts the fire cadence when the weapon is swapped, then enforces the new interval", function()
			waitCooldown()
			-- (2026-10-12, live fix: shots) the spam test before this one now accepts shots up to MaxFutureSkew ahead of
			-- the server clock (a hiccup's queued shots pass), so wait until this test's back-dated base (now - 0.3) is past
			-- them: a real client's clock never runs backwards
			task.wait(VALIDATION.MaxFutureSkew + 0.3 + SPRITZER.FireInterval)
			CharacterService:AddInk(shooter.Id, 1000)
			local up = Vector3.yAxis
			local outcome: { [string]: any } = {}
			local ran, problem = pcall(function()
				-- client times in the recent past: every later claim stays inside MaxFutureSkew (0.25 s)
				local base = Workspace:GetServerTimeNow() - 0.3
				local first = request(shooter, up, { ClientTime = base })
				outcome.First = (WeaponService:SubmitFire(shooter.Id, first))
				outcome.Equipped = WeaponService:Equip(shooter.Id, { WeaponId = "InkShotgun", SubWeaponId = "", SpecialId = "" })
				local swapped = request(shooter, up, { WeaponId = "InkShotgun", ClientTime = base + 0.03 })
				outcome.Swapped, outcome.SwappedReason = WeaponService:SubmitFire(shooter.Id, swapped)
				local tooSoon = request(shooter, up, { WeaponId = "InkShotgun", ClientTime = base + 0.13 })
				outcome.TooSoon = select(2, WeaponService:SubmitFire(shooter.Id, tooSoon))
				-- re-equipping the SAME weapon keeps the cadence (the client keeps its weapon too)
				WeaponService:Equip(shooter.Id, { WeaponId = "InkShotgun", SubWeaponId = "", SpecialId = "" })
				local again = request(shooter, up, { WeaponId = "InkShotgun", ClientTime = base + 0.2 })
				outcome.Again = select(2, WeaponService:SubmitFire(shooter.Id, again))
			end)
			WeaponService:Equip(shooter.Id, { WeaponId = "InkAK", SubWeaponId = "", SpecialId = "" })
			CharacterService:AddInk(shooter.Id, 1000)
			t.expect(problem).toBeNil()
			t.expect(ran).toBe(true)
			t.expect(outcome.First).toBe(true)
			t.expect(outcome.Equipped).toBe(true)
			t.expect(outcome.SwappedReason).toBeNil()
			t.expect(outcome.Swapped).toBe(true)
			t.expect(outcome.TooSoon).toBe("FireRate")
			t.expect(outcome.Again).toBe("FireRate")
			t.expect(WeaponService:GetLoadout(shooter.Id).WeaponId).toBe("InkAK")
		end)

		t.it("refuses to fire with an empty magazine or outside a firing state", function()
			waitCooldown()
			-- wave H (Chat 32): the InkAK fires rounds (an empty tank only stops reloads; weapons without a
			-- magazine still need their ink: Archetypes/Integration)
			local payload = request(shooter, Vector3.yAxis)
			WeaponService:_SetAmmo(shooter.Id, 0)
			CharacterService:AddInk(shooter.Id, -1000)
			t.expect(select(2, WeaponService:SubmitFire(shooter.Id, payload))).toBe("NoAmmo")
			CharacterService:AddInk(shooter.Id, 1000)
			waitCooldown()
			t.expect((WeaponService:SubmitFire(shooter.Id, request(shooter, Vector3.yAxis)))).toBe(true) -- loaded again
			t.expect(CharacterService:SetState(shooter.Id, CharacterState.Id.SquidDry, "WeaponSpec")).toBe(true)
			t.expect(select(2, WeaponService:SubmitFire(shooter.Id, request(shooter, Vector3.yAxis)))).toBe("CannotFire")
			t.expect(CharacterService:SetState(shooter.Id, CharacterState.Id.KidAir, "WeaponSpec")).toBe(true)
		end)

		t.it("lag-compensates: a late shot hits where the target WAS for the shooter", function()
			DamageService:ResetHealth(target.Id)
			place(target, laneB, -Vector3.xAxis)
			task.wait(0.6)
			local oldChest = chestOf(target)
			local before = #hitsOn(target.Id)
			place(target, laneSide, -Vector3.xAxis) -- the target steps out of the lane
			task.wait(0.05)
			local origin = chestOf(shooter) + Vector3.new(1.5, 0, 0)
			local velocity = (oldChest - origin).Unit * PROJECTILE.Speed
			local now = Workspace:GetServerTimeNow()
			-- a shooter 200 ms behind still saw the target in the lane
			ProjectileService:Spawn({
				OwnerId = shooter.Id,
				Origin = origin,
				Velocity = velocity,
				Params = PROJECTILE,
				Radius = PROJECTILE.Radius,
				SpawnTime = now - 0.2,
				ViewDelay = 0.25,
				Damage = SPRITZER.Damage,
				WeaponId = "InkAK",
			})
			task.wait(0.4)
			t.expect(#hitsOn(target.Id)).toBe(before + 1)
			-- the same shot without compensation flies through the empty lane
			ProjectileService:Spawn({
				OwnerId = shooter.Id,
				Origin = origin,
				Velocity = velocity,
				Params = PROJECTILE,
				Radius = PROJECTILE.Radius,
				Damage = SPRITZER.Damage,
				WeaponId = "InkAK",
			})
			task.wait(0.4)
			t.expect(#hitsOn(target.Id)).toBe(before + 1)
			local box, size = ProjectileService:GetHistoricalHitbox(target.Id, now - 0.3)
			t.expect(box).never.toBeNil()
			local expectedCentre = oldChest - Vector3.new(0, WeaponData.Framework.ChestHeightKid - 2.9, 0)
			t.expect((box.Position - expectedCentre).Magnitude).toBeLessThan(0.5)
			t.expect(size.Y).toBeCloseTo(5.8, 1e-6)
		end)

		t.it("splats a full-health target once its hits add up to the max HP (wave H: 200 HP, zoned)", function()
			-- Chat 28 (deterministic): the "refuses to fire" case leaves the shooter KidAir, and the AIR
			-- spread of a fresh shot (11 x 0.45 = 4.95 degrees) can put a round 2.3 studs off the chest at
			-- this range, outside the 2.04-stud hit radius, depending on the per-run shot seed. Grounded
			-- (2.48 degrees -> at most 1.2 studs) every round hits. The target's hit history settles for
			-- longer than MaxLagCompensation before the first shot.
			-- Wave H (Chat 32): 200 HP and hit zones. Rounds aimed at the chest (4.2 above the feet) land
			-- within 1.2 studs of it: Body (34) or Head (60, from 4.6) — six body hits, four heads, so the
			-- splat comes with the hit whose damage completes the max HP, never before.
			local zoned = ZONED
			CharacterService:SetState(shooter.Id, CharacterState.Id.KidGround, "WeaponSpec")
			place(shooter, laneA, Vector3.xAxis)
			CharacterService:AddInk(shooter.Id, 1000)
			place(target, laneSide, -Vector3.xAxis)
			friendlyFloor(target, laneSide)
			DamageService:ResetHealth(target.Id)
			task.wait(0.6)
			table.clear(eliminations)
			local maxHealth = DamageService:GetMaxHealth(target.Id)
			local needed = math.ceil(maxHealth / zoned[3]) -- worst case: every round a limb hit
			local shots = 0
			local dealt = 0
			local report: { string } = {}
			for shot = 1, needed do
				waitCooldown()
				local hitsBefore = #hitsOn(target.Id)
				local direction = aimAt(shooter, chestOf(target))
				local accepted, reason = WeaponService:SubmitFire(shooter.Id, request(shooter, direction))
				if accepted then
					shots += 1
				end
				-- wait for this round to land (a loaded server may be slow), then record what it did
				local landBy = os.clock() + 1
				while #hitsOn(target.Id) == hitsBefore and os.clock() < landBy do
					task.wait(0.03)
				end
				local hits = hitsOn(target.Id)
				local last = if #hits > hitsBefore then hits[#hits] else nil
				if last ~= nil then
					dealt += last.Result.Applied
					if table.find(zoned, last.Request.Amount) == nil then
						error(string.format("hit for %s: not a zoned InkAK hit", tostring(last.Request.Amount)), 0)
					end
				end
				table.insert(
					report,
					string.format(
						"shot %d %s: %s, HP %.1f",
						shot,
						if accepted then "accepted" else "refused " .. tostring(reason),
						if last ~= nil then string.format("hit %s/%s", tostring(last.Request.Amount), tostring(last.Result.Applied)) else "MISS",
						DamageService:GetHealth(target.Id)
					)
				)
				if dealt < maxHealth and not DamageService:IsAlive(target.Id) then
					error("target splatted before its HP was gone: " .. table.concat(report, "; "), 0)
				end
				if dealt >= maxHealth then
					break
				end
			end
			t.expect(shots).toBeGreaterThanOrEqual(math.ceil(maxHealth / zoned[2])) -- at least four (heads)
			-- The last round may still be in flight when a loaded server (full integration run) is slow:
			-- wait for it to land instead of asserting after a fixed delay.
			local deadline = os.clock() + 2
			while DamageService:IsAlive(target.Id) and os.clock() < deadline do
				task.wait(0.05)
			end
			if DamageService:IsAlive(target.Id) then
				error("target survived its max HP of hits: " .. table.concat(report, "; "), 0)
			end
			t.expect(DamageService:IsAlive(target.Id)).toBe(false)
			t.expect(#eliminations).toBe(1)
			t.expect(eliminations[1].VictimId).toBe(target.Id)
			t.expect(eliminations[1].KillerId).toBe(shooter.Id)
			t.expect(eliminations[1].WeaponId).toBe("InkAK")
			-- dead combatants are no longer hit: a fourth shot flies through
			local before = #hitsOn(target.Id)
			waitCooldown()
			WeaponService:SubmitFire(shooter.Id, request(shooter, aimAt(shooter, chestOf(target))))
			task.wait(0.3)
			t.expect(#hitsOn(target.Id)).toBe(before)
			revive(target, laneSide, -Vector3.xAxis)
		end)

		t.it("rejects a player's malformed, flooding and over-rate requests through Net", function()
			local player = Players:GetPlayers()[1]
			local combatant = if player ~= nil then CharacterService:GetCombatantByPlayer(player) else nil
			if player == nil or combatant == nil or CharacterService:GetRootPart(combatant.Id) == nil then
				print("[WeaponSpec] no player character in this playtest: Net path not exercised")
				return
			end
			local function count(category: string): number
				return SecurityService:GetViolationCount(player, category)
			end
			-- (Chat 28) the requests below are shooter requests: the Studio player's saved loadout may be
			-- any weapon (a charger refuses them as NotCharging), so it holds a InkAK for this case
			local original = WeaponService:GetLoadout(combatant.Id)
			local swapped = original ~= nil and original.WeaponId ~= "InkAK"
			if original ~= nil and swapped then
				WeaponService:Equip(combatant.Id, { WeaponId = "InkAK", SubWeaponId = original.SubWeaponId, SpecialId = original.SpecialId })
			end
			local schemaBefore = count("Net.Schema")
			local floodBefore = count("Net.RateLimit")
			local rateBefore = count("Weapon.FireRate")
			local replayBefore = count("Weapon.Sequence")
			task.wait(1.2) -- let the player's Net bucket refill
			local clientTime = Workspace:GetServerTimeNow()
			local mine = 0
			local watcher = WeaponService.ShotResolved:Connect(function(id: number, fire: any)
				if id == combatant.Id and fire.ClientTime == clientTime then
					mine += 1
				end
			end)
			seqs[combatant.Id] = nil -- continue from the player's live sequence
			local liveSeq = WeaponService:GetFireSequence(combatant.Id)
			-- malformed payloads never reach WeaponService
			Net.Server._Dispatch(player, "RequestWeaponFire", { Seq = "one" })
			Net.Server._Dispatch(player, "RequestWeaponFire", request(combatant, Vector3.yAxis, { Direction = Vector3.new(3, 0, 0), ClientTime = clientTime }))
			Net.Server._Dispatch(player, "RequestWeaponFire", request(combatant, Vector3.yAxis, { Extra = true, ClientTime = clientTime }))
			Net.Server._Dispatch(player, "RequestWeaponFire", "not a table")
			-- over-rate: five fresh Seqs claiming the same moment
			for _ = 1, 5 do
				Net.Server._Dispatch(player, "RequestWeaponFire", request(combatant, Vector3.yAxis, { ClientTime = clientTime }))
			end
			-- a flood of one replayed request: the Net bucket (30 burst) drops the excess, replays are dropped
			local replay = request(combatant, Vector3.yAxis, { ClientTime = clientTime })
			for _ = 1, 45 do
				Net.Server._Dispatch(player, "RequestWeaponFire", replay)
			end
			task.wait()
			watcher:Disconnect()
			-- hand the player's own client its sequence back (it keeps counting from its last Seq)
			WeaponService:_SetFireSequence(combatant.Id, liveSeq)
			seqs[combatant.Id] = nil
			if original ~= nil and swapped then
				WeaponService:Equip(combatant.Id, original)
			end
			t.expect(count("Net.Schema")).toBe(schemaBefore + 3)
			t.expect(count("Net.RateLimit")).toBeGreaterThanOrEqual(floodBefore + 10)
			t.expect(count("Weapon.FireRate")).toBeGreaterThanOrEqual(rateBefore + 4)
			t.expect(count("Weapon.Sequence")).toBeGreaterThanOrEqual(replayBefore + 10)
			t.expect(mine).toBeLessThanOrEqual(1)
		end)

		t.it("cleans up its bots and restores respawns", function()
			ProjectileService:_SetDamageSink(nil)
			for _, connection in connections do
				connection:Disconnect()
			end
			table.clear(connections)
			for _, id in created do
				CharacterService:UnregisterBot(id)
			end
			for _, id in created do
				t.expect(CharacterService:GetCombatant(id)).toBeNil()
				t.expect(WeaponService:GetLoadout(id)).toBeNil()
			end
			table.clear(created)
			if respawnsWereEnabled then
				RespawnService:SetEnabled(true)
			end
			t.expect(RespawnService:IsEnabled()).toBe(respawnsWereEnabled)
		end)
	end)
end
