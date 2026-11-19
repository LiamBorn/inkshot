# (stage 7, 2026-10-29) Tests.Hud.FinalAnnounce.spec: its two HudCallouts describes follow the strip (HudCallouts lost
# its own kill banner, the notification pill, :TeamCallout and specialText). "HudCallouts on a Final template": the pill
# / team call-out / banner-drawing checks become "no kill-banner line without a stack" (3 cases retargeted, 1 line in the
# 4th); "HudCallouts without Design = Final": the pill / team call-out / streak banner case becomes "today's countdown and
# call-out, no pill, notifications or kill-banner line". Every Announce case and "Announce with HudCallouts on a Final
# template" are untouched. 5 HudCallouts cases -> 5 (4 renamed). Notes: strip/stage7/NOTES.md.
PATH = "ServerStorage.Tests.Hud.FinalAnnounce.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

FINAL_FIRST = T("""        it("shows no special pill; notifications become call-outs; (2026-10-29) no kill-banner line without a stack", function()
            UiFx.Configure({ ReducedMotion = false })
            local host = Instance.new("Folder")
            local _, root = copy(host, true)
            local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
            t.expect(callouts:Inspect().Final).toBe(true)
            t.expect(callouts:HasPrompt()).toBe(true)
            callouts:Step({ Now = 1, Dt = 1 / 60 }, state())
            callouts:Step({ Now = 2, Dt = 1 / 60 }, state({ SpecialReady = true }))
            callouts:Step({ Now = 2.5, Dt = 1 / 60 }, state({ SpecialReady = true }))
            t.expect(callouts:Inspect().Callout).toBeNil() -- the special becoming ready shows nothing here (lane B's)
            local prompt = root:FindFirstChild("SpecialPrompt")
            t.expect(prompt == nil or not (prompt :: GuiObject).Visible).toBe(true)
            -- GO!: the call-out, Rest alone
            callouts:Notify("GO!", 3, 2.6)
            callouts:Step({ Now = 3.1, Dt = 1 / 60 }, state({ SpecialReady = true }))
            t.expect(callouts:Inspect().Callout).toBe("GO!")
            t.expect(root:GetAttribute("SpotCallout")).toBe(true)
            -- the special's own prompt (priority 2) is lane B's: GO! stays
            callouts:Notify("Special Ability! Press X", 3.2, 3.2, 2)
            callouts:Step({ Now = 3.3, Dt = 1 / 60 }, state({ SpecialReady = true }))
            t.expect(callouts:Inspect().Callout).toBe("GO!")
            -- (2026-10-29, old HUD cleanup stage 7) the viewer's streak line is the plate's (D10); without a stack bound no
            -- kill-banner line shows anywhere (HudCallouts draws none of its own): the KillBanner stays hidden
            callouts:Step({ Now = 7, Dt = 1 / 60 }, state({ SpecialReady = true }))
            t.expect(callouts:Inspect().Callout).toBeNil()
            callouts:Banner("Splat Streak x5", "Streak", 8)
            callouts:Banner("Double Splat", "Chain", 8)
            callouts:Step({ Now = 8.1, Dt = 1 / 60 }, state({ SpecialReady = true }))
            t.expect(root:GetAttribute("AnnounceStackInbox")).toBeNil()
            t.expect(root:GetAttribute("SpotBanner")).toBe(false)
            t.expect((root:FindFirstChild("KillBanner") :: GuiObject).Visible).toBe(false)
            callouts:Destroy()
            host:Destroy()
        end)
""")

SPOT_HEAD = T("""        it("shares the spot with the plate: a call-out waits for a flag plate, the ring waits", function()
            UiFx.Configure({ ReducedMotion = false })
            local host = Instance.new("Folder")
            local _, root = copy(host, true)
            local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
            callouts:Step({ Now = 1, Dt = 1 / 60 }, state())
            -- a flag plate is up ((2026-10-29) the kill-banner lines that waited / gave way here are the stack's now)
            root:SetAttribute("SpotPlate", true)
            root:SetAttribute("SpotPlateFlag", true)
            callouts:Step({ Now = 5.7, Dt = 1 / 60 }, state())
""")

