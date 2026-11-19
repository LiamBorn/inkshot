"""Applies the matchmaking (mm-tp) edits to ReplicatedFirst.LoadingScreen.V2: before/LoadingScreenV2.lua ->
code/LoadingScreenV2.lua. Exact strings, each must occur once (a changed source fails loudly). The join (no Variant)
keeps today's behaviour line for line; the Teleport / Match / Return variants are new.  python3 patch_v2.py
"""
import pathlib

ROOT = pathlib.Path(__file__).resolve().parent
src = (ROOT / "before" / "LoadingScreenV2.lua").read_text()

EDITS = []


def edit(old, new):
    EDITS.append((old, new))


# ------------------------------------------------------------------------------------------------ header
edit(
    """	frame to gone, in every mode; the bar is paced to fill evenly to 100 % just before READY. Longer loading = longer.
""",
    """	frame to gone, in every mode; the bar is paced to fill evenly to 100 % just before READY. Longer loading = longer.
	(2026-10-20, lobby matchmaking: reference/matchmaking/build/CONTRACT.md, notes/mm-teleport.md §2-§6, build/tp/CHANGES.md)
	options.Variant picks three more looks of the same screen; no Variant = the join above, unchanged:
	  "Teleport"  the teleport screen (Client.UI.TeleportScreen through LoadingScreen.NewTeleport): no studio card, no
	              logo; three gooey lime ink dots (Board.Dots: they land, then a 24-frame flipbook, Dots.Sheet); the label
	              TELEPORTING (RETURNING TO LOBBY for Hint.Kind "Return"); the status line "<MODE> · <MAP>" (lime + white;
	              the reward line on a return); one dev tip, typed long before the hand-off; a stepped bar 8 -> 20 -> 32 ->
	              40 %. First the blurred world under a 62 % ink tint (Fader.Tint, Lighting.TeleportBlur 22), then v2's
	              solid backdrop (:SetSolid(true) at Joining, or SolidAfter s after the first frame) before the client
	              leaves, because only the GUI travels. It never reveals and fires no events. DisplayOrder 69 (under the
	              ink transitions, so a wipe opens onto it). :Snapshot() -> a posed copy for TeleportService:SetTeleportGui
	              (solid, the tip typed, a still dots frame) stamped with what the arrival takes over (ShownAt, Teleport*
	              attributes and a TeleportMeta StringValue); :Handoff() poses and stops the screen itself (the Studio
	              trip); :SetSolid(on) / :SetLabel(text) / :SetNote(text?) / :SetHint(hint) / :Freeze(on).
	  "Match"     arriving on a match server. With options.Arriving (GetArrivingTeleportGui's copy) this screen waits up to
	              ArriveWait s for its pictures, then takes over in one frame (the same dev, line, label, status, bar fill
	              and dots frame; its clock carries on) and destroys the copy; LOADING stamps, a new line, the dots pop
	              into the INKSHOT logo. Stages Join, Boot, Save, Roster, Pictures (core.MatchStages). The roster stage
	              splits the bar into one segment per seat in its team's ink with YOU on yours (:SetRoster, from
	              LoadingController): WAITING FOR PLAYERS n/N, ADDING BOTS (bots take seats BotGap apart), YOU VS BOTS.
	              READY at the trip's minimum: MinSeconds counted from the teleport screen's first frame (the copy's ShownAt,
	              else Hint.SentAt) unless the match is already live (the roster's Live: Intro or later), so nobody is held
	              out of a running round; the reveal blur stops at MatchBlur 14 for the Equip frame. Hint.Late skips the roster.
	  "Return"    arriving back on a lobby server: the same take-over, the lobby's stages, no studio card (T6), the full
	              blur reveal; Revealing opens the lobby's gate as on a first join.
	Without an arriving copy the arrival variants start like Studio "Short" (the logo at once, counted from Hint.SentAt).
""",
)
edit(
    """	Pure (specs): V2.T, V2.Devs, V2.letterPose(name, c, home, reduced?), V2.fillAt(c), V2.logoScale(g), V2.typed(text,
	age), V2.hop(t, taps), V2.line(entries, t)
""",
    """	Pure (specs): V2.T, V2.Devs, V2.letterPose(name, c, home, reduced?), V2.fillAt(c), V2.logoScale(g), V2.typed(text,
	age), V2.hop(t, taps), V2.line(entries, t); (2026-10-20) V2.dotFrame(g), V2.dotBump(g, i), V2.stamp(u),
	V2.modeText(hint), V2.mapText(hint), V2.statusParts(hint), V2.statusRich(lime, rest), V2.tripElapsed(shownAtMs,
	nowMs, sentAt, serverNow), V2.rosterLabel(roster, shown), V2.readArriving(gui)
""",
)
edit(
    """local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")""",
    """local ContentProvider = game:GetService("ContentProvider")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")""",
)
edit(
    """local TweenService = game:GetService("TweenService")

local V2 = {}""",
    """local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local V2 = {}""",
)

# ------------------------------------------------------------------------------------------------ beats
edit(
    """	ShortReadyHold = 0.15,
	ShortBlurDur = 0.8,
}
V2.T = T""",
    """	ShortReadyHold = 0.15,
	ShortBlurDur = 0.8,
	-- (2026-10-20, matchmaking) the teleport screen (Variant "Teleport"; notes/mm-teleport.md §2.1, §3), from its first frame
	TeleportUiIn = 0.26, -- the dev, the bubble and the block slide up (the join's UiIn is 0.40)
	DotsAt = 0.14, -- the dots land 0 -> 1.18 -> 1 (0.12 + 0.16 s), DotStagger apart; then the flipbook takes over
	DotStagger = 0.07,
	TeleportLine = 0.48, -- the tip starts typing (short tips: typed well before the hand-off)
	SolidAfter = 1.5, -- the backdrop turns solid by itself this long after the first frame (Joining does it sooner)
	SolidDur = 0.5,
	TeleportBlur = 22, -- Lighting.TeleportBlur under the tint
	TeleportOrder = 69, -- DisplayOrder: over every screen, under the ink transitions (70) so a wipe opens onto it
	DotFrames = 24, -- the flipbook: 24 frames of the 1.2 s wave, 3 x 8 cells of 340 x 120 (Dots.Sheet)
	DotCycle = 1.2,
	TravelFrame = 8, -- a travel picture's still frame before the dots have landed
	-- arriving (Variant "Match" / "Return"), from the take-over
	ArriveWait = 1.0, -- the arriving copy stays up at most this long while this screen's pictures load
	ArriveLabel = 0.05, -- LOADING stamps and the % shows
	ArriveLine = 0.2, -- the new line starts typing
	PopAt = 0.30, -- the dots pop (x1.32 in 0.07 s, DotStagger apart, 7 droplets each) ...
	ArriveLogo = 0.37, -- ... as the logo lands in their spot
	StampDur = 0.3, -- a label change stamps 1.3 -> 0.96 -> 1
	SplitDur = 0.3, -- the bar splits into the roster's seats
	BotGap = 0.25, -- bots take their seats one after another
	RosterHold = 0.6, -- the roster's last label stays at least this long before READY!
	MatchBlur = 14, -- the Match reveal blur stops here (the Equip frame opens with its own blur and scrim)
	MatchBlurHold = 3, -- then clears over BlurDur (LoadingScreen.ReleaseRevealBlur ends it sooner)
	TripMax = 120, -- a trip clock outside 0..TripMax s is not believed (the minimum then counts from this screen)
}
V2.T = T""",
)

# ------------------------------------------------------------------------------------------------ texts and pure helpers
edit(
    """V2.ShotLine = "Nice shot!"
""",
    """V2.ShotLine = "Nice shot!"

-- (2026-10-20, matchmaking) the teleport and arrival texts (notes/mm-teleport.md §7 drafts)
V2.Labels = {
	Loading = "LOADING",
	Ready = "READY!",
	Teleporting = "TELEPORTING",
	Returning = "RETURNING TO LOBBY",
	Waiting = "WAITING FOR PLAYERS",
	Bots = "ADDING BOTS",
	VsBots = "YOU VS BOTS",
}
-- the teleport screen's one tip (short: typed before the hand-off), by the match's mode
V2.TeleportTips = {
	Duel = "Tip: Duels are first to 3 rounds. No respawns in a round!",
	Solo = "Tip: solo matches are you vs bots. Try a new gun!",
	CaptureTheFlag = "Tip: grab their flag and carry it home to score!",
	TeamDeathmatch = "Tip: stick with your team. Every splat counts!",
	FreeForAll = "Tip: everyone's a rival here. Keep moving!",
	Return = "GG! Your coins and quest progress are saved.",
	Default = "Tip: your loadout comes with you.",
}
V2.ArriveLines = {
	Match = "Hey! You made it. Grab your gun, the round starts soon.",
	Return = "Win or lose, the next one's yours.",
}
V2.RetryNote = "Teleport failed, retrying..."
-- display names when the hint brings none (TeleportScreen sends the catalog's names as Hint.ModeName / Hint.MapName)
V2.ModeNames = {
	Duel = "DUEL",
	TeamDeathmatch = "TEAM DEATHMATCH",
	CaptureTheFlag = "CAPTURE THE FLAG",
	FreeForAll = "FREE FOR ALL",
	TurfWar = "TURF WAR",
	GunGame = "GUN GAME",
}
V2.MapNames = {
	Tidewater = "TIDEWATER",
	TidewaterPlaza = "TIDEWATER PLAZA",
	TestingMap = "TESTING MAP",
	Starter1v1 = "STARTER ARENA 1V1",
	Starter2v2 = "STARTER ARENA 2V2",
	Starter3v3 = "STARTER ARENA 3V3",
	Starter4v4 = "STARTER ARENA 4V4",
}
local LIME = Color3.fromRGB(178, 240, 44)
V2.Ink = {
	Lime = LIME, -- the lobby's ink: the dots, the mode, a full roster count
	Bot = Color3.fromRGB(176, 182, 200), -- a bot's seat
	Other = Color3.fromRGB(201, 195, 255), -- another player in free-for-all
	Teams = { Color3.fromRGB(255, 138, 20), Color3.fromRGB(47, 91, 255) }, -- before the match has its own team colours
}
""",
)

