# (stage 3, 2026-10-28) Hud/FinalCoins: the orange coin line's cases out, the pill / flying-coin / fade cases retargeted
# off the line, + 1 case for a template without Style = "XP". Notes: strip/stage3/NOTES_COINS.md.
PATH = "ServerStorage.Tests.Hud.FinalCoins.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

NO_STYLE_CASE = T("""        t.it("(2026-10-28) a template without Style = XP (absent / Goo) gets the XP style too: no coin line, the coins from the feed's centre or the origin, timed like the XP lines", function()
            -- the import's parts carry no Style (as the old Goo rollback): Coins does what Style = "XP" did
            local coins, screen, gui = setup(true)
            local feed = screen:FindFirstChild("CoinFeed") :: Frame
            t.expect(feed:GetAttribute("Style")).toBeNil()
            local view = coins:Inspect()
            t.expect(view.Style).toBe("XP")
            t.expect(view.Main).toBeNil()
            t.expect(view.Bonuses).toBeNil()
            t.expect(feed.Visible).toBe(false)
            coins:OnEvent("CombatantEliminated", splatOf(2), T0) -- taken, nothing kept (the coins carry no names)
            coins:OnReward({ SPLAT, HEADSHOT }, T0, splatOf(2))
            -- no origin: from the coin feed's centre (the import's box, centred on (963.8, 791)), LEAVE after the line
            local box = coins._feedBox
            t.expect(box.X + box.W / 2).toBeCloseTo(963.8, 1e-3)
            t.expect(box.Y + box.H / 2).toBeCloseTo(791, 1e-3)
            t.expect(#coins._flying).toBe(3)
            t.expect(coins._flying[1].X).toBeCloseTo(box.X + box.W / 2, 1e-6)
            t.expect(coins._flying[1].Y).toBeCloseTo(box.Y + box.H / 2, 1e-6)
            t.expect(coins._flying[1].At).toBeCloseTo(T0 + LEAVE, 1e-9)
            -- the headshot's line 0.18 s later (the XP stagger; the coin line's was 0.35)
            t.expect(coins:Inspect().Pending).toBe(1)
            run(coins, T0, T0 + 0.2)
            local headAt = nil
            for _, f in coins._flying do
                if f.Kind == "Headshot" and headAt == nil then
                    headAt = f.At
                end
            end
            t.expect(headAt).toBeCloseTo(T0 + 0.18 + LEAVE, 1e-9)
            -- with an origin they leave it (Final sets one only with an XP Feed, which binds only on Style = "XP")
            coins:SetCoinOrigin(function(): (Vector2?, any?)
                return Vector2.new(900, 800), 1
            end)
            coins:OnReward({ ASSIST }, T0 + 0.2)
            local last = coins._flying[#coins._flying]
            t.expect(last.Kind).toBe("Assist")
            t.expect(last.X).toBe(900)
            t.expect(last.Y).toBe(800)
            t.expect(last.Key).toBe(1)
            run(coins, T0 + 0.2, T0 + 2)
            t.expect(coins:Inspect().Earned).toBe(11)
            t.expect(feed.Visible).toBe(false)
            coins:Destroy()
            gui:Destroy()
            -- a Screen.XPFeed's Stagger / Clear set the timing
            local gui2, screen2 = host()
            importTree(screen2)
            local xpFeed = Instance.new("Frame")
            xpFeed.Name = "XPFeed"
            xpFeed:SetAttribute("Stagger", 0.25)
            xpFeed:SetAttribute("Clear", 0.2)
            xpFeed.Parent = screen2
            local timed = Coins.new({ Screen = screen2, Store = world(), Gui = gui2, Now = T0 }) :: any
            timed:OnReward({ SPLAT, HEADSHOT }, T0)
            t.expect(timed._flying[1].At).toBeCloseTo(T0 + 0.2 + Coins.XPFlyAfter, 1e-9)
            run(timed, T0, T0 + 0.3)
            local head = timed._flying[#timed._flying]
            t.expect(head.Kind).toBe("Headshot")
            t.expect(head.At).toBeCloseTo(T0 + 0.25 + 0.2 + Coins.XPFlyAfter + 2 * Coins.FlyGap, 1e-9)
            timed:Destroy()
            gui2:Destroy()
        end)

""")

