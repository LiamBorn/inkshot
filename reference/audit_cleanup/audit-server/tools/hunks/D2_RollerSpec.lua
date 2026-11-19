-- path: ServerStorage.Tests.Weapons.Archetypes.Roller.spec
return {
	{ [==[⇥⇥⇥⇥return behaviour.Validate(fake.Context, runtime, { ClientTime = clientTime, Variant = variant or "Flick" }, fake.Now)]==], [==[⇥⇥⇥⇥-- (audit 2026-11-12, D2) an honest request arrives at its ClientTime (Validate never looks past the server clock)
⇥⇥⇥⇥return behaviour.Validate(fake.Context, runtime, { ClientTime = clientTime, Variant = variant or "Flick" }, math.max(fake.Now, clientTime))]==] },
}