edit(
    """-- droplets: { angle, distance, size, delay, hold }, seeded""",
    """-- (2026-10-20, matchmaking) "CaptureTheFlag" -> "CAPTURE THE FLAG", "Starter1v1" -> "STARTER 1V1"
function V2.words(id: string): string
	local spaced = string.gsub(id, "(%l)(%u)", "%1 %2")
	spaced = string.gsub(spaced, "(%a)(%d)", "%1 %2")
	return string.upper(spaced)
end

-- The match's mode as the screen says it: "2V2 DUEL", "SOLO FREE FOR ALL", "TEAM DEATHMATCH" (nil = unknown)
function V2.modeText(hint: any): string?
	if type(hint) ~= "table" then
		return nil
	end
	local queue: string? = if type(hint.QueueId) == "string" and hint.QueueId ~= "" then hint.QueueId else nil
	local modeId: string? = if type(hint.ModeId) == "string" and hint.ModeId ~= "" then hint.ModeId else nil
	local name: string? = nil
	if type(hint.ModeName) == "string" and hint.ModeName ~= "" then
		name = string.upper(hint.ModeName)
	elseif modeId ~= nil then
		name = V2.ModeNames[modeId] or V2.words(modeId)
	elseif queue ~= nil then
		name = V2.words((string.gsub(queue :: string, "^Quick", "")))
	end
	local duel = modeId == "Duel" or (queue ~= nil and string.match(queue :: string, "^Duels%d") ~= nil)
	if duel then
		local size = tonumber(hint.TeamSize) or tonumber(string.match(queue or "", "^Duels(%d)"))
		if modeId == nil and type(hint.ModeName) ~= "string" then
			name = "DUEL"
		end
		if size ~= nil then
			name = string.format("%dV%d %s", size, size, name or "DUEL")
		end
	end
	if name ~= nil and hint.Solo == true then
		name = "SOLO " .. (name :: string)
	end
	return name
end

-- The match's map as the screen says it: "TIDEWATER" (nil = unknown)
function V2.mapText(hint: any): string?
	if type(hint) ~= "table" then
		return nil
	end
	if type(hint.MapName) == "string" and hint.MapName ~= "" then
		return string.upper(hint.MapName)
	end
	local id = hint.MapId
	if type(id) ~= "string" or id == "" then
		return nil
	end
	return V2.MapNames[id] or V2.words(id)
end

-- The status line's two parts (lime, the rest): ("2V2 DUEL", "  ·  TIDEWATER"); a return: the reward line
-- ("+60 COINS", "  ·  quests saved") or ("BACK TO THE LOBBY", "")
function V2.statusParts(hint: any): (string, string)
	if type(hint) == "table" and hint.Kind == "Return" then
		local line = if type(hint.RewardLine) == "string" and hint.RewardLine ~= "" then hint.RewardLine else nil
		if line == nil then
			return "BACK TO THE LOBBY", ""
		end
		local first, rest = string.match(line :: string, "^(.-)%s*\\u{00B7}%s*(.+)$")
		if first ~= nil and rest ~= nil and first ~= "" then
			return first, "  \\u{00B7}  " .. rest
		end
		return line :: string, ""
	end
	local mode, map = V2.modeText(hint), V2.mapText(hint)
	if mode ~= nil and map ~= nil then
		return mode :: string, "  \\u{00B7}  " .. (map :: string)
	end
	return mode or map or "MATCH", ""
end

local function escapeRich(text: string): string
	return (string.gsub(string.gsub(string.gsub(text, "&", "&amp;"), "<", "&lt;"), ">", "&gt;"))
end

-- The status line as RichText: the lime part, the rest in white at 80 %
function V2.statusRich(lime: string, rest: string): string
	local out = '<font color="#B2F02C">' .. escapeRich(lime) .. "</font>"
	if rest ~= "" then
		out ..= '<font transparency="0.2">' .. escapeRich(rest) .. "</font>"
	end
	return out
end

-- The dots' flipbook frame (0 .. DotFrames - 1) `g` s after it started (any frame reads as "working" when frozen)
function V2.dotFrame(g: number): number
	local u = (g % T.DotCycle) / T.DotCycle
	return math.clamp(math.floor(u * T.DotFrames), 0, T.DotFrames - 1)
end

-- Dot i (1..3, left to right) at `g`: 0 at rest .. 1 swollen (the sheet's wave: one swell 0.6 s, 0.2 s apart, sin^2)
function V2.dotBump(g: number, i: number): number
	local u = ((g - (i - 1) * 0.2) % T.DotCycle) / 0.6
	if u >= 1 then
		return 0
	end
	return math.sin(math.pi * u) ^ 2
end

-- A label change, `u` s after it: 1.3 -> 0.96 -> 1 (StampDur)
function V2.stamp(u: number): number
	if u < 0 or u >= T.StampDur then
		return 1
	end
	if u < 0.1 then
		return lerp(1.3, 0.96, outQuart(u / 0.1))
	end
	return lerp(0.96, 1, outCubic(clamp01((u - 0.1) / 0.2)))
end

-- Seconds since the teleport screen's first frame: its ShownAt stamp (this machine's clock, ms) first, else the
-- lobby server's SentAt (server time, s). nil when neither is known or believable (0 .. TripMax).
function V2.tripElapsed(shownAtMs: number?, nowMs: number, sentAt: number?, serverNow: number?): number?
	if type(shownAtMs) == "number" then
		local e = (nowMs - shownAtMs) / 1000
		if e >= 0 and e <= T.TripMax then
			return e
		end
	end
	if type(sentAt) == "number" and type(serverNow) == "number" then
		local e = serverNow - sentAt
		if e >= 0 and e <= T.TripMax then
			return e
		end
	end
	return nil
end

-- The roster's label: players still coming -> WAITING FOR PLAYERS; bots taking seats -> ADDING BOTS; a full match of
-- you and bots -> YOU VS BOTS. roster = { Total, Slots = { { In, Bot?, You?, Ink? } } }, shown = seats shown filled.
function V2.rosterLabel(roster: any, shown: number): string
	local total = tonumber(roster.Total) or 0
	local humans, bots = 0, 0
	for _, slot in (roster.Slots or {}) :: { any } do
		if slot.In == true then
			if slot.Bot == true then
				bots += 1
			else
				humans += 1
			end
		end
	end
	if total > 0 and shown >= total and bots > 0 and humans <= 1 then
		return V2.Labels.VsBots
	end
	if bots > 0 then
		return V2.Labels.Bots
	end
	return V2.Labels.Waiting
end

-- droplets: { angle, distance, size, delay, hold }, seeded""",
)

edit(
    """local SPLAT_DROPS = makeDrops(12, 13, { 0.25, 0.6 }, { 12, 24 })
""",
    """local SPLAT_DROPS = makeDrops(12, 13, { 0.25, 0.6 }, { 12, 24 })
-- (2026-10-20, matchmaking) the dots' pop (7 a dot) and a seat splatting in (6)
local DOT_DROPS = {
	makeDrops(7, 40, { 0.6, 1.6 }, { 9, 17 }),
	makeDrops(7, 41, { 0.6, 1.6 }, { 9, 17 }),
	makeDrops(7, 42, { 0.6, 1.6 }, { 9, 17 }),
}
local SEG_DROPS = makeDrops(6, 70, { 0.3, 0.9 }, { 7, 12 })
""",
)

