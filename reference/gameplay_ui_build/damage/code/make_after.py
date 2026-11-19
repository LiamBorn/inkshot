# FinalV5 piece D (damage numbers): builds after/CombatTextScreen.lua from before/CombatTextScreen.lua with exact hunks,
# checks each old text is unique where it is applied, prints bytes / checksum ((h*31+byte) mod 2^32), and writes
#   code/hunks.json      the multi_edit "edits" list (same old / new, same order)
#   code/hunks_dry.lua   the same hunks as Lua strings, for the Studio dry run (applied to the live Source there)
# Code blocks are written with 4-space indents here and turned into tabs (leading groups of 4 only).
import json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
before = open(os.path.join(ROOT, "before", "CombatTextScreen.lua"), encoding="utf-8").read()
LINES = before.split("\n")


def tabs(block):
    out = []
    for line in block.split("\n"):
        m = re.match(r"^( {4})+", line)
        if m:
            n = len(m.group(0)) // 4
            line = "\t" * n + line[len(m.group(0)):]
        out.append(line)
    return "\n".join(out)


def old(a, b):
    return "\n".join(LINES[a - 1:b])


H = []  # (old, new)

# 1. header: the Video look
H.append((old(50, 50), old(50, 50) + "\n" + "\n".join("\t                  " + s for s in [
    "(2026-11-18, FinalV5; the user: \"Change the damage for shooting an enemy to be the same font as everything",
    "within the frame Lucky Guy (Have the animation and color be the same as within the video)\"; reference/",
    "gameplay_ui_plan PLAN.md round 3, M20, D26-D28; build reference/gameplay_ui_build/damage) The \"Video\" look: ONE",
    "running total per enemy in Luckiest Guy (VideoHit, built in code at the first one), at the Pop look's spot and",
    "world size (Pop.Place, DigitStuds, MinDigit..MaxDigit), upright, never stacked. Its colour follows the latest",
    "hit: a body hit pink, a headshot cream -> yellow (Video.Body / Head: a fill that ages Light -> Aged, a deeper",
    "Edge lower-left through a UIGradient, a dark Outline). Each hit writes the new total at once and pops it x1 ->",
    "Peak -> x1 about the digits' bottom-left corner while the fill flashes white; with no new hit it settles to",
    "Video.Small as the fill deepens; it holds Video.Hold after the latest hit, then fades (Video.Fade). The splat",
    "pins it where the enemy fell, in its hit colour (no red). Hits within Pop.MergeWindow (a shotgun's pellets) are",
    "one hit: one pop, cream if a headshot was in it. The switch: DamageNumbers' Look \"Video\" always; by itself",
    "(Look \"Pop\" or none) while the GameplayHUDScreen beside this screen has a VideoHuds Version (FinalV5), unless",
    "DamageNumbers' AutoVideo is false (the rollback that keeps Pop on FinalV5). \"Pop\", \"Ink\" and \"Classic\" are",
    "unchanged.",
])))

# 2. the Style type
H.append((old(101, 101), 'type Style = "White" | "Gold" | "Red" | "Ink" | "Pop" | "Video"'))

# 3. the Number type: the Video fields
H.append((old(146, 148), tabs("""    PopJitter: number,
    DropAt: number?,
    -- (2026-11-18) the Video look: a VideoHit copy, its colour family ("Body" / "Head": the latest hit's), when its latest
    -- pop started, the fill / edge / outline colours it drew last, its fill gradient and outline label, and what Step
    -- drew (for Inspect)
    Video: boolean,
    Kind: string,
    VideoAt: number,
    Fill: Color3?,
    Edge: Color3?,
    LineColor: Color3?,
    Gradient: UIGradient?,
    Outline: TextLabel?,
    VideoWhite: number,
    VideoAge: number,
    VideoAlpha: number,
}""")))

# 4. Fields
H.append((old(271, 271), old(271, 271) + "\n" + tabs(
    "    _videoTemplate: GuiObject?, -- (2026-11-18) the Video look's number (built in code under DamageNumbers at its first use)")))

