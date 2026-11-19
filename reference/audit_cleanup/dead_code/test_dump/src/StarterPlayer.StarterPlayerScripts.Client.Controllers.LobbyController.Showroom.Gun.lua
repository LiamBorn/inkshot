--!strict
--[[
	Showroom.Gun — the showroom's client-only fire loop for one weapon (weapon showroom, 2026-10-08; PLAN.md §7, S7;
	stream D). Pure state machine on the weapon's real WeaponConfig numbers, so a test shot feels like the match gun:
	  * Shooter (Ink AK): full auto, a cooldown accumulator at FireInterval (at most Framework.MaxShotsPerFrame per
	    frame, no stored shots on release), bloom (Shared/Weapons/Spread, the server's function);
	  * Burst (Ink Burst Rifle): ShooterRules.Burst / BurstCount / SpacingAfter: Shots rounds ShotInterval apart, a
	    started burst finishes after the release, FireInterval after its last round;
	  * Pellets (Ink Shotgun): one shot = ShooterRules.Pellets(definition).Count rounds (drawn by TestFire);
	  * SemiAuto (Ink Pistol): one shot per press; a press during the cooldown waits PlayerConfig FireBuffer seconds;
	  * Charger (Ink Sniper): hold to charge (ChargerRules.ChargeAt over Charger.ChargeTime), the shot leaves on release
	    with max(MinCharge, charge), then FireInterval of bolt;
	  * Blaster (Ink RPG, Blaster.Rocket): full auto at FireInterval (Common/AutoFire's rule);
	  * Magazine { Size, ReloadTime }: a round per shot; empty -> Framework.Magazine.AutoReloadDelay -> a reload of
	    ReloadTime (ReloadStart / ReloadEnd); Reload() any time the magazine is not full; firing with an empty magazine
	    clicks ("Empty", at most every Framework.EmptyClickInterval) and starts the reload. No magazine = endless.
	  * Ready: a fresh gun (an item switch / draw) may not fire for Slots.SwitchTime seconds.
	No ink tank, no damage, no server: Gun.step only returns shots and events; TestFire draws them.

	  Gun.new(definition, seed?) -> Gun
	  Gun.setTrigger(gun, down)         Gun.reload(gun) -> boolean          Gun.cancel(gun)  (charge / held trigger)
	  Gun.step(gun, dt) -> ({ Shot }, { Event })
	  Gun.kind(definition) -> FireKind  Gun.reloadProgress(gun) -> number?   (0..1 while reloading)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local WeaponConfig = require(ReplicatedStorage.Shared.Config.WeaponConfig)
local Spread = require(ReplicatedStorage.Shared.Weapons.Spread)
local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules)
local ShooterRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ShooterRules)

local Gun = {}

export type FireKind = "Auto" | "Burst" | "Semi" | "Pellets" | "Charge" | "Rocket" | "None"

export type Shot = {
	Time: number, -- the gun's clock when it left
	Seed: number, -- spread and pellet draws
	Cone: number, -- spread cone in degrees (Shooters / Blaster; 0 for the Charger)
	Charge: number?, -- Charger only
	Pellets: number, -- rounds in this shot (1, or Pellets.Count)
}

export type Event = {
	Kind: "ReloadStart" | "ReloadEnd" | "Empty" | "ChargeStart" | "ChargeFull" | "ChargeEnd",
	Time: number,
}

export type Gun = {
	Definition: any,
	Kind: FireKind,
	Time: number,
	Cooldown: number,
	LastShot: number?,
	BurstCount: number,
	Spacing: number,
	Bloom: number,
	MagSize: number?, -- nil = no magazine (endless)
	Ammo: number,
	ReloadTime: number,
	Reloading: boolean,
	ReloadLeft: number,
	AutoReloadIn: number?, -- seconds until an emptied magazine starts reloading
	Ready: number, -- seconds before the gun may fire (switch / draw)
	Down: boolean,
	PressAt: number?, -- semi-auto: the pending press
	Charging: boolean,
	HoldTime: number,
	Charge: number,
	FullCued: boolean,
	LastEmpty: number,
	NextSeed: number,
	Queued: { Event }, -- events from calls between steps (Reload), reported by the next step
}

local FRAMEWORK = WeaponConfig.Framework
local MAX_SHOTS_PER_FRAME = FRAMEWORK.MaxShotsPerFrame
local AUTO_RELOAD_DELAY = FRAMEWORK.Magazine.AutoReloadDelay
local EMPTY_CLICK_INTERVAL = FRAMEWORK.EmptyClickInterval
local SWITCH_TIME = FRAMEWORK.Slots.SwitchTime
local FIRE_BUFFER = PlayerConfig.Movement.FireBuffer
local EPSILON = 1e-6 -- timers count down by frame steps: a delay of k frames ends on the k-th, not one frame later

function Gun.kind(definition: any): FireKind
	if type(definition) ~= "table" then
		return "None"
	end
	local archetype = definition.Archetype
	if archetype == "Charger" and definition.Charger ~= nil then
		return "Charge"
	elseif archetype == "Blaster" then
		return "Rocket"
	elseif archetype == "Shooter" then
		if ShooterRules.SemiAuto(definition) then
			return "Semi"
		elseif ShooterRules.Burst(definition) ~= nil then
			return "Burst"
		elseif ShooterRules.Pellets(definition) ~= nil then
			return "Pellets"
		end
		return "Auto"
	elseif definition.Projectile ~= nil then
		return "Auto" -- retired archetypes with rounds (Splatling): a plain stream
	end
	return "None"
end

function Gun.new(definition: any, seed: number?): Gun
	local magazine = if type(definition) == "table" then definition.Magazine else nil
	local size = if type(magazine) == "table" and type(magazine.Size) == "number" then magazine.Size else nil
	return {
		Definition = definition,
		Kind = Gun.kind(definition),
		Time = 0,
		Cooldown = 0,
		LastShot = nil,
		BurstCount = 0,
		Spacing = if type(definition) == "table" and type(definition.FireInterval) == "number" then definition.FireInterval else 0.2,
		Bloom = 0,
		MagSize = size,
		Ammo = size or 0,
		ReloadTime = if type(magazine) == "table" and type(magazine.ReloadTime) == "number" then magazine.ReloadTime else 1.5,
		Reloading = false,
		ReloadLeft = 0,
		AutoReloadIn = nil,
		Ready = SWITCH_TIME,
		Down = false,
		PressAt = nil,
		Charging = false,
		HoldTime = 0,
		Charge = 0,
		FullCued = false,
		LastEmpty = -math.huge,
		NextSeed = seed or 1,
		Queued = {},
	}
end

local function hasRound(gun: Gun): boolean
	return gun.MagSize == nil or gun.Ammo >= 1
end

local function spend(gun: Gun)
	if gun.MagSize ~= nil then
		gun.Ammo = math.max(0, gun.Ammo - 1)
		if gun.Ammo < 1 then
			gun.AutoReloadIn = AUTO_RELOAD_DELAY
		end
	end
end

local function startReload(gun: Gun, events: { Event }): boolean
	if gun.MagSize == nil or gun.Reloading or gun.Ammo >= (gun.MagSize :: number) then
		return false
	end
	gun.Reloading = true
	gun.ReloadLeft = gun.ReloadTime
	gun.AutoReloadIn = nil
	gun.BurstCount = 0
	gun.Spacing = gun.Definition.FireInterval
	if gun.Charging then
		gun.Charging = false
		gun.Charge = 0
		gun.HoldTime = 0
		table.insert(events, { Kind = "ChargeEnd", Time = gun.Time })
	end
	table.insert(events, { Kind = "ReloadStart", Time = gun.Time })
	return true
end

local function emptyClick(gun: Gun, events: { Event })
	if gun.Time - gun.LastEmpty >= EMPTY_CLICK_INTERVAL then
		gun.LastEmpty = gun.Time
		table.insert(events, { Kind = "Empty", Time = gun.Time })
	end
	if gun.AutoReloadIn == nil then
		startReload(gun, events)
	end
end

local function nextSeed(gun: Gun): number
	local seed = gun.NextSeed
	gun.NextSeed = (seed * 1103515245 + 12345) % 2147483648
	return seed
end

-- Bloom a shot leaving at `time` would get (Shooter's rule).
local function bloomAt(gun: Gun, time: number): number
	local last = gun.LastShot
	local spread = gun.Definition.Spread
	if last == nil or spread == nil then
		return 0
	end
	return Spread.BloomBeforeShot(gun.Bloom, time - last, gun.Definition.FireInterval, spread.BloomRecoveryTime)
end

local function coneAt(gun: Gun, time: number): number
	local spread = gun.Definition.Spread
	if spread == nil then
		return 0
	end
	return Spread.ConeDegrees(spread, true, bloomAt(gun, time))
end

local function pellets(gun: Gun): number
	local params = ShooterRules.Pellets(gun.Definition)
	return if params ~= nil then params.Count else 1
end

function Gun.setTrigger(gun: Gun, down: boolean)
	if down and not gun.Down and gun.Kind == "Semi" then
		gun.PressAt = gun.Time
	end
	gun.Down = down
end

-- Starts a reload when the magazine is not full (and none is running). Returns whether one started; its
-- ReloadStart event comes with the next step.
function Gun.reload(gun: Gun): boolean
	return startReload(gun, gun.Queued)
end

-- Drops a held trigger, a pending press and a charge (the view or the item changed).
function Gun.cancel(gun: Gun)
	gun.Down = false
	gun.PressAt = nil
	gun.Charging = false
	gun.Charge = 0
	gun.HoldTime = 0
end

function Gun.reloadProgress(gun: Gun): number?
	if not gun.Reloading then
		return nil
	end
	return math.clamp(1 - gun.ReloadLeft / math.max(gun.ReloadTime, 1e-3), 0, 1)
end

local function stepShooter(gun: Gun, shots: { Shot }, events: { Event })
	local definition = gun.Definition
	local burst = ShooterRules.Burst(definition)
	local finishing = burst ~= nil and gun.BurstCount > 0 and gun.BurstCount < burst.Shots
	local semi = gun.Kind == "Semi"
	local pressValid = gun.PressAt ~= nil and gun.Time - (gun.PressAt :: number) <= FIRE_BUFFER
	if gun.PressAt ~= nil and not pressValid then
		gun.PressAt = nil
	end
	local triggered = if semi then pressValid else gun.Down
	if not (triggered or finishing) then
		if gun.Cooldown < 0 then
			gun.Cooldown = 0
		end
		return
	end
	local now = gun.Time
	local fired = 0
	while gun.Cooldown <= 0 and fired < MAX_SHOTS_PER_FRAME do
		local last = gun.LastShot
		local shotTime = math.max(now + gun.Cooldown, if last ~= nil then last + gun.Spacing else -math.huge)
		if shotTime > now + 1e-9 then
			break
		end
		if not hasRound(gun) then
			emptyClick(gun, events)
			gun.PressAt = nil
			gun.Cooldown += definition.FireInterval
			if gun.BurstCount > 0 then
				gun.BurstCount = 0
				gun.Spacing = definition.FireInterval
			end
			break
		end
		local bloom = bloomAt(gun, shotTime)
		local cone = if definition.Spread ~= nil then Spread.ConeDegrees(definition.Spread, true, bloom) else 0
		if definition.Spread ~= nil then
			gun.Bloom = Spread.BloomAfterShot(bloom, definition.Spread.BloomPerShot)
		end
		gun.BurstCount = ShooterRules.BurstCount(definition, gun.BurstCount, last, shotTime)
		gun.Spacing = ShooterRules.SpacingAfter(definition, gun.BurstCount)
		gun.LastShot = shotTime
		spend(gun)
		table.insert(shots, { Time = shotTime, Seed = nextSeed(gun), Cone = cone, Charge = nil, Pellets = pellets(gun) })
		gun.Cooldown += gun.Spacing
		fired += 1
		if semi then
			gun.PressAt = nil -- the shot used the press
			break
		end
	end
	gun.Cooldown = math.max(gun.Cooldown, -gun.Spacing)
end

local function stepAuto(gun: Gun, shots: { Shot }, events: { Event })
	local definition = gun.Definition
	if not gun.Down then
		if gun.Cooldown < 0 then
			gun.Cooldown = 0
		end
		return
	end
	local fired = 0
	while gun.Cooldown <= 0 and fired < MAX_SHOTS_PER_FRAME do
		if not hasRound(gun) then
			emptyClick(gun, events)
			gun.Cooldown += definition.FireInterval
			break
		end
		spend(gun)
		local shotTime = gun.Time + gun.Cooldown
		table.insert(shots, { Time = shotTime, Seed = nextSeed(gun), Cone = coneAt(gun, shotTime), Charge = nil, Pellets = 1 })
		gun.LastShot = shotTime
		gun.Cooldown += definition.FireInterval
		fired += 1
	end
	gun.Cooldown = math.max(gun.Cooldown, -definition.FireInterval)
end

local function stepCharge(gun: Gun, dt: number, shots: { Shot }, events: { Event })
	local definition = gun.Definition
	local params = ChargerRules.Params(definition)
	if gun.Down and gun.Cooldown <= 0 then
		if not gun.Charging then
			if not hasRound(gun) then
				emptyClick(gun, events)
				return
			end
			gun.Charging = true
			gun.HoldTime = 0
			gun.Charge = 0
			gun.FullCued = false
			table.insert(events, { Kind = "ChargeStart", Time = gun.Time })
		end
		gun.HoldTime += dt
		gun.Charge = math.min(1, ChargerRules.ChargeAt(definition, gun.HoldTime))
		if gun.Charge >= 1 and not gun.FullCued then
			gun.FullCued = true
			table.insert(events, { Kind = "ChargeFull", Time = gun.Time })
		end
		return
	end
	if not gun.Charging then
		return
	end
	-- released: the shot leaves now
	gun.Charging = false
	local charge = math.max(params.MinCharge, gun.Charge)
	gun.Charge = 0
	gun.HoldTime = 0
	table.insert(events, { Kind = "ChargeEnd", Time = gun.Time })
	spend(gun)
	gun.LastShot = gun.Time
	gun.Cooldown = definition.FireInterval
	table.insert(shots, { Time = gun.Time, Seed = nextSeed(gun), Cone = 0, Charge = charge, Pellets = 1 })
end

-- Advances the gun by dt seconds: the shots that left and what happened (reloads, clicks, charge cues).
function Gun.step(gun: Gun, dt: number): ({ Shot }, { Event })
	local shots: { Shot } = {}
	local events: { Event } = gun.Queued
	gun.Queued = {}
	local step = if dt == dt and dt > 0 then math.min(dt, 0.1) else 0
	gun.Time += step
	gun.Cooldown -= step
	if gun.Ready > 0 then
		gun.Ready = math.max(0, gun.Ready - step)
	end
	if gun.Reloading then
		gun.ReloadLeft -= step
		if gun.ReloadLeft <= EPSILON then
			gun.Reloading = false
			gun.ReloadLeft = 0
			gun.Ammo = gun.MagSize or 0
			gun.Cooldown = math.max(gun.Cooldown, 0)
			table.insert(events, { Kind = "ReloadEnd", Time = gun.Time })
		end
	elseif gun.AutoReloadIn ~= nil then
		gun.AutoReloadIn = (gun.AutoReloadIn :: number) - step
		if (gun.AutoReloadIn :: number) <= EPSILON then
			startReload(gun, events)
		end
	end
	if gun.Kind == "None" or gun.Reloading or gun.Ready > 0 then
		if gun.Cooldown < 0 then
			gun.Cooldown = 0
		end
		if gun.Charging and (gun.Reloading or gun.Kind == "None") then
			gun.Charging = false
			gun.Charge = 0
			table.insert(events, { Kind = "ChargeEnd", Time = gun.Time })
		end
		return shots, events
	end
	if gun.Kind == "Charge" then
		stepCharge(gun, step, shots, events)
	elseif gun.Kind == "Rocket" then
		stepAuto(gun, shots, events)
	else
		stepShooter(gun, shots, events)
	end
	return shots, events
end

return table.freeze(Gun)
