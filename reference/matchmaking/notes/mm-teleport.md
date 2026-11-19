# mm-teleport — from MATCH FOUND! to playing in the match server (and back)

2026-10-20, session **mm-teleport** (brief: `../CONTRACT.md`). Mock-up videos only: nothing built in Studio, nothing
edited in Figma (read-only `get_metadata` / `get_design_context` on `6bTQxv11dp3IMSu63qjgwm` for the banner's layers).
Every number below is what the videos draw, so the build can copy it. Times are seconds into each video; "×4" = an
InkSplat curve at the game's TimeScale 4 (the 1/4-speed ink look); press / hover feedback runs at full speed (×1).

## 0. What was made

| File | What | Length · size |
|---|---|---|
| `videos/mm_teleport.mp4` | 2v2: banner MATCH FOUND! → TELEPORTING... → lime SPAWN wipe → **Teleport screen** (blurred lobby under an ink tint, 3 gooey ink dots, dev tip, TELEPORTING + 2V2 DUEL · TIDEWATER, ink bar) → backdrop turns solid → **between servers (frozen)** → **arrival** in the match server (LOADING, the dots pop into the INKSHOT logo, WAITING FOR PLAYERS 3/4 → 4/4, READY! at the 10 s minimum) → blur reveal into Tidewater → **TIDEWATER · 2V2 DUEL** + today's Equip frame → SPAWN → team-ink wipe → **ROUND 1** → GO! | 18.6 s · 8.9 MB |
| `videos/mm_solo.mp4` | ★ D5: the Gamemodes screen with an **EXAMPLE** solo card (Free For All + a SOLO chip, labelled) → banner **SOLO · STARTING...** (no search) → TELEPORTING... → the same Teleport screen (**SOLO · FREE FOR ALL · TIDEWATER**) → arrival **ADDING BOTS 1/6 → 6/6 → YOU VS BOTS** → reveal + TIDEWATER · SOLO FREE FOR ALL + the Equip frame | 15.4 s · 7.6 MB |
| `videos/mm_return.mp4` | ★ D11: today's results (stand-in) → LOBBY → lime wipe → **RETURNING TO LOBBY** (+60 COINS · quests saved) → between servers → a lobby server's arrival (the loading screen V2, logo only) → READY at the minimum → blur reveal → the lobby's **full opening** (LobbyHUDNew M1) | 14.5 s · 6.9 MB |
| `videos/poster_mm_teleport.jpg`, `poster_mm_solo.jpg`, `poster_mm_return.jpg` | posters (5.3 s, 10.6 s, 3.8 s) | |

All 1920 × 1080, 30 fps, H.264 (`tools/mp4`, 3.8–4 Mbit/s), the LobbyHUDNew caption / badge look. Captions sit under
the banner (y 196) in the lobby, at the top (y 74) over the Teleport / loading screens, and along the bottom over the
Equip frame and the round start, so they never cover what they describe. Stand-ins are labelled top left under the
badge (**STAND-IN** / **EXAMPLE**).

**Lengths:** 18.6 / 15.4 / 14.5 s, longer than the brief's ~16 / 10 / 9 s because the videos keep the owner's **10 s
minimum** (§4): the Teleport screen + arrival screen stay up 10 s in all, as they would live. The transfer itself is
shortened to 1.1–1.2 s (live 2–6 s), so the minimum, not the transfer, sets the pace, which is what a player would feel.

**Re-render:** `tools/teleport/render_videos.sh [teleport solo return]` (frames by `tools/teleport/record.mjs` on port
**9993**, inside `tools/lock.sh chrome`). Stills: `node tools/teleport/record.mjs stills <demo> <t1,t2,…> <outdir> [caps]`
(port **9994**); `… info` prints each demo's screen times. `tools/teleport/grab_equip.mjs` re-grabs the Equip frame,
`probe.mjs` evaluates an expression after a still (debugging), `cdp.mjs` is the shared Chrome driver (refuses a busy port).

**Engine** (`preview/teleport/`, scenes are a pure function of t; stateful parts step at 1/240 s):
- `src/screens.js` — the Teleport screen and the arrival loading screen on one canvas, in the loading screen V2's look
  (backdrop, INKSHOT pop, dev + typed bubble, LOADING block are V2's code and numbers) + the new parts (dots, labels,
  status line, roster segments, the frozen GUI clock).
- `src/lobby.js` — a trimmed copy of LobbyHUDNew's HUD (`lobby_hud_new/preview/src/lobbynew.js`: jellies, SPAWN, coins,
  party, version, gear, M1 full opening) + its ink FX + today's SplatWipe (both on canvas).
