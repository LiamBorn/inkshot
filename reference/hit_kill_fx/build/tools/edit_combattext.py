"""tools/edit_combattext.py (2026-10-28, hit markers): pull/CombatTextScreen.lua -> after/CombatTextScreen.lua.
The "Ink" look of the damage numbers (the user's reference video 2, reference/hit_kill_fx/video_ref): every hit red
(DamageNumbers.InkHit, the game's FredokaOne), the number left of the enemy's head, a bigger pop and punch, a quick count
up to the new total, and the splatting hit's finish (hold, shrink to 60 %, linger, fade); ink shards (DamageNumbers.Spike)
burst out of the hit point: 3 on a body hit, 4 on a head hit, 5 long ones on the splat. DamageNumbers' Look attribute
"Classic" (or a template without InkHit) keeps the 2026-10-07 white / gold / red numbers (the rollback).
"""
import pathlib
here = pathlib.Path(__file__).resolve().parent.parent
src = (here / "pull" / "CombatTextScreen.lua").read_text()

def sub(old, new, count=1):
    global src
    n = src.count(old)
    assert n == count, (n, old[:90])
    src = src.replace(old, new)

sub("""	                  NumberHold seconds fades out (the user's reference video 1). Blocked hits show nothing.
""", """	                  NumberHold seconds fades out (the user's reference video 1). Blocked hits show nothing.
	                  (2026-10-28, the user: "Change the hit markers to look like this video, make sure it matches the
	                  same font as what's in the game"; reference/hit_kill_fx, record build/CHANGES.md) The "Ink" look,
	                  when the template has InkHit and DamageNumbers' Look attribute isn't "Classic": every hit draws
	                  in InkHit (red, FredokaOne like the rest of the game, a dark maroon edge and shadow, tilted like
	                  the reference's italics); the number sits left of the enemy's head (InkOffset), pops in bigger
	                  (x0.55 -> 1.35 -> 1), every hit punches it (x1.3; the splat x1.5) while it counts up to the new
	                  total (InkCount); the splatting hit holds InkKillHold, shrinks to InkKillSmall, lingers
	                  InkKillLinger and fades. Ink shards (the reference's red slashes, as ink: DamageNumbers.Spike, a
	                  long teardrop) burst out of the hit point: Shards.Body / Head / Kill = 3 / 4 / 5 of growing
	                  length, flying out and fading in 0.2-0.3 s.
""")

sub("""type Style = "White" | "Gold" | "Red"
""", """type Style = "White" | "Gold" | "Red" | "Ink"
""")

sub("""	Offset: Vector2,
	Active: boolean,
}

type Fader = { Instance: Instance, Property: string, Base: number }
""", """	Offset: Vector2,
	Active: boolean,
	-- (2026-10-28, Ink look) the count up to Total: what is written, and where the running count started
	Shown: number,
	CountFrom: number,
	CountAt: number,
}

-- (2026-10-28, Ink look) one ink shard of a hit marker
type Shard = {
	Image: ImageLabel,
	World: Vector3?, -- the hit point (nil: the screen's centre)
	Angle: number, -- degrees: the way it flies
	Length: number, -- design px at 1080p
	Born: number,
	Life: number,
	Kind: string,
	Base: number, -- the template's ImageTransparency
	Active: boolean,
}

type Fader = { Instance: Instance, Property: string, Base: number }
""")

sub("""	_feedEnabled: boolean, -- (2026-10-16) SetPointsFeedEnabled (the module's PointsFeedOnHudNew attribute overrides false)
	_feedSkipped: number, -- splats / assists the switched-off feed didn't draw
}
""", """	_feedEnabled: boolean, -- (2026-10-16) SetPointsFeedEnabled (the module's PointsFeedOnHudNew attribute overrides false)
	_feedSkipped: number, -- splats / assists the switched-off feed didn't draw
	_spike: ImageLabel?, -- (2026-10-28) the Ink look's shard picture (DamageNumbers.Spike)
	_shards: { Shard },
	_shardLast: string?,
}
""")

