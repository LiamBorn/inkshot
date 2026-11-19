-- path: ReplicatedStorage.Shared.Config.MatchConfig
-- server_match#26 / shared#40: the rotation fallback (and the admin startround's last pick) is Turf War, not the test mode.
return {
	{ [==[⇥AutoRotationFallback = { ModeId = "Dummy", MapId = "TidewaterPlaza" },]==], [==[⇥-- (audit 2026-11-12, server_match#26 / shared#40) a real mode: the Dummy test mode is Studio only (ModeService)
⇥AutoRotationFallback = { ModeId = "TurfWar", MapId = "TidewaterPlaza" },]==] },
}