# 5. the Video look's numbers
H.append((old(396, 396), old(396, 396) + "\n" + tabs("""-- (2026-11-18, FinalV5 round 3: the user's reference video measured frame by frame, 2:01.4-2:35; reference/gameplay_ui_plan
-- PLAN.md "Round 3" point 3, M20, D26-D28; build reference/gameplay_ui_build/damage) the Video look. Where it sits and how
-- big (Pop.Place / ShoulderIn / ShoulderGap / Right / Up, Pop.DigitStuds / MinDigit / MaxDigit) and the merge window
-- (Pop.MergeWindow) are the Pop look's
CombatTextScreen.Video = {
    Font = "rbxasset://fonts/families/LuckiestGuy.json",
    -- LuckiestGuy in Roblox, measured 2026-11-18 at TextSize 100: a digit 71-75 px tall (FredokaOne's 61-62 in the same
    -- capture), the row from 4.4 px above the line's top to 71.6 px below it; TextSize is this face's hhea line (1 em).
    -- DigitRatio = a total's digit height / TextSize (2-3 digits span 0.72-0.75); DigitBottom = their bottom below the
    -- line's top, per TextSize
    DigitRatio = 0.73,
    DigitBottom = 0.71,
    -- the colours (the video: body hits pink, headshots cream -> yellow; PLAN.md round 3): the fill (Light, aging to
    -- Aged), the deeper Edge lower-left, the Outline
    Body = {
        Light = Color3.fromHex("#FFDCEB"),
        Aged = Color3.fromHex("#F25A8A"),
        Edge = Color3.fromHex("#D8336A"),
        Outline = Color3.fromHex("#3A1519"),
    },
    Head = {
        Light = Color3.fromHex("#FFF8E0"),
        Aged = Color3.fromHex("#F7E07A"),
        Edge = Color3.fromHex("#E8B83A"),
        Outline = Color3.fromHex("#3A2A14"),
    },
    Rotation = 135, -- the fill's UIGradient runs from the top-right to the lower-left (the plan's CSS 225deg)
    EdgeFrom = 0.42, -- the fill keeps its colour to here, then deepens to the Edge
    EdgeFlash = 0.6, -- the share of the white flash the Edge takes
    StrokePerDigit = 0.08, -- the Outline's thickness per px of digit height (3 px on a 38 px total)
    -- a hit: the new total at once; x1 -> Peak in PopUp (Quad Out), back to x1 in PopBack (Quad Out), about the digits'
    -- bottom-left corner; the fill white for White s, back in WhiteOut (Quad Out)
    Peak = 1.25,
    PopUp = 0.03,
    PopBack = 0.12,
    White = 0.05,
    WhiteOut = 0.08,
    -- no new hit: from SettleAt it shrinks to Small in Settle (Quad Out); from AgeAt the fill moves to Aged in Age (Linear)
    SettleAt = 0.15,
    Settle = 0.25,
    Small = 0.65,
    AgeAt = 0.12,
    Age = 0.35,
    -- its life: Hold s after the latest hit (an eliminated enemy's where it fell), then Fade (Quad Out)
    Hold = 1.5,
    Fade = 0.2,
    Pool = 12, -- Video numbers at most at once (one per enemy)
}
-- (2026-11-18) the GameplayHUDScreen Versions that bring the Video look by themselves (lookOf)
CombatTextScreen.VideoHuds = { FinalV5 = true } :: { [string]: boolean }
local WHITE = Color3.new(1, 1, 1)""")))

# 6. textWidth: another face
H.append((old(398, 401), tabs("""-- Width of a one-line FredokaOne text (any unit; only ratios are used). (2026-11-18) `font`: another face (the Video
-- look's LuckiestGuy); px at TextSize 100 = POP_BASE.
local function textWidth(text: string, font: Enum.Font?): number
    local ok, bounds = pcall(function(): Vector2
        return TextService:GetTextSize(text, 100, font or Enum.Font.FredokaOne, Vector2.new(100000, 1000))""")))

