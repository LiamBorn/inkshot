--!strict
--[[
	Participants — which combatants the objective rules may see. MatchService hands ObjectiveService
	its roster query (SetParticipantFilter) when it sets the objectives up, so spectators and
	combatants outside the match roster (over MaxPlayers / TeamSize) never take, return or capture
	flags. Pure: works on any participant list; a failing filter excludes the combatant.
	Owner: Chat 15 (roster use: Chat 09B).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FlagRules = require(game:GetService("ServerScriptService").Server.Services.ObjectiveService.FlagRules) -- (audit 2026-11-13, round 4: shared#37) server only

type Participant = FlagRules.Participant

export type Filter = (combatantId: number) -> boolean

local Participants = {}

-- The participants `isParticipant` accepts (all of them without a filter).
function Participants.filter(list: { Participant }, isParticipant: Filter?): { Participant }
	if isParticipant == nil then
		return list
	end
	local kept: { Participant } = {}
	for _, participant in list do
		local ok, allowed = pcall(isParticipant, participant.Id)
		if ok and allowed == true then
			table.insert(kept, participant)
		end
	end
	return kept
end

return table.freeze(Participants)
