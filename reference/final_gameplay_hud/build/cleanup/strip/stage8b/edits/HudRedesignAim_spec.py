# (stage 8b, 2026-10-29) Hud/HudRedesignAim.spec: + 2 cases for what stage 8b keeps and what it hides. (1) The low-health
# edges (Overlays.LowHealthEdge, R6) still show at 30 % health or less, deeper as health drops, and hide when healed or
# splatted: stepAimHealth kept only them (no spec covered them since the 10-28 cleanup). (2) A copy of the live template
# given the V1 bottom row's frames (Loadout, HealthBar, Controls, WeaponPanel, Killstreak) binds without an error and
# keeps them hidden through a map cycle and a touch round trip (RETIRED_PARTS; fails on the before code: Controls and
# WeaponPanel showed on PC, HealthBar and Killstreak were never hidden); the live Actions row stays hidden behind the
# KeyBar and its Reload key cap still gets the device's key; Inspect has no V1 bottom-row fields. 6 -> 8 cases.
# Notes: strip/stage8b/NOTES.md.
PATH = "ServerStorage.Tests.Hud.HudRedesignAim.spec"
B = before(PATH)


def csum(data):
    h = 0
    for x in data:
        h = (h * 31 + x) % 4294967296
    return h


_raw = "".join(B).encode("utf-8")
if len(_raw) != 16042 or csum(_raw) != 3665044788:
    raise SystemExit("HudRedesignAim_spec.py: not the 16,042-byte before copy (%d bytes)" % len(_raw))

