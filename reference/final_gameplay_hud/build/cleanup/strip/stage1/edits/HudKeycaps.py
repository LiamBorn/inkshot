PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud.HudKeycaps"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])

EDITS = [
    ("replace", L(9, 9), L(9, 9).replace("AbilityBar's key text and HudMotion's poses", "and HudMotion's poses")),
    # the Special cap was the V1 AbilityBar's (its key text); AbilityBar is gone (stage 1, 2026-10-28)
    ("replace", L(18, 18), ""),
    ("replace", L(78, 86), T("""    -- (2026-10-14, GameplayNew) the Figma HUD's caps. (2026-10-28, old HUD cleanup stage 1) its own caps went with the
    -- GameplayNew binder (and the V1 Special cap with the AbilityBar); these two are the Trythis key hints' Leaderboard and
    -- GameplayHUDNew's Melee row
    table.freeze({ Action = "Scoreboard", Path = "KeyBar.BoardBtn.Keycap" }),
    table.freeze({ Action = "Melee", Path = "KeyBar.MeleeBtn.Keycap" }),
""")),
    ("replace", L(101, 104), T("""    -- (2026-10-14, GameplayNew) until InputConfig binds them (the input session's Emote / Melee; Slide's cap went in stage 1)
    Emote = { Enum.KeyCode.B },
    Melee = { Enum.KeyCode.F },
""")),
]