# 7. the VideoHit builder
H.append((old(620, 620), tabs("""-- (2026-11-18) the Video look's number, built in code at its first use (hidden; numbers are copies of it): the text's
-- line box at POP_BASE (TextSize 100) as wide as the digits. "Outline" = the digits' dark outline (a UIStroke round
-- invisible text: a stroke on the fill's own label would take the fill's gradient), "Text" over it = the fill (white
-- text through the UIGradient "Fill"); its HudPop UIScale sizes both (the outline too)
local function videoTemplate(holder: GuiObject, zIndex: number): GuiObject
    local existing = holder:FindFirstChild("VideoHit")
    if existing ~= nil and existing:IsA("GuiObject") then
        existing.Visible = false
        return existing
    end
    local video = CombatTextScreen.Video
    local frame = Instance.new("Frame")
    frame.Name = "VideoHit"
    frame.BackgroundTransparency = 1
    frame.AnchorPoint = Vector2.new(0.5, 0.5)
    frame.Size = UDim2.fromOffset(POP_BASE, POP_BASE)
    frame.ZIndex = zIndex
    frame.Visible = false
    local function label(name: string, z: number): TextLabel
        local text = Instance.new("TextLabel")
        text.Name = name
        text.BackgroundTransparency = 1
        text.AnchorPoint = Vector2.new(0.5, 0.5)
        text.Position = UDim2.fromScale(0.5, 0.5)
        text.Size = UDim2.fromScale(1, 1)
        text.FontFace = Font.new(video.Font)
        text.TextSize = POP_BASE
        text.Text = "0"
        text.AutoLocalize = false
        text.TextXAlignment = Enum.TextXAlignment.Center
        text.TextYAlignment = Enum.TextYAlignment.Center
        text.ZIndex = z
        text.Parent = frame
        return text
    end
    local outline = label("Outline", zIndex)
    outline.TextColor3 = video.Body.Outline
    outline.TextTransparency = 1
    local stroke = Instance.new("UIStroke")
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
    stroke.Color = video.Body.Outline
    stroke.Thickness = video.StrokePerDigit * video.DigitRatio * POP_BASE
    stroke.LineJoinMode = Enum.LineJoinMode.Round
    stroke.Parent = outline
    local text = label("Text", zIndex + 1)
    text.TextColor3 = WHITE
    local fill = Instance.new("UIGradient")
    fill.Name = "Fill"
    fill.Rotation = video.Rotation
    fill.Color = ColorSequence.new(video.Body.Light, video.Body.Edge)
    fill.Parent = text
    local scale = Instance.new("UIScale")
    scale.Name = "HudPop"
    scale.Parent = frame
    mark(frame)
    frame.Parent = holder
    return frame
end

""") + old(620, 620)))

# 8. new(): the field
H.append((old(672, 673), tabs("""            else nil,
        _videoTemplate = nil, -- (2026-11-18) built at the Video look's first number
    } :: Fields, CombatTextScreen)""")))

# 9. newNumber: the VideoHit copy and its fields
H.append((old(813, 817), tabs("""local function newNumber(self: CombatTextScreen, pop: boolean?, video: boolean?): Number?
    local info = self._styles.White
    local holder = self._holder
    -- (2026-11-18) a Video look number copies VideoHit (built at the first one)
    if video and self._videoTemplate == nil and holder ~= nil then
        self._videoTemplate = videoTemplate(holder :: GuiObject, if info ~= nil then info.Template.ZIndex else 1)
    end
    -- (2026-11-06) a Pop look number copies PopHit
    local source: GuiObject? = if video then self._videoTemplate
        elseif pop then self._popTemplate
        elseif info ~= nil then info.Template
        else nil""")))
