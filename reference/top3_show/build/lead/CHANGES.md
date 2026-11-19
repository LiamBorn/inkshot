# Top 3 build — lead record: BUILT + LIVE in WIP, live playtest PASSED (2026-10-21)

User: "Studio is open, build this entire plan 1. Import from figma into Roblox Studio 2. Make sure everything is under the
WIP Place owned by Night X Liam. If there is anymore recommendations please do it" + "Open up multiple chats/worktrees to
speed this up". Plan: `reference/top3_show/PLAN.md` (all ★ picks). Contract: `../CONTRACT.md`.

Studio: WIP 116196356143708, CreatorType Group, CreatorId 342089293 (NightKillerYT X LiamBorn), checked 2026-10-21.

## What is live now
- `StarterGui.UI.Top5PlayersScreen` = the Figma **Top3** frame (Splatoon UI › InkShot › Top3 `1217:883`), gui attribute
  `Version = "Top3"`. The ScreenGui keeps its old name, so UiScreens, the dispatcher and RoundEnd find it as before.
- The old top-5 template is parked as `StarterGui.UI.Drafts.Top5PlayersScreen_Top5`. The raw Figma import is
  `StarterGui.UI.Drafts.Top3Screen_Import`.
- `Shared.Config.MatchEndConfig.LineupStyle = "Top3"`. Part 3 of the Results show (reveal 14.1 s → vote 20.35 s) is
  now the Top 3: Super Jump drop-ins 3rd → 2nd → 1st on a random announce spot of the map, rank clips, goo plates with
  Splatters / Lifetime / "Using" in the gun's rarity colour. Parts 1–2 (splat wipes, MVP + judging bars) are unchanged.

## Sessions
| Session | Piece | Record |
|---|---|---|
| t3-import | Figma Top3 (1217:883) → `Drafts.Top3Screen_Import` | `reference/top3_figma_export/README.md` |
| t3-screen | template `Drafts.Top5PlayersScreen_Top3`, `Screens.Top3Screen`, dispatcher, specs, swap files | `../screen/CHANGES.md` |
| t3-stage | MatchEndShow Top 3 mode + `Models.Top3Stage`; v2 hides base forcefields during the show | `../stage/CHANGES.md` |
| t3-server | Showcase `Spot` + `Lifetime` / `LifetimeAdd`, Environment fields, MatchHud.Preview | `../server/CHANGES.md` |
| t3-spots | `Shared.Maps.Top3Spots`, MapConventions / MapValidator, Tidewater + TestingMap + StarterArena spots, spec | `../spots/CHANGES.md` |

Peer builds in the same Studio: FinalGameplayHUD (shares MatchMachine: theirs 133447 / 3450857684 before t3-server's
edit), DeathScreenFinal (shares MatchHud.Preview). Both leads were told before each shared edit.

## Lead changes (pushed, checksum-checked)
| Script | Before (bytes / sum) | After | What |
|---|---|---|---|
| Shared.Config.MatchEndConfig | 4461 / 2179970265 | 7112 / 3383386535, then **7203 / 4095835505** (`MatchEndConfig_live.lua`) | the `Top3` block (Land, MarkerLead, FallTime/Height, PlateDelay, ButtonsAt, ExitAt, FeetDown, Camera, Formation, SecondSide, Clips, Sway, FirstGlow); then `LineupStyle` "Top5" → **"Top3"** at the swap |
| MatchHud.RoundEnd | 33997 / 1401464898 | 35849 / 3891292872 | ShowState `Style` + `Entries`; Top3 when the style is on AND the screen's `Inspect().Design == "Top3"` (an old template keeps the top 5); Prepare / PrepareLineup / Enter with Style + Spot; `Render(l, reduced, xp, show:FeetPoints())`; Top3.ButtonsAt for the pad selection; cue info Cards = #Entries + Style; Inspect Style / LineupCount; option `LineupStyle` (specs / previews override) |
| MatchHud.Models.ResultsTimeline | 21532 / 1309240916 | 22372 / 1752589692 | `ShowInfo.Style`; Top3 cues: per rank `Top3Land<r>` (SuperJumpLand, already a mapped cue) at Land[r] and `LineupPop<r>` at + PlateDelay; XP from Top3.ButtonsAt |
| Tests.MatchEnd.ShowTimeline.spec | 9725 / 1590524822 | 11541 / 2431391515 | +2 Top 3 cue cases |
| Tests.MatchEnd.RoundEndShow.spec | 15576 / 3340542457 | 18338 / 336569274 | fake show FeetPoints + PrepareLineup opts; +2 cases (the Top 3 path; an old template keeps the top 5) |

The swap: t3-screen's `../screen/swap.lua` (2137 / 831321801) moved the 10-09 top-5 template to
`Drafts.Top5PlayersScreen_Top5` and `Drafts.Top5PlayersScreen_Top3` to `UI.Top5PlayersScreen` (Enabled / ResetOnSpawn /
DisplayOrder copied). Checked after: `UI.Top5PlayersScreen` Version "Top3", the old one in Drafts.

