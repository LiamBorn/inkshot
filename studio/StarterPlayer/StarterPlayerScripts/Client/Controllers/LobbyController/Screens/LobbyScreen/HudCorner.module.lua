--!strict
--[[
	LobbyScreen.HudCorner (2026-11-02, LobbyHUDNewPolished build; reference/lobby_hud_polished/PLAN.md, build/CONTRACT.md
	§3.2, build/corner/CHANGES.md) — the top-right corner of the LobbyHUDNewPolished lobby screen (Figma "Splatoon UI" ›
	InkShot › LobbyHUDNewPolished 1256:83 with the Leaderboard 1443:69 and TopBar 1522:1791 page overlays; runtime template
	Drafts.LobbyScreen_Polished). LobbyScreen.HudPolished builds it when this module is there and forwards Layout / Step /
	PlayIntro / QuickPop / PlayExit / SetFocus / Inspect / Destroy; it never requires HudPolished, so specs and previews
	run it alone. The motion reference is preview/hud.js (buildTopbar / renderTopbar / tb*, renderStatus, renderPlayers).
	  Screen.TopBar   (T1–T5, ★ D20–D24) the gear alone at rest in a 34 px dark circle (hover / pad select: "See more");
	                  a click / tap / pad A opens the bar: the pill grows left (0.16 s Cubic Out), the gear slides to its
	                  Settings slot, the X pops in, then News, Daily Rewards, Codes and Playtime Rewards right to left.
	                  Hover / select drops the button's name in a white pill under it ("See less" on the X); with no hover
	                  (touch) a tap shows it 1.4 s. Settings -> actions.Settings() (today's open wipe); News reads "Update
	                  List" and opens it (2026-11-11, D1 / D23: HudCorner.openRoute); the other three, and News without
	                  that route, aren't built: the button shakes and its pill reads "Soon!" for 1.35 s. X / pad B closes
	                  it; nothing
	                  else does (it stays open through menus).
	  Screen.Status   (M13, ★ D9–D12) region · ping · FPS · version in a right-aligned row with even gaps, 14 design px
	                  left of the top bar's pill and on its centre line, so it slides with the pill. The frame's look:
	                  #C9CBCF at 55 %, FPS at 75 %, no shadow; FPS green >= 50 / yellow 30–49 / red < 30, ping grey < 150 ms
	                  / yellow < 250 / red, at the same transparency. Ping every 1 s (GetNetworkPing), FPS averaged over
	                  1 s, region = ReplicatedStorage attribute ServerRegion (D9's city: not built) else your country,
	                  "Version " .. game.PlaceVersion. Phones: ping + FPS only. gui StatusStyle = "Solid": solid colours
	                  and a hard shadow (the first round's look).
	  Screen.Players  (M12, ★ D7, D8) everyone in the server, most wins first (Player attribute Wins), top 4 + you: your
	                  row is always there, the white YouBar glides with it. A join slides in, a leave slides out, rows
	                  glide, a wins change stamps in lime, "PLAYERS [n / max]" punches. The ▶ arrow slides the list off the
	                  right edge and turns into ◀ (remembered for the session: HudCorner.Session); phones start with it
	                  tucked away; the pad's View button toggles it too. While a name pill shows the list drops clear of
	                  it (24 design px on PC, 44 on a phone: from the pill's bottom, per layout).
	Layout(info) (CONTRACT §3.1 LayoutInfo): each section scales about the screen's top-right corner (inside TV's safe
	area): PC x1; TV x1.12; tablet: top bar x1.22 with buttons 51 px apart; phone: status x1.5, players x2, top bar x2.4
	(51 px apart). Touch targets >= 44 pt: the top bar buttons ARE their hit boxes (their art sits inside), the arrow gets
	an invisible hit button on touch layouts. HudPolished must leave Screen.Status / Players / TopBar to this module.
	Sizes (2026-11-03, build/size/CHANGES.md): gui PlayersSize (the template 1.3), TopBarSize (1.6) and StatusSize (1.25;
	without it the status line follows TopBarSize) grow those sections from the same corner; 1 = the Figma size. The status
	row stays on the pill's centre line at any mix. A device keeps the bigger of its own factor and the switch (a phone
	never shrinks). Changing one re-lays at once. gui PlayersTextSize (the template 1.2) grows the list's texts (names, wins,
	"PLAYERS [n / max]") inside their rows, about each text's own centre line / left edge. At rest the list stays 8 top bar
	px under the pill (PILL_CLEAR): a top bar
	big enough to reach it pushes it down; a name pill still drops it further.
	Align (2026-11-03, build/size/CHANGES.md): gui TopBarAlign "Leaderboard" (the template) grows the top bar from the
	leaderboard's right edge (the header's, at the list's size) instead of the screen corner, so the bar's right end stays
	in line with it at any size mix; only x moves (the centre line keeps its height). "Figma" (or no attribute) = the
	corner, as before. The status row follows the pill either way.
	FinalSettings' UI SCALE (0.8 - 1.2) arrives in LayoutInfo.Factor (HudPolished: TV 1.12 x UiScale); a centre-pivot
	UIScale on a section (DisplaySettingsController.UiScaler, until HudPolished removes it) is neutralized.
	Motion (PlayIntro M1, QuickPop M2, PlayExit M15, SetFocus M14 and everything above) is a pure function of the clock
	handed to Step(now, dt); events between steps use the latest clock value, so specs step a fake clock. Transparencies
	pause while the screen's own UiScreens fade runs (it records and restores them).
	ctx.Players = false: no Players / stats / input reads (specs and previews feed SetRoster / SetStats).
	Owner: lhp-corner (LobbyHUDNewPolished build), 2026-11-02.
]]

local ContentProvider = game:GetService("ContentProvider")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local LoadoutModel = require(script.Parent.Parent.Parent.LoadoutModel)
local UiFx = require(script.Parent.Parent.Parent.Parent.Parent.UI.UiFx)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)

local HudCorner = {}

HudCorner.Design = "Corner"
HudCorner.Attribute = "LobbyRuntime" -- runtime parts (as HudNew); Destroy removes them all
-- the top bar's buttons, slot 0 (the right end: the gear at rest, the X when open) to slot 5; part = key .. "Btn"
HudCorner.Keys = table.freeze({ "Close", "Settings", "News", "DailyRewards", "Codes", "PlaytimeRewards" })
HudCorner.Labels = table.freeze({
	Close = "See less",
	Settings = "Settings",
	News = "Update List", -- (2026-11-11, Update List D1) the key, the NewsBtn part and its icon stay News
	DailyRewards = "Daily Rewards",
	Codes = "Codes",
	PlaytimeRewards = "Playtime Rewards",
} :: { [string]: string })
HudCorner.GearLabel = "See more" -- (D21) the gear at rest
HudCorner.SoonLabel = "Soon!" -- (D22)
HudCorner.TapShow = 1.4 -- s a tap shows a name (touch has no hover)
HudCorner.SoonShow = 1.35 -- s the pill reads "Soon!"
-- (2026-11-11, Update List build D1 / D2 / D23; reference/update_list/build/ul-lobby/CHANGES.md) News opens the lobby's
-- route "UpdateList" (LobbyFlow.ScreenNames; LobbyController opens it through UpdateListController, a Menu screen like
-- Party, with the SPAWN wipe)
HudCorner.NewsRoute = "UpdateList"

