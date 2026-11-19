-- path: ServerStorage.Tests.Admin.DataCommands.spec
-- High #2 (server_meta#2 / #12): the fake DataService backs up (resetdata refuses without a backup); coins are kept.
return {
	{ [==[⇥local data: any = { Updates = 0, SaveRequests = {}, Saves = {}, SaveOk = true, StoreKind = "DataStore" }]==], [==[⇥local data: any = { Updates = 0, SaveRequests = {}, Saves = {}, SaveOk = true, StoreKind = "DataStore", Backups = {}, BackupOk = true }]==] },
	{ [==[⇥function data.GetStoreKind(self: any): string
⇥⇥return self.StoreKind
⇥end]==], [==[⇥function data.GetStoreKind(self: any): string
⇥⇥return self.StoreKind
⇥end
⇥-- (audit 2026-11-12, server_meta#2) resetdata backs the old profile up first (no backup, no reset)
⇥function data.BackupProfile(self: any, player: any, reason: string): (boolean, string?)
⇥⇥table.insert(self.Backups, { Player = player, Reason = reason, Profile = deepCopy(profiles[player]) })
⇥⇥if not self.BackupOk then
⇥⇥⇥return false, "Failed"
⇥⇥end
⇥⇥return true, nil
⇥end]==] },
	{ [==[⇥⇥⇥t.expect(after.Currency).toBe(0)]==], [==[⇥⇥⇥t.expect(after.Currency).toBe(5000) -- (audit 2026-11-12, server_meta#2) kept: coin packs are Robux products
⇥⇥⇥t.expect(#data.Backups).toBe(1) -- (audit 2026-11-12) the old profile was backed up first
⇥⇥⇥t.expect(data.Backups[1].Profile.Level).toBe(30)]==] },
}
