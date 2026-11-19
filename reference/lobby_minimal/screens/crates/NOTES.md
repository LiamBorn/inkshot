# Crate opening — InkShot Minimal (temp) · lm-crates

Plan only (2026-10-29). Owner: lm-crates (`screens/crates/`). Decision ids `C`.
- Preview: `record.html` + `crates.js` on the kit.
- Videos: `videos/`. Stills: `stills/`.
- The hand-off with lm-inventory ("Lobby Minimal: Inventory plan + videos") was agreed by message (§4).

## 1. Today

What runs in WIP. Code comes from the live dump of 2026-10-28 (`reference/final_gameplay_hud/build/cleanup/dump/live/src`).
Records: `reference/skin_crates/` (PLAN "Your answers", build/CHANGES, vfx_v2/CHANGES), `reference/inventory/build/`
(C2 + coordinator CHANGES) and `reference/inventory_v2/build/CHANGES.md`.

| Part | Where | What it does |
|---|---|---|
| Open button | Inventory v2 card (`InventoryController.InventoryScreenV2`, 10-14) | Use ×1 / ×5 / ×max (`InventoryModel.useCounts`) → `RequestOpenCrate { CrateId, Count }` |
| Server | `CrateService` + `CrateCore` / `CrateRoll` / `CratePlacement` | Validates (lobby only, 1–10, owns them, **not busy**), rolls (no pity), saves in one `DataService:Update` (count −N, duplicate coins, `CrateLog`). Broadcasts **Notify `CrateShow`** to everyone with `StartAt = now + CrateConfig.MenuLead` (1.6 s), then answers the opener with **Notify `CrateResult`** `{ Ok, Reason, SessionId, StartAt, End }`. Legendary+ also fires **`CrateFeed`** "X unboxed Ink AK \| Koi Pond" |
| Payload | `CrateCore._broadcast` | `Data = { SessionId, UserId, DisplayName, CrateId, StartAt, Place, Origin, Yaw, Best, Refund, Items = { SkinId, Rarity, Refund, Slot, Pos, Seed } }`. The opener already receives everything a 2-D results screen needs, before `CrateResult` arrives |
| Busy lock | `CrateCore._busyUntil` | One opening per player until `StartAt + CrateMath.duration` ("Your crates are still opening") |
| 3D show | `Client.Crates.CrateShow` (+ `Styles.Koi`, `CrateInk` = ink VFX v2, `CrateReveal` cards) | On the shared lobby plate in front of the opener's walker, seen by every lobby player (LOD `CrateLod`: full ≤ 110 studs, lite ≤ 220). Fall → 3 thumps with the seam glow climbing → open → skinned gun + world card → collect → melt |
| Opener 2-D | `CrateController.CrateOverlay` (code-built, DisplayOrder 45) | Slam "EPIC!" / "LEGENDARY!" (FredokaOne, stroke, overshoot), screen-edge ink burst (Legendary+), results strip "UNBOXED ×N" for 2+ (160 × 190 cards, "+refund"), lobby feed pill |
| Hand-off | `InventoryController` (`WalkDuringShow = true`, `HideLobbyHud = true`, 10-13) | CrateResult Ok → binder `Throw` → splat wipe (`UiScreens.OpenWipe`, cover 1.2 s) → Inventory hidden, flow Back to the lobby, HUD hidden, the opener walks → at `showEnd − 1.2 s` the Inventory **comes back by itself** (`showEnd = End + Flow.StripTail 2 s`, or `+ SingleTail 0.5 s` for one) with the count punched |

Timings, measured from the press (`CrateConfig.Timing` + `CrateMath.times` + MenuLead):

| Opening | First crate lands | Crates open (results known) | Back in the Inventory |
|---|---|---|---|
| Street Paint ×1 (Epic) | 2.3 s | **4.7 s** | ≈ **9.5 s** |
| Default ×5 (Legendary) | 2.6 s | **5.1 s** | ≈ **12.6 s** |
| Koi ×5 (Legendary) | 2.8 s | **5.6 s** | ≈ **14 s** |

Live checks on record: Inventory v2 Use ×6 came back by itself at 11.5 s; the walk was checked live on 10-13.

