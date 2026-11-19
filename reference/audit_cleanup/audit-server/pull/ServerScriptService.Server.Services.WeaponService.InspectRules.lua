--!strict
--[[
	InspectRules — the server's rules for the cosmetic gun inspect (RequestWeaponAction BeginInspect / EndInspect;
	reference/gun_inspect/PLAN.md §6-§7, WORKPLAN.md stream D). Pure: WeaponService gathers the facts and passes the
	clock and the config, so Weapons/InspectServer.spec drives every rule directly.
	gun inspect build, stream D, 2026-10-10.

	A BeginInspect for the gun in hand (after WeaponService's shared Seq / equipped-gun / clock checks) starts, or
	restarts (decision I4 = A), the inspect when nothing below refuses it. CanBegin checks in this order:
	  ControlsLocked  the match phase locks the controls (MatchPhases.ControlsLocked: Loading, Intro, Ended, ...);
	  Dead            the combatant is not alive;
	  CannotFire      its state cannot fire (squid, dodge roll, Super Jump, special lock, ...) or it has no character;
	  Reloading       the magazine in hand is reloading (the Arsenal reload, an automatic one included);
	  Zoomed          the gun in hand is zoomed (a BeginZoom without its EndZoom);
	  Spacing         its start (the latency-bounded ClientTime) is less than MinSpacing after the last accepted
	                  start, less `slack` (client and server stamp their clocks differently).
	WeaponService then publishes InspectEndsAt = arrival + InspectConfig.Duration (ServerTime) on the combatant record.
	A refusal is reported under Category ("Weapon.Inspect": the "Weapon." prefix puts it in the Noise class,
	SecurityConfig.Prefixes) at SeverityOf(refusal): Low for what the player's own client refuses too (only a modified
	client or a rare race sends it), Info (weight 0: logged, never scored) for races with the character state or the
	match phase, which a refused shot does not report at all.
	A published inspect IsOver once it has expired, or the combatant died, cannot fire or the controls locked. The
	gun actions in EndingActions end it too: the press already ended it on the player's own screen.

	(2026-11-10, weapon inspect build; reference/weapon_inspect/PLAN.md §6) The Showcase inspect has the held gun's own
	length (WeaponService passes it), and its player can hold it still (RequestWeaponAction HoldInspect /
	ResumeInspect): HoldAt says where a published inspect stands (seconds in; nil = nothing left to hold),
	ResumeEndsAt when a held one ends once it runs again. A held inspect never expires by time (IsOver with
	math.huge); WeaponService lets it run again by itself after InspectConfig.Showcase.Hold.Max.
]]

export type Facts = {
	ControlsLocked: boolean, -- the match phase locks the controls
	Alive: boolean,
	CanFire: boolean, -- a CanFire character state, with a character
	Reloading: boolean, -- the magazine in hand is reloading
	Zoomed: boolean, -- the gun in hand is zoomed
	LastStart: number?, -- the last accepted start (latency-bounded ClientTime); nil = none yet
}

export type Refusal = "ControlsLocked" | "Dead" | "CannotFire" | "Reloading" | "Zoomed" | "Spacing"
export type Severity = "Info" | "Low"

local InspectRules = {}

-- The SecurityService category of every refusal.
InspectRules.Category = "Weapon.Inspect"

-- Every refusal, in the order CanBegin checks them.
local REFUSALS: { Refusal } = { "ControlsLocked", "Dead", "CannotFire", "Reloading", "Zoomed", "Spacing" }
InspectRules.Refusals = table.freeze(REFUSALS)

-- The weapon actions that use the gun in hand (trigger press and release, secondary, zoom): each ends the inspect.
local ENDING_ACTIONS: { [string]: boolean } = {
	BeginPrimary = true,
	EndPrimary = true,
	Secondary = true,
	BeginZoom = true,
}
InspectRules.EndingActions = table.freeze(ENDING_ACTIONS)

-- The refusals the player's own client predicts (WeaponController.InspectGate): reported Low, the others Info.
local PREDICTED: { [string]: boolean } = { Reloading = true, Zoomed = true, Spacing = true }

--[[
	May a BeginInspect whose latency-bounded start is `at` start (or restart) the inspect? Returns (true, nil) or
	(false, the first refusal in Refusals order). `minSpacing` is InspectConfig.Server.MinSpacing, `slack` the
	timing slack the server allows on client times.
]]
function InspectRules.CanBegin(facts: Facts, at: number, minSpacing: number, slack: number): (boolean, Refusal?)
	if facts.ControlsLocked then
		return false, "ControlsLocked"
	end
	if not facts.Alive then
		return false, "Dead"
	end
	if not facts.CanFire then
		return false, "CannotFire"
	end
	if facts.Reloading then
		return false, "Reloading"
	end
	if facts.Zoomed then
		return false, "Zoomed"
	end
	local last = facts.LastStart
	if last ~= nil and at < last + minSpacing - slack then
		return false, "Spacing"
	end
	return true, nil
end

-- The severity of a refusal's "Weapon.Inspect" report (an unknown refusal: Info).
function InspectRules.SeverityOf(refusal: string): Severity
	if PREDICTED[refusal] then
		return "Low"
	end
	return "Info"
end

-- Whether a published inspect ending at `endsAt` is over at `now`: expired, or the combatant died, cannot fire
-- or the controls locked (reloading and zooming end it where they start, not here).
function InspectRules.IsOver(endsAt: number, now: number, facts: Facts): boolean
	return now >= endsAt or facts.ControlsLocked or not facts.Alive or not facts.CanFire
end

-- (2026-11-10, weapon inspect build) Where a published inspect of `length` s that ends at `endsAt` stands at `now`
-- (seconds in, 0..length); nil when it is over (nothing to hold) or the numbers are not usable.
function InspectRules.HoldAt(endsAt: number, now: number, length: number): number?
	local at = length - (endsAt - now)
	if at ~= at or length ~= length or not (length > 0) or at >= length then
		return nil
	end
	return math.max(at, 0)
end

-- (2026-11-10, weapon inspect build) When an inspect of `length` s held `holdAt` s in ends once it runs again at `now`.
function InspectRules.ResumeEndsAt(holdAt: number, now: number, length: number): number
	return now + math.max(0, length - math.clamp(holdAt, 0, length))
end

return table.freeze(InspectRules)
