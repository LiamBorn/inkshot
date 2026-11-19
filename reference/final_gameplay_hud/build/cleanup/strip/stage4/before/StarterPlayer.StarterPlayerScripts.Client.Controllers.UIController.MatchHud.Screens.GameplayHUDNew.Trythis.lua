--!strict
--[[
	GameplayHUDNew.Trythis (2026-10-19; plan reference/gameplay_hud_trythis/PLAN.md, build record
	reference/gameplay_hud_trythis/build/lead/CHANGES.md) — the Figma Trythis top bar, Leading! badges, round map card
	and key hints, on a GameplayHUDScreen template with Design = "Trythis" (Layout stays "GameplayHUDNew": MatchHud,
	HudCallouts and GameplayScreen treat it as today's HUD). GameplayHUDNew makes one and steps it instead of its own
	clock / roster / Points / Leading! / key-bar steps; the guns, abilities, HP bar, coin feed and version line stay
	GameplayHUDNew's. Every pose is a function of time stamps (frame-stepped, no TweenService), as the rest of the HUD.

	Parts (under the clone's Screen; build/lead/template_trythis.lua):
	  Top.TimerPill            (T1) drops 120 px with outBack while its ClockIcon turns once; (T2) Time = m:ss (yellow
	                           under 1:00, red #ff4b4b in the last 10 s with the live x1.22 kick at 1:00 / 0:30 / 0:10..1),
	                           the last digit rolls up each second (RollOld / RollNew; RichText strokes), the icon wobbles
	                           and a red Flash shows in the last 10 s
	  Top.AllyScore / EnemyScore   your team's score left (D2): slide in (T1); a score counts up, punches x1.2, Flashes (T3)
	  Top.Meter.AllyFill / EnemyFill   (D1 A) tug-of-war: each team's share of the score, the white Tick marks even; the
	                           meter opens from the middle and the fills flow out of the tick (T1); the split springs to a
	                           new share and a Shine runs along the scoring team's fill (T3)
	  Top.Ally.Ally1-10 / Enemy.Enemy1-10   (D3) every player up to 10 a side, #1 next to the middle; a card follows its
	                           player and slides to a new rank on a spring (T8); team-ink splat (InkTint + Gloss), headshot
	                           (Well.Avatar over the Figma Glyph, D5), Rank / Kills (yours yellow, D4 / T9), Track / Trail /
	                           Fill in the team ink (enemies real for 4 s after a hit, D6), hit flash + shake (T5), splatted
	                           grey + droop + X (T6), respawn pop + Burst ring (T7)
	                           (user 2026-10-19) both rows scaled up to x1.4 from their inner top corners (RosterScale; less
	                           with 9-10 a side so they stop short of the kill feed and the Leading! badges)
	  Leading / LeadingR       (T4, D7) the leading team's badge outside its pill (yours left as drawn, theirs mirrored
	                           right), in its ink: splats on (InkSplat Splat at 1/3 speed), the Drop flicks out, it breathes
	                           at rest; a lead change dries the old one away, a tie leaves none. KillFeed's LeadInset
	                           attribute = 52 while the right badge shows (the strip feed steps down under it)
	  Minimap                  (P1) the circle springs in while Reveal's two covers sweep clockwise, then the Pill and the
	                           Keycap drop in; (P7) opening the big map flies the circle to the screen centre (x2.9) and
	                           fades it, closing flies it back (outBack). Only with Minimap MapStyle = "Round"
	  KeyBar.SettingsBtn / BoardBtn / GrenadeBtn / LobbyBtn   (H1) rise in from the right; (H2 / H3) a held key's label
	                           brightens and dips (HudKeycaps sinks the cap; Tab stays down while the board is open);
	                           (H4) G's light cap refills from the bottom over GrenadeLockedUntil, flashes and pops when
	                           ready, shakes red when refused; (H5) L pops on a leave, shakes red when refused (the live
	                           LobbyLeave tone); (H5b) K pops Settings; (H6) gamepad: Leaderboard / Lobby fold away, Settings /
	                           Grenade flip to their pad buttons and slide right (PadShift)

	  Trythis.new(ctx) -> Trythis?   nil when the screen has no Top.TimerPill (not this template)
	  :Step(frame, info, entry)   info { MapOpen, BoardOpen, LobbyText?, LobbyTone? }; entry = the viewer's store entry
	  :Refused(key, now)          "G": a grenade press the cooldown refused
	  :Reset() / :Inspect() / :Destroy()
	Pure (specs): Trythis.share, leadSide, fillSpan, clockSplit, strokeText, pop, bump, shake, land, dry, sweep, spring,
	rosterScale
]]

local UserInputService = game:GetService("UserInputService")

local Trythis = {}
Trythis.__index = Trythis

local RUNTIME = "HudNewRuntime" -- GameplayHUDNew.Destroy removes what carries it
local WHITE = Color3.new(1, 1, 1)
local LABEL_IDLE = Color3.fromRGB(238, 238, 238)
local YELLOW = Color3.fromRGB(255, 226, 64)
local CLOCK_RED = Color3.fromRGB(255, 75, 75)
local CARD_GREY = Color3.fromRGB(118, 116, 132)
local OUTLINE_HEX = "#0A0712"

-- design px of the parts the motion is written in
local TOP_W, TOP_H = 1174.6, 216.3
local ROW_W, ROW_H = 479.7, 78.4
local PILL_H = 68 -- the timer pill
local TIME_H = 70.9 -- the clock's label box
local LEAD_H = 239.1

Trythis.EnemyHpWindow = 4 -- (D6) s an enemy card shows its real HP after losing some
Trythis.TrailHold = 0.35
Trythis.TrailRate = 1.3
Trythis.LeadInset = 52 -- (D7) design px the strip feed steps down under the right badge
Trythis.Cooldown = 10
Trythis.FlyScale = 2.9 -- (P7)
Trythis.TopAt = 0 -- s after the match-start cue: the top bar's assembly (T1)
Trythis.MapAt = 0.3 -- (P1)
Trythis.KeysAt = 1.0 -- (H1) just after the top bar
Trythis.LeadAt = 0.95 -- (T4) the badge splats in last
-- (user 2026-10-19: "The 1-10 top players scale them up. Make it so that its more visible") the two card rows grow up to
-- x1.4 from their inner top corners (the middle and the meter stay put); with more players a side the rows shrink back
-- so the outermost card still ends RosterRoom design px from the middle, short of the kill feed and the Leading! badges
-- (x1.4 fits 8 a side, 10 a side gets x1.12), easing there at RosterRate
Trythis.RosterScale = 1.4
Trythis.RosterRoom = 538
Trythis.RosterRate = 6
-- the caps' keyboard keys when KeyHints has none (D22: Settings shows the live K, not the frame's S)
local KEY_TEXT: { [string]: string } = { Settings = "K", Scoreboard = "TAB", SubWeapon = "G", Lobby = "L" }

export type FrameInfo = { Dt: number, Now: number, ServerNow: number, Device: string, Camera: Camera? }
export type StepInfo = { Visible: boolean?, MapOpen: boolean?, BoardOpen: boolean?, LobbyText: string?, LobbyTone: string? }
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

-- The InkSplat kit's land / dry (ports of Client.UI.InkSplat, the preview's kit.js): ts = time scale (3 = 1/3 speed).
local SPLAT = { From = 0.2, Peak = 1.12, Hit = 0.09, Settle = 0.14, Turn = 24 }
function Trythis.land(t: number, ts: number, sign: number): (number, number, number)
	local tp = t / ts
	local turn = -SPLAT.Turn * sign
	if tp <= 0 then
		return SPLAT.From, turn, 0
	end
	local a = clamp(tp / 0.04, 0, 1)
	if tp < SPLAT.Hit then
		local u = outQuart(tp / SPLAT.Hit)
		return lerp(SPLAT.From, SPLAT.Peak, u), turn * (1 - 0.85 * u), a
	end
	local u = outCubic(clamp((tp - SPLAT.Hit) / SPLAT.Settle, 0, 1))
	return lerp(SPLAT.Peak, 1, u), turn * 0.15 * (1 - u), a
