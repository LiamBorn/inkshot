local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Services.WeaponService", 404289208, 2114639296, {
	{ [==[⇥⇥and ArchetypeRegistry.Exists(definition.Archetype) -- (audit 2026-11-13, round 4: shared#23) the module is there; the server never requires it
]==], [==[⇥⇥and ArchetypeRegistry.Get(definition.Archetype) ~= nil
]==] },
} },
{ "ServerScriptService.Server.Modes.GunGameMode", 737136175, 1380399236, {
	{ [==[⇥⇥-- (audit 2026-11-13, round 4: shared#23) Exists: the archetype module is there (the server never requires client code)
⇥⇥local definition = WeaponData.Get(weaponId)
⇥⇥return definition ~= nil and ArchetypeRegistry.Exists(definition.Archetype)
]==], [==[⇥⇥return WeaponData.Get(weaponId) ~= nil and ArchetypeRegistry.IsImplemented(weaponId)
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
