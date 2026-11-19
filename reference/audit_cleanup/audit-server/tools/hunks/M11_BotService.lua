-- path: ServerScriptService.Server.Services.BotService
-- server_match#11: the delayed backfill re-counts the match (same count and capacity as a joining human's check) and
-- adds no bot when the slot was taken during the delay.
return {
	{ [==[⇥⇥if fill == nil or currentFill ~= fill or not MatchPhases.IsLive(matchPhase()) then
⇥⇥⇥return
⇥⇥end
⇥⇥spawnManaged(teamId, fill.Difficulty, true)]==], [==[⇥⇥if fill == nil or currentFill ~= fill or not MatchPhases.IsLive(matchPhase()) then
⇥⇥⇥return
⇥⇥end
⇥⇥-- (audit 2026-11-12, server_match#11) a human may have taken the slot during the delay: re-count the match (the
⇥⇥-- count and capacity onCombatantAdded uses) and add no bot when it is full again
⇥⇥local settings = MatchService:GetMatchSettings()
⇥⇥if settings ~= nil then
⇥⇥⇥local capacity = capacityFor(settings)
⇥⇥⇥local participants = 0
⇥⇥⇥for _, other in CharacterService:GetCombatants() do
⇥⇥⇥⇥if MatchService:IsInMatch(other.Id) then
⇥⇥⇥⇥⇥participants += 1
⇥⇥⇥⇥end
⇥⇥⇥end
⇥⇥⇥if participants >= capacity then
⇥⇥⇥⇥log:Info("backfill skipped: the match is full again (%d of %d)", participants, capacity)
⇥⇥⇥⇥return
⇥⇥⇥end
⇥⇥end
⇥⇥spawnManaged(teamId, fill.Difficulty, true)]==] },
}
