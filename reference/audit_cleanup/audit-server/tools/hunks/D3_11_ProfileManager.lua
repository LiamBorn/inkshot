-- path: ServerScriptService.Server.Services.DataService.ProfileManager
-- D3 (server_meta#11): AppendLogAsync appends entries to a list key in the profile store (the admin audit).
return {
	{ [==[⇥(the admin resetdata, before it resets); a load that throws releases its lock and fails like every other failed load.
]==], [==[⇥(the admin resetdata, before it resets); a load that throws releases its lock and fails like every other failed load.
⇥(audit 2026-11-12, D3 / server_meta#11) AppendLogAsync appends entries to a list key (the admin audit), keeping the newest.
]==] },
	{ [==[⇥self._log:Info("%s: written to %s (%s)", label, key, entry.Reason)
⇥return true, nil
end
]==], [==[⇥self._log:Info("%s: written to %s (%s)", label, key, entry.Reason)
⇥return true, nil
end

--[[
⇥(audit 2026-11-12, D3 / server_meta#11) Appends `entries` to the list stored at `key` in the profile store, keeping the
⇥newest `keep` (DataService:AppendAdminAudit: AdminService's audit, one key per UTC day). Not critical: it leaves the
⇥request budget's reserve to profile loads and saves. Yields. Returns (true) or (false, "NoStore" | "Budget" | "Failed").
]]
function ProfileManager.AppendLogAsync(self: ProfileManager, key: string, entries: { any }, keep: number): (boolean, string?)
⇥local store = self._store
⇥if store == nil then
⇥⇥return false, "NoStore"
⇥end
⇥if #entries == 0 then
⇥⇥return true, nil
⇥end
⇥local limit = math.max(1, math.floor(keep))
⇥local label = string.format("log %s (%d entries)", key, #entries)
⇥local ok, err = self:_call(store, "Update", label, false, function()
⇥⇥return store:UpdateAsync(key, function(current: any): any
⇥⇥⇥local list: { any } = if Util.isArray(current) then current else {}
⇥⇥⇥for _, entry in entries do
⇥⇥⇥⇥table.insert(list, entry)
⇥⇥⇥end
⇥⇥⇥local extra = #list - limit
⇥⇥⇥if extra > 0 then
⇥⇥⇥⇥list = table.move(list, extra + 1, #list, 1, table.create(limit))
⇥⇥⇥end
⇥⇥⇥return list
⇥⇥end)
⇥end)
⇥if not ok then
⇥⇥self._log:Warn("%s: failed: %s", label, tostring(err))
⇥⇥return false, if err == "Budget" then "Budget" else "Failed"
⇥end
⇥return true, nil
end
]==] },
}
