-- path: ServerStorage.Tests.Social.MatchVote.spec
-- High #6 (audit fix 10): the arcade pool comes from the configs' map lists (present in the place), not the quick-play maps.
return {
	{ [==[⇥⇥t.it("the arcade pool comes from the quick-play maps of each vote mode", function()
⇥⇥⇥local catalog = {
⇥⇥⇥⇥IsModeAllowed = function(modeId: string): boolean
⇥⇥⇥⇥⇥return modeId ~= "FreeForAll"
⇥⇥⇥⇥end,
⇥⇥⇥⇥GetQuickPlayMaps = function(modeId: string): { string }]==], [==[⇥⇥t.it("the arcade pool: per vote mode the maps the configs list that the place has (audit 2026-11-12, fix 10)", function()
⇥⇥⇥local catalog = {
⇥⇥⇥⇥IsModeAllowed = function(modeId: string): boolean
⇥⇥⇥⇥⇥return modeId ~= "FreeForAll"
⇥⇥⇥⇥end,
⇥⇥⇥⇥GetMapsForMode = function(modeId: string): { string }]==] },
	{ [==[⇥⇥⇥local pool = MatchVote.arcadeCandidates(catalog, maps, MODES)
⇥⇥⇥t.expect(#pool).toBe(2)
⇥⇥⇥t.expect(pool[1].MapId).toBe("CoralDocks")
⇥⇥⇥t.expect(pool[1].Modes).toEqual({ "TeamDeathmatch" })
⇥⇥⇥t.expect(pool[1].DisplayName).toBe("CoralDocks")
⇥⇥⇥t.expect(pool[2].Modes).toEqual({ "CaptureTheFlag", "TeamDeathmatch" })
⇥⇥⇥t.expect(pool[2].DisplayName).toBe("Tidewater Plaza")]==], [==[⇥⇥⇥local pool = MatchVote.arcadeCandidates(catalog, maps, MODES)
⇥⇥⇥-- CoralDocks is in the place but in no config's map list: never offered (Audit/Server/VoteMaps)
⇥⇥⇥t.expect(#pool).toBe(1)
⇥⇥⇥t.expect(pool[1].MapId).toBe("TidewaterPlaza")
⇥⇥⇥t.expect(pool[1].Modes).toEqual({ "CaptureTheFlag", "TeamDeathmatch" })
⇥⇥⇥t.expect(pool[1].DisplayName).toBe("Tidewater Plaza")]==] },
}
