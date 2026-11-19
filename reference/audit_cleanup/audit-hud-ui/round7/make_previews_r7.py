#!/usr/bin/env python3
"""audit-hud-ui round 7 phone previews: each switch OFF (today) vs ON, drawn from the code's own layout numbers.

Not pixel screenshots: Studio's capture tool returns images only to the chat (audit-lobby-ui found the same), so these
are layout previews in the lobby chat's style. Device: iPhone 15 in landscape, 852 x 393 pt, safe insets left 59 /
right 59 / bottom 21 (red bands = outside the safe area), the Dynamic Island on the left. Only where things sit and
what can be tapped is drawn, not the art. usage: python3 make_previews_r7.py <outdir> [measured.json]
"""
import json, os, sys
from PIL import Image, ImageDraw, ImageFont

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
MEASURED = json.load(open(sys.argv[2])) if len(sys.argv) > 2 and os.path.exists(sys.argv[2]) else {}
os.makedirs(OUT, exist_ok=True)

W, H = 852, 393
L, R, B = 59, 59, 21
S = 1.25
PAD, TITLE_H, FOOT_H = 30, 74, 150


def font(size):
    for p in ["/System/Library/Fonts/Supplemental/Arial Bold.ttf", "/System/Library/Fonts/Helvetica.ttc", "/Library/Fonts/Arial.ttf"]:
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


F_T, F_L, F_S, F_XS = font(26), font(17), font(14), font(11)


def canvas():
    pw, ph = int(W * S), int(H * S)
    img = Image.new("RGB", (PAD * 3 + pw * 2, TITLE_H + ph + FOOT_H + PAD), (246, 246, 248))
    return img, pw, ph


def phone(img, ox, oy):
    pw, ph = int(W * S), int(H * S)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([ox - 10, oy - 10, ox + pw + 10, oy + ph + 10], radius=48, fill=(20, 20, 22))
    d.rounded_rectangle([ox, oy, ox + pw, oy + ph], radius=40, fill=(64, 84, 112))


def bands(img, ox, oy):
    pw, ph = int(W * S), int(H * S)
    over = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    od = ImageDraw.Draw(over)
    od.rectangle([0, 0, L * S, ph], fill=(255, 60, 60, 70))
    od.rectangle([pw - R * S, 0, pw, ph], fill=(255, 60, 60, 70))
    od.rectangle([0, ph - B * S, pw, ph], fill=(255, 60, 60, 70))
    img.paste(over, (int(ox), int(oy)), over)
    d = ImageDraw.Draw(img)
    cx, cy = ox + 24 * S, oy + ph / 2
    d.rounded_rectangle([cx - 18 * S, cy - 62 * S, cx + 18 * S, cy + 62 * S], radius=int(18 * S), fill=(0, 0, 0))


def rect(d, ox, oy, x, y, w, h, fill=None, outline=None, width=2, label=None, color=(255, 255, 255), radius=6, f=None):
    x0, y0, x1, y1 = ox + x * S, oy + y * S, ox + (x + w) * S, oy + (y + h) * S
    d.rounded_rectangle([x0, y0, x1, y1], radius=radius, fill=fill, outline=outline, width=width)
    if label:
        f = f or F_S
        tw = d.textlength(label, font=f)
        d.text(((x0 + x1) / 2 - tw / 2, (y0 + y1) / 2 - f.size / 2 - 1), label, font=f, fill=color)


def header(img, title, off_label, on_label):
    d = ImageDraw.Draw(img)
    d.text((PAD, 14), title, font=F_T, fill=(20, 20, 24))
    d.text((PAD, 46), off_label, font=F_L, fill=(180, 30, 30))
    pw = int(W * S)
    d.text((PAD * 2 + pw, 46), on_label, font=F_L, fill=(20, 120, 50))


def footer(img, lines):
    d = ImageDraw.Draw(img)
    ph = int(H * S)
    y = TITLE_H + ph + 22
    for line in lines:
        d.text((PAD, y), line, font=F_S, fill=(30, 30, 34))
        y += 20


