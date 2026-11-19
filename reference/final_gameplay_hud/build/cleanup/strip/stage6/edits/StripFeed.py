# (stage 6, 2026-10-29) GameplayScreen.StripFeed: the 10-19 Trythis top-right rows out (a KillFeed whose FeedAnchor is
# not "BottomLeft"): their place (Right / Top / RowStep, rowTop, LeadInset + its spring), their parts' layout (Gap,
# killLayout / eventLayout, gunWidth, the gun / pictogram / splat placing), their looks (Looks / Names / inkLook), the
# right-edge wipe and shine (place, shineKeys), the Barlow font switch (FontName / FontAsset / fontFace / SetFont + the
# D16 load check) and the FeedAnchor choice (anchorOf / AnchorAttribute). Every strip feed is the bottom-left one now,
# write for write as the live FeedAnchor = "BottomLeft" feed was. Notes: strip/stage6/NOTES.md.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.Screens.GameplayScreen.StripFeed"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def at(n, text):
    """Fails loudly unless before line `n` starts with `text` (the line numbers below are the 85,296-byte file's)."""
    if not B[n - 1].startswith(text):
        raise SystemExit("StripFeed.py: line %d is %r, expected %r" % (n, B[n - 1][:80], text))


def D(text):
    """A doc block: "⇥" = a tab (T() can't keep a tab followed by 4+ spaces; the text itself has "»" arrows)."""
    return text.replace("⇥", "\t")


for n, text in [
    (2, "--[["), (63, "]]"), (65, "local ReplicatedStorage"), (83, "StripFeed.Style"), (148, "})"),
    (156, "-- The strips' gradients"), (178, "})"), (179, "StripFeed.NameLighten"), (183, "StripFeed.Gloss"),
    (185, "-- (2026-10-21, FinalGameplayHUD §11) FeedAnchor"), (188, "StripFeed.BottomLeftAnchor"),
    (273, "local GLOW_MARGIN"), (322, "-----"), (343, "\t\t21, 22, 35.5"), (348, "\t\t48.5, 48.5, 38"),
    (375, "end"), (381, "-- A kill row's width"), (417, ""), (418, "-- (BottomLeft) The top of the row"),
    (440, ""), (441, "local ratios"), (466, ""), (467, "-- A feed item's look"),
    (499, "-- How much of the strip shows"), (504, "-- A sliding part"), (510, "-- The splat icon"),
    (537, "-- A leaving row"), (627, "-- The shine band seen through"), (646, ""), (647, "-- (BottomLeft) The shine band"),
    (688, "type Row = {"), (736, "}"), (947, "\t\tKillerWidth = 0,"), (961, "\t}"),
    (1049, "\tleftSlices(row, 1)"), (1050, "\trow.Y = StripFeed.leftRowTop(0)"), (1051, "end"),
    (1064, "type Fields = {"), (1086, "}"), (1116, "function StripFeed.new"), (1128, "\tlocal left = "),
    (1153, "\tlocal self = setmetatable"), (1162, "\tfor index = 1, StripFeed.Pool do"), (1186, "\tend)"),
    (1187, "\treturn self"), (1190, "-- The names' font"), (1204, ""), (1214, "-- The top of the row in `slot` without"),
    (1218, ""), (1243, "-- The team-ink look of a name"), (1249, ""), (1382, "\trow.Resting = false"),
    (1384, "\trow.GradientX = -1"), (1387, "-- What a row shows"), (1482, "end"), (1483, ""),
    (1496, "-- The rows for the queue's items"), (1574, "-- A part's box in the row"), (1586, ""),
    (1808, "-- One row, one frame."), (1991, ""), (1992, "-- One frame: the inset spring"), (2051, "end"),
    (2053, "-- What the feed shows"), (2124, "end"),
]:
    at(n, text)

