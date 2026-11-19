# Nametags helper changes (admin panel, 2026-10-08)

Checksum = (h*31 + byte) mod 2^32. `original/` holds the live sources before the change.

| Script | Before → After | Local copy |
|---|---|---|
| `ReplicatedStorage.Shared.Types.Keys` | 302542065 → 3715344029 | `Keys.lua` (`PlayerAttributes.AdminNameTags`; new group `AdminAttributes.NameTagsForAll`) |
| `…Controllers.AdminController` | 2697078612 → 1484484591 | `AdminController.lua` (NameTags wiring, `GetState().NameTags`; `\` clears Roblox's UI-navigation selection) |
| `…AdminController.NameTags` (new) | 2513449154 | `AdminController.NameTags.lua` |
| `…AdminService.Commands.nametags` (new) | 624974463 | `Commands.nametags.lua` |
| `ServerStorage.Tests.Admin["AdminController.spec"]` | 6359832 → 1364295761 | `AdminController.spec.lua` (+2 cases, GuiService faked) |
| `ServerStorage.Tests.Admin["NameTags.spec"]` (new) | 2810214702 | `NameTags.spec.lua` (12 cases) |

Push order after a sync: Keys first (the command and NameTags read `Keys.AdminAttributes`), then NameTags, AdminController, the command, the specs.
Specs (Edit mode): Admin 388/0/1, Admin/NameTags 12/0/0, Admin/AdminController 12/0/0, Keys 5/0/0, Avatars 54/0/1, Hud 198/0/3, Characters 138/0/1.
