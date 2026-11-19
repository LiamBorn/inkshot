# Hit markers + kill streak: CHANGES (2026-10-28)

The user (2026-10-27, with `Screen Recording 2026-10-27 at 9.23.09 PM.mov`, copied to `video_ref/reference.mov`):
"Within the Gameplay change up some things and add some stuff 1. Change the hit markers to look like this video, make
sure its it matches the same font as whats in the game (Make a similar to the Video reference) 2. Make the Kill Feed
when an enemy gets eliminated have a similar effect like the video reference, but make sure to keep it like a ink
splat/gooey splat"

Status: **BUILT + LIVE in WIP** behind two switches. Specs pass. The whole look was **checked live on 2026-10-28
(12:27-12:35Z)**:
- the count-up across hits;
- 3 / 4 / 5 ink shards;
- the splat's punch and its 60 % linger;
- the XP Feed kill-line goo streak and its drying.

Details are under Verification.

**Second pass, 2026-10-28 evening** (the user, with the same video):
- the number now sits beside the enemy's shoulder, left or right;
- it keeps a running total across slower hits (20, 40, 60).

**Checked live on 2026-10-29 (02:09-02:17Z).** The live check turned up three things, each fixed and pushed:
- the top-bar inset;
- the digits' alignment;
- where the splat number stays.

Specs pass. See "Second pass" and "Live check of the second pass" below, and `captures/ink_live2_sheet.jpg`.

## What the reference does, and what was built

Frame sheets: `sheets/hits_5_0-6_4.jpg`, `sheets/hits_closeup.jpg`, `sheets/kill_5_85-6_7.jpg`, `sheets/overview.jpg`.

### 1. Hit markers: the "Ink" look of the damage numbers (`MatchHud.Screens.CombatTextScreen`)

| Reference | Built |
|---|---|
| Red italic numbers | Every hit is drawn in `DamageNumbers.InkHit`. It is cloned from RedHit, so it keeps the game's **FredokaOne**. It is ×1.55 bigger and tilted -7° to match the reference's slant, with a red gradient (FF6A6A → FF2E2E → D10F1F), a dark maroon edge (4A0712, 4.2) and a drop shadow. |
| The number sits left of the target | Its right edge is `InkOffset` = (-34, 6) px left of the enemy's head (1080p px, scaled to the screen) |
| It pops and counts up | Pop-in ×0.55 → 1.35 → 1. Every hit punches it (×1.3; the splat ×1.5) while it counts up to the new total in `InkCount` 0.08 s (spec: 30 → 54 → 143) |
| Red slashes burst from the hit point | Ink shards: `DamageNumbers.Spike`, a long ink teardrop, tinted red. 3 on a body hit, 4 on a headshot, 5 long ones on the splat (`Shards`: lengths 30-36 / 40-48 / 60-74 px). They fly out 55 % of their length in 0.12 s and fade in their last 0.1 s, over 0.2 / 0.24 / 0.3 s. Pool of 24. |
| The final number stays a moment | The splatting hit holds 0.35 s, shrinks to 60 % in 0.1 s, lingers 0.45 s, then fades in 0.15 s |

One number per enemy, as before. Blocked hits still show nothing. Numbers and shards scale with the screen height
(`root.AbsoluteSize.Y / 1080`), so phone, console and PC get the same proportions.

**Changed on purpose:** a headshot no longer turns the number gold. Every number is red, as in the reference. A
headshot is still told apart by the 4 shards instead of 3, and by NewCrossHair's gold flash, which is unchanged.

### 2. Kill streak: the XP Feed's kill line (`MatchHud.Screens.GameplayHUDNew.Final.XPFeed`, XP10)

