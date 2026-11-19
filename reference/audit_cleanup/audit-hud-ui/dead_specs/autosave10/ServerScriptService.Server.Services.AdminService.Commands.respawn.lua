--!strict
--[[
	Commands/respawn — respawns players or bots at their spawn (PLAN §6 Players).
	* In the round (bots, and players whose Deployed attribute is not false): RespawnService:SpawnNow(id).
	* In the lobby (Player attribute Keys.PlayerAttributes.Deployed == false): RotationService:Deploy(player)
	  joins them to the running round. SpawnNow is never called for them, because it would end their
	  lobby hold.
	No Needs = "Body" on the arg: lobby players must reach Run so they can be deployed.
	Owner: players helper (wave 2), admin panel 2026-10-08. Contract: reference/admin_panel/CONTRACT.md §4.2,
	§4.5 (ctx), §4.6 (guards), §5 (Players).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Guards = require(script.Parent.Parent.Guards)

local DEPLOYED = Keys.PlayerAttributes.Deployed

-- RotationService:Deploy refusals, as the reply shows them.
local DEPLOY_REASONS: { [string]: string } = {
	Disabled = "the rotation is off",
	Loading = "the next round is still loading",
	RoundOver = "the round is over",
	NoCombatant = "they aren't ready yet",
	AlreadyDeployed = "they're already in the round",
	NoTeam = "no team has room",
	BadLoadout = "their loadout can't be used",
}

-- A player waiting in the lobby (Deployed is false; nil means the classic flow, where everyone plays).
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
	Name = "respawn",
	Group = "Players",
	Description = "Respawn players or bots at their spawn; lobby players join the round",
	Order = 105,
	Args = {
		{ Name = "players", Type = "Players", Optional = true, Default = "me", Options = { Bots = true } },
	},
	Guards = { Guards.MaxTargets(1, 50) },
	Run = function(ctx: any, targets: { any }): any
		local RespawnService = ctx.Services.RespawnService
		local RotationService = ctx.Services.RotationService
		local respawned: { any } = {}
		local deployed: { any } = {}
		local problems: { string } = {}
		for _, target in targets do
			if inLobby(target) then
				local ok, reason = RotationService:Deploy(target.Player)
				if ok then
					table.insert(deployed, target)
				else
					local why = DEPLOY_REASONS[tostring(reason)] or tostring(reason or "it was refused")
					table.insert(problems, string.format("Couldn't deploy %s: %s", tostring(target.Name), why))
				end
			else
				local id = ctx.CombatantOf(target)
				if id ~= nil then
					RespawnService:SpawnNow(id)
					table.insert(respawned, target)
				else
					table.insert(problems, string.format("%s has no character yet", tostring(target.Name)))
				end
			end
		end
		local done: { string } = {}
		if #respawned > 0 then
			table.insert(done, "Respawned " .. ctx.Describe(respawned))
		end
		if #deployed > 0 then
			table.insert(done, "Deployed " .. ctx.Describe(deployed) .. " from the lobby")
		end
		if #done == 0 then
			if #problems == 1 then
				return ctx.Fail(problems[1])
			end
			return ctx.Lines("Couldn't respawn anyone", problems, false)
		end
		local text = table.concat(done, "; ")
		if #problems > 0 then
			return ctx.Lines(text, problems)
		end
		return ctx.Ok(text)
	end,
}