-- A top bar button opening a lobby screen (HudPolished.openScreen's rule, stricter): the lobby's actions.Has(route)
-- must say yes (for "UpdateList": its screen is bound, UpdateListController is there with Enabled on, and the log has an
-- update: D23) and actions.Open(route) must not answer false (the controller wasn't ready). Anything else, an error
-- included, is false: today's shake + "Soon!".
function HudCorner.openRoute(actions: any, route: string): boolean
	if type(actions) ~= "table" or type(actions.Has) ~= "function" or type(actions.Open) ~= "function" then
		return false
	end
	local okHas, has = pcall(actions.Has, route)
	if not okHas or has ~= true then
		return false
	end
	local okOpen, opened = pcall(actions.Open, route)
	return okOpen and opened ~= false
end
HudCorner.MinTouch = 44 -- pt
-- per device: section factors (times LayoutInfo.Factor: TV 1.12) and the top bar's button spacing (design px)
HudCorner.Devices = table.freeze({
	PC = table.freeze({ Status = 1, Players = 1, TopBar = 1, Step = 32, Touch = false, Compact = false, Tucked = false }),
	TV = table.freeze({ Status = 1, Players = 1, TopBar = 1, Step = 32, Touch = false, Compact = false, Tucked = false }),
	Tablet = table.freeze({ Status = 1, Players = 1, TopBar = 1.22, Step = 51, Touch = true, Compact = false, Tucked = false }),
	Phone = table.freeze({ Status = 1.5, Players = 2, TopBar = 2.4, Step = 51, Touch = true, Compact = true, Tucked = true }),
} :: { [string]: any })
HudCorner.Colors = table.freeze({
	Grey = Color3.fromRGB(201, 203, 207), -- the frame's #C9CBCF (55 %)
	GreySolid = Color3.fromRGB(220, 222, 226),
	Green = Color3.fromRGB(31, 178, 74), -- the frame's FPS #1FB24A (75 %)
	GreenSolid = Color3.fromRGB(60, 207, 99),
	Yellow = Color3.fromRGB(255, 196, 40),
	Red = Color3.fromRGB(255, 90, 72),
	Lime = Color3.fromRGB(178, 240, 44), -- a wins stamp
	White = Color3.new(1, 1, 1),
	YouText = Color3.fromRGB(20, 20, 24), -- your row's text on the white bar
	Shadow = Color3.fromRGB(10, 7, 18),
	Hover = Color3.fromRGB(201, 201, 201), -- the top bar's grey circle (75 %)
} :: { [string]: Color3 })
HudCorner.StatusLooks = table.freeze({
	Figma = table.freeze({ Base = 0.45, Fps = 0.25, Shadow = false }), -- the user's 11-02 call (D10)
	Solid = table.freeze({ Base = 0, Fps = 0, Shadow = true }),
} :: { [string]: any })
-- the ▶ choice for the rest of this session (D8); nil = the device default (phones tucked away)
HudCorner.Session = { ListOut = nil :: boolean? }

-- design px (the 1920 x 1080 frame), from preview/hud.js and the Figma groups
local DW = 1920
local TB_X0, TB_CY, TB_HALF = 1824, 46, 17 -- slot 0's centre x, the bar's centre line, half its height
local HOVER_SIZE = 30
local CLOSE_TEXT = 23.1 -- the X: Fredoka Bold 20 -> FredokaOne 23.1 (the importer's x1.155)
local TIP_TOP, TIP_DROP = 61, 6 -- the name pill's pointer top; it drops 6 px while it fades in
local TIP_POINTER = Vector2.new(15, 8)
local TIP_PILL_TOP, TIP_PILL_H = 7.8, 24.2 -- the pill below the pointer's top
local TIP_LABEL_H = 17.3 -- FredokaOne for Fredoka Bold 15
local TIP_MIN_W, TIP_PAD = 100, 14
local TIP_BOTTOM, TIP_CLEAR, LIST_TOP = 93, 8, 77 -- the list drops so the pill's bottom + 8 clears its top
local PILL_CLEAR = 8 -- (2026-11-03) at rest the list's top stays this far (top bar px) under the bar's pill: a bigger top bar pushes it down
local LB_RIGHT = 1841 -- (2026-11-03) the leaderboard header's right edge (players design px; the pill's right end in Figma too)
local STATUS_GAP = 14 -- the status row's right end -> the pill's left edge
local GAP_VERSION, GAP_FPS, GAP_PING, GAP_PIN = 14, 10, 22, 11 -- right to left: Version |14| FPS |10| ping |22| pin |11| region
local PIN_ART, PIN_DY = 15, 0.92 -- the pin's drawn width (its box has 1 px margins) and its centre below the text line
-- the template's tip pointer (R46, build/import) leans: its apex sits at 10.5 / 36 of its width (measured from the export);
-- a pointer part's ApexX attribute (0..1 of its width) overrides it
local POINTER_ART, POINTER_APEX = "rbxassetid://118827383288466", 10.5 / 36
local SLOT_CY = { 136, 179, 222, 265, 306 } -- the rows' centre lines (fallback when the template has no texts)
local NAME_X, WINS_X, WINS_W = 1596.75, 1801.15, 44
local ARROW_FROM, ARROW_TO = 1546, 1863
local ROWS_PIVOT = Vector2.new(1700, 200)
local HALF = Vector2.new(0.5, 0.5)
local NEVER = -math.huge
local BACK_ACTION = "LobbyTopBarBack" -- pad B: closes the open bar while the selection is in it
local VIEW_ACTION = "LobbyPlayersListView" -- pad View (ButtonSelect): slides the players list (PLAN §3, no selection stop)
-- above InputController's gameplay bindings (3000: its Map action takes ButtonSelect) and the lobby's keys (3050), below
-- LobbyController's bundle card (3060) and the menus (3100); both pass whenever the lobby screen isn't the one showing
local PAD_PRIORITY = 3055
local WINS = (function(): string
	local attributes = (Keys :: any).PlayerAttributes
	return if type(attributes) == "table" and type(attributes.Wins) == "string" then attributes.Wins else "Wins"
end)()

-- advance widths at TextSize 100 (x2, ASCII 32..126), measured in Studio with TextService:GetTextBoundsAsync on
-- 2026-11-02: TextBounds height = TextSize for both fonts, and TextScaled draws at floor(box height)
local ADVANCE_SOURCE = {
	Montserrat = "48 50 76 120 107 148 124 40 61 61 75 100 47 64 47 68 113 67 99 99 115 100 107 104 110 107 47 47 100 100 100 98 171 130 127 122 136 111 106 127 133 56 92 124 101 157 133 140 120 140 122 107 105 130 124 193 118 114 112 64 68 64 101 87 99 104 115 99 115 106 67 116 115 52 53 113 52 172 115 110 115 115 73 90 74 114 102 158 102 102 92 68 52 68 100",
	Fredoka = "42 44 71 124 79 139 124 35 64 64 84 88 40 72 39 87 101 68 101 101 98 88 93 93 97 93 40 39 104 79 104 85 151 127 107 113 117 106 106 119 116 43 91 106 98 145 120 129 105 138 105 97 121 121 130 166 123 114 107 58 88 58 87 137 80 99 98 86 99 95 75 97 101 42 42 89 54 141 101 100 97 97 76 81 75 101 106 132 94 100 97 63 36 63 108",
	-- (2026-11-18, build/newlobby) Luckiest Guy, measured in Studio with TextService:GetTextSize (TextSize 100, x2)
	Luckiest = "40 56 96 122 88 146 128 48 78 78 110 92 46 78 46 102 128 78 102 106 108 108 116 102 116 112 50 50 92 80 92 112 134 126 120 104 118 96 98 126 126 60 102 124 92 160 142 128 120 140 122 108 110 126 124 182 118 122 98 74 102 74 98 62 58 126 120 104 118 116 98 126 126 60 102 122 92 180 132 128 120 140 122 108 110 124 124 184 120 122 100 82 58 82 116",
}
local ADVANCE: { [string]: { [number]: number } } = {}
for font, list in ADVANCE_SOURCE do
	local widths: { [number]: number } = {}
	local code = 32
	for value in string.gmatch(list, "%d+") do
		widths[code] = (tonumber(value) :: number) / 2
		code += 1
	end
	ADVANCE[font] = widths
end
local AVERAGE_ADVANCE = 55
-- (2026-11-18, build/newlobby) the width table for a label's own face: a Luckiest Guy label (the new lobby, gui TextFont
-- "Luckiest") measures with the Luckiest table; any other keeps the table it was given
local function fontKey(label: Instance?, fallback: string): string
	if label ~= nil and (label:IsA("TextLabel") or label:IsA("TextButton")) and string.find((label :: any).FontFace.Family, "LuckiestGuy", 1, true) ~= nil then
		return "Luckiest"
	end
	return fallback
end

type Rect = { X: number, Y: number, W: number, H: number } -- centre and size, design px
type Val = { From: number, To: number, At: number, Dur: number, Ease: (number) -> number, Prev: Val? }
type Entry = { Inst: Instance, Prop: string, Base: number }
export type RosterEntry = { Key: string, Name: string, Wins: number, You: boolean, Order: number? }
export type LayoutInfo = { Device: string, ViewSize: Vector2, Unit: number, Safe: number?, Factor: number? }

-- ------------------------------------------------------------------ maths
local function lerp(a: number, b: number, u: number): number
	return a + (b - a) * u
end

local function u01(t: number, d: number): number
	if d <= 0 then
		return if t >= 0 then 1 else 0
	end
	return math.clamp(t / d, 0, 1)
end

local function linear(u: number): number
	return u
end

local function outCubic(u: number): number
	return 1 - (1 - u) ^ 3
end

local function inCubic(u: number): number
	return u * u * u
end

local function inOutCubic(u: number): number
	if u < 0.5 then
		return 4 * u * u * u
	end
	return 1 - (-2 * u + 2) ^ 3 / 2
end

local function inOutSine(u: number): number
	return -(math.cos(math.pi * u) - 1) / 2
end

local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end

local function outBack(u: number, s: number?): number
	local k = s or 1.70158
	return 1 + (k + 1) * (u - 1) ^ 3 + k * (u - 1) ^ 2
end

-- a tweened number on the caller's clock (preview/hud.js K.val): to() starts from where it is now; a delayed one keeps
-- the previous tween running until it starts
local function newVal(x: number): Val
	return { From = x, To = x, At = NEVER, Dur = 0, Ease = linear, Prev = nil }
end

local function valueOf(v: Val, t: number): number
	if t < v.At then
		local prev = v.Prev
		return if prev ~= nil then valueOf(prev, t) else v.From
	end
	if v.Dur <= 0 then
		return v.To
	end
	local u = (t - v.At) / v.Dur
	if u >= 1 then
		return v.To
	end
	return v.From + (v.To - v.From) * v.Ease(u)
end

local function tween(v: Val, target: number, dur: number, ease: (number) -> number, t: number, delay: number?)
	local d = delay or 0
	if d > 0 then
		local prev: Val = { From = v.From, To = v.To, At = v.At, Dur = v.Dur, Ease = v.Ease, Prev = nil }
		v.From = valueOf(prev, t + d)
		v.Prev = prev
	else
		v.From = valueOf(v, t)
		v.Prev = nil
	end
	v.To, v.At, v.Dur, v.Ease = target, t + d, dur, ease
end

local function setVal(v: Val, x: number)
	v.From, v.To, v.At, v.Dur, v.Prev = x, x, NEVER, 0, nil
end

-- ------------------------------------------------------------------ pure (specs read these)
local Motion = {}
HudCorner.Motion = Motion
Motion.outCubic = outCubic
Motion.inOutCubic = inOutCubic
Motion.inOutSine = inOutSine
Motion.outBack = outBack

-- hud.js pop: from -> peak at 55 % -> 1
function Motion.pop(t: number, dur: number, from: number, peak: number): number
	if t <= 0 then
		return from
	end
	local u = t / dur
	if u >= 1 then
		return 1
	end
	if u < 0.55 then
		return lerp(from, peak, outQuart(u / 0.55))
	end
	return lerp(peak, 1, outCubic((u - 0.55) / 0.45))
end

-- (T4) a press: 0.93 -> 1.06 -> 1 in 0.26 s (the live HudMotion.press)
function Motion.press(t: number): number
	if t <= 0 or t >= 0.26 then
		return 1
	end
	if t < 0.05 then
		return lerp(1, 0.93, outQuart(t / 0.05))
	end
	if t < 0.12 then
		return lerp(0.93, 1.06, outQuart((t - 0.05) / 0.07))
	end
	return lerp(1.06, 1, outCubic((t - 0.12) / 0.14))
end

-- (T4) the "Soon!" shake: +-10 degrees over 0.45 s
function Motion.shake(t: number, dur: number, amp: number, hz: number): number
	if t <= 0 or t >= dur then
		return 0
	end
	return amp * (1 - t / dur) * math.sin(2 * math.pi * hz * t)
end

-- (M2) the quick pop: x0.15 -> 1, 0.26 s Back Out (1.6)
function Motion.quick(t: number): number
	if t <= 0 then
		return 0.15
	end
	if t >= 0.26 then
		return 1
	end
	return lerp(0.15, 1, outBack(t / 0.26, 1.6))
end

-- (M1, T5) the top bar lands: InkSplat Dot at x3 (scale, alpha)
function Motion.land(t: number, reduced: boolean?): (number, number)
	local pose = InkSplat.land(t * InkSplat.TimeScale / 3, InkSplat.Presets.Dot, nil, nil, reduced)
	return pose.Scale, pose.Alpha
end

-- (M12) the count punch: InkSplat punch at x2
function Motion.punch(t: number, peak: number): number
	return InkSplat.punch(t * InkSplat.TimeScale / 2, peak)
end

-- (T2, T3) 0 = only the gear, 1 = the whole bar
function Motion.progress(open: boolean, at: number, closeAt: number?, t: number): number
	if open then
		return outCubic(u01(t - at, 0.16))
	end
	if closeAt ~= nil then
		return 1 - inOutCubic(u01(t - closeAt - 0.04, 0.14))
	end
	return 0
end

-- (D8) how far element `index` (0 = the header, then the rows) has slid off to the right
function Motion.listX(out: number, index: number): number
	return 480 * math.clamp((out - index * 0.08) / (1 - 0.32), 0, 1)
end

-- (D11) threshold levels
function HudCorner.fpsLevel(fps: number): string
	if fps >= 50 then
		return "Good"
	elseif fps >= 30 then
		return "Warn"
	end
	return "Bad"
end

function HudCorner.pingLevel(ms: number): string
	if ms < 150 then
		return "Good"
	elseif ms < 250 then
		return "Warn"
	end
	return "Bad"
end

local function finite(x: any): number?
	return if type(x) == "number" and x == x and x ~= math.huge and x ~= -math.huge then x else nil
end

function HudCorner.pingText(ms: number?): string
	local v = finite(ms)
	return if v ~= nil then tostring(math.max(0, math.round(v))) .. "ms" else "--ms"
end

function HudCorner.fpsText(fps: number?): string
	local v = finite(fps)
	return if v ~= nil then tostring(math.max(0, math.round(v))) .. " FPS" else "-- FPS"
end

-- (D12) "Version " + the published place version ("Version 0" in Studio); a string is shown as given
function HudCorner.versionText(version: any): string
	if type(version) == "string" and version ~= "" then
		return if string.sub(version, 1, 8) == "Version " then version else "Version " .. version
	end
	local v = finite(version)
	return "Version " .. tostring(if v ~= nil then math.max(0, math.floor(v)) else 0)
end

-- (D9) a region: a two-letter country code becomes its name (LoadoutModel.Countries, as today's version line)
function HudCorner.regionText(region: any): string
	if type(region) ~= "string" then
		return ""
	end
	local trimmed = string.match(region, "^%s*(.-)%s*$") or ""
	if #trimmed == 2 then
		local name = (LoadoutModel.Countries :: any)[string.upper(trimmed)]
		if type(name) == "string" then
			return name
		end
	end
	return trimmed
end

-- the width of `text` at `size` px (TextSize) in Montserrat ExtraBold or FredokaOne, kerning left out (< 1.5 %)
function HudCorner.textWidth(text: string, size: number, font: string?): number
	local widths = ADVANCE[font or "Montserrat"] or ADVANCE.Montserrat
	local sum = 0
	for i = 1, #text do
		local byte = string.byte(text, i)
		if byte < 128 then
			sum += widths[byte] or AVERAGE_ADVANCE
		elseif byte >= 192 then -- the lead byte of a multi-byte character
			sum += AVERAGE_ADVANCE
		end
	end
	return sum * size / 100
end

-- (D7) most wins first (then who came first); top 4 + you: your row replaces the 5th when you are further down
function HudCorner.shown(entries: { RosterEntry }, rows: number?): { RosterEntry }
	local n = rows or 5
	local sorted = table.clone(entries)
	local order: { [RosterEntry]: number } = {}
	for i, e in entries do
		order[e] = e.Order or i -- no Order: the list's own order
	end
	table.sort(sorted, function(a: RosterEntry, b: RosterEntry): boolean
		if a.Wins ~= b.Wins then
			return a.Wins > b.Wins
		end
		return order[a] < order[b]
	end)
	local top: { RosterEntry } = {}
	local youIn = false
	for i = 1, math.min(n, #sorted) do
		top[i] = sorted[i]
		youIn = youIn or sorted[i].You
	end
	if not youIn and #top >= n then
		for i = n + 1, #sorted do
			if sorted[i].You then
				top[n] = sorted[i]
				break
			end
		end
	end
	return top
end

-- ------------------------------------------------------------------ instances
local SCREEN: Rect = { X = DW / 2, Y = 540, W = DW, H = 1080 }

-- a GuiObject's box in design px, from its parent's box (Scale units; template parts carry no offsets)
local function rectIn(inst: GuiObject, parent: Rect): Rect
	local w = inst.Size.X.Scale * parent.W
	local h = inst.Size.Y.Scale * parent.H
	local left = parent.X - parent.W / 2 + inst.Position.X.Scale * parent.W - inst.AnchorPoint.X * w
	local top = parent.Y - parent.H / 2 + inst.Position.Y.Scale * parent.H - inst.AnchorPoint.Y * h
	return { X = left + w / 2, Y = top + h / 2, W = w, H = h }
end

-- writes a box (design px, centre anchored) into a part placed inside `parent` (design px); only changed values
local function place(inst: GuiObject, parent: Rect, r: Rect, rotation: number?)
	local pw, ph = math.max(parent.W, 1e-6), math.max(parent.H, 1e-6)
	local pos = UDim2.fromScale((r.X - parent.X + parent.W / 2) / pw, (r.Y - parent.Y + parent.H / 2) / ph)
	local size = UDim2.fromScale(math.max(r.W, 0) / pw, math.max(r.H, 0) / ph)
	if inst.AnchorPoint ~= HALF then
		inst.AnchorPoint = HALF
	end
	if inst.Position ~= pos then
		inst.Position = pos
	end
	if inst.Size ~= size then
		inst.Size = size
	end
	local rot = rotation or 0
	if math.abs(inst.Rotation - rot) > 1e-3 then
		inst.Rotation = rot
	end
end

-- a box scaled by q about a pivot, then moved
local function moved(r: Rect, pivotX: number, pivotY: number, q: number, dx: number, dy: number): Rect
	return { X = pivotX + (r.X - pivotX) * q + dx, Y = pivotY + (r.Y - pivotY) * q + dy, W = r.W * q, H = r.H * q }
end

local function show(inst: GuiObject?, on: boolean)
	if inst ~= nil and inst.Visible ~= on then
		inst.Visible = on
	end
end

-- the transparencies a fade drives, recorded from the template at rest
local function capture(root: Instance, deep: boolean, skip: { [Instance]: boolean }?): { Entry }
	local list: { Entry } = {}
	local function add(item: Instance)
		if skip ~= nil and skip[item] then
			return
		end
		if item:IsA("GuiObject") then
			table.insert(list, { Inst = item, Prop = "BackgroundTransparency", Base = item.BackgroundTransparency })
			if item:IsA("TextLabel") or item:IsA("TextButton") or item:IsA("TextBox") then
				table.insert(list, { Inst = item, Prop = "TextTransparency", Base = (item :: any).TextTransparency })
			elseif item:IsA("ImageLabel") or item:IsA("ImageButton") then
				table.insert(list, { Inst = item, Prop = "ImageTransparency", Base = (item :: any).ImageTransparency })
			end
		elseif item:IsA("UIStroke") then
			table.insert(list, { Inst = item, Prop = "Transparency", Base = item.Transparency })
		elseif item.ClassName == "UIShadow" then
			local ok, value = pcall(function(): any
				return (item :: any).Transparency
			end)
			if ok and type(value) == "number" then
				table.insert(list, { Inst = item, Prop = "Transparency", Base = value })
			end
		end
	end
	add(root)
	if deep then
		for _, d in root:GetDescendants() do
			add(d)
		end
	end
	return list
end

local function findGui(parent: Instance?, name: string): any
	if parent == nil then
		return nil
	end
	local found = parent:FindFirstChild(name)
	return if found ~= nil and found:IsA("GuiObject") then found else nil
end

local function setText(label: Instance?, text: string)
	if label ~= nil and (label:IsA("TextLabel") or label:IsA("TextButton")) and (label :: any).Text ~= text then
		(label :: any).Text = text
	end
end

local function setColor(label: Instance?, color: Color3)
	if label ~= nil and (label:IsA("TextLabel") or label:IsA("TextButton")) and (label :: any).TextColor3 ~= color then
		(label :: any).TextColor3 = color
	end
end

local function setSlice(image: Instance, scale: number)
	if image:IsA("ImageLabel") or image:IsA("ImageButton") then
		local value = math.max(scale, 0.01)
		if math.abs((image :: any).SliceScale - value) > 1e-3 then
			(image :: any).SliceScale = value
		end
	end
end

local function roundCorners(inst: GuiObject?)
	if inst == nil then
		return
	end
	local corner = inst:FindFirstChildOfClass("UICorner")
	if corner ~= nil then
		corner.CornerRadius = UDim.new(0.5, 0) -- round at any size (the template's offset radius isn't rescaled)
	end
end

-- UiScreens.Transitions (the screens' show / hide fades), found as Final.Coins finds it; nil in a bare copy
local function transitionsModule(): any
	local controllers = script:FindFirstAncestor("Controllers")
	local uiScreens = if controllers ~= nil then controllers:FindFirstChild("UiScreens") else nil
	local module = if uiScreens ~= nil then uiScreens:FindFirstChild("Transitions") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, value = pcall(require, module)
	return if ok and type(value) == "table" and type((value :: any).IsRunning) == "function" then value else nil
end

-- ------------------------------------------------------------------ the corner
function HudCorner.new(screen: GuiObject, ctx: any?): any
	local c: any = if type(ctx) == "table" then ctx else {}
	local actions: any = if type(c.Actions) == "table" then c.Actions else {}
	local live = c.Players ~= false and RunService:IsRunning()
	local gui = screen:FindFirstAncestorWhichIsA("LayerCollector")
	local transitions = transitionsModule()
	local self: any = { Design = HudCorner.Design }
	local connections: { RBXScriptConnection } = {}
	local runtime: { Instance } = {}
	local restore: { () -> () } = {} -- puts the template's own look back on Destroy
	local now = 0 -- the latest clock value handed in; events between steps use it
	local stepped = false
	local lastStepClock = NEVER
	local fadingNow = false
	local destroyed = false
	local lastPress: string? = nil -- "<key>:<what it did>" (Inspect)
	local lastResult: string? = nil -- what the latest top bar press did (the _press hook)

	local function switch(name: string, default: any): any
		local value = if gui ~= nil then gui:GetAttribute(name) else nil
		if value == nil then
			return default
		end
		return value
	end

	local function mark(inst: any): any
		inst:SetAttribute(HudCorner.Attribute, true)
		inst.Archivable = false
		table.insert(runtime, inst)
		return inst
	end

	local function unmark(inst: Instance)
		local index = table.find(runtime, inst)
		if index ~= nil then
			table.remove(runtime, index)
		end
		inst:Destroy()
	end

	local function reduced(): boolean
		local ok, value = pcall(UiFx.IsReducedMotion)
		return ok and value == true
	end

	-- a label's text width in design px: Roblox's own TextBounds once it has drawn this text at this size (small sizes
	-- round each glyph, ~1 px wider than the table), the measured table until then and in specs (nothing draws there)
	local function widthOf(item: any, label: Instance?, text: string, sizePx: number, px: number, font: string?): number
		local w = HudCorner.textWidth(text, sizePx, font) / px
		local key = text .. "|" .. sizePx
		if item.Seen == key then
			item.Frames += 1
			local rendered = if label ~= nil then (label :: any).TextBounds.X else 0
			if item.Frames >= 1 and rendered > 0 then
				w = rendered / px
			end
		else
			item.Seen, item.Frames = key, 0
		end
		return w
	end

	local function fade(list: { Entry }, alpha: number)
		if fadingNow then
			return
		end
		for _, e in list do
			local v = 1 - (1 - e.Base) * alpha
			local inst: any = e.Inst
			if math.abs(inst[e.Prop] - v) > 0.002 then
				inst[e.Prop] = v
			end
		end
	end

	-- the selection look is the hover look (no ring, no default outline)
	local blank = mark(Instance.new("Frame"))
	blank.Name = "CornerSelection"
	blank.BackgroundTransparency = 1
	blank.Size = UDim2.fromScale(0, 0)

	local function wire(button: GuiButton, sound: string?, onPress: () -> (), onState: ((string) -> ())?): any
		for _, d in button:GetChildren() do
			if d.Name == "UiFxHitArea" then
				d:Destroy()
			end
		end
		local handle = UiFx.Button(button, {
			HoverScale = 1,
			PressScale = 1,
			SelectionRing = false,
			MinTouchSize = 0, -- the corner sizes its own touch targets
			Sound = sound :: any,
		})
		button.SelectionImageObject = blank
		table.insert(connections, handle.Activated:Connect(onPress))
		if onState ~= nil then
			table.insert(connections, handle.StateChanged:Connect(onState))
		end
		return handle
	end

	-- ------------------------------------------------------------------ layout state
	local statusFrame: GuiObject? = findGui(screen, "Status")
	local playersFrame: GuiObject? = findGui(screen, "Players")
	local topFrame: GuiObject? = findGui(screen, "TopBar")
	local lay = {
		Device = "PC",
		Spec = HudCorner.Devices.PC,
		View = Vector2.new(1920, 1080),
		Unit = 1,
		Safe = 0,
		Factor = 1,
		K = { Status = 1, Players = 1, TopBar = 1 } :: { [string]: number }, -- each section's factor (what is drawn)
		Base = { Status = 1, Players = 1, TopBar = 1 } :: { [string]: number }, -- device x LayoutInfo.Factor
		Applied = { Status = 1, Players = 1, TopBar = 1 } :: { [string]: number }, -- the UIScale each section carries
		UiScale = 1, -- LayoutInfo.UiScale (reported only: LayoutInfo.Factor carries it)
		Step = 32,
		Touch = false,
		Compact = false,
		Sizes = { Players = 1, TopBar = 1, Status = 1 } :: { [string]: number }, -- (2026-11-03) the gui size switches as read
		Text = 1, -- (2026-11-03) gui PlayersTextSize: the list's texts inside their rows
		Need = 24, -- how far the list drops while a name shows (players design px)
		Rest = 0, -- (2026-11-03) how far it sits down at rest, clear of a bigger top bar (players design px)
		Align = "Figma", -- (2026-11-03) gui TopBarAlign as used: "Leaderboard" = the top bar grows from the list's right edge
		AlignX = LB_RIGHT, -- that edge (players design px; the header's right edge)
		Hit = Vector2.new(32, 34), -- the top bar buttons' boxes (top bar design px)
		ArrowHit = 0,
		Laid = false,
	}
	local motion = { OpenAt = nil :: number?, QuickAt = NEVER, ExitAt = nil :: number?, LandAt = NEVER, StAt = NEVER, PlAt = NEVER }
	local focus = newVal(0)
	local drop = newVal(0) -- players design px

	-- design px -> screen px of a point in a section (after Layout)
	local function toPx(section: string, x: number, y: number): Vector2
		local k = lay.K[section] or 1
		local cornerX = lay.View.X * (1 - lay.Safe)
		local cornerY = lay.View.Y * lay.Safe
		if section == "TopBar" and lay.Align == "Leaderboard" then
			-- (2026-11-03) about the leaderboard's right edge (where the list's size puts it), not the corner: only x
			local edge = lay.AlignX
			local anchorX = cornerX + (edge - DW) * lay.Unit * (lay.K.Players or 1)
			return Vector2.new(anchorX + (x - edge) * lay.Unit * k, cornerY + y * lay.Unit * k)
		end
		return Vector2.new(cornerX + (x - DW) * lay.Unit * k, cornerY + y * lay.Unit * k)
	end

	-- screen px -> design x in a section that grows from the corner (Status, Players)
	local function designX(section: string, px: number): number
		local k = lay.K[section] or 1
		return DW + (px - lay.View.X * (1 - lay.Safe)) / math.max(lay.Unit * k, 1e-6)
	end

	-- ------------------------------------------------------------------ the top bar (T1–T5)
	type Kid = { Inst: GuiObject, DX: number, DY: number, W: number, H: number, Rot: number }
	type Button = {
		Key: string,
		Slot: number,
		Inst: GuiButton,
		Kids: { Kid },
		Hover: GuiObject?,
		HoverFade: { Entry },
		Fade: { Entry },
		Hv: Val,
		PressAt: number,
		ShakeAt: number,
		Hot: boolean,
		HotSeq: number,
		Suppressed: boolean,
		Shown: boolean,
		Alpha: number,
		Scale: number,
		Rot: number,
		X: number,
	}
	local top: any = nil
	local buttons: { [string]: Button } = {}
	local hotSeq = 0
	local tb = { Open = false, At = NEVER, CloseAt = nil :: number? }
	local tip = { Key = nil :: string?, A = newVal(0), X = newVal(TB_X0), SoonKey = nil :: string?, SoonAt = NEVER, TapUntil = nil :: number?, Text = "" }

	local function xi(i: number): number
		return TB_X0 - i * lay.Step
	end

	local function progress(t: number): number
		if reduced() then
			return if tb.Open then 1 else 0
		end
		return Motion.progress(tb.Open, tb.At, tb.CloseAt, t)
	end

	local function xOf(key: string, t: number): number
		local b = buttons[key]
		if b == nil then
			return TB_X0
		end
		if key == "Settings" then
			return lerp(xi(0), xi(1), progress(t))
		end
		return xi(b.Slot)
	end

	local function labelOf(key: string): string
		if key == "Settings" and not tb.Open then
			return HudCorner.GearLabel
		end
		return HudCorner.Labels[key] or key
	end

	-- (T1) hover / select: the grey circle, the name pill dropping under the button, the list moving down
	local function hover(key: string?, t: number, force: boolean?)
		if key == tip.Key and not force then
			return
		end
		local quick = reduced()
		for k, b in buttons do
			if k == key then
				tween(b.Hv, 1, if quick then 0 else 0.08, outCubic, t)
			else
				tween(b.Hv, 0, if quick then 0 else 0.1, outCubic, t)
			end
		end
		tip.Key = key
		tip.TapUntil = nil
		if key ~= nil then
			if tip.A.To < 0.5 or quick then
				setVal(tip.X, xOf(key, t))
			else
				tween(tip.X, xOf(key, t), 0.1, outCubic, t)
			end
			tween(tip.A, 1, if quick then 0 else 0.12, outCubic, t)
			tween(drop, lay.Need, if quick then 0 else 0.16, outCubic, t)
		else
			tween(tip.A, 0, if quick then 0 else 0.1, inCubic, t)
			tween(drop, lay.Rest, if quick then 0 else 0.18, outCubic, t, if quick then 0 else 0.08)
		end
	end

	-- buttons hot under the pointer when the bar changes shape stay quiet until the pointer moves onto them again
	local function quieten()
		for _, b in buttons do
			if b.Hot then
				b.Suppressed = true
			end
		end
	end

	local function selectIf(from: GuiObject?, to: GuiObject?)
		if not live or from == nil or to == nil then
			return
		end
		pcall(function()
			if GuiService.SelectedObject == from then
				GuiService.SelectedObject = to
			end
		end)
	end

	local function openBar(t: number)
		if tb.Open then
			return
		end
		tb.Open, tb.At, tb.CloseAt = true, t, nil
		quieten()
		hover(nil, t) -- the pointer is over the X now
	end

	local function closeBar(t: number)
		if not tb.Open then
			return
		end
		tb.Open, tb.CloseAt = false, t
		quieten()
	end

	-- (T2–T4, D22) a press on a top bar button; returns what it did
	local function pressTop(key: string): string?
		local b = buttons[key]
		if b == nil or not b.Shown or destroyed then
			return nil
		end
		local t = now
		b.PressAt = t
		local result: string
		if key == "Settings" and not tb.Open then
			openBar(t + 0.02)
			local close = buttons.Close
			selectIf(b.Inst, if close ~= nil then close.Inst else nil)
			result = "open"
		elseif key == "Close" then
			closeBar(t + 0.02)
			hover(nil, t + 0.02)
			local gear = buttons.Settings
			selectIf(b.Inst, if gear ~= nil then gear.Inst else nil)
			result = "close"
		elseif key == "Settings" then
			if type(actions.Settings) == "function" then
				actions.Settings()
			end
			result = "settings"
		elseif key == "News" and HudCorner.openRoute(actions, HudCorner.NewsRoute) then
			-- (2026-11-11, Update List D1 / D2) the Update List opens (its SPAWN wipe); without the route: Soon! below
			result = "route"
		else
			-- not built yet: the button shakes and its own pill reads "Soon!" (a bubble below would sit on the list)
			b.ShakeAt = t
			tip.SoonKey, tip.SoonAt = key, t + 0.05
			if lay.Touch or not b.Hot then
				hover(key, t, true)
				tip.TapUntil = t + HudCorner.TapShow
			end
			result = "soon"
		end
		lastPress = key .. ":" .. result
		lastResult = result
		return result
	end

	local function setHot(key: string, hot: boolean)
		local b = buttons[key]
		if b == nil then
			return
		end
		if hot then
			if not b.Hot then
				hotSeq += 1
				b.HotSeq = hotSeq
			end
			b.Hot = true
		else
			b.Hot = false
		end
		b.Suppressed = false
	end

	if topFrame ~= nil then
		local rect = rectIn(topFrame, SCREEN)
		local pill: GuiObject? = findGui(topFrame, "Pill")
		local tipFrame: GuiObject? = findGui(topFrame, "Tip")
		top = { Frame = topFrame, Rect = rect, Pill = pill, PillFade = if pill ~= nil then capture(pill, true) else {} }
		roundCorners(pill)
		for slot, key in HudCorner.Keys do
			local inst = topFrame:FindFirstChild(key .. "Btn")
			if inst == nil or not inst:IsA("GuiButton") then
				continue
			end
			local button = inst :: GuiButton
			local bRect = rectIn(button, rect)
			local kids: { Kid } = {}
			local hoverInst: GuiObject? = findGui(button, "Hover")
			if hoverInst ~= nil then
				-- the template hides its circles (Visible false); the corner shows them by transparency
				local base = hoverInst:GetAttribute("HoverTransparency")
				if type(base) == "number" then
					hoverInst.BackgroundTransparency = base
				end
				hoverInst.Visible = true
				table.insert(restore, function()
					hoverInst.Visible = false
				end)
			end
			if button:IsA("TextButton") and button.Text ~= "" then
				-- the X is the button's own text: a glyph label above a hover circle (a child would cover the text); the
				-- glyph keeps the template's text height (its box minus the UIPadding, which leaves while bound so the
				-- box can be the touch target)
				local glyphH = CLOSE_TEXT
				local padding = button:FindFirstChildOfClass("UIPadding")
				if padding ~= nil then
					glyphH = bRect.H * (1 - padding.PaddingTop.Scale - padding.PaddingBottom.Scale)
					padding.Parent = nil
					table.insert(restore, function()
						padding.Parent = button
					end)
				end
				local glyph = mark(Instance.new("TextLabel"))
				glyph.Name = "Glyph"
				glyph.BackgroundTransparency = 1
				glyph.Text = button.Text
				glyph.FontFace = button.FontFace
				glyph.TextColor3 = button.TextColor3
				glyph.TextScaled = true
				glyph.ZIndex = button.ZIndex + 2
				glyph.AnchorPoint = HALF
				glyph.Parent = button
				local textBase = button.TextTransparency
				button.TextTransparency = 1
				table.insert(restore, function()
					button.TextTransparency = textBase
				end)
				table.insert(kids, { Inst = glyph, DX = 0, DY = 0, W = math.max(bRect.W, HOVER_SIZE), H = glyphH, Rot = 0 })
			end
			if hoverInst == nil then
				local made = mark(Instance.new("Frame"))
				made.Name = "Hover"
				made.BackgroundColor3 = HudCorner.Colors.Hover
				made.BackgroundTransparency = 0.25
				made.BorderSizePixel = 0
				made.ZIndex = button.ZIndex + 1
				made.AnchorPoint = HALF
				local corner = Instance.new("UICorner")
				corner.CornerRadius = UDim.new(0.5, 0)
				corner.Parent = made
				made.Parent = button
				hoverInst = made
				table.insert(kids, { Inst = made, DX = 0, DY = 0, W = HOVER_SIZE, H = HOVER_SIZE, Rot = 0 })
			end
			roundCorners(hoverInst)
			for _, kid in button:GetChildren() do
				if kid:IsA("GuiObject") and kid:GetAttribute(HudCorner.Attribute) ~= true then
					local r = rectIn(kid, bRect)
					local w, h = r.W, r.H
					if kid == hoverInst then
						w, h = HOVER_SIZE, HOVER_SIZE
					end
					table.insert(kids, { Inst = kid, DX = r.X - bRect.X, DY = r.Y - bRect.Y, W = w, H = h, Rot = kid.Rotation })
				end
			end
			local hoverFade = if hoverInst ~= nil then capture(hoverInst, true) else {}
			local skip: { [Instance]: boolean } = {}
			if hoverInst ~= nil then
				skip[hoverInst] = true
				for _, d in hoverInst:GetDescendants() do
					skip[d] = true
				end
			end
			skip[button] = true -- the box itself stays see-through (its glyph / icon carry the look)
			local b: Button = {
				Key = key,
				Slot = slot - 1,
				Inst = button,
				Kids = kids,
				Hover = hoverInst,
				HoverFade = hoverFade,
				Fade = capture(button, true, skip),
				Hv = newVal(0),
				PressAt = NEVER,
				ShakeAt = NEVER,
				Hot = false,
				HotSeq = 0,
				Suppressed = false,
				Shown = key == "Settings",
				Alpha = if key == "Settings" then 1 else 0,
				Scale = 1,
				Rot = 0,
				X = TB_X0,
			}
			buttons[key] = b
			local sound = if key == "Close" then UiFx.Sounds.Close elseif key == "Settings" then UiFx.Sounds.Click else UiFx.Sounds.Error
			wire(button, sound, function()
				pressTop(key)
			end, function(visual: string)
				setHot(key, visual == "Hot" or visual == "Pressed")
			end)
		end
		-- the pad walks the open bar right to left (◀) and back (▶)
		for slot = 0, 4 do
			local here = buttons[HudCorner.Keys[slot + 1]]
			local nextOne = buttons[HudCorner.Keys[slot + 2]]
			if here ~= nil and nextOne ~= nil then
				(here.Inst :: any).NextSelectionLeft = nextOne.Inst;
				(nextOne.Inst :: any).NextSelectionRight = here.Inst
			end
		end
		if tipFrame ~= nil then
			local tRect = rectIn(tipFrame, rect)
			local pointer: GuiObject? = findGui(tipFrame, "Pointer")
			local tipPill: GuiObject? = findGui(tipFrame, "Pill")
			local label: GuiObject? = findGui(tipFrame, "Label")
			roundCorners(tipPill)
			local labelH = TIP_LABEL_H
			if label ~= nil then
				labelH = rectIn(label, tRect).H
				if label:IsA("TextLabel") then
					label.TextScaled = true
					label.TextXAlignment = Enum.TextXAlignment.Center
				end
			end
			local pointerSize = if pointer ~= nil then Vector2.new(rectIn(pointer, tRect).W, rectIn(pointer, tRect).H) else TIP_POINTER
			top.Tip = {
				Frame = tipFrame,
				Pointer = pointer,
				Pill = tipPill,
				Label = label,
				LabelH = if labelH > 0 then labelH else TIP_LABEL_H,
				PointerSize = pointerSize,
				-- how far the pointer's box sits right of its apex, so the apex points at the button
				ApexDX = (0.5 - (function(): number
					local apex = if pointer ~= nil then pointer:GetAttribute("ApexX") else nil
					if type(apex) == "number" then
						return math.clamp(apex, 0, 1)
					end
					return if pointer ~= nil and pointer:IsA("ImageLabel") and pointer.Image == POINTER_ART then POINTER_APEX else 0.5
				end)()) * pointerSize.X,
				Fade = capture(tipFrame, true),
			}
			show(tipFrame, false)
		end
	end

	-- ------------------------------------------------------------------ the status line (M13, D9–D12)
	local stats = { Ping = nil :: number?, Fps = nil :: number?, Region = nil :: string?, Version = nil :: any, Country = nil :: string? }
	local fpsWindow = { Frames = 0, Time = 0 }
	local pingAt = NEVER
	local status: any = nil
	if statusFrame ~= nil then
		local rect = rectIn(statusFrame, SCREEN)
		local style = switch("StatusStyle", "Figma")
		local look = HudCorner.StatusLooks[style] or HudCorner.StatusLooks.Figma
		status = { Frame = statusFrame, Rect = rect, Items = {}, Look = look, Style = if HudCorner.StatusLooks[style] then style else "Figma" }
		for _, name in { "Region", "Ping", "Fps", "Version" } do
			local label = findGui(statusFrame, name)
			if label == nil or not label:IsA("TextLabel") then
				continue
			end
			local r = rectIn(label, rect)
			label.TextScaled = true
			label.TextXAlignment = Enum.TextXAlignment.Right
			local base = if name == "Fps" then look.Fps else look.Base
			label.TextTransparency = base -- at bind, before any fade records it
			-- glyph-centred on the bar's line (Montserrat's digits sit 0.7 % of the box below its centre: left out); the
			-- template keeps Figma's current spot, which the link replaces
			local item: any = { Name = name, Inst = label, H = r.H, DY = 0, Base = base }
			if look.Shadow then
				local shadow = mark(label:Clone())
				shadow.Name = name .. "Shadow"
				for _, d in shadow:GetChildren() do
					d:Destroy()
				end
				shadow.TextColor3 = HudCorner.Colors.Shadow
				shadow.TextTransparency = 0.4
				shadow.ZIndex = label.ZIndex - 1
				shadow.Parent = statusFrame
				item.Shadow = shadow
			end
			status.Items[name] = item
		end
		local pin = findGui(statusFrame, "Pin")
		if pin ~= nil then
			local r = rectIn(pin, rect)
			if pin:IsA("ImageLabel") then
				pin.ImageTransparency = look.Base
			end
			status.Pin = { Inst = pin, W = r.W, H = r.H, Art = math.min(r.W, PIN_ART), DY = PIN_DY, Base = look.Base }
		end
	end

	-- ------------------------------------------------------------------ the players list (M12, D7, D8)
	type Row = {
		Key: string,
		Frame: Frame,
		Name: TextLabel?,
		Wins: TextLabel?,
		From: number,
		To: number,
		At: number,
		InAt: number,
		OutAt: number?,
		You: boolean,
		WinsShown: number,
		StampAt: number,
		Fade: { Entry },
	}
	local roster: { RosterEntry } = {}
	local rosterDirty = false
	local players: any = nil
	if playersFrame ~= nil then
		local rect = rectIn(playersFrame, SCREEN)
		local header: GuiObject? = findGui(playersFrame, "Header")
		local hRect = if header ~= nil then rectIn(header, rect) else nil
		local title: GuiObject? = findGui(header, "Title")
		local trophy: GuiObject? = findGui(header, "Trophy")
		local titleInfo: any = nil
		if header ~= nil and title ~= nil and hRect ~= nil then
			local r = rectIn(title, hRect)
			local left = r.X - r.W / 2
			local right = if trophy ~= nil then rectIn(trophy, hRect).X - rectIn(trophy, hRect).W / 2 - 4 else r.X + r.W / 2
			if title:IsA("TextLabel") then
				title.TextXAlignment = Enum.TextXAlignment.Left
				title.TextScaled = true
			end
			titleInfo = { Inst = title, Left = left, W = math.max(right - left, r.W), Y = r.Y, H = r.H }
		end
		local slots: { any } = {}
		local slotCy: { number } = {}
		local nameSource: TextLabel? = nil
		local winsSource: TextLabel? = nil
		local nameLeft, nameH, winsCx, winsH = NAME_X, 17.3, WINS_X, 17.3
		for i = 1, 5 do
			local slot: GuiObject? = findGui(playersFrame, "Slot" .. i)
			if slot == nil then
				slotCy[i] = SLOT_CY[i]
				continue
			end
			local sRect = rectIn(slot, rect)
			local name = slot:FindFirstChild("PlayerName")
			local wins = slot:FindFirstChild("Wins")
			local skip: { [Instance]: boolean } = {}
			for _, text in { name, wins } do
				if text ~= nil and text:IsA("GuiObject") then
					local was = text.Visible
					text.Visible = false -- the rows are runtime copies that glide between slots
					table.insert(restore, function()
						text.Visible = was
					end)
					skip[text] = true
					for _, d in text:GetDescendants() do
						skip[d] = true
					end
				end
			end
			-- every bar shows (the template hides the sample "you" row's): the corner fades the one under your bar
			local bar: GuiObject? = findGui(slot, "Bar")
			local barH, sliceH = 0, nil
			if bar ~= nil then
				local wasBar = bar.Visible
				bar.Visible = true
				table.insert(restore, function()
					bar.Visible = wasBar
				end)
				barH = rectIn(bar, sRect).H
				local attribute = bar:GetAttribute("SliceHeight")
				if bar:IsA("ImageLabel") and bar.ScaleType == Enum.ScaleType.Slice and type(attribute) == "number" and attribute > 0 then
					sliceH = attribute
				end
			end
			if name ~= nil and name:IsA("TextLabel") then
				local r = rectIn(name, sRect)
				slotCy[i] = r.Y
				if i == 1 then
					nameSource, nameLeft, nameH = name, r.X - r.W / 2, r.H
				end
			else
				slotCy[i] = SLOT_CY[i]
			end
			if i == 1 and wins ~= nil and wins:IsA("TextLabel") then
				local r = rectIn(wins, sRect)
				winsSource, winsCx, winsH = wins, r.X, r.H
			end
			slots[i] = { Inst = slot, Rect = sRect, Fade = capture(slot, true, skip), Bar = bar, BarH = barH, SliceH = sliceH }
		end
		local youBar: GuiObject? = findGui(playersFrame, "YouBar")
		local youInfo: any = nil
		if youBar ~= nil then
			local r = rectIn(youBar, rect)
			local nearest, best = 3, math.huge
			for i, cy in slotCy do
				if math.abs(cy - r.Y) < best then
					nearest, best = i, math.abs(cy - r.Y)
				end
			end
			local attribute = youBar:GetAttribute("SliceHeight")
			local sliced = youBar:IsA("ImageLabel") and youBar.ScaleType == Enum.ScaleType.Slice and type(attribute) == "number" and attribute > 0
			youInfo = { Inst = youBar, Rect = r, Off = r.Y - slotCy[nearest], Fade = capture(youBar, true), SliceH = if sliced then attribute else nil }
		end
		local arrow: GuiObject? = findGui(playersFrame, "Arrow")
		local arrowInfo: any = nil
		if arrow ~= nil then
			arrowInfo = { Inst = arrow, Rect = rectIn(arrow, rect), Fade = capture(arrow, true), Rot = arrow.Rotation }
		end
		local nameRight = winsCx - WINS_W / 2 - 4
		if trophy ~= nil and hRect ~= nil then
			local tr = rectIn(trophy, hRect)
			nameRight = math.min(nameRight, tr.X - tr.W / 2 - 2)
		end
		-- the runtime rows draw above every part of the list (the slot bars and your white bar)
		local rowZ = 1
		for _, part in playersFrame:GetChildren() do
			if part:IsA("GuiObject") then
				rowZ = math.max(rowZ, part.ZIndex + 1)
			end
		end
		players = {
			RowZ = rowZ,
			Frame = playersFrame,
			Rect = rect,
			Header = header,
			HeaderRect = hRect,
			HeaderFade = if header ~= nil then capture(header, true) else {},
			Title = titleInfo,
			Slots = slots,
			SlotCy = slotCy,
			You = youInfo,
			Arrow = arrowInfo,
			NameSource = nameSource,
			WinsSource = winsSource,
			NameLeft = nameLeft,
			NameRight = math.max(nameRight, nameLeft + 40),
			NameH = nameH,
			WinsCx = winsCx,
			WinsH = winsH,
			Rows = {} :: { [string]: Row },
			Count = nil :: number?,
			CountAt = NEVER,
			YouSlot = nil :: any,
			Out = newVal(0),
			OutSet = false,
			Max = 0,
			-- the row text colours (the template's Players attributes RowText / YouText, else white / #141418)
			RowText = if typeof(playersFrame:GetAttribute("RowText")) == "Color3" then playersFrame:GetAttribute("RowText") else HudCorner.Colors.White,
			YouText = if typeof(playersFrame:GetAttribute("YouText")) == "Color3" then playersFrame:GetAttribute("YouText") else HudCorner.Colors.YouText,
		}
	end

	local function rowSlot(row: Row, t: number): number
		if row.At == NEVER or reduced() then
			return row.To
		end
		return lerp(row.From, row.To, outCubic(u01(t - row.At, 0.38)))
	end

	local function youSlotAt(t: number): number?
		local y = players and players.YouSlot
		if y == nil then
			return nil
		end
		if y.At == NEVER or reduced() then
			return y.To
		end
		return lerp(y.From, y.To, inOutSine(u01(t - y.At, 0.42)))
	end

	local function slotCyAt(s: number): number
		local cys = players.SlotCy
		local i = math.clamp(math.floor(s), 0, 3)
		local f = s - i
		return lerp(cys[i + 1], cys[math.min(i + 2, 5)], f)
	end

	local function newRow(entry: RosterEntry): Row
		local frame = mark(Instance.new("Frame"))
		frame.Name = "Row_" .. entry.Key
		frame.BackgroundTransparency = 1
		frame.AnchorPoint = HALF
		frame.ZIndex = players.RowZ
		local name: TextLabel? = nil
		local wins: TextLabel? = nil
		if players.NameSource ~= nil then
			name = players.NameSource:Clone()
		else
			local made = Instance.new("TextLabel")
			made.BackgroundTransparency = 1
			made.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
			made.TextScaled = true
			made.TextColor3 = HudCorner.Colors.White
			name = made
		end
		if players.WinsSource ~= nil then
			wins = players.WinsSource:Clone()
		else
			local made = Instance.new("TextLabel")
			made.BackgroundTransparency = 1
			made.FontFace = Font.fromEnum(Enum.Font.FredokaOne)
			made.TextScaled = true
			made.TextColor3 = HudCorner.Colors.White
			wins = made
		end
		for _, label in { name :: TextLabel, wins :: TextLabel } do
			label.Visible = true
			label.AnchorPoint = HALF
			label.Rotation = 0
		end
		local nameLabel = name :: TextLabel
		nameLabel.Name = "PlayerName"
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.TextTransparency = 0
		nameLabel.Parent = frame
		local winsLabel = wins :: TextLabel
		winsLabel.Name = "Wins"
		winsLabel.TextXAlignment = Enum.TextXAlignment.Center
		winsLabel.TextTransparency = 0
		winsLabel.Parent = frame
		frame.Parent = players.Frame
		local row: Row = {
			Key = entry.Key,
			Frame = frame,
			Name = nameLabel,
			Wins = winsLabel,
			From = 0,
			To = 0,
			At = NEVER,
			InAt = NEVER,
			OutAt = nil,
			You = entry.You,
			WinsShown = entry.Wins,
			StampAt = NEVER,
			Fade = {},
		}
		row.Fade = capture(frame, true)
		return row
	end

	-- (M12) who shows where; rows glide, join, leave; the count punches; your bar follows you
	local function layoutRoster(t: number, instant: boolean)
		if players == nil then
			return
		end
		rosterDirty = false
		local shownList = HudCorner.shown(roster, 5)
		local count = #roster
		if players.Count ~= count then
			if players.Count ~= nil and not instant then
				players.CountAt = t
			end
			players.Count = count
		end
		local wanted: { [string]: boolean } = {}
		local youSlot: number? = nil
		for index, entry in shownList do
			local slot = index - 1
			wanted[entry.Key] = true
			local row: Row? = players.Rows[entry.Key]
			if row == nil then
				local made = newRow(entry)
				made.From, made.To, made.At = slot, slot, NEVER
				made.InAt = if instant then NEVER else t
				players.Rows[entry.Key] = made
				row = made
			else
				local r = row :: Row
				if r.OutAt ~= nil then
					r.OutAt = nil
					r.InAt = t
				end
				if r.To ~= slot then
					r.From = rowSlot(r, t)
					r.To = slot
					r.At = if instant then NEVER else t
				end
				if r.WinsShown ~= entry.Wins then
					r.WinsShown = entry.Wins
					r.StampAt = if instant then NEVER else t
				end
			end
			local r = row :: Row
			r.You = entry.You
			setText(r.Name, entry.Name)
			setText(r.Wins, tostring(entry.Wins))
			if entry.You then
				youSlot = slot
			end
		end
		if youSlot == nil then
			players.YouSlot = nil
		elseif players.YouSlot == nil or players.YouSlot.To ~= youSlot then
			local from = youSlotAt(t)
			players.YouSlot = { From = from or youSlot, To = youSlot, At = if instant or from == nil then NEVER else t }
		end
		for key, row in players.Rows do
			if not wanted[key] and row.OutAt == nil then
				row.OutAt = if instant then t - 1 else t
			end
		end
	end

	local function setRoster(entries: { RosterEntry })
		local list: { RosterEntry } = {}
		for i, e in entries do
			if type(e) == "table" and e.Key ~= nil then
				table.insert(list, {
					Key = tostring(e.Key),
					Name = if type(e.Name) == "string" then e.Name else tostring(e.Key),
					Wins = finite(e.Wins) or 0,
					You = e.You == true,
					Order = finite(e.Order) or i,
				})
			end
		end
		roster = list
		rosterDirty = true
		if not stepped then
			layoutRoster(now, true)
		end
	end

	-- live: everyone in the server and their Wins attribute (as the 10-12 Hud's watcher)
	local joinOrder: { [Player]: number } = {}
	local joinCount = 0
	local watched: { [Player]: RBXScriptConnection } = {}
	local function readPlayers()
		local list: { RosterEntry } = {}
		local me = Players.LocalPlayer
		for _, player in Players:GetPlayers() do
			if joinOrder[player] == nil then
				joinCount += 1
				joinOrder[player] = joinCount
			end
			local wins = player:GetAttribute(WINS)
			table.insert(list, {
				Key = tostring(player.UserId),
				Name = if player.DisplayName ~= "" then player.DisplayName else player.Name,
				Wins = finite(wins) or 0,
				You = player == me,
				Order = joinOrder[player],
			})
		end
		setRoster(list)
	end
	local function watch(player: Player)
		if watched[player] == nil then
			watched[player] = player:GetAttributeChangedSignal(WINS):Connect(readPlayers)
		end
	end

	-- ------------------------------------------------------------------ toggles
	local function toggleList(t: number)
		if players == nil then
			return
		end
		local goingOut = players.Out.To < 0.5
		if reduced() then
			setVal(players.Out, if goingOut then 1 else 0)
		else
			tween(players.Out, if goingOut then 1 else 0, 0.42, if goingOut then inOutCubic else outCubic, t)
		end
		HudCorner.Session.ListOut = goingOut
		lastPress = "Arrow:" .. (if goingOut then "out" else "in")
	end

	if players ~= nil and players.Arrow ~= nil then
		local arrow = players.Arrow.Inst
		if arrow:IsA("GuiButton") then
			wire(arrow, UiFx.Sounds.Click, function()
				toggleList(now)
			end)
		end
		-- touch: an invisible hit button at least 44 pt across over the arrow (sized in Layout)
		local hit = mark(Instance.new("TextButton"))
		hit.Name = "ArrowHit"
		hit.Text = ""
		hit.BackgroundTransparency = 1
		hit.AutoButtonColor = false
		hit.AnchorPoint = HALF
		hit.ZIndex = arrow.ZIndex + 1
		hit.Visible = false
		hit.Parent = players.Frame
		players.Arrow.Hit = hit
		wire(hit, UiFx.Sounds.Click, function()
			toggleList(now)
		end)
	end

	-- ------------------------------------------------------------------ Layout (CONTRACT §3.1)
	-- (FinalSettings' UI SCALE, 0.8 - 1.2) HudPolished folds the setting into LayoutInfo.Factor (TV 1.12 x UiScale), so
	-- the corner grows from the screen's top-right corner with its links intact; LayoutInfo.UiScale is only reported.
	-- DisplaySettingsController.UiScaler may still put its centre-pivot UIScale on a section until HudPolished takes it
	-- off (Roblox applies a part's first UIScale): while one is there the box is sized without it (it scales the box back),
	-- so what is drawn never changes and nothing is scaled twice.
	local function appliedScale(frame: GuiObject?): number?
		if frame == nil then
			return nil
		end
		local scale = frame:FindFirstChildOfClass("UIScale")
		if scale == nil then
			return nil
		end
		local value = scale.Scale
		return if value == value and value > 0 then value else nil
	end

	local SECTION_FRAMES: { [string]: GuiObject? } = { Status = statusFrame, Players = playersFrame, TopBar = topFrame }

	-- each section's factor (device x LayoutInfo.Factor) and the UIScale it carries; true when one changed
	local function refreshScales(): boolean
		local changed = false
		for section, frame in SECTION_FRAMES do
			local applied = appliedScale(frame)
			local k = lay.Base[section] or 1
			if math.abs((lay.K[section] or -1) - k) > 1e-6 or math.abs((lay.Applied[section] or 1) - (applied or 1)) > 1e-6 then
				lay.K[section] = k
				lay.Applied[section] = applied or 1
				changed = true
			end
		end
		return changed
	end

	local function placeSection(frame: GuiObject?, rect: Rect, section: string)
		if frame == nil then
			return
		end
		local k = (lay.K[section] or 1) / (lay.Applied[section] or 1)
		local view = lay.View
		local centre = toPx(section, rect.X, rect.Y)
		local pos = UDim2.fromScale(centre.X / view.X, centre.Y / view.Y)
		local size = UDim2.fromScale(rect.W * lay.Unit * k / view.X, rect.H * lay.Unit * k / view.Y)
		if frame.AnchorPoint ~= HALF then
			frame.AnchorPoint = HALF
		end
		if frame.Position ~= pos then
			frame.Position = pos
		end
		if frame.Size ~= size then
			frame.Size = size
		end
	end

	-- everything that follows the factors: the list's drop, the touch targets, the three section boxes, the button art
	local function applyLayout()
		local spec = lay.Spec
		local kTb, kPl = lay.K.TopBar, lay.K.Players
		lay.Rest = math.max(0, ((TB_CY + TB_HALF + PILL_CLEAR) * kTb - LIST_TOP * kPl) / kPl)
		lay.Need = math.max(lay.Rest, ((TIP_BOTTOM + TIP_CLEAR) * kTb - LIST_TOP * kPl) / kPl)
		-- the top bar buttons are their hit boxes: the slot spacing, at least 44 pt on touch (a phone shorter than
		-- 390 pt, e.g. an iPhone SE at 375, spaces them a little wider so neighbours never overlap)
		local touchD = HudCorner.MinTouch / math.max(lay.Unit * kTb, 1e-6)
		lay.Step = spec.Step
		if lay.Touch then
			lay.Step = math.max(spec.Step, touchD)
			lay.Hit = Vector2.new(lay.Step, math.max(2 * TB_HALF, touchD))
		else
			lay.Hit = Vector2.new(lay.Step, 2 * TB_HALF)
		end
		lay.ArrowHit = if lay.Touch then HudCorner.MinTouch / math.max(lay.Unit * kPl, 1e-6) else 0
		if status ~= nil then
			placeSection(status.Frame, status.Rect, "Status")
		end
		if players ~= nil then
			placeSection(players.Frame, players.Rect, "Players")
		end
		if top ~= nil then
			placeSection(top.Frame, top.Rect, "TopBar")
			-- each button's art inside its (new) box
			for _, b in buttons do
				local box: Rect = { X = 0, Y = 0, W = lay.Hit.X, H = lay.Hit.Y }
				for _, kid in b.Kids do
					place(kid.Inst, box, { X = kid.DX, Y = kid.DY, W = kid.W, H = kid.H }, kid.Rot)
				end
			end
		end
		if tip.Key ~= nil then
			tween(drop, lay.Need, if reduced() then 0 else 0.16, outCubic, now)
		elseif not lay.Laid then
			setVal(drop, lay.Rest)
		else
			tween(drop, lay.Rest, if reduced() then 0 else 0.16, outCubic, now)
		end
	end

	-- (2026-11-03) a gui size switch (PlayersSize / TopBarSize): 1 = the Figma size, kept within 0.5 - 2
	local function sizeSwitch(name: string): number
		local value = switch(name, 1)
		if type(value) ~= "number" or value ~= value or value <= 0 then
			return 1
		end
		return math.clamp(value, 0.5, 2)
	end
	local lastInfo: any = nil -- the latest LayoutInfo (a size switch change re-lays with it)

	local function layoutWith(info: any)
		local device =if type(info) == "table" and HudCorner.Devices[info.Device] ~= nil then info.Device else "PC"
		local spec = HudCorner.Devices[device]
		local view: Vector2 = if type(info) == "table" and typeof(info.ViewSize) == "Vector2" then info.ViewSize else Vector2.zero
		if view.X <= 1 or view.Y <= 1 then
			local measured = screen.AbsoluteSize
			view = if measured.X > 1 and measured.Y > 1 then measured else Vector2.new(1920, 1080)
		end
		local unit = if type(info) == "table" then finite(info.Unit) else nil
		local factor = if type(info) == "table" then finite(info.Factor) else nil
		local safe = if type(info) == "table" then finite(info.Safe) else nil
		local uiScale = if type(info) == "table" then finite(info.UiScale) else nil
		lay.Device = device
		lay.Spec = spec
		lay.View = view
		lay.Unit = if unit ~= nil and unit > 0 then unit else view.Y / 1080
		lay.Factor = if factor ~= nil and factor > 0 then factor else (if device == "TV" then 1.12 else 1)
		lay.Safe = math.clamp(safe or (if device == "TV" then 0.05 else 0), 0, 0.25)
		lay.UiScale = if uiScale ~= nil and uiScale > 0 then uiScale else 1
		-- (2026-11-03) the size switches: each section is the bigger of its device factor and its switch
		local playersSize, topSize = sizeSwitch("PlayersSize"), sizeSwitch("TopBarSize")
		local statusSize = if switch("StatusSize", nil) ~= nil then sizeSwitch("StatusSize") else topSize
		lay.Sizes = { Players = playersSize, TopBar = topSize, Status = statusSize }
		lay.Text = sizeSwitch("PlayersTextSize")
		-- (2026-11-03) gui TopBarAlign: "Leaderboard" lines the bar's right end up with the list's right edge
		lay.Align = if switch("TopBarAlign", "Figma") == "Leaderboard" and players ~= nil then "Leaderboard" else "Figma"
		local hr: Rect? = if players ~= nil then players.HeaderRect else nil
		lay.AlignX = if hr ~= nil then hr.X + hr.W / 2 else LB_RIGHT
		lay.Base = {
			Status = math.max(spec.Status, statusSize) * lay.Factor,
			Players = math.max(spec.Players, playersSize) * lay.Factor,
			TopBar = math.max(spec.TopBar, topSize) * lay.Factor,
		}
		lastInfo = info
		lay.K = {}
		lay.Touch = spec.Touch
		lay.Compact = spec.Compact
		refreshScales()
		applyLayout()
		-- (D8) phones start with the list tucked away unless you chose this session
		if players ~= nil then
			local wantOut = HudCorner.Session.ListOut
			if wantOut == nil then
				wantOut = spec.Tucked
			end
			if not players.OutSet or HudCorner.Session.ListOut == nil then
				if (players.Out.To > 0.5) ~= wantOut then
					setVal(players.Out, if wantOut then 1 else 0)
				end
				players.OutSet = true
			end
		end
		lay.Laid = true
	end

	-- ------------------------------------------------------------------ render
	local function renderTop(t: number)
		if top == nil then
			return
		end
		local opened = motion.OpenAt ~= nil and t >= (motion.OpenAt :: number)
		local s0, a = 1, 1
		if opened then
			s0, a = Motion.land(t - motion.LandAt, reduced())
		end
		if motion.ExitAt ~= nil then
			a *= 1 - u01(t - (motion.ExitAt :: number) - 0.1, 0.25)
		end
		a *= 1 - 0.7 * valueOf(focus, t)
		local s = s0 * Motion.quick(t - motion.QuickAt - 0.09)
		local rect: Rect = top.Rect
		show(top.Frame, a > 0.002)
		local p = progress(t)
		local left = lerp(xi(0) - TB_HALF, xi(5) - TB_HALF, p)
		local right = xi(0) + TB_HALF
		top.Left, top.Right, top.Progress, top.Scale, top.Alpha = left, right, p, s, a
		if top.Pill ~= nil then
			place(top.Pill, rect, moved({ X = (left + right) / 2, Y = TB_CY, W = right - left, H = 2 * TB_HALF }, TB_X0, TB_CY, s, 0, 0))
			fade(top.PillFade, a)
		end
		-- buttons: the gear slides one slot left as the bar opens; the X and then the rest pop in right to left
		local closing = not tb.Open and tb.CloseAt ~= nil
		local closeFade = if closing then 1 - u01(t - (tb.CloseAt :: number), 0.08) else 0
		local quick = reduced()
		for key, b in buttons do
			local x, sc, al = xi(b.Slot), 1, 1
			if key == "Settings" then
				x = lerp(xi(0), xi(1), p)
			elseif tb.Open then
				local u = if quick then 1 else u01(t - tb.At - (if b.Slot == 0 then 0.04 else 0.02 + 0.03 * (b.Slot - 1)), 0.14)
				al = u
				sc = lerp(0.55, 1, outBack(u, 1.7))
			else
				al = if quick then 0 else closeFade
				sc = lerp(0.8, 1, al)
			end
			if not quick then
				sc *= Motion.press(t - b.PressAt)
			end
			local rot = if quick then 0 else Motion.shake(t - b.ShakeAt, 0.45, 10, 6.5)
			b.X, b.Alpha, b.Scale, b.Rot = x, al, sc, rot
			b.Shown = al * a > 0.002
			show(b.Inst, b.Shown)
			if b.Shown then
				place(b.Inst, rect, moved({ X = x, Y = TB_CY, W = lay.Hit.X * sc, H = lay.Hit.Y * sc }, TB_X0, TB_CY, s, 0, 0), rot)
				fade(b.Fade, al * a)
				fade(b.HoverFade, valueOf(b.Hv, t) * al * a)
			end
		end
		-- the name pill under the hovered button (it follows a moving button: the gear while the bar opens)
		local tipInfo = top.Tip
		if tipInfo == nil then
			return
		end
		if tip.Key ~= nil then
			local tx = xOf(tip.Key :: string, t)
			if math.abs(tip.X.To - tx) > 0.5 then
				tween(tip.X, tx, if quick then 0 else 0.09, outCubic, t)
			end
		end
		local ta = valueOf(tip.A, t)
		local su = t - tip.SoonAt
		local soonOn = tip.Key ~= nil and tip.Key == tip.SoonKey and su >= 0 and su < HudCorner.SoonShow
		local text = if soonOn then HudCorner.SoonLabel elseif tip.Key ~= nil then labelOf(tip.Key :: string) else tip.Text
		tip.Text = text
		local alpha = ta * a
		show(tipInfo.Frame, alpha > 0.002)
		top.TipAlpha = alpha
		if alpha <= 0.002 then
			return
		end
		local labelH: number = tipInfo.LabelH
		local pop = if soonOn and not quick then Motion.pop(su, 0.3, 0.8, 1.12) else 1
		local px = math.max(lay.Unit * lay.K.TopBar * s, 1e-6)
		local textW = widthOf(tipInfo, tipInfo.Label, text, math.max(1, math.floor(labelH * px * pop)), px * pop, fontKey(tipInfo.Label, "Fredoka"))
		local pillW = math.max(TIP_MIN_W, textW + 2 * TIP_PAD)
		local x = valueOf(tip.X, t)
		local topY = TIP_TOP - TIP_DROP * (1 - ta)
		local h = TIP_PILL_TOP + TIP_PILL_H
		local tRect = moved({ X = x, Y = topY + h / 2, W = pillW, H = h }, TB_X0, TB_CY, s, 0, 0)
		place(tipInfo.Frame, rect, tRect)
		local topEdge = tRect.Y - tRect.H / 2
		if tipInfo.Pointer ~= nil then
			local ps: Vector2 = tipInfo.PointerSize
			place(tipInfo.Pointer, tRect, { X = tRect.X + tipInfo.ApexDX * s, Y = topEdge + ps.Y / 2 * s, W = ps.X * s, H = ps.Y * s })
		end
		if tipInfo.Pill ~= nil then
			place(tipInfo.Pill, tRect, { X = tRect.X, Y = topEdge + (TIP_PILL_TOP + TIP_PILL_H / 2) * s, W = pillW * s, H = TIP_PILL_H * s })
		end
		if tipInfo.Label ~= nil then
			setText(tipInfo.Label, text)
			place(tipInfo.Label, tRect, { X = tRect.X, Y = topEdge + (TIP_PILL_TOP + TIP_PILL_H / 2) * s, W = (pillW - 6) * s * pop, H = labelH * s * pop })
		end
		top.TipW = pillW
		fade(tipInfo.Fade, alpha)
	end

	local function statusTexts(): { [string]: string }
		return {
			Region = HudCorner.regionText(stats.Region or stats.Country),
			Ping = HudCorner.pingText(stats.Ping),
			Fps = HudCorner.fpsText(stats.Fps),
			Version = HudCorner.versionText(if stats.Version ~= nil then stats.Version else game.PlaceVersion),
		}
	end

	local function renderStatus(t: number)
		if status == nil then
			return
		end
		local opened = motion.OpenAt ~= nil and t >= (motion.OpenAt :: number)
		local a = if opened then (if reduced() then 1 else u01(t - motion.StAt, 0.4)) else 1
		if motion.ExitAt ~= nil then
			a *= 1 - u01(t - (motion.ExitAt :: number) - 0.1, 0.25)
		end
		a *= 1 - 0.7 * valueOf(focus, t)
		show(status.Frame, a > 0.002)
		status.Alpha = a
		local texts = statusTexts()
		local colors = HudCorner.Colors
		local solid = status.Style == "Solid"
		local fpsColor = colors.Grey
		local fpsValue = finite(stats.Fps)
		if fpsValue ~= nil then
			local level = HudCorner.fpsLevel(fpsValue)
			fpsColor = if level == "Good" then (if solid then colors.GreenSolid else colors.Green) elseif level == "Warn" then colors.Yellow else colors.Red
		else
			fpsColor = if solid then colors.GreenSolid else colors.Green
		end
		local grey = if solid then colors.GreySolid else colors.Grey
		local pingColor = grey
		local pingValue = finite(stats.Ping)
		if pingValue ~= nil then
			local level = HudCorner.pingLevel(pingValue)
			pingColor = if level == "Good" then grey elseif level == "Warn" then colors.Yellow else colors.Red
		end
		local tint = { Region = grey, Ping = pingColor, Fps = fpsColor, Version = grey }
		-- (link 1) the row's right end sits 14 px left of the top bar's pill, on its centre line, in status px
		local kTb, kSt = lay.K.TopBar, lay.K.Status
		local ratio = kTb / kSt
		local pillLeft = if top ~= nil and top.Left ~= nil then top.Left else TB_X0 - TB_HALF
		local right = designX("Status", toPx("TopBar", pillLeft, TB_CY).X) - STATUS_GAP -- (2026-11-03) wherever TopBarAlign puts the pill
		local cy = TB_CY * ratio
		status.Right, status.CentreY = right, cy
		local px = lay.Unit * kSt
		local placed: { any } = {}
		local x = right
		local function put(name: string, gap: number)
			local item = status.Items[name]
			if item == nil then
				return
			end
			local text = texts[name]
			setText(item.Inst, text)
			setColor(item.Inst, tint[name])
			show(item.Inst, true)
			local w = widthOf(item, item.Inst, text, math.max(1, math.floor(item.H * px)), px, fontKey(item.Inst, "Montserrat"))
			local boxW = w * 1.2 + 4
			local r: Rect = { X = x - boxW / 2, Y = cy + item.DY, W = boxW, H = item.H }
			place(item.Inst, status.Rect, r)
			fade({ { Inst = item.Inst, Prop = "TextTransparency", Base = item.Base } }, a)
			if item.Shadow ~= nil then
				setText(item.Shadow, text)
				show(item.Shadow, true)
				place(item.Shadow, status.Rect, { X = r.X, Y = r.Y + 1.6, W = r.W, H = r.H })
				fade({ { Inst = item.Shadow, Prop = "TextTransparency", Base = 0.4 } }, a)
			end
			table.insert(placed, { Name = name, Left = x - w, Right = x, Text = text })
			x -= w + gap
		end
		local function hide(name: string)
			local item = status.Items[name]
			if item ~= nil then
				show(item.Inst, false)
				show(item.Shadow, false)
			end
		end
		if lay.Compact then
			hide("Version")
			put("Fps", GAP_FPS)
			put("Ping", GAP_PING)
			hide("Region")
			if status.Pin ~= nil then
				show(status.Pin.Inst, false)
			end
		else
			put("Version", GAP_VERSION)
			put("Fps", GAP_FPS)
			put("Ping", GAP_PING)
			if status.Pin ~= nil then
				local pin = status.Pin
				show(pin.Inst, true)
				place(pin.Inst, status.Rect, { X = x - pin.Art / 2, Y = cy + pin.DY, W = pin.W, H = pin.H })
				fade({ { Inst = pin.Inst, Prop = "ImageTransparency", Base = pin.Base } }, a)
				table.insert(placed, { Name = "Pin", Left = x - pin.Art, Right = x })
				x -= pin.Art + GAP_PIN
			end
			put("Region", 0)
		end
		status.Placed = placed
	end

	local function renderPlayers(t: number)
		if players == nil then
			return
		end
		local p = players
		local quick = reduced()
		local opened = motion.OpenAt ~= nil and t >= (motion.OpenAt :: number) and not quick
		local a, x = 1, 0
		if opened then
			local u = u01(t - motion.PlAt, 0.3)
			a = u
			x = 40 * (1 - outCubic(u))
		end
		if motion.ExitAt ~= nil then
			local u = u01(t - (motion.ExitAt :: number) - 0.1, 0.3)
			x += 80 * inCubic(u)
			a *= 1 - u
		end
		a *= 1 - 0.7 * valueOf(focus, t)
		local q = Motion.quick(t - motion.QuickAt - 0.09)
		local out = valueOf(p.Out, t)
		local dy = valueOf(drop, t)
		p.Alpha, p.OutNow, p.Drop, p.X = a, out, dy, x
		show(p.Frame, a > 0.002)
		local rect: Rect = p.Rect
		-- the header and its count
		if p.Header ~= nil and p.HeaderRect ~= nil then
			local hr: Rect = p.HeaderRect
			place(p.Header, rect, moved(hr, hr.X, hr.Y, q, x + Motion.listX(out, 0), dy))
			fade(p.HeaderFade, a)
			if p.Title ~= nil then
				local count = #roster
				local max = Players.MaxPlayers
				local text = if max > 0 then string.format("PLAYERS [%d / %d]", count, math.max(max, count)) else string.format("PLAYERS [%d]", count)
				setText(p.Title.Inst, text)
				p.TitleText = text
				local punch = if quick then 1 else Motion.punch(t - p.CountAt, 1.15)
				local w, h = p.Title.W * punch, p.Title.H * punch * lay.Text -- (PlayersTextSize) left-aligned: taller, same box width
				place(p.Title.Inst, hr, { X = p.Title.Left + w / 2, Y = p.Title.Y, W = w, H = h })
			end
		end
		-- the dark slot bars (your white bar covers its own)
		local youS = youSlotAt(t)
		local shownN = math.min(5, #roster)
		for i = 1, 5 do
			local slot = p.Slots[i]
			if slot == nil then
				continue
			end
			local pl = if opened then u01(t - motion.PlAt - 0.06 - 0.06 * (i - 1), 0.28) else 1
			local covered = if youS ~= nil then math.clamp(1 - math.abs(youS - (i - 1)) * 1.4, 0, 1) else 0
			local alpha = pl * (1 - covered) * (if i <= shownN then 1 else 0) * a
			show(slot.Inst, alpha > 0.002)
			local r: Rect = slot.Rect
			place(slot.Inst, rect, moved(r, r.X, r.Y, q, x + Motion.listX(out, i) + 40 * (1 - outCubic(pl)), dy))
			if slot.Bar ~= nil and slot.SliceH ~= nil then
				-- 9-slice: the corners keep their drawn size at any scale (SliceScale = drawn height / SliceHeight)
				setSlice(slot.Bar, slot.BarH * lay.Unit * lay.K.Players * q / slot.SliceH)
			end
			fade(slot.Fade, alpha)
		end
		-- your white bar glides with you
		if p.You ~= nil then
			local you = p.You
			if youS == nil then
				show(you.Inst, false)
			else
				local yl = if opened then u01(t - motion.PlAt - 0.36, 0.3) else 1
				local ypop = if opened then Motion.pop(t - motion.PlAt - 0.36, 0.32, 0.9, 1.04) else 1
				local r: Rect = you.Rect
				local cy = slotCyAt(youS) + you.Off
				local alpha = yl * a
				show(you.Inst, alpha > 0.002)
				place(you.Inst, rect, moved({ X = r.X, Y = cy, W = r.W, H = r.H }, r.X, cy, ypop * q, x + Motion.listX(out, youS + 1) + 40 * (1 - outCubic(yl)), dy))
				if you.SliceH ~= nil then
					setSlice(you.Inst, r.H * lay.Unit * lay.K.Players * ypop * q / you.SliceH)
				end
				fade(you.Fade, alpha)
			end
		end
		-- the rows (names + wins)
		local colors = HudCorner.Colors
		local stripLeft = p.NameLeft - 2
		local stripRight = p.WinsCx + WINS_W * math.max(1, lay.Text) / 2 + 2
		local tm = lay.Text -- (2026-11-03) PlayersTextSize
		local stripH = math.max(p.NameH, p.WinsH) * 1.6 * math.max(1, tm)
		for key, row in p.Rows do
			local s = rowSlot(row, t)
			local cy = slotCyAt(s)
			local ra = if opened then u01(t - motion.PlAt - 0.06 - 0.06 * row.To, 0.28) else 1
			local iu = if quick then 1 else u01(t - row.InAt, 0.3)
			ra *= iu
			local rx = 40 * (1 - outCubic(iu))
			if row.OutAt ~= nil then
				local u = if quick then 1 else u01(t - (row.OutAt :: number), 0.28)
				ra *= 1 - u
				rx += 50 * outCubic(u)
				if u >= 1 then
					unmark(row.Frame)
					p.Rows[key] = nil
					continue
				end
			end
			local alpha = ra * a
			show(row.Frame, alpha > 0.002)
			local strip: Rect = { X = (stripLeft + stripRight) / 2, Y = cy, W = stripRight - stripLeft, H = stripH }
			local placedStrip = moved(strip, ROWS_PIVOT.X, ROWS_PIVOT.Y, q, x + rx + Motion.listX(out, s + 1), dy)
			place(row.Frame, rect, placedStrip)
			local local0: Rect = { X = strip.X, Y = strip.Y, W = strip.W, H = strip.H }
			if row.Name ~= nil then
				place(row.Name, local0, { X = (p.NameLeft + p.NameRight) / 2, Y = cy, W = p.NameRight - p.NameLeft, H = p.NameH * tm })
				setColor(row.Name, if row.You then p.YouText else p.RowText)
			end
			if row.Wins ~= nil then
				local su = t - row.StampAt
				local stamp = if quick then 1 else Motion.pop(su, 0.32, 1.45, 0.94)
				place(row.Wins, local0, { X = p.WinsCx, Y = cy, W = WINS_W * stamp * tm, H = p.WinsH * stamp * tm })
				local color = if row.You then p.YouText else p.RowText
				if not row.You and su > 0 and su < 0.8 then
					color = colors.Lime:Lerp(p.RowText, u01(su - 0.4, 0.4))
				end
				setColor(row.Wins, color)
			end
			fade(row.Fade, alpha)
		end
		-- the arrow travels to the edge and turns into ◀
		if p.Arrow ~= nil then
			local ar: Rect = p.Arrow.Rect
			local arrowX = lerp(ARROW_FROM, ARROW_TO, out)
			local rot = p.Arrow.Rot + 180 * math.clamp((out - 0.55) / 0.45, 0, 1)
			local r = moved(ar, ar.X, ar.Y, q, arrowX - ARROW_FROM + x, dy)
			show(p.Arrow.Inst, a > 0.002)
			place(p.Arrow.Inst, rect, r, rot)
			fade(p.Arrow.Fade, a)
			p.ArrowRect = r
			local hit: TextButton? = p.Arrow.Hit
			if hit ~= nil then
				local on = lay.Touch and a > 0.002
				show(hit, on)
				if on then
					-- the invisible tap area never reaches past the screen's right edge (it still covers the whole arrow)
					local size = math.max(lay.ArrowHit, ar.W, ar.H)
					place(hit, rect, { X = math.min(r.X, DW - size / 2), Y = r.Y, W = size, H = size })
				end
			end
		end
	end

	-- ------------------------------------------------------------------ live reads and inputs
	local backBound = false
	local function selectionInBar(): boolean
		if topFrame == nil then
			return false
		end
		local ok, selected = pcall(function(): any
			return GuiService.SelectedObject
		end)
		return ok and selected ~= nil and (selected :: Instance):IsDescendantOf(topFrame)
	end
	local barSelectedAt = NEVER -- os.clock() when the pad selection was last seen in the top bar
	local function backClose()
		closeBar(now + 0.02)
		hover(nil, now + 0.02)
		local gear = buttons.Settings
		if live and gear ~= nil then
			pcall(function()
				GuiService.SelectedObject = gear.Inst
			end)
		end
		lastPress = "Back:close"
	end
	-- pad B closes the open bar only while the selection is in it on the stepping lobby screen; anywhere else (a menu
	-- over the lobby: the bar stays open through menus) it passes on to that screen's own Back
	local function onBack(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
		local clock = os.clock()
		if state ~= Enum.UserInputState.Begin or not tb.Open or clock - barSelectedAt > 0.25 or clock - lastStepClock > 0.25 then
			return Enum.ContextActionResult.Pass
		end
		backClose()
		return Enum.ContextActionResult.Sink
	end
	local function setBackBound(on: boolean)
		if on == backBound then
			return
		end
		backBound = on
		if on then
			ContextActionService:BindActionAtPriority(BACK_ACTION, onBack, false, PAD_PRIORITY, Enum.KeyCode.ButtonB)
		else
			ContextActionService:UnbindAction(BACK_ACTION)
		end
	end

	-- the lobby screen is the one showing: its gui is on, HudPolished steps it, no Equip frame or deploy covers it
	local function lobbyShowing(): boolean
		return not destroyed
			and gui ~= nil
			and (gui :: any).Enabled == true
			and os.clock() - lastStepClock < 0.25
			and focus.To < 0.5
			and motion.ExitAt == nil
	end
	-- pad View toggles the list like the ▶ arrow (D8) while the lobby shows; anywhere else it passes on (the match's Map
	-- action, Roblox's own select toggle, other screens)
	local viewBound = false
	local viewSunk = false
	local function onView(_name: string, state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
		if state == Enum.UserInputState.Begin then
			viewSunk = false
			if players == nil or not lobbyShowing() then
				return Enum.ContextActionResult.Pass
			end
			viewSunk = true
			toggleList(now)
			return Enum.ContextActionResult.Sink
		end
		if viewSunk then -- the release of a press the list took
			if state ~= Enum.UserInputState.Change then
				viewSunk = false
			end
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end
	local function setViewBound(on: boolean)
		if on == viewBound then
			return
		end
		viewBound = on
		if on then
			ContextActionService:BindActionAtPriority(VIEW_ACTION, onView, false, PAD_PRIORITY, Enum.KeyCode.ButtonSelect)
		else
			ContextActionService:UnbindAction(VIEW_ACTION)
		end
	end

	if live then
		local me = Players.LocalPlayer
		if players ~= nil then
			for _, player in Players:GetPlayers() do
				watch(player)
			end
			table.insert(connections, Players.PlayerAdded:Connect(function(player: Player)
				watch(player)
				readPlayers()
			end))
			table.insert(connections, Players.PlayerRemoving:Connect(function(player: Player)
				local connection = watched[player]
				if connection ~= nil then
					connection:Disconnect()
					watched[player] = nil
				end
				joinOrder[player] = nil
				task.defer(readPlayers)
			end))
			readPlayers()
		end
		if status ~= nil and me ~= nil then
			task.spawn(function()
				local ok, code = pcall(function(): string
					return LocalizationService:GetCountryRegionForPlayerAsync(me)
				end)
				if ok and type(code) == "string" and code ~= "" then
					stats.Country = code
				end
			end)
		end
		if status ~= nil then
			-- Montserrat ExtraBold comes from Roblox's servers: load it now, so the line never shows the fallback face
			task.spawn(function()
				local labels: { Instance } = {}
				for _, item in status.Items do
					table.insert(labels, item.Inst)
				end
				pcall(function()
					ContentProvider:PreloadAsync(labels)
				end)
			end)
		end
		-- the pad's View button: bound while the screen's gui is on (the handler passes unless the lobby is showing)
		if players ~= nil and gui ~= nil then
			setViewBound((gui :: any).Enabled == true)
			table.insert(connections, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
				setViewBound(not destroyed and (gui :: any).Enabled == true)
			end))
		end
	end
	-- (2026-11-03) a size switch change re-lays the corner with the latest LayoutInfo (live, specs and previews alike)
	if gui ~= nil then
		for _, name in { "PlayersSize", "TopBarSize", "StatusSize", "PlayersTextSize", "TopBarAlign" } do
			table.insert(connections, gui:GetAttributeChangedSignal(name):Connect(function()
				if not destroyed and lastInfo ~= nil then
					layoutWith(lastInfo)
				end
			end))
		end
	end

	local function pollStats(t: number, dt: number)
		if not live or status == nil then
			return
		end
		fpsWindow.Frames += 1
		fpsWindow.Time += dt
		if fpsWindow.Time >= 1 or (stats.Fps == nil and fpsWindow.Time >= 0.25) then
			stats.Fps = fpsWindow.Frames / math.max(fpsWindow.Time, 1e-6)
			if fpsWindow.Time >= 1 then
				fpsWindow.Frames, fpsWindow.Time = 0, 0
			end
		end
		if t - pingAt >= 1 then
			pingAt = t
			local me = Players.LocalPlayer
			if me ~= nil then
				local ok, value = pcall(function(): number
					return me:GetNetworkPing() * 1000
				end)
				if ok and finite(value) ~= nil then
					stats.Ping = value
				end
			end
			local region = ReplicatedStorage:GetAttribute("ServerRegion")
			stats.Region = if type(region) == "string" and region ~= "" then region else nil
		end
	end

	-- ------------------------------------------------------------------ the touch / hover resolution (M16)
	local function resolveHover(t: number)
		if top == nil then
			return
		end
		if lay.Touch then
			if tip.TapUntil ~= nil and t >= (tip.TapUntil :: number) then
				hover(nil, t)
			end
			return
		end
		local best: string? = nil
		local bestSeq = -1
		for key, b in buttons do
			if b.Hot and not b.Suppressed and b.Shown and b.HotSeq > bestSeq then
				best, bestSeq = key, b.HotSeq
			end
		end
		if tip.TapUntil ~= nil then
			if t < (tip.TapUntil :: number) and best == nil then
				return
			end
			tip.TapUntil = nil
		end
		if best ~= tip.Key then
			hover(best, t)
		end
	end

	local function step(t: number, dt: number?)
		if destroyed then
			return
		end
		local d = finite(dt)
		if d == nil then
			d = if stepped then t - now else 0
		end
		d = math.clamp(d :: number, 0, 0.5)
		now = t
		stepped = true
		lastStepClock = os.clock()
		if not lay.Laid then
			layoutWith(nil)
		end
		if refreshScales() then
			applyLayout() -- the UI scale's UIScale arrived, left or changed
		end
		local fading = false
		if transitions ~= nil and gui ~= nil then
			local ok, value = pcall(transitions.IsRunning, gui)
			fading = ok and value == true
		end
		fadingNow = fading
		pollStats(t, d)
		if rosterDirty then
			layoutRoster(t, false)
		end
		resolveHover(t)
		renderTop(t)
		renderStatus(t)
		renderPlayers(t)
		if live then
			if selectionInBar() then
				barSelectedAt = os.clock()
			end
			setBackBound(tb.Open and os.clock() - barSelectedAt < 0.25)
		end
	end

	-- ------------------------------------------------------------------ the API (CONTRACT §3.2)
	function self.Layout(_self: any, info: LayoutInfo)
		layoutWith(info)
	end

	function self.Step(_self: any, t: number, dt: number?)
		step(t, dt)
	end

	-- (M1) the top bar lands at +0.50, the status line fades in at +0.55 (0.4 s), the players header then rows 0.60 -> 0.96
	function self.PlayIntro(_self: any, t0: number)
		now = math.max(now, t0)
		motion.ExitAt = nil
		motion.QuickAt = NEVER
		if reduced() then
			motion.OpenAt = nil
			return
		end
		motion.OpenAt = t0
		motion.LandAt = t0 + 0.5
		motion.StAt = t0 + 0.55
		motion.PlAt = t0 + 0.6
	end

	-- (M2) back from a menu: the top right pops x0.15 -> 1 (0.26 s Back Out 1.6) after 0.09 s
	function self.QuickPop(_self: any, t0: number)
		motion.ExitAt = nil
		if not reduced() then
			motion.QuickAt = t0
		end
	end

	-- (M15) deploy: the top right slides out right / fades
	function self.PlayExit(_self: any, t0: number)
		motion.ExitAt = if reduced() then t0 - 1 else t0
	end

	-- (M14) the top right fades to 30 % while the Equip frame is open (0.3 s in, 0.25 s back)
	function self.SetFocus(_self: any, on: boolean, t: number)
		if reduced() then
			setVal(focus, if on then 1 else 0)
		else
			tween(focus, if on then 1 else 0, if on then 0.3 else 0.25, outCubic, t)
		end
	end

	function self.SetRoster(_self: any, list: { RosterEntry })
		setRoster(list)
	end

	function self.SetStats(_self: any, values: { PingMs: number?, Fps: number?, Region: string?, Version: any? })
		if type(values) ~= "table" then
			return
		end
		if values.PingMs ~= nil then
			stats.Ping = finite(values.PingMs)
		end
		if values.Fps ~= nil then
			stats.Fps = finite(values.Fps)
		end
		if values.Region ~= nil then
			stats.Region = if type(values.Region) == "string" and values.Region ~= "" then values.Region else nil
		end
		if values.Version ~= nil then
			stats.Version = values.Version
		end
	end

	function self.GetPad(_self: any): { Gear: GuiObject?, Buttons: { GuiObject }, Arrow: GuiObject? }
		local list: { GuiObject } = {}
		for _, key in HudCorner.Keys do
			local b = buttons[key]
			if b ~= nil then
				table.insert(list, b.Inst)
			end
		end
		local gear = buttons.Settings
		return {
			Gear = if gear ~= nil then gear.Inst else nil,
			Buttons = list,
			Arrow = if players ~= nil and players.Arrow ~= nil then players.Arrow.Inst else nil,
		}
	end

	function self.Inspect(_self: any): { [string]: any }
		local t = now
		local info: { [string]: any } = {
			Design = HudCorner.Design,
			Device = lay.Device,
			Unit = lay.Unit,
			View = lay.View,
			Safe = lay.Safe,
			K = table.clone(lay.K),
			Base = table.clone(lay.Base),
			Applied = table.clone(lay.Applied),
			UiScale = lay.UiScale,
			Sizes = table.clone(lay.Sizes),
			Text = lay.Text,
			Align = lay.Align,
			AlignX = lay.AlignX,
			Step = lay.Step,
			Touch = lay.Touch,
			Compact = lay.Compact,
			Opened = motion.OpenAt ~= nil,
			Exiting = motion.ExitAt ~= nil,
			Focus = valueOf(focus, t),
			Fading = fadingNow,
			Live = live,
			LastPress = lastPress,
		}
		if top ~= nil then
			local list: { [string]: any } = {}
			local kTb = lay.K.TopBar
			for key, b in buttons do
				local centre = toPx("TopBar", TB_X0 + (b.X - TB_X0) * (top.Scale or 1), TB_CY)
				list[key] = {
					Slot = b.Slot,
					X = b.X,
					Shown = b.Shown,
					Alpha = b.Alpha,
					Scale = b.Scale,
					Rotation = b.Rot,
					Hover = valueOf(b.Hv, t),
					Hot = b.Hot,
					CentrePx = centre,
					HitPx = Vector2.new(lay.Hit.X * lay.Unit * kTb, lay.Hit.Y * lay.Unit * kTb),
				}
			end
			info.TopBar = {
				Open = tb.Open,
				Progress = top.Progress or 0,
				PillLeft = top.Left,
				PillRight = top.Right,
				PillLeftPx = if top.Left ~= nil then toPx("TopBar", top.Left, TB_CY).X else nil,
				PillRightPx = if top.Right ~= nil then toPx("TopBar", top.Right, TB_CY).X else nil,
				CentreYPx = toPx("TopBar", 0, TB_CY).Y,
				Alpha = top.Alpha,
				Scale = top.Scale,
				Buttons = list,
				Tip = {
					Key = tip.Key,
					Text = tip.Text,
					Alpha = top.TipAlpha or 0,
					X = valueOf(tip.X, t),
					Width = top.TipW,
					BottomPx = toPx("TopBar", 0, TIP_BOTTOM).Y,
				},
				Hovered = tip.Key,
				BackBound = backBound,
				ViewBound = viewBound,
			}
		end
		if status ~= nil then
			local texts = statusTexts()
			local items: { [string]: any } = {}
			for name, item in status.Items do
				items[name] = {
					Text = (item.Inst :: any).Text,
					Visible = item.Inst.Visible,
					Color = (item.Inst :: any).TextColor3,
					Transparency = item.Base,
				}
			end
			info.Status = {
				Texts = texts,
				Items = items,
				Placed = status.Placed,
				Right = status.Right,
				CentreY = status.CentreY,
				RightPx = if status.Right ~= nil then toPx("Status", status.Right, 0).X else nil,
				CentreYPx = if status.CentreY ~= nil then toPx("Status", 0, status.CentreY).Y else nil,
				Alpha = status.Alpha,
				Style = status.Style,
				Stats = { Ping = stats.Ping, Fps = stats.Fps, Region = stats.Region, Country = stats.Country },
			}
		end
		if players ~= nil then
			local rows: { any } = {}
			for key, row in players.Rows do
				table.insert(rows, {
					Key = key,
					Name = if row.Name ~= nil then row.Name.Text else "",
					Wins = if row.Wins ~= nil then row.Wins.Text else "",
					Slot = row.To,
					At = rowSlot(row, t),
					You = row.You,
					Leaving = row.OutAt ~= nil,
					Visible = row.Frame.Visible,
				})
			end
			table.sort(rows, function(x: any, y: any): boolean
				if x.Leaving ~= y.Leaving then
					return not x.Leaving
				end
				return x.Slot < y.Slot
			end)
			local order: { string } = {}
			for _, r in rows do
				if not r.Leaving then
					table.insert(order, r.Name)
				end
			end
			info.Players = {
				Title = players.TitleText,
				Count = #roster,
				Rows = rows,
				Order = order,
				YouSlot = youSlotAt(t),
				Out = valueOf(players.Out, t),
				OutTarget = players.Out.To,
				Drop = valueOf(drop, t),
				DropTarget = drop.To,
				Need = lay.Need,
				Rest = lay.Rest,
				TopPx = toPx("Players", 0, LIST_TOP + valueOf(drop, t)).Y,
				RightPx = if players.HeaderRect ~= nil then toPx("Players", players.HeaderRect.X + players.HeaderRect.W / 2, 0).X else nil, -- at rest (list out)
				Alpha = players.Alpha,
				ArrowRotation = if players.Arrow ~= nil then players.Arrow.Inst.Rotation else nil,
				ArrowHitPx = if players.Arrow ~= nil and players.Arrow.Hit ~= nil and players.Arrow.Hit.Visible
					then math.max(lay.ArrowHit, players.Arrow.Rect.W, players.Arrow.Rect.H) * lay.Unit * lay.K.Players
					else nil,
				Session = HudCorner.Session.ListOut,
				SliceBar = if players.Slots[1] ~= nil and players.Slots[1].SliceH ~= nil then (players.Slots[1].Bar :: any).SliceScale else nil,
				SliceYou = if players.You ~= nil and players.You.SliceH ~= nil then (players.You.Inst :: any).SliceScale else nil,
			}
		end
		return info
	end

	-- test hooks (the same paths a pointer / tap / pad take)
	function self._hover(_self: any, key: string?)
		for k in buttons do
			setHot(k, k == key)
		end
	end

	function self._press(_self: any, key: string): string?
		local b = buttons[key]
		if b == nil then
			return nil
		end
		lastResult = nil
		UiFx.Activate(b.Inst)
		return lastResult
	end

	function self._toggle(_self: any): string?
		lastPress = nil
		if players ~= nil and players.Arrow ~= nil and players.Arrow.Inst:IsA("GuiButton") then
			UiFx.Activate(players.Arrow.Inst)
		else
			toggleList(now)
		end
		return lastPress
	end

	-- what the bound pad-B action answers right now (Sink only while the selection is in the open bar)
	function self._backAction(_self: any): string
		return onBack(BACK_ACTION, Enum.UserInputState.Begin, nil :: any).Name
	end

	-- a pad View press through its bound action's handler: "Sink" (the list slid) while the lobby shows, else "Pass"
	function self._viewAction(_self: any): string
		local result = onView(VIEW_ACTION, Enum.UserInputState.Begin, nil :: any).Name
		onView(VIEW_ACTION, Enum.UserInputState.End, nil :: any)
		return result
	end

	function self._key(_self: any, name: string): string?
		lastPress = nil
		if name == "ButtonB" then
			if tb.Open then
				backClose()
			end
		elseif name == "ButtonSelect" then
			-- a View press through the bound action's own handler (it passes unless the lobby is showing)
			onView(VIEW_ACTION, Enum.UserInputState.Begin, nil :: any)
			onView(VIEW_ACTION, Enum.UserInputState.End, nil :: any)
		end
		return lastPress
	end

	function self.Destroy(_self: any)
		if destroyed then
			return
		end
		destroyed = true
		if backBound then
			pcall(function()
				ContextActionService:UnbindAction(BACK_ACTION)
			end)
			backBound = false
		end
		if viewBound then
			pcall(function()
				ContextActionService:UnbindAction(VIEW_ACTION)
			end)
			viewBound = false
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		for _, connection in watched do
			connection:Disconnect()
		end
		table.clear(watched)
		if players ~= nil then
			table.clear(players.Rows)
		end
		for _, inst in runtime do
			inst:Destroy()
		end
		table.clear(runtime)
		-- the template's own look comes back (a rebind of this copy starts from it)
		for _, undo in restore do
			pcall(undo)
		end
		table.clear(restore)
	end

	-- the first layout (HudPolished calls Layout before the first Step; this keeps a bare corner usable), then the rest
	-- look written once at bind: a screen fade records what is there when it starts (no grey circles, no hidden buttons)
	layoutWith(nil)
	renderTop(now)
	renderStatus(now)
	renderPlayers(now)
	return self
end

return table.freeze(HudCorner)
