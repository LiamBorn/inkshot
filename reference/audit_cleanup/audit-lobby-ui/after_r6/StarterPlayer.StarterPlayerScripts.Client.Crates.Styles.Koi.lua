--!strict
--[[
	Styles.Koi — the Koi Crate's own opening (skin crates build, helper KC, 2026-10-12; build/KOI_CONTRACT.md,
	reference/skin_crates/PLAN.md §14, ported from reference/skin_crates/preview/src/koiSession.js, the design the
	user approved from its videos). CrateShow.play hands every crate whose CrateMath.styleOf is "Koi" to
	Koi.build(ctx); the handle, the one-shots, the BulkMoveTo list and the cleanup stay CrateShow's.

	  Koi.build(ctx) -> Show      builds EVERY instance up front (nothing is created after play)
	  show.Step(t, moves, camera, chest)   poses every crate for show time t (pure in t, BulkMoveTo via `moves`)
	  show.States(done) -> { CrateState }  CrateShow's per-crate state + LidAngle, LatchAngle, Sink
	  show.Phase(t) -> string     Drop / Settle / Charge / Unlock / Reveal / Collect / Slam / Sink
	  show.Shake(t) -> Vector3    the opener's camera kick (koiSession shake: lands, unlock, open)
	  Koi.swing(dt, to, over, dur?) -> number   the lid's overshoot spring (pure)
	  Koi.Colors                  RED / PEARL / GOLD / NAVY

	The crate is a clone of ReplicatedStorage.CrateModels.KoiCrate (CrateModels.build, scaled to
	CrateMath.footprint = 8.26 x CrateMath.scaleOf). Body stays rigid; Lid and Latch turn about their own GetPivot()
	(the hinges): part = root * hinge * CFrame.Angles(angle, 0, 0) * rest. A positive lid angle swings its top back
	(open ~1.85 rad), a negative latch angle flips the hasp forward and down (~-1.95 rad).
	Timeline (CrateMath.times(count, best, "KoiCrate")): red marker, heavy drop with a quarter-turn yaw into place
	(front = latch side faces the opener) and a red streak; land = squash + hop, the lid chatters and the latch
	rattles, a navy + red ink splat, pearl globs, three ripple rings (pearl, red, pearl); charge = shake + 3 thumps that
	crack the lid 0.12 / 0.2 / 0.3 rad while the Seam (Neon) and the chest's GlowLight leak CrateMath.tierShown's
	colour; Unlock = the latch flips (backOut) with gold sparks + flash; Open = the lid swings (overshoot spring) with
	a flash, globs, ring, Rare+ beam, Epic+ sparkles, Legendary+ confetti, and two koi spirits (red, pearl: a Neon head
	on a moving part pulling a tapering Trail, plus a soft glow) leap out, circle the gun and dart up; Reveal = the
	gun rises out of the chest lying along its length, tilts upright, spins once to face the viewer and moves toward
	the crate's front, its card pops above; Collect = the gun flies to the opener; Slam = the lid slams and the latch
	snaps back up; Sink = the crate sinks through three ripple rings and pearl sparkles.
	Lite LOD: the crate (its seam leak included), the Rare+ beam and the card only: no gun, spirits, sparks, ripples,
	splats, globs, glow sprite or lights.
	(audit 2026-11-14, round 6, client_ui_meta#31) ctx.LiteNow() true (CrateShow's handle:SetLod("Lite") on a Full show):
	from the next Step the spirits, the chest light and the gun stop (CrateShow stops the effects added here).
	Reuses CrateFx (rings, ribbon, splat, bursts, glow, sparkles, confetti, part, put, Ease) and CrateReveal (gun,
	card, label); one anchor part per crate holds the beam / card / glow and is the sink sparkles' volume.
	Budget: ~56 instances per Full crate + card (x10 Full ~ 600, lead cap 650).
	Owner: skin crates build, helper KC (reference/skin_crates/build/KC/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath)
local Crates = script.Parent.Parent
local CrateFx = require(Crates.CrateFx)
local CrateModels = require(Crates.CrateModels)
local CrateReveal = require(Crates.CrateReveal)
local CrateInk = require(Crates.CrateInk) -- (crate VFX v2, 2026-10-12)

local Ease = CrateFx.Ease
local clamp, lerp, easeIn, easeOut, backOut = Ease.clamp, Ease.lerp, Ease.easeIn, Ease.easeOut, Ease.backOut
local put = CrateFx.put
local HIDDEN = CrateFx.HIDDEN
local K = CrateMath.Koi

export type Context = {
	Data: any,
	Items: { any },
	Count: number,
	Best: number,
	Times: CrateMath.Times,
	Positions: { Vector3 },
	Origin: Vector3,
	Folder: Folder,
	Lite: boolean,
	Ink: any?, -- (crate VFX v2) CrateInk.Effects: draw with the game's ink VFX (nil = the hand-made effects)
	OpenerPosition: (() -> Vector3?)?,
	Accent: Color3,
	AddEffect: (effect: CrateFx.Effect) -> (),
	OneShot: (at: number, name: string, fire: () -> ()) -> (),
	LiteNow: (() -> boolean)?, -- (audit 2026-11-14, round 6, client_ui_meta#31) true once CrateShow's handle:SetLod("Lite") ran
}

export type Show = {
	Step: (t: number, moves: CrateFx.MoveList, camera: Vector3, chest: Vector3) -> (),
	States: (done: boolean) -> { any },
	Phase: (t: number) -> string,
	Shake: (t: number) -> Vector3,
}

local Koi = {}

local RED = Color3.fromHex("#FF3B3B")
local PEARL = Color3.fromHex("#FFF3E2")
local GOLD = Color3.fromHex("#FFC93D")
local NAVY = Color3.fromHex("#1B1F3A")
Koi.Colors = table.freeze({ RED = RED, PEARL = PEARL, GOLD = GOLD, NAVY = NAVY })

Koi.OpenAngle = 1.85 -- the lid's rest angle once open (106 deg)
Koi.Overshoot = 0.2 -- the swing's overshoot
Koi.LatchAngle = -1.95 -- the latch flipped down (-112 deg)
Koi.Cracks = table.freeze({ 0.12, 0.2, 0.3 }) -- the lid cracks open on each thump (rad)
Koi.Leap = 1.9 -- seconds a koi spirit lives
Koi.LeapDelay = 0.06 -- after Open
Koi.MaxGlobs = 32

local TAU = math.pi * 2
local SEAM_INSET = Vector3.new(0.9, 1, 0.84) -- the clone's Seam, inside the chest's walls
local CARD_LIFT = 1.5 -- (lead) every second card (by drop index) sits higher when several crates open

------------------------------------------------------------------------------------------------
-- Pure helpers (koiSession.js)
------------------------------------------------------------------------------------------------

local function easeInOut(x: number): number
	local k = clamp(x)
	return if k < 0.5 then 4 * k * k * k else 1 - ((-2 * k + 2) ^ 3) / 2
end

-- the lid swing: a damped spring from 0 toward `to`, overshooting by `over` (koiSession swing)
function Koi.swing(dt: number, to: number, over: number, dur: number?): number
	if dt <= 0 then
		return 0
	end
	local k = dt / (dur or 0.85)
	if k < 0.3 then
		return (to + over) * easeOut(k / 0.3)
	end
	local s = (k - 0.3) / 0.7
	return to + over * math.exp(-s * 5) * math.cos(s * 11)
end

local function scaledSize(size: Vector3, share: Vector3, sxz: number, sy: number): Vector3
	return Vector3.new(
		size.X * (sxz + (sy - sxz) * share.X),
		size.Y * (sxz + (sy - sxz) * share.Y),
		size.Z * (sxz + (sy - sxz) * share.Z)
	)
end

local function still(a: CFrame?, b: CFrame): boolean
	if a == nil then
		return false
	end
	local last = a :: CFrame
	return (last.Position - b.Position).Magnitude < 1e-4
		and last.LookVector:Dot(b.LookVector) > 1 - 1e-8
		and last.UpVector:Dot(b.UpVector) > 1 - 1e-8
end

-- the koi's body colours along its Trail (0 = the head): patches of the other koi colour (koiSession dots 3-4, 9-10)
local function koiColors(base: Color3, spot: Color3): ColorSequence
	local function at(x: number, c: Color3): ColorSequenceKeypoint
		return ColorSequenceKeypoint.new(x, c)
	end
	return ColorSequence.new({
		at(0, base),
		at(0.125, base),
		at(0.14, spot),
		at(0.2, spot),
		at(0.215, base),
		at(0.41, base),
		at(0.425, spot),
		at(0.485, spot),
		at(0.5, base),
		at(1, base),
	})
end

-- head 0.7, body 0.95, tail 0.35, fin 0.75 of the width (koiSession sprite sizes along the body)
local KOI_WIDTH = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.74),
	NumberSequenceKeypoint.new(0.2, 1),
	NumberSequenceKeypoint.new(0.8, 0.37),
	NumberSequenceKeypoint.new(1, 0.79),
})

