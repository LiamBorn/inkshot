# Trythis HUD: the strip kill feed, event rows and hooks (feed agent, 2026-10-19)

Part of the parallel "Trythis" build (`../CONTRACT.md`; plan `../../PLAN.md` §6 K1-K6, D12-D16; motion
`../../preview/src/trythis.js` `addRow` / `renderFeed`). Everything is gated on attributes only the Trythis template
carries, so today's HUD (and the parked one after the swap) behaves exactly as before.

## What is built

- **Strip kill feed** (new `GameplayScreen.StripFeed`): when `Screen.KillFeed` has `FeedStyle = "Strip"` the feed
  rows are the Figma strips (Kill 1 / Kill 2 / Special Ready), built in code (no template row; a template that kept
  `Kill1` / `Kill2` gets them hidden).
  - Geometry (design px of the 1920 x 1080 frame): right edge x **1889.7**, newest row's top **y 217**, height
    **33.6**, step **38.4**, up to **5 rows**, **8 s** each, plus `KillFeed.LeadInset` (followed on a critically
    damped spring, rate 13/s: write the raw 52 / 0). Rows live inside `KillFeed`, placed from KillFeed's own design
    rect, so they follow its place and scale; unused rows are zero-sized (no footprint for HudGeometry / TouchLayout).
  - Look: the strip = a white 9-slice picture with its bottom-right corner cut, coloured by a UIGradient (clear ->
    #2a2c34 @ 0.8 at 0.35 -> #1e2026 @ 0.92); a white 10 % gloss on its top half. Kill rows: killer · gun (the white
    Sketch WeaponIcon; a UI/Icons pictogram without a model) · splat (26 x 19 star + two dots in the killer's ink, soft
    glow) · victim, right-aligned 15 px from the edge, the strip starting 89 px left of the killer. Event rows: player
    · words (#c8cad0, 22.1 px), the strip starting 77 px left of the player.
  - Names: Barlow ExtraBold Italic 23.4 px (see the font decision), team ink lightened 25 % (a cause such as "The sea"
    in grey), a 1.5 px outline in a dark tint of the ink (UiScale `BaseThickness`), a soft shadow 2 px down.
  - D12 (the live FeedLook colours): the viewer's splat = gold strip #ffe36b -> #ffb31a, dark #1d1230 names and gun, a
    gold glow (its own 9-slice glow picture); the viewer splatted = red strip #ff5d67 -> #d41f35, white names; both pop
    x1.08 (FeedLook.pop) about the row's right edge. `FeedColors = false` reads as Normal on strips.
  - Motion (frame-stepped, full speed): K1 wipe from the right edge 0.2 s (the gradients stay put along the strip),
    killer / gun slide 24 px + fade (+0.06 / +0.1 s), splat 0 -> 1.3 -> 1 with a -40 deg turn (0.26 s, +0.14 s),
    victim stamp 1.35 -> 1 about its left edge (0.14 s, +0.2 s), one white shine 0.12 s after arrival (0.55 s), event
    words slide (+0.12 s) and shimmer once (0.6 s); K2 newest on top, older rows step down on a critically damped
    spring (16/s), a sixth pushes the oldest out; K3 leave = slide 44 px right + fade 0.3 s; K6 the open map hides the
    whole KillFeed (GameplayHUDNew writes its Visible, unchanged). A UiScreens fade owns transparencies while it runs.
- **Event rows** (D15): MatchHud scans the store when it changes (`MatchHud.specialEdges`: a teammate's
  `SpecialReady` false -> true edge; never the viewer, an enemy or a first sight) and turns CTF `Notify` banners
  (`Data.Id` Flag*) into `GameplayScreen:OnFeedEvent(event, now)`. `FeedModel.eventLine` words them: "OKKO" + "TIDAL
  SLAM READY" (SpecialConfig DisplayName in caps), "FROND" + "TOOK YOUR FLAG" / "TOOK THE FLAG" / "DROPPED ..." /
  "CAPTURED ..." / "RETURNED YOUR | THEIR FLAG"; a flag home by itself = "<team name>" + "FLAG RETURNED". The same
  event key again within `GameplayScreen.FeedEventRepeat` (2 s) adds no row; a new round forgets them. Event rows share
  the kills' queue. The flag call-out (HudCallouts TeamCallout) still plays as today. Pills (no FeedStyle) add none.
- **Hooks** (all in my files):
  - (arc) `GameplayScreen:OnRefused(now)`: calls `rig:Refused(now)` when `rig and rig.Refused` (pcall'd, repeats within
    0.1 s dropped; the rig itself ignores repeats within 0.5 s). Called by MatchHud from `_noteRefused` (a reload or
    trigger refused for ink), from the `EmptyClicked` handler (every trigger pull with nothing to fire, live), and when
    the ink warning turns into NO INK / RELOAD (the frame `InkWarningModel.Since` moves). `now` = MatchHud's `_now`
    (the clock `Render` gets).
  - (lead) `Screen.Minimap` `MapStyle = "Round"`: `_buildAim` makes no Map / MapPill / MapCap pose parts and no
    CardShine, and `stepAimMinimap` returns at once; `MountMinimap` (into `MapScreen.MapClip`) and `SetMapOpen`'s
    one-time hide are unchanged (nothing re-hides Minimap every frame).
  - (lead) ScreenGui `Design = "Trythis"`: `_buildAim` makes no KeyBar pose part and no old Grenade key motion, and
    `stepAimKeyBar` returns at once; KeyBar.Visible (`_showParts`: touch / open map) is unchanged.
  - (lead) `MatchHud.hudNewActions` adds `Lobby` (= L: `self:PressLobby()`) and `SubWeapon` (= G: the quick grenade,
    the same function as `Grenade`: SubWeaponPressed, then SubWeaponReleased 0.05 s later). `Settings` / `Board` exist.
  - (lead) `GameplayHUDNew:Step(frame, info)`: `info.LobbyText` / `info.LobbyTone` from `LobbyLeave.label(leave)`
    (the pair `GameplayScreen:SetLobby` gets: "Idle" / "Busy" / "Refused").
- The Layout stays `GameplayHUDNew` (contract correction 18:40): no code tests `Layout == "Trythis"`.

## What the lead's template must carry

- `Screen.KillFeed`: attribute `FeedStyle = "Strip"`; `LeadInset` (number, design px; write 52 / 0 each frame, I
  smooth it). Keep its `UIAspectRatioConstraint` (rows scale with KillFeed). `Kill1` / `Kill2` may stay (hidden).
- `Screen.Minimap`: `MapStyle = "Round"` (stand-down above). ScreenGui: `Design = "Trythis"` (KeyBar stand-down).
- Nothing else: rows, pictures and fonts are the feed's own.

## Pictures (uploaded with upload_image from `art/`, all white, tinted in game)

| File | Size | Asset | Use |
|---|---|---|---|
| `art/strip.png` | 64 x 135 | `rbxassetid://119307115892048` | the strip (9-slice centre 0,0,24,99: the cut corner is the bottom-right CORNER region) |
| `art/strip_glow.png` | 104 x 215 | `rbxassetid://75578812110403` | the gold glow (blur 3 design px, no left end; centre 0,40,24,140) |
| `art/splat.png` | 168 x 136 | `rbxassetid://114522311361704` | the star splat + dots, glow at half alpha |

`art/render_art.py` renders them (PIL, supersampled). SliceScale follows the screen (KillFeed px per design px / 4.018).

## Font decision (D16)

Barlow ExtraBold Italic **is available**: the Creator Store font family `rbxassetid://12187372847` ("Barlow", by
Roblox, OFL, native Extra Bold Italic), `Font.new(id, ExtraBold, Italic)`, measured with `TextService:GetTextBoundsAsync`
in Studio. Used. If it can't load at runtime (the bind-time GetTextBoundsAsync check errors) new rows use FredokaOne.
Widths come from an advance table (ASCII, measured in Studio at 100 px; within 2 % of the real bounds), so layout never
yields. Text is drawn at `TextSize = round(23.4 x screen scale)`: TextScaled drew Barlow about 12 % small.
Note: the Figma frame's names are about 25 % wider than Barlow ExtraBold Italic 23.4 px (letter spacing in the Figma
style, cap height matches); Roblox has no letter spacing and the approved preview has none, so the preview's widths are
kept.

