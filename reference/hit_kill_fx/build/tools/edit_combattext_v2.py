"""tools/edit_combattext_v2.py (2026-10-28, hit markers, second pass): after/CombatTextScreen.lua -> v2/after/CombatTextScreen.lua.
The user, with the same reference video: "The damage indicators in the Gameplay that show, have it play on the right or
left on the players shoulder (See Video). Also make it so what when a player is shooting and damaging an enemy they'll
be able to see the total damage that continues to be added on. For example: Instead of it showing 20, 20, 20 it'll show
20, 40, 60 (See video)".
- Where: the Ink number sits beside the enemy's shoulder (CombatTextScreen.shoulderPlace): its right edge InkGap px left
  of the screen-left shoulder (the reference), or with DamageNumbers' Side attribute "Right" its left edge right of the
  other one; the other side where the box would leave the screen. The shoulders are ShoulderLift studs above the
  puppet's Chest attachment (SetLocate's point) and ShoulderOut studs out along the camera's right, so the spot follows
  the enemy's size on screen at any range (it was a fixed 34 px left of a point 2.6 studs over the chest).
- The running total: an enemy's number kept adding only while hits came within NumberHold (1 s), so a slower gun, a
  tapped pistol or a miss in between started it over (20, 20, 20). The Ink look keeps it for InkHold (2 s, longer than
  the RPG's 1.4 s between shots) after the latest hit, and a hit while it fades still adds on.
- The shards burst from the enemy's chest (a headshot's from its head) instead of CombatFeedback's Position (the
  victim's feet); without a live position, from the hit point as before.
Classic (Look = "Classic") is unchanged.
"""
import pathlib
here = pathlib.Path(__file__).resolve().parent.parent
src = (here / "after" / "CombatTextScreen.lua").read_text()

def sub(old, new, count=1):
    global src
    n = src.count(old)
    assert n == count, (n, old[:90])
    src = src.replace(old, new)

# 1. the header: the second pass
sub("""	                  long teardrop) burst out of the hit point: Shards.Body / Head / Kill = 3 / 4 / 5 of growing
	                  length, flying out and fading in 0.2-0.3 s.
""", """	                  long teardrop) burst out of the hit point: Shards.Body / Head / Kill = 3 / 4 / 5 of growing
	                  length, flying out and fading in 0.2-0.3 s.
	                  (2026-10-28, second pass, the user: "have it play on the right or left on the players shoulder"
	                  and "Instead of it showing 20, 20, 20 it'll show 20, 40, 60") The Ink number sits beside the
	                  enemy's shoulder (shoulderPlace: the screen-left one like the reference, or DamageNumbers' Side
	                  attribute "Right"; the other side where it would leave the screen), keeps the enemy's running
	                  total for InkHold seconds after the latest hit (a hit while it fades still adds on), and the
	                  shards burst from the enemy's chest (a headshot's from its head).
""")

# 2. a number remembers the side it was drawn on
sub("""	Shown: number,
	CountFrom: number,
	CountAt: number,
}
""", """	Shown: number,
	CountFrom: number,
	CountAt: number,
	Side: string, -- (2026-10-28, second pass) the shoulder it sits beside: "Left" / "Right"
	Chest: Vector3?, -- (second pass) where the enemy's chest was last seen: the number stays there once its puppet goes
}
""")

# 3. where the latest shards burst from
sub("""	_shardLast: string?,
""", """	_shardLast: string?,
	_shardFrom: string?, -- (2026-10-28, second pass) "Chest" / "Head" / "Hit" (the hit point: no live position)
""")