| Reference | Built (as goo, per the request) |
|---|---|
| A white light streak sweeps behind "Enemy Killed!" and fades in about 0.4 s | A goo smear (`Templates.Line.Streak`, the KillStreak art: drips and satellite droplets) appears behind the **Splat** line. It is tinted the line's ink colour, with a white core (`StreakCore`). It splats in wide (×0.3 → 1.12, outBack, in 0.14 s; tall ×1.5 → 0.86), then settles to ×1 in 0.1 s. 3 goo droplets spray off each end (Goo Fx Spray). From 0.3 s it dries: it gets thinner (to ×0.3 tall), a little wider, and fades. The core goes first (0.18 s), and the smear is gone by 0.62 s. |

Only the Splat (kill) line gets the streak. Headshot, Assist and the other lines don't. The smear's size follows the
line: width × 1.18 + 28 px, height × 1.5.

**What "Kill Feed" was taken to mean:** the XP Feed's kill line. That is the line the reference's "Enemy Killed!"
matches, and on 10-27 the user called the coin line it replaced the "killfeed". The bottom-left player feed
(splatter → splatted rows) is **unchanged**. **Confirmed by the user 2026-10-28:** "Keep the goo streak on the XP
Feed's kill line only."

## Switches (rollback = one attribute, no code change)

| Attribute | Value | Effect |
|---|---|---|
| `StarterGui.UI.CombatTextScreen.Screen.DamageNumbers` · `Look` | `"Ink"` (live) / `"Classic"` | Classic = the 2026-10-07 white / gold / red numbers, no shards. A template without InkHit acts the same. |
| `StarterGui.UI.GameplayHUDScreen.Screen.XPFeed` · `KillStreak` | `true` (live) / `false` | false = no streak. GooFx off also turns it off. |
| `StarterGui.UI.CombatTextScreen.Screen.DamageNumbers` · `Side` (second pass) | `"Left"` (live) / `"Right"` | Which shoulder the Ink number sits beside. Either one switches sides near the screen's edge. |

## Code (checksum `(h*31+byte) % 2^32`; before = `pull/`, after = `after/`; edit scripts in `tools/`)

| Script | Before | After | Made by |
|---|---|---|---|
| `UIController.MatchHud.Screens.CombatTextScreen` | 60606 / 3775668863 | 72607 / 2431006195 | `tools/edit_combattext.py` |
| `…GameplayHUDNew.Final.XPFeed` | 46080 / 2744563112 | 50917 / 3732961252 | `tools/edit_xpfeed.py` |
| `ServerStorage.Tests.Hud.HudScreens.spec` | 58436 / 1925153419 | 62675 / 796676394 | `tools/edit_specs.py` |
| `ServerStorage.Tests.Hud.FinalXPFeed.spec` | 49946 / 3696720952 | 53921 / 647938414 | `tools/edit_specs.py` |

**Later change by someone else:** the old-HUD cleanup's stage 3 (03:17Z) changed `Tests.Hud.FinalXPFeed.spec` to
54325 / 3729876794. It edited only the old orange coin-line cases. The 3 XP10 cases are byte-identical; checked by diff
against `after/` (`pull_stage3/`, 03:18Z).

Pulled and left unchanged: `Final` 36534 / 998270947, `Final.Goo` 21686 / 255739928. `MatchHud` was 152025 / 2108705947
at the pull; it is now 149188 / 2831466986 from the cleanup session's stage 1, not from this change. All four "after"
sums were re-read live at 02:12Z and match.

**CombatTextScreen:**
- New style "Ink" (`STYLE_TEMPLATES.Ink = "InkHit"`).
- New Number fields `Shown`, `CountFrom`, `CountAt`, a `Shard` type, and fields `_spike`, `_shards`, `_shardLast`.
- New functions: `lookOf`, `takeShard`, `spawnShards`, `screenPoint`, `stepInkNumber`, `stepShards`.
- `OnHit`'s Ink branch sets the style, starts the count and spawns the shards (Kill / Head / Body).
- `stepNumber` hands Ink numbers to `stepInkNumber`. `Step` draws the shards. `Reset` hides them.
- `Inspect()` adds `Look`, `NumberScales`, `Shards`, `ShardLast` and `Spike`. Numbers now show `Format.thousands(Total)`.

