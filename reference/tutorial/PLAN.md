# First-time tutorial — PLAN (2026-11-23)

**Status: BUILT in code, NOT yet in WIP.** This was a cloud session with no Studio connection; the push, the specs and
the playtest are owed (see `build/CHANGES.md`, "To do in Studio").

## The ask (user, 2026-11-23)

A tutorial for a player's first join, after the user's reference video (another Roblox game's onboarding, 9.8 s,
2916 × 1518; not in the repo: videos stay on the Mac). Hide all UI except the tutorial's.

1. First load: a highlighted **Loadout** button. The player gets the **Assault Rifle** (Primary), the **Pistol**
   (Secondary) and, for Utility, the "**Grenade Launcher**".
2. Then a highlighted **Play** button, showing the 3 game modes to pick from.
3. On joining the match, the **Loadout Select** frame pops up and the player picks the loadout they just got.

UI: a **tutorial steps tracker** like the video's top left (TUTORIAL PROGRESS + numbered nodes), and a tween /
animation / effect on the button to press, like the video's.

## What the reference shows

- TUTORIAL PROGRESS, white bubble letters with a dark outline, tilted; numbered nodes joined by white links. The
  current node is a cyan disc with a soft glow and light streaks; the others are white rings on dark.
- Everything else dims (about 60 %); one button stays lit. Its border is a cyan → pink gradient. It pops in from
  small, then breathes; a tooltip with a pointer sits above it on hover.
- The project's Figma already has the tracker: "Splatoon UI" `6bTQxv11dp3IMSu63qjgwm`, **Tutorial Progress `2124:56`**
  (Done = white ring + green check, Current = cyan disc + glow + glints + number, Locked = dark ring). Built to that.

## What the code said (studio/ export 2026-11-19, three explorers + reads)

| Need | Live piece |
|---|---|
| LOADOUT button | `LobbyScreen.Screen.Hotbar.Categories.LoadoutBtn` (HudPolished, Version LobbyHUDNewPolished) → `WeaponsScreen` |
| The Loadout | `WeaponsScreenLoadout` (Design Loadout): `Board.Slots.Slot1..3` = PRIMARY / SECONDARY / UTILITY, rows `Board.List.Rows.Row<i>` (ids only in the binder: `Inspect().Rows`), `Board.Info.ActionBtn` (BUY / EQUIP / EQUIPPED), `Board.CloseBtn` |
| PLAY | `LobbyScreen.Screen.SpawnBtn` → SpawnAction "Matchmaking" → `GamemodesScreen` |
| The 3 modes | SELECT A MODE: `Board.Content.Cards.{CaptureTheFlag,TeamDeathmatch,FreeForAll}Card`; a pick → `RequestJoinQueue`; `MatchmakingController:GetState()` Searching → Found → Teleporting |
| The match | a **teleport** to a reserved server of the same place (`ServerRole = "Match"`), so the progress must be saved |
| Loadout Select | `EquipScreen` (EquipViewV5): `EquipController:OpenPrematch()` at the arrival; `Board.Content.Slots.Slot1..4`, cards `Board.Content.List.Card_<itemId>` |
| Hiding UI | nothing exists; UiScreens Menu layer is exclusive; the match HUD re-applies itself each frame (`UIController:SetHudVisible`) |
| Saving a flag | Hidden SettingsConfig fields (`OnboardingDone`, `LastSeenUpdate`) ride `RequestSaveSettings`; no new remote, no schema bump |

**The catch (asked the user):** the Assault Rifle (`InkAK`), Pistol (`InkPistol`) and Ink Grenade are free starters a
new player already owns and has equipped; new players have 0 coins; there is no Grenade Launcher item (Utility =
starter Ink Grenade, or the 3,500-coin `InkRPG`). The user picked:
- **Guided pick** (no economy change): the tutorial walks the slots and has the player click each gun; BUY / EQUIP is
  pointed at only when a gun needs it.
- **Utility = Ink Grenade.**

## Decisions

| # | Decision | Why |
|---|---|---|
| D1 | 3 tracker nodes: GEAR UP, PICK A MODE, YOUR LOADOUT | the user's 3 steps (the video's 4 nodes were its own count) |
| D2 | Saved as the Hidden setting `TutorialStep` (0..3) | the `LastSeenUpdate` path: survives the teleport, no remote / migration |
| D3 | Who: `TutorialStep < 3`, except a veteran (`Stats.Matches > 0` with 0); a match server never starts it | old players aren't dragged through it |
| D4 | Step 1 per gun: open its slot tab → click its row → BUY / EQUIP only if needed; done when it reads EQUIPPED | the user's guided pick (D-user) |
| D5 | Step 2 done when a match is **found** (not on the card press) | a cancelled search would strand the player |
| D6 | Step 3: one card per slot (AK, Pistol, Grenade) in the Loadout Select; done when all three are picked or the frame locks first | the prematch locks on its own timer; never strand |
| D7 | Overlay built in code (`TutorialScreen`, DisplayOrder 60: over menus 40-57, under wipes 70 / loading 1000) | no StarterGui template: the UIKit screen counts stay valid |
| D8 | Spotlight = 4 dim slabs around a hole over the **real** button | the real button keeps its hover / press / sounds; clicks go through the hole only |
| D9 | Hide: every other game ScreenGui off; on the lobby HUD the target's siblings hidden (not inside a UIListLayout); match HUD via `SetHudVisible(false)`; all restored to what the game wants after | "hide all UI except this process" |
| D10 | Lobby join pop-ups (Update List, bundle card) wait while it runs (`LobbyController.TutorialHold`) | they would cover the tutorial |
| D11 | SKIP TUTORIAL under the tracker, needs a second press within 3 s; module attribute `AllowSkip = false` removes it | a way out if anything blocks; easy to switch off |
| D12 | Motion on the view's own clock (`Step(dt)`), numbers in `TutorialView.T` | deterministic specs; one place to tune |

## Motion (TutorialView `T`)

Ring pop 1.5× → 1 (back-out, 0.42 s) · breathe 8–13 px every 0.95 s · cyan → white → pink border drifting (offset
±0.12 / 2.4 s, tilt ±14° / 3.1 s) · ping ring every 1.5 s, +26 px over 0.9 s · halo 12 px · tooltip pops 0.12 s after
(0.6× → 1), bobs 7 px / 1.15 s, flips below without room · dim 58 %, fade 10/s, hole glides 16/s · tracker slides in
0.5 s (back-out), current node: disc pop, glow pulse 1.6 s, glints, ring 5–6.2 px · step done: check pop 0.42 s,
title punch 0.32 s · complete: TUTORIAL COMPLETE!, 26 confetti, slides out after 3.2 s.

Preview of all of it (browser, same numbers): `preview/index.html`, published as a private artifact.
