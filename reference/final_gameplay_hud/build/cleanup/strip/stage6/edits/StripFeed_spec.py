# (stage 6, 2026-10-29) Hud/StripFeed.spec: the top-right rows are gone, every strip feed is the bottom-left one.
# Out (they only tested the removed rows): the top-right geometry, K1 / K2, D12, D7 and the Barlow font switch cases.
# Retargeted: the two pure cases on the removed helpers (renamed: FredokaOne widths + the removed exports; the gradient
# windows on literal stops + kindOf), D15's event rows on the bottom-left copy, the bottom-left pure case (Rows / Life
# instead of the anchor switch), the D2 case (no FontName), the LeadInset case (no Inset in Inspect) and "without
# FeedAnchor" (renamed: it now expects the bottom-left rows at the same spot on the screen, KillFeed placed as the Trythis
# templates had it). Untouched: stage 5's two describes ("GameplayScreen hooks for the Trythis parts", "MatchHud hooks
# for the Trythis parts", lines 1041-1304) and the helpers they use. Notes: strip/stage6/NOTES.md.
PATH = "ServerStorage.Tests.Hud.StripFeed.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def at(n, text):
    """Fails loudly unless before line `n` starts with `text` (the 60,187-byte spec's line numbers)."""
    if not B[n - 1].startswith(text):
        raise SystemExit("StripFeed_spec.py: line %d is %r, expected %r" % (n, B[n - 1][:80], text))


for n, text in [
    (21, "-- the HUDNew template, the Trythis template's strip feed) went with them."),
    (53, "-- The live HUD template copied"), (54, "-- no FeedAnchor (today's top-right feed"),
    (69, "\t-- (2026-10-21) today's top-right strips"), (70, "\tfeed:SetAttribute(\"FeedAnchor\", nil)"),
    (185, "\t\tt.it(\"measures names in Barlow ExtraBold Italic"), (207, "\t\tend)"),
    (254, "\t\tt.it(\"keeps the strip's colours put along it"), (278, "\t\tend)"),
    (455, "\t\tt.it(\"D15: event rows"), (457, "\t\t\tlocal gui = stripCopy(host)"),
    (492, "\t\t\tt.expect(same(lastKey(top.Body.UIGradient.Color), Color3.fromHex(\"#1e2026\"))).toBe(true)"),
    (611, "\t\t\t-- the switch: only \"BottomLeft\""), (618, "\t\t\tprobe:Destroy()"),
    (662, "\t\t\tlocal saved = StripFeed.FontName"), (670, "\t\t\tlocal screen = built :: GameplayScreen.GameplayScreen"),
    (695, "\t\t\tlocal widths = StripFeed.leftKillLayout(StripFeed.textWidth(\"OKKO\", drawn, \"FredokaOne\")"),
    (922, "\t\t\tt.expect(view.Inset).toBe(0)"), (923, "\t\t\tt.expect(view.InsetTarget).toBe(0)"),
    (971, "\t\tt.it(\"without FeedAnchor (or with another value)"), (1001, "\t\tend)"),
    (1041, "\tt.describe(\"GameplayScreen hooks for the Trythis parts\""),
    (1129, "\tt.describe(\"MatchHud hooks for the Trythis parts\""),
]:
    at(n, text)

HEADER_NOTE = T("""-- (2026-10-29, old HUD cleanup stage 6: build/cleanup/strip/stage6/NOTES.md) the top-right rows are gone: every strip
-- feed is the bottom-left one (KillFeed's FeedAnchor is not read any more). Their cases went (the top-right geometry, K1 /
-- K2, D12, D7, the Barlow font switch); D15's event rows run on the bottom-left copy; the pure cases keep the helpers that
-- stay; "without FeedAnchor" now expects the bottom-left rows at the same spot on the screen.
""")

