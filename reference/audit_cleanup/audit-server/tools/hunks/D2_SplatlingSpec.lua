-- path: ServerStorage.Tests.Weapons.Archetypes.Splatling.spec
return {
	{ [==[⇥⇥t.expect((select(2, behaviour.Validate(fake.Context, runtime, extra, fake.Now)))).toBe("BurstShots")]==], [==[⇥⇥t.expect((select(2, behaviour.Validate(fake.Context, runtime, extra, extra.ClientTime)))).toBe("BurstShots") -- (audit 2026-11-12, D2) arrives at its ClientTime]==] },
	{ [==[⇥⇥t.expect((select(2, behaviour.Validate(fake.Context, runtime, late, fake.Now)))).toBe("NotCharging")]==], [==[⇥⇥t.expect((select(2, behaviour.Validate(fake.Context, runtime, late, late.ClientTime)))).toBe("NotCharging")]==] },
}
