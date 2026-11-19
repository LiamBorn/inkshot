local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerStorage.Tests.Rotation.MatchServerBoot.spec", 1450401198, 3566278108, {
	{ [==[⇥⇥⇥-- (audit 2026-11-13, round 4: server_match#7) keyed by the record's ReservedServerId (`key`), else the PrivateServerId
⇥⇥⇥local close = string.find(source, "registry:Close(queueId, key)", bind, true)
]==], [==[⇥⇥⇥local close = string.find(source, "registry:Close(queueId, privateServerId)", bind, true)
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
