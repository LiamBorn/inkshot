# (stage 3, 2026-10-28) Final.Coins: the orange "Goo" coin line out (the plate Unit, Bonus1-4, Hist1-2, their motion,
# the words / names and the Final.Goo plate hookup). Coins keeps the currency pill and the flying coins, always as the
# Style = "XP" branch did. Notes: strip/stage3/NOTES_COINS.md.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayHUDNew.Final.Coins"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def D(text):
    """A doc block: "»" = a tab (T() can't keep a tab followed by 4+ spaces)."""
    return text.replace("»", "\t")


HEADER = D("""--[[
»GameplayHUDNew.Final.Coins (2026-10-21; plan reference/final_gameplay_hud/PLAN.md §8 M5 / M7 + §9 B1-B5, names in
»build/CONTRACT.md, record build/coins/CHANGES.md) — the currency pill and the coins flying to it on a GameplayHUDScreen
»template with Design = "Final". Final makes one and steps it every frame, after Final.XPFeed (which shows the coin
»lines); MatchHud's coin lines reach it through GameplayHUDNew:OnReward and Final. The motion is the plan preview's
»(preview/src/final.js coinReward / stepCoins / renderCoins; videos/final_coins.mp4).
»Every pose is a function of time stamps (frame-stepped, no TweenService), as the rest of the HUD.
»The screen's own show / hide fade (UiScreens.Transitions) owns every transparency while it runs: Step writes none then
»(poses and words go on), and every write compares with the live value (nothing cached), so the next quiet Step heals
»whatever a fade left.
»(2026-10-27 polish, build/polish/CONTRACT.md, record build/polish/xpfeed/CHANGES.md) a line's coins leave the XP line's
»number (the origin Final sets with SetCoinOrigin, asked again as they leave; else the coin feed's centre), timed like
»the XP lines (Screen.XPFeed's Stagger apart, Clear + XPFlyAfter after their line lands: the preview's).
»(2026-10-28, old HUD cleanup stage 3, build/cleanup/strip/stage3/NOTES_COINS.md) the orange "Goo" coin line is gone:
»its plate (Unit), bonus and history lines (Bonus1-4, Hist1-2), their motion, words and names, and the Final.Goo plate
»hookup. A Screen.CoinFeed with Style = "XP" has hidden it since 10-27 (Final.XPFeed shows the lines); every template
»now gets that. One without Style = "XP" (absent / "Goo", the old rollback) shows no coin line at all (Final.XPFeed
»binds only on "XP"); its coins leave the coin feed's centre (an origin when Final sets one), timed like the XP lines,
»and the pill is as before. The template's orange parts stay in it, untouched and hidden.

»Parts (under the clone's Screen, as the Figma import draws them: Drafts.FinalGameplayHUDScreen_Import; any that is
»missing is built at runtime from the import's pictures and carries HudNewRuntime):
»  CoinFeed        the Figma Points Feed box (1189:446): only its centre (where the coins leave without an origin) and
»                  its Unit.Coin's picture (the flying coins') are read. It stays hidden: at bind with every part in it,
»                  and at every Step (GameplayHUDNew shows it each frame the map is closed). A built one is an empty box
»                  x0.8 toward (961, 842) (§2b); beside today's Line1 / Line2 feed it is CoinFeedFinal
»  Currency        (B1-B5) the Figma Currency pill (Group 518 > Currency 1193:774): Panel, Gloss, CoinBack, Coin, Amount,
»                  Shine (a white copy of the Panel picture when missing). Calibrated on its coin (45 px, centred on
»                  (1649.5, 539.5)); off the right edge at rest; 120 px higher on phones (D29). Built x0.85 toward
»                  (1887, 540)
»  FlyingCoins     (M5, D20) the coins flying from a line to the pill
»The pill's number (D18) = store.Profile.Currency + the coins this round has earned so far: they are paid at match end,
»as today (a RewardGranted folds them into the profile). A grant mid-match (a quest, B5) shows the same way.

»  Coins.new(ctx) -> Coins?         ctx { Screen, Store, Gui?, Now?, Goo?, Transitions? } (screen / store / gui / now /
»                                   goo / transitions too; Transitions defaults to Controllers.UiScreens.Transitions,
»                                   asked IsRunning(Gui))
»  :OnReward(lines, now?, event?)   KillRewards' Lines of one splat or assist ({ { Kind, Label?, Amount } }), the lines
»                                   after the first Stagger apart (event: not read since 2026-10-28)
»  :OnEvent(name, payload, now?)    (nothing needed since 2026-10-28: the coins carry no names)
»  :Step(frame, info?)              frame { Dt?, Now, Device? } (or a number = now); info { Visible?, MapOpen? }
»  :SetCoinOrigin(fn?)              (2026-10-27 polish) fn(kind?, key?) -> (Vector2? design px, key?): where a line's
»                                   coins leave (Final wires Final.XPFeed:CoinOriginDesign)
»  :Reset() / :Inspect() / :Destroy()
»Pure (specs): Coins.coinCount, flight, pillSlide, shineBand, feedRect, pillRect
]]
""")