------------------------------------------------------------------------------------------------
-- Koi spirits: a Neon head part on the leap path, pulling a tapering Trail, with a soft glow sprite
------------------------------------------------------------------------------------------------

type Fish = {
	Head: Part,
	Trail: Trail,
	Glow: BillboardGui,
	Image: ImageLabel,
	Phase: number,
	GlowSize: number,
	Placed: boolean,
	Fade: number,
}

local function buildFish(parent: Instance, color: Color3, spot: Color3, phase: number, scale: number): Fish
	local unit = math.max(0.8, scale * 1.6)
	local width = 0.95 * unit
	local headSize = 0.62 * unit
	local head = CrateFx.part("KoiHead", parent, Vector3.new(headSize, headSize, headSize))
	head.Shape = Enum.PartType.Ball
	head.Material = Enum.Material.Neon
	head.Color = color
	local top = Instance.new("Attachment")
	top.Name = "TrailTop"
	top.Position = Vector3.new(0, width / 2, 0)
	top.Parent = head
	local bottom = Instance.new("Attachment")
	bottom.Name = "TrailBottom"
	bottom.Position = Vector3.new(0, -width / 2, 0)
	bottom.Parent = head
	local trail = Instance.new("Trail")
	trail.Name = "KoiTrail"
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.FaceCamera = true
	trail.Lifetime = 0.32 -- koiSession: 22 body dots x 0.0075 of the 1.9 s leap
	trail.MinLength = 0.04
	trail.LightEmission = 0
	trail.LightInfluence = 0
	trail.Brightness = 1.15
	trail.Color = koiColors(color, spot)
	trail.WidthScale = KOI_WIDTH
	trail.Transparency = NumberSequence.new(0)
	trail.Enabled = false
	trail.Parent = head
	local glow = Instance.new("BillboardGui")
	glow.Name = "KoiGlow"
	glow.Adornee = head
	glow.LightInfluence = 0
	glow.Brightness = 1.6
	glow.AlwaysOnTop = false
	glow.ClipsDescendants = false
	local glowSize = 0.7 * unit * 3.2
	glow.Size = UDim2.new(glowSize, 0, glowSize, 0)
	glow.Enabled = false
	glow.Active = false
	local image = Instance.new("ImageLabel")
	image.Name = "Sprite"
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.Image = CrateFx.GlowImage
	image.ImageColor3 = color
	image.ImageTransparency = 0.45
	image.Parent = glow
	glow.Parent = head
	return {
		Head = head,
		Trail = trail,
		Glow = glow,
		Image = image,
		Phase = phase,
		GlowSize = glowSize,
		Placed = false,
		Fade = 1,
	}
