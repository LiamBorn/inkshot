import os, runpy
C = runpy.run_path(os.path.join(os.path.dirname(__file__), "_common.py"))
PATH = "ServerStorage.Tests.Quests.QuestToast.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

# The lead's call (10-28): fix the regression. UI.QuestCompletedScreen's CoverParts becomes the Final HUD's parts by role
# (clock -> Timer, scores -> PointsL / PointsR, roster -> Top10; the old list had no top-right counter, so no TagCounter);
# the old list is kept as its CoverPartsPreFinal attribute. The cover cases run on the live FinalV2 template.
EDITS = [
    ("replace", L(8, 8), L(8, 8) + T("""-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked V1 HUD is gone: the cover cases run on the live
-- Final template, whose clock (Timer), score splats (PointsL / PointsR) and top 10 (Top10) the banner covers now
-- (CoverParts; the list it had since the GameplayNew / Trythis HUDs is its CoverPartsPreFinal attribute).
""")),
    ("replace", C["V1_REQ"], ""),
    ("replace", "local source = if folder ~= nil then V1(folder:FindFirstChild(name)) else nil",
        "local source = if folder ~= nil then folder:FindFirstChild(name) else nil"),
    ("replace", T("""            -- the parts it covers are the HUD's team score bar and kill bar
            local hud = template("GameplayHUDScreen")
            t.expect(hud).never.toBeNil()
            local parts = QuestToast.resolve((hud :: any).Screen, gui:GetAttribute("CoverParts") :: string)
            t.expect(#parts).toBe(2)
            t.expect(parts[1].Name).toBe("TopBar")
            t.expect(parts[2].Name).toBe("Roster")
"""), T("""            -- the parts it covers are the HUD's clock, score splats and top 10 (the Final template's; 2026-10-28)
            local hud = template("GameplayHUDScreen")
            t.expect(hud).never.toBeNil()
            local parts = QuestToast.resolve((hud :: any).Screen, gui:GetAttribute("CoverParts") :: string)
            local names = {}
            for _, part in parts do
                table.insert(names, part.Name)
            end
            t.expect(names).toEqual({ "Timer", "PointsL", "PointsR", "Top10" })
""")),
    ("replace", 't.it("pops up, covers the score and kill bars, holds while the coins pour in, leaves and puts everything back", function()',
        't.it("pops up, covers the clock, the score splats and the top 10, holds while the coins pour in, leaves and puts everything back", function()'),
    ("replace", T("""            local topBar = hudRoot.Top.TopBar :: GuiObject
            local roster = hudRoot.Top.Roster :: GuiObject
"""), T("""            local covered = { hudRoot.Timer, hudRoot.PointsL, hudRoot.PointsR, hudRoot.Top10 } :: { GuiObject }
""")),
    ("replace", T("""            t.expect(seen.Covered).toBe(2)
            -- the score bar and the kill bar shrink away
            toast:Step(10 + T.CoverOut + 0.01)
            t.expect((topBar:FindFirstChild("QuestCover") :: UIScale).Scale).toBeLessThan(0.01)
            t.expect((roster:FindFirstChild("QuestCover") :: UIScale).Scale).toBeLessThan(0.01)
"""), T("""            t.expect(seen.Covered).toBe(4)
            -- the clock, the score splats and the top 10 shrink away
            toast:Step(10 + T.CoverOut + 0.01)
            for _, part in covered do
                t.expect((part:FindFirstChild("QuestCover") :: UIScale).Scale).toBeLessThan(0.01)
            end
""")),
    ("replace", T("""            t.expect(topBar:FindFirstChild("QuestCover")).toBeNil()
            t.expect(roster:FindFirstChild("QuestCover")).toBeNil()
"""), T("""            for _, part in covered do
                t.expect(part:FindFirstChild("QuestCover")).toBeNil()
            end
""")),
    ("replace", T("""            t.expect((hudRoot.Top.TopBar :: Instance):FindFirstChild("QuestCover")).toBeNil()
            -- a lobby banner"""), T("""            t.expect((hudRoot.Timer :: Instance):FindFirstChild("QuestCover")).toBeNil()
            -- a lobby banner""")),
    ("replace", T("""            t.expect(((hudRoot.Top.TopBar :: Instance):FindFirstChild("QuestCover") :: UIScale).Scale).toBeLessThan(0.01)
"""), T("""            t.expect(((hudRoot.Timer :: Instance):FindFirstChild("QuestCover") :: UIScale).Scale).toBeLessThan(0.01)
            t.expect(((hudRoot.Top10 :: Instance):FindFirstChild("QuestCover") :: UIScale).Scale).toBeLessThan(0.01)
""")),
    ("replace", T("""            t.expect(toast:Inspect().Showing).toBeNil()
            t.expect((hudRoot.Top.TopBar :: Instance):FindFirstChild("QuestCover")).toBeNil()
            t.expect(snapshot(gui :: ScreenGui)).toEqual(before)
"""), T("""            t.expect(toast:Inspect().Showing).toBeNil()
            t.expect((hudRoot.Timer :: Instance):FindFirstChild("QuestCover")).toBeNil()
            t.expect((hudRoot.Top10 :: Instance):FindFirstChild("QuestCover")).toBeNil()
            t.expect(snapshot(gui :: ScreenGui)).toEqual(before)
""")),
]
