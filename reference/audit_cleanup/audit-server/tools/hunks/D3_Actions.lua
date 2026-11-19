-- path: ServerScriptService.Server.Services.AdminService.Actions
-- D3 (server_meta#8, #9, #46): every freeze and fly can be ended at once (a ranked match starts, the last admin leaves).
return {
	{ [==[⇥-- Drops this instance's fly / freeze bookkeeping and lifecycle connections (no attribute or state writes;
⇥-- pending bot settle exemptions end now).
⇥function actions.Reset()]==], [==[⇥-- (audit 2026-11-12, D3 / server_meta#8 #9 #46) Ends every freeze (the body is handed back) and every fly: a ranked
⇥-- match starts, or (exceptAdmins: an admin's own stay) the last admin left. Returns how many it ended.
⇥function actions.ReleaseAll(exceptAdmins: boolean?): number
⇥⇥local function kept(player: any): boolean
⇥⇥⇥if exceptAdmins ~= true or player == nil then
⇥⇥⇥⇥return false
⇥⇥⇥end
⇥⇥⇥local ok, admin = pcall(function(): any
⇥⇥⇥⇥return player:GetAttribute("IsAdmin")
⇥⇥⇥end)
⇥⇥⇥return ok and admin == true
⇥⇥end
⇥⇥local ended = 0
⇥⇥local ids: { number } = {}
⇥⇥for id in frozen do
⇥⇥⇥table.insert(ids, id)
⇥⇥end
⇥⇥for _, id in ids do
⇥⇥⇥local entry = frozen[id]
⇥⇥⇥if entry ~= nil and not kept(entry.Player) and pcall(releaseFreeze, id, true) then
⇥⇥⇥⇥ended += 1
⇥⇥⇥end
⇥⇥end
⇥⇥table.clear(ids)
⇥⇥for id in flying do
⇥⇥⇥table.insert(ids, id)
⇥⇥end
⇥⇥for _, id in ids do
⇥⇥⇥local entry = flying[id]
⇥⇥⇥if entry ~= nil and not kept(entry.Player) and pcall(stopFly, id, true) then
⇥⇥⇥⇥ended += 1
⇥⇥⇥end
⇥⇥end
⇥⇥return ended
⇥end

⇥-- Drops this instance's fly / freeze bookkeeping and lifecycle connections (no attribute or state writes;
⇥-- pending bot settle exemptions end now).
⇥function actions.Reset()]==] },
}
