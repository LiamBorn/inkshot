-- path: ServerStorage.Tests.Social.Teleport.spec
-- server_match#3: the match-end clean-up removes only this match's records, so the records the spec plants for match M14
-- carry M14 (they reused M13's info before; the old clean-up removed any record by user id).
return {
	{ [==[⇥⇥⇥reconnect2:RememberAsync({ 1, 2, 3 }, info)]==], [==[⇥⇥⇥-- (audit 2026-11-12, server_match#3) records of this match (M14): the end clean-up only removes those
⇥⇥⇥reconnect2:RememberAsync({ 1, 2, 3 }, { MatchId = "M14", PlaceId = MATCH_PLACE, AccessCode = "mock-access-1" })]==] },
}
