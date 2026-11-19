-- path: ServerScriptService.Server.Services.DataService
-- D3 (server_meta#11): AppendAdminAudit writes AdminService's audit batches to the profile store.
return {
	{ [==[⇥  (ProfileManager:BackupAsync), written by the admin resetdata before it resets.
]==], [==[⇥  (ProfileManager:BackupAsync), written by the admin resetdata before it resets.
⇥(audit 2026-11-12, D3 / server_meta#11) :AppendAdminAudit(entries) (yields): AdminService's audit batches, appended to
⇥  today's audit key in the profile store (ProfileManager:AppendLogAsync).
]==] },
	{ [==[⇥return current:BackupAsync(player, reason)
end
]==], [==[⇥return current:BackupAsync(player, reason)
end

--[[
⇥(audit 2026-11-12, D3 / server_meta#11) Appends AdminService's audit entries (every admin command run or refused, written
⇥in batches and at shutdown) to today's audit key in the profile store: DataConfig.AdminAuditPrefix .. the UTC date
⇥("AdminAudit_2026-11-12"), the newest DataConfig.AdminAuditKeep entries. Studio writes its own store (or the mock), like
⇥profiles. Yields. Returns (true) or (false, reason); the caller keeps the entries for the next try.
]]
function DataService:AppendAdminAudit(entries: { any }): (boolean, string?)
⇥local current = manager
⇥if current == nil then
⇥⇥return false, "NotReady"
⇥end
⇥local key = (DataConfig.AdminAuditPrefix or "AdminAudit_") .. os.date("!%Y-%m-%d", os.time())
⇥return current:AppendLogAsync(key, entries, DataConfig.AdminAuditKeep or 2000)
end
]==] },
}
