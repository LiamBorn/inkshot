--!strict
--[[
	BotUse — how a bot (BotService, Chat 17) drives each archetype through the SAME WeaponService entry
	points players use: SubmitAction (Begin/EndPrimary), SubmitFire, SubmitDodgeRoll. Bots have no
	latency: ClientTime = workspace:GetServerTimeNow() and Origin = WeaponService:GetMuzzlePosition(id,
	direction). Preferred distances follow INKWAVE's bots (bots.js:139, 182-188, 310-315): chargers
	0.8 x range, rollers hug (2 studs), everything else 0.7 x range — of the pre-Chat 42 ranges (see
	BotUse.PreferredShare); dualies roll when hit or an enemy is within 22 studs.

		BotUse.Profile(weaponId): Profile
		BotUse.Fire(weaponId, seq, origin, direction, now, charge?, variant?): WeaponFireRequest
		BotUse.Action(weaponId, seq, action, now): WeaponActionRequest
		BotUse.Dodge(seq, direction, now): DodgeRollRequest
		BotUse.ChargerHold(weaponId, distance): number     -- seconds to hold so the beam reaches `distance`
		BotUse.SlosherAim(weaponId, origin, target): (direction, charge)   -- the lob that lands on `target`
		BotUse.FlickOrigin(weaponId, feet, direction): Vector3             -- a roller flick's Origin

	Sequences per archetype (each Submit* keeps its own Seq stream):
	  Shooter / Dualies / Blaster: SubmitFire no faster than FireInterval (Dualies: Action BeginPrimary
	    first so dodge rolls are allowed; Variant "L"/"R" optional; SubmitDodgeRoll({ Seq, Direction =
	    unit horizontal, ClientTime }) while firing -> 0.5 s turret lock at 0.07 s spacing).
	  Roller: Action BeginPrimary, then after FlickWindup SubmitFire({ Variant = "Flick" (grounded) or
	    "FlickVertical", Origin = FlickOrigin }); keep the trigger held to roll (the server rolls while it
	    is held and the bot moves), Action EndPrimary to stop.
	  Charger: Action BeginPrimary, wait ChargerHold(distance), SubmitFire({ Charge = c }) then Action
	    EndPrimary (a held trigger starts the next charge 0.28 s after the shot).
	  Slosher: SubmitFire({ Direction, Charge } from SlosherAim) every FireInterval.
	  Splatling: Action BeginPrimary, hold up to 0.85 s, Action EndPrimary, then SubmitFire({ Charge = c })
	    every FireInterval (the first one FirstShotDelay after the release) for MaxShots(c) shots.
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage.Shared.Types.Combat)
local Net = require(ReplicatedStorage.Shared.Types.Net)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)
local ChargerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.ChargerRules) -- (audit 2026-11-13, round 4: shared#37) server only
local RollerRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.RollerRules) -- (audit 2026-11-13, round 4: shared#37) server only
local SlosherRules = require(ReplicatedStorage.Shared.Weapons.Archetypes.Common.SlosherRules) -- (audit 2026-11-13, round 4: shared#37) server only

export type Style = string -- "Auto" | "Flick" | "Charge" | "Lob" | "Spin"

export type Profile = {
	WeaponId: string,
	Archetype: string,
	Style: string, -- Style
	PreferredRange: number, -- studs
	MaxRange: number, -- studs the weapon reaches
	FireInterval: number,
	StreamsActions: boolean, -- send Begin/EndPrimary around firing
	CanDodge: boolean,
	DodgeWhenCloserThan: number?, -- studs
}

local STYLES: { [string]: Style } = {
	Shooter = "Auto",
	Dualies = "Auto",
	Blaster = "Auto",
	Roller = "Flick",
	Charger = "Charge",
	Slosher = "Lob",
	Splatling = "Spin",
}

local BotUse = {}

--[[
	Preferred fight distance as a share of the weapon's Range. Chat 42: the wave H ranges grew x1.28 (the user's
	"bullets should travel further"); the bots keep their INKWAVE fight distances (0.7 / 0.8 of the old ranges =
	0.55 / 0.63 of the new ones: AK 35, Burst Rifle 42, Shotgun 20, Sniper 87 studs) so their aim model keeps
	the accuracy it was tuned for — they only start firing further out (BotConfig.Fight.FireRange x Range).
]]
BotUse.PreferredShare = table.freeze({ Default = 0.55, Charger = 0.63 })

function BotUse.Profile(weaponId: string): Profile
	local definition = WeaponData.Require(weaponId)
	local archetype = definition.Archetype
	local preferred = definition.Range * BotUse.PreferredShare.Default
	if archetype == "Charger" then
		preferred = definition.Range * BotUse.PreferredShare.Charger
	elseif archetype == "Roller" then
		preferred = 2
	end
	local profile: Profile = {
		WeaponId = weaponId,
		Archetype = archetype,
		Style = STYLES[archetype] or "Auto",
		PreferredRange = preferred,
		MaxRange = definition.Range,
		FireInterval = definition.FireInterval,
		StreamsActions = archetype ~= "Shooter" and archetype ~= "Blaster" and archetype ~= "Slosher",
		CanDodge = archetype == "Dualies",
		DodgeWhenCloserThan = if archetype == "Dualies" then 22 else nil,
	}
	return profile
end

function BotUse.Fire(
	weaponId: string,
	seq: number,
	origin: Vector3,
	direction: Vector3,
	now: number,
	charge: number?,
	variant: string?
): Combat.WeaponFireRequest
	return {
		Seq = seq,
		WeaponId = weaponId,
		Origin = origin,
		Direction = direction.Unit,
		ClientTime = now,
		Charge = charge,
		Variant = variant,
	}
end

function BotUse.Action(weaponId: string, seq: number, action: Combat.WeaponActionKind, now: number): Combat.WeaponActionRequest
	return { Seq = seq, WeaponId = weaponId, Action = action, ClientTime = now }
end

function BotUse.Dodge(seq: number, direction: Vector3, now: number): Net.DodgeRollRequest
	return { Seq = seq, Direction = Vector3.new(direction.X, 0, direction.Z), ClientTime = now }
end

-- Seconds of charge so a Ink Sniper beam reaches `distance` (the minimum tap for close targets).
function BotUse.ChargerHold(weaponId: string, distance: number): number
	local definition = WeaponData.Require(weaponId)
	local params = ChargerRules.Params(definition)
	local needed = math.clamp((distance - params.RangeMin) / (params.RangeMax - params.RangeMin), params.MinCharge, 1)
	-- Invert the S-curve.
	local t: number
	if needed <= params.TapCharge then
		t = needed * params.TapPortion / params.TapCharge
	else
		t = params.TapPortion + (needed - params.TapCharge) * (1 - params.TapPortion) / (1 - params.TapCharge)
	end
	return t * params.ChargeTime
end

function BotUse.SlosherAim(weaponId: string, origin: Vector3, target: Vector3): (Vector3, number)
	local definition = WeaponData.Require(weaponId)
	return SlosherRules.EncodeAim(definition, origin, target, target - origin)
end

function BotUse.FlickOrigin(weaponId: string, feet: Vector3, direction: Vector3): Vector3
	return RollerRules.LaunchOrigin(WeaponData.Require(weaponId), feet, direction)
end

return table.freeze(BotUse)
