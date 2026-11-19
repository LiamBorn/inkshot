--!strict
--[[
	Playtest probe (Server datamodel, through the DevBridge; NOT part of the Integration filter): how far
	every wave H gun's shots really go from a kid STANDING ON FLAT GROUND, measured on the live services
	(Chat 42, the user's 2026-10-04 request "the bullets should travel a bit further"):
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Weapons/Playtest/RangeProbe" })
	then read ServerScriptService attribute "RangeProbe" (JSON).

	A temporary flat floor (runtime part, destroyed at the end) high above the active map, one spec bot (no AI,
	anchored) standing at one end facing +X. For each projectile gun (Ink AK, Ink Pistol, Ink Burst Rifle, Ink
	Shotgun, Ink RPG):
	  * Direct: ProjectileService:Spawn with the weapon's own Projectile block, the gameplay muzzle of the bot
	    and an exactly level direction (no spread): where the round ends (World = the floor, Expired = lifetime
	    mid-air) -> the max travel distance (horizontal, from the bot's feet).
	  * Weapon: the same shot through WeaponService:SubmitFire (the archetype's Resolve: spread from the shot
	    seed, pellets): every round's end (Shotgun: 8 pellets).
	  * Shape (Shared/Weapons/Ballistics, the integrator the server, the client prediction and the renderer
	    share): where the drop starts (end of the straight phase), where the round is 1 stud below the line,
	    and the floor hit computed without the world (must equal the live Direct value).
	Ink Sniper (hitscan): the full-charge beam length (ChargerRules.Range) checked with ProjectileService:Hitscan
	against a wall just inside / just outside it. Bots: BotUse.Profile preferred distance and the trigger range
	(Range x BotConfig.Fight.FireRange).
	Owner: Chat 42.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local BotConfig = require(ReplicatedStorage.Shared.Config.BotConfig)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local Ballistics = require(ReplicatedStorage.Shared.Weapons.Ballistics)
local BotUse = require(ServerScriptService.Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Parent.Bombs.Support.Live)

local STATE = "RangeProbe"
local GUNS = { "InkAK", "InkPistol", "InkBurstRifle", "InkShotgun", "InkRPG" }
local FLOOR_LENGTH = 420
local FLOOR_WIDTH = 40
local FLOOR_LIFT = 160 -- studs above the top of the active map
local FEET = CharacterRig.GetFeetOffset()
local LEVEL = Vector3.xAxis

local function round(value: number?): number?
	if value == nil then
		return nil
	end
	return math.floor(value * 10 + 0.5) / 10
end

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(b.X - a.X, 0, b.Z - a.Z).Magnitude
end

-- The pure shape of a level shot from `origin` (the shared integrator): drop start, 1-stud drop, floor hit.
local function shape(params: any, speed: number, origin: Vector3, feet: Vector3, floorY: number): { [string]: number? }
	local state = Ballistics.newState(origin, LEVEL * speed)
	local dropStart: number? = nil
	local dropOne: number? = nil
	local floorHit: number? = nil
	local previous = origin
	while state.Age + 1e-9 < params.Lifetime do
		Ballistics.Step(state, params)
		local position = state.Position
		if dropStart == nil and position.Y < origin.Y - 1e-4 then
			dropStart = flat(feet, previous)
		end
		if dropOne == nil and position.Y < origin.Y - 1 then
			dropOne = flat(feet, position)
		end
		if position.Y <= floorY then
			local alpha = (previous.Y - floorY) / math.max(previous.Y - position.Y, 1e-9)
			floorHit = flat(feet, previous:Lerp(position, alpha))
			break
		end
		previous = position
	end
	return {
		DropStart = round(dropStart),
		OneStudDrop = round(dropOne),
		FloorHit = round(floorHit),
		LifetimeEnd = if floorHit == nil then round(flat(feet, state.Position)) else nil,
	}
end

return function(t: TestKit.Context)
	local S, why = Live.services()
	if S == nil then
		t.skip("range probe (" .. tostring(why) .. ")", function() end)
		return
	end
	local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
	if map == nil or not map:IsA("Model") then
		t.skip("range probe (no active map)", function() end)
		return
	end
	local W = S.WeaponService
	local PS = S.ProjectileService
	local CS = S.CharacterService

	t.it("measures every wave H gun's reach from a kid standing on flat ground", function()
		ServerScriptService:SetAttribute(STATE, "running")
		local centre, size = (map :: Model):GetBoundingBox()
		local floorTop = centre.Position.Y + size.Y / 2 + FLOOR_LIFT
		local floor = Instance.new("Part")
		floor.Name = "Chat42RangeProbeFloor"
		floor.Anchored = true
		floor.CanCollide = true
		floor.Size = Vector3.new(FLOOR_LENGTH, 2, FLOOR_WIDTH)
		floor.CFrame = CFrame.new(centre.Position.X, floorTop - 1, centre.Position.Z)
		floor.Parent = Workspace
		local wall: Part? = nil
		local feet = Vector3.new(centre.Position.X - FLOOR_LENGTH / 2 + 10, floorTop, centre.Position.Z)
		local bot: any = nil
		local events: { { Id: number, Event: any, At: number } } = {}
		local connection = PS.ProjectileEvent:Connect(function(id: number, event: any)
			if event.Kind ~= "Trail" and event.Position.Y > floorTop - 40 then
				table.insert(events, { Id = id, Event = event, At = os.clock() })
			end
		end)
		local results: { [string]: any } = {}
		-- RespawnService spawns every combatant at its team's spawn: suspended while the bot stands up here.
		local respawnsWereEnabled = S.RespawnService:IsEnabled()
		S.RespawnService:SetEnabled(false)
		local rootAt = feet + Vector3.new(0, FEET + 0.05, 0)
		local function stand()
			S.MovementValidationService:GrantGrace(bot.Id, 30)
			local rootPart = CS:GetRootPart(bot.Id)
			assert(rootPart ~= nil, "the probe bot has no character")
			rootPart.Anchored = true
			CS:GetCharacter(bot.Id):PivotTo(CFrame.lookAt(rootAt, rootAt + LEVEL))
		end
		local ok, err = pcall(function()
			bot = CS:RegisterBot("RangeProbeBot")
			S.TeamService:SetTeam(bot.Id, 1)
			CS:SpawnCharacter(bot.Id, CFrame.lookAt(rootAt, rootAt + LEVEL))
			stand()
			CS:RemoveModifier(bot.Id, CharacterState.Modifier.SpawnProtected)
			CS:SetState(bot.Id, CharacterState.Id.KidGround, "Chat42RangeProbe")
			task.wait(0.4) -- the shooter's position history (muzzle validation) catches up
			local seq = { Fire = W:GetFireSequence(bot.Id), Action = W:GetSequence(bot.Id, "Action") }

			for _, weaponId in GUNS do
				local definition = WeaponData.Require(weaponId)
				local projectile = assert(definition.Projectile, weaponId .. " has no Projectile block")
				stand()
				local muzzle = W:GetMuzzlePosition(bot.Id, LEVEL) :: Vector3
				assert(math.abs(muzzle.Y - feet.Y - 4.2) < 1, string.format("the probe bot is not on the floor (muzzle %.1f above it)", muzzle.Y - feet.Y))
				-- Direct: the live simulator, no spread.
				table.clear(events)
				local directId = PS:Spawn({
					OwnerId = bot.Id,
					Origin = muzzle,
					Velocity = LEVEL * projectile.Speed,
					Params = projectile,
					Radius = projectile.Radius,
					HitCombatants = false,
					Seed = 1,
				})
				Live.waitFor(function()
					for _, entry in events do
						if entry.Id == directId then
							return true
						end
					end
					return false
				end, projectile.Lifetime + 1)
				local direct: any = nil
				for _, entry in events do
					if entry.Id == directId then
						direct = { Kind = entry.Event.Kind, Reason = entry.Event.Reason, Distance = round(flat(feet, entry.Event.Position)) }
					end
				end
				-- Weapon: the real fire path (archetype Resolve with the seed's spread / pellets).
				table.clear(events)
				W:Equip(bot.Id, { WeaponId = weaponId, SubWeaponId = "", SpecialId = "" })
				task.wait(0.45)
				W:_SetAmmo(bot.Id, math.huge)
				if definition.SemiAuto == true then
					seq.Action += 1
					W:SubmitAction(bot.Id, BotUse.Action(weaponId, seq.Action, "BeginPrimary", Workspace:GetServerTimeNow()))
				end
				seq.Fire += 1
				local accepted, reason = W:SubmitFire(bot.Id, {
					Seq = seq.Fire,
					WeaponId = weaponId,
					Origin = W:GetMuzzlePosition(bot.Id, LEVEL),
					Direction = LEVEL,
					ClientTime = Workspace:GetServerTimeNow(),
				})
				if definition.SemiAuto == true then
					seq.Action += 1
					W:SubmitAction(bot.Id, BotUse.Action(weaponId, seq.Action, "EndPrimary", Workspace:GetServerTimeNow()))
				end
				task.wait(projectile.Lifetime + 0.3)
				local distances: { number } = {}
				local kinds: { [string]: number } = {}
				for _, entry in events do
					table.insert(distances, round(flat(feet, entry.Event.Position)) :: number)
					local key = entry.Event.Kind .. (if entry.Event.Reason ~= nil then ":" .. entry.Event.Reason else "")
					kinds[key] = (kinds[key] or 0) + 1
				end
				table.sort(distances)
				local profile = BotUse.Profile(weaponId)
				results[weaponId] = {
					Speed = projectile.Speed,
					StraightTime = projectile.StraightTime,
					Gravity = projectile.Gravity,
					Drag = projectile.Drag,
					Lifetime = projectile.Lifetime,
					Range = definition.Range,
					Falloff = definition.Falloff,
					MuzzleHeight = round(muzzle.Y - feet.Y),
					MuzzleForward = round(flat(feet, muzzle)),
					Direct = direct,
					Weapon = {
						Accepted = accepted,
						Reason = reason,
						Rounds = #distances,
						Min = distances[1],
						Max = distances[#distances],
						Kinds = kinds,
					},
					Shape = shape(projectile, projectile.Speed, muzzle, feet, floorTop),
					Bots = {
						Preferred = round(profile.PreferredRange),
						Trigger = round(definition.Range * BotConfig.Fight.FireRange),
					},
				}
			end

			-- Ink Sniper: the full-charge hitscan length, bracketed by a wall just inside / outside it.
			local sniper = WeaponData.Require("InkSniper")
			local reach = ChargerRules.Range(sniper, 1)
			local muzzle = W:GetMuzzlePosition(bot.Id, LEVEL) :: Vector3
			local probeWall = Instance.new("Part")
			probeWall.Name = "Chat42RangeProbeWall"
			probeWall.Anchored = true
			probeWall.CanCollide = true
			probeWall.Size = Vector3.new(2, 30, FLOOR_WIDTH)
			probeWall.Parent = Workspace
			wall = probeWall
			local function scanAt(distance: number): number?
				probeWall.CFrame = CFrame.new(muzzle.X + distance + 1, floorTop + 15, muzzle.Z)
				local hit = PS:Hitscan(bot.Id, muzzle, LEVEL, reach, ChargerRules.HitRadius(sniper))
				return if hit ~= nil then round(hit.Distance) else nil
			end
			local profile = BotUse.Profile("InkSniper")
			results.InkSniper = {
				Range = sniper.Range,
				FullChargeBeam = reach,
				MinChargeBeam = ChargerRules.Range(sniper, ChargerRules.Params(sniper).MinCharge),
				WallInside = scanAt(reach - 2),
				WallOutside = scanAt(reach + 3),
				Bots = {
					Preferred = round(profile.PreferredRange),
					Trigger = round(sniper.Range * BotConfig.Fight.FireRange),
				},
			}
		end)
		connection:Disconnect()
		if bot ~= nil then
			pcall(function()
				CS:UnregisterBot(bot.Id)
			end)
		end
		S.RespawnService:SetEnabled(respawnsWereEnabled)
		if wall ~= nil then
			(wall :: Part):Destroy()
		end
		floor:Destroy()
		if not ok then
			ServerScriptService:SetAttribute(STATE, "ERROR " .. tostring(err))
			t.fail("range probe: " .. tostring(err))
			return
		end
		ServerScriptService:SetAttribute(STATE, HttpService:JSONEncode(results))
		for _, weaponId in GUNS do
			local entry = results[weaponId]
			t.expect(entry.Direct).never.toBeNil()
			t.expect(entry.Weapon.Accepted).toBe(true)
			-- The live server flight equals the shared integrator's (client prediction, renderer, bots).
			local expected = entry.Shape.FloorHit or entry.Shape.LifetimeEnd
			t.expect(entry.Direct.Distance).toBeCloseTo(expected, 0.6)
		end
		t.expect(results.InkSniper.WallInside).never.toBeNil()
		t.expect(results.InkSniper.WallOutside).toBeNil()
	end)
end