## Scripts (WIP, pushed checksum-verified with gen_push.py; before = `before/`, after = `code/`)

| Script | Before (bytes / sum) | After (bytes / sum) |
|---|---|---|
| `…UIController.MatchHud` | 124669 / 1600590918 | 130801 / 2282628231 |
| `…MatchHud.Screens.GameplayScreen` | 220596 / 3622858290 | 228640 / 2929813250 |
| `…MatchHud.Screens.GameplayScreen.StripFeed` (new) | — | 54850 / 1350334001 |
| `…MatchHud.Models.FeedModel` | 8334 / 825569259 | 14274 / 3111064726 |
| `ServerStorage.Tests.Hud.FeedModel.spec` | 8124 / 4246545996 | 12874 / 3481121619 |
| `ServerStorage.Tests.Hud.StripFeed.spec` (new) | — | 35477 / 2179878498 |

Unchanged (pulled for reading, in `before/`): FeedLook 12272 / 1280727841, HitInk 28501 / 1207056114, WeaponIcon,
Store, Ui, HudMotion, GameplayHUDNew 82319 / 4193107034, CrosshairRig 57443 / 2596711576, HudCallouts, Preview,
Bindings, KillFeats, the Hud specs listed in `pull.lua`.
GameplayScreen gained one top-level local (StripFeed: ~179 of Luau's 200); everything else is a table field.

## Specs

- New `Hud/StripFeed.spec` (15): pure geometry / widths / curves / gradient windows; on a strip copy of the live HUD:
  rows built in code at y 217 + 38.4 a slot, right edge 1889.7, 5 rows x 8 s then out; K1 wipe / splat pop / stamp
  and K2 step-down without overshoot; D12 gold / red rows and pops; D7 LeadInset 52 down and back; D15 event rows,
  no duplicates, the shimmer, Reset; pills unchanged without FeedStyle; the lead's Trythis draft binds a strip feed;
  OnRefused; the MapStyle Round and Design Trythis stand-downs; `MatchHud.specialEdges`; a MatchHud rig (preview
  source + fake UiScreens): a teammate's SpecialReady edge and a CTF banner (twice = one row), RELOAD raised -> the
  rig's Refused, GameplayHUDNew's LobbyText / LobbyTone, the Lobby / SubWeapon actions.
- `Hud/FeedModel.spec` +3 cases (event lines): 11 / 0.
- Results: see "Test runs" below.

## Verification

- Sandbox smoke (a non-Archivable copy of Client in ServerStorage, removed after) and the same smoke on the live
  scripts after the push: rows at 217 / 255.4 / 293.8 / 332.2 / 370.6, right 1889.7, LeadInset 52 -> 269, 8 s expiry,
  event rows, no duplicates, the old pills path unchanged.
- Edit preview at 2x (non-Archivable ScreenGui, closed after): `captures/preview_rest_2x.jpg`, side by side with the
  Figma render in `captures/figma_vs_preview.png`. It found two real problems, both fixed: the 9-slice corner came out
  square (`captures/slice_test_edge_region_square.jpg` vs `slice_test_corner_regions.jpg`: Roblox draws an EDGE region
  without the shape it has along its stretch axis, so the cut must sit in a CORNER region), and TextScaled drew the
  names ~12 % small (now px sizes).

## Test runs (Edit, TestRunner through FreshRequire, after the last push)

| Filter | Result |
|---|---|
| `Hud/StripFeed` (new) | 15 passed, 0 failed |
| `Hud/FeedModel` | 11 passed, 0 failed |
| `Hud/` (every Hud spec: HudScreens 43 on the parked V1 template, HudPolish 22, GameplayHUDNew 17, HudRedesign 36, HudData 12, GameplayNew 6, Integration 0 + 2 skipped, ...) | 442 passed, **2 failed** (HudCues > HudKeycaps (pure): "presses each cap ..." 19 vs 16 caps, "finds every cap on the gameplay screens": the lead's HudKeycaps / template change, not these scripts), 3 skipped |
| `CrossPlatform/` (TouchLayout binds GameplayScreen on the live template) | 92 passed, 0 failed, 1 skipped |

No baseline was taken before the push; every failure above was read and traced to HudKeycaps (lead-owned).

## Not done / notes for lead

- No live playtest (lead's job at the end). Font loading is async: a first row drawn before Barlow arrives may show the
  fallback glyphs for a moment.
- K6 relies on GameplayHUDNew hiding KillFeed while the map is open (today's code); the feed itself doesn't hide.
- Event rows: teammates' specials only (the viewer's own is the prompt pill; enemies' are not shown, D15).
- `Hud/HudCues` "HudKeycaps (pure)" fails 2 cases on the lead's HudKeycaps change (19 caps vs 16; caps on the
  GameplayHUDNew layouts): not from these scripts.
- Rollback: swap the template back (everything here is inert without the attributes). Code revert, if ever wanted:
  push `before/` with the same manifests (`push.json` steps reversed, expect = the "after" sums above).
