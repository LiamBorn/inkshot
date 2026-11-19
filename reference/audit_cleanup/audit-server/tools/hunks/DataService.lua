-- path: ServerScriptService.Server.Services.DataService
-- High #2 (server_meta#2 / #12): DataService:BackupProfile (resetdata backs the old profile up first).
return {
	{ [==[⇥  :GetStoreKind(), :GetProfileInfo(player).
]==], [==[⇥  :GetStoreKind(), :GetProfileInfo(player).
⇥(audit 2026-11-12, server_meta#2) :BackupProfile(player, reason) (yields): a copy of the loaded profile to its backup key
⇥  (ProfileManager:BackupAsync), written by the admin resetdata before it resets.
]==] },
	{ [==[⇥local ok = current:SaveAsync(profile, "Manual", false)
⇥return ok
end
]==], [==[⇥local ok = current:SaveAsync(profile, "Manual", false)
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
]==] },
}
