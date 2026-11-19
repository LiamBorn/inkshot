--!strict
--[[
	LobbyPlateConfig — the walkable lobby plate (2026-10-12, user: "Create a lobby for when a player loads into the
	game they will have a little base plate for them to walk around in").

	While a player is in the lobby (Player attribute Deployed == false) the server gives them a WALKER on a small
	floating plate far from every arena (LobbyPlateService): a light invisible humanoid whose physics their own client
	runs (network owner), in a collision group that touches nothing but the plate. It is not the player's Character
	and never a combatant's body, so the match, damage, paint and movement validation never see it. Every client
	draws every walker as that player's own avatar (CharacterVisualController display puppets, the same look as the
	match) and the lobby menu stays on screen (LobbyController.LobbyWalk replaces the pedestal shot while the plate
	exists; without it the old shot comes back by itself).
	Rollback: Enabled = false (no plate, no walkers: every client shows the pedestal shot again).
	Owner: lobby plate (2026-10-12; notes in reference/lobby_plate/CHANGES.md).
]]

local Immutable = require(script.Parent.Parent.Core.Immutable)

export type LobbyPlateConfig = {
	Enabled: boolean,
	FolderName: string,
	WalkersName: string,
	ReadyAttribute: string,
	Attributes: { UserId: string, CombatantId: string, DisplayName: string },
	CollisionGroups: { Walker: string, Plate: string },
	Origin: Vector3,
	Radius: number,
	FloorThickness: number,
	CurbHeight: number,
	WallHeight: number,
	Segments: number,
	SpawnRadius: number,
	SpawnFacing: number,
	Walker: {
		RootSize: Vector3,
		HipHeight: number,
		WalkSpeed: number,
		JumpHeight: number,
		MaxSlopeAngle: number,
	},
	Bounds: { Margin: number, Below: number, Above: number, CheckInterval: number },
	Colors: {
		Floor: Color3,
		Under: Color3,
		Curb: Color3,
		Rim: Color3,
		Inks: { Color3 },
	},
	Camera: {
		Fov: number,
		Distance: number,
		MinDistance: number,
		MaxDistance: number,
		Pitch: number,
		MinPitch: number,
		MaxPitch: number,
		FocusHeight: number,
		FollowLambda: number,
		DragSensitivity: number,
		StickSpeed: number,
		WheelStep: number,
		CollisionPadding: number,
	},
	NameTag: { Height: number, MaxDistance: number },
}

local config: LobbyPlateConfig = {
	Enabled = true,
	-- Workspace.<FolderName> is the plate (a Model, streamed to every client: ModelStreamingMode Persistent);
	-- <FolderName>.<WalkersName> holds the walkers (one Model per lobby player, named by UserId).
	FolderName = "LobbyPlate",
	WalkersName = "Walkers",
	ReadyAttribute = "LobbyPlateReady", -- true on the plate model once every part is in (clients wait for it)
	Attributes = {
		UserId = "UserId", -- number, on each walker
		CombatantId = "CombatantId", -- number, on each walker once the player's combatant exists (their avatar)
		DisplayName = "DisplayName", -- string, on each walker (the name tag)
	},
	CollisionGroups = {
		Walker = "LobbyWalker", -- collides with the plate only (never with each other or anything else)
		Plate = "LobbyPlate",
	},

	-- The walking surface's centre (the floor top). Tidewater spans x/z +-1024 around the origin and the other maps
	-- sit inside that, so the plate floats far past every arena: nobody in a round sees it (Atmosphere haze) and the
	-- stage map's overhead camera never meets it.
	Origin = Vector3.new(0, 260, 2600),
	Radius = 48, -- studs: a round plate ~96 studs across
	FloorThickness = 4,
	CurbHeight = 1.2, -- the visible low edge
	WallHeight = 16, -- the invisible wall on the curb (keeps everyone on the plate)
	Segments = 36, -- curb / wall pieces around the edge
	SpawnRadius = 9, -- studs from the centre a walker appears (random spot)
	SpawnFacing = 0, -- yaw (radians): walkers appear facing -Z, toward the pillars (and, far off, the arenas); the camera starts behind them

	Walker = {
		RootSize = Vector3.new(2, 2, 1),
		HipHeight = 2, -- root centre 3 studs above the floor: the feet are RootSize.Y / 2 + HipHeight below it
		WalkSpeed = 20,
		JumpHeight = 7.5,
		MaxSlopeAngle = 50,
	},
	-- Server check of every walker (its owner's client runs its physics): off the plate, fallen or flung = put back.
	Bounds = {
		Margin = 6, -- studs past Radius
		Below = 30, -- studs under the floor top
		Above = 90, -- studs over the floor top
		CheckInterval = 0.25, -- seconds
	},

	Colors = {
		Floor = Color3.fromRGB(38, 34, 56),
		Under = Color3.fromRGB(24, 21, 36),
		Curb = Color3.fromRGB(64, 58, 92),
		Rim = Color3.fromRGB(178, 240, 44), -- the lobby's lime (LobbyController.Common.LobbyInk)
		-- the splats on the floor: the lobby plates' orange / lime / purple
		Inks = {
			Color3.fromRGB(255, 142, 36),
			Color3.fromRGB(178, 240, 44),
			Color3.fromRGB(150, 78, 236),
		},
	},

	-- The lobby's follow camera (LobbyController.LobbyWalk / WalkCamera).
	Camera = {
		Fov = 60,
		Distance = 15, -- studs from the focus
		MinDistance = 8,
		MaxDistance = 26,
		Pitch = math.rad(-14), -- looking slightly down
		MinPitch = math.rad(-65),
		MaxPitch = math.rad(15),
		FocusHeight = 3.6, -- studs above the feet
		FollowLambda = 16, -- focus smoothing (1/s)
		DragSensitivity = math.rad(0.35), -- radians per pixel of a mouse / touch drag
		StickSpeed = math.rad(160), -- radians per second at full right-stick
		WheelStep = 2, -- studs per wheel notch
		CollisionPadding = 0.6, -- studs kept between the camera and a plate part behind it
	},
	NameTag = {
		Height = 4.4, -- studs above the walker's root centre
		MaxDistance = 90,
	},
}

return Immutable.deepFreeze(config)