edit(
    """local function P(x: number, y: number): UDim2
	return UDim2.fromScale(x / 1920, y / 1080)
end
""",
    """local function P(x: number, y: number): UDim2
	return UDim2.fromScale(x / 1920, y / 1080)
end

-- (2026-10-20, matchmaking) What an arrival takes over from the arriving copy (a teleport screen's Snapshot): the
-- TeleportMeta StringValue's JSON, the stamped attributes over it, and whatever is still missing read off its parts.
-- nil when the copy is not a teleport screen. Keys: ShownAt (ms), Dev, Line, Fill, Label, Status, DotsFrame, GuiT.
function V2.readArriving(gui: Instance?): { [string]: any }?
	if gui == nil or not gui:IsA("ScreenGui") or find(gui, "Fader.Board") == nil then
		return nil
	end
	local info: { [string]: any } = {}
	local meta = gui:FindFirstChild("TeleportMeta")
	if meta ~= nil and meta:IsA("StringValue") then
		local ok, decoded = pcall(function(): any
			return HttpService:JSONDecode(meta.Value)
		end)
		if ok and type(decoded) == "table" then
			info = decoded
		end
	end
	local shownAt = gui:GetAttribute("ShownAt")
	if type(shownAt) == "number" then
		info.ShownAt = shownAt
	end
	for _, key in { "Dev", "Line", "Fill", "Label", "Status", "DotsFrame", "GuiT" } do
		local value = gui:GetAttribute("Teleport" .. key)
		if value ~= nil then
			info[key] = value
		end
	end
	local board = find(gui, "Fader.Board")
	if info.Dev == nil then
		local tag = find(board, "Bubble.Tag")
		local name = if tag ~= nil and tag:IsA("TextLabel") then string.match(tag.Text, "^(%a+)") else nil
		for _, d in V2.Devs do
			if name ~= nil and string.upper(name) == d.Name then
				info.Dev = d.Id
			end
		end
	end
	if info.Line == nil then
		local text = find(board, "Bubble.Text")
		info.Line = if text ~= nil and text:IsA("TextLabel") and text.Text ~= "" then text.Text else nil
	end
	if info.Label == nil then
		local label = find(board, "Loading.Label")
		info.Label = if label ~= nil and label:IsA("TextLabel") then label.Text else nil
	end
	if info.Status == nil then
		local status = find(board, "Loading.Status")
		info.Status = if status ~= nil and status:IsA("TextLabel") then status.Text else nil
	end
	if info.Fill == nil then
		local fill = find(board, "Loading.Bar.Fill")
		info.Fill = if fill ~= nil and fill:IsA("Frame") and fill.Visible then math.clamp(fill.Size.X.Scale * 420 / 412, 0, 1) else 0
	end
	if info.DotsFrame == nil then
		local sheet = find(board, "Dots.Sheet")
		if sheet ~= nil and sheet:IsA("ImageLabel") then
			info.DotsFrame = math.floor(sheet.ImageRectOffset.Y / 120 + 0.5) * 3 + math.floor(sheet.ImageRectOffset.X / 340 + 0.5)
		end
	end
	return info
end
""",
)

# ------------------------------------------------------------------------------------------------ V2.new: options
edit(
    """	local o = options or {}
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
""",
    """	local o = options or {}
	local template = o.TemplateV2 or script.Parent.Parent:FindFirstChild("LoadingGuiV2")
	assert(template ~= nil and template:IsA("ScreenGui"), "LoadingScreen.V2: no LoadingGuiV2 template")
	-- (2026-10-20, matchmaking) the variant: nil (the join) | "Teleport" | "Match" | "Return"
	local variant: string? = if o.Variant == "Teleport" or o.Variant == "Match" or o.Variant == "Return" then o.Variant else nil
	local teleport = variant == "Teleport"
	local arrival = variant == "Match" or variant == "Return"
	local hint: { [string]: any } = if type(o.Hint) == "table" then o.Hint else {}
	local inherit: { [string]: any }? = if arrival then V2.readArriving(o.Arriving) else nil
	-- the Match variant follows its own stages (the core's MatchStages: Roster instead of Lobby)
	local Progress, Times = core.Progress, core.Times
	local Stages = if variant == "Match" and core.MatchStages ~= nil then core.MatchStages else core.Stages
	local clock = o.Clock or os.clock
	local detached = o.Detached == true -- (2026-10-20) a teleport screen posed for a travel picture, never shown
	local manual = o.Manual == true or detached
	local watch = if o.Watch ~= nil then o.Watch elseif teleport then false else not manual
	local reduced = if o.Reduced ~= nil then o.Reduced else reducedMotion(core)
	local low = if o.Low ~= nil then o.Low else lowGraphics()
	local mode = o.Mode or (if RunService:IsStudio() then core.StudioMode() else "Full")
	local short = mode == "Short" and variant == nil -- the trip's screens keep their own beats in Studio too
	local minAttr = if script.Parent ~= nil then script.Parent:GetAttribute("MinSeconds") else nil
	local minSeconds = tonumber(o.MinSeconds) or tonumber(minAttr) or T.MinSeconds
	local readyHold = if short then T.ShortReadyHold else T.ReadyHold
	-- the earliest READY so that the screen is gone at minSeconds; the bar is paced to fill just before it
	-- ((2026-10-20) an arrival counts from the teleport screen's first frame: computeMinimum below)
	local readyEarliest = math.max(0, minSeconds - readyHold - T.FadeDur)
	local fillBy = math.max(0.5, readyEarliest - 0.25)
	local tripElapsed: number? = nil
	local uiIn = if teleport then T.TeleportUiIn else T.UiIn
	local rng = Random.new(o.Seed or (os.clock() * 1000))
	local dev: Dev = V2.Devs[rng:NextInteger(1, #V2.Devs)]
	local wantDev = o.Dev or (if inherit ~= nil then inherit.Dev else nil)
	for _, d in V2.Devs do
		if wantDev == d.Id then
			dev = d
		end
	end
	local rare = if o.Rare ~= nil then o.Rare elseif variant ~= nil then false else rng:NextNumber() < T.RareChance
""",
)

# ------------------------------------------------------------------------------------------------ the parts
edit(
    """	local loading = find(board, "Loading") :: Frame
	local devFrame = find(board, "Dev") :: Frame
""",
    """	local loading = find(board, "Loading") :: Frame
	local devFrame = find(board, "Dev") :: Frame
	-- (2026-10-20, matchmaking) the teleport parts (tp/code/build_teleport_parts.lua); absent = the join only
	local tint = find(gui, "Fader.Tint") :: Frame?
	local tintVignette = if tint ~= nil then find(tint, "Vignette") :: ImageLabel? else nil
	local dotsFrame = find(board, "Dots") :: Frame?
	local dotsSheet = if dotsFrame ~= nil then find(dotsFrame, "Sheet") :: ImageLabel? else nil
	local dotsGlow = if dotsFrame ~= nil then find(dotsFrame, "Glow") :: ImageLabel? else nil
	local segFrame = find(loading, "Segments") :: Frame?
	assert(not teleport or (tint ~= nil and dotsFrame ~= nil and segFrame ~= nil), "LoadingScreen.V2: the template has no teleport parts")
""",
)

edit(
    """	table.insert(backParts, backdrop)
	table.sort(splatsBack, function(a, b)
		return a.Name < b.Name
	end)
""",
    """	table.insert(backParts, backdrop)
	table.sort(splatsBack, function(a, b)
		return a.Name < b.Name
	end)
	-- (2026-10-20, matchmaking) the dots' discs and droplets, the roster's seats and droplets
	type Disc = { Frame: Frame, Stroke: UIStroke?, Gloss: Frame?, Under: Frame? }
	local discs: { Disc } = {}
	local dotDrops: { GuiObject } = {}
	if dotsFrame ~= nil then
		for i = 1, 3 do
			local f = find(dotsFrame, "Pop" .. i) :: Frame?
			if f ~= nil then
				table.insert(discs, { Frame = f, Stroke = f:FindFirstChildOfClass("UIStroke"), Gloss = find(f, "Gloss"), Under = find(f, "Under") })
			end
		end
		dotDrops = list(find(dotsFrame, "Drops"), 21)
	end
	type Seat = { Frame: Frame, Back: Frame, Ink: Frame, Pop: UIScale, Shade: UIGradient, Gloss: Frame, Flash: Frame, You: TextLabel, Color: Color3? }
	local seats: { Seat } = {}
	local segDrops: { GuiObject } = {}
	if segFrame ~= nil then
		for i = 1, 8 do
			local f = find(segFrame, "Seg" .. i) :: Frame?
			if f ~= nil then
				local ink = find(f, "Ink") :: Frame
				table.insert(seats, {
					Frame = f, Back = find(f, "Back"), Ink = ink, Pop = find(ink, "Pop"), Shade = find(ink, "Shade"),
					Gloss = find(ink, "Gloss"), Flash = find(ink, "Flash"), You = find(ink, "You"), Color = nil,
				})
			end
		end
		segDrops = list(find(segFrame, "Drops"), 12)
	end
""",
)

