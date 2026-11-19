-- path: ServerStorage.Tests.Security.SuspicionModel.spec
-- D4 (server_meta#7): with the shipped config a kick needs two kinds of evidence unless the category is certain.
return {
	{ [==[⇥⇥t.it("a teleport hack (Plausibility evidence) still goes Throttle, Ignore and Kick within 30 s", function()]==], [==[⇥⇥t.it("a teleport hack goes Throttle and Ignore within 30 s; Kick once a second kind of evidence joins (audit D4)", function()]==] },
	{ [==[⇥⇥⇥t.expect(reached[2]).never.toBeNil()
⇥⇥⇥t.expect(reached[3]).never.toBeNil()
⇥⇥⇥t.expect(reached[4]).never.toBeNil()
⇥⇥⇥t.expect(reached[4] :: number).toBeLessThan(30)
⇥⇥⇥t.expect(entry.Hard).toBeGreaterThanOrEqual(SecurityConfig.Levels[4].MinHard :: number)]==], [==[⇥⇥⇥t.expect(reached[2]).never.toBeNil()
⇥⇥⇥t.expect(reached[3]).never.toBeNil()
⇥⇥⇥t.expect(reached[3] :: number).toBeLessThan(30)
⇥⇥⇥-- (audit 2026-11-12, D4 / server_meta#7) one rule's reports alone stop at Ignore, however long they go on
⇥⇥⇥t.expect(reached[4]).toBeNil()
⇥⇥⇥t.expect(entry.Hard).toBeGreaterThanOrEqual(SecurityConfig.Levels[4].MinHard :: number)
⇥⇥⇥-- a second kind of evidence (flight) on top: kicked within seconds
⇥⇥⇥local kickedAt: number? = nil
⇥⇥⇥local stop = now + 30
⇥⇥⇥while now < stop and kickedAt == nil do
⇥⇥⇥⇥model:Record(entry, "Movement.Teleport", "Medium", now, 120)
⇥⇥⇥⇥local _, level = model:Record(entry, "Movement.Flight", "Medium", now, 120)
⇥⇥⇥⇥if level == 4 then
⇥⇥⇥⇥⇥kickedAt = now
⇥⇥⇥⇥end
⇥⇥⇥⇥now += 0.5
⇥⇥⇥end
⇥⇥⇥t.expect(kickedAt).never.toBeNil()]==] },
	{ [==[⇥⇥t.it("evidence on top of maxed-out lag noise still kicks (the noise cannot hide a cheat)", function()]==], [==[⇥⇥t.it("two kinds of evidence on top of maxed-out lag noise still kick (the noise cannot hide a cheat)", function()]==] },
	{ [==[⇥⇥⇥⇥local _, level = model:Record(entry, "Movement.Flight", "Medium", now, 40)
⇥⇥⇥⇥highest = math.max(highest, level)
⇥⇥⇥⇥now += 0.5]==], [==[⇥⇥⇥⇥local _, level = model:Record(entry, "Movement.Flight", "Medium", now, 40)
⇥⇥⇥⇥highest = math.max(highest, level)
⇥⇥⇥⇥local _, teleport = model:Record(entry, "Movement.Teleport", "Medium", now, 40) -- (audit D4) a second kind
⇥⇥⇥⇥highest = math.max(highest, teleport)
⇥⇥⇥⇥now += 0.5]==] },
	{ [==[⇥⇥t.it("a sustained remote flood ends up kicked, a one-off stall never does", function()
⇥⇥⇥local model, entry, _ = run(function() end)
⇥⇥⇥local highest = feed(model, entry, "Net.RateLimit", "Low", 30, 150, 0.01)
⇥⇥⇥t.expect(highest).toBe(4)]==], [==[⇥⇥t.it("a sustained remote flood ends up ignored, never kicked on its own (audit D4); a one-off stall never counts", function()
⇥⇥⇥local model, entry, _ = run(function() end)
⇥⇥⇥local highest = feed(model, entry, "Net.RateLimit", "Low", 30, 150, 0.01)
⇥⇥⇥t.expect(highest).toBe(3)]==] },
}
