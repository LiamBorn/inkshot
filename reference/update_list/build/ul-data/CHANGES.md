# Update List build: ul-data (2026-11-11)

Session **ul-data** of the Update List build (`../CONTRACT.md` §3 / §4, `../../PLAN.md` §4b and D3 / D12 / D14 / D15 /
D23). It owns the update data, its model and the seen mark. Studio: WIP (id `6aabb548-…`), edit mode only; no playtest,
no full suite. Checksums are `length / (h*31+byte) mod 2^32` of `.Source`.

## What is live in Studio

| Script | Before | After | Change |
|---|---|---|---|
| NEW `ReplicatedStorage.Shared.Config.UpdateLog` | none | 5046 / 1802532562 | The 10 sample blocks, oldest first (Updates 3, 4, 5); copy, dates and order from `UL.LOG` in `preview/updatelist.js`; Date as "YYYY-MM-DD"; picture ids from CONTRACT §2. The header says how to add an update. Data only, strict, `export type Block`. |
| NEW `ReplicatedStorage.Shared.UpdateLogModel` | none | 10018 / 1654937146 | Pure model, strict Luau: `entries`, `latest`, `pages`, `pageCount`, `isNew`, `problems`, `setSource` / `reset` (CONTRACT §3). |
| `ReplicatedStorage.Shared.Config.SettingsConfig` | 6848 / 3486830765 (= `UpdateList_Rollback.SettingsConfig_before`) | 7480 / 2109582001 | `LastSeenUpdate = { Kind = "number", Default = 0, Min = 0, Max = 1000000, Hidden = true }` after AvatarRig + a header line. |
| `ReplicatedStorage.Shared.Types.Player` | 10188 / 3417441161 (= `UpdateList_Rollback.Player_before`) | 10422 / 2426852021 | `PlayerSettings.LastSeenUpdate: number` after AvatarRig + a header line. |
| NEW `ServerStorage.Tests.UpdateList.UpdateLogModel.spec` (+ the folder `Tests.UpdateList`) | none | 15362 / 2783152109 | The model's spec (below). |
| `ServerStorage.Tests.InputCamera.Settings.spec` | 6828 / 931109799 | 9532 / 2460578314 | `"LastSeenUpdate"` in CONTRACT_KEYS (the PlayerSettings contract, sorted) + a `LastSeenUpdate` block (4 cases, client side). |
| `ServerStorage.Tests.Data.Settings.spec` | 4274 / 2122836022 | 6801 / 2096430174 | A `LastSeenUpdate` block (4 cases, the server's save path). |

Each edit was a checksum-gated exact-string splice. The write happened only when the before-checksum matched and the
spliced result matched the after-checksum computed here (`tools/hunks.py`); every source compiled (`loadstring`) first.
New scripts were created with `multi_edit` and checked by checksum after; the spec was created as `UpdateLogModelSpec`
and renamed.

Files here:
- `code/`: every after-source (`UpdateLog.lua`, `UpdateLogModel.lua`, `UpdateLogModel.spec.lua`, `SettingsConfig.lua`,
  `Player.lua`, `InputCamera.Settings.spec.lua`, `Data.Settings.spec.lua`).
- `before/`: exact before-copies of the four edited scripts + `SettingsController.lua` (read only, unchanged).
- `tools/hunks.py` + `hunks.json`: the hunks and their checksums. `tools/push_specs.lua`: the spec splice as run.
  `tools/samples.json`: the 10 samples extracted from the preview.

## The model (for ul-screen / ul-lobby)

- `entries()`: the valid blocks, newest Update first; blocks of one Update in the order written (D3).
  `Entry = { Update, Name, Description, Image, Date, DateText = "10 Nov 2026", Index }`, where Index = the block's place
  in UpdateLog as written (1 = the first, oldest). Every call returns fresh tables.
- `latest()`: the highest valid Update, 0 with none (the top bar keeps "Soon!", D23).
- `pages(n)` / `pageCount(n)`: n cards a page; an empty log is `{ {} }` / 1, so `#pages(n) == pageCount(n)` always.
  n below 1 or not a number counts as 1; a fraction is rounded down.
- `isNew(entry, lastSeen)`: `entry.Update > lastSeen`; a nil / NaN lastSeen counts as 0.
- `problems()`: one line per skipped block, in written order, e.g. `UpdateLog block 2 "RAIN CLOUD" skipped: Image must be
  "rbxassetid://<the picture's number>" (got "rbxassetid://abc")`. The controller warns them once.
- Validation (a bad block is skipped, never a broken screen): Update a whole number from 1 to 1000000 (the upper bound is
  one rule beyond the contract: LastSeenUpdate's Max, so a bigger Update could never be marked seen and the list would
  open on every join); Name 1-40 characters (UTF-8 count, not only spaces); Description 1-300; Image
  `rbxassetid://<digits>` (not 0); Date a real `YYYY-MM-DD` date, year 2000 or later. Fields outside a block, a list
  that isn't a table, and an UpdateLog that fails to `require` (pcall) are problems too; they never throw.
- Live read-back of the shipped log: 10 entries, newest first WEAPON INSPECT, PARTIES ARE HERE!, SNIPER REBUILT, THIRD
  PERSON | FREE FOR ALL, SPLASH SPECIAL, INK GRENADES | ROCKET LAUNCHER, 36 NEW SKINS, RAIN CLOUD; latest 5;
  pageCount(4) 3, pageCount(3) 4; problems none; DateTexts "10 Nov 2026", "4 Nov 2026", "28 Oct 2026".

## LastSeenUpdate: the exact calls

- Client (from a module directly under `Client.Controllers`: `local SettingsController = require(script.Parent.SettingsController)`):
  - read: `SettingsController:GetValue("LastSeenUpdate")` gives a number.
  - write: `SettingsController:Set("LastSeenUpdate", UpdateLogModel.latest())`. It clamps to 0..1000000, fires
    `SettingsController.Changed("LastSeenUpdate", n)` when the value changes, and throws on a non-number / NaN / inf.
- Save path (unchanged code, live SettingsController 5009 / 1723198352): `Set` marks the key unsent and, once the
  profile has arrived, sends one full `RequestSaveSettings` 1 s after the last change. On the server: Net validator
  `DataService.SettingsSchema.validateRequest` (derived from SettingsConfig: every field optional, numbers finite) ->
  `DataService` `onSaveSettings` -> `SettingsSchema.sanitize` (clamps) -> `profile.Settings`, then
  `DataService.SettingsChanged`. AvatarService listens to SettingsChanged but rebuilds only when the rig differs.
- No schema bump: `ProfileSchema` reconciles `Settings` from SettingsConfig on load (`SettingsSchema.reconcile`), so a
  profile saved before 11-11 loads with 0, and a missing field is filled, not reported as a repair. No new remote.
- Hidden: SettingsLayout / FinalLayout never list it, so no RESET touches it (SettingsConfig's Hidden rule since Chat 27B).
- **Caveat (ul-screen's `ShouldAutoOpen`)**: until the first `PlayerDataSync`, `GetValue` returns the default 0, and
  SettingsController has no public "profile arrived" flag. LoadingController finishes its "Save" step on that same
  PlayerDataSync, so after `LoadingDoneAt` the real value is normally in. A gate on the controller's own
  `Net.Client.On("PlayerDataSync")` flag (as LoadingController does) makes it certain.

## Specs

`Tests.UpdateList.UpdateLogModel.spec` (57 cases) covers:
- the order: newest Update first, written order inside one Update, and Index;
- fresh tables on every call;
- pages for 10 cards: 4 + 4 + 2 and 3 + 3 + 3 + 1; for 8 cards and 1 card;
- an empty log: one page, pageCount 1, latest 0, no problems;
- odd perPage values;
- latest, including a skipped block that never counts;
- isNew against LastSeenUpdate;
- 39 validation cases, one per rule: each skips the bad block, keeps the two good ones and leaves exactly one problem line
  naming block 2 and the field. The rules cover Update 0 / -1 / 2.5 / "5" / NaN / inf / 1000001 / missing; Name missing /
  "" / spaces / 41 chars / 41 accented / number / bad UTF-8; Description missing / "" / 301; Image missing / no prefix /
  no digits / letters / trailing space / web link / id 0 / the plan's placeholder; Date missing / words / no zeros /
  2-digit year / month 13 / month 0 / day 0 / 31 Nov / 29 Feb 2026 / 29 Feb 2100 / 1999 / number;
- blocks right at the limits;
- several problems on one line;
- several bad blocks in order;
- a non-list log, and a field outside any block;
- DateText, including every month;
- the shipped UpdateLog: no problems, and latest = its highest Update;
- reset after setSource.

It checks only generic rules on the shipped log, so the spec keeps passing when the user replaces the sample blocks.

Runs (Edit mode, filtered, `Roots` limited so only those folders' specs load, under `.studio_lock`, 17:30):

| Run | Result |
|---|---|
| Roots `Tests.UpdateList` (UpdateLogModel.spec) | TESTS PASSED: 57 passed, 0 failed, 0 skipped |
| Roots `InputCamera` + `Data`, filter `Settings` (InputCamera/Settings, AimSettings, Data/Settings, NetValidators' RequestSaveSettings cases, ...) | 51 passed, 0 failed |
| the same roots, filter `LastSeenUpdate` (the 8 new cases) | 8 passed, 0 failed |
| Roots `Menus`, filter `SettingsBinding` ("every SettingsConfig field exactly once, hidden never") | 17 passed, 0 failed |
| Roots `Menus`, filter `SettingsDesigner` (one row per option, hidden none) | 10 passed, 0 failed |
| Roots `Menus`, filter `OnboardingFlag` (the other hidden setting) | 4 passed, 0 failed |
| Roots `SettingsSystems`, filter `NewFields` (full-save validator) | 7 passed, 0 failed |
| Roots `Data`, filter `ProfileSchema` (new profiles' Settings = defaults) | 24 passed, 0 failed |

Not run (the lead's full suite covers them): Menus/MenusSmoke (its Settings screen loop skips Hidden fields like
SettingsBinding's), SettingsFinal / FinalRows (FinalLayout lists explicit keys only).

Timeline: SettingsConfig, Types.Player, UpdateLog and UpdateLogModel were pushed 17:11-17:13. The weapon-inspect
session's playtest (its `.playtest_lock`) held Play from 17:13 to 17:22, and the spec pushes and runs waited for it. An
interim report went to the lead at ~17:20 so ul-screen / ul-lobby could start on the live modules.

## Rollback

- `SettingsConfig` / `Types.Player`: `ServerStorage.UpdateList_Rollback.SettingsConfig_before` / `Player_before` (the
  lead's snapshots, equal to `before/`). Restoring them removes the setting; saved profiles keep the extra field
  harmlessly (`reconcile` drops unknown fields).
- The two settings specs: `before/InputCamera.Settings.spec.lua`, `before/Data.Settings.spec.lua` (exact; restore
  together with SettingsConfig, since the new cases need the field).
- New scripts: delete `Shared.Config.UpdateLog`, `Shared.UpdateLogModel`, `Tests.UpdateList.UpdateLogModel.spec`
  (only after ul-screen / ul-lobby stop requiring them).
