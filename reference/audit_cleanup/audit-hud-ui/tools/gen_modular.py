#!/usr/bin/env python3
"""Modular section (2026-11-13): builds offline, from the bases in base3/, exactly what the Studio payload
tools/modular_drafts.lua does in Studio, and writes that payload from the same data (so both match byte for byte):
  PART 8  client_ui_hud#61: MatchHud/Screens/SplattedScreenParts (new) = HEAD + V2's copied helpers (between its two
          markers, 3 exact edits) + TAIL; V1 / V2 then bind those helpers and numbers instead of their copies.
  PART 9  client_ui_hud#36: QuitModel owns the RequestLeaveMatch budget's numbers and rules; LobbyLeave uses them.
Run from audit-hud-ui/:  python3 -I tools/gen_modular.py   -> drafts3/*.lua + .diff, tools/modular_drafts.lua, sums."""
import difflib, os, re, sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__)))
os.environ["SIM_BASE"] = "base3"
import sim_drafts as sim  # noqa: E402

sim.LIVE, sim.OUT = "base3", "drafts3"

U = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController"
S = U + ".MatchHud.Screens."
SUMS = {"V1": 1200720383, "V2": 3726308401, "QuitModel": None, "LobbyLeave": None}


def checksum(b: bytes) -> int:
    h = 0
    for c in b:
        h = (h * 31 + c) % 4294967296
    return h


