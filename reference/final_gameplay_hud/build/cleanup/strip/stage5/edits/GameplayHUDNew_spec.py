# (stage 5, 2026-10-29) Tests.Hud.GameplayHUDNew.spec: the Trythis pure case keeps the round map's and the key hints'
# helpers (strokeText, sweep, pop, bump) and checks the top bar's are gone; + a Design = "Trythis" template binding
# safely (stage 4's no-Design case, for the Trythis rollback templates). 10 -> 11 cases. Notes: strip/stage5/NOTES.md.
PATH = "ServerStorage.Tests.Hud.GameplayHUDNew.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

HEADER_NOTE = T("""-- (2026-10-29, old HUD cleanup stage 5: build/cleanup/strip/stage5/NOTES.md) Trythis lost its top bar (the clock, the
-- score pills and meter, the player cards, Leading!): its pure case keeps the round map's and the key hints' helpers;
-- + a Design = "Trythis" template binding safely (the map and the hints as on Final, the top bar and badges hidden).
""")

TRYTHIS_CASE = T(r"""        -- (2026-10-29, old HUD cleanup stage 5) a Design = "Trythis" template (TrythisCards / TrythisPlates are
        -- .rbxm backups now) still binds without an error and shows nothing half-drawn: a copy of the live template made
        -- to look like one (Design = "Trythis"; its top bar's Top.TimerPill / AllyScore / EnemyScore / Meter / Tick /
        -- Ally / Enemy and the Leading / LeadingR badges, as visible Frames), stepped beside GameplayScreen as MatchHud
        -- does (its map rule shows Top again). Trythis binds the round map and the 4 key hints as on Final. The copy's
        -- Final parts stay as drawn: no Final binder without Design = "Final"
        t.it("(2026-10-29) a Design = \"Trythis\" template binds safely: the round map and the 4 key hints as on Final; its top bar and Leading! badges stay hidden", function()
            local source = template()
            if source == nil then
                t.fail("no template")
                return
            end
            local host = Instance.new("Folder")
            local gui = ScreenCloner.CloneScreen(source, host) :: ScreenGui
            gui:SetAttribute("Design", "Trythis")
            local root = gui:FindFirstChild("Screen") :: Instance
            -- the Trythis top bar's parts and its badges (a Frame per missing name)
            local old = { "Top.TimerPill", "Top.AllyScore", "Top.EnemyScore", "Top.Meter", "Top.Tick", "Top.Ally", "Top.Enemy", "Leading", "LeadingR" }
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
            local store = world()
            local calls: { string } = {}
            local actions: { [string]: any } = {}
            for _, name in { "Settings", "Board", "Grenade", "Lobby" } do
                actions[name] = function()
                    table.insert(calls, name)
                end
            end
            local warnings: { string } = {}
            local listen = LogService.MessageOut:Connect(function(message: string, kind: Enum.MessageType)
                if (kind == Enum.MessageType.MessageWarning or kind == Enum.MessageType.MessageError) and string.find(message, "[GameplayHUDNew", 1, true) ~= nil then
                    table.insert(warnings, message)
                end
            end)
            local screen = GameplayScreen.new({ Gui = gui, Store = store })
            local hud = HudNew.new({ Gui = gui, Store = store, Actions = actions })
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
            -- the parts on screen (itself and every holder up to Screen shown)
            local function showing(list: { string }): string
                local out = {}
                for _, path in list do
                    local node: Instance? = Ui.find(root, path)
                    while node ~= nil and node ~= root and not (node:IsA("GuiObject") and not (node :: GuiObject).Visible) do
                        node = node.Parent
                    end
                    if node == root then
                        table.insert(out, path)
                    end
                end
                return table.concat(out, ", ")
            end
            local hints = { "KeyBar.SettingsBtn", "KeyBar.BoardBtn", "KeyBar.GrenadeBtn", "KeyBar.LobbyBtn" }
            run(60, false)
            local i = hud:Inspect()
            t.expect(i.Design).toBe("Trythis")
            t.expect(i.Final).toBeNil()
            local tr = i.Trythis
            t.expect(tr ~= nil).toBe(true)
            if tr ~= nil then
                t.expect(tr.HintCount).toBe(4)
                t.expect(tr.MapRound).toBe(true)
                t.expect(tr.CardCount).toBe(0)
                t.expect(tr.BadgeCount).toBe(0)
                t.expect(tr.Time).toBeNil() -- no clock
            end
            t.expect(showing(old)).toBe("")
            t.expect(showing({ "CoinFeed", "ModeLabel" })).toBe("")
            -- the round map and the hints are drawn (their own Visible: the KeyBar's is GameplayScreen's)
            local map = Ui.find(root, "Minimap") :: GuiObject
            t.expect(map.Visible).toBe(true)
            for _, path in hints do
                t.expect(path .. " " .. tostring((Ui.find(root, path) :: GuiObject).Visible)).toBe(path .. " true")
            end
            -- the hints still fire
            for _, path in hints do
                Ui.Fx.Activate(Ui.find(root, path) :: GuiButton)
            end
            task.wait()
            t.expect(table.concat(calls, " ")).toBe("Settings Board Grenade Lobby")
            -- the big map and back: the circle flies off and comes home; GameplayScreen shows Top again, nothing in it
            local home = map.Position
            run(40, true)
            t.expect(map.Visible).toBe(false)
            t.expect(showing(old)).toBe("")
            run(60, false)
            t.expect(map.Visible).toBe(true)
            t.expect(map.Position.X.Scale).toBeCloseTo(home.X.Scale, 0.001)
            t.expect((root :: any).Top.Visible).toBe(true)
            t.expect(showing(old)).toBe("")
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

PURE = T("""    -- (2026-10-19, reference/gameplay_hud_trythis/build/lead/CHANGES.md) GameplayHUDNew.Trythis. (2026-10-28) only its pure
    -- helpers: the Trythis template is gone (Final runs Trythis in its MapAndKeys mode: Hud/FinalHud). (2026-10-29, old
    -- HUD cleanup stage 5) the top bar's helpers and numbers went with it: the round map's and the key hints' stay
    t.describe("GameplayHUDNew.Trythis (pure)", function()
        t.it("pure helpers: RichText strokes, the sweep, curves; the top bar's are gone", function()
""") + L(595, 595) + L(613, 623) + T("""            -- (2026-10-29, old HUD cleanup stage 5) the meter's, Leading!'s, the clock's and the player cards'
            -- helpers and numbers went with the top bar
            local gone = { "share", "leadSide", "fillSpan", "clockSplit", "land", "dry", "rosterScale" }
            for _, name in { "EnemyHpWindow", "TrailHold", "TrailRate", "LeadInset", "TopAt", "LeadAt", "RosterScale", "RosterRoom", "RosterRate" } do
                table.insert(gone, name)
            end
            for _, name in gone do
                t.expect(if T[name] == nil then "gone" else name).toBe("gone")
            end
""") + L(630, 631)

EDITS = [
    # the header: the dated stage-5 sentence
    ("replace", L(24, 25), L(24, 24) + HEADER_NOTE + L(25, 25)),
    # + the Design = "Trythis" case after the no-Design one
    ("replace", L(528, 530), L(528, 529) + TRYTHIS_CASE + "\n" + L(530, 530)),
    # the Trythis pure case: share / leadSide / fillSpan / clockSplit / land / dry out (gone: checked nil)
    ("replace", L(591, 631), PURE),
]
