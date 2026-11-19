--!strict
--[[
	ResultsBoard — what the ResultsScreen shows after a round (Documentation/WAVE_H.md §3.4): both teams'
	rows (leavers keep their row, marked Left), kills / assists / deaths / score, the MVP and medals when
	the results carry them, the title for the viewer and the team score share for the top bar.

	Input: Types/Match MatchResults; the wave H additions are optional and read defensively:
	CombatantResult.Left (Chat 31) and CombatantResult.DisplayName (requested; else `nameOf(id)` from the
	records the client saw). The viewer's team is on the left. Rows: score, kills, fewer deaths, assists,
	name, id. Pure: no Instances.
	(Chat 43) Only a viewer with a row played the round: a known viewer without one (waiting in the lobby,
	their record keeping an old team) is a spectator ("<TEAM> WINS!", team 1 left, no outcome), the same rule
	as the round end's jingle.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MatchTypes = require(ReplicatedStorage.Shared.Types.Match)

type MatchResults = MatchTypes.MatchResults

export type Outcome = "Win" | "Loss" | "Draw" | "None"

export type Row = {
	Id: number,
	Name: string,
	TeamId: number,
	Kills: number,
	Assists: number,
	Deaths: number,
	Score: number,
	ScoreRatio: number, -- score / the best score of the round (0..1), for the row bar
	Left: boolean,
	IsLocal: boolean,
	Mvp: boolean,
	Medals: { string },
}

export type TeamView = {
	TeamId: number,
	Name: string,
	Score: number,
	Won: boolean,
	Rows: { Row },
}

export type Board = {
	MatchId: string,
	ModeId: string,
	MapId: string,
	Title: string,
	Outcome: Outcome,
	Left: TeamView,
	Right: TeamView,
	ScoreShare: number, -- left team score / both scores (0.5 when both are 0)
	LocalRow: Row?,
}

local ResultsBoard = {}

local function number(value: any): number
	if type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge then
		return value
	end
	return 0
end

function ResultsBoard.rowBefore(a: Row, b: Row): boolean
	if a.Score ~= b.Score then
		return a.Score > b.Score
	end
	if a.Kills ~= b.Kills then
		return a.Kills > b.Kills
	end
	if a.Deaths ~= b.Deaths then
		return a.Deaths < b.Deaths
	end
	if a.Assists ~= b.Assists then
		return a.Assists > b.Assists
	end
	if a.Name ~= b.Name then
		return string.lower(a.Name) < string.lower(b.Name)
	end
	return a.Id < b.Id
end

local function titleFor(outcome: Outcome, winnerName: string?): string
	if outcome == "Win" then
		return "VICTORY!"
	elseif outcome == "Loss" then
		return "DEFEAT"
	elseif outcome == "Draw" then
		return "DRAW!"
	end
	return if winnerName ~= nil then string.upper(winnerName) .. " WINS!" else "RESULTS"
end

--[[
	`nameOf(id)` names a combatant whose result has no DisplayName; `teamName(teamId)` names a team.
	`localId` / `localTeam` describe the viewer (nil / 0 = a spectator).
]]
function ResultsBoard.build(
	results: MatchResults,
	localId: number?,
	localTeam: number?,
	nameOf: (id: number) -> string,
	teamName: (teamId: number) -> string
): Board
	local byTeam: { [number]: { Row } } = {}
	local best = 0
	local localRow: Row? = nil
	local localTeamId = localTeam or 0
	for _, entry in results.Combatants do
		local raw = entry :: any
		local id = number(raw.CombatantId)
		local teamId = number(raw.TeamId)
		local medals: { string } = {}
		if type(raw.Medals) == "table" then
			for _, medal in raw.Medals do
				if type(medal) == "string" then
					table.insert(medals, medal)
				end
			end
		end
		local name = if type(raw.DisplayName) == "string" and raw.DisplayName ~= "" then raw.DisplayName else nameOf(id)
		local row: Row = {
			Id = id,
			Name = name,
			TeamId = teamId,
			Kills = number(raw.Kills),
			Assists = number(raw.Assists),
			Deaths = number(raw.Deaths),
			Score = number(raw.Score),
			ScoreRatio = 0,
			Left = raw.Left == true,
			IsLocal = localId ~= nil and id == localId,
			Mvp = table.find(medals, "MVP") ~= nil,
			Medals = medals,
		}
		best = math.max(best, row.Score)
		if row.IsLocal then
			localRow = row
			if localTeamId == 0 then
				localTeamId = teamId
			end
		end
		local list = byTeam[teamId]
		if list == nil then
			list = {}
			byTeam[teamId] = list
		end
		table.insert(list :: { Row }, row)
	end
	for _, rows in byTeam do
		for _, row in rows do
			row.ScoreRatio = if best > 0 then math.clamp(row.Score / best, 0, 1) else 0
		end
		table.sort(rows, ResultsBoard.rowBefore)
	end
	-- (Chat 43) a known viewer without a row did not play this round (a player waiting in the lobby: their
	-- record may still carry an old team): a spectator, not a winner or a loser
	if localId ~= nil and localRow == nil then
		localTeamId = 0
	end

	local teamScores: { [number]: number } = {}
	for _, team in results.Teams do
		teamScores[number(team.TeamId)] = number(team.Score)
	end
	-- Left = the viewer's team; a spectator sees team 1 left.
	local leftId = if localTeamId == 2 then 2 else 1
	local rightId = if leftId == 1 then 2 else 1
	local winner = results.Winner
	local winnerTeam = if winner.Kind == "Team" and type(winner.TeamId) == "number" then winner.TeamId else nil
	local outcome: Outcome = "None"
	if winner.Kind == "Draw" then
		outcome = if localTeamId ~= 0 then "Draw" else "None"
	elseif localTeamId ~= 0 and winnerTeam ~= nil then
		outcome = if winnerTeam == localTeamId then "Win" else "Loss"
	end
	local function team(teamId: number): TeamView
		return {
			TeamId = teamId,
			Name = teamName(teamId),
			Score = teamScores[teamId] or 0,
			Won = winnerTeam == teamId,
			Rows = byTeam[teamId] or {},
		}
	end
	local left, right = team(leftId), team(rightId)
	local both = left.Score + right.Score
	local title = titleFor(
		if outcome == "None" and winner.Kind == "Draw" then "Draw" else outcome,
		if winnerTeam ~= nil then teamName(winnerTeam) else nil
	)
	return {
		MatchId = results.MatchId,
		ModeId = results.ModeId,
		MapId = results.MapId,
		Title = title,
		Outcome = outcome,
		Left = left,
		Right = right,
		ScoreShare = if both > 0 then left.Score / both else 0.5,
		LocalRow = localRow,
	}
end

return ResultsBoard