- `src/teleport.js` — the stage, **mm-lobby's Banner** (copied from `preview/lobby/src/mm.js`, B1/B7/B8 exactly, so
  `mm_banner` hands over without a seam), the match layer (mode line, Equip frame, ROUND 1), the three demos.
- Art: `art/banner/` (the Figma layer sources), `art/ls/` (V2's logo, dev cut-outs, splats, droplet), `art/world/` (the
  backgrounds pre-blurred at 0/6/12/20/28 px and cross-faded), `art/equip/` (73 transparent frames of today's
  LoadoutSelect grabbed from its own preview, `reference/loadout_select/preview`, read-only).

## 1. The reference (RIVALS, `reference_video/matchmaking_ref.mov`), the teleport part, measured

| t (s) | What |
|---|---|
| 1.684 | The Teleporting screen pops on in one frame: three white dots centre, a tip bubble bottom left (the mascot hops up 1.72–1.75), "Teleporting / 0" bottom right; the world blurs and tints green over ~0.25 s |
| 1.80–2.20 | The dots' size wave: one dot swells then shrinks in ~0.3 s, the next starts ~0.35 s later (right → left) |
| **2.23–2.73** | **The dots stop mid-wave (left dot big) for 0.5 s**: the client is between servers and no GUI script runs. Our design has to look fine frozen (§3.4) |
| 2.75 | New server: "Loading 0", the tip changes; the logo's letters fly in from both edges |
| 3.05 → 3.20 | The logo slams in big and settles |
| 4.25 | The blurred background cross-fades to the match's own blurred scene |
| 4.85 | The logo shrinks to the bottom; the match's start screen: "Map: Gargoyle Tower" + the weapon row |

Click → start screen ≈ 4.15 s (a solo queue, no roster wait, and RIVALS has no minimum).

## 2. The design, beat by beat

### 2.1 mm_teleport (2v2)

