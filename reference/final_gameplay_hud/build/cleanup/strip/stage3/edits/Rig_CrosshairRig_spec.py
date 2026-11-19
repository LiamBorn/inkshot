# (2026-10-28, old HUD cleanup stage 3) Hud/CrosshairRig: every bench draws NewCrossHair now. Per-class-only checks go;
# the look / settings-edge / hit-colour / pose / ready-pop cases move onto NewCrossHair (its charge ticks, its pictures,
# its ring); the arc cases measure the arc at its drawn spot (Arc.Path + New.ArcOffset).
# Line numbers: strip/stage3/before (72198 B / 314213626).
PATH = "ServerStorage.Tests.Hud.CrosshairRig.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    # :22-24 the header: + the stage 3 paragraph
    ("replace", L(24, 24), L(24, 24) + T("""-- (2026-10-28, old HUD cleanup stage 3) NewCrossHair is the only crosshair (the per-class rig is gone): every bench draws
-- it, so the look, Stroke Transparency, SoftEdge and hit-colour cases run on its charge ticks and pictures, the pose and
-- the ready pop reach it its own way (no root scale), and the arc is measured at its drawn spot (Arc.Path +
-- New.ArcOffset); the per-class numbers, the brackets' widths and the hit-marker ticks went.
""")),
    ("replace", L(51, 51), L(51, 51) + T("""local NEW: any = CrosshairConfig.New -- (2026-10-28) NewCrossHair, the only crosshair
""")),
    # :230-231 hudCopy: "Rig" draws NewCrossHair too
    ("replace", L(230, 231), T("""    -- (2026-10-27, polish) the copy says "Rig" whatever the template says, "Classic" for the rollback. (2026-10-28, old
    -- HUD cleanup stage 3) a "Rig" box draws NewCrossHair like the live "New" one (Hud/CrosshairNew checks that one)
""")),
    # :316-317 + the arc's drawn spot
    ("replace", L(317, 317), L(317, 317) + T("""-- (2026-10-28, old HUD cleanup stage 3) the rig draws the arc at NewCrossHair's spot on every box (H11): the arc's
-- geometry (arcPoint, ARC_CENTRE, the crops) moved by New.ArcOffset
local SHIFT: Vector2 = NEW.ArcOffset
local DRAWN_CENTRE = ARC_CENTRE + SHIFT
""")),
    # :429-433 the per-class motion and sizes are gone: pin that they are
    ("replace", L(429, 433), T("""            t.expect((CrosshairConfig.Reduced :: any).Tilt).toBe(0)
            t.expect(STYLES.Rifle.Kick).toBe(5)
            -- (2026-10-28, old HUD cleanup stage 3) the per-class drawings' numbers are gone: NewCrossHair's switch is
            -- New.Switch, it draws no hit-marker ticks, and the classes keep only what the Sim and NewCrossHair read
            for _, key in { "SwitchOut", "SwitchOutScale", "SwitchIn", "SwitchSpread", "SwitchTurn", "HitTicks", "KillTicks", "HitTickRadius" } do
                t.expect(key .. " " .. tostring((MOTION :: any)[key])).toBe(key .. " nil")
            end
            for _, key in { "Label", "Len", "Width", "Dot", "Rest" } do
                t.expect("Rifle." .. key .. " " .. tostring((STYLES.Rifle :: any)[key])).toBe("Rifle." .. key .. " nil")
            end
            t.expect((LOOK.Navy :: any).SniperWidth).toBeNil()
""")),
    # :708 count the shown parts once NewCrossHair has landed (its land shows and hides parts as it draws)
    ("replace", L(708, 709), T("""            run(b, 0.6) -- (2026-10-28) past NewCrossHair's land (H1: the ring's halves, the dot's pop, the lines flying in)
            local hidden = guiCount(root, true)
""")),
    # :738-756 the pose: NewCrossHair keeps the box's scale (its entrance is its land); the splat's red still tints it
    ("replace", L(738, 756), T("""        -- (2026-10-28, old HUD cleanup stage 3) NewCrossHair's entrance is its own land (H1) and its kicks its own (H2-H5):
        -- the pose's scale and kick no longer scale the rig; the splat's red still tints it
        t.it("hides with the HUD's pose and shows again; the pose's scale and kick leave NewCrossHair's size, its red tints it", function()
            local b = bench("InkAK")
            run(b, 0.6)
            b.Rig:SetPose(1, false, 1, 0)
            b.Rig:Render(b.Now, false)
            t.expect(b.Rig:Inspect().Visible).toBe(false)
            b.Rig:SetPose(1, true, 1, 0)
            b.Rig:Render(b.Now, false)
            t.expect(b.Rig:Inspect().Visible).toBe(true)
            local rest = b.Rig:Inspect().Scale
            t.expect(rest).toBeCloseTo(1, 1e-4) -- the 200 px box
            b.Rig:SetPose(0.6, true, 1.1, 0.5) -- an entrance, a hit kick, a splat's red
            local view = run(b, 0.05)
            t.expect(view.Scale).toBeCloseTo(rest, 1e-4)
            local red = LOOK.White:Lerp(LOOK.Red:Lerp(LOOK.White, 0.2), 0.5)
            t.expect(sameColor(view.Color, red)).toBe(true)
            t.expect(sameColor(part(b, "NewLineTL").ImageColor3, red)).toBe(true)
            b.Rig:SetPose(1, true, 1, 0)
            view = run(b, 0.05)
            t.expect(view.Visible).toBe(true)
            t.expect(sameColor(view.Color, LOOK.White)).toBe(true)
            close(b)
        end)
""")),
    # :758-775 the ready pop is NewCrossHair's ring's now
    ("replace", L(758, 775), T("""        -- (2026-10-28, old HUD cleanup stage 3) on NewCrossHair the reload's ready pop is its ring's; the root keeps the
        -- box's scale
        t.it("pops NewCrossHair's ring x1.12 when a reload ends (not with reduced motion); the root's scale stays", function()
            for _, reduced in { false, true } do
                local b = bench("InkAK")
                local view = run(b, 0.6, { Reduced = reduced })
                local rest, scale = view.New.Ring, view.Scale
                run(b, 0.3, { Reloading = true })
                local peak, scaled = -math.huge, false
                run(b, MOTION.ReadyPop, { Reloading = false }, function(frameView)
                    peak = math.max(peak, frameView.New.Ring)
                    scaled = scaled or math.abs(frameView.Scale - scale) > 1e-4
                end)
                if reduced then
                    t.expect(peak).toBeCloseTo(rest, 1e-3)
                else
                    t.expect(peak / rest).toBeCloseTo(1 + MOTION.ReadyPopScale, 0.02)
                end
                t.expect(scaled).toBe(false)
                t.expect(run(b, 0.3).New.Ring).toBeCloseTo(rest, 1e-3)
                close(b)
            end
        end)
""")),
    # :808-853 D23 on NewCrossHair: its only back layers are the charge ticks'
    ("replace", L(808, 853), T("""        -- (2026-10-28, old HUD cleanup stage 3) NewCrossHair's pictures have their edge baked: its charge ticks carry the
        -- back layer (the per-class sizes and the sniper's 3.8 brackets are gone)
        t.it("draws NewCrossHair's charge ticks pure white over a 0.7 px edge at about 26 %; the navy look stays one switch away", function()
            t.expect(LOOK.Outline).toBe(Color3.fromRGB(10, 14, 24))
            t.expect(LOOK.OutlineWidth).toBeCloseTo(0.7, 1e-6)
            t.expect(1 - LOOK.Soft.Transparency).toBeCloseTo(0.26, 0.02)
            -- the 10-12 look stays one switch away
            t.expect(LOOK.Navy.Outline).toBe(Color3.fromRGB(14, 22, 32))
            t.expect(LOOK.Navy.OutlineWidth).toBeCloseTo(1.4, 1e-6)
            for _, name in { "SoftEdge", "Bubbles", "HitTint" } do
                t.expect((CrosshairConfig.Switches :: any)[name]).toBe(true)
            end
            local ow = LOOK.OutlineWidth
            local b = bench("InkSniper")
            local view = run(b, 0.6, { Charge = 0.5 })
            t.expect(view.SoftEdge).toBe(true)
            t.expect(view.New.Ticks).toBe(8)
            local tick, back = part(b, "NewTick1"), part(b, "NewTick1Back")
            t.expect(tick.Visible and back.Visible).toBe(true)
            t.expect(sameColor(tick.BackgroundColor3, LOOK.White)).toBe(true)
            t.expect(tick.BackgroundTransparency).toBeCloseTo(0, 1e-6)
            t.expect(back.BackgroundColor3).toBe(LOOK.Outline)
            t.expect(back.BackgroundTransparency).toBeCloseTo(LOOK.Soft.Transparency, 1e-3)
            local _, size = fine(tick)
            local _, backSize = fine(back)
            t.expect(size.Y).toBeCloseTo(NEW.Ticks.Width, 1e-3)
            t.expect((backSize - size - Vector2.new(2 * ow, 2 * ow)).Magnitude < 1e-3).toBe(true)
            close(b)
        end)
""")),
    # :867-873 the Stroke Transparency mapping, on a charge tick's back layer
    ("replace", L(867, 873), T("""            local b = bench("InkSniper") -- (2026-10-28) a charge tick's back layer (NewCrossHair's only one)
            run(b, 0.3, { Charge = 0.5 })
            for _, value in { 0, 0.5, 1 } do
                b.Rig:ApplySettings({ CrosshairOutlineT = value })
                run(b, DT)
                t.expect(part(b, "NewTick1Back").BackgroundTransparency).toBeCloseTo(edge(value, true), 1e-3)
            end
            close(b)
""")),
    # :876-905 SoftEdge off: the navy back layer on the charge ticks (the 2.8 brackets are gone)
    ("replace", L(876, 905), T("""        t.it("SoftEdge = false on the Crosshair box brings back the navy outline on the charge ticks, live", function()
            local b = bench("InkSniper")
            run(b, 0.3, { Charge = 0.5 })
            b.Crosshair:SetAttribute("SoftEdge", false)
            t.expect(CrosshairRig.switchOn(b.Crosshair, "SoftEdge")).toBe(false)
            local view = run(b, DT)
            t.expect(view.SoftEdge).toBe(false)
            local tick, back = part(b, "NewTick1"), part(b, "NewTick1Back")
            local ow = LOOK.Navy.OutlineWidth
            t.expect(back.BackgroundColor3).toBe(LOOK.Navy.Outline)
            t.expect(back.BackgroundTransparency).toBeCloseTo(LOOK.OutlineTransparency, 1e-3)
            local _, size = fine(tick)
            local _, backSize = fine(back)
            t.expect((backSize - size - Vector2.new(2 * ow, 2 * ow)).Magnitude < 1e-3).toBe(true)
            -- and back
            b.Crosshair:SetAttribute("SoftEdge", nil)
            t.expect(CrosshairRig.switchOn(b.Crosshair, "SoftEdge")).toBe(true)
            view = run(b, DT)
            t.expect(view.SoftEdge).toBe(true)
            t.expect(part(b, "NewTick1Back").BackgroundColor3).toBe(LOOK.Outline)
            t.expect(part(b, "NewTick1Back").BackgroundTransparency).toBeCloseTo(LOOK.Soft.Transparency, 1e-3)
            close(b)
        end)
""")),
    # :909-939 the hit colours on NewCrossHair's pictures; a headshot's gold is the only mark (no hit ticks)
    ("replace", L(909, 909), T("""        t.it("tints every part for each hit's hold (a headshot gold: no hit ticks since 2026-10-28), then eases back over its fade; the gauge keeps its colours", function()
""")),
    ("replace", L(915, 917), T("""                { Kind = "hit", Key = "Hit", Hold = 0.1, Fade = 0.15 },
                { Kind = "head", Key = "Head", Hold = 0.25, Fade = 0.2 },
                { Kind = "kill", Key = "Kill", Hold = 0.45, Fade = 0.25 },
""")),
    ("replace", L(927, 927), T("""                local rest = run(b, 0.6, { Hostile = true }) -- (2026-10-28) past NewCrossHair's land
""")),
    ("replace", L(934, 936), T("""                -- the whole crosshair: NewCrossHair's ring, dot and lines (2026-10-28: there are no hit ticks to keep theirs)
                for _, name in { "NewRing", "NewDot", "NewLineTL" } do
                    t.expect(case.Kind .. " " .. name .. " " .. tostring(sameColor(part(b, name).ImageColor3, tint.Color))).toBe(case.Kind .. " " .. name .. " true")
                end
""")),
    # :971 the per-class hit ticks' gold
    ("replace", L(971, 971), ""),
    # :998-1012 HitTint off: no colour at all on NewCrossHair (the ticks that kept theirs are gone)
    ("replace", L(998, 1012), T("""        t.it("HitTint = false on the Crosshair box: no hit colour (2026-10-28: NewCrossHair has no ticks to colour instead)", function()
            local b = bench("InkAK")
            run(b, 0.6)
            b.Crosshair:SetAttribute("HitTint", false)
            b.Rig:Hit(b.Now, "kill")
            local view = run(b, DT)
            t.expect(view.Tint.Amount).toBe(0)
            t.expect(view.Color).toBe(LOOK.White)
            t.expect(part(b, "NewLineTL").ImageColor3).toBe(LOOK.White)
            t.expect(part(b, "NewDot").ImageColor3).toBe(LOOK.White)
            b.Crosshair:SetAttribute("HitTint", nil)
            view = run(b, DT)
            t.expect(sameColor(view.Color, TINT.Kill.Color)).toBe(true) -- the splat still holds
            close(b)
        end)
""")),
    # the ink arc at its drawn spot (+ SHIFT): the track's centre, the round ends, the meniscus, the pivot, the shake
    ("replace", L(1246, 1246), T("""        t.it("sits at its drawn spot (the Figma arc + New.ArcOffset) and crops the fill along the arc as SetGauge moves; the round end sits on the crop line", function()
""")),
    ("replace", L(1256, 1256), T("""                t.expect((at - (Vector2.new(27, -3) + SHIFT)).Magnitude < 1e-3).toBe(true)
""")),
    ("replace", L(1273, 1273), T("""                t.expect((eat - (arcPoint(share) + SHIFT)).Magnitude < 0.01).toBe(true)
""")),
    ("replace", L(1328, 1328), T("""            t.expect((fine(finish) - (arcPoint(0.5 + ARC.Ghost.Max) + SHIFT)).Magnitude < 0.01).toBe(true)
""")),
    ("replace", L(1365, 1365), T("""                    if (fine(dot) - (arcPoint(frameView.Arc.Fraction) + SHIFT)).Magnitude > 0.01 then
""")),
    ("replace", L(1373, 1373), T("""                        local distance = (at - DRAWN_CENTRE).Magnitude
""")),
    # :1426 and :1434 (the same line twice: at rest and mid-pop)
    ("replace_all", L(1426, 1426), T("""            t.expect((at - (ARC.Pivot + SHIFT)).Magnitude < 1e-3).toBe(true)
"""), 2),
    ("replace", L(1484, 1484), T("""                local dx = at.X - (27 + SHIFT.X)
""")),
    ("replace", L(1547, 1547), T("""            t.expect((fine(track) - turn(ARC.Pivot + SHIFT, view.Tilt)).Magnitude < 0.01).toBe(true)
""")),
    ("replace", L(1550, 1550), T("""            t.expect((fine(finish) - turn(arcPoint(0.5) + SHIFT, view.Tilt)).Magnitude < 0.01).toBe(true)
""")),
    ("replace", L(1559, 1559), T("""                        if (upright - DRAWN_CENTRE).Magnitude < ARC_RADIUS - ARC.Width / 2 - 2.5 then
""")),
    # :1618 GameplayScreen's rig draws NewCrossHair on a "Rig" box too
    ("replace", L(1618, 1618), L(1618, 1618) + T("""                t.expect(rig.New ~= nil and rig.New.On == true).toBe(true) -- (2026-10-28) a "Rig" box draws NewCrossHair too
""")),
]
