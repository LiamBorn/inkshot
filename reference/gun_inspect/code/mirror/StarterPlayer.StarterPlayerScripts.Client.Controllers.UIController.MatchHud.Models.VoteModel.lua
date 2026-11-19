--!strict
--[[
	VoteModel — the map vote after a round (Documentation/WAVE_H.md §3.4, RotationState.Vote, Types/Net).

	Builds what MapVotingScreen shows from the replicated vote: the options in server order with live
	counts, the viewer's vote (the server's MyVote, or the vote just sent while the server has not
	answered yet), the leading option(s), the seconds left and the lock / winner reveal (the vote is
	locked once WinnerMapId is set or the time is up). Pure: no Instances.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NetTypes = require(ReplicatedStorage.Shared.Types.Net)

type RotationVote = NetTypes.RotationVote

export type OptionView = {
	MapId: string,
	Name: string,
	Votes: number,
	Mine: boolean,
	Leading: boolean, -- has the most votes (> 0); ties lead together
	Winner: boolean,
	-- (Chat 38) the UserIds voting for this map (RotationVoteOption.Voters, Chat 31; vote order, no
	-- duplicates); nil when the server sent none (older servers / previews)
	Voters: { number }?,
}

export type Phase = "Open" | "Locked" | "Revealed"

export type View = {
	Options: { OptionView },
	Total: number,
	SecondsLeft: number,
	MyVote: string?,
	WinnerMapId: string?,
	Phase: Phase, -- Open: votes count; Locked: time is up, no winner yet; Revealed: WinnerMapId known
}

local VoteModel = {}

VoteModel.MAX_OPTIONS = 6 -- MapVotingScreen has six slots

local function prettify(id: string): string
	local spaced = string.gsub(id, "(%l)(%u)", "%1 %2")
	return spaced
end

-- (Chat 38) A sanitised Voters list (whole positive-or-test UserIds, no duplicates, order kept), or nil.
function VoteModel.voters(raw: any): { number }?
	if type(raw) ~= "table" then
		return nil
	end
	local list: { number } = {}
	local seen: { [number]: boolean } = {}
	for _, value in raw do
		if type(value) == "number" and value == value and value % 1 == 0 and not seen[value] then
			seen[value] = true
			table.insert(list, value)
		end
	end
	return list
end

--[[
	(Chat 38) Who to show on a card: the server's Voters, with the viewer's own vote moved at once to the
	card they just clicked (`mine` = the viewer's current or pending vote); without Voters only the viewer
	(on their voted card).
]]
function VoteModel.shownVoters(option: OptionView, localUserId: number?, mine: string?): { number }
	local list: { number } = {}
	local known: { number } = option.Voters or {}
	for _, userId in known do
		if userId ~= localUserId then
			table.insert(list, userId)
		end
	end
	if localUserId ~= nil and mine == option.MapId then
		table.insert(list, localUserId)
	end
	return list
end

-- `pending` = a MapId the viewer voted for that the server has not confirmed yet (shown as theirs).
function VoteModel.build(vote: RotationVote?, now: number, pending: string?): View?
	if type(vote) ~= "table" or type(vote.Options) ~= "table" then
		return nil
	end
	local options: { OptionView } = {}
	local total = 0
	local best = 0
	local valid: { [string]: boolean } = {}
	for _, option in vote.Options do
		if #options >= VoteModel.MAX_OPTIONS then
			break
		end
		if type(option) ~= "table" or type(option.MapId) ~= "string" or option.MapId == "" then
			continue
		end
		local votes = if type(option.Votes) == "number" and option.Votes == option.Votes then math.max(0, math.floor(option.Votes)) else 0
		local name = if type(option.DisplayName) == "string" and option.DisplayName ~= "" then option.DisplayName else prettify(option.MapId)
		table.insert(options, {
			MapId = option.MapId,
			Name = name,
			Votes = votes,
			Mine = false,
			Leading = false,
			Winner = false,
			Voters = VoteModel.voters((option :: any).Voters),
		})
		valid[option.MapId] = true
		total += votes
		best = math.max(best, votes)
	end
	local winner = if type(vote.WinnerMapId) == "string" and vote.WinnerMapId ~= "" then vote.WinnerMapId else nil
	local mine: string? = if type(vote.MyVote) == "string" and valid[vote.MyVote] then vote.MyVote else nil
	if winner == nil and pending ~= nil and valid[pending] then
		mine = pending
	end
	for _, option in options do
		option.Mine = option.MapId == mine
		option.Leading = best > 0 and option.Votes == best
		option.Winner = option.MapId == winner
	end
	local endsAt = if type(vote.EndsAt) == "number" and vote.EndsAt == vote.EndsAt then vote.EndsAt else now
	local left = math.max(0, math.ceil(endsAt - now - 1e-6))
	local phase: Phase = if winner ~= nil then "Revealed" elseif left <= 0 then "Locked" else "Open"
	return {
		Options = options,
		Total = total,
		SecondsLeft = left,
		MyVote = mine,
		WinnerMapId = winner,
		Phase = phase,
	}
end

-- true when a click on `mapId` should send a vote (open, a real option, not already the vote).
function VoteModel.canVote(view: View?, mapId: string): boolean
	if view == nil or view.Phase ~= "Open" or view.MyVote == mapId then
		return false
	end
	for _, option in view.Options do
		if option.MapId == mapId then
			return true
		end
	end
	return false
end

return VoteModel
