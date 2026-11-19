--!strict
--[[
	Integration (playtest, Server datamodel) — the wave H arsenal on the LIVE WeaponService /
	ProjectileService / DamageService (Chat 32, Documentation/WAVE_H.md §4.4): a shooter bot (team 1)
	and a target bot (team 2) 10 studs apart on an open floor (Tests/Bombs/Support/Live: RespawnService
	suspended, damage to the bots from anyone else dropped, bots unregistered and paint reset at the end).
	Run through the DevBridge:
		game.ServerScriptService.Server.DevBridge:Invoke("RunTests", { Filter = "Weapons/Integration/ArsenalLive" })
	Checks: three slots and full magazines replicated on the record, 200 HP; zoned damage on the live
	hurtbox (head 60 / body 34 / limb 27 with the zone tag); rounds instead of ink and the automatic reload
	of an emptied magazine paid from the tank; RequestReload's Full / NoInk / partial rules; slot switches
	(0.3 s, no fire during it, a switch cancels a reload, per-slot magazines, bad slots); the Ink
	Pistol's server-side semi-auto; a respawn refills on slot 1. With the Studio player alive: a forged
	"started long ago" reload is anchored to the measured latency, and a shot during it is refused and
	reported (Weapon.Reload) — through Net like a real client (its Reload / Fire Seqs are handed back after).
	Owner: Chat 32.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MatchPhases = require(ReplicatedStorage.Shared.Modes.MatchPhases)
local Net = require(ReplicatedStorage.Shared.Networking.Net)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local BotUse = require(game:GetService("ServerScriptService").Server.Bots.BotUse) -- (audit 2026-11-13, round 4: shared#37) server only
local HitZones = require(ReplicatedStorage.Shared.Weapons.HitZones)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local WeaponSlots = require(ReplicatedStorage.Shared.Weapons.WeaponSlots)
local TestKit = require(script.Parent.Parent.Parent.Parent.DevTools.TestKit)
local Live = require(script.Parent.Parent.Parent.Bombs.Support.Live)

local ATTR = Keys.CombatantAttributes
local AK = WeaponData.Require("InkAK")
local PISTOL = WeaponData.Require("InkPistol")
local AK_MAG = assert(AK.Magazine)
local PISTOL_MAG = assert(PISTOL.Magazine)
local LANE = 10 -- studs between the bots: a fresh round lands within ~0.45 studs of the aim point

return function(t: TestKit.Context)
	local S, why = Live.services()
	if S == nil then
		t.skip("arsenal integration (" .. tostring(why) .. ")", function() end)
		return
	end
	local phase = ReplicatedStorage:GetAttribute(Keys.MatchAttributes.MatchPhase)
	if MatchPhases.ControlsLocked(if type(phase) == "string" then phase else nil) then
		t.skip("arsenal integration (match phase " .. tostring(phase) .. " locks controls)", function() end)
		return
	end
	local arena = Live.findArena(LANE, 12)
	if arena == nil then
		t.skip("arsenal integration (no open floor found on the active map)", function() end)
		return
	end
	local W = S.WeaponService
	local CS = S.CharacterService
	local session = Live.session(S)
	local forward: Vector3 = arena.Direction
	local shooterFeet: Vector3 = arena.Center - forward * (LANE / 2)
	local targetFeet: Vector3 = arena.Center + forward * (LANE / 2)

	local shooter: any = nil
	local target: any = nil
	local damaged: { any } = {}
	local connections: { any } = {}
	local seq = { Fire = 0, Action = 0, Switch = 0, Reload = 0 }

	local function now(): number
		return Workspace:GetServerTimeNow()
	end

	local function attr(name: string): any
		return shooter.Record:GetAttribute(name)
	end

	local function chestOf(combatant: any): Vector3
		return ShotMath.GetChest(ShotMath.GetFeet(CS:GetRootPart(combatant.Id).Position))
	end

	local function aimAt(point: Vector3): Vector3
		local muzzle = W:GetMuzzlePosition(shooter.Id, (point - chestOf(shooter)).Unit)
		return (point - muzzle).Unit
	end

	local function fire(weaponId: string, direction: Vector3, overrides: { [string]: any }?): (boolean, string?)
		seq.Fire += 1
		local payload: { [string]: any } = {
			Seq = seq.Fire,
			WeaponId = weaponId,
			Origin = W:GetMuzzlePosition(shooter.Id, direction),
			Direction = direction.Unit,
			ClientTime = now(),
		}
		if overrides ~= nil then
			for key, value in overrides do
				payload[key] = value
			end
		end
		return W:SubmitFire(shooter.Id, payload)
	end

	local function action(weaponId: string, kind: string): (boolean, string?)
		seq.Action += 1
		return W:SubmitAction(shooter.Id, BotUse.Action(weaponId, seq.Action, kind :: any, now()))
	end

	local function switch(slot: number): (boolean, string?)
		seq.Switch += 1
		return W:SubmitSwitchSlot(shooter.Id, { Seq = seq.Switch, Slot = slot, ClientTime = now() })
	end

	local function reload(slot: number?): (boolean, string?)
		seq.Reload += 1
		return W:SubmitReload(shooter.Id, { Seq = seq.Reload, Slot = slot or W:GetActiveSlot(shooter.Id), ClientTime = now() })
	end

	local function ink(): number
		return CS:GetInk(shooter.Id)
	end

	local function setInk(value: number)
		local current = ink()
		if current > value then
			CS:TryConsumeInk(shooter.Id, current - value)
		elseif current < value then
			CS:AddInk(shooter.Id, value - current)
		end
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

	-- A shot at the floor beside the lane (never at the target).
	local function floorShot(): Vector3
		local side = Vector3.yAxis:Cross(forward).Unit
		return aimAt(shooterFeet + forward * 6 + side * 3)
	end

	local function setup()
		if session.Ready then
			return
		end
		session.Begin()
		table.insert(connections, S.DamageService.Damaged:Connect(function(request: any, result: any)
			table.insert(damaged, { Request = request, Result = result })
		end))
		shooter = session.SpawnBot("ArsenalSpecShooter", 1, shooterFeet, forward)
		target = session.SpawnBot("ArsenalSpecTarget", 2, targetFeet, -forward)
		session.FriendlyFloor(target, targetFeet, 4)
		session.FriendlyFloor(shooter, shooterFeet, 4)
		seq.Fire = W:GetFireSequence(shooter.Id)
		seq.Action = W:GetSequence(shooter.Id, "Action")
		seq.Switch = W:GetSequence(shooter.Id, "Switch")
		seq.Reload = W:GetSequence(shooter.Id, "Reload")
		task.wait(0.5) -- the target's hit history
	end

	t.describe("live arsenal", function()
		t.beforeEach(setup)

		t.it("replicates three slots, the skins and full magazines on the record; 200 HP", function()
			t.expect(attr(ATTR.ActiveSlot)).toBe(1)
			t.expect(attr(ATTR.WeaponPrimary)).toBe("InkAK")
			t.expect(attr(ATTR.WeaponSecondary)).toBe("InkPistol")
			t.expect(attr(ATTR.WeaponUtility)).toBe("InkGrenade")
			for _, name in WeaponSlots.Names do
				t.expect(attr(WeaponSlots.SkinAttribute(name))).toBe(WeaponSlots.DefaultSkin)
			end
			t.expect(attr(ATTR.WeaponId)).toBe("InkAK") -- the legacy field = the primary
			t.expect(attr(ATTR.Ammo)).toBe(AK_MAG.Size)
			t.expect(attr(ATTR.MagSize)).toBe(AK_MAG.Size)
			t.expect(attr(ATTR.Reloading)).toBe(false)
			t.expect(S.DamageService:GetMaxHealth(target.Id)).toBe(PlayerConfig.Health.Max)
			t.expect(target.Record:GetAttribute(ATTR.MaxHP)).toBe(200)
			local arsenal = W:GetArsenal(shooter.Id)
			t.expect(arsenal.Ammo).toEqual({ AK_MAG.Size, PISTOL_MAG.Size, 0 }) -- the grenade has no magazine
		end)

		t.it("zones the damage on the live hurtbox: head 60, body 34, limb 27, with the zone tag", function()
			table.clear(damaged)
			S.DamageService:ResetHealth(target.Id)
			local feet = session.Feet(target) :: Vector3
			local cases = {
				{ Height = 5.2, Zone = "Head" },
				{ Height = 3.5, Zone = "Body" },
				{ Height = 1.5, Zone = "Limb" },
			}
			for index, case in cases do
				W:_SetAmmo(shooter.Id, math.huge)
				task.wait(AK.FireInterval + 0.3) -- the cooldown and a fresh (narrow) cone
				local ok, reason = fire("InkAK", aimAt(feet + Vector3.new(0, case.Height, 0)))
				t.expect(reason).toBeNil()
				t.expect(ok).toBe(true)
				Live.waitFor(function()
					return #hitsOnTarget() >= index
				end, 1)
			end
			local hits = hitsOnTarget()
			t.expect(#hits).toBe(3)
			local total = 0
			for index, case in cases do
				local hit = hits[index]
				t.expect(HitZones.FromTags(hit.Request.Tags)).toBe(case.Zone)
				t.expect(hit.Request.Amount).toBe(HitZones.Apply(AK.Damage, case.Zone, AK))
				total += hit.Result.Applied
			end
			t.expect(total).toBe(60 + 34 + 27)
			t.expect(S.DamageService:GetHealth(target.Id)).toBeCloseTo(200 - total, 1e-6) -- no regen yet (1.3 s)
			S.DamageService:ResetHealth(target.Id)
		end)

		t.it("fires rounds, not ink; the emptying shot reloads by itself from the tank", function()
			W:_SetAmmo(shooter.Id, 1)
			setInk(PlayerConfig.Ink.Max)
			task.wait(AK.FireInterval + 0.05)
			local ok, reason = fire("InkAK", floorShot())
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(W:GetAmmo(shooter.Id)).toBe(0)
			t.expect(ink()).toBeCloseTo(PlayerConfig.Ink.Max, 1e-6) -- the tank pays reloads, not shots
			-- the automatic reload: AutoReloadDelay after the shot, ReloadTime long
			t.expect(W:IsReloading(shooter.Id)).toBe(true)
			t.expect(attr(ATTR.Reloading)).toBe(true)
			local endsAt = attr(ATTR.ReloadEndsAt) :: number
			t.expect(endsAt - now()).toBeCloseTo(WeaponData.Framework.Magazine.AutoReloadDelay + AK_MAG.ReloadTime, 0.15)
			t.expect(select(2, fire("InkAK", floorShot(), { ClientTime = now() }))).toBe("Reloading")
			Live.waitFor(function()
				return not W:IsReloading(shooter.Id)
			end, 3)
			t.expect(W:GetAmmo(shooter.Id)).toBe(AK_MAG.Size)
			t.expect(attr(ATTR.Ammo)).toBe(AK_MAG.Size)
			-- a full tank during the reload (no refill): exactly InkPerRound x 30 drawn at its end
			t.expect(ink()).toBeCloseTo(PlayerConfig.Ink.Max - AK_MAG.Size * AK_MAG.InkPerRound, 1)
		end)

		t.it("reloads on request: Full, NoInk, a partial reload from a low tank, no shots meanwhile", function()
			W:_SetAmmo(shooter.Id, math.huge)
			t.expect(select(2, reload())).toBe("Full")
			W:_SetAmmo(shooter.Id, 0)
			setInk(0)
			t.expect(select(2, reload())).toBe("NoInk")
			-- 12 ink for 30 missing rounds (the kid refill adds a little during the 1.6 s)
			setInk(12)
			local ok, reason = reload()
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(select(2, fire("InkAK", floorShot()))).toBe("Reloading")
			t.expect(select(2, reload())).toBe("Reloading")
			Live.waitFor(function()
				return not W:IsReloading(shooter.Id)
			end, 3)
			local ammo = W:GetAmmo(shooter.Id)
			t.expect(ammo).toBeGreaterThanOrEqual(12)
			t.expect(ammo).toBeLessThan(AK_MAG.Size)
			t.expect(ink()).toBeLessThan(AK_MAG.InkPerRound + 0.5) -- every whole round's ink was used
			setInk(PlayerConfig.Ink.Max)
			W:_SetAmmo(shooter.Id, math.huge)
		end)

		t.it("switches slots: 0.3 s without fire, per-slot magazines, a switch cancels a reload", function()
			W:_SetAmmo(shooter.Id, 7, 1)
			setInk(PlayerConfig.Ink.Max)
			t.expect((reload(1))).toBe(true)
			t.expect(W:IsReloading(shooter.Id)).toBe(true)
			local ok, reason = switch(2)
			t.expect(reason).toBeNil()
			t.expect(ok).toBe(true)
			t.expect(W:IsReloading(shooter.Id)).toBe(false) -- cancelled, nothing paid
			t.expect(attr(ATTR.ActiveSlot)).toBe(2)
			t.expect(attr(ATTR.Ammo)).toBe(PISTOL_MAG.Size)
			t.expect(attr(ATTR.MagSize)).toBe(PISTOL_MAG.Size)
			t.expect(attr(ATTR.WeaponId)).toBe("InkAK") -- the legacy field stays the primary
			local direction = floorShot()
			t.expect((action("InkPistol", "BeginPrimary"))).toBe(true)
			t.expect(select(2, fire("InkPistol", direction))).toBe("Switching")
			t.expect((action("InkPistol", "EndPrimary"))).toBe(true)
			t.expect(select(2, fire("InkAK", direction))).toBe("NotEquipped")
			task.wait(WeaponSlots.SwitchTime + 0.05)
			-- the Ink Pistol: one shot per trigger press, enforced by the server
			t.expect((action("InkPistol", "BeginPrimary"))).toBe(true)
			local shot, why = fire("InkPistol", direction)
			t.expect(why).toBeNil()
			t.expect(shot).toBe(true)
			task.wait(PISTOL.FireInterval + 0.05)
			t.expect(select(2, fire("InkPistol", direction))).toBe("SemiAuto") -- trigger still held
			t.expect((action("InkPistol", "EndPrimary"))).toBe(true)
			t.expect((action("InkPistol", "BeginPrimary"))).toBe(true)
			t.expect((fire("InkPistol", direction))).toBe(true)
			t.expect((action("InkPistol", "EndPrimary"))).toBe(true)
			t.expect(W:GetAmmo(shooter.Id)).toBe(PISTOL_MAG.Size - 2)
			-- back to the AK: its magazine kept its 7 rounds; the utility grenade holds no weapon
			t.expect((switch(1))).toBe(true)
			t.expect(attr(ATTR.Ammo)).toBe(7)
			t.expect((switch(1))).toBe(true) -- the same slot: a no-op
			t.expect((switch(3))).toBe(true)
			t.expect(attr(ATTR.MagSize)).toBe(0)
			t.expect(select(2, fire("InkAK", direction))).toBe("NotEquipped")
			local bad, badReason = switch(4)
			t.expect(bad).toBe(false)
			t.expect(badReason == "Malformed" or badReason == "BadSlot").toBe(true)
			t.expect((switch(1))).toBe(true)
			task.wait(WeaponSlots.SwitchTime + 0.05)
		end)

		t.it("starts every life on slot 1 with full magazines", function()
			t.expect((switch(2))).toBe(true)
			W:_SetAmmo(shooter.Id, 3)
			S.DamageService:Kill(shooter.Id, "System")
			t.expect(CS:GetState(shooter.Id)).toBe(CharacterState.Id.Dead)
			session.Revive(shooter, shooterFeet, forward)
			Live.waitFor(function()
				return attr(ATTR.ActiveSlot) == 1
			end, 1)
			t.expect(attr(ATTR.ActiveSlot)).toBe(1)
			t.expect(attr(ATTR.Ammo)).toBe(AK_MAG.Size)
			t.expect(W:GetArsenal(shooter.Id).Ammo).toEqual({ AK_MAG.Size, PISTOL_MAG.Size, 0 })
		end)

		t.it("anchors a player's forged reload to the measured latency and reports a shot during it", function()
			local player = Players:GetPlayers()[1]
			local combatant = if player ~= nil then CS:GetCombatantByPlayer(player) else nil
			if
				player == nil
				or combatant == nil
				or CS:GetRootPart(combatant.Id) == nil
				or not CharacterState.GetInfo(CS:GetState(combatant.Id)).CanFire
				or W:GetActiveSlot(combatant.Id) ~= 1
				or W:GetLoadout(combatant.Id).WeaponId ~= "InkAK"
			then
				print("[ArsenalLive] no armed Studio player on slot 1 with the InkAK: Net path not exercised")
				return
			end
			local id = combatant.Id
			-- the player's own client keeps counting from these: handed back at the end
			local reloadSeq = W:GetSequence(id, "Reload")
			local fireSeq = W:GetFireSequence(id)
			W:_SetAmmo(id, 5)
			CS:AddInk(id, PlayerConfig.Ink.Max)
			local reported = S.SecurityService:GetViolationCount(player, "Weapon.Reload")
			-- "this reload started 0.9 s ago": the server moves it up to the latency allowance
			Net.Server._Dispatch(player, "RequestReload", { Seq = W:GetSequence(id, "Reload") + 1, Slot = 1, ClientTime = now() - 0.9 })
			t.expect(W:IsReloading(id)).toBe(true)
			local endsAt = combatant.Record:GetAttribute(ATTR.ReloadEndsAt) :: number
			t.expect(endsAt - now()).toBeGreaterThan(AK_MAG.ReloadTime - W:GetTimingAllowance(player) - 0.1)
			-- a shot while it runs: refused and reported (Weapon.Reload, Low)
			local root = CS:GetRootPart(id)
			local direction = (root.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit - Vector3.new(0, 0.3, 0)
			Net.Server._Dispatch(player, "RequestWeaponFire", {
				Seq = W:GetFireSequence(id) + 1,
				WeaponId = "InkAK",
				Origin = W:GetMuzzlePosition(id, direction.Unit),
				Direction = direction.Unit,
				ClientTime = now(),
			})
			t.expect(S.SecurityService:GetViolationCount(player, "Weapon.Reload")).toBe(reported + 1)
			t.expect(W:GetAmmo(id)).toBe(5)
			W:_SetAmmo(id, math.huge) -- back to a full magazine (cancels the reload)
			W:_SetSequence(id, "Reload", reloadSeq)
			W:_SetFireSequence(id, fireSeq)
		end)

		t.it("cleans up", function()
			for _, connection in connections do
				connection:Disconnect()
			end
			table.clear(connections)
			session.Cleanup()
			t.expect(CS:GetCombatant(shooter.Id)).toBeNil()
		end)
	end)
end