CASES = T("""\

        -- (2026-10-29, old HUD cleanup stage 8b) the HealthBar's own motion went (its landing, the HP number's flash and pulse,
        -- the heal shine, the pour); Overlays.LowHealthEdge (R6) is still GameplayScreen's: at 30 % health or less its bands
        -- show, deeper as health drops; hidden at full health, once healed and while splatted
        test("(2026-10-29) the low-health edges show at 30 % health or less, deeper as it drops, and hide when healed or splatted", function()
            local host = Instance.new("Folder")
            local gui = hud(host)
            local overlays = gui:FindFirstChild("Overlays")
            local edge = if overlays ~= nil then overlays:FindFirstChild("LowHealthEdge") :: GuiObject? else nil
            if edge == nil then
                t.fail("the template has no Overlays.LowHealthEdge")
                host:Destroy()
                return
            end
            local store = world()
            local screen = GameplayScreen.new({ Gui = gui, Store = store })
            screen:Step(frame(1))
            t.expect(edge.Visible).toBe(false) -- 200 / 200
            store:ApplyAttribute(1, ATTR.HP, 50) -- 25 %
            screen:Step(frame(2))
            t.expect(edge.Visible).toBe(true)
            local alpha = GameplayScreen.lowHealthAlpha(0.25, 2, false)
            local view = (screen:Inspect() :: any).RedesignAim.LowHealthEdge
            t.expect(view.Shown).toBe(true)
            t.expect(view.Alpha).toBeCloseTo(alpha, 1e-6)
            local bands = 0
            for _, band in edge:GetChildren() do
                if band:IsA("GuiObject") then
                    bands += 1
                    t.expect(band.BackgroundTransparency).toBeCloseTo(GameplayScreen.edgeTransparency(alpha), 1e-6)
                end
            end
            t.expect(bands > 0).toBe(true)
            -- deeper at 10 % (the same instant: the same pulse)
            store:ApplyAttribute(1, ATTR.HP, 20)
            screen:Step(frame(2))
            t.expect((screen:Inspect() :: any).RedesignAim.LowHealthEdge.Alpha > alpha).toBe(true)
            -- healed: hidden
            store:ApplyAttribute(1, ATTR.HP, 200)
            screen:Step(frame(3))
            t.expect(edge.Visible).toBe(false)
            -- splatted at low health: hidden
            store:ApplyAttribute(1, ATTR.HP, 50)
            store:ApplyAttribute(1, ATTR.Alive, false)
            screen:Step(frame(4))
            t.expect(edge.Visible).toBe(false)
            screen:Destroy()
            host:Destroy()
        end)

        -- (2026-10-29, old HUD cleanup stage 8b) the bottom row's V1 parts (only the deleted templates had them) are no longer
        -- drawn: a template that still has them binds without an error and keeps them hidden (RETIRED_PARTS) through a map
        -- cycle and a touch round trip. The live template's Actions row stays hidden behind its KeyBar, and its Reload key cap
        -- still gets the device's key (InkWarning copies that cap for RELOAD)
        test("(2026-10-29) a template with the V1 bottom row binds safely: its parts stay hidden; the Reload hint's key follows the device", function()
            local host = Instance.new("Folder")
            local gui = hud(host)
            local root = gui:FindFirstChild("Screen") :: Instance
            local old = { "Loadout", "HealthBar", "Controls", "WeaponPanel", "Killstreak" }
            for _, name in old do
                t.expect(root:FindFirstChild(name)).toBeNil() -- the live template has none of them
                local part = Instance.new("Frame")
                part.Name = name
                part.BackgroundTransparency = 1
                part.Visible = true
                part.Parent = root
            end
            -- a few of their insides, as the old templates had them: a weapon slot button, the bar's fill, a key row
            local slot = Instance.new("TextButton")
            slot.Name = "Item1Btn"
            slot.Parent = root:FindFirstChild("Loadout")
            local fill = Instance.new("Frame")
            fill.Name = "Fill"
            fill.Parent = root:FindFirstChild("HealthBar")
            local row = Instance.new("Frame")
            row.Name = "LobbyKey"
            row.Parent = root:FindFirstChild("Controls")
            local actions = root:FindFirstChild("Actions") :: GuiObject
            local keyBar = root:FindFirstChild("KeyBar") :: GuiObject
            local key = (root :: any).Actions.ReloadKey.Keycap.Key :: TextLabel
            local screen = GameplayScreen.new({ Gui = gui, Store = world() })
            local function shown(): string
                local list = {}
                for _, name in old do
                    if (root:FindFirstChild(name) :: GuiObject).Visible then
                        table.insert(list, name)
                    end
                end
                return table.concat(list, ", ")
            end
            local function step(now: number, device: string)
                screen:Step({ Dt = 1 / 60, Now = now, ServerNow = Workspace:GetServerTimeNow(), Device = device :: any, Camera = Workspace.CurrentCamera })
            end
            step(1, "KeyboardMouse")
            t.expect(shown()).toBe("")
            t.expect(actions.Visible).toBe(false)
            t.expect(keyBar.Visible).toBe(true)
            t.expect(key.Text).toBe(KeyHints.text("Reload", "KeyboardMouse"))
            screen:SetMapOpen(true)
            step(2, "KeyboardMouse")
            t.expect(keyBar.Visible).toBe(false)
            screen:SetMapOpen(false)
            step(3, "KeyboardMouse")
            t.expect(shown()).toBe("")
            t.expect(keyBar.Visible).toBe(true)
            step(4, "Touch")
            t.expect(shown()).toBe("")
            t.expect(actions.Visible or keyBar.Visible).toBe(false)
            step(5, "Gamepad")
            t.expect(shown()).toBe("")
            t.expect(actions.Visible).toBe(false)
            t.expect(key.Text).toBe(KeyHints.text("Reload", "Gamepad"))
            -- the view has no V1 bottom-row fields any more
            local view = screen:Inspect() :: any
            t.expect(view.Hp == nil and view.Items == nil and view.Panel == nil and view.Lobby == nil and view.Hints == nil).toBe(true)
            screen:Destroy()
            host:Destroy()
        end)
""")

EDITS = [
    ("replace", """\
-- and the key bar gets no V1 landing (the user: "Drop it"): + 1 case (the mode label still lands; the key bar doesn't).
""", """\
-- and the key bar gets no V1 landing (the user: "Drop it"): + 1 case (the mode label still lands; the key bar doesn't).
-- (2026-10-29, old HUD cleanup stage 8b: build/cleanup/strip/stage8b/NOTES.md) the bottom row's V1 parts and the key
-- column's code went: + 2 cases (the low-health edges still show; a template with the V1 bottom row keeps it hidden and
-- the Reload key cap follows the device).
"""),
    ("replace", "local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen)\n",
     "local GameplayScreen = require(MatchHudFolder.Screens.GameplayScreen)\n"
     "local KeyHints = require(MatchHudFolder.KeyHints) -- (2026-10-29, stage 8b) the Reload key cap's text per device\n"),
    ("replace", "\t\tend, true)\n\tend)\nend\n", "\t\tend, true)\n" + CASES + "\tend)\nend\n"),
]
