--!strict
--[[
	MapValidator — checks a map model against Documentation/MAP_AUTHORING.md and INKWAVE's map
	rules (HEAD build/check-maps.mjs) and returns every problem found. It never modifies the map.

		local report = MapValidator.Validate(ServerStorage.Maps.TidewaterPlaza)
		print(MapValidator.Format(report))
		if not report.Ok then ... end

	Rule groups (one module each): Structure / Attributes / Part, Grate (grates and rails, Chat 06B),
	Paint, Geometry (bounds, z-fighting, shared side planes, ramp slopes, floating pieces,
	reachability), Spawns, Volumes / Objectives / BotNodes, Symmetry, and (2026-10-11) BaseField (the TeamForcefields
	folder: Field.*, MapValidator/BaseFieldRules). Rule ids and the policy behind every severity are listed in
	MAP_AUTHORING.md §14. `Strict` (default: the map is not a test map) turns design-rule
	warnings (ramp steeper than 24 degrees) into errors.

	Works on unparented models (spec fixtures) as well as on ServerStorage.Maps templates.
	Owner: Chat 16. INKWAVE (MIT, (c) 2026 Jayden Davis) is the reference for the map rules.
]]

local BaseFieldRules = require(script.BaseFieldRules)
local Context = require(script.Context)
local GeometryRules = require(script.GeometryRules)
local GrateRules = require(script.GrateRules)
local PaintRules = require(script.PaintRules)
local SpawnRules = require(script.SpawnRules)
local StructureRules = require(script.StructureRules)
local SymmetryRules = require(script.SymmetryRules)
local VolumeRules = require(script.VolumeRules)

local MapValidator = {}

export type Severity = Context.Severity
export type Issue = Context.Issue
export type Options = Context.Options
export type Stats = Context.Stats

export type Report = {
	MapId: string,
	Ok: boolean, -- no errors
	Strict: boolean,
	Errors: { Issue },
	Warnings: { Issue },
	Stats: Stats,
}

--[[
	Validates `map` (a map Model). Options: TeamCount (2), RequireSymmetry (TeamCount >= 2),
	Strict (not IsTestMap), CheckReachability (true), CountCells (true), GridStep, SymmetryCenter.
]]
function MapValidator.Validate(map: Instance, options: Options?): Report
	if typeof(map) ~= "Instance" then
		error("MapValidator.Validate: map must be an Instance", 2)
	end
	if options ~= nil and type(options) ~= "table" then
		error("MapValidator.Validate: options must be a table", 2)
	end
	local began = os.clock()
	local ctx = Context.new(map, options)
	StructureRules.run(ctx)
	GrateRules.run(ctx)
	PaintRules.run(ctx)
	GeometryRules.run(ctx)
	SpawnRules.run(ctx)
	VolumeRules.run(ctx)
	BaseFieldRules.run(ctx) -- (2026-10-11, base forcefields)
	if ctx.Options.RequireSymmetry then
		SymmetryRules.run(ctx)
	end
	local errors: { Issue } = {}
	local warnings: { Issue } = {}
	for _, issue in ctx.Issues do
		table.insert(if issue.Severity == "Error" then errors else warnings, issue)
	end
	ctx.Stats.DurationMs = (os.clock() - began) * 1000
	return {
		MapId = map.Name,
		Ok = #errors == 0,
		Strict = ctx.Options.Strict,
		Errors = errors,
		Warnings = warnings,
		Stats = ctx.Stats,
	}
end

--[[
	True when the report has an issue with this rule id (optionally of this severity).
]]
function MapValidator.HasIssue(report: Report, rule: string, severity: Severity?): boolean
	for _, list in { report.Errors, report.Warnings } do
		for _, issue in list do
			if issue.Rule == rule and (severity == nil or issue.Severity == severity) then
				return true
			end
		end
	end
	return false
end

--[[
	The report's one-line summary.
]]
function MapValidator.Summary(report: Report): string
	local stats = report.Stats
	local reach = if stats.WalkableNodes > 0
		then string.format(", %d/%d walkable samples reachable", stats.ReachableNodes, stats.WalkableNodes)
		else ""
	local size = if stats.BoundsSize
		then string.format(", bounds %.0f x %.0f x %.0f", stats.BoundsSize.X, stats.BoundsSize.Y, stats.BoundsSize.Z)
		else ""
	return string.format(
		"MAP %s: %s (%d errors, %d warnings%s) - %d parts (%d geometry, %d decor), %d spawn pads, %d paint faces, %d turf cells, %d wall cells, %d dead cells%s%s, %.0f ms",
		report.MapId,
		if report.Ok then "OK" else "FAILED",
		#report.Errors,
		#report.Warnings,
		if report.Strict then ", strict" else "",
		stats.Parts,
		stats.GeometryParts,
		stats.DecorParts,
		stats.SpawnPads,
		stats.PaintFaces,
		stats.TurfCells,
		stats.WallCells,
		stats.DeadCells,
		size,
		reach,
		stats.DurationMs
	)
end

--[[
	Human-readable report: the summary, then one line per issue (errors first). `maxIssues`
	limits the listed lines (default 60).
]]
function MapValidator.Format(report: Report, maxIssues: number?): string
	local limit = maxIssues or 60
	local lines = { MapValidator.Summary(report) }
	local shown = 0
	for _, list in { report.Errors, report.Warnings } do
		for _, issue in list do
			shown += 1
			if shown > limit then
				continue
			end
			table.insert(
				lines,
				string.format(
					"  %s %s%s: %s",
					if issue.Severity == "Error" then "ERROR" else "WARN ",
					issue.Rule,
					if issue.Path then " [" .. issue.Path .. "]" else "",
					issue.Message
				)
			)
		end
	end
	if shown > limit then
		table.insert(lines, string.format("  ... %d more", shown - limit))
	end
	return table.concat(lines, "\n")
end

return MapValidator
