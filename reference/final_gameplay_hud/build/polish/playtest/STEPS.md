# Polish playtest: XP Feed + NewCrossHair live (FinalV2), one pass

For the lead (prepared 2026-10-27 by a side session; read-only research, nothing in Studio was changed). Every
snippet is in `snippets.lua` next to this file: paste the block from its marker line `--==[ ID | DATAMODEL | … ]==` to
the next marker into `execute_luau` on the datamodel the marker names. Studio id: **`0c16ae08-fe98-4bd9-b5d8-4e91cb16b7cf`**
(WIP, placeId 116196356143708). The brief's `ec7f323e-…` is no longer connected (Studio reconnected).

Compile check (2026-10-27 23:22Z, Edit, `loadstring` only, nothing run): all 52 blocks and the runner module inside S0
compile (snippets.lua 135509 bytes, checksum 1892740939).

About 9-11 minutes from start to stop, plus 2 minutes before. Send each numbered batch as ONE tool batch (calls run in
order; a capture lands about 0.1 s after the call before it returns). Separate messages lag 5-8 s.

## How the snippets time things

- **`Freeze` pauses the match HUD.** `MatchHud.Step` returns early while frozen. Its clock (`_now`) only ever adds each
  frame's `dt`, so unfreezing resumes the HUD exactly where it stopped. One splat can be captured at several moments.
  An event that arrives while the HUD is frozen just starts when it unfreezes. Every capture block ends frozen; the next
  block starts by unfreezing.
- **Crosshair moments** (`freezeWhen`) freeze on the first frame `Inspect()` shows the state: pinched lines, a big dot,
  a full diamond, kicked-out lines, the aim, a shrink, a tilt.
- **XP Feed moments** (`freezeAtLine`) freeze at a line's age on the HUD's own clock. A line's `At` and
  `Inspect().Motion.Now` are both `MatchHud._now`; `At` is the reward time + `Clear` 0.1 s.
- **Server blocks (S\*) only schedule.** A temporary non-Archivable Script requires the runner that S0 installs
  (`ServerScriptService.PT_PolishRunner`, non-Archivable), so it runs in the game VM with the LIVE `DamageService`.
  It writes the plan (server times) to the ReplicatedStorage attribute `PT_Plan` and the outcome to `PT_Result`.
- **Scripted hits.** They pass no `SourcePosition`, so only the victim's own base field can block them. The runner
  skips bots that are dead, `SpawnProtected` or standing in their own base (`BaseFields.ZoneTeamAt`), and picks the
  nearest one left. `Tags = {"Head"}` sends `CombatFeedback.Zone = "Head"` (the gold flash), and on a splat it sets
  `EliminationEvent.Headshot` (the Headshot line).
- **The timer label.** A non-Archivable `PlayerGui.PT_Timer` label (bottom left) names the moment each frozen capture
  holds, plus the server time.

## 0. Before you start (Edit mode)

1. Run **E0** (Edit). It must read:
   - `Version=FinalV2`, `CrosshairStyle=New`, `CoinFeed Style=XP`, `Screen.XPFeed=true`, `FinalV1 parked=true`;
   - `CrosshairRig … NewCrossHair code=true`, `Final … wires XPFeed=true`, `Coins knows Style XP=true`;
   - lengths and checksums that match the newest `crosshair/CHANGES.md` and `xpfeed/CHANGES.md`. As pushed by 18:42:
     CrosshairRig 112704 1398296116, Final 36534 998270947, Final.XPFeed 45383 3879322386, Final.Coins 87389 3433801882.
     XPFeed's numbers change with your pending edit (DesignBottom 809.8, the touch offset scaled by the Screen height).
2. Studio must be free. At 18:49 the shared lock was held by **"LoadoutSelect animation plan [794201]: LoadoutSelect v2
   go-live playtest"**, and Studio was in Play. Wait for it, then take the lock (it waits while another session holds it):