HAND_OFF_TAIL = T("""            -- (2026-10-29, old HUD cleanup stage 7) without a stack no line shows: nothing is appended, the KillBanner stays hidden
            root:SetAttribute("AnnounceStack", nil)
            callouts:Banner("Shutdown", "Shutdown", 3)
            callouts:Step({ Now = 3.1, Dt = 1 / 60 }, state())
            t.expect(root:GetAttribute("AnnounceStackInbox")).toBe("Chain\\t2.000\\tDouble Splat\\nRevenge\\t2.000\\tRevenge")
            t.expect(root:GetAttribute("SpotBanner")).toBe(false)
            t.expect((root:FindFirstChild("KillBanner") :: GuiObject).Visible).toBe(false)
""")

NOT_FINAL = T("""    t.describe("HudCallouts without Design = Final", function()
        it("(2026-10-29) draws today's countdown and call-out; no pill, notifications or kill-banner line (HasPrompt false: MatchHud's toast line)", function()
            UiFx.Configure({ ReducedMotion = false })
            local host = Instance.new("Folder")
            local _, root = copy(host, false)
            local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
            t.expect(callouts:Inspect().Final).toBeNil()
            t.expect(callouts:HasCallout()).toBe(true)
            t.expect(callouts:HasPrompt()).toBe(false) -- MatchHud keeps the notifications on its toast line
            callouts:Step({ Now = 1, Dt = 1 / 60 }, state())
            callouts:Step({ Now = 2, Dt = 1 / 60 }, state({ SpecialReady = true }))
            callouts:Notify("GO!", 2, 2.6)
            callouts:Banner("Double Splat", "Chain", 2)
            callouts:Banner("Splat Streak x5", "Streak", 2)
            callouts:Step({ Now = 2.1, Dt = 1 / 60 }, state({ SpecialReady = true }))
            t.expect(callouts:Inspect().Callout).toBeNil()
            for _, name in { "SpecialPrompt", "KillBanner" } do
                local part = root:FindFirstChild(name)
                t.expect(part == nil or not (part :: GuiObject).Visible).toBe(true)
            end
            t.expect(root:GetAttribute("AnnounceStackInbox")).toBeNil()
            -- the time call-out and the countdown draw as on Final (without the shared spot)
            callouts:TimeCallout(60, 3)
            callouts:Step({ Now = 3.1, Dt = 1 / 60 }, state())
            t.expect(callouts:Inspect().Callout).toBe("1 Minute Left!")
            callouts:Step({ Now = 8, Dt = 1 / 60 }, state({ Remaining = 9.5 }))
            t.expect(callouts:Inspect().Countdown).toBe("10")
            t.expect(root:GetAttribute("SpotCallout")).toBeNil()
            t.expect(root:GetAttribute("SpotCountdown")).toBeNil()
            callouts:Destroy()
            host:Destroy()
        end)
    end)
""")

EDITS = [
    ("replace", L(14, 15), L(14, 14) + T("""-- (2026-10-29, old HUD cleanup stage 7: build/cleanup/strip/stage7/NOTES.md) HudCallouts lost its own kill banner, the
-- notification pill and the team call-out: without a stack its banner lines show nowhere, and the copy without "Final"
-- draws the countdown and the call-out but no pill, notification or kill-banner line.
""") + L(15, 15)),
    ("replace", L(1174, 1211), FINAL_FIRST),
    ("replace", L(1213, 1232), SPOT_HEAD),
    ("replace", L(1263, 1263), T("""        it("hands its kill-banner lines to the announcement stack when one is bound (AnnounceStack); (2026-10-29) drops them without", function()
""")),
    ("replace", L(1275, 1283), L(1277, 1278) + HAND_OFF_TAIL),
    ("replace", L(1308, 1308), T("""            t.expect(root:GetAttribute("SpotBanner")).toBe(false) -- HudCallouts shows none: it handed the line over
""")),
    ("replace", L(1457, 1476), NOT_FINAL),
]
