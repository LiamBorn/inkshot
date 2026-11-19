#!/usr/bin/env python3
"""Round 7 phone previews (audit-lobby-ui): each switch OFF (today) vs ON, drawn from the code's own layout numbers.

Not pixel screenshots: Studio's capture tool returns images only to the chat, and macOS screen capture is not allowed
here, so these are layout previews. The device is an iPhone 15 in landscape (852 x 393 pt; safe insets left 59,
right 59, bottom 21; the Dynamic Island on the notch side). Every box is computed with the same maths the code uses
(numbers in the captions); real art is not drawn, only where things sit and what can be tapped.
usage: python3 make_previews.py <outdir> [measured.json]   (measured.json: numbers read in Studio, optional overrides)
"""
import json, math, os, sys
from PIL import Image, ImageDraw, ImageFont

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
MEASURED = json.load(open(sys.argv[2])) if len(sys.argv) > 2 and os.path.exists(sys.argv[2]) else {}
os.makedirs(OUT, exist_ok=True)

W, H = 852, 393  # iPhone 15 landscape, pt (= Roblox GUI px on the device)
L, R, B = 59, 59, 21  # DeviceSafeInsets in landscape
S = 1.25  # drawing scale
PAD = 30
TITLE_H = 70
FOOT_H = 120