sub("""local NUMBER_OFFSET = Vector2.new(46, -16) -- px at 1080p: right of the head, like the reference
local STYLE_TEMPLATES: { [Style]: string } = { White = "WhiteHit", Gold = "GoldHit", Red = "RedHit" }
""", """local NUMBER_OFFSET = Vector2.new(46, -16) -- px at 1080p: right of the head, like the reference
local STYLE_TEMPLATES: { [Style]: string } = { White = "WhiteHit", Gold = "GoldHit", Red = "RedHit", Ink = "InkHit" }
-- (2026-10-28) the Ink look (reference video 2)
CombatTextScreen.InkOffset = Vector2.new(-34, 6) -- px at 1080p: the number's right edge this far left of the head
CombatTextScreen.InkCount = 0.08 -- s the number counts up to a new total
CombatTextScreen.InkKillHold = 0.35 -- s the splatted enemy's number holds ...
CombatTextScreen.InkKillShrink = 0.1 -- ... shrinks ...
CombatTextScreen.InkKillSmall = 0.6 -- ... to this size ...
CombatTextScreen.InkKillLinger = 0.45 -- ... lingers ...
CombatTextScreen.InkKillOut = 0.15 -- ... and fades
CombatTextScreen.ShardPool = 24
CombatTextScreen.Shards = table.freeze({
	Body = table.freeze({ Count = 3, Length = { 30, 36 }, Life = 0.2 }),
	Head = table.freeze({ Count = 4, Length = { 40, 48 }, Life = 0.24 }),
	Kill = table.freeze({ Count = 5, Length = { 60, 74 }, Life = 0.3 }),
})
local SHARD_START = 7 -- design px from the hit point where a shard's point starts
local SHARD_TRAVEL = 0.55 -- of its length it flies out ...
local SHARD_OUT = 0.12 -- ... in this many s
local SHARD_FADE = 0.1 -- s it fades at the end of its life
local SHARD_ASPECT = 40 / 128 -- the spike picture's height / width
""")

# new(): the spike template + the fields
sub("""	local fallback = styles.White or styles.Gold or styles.Red
	if fallback ~= nil then
		styles.White = styles.White or fallback
		styles.Gold = styles.Gold or styles.White
		styles.Red = styles.Red or styles.White
	end
""", """	local fallback = styles.White or styles.Gold or styles.Red
	if fallback ~= nil then
		styles.White = styles.White or fallback
		styles.Gold = styles.Gold or styles.White
		styles.Red = styles.Red or styles.White
	end
	-- (2026-10-28) the Ink look's shard picture (hidden template)
	local spikeNode = if holder ~= nil then holder:FindFirstChild("Spike") else nil
	local spike = if spikeNode ~= nil and spikeNode:IsA("ImageLabel") then spikeNode else nil
	if spike ~= nil then
		spike.Visible = false
	end
""")

sub("""		_feedEnabled = true,
		_feedSkipped = 0,
	} :: Fields, CombatTextScreen)
""", """		_feedEnabled = true,
		_feedSkipped = 0,
		_spike = spike,
		_shards = {},
		_shardLast = nil,
	} :: Fields, CombatTextScreen)
""")

# the Number's new fields
sub("""		Offset = Vector2.zero,
		Active = false,
	}
	table.insert(self._numbers, number)
""", """		Offset = Vector2.zero,
		Active = false,
		Shown = 0,
		CountFrom = 0,
		CountAt = -math.huge,
	}
	table.insert(self._numbers, number)
""")

