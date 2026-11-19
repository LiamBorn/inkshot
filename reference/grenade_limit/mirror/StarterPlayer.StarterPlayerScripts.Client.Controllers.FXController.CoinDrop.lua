--!strict
--[[
	CoinDrop — the coins a splat drops for the KILLER (gameplay VFX polish, 2026-10-07). It copies the
	user's reference video, measured frame by frame (reference/coin_drop/CHANGES.md):

	  * burst: a gold flare pops at the victim's chest and the coins fountain out of it, one after the
	    other, at even angles around the body, spinning, each drawing a short gold trail,
	  * landing: they bounce once or twice on the map, then hover over the ground, bobbing and spinning;
	    (2026-10-08, user request: "coins that splat on the ground") each coin's first landing leaves a gold
	    splat on the ground (a decal that pops in, holds and fades; OnLand lets FXController add droplets)
	    and every impact squashes the coin flat for a moment,
	  * (2026-10-08, user request: "bonus coins for headshot and dominating kills") the pieces a splat's
	    bonuses earn (KillRewards: Headshot, Dominating!) leave as a second fountain just after the others:
	    higher, a little bigger, with their own flare (Spawn's `bonus`, CFG.Launch.Bonus),
	  * magnet: once the killer comes within MagnetRadius (after PickupDelay, so the arc plays first)
	    each coin hops and homes into the killer's body, accelerating, with a wider trail; it is
	    collected on reaching the body (OnCollect: the pickup sparkle and a coin tick rising in pitch),
	  * coins nobody fetched within Linger seconds fly to the killer anyway (within AutoCollectRange);
	    with the killer dead or too far they fade out where they are.

	Visual only: the coins stand for the coins the server already pays at the end of the match for the
	splat (KillRewards: PerSplat + a head-hit bonus) or, since 2026-10-08, for an assist (PerAssist);
	FXController picks the count (CoinsPerPiece). Collecting them changes nothing, missing them loses
	nothing. Client-only parts (no collision, no queries, no touches) under the
	given parent. Driven by FXController (Spawn / Step / CollectAll / Clear); the pure helpers and the
	coin life cycle are unit-tested by Tests/AudioFX/CoinDrop.spec on detached instances.
	Config: Shared/Config/FXConfig.CoinDrop.
	Owner: gameplay VFX polish (coin drop), 2026-10-07.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)

local CFG = FXConfig.CoinDrop
local TAU = math.pi * 2
local WHITE = Color3.new(1, 1, 1)
local FLOOR_NORMAL_Y = 0.55 -- a hit normal steeper than this is a floor, else a wall

export type Phase = "Waiting" | "Flying" | "Resting" | "Homing" | "Fading"

-- Segment raycast against the map: hit position and normal, or nil.
export type GroundCast = (from: Vector3, to: Vector3) -> (Vector3?, Vector3?)

export type Options = {
	Parent: Instance,
	Ground: GroundCast?,
	OnCollect: ((position: Vector3, chain: number) -> ())?,
	-- (2026-10-08) a coin's first landing: where its gold splat goes down
	OnLand: ((position: Vector3, normal: Vector3) -> ())?,
	Random: Random?,
}

export type State = {
	Live: number,
	Waiting: number,
	Flying: number,
	Resting: number,
	Homing: number,
	Fading: number,
	Bursts: number,
	Splats: number, -- (2026-10-08) gold ground splats on show
	Spawned: number,
	Collected: number,
	Faded: number,
}

export type CoinInfo = { Phase: Phase, Position: Vector3, Age: number, Bonus: boolean }

type Coin = {
	Part: Part,
	Gui: BillboardGui,
	Art: ImageLabel,
	Glow: ImageLabel,
	Top: Attachment,
	Bottom: Attachment,
	Trail: Trail,
	Phase: Phase,
	Position: Vector3,
	Velocity: Vector3,
	Age: number, -- seconds since its launch
	PhaseAge: number, -- seconds in the current phase (negative while a homing start is staggered)
	Delay: number, -- seconds until its launch
	Spin: number, -- revolutions
	Bob: number, -- radians
	RestY: number,
	Floor: number, -- lowest height: it hovers there (Hover) or counts as lost (flies in or fades)
	Hover: boolean, -- no ground under the splat (sea): rest at Floor instead of falling on
	Bounces: number,
	Speed: number, -- homing speed
	Forced: boolean, -- fly in (or fade) at the next step
	Fade: number, -- 0..1 while fading
	Splatted: boolean, -- (2026-10-08) its first landing left its ground splat
	Squash: number, -- seconds since its last impact (squash while < Squash.Time)
	Bonus: boolean, -- (2026-10-08) one of a splat's bonus pieces (the second fountain)
	Scale: number, -- drawn size (Launch.Bonus.Scale for bonus pieces)
}

-- (2026-10-08) A gold splat on the ground where a coin first landed.
type Splat = {
	Part: Part,
	Decal: Decal,
	Age: number,
	Size: number, -- studs across at full size
}

type FlashSpec = {
	Size: number, -- studs at full size
	Start: number, -- fraction of Size at the pop
	Grow: number, -- seconds to full size (ease-out)
	Hold: number, -- seconds before it fades
	Time: number,
	Turn: number, -- degrees over its life
	Color: Color3,
	GlowColor: Color3,
	GlowStart: number,
	GlowEnd: number,
	GlowTransparency: number,
}

type Burst = {
	Part: Part,
	Gui: BillboardGui,
	Flare: ImageLabel,
	Glow: ImageLabel,
	Age: number,
	Spec: FlashSpec, -- CFG.Flare (the burst) or CFG.Pop (a pickup)
}

export type CoinDrop = {
	Spawn: (self: CoinDrop, origin: Vector3, count: number, floorY: number?, bonus: number?) -> number,
	Step: (self: CoinDrop, dt: number, target: Vector3?) -> (),
	CollectAll: (self: CoinDrop) -> (),
	Clear: (self: CoinDrop) -> (),
	GetState: (self: CoinDrop) -> State,
	GetCoins: (self: CoinDrop) -> { CoinInfo },
	Destroy: (self: CoinDrop) -> (),
	_parent: Instance,
	_ground: GroundCast?,
	_onCollect: ((position: Vector3, chain: number) -> ())?,
	_onLand: ((position: Vector3, normal: Vector3) -> ())?,
	_rng: Random,
	_coins: { Coin },
	_bursts: { Burst },
	_splats: { Splat },
	_spawned: number,
	_collected: number,
	_faded: number,
	_chain: number,
	_sinceCollect: number,
	_destroyed: boolean,
}

local CoinDrop = {}
CoinDrop.__index = CoinDrop

------------------------------------------------------------------------------------------------
-- Pure helpers (unit-tested by Tests/AudioFX/CoinDrop.spec)
------------------------------------------------------------------------------------------------

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

--[[
	The launch velocity of coin `index` of `count`: even angles around the body from `baseAngle`
	(radians), each nudged by up to +-Launch.Jitter of its slot; `r1`, `r2`, `r3` in 0..1 pick the
	jitter, the outward speed (Launch.Out) and the upward speed (Launch.Up).
]]
function CoinDrop.launchVelocity(index: number, count: number, baseAngle: number, r1: number, r2: number, r3: number): Vector3
	local launch = CFG.Launch
	local slot = TAU / math.max(count, 1)
	local angle = baseAngle + (index - 1) * slot + (r1 * 2 - 1) * launch.Jitter * slot
	local out = lerp(launch.Out[1], launch.Out[2], r2)
	local up = lerp(launch.Up[1], launch.Up[2], r3)
	return Vector3.new(math.cos(angle) * out, up, math.sin(angle) * out)
end

-- The coin art's width (fraction of its height) at `spin` revolutions, and whether its back shows.
function CoinDrop.spinWidth(spin: number): (number, boolean)
	local c = math.cos(spin * TAU)
	return math.max(CFG.Spin.MinWidth, math.abs(c)), c < 0
end

-- Homing steer: the velocity turns toward `target` at `speed` (exponential approach at `turn` per second).
function CoinDrop.homeVelocity(position: Vector3, velocity: Vector3, target: Vector3, speed: number, dt: number, turn: number): Vector3
	local offset = target - position
	if offset.Magnitude < 1e-4 then
		return velocity
	end
	local desired = offset.Unit * speed
	return desired + (velocity - desired) * math.exp(-turn * dt)
end

-- (2026-10-08) The coin's squash `age` seconds after an impact: (width, height) multipliers, flat and wide at
-- the impact, back to (1, 1) after Squash.Time.
function CoinDrop.squash(age: number): (number, number)
	local cfg = CFG.Squash
	if not (age >= 0) or age >= cfg.Time then
		return 1, 1
	end
	local u = 1 - age / cfg.Time
	local q = u * u
	return 1 + cfg.Wide * q, 1 - cfg.Flat * q
end

-- (2026-10-08) Seconds after the burst when the bonus fountain leaves, behind `base` ordinary pieces.
function CoinDrop.bonusDelay(base: number): number
	return math.max(base, 0) * CFG.Launch.Stagger + CFG.Launch.Bonus.Delay
end

-- Pitch of the pickup tick for the `chain`-th coin collected in a row (rises, capped).
function CoinDrop.chainPitch(chain: number): number
	local sound = CFG.Sound
	return math.min(1 + (math.max(chain, 1) - 1) * sound.PitchStep, sound.PitchMax)
end

-- Coin pieces for `coins` currency (one piece per CoinsPerPiece, at least one, at most MaxPieces).
function CoinDrop.pieces(coins: number): number
	if type(coins) ~= "number" or coins ~= coins or coins <= 0 then
		return 0
	end
	return math.clamp(math.floor(coins / CFG.CoinsPerPiece + 0.5), 1, CFG.MaxPieces)
end

------------------------------------------------------------------------------------------------
-- Instances
------------------------------------------------------------------------------------------------

local function newPart(name: string, position: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(0.2, 0.2, 0.2)
	part.CFrame = CFrame.new(position)
	part.Parent = parent
	return part
end

local function newBillboard(size: number, parent: Instance): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(size, size)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.ClipsDescendants = false
	gui.ResetOnSpawn = false
	gui.MaxDistance = CFG.MaxDistance
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent
	return gui
end

local function newImage(name: string, image: string, color: Color3, transparency: number, z: number, parent: Instance): ImageLabel
	local label = Instance.new("ImageLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Image = image
	label.ImageColor3 = color
	label.ImageTransparency = transparency
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(1, 1)
	label.ZIndex = z
	label.Parent = parent
	return label
end

local function colorSequence(points: { { any } }): ColorSequence
	local keypoints = {}
	for _, point in points do
		table.insert(keypoints, ColorSequenceKeypoint.new(point[1] :: number, point[2] :: Color3))
	end
	return ColorSequence.new(keypoints)
end

local function numberSequence(points: { { number } }): NumberSequence
	local keypoints = {}
	for _, point in points do
		table.insert(keypoints, NumberSequenceKeypoint.new(point[1], point[2]))
	end
	return NumberSequence.new(keypoints)
end

local function setTrailWidth(coin: Coin, width: number)
	coin.Top.Position = Vector3.new(0, width / 2, 0)
	coin.Bottom.Position = Vector3.new(0, -width / 2, 0)
end

local function newCoin(self: CoinDrop, origin: Vector3): Coin
	local part = newPart("Coin", origin, self._parent)
	local gui = newBillboard(CFG.GlowSize, part)
	gui.Enabled = false
	local glow = newImage("Glow", CFG.GlowImage, CFG.GlowColor, CFG.GlowTransparency, 1, gui)
	local art = newImage("Art", CFG.Image, WHITE, 0, 2, gui)
	art.Size = UDim2.fromScale(CFG.Size / CFG.GlowSize, CFG.Size / CFG.GlowSize)
	local top = Instance.new("Attachment")
	top.Name = "TrailTop"
	top.Parent = part
	local bottom = Instance.new("Attachment")
	bottom.Name = "TrailBottom"
	bottom.Parent = part
	local trailCfg = CFG.Trail
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.FaceCamera = true
	trail.Lifetime = trailCfg.Lifetime
	trail.MinLength = 0.05
	trail.LightEmission = trailCfg.LightEmission
	trail.LightInfluence = 0
	trail.Brightness = trailCfg.Brightness
	trail.Color = colorSequence(trailCfg.Color)
	trail.Transparency = numberSequence(trailCfg.Transparency)
	trail.WidthScale = numberSequence(trailCfg.WidthScale)
	trail.Enabled = false
	trail.Parent = part
	local coin: Coin = {
		Part = part,
		Gui = gui,
		Art = art,
		Glow = glow,
		Top = top,
		Bottom = bottom,
		Trail = trail,
		Phase = "Waiting",
		Position = origin,
		Velocity = Vector3.zero,
		Age = 0,
		PhaseAge = 0,
		Delay = 0,
		Spin = 0,
		Bob = 0,
		RestY = origin.Y,
		Floor = origin.Y - CFG.MaxFall,
		Hover = false,
		Bounces = 0,
		Speed = 0,
		Forced = false,
		Fade = 0,
		Splatted = false,
		Squash = math.huge,
		Bonus = false,
		Scale = 1,
	}
	setTrailWidth(coin, trailCfg.Width)
	return coin
end

-- A flash sprite (a star flare over a soft glow): the burst (CFG.Flare) or a pickup (CFG.Pop).
local function newBurst(self: CoinDrop, origin: Vector3, spec: FlashSpec, name: string): Burst
	local part = newPart(name, origin, self._parent)
	local gui = newBillboard(spec.Size, part)
	local glow = newImage("Glow", CFG.GlowImage, spec.GlowColor, 1, 1, gui)
	local flare = newImage("Flare", CFG.Flare.Image, spec.Color, 1, 2, gui)
	return { Part = part, Gui = gui, Flare = flare, Glow = glow, Age = 0, Spec = spec }
end

-- (2026-10-08) A gold splat decal flat on the surface at `position` (facing `normal`), turned at random.
local function newSplat(self: CoinDrop, position: Vector3, normal: Vector3): Splat
	local cfg = CFG.Splat
	local up = if normal.Magnitude > 1e-4 then normal.Unit else Vector3.yAxis
	local reference = if math.abs(up.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis
	local right = up:Cross(reference).Unit
	local spin = CFrame.fromAxisAngle(Vector3.yAxis, self._rng:NextNumber() * TAU)
	local part = newPart("CoinSplat", position, self._parent)
	part.Size = Vector3.new(0.05, cfg.Thickness, 0.05)
	part.CFrame = CFrame.fromMatrix(position + up * cfg.Lift, right, up) * spin
	local decal = Instance.new("Decal")
	decal.Texture = cfg.Image
	decal.Face = Enum.NormalId.Top
	decal.Parent = part
	local splat: Splat = {
		Part = part,
		Decal = decal,
		Age = 0,
		Size = lerp(cfg.Size[1], cfg.Size[2], self._rng:NextNumber()),
	}
	-- the oldest splats go first beyond the cap
	table.insert(self._splats, splat)
	while #self._splats > cfg.MaxLive do
		local oldest = table.remove(self._splats, 1)
		if oldest then
			oldest.Part:Destroy()
		end
	end
	return splat
end

-- (2026-10-08) A coin hits the floor: it squashes; its first landing splats gold on the ground.
local function impact(self: CoinDrop, coin: Coin, hit: Vector3, normal: Vector3)
	coin.Squash = 0
	if coin.Splatted then
		return
	end
	coin.Splatted = true
	newSplat(self, hit, normal)
	local callback = self._onLand
	if callback then
		task.spawn(callback, hit, normal)
	end
end

-- Ease-out with a small overshoot (the splat's pop).
local function easeOutBack(t: number): number
	local c1 = 1.7
	local u = t - 1
	return 1 + (c1 + 1) * u * u * u + c1 * u * u
end

------------------------------------------------------------------------------------------------
-- Life cycle
------------------------------------------------------------------------------------------------

function CoinDrop.new(options: Options): CoinDrop
	local self = setmetatable({}, CoinDrop) :: any
	self._parent = options.Parent
	self._ground = options.Ground
	self._onCollect = options.OnCollect
	self._onLand = options.OnLand
	self._rng = options.Random or Random.new()
	self._coins = {}
	self._bursts = {}
	self._splats = {}
	self._spawned = 0
	self._collected = 0
	self._faded = 0
	self._chain = 0
	self._sinceCollect = math.huge
	self._destroyed = false
	return self :: CoinDrop
end

--[[
	A burst of `count` coins at `origin` (the victim's chest). `floorY` is the ground height under it
	when known: coins falling further than MaxFall below it count as lost. With no ground under the
	origin (a splat over the sea), the coins hover just below the origin instead of falling.
	(2026-10-08) The last `bonus` of the `count` pieces are the splat's bonus coins: they leave as a
	second fountain bonusDelay(count - bonus) s after the burst, higher (Launch.Bonus.UpScale), a little
	bigger (Scale), with a second flare.
	Returns the coins spawned (0 for a bad origin or count).
]]
function CoinDrop.Spawn(self: CoinDrop, origin: Vector3, count: number, floorY: number?, bonus: number?): number
	if self._destroyed or typeof(origin) ~= "Vector3" or origin.X ~= origin.X or origin.Y ~= origin.Y or origin.Z ~= origin.Z then
		return 0
	end
	local n = if type(count) == "number" and count == count then math.clamp(math.floor(count), 0, CFG.MaxPieces) else 0
	if n == 0 then
		return 0
	end
	-- Too many coins about: the oldest ones fly in (or fade) now.
	local excess = #self._coins + n - CFG.MaxLive
	for index = 1, #self._coins do
		if excess <= 0 then
			break
		end
		local coin = self._coins[index]
		if coin.Phase ~= "Homing" and coin.Phase ~= "Fading" and not coin.Forced then
			coin.Forced = true
			excess -= 1
		end
	end
	local rng = self._rng
	local extra = if type(bonus) == "number" and bonus == bonus then math.clamp(math.floor(bonus), 0, n) else 0
	local plain = n - extra
	local bonusCfg = CFG.Launch.Bonus
	local base = rng:NextNumber() * TAU
	local bonusBase = rng:NextNumber() * TAU
	for index = 1, n do
		local coin = newCoin(self, origin)
		if index <= plain then
			coin.Delay = (index - 1) * CFG.Launch.Stagger
			coin.Velocity = CoinDrop.launchVelocity(index, plain, base, rng:NextNumber(), rng:NextNumber(), rng:NextNumber())
		else
			local slot = index - plain
			coin.Bonus = true
			coin.Scale = bonusCfg.Scale
			coin.Delay = CoinDrop.bonusDelay(plain) + (slot - 1) * CFG.Launch.Stagger
			local v = CoinDrop.launchVelocity(slot, extra, bonusBase, rng:NextNumber(), rng:NextNumber(), rng:NextNumber())
			coin.Velocity = Vector3.new(v.X * bonusCfg.OutScale, v.Y * bonusCfg.UpScale, v.Z * bonusCfg.OutScale)
		end
		coin.Spin = rng:NextNumber()
		coin.Bob = rng:NextNumber() * TAU
		if floorY ~= nil then
			coin.Floor = floorY - CFG.MaxFall
		else
			-- no ground under the splat: hover a little below the burst, where the killer can fetch it
			coin.Floor = origin.Y - CFG.HoverDrop
			coin.Hover = true
		end
		table.insert(self._coins, coin)
	end
	table.insert(self._bursts, newBurst(self, origin, CFG.Flare, "CoinBurst"))
	if extra > 0 then
		-- the bonus fountain's own flare, when it leaves
		local second = newBurst(self, origin, CFG.Flare, "CoinBonusBurst")
		second.Age = -CoinDrop.bonusDelay(plain)
		table.insert(self._bursts, second)
	end
	self._spawned += n
	return n
end

local function setPhase(coin: Coin, phase: Phase, phaseAge: number?)
	coin.Phase = phase
	coin.PhaseAge = phaseAge or 0
end

local function startHoming(coin: Coin, stagger: number)
	local home = CFG.Home
	if coin.Phase == "Flying" then
		coin.RestY = coin.Position.Y -- a staggered start holds it where it is
	end
	setPhase(coin, "Homing", -stagger)
	coin.Forced = false
	coin.Speed = home.Speed
	coin.Velocity = Vector3.new(coin.Velocity.X * home.Carry, home.Hop, coin.Velocity.Z * home.Carry)
	coin.Trail.Lifetime = CFG.Trail.HomeLifetime
	setTrailWidth(coin, CFG.Trail.HomeWidth)
end

local function settle(coin: Coin, groundY: number)
	coin.RestY = groundY + CFG.RestHeight
	coin.Velocity = Vector3.zero
	coin.Trail.Enabled = false
	setPhase(coin, "Resting")
end

local function destroyCoin(coin: Coin)
	coin.Part:Destroy()
end

-- One flight step (gravity, bounces on floors, rebounds off walls). Returns the new position.
local function fly(self: CoinDrop, coin: Coin, dt: number): Vector3
	local gravity = Vector3.new(0, -CFG.Gravity, 0)
	local velocity = coin.Velocity + gravity * dt
	local from = coin.Position
	local to = from + (coin.Velocity + velocity) * 0.5 * dt
	local ground = self._ground
	if ground then
		-- the coin's bottom touches the floor: cast to its lower edge
		local reach = to - Vector3.new(0, CFG.Radius, 0)
		local hit, normal = ground(from, reach)
		if hit and normal then
			if normal.Y >= FLOOR_NORMAL_Y then
				if velocity.Y < 0 then
					impact(self, coin, hit, normal)
				end
				local bounce = -velocity.Y * CFG.Bounce
				if velocity.Y < 0 and (bounce < CFG.MinBounce or coin.Bounces >= CFG.MaxBounces) then
					coin.Position = Vector3.new(hit.X, hit.Y + CFG.Radius, hit.Z)
					settle(coin, hit.Y)
					return coin.Position
				end
				coin.Bounces += 1
				velocity = Vector3.new(velocity.X * CFG.BounceFriction, math.max(bounce, 0), velocity.Z * CFG.BounceFriction)
				to = Vector3.new(to.X, hit.Y + CFG.Radius + 0.02, to.Z)
			elseif normal.Y <= -FLOOR_NORMAL_Y then
				-- a ceiling: knocked back down
				velocity = Vector3.new(velocity.X, -math.abs(velocity.Y) * CFG.Bounce, velocity.Z)
				to = from
			else
				local flat = Vector3.new(normal.X, 0, normal.Z)
				if flat.Magnitude > 1e-4 then
					local n = flat.Unit
					local along = velocity:Dot(n)
					if along < 0 then
						velocity = (velocity - 2 * along * n) * CFG.WallKeep
					end
					to = Vector3.new(hit.X, to.Y, hit.Z) + n * (CFG.Radius + 0.05)
				end
			end
		end
	end
	coin.Velocity = velocity
	if to.Y <= coin.Floor then
		to = Vector3.new(to.X, coin.Floor, to.Z)
		if coin.Hover then
			coin.Position = to
			settle(coin, coin.Floor - CFG.RestHeight)
			return to
		end
		-- fell off the map: fly in (or fade) rather than drop forever
		coin.Forced = true
		coin.Velocity = Vector3.zero
	end
	return to
end

local function draw(coin: Coin)
	coin.Part.CFrame = CFrame.new(coin.Position)
	local width, back = CoinDrop.spinWidth(coin.Spin)
	local k = CFG.Size / CFG.GlowSize
	local scale = (1 - coin.Fade) * coin.Scale
	local wide, flat = CoinDrop.squash(coin.Squash)
	coin.Art.Size = UDim2.fromScale(k * width * scale * wide, k * scale * flat)
	coin.Art.Position = UDim2.fromScale(0.5, 0.5 + k * scale * (1 - flat) / 2) -- squashed onto its bottom
	coin.Art.ImageColor3 = if back then CFG.Spin.BackTint else WHITE
	coin.Art.ImageTransparency = coin.Fade
	local pulse = if coin.Phase == "Resting" then math.sin(coin.Bob * 1.3) * CFG.GlowPulse else 0
	coin.Glow.ImageTransparency = math.clamp(CFG.GlowTransparency + pulse + coin.Fade * (1 - CFG.GlowTransparency), 0, 1)
	coin.Glow.Size = UDim2.fromScale(scale, scale)
end

function CoinDrop.Step(self: CoinDrop, dt: number, target: Vector3?)
	if self._destroyed or dt <= 0 then
		return
	end
	dt = math.min(dt, 0.1)
	self._sinceCollect += dt
	if self._sinceCollect > CFG.Sound.ChainGap then
		self._chain = 0
	end
	local home = CFG.Home
	local spin = CFG.Spin
	local started = 0 -- homing starts this step (staggered)
	local index = 1
	while index <= #self._coins do
		local coin = self._coins[index]
		local remove = false
		if coin.Phase == "Waiting" then
			coin.Delay -= dt
			if coin.Delay <= 0 then
				setPhase(coin, "Flying")
				coin.Gui.Enabled = true
				coin.Trail.Enabled = true
			end
		else
			coin.Age += dt
			coin.PhaseAge += dt
			coin.Squash += dt
			local distance = if target then (target - coin.Position).Magnitude else math.huge
			-- magnet, linger and forced fly-ins
			if coin.Phase == "Flying" or coin.Phase == "Resting" then
				local wantsHome = coin.Forced
					or (coin.Age >= CFG.PickupDelay and distance <= CFG.MagnetRadius)
					or (coin.Phase == "Resting" and coin.Age >= CFG.Linger)
					or coin.Age >= CFG.Linger + CFG.MaxFlight
				if wantsHome then
					if target ~= nil and distance <= CFG.AutoCollectRange then
						startHoming(coin, started * home.Stagger)
						started += 1
					elseif coin.Forced or coin.Age >= CFG.Linger then
						setPhase(coin, "Fading")
						coin.Trail.Enabled = false
					end
				end
			end

			if coin.Phase == "Flying" then
				coin.Spin += spin.Flying * dt
				coin.Position = fly(self, coin, dt)
			elseif coin.Phase == "Resting" or (coin.Phase == "Homing" and coin.PhaseAge < 0) then
				coin.Spin += spin.Resting * dt
				coin.Bob += CFG.Bob.Rate * TAU * dt
				local y = coin.RestY + math.sin(coin.Bob) * CFG.Bob.Amplitude
				local p = coin.Position
				coin.Position = Vector3.new(p.X, y + (p.Y - y) * math.exp(-CFG.Bob.Settle * dt), p.Z)
			elseif coin.Phase == "Homing" then
				if target == nil then
					setPhase(coin, "Fading")
					coin.Trail.Enabled = false
				else
					coin.Trail.Enabled = true
					coin.Spin += spin.Homing * dt
					local before = target - coin.Position
					if coin.PhaseAge < home.HopTime then
						coin.Velocity += Vector3.new(0, -CFG.Gravity, 0) * dt
					else
						coin.Speed = math.min(coin.Speed + home.Accel * dt, home.MaxSpeed)
						coin.Velocity = CoinDrop.homeVelocity(coin.Position, coin.Velocity, target, coin.Speed, dt, home.Turn)
					end
					coin.Position += coin.Velocity * dt
					local after = target - coin.Position
					local passed = before.Magnitude < home.CollectRadius * 3 and before:Dot(after) < 0
					if after.Magnitude <= home.CollectRadius or passed or coin.PhaseAge >= home.MaxTime then
						remove = true
						self._collected += 1
						self._chain += 1
						self._sinceCollect = 0
						table.insert(self._bursts, newBurst(self, target, CFG.Pop, "CoinPop"))
						local callback = self._onCollect
						if callback then
							task.spawn(callback, target, self._chain)
						end
					end
				end
			end
			if coin.Phase == "Fading" then
				coin.Fade = math.min(coin.Fade + dt / CFG.FadeTime, 1)
				coin.Spin += spin.Resting * dt
				if coin.Fade >= 1 then
					remove = true
					self._faded += 1
				end
			end
		end
		if remove then
			destroyCoin(coin)
			table.remove(self._coins, index)
		else
			draw(coin)
			index += 1
		end
	end

	-- the flashes (burst flares and pickup pops)
	local b = 1
	while b <= #self._bursts do
		local burst = self._bursts[b]
		local flareCfg = burst.Spec
		burst.Age += dt
		local t = burst.Age
		if t < 0 then
			-- (2026-10-08) a bonus fountain's flare waits for its fountain
			burst.Flare.ImageTransparency = 1
			burst.Glow.ImageTransparency = 1
			b += 1
		elseif t >= flareCfg.Time then
			burst.Part:Destroy()
			table.remove(self._bursts, b)
		else
			local grow = math.clamp(t / flareCfg.Grow, 0, 1)
			local eased = 1 - (1 - grow) * (1 - grow)
			local fade = math.clamp((t - flareCfg.Hold) / (flareCfg.Time - flareCfg.Hold), 0, 1)
			local flareScale = lerp(flareCfg.Start, 1, eased)
			burst.Flare.Size = UDim2.fromScale(flareScale, flareScale)
			burst.Flare.Rotation = flareCfg.Turn * (t / flareCfg.Time)
			burst.Flare.ImageTransparency = fade
			local glowScale = lerp(flareCfg.GlowStart, flareCfg.GlowEnd, eased)
			burst.Glow.Size = UDim2.fromScale(glowScale, glowScale)
			burst.Glow.ImageTransparency = lerp(flareCfg.GlowTransparency, 1, fade)
			b += 1
		end
	end

	-- (2026-10-08) the gold ground splats: pop in with a little overshoot, hold, fade
	local splatCfg = CFG.Splat
	local s = 1
	while s <= #self._splats do
		local splat = self._splats[s]
		splat.Age += dt
		local t = splat.Age
		if t >= splatCfg.Grow + splatCfg.Hold + splatCfg.Fade then
			splat.Part:Destroy()
			table.remove(self._splats, s)
		else
			local grow = easeOutBack(math.clamp(t / splatCfg.Grow, 0, 1))
			local fade = math.clamp((t - splatCfg.Grow - splatCfg.Hold) / splatCfg.Fade, 0, 1)
			local size = splat.Size * lerp(splatCfg.Start, 1, grow) * (1 - 0.1 * fade)
			local part = splat.Part
			part.Size = Vector3.new(size, part.Size.Y, size)
			splat.Decal.Transparency = fade
			s += 1
		end
	end
end

-- Every coin flies to the killer at the next step (or fades with no killer to fly to).
function CoinDrop.CollectAll(self: CoinDrop)
	for _, coin in self._coins do
		if coin.Phase ~= "Homing" and coin.Phase ~= "Fading" then
			coin.Forced = true
			if coin.Phase == "Waiting" then
				coin.Delay = 0
			end
		end
	end
end

function CoinDrop.Clear(self: CoinDrop)
	for _, coin in self._coins do
		destroyCoin(coin)
	end
	table.clear(self._coins)
	for _, burst in self._bursts do
		burst.Part:Destroy()
	end
	table.clear(self._bursts)
	for _, splat in self._splats do
		splat.Part:Destroy()
	end
	table.clear(self._splats)
	self._chain = 0
	self._sinceCollect = math.huge
end

function CoinDrop.GetState(self: CoinDrop): State
	local state: State = {
		Live = #self._coins,
		Waiting = 0,
		Flying = 0,
		Resting = 0,
		Homing = 0,
		Fading = 0,
		Bursts = #self._bursts,
		Splats = #self._splats,
		Spawned = self._spawned,
		Collected = self._collected,
		Faded = self._faded,
	}
	for _, coin in self._coins do
		local counts = state :: any
		counts[coin.Phase] += 1
	end
	return state
end

function CoinDrop.GetCoins(self: CoinDrop): { CoinInfo }
	local list: { CoinInfo } = {}
	for _, coin in self._coins do
		table.insert(list, { Phase = coin.Phase, Position = coin.Position, Age = coin.Age, Bonus = coin.Bonus })
	end
	return list
end

function CoinDrop.Destroy(self: CoinDrop)
	self:Clear()
	self._destroyed = true
end

return CoinDrop
