# What the Gamemode Selector swap does to today's specs (gs-specs, 2026-11-13 ~22:00Z)

**The swap** (CONTRACT §4, the lead's job): `StarterGui.UI.GamemodesScreen` becomes the selector template
(Version / Design `"GamemodeSelector"`, no `Minimal` child, no InkShot `Screen.Arcade` / `Screen.Competitive`); today's
gui (Version `"InkShotGamemodes"`: the InkShot board `Screen` + the Lobby Minimal frame `Minimal` + `Scaler`) is parked
as `StarterGui.UI.Drafts.GamemodesScreen_Minimal` (the rollback).

**How this was checked.** Every module under `ServerStorage.Tests` (797 at 21:30Z) was scanned live in Studio for
`GamemodesScreen`, `GamemodesController`, `GamemodesMinimal`, `GamemodesModel`, `"Gamemodes"`, `GamemodesSelector`,
`showsMinimal` and `LobbyStyle`. Each spec that matched was read in full from a copy whose checksum equals the live one:
`reference/audit_cleanup/audit-hud-ui/dead_specs/autosave10/` and `reference/audit_cleanup/audit-lobby-ui/after/`, plus a
live read of `Audit.Lobby.ModularReads.spec`.
Nothing was edited: the two Gamemodes specs belong to the audit's lobby session ("Audit fixes: lobby, party, shop UI"),
which is changing them for Remove Ranked. The hunks below anchor on the gui-finder functions only, which Remove Ranked
does not touch, so they apply before or after those edits.

## Summary

| Spec (live bytes / checksum, 21:30Z) | After the swap | Change |
|---|---|---|
| `Lobby/GamemodesMinimal.spec` (33,572 / 1239695572) | **BREAKS.** Its `baseGui()` takes `UI.GamemodesScreen` whatever its Version. After the swap that is the selector: the rig clones the selector gui and copies a Minimal frame into it from `Drafts.LobbyMinimal.GamemodesScreen.Minimal` (or builds one). The dispatcher then binds the selector by Version, so `Inspect().Design` is "GamemodeSelector" and the ~14 controller tests fail on `view().Selected`, `Body`, `Rows` and so on. With the opposite hunk order they would test the Minimal binder on a selector gui with a Minimal frame copied in. Neither tests the real rollback | **Hunk B**: find the parked `Drafts.GamemodesScreen_Minimal` once UI.GamemodesScreen is the selector |
| `Lobby/GamemodesScreen.spec` (28,603 / 1600430867) | **SKIPS** (all 25). `template()` takes only `UI.GamemodesScreen` with Version "InkShotGamemodes". The InkShot binder (`GamemodesController.GamemodesScreen`, the rollback under `Style = "Current"` / `LobbyStyle = "Current"`) loses all its coverage, silently | **Hunk A**: fall back to the parked `Drafts.GamemodesScreen_Minimal` (same Version, same `Screen`, same Scaler 4,123 / 4277262801) |
| `UIKit/UiScreens.spec` (18,763 / 3053079892) | passes **if** the template keeps `DesignWidth` / `DesignHeight` as numbers ("authored templates": every Keys.UiScreens screen is a ScreenGui with a design size; "clone script-free and complete" holds for any tree). The 27 names and DisplayOrders are unchanged | none (GamemodeSelector.spec checks the two attributes) |
| `UIKit/Contracts.spec` (25,510 / 2367758726), `Core/Contracts.spec` (5,496 / 2405543746) | pass: `Keys.UiScreens` still has 27 names, `GamemodesScreen` among them | none |
| `UIKit/OpenWipe.spec` (12,761 / 1215414067) | passes: `ScreenPolicy.rule("GamemodesScreen").OpenWipe == true` is unchanged; the selector actually gets the wipe now because it has no `Minimal` child (D21) | none |
| `Loading/TeleportScreen.spec` (13,542 / 1965308286) | passes: it uses `GamemodesScreen = 45` through its own fakes, never the template | none |
| `Lobby/LobbyFlow.spec` (25,298 / 3536972346) | passes with the lead's D22 hunk (the lead ran 20 / 0 at ~21:55Z). No case opens Party from Gamemodes; "Update List → Party = { Lobby, Party }" is untouched | none (D22 is covered in GamemodeSelectorFlow.spec) |
| `Lobby/LobbyHudPolished.spec` (70,436 / 1212131092), `Lobby/LobbyHudNew.spec` (26,562 / 4096794575), `Social/PartyClientR2.spec` (18,561 / 2024735223) | pass: PLAY / the hotbar tab call `actions.Open("Gamemodes")` / `Has("Gamemodes")` through fakes; the leader-only bubble is HudPolished's | none |
| `Audit/Lobby/ModularReads.spec` (8,523), `Audit/Lobby/PartyCards.spec` (6,164 / 1637382603) | pass: ModularReads reads `GamemodesModel.Minimal.Modes` vs QueueConfig (the model stays); PartyCards never touches Gamemodes | none |
| `UIKit/Integration/UiTemplatesLive.spec` (live servers only) | passes: it checks that the `Keys.UiScreens` names moved to `ReplicatedStorage.UITemplates`, and that Drafts goes to `ServerStorage.UITemplateDrafts` | none |
| Other `LobbyStyle` / `showsMinimal` hits (Inventory*, PassScreen, Weapons*, SoonMinimal, MissionsRouting) | they concern their own screens' Minimal frames, not GamemodesScreen | none |

## Hunk A: `ServerStorage.Tests.Lobby["GamemodesScreen.spec"]`, `template()` (live 28,603 / 1600430867, lines 67-73)

Old (exact; it must match once):
```lua
	local live = ui:FindFirstChild("GamemodesScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "InkShotGamemodes" then
		return live
	end
	-- (2026-11-13, audit dead specs) no draft fallback: Drafts.GamemodesScreen_V2 went live in the 10-19 swap and no
	-- script parks the screen under that name again (Drafts.GamemodesScreen_PreMatchmaking is the older design)
	return nil
```
New:
```lua
	local live = ui:FindFirstChild("GamemodesScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") == "InkShotGamemodes" then
		return live
	end
	-- (2026-11-13, Gamemode Selector swap; reference/gamemode_selector/build/specs/SWAP_IMPACT.md) the selector is live:
	-- today's gui (the InkShot board + the Minimal frame) is parked as Drafts.GamemodesScreen_Minimal, the rollback
	local drafts = ui:FindFirstChild("Drafts")
	local parked = if drafts ~= nil then drafts:FindFirstChild("GamemodesScreen_Minimal") else nil
	if parked ~= nil and parked:IsA("ScreenGui") and parked:GetAttribute("Version") == "InkShotGamemodes" then
		return parked
	end
	-- (2026-11-13, audit dead specs) no other draft fallback: Drafts.GamemodesScreen_V2 went live in the 10-19 swap and no
	-- script parks the screen under that name again (Drafts.GamemodesScreen_PreMatchmaking is the older design)
	return nil
```
Why it still passes on the parked copy: the template tests read the same gui (Version, Figma "962:26 Gamemodes", 1920 ×
1080, Matchmaking, Enabled false, insets, Scaler 4,123 / 4277262801, 8 cards, the CTF art, BackBtn, Party.Invite1-3,
SearchChips, anchors). The rig clones it and drops `Minimal` as it does today. The dispatcher sees Version
"InkShotGamemodes" with no `Minimal`, so it binds the InkShot binder exactly as before, whichever order the
lead's Version check sits in. The "template untouched" test reads the same parked gui. (Remove Ranked changes
the RankedCard expectations in this file. That is independent of this hunk.)