end
function Trythis.dry(t: number, ts: number): (number, number)
	local tp = t / ts
	if tp <= 0 then
		return 1, 1
	end
	local u = clamp(tp / 0.16, 0, 1)
	u *= u
	return 1 - 0.15 * u, 1 - u
end

-- (D1 A) your team's share of the score; even (0.5) before anyone scores
function Trythis.share(mine: number, theirs: number): number
	local total = math.max(0, mine) + math.max(0, theirs)
	return if total <= 0 then 0.5 else math.max(0, mine) / total
end
-- 0 tie, 1 your team (left) leads, 2 theirs
function Trythis.leadSide(mine: number, theirs: number): number
	return if mine > theirs then 1 elseif theirs > mine then 2 else 0
end
-- The fills' spans in the meter's 0..1 (left, right edges): `left` / `right` = the fills' outer ends, `gap` = half the
-- dark gap at the split; flow 0..1 = how far they have flowed out of the middle (T1).
function Trythis.fillSpan(share: number, flow: number, left: number, right: number, gap: number): (number, number, number, number)
	local mid = (left + right) / 2
	local split = left + clamp(share, 0, 1) * (right - left)
	local aL = lerp(mid, left, flow)
	local eR = lerp(mid, right, flow)
	local aR = math.max(aL, math.min(split - gap, lerp(mid, split - gap, flow)))
	local eL = math.min(eR, math.max(split + gap, lerp(mid, split + gap, flow)))
	return aL, aR, eL, eR
end
-- (T2) how a clock change rolls: the last character alone when the rest stays, else the whole text
function Trythis.clockSplit(previous: string, text: string): (boolean, string, string)
	local prefix = string.sub(text, 1, #text - 1)
	local whole = previous == "" or string.sub(previous, 1, #previous - 1) ~= prefix
	return whole, prefix, string.sub(text, -1)
end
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
-- (user 2026-10-19) the card rows' scale for n players on the bigger team: RosterScale, or less so the outermost card
-- (n - 1 pitches + one card from the middle, scaled) still ends RosterRoom design px out; never under 1
function Trythis.rosterScale(n: number, pitch: number, card: number): number
	if n <= 0 then
		return Trythis.RosterScale
	end
	local span = (n - 1) * pitch + card
	return clamp(Trythis.RosterRoom / math.max(span, 1), 1, Trythis.RosterScale)
end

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
local function setRot(g: GuiObject?, r: number)
	if g ~= nil and math.abs(g.Rotation - r) > 1e-3 then
		g.Rotation = r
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
local function setColor(node: Instance?, color: Color3)
	local l = mainLabel(node)
	if l ~= nil and l.TextColor3 ~= color then
		l.TextColor3 = color
	end
end
local function inkParts(root: Instance?): { ImageLabel }
	local out: { ImageLabel } = {}
	if root == nil then
		return out
	end
	for _, d in root:GetDescendants() do
		if d:IsA("ImageLabel") and d:GetAttribute("InkTint") == true then
			table.insert(out, d)
		end
	end
	return out
end
local function paint(parts: { ImageLabel }, color: Color3)
	for _, p in parts do
		if p.ImageColor3 ~= color then
			p.ImageColor3 = color
		end
	end
end
local function lighten(c: Color3, amount: number): Color3
	return c:Lerp(WHITE, amount)
end

-- A part's authored transparencies, so it can fade as a whole (alpha 0..1) without losing them. Names in `skip` (and
-- their subtrees) keep what other code writes.
type Fader = { Items: { { Inst: Instance, Prop: string, Base: number } }, Alpha: number }
local SKIP_FADE = { Flash = true, Hit = true, Shine = true, Reveal = true, Burst = true, Glyph = true, Avatar = true, X = true }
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

type Card = {
	Side: string, -- "Ally" | "Enemy"
	Index: number,
	Frame: GuiObject,
	Pose: UIScale?,
	HomeY: number,
	Inks: { ImageLabel },
	Glyph: ImageLabel?,
	Avatar: ImageLabel?,
	Hit: GuiObject?,
	X: TextLabel?,
	XPose: UIScale?,
	Rank: Instance?,
	Kills: Instance?,
	KillsPose: UIScale?,
	Track: GuiObject?,
	Trail: GuiObject?,
	Fill: GuiObject?,
	BarLeft: number,
	BarW: number,
	Burst: GuiObject?,
	BurstStroke: UIStroke?,
	BurstPose: UIScale?,
	Id: number?,
	X0: number, -- the spring's place (row scale)
	V0: number,
	Rank0: number?,
	HopAt: number,
	HopUp: boolean,
	KillsShown: number?,
	KillAt: number,
	Alive: boolean?,
	DeadAt: number,
	BackAt: number,
	HitAt: number,
	LastHp: number?,
	Hp: number,
	HpShown: number,
	TrailV: number,
	TrailHold: number,
	Avatar0: number,
	DrawKey: string,
}

type Badge = {
	Side: number,
	Frame: GuiObject,
	Pose: UIScale?,
	Aspect: UIAspectRatioConstraint?,
	HomeSize: UDim2,
	HomeRot: number,
	Ratio: number,
	Inks: { ImageLabel },
	Drop: GuiObject?,
	DropHome: UDim2?,
	DropPose: UIScale?,
	Fade: Fader,
	LandAt: number?,
	DryAt: number?,
	Ink: string,
	Offset: Vector2, -- design px from the Top section's centre (both are sections of the 1920 x 1080 screen)
}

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
}

type Fields = {
	_ctx: Context,
	_root: Instance,
	_store: any,
	_lib: any,
	_now: number,
	_top: GuiObject,
	_timer: GuiObject?,
	_timerHome: UDim2?,
	_timerPose: UIScale?,
	_icon: GuiObject?,
	_iconRot: number,
	_timerFlash: GuiObject?,
	_time: GuiObject?,
	_rollOld: GuiObject?,
	_rollNew: GuiObject?,
	_timeHome: UDim2?,
	_clockText: string,
	_clockPrev: string,
	_clockAt: number,
	_clockWhole: boolean,
	_secAt: number,
	_sec: number?,
	_clockColor: Color3,
	_pills: { { Side: number, Frame: GuiObject, Home: UDim2, Pose: UIScale?, Score: Instance?, Flash: GuiObject?, Shown: number, From: number, Target: number, At: number } },
	_meter: GuiObject?,
	_meterHome: UDim2?,
	_fills: { [number]: GuiObject },
	_fillPaint: { [number]: string },
	_shines: { [number]: GuiObject },
	_shineAt: { [number]: number },
	_span: { number },
	_tick: GuiObject?,
	_tickHome: UDim2?,
	_tickAt: number,
	_share: number,
	_shareV: number,
	_shareSet: boolean,
	_cards: { Card },
	_slots: { [string]: { number } },
	_rows: { { Frame: GuiObject, Home: UDim2, Scale: UIScale?, Dir: number } }, -- the Ally / Enemy card rows
	_rosterK: number?, -- their scale now (nil until the first step)
	_rosterPitch: number, -- design px between two ranks' slots, and a card's width
	_rosterCard: number,
	_badges: { Badge },
	_leader: number,
	_inset: number,
	_feed: Instance?,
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
	_settingsDown: boolean,
	_inspect: { [string]: any },
}

