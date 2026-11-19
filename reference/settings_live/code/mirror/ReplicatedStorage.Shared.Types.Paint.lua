--!strict
--[[
	Types/Paint — contract types for the two paint systems.

	Gameplay paint (server-authoritative TurfGrid, 1 stud x 1 stud cells) decides turf, swimming,
	wall swimming, special charge and AI. Visual paint (client EditableImages) only draws.
	NEVER derive gameplay ownership from visual pixels.
	Owner: Chat 00 (frozen contract). Behaviour spec: Documentation/PAINT_API.md.
]]

local Core = require(script.Parent.Core)

type CombatantId = Core.CombatantId
type PaintOwnerId = Core.PaintOwnerId
type ServerTime = Core.ServerTime

export type SurfaceId = number

-- Derived from the face's world normal: Floor (up), Slope (walkable incline), Wall, Ceiling.
export type SurfaceKind = "Floor" | "Slope" | "Wall" | "Ceiling"

export type PaintSourceKind = "Weapon" | "Trail" | "Roller" | "Bomb" | "Special" | "Environment" | "System"

-- Gameplay claim-mask shapes. Visual detail (rays, droplets, drips) is never part of the claim.
export type SplatShape = "Round" | "Stripe"

--[[
	One registered paintable face of a part. Cell (u, v) covers the square
	[u*CellSize, (u+1)*CellSize) x [v*CellSize, (v+1)*CellSize) in face space.
]]
export type PaintSurface = {
	Id: SurfaceId,
	Part: BasePart,
	Face: Enum.NormalId,
	Kind: SurfaceKind,
	Scoreable: boolean,
	WallSwimmable: boolean,
	Normal: Vector3, -- world-space outward normal
	Frame: CFrame, -- world CFrame at the face's (0,0) corner; RightVector = +U, UpVector = +V, -LookVector = Normal
	SizeU: number, -- studs
	SizeV: number, -- studs
	CellSize: number, -- target cell edge in studs (PaintConfig.CellSize = 1); the actual edges are SizeU / CellsU and SizeV / CellsV
	CellsU: number,
	CellsV: number,
}

-- What a gameplay system asks PaintService to paint (server side).
export type SplatSpec = {
	Position: Vector3, -- world-space centre (impact point)
	Radius: number, -- studs
	Normal: Vector3?, -- impact normal; nil = omnidirectional (explosions paint every nearby face)
	Direction: Vector3?, -- travel direction (stripes, directional smear)
	Stretch: number?, -- 0 = round; >0 smears the blob forward along Direction (shots 0.7, charger 1.2)
	Shape: SplatShape?, -- default "Round"
	Length: number?, -- "Stripe" only: band length along Direction, studs (nil = derived from Radius)
}

-- Who is painting.
export type PaintSource = {
	OwnerId: PaintOwnerId,
	CombatantId: CombatantId?,
	Kind: PaintSourceKind,
}

--[[
	The quantised, replicated record of an applied splat. The server rasterises THIS record (not the
	raw SplatSpec), and clients rasterise the same record, so every gameplay grid is bit-identical.
]]
export type SplatRecord = {
	Sequence: number, -- strictly increasing per paint session (reset on PaintReset)
	OwnerId: PaintOwnerId,
	Shape: SplatShape,
	Position: Vector3,
	Radius: number,
	Normal: Vector3?,
	Direction: Vector3?,
	Stretch: number,
	Length: number?,
	Seed: number, -- 0..65535, deterministic organic-edge seed
	ServerTime: ServerTime,
}

export type SplatResult = {
	Record: SplatRecord?, -- nil when nothing was painted (no registered surface in range)
	CellsChanged: number, -- cells whose owner changed
	CellsClaimed: number, -- cells now owned by the painter that were not before (neutral or enemy)
	ScoreableCellsClaimed: number,
	CellsTakenFrom: { [PaintOwnerId]: number }, -- previous owner -> cells taken (0 = neutral)
}

export type TurfCoverage = {
	TotalScoreableCells: number,
	ByOwner: { [PaintOwnerId]: number }, -- scoreable cells per owner (owner 0 = neutral)
}

-- Result of a point query.
export type PaintSample = {
	OwnerId: PaintOwnerId, -- 0 when no surface or unpainted
	SurfaceId: SurfaceId?,
	Kind: SurfaceKind?,
	WallSwimmable: boolean,
}

-- "Friendly" / "Hostile" / "Neutral" ink relative to a viewer's PaintOwnerId.
export type InkRelation = "Friendly" | "Hostile" | "Neutral"

return {}
