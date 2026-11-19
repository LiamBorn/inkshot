--!strict
--[[
	SquidForm — the kid <-> squid form decision and the emerge delay (Reference/INKWAVE_Movement.md
	§4.1, GAMEPLAY Q10), as pure functions of the input state so specs can drive them with fake clocks.

	  fireWins  = (fire held OR fire pressed within Movement.FireBuffer) AND lastFirePress >= lastSquidPress
	  wantSquid = squidHeld AND NOT fireWins AND NOT weaponBusy AND NOT blocked

	"Most recent press wins": holding squid and tapping fire pops you out to shoot; once fire is
	released and the fire buffer has run out you drop straight back into squid form while squid is
	still held. Pressing squid while holding fire dives. Hold vs toggle: `SquidHeld` is the input
	layer's effective state (InputController turns the Squid action into a toggle when the ToggleSquid
	setting is on). `WeaponBusy` (charging, rolling, ...) blocks squid form; `Blocked` covers control
	locks and server-owned states.

	Emerge delay: after squid -> kid the first shot waits Movement.EmergeDelay (INKWAVE kidT; a press in
	that window is buffered by the weapon's fire buffer: delayed, never lost). The Tracker records form
	changes for it and for the dive-FX grace.
	Owner: Chat 06.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)

local MOVEMENT = PlayerConfig.Movement

export type Form = RigContract.Form -- (audit 2026-11-12, shared#46) one owner: Characters/RigContract

export type Inputs = {
	SquidHeld: boolean,
	FireHeld: boolean,
	LastSquidPress: number, -- clock of the last squid press (-math.huge = never)
	LastFirePress: number, -- clock of the last fire press (-math.huge = never)
	WeaponBusy: boolean,
	Blocked: boolean,
	Now: number,
}

export type Tracker = {
	Form: Form,
	KidSince: number, -- clock of the last squid -> kid change (-math.huge = never a squid)
	ChangedAt: number, -- clock of the last form change
}

local SquidForm = {}

-- True when a fire press beats the squid input right now.
function SquidForm.FireWins(inputs: Inputs): boolean
	local buffered = inputs.Now - inputs.LastFirePress < MOVEMENT.FireBuffer
	return (inputs.FireHeld or buffered) and inputs.LastFirePress >= inputs.LastSquidPress
end

-- The wanted form: true = squid.
function SquidForm.WantsSquid(inputs: Inputs): boolean
	if not inputs.SquidHeld or inputs.WeaponBusy or inputs.Blocked then
		return false
	end
	return not SquidForm.FireWins(inputs)
end

function SquidForm.newTracker(): Tracker
	return { Form = "Kid", KidSince = -math.huge, ChangedAt = -math.huge }
end

-- Records the simulated form; returns true when it changed.
function SquidForm.Note(tracker: Tracker, form: Form, now: number): boolean
	if tracker.Form == form then
		return false
	end
	tracker.Form = form
	tracker.ChangedAt = now
	if form == "Kid" then
		tracker.KidSince = now
	end
	return true
end

-- Seconds before a kid that just emerged may fire (0 when ready; the full delay while a squid).
function SquidForm.EmergeRemaining(tracker: Tracker, now: number): number
	if tracker.Form ~= "Kid" then
		return MOVEMENT.EmergeDelay
	end
	return math.max(0, MOVEMENT.EmergeDelay - (now - tracker.KidSince))
end

return SquidForm
