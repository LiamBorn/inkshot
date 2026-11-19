# Live-check helper changes (admin panel, 2026-10-08)

Studio-only edits; re-apply from these copies if InkSync/Rojo overwrites them. Pre-change copies are in `original/`.

| Script | Before | After | Change |
|---|---|---|---|
| `AdminService.Commands.endround` | 2675126968 | 2801702359 | `rankedGuard`: refuses a ranked round (settings `Ranked`, or `RankedService:GetActiveMatch()`); fails closed |
| `AdminService.Commands.time` | 871136528 | 3297215364 | same guard |
| `AdminService.Commands.startround` | 863574698 | 1107081599 | same guard (voiding a ranked round would spare its losers) |
| `AdminService.Commands.clearink` | 3363768560 | 4224168455 | same guard (ranked Turf War) |
| `AdminService.Commands.bots` | 3563468188 | 3473292408 | same guard |
| `Tests.Admin["MatchCommands.spec"]` | 1803163346 | 1147182842 | 6 ranked tests (38 pass) |
| `Client.Controllers.AdminController` | 3035667127 | 2697078612 | `\` opens even when gameProcessed, unless another TextBox has focus (Roblox binds "EnableKeyboardUINavigation" to `\`) |
| `Tests.Admin["AdminController.spec"]` | 3850250567 | 6359832 | 1 new test (10 pass) |

Not pushed: `AdminLive.spec.lua` here is a corrected copy of `Tests.Admin.Integration["AdminLive.spec"]` (it passed raw
Players where `Actions` / the commands need Target tables). It passed live (1/0/0) as a temporary module.
