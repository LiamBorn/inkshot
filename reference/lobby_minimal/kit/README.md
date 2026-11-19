# Lobby Minimal kit — how to build a screen preview

Worked example: `screens/shoppass/record.html` + `shoppass.js` (Shop + Pass). Copy its shape.

## Page
```html
<link rel="stylesheet" href="../../kit/kit.css">
<div id="stage"></div>
<script src="../../kit/kit.js"></script>
<script src="../../kit/ui.js"></script>
<script src="yourscreen.js"></script>
<script>K.boot();</script>
```
Open in a browser with `record.html?demo=<name>` to watch a demo play in real time (loops; `&captions=0`, `&phone=1`).
The built-in browser can't open file:// — check with `kit/record.mjs … frames` stills instead.

## Clock + values (kit.js)
- `K.demo(name, seconds, (S) => { … })` — build the DOM fresh under `S.stage` and schedule everything. Rebuilt on
  every replay, so keep all state inside the build function.
- `K.at(t, fn)` — run fn at t seconds. Inside a running event, `K.after(ms, fn)` schedules relative to now.
- `K.val(x)` — a tweened number: `.to(target, ms, ease, delayMs)` (delay 0 replaces queued tweens, delay > 0 queues),
  `.set(x)`, `.play(fn(p) → offset, ms)` (shapes like a shake), `.v` (current), `.b` (where it will rest).
  Eases: linear, outQuad, inQuad, outCubic, inCubic, inOutCubic, outBack.
- `K.onRender((t) => …)` — write styles from vals every frame. **Never use CSS transitions/animations** (kit.css
  disables them): frames must be a pure function of time.
- Helpers: `K.h(tag, cls, parent, html)`, `K.box(el, x, y, w, h)` (absolute px), `K.centre(el)`, `K.mix(hexA, hexB, p)`,
  `K.fmt(n)` (1,234), `K.clamp`. `K.W/K.H` = canvas size (1920 × 1080, phone 1097 × 507), `K.phone`.
- Demo overlays on `S`: `S.cursor.show(t, x, y)`, `S.cursor.move(t, target, ms)`, `S.cursor.click(t)`,
  `S.cursor.hide(t)`; `S.tap(t, target, fn, moveMs)` (move → click at t → fn at t); `S.hover(t, target, fn)`;
  `S.caption(t, title, sub, dur)` (bottom-left, recorded with captions on); `S.key(t, ["Q"], "Tabs", pad?)` (a key /
  pad-button press badge at the top centre); `S.tag(t, "Gamepad")` (input-mode tag). `target` = `[x, y]`, an element,
  or a function returning an element (resolved when the move starts — use a function for things built later).

## Components (ui.js) — all motions are the contract's K1–K10
- `UI.lobby(stage)` → `{ open(), close(), set(p), hotbar: { Loadout:[x,y], Inventory, Shop, Gamemodes, Pass, Spawn } }`:
  the live lobby picture with HUD → blurred clean lobby + scrim.
- `UI.shell(stage, { title, tabs, coins, gems, hints, onTab })` → `{ content, box, back, tabs, cur, hint, stagger(el),
  open(lobby), close(lobby), set(on) }`. `box` = the content area in canvas px (desktop 64,136,1792×832; phone
  57,84,983×411). Put your layout in `content` (absolute children, coords relative to `box`). `stagger(el)` adds an
  element to the open stagger (K1, 30 ms apart, first 6 groups). `cur.setCoins(n)` counts (K8).
  `hint.set([[key, label]…], pad)` swaps the footer hints (pad = round glyphs: A / B / X / Y; LB / RB / LT stay square).
- `UI.button(parent, { label, kind: primary|secondary|ghost|disabled, icon, iconRight, small, w, x, y })` →
  `.hover(on) .press() .focus(on) .label(text) .kind(k)`.
- `UI.tabs(parent, labels, { onChange(i, dir) })` → `.set(i)`; the shell makes one when you pass `tabs`.
- `UI.card(parent, { x, y, w, h, rarity })` → `.hover(on) .select(on) .press()`; rarity = a 3 px top edge.
- `UI.chip(parent, text, color)`, `UI.rarityChip(parent, "Epic")`, `UI.price(parent, 1500, "coin"|"gem", size)`,
  `UI.currency(parent, { coins, gems })`.
- `UI.toast(stage, { bottom = 112 })` → `.show(text, { kind: ok|error, icon, hold })` (K7).
- `UI.deny(el, textEl?)` → returns a function that shakes el (K9) and flashes textEl red.
- `UI.popover(parent, { x, y, w, h, modal = true })` → `.open() .close() .set(on)` (K10); modal dims the screen behind
  it (pass `S.stage` as parent).
- `UI.reveal(el, { dy, ms })` → `.show(delayMs) .hide() .set(on)` — fade + rise for anything.
- `UI.comingSoon(parent, { icon, title, line, bullets: [[icon, text]…], x, y, w })`.
- `UI.spinner(parent, size)`; `UI.icon(name, size, color, stroke)` → SVG string. Icons: `UI.ICONS`
  (back close lock check search info star crate bolt clock users user play eye cart ticket gamepad swords flag target
  trophy sparkle plus arrow refresh gift gun). `UI.coinImg(px)`, `UI.gemImg(px)`. Colours: `UI.C`, `UI.RARITY`.

## Phone mode
`record.mjs … phone <demo> <t> <file>` calls `__gp.phone(true)` before the demo: the canvas becomes **1097 × 507**
(the same px sizes as desktop) shown ×1.75 on a 19.5:9 phone (1920 × 887 px = 844 × 390 pt). So Body 18 px → ~14 pt,
a primary button 56 px → ~43 pt. The shell uses 57 px safe sides, a 72 px top bar and no key hints. Your demo reads
`K.phone` / `sh.box` and lays out a stacked / simplified version. (This replaces the contract's earlier
"1920 × 887 + UIScale 1.25" wording, which would have left touch targets at ~22 pt.)

## Rendering
```
node kit/record.mjs screens/<you>/record.html <port> frames <demo> 0.5,1.2,3 <outdir>   # check stills
node kit/record.mjs screens/<you>/record.html <port> phone <demo> 1.0 screens/<you>/stills/phone.jpg
kit/render.sh screens/<you> <port> <demo>:<posterSeconds> …   # → screens/<you>/videos/<demo>.mp4 + .jpg
```
Use your own ports (contract table). Frames go to `$TMPDIR`. A 20 s video ≈ 600 frames ≈ 2–4 min.
