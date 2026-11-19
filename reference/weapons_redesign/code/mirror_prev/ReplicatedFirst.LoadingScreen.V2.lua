--!strict
--[[
	LoadingScreen.V2 — loading screen v2's look (reference/loading_screen_v2/PLAN.md; user request 2026-10-11: "Change
	the loading screen ... Include the 2 logos", then "make this loading screen live within the game and replace the
	current one"). A child of ReplicatedFirst.LoadingScreen, which keeps the core (real progress stages, the events
	LobbyController / LoadingController listen to, the DevBridge) and creates this screen when its Style is "V2".
	Template: ReplicatedFirst.LoadingGuiV2. Nothing here requires ReplicatedStorage.

	The beats (1x, PLAN.md §3; the preview videos used the same numbers):
	  Studio card (S = the art is ready)   N and L fly in as dark silhouettes, thud together, fill white from the bottom
	                                       up, land with a glow, a ring and droplets, shine, a caption; they tumble out.
	  Game logo (G = S + 2.74)              INKSHOT pops (0.86 -> 1.035 -> 1), glow bloom, droplets; then a 4 px float and a
	                                       shine every 3.5 s.
	  Bottom-left                           a dev's real avatar as a dark silhouette (Liam or Night at random) talking in a
	                                       typed speech bubble: tips (the device's own, from LoadingController) and jokes.
	  Bottom-right                          LOADING 64% over an ink bar that follows the real stages (from 0, FillRate at
	                                       most) and a status line; READY! at 100 %.
	  Reveal (R = done, the logo shown 1.2 s)  READY!, a dip, the screen fades as the logo pushes (Revealing), the world
	                                       blurred under a Lighting BlurEffect that clears over 1.4 s (the UI stays sharp).
	Easter eggs (client only): tap the dev 5 times (replies, then their real colours and a thank-you); click the
	crosshair O (lock-on, an ink splat on the screen that drips and dries); 1 join in 20 opens with a rare line.
	Studio "Short": no studio card, a shorter reveal. Reduced motion: fades only, no blur. Low graphics: no droplets.
	(2026-10-12, live fix: Reduce Motion ignored game-wide) Reduced motion = options.Reduced, else the core's rule
	(core.ReducedMotion: Roblox's setting only while the LoadingScreen module's HonorReducedMotion attribute is true;
	false by default = full motion for everyone; reference/live_fix_motion/CHANGES.md).
	(2026-10-11) Minimum time: the screen stays up MinSeconds (10; the module's MinSeconds attribute) from its first
	frame to gone, in every mode; the bar is paced to fill evenly to 100 % just before READY. Longer loading = longer.

	V2.new(options, core) -> Screen (the same methods as v1's Screen, plus :Tap() and :Shoot())
	Pure (specs): V2.T, V2.Devs, V2.letterPose(name, c, home, reduced?), V2.fillAt(c), V2.logoScale(g), V2.typed(text,
	age), V2.hop(t, taps), V2.line(entries, t)
	Owner: loading screen v2 build, 2026-10-11.
]]

local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local V2 = {}

local T = {
	UiIn = 0.40,
	UiInDur = 0.6,
	-- the studio card, from S
	Fly = 0.72,
	SettleEnd = 1.0,
	FillStart = 0.86,
	FillEnd = 1.28,
	Land = 1.28,
	CaptionIn = 1.38,
	CaptionOut = 2.02,
	ShineAt = 1.48,
	ShineDur = 0.62,
	ExitStart = 2.14,
	ExitDur = 0.52,
	CardEnd = 2.7,
	-- the game logo, from G = S + GameAt
	GameAt = 2.74,
	MinAfterLogo = 1.2,
	-- (2026-10-11, user: "make the loading screen take 10 seconds for a player to load") the screen is up this long at
	-- least, first frame to gone (longer when loading takes longer); the module's MinSeconds attribute overrides it
	MinSeconds = 10,
	ShineEvery = 3.5,
	-- bubble
	FirstLine = 0.95,
	LineEvery = 5.0,
	TypeRate = 44,
	TapReply = 3.5,
	SecretHold = 2.5,
	RareChance = 1 / 20,
	-- the reveal, from R
	ReadyHold = 0.32,
	FadeDur = 0.5,
	BlurMax = 28,
	BlurHold = 0.3,
	BlurDur = 1.4,
	-- Studio "Short"
	ShortStart = 0.35,
	ShortMinAfterLogo = 0.6,
	ShortReadyHold = 0.15,
	ShortBlurDur = 0.8,
}
V2.T = T

local CARD = Vector2.new(960, 452)
local SIL = Color3.fromRGB(11, 9, 20)

export type Dev = {
	Id: string,
	UserId: number,
	Name: string,
	Rim: Color3,
	-- where the avatar sits in its rbxthumb square (measured): content centre x, bottom, height, width (fractions)
	CenterX: number,
	Bottom: number,
	Height: number,
	Width: number,
	Tall: number, -- design px the content is drawn
	Crop: number, -- design px cut by the screen's bottom edge
	Lines: { string },
	Secret: string,
}

V2.Devs = {
	{
		Id = "Liam", UserId = 68666864, Name = "LIAM", Rim = Color3.fromRGB(70, 165, 255),
		CenterX = 0.438, Bottom = 0.675, Height = 0.546, Width = 0.582, Tall = 300, Crop = 18,
		Lines = {
			"Hey! Welcome to INKSHOT. Grab a snack, we're almost in.",
			"I tested this loading screen 40 times. You're welcome.",
			"Psst... the crosshair in the logo does something.",
		},
		Secret = "You found me! I'm Liam, dev of INKSHOT. Thanks for playing!",
	},
	{
		Id = "Night", UserId = 2353469988, Name = "NIGHT", Rim = Color3.fromRGB(196, 96, 255),
		CenterX = 0.50, Bottom = 0.969, Height = 0.933, Width = 0.471, Tall = 430, Crop = 150,
		Lines = {
			"Yo! Welcome to INKSHOT. Loading the ink, hang tight.",
			"If you're reading this, you're early. Respect.",
			"Liam says this bar is accurate. Liam lies.",
		},
		Secret = "You found me! I'm Night, dev of INKSHOT. GG!",
	},
} :: { Dev }

V2.Tips = {
	"Tip: splat enemies to drop coins. Assists pay too!",
	"Tip: a grenade costs half your ink tank, so make it count.",
	"Tip: swim through your own ink to move fast and refill.",
	"Tip: your special charges as you ink. Use it when it glows!",
}
V2.TapLines = { "Hey!", "Stop poking me!", "I'm loading as fast as I can!", "Okay, okay..." }
V2.RareLine = "Rare line! Only 1 in 20 players see this. Screenshot it."
V2.ShotLine = "Nice shot!"

------------------------------------------------------------------------------------------------
-- Curves (1x; the InkSplat shapes)
------------------------------------------------------------------------------------------------

local function clamp01(u: number): number
	return math.clamp(u, 0, 1)
end
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local function outQuint(u: number): number
	return 1 - (1 - u) ^ 5
end
local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end
local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end
local function inCubic(u: number): number
	return u * u * u
end
local function inOutCubic(u: number): number
	return if u < 0.5 then 4 * u * u * u else 1 - ((-2 * u + 2) ^ 3) / 2
end
local function smooth(u: number): number
	return u * u * (3 - 2 * u)
end
local function land(t: number, from: number, peak: number, hit: number, settle: number): number
	if t <= 0 then
		return from
	end
	if t < hit then
		return lerp(from, peak, outQuart(t / hit))
	end
	return lerp(peak, 1, outCubic(clamp01((t - hit) / settle)))
end
local function punch(t: number, peak: number, up: number, down: number): number
	if t <= 0 or t >= up + down then
		return 1
	end
	if t < up then
		return lerp(1, peak, outQuart(t / up))
	end
	return lerp(peak, 1, outCubic((t - up) / down))
end
local function bump(t: number, up: number, down: number): number
	if t <= 0 or t >= up + down then
		return 0
	end
	if t < up then
		return outQuart(t / up)
	end
	return 1 - outCubic((t - up) / down)
end
local function random(seed: number): () -> number
	local state = math.floor(seed) % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	return function(): number
		state = (state * 48271) % 2147483647
		return state / 2147483647
	end
end

------------------------------------------------------------------------------------------------
-- Pure beats
------------------------------------------------------------------------------------------------

export type LetterPose = { X: number, Y: number, Rotation: number, SX: number, SY: number, Alpha: number }

-- A letter of the studio card `c` s into the card (design px; home = its resting centre).
function V2.letterPose(name: string, c: number, home: Vector2, reduced: boolean?): LetterPose
	local isN = name == "N"
	if reduced then
		local a = clamp01(c / 0.3) * (1 - clamp01((c - T.ExitStart) / 0.3))
		return { X = home.X, Y = home.Y, Rotation = 0, SX = 1, SY = 1, Alpha = a }
	end
	local from = if isN then Vector2.new(-280, 1340) else Vector2.new(2200, -260)
	local ctrl = if isN then Vector2.new(home.X - 520, home.Y + 120) else Vector2.new(home.X + 560, home.Y - 130)
	local r0 = if isN then -165 else 150
	local over = if isN then 7 else -6
	local u = clamp01(c / T.Fly)
	local e = outCubic(u)
	local p = from * (1 - e) * (1 - e) + ctrl * 2 * (1 - e) * e + home * e * e
	local rot = if c < T.Fly then lerp(r0, over, e) else lerp(over, 0, outCubic(clamp01((c - T.Fly) / (T.SettleEnd - T.Fly))))
	local thud = bump(c - T.Fly, 0.07, 0.2)
	local pop = punch(c - T.Land, 1.07, 0.07, 0.22)
	local sx, sy = (1 + 0.07 * thud) * pop, (1 - 0.09 * thud) * pop
	local x, y = p.X, p.Y
	local ex = clamp01((c - T.ExitStart) / T.ExitDur)
	if ex > 0 then
		local k = inCubic(ex)
		x += (if isN then -1550 else 1550) * k
		y += (if isN then 420 else -380) * k
		rot += (if isN then -235 else 215) * k
		sx *= 1 + 0.12 * ex
		sy *= 1 + 0.12 * ex
	end
	return { X = x, Y = y, Rotation = rot, SX = sx, SY = sy, Alpha = if c > 0 then 1 else 0 }
end

-- The white fill's progress (0..1) `c` s into the card.
function V2.fillAt(c: number): number
	return inOutCubic(clamp01((c - T.FillStart) / (T.FillEnd - T.FillStart)))
end

-- The game logo's pop scale `g` s after it starts.
function V2.logoScale(g: number): number
	if g <= 0 then
		return 0.86
	end
	if g < 0.18 then
		return lerp(0.86, 1.035, outQuart(g / 0.18))
	end
	return lerp(1.035, 1, outCubic(clamp01((g - 0.18) / 0.24)))
end

-- How many graphemes of a line are typed `age` s after it started (-1 = all).
function V2.typed(text: string, age: number): number
	local n = math.max(0, math.floor((age - 0.1) * T.TypeRate))
	return if n >= utf8.len(text) :: number then -1 else n
end

-- The dev's hop (px up, squash) for taps at `taps` (times), `t` now.
function V2.hop(t: number, taps: { number }): (number, number, number, number)
	local up, sx, sy, rot = 0, 1, 1, 0
	for i, tap in taps do
		local u = t - tap
		if u > 0 and u < 0.4 then
			up += 24 * math.sin(math.pi * clamp01(u / 0.3))
			local l = bump(u - 0.28, 0.04, 0.1)
			sx += 0.08 * l
			sy -= 0.1 * l
			rot += 6 * math.sin(math.pi * clamp01(u / 0.3)) * (if i % 2 == 0 then -1 else 1)
		end
	end
	return up, sx, sy, rot
end

export type Entry = { At: number, Text: string, Kind: string }

-- The bubble's line at `t` (the last entry that has started).
function V2.line(entries: { Entry }, t: number): Entry?
	local cur: Entry? = nil
	for _, e in entries do
		if e.At <= t then
			cur = e
		end
	end
	return cur
end

-- droplets: { angle, distance, size, delay, hold }, seeded
type Drop = { Angle: number, Dist: number, Size: number, Delay: number, Hold: number }
local function makeDrops(count: number, seed: number, dist: { number }, size: { number }): { Drop }
	local nextUnit = random(seed)
	local list = {}
	for i = 1, count do
		table.insert(list, {
			Angle = (i - 1 + nextUnit() * 0.8) / count * math.pi * 2,
			Dist = lerp(dist[1], dist[2], nextUnit()),
			Size = lerp(size[1], size[2], nextUnit()),
			Delay = nextUnit() * 0.04,
			Hold = 0.32 + nextUnit() * 0.18,
		})
	end
	return list
end
-- a droplet `t` s after its spray: centre offset (px), width, height, rotation, alpha (nil = hidden)
local function dropAt(t: number, d: Drop, radius: number, squash: number, gravity: number): (Vector2?, number, number, number, number)
	local u = t - d.Delay
	if u <= 0 or u > d.Hold + 0.3 then
		return nil, 0, 0, 0, 0
	end
	local slow = math.exp(-13 * u)
	local r = radius * (0.85 + d.Dist * (1 - slow))
	local offset = Vector2.new(math.cos(d.Angle) * r, math.sin(d.Angle) * r * squash + gravity * u * u)
	local stretch = 1 + 1.3 * slow
	local grow = if u < 0.05 then lerp(0.5, 1, u / 0.05) else 1
	local a = 1
	if u > d.Hold then
		local k = clamp01((u - d.Hold) / 0.3)
		a = 1 - k
		grow *= 1 - 0.5 * k
	end
	return offset, d.Size * grow * stretch, d.Size * grow / math.sqrt(stretch), math.deg(d.Angle), a
end
local CARD_DROPS = makeDrops(12, 7, { 0.28, 0.62 }, { 16, 30 })
local LOGO_DROPS = makeDrops(14, 11, { 0.22, 0.5 }, { 14, 28 })
local DEV_DROPS = makeDrops(12, 5, { 0.3, 0.7 }, { 12, 22 })
local SPLAT_DROPS = makeDrops(12, 13, { 0.25, 0.6 }, { 12, 24 })

local STATUS = {
	{ 0.25, "Joining the server..." },
	{ 0.4, "Starting up..." },
	{ 0.65, "Fetching your save..." },
	{ 0.85, "Loading the lobby..." },
	{ 1.01, "Loading pictures..." },
}

------------------------------------------------------------------------------------------------
-- Runtime
------------------------------------------------------------------------------------------------

-- (2026-10-12, live fix: Reduce Motion ignored game-wide) the core's rule (LoadingScreen's HonorReducedMotion switch);
-- a core without it (never in this place) = the full motion
local function reducedMotion(core: any): boolean
	if type(core) == "table" and type(core.ReducedMotion) == "function" then
		return core.ReducedMotion() == true
	end
	return false
end

local function lowGraphics(): boolean
	local ok, level = pcall(function(): any
		return UserSettings().GameSettings.SavedQualityLevel
	end)
	if not ok or typeof(level) ~= "EnumItem" or level == Enum.SavedQualitySetting.Automatic then
		return false
	end
	return (level :: EnumItem).Value <= 3
end

local function find(root: Instance, path: string): any
	local node: Instance? = root
	for part in string.gmatch(path, "[^%.]+") do
		if node == nil then
			return nil
		end
		node = (node :: Instance):FindFirstChild(part)
	end
	return node
end

type Letter = { Frame: Frame, Home: Vector2, Box: Vector2, Rim: ImageLabel, Sil: ImageLabel, Clip: Frame, Art: ImageLabel, Shine: ImageLabel, Gradient: UIGradient, Ghosts: { ImageLabel } }
type Half = { Art: ImageLabel, Shine: ImageLabel, Gradient: UIGradient, Frame: Frame }

local function P(x: number, y: number): UDim2
	return UDim2.fromScale(x / 1920, y / 1080)
end

function V2.new(options: any, core: any): any
	local o = options or {}
	local template = o.TemplateV2 or script.Parent.Parent:FindFirstChild("LoadingGuiV2")
	assert(template ~= nil and template:IsA("ScreenGui"), "LoadingScreen.V2: no LoadingGuiV2 template")
	local Progress, Stages, Times = core.Progress, core.Stages, core.Times
	local clock = o.Clock or os.clock
	local manual = o.Manual == true
	local watch = if o.Watch ~= nil then o.Watch else not manual
	local reduced = if o.Reduced ~= nil then o.Reduced else reducedMotion(core)
	local low = if o.Low ~= nil then o.Low else lowGraphics()
	local mode = o.Mode or (if RunService:IsStudio() then core.StudioMode() else "Full")
	local short = mode == "Short"
	local minAttr = if script.Parent ~= nil then script.Parent:GetAttribute("MinSeconds") else nil
	local minSeconds = tonumber(o.MinSeconds) or tonumber(minAttr) or T.MinSeconds
	local readyHold = if short then T.ShortReadyHold else T.ReadyHold
	-- the earliest READY so that the screen is gone at minSeconds; the bar is paced to fill just before it
	local readyEarliest = math.max(0, minSeconds - readyHold - T.FadeDur)
	local fillBy = math.max(0.5, readyEarliest - 0.25)
	local rng = Random.new(o.Seed or (os.clock() * 1000))
	local dev: Dev = V2.Devs[rng:NextInteger(1, #V2.Devs)]
	for _, d in V2.Devs do
		if o.Dev == d.Id then
			dev = d
		end
	end
	local rare = if o.Rare ~= nil then o.Rare else rng:NextNumber() < T.RareChance

	local gui = (template :: ScreenGui):Clone()
	gui.Name = "LoadingScreen"
	gui.Enabled = true
	local revealing = Instance.new("BindableEvent")
	local finished = Instance.new("BindableEvent")

	local board = find(gui, "Fader.Board") :: Frame
	local backdrop = find(gui, "Fader.Backdrop") :: Frame
	local card = find(board, "Card") :: Frame
	local logo = find(board, "Logo") :: Frame
	local zoom = find(logo, "Zoom") :: UIScale
	local bubble = find(board, "Bubble") :: Frame
	local loading = find(board, "Loading") :: Frame
	local devFrame = find(board, "Dev") :: Frame

	-- resting looks
	local rest: { [Instance]: { Position: UDim2, Size: UDim2, Rotation: number, Image: number, Bg: number, Text: number } } = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiObject") then
			rest[d] = {
				Position = d.Position,
				Size = d.Size,
				Rotation = d.Rotation,
				Image = if d:IsA("ImageLabel") or d:IsA("ImageButton") then d.ImageTransparency else 1,
				Bg = d.BackgroundTransparency,
				Text = if d:IsA("TextLabel") or d:IsA("TextButton") then d.TextTransparency else 1,
			}
		end
	end

	-- the parts
	local function letter(name: string): Letter
		local f = find(card, name) :: Frame
		local shine = find(f, "Shine") :: ImageLabel
		local ghosts = {}
		for i = 1, 3 do
			table.insert(ghosts, find(card, "Ghosts.Ghost" .. name .. i) :: ImageLabel)
		end
		return {
			Frame = f,
			Home = f:GetAttribute("Home") :: Vector2,
			Box = f:GetAttribute("Box") :: Vector2,
			Rim = find(f, "Rim"),
			Sil = find(f, "Sil"),
			Clip = find(f, "Clip"),
			Art = find(f, "Clip.Art"),
			Shine = shine,
			Gradient = shine:FindFirstChildOfClass("UIGradient") :: UIGradient,
			Ghosts = ghosts,
		}
	end
	local letters = { N = letter("N"), L = letter("L") }
	local spot = find(card, "Spot") :: ImageLabel
	local bloom = find(card, "Bloom") :: ImageLabel
	local ring = find(card, "Ring") :: Frame
	local ringStroke = ring:FindFirstChildOfClass("UIStroke") :: UIStroke
	local caption = find(card, "Caption") :: TextLabel
	local function list(parent: Instance, count: number): { GuiObject }
		local out = {}
		for i = 1, count do
			table.insert(out, find(parent, "Drop" .. i))
		end
		return out
	end
	local cardDrops = list(find(card, "Drops"), 12)
	local logoDrops = list(find(logo, "Drops"), 14)
	local devDrops = list(find(board, "DevDrops"), 12)
	local splatDrops = list(find(board, "SplatDrops"), 12)
	local function half(name: string): Half
		local f = find(logo, name) :: Frame
		local shine = find(f, "Shine") :: ImageLabel
		return { Frame = f, Art = find(f, "Art"), Shine = shine, Gradient = shine:FindFirstChildOfClass("UIGradient") :: UIGradient }
	end
	local halves = { half("Ink"), half("Shot") }
	local glowBlue = find(logo, "GlowBlue") :: ImageLabel
	local glowPurple = find(logo, "GlowPurple") :: ImageLabel
	local reticle = find(logo, "Reticle") :: ImageLabel
	local oButton = find(logo, "OButton") :: TextButton
	local splat = find(board, "Splat") :: Frame
	local splatMain = find(splat, "Main") :: ImageLabel
	local splatHi = find(splat, "Hi") :: ImageLabel
	local drips = { find(splat, "Drip1"), find(splat, "Drip2"), find(splat, "Drip3") }
	local blobs = { find(splat, "Blob1"), find(splat, "Blob2"), find(splat, "Blob3") }
	local devGlow = find(devFrame, "Glow") :: ImageLabel
	local devRim = find(devFrame, "Rim") :: ImageLabel
	local devSil = find(devFrame, "Sil") :: ImageLabel
	local devColor = find(devFrame, "Color") :: ImageLabel
	local devHit = find(devFrame, "Hit") :: TextButton
	local pop = find(bubble, "Pop") :: UIScale
	local pill = find(bubble, "Pill") :: Frame
	local shadow = find(bubble, "Shadow") :: Frame
	local tail = find(bubble, "Tail") :: Frame
	local lineLabel = find(bubble, "Text") :: TextLabel
	local tag = find(bubble, "Tag") :: TextLabel
	local label = find(loading, "Label") :: TextLabel
	local percent = find(loading, "Percent") :: TextLabel
	local bar = find(loading, "Bar") :: Frame
	local barStroke = bar:FindFirstChildOfClass("UIStroke") :: UIStroke
	local fillFrame = find(bar, "Fill") :: Frame
	local stripes = find(fillFrame, "Stripes") :: Frame
	local stripesGradient = stripes:FindFirstChildOfClass("UIGradient") :: UIGradient
	local gloss = find(fillFrame, "Gloss") :: Frame
	local flash = find(fillFrame, "Flash") :: Frame
	local head = find(bar, "Head") :: ImageLabel
	local status = find(loading, "Status") :: TextLabel
	local backParts: { GuiObject } = {}
	local glowsBack: { ImageLabel } = {}
	local splatsBack: { ImageLabel } = {}
	for _, d in backdrop:GetDescendants() do
		if d:IsA("ImageLabel") then
			if string.sub(d.Name, 1, 4) == "Glow" then
				table.insert(glowsBack, d)
			elseif string.sub(d.Name, 1, 3) == "Ink" then
				table.insert(splatsBack, d)
			else
				table.insert(backParts, d)
			end
		end
	end
	table.insert(backParts, backdrop)
	table.sort(splatsBack, function(a, b)
		return a.Name < b.Name
	end)

	-- the dev: their avatar, framed so the body sits on the bottom edge at x 196
	local square = dev.Tall / dev.Height
	local devHome = Vector2.new(196 + (0.5 - dev.CenterX) * square, 1080 + dev.Crop - (dev.Bottom - 0.5) * square)
	local avatar = string.format("rbxthumb://type=Avatar&id=%d&w=420&h=420", dev.UserId)
	devRim.Image, devSil.Image, devColor.Image = avatar, avatar, avatar
	devRim.ImageColor3, devGlow.ImageColor3 = dev.Rim, dev.Rim
	devFrame.Size = P(square, square)
	devHit.Position = UDim2.fromScale(dev.CenterX, dev.Bottom - dev.Height / 2)
	devHit.Size = UDim2.fromScale(dev.Width, dev.Height)
	tag.Text = dev.Name .. "  \u{2022}  DEV"
	tag.TextColor3 = dev.Rim
	for i, d in devDrops do
		d.BackgroundColor3 = if i % 2 == 1 then Color3.new(1, 1, 1) else dev.Rim
	end

	-- state
	local self: any = {}
	self.Gui = gui
	self.Revealing = revealing.Event
	self.Done = finished.Event
	local progress = Progress.new()
	local startedAt = clock()
	local now = startedAt
	local phase = "Waiting"
	local artReady = manual
	local cardAt: number? = nil -- S (screen s)
	local logoAt: number? = nil -- G
	local readyAt: number? = nil -- R
	local fadeAt: number? = nil
	local revealed, destroyed, failed, capped = false, false, false, false
	local paced, pacedFullAt, fillShown, fillVelocity, lastTarget = 0, nil :: number?, 0, 0, 0
	local lastStep = now
	local nextWatch = 0
	local connection: RBXScriptConnection? = nil
	local log: { string } = {}
	local frozen = false
	local entries: { Entry } = {}
	local tips: { string } = table.clone(V2.Tips)
	local tipIndex = rng:NextInteger(1, #tips)
	local devLine = 2
	local cycle = 0
	local nextLineAt: number? = nil
	local taps: { number } = {}
	local tapCount = 0
	local secretAt: number? = nil
	local shotAt: number? = nil
	local blur: BlurEffect? = nil
	local sizeCache: { [string]: Vector2 } = {}
	local entryAt: number? = nil -- the bubble's current entry start (for the pop)

	local function seconds(): number
		return now - startedAt
	end
	local function note(text: string)
		table.insert(log, string.format("%.2f %s", seconds(), text))
	end
	local function stamp(name: string, value: any)
		local parent = gui.Parent
		if parent ~= nil and parent:IsA("PlayerGui") then
			parent:SetAttribute(name, value)
		end
	end
	local function say(text: string, kind: string, at: number?)
		table.insert(entries, { At = at or seconds(), Text = text, Kind = kind })
	end
	local function nextScheduled()
		cycle += 1
		-- tip, dev joke, tip, tip, dev joke ...
		if cycle % 3 == 2 and #dev.Lines > 1 then
			devLine = devLine % #dev.Lines + 1
			if devLine == 1 then
				devLine = 2
			end
			say(dev.Lines[devLine], "dev")
		else
			tipIndex = tipIndex % #tips + 1
			say(tips[tipIndex], "tip")
		end
	end

	-- text sizes follow the board (design 1080 px tall)
	local function scaleText()
		local k = board.AbsoluteSize.Y / 1080
		if k <= 0 then
			return
		end
		for _, d in gui:GetDescendants() do
			if d:IsA("TextLabel") then
				local base = tonumber(d:GetAttribute("BaseTextSize"))
				if base ~= nil then
					d.TextSize = math.max(8, math.floor(base * k + 0.5))
				end
			elseif d:IsA("UIStroke") then
				local base = tonumber(d:GetAttribute("BaseThickness"))
				if base ~= nil then
					d.Thickness = base * k
				end
			elseif d:IsA("UICorner") and d.Name == "Corner" then
				d.CornerRadius = UDim.new(0, 26 * k)
			end
		end
		local base = tonumber(tail:GetAttribute("BaseSize")) or 28
		tail.Size = UDim2.fromOffset(base * k, base * k)
	end

	-- the bubble's size for a line (design px, measured at 30 px, up to 820 px wide)
	local function lineSize(text: string): Vector2
		local cached = sizeCache[text]
		if cached ~= nil then
			return cached
		end
		local ok, size = pcall(function(): Vector2
			return TextService:GetTextSize(text, 30, Enum.Font.FredokaOne, Vector2.new(820, 10000))
		end)
		local s = if ok then size else Vector2.new(math.min(820, #text * 15), 38)
		sizeCache[text] = s
		return s
	end

	local function setT(object: GuiObject, alpha: number)
		local r = rest[object]
		if object:IsA("ImageLabel") or object:IsA("ImageButton") then
			object.ImageTransparency = 1 - (1 - r.Image) * alpha
		elseif object:IsA("TextLabel") then
			object.TextTransparency = 1 - (1 - r.Text) * alpha
		else
			object.BackgroundTransparency = 1 - (1 - r.Bg) * alpha
		end
	end

	-- a vertical shine band at `centre` (half-width `band`, the same units as left / width) across a part's own mask
	local function shineOn(part: { Shine: ImageLabel, Gradient: UIGradient }, left: number, width: number, centre: number?, alpha: number, strength: number, band: number)
		if centre == nil or alpha <= 0 then
			part.Shine.ImageTransparency = 1
			return
		end
		local localCentre = (centre - left) / width
		local w = band / width
		part.Shine.ImageTransparency = 1 - strength * alpha
		part.Gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(math.clamp(0.5 - w, 0.001, 0.498), 1),
			NumberSequenceKeypoint.new(0.5, 0),
			NumberSequenceKeypoint.new(math.clamp(0.5 + w, 0.502, 0.999), 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		part.Gradient.Offset = Vector2.new(localCentre - 0.5, 0)
	end

	local function applyDrops(parts: { GuiObject }, drops: { Drop }, t: number, centre: Vector2, radius: number, squash: number, gravity: number, fade: number, inLogo: boolean)
		for i, part in parts do
			local d = drops[i]
			local offset, w, h, rot, a = nil, 0, 0, 0, 0
			if d ~= nil and not low then
				offset, w, h, rot, a = dropAt(t, d, radius, squash, gravity)
			end
			if offset == nil then
				part.BackgroundTransparency = 1
			else
				local p = centre + (offset :: Vector2)
				if inLogo then
					part.Position = UDim2.fromScale(0.5 + p.X / 960, 0.5 + p.Y / 384)
					part.Size = UDim2.fromScale(w / 960, h / 384)
				else
					part.Position = P(p.X, p.Y)
					part.Size = P(w, h)
				end
				part.Rotation = rot
				part.BackgroundTransparency = 1 - a * fade
			end
		end
	end

	-- one frame: everything from the screen's clock `t` (s since it showed) and the bar's fill
	local function render(t: number, fillValue: number)
		local fade = 1
		local push = 1
		if fadeAt ~= nil then
			local u = clamp01((t - fadeAt) / T.FadeDur)
			fade = 1 - u
			push = if reduced then 1 else 1 + 0.12 * outCubic(u)
		end
		local dip = if readyAt ~= nil and not reduced then 1 - 0.03 * math.sin(math.pi * clamp01((t - readyAt - 0.04) / 0.26)) else 1
		-- backdrop: glows drift like a lava lamp, the faint splats land and drift (v1's motion)
		for _, part in backParts do
			local r = rest[part]
			part.BackgroundTransparency = 1 - (1 - r.Bg) * fade
			if part:IsA("ImageLabel") then
				part.ImageTransparency = 1 - (1 - r.Image) * fade
			end
		end
		local drift = {
			{ 70 * math.sin(t / 5.1), 50 * math.cos(t / 6.3) },
			{ 80 * math.cos(t / 6.6), 60 * math.sin(t / 5.4) },
			{ 140 * math.sin(t / 7.3), 30 * math.cos(t / 4.8) },
		}
		for i, g in glowsBack do
			local r = rest[g]
			local d = drift[i] or { 0, 0 }
			g.Position = r.Position + UDim2.fromScale(d[1] / 1920, d[2] / 1080)
			g.ImageTransparency = 1 - (1 - r.Image) * fade * clamp01(t / 0.35)
		end
		for i, s in splatsBack do
			local r = rest[s]
			local u = t - (0.15 + (i - 1) * 0.08)
			if u <= 0 then
				s.ImageTransparency = 1
			else
				local scale = if reduced then 1 else land(u, 0.55, 1.05, 0.22, 0.35)
				local dd = u - 0.57
				local sw, turn = 0, 0
				if dd > 0 and not reduced then
					local k = smooth(clamp01(dd / 1.5))
					sw = k * 0.05 * (math.sin(2 * math.pi * dd / (7 + i * 1.5) + i * 1.9) - math.sin(i * 1.9))
					turn = k * 5 * (math.sin(2 * math.pi * dd / (11 + i * 1.5) + 1.1 + i) - math.sin(1.1 + i))
				end
				local sign = if i % 2 == 1 then 1 else -1
				local turnIn = if reduced then 0 else 12 * sign * (1 - outCubic(clamp01(u / 0.57)))
				s.Size = UDim2.fromScale(r.Size.X.Scale * scale * (1 + sw), r.Size.Y.Scale * scale * (1 + sw))
				s.Rotation = r.Rotation + turnIn + turn * sign
				s.ImageTransparency = 1 - (1 - r.Image) * clamp01(u / 0.15) * fade
			end
		end

		-- the studio card
		local c = if cardAt ~= nil then t - cardAt else -1
		local cardOn = cardAt ~= nil and c > -0.05 and c < T.CardEnd + 0.05
		card.Visible = cardOn
		if cardOn then
			local spotA = clamp01((c + 0.05) / 0.4) * (1 - clamp01((c - T.ExitStart) / 0.5))
			spot.ImageTransparency = 1 - 0.3 * spotA * fade
			local tt = c - T.Land
			local glowA = if tt <= 0 then 0 elseif tt < 0.12 then tt / 0.12 else lerp(1, 0.45, outCubic(clamp01((tt - 0.12) / 0.6)))
			glowA *= 1 - clamp01((c - T.ExitStart) / 0.3)
			bloom.ImageTransparency = 1 - 0.5 * glowA * fade
			local ru = clamp01(tt / 0.5)
			if tt > 0 and ru < 1 and not reduced then
				local d = 500 * lerp(1, 1.75, outCubic(ru))
				ring.Size = P(d, d)
				ringStroke.Transparency = 1 - 0.55 * (1 - ru) * fade
				local k = board.AbsoluteSize.Y / 1080
				ringStroke.Thickness = (18 * (1 - ru) + 1) * k
			else
				ringStroke.Transparency = 1
			end
			applyDrops(cardDrops, CARD_DROPS, tt, CARD, 300, 1, 120, fade, false)
			local fillU = V2.fillAt(c)
			local lineY = lerp(CARD.Y + 205, CARD.Y - 205, fillU)
			local trail = if reduced or low then 0 else 1 - clamp01((c - 0.42) / 0.22)
			local shineU = (c - T.ShineAt) / T.ShineDur
			local shineCentre = if shineU > 0 and shineU < 1 then lerp(CARD.X - 380, CARD.X + 380, shineU) else nil
			for _, name in { "N", "L" } do
				local l = letters[name]
				local p = V2.letterPose(name, c, l.Home, reduced)
				l.Frame.Position = P(p.X, p.Y)
				l.Frame.Size = P(l.Box.X * p.SX, l.Box.Y * p.SY)
				l.Frame.Rotation = p.Rotation
				local a = p.Alpha * fade
				setT(l.Rim, if c < T.FillStart then a else a * (1 - V2.fillAt(c)))
				setT(l.Sil, a)
				-- the fill: revealed from the bottom up to the fill line; afterwards no clipping (the tumble rotates)
				local f = if c < T.FillStart then 0 elseif fillU >= 1 then 1 else clamp01((p.Y + l.Box.Y / 2 - lineY) / l.Box.Y)
				if f <= 0.001 then
					l.Clip.Visible = false
				else
					l.Clip.Visible = true
					l.Clip.ClipsDescendants = f < 1
					l.Clip.Size = UDim2.fromScale(1, f)
					l.Art.Size = UDim2.fromScale(1, 1 / f)
					l.Art.ImageTransparency = 1 - a
				end
				if fillU >= 1 then
					l.Sil.ImageTransparency = 1
				end
				-- the shine band (logo fractions -> this letter's own box)
				local left = (p.X - l.Box.X / 2)
				shineOn(l, left, l.Box.X, shineCentre, a, 0.5, 90)
				for i, g in l.Ghosts do
					local lag = i * 0.03
					local cc = c - lag
					if trail > 0 and cc > 0 then
						local gp = V2.letterPose(name, cc, l.Home, reduced)
						g.Position = P(gp.X, gp.Y)
						g.Size = P(l.Box.X * gp.SX, l.Box.Y * gp.SY)
						g.Rotation = gp.Rotation
						g.ImageTransparency = 1 - ({ 0.22, 0.13, 0.07 })[i] * trail * fade
					else
						g.ImageTransparency = 1
					end
				end
			end
			local ci = clamp01((c - T.CaptionIn) / 0.25) * (1 - clamp01((c - T.CaptionOut) / 0.2))
			caption.TextTransparency = 1 - 0.85 * ci * fade
			caption.Position = rest[caption].Position + UDim2.fromScale(0, 10 * (1 - outCubic(ci)) / 1080)
		end

		-- the game logo
		local g = if logoAt ~= nil then t - logoAt else -1
		logo.Visible = g >= 0
		if g >= 0 then
			local a = clamp01(g / (if reduced then 0.3 else 0.1)) * fade
			local kick = if shotAt ~= nil and not reduced then 1 - 0.035 * bump(t - shotAt, 0.04, 0.2) else 1
			local s = (if reduced then 1 else V2.logoScale(g)) * push * dip * kick
			zoom.Scale = s
			local float = if reduced then 0 else 4 * math.sin(2 * math.pi * (g - 0.5) / 3.2) * smooth(clamp01((g - 0.5) / 1.0))
			logo.Position = rest[logo].Position + UDim2.fromScale(0, float / 1080)
			local ga = if g < 0.25 then 0.55 * g / 0.25 else lerp(0.55, 0.3, outCubic(clamp01((g - 0.25) / 0.6)))
			glowBlue.ImageTransparency = 1 - ga * a
			glowPurple.ImageTransparency = 1 - ga * a
			applyDrops(logoDrops, LOGO_DROPS, g - 0.04, Vector2.zero, 420, 0.45, 90, fade, true)
			local k = (g - 1.0) % T.ShineEvery
			local centre = if g > 1.0 and k < 0.8 and not reduced then lerp(-0.15, 1.15, k / 0.8) else nil
			for _, h in halves do
				h.Art.ImageTransparency = 1 - a
				local r = rest[h.Frame]
				shineOn(h, r.Position.X.Scale - r.Size.X.Scale / 2, r.Size.X.Scale, centre, a, 0.42, 0.085)
			end
			-- the shot easter egg: the lock-on ring
			local su = if shotAt ~= nil then t - shotAt else -1
			if su >= 0 and su < 0.6 then
				local rr = lerp(140, 70, outCubic(clamp01(su / 0.18)))
				local side = rr / 0.414
				reticle.Size = UDim2.fromScale(side / 960, side / 384)
				reticle.ImageTransparency = 1 - (1 - clamp01((su - 0.35) / 0.25)) * fade
			else
				reticle.ImageTransparency = 1
			end
		end

		-- the shot easter egg: the splat on the screen
		local hit = if shotAt ~= nil then t - (shotAt :: number) - 0.1 else -1
		if hit > 0 and hit < 2.1 then
			local s = land(hit, 0.2, 1.06, 0.08, 0.14)
			local dry = clamp01((hit - 1.3) / 0.6)
			local a = 0.94 * (1 - dry * dry) * fade
			splatMain.Size = UDim2.fromScale(s, s)
			splatMain.ImageTransparency = 1 - a
			splatHi.Size = UDim2.fromScale(110 / 380 * s, 110 / 380 * s)
			splatHi.ImageTransparency = 1 - 0.55 * a
			for i, d in drips do
				local len = ({ 170, 250, 120 })[i] * outCubic(clamp01((hit - 0.12) / 1.2))
				local r = rest[d]
				d.Size = UDim2.fromScale(r.Size.X.Scale, len / 380)
				d.BackgroundTransparency = 1 - a
				local b = blobs[i]
				b.Position = UDim2.fromScale(r.Position.X.Scale, r.Position.Y.Scale + len / 380)
				b.BackgroundTransparency = 1 - a
			end
			applyDrops(splatDrops, SPLAT_DROPS, hit, Vector2.new(1490, 250), 170, 1, 260, fade, false)
		else
			splatMain.ImageTransparency = 1
			splatHi.ImageTransparency = 1
			for i, d in drips do
				d.BackgroundTransparency = 1
				blobs[i].BackgroundTransparency = 1
			end
			for _, d in splatDrops do
				d.BackgroundTransparency = 1
			end
		end

		-- the dev
		local enter = outQuint(clamp01((t - T.UiIn) / T.UiInDur))
		local up, sx, sy, rot = V2.hop(t, if reduced then {} else taps)
		local breathe = if reduced then 1 else 1 + 0.012 * math.sin(2 * math.pi * t / 2.6)
		local sway = if reduced then 0 else 0.8 * math.sin(2 * math.pi * t / 4.1)
		local drop = (1 - enter) * (dev.Tall + 40)
		devFrame.Position = P(devHome.X, devHome.Y + drop - up)
		devFrame.Size = P(square * sx, square * sy * breathe)
		devFrame.Rotation = sway + rot
		local devA = (if reduced then clamp01((t - T.UiIn) / 0.3) else 1) * fade
		local colour = 0
		if secretAt ~= nil then
			colour = clamp01((t - secretAt) / 0.35) * (1 - clamp01((t - secretAt - T.SecretHold) / 0.4))
		end
		devRim.ImageTransparency = 1 - devA
		devSil.ImageTransparency = 1 - devA
		devColor.ImageTransparency = 1 - colour * devA
		devGlow.ImageTransparency = 1 - (1 - rest[devGlow].Image) * devA * (1 + colour)
		applyDrops(devDrops, DEV_DROPS, if secretAt ~= nil then t - secretAt else -1, Vector2.new(196, 1080 - dev.Tall * 0.55), 150, 1, 200, fade, false)

		-- the bubble
		local entry = V2.line(entries, t)
		local bubbleIn = t - (T.UiIn + 0.3)
		if entry == nil or bubbleIn <= 0 then
			bubble.Visible = false
		else
			local e = entry :: Entry
			bubble.Visible = true
			local size = lineSize(e.Text)
			local w, h = size.X + 56, math.max(64, size.Y + 26)
			bubble.Size = P(w, h)
			lineLabel.Size = UDim2.fromScale(math.min(1, size.X / w * 1.03), math.min(1, (size.Y + 4) / h))
			local lines = math.max(1, math.floor(size.Y / 36 + 0.5))
			bubble.Position = P(344, 1004 - (lines - 1) * 19)
			lineLabel.Text = e.Text
			lineLabel.MaxVisibleGraphemes = V2.typed(e.Text, t - e.At)
			local age = t - e.At
			local peak = if e.Kind == "tap" or e.Kind == "secret" then 1.08 else 1.04
			pop.Scale = if reduced then 1 else land(bubbleIn, 0.6, 1.05, 0.12, 0.2) * punch(age, peak, 0.06, 0.18)
			local colourFill = if e.Kind == "secret" then Color3.fromRGB(255, 246, 201) else Color3.new(1, 1, 1)
			pill.BackgroundColor3 = colourFill
			tail.BackgroundColor3 = colourFill
			local ba = (if reduced then clamp01(bubbleIn / 0.3) else 1) * fade
			pill.BackgroundTransparency = 1 - ba
			tail.BackgroundTransparency = 1 - ba
			shadow.BackgroundTransparency = 1 - (1 - rest[shadow].Bg) * ba
			lineLabel.TextTransparency = 1 - ba
			tag.TextTransparency = 1 - ba
		end

		-- the loading block
		local lk = outQuint(clamp01((t - T.UiIn) / T.UiInDur))
		local la = (if reduced then clamp01((t - T.UiIn) / 0.3) else lk) * fade
		loading.Position = rest[loading].Position + UDim2.fromScale(0, (if reduced then 0 else (1 - lk) * 140) / 1080)
		local ready = readyAt ~= nil and t >= readyAt
		label.Text = if ready then "READY!" else "LOADING"
		local rp = if ready and not reduced then punch(t - (readyAt :: number), 1.18, 0.06, 0.22) else 1
		label.TextSize = math.max(1, math.floor((tonumber(label:GetAttribute("BaseTextSize")) or 36) * board.AbsoluteSize.Y / 1080 * rp + 0.5))
		label.TextTransparency = 1 - la
		percent.Text = math.floor(fillValue * 100 + 0.5) .. "%"
		percent.TextTransparency = 1 - la
		bar.BackgroundTransparency = 1 - (1 - rest[bar].Bg) * la
		barStroke.Transparency = 1 - 0.95 * la
		local fw = 412 * fillValue
		fillFrame.Visible = fillValue > 0.01
		fillFrame.Size = UDim2.fromScale(math.max(16, fw) / 420, 16 / 24)
		fillFrame.BackgroundTransparency = 1 - la
		gloss.BackgroundTransparency = 1 - 0.28 * la
		stripes.BackgroundTransparency = 1 - 0.16 * la
		-- moving stripes: one every 48 px of fill, scrolling right
		local spacing = math.max(48, fw / 4)
		local count = math.clamp(math.floor(math.max(16, fw) / spacing), 1, 4)
		local keys = { NumberSequenceKeypoint.new(0, 1) }
		local offset = ((t * 60) % spacing) / math.max(16, fw)
		for i = -1, count - 1 do
			local x0 = (i * spacing) / math.max(16, fw) + offset
			local x1 = x0 + 14 / math.max(16, fw)
			if x0 > 0.001 and x1 < 0.999 then
				table.insert(keys, NumberSequenceKeypoint.new(x0, 1))
				table.insert(keys, NumberSequenceKeypoint.new(x0 + 0.0005, 0))
				table.insert(keys, NumberSequenceKeypoint.new(x1, 0))
				table.insert(keys, NumberSequenceKeypoint.new(x1 + 0.0005, 1))
			end
		end
		table.insert(keys, NumberSequenceKeypoint.new(1, 1))
		if #keys <= 20 then
			stripesGradient.Transparency = NumberSequence.new(keys)
		end
		flash.BackgroundTransparency = if ready then 1 - 0.7 * clamp01(1 - (t - (readyAt :: number)) / 0.35) * la else 1
		local hr = rest[head]
		head.Position = UDim2.fromScale((4 + fw) / 420, hr.Position.Y.Scale)
		head.Rotation = fillValue * 260
		head.ImageTransparency = if fillValue > 0.01 then 1 - la else 1
		local text = "Let's go!"
		if failed then
			text = "Something went wrong. Rejoin if the game doesn't start."
		elseif capped then
			text = "Almost there..."
		elseif not ready then
			for _, s in STATUS do
				if fillValue < s[1] then
					text = s[2]
					break
				end
			end
		end
		status.Text = text
		status.TextTransparency = 1 - (1 - rest[status].Text) * la
	end

	-- Join and Boot from the game (v1's watch)
	local function watchGame()
		if not watch or now < nextWatch then
			return
		end
		nextWatch = now + 0.2
		if (if o.Loaded ~= nil then o.Loaded() else game:IsLoaded()) then
			self:Finish("Join")
		end
		local state: any
		if o.BootState ~= nil then
			state = o.BootState()
		else
			local player = Players.LocalPlayer
			local scripts = if player ~= nil then player:FindFirstChildOfClass("PlayerScripts") else nil
			local client = if scripts ~= nil then scripts:FindFirstChild("Client") else nil
			state = if client ~= nil then client:GetAttribute("BootState") else nil
		end
		if state == "Ready" then
			self:Finish("Boot")
		elseif state == "Failed" and not failed then
			failed = true
			note("boot failed")
		end
	end

	local function finishUp()
		if destroyed then
			return
		end
		destroyed = true
		phase = "Done"
		if connection ~= nil then
			connection:Disconnect()
			connection = nil
		end
		if not revealed then
			revealed = true
			revealing:Fire()
			core.Emit(self, "Revealing")
		end
		note("done")
		stamp("LoadingDoneAt", seconds())
		if not manual then
			print("[LoadingScreen] V2 " .. dev.Id .. ": " .. table.concat(log, ", "))
		end
		finished:Fire()
		core.Emit(self, "Done")
		gui:Destroy()
	end

	local function startBlur()
		if reduced or manual or blur ~= nil then
			return
		end
		local b = Instance.new("BlurEffect")
		b.Name = "LoadingRevealBlur"
		b.Size = T.BlurMax
		b.Parent = Lighting
		blur = b
		local tween = TweenService:Create(b, TweenInfo.new(if short then T.ShortBlurDur else T.BlurDur, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out, 0, false, T.FadeDur * 0.6), { Size = 0 })
		tween.Completed:Connect(function()
			b:Destroy()
		end)
		tween:Play()
	end

	local function step()
		if destroyed or frozen then
			return
		end
		local t = seconds()
		watchGame()
		if o.Fake ~= nil and t >= (o.Fake :: number) then
			for _, spec in Stages do
				self:Finish(spec.Name)
			end
		end
		for _, name in Progress.step(progress, now) do
			note(name .. " timed out")
		end
		-- the bar (v1's pacing: from 0 once it is in, FillRate at most, never backwards; and no faster than an even fill to
		-- 100 % at fillBy, so a quick join still fills over the whole minimum time)
		local target = Progress.target(progress)
		lastTarget = math.max(lastTarget, target)
		local elapsed = math.max(0, now - lastStep)
		local dt = math.min(1 / 15, elapsed)
		lastStep = now
		if t >= T.UiIn + T.UiInDur * 0.6 then
			paced = math.min(lastTarget, paced + Times.FillRate * math.min(elapsed, 0.25), clamp01(t / fillBy))
		end
		if paced >= 1 - 1e-6 and pacedFullAt == nil then
			pacedFullAt = now
		end
		local omega = 16
		fillVelocity += (omega * omega * (paced - fillShown) - 2 * omega * fillVelocity) * dt
		fillShown = math.clamp(fillShown + fillVelocity * dt, fillShown, math.max(paced, fillShown))
		if fillShown >= paced then
			fillVelocity = 0
		end
		-- phases
		if phase == "Waiting" and (artReady or t >= 2) then
			if short then
				logoAt = t + 0.05
				phase = "Logo"
			else
				cardAt = t
				logoAt = t + T.GameAt
				phase = "Card"
			end
			nextLineAt = T.FirstLine
			note("intro")
			stamp("LoadingIntroAt", t)
		end
		if phase == "Card" and logoAt ~= nil and t >= logoAt then
			phase = "Logo"
		end
		if nextLineAt ~= nil and t >= (nextLineAt :: number) then
			if #entries == 0 then
				say(if rare then V2.RareLine else dev.Lines[1], "dev", t)
			else
				nextScheduled()
			end
			nextLineAt = t + T.LineEvery
		end
		if (phase == "Logo" or phase == "Idle") and readyAt == nil then
			phase = "Idle"
			local complete = Progress.complete(progress)
			if not capped and t >= Times.Cap then
				capped = true
				note("cap")
			end
			local filled = fillShown >= Times.FillDone or (pacedFullAt ~= nil and now - (pacedFullAt :: number) >= Times.FillWait)
			local minAfter = if short then T.ShortMinAfterLogo else T.MinAfterLogo
			local logoLong = logoAt ~= nil and t >= (logoAt :: number) + minAfter
			local longEnough = t >= readyEarliest
			if (complete and filled and logoLong and longEnough) or capped or (failed and t >= Times.FailedWait) then
				readyAt = t
				phase = "Outro"
				note("ready")
				stamp("LoadingOutroAt", t)
			end
		end
		if readyAt ~= nil and fadeAt == nil and t >= (readyAt :: number) + readyHold then
			fadeAt = t
			revealed = true
			note("reveal")
			stamp("LoadingRevealAt", t)
			startBlur()
			revealing:Fire()
			core.Emit(self, "Revealing")
		end
		if fadeAt ~= nil and t >= (fadeAt :: number) + T.FadeDur then
			finishUp()
			return
		end
		render(t, fillShown)
	end

	local function guarded()
		local ok, err = pcall(step)
		if not ok then
			warn("[LoadingScreen] V2 step failed, leaving: " .. tostring(err))
			self:Abort(tostring(err))
		end
	end

	-- the easter eggs
	function self.Tap(_self: any)
		if destroyed or revealed then
			return
		end
		local t = seconds()
		table.insert(taps, t)
		if secretAt ~= nil and t < (secretAt :: number) + T.SecretHold + 0.4 then
			return
		end
		tapCount += 1
		if tapCount >= 5 then
			tapCount = 0
			secretAt = t
			say(dev.Secret, "secret", t)
			nextLineAt = t + T.SecretHold + 2
		else
			say(V2.TapLines[tapCount], "tap", t)
			nextLineAt = t + T.TapReply
		end
	end

	function self.Shoot(_self: any)
		if destroyed or revealed or logoAt == nil or seconds() < (logoAt :: number) then
			return
		end
		local t = seconds()
		if shotAt ~= nil and t < (shotAt :: number) + 2.2 then
			return
		end
		shotAt = t
		say(V2.ShotLine, "dev", t + 0.12)
		nextLineAt = t + T.TapReply
	end
	devHit.Activated:Connect(function()
		self:Tap()
	end)
	oButton.Activated:Connect(function()
		self:Shoot()
	end)

	-- API (v1's Screen)
	function self.StepAt(_self: any, t: number)
		now = startedAt + t
		guarded()
	end

	function self.Pose(_self: any, kind: string, t: number, fillValue: number?)
		frozen = true
		if cardAt == nil then
			cardAt = 0.35
			logoAt = 0.35 + T.GameAt
		end
		local at = t
		if kind == "intro" or kind == "card" then
			at = (cardAt :: number) + t
		elseif kind == "outro" then
			readyAt = 20
			fadeAt = 20 + T.ReadyHold
			at = 20 + t
		end
		if #entries == 0 then
			say(dev.Lines[1], "dev", T.FirstLine)
		end
		now = startedAt + at
		render(at, fillValue or fillShown)
	end

	function self.Report(_self: any, stage: string, fraction: number)
		Progress.report(progress, stage, fraction)
	end

	function self.Finish(_self: any, stage: string)
		local s = progress.Stages[stage]
		if s == nil or s.Done then
			return
		end
		Progress.finish(progress, stage, now)
		note(stage)
	end

	function self.SetTips(_self: any, list: { string })
		if type(list) == "table" and #list > 0 then
			tips = table.clone(list)
			tipIndex = rng:NextInteger(1, #tips)
		end
	end

	function self.ForceOutro(_self: any)
		for _, spec in Stages do
			self:Finish(spec.Name)
		end
		frozen = false
		if logoAt == nil then
			logoAt = seconds()
		end
		if readyAt == nil then
			readyAt = seconds()
			phase = "Outro"
		end
	end

	function self.IsHolding(_self: any): boolean
		return not destroyed and not revealed
	end

	function self.IsDone(_self: any): boolean
		return destroyed
	end

	function self.Inspect(_self: any): { [string]: any }
		local stages = {}
		for _, spec in Stages do
			local s = progress.Stages[spec.Name]
			stages[spec.Name] = { Fraction = math.floor(s.Fraction * 1000) / 1000, Done = s.Done, TimedOut = s.TimedOut }
		end
		local e = V2.line(entries, seconds())
		return {
			Style = "V2",
			Phase = phase,
			MinSeconds = minSeconds,
			Mode = mode,
			Reduced = reduced,
			Low = low,
			Dev = dev.Id,
			Rare = rare,
			Shown = seconds(),
			Target = lastTarget,
			Paced = paced,
			Fill = fillShown,
			Stages = stages,
			Status = status.Text,
			Line = if e ~= nil then e.Text else nil,
			Lines = #entries,
			Taps = #taps,
			Secret = secretAt ~= nil,
			Shot = shotAt ~= nil,
			Failed = failed,
			Capped = capped,
			Revealed = revealed,
			CardAt = cardAt,
			LogoAt = logoAt,
			ReadyAt = readyAt,
			Log = table.clone(log),
		}
	end

	function self.Abort(_self: any, reason: string?)
		note("abort " .. tostring(reason))
		if blur ~= nil then
			(blur :: BlurEffect):Destroy()
		end
		finishUp()
	end

	function self.Destroy(_self: any)
		if connection ~= nil then
			connection:Disconnect()
			connection = nil
		end
		destroyed = true
		if blur ~= nil then
			(blur :: BlurEffect):Destroy()
		end
		gui:Destroy()
	end

	-- show it: the backdrop draws at once; the card waits for its art (2 s at most)
	board:GetPropertyChangedSignal("AbsoluteSize"):Connect(scaleText)
	gui.Parent = o.Parent or (function(): Instance?
		local player = Players.LocalPlayer
		return if player ~= nil then player:WaitForChild("PlayerGui", 10) else nil
	end)()
	scaleText()
	stamp("LoadingShownAt", 0)
	render(0, 0)
	if not manual then
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync({ gui })
			end)
			artReady = true
		end)
		connection = RunService.RenderStepped:Connect(function()
			now = clock()
			guarded()
		end)
	end
	return self
end

return V2