UX problems:
1. **Long, fixed wait.** 4.7–5.6 s from the press to the first result and ~10–14 s before the player is back in a menu. None of it can be skipped.
2. **Results are hard to read.** They sit on 3D world cards (5.2 studs wide at ×5, every second card 1.5 studs higher) and on a 160 px strip that leaves 2 s after the show. Names, duplicates and refunds go by fast.
3. **Loud for the opener.** Slam text, edge ink burst, goo fountain, geysers, fireworks. The user is trimming effects, and this lobby style is quiet.
4. **No end and no next step.** The Inventory reappears on a timer, so there is no "Done". Opening again means waiting out the busy lock.
5. **Two input models.** During the show the player walks the plain lobby. Then a menu takes over at a moment they didn't pick; a gamepad player is mid-walk when focus jumps.
6. **Not phone-checked:** the strip at phone size is still owed (skin_crates CHANGES "Still owed").

## 2. What changes

Goals:
- The opener sees their results in a **plain 2-D frame**: a 1 s build-up (skippable), one clean card per item, a summary line, and clear actions (**Done**, **Open ×N** again, **Skip**).
- **The room still sees the crates.** The 3D plate show for the other lobby players is unchanged (owner pick 10-12 D1).
- **Faster.** The first result shows **≈ 1.6 s** after the press (was 4.7–5.6 s). ×5 is fully on screen at **≈ 3.4 s**, ×1 at ≈ 1.9 s. Nothing waits on a fixed timer, and one press skips everything.
- **The user's rules hold:**
  - all crates in one opening open together (one build-up, then every card);
  - no Mythic yet (the tier keeps its colour for later);
  - no pity; lobby only;
  - duplicates refund half the crate's value: Street Paint +750, Neon Arcade +1,500, Cosmic Vault +3,000, **Koi +2,500** (its Value is 5,000).
- **One input model.** It's a menu like every other lobby frame (kit shell, Back, focus ring, key hints), reached only from the Inventory's Open button.

Kept:
- The server roll / save / broadcast and the `CrateShow` payload. The frame reads the opener's own `CrateShow` Items: no new remote, no new data.
- The 3D show, ink VFX v2, LOD and late-join replay for watchers.
- `CrateFeed` for Legendary+ (restyled to the kit toast, C13).
- Every 10-13 / 10-14 path stays in code as the rollback (`CrateHandoff = "Wipe"`, `OpenerUi = "Overlay"`).

