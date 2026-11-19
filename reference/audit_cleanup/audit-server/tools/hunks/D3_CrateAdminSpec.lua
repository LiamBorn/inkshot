-- path: ServerStorage.Tests.Crates.CrateAdmin.spec
-- D3 (server_meta#10): craterig runs in Studio only.
return {
	{ [==[⇥⇥t.it("rigs the caller's own next rolls and logs it", function()
⇥⇥⇥local service = fakeService()
⇥⇥⇥local caller = fakePlayer(1001, "Boss")
⇥⇥⇥local ctx = newCtx(service, { Caller = caller })]==], [==[⇥⇥t.it("rigs the caller's own next rolls and logs it (in Studio)", function()
⇥⇥⇥local service = fakeService()
⇥⇥⇥local caller = fakePlayer(1001, "Boss")
⇥⇥⇥local ctx = newCtx(service, { Caller = caller, IsStudio = true })]==] },
	{ [==[⇥⇥⇥t.expect(def.Run(newCtx(service), "Epic", 1).Text).toBe("Your next 1 crate roll Epic (this server only, your own crates)")
⇥⇥end)]==], [==[⇥⇥⇥t.expect(def.Run(newCtx(service, { IsStudio = true }), "Epic", 1).Text).toBe("Your next 1 crate roll Epic (this server only, your own crates)")
⇥⇥end)

⇥⇥t.it("(audit 2026-11-12, D3) never rigs on a live server", function()
⇥⇥⇥local service = fakeService()
⇥⇥⇥local result = def.Run(newCtx(service), "Legendary", 3)
⇥⇥⇥t.expect(result.Ok).toBe(false)
⇥⇥⇥t.expect(result.Text).toContain("Studio")
⇥⇥⇥t.expect(#service.Rigs).toBe(0)
⇥⇥end)]==] },
	{ [==[⇥⇥⇥t.expect(def.Run(newCtx(service), "Mythic", 1).Ok).toBe(false)
⇥⇥⇥t.expect(def.Run(newCtx(service), "Rare", 0).Ok).toBe(false)
⇥⇥⇥t.expect(def.Run(newCtx(service), "Rare", CrateConfig.MaxOpen + 1).Ok).toBe(false)
⇥⇥⇥t.expect(def.Run(newCtx(service, { Services = {} }), "Rare", 1).Ok).toBe(false)]==], [==[⇥⇥⇥local studio = { IsStudio = true }
⇥⇥⇥t.expect(def.Run(newCtx(service, studio), "Mythic", 1).Ok).toBe(false)
⇥⇥⇥t.expect(def.Run(newCtx(service, studio), "Rare", 0).Ok).toBe(false)
⇥⇥⇥t.expect(def.Run(newCtx(service, studio), "Rare", CrateConfig.MaxOpen + 1).Ok).toBe(false)
⇥⇥⇥t.expect(def.Run(newCtx(service, { Services = {}, IsStudio = true }), "Rare", 1).Ok).toBe(false)]==] },
}