# ------------------------------------------------------------------------------------------------ Settings (#26 #46)
K = 1.3  # PHONE_K
INSETS = MEASURED.get("SettingsInsets", "DeviceSafeInsets")


def settings_layout(w, h, tap=False, edge=False):
    """SettingsFinal._computeLayout (phone branch) after round 7's swap, in canvas px (1 pt = 1.3 px)."""
    W2, H2 = w * K, h * K
    safe, railW, tabGap = 57, 208, 8
    if edge:
        safe = 12 * K
    kt = railW / 401.41
    panelX = safe + railW + 18
    panelY = 14
    P = dict(x=panelX, y=panelY, w=W2 - safe - panelX, h=H2 - 2 * panelY)
    lst = dict(x=P["x"] + 14, w=P["w"] - 28, rowH=72, gap=8, top=P["y"] + 70, clipTop=P["y"] + 64, clipBottom=P["y"] + P["h"] - 68)
    bk = dict(w=141.6, h=44.5)
    gapB, backH = 8, 52
    if tap:
        tapH = 44 * K
        if bk["h"] < tapH:
            bk = dict(w=bk["w"] * tapH / bk["h"], h=tapH)
        backH = max(backH, tapH)
        gapB = max(gapB, 8 * K)
        bk["w"] = min(bk["w"], (P["w"] - 44 - gapB) / 2)
    by = P["y"] + P["h"] - 13 - bk["h"]
    sx = P["x"] + P["w"] - 22 - bk["w"]
    if tap:
        lst["clipBottom"] = min(lst["clipBottom"], by - 10.5)
    Lo = dict(W=W2, H=H2, P=P, List=lst, kt=kt, safe=safe, railW=railW, tabGap=tabGap,
              Reset=(sx - gapB - bk["w"], by, bk["w"], bk["h"]), Save=(sx, by, bk["w"], bk["h"]),
              Lobby=(sx - 2 * (gapB + bk["w"]), by, bk["w"], bk["h"]),
              Back=(safe, H2 - 14 - backH, 166 * backH / 52, backH))
    right3, room3 = sx + bk["w"], P["w"] - 44
    if 3 * bk["w"] + 2 * gapB > room3:
        w3 = (room3 - 2 * gapB) / 3
        Lo["Squeeze"] = dict(Lobby=(right3 - 3 * w3 - 2 * gapB, by, w3, bk["h"]), Reset=(right3 - 2 * w3 - gapB, by, w3, bk["h"]), Save=(right3 - w3, by, w3, bk["h"]))
    return Lo


def draw_settings(img, ox, oy, tap, edge):
    d = ImageDraw.Draw(img)
    # the gui's box: DeviceSafeInsets = the safe rect; None = the whole screen
    gx, gy, gw, gh = (L, 0, W - L - R, H - B) if INSETS == "DeviceSafeInsets" else (0, 0, W, H)
    Lo = settings_layout(gw, gh, tap, edge)
    s = 1 / K  # canvas px -> pt

    def cv(b, **kw):
        x, y, w, h = b
        rect(d, ox, oy, gx + x * s, gy + y * s, w * s, h * s, **kw)

    rect(d, ox, oy, gx, gy, gw, gh, fill=(26, 26, 30), radius=4)
    P = Lo["P"]
    cv((P["x"], P["y"], P["w"], P["h"]), fill=(44, 44, 50), radius=10)
    cv((P["x"] + 24, P["y"] + 14, 220, 30), label="GENERAL", f=F_L, radius=2, fill=None)
    lst = Lo["List"]
    y = lst["top"]
    i = 0
    while y + lst["rowH"] <= lst["clipBottom"] + 0.01:
        cv((lst["x"], y, lst["w"], lst["rowH"]), fill=(62, 62, 70), radius=8, label="setting row" if i == 0 else None, f=F_XS)
        y += lst["rowH"] + lst["gap"]
        i += 1
    if y < lst["clipBottom"]:  # the clipped part of the next row
        cv((lst["x"], y, lst["w"], lst["clipBottom"] - y), fill=(62, 62, 70), radius=4)
    # the rail: 4 tabs, the first open
    top = 74
    for t in range(4):
        hgt = (144.07 if t == 0 else 117.73) * Lo["kt"]
        cv((Lo["safe"], top, Lo["railW"], hgt), fill=(222, 222, 228) if t == 0 else (70, 70, 80), radius=8,
           label=["GENERAL", "AUDIO", "GRAPHICS", "CONTROLS"][t], color=(20, 20, 24) if t == 0 else (230, 230, 235), f=F_XS)
        top += hgt + Lo["tabGap"]
    three = Lo.get("Squeeze") if Lo.get("Squeeze") else Lo
    for name, col, tc in (("Lobby", (255, 205, 60), (20, 20, 24)), ("Reset", (200, 200, 206), (20, 20, 24)), ("Save", (120, 220, 90), (20, 20, 24))):
        b = three[name]
        cv(b, fill=col, radius=8, label="%s %dx%d" % (name.upper(), round(b[2] * s), round(b[3] * s)), color=tc, f=F_XS)
    b = Lo["Back"]
    cv(b, fill=(255, 64, 90), radius=8, label="BACK %dx%d" % (round(b[2] * s), round(b[3] * s)), f=F_XS)
    return Lo