# lookOf + shards helpers, before OnHit's doc comment
sub("""--[[
	A hit by the viewer (CombatFeedback): `damage` adds into the enemy's number; zone "Head" = a critical hit (gold);
	`killed` = the hit that splats (red). `world` = the hit point (used when the enemy can't be located).
]]
""", """-- (2026-10-28) the numbers' look: "Ink" (reference video 2) when the template has InkHit and DamageNumbers' Look
-- attribute isn't "Classic"; else "Classic" (the 2026-10-07 white / gold / red)
local function lookOf(self: CombatTextScreen): string
	local holder = self._holder
	local look = if holder ~= nil then holder:GetAttribute("Look") else nil
	if look ~= "Classic" and self._styles.Ink ~= nil then
		return "Ink"
	end
	return "Classic"
end

-- (2026-10-28) a free shard (a copy of DamageNumbers.Spike), else the oldest once the pool is full
local function takeShard(self: CombatTextScreen): Shard?
	for _, shard in self._shards do
		if not shard.Active then
			return shard
		end
	end
	local template, holder = self._spike, self._holder
	if template == nil or holder == nil then
		return nil
	end
	if #self._shards >= CombatTextScreen.ShardPool then
		local oldest: Shard? = nil
		for _, shard in self._shards do
			if oldest == nil or shard.Born < (oldest :: Shard).Born then
				oldest = shard
			end
		end
		return oldest
	end
	local image = (template :: ImageLabel):Clone()
	image.Name = "Shard" .. (#self._shards + 1)
	image.Archivable = false
	image.Visible = false
	image.Parent = holder
	local shard: Shard = {
		Image = image,
		World = nil,
		Angle = 0,
		Length = 0,
		Born = 0,
		Life = 0,
		Kind = "Body",
		Base = (template :: ImageLabel).ImageTransparency,
		Active = false,
	}
	table.insert(self._shards, shard)
	return shard
end

-- (2026-10-28) a hit marker: Shards[kind].Count shards out of the hit point, evenly round with a little jitter
local function spawnShards(self: CombatTextScreen, world: Vector3?, kind: string, now: number)
	local spec = (CombatTextScreen.Shards :: any)[kind] or CombatTextScreen.Shards.Body
	local base = self._jitter:NextNumber(0, 360)
	for index = 1, spec.Count do
		local shard = takeShard(self)
		if shard == nil then
			return
		end
		shard.Active = true
		shard.World = world
		shard.Angle = base + (index - 1) * 360 / spec.Count + self._jitter:NextNumber(-16, 16)
		shard.Length = self._jitter:NextNumber(spec.Length[1], spec.Length[2])
		shard.Born = now
		shard.Life = spec.Life
		shard.Kind = kind
	end
	self._shardLast = kind
end

--[[
	A hit by the viewer (CombatFeedback): `damage` adds into the enemy's number; zone "Head" = a critical hit (gold);
	`killed` = the hit that splats (red). `world` = the hit point (used when the enemy can't be located).
	(2026-10-28) The Ink look: every hit red (InkHit), and ink shards out of `world` (lookOf).
]]
""")

sub("""	self._hits += 1
	if fresh then
		number.Active = true
		number.VictimId = victimId
		number.Total = 0
		number.Born = now
		number.Killed = false
""", """	self._hits += 1
	local look = lookOf(self)
	if fresh then
		number.Active = true
		number.VictimId = victimId
		number.Total = 0
		number.Shown = 0
		number.Born = now
		number.Killed = false
""")

sub("""	number.World = world or number.World
	number.Total += damage
	number.LastHit = now
""", """	number.World = world or number.World
	number.CountFrom = number.Shown -- (2026-10-28) the Ink look counts up from what it shows
	number.CountAt = now
	number.Total += damage
	number.LastHit = now
""")