export type Trythis = typeof(setmetatable({} :: Fields, Trythis))

------------------------------------------------------------------------------------------------
-- Binding
------------------------------------------------------------------------------------------------

local function bindCard(frame: GuiObject, side: string, index: number): Card
	local well = gui(frame, "Splat.Well")
	local track = gui(frame, "Track")
	local x = child(well, "X")
	local burst = gui(frame, "Burst")
	local card: Card = {
		Side = side,
		Index = index,
		Frame = frame,
		Pose = scaleOf(frame),
		HomeY = frame.Position.Y.Scale,
		Inks = inkParts(gui(frame, "Splat")),
		Glyph = child(well, "Glyph") :: any,
		Avatar = child(well, "Avatar") :: any,
		Hit = gui(well, "Hit"),
		X = if x ~= nil and x:IsA("TextLabel") then x else nil,
		XPose = scaleOf(x, "TrythisPop"),
		Rank = child(frame, "Rank"),
		Kills = child(frame, "Kills"),
		KillsPose = scaleOf(child(frame, "Kills"), "TrythisPop"),
		Track = track,
		Trail = gui(frame, "Trail"),
		Fill = gui(frame, "Fill"),
		BarLeft = if track ~= nil then track.Position.X.Scale - track.Size.X.Scale / 2 else 0,
		BarW = if track ~= nil then track.Size.X.Scale else 0,
		Burst = burst,
		BurstStroke = if burst ~= nil then burst:FindFirstChildOfClass("UIStroke") else nil,
		BurstPose = scaleOf(burst, "TrythisPop"),
		Id = nil,
		X0 = frame.Position.X.Scale,
		V0 = 0,
		Rank0 = nil,
		HopAt = -math.huge,
		HopUp = false,
		KillsShown = nil,
		KillAt = -math.huge,
		Alive = nil,
		DeadAt = -math.huge,
		BackAt = -math.huge,
		HitAt = -math.huge,
		LastHp = nil,
		Hp = 1,
		HpShown = 1,
		TrailV = 1,
		TrailHold = 0,
		Avatar0 = 0,
		DrawKey = "",
	}
	frame.Visible = false
	if card.X ~= nil then
		(card.X :: TextLabel).Visible = false
	end
	if burst ~= nil then
		burst.Visible = false
	end
	return card
end

local function bindBadge(frame: GuiObject, side: number, top: GuiObject): Badge
	local aspect = frame:FindFirstChildOfClass("UIAspectRatioConstraint")
	local drop = gui(frame, "Drop")
	local badge: Badge = {
		Side = side,
		Frame = frame,
		Pose = scaleOf(frame),
		Aspect = aspect,
		HomeSize = frame.Size,
		HomeRot = frame.Rotation,
		Ratio = if aspect ~= nil then aspect.AspectRatio else 1,
		Inks = inkParts(frame),
		Drop = drop,
		DropHome = if drop ~= nil then drop.Position else nil,
		DropPose = scaleOf(drop, "TrythisPop"),
		Fade = fader(frame),
		LandAt = nil,
		DryAt = nil,
		Ink = "",
		Offset = Vector2.new((frame.Position.X.Scale - top.Position.X.Scale) * 1920, (frame.Position.Y.Scale - top.Position.Y.Scale) * 1080),
	}
	frame.Visible = false
	return badge
end

-- (D7) a badge keeps its place outside its pill on any screen shape: the Top section is aspect-locked and centred,
-- the badges are sections of their own, so on a wide screen their Scale spots would drift outward
local function placeBadge(self: Trythis, badge: Badge)
	local top, root = self._top, self._root
	if not root:IsA("GuiObject") then
		return
	end
	local rootGui = root :: GuiObject
	if top.AbsoluteSize.Y < 1 or rootGui.AbsoluteSize.X < 1 then
		return
	end
	local k = top.AbsoluteSize.Y / TOP_H
	local cx = top.AbsolutePosition.X + top.AbsoluteSize.X / 2 + badge.Offset.X * k
	local cy = top.AbsolutePosition.Y + top.AbsoluteSize.Y / 2 + badge.Offset.Y * k
	setPos(badge.Frame, UDim2.fromScale((cx - rootGui.AbsolutePosition.X) / rootGui.AbsoluteSize.X, (cy - rootGui.AbsolutePosition.Y) / rootGui.AbsoluteSize.Y))
end