## Hunk B: `ServerStorage.Tests.Lobby["GamemodesMinimal.spec"]`, `baseGui()` and `frameSource()` (live 33,572 / 1239695572, lines 71-77 and 86-90)

B1. Old (exact, once):
```lua
	local live = ui:FindFirstChild("GamemodesScreen")
	if live ~= nil and live:IsA("ScreenGui") then
		return live
	end
	-- (2026-11-13, audit dead specs) no draft fallback: Drafts.GamemodesScreen_V2 went live in the 10-19 swap and no
	-- script parks the screen under that name again
	return nil
```
New:
```lua
	local live = ui:FindFirstChild("GamemodesScreen")
	if live ~= nil and live:IsA("ScreenGui") and live:GetAttribute("Version") ~= "GamemodeSelector" then
		return live
	end
	-- (2026-11-13, Gamemode Selector swap; reference/gamemode_selector/build/specs/SWAP_IMPACT.md) the selector is live:
	-- today's gui (the InkShot board + the Minimal frame) is parked as Drafts.GamemodesScreen_Minimal, the rollback
	local drafts = ui:FindFirstChild("Drafts")
	local parked = if drafts ~= nil then drafts:FindFirstChild("GamemodesScreen_Minimal") else nil
	if parked ~= nil and parked:IsA("ScreenGui") then
		return parked
	end
	-- (2026-11-13, audit dead specs) no other draft fallback: Drafts.GamemodesScreen_V2 went live in the 10-19 swap and no
	-- script parks the screen under that name again
	return nil
```
B2. Old (exact, once):
```lua
	local live = find(ui, "GamemodesScreen.Minimal")
	if live ~= nil then
		return live
	end
	return find(ui, "Drafts.LobbyMinimal.GamemodesScreen.Minimal")
```
New:
```lua
	local live = find(ui, "GamemodesScreen.Minimal")
	if live ~= nil then
		return live
	end
	-- (2026-11-13, Gamemode Selector swap) the parked rollback's own frame
	local parked = find(ui, "Drafts.GamemodesScreen_Minimal.Minimal")
	if parked ~= nil then
		return parked
	end
	return find(ui, "Drafts.LobbyMinimal.GamemodesScreen.Minimal")
```
Why it passes: `baseGui()` is the parked gui (Version "InkShotGamemodes", with its own `Minimal`). The rig clones it.
`useMinimal` holds (a Minimal child, no `Style = "Current"`, `env.Minimal()` true), so GamemodesMinimal binds as today. The
`Style = "Current"` and `Minimal() = false` cases go to the InkShot binder as today. "leaves the gui as it was" reads
`frameSource()` = the parked Minimal frame (Visible false in the template). The HideUnder (G6) tests never read the gui.
Before the swap both hunks are no-ops: `UI.GamemodesScreen` is still "InkShotGamemodes" and is returned first.

