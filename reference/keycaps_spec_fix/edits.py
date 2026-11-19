# Exact-string edits for ServerStorage.Tests.InputCamera["KeyBindsRuntime.spec"] (2026-11-06).
# Each OLD must occur exactly once in the current text. Run: python3 -I edits.py  (writes after/KeyBindsRuntime.spec.lua)
import json, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
T = "\t"
EDITS = [
    (
        "-- Glyphs, MatchHud.KeyHints (Scoreboard / Board / Lobby too) and HudKeycaps. Every test puts the shipped keys back.\n",
        "-- Glyphs, MatchHud.KeyHints (Scoreboard / Board / Lobby too) and HudKeycaps. Every test puts the shipped keys back.\n"
        "-- (2026-11-06, reference/keycaps_spec_fix) The HudKeycaps case follows the Grenade cap (SubWeapon): the HUD's only Reload\n"
        "-- cap (GameplayNew's KeyBar.ReloadBtn) went with that template in the 2026-10-28 old-HUD cleanup (stage 1).\n",
    ),
    (
        T*3 + 't.expect(HudKeycaps.keysFor("Reload")).toEqual({ Enum.KeyCode.R, Enum.KeyCode.ButtonX })\n',
        T*3 + "-- (2026-11-06) an action InputConfig binds (G, pad B) whose cap the live HUD has: KeyBar.GrenadeBtn.Keycap\n"
        + T*3 + 't.expect(HudKeycaps.keysFor("SubWeapon")).toEqual({ Enum.KeyCode.G, Enum.KeyCode.ButtonB })\n',
    ),
    (
        T*3 + 't.expect(manualKeys[Enum.KeyCode.R]).toEqual({ "Reload" })\n'
        + T*3 + 't.expect(liveKeys[Enum.KeyCode.Tab]).toEqual({ "Scoreboard" })\n'
        + T*3 + 'rebind({ Reload = { "T" }, Leaderboard = { "MouseButton3" }, Lobby = { "J" } })\n'
        + T*3 + 't.expect(HudKeycaps.keysFor("Reload")).toEqual({ Enum.KeyCode.T, Enum.KeyCode.ButtonX })\n',
        T*3 + 't.expect(manualKeys[Enum.KeyCode.G]).toEqual({ "SubWeapon" })\n'
        + T*3 + 't.expect(liveKeys[Enum.KeyCode.Tab]).toEqual({ "Scoreboard" })\n'
        + T*3 + 'rebind({ SubWeapon = { "T" }, Leaderboard = { "MouseButton3" }, Lobby = { "J" } })\n'
        + T*3 + 't.expect(HudKeycaps.keysFor("SubWeapon")).toEqual({ Enum.KeyCode.T, Enum.KeyCode.ButtonB })\n',
    ),
    (
        T*3 + 't.expect(liveKeys[Enum.KeyCode.T]).toEqual({ "Reload" })\n'
        + T*3 + 't.expect(liveKeys[Enum.KeyCode.R]).toBeNil()\n'
        + T*3 + 't.expect(liveKeys[Enum.UserInputType.MouseButton3]).toEqual({ "Scoreboard" })\n'
        + T*3 + 't.expect(manualKeys[Enum.KeyCode.R]).toEqual({ "Reload" })\n'
        + T*3 + 'manual:RebindKeys()\n'
        + T*3 + 't.expect(manualKeys[Enum.KeyCode.R]).toBeNil()\n',
        T*3 + 't.expect(liveKeys[Enum.KeyCode.T]).toEqual({ "SubWeapon" })\n'
        + T*3 + 't.expect(liveKeys[Enum.KeyCode.G]).toBeNil()\n'
        + T*3 + 't.expect(liveKeys[Enum.KeyCode.ButtonB]).toEqual({ "SubWeapon" }) -- pads keep their buttons\n'
        + T*3 + 't.expect(liveKeys[Enum.UserInputType.MouseButton3]).toEqual({ "Scoreboard" })\n'
        + T*3 + 't.expect(manualKeys[Enum.KeyCode.G]).toEqual({ "SubWeapon" })\n'
        + T*3 + 'manual:RebindKeys()\n'
        + T*3 + 't.expect(manualKeys[Enum.KeyCode.G]).toBeNil()\n',
    ),
]

def checksum(b):
    h = 0
    for x in b:
        h = (h * 31 + x) % 4294967296
    return h

src = open(os.path.join(HERE, "before", "KeyBindsRuntime.spec.lua"), "rb").read().decode("utf-8")
for i, (old, new) in enumerate(EDITS, 1):
    n = src.count(old)
    if n != 1:
        sys.exit(f"edit {i}: old string found {n} times")
    src = src.replace(old, new)
out = src.encode("utf-8")
open(os.path.join(HERE, "after", "KeyBindsRuntime.spec.lua"), "wb").write(out)
json.dump([{"old": o, "new": n} for o, n in EDITS], open(os.path.join(HERE, "edits.json"), "w"), indent=1)
print("after", len(out), checksum(out))
