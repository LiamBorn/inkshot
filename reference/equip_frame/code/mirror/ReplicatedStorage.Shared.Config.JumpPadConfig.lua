--!strict
--[[
	JumpPadConfig — map jump pads (Shared/Movement/JumpPads; 2026-10-09, user: "make these jump pads
	work, when a user goes on them then the user will be launched up").

	A pad is a BasePart in a map's Interactables.JumpBoost folder, or any BasePart tagged JumpPad. When
	the local character's feet stand on one (the client's ground probe hit the pad), MovementController
	launches it straight up so its feet reach LaunchHeight above the pad top. It keeps its run momentum
	and steers in the air as usual. The pad's Attachment / Attachment1 + Beam are only its visual column
	(Attachment1 sits 1.5 studs above the top, Attachment 12.7, straight up): they mark no landing spot.
	Per-pad overrides: number attributes LaunchHeight / ForwardSpeed on the pad part, or on its folder
	(every pad in it). The server (MovementValidationService) reads the same pads and allows the launch
	(MovementValidator.GrantLaunch), so the arc is never reported or pulled back.
	Owner: jump pads helper (2026-10-09; notes in reference/jump_pads/CHANGES.md).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type JumpPadConfig = {
	InteractablesName: string,
	FolderName: string,
	Tag: string,
	Attributes: { LaunchHeight: string, ForwardSpeed: string },
	LaunchHeight: number,
	ForwardSpeed: number,
	MinLaunchHeight: number,
	MaxLaunchHeight: number,
	MaxForwardSpeed: number,
	Cooldown: number,
	SuppressHardLanding: boolean,
	Validation: {
		Margin: number,
		TouchDepth: number,
		TouchHeight: number,
		ColumnExtra: number,
		WindowSlack: number,
		RescanInterval: number,
	},
}

local config: JumpPadConfig = {
	-- Map convention: <map>.Interactables.JumpBoost holds the pads (every BasePart child is one). A BasePart
	-- anywhere in the map tagged Tag is a pad too.
	InteractablesName = "Interactables",
	FolderName = "JumpBoost",
	Tag = "JumpPad",
	Attributes = {
		LaunchHeight = "LaunchHeight", -- number on a pad (or its folder): overrides LaunchHeight
		ForwardSpeed = "ForwardSpeed", -- number on a pad (or its folder): overrides ForwardSpeed
	},

	-- Studs the feet rise above the pad top (the launch apex). TestingMap: the decks next to the ground
	-- floor pads are 30 studs up, the ones next to the raised pads 21 (and a ledge 36): 40 clears them all
	-- with room to steer onto them.
	LaunchHeight = 40,
	-- Studs/s added along the pad's LookVector (flat). 0 = straight up (the run momentum is kept either way).
	ForwardSpeed = 0,
	MinLaunchHeight = 1, -- attribute values are clamped into these ranges
	MaxLaunchHeight = 200,
	MaxForwardSpeed = 120,

	-- Seconds after a launch before the local character can be launched again (the take-off frame still
	-- stands on the pad).
	Cooldown = 0.3,
	-- The landing after a launch never hard-lands (falling back from 40 studs is a 69 studs/s landing).
	SuppressHardLanding = true,

	-- Server side (MovementValidationService): which replicated feet motion counts as a pad launch.
	Validation = {
		Margin = 4, -- studs added around the pad's footprint (the replicated position trails the client)
		TouchDepth = 1.5, -- feet from this below the pad top...
		TouchHeight = 3, -- ...to this above it touch the pad
		ColumnExtra = 10, -- the launch column (entered from outside = launched) reaches LaunchHeight + this
		WindowSlack = 0.75, -- seconds added to the launch's flight time (back down to the pad's height)
		RescanInterval = 2, -- seconds between re-reads of Workspace.ActiveMap's pads (attributes, late parts)
	},
}

return Immutable.deepFreeze(config)
