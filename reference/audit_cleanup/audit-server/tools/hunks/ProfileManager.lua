-- path: ServerScriptService.Server.Services.DataService.ProfileManager
-- Highs #2 / #3 / #4 (server_meta#2, #3, #4): BackupAsync; a healthy lock is never stolen; a crashing load releases its
-- lock and fails like every other failed load.
return {
	{ [==[⇥    -> steal it; otherwise wait LockRetryInterval and retry, stealing anyway after LockWaitMax.]==], [==[⇥    -> steal it; otherwise wait LockRetryInterval and retry. After LockWaitMax (audit 2026-11-12, server_meta#3) a
⇥    lock whose heartbeat is LockStealAge old is stolen; a fresher one fails the load (the player is kicked with
⇥    Messages.StillSaving, "rejoin in a minute"): that healthy server's last save must not be thrown away.]==] },
	{ [==[⇥Requests: retried with exponential backoff (non-retryable errors fail at once), budget-aware
⇥(autosaves keep a reserve for joins/leaves), one save in flight per profile.]==], [==[⇥Requests: retried with exponential backoff (non-retryable errors fail at once), budget-aware
⇥(autosaves keep a reserve for joins/leaves), one save in flight per profile.
⇥(audit 2026-11-12, server_meta#2 / #4) BackupAsync writes a copy of a loaded profile to KeyFor(UserId) .. BackupSuffix
⇥(the admin resetdata, before it resets); a load that throws releases its lock and fails like every other failed load.]==] },
	{ [==[⇥if not ok then
⇥⇥self._log:Error("%s (%d): load crashed: %s", player.Name, player.UserId, tostring(profileOrError))
⇥⇥return nil, "Failed"
⇥end]==], [==[⇥if not ok then
⇥⇥self._log:Error("%s (%d): load crashed: %s", player.Name, player.UserId, tostring(profileOrError))
⇥⇥-- (audit 2026-11-12, server_meta#4) fail like every other failed load (a kick on live servers, a temporary profile in
⇥⇥-- Studio): never leave the player here with no profile. _load releases a lock it took before it can crash.
⇥⇥profileOrError, reason = self:_failLoad(player, self:KeyFor(player.UserId), "Crashed", tostring(profileOrError))
⇥end]==] },
	{ [==[-- Studio (or KickOnLoadFailure = false): temporary read-only profile. Live default: kick.
function ProfileManager._failLoad(self: ProfileManager, player: Player, key: string, reason: string, message: string): (Profile?, string?)
⇥if self._isStudio or not self._config.KickOnLoadFailure then
⇥⇥return self:_fallbackProfile(player, key, reason .. ": " .. message), nil
⇥end
⇥self._log:Error("%s (%d): profile load failed (%s: %s)", player.Name, player.UserId, reason, message)
⇥self._kick(player, self._config.Messages.LoadFailed)]==], [==[-- Studio (or KickOnLoadFailure = false): temporary read-only profile. Live default: kick (with `kickText`, default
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
⇥self._kick(player, kickText or self._config.Messages.LoadFailed)]==] },
	{ [==[⇥⇥local session = outcome.Session :: SessionInfo
⇥⇥if waited >= config.LockWaitMax then
⇥⇥⇥self._log:Warn(]==], [==[⇥⇥local session = outcome.Session :: SessionInfo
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
⇥⇥⇥self._log:Warn(]==] },
	{ [==[⇥local loaded = ProfileSchema.load(record.Profile, self._now())
⇥if loaded.Error ~= nil or loaded.Data == nil then]==], [==[⇥-- (audit 2026-11-12, server_meta#4) a stored profile that makes the load throw: release our lock and fail the load like
⇥-- every other failure (a kick on live servers) instead of leaving the player here with no profile and the lock held
⇥local loadOk, loadedOrError = pcall(ProfileSchema.load, record.Profile, self._now())
⇥if not loadOk then
⇥⇥self:_releaseOnly(store, key, sessionId, label, userIdsFor(player.UserId))
⇥⇥return self:_failLoad(player, key, "LoadCrashed", tostring(loadedOrError))
⇥end
⇥local loaded: ProfileSchema.LoadedProfile = loadedOrError
⇥if loaded.Error ~= nil or loaded.Data == nil then]==] },
	{ [==[------------------------------------------------------------------------------------------------
-- Reading and mutating
------------------------------------------------------------------------------------------------]==], [==[--[[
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
------------------------------------------------------------------------------------------------]==] },
}
