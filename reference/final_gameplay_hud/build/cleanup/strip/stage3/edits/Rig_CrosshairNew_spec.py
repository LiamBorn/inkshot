# (2026-10-28, old HUD cleanup stage 3) Hud/CrosshairNew: NewCrossHair on every box; the switch case checks the
# attribute and the module's old NewStyle kill switch are ignored. Line numbers: strip/stage3/before (42009 B / 121796793).
PATH = "ServerStorage.Tests.Hud.CrosshairNew.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    # :2-15 the header
    ("replace", L(2, 15), T("""-- Hud/CrosshairNew (2026-10-27, polish: reference/final_gameplay_hud/build/polish/crosshair/CHANGES.md; PLAN.md §16
-- "NewCrossHair" H1-H11, every recommended pick D38-D42) — CrosshairRig's NewCrossHair: the Figma NewCrossHair
-- (CrosshairConfig.New) drawn for every gun. Benches on DETACHED frames (a ScreenGui that is never parented) driven by a
-- synthetic clock (frames of 1/240 s, no real waiting), like Hud/CrosshairRig: every box draws it; the rest spots (the
-- import's), each class's rest, the box scale; bloom and kick; aiming; the hit pinch and flash; the splat's diamond, ring
-- pop and ink burst (nothing crosses the ink arc); a gun switch (shrink in place, k never under 0.45, the lines clear of
-- the arc); squid (dim, the tilt turning the lines AND the arc, which keeps full strength); the arc's drawn spot; no hit
-- ticks; the sniper's charge and the rocket's re-arm; the land (H1) and when it plays; `still`; the player's settings.
-- Then GameplayScreen on a detached copy of the live template.
-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the FinalV2 draft is live (no Drafts copy): only the live
-- template's check is left of the two.
-- (2026-10-28, old HUD cleanup stage 3) NewCrossHair is the only crosshair (the per-class rig is gone): the switch case
-- became "every box draws it, whatever its CrosshairStyle or the module's old NewStyle attribute says", and the Rig
-- halves of the arc-spot, hit-tick and GameplayScreen cases went. The module attribute NewStyle is set on the live
-- CrosshairRig module for one check and always restored.
""")),
    ("replace", L(57, 58), T("""-- A rig in a 200 x 200 "Crosshair" frame of a ScreenGui that is never parented (CrosshairStyle = "New" and GaugeStyle =
-- "Arc", the FinalV2 template's marks, unless told otherwise; 2026-10-28: the rig reads neither), kid form, `weaponId` in
-- hand at its first-shot cone.
""")),
    # :333-391 the switch case -> every box, the attribute and the module's old kill switch ignored
    ("replace", L(333, 391), T("""        -- (2026-10-28, old HUD cleanup stage 3) the per-class rig and the NewStyle kill switch are gone
        t.it("is drawn on every box whatever its CrosshairStyle says, live; the module's old NewStyle attribute is ignored; no per-class part is made", function()
            -- no attribute: NewCrossHair's parts exist from the bind (a screen fade records them), hidden until drawn
            local b = bench("InkAK", "")
            local root = b.Rig:Inspect().Root
            for _, name in { "NewRing", "NewRingHalfR", "NewRingHalfL", "NewRingBoost", "NewDot", "NewLineTL", "NewLineTR", "NewLineBR", "NewLineBL", "NewTick1", "NewBurst1", "NewDrop1" } do
                local item = root:FindFirstChild(name)
                t.expect(name .. " " .. tostring(item ~= nil and not item.Visible and item.AnchorPoint == Vector2.new(0.5, 0.5))).toBe(name .. " true")
            end
            -- none of the old per-class parts (the classes' shapes, their rings, the hit-marker ticks)
            for _, name in { "Rifle1", "Pistol1", "SMG1", "Sniper1", "Explosive1", "Shotgun1", "ExplosiveRing", "ShotgunRing", "Ticks1" } do
                t.expect(name .. " " .. tostring(root:FindFirstChild(name))).toBe(name .. " nil")
            end
            t.expect((CrosshairRig :: any).newStyleOn).toBeNil()
            local view = run(b, 0.6)
            t.expect(view.New).never.toBeNil()
            t.expect(view.New.On).toBe(true)
            t.expect(view.Style).toBe("Rifle") -- the class still follows the gun
            for _, name in { "NewRing", "NewDot", "NewLineTL", "NewLineTR", "NewLineBR", "NewLineBL" } do
                local item = part(b, name)
                t.expect(name .. " " .. tostring(item ~= nil and item:IsA("ImageLabel") and item.Visible)).toBe(name .. " true")
            end
            t.expect(view.Arc.Offset).toBe(NEW.ArcOffset)
            -- any CrosshairStyle set live: still NewCrossHair, and no new land (the attribute isn't read)
            local landed = view.New.LandAt
            for _, style in { "New", "Rig", "Classic", "Something" } do
                b.Crosshair:SetAttribute("CrosshairStyle", style)
                view = run(b, 0.1)
                t.expect(style .. " " .. tostring(view.New ~= nil and view.New.On == true and shown(b, "NewRing"))).toBe(style .. " true")
                t.expect(view.New.LandAt).toBe(landed)
            end
            -- the module's old kill switch, set: ignored (always restored)
            local before = RigModule:GetAttribute("NewStyle")
            local ok, err = pcall(function()
                RigModule:SetAttribute("NewStyle", false)
                local off = run(b, 0.3)
                t.expect(off.New).never.toBeNil()
                t.expect(shown(b, "NewRing")).toBe(true)
                t.expect(anyShown(b, "NewLine")).toBe(true)
                t.expect(off.New.LandAt).toBe(landed)
                t.expect(off.Arc.Offset).toBe(NEW.ArcOffset)
            end)
            RigModule:SetAttribute("NewStyle", before)
            if not ok then
                t.fail(tostring(err))
            end
            close(b)
        end)
""")),
    # :679-697 the arc's drawn spot: on every box now (the Rig's 10-21 spot is gone)
    ("replace", L(679, 697), T("""        t.it("draws the ink arc at its drawn spot (Arc.Path + (19.91, 3.11)) on every box (H11; 2026-10-28: the Rig's 10-21 spot is gone)", function()
            local box = ARC.Box
            local centre = Vector2.new(box.X + box.Width / 2, box.Y + box.Height / 2)
            for _, style in { "New", "Rig", "" } do
                local label = if style == "" then "none" else style
                local n = bench("InkAK", style)
                local view = run(n, 0.8)
                t.expect(view.Gauge.Style).toBe("Arc")
                t.expect(view.Arc.Offset).toBe(NEW.ArcOffset)
                t.expect(label .. " " .. tostring((spot(part(n, "ArcTrack")) - (centre + NEW.ArcOffset)).Magnitude < 0.01)).toBe(label .. " true")
                t.expect((spot(part(n, "ArcTrack")) - Vector2.new(46.91, 0.11)).Magnitude < 0.01).toBe(true)
                -- its fill's round end sits on the share's point, moved too
                local tip = CrosshairRig.arcAt(n.Share) + NEW.ArcOffset
                t.expect((spot(part(n, "ArcFillEnd")) - tip).Magnitude < 0.01).toBe(true)
                close(n)
            end
        end)
""")),
    # :699-716 no hit ticks: on any box (the Rig's ticks are gone)
    ("replace", L(699, 716), T("""        t.it("draws no hit ticks on any box (the lines are the marker; 2026-10-28: the Rig's ticks are gone)", function()
            for _, style in { "New", "Rig" } do
                local b = bench("InkAK", style)
                run(b, 0.8)
                local ticks = false
                for _, kind in { "hit", "head", "kill" } do
                    b.Rig:Hit(b.Now, kind)
                    run(b, 0.4, nil, function()
                        ticks = ticks or anyShown(b, "Ticks")
                    end)
                end
                t.expect(style .. " " .. tostring(ticks)).toBe(style .. " false")
                t.expect(part(b, "Ticks1")).toBeNil() -- not even made
                close(b)
            end
        end)
""")),
    ("replace", L(898, 898), T("""    t.describe("GameplayScreen with NewCrossHair (\\"Classic\\" alone keeps the old reticle)", function()
""")),
    ("replace", L(924, 925), T("""            t.expect(root:FindFirstChild("Rifle1")).toBeNil() -- (2026-10-28) no per-class part is made
""")),
    # :929-949 the live template: NewCrossHair unless "Classic" (the per-class branch is gone)
    ("replace", L(929, 949), T("""            t.it("the live template draws NewCrossHair unless its Crosshair says \\"Classic\\" (no rig: the old reticle)", function()
                local screen = live:FindFirstChild("Screen")
                local crosshair = if screen ~= nil then screen:FindFirstChild("Crosshair") else nil
                local style = if crosshair ~= nil then crosshair:GetAttribute("CrosshairStyle") else nil
                local rig, gui, done = onTemplate(live)
                if style == "Classic" then
                    t.expect(rig).toBeNil()
                else
                    checkNew(rig, gui) -- "New" (FinalV2), "Rig" or none alike since 2026-10-28
                end
                done()
            end)
        else
            t.skip("the live template draws NewCrossHair unless its Crosshair says \\"Classic\\" (no GameplayHUDScreen template)", function() end)
""")),
]