Dropped for the opener, under the new switches:
- Slam text, the edge ink burst and the results strip (CrateOverlay's opener half): loud, short-lived and off-style.
- The opener's own view of the 3D show **while the frame is up** (C2). Their client joins the show mid-way when the frame closes, through the existing late-start path.
- The splat wipe away and back (contract D2), and the **automatic return to the Inventory** (reverses 10-14 D3, C3).
- Walking while the results are on screen (reverses part of the 10-13 "walk during the show" pick, C4).

## 3. Layout (1920 × 1080, as rendered)

Shell (kit `UI.shell`):
- `‹ Back` top-left, then the Title: "Koi Crate ×5", or "Street Paint Crate" for one.
- Coin + gem chips top-right. Coins count up from the refund at the summary.
- Divider at y 112. Key hints bottom-right (y 1000–1048).
- The blurred lobby + scrim sit behind (`UI.lobby().set(1)`, already up from the Inventory). The lobby HUD stays hidden.

**A. Build-up** (every count)

| Part | Box (x, y, w, h) | Notes |
|---|---|---|
| Crate picture | (720, 296, 480, 305) | the crate's art (Koi = `art/crate_KoiCrate.webp`), no panel |
| Line | (64, 632, 1792, 24) | "Opening 5 Koi Crates" (Body 18, `--t2`, centred) |
| Skip | centred in the row at y 776 | ghost button + arrow, where the actions appear later |

**B. Results ×2–5.** Cards are 296 × 400 with a 24 gap, centred. ×5: x = 172 / 492 / 812 / 1132 / 1452, y 272.

| Card part | Box in the card | Notes |
|---|---|---|
| Rarity edge | (0, 0, 296, 3) | rarity colour (kit tokens); the only coloured surface |
| Rarity label | (24, 24, 248, 16) | 8 px dot + "LEGENDARY" (Label 13, rarity colour) |
| Picture | (24, 56, 248, 180) | the skinned gun, fitted |
| Skin name | (24, 256, 248, 28) | H3 22 `--t1` ("Koi Pond") |
| Gun | (24, 290, 248, 20) | Small 15 `--t2` ("Ink AK") |
| Status | (24, 350, 248, 26) | `NEW` chip, or "Duplicate" + coin + "+2,500" (`--coin`, tabular) |
| Face-down | whole card | `--s1` + line, crate line icon in `--t3`; no edge until it turns |

| Summary part | Box | Notes |
|---|---|---|
| Line | (64, 716, 1792, 24) | "**5** opened · **4** new · **1** duplicate +2,500 · Best: ● **Koi Pond**" (Body 18 `--t2`, numbers `--t1`, coins `--coin`) |
| Open again | (722, 780, 220, 48) | secondary "Open ×2" + "2 left" (15 px `--t3`) |
| Done | (958, 776, 240, 56) | primary, default focus |

**C. Results ×1:**
- One card, 420 × 520, at (750, 212). Picture 372 × 260; name H2 28.
- Line at y 776: "**New skin** for the Ink RPG · pick it in Loadout".
- Buttons at y 836, as in B.

**D. Results ×6–10:**
- 2 rows of 5 cards, 296 × 300, with 120 px pictures.
- Rows at y 162 and 482; the second row is centred if it holds fewer than 5.
- Line at y 826; buttons at y 886 (`stills/crates_x10.jpg`).

**Phone** (kit phone mode: 1097 × 507 canvas shown ×1.75; shell box 57, 84, 983 × 411; no key hints):

| Part | Box (canvas px) | Notes |
|---|---|---|
| ×5 cards | 183 × 236, gap 17, y 119 | picture 92, name 18 Bold, "Dupe +2,500" |
| Line | y 369 | full line (fits at 18 px) |
| Buttons | row y 403–459 | Open ×2 (48) · Done 180 × 56 (≈ 43 pt tall) |
| ×1 card | 300 × 270 | |
| ×10 | 2 rows of 183 × 150, picture 50 | the "Best" part of the line is dropped |

Tap anywhere = next, as on desktop (`stills/crates_phone.jpg`).

## 4. Walkthrough — main video `crates_open5.mp4` (8.8 s)

- **Hand-off:** frame 0 is lm-inventory's `stills/handoff_last.png` (Koi ×7, **Open ×5** at the bottom of its K5 press, coins 133,711), copied as `art/inv_handoff_last.png`.
- **Their videos:** lm-inventory's `inventory_tour.mp4` ends on that frame, and the tour order is inventory_tour → crates_open5.
- **No return clip:** lm-inventory does not render `inventory_return.mp4`; this video draws the return with their `after_koi5.png`.
- **Fixed results** (agreed with lm-inventory, whose Odds list shows Bamboo + Rice Paper as owned before):

| Reveal | Gun | Skin | Rarity | Status |
|---|---|---|---|---|
| 1 | Ink Pistol | River Stone | Common | NEW |
| 2 | Ink Shotgun | Bamboo | Common | Duplicate +2,500 |
| 3 | Ink Sniper | Tide | Uncommon | NEW |
| 4 | Ink Shotgun | Lotus | Rare | NEW |
| 5 | Ink AK | Koi Pond | Legendary | NEW |

1. **0.2 s:** the server answers (`CrateResult` Ok; the `CrateShow` Items are already in). The Inventory closes (K2).
2. **0.3 s:** the crate frame opens (K1): title "Koi Crate ×5", the Koi picture, "Opening 5 Koi Crates", Skip.
3. **0.55 / 0.8 / 1.05 s:** the picture thumps three times (K5, 0.97), with UiClick each time. Nothing else moves.
4. **1.3 s:** the picture leaves (K2) and five face-down cards come in (K1, 30 ms stagger).
5. **1.6 s:** the cards turn left to right, lowest rarity first, 260 ms apart (K10 each): River Stone · Bamboo, with "Duplicate +2,500" · Tide · Lotus.
6. **2.94 s:** after a 300 ms beat, **Koi Pond** turns (K10) and gets one K5 press (UiConfirm), labelled LEGENDARY.
7. **3.36 s:** summary. Skip leaves (K2), the line fades in, the coin chip counts 133,711 → 136,211 (K8), and **Open ×2** · **Done** come in (K1).
8. **4.9 s:** the cursor hovers Open ×2 (K4), then Done; it clicks Done at 6.2 s (K5).
9. **6.3 s:** the frame closes (K2) and the Inventory comes in (lm-inventory's `after_koi5.png`: Koi ×2, coins 136,211).
10. **7.9 s:** the cursor clicks the Inventory's ‹ Back. The plain lobby (`lobby_hud.jpg`) shows for the last ~0.7 s.

`crates_open1.mp4` (6 s):
- Starts on `handoff_sp1.png` (Street Paint ×12, Open ×1 pressed). The build-up plays, then one big card at 1.6 s: **Hazard Tape**, Ink RPG, Rare, NEW.
- Summary at ≈ 1.84 s: "New skin for the Ink RPG · pick it in Loadout", with Open ×1 (11 left) · Done.
- Done → `after_sp1.png` (Street Paint ×11) → Back → lobby.

`crates_skip.mp4` (8.6 s, not in the tour):
- From the ×5 summary, press **Open ×2** (the room's plate show queues, C11). The ×2 frame opens.
- A tap at 0.4 s skips the build-up; **Backspace** at 0.9 s turns every card at once.
- Summary: Rice Paper (Common, duplicate +2,500) and Golden Carp (Epic, NEW), "No Koi Crates left", Open gone.
- Then the gamepad: focus ring on Done, `Ⓑ Back · Ⓐ Select`, and A presses Done.

## 5. States

| State | What shows |
|---|---|
| Waiting for the server | Inventory side (lm-inventory's button state). The frame opens only on `CrateResult` Ok (C16), usually ~0.1–0.3 s |
| Refused: `Busy`, `NotEnough`, `NotInLobby`, `Error`, 10 s `Timeout` | Stays in the Inventory: K9 on the button + a `--danger` line with CrateCore's text, e.g. "Your crates are still opening" |
| Ok, but the opener's `CrateShow` hasn't arrived (it's sent first, so only on packet loss) | The build-up holds on the crate picture past 1 s (no fake cards). After 10 s: "Your items are saved — see your Inventory" + Done |
| New item | `NEW` chip (`--s2`, `--t1` text) |
| Duplicate | "Duplicate" + coin + "+refund". The summary adds the refunds, and the coin chip counts up at the summary |
| All duplicates | "5 opened · 5 duplicates +12,500 · Best: …" |
| Legendary | Its own 300 ms beat + one K5 press + "Best: …" in the summary. No glow, slam or burst |
| Mythic (later crates) | Same as Legendary, with the Mythic colour (`--r-mythic`) |
| Fewer left than this count | "Open ×2" (what's left) + "2 left" |
| None left | Open hidden; the line ends "· No Koi Crates left" (`videos/crates_skip.jpg`) |
| Open again while the plate show still runs | ★ C11: accepted at once (the plate queues it). Alternative: disabled "Ready in 6 s" with a K8 countdown |
| Match trip / deploy while the frame is up | It closes with the other menus. Items are already saved, and the Inventory and Loadout show them as NEW |
| The opener closes the frame mid-show (Done / Back) | They're back in the Inventory, and the room's 3D show keeps going. When they Back out to the lobby, their own client joins that show mid-way |
| Watchers (other lobby players) | The unchanged 3D show on the plate; a Legendary+ feed toast (C13). They never see this frame |
| Reduced motion | Played as designed (the game ignores Reduce Motion: HonorReducedMotion off, 10-12 record) |

## 6. Input

| Input | Build-up + reveals | Summary |
|---|---|---|
| Mouse / touch | Click / tap anywhere = **next**: build-up → cards now; reveals → every card at once. **Skip** = everything + summary. `‹ Back` = same as Skip | Done; Open ×N; `‹ Back` = Done |
| Keyboard | Space / Enter = next; Backspace = Skip | Enter = focused button (Done); ← / → move; Backspace = Done |
| Gamepad | A = next; B = Skip. No selection during the show (A is bound as "next") | Default selection **Done** (K6 ring); D-pad ← / → between Open ×N and Done; A = press; B = Done. No LB / RB (no tabs) |

- **Guard:** for 400 ms after the summary appears, presses on its buttons are ignored, so a skip tap can't land on Done or Open ×N.
- **Back never cancels.** The crates are spent and saved at the press. The first Back shows everything; the second closes.
- **Key hints** (kit footer). During the show: `Backspace Skip · Space Next` (pad `Ⓑ Skip · Ⓐ Next`). On the summary: `Backspace Back · Enter Done` (pad `Ⓑ Back · ◀▶ Move · Ⓐ Select`).
- **Phone:** no hints. Skip is a 48 px ghost button (≈ 37 pt; the touch target is padded to 44 pt in the build).

## 7. Motion (kit vocabulary only; numbers are what `crates.js` plays)

| Id | Trigger | What moves | ms | Easing (kit id) |
|---|---|---|---|---|
| C-M1 open | `CrateResult` Ok | Inventory content out; crate frame shell + build-up + Skip in (stagger 30 ms) | 140 / 220 | in-cubic (K2) / out-cubic (K1) |
| C-M2 thump | +250, +500, +750 ms | crate picture scale 1 → 0.97 → 1 | 80 + 120 | out-quad (K5) |
| C-M3 cards in | +1000 ms, or a tap | build-up out; face-down cards rise 16 px + fade, 30 ms apart | 140 / 220 | K2 / K1 |
| C-M4 reveal | +1300 ms, then every 260 ms (160 for ×6–10) | face-down fades; face-up scale 0.98 → 1 + fade | 120 / 160 | in-cubic / out-cubic (K10) |
| C-M5 legendary | the Legendary's turn | 300 ms still beat before it; after its K10, scale 1 → 0.97 → 1 | 300, 160, 80 + 120 | K10 + K5 |
| C-M6 summary | 240 ms after the last reveal (420 after a Legendary) | Skip out; line in (8 px) +60 ms; buttons in +120 ms; coin chip counts | 140 / 220 / 400 | K2 / K1 / K8 |
| C-M7 focus | gamepad, summary +160 ms | accent ring on Done | 120 | out-quad (K6) |
| C-M8 next | tap / Space / A | build-up → C-M3 now; reveals → every card's K10 at once, summary +240 ms | as above | |
| C-M9 skip | Skip / Back / B | C-M3, all cards turn +120 ms, summary +360 ms | as above | |
| C-M10 close | Done, or Back on the summary | frame content out (y +8); Inventory in | 140 / 220 | K2 / K1 |
| — | hover / press on buttons | K4 / K5 | 120 / 80 + 120 | out-quad |

**Sounds** (the existing ones):
- UiOpen on C-M1.
- UiClick on each thump.
- UiHover on each reveal, kept quiet.
- UiConfirm on the Legendary.
- UiClick on Done / Open; UiBack on Back.

No loops. The only waits are the 1 s build-up and the 260 ms steps, and both are skippable.

## 8. Build outline (for after approval; nothing built)

**Screen.** A new template `StarterGui.UI.CrateOpenScreen`, built by `template_crates.lua` on the lead's shared kit (token
module + shell parts). Its gui attribute is `Version = "MinimalV1"`. The tree:

```
Screen > Shell { BackBtn, Title, Coins, Gems, Divider, Hints },
         Build { CrateImage, Line }, Cards (container), Summary { Line, Row { OpenBtn, DoneBtn } }, SkipBtn,
         Templates { Card { Down, Up { Edge, Rarity, Picture (ViewportFrame), Name, Gun, Status { New, Dupe } } } }
```
- Every anchor is 0.5, 0.5, and the kit scaler gives phone ×1.75.
- It registers like the other menus:
  - `Keys.UiScreens.CrateOpenScreen`;
  - `ScreenPolicy`: Menu, OpenWipe = false (D2);
  - a LobbyFlow screen id `"Crates"` whose Back goes to `"Inventory"`.
- The screen-count pins move +1 (`Tests.UIKit.UiScreens.spec`, `Contracts.spec`, `Lobby/LobbyFlow.spec`).
- Code-built alternative: C15.

**Binder + model**, children of `Client.Controllers.CrateController`:

| Module | Role |
|---|---|
| `CrateOpenScreen` (dispatcher) | `designOf(gui)`, as InventoryScreen does, so a later style swaps in behind the same API |
| `CrateOpenScreenV1` (binder) | `bind(gui, actions)`, `Begin(show, ctx)`, `Next()`, `All()`, `Step(dt)`, `Reset()`, `GetDefault()`, `Inspect()`, `Destroy()` |
| `CrateOpenModel` (pure) | Sorts items (tier ascending, C6), builds the summary text, the "again" count (min(count, left)) and the C-M timings |

The picture is a ViewportFrame of the skinned gun: `LobbyController.WeaponModels.clone(itemId, skinId)` + `SkinLook.apply`, as Inventory v2's odds rows do.

**Controller switches:**
- `CrateController.OpenerUi = "Frame" | "Overlay"`. "Overlay" is the 10-12 slam / edge burst / strip (rollback).
- Under "Frame", `HandleShow` keeps the opener's entry but doesn't step its 3D handle while `CrateOpenScreen` is shown. When the frame hides, it starts the show at `now − StartAt` (the late-start path rejoin already uses). It also doesn't call `CrateOverlay:Begin`; the feed still goes through `CrateOverlay:Feed` (C13).
- New: `CrateController:OpenFrame(crateId, sessionId) -> boolean`. It takes the matching own `CrateShow` (cached by SessionId; if it's missing, it waits ≤ 10 s for it), then `UiScreens:Show("CrateOpenScreen")` and `binder:Begin`.
- **InventoryController** gets `CrateHandoff = "Frame" | "Wipe"` (the name is agreed with lm-inventory):
  - Frame: `CrateResult` Ok → `LobbyController:OpenScreen("Crates")` (the Inventory hides through the flow, K2) → `CrateController:OpenFrame`.
  - Done / Back on the summary → `LobbyController:Back()` → Inventory (K1), with the count from `PlayerDataSync`; lm-inventory plays the K8 7 → 2 there.
  - **Open ×N** → `InventoryController:RequestOpen(crateId, n)` (the same remote and the same CrateResult handling) → `binder:Begin` again.
  - Wipe = today's code, untouched (WalkDuringShow, HideLobbyHud, automatic return).

**Server**, only for ★ C11. The other picks need no server work.
- In `CrateCore._broadcast`: `startAt = math.max(now + lead, self._busyUntil[userId] or 0)`, so the next plate show starts when the opener's last one ends.
- In `IsBusy`: refuse when saving (`_opening`) or when `_busyUntil − now > CrateConfig.QueueMax` (new, 12 s). That allows one queued show.
- Late-join replay already keeps every session until its EndAt. `CrateFeed` for the queued batch fires at its own Open (the client already delays it to `OpenAt + 0.35`).
- Specs: `Tests.Crates.CrateService.spec` (queued StartAt, the refusal past QueueMax) and `Tests.Inventory.RequestOpenCrate.spec`. Rollback: `QueueMax = 0` = today's lock.

**Data and remotes:** none new. The frame reads:
- Notify `CrateShow` (Items, Refund, Best) and `CrateResult`;
- `PlayerDataSync` (Coins, `Crates[id]` for "left");
- `CrateConfig` (DisplayName, Value);
- `ItemCatalog` (gun names).

**Specs to add or change:**
- New: `Tests.Crates.CrateOpenModel.spec` (sort, summary text for ×1 / ×5 / all-dupes / none-left, again count, timings, the 400 ms guard).
- New: `Tests.Crates.CrateOpenScreen.spec` (bind on a template clone; Begin ×1 / ×5 / ×10 layouts; Next / All; Reset; anchors 0.5; nothing under 14 pt on phone).
- `Crates/CrateController.spec`: + Frame (own show deferred, joined late on close; no overlay Begin) and + Overlay unchanged.
- `Inventory/InventoryController.spec`: + `CrateHandoff = "Frame"` (OpenScreen("Crates"), Done → Inventory, Open ×N re-request); the Wipe specs stay.
- The UIKit / Lobby count pins.

**Rollback:** `InventoryController.CrateHandoff = "Wipe"` + `CrateController.OpenerUi = "Overlay"` (+ `CrateConfig.QueueMax = 0`) = exactly today's flow. The template can stay, unused (`Enabled = false`).

## 9. Decisions

| # | Question | ★ Recommended | Alternative(s) |
|---|---|---|---|
| **C1** | What does the 3D plate show become? | **Keep it unchanged for the room; give the opener the 2-D frame.** Everyone else still sees the crates drop and open in front of the opener (10-12 D1 kept) | (a) **2-D only**: no plate show, watchers get only the feed line. Reverses the 10-12 D1 pick "everyone in the lobby sees it"; switch `CrateConfig.PlateShow = false`. (b) **3D only + a minimal results card**: the opener still waits 4.7–5.6 s, which misses the ≤ 1.5 s build-up goal |
| **C2** | Does the opener see their own 3D show while the frame is up? | **No.** It's under a 78 % scrim + blur anyway. Their client joins it mid-way when the frame closes (the existing late-start path) | Draw it behind the scrim (more budget, beams and goo show through the cards) |
| **C3** | Return after an opening. **Reverses the 10-14 D3 pick** ("the Inventory comes back by itself after the show", built 10-13) | **A Done button returns to the Inventory**, when the player chooses. Switch `InventoryController.CrateHandoff = "Frame"`; `"Wipe"` keeps the automatic return | Keep the wipe + automatic return, and put the frame's summary inside the returned Inventory |
| **C4** | Walking while the results show. **Reverses part of the 10-13 picks** "walk around while the crates open" (WalkDuringShow) and "hide the lobby buttons during the show" (HideLobbyHud), but only while the frame is up | **No walking while the frame is up.** It's a menu like the rest, and it's short (≈ 3.4 s for ×5, one press to skip). The 10-13 complaint was being frozen for a ~10 s show. After Done → Back the player walks while the room's show finishes. Under `"Wipe"` both 10-13 switches work as today | (a) A ghost "Watch on the plate" button on the summary: closes to the lobby (walk, HUD hidden), no return. (b) No scrim: a bottom sheet over the walkable lobby (input clashes: Space / stick = jump / walk vs next / focus) |
| **C5** | Build-up | **1.0 s: three quiet K5 thumps on the crate picture**, then the cards. Tap, Space or A skips it | (a) None: the cards at once. (b) 1.5 s with a progress line (a new motion; not in the kit) |
| **C6** | Reveal order | **Lowest rarity first, best last, left to right.** The row ends on the best item, so the summary needs no reorder | Drop order, i.e. random: honest but flat |
| **C7** | How much weight a Legendary gets | **A 300 ms beat before it, its K10, one K5 press, UiConfirm, its label, "Best: …" in the summary.** No glow, slam, burst or toast. Epic gets nothing extra | Also a K7 toast "Legendary: Ink AK \| Koi Pond" for the opener |
| **C8** | Reveal pace | **Auto, 260 ms per card (160 for ×6–10)**: ×10 is fully on screen at ≈ 3.2 s. A tap shows the rest | Tap each card to turn it (slower, more "unboxing") |
| **C9** | What Back does mid-show | **Shows everything (summary); a second Back = Done.** It never cancels: the crates are spent at the press | Back closes straight to the Inventory, with a K7 toast "5 opened · +2,500" |
| **C10** | Open again from the summary | **"Open ×N"**, secondary: the same count, or what's left, with "N left". Default focus stays on **Done** | Hide it (one opening per visit, back to the Inventory for more) |
| **C11** | Open again while the room's plate show still runs (today's busy lock lasts ~10 s) | **The server queues the plate show:** the next `StartAt` is the previous show's end, and it refuses only past `CrateConfig.QueueMax` 12 s (one queued show). Small `CrateCore` change + specs; `QueueMax = 0` = today | (a) No server change: "Open ×N" disabled with "Ready in 6 s" (K8 countdown) until the lock ends. (b) The newer opening cuts the running show (watchers miss the first batch) |
| **C12** | How duplicates show | **"Duplicate" + coin + "+2,500" on the card**, summed in the summary; the coin chip counts up (K8) at the summary | Only the summary mentions duplicates (cards show nothing) |
| **C13** | The Legendary+ feed line for watchers (`CrateFeed`) | **Restyle the lobby feed pill as the kit toast** (top-centre, `--s2`, rarity dot, 15 px text, 4 s) in `CrateOverlay:Feed` | Leave the FredokaOne pill as it is (it's a lobby element, out of the frame) |
| **C14** | Rarity colours | **The kit's tokens** (Legendary amber `#FFB938`). **Settled by the lead's global D10 ★ (2026-10-29):** lobby frames use the game's `ItemRarity` colours (the weapon cards' table, Legendary gold 255, 176, 0), which the amber matches | `Shared.Config.Rarity`'s coral Legendary (232, 96, 104; the 3D world card and beam) is a known mismatch, to fix later outside this plan |
| **C15** | How the frame is built | **A `StarterGui.UI.CrateOpenScreen` template + binder**, editable in Studio like every other lobby frame (screen count +1) | Code-built inside CrateController, like CrateOverlay (no screen-count change, not editable in Studio) |
| **C16** | When the frame opens | **On `CrateResult` Ok** (~0.1–0.3 s). A refusal stays in the Inventory as K9 + one line | Open at the press (optimistic) and back out on a refusal |

`MenuLead` 1.6 s (server) can stay. Under ★ C2 it only delays what watchers see. Dropping it to 0.35 s is optional and not needed.

## 10. Videos

| File | Length | Shows |
|---|---|---|
| `videos/crates_open5.mp4` (+ `.jpg`) | 8.8 s | **Main video.** lm-inventory's hand-off frame (Koi ×7, Open ×5 pressed) → build-up → 5 cards (duplicate +2,500, Legendary beat) → summary, coins 133,711 → 136,211 → hover Open ×2 → Done → Inventory (Koi ×2) → Back → lobby (last 0.7 s). Mouse |
| `videos/crates_open1.mp4` (+ `.jpg`) | 6.0 s | ×1 Street Paint from lm-inventory's frame → one big card (Hazard Tape, Rare, NEW) → summary → Done → Inventory (×11) → Back → lobby |
| `videos/crates_skip.mp4` (+ `.jpg`) | 8.6 s | From the ×5 summary: Open ×2 → tap skips the build-up → Backspace shows all → "No Koi Crates left" → gamepad focus on Done, A |

Stills (`stills/`):
- `crates_build.jpg`: the build-up.
- `crates_x5.jpg`: the ×5 summary.
- `crates_x1.jpg`: the ×1 summary.
- `crates_x10.jpg`: ×10, two rows.
- `crates_pad.jpg`: gamepad focus on Done, pad hints.
- `crates_phone.jpg`: phone ×5 summary, 1920 × 887.
- `crates_phone1.jpg`: phone ×1.

Joins:
- `art/inv_*.png` are lm-inventory's four renders (`screens/inventory/stills/`, copied 2026-10-29). Their boxes:
  - Open ×5 centre (1532, 916);
  - Open ×1 centre (1328, 916);
  - ‹ Back centre (112, 56).
- Frame 0 of each main video shows the cursor already on the pressed button, so `inventory_tour.mp4` → `crates_open5.mp4` cuts without a jump.
- Known nit: the closing lobby is the kit's static `lobby_hud.jpg`. Its coin counter reads 133,711, not the 136,211 the player has after the refund.

Render:

```bash
kit/render.sh screens/crates 9307 crates_open5:3.6 crates_open1:2.2 crates_skip:5.0
```

Stills come from `node kit/record.mjs screens/crates/record.html 9307 still|phone <demo> 1.0 <file>`.
