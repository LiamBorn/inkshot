# (stage 3, 2026-10-28) Hud/FinalXPFeed: Final.Coins lost its orange line, so its Goo-style case (the line on a feed
# without Style = "XP") is retargeted to the decision (the XP style on every template), and the XP case no longer reads
# Inspect().Bonuses (gone) or a Unit Coins used to build in the CONTRACT tree. The lead's 3 XP10 cases (streakPose, the
# streak binding case, XP2's KillStreak = false) are not touched. Notes: strip/stage3/NOTES_COINS.md.
PATH = "ServerStorage.Tests.Hud.FinalXPFeed.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    ("replace", L(16, 17),
     "\t    timed like the lines, the pill as before), and since 2026-10-28 (old HUD cleanup stage 3: the orange line is\n"
     "\t    gone) the same without Style = \"XP\"; Final's wiring on the template with no warning and nothing left behind\n"),
    ("replace", L(1054, 1056), T("""            t.expect(view.Bonuses).toBeNil() -- (2026-10-28, old HUD cleanup stage 3) no coin line: no rows in Inspect either
            t.expect(feed.Visible).toBe(false)
            -- the template's orange parts stay hidden where it has them (2026-10-28: Coins builds none; the CONTRACT tree
            -- has none)
            local unit = feed:FindFirstChild("Unit")
            t.expect(unit == nil or not (unit :: GuiObject).Visible).toBe(true)
""")),
    ("replace", L(1090, 1111), T(r"""        itXP("(2026-10-28) Final.Coins without Style = \"XP\" (absent or \"Goo\", the old rollback) is the XP style too: no orange line, the coins from the origin, timed like the lines", function()
            for _, style in { "none", "Goo" } do
                local b = bench(true)
                local feed = b.Screen:FindFirstChild("CoinFeed") :: Frame
                feed:SetAttribute("Style", if style == "none" then nil else style)
                local coins = Coins.new({ Screen = b.Screen, Store = world(), Gui = b.Gui, Now = T0, Transitions = IDLE }) :: any
                coins:SetCoinOrigin(function(): (Vector2?, any?)
                    return Vector2.new(1, 1), 1
                end)
                coins:OnReward({ SPLAT, HEADSHOT }, T0, nil)
                t.expect(coins._flying[1].At).toBeCloseTo(T0 + CLEAR + Coins.XPFlyAfter, 1e-9)
                t.expect(coins._flying[1].X).toBe(1) -- the origin (the orange line's main coin before 2026-10-28)
                run(coins, T0, T0 + 1.4)
                local view = coins:Inspect()
                t.expect(view.Style).toBe("XP")
                t.expect(view.Main).toBeNil()
                t.expect(view.Earned).toBe(8)
                t.expect(feed.Visible).toBe(false)
                coins:Destroy()
                b.Gui:Destroy()
            end
""")),
    ("replace", L(1112, 1112), T("""            -- and an XP Feed never binds on it (so such a template shows no coin line at all since 2026-10-28)
""")),
]
