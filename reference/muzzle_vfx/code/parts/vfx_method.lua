------------------------------------------------------------------------------------------------
-- (muzzle shot, 2026-10-11) a gun's muzzle shot riding its visible barrel
------------------------------------------------------------------------------------------------

local function newRig(self: Self): MuzzleRig
	local part = Instance.new("Part")
	part.Name = "InkMuzzleRig"
	configurePart(part)
	part.Transparency = 1
	local flash = Instance.new("Attachment")
	flash.Name = "Flash"
	flash.Parent = part
	local tip = Instance.new("Attachment")
	tip.Name = "StreakTip"
	tip.Parent = part
	local finish = Instance.new("Attachment")
	finish.Name = "StreakEnd"
	finish.Parent = part
	local streak = Instance.new("Beam")
	streak.Name = "InkStreak"
	streak.Attachment0 = tip
	streak.Attachment1 = finish
	streak.FaceCamera = true
	streak.Segments = 1
	streak.Texture = ""
	-- the charger ribbon's look = the round trail's (unlit, the paint's colour)
	streak.Brightness = BEAM.Brightness * PAINT.Scale
	streak.LightEmission = BEAM.LightEmission
	streak.LightInfluence = BEAM.LightInfluence
	streak.Enabled = false
	streak.Parent = part
	part.Parent = self._options.Parent
	return {
		Part = part,
		Flash = flash,
		Tip = tip,
		End = finish,
		Streak = streak,
		Emitters = {},
		Look = "",
		Barrel = nil,
		Base = nil,
		Local = CFrame.identity,
		Scale = 1,
		Age = 0,
		StreakAge = 0,
		StreakWidth = 0,
		DribbleAt = 0,
		Used = 0,
	}
end

local function poolRig(self: Self, rig: MuzzleRig)
	rig.Streak.Enabled = false
	rig.Barrel = nil
	rig.Base = nil
	rig.Part.CFrame = HIDDEN
	table.insert(self._rigPool, rig)
end

-- The rig following `barrel`: its live one, else a pooled one (built for `look` first), else a new one; past
-- MuzzleShot.MaxRigs the least recently fired barrel gives its rig up.
local function takeRig(self: Self, barrel: Attachment, look: string): MuzzleRig
	local live = self._rigs[barrel]
	if live ~= nil and live.Part.Parent ~= nil then
		return live
	elseif live ~= nil then
		self._rigs[barrel] = nil
		self._rigCount -= 1
	end
	if self._rigCount >= MUZZLE_SHOT.MaxRigs then
		local oldestKey: Attachment? = nil
		local oldest = math.huge
		for key, rig in self._rigs do
			if rig.Used < oldest then
				oldest = rig.Used
				oldestKey = key
			end
		end
		if oldestKey ~= nil then
			local taken = self._rigs[oldestKey :: Attachment]
			self._rigs[oldestKey :: Attachment] = nil
			if taken.Part.Parent ~= nil then
				for _, emitter in taken.Emitters do
					emitter:Clear() -- its last flash doesn't jump to the new barrel
				end
				taken.DribbleAt = 0
				self._rigs[barrel] = taken
				return taken
			end
			self._rigCount -= 1
		end
	end
	local rig: MuzzleRig? = nil
	for index, pooled in self._rigPool do
		if pooled.Look == look and pooled.Part.Parent ~= nil then
			rig = table.remove(self._rigPool, index)
			break
		end
	end
	while rig == nil and #self._rigPool > 0 do
		local pooled = table.remove(self._rigPool) :: MuzzleRig
		if pooled.Part.Parent ~= nil then
			rig = pooled
		end
	end
	local taken = rig or newRig(self)
	self._rigs[barrel] = taken
	self._rigCount += 1
	return taken
end

-- The rig's emitters in `color` at `scale` (rebuilt when its look changes: emitter Size / Color apply to live
-- particles), LockedToPart so the flash, spikes and ring ride the gun.
local function lookRig(self: Self, rig: MuzzleRig, color: Color3, scale: number, look: string)
	if rig.Look == look then
		return
	end
	for name, emitter in rig.Emitters do
		emitter:Destroy()
		rig.Emitters[name] = nil
	end
	for _, name in CFG.Sets.MuzzleShot do
		local spec = EMITTERS[name]
		if spec ~= nil then
			local emitter = buildEmitter(self, name, spec, color, scale)
			emitter.LockedToPart = true
			emitter.Parent = rig.Flash
			rig.Emitters[name] = emitter
		end
	end
	rig.Streak.Color = inkTrailColors(self, color)
	rig.Flash.Position = Vector3.new(0, MUZZLE_SHOT.FlashAhead * scale, 0)
	rig.Scale = scale
	rig.Look = look