function Trythis.new(ctx: Context): Trythis?
	local root = ctx.Root
	local top = gui(root, "Top")
	local timer = gui(top, "TimerPill")
	if (top == nil or timer == nil) and ctx.MapAndKeys ~= true then
		return nil
	end
	local self = setmetatable({
		_ctx = ctx,
		_root = root,
		_store = ctx.Store,
		_lib = ctx.Lib,
		_now = 0,
		_top = top,
		_timer = timer,
		_timerHome = if timer ~= nil then timer.Position else nil,
		_timerPose = scaleOf(timer),
		_icon = gui(timer, "ClockIcon"),
		_iconRot = 0,
		_timerFlash = gui(timer, "Flash"),
		_time = gui(timer, "Time"),
		_rollOld = gui(timer, "RollOld"),
		_rollNew = gui(timer, "RollNew"),
		_timeHome = nil,
		_clockText = "",
		_clockPrev = "",
		_clockAt = -math.huge,
		_clockWhole = true,
		_secAt = -math.huge,
		_sec = nil,
		_clockColor = WHITE,
		_pills = {},
		_meter = gui(top, "Meter"),
		_meterHome = nil,
		_fills = {},
		_fillPaint = {},
		_shines = {},
		_shineAt = { -math.huge, -math.huge },
		_span = { 0, 1 },
		_tick = gui(top, "Tick"),
		_tickHome = nil,
		_tickAt = -math.huge,
		_share = 0.5,
		_shareV = 0,
		_shareSet = false,
		_cards = {},
		_slots = { Ally = {}, Enemy = {} },
		_rows = {},
		_rosterK = nil,
		_rosterPitch = 47,
		_rosterCard = 57.4,
		_badges = {},
		_leader = 0,
		_inset = -1,
		_feed = child(root, "KillFeed"),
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
		_settingsDown = false,
		_inspect = {},
	} :: Fields, Trythis)

	if self._time ~= nil then
		self._timeHome = (self._time :: GuiObject).Position
	end
	for _, roll in { self._rollOld, self._rollNew } :: { GuiObject? } do
		setVisible(roll, false)
	end
	setBg(self._timerFlash, 1)
	if self._icon ~= nil then
		self._iconRot = (self._icon :: GuiObject).Rotation
	end
	-- the score pills
	for side, name in { "AllyScore", "EnemyScore" } do
		local pill = gui(top, name)
		if pill ~= nil then
			local flash = gui(pill, "Flash")
			setBg(flash, 1)
			table.insert(self._pills, { Side = side, Frame = pill, Home = pill.Position, Pose = scaleOf(pill), Score = child(pill, "Score"), Flash = flash, Shown = -1, From = 0, Target = 0, At = -math.huge })
		end
	end
	-- the meter
	local meter = self._meter
	if meter ~= nil then
		self._meterHome = meter.Size
		local ally, enemy = gui(meter, "AllyFill"), gui(meter, "EnemyFill")
		if ally ~= nil and enemy ~= nil then
			self._fills[1], self._fills[2] = ally, enemy
			self._span = { ally.Position.X.Scale - ally.Size.X.Scale / 2, enemy.Position.X.Scale + enemy.Size.X.Scale / 2 }
			for side, fill in { ally, enemy } do
				local shine = gui(fill, "Shine")
				if shine ~= nil then
					self._shines[side] = shine
					shine.Visible = false
				end
			end
		end
	end
	if self._tick ~= nil then
		self._tickHome = (self._tick :: GuiObject).Size
	end
	-- the cards: Ally1 / Enemy1 sit at rank 1's slot in the template, Ally2 at rank 2's, ...
	for _, side in { "Ally", "Enemy" } do
		for index = 1, 10 do
			local frame = gui(top, side .. "." .. side .. index)
			if frame ~= nil then
				self._slots[side][index] = frame.Position.X.Scale
				table.insert(self._cards, bindCard(frame, side, index))
			end
		end
		-- (user 2026-10-19) the row grows from its inner edge: Ally's right, Enemy's left (Dir = the way it grows)
		local row = gui(top, side)
		if row ~= nil then
			table.insert(self._rows, { Frame = row, Home = row.Position, Scale = scaleOf(row, "RosterScale"), Dir = if side == "Ally" then -1 else 1 })
		end
	end
	local s1, s2 = self._slots.Ally[1], self._slots.Ally[2]
	if s1 ~= nil and s2 ~= nil then
		self._rosterPitch = math.abs(s1 - s2) * ROW_W
	end
	local first = self._cards[1]
	if first ~= nil then
		self._rosterCard = first.Frame.Size.X.Scale * ROW_W
	end
	-- the Leading! badges
	for side, name in { "Leading", "LeadingR" } do
		local frame = gui(root, name)
		if frame ~= nil then
			table.insert(self._badges, bindBadge(frame, side, top))
		end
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
	-- the key hints
	local hints = {
		{ "SettingsBtn", "Settings", 3 },
		{ "BoardBtn", "Scoreboard", 2 },
		{ "GrenadeBtn", "SubWeapon", 1 },
		{ "LobbyBtn", "Lobby", 0 },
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
			Flash = gui(cap, "Flash"),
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
		}
		setBg(hint.Flash, 1)
		table.insert(self._hints, hint)
		ctx.Button(button, function()
			self:_press(hint)
		end)
	end
	return self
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

local function sides(store: any): (number, number)
	local ok, mine = pcall(function()
		return store:LocalTeam()
	end)
	local left = if ok and mine == 2 then 2 else 1
	return left, if left == 1 then 2 else 1
end

-- (T2) the clock's two strings: the main label (the last character hidden while it rolls) and the roll copies
local function clockLabels(node: GuiObject?, shown: string, hidden: string?, hiddenFirst: boolean, factor: number, alpha: number, color: Color3?)
	if node == nil then
		return
	end
	for _, l in labels(node) do
		local base = tonumber(l:GetAttribute("StrokeBase")) or 6.2
		local strokeAlpha = tonumber(l:GetAttribute("StrokeAlpha")) or 0
		local text = Trythis.strokeText(shown, hidden, hiddenFirst, base * factor, 1 - (1 - strokeAlpha) * alpha)
		if l.Text ~= text then
			l.Text = text
		end
		if l.Name == "Text" then
			local t = 1 - alpha
			if math.abs(l.TextTransparency - t) > 1e-3 then
				l.TextTransparency = t
			end
			if color ~= nil and l.TextColor3 ~= color then
				l.TextColor3 = color
			end
		else
			local base0 = tonumber(l:GetAttribute("TextBase"))
			if base0 == nil then
				base0 = l.TextTransparency
				l:SetAttribute("TextBase", base0)
			end
			local t = 1 - (1 - (base0 :: number)) * alpha
			if math.abs(l.TextTransparency - t) > 1e-3 then
				l.TextTransparency = t
			end
		end
	end
end

local function stepClock(self: Trythis, frame: FrameInfo, now: number, it: number)
	local store, lib = self._store, self._lib
	local remaining: number? = nil
	pcall(function()
		remaining = lib.Remaining(store, frame.ServerNow)
	end)
	local overtime = store.Match ~= nil and store.Match.Overtime == true
	local text = if remaining ~= nil then lib.TimerModel.format(remaining) else "--:--"
	if overtime then
		text = "+" .. text
	end
	if text ~= self._clockText then
		local first = self._clockText == ""
		local whole = Trythis.clockSplit(self._clockText, text)
		self._clockPrev = if first then text else self._clockText
		self._clockText = text
		self._clockWhole = whole
		self._clockAt = if first then -math.huge else now
	end
	local whole = if remaining ~= nil then math.ceil((remaining :: number) - 1e-6) else nil
	if whole ~= self._sec then
		if self._sec ~= nil and whole ~= nil and whole > 0 and (whole <= 10 or whole == 60 or whole == 30) and not overtime then
			self._secAt = now
		end
		self._sec = whole
	end
	local lastTen = remaining ~= nil and not overtime and (remaining :: number) <= 10.0001 and (remaining :: number) > 0
	local color = if lastTen then CLOCK_RED elseif remaining ~= nil and not overtime and (remaining :: number) <= 60.0001 and (remaining :: number) > 0 then YELLOW else WHITE
	self._clockColor = color
	-- (T1) the pill drops in from above while the icon turns once
	local timer = self._timer :: GuiObject
	local ti = it - Trythis.TopAt
	local drop = if ti <= 0 then -120 elseif ti < 0.45 then lerp(-120, 0, outBack(ti / 0.45, 1.2)) else 0
	setVisible(timer, ti > 0)
	local home = self._timerHome :: UDim2
	setPos(timer, UDim2.new(home.X.Scale, home.X.Offset, home.Y.Scale + drop / TOP_H, home.Y.Offset))
	local secS = now - self._secAt
	setScale(self._timerPose, Trythis.bump(secS, 0.28, 1.22))
	local spin = if ti < 0.6 then 360 * (1 - outCubic(u01(ti, 0.6))) else 0
	local wob = if lastTen then 14 * math.sin(2 * math.pi * 6 * secS) * math.max(0, 1 - secS / 0.4) else 0
	setRot(self._icon, self._iconRot - spin + wob)
	setBg(self._timerFlash, if lastTen then 1 - 0.22 * math.max(0, 1 - secS / 0.3) else 1)
	-- (T2) the digits: the last one rolls up (or the whole text when more changed)
	local time = self._time
	local factor = if time ~= nil and time.AbsoluteSize.Y > 1 then time.AbsoluteSize.Y / TIME_H else 1
	local roll = if self._clockAt == -math.huge then 1 else outCubic(u01(now - self._clockAt, 0.2))
	local textNow, prev = self._clockText, self._clockPrev
	local prefix, last = string.sub(textNow, 1, #textNow - 1), string.sub(textNow, -1)
	local rollOld, rollNew = self._rollOld, self._rollNew
	local timeHome = self._timeHome
	local dy = 34 / PILL_H
	if roll >= 1 or rollOld == nil or rollNew == nil or timeHome == nil then
		clockLabels(time, textNow, nil, false, factor, 1, color)
		setVisible(time, true)
		setVisible(rollOld, false)
		setVisible(rollNew, false)
	else
		local th = timeHome :: UDim2
		if self._clockWhole then
			setVisible(time, false)
			clockLabels(rollOld, prev, nil, false, factor, 1 - roll, color)
			clockLabels(rollNew, textNow, nil, false, factor, roll, color)
		else
			setVisible(time, true)
			clockLabels(time, prefix, last, false, factor, 1, color)
			clockLabels(rollOld, string.sub(prev, -1), string.sub(prev, 1, #prev - 1), true, factor, 1 - roll, color)
			clockLabels(rollNew, last, prefix, true, factor, roll, color)
		end
		setVisible(rollOld, true)
		setVisible(rollNew, true)
		setPos(rollOld, UDim2.new(th.X.Scale, 0, th.Y.Scale - dy * roll, 0))
		setPos(rollNew, UDim2.new(th.X.Scale, 0, th.Y.Scale + dy * (1 - roll), 0))
	end
	self._inspect.Time = textNow
	self._inspect.ClockColor = color:ToHex()
end

local function teamScore(store: any, teamId: number): number
	local scores = if store.Match ~= nil then store.Match.TeamScores else nil
	return if type(scores) == "table" then math.floor(tonumber(scores[teamId]) or 0) else 0
end

local function fillGradient(fill: GuiObject, ink: Color3)
	local g = fill:FindFirstChildOfClass("UIGradient")
	if g == nil then
		fill.BackgroundColor3 = ink
		return
	end
	local top = lighten(ink, 0.4)
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, top),
		ColorSequenceKeypoint.new(0.45, top),
		ColorSequenceKeypoint.new(0.46, ink),
		ColorSequenceKeypoint.new(1, ink),
	})
