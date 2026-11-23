# First-time tutorial — CHANGES (2026-11-23; WIP place 116196356143708; NOT pushed, NOT published)

Plan and decisions: `../PLAN.md`. Browser preview of the look and motion: `../preview/index.html`.

**Status.** Code, specs, push / install / rollback scripts are built here from the `studio/` export of 2026-11-19
08:39. This session ran in the cloud with no Studio connection, so nothing is in WIP yet: no push, no spec run, no
playtest. Luau was not compiled here (no Luau tool in this environment); every push script compiles each source with
`loadstring` in Studio before it writes anything and stops if one fails.

## What the player gets

A new player's first lobby (after the loading screen and the lobby entrance, 1 s on the lobby screen):
- Everything else is hidden (other screens off; on the lobby HUD only the highlighted button stays), the world dims to
  58 %, and TUTORIAL PROGRESS slides in top left: nodes 1 GEAR UP, 2 PICK A MODE, 3 YOUR LOADOUT.
- **1 GEAR UP.** LOADOUT glows ("OPEN YOUR LOADOUT"). In the Loadout: "SELECT THE ASSAULT RIFLE" on its row; then
  "OPEN SECONDARY" (the slot tab), "SELECT THE PISTOL"; "OPEN UTILITY", "SELECT THE GRENADE". The starters already read
  EQUIPPED, so each is done on its click; a gun that needs it gets "EQUIP IT!" / "BUY IT!" on the action button.
  Node 1 gets its check.
- **2 PICK A MODE.** "BACK TO THE LOBBY" on the Loadout's X, "PRESS PLAY", then all three SELECT A MODE cards in one
  spotlight ("PICK A MODE"); while searching the card keeps a quiet ring ("FINDING A MATCH..."). Done when a match is
  found (saved at once: the teleport leaves 3 s later).
- **3 YOUR LOADOUT** (match server). The Loadout Select pops up at the arrival; the tracker comes back with it:
  "PICK THE ASSAULT RIFLE" on its card, "OPEN SECONDARY", "PICK THE PISTOL", "OPEN UTILITY", "PICK THE GRENADE".
  Then TUTORIAL COMPLETE!, confetti, the tracker slides out and every piece of UI comes back.
- Click targets: the highlighted button works as always (its own hover / press / sound); clicks outside the hole do
  nothing. Gamepad: the highlighted button gets the selection.

## New scripts (bytes / sum: h = (h*31 + byte) mod 2^32)

| Script | bytes / sum | What |
|---|---|---|
| `StarterPlayer.StarterPlayerScripts.Client.Controllers.TutorialController` (attributes `Enabled = true`, `AllowSkip = true`) | 21714 / 3025644774 | The unit: profile → who runs it, snapshot of the live screens 10 times a second, focus, hide, save, DevBridge |
| `…TutorialController.TutorialModel` | 11397 / 2683751642 | The rules, pure (who, which step, what to point at) |
| `…TutorialController.TutorialView` | 33281 / 861642939 | The code-built `TutorialScreen`: tracker, spotlight, rings, tooltip, confetti |
| `…TutorialController.UiHider` | 5675 / 1314507371 | Hide everything else / restore what the game wants |
| `ServerStorage.Tests.Lobby["TutorialModel.spec"]` | 16341 / 4110398860 | 35 cases: rules per step + contracts (setting, mode cards, Loadout slots, item ids) |
| `ServerStorage.Tests.Lobby["TutorialView.spec"]` | 11807 / 1059376043 | 14 cases: tree, node states, clock motion, skip, not-live rules, UiHider |

## Edits to existing scripts (exact-string hunks; sums from the 2026-11-19 export)

| Script | export before → after | Hunks |
|---|---|---|
| `…Controllers.LobbyController` | 148224 / 3045770531 → 149106 / 2436317457 | `LobbyController.TutorialHeld()` (+ `or LobbyController.TutorialHeld()` in the join pop-ups' Busy) and `LobbyController.TutorialWeapons()` (the Loadout binder) |
| `ReplicatedStorage.Shared.Config.SettingsConfig` | 9959 / 1553603158 → 10262 / 2760296226 | `TutorialStep = { Kind = "number", Default = 0, Min = 0, Max = 3, Hidden = true }` |
| `ReplicatedStorage.Shared.Types.Player` | 11797 / 1990227475 → 11920 / 2599177443 | `PlayerSettings.TutorialStep: number` |
| `ServerStorage.Tests.InputCamera.Settings.spec` | 10166 / 4159151508 → 10258 / 505747017 | `"TutorialStep"` in CONTRACT_KEYS (sorted, after TouchSensitivity) |

The pushes apply the hunks to the LIVE source: each anchor must occur exactly once and the new text must not be there
yet, so edits made in WIP since the export don't block it (the live sums will differ from the export's; the push
prints them). `before/` and `after/` hold the export copies.

