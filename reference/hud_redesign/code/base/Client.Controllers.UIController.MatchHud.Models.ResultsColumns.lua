--!strict
--[[
	ResultsColumns (Chat 41) — where the results rows' stat columns sit, as fractions of a row's width (pure).
	The designer row had SCORE + "P" and two stat columns (K, D); Chat 34 added A between them, which pushed K
	against the "P" glyph (rows read "0 P17 3 9"). The columns now keep clear gaps at every size (everything
	scales with the row):

	  name (designer) | YOU / MVP / LEFT badges | score bar (lower half) under  SCORE P | K | A | D

	  * K / A / D: equal pitch from the row's right edge, ColumnGap apart;
	  * "P" (TurfUnit) ends UnitGap left of K; the score ends ScoreGap left of the "P", right-aligned so
	    short scores sit next to their unit;
	  * the score bar keeps the designer's width and ends where the "P" ends (as authored).
	ResultsScreen applies it to every row (and the column headers, copied from row 1).
]]

local ResultsColumns = {}

export type Column = { Center: number, Width: number }

export type Layout = {
	Score: Column,
	Unit: Column,
	Bar: Column,
	Kills: Column,
	Assists: Column,
	Deaths: Column,
}

ResultsColumns.Right = 0.973 -- the D column's right edge
ResultsColumns.StatWidth = 0.046
ResultsColumns.ColumnGap = 0.012
ResultsColumns.UnitGap = 0.022 -- "P" to K
ResultsColumns.ScoreGap = 0.004 -- score text to "P"
ResultsColumns.ScoreWidth = 0.1
ResultsColumns.UnitWidth = 0.025
ResultsColumns.BarWidth = 0.288 -- as authored
ResultsColumns.BadgeRight = 0.469 -- the YOU + MVP badges' right edge (ResultsScreen places them)

local function column(left: number, width: number): Column
	return { Center = left + width / 2, Width = width }
end

function ResultsColumns.layout(): Layout
	local C = ResultsColumns
	local deathsLeft = C.Right - C.StatWidth
	local assistsLeft = deathsLeft - C.ColumnGap - C.StatWidth
	local killsLeft = assistsLeft - C.ColumnGap - C.StatWidth
	local unitRight = killsLeft - C.UnitGap
	local scoreRight = unitRight - C.UnitWidth - C.ScoreGap
	return {
		Score = column(scoreRight - C.ScoreWidth, C.ScoreWidth),
		Unit = column(unitRight - C.UnitWidth, C.UnitWidth),
		Bar = column(unitRight - C.BarWidth, C.BarWidth),
		Kills = column(killsLeft, C.StatWidth),
		Assists = column(assistsLeft, C.StatWidth),
		Deaths = column(deathsLeft, C.StatWidth),
	}
end

-- Left and right edges of a column.
function ResultsColumns.span(entry: Column): (number, number)
	return entry.Center - entry.Width / 2, entry.Center + entry.Width / 2
end

--[[
	Problems in a layout (empty = clean): the "P", K, A and D columns closer than `gap` to their left
	neighbour (the score may touch its "P": it is right-aligned against it, but never overlap it), the bar
	running into K, the bar or score over the badges, or anything past the row.
]]
function ResultsColumns.problems(layout: Layout, gap: number): { string }
	local problems: { string } = {}
	local order = { "Score", "Unit", "Kills", "Assists", "Deaths" }
	for index = 1, #order - 1 do
		local _, right = ResultsColumns.span((layout :: any)[order[index]])
		local left = ResultsColumns.span((layout :: any)[order[index + 1]])
		local wanted = if index == 1 then 0 else gap
		if left - right < wanted - 1e-9 then
			table.insert(problems, order[index] .. " x " .. order[index + 1])
		end
	end
	local _, barRight = ResultsColumns.span(layout.Bar)
	local killsLeft = ResultsColumns.span(layout.Kills)
	if killsLeft - barRight < gap - 1e-9 then
		table.insert(problems, "Bar x Kills")
	end
	for _, name in { "Bar", "Score" } do
		local left = ResultsColumns.span((layout :: any)[name])
		if left < ResultsColumns.BadgeRight + gap - 1e-9 then
			table.insert(problems, name .. " x Badges")
		end
	end
	local _, deathsRight = ResultsColumns.span(layout.Deaths)
	if deathsRight > 1 then
		table.insert(problems, "Deaths x Row")
	end
	return problems
end

return ResultsColumns
