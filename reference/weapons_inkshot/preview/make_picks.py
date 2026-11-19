# The ★ picks gallery (2026-10-29, after "Show me what the recommended picks will look like in plan first"): one card per
# decision in PLAN §11 with a picture of its ★ pick, cut from stills of the preview (tools/render_picks.sh), and for the
# picks your Figma edits changed today the other option next to it. Writes figs/picks/*.webp + figs/picks/picks.html
# (build.py puts it on the page under "The ★ picks, shown").
# Run: python3 preview/make_picks.py <dir from tools/render_picks.sh>
import html, os, sys
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = sys.argv[1]
OUT = os.path.join(HERE, "figs", "picks")
os.makedirs(OUT, exist_ok=True)
FULL = (0, 0, 1920, 1080)
BUTTONS = (800, 808, 1660, 886)

def src(name):
    for p in (os.path.join(SRC, "frames", name + ".jpg"), os.path.join(SRC, name + ".jpg"), os.path.join(HERE, "figs", name)):
        if os.path.exists(p):
            return p
    raise SystemExit("missing still: " + name)

def tile(spec):
    name, box = spec
    im = Image.open(src(name)).convert("RGB")
    return im.crop(box) if box else im

def compose(tiles, out, height=None, mode="h"):
    ims = [tile(t) for t in tiles]
    if mode == "v":   # stacked: every tile at one width (for crops of very different shapes)
        w = min(900, max(im.width for im in ims)); gap = 10
        ims = [im.resize((w, max(1, round(im.height * w / im.width))), Image.LANCZOS) for im in ims]
        sheet = Image.new("RGB", (w, sum(im.height for im in ims) + gap * (len(ims) - 1)), (28, 20, 32))
        y = 0
        for im in ims:
            sheet.paste(im, (0, y)); y += im.height + gap
        sheet.save(os.path.join(OUT, out), quality=80, method=6)
        return out
    h = height or min(540, max(im.height for im in ims))
    ims = [im.resize((max(1, round(im.width * h / im.height)), h), Image.LANCZOS) for im in ims]
    gap = 10
    w = sum(im.width for im in ims) + gap * (len(ims) - 1)
    sheet = Image.new("RGB", (w, h), (28, 20, 32))
    x = 0
    for im in ims:
        sheet.paste(im, (x, 0)); x += im.width + gap
    if sheet.width > 1200:
        sheet = sheet.resize((1200, round(sheet.height * 1200 / sheet.width)), Image.LANCZOS)
    sheet.save(os.path.join(OUT, out), quality=80, method=6)
    return out

