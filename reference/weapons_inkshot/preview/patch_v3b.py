# Plan v3, part 2 (run after patch_v3.py): device screens, the new demos (open, buttons, scaling, walkthrough) and their
# captions / steps, the fit() that knows about devices, and the stage CSS for all of it.
import os, re

HERE = os.path.dirname(os.path.abspath(__file__))
P = os.path.join(HERE, "src", "weapons.js")
src = open(P, encoding="utf-8").read()

def rep(old, new, count=1):
    global src
    n = src.count(old)
    if n != count:
        raise SystemExit(f"expected {count} x, found {n}:\n{old[:160]}")
    src = src.replace(old, new)

def rep_re(pat, new, count=1):
    global src
    found = re.findall(pat, src, flags=re.S)
    if len(found) != count:
        raise SystemExit(f"regex expected {count}, found {len(found)}: {pat[:120]}")
    src = re.sub(pat, new, src, flags=re.S)

# ---------------------------------------------------------------- screens (devices)
DEVICE_CODE = r'''
// ---------------------------------------------------------------- screens (PLAN §8): one board on every device
// The panel fits the whole screen and the content (x 31-1892, y 76-1015 of the board) fits the device's safe area:
//   s = min(W / 1920, H / 1080, safeW / 1861, safeH / 939), centred, then nudged so the content clears the insets.
// Insets are [left, top, right, bottom] in the device's own units (what Roblox reports as DeviceSafeInsets).
const DEVICES = {
  pc: { name: "PC monitor", w: 1920, h: 1080, ins: [0, 0, 0, 0], u: "px", bz: 16, r: 8, topbar: true, note: "Fills the screen" },
  ultrawide: { name: "Ultrawide monitor", w: 3440, h: 1440, ins: [0, 0, 0, 0], u: "px", bz: 16, r: 8, topbar: true, note: "16:9 in the middle, the lobby at the sides" },
  ipad: { name: "iPad Air", w: 1180, h: 820, ins: [0, 0, 0, 20], u: "pt", bz: 26, r: 30, home: true, note: "Fits the width, clear of the home bar" },
  iphone: { name: "iPhone 15", w: 852, h: 393, ins: [59, 0, 59, 21], u: "pt", bz: 16, r: 52, island: true, home: true, phone: true, note: "Phone mode: fills the height, content inside the safe area" },
  android: { name: "Android phone (20:9)", w: 800, h: 360, ins: [32, 0, 0, 0], u: "dp", bz: 14, r: 38, hole: true, phone: true, note: "Phone mode: content clear of the camera" },
  deck: { name: "Steam Deck", w: 1280, h: 800, ins: [0, 0, 0, 0], u: "px", bz: 30, r: 16, note: "16:10: thin strips of lobby above and below" },
  tv: { name: "TV (Xbox / PlayStation)", w: 1920, h: 1080, ins: [96, 54, 96, 54], u: "px", bz: 12, r: 4, note: "Content inside the 5 % TV-safe area" },
};
const DEV = { name: "off", user: "off", at: -10 };
function boardFor(d) {
  const [l, tp, r, b] = d.ins, sw = d.w - l - r, sh = d.h - tp - b;
  const s = Math.min(d.w / W, d.h / H, sw / 1861, sh / 939);
  const x = clamp((d.w - W * s) / 2, l - 31 * s, d.w - r - 1892 * s), y = clamp((d.h - H * s) / 2, tp - 76 * s, d.h - b - 1015 * s);
  return { s, x, y };
}
function devDom() {
  if (DEV.area) return;
  DEV.area = el("div", "devarea", wrapE); wrapE.insertBefore(DEV.area, demoUI);
  DEV.body = el("div", "devbody", DEV.area);
  DEV.screen = el("div", "devscreen", DEV.body); DEV.screen.style.backgroundImage = `url(${ASSET("bg_lobby.jpg")})`;
  DEV.dim = el("div", "devdim", DEV.screen);
  DEV.deco = el("div", "devdeco", DEV.screen);
  DEV.safe = el("div", "devsafe", DEV.deco, "<span>SAFE AREA</span>");
  DEV.topbar = el("div", "devtopbar", DEV.deco, "<i></i><i></i>");
  DEV.island = el("div", "devisland", DEV.deco); DEV.hole = el("div", "devhole", DEV.deco); DEV.home = el("div", "devhome", DEV.deco);
  DEV.label = el("div", "devlabel", demoUI, "<b></b><span></span>");
}
function setDevice(name, quiet = false) {
  if (!DEVICES[name]) name = "off";
  devDom();
  DEV.name = name; DEV.at = S ? S.t : 0;
  const d = DEVICES[name], on = !!d;
  PHONE = !!(d && d.phone);
  stage.classList.toggle("phone", PHONE); cursorE.classList.toggle("touch", PHONE);
  setD(DEV.area, on); setD(DEV.label, on);
  if (on && stage.parentElement !== DEV.screen) DEV.screen.insertBefore(stage, DEV.deco);
  if (!on && stage.parentElement !== wrapE) wrapE.insertBefore(stage, DEV.area);
  if (on) {
    const B = boardFor(d), body = 22.1 * B.s * (PHONE ? 26 / 22.1 : 1);
    setTx(DEV.label.firstChild, `${d.name} · ${d.w} × ${d.h} ${d.u}`);
    setTx(DEV.label.lastChild, `${d.note} · board ×${B.s.toFixed(2)} · body text ${body.toFixed(1)} ${d.u === "px" ? "px" : "pt"}`);
    setD(DEV.safe, d.ins.some((v) => v > 0)); setD(DEV.topbar, !!d.topbar); setD(DEV.island, !!d.island); setD(DEV.hole, !!d.hole); setD(DEV.home, !!d.home);
  }
  fit();
  if (S && !quiet) render();
}
function layoutDevice() {
  const d = DEVICES[DEV.name]; if (!d) return;
  const Ww = wrapE.clientWidth, Wh = wrapE.clientHeight || (Ww * 9) / 16;
  const aw = Ww * 0.9, ah = Wh * 0.78, k = Math.min(aw / (d.w + 2 * d.bz), ah / (d.h + 2 * d.bz));
  const bw = (d.w + 2 * d.bz) * k, bh = (d.h + 2 * d.bz) * k;
  Object.assign(DEV.body.style, { left: f3((Ww - bw) / 2) + "px", top: f3(Wh * 0.165 + (ah - bh) / 2) + "px", width: f3(bw) + "px", height: f3(bh) + "px", padding: f3(d.bz * k) + "px", borderRadius: f3((d.r + d.bz) * k) + "px" });
  Object.assign(DEV.screen.style, { width: f3(d.w * k) + "px", height: f3(d.h * k) + "px", borderRadius: f3(d.r * k) + "px" });
  const B = boardFor(d);
  stage.style.transform = `translate(${f3(B.x * k)}px, ${f3(B.y * k)}px) scale(${f3(B.s * k)})`;
  const [l, tp, r, b] = d.ins;
  Object.assign(DEV.safe.style, { left: f3(l * k) + "px", top: f3(tp * k) + "px", width: f3((d.w - l - r) * k) + "px", height: f3((d.h - tp - b) * k) + "px" });
  Object.assign(DEV.island.style, { left: f3(11 * k) + "px", top: f3((d.h / 2 - 62) * k) + "px", width: f3(34 * k) + "px", height: f3(124 * k) + "px", borderRadius: f3(17 * k) + "px" });
  Object.assign(DEV.hole.style, { left: f3(12 * k) + "px", top: f3((d.h / 2 - 9) * k) + "px", width: f3(18 * k) + "px", height: f3(18 * k) + "px" });
  Object.assign(DEV.home.style, { left: f3((d.w / 2 - 105) * k) + "px", top: f3((d.h - 11) * k) + "px", width: f3(210 * k) + "px", height: f3(5 * k) + "px", borderRadius: f3(3 * k) + "px" });
  Object.assign(DEV.topbar.style, { left: f3(12 * k) + "px", top: f3(12 * k) + "px", gap: f3(8 * k) + "px" });   // Roblox's own buttons, 44 px
  DEV.topbar.querySelectorAll("i").forEach((i) => Object.assign(i.style, { width: f3(44 * k) + "px", height: f3(44 * k) + "px", borderRadius: f3(12 * k) + "px" }));
}
function renderDevice(t) {
  if (DEV.name === "off") return;
  const age = t - DEV.at, u = outBack(seg(age, 0, 0.4), 1.6);
  setT(DEV.body, `scale(${f3(lerp(0.93, 1, u))})`); setO(DEV.body, seg(age, 0, 0.15));
  setO(DEV.label, seg(age, 0.05, 0.2)); setT(DEV.label, `translate(-50%, ${f3(-14 * (1 - outCubic(seg(age, 0.05, 0.3))))}px)`);
}

// ---------------------------------------------------------------- demo driver (cursor, keys, captions)'''
rep("""
// ---------------------------------------------------------------- demo driver (cursor, keys, captions)""", DEVICE_CODE)

