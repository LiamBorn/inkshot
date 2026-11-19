-- audit-gameplay Round 4 (shared#39): UpdateLog's blocks and list are frozen (read-only); UpdateLogModel only reads and copies them.
local DRY = true
local PATH = "ReplicatedStorage.Shared.Config.UpdateLog"
local BEFORE = 1802532562
local HUNKS = {
	{
		[==[
return UpdateLog
]==],
		[==[
-- (audit 2026-11-13, shared#39) Read-only: the blocks and the list are frozen, so no script can change them by mistake
-- (Shared.UpdateLogModel only reads them and copies what it shows). Edit the blocks above as before.
for _, block in UpdateLog do
<T>if type(block) == "table" and not table.isfrozen(block) then
<T><T>table.freeze(block)
<T>end
end
return table.freeze(UpdateLog)
]==],
	},
}
return loadstring(game.ServerStorage.DevTools.AgEdit.Value)()(PATH, BEFORE, HUNKS, { Raw = true, DryRun = DRY })