# ------------------------------------------------------------------------------------------------ state
edit(
    """	local progress = Progress.new()
	local startedAt = clock()
	local now = startedAt
	local phase = "Waiting"
""",
    """	local progress = Progress.new(Stages)
	local startedAt = clock()
	local now = startedAt
	local phase = if teleport then "Teleport" elseif inherit ~= nil then "Arriving" else "Waiting"
""",
)
edit(
    """	local entryAt: number? = nil -- the bubble's current entry start (for the pop)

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
""",
    """	local entryAt: number? = nil -- the bubble's current entry start (for the pop)
	-- (2026-10-20, matchmaking) the variants' state
	local offset = 0 -- (arrival) the visual clock's lead over the real one: the teleport screen's clock carries on
	local t0 = 0 -- the visual clock at the take-over (0: no arriving copy)
	local fill0 = if inherit ~= nil then math.clamp(tonumber(inherit.Fill) or 0, 0, 1) else 0
	paced, fillShown, lastTarget = fill0, fill0, 0
	local travel = false -- render a travel picture (solid, typed, still dots)
	local shownAtMs = DateTime.now().UnixTimestampMillis -- this screen's first frame (a teleport screen's ShownAt)
	local labelText = if teleport then (if hint.Kind == "Return" then V2.Labels.Returning else V2.Labels.Teleporting)
		elseif inherit ~= nil and type(inherit.Label) == "string" and inherit.Label ~= "" then inherit.Label
		else V2.Labels.Loading
	local labelAt = -math.huge
	local numberShown = if variant == nil then "percent" elseif inherit == nil and arrival then "percent" else "none"
	local pendingLabel: { At: number, Text: string, Number: string? }? = nil
	local statusLime, statusRest = V2.statusParts(hint)
	local statusRich = if type(o.Status) == "string" then o.Status
		elseif inherit ~= nil and type(inherit.Status) == "string" and inherit.Status ~= "" then inherit.Status
		else V2.statusRich(statusLime, statusRest)
	local noteText: string? = nil
	local solid = { At = -math.huge, From = if teleport then 0 else 1, To = if teleport then 0 else 1 }
	local solidOnAt: number? = nil
	local autoSolid = not teleport
	local teleBlur: BlurEffect? = nil
	local dotsLandAt: number? = if teleport then T.DotsAt elseif inherit ~= nil then -math.huge else nil
	local flipStart = if teleport then T.DotsAt + 2 * T.DotStagger + 0.28 else 0
	local popAt: number? = nil
	local roster: any = nil
	local rosterOn, rosterAt, rosterTotal, rosterLabelAt = false, 0, 0, -math.huge
	local slotIn: { [number]: number } = {}
	local slotPool: { [number]: number } = {}
	local arrivals, lastBotAt, shownIn, countAt = 0, -math.huge, 0, -math.huge
	local widthCache: { [string]: number } = {}

	local function real(): number
		return now - startedAt
	end
	local function seconds(): number
		return now - startedAt + offset
	end
	local function note(text: string)
		table.insert(log, string.format("%.2f %s", real(), text))
	end
	local function stamp(name: string, value: any)
		if teleport then
			return -- (2026-10-20) not the join's screen: the PlayerGui stamps stay the join's
		end
		local parent = gui.Parent
		if parent ~= nil and parent:IsA("PlayerGui") then
			parent:SetAttribute(name, value)
		end
	end
	-- (2026-10-20) the board's height in pixels; a detached screen (a travel picture) takes the camera's view
	local function boardHeight(): number
		local h = board.AbsoluteSize.Y
		if h > 0 then
			return h
		end
		local view = o.ViewSize
		if typeof(view) == "Vector2" and view.X > 0 and view.Y > 0 then
			return math.min(view.Y, view.X * 9 / 16)
		end
		return 0
	end
	-- (2026-10-20) a label's width in design px (FredokaOne)
	local function textWidth(text: string, size: number): number
		local key = size .. "\\0" .. text
		local cached = widthCache[key]
		if cached ~= nil then
			return cached
		end
		local ok, measured = pcall(function(): Vector2
			return TextService:GetTextSize(text, size, Enum.Font.FredokaOne, Vector2.new(10000, 1000))
		end)
		local w = if ok then measured.X else #text * size * 0.55
		widthCache[key] = w
		return w
	end
	local function setLabel(text: string, at: number)
		if text ~= labelText then
			labelText = text
			labelAt = at
		end
	end
	-- (2026-10-20) the teleport screen's backdrop: 0 = the tint over the world .. 1 = v2's solid backdrop
	local function solidK(t: number): number
		return lerp(solid.From, solid.To, clamp01((t - solid.At) / T.SolidDur))
	end
	local function setSolid(on: boolean, t: number)
		local target = if on then 1 else 0
		if solid.To == target then
			return
		end
		solid = { At = t, From = solidK(t), To = target }
		if on and solidOnAt == nil then
			solidOnAt = t
		end
	end
""",
)
edit(
    """	local function scaleText()
		local k = board.AbsoluteSize.Y / 1080""",
    """	local function scaleText()
		local k = boardHeight() / 1080""",
)

# ------------------------------------------------------------------------------------------------ render
edit(
    """		local dip = if readyAt ~= nil and not reduced then 1 - 0.03 * math.sin(math.pi * clamp01((t - readyAt - 0.04) / 0.26)) else 1
		-- backdrop: glows drift like a lava lamp, the faint splats land and drift (v1's motion)
		for _, part in backParts do
			local r = rest[part]
			part.BackgroundTransparency = 1 - (1 - r.Bg) * fade
			if part:IsA("ImageLabel") then
				part.ImageTransparency = 1 - (1 - r.Image) * fade
			end
		end""",
    """		local dip = if readyAt ~= nil and not reduced then 1 - 0.03 * math.sin(math.pi * clamp01((t - readyAt - 0.04) / 0.26)) else 1
		-- (2026-10-20) the teleport screen: v2's backdrop over the world only once it is solid; the tint until then
		local bk = if teleport and not travel then solidK(t) else 1
		local bfade = fade * bk
		if tint ~= nil then
			tint.Visible = bk < 0.999
			if bk < 0.999 then
				tint.BackgroundTransparency = 1 - (1 - rest[tint].Bg) * (1 - bk) * fade
				if tintVignette ~= nil then
					tintVignette.ImageTransparency = 1 - (1 - rest[tintVignette].Image) * (1 - bk) * fade
				end
			end
		end
		-- backdrop: glows drift like a lava lamp, the faint splats land and drift (v1's motion)
		for _, part in backParts do
			local r = rest[part]
			part.BackgroundTransparency = 1 - (1 - r.Bg) * bfade
			if part:IsA("ImageLabel") then
				part.ImageTransparency = 1 - (1 - r.Image) * bfade
			end
		end""",
)
edit(
    """			g.ImageTransparency = 1 - (1 - r.Image) * fade * clamp01(t / 0.35)""",
    """			g.ImageTransparency = 1 - (1 - r.Image) * bfade * clamp01(t / 0.35)""",
)
edit(
    """				s.ImageTransparency = 1 - (1 - r.Image) * clamp01(u / 0.15) * fade""",
    """				s.ImageTransparency = 1 - (1 - r.Image) * clamp01(u / 0.15) * bfade""",
)
edit(
    """				local k = board.AbsoluteSize.Y / 1080
				ringStroke.Thickness = (18 * (1 - ru) + 1) * k""",
    """				local k = boardHeight() / 1080
				ringStroke.Thickness = (18 * (1 - ru) + 1) * k""",
)
# the dots go in before the dev (they sit over the logo's spot; the logo lands as they pop)
edit(
    """		-- the dev
		local enter = outQuint(clamp01((t - T.UiIn) / T.UiInDur))""",
    """		-- (2026-10-20) the three gooey ink dots
		renderDots(t, fade)

		-- the dev
		local enter = if travel then 1 else outQuint(clamp01((t - uiIn) / T.UiInDur))""",
)
edit(
    """		local devA = (if reduced then clamp01((t - T.UiIn) / 0.3) else 1) * fade""",
    """		local devA = (if reduced and not travel then clamp01((t - uiIn) / 0.3) else 1) * fade""",
)
edit(
    """		local entry = V2.line(entries, t)
		local bubbleIn = t - (T.UiIn + 0.3)
		if entry == nil or bubbleIn <= 0 then""",
    """		-- (2026-10-20) a travel picture shows the last line, typed in full
		local entry = if travel then entries[#entries] else V2.line(entries, t)
		local bubbleIn = if travel then 99 else t - (uiIn + 0.3)
		if entry == nil or bubbleIn <= 0 then""",
)
edit(
    """			lineLabel.MaxVisibleGraphemes = V2.typed(e.Text, t - e.At)""",
    """			lineLabel.MaxVisibleGraphemes = if travel then -1 else V2.typed(e.Text, t - e.At)""",
)
edit(
    """			pop.Scale = if reduced then 1 else land(bubbleIn, 0.6, 1.05, 0.12, 0.2) * punch(age, peak, 0.06, 0.18)""",
    """			pop.Scale = if reduced or travel then 1 else land(bubbleIn, 0.6, 1.05, 0.12, 0.2) * punch(age, peak, 0.06, 0.18)""",
)
edit(
    """		local lk = outQuint(clamp01((t - T.UiIn) / T.UiInDur))
		local la = (if reduced then clamp01((t - T.UiIn) / 0.3) else lk) * fade
		loading.Position = rest[loading].Position + UDim2.fromScale(0, (if reduced then 0 else (1 - lk) * 140) / 1080)
		local ready = readyAt ~= nil and t >= readyAt
		label.Text = if ready then "READY!" else "LOADING"
		local rp = if ready and not reduced then punch(t - (readyAt :: number), 1.18, 0.06, 0.22) else 1
		label.TextSize = math.max(1, math.floor((tonumber(label:GetAttribute("BaseTextSize")) or 36) * board.AbsoluteSize.Y / 1080 * rp + 0.5))
		label.TextTransparency = 1 - la
		percent.Text = math.floor(fillValue * 100 + 0.5) .. "%"
		percent.TextTransparency = 1 - la""",
    """		local lk = if travel then 1 else outQuint(clamp01((t - uiIn) / T.UiInDur))
		local la = (if reduced and not travel then clamp01((t - uiIn) / 0.3) else lk) * fade
		loading.Position = rest[loading].Position + UDim2.fromScale(0, (if reduced then 0 else (1 - lk) * 140) / 1080)
		local ready = readyAt ~= nil and t >= readyAt
		if variant == nil then
			label.Text = if ready then "READY!" else "LOADING"
			local rp = if ready and not reduced then punch(t - (readyAt :: number), 1.18, 0.06, 0.22) else 1
			label.TextSize = math.max(1, math.floor((tonumber(label:GetAttribute("BaseTextSize")) or 36) * board.AbsoluteSize.Y / 1080 * rp + 0.5))
			label.TextTransparency = 1 - la
			percent.Text = math.floor(fillValue * 100 + 0.5) .. "%"
			percent.TextTransparency = 1 - la
		else
			renderLabel(t, fillValue, la, ready)
		end
		-- (2026-10-20) the roster's seats take the bar's place: the fill fades out as they come in
		local lf = la * (1 - splitK(t))""",
)
edit(
    """		fillFrame.BackgroundTransparency = 1 - la
		gloss.BackgroundTransparency = 1 - 0.28 * la
		stripes.BackgroundTransparency = 1 - 0.16 * la""",
    """		fillFrame.BackgroundTransparency = 1 - lf
		gloss.BackgroundTransparency = 1 - 0.28 * lf
		stripes.BackgroundTransparency = 1 - 0.16 * lf""",
)
edit(
    """		flash.BackgroundTransparency = if ready then 1 - 0.7 * clamp01(1 - (t - (readyAt :: number)) / 0.35) * la else 1""",
    """		flash.BackgroundTransparency = if ready then 1 - 0.7 * clamp01(1 - (t - (readyAt :: number)) / 0.35) * lf else 1""",
)
edit(
    """		head.ImageTransparency = if fillValue > 0.01 then 1 - la else 1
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
	end""",
    """		head.ImageTransparency = if fillValue > 0.01 then 1 - lf else 1
		if variant ~= nil then
			renderStatus(la)
			renderSeats(t, la)
			return
		end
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
	end""",
)