def tabs(block: str, base: int = 0) -> list:  # = E.tabs
    block = re.sub(r"^\n+", "", block)
    block = re.sub(r"\n+$", "", block)
    out = []
    for line in block.split("\n"):
        if sim.trim(line) == "":
            out.append("")
        else:
            stripped = re.sub(r"^ +", "", line)
            spaces = len(line) - len(stripped)
            out.append("\t" * (base + spaces // 4) + " " * (spaces % 4) + stripped)
    return out


def lua_str(s: str) -> str:
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def lua_long(s: str) -> str:
    assert "]==]" not in s
    return "[==[\n" + s + "]==]"


# ----------------------------------------------------------------------------------------------- PART 8: #61
START = "-- ===== copied from SplattedScreenV1 (today's binder), unchanged except where marked ====="
END = "-- ===== end of the copied V1 helpers ====="

PARTS_HEAD = """--!strict
--[[
    SplattedScreenParts (2026-11-13, audit client_ui_hud#61) — the death screen's drawing helpers and numbers, ONE
    copy for its two binders: SplattedScreenV2 (the InkShot / Final death screen, live) and SplattedScreenV1 (the
    parked rollback binder: the Deathscreen and Group 310 templates). V2 carried a copy of V1's (~375 lines,
    "unchanged except where marked"), so a fix in one file could miss the other; both now require this module.
    Template plumbing: uiScale, setTexts, guiChild / imageChild / textChild, panel. The border drips: hashUnit,
    splitDrip, collectDrips, makeFalls, placeDrip, placeFall, dropFall. The flood: fade, setFlood (`gooLayouts`: the
    layouts whose flood panels take the goo feather; V1 passes Deathscreen, V2 Deathscreen + InkShot, as each file had
    it). The splat: resetSplat, fallingCount, paint.
    The helpers are V2's copies verbatim (V1's plus V2's marks: a drip's Column / Ride and the wave's optional `ride`,
    which V1 never passes, so V1 draws exactly as before). The numbers both binders drew with (a copy in each file)
    are here and exported for them. Pure drawing: no state of its own.
]]

local Fade = require(script.Parent.Parent.Parent.UI.Fade)
local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat)
local Theme = require(script.Parent.Parent.Parent.Theme)

local COLOR = Theme.Color
local TIME = Theme.Time
local DESIGN_W, DESIGN_H = 1920, 1080

local OFF_SCREEN = 2 -- goo-frame scale at which the frame lies entirely outside the screen
local BASE_SHADE = 204 / 255 -- the template ink's base grey (border edges): the solid panels match it
local FEATHER = 0.035 -- screen fraction over which the solid panels fade into the scaled frame's edge
local GOO_FEATHER = 0.015 -- the flood panels' soft edge at full size (thinner than the frame's band)
local READY_SOUND = "SpecialReady" -- (Chat 40) AudioConfig cue (sparkle) when the button turns green
local PRESS_TIME = 0.3
local PENDING_TIMEOUT = 2 -- an unanswered RESPAWN NOW re-arms after this long
-- Drips: length (design px) = speed * (t - start); speed scales with the authored drip length.
local DRIP_SPEED = 0.38 -- authored lengths per second
local DRIP_MIN_SPEED, DRIP_MAX_SPEED = 22, 90 -- design px per second
local DRIP_MAX_STRETCH = 2.8 -- longest drip = this many authored lengths
local DRIP_MAX_LENGTH = 540 -- design px (half the screen height)
local SPLAT_HIT_VALLEY = 0.217 -- the hit's art (Splat1): its narrowest valley, of its picture (it covers the corners)
local SPLAT_GLASS_AT, SPLAT_GLASS_COUNT = 0.1, 16 -- droplets fly in from the border and stick to the glass
local SPLAT_CARD_DROPS_AT = 0.2 -- the card's splat throws its droplets
local READY_GREEN = Color3.fromRGB(88, 232, 110) -- RESPAWN NOW's ready droplets
local DROP_SPEED, DROP_GRAVITY = 0.05, 1.3 -- screen heights per s as it lets go / per s^2

export type DripParts = { Top: ImageLabel, Stem: ImageLabel, Bottom: ImageLabel, Rows: number, From: number, To: number }

export type Drip = {
    Image: ImageLabel,
    Ratio: UIAspectRatioConstraint?,
    RestRatio: number,
    RestSize: UDim2,
    Anchor: Vector2,
    Length: number, -- authored length, design px
    Speed: number, -- design px per second
    Start: number, -- seconds after the splat
    MaxStretch: number,
    Parts: DripParts?,
    Shown: number, -- last applied length factor (-1 = never)
    RestPosition: UDim2,
    Grow: number?, -- (2026-10-07) Deathscreen drips: design px they stretch by until the respawn (hang as drawn first)
    Bulb: number, -- (2026-10-09) last applied size of its tip drop (1 = as drawn)
    Key: number, -- (2026-10-09) 0..1 from its name (a tint picture and its Shine share it): the drip's own rhythm
    Fall: ImageLabel?, -- (2026-10-09) its drop once it lets go: a round droplet that falls (Splat style)
    FallRatio: UIAspectRatioConstraint?, -- the falling drop's shape (it stretches as it speeds up)
    FallAspect: number,
    Column: number, -- (2026-10-21, M14) design px x of its centre: it rides the top edge's wave there (V2)
    Ride: number, -- (2026-10-21, M14) the wave's offset it was last placed with (design px down; V1: always 0)
}

-- A binder's View (each binder has its own type): these helpers read only the parts they name.
type View = any

-- (2026-10-09) How far (screen heights) a let-go drop has fallen `age` seconds later, and its speed.
local function dropFall(age: number): (number, number)
    return DROP_SPEED * age + 0.5 * DROP_GRAVITY * age * age, DROP_SPEED + DROP_GRAVITY * age
end"""

PARTS_TAIL = """------------------------------------------------------------------------------------------------

local SplattedScreenParts = {
    -- the numbers both binders draw with
    DesignW = DESIGN_W,
    DesignH = DESIGN_H,
    OffScreen = OFF_SCREEN,
    BaseShade = BASE_SHADE,
    SplatHitValley = SPLAT_HIT_VALLEY,
    SplatGlassAt = SPLAT_GLASS_AT,
    SplatGlassCount = SPLAT_GLASS_COUNT,
    SplatCardDropsAt = SPLAT_CARD_DROPS_AT,
    ReadyGreen = READY_GREEN,
    ReadySound = READY_SOUND,
    PressTime = PRESS_TIME,
    PendingTimeout = PENDING_TIMEOUT,
    -- the helpers
    uiScale = uiScale,
    setTexts = setTexts,
    guiChild = guiChild,
    imageChild = imageChild,
    textChild = textChild,
    panel = panel,
    hashUnit = hashUnit,
    splitDrip = splitDrip,
    collectDrips = collectDrips,
    makeFalls = makeFalls,
    placeDrip = placeDrip,
    placeFall = placeFall,
    dropFall = dropFall,
    fade = fade,
    setFlood = setFlood,
    resetSplat = resetSplat,
    fallingCount = fallingCount,
    paint = paint,
}

return SplattedScreenParts"""

BODY_SWAPS = [
    ("local function setFlood(view: View, scale: number)\n",
     "-- (2026-11-13, audit client_ui_hud#61) `gooLayouts`: the layouts whose flood panels take the goo feather (the binder's)\n"
     "local function setFlood(view: View, scale: number, gooLayouts: { [string]: boolean })\n"),
    ('local feather = if view.Layout == "Deathscreen" or view.Layout == "InkShot" then GOO_FEATHER * middle else FEATHER',
     "local feather = if gooLayouts[view.Layout] == true then GOO_FEATHER * middle else FEATHER"),
    ("local fallen, speed = DeathScreenModule.dropFall(fallAge)", "local fallen, speed = dropFall(fallAge)"),
]


def bindings(goo: str, gooNote: str, carried: str) -> str:
    return """-- (2026-11-13, audit client_ui_hud#61) The drawing helpers V1 and V2 share live in SplattedScreenParts (one copy;
-- %s): template plumbing, the border drips, the flood, the splat's clean-up and tint.
local uiScale = Parts.uiScale
local setTexts = Parts.setTexts
local guiChild = Parts.guiChild
local imageChild = Parts.imageChild
local textChild = Parts.textChild
local panel = Parts.panel
local collectDrips = Parts.collectDrips
local makeFalls = Parts.makeFalls
local placeDrip = Parts.placeDrip
local placeFall = Parts.placeFall
local fade = Parts.fade
local resetSplat = Parts.resetSplat
local fallingCount = Parts.fallingCount
local paint = Parts.paint
-- %s
local GOO_LAYOUTS: { [string]: boolean } = %s
local function setFlood(view: View, scale: number)
    Parts.setFlood(view, scale, GOO_LAYOUTS)
end""" % (carried, gooNote, goo)


PARTS_REQUIRE = "local Parts = require(script.Parent.SplattedScreenParts) -- (2026-11-13, audit client_ui_hud#61) the drawing helpers + numbers V1 and V2 share"

V2_OPS = [
    ("replaceLine", "Kept from V1 line for line (PLAN §3 K1-K18; the copied helpers below are V1's own code):",
     "Kept from V1 line for line (PLAN §3 K1-K18; the drawing helpers are V1's: one copy, in SplattedScreenParts):"),
    ("replaceLine", "local Theme = require(script.Parent.Parent.Parent.Theme)", PARTS_REQUIRE),
    ("replaceLine", "-- headlineFor …) are used as they are; the copied V1 helpers below call them through this name.",
     "-- headlineFor …) are used as they are, through this name (the drawing helpers V1 and V2 share: SplattedScreenParts)."),
    ("replace", "local COLOR = Theme.Color", "local PENDING_TIMEOUT = 2", """local WHITE = Color3.new(1, 1, 1)

-- (2026-11-13, audit client_ui_hud#61) the numbers V1 and V2 both draw with: SplattedScreenParts' (one copy; this block
-- was a copy of V1's)
local OFF_SCREEN = Parts.OffScreen
local BASE_SHADE = Parts.BaseShade
local SPLAT_HIT_VALLEY = Parts.SplatHitValley
local SPLAT_GLASS_AT, SPLAT_GLASS_COUNT = Parts.SplatGlassAt, Parts.SplatGlassCount
local SPLAT_CARD_DROPS_AT = Parts.SplatCardDropsAt
local READY_GREEN = Parts.ReadyGreen
local READY_SOUND = Parts.ReadySound
local PRESS_TIME = Parts.PressTime
local PENDING_TIMEOUT = Parts.PendingTimeout"""),
    ("replace", "-- (V1's types for the copied drip helpers)", "}",
     """-- (2026-11-13, audit client_ui_hud#61) SplattedScreenParts' drip types (shared with V1)
type DripParts = Parts.DripParts
type Drip = Parts.Drip"""),
    ("replace", START, END, bindings("{ Deathscreen = true, InkShot = true }",
                                      "the flood panels' goo feather: the Deathscreen layout's and (V2) the InkShot layout's",
                                      "this file carried a copy of V1's")),
]

V1_OPS = [
    ("insertAfter", "local WeaponIcon = require(script.Parent.Parent.WeaponIcon)", PARTS_REQUIRE),
    ("replaceLine", "local DESIGN_W, DESIGN_H = 1920, 1080",
     "local DESIGN_W, DESIGN_H = Parts.DesignW, Parts.DesignH -- (2026-11-13, audit client_ui_hud#61) the shared numbers: SplattedScreenParts"),
    ("replaceLine", "local OFF_SCREEN = 2 -- goo-frame scale at which the frame lies entirely outside the screen",
     "local OFF_SCREEN = Parts.OffScreen -- goo-frame scale at which the frame lies entirely outside the screen"),
    ("replaceLine", "local BASE_SHADE = 204 / 255 -- the template ink's base grey (border edges): the solid panels match it",
     "local BASE_SHADE = Parts.BaseShade -- the template ink's base grey (border edges): the solid panels match it"),
    ("replaceLine", "local FEATHER = 0.035 -- screen fraction over which the solid panels fade into the scaled frame's edge",
     "-- (FEATHER, the solid panels' fade into the scaled frame's edge: SplattedScreenParts, with setFlood)"),
    ("replaceLine", 'local READY_SOUND = "SpecialReady" -- (Chat 40) AudioConfig cue (sparkle) when the button turns green',
     "local READY_SOUND = Parts.ReadySound -- (Chat 40) AudioConfig cue (sparkle) when the button turns green"),
    ("replaceLine", "local PRESS_TIME = 0.3", "local PRESS_TIME = Parts.PressTime"),
    ("replaceLine", "local PENDING_TIMEOUT = 2 -- an unanswered RESPAWN NOW re-arms after this long",
     "local PENDING_TIMEOUT = Parts.PendingTimeout -- an unanswered RESPAWN NOW re-arms after this long"),
    ("replace", "-- Drips: length (design px) = speed * (t - start); speed scales with the authored drip length.",
     "local DRIP_MAX_LENGTH = 540 -- design px (half the screen height)",
     """-- Drips: length (design px) = speed * (t - start); speed scales with the authored drip length. (2026-11-13, audit
-- client_ui_hud#61) Their numbers (DRIP_SPEED ... DRIP_MAX_LENGTH) are SplattedScreenParts', with collectDrips."""),
    ("replaceLine", "local GOO_FEATHER = 0.015 -- the flood panels' soft edge at full size (thinner than the frame's band)",
     "-- (GOO_FEATHER, the flood panels' soft edge at full size: SplattedScreenParts, with setFlood)"),
    ("replaceLine", "local SPLAT_HIT_VALLEY = 0.217 -- the hit's art (Splat1): its narrowest valley, of its picture (it covers the corners)",
     "local SPLAT_HIT_VALLEY = Parts.SplatHitValley -- the hit's art (Splat1): its narrowest valley, of its picture (it covers the corners)"),
    ("replaceLine", "local SPLAT_GLASS_AT, SPLAT_GLASS_COUNT = 0.1, 16 -- droplets fly in from the border and stick to the glass",
     "local SPLAT_GLASS_AT, SPLAT_GLASS_COUNT = Parts.SplatGlassAt, Parts.SplatGlassCount -- droplets fly in from the border and stick to the glass"),
    ("replaceLine", "local SPLAT_CARD_DROPS_AT = 0.2 -- the card's splat throws its droplets",
     "local SPLAT_CARD_DROPS_AT = Parts.SplatCardDropsAt -- the card's splat throws its droplets"),
    ("replaceLine", "local READY_GREEN = Color3.fromRGB(88, 232, 110) -- RESPAWN NOW's ready droplets",
     "local READY_GREEN = Parts.ReadyGreen -- RESPAWN NOW's ready droplets"),
    ("replaceLine", "local DROP_SPEED, DROP_GRAVITY = 0.05, 1.3 -- screen heights per s as it lets go / per s^2",
     "-- (DROP_SPEED / DROP_GRAVITY, a let-go drop's fall: SplattedScreenParts, with dropFall)"),
    ("replace", "type DripParts = { Top: ImageLabel, Stem: ImageLabel, Bottom: ImageLabel, Rows: number, From: number, To: number }", "}",
     """-- (2026-11-13, audit client_ui_hud#61) SplattedScreenParts' drip types (shared with V2)
type DripParts = Parts.DripParts
type Drip = Parts.Drip"""),
    ("replace", "function DeathScreenModule.dropFall(age: number): (number, number)", "end",
     "DeathScreenModule.dropFall = Parts.dropFall -- (2026-11-13, audit client_ui_hud#61) one copy, in SplattedScreenParts (placeFall uses it)"),
    ("replace", "local function uiScale(parent: Instance, name: string): UIScale",
     "local function label(parent: Instance, name: string, text: string, size: UDim2, z: number, color: Color3): TextLabel",
     bindings("{ Deathscreen = true }", "the flood panels' goo feather: the Deathscreen layout's (Group 310 keeps the solid FEATHER)",
              "V2 carried a copy of these")
     + "\n\nlocal function label(parent: Instance, name: string, text: string, size: UDim2, z: number, color: Color3): TextLabel"),
    ("replace", "local function hashUnit(index: number, salt: number): number", "local function build(gui: ScreenGui): View?",
     "local function build(gui: ScreenGui): View?"),
    ("replace", "local function fade(view: View, root: GuiObject, amount: number)",
     "-- (2026-10-09) Splat motion: the hit, the drips' cycles and let-go drops, and the droplets, `t` s after the splat.",
     "-- (2026-10-09) Splat motion: the hit, the drips' cycles and let-go drops, and the droplets, `t` s after the splat."),
    ("replace", "-- (2026-10-09) Clears the Splat motion's runtime parts (a new death starts them over; the screen hides).",
     "local function applyInfo(self: DeathScreen, info: DeathInfo)", "local function applyInfo(self: DeathScreen, info: DeathInfo)"),
]


# ----------------------------------------------------------------------------------------------- PART 9: #36
SUMS["QuitModel"], SUMS["LobbyLeave"] = 435344653, 2138916268

Q_OPS = [
    # the old local tokensAt goes first (its comment line is reused by budgetAt below)
    ("replace", "-- The rate budget at `now` (refilled since TokensAt, never above Burst).",
     "-- The request was refused (the server's reason, \"Timeout\", \"RateLimited\") or, `unsent`, never left this client (no",
     "-- The request was refused (the server's reason, \"Timeout\", \"RateLimited\") or, `unsent`, never left this client (no"),
    ("replaceLine", "QuitModel.RateMargin = 0.25", """QuitModel.RateMargin = 0.25

-- (2026-11-13, audit client_ui_hud#36) The bucket's rules, ONE copy for the two buttons that send this request (this
-- module's LOBBY button and the match HUD's / death screen's LOBBY row, MatchHud/Models/LobbyLeave): a holder is any
-- table with Tokens / TokensAt (each button's state keeps its own, as before).
export type Budget = { Tokens: number, TokensAt: number? }

-- The rate budget at `now` (refilled since TokensAt, never above Burst).
function QuitModel.budgetAt(budget: Budget, now: number): number
    local at = budget.TokensAt
    if at == nil then
        return QuitModel.Burst
    end
    return math.min(QuitModel.Burst, budget.Tokens + math.max(0, now - at) * QuitModel.PerSecond)
end

-- Spends one request at `now` when the server would take it (RateMargin s of refill kept in hand for the trip); false:
-- it would be dropped unanswered (the caller refuses it "RateLimited" instead).
function QuitModel.trySpend(budget: Budget, now: number): boolean
    local tokens = QuitModel.budgetAt(budget, now)
    if tokens + 1e-9 < 1 + QuitModel.RateMargin * QuitModel.PerSecond then
        return false
    end
    budget.Tokens = tokens - 1
    budget.TokensAt = now
    return true
end

-- A request that never left this client gives its place in the budget back.
function QuitModel.refund(budget: Budget)
    budget.Tokens = math.min(QuitModel.Burst, budget.Tokens + 1)
end"""),
    ("replaceLine", "leave.Tokens = math.min(QuitModel.Burst, leave.Tokens + 1)",
     "QuitModel.refund(leave) -- (2026-11-13, audit client_ui_hud#36) the shared bucket rules"),
    ("replace", "local tokens = tokensAt(leave, now)", "leave.TokensAt = now", """if not QuitModel.trySpend(leave, now) then -- (2026-11-13, audit client_ui_hud#36) the shared bucket rules
    QuitModel.refuseLeave(leave, "RateLimited", now)
    return nil
end"""),
]

L_OPS = [
    ("replace", 'local ReplicatedStorage = game:GetService("ReplicatedStorage")',
     "local QuitModel = require(script.Parent.Parent.Parent.Menus.Model.QuitModel)",
     "local QuitModel = require(script.Parent.Parent.Parent.Menus.Model.QuitModel)"),
    ("replace", "-- (2026-10-11) A copy of the server's token bucket for RequestLeaveMatch (Net's RateLimiter per player: Burst requests,",
     "LobbyLeave.Margin = 0.25", """-- (2026-10-11) The row spends from a copy of the server's token bucket for RequestLeaveMatch (Net's RateLimiter per
-- player: Burst requests, refilling PerSecond), so it never sends a request the server would drop unanswered; Margin:
-- seconds of refill kept in hand for the trip. (2026-11-13, audit client_ui_hud#36) ONE copy of that budget's numbers
-- and rules: QuitModel's (read from the Remotes declaration; budgetAt / trySpend / refund), as the Settings LOBBY
-- button uses them. These are its numbers.
LobbyLeave.Burst = QuitModel.Burst
LobbyLeave.PerSecond = QuitModel.PerSecond
LobbyLeave.Margin = QuitModel.RateMargin"""),
    ("replace", "-- The rate budget at `now` (refilled since TokensAt, never above Burst).",
     "-- (2026-10-11, user request: one press leaves) Sends at once: no confirm step.",
     "-- (2026-10-11, user request: one press leaves) Sends at once: no confirm step."),
    ("replace", "local tokens = tokensAt(self, now)", "self.TokensAt = now", """if not QuitModel.trySpend(self, now) then -- (2026-11-13, audit client_ui_hud#36) QuitModel's bucket rules
    refuse(self, "RateLimited", now) -- the server would drop it unanswered
    return nil
end"""),
]


# ----------------------------------------------------------------------------------------------- PART 10: adopt Format / Keys
# audit-gameplay's Shared.Utilities.Format (1644278647; pinned by Audit/Gameplay/ModularFormat): Format.commas is HudCallouts'
# commas byte for byte, Format.clock QueueModel.clock's; and the lead's optional literal: EnemyBars' "ActiveMap".
SUMS["HudCallouts"], SUMS["QueueModel"], SUMS["EnemyBars"] = 1312382161, 1322035185, 1277633519

HC_OPS = [
    ("insertAfter", "local Fade = require(script.Parent.Parent.Parent.UI.Fade)",
     'local Format = require(game:GetService("ReplicatedStorage").Shared.Utilities.Format) -- (2026-11-13, Modular) the shared commas'),
    ("replace", '-- (weekly quests) Thousands commas: 1500 -> "1,500".', "return (sign or \"\") .. out",
     """-- (weekly quests) Thousands commas: 1500 -> "1,500". (2026-11-13, Modular) One copy, Shared.Utilities.Format (it was
-- this function, byte for byte; QuestDraw and MissionsTrack use it too).
local commas = Format.commas"""),
    # the function's own "end" is left right after the new line (inner ifs end first, so it can't be the anchor above)
    ("replace", "local commas = Format.commas", "end", "local commas = Format.commas"),
]
QM_OPS = [
    ("insertAfter", "local NetTypes = require(ReplicatedStorage.Shared.Types.Net)",
     "local Format = require(ReplicatedStorage.Shared.Utilities.Format) -- (2026-11-13, Modular) the shared m:ss clock"),
    ("replace", "function QueueModel.clock(seconds: number): string", "end",
     "QueueModel.clock = Format.clock -- (2026-11-13, Modular) one copy, Shared.Utilities.Format (it was this function, byte for byte)"),
]
EB_OPS = [
    ("insertAfter", "local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)",
     "local Keys = require(ReplicatedStorage.Shared.Types.Keys) -- (2026-11-13, Modular) the map's instance name"),
    ("replaceLine", 'local map = Workspace:FindFirstChild("ActiveMap")', "local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)"),
]

# ----------------------------------------------------------------------------------------------- PART 11: shared#47 (DEFERRED)
# FinalLayout (weapon inspect's 11-10 file) reads the server's yes / no (Keys.PlayerAttributes.CanPickR15, set by
# AvatarService) instead of RigChoice's list. Lead (11-13 04:1xZ): waits for weapon inspect's sign-off, and goes only
# after audit-server's part 2 (the attribute) is live. Not in modular_drafts.lua.
SUMS["FinalLayout"] = 2633557442
FL_OPS = [
    ("replaceLine", "local RigChoice = require(ReplicatedStorage.Shared.Characters.RigChoice) -- (2026-11-08) AVATAR TYPE row",
     "local Keys = require(ReplicatedStorage.Shared.Types.Keys) -- (2026-11-13, audit shared#47) the AVATAR TYPE row's yes / no"),
    ("replace", "-- (2026-11-08) The AVATAR TYPE row is only for players who may pick R15 (AvatarConfig.Rig.R15Access).",
     "return RigChoice.canPickR15(if player ~= nil then player.UserId else 0, isAdmin)",
     """-- (2026-11-08) The AVATAR TYPE row is only for players who may pick R15. (2026-11-13, audit shared#47) The server
-- decides (AvatarService: RigChoice with its server-only list, again on every IsAdmin change) and replicates a yes / no.
local function rigRowAllowed(): boolean
    local player = Players.LocalPlayer
    return player ~= nil and player:GetAttribute(Keys.PlayerAttributes.CanPickR15) == true"""),
]

def apply_ops(doc, ops):
    for op in ops:
        kind, args = op[0], op[1:]
        getattr(doc, kind)(*args)


def build_parts(v2_source: str) -> str:
    lines = v2_source.split("\n")
    first = lines.index(START)
    last = lines.index(END)
    assert lines.count(START) == 1 and lines.count(END) == 1 and first < last
    body = "\n".join(lines[first + 1:last])
    for old, new in BODY_SWAPS:
        assert body.count(old) == 1, old
        body = body.replace(old, new)
    return "\n".join(tabs(PARTS_HEAD)) + "\n\n" + body + "\n\n" + "\n".join(tabs(PARTS_TAIL)) + "\n"


def emit_part8() -> str:
    def ops_lua(ops):
        out = []
        for op in ops:
            kind = op[0]
            if kind == "replace":
                out.append("e:replace(%s, %s, %s)" % (lua_str(op[1]), lua_str(op[2]), lua_long(op[3])))
            elif kind in ("replaceLine", "insertAfter", "insertBefore"):
                out.append("e:%s(%s, %s)" % (kind, lua_str(op[1]), lua_long(op[2])))
            else:
                raise ValueError(kind)
        return "\n".join(out)
    swaps = "\n".join("body = swap(body, %s, %s)" % (lua_str(o), lua_str(n)) for o, n in BODY_SWAPS)
    return """-------------------------------------------------------------------------------- PART 8: #61 SplattedScreenParts
-- Builds MatchHud/Screens/SplattedScreenParts from the live V2's copied helpers (between its two markers) + HEAD / TAIL,
-- creates it (Archivable; nothing requires it until V1 / V2 land), then saves the V1 / V2 drafts. Same as
-- tools/gen_modular.py (predicted sums in tools/modular_expected.txt).
local H = _G.HudAudit
local E = H.E
local S = "%s"
local out = {}
local HEAD = %s
local TAIL = %s
local v2 = H.resolve(S .. "SplattedScreenV2")
assert(v2 ~= nil and H.sum(v2.Source) == %d, "V2 moved off its base")
local lines = string.split(v2.Source, "\\n")
local first, last
for i, line in lines do
    if line == %s then
        assert(first == nil, "start marker twice")
        first = i
    elseif line == %s then
        assert(last == nil, "end marker twice")
        last = i
    end
end
assert(first ~= nil and last ~= nil and first < last, "markers")
local body = table.concat(lines, "\\n", first + 1, last - 1)
local function swap(text: string, old: string, new: string): string
    local a, b = string.find(text, old, 1, true)
    assert(a ~= nil and string.find(text, old, b + 1, true) == nil, "not unique: " .. old)
    return string.sub(text, 1, a - 1) .. new .. string.sub(text, b + 1)
end
%s
local source = table.concat(E.tabs(HEAD, 0), "\\n") .. "\\n\\n" .. body .. "\\n\\n" .. table.concat(E.tabs(TAIL, 0), "\\n") .. "\\n"
assert(loadstring(source, "=SplattedScreenParts") ~= nil, "SplattedScreenParts does not compile")
local screens = H.resolve(string.sub(S, 1, -2))
local parts = screens:FindFirstChild("SplattedScreenParts")
if parts == nil then
    parts = Instance.new("ModuleScript")
    parts.Name = "SplattedScreenParts"
    parts.Archivable = true
    parts.Source = source
    parts.Parent = screens
    table.insert(out, "PARTS created " .. #source .. " B " .. H.sum(source))
else
    table.insert(out, "PARTS exists " .. H.sum(parts.Source) .. (if parts.Source == source then " (same)" else " DIFFERENT: left alone"))
end
local e = E.open(S .. "SplattedScreenV2", %d)
%s
table.insert(out, e:save())
e = E.open(S .. "SplattedScreenV1", %d)
%s
table.insert(out, e:save())
return table.concat(out, "\\n")
""" % (S, lua_long(PARTS_HEAD), lua_long(PARTS_TAIL), SUMS["V2"], lua_str(START), lua_str(END), swaps,
       SUMS["V2"], ops_lua(V2_OPS), SUMS["V1"], ops_lua(V1_OPS))


def emit_ops(ops) -> str:
    out = []
    for op in ops:
        kind = op[0]
        if kind == "replace":
            out.append("e:replace(%s, %s, %s)" % (lua_str(op[1]), lua_str(op[2]), lua_long(op[3])))
        elif kind in ("replaceLine", "insertAfter", "insertBefore"):
            out.append("e:%s(%s, %s)" % (kind, lua_str(op[1]), lua_long(op[2])))
        else:
            raise ValueError(kind)
    return "\n".join(out)


def emit_part9() -> str:
    return """-------------------------------------------------------------------------------- PART 9: #36 one leave budget
-- QuitModel (peer: weapon inspect's 11-10 LOBBY button) owns the RequestLeaveMatch budget's numbers and rules;
-- MatchHud/Models/LobbyLeave uses them. No behaviour change (each button keeps its own Tokens / TokensAt).
local H = _G.HudAudit
local E = H.E
local U = "%s"
local out = {}
local e = E.open(U .. ".Menus.Model.QuitModel", %d)
%s
table.insert(out, e:save())
e = E.open(U .. ".MatchHud.Models.LobbyLeave", %d)
%s
table.insert(out, e:save())
return table.concat(out, "\\n")
""" % (U, SUMS["QuitModel"], emit_ops(Q_OPS), SUMS["LobbyLeave"], emit_ops(L_OPS))


def emit_part10() -> str:
    return """-------------------------------------------------------------------------------- PART 10: adopt Format / Keys
-- HudCallouts' commas and QueueModel.clock become Shared.Utilities.Format's (byte-for-byte the same bodies); EnemyBars
-- reads the map's name from Types.Keys. No behaviour change.
local H = _G.HudAudit
local E = H.E
local U = "%s"
local out = {}
local e = E.open(U .. ".MatchHud.Screens.HudCallouts", %d)
%s
table.insert(out, e:save())
e = E.open(U .. ".Menus.Model.QueueModel", %d)
%s
table.insert(out, e:save())
e = E.open(U .. ".MatchHud.Screens.EnemyBars", %d)
%s
table.insert(out, e:save())
return table.concat(out, "\\n")
""" % (U, SUMS["HudCallouts"], emit_ops(HC_OPS), SUMS["QueueModel"], emit_ops(QM_OPS), SUMS["EnemyBars"], emit_ops(EB_OPS))


def main():
    os.makedirs("drafts3", exist_ok=True)
    v2_source = open(os.path.join("base3", S + "SplattedScreenV2.lua"), encoding="utf-8").read()
    parts = build_parts(v2_source)
    open(os.path.join("drafts3", S + "SplattedScreenParts.lua"), "w", encoding="utf-8").write(parts)
    print("PARTS %d B %d" % (len(parts.encode()), checksum(parts.encode())))
    expected = ["PARTS %d B %d" % (len(parts.encode()), checksum(parts.encode()))]
    for name, ops in (("SplattedScreenV2", V2_OPS), ("SplattedScreenV1", V1_OPS)):
        doc = sim.Doc(S + name, SUMS["V2" if name.endswith("V2") else "V1"])
        apply_ops(doc, ops)
        doc.save()
        out = "\n".join(doc.lines).encode()
        expected.append("DRAFT %s %d -> %d" % (name, doc.live, checksum(out)))
    for name, path, ops in (("QuitModel", U + ".Menus.Model.QuitModel", Q_OPS), ("LobbyLeave", U + ".MatchHud.Models.LobbyLeave", L_OPS)):
        doc = sim.Doc(path, SUMS[name])
        apply_ops(doc, ops)
        doc.save()
        expected.append("DRAFT %s %d -> %d" % (name, doc.live, checksum("\n".join(doc.lines).encode())))
    for name, path, ops in (("HudCallouts", S + "HudCallouts", HC_OPS), ("QueueModel", U + ".Menus.Model.QueueModel", QM_OPS),
                            ("EnemyBars", S + "EnemyBars", EB_OPS)):
        doc = sim.Doc(path, SUMS[name])
        apply_ops(doc, ops)
        doc.save()
        expected.append("DRAFT %s %d -> %d" % (name, doc.live, checksum("\n".join(doc.lines).encode())))
    doc = sim.Doc(U + ".Menus.Model.FinalLayout", SUMS["FinalLayout"])  # PART 11, deferred: offline only
    apply_ops(doc, FL_OPS)
    doc.save()
    expected.append("DRAFT FinalLayout %d -> %d (PART 11, deferred)" % (doc.live, checksum("\n".join(doc.lines).encode())))
    open("tools/modular_drafts.lua", "w", encoding="utf-8").write(emit_part8() + "\n" + emit_part9() + "\n" + emit_part10())
    open("tools/modular_expected.txt", "w").write("\n".join(expected) + "\n")


if __name__ == "__main__":
    main()