# ---------------------------------------------------------------- demos
NEW_OPEN = '''  open: { start: { open: false, cx: 1500, cy: 760 }, dur: 12.6, ev: [
    D(0.4, { move: "lobbybtn", dur: 0.7 }), D(1.5, { click: true }),
    D(4.0, { move: "card:InkShotgun", dur: 0.6 }), D(4.9, { move: "card:InkSniper", dur: 0.5 }), D(5.7, { move: "card:InkBurstRifle", dur: 0.5 }),
    D(6.6, { move: { x: 1480, y: 600 }, dur: 0.8 }),
    D(9.2, { move: "close", dur: 0.7 }), D(10.4, { click: true }),
    D(11.3, { move: { x: 780, y: 800 }, dur: 0.8 }),
  ] },
  walkthrough: { start: { open: false, cx: 1500, cy: 760 }, dur: 98.4, ev: [
    D(0.6, { move: "lobbybtn", dur: 0.7 }), D(1.8, { click: true }), D(4.6, { move: { x: 1600, y: 740 }, dur: 0.8 }),
    D(6.4, { do: (S) => { S.pins = { at: S.t, gap: 0.42, until: S.t + 7.8 }; } }),
    D(15.0, { move: "card:InkShotgun", dur: 0.6 }), D(15.8, { click: true }),
    D(17.4, { move: "card:InkBurstRifle", dur: 0.5 }), D(18.0, { click: true }),
    D(19.6, { move: "card:InkAK", dur: 0.5 }), D(20.2, { click: true }),
    D(21.4, { move: "tab:Secondary", dur: 0.5 }), D(22.0, { click: true }),
    D(23.2, { move: "tab:Utility", dur: 0.4 }), D(23.7, { click: true }),
    D(24.9, { move: "tab:Ability", dur: 0.4 }), D(25.4, { click: true }),
    D(26.8, { move: "tab:Primary", dur: 0.5 }), D(27.4, { click: true }),
    D(28.6, { move: "dd:rarity", dur: 0.5 }), D(29.2, { click: true }), D(29.9, { move: "opt:rarity:HIGHEST", dur: 0.35 }), D(30.4, { click: true }),
    D(31.6, { move: "dd:owned", dur: 0.5 }), D(32.2, { click: true }), D(32.9, { move: "opt:owned:OWNED", dur: 0.35 }), D(33.4, { click: true }),
    D(34.6, { move: "dd:owned", dur: 0.4 }), D(35.1, { click: true }), D(35.7, { move: "opt:owned:ALL", dur: 0.3 }), D(36.1, { click: true }),
    D(37.2, { move: "search", dur: 0.5 }), D(37.8, { click: true }), ...TYPE(38.2, "rpg", 0.14),
    D(40.4, { key: "Back", chip: "Backspace / B", what: "clear the search" }),
    D(41.8, { move: "card:InkSniper", dur: 0.5 }), D(42.4, { click: true }), D(43.2, { move: "btn:buy", dur: 0.5 }), D(43.9, { click: true }),
    D(45.4, { move: "card:InkBurstRifle", dur: 0.5 }), D(46.0, { click: true }), D(46.8, { move: "btn:buy", dur: 0.4 }), D(47.4, { click: true }), D(48.3, { click: true }),
    D(50.6, { move: "btn:equip", dur: 0.4 }), D(51.2, { click: true }),
    D(52.6, { move: "card:InkAK", dur: 0.5 }), D(53.2, { click: true }), D(54.0, { move: "btn:skins", dur: 0.4 }), D(54.6, { click: true }),
    D(55.8, { move: "card:InkAK_Chalk", dur: 0.5 }), D(56.4, { click: true }),
    D(57.2, { move: "card:InkAK_RicePaper", dur: 0.5 }), D(57.8, { click: true }), D(58.6, { move: "btn:equip", dur: 0.4 }), D(59.2, { click: true }),
    D(60.0, { move: "card:InkAK_Wildstyle", dur: 0.5 }), D(60.6, { click: true }), D(61.3, { move: "btn:source", dur: 0.4 }), D(61.9, { click: true }),
    D(62.7, { move: "btn:weapons", dur: 0.4 }), D(63.3, { click: true }),
    D(64.2, { move: "pas:1", dur: 0.5 }), D(65.6, { move: "pas:0", dur: 0.4 }), D(66.4, { click: true }), D(67.4, { click: true }),
    D(68.4, { move: "info", dur: 0.5 }), D(69.2, { click: true }), D(70.6, { click: true }),
    D(71.8, { move: "btn:preview", dur: 0.5 }), D(72.6, { click: true }),
    D(74.0, { move: { x: 960, y: 520 }, dur: 0.5 }), D(74.7, { click: true }), D(75.1, { click: true }),
    D(76.2, { key: "Backspace", chip: "Backspace", what: "back to the list" }),
    D(78.4, { do: (S) => { S.hideCursor = true; } }),
    D(78.6, { key: "PadRight", chip: "D-pad →", what: "next card" }), D(79.4, { key: "PadRight", chip: "D-pad →", what: "next card" }),
    D(80.2, { key: "PadRB", chip: "RB", what: "next tab" }), D(81.1, { key: "PadLB", chip: "LB", what: "previous tab" }),
    D(82.0, { key: "PadA", chip: "A", what: "to its buttons" }), D(82.9, { key: "PadUp", chip: "D-pad ↑", what: "the passives" }),
    D(84.0, { key: "PadB", chip: "B", what: "back to the card" }),
    D(85.6, { do: (S) => { S.hideCursor = false; S.pad = false; } }),
    D(86.0, { do: () => setDevice("iphone") }), D(87.0, { move: "card:InkShotgun", dur: 0.6 }), D(87.8, { click: true }),
    D(88.8, { move: "pas:0", dur: 0.5 }), D(89.5, { click: true }), D(90.9, { click: true }),
    D(92.4, { do: () => setDevice("off") }),
    D(93.6, { move: "close", dur: 0.6 }), D(94.6, { click: true }), D(95.6, { move: "lobbybtn", dur: 0.7 }),
  ] },
  buttons: { start: { open: true, cx: 1500, cy: 640 }, dur: 57.0, ev: [
    D(0.4, { move: "close", dur: 0.6 }),
    D(2.6, { move: "add:coin", dur: 0.6 }), D(4.0, { click: true }),
    D(5.4, { move: "add:gem", dur: 0.5 }), D(6.6, { click: true }),
    D(7.8, { move: "tab:Secondary", dur: 0.6 }), D(9.1, { click: true }),
    D(10.6, { move: "tab:Primary", dur: 0.5 }), D(11.4, { click: true }),
    D(12.6, { move: "dd:rarity", dur: 0.5 }), D(13.8, { click: true }),
    D(14.4, { move: "opt:rarity:HIGHEST", dur: 0.35 }), D(15.2, { move: "opt:rarity:LOWEST", dur: 0.3 }), D(15.8, { move: "opt:rarity:HIGHEST", dur: 0.3 }), D(16.4, { click: true }),
    D(17.6, { move: "search", dur: 0.5 }), D(18.6, { click: true }), ...TYPE(19.0, "sh", 0.3),
    D(20.3, { key: "Back", chip: "Backspace / B", what: "clear the search" }),
    D(21.0, { move: "card:InkShotgun", dur: 0.6 }), D(22.6, { click: true }),
    D(23.8, { move: "btn:equip", dur: 0.5 }), D(25.0, { click: true }), D(26.1, { click: true }),
    D(27.0, { move: "btn:skins", dur: 0.4 }), D(28.0, { click: true }),
    D(29.4, { move: "btn:weapons", dur: 0.4 }), D(30.0, { click: true }),
    D(31.0, { move: "btn:preview", dur: 0.4 }), D(32.0, { click: true }),
    D(33.4, { move: "tryback", dur: 0.5 }), D(34.4, { click: true }),
    D(35.6, { move: "card:InkBurstRifle", dur: 0.6 }), D(36.4, { click: true }),
    D(37.2, { move: "btn:buy", dur: 0.4 }), D(38.2, { click: true }), D(39.2, { click: true }),
    D(41.6, { move: "card:InkAK", dur: 0.6 }), D(42.3, { click: true }),
    D(43.0, { move: "pas:0", dur: 0.5 }), D(44.4, { click: true }), D(45.6, { click: true }),
    D(46.6, { move: "info", dur: 0.5 }), D(47.8, { click: true }), D(49.0, { click: true }),
    D(50.0, { move: "close", dur: 0.5 }), D(51.2, { click: true }),
    D(52.2, { move: "lobbybtn", dur: 0.6 }), D(53.6, { click: true }),
    D(55.4, { move: { x: 1480, y: 640 }, dur: 0.8 }),
  ] },
  scaling: { start: { open: true, device: "pc", cx: 1300, cy: 700 }, dur: 41.2, ev: [
    D(1.0, { move: "card:InkShotgun", dur: 0.6 }), D(1.8, { click: true }),
    D(4.8, { do: () => setDevice("ultrawide") }), D(5.8, { move: "tab:Secondary", dur: 0.6 }), D(6.6, { click: true }),
    D(9.6, { do: () => setDevice("ipad") }), D(10.6, { move: "tab:Primary", dur: 0.6 }), D(11.4, { click: true }), D(12.4, { move: "card:InkSniper", dur: 0.5 }), D(13.0, { click: true }),
    D(15.4, { do: () => setDevice("iphone") }), D(16.4, { move: "card:InkAK", dur: 0.6 }), D(17.2, { click: true }),
    D(18.4, { move: "pas:0", dur: 0.6 }), D(19.2, { click: true }), D(20.8, { click: true }),
    D(22.6, { do: () => setDevice("android") }), D(23.6, { move: "btn:skins", dur: 0.6 }), D(24.4, { click: true }), D(25.8, { move: "btn:weapons", dur: 0.5 }), D(26.5, { click: true }),
    D(28.6, { do: (S) => { setDevice("deck"); S.hideCursor = true; } }),
    D(29.6, { key: "PadRight", chip: "D-pad →", what: "next card" }), D(30.4, { key: "PadRB", chip: "RB", what: "next tab" }), D(31.4, { key: "PadLB", chip: "LB", what: "previous tab" }),
    D(33.6, { do: () => setDevice("tv") }), D(34.6, { key: "PadRight", chip: "D-pad →", what: "next card" }), D(35.4, { key: "PadA", chip: "A", what: "to its buttons" }), D(36.4, { key: "PadUp", chip: "D-pad ↑", what: "the passives" }),
    D(38.6, { do: (S) => { setDevice("pc"); S.hideCursor = false; S.pad = false; } }), D(39.4, { move: { x: 1480, y: 640 }, dur: 0.7 }),
  ] },'''