# the variant renderers, defined before render (render calls them)
edit(
    """	-- one frame: everything from the screen's clock `t` (s since it showed) and the bar's fill
	local function render(t: number, fillValue: number)""",
    """	------------------------------------------------------------------------------------------------
	-- (2026-10-20, matchmaking) the variants' parts
	------------------------------------------------------------------------------------------------
	local DOT_DT = T.DotCycle / T.DotFrames

	-- the flipbook frame the dots show at `t` (a travel picture: the current one, or TravelFrame before they landed)
	local function dotsFrameAt(t: number): number
		if t < flipStart then
			return T.TravelFrame
		end
		return V2.dotFrame(t - flipStart)
	end

	-- the three dots: they land as discs, wave as the flipbook, and on arrival pop into droplets one after another
	local function renderDots(t: number, fade: number)
		if dotsFrame == nil then
			return
		end
		local landAt = dotsLandAt
		local over = popAt ~= nil and t >= (popAt :: number) + 2 * T.DotStagger + 0.8
		local on = travel or (landAt ~= nil and t >= landAt and not over)
		dotsFrame.Visible = on
		if not on then
			return
		end
		local landing = not travel and landAt ~= nil and t < flipStart
		local popping = not travel and popAt ~= nil and t >= (popAt :: number)
		local frameIx = dotsFrameAt(t)
		if dotsSheet ~= nil then
			dotsSheet.Visible = not landing and not popping
			dotsSheet.ImageRectOffset = Vector2.new((frameIx % 3) * 340, math.floor(frameIx / 3) * 120)
			dotsSheet.ImageTransparency = 1 - fade
		end
		local glowA = 1
		if landing then
			glowA = clamp01((t - (landAt :: number)) / 0.2)
		elseif popping then
			glowA = 1 - clamp01((t - (popAt :: number)) / 0.25)
		end
		if dotsGlow ~= nil then
			dotsGlow.ImageTransparency = 1 - (1 - rest[dotsGlow].Image) * glowA * fade
		end
		-- the wave at the pop: the frame the sheet showed last, so the discs take over in place
		local g = if popping then V2.dotFrame((popAt :: number) - flipStart) * DOT_DT else 0
		for i, disc in discs do
			local show, s, b = false, 1, 0
			if landing then
				s = land(t - (landAt :: number) - (i - 1) * T.DotStagger, 0, 1.18, 0.12, 0.16)
				show = s > 0.001
			elseif popping then
				b = V2.dotBump(g, i)
				local age = t - (popAt :: number) - (i - 1) * T.DotStagger
				if age < 0.07 then
					show = true
					s = if age <= 0 or reduced then 1 else lerp(1, 1.32, outQuart(age / 0.07))
				end
			end
			disc.Frame.Visible = show
			if show then
				local r = (21 + 13 * b) * s
				disc.Frame.Position = UDim2.fromScale(0.5 + (i - 2) * 66 / 340, 0.5 + (2 - 6 * b) / 120)
				disc.Frame.Size = UDim2.fromScale(2 * r * (1 + 0.06 * b) / 340, 2 * r * (1 - 0.05 * b) / 120)
				disc.Frame.BackgroundTransparency = 1 - fade
				if disc.Stroke ~= nil then
					disc.Stroke.Transparency = 1 - fade
				end
				if disc.Gloss ~= nil then
					disc.Gloss.BackgroundTransparency = 1 - (1 - rest[disc.Gloss].Bg) * fade
				end
				if disc.Under ~= nil then
					disc.Under.BackgroundTransparency = 1 - (1 - rest[disc.Under].Bg) * fade
				end
			end
		end
		-- the pop's droplets: 7 a dot, white and lime
		for i = 1, 3 do
			local age = if popping then t - (popAt :: number) - (i - 1) * T.DotStagger else -1
			local b = V2.dotBump(g, i)
			local centre = Vector2.new(170 + (i - 2) * 66, 62 - 6 * b)
			for j = 1, 7 do
				local part = dotDrops[(i - 1) * 7 + j]
				if part == nil then
					continue
				end
				local offset, w, h, rot, a = nil, 0, 0, 0, 0
				if age > 0 and not low then
					offset, w, h, rot, a = dropAt(age, DOT_DROPS[i][j], 32, 1, 260)
				end
				if offset == nil then
					part.BackgroundTransparency = 1
				else
					local p = centre + (offset :: Vector2)
					part.Position = UDim2.fromScale(p.X / 340, p.Y / 120)
					part.Size = UDim2.fromScale(w / 340, h / 120)
					part.Rotation = rot
					part.BackgroundTransparency = 1 - a * fade
				end
			end
		end
	end

	-- the roster's split: 0 (the bar) .. 1 (the seats)
	local function splitK(t: number): number
		if not rosterOn then
			return 0
		end
		return outCubic(clamp01((t - rosterAt) / T.SplitDur))
	end

	-- a seat's ink: the snapshot's, else bots grey, else the team's fallback
	local function inkOf(slot: any): Color3
		if slot ~= nil and typeof(slot.Ink) == "Color3" then
			return slot.Ink
		end
		if slot ~= nil and slot.Bot == true then
			return V2.Ink.Bot
		end
		return V2.Ink.Teams[1]
	end

	-- the label (36 px, or 30 px when it doesn't fit beside the number: it then reaches left of the bar), stamped on a
	-- change; the number: nothing, the %, or the roster's n/N (punched on each arrival, lime when full)
	function renderLabel(t: number, fillValue: number, la: number, ready: boolean)
		local text = if ready then V2.Labels.Ready else labelText
		local num = ""
		if rosterOn then
			num = shownIn .. "/" .. rosterTotal
		elseif ready or numberShown == "percent" then
			num = math.floor(fillValue * 100 + 0.5) .. "%"
		end
		local k = boardHeight() / 1080
		local numW = if num ~= "" then textWidth(num, 36) else 0
		local right = 1860 - (if numW > 0 then numW + 18 else 0)
		local size = 36
		local w = textWidth(text, 36)
		if w > right - 1440 then
			size = 30
			w = textWidth(text, 30)
		end
		local left = math.min(1440, right - w)
		local box = w + 8
		label.Text = text
		label.Position = UDim2.fromScale((left + box / 2 - 1430) / 440, rest[label].Position.Y.Scale)
		label.Size = UDim2.fromScale(box / 440, rest[label].Size.Y.Scale)
		local st = if travel or reduced then 1 elseif ready then punch(t - (readyAt :: number), 1.18, 0.06, 0.22) else V2.stamp(t - labelAt)
		label.TextSize = math.max(1, math.floor(size * k * st + 0.5))
		label.TextTransparency = 1 - la
		percent.Text = num
		local np = if rosterOn and not reduced and not travel then punch(t - countAt, 1.3, 0.06, 0.2) else 1
		percent.TextSize = math.max(1, math.floor(36 * k * np + 0.5))
		percent.TextColor3 = if rosterOn and shownIn >= rosterTotal then LIME else Color3.new(1, 1, 1)
		percent.TextTransparency = if num == "" then 1 else 1 - la
	end

	-- the status line: the mode (lime) and the map, 26 px shrinking to 20 px to fit the bar's width; or a note
	function renderStatus(la: number)
		local text = statusRich
		local plain = statusLime .. statusRest
		if failed then
			text = "Something went wrong. Rejoin if the game doesn't start."
			plain = text
		elseif capped then
			text = "Almost there..."
			plain = text
		elseif noteText ~= nil then
			text = escapeRich(noteText :: string)
			plain = noteText :: string
		elseif text ~= V2.statusRich(statusLime, statusRest) then
			plain = string.gsub(text, "<[^>]*>", "")
		end
		status.RichText = true
		status.TextWrapped = false
		if status.Text ~= text then
			status.Text = text
		end
		local size = 26
		while size > 20 and textWidth(plain, size) > 420 do
			size -= 1
		end
		status.TextSize = math.max(1, math.floor(size * boardHeight() / 1080 + 0.5))
		status.TextTransparency = 1 - la
	end

	-- the roster's seats over the bar: one pill per seat in its team's ink, YOU on yours, splatting in as each arrives
	function renderSeats(t: number, la: number)
		if segFrame == nil then
			return
		end
		segFrame.Visible = rosterOn
		if not rosterOn then
			return
		end
		local split = splitK(t)
		local n = math.max(1, rosterTotal)
		local gap = 6
		local sw = (412 - gap * (n - 1)) / n
		local ready = readyAt ~= nil and t >= (readyAt :: number)
		local flashA = if ready then 0.7 * clamp01(1 - (t - (readyAt :: number)) / 0.35) else 0
		local slots = if roster ~= nil and type(roster.Slots) == "table" then roster.Slots else {}
		for i, seat in seats do
			if i > rosterTotal then
				seat.Frame.Visible = false
				continue
			end
			seat.Frame.Visible = true
			local cx = 4 + (i - 1) * (sw + gap) + sw / 2
			seat.Frame.Position = UDim2.fromScale(cx / 420, 0.5)
			seat.Frame.Size = UDim2.fromScale(sw / 420, 16 / 24)
			seat.Back.BackgroundTransparency = 1 - (1 - rest[seat.Back].Bg) * la * split
			local at = slotIn[i]
			local filled = at ~= nil and t >= at
			seat.Ink.Visible = filled
			if filled then
				local slot = slots[i]
				local splatted = (at :: number) > rosterAt + 0.001
				seat.Pop.Scale = if splatted and not reduced and not travel then land(t - (at :: number), 0.25, 1.12, 0.07, 0.14) else 1
				local c = inkOf(slot)
				if seat.Color ~= c then
					seat.Color = c
					seat.Shade.Color = ColorSequence.new(
						Color3.fromRGB(math.min(255, c.R * 255 + 50), math.min(255, c.G * 255 + 50), math.min(255, c.B * 255 + 50)),
						c
					)
				end
				local a = la * split
				seat.Ink.BackgroundTransparency = 1 - a
				seat.Gloss.BackgroundTransparency = 1 - (1 - rest[seat.Gloss].Bg) * a
				seat.Flash.BackgroundTransparency = 1 - flashA * a
				seat.You.Visible = slot ~= nil and slot.You == true
				seat.You.TextTransparency = 1 - a
			end
		end
		-- the droplets of the latest arrivals (two pools of 6)
		for pool = 1, 2 do
			local best: number? = nil
			for i, p in slotPool do
				if p == pool and slotIn[i] ~= nil and t >= slotIn[i] and (best == nil or slotIn[i] > slotIn[best :: number]) then
					best = i
				end
			end
			for j = 1, 6 do
				local part = segDrops[(pool - 1) * 6 + j]
				if part == nil then
					continue
				end
				local offset, w, h, rot, a = nil, 0, 0, 0, 0
				if best ~= nil and not low and not travel then
					offset, w, h, rot, a = dropAt(t - slotIn[best :: number], SEG_DROPS[j], 26, 0.6, 160)
				end
				if offset == nil then
					part.BackgroundTransparency = 1
				else
					local cx = 4 + ((best :: number) - 1) * (sw + gap) + sw / 2
					local p = Vector2.new(cx, 12) + (offset :: Vector2)
					part.BackgroundColor3 = inkOf(slots[best :: number])
					part.Position = UDim2.fromScale(p.X / 420, p.Y / 24)
					part.Size = UDim2.fromScale(w / 420, h / 24)
					part.Rotation = rot
					part.BackgroundTransparency = 1 - a * la
				end
			end
		end
	end

	-- one frame: everything from the screen's clock `t` (s since it showed) and the bar's fill
	local function render(t: number, fillValue: number)""",
)