EDITS = [
    # the header: what the module does now + the dated paragraph
    ("replace", L(2, 59), HEADER),
    # BLACK (the line's shades) and OUTLINE (its labels' outline) go
    ("replace", L(67, 71), L(67, 67) + L(69, 69) + L(71, 71)),
    # the line's numbers; Fly's comment no longer names FlyDelay
    ("replace", L(73, 95), T("""-- motion (s): the preview's numbers
Coins.Fly = 0.55 -- (M5) one coin's flight; a line's coins leave FlyGap apart (the first Clear + XPFlyAfter after the line)
Coins.FlyGap = 0.06
-- (2026-10-27 polish) a line's coins leave this long after its XP line shows (the preview's XP_CLEAR + 0.32)
Coins.XPFlyAfter = 0.32
""") + L(86, 90) + T("""-- (2026-10-28, old HUD cleanup stage 3) the coin line's numbers went with it: Stagger (0.35; the coins keep the XP
-- lines' Stagger), Join, Life, Count, CountDelay, MaxBonus, MaxHistory, FlyDelay (0.15; Clear + XPFlyAfter instead),
-- Room, Names, BonusKinds and Words (D16)

""")),
    # Coins.Art: the goo plate and its droplets go
    ("replace", L(96, 112), T("""-- The pictures a built part uses: build/import/assets.json (2026-10-21), each { name, image, centre x, centre y, width,
-- height (scale units of its parent: the Currency box), ZIndex } + Slice = { SliceCenter, the png's height }
-- for a 9-slice (SliceScale = its height / the png's: the fixed ends keep their aspect, the middle stretches), Color,
-- Transparency (the Figma look). (2026-10-28, old HUD cleanup stage 3) Plate and Drops (the coin line's) are gone.
local INK_DARK = Color3.fromRGB(8, 8, 11) -- #08080B
Coins.Art = {
    Coin = "rbxassetid://125777967907277", -- the flying coins' picture when the template's CoinFeed.Unit.Coin has none
""")),
    # the feed's box stays (the coins' spot without an origin); the plate's spot and the line's layouts go
    ("replace", L(125, 147), T("""-- The import's CoinFeed box, raised 60 px (D15; the preview's px); a built one sits x0.8 toward its bottom centre
-- (961, 842). (2026-10-28, old HUD cleanup stage 3) the plate's spot (PLATE) and the line's layouts (ROW_H, Main, Bonus,
-- History, Stroke, Shade) are gone.
local FEED = { X = 819.8, Y = 620.6, W = 288, H = 220.8 }
local FEED_ANCHOR = Vector2.new(961, 842)
Coins.FeedScale = 0.8 -- (§2b)
""")),
    # export type Layout (rowLayout's)
    ("replace", L(160, 168), ""),
    # the kit: the pill's bump, number and gold only
    ("replace", L(202, 301), L(202, 203) + L(218, 228) + L(284, 295) + T("""
-- Final.Goo (a sibling) when it loads with everything this module calls; else the copy above. (2026-10-28, old HUD
-- cleanup stage 3) the pill's bump and number only: the coin line's plate motion, droplets, pops, names and GooFx are gone
local KIT_NEEDS = { "bump", "comma" }
""")),
    # the line's measure, layout and words
    ("replace", L(340, 401), T("""-- (2026-10-28, old HUD cleanup stage 3) the coin line's text measure and layout (ADVANCE, textWidth, rowLayout) and its
-- words (reasonFor) are gone

""")),
    # TextPart / Line / Layer / Drop
    ("replace", L(453, 471), ""),
    # copyOf (the line's shade and row copies)
    ("replace", L(481, 489), ""),
    # newLabel: the pill's number only (the outline it made was the coin line's: the pill destroyed it at once)
    ("replace", L(573, 598), T("""-- the pill's number when the template has none. (2026-10-28, old HUD cleanup stage 3) no outline: the one this made was
-- for the coin line's labels, and the pill's number destroyed it at once
local function newLabel(self: any, name: string, parent: Instance, z: number, color: Color3): TextLabel
    local l = Instance.new("TextLabel")
    l.Name = name
    l.BackgroundTransparency = 1
    l.BorderSizePixel = 0
    l.AnchorPoint = Vector2.new(0.5, 0.5)
    l.ZIndex = z
    l.FontFace = FONT
    l.TextColor3 = color
    l.TextScaled = false
    l.TextSize = 14
    l.TextWrapped = false
    l.RichText = false
    l.Text = ""
    l.TextXAlignment = Enum.TextXAlignment.Center
    l.TextYAlignment = Enum.TextYAlignment.Center
    mark(self, l)
    l.Parent = parent
    return l
end
""")),
    # exact / sameType / unscaled / richPlain / strokeOf / place
    ("replace", L(600, 674), ""),
    # centreAnchor
    ("replace", L(717, 732), ""),
    # setStroke / transparencyOf
    ("replace", L(754, 775), ""),
    # newShade / bindText / bindLine / rowFrame and the line's half of bindFeed: the box only
    ("replace", L(843, 1089), T("""-- (2026-10-28, old HUD cleanup stage 3) the coin feed is only a box now (no coin line is drawn in it): the template's
-- CoinFeed, its parts as authored, else an empty box built at the §2b spot. Its centre is where the coins leave without
-- an origin, and its main coin's picture is the flying coins'. It stays hidden, and so does every part in it.
""") + L(961, 981) + T("""    -- the flying coins show the template's main coin picture
    local unit = gui(f, "Unit")
    local mainCoin = if unit ~= nil then gui(unit, "Coin") else nil
    local coinImage = Coins.Art.Coin
    if mainCoin ~= nil and (mainCoin:IsA("ImageLabel") or mainCoin:IsA("ImageButton")) then
        coinImage = (mainCoin :: any).Image
    end
    self._coinImage = coinImage
    -- hidden: the box and every part in it (the box again at every Step: stepFeed)
    for _, child in f:GetChildren() do
        if child:IsA("GuiObject") then
            setVisible(child, false)
        end
    end
    setVisible(f, false)
    self._feedBox = designRect(f, screen)
end
""")),
    # the pill's built number: no outline to destroy
    ("replace", L(1123, 1127), T("""        local made = newLabel(self, "Amount", c, spec[5], WHITE) -- the preview's pill number has no outline
""")),
    # matchLooks / takeLooks / looks (the line's authored looks)
    ("replace", L(1197, 1261), ""),
    ("replace", L(1286, 1287), ""),
    ("replace", L(1291, 1292), ""),
    ("replace", L(1295, 1296), ""),
    ("replace", L(1315, 1317), T("""        _xpStagger = 0.18, -- (2026-10-27 polish) the XP lines' timing (Screen.XPFeed's Stagger / Clear)
        _xpClear = 0.1,
""")),
    # no Style switch: the XP lines' timing only; no looks to take
    ("replace", L(1322, 1339), T("""    -- (2026-10-27 polish) the coins keep the XP lines' timing (Screen.XPFeed: Stagger apart, each showing Clear after it
    -- lands). (2026-10-28, old HUD cleanup stage 3) whatever Screen.CoinFeed's Style says: there is no coin line here
    do
        local me: any = self
        local xpFeed = (screen :: Instance):FindFirstChild("XPFeed")
        if xpFeed ~= nil then
            local stagger, clear = xpFeed:GetAttribute("Stagger"), xpFeed:GetAttribute("Clear")
            me._xpStagger = if type(stagger) == "number" then stagger else 0.18
            me._xpClear = if type(clear) == "number" then clear else 0.1
        end
    end
    self._fading = fadingNow(self)
""")),
    # localId / victimOf / eventAt / wordsFor / feedToHud / shownTotal; launch without the line's group
    ("replace", L(1353, 1450), T("""-- (M5) a line's coins fly from (x, y) to the pill, FlyGap apart; (2026-10-27 polish) they leave once their XP line has
-- shown and counted up (Clear + XPFlyAfter after it lands), the line's Kind and key asking the origin again as they go
local function launch(self: any, amount: number, x: number, y: number, at: number, kind: string?, key: any?)
    local n = Coins.coinCount(amount)
    local delay = self._xpClear + Coins.XPFlyAfter
    for i = 0, n - 1 do
        table.insert(self._flying, {
            At = at + delay + i * Coins.FlyGap,
            X = x,
            Y = y,
            Amount = if i == n - 1 then amount else 0, -- the last one carries the line's coins to the pill
            I = i,
            Landed = false,
            Kind = kind, -- the XP line they leave: asked again as they leave
            Key = key,
            Started = false,
        })
    end
end
""")),
    ("replace", L(1452, 1453), T("""-- (2026-10-27 polish) where a line's coins leave: the XP Feed line's number (the origin Final sets), else the coin feed's
-- centre; design px, and the XP line's key
""")),
    # mainCoin and the line's reward / bonus / history bookkeeping in arrive
    ("replace", L(1466, 1545), T("""-- one line lands at `at`: its coins leave the XP line's number, else the coin feed's centre. (2026-10-28, old HUD cleanup
-- stage 3) on every template; the coin line's reward, bonus and history rows it also kept are gone
local function arrive(self: any, entry: any, at: number)
    local x, y, key = xpOrigin(self, entry.Kind)
    launch(self, entry.Amount, x, y, at, entry.Kind, key)
end
""")),
    ("replace", L(1559, 1591), T("""-- (2026-10-28, old HUD cleanup stage 3) `event` named the splatted player on the coin line: no longer read
function Coins.OnReward(self: Coins, lines: { any }, now: number?, _event: any?)
    local s = self :: any
    if type(lines) ~= "table" then
        return
    end
    local at = if type(now) == "number" then now else s._now
    flush(s, at)
    local index = 0
    for _, line in lines do
        local kind = if type(line) == "table" and type(line.Kind) == "string" then line.Kind else "Splat"
        local amount = if type(line) == "table" and type(line.Amount) == "number" then line.Amount else 0
        if amount <= 0 then
            continue
        end
        index += 1
        -- (2026-10-27 polish) Stagger apart, as the XP lines
        local entry = { Kind = kind, Amount = amount, Due = at + (index - 1) * s._xpStagger }
        if index == 1 then
            arrive(s, entry, at)
        else
            table.insert(s._pending, entry)
        end
    end
end
""")),
    ("replace", L(1593, 1594), T("""-- (2026-10-27 polish, XP8) where the flying coins leave: fn(kind?, key?) -> (Vector2?, key?) in design px (Final wires
-- Final.XPFeed:CoinOriginDesign); nil = the coin feed's centre
""")),
    ("replace", L(1599, 1609), T("""function Coins.OnEvent(_self: Coins, _name: string, _payload: any, _now: number?)
    -- the coins carry no names (2026-10-28, old HUD cleanup stage 3: the coin line that named the splatted player is
    -- gone): nothing to keep
end
""")),
    # resolveNames (the line's late names)
    ("replace", L(1615, 1640), ""),
    ("replace", L(1707, 1707), T("""    -- the lines of a splat land Stagger apart (the XP lines')
""")),
    ("replace", L(1719, 1719), ""),
    ("replace", L(1721, 1723), T("""    -- (2026-10-27 polish) a coin leaves where its XP line's number is as it leaves (the line may have stepped up since it
    -- landed); a line already gone keeps the spot it had
    if self._origin ~= nil then
""")),
    # (M4) the reward's leaving
    ("replace", L(1772, 1777), ""),
    # feedK / drawText / drawRow / the line's stepFeed: the box stays hidden
    ("replace", L(1790, 2041), T("""-- (2026-10-28, old HUD cleanup stage 3) no coin line: the coin feed's box just stays hidden, as Style = "XP" had it since
-- 10-27. GameplayHUDNew shows it each frame the map is closed (its map rule) and Final steps this after that, so it is
-- hidden again here at every Step
local function stepFeed(self: any, _now: number)
    setVisible(self._feed, false)
end
""")),
    ("replace", L(2163, 2168), T("""    -- the screen's own show / hide fade owns the transparencies while it runs (positions, sizes and words go on)
    s._fading = fadingNow(s)
    suspended = s._fading
    for _, stage in {
""")),
    ("replace", L(2184, 2188), L(2186, 2187)),
    ("replace", L(2203, 2209), ""),
    ("replace", L(2232, 2237), T("""    -- (2026-10-27 polish) the XP style; (2026-10-28, old HUD cleanup stage 3) on every template, and the coin line's
    -- Main / Bonuses / History / HasReward / FeedPx / Looked are gone
    out.Style = "XP"
    out.CoinOrigin = s._origin ~= nil
    out.PillPx = table.clone(s._curPx)
""")),
    ("replace", L(2243, 2264), T("""    -- the template's pill back at its authored pose (a later bind calibrates on it)
""")),
    ("replace", L(2280, 2284), L(2280, 2280) + L(2283, 2284)),
]
