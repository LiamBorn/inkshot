local H = loadstring(game.ServerStorage.DevTools.AuditServerEditLib.Value)()
local out = {}
local jobs = {
{ "ServerScriptService.Server.Services.SpecialService", 641484895, 103664036, {
	{ [==[⇥AimDirection = Schema.optional(Schema.vector3({ maxMagnitude = 2 })),
})
]==], [==[⇥AimDirection = Schema.optional(Schema.vector3({ maxMagnitude = 2 })),
⇥TargetPosition = Schema.optional(Schema.vector3()),
})
]==] },
	{ [==[⇥AimDirection = Schema.optional(Schema.unitVector()),
⇥-- (audit 2026-11-13, server_match#45) TargetPosition dropped: never sent or read
})
]==], [==[⇥AimDirection = Schema.optional(Schema.unitVector()),
⇥TargetPosition = Schema.optional(Schema.vector3()),
})
]==] },
} },
{ "ServerStorage.Tests.QA.Integration.RemoteFuzz.spec", 3750607423, 3152063161, {
	{ [==[⇥⇥⇥field("AimDirection", "vector", Vector3.new(0, 0, -1), true),
]==], [==[⇥⇥⇥field("AimDirection", "vector", Vector3.new(0, 0, -1), true),
⇥⇥⇥field("TargetPosition", "vector", Vector3.zero, true),
]==] },
	{ [==[⇥⇥⇥field("AimDirection", "unit", Vector3.new(0, 0, -1), true),
]==], [==[⇥⇥⇥field("AimDirection", "unit", Vector3.new(0, 0, -1), true),
⇥⇥⇥field("TargetPosition", "vector", Vector3.zero, true),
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
