# D5 (2026-11-12): ServerStorage.Tests.Inventory.InventoryPages.spec (FinalInventory's): its tests were written for the
# 11-11 look (no CONTENTS) and keep running it through the switch (a beforeEach); the afterEach puts back the shipped
# value (now true); one new test: with CONTENTS on, a crate's CONTENTS lists the roll's odds rows (finalTiers).
PATH = "ServerStorage.Tests.Inventory.InventoryPages.spec"
HUNKS = [
    (
        """    local Pages = Motion.Pages

    t.afterEach(function()""",
        """    local Pages = Motion.Pages

    -- (2026-11-12, audit D5) the tests below were written for the 11-11 look (no CONTENTS on a crate): they run it
    -- through its switch; the D5 test turns CONTENTS on itself
    t.beforeEach(function()
        if Pages ~= nil then
            Pages.Contents = false
        end
    end)

    t.afterEach(function()""",
    ),
    (
        """            Pages.SelectPop = true
            Pages.Contents = false
        end""",
        """            Pages.SelectPop = true
            Pages.Contents = true -- (2026-11-12, audit D5) the shipped value (was false, 11-11)
        end""",
    ),
    (
        """            done(r)
        end)

        t.it("a boost shows its Desc first and USE x5 is five Uses, one per answer, paced after the 3rd", function()""",
        """            done(r)
        end)

        t.it("D5 (11-12): with CONTENTS on, a crate's CONTENTS lists the roll's odds per tier (finalTiers) and goes back", function()
            Pages.Contents = true
            local r = rig()
            ready(r, "big")
            t.expect(press(r, "Card_Crate:KoiCrate")).toBe(true)
            steps(r, 0.6)
            t.expect(I(r).Popup.ContentsShown).toBe(true)
            t.expect(press(r, "Contents")).toBe(true)
            steps(r, 0.8)
            local p = I(r).Popup
            t.expect(p.Contents).toBe(true)
            local tiers = Model.finalTiers("KoiCrate", {})
            t.expect(#p.Rows).toBe(#tiers)
            for j, row in tiers do
                t.expect(p.Rows[j].Tier).toBe(row.Label)
                t.expect(p.Rows[j].Chance).toBe(row.Text)
            end
            t.expect(press(r, "Contents")).toBe(true)
            steps(r, 0.6)
            t.expect(I(r).Popup.Contents).toBe(false)
            t.expect(I(r).Popup.Open).toBe(true)
            done(r)
        end)

        t.it("a boost shows its Desc first and USE x5 is five Uses, one per answer, paced after the 3rd", function()""",
    ),
]
