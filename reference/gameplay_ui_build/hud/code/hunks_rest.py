"""Hunks for Trythis, Final, ServerStatus, HudMotion (D1 only), Final.Announce / Final.Coins / Final.XPFeed (font lines
only). FinalV5 piece A, 2026-11-18. Run: python3 code/hunks_rest.py"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from hunklib import Script, T, finish

# ---------------------------------------------------------------------------------------------- Trythis (D18 + fonts)
t = Script("Trythis")
t.add(t.L(61, 62), t.L(61, 61) + T(r"""
    (2026-11-18, FinalV5 D18 / D29; reference/gameplay_ui_build/hud/CHANGES.md) KeyBar attribute Hidden = true: the key hints
    stay hidden (GameplayScreen keeps the bar's own Visible: touch, the open map). The pills' words are measured in their
    labels' own font (Trythis.fontOf: Luckiest Guy on FinalV5, FredokaOne on FinalV4).
]]
"""))
t.add(t.L(244, 253), T(r"""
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
"""))
t.add(t.L(523, 523), t.L(523, 523) + T(r"""
    _keysHidden: boolean, -- (2026-11-18, FinalV5 D18) KeyBar Hidden = true: the key hints stay hidden
"""))
t.add(t.L(575, 575), t.L(575, 575) + T(r"""
        _keysHidden = false,
"""))
t.add(t.L(581, 581), t.L(581, 581) + T(r"""
    self._keysHidden = keyBar ~= nil and keyBar:GetAttribute("Hidden") == true -- (2026-11-18, FinalV5 D18)
"""))
t.add(t.L(754, 756), T(r"""
        local labelW = Trythis.textWidth(if text ~= nil then text.Text else "", P.LabelTs, Trythis.fontOf(text))
        local keyFont = Trythis.fontOf(hint.Key) -- (2026-11-18, FinalV5) the words in their labels' own font
        kbRows[index] = { Key = Trythis.textWidth(kb, P.KeyTs, keyFont), Label = labelW, On = true }
        padRows[index] = { Key = Trythis.textWidth(if pad ~= "" then pad else kb, P.KeyTs, keyFont), Label = labelW, On = not hint.Fold }
"""))
t.add(t.L(1232, 1232), T(r"""
-- (2026-11-18, FinalV5 D18) KeyBar Hidden = true: no hint shows (the slot keys use the space); GameplayScreen keeps the bar's
-- own Visible (touch, the open map), so the hints themselves stay hidden
local function hideKeys(self: Trythis)
    for _, hint in self._hints do
        setVisible(hint.Button, false)
    end
end

""") + t.L(1232, 1232))
t.add(t.L(1241, 1241), T(r"""
        { "keys", function()
            if self._keysHidden then
                hideKeys(self) -- (2026-11-18, FinalV5 D18)
            else
                stepKeys(self, frame, now, info, entry)
            end
        end },
"""))
t.add(t.L(1267, 1267), t.L(1267, 1267) + T(r"""
    out.KeysHidden = self._keysHidden -- (2026-11-18, FinalV5 D18)
"""))
finish(t)

# ---------------------------------------------------------------------------------------------- Final (D2)
f = Script("Final")
f.add(f.L(22, 23), f.L(22, 22) + T(r"""
    (2026-11-18, FinalV5 D2; reference/gameplay_ui_build/hud/CHANGES.md) Timer attribute ClockRoll = false: on each tick the
    clock's text changes at once (no C2 roll); the colours, the last-10-s kick and overtime stay.
]]
"""))
f.add(f.L(337, 337), f.L(337, 337) + T(r"""
    s._clockRoll = s._timer == nil or (s._timer :: GuiObject):GetAttribute("ClockRoll") ~= false -- (2026-11-18, FinalV5 D2)
"""))
f.add(f.L(612, 612), T(r"""
    -- (2026-11-18, FinalV5 D2) no roll with ClockRoll = false: the new text at once
    local roll = if self._clockAt == -math.huge or self._clockRoll == false then 1 else outCubic(u01(now - self._clockAt, 0.2))
"""))
f.add(f.L(963, 963), f.L(963, 963) + T(r"""
    out.ClockRoll = self._clockRoll ~= false -- (2026-11-18, FinalV5 D2)
"""))
finish(f)

# ---------------------------------------------------------------------------------------------- ServerStatus (fonts)
ss = Script("ServerStatus")
ss.add(ss.L(29, 30), ss.L(29, 29) + T(r"""
    (2026-11-18, FinalV5 D29; reference/gameplay_ui_build/hud/CHANGES.md) the words are measured in their labels' own font
    when it has an Enum.Font (Luckiest Guy on FinalV5); Montserrat ExtraBold (FinalV4) has none: MontserratBold, as before.
]]
"""))
ss.add(ss.L(205, 208), T(r"""
local function textWidth(text: string, size: number, font: Enum.Font?): number
    -- MontserratBold is within 1 px of Figma's Montserrat ExtraBold over these words (measured 2026-11-09). (2026-11-18,
    -- FinalV5) in `font` when given: the label's own (fontOf)
    return TextService:GetTextSize(text, size, font or Enum.Font.MontserratBold, Vector2.new(4096, 4096)).X + 2