HEADER = D("""--[[
⇥StripFeed — (2026-10-19, user request: the "Trythis" HUD; reference/gameplay_hud_trythis/PLAN.md §6 K1-K6, D12-D16;
⇥build/feed/CHANGES.md) the kill feed as Figma strips; (2026-10-21, user request: the FinalGameplayHUD,
⇥reference/final_gameplay_hud/PLAN.md §11 F1-F5, D1-D5, D29; build/feed/CHANGES.md) the Figma Kill Feed strips (1189:471)
⇥bottom left, just above the HP bar. A child of Screens/GameplayScreen, used only where Screen.KillFeed has FeedStyle =
⇥"Strip" (StripFeed.enabled); without the attribute GameplayScreen keeps its pills and never builds this.

⇥Rows are built in code (no template row) inside Screen.KillFeed, in design px of the 1920 x 1080 frame placed by
⇥KillFeed's own design rect at bind (so they ride KillFeed when it moves), drawn at the plan's x0.92 about (41, 961) as
⇥the preview's renderFeed does: left edge x 41, the newest row's top y 933.2 (its bottom 961.5), 28.3 tall, the older
⇥rows 32.8 apart above it; 5 rows (the FeedModel queue GameplayScreen makes), each for 8 s. A row is the slanted strip
⇥(LeftArt: the import's 9-slices with their 10 px corners and 1 px black edge; the 10-19 strip picture until they
⇥exist) with "Attacker » Victim" in FredokaOne 19.3 px (D2): the » arrow, no gun picture (D5); an event row is the
⇥player and the event's words (#c8cad0, a size smaller): "OKKO TIDAL SLAM READY", "FROND TOOK YOUR FLAG"
⇥(FeedModel.eventLine; MatchHud -> GameplayScreen:OnFeedEvent; D15). Looks (D3): dark #08080b at 88 % with the names in
⇥their team inks lightened 25 % (the viewer's own name yellow, a cause such as "The sea" grey) and a cyan »; the
⇥viewer's splat a gold strip (#ffe36b -> #ffb31a) with dark names and », the viewer splatted a red one (#ff5d67 ->
⇥#d41f35) with white names and », both popping x1.08 about their left edge (FeedLook.pop). Motion F1-F3 (frame-stepped,
⇥full speed): the strip wipes in from its left edge (a clip, 0.2 s), the attacker slides in from 22 px left (+0.06 s),
⇥the » pops 0 -> 1.3 -> 1 (+0.12 s), the victim stamps 1.35 -> 1 (+0.18 s), an event's words slide in (+0.12 s) and
⇥shimmer once, one shine crosses the new row; the newest row lands at the bottom and the older rows step up on a
⇥critically damped spring; a row pushed out rises one more slot as it leaves; a row that leaves (8 s after it arrived,
⇥or pushed out) slides 40.5 px left and fades (0.3 s). On touch (D29) the rows ride Screen.KillFeed to its
⇥TouchPosition (GameplayScreen's device layouts; LeftFrame has the spot: top right, under the tag counter). K6: hidden
⇥while the big map is open. A UiScreens fade owns the transparencies while it runs (`still`): positions still move,
⇥the transparencies are written again when it ends. Reduced motion: rows appear and leave at once.
⇥(2026-10-29, old HUD cleanup stage 6: reference/final_gameplay_hud/build/cleanup/strip/stage6/NOTES.md) The 10-19
⇥top-right rows are gone (a KillFeed without FeedAnchor = "BottomLeft": only the deleted Trythis templates): their place
⇥(right edge x 1889.7, tops y 217 + 38.4 a row, KillFeed's LeadInset and its spring), the gun's sketch or pictogram and
⇥the splat in a row, their strips' looks (Looks, Names), the Barlow font switch (FontName, SetFont) and their pure
⇥helpers (rowTop, killLayout, eventLayout, gunWidth, shineKeys, fontFace, anchorOf). FeedAnchor is not read any more:
⇥every strip feed is this one, drawn at the same spot whatever the template (a KillFeed placed elsewhere, as the Trythis
⇥templates' top right, still gets its rows bottom left). Each row keeps the 10-19 row's unused parts (Gun, Pictogram,
⇥Splat, Shine: built hidden), so the runtime tree is as before.

⇥StripFeed.enabled(feedFrame?) -> boolean                 the switch (FeedStyle = "Strip")
⇥StripFeed.new({ Feed, Gui, Store, Root? }) -> StripFeed   rows built at once (Pool, hidden, zero-sized)
⇥feed:Layout(items, now, animate)                          the FeedModel queue's items, oldest first (kills + events)
⇥feed:Step(now, dt, still, mapOpen)
⇥feed:Inspect() -> { Rows (newest first, design px: a row's Left, Right, Top, Bottom, Arrow, ArrowColor, ScreenLeft /
⇥                  ScreenTop / ScreenBottom, ...), Font, Rect, MapHidden, Anchor = "BottomLeft", Scale, Frame =
⇥                  KillFeed's rect now }
⇥feed:Destroy()
⇥pure: textWidth, wipe, slide, splatPop, stamp, exit, sample, sampleColor, window, kindOf, leftRowTop, leftKillLayout,
⇥      leftEventLayout, slideLeft, bandKeys (+ textPixels, spring, designRect, leftArt)
]]
""")