H.append((old(858, 860), tabs("""        PopJitter = 0,
        DropAt = nil,
        Video = video == true,
        Kind = "Body",
        VideoAt = -math.huge,
        Fill = nil,
        Edge = nil,
        LineColor = nil,
        Gradient = if video then frame:FindFirstChild("Fill", true) :: UIGradient? else nil,
        Outline = if video then frame:FindFirstChild("Outline") :: TextLabel? else nil,
        VideoWhite = 0,
        VideoAge = 0,
        VideoAlpha = 1,
    }""")))

# 10. takeNumber: a Video pool
H.append((old(865, 865), "local function takeNumber(self: CombatTextScreen, victimId: number?, hold: number, pop: boolean?, video: boolean?): (Number?, boolean)"))
H.append((old(869, 869), old(869, 869) + "\n" + tabs(
    "    local wantVideo = video == true -- (2026-11-18) Video look numbers (VideoHit copies): a pool of their own")))
H.append((old(872, 872), tabs(
    "            if number.Active and number.Pop == wantPop and number.Video == wantVideo and number.VictimId == victimId and not number.Killed")))
H.append((old(881, 881), tabs("        if number.Pop ~= wantPop or number.Video ~= wantVideo then")))
H.append((old(892, 893), tabs("""    if count < (if wantVideo then CombatTextScreen.Video.Pool elseif wantPop then CombatTextScreen.Pop.Pool else CombatTextScreen.NumberPool) then
        return newNumber(self, wantPop, wantVideo), true""")))

# 11. setVideoText
H.append((old(913, 913), tabs("""-- (2026-11-18) a Video number's text: both labels; its frame is the line box at POP_BASE, as wide as the LuckiestGuy digits
local function setVideoText(number: Number, text: string)
    local label = number.Text
    if label == nil or label.Text == text then
        return
    end
    label.Text = text
    if number.Outline ~= nil then
        (number.Outline :: TextLabel).Text = text
    end
    number.Frame.Size = UDim2.fromOffset(textWidth(text, Enum.Font.LuckiestGuy) + POP_PAD * 2, POP_BASE)
end

""") + old(913, 913)))

# 12. lookOf: the Video look (by itself beside a FinalV5 HUD)
H.append((old(950, 950), tabs("""-- (2026-11-18, FinalV5) the Version of the GameplayHUDScreen beside this screen (both are UiScreens' copies in PlayerGui;
-- a spec's host folder may hold one), else nil
local function hudVersion(self: CombatTextScreen): any
    local parent = self._gui.Parent
    local hud = if parent ~= nil then parent:FindFirstChild("GameplayHUDScreen") else nil
    return if hud ~= nil and hud:IsA("ScreenGui") then hud:GetAttribute("Version") else nil
end

""") + old(950, 950)))
H.append((old(959, 959), tabs("""    -- (2026-11-18) "Video": the Look attribute "Video"; or by itself (Look "Pop" or none) while the HUD beside this screen
    -- has a VideoHuds Version (FinalV5), unless DamageNumbers' AutoVideo is false (the rollback: Pop on FinalV5 too)
    if holder ~= nil then
        if look == "Video" then
            return "Video"
        end
        local version = hudVersion(self)
        if (look == nil or look == "Pop") and holder:GetAttribute("AutoVideo") ~= false and type(version) == "string"
            and CombatTextScreen.VideoHuds[version] == true then
            return "Video"
        end
    end
""") + old(959, 959)))

# 13. OnHit
H.append((old(1060, 1060), tabs("""    local hold = if look == "Video" then CombatTextScreen.Video.Hold + CombatTextScreen.Video.Fade
        elseif look == "Pop" then CombatTextScreen.Pop.Hold + CombatTextScreen.Pop.Fade""")))
H.append((old(1077, 1077), tabs(
    '        number, fresh = takeNumber(self, if stack then nil else victimId, hold, look == "Pop", look == "Video")')))
