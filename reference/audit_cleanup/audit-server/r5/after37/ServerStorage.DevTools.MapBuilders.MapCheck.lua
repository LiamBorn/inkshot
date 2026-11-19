--!strict
--[[
	MapCheck — the Studio counterpart of INKWAVE's `node build/check-maps.mjs`: validates one map or
	every map in ServerStorage.Maps with MapValidator and returns the formatted reports.

	Usage (Edit mode, via execute_luau):
		local DevTools = game:GetService("ServerStorage").DevTools
		local FreshRequire = loadstring(DevTools.FreshRequire.Source)()
		return FreshRequire.new():Require(DevTools.MapBuilders.MapCheck).Run()            -- every map
		return FreshRequire.new():Require(DevTools.MapBuilders.MapCheck).Run("TidewaterPlaza")
	Read-only: it never changes a map.
	Owner: Chat 16.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local MapValidator = require(ServerStorage.DevTools.MapValidator) -- (audit 2026-11-13, round 4: shared#37) server only

local MapCheck = {}

--[[
	Validates `mapId` (or every child of ServerStorage.Maps) and returns the reports as text. The
	first line says how many maps failed.
]]
function MapCheck.Run(mapId: string?, options: MapValidator.Options?, maxIssues: number?): string
	local maps = ServerStorage:FindFirstChild(Keys.Instances.MapsFolder)
	if maps == nil then
		return "MapCheck: ServerStorage.Maps does not exist"
	end
	local targets: { Instance } = {}
	if mapId then
		local map = maps:FindFirstChild(mapId)
		if map == nil then
			return "MapCheck: no map named " .. mapId
		end
		table.insert(targets, map)
	else
		targets = maps:GetChildren()
		table.sort(targets, function(a: Instance, b: Instance)
			return a.Name < b.Name
		end)
	end
	local lines: { string } = {}
	local failed = 0
	for _, map in targets do
		local report = MapValidator.Validate(map, options)
		if not report.Ok then
			failed += 1
		end
		table.insert(lines, MapValidator.Format(report, maxIssues))
	end
	table.insert(lines, 1, string.format("MapCheck: %d map(s), %d failed", #targets, failed))
	local text = table.concat(lines, "\n")
	print(text)
	return text
end

return MapCheck