# (id, title, changed today?, the ★ pick in words, ★ picture tiles, [(other option, tiles)], [(video, seconds, label)])
CARDS = [
    ("D1", "Which screen it replaces", False, "Today's Weapons screen, same name: the lobby's WEAPONS button opens it. Today's V2 stays parked; one script brings it back.",
     [("walkthrough_1.95", FULL)], [], [("walkthrough", 1, "Walkthrough 0:01")]),
    ("D2", "Picking a slot", False, "Four tabs: PRIMARY, SECONDARY, UTILITY, ABILITIES, each showing your loadout's item in it.",
     [("owned_rest", (20, 150, 800, 282))], [], [("walkthrough", 21, "Walkthrough 0:21")]),
    ("D3", "Stats", False, "4 bars with the real numbers; DPS, headshot, fire mode, mag and reload behind ⓘ.",
     [("owned_rest", (812, 405, 1250, 680)), ("passives_20.60", (800, 875, 1905, 1020))], [], [("walkthrough", 15, "Walkthrough 0:15")]),
    ("D4", "Level", False, "Weapon mastery from kills: Level 2 at 10, 3 at 50, MAX at 150 (the passive unlocks).",
     [("owned_rest", (1505, 280, 1905, 425))], [], [("passives", 0, "Passives 0:00")]),
    ("D5", "Gems", True, "Your Buy With Gems, as drawn: SOON where the price goes, and \"Gems - coming soon\" until you give the word on currency.",
     [("locked_rest", BUTTONS)], [("B · a proposed gem price (coin price ÷ 10), greyed, not buyable", [("locked_gems_price", BUTTONS)]),
                                  ("C · no gem button until gems exist", [("locked_gems_hide", BUTTONS)])], [("buttons", 36, "Every button 0:36")]),
    ("D6", "How much goo", True, "Goo lives in the motion: the panel's blob, an ink splash on every press, the splat wipes, the list drips. Your frame stays clean.",
     [("walkthrough_1.95", FULL), ("preview_1.95", FULL)], [], [("open", 1, "Opening 0:01"), ("buttons", 0, "Every button 0:00")]),
    ("D7", "Card colours", False, "Your five card looks by rarity: grey Common, green Uncommon, blue Rare, pink Epic, gold Legendary.",
     [("owned_rest", (20, 300, 760, 500))], [], [("walkthrough", 6, "Walkthrough 0:06")]),
    ("D8", "Descriptions", False, "The game's own texts in your description panel.",
     [("owned_rest", (800, 875, 1905, 1020))], [], []),
    ("D9", "The big gun", False, "The real 3D model in your render box, tilted like your render, over its ink splat; drag to spin.",
     [("owned_rest", (1220, 360, 1700, 820))], [], [("walkthrough", 15, "Walkthrough 0:15")]),
    ("D10", "Leaving", False, "✕ closes: the panel shrinks back into WEAPONS. Backspace / B go back one step at a time (Esc is Roblox's menu).",
     [("walkthrough_95.15", FULL)], [], [("walkthrough", 93, "Walkthrough 1:33")]),
    ("D11", "Buy confirm", False, "Two presses: the first rolls the price to SURE? for 3 s, the second buys.",
     [("buttons_40.30", (790, 790, 1680, 900))], [], [("buy", 5, "Buying 0:05")]),
    ("D12", "PREVIEW", False, "Today's try-out room (test fire before you buy); back puts you where you were.",
     [("preview_4.00", FULL)], [], [("preview", 1, "PREVIEW 0:01")]),
    ("D13", "Skins", False, "SKINS flips the cards over to that gun's skins; WEAPONS flips them back.",
     [("skins_3.60", (0, 150, 1300, 1030))], [], [("skins", 1, "Skins 0:01")]),
    ("D14", "Phones", True, "The same board on every screen, with phone mode: bigger small texts, taps instead of hover.",
     [("dev_iphone.webp", None)], [("B · a separate phone layout (v2's mock-up, drawn with the old slime border)", [("phone_list.jpg", None)])], [("scaling", 15, "Every screen 0:15")]),
    ("D15", "The entrance", True, "The panel grows out of the WEAPONS button as a goo blob and wobbles as it lands; then the list drops in.",
     [("walkthrough_1.95", FULL)], [("B · today's splat wipe, then the list (the wipe looks like this)", [("preview_1.95", FULL)])], [("open", 1, "Opening 0:01")]),
    ("D17", "Open state", False, "Opens on PRIMARY with your loadout's weapon selected, LOWEST, ALL; back from PREVIEW keeps everything.",
     [("owned_rest", FULL)], [], [("walkthrough", 2, "Walkthrough 0:02")]),
    ("D18", "Abilities' Level panel", False, "None: kills aren't counted per ability, so abilities show no Level panel or passives.",
     [("browse_10.60", (800, 270, 1910, 700))], [], [("browse", 9, "Tabs, filters, search 0:09")]),
    ("D20", "Skins order", False, "Default, then the skins you own (rarest first), then the locked ones (rarest first).",
     [("skins_3.60", (20, 300, 790, 1030))], [], [("skins", 1, "Skins 0:01")]),
    ("D21", "NEW badges", False, "A NEW tag on a new skin or passive, pink dots on its card, tab and SKINS; gone once you've seen it.",
     [("owned_rest", (20, 150, 800, 500)), ("skins_2.40", (195, 295, 400, 500))], [], [("skins", 2, "Skins 0:02")]),
    ("D22", "A third passive", False, "Today's refusal: the badge shakes, \"Two passives at a time: turn one off first\".",
     [("passives_8.30", (1100, 120, 1910, 460))], [], [("passives", 6, "Passives 0:06")]),
    ("D23", "The ⓘ icon", False, "Flips the description to the extra numbers; green = changed by a passive you have on.",
     [("passives_20.60", (800, 875, 1905, 1020))], [], [("passives", 18, "Passives 0:18")]),
    ("D24", "More cards than fit", False, "The grid scrolls, with a pink scrollbar and a goo bounce at either end.",
     [("skins_8.60", (20, 290, 830, 1030))], [], [("skins", 7, "Skins 0:07")]),
    ("D25", "Console", False, "A goo focus ring over everything, and a prompt bar along the top.",
     [("gamepad_10.20", FULL)], [], [("gamepad", 0, "Console 0:00")]),
    ("D26", "X / Y shortcuts", True, "X = SKINS (it used to be EQUIP), Y = PREVIEW from anywhere, shown on the prompt bar.",
     [("gamepad_10.20", (430, 5, 1040, 62))], [], [("gamepad", 9, "Console 0:09")]),
    ("D27", "Card pictures", False, "Each gun shows the skin it wears on its card and its tab (here the AK in Rice Paper).",
     [("walkthrough_64.00", (20, 150, 800, 500))], [], [("walkthrough", 63, "Walkthrough 1:03")]),
    ("D28", "IN BUNDLE", False, "Opens that skin's own bundle card (today's opens the first bundle for the gun).",
     [("skins_14.40", (800, 110, 1910, 900))], [], [("skins", 13, "Skins 0:13")]),
    ("D29", "Server refusal", False, "A red toast with the server's reason; coins and the padlock stay as they were.",
     [("edge_8.50", (800, 110, 1910, 900))], [], [("edge", 6, "Edge cases 0:06")]),
    ("D31", "Passive tooltip on touch", False, "On a phone the first tap opens the tooltip, the second turns the passive on or off.",
     [("scaling_20.20", (1150, 250, 1650, 750))], [], [("scaling", 18, "Every screen 0:18")]),
    ("D33", "Badge colours", False, "Gold, your level bar's yellow: gold ring when unlocked, gold fill and a tick when on.",
     [("owned_rest", (1690, 340, 1905, 425))], [], [("passives", 8, "Passives 0:08")]),
    ("D34", "Button effects", False, "Every button: an eased hover lift with a shine, a squash-and-bounce press, an ink splash in its colour, labels that roll (here a + press and a skin being worn).",
     [("buttons_4.12", (1130, 40, 1480, 230)), ("buttons_26.90", (150, 280, 470, 540))], [], [("buttons", 0, "Every button 0:00")]),
    ("D35", "Idle glints", False, "A shine runs over the title every 7 s, the + buttons every 6 s, the price every 4 s.",
     [("open_3.25", (20, 60, 320, 175))], [], [("open", 6, "Opening 0:06")]),
    ("D36", "Cards lean", False, "A hovered card lifts and leans up to 3° toward the pointer.",
     [("owned_lean", (180, 295, 790, 520))], [], [("open", 4, "Opening 0:04")]),
    ("D37", "Small texts on PC", False, "Your frame's sizes on PC (left); phone mode makes the small ones bigger (right).",
     [("owned_rest", (812, 400, 1290, 690)), ("owned_phone_text", (812, 400, 1290, 690))], [], [("scaling", 18, "Every screen 0:18")]),
    ("D38", "Screen fit", False, "The panel fits the screen and everything that matters sits inside the safe area (dashed; here a TV).",
     [("dev_tv.webp", None)], [], [("scaling", 33, "Every screen 0:33")]),
    ("D39", "The lobby around the board", False, "Dimmed 50 % where the board doesn't reach (here an ultrawide monitor).",
     [("dev_ultrawide.webp", None)], [], [("scaling", 5, "Every screen 0:05")]),
    ("D40", "Button labels", True, "Your new number style for every label: white, black outline, 30 px.",
     [("owned_rest", BUTTONS)], [("B · the morning's smaller 18.6 px labels", [("owned_labels_small", BUTTONS)])], [("buttons", 23, "Every button 0:23")]),
    ("D41", "PREVIEW's colour", True, "Ink magenta, like its splat wipe, so it doesn't look like your purple gem button.",
     [("locked_rest", BUTTONS)], [("B · purple, as before (next to your gem button)", [("locked_preview_purple", BUTTONS)])], [("buttons", 31, "Every button 0:31")]),
    ("D42", "Equipping (your call)", True, "No Equip button: players pick their loadout when they join a match. An owned weapon shows SKINS · PREVIEW, the green tick means it's in your loadout, and a purchase says where to pick it.",
     [("owned_rest", (20, 300, 760, 500)), ("owned_rest", BUTTONS), ("buy_10.60", (830, 138, 1710, 262))], [], [("buy", 11, "Buying 0:11"), ("walkthrough", 50, "Walkthrough 0:50")]),
    ("D43", "Wearing a skin", True, "A press on a skin you own wears it on that gun (a click, Enter or pad A; moving the selection only selects). It's kept per gun, for whenever you pick that gun.",
     [("skins_5.30", (0, 130, 1760, 760))], [], [("skins", 4, "Skins 0:04"), ("buttons", 26, "Every button 0:26")]),
]
TEXT_ONLY = [
    ("D16", "The version line", "Dropped (today's small version text under the card)."),
    ("D19", "Sounds", "Only the game's existing AudioConfig cues; the ♪ chips in the videos name each one as it plays."),
    ("D30", "Hover sounds", "On buttons, tabs and passives; not on every card."),
    ("D32", "Switching loadouts here", "No: you pick your loadout when you join a match (the live loadout screen)."),
]

