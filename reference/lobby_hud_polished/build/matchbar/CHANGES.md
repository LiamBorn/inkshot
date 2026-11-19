# Matching Bar (lhp-matchbar) — BUILT in WIP Drafts, ready for the lead's swap (2026-11-02)

The request (the user, via the LobbyHUDNewPolished lead): "implement the LobbyHUD into Studio… import all the frames
from Figma… scaled for Mobile, Console, and PC… look at the plan of how it's Animated, Tweened, and add the effects".
This session's part (CONTRACT §3.3 / §5.4): the user's **Matching Bar** (Figma `1528:1946`) replaces the matchmaking
banner, on `../../PLAN.md` "The Matching Bar", §6 M11 (B1–B12), §8, §10 D16 / D25 / D26 / D27 (D25, D27 as ★; D26 on the
CONTRACT's default until the user answers). Studio WIP (`be834789-2c32-4110-8381-143fd213f677`), Edit only, no playtest.

## What is built (nothing live changed)

| Where | What |
|---|---|
| `StarterGui.UI.Drafts.MatchmakingScreen_MatchingBarImport` | the Figma import (12 parts, 5 uploads; checks: 11 sizes, 0 off, 0 overlaps, 0.00 px; inner 12/12 at 0.00 px). Record: `reference/matching_bar_figma_export/README.md` |
| `StarterGui.UI.Drafts.MatchmakingScreen_V2` | the runtime template, built by `template_v2.lua` (14497 / 3993052652): 32 descendants, Version `"MatchingBar"`; tree `after/MatchmakingScreen_V2_tree.json` (18260 / 364880776) |
| `MatchmakingController.Banner` | was 35015 / 3977997372 → **35711 / 3616477660**: a 7-line branch at the top of `Banner.bind` (`Screen.Bar` → the child `MatchingBar`) + 3 header lines. Everything else byte-for-byte the old binder (the rollback path) |
| `MatchmakingController.Banner.MatchingBar` (NEW) | **54694 / 2272300200**: the Matching Bar binder, same API as Banner |
| `ServerStorage.Tests.Lobby["MatchingBar.spec"]` (NEW) | **37495 / 1791125860** (placeholder 120 / 2857555398 made with multi_edit, renamed, then pushed) |
| `ServerStorage.Tests.Lobby["Matchmaking.spec"]` | was 40367 / 864514248 → **41017 / 305226519**: `template()` also finds the old banner parked as `Drafts.MatchmakingScreen_Banner` (the rollback stays tested after the swap) |

Unchanged (checked at the end): `MatchmakingController` 36657 / 3193184217, `MatchmakingModel` 27661 / 3233170495, the live
`StarterGui.UI.MatchmakingScreen` (tree dump 17845 / 4058205348 = the first pull), `LobbyController`, every live screen,
every other session's file. Copies: `pull/` = `before/` (15 sources + 2 tree dumps, start of the session), `after/`
(the final Studio sources + trees), `code/` (what was pushed).

## The Figma file changed after the plan

The plan's numbers (bar 661–1261 × 77–253, cancel button 170 px at 1091–1261 × 83–253, X 60 px) are an earlier state.
**The file now has a 150 px cancel button at 1093–1243 × 94–244 (centre 1168, 169; X 52.98 px); the bar group is
661–1243 × 77–244 (582 × 167).** Everything else matches the plan. The import, the template and the binder follow the
file (section 582 × 167, land pivot (952, 168.5)). (Also seen while listing the frame: `Server Status` 1456:210 is now
at 1261, 37, 419 × 26 — lhp-import / lhp-corner's part, not touched here.)

## Decisions → built

| | Built |
|---|---|
| D16 | the Matching Bar on today's B1–B12 timings, the motion ported from `preview/hud.js` `renderBanner` / `search` / `found` / `teleport` / `cancel` / `hoverCancel` beat for beat |
| D25 ★ | Match found!: the X spins out (0.16 s), the face turns lime (0.2 s, `BaseLime`), a dark #023846 ✓ pops at +0.1 (0 → 1.2 → 1, 0.3 s), the button punches ×1.1 and stays (a press does nothing; no hover look). It stays through Teleporting... (`HideCancel` keeps it). Gui **`FoundButton = "Dry"`** = the old look (the ✖ dries at +0.12). `ShowCancel` (a failed teleport, a switch) brings the pink ✖ back |
| D26 (open) | **No Fall Guys-style art is uploaded or shipped.** The card = its shape alone, exported without the picture, white, tinted **#5F5F5F** (the picture's mean grey); the character = the player's **avatar** `rbxthumb://type=AvatarBust&id=<UserId>&w=420&h=420` (nothing to upload), 118 px square at the Figma character's top-left (661, 77), fading out over its bottom 38 % (UIGradient) so the bust's flat cut never shows. Gui **`Character = "Avatar" \| "None"`**, **`CardArt = "Shape" \| "None"`** (`AvatarUserId` overrides the id for previews). The user still has to pick D26's final art |
| D27 ★ | the mode keeps "1v1"'s left edge (TextXAlignment Left at the Figma text box) and shrinks to fit **`ModeFit`** (gui, 100) design px of ink (measured as FredokaOne advance against Figma's "1v1": 76.8 px ink = 83.85 px advance): 1v1 / 2v2 full size, TDM ×0.82, SOLO smaller |

**Texts in the frame's words** (the model writes capitals): "MATCHMAKING..." → "Matching...", "MATCH FOUND!" →
"Match found!", "TELEPORTING..." → "Teleporting...", "CANCELLED" → "Cancelled", any other capital line in sentence case
("LEAVE THE ROUND" → "Leave the round"); "1V1" → "1v1" (TDM / CTF / FFA / SOLO stay). Colours: the model's grey → white,
red → #FF4F6D, lime stays. The dots cycle (3×/s) only on the searching lines (Matching / Adding bots / Searching again);
"Teleporting..." stays still, as in the preview. "Match found!" / "Teleporting..." shrink to 154 px of ink (clear of the
✖).

**The "1v1" look:** Figma's black 52 % fill with a 5 px white OUTSIDE stroke can't be drawn as such: a Roblox UIStroke
is centred on the letter edge, so it shows through a see-through fill (tested on screen: `captures/stroke_test.jpg`, zoom `captures/stroke_test_zoom.png`). The
template uses an **opaque fill pre-mixed as 52 % black over what is behind** (the card's grey → #2E2E2E; over the pill
with CardArt None → #7A7A7A; the binder recomputes it from `Shape.ImageColor3`) and a **10 px white outline (5 px shows)**.

## Motion (B1–B12 on the new parts; `code/MatchingBar.lua`)

- **B1 land:** Splat land ×4 (×0.2 → 1.12 → 1, −6° → 0) around (952, 168.5); a white ring (r 320, ry 0.42) + 9 #1E1E1E drops
  (r 300) at the hit (+0.27); the card slides in 30 px (+0.18, 0.25 s Cubic Out); the character rises 26 px (+0.26, 0.32 s
  Back Out 1.8); the mode stamps (+0.32, ×1.5 → 0.95 → 1, 0.28 s, pivot = "1v1"'s centre); the hourglass + status slide 16
  px (+0.38, 0.25 s); the clock stamps (+0.44); the ✖ pops (+0.48, 0 → 1.15 → 1, 0.3 s) while its X spins in from −90°.
- **B2:** the clock m:ss with a ×1.12 punch (ts 1.5) per new second; frozen after Match found!.
- **B3 hover / pad select:** ×1.06 + a ±0.04 wobble, the face 12 % brighter (a white disc `Hi` over the face), the X turns
  90° (Back Out); 0.15 s Cubic Out each way; none on the ✓.
- **B4 cancel:** press dip, a #FF2D95 ellipse ring (r 96) + 8 pink drops at the ✖ (+0.02), ±9 px shake (13 Hz, 0.4 s),
  "Cancelled", dries at +0.85 (×2).
- **B7 found:** punch ×1.05 (ts 2), the character hops 14 px (0.45 s), the pill flashes lime (`PillLime`, sin over 0.8 s),
  a lime ring (r 330) + 14 lime drops, the status stamps ×1.18 → 0.97 (every new line does); D25 above.
- **B8:** "Teleporting..." in lime (the controller, 1.2 s later), the ✓ stays; the lime SPAWN wipe is the controller's.
- **B10 switch:** today's flip (old squashes 0.09 s, new springs 0.2 s) + the clock ×1.2.
- **B11 dock:** over a menu ×0.8 from the bar's top and 62 px up, 0.32 s Back Out 1.4 (back after 0.06 s); gui `Dock = false` never.
- **B12 / §8 layout:** one rule, scale = screen height / 1080 from the screen's top centre (the section keeps its −8 px
  design offset); never under Roblox's top bar (6 px below it); **Phone ×1.25** (gui `PhoneScale`, touch + under
  `PhoneHeight` 500), **TV ×1.12** inside the **90 %** safe area (`TvScale`, `TvSafe`), tablet / PC as drawn; device rule of
  CONTRACT §3.1 (`ForceDevice` for previews). On an 844 × 390 phone: bar ≈ 263 × 75 pt, ✖ ≈ 68 pt (> 44 pt).
- **FinalSettings UI SCALE (0.8 – 1.2):** the binder draws it as one more factor from the top centre (top, dock and phone
  ×1.25 intact): gui **`UiScaleSelf = true`** (template + set at bind) so `DisplaySettingsController.UiScaler` leaves the
  screen alone; the value = gui attribute `UiScale` (specs / previews), else `SettingsController:GetValue("UiScale")` while
  the game runs (lazy pcall, re-read every 0.5 s), as HudPolished does. With `UiScaleSelf = false` the binder instead reads
  UiScaler's `SettingsUiScale` back and keeps the top. The ink rings / drops live in a full-size `BarInkFx.Ink` frame so
  UiScaler never scales them twice.
- Texts are sized by the binder (TextScaled off, no FitLine: screen px = design px × height / 1080; over Roblox's 100 px
  cap the label is drawn at 100 px under its own UIScale). The section box uses whole px (Roblox truncates UDim offsets).
- Gamepad: the controller's D18 link is unchanged (party `InviteBtn` Up → the ✖, its Down → the +; `GetCancel()` = the
  CancelBtn). New: **the ✖'s Up = the lobby top bar's gear** (`PlayerGui.LobbyScreen.Screen.TopBar.SettingsBtn`, while it
  shows and the search can be cancelled; restored after) — PLAN §3 "▲ from the bar's ✖ → the top bar's gear".

