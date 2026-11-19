# DeathScreenFinal build: contract (2026-10-21)

User (Liam), 2026-10-21: "Studio is open, build this entire plan. 1. Import from figma into Roblox Studio 2. Make sure
everything is under the WIP Place owned by Night X Liam. If there is anymore recommendations please do it." Then: "Open
up multiple Chats/Worktrees to speed this up".

- **Plan** (every ★ pick in §10 is decided; build all of them, plus the optional items listed under "Extras" below):
  `reference/deathscreen_final/PLAN.md`.
- **Motion reference** (the exact curves the approved videos show): `reference/deathscreen_final/preview/src/ds.js`
  (`FINAL` layout, `WIGGLE` + `splatWiggle`, `WAVE` + `WAVE_DEPTH` + `waveAt` + `drawWaveStrips`, `drawSpawnFinal`,
  `drawLobbyFinal`, `flatButton`, `ENTER`). Videos: `reference/deathscreen_final/videos/`.
- **Live code facts:** `reference/deathscreen_final/code_map/MAP.md` (line numbers = the files in `code_map/live/`).
  **M0 done 2026-10-21 by lead: all 59 MAP checksums match Studio**, so every MAP line number is valid right now.
- **Figma:** Splatoon UI `6bTQxv11dp3IMSu63qjgwm` › page InkShot (863:146) › group **DeathScreenFinal `1025:583`**
  (1920 × 1080). Read-only, except the optional Build copy (Extras).

## The place (the user's point 2)

- One Studio: `f25a5253-f018-42e7-afd6-ff40cae8f61e` = **WIP**, placeId 116196356143708, owned by the group
  **NightKillerYT X LiamBorn** (342089293) = "Night X Liam". Everything is built in this place. Check
  `game.PlaceId == 116196356143708` before any write; if `list_roblox_studios` shows another place, never touch it.
- Pictures uploaded for this build must load in this group game: after each upload batch, check
  `ContentProvider:PreloadAsync` statuses (Success) in Edit mode. Reuse existing asset ids wherever the art exists.

## Neighbours (another lead is building in the same Studio right now)