# forward declarations: render calls the variant renderers defined just above
edit(
    """	------------------------------------------------------------------------------------------------
	-- (2026-10-20, matchmaking) the variants' parts
	------------------------------------------------------------------------------------------------
	local DOT_DT = T.DotCycle / T.DotFrames
""",
    """	------------------------------------------------------------------------------------------------
	-- (2026-10-20, matchmaking) the variants' parts
	------------------------------------------------------------------------------------------------
	local DOT_DT = T.DotCycle / T.DotFrames
	local renderLabel: (t: number, fillValue: number, la: number, ready: boolean) -> ()
	local renderStatus: (la: number) -> ()
	local renderSeats: (t: number, la: number) -> ()
""",
)

# ------------------------------------------------------------------------------------------------ finishUp / blur
edit(
    """		if not manual then
			print("[LoadingScreen] V2 " .. dev.Id .. ": " .. table.concat(log, ", "))
		end""",
    """		if not manual and not teleport then
			print("[LoadingScreen] V2 " .. (if variant ~= nil then variant .. " " else "") .. dev.Id .. ": " .. table.concat(log, ", "))
		end""",
)
edit(
    """		local b = Instance.new("BlurEffect")
		b.Name = "LoadingRevealBlur"
		b.Size = T.BlurMax
		b.Parent = Lighting
		blur = b
		local tween""",
    """		local b = Instance.new("BlurEffect")
		b.Name = "LoadingRevealBlur"
		b.Size = T.BlurMax
		b.Parent = Lighting
		blur = b
		if variant == "Match" then
			-- (2026-10-20) the Equip frame opens at once with its own blur: this one stops at MatchBlur, then clears after
			-- MatchBlurHold unless the match flow ends it first (LoadingScreen.ReleaseRevealBlur)
			local down = TweenService:Create(b, TweenInfo.new(T.BlurDur, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out, 0, false, T.FadeDur * 0.6), { Size = T.MatchBlur })
			down.Completed:Connect(function()
				task.delay(T.MatchBlurHold, function()
					if b.Parent == nil then
						return
					end
					local out = TweenService:Create(b, TweenInfo.new(T.BlurDur, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out), { Size = 0 })
					out.Completed:Connect(function()
						b:Destroy()
					end)
					out:Play()
				end)
			end)
			down:Play()
			return
		end
		local tween""",
)

