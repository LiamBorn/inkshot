--!strict
--[[
	MissionsInk — the ink splats of the Missions screen (reference/missions/PLAN.md §5a I1-I11, §5d; D13, D15, D22-D27),
	built on the game's ink kit (Client.UI.InkSplat: its landing / burst / dry curves, presets, splat art, droplet curves,
	graphics tiers) with FinalSettings' ink rules (Menus.Model.SettingsInk): kit splats land or burst BEHIND what they
	react to, droplets fly over everything in the overlay, and the ink runs at the kit's quarter speed while the controls
	keep their fast pace. The numbers are the preview's (reference/missions/preview/missions.js: makeFx, selectable(),
	landClaimSplat, clickInk / claimInk, ui.claim, MS.BC / MS.INK; the videos the user approved), read from
	MissionsMotion.T wherever it carries them.
	The user, 2026-11-04: a button's splat sits at the bar's LEFT end and shows ONLY when the button is clicked, in the
	BUTTON'S OWN colour ("Have the splat on the left of the buttons only appear when a user click on it, and make the
	splat match the same color as the Button"); CLAIM is the one button that also wears it while selected ("Make it so
	that the 'Claim' buttons get a splat effect when selected"); the splat drawn on CLAIM waits for the click too ("The
	splat should only appear when clicked").

	MissionsInk.new(layer, opts?) -> Ink    layer: the overlay the droplets fly in (the board's FlyLayer; a ScreenGui or
	                                         another container gets an InkSplat.layer made in it). opts, all optional:
	  Splat = Templates.Splat                the white Map Voting splat each button's own splat is cloned from
	  Drop = Templates.Drop                  the droplet the pool clones (default: a round Frame)
	  Size = 0.6                             the knob (Switches.InkSize): kit splats x Size, droplets round(n x (0.5 + 0.5 Size))
	  TimeScale = 4                          the ink's speed (Switches.InkTimeScale): the kit's curves play this much slower
	  Motion = MissionsMotion                T / Switches / Colors (default: the sibling MissionsMotion, else CONTRACT §5)
	  Switches = { [name] = value }          overrides on top of Motion.Switches (both read at every call)
	  Tier = () -> "High" | "Medium" | "Low" droplets per moment: High <= 10, Medium 60 % (<= 6), Low none (default: the kit's)
	  Pixel = () -> number                   screen px per design px for droplet sizes (default: the layer's height / 1080)
	  Seed = number                          fixed randomness (specs, previews)
	Every moment runs on the ink's own clock, which only Step(dt) moves (deterministic specs); a moment fired between
	two Steps starts at the last Step's time and shows its start pose at once.
	ink:ClickSplat(button, color?, opts?) -> Handle?
	    I3 (D23 / D24 / D26): the button's own splat (a clone of Splat, its child under all its art) lands at its LEFT end:
	    1.43 x its height, 7.5 % of its height in, mid-height, -9 deg; the kit's Stamp (x1.6 -> 0.96 -> 1) at the ink's
	    speed with 6 droplets in `color` (the colour the click leaves the button); holds 0.35 s, then dries (x0.85 + fade,
	    0.20 s Quad In). One splat per button: a new click restarts it. opts: Centre (the "+" squares: 1.6 x the height,
	    centred), Drops, Hold, BurstSize. Switches: ClickSplatSide "Center" centres it; SelectSplat "Hover" or
	    CornerSplats false give the earlier ink burst at the same spot instead; ClickBurst adds that burst on top.
	ink:SelectSplat(button, on, color?, opts?)
	    D27: CLAIM's selection splat (the same splat) lands with 3 droplets while it is selected (mouse over / pad focus)
	    and dries (0.20 s Quad In) when let go. Only a button named ClaimBtn (CONTRACT §2) unless SelectSplat = "Hover";
	    ClaimSelectSplat = false turns it off. opts.Centre as above.
	ink:ClaimLand(claimBtn, drops?)
	    I5 / I11 (D22): CLAIM's drawn splat (claimBtn.Splat, hidden at rest) lands x1.6 -> 0.96 -> 1 with 10 green droplets
	    and its selection splat lets go (the press). ClaimSplat "Rest": pass 4 when it lands with the button instead.
	ink:ClaimDry(claimBtn, toColor?)
	    I11: it takes `toColor` (CLAIMED's #1B1B1B; 0.14 s Quad Out from 0.08 s after its landing) and dries (x0.85 +
	    fade, 0.30 s Quad In from 0.30 s after its landing, never sooner than 0.22 s after this call: the server's answer
	    may come late). No colour: it dries in its own colour (a refused claim).
	ink:TabSplat(splat, tab, color?)
	    I2: the selected-tab splat jumps to `tab`'s left end 0.04 s later and lands itself (Stamp, 6 droplets); on the tab
	    it already marks it lands again at once (a click on the open tab, or DailySplat on DAILY).
	ink:OpenFlash(panel, opts?)
	    I1: two kit splats fitted to the panel (1.12 x its width, 1.04 x its height) land behind it, dark #1F9C3C then
	    green 0.05 kit s later at x0.97 (the Panel preset), hold 0.25 and fade 0.40 kit s. Call it at M1's start (its
	    0.02 s is built in). opts.Splats = { DailySplat, TabSplat }: they land themselves at +0.12 with 6 droplets each.
	ink:Land(target, color?, preset?, opts?)
	    I6 / I9: a kit splat lands behind `target` (x Size of its longer side x the knob, one overshoot), sits Hold kit s,
	    fades Fade kit s; Drops droplets 0.04 kit s later. A target named DailySplat / TabSplat (or opts.Self) lands ITSELF
	    (a UIScale "InkLand" + a turn, put back at rest). opts: Size, SizeH, Fit, Flash, FlashColor, Hold, Fade, Drops,
	    Behind (a GuiObject, false = over everything), Delay (real s), Self. MissionsMotion's T.Claim.RingSplat / TagSplat
	    tables can be passed as opts as they are.
	ink:Dot(target, color?, drops?, size?)
	    I7 / I8: a small plop behind it (the Dot preset, x size of its longer side x the knob; text targets use the text's
	    own bounds) + droplets. `drops` may be MissionsMotion's { Drops, Size } (T.Claim.CounterDot, T.Reset.Dot).
	ink:Burst(target, color?, drops?, size?, anchor?)   the 11-04 ink burst ("Left": at the bar's left end)
	ink:Spray(at, n?, color?, opts?)                    droplets only, from a GuiObject or a point (opts.Radius, Delay)
	ink:Close(seconds?)                                 I10: everything dries and is gone within `seconds` (M9's close)
	ink:Step(dt) -> busy   ink:IsBusy()   ink:Inspect()   ink:SplatOf(button)   ink:Clear()   ink:Destroy()
	Pooled: each button keeps its one splat; kit splat pictures, their holders and droplets go back to pools and rest
	hidden at transparency 1, so a screen fade never records one. Destroy removes everything MissionsInk made.
	Owner: ms-ink, "Missions build: ink splats" (reference/missions/build/ms-ink/CHANGES.md).
]]

-- Client.UI.InkSplat: MissionsInk < Missions < PassController < Controllers < Client > UI > InkSplat (walks up, so the
-- module works from either spot the build considered)
local function findKit(): ModuleScript
	local at: Instance? = script.Parent
	while at ~= nil do
		local ui = at:FindFirstChild("UI")
		local kit = if ui ~= nil then ui:FindFirstChild("InkSplat") else nil
		if kit ~= nil and kit:IsA("ModuleScript") then
			return kit
		end
		at = at.Parent
	end
	error("MissionsInk: Client.UI.InkSplat is missing", 0)
end

local InkSplat: any = (require :: any)(findKit())

type Preset = { From: number, Peak: number, Hit: number, Settle: number, Turn: number }

export type Options = {
	Splat: ImageLabel?,
	Drop: GuiObject?,
	Size: number?,
	TimeScale: number?,
	Motion: any?,
	Switches: { [string]: any }?,
	Tier: (() -> string)?,
	Pixel: (() -> number)?,
	Seed: number?,
}

export type ClickOptions = { Centre: boolean?, Drops: number?, Hold: number?, BurstSize: number? }

export type LandOptions = {
	Preset: (string | Preset)?,
	Size: number?,
	SizeH: number?,
	Fit: boolean?,
	Flash: boolean?,
	FlashColor: Color3?,
	Hold: number?,
	Fade: number?,
	Drops: number?,
	Behind: (GuiObject | boolean)?,
	Delay: number?,
	Self: boolean?,
}

export type SprayOptions = { Radius: number?, Delay: number? }

export type Handle = { Image: ImageLabel, Button: GuiObject, Generation: number }

local MissionsInk = {}

-- CONTRACT §5's switches (MissionsMotion.Switches is read first at every call)
local DEFAULT_SWITCHES: { [string]: any } = {
	InkFx = true,
	InkSize = 0.6,
	InkTimeScale = 4,
	CornerSplats = true,
	ClickSplatSide = "Left",
	SelectSplat = "Click",
	ClickBurst = false,
	ClaimSplat = "OnClick",
	ClaimSelectSplat = true,
}

-- CONTRACT §5's colours, plus the preview's ink tones (INK.dark / gold / blue)
local DEFAULT_COLORS: { [string]: Color3 } = {
	Green = Color3.fromHex("49F365"),
	Red = Color3.fromHex("FF3D5E"),
	Dark = Color3.fromHex("262626"),
	Coin = Color3.fromHex("FCC604"),
	Gem = Color3.fromHex("2E95FA"),
	Claimed = Color3.fromHex("1B1B1B"),
	Pink = Color3.fromHex("F3496E"),
	CardHover = Color3.fromHex("343434"),
	InkDark = Color3.fromHex("1F9C3C"),
	GoldInk = Color3.fromHex("FFC83D"),
	BlueInk = Color3.fromHex("3AA8FF"),
}

MissionsInk.Switches = table.clone(DEFAULT_SWITCHES)
MissionsInk.Colors = table.clone(DEFAULT_COLORS)
MissionsInk.Size = 0.6
MissionsInk.TimeScale = 4
MissionsInk.LayerName = "MissionsInk"
MissionsInk.SplatName = "ClickSplat" -- the splat a button wears (made on its first click), under all its art
MissionsInk.HolderName = "ClickSplatHolder" -- for a button whose own picture is its art: a box just under it
MissionsInk.ClaimName = "ClaimBtn" -- CONTRACT §2: the one button with a selection splat (D27)
MissionsInk.ClaimSplatName = "Splat" -- ClaimBtn.Splat: the user's drawn CLAIM splat (FinalChallanges 1598:734)
MissionsInk.ScaleName = "InkLand" -- the UIScale a landing target wears while it lands
MissionsInk.SelfNames = { DailySplat = true, TabSplat = true } :: { [string]: boolean } -- they land themselves
MissionsInk.SplatImage = "rbxassetid://104354803303416" -- MapVotingScreen's VoterSplat (no Splat template given)
MissionsInk.Budget = { High = 10, Medium = 6, Low = 0 } :: { [string]: number } -- droplets per moment (the kit's)
MissionsInk.MaxLive = 64 -- droplets alive at once (the oldest goes first): a spammed "+" stays cheap
MissionsInk.Attribute = "MissionsInk" -- on every instance MissionsInk makes

-- The preview's numbers (missions.js). Times are real seconds unless named kit (x the ink's TimeScale).
local SPLAT_REACH = 0.32 -- a button splat's droplets fly from 0.32 x its size (selectable's spray)
local CLAIM_REACH = 40 / 59.9 -- landClaimSplat: 40 board px round the 59.9 px drawn splat
local TAB_REACH = 0.6 -- landSel / landSelDaily: 0.6 x the selected-tab splat's size
local SELF_REACH = 0.7 -- any other self landing (SettingsInk's)
local TAB_INSET, TAB_DROP = 8 / 75, 34 / 75 -- the sub-tab splat's centre in its 75 px tall tab (Figma 1252, 129)
local LAND_SIZE, HOLD, FADE = 1.4, 0.3, 0.35 -- fx.land defaults (Hold / Fade: kit s)
local BURST_SIZE, BURST_DROPS, BURST_REACH, BURST_LEFT, LEFT_END = 1.5, 7, 0.55, 1.15, 0.12 -- fx.press
local FLASH_LAG, FLASH_SHRINK = 0.05, 0.97 -- the colour lands this late (kit s) and a little inside its flash
local DROP_LAG = 0.04 -- a landing's droplets leave this late (kit s)
local DOT_SIZE, DOT_HOLD, DOT_FADE, DOT_REACH, DOT_DROP = 2.2, 0.15, 0.3, 1.6, 7 -- fx.dot
local DROP_SIZE, DROP_HOLD, DROP_FADE, DROP_DRAG, DROP_GRAVITY = 10, 0.6, 0.3, 14, 14 -- the preview's drops()
local SPRAY_DROPS = 8
local CLOSE_TIME = 0.44 -- M9: the list folds, then the screen fades (when MissionsMotion.closeLength is missing)
local DESIGN_HEIGHT = 1080

type Numbers = {
	PressSize: number,
	CentreSize: number,
	Inset: number,
	Rotation: number,
	PressDrops: number,
	Hold: number,
	PressDry: number,
	PressTo: number,
	SelectSize: number,
	SelectInset: number,
	SelectRotation: number,
	SelectDrops: number,
	SelectDry: number,
	SelectTo: number,
	ClaimDrops: number,
	ClaimColorAt: number,
	ClaimColorTime: number,
	ClaimDryAt: number,
	ClaimDryTime: number,
	ClaimTo: number,
	TabDelay: number,
	TabDrops: number,
	FlashDelay: number,
	FlashGap: number,
	FlashHold: number,
	FlashFade: number,
	FlashSize: number,
	FlashSizeH: number,
	OpenTabDelay: number,
	OpenTabDrops: number,
}

local function pick(source: any, key: string, fallback: number): number
	local value = if type(source) == "table" then source[key] else nil
	return if type(value) == "number" then value else fallback
end

local function child(source: any, ...: string): any
	local at = source
	for _, key in { ... } do
		if type(at) ~= "table" then
			return nil
		end
		at = at[key]
	end
	return at
end

-- MissionsMotion.T's ink numbers over the preview's (they are the same numbers; T wins if it changes)
local function numbers(motion: any): Numbers
	local T = child(motion, "T")
	local press, pressDry = child(T, "Press", "Splat"), child(T, "Press", "SplatDry")
	local select, selectDry = child(T, "SelectSplat"), child(T, "SelectDry")
	local claimSplat, claimDry, claimed = child(T, "Claim", "Splat"), child(T, "Claim", "SplatDry"), child(T, "Claim", "Claimed")
	local tab, flash, tabs = child(T, "Tab", "Splat"), child(T, "Open", "PanelFlash"), child(T, "Open", "TabSplats")
	return {
		PressSize = pick(press, "Size", 1.43),
		CentreSize = pick(press, "CentreSize", 1.6),
		Inset = pick(press, "Inset", 0.075),
		Rotation = pick(press, "Rotation", -9),
		PressDrops = pick(press, "Drops", 6),
		Hold = pick(press, "Hold", 0.35),
		PressDry = pick(pressDry, "Time", 0.20),
		PressTo = pick(pressDry, "To", 0.85),
		SelectSize = pick(select, "Size", 1.43),
		SelectInset = pick(select, "Inset", 0.075),
		SelectRotation = pick(select, "Rotation", -9),
		SelectDrops = pick(select, "Drops", 3),
		SelectDry = pick(selectDry, "Time", 0.20),
		SelectTo = pick(selectDry, "To", 0.85),
		ClaimDrops = pick(claimSplat, "Drops", 10),
		ClaimColorAt = pick(claimed, "Delay", 0.08),
		ClaimColorTime = pick(claimed, "Time", 0.14),
		ClaimDryAt = pick(claimDry, "Delay", 0.30),
		ClaimDryTime = pick(claimDry, "Time", 0.30),
		ClaimTo = pick(claimDry, "To", 0.85),
		TabDelay = pick(tab, "Delay", 0.04),
		TabDrops = pick(tab, "Drops", 6),
		FlashDelay = pick(flash, "Delay", 0.02),
		FlashGap = pick(flash, "Gap", 0.05),
		FlashHold = pick(flash, "Hold", 0.25),
		FlashFade = pick(flash, "Fade", 0.40),
		FlashSize = pick(flash, "Size", 1.12),
		FlashSizeH = pick(flash, "SizeH", 1.04),
		OpenTabDelay = pick(tabs, "Delay", 0.12),
		OpenTabDrops = pick(tabs, "Drops", 6),
	}
end

-- the sibling MissionsMotion (PassController.Missions.MissionsMotion), if it loads
local function siblingMotion(): any
	local parent = script.Parent
	if parent == nil then
		return nil
	end
	local module = parent:FindFirstChild("MissionsMotion")
	if module == nil then
		local missions = parent:FindFirstChild("Missions")
		module = if missions ~= nil then missions:FindFirstChild("MissionsMotion") else nil
	end
	if module ~= nil and module:IsA("ModuleScript") then
		local ok, result = pcall(require :: any, module)
		if ok and type(result) == "table" then
			return result
		end
	end
	return nil
end

type Holder = { Frame: Frame, Live: number }

type Piece = {
	Image: ImageLabel,
	Holder: Holder,
	Burst: boolean,
	Preset: Preset,
	Start: number,
	Sign: number,
	Turn: number,
	Width: number,
	Height: number,
	Hold: number, -- kit s
	Fade: number, -- kit s
	DryAt: number?,
	DryRate: number?,
}

type PieceSpec = {
	Color: Color3,
	Preset: Preset,
	Burst: boolean,
	Start: number,
	Fit: boolean,
	Size: number,
	Hold: number,
	Fade: number,
	ZIndex: number,
}

type Droplet = {
	Inst: GuiObject,
	Image: boolean,
	Drop: any,
	Options: any,
	Start: number,
	Centre: Vector2, -- px in the layer
	Radius: number,
	Pixel: number,
	Ends: number,
	DryAt: number?,
	DryRate: number?,
}

-- a button's own splat (one per button, kept for its next click)
type ButtonSplat = {
	Button: GuiObject,
	Image: ImageLabel,
	Holder: Frame?, -- a box just under a button whose own picture is its art (the splat can't be its child)
	Mirror: boolean, -- the holder copies the button's layout (else it was placed in absolute px)
	Base: Vector2, -- its rest Size in scale units of the button's box
	Rotation: number,
	Start: number,
	Sign: number,
	Motion: boolean, -- lands with the kit's Stamp (InkFx); else it simply shows
	On: boolean, -- landed and not drying
	Live: boolean, -- shown (landing, holding or drying)
	Settled: boolean, -- posed at rest after its landing (no Step needed until its dry)
	DryAt: number?,
	DryTime: number,
	DryTo: number,
	Gen: number,
}

-- a landing target or the drawn CLAIM splat: our UIScale (or its Size, when it already wears someone else's UIScale)
type Posed = {
	Target: GuiObject,
	Scale: UIScale?,
	BaseSize: UDim2?,
	BaseRotation: number,
	Current: number,
}

type Landing = Posed & { Preset: Preset, Sign: number, Start: number, StopAt: number? }

type ClaimSplat = Posed & {
	Button: GuiObject,
	Image: ImageLabel,
	Shown: number,
	BaseColor: Color3,
	BaseTransparency: number,
	BaseVisible: boolean,
	Start: number,
	Sign: number,
	Motion: boolean,
	Live: boolean,
	Settled: boolean,
	From: Color3,
	To: Color3?,
	ColorAt: number?,
	ColorTime: number,
	DryAt: number?,
	DryTime: number,
	DryTo: number,
}

type TabState = { Tab: GuiObject?, Pending: GuiObject?, At: number, Color: Color3 }

type Timer = { At: number, Run: (number) -> () }

local function presetOf(value: any, fallback: string): Preset
	if type(value) == "table" then
		return value :: Preset
	end
	local presets = InkSplat.Presets
	return (if type(value) == "string" then presets[value] else nil) or presets[fallback]
end

local function hasLayout(container: Instance): boolean
	for _, item in container:GetChildren() do
		if item:IsA("UIGridStyleLayout") then
			return true
		end
	end
	return false
end

-- the box something is drawn in (a Folder passes through to the GuiObject above it)
local function frameOf(container: Instance): Instance?
	local at: Instance? = container
	while at ~= nil and at:IsA("Folder") do
		at = at.Parent
	end
	if at ~= nil and (at:IsA("GuiObject") or at:IsA("LayerCollector")) then
		return at
	end
	return nil
end

-- a target's centre and size in screen px, without the UIScale it wears itself (a pop, a press, a landing)
local function restBox(target: GuiObject): (Vector2, Vector2)
	local size = target.AbsoluteSize
	local centre = target.AbsolutePosition + size / 2
	local own = target:FindFirstChildWhichIsA("UIScale")
	if own ~= nil and own.Scale > 0.05 then
		size /= own.Scale
	end
	return centre, size
end

-- a text target's own text (the preview's titles are fitted text): its TextBounds where its alignment puts them
local function inkBox(target: GuiObject): (Vector2, Vector2)
	local centre, size = restBox(target)
	if target:IsA("TextLabel") or target:IsA("TextButton") then
		local text = target :: any
		local bounds: Vector2 = text.TextBounds
		if text.Text ~= "" and bounds.X > 0 and bounds.Y > 0 and bounds.X <= size.X + 1 and bounds.Y <= size.Y + 1 then
			local x, y = centre.X, centre.Y
			if text.TextXAlignment == Enum.TextXAlignment.Left then
				x = centre.X - size.X / 2 + bounds.X / 2
			elseif text.TextXAlignment == Enum.TextXAlignment.Right then
				x = centre.X + size.X / 2 - bounds.X / 2
			end
			if text.TextYAlignment == Enum.TextYAlignment.Top then
				y = centre.Y - size.Y / 2 + bounds.Y / 2
			elseif text.TextYAlignment == Enum.TextYAlignment.Bottom then
				y = centre.Y + size.Y / 2 - bounds.Y / 2
			end
			return Vector2.new(x, y), bounds
		end
	end
	return centre, size
end

-- the left end of a bar, where its splat sits: 12 % of its height in (the 11-04 burst's spot), at mid-height
local function leftEnd(target: GuiObject, inset: number?): (Vector2, number)
	local centre, size = restBox(target)
	return Vector2.new(centre.X - size.X / 2 + (inset or LEFT_END) * size.Y, centre.Y), size.Y
end

local function ownScale(target: GuiObject): UIScale?
	local mine = target:FindFirstChild(MissionsInk.ScaleName)
	if mine ~= nil and mine:IsA("UIScale") then
		return mine
	end
	if target:FindFirstChildWhichIsA("UIScale") ~= nil then
		return nil
	end
	local scale = Instance.new("UIScale")
	scale.Name = MissionsInk.ScaleName
	scale.Archivable = false
	scale:SetAttribute(MissionsInk.Attribute, true)
	scale.Parent = target
	return scale
end

local function makePosed(target: GuiObject): Posed
	local scale = ownScale(target)
	return {
		Target = target,
		Scale = scale,
		BaseSize = if scale == nil then target.Size else nil,
		BaseRotation = target.Rotation,
		Current = 1,
	}
end

local function pose(item: Posed, scale: number, turn: number)
	local target = item.Target
	local own = item.Scale
	local base = item.BaseSize
	if own ~= nil then
		if own.Parent ~= target then
			own.Parent = target
		end
		own.Scale = scale
	elseif base ~= nil then
		target.Size = UDim2.new(base.X.Scale * scale, base.X.Offset * scale, base.Y.Scale * scale, base.Y.Offset * scale)
	end
	target.Rotation = item.BaseRotation + turn
	item.Current = scale
end

local function unpose(item: Posed)
	local own = item.Scale
	local base = item.BaseSize
	if own ~= nil then
		own:Destroy()
		item.Scale = nil
	elseif base ~= nil then
		item.Target.Size = base
	end
	item.Target.Rotation = item.BaseRotation
	item.Current = 1
end

local function paint(inst: GuiObject, color: Color3, transparency: number)
	if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
		local image = inst :: any
		image.ImageColor3 = color
		image.ImageTransparency = transparency
	else
		inst.BackgroundColor3 = color
		inst.BackgroundTransparency = transparency
	end
end

local function fade(inst: GuiObject, transparency: number)
	if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
		(inst :: any).ImageTransparency = transparency
	else
		inst.BackgroundTransparency = transparency
	end
end

local function lerpColor(a: Color3, b: Color3, u: number): Color3
	return a:Lerp(b, math.clamp(u, 0, 1))
end

local function outQuad(u: number): number
	local v = math.clamp(u, 0, 1)
	return 1 - (1 - v) * (1 - v)
end

local Ink = {}
Ink.__index = Ink

type InkFields = {
	_layer: GuiObject,
	_knob: number,
	_ts: number,
	_k: number, -- kit time per ink time: InkSplat.TimeScale / TimeScale
	_motion: any,
	_switches: { [string]: any }?,
	_colors: { [string]: Color3 },
	_n: Numbers,
	_tier: (() -> string)?,
	_pixel: (() -> number)?,
	_random: Random,
	_splat: ImageLabel?,
	_drop: GuiObject?,
	_shown: number,
	_t: number,
	_timers: { Timer },
	_buttons: { [GuiObject]: ButtonSplat },
	_claims: { [GuiObject]: ClaimSplat },
	_landings: { [GuiObject]: Landing },
	_tabs: { [GuiObject]: TabState },
	_pieces: { Piece },
	_holders: number,
	_freeImages: { ImageLabel },
	_freeHolders: { Frame },
	_drops: { Droplet },
	_pool: { GuiObject },
	_made: number,
	_ownLayer: boolean,
	_destroyed: boolean,
}

export type Ink = typeof(setmetatable({} :: InkFields, Ink))

-- The overlay the droplets fly in: a full-size, see-through, non-archivable frame in `parent` (found again by name).
function MissionsInk.layer(parent: Instance, zIndex: number?): Frame
	return InkSplat.layer(parent, MissionsInk.LayerName, zIndex or 100)
end

function MissionsInk.new(layer: Instance, opts: Options?): Ink
	local o: Options = opts or {}
	local overlay: GuiObject = if layer:IsA("GuiObject") then layer :: any else MissionsInk.layer(layer)
	local motion = if o.Motion ~= nil then o.Motion else siblingMotion()
	local colors = table.clone(DEFAULT_COLORS)
	local given = child(motion, "Colors")
	if type(given) == "table" then
		for key, value in given do
			if typeof(value) == "Color3" then
				colors[key] = value
			end
		end
	end
	local template = o.Splat
	local shown = 0
	if template ~= nil then
		local marked = template:GetAttribute("InkShown")
		if type(marked) == "number" then
			shown = math.clamp(marked, 0, 1)
		elseif template.ImageTransparency < 0.95 then
			shown = template.ImageTransparency -- read once, at bind (never during a screen fade)
		end
	end
	local ts = o.TimeScale or pick(child(motion, "Switches"), "InkTimeScale", MissionsInk.TimeScale)
	if ts <= 0 then
		ts = MissionsInk.TimeScale
	end
	local fields: InkFields = {
		_layer = overlay,
		_knob = o.Size or pick(child(motion, "Switches"), "InkSize", MissionsInk.Size),
		_ts = ts,
		_k = InkSplat.TimeScale / ts,
		_motion = motion,
		_switches = o.Switches,
		_colors = colors,
		_n = numbers(motion),
		_tier = o.Tier,
		_pixel = o.Pixel,
		_random = if o.Seed ~= nil then Random.new(o.Seed) else Random.new(),
		_splat = template,
		_drop = o.Drop,
		_shown = shown,
		_t = 0,
		_timers = {},
		_buttons = {},
		_claims = {},
		_landings = {},
		_tabs = {},
		_pieces = {},
		_holders = 0,
		_freeImages = {},
		_freeHolders = {},
		_drops = {},
		_pool = {},
		_made = 0,
		_ownLayer = not layer:IsA("GuiObject"),
		_destroyed = false,
	}
	return setmetatable(fields, Ink)
end

------------------------------------------------------------------------------------------------------------ helpers
function Ink._switch(self: Ink, name: string): any
	local own = self._switches
	if own ~= nil and own[name] ~= nil then
		return own[name]
	end
	local live = child(self._motion, "Switches", name)
	if live ~= nil then
		return live
	end
	return DEFAULT_SWITCHES[name]
end

function Ink._inkOn(self: Ink): boolean
	return self:_switch("InkFx") ~= false
end

function Ink._splatsOn(self: Ink): boolean
	return self:_switch("CornerSplats") ~= false
end

-- the 11-04 latest look: a button's splat shows on a click only (else the earlier looks: the burst on a click)
function Ink._clickMode(self: Ink): boolean
	return self:_splatsOn() and self:_switch("SelectSplat") ~= "Hover"
end

function Ink._color(self: Ink, name: string): Color3
	return self._colors[name] or DEFAULT_COLORS[name] or Color3.new(1, 1, 1)
end

function Ink._tierName(self: Ink): string
	local source = self._tier
	if source ~= nil then
		local ok, value = pcall(source)
		if ok and (value == "Low" or value == "Medium" or value == "High") then
			return value
		end
	end
	local full = InkSplat.dropletCount(10)
	return if full <= 0 then "Low" elseif full >= 10 then "High" else "Medium"
end

-- The kit's tier rule (High all, Medium 60 %, Low none) on our own tier source, then the per-moment budget.
function Ink._budget(self: Ink, count: number): number
	if count <= 0 then
		return 0
	end
	local tier = self:_tierName()
	local share = if tier == "Low" then 0 elseif tier == "Medium" then math.max(1, math.floor(count * 0.6 + 0.5)) else count
	local cap = MissionsInk.Budget[tier]
	if cap ~= nil then
		share = math.min(share, cap)
	end
	return share
end

function Ink._pixelNow(self: Ink): number
	local source = self._pixel
	if source ~= nil then
		local ok, value = pcall(source)
		if ok and type(value) == "number" and value > 0 then
			return value
		end
	end
	return math.max(self._layer.AbsoluteSize.Y, 1) / DESIGN_HEIGHT
end

function Ink._landEnd(self: Ink, preset: Preset): number
	return InkSplat.landEnd(preset) / self._k
end

-- runs `run(at)` once the ink's clock reaches now + `delay` (at = that exact time)
function Ink._after(self: Ink, delay: number, run: (number) -> ())
	table.insert(self._timers, { At = self._t + math.max(delay, 0), Run = run })
end

------------------------------------------------------------------------------------------------- kit splat pieces
-- A see-through box for one kit splat, centred at `centre` (absolute px), `box` px big: just under `behind` in its
-- parent (climbing out of auto-layouts and scrolling frames, which would move or clip it), or in the overlay.
function Ink._holder(self: Ink, behind: GuiObject?, centre: Vector2, box: Vector2): Holder?
	local container: Instance = self._layer
	local zIndex = 1
	if behind ~= nil then
		local below: GuiObject = behind
		local parent: Instance? = behind.Parent
		while parent ~= nil and parent:IsA("GuiObject") and (parent:IsA("ScrollingFrame") or hasLayout(parent)) do
			below = parent :: any
			parent = parent.Parent
		end
		if parent ~= nil and frameOf(parent) ~= nil and not hasLayout(parent) then
			container = parent
			zIndex = below.ZIndex - 1 -- ties go to the later child: just under `below`, over the rest
		end
	end
	local frame = frameOf(container)
	if frame == nil then
		return nil
	end
	local origin: Vector2 = (frame :: any).AbsolutePosition
	local extent: Vector2 = (frame :: any).AbsoluteSize
	if extent.X <= 0 or extent.Y <= 0 or box.X <= 0 or box.Y <= 0 then
		return nil
	end
	local holder = table.remove(self._freeHolders)
	if holder == nil then
		local made = Instance.new("Frame")
		made.Name = "InkSplat"
		made.Archivable = false
		made.BackgroundTransparency = 1
		made.BorderSizePixel = 0
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Active = false
		made.Selectable = false
		made:SetAttribute("InkSplatFx", true)
		made:SetAttribute(MissionsInk.Attribute, true)
		holder = made
	end
	local hold = holder :: Frame
	hold.Position = UDim2.fromScale((centre.X - origin.X) / extent.X, (centre.Y - origin.Y) / extent.Y)
	hold.Size = UDim2.fromScale(box.X / extent.X, box.Y / extent.Y) -- scale units: right under any UIScale
	hold.ZIndex = zIndex
	hold.Visible = true
	hold.Parent = container
	self._holders += 1
	return { Frame = hold, Live = 0 }
end

function Ink._piece(self: Ink, holder: Holder, spec: PieceSpec): Piece
	local art = InkSplat.Art.Splats
	local random = self._random
	local image = table.remove(self._freeImages)
	if image == nil then
		local made = Instance.new("ImageLabel")
		made.Name = "Ink"
		made.Archivable = false
		made.BackgroundTransparency = 1
		made.BorderSizePixel = 0
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Position = UDim2.fromScale(0.5, 0.5)
		made.ScaleType = Enum.ScaleType.Stretch
		made.Active = false
		made.Selectable = false
		made:SetAttribute(MissionsInk.Attribute, true)
		image = made
	end
	local picture = image :: ImageLabel
	picture.Size = UDim2.fromScale(spec.Size, spec.Size)
	picture.Image = art[random:NextInteger(1, #art)]
	picture.ImageColor3 = spec.Color
	picture.ImageTransparency = 1
	picture.ZIndex = spec.ZIndex
	picture.Visible = true
	-- a fitted (stretched) splat keeps its orientation: turning a wide box would swing its lobes up and down
	local turn = if spec.Fit then (if random:NextNumber() < 0.5 then 0 else 180) else random:NextNumber() * 360
	local sign = if spec.Fit then 0 elseif random:NextNumber() < 0.5 then -1 else 1
	picture.Rotation = turn
	picture.Parent = holder.Frame
	holder.Live += 1
	local piece: Piece = {
		Image = picture,
		Holder = holder,
		Burst = spec.Burst,
		Preset = spec.Preset,
		Start = spec.Start,
		Sign = sign,
		Turn = turn,
		Width = spec.Size,
		Height = spec.Size,
		Hold = spec.Hold,
		Fade = spec.Fade,
		DryAt = nil,
		DryRate = nil,
	}
	table.insert(self._pieces, piece)
	return piece
end

function Ink._removePiece(self: Ink, index: number)
	local piece = table.remove(self._pieces, index) :: Piece
	local image = piece.Image
	image.ImageTransparency = 1
	image.Visible = false
	image.Parent = nil
	table.insert(self._freeImages, image)
	local holder = piece.Holder
	holder.Live -= 1
	if holder.Live <= 0 then
		holder.Frame.Parent = nil
		table.insert(self._freeHolders, holder.Frame)
		self._holders -= 1
	end
end

-- A landing kit splat for a target centred at `centre`, `extent` px (a darker flash first with Flash), behind `behind`.
function Ink._lay(self: Ink, behind: GuiObject?, centre: Vector2, extent: Vector2, color: Color3, o: LandOptions, preset: Preset, start: number): { Piece }
	local size = o.Size or LAND_SIZE
	local box: Vector2
	if o.Fit then
		box = Vector2.new(size * extent.X, (o.SizeH or size) * extent.Y)
	else
		local side = size * self._knob * math.max(extent.X, extent.Y)
		box = Vector2.new(side, side)
	end
	local holder = self:_holder(behind, centre, box)
	if holder == nil then
		return {}
	end
	local spec: PieceSpec = {
		Color = color,
		Preset = preset,
		Burst = false,
		Start = start,
		Fit = o.Fit == true,
		Size = 1,
		Hold = o.Hold or HOLD,
		Fade = o.Fade or FADE,
		ZIndex = 2,
	}
	if not o.Flash then
		return { self:_piece(holder, spec) }
	end
	local flash = table.clone(spec)
	flash.Color = o.FlashColor or self:_color("InkDark")
	flash.ZIndex = 1
	local first = self:_piece(holder, flash)
	spec.Start = start + FLASH_LAG * self._ts
	spec.Size = FLASH_SHRINK
	return { first, self:_piece(holder, spec) }
end

---------------------------------------------------------------------------------------------------------- droplets
function Ink._newDroplet(self: Ink): GuiObject
	local template = self._drop
	local made: GuiObject
	if template ~= nil then
		made = template:Clone()
	else
		local frame = Instance.new("Frame")
		frame.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
		made = frame
	end
	made.Name = "Droplet"
	made.Archivable = false
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Active = false
	made.Selectable = false
	made.Visible = false
	made.BackgroundTransparency = 1
	fade(made, 1)
	if made.ZIndex < 2 then
		made.ZIndex = 2
	end
	made:SetAttribute(MissionsInk.Attribute, true)
	made.Parent = self._layer
	self._made += 1
	return made
end

function Ink._recycle(self: Ink, inst: GuiObject)
	inst.Visible = false
	fade(inst, 1)
	table.insert(self._pool, inst)
end

-- Droplets the way the preview throws them: from 0.9 of `radius` x the knob round `centre` (absolute px), `full`
-- of them at full size: the knob throws round(n x (0.5 + 0.5 Size)), the tier and the budget trim that.
function Ink._spray(self: Ink, centre: Vector2, radius: number, full: number?, color: Color3, o: { Size: number?, Spread: number?, Delay: number? }?)
	local n = full or 0
	if self._destroyed or n <= 0 or not self:_inkOn() then
		return
	end
	local knob = self._knob
	local count = self:_budget(math.max(2, math.floor(n * (0.5 + 0.5 * knob) + 0.5)))
	if count <= 0 then
		return
	end
	local d = o or {}
	local size = (d.Size or DROP_SIZE) * (0.4 + 0.6 * knob)
	local spread = d.Spread or 1
	local options = {
		Start = 0.9,
		Distance = { 0.15 * spread, 0.6 * spread },
		Size = { size * 0.6, size * 1.4 },
		Hold = DROP_HOLD,
		Fade = DROP_FADE,
		Drag = DROP_DRAG,
		Gravity = DROP_GRAVITY,
	}
	local layer = self._layer
	local pixel = self:_pixelNow()
	local start = self._t + (d.Delay or 0)
	local at = centre - layer.AbsolutePosition
	local drops = self._drops
	for _, drop in InkSplat.drops(count, options, self._random:NextInteger(1, 2147483646)) do
		while #drops >= MissionsInk.MaxLive do
			local oldest = table.remove(drops, 1) :: Droplet
			self:_recycle(oldest.Inst)
		end
		local inst = table.remove(self._pool)
		if inst == nil then
			inst = self:_newDroplet()
		end
		local droplet = inst :: GuiObject
		paint(droplet, color, 1)
		droplet.Visible = false
		table.insert(drops, {
			Inst = droplet,
			Image = droplet:IsA("ImageLabel") or droplet:IsA("ImageButton"),
			Drop = drop,
			Options = options,
			Start = start,
			Centre = at,
			Radius = radius * knob,
			Pixel = pixel,
			Ends = start + InkSplat.dropEnd(drop, options) / self._k,
			DryAt = nil,
			DryRate = nil,
		})
	end
end

----------------------------------------------------------------------------------------------- the button splats
-- A clone of the Map Voting splat (or a plain one), resting hidden.
function Ink._cloneSplat(self: Ink): ImageLabel
	local template = self._splat
	local image: ImageLabel
	if template ~= nil then
		image = template:Clone()
		for _, item in image:GetChildren() do
			if item:IsA("UIScale") or item:IsA("UIAspectRatioConstraint") or item:IsA("UISizeConstraint") then
				item:Destroy() -- we size and scale it ourselves
			end
		end
	else
		image = Instance.new("ImageLabel")
		image.Image = MissionsInk.SplatImage
		image.ScaleType = Enum.ScaleType.Stretch
		image.BorderSizePixel = 0
	end
	image.Name = MissionsInk.SplatName
	image.Archivable = false
	image.BackgroundTransparency = 1
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Active = false
	image.Selectable = false
	image.ImageTransparency = 1
	image.Visible = false
	image:SetAttribute(MissionsInk.Attribute, true)
	return image
end

-- The splat a button wears, made on first use: its child under all its art (the preview's first child, so it rides
-- the button's scale, squash and shake), or, for a button whose own picture is its art, a box just under the button.
function Ink._buttonSplat(self: Ink, button: GuiObject): ButtonSplat?
	local record = self._buttons[button]
	if record ~= nil then
		local alive = record.Image.Parent ~= nil and (record.Holder == nil or (record.Holder :: Frame).Parent ~= nil)
		if alive then
			return record
		end
		self._buttons[button] = nil
		record.Image:Destroy()
		if record.Holder ~= nil then
			(record.Holder :: Frame):Destroy()
		end
	end
	if button.Parent == nil then
		return nil
	end
	self:_prune()
	local image = self:_cloneSplat()
	local lowest: number? = nil
	for _, item in button:GetChildren() do
		if item:IsA("GuiObject") and item:GetAttribute(MissionsInk.Attribute) == nil then
			lowest = if lowest == nil then item.ZIndex else math.min(lowest :: number, item.ZIndex)
		end
	end
	local holder: Frame? = nil
	local mirror = false
	if lowest ~= nil then
		image.ZIndex = (lowest :: number) - 1
		image.Parent = button
	else
		local made = Instance.new("Frame")
		made.Name = MissionsInk.HolderName
		made.Archivable = false
		made.BackgroundTransparency = 1
		made.BorderSizePixel = 0
		made.Active = false
		made.Selectable = false
		made:SetAttribute(MissionsInk.Attribute, true)
		image.ZIndex = 1
		image.Parent = made
		holder = made
		local parent = button.Parent
		mirror = parent ~= nil and not parent:IsA("ScrollingFrame") and not hasLayout(parent)
	end
	local made: ButtonSplat = {
		Button = button,
		Image = image,
		Holder = holder,
		Mirror = mirror,
		Base = Vector2.new(1, 1),
		Rotation = -9,
		Start = 0,
		Sign = 1,
		Motion = false,
		On = false,
		Live = false,
		Settled = true,
		DryAt = nil,
		DryTime = 0.2,
		DryTo = 0.85,
		Gen = 0,
	}
	self._buttons[button] = made
	return made
end

-- Puts the box a holder-borne splat lives in just under its button (its layout copied, or absolute px).
function Ink._placeHolder(self: Ink, record: ButtonSplat): boolean
	local holder = record.Holder
	if holder == nil then
		return true
	end
	local button = record.Button
	local parent = button.Parent
	if parent == nil then
		return false
	end
	if record.Mirror then
		holder.AnchorPoint = button.AnchorPoint
		holder.Position = button.Position
		holder.Size = button.Size
		holder.Rotation = 0
		holder.ZIndex = button.ZIndex - 1 -- ties go to the later child: just under the button
		holder.Parent = parent
		return true
	end
	-- the button sits in an auto-layout or a scrolling frame: the box goes above it, in absolute px
	local below: GuiObject = button
	local container: Instance? = parent
	while container ~= nil and container:IsA("GuiObject") and (container:IsA("ScrollingFrame") or hasLayout(container)) do
		below = container :: any
		container = container.Parent
	end
	local frame = if container ~= nil then frameOf(container) else nil
	if frame == nil then
		return false
	end
	local origin: Vector2 = (frame :: any).AbsolutePosition
	local extent: Vector2 = (frame :: any).AbsoluteSize
	local centre, size = restBox(button)
	if extent.X <= 0 or extent.Y <= 0 then
		return false
	end
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale((centre.X - origin.X) / extent.X, (centre.Y - origin.Y) / extent.Y)
	holder.Size = UDim2.fromScale(size.X / extent.X, size.Y / extent.Y)
	holder.ZIndex = below.ZIndex - 1
	holder.Parent = container
	return true
end

-- The splat's spot from the button's height: `size` x the height, `inset` x the height in from its left end, at
-- mid-height (or centred). Scale units of the button's box, so it holds under any UIScale and on any layout.
function Ink._placeButton(self: Ink, record: ButtonSplat, centre: boolean, size: number, inset: number): boolean
	local button = record.Button
	local abs = button.AbsoluteSize
	if abs.X <= 0 or abs.Y <= 0 or button.Parent == nil then
		return false
	end
	if not self:_placeHolder(record) then
		return false
	end
	local r = abs.Y / abs.X -- the button's height in its widths (a uniform UIScale keeps it)
	record.Base = Vector2.new(size * r, size)
	record.Image.Position = if centre then UDim2.fromScale(0.5, 0.5) else UDim2.fromScale(inset * r, 0.5)
	return true
end

-- the splat's centre and size in screen px at rest (where its droplets fly from)
function Ink._buttonBox(self: Ink, record: ButtonSplat, centre: boolean, size: number, inset: number): (Vector2, number)
	local middle, box = restBox(record.Button)
	local own = record.Button:FindFirstChildWhichIsA("UIScale")
	if own ~= nil and own.Scale > 0.05 and record.Holder == nil then
		box *= own.Scale -- the splat rides the button's own scale: measure it as it shows
	end
	local side = size * box.Y
	if centre then
		return middle, side
	end
	return Vector2.new(middle.X - box.X / 2 + inset * box.Y, middle.Y), side
end

function Ink._poseButton(self: Ink, record: ButtonSplat, t: number): boolean
	local scale, turn, alpha = 1, 0, 1
	local settled = true
	local age = t - record.Start
	if record.Motion and age < self:_landEnd(InkSplat.Presets.Stamp) then
		local at = InkSplat.land(math.max(age, 0) * self._k, InkSplat.Presets.Stamp, record.Sign)
		scale, turn = at.Scale, at.Rotation
		settled = false
	end
	local dryAt = record.DryAt
	if dryAt ~= nil and t >= dryAt then
		record.On = false
		settled = false
		local v = math.clamp((t - dryAt) / math.max(record.DryTime, 1e-3), 0, 1)
		v *= v -- Quad In
		if v >= 1 then
			return true
		end
		scale *= 1 - (1 - record.DryTo) * v
		alpha *= 1 - v
	end
	record.Settled = settled
	local image = record.Image
	image.Size = UDim2.fromScale(record.Base.X * scale, record.Base.Y * scale)
	image.Rotation = record.Rotation + turn
	image.ImageTransparency = self._shown + (1 - self._shown) * (1 - alpha)
	return false
end

function Ink._hideButton(record: ButtonSplat)
	record.Live = false
	record.On = false
	record.Settled = true
	record.DryAt = nil
	local image = record.Image
	image.ImageTransparency = 1
	image.Visible = false
	image.Size = UDim2.fromScale(record.Base.X, record.Base.Y)
	image.Rotation = record.Rotation
	local holder = record.Holder
	if holder ~= nil then
		holder.Visible = false
	end
end

-- lands a button's splat in `color` (start pose at once) and throws `drops` droplets from it
function Ink._landButton(self: Ink, record: ButtonSplat, color: Color3, drops: number, centre: boolean, size: number, inset: number, rotation: number): boolean
	if not self:_placeButton(record, centre, size, inset) then
		return false
	end
	record.Gen += 1
	record.Start = self._t
	record.Sign = if self._random:NextNumber() < 0.5 then -1 else 1
	record.Motion = self:_inkOn()
	record.On = true
	record.Live = true
	record.Settled = false
	record.DryAt = nil
	record.Rotation = rotation
	local image = record.Image
	image.ImageColor3 = color
	image.Visible = true
	local holder = record.Holder
	if holder ~= nil then
		holder.Visible = true
	end
	self:_poseButton(record, self._t)
	if drops > 0 then
		local at, side = self:_buttonBox(record, centre, size, inset)
		self:_spray(at, side * SPLAT_REACH, drops, color, nil)
	end
	return true
end

---------------------------------------------------------------------------------------------------- self landings
-- A target lands ITSELF (the selected-tab splats): the kit's preset (Stamp: x1.6 -> 0.96 -> 1, turning in), its start
-- pose at `start` (on the ink's clock), droplets from `reach` x its rest size. A new landing restarts a running one.
function Ink._landSelf(self: Ink, target: GuiObject, color: Color3, drops: number, reach: number, start: number, preset: Preset?)
	if not self:_inkOn() then
		return -- with the ink off it simply sits
	end
	local landing = self._landings[target]
	if landing == nil then
		local made = makePosed(target) :: Landing
		made.Preset = preset or InkSplat.Presets.Stamp
		made.Sign = 1
		made.Start = start
		landing = made
		self._landings[target] = made
	end
	local item = landing :: Landing
	local centre, extent = restBox(target)
	if item.Scale == nil then
		extent /= math.max(item.Current, 0.05) -- measured at rest (a landing under way through its Size)
	end
	item.Preset = preset or InkSplat.Presets.Stamp
	item.Sign = if self._random:NextNumber() < 0.5 then -1 else 1
	item.Start = start
	item.StopAt = nil
	local at = InkSplat.land(math.max(self._t - start, 0) * self._k, item.Preset, item.Sign)
	pose(item, at.Scale, at.Rotation)
	if drops > 0 and extent.X > 0 and extent.Y > 0 then
		self:_spray(centre, reach * math.max(extent.X, extent.Y), drops, color, nil)
	end
end

-- which tab the selected-tab splat marks now: `tab` or a sibling button whose left end is nearest its centre
function Ink._restingTab(self: Ink, splat: GuiObject, tab: GuiObject): GuiObject?
	local centre = restBox(splat)
	local best: GuiObject? = nil
	local bestGap = math.huge
	local function consider(candidate: GuiObject)
		local size = candidate.AbsoluteSize
		if size.X <= 0 or size.Y <= 0 then
			return
		end
		local point, height = leftEnd(candidate, TAB_INSET)
		local gap = (point - centre).Magnitude
		if gap < bestGap and gap <= 1.5 * height then
			best, bestGap = candidate, gap
		end
	end
	consider(tab)
	local parent = splat.Parent
	if parent ~= nil then
		for _, item in parent:GetChildren() do
			if item ~= tab and item ~= splat and item:IsA("GuiButton") then
				consider(item :: GuiObject)
			end
		end
	end
	return best
end

-- Moves the selected-tab splat from the tab it marks to `tab`: the same offset from the new tab (layout units when
-- they are siblings, so a tab's pop never skews it), else in screen px through its parent's scale units.
function Ink._moveTab(self: Ink, splat: GuiObject, state: TabState, tab: GuiObject)
	local from = state.Tab
	state.Tab = tab
	if from == tab then
		return
	end
	if from ~= nil and from.Parent == splat.Parent and tab.Parent == splat.Parent then
		splat.Position = splat.Position + (tab.Position - from.Position)
		return
	end
	local parent = splat.Parent
	if parent == nil or not (parent:IsA("GuiObject") or parent:IsA("LayerCollector")) then
		return
	end
	local area: Vector2 = (parent :: any).AbsoluteSize
	if area.X <= 0 or area.Y <= 0 then
		return
	end
	local goal: Vector2
	local current = restBox(splat)
	if from ~= nil then
		local a = leftEnd(from, TAB_INSET)
		local b = leftEnd(tab, TAB_INSET)
		goal = current + (b - a)
	else
		local point, height = leftEnd(tab, TAB_INSET)
		goal = Vector2.new(point.X, point.Y - height / 2 + TAB_DROP * height)
	end
	local delta = goal - current
	splat.Position = splat.Position + UDim2.fromScale(delta.X / area.X, delta.Y / area.Y)
end

------------------------------------------------------------------------------------------------------------ moments
-- I3: the button's own splat lands at its left end in `color`, holds, dries (see the header).
function Ink.ClickSplat(self: Ink, button: GuiObject, color: Color3?, opts: ClickOptions?): Handle?
	if self._destroyed or button == nil then
		return nil
	end
	local o: ClickOptions = opts or {}
	local n = self._n
	local ink = color or self:_color("Green")
	local drops = o.Drops or n.PressDrops
	local square = o.Centre == true
	local centre = square or self:_switch("ClickSplatSide") == "Center"
	local anchor = if centre then "Centre" else "Left"
	if not self:_clickMode() then
		-- the earlier looks (SelectSplat "Hover", or no button splats): the 11-04 ink burst at the same spot
		self:Burst(button, ink, drops, o.BurstSize, anchor)
		return nil
	end
	local record = self:_buttonSplat(button)
	if record == nil then
		return nil
	end
	local size = if square then n.CentreSize else n.PressSize
	if not self:_landButton(record, ink, drops, centre, size, n.Inset, n.Rotation) then
		return nil
	end
	record.DryAt = self._t + (o.Hold or n.Hold)
	record.DryTime = n.PressDry
	record.DryTo = n.PressTo
	if self:_switch("ClickBurst") == true then
		self:Burst(button, ink, drops, o.BurstSize, anchor)
	end
	return { Image = record.Image, Button = button, Generation = record.Gen }
end

-- D27: CLAIM's selection splat while selected (see the header).
function Ink.SelectSplat(self: Ink, button: GuiObject, on: boolean, color: Color3?, opts: { Centre: boolean? }?)
	if self._destroyed or button == nil then
		return
	end
	local n = self._n
	if not on then
		local record = self._buttons[button]
		if record ~= nil and record.On then
			record.On = false
			record.DryAt = if record.DryAt ~= nil then math.min(record.DryAt :: number, self._t) else self._t
			record.DryTime = n.SelectDry
			record.DryTo = n.SelectTo
		end
		return
	end
	if not self:_splatsOn() or not button.Visible then
		return
	end
	local hover = self:_switch("SelectSplat") == "Hover"
	if not hover and (self:_switch("ClaimSelectSplat") == false or button.Name ~= MissionsInk.ClaimName) then
		return -- click-only: every button but CLAIM (D24 / D27)
	end
	local record = self:_buttonSplat(button)
	if record == nil or record.On then
		return -- already wearing it (selected, or a click's splat holding)
	end
	local centre = opts ~= nil and opts.Centre == true
	local size = if centre then n.CentreSize else n.SelectSize
	self:_landButton(record, color or self:_color("Green"), n.SelectDrops, centre, size, n.SelectInset, n.SelectRotation)
end

function Ink._claimImage(self: Ink, claimBtn: GuiObject): ImageLabel?
	local found = claimBtn:FindFirstChild(MissionsInk.ClaimSplatName)
	if found ~= nil and found:IsA("ImageLabel") then
		return found
	end
	return nil
end

-- I5 / I11: CLAIM's drawn splat lands with 10 green droplets (see the header).
function Ink.ClaimLand(self: Ink, claimBtn: GuiObject, drops: number?)
	if self._destroyed or claimBtn == nil then
		return
	end
	self:SelectSplat(claimBtn, false) -- the press lets go of its selection splat (the preview's hover(false))
	local green = self:_color("Green")
	local n = drops or self._n.ClaimDrops
	local clickMode = self:_clickMode()
	local image = self:_claimImage(claimBtn)
	local land = image ~= nil and self:_splatsOn() and (clickMode or self:_switch("ClaimSplat") ~= "Rest")
	if land then
		local splat = image :: ImageLabel
		local record = self._claims[claimBtn]
		if record == nil or record.Image ~= splat then
			self:_prune()
			local shownMark = splat:GetAttribute("InkShown")
			local made = makePosed(splat) :: ClaimSplat
			made.Button = claimBtn
			made.Image = splat
			made.Shown = if type(shownMark) == "number" then math.clamp(shownMark, 0, 1) else 0
			made.BaseColor = splat.ImageColor3
			made.BaseTransparency = splat.ImageTransparency
			made.BaseVisible = splat.Visible
			made.ColorTime = self._n.ClaimColorTime
			made.DryTime = self._n.ClaimDryTime
			made.DryTo = self._n.ClaimTo
			made.From = green
			made.Live = false
			made.Settled = true
			made.Motion = false
			made.Start = 0
			made.Sign = 1
			record = made
			self._claims[claimBtn] = made
		end
		local item = record :: ClaimSplat
		if item.Scale == nil and item.BaseSize == nil then
			local again = makePosed(splat)
			item.Scale, item.BaseSize, item.BaseRotation, item.Current = again.Scale, again.BaseSize, item.BaseRotation, 1
		end
		item.Start = self._t
		item.Sign = if self._random:NextNumber() < 0.5 then -1 else 1
		item.Motion = self:_inkOn()
		item.Live = true
		item.Settled = false
		item.DryAt = nil
		item.ColorAt = nil
		item.To = nil
		item.From = green
		splat.ImageColor3 = green
		splat.Visible = true
		local centre, extent = restBox(splat) -- measured before its start pose
		if item.Scale == nil then
			extent /= math.max(item.Current, 0.05)
		end
		self:_stepClaim(item, self._t)
		if n > 0 then
			self:_spray(centre, CLAIM_REACH * math.max(extent.X, extent.Y), n, green, nil)
		end
	end
	if not land or not clickMode or self:_switch("ClickBurst") == true then
		self:Burst(claimBtn, green, n, 1.8, if self:_switch("ClickSplatSide") == "Center" then "Centre" else "Left")
	end
end

-- I11: the drawn splat takes `toColor` and dries (see the header).
function Ink.ClaimDry(self: Ink, claimBtn: GuiObject, toColor: Color3?)
	if self._destroyed or claimBtn == nil then
		return
	end
	local n = self._n
	local record = self._claims[claimBtn]
	local t = self._t
	if not self:_clickMode() then
		-- the earlier looks: a dot at CLAIM's left end, and the drawn splat dries now in its own colour
		self:Dot(claimBtn, self:_color("Green"), 4, 1.4, if self:_switch("ClickSplatSide") == "Center" then nil else "Left")
		if record ~= nil and record.Live then
			record.DryAt = t
		end
		return
	end
	if record == nil or not record.Live then
		return
	end
	if toColor ~= nil then
		record.From = record.Image.ImageColor3
		record.To = toColor
		record.ColorAt = math.max(t, record.Start + n.ClaimColorAt)
		record.ColorTime = n.ClaimColorTime
	end
	record.DryAt = math.max(t + n.ClaimDryAt - n.ClaimColorAt, record.Start + n.ClaimDryAt)
	record.DryTime = n.ClaimDryTime
	record.DryTo = n.ClaimTo
end

-- I2: the selected-tab splat moves to `tab` and lands (see the header).
function Ink.TabSplat(self: Ink, splat: GuiObject, tab: GuiObject, color: Color3?)
	if self._destroyed or splat == nil or tab == nil or not self:_splatsOn() then
		return
	end
	local ink = color or self:_color("Green")
	local state = self._tabs[splat]
	if state == nil then
		local made: TabState = { Tab = nil, Pending = nil, At = 0, Color = ink }
		made.Tab = self:_restingTab(splat, tab)
		state = made
		self._tabs[splat] = made
	end
	local s = state :: TabState
	local drops = self._n.TabDrops
	if s.Tab == tab and s.Pending == nil then
		self:_landSelf(splat, ink, drops, TAB_REACH, self._t, nil) -- the tab it marks: it lands again at once
		return
	end
	s.Pending = tab
	s.At = self._t + self._n.TabDelay
	s.Color = ink
end

-- I1: the panel flash (+ the selected-tab splats at +0.12, see the header).
function Ink.OpenFlash(self: Ink, panel: GuiObject, opts: { Splats: { GuiObject }?, Delay: number? }?)
	if self._destroyed or panel == nil then
		return
	end
	local n = self._n
	local o = opts or {}
	self:Land(panel, self:_color("Green"), "Panel", {
		Flash = true,
		Fit = true,
		Size = n.FlashSize,
		SizeH = n.FlashSizeH,
		Hold = n.FlashHold,
		Fade = n.FlashFade,
		Behind = panel,
		Delay = if o.Delay ~= nil then o.Delay else n.FlashDelay,
		Self = false,
	})
	local splats = o.Splats
	if splats ~= nil then
		for _, splat in splats do
			self:Land(splat, self:_color("Green"), "Stamp", { Self = true, Delay = n.OpenTabDelay, Drops = n.OpenTabDrops })
		end
	end
end

-- I6 / I9: a kit splat lands behind `target`; DailySplat / TabSplat (or opts.Self) land themselves (see the header).
function Ink.Land(self: Ink, target: GuiObject, color: Color3?, preset: (string | Preset)?, opts: LandOptions?)
	if self._destroyed or target == nil then
		return
	end
	local o: LandOptions = opts or {}
	local ink = color or self:_color("Green")
	local wanted = if preset ~= nil then preset else o.Preset
	local own = if o.Self ~= nil then o.Self == true else MissionsInk.SelfNames[target.Name] == true
	local delay = math.max(o.Delay or 0, 0)
	if own then
		local reach = if MissionsInk.SelfNames[target.Name] then TAB_REACH else SELF_REACH
		local p = presetOf(wanted, "Stamp")
		if delay > 0 then
			self:_after(delay, function(at: number)
				self:_landSelf(target, ink, o.Drops or 0, reach, at, p)
			end)
		else
			self:_landSelf(target, ink, o.Drops or 0, reach, self._t, p)
		end
		return
	end
	if not self:_inkOn() then
		return
	end
	local centre, extent = restBox(target)
	if extent.X <= 0 or extent.Y <= 0 then
		return
	end
	local behindWanted: any = o.Behind
	local behind: GuiObject? = target
	if behindWanted == false then
		behind = nil -- over everything, in the overlay
	elseif typeof(behindWanted) == "Instance" and behindWanted:IsA("GuiObject") then
		behind = behindWanted
	end
	self:_lay(behind, centre, extent, ink, o, presetOf(wanted, "Splat"), self._t + delay)
	if (o.Drops or 0) > 0 then
		local reach = math.max(extent.X, extent.Y) / 2 * (o.Size or LAND_SIZE) * 0.5
		self:_spray(centre, reach, o.Drops, ink, { Delay = delay + DROP_LAG * self._ts })
	end
end

-- I7 / I8: a small plop behind `target` + droplets (see the header).
function Ink.Dot(self: Ink, target: GuiObject, color: Color3?, drops: (number | { [string]: any })?, size: number?, anchor: string?)
	if self._destroyed or target == nil or not self:_inkOn() then
		return
	end
	local count: number? = nil
	local k = size
	if type(drops) == "table" then
		count = if type(drops.Drops) == "number" then drops.Drops else nil
		k = k or (if type(drops.Size) == "number" then drops.Size else nil)
	elseif type(drops) == "number" then
		count = drops
	end
	local ink = color or self:_color("Green")
	local centre, extent = inkBox(target)
	if extent.X <= 0 or extent.Y <= 0 then
		return
	end
	local scale = k or DOT_SIZE
	local reach = math.max(extent.X, extent.Y) / 2 * DOT_REACH
	local o: LandOptions = { Size = scale, Hold = DOT_HOLD, Fade = DOT_FADE }
	if anchor == "Left" then
		-- at the bar's left end, sized from its height (the preview's splat(anchor "left")): side = size x its height
		local point, height = leftEnd(target)
		centre = point
		local side = scale * (self._knob / 0.6) * height
		o.Size = 1 / math.max(self._knob, 1e-3)
		extent = Vector2.new(side, side)
		reach = height / 2 * DOT_REACH
	end
	self:_lay(target, centre, extent, ink, o, InkSplat.Presets.Dot, self._t)
	self:_spray(centre, reach, count or 3, ink, { Size = DOT_DROP })
end

-- The 11-04 ink burst (the earlier looks, or ClickBurst on top): x0.35 -> x1 -> x1.12 fading, behind `target`.
-- anchor "Left": at the bar's left end (12 % of its height in), 1.15 x `size` x its height; else centred, `size` x
-- its longer side x the knob. Droplets from the same spot.
function Ink.Burst(self: Ink, target: GuiObject, color: Color3?, drops: number?, size: number?, anchor: string?)
	if self._destroyed or target == nil or not self:_inkOn() then
		return
	end
	local centre, extent = restBox(target)
	if extent.X <= 0 or extent.Y <= 0 then
		return
	end
	local ink = color or self:_color("Green")
	local k = size or BURST_SIZE
	local side: number
	local reach: number
	if anchor == "Left" then
		local point, height = leftEnd(target)
		centre = point
		side = k * BURST_LEFT * (self._knob / 0.6) * height
		reach = height / 2 * k
	else
		side = k * self._knob * math.max(extent.X, extent.Y)
		reach = math.max(extent.X, extent.Y) / 2 * k * BURST_REACH
	end
	local holder = self:_holder(target, centre, Vector2.new(side, side))
	if holder ~= nil then
		self:_piece(holder, {
			Color = ink,
			Preset = InkSplat.Presets.Splat,
			Burst = true,
			Start = self._t,
			Fit = false,
			Size = 1,
			Hold = 0,
			Fade = 0,
			ZIndex = 2,
		})
	end
	self:_spray(centre, reach, drops or BURST_DROPS, ink, nil)
end

-- Droplets only (the preview's spray), `n` at full size: from a GuiObject, 0.7 x its size out, or from a point in
-- absolute px with opts.Radius (px, before the knob). opts.Delay: real s.
function Ink.Spray(self: Ink, at: GuiObject | Vector2, n: number?, color: Color3?, opts: SprayOptions?)
	if self._destroyed then
		return
	end
	local o: SprayOptions = opts or {}
	local centre: Vector2
	local radius: number
	if typeof(at) == "Vector2" then
		centre, radius = at :: any, o.Radius or 0
	else
		local middle, extent = restBox(at :: GuiObject)
		if extent.X <= 0 or extent.Y <= 0 then
			return
		end
		centre, radius = middle, o.Radius or SELF_REACH * math.max(extent.X, extent.Y)
	end
	self:_spray(centre, radius, n or SPRAY_DROPS, color or self:_color("Green"), { Delay = o.Delay })
end

function Ink._closeTime(self: Ink): number
	local length = child(self._motion, "closeLength")
	if type(length) == "function" then
		local ok, value = pcall(length, 10)
		if ok and type(value) == "number" and value > 0 then
			return value
		end
	end
	return CLOSE_TIME
end

-- I10: everything dries now and is gone within `seconds` (default M9's close: MissionsMotion.closeLength(10)): kit
-- splats and droplets on the kit's Dry (sped up), button and CLAIM splats on their own dry (no slower than that),
-- landings put back at rest by then, a pending tab move done at once (no landing).
function Ink.Close(self: Ink, seconds: number?)
	if self._destroyed then
		return
	end
	local t = self._t
	local within = math.max(if seconds ~= nil then seconds else self:_closeTime(), 1e-3)
	local rate = math.max((InkSplat.dryEnd() / self._k) / within, 1)
	for _, piece in self._pieces do
		if piece.DryAt == nil or (piece.DryAt :: number) > t then
			piece.DryAt = t
		end
		piece.DryRate = math.max(piece.DryRate or 1, rate)
	end
	for _, droplet in self._drops do
		if droplet.DryAt == nil or (droplet.DryAt :: number) > t then
			droplet.DryAt = t
		end
		droplet.DryRate = math.max(droplet.DryRate or 1, rate)
	end
	for _, record in self._buttons do
		if record.Live then
			record.On = false
			if record.DryAt == nil or (record.DryAt :: number) > t then
				record.DryAt = t
				record.DryTime = math.min(record.DryTime, within)
			end
		end
	end
	for _, record in self._claims do
		if record.Live then
			if record.DryAt == nil or (record.DryAt :: number) > t then
				record.DryAt = t
				record.DryTime = math.min(record.DryTime, within)
			end
		end
	end
	for _, landing in self._landings do
		landing.StopAt = math.min(landing.StopAt or math.huge, t + within)
	end
	for splat, state in self._tabs do
		local pending = state.Pending
		if pending ~= nil then
			state.Pending = nil
			self:_moveTab(splat, state, pending)
		end
	end
	table.clear(self._timers) -- nothing new lands after a close
end

------------------------------------------------------------------------------------------------------------ stepping
function Ink._stepClaim(self: Ink, record: ClaimSplat, t: number): boolean
	local image = record.Image
	if image.Parent == nil then
		return true
	end
	local scale, turn, alpha = 1, 0, 1
	local age = t - record.Start
	local landing = record.Motion and age < self:_landEnd(InkSplat.Presets.Stamp)
	if landing then
		local at = InkSplat.land(math.max(age, 0) * self._k, InkSplat.Presets.Stamp, record.Sign)
		scale, turn = at.Scale, at.Rotation
	end
	local to = record.To
	local colorAt = record.ColorAt
	if to ~= nil and colorAt ~= nil and t >= colorAt then
		image.ImageColor3 = lerpColor(record.From, to, outQuad((t - colorAt) / math.max(record.ColorTime, 1e-3)))
	end
	local dryAt = record.DryAt
	local drying = dryAt ~= nil and t >= dryAt
	if drying then
		local v = math.clamp((t - (dryAt :: number)) / math.max(record.DryTime, 1e-3), 0, 1)
		v *= v -- Quad In
		if v >= 1 then
			return true
		end
		scale *= 1 - (1 - record.DryTo) * v
		alpha *= 1 - v
	end
	if landing or drying then
		if record.Scale == nil and record.BaseSize == nil then
			local again = makePosed(image)
			record.Scale, record.BaseSize, record.Current = again.Scale, again.BaseSize, 1
		end
		pose(record, scale, turn)
	elseif record.Current ~= 1 or record.Scale ~= nil then
		unpose(record) -- at rest: our UIScale goes, its own look stays
	end
	image.ImageTransparency = record.Shown + (1 - record.Shown) * (1 - alpha)
	record.Settled = not landing and not drying and (record.To == nil or record.ColorAt == nil)
	return false
end

-- the drawn CLAIM splat back to its look at rest (hidden, its own colour)
function Ink._restClaim(record: ClaimSplat)
	record.Live = false
	record.DryAt = nil
	record.ColorAt = nil
	record.To = nil
	record.Settled = true
	unpose(record)
	local image = record.Image
	-- hidden at rest (D22): the template hides it with Visible = false, so its own transparency comes back; a splat
	-- shown at rest (the "Rest" look) stays dried once claimed
	image.ImageTransparency = if record.BaseVisible then 1 else record.BaseTransparency
	image.ImageColor3 = record.BaseColor
	image.Visible = record.BaseVisible
end

-- Moves every live splat, droplet, landing and pending tab move `dt` seconds on the ink's own clock; returns whether
-- anything is still live (false at once when nothing is).
function Ink.Step(self: Ink, dt: number?): boolean
	if self._destroyed then
		return false
	end
	local d = dt or 0
	if d ~= d or d < 0 then
		d = 0
	end
	self._t += d
	if not self:IsBusy() then
		return false
	end
	local t = self._t

	-- timers (delayed self landings), in time order
	if #self._timers > 0 then
		table.sort(self._timers, function(a: Timer, b: Timer): boolean
			return a.At < b.At
		end)
		while #self._timers > 0 and self._timers[1].At <= t do
			local timer = table.remove(self._timers, 1) :: Timer
			timer.Run(timer.At)
		end
	end

	-- I2: a selected-tab splat jumps to its new tab and lands there
	for splat, state in self._tabs do
		local pending = state.Pending
		if pending ~= nil and t >= state.At then
			state.Pending = nil
			if splat.Parent ~= nil and pending.Parent ~= nil then
				self:_moveTab(splat, state, pending)
				self:_landSelf(splat, state.Color, self._n.TabDrops, TAB_REACH, state.At, nil)
			end
		end
	end

	for target, landing in self._landings do
		local age = t - landing.Start
		local stop = landing.StopAt
		if age >= self:_landEnd(landing.Preset) or (stop ~= nil and t >= stop) or target.Parent == nil then
			unpose(landing)
			self._landings[target] = nil
			continue
		end
		local at = InkSplat.land(math.max(age, 0) * self._k, landing.Preset, landing.Sign)
		pose(landing, at.Scale, at.Rotation) -- scale and turn only: a selected-tab splat never fades
	end

	for button, record in self._buttons do
		if not record.Live then
			continue
		end
		if record.Image.Parent == nil or button.Parent == nil then
			Ink._hideButton(record)
			continue
		end
		if record.Settled and (record.DryAt == nil or t < (record.DryAt :: number)) then
			continue -- at rest (selected, or holding until its dry)
		end
		if self:_poseButton(record, t) then
			Ink._hideButton(record)
		end
	end

	for _, record in self._claims do
		if record.Live and not (record.Settled and record.DryAt == nil) and self:_stepClaim(record, t) then
			Ink._restClaim(record)
		end
	end

	local pieces = self._pieces
	for index = #pieces, 1, -1 do
		local piece = pieces[index]
		local age = t - piece.Start
		local scale, turn, alpha = 1, 0, 0
		local done = false
		if piece.Burst then
			local at = InkSplat.burst(age * self._k)
			scale, alpha = at.Scale, at.Alpha
			done = age * self._k >= InkSplat.burstEnd()
		else
			local at = InkSplat.land(age * self._k, piece.Preset, piece.Sign)
			scale, turn, alpha = at.Scale, at.Rotation, at.Alpha
			local held = self:_landEnd(piece.Preset) + piece.Hold * self._ts
			if age > held then
				local v = math.min((age - held) / math.max(piece.Fade * self._ts, 1e-3), 1)
				done = v >= 1
				alpha *= 1 - v * v
			end
		end
		local dryAt = piece.DryAt
		if dryAt ~= nil and t >= dryAt then
			local since = (t - dryAt) * self._k * (piece.DryRate or 1)
			local dry = InkSplat.dry(since)
			scale *= dry.Scale
			alpha *= dry.Alpha
			done = done or since >= InkSplat.dryEnd()
		end
		if done or piece.Holder.Frame.Parent == nil then
			self:_removePiece(index)
			continue
		end
		local image = piece.Image
		image.Size = UDim2.fromScale(piece.Width * scale, piece.Height * scale)
		image.Rotation = piece.Turn + turn
		image.ImageTransparency = 1 - alpha
	end

	local drops = self._drops
	if #drops > 0 then
		local area = self._layer.AbsoluteSize
		local w, h = math.max(area.X, 1), math.max(area.Y, 1)
		for index = #drops, 1, -1 do
			local droplet = drops[index]
			local inst = droplet.Inst
			local dryAt = droplet.DryAt
			local dry: any = nil
			local over = false
			if dryAt ~= nil and t >= dryAt then
				local since = (t - dryAt) * self._k * (droplet.DryRate or 1)
				dry = InkSplat.dry(since)
				over = since >= InkSplat.dryEnd()
			end
			if t >= droplet.Ends or over then
				table.remove(drops, index)
				self:_recycle(inst)
				continue
			end
			local at = InkSplat.drop((t - droplet.Start) * self._k, droplet.Drop, droplet.Radius, droplet.Options, droplet.Pixel)
			if at == nil then
				inst.Visible = false
				continue
			end
			local alpha, grow = at.Alpha, 1
			if dry ~= nil then
				alpha *= dry.Alpha
				grow = dry.Scale
			end
			inst.Position = UDim2.fromScale((droplet.Centre.X + at.X) / w, (droplet.Centre.Y + at.Y) / h)
			inst.Size = UDim2.fromScale(math.max(1, at.Width * grow) / w, math.max(1, at.Height * grow) / h)
			inst.Rotation = at.Rotation
			fade(inst, 1 - alpha)
			inst.Visible = true
		end
	end
	return self:IsBusy()
end

-- Anything still moving (a splat, a droplet, a landing, a pending move or landing): the screen may stop stepping
-- when this is false. A selected CLAIM's splat at rest, or a landed CLAIM splat waiting for its dry, is not moving.
function Ink.IsBusy(self: Ink): boolean
	if #self._pieces > 0 or #self._drops > 0 or #self._timers > 0 or next(self._landings) ~= nil then
		return true
	end
	for _, state in self._tabs do
		if state.Pending ~= nil then
			return true
		end
	end
	for _, record in self._buttons do
		if record.Live and (record.DryAt ~= nil or not record.Settled) then
			return true
		end
	end
	for _, record in self._claims do
		if record.Live and (record.DryAt ~= nil or not record.Settled) then
			return true
		end
	end
	return false
end

-- drops the records of buttons that are gone (the binder rebuilds its cards): their splats went with them
function Ink._prune(self: Ink)
	for button, record in self._buttons do
		if button.Parent == nil or record.Image.Parent == nil then
			self._buttons[button] = nil
			record.Image:Destroy()
			if record.Holder ~= nil then
				(record.Holder :: Frame):Destroy()
			end
		end
	end
	for button, record in self._claims do
		if button.Parent == nil or record.Image.Parent == nil then
			self._claims[button] = nil
			if record.Scale ~= nil then
				(record.Scale :: UIScale):Destroy()
			end
		end
	end
end

-- the splat a button wears (nil until its first click / selection)
function Ink.SplatOf(self: Ink, button: GuiObject): ImageLabel?
	local record = self._buttons[button]
	return if record ~= nil then record.Image else nil
end

function Ink.Inspect(self: Ink): { [string]: any }
	local buttons, buttonsLive, claims, landings, pending = 0, 0, 0, 0, 0
	for _, record in self._buttons do
		buttons += 1
		if record.Live then
			buttonsLive += 1
		end
	end
	for _, record in self._claims do
		if record.Live then
			claims += 1
		end
	end
	for _ in self._landings do
		landings += 1
	end
	for _, state in self._tabs do
		if state.Pending ~= nil then
			pending += 1
		end
	end
	local switches: { [string]: any } = {}
	for name in DEFAULT_SWITCHES do
		switches[name] = self:_switch(name)
	end
	return {
		Clock = self._t,
		Size = self._knob,
		TimeScale = self._ts,
		Tier = self:_tierName(),
		Splats = #self._pieces,
		Holders = self._holders,
		FreeImages = #self._freeImages,
		FreeHolders = #self._freeHolders,
		Drops = #self._drops,
		Pool = #self._pool,
		Made = self._made,
		Buttons = buttons,
		ButtonsLive = buttonsLive,
		Claims = claims,
		Landings = landings,
		Pending = pending,
		Timers = #self._timers,
		Switches = switches,
		Busy = self:IsBusy(),
		Destroyed = self._destroyed,
	}
end

-- Removes every splat and droplet now: button splats hidden (kept for their next click), the CLAIM splats and landing
-- targets back as they were, a pending tab move done at once (no landing), timers dropped.
function Ink.Clear(self: Ink)
	for splat, state in self._tabs do
		local pending = state.Pending
		if pending ~= nil then
			state.Pending = nil
			if splat.Parent ~= nil and pending.Parent ~= nil then
				self:_moveTab(splat, state, pending)
			end
		end
	end
	table.clear(self._timers)
	for _, landing in self._landings do
		unpose(landing)
	end
	table.clear(self._landings)
	for _, record in self._buttons do
		Ink._hideButton(record)
	end
	for _, record in self._claims do
		if record.Live or record.Current ~= 1 or record.Scale ~= nil then
			Ink._restClaim(record)
		end
	end
	for index = #self._pieces, 1, -1 do
		self:_removePiece(index)
	end
	for _, droplet in self._drops do
		self:_recycle(droplet.Inst)
	end
	table.clear(self._drops)
end

-- Clear, then removes everything MissionsInk made (button splats, holders, pooled pictures and droplets). A destroyed
-- ink does nothing.
function Ink.Destroy(self: Ink)
	if self._destroyed then
		return
	end
	self:Clear()
	for _, record in self._buttons do
		record.Image:Destroy()
		if record.Holder ~= nil then
			(record.Holder :: Frame):Destroy()
		end
	end
	table.clear(self._buttons)
	table.clear(self._claims)
	table.clear(self._tabs)
	for _, image in self._freeImages do
		image:Destroy()
	end
	table.clear(self._freeImages)
	for _, holder in self._freeHolders do
		holder:Destroy()
	end
	table.clear(self._freeHolders)
	for _, inst in self._pool do
		inst:Destroy()
	end
	table.clear(self._pool)
	self._made = 0
	if self._ownLayer then
		self._layer:Destroy() -- the layer MissionsInk.new made itself
	end
	self._destroyed = true
end

MissionsInk.Ink = Ink

return MissionsInk