## Template (`template_v2.lua` → `Drafts.MatchmakingScreen_V2`)

```
MatchmakingScreen_V2  ScreenGui  DisplayOrder 54, IgnoreGuiInset, DeviceSafeInsets, Sibling, ResetOnSpawn false, Enabled false
  attributes: the live gui's (Enabled true, Dock true, PhoneHeight 500, DesignWidth / DesignHeight, Note updated; LiveSince left out)
    + Version "MatchingBar", Figma "1528:1946 Matching Bar", FigmaNode, Built, PhoneScale 1.25, TvScale 1.12, TvSafe 0.9,
      FoundButton "Check", Character "Avatar", CardArt "Shape", ModeFit 100, UiScaleSelf true
  Scaler                   the live screen's standard Scaler (4123 / 4277262801)
  Screen
    Bar                    582 x 167 at (952, 160.5) design px, UIAspectRatioConstraint 3.485, UIScale "Fit"
      Pose                 the moving group, UIScale "Pose"
        Pill               the white notched capsule                       93371108530550
        PillLime           the same picture tinted #B2F02C, hidden        (flash)
        Card               the card shape's box 705.21, 110.03, 179.49 x 117.1
          Shape            the card shape, white tinted #5F5F5F            132470378866296
          Mode             "1v1" FredokaOne 69.3, Left, #2E2E2E opaque, UIStroke white 10, UIScale "Pose"
        Character          ImageLabel (avatar at runtime), ScaleType Fit, UIGradient fade-out, Note
        Panel
          Plate            panel + grunge + splats                          102627835687412
          Hourglass        white                                            105800431744341
          Status           "Matching..." FredokaOne 34.65, Left, white, UIScale "Pose"
          Clock            "0:45" FredokaOne 46.2, Center, white, UIScale "Pose"
        CancelBtn          ImageButton 150 px, not clipping (UiFx's touch hit area), Note
          Base             rim + #023846 ring + pink face + halftone        135703369063001
          BaseLime         the lime copy (face #C1F439 -> #9FDB22), hidden 74700706673680
          Hi               white disc over the face (128.99 / 150), UICorner 0.5, hidden (B3 glow; an extra the art needs)
          X                white, UIScale "Pose"                            103429325022173
          Check            white tinted #023846, hidden, UIScale "Pose"     98172893634937
```
Every GuiObject anchored 0.5, 0.5 (asserted); nothing Active but the button. Ink-ring pictures (binder):
`art/ring_land.png` 113176741583193, `art/ring_found.png` 107156430925665, `art/ring_cancel.png` 85315381444017
(`tools/make_rings.py`; all 11 uploads preload `Success`).

