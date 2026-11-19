--!strict
--[[
	QuestService/QuestFeats — turns the round's splats into quest events (reference/quests/PLAN.md §4.2 / §4.4,
	CONTRACT.md §3). Pure: QuestService feeds it every DamageService.Eliminated of a counting round and gives each
	credited combatant the events it returns. One per round (Reset on MatchStarted).

	Feats.new(config?) -> Feats
	  :Eliminated(event, victimCounts, distance?, now) -> { Credit }   Credit = { CombatantId, Events = { QuestEvent } }
	      the killer of record (KillerId ~= VictimId) gets, when the victim counts (players always, bots while
	      QuestConfig.CountBotVictims):
	        Splat { WeaponId, SubWeaponId, Headshot, Distance }   (a grenade splat has SubWeaponId, no WeaponId)
	        DoubleSplat   its chain of splats (each within ChainWindow s of the one before, ended when it is splatted,
	                      like the HUD's MatchHud/Models/KillFeats) reaches 2 (once per chain, like the banner)
	        Dominating    its streak reaches KillRewards' Dominating streak (KillRewards.advanceStreak, the payout's
	                      rule: every splat of the round moves the streaks, counting victims or not)
	        Revenge       the victim is the last enemy who splatted it (once per such splat)
	      and every AssistIds combatant (not the killer or the victim) gets Assist.
	  :Captured(combatantId)  a flag capture (kept for a leaver's round score)   :Captures(combatantId) -> number
	  :Reset()
	`now` is any clock in seconds (QuestService passes os.clock()).
	Owner: weekly quests build, server helper, 2026-10-10.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KillRewards = require(ReplicatedStorage.Shared.Modes.KillRewards)
local QuestConfig = require(ReplicatedStorage.Shared.Config.QuestConfig)
local QuestMatch = require(ReplicatedStorage.Shared.Quests.QuestMatch)

type QuestEvent = QuestMatch.QuestEvent

export type Credit = { CombatantId: number, Events: { QuestEvent } }

type Chain = { Count: number, At: number }

type FeatsData = {
	_window: number,
	_streaks: { [number]: number },
	_chains: { [number]: Chain },
	_nemesis: { [number]: number }, -- combatant -> the last combatant who splatted it
	_captures: { [number]: number },
}

local QuestFeats = {}
QuestFeats.__index = QuestFeats

export type Feats = typeof(setmetatable({} :: FeatsData, QuestFeats))

function QuestFeats.new(config: any?): Feats
	local cfg: any = config or QuestConfig
	local self: FeatsData = {
		_window = if type(cfg.ChainWindow) == "number" then cfg.ChainWindow else 4.5,
		_streaks = {},
		_chains = {},
		_nemesis = {},
		_captures = {},
	}
	return setmetatable(self, QuestFeats)
end

function QuestFeats.Reset(self: Feats)
	table.clear(self._streaks)
	table.clear(self._chains)
	table.clear(self._nemesis)
	table.clear(self._captures)
end

function QuestFeats.Eliminated(self: Feats, event: any, victimCounts: boolean, distance: number?, now: number): { Credit }
	local credits: { Credit } = {}
	if type(event) ~= "table" or type(event.VictimId) ~= "number" then
		return credits
	end
	local victim: number = event.VictimId
	local killer: any = event.KillerId
	local credited = type(killer) == "number" and killer ~= victim
	local streakAfter = KillRewards.advanceStreak(self._streaks, event)
	self._chains[victim] = nil -- a splatted combatant's chain ends
	if credited then
		local killerId = killer :: number
		if victimCounts then
			local events: { QuestEvent } = {
				{
					Source = "Splat",
					WeaponId = event.WeaponId,
					SubWeaponId = event.SubWeaponId,
					Headshot = event.Headshot == true,
					Distance = distance,
				},
			}
			local chain = self._chains[killerId]
			if chain ~= nil and now - chain.At <= self._window then
				chain.Count += 1
				chain.At = now
			else
				chain = { Count = 1, At = now }
				self._chains[killerId] = chain
			end
			if (chain :: Chain).Count == 2 then
				table.insert(events, { Source = "DoubleSplat" })
			end
			if KillRewards.isDominating(streakAfter) then
				table.insert(events, { Source = "Dominating" })
			end
			if self._nemesis[killerId] == victim then
				self._nemesis[killerId] = nil
				table.insert(events, { Source = "Revenge" })
			end
			table.insert(credits, { CombatantId = killerId, Events = events })
		end
		self._nemesis[victim] = killerId
	end
	if victimCounts and type(event.AssistIds) == "table" then
		local seen: { [number]: boolean } = {}
		for _, id in event.AssistIds do
			if type(id) == "number" and id ~= victim and id ~= killer and not seen[id] then
				seen[id] = true
				table.insert(credits, { CombatantId = id, Events = { { Source = "Assist" } } })
			end
		end
	end
	return credits
end

function QuestFeats.Captured(self: Feats, combatantId: number)
	self._captures[combatantId] = (self._captures[combatantId] or 0) + 1
end

function QuestFeats.Captures(self: Feats, combatantId: number): number
	return self._captures[combatantId] or 0
end

return QuestFeats