## Order and who applies it

The audit's lobby session owns both specs and is editing them now for Remove Ranked, so I don't push either hunk. The lead
sends them to that session, or applies them after its edits, in the same window as the swap, with the usual
single-match `string.find(src, old, 1, true)` replace and checksums (rule 1 and 2 of `reference/audit_cleanup/CONTRACT.md`).
Then run `Lobby/GamemodesScreen`, `Lobby/GamemodesMinimal` and `Lobby/GamemodeSelector`.

## Not specs, but the same swap (for the lead's list)

- `GamemodesController.TemplateName = "GamemodesScreen_V2"` (the Studio "Mount" DevBridge): no Drafts copy has that
  name, so `findTemplate()` falls back to `UI.GamemodesScreen`, which is the selector after the swap. Harmless.
- Playtest recipe: `GamemodesController.DevBridge:Invoke("Press", "TeamDeathmatchCard")` works again with the selector
  binder. The Minimal binder needed `"Row_TeamDeathmatchCard"`.
- In a live server, UiTemplateService moves `StarterGui.UI.Drafts` to `ServerStorage.UITemplateDrafts`. The specs that look
  in `StarterGui.UI.Drafts` (this file's hunks, GamemodeSelector*.spec) are Edit-mode specs; in Play they skip.

## Proposed after-copies (today's live files + the hunks; each old text matched exactly once)

`proposed/GamemodesScreen.spec.after.lua` 29,111 / 3038664785 (from 28,603 / 1600430867) and
`proposed/GamemodesMinimal.spec.after.lua` 34,262 / 2283057504 (from 33,572 / 1239695572). After the audit's Remove
Ranked edits these checksums no longer hold, but the hunks still apply (they anchor on the finder functions only).