**XPFeed:**
- `XPFeed.streakPose(a)` returns width, height, alpha and core alpha by line age.
- New constants `Streak*`.
- `takeLooks` reads `Streak` / `StreakCore` (defaults 0.06 / 0.3). `_streakOn` = the template has Streak and
  KillStreak isn't false.
- `newLine` keeps the streak on Splat lines and inks it; other lines destroy it.
- `drawLine` sizes and fades it and sprays the droplets once, at `At + 0.02`.
- `Inspect()` adds `KillStreak`, plus `Streak`, `StreakCore`, `StreakWide` and `StreakHigh` per line.

## Template (`tools/template.lua`, 5127 / 3045268287, run once in Edit)

- `UI.CombatTextScreen.Screen.DamageNumbers`:
  - `InkHit`, cloned from RedHit, as above;
  - `Spike`, an ImageLabel with the hit_spike art, ImageColor3 (255, 42, 42), ZIndex 0, hidden;
  - attributes `Look = "Ink"` and `LookNote`.
- `UI.GameplayHUDScreen.Screen.XPFeed.Templates.Line`:
  - `Streak`: Size (1.3, 1.5), ImageTransparency 0.06, ZIndex 0;
  - `StreakCore`: Size (1.17, 0.63) at (0.5, 0.46), transparency 0.3;
  - feed attributes `KillStreak = true` and `KillStreakNote`.

The live GameplayHUDScreen goes from 1,074 to **1,076** descendants (Streak + StreakCore). The cleanup session was told.

## Art (`art/make_art.py`, PIL, white so Studio tints it; 4× supersampled; `art/preview.png`)

| Picture | Size | Asset |
|---|---|---|
| `art/hit_spike.png`: long teardrop, point left, round end, soft grey rim | 128 × 40 | `rbxassetid://112654885613250` |
| `art/kill_streak.png`: goo smear with drips and satellite droplets | 512 × 112 | `rbxassetid://117173002857702` |

## Specs (Studio drawing; read from the Studio log)

| Filter | Before | After (01:52Z) | New cases |
|---|---|---|---|
| `Hud/HudScreens` | 25 / 0 | **27 / 0** | Ink shard counts 3 / 4 / 5 and the count-up "30:Ink" → "54:Ink" → "143:Ink"; the splat finish (≈1 → 0.6 → gone by 2.12 s) and the Classic switch. The old Classic case now sets `Look = "Classic"` and expects 0 shards. |
| `Hud/FinalXPFeed` | 18 / 0 | **20 / 0** | pure `streakPose` (XP10); the binding case: a pink streak (>0.9 alpha, wider than the line, >7 droplets), none on the Headshot line, dried by +0.7 s, off with the switch. The XP2 case binds with `KillStreak = false`. |
| `Hud/HudRedesignCallouts` (neighbour) | 7 / 0 | 7 / 0 | — |

The full filters with these changes in, Studio drawing (run by the cleanup session for its stage 2, 02:30-02:32Z):
- `Hud/` **610 / 0 / 3** (605 + these 4 cases + its own 1) and `CrossPlatform/` **92 / 0 / 1**.
- `Quests/`, `SuperJump/`, `Settings` and `Menus/` are green.
- `UIKit/` 128 / 3 and `Lobby/` 494 / 3 fail only in tween-timing cases (UiFx Button ×2, UiFxOoze, LobbyDrips,
  LobbySpawnShine ×2), none touching CombatText or the XP Feed.

## Verification (live playtest, TDM, Studio test profile)

- The live client reads `DamageNumbers.Look = "Ink"`, Spike present and `XPFeed.KillStreak = true`.
- Body hit 1 (45): a red "45" draws left of the enemy at scale 1.326 (mid-pop) with 3 ink shards around the hit point.
  Captures: `captures/ink_01_body_hit.jpg`, `captures/ink_01_body_hit_zoom.jpg`.