rep_re(r"""  open: \{ start: \{ open: false, cx: 1500, cy: 760 \}, dur: 13\.0, ev: \[.*?\n  \] \},\n""", NEW_OPEN.replace("\\", "\\\\") + "\n")
rep_re(r"""  goo: \{ start: \{ open: false, cx: 1500, cy: 760 \}, dur: 23\.2, slow: 0\.4, ev: \[.*?\n  \] \},\n""", "")

NEW_CAPS = '''  open: [
    [0.2, 1.5, "The lobby: hover WEAPONS and it lifts, a shine runs across it"],
    [1.5, 3.9, "Click: the panel grows out of the button like a goo blob, lands with a wobble, then everything drops in like a list"],
    [3.9, 6.6, "Hover a card: it lifts, leans toward the pointer, and a shine runs over it"],
    [6.6, 9.2, "Idle: the title and the + buttons glint now and then, the gun bobs on its ink splat"],
    [9.2, 12.6, "✕: the X turns on hover · a click splashes red ink, the content falls, the panel shrinks back into WEAPONS"],
  ],
  walkthrough: [
    [0.2, 6.2, "From the lobby: WEAPONS grows into the screen like a goo blob, then everything drops in like a list"],
    [6.4, 10.4, "The header: title, coins + and gems + (coming soon), ✕ · then tabs, sort + filter, search and the cards"],
    [10.4, 14.6, "The details: name + tags, stats, level (kills), passives, the gun, the buttons, the description, ⓘ"],
    [14.8, 18.0, "Click a card: the white frame gloops over, the stats re-count against what's equipped (▲ ▼)"],
    [18.0, 21.2, "A locked one shows its coin price; the padlock drops onto the gun"],
    [21.4, 28.4, "Four tabs: PRIMARY · SECONDARY · UTILITY · ABILITIES (two SOON slots); the white pill gloops along"],
    [28.6, 36.9, "RARITY re-sorts the cards (they slide) · OWNED hides what you don't have (they melt) · ALL brings them back"],
    [37.1, 41.5, "Search finds any weapon or ability in any tab · Backspace / B clears it"],
    [41.7, 45.3, "Not enough coins: the button shakes, the counter blinks red, a toast says how many more you need"],
    [45.3, 50.4, "BUY: the first press asks SURE?, the second buys: coins fly over, the ink drains, the padlock pops"],
    [50.4, 52.2, "EQUIP: the tick splats on, the label rolls to EQUIPPED"],
    [52.4, 57.0, "SKINS flips the cards to the gun's 14 skins · a NEW tag pops off once you've seen it"],
    [57.0, 60.0, "Equip one you own: the gun, its card and its tab all wear it"],
    [60.0, 63.8, "A locked skin names the crate it drops from · WEAPONS flips back"],
    [64.0, 68.2, "Passives: hover for what it does and its numbers · two at a time · gold pours in or drains out"],
    [68.2, 71.6, "ⓘ flips the description to the extra numbers, and back"],
    [71.8, 78.4, "PREVIEW: an ink splat wipes you into the try-out room · Backspace / B wipes you back, as you left it"],
    [78.6, 85.8, "On a controller: the focus ring, LB / RB for tabs, A presses, B goes back, the prompt bar on top"],
    [86.0, 93.2, "On a phone: the same screen filling the height inside the safe area · taps, and bigger small text"],
    [93.4, 98.4, "✕: red ink, the content falls away, the panel shrinks back into WEAPONS"],
  ],
  buttons: [
    [0.3, 2.6, "✕ · hover: lifts ×1.05 and the X turns 90° (0.16 s) · a shine runs across"],
    [2.6, 5.3, "Coins + · hover: ×1.12, the + turns · press: squash, gold ink, the coin hops · \\"coming soon\\""],
    [5.3, 7.7, "Gems + · the same in blue (both stay \\"coming soon\\" until you say)"],
    [7.7, 12.5, "Tab · hover: lifts 3 px, its icon wiggles · press: white ink, the pill gloops over"],
    [12.5, 14.4, "RARITY · hover: the arrow bobs, a shine runs · press: the arrow flips, the list pours open"],
    [14.4, 17.5, "Options · a highlight slides under the pointer · a pick rolls the value: LOWEST → HIGHEST"],
    [17.5, 20.9, "Search · hover: the magnifier tilts · press: the ring draws in · each letter pops · Back clears"],
    [20.9, 23.8, "Card · hover: lifts, leans toward the pointer, a shine · press: squash, a splash in its rarity's ink"],
    [23.8, 27.0, "EQUIP · hover: lifts and brightens · press: green ink, the label rolls to EQUIPPED · EQUIPPED just wiggles"],
    [27.0, 31.0, "SKINS / WEAPONS · blue ink, the cards flip to the skins and back"],
    [31.0, 35.6, "PREVIEW · purple ink, the splat wipe into the try-out room · BACK: red ink, the wipe back"],
    [35.6, 41.6, "Price · glints every 4 s · press 1 rolls it to SURE? · press 2: BUYING… (the dots bounce), bought"],
    [41.6, 46.6, "Passive badge · hover: grows, wobbles, the tooltip unfolds · press: gold pours in or drains out"],
    [46.6, 50.0, "ⓘ · hover: wiggles and glows · press: gold ink, the description flips to the extra numbers"],
    [50.0, 52.2, "✕ · red ink, the content falls, the panel shrinks back into WEAPONS"],
    [52.2, 57.0, "WEAPONS in the lobby · hover: lifts with a shine · press: blue ink, the panel grows out of it again"],
  ],
  scaling: [
    [0.2, 4.6, "PC 1920 × 1080: the panel fills the screen; Roblox's own buttons sit in its empty top-left corner"],
    [4.8, 9.4, "Ultrawide 3440 × 1440: the board stays 16:9 in the middle (×1.33); the dimmed lobby shows at the sides"],
    [9.6, 15.2, "iPad 1180 × 820 pt: fits the width (×0.61), the lobby above and below, clear of the home bar"],
    [15.4, 18.6, "iPhone 15: the panel fills the height (×0.36), the content stays inside the island and home-bar insets"],
    [18.6, 22.4, "Phone mode: small texts grow 18–30 %, taps instead of hover (a first tap opens a passive's tooltip)"],
    [22.6, 28.4, "Android 20:9 (×0.33), clear of the camera hole · every button keeps its motion"],
    [28.6, 33.4, "Steam Deck 1280 × 800 (×0.67), played with the pad: the focus ring and the prompt bar"],
    [33.6, 38.4, "TV: everything that matters sits inside the 5 % TV-safe area (×0.93)"],
    [38.6, 41.2, "One board, scaled to every screen: nothing moves, nothing is cut off, every line stays in proportion"],
  ],'''