CONSTANTS = T("""StripFeed.Style = "Strip" -- Screen.KillFeed's FeedStyle
StripFeed.DesignWidth = 1920
StripFeed.DesignHeight = 1080
StripFeed.Rows = 5 -- the FeedModel queue GameplayScreen makes for a strip feed
StripFeed.Life = 8
StripFeed.Pool = 7 -- rows built at bind: five shown, two still leaving
StripFeed.NameSize = 23.4 -- a name label's size when built (the rows' sizes: BottomLeft; with WordsSize, the words' ratio)
StripFeed.WordsSize = 22.1
StripFeed.TextSlack = 1.2 -- a name's box is this much wider than its text (+ 6 px; the text is sized in px, left-aligned)
StripFeed.Outline = 1.5 -- a name's outline when built (BottomLeft.Outline once its row is)
StripFeed.ShadowTransparency = 0.55
-- (2026-10-29, old HUD cleanup stage 6) the 10-19 top-right rows' place and parts went with them (InsetAttribute, Right,
-- Top, Height, RowStep, Cut, NameY, GunY, GunHeight, GunMargin, PictogramSize, SplatBox, SplatCentre, ShadowDrop, Gap and
-- Motion's KillerAt, GunAt, SplatAt, VictimAt, WordsAt, ShineWidth, ExitSlide, InsetRate: the rows' own times and lengths
-- are BottomLeft's)
StripFeed.Motion = table.freeze({
""") + L(120, 123) + L(127, 130) + L(132, 134) + L(136, 139) + L(141, 141) + L(143, 144) + T("""    StepRate = 16, -- 1/s: the step spring (critically damped, the preview's k 260 / c 32)
""") + L(147, 148)
at(145, "\tStepRate = 16, -- 1/s: the step-down spring")

LOOKS_NOTE = T("""-- (2026-10-29, old HUD cleanup stage 6) the 10-19 strips' looks (Looks, Names, NameTint, NameStrokeTransparency) went with
-- the top-right rows: the rows' looks are LeftLooks / LeftNames
""")

FONTS = T("""------------------------------------------------------------------------------------------------
-- Text widths (FredokaOne, the HUD's font: D2)
------------------------------------------------------------------------------------------------

-- (2026-10-29, old HUD cleanup stage 6) the Barlow ExtraBold Italic switch (D16: FontAsset, FontName, fontFace, SetFont
-- and Barlow's advance table) went with the top-right rows: the bottom-left feed was always FredokaOne
""") + L(331, 332) + T("""local ADVANCE: { number } = {
""") + "".join(line[1:] for line in B[342:348]) + T("""}
local AVERAGE = 51.5 -- a letter outside ASCII

-- `text`'s width in design px at `size` (pure).
function StripFeed.textWidth(text: string, size: number): number
    local total = 0
    local ok = pcall(function()
        for _, code in utf8.codes(text) do
            total += if code >= 32 and code <= 126 then ADVANCE[code - 31] else AVERAGE
        end
    end)
    if not ok then
        total = #text * AVERAGE
    end
    return total * size / 100
end
""")
for n in range(343, 349):
    if not B[n - 1].startswith("\t\t"):
        raise SystemExit("StripFeed.py: FredokaOne advance row %d is not tab-indented" % n)
at(342, "\tFredokaOne = {")

LAYOUT_NOTE = T("""-- (2026-10-29, old HUD cleanup stage 6) the top-right rows' killLayout / eventLayout / rowTop / gunWidth and the FeedAnchor
-- switch (anchorOf) went with them

""")

