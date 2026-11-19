--!strict
--[[
	InspectGate — the rules of the mid-match gun inspect: when a press may start or restart it, what ends it early,
	and whether the gun snaps or blends back into the hold (gun inspect build, stream B, 2026-10-10;
	reference/gun_inspect/PLAN.md §6, Shared/Config/InspectConfig).

	WeaponController reads the live state into a Snapshot on every Inspect press and on every frame an inspect plays;
	the gate decides, and keeps the inspect's clock (the caller's: WeaponController passes
	Workspace:GetServerTimeNow(), the clock of the requests' ClientTime), the restart spacing, the camera push-in
	window and the handling-click beats. Cosmetic only: it never blocks, eats or delays an input (a Fire or Zoom press
	ends it with Snap and still fires / zooms on that frame).
	Pure (no services, no yields): specs drive it (Tests/Weapons/InspectGate).

	A press starts it when nothing blocks it. Blocker checks, in this order:
		Dead      the combatant is not alive                 Locked   the match phase locks controls
		Map       the map is held (or the Map context)       Menu     any other context than Gameplay
		Movement  MovementController:CanFire() is false: squid form, emerging, a Super Jump, a dodge roll, the special
		          lock, a control lock
		NoGun     no gun with a model in hand (the grenade slot, an empty slot)
		Fire      the trigger is down, or a press waits in the fire buffer
		Charge    a weapon hold runs (the sniper's charge)    Zoom     zoomed
		Switch    a slot switch is drawing the gun            Reload   a reload runs
		Grenade   the grenade aim is held
	A press while it plays restarts it from 0 (decision I4 = A). Any (re)start comes at least
	InspectConfig.RestartSpacing after the last one ("Spacing"; the server allows one BeginInspect per
	InspectConfig.Server.MinSpacing, the same 0.5 s).
	Every frame the same blockers end it (Step), and it ends by itself at InspectConfig.Duration ("Done"). Edges end it
	at once (Cancel): Fire, Zoom, Reload, Switch, Grenade, Special, Form (kid <-> squid), Map, Dead, Respawn, Request
	(the DevBridge). Snap (back in the hold on the same frame): Fire, Charge, Zoom (the shot / zoom happens that frame),
	Dead, Locked, Respawn (PLAN §6: splatted, match ended, respawn are instant). Every other cause blends back over
	InspectConfig.CancelBlend.

		InspectGate.new(): Gate
		InspectGate.Blocker(snapshot): Cause?                          nil = an inspect may run now
		InspectGate.Press(gate, snapshot, now): (PressResult, Cause?)   "Start" | "Restart" | "Spacing" | "Blocked"
		InspectGate.Step(gate, snapshot, now): Ending?                  a blocker or Duration ended it this frame
		InspectGate.Cancel(gate, cause, now, snap?): Ending?            an edge ended it (nil: nothing was playing)
		InspectGate.Seek(gate, elapsed, now)                            pins the clock `elapsed` s in (DevBridge HoldAt)
		InspectGate.IsActive(gate): boolean
		InspectGate.Elapsed(gate, now): number?                         nil while nothing plays
		InspectGate.CameraHeld(gate, now): boolean                      the push-in: from the start to Beats.Return
		InspectGate.TakeBeats(gate, now): { Beat }                      the clicks ("Flip", "Settle") crossed since the
		                                                                last call
		InspectGate.SnapsBack(cause): boolean
		InspectGate.Causes: { Cause }                                   every cause (specs, the DevBridge)

	(2026-11-10, weapon inspect build; reference/weapon_inspect/PLAN.md §6) The Showcase inspect: Press takes the gun's
	preset (Shared/Characters/InspectShow; nil = the Classic 3 s motion), and that inspect's length, camera window and
	clicks are the preset's (gate.Duration / CameraUntil / Clicks). A hit ends it with a blend ("Hit").
		InspectGate.Pace(gate, elapsed, now)   the caller's clock: the inspect is `elapsed` s in (holding V slows it to
		                                       a stop); unlike Seek, the clicks keep their place
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)
local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow) -- (2026-11-10, weapon inspect build)

export type Cause =
	"Dead"
	| "Locked"
	| "Map"
	| "Menu"
	| "Movement"
	| "NoGun"
	| "Fire"
	| "Charge"
	| "Zoom"
	| "Switch"
	| "Reload"
	| "Grenade"
	| "Special"
	| "Form"
	| "Respawn"
	| "Request"
	| "Done"
	| "Hit" -- (2026-11-10, weapon inspect build) the player took damage

export type PressResult = "Start" | "Restart" | "Spacing" | "Blocked"

