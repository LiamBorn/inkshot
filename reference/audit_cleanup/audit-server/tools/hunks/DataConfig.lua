-- path: ServerScriptService.Server.Services.DataService.DataConfig
-- Highs #2 / #3 (server_meta#2, #3): LockStealAge + Messages.StillSaving; the backup key for resetdata.
return {
	{ [==[⇥LockWaitMax: number,
⇥RetryAttempts: number,]==], [==[⇥LockWaitMax: number,
⇥LockStealAge: number?, -- (audit 2026-11-12, server_meta#3) see the config below
⇥BackupSuffix: string?, -- (audit 2026-11-12, server_meta#2) see the config below
⇥BackupKeep: number?,
⇥RetryAttempts: number,]==] },
	{ [==[⇥⇥FutureVersion: string,
⇥},
}]==], [==[⇥⇥FutureVersion: string,
⇥⇥StillSaving: string?, -- (audit 2026-11-12, server_meta#3)
⇥},
}]==] },
	{ [==[⇥-- and is stolen at once. A live lock is waited on (LockRetryInterval) for at most LockWaitMax
⇥-- seconds, then stolen anyway; the previous owner detects the steal on its next save and stops.]==], [==[⇥-- and is stolen at once. A live lock is waited on (LockRetryInterval) for at most LockWaitMax
⇥-- seconds, then stolen only when its heartbeat is LockStealAge old (audit 2026-11-12; a fresher one: the player is
⇥-- asked to rejoin); the previous owner detects a steal on its next save and stops.]==] },
	{ [==[⇥LockWaitMax = 30,
]==], [==[⇥LockWaitMax = 30,
⇥-- (audit 2026-11-12, server_meta#3) After LockWaitMax a foreign lock is taken only when its heartbeat is at least this
⇥-- old: that server missed its autosaves (AutosaveInterval) plus a margin for a slow final save and our wait. A younger
⇥-- lock belongs to a healthy server still saving: the player is asked to rejoin in a minute (Messages.StillSaving)
⇥-- instead of loading an older copy, which would throw that server's last save away.
⇥LockStealAge = 120,
⇥-- (audit 2026-11-12, server_meta#2) ProfileManager:BackupAsync (before an admin resetdata) keeps the newest BackupKeep
⇥-- copies of a profile under its key .. BackupSuffix in the profile store, for support (nothing reads them).
⇥BackupSuffix = "_Backup",
⇥BackupKeep = 3,
]==] },
	{ [==[⇥⇥FutureVersion = "This server is out of date. Please rejoin to get the latest version.",
]==], [==[⇥⇥FutureVersion = "This server is out of date. Please rejoin to get the latest version.",
⇥⇥StillSaving = "Your save data is still saving on another server. Please rejoin in a minute.", -- (audit 2026-11-12)
]==] },
}
