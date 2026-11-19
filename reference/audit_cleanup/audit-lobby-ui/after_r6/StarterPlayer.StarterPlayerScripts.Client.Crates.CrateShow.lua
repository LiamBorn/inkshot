--!strict
--[[
	CrateShow — draws one crate opening (skin crates build, helper C1, 2026-10-12; build/CONTRACT.md §3 payload,
	§4 API; the look and timing are ported from reference/skin_crates/preview/src/session.js + fx.js, the times
	from CrateMath). No networking: CrateController (helper C2) hands it the CrateShow payload and steps it.

	  CrateShow.play(data, opts?) -> Handle      builds EVERY instance of the show now, places it at the clock's t
	  handle:Step(now?)                          now = server time (default opts.Clock()); every transform comes from
	                                             t = now - data.StartAt, so a late start or a dropped frame is fine.
	                                             One-shots (particle bursts, OnOpen) fire only when their time is
	                                             crossed during a Step after play (those already past at play are
	                                             skipped). At t >= End everything is destroyed and OnEnd() runs once.
	  handle:Stop()                              destroys everything now (no OnEnd)
	  handle:IsDone() -> boolean
	  handle:GetState() -> State                 for specs / DevBridge
	  handle:Shake(now?) -> Vector3              the opener's camera shake at now (studs; session.js shake)
	  handle:SetLod(lod) -> boolean              (audit 2026-11-14, round 6, client_ui_meta#31) only when opts.LiveLod: "Lite" on a
	                                             Full show puts its heavy effects away for the rest of the show
	                                             (true); "Full" is true only while it is still Full (Lite stays Lite)
	  handle.Times / handle.StartAt / handle.SessionId / handle.Folder
	  CrateShow.positions(data, opts?) -> ({ Vector3 }, CFrame)   floor points in Items order + the opener's frame
	  CrateShow.shakeAt(times, t, best) -> Vector3                 pure

	opts: Folder (default Workspace.InkFx.Crates, created if missing), IsOpener, Lod "Full" | "Lite",
	OriginCFrame (Pedestal: the opener's frame, X = right, -Z = forward; layout offsets from CrateMath.layout),
	Clock (default workspace:GetServerTimeNow), OnOpen(bestOrder), OnEnd(), and two optional extras:
	OpenerPosition() -> Vector3? (where the guns fly at Collect; default the opener's origin + 3.4 up) and
	Camera() -> Vector3? (the viewer the guns turn to; default workspace.CurrentCamera).

	Per tier (session.js #setupItem): every crate = marker, fall streak, landing ink splat + 12 globs + white ring;
	the open burst = flash, 8 + 4 x tier globs (cap 32), ring, splat in the rarity colour; Rare+ a light beam;
	Epic+ sparkles + a flash leaking from the seam on the last thump; Legendary+ confetti, a taller beam, a longer
	hold (CrateMath); Mythic (6, unused today) a second beam, two more rings, 40 white sparkles, a rainbow card.
	Lite LOD = the crate, its beam and its card only (no particles, globs, splats, gun).
	(instance budget, lead 2026-10-12) about 50 instances per Full crate + its card (x10 Full ~ 500-560): effects that
	never overlap share instances (CrateFx), globs are particles, decor is on the crate's front.
	Parts: Anchored, CanCollide / CanQuery / CanTouch false, Massless, InkwaveVisual, under opts.Folder; one
	BulkMoveTo per Step; no Instance is created after play().
	(2026-10-12, helper KC, build/KOI_CONTRACT.md) styles: a crate whose CrateMath.styleOf(CrateId) is not "Default"
	is built, posed and FX'd by Client.Crates.Styles.<Style> (today "Koi": the user's hinged chest, PLAN §14), with
	the times of CrateMath.times(count, best, CrateId) and the Pedestal slots of CrateMath.layout(count, CrateId).
	The handle (Step / Stop / IsDone / GetState / Shake / Times), the one-shots, the BulkMoveTo list and the cleanup
	stay here; a Koi crate's state also has LidAngle, LatchAngle and Sink. A style that can't load falls back to the
	Default opening. Default crates run exactly the code below as before.
	Owner: skin crates build, helper C1 (reference/skin_crates/build/C1/CHANGES.md); styles dispatch helper KC
	(build/KC/CHANGES.md).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CrateConfig = require(ReplicatedStorage.Shared.Config.CrateConfig)
local CrateMath = require(ReplicatedStorage.Shared.Crates.CrateMath)
local CrateFx = require(script.Parent.CrateFx)
local CrateModels = require(script.Parent.CrateModels)
local CrateReveal = require(script.Parent.CrateReveal)
local CrateInk = require(script.Parent.CrateInk) -- (crate VFX v2, 2026-10-12) the game's ink VFX

local Ease = CrateFx.Ease
local clamp, easeIn = Ease.clamp, Ease.easeIn

-- (KC) a crate style's module (Client.Crates.Styles.<name>), looked up when first needed and protected: a missing or
-- broken style warns once and that crate plays the Default opening.
local styleCache: { [string]: any } = {}
local function styleModule(name: string): any
	local cached = styleCache[name]
	if cached ~= nil then
		return if cached == false then nil else cached
	end
	local found: any = false
	local folder = script.Parent:FindFirstChild("Styles")
	local module = if folder ~= nil then folder:FindFirstChild(name) else nil
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok and type(result) == "table" and type((result :: any).build) == "function" then
			found = result
		else
			warn("[Crates] Styles." .. name .. " did not load (" .. tostring(result) .. "); using the Default opening")
		end
	else
		warn("[Crates] Styles." .. name .. " is missing; using the Default opening")
	end
	styleCache[name] = found
	return if found == false then nil else found
end

export type Item = {
	Slot: number,
	SkinId: string,
	ItemId: string,
	Rarity: string,
	Pos: Vector3?,
	Seed: number,
	Dupe: boolean?,
	Refund: number?,
}

export type Data = {
	SessionId: string,
	UserId: number?,
	DisplayName: string?,
	CrateId: string,
	StartAt: number,
	Place: string?, -- "Plate" | "Pedestal"
	Origin: Vector3?,
	Yaw: number?,
	Best: number?,
	Refund: number?,
	Items: { Item },
}

export type Options = {
	Folder: Instance?,
	IsOpener: boolean?,
	Lod: string?, -- "Full" | "Lite"
	OriginCFrame: CFrame?,
	Clock: (() -> number)?,
	OnOpen: ((bestOrder: number) -> ())?,
	OnEnd: (() -> ())?,
	OpenerPosition: (() -> Vector3?)?,
	Camera: (() -> Vector3?)?,
	-- (crate VFX v2) ProjectileRenderer's ink API (CrateInk.fromRenderer): the show is drawn with the game's
	-- ink VFX; nil = the hand-made effects (specs, rollback)
	Effects: CrateInk.Effects?,
	-- (audit 2026-11-14, round 6, client_ui_meta#31) true: the handle gets SetLod (CrateController.LiveLod); nil / false: no SetLod
	LiveLod: boolean?,
}

export type CrateState = {
	Slot: number,
	SkinId: string,
	Tier: number,
	Pos: Vector3,
	Shown: boolean, -- the crate is in the world (falling or landed, not yet gone)
	LidOff: boolean,
	SeamTier: number?, -- the tier the seam glows (nil = dark)
	Gun: boolean,
	Card: boolean,
	Melt: number,
	-- (KC) Koi style only: the lid's and the latch's hinge angles (radians) and the sink (0..1)
	LidAngle: number?,
	LatchAngle: number?,
	Sink: number?,
}

export type State = {
	SessionId: string,
	T: number,
	Phase: string, -- Wait / Drop / Settle / Charge / Reveal / Collect / Melt / End
	Done: boolean,
	Lod: string,
	Count: number,
	Best: number,
	Instances: number, -- descendants of the show's folder (0 once done)
	Fired: { [string]: number }, -- one-shots fired so far, by name
	Crates: { CrateState },
}

export type Handle = {
	Step: (self: Handle, now: number?) -> (),
	Stop: (self: Handle) -> (),
	IsDone: (self: Handle) -> boolean,
	GetState: (self: Handle) -> State,
	Shake: (self: Handle, now: number?) -> Vector3,
	SetLod: ((self: Handle, lod: string) -> boolean)?, -- (audit 2026-11-14, round 6, client_ui_meta#31) only with opts.LiveLod
	Times: CrateMath.Times,
	StartAt: number,
	SessionId: string,
	Folder: Folder,
}

local CrateShow = {}

local T = CrateConfig.Timing
local MAX_GLOBS = 32 -- per crate (Full)
local LAND_GLOBS = 12
local MYTHIC = 6
local PINK = Color3.fromHex("#FF6AD5")
local WHITE = Color3.new(1, 1, 1)
local MYTHIC_CONFETTI = {
	Color3.fromHex("#FFC93D"),
	Color3.fromHex("#FF6AD5"),
	Color3.fromHex("#6AF0FF"),
	WHITE,
	Color3.fromHex("#70D678"),
}

------------------------------------------------------------------------------------------------
-- Pure helpers
------------------------------------------------------------------------------------------------

local function flat(v: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	return if f.Magnitude > 1e-4 then f.Unit else Vector3.new(0, 0, -1)
end

-- The opener's frame and each item's floor point (Items order). Plate: Items[k].Pos (the server's raycast);
-- Pedestal (or a Plate item without Pos): the frame + CrateMath.layout offset (X = right, Z = forward).
function CrateShow.positions(data: Data, opts: Options?): ({ Vector3 }, CFrame)
	local o = opts or {}
	local frame: CFrame
	if data.Place == "Pedestal" and o.OriginCFrame ~= nil then
		frame = o.OriginCFrame :: CFrame
	elseif typeof(data.Origin) == "Vector3" then
		frame = CFrame.new(data.Origin :: Vector3) * CFrame.fromOrientation(0, if type(data.Yaw) == "number" then data.Yaw else 0, 0)
	elseif o.OriginCFrame ~= nil then
		frame = o.OriginCFrame :: CFrame
	else
		frame = CFrame.identity
	end
	local right = flat(frame.RightVector)
	local forward = flat(frame.LookVector)
	local count = math.clamp(#data.Items, 1, CrateConfig.MaxOpen)
	local layout = CrateMath.layout(count, data.CrateId) -- (KC) Koi: wider arcs; Default: unchanged
	local out: { Vector3 } = {}
	for k, item in data.Items do
		if data.Place ~= "Pedestal" and typeof(item.Pos) == "Vector3" then
			out[k] = item.Pos :: Vector3
		else
			local offset = layout[item.Slot] or layout[math.clamp(k, 1, #layout)]
			out[k] = frame.Position + right * offset.X + forward * offset.Z
		end
	end
	return out, frame
end

function CrateShow.shakeAt(times: CrateMath.Times, t: number, best: number): Vector3
	local a = 0
	for _, land in times.Lands do
		local k = (t - land) / 0.28
		if k > 0 and k < 1 then
			a += 0.16 * (1 - k)
		end
	end
	local k = (t - times.Open) / 0.5
	if k > 0 and k < 1 then
		a += (0.2 + 0.08 * best) * (1 - k)
	end
	return Vector3.new(math.sin(t * 91) * a, math.sin(t * 73 + 1) * a * 0.7, math.sin(t * 67 + 2) * a * 0.5)
end

local function crateSize(count: number): number
	return if count == 1 then 3.4 elseif count <= 4 then 3.2 else 2.9
end

------------------------------------------------------------------------------------------------
-- One crate's run
------------------------------------------------------------------------------------------------

type OneShot = { At: number, Name: string, Fire: () -> (), Heavy: boolean? } -- Heavy: (audit 2026-11-14, round 6, client_ui_meta#31) Full-only

type Run = {
	Index: number,
	Item: Item,
	Order: number,
	Color: Color3,
	Accent: Color3,
	Pos: Vector3,
	Turn: CFrame, -- rotation only: front (-Z) toward the opener
	Away: Vector3, -- where the lid flies (flat unit)
	Drop: number,
	Fall: number,
	Land: number,
	FallFrom: number,
	Spin: number,
	Tilt: number,
	LidSpin: number,
	Phase: number,
	Crate: CrateModels.Crate,
	Anchor: Part,
	Glow: CrateFx.Glow?,
	Gun: CrateReveal.Gun?,
	Card: CrateReveal.Card?,
	-- live state
	Shown: boolean,
	LidLoose: boolean,
	LidHidden: boolean,
	Sxz: number,
	Sy: number,
	SeamColor: Color3?,
	SeamTier: number?,
	InnerOn: boolean,
	LidFade: number,
	LastRoot: CFrame?, -- the body's last placed root (a still crate isn't moved again)
	LastLid: CFrame?,
	GunShown: boolean,
	CardShown: boolean,
	Melt: number,
}

local function makeRun(index: number, item: Item, pos: Vector3, origin: Vector3, times: CrateMath.Times, crate: CrateModels.Crate, anchor: Part, accent: Color3): Run
	local rng = CrateMath.seedRandom(item.Seed)
	local toOpener = Vector3.new(origin.X - pos.X, 0, origin.Z - pos.Z)
	local facing = if toOpener.Magnitude > 0.05 then toOpener.Unit else Vector3.new(0, 0, -1)
	local turn = CFrame.lookAt(Vector3.zero, facing)
	local fallFrom = 34 + rng:NextNumber() * 6
	local spin = (if rng:NextNumber() < 0.5 then -1 else 1) * (2.2 + rng:NextNumber() * 1.5)
	local tilt = (rng:NextNumber() - 0.5) * 0.5
	local away = (CFrame.Angles(0, rng:NextNumber() - 0.5, 0) * -facing).Unit
	local lidSpin = 7 + rng:NextNumber() * 5
	local order = CrateConfig.tierOrder(item.Rarity)
	return {
		Index = index,
		Item = item,
		Order = order,
		Color = CrateFx.tierColor(order),
		Accent = accent,
		Pos = pos,
		Turn = turn,
		Away = flat(away),
		Drop = times.Drops[index],
		Fall = times.Falls[index],
		Land = times.Lands[index],
		FallFrom = fallFrom,
		Spin = spin,
		Tilt = tilt,
		LidSpin = lidSpin,
		Phase = rng:NextNumber() * 100,
		Crate = crate,
		Anchor = anchor,
		Glow = nil,
		Gun = nil,
		Card = nil,
		Shown = true, -- built at the origin: the first Step parks it until its fall
		LidLoose = false,
		LidHidden = false,
		Sxz = -1,
		Sy = -1,
		SeamColor = nil,
		SeamTier = nil,
		InnerOn = false,
		LidFade = 0,
		LastRoot = nil,
		LastLid = nil,
		GunShown = false,
		CardShown = false,
		Melt = 0,
	}
end

local function dropHeight(run: Run, t: number): number
	local k = clamp((t - run.Fall) / T.Fall)
	return run.FallFrom * (1 - easeIn(k))
end

local function scaledSize(size: Vector3, share: Vector3, sxz: number, sy: number): Vector3
	return Vector3.new(
		size.X * (sxz + (sy - sxz) * share.X),
		size.Y * (sxz + (sy - sxz) * share.Y),
		size.Z * (sxz + (sy - sxz) * share.Z)
	)
end

------------------------------------------------------------------------------------------------
-- play
------------------------------------------------------------------------------------------------

local function showFolder(opts: Options): Instance
	if opts.Folder ~= nil then
		return opts.Folder :: Instance
	end
	local fx = Workspace:FindFirstChild("InkFx")
	if fx == nil then
		local made = Instance.new("Folder")
		made.Name = "InkFx"
		made.Parent = Workspace
		fx = made
	end
	local crates = (fx :: Instance):FindFirstChild("Crates")
	if crates == nil then
		local made = Instance.new("Folder")
		made.Name = "Crates"
		made.Parent = fx
		crates = made
	end
	return crates :: Instance
end

local function defaultClock(): number
	return Workspace:GetServerTimeNow()
end

function CrateShow.play(data: Data, options: Options?): Handle
	local opts: Options = options or {}
	local clock = opts.Clock or defaultClock
	local lite = opts.Lod == "Lite"
	local ink: CrateInk.Effects? = if opts.Effects ~= nil and not lite then opts.Effects else nil -- (crate VFX v2)
	-- (audit 2026-11-14, round 6, client_ui_meta#31) what a Full build adds that a Lite build leaves out is marked
	-- heavy while it is built (Building); handle:SetLod("Lite") turns Skip on and the heavy part is not drawn again
	local heavy: { Skip: boolean, Building: boolean, Effects: { [any]: boolean } } = { Skip = false, Building = false, Effects = {} }
	local items = data.Items or {}
	local count = math.clamp(#items, 0, CrateConfig.MaxOpen)
	local orders: { number } = {}
	local best = 1
	for k = 1, count do
		orders[k] = CrateConfig.tierOrder(items[k].Rarity)
		best = math.max(best, orders[k])
	end
	if type(data.Best) == "number" then
		best = math.max(best, data.Best :: number)
	end
	-- (KC) a styled crate (Koi) uses its own module and timings; Default crates: style nil, times as before
	local styleName = CrateMath.styleOf(data.CrateId)
	local style: any = if styleName ~= "Default" then styleModule(styleName) else nil
	local times = CrateMath.times(math.max(count, 1), best, if style ~= nil then data.CrateId else nil)
	local startAt = if type(data.StartAt) == "number" then data.StartAt else clock()
	local crateDef = CrateConfig.ById[data.CrateId]
	local accent = if crateDef ~= nil then crateDef.Accent else Color3.fromHex("#C6FF3D")
	local size = crateSize(math.max(count, 1))
	local cardMin = if count >= 5 then 3 else 1
	local gunLength = if count == 1 then 3.8 else 3.4
	-- (lead, 2026-10-12 playtest) narrower cards when several crates sit side by side
	local cardWidth = if count == 1 then 8.4 elseif count <= 4 then 5.4 else 5.2
	local positions, originFrame = CrateShow.positions(data, opts)
	local origin = originFrame.Position

	local folder = Instance.new("Folder")
	folder.Name = "CrateShow_" .. tostring(data.SessionId)
	folder.Archivable = false

	local runs: { Run } = {}
	local effects: { CrateFx.Effect } = {}
	local oneShots: { OneShot } = {}
	local fired: { [string]: number } = {}
	local frame: CrateFx.MoveList = { Parts = {}, CFrames = {} }
	local O, C, H, End = times.Open, times.Charge, times.Collect, times.End

	local function addEffect(effect: CrateFx.Effect)
		table.insert(effects, effect)
		if heavy.Building then
			heavy.Effects[effect] = true -- (audit 2026-11-14, round 6, client_ui_meta#31)
		end
	end
	local function oneShot(at: number, name: string, fire: () -> ())
		table.insert(oneShots, { At = at, Name = name, Fire = fire, Heavy = heavy.Building })
	end

	local styled: any = nil -- (KC) the style's built show: Step / States / Phase / Shake
	if style ~= nil then
		heavy.Building = not lite -- (audit 2026-11-14, round 6, client_ui_meta#31) a style's Full build is all Full-only
		styled = style.build({
			Data = data,
			Items = items,
			Count = count,
			Best = best,
			Times = times,
			Positions = positions,
			Origin = origin,
			Folder = folder,
			Lite = lite,
			Accent = accent,
			AddEffect = addEffect,
			OneShot = oneShot,
			Ink = ink, -- (crate VFX v2)
			OpenerPosition = opts.OpenerPosition,
			-- (audit 2026-11-14, round 6, client_ui_meta#31) true once handle:SetLod("Lite") ran: the style stops drawing
			-- its own heavy parts (Koi: the spirits, the chest light, the gun)
			LiteNow = function(): boolean
				return heavy.Skip
			end,
		})
		heavy.Building = false
	end
	for k = 1, if styled ~= nil then 0 else count do
		local item = items[k]
		local pos = positions[k]
		local crate = CrateModels.build(data.CrateId, size)
		for _, piece in crate.Latch or {} do -- (KC) a chest drawn the Default way: its latch rides the body
			table.insert(crate.Body, piece)
		end
		crate.Model.Name = "Crate" .. k
		crate.Model.Parent = folder
		local anchor = CrateFx.part("FxAnchor", folder, Vector3.new(0.2, 0.2, 0.2))
		anchor.Name = "FxAnchor" .. k
		anchor.Transparency = 1
		anchor.CFrame = CFrame.new(pos)
		local run = makeRun(k, item, pos, origin, times, crate, anchor, crate.Accent or accent)
		local order, rc = run.Order, run.Color
		local h = crate.Height
		local rng = CrateMath.seedRandom(item.Seed + 7919)
		table.insert(runs, run)

		-- the rarity beam (Rare+), every LOD; in Full it shares its Beam with the fall streak
		local beam: CrateFx.BeamSpec? = if order >= 3
			then {
				Base = Vector3.new(0, h * 0.6, 0),
				Color = rc,
				T0 = O + 0.02,
				T1 = H,
				Height = 12 + order * 5,
				Radius = 0.32 + order * 0.12,
				Opacity = 0.5,
			}
			else nil
		if not lite then
			heavy.Building = true -- (audit 2026-11-14, round 6, client_ui_meta#31) this block is Full-only
			-- landing (crate-type colour): marker, then the landing ring and the open ring, on one part
			local rings = CrateFx.rings(folder, pos, { Color = run.Accent, T0 = run.Drop, T1 = run.Land })
			if ink == nil then -- (crate VFX v2) the ink draws the landing and the open instead
				rings.Add({ Color = WHITE, T0 = run.Land, R1 = size * 1.4, Life = 0.4, Width = 0.7 })
				rings.Add({ Color = rc, T0 = O, R1 = 3.5 + order * 1.1, Life = 0.55 })
			end
			addEffect(rings)
			if ink == nil then
				addEffect(CrateFx.ribbon(anchor, {
					Color = run.Accent,
					T0 = run.Fall,
					T1 = run.Land,
					Height = function(t: number): number
						return dropHeight(run, t)
					end,
				}, beam))
			else
				-- (crate VFX v2) Super Jump marker + flight + landing, goo fountain, ink geyser, squid-dive melt
				local inkOrder, inkRun = order, run
				addEffect(CrateInk.crate(ink, {
					Key = folder.Name .. ":" .. k,
					Style = "Default",
					Floor = pos,
					Width = size,
					Height = h,
					Accent = run.Accent,
					Rarity = rc,
					Order = order,
					Compact = count >= 5,
					Drop = run.Drop,
					Fall = run.Fall,
					Land = run.Land,
					Thumps = times.Thumps,
					Open = O,
					Collect = H,
					Melt = times.Melt,
					End = End,
					DropHeight = function(t: number): number
						return dropHeight(inkRun, t)
					end,
					Shown = function(t: number): Color3
						return CrateFx.tierColor(CrateMath.tierShown(t, times, inkOrder))
					end,
					Opener = opts.OpenerPosition,
				}))
			end
			addEffect(CrateFx.splat(folder, {
				Position = pos,
				Color = run.Accent,
				T0 = run.Land,
				Radius = size * 0.95,
				Image = rng:NextInteger(1, #CrateFx.SplatImages),
				FadeAt = End - 0.5,
				FadeLen = 0.5,
				Lift = 0.03,
				Rot = rng:NextNumber() * math.pi * 2,
			}))
			addEffect(CrateFx.splat(folder, {
				Position = pos,
				Color = rc,
				T0 = O + 0.04,
				Radius = size * (0.75 + order * 0.12),
				Image = rng:NextInteger(1, #CrateFx.SplatImages),
				FadeAt = End - 0.5,
				FadeLen = 0.5,
				Lift = 0.045,
				Rot = rng:NextNumber() * math.pi * 2,
			}))
			-- ink globs: one emitter, the landing burst (lit ink) then the open burst (glowing, rarity colour)
			local topOffset = Vector3.new(0, h + 0.6, 0)
			local bursts = CrateFx.bursts(anchor, topOffset)
			local accentInk = run.Accent
			oneShot(run.Land, "LandGlobs", if ink ~= nil then function() end else function()
				bursts.Emit({
					Offset = Vector3.new(0, 0.4, 0),
					Color = accentInk,
					Count = LAND_GLOBS,
					Speed = 9,
					Up = 9,
					Size = 0.55,
					Life = 0.8,
					Lit = true,
				})
			end)
			local openGlobs = math.min(8 + order * 4, MAX_GLOBS)
			oneShot(O, "OpenGlobs", if ink ~= nil then function() end else function()
				bursts.Emit({
					Offset = topOffset,
					Color = rc,
					Count = openGlobs,
					Speed = 4 + order,
					Up = 11 + order * 1.5,
					Size = 0.6,
					Life = 1.1,
					Lit = false,
				})
			end)
			-- one glow sprite + light: the charge glow, the open flash, the Epic+ seam leak
			local glow = CrateFx.glow(anchor, topOffset, crate.Inner or anchor)
			run.Glow = glow
			glow.Flash({ Color = rc, T0 = O, Size = 5 + order * 1.6, Life = 0.4 })
			addEffect(glow)
			if order >= 4 then
				glow.Flash({ Color = rc, T0 = times.Thumps[3], Size = 4, Life = 0.35, Offset = Vector3.new(0, h, 0) })
				local sparkles = if ink ~= nil then nil else CrateFx.sparkles(crate.Inner or anchor, {
					Color = rc,
					Count = 8 + order * 4,
					Life = 1.4,
					Size = 0.9,
					Rise = 5,
					T0 = O + 0.1,
					T1 = H,
				})
				if sparkles ~= nil then
					addEffect(sparkles)
					oneShot(O + 0.1, "Sparkles", sparkles.Emit)
				end
			end
			if order >= 5 and ink == nil then
				local confetti = CrateFx.confetti(bursts.Holder, {
					Colors = if order >= MYTHIC then MYTHIC_CONFETTI else { rc, WHITE, Color3.fromHex("#FFD3D6") },
					Count = if order >= MYTHIC then 120 else 70,
				})
				oneShot(O + 0.05, "Confetti", confetti.Emit)
			end
			if order >= MYTHIC and ink == nil then
				local outer = CrateFx.rings(folder, pos)
				outer.Add({ Color = WHITE, T0 = O + 0.16, R1 = 14, Life = 0.8 })
				local outer2 = CrateFx.rings(folder, pos)
				outer2.Add({ Color = PINK, T0 = O + 0.3, R1 = 18, Life = 0.9 })
				addEffect(outer)
				addEffect(outer2)
				local white = CrateFx.sparkles(crate.Inner or anchor, {
					Color = WHITE,
					Count = 40,
					Life = 1.8,
					Size = 1.1,
					Rise = 8,
					Spread = 60,
					T0 = O,
					T1 = H,
				})
				addEffect(white)
				oneShot(O, "MythicSparkles", white.Emit)
			end
			-- the gun (real model + skin)
			run.Gun = CrateReveal.gun(item.ItemId, item.SkinId, folder, gunLength)
			heavy.Building = false
		elseif beam ~= nil then
			addEffect(CrateFx.ribbon(anchor, nil, beam))
		end
		if order >= MYTHIC and ink == nil then
			addEffect(CrateFx.ribbon(anchor, nil, {
				Base = Vector3.new(0, h * 0.6, 0),
				Color = PINK,
				T0 = O + 0.12,
				T1 = H,
				Height = 34,
				Radius = 1.05,
				Pulse = 2,
				Opacity = 0.22,
			}))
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
	if count > 0 then
		oneShot(O, "Open", function()
			if opts.OnOpen ~= nil then
				(opts.OnOpen :: (number) -> ())(best)
			end
		end)
	end
	table.sort(oneShots, function(a: OneShot, b: OneShot): boolean
		return a.At < b.At
	end)

	------------------------------------------------------------------------------------------------
	-- Per-frame
	------------------------------------------------------------------------------------------------

	local camera = Workspace.CurrentCamera
	local function viewer(): Vector3
		if opts.Camera ~= nil then
			local found = (opts.Camera :: () -> Vector3?)()
			if found ~= nil then
				return found
			end
		end
		local current = Workspace.CurrentCamera or camera
		return if current ~= nil then current.CFrame.Position else origin + Vector3.new(0, 6, 12)
	end
	local function openerChest(): Vector3
		if opts.OpenerPosition ~= nil then
			local found = (opts.OpenerPosition :: () -> Vector3?)()
			if found ~= nil then
				return found
			end
		end
		return origin + Vector3.new(0, 3.4, 0)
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

	local function hideRun(run: Run)
		run.LastRoot, run.LastLid = nil, nil
		if run.Shown then
			run.Shown = false
			for _, piece in run.Crate.Body do
				CrateFx.put(frame, piece.Part, CrateFx.HIDDEN)
			end
			for _, piece in run.Crate.Lid do
				CrateFx.put(frame, piece.Part, CrateFx.HIDDEN)
			end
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

	local function stepRun(run: Run, t: number, cameraAt: Vector3, chest: Vector3)
		local crate = run.Crate
		if not (t >= run.Fall and t < End) then
			hideRun(run)
			return
		end
		run.Shown = true
		-- drop + bounce
		local y, rx, rz, dyaw, sy, sxz = 0, 0, 0, 0, 1, 1
		local offX, offZ = 0, 0
		if t < run.Land then
			local k = clamp((t - run.Fall) / T.Fall)
			y = dropHeight(run, t)
			dyaw = run.Spin * (1 - k) * 1.2
			rx = run.Tilt * (1 - k)
			rz = -run.Tilt * (1 - k)
			sy = 1 + 0.12 * k
			sxz = 1 - 0.05 * k
		else
			local dt = t - run.Land
			local sq = math.exp(-dt * 9) * math.cos(dt * 26)
			sy = 1 - 0.26 * sq
			sxz = 1 + 0.16 * sq
			y = if dt > 0.06 and dt < 0.46 then math.sin((dt - 0.06) / 0.4 * math.pi) * 1.0 else 0
			rz = 0.22 * math.exp(-dt * 5) * math.sin(dt * 14) * (if run.Tilt < 0 then -1 else 1)
			dyaw = 0.25 * math.exp(-dt * 4) * math.sin(dt * 9)
		end
		-- charge shake + thumps
		if t >= C and t < O then
			local k = (t - C) / (O - C)
			local a = 0.03 + 0.11 * k * k
			local ph = run.Phase
			offX = math.sin(t * 47 + ph) * a
			offZ = math.sin(t * 53 + ph * 2) * a
			rz += math.sin(t * 61 + ph) * a * 0.35
			rx += math.sin(t * 57 + ph) * a * 0.3
			for _, s in times.Thumps do
				local kk = (t - s) / 0.22
				if kk > 0 and kk < 1 then
					y += math.sin(kk * math.pi) * 0.45
					sy *= 1 + 0.08 * math.sin(kk * math.pi * 2)
				end
			end
		end
		-- after open: a little recoil, then the melt
		if t >= O then
			local dt = t - O
			local wave = math.exp(-dt * 10) * math.cos(dt * 30)
			sy *= 1 - 0.2 * wave
			sxz *= 1 + 0.1 * wave
		end
		local melt = 0
		if t >= times.Melt then
			melt = clamp((t - times.Melt) / T.Melt)
			sy *= 1 - easeIn(melt)
			sxz *= 1 + 0.25 * melt
		end
		run.Melt = melt
		sy = math.max(sy, 0.01)
		local root = CFrame.new(run.Pos + Vector3.new(offX, y, offZ)) * run.Turn * CFrame.Angles(rx, dyaw, rz)
		-- sizes are rewritten only when the squash moved visibly (most of the hold writes none)
		local resize = math.abs(sxz - run.Sxz) > 1e-3 or math.abs(sy - run.Sy) > 1e-3
		if resize then
			run.Sxz, run.Sy = sxz, sy
		else
			sxz, sy = run.Sxz, run.Sy
		end
		local scale = Vector3.new(sxz, sy, sxz)
		if resize or not still(run.LastRoot, root) then
			run.LastRoot = root
			for _, piece in crate.Body do
				CrateFx.put(frame, piece.Part, root * CFrame.new(piece.Rest.Position * scale) * piece.Rest.Rotation)
				if resize then
					piece.Part.Size = scaledSize(piece.Size, piece.YShare, sxz, sy)
				end
			end
		end
		-- lid: rides the crate (squashed with it) until Open, then blasts off and tumbles away
		if t < O then
			if run.LidLoose or resize then
				for _, piece in crate.Lid do
					piece.Part.Size = scaledSize(piece.Size, piece.YShare, sxz, sy)
				end
			end
			if run.LidLoose or run.LidHidden or run.LidFade > 0 then
				run.LidLoose, run.LidHidden, run.LidFade = false, false, 0
				for _, piece in crate.Lid do
					piece.Part.Transparency = piece.Transparency
				end
			end
			local lidCF = root * CFrame.new(crate.LidRest.Position * scale) * crate.LidRest.Rotation
			if resize or not still(run.LastLid, lidCF) then
				run.LastLid = lidCF
				for _, piece in crate.Lid do
					CrateFx.put(frame, piece.Part, lidCF * CFrame.new(piece.Rest.Position * scale) * piece.Rest.Rotation)
				end
			end
		else
			if not run.LidLoose then
				run.LidLoose = true
				for _, piece in crate.Lid do
					piece.Part.Size = piece.Size
				end
			end
			local dt = t - O
			local h0 = crate.LidRest.Position.Y
			local vy, g = 15, 38
			local tLand = (vy + math.sqrt(vy * vy + 2 * g * math.max(h0 - 0.25, 0))) / g
			local at: Vector3
			local spin: CFrame
			if dt < tLand then
				at = run.Pos + run.Away * (4.2 * dt) + Vector3.new(0, h0 + vy * dt - 0.5 * g * dt * dt, 0)
				spin = CFrame.Angles(run.LidSpin * dt, 0, run.LidSpin * 0.4 * dt)
			else
				local after = dt - tLand
				local slide = 1 - math.exp(-after * 5)
				local bounce = math.max(0, math.sin(after / 0.25 * math.pi)) * 0.5 * math.exp(-after * 4)
				at = run.Pos + run.Away * (4.2 * tLand + 1.2 * slide) + Vector3.new(0, 0.25 + bounce, 0)
				-- lands flat (session.js: upside down), settling from its spin in 0.1 s
				local a0, b0 = run.LidSpin * tLand, run.LidSpin * 0.4 * tLand
				local aT, bT = math.round(a0 / math.pi) * math.pi, math.round(b0 / math.pi) * math.pi
				local s = clamp(after / 0.1)
				spin = CFrame.Angles(a0 + (aT - a0) * s, 0, b0 + (bT - b0) * s)
			end
			local lidCF = if melt >= 0.9 then CrateFx.HIDDEN else CFrame.new(at) * run.Turn * spin
			local fade = if melt >= 0.9 then 1 else melt
			if fade ~= run.LidFade then
				run.LidFade = fade
				for _, piece in crate.Lid do
					piece.Part.Transparency = piece.Transparency + (1 - piece.Transparency) * fade
				end
			end
			if not still(run.LastLid, lidCF) then
				run.LastLid = lidCF
				for _, piece in crate.Lid do
					CrateFx.put(frame, piece.Part, lidCF * piece.Rest)
				end
			end
			run.LidHidden = fade >= 1
		end
		-- seam glow: the crate's accent, then the tier climb (CrateMath.tierShown) on the thumps
		local seam = crate.Seam
		local seamOn = t >= C - 0.2 and t < O + 0.2
		local seamColor: Color3? = nil
		if seamOn then
			local shownTier = if t >= times.Thumps[1] then CrateMath.tierShown(t, times, run.Order) else nil
			run.SeamTier = shownTier
			seamColor = if shownTier ~= nil then CrateFx.tierColor(shownTier) else run.Accent
			local k = clamp((t - C + 0.2) / (O - C + 0.2))
			if seam ~= nil then
				if seamColor ~= run.SeamColor then
					seam.Color = seamColor :: Color3
				end
				seam.Transparency = 1 - (0.35 + 0.65 * k * (0.75 + 0.25 * math.sin(t * 22)))
			end
			local thump = 0
			for _, s in times.Thumps do
				local kk = (t - s) / 0.3
				if kk > 0 and kk < 1 then
					thump = math.max(thump, 1 - kk)
				end
			end
			if run.Glow ~= nil then
				(run.Glow :: CrateFx.Glow).Charge(
					seamColor,
					crate.Size * (1.6 + 0.8 * k + 0.8 * thump),
					clamp(0.25 + 0.55 * k + 0.4 * thump),
					y + crate.Height * sy
				)
			end
		else
			run.SeamTier = nil
			if seam ~= nil and run.SeamColor ~= nil then
				seam.Transparency = 1
			end
		end
		run.SeamColor = seamColor
		-- the glowing inside, once the lid is off
		local inner = crate.Inner
		local innerOn = t >= O and melt < 0.95
		if inner ~= nil and innerOn ~= run.InnerOn then
			run.InnerOn = innerOn
			inner.Color = run.Color
			inner.Transparency = if innerOn then 0 else 1
		end
		-- gun + card
		if t >= times.Reveal then
			local base = run.Pos + run.Turn * crate.RevealAt
			local gun = run.Gun
			local pose = CrateReveal.pose(t, {
				Reveal = times.Reveal,
				Collect = H,
				Base = base,
				Camera = cameraAt,
				Target = chest,
				GunHeight = if gun ~= nil then gun.Height else 1.6,
			})
			if gun ~= nil and not heavy.Skip then -- (audit 2026-11-14, round 6, client_ui_meta#31) set Lite: no gun
				gun.Show(pose.Gun, pose.GunScale)
				run.GunShown = pose.Gun ~= nil
			end
			if run.Card ~= nil then
				local visible = pose.CardScale > 0 and pose.CardFade > 0
				run.CardShown = visible;
				(run.Card :: CrateReveal.Card).Set(visible, pose.CardScale, pose.CardFade, pose.CardHeight - run.Pos.Y + (if count > 1 and run.Index % 2 == 0 then 1.5 else 0), t)
			end
		else
			if run.Gun ~= nil and run.GunShown then
				run.GunShown = false;
				(run.Gun :: CrateReveal.Gun).Show(nil, 1)
			end
			if run.Card ~= nil and run.CardShown then
				run.CardShown = false;
				(run.Card :: CrateReveal.Card).Set(false, 0, 0, 0, t)
			end
		end
	end

	local lastT = clock() - startAt
	local nowT = lastT
	local done = false

	local function apply(t: number)
		table.clear(frame.Parts)
		table.clear(frame.CFrames)
		local cameraAt = viewer()
		local chest = if t >= H then openerChest() else origin
		if styled ~= nil then
			styled.Step(t, frame, cameraAt, chest)
		end
		for _, run in runs do
			stepRun(run, t, cameraAt, chest)
		end
		for _, effect in effects do
			if not (heavy.Skip and heavy.Effects[effect]) then -- (audit 2026-11-14, round 6, client_ui_meta#31)
				effect.Step(t, frame)
			end
		end
		if #frame.Parts > 0 then
			Workspace:BulkMoveTo(frame.Parts, frame.CFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	local handle = {} :: Handle
	handle.Times = times
	handle.StartAt = startAt
	handle.SessionId = tostring(data.SessionId)
	handle.Folder = folder

	local function finish(natural: boolean)
		if done then
			return
		end
		done = true
		folder:Destroy()
		if natural and opts.OnEnd ~= nil then
			(opts.OnEnd :: () -> ())()
		end
	end

	function handle.Step(_self: Handle, now: number?)
		if done then
			return
		end
		local t = (if type(now) == "number" then now else clock()) - startAt
		nowT = t
		if t >= End or count == 0 then
			finish(true)
			return
		end
		apply(t)
		for _, shot in oneShots do
			if shot.At > lastT and shot.At <= t and not (heavy.Skip and shot.Heavy) then -- (audit 2026-11-14, round 6, client_ui_meta#31)
				fired[shot.Name] = (fired[shot.Name] or 0) + 1
				shot.Fire()
			end
		end
		lastT = math.max(lastT, t)
	end

	function handle.Stop(_self: Handle)
		finish(false)
	end

	function handle.IsDone(_self: Handle): boolean
		return done
	end

	function handle.Shake(_self: Handle, now: number?): Vector3
		local t = (if type(now) == "number" then now else clock()) - startAt
		if styled ~= nil then
			return styled.Shake(t)
		end
		return CrateShow.shakeAt(times, t, best)
	end

	-- (audit 2026-11-14, round 6, client_ui_meta#31) CrateController's Full / Lite switch on a running show
	-- (only with opts.LiveLod). "Lite" on a Full build: each heavy effect is stepped once at t = -1 (before all of
	-- them: each hides itself there) and not again, the guns go, a style hides its own heavy parts on its next Step
	-- (LiteNow), the ink trails are dropped (CrateInk.crate's key .. ":Trail"); the crate and its card play on. One
	-- way: nothing is created after play, so "Full" is true only for a show that is still Full.
	if opts.LiveLod == true then
		handle.SetLod = function(_self: Handle, level: string): boolean
			if level ~= "Lite" then
				return level == "Full" and not lite and not heavy.Skip
			end
			if lite or heavy.Skip or done then
				return true
			end
			heavy.Skip = true
			table.clear(frame.Parts)
			table.clear(frame.CFrames)
			for effect in heavy.Effects do
				pcall(effect.Step, -1, frame)
			end
			for _, run in runs do
				if run.Gun ~= nil and run.GunShown then
					run.GunShown = false;
					(run.Gun :: CrateReveal.Gun).Show(nil, 1)
				end
			end
			if ink ~= nil then
				local inkApi = ink :: CrateInk.Effects
				for k = 1, count do
					pcall(inkApi.Drop, folder.Name .. ":" .. k .. ":Trail")
				end
			end
			if #frame.Parts > 0 then
				Workspace:BulkMoveTo(frame.Parts, frame.CFrames, Enum.BulkMoveMode.FireCFrameChanged)
			end
			return true
		end
	end

	function handle.GetState(_self: Handle): State
		local t = nowT
		local phase = if done or t >= End
			then "End"
			elseif t < 0 then "Wait"
			elseif styled ~= nil then styled.Phase(t)
			elseif count > 0 and t < times.Lands[count] then "Drop"
			elseif t < C then "Settle"
			elseif t < O then "Charge"
			elseif t < H then "Reveal"
			elseif t < times.Melt then "Collect"
			else "Melt"
		local crates: { CrateState } = if styled ~= nil then styled.States(done) else {}
		for _, run in runs do
			table.insert(crates, {
				Slot = run.Item.Slot,
				SkinId = run.Item.SkinId,
				Tier = run.Order,
				Pos = run.Pos,
				Shown = run.Shown and not done,
				LidOff = run.LidLoose,
				SeamTier = run.SeamTier,
				Gun = run.GunShown and not done,
				Card = run.CardShown and not done,
				Melt = run.Melt,
			})
		end
		return {
			SessionId = handle.SessionId,
			T = t,
			Phase = phase,
			Done = done,
			Lod = if lite or heavy.Skip then "Lite" else "Full", -- (audit 2026-11-14, round 6, client_ui_meta#31) a show set Lite says Lite
			Count = count,
			Best = best,
			Instances = if done then 0 else #folder:GetDescendants(),
			Fired = table.clone(fired),
			Crates = crates,
		}
	end

	-- everything in place for the clock's t before it enters the world (one-shots already past never fire)
	if count > 0 and lastT < End then
		folder.Parent = showFolder(opts)
		apply(lastT) -- same call: nothing is drawn before it
	else
		finish(true)
	end
	return handle
end

return table.freeze(CrateShow)
