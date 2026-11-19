# (stage 8b, 2026-10-29) MatchHud: GameplayScreen's options.SwitchSlot / options.Lobby (only GameplayScreen's own loadout
# slots and "Lobby [L]" row clicked them: neither exists on FinalV2), the per-frame gameplay:SetLobby call (GameplayScreen
# wrote it on its Controls.LobbyKey row only), the BombEvent hook with its pure test MatchHud.grenadeThrown (it fed
# GameplayScreen:OnGrenade, gone since stage 8a) and the stale comments about these (stage 8a's MatchHud "Optional hunks"
# included). The toast stays byte for byte (the user, 2026-10-29: "Keep it": gameplay:SetToast and self._toast). The
# CombatTextScreen wiring stays byte for byte (stage 4's rule: strip/stage8b/MatchHud.diff). MatchHud._switchSlot and
# :PressLobby stay: the Final HUD's gun cards and L hint reach them through hudNewActions (Slot / Lobby), L through
# _hookLobbyKey. Notes: strip/stage8b/NOTES.md.
PATH = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.MatchHud"
B = before(PATH)
L = lambda a, b: "".join(B[a - 1:b])


def D(text):
    """New text: "⇥" = a tab (the file has no "⇥")."""
    return text.replace("⇥", "\t")


HUNKS = []


def cut(a, b, first, last, new=""):
    """Before lines a..b (1-based, inclusive) become `new`; their first / last lines must start with `first` / `last`
    ("" = that line must be blank)."""
    for n, want in ((a, first), (b, last)):
        line = B[n - 1]
        ok = line == "\n" if want == "" else line.startswith(want)
        if not ok:
            raise SystemExit("MatchHud.py: line %d is %r, expected %r" % (n, line[:90], want or "(blank)"))
    HUNKS.append((a, b, D(new)))


def csum(data):
    h = 0
    for x in data:
        h = (h * 31 + x) % 4294967296
    return h


_raw = "".join(B).encode("utf-8")
if len(B) != 3381 or len(_raw) != 148374 or csum(_raw) != 2521374069 or "⇥" in "".join(B):
    raise SystemExit("MatchHud.py: not the 148,374-byte before copy (%d lines, %d bytes)" % (len(B), len(_raw)))