EDITS = [
    ("replace", L(2, 13), T("""-- Hud/FinalCoins (2026-10-21, FinalGameplayHUD build, coins piece; reference/final_gameplay_hud/PLAN.md §8 M5-M7 + §9
-- B1-B5, build/CONTRACT.md, build/coins/CHANGES.md): GameplayHUDNew.Final.Coins on a fake Screen tree (no parts: all
-- built at runtime; the parts as the Figma import draws them; and copies of the real parts: the live Final template's) —
-- the pure curves; M5 / B1-B4 the flying coins, the pill's slide and its yellow count (D18-D20); B5 coins granted
-- mid-match; the payout fold (D18); M6 every line's coins; M7 the open map; D29 phones; Reset / Destroy; the screen's
-- own fades (UiScreens Transitions: no writes while one runs, healed at the next quiet Step). (2026-10-28, old HUD
-- cleanup stage 3: build/cleanup/strip/stage3/NOTES_COINS.md) the orange coin line is gone, and its cases (M1-M4, the
-- layout and words, GooFx, the names, the authored looks, the shades) with it: the coin feed is a hidden box whose parts
-- stay as drawn, and a template without Style = "XP" gets the XP style (its case). Detached, non-archivable trees: the
-- place is only read.
""")),
    ("replace", L(35, 35), L(35, 35) + T("""-- (2026-10-28, old HUD cleanup stage 3) a line's coins leave this long after it lands, on every template: Clear (0.1
-- without a Screen.XPFeed) + XPFlyAfter, the XP lines' timing
local LEAVE = 0.1 + Coins.XPFlyAfter
""")),
    ("replace", L(154, 155), T("""                    -- (2026-10-27 polish) a FinalV2 template's feed says Style = "XP" (Hud/FinalXPFeed tests that style);
                    -- (2026-10-28, old HUD cleanup stage 3) Coins ignores it now: the copy without it is the no-Style case
""")),
    # transparencyOf and screenFade: only the line's cases used them
    ("replace", L(208, 218), ""),
    ("replace", L(228, 261), ""),
    # (parts) the built feed is an empty, hidden box; no feed px
    ("replace", L(364, 383), T("""            -- (2026-10-28, old HUD cleanup stage 3) an empty box now (no coin line: no Unit, Bonus or Hist rows), hidden
            t.expect(#feed:GetChildren()).toBe(1)
            t.expect(feed:FindFirstChildOfClass("UIAspectRatioConstraint") ~= nil).toBe(true)
            t.expect(feed.Visible).toBe(false)
""")),
    ("replace", L(394, 397), T("""            -- the built pill sits where it is calibrated: its coin on its Figma spot
""")),
    ("replace", L(403, 475), T("""        t.it("binds the parts as the import draws them: the coin feed's parts left as drawn and hidden, the pill calibrated on its coin", function()
            local coins, screen, gui = setup(true)
            t.expect(coins:Inspect().Built).toEqual({ CoinFeed = "Template", Currency = "Template", FlyingCoins = "Runtime" })
            local feed = screen:FindFirstChild("CoinFeed") :: Frame
            t.expect(count(screen, "CoinFeed")).toBe(1)
            t.expect(count(feed, "Unit")).toBe(1)
            t.expect(count(screen, "Currency")).toBe(1)
            -- the pill's px of the import's box: its coin (0.1698 of it) is 45 px wide
            t.expect(coins:Inspect().PillPx.W).toBeCloseTo(265, 0.05)
            -- the pill's Shine is the panel's white Fill
            local shine = (screen :: any).Currency:FindFirstChild("Shine")
            t.expect(shine ~= nil and shine:IsA("ImageLabel")).toBe(true)
            t.expect(same((shine :: ImageLabel).ImageColor3, Color3.new(1, 1, 1))).toBe(true)
            -- (2026-10-28, old HUD cleanup stage 3) the coin line is gone: its parts stay as the import draws them (nothing
            -- built, copied or re-fitted in the feed) and hidden, the box too, through a whole reward
            local unit = (feed :: any).Unit
            local unitSize = (unit :: Frame).Size
            coins:OnReward({ SPLAT, HEADSHOT, DOMINATING, HEADSHOT, DOMINATING }, T0 + 0.1, splatOf(2))
            feed.Visible = true -- GameplayHUDNew shows the box each frame the map is closed (its map rule)
            run(coins, T0, T0 + 2)
            t.expect(feed.Visible).toBe(false)
            for _, child in feed:GetChildren() do
                if child:IsA("GuiObject") then
                    t.expect(child.Name .. " " .. tostring(child.Visible)).toBe(child.Name .. " false")
                end
            end
            for _, d in feed:GetDescendants() do
                if d:GetAttribute("HudNewRuntime") == true then
                    t.fail(d:GetFullName() .. " was made in the coin feed")
                end
            end
            t.expect(feed:FindFirstChild("Bonus4")).toBeNil()
            t.expect((unit.Reason :: Instance):FindFirstChild("Shade")).toBeNil()
            t.expect((unit.Reason.Text :: TextLabel).Text).toBe("Tagged Eva!")
            t.expect((unit.Reason.Text :: TextLabel).TextScaled).toBe(true)
            t.expect(unit.Reason.Text:GetAttribute("FitLine")).toBe(true)
            t.expect((unit :: Frame).Size).toEqual(unitSize)
            t.expect((unit.Plate.Gloss :: ImageLabel).ImageTransparency).toBeCloseTo(GLOSS_BASE, 1e-3)
            -- the coins of all five lines reach the pill
            t.expect(coins:Inspect().Earned).toBe(21)
            -- the pill's number keeps the template's scaled text (it pops with its box)
            local amount = (screen :: any).Currency.Amount :: TextLabel
            t.expect(amount.TextScaled).toBe(true)
            coins:Destroy()
            -- Destroy removes what it made (the Shine, the flying coins' holder) and leaves the feed as drawn
            t.expect((screen :: any).Currency:FindFirstChild("Shine")).toBeNil()
            t.expect(screen:FindFirstChild("FlyingCoins")).toBeNil()
            t.expect((unit :: Frame).Size).toEqual(unitSize)
            gui:Destroy()
        end)
""")),
    ("replace", L(477, 531), T("""        t.it("binds copies of the real parts (the live Final template's, without its Style): nothing built in them, the coin feed hidden, the pill counting", function()
            local gui, screen = host()
            local from, source, final = realTree(screen)
            if from == nil then
                gui:Destroy()
                return -- nothing in the place to copy yet
            end
""") + L(484, 503 - 1) + T("""            -- (2026-10-28, old HUD cleanup stage 3) this copy has no Style: the XP style all the same (no coin line)
            t.expect(view.Style).toBe("XP")
            coins:OnReward({ SPLAT, HEADSHOT, DOMINATING }, T0, splatOf(2))
            run(coins, T0, T0 + 1.6)
            view = coins:Inspect()
            t.expect(view.Earned).toBe(13)
            t.expect(view.Pill.Shown).toBe(true)
            local feed = screen:FindFirstChild("CoinFeed") :: Frame
            t.expect(feed.Visible).toBe(false)
            for _, child in feed:GetChildren() do
                if child:IsA("GuiObject") then
                    t.expect(child.Name .. " " .. tostring(child.Visible)).toBe(child.Name .. " false")
                end
            end
            -- the flying coins show the template's main coin picture
            local unit = feed:FindFirstChild("Unit")
            local mainCoin = if unit ~= nil then unit:FindFirstChild("Coin") else nil
            local sprite = (screen :: any).FlyingCoins:FindFirstChild("Coin1")
            t.expect(sprite ~= nil).toBe(true)
            if sprite ~= nil and mainCoin ~= nil and mainCoin:IsA("ImageLabel") then
                t.expect((sprite :: ImageLabel).Image).toBe((mainCoin :: ImageLabel).Image)
            end
            -- on the Final template nothing is built in the feed or the pill, at bind or after (only the flying coins'
            -- sprites, in their holder)
            if final then
                t.expect(view.Built).toEqual({ CoinFeed = "Template", Currency = "Template", FlyingCoins = "Template" })
                for _, name in { "CoinFeed", "Currency" } do
                    for _, d in (screen:FindFirstChild(name) :: Instance):GetDescendants() do
                        if d:GetAttribute("HudNewRuntime") == true then
                            t.fail(d:GetFullName() .. " was built at runtime on the Final template")
                        end
                    end
                end
            end
            coins:Destroy()
            gui:Destroy()
        end)
""")),
    ("replace", L(550, 550), T("""    t.describe("Final.Coins (flying coins and the pill: M5-M7, B1-B5, D29)", function()
""")),
    # (M5) the coins leave Clear + XPFlyAfter after their line now
    ("replace", L(707, 714), T("""            -- (2026-10-28, old HUD cleanup stage 3) they leave Clear + XPFlyAfter after their line (the XP lines' timing)
            run(coins, T0, T0 + LEAVE + 0.15)
""") + L(708, 712) + T("""            local landed = T0 + LEAVE + 2 * 0.06 + 0.55
            run(coins, T0 + LEAVE + 0.15, landed + 0.05)
""")),
    # the new case, before B5
    ("replace", L(740, 740), NO_STYLE_CASE + L(740, 740)),
    ("replace", L(749, 767), T("""            coins:OnReward({ SPLAT }, T0 + 0.1, splatOf(2))
            run(coins, T0 + 0.1, T0 + 1.4) -- (2026-10-28) its coins land LEAVE + 0.12 + 0.55 s after the line
            t.expect(coins:Inspect().Balance).toBe(100965)
            -- the match pays: RewardGranted first, then the profile that carries the round's 5 (+ the win's 200)
            store.Reward = { Xp = 300, Currency = 205, Lines = {}, LeveledUp = false }
            run(coins, T0 + 1.4, T0 + 1.5)
            t.expect(coins:Inspect().Earned).toBe(5) -- still shown until the profile has it
            store.Profile = { Level = 3, Currency = 101165 }
            run(coins, T0 + 1.5, T0 + 1.6)
            view = coins:Inspect()
            t.expect(view.Earned).toBe(0)
            t.expect(view.Balance).toBe(101165)
            -- a new round's coins start over
            coins:OnReward({ SPLAT }, T0 + 1.6, splatOf(2))
            run(coins, T0 + 1.6, T0 + 2.9)
            t.expect(coins:Inspect().Earned).toBe(5)
            store.Match.MatchId = "match-2"
            run(coins, T0 + 2.9, T0 + 3)
            t.expect(coins:Inspect().Earned).toBe(0)
""")),
    ("replace", L(772, 781), T("""        t.it("M6: every line's coins fly and count, however many lines a splat has (the coin line's 4-row limit is gone)", function()
            local coins, _, gui = setup(false)
            coins:OnReward({ SPLAT, HEADSHOT, DOMINATING, HEADSHOT, DOMINATING, HEADSHOT }, T0, splatOf(2))
            run(coins, T0, T0 + 2.6)
            local view = coins:Inspect()
            t.expect(view.Pending).toBe(0)
            t.expect(view.InFlight).toBe(0)
            t.expect(view.Earned).toBe(24)
            t.expect(view.Balance).toBe(100484)
            coins:Destroy()
            gui:Destroy()
        end)
""")),
    ("replace", L(783, 795), T("""        t.it("M7: the flying coins and the pill step aside while the big map is open (the coin feed's box stays hidden)", function()
            local coins, screen, gui = setup(false)
            coins:OnReward({ SPLAT }, T0, splatOf(2))
            run(coins, T0, T0 + 0.5, nil, { Visible = true, MapOpen = true })
            t.expect(((screen :: any).CoinFeed :: Frame).Visible).toBe(false)
            t.expect(((screen :: any).FlyingCoins :: Frame).Visible).toBe(false)
            t.expect(((screen :: any).Currency :: Frame).Visible).toBe(false)
            run(coins, T0 + 0.5, T0 + 0.6)
            t.expect(((screen :: any).CoinFeed :: Frame).Visible).toBe(false) -- (2026-10-28) no coin line: always hidden
            t.expect(((screen :: any).FlyingCoins :: Frame).Visible).toBe(true)
            t.expect(((screen :: any).Currency :: Frame).Visible).toBe(true)
            coins:Destroy()
            gui:Destroy()
        end)
""")),
    ("replace", L(797, 815), T("""        t.it("D29: on a phone the pill rises 120 px; PhoneLayout = false turns it off", function()
            local coins, screen, gui = setup(false)
            local home = ((screen :: any).Currency :: Frame).Position
            coins:OnReward({ SPLAT, HEADSHOT }, T0, splatOf(2))
            run(coins, T0, T0 + 0.8, nil, nil, "Touch")
            local view = coins:Inspect()
            t.expect(view.Phone).toBe(true)
            t.expect(view.Pill.Raised).toBe(true)
            local now = ((screen :: any).Currency :: Frame).Position
            t.expect(now.Y.Scale).toBeCloseTo(home.Y.Scale - 120 / 1080, 1e-6)
            screen:SetAttribute("PhoneLayout", false)
            run(coins, T0 + 0.8, T0 + 0.9, nil, nil, "Touch")
            view = coins:Inspect()
            t.expect(view.Phone).toBe(false)
            t.expect(view.Pill.Raised).toBe(false)
            t.expect(((screen :: any).Currency :: Frame).Position.Y.Scale).toBeCloseTo(home.Y.Scale, 1e-6)
            coins:Destroy()
            gui:Destroy()
        end)
""")),
    ("replace", L(848, 865), T("""        t.it("Reset clears the lines waiting and the coins in flight and hides the pill; Destroy removes what it built", function()
            local coins, screen, gui = setup(false)
            coins:OnReward({ SPLAT, HEADSHOT }, T0, splatOf(2))
            run(coins, T0, T0 + 0.1)
            t.expect(coins:Inspect().Pending).toBe(1)
            run(coins, T0 + 0.1, T0 + 0.6)
            t.expect(coins:Inspect().InFlight).toBe(6)
            coins:Reset()
            local view = coins:Inspect()
            t.expect(view.Pending).toBe(0)
            t.expect(view.InFlight).toBe(0)
            t.expect(view.Earned).toBe(0)
            t.expect(((screen :: any).CoinFeed :: Frame).Visible).toBe(false)
            t.expect(((screen :: any).Currency :: Frame).Visible).toBe(false)
            run(coins, T0 + 0.6, T0 + 0.8)
            t.expect(coins:Inspect().Pill.Shown).toBe(false)
            coins:Destroy()
            t.expect(screen:FindFirstChild("CoinFeed")).toBeNil()
            t.expect(screen:FindFirstChild("Currency")).toBeNil()
            t.expect(screen:FindFirstChild("FlyingCoins")).toBeNil()
            gui:Destroy()
        end)
""")),
    ("replace", L(869, 924), T("""        t.it("a running screen fade owns the transparencies: none is written, and the next quiet Step restores them", function()
            local fade = { Running = false }
            local gui, screen = host()
            importTree(screen)
            local coins = Coins.new({ Screen = screen, Store = world(), Gui = gui, Now = T0, Transitions = transitionsOf(fade) }) :: any
            t.expect(coins:Inspect().Fading).toBe(false)
            -- (2026-10-28, old HUD cleanup stage 3) the coin line it checked is gone: on the flying coins now
            coins:OnReward({ SPLAT }, T0, splatOf(2))
            run(coins, T0, T0 + LEAVE + 0.2)
            local sprites: { ImageLabel } = {}
            for _, d in (screen :: any).FlyingCoins:GetChildren() do
                if d:IsA("ImageLabel") and d.Visible then
                    table.insert(sprites, d)
                end
            end
            t.expect(#sprites).toBe(3) -- coinCount(5), all in full flight
            for _, sprite in sprites do
                t.expect(sprite.ImageTransparency).toBeCloseTo(0, 1e-3)
            end
            -- a fade starts and drives every part (here 1 is written into all of them); Coins steps on and writes none
            fade.Running = true
            local from: { UDim2 } = {}
            for i, sprite in sprites do
                sprite.ImageTransparency = 1
                from[i] = sprite.Position
            end
            run(coins, T0 + LEAVE + 0.2, T0 + LEAVE + 0.35)
            t.expect(coins:Inspect().Fading).toBe(true)
            for i, sprite in sprites do
                t.expect(sprite.ImageTransparency).toBe(1)
                t.expect(sprite.Position ~= from[i]).toBe(true) -- the coins fly on (poses go on)
            end
            -- it ends, even without writing back what it recorded: the next quiet Step restores every driven part
            fade.Running = false
            run(coins, T0 + LEAVE + 0.35, T0 + LEAVE + 0.35 + 1 / 60)
            t.expect(coins:Inspect().Fading).toBe(false)
            for _, sprite in sprites do
                t.expect(sprite.ImageTransparency).toBeCloseTo(0, 1e-3)
            end
            coins:Destroy()
            gui:Destroy()
        end)
""")),
    ("replace", L(973, 997), T("""        t.it("asks the real UiScreens.Transitions about its ScreenGui: no writes while it plays, healed after", function()
            local Transitions = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.UiScreens.Transitions) :: any
            local gui, screen = host()
            importTree(screen)
            local coins = Coins.new({ Screen = screen, Store = world(), Gui = gui, Now = T0, Transitions = Transitions }) :: any
            coins:OnReward({ SPLAT }, T0, splatOf(2))
            run(coins, T0, T0 + LEAVE + 0.2)
            t.expect(coins:Inspect().Fading).toBe(false)
            -- (2026-10-28, old HUD cleanup stage 3) on a flying coin (the coin line it checked is gone)
            local sprite = (screen :: any).FlyingCoins.Coin1 :: ImageLabel
            t.expect(sprite.Visible).toBe(true)
            t.expect(sprite.ImageTransparency).toBeCloseTo(0, 1e-3)
            -- a show fade from hidden: it records the looks and draws its first frame (everything at 1)
            Transitions.Play(gui, "Fade", "In", 0.3)
            run(coins, T0 + LEAVE + 0.2, T0 + LEAVE + 0.3)
            t.expect(coins:Inspect().Fading).toBe(true)
            t.expect(sprite.ImageTransparency).toBe(1)
            -- stopped: the recorded looks come back, and Coins steps on from them
            Transitions.Cancel(gui)
            run(coins, T0 + LEAVE + 0.3, T0 + LEAVE + 0.4)
            t.expect(coins:Inspect().Fading).toBe(false)
            t.expect(sprite.ImageTransparency).toBeCloseTo(0, 1e-3)
            coins:Destroy()
            gui:Destroy()
        end)
""")),
    # (shades) the line's words and their shades: the whole describe
    ("replace", L(1010, 1101), ""),
    # the orange line's own cases
    ("drop_case", "measures FredokaOne like the strip feed"),
    ("drop_case", "words the lines (D16)"),
    ("drop_case", "M1: the plate and its line"),
    ("drop_case", "M1: the amount counts"),
    ("drop_case", "M2: a bonus line drops in"),
    ("drop_case", "M3: a new reward shrinks"),
    ("drop_case", "M4: 3 s after its last line"),
    ("drop_case", "GooFx = false: no droplets"),
    ("drop_case", "names the splatted player from OnEvent"),
    ("drop_case", "bound during the screen's show fade"),
]