- About 02:07Z the Mac screen-locked (Studio stops drawing, client calls time out) and the match ended. The server
  runner was removed, PT attributes cleared, Play stopped and the playtest lock released at 02:08:21Z.
- Second try, 02:21-02:28Z, after the Mac was unlocked at 02:19:57Z (lock taken once the cleanup session's spec runs let
  it go):
  - joined TDM; the live client again showed Look "Ink", Spike and KillStreak true;
  - an on-screen enemy was picked from the client's view (bot 16), anchored, and hit for 45 body.
  - The Mac locked again around 02:27Z before the capture; client calls timed out.
  - The runner was removed, PT attributes cleared, Play stopped, and the lock released at 02:28:49Z.
  - Lesson: the remaining run needs about 5 unbroken minutes unlocked.

**Third try: PASSED, 2026-10-28 12:26-12:36Z.**
- The Mac unlocked at 12:26:12Z.
- Two Quick TDM rounds on Tidewater Plaza: 1 human + 7 bots, Studio test profile.
- Each server hit landed while the HUD was frozen. Then the HUD was unfrozen and frozen again on the state below, and
  the screen captured.

| Step | Server hit | Client `Inspect()` when frozen | On screen | Capture |
|---|---|---|---|---|
| Round 1, bot 14 anchored: body 45 | 45 Body | "45:Ink", scale 1.328, 3 shards, Body | Red FredokaOne "44" counting up to 45, left of the head, 3 red ink shards | `ink_live_01_body_hit.jpg` |
| Body 45 again | 45 Body | "90:Ink", scale 1.101, 6 shards (3 + 3) | The same number counting up: "89" | `ink_live_02_count_up.jpg` |
| Headshot that leaves it alive | 30 Head | "30:Ink", scale 1.175, 4 shards, Head | "28" counting up, 4 shards | `ink_live_03_head_hit.jpg` |
| Round 2 (fresh Play), bot 24 anchored as it left its base: body 45 | 45 Body | "45:Ink", scale 1.344, 3 shards | (not captured) | — |
| The splat | 165 Head (149.8 applied, Killed) | "210:Ink", scale 1.185, 8 shards (3 + 5), Kill | "205" counting up to 210, 5 long shards, NewCrossHair's kill flash | `ink_live_04_splat.jpg` |
| XP Feed kill line at age 0.12 s (late 0.00) | — | Splat line "[+5 Coins] Kill": Streak 1, StreakCore 1, ×1.164 wide, ×0.872 tall, ink ff3f9e | A pink goo smear with a white core behind the line, droplets off both ends | `ink_live_05_kill_streak.jpg` |
| The linger | — | NumberScales 0.6, Streak 0.689, ×0.36 tall | The small "210" lingers; a thin, fading sliver of streak behind the Kill line | `ink_live_06_linger.jpg` |

- Zoomed sheet of all six: `captures/ink_live_sheet.jpg` (`tools/make_live_sheet.py`).
- The live client read `Look = "Ink"`, Spike, and `KillStreak = true` in both rounds.
- Logs (Client and Server): no CombatText or XP Feed errors.
  - Two asset loads failed, neither from this change: `rbxassetid://203785492` (wrong asset type) and `81504106`
    (not found).
- Clean-up:
  - client unfrozen and PT_Timer removed;
  - runner removed and PT attributes cleared;
  - Play stopped and the lock released at 12:36:25Z; the cleanup session was told.
- Also seen:
  - **The splat number includes overkill.** 45 + 165 = 210, though the bot had about 195 HP. That is by design since
    Wave H: the numbers add up `CombatFeedback.Damage`, which DamageModel calls "the number to show, overkill
    included". `Amount` is the HP removed. The Classic look sums the same way (`number.Total += damage` is unchanged).
  - **Round 1 ended on the 30-splat score limit about 4 minutes in,** just as its splat was being set up.
  - **Round 1's first headshot came back Blocked (0 applied)** just after bot 14 respawned, though `R.why` called it
    hittable.
  - **The first splat try left the bot on 3 HP.** The Combatants `HP` attribute trails the server's regen by a few HP.
  - **Studio stayed in Edit** after a Play stop followed at once by a start; it took a second start.

