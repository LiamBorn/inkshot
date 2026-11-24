# First-time tutorial + narrator — CHANGES (2026-11-23 / 24; WIP place 116196356143708; NOT pushed, NOT published)

Plan and decisions: `../PLAN.md`. Browser preview of the look, motion and COACH's lines: `../preview/index.html`
(published, private: https://claude.ai/artifact/MoQ3yLsNCTmTPkHEYWxBPq).

**Status.** Code, specs, push / install / rollback scripts are built here from the `studio/` export of 2026-11-19
08:39. Both sessions (11-23 tutorial, 11-24 narrator) ran in the cloud with no Studio connection, so nothing is in WIP
yet: no push, no spec run, no playtest. Luau was not compiled here (no Luau tool in this environment); every push
script compiles each source with `loadstring` in Studio before it writes anything and stops if one fails.

**2026-11-24, the user:** "Add to this plan and then post it within the game when studio is open the Narrator prompt
I just gave" (the Narrator Prompt plan: artifact "InkShot Narrator Prompt", files in `reference/narrator_prompt/` on the
Mac, the TextPrompt frame Splatoon UI › NewInkShot `2606:49`, all 26 ★ picks). Added: COACH talks the player through
the tutorial in that box (NarratorView). "Post it within the game" is owed: Studio isn't reachable from a cloud session
(see "To do in Studio").

## What the player gets

A new player's first lobby (after the loading screen and the lobby entrance, 1 s on the lobby screen):
- TUTORIAL PROGRESS slides in top left (nodes 1 GEAR UP, 2 PICK A MODE, 3 YOUR LOADOUT). Before each spotlight,
  **COACH** pops in at the bottom left in the TextPrompt box (portrait with the white / pink rings, the slanted white
  card, Luckiest Guy) and types his line at 30 letters a second, each letter popping from its baseline. The lobby HUD
  steps aside while he talks; a menu stays up under him. Waiting lines show ▶ and go on with a click / tap on the box,
  Enter or pad A; hand-over lines close themselves 0.8 s after they are typed, and the spotlight lands.
- Then everything else is hidden (other screens off; on the lobby HUD only the highlighted button stays), the world
  dims to 58 %, and the highlighted button gets the pulsing cyan → pink ring, ping ripple and tooltip.
- **1 GEAR UP.** COACH: "Hey, welcome to InkShot! I'm Coach. Let's get you ready for your first match." (waits) ·
  "First, your gear. Open your LOADOUT." → LOADOUT. In the Loadout: "This is your loadout: one gun for each slot. Start
  with the ASSAULT RIFLE." (waits, with SKIP TUTORIAL) → the row; "Nice pick! Now your SECONDARY." → the tab; "Grab the
  PISTOL. It's quick when you need it." → the row; "Last one: your UTILITY." → the tab; "Take the GRENADE. Each throw
  costs half your ink." → the row. The starters already read EQUIPPED, so each is done on its click; a gun that needs
  it gets "Now press the button to put it in your loadout." and "EQUIP IT!" / "BUY IT!". Node 1 gets its check.
- **2 PICK A MODE.** "You're geared up! Head back to the lobby." (waits, SKIP) → the X; "Time for your first match.
  Press PLAY!" → PLAY; "Pick any mode. You can try them all later." → all three SELECT A MODE cards; while searching
  the card keeps a quiet ring ("FINDING A MATCH..."). Done when a match is found (saved at once).
- **3 YOUR LOADOUT** (match server). The Loadout Select pops up at the arrival; the tracker comes back with it; COACH in
  the compact card: "Here's the loadout you built. Pick your ASSAULT RIFLE." → its card; then "OPEN SECONDARY",
  "PICK THE PISTOL", "OPEN UTILITY", "PICK THE GRENADE". Then TUTORIAL COMPLETE!, confetti and "You're ready. Go splat
  'em!"; the tracker slides out and every piece of UI comes back.