def font(size):
    for p in ["/System/Library/Fonts/Supplemental/Arial Bold.ttf", "/System/Library/Fonts/Helvetica.ttc", "/Library/Fonts/Arial.ttf"]:
        if os.path.exists(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()

F_T, F_L, F_S = font(26), font(17), font(14)

def canvas():
    pw, ph = int(W * S), int(H * S)
    img = Image.new("RGB", (PAD * 3 + pw * 2, TITLE_H + ph + FOOT_H + PAD), (246, 246, 248))
    return img, pw, ph

def phone(draw, ox, oy, notch_side):
    pw, ph = int(W * S), int(H * S)
    draw.rounded_rectangle([ox - 10, oy - 10, ox + pw + 10, oy + ph + 10], radius=48, fill=(20, 20, 22))
    draw.rounded_rectangle([ox, oy, ox + pw, oy + ph], radius=40, fill=(64, 84, 112))
    # the unsafe bands (DeviceSafeInsets): translucent red
    over = Image.new("RGBA", (pw, ph), (0, 0, 0, 0))
    od = ImageDraw.Draw(over)
    od.rectangle([0, 0, L * S, ph], fill=(255, 60, 60, 70))
    od.rectangle([pw - R * S, 0, pw, ph], fill=(255, 60, 60, 70))
    od.rectangle([0, ph - B * S, pw, ph], fill=(255, 60, 60, 70))
    return over

def island(draw, ox, oy, side):
    pw, ph = int(W * S), int(H * S)
    cx = ox + (24 * S if side == "left" else pw - 24 * S)
    cy = oy + ph / 2
    draw.rounded_rectangle([cx - 18 * S, cy - 62 * S, cx + 18 * S, cy + 62 * S], radius=int(18 * S), fill=(0, 0, 0))

def box(draw, ox, oy, x, y, w, h, fill=None, outline=None, width=2, dash=False, label=None, lab_fill=(255, 255, 255), radius=6):
    x0, y0, x1, y1 = ox + x * S, oy + y * S, ox + (x + w) * S, oy + (y + h) * S
    if dash:
        n = 0
        step = 8
        for xx in range(int(x0), int(x1), step):
            if n % 2 == 0:
                draw.line([xx, y0, min(xx + step, x1), y0], fill=outline, width=width)
                draw.line([xx, y1, min(xx + step, x1), y1], fill=outline, width=width)
            n += 1
        n = 0
        for yy in range(int(y0), int(y1), step):
            if n % 2 == 0:
                draw.line([x0, yy, x0, min(yy + step, y1)], fill=outline, width=width)
                draw.line([x1, yy, x1, min(yy + step, y1)], fill=outline, width=width)
            n += 1
    else:
        draw.rounded_rectangle([x0, y0, x1, y1], radius=radius, fill=fill, outline=outline, width=width)
    if label:
        tw = draw.textlength(label, font=F_S)
        draw.text(((x0 + x1) / 2 - tw / 2, (y0 + y1) / 2 - 8), label, fill=lab_fill, font=F_S)

def frame(img, title, left_title, right_title, foot, notch_side, draw_fn):
    pw, ph = int(W * S), int(H * S)
    d = ImageDraw.Draw(img)
    d.text((PAD, 18), title, fill=(20, 20, 24), font=F_T)
    for i, (sub, on) in enumerate([(left_title, False), (right_title, True)]):
        ox = PAD + i * (pw + PAD)
        oy = TITLE_H
        d.text((ox, TITLE_H - 26), sub, fill=(170, 30, 30) if not on else (20, 120, 50), font=F_L)
        over = phone(d, ox, oy, notch_side)
        draw_fn(d, ox, oy, on)
        img.paste(over, (ox, oy), over)
        island(d, ox, oy, notch_side)
    y = TITLE_H + ph + 22
    for line in foot:
        d.text((PAD, y), line, fill=(40, 40, 46), font=F_S)
        y += 19

COMMON_FOOT = "Layout preview drawn from the code's own numbers on an iPhone 15 in landscape (852 x 393 pt, safe insets L 59 / R 59 / bottom 21, red = outside the safe area); not a pixel screenshot."

# ---------------------------------------------------------------- 1. the invite toast (lobby #42): SafeTouch
def toast_draw(d, ox, oy, on):
    k = MEASURED.get("toast_k", H / 1080 * 1.3)  # the toast's scale (the no-lobby formula: screen height / 1080 x 1.3)
    gw, gx = W - L - R, L  # the toast's gui is DeviceSafeInsets in both states (IgnoreGuiInset = true)
    right = gx + gw - 16 * k  # tucked list (phones start tucked): the gui's right edge - 16k
    top = MEASURED.get("toast_top", 60)
    x0 = right - 334 * k
    def b(x, y, w, h, **kw):
        box(d, ox, oy, x0 + x * k, top + y * k, w * k, h * k, **kw)
    b(33, 0, 256, 34, fill=(18, 20, 24), label="PARTY INVITE  60")
    b(0, 42, 334, 36, fill=(255, 255, 255), label="Friend invited you!", lab_fill=(20, 20, 24))
    b(33, 86, 130, 34, fill=(73, 243, 101), label="ACCEPT", lab_fill=(20, 20, 24))
    b(171, 86, 118, 34, fill=(255, 61, 94), label="DECLINE")
    if on:
        need = math.ceil(44 / k)
        h = max(38, need)
        aw, dw = max(134, need), max(122, need)
        b(167 - aw, 82, aw, h, outline=(255, 214, 0), width=3, dash=True)
        b(167, 82, dw, h, outline=(255, 214, 0), width=3, dash=True)

def toast():
    img, pw, ph = canvas()
    k = MEASURED.get("toast_k", H / 1080 * 1.3)
    need = 44 / k
    foot = [COMMON_FOOT,
            "OFF: the toast is notch-safe already (its gui sets IgnoreGuiInset = true, which Roblox maps to DeviceSafeInsets); tucked under the list it sits",
            f"     16k = {16 * k:.1f} pt inside the safe edge. ACCEPT / DECLINE draw {130 * k:.0f} x {34 * k:.0f} and {118 * k:.0f} x {34 * k:.0f} pt (k = {k:.3f}): far under the 44 pt tap size.",
            f"ON (PartyToast attribute SafeTouch): two invisible touch areas (dashed) over the bars, {max(134, math.ceil(need)) * k:.0f} x {max(38, math.ceil(need)) * k:.0f} and {max(122, math.ceil(need)) * k:.0f} x {max(38, math.ceil(need)) * k:.0f} pt,",
            "     from just above the bars down (never over the invite text), on touch screens only; the toast's look is unchanged. (Also: with no lobby",
            "     on screen the toast's spot is measured in its own gui, not the whole screen, which put it past the safe edge.)"]
    frame(img, "Invite toast: 44 pt ACCEPT / DECLINE touch areas (client_ui_lobby #42)", "OFF (today)", "ON: PartyToast SafeTouch", foot, "right", toast_draw)
    img.save(os.path.join(OUT, "r7_toast_SafeTouch.png"))

# ---------------------------------------------------------------- 2. the touch stick (lobby #42): SafeInsets
def stick_draw(d, ox, oy, on):
    gw, gh, gx = W - L - R, H - B, L  # the touch gui is DeviceSafeInsets in both states (IgnoreGuiInset = true)
    jx, jy = gx + 0.905 * gw, 0.7 * gh
    box(d, ox, oy, jx - 46, jy - 46, 92, 92, fill=(20, 18, 30), outline=(178, 240, 44), width=4, label="JUMP", radius=int(46 * S))
    zx, zy, zw, zh = gx, 0.25 * gh, 0.45 * gw, 0.75 * gh
    box(d, ox, oy, zx, zy, zw, zh, outline=(255, 255, 255), width=2, dash=True)
    d.text((ox + (zx + 8) * S, oy + (zy + 6) * S), "stick zone", fill=(255, 255, 255), font=F_S)
    tx, ty = 170, 260  # where the thumb lands (screen pt)
    bx = tx if on else tx + gx  # OFF: the raw touch position used as the gui's offset (the gui starts gx pt in)
    box(d, ox, oy, bx - 70, ty - 70, 140, 140, fill=(0, 0, 0), outline=(255, 255, 255), width=3, radius=int(70 * S), label="stick base")
    box(d, ox, oy, tx - 14, ty - 14, 28, 28, fill=(255, 214, 0), radius=int(14 * S))
    d.text((ox + (tx - 30) * S, oy + (ty + 18) * S), "thumb", fill=(255, 214, 0), font=F_S)

def stick():
    img, pw, ph = canvas()
    foot = [COMMON_FOOT + " Here the notch is on the LEFT.",
            "Both: the lobby's touch gui is notch-safe already (IgnoreGuiInset = true is DeviceSafeInsets): JUMP (92 pt) sits inside the safe area, unchanged.",
            f"OFF: the stick's base is drawn at the touch's screen position used as an offset inside the gui, so where the gui starts {L} pt in (a notch on",
            "     the left) the base lands that far right of the thumb, if the touch position counts from the glass (a notched phone has to confirm it).",
            "ON (WalkTouch attribute SafeInsets): the base is placed at the touch position minus the gui's start (the usual input-to-gui conversion): under the thumb."]
    frame(img, "Lobby touch stick: the base under the thumb (client_ui_lobby #42)", "OFF (today)", "ON: WalkTouch SafeInsets", foot, "left", stick_draw)
    img.save(os.path.join(OUT, "r7_stick_SafeInsets.png"))

# ---------------------------------------------------------------- 3. the emote wheel (meta #24): TouchTargets
def wheel_draw(d, ox, oy, on):
    f = min(W / 1920, H / 1080)
    cx, cy = W / 2, H / 2
    hub = 184 * f
    box(d, ox, oy, cx - hub / 2, cy - hub / 2, hub, hub, fill=(10, 10, 12), outline=(140, 140, 150), width=2, label="Emote", radius=int(hub / 2 * S))
    ow, oh = 150 * f, 64 * f
    names = MEASURED.get("emote_names", ["Wave", "Dance", "Cheer", "Laugh", "Point", "Shrug"])
    offsets = MEASURED.get("emote_offsets")
    for i in range(6):
        if offsets:
            dx, dy = offsets[i]
        else:
            a = math.radians(60 * i)
            dx, dy = 205 * math.sin(a), -175 * math.cos(a)
        x, y = cx + dx * f - ow / 2, cy + dy * f - oh / 2
        box(d, ox, oy, x, y, ow, oh, fill=(10, 10, 12), outline=(140, 140, 150), width=2, label=f"{i + 1} {names[i]}", radius=int(18 * f * S))
        if on:
            ext_x, ext_y = max(0, 44 - ow), max(0, 44 - oh)
            box(d, ox, oy, x - ext_x / 2, y - ext_y / 2, ow + ext_x, oh + ext_y, outline=(255, 214, 0), width=3, dash=True)

def wheel():
    img, pw, ph = canvas()
    f = min(W / 1920, H / 1080)
    foot = [COMMON_FOOT,
            f"OFF: the six options draw at {150 * f:.0f} x {64 * f:.0f} pt (150 x 64 design px x {f:.3f}); the tap area is the option itself.",
            f"ON (EmoteWheel attribute TouchTargets): an invisible touch area per option (dashed), {max(44, 150 * f):.0f} x {max(44, 64 * f):.0f} pt, on touch screens only;",
            "     nothing drawn changes (the wheel opens in a match: B, the HUD's Emote row or touch EMOTE)."]
    frame(img, "Emote wheel: 44 pt option touch areas (client_ui_meta #24)", "OFF (today)", "ON: EmoteWheel TouchTargets", foot, "right", wheel_draw)
    img.save(os.path.join(OUT, "r7_emote_TouchTargets.png"))

# ---------------------------------------------------------------- 4. the Missions screen (meta #8): SafeInsets
def missions_geom(gw, gh):
    ch = 507
    cw = max(ch * 1.2, ch * gw / gh)
    s = gh / ch
    return s, cw

def missions_draw(d, ox, oy, on):
    gx = L if on else 0
    gw = W - (L + R if on else 0)
    gh = H - (B if on else 0)
    s, cw = missions_geom(gw, gh)
    Pw = 330
    poly = [(-2, -5), (0.76 * Pw, -5), (0.93 * Pw, 0.52 * 507), (0.85 * Pw, 0.47 * 507), (Pw, 507 + 5), (-2, 507 + 5)]
    pts = [(ox + (gx + x * s) * S, oy + y * s * S) for x, y in poly]
    d.polygon(pts, fill=(22, 22, 26))
    def cb(x, y, w, h, **kw):
        box(d, ox, oy, gx + x * s, y * s, w * s, h * s, **kw)
    cb(14, 296, 276, 60, fill=(255, 255, 255), label="DAILY", lab_fill=(20, 20, 24))
    cb(14, 364, 248, 57, fill=(200, 200, 205), label="RESET", lab_fill=(20, 20, 24))
    cb(14, 437, 176, 58, fill=(255, 61, 94), label="BACK")
    cb(0.43 * Pw - 52, 114, 104, 104, outline=(255, 214, 0), width=3, label="next reward", radius=int(52 * s * S))
    cb(Pw + 22, 58, cw - Pw - 32, 420, fill=(40, 40, 46), label="challenge list")

def missions():
    img, pw, ph = canvas()
    s_off, _ = missions_geom(W, H)
    s_on, _ = missions_geom(W - L - R, H - B)
    foot = [COMMON_FOOT,
            f"OFF: PassScreen is ScreenInsets None (the only lobby screen so); its phone layout puts DAILY / RESET / BACK {14 * s_off:.0f} pt from the glass,",
            "     under the notch band (the island side), with BACK in the bottom band too.",
            f"ON (Missions attribute SafeInsets): the bound PassScreen is DeviceSafeInsets like the other 24 screens; the column starts {L + 14 * s_on:.0f} pt",
            "     from the glass and the whole screen (its dark panel too) sits inside the safe area: the red bands show the lobby behind."]
    frame(img, "Missions (PassScreen): notch-safe (client_ui_meta #8)", "OFF (today)", "ON: Missions SafeInsets", foot, "left", missions_draw)
    img.save(os.path.join(OUT, "r7_missions_SafeInsets.png"))

# ---------------------------------------------------------------- 5. the loadout's touch Back (meta #36): TouchBack
def equip_back_draw(d, ox, oy, on):
    box(d, ox, oy, 0, 0, W, H, fill=(25, 25, 30), radius=30)
    d.text((ox + 20 * S, oy + 14 * S), "the world, dimmed 80 % (EquipBackdropDim)", fill=(200, 200, 210), font=F_S)
    box(d, ox, oy, 70, 70, 120, 250, fill=(70, 50, 120), label="slots")
    box(d, ox, oy, 230, 90, 520, 200, fill=(60, 60, 70), label="your items (cards)")
    box(d, ox, oy, 380, 300, 120, 34, fill=(120, 80, 200), label="RANDOM")
    if on:
        box(d, ox, oy, 6, 340, 840, 46, outline=(255, 214, 0), width=3, dash=True, label="tap the dimmed world = BACK (Join only)", lab_fill=(255, 214, 0))
        box(d, ox, oy, 760, 40, 86, 290, outline=(255, 214, 0), width=3, dash=True)

def equip_back():
    img, pw, ph = canvas()
    foot = ["Schematic (no visible change): the GameLoadout frame (EquipScreen V5) in JOIN mode (the lobby SPAWN's frame), which has BACK only on Backspace / pad B.",
            "Today the live lobby never opens Join (LobbyScreen SpawnAction = Matchmaking: PLAY opens the Gamemode Selector); the match's Respawn / Prematch",
            "frames close by themselves and need no Back, and the death screen's LOBBY stays above the frame on touch. So nothing is stuck on touch now.",
            "ON (EquipController attribute TouchBack): only under a Join frame, the dim behind it is a button and a tap on it (outside the panels) is BACK,",
            "as Backspace / pad B are; Respawn / Prematch dims stay plain (taps there still reach the world). No new UI is drawn."]
    frame(img, "Loadout frame: a touch way back (client_ui_meta #36)", "OFF (today): no tap = Back", "ON: EquipController TouchBack", foot, "right", equip_back_draw)
    img.save(os.path.join(OUT, "r7_equip_TouchBack.png"))

# ---------------------------------------------------------------- 6. the loadout's phone rule (meta #36): PhoneTouchOnly
def equip_phone():
    global W, H
    saved = (W, H)
    W, H = 1000, 480  # a short PC window
    img, pw, ph = canvas()
    def draw(d, ox, oy, on):
        box(d, ox, oy, 0, 0, W, H, fill=(25, 25, 30), radius=30)
        if not on:
            box(d, ox, oy, 40, 60, 200, 360, fill=(70, 50, 120), label="slots x phone scale")
            box(d, ox, oy, 270, 70, 690, 300, fill=(60, 60, 70), label="cards (phone layout, shifted right)")
        else:
            box(d, ox, oy, 60, 90, 130, 300, fill=(70, 50, 120), label="slots")
            box(d, ox, oy, 230, 110, 700, 240, fill=(60, 60, 70), label="cards (PC layout)")
    foot = ["Schematic: a short PC window (1000 x 480 px, mouse + keyboard). EquipViewV5 picks the phone layout by height alone (< 500 px).",
            "OFF (today): this PC window gets the phone layout (bigger slots, list shifted right).",
            "ON (EquipViewV5 attribute PhoneTouchOnly): a short screen is a phone only on a touch-first device (UserInputService.PreferredInput",
            "when the engine has it, else touch with no mouse), so this window keeps the PC layout. Phones and tablets are unchanged."]
    d = ImageDraw.Draw(img)
    d.text((PAD, 18), "Loadout frame: phone layout only on touch (client_ui_meta #36)", fill=(20, 20, 24), font=F_T)
    for i, (sub, on) in enumerate([("OFF (today): phone layout", False), ("ON: EquipViewV5 PhoneTouchOnly", True)]):
        ox = PAD + i * (pw + PAD)
        d.text((ox, TITLE_H - 26), sub, fill=(170, 30, 30) if not on else (20, 120, 50), font=F_L)
        d.rounded_rectangle([ox - 6, TITLE_H - 6, ox + pw + 6, TITLE_H + ph + 6], radius=10, fill=(150, 150, 160))
        draw(d, ox, TITLE_H, on)
    y = TITLE_H + ph + 22
    for line in foot:
        d.text((PAD, y), line, fill=(40, 40, 46), font=F_S)
        y += 19
    img.save(os.path.join(OUT, "r7_equip_PhoneTouchOnly.png"))
    W, H = saved

toast()
stick()
wheel()
missions()
equip_back()
equip_phone()
print("wrote", sorted(p for p in os.listdir(OUT) if p.startswith("r7_")))