H.append((old(1107, 1108), tabs("""    if look == "Video" then
        -- (2026-11-18) the new total at once; the hit's colour family and a pop with a white flash, unless it lands within
        -- Pop.MergeWindow of the latest pop (a shotgun's pellets: one hit, cream if any was a headshot); the eliminating hit
        -- pins the number where the enemy was, in its hit colour (no red)
        number.Style = "Video"
        local kind = if zone == "Head" then "Head" else "Body"
        if fresh or now - number.VideoAt >= CombatTextScreen.Pop.MergeWindow then
            number.VideoAt = now
            number.Kind = kind
        elseif kind == "Head" then
            number.Kind = "Head"
        end
        if fresh then
            number.Fill, number.Edge, number.LineColor = nil, nil, nil
        end
        setVideoText(number, Format.thousands(math.floor(number.Total + 0.5)))
        number.Shown = number.Total
        local locate = self._locate
        if killed and locate ~= nil and victimId ~= nil then
            local ok, chest = pcall(locate, victimId :: number)
            if ok and typeof(chest) == "Vector3" then
                number.Chest = chest
            end
        end
        return
    end
""") + old(1107, 1108)))

# 14. stepVideoNumber + the routing
H.append((old(1511, 1512), tabs("""-- (2026-11-18) Quad Out
local function quadOut(u: number): number
    local v = 1 - math.clamp(u, 0, 1)
    return 1 - v * v
end

--[[
    (2026-11-18, FinalV5) The Video look's number: at the Pop look's spot (Pop.Place "Shoulder": the digits' bottom-left
    corner just above the enemy's screen-right shoulder; else above-right of its head), following the enemy (SetLocate)
    until the splat pins it, else above the hit point; sized in the world like Pop (Pop.DigitStuds within MinDigit..
    MaxDigit px at 1080p, through Video.DigitRatio). From its latest pop: x1 -> Peak in PopUp, back in PopBack (Quad Out),
    settling to Small from SettleAt in Settle (Quad Out), all about the digits' bottom-left corner; the fill white for
    White, back in WhiteOut (Quad Out), aging Light -> Aged from AgeAt in Age (Linear); the Edge takes EdgeFlash of the
    flash; the Outline its family's. Hold after the latest hit, then Fade (Quad Out).
]]
local function stepVideoNumber(self: CombatTextScreen, number: Number, camera: Camera?, now: number)
    local pop = CombatTextScreen.Pop
    local video = CombatTextScreen.Video
    local chest: Vector3? = nil
    local locate = self._locate
    if locate ~= nil and number.VictimId ~= nil and not (number.Killed and number.Chest ~= nil) then
        local ok, position = pcall(locate, number.VictimId :: number)
        if ok and typeof(position) == "Vector3" then
            chest = position
            number.Chest = position
        end
    end
    chest = chest or number.Chest
    local head: Vector3? = nil
    if chest ~= nil then
        head = (chest :: Vector3) + Vector3.new(0, CombatTextScreen.HeadCentre, 0)
    elseif number.World ~= nil then
        head = (number.World :: Vector3) + Vector3.new(0, CombatTextScreen.HeadLift, 0)
    end
    local alpha = 1
    local idle = now - number.LastHit - video.Hold
    if idle > 0 then
        local u = idle / video.Fade
        if u >= 1 then
            number.Active = false
            number.Frame.Visible = false
            return
        end
        alpha = 1 - quadOut(u)
    end
    local holder = self._holder
    if head == nil or camera == nil or holder == nil then
        number.Frame.Visible = false
        return
    end
    local cam = camera :: Camera
    local across = cam.CFrame.RightVector
    across = Vector3.new(across.X, 0, across.Z)
    across = if across.Magnitude > 1e-3 then across.Unit else Vector3.xAxis
    local anchor = if pop.Place == "Shoulder"
        then (head :: Vector3)
            + Vector3.new(0, CombatTextScreen.ShoulderLift - CombatTextScreen.HeadCentre + pop.ShoulderGap, 0)
            + across * pop.ShoulderIn
        else (head :: Vector3) + Vector3.new(0, pop.Up, 0) + across * pop.Right
    local projected = cam:WorldToViewportPoint(anchor)
    if projected.Z <= 0.05 then
        number.Frame.Visible = false
        return
    end
    local k = math.max(self._root.AbsoluteSize.Y, 1) / 1080
    local perStud = cam.ViewportSize.Y / (2 * projected.Z * math.tan(math.rad(cam.FieldOfView) / 2))
    local digit = math.clamp(pop.DigitStuds * perStud, pop.MinDigit * k, pop.MaxDigit * k)
    -- the latest pop: its size and colours
    local t = now - number.VideoAt
    local size = 1
    if not UiFx.IsReducedMotion() then
        if t < video.PopUp then
            size = 1 + (video.Peak - 1) * quadOut(t / video.PopUp)
        elseif t < video.PopUp + video.PopBack then
            size = video.Peak + (1 - video.Peak) * quadOut((t - video.PopUp) / video.PopBack)
        end
        if t > video.SettleAt then
            size *= 1 + (video.Small - 1) * quadOut((t - video.SettleAt) / video.Settle)
        end
    end
    local white = if t < video.White then 1 else 1 - quadOut((t - video.White) / video.WhiteOut)
    local age = math.clamp((t - video.AgeAt) / video.Age, 0, 1)
    local tone = if number.Kind == "Head" then video.Head else video.Body
    local fill = tone.Light:Lerp(tone.Aged, age):Lerp(WHITE, white)
    local edge = tone.Edge:Lerp(WHITE, white * video.EdgeFlash)
    local gradient = number.Gradient
    if gradient ~= nil and (fill ~= number.Fill or edge ~= number.Edge) then
        gradient.Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, fill),
            ColorSequenceKeypoint.new(video.EdgeFrom, fill),
            ColorSequenceKeypoint.new(1, edge),
        })
    end
    number.Fill, number.Edge = fill, edge
    local outline = number.Outline
    if outline ~= nil and number.LineColor ~= tone.Outline then
        number.LineColor = tone.Outline
        outline.TextColor3 = tone.Outline
        local stroke = outline:FindFirstChildOfClass("UIStroke")
        if stroke ~= nil then
            stroke.Color = tone.Outline
        end
    end
    -- the frame (the digits' line box) is centred on its spot so the digits' bottom-left corner stays on the anchor
    local scale = digit / video.DigitRatio / POP_BASE * size
    local corner = Vector2.new(number.Frame.Size.X.Offset / 2 - POP_PAD, -(video.DigitBottom - 0.5) * POP_BASE) * scale
    local at = Vector2.new(projected.X, projected.Y) - CombatTextScreen.guiInset() - (holder :: GuiObject).AbsolutePosition + corner
    number.Frame.Position = UDim2.fromOffset(math.round(at.X), math.round(at.Y)) -- an Offset is whole px: rounded, not cut
    number.Frame.Rotation = 0
    number.Scale.Scale = scale
    number.Frame.Visible = true
    fade(number.Faders, 1 - alpha)
    number.PopScale = size
    number.PopDigit = digit / k
    number.VideoWhite, number.VideoAge, number.VideoAlpha = white, age, alpha
end

local function stepNumber(self: CombatTextScreen, number: Number, camera: Camera?, now: number)
    if number.Video then
        stepVideoNumber(self, number, camera, now) -- (2026-11-18)
        return
    end
    if number.Pop then""")))

