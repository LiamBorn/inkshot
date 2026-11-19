--!strict
--[[
	FlagConfig — Capture the Flag objective tunables (FlagRules, ObjectiveService). Studs and
	seconds; 1 m = 4 studs. INKWAVE has no flags: these are Chat 15's standard CTF values
	(Documentation/handoffs/15-modes.md).
	(2026-10-11, user request: "make it so that they are able to do this even if there flag is gone")
	RequireOwnFlagHome = false: a carrier scores at its own stand whether its own flag is home or not
	(FlagRules capture rule; the bots' UtilityAI.FlagObjective follows the same switch). true = the
	classic rule (score only while the own flag is home), the rollback.
	Owner: Chat 15.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Immutable = require(ReplicatedStorage.Shared.Core.Immutable)

export type FlagConfig = {
	MarkerKind: string,
	TouchRadius: number,
	TouchHeight: number,
	ReturnTime: number,
	PickupCooldown: number,
	RequireOwnFlagHome: boolean,
	TickRate: number,
	FallbackForward: number,
	GroundProbeUp: number,
	GroundProbeDown: number,
	Visual: {
		PoleHeight: number,
		PoleWidth: number,
		BannerSize: Vector3,
		BaseRadius: number,
		BaseHeight: number,
		CarriedOffset: Vector3,
	},
}

local config: FlagConfig = {
	-- ObjectiveMarker `ObjectiveKind` of a flag base (MAP_AUTHORING.md §10); TeamId = the owning team.
	MarkerKind = "FlagBase",
	-- A combatant touches a flag / base when its root is within this horizontal radius ...
	TouchRadius = 5,
	-- ... and this far above or below the flag's ground point.
	TouchHeight = 8,
	-- A dropped flag goes home by itself after this many seconds.
	ReturnTime = 15,
	-- A carrier who lets go of the flag (squid form, a drop request) cannot retake it this long.
	PickupCooldown = 1.5,
	-- (2026-10-11, user request: "make it so that they are able to do this even if there flag is gone")
	-- false: a carrier touching its own team's stand scores even while its own flag is carried or dropped
	-- (that flag stays where it is). true: the classic rule, only while the own flag is home (rollback).
	RequireOwnFlagHome = false,
	-- Rule evaluations per second (touches, captures, returns).
	TickRate = 20,
	-- No FlagBase marker: the base stands this far in front of the team's spawn pad, outside the
	-- 16.8-stud enemy spawn barrier (PlayerConfig.SpawnBarrierRadius) so enemies can reach it.
	FallbackForward = 22,
	-- Base and drop points are snapped to the ground below: probe from this far above ...
	GroundProbeUp = 4,
	-- ... down to this far below. No ground within reach = the drop is lost and the flag goes home.
	GroundProbeDown = 64,
	-- Server-side placeholder visuals (anchored, non-colliding, non-queryable).
	Visual = {
		PoleHeight = 9,
		PoleWidth = 0.35,
		BannerSize = Vector3.new(3.2, 2, 0.2),
		BaseRadius = 5,
		BaseHeight = 0.2,
		CarriedOffset = Vector3.new(0, 1, 1.2), -- on the carrier's back, relative to the root
	},
}

return Immutable.deepFreeze(config)
