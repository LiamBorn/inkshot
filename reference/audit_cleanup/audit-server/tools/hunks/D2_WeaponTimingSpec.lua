-- path: ServerStorage.Tests.Security.WeaponTiming.spec
-- D2: Validate judges at min(ClientTime, server now); these honest requests arrive at their ClientTime.
return {
	{ [==[⇥⇥⇥⇥return charger.Validate(fake.Context, runtime, { ClientTime = clientTime, Charge = charge }, fake.Now)]==], [==[⇥⇥⇥⇥-- (audit 2026-11-12, D2) an honest request arrives at its ClientTime (Validate never looks past the server clock)
⇥⇥⇥⇥return charger.Validate(fake.Context, runtime, { ClientTime = clientTime, Charge = charge }, math.max(fake.Now, clientTime))]==] },
	{ [==[⇥⇥⇥⇥return roller.Validate(fake.Context, runtime, { ClientTime = clientTime, Variant = "Flick" }, fake.Now)]==], [==[⇥⇥⇥⇥-- (audit 2026-11-12, D2) an honest request arrives at its ClientTime
⇥⇥⇥⇥return roller.Validate(fake.Context, runtime, { ClientTime = clientTime, Variant = "Flick" }, math.max(fake.Now, clientTime))]==] },
	{ [==[⇥⇥⇥⇥{ ClientTime = press + params.FlickWindup, Variant = "FlickVertical" },
⇥⇥⇥⇥fake.Now
⇥⇥⇥)]==], [==[⇥⇥⇥⇥{ ClientTime = press + params.FlickWindup, Variant = "FlickVertical" },
⇥⇥⇥⇥press + params.FlickWindup -- (audit 2026-11-12, D2) arrives at its ClientTime
⇥⇥⇥)]==] },
	{ [==[Variant = "FlickVertical" }, fake.Now))).toBe(]==], [==[Variant = "FlickVertical" }, press + params.FlickWindup))).toBe(]==] },
}