export type Beat = "Flip" | "Settle"

-- What WeaponController reads from the live game for the rules (one per press, one per inspecting frame).
export type Snapshot = {
	Context: string, -- InputController:GetContext() ("Gameplay" during play)
	ControlsLocked: boolean, -- InputController:IsControlsLocked() (MatchPhases.ControlsLocked: loading, intro, ended...)
	MapHeld: boolean, -- the Map action is held (the effective context is Map)
	Alive: boolean, -- CharacterController:IsAlive()
	CanFire: boolean, -- MovementController:CanFire()
	HasGun: boolean, -- an equipped gun with a WeaponModels model (never the grenade slot)
	Firing: boolean, -- the trigger is down, or a press waits in the fire buffer
	Charging: boolean, -- a weapon hold runs (IsBusy, an archetype aim hold: the sniper's charge)
	Zoomed: boolean,
	Switching: boolean, -- inside a slot switch's draw time
	Reloading: boolean,
	Throwing: boolean, -- the grenade aim is held
}

export type Ending = {
	Cause: Cause,
	Snap: boolean, -- back in the hold on the same frame (else over InspectConfig.CancelBlend)
	Elapsed: number, -- seconds it played
}

export type Gate = {
	Active: boolean,
	StartedAt: number, -- the clock of the last (re)start (Seek moves it)
	LastStart: number, -- the clock of the last real (re)start, for the spacing (-math.huge before the first)
	NextBeat: number, -- index in Clicks of the next click to play
	LastEnding: Ending?,
	Counts: { [string]: number }, -- presses by result and endings by cause (DevBridge "Inspect" "State")
	-- (2026-11-10, weapon inspect build) the playing inspect's preset (nil = Classic) and its timing, set by Press
	Preset: string?,
	Duration: number,
	CameraUntil: number,
	Clicks: { InspectShow.Click },
}

local RESTART_SPACING = InspectConfig.RestartSpacing

-- Back in the hold on the same frame: the gun is needed now (the shot, the charge, the zoom), or the moment is over
-- at once (a splat, the match's locked phases, a respawn). PLAN §6.
local SNAP: { [string]: boolean } = {
	Fire = true,
	Charge = true,
	Zoom = true,
	Dead = true,
	Locked = true,
	Respawn = true,
}

local InspectGate = {}

InspectGate.Causes = table.freeze({
	"Dead",
	"Locked",
	"Map",
	"Menu",
	"Movement",
	"NoGun",
	"Fire",
	"Charge",
	"Zoom",
	"Switch",
	"Reload",
	"Grenade",
	"Special",
	"Form",
	"Respawn",
	"Request",
	"Done",
	"Hit",
} :: { Cause })

function InspectGate.new(): Gate
	return {
		Active = false,
		StartedAt = 0,
		LastStart = -math.huge,
		NextBeat = 1,
		LastEnding = nil,
		Counts = {},
		Preset = nil,
		Duration = InspectShow.duration(nil),
		CameraUntil = InspectShow.cameraUntil(nil),
		Clicks = InspectShow.clicks(nil),
	}
end

local function count(gate: Gate, key: string)
	gate.Counts[key] = (gate.Counts[key] or 0) + 1
end

-- Why an inspect can't run now (the first blocker in the header's order), or nil when it can.
function InspectGate.Blocker(snapshot: Snapshot): Cause?
	if not snapshot.Alive then
		return "Dead"
	elseif snapshot.ControlsLocked then
		return "Locked"
	elseif snapshot.Context == "Map" or snapshot.MapHeld then
		return "Map"
	elseif snapshot.Context ~= "Gameplay" then
		return "Menu"
	elseif not snapshot.CanFire then
		return "Movement"
	elseif not snapshot.HasGun then
		return "NoGun"
	elseif snapshot.Firing then
		return "Fire"
	elseif snapshot.Charging then
		return "Charge"
	elseif snapshot.Zoomed then
		return "Zoom"
	elseif snapshot.Switching then
		return "Switch"
	elseif snapshot.Reloading then
		return "Reload"
	elseif snapshot.Throwing then
		return "Grenade"
	end
	return nil
end

local function finish(gate: Gate, cause: Cause, now: number, snap: boolean?): Ending
	local ending: Ending = {
		Cause = cause,
		Snap = if snap ~= nil then snap else SNAP[cause] == true,
		Elapsed = math.max(0, now - gate.StartedAt),
	}
	gate.Active = false
	gate.LastEnding = ending
	count(gate, cause)
	return ending
end

--[[
	An Inspect press at `now`: "Start" (nothing was playing) or "Restart" (from 0) when nothing blocks it and the last
	(re)start is at least RestartSpacing ago; "Spacing" when it is too soon (a running inspect keeps playing); "Blocked"
	with the blocker otherwise.
]]
function InspectGate.Press(gate: Gate, snapshot: Snapshot, now: number, preset: string?): (PressResult, Cause?)
	local blocker = InspectGate.Blocker(snapshot)
	if blocker ~= nil then
		count(gate, "Blocked")
		return "Blocked", blocker
	end
	if now - gate.LastStart < RESTART_SPACING then
		count(gate, "Spacing")
		return "Spacing", nil
	end
	local result: PressResult = if gate.Active then "Restart" else "Start"
	gate.Active = true
	gate.StartedAt = now
	gate.LastStart = now
	gate.NextBeat = 1
	-- (2026-11-10, weapon inspect build) this inspect's timing: the gun's Showcase preset, or the Classic motion
	gate.Preset = preset
	gate.Duration = InspectShow.duration(preset)
	gate.CameraUntil = InspectShow.cameraUntil(preset)
	gate.Clicks = InspectShow.clicks(preset)
	count(gate, result)
	return result, nil
end

-- Every frame while it plays: a blocker ends it (with that cause), and so does Duration ("Done").
function InspectGate.Step(gate: Gate, snapshot: Snapshot, now: number): Ending?
	if not gate.Active then
		return nil
	end
	local blocker = InspectGate.Blocker(snapshot)
	if blocker ~= nil then
		return finish(gate, blocker, now)
	end
	if now - gate.StartedAt >= gate.Duration then
		return finish(gate, "Done", now)
	end
	return nil
end

-- An edge (a Fire / Zoom / Reload... press, a switch, squid form, the map, a splat) ends it; `snap` overrides the
-- cause's own snap. nil when nothing was playing.
function InspectGate.Cancel(gate: Gate, cause: Cause, now: number, snap: boolean?): Ending?
	if not gate.Active then
		return nil
	end
	return finish(gate, cause, now, snap)
end

-- (DevBridge HoldAt) Pins a running inspect `elapsed` seconds in (clamped to 0..Duration); the clicks before it count
-- as played. Called every frame it stays held; once the calls stop, it plays on from there.
function InspectGate.Seek(gate: Gate, elapsed: number, now: number)
	if not gate.Active then
		return
	end
	local t = math.clamp(elapsed, 0, gate.Duration)
	gate.StartedAt = now - t
	local clicks = gate.Clicks
	local nextBeat = #clicks + 1
	for index, click in clicks do
		if click.At > t then
			nextBeat = index
			break
		end
	end
	gate.NextBeat = nextBeat
end

-- (2026-11-10, weapon inspect build) The caller keeps the clock (holding V slows the Showcase inspect to a stop and
-- lets it run again): a running inspect is `elapsed` s in at `now`. The clicks keep their place (each still plays
-- once, when the clock crosses it). Paced to its end (or past it), the clock reads PACE_END past Duration: Step ends
-- it on that very frame, whatever a server-time clock (about 1.8e9 s) rounds `now - StartedAt` to.
local PACE_END = 1e-3
function InspectGate.Pace(gate: Gate, elapsed: number, now: number)
	if not gate.Active then
		return
	end
	local duration = gate.Duration
	gate.StartedAt = now - (if elapsed >= duration then duration + PACE_END else math.max(elapsed, 0))
end

function InspectGate.IsActive(gate: Gate): boolean
	return gate.Active
end

function InspectGate.Elapsed(gate: Gate, now: number): number?
	return if gate.Active then math.max(0, now - gate.StartedAt) else nil
end

-- The camera push-in (decision I1 = A) is on from the (re)start until Beats.Return (the quick swing back).
function InspectGate.CameraHeld(gate: Gate, now: number): boolean
	return gate.Active and now - gate.StartedAt < gate.CameraUntil
end

-- The handling clicks whose beat the inspect crossed since the last call (each once per (re)start).
function InspectGate.TakeBeats(gate: Gate, now: number): { Beat }
	local crossed: { Beat } = {}
	if not gate.Active then
		return crossed
	end
	local elapsed = now - gate.StartedAt
	local clicks = gate.Clicks
	while gate.NextBeat <= #clicks and elapsed >= clicks[gate.NextBeat].At do
		table.insert(crossed, clicks[gate.NextBeat].Beat :: Beat)
		gate.NextBeat += 1
	end
	return crossed
end

function InspectGate.SnapsBack(cause: Cause): boolean
	return SNAP[cause] == true
end

return table.freeze(InspectGate)