# ---- header ---------------------------------------------------------------------------------------------------------
cut(70, 77, "\t(2026-10-10, gun inspect) options.Weapon's InspectChanged", "\t(Models/LobbyLeave). Ok: the rotation takes the player", """\
⇥(2026-10-10, gun inspect) options.Weapon's InspectChanged (WeaponController) tells GameplayScreen when the local
⇥player's inspect starts or ends (:_hookInspect -> GameplayScreen:SetInspecting: the crosshair gets no squid tilt
⇥meanwhile; (2026-10-29, old HUD cleanup stage 8b) the "Inspect [V]" key cap it also bumped went with the Controls
⇥column).
⇥(2026-10-11, user request: "a Lobby button right above Settings ... to teleport to the lobby") The Lobby key: L
⇥(keyboard, read from UserInputService like Tab) or a click on the HUD's Lobby hint while the round HUD shows (not
⇥under the open map) sends RequestLeaveMatch at once (QUIT MATCH; (2026-10-11, user request: "should be instant once
⇥u pressed ... not to double click it") one press, no "Leave?" confirm; MatchService refuses it "InCombat" right after
⇥a hit, the rotation policy's QuitCombatLock); the Notify LeftMatch answer goes to the row's model (Models/LobbyLeave),
⇥which the Final HUD's L hint shows (GameplayHUDNew's LobbyText / LobbyTone). (2026-10-29, old HUD cleanup stage 8b)
⇥GameplayScreen's own "Lobby [L]" row went with the Controls column, and with it gameplay:SetLobby and options.Lobby.
⇥Ok: the rotation takes the player to the lobby (Deployed = false), where SPAWN deploys them again.
""")
cut(91, 91, "\t    (CombatantEliminated), OnGrenade when BombEvent \"Thrown\" is the viewer's", "\t    (CombatantEliminated)", """\
⇥    (CombatantEliminated); (2026-10-29, old HUD cleanup) OnGrenade (stage 8a) and its BombEvent hook (8b) went
""")
cut(100, 101, "\t    store changes) and a CTF flag banner", "\t    row only on a strip feed (Screen.KillFeed FeedStyle = \"Strip\");", """\
⇥    store changes) and a CTF flag banner (Notify "Banner", Data.Id Flag*) go to GameplayScreen:OnFeedEvent, which adds a
⇥    row on the strip feed (every KillFeed since 2026-10-29); the flag call-out stays as it is ((2026-10-28, old
""")
cut(107, 107, "\t  * GameplayHUDNew:Step's info also carries LobbyText / LobbyTone", "\t  * GameplayHUDNew:Step's info", """\
⇥  * GameplayHUDNew:Step's info also carries LobbyText / LobbyTone (LobbyLeave.label: the L hint's state; (2026-10-29,
⇥    old HUD cleanup stage 8b) GameplayScreen:SetLobby, which got the same pair for its own row, went)
""")
cut(139, 139, "\t  (2026-10-11) :PressLobby() -> boolean (L / the row's click; DevBridge)", "\t  (2026-10-11) :PressLobby()", """\
⇥  (2026-10-11) :PressLobby() -> boolean (L / the Lobby hint's click; DevBridge)
""")
cut(311, 311, "\tHooks: { any }, -- LocalShot / BombEvent connections", "\tHooks: ", """\
⇥Hooks: { any }, -- the LocalShot connection ((2026-10-29, old HUD cleanup stage 8b) the BombEvent one went)
""")
cut(362, 362, "\t_lobbyLeave: LobbyLeave.Model, -- (2026-10-11) the \"Lobby [L]\" row:", "\t_lobbyLeave: ", """\
⇥_lobbyLeave: LobbyLeave.Model, -- (2026-10-11) the Lobby key (L / the HUD's L hint): the request, the server's answer
""")
cut(420, 421, "\twhen the bound screen has Redesign and its GameplayScreen has the method (OnShot / OnHit / OnSplat / OnGrenade:", "\ttoday's GameplayScreen has none, so nothing happens).", """\
⇥when the bound screen has Redesign and its GameplayScreen has the method (OnShot / OnHit / OnSplat; (2026-10-29, old
⇥HUD cleanup) OnGrenade and its BombEvent hook went). Errors are counted like a screen's (5, then that hook stops).
""")

# ---- the GameplayHUDScreen's bind: GameplayScreen's options -----------------------------------------------------------
cut(826, 828, "\t\t\tSwitchSlot = function(slot: number)", "\t\t\tend,")
cut(849, 852, "\t\t\t-- (2026-10-11) a click on the \"Lobby [L]\" row", "\t\t\tend,", """\
⇥⇥⇥-- (2026-10-29, old HUD cleanup stage 8b) SwitchSlot / Lobby went with GameplayScreen's loadout slots and
⇥⇥⇥-- "Lobby [L]" row (the Final HUD's gun cards and L hint click hudNewActions: Slot -> :_switchSlot, Lobby ->
⇥⇥⇥-- :PressLobby)
""")

