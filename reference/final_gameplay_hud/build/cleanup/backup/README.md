# Old gameplay HUD cleanup: backups (2026-10-28)

Everything the cleanup removed from the WIP place, so any of it can come back. The record is `../CHANGES.md`.

## What is here
| Path | What |
|---|---|
| `templates/<Name>.rbxm` | Each removed Drafts item (and the borderline ones that stayed), serialized from the live place at 00:19Z by `SerializationService`, before anything was deleted. 30 files; `templates/manifest.json` has each one's bytes, `(h*31+byte) % 2^32` checksum and instance count, all re-checked after the transfer (`../tools/rbxl_dump.js` reads each file back to the same instance count). The template files include their `Scaler` LocalScript. |
| `scripts/predelete/` | Every script the deletion destroyed, read from Studio seconds before its `:Destroy()`: the 24 `Scaler` LocalScripts inside the removed templates (`templates_manifest.json`: path, class, bytes, checksum), `ServerStorage.DevTools.HudV1Template.lua` (1203 / 4080057848) and `ServerStorage.Tests.Hud.HudRedesignTop.spec.lua` (23848 / 2920723687). File name = the full instance path + `.lua`. |
| `scripts/` | The same scripts plus the 18 edited specs, as dumped at 20:16 local (00:16Z) before any change (`scripts/manifest.json`: path, class, bytes, checksum). The edited specs' pre-cleanup copies are also in `../specs/before/`. |
| `116196356143708_AutoRecovery_6_2026-10-23.rbxl` | The newest full place file left on this Mac: Studio's auto-recovery save of 2026-10-23 12:52Z. It is 4 days older than the cleanup: it has every removed item except `GameplayHUDScreen_FinalV1` and `NewPolishedHUDScreen_Import` (both 10-27), and older code. |

**The 23:44Z place file is gone.** `AutoSaves/116196356143708_AutoRecovery_7.rbxl` (saved 2026-10-27 23:45:11Z) was
removed by Studio when WIP reopened at 23:47Z, before this cleanup started, so the per-item `.rbxm` files above are the
backup. The place's own version history on Roblox (Team Create saves; Creator Dashboard > the place > Version History)
also has versions from before 00:58Z on 2026-10-28.

## Restore a template (or a part backup) into Drafts
1. In Studio (Edit), Explorer: right-click `StarterGui > UI > Drafts` > **Insert from File...** and pick
   `templates/<Name>.rbxm`. (Dragging the file onto the Studio window inserts it into the selection's parent.)
2. Check it landed as `StarterGui.UI.Drafts.<Name>` with the instance count in `templates/manifest.json` (that count
   includes the item itself).
3. `Backups.rbxm` is the whole `Drafts.Backups` folder (it also holds `QuestBannerGlow`, which was never removed): to get
   one old part back (e.g. `EnemyHealthbar_Video`), insert the file somewhere temporary and move just that child into the
   live `Drafts.Backups`.
4. The old rollback scripts then work again, since they look up `Drafts.<Name>` (e.g. `../../polish/rollback.lua` needs
   `GameplayHUDScreen_FinalV1`; the full list is in CHANGES.md §7).

Script alternative (not tested here): serve this folder (`python3 -I ../tools/serve.py 8897 ..`), then in the command
bar `local s = game:GetService("HttpService"):GetAsync("http://127.0.0.1:8897/backup/templates/<Name>.rbxm", true)`
and `game:GetService("SerializationService"):DeserializeInstancesAsync(buffer.fromstring(s))[1].Parent = game.StarterGui.UI.Drafts`.
Check the instance count as in step 2.

## Restore a deleted script
Create the ModuleScript at its path (the file name; a `.spec` name ends in `.spec`), paste the file's text as its
Source, and check bytes + checksum against the manifest. `DevTools.HudV1Template` is only useful together with
`Drafts.GameplayHUDScreen_PreGameplayNew` and the pre-cleanup copies of the 10 specs that required it.

## Undo the quest banner change
`../tools/rollback_coverparts.lua` sets `UI.QuestCompletedScreen.CoverParts` back to its `CoverPartsPreFinal` value.