def settings_picture(fname, title, off, on, notes):
    img, pw, ph = canvas()
    header(img, title, "OFF (today)", on[0])
    los = []
    for i, (tap, edge) in enumerate((off, on[1])):
        ox, oy = PAD + i * (pw + PAD), TITLE_H
        phone(img, ox, oy)
        los.append(draw_settings(img, ox, oy, tap, edge))
        bands(img, ox, oy)
    footer(img, notes(los))
    img.save(os.path.join(OUT, fname))
    print("wrote", fname)


def gaps(Lo):
    three = Lo.get("Squeeze") or Lo
    a = (three["Reset"][0] - (three["Lobby"][0] + three["Lobby"][2])) / K
    return a


settings_picture(
    "r7_settings_PhoneTap.png",
    "Settings on a phone: tap size (client_ui_hud #26)",
    (False, False), ("ON: SettingsFinal.PhoneTap", (True, False)),
    lambda los: [
        "Layout preview drawn from the code's own numbers on an iPhone 15 in landscape (852 x 393 pt; red = outside the safe area); not a pixel screenshot.",
        "The Settings ScreenGui is %s, so the screen is laid out inside the safe area (1 pt = 1.3 canvas px on a phone)." % INSETS,
        "OFF: LOBBY / RESET / SAVE %d x %d pt, %.1f pt apart; BACK %d x %d pt (Apple / Roblox ask for 44 pt tap targets, 8 pt apart)." % (
            round(los[0]["Save"][2] / K), round(los[0]["Save"][3] / K), gaps(los[0]), round(los[0]["Back"][2] / K), round(los[0]["Back"][3] / K)),
        "ON: the four buttons grow to 44 pt tall (each art's width grows with it: %d x 44 pt; BACK %d x 44 pt), 8 pt apart; the list ends above them" % (
            round(los[1]["Save"][2] / K), round(los[1]["Back"][2] / K)),
        "    (today's 10.5 px gap), so the last row is cut a little higher. A tablet and PC / console are unchanged.",
    ])
settings_picture(
    "r7_settings_PhoneEdge.png",
    "Settings on a phone: side margin (client_ui_hud #46)",
    (False, False), ("ON: SettingsFinal.PhoneEdge", (False, True)),
    lambda los: [
        "Layout preview drawn from the code's own numbers on an iPhone 15 in landscape (852 x 393 pt; red = outside the safe area); not a pixel screenshot.",
        "OFF: the screen is already inside the safe area (%s), and the phone layout adds its own 44 pt margin at each side on top of it." % INSETS,
        "ON: a fixed 12 pt margin instead: the rail and BACK move %d pt left, the panel and its rows get %d pt wider. The buttons are today's." % (
            round((57 - 12 * K) / K), round(2 * (57 - 12 * K) / K)),
        "A tablet and PC / console are unchanged.",
    ])
