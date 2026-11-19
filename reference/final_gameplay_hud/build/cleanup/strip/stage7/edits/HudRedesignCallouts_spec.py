# (stage 7, 2026-10-29) Tests.Hud.HudRedesignCallouts.spec: HudCallouts draws only today's countdown and call-out.
# The RingTint case's second half no longer expects an old look for RingTint = false (that countdown now stays hidden
# and holds no spot); + 2 cases: the live template's bind makes no red gradient / pill shine / slime blob any more, and
# an older template (a Label call-out, no ring tint, no Redesign) binds with its kill banner, pill, countdown and
# call-out hidden, making nothing. 7 -> 9 cases. The damage arc and points feed cases are untouched (the points feed
# case is the CombatText session's to change). Notes: strip/stage7/NOTES.md.
PATH = "ServerStorage.Tests.Hud.HudRedesignCallouts.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

OLDER_TEMPLATES = T("""
    t.describe("(2026-10-29) what a template binds (old HUD cleanup stage 7)", function()
        -- (2026-10-29, old HUD cleanup stage 7) the live template: the bind makes today's parts only. The 10-11 redesign's
        -- red number gradient and pill shine and the 10-16 team call-out's slime blob were made here too (never shown on
        -- the Final template); they went with their looks
        itNew("(2026-10-29) on the live template the bind makes no red gradient, pill shine or slime blob, only today's parts", function()
            local host = Instance.new("Folder")
            local _, root = newCopy(host)
            local had: { [Instance]: boolean } = {}
            for _, part in root:GetDescendants() do
                had[part] = true
            end
            local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
            local made: { string } = {}
            for _, part in root:GetDescendants() do
                if not had[part] then
                    table.insert(made, part.Name)
                end
            end
            t.expect(table.find(made, "CountdownBurst")).never.toBeNil() -- today's countdown: its burst ring
            for _, name in { "RedGradient", "HudShine", "Blob" } do
                t.expect(table.find(made, name)).toBeNil()
            end
            for _, name in { "KillBanner", "SpecialPrompt" } do
                t.expect((root:FindFirstChild(name) :: GuiObject).Visible).toBe(false)
            end
            callouts:Destroy()
            host:Destroy()
        end)

        -- (2026-10-29, old HUD cleanup stage 7) the old templates are .rbxm backups now (build/cleanup/backup/templates); one
        -- revived for a rollback still binds without an error and shows nothing half-drawn: a copy of the live template made
        -- to look like the 10-11 redesign / pre-redesign ones (no Design, Layout or Redesign; a Label in the call-out, so no
        -- ring tint and no one-line call-out), every part authored visible. Nothing draws its parts any more
        itNew("(2026-10-29) an older template (a Label call-out, no ring tint, no Redesign) binds: kill banner, pill, countdown and call-out stay hidden; nothing is made", function()
            local host = Instance.new("Folder")
            local gui = ScreenCloner.CloneScreen(newTemplate :: ScreenGui, host)
            for _, name in { "Design", "Layout", "Redesign" } do
                gui:SetAttribute(name, nil)
            end
            local root = gui:FindFirstChild("Screen") :: Instance
            local callout = root:FindFirstChild("Callout") :: GuiObject
            local label = Instance.new("TextLabel")
            label.Name = "Label"
            label.Parent = callout
            local parts: { GuiObject } = {}
            for _, name in { "KillBanner", "Countdown", "Callout", "SpecialPrompt" } do
                local part = root:FindFirstChild(name) :: GuiObject
                part.Visible = true
                table.insert(parts, part)
            end
            local made = #root:GetDescendants()
            UiFx.Configure({ ReducedMotion = false })
            local callouts = HudCallouts.new(root) :: HudCallouts.HudCallouts
            t.expect(callouts).never.toBeNil()
            t.expect(callouts:HasCallout()).toBe(false) -- MatchHud's toast line says "1 MINUTE LEFT!" instead
            t.expect(callouts:HasPrompt()).toBe(false) -- and shows the notifications
            local seen = callouts:Inspect()
            t.expect(seen.CountdownLook).toBeNil()
            t.expect(seen.CalloutLook).toBeNil()
            t.expect(seen.Final).toBeNil()
            callouts:Banner("Double Splat", "Chain", 1)
            callouts:Notify("GO!", 1, 2.6)
            callouts:TimeCallout(60, 1)
            callouts:QuestComplete({ Key = "q", Text = "Win 3 rounds", Amount = 500, Kind = "Coins" }, 1)
            for step = 0, 40 do
                callouts:Step(at(1 + step * 0.25), state({ Remaining = 11 - step * 0.25, SpecialReady = step > 2 }))
                for _, part in parts do
                    t.expect(part.Visible).toBe(false)
                end
            end
            seen = callouts:Inspect()
            t.expect(seen.Countdown).toBeNil()
            t.expect(seen.Callout).toBeNil()
            t.expect(seen.Quest).toBeNil()
            t.expect(#root:GetDescendants()).toBe(made) -- no burst ring, quest labels, droplet layer or scales made
            t.expect(root:GetAttribute("SpotCallout")).toBeNil()
            t.expect(root:GetAttribute("AnnounceStackInbox")).toBeNil()
            callouts:Destroy()
            t.expect(#root:GetDescendants()).toBe(made)
            host:Destroy()
        end)
    end)
""")

EDITS = [
    ("replace", L(21, 22), L(21, 21) + T("""-- (2026-10-29, old HUD cleanup stage 7: build/cleanup/strip/stage7/NOTES.md) HudCallouts draws only today's countdown
-- and call-out: RingTint = false now means no countdown at all (the old look went); + 2 cases: the live template's
-- bind makes no red gradient / pill shine / slime blob, and an older template (a Label call-out, no ring tint, no
-- Redesign) binds with every part hidden.
""") + L(22, 22)),
    ("replace", L(205, 205), T("""        itNew("Countdown.RingTint picks the ring's colour; (2026-10-29) RingTint = false: no countdown at all, it stays hidden", function()
""")),
    ("replace", L(216, 222), L(216, 217) + T("""            otherCountdown.Visible = true -- (as an old template may have it authored)
""") + L(218, 220) + T("""            -- (2026-10-29, old HUD cleanup stage 7) the old look went: nothing draws it; it stays hidden and holds no spot
            for _, left in { 9.9, 5.5, 2.5, 0 } do
                old:Step(at(12 - left), state({ Remaining = left }))
                t.expect(otherCountdown.Visible).toBe(false)
                t.expect(old:Inspect().Countdown).toBeNil()
            end
            t.expect(other:GetAttribute("SpotCountdown")).toBe(false)
""") + L(221, 222)),
    ("replace", L(236, 239), L(236, 237) + OLDER_TEMPLATES + L(238, 239)),
]