# ---- the inspect / Lobby key hooks, the feedback hooks ---------------------------------------------------------------
cut(1257, 1258, "\t(2026-10-10, gun inspect) The local player's gun inspect (WeaponController.InspectChanged:", "\trestarts, false when it ends) bumps", """\
⇥(2026-10-10, gun inspect) The local player's gun inspect (WeaponController.InspectChanged: true when one starts or
⇥restarts, false when it ends) goes to GameplayScreen:SetInspecting (no squid tilt on the crosshair meanwhile;
⇥(2026-10-29, old HUD cleanup stage 8b) the "Inspect [V]" key cap it also bumped went with the Controls column).
""")
cut(1283, 1285, "\t(2026-10-11, user request) L presses the \"Lobby [L]\" row.", "\t(Roblox chat, the admin bar) or when a GUI took the key.", """\
⇥(2026-10-11, user request) L presses the Lobby key (the HUD's L hint). Read straight from UserInputService, like
⇥Tab: a keyboard-only InputConfig action breaks the Glyphs and CrossPlatform/Coverage specs. Not while a TextBox has
⇥focus (Roblox chat, the admin bar) or when a GUI took the key.
""")
cut(1350, 1354, "-- (2026-10-11, HUD redesign) A BombEvent is the viewer's grenade leaving the hand (pure)", "")  # grenadeThrown (+ blank)
cut(1437, 1444, "\t(2026-10-11, HUD redesign) The viewer's own shots and grenade throws", "\tNet, hooks nothing.", """\
⇥(2026-10-11, HUD redesign) The viewer's own shots for the redesigned HUD's full-speed feedback (hudFeedback checks the
⇥Redesign screen and the method):
⇥  WeaponController.LocalShot (every predicted shot, the frame the trigger fires it; always the local player's, so a
⇥  preview's HUD kicks too)                                                    -> GameplayScreen:OnShot(now)
⇥Hits (CombatFeedback) and splats (CombatantEliminated) come through _onEvent. A controller without the signal hooks
⇥nothing. (2026-10-29, old HUD cleanup stage 8b) the BombEvent hook (the viewer's grenade throw -> :OnGrenade, the V1
⇥Grenade key's punch) and its pure test (MatchHud.grenadeThrown) went: :OnGrenade went in stage 8a, so it fed nothing.
""")
cut(1462, 1474, "\tlocal net = self._options.Net", "\tend")
cut(1478, 1482, "\t(2026-10-11) A press of the \"Lobby [L]\" row (L or a click):", "\tReturns whether the press counted.", """\
⇥(2026-10-11) A press of the Lobby key (L, or a click on the HUD's Lobby hint; GameplayScreen's "Lobby [L]" row until
⇥2026-10-29): only while the round HUD shows and the stage map is closed. (2026-10-11, user request: "should be
⇥instant once u pressed ... not to double click it") One press sends RequestLeaveMatch { MatchId } (live only; a
⇥preview just shows the states): no confirm step. A press while a request is out does nothing; one the row's model
⇥turns down itself (no running match, the rate budget spent) plays the error sound. Returns whether the press counted.
""")

# ---- Step, Inspect ----------------------------------------------------------------------------------------------------
cut(2909, 2909, "\t\t\tgameplay:SetLobby(LobbyLeave.label(leave))", "\t\t\tgameplay:SetLobby(")
cut(2922, 2922, "\t\t\t-- (2026-10-19, Trythis key hints) the Lobby row's state, the pair GameplayScreen:SetLobby gets:", "\t\t\t-- (2026-10-19, Trythis key hints)", """\
⇥⇥⇥-- (2026-10-19, Trythis key hints) the Lobby key's state (its model's label and tone): the L hint shakes red
""")

# ---- checks, then the edits (each `old` is the exact before text of its range, unique in the file) --------------------
HUNKS.sort()
for (a1, b1, _), (a2, _b2, _n) in zip(HUNKS, HUNKS[1:]):
    if a2 <= b1:
        raise SystemExit("MatchHud.py: hunks %d-%d and %d overlap" % (a1, b1, a2))
SOURCE = "".join(B)
EDITS = []
for a, b, new in HUNKS:
    old = L(a, b)
    if SOURCE.count(old) != 1:
        raise SystemExit("MatchHud.py: lines %d-%d are not unique (%d)" % (a, b, SOURCE.count(old)))
    EDITS.append(("replace", old, new))