- **SKIP TUTORIAL** (the narrator plan's D18): a grey reply on COACH's waiting lines after the welcome; the first press
  turns it red "SURE?" (3 s), the second ends the tutorial (TutorialStep 3).

## New scripts (bytes / sum: h = (h*31 + byte) mod 2^32)

| Script | bytes / sum | What |
|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.TutorialController` (attributes `Enabled = true`, `AllowSkip = true`, `Narrator = true`, `PortraitImage = ""`) | 27280 / 3467187116 | The unit: profile → who runs it, a snapshot of the live screens 10 times a second, COACH's lines, focus, hide, save, DevBridge |
| `…TutorialController.TutorialModel` | 14452 / 3786671342 | The rules, pure (who, which step, what to point at, which line to say) |
| `…TutorialController.TutorialView` | 33300 / 4212856746 | The code-built `TutorialScreen` (DisplayOrder 59): tracker, spotlight, rings, tooltip, confetti |
| `…TutorialController.UiHider` | 5727 / 645316398 | Hide everything else / restore what the game wants |
| `…TutorialController.NarratorView` (2026-11-24) | 26839 / 110878421 | The code-built `NarratorScreen` (DisplayOrder 60, the plan's Narrator layer): COACH's TextPrompt box |
| `ServerStorage.Tests.Lobby["TutorialModel.spec"]` | 19194 / 798707004 | 41 cases: rules per step, COACH's lines, contracts (setting, mode cards, Loadout slots, item ids) |
| `ServerStorage.Tests.Lobby["TutorialView.spec"]` | 11834 / 77976568 | 14 cases: tree, node states, clock motion, skip, not-live rules, UiHider |
| `ServerStorage.Tests.Lobby["NarratorView.spec"]` (2026-11-24) | 8974 / 999948308 | 12 cases: typing schedule, letter pop RichText, open / wait / close, hand-over, SKIP → SURE?, next line, devices |

## Edits to existing scripts (exact-string hunks; sums from the 2026-11-19 export)

| Script | export before → after | Hunks |
|---|---|---|
| `…Controllers.LobbyController` | 148224 / 3045770531 → 149106 / 2436317457 | `LobbyController.TutorialHeld()` (+ `or LobbyController.TutorialHeld()` in the join pop-ups' Busy) and `LobbyController.TutorialWeapons()` (the Loadout binder) |
| `ReplicatedStorage.Shared.Config.SettingsConfig` | 9959 / 1553603158 → 10262 / 2760296226 | `TutorialStep = { Kind = "number", Default = 0, Min = 0, Max = 3, Hidden = true }` (the narrator plan's D22 setting, same name) |
| `ReplicatedStorage.Shared.Types.Player` | 11797 / 1990227475 → 11920 / 2599177443 | `PlayerSettings.TutorialStep: number` |
| `ServerStorage.Tests.InputCamera.Settings.spec` | 10166 / 4159151508 → 10258 / 505747017 | `"TutorialStep"` in CONTRACT_KEYS (sorted, after TouchSensitivity) |

The pushes apply the hunks to the LIVE source: each anchor must occur exactly once and the new text must not be there
yet, so edits made in WIP since the export don't block it (the live sums will differ from the export's; the push
prints them). `before/` and `after/` hold the export copies.

## Scripts (in this folder; Edit mode)

| File | bytes / sum | Use |
|---|---|---|
| `install_dry.lua` / `install.lua` | 156786 / 951770174 · 156787 / 2816642235 | Every source embedded: Studio MCP `execute_luau` (or the Command Bar). Dry = every check + compile, no change. |
| `push_dry.lua` / `push.lua` | 9136 / 1896189229 · 9137 / 4079539882 | The house way: new modules fetched from `python3 -m http.server 8897 --bind 127.0.0.1 --directory reference/tutorial/build` (checksum-verified), hunks embedded. |
| `rollback_dry.lua` / `rollback.lua` | 7754 / 3961198126 · 7755 / 816785605 | Hunks back, new modules deleted (refuses a module edited since the push unless `FORCE = true`). |
| `preview_studio.lua` | | After the push: the tracker + a spotlight on a stand-in PLAY in CoreGui (nothing in the place changes); `CLOSE = true` removes it. |
| `tools/build.py` | | Rebuilds all of the above from `code/` and `studio/`: `python3 -I reference/tutorial/build/tools/build.py` |

Every push / install / rollback is all-or-nothing: pass 1 checks and compiles everything, pass 2 writes inside one
ChangeHistory recording ("First-time tutorial"), then reads back.

## To do in Studio (owed: "post it within the game when studio is open")

From a Claude session on the Mac (the Claude desktop app, in the inkshot folder, with Studio open on the WIP place and
its Studio MCP connected), after `git pull` of this branch:
1. `install_dry.lua`, then `install.lua` through `execute_luau` (Edit mode). Expect `match` on every line.
2. Upload the speaker's picture (the TextPrompt frame's `Portrait (Art)` 2606:189; it came from the Mamba What's New copy
   of another game, so swap it before release) and set `TutorialController`'s attribute `PortraitImage` to its
   `rbxassetid://…`. Without it COACH shows a dark disc with a "C".
3. Specs (Edit, `run_tests.lua` of roblox-ui-go-live): `Lobby/TutorialModel`, `Lobby/TutorialView`,
   `Lobby/NarratorView`; neighbours `InputCamera/Settings` (CONTRACT_KEYS), `Menus/SettingsBinding` and
   `Menus/SettingsDesigner` (hidden fields are never rows), `Menus/OnboardingFlag`, `SettingsSystems/NewFields`,
   `Data/Settings`, `Data/ProfileSchema`, `Lobby/` (LobbyController loads), `UIKit/` (screen counts: both guis are
   code-built, not templates).
4. Playtest (Studio's mock store gives a fresh profile = a new player each run):
   - the welcome types after the lobby entrance with the lobby HUD hidden; a click goes on; LOADOUT's line hands over
     and the spotlight lands with LOADOUT alone on the HUD; Update List / bundle card don't pop;
   - Loadout: COACH's line waits at the menu's reveal (not under its wipe), SKIP TUTORIAL → SURE?; Primary row →
     Secondary tab → row → Utility tab → row; node 1 check; X → PLAY → cards; pick → Found;
   - the trip (Studio plays it on one server: step 3 runs wherever the Loadout Select opens once step 2 is done); the
     compact line, the three cards; TUTORIAL COMPLETE + "Go splat 'em!"; every screen back (`DevBridge "State"` →
     `Hider.Screens` empty);
   - `TutorialController.DevBridge`: `"State"`, `"Start"` (forces it, a veteran profile too), `"Reset"` (TutorialStep 0),
     `"SetStep" n`, `"Click"` (presses the highlighted button like the player), `"Press"` (COACH's box), `"Reply" "Skip"`
     (twice), `"Skip"`, `"Complete"`.
5. Things only a real run can confirm:
   - the letter pop as RichText `<font size>` on the newest letters (the untyped rest is laid out invisible, so lines
     don't jump); the CanvasGroup fade of the card; the narrator's place on phones / TV;
   - `InputObject.Position` vs `AbsolutePosition` for the hole's hit test (UiFx `Activated` is the main click signal);
   - the lobby HUD's containers (siblings in a UIListLayout container stay up, dimmed);
   - phone scale and the Roblox top bar (the tracker starts under `GuiService.TopbarInset`).
6. Refresh `studio/` (tools/studio-export) and record the live sums here.

## Rollback

`rollback_dry.lua`, then `rollback.lua`: the four edits go back hunk by hunk and the eight new scripts are deleted.
Without a rollback: `TutorialController.Enabled = false` (the tutorial never starts; a running one ends and puts the UI
back), or `Narrator = false` (the tutorial without COACH; SKIP TUTORIAL then returns under the tracker). The
`TutorialStep` setting can stay (Hidden: no menu row).

## Not done

- Nothing pushed, tested or played in Studio (no Studio from these cloud sessions).
- From the Narrator Prompt plan, not in this build (separate uses of the same box): hints H1–H5, the story line
  (StoryCatalog, StoryService, RequestStoryChoice, schema v17), the narrator plan's own tutorial steps T5 (first-match
  tips) and T6 (TASKS), the typing blips (D19), the ink effects E1–E3 (D20), pad focus rings on replies (M14), the
  portrait flip for a second speaker (M5b), the hint / story queue and cooldowns, and the Figma import of TextPrompt as
  a UiScreens template (the box is code-built from the frame's measurements instead).
- The spotlight stays this plan's (the first video's cyan → pink ring + tooltip), not the narrator plan's portrait-ring
  frame + black arrow (D16 / D17): see PLAN.md N6.
- A real Grenade Launcher item: none exists in the 2026-11-19 code; the user picked the Ink Grenade for Utility. When a
  launcher item is added, change `TutorialModel.Items[3]` (id + row label) and its spec.
- Economy untouched (the user's pick): the starters are owned and equipped, so step 1 asks for clicks, not purchases.
