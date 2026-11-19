# Weapon Showroom + Skin Bundles: build plan

**Written:** 2026-10-08 (updated the same day with the bundle card). Sources:
- the user's screen recording `~/Desktop/Screen Recording 2026-10-08 at 1.16.57 PM.mov`. It is 28 s at 60 fps
  and shows another Roblox FPS ("KILLSTREAK"): a weapon inspect room opened from its shop;
- **the user's own bundle card**: Figma "Splatoon UI" → Gameplay HUD page → frame *Gameplay Polishing*
  (586:556) → **ChestSingle** (586:585). This card is the entry point and replaces the reference's shop page;
- **the user's showcase HUD**: the same page → the second *Gameplay Polishing* frame (**591:646**), shown during the
  weapon showcase. It replaces the reference's info panel and bottom bar (§6).

**Goal:** sell weapon-skin bundles for Robux in INKWAVE (WIP place).
1. The player sees the **bundle card**.
2. They click **Click here to Inspect**.
3. A TV-style transition opens a 3D **showroom**. There they see the skins with rarity, description and stats,
   and test-fire them.
4. They buy or gift from the room or straight from the card.

**Frames:** `frames/` (listed in §15). Video timings were measured frame by frame (60 fps).
**Status:** DECISIONS ANSWERED (2026-10-08): the recommendations, except S2 = third person like gameplay. Nothing has been built or changed in the game
yet. The answers are in §13; implementation follows the build order in §14.

> **Most important finding from the code survey (§12): INKWAVE has no working skins yet.**
> `ItemCatalog.SKINS` is empty. Loadouts, inventory and combatant attributes already carry a `SkinId`, but
> **nothing draws it**: `WeaponModels.clone` and `Puppet:SetWeaponModel` render the gun as authored. So before
> any showroom or store work, skins must render (in the lobby, the room and matches), and the first skins need
> art. That is phase 0 in §14. There is also **no Robux code at all** (no MarketplaceService anywhere), so
> StoreService is new.

---

## 0. What the reference video shows

