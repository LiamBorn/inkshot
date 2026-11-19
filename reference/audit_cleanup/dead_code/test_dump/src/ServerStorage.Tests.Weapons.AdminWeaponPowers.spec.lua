--!strict
--[[
	Weapons/AdminWeaponPowers (2026-10-14, admin dashboard N1 / N2 / N11, D11 A;
	reference/admin_dashboard/build/agents/weapons/CHANGES.md): the admin weapon powers, each also proven a no-op
	without its power.
	* client: WeaponController.AdminTuning (AdminInfInk / AdminFireRate attributes, the fire-rate definition copy, the
	  AdminBlast codec and watcher) and ArsenalPredictor's infinite mode (SpendRound / NoteShot / KeepFull).
	* server (Edit mode only, the OriginLead pattern: fresh module copies with CharacterService / ProjectileService /
	  TeamService / PaintService / SecurityService / DamageService / Net.Server calls stood in for fake combatants and put
	  back afterwards; a non-Archivable floor 4000 studs up for the blast's ground splat):
	  - FireRate: an InkAK shot 0.06 s after the last (interval 0.1) is refused (FireRate) without the power and
	    accepted at 2x; a lowered rate keeps the old one for FIRE_RATE_EASE (1 s) and then applies.
	  - InfInk: magazine shots keep the magazine full, no automatic reload starts, an empty magazine fires; without it
	    rounds are spent and the emptying shot starts the reload.
	  - Explosive / AdminBlast: the RPG's blast (lerp(90, 25, d / 10), feet + 2.8, tag Splash, the shooter's weapon id) on
	    a hostile victim in range only, the r 11 burst splat below, the record attribute AdminBlast = "seq|x|y|z"; a
	    landed round blasts once per shot (8 shotgun pellets -> one blast); a charger hitscan blasts at its hit point;
	    no blast for the Ink RPG itself or without the power.
	Skipped in a running game: the live services are never patched.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local ShotMath = require(ReplicatedStorage.Shared.Weapons.ShotMath)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local TestKit = require(script.Parent.Parent.Parent.DevTools.TestKit)

local Services = ServerScriptService.Server.Services
local Powers = (require :: any)(Services.AdminService.Powers)
local WeaponControllerModule = StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponController
local AdminTuning = (require :: any)(WeaponControllerModule.AdminTuning)
local ArsenalPredictor = (require :: any)(WeaponControllerModule.ArsenalPredictor)

local STATE = CharacterState.Id
local AK = WeaponData.Require("InkAK")
local AK_MAG = assert(AK.Magazine)
local RPG: any = WeaponData.Require("InkRPG")
local BLAST = RPG.Blaster
local ALTITUDE = 4000
local FIRST_ID = 987700 -- above 65535: shots take ShotBatcher's immediate path (see Weapons/OriginLead)
local FORWARD = Vector3.new(0, 0, -1)

local function fakePlayer(attributes: { [string]: any }): any
	return {
		GetAttribute = function(_self: any, name: string): any
			return attributes[name]
		end,
	}
end

local function find(list: { string }, text: string): boolean
	for _, item in list do
		if item == text then
			return true
		end
	end
	return false
end

return function(t: TestKit.Context)
	------------------------------------------------------------------------------------------------
	-- Client: AdminTuning
	------------------------------------------------------------------------------------------------
	t.describe("client AdminTuning", function()
		t.it("reads AdminInfInk: the tank reads full only with it", function()
			local plain = fakePlayer({})
			local flagged = fakePlayer({ AdminInfInk = true })
			t.expect(AdminTuning.infiniteInk(plain)).toBe(false)
			t.expect(AdminTuning.infiniteInk(flagged)).toBe(true)
			t.expect(AdminTuning.ink(30, plain)).toBe(30)
			t.expect(AdminTuning.ink(30, flagged)).toBe(PlayerConfig.Ink.Max)
		end)

		t.it("reads AdminFireRate clamped to 1..3 (nil = 1) and keys only a real rate", function()
			t.expect(AdminTuning.fireRate(fakePlayer({}))).toBe(1)
			t.expect(AdminTuning.fireRate(fakePlayer({ AdminFireRate = 2 }))).toBe(2)
			t.expect(AdminTuning.fireRate(fakePlayer({ AdminFireRate = 9 }))).toBe(3)
			t.expect(AdminTuning.fireRate(fakePlayer({ AdminFireRate = 0.5 }))).toBe(1)
			t.expect(AdminTuning.fireRate(fakePlayer({ AdminFireRate = 0 / 0 }))).toBe(1)
			t.expect(AdminTuning.key(1)).toBe("")
			t.expect(AdminTuning.key(2)).never.toBe("")
			t.expect(AdminTuning.key(2)).never.toBe(AdminTuning.key(2.5))
		end)

		t.it("divides a shooter's FireInterval (a copy) and leaves 1x alone", function()
			t.expect(AdminTuning.applyFireRate(AK, 1)).toBe(AK)
			local fast = AdminTuning.applyFireRate(AK, 2)
			t.expect(fast).never.toBe(AK)
			t.expect(fast.FireInterval).toBeCloseTo(AK.FireInterval / 2, 1e-9)
			t.expect(fast.Id).toBe(AK.Id)
			t.expect(fast.Magazine).toBe(AK.Magazine)
			t.expect(AK.FireInterval).toBeCloseTo(0.1, 1e-9) -- the shared definition is untouched
		end)

		t.it("a burst weapon gets a faster ShotInterval only; chargers and rollers keep their numbers", function()
			local burst: any = WeaponData.Get("InkBurstRifle")
			if burst ~= nil and burst.Burst ~= nil then
				local fast = AdminTuning.applyFireRate(burst, 2)
				t.expect(fast.Burst.ShotInterval).toBeCloseTo(burst.Burst.ShotInterval / 2, 1e-9)
				t.expect(fast.FireInterval).toBe(burst.FireInterval)
				t.expect(fast.Burst.Shots).toBe(burst.Burst.Shots)
			end
			local sniper = WeaponData.Require("InkSniper")
			local roller = WeaponData.Require("SwellRoller")
			t.expect(AdminTuning.applyFireRate(sniper, 3)).toBe(sniper)
			t.expect(AdminTuning.applyFireRate(roller, 3)).toBe(roller)
		end)

		t.it("decodes AdminBlast \"seq|x|y|z\" and rejects anything else", function()
			local seq, position = AdminTuning.decodeBlast("12|1.50|-2.00|3.25")
			t.expect(seq).toBe(12)
			t.expect(position).toEqual(Vector3.new(1.5, -2, 3.25))
			t.expect((AdminTuning.decodeBlast("12|1|2"))).toBeNil()
			t.expect((AdminTuning.decodeBlast("x|1|2|3"))).toBeNil()
			t.expect((AdminTuning.decodeBlast(nil))).toBeNil()
			t.expect(AdminTuning.BlastFxRadius).toBe(BLAST.ExplosionFxRadius)
		end)

		t.it("watchBlasts calls back for every record's new AdminBlast until disconnected", function()
			local folder = Instance.new("Folder")
			local first = Instance.new("Folder")
			first.Parent = folder
			local seen: { Vector3 } = {}
			local stop = AdminTuning.watchBlasts(function(_record: Instance, position: Vector3)
				table.insert(seen, position)
			end, folder)
			first:SetAttribute("AdminBlast", "1|1.00|2.00|3.00")
			local second = Instance.new("Folder")
			second.Parent = folder -- a record that arrives later
			task.wait()
			second:SetAttribute("AdminBlast", "2|4.00|5.00|6.00")
			first:SetAttribute("Ink", 50) -- other attributes are ignored
			task.wait()
			t.expect(#seen).toBe(2)
			t.expect(seen[1]).toEqual(Vector3.new(1, 2, 3))
			t.expect(seen[2]).toEqual(Vector3.new(4, 5, 6))
			stop()
			first:SetAttribute("AdminBlast", "3|7.00|8.00|9.00")
			task.wait()
			t.expect(#seen).toBe(2)
			folder:Destroy()
		end)

		-- (2026-10-14, review #12) bots respawn as new records: a record that leaves the folder is no longer watched
		t.it("watchBlasts drops a record when it leaves the folder and watches it once when it comes back", function()
			local folder = Instance.new("Folder")
			local record = Instance.new("Folder")
			record.Parent = folder
			local seen = 0
			local stop = AdminTuning.watchBlasts(function()
				seen += 1
			end, folder)
			record.Parent = nil
			task.wait()
			record:SetAttribute("AdminBlast", "1|1.00|2.00|3.00")
			task.wait()
			t.expect(seen).toBe(0)
			record.Parent = folder
			task.wait()
			record:SetAttribute("AdminBlast", "2|1.00|2.00|3.00")
			task.wait()
			t.expect(seen).toBe(1)
			stop()
			record:SetAttribute("AdminBlast", "3|1.00|2.00|3.00")
			task.wait()
			t.expect(seen).toBe(1)
			folder:Destroy()
			record:Destroy()
		end)
	end)

	------------------------------------------------------------------------------------------------
	-- Client: ArsenalPredictor infinite mode
	------------------------------------------------------------------------------------------------
	t.describe("client ArsenalPredictor", function()
		local function predictor(infinite: { Value: boolean }?): any
			local p = ArsenalPredictor.new(function(): number
				return 10
			end)
			p:SyncSlots({ Primary = "InkAK", Secondary = "InkPistol", Utility = "InkGrenade" }, 1)
			if infinite ~= nil then
				p:SetInfinite(function(): boolean
					return infinite.Value
				end)
			end
			return p
		end

		local function ammo(p: any): number
			local slot = p:Get().Slots[p:Get().Active]
			return slot.Ammo
		end

		t.it("without the power rounds are spent and an emptied magazine schedules its reload", function()
			local p = predictor(nil)
			t.expect(p:IsInfinite()).toBe(false)
			t.expect(p:SpendRound()).toBe(true)
			t.expect(ammo(p)).toBe(AK_MAG.Size - 1)
			p:Get().Slots[1].Ammo = 1
			t.expect(p:SpendRound()).toBe(true)
			t.expect(p:NoteShot(5)).never.toBeNil()
			t.expect(p:SpendRound()).toBe(false)
			t.expect(p:KeepFull()).toBe(false)
			t.expect(ammo(p)).toBe(0)
		end)

		t.it("with AdminInfInk no round is taken, no reload is scheduled and KeepFull reloads at once", function()
			local power = { Value = true }
			local p = predictor(power)
			t.expect(p:IsInfinite()).toBe(true)
			t.expect(p:SpendRound()).toBe(true)
			t.expect(ammo(p)).toBe(AK_MAG.Size)
			p:Get().Slots[1].Ammo = 0
			t.expect(p:NoteShot(5)).toBeNil()
			p:Get().Reload = { Slot = 1, Start = 4, End = 6, Auto = true }
			t.expect(p:KeepFull()).toBe(true)
			t.expect(ammo(p)).toBe(AK_MAG.Size)
			t.expect(p:Get().Reload).toBeNil()
			t.expect(p:KeepFull()).toBe(false) -- nothing left to do
			power.Value = false
			t.expect(p:SpendRound()).toBe(true)
			t.expect(ammo(p)).toBe(AK_MAG.Size - 1)
		end)
	end)

	------------------------------------------------------------------------------------------------
	-- Server: WeaponService (Edit mode, stood-in services)
	------------------------------------------------------------------------------------------------
	if RunService:IsRunning() then
		t.skip("admin powers on WeaponService (Edit mode only: the live services are never patched)", function() end)
		return
	end

	local modules: { [string]: any } = {
		CharacterService = (require :: any)(Services.CharacterService),
		ProjectileService = (require :: any)(Services.ProjectileService),
		SecurityService = (require :: any)(Services.SecurityService),
		DamageService = (require :: any)(Services.DamageService),
		TeamService = (require :: any)(Services.TeamService),
		PaintService = (require :: any)(Services.PaintService),
		NetServer = ((require :: any)(ReplicatedStorage.Shared.Networking.Net)).Server,
	}
	local WeaponService = (require :: any)(Services.WeaponService)
	local STAND_INS: { [string]: { string } } = {
		CharacterService = {
			"GetCombatant",
			"GetCombatants",
			"GetState",
			"GetInk",
			"GetRootPart",
			"GetPosition",
			"MarkInkUse",
			"TryConsumeInk",
		},
		ProjectileService = {
			"GetChestDistance",
			"FindChest",
			"GetObservedVelocity",
			"IsLineBlocked",
			"Spawn",
			"Hitscan",
			"GetHistorySample",
			"ApplyDamage",
		},
		SecurityService = { "ReportViolation" },
		DamageService = { "IsAlive" },
		TeamService = { "CanDamage" },
		PaintService = { "Paint" },
		NetServer = { "Fire", "FireList" },
	}

	local saved: { [string]: { [string]: any } } = {}
	local nextId = FIRST_ID + math.random(0, 50) * 10
	local shooterId = 0
	local victimId = 0
	local shooter: any = nil
	local victim: any = nil
	local root: Part? = nil
	local floor: Part? = nil
	local victimFeet = Vector3.zero
	local spawned: { any } = {}
	local damage: { any } = {}
	local paints: { any } = {}
	local reports: { string } = {}
	local hitscanResult: any = nil
	local seq = { Action = 0 }

	local function now(): number
		return Workspace:GetServerTimeNow()
	end

	local function feet(): Vector3
		return Vector3.new(0, ALTITUDE, 0)
	end

	t.beforeEach(function()
		nextId += 2
		shooterId = nextId
		victimId = nextId + 1
		table.clear(spawned)
		table.clear(damage)
		table.clear(paints)
		table.clear(reports)
		hitscanResult = nil
		seq.Action = 0
		local shooterRecord = Instance.new("Folder")
		shooterRecord.Name = "AdminWeaponPowersShooter"
		local victimRecord = Instance.new("Folder")
		victimRecord.Name = "AdminWeaponPowersVictim"
		shooter = { Id = shooterId, Kind = "Bot", Name = "AWPShooter", Player = nil, Record = shooterRecord, PaintOwnerId = 1, TeamId = 1 }
		victim = { Id = victimId, Kind = "Bot", Name = "AWPVictim", Player = nil, Record = victimRecord, PaintOwnerId = 2, TeamId = 2 }
		local part = Instance.new("Part")
		part.Name = "AdminWeaponPowersRoot"
		part.Position = feet() + (Vector3.zero - ShotMath.GetFeet(Vector3.zero)) -- the root above these feet
		root = part
		local ground = Instance.new("Part")
		ground.Name = "AdminWeaponPowersFloor"
		ground.Archivable = false
		ground.Anchored = true
		ground.CanCollide = true
		ground.Size = Vector3.new(80, 1, 80)
		ground.CFrame = CFrame.new(0, ALTITUDE - 0.5, -20)
		ground.Parent = Workspace
		floor = ground
		victimFeet = feet() + FORWARD * 20 + Vector3.new(3, 0, 0)
		for service, names in STAND_INS do
			local copy: { [string]: any } = {}
			for _, name in names do
				copy[name] = rawget(modules[service], name)
			end
			saved[service] = copy
		end
		local CS = modules.CharacterService
		CS.GetCombatant = function(_self: any, which: number): any
			return if which == shooterId then shooter elseif which == victimId then victim else nil
		end
		CS.GetCombatants = function(_self: any): { any }
			return { shooter, victim }
		end
		CS.GetState = function(_self: any, _which: number): number
			return STATE.KidGround
		end
		CS.GetInk = function(_self: any, _which: number): number
			return 100
		end
		CS.GetRootPart = function(_self: any, which: number): any
			return if which == shooterId then root else nil
		end
		CS.GetPosition = function(_self: any, which: number): Vector3?
			return if which == shooterId and root ~= nil then root.Position else nil
		end
		CS.MarkInkUse = function(_self: any, _which: number) end
		CS.TryConsumeInk = function(_self: any, _which: number, _amount: number): boolean
			return true
		end
		local PS = modules.ProjectileService
		PS.GetChestDistance = function(): number?
			return nil
		end
		PS.FindChest = function(): (number?, Vector3?)
			return nil, nil
		end
		PS.GetObservedVelocity = function(): Vector3?
			return nil
		end
		PS.IsLineBlocked = function(): boolean
			return false
		end
		PS.Spawn = function(_self: any, spec: any): number
			table.insert(spawned, spec)
			return #spawned
		end
		PS.Hitscan = function(_self: any, _owner: number, _origin: Vector3, _direction: Vector3, _range: number, _radius: number, _delay: number?): any
			return hitscanResult
		end
		PS.GetHistorySample = function(_self: any, which: number, _time: number): any
			return if which == victimId then { Feet = victimFeet, Height = 5.8, Alive = true } else nil
		end
		PS.ApplyDamage = function(_self: any, request: any): any
			table.insert(damage, request)
			return { Applied = request.Amount, Blocked = false, Killed = false, VictimHealth = 200 - request.Amount }
		end
		modules.SecurityService.ReportViolation = function(_self: any, _player: any, category: string)
			table.insert(reports, category)
		end
		modules.DamageService.IsAlive = function(): boolean
			return true
		end
		modules.TeamService.CanDamage = function(_self: any, attacker: number, target: number): boolean
			return attacker == shooterId and target == victimId
		end
		modules.PaintService.Paint = function(_self: any, source: any, spec: any): any
			table.insert(paints, { Source = source, Spec = spec })
			return { Record = nil, CellsChanged = 0, CellsClaimed = 1, ScoreableCellsClaimed = 0, CellsTakenFrom = {} }
		end
		modules.NetServer.Fire = function(): boolean
			return true
		end
		modules.NetServer.FireList = function(): boolean
			return true
		end
	end)

	t.afterEach(function()
		for service, copy in saved do
			for _, name in STAND_INS[service] do
				modules[service][name] = copy[name]
			end
		end
		table.clear(saved)
		Powers.ForgetCombatant(shooterId)
		Powers.ForgetCombatant(victimId)
		for _, instance in { root, floor, shooter and shooter.Record, victim and victim.Record } do
			if instance ~= nil then
				(instance :: Instance):Destroy()
			end
		end
		root = nil
		floor = nil
	end)

	local function equip(weaponId: string)
		assert(WeaponService:Equip(shooterId, { WeaponId = weaponId, SubWeaponId = "", SpecialId = "" }), "could not equip " .. weaponId)
	end

	local function fire(weaponId: string, clientTime: number, extra: { [string]: any }?): (boolean, string?)
		local payload: { [string]: any } = {
			Seq = WeaponService:GetFireSequence(shooterId) + 1,
			WeaponId = weaponId,
			Origin = WeaponService:GetMuzzlePosition(shooterId, FORWARD),
			Direction = FORWARD,
			ClientTime = clientTime,
		}
		for key, value in extra or {} do
			payload[key] = value
		end
		return WeaponService:SubmitFire(shooterId, payload)
	end

	local function action(weaponId: string, kind: string, clientTime: number): (boolean, string?)
		seq.Action += 1
		return WeaponService:SubmitAction(shooterId, { Seq = seq.Action, WeaponId = weaponId, Action = kind, ClientTime = clientTime })
	end

	local function blastAttribute(): (number?, Vector3?)
		return AdminTuning.decodeBlast(shooter.Record:GetAttribute("AdminBlast"))
	end

	t.describe("server FireRate", function()
		t.it("without the power a shot 0.06 s after the last is refused (FireRate)", function()
			equip("InkAK")
			local start = now() - 0.2
			t.expect((fire("InkAK", start))).toBe(true)
			local ok, why = fire("InkAK", start + 0.06)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("FireRate")
		end)

		t.it("at 2x the same spacing is accepted", function()
			equip("InkAK")
			Powers.SetForCombatant(shooterId, "FireRate", 2)
			local start = now() - 0.3
			t.expect((fire("InkAK", start))).toBe(true)
			t.expect((fire("InkAK", start + 0.06))).toBe(true)
			t.expect((fire("InkAK", start + 0.12))).toBe(true)
			local ok, why = fire("InkAK", start + 0.15) -- 0.03 s: still faster than 0.05
			t.expect(ok).toBe(false)
			t.expect(why).toBe("FireRate")
		end)

		t.it("a lowered rate holds the old one for a second, then applies", function()
			equip("InkAK")
			Powers.SetForCombatant(shooterId, "FireRate", 2)
			local start = now() - 0.2
			t.expect((fire("InkAK", start))).toBe(true)
			Powers.SetForCombatant(shooterId, "FireRate", false)
			t.expect(Powers.Scale(shooterId, "FireRate")).toBe(1)
			t.expect((fire("InkAK", start + 0.06))).toBe(true) -- eased: the client may not know yet
			task.wait(1.1)
			local later = now() - 0.1
			t.expect((fire("InkAK", later))).toBe(true)
			local ok, why = fire("InkAK", later + 0.06)
			t.expect(ok).toBe(false)
			t.expect(why).toBe("FireRate")
		end)
	end)

	t.describe("server InfInk", function()
		t.it("without the power rounds are spent and the emptying shot starts the reload", function()
			equip("InkAK")
			local start = now() - 0.3
			t.expect((fire("InkAK", start))).toBe(true)
			t.expect((WeaponService:GetAmmo(shooterId))).toBe(AK_MAG.Size - 1)
			WeaponService:_SetAmmo(shooterId, 1)
			t.expect((fire("InkAK", start + 0.12))).toBe(true)
			t.expect((WeaponService:GetAmmo(shooterId))).toBe(0)
			t.expect(WeaponService:IsReloading(shooterId)).toBe(true)
		end)

		t.it("with the power the magazine stays full, no reload starts and an empty one fires", function()
			equip("InkAK")
			Powers.SetForCombatant(shooterId, "InfInk", true)
			local start = now() - 0.3
			t.expect((fire("InkAK", start))).toBe(true)
			t.expect((fire("InkAK", start + 0.1))).toBe(true)
			t.expect((WeaponService:GetAmmo(shooterId))).toBe(AK_MAG.Size)
			t.expect(shooter.Record:GetAttribute("Ammo")).toBe(AK_MAG.Size)
			WeaponService:_SetAmmo(shooterId, 0)
			t.expect((fire("InkAK", start + 0.2))).toBe(true) -- refilled before the arsenal check (was NoAmmo)
			t.expect((WeaponService:GetAmmo(shooterId))).toBe(AK_MAG.Size)
			t.expect(WeaponService:IsReloading(shooterId)).toBe(false)
		end)
	end)

	t.describe("server Explosive / AdminBlast", function()
		t.it("AdminBlast: the RPG's splash on a hostile victim in range, the r 11 burst splat and the fireball attribute", function()
			local centre = feet() + FORWARD * 20
			local hit = WeaponService:AdminBlast(shooterId, centre, { WeaponId = "InkAK" })
			t.expect(#damage).toBe(1)
			local request = damage[1]
			local distance = ((victimFeet + Vector3.new(0, BLAST.SplashCentreOffset, 0)) - centre).Magnitude
			local expected = BLAST.SplashDamageNear + (BLAST.SplashDamageFar - BLAST.SplashDamageNear) * (distance / BLAST.SplashRadius)
			t.expect(request.VictimId).toBe(victimId)
			t.expect(request.AttackerId).toBe(shooterId)
			t.expect(request.SourceKind).toBe("Weapon")
			t.expect(request.WeaponId).toBe("InkAK")
			t.expect(request.Tags).toEqual({ "Splash" })
			t.expect(request.Amount).toBeCloseTo(expected, 1e-6)
			t.expect(hit[victimId]).toBeCloseTo(expected, 1e-6)
			t.expect(#paints).toBe(1)
			t.expect(paints[1].Spec.Radius).toBe(BLAST.BurstPaintRadius)
			t.expect(paints[1].Source.CombatantId).toBe(shooterId)
			t.expect(paints[1].Source.OwnerId).toBe(1)
			local seqNumber, position = blastAttribute()
			t.expect(seqNumber).never.toBeNil()
			t.expect(((position :: Vector3) - centre).Magnitude).toBeLessThan(0.01)
		end)

		t.it("AdminBlast: out of range or not hostile, no damage; an unknown owner does nothing", function()
			victimFeet = feet() + FORWARD * 60
			WeaponService:AdminBlast(shooterId, feet() + FORWARD * 20)
			t.expect(#damage).toBe(0)
			t.expect(next(WeaponService:AdminBlast(FIRST_ID - 5, feet()))).toBeNil()
			t.expect(function()
				WeaponService:AdminBlast(shooterId, Vector3.new(0 / 0, 0, 0))
			end).toThrow("centre must be a finite Vector3")
		end)

		t.it("without the power a landed round does not blast", function()
			equip("InkAK")
			t.expect((fire("InkAK", now() - 0.1))).toBe(true)
			t.expect(#spawned).toBe(1)
			t.expect(spawned[1].OnHitWorld).toBeNil()
			t.expect(spawned[1].OnHitCombatant).toBeNil()
			t.expect(shooter.Record:GetAttribute("AdminBlast")).toBeNil()
		end)

		t.it("with the power a round landing on the world blasts there, with the shooter's weapon", function()
			equip("InkAK")
			Powers.SetForCombatant(shooterId, "Explosive", true)
			t.expect((fire("InkAK", now() - 0.1))).toBe(true)
			local spec = spawned[1]
			t.expect(type(spec.OnHitWorld)).toBe("function")
			local at = feet() + FORWARD * 20
			local keep = spec.OnHitWorld({ Sim = { SimTime = now(), ViewDelay = 0 } }, { Position = at, Normal = Vector3.yAxis })
			t.expect(keep).toBeNil()
			t.expect(#damage).toBe(1)
			t.expect(damage[1].WeaponId).toBe("InkAK")
			local _, position = blastAttribute()
			t.expect(((position :: Vector3) - at).Magnitude).toBeLessThan(0.01)
		end)

		t.it("8 shotgun pellets landing blast once", function()
			equip("InkShotgun")
			Powers.SetForCombatant(shooterId, "Explosive", true)
			t.expect((fire("InkShotgun", now() - 0.1))).toBe(true)
			t.expect(#spawned).toBe(8)
			local at = feet() + FORWARD * 20
			for index, spec in spawned do
				if index % 2 == 0 then
					spec.OnHitWorld({}, { Position = at, Normal = Vector3.yAxis })
				else
					spec.OnHitCombatant({}, victimId, victimFeet + Vector3.new(0, 2, 0))
				end
			end
			t.expect(#damage).toBe(1) -- one blast for the whole shot
			t.expect(#paints).toBe(1) -- one burst splat
			t.expect((blastAttribute())).never.toBeNil()
		end)

		t.it("a charger hitscan blasts at its hit point", function()
			equip("InkSniper")
			Powers.SetForCombatant(shooterId, "Explosive", true)
			local at = feet() + FORWARD * 20
			hitscanResult = { Position = at, Normal = Vector3.yAxis, Distance = 20 }
			t.expect((action("InkSniper", "BeginPrimary", now() - 0.8))).toBe(true)
			local ok, why = fire("InkSniper", now(), { Charge = 1 })
			t.expect(ok).toBe(true)
			t.expect(why).toBeNil()
			local blasts = 0
			for _, request in damage do
				if find(request.Tags or {}, "Splash") then
					blasts += 1
					t.expect(request.WeaponId).toBe("InkSniper")
				end
			end
			t.expect(blasts).toBe(1)
			local _, position = blastAttribute()
			t.expect(((position :: Vector3) - at).Magnitude).toBeLessThan(0.01)
		end)

		t.it("a charger hitscan without the power does not blast", function()
			equip("InkSniper")
			hitscanResult = { Position = feet() + FORWARD * 20, Normal = Vector3.yAxis, Distance = 20 }
			t.expect((action("InkSniper", "BeginPrimary", now() - 0.8))).toBe(true)
			t.expect((fire("InkSniper", now(), { Charge = 1 }))).toBe(true)
			t.expect(#damage).toBe(0)
			t.expect(shooter.Record:GetAttribute("AdminBlast")).toBeNil()
		end)

		t.it("the Ink RPG keeps its own blast (no admin blast on top)", function()
			equip("InkRPG")
			Powers.SetForCombatant(shooterId, "Explosive", true)
			t.expect((fire("InkRPG", now() - 0.1))).toBe(true)
			t.expect(#spawned).toBe(1)
			spawned[1].OnHitWorld({ Spec = spawned[1], PaintOwnerId = 1, Sim = { SimTime = now(), ViewDelay = 0 } }, {
				Position = feet() + FORWARD * 20,
				Normal = Vector3.yAxis,
			})
			t.expect(#damage).toBe(1) -- the RPG's own splash
			t.expect(shooter.Record:GetAttribute("AdminBlast")).toBeNil()
		end)
	end)
end