end

local function emitRig(self: Self, rig: MuzzleRig, name: string, count: number): number
	local emitter = rig.Emitters[name]
	if emitter == nil or count <= 0 then
		return 0
	end
	emitter:Emit(count)
	self._stats.Emitted += count
	return count
end

-- Where a barrel's ink comes out: the part it rides, and the tip and the barrel's way out in that part's space. A known
-- gun (MuzzleShot.Tips, by its model's name) has its measured tip and its barrel GunYaw off the grip's -Z: the arsenal
-- guns sit yawed inside their models and Grip.Muzzle is ~0.3-0.5 studs beside their tips. Anything else is the
-- attachment itself, with no barrel axis (the shot's way is used).
function ShotVfx.barrelTip(barrel: Attachment): (BasePart?, Vector3, Vector3?)
	local part = barrel.Parent
	if part == nil or not part:IsA("BasePart") then
		return nil, barrel.WorldPosition, nil
	end
	local model = part.Parent
	local tip = if model ~= nil then (MUZZLE_SHOT.Tips :: { [string]: Vector3 })[model.Name] else nil
	if tip ~= nil then
		return part, tip, YAWED_BARREL
	end
	return part, barrel.Position, nil
end

-- The muzzle shot of one shot of `rounds` rounds leaving `origin` along `direction` out of `barrel` (the shooter's
-- visible gun tip; `big`: the charger's shot, a rocket). False when `barrel` can't be that shot's (gone, or further than
-- MuzzleShot.MaxGap from `origin`): the caller plays the Muzzle splash instead. True when it played or was too far
-- from the camera to draw.
function Methods.MuzzleShot(self: Self, barrel: Attachment, origin: Vector3, direction: Vector3, color: Color3, rounds: number?, big: boolean?): boolean
	if self._destroyed or typeof(barrel) ~= "Instance" or not barrel:IsA("Attachment") or barrel.Parent == nil then
		return false
	end
	if not finite(origin) or not finite(direction) or direction.Magnitude < 1e-3 then
		return false
	end
	local base, tipLocal, barrelLocal = ShotVfx.barrelTip(barrel)
	local baseFrame = if base ~= nil then base.CFrame else CFrame.identity
	local tip = baseFrame:PointToWorldSpace(tipLocal)
	if not finite(tip) or (tip - origin).Magnitude > MUZZLE_SHOT.MaxGap then
		return false
	end
	local tier = self._tier
	local distance = cameraDistance(self, tip)
	if distance > tier.MaxDistance then
		return true
	end
	local draws = tier.MuzzleShot
	-- over the frame's budget (a batch of bot shots) a shot draws only its flash
	local busy = self._muzzlesThisFrame >= tier.MaxImpactsPerFrame
	self._muzzlesThisFrame += 1
	local extra = math.max(0, math.floor((rounds or 1) + 0.5) - 1)
	local scale = if big == true then MUZZLE_SHOT.Big else math.min(MUZZLE_SHOT.Scale + extra * MUZZLE_SHOT.PerExtraRound, MUZZLE_SHOT.MaxScale)
	if self._options.Camera ~= nil and distance <= MUZZLE_SHOT.Near.Distance then
		scale *= MUZZLE_SHOT.Near.Scale -- first person: the view gun sits right under the camera
	end
	-- the flash, spikes and ring leave along the visible barrel; the streak reaches from the tip to the shot's path a
	-- little past it (the round's own line starts at the gameplay muzzle, off the visible gun)
	local shot = direction.Unit
	local ahead = math.max(0, (tip - origin):Dot(shot)) + MUZZLE_SHOT.Streak.Reach * scale
	local toward = origin + shot * ahead - tip
	local length = toward.Magnitude
	local path = if length > 1e-3 then toward / length else shot
	local axis = if barrelLocal ~= nil then baseFrame:VectorToWorldSpace(barrelLocal) else path
	local frame = orientedAt(tip, axis)
	local look = colorKey(color) .. "@" .. string.format("%.2f", scale)
	local rig = takeRig(self, barrel, look)
	lookRig(self, rig, color, scale, look)
	self._uses += 1
	rig.Used = self._uses
	rig.Barrel = barrel
	rig.Base = base
	rig.Local = baseFrame:ToObjectSpace(frame)
	rig.Age = 0
	rig.Part.CFrame = frame
	emitRig(self, rig, "MuzzleFlash", 1)
	if draws.Spikes and not busy then
		emitRig(self, rig, "MuzzleSpikes", ShotVfx.scaleCount(EMITTERS.MuzzleSpikes.EmitCount, tier.CountScale) + math.floor(extra / 2))
	end
	if draws.Ring and not busy then
		emitRig(self, rig, "MuzzleRing", 1)
	end
	if draws.Streak and not busy then
		local streak = MUZZLE_SHOT.Streak
		rig.Tip.Position = Vector3.zero
		rig.End.Position = frame:VectorToObjectSpace(path) * math.max(length, streak.MinLength * scale)
		rig.StreakAge = 0
		rig.StreakWidth = streak.Width * scale
		rig.Streak.Width0 = rig.StreakWidth
		rig.Streak.Width1 = rig.StreakWidth * streak.TailWidth
		rig.Streak.Transparency = beamTransparency(0)
		rig.Streak.Enabled = true
	end
	-- the round's ink mesh: globs spat along the shot, and now and then a drip falling off the barrel
	if not busy and tier.Blobs > 0 and distance <= tier.DripDistance then
		local globs = if big == true then MUZZLE_SHOT.BigGlobs else MUZZLE_SHOT.Globs + math.floor(extra / 3)
		local globLook: GlobLook = { Size = MUZZLE_SHOT.GlobSize, Speed = MUZZLE_SHOT.GlobSpeed, Spread = MUZZLE_SHOT.Spread }
		for _ = 1, globs do
			spawnBlob(self, tip, path, color, 1, nil, globLook)
		end
	end
	if not busy and draws.Dribble > 0 and self._clock >= rig.DribbleAt and self._rng:NextNumber() < draws.Dribble then
		if Methods.Drip(self, tip, axis * MUZZLE_SHOT.DribbleSpeed, color, MUZZLE_SHOT.DribbleWidth * scale, "Muzzle") then
			rig.DribbleAt = self._clock + MUZZLE_SHOT.DribbleEvery
		end
	end
	self._stats.MuzzleShots += 1
	return true
end

-- Rigs ride their barrels (BulkMoveTo with the rest), streaks thin and fade, a rig whose shot is done pools.
local function stepRigs(self: Self, step: number, parts: { BasePart }, cframes: { CFrame })
	for barrel, rig in self._rigs do
		rig.Age += step
		if rig.Age >= MUZZLE_SHOT.Hold then
			self._rigs[barrel] = nil
			self._rigCount -= 1
			poolRig(self, rig)
		else
			local base = rig.Base
			if base ~= nil and barrel.Parent ~= nil then
				local frame = base.CFrame * rig.Local
				if finite(frame.Position) then
					table.insert(parts, rig.Part)
					table.insert(cframes, frame)
				end
			end
			if rig.Streak.Enabled then
				rig.StreakAge += step
				local t = rig.StreakAge / MUZZLE_SHOT.Streak.Life
				if t >= 1 then
					rig.Streak.Enabled = false
				else
					rig.Streak.Transparency = beamTransparency(t * t)
					local w = rig.StreakWidth * (1 - MUZZLE_SHOT.Streak.Thin * t)
					rig.Streak.Width0 = w
					rig.Streak.Width1 = w * MUZZLE_SHOT.Streak.TailWidth
				end
			end
		end
	end
end