end
-- (2026-11-18, FinalV5) a label's font for measuring: its Enum.Font when it has one (Luckiest Guy on FinalV5), else nil
local function fontOf(label: TextLabel?): Enum.Font?
    if label ~= nil and label.Font ~= Enum.Font.Unknown then
        return label.Font
    end
    return nil
end
"""))
ss.add(ss.L(451, 451), T(r"""
                widths[key] = textWidth((string.gsub(item.Text, "%d", "0")), item.Ts, fontOf(item.Label)) -- (2026-11-18, FinalV5) its own font
"""))
finish(ss)

# ---------------------------------------------------------------------------------------------- HudMotion (D1)
h = Script("HudMotion")
h.add(h.L(9, 9), h.L(9, 9) + T(r"""
      :SetRelandHold(hold?)    (2026-11-18, FinalV5 D1) while hold() says true, :Reland keeps the HUD as it is (Duels)
"""))
h.add(h.L(140, 141), h.L(140, 140) + T(r"""
    _relandHold: (() -> boolean)?, -- (2026-11-18, FinalV5 D1)
""") + h.L(141, 141))
h.add(h.L(148, 148), h.L(148, 148) + T(r"""
    self._relandHold = nil
"""))
h.add(h.L(157, 159), T(r"""
function HudMotion.Reland(self: HudMotion, at: number)
    -- (2026-11-18, FinalV5 D1) a hold that says true keeps the HUD as it is (a Duel's rounds: it stays on between them)
    local hold = self._relandHold
    if hold ~= nil then
        local ok, held = pcall(hold)
        if ok and held == true then
            self._relandAt = nil
            return
        end
    end
    self._relandAt = at
end

-- (2026-11-18, FinalV5 D1; reference/gameplay_ui_build/hud/CHANGES.md) :Reland plays nothing while `hold` () says true (the
-- FinalV5 HUD sets one for Duels and clears it when it goes); nil = the re-land always plays (FinalV4 never sets one)
function HudMotion.SetRelandHold(self: HudMotion, hold: (() -> boolean)?)
    self._relandHold = hold
end
"""))
h.add(h.L(246, 246), T(r"""
    return { IntroAt = self._introAt, RelandAt = self._relandAt, IntroLength = INTRO_END, RelandLength = RELAND_END, RelandHold = self._relandHold ~= nil }
"""))
finish(h)

# ---------------------------------------------------------------------------------------------- Final.Announce (fonts)
a = Script("Final.Announce")
a.add(a.L(187, 188), a.L(187, 187) + T(r"""
-- (2026-11-18, FinalV5 D29; reference/gameplay_ui_build/hud/CHANGES.md) the font the parts built here take: the template's
-- own (its KillBanner title's, read by build / bakeSplat), FONT without one. The words are measured in the bound row's font
-- (Announce.fontOf): a Luckiest Guy template (FinalV5) lays its rows out in Luckiest Guy, FinalV4 in FredokaOne
local buildFont = FONT
""") + a.L(188, 188))
a.add(a.L(482, 491), T(r"""
-- The width of `text` in FredokaOne at TextSize `size`. (2026-11-18, FinalV5) in `font` when given (the bound row's).
local function textWidth(text: string, size: number, font: Enum.Font?): number
    if text == "" then
        return 0
    end
    local ok, bounds = pcall(function(): Vector2
        return TextService:GetTextSize(text, 100, font or Enum.Font.FredokaOne, Vector2.new(100000, 1000))
    end)
    return (if ok then bounds.X else 62 * #text) * size / 100
end

-- (2026-11-18, FinalV5) the font a label's words are measured in: its own Enum.Font (Luckiest Guy on FinalV5), else
-- FredokaOne
function Announce.fontOf(label: Instance?): Enum.Font
    if label ~= nil and label:IsA("TextLabel") and label.Font ~= Enum.Font.Unknown then
        return label.Font
    end
    return Enum.Font.FredokaOne
end
"""))
# fitLine: the doc's last line, the signature and the four measures
a.add(a.L(553, 574), T(r"""
-- words instead (A_MIN at the least). (2026-11-18, FinalV5) measured in `font` when given (the bound row's).
function Announce.fitLine(plain: string, look: string?, font: Enum.Font?): (number, number, number)
    if look == "Splat" then -- (2026-11-09) the words on the band, Pad clear of its ends; the band stretches, past MaxW the words shrink
        local S = Announce.Splat
        local splatSize = S.Size * FIGMA_TEXT
        local splatWidth = textWidth(plain, splatSize, font)
        local around = S.RowW - S.PanelW + 2 * S.Pad
        if splatWidth + around > S.MaxW then
            splatSize = math.max(S.MinSize * FIGMA_TEXT, splatSize * (S.MaxW - around) / splatWidth)
            splatWidth = textWidth(plain, splatSize, font)
        end
        return splatSize, splatWidth, math.max(1, (splatWidth + around) / S.RowW)
    end
    local size = A_SIZE * FIGMA_TEXT
    local width = textWidth(plain, size, font)
    local beside = ROW_ENDS + 2 * A_PAD
    if width + beside > A_MAX_W then
        size = math.max(A_MIN * FIGMA_TEXT, size * (A_MAX_W - beside) / width)
        width = textWidth(plain, size, font)
    end
    return size, width, math.max(1, (width + beside) / ROW_W)
end
"""))
a.add(a.L(660, 662), T(r"""
function Announce.bannerLayout(name: string, rest: string, keyText: string, font: Enum.Font?): BannerLayout
    local size = B_SIZE * FIGMA_TEXT
    local nameWidth, restWidth = textWidth(name, size, font), textWidth(rest, size, font) -- (2026-11-18, FinalV5) the bound font
"""))
a.add(a.L(779, 779), T(r"""
        FontFace = buildFont, -- (2026-11-18, FinalV5) the template's own font (FONT without one)
"""))
a.add(a.L(1005, 1005), a.L(1005, 1005) + T(r"""
    buildFont = look.Font -- (2026-11-18, FinalV5) the parts built here take the template's own font
"""))
a.add(a.L(459, 459), a.L(459, 459) + T(r"""
    _font: Enum.Font, -- (2026-11-18, FinalV5) the words' font for measuring (the bound row's: Announce.fontOf)
"""))
a.add(a.L(1403, 1403), a.L(1403, 1403) + T(r"""
        _font = Announce.fontOf(a.Rows[1].Line), -- (2026-11-18, FinalV5) the row's own font
"""))
a.add(a.L(1459, 1459), T(r"""
    local size, width, stretch = Announce.fitLine(plain, self._look, self._font) -- (2026-11-18, FinalV5) in the row's own font
"""))
a.add(a.L(1876, 1876), T(r"""
        Layout = Announce.bannerLayout(name, " ready!", keyText, self._font), -- (2026-11-18, FinalV5) the bound font
"""))
a.add(a.L(2526, 2527), a.L(2526, 2526) + T(r"""
    buildFont = killLook(screen).Font -- (2026-11-18, FinalV5) the band's words in the template's own font
""") + a.L(2527, 2527))
finish(a)

# ---------------------------------------------------------------------------------------------- Final.Coins (font)
c = Script("Final.Coins")
c.add(c.L(57, 57), c.L(57, 57) + T(r"""
-- (2026-11-18, FinalV5 D29; reference/gameplay_ui_build/hud/CHANGES.md) a label made here (the pill's number when the
-- template has none) takes the template's own text font, its screen's first label's (Luckiest Guy on FinalV5), else FONT
local function fontLike(node: Instance): Font
    local screen = node:FindFirstAncestor("Screen") or node
    local sample = screen:FindFirstChildWhichIsA("TextLabel", true)
    return if sample ~= nil then sample.FontFace else FONT
end
"""))
c.add(c.L(365, 365), T(r"""
    l.FontFace = fontLike(parent) -- (2026-11-18, FinalV5) the template's own font
"""))
finish(c)

# ---------------------------------------------------------------------------------------------- Final.XPFeed (font)
x = Script("Final.XPFeed")
x.add(x.L(189, 206), T(r"""
-- `text`'s width in px drawn at `px` px (FredokaOne, at the whole size a TextLabel draws: TextService, kerning in).
-- (2026-11-18, FinalV5) in `font` when given: the template line's own (XPFeed.fontOf; Luckiest Guy on FinalV5)
function XPFeed.textWidth(text: string, px: number, font: Enum.Font?): number
    if text == "" then
        return 0
    end
    local face = font or Enum.Font.FredokaOne
    local size = clamp(math.round(px), 1, 100)
    local key = tostring(size) .. "|" .. face.Name .. "|" .. text
    local known = widths[key]
    if known ~= nil then
        return known
    end
    local ok, bounds = pcall(function()
        return TextService:GetTextSize(text, size, face, Vector2.new(100000, 1000))
    end)
    local width = if ok and typeof(bounds) == "Vector2" and bounds.X > 0 then bounds.X else tableWidth(text) * size / 100
    widths[key] = width
    return width
end
-- (2026-11-18, FinalV5) a label's font for measuring: its Enum.Font when it has one (Luckiest Guy on FinalV5), else FredokaOne
function XPFeed.fontOf(label: Instance?): Enum.Font
    if label ~= nil and label:IsA("TextLabel") and label.Font ~= Enum.Font.Unknown then
        return label.Font
    end
    return Enum.Font.FredokaOne
end
"""))
x.add(x.L(609, 609), x.L(609, 609) + T(r"""
        _font = XPFeed.fontOf(text), -- (2026-11-18, FinalV5) the lines' font for measuring
"""))
x.add(x.L(900, 901), T(r"""
    local textW = XPFeed.textWidth(line.Full, px, self._font) / k
    return self._wordsLeft + textW, textW, XPFeed.textWidth(line.Pre, px, self._font) / k, XPFeed.textWidth(line.Num, px, self._font) / k
"""))
finish(x)