# 15. Inspect
H.append((old(2474, 2474), tabs(
    '            table.insert(numbers, Format.thousands(math.floor(number.Total + 0.5)) .. ":" .. (if number.Video then "Video" .. number.Kind elseif number.Pop then "Pop" .. number.Tone else number.Style))')))
H.append((old(2485, 2485), old(2485, 2485) + "\n" + tabs(
    "    local videos: { { [string]: any } } = {} -- (2026-11-18) the Video look's numbers: what Step drew last")))
H.append((old(2488, 2488), tabs(
    "            table.insert(scales, math.round((if number.Pop or number.Video then number.PopScale else number.Scale.Scale) * 1000) / 1000)")))
H.append((old(2492, 2493), old(2492, 2493) + "\n" + tabs("""            if number.Video then
                table.insert(videos, {
                    Total = math.floor(number.Total + 0.5),
                    Text = if number.Text ~= nil then (number.Text :: TextLabel).Text else "",
                    Kind = number.Kind,
                    Scale = math.round(number.PopScale * 1000) / 1000,
                    Digit = math.round(number.PopDigit * 10) / 10,
                    White = math.round(number.VideoWhite * 1000) / 1000,
                    Age = math.round(number.VideoAge * 1000) / 1000,
                    Alpha = math.round(number.VideoAlpha * 1000) / 1000,
                    Fill = if number.Fill ~= nil then (number.Fill :: Color3):ToHex() else nil,
                    Edge = if number.Edge ~= nil then (number.Edge :: Color3):ToHex() else nil,
                    Outline = if number.LineColor ~= nil then (number.LineColor :: Color3):ToHex() else nil,
                    Killed = number.Killed,
                    Pinned = number.Killed and number.Chest ~= nil,
                })
            end""")))
