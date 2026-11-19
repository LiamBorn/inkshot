# Coordinator changes (titles build, 2026-10-12)

| Script | Before → After | Change |
|---|---|---|
| `ReplicatedStorage.Shared.Config.TitleTextures` (new) | – → 2295980941 | 26 texture ids (build/art) |
| `AdminService.Commands.resetdata` | 2751345560 → 3195053156 | after SyncUnlocks: `ctx.Services.TitleService:Refresh(player)` (pcall), header note |
| `Shared.Admin.ArgTypes.Item` | 1374285413 → 3150265380 | `grantable`: Cosmetic with Slot "Title" → false, "Titles use the title command" (so `give` can't hand out Developer) |

Specs: Admin/ 377 passed, 0 failed, 1 skipped.

## Live check (playtest, 2026-10-12 ~18:45 UTC)
- Boot: server 36 units (TitleService), client 26 (TitleController), no title warnings/errors.
- Lobby walk: Developer title over the local walker (Full LOD, HeadTop). `livecheck/lobby_developer.jpg`.
- Bot round: bots given titles through TitleService:SetBotTitle (temp server Script, removed). Overhead rules seen in
  TitleController State: Self / Submerged / Splatted / Far / OffScreen hide, Full within 60 studs, Lite beyond.
- TAB: every titled row shows its title (Set 1 and Set 2). `livecheck/tab_set1.jpg`, `tab_set2.jpg`.
- Bug found: the Developer row badge was clipped (Render.Width = name only). Fixed:

| Script | Before → After | Change |
|---|---|---|
| `Client.UI.Titles.TitleRender` | 80174023 → 2760056980 | syncSize adds an optional look `ExtraWidth(size)` to Width |
| `Client.UI.Titles.Looks.Developer` | 1291936925 → 1856134381 | `ExtraWidth` = badge width + gap |

Edit-mode row check after the fix: cell x 400..630, badge x 401..460 (inside). Titles/ specs 81 passed, 0 failed.
Full suite before the fix: 4826 passed, 1 failed (Maps/TidewaterPlaza TestingMap, pre-existing), 92 skipped.

## Height change (user, 2026-10-12: "right above the player's head", reference image)
| Script | Before → After | Change |
|---|---|---|
| `TitleController.TitleMount` | 3950209353 → 1651870940 | Lift 1.05 → 0.15; new NameRise 22 px; SizeOffset = NameRise / box height (box centred on the name); SetAdornee sets StudsOffsetWorldSpace = Lift − (HeadTop's height above the head part's top), so titles hang from the head itself, not the hat-clearance point |
| `Looks.Inferno` | → 1615812542 | RIG_LIFT 1.05 → 0.45 |
| `Tests.Titles.Controller.spec`, `Overhead.spec` | updated | offsets computed from the adornee |

Measured in a lobby playtest at 14.6 studs: gap between head top and the name's bottom 212 px (old) → 16 px (new).
Titles/ 81 passed. Enemy health bars stay at HeadTop + 0.55, now above the title.

## Zoom-pinned + higher (user, 2026-10-12: "move it up more" + "stay in 1 spot when zooming")
| Script | After | Change |
|---|---|---|
| `TitleController.TitleMount` | 330073661 | Overhead billboard sized in STUDS (box px / PxPerStud 45) instead of px; Body frame = box px, centred, with a `Zoom` UIScale = billboard AbsoluteSize.Y / box.Y set every Step; Lift 0.15 → 0.65 studs above the head part's top; header updated |
| `Looks.Inferno` | 3671042679 | RIG_LIFT -0.15 (embers at about the name's centre) |
| `Tests.Titles.Controller.spec` / `Overhead.spec` | 3176687340 / 2612685124 | studs Size, SizeOffset = 22/(Size.Y.Scale*45), Lift 0.65 |

Lobby playtest, camera 8 / 15 / 30 studs from the head: gap head-top → name-bottom = 0.72 / 0.73 / 0.73 head heights
(constant = pinned; it was ~0.24 before). Titles/ 81 passed.