end

local function stepScores(self: Trythis, frame: FrameInfo, now: number, it: number)
	local store = self._store
	local leftId, rightId = sides(store)
	local scores = { teamScore(store, leftId), teamScore(store, rightId) }
	local inks = { store:TeamColor(leftId) :: Color3, store:TeamColor(rightId) :: Color3 }
	-- (T1, T3) the pills
	local pi = it - Trythis.TopAt - 0.12
	local slide = if pi <= 0 then 160 elseif pi < 0.4 then 160 * (1 - outBack(pi / 0.4, 1.1)) else 0
	for _, pill in self._pills do
		local score = scores[pill.Side]
		if pill.Shown < 0 then
			pill.Shown, pill.From, pill.Target = score, score, score
		elseif score ~= pill.Target then
			pill.From = pill.Shown
			pill.Target = score
			pill.At = now
			if score > pill.From then
				self._shineAt[pill.Side] = now
				self._tickAt = now
			end
		end
		local st = now - pill.At
		pill.Shown = math.floor(lerp(pill.From, pill.Target, outCubic(u01(st, 0.4))) + 0.5)
		setText(pill.Score, tostring(pill.Shown))
		local dir = if pill.Side == 1 then -1 else 1
		setVisible(pill.Frame, pi > 0)
		setPos(pill.Frame, UDim2.new(pill.Home.X.Scale + dir * slide / TOP_W, 0, pill.Home.Y.Scale, 0))
		setScale(pill.Pose, Trythis.bump(st, 0.32, 1.2))
		setBg(pill.Flash, 1 - 0.55 * math.max(0, 1 - st / 0.25))
	end
	-- (T1, T3) the meter: opens from the middle, the fills flow out of the tick; the split springs to the share
	local target = Trythis.share(scores[1], scores[2])
	if not self._shareSet then
		self._share, self._shareV, self._shareSet = target, 0, true
	end
	self._share, self._shareV = Trythis.spring(self._share, self._shareV, target, 60, 15.5, math.clamp(frame.Dt, 0, 0.1))
	local meter = self._meter
	local mi = it - Trythis.TopAt - 0.18
	if meter ~= nil and self._meterHome ~= nil then
		local open = if mi <= 0 then 0 else outCubic(u01(mi, 0.3))
		local mh = self._meterHome :: UDim2
		setVisible(meter, mi > 0)
		local want = UDim2.new(mh.X.Scale * math.max(open, 0.001), 0, mh.Y.Scale, 0)
		if meter.Size ~= want then
			meter.Size = want
		end
	end
	local flow = outCubic(u01(mi - 0.25, 0.4))
	local ally, enemy = self._fills[1], self._fills[2]
	if ally ~= nil and enemy ~= nil then
		local gap = 3 / 941.2
		local aL, aR, eL, eR = Trythis.fillSpan(self._share, flow, self._span[1], self._span[2], gap)
		for side, span in { { aL, aR }, { eL, eR } } do
			local fill = if side == 1 then ally else enemy
			local w = math.max(0, span[2] - span[1])
			setVisible(fill, w > 1 / 941.2)
			local p = UDim2.new(span[1] + w / 2, 0, fill.Position.Y.Scale, 0)
			setPos(fill, p)
			local size = UDim2.new(math.max(w, 0.0005), 0, fill.Size.Y.Scale, 0)
			if fill.Size ~= size then
				fill.Size = size
			end
			local key = inks[side]:ToHex()
			if self._fillPaint[side] ~= key then
				self._fillPaint[side] = key
				fillGradient(fill, inks[side])
			end
			-- the shine runs from the fill's outer end to the split
			local shine = self._shines[side]
			if shine ~= nil then
				local u = (now - self._shineAt[side]) / 0.45
				local on = u > 0 and u < 1
				setVisible(shine, on)
				if on then
					local g = shine:FindFirstChildOfClass("UIGradient")
					local x = if side == 1 then lerp(-0.6, 0.6, outCubic(u)) else lerp(0.6, -0.6, outCubic(u))
					if g ~= nil then
						g.Offset = Vector2.new(x, 0)
					end
					setBg(shine, u * u)
				end
			end
		end
	end
	local tick = self._tick
	if tick ~= nil and self._tickHome ~= nil then
		local th = self._tickHome :: UDim2
		setVisible(tick, mi > 0)
		local s = Trythis.bump(now - self._tickAt, 0.3, 1.3)
		local size = UDim2.new(th.X.Scale, 0, th.Y.Scale * s * (if mi > 0 then outCubic(u01(mi, 0.3)) else 0), 0)
		if tick.Size ~= size then
			tick.Size = size
		end
	end
	self._inspect.Scores = { scores[1], scores[2] }
	self._inspect.Share = math.floor(self._share * 1000 + 0.5) / 1000
	self._inspect.ShareTarget = math.floor(target * 1000 + 0.5) / 1000
	return scores, inks, leftId, rightId
end

local function cardInk(color: Color3, grey: number): Color3
	return color:Lerp(CARD_GREY, 0.9 * clamp(grey, 0, 1))
end

