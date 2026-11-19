-- path: ServerScriptService.Server.Services.InventoryService.Inventory
-- server_meta#36: saving the selected loadout clears the 2 s spawn-loadout cache (a re-equip right after a spawn read
-- the old slots).
return {
	{ [==[⇥⇥profile.Loadouts[index].Random = if chosen.Random ~= nil then table.clone(chosen.Random :: { [string]: boolean }) else nil
⇥end)
⇥if not ok then
⇥⇥return false, "UpdateFailed", why
⇥end
⇥self:_fireChanged(player, before)]==], [==[⇥⇥profile.Loadouts[index].Random = if chosen.Random ~= nil then table.clone(chosen.Random :: { [string]: boolean }) else nil
⇥end)
⇥if not ok then
⇥⇥return false, "UpdateFailed", why
⇥end
⇥if index == data.SelectedLoadout then
⇥⇥self._rolls[player] = nil -- (audit 2026-11-12, server_meta#36) the next spawn / re-equip reads the saved slots
⇥end
⇥self:_fireChanged(player, before)]==] },
}
