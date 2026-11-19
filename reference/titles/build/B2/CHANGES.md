# Titles build, helper B2 (placement), 2026-10-12

CONTRACT.md §1 area B2, §3 (the TitleRender interface used), §5 (placement). WIP place, Edit mode.
Checksum = (h*31+byte) mod 2^32 over the script's Source bytes.

Local http server: port **18863** (8863, the assigned port, was already held by an unrelated
`python -m http.server 8863` serving `reference/skin_crates/preview`, started 12:45; left alone).

## New scripts (StarterPlayer.StarterPlayerScripts.Client.Controllers)

| Script | Local copy | Checksum |
|---|---|---|
| TitleController (Loader unit, deps CharacterVisualController) | src/TitleController.lua | see "Final checksums" |
| TitleController.TitleMount (one render on a Row cell / an Overhead billboard; <= 30 Hz draws) | src/TitleMount.lua | " |
| TitleController.OverheadTitles (match billboards, hiding rules, LOD) | src/OverheadTitles.lua | " |
| TitleController.RowTitles (the TAB board's mounts) | src/RowTitles.lua | " |
| TitleController.LobbyTitle (pedestal + every walker on the walkable plate) | src/LobbyTitle.lua | " |

## Hooks in existing scripts (multi_edit, exact hunks in hunks/hunks.json, generator hunks/make_hunks.py)

| Script | Before | After | What |
|---|---|---|---|
| UIController.MatchHud.Store | 3124108238 (before/Store.lua) | 4245949649 (after/Store.lua) | `TITLE_ID` (Keys.CombatantAttributes.TitleId or "TitleId"); Combatant.TitleId ("" = none); `apply` branch; ROSTER_FIELDS[TITLE_ID] (the board rebuilds on a title change) |
| UIController.MatchHud.Screens.LeaderboardScreen | 3461119706 (before/) | 1704969727 (after/) | `rowTitles()` (lazy, guarded require of TitleController:RowBoard()); field `_titles`; `_rebuild` -> `Restyle(row.Id, frame, entry.TitleId, row.Name, ink)` after the highlight code; `Prune(usedRows)`; `Step` -> `SetShown(shown)`; `Reset` -> `Clear()`; `Destroy` -> board `Destroy()`; `Inspect().Titles` |
| LobbyController.LobbyView | 1029617497 (before/) | 2274345734 (after/) | View type `GetAvatar`; module `LobbyView.current()` (set in Start, cleared in Stop); `view:GetAvatar()` -> { Puppet, Form ("Squid" while loading), Ink } or nil (hidden / suspended / stopped) |

MatchHud itself is unchanged: it already calls `board:Step(shown)` every RenderStepped.
No `_entry` change was needed: Restyle is keyed by row id and remounts when a row's frame is new.

## Behaviour

- **Overhead (match):** one pooled BillboardGui per titled record (`PlayerGui.Titles.Title<id>`), adorned to
  CharacterVisualController:GetAttachment(id, "HeadTop") / "SquidTop" in squid form, StudsOffsetWorldSpace (0, 1.05, 0),
  SizeOffset (0, 0.5), Size = TitleRender.Bounds x 32 px (Standard 320x140 / Showcase 440x220 fallback),
  AlwaysOnTop false, MaxDistance 120. Hidden: self, splatted (intro replays on respawn), enemy Submerged, no puppet
  anchor (incl. match-end SetLiveHidden), and every match title while a lobby view runs.
  LOD pass at 10 Hz: Full = nearest 6 Standard / 3 Showcase on screen within 60 studs (+4 hysteresis), Lite to 120,
  Off otherwise; SavedQualityLevel 1-3: no Full. Rig anchors (Render:SetWorld) only for Full kid-form titles.
  Holo Foil camera turn: Render:SetCam(atan2 of the camera around the wearer's head / pi).
- **Rows:** a `TitleRow` Frame (anchor 0,0.5 on the cell's left edge, UIScale "Fit": cell height / 40, shrunk to the
  cell width once Render.Ready) in Row.Bar.Player; Text/Shadow get Visible=false (restored on unmount).
  Size 27 at the 40 px design height. Drawn only while the board shows; t keeps counting only while shown.
  Rows sweep SetCam (0.15/s, back and forth).
- **Lobby (coordinator update 2026-10-12):** view = LobbyWalk.current() or LobbyView.current() (LobbyWalk found
  lazily with FindFirstChild + pcall). Walk mode: a title over every walker from view:GetWalkers() whose player has a
  TitleId attribute (Players:GetPlayerByUserId; the local walker only while view:GetAvatar() is non-nil), polled at
  4 Hz, same LOD rules. Pedestal: your own title over GetAvatar()'s puppet. The peer's plain name tag already hides
  for players with a TitleId.
- One RenderStepped connection (TitleController:Step) drives overhead, lobby and every mounted handle; each render
  draws at <= 30 Hz.

## Specs (ServerStorage.Tests.Titles)

- `Support.PlacementFakes` (stub TitleRender, fake records / puppets / camera) — src/spec/PlacementFakes.lua
- `Controller.spec` — src/spec/Controller.spec.lua
- `Overhead.spec` — src/spec/Overhead.spec.lua
- `Rows.spec` — src/spec/Rows.spec.lua

## Final checksums (live = local copy)

| Script | Checksum | Local copy |
|---|---|---|
| Client.Controllers.TitleController | 3146628421 | src/TitleController.lua |
| TitleController.TitleMount | 3950209353 | src/TitleMount.lua |
| TitleController.OverheadTitles | 1850660683 | src/OverheadTitles.lua |
| TitleController.RowTitles | 3496041937 | src/RowTitles.lua |
| TitleController.LobbyTitle | 3260824201 | src/LobbyTitle.lua |
| MatchHud.Store | 3124108238 -> 4245949649 | before/ , after/ |
| MatchHud.Screens.LeaderboardScreen | 3461119706 -> 1704969727 | before/ , after/ |
| LobbyController.LobbyView | 1029617497 -> 2274345734 | before/ , after/ |
| Tests.Titles.Support.PlacementFakes | 1626324856 | src/spec/PlacementFakes.lua |
| Tests.Titles.Controller.spec | 1226966222 | src/spec/Controller.spec.lua |
| Tests.Titles.Overhead.spec | 3308714487 | src/spec/Overhead.spec.lua |
| Tests.Titles.Rows.spec | 444940546 | src/spec/Rows.spec.lua |

## Spec results (Edit mode, filtered)

- Titles/Controller 7/7, Titles/Overhead 9/9, Titles/Rows 4/4.
- Existing: Hud/Leaderboard 12/12, Hud/HudData 12/12, Lobby/AvatarTurn 7/7, Avatars/OwnAvatar 7/7.
- With B1's live TitleRender (Edit-mode check, preview removed): Row mounts for FrostGlint / GoldVolt / FreshInk /
  Developer (fallback look) all Ready, left-aligned at their laid-out widths (125-141 px at Size 27, cell 230x40),
  Fit 1.01; an Overhead mount of GoldVolt sized 320x140 from TitleRender.Bounds; Stop left no TitleRow behind.
- Render-off rule added after reading B1's code: when an overhead billboard turns off, the render gets one
  Step(t, 0, "Off") so it hides and drops its 3-D Rig (Rigs live in the world, not under the billboard).

## Live checks still owed (coordinator, in a playtest)

See the B2 report: overhead in a bot round (teammate/enemy/ink/splat/respawn), TAB rows, lobby walk + pedestal,
LOD with many titles, Graphics 1-3, Holo Foil cam, match-end hide.