## Specs (Edit, filtered, `task.spawn` + attribute)

| Spec | Result |
|---|---|
| `Lobby/MatchingBar` (NEW, 30 cases) | **30 passed / 0 failed** (02:34 UTC) |
| `Lobby/Matchmaking` (old banner, the rollback) | **32 passed / 0 failed** (baseline 32 / 0) |

MatchingBar.spec covers: the frame's words / colours; D27 fit; the pure layout (PC as drawn, the top-bar clearance on
1366 × 768, 21:9, phone ×1.25 with its ✖ over 44 pt, TV ×1.12 in the safe area, tablet, the dock, UI SCALE 0.8 / 1.2 both
paths); the device rule; the template (settings, switches, Scaler checksum, parts, binder-sized texts, anchors, no Active,
no character / card art); Banner.bind's dispatch both ways; B1 order, text sizing, B2 dots / clock, B3, B4, B7 + D25 (and
"Dry", and ShowCancel), B10 / D27, B11, D26 switches + avatar, UI SCALE drawn by the binder (+ UiScaler leaves it) and the
UiScaler read-back path, the gear link + clean-up; the real MatchmakingController on the V2 template (join → Matching →
Match found! ✓ → Teleporting ✓; the ✖ → Cancelled → gone; the party + / ✖ gamepad link).
Other specs that read `MatchmakingScreen` (UIKit UiScreens / Contracts / OpenWipe: name, ScreenPolicy, the Scaler;
Loading/TeleportScreen: fakes; Lobby/GamemodesMinimal G6: controller-level on whatever is live) need nothing from this
build; **the full suite is the lead's** (not run here).

