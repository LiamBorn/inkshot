-- path: ServerScriptService.Server.Services.DataService.DataConfig
-- D3 (server_meta#11): where AdminService's audit is kept (the profile store, one key per UTC day).
return {
	{ [==[⇥BackupKeep: number?,
]==], [==[⇥BackupKeep: number?,
⇥AdminAuditPrefix: string?, -- (audit 2026-11-12, server_meta#11) see the config below
⇥AdminAuditKeep: number?,
]==] },
	{ [==[⇥BackupKeep = 3,
]==], [==[⇥BackupKeep = 3,
⇥-- (audit 2026-11-12, D3 / server_meta#11) AdminService's audit (every admin command run or refused) is appended in
⇥-- batches and at shutdown to AdminAuditPrefix .. the UTC date ("AdminAudit_2026-11-12") in the profile store, keeping
⇥-- the newest AdminAuditKeep entries of each day (DataService:AppendAdminAudit; nothing in the game reads them back).
⇥AdminAuditPrefix = "AdminAudit_",
⇥AdminAuditKeep = 2000,
]==] },
}
