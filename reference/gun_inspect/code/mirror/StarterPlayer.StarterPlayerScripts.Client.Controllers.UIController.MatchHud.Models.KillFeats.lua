--!strict
--[[
	KillFeats — the kill banner's "important feed" (Figma Gameplay Polishing, user request 2026-10-06: "Double
	Splat, Triple Splat, Revenge, etc"). Pure: fed every CombatantEliminated event of the match, it answers the
	banner lines the VIEWER's own splats earn, most important first:

	  Double Splat / Triple Splat / Quad Splat / Multi Splat (5+)   splats in a chain, each within ChainWindow
	                                                               seconds of the one before (kind "Chain")
	  Shutdown        the victim was on a streak of ShutdownStreak+ splats without being splatted
	  Revenge         the victim is the one who last splatted the viewer (once per such splat)
	  Splat Streak xN every StreakStep splats in a row without being splatted (5, 10, …)
	  First Splat     the match's first splat by anyone is the viewer's

	Splats nobody caused (the sea, a self splat) end the victim's streak and chain but earn nothing.
		KillFeats.new() -> Feats
		  :OnElimination(event, localId?, now) -> { Line }   Line = { Text: string, Kind: string }
		  :Reset()                                           a new match
		  :Streak(id) -> number                              splats in a row (anyone)
]]

local KillFeats = {}

KillFeats.ChainWindow = 4.5 -- seconds between two splats of one chain
KillFeats.ShutdownStreak = 3
KillFeats.StreakStep = 5

KillFeats.ChainNames = table.freeze({ "Double Splat", "Triple Splat", "Quad Splat" }) -- chains of 2, 3, 4
KillFeats.MultiName = "Multi Splat" -- 5 and more

export type Line = {
	Text: string,
	Kind: string, -- "Chain" | "Shutdown" | "Revenge" | "Streak" | "First"
}

export type Event = {
	VictimId: number,
	KillerId: number?,
	[string]: any,
}

export type Feats = {
	OnElimination: (self: Feats, event: Event, localId: number?, now: number) -> { Line },
	Reset: (self: Feats) -> (),
	Streak: (self: Feats, id: number) -> number,
	_streaks: { [number]: number },
	_chain: number,
	_chainAt: number,
	_nemesis: number?, -- who last splatted the viewer (cleared by the revenge)
	_anySplat: boolean,
}

-- The chain line for `count` splats in a row (nil for a single splat).
function KillFeats.chainName(count: number): string?
	if count < 2 then
		return nil
	end
	return KillFeats.ChainNames[count - 1] or KillFeats.MultiName
end

local function onElimination(self: Feats, event: Event, localId: number?, now: number): { Line }
	local lines: { Line } = {}
	local victim = event.VictimId
	local killer = event.KillerId
	if type(victim) ~= "number" then
		return lines
	end
	local credited = type(killer) == "number" and killer ~= victim
	local victimStreak = self._streaks[victim] or 0
	self._streaks[victim] = 0
	local first = credited and not self._anySplat
	if credited then
		self._anySplat = true
		self._streaks[killer :: number] = (self._streaks[killer :: number] or 0) + 1
	end
	if localId ~= nil and victim == localId then
		-- the viewer was splatted: the chain ends, the killer is the next revenge target
		self._chain = 0
		self._nemesis = if credited then killer else self._nemesis
		return lines
	end
	if localId == nil or not credited or killer ~= localId then
		return lines
	end
	-- the viewer's splat
	if now - self._chainAt <= KillFeats.ChainWindow and self._chain > 0 then
		self._chain += 1
	else
		self._chain = 1
	end
	self._chainAt = now
	local chain = KillFeats.chainName(self._chain)
	if chain ~= nil then
		table.insert(lines, { Text = chain, Kind = "Chain" })
	end
	if victimStreak >= KillFeats.ShutdownStreak then
		table.insert(lines, { Text = "Shutdown", Kind = "Shutdown" })
	end
	if self._nemesis ~= nil and victim == self._nemesis then
		self._nemesis = nil
		table.insert(lines, { Text = "Revenge", Kind = "Revenge" })
	end
	local streak = self._streaks[localId] or 0
	if streak > 0 and streak % KillFeats.StreakStep == 0 then
		table.insert(lines, { Text = "Splat Streak x" .. streak, Kind = "Streak" })
	end
	if first then
		table.insert(lines, { Text = "First Splat", Kind = "First" })
	end
	return lines
end

function KillFeats.new(): Feats
	local feats: Feats = {
		OnElimination = onElimination,
		Reset = function(self: Feats)
			table.clear(self._streaks)
			self._chain = 0
			self._chainAt = -math.huge
			self._nemesis = nil
			self._anySplat = false
		end,
		Streak = function(self: Feats, id: number): number
			return self._streaks[id] or 0
		end,
		_streaks = {},
		_chain = 0,
		_chainAt = -math.huge,
		_nemesis = nil,
		_anySplat = false,
	}
	return feats
end

return KillFeats