The recipe that worked. The blocks are in `tools/pt_live_check.lua`, one per MCP call.
1. Take the playtest lock. The screen must stay unlocked for about 5 minutes.
2. Start Play. Check `get_studio_state`, because a stop followed at once by a start can leave Studio in Edit.
3. Install `_G.PT` and join TDM (block 1). Wait for Playing (block 2), then load `PT_PolishRunner` from
   `tools/snippets.lua` on port 8894 (block 3).
4. List the enemies on screen (block 4), then freeze the HUD (block 5).
5. One server hit per MCP call, each followed by a client unfreeze-and-freeze and a capture:
   - the first enemy on screen, anchored as it leaves its base (block 6);
   - retry while a hit comes back Blocked;
   - re-anchor before each hit, because bots splat each other between calls.
6. Do the splat early, before the round reaches 30 splats. Make it `ceil(HP) + 15` as a head hit (block 8), and send
   splat → streak → linger in one message (blocks 8-11).
7. Clean up, stop Play and release the lock (blocks 12-13).

## Second pass: beside the shoulder, and a running total (2026-10-28, from 23:30Z)

The user, with the same video: "The damage indicators in the Gameplay that show, have it play on the right or left on
the players shoulder (See Video). Also make it so what when a player is shooting and damaging an enemy they'll be able
to see the total damage that continues to be added on. 1. For example: Instead of it showing 20, 20, 20 it'll show 20,
40, 60 (See video)"

**What the video does** (`sheets/hits_5_0-6_4.jpg`): one number per target that adds up, 60 → 95 → 130. It is
right-aligned beside the target's screen-left shoulder, at shoulder height.

**Why it showed 20, 20, 20:** a hit added to the enemy's number only if the previous hit came less than `NumberHold`
(1.0 s) before. So each of these started a new number from 0, while the old one was still fading on screen:
- a slower gun (the RPG fires every 1.4 s);
- a tapped pistol or a charged sniper shot;
- a miss in between.

**What changed** (`tools/edit_combattext_v2.py`; the Classic look is unchanged):

| | Before | After |
|---|---|---|
| Running total | Kept while hits come less than 1.0 s apart | Kept for `InkHold` = 2.0 s after the latest hit, and through the 0.3 s fade, so a hit then still adds on. After that, a hit starts over; the splat ends it. |
| Where the number sits | Its right edge a fixed 34 px left of a point 2.6 studs above the chest | Beside the enemy's shoulder (see below) |
| After the splat | The number jumped to the feet point once the puppet went | It stays where the chest was last seen |
| Shards | From CombatFeedback's Position (the victim's feet) | From the chest; a headshot's from the head (`HeadCentre`, 1.1 studs up). Without a live position, from the hit point as before. |

The shoulder spot (`shoulderPlace`):
- The number's right edge sits 4 px (`InkGap`) left of the screen-left shoulder, centred on the shoulder line.
  `Side = "Right"` uses the other shoulder, and near the screen's edge it switches sides.
- The shoulders are `ShoulderLift` (0.6 studs) above the puppet's Chest attachment and `ShoulderOut` (1.2 studs) out
  along the camera's right, so the spot follows the enemy's size on screen.

**Measured on a live puppet** (bot 16, a kid avatar):
- torso top: 0.71 studs above Chest;
- upper arms' outer edges: 1.05–1.32 studs out (posed);
- head centre: 1.10 studs up.

The first push used 1.8 / 1.3 for ShoulderOut / HeadCentre; the second set 1.2 / 1.1 from these numbers.

**Code:**

