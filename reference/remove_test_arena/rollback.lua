-- Rollback for "Remove the map Test Arena" (2026-10-18). Run in Studio's command bar (Edit mode).
-- Puts TestArena back in the rotation / vote and restores the old defaults. Each step only replaces the exact
-- text this change wrote, so it leaves alone a script someone has edited since (it prints "skip" for that one).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local ScriptEditorService = game:GetService("ScriptEditorService")

local UI = StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController

local function swap(script: LuaSourceContainer, edits: { { string } })
	local source = script.Source
	for _, pair in edits do
		local from, to = pair[1], pair[2]
		local first = string.find(source, from, 1, true)
		if first == nil then
			print("skip", script:GetFullName(), "(text not found):", from:sub(1, 60))
			return
		end
		source = source:sub(1, first - 1) .. to .. source:sub(first + #from)
	end
	ScriptEditorService:UpdateSourceAsync(script, function()
		return source
	end)
	print("restored", script:GetFullName())
end

swap(ReplicatedStorage.Shared.Config.RotationConfig, {
	{
		'\t\t{ MapId = "TidewaterPlaza", Modes = { "TeamDeathmatch", "CaptureTheFlag" } },\n',
		'\t\t{ MapId = "TidewaterPlaza", Modes = { "TeamDeathmatch", "CaptureTheFlag" } },\n\t\t{ MapId = "TestArena", Modes = { "TeamDeathmatch", "CaptureTheFlag" } },\n',
	},
})

swap(ReplicatedStorage.Shared.Config.MatchConfig, {
	{ '{ ModeId = "TurfWar", MapId = "TidewaterPlaza" },', '{ ModeId = "TurfWar", MapId = "TestArena" },' },
	{ 'AutoRotationFallback = { ModeId = "Dummy", MapId = "TidewaterPlaza" },', 'AutoRotationFallback = { ModeId = "Dummy", MapId = "TestArena" },' },
})

swap(ReplicatedStorage.Shared.Config.QueueConfig, {
	{
		'FallbackMapId = "TidewaterPlaza", -- used when MapService cannot list maps yet ((2026-10-18) was TestArena, out of play)',
		'FallbackMapId = "TestArena", -- used when MapService cannot list maps yet',
	},
	{ 'MapId = "TidewaterPlaza", -- (2026-10-18) was TestArena, out of play (reference/remove_test_arena)', 'MapId = "TestArena",' },
})

swap(UI.Menus.Screens.Room, {
	{ 'local MAPS = { "TidewaterPlaza", "TestingMap" } -- (2026-10-18) TestArena removed from play', 'local MAPS = { "TestArena", "TidewaterPlaza", "TestingMap" }' },
	{ "Catalog.mapName(settings.MapId or QueueConfig.Custom.Defaults.MapId)", 'Catalog.mapName(settings.MapId or "TestArena")' },
})

swap(UI.MatchHud.Preview, {
	{
		'{ MapId = "TestingMap", DisplayName = "Testing Map", Votes = 2, Voters = { 4418, me } },',
		'{ MapId = "TestArena", DisplayName = "Test Arena", Votes = 2, Voters = { 4418, me } },',
	},
	{ 'MyVote = "TestingMap",', 'MyVote = "TestArena",' },
})

-- The header comments added on 2026-10-18 stay; they say what changed. The full originals are in before/.