YOUR_CALL = {"D42"}
def esc(t): return html.escape(t, quote=True)
def mmss(s): return f"{s // 60}:{s % 60:02d}"
cards = []
for did, title, changed, star, tiles, alts, seeks in CARDS:
    a = compose(tiles, f"{did.lower()}_a.webp", height=300 if len(tiles) > 1 else None, mode="v" if did in ("D3", "D34", "D42") else "h")
    yours = did in YOUR_CALL   # the user's own decision, shown as they described it (not a recommendation)
    figs = [f'<figure class="pa"><img src="figs/picks/{a}" alt="{esc(did + " " + title + (", your decision: " if yours else ", the recommended pick: ") + star)}" loading="lazy"><figcaption>'
            + ('<span class="tagA">✓</span>your call' if yours else '<span class="tagA">★ A</span>recommended') + '</figcaption></figure>']
    for i, (label, atiles) in enumerate(alts):
        b = compose(atiles, f"{did.lower()}_{'bcd'[i]}.webp")
        figs.append(f'<figure class="pb"><img src="figs/picks/{b}" alt="{esc(did + " " + title + ", option " + label)}" loading="lazy"><figcaption>{esc(label)}</figcaption></figure>')
    seek = "".join(f'<a href="#videos" data-seek="{v}@{t}">▶ {esc(l)}</a>' for v, t, l in seeks)
    cards.append(f'<article class="pick{" changed" if changed else ""}" id="pick-{did.lower()}"><header><b>{did}</b><span class="t">{esc(title)}</span>'
                 + ('<span class="chg">changed today</span>' if changed else "") + f'</header><p class="pstar">{"✓" if yours else "★"} {esc(star)}</p>'
                 + f'<div class="pfigs{" alts" if alts else ""}{" strip" if did in ("D5", "D40", "D41") else ""}">' + "".join(figs) + "</div>" + (f'<p class="seek">{seek}</p>' if seek else "") + "</article>")
text = "".join(f'<li><b>{d}</b> {esc(t)}: <span>★ {esc(s)}</span></li>' for d, t, s in TEXT_ONLY)
out = ('<div class="picks">' + "".join(cards) + "</div>"
       + f'<div class="picks-text"><p>Four picks have nothing to look at:</p><ul class="tight">{text}</ul></div>')
open(os.path.join(OUT, "picks.html"), "w", encoding="utf-8").write(out)
n = len([f for f in os.listdir(OUT) if f.endswith(".webp")])
print(len(CARDS), "cards,", n, "pictures,", round(sum(os.path.getsize(os.path.join(OUT, f)) for f in os.listdir(OUT)) / 1e6, 2), "MB")