| Script | Before | After |
|---|---|---|
| `UIController.MatchHud.Screens.CombatTextScreen` | 72607 / 2431006195 | 78979 / 575672946 (the first push, 78865 / 147143705, is kept in `v2/live1/`) |
| `ServerStorage.Tests.Hud.HudScreens.spec` | 62675 / 796676394 | 68564 / 724082356 (`tools/edit_specs_v2.py`) |

**Template:** `DamageNumbers` got the attributes `Side = "Left"` and `SideNote` (`v2/template_v2.lua`, ChangeHistory
"Hit markers: DamageNumbers Side switch"). Push manifests: `v2/push.json`, `v2/push2.json`. Each push checked the live
sums first; every line came back "match, compiles".

**Checks:**
- **Smoke test** on a temporary copy before the push (`v2/smoke.lua`):
  - totals 20 → 40 → 60, then 80 from a hit during the fade, then 20 after the window;
  - the box 4 px outside each shoulder;
  - at the screen's left edge it took the right shoulder;
  - shards from Chest / Head.
- **Specs** with Studio drawing (23:46–23:47Z):
  - `Hud/HudScreens` 29 / 0: 27 plus 2 new cases (the slow-hit running total; the shoulder spot, Side and the shards'
    origin);
  - `Hud/` 601 / 0 / 3 and `CrossPlatform/` 92 / 0 / 1;
  - after the offsets push, `Hud/HudScreens` 29 / 0 again.
- **Live:** PASSED on 2026-10-29, after three more pushes (see the next section).
  - The first Play (23:48Z) joined TDM with the HUD up; it was stopped to set the measured offsets.
  - The two after that hung on the trip's TELEPORTING screen because the Mac had locked (0 RenderStepped frames,
    viewport 1 × 1).

**A slip, fixed.** The pull for this pass asked serve.py for `dir=v2/pull`. serve.py keeps only the folder's last name,
so it wrote today's live copies over `pull/CombatTextScreen.lua` and `pull/HudScreens.spec.lua` (the 10-27 "before"
files). Both were rebuilt byte-for-byte by running `tools/edit_combattext.py` and `tools/edit_specs.py` backwards
(60606 / 3775668863 and 58436 / 1925153419, the sums in the Code table). Today's copies are in `v2/pull/`.

## Live check of the second pass (2026-10-29, 01:45-02:18Z)

**Setup:**
- TDM in Studio; viewport 1464 × 640; GUI inset 0, 58.
- Bots frozen with `BotService:SetFrozen(true)`, the admin dashboard's switch: they stand still and hold fire.
- One enemy anchored 34 studs ahead and 20 studs right of the player, facing the camera, 53.5 studs from it.
- Hits scripted through DamageService, with the HUD frozen between them. `gap()` runs the HUD clock to exactly 1.5 s
  between hits.
- Blocks: `tools/pt_live_check2.lua`.

**What it found, and the fixes.** Three pushes, from `tools/edit_combattext_v3.py` and `tools/edit_specs_v3.py`:

1. **Every Ink number and shard drew 58 px low.**
   - The first run's 20 was drawn at y ≈ 540. Its frame's AbsolutePosition said 470-493, and the shoulder line was
     at 485.
   - `screenPoint` used WorldToViewportPoint, which counts from the window's top. The frames are placed against
     `holder.AbsolutePosition`, which leaves out the top-bar inset (GuiService:GetGuiInset() = 0, 58), even in this
     IgnoreGuiInset ScreenGui.
   - Edit's inset is 0, 0, so no spec could see it. The first pass's numbers and shards had drawn low since 10-28
     too.
   - Fix: `screenPoint` takes `CombatTextScreen.guiInset()` off, and `shoulderPlace`'s screen-edge test uses the same
     space. A new spec swaps in a 58 px top bar.
   - The Classic look's own projection is unchanged, so the rollback draws as before.