rep_re(r"""  open: \[\n    \[0\.2, 1\.9, "WEAPONS in the lobby: the slime pours in from the edges"\],.*?\n  \],\n""", NEW_CAPS.replace("\\", "\\\\") + "\n")
rep_re(r"""  goo: \[\n.*?\n  \],\n""", "")
rep("""    [10.5, 15.5, "✕ (or Backspace / B): the drips pull up, the slime squeezes out, back to the lobby"],""",
    """    [10.5, 15.5, "✕ (or Backspace / B): the content falls away and the panel shrinks back into WEAPONS"],""")

# the walkthrough's step chip
rep("""const DURATIONS = Object.fromEntries(""", """const STEPS = { walkthrough: [
  [0, 6.2, "STEP 1 / 13", "Open it from the lobby"], [6.2, 14.6, "STEP 2 / 13", "The parts"], [14.6, 21.2, "STEP 3 / 13", "Pick a card"],
  [21.2, 28.4, "STEP 4 / 13", "Tabs"], [28.4, 36.9, "STEP 5 / 13", "Sort and filter"], [36.9, 41.5, "STEP 6 / 13", "Search"],
  [41.5, 52.2, "STEP 7 / 13", "Buy and equip"], [52.2, 63.8, "STEP 8 / 13", "Skins"], [63.8, 71.6, "STEP 9 / 13", "Passives and ⓘ"],
  [71.6, 78.4, "STEP 10 / 13", "PREVIEW"], [78.4, 85.8, "STEP 11 / 13", "Console"], [85.8, 93.2, "STEP 12 / 13", "Phone"],
  [93.2, 98.4, "STEP 13 / 13", "Close"],
] };
const DURATIONS = Object.fromEntries(""")