local function stepCards(self: Trythis, frame: FrameInfo, now: number, it: number, leftId: number, rightId: number)
	local store, lib = self._store, self._lib
	local localId = if store.Player ~= nil then store.Player.CombatantId else nil
	local lists: { [string]: { any } } = { Ally = {}, Enemy = {} }
	for _, entry in store:Participants() do
		local side = if entry.TeamId == leftId then "Ally" elseif entry.TeamId == rightId then "Enemy" else nil
		if side ~= nil then
			table.insert(lists[side], { Id = entry.Id, Name = store:Name(entry.Id), TeamId = entry.TeamId, Kills = entry.Kills, Deaths = entry.Deaths, Assists = entry.Assists })
		end
	end
	local dt = math.clamp(frame.Dt, 0, 0.1)
	-- (user 2026-10-19) the rows' scale: x1.4, less when the bigger team's outermost card would pass RosterRoom
	local n = math.min(10, math.max(#lists.Ally, #lists.Enemy))
	local target = Trythis.rosterScale(n, self._rosterPitch, self._rosterCard)
	local k = self._rosterK
	k = if k == nil then target else k + (target - k) * (1 - math.exp(-Trythis.RosterRate * dt))
	self._rosterK = k
	for _, row in self._rows do
		setScale(row.Scale, k)
		-- the inner top corner stays put: the centre moves out by half the growth and down by half
		local home = row.Home
		setPos(row.Frame, UDim2.new(home.X.Scale + row.Dir * (k - 1) * ROW_W / 2 / TOP_W, home.X.Offset, home.Y.Scale + (k - 1) * ROW_H / 2 / TOP_H, home.Y.Offset))
	end
	local shown = {}
	for _, side in { "Ally", "Enemy" } do
		local sorted = lib.KillBarModel.sort(lists[side] :: any)
		local rankOf: { [number]: number } = {}
		for rank, entry in sorted do
			if rank <= 10 then
				rankOf[entry.Id] = rank
			end
		end
		-- free the cards whose players went; give new players a free card
		local byId: { [number]: Card } = {}
		local free: { Card } = {}
		for _, card in self._cards do
			if card.Side == side then
				if card.Id ~= nil and rankOf[card.Id :: number] ~= nil then
					byId[card.Id :: number] = card
				else
					card.Id = nil
					table.insert(free, card)
				end
			end
		end
		table.sort(free, function(a, b)
			return a.Index < b.Index
		end)
		for id, rank in rankOf do
			if byId[id] == nil and #free > 0 then
				local card = table.remove(free, 1) :: Card
				card.Id = id
				card.Rank0 = nil
				card.KillsShown = nil
				card.Alive = nil
				card.LastHp = nil
				card.DrawKey = ""
				card.X0 = self._slots[side][rank] or card.X0
				card.V0 = 0
				card.HpShown = 1
				card.TrailV = 1
				byId[id] = card
			end
		end
		local slots = self._slots[side]
		for _, card in self._cards do
			if card.Side ~= side then
				continue
			end
			if card.Id == nil then
				setVisible(card.Frame, false)
				continue
			end
			local id = card.Id :: number
			local rank = rankOf[id] :: number
			local entry = store:Get(id)
			if entry == nil then
				setVisible(card.Frame, false)
				continue
			end
			-- (T8) a new rank: slide there on a spring; the one moving up hops
			if card.Rank0 ~= nil and rank ~= card.Rank0 then
				card.HopAt = now
				card.HopUp = rank < (card.Rank0 :: number)
			end
			card.Rank0 = rank
			local target = slots[rank] or card.X0
			card.X0, card.V0 = Trythis.spring(card.X0, card.V0, target, 170, 26, dt)
			if card.KillsShown ~= nil and entry.Kills > (card.KillsShown :: number) then
				card.KillAt = now
			end
			card.KillsShown = entry.Kills
			if card.Alive ~= entry.Alive then
				if card.Alive ~= nil then
					if entry.Alive then
						card.BackAt = now
					else
						card.DeadAt = now
					end
				end
				card.Alive = entry.Alive
			end
			-- HP: teammates live; an enemy reads real only for a while after losing some (D6)
			local fraction = if entry.MaxHP > 0 then clamp(entry.HP / entry.MaxHP, 0, 1) else 1
			if card.LastHp ~= nil and entry.HP < (card.LastHp :: number) then
				card.HitAt = now
				card.TrailHold = now + Trythis.TrailHold
			end
			card.LastHp = entry.HP
			if side == "Enemy" and entry.Alive and now - card.HitAt > Trythis.EnemyHpWindow then
				fraction = 1
			end
			if not entry.Alive then
				fraction = 0
			end
			card.Hp = fraction
			if card.HpShown < fraction then
				card.HpShown = math.min(fraction, card.HpShown + 2.5 * dt)
			else
				card.HpShown = fraction
			end
			if card.TrailV < card.HpShown then
				card.TrailV = card.HpShown
			elseif now >= card.TrailHold then
				card.TrailV = math.max(card.HpShown, card.TrailV - Trythis.TrailRate * dt)
			end
			-- (T1) cards pop from #1 outward; each HP bar fills just after its card
			local ci = it - Trythis.TopAt - 0.55 - (rank - 1) * 0.03
			local grow = if ci > 0 then outCubic(u01(ci - 0.15, 0.3)) else 0
			for _, pair in { { card.Fill, card.HpShown }, { card.Trail, card.TrailV } } :: { any } do
				local bar = pair[1] :: GuiObject?
				if bar ~= nil then
					local w = math.max(0, pair[2] :: number) * card.BarW * grow
					setVisible(bar, w > 0.002)
					local size = UDim2.new(math.max(w, 0.001), 0, bar.Size.Y.Scale, 0)
					if bar.Size ~= size then
						bar.Size = size
					end
					setPos(bar, UDim2.new(card.BarLeft + w / 2, 0, bar.Position.Y.Scale, 0))
				end
			end
			-- (T6 / T7) greying: in after a 0.12 s beat, out over 0.25 s on the respawn
			local ds, bs = now - card.DeadAt, now - card.BackAt
			local dead = entry.Alive ~= true
			local grey = if dead then outCubic(u01(ds - 0.12, 0.2)) elseif bs > 0 and bs < 0.25 then 1 - bs / 0.25 else 0
			local ink = store:TeamColor(entry.TeamId) :: Color3
			local isLocal = id == localId
			local avatar = if (entry.AvatarUserId or 0) > 0 then entry.AvatarUserId elseif (entry.UserId or 0) > 0 then entry.UserId else 0
			local drawKey = table.concat({ tostring(rank), tostring(entry.Kills), ink:ToHex(), tostring(avatar), if isLocal then "L" else "", string.format("%.2f", grey) }, "|")
			if drawKey ~= card.DrawKey then
				card.DrawKey = drawKey
				paint(card.Inks, cardInk(ink, grey))
				if card.Fill ~= nil then
					(card.Fill :: GuiObject).BackgroundColor3 = ink
				end
				if card.BurstStroke ~= nil then
					(card.BurstStroke :: UIStroke).Color = ink
				end
				if card.Avatar ~= nil then
					local photo = card.Avatar :: ImageLabel
					if avatar > 0 and avatar ~= card.Avatar0 then
						card.Avatar0 = avatar
						photo.Image = lib.Ui.headshot(avatar)
					end
					photo.ImageColor3 = WHITE:Lerp(Color3.fromRGB(110, 110, 120), grey)
					setVisible(card.Glyph, photo.Image == "")
				end
				setText(card.Rank, lib.KillBarModel.rankText(rank))
				setText(card.Kills, tostring(math.floor(entry.Kills)))
				setColor(card.Rank, if isLocal then YELLOW else WHITE)
				setColor(card.Kills, if isLocal then YELLOW else WHITE)
			end
			-- the rank dims to 55 % while splatted
			local rankLabel = mainLabel(card.Rank)
			if rankLabel ~= nil then
				local t = if dead then 0.45 else 0
				if math.abs(rankLabel.TextTransparency - t) > 1e-3 then
					rankLabel.TextTransparency = t
				end
			end
			-- (T5) the well flashes white, the card shakes
			local ht = now - card.HitAt
			setBg(card.Hit, if ht > 0 and ht < 0.12 then 1 - 0.8 * (1 - ht / 0.12) else 1)
			local dx = Trythis.shake(ht, 0.16, 2.2, 30)
			local hs = now - card.HopAt
			local hop = if card.HopUp and hs > 0 and hs < 0.35 then -7 * math.sin(math.pi * hs / 0.35) else 0
			-- the card's size: pop in, shrink while splatted, pop on the respawn, punch on a splat
			local s = Trythis.pop(ci, 0.3, 0, 1.18)
			if dead then
				s *= lerp(1, 0.86, outCubic(u01(ds - 0.12, 0.2)))
			elseif bs > 0 and bs < 0.4 then
				s *= Trythis.pop(bs, 0.35, 0.86, 1.16)
			end
			s *= Trythis.bump(now - card.KillAt, 0.3, 1.12)
			setScale(card.Pose, s)
			setScale(card.KillsPose, Trythis.bump(now - card.KillAt, 0.32, 1.35))
			local droop = (if side == "Ally" then -7 else 7) * (if dead then outCubic(u01(ds - 0.12, 0.22)) elseif bs > 0 and bs < 0.3 then 1 - outCubic(bs / 0.3) else 0)
			setRot(card.Frame, droop)
			setPos(card.Frame, UDim2.new(card.X0 + dx / ROW_W, 0, card.HomeY + hop / ROW_H, 0))
			setVisible(card.Frame, ci > 0)
			-- the X over the well
			local x = card.X
			if x ~= nil then
				local xa = if dead then fade(ds - 0.12, 0.06) elseif bs > 0 and bs < 0.15 then 1 - bs / 0.15 else 0
				x.Visible = xa > 0.001
				if x.Visible then
					x.TextTransparency = 1 - xa
					setScale(card.XPose, if dead then Trythis.pop(ds - 0.12, 0.2, 1.7, 0.94) else 1)
				end
			end
			-- (T7) the respawn ring
			local burst = card.Burst
			if burst ~= nil then
				local bu = bs / 0.4
				local on = not dead and bu > 0 and bu < 1
				setVisible(burst, on)
				if on then
					setScale(card.BurstPose, lerp(0.8, 1.45, outCubic(bu)))
					if card.BurstStroke ~= nil then
						(card.BurstStroke :: UIStroke).Transparency = 1 - 0.9 * (1 - bu)
					end
				end
			end
			shown[card.Frame.Name] = { Id = id, Rank = rank, Kills = entry.Kills, Hp = math.floor(card.HpShown * 100 + 0.5) / 100, Grey = math.floor(grey * 100 + 0.5) / 100, Local = isLocal, Ink = ink:ToHex() }
		end
	end
	self._inspect.Cards = shown
end

local function stepLead(self: Trythis, now: number, it: number, scores: { number }, inks: { Color3 }, mapOpen: boolean)
	local leader = Trythis.leadSide(scores[1], scores[2])
	if leader ~= self._leader then
		local before = self._leader
		self._leader = leader
		for _, badge in self._badges do
			if badge.Side == before and badge.LandAt ~= nil then
				badge.DryAt = now
			end
			if badge.Side == leader then
				badge.LandAt = now + (if before ~= 0 then 0.12 else 0)
				badge.DryAt = nil
			end
		end
	end
	local inset = if leader == 2 then Trythis.LeadInset else 0
	if inset ~= self._inset and self._feed ~= nil then
		self._inset = inset;
		(self._feed :: Instance):SetAttribute("LeadInset", inset)
	end
	for _, badge in self._badges do
		local frame = badge.Frame
		-- the match's first leader lands with the top bar's assembly (T1 +0.95 s)
		local landAt = badge.LandAt
		local intro = now - it
		if landAt ~= nil and it < math.huge and (landAt :: number) < intro + Trythis.TopAt + Trythis.LeadAt then
			landAt = intro + Trythis.TopAt + Trythis.LeadAt
		end
		if mapOpen or landAt == nil or now < (landAt :: number) then
			setVisible(frame, false)
			continue
		end
		local lt = now - (landAt :: number)
		local sign = if badge.Side == 2 then -1 else 1
		local s, r, a = Trythis.land(lt, 3, sign)
		if badge.DryAt ~= nil and now >= (badge.DryAt :: number) then
			local ds, da = Trythis.dry(now - (badge.DryAt :: number), 2)
			s *= ds
			a *= da
		end
		if a <= 0.001 then
			setVisible(frame, false)
			if badge.DryAt ~= nil then
				badge.LandAt, badge.DryAt = nil, nil
			end
			continue
		end
		setVisible(frame, true)
		placeBadge(self, badge)
		local key = inks[badge.Side]:ToHex()
		if key ~= badge.Ink then
			badge.Ink = key
			paint(badge.Inks, inks[badge.Side])
		end
		-- jelly breathing at rest: squash one way, stretch the other (width x, height through the aspect ratio)
		local br = if lt > 0.7 then math.sin((2 * math.pi * (lt - 0.7)) / 2.4) else 0
		local sx, sy = 1 + 0.022 * br, 1 - 0.022 * br
		setScale(badge.Pose, s)
		local size = UDim2.new(badge.HomeSize.X.Scale * sx, 0, badge.HomeSize.Y.Scale * sy, 0)
		if frame.Size ~= size then
			frame.Size = size
		end
		if badge.Aspect ~= nil then
			local ratio = badge.Ratio * sx / sy
			if math.abs((badge.Aspect :: UIAspectRatioConstraint).AspectRatio - ratio) > 1e-4 then
				(badge.Aspect :: UIAspectRatioConstraint).AspectRatio = ratio
			end
		end
		setRot(frame, badge.HomeRot + r)
		fadeTo(badge.Fade, a)
		-- the droplet flicks out from the middle to its spot, then bobs
		local drop, home = badge.Drop, badge.DropHome
		if drop ~= nil and home ~= nil then
			local du = u01(lt - 0.18, 0.28)
			local dk = 1 - outCubic(du)
			local bob = if lt > 0.6 then 1.5 * math.sin((2 * math.pi * (lt - 0.6)) / 1.8) else 0
			setPos(drop, UDim2.new(home.X.Scale + (0.5 - home.X.Scale) * dk, 0, home.Y.Scale + (0.5 - home.Y.Scale) * dk + bob / LEAD_H, 0))
			setScale(badge.DropPose, if du <= 0 then 0.001 else Trythis.pop(du * 0.28, 0.28, 0, 1.25))
		end
	end
	self._inspect.Leading = leader
	self._inspect.LeadInset = inset
end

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

-- keys and pad buttons held for `action` (HudKeycaps' list when it is there)
local function held(self: Trythis, action: string): boolean
	local hk = self._lib.HudKeycaps
	local list: { any } = {}
	if hk ~= nil and type(hk.keysFor) == "function" then
		local ok, keys = pcall(hk.keysFor, action)
		if ok and type(keys) == "table" then
			list = keys
		end
	end
	if #list == 0 then
		local fallback = { Settings = Enum.KeyCode.K, Scoreboard = Enum.KeyCode.Tab, SubWeapon = Enum.KeyCode.G, Lobby = Enum.KeyCode.L }
		if fallback[action] ~= nil then
			list = { fallback[action] }
		end
	end
	if UserInputService:GetFocusedTextBox() ~= nil then
		return false
	end
	for _, key in list do
		local ok, down = pcall(function()
			if key.Value >= 1000 then
				return UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, key)
			end
			return UserInputService:IsKeyDown(key)
		end)
		if ok and down then
			return true
		end
	end
	return false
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
	local ki = since(self, "Timer", now) - Trythis.KeysAt
	local keys = {}
	for _, hint in self._hints do
		-- the cap's key text per device; on a pad Settings and Grenade flip to their buttons
		local kb = self._ctx.KeyText(hint.Action, "KeyboardMouse")
		if kb == "" then
			kb = KEY_TEXT[hint.Action] or ""
		end
		local padText = if hint.Action == "Lobby" or hint.Action == "Scoreboard" then "" else self._ctx.KeyText(hint.Action, "Gamepad")
		local fl = now - self._devAt
		local flipping = self._devAt > -math.huge and fl < 0.22
		local showPad = if pad then (not flipping or fl >= 0.11) else (flipping and fl < 0.11)
		local text = if showPad and padText ~= "" then padText else kb
		if text ~= hint.Text then
			hint.Text = text
			setText(hint.Key, text)
			setText(hint.KeyDark, text)
		end
		local flip = if flipping and (hint.Name == "SettingsBtn" or hint.Name == "GrenadeBtn") then math.abs(math.cos(math.pi * fl / 0.22)) else 1
		-- (H1) rise in from the right, Lobby first
		local ii = ki - hint.Order * 0.06
		local rise = if ii <= 0 then 24 elseif ii < 0.3 then 24 * (1 - outCubic(ii / 0.3)) else 0
		local alpha = fade(ii, 0.18)
		-- (H2 / H3) a held key: the label brightens and dips (Tab: while the board is open)
		local down = held(self, hint.Action) or (hint.Action == "Scoreboard" and info.BoardOpen == true)
		if down and hint.DownAt == -math.huge then
			hint.DownAt = now
			if hint.Action == "Settings" then
				hint.OkAt = now -- (H5b)
			end
		elseif not down then
			hint.DownAt = -math.huge
		end
		local rt = now - hint.RefusedAt
		local dx = Trythis.shake(rt, 0.3, 3, 26)
		-- (H6) slide right on a pad (springs), fold the ones with no pad button
		local shiftTarget = if pad then hint.PadShift else 0
		hint.Shift, hint.ShiftV = Trythis.spring(hint.Shift, hint.ShiftV, shiftTarget, 170, 26, math.clamp(frame.Dt, 0, 0.1))
		local folded = if hint.Fold then fold else 0
		local barW = (hint.Button.Size.X.Scale > 0 and (tonumber(hint.Button:GetAttribute("DW")) or 0) / hint.Button.Size.X.Scale) or 600
		local barH = tonumber(hint.Button:GetAttribute("DH")) or 31
		local home = hint.Home
		setPos(hint.Button, UDim2.new(home.X.Scale + (dx + hint.Shift) / math.max(barW, 1), 0, home.Y.Scale + rise / barH, 0))
		setScale(hint.Pose, lerp(1, 0.6, folded))
		fadeTo(hint.Fade, alpha * (1 - folded))
		setVisible(hint.Button, alpha * (1 - folded) > 0.001)
		local labelLook = mainLabel(hint.Label)
		if labelLook ~= nil then
			local c = if down then WHITE else LABEL_IDLE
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
		keys[hint.Name] = { Text = text, Folded = folded > 0.5, Down = down, Shift = math.floor(hint.Shift * 10 + 0.5) / 10 }
	end
	self._inspect.Keys = keys
	self._inspect.Grenade = { Cooling = cooling, Progress = math.floor(progress * 100 + 0.5) / 100 }
end

-- a click on a hint (the keys themselves go through their usual owners)
function Trythis._press(self: Trythis, hint: Hint)
	local now = self._now
	if hint.Name == "SettingsBtn" then
		hint.OkAt = now
		self._ctx.Act("Settings")
	elseif hint.Name == "BoardBtn" then
		self._ctx.Act("Board")
	elseif hint.Name == "GrenadeBtn" then
		if self._cooling then
			self:Refused("G", now)
		else
			self._ctx.Act("Grenade")
		end
	elseif hint.Name == "LobbyBtn" then
		self._ctx.Act("Lobby")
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

function Trythis.Step(self: Trythis, frame: FrameInfo, info: StepInfo, entry: any)
	local now = frame.Now
	self._now = now
	local mapOpen = info.MapOpen == true
	local it = since(self, "Timer", now)
	local scores, inks = { 0, 0 }, { WHITE, WHITE }
	local leftId, rightId = 1, 2
	for _, stage in {
		{ "clock", function() stepClock(self, frame, now, it) end },
		{ "scores", function()
			local s, k, l, r = stepScores(self, frame, now, it)
			scores, inks, leftId, rightId = s, k, l, r
		end },
		{ "cards", function() stepCards(self, frame, now, it, leftId, rightId) end },
		{ "leading", function() stepLead(self, now, it, scores, inks, mapOpen) end },
		{ "map", function() stepMap(self, frame, now, it, mapOpen) end },
		{ "keys", function() stepKeys(self, frame, now, info, entry) end },
	} :: { any } do
		-- (2026-10-21, FinalGameplayHUD) MapAndKeys: no top bar, so only the map and the key hints step
		if self._top == nil and stage[1] ~= "map" and stage[1] ~= "keys" then
			continue
		end
		local ok, err = pcall(stage[2])
		if not ok then
			warn("[GameplayHUDNew.Trythis] " .. stage[1] .. ": " .. tostring(err))
		end
	end
end

function Trythis.Reset(self: Trythis)
	for _, card in self._cards do
		card.Id = nil
		card.DrawKey = ""
		card.Frame.Visible = false
	end
	for _, pill in self._pills do
		pill.Shown = -1
	end
	for _, badge in self._badges do
		badge.LandAt, badge.DryAt = nil, nil
		badge.Frame.Visible = false
	end
	self._leader = 0
	self._shareSet = false
	self._clockText = ""
	self._clockPrev = ""
	self._sec = nil
	self._cooling = false
	self._mapOpen = false
	self._openAt, self._closeAt = -math.huge, -math.huge
	self._fillPaint = {}
end

function Trythis.Inspect(self: Trythis): { [string]: any }
	local out = table.clone(self._inspect)
	out.CardCount = #self._cards
	out.BadgeCount = #self._badges
	out.HintCount = #self._hints
	out.MapRound = self._mapRound
	return out
end

function Trythis.Destroy(self: Trythis)
	for _, d in self._root:GetDescendants() do
		if d:GetAttribute(RUNTIME) == true and d.Name:sub(1, 7) == "Trythis" then
			d:Destroy()
		end
	end
end

return Trythis
