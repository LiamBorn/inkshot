-- path: ServerScriptService.Server.Services.MatchmakingService.MatchVote
-- server_match#40: a ballot counts only from the match's players (hooks.GetPlayers), not from anyone on the server.
-- Chained after MatchVote.lua (audit fix 10).
return {
	{ [==[⇥⇥local data = current
⇥⇥if phase ~= "Voting" or data == nil or data.WinnerOptionId ~= nil then
⇥⇥⇥return false, if stopped then "Disabled" else "NotVoting"
⇥⇥end
⇥⇥local resolved = MatchVote.resolve(data.Options, optionId, mapId, rules)
⇥⇥if resolved == nil then
⇥⇥⇥return false, "NotAnOption"
⇥⇥end
⇥⇥return self.SubmitVote(self :: any, player, resolved)]==], [==[⇥⇥local data = current
⇥⇥if phase ~= "Voting" or data == nil or data.WinnerOptionId ~= nil then
⇥⇥⇥return false, if stopped then "Disabled" else "NotVoting"
⇥⇥end
⇥⇥-- (audit 2026-11-12, server_match#40) only the match's players vote (the state goes to them alone): a ballot from
⇥⇥-- anyone else on the server is refused
⇥⇥local listed, players = pcall(hooks.GetPlayers)
⇥⇥if not listed or type(players) ~= "table" or table.find(players, player) == nil then
⇥⇥⇥return false, "NotInMatch"
⇥⇥end
⇥⇥local resolved = MatchVote.resolve(data.Options, optionId, mapId, rules)
⇥⇥if resolved == nil then
⇥⇥⇥return false, "NotAnOption"
⇥⇥end
⇥⇥return self.SubmitVote(self :: any, player, resolved)]==] },
}
