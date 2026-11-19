import os
PATH = "ServerStorage.Tests.Hud.GameplayHUDCards.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    ("replace", L(7, 7), L(7, 7) + T("""    (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked TrythisCards / TrythisPlates templates are gone:
    the card template is the live one (its GunSlots says SlotStyle = "Cards"); the rollback-binds-plates check went with
    them, and the name's look is checked against the plate row's look kept as constants (PLATE_NAME_LOOK).
""")),
    ("replace", L(92, 97), ""),
    ("replace", L(107, 123), T("""-- the card template: the live one while its GunSlots says SlotStyle = "Cards" (no parked card / plate templates since
-- the 2026-10-28 cleanup)
local function cardTemplate(): ScreenGui?
    local live = liveHud()
    if live ~= nil and slotStyle(live) == "Cards" then
        return live
    end
    return nil
end
""")),
    ("replace", '; GameplayHUDNew binds none on the plate template", function()', '", function()'),
    ("replace", 'local NO_RIG = "no card template (live GameplayHUDScreen with GunSlots.SlotStyle = Cards, or Drafts.GameplayHUDScreen_TrythisCards) or no MatchHud.Screens.GameplayHUDNew.Cards"',
        'local NO_RIG = "no card template (the live GameplayHUDScreen with GunSlots.SlotStyle = Cards) or no MatchHud.Screens.GameplayHUDNew.Cards"'),
    # the plate row's name look, kept as constants (the lead, 10-28: keep the check; the plate template is gone)
    ("replace", L(468, 489), L(468, 489) + open(os.path.join(os.path.dirname(__file__), "_plate_name_look.lua")).read() + "\n"),
    ("replace", T("""            -- the parked plate row (the rollback) keeps its plates
            local plates = plateTemplate()
            if plates ~= nil then
                local p = hudRig(plates)
                if p ~= nil and p.Hud ~= nil then
                    stepHud(p, 5)
                    t.expect(p.Hud:Inspect().SlotStyle).toBe("Plates")
                    t.expect(p.Hud:Inspect().Slots.Style).toBeNil()
                    p.Done()
                end
            end
"""), ""),
    ("replace", T("""            local r = rig(entryOf({ "InkAK", "InkPistol", "InkGrenade" }))
            local plates = plateTemplate()
            local source = cardTemplate()
"""), T("""            local r = rig(entryOf({ "InkAK", "InkPistol", "InkGrenade" }))
            local source = cardTemplate()
""")),
    ("replace", T("""            if plates == nil then
                t.fail("no plate template to compare the name with (live GameplayHUDScreen without SlotStyle, or Drafts.GameplayHUDScreen_TrythisPlates)")
                return
            end
            local oldName = find(plates, "Screen.GunSlots.WeaponName") :: GuiObject
            local diff = lookDiff(lookOf(name), lookOf(oldName))
            t.expect(table.concat(diff, "; ", 1, math.min(#diff, 8))).toBe("")
            local _, size = HudGeometry.solve(name, Vector2.new(1920, 1080))
            local _, oldSize = HudGeometry.solve(oldName, Vector2.new(1920, 1080))
            t.expect(size).toBeCloseTo(oldSize, 0.5) -- its own px size
"""), T("""            -- (2026-10-28) against the plate row's look and size, kept as constants (PLATE_NAME_LOOK / PLATE_NAME_SIZE)
            local diff = lookDiff(lookOf(name), PLATE_NAME_LOOK)
            t.expect(table.concat(diff, "; ", 1, math.min(#diff, 8))).toBe("")
            local _, size = HudGeometry.solve(name, Vector2.new(1920, 1080))
            t.expect(size).toBeCloseTo(PLATE_NAME_SIZE, 0.5) -- its own px size
""")),
]
