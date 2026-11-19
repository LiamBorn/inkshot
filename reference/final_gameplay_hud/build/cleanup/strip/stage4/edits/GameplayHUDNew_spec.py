# (stage 4, 2026-10-28) Hud/GameplayHUDNew.spec: GameplayHUDNew lost the old designs' drawing. The two gun-row cases
# keep only their card-row checks (the plate branches never ran on the live template and the plates are gone); the pure
# helpers case loses slotLayout / cropSequence / rosterSlots / leadSpot / coinText / flagLine (renamed); + 2 cases: the
# map rule without the coin feed (finding 4) and a template without Design binding safely. Notes: strip/stage4/NOTES.md.
PATH = "ServerStorage.Tests.Hud.GameplayHUDNew.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

NEW_CASES = T("""
        -- (2026-10-28, old HUD cleanup stage 4) the map rule: GameplayHUDNew used to show the coin feed every frame the map
        -- was closed, and Final.Coins hid it again in the same Step (two writes a frame, finding 4); now nothing shows it
        t.it("(2026-10-28) the open map hides the HP bar, gun row, abilities, version and kill feed; the coin feed stays hidden, never written", function()
            local r = rig()
            if r == nil or r.Hud == nil then
                t.fail("no template / binder")
                return
            end
            local root = r.Root :: any
            local feed = root:FindFirstChild("CoinFeed") :: GuiObject?
            if feed == nil then
                t.fail("no Screen.CoinFeed on the template")
                done(r)
                return
            end
            local writes = 0
            local watch = feed:GetPropertyChangedSignal("Visible"):Connect(function()
                writes += 1
            end)
            local function shown(): string
                local out = {}
                for _, name in { "Player", "GunSlots", "Abilities", "Version", "KillFeed" } do
                    table.insert(out, name .. " " .. tostring(root[name].Visible))
                end
                return table.concat(out, ", ")
            end
            step(r, 30)
            t.expect(feed.Visible).toBe(false)
            t.expect(shown()).toBe("Player true, GunSlots true, Abilities true, Version true, KillFeed true")
            step(r, 30, nil, true)
            t.expect(feed.Visible).toBe(false)
            t.expect(shown()).toBe("Player false, GunSlots false, Abilities false, Version false, KillFeed false")
            step(r, 30)
            t.expect(feed.Visible).toBe(false)
            t.expect(shown()).toBe("Player true, GunSlots true, Abilities true, Version true, KillFeed true")
            watch:Disconnect()
            t.expect(writes).toBe(0)
            done(r)
        end)

        -- (2026-10-28, old HUD cleanup stage 4) an old template (they are .rbxm backups now) still binds without an error and
        -- shows nothing half-drawn: a copy of the live template made to look like the 10-16 HUDNew one (no Design; its top:
        -- Top.Score / Ally / Enemy, the AllyPoints / EnemyPoints splats, Leading; its key rows; the coin lines; a gun row
        -- without SlotStyle, as the plates had), stepped beside GameplayScreen as MatchHud does (its map rule shows Top and
        -- the KeyBar again). The copy's Final parts and Trythis hints stay as drawn: no binder takes them without a Design
        t.it("(2026-10-28) a template without Design (the 10-16 HUDNew) binds safely: what nothing draws any more stays hidden; the HP bar, abilities and version work", function()
            local source = template()
            if source == nil then
                t.fail("no template")
                return
            end
            local host = Instance.new("Folder")
            local gui = ScreenCloner.CloneScreen(source, host) :: ScreenGui
            gui:SetAttribute("Design", nil)
            local root = gui:FindFirstChild("Screen") :: Instance
            -- the HUDNew parts (a Frame per missing name; the template's own KeyBar.BoardBtn and CoinFeed are reused)
            local old = { "Top.Score", "Top.Ally", "Top.Enemy", "AllyPoints", "EnemyPoints", "Leading", "CoinFeed.Line1", "CoinFeed.Line2" }
            for _, row in { "BoardBtn", "MeleeBtn", "EmoteBtn", "MenuBtn" } do
                table.insert(old, "KeyBar." .. row)
            end
            for _, path in old do
                local parent: Instance = root
                for _, name in string.split(path, ".") do
                    local found = parent:FindFirstChild(name)
                    if found == nil then
                        local made = Instance.new("Frame")
                        made.Name = name
                        made.BackgroundTransparency = 1
                        made.Parent = parent
                        found = made
                    end
                    parent = found :: Instance
                end
                (parent :: GuiObject).Visible = true
            end
            local slots = root:FindFirstChild("GunSlots") :: GuiObject
            slots:SetAttribute("SlotStyle", nil)
            local store = world()
            local warnings: { string } = {}
            local listen = LogService.MessageOut:Connect(function(message: string, kind: Enum.MessageType)
                if (kind == Enum.MessageType.MessageWarning or kind == Enum.MessageType.MessageError) and string.find(message, "[GameplayHUDNew", 1, true) ~= nil then
                    table.insert(warnings, message)
                end
            end)
            local screen = GameplayScreen.new({ Gui = gui, Store = store })
            local hud = HudNew.new({ Gui = gui, Store = store, Actions = {} })
            t.expect(hud ~= nil).toBe(true)
            if hud == nil then
                listen:Disconnect()
                screen:Destroy()
                host:Destroy()
                return
            end
            local now, s0 = 0, Workspace:GetServerTimeNow()
            local function run(n: number, mapOpen: boolean)
                screen:SetMapOpen(mapOpen)
                for _ = 1, n do
                    now += 1 / 60
                    local frame = { Dt = 1 / 60, Now = now, ServerNow = s0 + now, Device = "KeyboardMouse", Camera = Workspace.CurrentCamera }
                    screen:Step(frame)
                    hud:Step(frame, { Visible = true, MapOpen = mapOpen, BoardOpen = false })
                end
            end
            -- the old parts on screen (itself and every holder up to Screen shown)
            local function showing(): { string }
                local out = {}
                for _, list in { old, { "CoinFeed", "GunSlots", "ModeLabel" } } do
                    for _, path in list do
                        local node: Instance? = Ui.find(root, path)
                        while node ~= nil and node ~= root and not (node:IsA("GuiObject") and not (node :: GuiObject).Visible) do
                            node = node.Parent
                        end
                        if node == root then
                            table.insert(out, path)
                        end
                    end
                end
                return out
            end
            run(30, false)
            local i = hud:Inspect()
            t.expect(i.Design).toBe("GameplayHUDNew")
            t.expect(i.Trythis == nil and i.Final == nil).toBe(true)
            t.expect(i.SlotStyle).toBeNil()
            t.expect(i.SlotCount).toBe(0)
            t.expect(table.concat(showing(), ", ")).toBe("")
            -- the coins reach no one: nothing is made in the coin feed
            local before = #(root:FindFirstChild("CoinFeed") :: Instance):GetDescendants()
            hud:OnReward({ { Kind = "Splat", Amount = 5 }, { Kind = "Headshot", Amount = 3 } }, now)
            run(10, false)
            t.expect(#(root:FindFirstChild("CoinFeed") :: Instance):GetDescendants()).toBe(before)
            -- the big map and back (GameplayScreen shows Top and the KeyBar again, nothing in them)
            run(20, true)
            t.expect((root :: any).Player.Visible).toBe(false)
            run(20, false)
            t.expect((root :: any).Player.Visible).toBe(true)
            t.expect((root :: any).Top.Visible).toBe(true)
            t.expect(table.concat(showing(), ", ")).toBe("")
            -- the live parts: the HP bar (the pills), the abilities, the version line
            i = hud:Inspect()
            t.expect(i.Hp.Native).toBe(true)
            t.expect(i.Hp.Width).toBeCloseTo(128 / 200 * (Ui.find(root, "Player.Track") :: GuiObject).Size.X.Scale, 1e-4)
            t.expect(i.Abilities.X.Tier).toBe("Rare")
            t.expect(i.Abilities.Z.Soon).toBe(true)
            t.expect(type(i.Version) == "string" and string.sub(i.Version, 1, 1) == "v").toBe(true)
            hud:Destroy()
            screen:Destroy()
            task.wait()
            task.wait()
            listen:Disconnect()
            t.expect(table.concat(warnings, " | ")).toBe("")
            local left = 0
            for _, d in gui:GetDescendants() do
                if d:GetAttribute("HudNewRuntime") then
                    left += 1
                end
            end
            t.expect(left).toBe(0)
            host:Destroy()
        end)
""")