ROW_TYPE = T("""type Row = {
    Index: number,
    Frame: Frame,
    Pop: UIScale,
    Glow: ImageLabel,
    GlowGradient: UIGradient,
    Body: ImageLabel,
    BodyGradient: UIGradient,
    Gloss: ImageLabel,
    -- (2026-10-29, old HUD cleanup stage 6) the 10-19 row's own parts, built and kept hidden (the runtime tree as before):
    -- the white shine frame, the gun's slot, its pictogram, the splat
    Shine: Frame,
    ShineGradient: UIGradient,
    Gun: Frame,
    Pictogram: Frame,
    PictogramIcon: Frame?,
    Splat: ImageLabel,
    SplatScale: UIScale,
    Killer: NameSet,
    Victim: NameSet,
""") + L(706, 722) + L(724, 724) + T("""    -- motion
    At: number, -- when its item arrived (-inf: drawn at rest)
    Slot: number,
    Y: number, -- its top (design px)
    VY: number,
    LeaveAt: number?,
    Resting: boolean, -- written at rest (skipped until something moves)
    AlphaDirty: boolean, -- transparencies to write again (a UiScreens fade held them)
}
""")
at(706, "\t-- (2026-10-21, BottomLeft) a left row's own parts")
at(722, "\tVictimWidth: number,")
at(724, "\tModelId: string?,")

ROW_FIELDS = T("""        KillerWidth = 0,
        VictimWidth = 0,
        ModelId = nil,
        At = -math.huge,
        Slot = 0,
        Y = StripFeed.leftRowTop(0),
        VY = 0,
        LeaveAt = nil,
        Resting = false,
        AlphaDirty = true,
    }
""")

FIELDS = T("""type Fields = {
    _feed: GuiObject,
    _gui: ScreenGui,
    _store: any,
    _rect: { X: number, Y: number, W: number, H: number }, -- KillFeed's design rect (at bind)
    _rows: { Row },
    _font: string,
    _slice: number, -- the screen scale the 9-slices were last set for (leftSlices)
    _scale: number, -- screen px per design px (KillFeed's AbsoluteSize; UiScale's factor while it has none)
    _mapOpen: boolean,
    _destroyed: boolean,
    _hidden: { GuiObject }, -- the template rows (Kill1 / Kill2) kept hidden
    -- (2026-10-21) the screen's root and design size (Inspect's Frame: where KillFeed is now, e.g. at its touch place)
    _root: Instance,
    _design: Vector2,
}
""")

NEW_BODY = T("""    -- (2026-10-29, old HUD cleanup stage 6) every strip feed is the bottom-left one: KillFeed's FeedAnchor is not read any
    -- more (the top-right rows went). (D2) Its names are FredokaOne, the HUD's font
    local font = "FredokaOne"
    local face = Font.fromName(font)
    local fields: Fields = {
        _feed = feedFrame,
        _gui = gui,
        _store = options.Store,
        _rect = rect,
        _rows = {},
        _font = font,
        _slice = 1, -- (leftSlices: each picture at its own px, written at 1080 p when built)
        _scale = UiScale.FactorOf(gui),
        _mapOpen = false,
        _destroyed = false,
        _hidden = {},
        _root = root,
        _design = Vector2.new(width, height),
    }
""") + L(1153, 1161) + T("""    for index = 1, StripFeed.Pool do
        local row = buildRow(index, feedFrame, face)
        buildLeftParts(row, face)
        table.insert(self._rows, row)
    end
""")
at(1132, "\tlocal fields: Fields = {")
at(1152, "\t}")
at(1161, "\tend")

STEP = T("""-- One frame: the rows, the 9-slice scale; hidden while the big map is open.
function StripFeed.Step(self: StripFeed, now: number, dt: number, still: boolean, mapOpen: boolean)
    if self._destroyed then
        return
    end
    local reduced = UiFx.IsReducedMotion()
    local step = math.max(if dt == dt then dt else 0, 0)
    -- (2026-10-29, old HUD cleanup stage 6) no LeadInset spring any more (the top-right rows' D7)
    -- the screen's scale (screen px per design px): the 9-slice corners (each picture at its own px), the names' px
    local absolute = self._feed.AbsoluteSize.Y
    local scale = if absolute > 0 then absolute / self._rect.H else UiScale.FactorOf(self._gui)
    if scale > 0 and math.abs(scale - self._scale) > 1e-4 then
        self._scale = scale
        for _, row in self._rows do
            sizeText(row.Killer, scale)
            sizeText(row.Victim, scale)
            if row.Frame.Visible then
                layoutLeft(self, row) -- the names measured at the size they are drawn at
            end
        end
    end
    local slice = self._scale
    if math.abs(slice - self._slice) > 1e-4 then
        self._slice = slice
        for _, row in self._rows do
            leftSlices(row, self._scale) -- each picture at its own px
        end
    end
""") + L(2044, 2047) + T("""            stepLeftRow(self, row, now, step, still, reduced)
""") + L(2049, 2051)
at(2044, "\t-- (K6) the open map hides the whole KillFeed")
at(2047, "\t\tif row.Frame.Visible then")
at(2048, "\t\t\tstepRow(self, row, now, step, still, reduced, insetMoving)")
at(2049, "\t\tend")