settings_picture(
    "r7_settings_both.png",
    "Settings on a phone: both switches (client_ui_hud #26 + #46)",
    (False, False), ("ON: PhoneTap + PhoneEdge", (True, True)),
    lambda los: [
        "Layout preview drawn from the code's own numbers on an iPhone 15 in landscape (852 x 393 pt; red = outside the safe area); not a pixel screenshot.",
        "ON: 44 pt tall buttons 8 pt apart, and 12 pt side margins (the panel gains the width the bigger buttons use).",
    ])


# ------------------------------------------------------------------------------------------------ HUD top row (#28)
# the live template (probe_w15.txt): name -> (pos x, pos y, size x, size y, aspect ratio) in Screen scale; AnchorPoint 0.5
TOP_ROW = {
    "Timer": (0.4998, 0.0605, 0.1201, 0.1024, 2.0859),
    "PointsL": (0.3868, 0.0759, 0.1006, 0.1233, 1.4507),
    "PointsR": (0.6132, 0.0759, 0.1006, 0.1233, 1.4507),
    "Top10": (0.5, 0.1898, 0.625, 0.1759, 6.3158),
    "ServerStatus": (0.9204, 0.0546, 0.1255, 0.0241, 9.2692),
    "TagCounter": (0.9204, 0.1208, 0.1255, 0.0677, 3.2969),
}
TOP_BAR = 58  # TopbarInset.Max.Y (measured)
UNIBAR = 208  # Roblox's buttons, from the bar's left start (measured on PC: TopbarInset.Min.X)


def fit_box(px, py, sx, sy, ar, W2, H2):
    w, h = sx * W2, sy * H2
    if w / h > ar:
        w = h * ar
    else:
        h = w / ar
    return (px * W2 - w / 2, py * H2 - h / 2, w, h)