PURE = T("""        t.it("pure helpers: tiers, liquid level, a name's glow box", function()
            t.expect(HudNew.tierOf("InkAK")).toBe("Common")
            t.expect(HudNew.tierOf("InkBurstRifle")).toBe("Uncommon")
            t.expect(HudNew.tierOf("InkShotgun")).toBe("Rare")
            t.expect(HudNew.tierOf("InkSniper")).toBe("Epic")
            t.expect(HudNew.tierOf("InkRPG")).toBe("Legendary")
            t.expect(HudNew.tierOf("InkTempest")).toBe("Epic")
            t.expect(HudNew.tierOf(nil)).toBe("Common")
            t.expect(HudNew.liquidLevel(5, 10)).toBeCloseTo(0.5, 0.001)
            t.expect(HudNew.liquidLevel(-1, 10)).toBe(0)
            t.expect(HudNew.liquidLevel(nil, 10)).toBe(0)
            -- (2026-10-16) a name's glow: the text's width + 16 design px a side, centred on the words
            local gx, gw = HudNew.glowBox(100, 50, 0, 200, 1)
            t.expect(gx).toBeCloseTo(0.625, 1e-6)
            t.expect(gw).toBeCloseTo(0.41, 1e-6)
            local hx, hw = HudNew.glowBox(1021, 88, 753, 350, 0.5)
            t.expect(hx).toBeCloseTo((1065 - 753) / 350, 1e-6)
            t.expect(hw).toBeCloseTo((88 + 16) / 350, 1e-6)
            -- (2026-10-28, old HUD cleanup stage 4) slotLayout, cropSequence, rosterSlots, leadSpot, coinText and flagLine
            -- went with the plates, the picture HP bar, the HUDNew roster / Leading!, its coin lines and its call-outs
            for _, gone in { "slotLayout", "cropSequence", "rosterSlots", "leadSpot", "coinText", "flagLine" } do
                t.expect((HudNew :: any)[gone]).toBeNil()
            end
        end)
""")