# 4. the constants
sub("""CombatTextScreen.InkOffset = Vector2.new(-34, 6) -- px at 1080p: the number's right edge this far left of the head
""", """CombatTextScreen.InkOffset = Vector2.new(-34, 6) -- px at 1080p: the number's right edge this far left of the hit point (no live position)
""")
sub("""CombatTextScreen.InkKillOut = 0.15 -- ... and fades
""", """CombatTextScreen.InkKillOut = 0.15 -- ... and fades
-- (2026-10-28, second pass) beside the shoulder, and the running total
CombatTextScreen.InkHold = 2.0 -- s an enemy's number keeps its running total after the latest hit, then fades (NumberFade)
CombatTextScreen.ShoulderLift = 0.6 -- studs above the puppet's Chest attachment: the top of the shoulders (a kid puppet: arm top 0.38, torso top 0.71)
CombatTextScreen.ShoulderOut = 1.2 -- studs out from the body's middle, along the camera's right: the upper arm's outer edge (a kid puppet: 1.05-1.32)
CombatTextScreen.InkGap = 4 -- px at 1080p between the shoulder and the number's edge
CombatTextScreen.HeadCentre = 1.1 -- studs above the Chest attachment: the head's centre (a kid puppet: 1.10), where a headshot's shards burst
""")

# 5. the constructor
sub("""		_shardLast = nil,
""", """		_shardLast = nil,
		_shardFrom = nil,
""")

# 6. a new number
sub("""		CountFrom = 0,
		CountAt = -math.huge,
	}
	table.insert(self._numbers, number)
""", """		CountFrom = 0,
		CountAt = -math.huge,
		Side = "Left",
		Chest = nil,
	}
	table.insert(self._numbers, number)
""")

# 7. takeNumber: the look's hold
sub("""local function takeNumber(self: CombatTextScreen, victimId: number?): (Number?, boolean)
	-- the enemy's number while it still counts (not splatted, not fading)
	if victimId ~= nil then
		for _, number in self._numbers do
			if number.Active and number.VictimId == victimId and not number.Killed
				and self._now - number.LastHit < CombatTextScreen.NumberHold then
""", """local function takeNumber(self: CombatTextScreen, victimId: number?, hold: number): (Number?, boolean)
	-- the enemy's number while it still counts: not splatted, and its latest hit less than `hold` ago (Classic:
	-- NumberHold, so not fading; (2026-10-28, second pass) the Ink look: InkHold plus the fade, so a hit while it fades
	-- still adds on)
	if victimId ~= nil then
		for _, number in self._numbers do
			if number.Active and number.VictimId == victimId and not number.Killed
				and self._now - number.LastHit < hold then
""")

# 8. sideOf, after lookOf
sub("""	if look ~= "Classic" and self._styles.Ink ~= nil then
		return "Ink"
	end
	return "Classic"
end
""", """	if look ~= "Classic" and self._styles.Ink ~= nil then
		return "Ink"
	end
	return "Classic"
end

-- (2026-10-28, second pass) the shoulder the Ink numbers take: DamageNumbers' Side attribute "Right", else "Left" (the
-- reference video's side)
local function sideOf(self: CombatTextScreen): string
	local holder = self._holder
	return if holder ~= nil and holder:GetAttribute("Side") == "Right" then "Right" else "Left"
end
""")

# 9. shardOrigin, before OnHit's doc comment
sub("""--[[
	A hit by the viewer (CombatFeedback): `damage` adds into the enemy's number; zone "Head" = a critical hit (gold);
""", """-- (2026-10-28, second pass) where a hit marker's shards burst: the enemy's chest (its Chest attachment, SetLocate), a
-- headshot's at its head (HeadCentre above); without a live position the hit point (CombatFeedback's: the victim's feet)
local function shardOrigin(self: CombatTextScreen, victimId: number?, kind: string, world: Vector3?): Vector3?
	local locate = self._locate
	if locate ~= nil and victimId ~= nil then
		local ok, chest = pcall(locate, victimId :: number)
		if ok and typeof(chest) == "Vector3" then
			self._shardFrom = if kind == "Head" then "Head" else "Chest"
			return if kind == "Head" then chest + Vector3.new(0, CombatTextScreen.HeadCentre, 0) else chest
		end
	end
	self._shardFrom = "Hit"
	return world
end

--[[
	A hit by the viewer (CombatFeedback): `damage` adds into the enemy's number; zone "Head" = a critical hit (gold);
""")