**FinalGameplayHUD** (lead session `local_cfe73bda-0778-4e16-a198-672ac8530ea0`, "Splatoon GameplayHUD animations and
interactions"; contract `reference/final_gameplay_hud/build/CONTRACT.md`). It owns `MatchHud.Screens.GameplayHUDNew`
(+ a new child `Final`), `GameplayScreen.StripFeed`, `HudCallouts`, `MatchHud.Store`, `Shared.Types.Keys`,
`MatchMachine`, and **small hooks in `MatchHud`**. It replaces `StarterGui.UI.GameplayHUDScreen`.
- **`MatchHud` is shared.** Our edits there: exact-string `multi_edit` only, inside the death-screen code (the
  SplattedScreen host table, `_hookLobbyKey`, the splatted branch of Step, the DeathInfo builder). Never push MatchHud
  as a whole file. Before each MatchHud edit, SendMessage that lead the function names you'll touch; after it, send
  the new byte count / checksum.
- Never touch its files or `StarterGui.UI.GameplayHUDScreen`. It never touches ours.
- Playtests go through the shared lock dir `reference/admin_dashboard/build/.playtest_lock` (mkdir = take it, write an
  `owner` file inside: who / what / until when; `rm -r` = release). Only **lead** playtests in this build.

## Ownership (one writer per script; read anything)

| Session | Writes (Studio) | Local folder | Port |
|---|---|---|---|
| **lead** (this build's main session) | `StarterGui.UI.SplattedScreen`, `StarterGui.UI.Drafts.SplattedScreen_Final` (+ parking), swap / rollback, full suite, playtest, records | `build/lead/` | 8871 |
| **ds-import** | `StarterGui.UI.Drafts.DeathScreenFinalScreen_Import` (new), uploads; optional Figma Build copy (Extras E1) | `reference/deathscreen_final_figma_export/` | 8872 |
| **ds-binder** | `…MatchHud.Screens.SplattedScreenV2` (+ new children of it if you split it) | `build/binder/` | 8873 |
| **ds-hud** | `…MatchHud` (shared, see above), `…MatchHud.KeyHints`, `…MatchHud.RespawnFlow`, `…MatchHud.Models.LobbyLeave` (only if needed), the lobby side that applies the lobby after a leave (find it: "LobbyFlow" in MAP), `ReplicatedStorage.Shared.Config.CameraConfig`, `…Server.Services.RotationService` (one attribute), `…MatchHud.Preview` (Death scene) | `build/hud/` | 8875 |
| **ds-specs** | `ServerStorage.Tests.Hud.SplattedScreenV2.spec`, `…Hud.SplattedScreen.spec`, `…Hud.RespawnGrace.spec`, `…Hud.DeathFlow.spec`, new `…Hud.DeathLeave.spec`, `…InputCamera.DeathCamRig.spec` | `build/specs/` | 8876 |

`…` = `StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController` for MatchHud; `ServerScriptService` for
Server. Nobody edits `SplattedScreen` (the dispatcher) or `SplattedScreenV1`: the new template keeps
`Layout = "InkShot"` and a `SplatCard.SpawnButton`, so the dispatcher still picks V2.

## Switches (nothing changes live before the swap)

The new template is built as `StarterGui.UI.Drafts.SplattedScreen_Final` (lead) and swapped in as
`StarterGui.UI.SplattedScreen` at the end; today's template is parked as `Drafts.SplattedScreen_InkShotJelly`
(rollback = swap back, no code revert). Every new behaviour switches on something only the new template has:

| Switch | Where | Meaning |
|---|---|---|
| `Spawn = "Final"` + a `SplatCard.LobbyButton` | ScreenGui attribute / part | the binder's **Final** mode (feature-detect `LobbyButton` → Final, `Blob` → Jelly, `Face` → Face; Jelly and Face keep working for the parked templates) |
| `BorderWave` (bool, default true) | ScreenGui attribute | M14 on; `false` → the binder shows the 8 tiles and hides `Border.Wave` (rollback of the wave alone) |
| `SplatWiggle` (bool, default true) | ScreenGui attribute | M13 on; `false` → the splat stays still |
| `FullMotion = true`, `MotionStyle` | ScreenGui attributes, as today | Reduce Motion on with `FullMotion` false, or `MotionStyle = "Goo"`: no wave, no wiggle, SPAWN / LOBBY only fade |
| `LobbyLockUntil`, `LobbyAllowed` | new DeathInfo fields (MatchHud) | absent on today's info → LOBBY behaves as "no lock" / allowed |
| host `RequestLeave` | new host call (MatchHud) | the binder checks it exists; without it TryLeave refuses ("Can't now") |

## Template contract: `Drafts.SplattedScreen_Final` (lead builds it; ETA ~45 min after launch)

Design px are frame px of the 1920 × 1080 frame; every GuiObject AnchorPoint 0.5, 0.5 (also anything code creates).

```
SplattedScreen (ScreenGui) {Layout="InkShot", Spawn="Final", Version="DeathScreenFinal", FullMotion=true,
                            BorderWave=true, SplatWiggle=true, DesignWidth=1920, DesignHeight=1080,
                            Figma/FigmaNode="Splatoon UI › InkShot › DeathScreenFinal (1025:583)", Note}
  Scaler (LocalScript, as today)
  Screen
    Border            today's: TileR{r}C{c} ×8 (+ Shine each), Drips (9 drips, tint + Shine), BaseShade.
                      The 8 tiles are Visible=false here (the strips draw the border).
      Wave (Frame, full size, ZIndex 0, Visible=true)
           {Slice=20, Reach=240, Amp=10, L1=760, T1=2.6, L2=430, T2=3.7, From=0.62, In=0.5, Strips=252}
        T01…T96  top band: x = (i-1)*20 … i*20, y 0…240, the slice of TileR0C0/C1/C2
        B01…B96  bottom band: y 840…1080, the slice of TileR2C*
        L01…L30  left band: x 0…240, y = 240+(j-1)*20 …, the slice of TileR0C0 / R1C0 / R2C0
        R01…R30  right band: x 1680…1920, same rows, TileR*C2
          each strip: ImageLabel, the tile's tint image, ImageRectOffset / ImageRectSize = its slice (image px),
            Size = slot + 1 px (no seams), at its home place, ImageColor3 = the tile's
            {Edge="Top"|"Bottom"|"Left"|"Right", Index, Along (design px of its centre along the edge: x for
             top / bottom, y for the sides), Depth (design px of slime from the screen edge, = ds.js WAVE_DEPTH),
             Tile (source tile name), InkTint=true}
          + child Shine (ImageLabel, Size 1,1, the tile Shine's same slice) {NoTint=true}
  Board (16:9, as today)
    SplatCard  centre (960.2, 834.1), 582 × 356 {DesignW=582, DesignH=356}
      Splat (+Shine), SplatOutline, LeftGloss, BottomGloss, TopGloss, Droplet (+Shine)
                 today's pictures, × 0.884 about the splat's centre (876.3, 784.6) (ds.js FINAL)
      SplattedBy {Pill {UIGradient, UICorner, UIStroke, Outline, Label}}  centre (875.5, 694.8), pill 265.2 × 44.2,
                 -5°; the words keep their size (35)
      KillerName {Shadow, Text}   centre (871.3, 772), box 254 wide (height as today), -6°
      WeaponLine                  centre (876.3, 816.6), box 266 wide, -6°, its 2 px dark outline at 55 %
      KillerGun {Render, Glint}   centre (1124.2, 784.2), 254.3 × 256.4 (Render / Glint at today's relative boxes)
      SpawnButton (ImageButton)   centre (806.5, 962.2), 275 × 100 {Kind="Spawn"}
        Face   (Frame, UICorner 0.19, UIGradient rot 90 #E1FF98 / #AFFF00 / #72CC00) = the parked 10-17 face
        Fill   (Frame, Visible=false, UICorner 0.19, UIGradient rot 90 lime, UIStroke 1.5 px white 65 % transp.)
               between Face and Shine; the binder sizes it from the face's left edge (D3)
        Shine  (Frame, Visible=false, UICorner, UIGradient) = the parked sweep mask
        Label {Shadow, Text}  "SPAWN", FredokaOne 40, 3.6 px #0A0712; glyph centre 7.7 px above the centre
        Key    (TextLabel "[SPACE]", FredokaOne 20, white, no outline; + UIStroke Enabled=false) 28 px below
        Seconds "5" on the top-right corner (as parked)
      LobbyButton (ImageButton)   centre (1112.5, 962.2), 275 × 100 {Kind="Lobby"}
        Face   (Frame, UICorner 0.19, UIGradient rot 90 #FFFFFF / #969696 / #555555)
        Shine  (Frame, Visible=false, as SPAWN's)
        Label {Shadow, Text}  "LOBBY" (+3.9 px right of centre, as drawn)
        Key    (TextLabel "[L]", as SPAWN's Key; UIStroke 2.5 px #0A0712 Enabled=false: the binder turns it on for
               the red refusal line)
```
Gone from today's template: `AvatarWell`, `KillerHealth`, `SpawnButton.Blob`, `SpawnButton.KeyCap`.
The buttons keep a dark drop under the face (the Figma drop shadow, as the import reads it).

## Binder contract (ds-binder; ds-hud and ds-specs code against it)

Same API as today (`new / Show / Update / Hide / IsShowing / GetTint / GetHeadline / SetHintKey / SetRespawnKey /
TryRespawnNow / WantsCursor / Inspect / Step / Destroy` + the pure `countFor / lineFor / gunFor / healthFraction`).
New, Final mode only (no-ops in the other modes):

| Member | Contract |
|---|---|
| `SetRespawnKey(key)` | Final: SPAWN's key line = `"[" .. key .. "]"`; `""` (touch) hides the line |
| `SetLobbyKey(key)` | LOBBY's key line, same rule (`"L"` → "[L]", `"Y"` → "[Y]", `""` → none) |
| `SetLeave(text?, tone?)` | MatchHud writes `LobbyLeave.label` here each frame while splatted. `tone`: `"busy"` (the word reads "LEAVING..."), `"refused"` (red key line = text, e.g. "In combat" / "Wait a sec" / "Can't now", shake once when it appears), nil / "" = normal |
| `TryLeave(now?) → boolean` | the LOBBY press (click / tap from the binder's own button; L and pad Y from MatchHud). Locked (`now < LobbyLockUntil`): shake ±6 px 12 Hz 0.3 s, the error cue, key line "IN COMBAT" red 2 s, nothing sent, returns false. Lit: `host.RequestLeave()`; true → state Leaving ("LEAVING...", flash, SPAWN + the number dry away), returns true; false / missing → refused with "Can't now". Ignored once SPAWN was pressed or the cover started |
| DeathInfo `LobbyLockUntil: number?` | same time base as `ReadyAt` (server time); nil or ≤ `DiedAt` → LOBBY lands lit |
| DeathInfo `LobbyAllowed: boolean?` | `false` → LobbyButton hidden (no way out from here, e.g. not in a match); default true |
| host `RequestLeave(): boolean` | MatchHud: sends `RequestLeaveMatch` through `LobbyLeave:Press` (MatchId + phase), allowed while splatted; returns whether it was sent |
| `Inspect()` (Final) | `Mode = "Final"`, `SpawnFill` (0…1), `SpawnKey` ("[SPACE]"), `Lobby = {State = "Locked"\|"Lit"\|"Leaving"\|"Refused"\|"Gone"\|"Hidden", Text, Key, LockedUntil, Reason}`, `Wave = {Strips, Running, Amp}`, `Wiggle = {Running, Squash}`; everything V2 reports today stays |

Motion numbers: PLAN §7 M1-M14 and ds.js (ENTER `Lobby = 0.53`, i.e. 2.12 s; DARK_LIME = LIME × 0.42; LOBBY locked
face × 0.62, word 60 %, key 45 %, pop × 1.08 when the lock ends; hover × 1.05, 3 px up, word #FFE240, LOBBY face +18 %
white; press 0.93 → 1.06 → 1 + white flash 0.3 s; refusal red #FF5A5A; digit lime #C9FF3B). The wave (M14) runs
from 0.62 s (eased in 0.5 s); drips ride the top edge's wave at their column, a let-go drop falls straight from where
it let go; the slam (K2) and the killer's ink (K5) apply to the strips as to the tiles. The wiggle (M13) from 1.64 s
(splat, outline, three glosses: Size × (1+w, 1−w), offset from the splat centre × the same, sway on Rotation; the
droplet bobs; texts still); impacts at the ready time, a SPAWN / LOBBY press, a refused LOBBY press.

## Extras (the user's "if there is anymore recommendations please do it")

- **E1** (ds-import, after the import): the optional Figma Build copy, PLAN §4 C1-C7, as a new group
  "DeathScreenFinal · Build" next to the original (the user's group stays untouched).
- **E2** (ds-hud): RotationService publishes its `QuitCombatLock` as a ReplicatedStorage attribute while its policy is
  on, so the client's lock is exact (PLAN §6.4).
- **E3** (ds-hud): KeyHints gets a pad entry for Lobby (Y / TRIANGLE) so the key line and the pad key agree (D11).
- **E4** (lead): the live playtest owed since 2026-10-17 is covered by this build's playtest (PLAN M5 list).

## Rules for every session

- **Studio:** Edit only. Never start, stop or act in a playtest; if the Edit DataModel is gone, wait (a playtest is
  running). Close every ChangeHistory recording you open (pcall the body).
- **Code:** pull your scripts first (`~/.claude/skills/roblox-ui-go-live/scripts/gen_pull.py` → `before/`), compare
  with MAP §0.2. Push with `gen_push.py` (`expect` checksums) from your own folder and port, or exact-string
  `multi_edit` for small edits. Never edit a script you don't own. Never touch `StarterGui.UI` (lead) unless you own
  the named draft. New GuiObjects in code: AnchorPoint 0.5, 0.5.
- **Specs:** run only your filters through `ServerStorage.DevTools.FreshRequire` + `TestRunner.RunDetailed({ Filter = … })`
  (see the go-live skill's `scripts/studio/run_tests.lua`); never the full suite (lead runs it). Run your baseline
  before your first push so a later failure is clearly yours or not.
- **Records:** `build/<you>/CHANGES.md` (each script: bytes / checksum before → after, what changed, which switch
  gates it, specs run with results, anything not done). Don't write memory; lead does.
- **Talking:** report to lead with SendMessage (the address the lead's first message came from) when you push, when
  you're blocked, and when you're done; peers may message each other directly about the contract. Your final message
  is a short report: what's pushed (checksums), specs, live checks owed.
- AnchorPoint 0.5, 0.5, Scale units, FredokaOne for UI text, as everywhere in this project.
