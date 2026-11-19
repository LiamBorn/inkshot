# Offline check of the weapon inspect build against a place file (2026-11-11).
# No Studio needed. Steps:
#   node rbxl_scripts.mjs "<place or AutoRecovery .rbxl>" /tmp/place.json
#   python3 -I check_recovery.py /tmp/place.json
# Prints ok / DIFFERENT / MISSING per script (checksum h = (h*31 + byte) % 2^32, as in the CHANGES.md records),
# then the templates, their switches and the three rollback folders.
import json, sys, base64, struct
d = json.load(open(sys.argv[1]))
scripts = d["scripts"]; nodes = d["nodes"]
def find(suffix):
    return [s for s in scripts if s["path"] == suffix or s["path"].endswith("." + suffix)]
groups = {
 "LEAD scripts": [
  ("Shared.Config.InspectConfig", 3241449204), ("Shared.Characters.InspectShow", 1232428817),
  ("Shared.Characters.InspectMotion", 3182986088), ("Shared.Characters.KidPoser", 561164081),
  ("Shared.Characters.PuppetAnimator", 2932164592), ("Shared.Types.Keys", 2175026744),
  ("Shared.Types.Combat", 3908177119), ("Shared.Weapons.WeaponClient", 14078491),
  ("Shared.Input.KeyBinds", 1388307240), ("Controllers.CharacterVisualController", 498639834),
  ("CharacterVisualController.FpsViewModel", 4291344517), ("CharacterVisualController.Puppet", 1454141443),
  ("CharacterVisualController.ViewGun", 408995289), ("Controllers.WeaponController", 1573479953),
  ("WeaponController.InspectGate", 378494817), ("WeaponController.InspectVignette", 2096434553),
  ("Menus.Model.FinalLayout", 2633557442), ("Services.WeaponService", 833221792),
  ("WeaponService.InspectRules", 3503929027)],
 "LEAD specs": [
  ("Characters.InspectShow.spec", 564391087), ("Characters.PuppetAnimator.spec", 2217572014),
  ("Characters.TwoHandedHold.spec", 3204125177), ("Avatars.AvatarRigR6.spec", 2853512960),
  ("InputCamera.FpsViewModel.spec", 4294754323), ("Weapons.InspectGate.spec", 2714862960),
  ("Weapons.InspectServer.spec", 3639605736), ("Weapons.Integration.InspectLive.spec", 2396130039)],
 "HUD": [
  ("UIController.MatchHud", 3525177792), ("MatchHud.Screens.GameplayHUDNew", 3942381390),
  ("GameplayHUDNew.Trythis", 1152125194), ("MatchHud.HudKeycaps", 3343841103), ("MatchHud.KeyHints", 3584299131),
  ("Hud.InspectPill.spec", 2461390207), ("Hud.FinalHud.spec", 2473840241), ("Hud.GameplayHUDNew.spec", 849927472),
  ("Hud.GameplayShowcase.spec", 2497416874), ("Hud.HudCues.spec", 1799372597), ("Hud.HudScreens.spec", 604645113),
  ("MatchEnd.MatchServerLobbyKey.spec", 2593810245)],
 "SETTINGS": [
  ("Menus.Model.QuitModel", 435344653), ("Menus.MenuTypes", 60815891), ("UIController.Menus", 2582331186),
  ("Menus.Screens.SettingsFinal", 197109708), ("Menus.SettingsLobby.spec", 577115752)],
}
ok = bad = missing = 0
for g, rows in groups.items():
    print("==", g)
    for suffix, want in rows:
        hits = [h for h in find(suffix) if "Rollback" not in h["path"] and ".Drafts." not in h["path"]]
        if not hits:
            missing += 1; print("  MISSING  ", suffix); continue
        for h in hits:
            same = h["sum"] == want
            ok += same; bad += (not same)
            print("  %s %-44s %10d %s  (%d B)  %s" % ("ok      " if same else "DIFFERENT", suffix, h["sum"], "" if same else "want %d" % want, h["bytes"], h["path"] if (not same or len(hits) > 1) else ""))
print("TOTAL ok=%d different=%d missing=%d" % (ok, bad, missing))

def attrs(b64):
    if not b64: return {}
    b = base64.b64decode(b64); out = {}; p = 0
    try:
        n = struct.unpack_from("<I", b, p)[0]; p += 4
        for _ in range(n):
            l = struct.unpack_from("<I", b, p)[0]; p += 4
            k = b[p:p+l].decode("utf8", "replace"); p += l
            t = b[p]; p += 1
            if t == 0x02:
                l = struct.unpack_from("<I", b, p)[0]; p += 4; v = b[p:p+l].decode("utf8", "replace"); p += l
            elif t == 0x03: v = bool(b[p]); p += 1
            elif t == 0x05: v = struct.unpack_from("<f", b, p)[0]; p += 4
            elif t == 0x06: v = struct.unpack_from("<d", b, p)[0]; p += 8
            else: out[k] = "<type 0x%02x>" % t; out["..."] = "stopped"; break
            out[k] = v
    except Exception as e:
        out["!"] = str(e)
    return out
print("== instances")
want_nodes = ["StarterGui.UI.GameplayHUDScreen.Screen.KeyBar", "StarterGui.UI.GameplayHUDScreen.Screen.KeyBar.InspectBtn",
  "StarterGui.UI.GameplayHUDScreen.Screen.KeyBar.LobbyBtn", "StarterGui.UI.SettingsScreen",
  "StarterGui.UI.SettingsScreen.Screen.Board.Footer.Lobby", "StarterGui.UI.SettingsScreen.Screen.Board.Footer.Reset",
  "ServerStorage.WeaponInspect_Rollback", "ServerStorage.WeaponInspect_Rollback_Hud", "ServerStorage.WeaponInspect_Rollback_Settings",
  "ReplicatedStorage.Shared.Config.InspectConfig"]
byp = {}
for n in nodes: byp.setdefault(n["path"], []).append(n)
for w in want_nodes:
    hs = byp.get(w) or [n for n in nodes if n["path"].endswith("." + w)]
    if not hs: print("  MISSING ", w); continue
    for n in hs:
        print("  %-62s %-12s kids=%-3d visible=%s attrs=%s" % (n["path"], n["cls"], n["kids"], n.get("visible"), attrs(n.get("attrs"))))