```bash
LOCK="/Users/liamsantos/Roblox Splatoon/reference/admin_dashboard/build/.playtest_lock"; until mkdir "$LOCK" 2>/dev/null; do sleep 10; done; echo "final_gameplay_hud polish lead: XP Feed + NewCrossHair playtest, ~12 min, $(date)" > "$LOCK/owner"
```

3. `get_studio_state` must say Edit.
4. Keep Studio in front and drawing for the whole run. Otherwise the HUD stops (no RenderStepped) and captures time
   out. The Mac locks 2-3 minutes after the last input; with the user's OK, run this in the background:

```bash
caffeinate -d -i -t 1200
```

## 1. Start and boot (≈ 40 s)

1. `start_stop_play(true)`, then `get_studio_state` until it lists Client + Server.
2. **C1** (Client, ≤ 21 s). Read back:
   - `LoadingDoneAt` set. If it's nil, run C1 again: the loading screen stays at least 10 s.
   - `Drawing` true (`FramesIn0_5s` ≥ 5).
   - `MouseLeftDown` / `MouseRightDown` false. If either is true, send `user_mouse_input` `mouseButtonUp` for that button.
   - `CentreForMouseInput` = the x, y for every `user_mouse_input` below (GUI space: the tool adds the 58 px inset).

## 2. Join TDM and catch the first land, H1 (≈ 30 s, one batch)

1. **C2** (Client). Both the SPAWN press and the TDM press run in `task.spawn`: camera work never runs inside a call.
   Read `How = "Press TeamDeathmatchCard"`, `Answer.Ok = true`. If the Gamemodes screen never showed, C2 queues
   `QuickTeamDeathmatch` directly.
2. **C3** (Client, ≤ 23 s). It waits for `Deployed` and the HUD, then freezes the land when `New.Land` is 0.15-0.8.
3. `screen_capture` → **polish_01_land**.

Read back:
- `Hud.Source "Live"`, `Visible` / `HudAllowed` true, `Rotation` nil, `ServerRole "Match"`.
- Check: the ring is part-drawn clockwise from 12 o'clock (0.3 s), the dot pops (0 → 1.3 → 1), and the four lines fly
  in from ×1.6, 0.04 s apart (TL, TR, BR, BL). `Land` is progress over 0.44 s.
- The land should show even under the HUD's show fade: the pushed rig draws the ring through two clipped halves, which
  still turn while a fade owns the transparencies (only the bursts wait for the fade to end).
