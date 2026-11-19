--!strict
--[[
	InspectConfig — the mid-match gun inspect (gun inspect build, 2026-10-10; reference/gun_inspect/PLAN.md and
	WORKPLAN.md). Press V / D-pad down / the touch INSPECT button and the character lifts the held gun, shows one
	side, flips it over, turns it slowly to show the other side and swings it back into the hold, timed on the
	user's reference video. Cosmetic only: an inspect never blocks, eats or delays an input.

	Units: seconds, studs, degrees. Owner: the lead of the gun inspect build (a contract shared by streams A-D:
	ask the lead before changing a value).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

return Immutable.deepFreeze({
	-- The whole motion. The server's InspectEndsAt = start + Duration (ServerTime); another client plays a remote
	-- inspect from elapsed = Duration - (InspectEndsAt - Workspace:GetServerTimeNow()).
	Duration = 3.0,

	-- The beats (seconds from the start; PLAN.md §3.3). Showroom-style keys sit on these times.
	Beats = {
		FirstSide = 0.30, -- lifted, the first side toward the camera (held with a slow drift)
		Flip = 1.50, -- the fast flip starts ...
		SecondSide = 1.65, -- ... and ends: the second side, turned slowly
		Return = 2.55, -- the quick swing back into the hold starts (the camera push-in is released here)
		Settle = 2.90, -- back in the hold; Duration ends the settle
	},

	-- (decision I4 = A) a press during an inspect restarts it, at most once per this many seconds
	RestartSpacing = 0.5,

	-- A cancelled inspect fades back into the hold over this long. Fire and Zoom snap back on the same frame.
	CancelBlend = 0.12,

	-- (decision I1 = A) the camera push-in: CameraController keyed modifiers under Camera.Key while inspecting
	Camera = {
		Key = "Inspect",
		BoomModifier = -9, -- studs added to the boom (kid boom 18 -> 9; below 11.2 the camera slides over the shoulder)
		FovKick = -3, -- degrees (negative = narrower)
	},

	-- (decision I2 = A) everyone sees it: RequestWeaponAction "BeginInspect" / "EndInspect" (Types.Combat) and the
	-- record attribute InspectEndsAt (Types.Keys), cleared on EndInspect, a shot, a reload, a slot switch, BeginZoom
	-- or death
	Server = {
		MinSpacing = 0.5, -- BeginInspect at most once per this many seconds per combatant
	},

	-- (decision I6 = A) soft handling clicks, heard only by the inspecting player (existing weapon sounds)
	Sounds = {
		Enabled = true,
		Volume = 0.35, -- relative to the cue's own volume
	},
})
