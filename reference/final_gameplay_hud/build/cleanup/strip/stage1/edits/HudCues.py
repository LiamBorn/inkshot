PATH = "ServerStorage.Tests.Hud.HudCues.spec"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    ("replace", L(458, 460), T("""            -- the V1 HUD's 7 + GameplayNew's 7 + (2026-10-16) GameplayHUDNew's Emote / Menu + (2026-10-19) Trythis's Settings /
            -- Grenade / Lobby hints; (2026-10-28, old HUD cleanup stage 1) less the GameplayNew-only caps and AbilityBar's Special
            t.expect(#HudKeycaps.Caps).toBe(13)
""")),
]
