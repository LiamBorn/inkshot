--!strict
--[[
	KillBarModel — the top-10 kill bar of the match HUD (Documentation/WAVE_H.md §1 "Top-10 kill bar").

	Every round participant (humans and bots on a team; leavers' records are gone, so they never rank)
	is ranked by Kills (more first); ties: fewer Deaths, then more Assists, then the name (case-insensitive,
	then exact), then the id, so the order is total and stable. Slots 1..10 are ranks #1..#10. When the
	local player ranks below #10, slot 10 shows them instead of #10, with their real rank ("#16").
	Pure: no Instances.
]]

export type Entry = {
	Id: number,
	Name: string,
	TeamId: number,
	Kills: number,
	Deaths: number,
	Assists: number,
}

export type Slot = {
	Rank: number, -- the entry's real rank (1-based)
	Entry: Entry,
	IsLocal: boolean,
}

export type View = {
	Slots: { Slot }, -- at most SLOTS, slot i is shown in position i
	LocalRank: number?, -- nil when the local combatant does not take part
	LocalInTop: boolean, -- the local player ranks within the slots without the slot-10 rule
	Total: number, -- ranked participants
}

local KillBarModel = {}

KillBarModel.SLOTS = 10

-- true when `a` ranks above `b`.
function KillBarModel.before(a: Entry, b: Entry): boolean
	if a.Kills ~= b.Kills then
		return a.Kills > b.Kills
	end
	if a.Deaths ~= b.Deaths then
		return a.Deaths < b.Deaths
	end
	if a.Assists ~= b.Assists then
		return a.Assists > b.Assists
	end
	local lowerA, lowerB = string.lower(a.Name), string.lower(b.Name)
	if lowerA ~= lowerB then
		return lowerA < lowerB
	end
	if a.Name ~= b.Name then
		return a.Name < b.Name
	end
	return a.Id < b.Id
end

-- The participants in rank order (a new list; `entries` is not modified).
function KillBarModel.sort(entries: { Entry }): { Entry }
	local list = table.clone(entries)
	table.sort(list, KillBarModel.before)
	return list
end

-- The bar for `localId` (nil = a spectator: plain top 10).
function KillBarModel.rank(entries: { Entry }, localId: number?, slots: number?): View
	local count = math.max(1, math.floor(slots or KillBarModel.SLOTS))
	local sorted = KillBarModel.sort(entries)
	local localRank: number? = nil
	if localId ~= nil then
		for index, entry in sorted do
			if entry.Id == localId then
				localRank = index
				break
			end
		end
	end
	local view: View = {
		Slots = {},
		LocalRank = localRank,
		LocalInTop = localRank ~= nil and localRank <= count,
		Total = #sorted,
	}
	for index = 1, math.min(count, #sorted) do
		local entry = sorted[index]
		table.insert(view.Slots, { Rank = index, Entry = entry, IsLocal = entry.Id == localId })
	end
	if localRank ~= nil and localRank > count then
		-- Slot 10 shows YOU with your real rank.
		view.Slots[count] = { Rank = localRank, Entry = sorted[localRank], IsLocal = true }
	end
	return view
end

-- "#16"
function KillBarModel.rankText(rank: number): string
	return "#" .. tostring(math.max(1, math.floor(rank)))
end

-- A short signature of what the bar shows (ids and numbers in slot order): equal views draw equally.
function KillBarModel.signature(view: View): string
	local parts: { string } = {}
	for _, slot in view.Slots do
		local entry = slot.Entry
		table.insert(
			parts,
			string.format("%d:%d:%d:%d:%s", entry.Id, slot.Rank, entry.Kills, entry.TeamId, if slot.IsLocal then "L" else "")
		)
	end
	return table.concat(parts, "|")
end

return KillBarModel
