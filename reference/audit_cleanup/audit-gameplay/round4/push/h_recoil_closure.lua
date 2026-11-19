-- audit-gameplay Round 4 (shared#24): Recoil's live-tuning attribute read without a new closure per shot (pcall the
-- method itself: the same read, the same nil on failure). Checksum-gated through DevTools.AgEdit.
local DRY = true
return loadstring(game.ServerStorage.DevTools.AgEdit.Value)()("ReplicatedStorage.Shared.Weapons.Recoil", 425915441, {
	{
		[==[local function attribute(name: string): any
<T>local ok, value = pcall(function(): any
<T><T>return CONFIG_SCRIPT:GetAttribute(name)
<T>end)
<T>return if ok then value else nil
end]==],
		[==[local function attribute(name: string): any
<T>-- (audit 2026-11-13, Round 4, shared#24) no closure per shot: pcall the method itself (the same read, nil on failure)
<T>local ok, value = pcall(CONFIG_SCRIPT.GetAttribute, CONFIG_SCRIPT, name)
<T>return if ok then value else nil
end]==],
	},
}, { Raw = true, DryRun = DRY })
