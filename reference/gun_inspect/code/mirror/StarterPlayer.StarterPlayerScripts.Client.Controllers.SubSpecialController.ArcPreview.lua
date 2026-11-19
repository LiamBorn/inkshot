--!strict
--[[
	ArcPreview — the Ink Grenade aim arc (INKWAVE updateArc, weapons.js:1376-1405): pooled beads along
	BombSim.PredictArc (the bomb's own integrator, one bead every 2 steps, ending exactly at the first
	world hit) and a pulsing landing ring on the hit surface. Ink colour when the throw is affordable,
	grey when ink < cost. Client-only, cosmetic.

		ArcPreview.new(folder, maxBeads, beadSize): ArcPreview
		:Show(points, landing?, color, pulse)                 -- pulse scales the landing ring (~1)
		:Hide()
		:Destroy()
	Owner: Chat 11.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BombSim = require(ReplicatedStorage.Shared.Weapons.Subs.BombSim)

local HIDDEN = CFrame.new(0, -10000, 0)
local RING_THICKNESS = 0.1
local RING_RADIUS = 2.4

local ArcPreview = {}
ArcPreview.__index = ArcPreview

type Fields = {
	_beads: { Part },
	_ring: Part,
	_visible: boolean,
	_cframes: { CFrame },
	_parts: { BasePart },
}

export type ArcPreview = typeof(setmetatable({} :: Fields, ArcPreview))

local function newPart(shape: Enum.PartType, name: string, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.CFrame = HIDDEN
	part.Parent = parent
	return part
end

function ArcPreview.new(folder: Instance, maxBeads: number, beadSize: number): ArcPreview
	local beads: { Part } = {}
	for index = 1, maxBeads do
		local bead = newPart(Enum.PartType.Ball, "ArcBead" .. index, folder)
		bead.Size = Vector3.one * beadSize
		bead.Transparency = 0.15
		table.insert(beads, bead)
	end
	local ring = newPart(Enum.PartType.Cylinder, "ArcRing", folder)
	ring.Transparency = 0.35
	local self: Fields = {
		_beads = beads,
		_ring = ring,
		_visible = false,
		_cframes = {},
		_parts = {},
	}
	return setmetatable(self, ArcPreview)
end

function ArcPreview.Show(self: ArcPreview, points: { Vector3 }, landing: BombSim.Landing?, color: Color3, pulse: number)
	local cframes = self._cframes
	local parts = self._parts
	table.clear(cframes)
	table.clear(parts)
	-- Skip the first point (inside the thrower's hand) and the last one when it is the landing.
	local last = if landing ~= nil then #points - 1 else #points
	for index, bead in self._beads do
		local point: Vector3? = points[index + 1]
		if point ~= nil and index + 1 <= last then
			bead.Color = color
			table.insert(cframes, CFrame.new(point))
		else
			table.insert(cframes, HIDDEN)
		end
		table.insert(parts, bead)
	end
	local ring = self._ring
	if landing ~= nil then
		local normal = landing.Normal
		local up = if normal.Magnitude > 1e-3 then normal.Unit else Vector3.yAxis
		local helper = if math.abs(up.Y) < 0.99 then Vector3.yAxis else Vector3.zAxis
		local right = helper:Cross(up).Unit
		local back = up:Cross(right).Unit
		-- A cylinder's axis is its X axis: point it along the surface normal.
		local frame = CFrame.fromMatrix(landing.Position + up * 0.05, up, right, back)
		local radius = RING_RADIUS * pulse
		ring.Size = Vector3.new(RING_THICKNESS, radius * 2, radius * 2)
		ring.Color = color
		table.insert(cframes, frame)
	else
		table.insert(cframes, HIDDEN)
	end
	table.insert(parts, ring)
	Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	self._visible = true
end

function ArcPreview.Hide(self: ArcPreview)
	if not self._visible then
		return
	end
	self._visible = false
	local cframes = self._cframes
	local parts = self._parts
	table.clear(cframes)
	table.clear(parts)
	for _, bead in self._beads do
		table.insert(parts, bead)
		table.insert(cframes, HIDDEN)
	end
	table.insert(parts, self._ring)
	table.insert(cframes, HIDDEN)
	Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

function ArcPreview.IsVisible(self: ArcPreview): boolean
	return self._visible
end

function ArcPreview.Destroy(self: ArcPreview)
	for _, bead in self._beads do
		bead:Destroy()
	end
	table.clear(self._beads)
	self._ring:Destroy()
end

return ArcPreview