def draw_hud(img, ox, oy, clear):
    d = ImageDraw.Draw(img)
    gx, gy, gw, gh = L, 0, W - L - R, H - B  # DeviceSafeInsets
    occ = (L, 0, UNIBAR, TOP_BAR)  # Roblox's buttons on the phone: from the left safe edge
    pushes = {}
    for name, (px, py, sx, sy, ar) in TOP_ROW.items():
        x, y, w, h = fit_box(px, py, sx, sy, ar, gw, gh)
        x, y = gx + x, gy + y
        push = 0
        if clear and y < TOP_BAR and (x < occ[0] + occ[2] or x + w > W - R):
            push = -(-(TOP_BAR + 4 - y) // 1)
        pushes[name] = push
        y += push
        if name == "Top10":
            # the full roster: 10 entries across the box
            n = 10
            ew = w / n
            for i in range(n):
                rect(d, ox, oy, x + i * ew + 2, y + 6, ew - 4, h - 12, fill=(70, 200, 120) if i % 2 == 0 else (230, 60, 170), radius=10)
            rect(d, ox, oy, x, y, w, h, outline=(255, 255, 255), width=1, radius=4)
            d.text((ox + x * S, oy + (y + h + 3) * S), "Top10 roster (full: 10 entries)", font=F_XS, fill=(255, 255, 255))
        else:
            col = {"Timer": (25, 25, 30), "PointsL": (230, 60, 170), "PointsR": (70, 200, 120), "ServerStatus": (40, 40, 48), "TagCounter": (25, 25, 30)}[name]
            rect(d, ox, oy, x, y, w, h, fill=col, radius=8, label={"Timer": "04:47", "PointsL": "Points", "PointsR": "Points", "ServerStatus": "ms FPS", "TagCounter": "0 Streak"}[name], f=F_XS)
    # Roblox's top bar band and its buttons
    over = Image.new("RGBA", (int(W * S), int(H * S)), (0, 0, 0, 0))
    od = ImageDraw.Draw(over)
    od.rectangle([0, 0, W * S, TOP_BAR * S], fill=(255, 255, 255, 28))
    img.paste(over, (int(ox), int(oy)), over)
    rect(d, ox, oy, occ[0] + 12, 12, 44, 44, fill=(30, 30, 34), outline=(255, 255, 255), width=2, radius=12, label="R", f=F_L)
    rect(d, ox, oy, occ[0] + 62, 12, occ[2] - 74, 44, fill=(30, 30, 34), outline=(255, 255, 255), width=2, radius=12, label="chat ...", f=F_XS)
    d.text((ox + (W - R - 150) * S, oy + (TOP_BAR - 14) * S), "top bar band: 58 px", font=F_XS, fill=(255, 255, 255))
    return pushes


def hud_picture():
    img, pw, ph = canvas()
    header(img, "HUD top row against Roblox's top bar (client_ui_hud #28)", "OFF (today)", "ON: GameplayHUDNew.TopBarClear")
    res = []
    for i, clear in enumerate((False, True)):
        ox, oy = PAD + i * (pw + PAD), TITLE_H
        phone(img, ox, oy)
        res.append(draw_hud(img, ox, oy, clear))
        bands(img, ox, oy)
    footer(img, [
        "Layout preview drawn from the live template's numbers on an iPhone 15 in landscape (852 x 393 pt; red = outside the safe area); not a pixel screenshot.",
        "Roblox's buttons: measured in Play on PC (GuiService.TopbarInset (208, 0)-(1464, 58), nothing at the right); on the phone drawn from the left safe edge.",
        "OFF: the clock, the Points and the status row sit in the band's free middle / right (clear); a FULL top-10 roster's left end (y 38) reaches the buttons' corner.",
        "ON: only parts that reach Roblox's buttons move: the roster starts 4 px under the band (%d pt lower); everything else keeps its place. PC: nothing moves." % res[1]["Top10"],
        "A smaller roster (e.g. 3 v 3: 6 entries, centred) does not reach the buttons today either; the switch moves the roster box on a phone whenever the box would.",
    ])
    img.save(os.path.join(OUT, "r7_hud_TopBarClear.png"))
    print("wrote r7_hud_TopBarClear.png", res[1])


hud_picture()


# ------------------------------------------------------------------------------------------------ checks: #27 and meta #8
def death_card(img, ox, oy, w_pt, h_pt, l, r, b):
    d = ImageDraw.Draw(img)
    s = S * min(W / w_pt, H / h_pt)  # draw the device at this frame's scale
    def rr(x, y, w, h, **kw):
        x0, y0 = ox + x * s, oy + y * s
        d.rounded_rectangle([x0, y0, x0 + w * s, y0 + h * s], radius=kw.get("radius", 6), fill=kw.get("fill"), outline=kw.get("outline"), width=kw.get("width", 2))
        if kw.get("label"):
            f = kw.get("f", F_XS)
            tw = d.textlength(kw["label"], font=f)
            d.text((x0 + w * s / 2 - tw / 2, y0 + h * s / 2 - f.size / 2 - 1), kw["label"], font=f, fill=kw.get("color", (255, 255, 255)))
    rr(-6, -6, w_pt + 12, h_pt + 12, fill=(20, 20, 22), radius=40)
    rr(0, 0, w_pt, h_pt, fill=(120, 30, 110), radius=34)  # the ink border reaches every edge (None)
    # the 16:9 board fitted inside
    bw, bh = (h_pt * 16 / 9, h_pt) if w_pt / h_pt > 16 / 9 else (w_pt, w_pt * 9 / 16)
    bx, by = (w_pt - bw) / 2, (h_pt - bh) / 2
    rr(bx, by, bw, bh, outline=(255, 255, 255), width=1, radius=2)
    # card + buttons (live template numbers)
    cw, ch = 0.3031 * bw, 0.3296 * bh
    cx, cy = bx + 0.5001 * bw - cw / 2, by + 0.7723 * bh - ch / 2
    rr(cx, cy, cw, ch, fill=(40, 40, 46), radius=10)
    bwid, bhei = 0.4725 * cw, 0.2809 * ch
    for name, px, col in (("SPAWN", 0.2359, (150, 220, 60)), ("LOBBY", 0.7617, (230, 200, 60))):
        rr(cx + px * cw - bwid / 2, cy + 0.8598 * ch - bhei / 2, bwid, bhei, fill=col, radius=8, label=name, color=(20, 20, 24))
    gap = h_pt - (cy + 0.8598 * ch + bhei / 2)
    over = Image.new("RGBA", (int(w_pt * s), int(h_pt * s)), (0, 0, 0, 0))
    od = ImageDraw.Draw(over)
    od.rectangle([0, 0, l * s, h_pt * s], fill=(255, 60, 60, 80))
    od.rectangle([(w_pt - r) * s, 0, w_pt * s, h_pt * s], fill=(255, 60, 60, 80))
    od.rectangle([0, (h_pt - b) * s, w_pt * s, h_pt * s], fill=(255, 60, 60, 80))
    img.paste(over, (int(ox), int(oy)), over)
    return gap


def death_picture():
    img, pw, ph = canvas()
    header(img, "Death screen buttons vs the notch and the home bar (client_ui_hud #27): checked, no change", "iPhone 15 (852 x 393)", "iPhone X / XS (812 x 375): the tightest")
    gaps = []
    for i, (w_pt, h_pt, l, r, b) in enumerate(((852, 393, 59, 59, 21), (812, 375, 44, 44, 21))):
        gaps.append(death_card(img, PAD + i * (pw + PAD), TITLE_H, w_pt, h_pt, l, r, b))
    footer(img, [
        "Layout preview drawn from the live template's numbers (Board = a 16:9 fit, card and buttons in it); red = outside the safe area; not a pixel screenshot.",
        "The screen is ScreenInsets None on purpose (the ink border reaches under the notch); the card sits in the centred 16:9 board, so on a phone wider",
        "than 16:9 the buttons end %.1f pt (iPhone 15) / %.1f pt (iPhone X) above the bottom edge: clear of the 21 pt home bar, and the notch strips" % (gaps[0], gaps[1]),
        "fall outside the board. No switch: nothing to change. Audit/Hud/SafeScreens pins it for 8 phone / tablet profiles (a template change that moves",
        "the card lower or wider fails it).",
    ])
    img.save(os.path.join(OUT, "r7_death_card_check.png"))
    print("wrote r7_death_card_check.png", gaps)


death_picture()


def splat_picture():
    img, pw, ph = canvas()
    header(img, "The splat screen (UI kit, client_ui_meta #8): checked, no change", "Today: ScreenInsets None (covers it all)", "If it were DeviceSafeInsets (not done)")
    for i, full in enumerate((True, False)):
        ox, oy = PAD + i * (pw + PAD), TITLE_H
        phone(img, ox, oy)
        d = ImageDraw.Draw(img)
        x, y, w, h = (0, 0, W, H) if full else (L, 0, W - L - R, H - B)
        rect(d, ox, oy, x, y, w, h, fill=(150, 220, 60), radius=34 if full else 2, label="the splat wipe's ink cover", color=(20, 20, 24), f=F_L)
        bands(img, ox, oy)
    footer(img, [
        "Layout preview; not a pixel screenshot. The splat screen (InkSplatterScreen: SplatWipe, GooWipe, InkSplatter's layer) is a cover: it must hide",
        "the whole screen, under the notch and the home bar too. It is ScreenInsets None + IgnoreGuiInset, and nothing in it can be pressed (no button,",
        "nothing Active), so no tap can sit under a notch. A safe-area inset (right) would leave the notch strips and the home bar uncovered. No switch:",
        "nothing to change. Audit/Hud/SafeScreens pins it (None, IgnoreGuiInset, nothing pressable, full-size wipe parts).",
    ])
    img.save(os.path.join(OUT, "r7_splat_screen_check.png"))
    print("wrote r7_splat_screen_check.png")


splat_picture()
