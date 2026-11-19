-- audit-server rollback part 2 of 17 (2026-11-12): stores reverse jobs only, changes no script
local SS = game:GetService("ServerStorage")
local holder = SS.DevTools:FindFirstChild("AuditServerRollback")
if holder == nil then
	holder = Instance.new("Folder")
	holder.Name = "AuditServerRollback"
	holder.Archivable = false
	holder.Parent = SS.DevTools
end
local part = holder:FindFirstChild("Part2") or Instance.new("StringValue")
part.Name = "Part2"
part.Archivable = false
part.Value = [======[
return {
{ "ServerScriptService.Server.Services.DataService.DataConfig", 2757981315, 3982673935, {
	{ [==[⇥RetryMaxDelay = 8,
⇥-- (audit 2026-11-13, Lows: server_meta#18) jitter: each retry delay (ShutdownRetry's too) is shortened by a random part
⇥-- of up to RetryJitter of it (0.5: 4 s becomes 2-4 s), so servers that failed together (an outage) do not all retry at
⇥-- the same moments; never longer than without it. 0 = the exact delays. ProfileManager and ItemExists draw it from
⇥-- deps.Random, by default only with the real wait (a caller with its own Wait, the specs' fake clock, gets exact delays).
⇥RetryJitter = 0.5,
]==], [==[⇥RetryMaxDelay = 8,
]==] },
	{ [==[⇥RetryMaxDelay: number,
⇥RetryJitter: number?, -- (audit 2026-11-13, Lows: server_meta#18) see the config below
⇥BudgetPollInterval: number,
]==], [==[⇥RetryMaxDelay: number,
⇥BudgetPollInterval: number,
]==] },
	{ [==[⇥CriticalBudgetWait = 10,
⇥-- (audit 2026-11-13, decision 8 / server_meta#19) saves on shutdown race BindToClose's 30 s, so they use this shorter
⇥-- policy (2 tries, 1 s apart, at most 2 s waiting for budget) instead of the one above. nil = the normal policy.
⇥ShutdownRetry = { Attempts = 2, BaseDelay = 1, MaxDelay = 1, BudgetWait = 2 },
]==], [==[⇥CriticalBudgetWait = 10,
]==] },
	{ [==[⇥BackupKeep = 3,
⇥-- (audit 2026-11-13, decision 8 / server_meta#22) a profile's MigrationBackup (the pre-migration copy in its record) is
⇥-- dropped by the first save this many days after it was taken; 0 keeps it forever.
⇥MigrationBackupKeepDays = 30,
]==], [==[⇥BackupKeep = 3,
]==] },
	{ [==[⇥CriticalBudgetWait: number,
⇥ShutdownRetry: { Attempts: number, BaseDelay: number, MaxDelay: number, BudgetWait: number }?, -- (audit 2026-11-13, decision 8)
⇥MigrationBackupKeepDays: number?, -- (audit 2026-11-13, decision 8) see the config below
]==], [==[⇥CriticalBudgetWait: number,
]==] },
	{ [==[⇥BackupKeep = 3,
⇥-- (audit 2026-11-12, D3 / server_meta#11) AdminService's audit (every admin command run or refused) is appended in
⇥-- batches and at shutdown to AdminAuditPrefix .. the UTC date ("AdminAudit_2026-11-12") in the profile store, keeping
⇥-- the newest AdminAuditKeep entries of each day (DataService:AppendAdminAudit; nothing in the game reads them back).
⇥AdminAuditPrefix = "AdminAudit_",
⇥AdminAuditKeep = 2000,
]==], [==[⇥BackupKeep = 3,
]==] },
	{ [==[⇥BackupKeep: number?,
⇥AdminAuditPrefix: string?, -- (audit 2026-11-12, server_meta#11) see the config below
⇥AdminAuditKeep: number?,
]==], [==[⇥BackupKeep: number?,
]==] },
	{ [==[⇥⇥FutureVersion = "This server is out of date. Please rejoin to get the latest version.",
⇥⇥StillSaving = "Your save data is still saving on another server. Please rejoin in a minute.", -- (audit 2026-11-12)
]==], [==[⇥⇥FutureVersion = "This server is out of date. Please rejoin to get the latest version.",
]==] },
	{ [==[⇥LockWaitMax = 30,
⇥-- (audit 2026-11-12, server_meta#3) After LockWaitMax a foreign lock is taken only when its heartbeat is at least this
⇥-- old: that server missed its autosaves (AutosaveInterval) plus a margin for a slow final save and our wait. A younger
⇥-- lock belongs to a healthy server still saving: the player is asked to rejoin in a minute (Messages.StillSaving)
⇥-- instead of loading an older copy, which would throw that server's last save away.
⇥LockStealAge = 120,
⇥-- (audit 2026-11-12, server_meta#2) ProfileManager:BackupAsync (before an admin resetdata) keeps the newest BackupKeep
⇥-- copies of a profile under its key .. BackupSuffix in the profile store, for support (nothing reads them).
⇥BackupSuffix = "_Backup",
⇥BackupKeep = 3,
]==], [==[⇥LockWaitMax = 30,
]==] },
	{ [==[⇥-- and is stolen at once. A live lock is waited on (LockRetryInterval) for at most LockWaitMax
⇥-- seconds, then stolen only when its heartbeat is LockStealAge old (audit 2026-11-12; a fresher one: the player is
⇥-- asked to rejoin); the previous owner detects a steal on its next save and stops.]==], [==[⇥-- and is stolen at once. A live lock is waited on (LockRetryInterval) for at most LockWaitMax
⇥-- seconds, then stolen anyway; the previous owner detects the steal on its next save and stops.]==] },
	{ [==[⇥⇥FutureVersion: string,
⇥⇥StillSaving: string?, -- (audit 2026-11-12, server_meta#3)
⇥},
}]==], [==[⇥⇥FutureVersion: string,
⇥},
}]==] },
	{ [==[⇥LockWaitMax: number,
⇥LockStealAge: number?, -- (audit 2026-11-12, server_meta#3) see the config below
⇥BackupSuffix: string?, -- (audit 2026-11-12, server_meta#2) see the config below
⇥BackupKeep: number?,
⇥RetryAttempts: number,]==], [==[⇥LockWaitMax: number,
⇥RetryAttempts: number,]==] },
} },
{ "ServerScriptService.Server.Services.DataService.ProfileManager", 903393488, 3007234181, {
	{ [==[⇥end, if reason == "Shutdown" then self._config.ShutdownRetry else nil) -- (audit 2026-11-13, decision 8 / server_meta#19)
⇥profile.Saving = false
⇥if not called then
⇥⇥err = "save crashed: " .. tostring(ok) -- (audit 2026-11-13, Lows: server_meta#17) pcall's error
⇥⇥ok = false
⇥end
]==], [==[⇥end, if reason == "Shutdown" then self._config.ShutdownRetry else nil) -- (audit 2026-11-13, decision 8 / server_meta#19)
⇥profile.Saving = false
]==] },
	{ [==[⇥-- (audit 2026-11-13, Lows: server_meta#17) Saving is set right before the request (nothing above yields) and the request
⇥-- runs protected, so the flag always clears below: if anything in it threw (a budget read, say), every later save of
⇥-- this profile would wait for it forever. A throw is a failed save.
⇥profile.Saving = true
⇥local called, ok, err = pcall(self._call, self, store, "Update" :: RequestKind, label, critical, function()
]==], [==[⇥local ok, err = self:_call(store, "Update", label, critical, function()
]==] },
	{ [==[⇥local critical = reason ~= "Autosave"
]==], [==[⇥local critical = reason ~= "Autosave"
⇥profile.Saving = true
]==] },
	{ [==[⇥⇥⇥-- (audit 2026-11-13, Lows: server_meta#18) jittered (DataConfig.RetryJitter, self._random); never above maxDelay
⇥⇥⇥local delay = Util.retryDelay(baseDelay, maxDelay, attempt, config.RetryJitter, self._random)
]==], [==[⇥⇥⇥local delay = math.min(baseDelay * 2 ^ (attempt - 1), maxDelay)
]==] },
	{ [==[⇥⇥_wait = deps.Wait or function(seconds: number)
⇥⇥⇥task.wait(seconds)
⇥⇥end,
⇥⇥-- (audit 2026-11-13, Lows: server_meta#18) the retry jitter's source: deps.Random, else a per-server stream, but only
⇥⇥-- with the real wait: a caller with its own Wait (the specs' fake clock) keeps exact delays unless it passes Random too
⇥⇥_random = deps.Random or (if deps.Wait == nil then defaultRandom else nil),
]==], [==[⇥⇥_wait = deps.Wait or function(seconds: number)
⇥⇥⇥task.wait(seconds)
⇥⇥end,
]==] },
	{ [==[local isRetryable = Util.isRetryable

-- (audit 2026-11-13, Lows: server_meta#18) the retry jitter's default random source: [0, 1), unseeded (differs per server)
local jitterRandom = Random.new()
local function defaultRandom(): number
⇥return jitterRandom:NextNumber()
end
]==], [==[local isRetryable = Util.isRetryable
]==] },
	{ [==[⇥_wait: (number) -> (),
⇥_random: (() -> number)?, -- (audit 2026-11-13, Lows: server_meta#18) the retry jitter's source; nil = exact delays
⇥_spawn: (() -> ()) -> (),
]==], [==[⇥_wait: (number) -> (),
⇥_spawn: (() -> ()) -> (),
]==] },
	{ [==[⇥Wait: ((seconds: number) -> ())?, -- yields (task.wait)
⇥Random: (() -> number)?, -- (audit 2026-11-13, Lows: server_meta#18) [0, 1), the retry jitter's source (default: see new)
]==], [==[⇥Wait: ((seconds: number) -> ())?, -- yields (task.wait)
]==] },
	{ [==[⇥⇥end, userIdsFor(profile.UserId))
⇥end, if reason == "Shutdown" then self._config.ShutdownRetry else nil) -- (audit 2026-11-13, decision 8 / server_meta#19)
⇥profile.Saving = false
]==], [==[⇥⇥end, userIdsFor(profile.UserId))
⇥end)
⇥profile.Saving = false
]==] },
	{ [==[⇥⇥⇥⇥⇥if profile.PendingBackup ~= nil then
⇥⇥⇥⇥⇥⇥record.MigrationBackup = profile.PendingBackup
⇥⇥⇥⇥⇥else
⇥⇥⇥⇥⇥⇥ProfileManager.expireBackup(record, now, self._config.MigrationBackupKeepDays) -- (audit 2026-11-13, decision 8)
⇥⇥⇥⇥⇥end
]==], [==[⇥⇥⇥⇥⇥if profile.PendingBackup ~= nil then
⇥⇥⇥⇥⇥⇥record.MigrationBackup = profile.PendingBackup
⇥⇥⇥⇥⇥end
]==] },
	{ [==[-- (audit 2026-11-13, decision 8 / server_meta#22) Drops a record's pre-migration MigrationBackup once it is older than
-- `keepDays` days (0 / nil keeps it); one saved without a time gets `now`.
function ProfileManager.expireBackup(record: any, now: number, keepDays: number?)
⇥local backup = record.MigrationBackup
⇥if type(backup) ~= "table" then
⇥⇥return
⇥end
⇥if type(backup.At) ~= "number" then
⇥⇥backup.At = now
⇥elseif (keepDays or 0) > 0 and now - backup.At > (keepDays :: number) * 86400 then
⇥⇥record.MigrationBackup = nil
⇥end
end

--[[
⇥Writes the profile (and refreshes or releases the lock). Yields.]==], [==[--[[
⇥Writes the profile (and refreshes or releases the lock). Yields.]==] },
	{ [==[⇥self._log:Warn("%s failed after %d attempts: %s", label, attempts, lastError)
]==], [==[⇥self._log:Warn("%s failed after %d attempts: %s", label, config.RetryAttempts, lastError)
]==] },
	{ [==[⇥⇥⇥⇥attempt,
⇥⇥⇥⇥attempts,
]==], [==[⇥⇥⇥⇥attempt,
⇥⇥⇥⇥config.RetryAttempts,
]==] },
	{ [==[⇥⇥if attempt < attempts then
⇥⇥⇥local delay = math.min(baseDelay * 2 ^ (attempt - 1), maxDelay)
]==], [==[⇥⇥if attempt < config.RetryAttempts then
⇥⇥⇥local delay = math.min(config.RetryBaseDelay * 2 ^ (attempt - 1), config.RetryMaxDelay)
]==] },
	{ [==[⇥request: () -> any,
⇥policy: { Attempts: number, BaseDelay: number, MaxDelay: number, BudgetWait: number }? -- (audit 2026-11-13, decision 8) e.g. shutdown saves
): (boolean, any)
⇥local config = self._config
⇥local attempts = if policy ~= nil then policy.Attempts else config.RetryAttempts
⇥local baseDelay = if policy ~= nil then policy.BaseDelay else config.RetryBaseDelay
⇥local maxDelay = if policy ~= nil then policy.MaxDelay else config.RetryMaxDelay
⇥local lastError = "no attempts"
⇥for attempt = 1, attempts do
⇥⇥if not self:_haveBudget(store, kind, critical, if policy ~= nil then policy.BudgetWait else nil) then
]==], [==[⇥request: () -> any
): (boolean, any)
⇥local config = self._config
⇥local lastError = "no attempts"
⇥for attempt = 1, config.RetryAttempts do
⇥⇥if not self:_haveBudget(store, kind, critical) then
]==] },
	{ [==[⇥while store:GetRequestBudget(kind) < 1 and waited < (maxWait or config.CriticalBudgetWait) do -- (audit 2026-11-13, decision 8)
]==], [==[⇥while store:GetRequestBudget(kind) < 1 and waited < config.CriticalBudgetWait do
]==] },
	{ [==[function ProfileManager._haveBudget(self: ProfileManager, store: Store, kind: RequestKind, critical: boolean, maxWait: number?): boolean
]==], [==[function ProfileManager._haveBudget(self: ProfileManager, store: Store, kind: RequestKind, critical: boolean): boolean
]==] },
	{ [==[⇥⇥self._log:Error("%s: %s %s", label, outcome.Kind, outcome.Detail or "")
⇥⇥RobloxEvents.saveFailed(profile.Player, reason, outcome.Kind) -- (audit 2026-11-13, rules + scale)
⇥⇥return false, outcome.Kind
]==], [==[⇥⇥self._log:Error("%s: %s %s", label, outcome.Kind, outcome.Detail or "")
⇥⇥return false, outcome.Kind
]==] },
	{ [==[⇥⇥self:_onLockLost(profile, outcome.Detail or "")
⇥⇥RobloxEvents.saveFailed(profile.Player, reason, "LockLost") -- (audit 2026-11-13, rules + scale)
⇥⇥return false, "LockLost"
]==], [==[⇥⇥self:_onLockLost(profile, outcome.Detail or "")
⇥⇥return false, "LockLost"
]==] },
	{ [==[⇥⇥self._log:Error("%s: failed: %s", label, tostring(err))
⇥⇥RobloxEvents.saveFailed(profile.Player, reason, "Failed") -- (audit 2026-11-13, rules + scale)
⇥⇥return false, "Failed"
]==], [==[⇥⇥self._log:Error("%s: failed: %s", label, tostring(err))
⇥⇥return false, "Failed"
]==] },
	{ [==[⇥⇥_kick = deps.Kick or function(player: Player, message: string)
⇥⇥⇥RobloxEvents.kick(player, "DataLoad") -- (audit 2026-11-13, rules + scale)
⇥⇥⇥player:Kick(message)
⇥⇥end,
]==], [==[⇥⇥_kick = deps.Kick or function(player: Player, message: string)
⇥⇥⇥player:Kick(message)
⇥⇥end,
]==] },
	{ [==[local Util = require(script.Parent.Util)
local RobloxEvents = require(game:GetService("ServerScriptService").Server.Services.AnalyticsService.RobloxEvents) -- (audit 2026-11-13, rules + scale) analytics
]==], [==[local Util = require(script.Parent.Util)
]==] },
	{ [==[-- Error codes that retrying cannot fix (invalid key/name/value, value too large). (audit 2026-11-12, modular): the one list
-- and test live in DataService/Util.
local isRetryable = Util.isRetryable
]==], [==[-- Error codes that retrying cannot fix (invalid key/name/value, value too large).
local NON_RETRYABLE = { "101:", "102:", "103:", "104:", "105:", "106:" }

local function isRetryable(message: string): boolean
⇥for _, code in NON_RETRYABLE do
⇥⇥if string.find(message, code, 1, true) then
⇥⇥⇥return false
⇥⇥end
⇥end
⇥return true
end
]==] },
	{ [==[⇥self._log:Info("%s: written to %s (%s)", label, key, entry.Reason)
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
]==], [==[⇥self._log:Info("%s: written to %s (%s)", label, key, entry.Reason)
⇥return true, nil
end
]==] },
	{ [==[⇥(the admin resetdata, before it resets); a load that throws releases its lock and fails like every other failed load.
⇥(audit 2026-11-12, D3 / server_meta#11) AppendLogAsync appends entries to a list key (the admin audit), keeping the newest.
]==], [==[⇥(the admin resetdata, before it resets); a load that throws releases its lock and fails like every other failed load.
]==] },
	{ [==[--[[
⇥(audit 2026-11-12, server_meta#2 / #12) Writes a copy of `player`'s loaded profile to the key KeyFor(UserId) ..
⇥BackupSuffix: a list of the newest BackupKeep copies { At, Reason, Profile }, oldest first (one UpdateAsync, retried like
⇥a save). Nothing reads it back: it is for support (restoring by hand). A Studio fallback profile has nothing to back up.
⇥Yields. Returns (true) or (false, reason).
]]
function ProfileManager.BackupAsync(self: ProfileManager, player: Player, reason: string): (boolean, string?)
⇥local profile = self._profiles[player]
⇥if profile == nil or profile.Released then
⇥⇥return false, "NotLoaded"
⇥end
⇥if profile.Temporary then
⇥⇥return true, nil
⇥end
⇥local store = self._store
⇥if store == nil then
⇥⇥return false, "NoStore"
⇥end
⇥local config = self._config
⇥local keep = config.BackupKeep or 3
⇥local key = profile.Key .. (config.BackupSuffix or "_Backup")
⇥local entry = { At = self._now(), Reason = string.sub(tostring(reason), 1, 200), Profile = Util.deepCopy(profile.Data) }
⇥local label = string.format("backup %s (%d)", player.Name, player.UserId)
⇥local ok, err = self:_call(store, "Update", label, true, function()
⇥⇥return store:UpdateAsync(key, function(current: any): any
⇥⇥⇥local list: { any } = if Util.isArray(current) then current else {}
⇥⇥⇥table.insert(list, entry)
⇥⇥⇥while #list > keep do
⇥⇥⇥⇥table.remove(list, 1)
⇥⇥⇥end
⇥⇥⇥return list
⇥⇥end, userIdsFor(profile.UserId))
⇥end)
⇥if not ok then
⇥⇥self._log:Error("%s: failed: %s", label, tostring(err))
⇥⇥return false, if err == "Budget" then "Budget" else "Failed"
⇥end
⇥self._log:Info("%s: written to %s (%s)", label, key, entry.Reason)
⇥return true, nil
end

------------------------------------------------------------------------------------------------
-- Reading and mutating
------------------------------------------------------------------------------------------------]==], [==[------------------------------------------------------------------------------------------------
-- Reading and mutating
------------------------------------------------------------------------------------------------]==] },
	{ [==[⇥-- (audit 2026-11-12, server_meta#4) a stored profile that makes the load throw: release our lock and fail the load like
⇥-- every other failure (a kick on live servers) instead of leaving the player here with no profile and the lock held
⇥local loadOk, loadedOrError = pcall(ProfileSchema.load, record.Profile, self._now())
⇥if not loadOk then
⇥⇥self:_releaseOnly(store, key, sessionId, label, userIdsFor(player.UserId))
⇥⇥return self:_failLoad(player, key, "LoadCrashed", tostring(loadedOrError))
⇥end
⇥local loaded: ProfileSchema.LoadedProfile = loadedOrError
⇥if loaded.Error ~= nil or loaded.Data == nil then]==], [==[⇥local loaded = ProfileSchema.load(record.Profile, self._now())
⇥if loaded.Error ~= nil or loaded.Data == nil then]==] },
	{ [==[⇥⇥local session = outcome.Session :: SessionInfo
⇥⇥if waited >= config.LockWaitMax then
⇥⇥⇥-- (audit 2026-11-12, server_meta#3) never take a healthy server's lock: its last save may still be on its way, and
⇥⇥⇥-- the older copy loaded here would throw it away. A heartbeat younger than LockStealAge = that server still saves:
⇥⇥⇥-- the player is asked to rejoin in a minute. An older one = it stopped saving: taken below.
⇥⇥⇥local heartbeat = session.Heartbeat
⇥⇥⇥local age = self._now() - (if MathUtil.isFinite(heartbeat) then heartbeat else 0)
⇥⇥⇥if age < (config.LockStealAge or config.SessionLockTimeout) then
⇥⇥⇥⇥return self:_failLoad(
⇥⇥⇥⇥⇥player,
⇥⇥⇥⇥⇥key,
⇥⇥⇥⇥⇥"Locked",
⇥⇥⇥⇥⇥string.format("still saving: %s after %g s", describeSession(session, self._now()), waited),
⇥⇥⇥⇥⇥config.Messages.StillSaving
⇥⇥⇥⇥)
⇥⇥⇥end
⇥⇥⇥self._log:Warn(]==], [==[⇥⇥local session = outcome.Session :: SessionInfo
⇥⇥if waited >= config.LockWaitMax then
⇥⇥⇥self._log:Warn(]==] },
	{ [==[-- Studio (or KickOnLoadFailure = false): temporary read-only profile. Live default: kick (with `kickText`, default
-- Messages.LoadFailed).
function ProfileManager._failLoad(
⇥self: ProfileManager,
⇥player: Player,
⇥key: string,
⇥reason: string,
⇥message: string,
⇥kickText: string?
): (Profile?, string?)
⇥if self._isStudio or not self._config.KickOnLoadFailure then
⇥⇥return self:_fallbackProfile(player, key, reason .. ": " .. message), nil
⇥end
⇥self._log:Error("%s (%d): profile load failed (%s: %s)", player.Name, player.UserId, reason, message)
⇥self._kick(player, kickText or self._config.Messages.LoadFailed)]==], [==[-- Studio (or KickOnLoadFailure = false): temporary read-only profile. Live default: kick.
function ProfileManager._failLoad(self: ProfileManager, player: Player, key: string, reason: string, message: string): (Profile?, string?)
⇥if self._isStudio or not self._config.KickOnLoadFailure then
⇥⇥return self:_fallbackProfile(player, key, reason .. ": " .. message), nil
⇥end
⇥self._log:Error("%s (%d): profile load failed (%s: %s)", player.Name, player.UserId, reason, message)
⇥self._kick(player, self._config.Messages.LoadFailed)]==] },
	{ [==[⇥if not ok then
⇥⇥self._log:Error("%s (%d): load crashed: %s", player.Name, player.UserId, tostring(profileOrError))
⇥⇥-- (audit 2026-11-12, server_meta#4) fail like every other failed load (a kick on live servers, a temporary profile in
⇥⇥-- Studio): never leave the player here with no profile. _load releases a lock it took before it can crash.
⇥⇥profileOrError, reason = self:_failLoad(player, self:KeyFor(player.UserId), "Crashed", tostring(profileOrError))
⇥end]==], [==[⇥if not ok then
⇥⇥self._log:Error("%s (%d): load crashed: %s", player.Name, player.UserId, tostring(profileOrError))
⇥⇥return nil, "Failed"
⇥end]==] },
	{ [==[⇥Requests: retried with exponential backoff (non-retryable errors fail at once), budget-aware
⇥(autosaves keep a reserve for joins/leaves), one save in flight per profile.
⇥(audit 2026-11-12, server_meta#2 / #4) BackupAsync writes a copy of a loaded profile to KeyFor(UserId) .. BackupSuffix
⇥(the admin resetdata, before it resets); a load that throws releases its lock and fails like every other failed load.]==], [==[⇥Requests: retried with exponential backoff (non-retryable errors fail at once), budget-aware
⇥(autosaves keep a reserve for joins/leaves), one save in flight per profile.]==] },
	{ [==[⇥    -> steal it; otherwise wait LockRetryInterval and retry. After LockWaitMax (audit 2026-11-12, server_meta#3) a
⇥    lock whose heartbeat is LockStealAge old is stolen; a fresher one fails the load (the player is kicked with
⇥    Messages.StillSaving, "rejoin in a minute"): that healthy server's last save must not be thrown away.]==], [==[⇥    -> steal it; otherwise wait LockRetryInterval and retry, stealing anyway after LockWaitMax.]==] },
} },
{ "ServerScriptService.Server.Services.DataService", 178972332, 1886136737, {
	{ [==[function DataService:Stop()
⇥running = false
⇥local current = manager
⇥if current == nil then
⇥⇥return
⇥end
⇥-- (audit 2026-11-13, Lows: server_meta#15) ProfileReleasing for every loaded player first, as on a leave (last writes
⇥-- before the shutdown saves). A profile already Releasing is in its leave save and had it then. Signal runs each handler
⇥-- in its own thread under xpcall: a handler that errors or yields can't stop or hold up the saves
⇥for _, profile in current:GetProfiles() do
⇥⇥if not profile.Released and not profile.Releasing then
⇥⇥⇥releasingAtStop[profile.Player] = true
⇥⇥⇥DataService.ProfileReleasing:Fire(profile.Player)
⇥⇥end
⇥end
]==], [==[function DataService:Stop()
⇥running = false
⇥local current = manager
⇥if current == nil then
⇥⇥return
⇥end
]==] },
	{ [==[⇥⇥if releasingAtStop[player] then
⇥⇥⇥releasingAtStop[player] = nil -- (audit 2026-11-13, Lows: server_meta#15) Stop fired it already: never twice
⇥⇥else
⇥⇥⇥DataService.ProfileReleasing:Fire(player) -- (weekly quests) last writes before the leave save
⇥⇥end
]==], [==[⇥⇥DataService.ProfileReleasing:Fire(player) -- (weekly quests) last writes before the leave save
]==] },
	{ [==[local pendingSync: { [Player]: boolean } = {}
-- (audit 2026-11-13, Lows: server_meta#15) the players Stop fired ProfileReleasing for: their leave (the kicks after a
-- shutdown) skips it, so nobody gets it twice. Cleared at that leave, not on release: at shutdown the release can end
-- before the player's PlayerRemoving
local releasingAtStop: { [Player]: boolean } = {}
]==], [==[local pendingSync: { [Player]: boolean } = {}
]==] },
	{ [==[⇥-- without yielding: the save starts once every handler has returned or yielded).
⇥-- (audit 2026-11-13, Lows: server_meta#15) Also at shutdown, first thing in Stop, for every profile still loaded; once
⇥-- per player either way.
⇥ProfileReleasing = Signal.new() :: Signal.Signal<Player>,
]==], [==[⇥-- without yielding: the save starts once every handler has returned or yielded).
⇥ProfileReleasing = Signal.new() :: Signal.Signal<Player>,
]==] },
	{ [==[⇥⇥⇥task.wait(DataConfig.AutosaveTick)
⇥⇥⇥if running then
⇥⇥⇥⇥-- (audit 2026-11-12, server_meta#16) one error must not end autosaves and lock heartbeats for the whole server
⇥⇥⇥⇥local ok, problem = pcall(function()
⇥⇥⇥⇥⇥current:AutosaveStep()
⇥⇥⇥⇥⇥counter:Step(#current:GetProfiles() > 0)
⇥⇥⇥⇥⇥if countsDirty then
⇥⇥⇥⇥⇥⇥countsDirty = false
⇥⇥⇥⇥⇥⇥syncAll()
⇥⇥⇥⇥⇥end
⇥⇥⇥⇥end)
⇥⇥⇥⇥if not ok then
⇥⇥⇥⇥⇥log:Error("autosave tick failed: %s", tostring(problem))
⇥⇥⇥⇥end
⇥⇥⇥end]==], [==[⇥⇥⇥task.wait(DataConfig.AutosaveTick)
⇥⇥⇥if running then
⇥⇥⇥⇥current:AutosaveStep()
⇥⇥⇥⇥counter:Step(#current:GetProfiles() > 0)
⇥⇥⇥⇥if countsDirty then
⇥⇥⇥⇥⇥countsDirty = false
⇥⇥⇥⇥⇥syncAll()
⇥⇥⇥⇥end
⇥⇥⇥end]==] },
	{ [==[⇥local updated = current:Update(player, function(profile)
⇥⇥profile.Settings = settings
⇥end)
⇥if updated then -- (audit 2026-11-12, server_meta#24) only a change that went through
⇥⇥DataService.SettingsChanged:Fire(player) -- (2026-11-08)
⇥end]==], [==[⇥current:Update(player, function(profile)
⇥⇥profile.Settings = settings
⇥end)
⇥DataService.SettingsChanged:Fire(player) -- (2026-11-08)]==] },
	{ [==[⇥return current:BackupAsync(player, reason)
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
]==], [==[⇥return current:BackupAsync(player, reason)
end
]==] },
	{ [==[⇥  (ProfileManager:BackupAsync), written by the admin resetdata before it resets.
⇥(audit 2026-11-12, D3 / server_meta#11) :AppendAdminAudit(entries) (yields): AdminService's audit batches, appended to
⇥  today's audit key in the profile store (ProfileManager:AppendLogAsync).
]==], [==[⇥  (ProfileManager:BackupAsync), written by the admin resetdata before it resets.
]==] },
	{ [==[⇥local ok = current:SaveAsync(profile, "Manual", false)
⇥return ok
end

--[[
⇥(audit 2026-11-12, server_meta#2 / #12) Writes a copy of the player's loaded profile to their backup key in the profile
⇥store (`Player_<UserId>` .. DataConfig.BackupSuffix, the newest DataConfig.BackupKeep copies; ProfileManager:BackupAsync)
⇥before a destructive change (the admin resetdata). Yields. Returns (true) or (false, reason).
]]
function DataService:BackupProfile(player: Player, reason: string): (boolean, string?)
⇥local current = manager
⇥if current == nil then
⇥⇥return false, "NotReady"
⇥end
⇥return current:BackupAsync(player, reason)
end
]==], [==[⇥local ok = current:SaveAsync(profile, "Manual", false)
⇥return ok
end
]==] },
	{ [==[⇥  :GetStoreKind(), :GetProfileInfo(player).
⇥(audit 2026-11-12, server_meta#2) :BackupProfile(player, reason) (yields): a copy of the loaded profile to its backup key
⇥  (ProfileManager:BackupAsync), written by the admin resetdata before it resets.
]==], [==[⇥  :GetStoreKind(), :GetProfileInfo(player).
]==] },
} },
}
]======]
part.Parent = holder
assert(loadstring(part.Value) ~= nil, "part does not compile")
return "stored part 2 of 17: " .. #(loadstring(part.Value) :: any)() .. " jobs"