# ------------------------------------------------------------------------------------------------ step
edit(
    """	local function step()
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
		end""",
    """	-- (2026-10-20) the minimum for this screen: an arrival counts from the teleport screen's first frame
	local function computeMinimum(t: number)
		local serverNow: number? = nil
		pcall(function()
			serverNow = Workspace:GetServerTimeNow()
		end)
		local shownAt = if inherit ~= nil then tonumber(inherit.ShownAt) else nil
		tripElapsed = if arrival then V2.tripElapsed(shownAt, DateTime.now().UnixTimestampMillis, tonumber(hint.SentAt), serverNow) else nil
		readyEarliest = t + math.max(0, minSeconds - (tripElapsed or 0) - readyHold - T.FadeDur)
		fillBy = math.max(t + 0.5, readyEarliest - 0.25)
	end

	-- (2026-10-20) the teleport screen's stepped bar: 8 % at once, 20 % after 1 s, 32 % when solid, 40 % 0.6 s later
	local function teleTarget(t: number): number
		local v = if t >= 1.0 then 0.2 else 0.08
		if solidOnAt ~= nil then
			v = if t >= (solidOnAt :: number) + 0.6 then 0.4 else math.max(v, 0.32)
		end
		return v
	end

	-- (2026-10-20) Lighting.TeleportBlur follows the tint (22 over the world, gone once the backdrop is solid)
	local function stepTeleportBlur(t: number)
		if manual or reduced then
			return
		end
		local size = T.TeleportBlur * (1 - solidK(t))
		if size > 0.05 then
			if teleBlur == nil or (teleBlur :: BlurEffect).Parent == nil then
				local b = Instance.new("BlurEffect")
				b.Name = "TeleportBlur"
				b.Size = size
				b.Parent = Lighting
				teleBlur = b
			end
			(teleBlur :: BlurEffect).Size = size
		elseif teleBlur ~= nil then
			(teleBlur :: BlurEffect):Destroy()
			teleBlur = nil
		end
	end

	-- (2026-10-20) the arrival takes over from the arriving copy: its clock, dev, line, label, status, fill and dots carry
	-- on; the copy goes in the same frame; LOADING, a new line, the dots pop into the logo
	local function takeOver()
		local info = inherit or {}
		local gT = math.max(0, tonumber(info.GuiT) or 0)
		offset = gT - real()
		local t = seconds()
		t0 = t
		lastStep = now
		gui.Enabled = true
		if o.Arriving ~= nil then
			pcall(function()
				(o.Arriving :: Instance):Destroy()
			end)
		end
		if type(info.Line) == "string" and info.Line ~= "" then
			say(info.Line, "tip", t - 100) -- on show, typed in full, as the copy had it
		end
		say(V2.ArriveLines[variant :: string] or dev.Lines[1], "dev", t + T.ArriveLine)
		nextLineAt = t + T.ArriveLine + T.LineEvery
		pendingLabel = { At = t + T.ArriveLabel, Text = V2.Labels.Loading, Number = "percent" }
		flipStart = t - math.clamp(math.floor(tonumber(info.DotsFrame) or 0), 0, T.DotFrames - 1) * (T.DotCycle / T.DotFrames)
		popAt = t + T.PopAt
		logoAt = t + T.ArriveLogo
		computeMinimum(t)
		phase = "Logo"
		note("take-over")
		stamp("LoadingIntroAt", real())
	end

	-- (2026-10-20) the Match variant's roster: the seats split the bar once loading reaches the Roster stage; humans
	-- splat in as they arrive, bots BotGap apart; the label follows (rosterLabel)
	local function stepRoster(t: number)
		if roster == nil then
			return
		end
		local stages = progress.Stages
		local total = math.clamp(math.floor(tonumber(roster.Total) or 0), 0, #seats)
		if not rosterOn then
			local before = stages.Join ~= nil and stages.Join.Done and stages.Boot ~= nil and stages.Boot.Done and stages.Save ~= nil and stages.Save.Done
			if total < 1 or not before or stages.Roster == nil or stages.Roster.Done then
				return
			end
			rosterOn = true
			rosterAt = t
			rosterTotal = total
			for i = 1, total do
				local slot = (roster.Slots or {})[i]
				if slot ~= nil and slot.In == true and slot.Bot ~= true then
					slotIn[i] = t -- already here at the split: no splat
				end
			end
		end
		local slots = roster.Slots or {}
		for i = 1, rosterTotal do
			local slot = slots[i]
			if slot ~= nil and slot.In == true and slotIn[i] == nil then
				local at = t
				if slot.Bot == true then
					at = math.max(t, lastBotAt + T.BotGap)
					lastBotAt = at
				end
				slotIn[i] = at
				arrivals += 1
				slotPool[i] = arrivals % 2 + 1
			end
		end
		local shown = 0
		for i = 1, rosterTotal do
			if slotIn[i] ~= nil and t >= slotIn[i] then
				shown += 1
			end
		end
		if shown ~= shownIn then
			shownIn = shown
			countAt = t
		end
		local text = V2.rosterLabel(roster, shownIn)
		if text ~= labelText then
			setLabel(text, t)
			rosterLabelAt = t
		elseif rosterLabelAt == -math.huge then
			rosterLabelAt = t
		end
	end

	local function step()
		if destroyed or frozen then
			return
		end
		-- (2026-10-20) arriving: the arriving copy stays up while this screen's pictures load, then this one takes over
		if phase == "Arriving" then
			if not (artReady or real() >= T.ArriveWait) then
				return
			end
			takeOver()
		end
		local t = seconds()
		watchGame()
		if o.Fake ~= nil and real() >= (o.Fake :: number) then
			for _, spec in Stages do
				self:Finish(spec.Name)
			end
		end
		for _, name in Progress.step(progress, now) do
			note(name .. " timed out")
		end
		if pendingLabel ~= nil and t >= (pendingLabel :: any).At then
			local p = pendingLabel :: any
			pendingLabel = nil
			if not rosterOn then
				setLabel(p.Text, p.At)
			end
			numberShown = p.Number or numberShown
		end""",
)
edit(
    """		local target = Progress.target(progress)
		lastTarget = math.max(lastTarget, target)
		local elapsed = math.max(0, now - lastStep)
		local dt = math.min(1 / 15, elapsed)
		lastStep = now
		if t >= T.UiIn + T.UiInDur * 0.6 then
			paced = math.min(lastTarget, paced + Times.FillRate * math.min(elapsed, 0.25), clamp01(t / fillBy))
		end""",
    """		local target = if teleport then teleTarget(t) else Progress.target(progress)
		lastTarget = math.max(lastTarget, target)
		local elapsed = math.max(0, now - lastStep)
		local dt = math.min(1 / 15, elapsed)
		lastStep = now
		-- (2026-10-20) a match already live (Intro or later: the roster's Live) is never held for the minimum
		local live = variant == "Match" and roster ~= nil and roster.Live == true
		if t >= uiIn + T.UiInDur * 0.6 then
			-- (2026-10-20) never back (an arrival starts from the teleport screen's fill); the even fill runs from there
			local even = if teleport or live then 1 else fill0 + (1 - fill0) * clamp01((t - t0) / math.max(0.001, fillBy - t0))
			paced = math.max(paced, math.min(lastTarget, paced + Times.FillRate * math.min(elapsed, 0.25), even))
		end""",
)
edit(
    """		if phase == "Waiting" and (artReady or t >= 2) then
			if short then
				logoAt = t + 0.05
				phase = "Logo"
			else""",
    """		if phase == "Waiting" and (artReady or real() >= 2) then
			if short or arrival then -- (2026-10-20) an arrival without an arriving copy: no studio card, the logo at once
				logoAt = t + 0.05
				phase = "Logo"
			else""",
)
edit(
    """			if #entries == 0 then
				say(if rare then V2.RareLine else dev.Lines[1], "dev", t)
			else""",
    """			if #entries == 0 then
				say(if arrival then V2.ArriveLines[variant :: string] elseif rare then V2.RareLine else dev.Lines[1], "dev", t)
			else""",
)
edit(
    """		if (phase == "Logo" or phase == "Idle") and readyAt == nil then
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
		end""",
    """		-- (2026-10-20) the teleport screen turns solid by itself; its blur follows the tint
		if teleport then
			if not autoSolid and real() >= T.SolidAfter then
				autoSolid = true
				setSolid(true, t)
			end
			stepTeleportBlur(t)
		end
		-- (2026-10-20) the Match variant's roster
		if variant == "Match" and readyAt == nil then
			stepRoster(t)
		end
		if (phase == "Logo" or phase == "Idle") and readyAt == nil then
			phase = "Idle"
			local complete = Progress.complete(progress)
			if not capped and real() >= Times.Cap then
				capped = true
				note("cap")
			end
			local filled = fillShown >= Times.FillDone or (pacedFullAt ~= nil and now - (pacedFullAt :: number) >= Times.FillWait)
			local minAfter = if short then T.ShortMinAfterLogo else T.MinAfterLogo
			local logoLong = logoAt ~= nil and t >= (logoAt :: number) + minAfter
			local longEnough = t >= readyEarliest or live
			-- (2026-10-20) a roster on show: every seat shown filled, the last label up RosterHold
			local settled = not rosterOn or (shownIn >= rosterTotal and t >= rosterLabelAt + T.RosterHold)
			if (complete and filled and logoLong and longEnough and settled) or capped or (failed and real() >= Times.FailedWait) then
				readyAt = t
				phase = "Outro"
				note("ready")
				stamp("LoadingOutroAt", real())
			end
		end""",
)
edit(
    """		if readyAt ~= nil and fadeAt == nil and t >= (readyAt :: number) + readyHold then
			fadeAt = t
			revealed = true
			note("reveal")
			stamp("LoadingRevealAt", t)""",
    """		if readyAt ~= nil and fadeAt == nil and t >= (readyAt :: number) + readyHold then
			fadeAt = t
			revealed = true
			note("reveal")
			stamp("LoadingRevealAt", real())""",
)