- `Frozen = false` (the land wasn't caught): carry on and use step 13.
- The HUD not visible after 23 s: run C3 once more, then see "If something goes wrong".

## 3. The HUD and the live template (≈ 10 s)

1. **C4** (Client; unfreezes). Read back:
   - `Template.Version "FinalV2"`, `CrosshairStyle "New"`, `CoinFeedStyle "XP"`, `XPFeed true`, `Design "Final"`.
   - `Template.XPFeedAttrs`: the template's `DesignBottom` (809.8 after your edit), `TouchDY`, `MaxLines` 4,
     `TouchMaxLines` 2. `XPFeed.Bottom` must equal `DesignBottom`.
   - `FinalChildren.XPFeed = "XP"`, plus Coins / Roster / Announce.
   - `Crosshair.NewOn = true` and `Rest`: Rifle 1, Pistol 0.85, SMG 1.1, Shotgun 1.3, Sniper / Explosive 1.
   - `Arsenal.Items`; `LastErrors` empty.

   **If `NewOn` is nil, NewCrossHair isn't on** (an older CrosshairRig, or the module attribute `NewStyle = false`). Stop and
   fix that first.
2. **S0** (Server). It installs the runner and returns Status. Read `Me`, `Team`, and `Bots[]`: you need at least 2
   enemies and 1 teammate whose `Now` is `"hittable"`. If every enemy is `"in base"` or `"protected"` (right after the
   match start), wait about 10 s and run **S-STATUS**.

## 4. Firing bloom, H2 (≈ 20 s)

Order: C5a → mouse down → C5b → capture → C5c → mouse up → C5d.

1. **C5a** (Client): baseline, `K` ≈ `Rest`. If the gun in hand is the sniper (`Style "Sniper"`) or the RPG
   (`"Explosive"`), switch to the other gun first (`WeaponController.DevBridge:Invoke("Slot", 2)`): those two charge
   and re-arm (H9) instead of blooming.
2. `user_mouse_input` (Client): `[{moveTo x, y = C1's centre}, {mouseButtonDown left}]`.
3. **C5b** (≤ 12 s): freezes once `K ≥ Rest + 0.06` after 4 or more shots.
4. `screen_capture` → **polish_02_bloom**. Look for: the lines kicked out along their diagonals (rifle: up to
   Rest + 0.14 bloom, + 0.05 per shot), the dot flicking ×1.25, the ring breathing ×1.03, and the aim point unmoved.
5. **C5c**: unfreezes.
6. `user_mouse_input`: `[{mouseButtonUp left}]`.
7. **C5d**: `Settled = true` (`K` back within 0.03 of `Rest`; it closes at 14/s).

If the clicks don't land: replace step 2 with `WeaponController.DevBridge:Invoke("Trigger", true)` (a client call)
and step 6 with `Invoke("Trigger", nil)`.

## 5. Hit, headshot, splat, then the XP lines and the coins (≈ 45 s, one batch)

Order: **S1** → **C6a** → capture 03 → **C6b** → capture 04 → **C6c** → capture 05 → **C6d** → capture 06 → **C6e** →
capture 07 → **C6f** → capture 08 → **C6g** → capture 09 → **C6h**.

The server's timeline: a body hit (30) at +2.5 s, a head hit (40) at +6.5 s, and a head-hit splat (999) at +10.5 s,
all on one enemy bot while it stays hittable. Enemies have 200 HP.

| Capture | Freezes at | Look for / read back |
|---|---|---|
| **polish_03_pinch** | body hit, lines pinched (≈ 0.05 s) | H4: `K` ≈ 0.86-0.90 × `Rest` (14 % in 0.05 s, back by 0.16 s); `RingOpacity` well over 0.48 (white flash); `Color` white |
| **polish_04_gold** | head hit, `Dot` ≥ 1.45 (+0.03 s) | H4 headshot: `Color` gold, `Dot` 1.5-1.7 (×1.7 over 0.22 s), `RingOpacity` 1, a sparkle |
| **polish_05_diamond** | splat, `Diamond` = 1 (+0.03 s) | H5: lines at (±52, ±52) framing the ring AND the ink arc without touching the arc (7.8 px clear); `Color` red; `Ring` ≈ 1.2-1.3; `Bursts` ≥ 1 (team-ink ring, r 68 → 118 over 0.42 s); `Drops` 0-8 (2 per line); the Kill line just appearing |
| **polish_06_countup** | Kill line age 0.18 s | XP1: `[+N Coins] Kill` COUNTING in gold, N 2-4 of 5; XP2 blot of your ink under the skull; the diamond springing back (`Diamond` < 1) |
| **polish_07_punch** | Kill age 0.48 s | XP1: Kill done (5, white, ×1.18 punch). XP3/XP4: the Headshot line, 0.18 s behind, COUNTING (0-3 of 3), its target spun in a quarter turn, gold dot pulse, sparkle. XP5: Kill's `y` above Headshot's. XP8: `Coins.Flying` ≥ 1 from the number |
| **polish_08_coins** | Kill age 1.05 s | XP8: coins reaching the pill; `Pill.Shown`, `Pill.Counting` / `Gold` true, `Pill.Text` rising (B1-B5) |
| **polish_09_leaving** | Headshot age 3.12 s | XP6: Kill `LEAVING` first (fade, rise 10 px, shrink 6 %); Headshot 0.08 s behind |

C6h unfreezes and prints `PT_Result`. Each hit should show `Blocked=false`, and the splat `Killed=true`.

`Late = true` on C6a-C6c only means the block started after the server's hit time. That's fine as long as
`How = "seen"` (the HUD was frozen, so the event played after the unfreeze). `How = "timeout 0.8 s"`: re-run S1 and C6.

## 6. Streak to Dominating, the stack and its limit, XP3-XP7 (≈ 20 s, one batch)

Order: **S2** → **C7a** → capture 10 → **C7b** → capture 11 → **C7c** → capture 12 → **C7d**.

S2 reads the player's server `Streak`: 1 after step 5. It splats with head hits 1.2 s apart until the streak is
exactly 3, because `KillRewards` gives Dominating only at 3. With streak 1 that's 2 splats, 5 lines: Kill, Headshot,
then Kill, Headshot, Dominating.

| Capture | Freezes at | Look for / read back |
|---|---|---|
| **polish_10_dominating** | Dominating age 0.10 s | XP4: `[+5 Coins] Dominating`, the crown dropping 10 px, `gold` ≈ 1, a sparkle. XP7: the 5th line pushes the oldest out with a quick 0.15 s fade, so by now it may be gone or `LEAVING` (`Count` 5 → 4; C7b's `Count` 4 is the proof) |
| **polish_11_stack** | Dominating age 0.9 s | XP5/XP7: 4 lines, newest at the bottom, top to bottom Headshot, Kill, Headshot, Dominating, `y` 35.5 design px apart; amounts 3 / 5 / 3 / 5 (D34) |
| **polish_12_stack_leaving** | Dominating age 3.12 s | XP6: oldest first |

If C7a says "S2 refused: the streak is already 3 or more", the player splatted something on their own in step 4.
Dominating then needs a death: run step 13's S6, wait for the respawn, then S2 again.

## 7. Assist (≈ 8 s)

Order: **S3** → **C8a** → capture **polish_13_assist** → **C8b**.

S3: the player's body hit (40), then a teammate bot's splat on the same bot 0.8 s later (`AssistWindow` 4 s). Look
for `[+3 Coins] Assist` with the small skull and its + badge popping (`Pulse` up to 1.3), coins to the pill, and the
teammate's splat in the bottom-left kill feed. `PT_Result`: the first hit `Blocked=false`, the second `Killed=true`.

## 8. Aiming, H7 (≈ 15 s)

Order: C9a → right button down → C9b → capture → C9c → right button up → C9d.

1. **C9a**: baseline.
2. `user_mouse_input`: `[{moveTo centre}, {mouseButtonDown right}]`.
3. **C9b** (≤ 10 s): freezes at `Aim` ≥ 0.97.
4. `screen_capture` → **polish_14_aim**. Read: `K` ≈ 0.5 × `Rest` (never under 0.45: a pistol sits at 0.45) and
   `Ring` ≈ 0.85.
5. **C9c**: unfreezes.
6. `user_mouse_input`: `[{mouseButtonUp right}]`.
7. **C9d**: `Released = true`.

If the right click doesn't land: use `WeaponController.DevBridge:Invoke("Zoom", true)`, then `("Zoom", nil)`.

## 9. Weapon switch, H3 (≈ 10 s)

Order: **C10a** → capture **polish_15_switch_out** → **C10b** → capture **polish_16_switch_in** → **C10c**.

- **C10a** switches to the other slot (`Slot` 2, or 1 if 2 is in hand) and freezes while the lines shrink: line
  `Length` 0.2-0.85 and `Alpha` < 0.7. They must shrink and fade where they are, never pulled through the ink arc.
- **C10b** freezes while they grow back: `Length` ≥ 0.9, with the back-out overshoot to about 1.05, and `Alpha`
  0.35-0.9.
- **C10c** reads the new gun's `Rest` (pistol 0.85) and switches back.

## 10. Ink Form and strafing, H8 (≈ 20 s)

Order: shift + D down → C11b → capture → C11c → D up, A down → C11d → capture → A and shift up → C11e.

1. `user_keyboard_input`: `[{keyDown LeftShift}, {wait 300}, {keyDown D}]`.
2. **C11b** (≤ 10 s): freezes at |`Tilt`| ≥ 19.
3. `screen_capture` → **polish_17_squid_right**. Read:
   - `Squid` true and `Tilt` ≈ ±20 (right = clockwise in the header);
   - `ArcTilt` = `Tilt` (the ink arc turns with the rig);
   - `Alpha` ≈ 0.3 while `GaugeAlpha` stays up (the arc keeps full strength);
   - `K` a little over `Rest`.
4. **C11c**: unfreezes.
5. `user_keyboard_input`: `[{keyUp D}, {keyDown A}]`.
6. **C11d**: freezes once the tilt has snapped across.
7. `screen_capture` → **polish_18_squid_left**.
8. `user_keyboard_input`: `[{keyUp A}, {keyUp LeftShift}]`.
9. **C11e**: unfreezes and confirms the rig is upright (`Squid` false, |`Tilt`| < 1).

The tilt reads the real `InputController:GetMoveVector()`, so A/D must be real key presses; the MovementController
override can't stand in. Keep the strafes short: the player leaves the base and can be shot.

## 11. Touch layout, XP9 (≈ 15 s)

Order: **C12a** → **S4** → **C12b** → capture **polish_19_touch** → **C12c**.

- **C12a** sets `Device "Touch"`. Read `Phone` true, `MaxLines` 2, and `DY` against `Template.TouchDY`. Today `DY`
  = `TouchDY` (-98.8); after your edit it's that offset scaled by the Screen height, so compare it with the rule in
  the newest `xpfeed/CHANGES.md` rather than with -98.8.
- **S4** schedules a head-hit splat, then a body splat 0.6 s later: 3 lines.
- **C12b** freezes the newest Kill line at age 0.6 s. Look for only the newest 2 lines shown (the third pushed out),
  the feed raised with the touch ability row (0.5, 0.79), the pill raised (`Coins.Phone`), NewCrossHair centred, and
  the touch buttons.

## 12. Gamepad layout (≈ 10 s)

Order: **C13a** → **S5** → **C13b** → capture **polish_20_gamepad** → **C13c**.

`Device "Gamepad"`: `Phone` false, `MaxLines` 4, `DY` 0. The XP Feed is at the PC spot and the key hints show pad
glyphs. C13c puts the real device back (`Device nil`).

## 13. Optional: the land again (if C3 missed it)

- **C14** flips the **PlayerGui copy's** `Screen.Crosshair` `CrosshairStyle` from "Rig" to "New" (session-only; the
  StarterGui template is untouched). The rig lands NewCrossHair whenever the style turns "New". Then capture
  **polish_21_land_again**.
- Or **S6** → **C15** → capture **polish_22_respawn_land**. S6 splats the player with no killer; the auto respawn
  comes about 10 s later (RespawnDelay 5 + AutoGrace 5). It resets the streak, so run it last.

## 14. Clean up, stop, release

1. **C16** (Client): unfreezes, puts the real device back, clears the Trigger / Zoom overrides, restores the PlayerGui
   copy's style to "New", removes `PT_Timer` and clears the `PT_TiltSign` attribute (C11b's). It reports any button or key still down; release those with
   `user_mouse_input` / `user_keyboard_input`.