| t | Beat | Exactly |
|---|---|---|
| 0 | Lobby at rest, banner up: **2V2 · MATCHMAKING... · 0:12** | mm-lobby B2 (dots 3×/s, timer punch ×1.12 each second) |
| 0.70 | **MATCH FOUND!** | mm-lobby **B7** unchanged: lime status stamp (1.3 → 0.96 → 1, 0.3 s), timer frozen, banner punch ×1.05 (×1.4), icon ×1.18, lime band along the Top Edge (0.5 s) + edge glow (1.1 s), lime ellipse ring rx 345 / ry 96 + 14 drops, ✖ dries at +0.12 |
| 1.90 | **TELEPORTING...** | B8: 1.2 s after MATCH FOUND!, lime, dots. The HUD stays (as `mm_banner`; T8) |
| 2.80 | **Lime SplatWipe** | today's SPAWN / menu wipe (178, 240, 44) from the banner panel's centre (956.3, 111.1): covers in 0.62 s (outQuart), holds **0.2 s**, the hole opens from the centre in 0.95 s (outCubic) |
| 3.42 | **Teleport screen, first frame** (under the cover) | Lighting blur **22** + world darkened 12 %; the screen's **ink tint** = V2's navy → plum gradient + vignette at **62 %**; the banner and HUD hide under the cover |
| 3.56 | Dots land | each Dot-lands 0 → 1.18 → 1 (0.12 + 0.16 s), 0.07 s apart (§3.1) |
| 3.68 | Dev + bubble + block slide up | V2: outQuint 0.6 s; dev 300 px (Liam) at x 196; bubble pops (0.6 → 1.05 → 1) 0.3 s later and types at 44 chars/s |
| 3.90 | Tip | "Tip: Duels are first to 3 rounds. No respawns in a round!" (typed by 5.3, before the backdrop turns solid) |
| 3.42 → 5.9 | Block | **TELEPORTING** (36 px, spacing 4) · ink bar 8 → 20 → 32 → 40 % (stage steps; V2's paced fill, ≤ 0.55 bar/s, never back) · status **2V2 DUEL** (lime) **· TIDEWATER** (white 80 %), 26 px |
| 5.35 | **Backdrop turns solid** | V2's full backdrop (gradient, three drifting ink glows, two faint splats, vignette) fades in over **0.5 s** over the tint; from now on nothing on screen depends on the 3D world |
| 5.95–7.15 | **Between servers** | everything holds still: the GUI clock stops (dots mid-wave, caret, stripes, glows). Live: 2–6 s |
| 7.15 | **Arrival** (match server) | the same screen continues (GetArrivingTeleportGui, §5); label stamps to **LOADING** (1.3 → 0.96 → 1) at 7.2 and the % appears; a new line types: "Hey! You made it. Grab your gun, the round starts soon." |
| 7.45 | Dots pop | each dot swells ×1.32 in 0.07 s and bursts into 7 droplets (lime + white), 0.07 s apart |
| 7.52 | **INKSHOT logo** | V2 exactly: alpha 0 → 1 in 0.1 s, ×0.86 → 1.035 (0.18 s, outQuart) → 1 (0.24 s), blue / purple glow, 14 droplets; then a 4 px float (3.2 s) and a shine every 3.5 s |
| 7.2 → 9.1 | LOADING 40 → 90 % | the bar keeps its fill across the trip |
| 9.1 | **WAITING FOR PLAYERS 3/4** | label 30 px (spacing 2; it reaches past the bar's left edge when it needs to); the bar **splits into 4 segments** in 0.3 s (outCubic), 6 px gaps, each a rounded ink pill in its player's team ink (you + mate Tangerine, the two rivals Cobalt), **YOU** on yours |
| 10.6 | **4/4** | the last segment splats in (0.25 → 1.12 → 1, 0.07 + 0.14 s) + 6 droplets in its ink; the number punches ×1.3 and turns lime |
| 12.60 | **READY!** | held by the **10 s minimum** (§4): label READY! punch ×1.18, the bar flashes white 0.35 s |
| 12.64–12.90 | Logo dips 3 % | V2 anticipation |
| 12.92–13.42 | **Reveal** | the screen fades (0.5 s) while the logo pushes ×1.12; ends **10.0 s after the Teleport screen's first frame** |
| 13.22 → 14.6 | The world | Tidewater, blur 28 → **14** (outCubic 1.4 s) + darkened 14 % + LoadoutSelect's own scrim: the Equip frame's look, not a full clear |
| 13.02 | **TIDEWATER · 2V2 DUEL** | FredokaOne 40 px, spacing 2, 9 px dark outline, y 60, white · lavender dot · lime mode; stamps 1.3 → 0.96 → 1 (0.3 s) |
| 13.27 | **Today's Equip frame** | LoadoutSelect, unchanged: its own open (pill, heading, slots, list, SPAWN) from its preview, held at its rest pose |
| 14.97 | SPAWN | the frame's SPAWN press (0.93 → 1.06 → 1) + a lime ring |
| 15.12 | Out | the frame and the mode line dry (×1.6); **the team's ink wipe** (Tangerine #FF8A14) from SPAWN: cover 0.62, hold 0.25, hole 0.95 |
| 15.74 | The world sharp | Tidewater, blur 0, a slow 3 % push-in |
| 16.24 | **ROUND 1** | FredokaOne 140 px, 20 px dark outline, stamps 1.3 → 0.96 → 1 at full speed over a 660 px Tangerine splat landing (Splat preset **×4**, −8°) |
| 17.39 | **GO!** | 170 px, stamp + a ×1.08 punch |
| 18.24 | Dries | both dry (×1.6); end 18.6 |

### 2.2 mm_solo (★ D5)

| t | Beat |
|---|---|
| 0 | The Figma Gamemodes screen (962:26) with an **EXAMPLE** sticker on the **Free For All** card and a lime **SOLO** chip over its ARCADE chip (no live card is solo yet) |
| 0.72 / 1.05 | Hover (lift 6, ×1.04, white 6 px stroke) / press (0.93 → 1.06 → 1) + lime ring + 9 drops |
| 1.30 | Close = the quick Back (fade + shrink 0.25 s, no wipe), the HUD quick-pops (M2) |
| 1.47 | Banner lands (mm-lobby **B1**) with **SOLO · STARTING... · 0:00** (B9) |
| 2.60 | **TELEPORTING...** (B8), ✖ dries |
| 3.40 | Lime wipe from the banner; 4.02 the Teleport screen's first frame |
| 4.5 | Night's tip: "Tip: solo matches are you vs bots. Try a new gun!" · status **SOLO · FREE FOR ALL · TIDEWATER** (it shrinks 26 → 22 px to fit the bar's width) |
| 6.0 / 6.6–7.7 | Solid backdrop / between servers |
| 7.75 / 8.0 / 8.07 | LOADING / dots pop / logo |
| 9.1 | **ADDING BOTS 1/6**: the bar splits into 6; you (Tangerine, YOU), then 5 bot segments (grey-blue #B0B6C8) splat in 0.2–0.3 s apart |
| 10.5 | **YOU VS BOTS 6/6** |
| 13.2 | READY! (the minimum) → 13.52–14.02 reveal → **TIDEWATER · SOLO FREE FOR ALL** + the Equip frame; end 15.4 |

### 2.3 mm_return (★ D11)

| t | Beat |
|---|---|
| 0 | Today's match-end show (stand-in: a Studio capture of the top-5 line-up, with its LOBBY button) |
| 0.95 / 1.30 | LOBBY hover (×1.04) / press + lime ring |
| 1.45 | Lime wipe from LOBBY (cover 0.62, hold 0.2); 2.07 the Teleport screen's first frame (results blurred 22 under the tint) |
| 2.6 | Night: "GG! Your coins and quest progress are saved." · label **RETURNING TO LOBBY** (30 px) · status **+60 COINS · quests saved** (the match's reward line; the profile is saved before the teleport) |
| 4.1 / 4.7–5.8 | Solid backdrop / between servers |
| 5.85 | A lobby server: **LOADING** (the bar resumes at 40 %), "Win or lose, the next one's yours."; dots pop 6.05, logo 6.12 |
| 5.85 → 11.0 | The bar is paced to reach 100 % 0.25 s before READY (V2's rule), so it never sits full |
| 11.25 | READY! (the minimum) |
| 11.57–12.07 | V2 reveal; the lobby is blurred 28 and clears over 1.4 s (V2's LoadingRevealBlur) |
| 11.62 | **The lobby's full opening** (LobbyHUDNew M1, unchanged: the bar rises, jellies splat on middle-out, SPAWN lands, coins count, badges, party, gear, version); at rest by ~14; end 14.5 |

## 3. The new parts, exactly

### 3.1 Three gooey ink dots
- Centre (960, 548), 66 px apart; radius **21 → 34** and a 6 px hop in a **size wave**: dot *i* follows
  `sin²(π·u)`, u = ((g − 0.2·i) mod 1.2) / 0.6 (one swell 0.6 s, 0.2 s apart, 1.2 s cycle), left → right.
- Gooey: the three discs are blurred 9 px and cut at a threshold (metaballs), so a swelling dot pulls a neck of ink
  into its neighbour and they part again (each cycle ends with 0.2 s of three clean dots); a dark outline (#0A0712, the outer threshold band), **lobby lime** fill, a white gloss and a
  darker underside per dot, and a soft lime glow (r 190, 18 %) under them.
- Roblox: no shader. ★ A **24-frame flipbook** of this loop on one 1024 px sheet (3 × 8 cells of 340 × 120), stepped with
  ImageRectOffset on RenderStepped — any frozen frame still reads as "working". Fallback: three ImageLabels + UIScale
  tweens (no necks).
- Arrival: each pops ×1.32 in 0.07 s and bursts into 7 droplets, 0.07 s apart, as the logo lands in the same spot.

### 3.2 The bottom-right block (V2's LOADING block, extended)
- V2 layout: x 1440–1860; label baseline y 958; bar 420 × 24 at y 982; status baseline y 1042.
- Label: TELEPORTING · RETURNING TO LOBBY · LOADING · WAITING FOR PLAYERS · ADDING BOTS · YOU VS BOTS · READY!; 36 px
  spacing 4, or 30 px spacing 2 when it does not fit beside the number (it then reaches left of x 1440). Every change
  stamps (1.3 → 0.96 → 1, 0.3 s).
- Number (right, 36 px): nothing while teleporting, % while loading, n/N for the roster (punch ×1.3 per arrival, lime
  at full).
- Bar: V2's blue → purple striped fill with the splat head; the roster stage **splits it into N segments** (the fill
  fades out as they fade in, 0.3 s), each in its player's team ink; READY! = 100 % + a white flash.
- Status line (26 px, shrinks to 20 px to fit 420 px): lime mode + white map, e.g. **2V2 DUEL · TIDEWATER**.
- Edge cases (not in the videos): the roster is already complete when loading ends → LOADING goes straight to READY!
  (no WAITING FOR PLAYERS); a no-show at the server's 20 s limit → its empty segment fills **bot grey** (#B0B6C8) and
  the label stamps to ADDING BOTS for 0.6 s before READY!.

### 3.3 Backdrop phases
1. Over the world (still in the old server): Lighting BlurEffect 22 + a Frame with V2's gradient at 62 % (+ vignette).
2. Solid (V2's backdrop, 0.5 s fade-in) **before the client leaves**: the 3D world does not travel; only the GUI does.

### 3.4 The frozen moment
Roblox keeps drawing the TeleportGui copy while the client is between servers, but no script runs, so tweens and
RenderStepped stop (the reference froze 0.5 s). Everything on the screen is designed to read correctly frozen: the
dots (any flipbook frame), the typed tip (finished before the hand-off in the videos), the bar (holds), no countdowns.

## 4. ★ The 10 s minimum across a teleport

**One minimum for the whole trip, counted from the Teleport screen's first frame** (not a fresh 10 s on arrival).

- Lobby client, first frame of the Teleport screen: stamp `ShownAt = DateTime.now().UnixTimestampMillis` (the client's
  own clock: the same machine on both ends) into the GUI itself (a NumberValue child `ShownAt`, or an attribute) — it
  travels with SetTeleportGui. Backup: the lobby server puts `MatchFoundAt` (server UTC ms) in the TeleportData.
- Arrival: READY = max(roster ready **or** the server's 20 s wait (bots fill), `ShownAt + MinSeconds − ReadyHold −
  FadeDur`); the fade then ends `MinSeconds` after the Teleport screen first showed. V2's existing rules still apply:
  the bar is paced to fill evenly to 100 % 0.25 s before READY, never goes back, and the 45 s cap / failed-boot path.
- If `ShownAt` is missing (a reconnect, a direct join of the reserved server, the 15-min MatchReconnect): count from
  the arrival screen's first frame, as a normal join.
- Same `MinSeconds` attribute as today (10); a separate `TeleportMinSeconds` (T3) only if the lead wants teleports
  faster than joins.
- Effect live: the transfer (2–6 s) + map / roster (2–4 s) usually fill most of the 10 s, so the minimum adds 0–3 s;
  solo and the return add the most (no roster wait).

## 5. SetTeleportGui → GetArrivingTeleportGui (the hand-off)

**Lobby → match** (client side, the server keeps doing the matchmaking and `TeleportAsync`):
1. `MatchFound { Teleporting = true }` (or QueueStatus "Found"): banner B7; 1.2 s later B8 TELEPORTING...; 0.9 s later
   the lime SplatWipe.
2. Under the cover (wipe + 0.62 s): clone the Teleport screen into PlayerGui (a ScreenGui `TeleportScreen`:
   IgnoreGuiInset, DisplayOrder above every screen, ResetOnSpawn false), fill mode / map / tip / dev, stamp `ShownAt`,
   call **`TeleportService:SetTeleportGui(screen)`**, Lighting `TeleportBlur` (BlurEffect, uniquely named) Size 22, hide
   the lobby HUD; the wipe opens.
3. ★ The backdrop turns solid when QueueStatus becomes **"Joining"** (the server is about to call TeleportAsync) or
   1.5 s after the screen showed, whichever is first — before the world can vanish.
4. ★ Build the Teleport screen **from the V2 template** (`ReplicatedFirst.LoadingGuiV2` in a "Teleport" mode: no studio
   card, logo hidden, dots on, label TELEPORTING), so the arriving copy is already the loading screen.
5. Teleport fails (`TeleportInitFailed`, a full server, a timeout): the server's existing retry; the client returns
   the backdrop to the tint, says "Teleport failed, retrying..." in the status line, and after the last retry the wipe
   covers again and opens on the lobby with the banner back at MATCHMAKING... (needs mm-code-map to confirm the retry
   path).

**Match server, arrival** (ReplicatedFirst runs first):
1. `ReplicatedFirst.LoadingBoot` calls **`TeleportService:GetArrivingTeleportGui()`**. If it returns the screen:
   parent it to PlayerGui at once and `ReplicatedFirst:RemoveDefaultLoadingScreen()` so Roblox's default never shows.
2. `LoadingScreen.V2` binds to that GUI (Style "Arrival") instead of creating its own: no studio card, label →
   LOADING, the dots pop, the logo lands, the stages run as today (Join, Boot, Save, Lobby → **Match**, Pictures).
   Scripts inside the arriving copy never run, so all of this lives in ReplicatedFirst.
3. nil (no arriving GUI): the normal V2 without the studio card (★ T6), counted from its own first frame.
4. Reveal: as V2 (READY → dip → fade + push, a uniquely named reveal blur 28) but the blur stops at **14** because the
   Equip frame opens at once and keeps the world blurred (LoadoutSelect's own blur + scrim).

**Match → lobby:** the same, both ways round: the match client sets the GUI ("RETURNING TO LOBBY", the reward line),
the match server teleports everyone to the lobby place at the end; the lobby's LoadingBoot picks it up; V2's reveal
fires `Revealing`, which already releases LobbyController's gate (`LoadingHeld` / `LoadingUp`), so the **full opening
(M1)** plays as on a first join.

## 6. What the arrival screen needs from the server

| Need | Source (★) | Used for |
|---|---|---|
| Mode + map names (2V2 DUEL · TIDEWATER) | TeleportData from the lobby server (`ModeId`, `MapId`, `MatchId`) → the client reads `TeleportService:GetLocalPlayerTeleportData()` at once; display only (the server trusts its own `Inkwave_Matches` record) | the status line before the server has replicated anything |
| Expected roster N | TeleportData `Expected` (team size × teams) | "n/N", the number of bar segments |
| Each arrival + team | the match server: `Players` + each player's team (`Player.Team` or a `Team` attribute) as they join | the segments' ink, YOU |
| Ready | the match server: an attribute `MatchReady` (or a RemoteEvent `MatchStarting`) set when the roster is in **or** the ≤ 20 s wait ends and bots fill | READY! (with the minimum) |
| Bots | the same: bot count when it fills | ADDING BOTS n/N, YOU VS BOTS |
| Round start | `RoundStartsAt` (server time) | ROUND 1 after the Equip frame (every player deploys before the round can start) |

## 7. D-candidates for the lead

| # | Question | ★ shown in the videos | Other |
|---|---|---|---|
| T1 | Teleport screen backdrop | blurred lobby under a 62 % ink tint → **solid V2 backdrop before leaving** | solid from the first frame · a fixed blurred picture |
| T2 | The dots | **three gooey lime ink dots** (flipbook) | white dots like the reference · the team's ink |
| T3 | The 10 s minimum across a teleport | **one 10 s for the whole trip**, from the Teleport screen's first frame | a fresh 10 s on arrival · none on arrival (RIVALS ~3 s) · `TeleportMinSeconds` 6 |
| T4 | Showing the roster | **the bar splits into one segment per player, in team ink**, n/N | player headshots in a row · the count only |
| T5 | WAITING FOR PLAYERS sizing | 30 px, reaching past the bar's left edge | 2 lines · "PLAYERS 3/4" |
| T6 | Studio card (NL) on arrival / return | **none: logo only** | the full V2 opening every time |
| T7 | The mode line vs the Equip frame's Map pill (both say Tidewater) | **a separate TIDEWATER · 2V2 DUEL line above today's pill** (CONTRACT D10 as written) | the pill itself reads "Tidewater · 2v2 Duel" (no new line) · the line says "2V2 DUEL · FIRST TO 3" |
| T8 | The lobby HUD during TELEPORTING... | **stays** (as `mm_banner`) until the wipe covers it | steps out like a deploy (the M-exit) |
| T9 | Round start | **ROUND 1 → GO!** stamps over a team-ink splat (1/4 speed) | the Duel mode's own round intro, if it has one (mm-code-map) |
| T10 | Which dev talks | Liam or Night at random (V2 D3) | — |
| T11 | Return status line | **+60 COINS · quests saved** | "BACK TO THE LOBBY" |
| T12 | What triggers the return | the end of the results **and** the LOBBY button | only the end of the results |
| T13 | Teleport failed | back to the tint + "Teleport failed, retrying..." → back to MATCHMAKING... | a toast only |

Tip / dev lines (drafts, edit freely; keep teleport-screen tips short enough to finish typing in ~1.4 s, before the
backdrop turns solid): "Tip: Duels are first to 3 rounds. No respawns in a round!" · "Hey! You made it. Grab your
gun, the round starts soon." · "Tip: solo matches are you vs bots. Try a new gun!" · "GG! Your coins and quest
progress are saved." · "Win or lose, the next one's yours." (+ V2's lines).

Strings: TELEPORTING · RETURNING TO LOBBY · LOADING · WAITING FOR PLAYERS · ADDING BOTS · YOU VS BOTS · READY! ·
status `<MODE> · <MAP>` (mode lime) · mode line `<MAP> · <MODE>` · ROUND 1 · GO!

## 8. Additions (not in a Figma frame) — all small
1. The Teleport screen itself (V2's parts re-used: backdrop, dev bubble, block) + the three dots.
2. The labels / status line / roster segments in V2's block.
3. The mode line TIDEWATER · 2V2 DUEL (CONTRACT D10).
4. ROUND 1 / GO! stamps.
5. The EXAMPLE solo card's SOLO chip (video only, clearly labelled).

## 9. Unverified
- Nothing here was seen in Roblox. Studio cannot teleport, so SetTeleportGui / GetArrivingTeleportGui, the frozen
  transfer and the backdrop timing need a **published** test (two servers).
- Whether an attribute or a NumberValue child survives on the arriving GUI copy (the `ShownAt` stamp): test it; the
  TeleportData backup covers it either way.
- Whether `SetTeleportGui` from the client applies to a teleport started by the server's `TeleportAsync` (Roblox's docs
  say the client's teleport GUI is used for the local player's teleports): verify in the published test.
- Stand-ins: Tidewater is the original INKWAVE stage render (the Roblox map is built from it); the Equip frame frames
  come from the LoadoutSelect preview; the results are a Studio capture without the 3D world; the Gamemodes screen is
  the Figma export.
- The team inks (Tangerine / Cobalt) follow the LoadoutSelect preview; the live team colours come from the match.
