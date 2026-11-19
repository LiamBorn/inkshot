--!strict
--[[
	TeamOutline/Budget — Roblox drew at most 31 Highlights at once when this was written (audit 2026-11-12: its docs now say
	255, and disabled Highlights count too); the budget stays, so
	puppets share a budget (Chat 36, pure):
	  * as long as there are no more puppets than `limit`, every puppet may use its Accent highlight
	    (the usual case: 8 v 8 is 16 puppets);
	  * beyond that, only the nearest `limit` puppets that WANT a highlight get one (wants are known
	    from the last frame); the others, and every puppet that wants nothing, get none until the next
	    decision.
]]

export type Candidate = { Key: any, Distance: number, Wants: boolean }

local Budget = {}

local function nearer(a: Candidate, b: Candidate): boolean
	return a.Distance < b.Distance
end

--[[
	Writes allowed[candidate.Key] for every candidate and returns how many were allowed. Sorts
	`candidates` in place when the budget is exceeded.
]]
function Budget.select(candidates: { Candidate }, limit: number, allowed: { [any]: boolean }): number
	if #candidates <= limit then
		for _, candidate in candidates do
			allowed[candidate.Key] = true
		end
		return #candidates
	end
	table.sort(candidates, nearer)
	local granted = 0
	for _, candidate in candidates do
		if candidate.Wants and granted < limit then
			granted += 1
			allowed[candidate.Key] = true
		else
			allowed[candidate.Key] = false
		end
	end
	return granted
end

return table.freeze(Budget)