sub("""	applyStyle(self, number, if killed then "Red" elseif zone == "Head" then "Gold" else "White")
	setNumberText(self, number, Format.thousands(math.floor(number.Total + 0.5)))
end
""", """	if look == "Ink" then
		-- (2026-10-28) every hit red; the count up and the text are Step's; the hit marker's shards
		applyStyle(self, number, "Ink")
		if fresh then
			setNumberText(self, number, "0")
		end
		spawnShards(self, world, if killed then "Kill" elseif zone == "Head" then "Head" else "Body", now)
		return
	end
	applyStyle(self, number, if killed then "Red" elseif zone == "Head" then "Gold" else "White")
	setNumberText(self, number, Format.thousands(math.floor(number.Total + 0.5)))
	number.Shown = number.Total
end

-- (2026-10-28) a world point on screen (viewport px), else nil; without a point, the screen's centre
local function screenPoint(world: Vector3?, camera: Camera?): Vector2?
	if camera == nil then
		return nil
	end
	if world == nil then
		return camera.ViewportSize / 2
	end
	local projected, onScreen = camera:WorldToViewportPoint(world :: Vector3)
	if onScreen and projected.Z > 0 then
		return Vector2.new(projected.X, projected.Y)
	end
	return nil
end

--[[
	(2026-10-28) The Ink look's number (reference video 2): it pops in (x0.55 -> 1.35 -> 1) and every later hit punches it
	(x1.3, the splatting one x1.5) while it counts up to the new total in InkCount; it sits left of the enemy's head
	(its right edge InkOffset away). The splatting hit: it holds InkKillHold, shrinks to InkKillSmall in InkKillShrink,
	lingers InkKillLinger and fades in InkKillOut. Without a new hit for NumberHold it fades (NumberFade), as before.
]]
local function stepInkNumber(self: CombatTextScreen, number: Number, camera: Camera?, now: number)
	local world = number.World
	local locate = self._locate
	if locate ~= nil and number.VictimId ~= nil then
		local ok, position = pcall(locate, number.VictimId :: number)
		if ok and typeof(position) == "Vector3" then
			world = position + Vector3.new(0, CombatTextScreen.HeadLift, 0)
		end
	end
	local cu = math.clamp((now - number.CountAt) / CombatTextScreen.InkCount, 0, 1)
	local shown = math.floor(number.CountFrom + (number.Total - number.CountFrom) * easeOut(cu) + 0.5)
	if shown ~= number.Shown or Ui.getText(number.Frame) == "0" then
		number.Shown = shown
		setNumberText(self, number, Format.thousands(shown))
	end
	local alpha, scale, rise = 1, 1, 0
	local age = now - number.Born
	if age < 0.06 then
		scale = 0.55 + (1.35 - 0.55) * (age / 0.06)
	elseif age < 0.18 then
		scale = 1.35 - 0.35 * easeOut((age - 0.06) / 0.12)
	end
	local punch = now - number.PunchAt
	local strength = if number.Killed then 0.5 else 0.3
	if punch >= 0 and punch < 0.14 then
		local u = 1 - punch / 0.14
		scale = math.max(scale, 1 + strength * u * u)
	end
	if number.Killed then
		local after = now - number.KilledAt - CombatTextScreen.InkKillHold
		if after > 0 then
			local shrink = math.clamp(after / CombatTextScreen.InkKillShrink, 0, 1)
			scale *= 1 + (CombatTextScreen.InkKillSmall - 1) * easeOut(shrink)
			local outAt = CombatTextScreen.InkKillShrink + CombatTextScreen.InkKillLinger
			if after > outAt then
				local u = (after - outAt) / CombatTextScreen.InkKillOut
				if u >= 1 then
					number.Active = false
					number.Frame.Visible = false
					return
				end
				alpha = 1 - u
			end
		end
	else
		local idle = now - number.LastHit - CombatTextScreen.NumberHold
		if idle > 0 then
			local u = idle / CombatTextScreen.NumberFade
			if u >= 1 then
				number.Active = false
				number.Frame.Visible = false
				return
			end
			alpha = 1 - u
			rise = 14 * u
		end
	end
	local holder = self._holder
	local point = screenPoint(world, camera)
	if point == nil or holder == nil then
		number.Frame.Visible = false
		return
	end
	local k = math.max(self._root.AbsoluteSize.Y, 1) / 1080
	local width = (holder :: GuiObject).AbsoluteSize.X * number.Frame.Size.X.Scale
	local at = (point :: Vector2) - (holder :: GuiObject).AbsolutePosition
		+ (CombatTextScreen.InkOffset + number.Offset - Vector2.new(0, rise)) * k
		- Vector2.new(width / 2, 0)
	number.Frame.Position = UDim2.fromOffset(at.X, at.Y)
	number.Frame.Visible = true
	number.Scale.Scale = if UiFx.IsReducedMotion() then 1 else scale
	fade(number.Faders, 1 - alpha)
end

-- (2026-10-28) the shards: out of their hit point (re-projected every frame), growing, then fading at the end
local function stepShards(self: CombatTextScreen, camera: Camera?, now: number)
	local holder = self._holder
	local k = math.max(self._root.AbsoluteSize.Y, 1) / 1080
	local reduced = UiFx.IsReducedMotion()
	for _, shard in self._shards do
		if shard.Active then
			local image = shard.Image
			local age = now - shard.Born
			if age >= shard.Life then
				shard.Active = false
				image.Visible = false
				continue
			end
			local point = if age >= 0 then screenPoint(shard.World, camera) else nil
			if point == nil or holder == nil then
				image.Visible = false
				continue
			end
			local fly = if reduced then 1 else easeOut(math.clamp(age / SHARD_OUT, 0, 1))
			local grow = if reduced then 1 else 0.5 + 0.5 * math.clamp(age / 0.05, 0, 1)
			local length = shard.Length * grow
			local r = SHARD_START + shard.Length * SHARD_TRAVEL * fly
			local rad = math.rad(shard.Angle)
			local centre = (point :: Vector2) + Vector2.new(math.cos(rad), math.sin(rad)) * (r + length / 2) * k
			local at = centre - (holder :: GuiObject).AbsolutePosition
			image.Position = UDim2.fromOffset(at.X, at.Y)
			image.Size = UDim2.fromOffset(length * k, length * SHARD_ASPECT * k)
			image.Rotation = shard.Angle
			local fadeAt = shard.Life - SHARD_FADE
			local alpha = if age > fadeAt then 1 - (age - fadeAt) / SHARD_FADE else 1
			image.ImageTransparency = shard.Base + (1 - shard.Base) * (1 - alpha)
			image.Visible = true
		end
	end
end
""")

