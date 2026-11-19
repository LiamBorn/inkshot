# audit-hud-ui round 7 (phone / touch layout), part A: SettingsFinal's phone footer and side margin, behind two switches
# that default OFF (the look is the user's design; ROUND7.md).
#   client_ui_hud#26  SettingsFinal.PhoneTap  (false): LOBBY / RESET / SAVE and BACK at least 44 pt tall on a phone, 8 pt apart
#   client_ui_hud#46  SettingsFinal.PhoneEdge (false): a 12 pt side margin on a phone instead of 44 pt on top of the safe area
# With both off every number is today's (the same boxes, the same layout key); Audit/Hud/PhoneLayout pins it.
import os, json
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "after")
def h(b):
    x = 0
    for c in b:
        x = (x * 31 + c) % 4294967296
    return x

SF = "StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController.Menus.Screens.SettingsFinal"
BASE_SF = 2682798292

SWAPS_SF = [
    # 1. the switches, next to round 6's SettleDevice
    ("SettingsFinal.SettleDevice = false\nSettingsFinal.DeviceSettle = 0.5\n",
     "SettingsFinal.SettleDevice = false\nSettingsFinal.DeviceSettle = 0.5\n"
     "-- (2026-11-14, audit client_ui_hud#26; DECISIONS_OVERNIGHT Round 7) phone tap size. true: on a phone LOBBY / RESET / SAVE\n"
     "-- and BACK are at least PhoneTapPt pt tall (each one's width grows with its height, so the art keeps its shape),\n"
     "-- PhoneGapPt pt apart, and the list ends above the taller footer; false (default) = today: 109 x 34 pt buttons 6 pt\n"
     "-- apart, BACK 128 x 40 pt\n"
     "SettingsFinal.PhoneTap = false\n"
     "SettingsFinal.PhoneTapPt = 44\n"
     "SettingsFinal.PhoneGapPt = 8\n"
     "-- (2026-11-14, audit client_ui_hud#46; DECISIONS_OVERNIGHT Round 7) phone side margin. The ScreenGui is already inside\n"
     "-- the device's safe area (DeviceSafeInsets). true: a small fixed margin of PhoneEdgePt pt at each side on a phone;\n"
     "-- false (default) = today: 44 pt (57 canvas px) on top of the safe area, at each side\n"
     "SettingsFinal.PhoneEdge = false\n"
     "SettingsFinal.PhoneEdgePt = 12\n"),
    # 2. the side margin
    ("\tlocal safe, railW, tabGap = if phone then 57 else 30, if phone then 208 else 290, if phone then 8 else 14\n",
     "\tlocal safe, railW, tabGap = if phone then 57 else 30, if phone then 208 else 290, if phone then 8 else 14\n"
     "\t-- (2026-11-14, audit client_ui_hud#46) PhoneEdge: a small fixed margin inside the safe-area ScreenGui\n"
     "\tlocal edge = phone and SettingsFinal.PhoneEdge == true\n"
     "\tif edge then\n"
     "\t\tsafe = SettingsFinal.PhoneEdgePt * PHONE_K\n"
     "\tend\n"),
    # 3. the footer buttons' size and gap
    ("\tlocal bk = if phone then { w = 141.6, h = 44.5 } else { w = 159, h = 50 }\n"
     "\tlocal by = P.y + P.h - (if phone then 13 else 20) - bk.h\n"
     "\tlocal sx = P.x + P.w - (if phone then 22 else 24) - bk.w\n",
     "\tlocal bk = if phone then { w = 141.6, h = 44.5 } else { w = 159, h = 50 }\n"
     "\t-- (2026-11-14, audit client_ui_hud#26) PhoneTap: on a phone the footer buttons and BACK are at least PhoneTapPt tall\n"
     "\t-- (the width follows the height), PhoneGapPt apart, and the list's clip ends above them (today's 10.5 px gap)\n"
     "\tlocal tap = phone and SettingsFinal.PhoneTap == true\n"
     "\tlocal gapB = if phone then 8 else 10\n"
     "\tlocal backH = 52\n"
     "\tif tap then\n"
     "\t\tlocal tapH = SettingsFinal.PhoneTapPt * PHONE_K\n"
     "\t\tif bk.h < tapH then\n"
     "\t\t\tbk = { w = bk.w * tapH / bk.h, h = tapH }\n"
     "\t\tend\n"
     "\t\tbackH = math.max(backH, tapH)\n"
     "\t\tgapB = math.max(gapB, SettingsFinal.PhoneGapPt * PHONE_K)\n"
     "\t\t-- RESET and SAVE always fit side by side (a very small phone narrows them; with LOBBY the three share the row)\n"
     "\t\tbk.w = math.min(bk.w, (P.w - 2 * 22 - gapB) / 2)\n"
     "\tend\n"
     "\tlocal by = P.y + P.h - (if phone then 13 else 20) - bk.h\n"
     "\tlocal sx = P.x + P.w - (if phone then 22 else 24) - bk.w\n"
     "\tif tap then\n"
     "\t\tlist.clipBottom = math.min(list.clipBottom, by - 10.5)\n"
     "\tend\n"),
    # 4. RESET / LOBBY use the gap; BACK the height (off: 8 / 10 and 52, today's numbers)
    ("\t\tReset = box(sx - (if phone then 8 else 10) - bk.w, by, bk.w, bk.h),\n",
     "\t\tReset = box(sx - gapB - bk.w, by, bk.w, bk.h),\n"),
    ("\t\tLobby = box(sx - 2 * ((if phone then 8 else 10) + bk.w), by, bk.w, bk.h), -- (2026-11-10) left of RESET, the same gap\n",
     "\t\tLobby = box(sx - 2 * (gapB + bk.w), by, bk.w, bk.h), -- (2026-11-10) left of RESET, the same gap\n"),
    ("\t\tBack = if phone then box(safe, H - 14 - 52, 166, 52) else box(safe, H - 24 - 62, 197, 62),\n",
     "\t\tBack = if phone then box(safe, H - 14 - backH, 166 * backH / 52, backH) else box(safe, H - 24 - 62, 197, 62),\n"),
    # 5. the narrow phone's shared row uses the same gap
    ("\tlocal gap3 = if phone then 8 else 10\n",
     "\tlocal gap3 = gapB -- (2026-11-14) PhoneTap's gap when on (off: 8 on a phone, 10 on a tablet, as before)\n"),
    # 6. a switch that is on gets its own layout key (the rows' width / the list's end change); off: today's key
    ("\tL.Key = L.Mode .. \"|\" .. device .. \"|\" .. tostring(L.HideDesc)\n",
     "\tL.Key = L.Mode .. \"|\" .. device .. \"|\" .. tostring(L.HideDesc)\n"
     "\tif edge then\n"
     "\t\tL.Key ..= \"|edge\" -- (2026-11-14, Round 7) PhoneEdge on: the rows are wider\n"
     "\tend\n"
     "\tif tap then\n"
     "\t\tL.Key ..= \"|tap\" -- (2026-11-14, Round 7) PhoneTap on: the list ends higher\n"
     "\tend\n"),
]

def apply(path, base, swaps, out_dir):
    src = open(os.path.join(SRC, path + ".lua"), "rb").read()
    assert h(src) == base, (path, h(src), base)
    text = src.decode("utf8")
    for o, n in swaps:
        assert text.count(o) == 1, (path, o[:80])
        text = text.replace(o, n)
    for o, n in swaps:
        for line in n.split("\n"):
            s = line.lstrip()
            assert not s.startswith("("), line
    out = text.encode("utf8")
    os.makedirs(os.path.join(HERE, out_dir), exist_ok=True)
    open(os.path.join(HERE, out_dir, path + ".lua"), "wb").write(out)
    print("%-40s %10d -> %10d  %6d -> %6d B" % (path[-40:], base, h(out), len(src), len(out)))
    return {"Path": path, "Base": base, "After": h(out), "Swaps": [[o, n] for o, n in swaps]}

if __name__ == "__main__":
    plan = [apply(SF, BASE_SF, SWAPS_SF, "after_a")]
    json.dump(plan, open(os.path.join(HERE, "plan_r7a.json"), "w"), indent=1)