INSPECT = T("""-- What the feed shows, newest first: per row its kind, look, words and box in design px, and where it is on the screen.
function StripFeed.Inspect(self: StripFeed): { [string]: any }
    local rows: { { [string]: any } } = {}
    -- where KillFeed is now (it moves to its TouchPosition on touch): the rows' place on the screen
    local frame = StripFeed.designRect(self._feed, self._root, self._design.X, self._design.Y)
""") + L(2058, 2078) + T("""                TargetTop = StripFeed.leftRowTop(row.Slot),
""") + L(2082, 2090) + T("""            local mark = row.ArrowMark
            entry.Left = centreX - pop * width / 2
            entry.Bottom = entry.Top + size.Y.Scale * rect.H
            entry.Arrow = row.Arrow ~= nil and (row.Arrow :: Frame).Visible
            entry.ArrowColor = if mark ~= nil and mark:IsA("ImageLabel")
                then (mark :: ImageLabel).ImageColor3
                elseif mark ~= nil and mark:IsA("TextLabel") then (mark :: TextLabel).TextColor3
                else nil
            entry.ScreenLeft = frame.X + (entry.Left - rect.X) * frame.W / rect.W
            entry.ScreenTop = frame.Y + (entry.Top - rect.Y) * frame.H / rect.H
            entry.ScreenBottom = frame.Y + (entry.Bottom - rect.Y) * frame.H / rect.H
""") + L(2104, 2114) + T("""        Font = self._font,
        Rect = self._rect,
        MapHidden = self._mapOpen,
        Anchor = StripFeed.BottomLeftAnchor,
        Frame = frame,
        Scale = self._scale,
    }
end
""")
at(2058, "\tfor _, row in self._rows do")
at(2078, "\t\t\t\tTop = centreY")
at(2079, "\t\t\t\tTargetTop = if self._left")
at(2082, "\t\t\t\tPop = pop,")
at(2090, "\t\t\t}")
at(2091, "\t\t\tif frame ~= nil then")
at(2103, "\t\t\tend")
at(2104, "\t\t\ttable.insert(rows, entry)")
at(2114, "\t\tRows = rows,")
at(2115, "\t\tInset = self._inset,")

