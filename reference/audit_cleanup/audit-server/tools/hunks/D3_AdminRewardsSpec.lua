-- path: ServerStorage.Tests.Data.AdminRewards.spec
-- D3 (server_meta#9): a non-admin given a power earns nothing for that round either.
return {
	{ [==[⇥⇥t.it("(review fix) a non-admin given a power keeps their rewards; watching (Spectate) isn't a power", function()
⇥⇥⇥local target = attributable(Support.fakePlayer(507, "Target"))
⇥⇥⇥Powers.SetForPlayer(target, "InfInk", true)
⇥⇥⇥t.expect(RewardPolicy.isAdminRound(target, Powers.UsedThisRound)).toBe(false)]==], [==[⇥⇥t.it("(audit 2026-11-12, D3) a non-admin given a power earns nothing either; watching (Spectate) isn't a power", function()
⇥⇥⇥local target = attributable(Support.fakePlayer(507, "Target"))
⇥⇥⇥Powers.SetForPlayer(target, "InfInk", true)
⇥⇥⇥t.expect(RewardPolicy.isAdminRound(target, Powers.UsedThisRound)).toBe(true)]==] },
}