H.append((old(2542, 2543), tabs("""        PopSlots = slots,
        VideoNumbers = videos, -- (2026-11-18)
        HudVersion = hudVersion(self),
        Stacked = lookOf(self) ~= "Video" and stackedOf(self),""")))

# 16. Destroy
H.append((old(2599, 2600), tabs("""    self._popTemplate = nil
    self._videoTemplate = nil
    self._locate = nil""")))

# apply in order, each old unique in the text it is applied to
text = before
for i, (o, n) in enumerate(H):
    c = text.count(o)
    if c != 1:
        sys.exit("hunk %d: old text found %d times: %r" % (i + 1, c, o[:80]))
    if o == n:
        sys.exit("hunk %d: no change" % (i + 1))
    text = text.replace(o, n, 1)

for i, (o, n) in enumerate(H):
    if "\r" in n:
        sys.exit("CR in hunk %d" % (i + 1))
nonascii = [(i + 1, ch) for i, (o, n) in enumerate(H) for ch in n if ord(ch) > 126]
if nonascii:
    sys.exit("non-ASCII in new text: %r" % nonascii[:5])
if re.search(r"^ +\S", "\n".join(n for _, n in H), re.M):
    print("WARNING: a new line starts with spaces (not tabs)")

def checksum(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return h

open(os.path.join(ROOT, "after", "CombatTextScreen.lua"), "w", encoding="utf-8", newline="").write(text)
bb = before.encode("utf-8")
ab = text.encode("utf-8")
print("before", len(bb), checksum(bb))
print("after ", len(ab), checksum(ab))
print("hunks", len(H), "new lines", text.count("\n") + 1)

json.dump([{"old_string": o, "new_string": n} for o, n in H], open(os.path.join(HERE, "hunks.json"), "w"), ensure_ascii=True)


def lua_str(s):
    out = ['"']
    for ch in s:
        o = ord(ch)
        if ch == "\\":
            out.append("\\\\")
        elif ch == '"':
            out.append('\\"')
        elif ch == "\n":
            out.append("\\n")
        elif ch == "\t":
            out.append("\\t")
        elif o < 32 or o > 126:
            for b in ch.encode("utf-8"):
                out.append("\\%d" % b)
        else:
            out.append(ch)
    out.append('"')
    return "".join(out)

with open(os.path.join(HERE, "hunks_dry.lua"), "w") as f:
    f.write("local HUNKS = {\n")
    for o, n in H:
        f.write("{ " + lua_str(o) + ",\n  " + lua_str(n) + " },\n")
    f.write("}\n")
print("wrote hunks.json, hunks_dry.lua")