end

------------------------------------------------------------------------------------------------
-- One crate's run
------------------------------------------------------------------------------------------------

type Run = {
	Index: number,
	Item: any,
	Order: number,
	Color: Color3,
	Pos: Vector3,
	Yaw: number, -- front (-Z, the latch side) toward the opener
	Front: Vector3,
	Scale: number,
	Top: number, -- the gun's rest height over the floor
	Drop: number,
	Fall: number,
	Land: number,
	FallFrom: number,
	Spin: number,
	Phase: number,
	Crate: CrateModels.Crate,
	LidHinge: CFrame,
	LidRests: { CFrame }, -- lid pieces relative to the hinge
	LatchHinge: CFrame?,
	Seam: BasePart?,
	Light: PointLight?,
	Anchor: Part,
	Glow: CrateFx.Glow?,
	Gun: CrateReveal.Gun?,
	Card: CrateReveal.Card?,
	Fish: { Fish },
	-- live state
	Shown: boolean,
	Sxz: number,
	Sy: number,
	LastRoot: CFrame?,
	LastLid: number,
	LastLatch: number,
	LidAngle: number,
	LatchAngle: number,
	Sink: number,
	SeamTier: number?,
	SeamColor: Color3?,
	SeamClear: number,
	LightOn: boolean,
	GunShown: boolean,
	CardShown: boolean,
}

local function hideRun(run: Run, moves: CrateFx.MoveList)
	run.LastRoot = nil
	if run.Shown then
		run.Shown = false
		local crate = run.Crate
		for _, piece in crate.Body do
			put(moves, piece.Part, HIDDEN)
		end
		for _, piece in crate.Lid do
			put(moves, piece.Part, HIDDEN)
		end
		for _, piece in crate.Latch do
			put(moves, piece.Part, HIDDEN)
		end
	end
	if run.Light ~= nil and run.LightOn then
		run.LightOn = false;
		(run.Light :: PointLight).Enabled = false
	end
	if run.Gun ~= nil and run.GunShown then
		run.GunShown = false;
		(run.Gun :: CrateReveal.Gun).Show(nil, 1)
	end
	if run.Card ~= nil and run.CardShown then
		run.CardShown = false;
		(run.Card :: CrateReveal.Card).Set(false, 0, 0, 0, 0)
	end
end

------------------------------------------------------------------------------------------------
-- build
------------------------------------------------------------------------------------------------

