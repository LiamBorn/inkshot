--!strict
--[[
	Commands/fillink: paints the whole map in one team's ink (admin dashboard 2026-10-14, PLAN §5.2 N14).
	TurfGridService:FillOwners(teamId) -> how many cells changed owner (the match helper's API: a new paint session, so
	clients get the snapshot and the turf count follows; 0 without a map). Feature-detected: until the API exists the
	command answers "Not available yet".
	Args: team (a team of the running match). Owner: commands helper.
	Contract: reference/admin_dashboard/build/CONTRACT.md §3, §5.
]]

local function teamName(ctx: any, teamId: number): string
	local env = ctx.Env
	for _, team in (if type(env) == "table" and type(env.Teams) == "table" then env.Teams else {}) do
		if team.Id == teamId and type(team.Name) == "string" then
			return team.Name
		end
	end
	return string.format("team %d", teamId)
end

return {
	Name = "fillink",
	Group = "Match",
	Description = "Paint the whole map in one team's ink",
	Order = 288,
	Args = {
		{ Name = "team", Type = "Team" },
	},
	Run = function(ctx: any, teamId: number): any
		local grid = ctx.Services.TurfGridService
		if type(grid) ~= "table" or type(grid.FillOwners) ~= "function" then
			return ctx.Fail("Not available yet: the map can't be filled")
		end
		local called, cells, reason = pcall(grid.FillOwners, grid, teamId)
		if not called then
			ctx.Log("FillOwners(%s) failed: %s", tostring(teamId), tostring(cells))
			return ctx.Fail("Couldn't fill the map")
		end
		if cells == nil or cells == false then
			return ctx.Fail("%s", if type(reason) == "string" and reason ~= "" then reason else "Nothing to fill: no map is running")
		end
		local count = if type(cells) == "number" then math.floor(cells) elseif type(cells) == "table" then #cells else 0
		if count <= 0 then
			return ctx.Ok("No cells changed: no map is running, or it is all %s ink already", teamName(ctx, teamId))
		end
		return ctx.Ok("Filled the map with %s ink (%d cells)", teamName(ctx, teamId), count)
	end,
}