EDITS = [
    # the header: what this spec covers now
    ("replace", L(20, 20), L(20, 20) + T("""-- (2026-10-28, old HUD cleanup stage 4: build/cleanup/strip/stage4/NOTES.md) GameplayHUDNew lost the old designs'
-- drawing (the HUDNew top, key rows and coin lines, the gun plates, the picture HP bar's crop, flagLine): the gun-row
-- cases check the card row only, the pure helpers lost theirs; + the map rule without the coin feed, and a template
-- without Design (the 10-16 HUDNew) binding safely.
""")),
    # LogService (the no-Design case's warnings) and GameplayScreen (stepped beside it, as MatchHud does)
    ("replace", L(22, 22), T("""local LogService = game:GetService("LogService")
""") + L(22, 22)),
    ("replace", L(45, 45), L(45, 45) + T("""local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen) -- (2026-10-28) the no-Design case's map rule
""")),
    # step(): the big map open on request
    ("replace", L(143, 146), T("""local function step(r: Rig, n: number, device: string?, mapOpen: boolean?)
    for _ = 1, n do
        r.T += 1 / 60
        r.Hud:Step({ Dt = 1 / 60, Now = r.T, ServerNow = r.S0 + r.T, Device = device or "KeyboardMouse", Camera = Workspace.CurrentCamera }, { Visible = true, MapOpen = mapOpen == true, BoardOpen = false })
""")),
    # the held gun: the card row only (the plates' 110 / 100 and their number row went)
    ("replace", L(162, 165), T("""            -- (2026-10-19, WeaponSlots) a card row (GunSlots.SlotStyle = "Cards"): the held card is Cards.HeldSize (144) and
            -- the row's right edge is 545 of GunSlots' 553 design px; key badges instead of the number row. (2026-10-28, old
            -- HUD cleanup stage 4) the only gun row GameplayHUDNew draws now: the plates (110 / 100) went
            t.expect((r.Root :: any).GunSlots:GetAttribute("SlotStyle")).toBe("Cards")
            local held, idle = CARD_HELD, CARD_IDLE
""")),
    ("replace", L(183, 193), T("""            -- the cards' right edge 545 / 553 design px of GunSlots, bottom on its bottom; each badge above its faces
            t.expect((s3.Position.X.Scale + s3.Size.X.Scale / 2) * 553).toBeCloseTo(545, 0.5)
            t.expect(s3.Position.Y.Scale + s3.Size.Y.Scale / 2).toBeCloseTo(1, 0.005)
            t.expect(s3.Badge.ZIndex > s3.Square.ZIndex and s3.Badge.ZIndex > s3.Held.ZIndex).toBe(true)
""")),
    # at 2 fps: the held card
    ("replace", L(236, 236), T("""            t.expect(i.Slots.Sizes[2]).toBeCloseTo(CARD_HELD, 0.5) -- (2026-10-19) a card: Cards.HeldSize (2026-10-28: no plates)
""")),
    # the pure helpers that are left (renamed: its title named the removed ones)
    ("replace", L(404, 477), PURE),
    # + the map rule and the no-Design template, after "leaves nothing behind"
    ("replace", L(366, 367), L(366, 367) + NEW_CASES),
]
