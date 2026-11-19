# (2026-10-28, old HUD cleanup stage 3) Hud/CrosshairSettings: the settings cases move onto NewCrossHair (the only
# crosshair); the preview reads no template any more. Line numbers: strip/stage3/before (38208 B / 191261911).
PATH = "ServerStorage.Tests.Hud.CrosshairSettings.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    # :10-13 the header: + the stage 3 paragraph
    ("replace", L(13, 13), L(13, 13) + T("""-- (2026-10-28, old HUD cleanup stage 3) NewCrossHair is the only crosshair (the per-class rig is gone): the settings
-- cases run on it (Dot x the dot, Bar Length x the lines, the colour; Bar Thickness, Stroke and Stroke Transparency on
-- the sniper's and the rocket's charge ticks), benches settle past its 0.44 s land (SETTLE), and the preview reads no
-- template any more (its template case and the per-class SetStyle case went).
""")),
    # requires and constants only the per-class cases and the template read used
    ("replace", L(17, 17), ""),
    ("replace", L(29, 29), ""),
    ("replace", L(31, 32), T("""local DT = 1 / 240
local SETTLE = 0.6 -- (2026-10-28) s: past NewCrossHair's land (H1: the ring, the dot's pop and the lines take 0.44 s)
""")),
    ("replace", L(51, 53), ""),
    ("replace", L(118, 120), T("""    end
    run(b, SETTLE)
    return b
""")),
    ("replace", L(166, 169), ""),
    ("replace", L(194, 211), ""),
    # :335-381 the defaults: NewCrossHair at the design's spots and sizes, white; the ticks' default back layer
    ("replace", L(335, 381), T("""        -- (2026-10-28, old HUD cleanup stage 3) the per-class shapes are gone: every class draws NewCrossHair
        t.it("every class draws NewCrossHair at the design's spots and sizes in white; the charge ticks keep the default back layer (D23: the faint soft edge)", function()
            for _, style in ORDER do
                local b = settled(style, DEFAULTS)
                local view = b.Rig:Inspect()
                local rest: number = NEW.Classes[style].Rest
                for index, line in view.New.Lines do
                    local signs = SIGNS[index]
                    local item = part(b, "NewLine" .. line.Name)
                    local centre, size = spot(item)
                    local want = Vector2.new(signs[1] * NEW.Spread.X * rest + NEW.LineArt.X, signs[2] * NEW.Spread.Y * rest + NEW.LineArt.Y)
                    local label = style .. " " .. line.Name
                    t.expect(label .. " " .. tostring((centre - want).Magnitude < 0.01)).toBe(label .. " true")
                    t.expect((size - Vector2.new(NEW.LineBox, NEW.LineBox)).Magnitude < 0.01).toBe(true)
                    t.expect(item.ImageColor3).toBe(LOOK.White)
                end
                local _, dotSize = spot(part(b, "NewDot"))
                t.expect(dotSize.X).toBeCloseTo(NEW.DotBox, 0.01)
                t.expect(part(b, "NewDot").ImageColor3).toBe(LOOK.White)
                local _, ringSize = spot(part(b, "NewRing"))
                t.expect(ringSize.X).toBeCloseTo(NEW.RingBox, 0.01)
                close(b)
            end
            -- the sniper's charge ticks: white fronts over the faint soft edge, OutlineWidth wider each side
            local b = settled("Sniper", DEFAULTS)
            run(b, 0.05, { Charge = 0.5 })
            local tick, back = part(b, "NewTick1"), part(b, "NewTick1Back")
            t.expect(shown(tick) and shown(back)).toBe(true)
            t.expect(tick.BackgroundColor3).toBe(LOOK.White)
            t.expect(tick.BackgroundTransparency).toBeCloseTo(0, 1e-6)
            t.expect(back.BackgroundColor3).toBe(LOOK.Outline)
            t.expect(back.BackgroundTransparency).toBeCloseTo(edge(LOOK.OutlineTransparency), 1e-6)
            local _, size = spot(tick)
            local _, backSize = spot(back)
            t.expect(size.Y).toBeCloseTo(NEW.Ticks.Width, 1e-3)
            t.expect((backSize - size - Vector2.new(2 * OW, 2 * OW)).Magnitude < 1e-3).toBe(true)
            close(b)
        end)
""")),
    ("replace", L(388, 388), T("""                run(followed, SETTLE)
""")),
    # :400-417 Dot: NewCrossHair's dot
    ("replace", L(400, 417), T("""        -- (2026-10-28, old HUD cleanup stage 3) NewCrossHair's dot (one picture for every class)
        t.it("Dot scales NewCrossHair's dot for every class (x value / 3); 0 hides it and leaves the rest", function()
            for _, style in ORDER do
                local b = settled(style, { CrosshairDot = 6 })
                local _, size = spot(part(b, "NewDot"))
                t.expect(style .. " " .. string.format("%.2f", size.X)).toBe(style .. " " .. string.format("%.2f", NEW.DotBox * 2))
                b.Rig:ApplySettings({ CrosshairDot = 0 })
                run(b, DT)
                t.expect(shown(part(b, "NewDot"))).toBe(false)
                t.expect(shown(part(b, "NewLineTR"))).toBe(true)
                t.expect(shown(part(b, "NewRing"))).toBe(true)
                close(b)
            end
        end)
""")),
    # :419-458 Bar Thickness: only the charge ticks on NewCrossHair
    ("replace", L(419, 458), T("""        -- (2026-10-28, old HUD cleanup stage 3) on NewCrossHair Bar Thickness only reaches the charge ticks (the ring, the
        -- dot and the lines have their strokes baked)
        t.it("Bar Thickness scales the sniper's and the rocket's charge ticks (x value / 3); 0 hides them; the ring, dot and lines stay", function()
            local plain = settled("Sniper", nil)
            local thick = settled("Sniper", { CrosshairWidth = 6 })
            run(plain, 0.05, { Charge = 0.5 })
            run(thick, 0.05, { Charge = 0.5 })
            local _, size = spot(part(thick, "NewTick1"))
            t.expect(size.Y).toBeCloseTo(NEW.Ticks.Width * 2, 1e-3)
            for _, name in { "NewRing", "NewDot", "NewLineTL", "NewLineTR", "NewLineBR", "NewLineBL" } do
                local _, plainSize = spot(part(plain, name))
                local _, thickSize = spot(part(thick, name))
                t.expect(name .. " " .. tostring((plainSize - thickSize).Magnitude < 1e-6)).toBe(name .. " true")
            end
            thick.Rig:ApplySettings({ CrosshairWidth = 0 })
            run(thick, DT)
            t.expect(shown(part(thick, "NewTick1"))).toBe(false)
            t.expect(shown(part(thick, "NewTick1Back"))).toBe(false)
            t.expect(shown(part(thick, "NewRing"))).toBe(true)
            t.expect(shown(part(thick, "NewDot"))).toBe(true)
            close(plain)
            close(thick)
            -- the rocket's re-arm ticks too
            local rocket = settled("Explosive", { CrosshairWidth = 6 })
            run(rocket, 0.2, { Ammo = 0 })
            run(rocket, 0.1, { Ammo = 1 })
            t.expect(shown(part(rocket, "NewTick1"))).toBe(true)
            local _, rocketSize = spot(part(rocket, "NewTick1"))
            t.expect(rocketSize.Y).toBeCloseTo(NEW.Ticks.Width * 2, 1e-3)
            close(rocket)
        end)
""")),
    # :460-482 Bar Length: NewCrossHair's lines scale about their spots
    ("replace", L(460, 482), T("""        -- (2026-10-28, old HUD cleanup stage 3) NewCrossHair's lines: each picture scales about its spot (the per-class bars
        -- grew outward)
        t.it("Bar Length scales NewCrossHair's four lines for every class (x value / 8, about their spots); 0 hides them and leaves the ring and dot", function()
            for _, style in ORDER do
                local plain = settled(style, nil)
                local long = settled(style, { CrosshairLength = 16 })
                for _, key in { "TL", "TR", "BR", "BL" } do
                    local name = "NewLine" .. key
                    local at, size = spot(part(plain, name))
                    local longAt, longSize = spot(part(long, name))
                    local label = style .. " " .. name
                    t.expect(label .. " " .. string.format("%.2f", longSize.X)).toBe(label .. " " .. string.format("%.2f", size.X * 2))
                    t.expect(label .. " " .. tostring((longAt - at).Magnitude < 0.01)).toBe(label .. " true") -- the spot stays
                end
                long.Rig:ApplySettings({ CrosshairLength = 0 })
                run(long, DT)
                t.expect(anyShown(long.Rig:Inspect().Root, "NewLine")).toBe(false)
                t.expect(shown(part(long, "NewRing"))).toBe(true)
                t.expect(shown(part(long, "NewDot"))).toBe(true)
                close(plain)
                close(long)
            end
        end)
""")),
    # :484-507 Red / Green / Blue on NewCrossHair and its charge ticks
    ("replace", L(484, 507), T("""        t.it("Red / Green / Blue colour NewCrossHair for every class; the hostile red still mixes in; the charge ticks fill in it over their dark back", function()
            local custom = Color3.fromRGB(0, 200, 90)
            for _, style in ORDER do
                local b = settled(style, { CrosshairR = 0, CrosshairG = 200, CrosshairB = 90 })
                for _, name in { "NewRing", "NewDot", "NewLineTL", "NewLineBR" } do
                    t.expect(style .. " " .. name .. " " .. tostring(part(b, name).ImageColor3 == custom)).toBe(style .. " " .. name .. " true")
                end
                run(b, 0.3, { Hostile = true })
                t.expect(colorNear(part(b, "NewDot").ImageColor3, LOOK.Hostile, 0.02)).toBe(true)
                run(b, 0.4, { Hostile = false })
                t.expect(colorNear(part(b, "NewDot").ImageColor3, custom, 0.01)).toBe(true)
                close(b)
            end
            -- the sniper's charge ticks fill in the same colour; their back layer stays dark
            local b = settled("Sniper", { CrosshairR = 0, CrosshairG = 200, CrosshairB = 90 })
            run(b, 0.05, { Charge = 0.5 })
            t.expect(shown(part(b, "NewTick8"))).toBe(true)
            t.expect(part(b, "NewTick8").BackgroundColor3).toBe(custom)
            t.expect(part(b, "NewTick8Back").BackgroundColor3).toBe(LOOK.Outline)
            close(b)
        end)
""")),
    # :509-545 Stroke on / off and its transparency: the charge ticks' back layers (NewCrossHair's only ones)
    ("replace", L(509, 545), T("""        -- (2026-10-28, old HUD cleanup stage 3) NewCrossHair's only back layers are its charge ticks' (the pictures' dark
        -- edge is baked; the per-class rings and hit ticks are gone)
        t.it("Stroke off hides the charge ticks' back layers (the sniper's and the rocket's); Stroke Transparency sets theirs", function()
            for _, style in { "Sniper", "Explosive" } do
                local b = settled(style, { CrosshairOutline = false })
                if style == "Sniper" then
                    run(b, 0.05, { Charge = 0.5 })
                else
                    run(b, 0.2, { Ammo = 0 })
                    run(b, 0.1, { Ammo = 1 })
                end
                local backs, fronts = 0, 0
                for _, item in b.Rig:Inspect().Root:GetChildren() do
                    if item:IsA("GuiObject") and item.Visible then
                        if string.sub(item.Name, -4) == "Back" then
                            backs += 1
                        else
                            fronts += 1
                        end
                    end
                end
                t.expect(style .. " backs shown: " .. backs).toBe(style .. " backs shown: 0")
                t.expect(fronts > 0).toBe(true)
                t.expect(shown(part(b, "NewTick1"))).toBe(true)
                -- on again at 0.5
                b.Rig:ApplySettings({ CrosshairOutline = true, CrosshairOutlineT = 0.5 })
                run(b, DT)
                t.expect(shown(part(b, "NewTick1Back"))).toBe(true)
                t.expect(part(b, "NewTick1Back").BackgroundTransparency).toBeCloseTo(edge(0.5), 1e-4)
                b.Rig:ApplySettings({ CrosshairOutlineT = 1 })
                run(b, DT)
                t.expect(part(b, "NewTick1Back").BackgroundTransparency).toBeCloseTo(1, 1e-4)
                b.Rig:ApplySettings({ CrosshairOutlineT = 0 })
                run(b, DT)
                t.expect(part(b, "NewTick1Back").BackgroundTransparency).toBeCloseTo(0, 1e-4)
                close(b)
            end
        end)
""")),
    # :580-581 and :611-613 the dot is NewCrossHair's
    ("replace", L(580, 581), T("""            run(b, SETTLE)
            local _, dotSize = spot(part(b, "NewDot"))
            t.expect(dotSize.X).toBeCloseTo(NEW.DotBox * 3, 0.01) -- (2026-10-28) NewCrossHair's dot (its pop's tail: +0.002 px at x3)
""")),
    ("replace", L(611, 613), T("""            run(b, SETTLE)
            local _, dotSize = spot(part(b, "NewDot"))
            t.expect(dotSize.X).toBeCloseTo(NEW.DotBox, 1e-3) -- (2026-10-28) NewCrossHair's dot at the design's size
            t.expect(part(b, "NewDot").ImageColor3).toBe(LOOK.White)
""")),
    # :622-655 the preview: NewCrossHair, no template read
    ("replace", L(622, 655), T("""        -- (2026-10-28, old HUD cleanup stage 3) NewCrossHair, the match's only crosshair: no template is read any more
        t.it("draws NewCrossHair idle and centred in a detached frame (Rifle by default, no bloom / tilt / gauge / land)", function()
            local host, frame = previewFrame()
            local preview = CrosshairPreview.new(frame, { Settings = false })
            local holder = frame:FindFirstChild("CrosshairPreview") :: Frame?
            t.expect(holder).never.toBeNil()
            local view = preview:Inspect()
            t.expect(view.Holder).toBe(holder)
            t.expect(view.Root.Parent).toBe(holder)
            t.expect(view.Root.AnchorPoint).toBe(Vector2.new(0.5, 0.5))
            t.expect(view.Root.Position).toBe(UDim2.fromScale(0.5, 0.5))
            t.expect(view.Style).toBe("Rifle")
            t.expect(view.Arms).toBeCloseTo(0, 1e-6)
            t.expect(view.Tilt).toBe(0)
            t.expect(view.Hostile).toBe(0)
            t.expect(view.Gauge.Shown).toBe(false)
            t.expect(anyShown(view.Root, "Arc")).toBe(false) -- no gauge
            t.expect(view.Pop).toBe(1)
            t.expect(view.Look.Custom).toBe(false)
            newIdle(t, view, NEW.Classes.Rifle.Rest)
            -- stage 1's template rule is gone: nothing read, nothing carried
            t.expect(if holder ~= nil then holder:GetAttribute("CrosshairStyle") else "no holder").toBeNil()
            t.expect(view.CrosshairStyle).toBeNil()
            t.expect((CrosshairPreview :: any).matchStyle).toBeNil()
            t.expect((CrosshairPreview :: any).FallbackStyle).toBeNil()
            preview:Destroy()
            host:Destroy()
        end)
""")),
    ("drop_case", "follows the template's CrosshairStyle"),
    ("drop_case", "SetStyle on the per-class rig"),
    # the remaining preview cases: no templates folder
    ("replace", L(705, 707), T("""            local host, frame = previewFrame()
            local preview = CrosshairPreview.new(frame, { Settings = false })
""")),
    ("replace", L(721, 721), T("""            preview = CrosshairPreview.new(frame, { Settings = settings })
""")),
    ("replace", L(742, 744), T("""            local host, frame = previewFrame()
            local preview = CrosshairPreview.new(frame, { Style = "Sniper", Settings = false })
""")),
    ("replace_all", L(737, 738), L(737, 737), 2),
]
