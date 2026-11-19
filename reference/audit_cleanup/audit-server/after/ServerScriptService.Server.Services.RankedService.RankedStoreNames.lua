--!strict
--[[
	RankedStoreNames — (audit 2026-11-12, shared#47) the ranked DataStore / OrderedDataStore names and key prefixes.
	SERVER ONLY: they were in the replicated RankedConfig.Storage / .Leaderboard (values unchanged). Studio keys never
	collide with live keys (KeyPrefix vs StudioKeyPrefix).
]]

return table.freeze({
	StoreName = "InkwaveRanked",
	StudioStoreName = "InkwaveRanked_Studio",
	KeyPrefix = "Ranked_",
	StudioKeyPrefix = "Sandbox_",
	LadderPrefix = "InkwaveRankedLadder_S", -- OrderedDataStore per season (+ the season id)
	StudioLadderPrefix = "InkwaveRankedLadder_Studio_S",
	-- (audit 2026-11-13, decision 6) RankedConfig.Storage.UseProfile: one key per player in the PROFILE store (DataService's): the
	-- ranked results waiting for a player whose profile was not loaded on the server that wrote them (RankedService/RankedProfile)
	ProfileInboxPrefix = "RankedInbox_",
})
