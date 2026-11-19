-- path: ServerScriptService.Server.Services.RankedService
-- High #5 (server_match#2): a live server whose ranked records live only in its memory refuses every ranked search.
return {
	{ [==[local function joinFilter(player: Player, playlist: Playlist, userIds: { number }): (boolean, string?)
⇥if playlist.Ranked ~= true then
⇥⇥return true, nil
⇥end]==], [==[local function joinFilter(player: Player, playlist: Playlist, userIds: { number }): (boolean, string?)
⇥if playlist.Ranked ~= true then
⇥⇥return true, nil
⇥end
⇥-- (audit 2026-11-12, server_match#2) a live server whose ranked records live only in its memory (the sandbox store:
⇥-- RankedConfig.Storage.UseDataStores off) never opens a ranked search: its results could not be saved
⇥if sandbox and not isStudio() then
⇥⇥log:Info("ranked search by %d for %s refused: ranked results can't be saved on this server", player.UserId, playlist.Id)
⇥⇥return false, RankedConfig.Reasons.Unavailable
⇥end]==] },
}
