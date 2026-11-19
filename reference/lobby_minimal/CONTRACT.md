# Lobby Minimal — shared contract (read this first)

**Plan only.** Nothing goes into Studio. No Studio edits, no playtests, no Figma edits. Read-only Studio calls are
allowed only if you really need a fact the local records don't have (other sessions may be building in that Studio).

## The ask (user, 2026-10-29)

> Create a detailed plan on how to redesign all the Lobby Frames within InkShot (Make sure to include videos of how
> it'll look). Redesign all the lobby Frames focusing much on UX based and very minimalistic design style, and simple
> colors. 1. Weapons/loadout Screen (no equip buttons) 2. Inventory 3. Shop (coming soon) 4. Gamemodes 5. Pass (coming
> soon). Keep the Gameplay looking as how it currently looks. Also do a very simplistic UI for the crate openings.
> Depending on how everything looks it'll be pushed out to be added, this will all be temp once I come up with a design
> style to match how the gameplay looks all of the lobby frames will be replaced.

So: **temporary**, **minimal**, **UX first**, **simple colours**, built so it's cheap to add and cheap to replace.

## Who does what

| Session | Folder (you own it, nobody else writes there) | Screen | Decision ids | Chrome ports |
|---|---|---|---|---|
| lead (this chat) | `kit/`, `page/`, `videos/`, `PLAN.md`, `screens/shoppass/` | style kit, Shop + Pass (coming soon), lobby tour, the plan page | `D` (global), `S` | 9301 / 9302 |
| lm-weapons | `screens/weapons/` | Weapons / Loadout | `W` | 9303 / 9304 |
| lm-inventory | `screens/inventory/` | Inventory | `I` | 9305 / 9306 |
| lm-crates | `screens/crates/` | Crate opening | `C` | 9307 / 9308 |
| lm-gamemodes | `screens/gamemodes/` | Gamemodes | `G` | 9309 / 9310 |

- `kit/` is **read-only** for every session. Need a kit change? Message the lead (exact ask); don't copy-and-fork it.
- Inventory → crate hand-off: lm-inventory's video ends on "Use ×N pressed"; lm-crates' videos start there. Agree the
  exact last/first frame with each other by message (crate names, counts, positions).
- Ports: before spawning Chrome, `fetch http://127.0.0.1:<port>/json/version`; if it answers, stop (a peer's Chrome).
  `kit/record.mjs` does this for you. One render at a time per session.
- Don't write memory files. Don't edit anything outside your folder.

## Deliverables per screen session (into your folder)

1. `NOTES.md` — your plan section, in this outline (keep it tight, tables over prose):
   1. **Today** — live template / binder / controller, what it does, UX problems you see (from the local records:
      `reference/<feature>/build/CHANGES.md`, PLAN.md files, code copies). Facts with file paths.
   2. **What changes** — goals in one list; what's kept, what's dropped (and why).
   3. **Layout** — 1920 × 1080 boxes (x, y, w, h) per part; phone version (see Scaling).
   4. **Walkthrough** — numbered steps = what the main video shows.
   5. **States** — empty, loading, locked, can't afford, owned, error, offline/queue states … whatever applies.
   6. **Input** — mouse, touch, keyboard, gamepad (default selection, D-pad graph, shoulder buttons, Back).
   7. **Motion** — table: id, trigger, what moves, ms, easing. Only the kit's motion vocabulary (below).
   8. **Build outline** — new template + binder behind the screen's existing dispatcher (`Version` attribute), the
      current screen parked as the rollback, data / remotes it reads (no new server work unless needed — say so),
      specs to add/change, rollback line. Name real modules/paths.
   9. **Decisions** — `X1…` each: question, ★ recommended pick, alternative(s), "reverses <date> pick" where true.
   10. **Videos** — file, length, what it shows.
2. `videos/*.mp4` + a poster `.jpg` per video, `stills/` (phone still + gamepad-focus still at least).
3. A short final report message to the lead: files, decisions, anything unresolved.

**Main video rule:** each screen's main video starts on the lobby (`kit/art/lobby_hud.jpg`, the live HUD), the cursor
clicks the screen's hotbar button, the screen opens, the walkthrough plays, Back returns to the lobby. Captions on
(the kit draws them). 1920 × 1080, 30 fps. The lead joins the main videos into one lobby tour, so keep the first and
last 0.5 s on the plain lobby.

## The style: "InkShot Minimal (temp)"

One look for every lobby frame. Flat, dark, quiet; one accent; nothing moves unless the player did something.

### Colour tokens (CSS vars in `kit/kit.css`; the build gets the same table as a Luau module)

| Token | Value | Use |
|---|---|---|
| `--scrim` | `#0B0C10` @ 78 % over the lobby (+ Lighting blur 12) | behind every frame |
| `--s1` | `#15161C` | panels, cards |
| `--s2` | `#1D1F27` | hover, inputs, secondary buttons |
| `--s3` | `#272A35` | selected / pressed |
| `--line` | `rgba(255,255,255,.08)` | 1 px borders, dividers |
| `--t1` | `#F2F3F5` | main text |
| `--t2` | `#A3A8B5` | secondary text |
| `--t3` | `#6B7080` | hints, disabled |
| `--accent` | `#C5F23A` (InkShot lime, = SPAWN) | primary button, focus ring, active tab bar, "selected" |
| `--on-accent` | `#14160C` | text on accent |
| `--coin` | `#FFC83D` | coin icon + prices only |
| `--gem` | `#59C8FF` | gem icon only |
| `--danger` | `#FF5A5F` | errors / "can't afford" only |
| rarity | Common `#9AA0AE`, Uncommon `#5BD77E`, Rare `#4EA8FF`, Epic `#C77DFF`, Legendary `#FFB938`, Mythic `#FF5C8A` | **only** a 3 px top edge on a card, a dot, or a small label — never a full fill |

No gradients, no glows, no goo, no drips, no ink splats, no textures, no outlines on text. Shadows: one soft shadow
under floating things (toasts, popovers): `0 8px 24px rgba(0,0,0,.35)`.

### Type — Builder Sans (Roblox's built-in font, `BuilderSans.json`)

| Role | px @1080p | Weight | Notes |
|---|---|---|---|
| Title | 40 | Bold | screen name, top-left |
| H2 | 28 | Bold | section / item name |
| H3 | 22 | Bold | card titles |
| Body | 18 | Medium | |
| Small | 15 | Medium | meta, stats labels |
| Label | 13 | Bold, CAPS, +0.08em | chips, section labels |
| Number | 18–40 | Bold, tabular | prices, counts |

Phone: nothing under 14 pt on screen (the kit's phone mode multiplies by 1.25).

### Layout + spacing

- Canvas 1920 × 1080. Side margin 64. Top bar 0–112 (title baseline ~72). Content area y 136–968. Footer hint bar
  y 1000–1048.
- 8 px grid: 8 / 12 / 16 / 24 / 32 / 48 / 64. Radii: panel 16, card 12, button 10, chip 999.
- **Shell (same on every screen):** top-left `‹ Back` button (44 px) then the Title; tabs (if any) under the title or
  centred in the top bar; top-right currency chips (coin, gem) — read-only here (the + top-ups stay on the lobby HUD);
  bottom-right key hints. The lobby HUD hides while a frame is open (as today).
- Buttons: primary = accent fill, 56 tall; secondary = `--s2` fill, 48 tall; ghost = text only. Disabled = `--s1` +
  `--t3`. Min touch target 44 pt.
- Cards: `--s1`, 1 px `--line`, radius 12, padding 16–24. Selected = `--s3` + 2 px accent ring. Hover = `--s2`.
- Lists over grids where the player compares things; grids where they browse pictures.
- Empty states: one line of `--t2` text + one action. Locked: a lock glyph + the unlock condition in words.
- Coming soon (Shop, Pass, and anything not built): the kit's `UI.comingSoon` block — never a fake working screen.

### Motion vocabulary (all ≤ 250 ms; no loops except a spinner)

| Id | Motion | ms | Easing |
|---|---|---|---|
| K1 open | scrim 0 → 1; content y +16 → 0 + fade; children stagger 30 ms (max 6) | 180 / 220 | out-cubic |
| K2 close | content fade + y +8; scrim out | 140 | in-cubic |
| K3 tab | active bar slides; content cross-fade + 12 px shift in the tab's direction | 200 / 150 | out-cubic |
| K4 hover | fill to `--s2` / button lift 0 → −2 px | 120 | out-quad |
| K5 press | scale 1 → 0.97 → 1 | 80 + 120 | out-quad |
| K6 select | accent ring fades in, item `--s3` | 120 | out-quad |
| K7 toast | bottom-centre, y +24 → 0 + fade; holds 2.4 s; fades | 200 / 200 | out-cubic |
| K8 count | number counts to the new value | 400 | out-cubic |
| K9 deny | x shake ±6 px, 3 swings + `--danger` text | 240 | linear |
| K10 popover | scale 0.98 → 1 + fade (dialogs, details) | 160 | out-cubic |

The SPAWN splat wipe on opening a menu (2026-10-13 OpenWipe) is **not** used by these frames in the videos; the plan
records it as decision D2 (★ off for these frames, switch to bring it back). Sounds: the existing UiHover / UiClick /
UiConfirm / UiBack / UiError / UiOpen / UiClose.

### Scaling + input

- Desktop/console: `scale = min(W/1920, H/1080)`, content centred, anchor 0.5 / 0.5.
- Phone (< 500 pt tall): kit phone mode = layout canvas **1097 × 507** with desktop px sizes, shown ×1.75 on a
  19.5:9 phone (844 × 390 pt) → Body ≈ 14 pt, primary button ≈ 43 pt; 57 px safe sides, 72 px top bar, no key
  hints. Each screen says what it drops or stacks on phones. Show one phone still. (Corrected 10-29: the first
  wording, 1920 × 887 + ×1.25, left touch targets at ~22 pt.)
- Gamepad: every screen has a default selection, a D-pad graph, LB/RB = tabs, B = Back, A = select; the focus look is
  the K6 accent ring. Show one gamepad-focus still. Keyboard: Esc/Backspace = Back (today Esc is Roblox's menu → say
  Backspace), Q/E = tabs, Enter = select.

## Owner picks (keep them; any reversal must be a decision, said plainly, behind a switch)

- **Gameplay stays as it is**: match HUD, crosshair, Equip/LoadoutSelect at join (EquipScreen v2, 10-27), death screen,
  Top 3, map voting, teleport screens — out of scope.
- **Weapons: no Equip button anywhere** (user 2026-10-29: "There is not going to be any Equip button"; the loadout is
  picked when you join a match, in the LoadoutSelect). This screen browses, buys, previews and picks skins.
- Currency top-ups (+ buttons) and gems stay "coming soon" until the user says otherwise (10-15). Coin purchases of
  guns already work live.
- Inventory rules (10-14): crates open ×1 / ×5 / ×10 (fewer than 10 owned → the third button is your max); Your Odds
  view; the party bar stays hidden.
- Crates (10-12/13): open only in the lobby; the 3D show on the shared lobby plate is seen by everyone; all crates in
  one opening open together; no Mythic yet; duplicates refund half the crate's value in coins (750 / 1,500 / 3,000);
  no pity; the opener can walk during the show.
- Gamemodes (10-20/21): Arcade CTF / TDM / FFA queue into bot servers (≤ 4 humans, join in progress); Duels 1v1–4v4
  vs bots for now; Ranked locked ("Unlocked at level 100"); Gun Game was replaced by CTF.
- Pass: today it shows this week's quests (10-19 D2). The user now asks for **coming soon** → that reverses D2; the
  lead's Shop/Pass section states it and where quests stay visible (Tab in matches).
- Shop: today it opens WeaponShopScreen (bundles). Coming soon replaces it; the join bundle card (MonetizationPack)
  is separate and is a lead decision.
- The user trims effects (drips, glows) and keeps their own looks — minimal fits; don't add flourish.
- The lobby HUD (hotbar, SPAWN, currency, party row) is not in the list → unchanged (decision D1 confirms).

## Kit (lead; ready when `kit/READY` exists — the lead messages you)

- `kit/kit.css` tokens + component classes; `kit/kit.js` the deterministic clock (`K`), `kit/ui.js` components (`UI`),
  `kit/record.mjs` (headless Chrome, `node kit/record.mjs <page.html> <port> video|frames|still|phone …`),
  `kit/render.sh` (frames → mp4 + poster), `kit/mp4` (AVFoundation encoder; no ffmpeg on this Mac),
  `kit/sample.html` + `screens/shoppass/` as the worked example. `kit/README.md` documents the API.
- Art you may use: `kit/art/lobby_hud.jpg` (lobby with the live HUD), `kit/art/lobby_clean.jpg` (no HUD), coin/gem
  pngs; gun / ability / skin pictures under `reference/weapons_inkshot/preview/art/` and
  `reference/lobby_hud_new/preview/art/guns/`; crate pictures wherever the inventory records keep them. Copy what you
  use into your folder's `art/`.
- Until the kit is ready: do sections 1–2 (Today, What changes) and draft 3–6 of `NOTES.md`.
