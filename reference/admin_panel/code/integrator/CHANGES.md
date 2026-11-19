# Integrator changes (admin panel)

- **2026-10-08 — `ReplicatedStorage.Shared.Types.Keys`.**
  - Change: added `PlayerAttributes.IsAdmin`, `AdminFly` and `AdminFrozen` after `LoadoutIndex`.
  - Checksum: 1231777821 before, 302542065 after.
  - Tests: the "Keys" filter gave 4 passed, 0 failed.
- **2026-10-08 — `AdminService.Commands.nametags`.**
  - Change: removed the require-time reset of `NameTagsForAll` and its `RunService` require. Runtime attributes never reach the place file, so the reset wasn't needed, and it switched everyone's tags off whenever specs re-required the module in Play.
  - Checksum: 624974463 before, 3366162168 after.
  - Tests: Admin/NameTags 12/0, Admin/Catalog 7/0, Admin/AdminService 34/0.
- **2026-10-09 — `AdminController.PanelModel`.**
  - Change: when typed text matches no suggested row, the rows stay on show but nothing is highlighted, so Enter or Space answers NoMatch.
  - Why: before, a typo, a splatted bot's name or a raw "b:1" fell back to the first row ("me"), which happened live with `freeze`.
  - Checksum: 2946564230 before, 4132319270 after. `PanelModel.spec` gained 1 test: 4187907485 before, 3285368007 after.
  - Tests: Admin/PanelModel 14/0, PanelView 9/0, AdminController 12/0, Admin/ 351/0/1.