PURE_WIDTHS = T("""        t.it("measures names in FredokaOne, the HUD's font (an advance table, an average letter outside ASCII)", function()
            -- the advance table at 100 px (measured in Studio: "VEXA" 243)
            t.expect(StripFeed.textWidth("VEXA", 100)).toBeCloseTo(243, 1e-6)
            t.expect(StripFeed.textWidth("VEXA", 19.32)).toBeCloseTo(243 * 0.1932, 1e-6)
            t.expect(StripFeed.textWidth("", 19.32)).toBe(0)
            t.expect(StripFeed.textWidth("é", 100) > 0).toBe(true) -- outside ASCII: an average letter
            -- (2026-10-29, old HUD cleanup stage 6) the top-right rows' exports, the Barlow switch and the anchor switch went
            local left: { string } = {}
            for _, name in { "Right", "Top", "Height", "RowStep", "Gap", "Looks", "Names", "InsetAttribute", "AnchorAttribute", "FontAsset", "FontName", "fontFace", "SetFont", "rowTop", "killLayout", "eventLayout", "gunWidth", "shineKeys", "anchorOf" } do
                if (StripFeed :: any)[name] ~= nil then
                    table.insert(left, name)
                end
            end
            t.expect(table.concat(left, ", ")).toBe("")
        end)
""")

PURE_WINDOWS = T("""        t.it("samples a gradient's stops and windows them (a strip's colours stay put along it); kindOf: an event, the viewer's splat, the viewer splatted, the rest", function()
            -- (2026-10-29, old HUD cleanup stage 6) on the 10-19 dark strip's stops, kept here as numbers (that look and its
            -- shine went with the top-right rows; the bottom-left looks and shine band: the D3 case)
            local look: any = {
                Colors = { { 0, Color3.fromHex("#2a2c34") }, { 0.35, Color3.fromHex("#2a2c34") }, { 1, Color3.fromHex("#1e2026") } },
                Alphas = { { 0, 0 }, { 0.35, 0.8 }, { 1, 0.92 } },
            }
""") + L(256, 264) + L(274, 278)
at(256, "\t\t\tt.expect(StripFeed.sample(look.Alphas, 0)).toBe(0)")
at(264, "\t\t\tt.expect(keys[2]).toBeCloseTo((0.35 - 0.3) / 0.7, 1e-9)")
at(274, "\t\t\tt.expect(StripFeed.kindOf({ Event = { Kind = \"Special\" }, KillerId = 1 }, 1)).toBe(\"Event\")")

WITHOUT_ANCHOR = T("""        -- (2026-10-29, old HUD cleanup stage 6) FeedAnchor is not read any more: a strip feed without it (the Trythis templates:
        -- their KillFeed sat top right, without a TouchPosition, and their binder wrote LeadInset) or with another value is
        -- this one, its rows where the live template's are on the screen
        t.it("(2026-10-29) without FeedAnchor (or with another value) the strip feed is the bottom-left one: the clip, the », left edge 41 over the HP bar, wherever KillFeed sits", function()
            local host = Instance.new("Folder")
            for _, value in { "", "TopRight" } do
                local gui = stripCopy(host)
                if gui == nil then
                    t.fail("no GameplayHUDScreen template with a KillFeed")
                    return
                end
                local feed = feedOf(gui)
                if value ~= "" then
                    feed:SetAttribute("FeedAnchor", value)
                end
                -- KillFeed where the Trythis templates had it: 380 x 104 about (1698, 230), no touch place, LeadInset written
                feed.Position = UDim2.fromScale(1698 / 1920, 230 / 1080)
                feed:SetAttribute("TouchPosition", nil)
                feed:SetAttribute("LeadInset", 52)
                local screen = GameplayScreen.new({ Gui = gui, Store = world() })
                kill(screen, 3, 2, "InkAK", 1)
                run(screen, 1, 2)
                local view = stripView(screen)
                t.expect(view.Anchor).toBe("BottomLeft")
                t.expect(view.Font).toBe("FredokaOne")
                local row = view.Rows[1]
                t.expect(row.Drawn).toBe("OKKO \\u{00BB} VEXA")
                t.expect(row.Gun).toBeNil()
                t.expect(row.Arrow).toBe(true)
                t.expect(row.Left).toBeCloseTo(41, 1e-3)
                t.expect(row.Top).toBeCloseTo(933.216, 1e-3)
                -- on the screen: where the live template's rows are, whatever KillFeed's own place (it stays put on touch)
                t.expect(row.ScreenLeft).toBeCloseTo(41, 1e-3)
                t.expect(row.ScreenBottom).toBeCloseTo(961.4784, 1e-3)
                runOn(screen, "Touch", 2, 2.2)
                t.expect(stripView(screen).Rows[1].ScreenLeft).toBeCloseTo(41, 1e-3)
                local strip = rowNamed(gui, row.Name) :: Instance
                local clip = strip:FindFirstChild("Clip")
                t.expect(clip ~= nil and clip:FindFirstChild("Body") ~= nil).toBe(true)
                t.expect(strip:FindFirstChild("Body")).toBeNil() -- the strip's pictures are in the clip
                t.expect(strip:FindFirstChild("Arrow") ~= nil).toBe(true)
                screen:Destroy()
                gui:Destroy()
            end
            host:Destroy()
        end)
""")