EDITS = [
    # the header: what the feed is now (the bottom-left rows) + the dated stage-6 paragraph
    ("replace", L(2, 63), HEADER),
    # ReplicatedStorage: only gunWidth read it (ReplicatedStorage.WeaponModels)
    ("replace", L(64, 67), L(64, 64) + L(67, 67)),
    # the design numbers: the top-right place, parts and times out
    ("replace", L(83, 148), CONSTANTS),
    # Looks / Names (the 10-19 strips and their names) + NameTint / NameStrokeTransparency (inkLook)
    ("replace", L(156, 183), LOOKS_NOTE + L(179, 179) + L(182, 183)),
    # the FeedAnchor switch: AnchorAttribute goes; BottomLeftAnchor stays as Inspect's Anchor
    ("replace", L(185, 188), T("""-- (2026-10-21, FinalGameplayHUD §11) the Figma Kill Feed strips bottom left, in design px
-- (each Figma length x Scale about the anchor (41, 961), the preview's scaleCss("feed"))
StripFeed.BottomLeftAnchor = "BottomLeft" -- Inspect's Anchor (2026-10-29: KillFeed's FeedAnchor is not read any more)
""")),
    # GLOW_MARGIN: the top-right glow's margin
    ("replace", L(272, 274), L(272, 272) + L(274, 274)),
    # the fonts: FredokaOne only
    ("replace", L(322, 375), FONTS),
    # killLayout / eventLayout / rowTop / anchorOf
    ("replace", L(381, 417), LAYOUT_NOTE),
    # gunWidth (+ its ratios cache)
    ("replace", L(440, 466), "\n"),
    # the curves' notes: the bottom-left rows use them
    ("replace", L(499, 499), "-- How much of the strip shows (0 .. 1): the clip's share of it, from its left edge.\n"),
    ("replace", L(504, 504), "-- A sliding part: its opacity and how far right of its place it still is (design px; slideLeft mirrors it).\n"),
    ("replace", L(510, 510), "-- The » pop (the 10-19 splat icon's): its scale (0 -> 1.3 -> 1), its turn (-40 deg -> 0; unused) and whether it shows.\n"),
    ("replace", L(537, 537), "-- A leaving row: 0 .. 1 (it slides BottomLeft.ExitSlide px left and fades by this much).\n"),
    # shineKeys (the top-right shine's band over the visible part)
    ("replace", L(627, 646), ""),
    # the Row record: the top-right state goes (GunWidth, IconColor, IconTransparency, GradientX)
    ("replace", L(688, 736), ROW_TYPE),
    ("replace", L(947, 961), ROW_FIELDS),
    # buildLeftParts: the row's first Y moves into buildRow (the same value)
    ("replace", L(1049, 1051), L(1049, 1049) + L(1051, 1051)),
    # the feed's fields: no inset, no anchor flag, no picture scale (each picture's own px), no font face
    ("replace", L(1064, 1086), FIELDS),
    # new(): no anchor read, FredokaOne, every row with its left parts; no LeadInset seed, no Barlow load check
    ("replace", L(1128, 1186), NEW_BODY),
    # SetFont (the Barlow fallback)
    ("replace", L(1190, 1204), ""),
    # rowTopOf (today's or the bottom-left top)
    ("replace", L(1214, 1218), ""),
    # inkLook (the top-right names' tinted outline)
    ("replace", L(1243, 1249), ""),
    # setText: the shadow drop is always given (BottomLeft.ShadowDrop)
    ("replace", "width: number, drop: number?)", "width: number, drop: number)"),
    ("replace", "0.5 + (drop or StripFeed.ShadowDrop) / size)", "0.5 + drop / size)"),
    # layoutLeft: measured in FredokaOne; no gun width
    ("replace", "\t\treturn StripFeed.textWidth(set.Text.Text, px / scale, self._font)\n",
     "\t\treturn StripFeed.textWidth(set.Text.Text, px / scale)\n"),
    ("replace", "\trow.KillerWidth, row.VictimWidth, row.GunWidth = first, second, 0\n",
     "\trow.KillerWidth, row.VictimWidth = first, second\n"),
    # drawLeftRow's GradientX (only the right path read it) + drawRow (the top-right rows)
    ("replace", L(1382, 1483), L(1382, 1383) + L(1385, 1386)),
    # Layout: the bottom-left rows only
    ("replace", L(1496, 1497),
     "-- The rows for the queue's items (oldest first): the newest at the bottom; new items take a free row (a hidden one\n"
     "-- first, so a row still leaving keeps leaving); rows whose item went (8 s, or pushed out) leave.\n"),
    ("replace", "\t\t\tdrawRow(self, fresh, item)\n", "\t\t\tdrawLeftRow(self, fresh, item)\n"),
    ("replace", "fresh.Y, fresh.VY = rowTopOf(self, slot), 0", "fresh.Y, fresh.VY = StripFeed.leftRowTop(slot), 0"),
    ("replace", "(row :: Row).Y, (row :: Row).VY = rowTopOf(self, slot), 0", "(row :: Row).Y, (row :: Row).VY = StripFeed.leftRowTop(slot), 0"),
    ("replace", "if self._left and added > 0 and not used[row] and row.LeaveAt ~= nil then",
     "if added > 0 and not used[row] and row.LeaveAt ~= nil then"),
    # place (a part's box in a top-right row)
    ("replace", L(1574, 1586), ""),
    # stepRow (a top-right row, one frame)
    ("replace", L(1808, 1991), ""),
    # Step: no LeadInset spring; the left slices and rows only
    ("replace", L(1992, 2051), STEP),
    # Inspect: the bottom-left fields always; no Inset / InsetTarget
    ("replace", L(2053, 2124), INSPECT),
]
