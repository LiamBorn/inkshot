--!strict
--[[
	AutoFire — INKWAVE's cooldown accumulator (weapons.js:81,123-140) for the automatic archetypes
	built on the WeaponClient framework (Dualies, Blaster, the Splatling stream) and, since the audit (2026-11-12,
	shared#25), the Shooter archetype (it kept its own identical loop until then).

	Each frame: cooldown -= dt. While active and cooldown <= 0 (at most Framework.MaxShotsPerFrame):
	one shot leaves at shotTime = max(now + cooldown, lastShot + owed spacing) — the moment the
	accumulator crossed zero, never closer than the spacing to the previous shot (the ClientTime the
	server's rate check expects) — then cooldown += the spacing that shot owes. Inactive: cooldown
	clamps up to 0 (no stored shots). An empty tank clicks (guarded) and waits one interval.

		local state = AutoFire.newState(interval)
		AutoFire.Step(weapon, state, dt, active, fireOne, earliest?): number   -- shots fired this frame
			fireOne(shotTime) -> ("Shot", spacingAfter?) | ("Empty", retryInterval?) | ("Stop")
			earliest: no shot time before this (e.g. the end of a dodge roll)
		AutoFire.Reset(state, interval)
	Owner: Chat 12.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WeaponClient = require(ReplicatedStorage.Shared.Weapons.WeaponClient)
local WeaponData = require(ReplicatedStorage.Shared.Weapons.WeaponData)

type Weapon = WeaponClient.Weapon

export type State = {
	Cooldown: number,
	LastShotTime: number?, -- ClientTime of the last shot
	NextInterval: number, -- spacing owed after the last shot
}

export type Outcome = "Shot" | "Empty" | "Stop"

local MAX_SHOTS_PER_FRAME = WeaponData.Framework.MaxShotsPerFrame

local AutoFire = {}

function AutoFire.newState(interval: number): State
	return { Cooldown = 0, LastShotTime = nil, NextInterval = interval }
end

function AutoFire.Reset(state: State, interval: number)
	state.Cooldown = 0
	state.LastShotTime = nil
	state.NextInterval = interval
end

function AutoFire.Step(
	weapon: Weapon,
	state: State,
	dt: number,
	active: boolean,
	fireOne: (shotTime: number) -> (Outcome, number?),
	earliest: number?
): number
	state.Cooldown -= dt
	if not active then
		if state.Cooldown < 0 then
			state.Cooldown = 0
		end
		return 0
	end
	weapon:MarkFiring()
	local now = weapon.Context.Now()
	local fired = 0
	while state.Cooldown <= 0 and fired < MAX_SHOTS_PER_FRAME do
		local last = state.LastShotTime
		local shotTime = math.max(now + state.Cooldown, if last ~= nil then last + state.NextInterval else -math.huge, earliest or -math.huge)
		if shotTime > now then
			break
		end
		local outcome, interval = fireOne(shotTime)
		if outcome == "Shot" then
			local spacing = interval or state.NextInterval
			state.LastShotTime = shotTime
			state.NextInterval = spacing
			state.Cooldown += spacing
			fired += 1
		elseif outcome == "Empty" then
			weapon:EmptyClick()
			weapon:ConsumePress()
			state.Cooldown += interval or state.NextInterval
			break
		else
			break
		end
	end
	-- A long hitch never turns into an endless catch-up burst.
	state.Cooldown = math.max(state.Cooldown, -state.NextInterval)
	return fired
end

return table.freeze(AutoFire)
