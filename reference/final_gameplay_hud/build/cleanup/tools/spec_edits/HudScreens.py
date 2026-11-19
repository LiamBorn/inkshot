import os, runpy
C = runpy.run_path(os.path.join(os.path.dirname(__file__), "_common.py"))
PATH = "ServerStorage.Tests.Hud.HudScreens.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

GONE = [  # GameplayScreen cases that only drew the V1 HUD's parts (they fail on the live template)
    "ranks the top ten with avatars and puts the viewer at #16 in slot 10, in yellow",
    "puts the kill bar's faces and the slots' guns straight on their blob (no well fill or outline)",
    "shows mode, goal, scores (viewer's team left), the timer, ammo, health, slots and hints",
    "(2026-10-10, gun inspect) shows Inspect right under Settings and bumps its key cap when an inspect starts",
    "(2026-10-11) shows Lobby [L] right above Settings on keyboards and writes the row's state",
    "(2026-10-09) a point punches the team's whole score box with ink bursting behind it, not the other team's",
    "paints the score splats, their droplets and the kill-bar cards in team inks, never the glosses",
    "(2026-10-09) nothing wiggles: a kill punches its player's card, a point its box, both stay straight",
    "(2026-10-08) draws the weapon bar's guns as white sketches: the selected one white, the others faded",
    "has no killstreak meter; the ink and health fills keep their edges",
    "lists eliminations newest first (no headshot marks), and drops old ones",
    "draws every row complete: cause + skull, special pictograms, models, names from the event",
    "(2026-10-08) draws GameplayPolishing2.0 feed pills: names in team ink around the gun's white sketch",
    "(2026-10-09) keeps the HP number inside the health bar and the health colours vivid all the way down",
    "(2026-10-08) slides a new pill in from rest past the screen's edge, without a bounce; the others glide down",
    "(2026-10-16) the viewer's splat is a gold pill, the viewer splatted a red one; every other row the dark pill",
    "(2026-10-08) lists every gun on the plate: the one in hand white with the plate and its name, the others faded",
]

EDITS = [
    ("replace", L(7, 7), L(7, 7) + T("""-- (2026-10-28, reference/final_gameplay_hud/build/cleanup) the parked V1 HUD is gone: the GameplayScreen checks run on
-- the live template (Final); the ones that only drew V1 parts (top-10 kill bar, score boxes, key column, weapon plate,
-- health bar, pill feed) and the V1 AbilityBar went with it.
""")),
    ("replace", C["V1_REQ"], ""),
    ("replace", "local AbilityBar = require(MatchHudFolder.Screens.AbilityBar)\n", ""),
    ("replace", "local found = if folder ~= nil then V1(folder:FindFirstChild(name)) else nil", "local found = if folder ~= nil then folder:FindFirstChild(name) else nil"),
    ("replace", C["V1_LIVE"], C["LIVE"]),
] + [("drop_case", title) for title in GONE] + [
    ("drop_describe", "AbilityBar"),
    # retargeted: the live template is the GameplayHUDNew layout; the other layouts' half went with the parked HUDs
    ("replace", '(2026-10-16) on a GameplayHUDNew layout the feed keeps 5 pills for 8 s; other layouts keep theirs",',
        '(2026-10-16) on a GameplayHUDNew layout the feed keeps 5 pills for 8 s",'),
    ("replace", T("""            screen:Destroy()
            -- without the layout: 4 rows on a Redesign screen (else FeedModel's 5), FeedModel's 6 s
            local other = copy("GameplayHUDScreen", host) :: ScreenGui
            other:SetAttribute("Layout", nil)
            local before = GameplayScreen.new({ Gui = other, Store = world(3) })
            fill(before)
            before:Step(frame(1.1))
            t.expect(#before:Inspect().Feed).toBe(if other:GetAttribute("Redesign") == true then GameplayScreen.RedesignFeedRows else 5)
            before:Step(frame(7.05))
            t.expect(#before:Inspect().Feed).toBe(0)
            before:Destroy()
            host:Destroy()
"""), T("""            screen:Destroy()
            host:Destroy()
""")),
]