## Scripts (in this folder; Edit mode)

| File | bytes / sum | Use |
|---|---|---|
| `install_dry.lua` / `install.lua` | 108963 / 1772898701 · 108964 / 2172812946 | Every source embedded: Studio MCP `execute_luau`, or paste into the Command Bar. Dry = every check + compile, no change. |
| `push_dry.lua` / `push.lua` | 8732 / 2585741652 · 8733 / 1319081391 | The house way: new modules fetched from `python3 -m http.server 8897 --bind 127.0.0.1 --directory reference/tutorial/build` (checksum-verified), hunks embedded. |
| `rollback_dry.lua` / `rollback.lua` | 7350 / 3343318677 · 7351 / 3764341642 | Hunks back, new modules deleted (refuses a module edited since the push unless `FORCE = true`). |
| `preview_studio.lua` | | After the push: the tracker + a spotlight on a stand-in PLAY in CoreGui (nothing in the place changes); `CLOSE = true` removes it. |
| `tools/build.py` | | Rebuilds all of the above from `code/` and `studio/`: `python3 -I reference/tutorial/build/tools/build.py` |

Every push / install / rollback is all-or-nothing: pass 1 checks and compiles everything, pass 2 writes inside one
ChangeHistory recording ("First-time tutorial"), then reads back.

## To do in Studio (owed)

1. `install_dry.lua` (or `push_dry.lua`), then `install.lua` (or `push.lua`). Expect `match` on every line.
2. Specs (Edit, `run_tests.lua` of roblox-ui-go-live): `Lobby/TutorialModel`, `Lobby/TutorialView`;
   neighbours `InputCamera/Settings` (CONTRACT_KEYS), `Menus/SettingsBinding` and `Menus/SettingsDesigner` (hidden
   fields are never rows), `Menus/OnboardingFlag`, `SettingsSystems/NewFields`, `Data/Settings`, `Data/ProfileSchema`,
   `Lobby/` (LobbyController loads), `UIKit/` (screen counts: the tutorial gui is code-built, not a template).
3. Playtest (Studio's mock store gives a fresh profile = a new player each run):
   - the tracker slides in after the lobby entrance; LOADOUT alone on the HUD; Update List / bundle card don't pop;
   - Loadout: Primary row → Secondary tab → row → Utility tab → row; node 1 check; X → PLAY → cards; pick → Found;
   - the trip (Studio plays it on one server: step 3 runs wherever the Loadout Select opens once step 2 is done);
     the three cards; TUTORIAL COMPLETE; every screen back (`DevBridge "State"` → `Hider.Screens` empty);
   - `TutorialController.DevBridge`: `"State"`, `"Start"` (forces it, a veteran profile too), `"Reset"` (TutorialStep 0),
     `"SetStep" n`, `"Click"` (presses the highlighted button like the player), `"Skip"`, `"Complete"`.
4. Things only a real run can confirm:
   - `InputObject.Position` vs `AbsolutePosition` for the hole's hit test (the UiFx `Activated` of the target and its
     inner buttons is the main click signal; the hit test is the fallback);
   - the lobby HUD's containers (siblings in a UIListLayout container stay up, dimmed: hiding them would move the target);
   - the tracker over screen headings top left (the Loadout's heading sits there: dimmed under it, like the video);
   - phone scale (the view scales by screen height, 0.55–1.4) and the Roblox top bar (the tracker starts under
     `GuiService.TopbarInset`).
5. Refresh `studio/` (tools/studio-export) and record the live sums here.

## Rollback

`rollback_dry.lua`, then `rollback.lua`: the four edits go back hunk by hunk and the six new scripts are deleted.
Without a rollback: set `TutorialController`'s attribute `Enabled = false` (the tutorial never starts; a running one
ends and puts the UI back). The `TutorialStep` setting can stay (Hidden: no menu row).

## Not done

- Nothing pushed, tested or played in Studio (no Studio from this cloud session).
- A real Grenade Launcher item: none exists in the 2026-11-19 code; the user picked the Ink Grenade for Utility. When a
  launcher item is added, change `TutorialModel.Items[3]` (id + row label) and its spec.
- Economy untouched (the user's pick): the starters are owned and equipped, so step 1 asks for clicks, not purchases.