# fit(): devices
rep("""function fit() { const wrap = document.getElementById("stageWrap"); if (!wrap) return; const k = wrap.clientWidth / W; stage.dataset.k = k; stage.style.setProperty("--k", k); }""",
    """function fit() {
  const kw = (wrapE.clientWidth || W) / W;
  demoUI.style.setProperty("--kw", kw);
  if (DEV.name !== "off") { layoutDevice(); return; }
  stage.style.transform = ""; stage.dataset.k = kw; stage.style.setProperty("--k", kw);
}""")

# live page: the screen buttons
rep("""  const reset = document.getElementById("resetBtn"); if (reset) reset.addEventListener("click", () => resetScene({ open: true }));""",
    """  const reset = document.getElementById("resetBtn"); if (reset) reset.addEventListener("click", () => resetScene({ open: true }));
  document.querySelectorAll("[data-dev]").forEach((b) => b.addEventListener("click", () => {
    DEV.user = b.dataset.dev; if (S.demo) endDemo(); else setDevice(DEV.user);
    document.querySelectorAll("[data-dev]").forEach((x) => x.setAttribute("aria-pressed", x === b ? "true" : "false"));
  }));""")

# window.__lo: devices + pins for stills
rep("""  durations: DURATIONS,
  state: () => S,""", """  durations: DURATIONS,
  state: () => S,
  device(name) { setDevice(name); return DEV.name; },
  pins(on = true) { S.pins = on ? { at: S.t - 20, gap: 0, until: 0 } : null; render(); return !!S.pins; },""")