EDITS = [
    # the header: a dated stage-6 sentence
    ("replace", L(21, 21), L(21, 21) + HEADER_NOTE),
    # stripCopy's notes: no FeedAnchor is the bottom-left feed too now (its body is unchanged: stage 5's cases use it)
    ("replace", L(53, 54), T("""-- The live HUD template copied, with Screen.KillFeed FeedStyle = "Strip" on the copy (the Trythis template has it) and
-- no FeedAnchor (2026-10-29: read by nothing since the top-right rows went, so this is the bottom-left feed too).
""")),
    ("replace", L(69, 70), T("""    -- (2026-10-21) no anchor, as the Trythis templates had it (2026-10-29: not read any more; leftCopy sets it)
    feed:SetAttribute("FeedAnchor", nil)
""")),
    # pure: the FredokaOne widths (Barlow, the font asset and the gun's model width went) + the removed exports
    ("replace", L(185, 207), PURE_WIDTHS),
    # pure: the gradient windows on the old dark strip's stops (kept as numbers), kindOf; the top-right looks / shine out
    ("replace", L(254, 278), PURE_WINDOWS),
    # pure: the top-right geometry (Right, Height, rowTop + LeadInset, killLayout, eventLayout)
    ("drop_case", "places rows at the Figma spots"),
    # the top-right rows on a strip copy without FeedAnchor: geometry, K1 / K2, D12, D7, the font switch
    ("drop_case", "builds its rows in code"),
    ("drop_case", "K1 / K2: wipes in from the right edge"),
    ("drop_case", "D12: the viewer's splat is a gold strip"),
    ("drop_case", "D7: the rows follow KillFeed's LeadInset"),
    ("drop_case", "(user 2026-10-19) new feeds write the names in FredokaOne"),
    # D15: the event rows on the bottom-left copy (GameplayScreen's dedupe, words, looks, shimmer, Reset)
    ("replace", L(455, 457), L(455, 456) + T("""            local gui = leftCopy(host) -- (2026-10-29) the bottom-left feed: the only one now
""")),
    ("replace", L(492, 492), T("""            t.expect(same(lastKey(top.Clip.Body.UIGradient.Color), Color3.fromHex("#08080b"))).toBe(true) -- (2026-10-29) the dark strip
""")),
    # bottom-left pure: no anchor switch any more; Rows / Life (from the removed geometry case)
    ("replace", L(611, 618), T("""            -- 5 rows (the FeedModel queue GameplayScreen makes for a strip feed), each for 8 s. (2026-10-29, old HUD cleanup
            -- stage 6) no anchor switch any more: every strip feed is this one (the "without FeedAnchor" case)
            t.expect(StripFeed.Rows).toBe(5)
            t.expect(StripFeed.Life).toBe(8)
""")),
    # D2: FredokaOne is the only font (no FontName to set aside); the names measured in it
    ("replace", L(662, 670), T("""            local screen = GameplayScreen.new({ Gui = gui, Store = world() }) -- (D2) FredokaOne (2026-10-29: the only font)
""")),
    ("replace", L(695, 695), T("""            local widths = StripFeed.leftKillLayout(StripFeed.textWidth("OKKO", drawn), StripFeed.textWidth("JADE", drawn))
""")),
    # LeadInset: Inspect has no inset any more
    ("replace", L(922, 923), T("""            t.expect(view.Inset).toBeNil() -- (2026-10-29, old HUD cleanup stage 6) no inset any more: LeadInset is not read
            t.expect(view.InsetTarget).toBeNil()
""")),
    # without FeedAnchor: the bottom-left rows, at the same spot on the screen (renamed)
    ("replace", L(971, 1001), WITHOUT_ANCHOR),
]
