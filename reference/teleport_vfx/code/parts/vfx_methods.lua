------------------------------------------------------------------------------------------------
-- (teleport, 2026-10-09) sets played anywhere, areas of rising ink (Super Jump)
------------------------------------------------------------------------------------------------

-- One ShotVfxConfig.Sets set at `position`, its emitters' +Y along `direction`, in the bank size nearest `scale`
-- (default 1). `range`: studs from the camera it still plays within (default: the tier's MaxDistance).
function Methods.PlaySet(self: Self, position: Vector3, direction: Vector3, color: Color3, set: string, scale: number?, range: number?): boolean
	local names = (CFG.Sets :: any)[set]
	if self._destroyed or names == nil or not finite(position) then
		return false
	end
	if cameraDistance(self, position) > (range or self._tier.MaxDistance) then
		return false
	end
	local up = if finite(direction) and direction.Magnitude > 1e-3 then direction.Unit else Vector3.yAxis
	local bucket, bucketScale = ShotVfx.bucketFor(scale or 1)
	local bank = bankFor(self, color, bucket, bucketScale)
	local slot = slotFor(self, bank)
	slot.Attachment.WorldCFrame = orientedAt(position, up)
	for _, name in names do
		emit(self, bank, slot, name, self._tier.CountScale)
	end
	return true
end

local function fieldPreset(preset: string): any
	return FIELDS[preset] or FIELDS.JumpMarker
end

-- `points` (time, transparency) faded as a whole by `fade` (0 = as authored, 1 = gone).
local function fadedSequence(points: Points, fade: number): NumberSequence
	local keypoints = {}
	for _, point in points do
		table.insert(keypoints, NumberSequenceKeypoint.new(point[1], 1 - (1 - point[2]) * (1 - fade)))
	end
	return NumberSequence.new(keypoints)
end

local function takeField(self: Self, preset: string): Field
	for index, pooled in self._fieldPool do
		if pooled.Preset == preset and pooled.Part.Parent ~= nil then
			table.remove(self._fieldPool, index)
			pooled.Age = 0
			pooled.Color = nil
			pooled.Radius = -1
			return pooled
		end
	end
	local look = fieldPreset(preset)
	local part = Instance.new("Part")
	part.Name = "InkField"
	configurePart(part)
	part.Transparency = 1
	local points: { Attachment } = {}
	local emitters: { ParticleEmitter } = {}
	local rates: { number } = {}
	local hold = look.Column.FadeTime
	for index = 0, look.Points do
		local point = Instance.new("Attachment")
		point.Name = "FieldPoint" .. index
		point.Parent = part
		table.insert(points, point)
		for _, entry in look.Emitters do
			local spec = EMITTERS[entry.Name]
			if spec ~= nil then
				local emitter = buildEmitter(self, entry.Name, spec, WHITE, look.Scale)
				emitter.Parent = point
				table.insert(emitters, emitter)
				table.insert(rates, entry.Rate)
				hold = math.max(hold, spec.Lifetime[2])
			end
		end
	end
	local base = Instance.new("Attachment")
	base.Name = "ColumnBase"
	base.Parent = part
	local top = Instance.new("Attachment")
	top.Name = "ColumnTop"
	top.Position = Vector3.new(0, look.Column.Height, 0)
	top.Parent = part
	local beams: { Beam } = {}
	for _, beamLook in look.Column.Beams do
		local beam = Instance.new("Beam")
		beam.Name = "InkColumn"
		beam.Attachment0 = base
		beam.Attachment1 = top
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Texture = ""
		beam.Brightness = look.Column.Brightness
		beam.LightEmission = look.Column.LightEmission
		beam.LightInfluence = look.Column.LightInfluence
		beam.Width0 = beamLook.Width[1]
		beam.Width1 = beamLook.Width[2]
		beam.Transparency = ShotVfx.sequence(beamLook.Transparency)
		beam.Enabled = false
		beam.Parent = part
		table.insert(beams, beam)
	end
	part.Parent = self._options.Parent
	return {
		Part = part,
		Preset = preset,
		Points = points,
		Emitters = emitters,
		Rates = rates,
		Base = base,
		Top = top,
		Beams = beams,
		Color = nil,
		Radius = -1,
		Frame = 0,
		Phase = self._rng:NextNumber() * 6.28,
		Age = 0,
		Hold = hold + 0.05,
	}
end

local function stopField(field: Field)
	for _, emitter in field.Emitters do
		emitter.Enabled = false
	end
end

local function poolField(self: Self, field: Field)
	stopField(field)
	for _, beam in field.Beams do
		beam.Enabled = false
	end
	field.Part.CFrame = HIDDEN
	if #self._fieldPool < 8 then
		table.insert(self._fieldPool, field)
	else
		field.Part:Destroy()
	end
end

-- The column breathes a little.
local function breatheField(self: Self, field: Field)
	local column = fieldPreset(field.Preset).Column
	local wobble = 1 + column.Pulse * math.sin(self._clock * column.PulseRate + field.Phase)
	for index, beam in field.Beams do
		local width = column.Beams[index].Width
		beam.Width0 = width[1] * wobble
		beam.Width1 = width[2] * wobble
	end
end

-- An area of rising ink at `position` (`radius` studs) this frame: call every frame while it shows (it stops the
-- frame after: its column fades and its particles finish). preset = ShotVfxConfig.Fields.
function Methods.Field(self: Self, key: string, position: Vector3, radius: number, color: Color3, preset: string)
	if self._destroyed or not finite(position) or type(radius) ~= "number" or radius ~= radius then
		return
	end
	local look = fieldPreset(preset)
	local field = self._fields[key]
	local start = false
	if field == nil then
		-- a field of this look and ink still fading out (a marker between two phases) comes back as it is
		for index, fading in self._fading do
			if fading.Preset == preset and fading.Color == color then -- (Color applies to its live particles)
				local last = #self._fading
				self._fading[index] = self._fading[last]
				self._fading[last] = nil
				field = fading
				break
			end
		end
		if field == nil then
			field = takeField(self, preset)
		end
		self._fields[key] = field :: Field
		start = true
	end
	local f = field :: Field
	f.Frame = self._frame
	f.Part.CFrame = CFrame.new(position)
	if f.Color ~= color then
		f.Color = color
		local inkColors = ShotVfx.inkSequence(color, CFG.ParticleColor)
		for _, emitter in f.Emitters do
			emitter.Color = inkColors
		end
		for index, beam in f.Beams do
			local white = look.Column.Beams[index].White
			beam.Color = ColorSequence.new(color:Lerp(WHITE, white), color:Lerp(WHITE, math.min(1, white + 0.25)))
		end
	end
	if math.abs(f.Radius - radius) > 0.01 then
		f.Radius = radius
		local ring = radius * look.RingAt
		local count = #f.Points - 1
		for index, point in f.Points do
			if index == 1 then
				point.Position = Vector3.zero
			else
				local angle = (index - 2) / count * math.pi * 2
				point.Position = Vector3.new(math.cos(angle) * ring, 0, math.sin(angle) * ring)
			end
		end
	end
	if start then
		f.Age = 0
		local countScale = self._tier.CountScale
		for index, emitter in f.Emitters do
			emitter.Rate = f.Rates[index] * countScale
			emitter.Enabled = true
		end
		for index, beam in f.Beams do
			beam.Transparency = ShotVfx.sequence(look.Column.Beams[index].Transparency)
			beam.Enabled = true
		end
	end
end