# stepNumber: the Ink look has its own motion and spot
sub("""local function stepNumber(self: CombatTextScreen, number: Number, camera: Camera?, now: number)
	local world = number.World
""", """local function stepNumber(self: CombatTextScreen, number: Number, camera: Camera?, now: number)
	if number.Style == "Ink" then
		stepInkNumber(self, number, camera, now) -- (2026-10-28)
		return
	end
	local world = number.World
""")

# Step / Reset / Inspect
sub("""	for _, number in self._numbers do
		if number.Active then
			stepNumber(self, number, frame.Camera, now)
		end
	end
	local feed = self._feed
	if feed ~= nil then
		stepLayout(feed, frame)
""", """	for _, number in self._numbers do
		if number.Active then
			stepNumber(self, number, frame.Camera, now)
		end
	end
	stepShards(self, frame.Camera, now) -- (2026-10-28)
	local feed = self._feed
	if feed ~= nil then
		stepLayout(feed, frame)
""")

sub("""	for _, number in self._numbers do
		number.Active = false
		number.Frame.Visible = false
	end
	local feed = self._feed
	if feed ~= nil then
		releaseAll(feed)
""", """	for _, number in self._numbers do
		number.Active = false
		number.Frame.Visible = false
	end
	for _, shard in self._shards do
		shard.Active = false
		shard.Image.Visible = false
	end
	local feed = self._feed
	if feed ~= nil then
		releaseAll(feed)
""")

sub("""	for _, number in self._numbers do
		if number.Active then
			active += 1
			table.insert(numbers, Ui.getText(number.Frame) .. ":" .. number.Style)
		end
	end
""", """	for _, number in self._numbers do
		if number.Active then
			active += 1
			-- (2026-10-28) the total (the Ink look's label counts up to it over a few frames)
			table.insert(numbers, Format.thousands(math.floor(number.Total + 0.5)) .. ":" .. number.Style)
		end
	end
	local shards, scales = 0, {}
	for _, shard in self._shards do
		if shard.Active then
			shards += 1
		end
	end
	for _, number in self._numbers do
		if number.Active then
			table.insert(scales, math.round(number.Scale.Scale * 1000) / 1000)
		end
	end
""")

sub("""	return {
		Hits = self._hits,
		Kills = self._kills,
		Assists = self._assists,
		ActiveNumbers = active,
		Numbers = numbers,
""", """	return {
		Hits = self._hits,
		Kills = self._kills,
		Assists = self._assists,
		ActiveNumbers = active,
		Numbers = numbers,
		-- (2026-10-28) the Ink look and its hit markers
		Look = lookOf(self),
		NumberScales = scales,
		Shards = shards,
		ShardLast = self._shardLast,
		Spike = self._spike ~= nil,
""")

out = here / "after" / "CombatTextScreen.lua"
out.write_text(src)
b = out.read_bytes(); h = 0
for c in b: h = (h * 31 + c) % 4294967296
print("after/CombatTextScreen.lua", len(b), h)