function Koi.build(ctx: Context): Show
	local times = ctx.Times
	local count, lite = ctx.Count, ctx.Lite
	local folder = ctx.Folder
	local crateId = (ctx.Data :: any).CrateId :: string
	local C, U, O, H, End = times.Charge, times.Unlock, times.Open, times.Collect, times.End
	local slamAt: number = times.Slam or (H + K.SlamDelay)
	local sinkAt: number = times.Sink or (slamAt + K.Slam + K.SinkDelay)
	local scale = CrateMath.scaleOf(crateId, count)
	local footprint = CrateMath.footprint(crateId, count)
	local cardMin = if count >= 5 then 3 else 1
	local gunLength = if count == 1 then 5.4 else 4.0
	local cardWidth = if count == 1 then 8.4 elseif count <= 4 then 5.6 else 5.2
	local origin = ctx.Origin
	local ink = ctx.Ink -- (crate VFX v2)
	local runs: { Run } = {}

	for k = 1, count do
		local item = ctx.Items[k]
		local pos = ctx.Positions[k]
		local rng = CrateMath.seedRandom(item.Seed)
		local order = CrateConfig.tierOrder(item.Rarity)
		local rc = CrateFx.tierColor(order)
		local s = scale
		local toOpener = Vector3.new(origin.X - pos.X, 0, origin.Z - pos.Z)
		local yaw = if toOpener.Magnitude > 0.05 then math.atan2(-toOpener.X, -toOpener.Z) else 0
		local crate = CrateModels.build(crateId, footprint)
		crate.Model.Name = "Crate" .. k
		crate.Model.Parent = folder
		local anchor = CrateFx.part("FxAnchor" .. k, folder, Vector3.new(6 * s, 0.3, 6 * s))
		anchor.Transparency = 1
		anchor.CFrame = CFrame.new(pos)
		-- the lid's pieces relative to its hinge; the latch's are already relative to its own (CrateModels)
		local lidHinge = crate.LidHinge
		local lidRests: { CFrame } = {}
		for i, piece in crate.Lid do
			lidRests[i] = lidHinge:ToObjectSpace(crate.LidRest * piece.Rest)
		end
		local light = crate.Model:FindFirstChild("GlowLight", true)
		local run: Run = {
			Index = k,
			Item = item,
			Order = order,
			Color = rc,
			Pos = pos,
			Yaw = yaw,
			Front = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)),
			Scale = s,
			Top = 2.5 * s + 2.6,
			Drop = times.Drops[k],
			Fall = times.Falls[k],
			Land = times.Lands[k],
			FallFrom = 30 + rng:NextNumber() * 6,
			Spin = (if rng:NextNumber() < 0.5 then -1 else 1) * (0.8 + rng:NextNumber() * 0.5),
			Phase = rng:NextNumber() * 100,
			Crate = crate,
			LidHinge = lidHinge,
			LidRests = lidRests,
			LatchHinge = crate.LatchHinge,
			Seam = crate.Seam,
			Light = if light ~= nil and light:IsA("PointLight") then light else nil,
			Anchor = anchor,
			Glow = nil,
			Gun = nil,
			Card = nil,
			Fish = {},
			Shown = true, -- built at the origin: the first Step parks it until its fall
			Sxz = -1,
			Sy = -1,
			LastRoot = nil,
			LastLid = 0,
			LastLatch = 0,
			LidAngle = 0,
			LatchAngle = 0,
			Sink = 0,
			SeamTier = nil,
			SeamColor = nil,
			SeamClear = 1,
			LightOn = false,
			GunShown = false,
			CardShown = false,
		}
		table.insert(runs, run)
		if run.Light ~= nil then
			local glowLight = run.Light :: PointLight
			glowLight.Enabled = false
			glowLight.Shadows = false
		end
		if run.Seam ~= nil then
			-- the template's Seam spans the body's outer box (handles included): inset on this clone so the leak
			-- never pokes through the end walls
			local seam = run.Seam :: BasePart
			seam.Transparency = 1
			for _, piece in crate.Body do
				if piece.Part == seam then
					piece.Size = piece.Size * SEAM_INSET
					seam.Size = piece.Size
				end
			end
		end
		local seamPart: BasePart = crate.Seam or anchor
		local latchPart: BasePart = if #crate.Latch > 0 then crate.Latch[1].Part else anchor
		local turn = CFrame.Angles(0, yaw, 0)
		local latchAt = (if crate.LatchHinge ~= nil then turn * (crate.LatchHinge :: CFrame).Position else Vector3.new(0, 0.93 * s, -1.6 * s))
			+ Vector3.new(0, 0.6 * s, 0)
		local topOffset = Vector3.new(0, 2.4 * s, 0)

		-- the rarity beam (Rare+), every LOD; in Full it shares its Beam with the red fall streak
		local beam: CrateFx.BeamSpec? = if order >= 3
			then {
				Base = Vector3.new(0, 1.8 * s, 0),
				Color = rc,
				T0 = O + 0.08,
				T1 = H,
				Height = 12 + order * 5,
				Radius = (0.35 + order * 0.1) * s * 1.6,
				Opacity = 0.3,
			}
			else nil

		if not lite then
			-- marker + ripple rings: three flat ring parts (the landing ripples overlap in time)
			local ringA = CrateFx.rings(folder, pos, { Color = RED, T0 = run.Drop, T1 = run.Land })
			local ringB = CrateFx.rings(folder, pos)
			local ringC = CrateFx.rings(folder, pos)
			local ripples = { ringA, ringB, ringC }
			for i = 0, if ink ~= nil then -1 else 2 do -- (crate VFX v2) the ink draws the ripples
				ripples[i + 1].Add({
					Color = if i == 1 then RED else PEARL,
					T0 = run.Land + i * 0.12,
					R1 = (6 + i * 3) * s * 1.2,
					Life = 0.7,
					Width = 0.8,
				})
				ripples[i + 1].Add({
					Color = if i % 2 == 1 then RED else PEARL,
					T0 = sinkAt - K.SlamDelay + i * 0.16,
					R1 = (7 + i * 2.5) * s,
					Life = 0.9,
					Width = 0.7,
				})
			end
			if ink == nil then
				ringA.Add({ Color = rc, T0 = O + 0.05, R1 = (4 + order) * s * 1.4, Life = 0.6 })
			end
			ctx.AddEffect(ringA)
			ctx.AddEffect(ringB)
			ctx.AddEffect(ringC)
			if ink == nil then
				ctx.AddEffect(CrateFx.ribbon(anchor, {
					Color = RED,
					T0 = run.Fall,
					T1 = run.Land,
					Height = function(t: number): number
						return run.FallFrom * (1 - easeIn(clamp((t - run.Fall) / K.Fall)))
					end,
				}, beam))
			else
				-- (crate VFX v2) the Koi Crate in the game's ink: red trail and landing, pearl ripples, gold latch sparks,
				-- the goo fountain, the geyser, the squid-dive sink
				local inkRun, inkOrder, inkLatch = run, order, latchPart
				ctx.AddEffect(CrateInk.crate(ink, {
					Key = folder.Name .. ":" .. k,
					Style = "Koi",
					Floor = pos,
					Width = footprint,
					Height = 2.45 * s,
					Accent = RED,
					Alt = GOLD, -- (pearl drew baby blue in the paint look)
					Rarity = rc,
					Order = order,
					Compact = count >= 5,
					Drop = run.Drop,
					Fall = run.Fall,
					Land = run.Land,
					Thumps = times.Thumps,
					Unlock = U,
					Open = O,
					Collect = H,
					Melt = sinkAt,
					End = End,
					DropHeight = function(t: number): number
						return inkRun.FallFrom * (1 - easeIn(clamp((t - inkRun.Fall) / K.Fall)))
					end,
					Shown = function(t: number): Color3
						return CrateFx.tierColor(CrateMath.tierShown(t, times, inkOrder))
					end,
					Opener = ctx.OpenerPosition,
					Latch = function(): Vector3?
						return inkLatch.Position
					end,
					Forward = if toOpener.Magnitude > 1e-3 then toOpener.Unit else nil,
				}))
			end
			-- the koi-pond splat: navy under red
			ctx.AddEffect(CrateFx.splat(folder, {
				Position = pos,
				Color = NAVY,
				T0 = run.Land,
				Radius = 5.2 * s,
				Image = rng:NextInteger(1, #CrateFx.SplatImages),
				FadeAt = End - 0.6,
				FadeLen = 0.6,
				Lift = 0.03,
				Rot = rng:NextNumber() * TAU,
			}))
			ctx.AddEffect(CrateFx.splat(folder, {
				Position = pos,
				Color = RED,
				T0 = run.Land + 0.03,
				Radius = 3.2 * s,
				Image = rng:NextInteger(1, #CrateFx.SplatImages),
				FadeAt = End - 0.6,
				FadeLen = 0.6,
				Lift = 0.045,
				Rot = rng:NextNumber() * TAU,
			}))
			-- ink globs: pearl on the landing, the rarity colour out of the chest's mouth
			local bursts = CrateFx.bursts(anchor, topOffset)
			ctx.OneShot(run.Land, "LandGlobs", if ink ~= nil then function() end else function()
				bursts.Emit({
					Offset = Vector3.new(0, 0.4, 0),
					Color = PEARL,
					Count = 10,
					Speed = 8,
					Up = 7,
					Size = 0.48,
					Life = 0.7,
					Lit = true,
				})
			end)
			local openGlobs = math.min(5 + order * 3, Koi.MaxGlobs)
			ctx.OneShot(O + 0.05, "OpenGlobs", if ink ~= nil then function() end else function()
				bursts.Emit({
					Offset = topOffset,
					Color = rc,
					Count = openGlobs,
					Speed = 3 + order,
					Up = 10 + order * 1.5,
					Size = 0.37,
					Life = 1.0,
					Lit = false,
				})
			end)
			-- one glow sprite + light: the charge leak, the latch flash (gold) and the open flash
			local glow = CrateFx.glow(anchor, topOffset, seamPart)
			run.Glow = glow
			glow.Flash({ Color = GOLD, T0 = U + 0.05, Size = 3.2 * s, Life = 0.25, Offset = latchAt })
			glow.Flash({ Color = rc, T0 = O + 0.05, Size = (5 + order * 1.5) * s * 1.3, Life = 0.45, Offset = topOffset })
			ctx.AddEffect(glow)
			-- gold sparks off the latch as it flips
			local sparks = if ink ~= nil then nil else CrateFx.sparkles(latchPart, {
				Color = GOLD,
				Count = 14,
				Life = 0.45,
				Size = 0.55,
				Rise = 1.2,
				Spread = 70,
				T0 = U,
				T1 = U + 0.2,
			})
			if sparks ~= nil then
				ctx.AddEffect(sparks)
				ctx.OneShot(U, "LatchSparks", sparks.Emit)
			end
			if order >= 4 and ink == nil then
				local sparkles = CrateFx.sparkles(seamPart, {
					Color = rc,
					Count = 8 + order * 4,
					Life = 1.4,
					Size = 0.9,
					Rise = 2.5,
					T0 = O + 0.15,
					T1 = H,
				})
				ctx.AddEffect(sparkles)
				ctx.OneShot(O + 0.15, "Sparkles", sparkles.Emit)
			end
			if order >= 5 and ink == nil then
				local confetti = CrateFx.confetti(bursts.Holder, { Colors = { RED, PEARL, GOLD, rc }, Count = 60 })
				ctx.OneShot(O + 0.1, "Confetti", confetti.Emit)
			end
			-- pearl sparkles as it sinks (from the anchor's flat volume around the crate)
			local sinking = if ink ~= nil then nil else CrateFx.sparkles(anchor, {
				Color = PEARL,
				Count = 16,
				Life = 0.9,
				Size = 0.6,
				Rise = 1.6,
				Spread = 35,
				T0 = sinkAt - 0.1,
				T1 = sinkAt + 0.9,
			})
			if sinking ~= nil then
				ctx.AddEffect(sinking)
				ctx.OneShot(sinkAt - 0.1, "SinkSparkles", sinking.Emit)
			end
			-- two koi spirits, a red one and a pearl one, half a turn apart
			run.Fish = {
				buildFish(folder, RED, PEARL, 0, s),
				buildFish(folder, PEARL, RED, math.pi, s),
			}
			-- the gun (real model + skin)
			run.Gun = CrateReveal.gun(item.ItemId, item.SkinId, folder, gunLength)
		elseif beam ~= nil then
			ctx.AddEffect(CrateFx.ribbon(anchor, nil, beam))
		end
		if order >= cardMin then
			local weapon, skin = CrateReveal.label(item.ItemId, item.SkinId)
			run.Card = CrateReveal.card(anchor, {
				Tier = CrateConfig.Tiers[math.clamp(order, 1, #CrateConfig.Tiers)],
				Order = order,
				Color = rc,
				Weapon = weapon,
				Skin = skin,
			}, cardWidth)
		end
	end

	------------------------------------------------------------------------------------------------
	-- Per-frame
	------------------------------------------------------------------------------------------------

	local function koiPath(run: Run, phase: number, u: number): Vector3
		local s = run.Scale
		local a = phase + u * math.pi * 2.6
		local rad = lerp(0.4, 2.8, math.min(1, u * 2.2)) * math.max(0.8, s * 1.4) * (1 - 0.35 * math.max(0, u - 0.75) * 4)
		local y = lerp(1.8 * s, run.Top + 1.2, math.sin(math.min(1, u * 1.35) * math.pi / 2)) + math.max(0, u - 0.8) * 25
		return Vector3.new(run.Pos.X + math.cos(a) * rad, run.Pos.Y + y, run.Pos.Z + math.sin(a) * rad)
	end

	local function stepFish(run: Run, fish: Fish, t: number, moves: CrateFx.MoveList)
		local u = (t - O - Koi.LeapDelay) / Koi.Leap
		if not (u > 0 and u < 1) then
			if fish.Placed then
				fish.Placed = false
				fish.Trail.Enabled = false
				fish.Trail:Clear()
				fish.Glow.Enabled = false
				put(moves, fish.Head, HIDDEN)
			end
			return
		end
		put(moves, fish.Head, CFrame.new(koiPath(run, fish.Phase, u)))
		if fish.Placed then
			if not fish.Trail.Enabled then
				fish.Trail.Enabled = true -- a frame after the first placement: no streak from the parked spot
			end
		else
			fish.Placed = true
			fish.Glow.Enabled = true
		end
		local fade = 1 - clamp((u - 0.82) / 0.18)
		if math.abs(fade - fish.Fade) > 0.01 or (fade == 0) ~= (fish.Fade == 0) then
			fish.Fade = fade
			fish.Head.Transparency = 1 - fade
			fish.Trail.Transparency = NumberSequence.new(1 - fade)
			fish.Image.ImageTransparency = 1 - 0.55 * fade
		end
	end

	local function stepRun(run: Run, t: number, moves: CrateFx.MoveList, cameraAt: Vector3, chest: Vector3)
		local crate = run.Crate
		if not (t >= run.Fall and t < End) then
			hideRun(run, moves)
			for _, fish in run.Fish do
				stepFish(run, fish, -1, moves)
			end
			return
		end
		local s = run.Scale
		local skip = ctx.LiteNow ~= nil and (ctx.LiteNow :: () -> boolean)() -- (audit 2026-11-14, round 6, client_ui_meta#31) set Lite
		-- body: fall (no tumble, a quarter-turn yaw into place), heavy land, charge hops, slam, sink
		local y, yaw, sy, sxz, rz = 0, run.Yaw, 1, 1, 0
		local offX, offZ = 0, 0
		if t < run.Land then
			local k = clamp((t - run.Fall) / K.Fall)
			y = run.FallFrom * (1 - easeIn(k))
			yaw += run.Spin * (1 - easeOut(k))
			sy = 1 + 0.08 * k
			sxz = 1 - 0.03 * k
		else
			local dt = t - run.Land
			local sq = math.exp(-dt * 10) * math.cos(dt * 24)
			sy = 1 - 0.18 * sq
			sxz = 1 + 0.1 * sq
			y = if dt > 0.06 and dt < 0.36 then math.sin((dt - 0.06) / 0.3 * math.pi) * 0.45 * s * 1.4 else 0
			rz = 0.06 * math.exp(-dt * 6) * math.sin(dt * 16)
		end
		local lidCrack, latch, leak = 0, 0, 0
		do -- landing chatter: the lid bounces up a little and the latch rattles
			local dt = t - run.Land
			if dt > 0 and dt < 0.4 then
				lidCrack = 0.14 * math.sin(dt / 0.4 * math.pi) * math.exp(-dt * 3)
				latch = 0.2 * math.exp(-dt * 8) * math.sin(dt * 40)
			end
		end
		-- charge: shake + 3 thumps that crack the lid wider each time, light leaking from the gap
		if t >= C and t < U then
			local k = (t - C) / (U - C)
			local a = (0.02 + 0.07 * k * k) * s * 1.6
			offX = math.sin(t * 47 + run.Phase) * a
			offZ = math.sin(t * 53 + run.Phase * 2) * a
			rz += math.sin(t * 61 + run.Phase) * a * 0.12
			for i, at in times.Thumps do
				local kk = (t - at) / 0.42
				if kk > 0 and kk < 1 then
					if kk < 0.62 then
						y += math.sin(math.min(1, kk * 1.6) * math.pi) * (0.18 + (i - 1) * 0.08) * s * 1.6
					end
					lidCrack = math.max(lidCrack, Koi.Cracks[i] * math.sin(math.min(1, kk * 1.25) * math.pi))
					leak = math.max(leak, math.sin(kk * math.pi))
					latch = math.max(latch, 0.25 * math.sin(kk * math.pi)) * (if i % 2 == 0 then -1 else 1)
				end
			end
			leak = math.max(leak, 0.15 + 0.25 * k)
		end
		-- unlock: the latch flips down on its bottom hinge with a little bounce
		if t >= U then
			latch = Koi.LatchAngle * backOut(clamp((t - U) / K.Unlock), 1.7)
		end
		-- open: the lid swings back on its hinge, overshoots, settles at ~106 deg
		local lidAngle = lidCrack
		if t >= O then
			lidAngle = Koi.swing(t - O, Koi.OpenAngle, Koi.Overshoot)
		end
		-- slam: the lid shuts with a tiny bounce, the latch snaps back up, the body dips
		if t >= slamAt then
			local k = clamp((t - slamAt) / K.Slam)
			local after = t - slamAt - K.Slam
			lidAngle = lerp(Koi.OpenAngle, 0, easeIn(k))
				+ (if k >= 1 then 0.06 * math.exp(-after * 12) * math.sin((t - slamAt) * 40) else 0)
			latch = lerp(Koi.LatchAngle, 0, easeOut(clamp(after / 0.15)))
			if k >= 1 and after < 0.12 then
				sy *= 1 - 0.08 * math.sin(after / 0.12 * math.pi)
			end
		end
		-- sink into the ripple
		local sink = 0
		if t >= sinkAt then
			sink = easeIn(clamp((t - sinkAt) / K.Sink))
			y -= sink * 3.2 * s
			sxz *= 1 - 0.15 * sink
		end
		run.LidAngle, run.LatchAngle, run.Sink = lidAngle, latch, sink
		if sink >= 0.98 then
			hideRun(run, moves)
		else
			run.Shown = true
			local root = CFrame.new(run.Pos + Vector3.new(offX, y, offZ)) * CFrame.Angles(0, yaw, rz)
			-- sizes are rewritten only while the squash moves visibly
			local resize = math.abs(sxz - run.Sxz) > 1e-3 or math.abs(sy - run.Sy) > 1e-3
			if resize then
				run.Sxz, run.Sy = sxz, sy
			else
				sxz, sy = run.Sxz, run.Sy
			end
			if
				resize
				or not still(run.LastRoot, root)
				or math.abs(lidAngle - run.LastLid) > 1e-5
				or math.abs(latch - run.LastLatch) > 1e-5
			then
				run.LastRoot, run.LastLid, run.LastLatch = root, lidAngle, latch
				local scale = Vector3.new(sxz, sy, sxz)
				for _, piece in crate.Body do
					put(moves, piece.Part, root * CFrame.new(piece.Rest.Position * scale) * piece.Rest.Rotation)
					if resize then
						piece.Part.Size = scaledSize(piece.Size, piece.YShare, sxz, sy)
					end
				end
				local hinge = run.LidHinge
				local lidAt = root * CFrame.new(hinge.Position * scale) * hinge.Rotation * CFrame.Angles(lidAngle, 0, 0)
				for i, piece in crate.Lid do
					local rest = run.LidRests[i]
					put(moves, piece.Part, lidAt * CFrame.new(rest.Position * scale) * rest.Rotation)
					if resize then
						piece.Part.Size = scaledSize(piece.Size, piece.YShare, sxz, sy)
					end
				end
				if run.LatchHinge ~= nil then
					local latchHinge = run.LatchHinge :: CFrame
					local latchAt = root * CFrame.new(latchHinge.Position * scale) * latchHinge.Rotation * CFrame.Angles(latch, 0, 0)
					for _, piece in crate.Latch do
						put(moves, piece.Part, latchAt * CFrame.new(piece.Rest.Position * scale) * piece.Rest.Rotation)
						if resize then
							piece.Part.Size = scaledSize(piece.Size, piece.YShare, sxz, sy)
						end
					end
				end
			end
		end
		-- light: leaks during the charge in the climbing tier colour (CrateMath.tierShown), floods out on open
		local glowLevel = 0
		local color = run.Color
		run.SeamTier = nil
		if t >= C - 0.1 and t < O then
			local shown = CrateMath.tierShown(t, times, run.Order)
			run.SeamTier = shown
			color = CrateFx.tierColor(shown)
			glowLevel = leak * 0.9
		elseif t >= O then
			glowLevel = math.max(0.28, 0.85 - (t - O) * 0.8) * (if t > slamAt then 1 - clamp((t - slamAt) / 0.2) else 1)
		end
		if sink >= 0.98 then
			glowLevel = 0
		end
		if run.Seam ~= nil then
			local seam = run.Seam :: BasePart
			if color ~= run.SeamColor then
				run.SeamColor = color
				seam.Color = color
			end
			local clear = 1 - clamp(glowLevel)
			if math.abs(clear - run.SeamClear) > 0.01 or (clear == 1 and run.SeamClear ~= 1) then
				run.SeamClear = clear
				seam.Transparency = clear
			end
		end
		if run.Light ~= nil and not lite then
			local glowLight = run.Light :: PointLight
			local on = glowLevel > 0.02 and not skip -- (audit 2026-11-14, round 6, client_ui_meta#31) off once set Lite
			if on ~= run.LightOn then
				run.LightOn = on
				glowLight.Enabled = on
			end
			if on then
				glowLight.Color = color
				glowLight.Brightness = glowLevel * (if t >= O then 5 else 3)
				glowLight.Range = (if t >= O then 16 else 11) * s
			end
		end
		if run.Glow ~= nil and t >= C - 0.1 and t < O then
			(run.Glow :: CrateFx.Glow).Charge(color, 4.2 * s * (0.75 + 0.5 * leak), clamp(0.5 * leak), y + 2.0 * s * sy)
		end
		-- the gun rises out of the chest (lying along its length), tilts upright, spins once to face the viewer
		local gun = run.Gun
		if t >= times.Reveal then
			local dt = t - times.Reveal
			local k = clamp(dt / 0.65)
			local bob = if k >= 1 then math.sin(dt * 2.2) * 0.16 else 0
			local at = Vector3.new(run.Pos.X, run.Pos.Y + lerp(1.6 * s, run.Top, backOut(k, 1.4)) + bob, run.Pos.Z)
				+ run.Front * (1.1 * s * easeOut(k))
			local size = lerp(0.3, 1, easeOut(k))
			local toCamera = cameraAt - run.Pos
			local lying = run.Yaw - math.pi / 2 -- the barrel along the chest's length
			local face = if toCamera.X * toCamera.X + toCamera.Z * toCamera.Z > 1e-6
				then math.atan2(-toCamera.Z, toCamera.X) -- the gun's side (+X) toward the viewer (CrateReveal.pose)
				else lying
			face = lying + ((face - lying + math.pi) % TAU) - math.pi
			local spin = lerp(lying, face, easeInOut(dt / 1.0)) + TAU * (1 - easeOut(clamp(dt / 1.2)))
			local tilt = lerp(math.pi / 2, 0, easeOut(clamp(dt / 0.5)))
			local visible = true
			if t >= H then
				local kk = easeIn(clamp((t - H) / 0.5))
				local mid = at:Lerp(chest, 0.5) + Vector3.new(0, 3, 0)
				at = at:Lerp(mid, kk):Lerp(mid:Lerp(chest, kk), kk)
				size *= 1 - 0.85 * kk
				spin += kk * 6
				visible = kk < 1
			end
			if gun ~= nil and not skip then -- (audit 2026-11-14, round 6, client_ui_meta#31) set Lite: no gun
				local cf = CFrame.new(at)
					* CFrame.Angles(0, spin, 0)
					* CFrame.Angles(0, 0, tilt)
					* CFrame.Angles(math.sin(dt * 1.7) * 0.05, 0, 0)
				gun.Show(if visible then cf else nil, size)
				run.GunShown = visible
			elseif gun ~= nil and run.GunShown then
				run.GunShown = false
				gun.Show(nil, 1)
			end
			if run.Card ~= nil then
				local pop = clamp((dt - 0.3) / 0.4)
				local fade = 1 - clamp((t - H) / 0.3)
				local shown = pop > 0 and fade > 0
				local lift = if count > 1 and run.Index % 2 == 0 then CARD_LIFT else 0
				local height = run.Top + (if gun ~= nil then gun.Height else 1.6) * 0.5 + 1.8 + lift
				run.CardShown = shown;
				(run.Card :: CrateReveal.Card).Set(shown, backOut(pop, 2.2), fade, height, t)
			end
		else
			if gun ~= nil and run.GunShown then
				run.GunShown = false
				gun.Show(nil, 1)
			end
			if run.Card ~= nil and run.CardShown then
				run.CardShown = false;
				(run.Card :: CrateReveal.Card).Set(false, 0, 0, 0, t)
			end
		end
		-- koi spirits: leap out on open, circle up around the gun, dart up and dissolve
		for _, fish in run.Fish do
			stepFish(run, fish, if skip then -1 else t, moves) -- (audit 2026-11-14, round 6, client_ui_meta#31) set Lite: the spirits go
		end
	end

	local show = {} :: Show

	function show.Step(t: number, moves: CrateFx.MoveList, cameraAt: Vector3, chest: Vector3)
		for _, run in runs do
			stepRun(run, t, moves, cameraAt, chest)
		end
	end

	function show.States(done: boolean): { any }
		local out = {}
		for _, run in runs do
			table.insert(out, {
				Slot = run.Item.Slot,
				SkinId = run.Item.SkinId,
				Tier = run.Order,
				Pos = run.Pos,
				Shown = run.Shown and not done,
				LidOff = run.LidAngle > 1,
				SeamTier = run.SeamTier,
				Gun = run.GunShown and not done,
				Card = run.CardShown and not done,
				Melt = run.Sink,
				LidAngle = run.LidAngle,
				LatchAngle = run.LatchAngle,
				Sink = run.Sink,
			})
		end
		return out
	end

	function show.Phase(t: number): string
		if count > 0 and t < times.Lands[count] then
			return "Drop"
		elseif t < C then
			return "Settle"
		elseif t < U then
			return "Charge"
		elseif t < O then
			return "Unlock"
		elseif t < H then
			return "Reveal"
		elseif t < slamAt then
			return "Collect"
		elseif t < sinkAt then
			return "Slam"
		end
		return "Sink"
	end

	local best = ctx.Best
	function show.Shake(t: number): Vector3
		local a = 0
		for _, land in times.Lands do
			local k = (t - land) / 0.3
			if k > 0 and k < 1 then
				a += 0.22 * (1 - k)
			end
		end
		local ku = (t - U) / 0.4
		if ku > 0 and ku < 1 then
			a += 0.12 * (1 - ku)
		end
		local ko = (t - O) / 0.4
		if ko > 0 and ko < 1 then
			a += (0.3 + 0.07 * best) * (1 - ko)
		end
		return Vector3.new(math.sin(t * 91) * a, math.sin(t * 73 + 1) * a * 0.7, math.sin(t * 67 + 2) * a * 0.5)
	end

	return show
end

return table.freeze(Koi)