## Verified

- `tools/smoke.lua` (51 checks, 0 failed): the real Banner.bind / MatchingBar / MatchmakingController on detached clones.
- The "1v1" outline: an on-screen capture (Studio drawing then) showed Roblox's UIStroke centred on the letter edge →
  the opaque pre-mixed fill above.
- Visual (Studio was not drawing for most of the build: the Mac locked): `tools/dump_bar.lua` lays the real binder out
  per scene without drawing and POSTs every visible part; `tools/render_bar.py` redraws them with the uploaded pictures and
  Roblox's FredokaOne (`captures/dump_<scene>.png`, sheet `captures/dump_sheet.png`): PC search / hover / cancel / found /
  teleport / dock / TDM / land (+0.3 s), phone, tablet, TV, UI SCALE 0.8 / 1.2, phone docked at 1.2. 1080p vs Figma:
  `captures/compare_figma_vs_studio.png` — same positions and sizes; the card picture and character differ by design
  (grey shape; the avatar is a grey placeholder bust in the redraw only).
- Import: `reference/matching_bar_figma_export/studio_preview.jpg` + `compare.jpg` (an on-screen capture of the import).

## For the lead (swap)

- The swap per your plan: live `MatchmakingScreen` (Version "MatchmakingBanner") → `Drafts.MatchmakingScreen_Banner`;
  `Drafts.MatchmakingScreen_V2` → `UI.MatchmakingScreen`. The V2 sets `Enabled` / `Dock` itself (copied from the live).
  No code change at the swap: `Banner.bind` picks the binder from the tree. Rollback = the reverse swap.
- The ✖ stays `Screen.Bar.Pose.CancelBtn` (was `Screen.Banner.Pose.CancelBtn`); the only users of the path are the binder
  and the specs; MatchmakingController links the pad through `GetCancel()`.
- lhp-hud / lhp-corner: the ✖'s Up goes to `LobbyScreen.Screen.TopBar.SettingsBtn` from this binder; SPAWN's Up and the
  bar's own pad graph are theirs.
- Old banner after the swap: it has no `UiScaleSelf`, so UiScaler scales it from its centre (only matters on a rollback).

## Not done / open

- **D26**: the user's call (the card's art and the character). Until then: grey card shape + the player's avatar.
- Not seen live: no playtest here (the lead's). To check live: the land / dock over real menus, the ✓ through a real
  Studio trip, the avatar's framing with a real bust, the gear link with a real top bar, a phone and a pad.
- "Match found!" re-landing during the lobby's full opening (M1's "(searching) +0.20 the Matching Bar lands") is the
  controller's / HUD's to call; not wired.
- The lime SPAWN wipe "from the bar's centre" (B8): the controller's `SplatWipe.Play` has no centre today.
- Not committed anywhere: this folder isn't a git repo; Studio holds the code (see the checksums above).
