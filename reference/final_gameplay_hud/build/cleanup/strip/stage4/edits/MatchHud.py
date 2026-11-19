# (stage 4, 2026-10-28) MatchHud: what died with GameplayHUDNew's non-Final designs. The HUDNew / Trythis CTF call-out
# (D20: GameplayHUDNew.flagLine -> HudCallouts:TeamCallout, reached only on a Layout = "GameplayHUDNew" template without
# Design = "Final"; any other template now shows the banner's toast, as before 10-16) and the Emote / Melee clicks (the
# HUDNew key rows were their last buttons). Notes: strip/stage4/NOTES.md.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def D(text):
    """A doc block: "»" = a tab."""
    return text.replace("»", "\t")


EDITS = [
    # the header's 10-19 hook list: the flag call-out it kept is gone now
    ("replace", D("""»    row only on a strip feed (Screen.KillFeed FeedStyle = "Strip"); the flag call-out stays as it is
"""), D("""»    row only on a strip feed (Screen.KillFeed FeedStyle = "Strip"); the flag call-out stays as it is ((2026-10-28, old
»    HUD cleanup stage 4) the HUDNew / Trythis call-out went with GameplayHUDNew.flagLine: the Final HUD's announcement
»    plate shows the flags, any other template the banner's toast)
""")),
    # gameplayNewActions' doc: Emote / Melee went
    ("replace", D("""»SpecialPressed, as Q / 4 / pad Y), Inspect / Reload the same way; Emote / Slide / Melee fire the input session's
»signals when InputConfig has them (else the controllers' own TryX / Toggle); Settings opens the menu; Score-Board
»(and the touch BOARD button, InputController.BoardToggled) toggles the leaderboard, Tab still holds it.
"""), D("""»SpecialPressed, as Q / 4 / pad Y), Inspect / Reload the same way; Slide fires the input session's signal when
»InputConfig has it (else the movement's TrySlide); Settings opens the menu; Score-Board (and the touch BOARD button,
»InputController.BoardToggled) toggles the leaderboard, Tab still holds it.
»(2026-10-28, old HUD cleanup stage 4) Emote and Melee went with the GameplayHUDNew key rows, their last buttons.
""")),
    # the Emote and Melee clicks
    ("replace", L(724, 731), ""),
    ("replace", L(740, 747), ""),
    # hudNewActions' doc and its Emote (InputController:PressEmote)
    ("replace", D("""»plus Grenade (a quick throw: G pressed, then released a frame later, as a tap of G) and Emote (InputController:PressEmote,
»which drops the flag while carrying it: the B key's own path).
"""), D("""»plus Grenade (a quick throw: G pressed, then released a frame later, as a tap of G). (2026-10-28, old HUD cleanup stage 4)
»its Emote (InputController:PressEmote) went with the GameplayHUDNew key rows.
""")),
    ("replace", L(780, 787), ""),
    # the HUDNew / Trythis flag call-out (D20)
    ("replace", L(2258, 2275), D("""»»-- (2026-10-21, FinalGameplayHUD N9) on the Final HUD a flag event is a line on the announcement plate (OnEvent,
»»-- above): no TeamCallout and no toast. (2026-10-28, old HUD cleanup stage 4) the HUDNew / Trythis call-out ("<Ink>
»»-- Took Your Flag!" in that team's ink: GameplayHUDNew.flagLine, D20) is gone: other templates show the banner's toast
""") + L(2260, 2263)),
]