rep("""  if (k === "add") return a === "coin" ? { x: 1424, y: 110 } : { x: 1696, y: 110 };""", """  if (k === "add") return a === "coin" ? { x: 1408, y: 109 } : { x: 1679, y: 109 };""")
rep("""      c.bornAt = S.t + (how === "flip" ? 0.16 + i * 0.045 : how === "open" ? 0.85 + i * 0.07 : 0.18 + i * 0.055);""",
    """      c.bornAt = (how === "open" ? S.openAt : S.t) + (how === "flip" ? 0.16 + i * 0.045 : how === "open" ? 0.85 + i * 0.07 : 0.18 + i * 0.055);   // the opening's cards wait for the panel""")

open(P, "w", encoding="utf-8").write(src)
print("patched", P, len(src), "bytes")

# ---------------------------------------------------------------- stage CSS
C = os.path.join(HERE, "stage.css")
css = open(C, encoding="utf-8").read()
if "plan v3" not in css:
    css += r'''
/* ---------------------------------------------------------------- plan v3 (2026-10-29) */
/* the panel (Figma "Background" 1404:445): the game view, a 10 px #BFBFBF inside edge, 50 px corners */
.W .panel { position: absolute; left: 0; top: 0; width: 1920px; height: 1080px; border-radius: 50px; overflow: hidden; transform-origin: 0 0; }
.W .panel .jelly { position: absolute; inset: 0; background: linear-gradient(#5ab8ff, #1f6de6); opacity: 0; }
.W .panel .edge { position: absolute; inset: 0; border: 10px solid #bfbfbf; border-radius: 50px; }
.scrdim { position: absolute; inset: 0; background: #08060f; opacity: 0; pointer-events: none; }
.tshine { position: absolute; pointer-events: none; opacity: 0; background-image: linear-gradient(100deg, rgba(255,255,255,0) 40%, rgba(255,255,255,.95) 50%, rgba(255,255,255,0) 60%);
  background-repeat: no-repeat; background-size: 300% 100%; }
/* ✕ (Figma "Close Button" 1404:660) */
.xbtn { position: absolute; border-radius: 3.9px; background: linear-gradient(#ff3d5e, #e8163f); transform-origin: 50% 50%; overflow: hidden; }
.xbtn .x { position: absolute; inset: 0; display: flex; align-items: center; justify-content: center; }
.cur .plus { position: absolute; inset: 0; display: flex; align-items: center; justify-content: center; }
/* the shine sweep every button gets on hover */
.shw { position: absolute; inset: 0; overflow: hidden; border-radius: inherit; pointer-events: none; z-index: 4; }
.shw .sh { position: absolute; top: -30%; bottom: -30%; left: 0; width: 46%; background: linear-gradient(90deg, rgba(255,255,255,0), rgba(255,255,255,.5) 50%, rgba(255,255,255,0));
  transform: translateX(-130%) skewX(-18deg); }
.ab .lw { position: absolute; inset: 0; overflow: hidden; border-radius: inherit; }
.ab .tx .bd { display: inline-block; }
.bx .vb { overflow: hidden; }
.dd .hi { position: absolute; left: 4px; height: 24px; border-radius: 3px; background: rgba(255, 255, 255, .22); opacity: 0; }
.popring { position: absolute; border: 4px solid #fff; border-radius: 50%; pointer-events: none; opacity: 0; }
/* the demo layer (captions, chips, the step chip, pins) sits on the preview, not on the board */
.demoui { position: absolute; left: 0; top: 0; width: 1920px; height: 1080px; transform-origin: 0 0; transform: scale(var(--kw, 1)); pointer-events: none; z-index: 60;
  font-family: "FredokaLocal", "Fredoka", "Nunito", system-ui, sans-serif; color: #fff; }
.demoui * { box-sizing: border-box; }
.stepchip { position: absolute; left: 24px; top: 18px; display: flex; align-items: center; gap: 12px; padding: 8px 18px 8px 8px; border-radius: 14px; background: rgba(10, 7, 18, .84);
  opacity: 0; font: 800 26px/1 "Nunito", system-ui, sans-serif; white-space: nowrap; }
.stepchip .n { padding: 7px 11px 6px; border-radius: 9px; background: #e512cf; font-size: 18px; letter-spacing: .05em; }
.pins { position: absolute; inset: 0; }
.pin { position: absolute; display: flex; align-items: center; gap: 8px; padding: 4px 14px 4px 4px; border-radius: 22px; background: rgba(10, 7, 18, .88);
  border: 2px solid rgba(255, 255, 255, .92); font: 800 21px/1 "Nunito", system-ui, sans-serif; white-space: nowrap; transform-origin: 0 50%; box-shadow: 0 4px 12px rgba(0, 0, 0, .4); }
.pin b { display: inline-flex; align-items: center; justify-content: center; width: 32px; height: 32px; border-radius: 50%; background: #ffe14a; color: #3a2600; font-size: 19px; }
/* screens (§8): the board on a device */
.devarea { position: absolute; inset: 0; background: radial-gradient(ellipse at 50% 28%, #2a1f45, #0a0712 72%); }
.devbody { position: absolute; background: linear-gradient(#1b1a20, #0d0c10); box-shadow: 0 18px 50px rgba(0, 0, 0, .55), inset 0 0 0 2px #34313d; transform-origin: 50% 50%; }
.devscreen { position: relative; overflow: hidden; background-size: cover; background-position: center; }
.devdim { position: absolute; inset: 0; background: #08060f; opacity: 0; }
.devdeco { position: absolute; inset: 0; pointer-events: none; z-index: 3; }
.devsafe { position: absolute; border: 2px dashed rgba(124, 255, 90, .8); border-radius: 6px; }
.devsafe span { position: absolute; right: 8px; bottom: 6px; font: 800 13px/1 "Nunito", system-ui, sans-serif; color: #7cff5a; letter-spacing: .08em; }
.devisland, .devhole { position: absolute; background: #000; }
.devhole { border-radius: 50%; }
.devhome { position: absolute; background: rgba(255, 255, 255, .85); }
.devtopbar { position: absolute; display: flex; }
.devtopbar i { display: block; background: rgba(20, 20, 24, .6); border: 1px solid rgba(255, 255, 255, .3); }
.devlabel { position: absolute; left: 50%; top: 22px; transform: translateX(-50%); text-align: center; white-space: nowrap; font-family: "Nunito", system-ui, sans-serif; color: #fff; }
.devlabel b { display: block; font-size: 38px; font-weight: 800; }
.devlabel span { display: block; margin-top: 8px; font-size: 24px; font-weight: 700; color: #cfc6ee; }
.cursor.touch svg { display: none; }
.cursor.touch::after { content: ""; position: absolute; left: -45px; top: -45px; width: 90px; height: 90px; border-radius: 50%; background: rgba(255, 255, 255, .32);
  border: 5px solid rgba(255, 255, 255, .92); box-shadow: 0 0 0 4px rgba(10, 7, 18, .35); }
/* phone mode (screens under 500 pt tall, §8): the small texts grow where they have room */
#stage.phone .stat .lb { font-size: 18px; top: -3px; }
#stage.phone .stat .val { font-size: 20px; top: 15px; }
#stage.phone .desc .tx { font-size: 26px; line-height: 44px; top: 14px; }
#stage.phone .desc .more { font-size: 24px; line-height: 36px; top: 22px; }
#stage.phone .card .nm { font-size: 21px; top: 147px; }
#stage.phone .ab .tx { font-size: 22.5px; top: 11px; }
#stage.phone .lvlp .xp { font-size: 15px; top: 15px; }
#stage.phone .pasnote { font-size: 15.5px; line-height: 20px; top: 362px; }
#stage.phone .toast .blob { height: 54px; border-radius: 27px; }
#stage.phone .toast .tx { font-size: 26px; top: 12px; }
#stage.phone .ptip { scale: 1.22; }
#stage.phone .bx .lb { font-size: 20px; top: 10px; }
#stage.phone .tag .type .tx { font-size: 23px; top: 8px; }
'''
    open(C, "w", encoding="utf-8").write(css)
    print("stage.css +v3")
