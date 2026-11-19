--!strict
--[[
	Showroom.Splats — test-fire ink splats on the showroom's back wall (weapon showroom, 2026-10-08; PLAN.md §7, S7;
	stream D). A pool of at most Max ImageLabels in the BackWall's "Splats" SurfaceGui: each shot that lands on the
	wall leaves a splat in the player's ink (the InkSplatterScreen's white splat art: ReplicatedStorage.Showroom.Splats
	templates, a random one, turned and sized at random), which pops in (PopTime), stays Life seconds and fades out
	(FadeTime). When the pool is full the oldest splat is reused. Celebrate's rarity flash also lives here.

	Pure helpers (specs):
	  Splats.newPool(max) -> Pool        Splats.take(pool, now) -> slot     Splats.expire(pool, now) -> { slot }
	  Splats.look(age) -> (transparency, scale)          Splats.canvasPoint(wallCFrame, wallSize, world, pps) -> Vector2?
	  Splats.diameter(paint, kind?, charge?) -> studs
	Runtime:
	  Splats.new(wall, templates?) -> Layer     layer:Add(position, diameter, color, now) -> boolean
	  layer:Step(now)   layer:Flash(color, now)   layer:Clear()   layer:Count() -> number   layer:Destroy()
]]

local Splats = {}

Splats.Max = 30
Splats.Life = 3 -- seconds at full colour
Splats.FadeTime = 0.6
Splats.PopTime = 0.08
Splats.PopFrom = 0.6 -- the pop's starting scale
Splats.SizeJitter = 0.15 -- +- share of the size
Splats.RadiusToDiameter = 0.9 -- a splat's width (studs) per stud of the weapon's paint radius
Splats.Margin = 0.5 -- studs: hits closer than this to the wall's border still count
Splats.FlashTime = 0.9
Splats.FlashFrom = 0.15 -- the flash's starting transparency

export type Entry = { Slot: number, Born: number }
export type Pool = { Max: number, Entries: { Entry }, Free: { number } }

function Splats.newPool(max: number?): Pool
	local size = math.max(1, math.floor(max or Splats.Max))
	local free: { number } = {}
	for slot = size, 1, -1 do
		table.insert(free, slot)
	end
	return { Max = size, Entries = {}, Free = free }
end

-- A slot for a new splat: a free one, else the oldest (it restarts). Entries stay oldest first.
function Splats.take(pool: Pool, now: number): number
	local slot = table.remove(pool.Free)
	if slot == nil then
		local oldest = table.remove(pool.Entries, 1) :: Entry
		slot = oldest.Slot
	end
	table.insert(pool.Entries, { Slot = slot :: number, Born = now })
	return slot :: number
end

-- Frees every splat that has fully faded by `now`; returns their slots.
function Splats.expire(pool: Pool, now: number): { number }
	local freed: { number } = {}
	local limit = Splats.Life + Splats.FadeTime
	while #pool.Entries > 0 and now - pool.Entries[1].Born >= limit do
		local entry = table.remove(pool.Entries, 1) :: Entry
		table.insert(pool.Free, entry.Slot)
		table.insert(freed, entry.Slot)
	end
	return freed
end

-- How a splat looks `age` seconds after it landed: (ImageTransparency, size scale).
function Splats.look(age: number): (number, number)
	if age ~= age or age < 0 then
		return 0, Splats.PopFrom
	end
	if age < Splats.PopTime then
		local t = age / Splats.PopTime
		local eased = 1 - (1 - t) * (1 - t)
		return 0, Splats.PopFrom + (1 - Splats.PopFrom) * eased
	end
	if age < Splats.Life then
		return 0, 1
	end
	return math.clamp((age - Splats.Life) / Splats.FadeTime, 0, 1), 1
end

--[[
	Where a world point lands on a part's Front face canvas (SurfaceGui pixels at `pps` per stud): x grows to the
	viewer's right (the part's -X), y downward (-Y). nil when the point is off the face (by more than Margin).
]]
function Splats.canvasPoint(wallCFrame: CFrame, wallSize: Vector3, world: Vector3, pps: number): Vector2?
	local localPoint = wallCFrame:PointToObjectSpace(world)
	local halfX, halfY = wallSize.X / 2, wallSize.Y / 2
	if math.abs(localPoint.X) > halfX + Splats.Margin or math.abs(localPoint.Y) > halfY + Splats.Margin then
		return nil
	end
	if math.abs(localPoint.Z + wallSize.Z / 2) > 1 then
		return nil -- not on the front face
	end
	return Vector2.new((halfX - localPoint.X) * pps, (halfY - localPoint.Y) * pps)
end

