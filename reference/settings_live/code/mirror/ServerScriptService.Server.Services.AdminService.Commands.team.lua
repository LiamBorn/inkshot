--!strict
--[[
	Commands/team — moves players to a team and respawns them there (PLAN §6 Players).
	TeamService:SetTeam(id, teamId), then RespawnService:SpawnNow(id) so they start at the new team's spawn.
	* Free-for-all rounds have no teams (TeamService only allows team 0 there): refused.
	* Team modes: 1..TeamCount (TeamService:GetConfiguration); team 0 (no team) is refused.
	* Lobby players (Deployed false) are skipped: SpawnNow would end their lobby hold, and the deploy picks
	  their team anyway.
	Owner: players helper (wave 2), admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2,
	§4.5 (ctx), §4.6 (guards), §5 (Players, Team: the numeric TeamId).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Guards = require(script.Parent.Parent.Guards)

local DEPLOYED = Keys.PlayerAttributes.Deployed

local function inLobby(target: any): boolean
	if target.Kind ~= "Player" or target.Player == nil then
		return false
	end
	local ok, deployed = pcall(function(): any
		return target.Player:GetAttribute(DEPLOYED)
	end)
	return ok and deployed == false
end

return {
	Name = "team",
	Group = "Players",
	Description = "Move players to a team and respawn them there",
	Order = 135,
	Args = {
		{ Name = "players", Type = "Players" },
		{ Name = "team", Type = "Team" },
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = function(ctx: any, targets: { any }, teamId: number): any
		local TeamService = ctx.Services.TeamService
		local RespawnService = ctx.Services.RespawnService
		local config = TeamService:GetConfiguration()
		if config.TeamType == "FreeForAll" then
			return ctx.Fail("This round is free-for-all: everyone plays alone, so there are no teams to join")
		end
		local count = if type(config.TeamCount) == "number" then config.TeamCount else 0
		if type(teamId) ~= "number" or teamId % 1 ~= 0 or teamId < 1 or teamId > count then
			return ctx.Fail("Pick a team from 1 to %d", count)
		end
		local display = TeamService:GetTeamDisplayName(teamId)
		local teamName = if type(display) == "string" and display ~= "" then display else string.format("team %d", teamId)
		local moved: { any } = {}
		local problems: { string } = {}
		for _, target in targets do
			local id = ctx.CombatantOf(target)
			if inLobby(target) then
				table.insert(problems, string.format("%s is in the lobby (the deploy picks their team)", tostring(target.Name)))
			elseif id == nil then
				table.insert(problems, string.format("%s has no character yet", tostring(target.Name)))
			elseif TeamService:GetTeam(id) == teamId then
				table.insert(problems, string.format("%s is already on %s", tostring(target.Name), teamName))
			else
				TeamService:SetTeam(id, teamId)
				RespawnService:SpawnNow(id)
				table.insert(moved, target)
			end
		end
		if #moved == 0 then
			if #problems == 1 then
				return ctx.Fail(problems[1])
			end
			return ctx.Lines("Nobody was moved", problems, false)
		end
		local text = string.format("Moved %s to %s", ctx.Describe(moved), teamName)
		if #problems > 0 then
			return ctx.Lines(text, problems)
		end
		return ctx.Ok(text)
	end,
}