| t (s) | What happens | Measured |
|---|---|---|
| 0.0–0.7 | Their shop's BUNDLE page. **We replace this with your bundle card (§2).** From it we keep: the countdown, the LIMITED rules (sold once, every item has a serial, tradeable later), and gift + price on the offer itself. | `01` |
| 0.70 | Click on an item. | |
| 0.70–0.82 | The screen **fades to near-black** (≈ #0E0D14). | 0.12 s, fast start (Quad Out) |
| 0.85–0.92 | Two **thin white lines** shoot in from the left and right screen edges at mid-height and meet in the centre. | 0.07 s |
| 0.92–1.00 | A brighter core spreads from the centre to both edges. | 0.08 s |
| 1.03–1.28 | The line splits into two edges and the slit **opens vertically** ("CRT TV turning on"), revealing the 3D room. | 0.25 s, slow-fast-slow (InOut) |
| 1.10–1.30 | Info-panel texts fade in. | ≈ 0.2 s |
| 1.23–1.93 | **Rarity stars** (5, coral red) and **difficulty stars** (3 of 5, white) appear one at a time. Each fades in from grey to its colour. | stagger ≈ 0.1–0.13 s, each ≈ 0.2 s |
| 1.17–1.85 | Weapon **draw** animation: the gun swings up from the bottom right into the hip idle. | ≈ 0.65 s |
| 2.5–4.2 | **Test fire**: short bursts, a white-blue starburst muzzle flash plus sparks, and a viewmodel recoil kick. The **camera does not shake** (measured: 0 px wall shift) and **no bullet holes** are left on the wall. | `06` |
| 4.3–9.8 | **Inspect** animation: lower, raise to show the right side, flip to show the left side with the arms close to the camera, drop, draw again. | ≈ 5.5 s, `07` |
| 11.2–13.8 | **Reload**: mag out, new mag in, charging handle pulled over the top. | ≈ 2.6 s, `08` |
| 14.9–15.1 | View mode **Item & Hands → No Gloves**: the gloves fade out and the bare blocky hands stay. | 0.2 s, `09` |
| 15.85–16.45 | **No Gloves → Item Only**: the arms vanish. The camera **glides in** to the weapon, which floats in profile in front of the back wall. | 0.6 s ease-out, `10b` |
| 17.0–17.7 | Hover on the price button: its outline turns white. The Robux icon has a **✦ sparkle**: a 0.4 s twinkle every 1.25 s, hovered or not. | `13` |
| 17.9–18.6 | **Item Only → Item & Hands**: the camera cuts back and the weapon draws in again. | |
| 19.37 | Click on the item card. It shows the *current* item ("Rebel KOI") and **hover tints it red**. The click switches to the next bundle item, "Spitter BETTA". | `05b`, `12` |
| 19.38–20.3 | Info texts hide **instantly**, then fade back in with the new data. The stars stagger in again and the new weapon draws in. | fade 0.5 s, draw 0.6 s |
| 22.8 / 23.5 | No Gloves, then Item Only again. A click while the camera was gliding **froze the glide** and flashed a **⏸ badge** over the weapon. | badge ≈ 0.1 s in, 0.2 s hold, 0.15 s out, `14` |
| 27–28 | Recording ends. **Not shown:** Exit, a stats panel, buying and gifting. §§3, 8, 9 and 10 propose designs for them. | |

The room's static layout is in frames `03` (room), `04b` (info panel) and `05` (bottom bar). The bottom bar holds
**Exit**, the view-mode tile (its icon and label change per mode) and the item card. The gift square and the price
button sit above them. Hovered tiles turn their label strip white with dark text.

> **Your change (S2):** INKWAVE's room shows the gun **in third person, the way it looks in gameplay**, not with the
> reference's first-person arms. So the reference's hand-held views (Item & Hands, No Gloves, the first-person
> inspect and reload) are replaced by your own character holding the gun (§5). The room, transition and
> Item Only mode still follow the video; the on-screen UI is your showcase HUD (§6).

---

## 1. The flow and the design in one picture

```
 JOIN ───(pops on every join + lobby button)─────►  BUNDLE CARD  (your ChestSingle, §2)
                                                     │  Buy ──┐  Gift ──┐   Close ──► lobby
                                                     │ "Click here to Inspect" / chest
                                                     ▼
                                          TV-on transition (§3)
                                                     ▼
 LobbyController.Showroom (client, new) ────────────────────────────────┐            SERVER
   ├─ Scene       clone the room model far away + lighting preset        │              │
   ├─ Camera      suspends the lobby camera, binds its own while open    │              │
   ├─ Character   your avatar holding the skinned gun, third person:     │              │
   │              draw/fire/reload/inspect, views (Shoulder/Front/Item)  │              │
   ├─ TestFire    client-only shots, flash, recoil, ink splats           │              │
   └─ Screen      ShowroomScreen: info, stars, stats, bottom bar,        │              │
                  buy / gift ───────────────────── remote ─────────────────────────────►  StoreService (new)
                                                     │ Exit                              ├ ProcessReceipt (idempotent)
                                                     ▼                                   ├ gift tokens + GiftInbox
                                          TV-off transition → back to the CARD           ├ serials, sale windows
                                                                                         └ DataService profile writes
```

**Everything visual is client-only**: card, room, camera, the display character, shots, tweens. Other players never see your
room, and nothing in it reaches the match code. **The server only owns money and ownership**: which bundles are
on sale, receipts, gifts, serials and profile writes. The card and the room buy through the **same** StoreService
request, so a purchase made in either place updates both.

Integration with the existing WIP code (module names, profile fields, remotes, specs) is in **§12**.

---

## 2. Feature 0: the bundle card (your Figma design, where the flow starts)

**Source:** Figma "Splatoon UI" → Gameplay HUD → *Gameplay Polishing* (586:556, a 1920 × 1080 frame over the
baseplate backdrop, which is not imported) → **ChestSingle** (586:585). Renders: `frames/15` (on screen) and
`frames/15b` (the card frame alone).

### How the frame is built, and what each layer becomes in Roblox
The card is 650 × 450 with corner radius 26:
- fill: an orange → yellow linear gradient (#FF6A1A → #FFA92E → #FFE36B);
- outline: 4 px #0A0712, outside;
- shadow: a hard drop shadow, black 55 %, offset (0, 6), no blur.

At 1080p it sits at x 611–1261, y 504–954: lower middle and **24 px left of centre**. Check whether that offset
is intended.

| Figma layer | What it is | In Roblox (after import) |
|---|---|---|
| `ChestSingle` | card body | Frame `Card`: UICorner 26, UIGradient, UIStroke 4 (`BaseThickness`), hard shadow = UIShadow (BlurRadius 0, Offset 0,6) |
| `Splatter` | splatter texture, tiled, 8 % | ImageLabel (Tile), ImageTransparency 0.92 |
| `Shine` | diagonal shine image, 12 % | ImageLabel; the shine sweep runs over it |
| `Sparkle` ×2 | white 4-point stars, 24 px and 18 px | **rename** `Sparkle1`, `Sparkle2` (they twinkle) |
| `Outline` | inner light rim, #FFF3C4 at 60 %, 2.5 px | Frame + UIStroke |
| `Render` | the chest art, 290 × 290 | ImageLabel `Render` (art per bundle) |
| `Title` "TEST BUNDLE" | Fredoka Bold 46, white, 5.1 px outline, hard shadow (0, 3) | `Title` Frame{Shadow, Text}, FitLine |
| `Title` "NEW!" | rotated 15.8°, yellow → orange gradient text | **rename** `NewBadge` |
| `Counter` "4x Value" | Fredoka One 45, white, 3 px outline | **rename** `ValueLabel` |
| `GiftBtn` | cyan gradient (#7DF3FF → #0F9BD0) 58 × 58 button, corner 16, 3 px outline, hard shadow #043F57 (0, 4), gift `Icon` 42 px, inner `Outline` #C9FBFF | `GiftBtn` (Shine, Icon, Outline kept) |
| `PriceBtn` | lime gradient (#C8FB4A → #6FBF0A) 210 × 58 button, corner 17, hard shadow #2B5200 (0, 4), `Gloss` bar, inner `Outline` #EAFFA6, `Content.Price` "160" Fredoka Bold 30 | `PriceBtn` (Shine, Gloss, Outline, Content.Price kept) |
| **outside the card:** `Counter` "100D 00H 43M 23S" | the countdown, Fredoka One 24, red #FF3535, no outline | **move into the card**, rename `Countdown` |
| **outside the card:** `Counter` "Click here to Inspect" + `image 15` (magnifier, 24 × 21) | the inspect call to action, Fredoka One 24, white, 2.7 px outline | **move both into the card** as `InspectBtn` { `Icon`, `Label` } |

**Import notes.** Use the same pipeline as your other screens: Figma → `StarterGui.UI.Drafts` → promoted.
- The countdown, the inspect label and the magnifier are **siblings of ChestSingle, not children**. Imported on
  its own, the card loses them (compare `15b` with `15`). Move them into the card in Figma first, or list them
  in the pipeline's `extra` / `move`, so they stay attached on every screen size.
- **Duplicate names:** two `Title`s and three `Counter`s. Rename them as in the table. The binder finds parts by
  name, so duplicates break it.
- Hard shadows become UIShadow (BlurRadius 0) or an offset copy. Outlines become UIStroke with `BaseThickness`.
  Fredoka Bold / Fredoka One become FredokaOne (TextSize ≈ 1.155 × the Figma px).
- All anchors 0.5,0.5 (your import rule). The card is one aspect-locked section.

### What fills it (per bundle, from `BundleCatalog`)
| Part | Field | Behaviour |
|---|---|---|
| `Title` | `DisplayName` | "TEST BUNDLE" |
| `Render` | `CardImage` | the chest art, or each bundle's own art |
| `NewBadge` | `NewUntil` (default `StartsAt` + 7 days) | hidden after that date |
| `Countdown` | `EndsAt` | format `%dD %02dH %02dM %02dS` → "100D 00H 43M 23S". Updated once per second from `workspace:GetServerTimeNow()`. At 0 the card closes and the bundle leaves the store |
| `ValueLabel` | `ValueText` | "4x Value" |
| `Content.Price` | product price from `GetProductInfo` | never hard-coded |
| `PriceBtn` when owned | n/a | shows OWNED ✓. The gift button stays active |

### Interactions
- **Inspect**: `InspectBtn`, the chest `Render` and the card body all open the showroom on this bundle (§3).
- **Gift**: opens the gift picker (§10). **Buy**: StoreService (§9). Both also exist inside the room.
- **Close**: the design has **no close button**. Add one (the shop's CloseBtn art) plus click-outside, Esc and B.
- **Gamepad:** the default selection is `InspectBtn`; the D-pad moves to Gift / Buy; B closes.
  **Touch:** tap the card to inspect; the buttons are separate tap targets.

### When it shows (your rule, 2026-10-08)
- **Every time a player joins the game**: on their very first join and on every rejoin, the card pops up.
- It appears once the player lands in the lobby, after the lobby's entrance intro, so it never covers the
  loading screen. It's tied to the join, not to lobby visits, so coming back from a match does **not** show it
  again.
- A lobby or shop button reopens it any time, and exiting the showroom returns to it.
- **First-time players:** the card is the first thing they see after the lobby intro. If you add a tutorial or
  name/avatar setup later, show the card right after it, not on top of it.
- Still open (S6): what happens on join when the player already owns the bundle, or nothing is on sale.
  Recommended: skip the popup then (no button to press, nothing to sell).
- **How it's detected:** client-side, the lobby controller shows it on the first lobby entry after
  `Players.LocalPlayer` joins (a flag in client memory, which resets on every rejoin). No save-file field is needed,
  and a first join vs a rejoin behave the same.

### Card tweens
| Moment | Motion |
|---|---|
| Appear | the backdrop dims to 40 %. The card pops 0.6 → 1.04 → 1 (0.35 s Back Out) with a fade. Then **NEW!** stamps in (scale 1.6 → 1, rotation 30° → 15.8°, 0.25 s Back Out) and the title slides in 12 px |
| Idle | the chest bobs ±4 px (2 s, Sine InOut) with a ±2° sway. `Sparkle1/2` twinkle (scale 0 → 1 → 0 plus a 90° turn, 0.4 s) every 1.25 s, out of step, like the reference's sparkle. A `UiFx.Shine` band crosses the card every ~4 s. NEW! wobbles ±3° (1.2 s) |
| Countdown | ticks every second. Under 1 hour it pulses (transparency 0 ↔ 0.3, 1 s) |
| Hover card / chest / Inspect | the chest grows 1 → 1.06 and tilts 3°. The magnifier wiggles and "Click here to Inspect" brightens |
| Hover Gift / Buy | 1 → 1.04 (0.12 s Back Out); the inner `Outline` goes opaque white |
| Press Gift / Buy | **pushes down into its hard shadow**: the button moves +4 px and the shadow offset goes 4 → 0 (0.06 s), back on release. The design's hard shadows make this read as a real button |
| Inspect | chest bump (1 → 1.15 → 1, 0.18 s), then the TV transition covers everything (§3) |
| Close | 1 → 0.92 plus fade out (0.15 s); the backdrop fades |

---

## 3. Feature 1: the UI transition ("TV on" / "TV off")

It starts from the **card**: the card's Inspect button triggers it. Exit plays it in reverse and lands back on the card.

### Parts (one ScreenGui, built in code or as a small template)
`ShowroomTransition` ScreenGui: `IgnoreGuiInset = true`, `ScreenInsets = None`, `ResetOnSpawn = false`.
`DisplayOrder = 71`: ScreenPolicy's Transition layer is 70 (InkSplatterScreen) and the old menus' ink wipe is
60. Neither runs at the same time as this one.

| Part | What it is |
|---|---|
| `Dim` | full-screen Frame, #0E0D14, starts at BackgroundTransparency 1 |
| `TopPanel`, `BottomPanel` | two half-screen Frames in the same colour (AnchorPoint 0.5,1 and 0.5,0, at y 0.5), hidden until the line phase |
| `TopEdge`, `BottomEdge` | 2 px white Frames on the panels' inner edges (they ride the opening) |
| `LineL`, `LineR` | 2 px white Frames, one anchored at each screen edge, growing toward the centre |
| `Core` | a white line with a soft glow image behind it (≈ 12 px tall, white→transparent vertical gradient) |

Use **Offset pixels for line thickness** (2 px at 1080p, never below 1 px), so it stays crisp on phones.

### Timeline (t from the Inspect click)

| t | Do | Tween |
|---|---|---|
| 0.00 | `Dim` 1 → 0 (it covers the card and the lobby) | 0.12 s Quad Out |
| 0.12 | **Screen is dark.** Hide the card (and the lobby screens), clone the room, take the camera, spawn your character mid-draw, apply the lighting preset. Show the panels (opaque), hide `Dim`. | instant |
| 0.15 | `LineL`/`LineR` Size.X 0 → 0.5 | 0.07 s Quad In |
| 0.22 | `Core` Size.X 0 → 1 from the centre, transparency 0.4 → 0 | 0.08 s Quad Out |
| 0.30 | hold | 0.03 s |
| 0.33 | panels open: each panel's Size.Y 0.5 → 0 (top shrinks up, bottom shrinks down). Edges ride along and fade out in the last 30 % | 0.25 s Sine InOut |
| 0.33 | start the showcase HUD intro (§6) and let the draw play | |
| 0.58 | destroy or hide the overlay | |

**Exit ("TV off", not in the video, mirrored):** panels close 0.2 s Quad In, then the line shrinks to a centre
dot 0.1 s with a white flash. Under full cover, restore the camera and lighting, and show **the card** again.
`Dim` 0 → 1 over 0.15 s.

**Loading:** if the skin's textures aren't loaded yet, hold the dark state (at most ~0.6 s) while
`ContentProvider:PreloadAsync` runs. Start preloading **when the card opens**, so the wait is normally 0.

```lua
-- sketch: ShowroomTransition.playIn(onCovered)
local function tw(obj, t, style, dir, goal)
	local tween = TweenService:Create(obj, TweenInfo.new(t, style, dir), goal)
	tween:Play()
	return tween
end
tw(Dim, 0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { BackgroundTransparency = 0 }).Completed:Wait()
onCovered() -- hide the card, swap scene/camera while nothing is visible
TopPanel.Visible, BottomPanel.Visible, Dim.Visible = true, true, false
task.wait(0.03)
tw(LineL, 0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { Size = UDim2.new(0.5, 0, 0, 2) })
tw(LineR, 0.07, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { Size = UDim2.new(0.5, 0, 0, 2) }).Completed:Wait()
tw(Core, 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { Size = UDim2.new(1, 0, 0, 12) }).Completed:Wait()
task.wait(0.03)
LineL.Visible, LineR.Visible, Core.Visible = false, false, false
tw(TopPanel, 0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, { Size = UDim2.fromScale(1, 0) })
tw(BottomPanel, 0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, { Size = UDim2.fromScale(1, 0) })
```

**Gotchas from this codebase:** don't route this through `UiScreens.Transitions` fades. They record and restore
transparencies, which would fight these tweens. Keep it its own gui. In Edit-mode previews, TweenService
doesn't advance while Studio isn't drawing.

---

## 4. Feature 2: the showroom build (the 3D room)

### What the reference room is
A box "tunnel" with **square grid cells**. The back wall is 10 × 6 cells. Walls are dark slate with bright white
grid lines. The back wall is a light grey lightbox with the game logo in dark grey. Surfaces get **lighter and
lower-contrast with distance**, which is exactly what **fog** does. The reference camera sits on the
room's centre line, looking straight at the back wall. INKWAVE's room uses the **same box**, but the camera sits
behind your character's shoulder like in matches, so the floor is moved to the character's feet (table below).

### Build (Studio, studs; grid cell = 4 studs)

| Part | Size (X, Y, Z) | Position (floor top at y 0, looking −Z) | Colour | Notes |
|---|---|---|---|---|
| `BackWall` | 40 × 24 × 1 | (0, 12, −46.5) | 150, 156, 162 | SurfaceGui with the logo |
| `LeftWall` / `RightWall` | 1 × 24 × 58 | (∓20.5, 12, −17) | 41, 42, 55 | reaches 12 studs **behind** the camera so no edge shows |
| `Floor` | 40 × 1 × 58 | (0, −0.5, −17) | 53, 57, 69 | the character stands on it |
| `Ceiling` | 40 × 1 × 58 | (0, 24.5, −17) | 25, 27, 35 | |
| `CharacterPoint` | Attachment | (0, 0, −8) | | your character's feet, facing −Z |
| `ShoulderCam` | Attachment | (1.6, 9.8, 9.9) | | default camera (as built): the match camera's place (boom 18, pivot 7.4 + lens lift 0.6, pitch −5.7°), looking at the character's chest, attribute `LookAt` (0, 4, −8). The character aims at `CharacterPoint` attribute `AimAt` (0, 5, −46) |
| `FrontCam` | Attachment | (−5, 5, −16) | | 3/4 front view of the character |
| `ItemPoint` | Attachment | (0, 6, −22) | | Item Only pivot (turntable) |
| `ImpactSurface` | = BackWall front face | | | test-fire splats land here |

- All parts: Anchored, `CanCollide/CanTouch/CanQuery = false` (only BackWall keeps CanQuery for test-fire
  rays), `CastShadow = false`, Material SmoothPlastic.
- **Grid:** one 256 × 256 PNG: transparent, with a white 10 px line on its top and left edges. Put a `Texture` on
  every inner face with `StudsPerTileU/V = 4` and `Transparency ≈ 0.1`. One upload, crisp at any distance.
- **Logo:** a `SurfaceGui` on BackWall (Face Front, `LightInfluence = 0`, ~20 px/stud) holding the INKWAVE logo
  ImageLabel (≈ 55 % of the wall's width, dark grey 90, 95, 105) and a big white radial-glow ImageLabel at 0.7
  transparency behind it.
- **Camera:** the match camera's FOV and shoulder offset (`CameraConfig.Shoulder.MaxOffset` = 2.2), so the shot
  looks like gameplay. The character stands left of centre with the back wall and logo behind it, leaving the
  right side free for your stats card (§6). Tune the boom by eye against a match screenshot.
- **Where:** keep the model in `ReplicatedStorage.Showroom.Room`. The client clones it into Workspace on open,
  far from everything (e.g. y = 3000), and destroys it on exit. It is client-only, so every player can use the
  same coordinates.

### Lighting preset (client, applied under the dark cover, restored on exit)
- **Fog does most of the look:** `Lighting.FogColor = (170, 175, 182)`, `FogStart = 8`, `FogEnd = 120`.
  Legacy fog is ignored while an `Atmosphere` exists, so parent the lobby's Atmosphere to nil (keep a
  reference) and put it back on exit. Tune by eye: near walls stay dark, the back wall lands at ≈ 60 % grey.
- `Ambient = OutdoorAmbient = (115, 115, 125)`, `GlobalShadows = false`, and switch off the lobby's
  Bloom/DepthOfField/SunRays/ColorCorrection while open (cache every property you change).
- Optional: a weak `SurfaceLight` on BackWall (Face Front, Brightness 0.6, Range 40, Angle 120) for the soft
  glow on the near end of the side walls.

### INKWAVE twist (recommended, S7)
Test-fire shots paint **ink splats on the back wall** in the player's ink colour, fading after ~3 s (§7). It
shows off the ink while previewing a skin, which the reference room can't do.

---

## 5. Your character holding the gun (third person, like gameplay)

**Your decision S2:** no first-person arms. The room shows **your own INKWAVE character holding the skinned gun,
seen over the shoulder the way it looks in a match.** The skin is shown on exactly the model and pose players see in
gameplay.

### The character
- Spawn it with `CharacterVisualController:CreateDisplayPuppet({ CFrame = CharacterPoint, UserId = LocalPlayer.UserId,
  WeaponId, Skin, Color = your ink, Parent = room })`. LobbyView already uses this call for the lobby avatar, so it
  shows your own avatar holding the gun with both model halves and the backpack. Until your avatar has loaded it
  shows the Default one, then swaps.
- The skin comes from the new `SkinLook.apply` (§12.1), which `Puppet:SetWeaponModel` will call.
- **Two additions to DisplayPuppet** (today it only has `SetCFrame`, `SetEmote`, `SetColor`, `SetForm`, `Destroy`):
  `PlayAction(action, data?)` and `SetAim(yaw, pitch)`. Both pass straight to its inner Puppet, so the room plays the
  match's own actions. Existing callers (lobby, results podium) are unaffected.
- **Aim:** the character aims at the point on the back wall under the cursor (or the stick), so shots land where the
  player points.

### Animations (the match's where they exist)
| Action | Source | Notes |
|---|---|---|
| Idle / aim pose | the match's armed idle | what you see in gameplay |
| Fire | the match's `"Fire"` action | exactly how firing looks in gameplay |
| Draw | the match's weapon-swap pose if it has one, else a short raise (≈ 0.6 s) | on open and on item switch |
| Reload | the match's reload pose if it has one; **check**, else a new third-person clip, stretched to `Magazine.ReloadTime` | |
| Inspect (F) | **new** third-person clip, ≈ 3 s: lift the gun, turn it to show both sides, back to idle | the camera eases toward `FrontCam` while it plays |

New clips are authored on the INKWAVE character rig and **published to the group that owns the place**. Clips owned
by a personal account won't load in a group game.

### Views (the view tile beside the item tiles, S17; V / D-pad)
**Your decision (2026-10-08, after the playtest): the room opens in Front.** From behind, the gun points away from
the camera and the right arm hides it, as in a match. V / the view tile cycle **Front → Shoulder → Item Only → Front**.

| View | What it shows |
|---|---|
| **Front** (opens here) | a 3/4 front view that shows the skin on you; drag orbits, scroll zooms. A click (not a drag), the trigger or the touch FIRE button swings to Shoulder (0.6 s Quint Out), where you test fire |
| **Shoulder** | over the right shoulder, like gameplay; test fire works here |
| **Item Only** | character hidden. The weapon moves to `ItemPoint` in profile (`WeaponModels.sideView`). The camera glides in (0.6 s Quint Out) to `WeaponModels.fitDistance`. **Handles like the Loadout page's preview (your decision, 2026-10-08):** a mouse or one-finger drag turns it freely in any direction and the release speed carries on, the gamepad right stick turns it, and scroll, pinch or the left stick zooms (`SpinMath`). Left alone for 2 s it eases upright into a slow spin. No play / pause badge. |

The reference's No Gloves view is dropped: it only makes sense with first-person hands. Leaving Item Only cuts back
and plays Draw; going from Front to Shoulder plays Draw too.

---

## 6. Features 3 + 5: the showcase HUD (your Figma frame)

**Source:** Figma "Splatoon UI" → Gameplay HUD → the second *Gameplay Polishing* frame (**591:646**, 1920 × 1080
over the baseplate backdrop, not imported). It is on screen **the whole time the showroom is open**, over the room
and your character. Renders: `frames/16` (on screen, from your screenshot) and `frames/16b` (the frame alone).

It **replaces** the reference's right-hand info panel and its bottom bar (Exit / view tile / item card). Your
character stands in the empty centre-left; the stats card sits on the right.

### How the frame is built, and what each part becomes in Roblox
Positions are at 1080p, inside the 1920 × 1080 frame.

| Figma layer | Where | What it is | In Roblox |
|---|---|---|---|
| `Group 365` (with `Group 395/394`) | x 1393–1868, y 189–890 | the blue jelly **stats card**: Bubble 1–3, two `Body` vectors, Shine (9) + Swirls (9), and a dark `Panel` (380 × 610, gradient #2A2246 → #151029, 4 px #0A0712 outline, corner 28, Halftone / Splatter / Shine overlays) | **rename `StatsCard`**. It is the same Group 365 your weapon shop already imports as `StatsCard`, so the room reuses the shop's part names and fill code |
| `Panel/Title` "MP5" | top of the panel | Fredoka Bold 50, white | weapon (or skin) name |
| `KillsChip` › `Counter` "0 KILLS" | under the title | cyan chip (#7DF3FF → #0F9BD0), Fredoka Bold 18 | a kill count, see S18 |
| `Stat1`–`Stat6` › `Label` + `Counter` (+ `Band` on 1, 3, 5) | 6 rows | labels Fredoka Bold 18 white, values Fredoka Bold 20 lime #AEEE22, striped bands | Damage Per Second · Damage · Head Damage · Fire Rate (RPS) · Ammo · Fire Mode |
| `Chart` › `Shot1`–`Shot10` (`Bar` + `Counter`), `Baseline`, `Caption` "Spread Per Shot" | bottom of the panel | 10 yellow bars (#FFE877 → #F0A516), each with its value above | the spread-per-shot chart |
| `Group 371` › `Swirls` › `Counter` "BACK" | bottom-left, x 86, y 971, 300 × 83 | the red jelly BACK button used on your other lobby screens | **rename `BackBtn`** (label `Label`). It is the room's **Exit** |
| `GiftBtn` | x 819, y 824, 58 × 58 | same as the card's | `GiftBtn` |
| `PriceBtn` › `Content.Price` "160" | x 891, y 824, 216 × 58 | same as the card's, Fredoka Bold 40 | `PriceBtn` |
| **outside the frame:** `Group 416` › `Owned2Btn` | x 819, y 909, 124 × 124 | the **selected** item tile (lime outline + green check) | **move into the frame**, rename `Item1Btn` |
| `Passive2Btn` (`Shine`, `Outline`, `Render`) | x 983, y 909, 124 × 124 | an unselected item tile: dark gradient #0D0A18 → #1B1631, 4 px outline, corner 22, gun picture | rename `Item2Btn` |

**Import notes** (same pipeline as your other screens, Figma → `StarterGui.UI.Drafts` → promoted as `ShowroomScreen`):
- The **selected tile is outside the frame** (`Group 416` sits at page level, like the card's countdown did). Move it in, or
  list it in the pipeline's `extra`, or it is lost (`16b` shows the frame without it).
- Tile and button names come from the shop (`Owned2Btn`, `Passive2Btn`). Rename to `Item1Btn` / `Item2Btn` and keep
  one selected look (Owned2Btn's) and one normal look (Passive2Btn's) as templates. More bundle items get copies.
- Many texts are named `Counter`; that is fine where each sits in its own named frame (`Stat3/Counter`), which the binder
  can address. `BACK`'s label should be renamed `Label`.
- All anchors 0.5,0.5; StatsCard, BackBtn and the bottom group (Gift, Price, tiles) are separate sections so they stay
  pinned to their edges on every screen size.

### What fills it
| Part | Source | Behaviour |
|---|---|---|
| `Title` | weapon `Catalog.WEAPONS[...].Name` (or the skin name, see S16) | "MP5" in the design |
| `KillsChip` | see S18 | "0 KILLS" |
| `Stat1`–`Stat6` | `LobbyController.WeaponStats.rows`, the same rows in the same order as your design (Damage Per Second, Damage, Head Damage, Fire Rate, Ammo, Fire Mode) | the shop's stats card already fills these |
| `Chart` | the shop's spread chart: `Spread.*` or `Pellets.Cone`, bar = value / 8°, the number above each bar | |
| `Item1Btn`, `Item2Btn` | the bundle's skins, each tile showing its gun (`WeaponModels.icon`) | click = switch the character's gun to that skin; selected = Owned2Btn's lime outline + check |
| `PriceBtn`, `GiftBtn` | `StoreButtons` (§9) | same states and tweens as on the card |
| `BackBtn` | Exit | TV-off transition back to the card (§3) |

### Rarity and description (your list's feature 3)
Your frame has **no rarity or description yet**. The data stays as planned:
- **Rarity** (new `Shared.Config.Rarity`): `Common` 1★ (180, 186, 196) · `Uncommon` 2★ (112, 214, 120) ·
  `Rare` 3★ (90, 160, 255) · `Epic` 4★ (184, 110, 255) · `Legendary` 5★ (232, 96, 104).
- **Per skin** (`ItemCatalog` SKINS, today `{Id, ItemId, DisplayName, SortOrder, Price}` in coins): add `Rarity`,
  `BundleId?` and `Premium = true` (no coin price; only from a bundle or gift). Owned copies already fit
  `Inventory.Items[id] = {ItemId, SkinId, Serial, AcquiredAt}`.
- **Per weapon** (`UIController.Catalog.WEAPONS`, today `{Name, Archetype, Icon?}`): add `Difficulty` 1–5 and a one- or
  two-line `Description` with a match-up tip, for all 7 weapons.

Where it shows is decision **S16**. Recommended: inside your StatsCard header. The title becomes the skin name in its
rarity colour, with the weapon name and the rarity stars + tier name as a line under it (where the kills chip is, or
next to it), and the description as a short line above Stat1. The card may need to grow ~60 px taller; check it still
clears the PriceBtn on a phone.

### HUD tweens
| Moment | Motion |
|---|---|
| Room opens (after the TV-on, §3) | StatsCard slides in from the right edge (0.35 s Back Out) and its bubbles pop in one by one; BackBtn slides up from the bottom-left; Gift, Price and the tiles rise in, staggered 0.05 s |
| Stats intro | rows fade in top to bottom, 0.05 s apart; each value **counts up** from 0 (0.35 s); the chart bars **grow** from the baseline one after another (0.04 s apart), their numbers popping in on top |
| Rarity (if added, S16) | stars stagger 0.1 s apart, each fading from white to the rarity colour (the reference's stagger, `frames/04`) |
| Switch item (tile click) | the new tile takes the lime outline and the check pops (scale 1.4 → 1); values **tween from the old numbers to the new ones** and bars grow or shrink to the new heights (0.3 s), so the difference shows; the character plays Draw with the new skin |
| Hover tiles / BACK | 1 → 1.05 (0.12 s Back Out); BACK's jelly wobbles (the lobby's existing jelly-button hover) |
| Press | Gift / Buy / tiles push down into their hard shadow (§9); BACK squashes 0.9 and springs back |
| Leaving | everything slides back out the way it came (0.2 s) while the TV-off starts |
| Idle | StatsCard's bubbles bob slowly; the jelly shine drifts |

---

## 7. Feature 4: testing out firing

**Client-only. Never call the real WeaponController or any fire remote.** In the lobby the player has no
character, the input context is "Menu", and `WeaponController.syncTrigger` only works in "Gameplay", so the real
gun can't fire there anyway. The room runs its own small fire loop with the weapon's real numbers.

- **Input**: only while the room is open, through a new "Showroom" route in `LobbyController.InputRouting`.
  Clicks on GUI are ignored via `gameProcessedEvent`.

  | Action | PC | Gamepad | Touch |
  |---|---|---|---|
  | Fire | LMB | RT | FIRE button (right side) |
  | Reload | R | X | RELOAD button |
  | Inspect | F | Y | INSPECT button |
  | Next / previous bundle item | E / Q or the item tiles | RB / LB | the item tiles |
  | View (Shoulder / Front / Item Only) | V (button: S17) | D-pad up | a view button (S17) |
  | Exit (back to the bundle card) | Esc or BACK | B | BACK |
- **Fire behaviour per weapon:** read `WeaponConfig`, so the preview feels like the real gun. That covers
  `FireInterval`, 3-round `Burst` (InkBurstRifle), `Pellets` (InkShotgun), `SemiAuto` (InkPistol), the sniper's
  `Charger.ChargeTime`, and the RPG's `Blaster.Rocket`. Use the shared `Weapons/Archetypes/Common/ShooterRules`
  helpers where they're pure. Track `Magazine.Size`; when it's empty, auto-play `Reload` stretched to
  `Magazine.ReloadTime`. Your HUD has no ammo counter; the stats card's Ammo row stays the weapon's full magazine.
  Touch players need FIRE / RELOAD / INSPECT buttons, which the frame doesn't have yet: reuse the match HUD's
  touch buttons (phase 9).
- **Per shot**, reusing the match's own visuals, all client-side and server-free:
  - `ProjectileRenderer:Spawn` for the ink round, the same one players see in matches. Its header says it
    never paints or damages.
  - `FXController:Play("MuzzleSplash", …)` at `Grip.Muzzle`.
  - The shot sound via `FeedbackMap.soundOf` → `AudioController:Play`.
  - The character's `PlayAction("Fire")` (needs the DisplayPuppet addition in §5), and the round leaves from the
    held gun's `Grip.Muzzle`.
  - Camera recoil exactly as in matches (`WeaponConfig.Recoil`, 0 on InkAK).
- **Where shots land:** BackWall gets `ProjectileRenderer:PlayImpact` / `FXController:Play("PaintImpact", …)`
  plus an **ink splat** image on the wall (SurfaceGui ImageLabel) in the player's ink. Fade it after 3 s and keep
  at most ~30 (pooled). The RPG uses `PlayExplosion` and a big splat.
- **No damage, no server, no ink tank.** Everything else should look like a shot in a match.

---

## 8. Feature 5: the weapon's stats

Done by your StatsCard (§6): the six rows and the spread chart, exactly the numbers the weapon shop shows, from
`LobbyController.WeaponStats`. Skins are cosmetic, so these are always the weapon's stats.
- Factor the shop's StatsCard fill code (Screens/WeaponShopScreen) into a shared `StatsCard` module that both the shop
  and the room call, so the two cards can never disagree.
- Values count up on open and tween between weapons on an item switch (§6).
- The shop's chart already follows the spread values; the room reuses it.
- Optional later: a **Range** row (`WeaponConfig.Range`) and a **Mobility** row (`MoveSpeedFiring`). The design has six
  rows, so adding them means a taller card.

---

## 9. Feature 6: buying (and its tweens), from the card or the room

### Money model
- The reference sells the bundle for **Robux** (160). On Roblox that means a **Developer Product**: create one per
  bundle in Creator Dashboard → *your group's experience* → Monetization → Developer Products. **Game Passes are
  the wrong tool**: they can't be gifted and are one per account forever.
- Read the real price with `MarketplaceService:GetProductInfo(id, Enum.InfoType.Product).PriceInRobux` (server,
  cached) and show it on the card's `PriceBtn` and in the room. Never hard-code the number.
- **Currency icon:** your card shows a plain "160". The lobby also shows coins, so players may read it as coins.
  Add a Robux icon before the number (decision S14).
- If you later add a premium currency (the lobby already shows Gems as 0), bundles can carry a gem price too. The
  flow below is the same, minus the Robux prompt.

### One button behaviour, two places
The card's `PriceBtn` / `GiftBtn` and the room's buy/gift buttons share one client module, `StoreButtons`. Both
show the same states and tweens and talk to the same StoreService request, so buying in one place updates the
other. Your showcase HUD already uses the card's button art (lime PriceBtn, cyan GiftBtn) under the stats card.

### Server: `StoreService` (new, `ServerScriptService.Server.Services.StoreService`)
1. The client fires the new remote `RequestStorePurchase { Kind = "Buy", BundleId }` (declaration in §12.3).
2. The server checks: the bundle exists, it's on sale now (`os.time()` inside its window), and the player doesn't
   already own every skin in it. Then it calls `MarketplaceService:PromptProductPurchase(player, productId)` itself.
3. `MarketplaceService.ProcessReceipt` (only ONE handler in the whole game):
   - If the player isn't in the server or their profile isn't loaded, return `NotProcessedYet`. Roblox retries
     on their next join.
   - Yielding work first, because profile mutators can't yield: reserve one global **serial** per new skin (§10).
     Gaps from retried receipts are fine.
   - Then **one** `DataService:Update(player, mutator)`. If `Receipts[PurchaseId]` is already there, it does
     nothing. Otherwise it adds each skin as an `Inventory.Items` entry with its serial, using the same pure
     helpers as `Inventory.GrantItem`, and records the PurchaseId (keep the last ~200).
   - If the bundle's base weapon isn't owned, the grant includes it, because the existing rules refuse a skin
     without its item (`ItemNotOwned`). See decision S11.
   - `DataService:SaveAsync(player)`. Return `PurchaseGranted` only once it has saved, and `NotProcessedYet` on
     any failure.
4. Tell the client through the existing Notify channel: `{ Kind = "StoreResult", Data = { BundleId, Ok, Granted,
   Serials } }`. That's the same shape as today's `PurchaseResult`, so `PlayerDataSync` refreshes the views.
5. On `PromptProductPurchaseFinished(userId, productId, isPurchased)` with `isPurchased = false`, notify
   "cancelled" so the button resets. The grant itself only ever comes from ProcessReceipt.

Coin purchases keep their own path (`RequestPurchaseItem` → InventoryService). Premium skins have no coin price,
so they never show there.

### Buy button tweens (`StoreButtons`, card and room)
| State | Look and motion |
|---|---|
| Idle | your lime `PriceBtn`. The `Gloss` bar stays; if you add the Robux icon (S14), give it the reference's **✦ sparkle** (scale 0 → 1 → 0 plus a 90° turn, 0.4 s, every 1.25 s). A `UiFx.Shine` band crosses the button every ~4 s |
| Hover | 1 → 1.04 (0.12 s Back Out); the inner `Outline` (#EAFFA6) goes opaque white |
| Press | **push down into the hard shadow**: +4 px down, shadow offset 4 → 0 (0.06 s), back on release |
| Waiting (prompt open) | `Price` text → "···" pulsing (transparency 0 ↔ 0.4, 0.6 s). Clicks are blocked. A 60 s timeout resets it |
| **Success** | a white shockwave ring expands from the button (size ×3, fade, 0.4 s). An **"UNLOCKED!"** title slams in (scale 1.6 → 1, 0.25 s Back Out) with confetti in the rarity colour. The button **morphs to OWNED ✓**: text crossfade, gradient lime → white. On the card the chest pops open (bump plus a white flash) and the NEW! badge flips away. In the room, the back-wall glow pops in the rarity colour, the stars sweep again, the serial chip `#0042` pops in, and `Inspect` plays as a celebration |
| Cancel / fail | horizontal shake ±8 px, 3 cycles in 0.3 s, back to idle. On a real failure, a toast "Purchase didn't go through, you weren't charged" |
| Owned | OWNED ✓ (no price). The gift button stays active |

---

## 10. Feature 6: gifting (and its tweens), plus limits and serials

### Gift flow (robust "gift token" design)
1. The cyan **GiftBtn** (card or room) opens the **GiftPicker**: players in this server, plus username search
   (server `Players:GetUserIdFromNameAsync`). Each row shows a headshot (`rbxthumb://type=AvatarHeadShot&id=…`)
   and the name. Rows of players who already own the bundle are greyed out ("Owns it").
2. Pick someone → **SEND GIFT → @name** → `RequestStorePurchase { Kind = "Gift", BundleId, RecipientId }`.
3. The server validates:
   - the recipient isn't the buyer and exists;
   - they don't own the bundle (their online profile, else a read of their saved data);
   - the bundle is on sale.

   It stores `profile.PendingGift = { BundleId, RecipientId, Expires = now + 600 }`, then prompts the **gift
   product** for that bundle (a second Developer Product with the same price, e.g. "Gift: Test Bundle").
4. In ProcessReceipt, the gift product grants the buyer a **GiftToken {BundleId, PurchaseId}** first (idempotent
   like §9). Then it immediately *spends* the token on `PendingGift.RecipientId`:
   - recipient in this server → grant into their loaded profile and notify them;
   - otherwise → append to the recipient's **GiftInbox** (as built: a `GiftInbox_<userId>` key in the profile
     DataStore, `UpdateAsync`, deduped by PurchaseId; `Data/SingleStore.spec` allows no other DataStore). On their
     next join, StoreService moves inbox entries into their profile and shows the popup.
   - If delivery fails (no pending gift, expired, recipient now owns it), **the token stays with the buyer**, who
     can send it later from the inventory. No Robux is ever lost to a race.
5. Optional: a `MessagingService` ping, so a recipient on another server gets the popup right away.

### Gift tweens
- **Gift button:** the same hover/press as the buy button (§9). On hover the gift `Icon` wiggles (rotation ±12°,
  0.4 s, Sine).
- **Picker:** the panel slides up from under the card (or the room's bottom bar), 0.3 s Quint Out, while the
  background dims to 50 %. Rows fade in staggered 0.03 s. The selected row gets a white stroke and scales to 1.03.
- **Sent:** a gift box drops into the centre (Bounce Out 0.5 s), shakes twice, the lid pops up and spins away,
  and ribbons/confetti burst. Then a toast: "Gift sent to @name!".
- **Received (recipient):** a toast "@buyer sent you **Test Bundle**!" with OPEN and PREVIEW. OPEN plays the
  same box animation with the skins flying out. PREVIEW opens the bundle card, and from there the room.

### Limited bundles, timer, serials
- `BundleCatalog` entries carry `StartsAt` / `EndsAt` (UTC unix time), `NewUntil` and `Limited = true`.
- The card's **Countdown** uses `workspace:GetServerTimeNow()` and your format, `100D 00H 43M 23S`. Change the
  text once per second, not every frame.
- The server refuses to *prompt* outside the window. It still honours receipts that arrive late, because the
  player already paid.
- **Serials (as built):** InventoryService already numbers every copy with a global serial (`EnsureSerialsAsync` /
  `TakeSerial`), so the store reuses it through the new `Inventory.GrantCopiesAsync`: no separate Serials store.
  Show `#0042` in the room, inventory and kill feed card. Optionally show "of N sold" when the bundle ends.
- **Trading later:** before enabling trades of Robux-bought items, check `PolicyService:GetPolicyInfoForPlayerAsync`
  → `IsPaidItemTradingAllowed`.
- **The chest must not be a paid random box** unless you add the `ArePaidRandomItemsRestricted` policy check and
  published odds. A bundle with fixed, previewable contents is fine (decision S13).

---

## 11. Things the video has that weren't on your list (all included above)

1. **The offer itself:** your bundle card replaces the reference's shop page (§2). It still gets the reference's
   countdown, LIMITED rules and gift + price on the offer.
2. **View modes**: in INKWAVE, Shoulder / Front / Item Only (§5), adapted from the reference's three.
3. **Draw, inspect and reload animations** (§5), done in third person on your character.
4. **Switching items inside the room** via the item card (hover = red tint), with the info re-intro (§6).
5. **Item Only camera glide + ⏸ badge**, plus drag-rotate and zoom (§5).
6. **Hover states** on every tile (white label strip) and on the price button (white outline).
7. **The ✦ sparkle** on the Robux icon (§9).
8. **Exit** and its reverse transition, back to the card (§3).
9. **Hiding other UI** while in the room: lobby screens and HUD bits. The reference still showed its
   FPS/PING overlay; keep yours hidden.
10. **Preloading** from the moment the card opens, so the reveal never shows pop-in (§3).
11. **Touch and gamepad** controls (§§2, 7): your decision D3 is PC + mobile + console.
12. **Server-owned money logic**: receipts, idempotency, gifts, serials, sale windows (§§9–10).

---

## 12. Where it plugs into the WIP place

_From a code survey of `reference/aim_zoom/code/mirror`, a 2026-10-07 copy of the place's 946 scripts. Re-check
against Studio before editing: the place has moved on since that copy, and other sessions edit it._

### 12.1 Skins must render first (new `Shared.Weapons.SkinLook`)
**Today:**
- `WeaponSlots.SkinAttribute` maps a slot to `SkinPrimary` / `SkinSecondary` / `SkinUtility`, and
  `WeaponService.publishSlots` writes those combatant attributes.
- `CharacterVisualController` passes them to `Puppet:SetWeaponModel(weaponId, skin)`, which **stores the skin but
  draws the gun as authored**. `LobbyController.WeaponModels.clone(itemId, _skinId)` ignores it too.
- Equipping is already validated (`Arsenal.validateSlots`: `UnknownSkin` / `WrongSkin` / `SkinNotOwned`).

**Plan:**
- A skin's look is a folder `ReplicatedStorage.WeaponSkins.<SkinId>` holding, per MeshPart of the gun (`Ivory`,
  `Dark`), a ready-made `SurfaceAppearance` and/or `Color` / `Material` attributes, plus optional extra decoration
  parts welded to `Grip`. Author each SurfaceAppearance in Studio and **clone it in** at runtime. That is the
  reliable route, because setting texture maps from game scripts is restricted.
- `SkinLook.apply(model, skinId)`: removes any previous look, then applies the new one. `"Default"` does nothing.
  It's called from:
  - `WeaponModels.clone`: shop, loadout and editor previews, and the 3D icons;
  - `Puppet:SetWeaponModel`: matches. Every client already receives the `Skin*` attributes, so **other players
    see your skin** with no new networking;
  - the showroom character (it is a display Puppet, so this comes free).

  `WeaponIcon`'s "Sketch" style keeps stripping textures, so the HUD silhouettes stay as they are.
- **Art is the real cost.** Recolour and material skins (Gold, Neon, team ink) need no UVs. Painted skins like the
  reference's Koi need UV-mapped textures. Check the Ivory meshes' UVs in Blender (our `blender/` pipeline) before
  promising painted skins. See decision S12.

### 12.2 Data and profile
- `Shared.Config.ItemCatalog` SKINS: add `Rarity`, `BundleId?`, `Premium` (§6).
- The new **`Shared.Config.BundleCatalog`** holds `{ Id, DisplayName, CardImage, Skins, ValueText, ProductId,
  GiftProductId, StartsAt, EndsAt, NewUntil, Limited, Accent }`. These are the fields the card (§2) and the room
  read.
- The new **`Shared.Config.Rarity`** holds the tiers.
- `UIController.Catalog.WEAPONS`: add `Difficulty`, `Description`.
- Profile **schema v4 → v5** (`Migrations.Steps[4]`, the add-a-field kind like `v1ToV2`): `Receipts` (recent
  PurchaseIds), `GiftTokens`, `PendingGift`. Each new field must also go into ProfileSchema's `KNOWN_FIELDS`,
  `new`, `reconcile`, `validate` and `toView`, or it's dropped. Add fixture `ST.Data.Fixtures.ProfileV5` and its
  spec.
- Writes: `DataService:Update(player, mutator)`. The mutator works on a copy, must not yield, and is validated. Use
  `DataService:SaveAsync` before acknowledging a receipt. Profiles save with `UpdateAsync` under a 180 s session
  lock.
- As built: `GiftInbox_<userId>` keys live in the profile DataStore (written with `UpdateAsync`), and serials come
  from InventoryService's numbering. `Data/SingleStore.spec` forbids any other DataStore.
- "Card already shown since this join" is client memory only (it resets on every rejoin). It needs no profile field.

### 12.3 Networking
- In `Shared.Networking.Remotes`, following the `RequestPurchaseItem` pattern:
  `RequestStorePurchase = c2s("StorePurchaseRequest", "StoreService", 2, 1, "Ask to buy or gift a Robux bundle; the server validates and prompts.")`.
  Add its payload type to `Shared.Types.Net` and a validator to `RequestSchemas`. Handle it with
  `Net.Server.SetValidator` + `Net.Server.On`.
- Specs it must satisfy:
  - `ST.UIKit.Contracts.spec`: RequestSchemas has **exactly 7** validators (→ 8). Reliable, Burst 1–12,
    PerSecond ≤ 10.
  - `ST.Core.Contracts.spec`: name ≤ 50 characters, Owner and Description set.
  - `ST.QA.Integration.RemoteFuzz.spec`: a TEMPLATES entry. It saves data, so it needs two independent invalid
    fields; the live handler must refuse it, and the loadout and settings must be unchanged.
  - `ST.Damage.NoClientDamage.spec`: passes as named (no Damage / Health / Kill / Eliminat / Respawn / Heal; the
    owner isn't a damage or spawn service).
- Server → client goes through the existing **Notify** channel (`StoreResult`, `GiftSent`, `GiftReceived`), like
  `PurchaseResult`. The bundle list with real prices is pushed the same way on join.

### 12.4 Client
- **New code:**
  - `LobbyController.Screens.BundleOfferScreen`: the card's binder (fill, countdown, tweens, buttons);
  - `LobbyController.Showroom`: Transition, Scene, Camera, Character, TestFire, Screen;
  - `LobbyController.StoreButtons`: the shared buy/gift behaviour.

  Each gets a `DevBridge` command like the other controllers, for previews and specs: `Invoke("Bundle", { Id })`
  opens the card, `Invoke("Showroom", { BundleId, Item, Mode })` opens the room.
- **Two new screen templates**, each imported Figma → Drafts → promoted:
  - `StarterGui.UI.BundleOfferScreen`: your ChestSingle card, with the §2 renames.
  - `StarterGui.UI.ShowroomScreen`: your showcase HUD (591:646) with the §6 renames.

  Registering them:
  - `Keys.UiScreens` 12 → 14, and update the "exactly 12" assertions in the UI specs.
  - **ScreenPolicy:** the card must sit **over** the lobby without hiding it. The Menu layer (40) is exclusive,
    so add a non-exclusive, modal, free-cursor **"Popup"** layer at DisplayOrder 46: above the menus (40–44),
    below Results (47).
  - ShowroomScreen goes in the Menu layer at 44, with Transition "None", because the TV overlay covers the swap.
- **Lobby trigger (every join):** in the lobby flow, the first time the entrance intro finishes after the player
  joins, show `UiScreens.Show("BundleOfferScreen", { Transition = "Pop" })`, unless S6 says to skip (owned / nothing
  on sale). Later lobby returns in the same visit don't re-show it. Never during a match or a vote.
- **Character:** `CharacterVisualController:CreateDisplayPuppet`, plus the two DisplayPuppet additions
  (`PlayAction`, `SetAim`) from §5. Check whether the match has reload and weapon-swap poses before authoring new ones.
- **Camera:** `LobbyView.Start` sets `CameraController:SetMode("Scripted")` and binds `InkwaveLobbyCamera`
  (FOV 40) with the `InkLobbyDepth` depth of field, which would blur the room.
  - Add `LobbyView.Suspend/Resume`. While the room is open, unbind the lobby camera and disable the DoF, then bind
    `InkwaveShowroomCamera`; undo it all on exit.
  - CameraController stays "Scripted" (it just records what's written). MapController's override only runs in
    Follow/Spectate, so it stays out.
- The **GiftPicker** is one panel shared by the card and the room, not another registered screen.
- **Reuse:**
  - `UiFx.Button` (hover/press, like the shop);
  - `UiFx.Shine` (the card's and the button's shine sweep; needs white art or a ShineMask);
  - `UIController.ViewModels.Easing` (outBack, outElastic, inOutSine);
  - `WeaponModels`, `SpinMath`, `WeaponStats`.
- **Other entry points**, all leading to the same card:
  - the shop's **SKINS** button (`Screen.Categories.SkinsBtn`; `CycleSkin()` returns false today, so it says
    "Skins - coming soon"). It becomes the weapon's skin list, where a premium skin opens its bundle card;
  - the shop's empty Premium grid and NORMAL CHEST slots can list bundles too.

### 12.5 Specs
- **New:**
  - `SkinLook` (apply / replace / Default)
  - `BundleCatalog` (every skin exists and is Premium, products set, windows valid, `ValueText` / `CardImage` present)
  - `BundleOfferScreen`: part contract (the §2 names), countdown format, popup rules (shows on the first lobby
    entry after every join, not again after matches; S6 skip rule)
  - `StoreService`: receipt replays grant once; `NotProcessedYet` while unloaded; base weapon included; gift
    token kept when delivery fails; inbox claim is idempotent
  - Migrations v5
  - the transition timeline as a pure function
  - showroom input routing
  - ShowroomScreen part contract
- **Update:** `ST.Data.ItemCatalog.spec` (asserts **0 skins**), `ST.Data.Integration.DataFlow.spec` (asserts
  `SkinId` nil), `ST.UIKit.Contracts.spec` (12 screens, 7 validators), RemoteFuzz TEMPLATES.
- **Studio testing:** developer-product purchases in Studio are free test purchases and ProcessReceipt still runs.
  Use a 2-player local server for gifts. Studio playtests write to `InkwaveProfiles_Studio`, not live profiles.

---

## 13. Decisions (answered 2026-10-08)

You chose "go with the recommendations", except **S2**.

| # | Decision | Answer |
|---|---|---|
| S1 | What do bundles cost? | Robux Developer Products |
| S2 | Who holds the gun in the room? | **Your choice: your own character in third person, like gameplay** (§5) |
| S3 | Who can receive gifts? | Anyone: players in the server + username search |
| S4 | Limited bundles | Countdown + serials now, trading later |
| S5 | Scope of the room | Bundles first, single skins also inspectable |
| S6 | Card on join when owned / nothing on sale | Skip the popup (it still pops on every other join and rejoin) |
| S7 | Test shots paint the back wall | Yes |
| S8 | Room look | Reference layout + INKWAVE logo, your card's text and button style |
| S9 | Room keys | F inspect, R reload, V view, Q/E items, Esc exit |
| S10 | First bundle | InkAK + InkPistol skins as "TEST BUNDLE" |
| S11 | Buyer doesn't own the weapon | The bundle includes it |
| S12 | Skin art | Recolour/material skins first, painted once UVs are checked |
| S13 | What the chest is | Artwork only: fixed contents, shown in the room |
| S14 | Price label | Robux icon before "160" |
| S15 | Close button on the card | Add one + click outside / Esc / B |

| S16 | Rarity and description | Inside the StatsCard header: skin name in its rarity colour, weapon name, stars + tier, one description line (card ~60 px taller; check it clears PriceBtn on a phone) |
| S17 | Switching views | A view tile beside the item tiles (same tile style); tap cycles Front → Shoulder → Item Only (the room opens in Front), label shows the current view; V / D-pad still work |
| S18 | "0 KILLS" | Your kills with this weapon (any skin), all time; add a per-weapon kill counter on the server if the profile doesn't keep one yet |

All decisions are answered (S16–S18 on 2026-10-08, recommendations). Next step: phase 0 when the user says go.

---|---|---|---|
| S16 | **Where do rarity and description go?** (your frame has neither) | **Inside the StatsCard header: skin name in its rarity colour, stars + tier, one description line** · a separate small panel · leave them out | They were on your list of features, and the card's header has room for them with a small resize |
| S17 | **How do players switch views (Shoulder / Front / Item Only)?** | **Add a small view tile beside the item tiles (same tile style)** · keys only (V / D-pad) · drop Front and Item Only | Touch players have no keys; one tile matches your design |
| S18 | **What does "0 KILLS" count?** | **Your kills with this weapon (any skin), all time** · kills with this skin · remove the chip | It only needs a per-weapon kill counter if the profile doesn't keep one yet (to check) |

---

## 14. Build order

| Phase | Deliverable | Done when |
|---|---|---|
| 0a. Skins render | `SkinLook` + `ReplicatedStorage.WeaponSkins`. Wired into `WeaponModels.clone` and `Puppet:SetWeaponModel`. Two test skins (recolours) | An equipped test skin shows in the shop, the loadout and, for other players, in a match |
| 0b. Data | Rarity table; Difficulty + Description per weapon; skin fields; `BundleCatalog` with "TEST BUNDLE" (2 skins, your chest art, "4x Value") and placeholder product ids; profile v5 | Catalog, Migrations and DataFlow specs pass |
| 1. Bundle card | Your ChestSingle imported (overlays moved in, renames, close button) → `BundleOfferScreen` + binder: fill from BundleCatalog, countdown, NEW!, tweens, popup rules, Popup layer. Inspect opens a stub for now | It pops on the first join and on every rejoin, and not after returning from a match; the countdown matches server time; it looks like `frames/15` at 1080p and fits on phone, iPad, 16:9 and ultrawide |
| 2. Room | `Showroom.Room` model, lighting preset, showroom camera, Item Only turntable with drag/zoom/pause | Opens from a DevBridge command; looks like frame `03` with no gun |
| 3. Transition | ShowroomTransition in/out: card → room → card | A frame-by-frame capture matches §3 timings ±1 frame |
| 4. Showcase HUD | Your frame 591:646 → ShowroomScreen (selected tile moved in, renames), shared StatsCard module, item tiles, BACK, Gift/Price, HUD tweens, S16 rarity/description | Switching items tweens the stats; no stuck tweens when spam-clicking; fits on phone, iPad, 16:9, ultrawide |
| 5. Character | Display character in the room, DisplayPuppet `PlayAction` / `SetAim`, Draw, Shoulder / Front / Item Only views, new Inspect clip | Your avatar holds each of the 7 skinned guns exactly as in a match screenshot |
| 6. Test fire | Fire loop per archetype, the match's Fire action, ink rounds, sound, splats, Reload | Burst/pellets/semi-auto/charge/rocket all behave like in matches |
| 7. Buy | StoreService + remote + products + receipts + `StoreButtons` on the card and in the room | A Studio test purchase grants once, from either place. Replaying the receipt grants nothing more. Leaving mid-purchase retries on rejoin. RemoteFuzz / Contracts / NoClientDamage pass |
| 8. Gift | GiftPicker (card + room), tokens, GiftInbox, popups | 2-player local server: an online gift lands right away; an offline gift lands on rejoin |
| 9. Limits + polish | Serials, sale windows, touch/gamepad, sounds, preload, specs, playtest | Full suite green; checked on phone, iPad, 16:9, ultrawide |

---

## 15. Reference frames (`frames/`)
**Your designs**
- `15` on screen at 1080p (Figma render)
- `15b` the ChestSingle frame alone: countdown and Inspect are missing, because they sit outside the frame
- `16` the showcase HUD on screen (from your screenshot); `16b` the frame alone: the selected item tile is missing, because it sits outside the frame

**The reference video**
- `01` their shop page (replaced by your card)
- `02` the transition, a 60 fps strip (brightened)
- `03` the room (reference, first person; INKWAVE uses third person)
- `04` star stagger; `04b` info panel
- `05` bottom bar; `05b` its states: No Gloves / Item Only hover, card hover, BETTA
- `06` muzzle flash
- `07` inspect
- `08` reload
- `09` No Gloves
- `10` Item Only zoomed; `10b` the glide at 30 fps
- `11` Item Only default
- `12` second item (BETTA)
- `13` buy-button hover + sparkle
- `14` ⏸ badge
