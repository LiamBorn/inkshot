-- path: ServerScriptService.Server.Services.MatchmakingService.QueueRules
-- High #5 (server_match#2, shared#38): no ranked queue on a live server while ranked results can't be saved.
return {
	{ [==[⇥    * Studio-only playlists only in Studio: "PlaylistUnavailable";]==], [==[⇥    * (audit 2026-11-12, server_match#2) ranked never on a live server while its results can't be saved
⇥      (RankedConfig.Storage.UseDataStores off: records live in one server's memory; Context.RankedSaves overrides the
⇥      switch for specs): "PlaylistUnavailable". Studio keeps ranked on its sandbox store, as before;
⇥    * Studio-only playlists only in Studio: "PlaylistUnavailable";]==] },
	{ [==[export type Catalog = { IsPlaylistAvailable: (playlist: any) -> (boolean, string?) }]==], [==[local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RankedConfig = require(ReplicatedStorage.Shared.Config.RankedConfig)

export type Catalog = { IsPlaylistAvailable: (playlist: any) -> (boolean, string?) }]==] },
	{ [==[⇥Catalog: Catalog,
}]==], [==[⇥Catalog: Catalog,
⇥RankedSaves: boolean?, -- (audit 2026-11-12) ranked results can be saved (default RankedConfig.Storage.UseDataStores)
}]==] },
	{ [==[⇥if playlist.Ranked == true and (rotation or context.LauncherKind == "ReservedServer") then
⇥⇥return false, if rotation then "RotationRunning" else "PlaylistUnavailable"
⇥end]==], [==[⇥if playlist.Ranked == true and (rotation or context.LauncherKind == "ReservedServer") then
⇥⇥return false, if rotation then "RotationRunning" else "PlaylistUnavailable"
⇥end
⇥-- (audit 2026-11-12, server_match#2 / shared#38) a live server never opens a ranked queue whose results can't be saved
⇥local saves = if context.RankedSaves ~= nil then context.RankedSaves else RankedConfig.Storage.UseDataStores == true
⇥if playlist.Ranked == true and not context.IsStudio and not saves then
⇥⇥return false, "PlaylistUnavailable"
⇥end]==] },
}