2. **Short totals floated off the shoulder.**
   - The frame is `Width` per character wide: 36 px for "20", whose digits are 24 px. InkHit's labels are
     left-aligned.
   - So beside the screen-left shoulder, a two-digit total sat ~12 px away (20 px at 1080p).
   - Fix: `alignNumber` right-aligns the digits on the left side and left-aligns them on the right. Classic gets the
     template's own alignment back (`Number.Align`).
3. **The splat's number followed the respawned bot.**
   - With the HUD frozen for the capture, the bot respawned before the next Step, and the number jumped to it,
     322 studs away.
   - The shards were right: they use the chest located when the splat lands.
   - In real time (HUD running, logged every frame), the splatted puppet stayed put for the number's whole life:
     chest ≤ 2.6 px, server root 0 studs over 1.55 s. So players wouldn't have seen it.
   - The fix is for robustness and faithful captures: the splatting hit pins the chest it located, and Step stops
     locating a splatted enemy. A new spec moves the puppet 40 studs after the splat.

**Results.** Second run 02:09-02:12Z (enemy 12); final run 02:15-02:17Z (enemy 14). Viewport px:

| Moment | HUD gap | Shows | Digits' right edge → the arm's outer edge | Number's middle vs the shoulder line |
|---|---|---|---|---|
| Hit 1, 20 Body | | 20 | 1.3 px | 3.4 px above |
| Hit 2, 20 Body | 1.50 s | **40** | 0.9 px | 3.2 px above |
| Hit 3, 20 Body | 1.50 s | **60** | 0.9 px | 3.4 px above |
| Final run: hit 1 | | 20 | −0.3 px (touching) | 3.3 px above |
| Its splat: a teammate's 175, then my 30 headshot | 1.4 s | **50**, 5 shards | the spot held (+0.5 px) though the bot had respawned 330 studs away | 0 px move |
| The linger, at 60 % | | 50 | +0.3 px from the punch | 0 px move |

Side "Left" throughout, shards from the chest. The ±3.6 px is the number's own jitter (±6 px at 1080p).

**Code.** Each push checked the live sums first; every line came back "match, compiles".

| Script | Before | After |
|---|---|---|
| `CombatTextScreen` | 78979 / 575672946 | 81632 / 3385503964 (push 1: 79982 / 2626118418, kept in `v3/live1/`; push 2: 81184 / 2275142380, kept in `v3/live2/`) |
| `HudScreens.spec` | 68564 / 724082356 | 71847 / 143902306 (`v3/live1/` 69863 / 283410624; `v3/live2/` 70318 / 1192974480) |

**Specs** (Studio drawing), after push 3:
- `Hud/HudScreens` 31 / 0: 29, plus the inset case and the splat-spot case. The shoulder case now also checks the
  alignment.
- `Hud/` 603 / 0 / 3 and `CrossPlatform/` 92 / 0 / 1.
- Pushes 1 and 2 were green too: 30 / 0, 602 / 0 / 3, 92 / 0 / 1.

**Captures:** `captures/ink2_01_before_fix_58px_low.jpg`, `ink3_01`–`ink3_06`, and the sheet `ink_live2_sheet.jpg`.

**Notes for the next check:**
- A TDM round lasts about 4.5 minutes. The first run ran out midway, so start right after joining, with the blocks
  ready.
- The match camera sits about 18 studs behind the player and 18 above. The nearest clear ground right of the player is
  ~50 studs from the camera: 34 ahead and 20 right puts the enemy in the open beyond the base's low wall.
- A teammate bot's hit (`R.hit(enemy, mate, ...)`) lowers the enemy's HP without feeding the player's HUD, so the
  splatting hit can be an ordinary one.

## Not done

- The Classic look (the rollback) still projects with WorldToViewportPoint, so its numbers draw the inset's height
  (58 px on desktop) below their spot, as they always have. It was left alone so the rollback looks as before.
- The bottom-left player feed has no goo streak, by the user's choice (2026-10-28: XP Feed kill line only).
- Sounds were not changed.