# ------------------------------------------------------------------------------------------------ API
edit(
    """	-- API (v1's Screen)
	function self.StepAt(_self: any, t: number)""",
    """	-- (2026-10-20, matchmaking) the variants' API
	self.Variant = variant
	self.Hint = hint

	-- (Match) the match's seats: { Total, Slots = { { In, Bot?, You?, Ink? } }, Live? } (LoadingController, every 0.2 s);
	-- Live = the match is in Intro or later: the screen no longer holds for the trip's minimum
	function self.SetRoster(_self: any, value: any)
		if type(value) == "table" then
			roster = value
		end
	end

	-- (Teleport) the backdrop: solid (v2's, before the client leaves) or the tint over the world (a retry)
	function self.SetSolid(_self: any, on: boolean)
		autoSolid = true
		setSolid(on == true, seconds())
	end

	function self.SetLabel(_self: any, text: string)
		if type(text) == "string" and text ~= "" then
			setLabel(text, seconds())
		end
	end

	-- a note in the status line ("Teleport failed, retrying..."); nil = the mode line again
	function self.SetNote(_self: any, text: string?)
		noteText = if type(text) == "string" and text ~= "" then text else nil
	end

	-- a newer hint (MatchFound adds the map): the status line follows
	function self.SetHint(_self: any, value: any)
		if type(value) ~= "table" then
			return
		end
		hint = value
		self.Hint = value
		statusLime, statusRest = V2.statusParts(value)
		statusRich = V2.statusRich(statusLime, statusRest)
	end

	-- hold the last frame (the Studio trip's simulated transfer: nothing runs between servers)
	function self.Freeze(_self: any, on: boolean)
		frozen = on == true
	end

	-- the current line, the dev, when it first showed (ms), and the flipbook frame (for TeleportScreen)
	function self.Line(_self: any): string?
		local e = if #entries > 0 then entries[#entries] else nil
		return if e ~= nil then e.Text else nil
	end
	function self.DevId(_self: any): string
		return dev.Id
	end
	function self.ShownAt(_self: any): number
		return shownAtMs
	end

	-- the state an arrival takes over: attributes (and a TeleportMeta StringValue: attributes may not survive).
	-- `prepared`: a picture of a screen nobody saw (TeleportScreen.Prepare): no ShownAt, so the arrival's minimum
	-- counts from its own first frame
	local function stampTravel(target: ScreenGui, t: number, prepared: boolean?)
		local e = if #entries > 0 then entries[#entries] else nil
		local data = {
			ShownAt = if prepared then nil else shownAtMs,
			Dev = dev.Id,
			Line = if e ~= nil then e.Text else nil,
			Fill = fillShown,
			Label = labelText,
			Status = statusRich,
			DotsFrame = dotsFrameAt(t),
			GuiT = t,
			Kind = hint.Kind,
		}
		target:SetAttribute("ShownAt", if prepared then nil else shownAtMs)
		target:SetAttribute("TeleportPrepared", if prepared then true else nil)
		for key, value in data do
			if key ~= "ShownAt" and key ~= "Kind" then
				target:SetAttribute("Teleport" .. key, value)
			end
		end
		local ok, json = pcall(function(): string
			return HttpService:JSONEncode(data)
		end)
		local meta = target:FindFirstChild("TeleportMeta")
		if meta == nil then
			meta = Instance.new("StringValue")
			meta.Name = "TeleportMeta"
			meta.Parent = target
		end
		(meta :: StringValue).Value = if ok then json else "{}"
	end

	-- (Teleport) a posed copy for TeleportService:SetTeleportGui: solid, the line typed, a still dots frame, stamped.
	-- options.Prepared: nobody saw this screen (no ShownAt on the copy)
	function self.Snapshot(_self: any, options: { Prepared: boolean? }?): ScreenGui?
		if not teleport or destroyed then
			return nil
		end
		local t = seconds()
		travel = true
		render(t, fillShown)
		local archivable = gui.Archivable
		gui.Archivable = true -- (a preview's non-Archivable screen would clone to nil)
		local copy = gui:Clone()
		gui.Archivable = archivable
		travel = false
		render(t, fillShown)
		stampTravel(copy, t, options ~= nil and options.Prepared == true)
		copy.Name = "TeleportScreen"
		copy.DisplayOrder = 1000
		copy.Enabled = true
		local tintCopy = find(copy, "Fader.Tint")
		if tintCopy ~= nil then
			tintCopy.Visible = false
		end
		return copy
	end

	-- (Teleport) the Studio trip: pose this screen as the travel picture, stop it and hand its gui over (the arrival
	-- screen takes over from it and destroys it)
	function self.Handoff(_self: any): ScreenGui?
		if not teleport or destroyed then
			return nil
		end
		local t = seconds()
		travel = true
		render(t, fillShown)
		stampTravel(gui, t)
		if connection ~= nil then
			connection:Disconnect()
			connection = nil
		end
		if teleBlur ~= nil then
			(teleBlur :: BlurEffect):Destroy()
			teleBlur = nil
		end
		destroyed = true
		gui.DisplayOrder = 1000
		return gui
	end

	-- API (v1's Screen)
	function self.StepAt(_self: any, t: number)""",
)
edit(
    """		local e = V2.line(entries, seconds())
		return {
			Style = "V2",
			Phase = phase,""",
    """		local e = V2.line(entries, seconds())
		return {
			Style = "V2",
			Variant = variant, -- (2026-10-20, matchmaking) and the fields down to Inherited
			Label = label.Text,
			Number = percent.Text,
			StatusLine = statusRich,
			Note = noteText,
			Solid = if teleport then solidK(seconds()) else nil,
			DotsFrame = if dotsFrame ~= nil and dotsLandAt ~= nil then dotsFrameAt(seconds()) else nil,
			PopAt = popAt,
			TripElapsed = tripElapsed,
			ReadyEarliest = readyEarliest,
			Roster = if rosterOn then { Total = rosterTotal, Shown = shownIn, Label = labelText } else nil,
			Inherited = inherit ~= nil,
			Clock = seconds(),
			Phase = phase,""",
)
edit(
    """	function self.Abort(_self: any, reason: string?)
		note("abort " .. tostring(reason))
		if blur ~= nil then
			(blur :: BlurEffect):Destroy()
		end
		finishUp()
	end""",
    """	function self.Abort(_self: any, reason: string?)
		note("abort " .. tostring(reason))
		if blur ~= nil then
			(blur :: BlurEffect):Destroy()
		end
		if teleBlur ~= nil then
			(teleBlur :: BlurEffect):Destroy()
			teleBlur = nil
		end
		if o.Arriving ~= nil then
			pcall(function()
				(o.Arriving :: Instance):Destroy()
			end)
		end
		finishUp()
	end""",
)
edit(
    """		destroyed = true
		if blur ~= nil then
			(blur :: BlurEffect):Destroy()
		end
		gui:Destroy()
	end""",
    """		destroyed = true
		if blur ~= nil then
			(blur :: BlurEffect):Destroy()
		end
		if teleBlur ~= nil then
			(teleBlur :: BlurEffect):Destroy()
			teleBlur = nil
		end
		gui:Destroy()
	end""",
)

# ------------------------------------------------------------------------------------------------ show it
edit(
    """	board:GetPropertyChangedSignal("AbsoluteSize"):Connect(scaleText)
	gui.Parent = o.Parent or (function(): Instance?
		local player = Players.LocalPlayer
		return if player ~= nil then player:WaitForChild("PlayerGui", 10) else nil
	end)()
	scaleText()
	stamp("LoadingShownAt", 0)
	render(0, 0)""",
    """	board:GetPropertyChangedSignal("AbsoluteSize"):Connect(scaleText)
	-- (2026-10-20, matchmaking) the variants' first frame
	if teleport then
		gui.Name = "TeleportScreen"
		gui.DisplayOrder = tonumber(o.DisplayOrder) or T.TeleportOrder
		local tip = if type(o.Line) == "string" and o.Line ~= "" then o.Line else V2.TeleportTips.Default
		say(tip, "tip", T.TeleportLine)
	elseif inherit ~= nil then
		gui.Enabled = false -- the arriving copy covers until the take-over
	else
		computeMinimum(0) -- the join: as before; an arrival without a copy: from Hint.SentAt
	end
	if variant ~= nil then
		status.RichText = true
	end
	if variant == "Match" and hint.Late == true then
		Progress.finish(progress, "Roster", now) -- a drop-in joins a match already running: no roster to wait for
	end
	if not detached then
		gui.Parent = o.Parent or (function(): Instance?
			local player = Players.LocalPlayer
			return if player ~= nil then player:WaitForChild("PlayerGui", 10) else nil
		end)()
	end
	scaleText()
	stamp("LoadingShownAt", 0)
	render(0, fill0)""",
)

for old, new in EDITS:
    count = src.count(old)
    assert count == 1, f"expected once, found {count}: {old[:100]!r}"
    src = src.replace(old, new)

(ROOT / "code" / "LoadingScreenV2.lua").write_text(src)
print("code/LoadingScreenV2.lua", len(src.encode()), "bytes")