## Specs
| Run | Result |
|---|---|
| ShowTimeline / RoundEndShow (lead) | 14 / 0 and 9 / 0 (before: 12 / 0, 7 / 0) |
| `MatchEnd` (t3-stage, after the forcefield v2) | **268 passed, 0 failed, 0 skipped** |
| `MatchEnd` / `Match` (t3-server) | 185 / 0 / 0 and 739 / 0 / 15 |
| `UIKit/UiFx` | 33 passed, 3 failed: UiFx Button (reduced motion) ×2 + UiFxOoze, the known tween-timing flakes under load (tween probe moved; no Top 3 piece changes UiFx, t3-screen only reads it) |
| Full suite (18:33–18:48, Studio drawing, 881 s under load) | **6557 passed, 4 failed, 94 skipped**, none from the Top 3: Maps/TidewaterPlaza "TestingMap validates" (the known 23 map errors since 10-10; t3-spots' 4 spots don't change them), Lobby/LobbySpawnShine (known tween-timing flake), Hud/FinalHud (the FinalGameplayHUD build in progress: `Announce.LaneB.Unit.Name`), Hud/DeathFlow (a load flake a peer fixed in the spec the same hour; re-run alone **25 / 0**) |

## Playtest — PASSED (2026-10-21, shared lock `reference/admin_dashboard/build/.playtest_lock`)
First try 18:07–18:32: Studio was overloaded (the client bound its screens in 217 s), round 1 reached Results while the
player waited in the lobby, and play was stopped from Studio's ribbon (most likely by the user) before round 2 ended.

Second try 19:23–19:36, after the user's "Yes, run the live round-end playtest now and send me captures of the Top 3"
(client ready in 32 s). Deploy: lobby `SpawnAction` set to "Deploy" on this client only (SPAWN normally opens
Gamemodes) → Equip frame → SPAWN; round end: admin `time 10` (AdminController DevBridge Open / Type / Run / Close).
Three rotation round ends on Tidewater, all with `Style = "Top3"`, `LineupCount = 3`, `Show.Errors = {}` and no
MatchEnd / Top 3 / HUD errors in the console:

| Round | Top 3 | What it showed |
|---|---|---|
| TDM 950feeac | names not logged; 5 / 3 / 4 Splatters, Ink Sniper ×2 + Ink Burst Rifle (Epic / Uncommon); MVP funkybean | Show log: Mvp 1.26, Judge 7.51, Lineup 14.06, Top3Land3 14.75 played; a 2.7 s client stall (Studio load) skipped the later land / pop sounds as late; Hidden 20.14. Captures missed it (taken after the stall). |
| CTF 7e54293d | owlHawk499 21, tomsniper 18, AriaLeaf 12 (bots), all Ink Burst Rifle (Uncommon green) | captures `captures/live_top3_a…d` at R+15.0 (3rd lands, team-ink landing splash), R+16.8 (all down, counts still rising, LOBBY in), R+18.4 (settled), R+20.4 (map vote after the show). Bots: no Lifetime line, as designed. |
| TDM e74151cc | **Liam 16 (1st), "94 Lifetime"**, Zoe45 8, itsCopper 5, all Ink Sniper (Epic purple + sparkles) | every cue on time: Top3Land3 14.72, LineupPop3 14.77, Land2 15.42, Pop2 15.47, Land1 16.12, Pop1 16.16, Hidden 19.71. Captures `captures/live_top3_liam_a…c` (R+15.0 / 16.8 / 18.9). Liam was put on top by a temporary non-Archivable server Script (`DamageService:ApplyDamage` with WeaponId InkSniper on 8 enemy bots); Test round, so no XP / stats; no "+N" (rewards withheld), as designed. |

- Seen and fine: plates ride each player's feet; 3rd left / 1st centre-front / 2nd right as in Figma; splatter counts
  count up; the 1st's Lifetime and Using lines arrive after its Splatters line; LOBBY at +1.2 s; the 1st cheers with
  the gun raised, the 2nd waves / twirls.
- **Polish item, FIXED 21:37 the same evening** (user: "Yes, fix the name overlap when each Top 3 plate pops in"): for
  the first ~70 ms of each plate's pop-in the name sat under the place word ("3rdtsCopper"). The name now slides in
  from the right and never comes within the 10 px gap of the word. Top3Screen 63021 / 1604910228, spec 33696 /
  848077880; MatchEnd 269 / 0. Record: `../fix_name/CHANGES.md`.
- Capture trick that made it work: a non-Archivable `T3Clock` ScreenGui (bottom-left timer, R+seconds into Results)
  and ONE tool batch of [execute_luau wait-until R+x, screen_capture, …]: batched calls run in order and the capture
  lands ~0.1 s after the wait returns (the earlier "5–8 s capture lag" was mostly the gap between separate turns).
- Mid-round Final HUD capture for the HUD lead: `captures/live_midround_finalhud.jpg` (its clock read "08:1").
- Not covered: phone / 4:3 layouts live, gamepad LOBBY selection, low quality, a match-server duel (RETURNING TO
  LOBBY at 18.75), a second human in the top 3.

## Rollback
Run `../screen/rollback.lua` (2138 / 4133421389: the top-5 template back to `UI.Top5PlayersScreen`, the Figma one back
to `Drafts.Top5PlayersScreen_Top3`) and set `MatchEndConfig.LineupStyle = "Top5"`. With the old template back RoundEnd
already keeps the top 5 (it only picks the Top 3 when the screen says Design "Top3"), so rollback.lua alone is safe;
flipping `LineupStyle` alone while the Figma screen is live is not (the 5-puppet line-up would run on the 3-plate screen).
The forcefield hiding, the Showcase fields and the map spots are inert without the Top 3 style.
