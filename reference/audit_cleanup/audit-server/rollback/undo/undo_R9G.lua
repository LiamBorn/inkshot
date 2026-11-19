local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Services.AdminService.ShutdownNotice", 1651502287, 1780619920, {
	{ [==[⇥(audit 2026-11-14, round 8 C) The soft-shutdown teleport (a lobby server sends its players to a fresh server of the
⇥new version) is built behind SoftShutdown.Config.Enabled, OFF by default (ServerScriptService.Server.SoftShutdown, run
⇥by ShutdownChain with Bootstrap's close reason). This notice is unchanged either way.
]==], [==[⇥No soft-shutdown teleport: that is a decision for the user.
]==] },
} },
}
for _, j in jobs do
	local r = H.splice(j[1], j[2], j[4], false)
	local want = "-> " .. tostring(j[3])
	assert(string.sub(r, -#want) == want, "unexpected: " .. r)
end
for _, j in jobs do
	table.insert(out, H.splice(j[1], j[2], j[4], true))
end
return table.concat(out, "\n")