2. **S9** (Server): removes `PT_PolishRunner` and any `PT_Run`, and clears `PT_Plan` / `PT_Result`.
3. `start_stop_play(false)`, then `get_studio_state` = Edit.
4. Release the lock:

```bash
rm -rf "/Users/liamsantos/Roblox Splatoon/reference/admin_dashboard/build/.playtest_lock"
```

5. Copy each capture's JPG (its path is in the screen_capture result) into `build/polish/captures/` under its name above.
6. Stop `caffeinate` if you started it.

## Tell the user

"This was a real Team Deathmatch in Studio with scripted splats, so your Studio test profile (DataStore
`InkwaveProfiles_Studio`) may have gained XP, coins and weekly-quest progress: the splats, headshots and assist
counted as yours, and the match-end payout counts only if the round finished. Live profiles are untouched. The helper
scripts, the timer label and the HUD overrides lived only in that playtest and were gone after the stop; no script or
template in the place was changed by it."

## If something goes wrong

- **The HUD stays hidden after the join.** Check `Hud.Rotation` (must be nil on the match server) and `ServerRole`
  "Match" (the 10-21 fix in MatchHud 143843 clears the lobby's rotation there). Also check `Deployed` and the HUD's
  `History` tail. A UIController `Scene` call only switches the HUD to preview data. Don't use one before steps 5-6:
  the client streak counter carries across previews.
- **"no enemy bot outside its base right now"** (in `PT_Result`). Bots shelter in their base after a respawn
  (1.6 s protection, then the walk out). Run **S-STATUS**, wait until two are "hittable", then re-run that step's S
  and C blocks.
- **"the temporary Script did not run"** (S0). Check the Output for errors. The runner needs live
  `ServerScriptService.Server.Services.DamageService` / `CharacterService` and `ReplicatedStorage.Shared.Maps.BaseFields`.
- **Inputs don't land** (VirtualInput takes 0.5-5 s). The C blocks wait up to 10-12 s. Fallbacks: `Trigger` / `Zoom`
  on the WeaponController DevBridge. There's none for A/D (see step 10).
- **Studio stops drawing.** `ViewportSize` is 1×1 and there are 0 RenderStepped frames: nothing advances and captures
  time out. Bring Studio to the front and re-run the step.
- **Other things on screen.**
  - Quick splats raise Double / Triple Splat kill banners in lane A; that's expected.
  - A weekly quest completing mid-run pops the "Quest Completed" toast and hides the top bar and roster for 3-5 s.
    Wait it out before a capture.
  - The 3D scene can capture black while the GUI still renders.
- **The LoadoutSelect v2 go-live** (the session holding the lock at 18:49) may change the prematch Equip frame. Today
  it locks itself (`PrematchLead` / Intro) and sends the selected card's items even with blank slots. If the join
  stalls on that frame: `EquipController.DevBridge:Invoke("State")` shows why, and `("Lock")` forces the lock.

## Confirmed since the first draft

- **`Inspect().New` keys** match the pushed CrosshairRig (`crosshair/CHANGES.md`): `On, K, Diamond, Ring, RingOpacity,
  Dot, Alpha, Aim, Rest, Lines{Name, X, Y, K, Length, Alpha}, Land (0..1), LandAt, Ticks, Bursts, Drops, ArcOffset`,
  plus the top-level `Tilt`, `Squid`, `Arc.Tilt`, `Arc.Offset`, `Color`, `Tint`.
- **C14's fallback works with the pushed rig**: `CrosshairRig.Render` sets `Pending` (a new land) whenever the box's
  style turns "New", and also after the pose was hidden.
- **The Final → XPFeed → Coins wiring** (`Coins:SetCoinOrigin` → `XPFeed:CoinOriginDesign`) is covered by
  Hud/FinalXPFeed's CoinOrigin cases (passing). Coins' Inspect adds `Style "XP"` and `CoinOrigin true`; the snippets
  print both.

## Not confirmed (check live)

1. **The tilt sign for D vs A.** C11b records the first side; C11d waits for the other.
2. **Bot counts.** TDM is 4v4 and bot-filled; S2 + S3 + S4 need fresh enemies outside their base, so a crowded spawn
   can force a short wait (S-STATUS).
3. **user_mouse_input lands where C1 says** (`CentreForMouseInput`, GUI space). The camera locks the mouse in play, so
   any spot that isn't a button works for firing.
4. **The XPFeed edit you have pending** (DesignBottom 809.8, the touch offset scaled by the Screen height). The snippets
   read `Bottom`, `DY` and the template's attributes and hard-code neither.
