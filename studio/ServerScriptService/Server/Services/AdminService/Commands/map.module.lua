--!strict
--[[
	Commands/map — pick the next round's map (PLAN §6 Match and server).
	RotationService:SetNextRound(mapId, pinnedMode?): checked against the rotation's candidates (maps that exist,
	MapService:SupportsMode and the spawn / flag check), honoured at the vote lock (the map wins the vote and is one
	of its options), at a round closed without a vote, and at the round start. A mode already pinned with `mode`
	stays when the new map hosts it. Only while the rotation runs (with it off, startround picks the round).
	Refused while tests hold the rotation paused or inside a match phase transition.
	Owner: match helper, admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2, PLAN §6.
]]

-- Round commands wait while tests hold the rotation paused or a match phase transition runs.
local function roundGuard(ctx: any): string?
	local services = ctx.Services
	local rotation = if services then services.RotationService else nil
	local match = if services then services.MatchService else nil
	if rotation == nil or match == nil or rotation.IsSuspendedForTests == nil or match.IsTransitioning == nil then
		return "The round controls aren't available"
	end
	if rotation:IsSuspendedForTests() then
		return "Tests are running: try again when they finish"
	end
	if match:IsTransitioning() then
		return "The round is changing phase: try again in a moment"
	end
	return nil
end

local function mapName(ctx: any, mapId: string): string
	local maps = if type(ctx.Env) == "table" then ctx.Env.MapInfo else nil
	if type(maps) == "table" then
		for key, info in maps do
			if type(info) == "table" and (info.Id == mapId or key == mapId) and type(info.DisplayName) == "string" then
				return info.DisplayName
			end
		end
	end
	return mapId
end

local function modeName(ctx: any, modeId: string): string
	local catalog = if type(ctx.Env) == "table" then ctx.Env.ModeCatalog else nil
	if type(catalog) == "table" then
		if type(catalog.Get) == "function" then
			local ok, entry = pcall(catalog.Get, modeId)
			if ok and type(entry) == "table" and type(entry.DisplayName) == "string" then
				return entry.DisplayName
			end
		else
			for _, entry in catalog do
				if type(entry) == "table" and entry.Id == modeId and type(entry.DisplayName) == "string" then
					return entry.DisplayName
				end
			end
		end
	end
	return modeId
end

-- "Team Deathmatch on Tidewater Plaza", or just the part that is pinned.
local function describeNext(ctx: any, nextRound: any): string
	if type(nextRound) ~= "table" then
		return "picked"
	end
	local mode = if type(nextRound.ModeId) == "string" then modeName(ctx, nextRound.ModeId) else nil
	local map = if type(nextRound.MapId) == "string" then mapName(ctx, nextRound.MapId) else nil
	if mode ~= nil and map ~= nil then
		return string.format("%s on %s", mode, map)
	end
	return mode or map or "picked"
end

local REASONS: { [string]: string } = {
	Disabled = "The rotation is off, so there's no next round to pick",
	UnknownMap = "%s can't host a rotation round",
	MapCannotHostMode = "%s can't host that mode",
}

return {
	Name = "map",
	Aliases = { "nextmap" },
	Group = "Match",
	Description = "Pick the next round's map",
	Order = 240,
	Args = {
		{ Name = "map", Type = "Map" },
	},
	Guards = { roundGuard },
	Run = function(ctx: any, mapId: string): any
		local rotation = ctx.Services.RotationService
		if not rotation:IsEnabled() then
			return ctx.Fail(REASONS.Disabled)
		end
		local current = rotation:GetNextRound()
		local keepMode = if type(current) == "table" and current.Pinned == true then current.ModeId else nil
		local ok, reason = rotation:SetNextRound(mapId, keepMode)
		if not ok and keepMode ~= nil and reason == "MapCannotHostMode" then
			ok, reason = rotation:SetNextRound(mapId, nil) -- the pinned mode doesn't fit this map: the map wins
		end
		if not ok then
			return ctx.Fail(REASONS[tostring(reason)] or "Couldn't pick that map (%s)", mapName(ctx, mapId))
		end
		return ctx.Ok("Next round: %s", describeNext(ctx, rotation:GetNextRound()))
	end,
}
