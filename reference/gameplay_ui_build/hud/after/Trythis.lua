--!strict
--[[
	GameplayHUDNew.Trythis (2026-10-19; plan reference/gameplay_hud_trythis/PLAN.md, build record
	reference/gameplay_hud_trythis/build/lead/CHANGES.md) — the round map card and the key hints of the Figma Trythis HUD.
	GameplayHUDNew makes one and steps it on a GameplayHUDScreen template with Design = "Final" (the live HUD, where
	GameplayHUDNew.Final draws the clock, the Points splats and the top 10) or Design = "Trythis". Every pose is a function
	of time stamps (frame-stepped, no TweenService), as the rest of the HUD.
	(2026-10-29, old HUD cleanup stage 5: reference/final_gameplay_hud/build/cleanup/strip/stage5/NOTES.md) The Trythis
	top bar is gone: the Top.TimerPill clock (T1 / T2), the Top.AllyScore / EnemyScore pills and the Top.Meter tug-of-war
	with its Tick (T1 / T3, D1 A), the Top.Ally / Enemy player cards (D3-D6, T5-T9, RosterScale) and the Leading /
	LeadingR badges (T4, D7: KillFeed's LeadInset). Only the deleted Design = "Trythis" templates had them
	(build/cleanup/backup/templates). On one, GameplayHUDNew hides them at bind and this binds the round map and the key
	hints exactly as on Final: what its MapAndKeys mode bound since 2026-10-21 is now all it binds (ctx.MapAndKeys is no
	longer read).

	Parts (under the clone's Screen; build/lead/template_trythis.lua):
	  Minimap                  (P1) the circle springs in while Reveal's two covers sweep clockwise, then the Pill and the
	                           Keycap drop in; (P7) opening the big map flies the circle to the screen centre (x2.9) and
	                           fades it, closing flies it back (outBack). Only with Minimap MapStyle = "Round"
	  KeyBar.SettingsBtn / BoardBtn / GrenadeBtn / LobbyBtn   (H1) rise in from the right; (H2 / H3) a held key's label
	                           brightens and dips (HudKeycaps sinks the cap; Tab stays down while the board is open);
	                           (H4) G's light cap refills from the bottom over GrenadeLockedUntil, flashes and pops when
	                           ready, shakes red when refused; (H5) L pops on a leave, shakes red when refused (the live
	                           LobbyLeave tone); (H5b) K pops Settings; (H6) gamepad: Leaderboard / Lobby fold away, Settings /
	                           Grenade flip to their pad buttons and slide right (PadShift)

	(2026-11-07, user: "The Bottom information consisting of Settings, and Lobby ... add the other information that is shown
	within the gameplay and keep the same layout, but using the new design"; record
	reference/weapons_frame_settings/build/CHANGES.md) KeyBar attribute HintLook = "Pills" draws the hints as the Figma "Weapons
	Frame & Settings" Key Hints (1785:452): each a dark pill (<Name>Btn.Pill, its Flash inside) with the big outlined key
	letter (Keycap.Key) over its left end and the label (Label.Text) after it, in the live order Settings, Leaderboard,
	Grenade, Lobby. The pills are 120 Figma px, wider when their words need it, 16 apart, right-aligned at the old row's
	right edge, x31/26 so a pill is the old row's 31 px tall (Trythis.Pills). Key texts change per device (K / MENU, G / B)
	and with rebinding, so the row is laid out from the measured words (Trythis.pillRow): on a pad without the folded hints,
	each pill's width following the device flip. Every motion above (H1-H6) is unchanged; G's light (H4) is a white copy
	of the letter rising over a grey one. No HintLook: the 2026-10-19 caps, as before (the rollback template).
	(2026-11-09, user: "Look "GameplayShowcase" and reimport & implement ... 2. Key Hints", "Tween, Animate, and add effects"; record
	reference/gameplay_showcase/build/CHANGES.md) On a pill row: H7 hover (mouse): its rim lights up, on top of UiFx's own x1.04;
	H8 a press (click, tap, or the key itself): the pill dips and springs (x1.08 at its peak) and an ink splat lands behind its
	left end in the pill's own colour (land 0.16 s, hold 0.35 s, dry 0.25 s; Btn.Splat, the template's; the user's
	"left end, on click, the button's colour" rule).
	(2026-11-10, user: "the 'Lobby' button in the match HUD replaced by Inspect on V"; plan reference/weapon_inspect/PLAN.md
	"The pill (H1 - H5)", D2 / D15 / D16 / D17; record reference/weapon_inspect/build/hud/CHANGES.md) The row's last pill is
	KeyBar.InspectBtn (`V Inspect`) when the bar has it and its LastPill attribute does not say "Lobby" (the rollback:
	today's KeyBar.LobbyBtn row; also every template without the pill). Read once, at bind, which also sets both buttons'
	Visible: the other one stays hidden and takes no room. The Inspect pill sits in the Lobby pill's box (the same words'
	width rule), so the other three do not move. Its states: (H2) a click asks ctx.Act("Inspect"); its press (dip, spring,
	left-end splat) plays when an inspect starts (info.InspectStartedAt: the key, the pad, touch or the click), not on the
	bare key: a refused V and the pad's hold-for-emote start none; (H3) lit while one plays (info.InspectActive): rim and
	word white over LitIn, back over LitOut, the rim LitRim times as thick; (H4) a refused press (info.InspectRefusedAt)
	shakes it with the white flash and no sound; (H6) it stays on a pad, flipping to the pad's button as Settings and
	Grenade do: Trythis.PadInspect (a down arrow) in place of KeyHints' "DOWN".

	  Trythis.new(ctx) -> Trythis   (2026-10-29) never nil: a part the template lacks is left out
	  :Step(frame, info, entry)   info { MapOpen, BoardOpen, LobbyText?, LobbyTone?, InspectActive?, InspectStartedAt?,
	                              InspectRefusedAt? } (the stamps on frame.Now's clock); entry = the viewer's store entry
	  :LastPill() -> "Inspect" | "Lobby"   (2026-11-10) the row's last pill as bound (MatchHud's Lobby key reads it)
	  :Refused(key, now)          "G": a grenade press the cooldown refused
	  :Reset() / :Inspect() / :Destroy()   (2026-10-29) Inspect's CardCount / BadgeCount stay, always 0
	Pure (specs): Trythis.strokeText (Final's clock outline too), pop, bump, shake, sweep, spring; (2026-11-07) pillRow,
textWidth, Trythis.Pills
	(2026-11-18, FinalV5 D18 / D29; reference/gameplay_ui_build/hud/CHANGES.md) KeyBar attribute Hidden = true: the key hints
	stay hidden (GameplayScreen keeps the bar's own Visible: touch, the open map). The pills' words are measured in their
	labels' own font (Trythis.fontOf: Luckiest Guy on FinalV5, FredokaOne on FinalV4).
]]

local UserInputService = game:GetService("UserInputService")
local TextService = game:GetService("TextService") -- (2026-11-07) the pill hints' words

local Trythis = {}
Trythis.__index = Trythis

local RUNTIME = "HudNewRuntime" -- GameplayHUDNew.Destroy removes what carries it
local WHITE = Color3.new(1, 1, 1)
local LABEL_IDLE = Color3.fromRGB(238, 238, 238)
local CLOCK_RED = Color3.fromRGB(255, 75, 75)
local OUTLINE_HEX = "#0A0712"
-- (2026-10-29, old HUD cleanup stage 5) the top bar's colours and numbers went with it: YELLOW, CARD_GREY, the design
-- px its motion was written in (TOP_W / TOP_H, ROW_W / ROW_H, PILL_H, TIME_H, LEAD_H), EnemyHpWindow, TrailHold /
-- TrailRate, LeadInset, TopAt, LeadAt and the card rows' RosterScale / RosterRoom / RosterRate. CLOCK_RED stays: the G
-- cap's refused flash

Trythis.Cooldown = 10
Trythis.FlyScale = 2.9 -- (P7)
Trythis.MapAt = 0.3 -- (P1)
Trythis.KeysAt = 1.0 -- (H1) just after the top bar
-- (2026-11-10, weapon inspect H3) the Inspect pill while the inspect plays: its rim and word go white over LitIn s and back
-- over LitOut s; at full light the rim is LitRim times as thick (the plan's 1.2 -> 2.1 px)
Trythis.LitIn = 0.12
Trythis.LitOut = 0.2
Trythis.LitRim = 1.75
-- (2026-11-10, weapon inspect D17) the Inspect pill's key on a gamepad, as the plan shows it: a down arrow for the d-pad's
-- down. HUD-local (KeyHints is unchanged for every other screen); nil shows KeyHints' own word, "DOWN", again
Trythis.PadInspect = "\u{25BC}" :: string?
-- the caps' keyboard keys when KeyHints has none (D22: Settings shows the live K, not the frame's S)
local KEY_TEXT: { [string]: string } = { Settings = "K", Scoreboard = "TAB", SubWeapon = "G", Lobby = "L", Inspect = "V" }
-- (2026-11-07) the pill hints (KeyBar HintLook = "Pills"), in Figma px of one hint (Figma 1785:452, its key letter's box 41
-- tall): the pill (centre y, height), the key letter (centre y, FredokaOne size = Fredoka Bold 34.3), the label (centre y,
-- size = Fredoka Bold 15) starting KeyGap after the key's words; a pill is MinW wide, or its words + PadR; Gap between
-- pills; K = design px per Figma px. A hint button is its pill's box, so the KeyBar keeps the old row's box (31 px tall,
-- right edge x 1883): the key letter and label sit at their place relative to the pill (the letter rises above it)
Trythis.Pills = {
	K = 31 / 26,
	Height = 41,
	PillY = 23,
	PillH = 26,
	KeyY = 20.7,
	KeyTs = 39.6,
	LabelY = 24,
	LabelTs = 17.3,
	KeyGap = 4,
	MinW = 120,
	PadR = 16,
	Gap = 16,
}

export type FrameInfo = { Dt: number, Now: number, ServerNow: number, Device: string, Camera: Camera? }
export type StepInfo = {
	Visible: boolean?,
	MapOpen: boolean?,
	BoardOpen: boolean?,
	LobbyText: string?,
	LobbyTone: string?,
	-- (2026-11-10, weapon inspect) the local gun inspect for the Inspect pill, stamped on frame.Now's clock: one plays,
	-- when the last one started (the pill's press), when a press was last refused (its shake)
	InspectActive: boolean?,
	InspectStartedAt: number?,
	InspectRefusedAt: number?,
}
-- (2026-10-29, old HUD cleanup stage 5) Store, Lib's Ui / TimerModel / KillBarModel / Remaining and MapAndKeys are no
-- longer read (the top bar's, and the switch away from it); GameplayHUDNew still passes them
export type Context = {
	Gui: ScreenGui,
	Root: Instance,
	Store: any,
	Motion: any?,
	Lib: any, -- { Ui, TimerModel, KillBarModel, Remaining, HudKeycaps? }
	Act: (name: string) -> (),
	Button: (gui: Instance?, call: () -> ()) -> (),
	KeyText: (action: string, device: string) -> string,
	Config: (name: string) -> any,
	Refuse: (() -> ())?, -- the error sound
	PressG: ((now: number) -> boolean)?, -- (2026-11-13, audit client_ui_hud#62) the G slot's press for the G hint (SameGPress)
	Grenade: ((entry: any) -> (string?, number))?, -- the G slot's item and its cooldown's end (ServerTime; 0 none)
	-- (2026-10-21, FinalGameplayHUD; reference/final_gameplay_hud/build/CHANGES.md) bind only the round map and the key
	-- hints: a Design = "Final" template has no Top (GameplayHUDNew.Final draws the clock, Points and top 10)
	MapAndKeys: boolean?,
}

------------------------------------------------------------------------------------------------
-- Pure
------------------------------------------------------------------------------------------------

local function clamp(x: number, a: number, b: number): number
	return math.max(a, math.min(b, x))
end
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end
local function u01(t: number, d: number): number
	return clamp(t / d, 0, 1)
end
local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end
local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end
local function outBack(u: number, s: number?): number
	local k = s or 1.70158
	local v = u - 1
	return 1 + (k + 1) * v * v * v + k * v * v
end

-- a pop: from -> peak -> 1 over dur (0 before it starts)
function Trythis.pop(t: number, dur: number?, from: number?, peak: number?): number
	local d, f, p = dur or 0.3, from or 0, peak or 1.15
	if t <= 0 then
		return f
	end
	local u = t / d
	if u >= 1 then
		return 1
	end
	if u < 0.55 then
		return lerp(f, p, outQuart(u / 0.55))
	end
	return lerp(p, 1, outCubic((u - 0.55) / 0.45))
end
-- a quick swell and settle (1 outside the window)
function Trythis.bump(t: number, dur: number?, peak: number?): number
	local d, p = dur or 0.28, peak or 1.15
	if t <= 0 or t >= d then
		return 1
	end
	local u = t / d
	return if u < 0.3 then lerp(1, p, outQuart(u / 0.3)) else lerp(p, 1, outCubic((u - 0.3) / 0.7))
end
function Trythis.shake(t: number, dur: number, amp: number, hz: number?): number
	if t <= 0 or t >= dur then
		return 0
	end
	return amp * (1 - t / dur) * math.sin(2 * math.pi * (hz or 32) * t)
end
local function fade(t: number, d: number): number
	return if t <= 0 then 0 elseif t >= d then 1 else t / d
end

-- (2026-10-29, old HUD cleanup stage 5) land / dry (the Leading! badges' InkSplat), share / leadSide / fillSpan (the
-- meter and the badges), clockSplit (the clock's digit roll) and rosterScale (the card rows) went with the top bar

-- RichText: `shown` drawn with an outline, `hidden` laid out but invisible (no outline either); hidden first when
-- `hiddenFirst`
function Trythis.strokeText(shown: string, hidden: string?, hiddenFirst: boolean?, thickness: number, transparency: number): string
	local function esc(s: string): string
		return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
	end
	local body = string.format('<stroke color="%s" thickness="%.2f" transparency="%.2f">%s</stroke>', OUTLINE_HEX, math.max(thickness, 0), clamp(transparency, 0, 1), esc(shown))
	if hidden == nil or hidden == "" then
		return body
	end
	local ghost = '<font transparency="1">' .. esc(hidden) .. "</font>"
	return if hiddenFirst then ghost .. body else body .. ghost
end
-- (P1) the clockwise reveal over `phi` degrees (clockwise from 12 o'clock): (cover A shown, A's gradient rotation, cover
-- B's gradient rotation). A covers [phi, phi + 180] (the right half turned by phi); B, clipped to the left half, covers
-- the left half, then (past 180) [phi, 360] of it
function Trythis.sweep(phi: number): (boolean, number, number)
	local p = clamp(phi, 0, 360)
	if p <= 180 then
		return true, 180 + p, 0
	end
	return false, 0, p - 180
end
-- one step of a damped spring (x, v toward target; k stiffness, c damping)
function Trythis.spring(x: number, v: number, target: number, k: number, c: number, dt: number): (number, number)
	local steps = math.max(1, math.ceil(dt / (1 / 120)))
	local h = dt / steps
	for _ = 1, steps do
		local a = k * (target - x) - c * v
		v += a * h
		x += v * h
	end
	return x, v
end

-- (2026-11-07) a word's width in FredokaOne at `size` (px; 0 for no word). (2026-11-18, FinalV5) in `font` when given: the
-- measured label's own (Trythis.fontOf)
function Trythis.textWidth(text: string, size: number, font: Enum.Font?): number
	if text == "" then
		return 0
	end
	local ok, bounds = pcall(function()
		return TextService:GetTextSize(text, math.ceil(size), font or Enum.Font.FredokaOne, Vector2.new(4096, 4096))
	end)
	return if ok then bounds.X else #text * size * 0.6
end
-- (2026-11-18, FinalV5) a text's font for measuring: its label's Enum.Font (a TextLabel, or a frame's Text child) when it
-- has one (Luckiest Guy on FinalV5), else FredokaOne (the 11-07 pills')
function Trythis.fontOf(node: Instance?): Enum.Font
	local label = if node ~= nil and node:IsA("TextLabel") then node elseif node ~= nil then node:FindFirstChild("Text") else nil
	if label ~= nil and label:IsA("TextLabel") and label.Font ~= Enum.Font.Unknown then
		return label.Font
	end
	return Enum.Font.FredokaOne
end
export type PillBox = { Centre: number, W: number, KeyW: number, LabelX: number, LabelW: number }
-- (2026-11-07) the pill row: each hint's measured key and label words (Figma px) -> its box in the bar (design px: Centre
-- from the bar's left, W, the key box KeyW, the label's start LabelX and width LabelW, these from the hint's left),
-- right-aligned at barW, Gap apart; a row with On = false takes no room (it folds where it stands)
function Trythis.pillRow(rows: { { Key: number, Label: number, On: boolean } }, barW: number): { PillBox }
	local P = Trythis.Pills
	local out: { PillBox } = {}
	local right = barW
	for index = #rows, 1, -1 do
		local row = rows[index]
		local labelX = row.Key + P.KeyGap
		local w = math.max(P.MinW, labelX + row.Label + 2 + P.PadR) * P.K
		out[index] = { Centre = right - w / 2, W = w, KeyW = (row.Key + 6) * P.K, LabelX = labelX * P.K, LabelW = (row.Label + 2) * P.K }
		if row.On then
			right -= w + P.Gap * P.K
		end
	end
	return out
end
local function lerpBox(a: PillBox, b: PillBox, u: number): PillBox
	return {
		Centre = lerp(a.Centre, b.Centre, u),
		W = lerp(a.W, b.W, u),
		KeyW = lerp(a.KeyW, b.KeyW, u),
		LabelX = lerp(a.LabelX, b.LabelX, u),
		LabelW = lerp(a.LabelW, b.LabelW, u),
	}
end

------------------------------------------------------------------------------------------------
-- Instances
------------------------------------------------------------------------------------------------

local function mark(instance: Instance): Instance
	instance:SetAttribute(RUNTIME, true)
	instance.Archivable = false
	return instance
end
local function scaleOf(part: Instance?, name: string?): UIScale?
	if part == nil then
		return nil
	end
	local key = name or "TrythisPose"
	local existing = part:FindFirstChild(key)
	if existing ~= nil and existing:IsA("UIScale") then
		return existing
	end
	local s = Instance.new("UIScale")
	s.Name = key
	mark(s)
	s.Parent = part
	return s
end
local function setScale(s: UIScale?, value: number)
	if s ~= nil and math.abs(s.Scale - value) > 1e-4 then
		s.Scale = math.max(value, 0.001)
	end
end
local function setVisible(g: GuiObject?, on: boolean)
	if g ~= nil and g.Visible ~= on then
		g.Visible = on
	end
end
local function setPos(g: GuiObject?, p: UDim2)
	if g ~= nil and g.Position ~= p then
		g.Position = p
	end
end
local function setBg(g: GuiObject?, t: number)
	if g ~= nil and math.abs(g.BackgroundTransparency - t) > 1e-3 then
		g.BackgroundTransparency = t
	end
end
local function child(node: Instance?, path: string): Instance?
	local at = node
	for name in string.gmatch(path, "[^%.]+") do
		if at == nil then
			return nil
		end
		at = at:FindFirstChild(name)
	end
	return at
end
local function gui(node: Instance?, path: string): GuiObject?
	local found = child(node, path)
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end
-- the TextLabels of a designer text (a Frame { Shadow, Text } or a TextLabel)
local function labels(node: Instance?): { TextLabel }
	local out: { TextLabel } = {}
	if node == nil then
		return out
	end
	if node:IsA("TextLabel") then
		table.insert(out, node)
		return out
	end
	for _, c in node:GetChildren() do
		if c:IsA("TextLabel") then
			table.insert(out, c)
		end
	end
	return out
end
local function setText(node: Instance?, text: string)
	for _, l in labels(node) do
		if l.Text ~= text then
			l.Text = text
		end
	end
end
local function mainLabel(node: Instance?): TextLabel?
	if node ~= nil and node:IsA("TextLabel") then
		return node
	end
	local t = if node ~= nil then node:FindFirstChild("Text") else nil
	return if t ~= nil and t:IsA("TextLabel") then t else nil
end
-- (2026-10-29, old HUD cleanup stage 5) setRot, setColor, inkParts, paint and lighten went with the top bar (its clock
-- icon, player cards, badges and meter fills)

-- A part's authored transparencies, so it can fade as a whole (alpha 0..1) without losing them. Names in `skip` (and
-- their subtrees) keep what other code writes.
type Fader = { Items: { { Inst: Instance, Prop: string, Base: number } }, Alpha: number }
local SKIP_FADE = { Flash = true, Hit = true, Shine = true, Reveal = true, Burst = true, Glyph = true, Avatar = true, X = true, Splat = true }
local function fader(root: Instance?): Fader
	local items = {}
	local function add(inst: Instance, prop: string, base: number)
		table.insert(items, { Inst = inst, Prop = prop, Base = base })
	end
	local function walk(node: Instance)
		if SKIP_FADE[node.Name] then
			return
		end
		if node:IsA("GuiObject") and node.BackgroundTransparency < 1 then
			add(node, "BackgroundTransparency", node.BackgroundTransparency)
		end
		if node:IsA("ImageLabel") or node:IsA("ImageButton") then
			if (node :: ImageLabel).Image ~= "" then
				add(node, "ImageTransparency", (node :: ImageLabel).ImageTransparency)
			end
		elseif node:IsA("TextLabel") then
			add(node, "TextTransparency", node.TextTransparency)
		elseif node:IsA("UIStroke") then
			add(node, "Transparency", node.Transparency)
		elseif node:IsA("CanvasGroup") then
			add(node, "GroupTransparency", node.GroupTransparency)
			return -- (the live minimap mounts inside: its thousands of paint frames fade with the group)
		elseif node.ClassName == "UIShadow" then
			local ok, value = pcall(function()
				return (node :: any).Transparency
			end)
			if ok and type(value) == "number" then
				add(node, "Transparency", value)
			end
		end
		for _, c in node:GetChildren() do
			walk(c)
		end
	end
	if root ~= nil then
		walk(root)
	end
	return { Items = items, Alpha = 1 }
end
local function fadeTo(f: Fader, alpha: number)
	local a = clamp(alpha, 0, 1)
	if math.abs(a - f.Alpha) < 1e-3 then
		return
	end
	f.Alpha = a
	for _, item in f.Items do
		local value = 1 - (1 - item.Base) * a
		pcall(function()
			(item.Inst :: any)[item.Prop] = value
		end)
	end
end

------------------------------------------------------------------------------------------------
-- Records
------------------------------------------------------------------------------------------------

-- (2026-10-29, old HUD cleanup stage 5) the Card (a top-bar player card) and Badge (Leading!) records went with the
-- top bar

type Hint = {
	Name: string,
	Action: string,
	Button: GuiButton,
	Home: UDim2,
	Pose: UIScale?,
	Label: Instance?,
	LabelPose: UIScale?,
	Cap: GuiObject?,
	CapPose: UIScale?,
	CapSize: UDim2?,
	Key: Instance?,
	KeyDark: Instance?,
	Flash: GuiObject?,
	LightClip: GuiObject?,
	Light: GuiObject?,
	Fold: boolean,
	PadShift: number,
	Shift: number,
	ShiftV: number,
	Order: number,
	Fade: Fader,
	DownAt: number,
	OkAt: number,
	RefusedAt: number,
	Text: string,
	PadText: string,
	KbText: string,
	-- (2026-11-07) the pill look: the pill, the words the row was laid out for, the keyboard / pad boxes
	Pill: GuiObject?,
	LayKb: string?,
	LayPad: string?,
	KbBox: PillBox?,
	PadBox: PillBox?,
	Shown: PillBox?,
	-- (2026-11-09, H7 / H8) hover and press
	Hover: boolean,
	HoverK: number,
	PressAt: number,
	Splat: ImageLabel?,
	SplatPose: UIScale?,
	SplatRest: UDim2?,
	Rim: UIStroke?,
	RimRest: Color3?,
	-- (2026-11-10, weapon inspect H3) the lit rim: the thickness it rests at while lit, and the one last drawn
	RimThick: number?,
	RimDrawn: number?,
}

type Fields = {
	_ctx: Context,
	_root: Instance,
	_lib: any,
	_now: number,
	_map: GuiObject?,
	_mapRound: boolean,
	_mapHome: UDim2?,
	_mapPose: UIScale?,
	_mapParts: { GuiObject },
	_mapPartPoses: { UIScale },
	_mapPill: GuiObject?,
	_mapPillHome: UDim2?,
	_mapCap: GuiObject?,
	_mapCapPose: UIScale?,
	_mapClip: CanvasGroup?,
	_mapFade: Fader,
	_reveal: GuiObject?,
	_sweepA: GuiObject?,
	_sweepB: GuiObject?,
	_mapOpen: boolean,
	_openAt: number,
	_closeAt: number,
	_hints: { Hint },
	_device: string,
	_devAt: number,
	_padLook: boolean,
	_cooling: boolean,
	_coolFrom: number,
	_readyAt: number,
	_lobbyTone: string,
	_lastPill: string, -- (2026-11-10, weapon inspect) "Inspect" | "Lobby": the row's last pill
	_lit: number, -- 0..1: the Inspect pill's light (H3)
	_settingsDown: boolean,
	_pills: boolean, -- (2026-11-07) KeyBar HintLook = "Pills"
	_keysHidden: boolean, -- (2026-11-18, FinalV5 D18) KeyBar Hidden = true: the key hints stay hidden
	_barW: number, -- the KeyBar's design size (px)
	_barH: number,
	_inspect: { [string]: any },
}

export type Trythis = typeof(setmetatable({} :: Fields, Trythis))

------------------------------------------------------------------------------------------------
-- Binding
------------------------------------------------------------------------------------------------

-- (2026-10-29, old HUD cleanup stage 5) bindCard, bindBadge and placeBadge went with the top bar's cards and badges.
-- Every template now gets the round map and the key hints only (Final's MapAndKeys mode since 2026-10-21;
-- ctx.MapAndKeys is no longer read); GameplayHUDNew hides the top bar and the Leading! badges on a Design = "Trythis"
-- template. Never nil: a part the template lacks is left out
function Trythis.new(ctx: Context): Trythis
	local root = ctx.Root
	local self = setmetatable({
		_ctx = ctx,
		_root = root,
		_lib = ctx.Lib,
		_now = 0,
		_map = gui(root, "Minimap"),
		_mapRound = false,
		_mapHome = nil,
		_mapPose = nil,
		_mapParts = {},
		_mapPartPoses = {},
		_mapPill = nil,
		_mapPillHome = nil,
		_mapCap = nil,
		_mapCapPose = nil,
		_mapClip = nil,
		_mapFade = { Items = {}, Alpha = 1 },
		_reveal = nil,
		_sweepA = nil,
		_sweepB = nil,
		_mapOpen = false,
		_openAt = -math.huge,
		_closeAt = -math.huge,
		_hints = {},
		_device = "KeyboardMouse",
		_devAt = -math.huge,
		_padLook = false,
		_cooling = false,
		_coolFrom = -math.huge,
		_readyAt = -math.huge,
		_lobbyTone = "Idle",
		_lastPill = "Lobby",
		_lit = 0,
		_settingsDown = false,
		_pills = false,
		_keysHidden = false,
		_barW = 600,
		_barH = 31,
		_inspect = {},
	} :: Fields, Trythis)
	-- (2026-11-07) the pill hints
	local keyBar = gui(root, "KeyBar")
	self._keysHidden = keyBar ~= nil and keyBar:GetAttribute("Hidden") == true -- (2026-11-18, FinalV5 D18)
	if keyBar ~= nil and keyBar:GetAttribute("HintLook") == "Pills" then
		self._pills = true
		self._barW = tonumber(keyBar:GetAttribute("DesignW")) or 600
		self._barH = tonumber(keyBar:GetAttribute("DesignH")) or 31
	end

	-- the round map card
	local map = self._map
	if map ~= nil and map:GetAttribute("MapStyle") == "Round" then
		self._mapRound = true
		self._mapHome = map.Position
		self._mapPose = scaleOf(map)
		for _, name in { "Outline", "MapScreen" } do
			local part = gui(map, name)
			if part ~= nil then
				table.insert(self._mapParts, part)
				table.insert(self._mapPartPoses, scaleOf(part, "TrythisPop") :: UIScale)
			end
		end
		self._mapPill = gui(map, "Pill")
		self._mapPillHome = if self._mapPill ~= nil then (self._mapPill :: GuiObject).Position else nil
		self._mapCap = gui(map, "Keycap")
		self._mapCapPose = scaleOf(self._mapCap, "TrythisPop")
		local clip = child(map, "MapScreen.MapClip")
		self._mapClip = if clip ~= nil and clip:IsA("CanvasGroup") then clip else nil
		self._reveal = gui(map, "MapScreen.Reveal")
		self._sweepA = gui(map, "MapScreen.Reveal.SweepA")
		self._sweepB = gui(map, "MapScreen.Reveal.LeftHalf.SweepB") -- clipped to the circle's left half
		setVisible(self._reveal, false)
		self._mapFade = fader(map)
	end
	-- the key hints. (2026-11-10, weapon inspect D2) the last pill: Inspect when the bar has the pill and its LastPill
	-- switch does not say "Lobby" (the rollback: today's row). Read once, here; both buttons' Visible follow it from the
	-- bind on (the template shows only the one it was saved with), so the other one stays hidden and takes no room
	local inspectBtn = child(root, "KeyBar.InspectBtn")
	if keyBar ~= nil and keyBar:GetAttribute("LastPill") ~= "Lobby" and inspectBtn ~= nil and inspectBtn:IsA("GuiButton") then
		self._lastPill = "Inspect"
	end
	setVisible(gui(root, "KeyBar.InspectBtn"), self._lastPill == "Inspect")
	setVisible(gui(root, "KeyBar.LobbyBtn"), self._lastPill == "Lobby")
	local hints = {
		{ "SettingsBtn", "Settings", 3 },
		{ "BoardBtn", "Scoreboard", 2 },
		{ "GrenadeBtn", "SubWeapon", 1 },
		if self._lastPill == "Inspect" then { "InspectBtn", "Inspect", 0 } else { "LobbyBtn", "Lobby", 0 },
	}
	for _, row in hints do
		local name, action, order = row[1] :: string, row[2] :: string, row[3] :: number
		local button = child(root, "KeyBar." .. name)
		if button == nil or not button:IsA("GuiButton") then
			continue
		end
		local cap = gui(button, "Keycap")
		local label = child(button, "Label")
		local hint: Hint = {
			Name = name,
			Action = action,
			Button = button,
			Home = button.Position,
			Pose = scaleOf(button),
			Label = label,
			LabelPose = scaleOf(label, "TrythisPop"),
			Cap = cap,
			CapPose = scaleOf(cap, "TrythisPop"),
			CapSize = if cap ~= nil then cap.Size else nil,
			Key = child(cap, "Key"),
			KeyDark = child(cap, "LightClip.Light.KeyDark"),
			Flash = gui(cap, "Flash") or gui(button, "Pill.Flash"), -- (2026-11-07) the pill look's flash fills its pill
			LightClip = gui(cap, "LightClip"),
			Light = gui(cap, "LightClip.Light"),
			Fold = button:GetAttribute("Fold") == true,
			PadShift = tonumber(button:GetAttribute("PadShift")) or 0,
			Shift = 0,
			ShiftV = 0,
			Order = order,
			Fade = fader(button),
			DownAt = -math.huge,
			OkAt = -math.huge,
			RefusedAt = -math.huge,
			Text = "",
			PadText = "",
			KbText = "",
			Pill = gui(button, "Pill"),
			LayKb = nil,
			LayPad = nil,
			KbBox = nil,
			PadBox = nil,
			Shown = nil,
			Hover = false,
			HoverK = 0,
			PressAt = -math.huge,
			Splat = nil,
			SplatPose = nil,
			SplatRest = nil,
			Rim = nil,
			RimRest = nil,
			RimThick = nil,
			RimDrawn = nil,
		}
		-- (2026-11-09, H7 / H8) the pill's rim, its press splat and the mouse over it (the connections die with the button)
		if self._pills then
			local rim = if hint.Pill ~= nil then (hint.Pill :: GuiObject):FindFirstChildOfClass("UIStroke") else nil
			hint.Rim = rim
			hint.RimRest = if rim ~= nil then rim.Color else nil
			local splat = button:FindFirstChild("Splat")
			if splat ~= nil and splat:IsA("ImageLabel") then
				hint.Splat = splat
				hint.SplatPose = scaleOf(splat, "TrythisPop")
				hint.SplatRest = splat.Size
				splat.Visible = false
			end
			button.MouseEnter:Connect(function()
				hint.Hover = true
			end)
			button.MouseLeave:Connect(function()
				hint.Hover = false
			end)
		end
		if action == "Inspect" and hint.Flash ~= nil then
			(hint.Flash :: GuiObject).BackgroundColor3 = WHITE -- (2026-11-10, weapon inspect H4) its refusal flashes white
		end
		setBg(hint.Flash, 1)
		table.insert(self._hints, hint)
		ctx.Button(button, function()
			self:_press(hint)
		end)
	end
	if self._pills then
		local ok, err = pcall(function()
			self:_layoutPills()
		end)
		if not ok then
			warn("[GameplayHUDNew.Trythis] pill layout: " .. tostring(err))
		end
	end
	return self
end

-- (2026-11-10, weapon inspect D17) A hint's pad button words ("" for the hints that fold on a pad). The Inspect pill shows
-- Trythis.PadInspect in place of KeyHints' word for the d-pad's down, while KeyHints has one
local function padWord(self: Trythis, hint: Hint): string
	if hint.Action == "Lobby" or hint.Action == "Scoreboard" then
		return ""
	end
	local word = self._ctx.KeyText(hint.Action, "Gamepad")
	local arrow = Trythis.PadInspect
	if hint.Action == "Inspect" and word ~= "" and type(arrow) == "string" and arrow ~= "" then
		return arrow
	end
	return word
end

-- (2026-11-07) the pill hints' words now: the keyboard key (its fallback when unbound) and the pad button ("" for the
-- hints that fold on a pad)
local function hintWords(self: Trythis, hint: Hint): (string, string)
	local kb = self._ctx.KeyText(hint.Action, "KeyboardMouse")
	if kb == "" then
		kb = KEY_TEXT[hint.Action] or ""
	end
	local pad = padWord(self, hint) -- (2026-11-10) the Inspect pill's pad arrow too
	return kb, pad
end

-- (2026-11-07) lays the pill row out for the words the keys show now (at bind, and whenever a key's words change: a
-- rebinding): each hint's keyboard and pad boxes, its Home at the keyboard spot and PadShift to the pad spot
function Trythis._layoutPills(self: Trythis)
	local P = Trythis.Pills
	local kbRows, padRows = {}, {}
	for index, hint in self._hints do
		local kb, pad = hintWords(self, hint)
		hint.LayKb, hint.LayPad = kb, pad
		local text = mainLabel(hint.Label)
		local labelW = Trythis.textWidth(if text ~= nil then text.Text else "", P.LabelTs, Trythis.fontOf(text))
		local keyFont = Trythis.fontOf(hint.Key) -- (2026-11-18, FinalV5) the words in their labels' own font
		kbRows[index] = { Key = Trythis.textWidth(kb, P.KeyTs, keyFont), Label = labelW, On = true }
		padRows[index] = { Key = Trythis.textWidth(if pad ~= "" then pad else kb, P.KeyTs, keyFont), Label = labelW, On = not hint.Fold }
	end
	local kb, pad = Trythis.pillRow(kbRows, self._barW), Trythis.pillRow(padRows, self._barW)
	for index, hint in self._hints do
		hint.KbBox, hint.PadBox = kb[index], pad[index]
		hint.Home = UDim2.fromScale(kb[index].Centre / self._barW, hint.Home.Y.Scale)
		hint.PadShift = if hint.Fold then 0 else pad[index].Centre - kb[index].Centre
	end
end

-- (2026-11-07) a pill hint drawn at `box` (its width, key box and label; the X centre comes from Home + Shift)
local function posePill(self: Trythis, hint: Hint, box: PillBox)
	local P = Trythis.Pills
	local shown = hint.Shown
	if shown ~= nil and math.abs(shown.W - box.W) < 1e-3 and math.abs(shown.KeyW - box.KeyW) < 1e-3 and math.abs(shown.LabelX - box.LabelX) < 1e-3 and math.abs(shown.LabelW - box.LabelW) < 1e-3 then
		return
	end
	hint.Shown = box
	local w = math.max(box.W, 1)
	local size = UDim2.fromScale(w / self._barW, 1)
	if hint.Button.Size ~= size then
		hint.Button.Size = size
	end
	-- the button is the pill's box: the letter and the label in pill heights from its centre line
	local cap = hint.Cap
	if cap ~= nil then
		local cs = UDim2.fromScale(box.KeyW / w, P.KeyTs / P.PillH)
		hint.CapSize = cs
		-- the cap's Y offset is HudKeycaps' (it sinks while its key is held)
		local p = cap.Position
		local want = UDim2.new(box.KeyW / 2 / w, 0, 0.5 + (P.KeyY - P.PillY) / P.PillH, p.Y.Offset)
		if p ~= want then
			cap.Position = want
		end
	end
	local label = hint.Label
	if label ~= nil and label:IsA("GuiObject") then
		local ls = UDim2.fromScale(box.LabelW / w, P.LabelTs / P.PillH)
		if label.Size ~= ls then
			label.Size = ls
		end
		setPos(label, UDim2.fromScale((box.LabelX + box.LabelW / 2) / w, 0.5 + (P.LabelY - P.PillY) / P.PillH))
	end
end

------------------------------------------------------------------------------------------------
-- Steps
------------------------------------------------------------------------------------------------

local function since(self: Trythis, key: string, now: number): number
	local motion = self._ctx.Motion
	if motion == nil or type(motion.Since) ~= "function" then
		return math.huge
	end
	local ok, value = pcall(motion.Since, motion, key, now)
	return if ok and type(value) == "number" then value else math.huge
end

-- (2026-10-29, old HUD cleanup stage 5) the top bar's steps went with it: sides, clockLabels / stepClock (T1 / T2),
-- teamScore / fillGradient / stepScores (the score pills, the meter and its tick: T1 / T3), cardInk / stepCards (the
-- player cards: T5-T9) and stepLead (Leading!: T4, KillFeed's LeadInset)

local function stepMap(self: Trythis, frame: FrameInfo, now: number, it: number, mapOpen: boolean)
	local map = self._map
	if map == nil or not self._mapRound then
		return
	end
	local touch = frame.Device == "Touch"
	if mapOpen ~= self._mapOpen then
		self._mapOpen = mapOpen
		if mapOpen then
			self._openAt = now
			setScale(self._mapCapPose, 1)
		else
			self._closeAt = now
		end
	end
	if touch then
		-- MobileController places and measures the card on touch: it holds still (no intro, no fly)
		for _, s in self._mapPartPoses do
			setScale(s, 1)
		end
		setScale(self._mapPose, 1)
		setScale(self._mapCapPose, 1)
		setVisible(self._reveal, false)
		setVisible(self._mapPill, true)
		setVisible(self._mapCap, true)
		fadeTo(self._mapFade, 1)
		self._inspect.Map = { Open = mapOpen, Touch = true }
		return
	end
	-- (P1) the circle springs in while the reveal sweeps clockwise; the pill and the key drop in
	local mi = it - Trythis.MapAt
	local circle = Trythis.pop(mi, 0.4, 0.7, 1.06)
	for _, s in self._mapPartPoses do
		setScale(s, if mi <= 0 then 0.001 else circle)
	end
	local reveal = self._reveal
	if reveal ~= nil then
		local on = mi > 0 and mi < 0.5
		setVisible(reveal, on)
		if on then
			local showA, rotA, rotB = Trythis.sweep(360 * outCubic(u01(mi, 0.5)))
			setVisible(self._sweepA, showA)
			for _, pair in { { self._sweepA, rotA }, { self._sweepB, rotB } } :: { any } do
				local cover = pair[1] :: GuiObject?
				local g = if cover ~= nil then cover:FindFirstChildOfClass("UIGradient") else nil
				if g ~= nil and math.abs(g.Rotation - pair[2]) > 1e-3 then
					g.Rotation = pair[2]
				end
			end
		end
	end
	local pillHome = self._mapPillHome
	if self._mapPill ~= nil and pillHome ~= nil then
		local pt = mi - 0.3
		local d = if pt <= 0 then -26 elseif pt < 0.35 then lerp(-26, 0, outBack(pt / 0.35, 1.4)) else 0
		setVisible(self._mapPill, pt > 0)
		setPos(self._mapPill, UDim2.new(pillHome.X.Scale, 0, pillHome.Y.Scale + d / 248.7, 0))
	end
	if self._mapCap ~= nil then
		-- the cap's Position is HudKeycaps' (it sinks while M is held): it drops in by its scale instead
		local ct = mi - 0.25
		setVisible(self._mapCap, ct > 0)
		local press = now - self._openAt
		local pressScale = if press > 0 and press < 0.28 then (if press < 0.06 then lerp(1, 0.93, press / 0.06) elseif press < 0.16 then lerp(0.93, 1.06, (press - 0.06) / 0.1) else lerp(1.06, 1, (press - 0.16) / 0.12)) else 1
		setScale(self._mapCapPose, Trythis.pop(ct, 0.35, 0.4, 1.12) * pressScale)
	end
	-- (P7) the big map: the circle flies to the screen centre and fades; closing flies it back
	local home = self._mapHome :: UDim2
	local fly, alpha, show = 0, 1, not mapOpen
	local ot, ct = now - self._openAt, now - self._closeAt
	if mapOpen and ot >= 0 and ot < 0.28 then
		fly = outCubic(ot / 0.28)
		alpha = 1 - fly
		show = true
	elseif not mapOpen and ct >= 0 and ct < 0.4 and self._openAt > -math.huge then
		fly = 1 - outBack(ct / 0.4, 1.3)
		alpha = clamp(ct / 0.18, 0, 1)
	end
	setVisible(map, show and (mi > 0 or mi == math.huge))
	setScale(self._mapPose, lerp(1, Trythis.FlyScale, clamp(fly, -0.2, 1)))
	setPos(map, UDim2.new(lerp(home.X.Scale, 0.5, fly), home.X.Offset, lerp(home.Y.Scale, 0.5, fly), home.Y.Offset))
	fadeTo(self._mapFade, alpha)
	self._inspect.Map = { Open = mapOpen, Fly = math.floor(fly * 100 + 0.5) / 100, Intro = if mi < math.huge then math.floor(mi * 100) / 100 else nil }
end

-- (2026-11-12, audit client_ui_hud#1) held() runs per key hint per frame: its fallback keys and the key test are made
-- once here, not a new table and closure on every call
local HELD_FALLBACK: { [string]: Enum.KeyCode } = { Settings = Enum.KeyCode.K, Scoreboard = Enum.KeyCode.Tab, SubWeapon = Enum.KeyCode.G, Lobby = Enum.KeyCode.L, Inspect = Enum.KeyCode.V }
local NO_KEYS: { any } = {}
local function keyDown(key: any): boolean
	if key.Value >= 1000 then
		return UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, key)
	end
	return UserInputService:IsKeyDown(key)
end
-- keys and pad buttons held for `action` (HudKeycaps' list when it is there)
local function held(self: Trythis, action: string): boolean
	local hk = self._lib.HudKeycaps
	local list: { any } = NO_KEYS -- (2026-11-12) only read, never changed
	if hk ~= nil and type(hk.keysFor) == "function" then
		local ok, keys = pcall(hk.keysFor, action)
		if ok and type(keys) == "table" then
			list = keys
		end
	end
	if #list == 0 then
		local fallback = HELD_FALLBACK
		if fallback[action] ~= nil then
			list = { fallback[action] }
		end
	end
	if UserInputService:GetFocusedTextBox() ~= nil then
		return false
	end
	for _, key in list do
		local ok, down = pcall(keyDown, key)
		if ok and down then
			return true
		end
	end
	return false
end

-- (2026-11-10, weapon inspect H3) The lit rim's thickness: LitRim times the thickness it rests at, at full light. UiScale
-- sets that rest per screen size, so a thickness someone else wrote while the pill is lit becomes the new rest; when the
-- light is out the rim goes back to it.
local function litRim(hint: Hint, lit: number)
	local rim = hint.Rim
	if rim == nil then
		return
	end
	if lit > 0.001 then
		local drawn = hint.RimDrawn
		if hint.RimThick == nil or drawn == nil or math.abs(rim.Thickness - drawn) > 1e-3 then
			hint.RimThick = rim.Thickness
		end
		local want = (hint.RimThick :: number) * lerp(1, Trythis.LitRim, lit)
		if math.abs(rim.Thickness - want) > 1e-4 then
			rim.Thickness = want
		end
		hint.RimDrawn = rim.Thickness
	elseif hint.RimThick ~= nil then
		local drawn = hint.RimDrawn
		if drawn ~= nil and math.abs(rim.Thickness - drawn) <= 1e-3 then
			rim.Thickness = hint.RimThick :: number
		end
		hint.RimThick, hint.RimDrawn = nil, nil
	end
end

local function stepKeys(self: Trythis, frame: FrameInfo, now: number, info: StepInfo, entry: any)
	local device = frame.Device
	local pad = device == "Gamepad"
	if pad ~= self._padLook then
		self._padLook = pad
		self._devAt = now
	end
	self._device = device
	local devU = u01(now - self._devAt, 0.22)
	local fold = if pad then outCubic(devU) elseif self._devAt > -math.huge then 1 - outCubic(devU) else 0
	-- (H4) the grenade's cooldown (GrenadeLockedUntil, ServerTime); the RPG has none
	local cfg = self._ctx.Config("SubWeaponConfig")
	local total = if type(cfg) == "table" and type(cfg.GrenadeCooldown) == "number" and cfg.GrenadeCooldown > 0 then cfg.GrenadeCooldown else Trythis.Cooldown
	local lockedUntil = if entry ~= nil then (tonumber(entry.GrenadeLockedUntil) or 0) else 0
	local grenadeOf = self._ctx.Grenade
	if grenadeOf ~= nil then
		local ok, _, untilAt = pcall(grenadeOf, entry)
		if ok and type(untilAt) == "number" then
			lockedUntil = untilAt
		end
	end
	local remaining = lockedUntil - frame.ServerNow
	local cooling = remaining > 0
	if cooling ~= self._cooling then
		if not cooling and self._cooling then
			self._readyAt = now
		end
		self._cooling = cooling
	end
	local progress = if cooling then clamp(1 - remaining / total, 0, 1) else 1
	-- (H5) the Lobby row's answer: a leave pops the label, a refusal shakes the cap red
	local tone = if type(info.LobbyTone) == "string" then info.LobbyTone :: string else "Idle"
	if tone ~= self._lobbyTone then
		for _, hint in self._hints do
			if hint.Name == "LobbyBtn" then
				if tone == "Refused" then
					hint.RefusedAt = now
					if self._ctx.Refuse ~= nil then
						pcall(self._ctx.Refuse :: () -> ())
					end
				elseif tone == "Busy" then
					hint.OkAt = now
				end
			end
		end
		self._lobbyTone = tone
	end
	-- (2026-11-10, weapon inspect H2 - H4) the Inspect pill's answers, stamped by MatchHud on this clock: an inspect that
	-- started is its press and a refused press its shake (both below); while one plays the pill is lit (LitIn / LitOut)
	local startedAt = if type(info.InspectStartedAt) == "number" then info.InspectStartedAt :: number else -math.huge
	local refusedAt = if type(info.InspectRefusedAt) == "number" then info.InspectRefusedAt :: number else -math.huge
	local litStep = math.clamp(frame.Dt, 0, 0.1)
	if info.InspectActive == true and self._lastPill == "Inspect" then
		self._lit = math.min(1, self._lit + litStep / Trythis.LitIn)
	else
		self._lit = math.max(0, self._lit - litStep / Trythis.LitOut)
	end
	local lit = self._lit * self._lit * (3 - 2 * self._lit)
	local ki = since(self, "Timer", now) - Trythis.KeysAt
	local keys = {}
	-- (2026-11-07) the pill row follows its keys' words (a rebinding)
	if self._pills then
		for _, hint in self._hints do
			local kb, pad = hintWords(self, hint)
			if kb ~= hint.LayKb or pad ~= hint.LayPad then
				self:_layoutPills()
				break
			end
		end
	end
	for _, hint in self._hints do
		-- the cap's key text per device; on a pad Settings and Grenade flip to their buttons
		local kb = self._ctx.KeyText(hint.Action, "KeyboardMouse")
		if kb == "" then
			kb = KEY_TEXT[hint.Action] or ""
		end
		local padText = padWord(self, hint) -- (2026-11-10) the Inspect pill's pad arrow too
		local fl = now - self._devAt
		local flipping = self._devAt > -math.huge and fl < 0.22
		local showPad = if pad then (not flipping or fl >= 0.11) else (flipping and fl < 0.11)
		local text = if showPad and padText ~= "" then padText else kb
		if text ~= hint.Text then
			hint.Text = text
			setText(hint.Key, text)
			setText(hint.KeyDark, text)
		end
		local flip = if flipping and (hint.Name == "SettingsBtn" or hint.Name == "GrenadeBtn" or hint.Name == "InspectBtn") then math.abs(math.cos(math.pi * fl / 0.22)) else 1
		-- (H1) rise in from the right, Lobby first
		local ii = ki - hint.Order * 0.06
		local rise = if ii <= 0 then 24 elseif ii < 0.3 then 24 * (1 - outCubic(ii / 0.3)) else 0
		local alpha = fade(ii, 0.18)
		-- (H2 / H3) a held key: the label brightens and dips (Tab: while the board is open)
		local down = held(self, hint.Action) or (hint.Action == "Scoreboard" and info.BoardOpen == true)
		if down and hint.DownAt == -math.huge then
			hint.DownAt = now
			if hint.Action ~= "Inspect" then
				hint.PressAt = now -- (2026-11-09, H8) the key itself counts as a press
			end
			if hint.Action == "Settings" then
				hint.OkAt = now -- (H5b)
			end
		elseif not down then
			hint.DownAt = -math.huge
		end
		if hint.Action == "Inspect" then
			-- (2026-11-10, weapon inspect H2 / H4) its press is an inspect starting (the key, the pad, touch or the click): a
			-- refused V, or the pad's d-pad held for the emote wheel, starts none; a refused press shakes it (no sound)
			hint.PressAt = math.max(hint.PressAt, startedAt)
			hint.RefusedAt = math.max(hint.RefusedAt, refusedAt)
		end
		local rt = now - hint.RefusedAt
		local dx = Trythis.shake(rt, 0.3, 3, 26)
		-- (H6) slide right on a pad (springs), fold the ones with no pad button
		local shiftTarget = if pad then hint.PadShift else 0
		hint.Shift, hint.ShiftV = Trythis.spring(hint.Shift, hint.ShiftV, shiftTarget, 170, 26, math.clamp(frame.Dt, 0, 0.1))
		local folded = if hint.Fold then fold else 0
		local barW = (hint.Button.Size.X.Scale > 0 and (tonumber(hint.Button:GetAttribute("DW")) or 0) / hint.Button.Size.X.Scale) or 600
		local barH = tonumber(hint.Button:GetAttribute("DH")) or 31
		if self._pills then
			-- (2026-11-07) the bar's own design size (a pill's width follows its words); the pill grows / shrinks with the
			-- device flip (fold: 0 keyboard .. 1 pad) while the Shift spring carries it to its pad spot
			barW, barH = self._barW, self._barH
			if hint.KbBox ~= nil and hint.PadBox ~= nil then
				posePill(self, hint, lerpBox(hint.KbBox :: PillBox, hint.PadBox :: PillBox, if hint.Fold then 0 else fold))
			end
		end
		local home = hint.Home
		setPos(hint.Button, UDim2.new(home.X.Scale + (dx + hint.Shift) / math.max(barW, 1), 0, home.Y.Scale + rise / barH, 0))
		local poseScale = lerp(1, 0.6, folded)
		if self._pills then
			-- (2026-11-09, H7) hover: a lit rim; (H8) a press: a quick dip, then a spring to x1.08
			local dt = math.clamp(frame.Dt, 0, 0.1)
			hint.HoverK += ((if hint.Hover and device ~= "Touch" then 1 else 0) - hint.HoverK) * (1 - math.exp(-dt * 18))
			local pressAge = now - hint.PressAt
			local press = if pressAge >= 0 and pressAge < 0.05 then lerp(1, 0.94, pressAge / 0.05) elseif pressAge >= 0.05 then Trythis.bump(pressAge - 0.05, 0.28, 1.08) else 1
			poseScale *= press -- (UiFx already grows a hovered button x1.04)
			if hint.Rim ~= nil and hint.RimRest ~= nil then
				-- (2026-11-10, weapon inspect H3) the Inspect pill's rim goes all the way to white, and thicker, while lit
				local glow = if hint.Action == "Inspect" then math.max(0.55 * hint.HoverK, lit) else 0.55 * hint.HoverK
				local rim = (hint.RimRest :: Color3):Lerp(WHITE, glow)
				if (hint.Rim :: UIStroke).Color ~= rim then
					(hint.Rim :: UIStroke).Color = rim
				end
				if hint.Action == "Inspect" then
					litRim(hint, lit)
				end
			end
			local splat = hint.Splat
			if splat ~= nil then
				local on = pressAge >= 0 and pressAge < 0.76
				setVisible(splat, on and alpha * (1 - folded) > 0.5)
				if on then
					local scale = Trythis.pop(pressAge, 0.16, 0.2, 1.15)
					local dry = clamp((pressAge - 0.51) / 0.25, 0, 1)
					setScale(hint.SplatPose, scale * (1 - 0.2 * dry))
					if math.abs(splat.ImageTransparency - dry) > 1e-3 then
						splat.ImageTransparency = dry
					end
				end
			end
		end
		setScale(hint.Pose, poseScale)
		fadeTo(hint.Fade, alpha * (1 - folded))
		setVisible(hint.Button, alpha * (1 - folded) > 0.001)
		local labelLook = mainLabel(hint.Label)
		if labelLook ~= nil then
			-- (2026-11-10, weapon inspect H3) the Inspect pill's word is white while lit
			local c = if down then WHITE elseif hint.Action == "Inspect" and lit > 0 then LABEL_IDLE:Lerp(WHITE, lit) else LABEL_IDLE
			if labelLook.TextColor3 ~= c then
				labelLook.TextColor3 = c
			end
		end
		setScale(hint.LabelPose, Trythis.bump(now - hint.OkAt, 0.3, 1.12))
		-- the cap: G's pop when ready, the vertical flip
		local capScale = 1
		if hint.Name == "GrenadeBtn" then
			capScale = Trythis.bump(now - self._readyAt, 0.3, 1.15)
			local clip, light = hint.LightClip, hint.Light
			if clip ~= nil and light ~= nil then
				local p = math.max(progress, 0.001)
				local cs = UDim2.fromScale(1, p)
				if clip.Size ~= cs then
					clip.Size = cs
				end
				local ls = UDim2.fromScale(1, 1 / p)
				if light.Size ~= ls then
					light.Size = ls
				end
				setVisible(clip, progress > 0.002)
			end
			local white = if now - self._readyAt > 0 and now - self._readyAt < 0.3 then 0.75 * (1 - (now - self._readyAt) / 0.3) else 0
			local red = if rt > 0 and rt < 0.35 then 0.8 * (1 - rt / 0.35) else 0
			if hint.Flash ~= nil then
				local f = hint.Flash :: GuiObject
				local color = if red > white then CLOCK_RED else WHITE
				if f.BackgroundColor3 ~= color then
					f.BackgroundColor3 = color
				end
				setBg(f, 1 - math.max(red, white))
			end
		else
			setBg(hint.Flash, if rt > 0 and rt < 0.35 then 1 - 0.8 * (1 - rt / 0.35) else 1)
		end
		setScale(hint.CapPose, capScale)
		if hint.Cap ~= nil and hint.CapSize ~= nil then
			local cs = hint.CapSize :: UDim2
			local size = UDim2.new(cs.X.Scale, cs.X.Offset, cs.Y.Scale * math.max(flip, 0.02), cs.Y.Offset)
			if (hint.Cap :: GuiObject).Size ~= size then
				(hint.Cap :: GuiObject).Size = size
			end
		end
		keys[hint.Name] = { Text = text, Folded = folded > 0.5, Down = down, Shift = math.floor(hint.Shift * 10 + 0.5) / 10,
			W = if hint.Shown ~= nil then math.floor((hint.Shown :: PillBox).W * 10 + 0.5) / 10 else nil }
	end
	self._inspect.Keys = keys
	self._inspect.Lit = math.floor(lit * 100 + 0.5) / 100 -- (2026-11-10, weapon inspect H3) the Inspect pill's light
	self._inspect.HintLook = if self._pills then "Pills" else "Caps" -- (2026-11-07)
	self._inspect.Grenade = { Cooling = cooling, Progress = math.floor(progress * 100 + 0.5) / 100 }
end

-- a click on a hint (the keys themselves go through their usual owners)
function Trythis._press(self: Trythis, hint: Hint)
	local now = self._now
	hint.PressAt = now -- (2026-11-09, H8)
	if hint.Name == "SettingsBtn" then
		hint.OkAt = now
		self._ctx.Act("Settings")
	elseif hint.Name == "BoardBtn" then
		self._ctx.Act("Board")
	elseif hint.Name == "GrenadeBtn" then
		-- (2026-11-13, audit client_ui_hud#62) GameplayHUDNew.SameGPress: the click is the G slot's own press (a refusal = the
		-- slot's: a red shake with the error sound, this hint shaking with it); without it (today) the hint's own rule below
		local pressG = self._ctx.PressG
		if pressG ~= nil and pressG(now) then
			return
		end
		if self._cooling then
			self:Refused("G", now)
		else
			self._ctx.Act("Grenade")
		end
	elseif hint.Name == "LobbyBtn" then
		self._ctx.Act("Lobby")
	elseif hint.Name == "InspectBtn" then
		self._ctx.Act("Inspect") -- (2026-11-10, weapon inspect H2) what V does (MatchHud: InputController.InspectPressed)
	end
end

function Trythis.Refused(self: Trythis, key: string, now: number?)
	if key ~= "G" then
		return
	end
	for _, hint in self._hints do
		if hint.Name == "GrenadeBtn" then
			hint.RefusedAt = now or self._now
		end
	end
end

-- (2026-11-10, weapon inspect D2) The row's last pill as bound: "Inspect" or "Lobby" (MatchHud's Lobby key reads it).
function Trythis.LastPill(self: Trythis): string
	return self._lastPill
end

-- (2026-11-18, FinalV5 D18) KeyBar Hidden = true: no hint shows (the slot keys use the space); GameplayScreen keeps the bar's
-- own Visible (touch, the open map), so the hints themselves stay hidden
local function hideKeys(self: Trythis)
	for _, hint in self._hints do
		setVisible(hint.Button, false)
	end
end

function Trythis.Step(self: Trythis, frame: FrameInfo, info: StepInfo, entry: any)
	local now = frame.Now
	self._now = now
	local mapOpen = info.MapOpen == true
	local it = since(self, "Timer", now)
	-- (2026-10-29, old HUD cleanup stage 5) the round map and the key hints; the clock / scores / cards / leading
	-- stages went with the top bar (on Final they never ran: its MapAndKeys mode)
	for _, stage in {
		{ "map", function() stepMap(self, frame, now, it, mapOpen) end },
		{ "keys", function()
			if self._keysHidden then
				hideKeys(self) -- (2026-11-18, FinalV5 D18)
			else
				stepKeys(self, frame, now, info, entry)
			end
		end },
	} :: { any } do
		local ok, err = pcall(stage[2])
		if not ok then
			warn("[GameplayHUDNew.Trythis] " .. stage[1] .. ": " .. tostring(err))
		end
	end
end

function Trythis.Reset(self: Trythis)
	-- (2026-10-29, old HUD cleanup stage 5) the top bar's resets (its cards, pills, badges, leader, meter share, clock
	-- and fill paints) went with it
	self._cooling = false
	self._mapOpen = false
	self._openAt, self._closeAt = -math.huge, -math.huge
	self._lit = 0 -- (2026-11-10, weapon inspect H3) the next Step draws the Inspect pill unlit, its rim back at rest
end

function Trythis.Inspect(self: Trythis): { [string]: any }
	local out = table.clone(self._inspect)
	-- (2026-10-29, old HUD cleanup stage 5) no top bar: no player cards and no Leading! badges (the counts stay, 0:
	-- readers such as Hud/FinalHud check them)
	out.CardCount = 0
	out.BadgeCount = 0
	out.HintCount = #self._hints
	out.LastPill = self._lastPill -- (2026-11-10, weapon inspect) "Inspect" | "Lobby"
	out.MapRound = self._mapRound
	out.KeysHidden = self._keysHidden -- (2026-11-18, FinalV5 D18)
	return out
end

function Trythis.Destroy(self: Trythis)
	-- (2026-11-10, weapon inspect H3) a lit rim goes back to the thickness it rests at
	for _, hint in self._hints do
		if hint.Rim ~= nil and hint.RimThick ~= nil then
			(hint.Rim :: UIStroke).Thickness = hint.RimThick :: number
			hint.RimThick, hint.RimDrawn = nil, nil
		end
	end
	for _, d in self._root:GetDescendants() do
		if d:GetAttribute(RUNTIME) == true and d.Name:sub(1, 7) == "Trythis" then
			d:Destroy()
		end
	end
end

return Trythis
