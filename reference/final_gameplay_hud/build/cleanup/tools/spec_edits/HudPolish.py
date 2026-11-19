import os, runpy
C = runpy.run_path(os.path.join(os.path.dirname(__file__), "_common.py"))
PATH = "ServerStorage.Tests.Hud.HudPolish.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    # header: the V1 template these checks were written for is gone
    ("replace", L(6, 6), L(6, 6) + T("""-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked V1 HUD is gone: the checks run on the live
-- template; the cases that only drew V1 parts (ring countdown, time call-outs, special pill, V1 damage arrow size,
-- the map card's keys, the HealthBar hit effect, the polish layout) went with it.
""")),
    # V1-only cases (they failed on the live template: V1 parts or V1 looks)
    ("drop_case", "counts the last ten seconds down in the ring, green, red from 3, gone at 0 or in overtime"),
    ("drop_case", "calls out 1 minute and 30 seconds left once each as the clock crosses them"),
    ("drop_case", "prompts the ready special with the device's key, queues notes, fits the pill to the words"),
    ("drop_case", "gives the banner's slot to the 1 minute / 30 seconds call-out; banner lines wait behind it"),
    ("drop_describe", "DamageArcs with the designer's arrow"),
    ("drop_case", "hides the driven parts, keys the map card per device and moves the touch parts"),
    ("drop_case", "gives the player's health bar the enemy bars' hit effect: the near-white lost part and the edge line"),
    ("drop_case", "lays the new parts out clear of the HUD and of each other on a 1920 x 1080 screen"),
    # retargeted: the live template's gooey border has 17 tinted tiles + 17 white shines (the V1 one had 8 + 8)
    ("replace", T("""            t.expect(tinted).toBe(8)
            t.expect(shines).toBe(8)
"""), T("""            t.expect(tinted).toBe(17) -- (2026-10-28) the live template's border (the parked V1 one had 8 + 8)
            t.expect(shines).toBe(17)
""")),
    # retargeted: no HealthBar on the live HUD (its HP bar is Player); EnemyBars keeps that shading as HEALTH_SHADE
    ("replace", L(1394, 1398), T("""            -- (2026-10-28, old HUD cleanup) the V1 HealthBar.Fill whose shading the team bars copy (EnemyBars.HEALTH_SHADE) is
            -- gone with the parked V1 HUD; the live HUD's HP bar is Player, so only the fill's colour is checked here
""")),
    ("replace", T("""                    local fill = billboard:FindFirstChild("Fill", true) :: GuiObject
                    local gradient = fill:FindFirstChildOfClass("UIGradient")
                    if gradient ~= nil and playerShade ~= nil then
                        local mine, theirs = gradient.Color.Keypoints, playerShade.Color.Keypoints
                        t.expect(#mine).toBe(#theirs)
                        for index, keypoint in theirs do
                            t.expect(mine[index].Time).toBeCloseTo(keypoint.Time, 1e-3)
                            t.expect(mine[index].Value:ToHex()).toBe(keypoint.Value:ToHex())
                        end
                    end
"""), T("""                    local fill = billboard:FindFirstChild("Fill", true) :: GuiObject
""")),
    ("replace", C["V1_REQ"], ""),
    ("replace", C["V1_LIVE"], C["LIVE"]),
]