# 10. OnHit: the look's hold; the side; the shards' origin
sub("""	(2026-10-28) The Ink look: every hit red (InkHit), and ink shards out of `world` (lookOf).
]]
""", """	(2026-10-28) The Ink look: every hit red (InkHit), and ink shards out of `world` (lookOf). (Second pass) It keeps the
	enemy's running total for InkHold s after the latest hit; the shards burst from the enemy's chest (shardOrigin).
]]
""")
sub("""	self._now = now
	local number, fresh = takeNumber(self, victimId)
	if number == nil then
		return
	end
	self._hits += 1
	local look = lookOf(self)
	if fresh then
""", """	self._now = now
	local look = lookOf(self)
	local hold = if look == "Ink" then CombatTextScreen.InkHold + CombatTextScreen.NumberFade else CombatTextScreen.NumberHold
	local number, fresh = takeNumber(self, victimId, hold)
	if number == nil then
		return
	end
	self._hits += 1
	if fresh then
""")
sub("""		number.Offset = Vector2.new(self._jitter:NextNumber(-6, 6), self._jitter:NextNumber(-6, 6))
		number.Frame.Visible = false -- placed by the next Step
""", """		number.Offset = Vector2.new(self._jitter:NextNumber(-6, 6), self._jitter:NextNumber(-6, 6))
		number.Side = sideOf(self)
		number.Chest = nil
		number.Frame.Visible = false -- placed by the next Step
""")
sub("""		spawnShards(self, world, if killed then "Kill" elseif zone == "Head" then "Head" else "Body", now)
		return
""", """		local kind = if killed then "Kill" elseif zone == "Head" then "Head" else "Body"
		spawnShards(self, shardOrigin(self, victimId, kind, world), kind, now)
		return
""")

# 11. shoulderPlace, after screenPoint
sub("""	local projected, onScreen = camera:WorldToViewportPoint(world :: Vector3)
	if onScreen and projected.Z > 0 then
		return Vector2.new(projected.X, projected.Y)
	end
	return nil
end
""", """	local projected, onScreen = camera:WorldToViewportPoint(world :: Vector3)
	if onScreen and projected.Z > 0 then
		return Vector2.new(projected.X, projected.Y)
	end
	return nil
end

--[[
	(2026-10-28, second pass; the user: "have it play on the right or left on the players shoulder (See Video)") Where
	an Ink number goes beside an enemy. `chest` = its Chest attachment (world), `width` = the number's drawn width (px),
	`k` = px per 1080p px. The shoulders are ShoulderLift studs above the chest and ShoulderOut studs out along the
	camera's right (flattened), so the spot follows the enemy's size on screen at any range. Side "Left" (the
	reference): the number's right edge InkGap px left of the screen-left shoulder, centred on the shoulder line;
	"Right": its left edge InkGap px right of the other shoulder. Where that box would leave the screen (or its
	shoulder is off it) the other side is used. Returns the box's centre (viewport px) and the side used; nil when
	neither shoulder is on screen.
]]
function CombatTextScreen.shoulderPlace(camera: Camera, chest: Vector3, side: string, width: number, k: number): (Vector2?, string)
	local across = camera.CFrame.RightVector
	across = Vector3.new(across.X, 0, across.Z)
	across = if across.Magnitude > 1e-3 then across.Unit else Vector3.xAxis
	local line = chest + Vector3.new(0, CombatTextScreen.ShoulderLift, 0)
	local gap = CombatTextScreen.InkGap * k
	local view = camera.ViewportSize
	local function box(which: string): Vector2?
		local sign = if which == "Right" then 1 else -1
		local point = screenPoint(line + across * (sign * CombatTextScreen.ShoulderOut), camera)
		if point == nil then
			return nil
		end
		return Vector2.new((point :: Vector2).X + sign * (gap + width / 2), (point :: Vector2).Y)
	end
	local function fits(centre: Vector2?): boolean
		return centre ~= nil and (centre :: Vector2).X - width / 2 >= 0 and (centre :: Vector2).X + width / 2 <= view.X
	end
	local first = if side == "Right" then "Right" else "Left"
	local second = if first == "Right" then "Left" else "Right"
	local a, b = box(first), box(second)
	if fits(a) or (a ~= nil and not fits(b)) then
		return a, first
	end
	if b ~= nil then
		return b, second
	end
	return nil, first
end
""")

