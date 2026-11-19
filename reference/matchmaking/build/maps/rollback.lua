-- mm-maps rollback (2026-10-20, matchmaking build; reference/matchmaking/build/maps/CHANGES.md). Run in Edit mode
-- (execute_luau). It removes the Duels starter arenas (ServerStorage.Maps.Starter1v1..4v4), their builders
-- (DevTools.MapBuilders.StarterArena + Starter1v1..4v4) and Tests.Maps["StarterArenas.spec"], and reverts the two map
-- lists (UIController.Catalog MAPS, Menus.Screens.Room MAPS + Room.nextMap) by exact text replacement. Each script is
-- touched only when its source is exactly what this build left (checksum), and only written when the result is
-- exactly the before/ copy. NOTE: QueueConfig's Duels MapPool (server session) names these maps; they fall back to
-- the quick-play maps when the maps are gone. Not run.

local SES = game:GetService("ScriptEditorService")
local ServerStorage = game:GetService("ServerStorage")
local UIC = game.StarterPlayer.StarterPlayerScripts.Client.Controllers.UIController

local function cs(s: string): number
	local h = 0
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local function replaceOnce(text: string, old: string, new: string): string?
	local first = string.find(text, old, 1, true)
	if first == nil or string.find(text, old, first + 1, true) ~= nil then
		return nil
	end
	return string.sub(text, 1, first - 1) .. new .. string.sub(text, first + #old)
end

-- Long-bracket strings start with a newline that Lua drops, so each one is exactly the text between the brackets.
local REVERTS = {
	{ Script = UIC.Catalog, After = 3542973649, Before = 1377814683, Pairs = {
		{ [[
	-- (2026-10-20, matchmaking) the Duels starter arenas (DevTools/MapBuilders/Starter*, their DisplayName attributes)
	Starter1v1 = "Starter Arena 1v1",
	Starter2v2 = "Starter Arena 2v2",
	Starter3v3 = "Starter Arena 3v3",
	Starter4v4 = "Starter Arena 4v4",
]],
			[[
]] },
	} },
	{ Script = UIC.Menus.Screens.Room, After = 4022040244, Before = 955912892, Pairs = {
		{ [[
-- (2026-10-18) TestArena removed from play; (2026-10-20, matchmaking) + the Duels starter arenas
local MAPS = { "TidewaterPlaza", "TestingMap", "Starter1v1", "Starter2v2", "Starter3v3", "Starter4v4" }
-- (2026-10-20) Maps that host only some modes (their SupportedModes attribute; the others host "*"). The server keeps
-- the old stage when the room's mode cannot use the new one (SettingsRules), so STAGE skips them (Room.nextMap).
local MAP_MODES: { [string]: { string } } = {
	Starter1v1 = { "Duel" },
	Starter2v2 = { "Duel" },
	Starter3v3 = { "Duel" },
	Starter4v4 = { "Duel" },
}
]],
			[[
local MAPS = { "TidewaterPlaza", "TestingMap" } -- (2026-10-18) TestArena removed from play
]] },
		{ [[

-- (2026-10-20) The stage after `mapId` in MAPS that the room's `modeId` can be played on (MAP_MODES), wrapping round.
function Room.nextMap(mapId: string?, modeId: string?): string
	local index = if mapId ~= nil then table.find(MAPS, mapId) else nil
	for step = 1, #MAPS do
		local candidate = MAPS[(((index or 0) + step - 1) % #MAPS) + 1]
		local modes = MAP_MODES[candidate]
		if modes == nil or (modeId ~= nil and table.find(modes, modeId) ~= nil) then
			return candidate
		end
	end
	return cycle(MAPS, mapId)
end
]],
			[[
]] },
		{ [[
			settings.MapId = Room.nextMap(settings.MapId, settings.ModeId)
]],
			[[
			settings.MapId = cycle(MAPS, settings.MapId)
]] },
	} },
}

local out = {}
for _, revert in REVERTS do
	local script = revert.Script :: ModuleScript
	local source = script.Source
	if cs(source) ~= revert.After then
		table.insert(out, script:GetFullName() .. ": SKIPPED (source changed since the build: " .. cs(source) .. ")")
		continue
	end
	local text: string? = source
	for _, pair in revert.Pairs do
		text = if text then replaceOnce(text, pair[1], pair[2]) else nil
	end
	if text == nil or cs(text) ~= revert.Before then
		table.insert(out, script:GetFullName() .. ": SKIPPED (the revert did not reproduce the before/ copy)")
		continue
	end
	local restored = text :: string
	SES:UpdateSourceAsync(script, function()
		return restored
	end)
	table.insert(out, script:GetFullName() .. ": reverted (" .. cs(script.Source) .. ")")
end

local function remove(parent: Instance?, name: string)
	local found = if parent then parent:FindFirstChild(name) else nil
	if found then
		found:Destroy()
		table.insert(out, "removed " .. name)
	end
end
for _, id in { "Starter1v1", "Starter2v2", "Starter3v3", "Starter4v4" } do
	remove(ServerStorage:FindFirstChild("Maps"), id)
	remove(ServerStorage.DevTools.MapBuilders, id)
end
remove(ServerStorage.DevTools.MapBuilders, "StarterArena")
remove(ServerStorage.Tests.Maps, "StarterArenas.spec")
return table.concat(out, "\n")