-- A splat's width in studs for a weapon's Paint block (Rocket: the blast's BurstPaintRadius; Charger: its end splat).
function Splats.diameter(definition: any, kind: string?, charge: number?): number
	local paint = if type(definition) == "table" then definition.Paint else nil
	local radius = if type(paint) == "table" and type(paint.ImpactRadius) == "number" then paint.ImpactRadius else 3
	if kind == "Rocket" and type(definition.Blaster) == "table" and type(definition.Blaster.BurstPaintRadius) == "number" then
		radius = definition.Blaster.BurstPaintRadius
	elseif kind == "Charge" and type(definition.Charger) == "table" and type(definition.Charger.EndSplatRadius) == "number" then
		local c = math.clamp(charge or 1, 0, 1)
		radius = definition.Charger.EndSplatRadius * (0.6 + 0.4 * c)
	end
	return radius * Splats.RadiusToDiameter
end

------------------------------------------------------------------------------------------------
-- The layer on the back wall
------------------------------------------------------------------------------------------------

export type Layer = {
	Add: (self: Layer, position: Vector3, diameter: number, color: Color3, now: number) -> boolean,
	Step: (self: Layer, now: number) -> (),
	Flash: (self: Layer, color: Color3, now: number) -> (),
	Clear: (self: Layer) -> (),
	Count: (self: Layer) -> number,
	Destroy: (self: Layer) -> (),
}

type Slot = { Label: ImageLabel, Born: number, Size: number, Live: boolean }

function Splats.new(wall: BasePart, templates: Instance?): Layer
	local gui = wall:FindFirstChild("Splats")
	local surface: SurfaceGui? = if gui ~= nil and gui:IsA("SurfaceGui") then gui else nil
	local pps = if surface ~= nil then surface.PixelsPerStud else 20
	local images: { string } = {}
	if templates ~= nil then
		for _, template in templates:GetChildren() do
			if template:IsA("ImageLabel") and template.Image ~= "" then
				table.insert(images, template.Image)
			end
		end
		table.sort(images)
	end
	local glowImage = ""
	local logo = wall:FindFirstChild("Logo")
	local glow = if logo ~= nil then logo:FindFirstChild("Glow") else nil
	if glow ~= nil and glow:IsA("ImageLabel") then
		glowImage = glow.Image
	end
	local pool = Splats.newPool(Splats.Max)
	local slots: { [number]: Slot } = {}
	local random = Random.new()
	local flash: ImageLabel? = nil
	local flashBorn = -math.huge

	local layer = {} :: Layer

	local function labelFor(slot: number): ImageLabel?
		local existing = slots[slot]
		if existing ~= nil then
			return existing.Label
		end
		if surface == nil then
			return nil
		end
		local label = Instance.new("ImageLabel")
		label.Name = "Splat" .. slot
		label.BackgroundTransparency = 1
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.ScaleType = Enum.ScaleType.Stretch
		label.ZIndex = 2
		label.Parent = surface
		slots[slot] = { Label = label, Born = 0, Size = 0, Live = false }
		return label
	end

	function layer.Add(_self: Layer, position: Vector3, diameter: number, color: Color3, now: number): boolean
		if surface == nil or #images == 0 then
			return false
		end
		local point = Splats.canvasPoint(wall.CFrame, wall.Size, position, pps)
		if point == nil then
			return false
		end
		local slot = Splats.take(pool, now)
		local label = labelFor(slot)
		local entry = slots[slot]
		if label == nil or entry == nil then
			return false
		end
		local size = math.max(diameter, 0.2) * pps * (1 + (random:NextNumber() * 2 - 1) * Splats.SizeJitter)
		entry.Born = now
		entry.Size = size
		entry.Live = true
		label.Image = images[random:NextInteger(1, #images)]
		label.ImageColor3 = color
		label.Rotation = random:NextNumber(0, 360)
		label.Position = UDim2.fromOffset(point.X, point.Y)
		local transparency, scale = Splats.look(0)
		label.ImageTransparency = transparency
		label.Size = UDim2.fromOffset(size * scale, size * scale)
		label.Visible = true
		return true
	end

	function layer.Step(_self: Layer, now: number)
		for _, slot in Splats.expire(pool, now) do
			local entry = slots[slot]
			if entry ~= nil then
				entry.Live = false
				entry.Label.Visible = false
			end
		end
		for _, entry in pool.Entries do
			local data = slots[entry.Slot]
			if data ~= nil and data.Live then
				local transparency, scale = Splats.look(now - data.Born)
				data.Label.ImageTransparency = transparency
				data.Label.Size = UDim2.fromOffset(data.Size * scale, data.Size * scale)
			end
		end
		local current = flash
		if current ~= nil then
			local t = (now - flashBorn) / Splats.FlashTime
			if t >= 1 then
				current.Visible = false
			else
				current.Visible = true
				current.ImageTransparency = Splats.FlashFrom + (1 - Splats.FlashFrom) * t
				local grow = 1 + 0.25 * (1 - (1 - t) * (1 - t))
				current.Size = UDim2.fromScale(1.2 * grow, 1.6 * grow)
			end
		end
	end

	-- Celebrate: the back wall's glow pops in the rarity colour, then fades.
	function layer.Flash(_self: Layer, color: Color3, now: number)
		if surface == nil then
			return
		end
		local current = flash
		if current == nil then
			local created = Instance.new("ImageLabel")
			created.Name = "RarityFlash"
			created.BackgroundTransparency = 1
			created.AnchorPoint = Vector2.new(0.5, 0.5)
			created.Position = UDim2.fromScale(0.5, 0.5)
			created.Image = glowImage
			created.ZIndex = 1
			created.Parent = surface
			if glowImage == "" then
				created.BackgroundTransparency = 0.6
			end
			flash = created
			current = created
		end
		local label = current :: ImageLabel
		label.ImageColor3 = color
		label.BackgroundColor3 = color
		label.ImageTransparency = Splats.FlashFrom
		label.Size = UDim2.fromScale(1.2, 1.6)
		label.Visible = true
		flashBorn = now
	end

	function layer.Clear(_self: Layer)
		for _, entry in slots do
			entry.Live = false
			entry.Label.Visible = false
		end
		pool = Splats.newPool(Splats.Max)
		local current = flash
		if current ~= nil then
			current.Visible = false
		end
	end

	function layer.Count(_self: Layer): number
		return #pool.Entries
	end

	function layer.Destroy(_self: Layer)
		for _, entry in slots do
			entry.Label:Destroy()
		end
		table.clear(slots)
		local current = flash
		flash = nil
		if current ~= nil then
			current:Destroy()
		end
	end

	return layer
end

return table.freeze(Splats)