# 12. stepInkNumber: the doc, the chest, InkHold, the shoulder
sub("""	(x1.3, the splatting one x1.5) while it counts up to the new total in InkCount; it sits left of the enemy's head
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
""", """	(x1.3, the splatting one x1.5) while it counts up to the new total in InkCount. The splatting hit: it holds
	InkKillHold, shrinks to InkKillSmall in InkKillShrink, lingers InkKillLinger and fades in InkKillOut.
	(Second pass) It sits beside the enemy's shoulder (shoulderPlace, the side from DamageNumbers' Side), its edge
	pinned as it pops; without a live position (a preview, a spec) left of the hit point (InkOffset). Without a new
	hit for InkHold it fades (NumberFade).
]]
local function stepInkNumber(self: CombatTextScreen, number: Number, camera: Camera?, now: number)
	local chest: Vector3? = nil
	local locate = self._locate
	if locate ~= nil and number.VictimId ~= nil then
		local ok, position = pcall(locate, number.VictimId :: number)
		if ok and typeof(position) == "Vector3" then
			chest = position
			number.Chest = position
		end
	end
	-- the splatted enemy's puppet goes (or it can't be found for a moment): stay where its chest was last seen
	chest = chest or number.Chest
""")
sub("""		local idle = now - number.LastHit - CombatTextScreen.NumberHold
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
""", """		local idle = now - number.LastHit - CombatTextScreen.InkHold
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
	if holder == nil or camera == nil then
		number.Frame.Visible = false
		return
	end
	local k = math.max(self._root.AbsoluteSize.Y, 1) / 1080
	local size = if UiFx.IsReducedMotion() then 1 else scale
	local width = (holder :: GuiObject).AbsoluteSize.X * number.Frame.Size.X.Scale * size -- as drawn: the edge stays put
	local centre: Vector2? = nil
	if chest ~= nil then
		local placed, side = CombatTextScreen.shoulderPlace(camera :: Camera, chest :: Vector3, sideOf(self), width, k)
		centre = placed
		number.Side = side
	else
		local point = screenPoint(number.World, camera)
		if point ~= nil then
			centre = (point :: Vector2) + CombatTextScreen.InkOffset * k - Vector2.new(width / 2, 0)
		end
		number.Side = "Left"
	end
	if centre == nil then
		number.Frame.Visible = false
		return
	end
	local at = (centre :: Vector2) - (holder :: GuiObject).AbsolutePosition + (number.Offset - Vector2.new(0, rise)) * k
	number.Frame.Position = UDim2.fromOffset(at.X, at.Y)
	number.Frame.Visible = true
	number.Scale.Scale = size
	fade(number.Faders, 1 - alpha)
end
""")

# 13. Inspect: the sides, the shards' origin
sub("""	for _, number in self._numbers do
		if number.Active then
			table.insert(scales, math.round(number.Scale.Scale * 1000) / 1000)
		end
	end
""", """	local sides: { string } = {} -- (2026-10-28, second pass)
	for _, number in self._numbers do
		if number.Active then
			table.insert(scales, math.round(number.Scale.Scale * 1000) / 1000)
			table.insert(sides, number.Side)
		end
	end
""")
sub("""		ShardLast = self._shardLast,
		Spike = self._spike ~= nil,
""", """		ShardLast = self._shardLast,
		Spike = self._spike ~= nil,
		-- (2026-10-28, second pass) the shoulder each number sits beside, where the latest shards burst from
		NumberSides = sides,
		ShardFrom = self._shardFrom,
""")

out = here / "v2" / "after" / "CombatTextScreen.lua"
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(src)
print("wrote", out, len(src.encode()))
